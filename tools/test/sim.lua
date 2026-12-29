-- A fake game for Now Forever, on both clients: login, XP, money, loot, rares, sessions, the windows, Edit Mode.
local DIR = "%DIR%"
local FILES = %FILES%
local ADDON = "%ADDON%"
local unpack = unpack or table.unpack
math.atan2 = math.atan2 or math.atan -- the game's Lua 5.1 has it

local function ok(cond, msg)
	if not cond then error("FAIL: " .. tostring(msg), 2) end
end
local function eq(a, b, msg)
	if a ~= b then error("FAIL " .. tostring(msg) .. ": got=" .. tostring(a) .. " want=" .. tostring(b), 2) end
end
local HIDDEN = { __eq = function() error("a secret was compared") end, __lt = function() error("a secret was compared") end,
	__add = function() error("a secret was counted") end, __index = function() error("a secret was read") end,
	__len = function() error("a secret was measured") end }
-- A value the game hides. It may be joined into a text, which is hidden too, and shown; `REAL`: what the player then reads
local REAL = setmetatable({}, { __mode = "k" })
local rawtype = type
local function isHidden(v) return rawtype(v) == "table" and getmetatable(v) == HIDDEN end
local function hide(real)
	local s = setmetatable({}, HIDDEN)
	REAL[s] = real
	return s
end
HIDDEN.__concat = function(a, b)
	local function real(v) if isHidden(v) then return REAL[v] or "?" end return tostring(v) end
	return hide(real(a) .. real(b))
end
local SECRET = hide(nil)
-- The kind of a hidden value can be asked, as in the game: a hidden name is a string, a hidden nothing is nil
function type(v) if isHidden(v) then return rawtype(REAL[v]) end return rawtype(v) end

local layouts = { active = 1, own = {} }
-- Frames that know where they are from their first anchor, in their own units, as the game's
local function geometry(f, tmpl)
	local function rect(self) -- left, bottom, width, height in UIParent's units
		if self == _G.UIParent or self._name == "UIParent" then return 0, 0, 1920, 1080 end
		if self._allPoints and #self._points == 0 then return rect(self._parent or _G.UIParent) end
		local p = self._points[1] or { "CENTER" }
		local point, rel, relPoint, x, y = p[1], p[2], p[3], p[4], p[5]
		if type(rel) == "number" then rel, relPoint, x, y = nil, nil, p[2], p[3] end
		local rl, rb, rw, rh = rect(type(rel) == "table" and rel or self._parent or _G.UIParent)
		relPoint = type(relPoint) == "string" and relPoint or point
		local k, w, h = self:GetScale(), 0, 0
		w, h = self._w * k, self._h * k
		local function at(pt, l, b, ww, hh)
			return pt:find("LEFT") and l or pt:find("RIGHT") and l + ww or l + ww / 2,
				pt:find("BOTTOM") and b or pt:find("TOP") and b + hh or b + hh / 2
		end
		local ax, ay = at(relPoint, rl, rb, rw, rh)
		local ox, oy = at(point, 0, 0, w, h)
		return ax + (x or 0) * k - ox, ay + (y or 0) * k - oy, w, h
	end
	function f:GetRect()
		local k = self:GetEffectiveScale()
		local l, b, w, h = rect(self)
		return l / k, b / k, w / k, h / k
	end
	function f:GetEffectiveScale() return self:GetScale() end
	function f:GetSize() local _, _, w, h = self:GetRect() return w, h end
	function f:GetLeft() return (self:GetRect()) end
	function f:GetRight() local l, _, w = self:GetRect() return l + w end
	function f:GetTop() local _, b, _, h = self:GetRect() return b + h end
	function f:GetBottom() local _, b = self:GetRect() return b end
	if type(tmpl) == "string" and tmpl:find("^EditModeSystemSelection") then
		f.parent = f._parent
		function f:ShowHighlighted() self.isSelected = false self:Show() end
		function f:ShowSelected() self.isSelected = true self:Show() end
	end
	-- The rest of the game's methods do nothing here
	setmetatable(f, { __index = function(_, k)
		if type(k) == "string" and k:match("^%u%l+%u") and (k:match("^Set") or k:match("^Get") or k:match("^Register")
			or k:match("^Unregister") or k:match("^Clear") or k:match("^Mark")) then return function() end end
		if k == "Layout" or k == "SetupMenu" then return function() end end
	end })
end
local function editGame()
	_G.table.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
	_G.securecallfunction = function(fn, ...) return fn(...) end
	_G.Mixin = function(t, ...)
		for _, m in ipairs({ ... }) do for k, v in pairs(m) do t[k] = v end end
		return t
	end
	_G.CopyTable = function(t)
		local c = {}
		for k, v in pairs(t) do c[k] = type(v) == "table" and _G.CopyTable(v) or v end
		return c
	end
	_G.GenerateClosure = function(fn, a) return function(...) return fn(a, ...) end end
	_G.IsAltKeyDown = function() return false end
	_G.Enum.EditModeSettingDisplayType = { Dropdown = 0, Checkbox = 1, Slider = 2 }
	_G.EDIT_MODE_MODERN_SYSTEM_MAP = {}
	_G.HEADER_COLON, _G.RESET_TO_DEFAULT, _G.HUD_EDIT_MODE_RESET_POSITION = ":", "Reset To Default", "Reset Position"
	_G.EventRegistry = { _cb = {} }
	function _G.EventRegistry:RegisterCallback(ev, fn, owner)
		self._cb[ev] = self._cb[ev] or {}
		table.insert(self._cb[ev], function(...) fn(owner, ...) end)
	end
	_G.EventRegistry.RegisterFrameEventAndCallback = _G.EventRegistry.RegisterCallback
	function _G.EventRegistry:TriggerEvent(ev, ...) for _, fn in ipairs(self._cb[ev] or {}) do fn(...) end end
	_G.C_EditMode = { GetLayouts = function()
		local l = {}
		for i, n in ipairs(layouts.own) do l[i] = { layoutName = n } end
		return { activeLayout = layouts.active, layouts = l }
	end }
	-- The dialog's widgets are the game's own templates: here they only take what they are given
	_G.CreateUnsecuredObjectPool = function()
		return {
			Acquire = function()
				local o = _G.CreateFrame("Frame")
				function o:SetParent() end
				function o:SetOnClickHandler(fn) self._click = fn end
				function o:Setup(data) self._data = data end
				return o, true
			end,
			ReleaseAll = function() end,
		}
	end
	_G.EditModeManagerFrame = _G.CreateFrame("Frame", "EditModeManagerFrame")
	_G.EditModeManagerFrame:Hide()
	_G.EditModeManagerFrame.SelectSystem = function() end
	_G.EditModeManagerFrame.ShowNewLayoutDialog = function() end
	_G.EditModeManagerFrame.ClearSelectedSystem = function() end
	_G.EditModeManagerFrame.IsSnapEnabled = function() return true end
	_G.EditModeSystemSettingsDialog = _G.CreateFrame("Frame", "EditModeSystemSettingsDialog")
end
local function near(a, b, msg) ok(type(a) == "number" and math.abs(a - b) < 0.01, msg .. ": got=" .. tostring(a) .. " want=" .. tostring(b)) end
local ITEMS = { -- name, quality, vendor price, class, subclass
	[2589] = { "Linen Cloth", 1, 13, 7, 5 }, [765] = { "Silverleaf", 1, 10, 7, 0 }, [2770] = { "Copper Ore", 1, 5, 7, 0 },
	[2318] = { "Light Leather", 1, 15, 7, 6 }, [6291] = { "Raw Brilliant Smallfish", 1, 1, 0, 0 }, [9999] = { "Odd Fin", 1, 2, 0, 0 },
	[2592] = { "Wool Cloth", 1, 33, 7, 5 }, [5500] = { "Strange Dust", 1, 0, 7, 12 }, [3000] = { "Fine Blade", 2, 500, 2, 7 },
	[4000] = { "Broken Fang", 0, 4, 15, 0 }, [7777] = { "Late Hide", 1, 100, 7, 6 },
}
local function link(id) return "|cffffffff|Hitem:" .. id .. "::::::::20:::::|h[" .. ITEMS[id][1] .. "]|h|r" end

-- Logs in. `opts`: forever, locale, db, charDb, away (seconds since the logout), reload, dungeonBook
local function login(opts)
	local isForever = opts.forever ~= false
	local forever = isForever
	local frames, eventListeners, timers, chatLog, hooks = {}, {}, {}, {}, {}
	local state = opts.state or { mono = 1000, epoch = 1700000000, money = 50000, xp = 900, maxXP = 1000, level = 20, units = {}, loot = {},
		zone = "The Barrens", sub = "The Crossroads" }
	state.tickers, state.portraits, state.requested, state.modelFileId = {}, {}, {}, 1
	local env = { state = state, chat = chatLog, ns = {} }
	local function makeRegion()
		local r = { _shown = true, _alpha = 1, _text = "", _w = 120, _h = 14, _points = {} }
		function r:Show() self._shown = true end
		function r:Hide() self._shown = false end
		function r:SetShown(v) self._shown = v and true or false end
		function r:IsShown() return self._shown end
		function r:SetAlpha(a) self._alpha = a end
		function r:GetAlpha() return self._alpha end
		function r:SetPoint(...) self._points[#self._points + 1] = { ... } end
		function r:SetAllPoints() self._allPoints = true end
		function r:ClearAllPoints() self._points = {} end
		function r:SetSize(w, h) self._w, self._h = w, h end
		function r:SetWidth(w) self._w = w end
		function r:SetHeight(h) self._h = h end
		function r:GetSize() return self._w, self._h end
		function r:GetWidth() return self._w end
		function r:GetHeight() return self._h end
		function r:SetTexture(t) self._tex = t; return true end
		function r:GetTexture() return self._tex end
		function r:SetAtlas(a) self._atlas = a; return true end
		function r:SetTexCoord(l, rt, t, b) self._tc = { l, rt, t, b } end
		function r:SetGradient(orient, c1, c2) self._grad = { orient, c1, c2 } end
		function r:SetGradientAlpha(orient, ...) self._gradAlpha = { orient, ... } end
		function r:SetColorTexture() end -- Snap.lua's red lines, as the game's own (check.js forbids it elsewhere)
		function r:SetHorizTile() end
		function r:SetVertTile() end
		function r:SetVertexColor(...) self._vc = { ... } end
		function r:SetBlendMode() end
		function r:SetDesaturated(v) self._grey = v end
		function r:AddMaskTexture() end
		function r:SetFont(f, sz, fl) self._font, self._fontSize, self._fontFlags = f, sz, fl end
		function r:GetFont() return self._font or "Fonts\\FRIZQT__.TTF", self._fontSize or 12, self._fontFlags or "" end
		function r:SetText(t)
			if isHidden(t) then -- allowed; the text cannot be read back then. `state.hidden`: what the player reads
				self._text = t
				if not self._warning then state.hidden[#state.hidden + 1] = REAL[t] end
			else self._text = tostring(t or "") end
			-- Our own warning line: its newest warning is its last line. With a hidden part anywhere, all of it is hidden
			if self._warning and (isHidden(t) or self._text ~= "") then state.warned(isHidden(t) and REAL[t] or self._text, isHidden(t)) end
		end
		function r:ClearText() self._text = "" end
		function r:GetText() return self._text end
		function r:SetTextColor(cr, cg, cb) self._r, self._g, self._b = cr, cg, cb end
		function r:SetShadowOffset() end
		function r:SetShadowColor() end
		function r:SetJustifyH() end
		function r:SetWordWrap() end
		function r:SetMaxLines() end
		function r:SetSpacing() end
		function r:GetStringWidth() return #self._text * 6 end
		function r:GetUnboundedStringWidth() return #self._text * 6 end
		function r:GetStringHeight() return 14 end
		return r
	end

	local function makeFrame(ftype, name, parent, tmpl)
		local f = {
			_type = ftype, _name = name, _parent = parent, _tmpl = tmpl,
			_shown = true, _alpha = 1, _w = 300, _h = 200, _level = 10, _strata = "MEDIUM",
			_scripts = {}, _hooks = {}, _points = {}, _checked = false, _enabled = true,
			_scrollY = 0, _child = nil, _lines = {}, _val = 0, _text = "",
			_left = 100, _top = 700,
		}
		function f:Show()
			local was = self._shown
			self._shown = true
			if not was then
				if self._scripts.OnShow then self._scripts.OnShow(self) end
				for _, fn in ipairs(self._hooks.OnShow or {}) do fn(self) end
			end
		end
		function f:Hide()
			local was = self._shown
			self._shown = false
			if was then
				if self._scripts.OnHide then self._scripts.OnHide(self) end
				for _, fn in ipairs(self._hooks.OnHide or {}) do fn(self) end
			end
		end
		function f:SetShown(v) if v then self:Show() else self:Hide() end end
		function f:IsShown() return self._shown end
		function f:IsVisible()
			local p = self
			while p do
				if p._shown == false then return false end
				p = p._parent
			end
			return true
		end
		function f:GetParent() return self._parent end
		function f:GetSize() return self._w, self._h end
		function f:SetScale(v) self._scale = v end
		function f:GetScale() return self._scale or 1 end
		function f:IsMouseOver() return false end
		function f:SetAlpha(a) self._alpha = a end
		function f:GetAlpha() return self._alpha end
		function f:SetSize(w, h) self._w, self._h = w, h end
		function f:SetWidth(w) self._w = w end
		function f:SetHeight(h) self._h = h end
		function f:GetWidth() return self._w end
		function f:GetHeight() return self._h end
		function f:GetLeft() return self._left end
		function f:GetRight() return self._left + self._w end
		function f:GetTop() return self._top end
		function f:GetBottom() return self._top - self._h end
		function f:GetCenter() return self._left + self._w / 2, self._top - self._h / 2 end
		function f:GetEffectiveScale() return 1 end
		function f:SetPoint(...) self._points[#self._points + 1] = { ... } end
		function f:GetPoint()
			local p = self._points[1]
			if p then return p[1], p[2], p[3], p[4] or 0, p[5] or 0 end
			return "CENTER", nil, "CENTER", 0, 0
		end
		function f:SetAllPoints() self._allPoints = true end
		function f:ClearAllPoints() self._points = {} end
		function f:SetFrameStrata(s) self._strata = s end
		function f:SetFrameLevel(l) self._level = l end
		function f:GetFrameLevel() return self._level end
		function f:SetClampedToScreen() end
		function f:SetClampRectInsets() end
		function f:SetMovable() end
		function f:EnableMouse() end
		function f:EnableMouseWheel() end
		function f:RegisterForClicks() end
		function f:RegisterForDrag() end
		function f:StartMoving() self._onMouse = true end
		function f:StopMovingOrSizing() self._onMouse = false end
		function f:SetUserPlaced() end
		function f:Raise() end
		function f:SetBackdrop(b) self._backdrop = b end
		function f:SetBackdropColor() end
		function f:SetBackdropBorderColor(...) self._border = { ... } end
		function f:SetHitRectInsets() end
		function f:SetEnabled(v) self._enabled = v and true or false end
		function f:IsEnabled() return self._enabled end
		function f:SetChecked(v) self._checked = v and true or false end
		function f:GetChecked() return self._checked end
		function f:SetCheckedTexture() end
		function f:SetNormalTexture() end
		function f:SetPushedTexture() end
		function f:SetHighlightTexture() end
		function f:SetText(t)
			self._text = tostring(t or "")
			if self._scripts.OnTextChanged then self._scripts.OnTextChanged(self) end
		end
		function f:GetText() return self._text end
		function f:SetFont(fn, sz, fl) self._font, self._fontSize, self._fontFlags = fn, sz, fl end
		function f:GetFont() return self._font or "Fonts\\FRIZQT__.TTF" end
		function f:SetTextColor() end
		function f:SetTextInsets() end
		function f:SetAutoFocus() end
		function f:ClearFocus() end
		function f:CreateTexture()
			self._textures = rawget(self, "_textures") or {}
			local r = makeRegion()
			self._textures[#self._textures + 1] = r
			return r
		end
		function f:CreateMaskTexture() return makeRegion() end
		function f:CreateFontString() return makeRegion() end
		function f:CreateAnimationGroup()
			local g = { _scripts = {}, _anims = {} }
			function g:CreateAnimation(kind)
				local a = { _kind = kind }
				for _, k in ipairs({ "FromAlpha", "ToAlpha", "StartDelay", "Duration" }) do a["Set" .. k] = function(self, v) self["_" .. k] = v end end
				self._anims[#self._anims + 1] = a
				return a
			end
			function g:SetScript(ev, fn) self._scripts[ev] = fn end
			function g:Play() self._playing = true end
			function g:Stop() self._playing = false end
			return g
		end
		function f:SetScrollChild(ch) self._child = ch end
		function f:SetVerticalScroll(v) self._scrollY = v end
		function f:GetVerticalScroll() return self._scrollY end
		function f:GetVerticalScrollRange()
			local chH = self._child and self._child._h or 0
			return math.max(0, chH - self._h)
		end
		function f:RegisterCallback() end
		function f:SetVisibleExtentPercentage() end
		function f:SetPanExtentPercentage() end
		function f:SetScrollPercentage() end
		function f:SetMinMaxValues() end
		function f:SetValue(v) self._val = v end
		function f:SetStatusBarTexture() end
		function f:SetStatusBarColor() end
		function f:SetScript(ev, fn) self._scripts[ev] = fn end
		function f:GetScript(ev) return self._scripts[ev] end
		function f:HookScript(ev, fn)
			self._hooks[ev] = self._hooks[ev] or {}
			self._hooks[ev][#self._hooks[ev] + 1] = fn
		end
		function f:RegisterEvent(ev)
			if forever and ev == "COMBAT_LOG_EVENT_UNFILTERED" then
				state.forbiddenEventCalls = state.forbiddenEventCalls or {}
				state.forbiddenEventCalls[#state.forbiddenEventCalls + 1] = "RegisterEvent:" .. ev
			end
			eventListeners[ev] = eventListeners[ev] or {}
			for _, ex in ipairs(eventListeners[ev]) do if ex == self then return end end
			eventListeners[ev][#eventListeners[ev] + 1] = self
		end
		function f:RegisterUnitEvent(ev)
			self:RegisterEvent(ev)
		end
		function f:UnregisterEvent(ev)
			if forever and ev == "COMBAT_LOG_EVENT_UNFILTERED" then
				state.forbiddenEventCalls = state.forbiddenEventCalls or {}
				state.forbiddenEventCalls[#state.forbiddenEventCalls + 1] = "UnregisterEvent:" .. ev
			end
			local list = eventListeners[ev]
			if not list then return end
			for i = #list, 1, -1 do
				if list[i] == self then table.remove(list, i) end
			end
		end
		function f:AddDoubleLine(l, r) self._lines[#self._lines + 1] = tostring(l or "") .. " | " .. tostring(r or "") end
		function f:SetMultiLine() end
		function f:SetMaxLetters() end
		function f:SetFocus() self._focused = true end
		function f:HighlightText() self._highlighted = true end
		-- Tooltip methods
		function f:SetOwner(o) self._owner = o end
		function f:GetOwner() return self._owner end
		function f:ClearLines() self._lines = {}; self._wraps = {} end
		function f:AddLine(txt, _, _, _, wrap)
			local idx = #self._lines + 1
			self._lines[idx] = tostring(txt or "")
			self._wraps[idx] = wrap == true
		end
		function f:SetItemByID(id)
			self._itemID = id
			self:ClearLines()
			self:AddLine("Item #" .. tostring(id))
			if _G.ShoppingTooltip1 and not self.suppressAutomaticCompareItem then
				_G.ShoppingTooltip1:Show()
			end
			return true
		end
		function f:SetHyperlink(lk) self._link = lk; return true end
		function f:ShowCompareItem()
			if _G.ShoppingTooltip1 then _G.ShoppingTooltip1:Show() end
		end
		-- PlayerModel methods
		function f:ClearModel() self._creatureId = nil end
		function f:SetCreature(id)
			self._creatureId = id
			if self._scripts.OnModelLoaded then self._scripts.OnModelLoaded(self) end
		end
		function f:GetModelFileID() return self._creatureId and state.modelFileId or nil end
		function f:SetPortraitZoom(z) self._zoom = z end

		geometry(f, tmpl)
		if name then _G[name] = f end
		frames[#frames + 1] = f
		return f
	end

	for _, k in ipairs({ "NowForeverDB", "NowForeverCharDB", "NowForeverHud", "NowForeverFrame", "NowForeverMinimapButton",
		"NowForeverWarning",
		"EditModeManagerFrame", "EditModeSystemSettingsDialog", "EventRegistry", "EditModeMagnetismManager", "ForeverSnapFrames",
		"C_EditMode", "Enum" }) do _G[k] = nil end
	_G.Enum = {}
	_G.table.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
	_G.tinsert = table.insert
	_G.BackdropTemplateMixin = {}
	_G.UIParent = makeFrame("Frame", "UIParent")
	_G.UIParent:SetSize(1920, 1080)
	_G.Minimap = makeFrame("Frame", "Minimap")
	_G.Minimap:SetSize(140, 140)
	_G.GameTooltip = makeFrame("GameTooltip", "GameTooltip")
	_G.GameFontNormal = makeRegion()
	if not opts.plain then -- the game's font family: a file for each alphabet, the Chinese ones drawn larger
		local files = { roman = { "Fonts\\FRIZQT__.TTF", 12 }, russian = { "Fonts\\FRIZQT___CYR.TTF", 12 }, korean = { "Fonts\\2002.TTF", 12 },
			simplifiedchinese = { "Fonts\\ARKai_T.ttf", 15 }, traditionalchinese = { "Fonts\\blei00d.TTF", 15 } }
		function _G.GameFontNormal:GetFontObjectForAlphabet(alphabet)
			return { GetFont = function() return files[alphabet][1], files[alphabet][2], "" end }
		end
	end
	_G.UISpecialFrames, _G.SlashCmdList = {}, {}
	_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chatLog[#chatLog + 1] = m end }
	-- The game's tabs (Blizzard_SharedXML/Shared/TabSystem), as much of them as a window uses. `opts.plain`: a client
	-- that has neither them nor the portrait frame.
	_G.TabSystemMixin, _G.TabSystemOwnerMixin = nil, nil
	if not opts.plain then
		local Tabs, Owner = {}, {}
		function Tabs:OnLoad() self.tabs = {} end
		function Tabs:AddTab(text)
			local id = #self.tabs + 1
			local b = _G.CreateFrame("Button", nil, self, self.tabTemplate)
			b.Text, b.tabID, b.tabText = makeRegion(), id, text
			function b:UpdateTabWidth() self._tabW = math.min(self._parent.maxTabWidth or 999, #self._text * 7 + 20) end
			b:SetText(text)
			b:UpdateTabWidth()
			b:SetScript("OnClick", function(tab) self:SetTab(tab.tabID, true) end)
			self.tabs[id] = b
			return id
		end
		function Tabs:SetTabSelectedCallback(fn) self.tabSelectedCallback = fn end
		function Tabs:SetTab(id, user)
			if not self.tabSelectedCallback(id, user) then self:SetTabVisuallySelected(id) end
		end
		function Tabs:SetTabVisuallySelected(id) for i, b in ipairs(self.tabs) do b.isSelected = i == id end end
		function Tabs:GetTabButton(id) return self.tabs[id] end
		function Tabs:MarkDirty() self._dirty = (self._dirty or 0) + 1 end
		function Owner:OnLoad() self._tabPages, self._tabCalls = {}, {} end
		function Owner:SetTabSystem(tabs)
			self.tabSystem = tabs
			tabs:SetTabSelectedCallback(function(id, user) return self:SetTab(id, user) end)
		end
		function Owner:AddNamedTab(text, ...)
			local id = self.tabSystem:AddTab(text)
			self._tabPages[id] = { ... }
			return id
		end
		function Owner:SetTabCallback(id, fn) self._tabCalls[id] = fn end
		function Owner:SetTab(id, user)
			self.tabID = id
			for tab, pages in pairs(self._tabPages) do
				for _, page in ipairs(pages) do page:SetShown(tab == id) end
			end
			if self._tabCalls[id] then self._tabCalls[id](user) end
			self.tabSystem:SetTabVisuallySelected(id)
		end
		_G.TabSystemMixin, _G.TabSystemOwnerMixin = Tabs, Owner
	end
	_G.CreateFrame = function(kind, name, parent, tmpl)
		if opts.plain and (tmpl == "PortraitFrameTemplateNoCloseButton" or tmpl == "InsetFrameTemplate" or tmpl == "TabSystemTemplate") then
			error("Couldn't find inherited node: " .. tmpl)
		end
		if name == "NowForeverWarning" and state.noLine then error("no line of our own") end
		local f = makeFrame(kind, name, parent, tmpl)
		if name == "NowForeverWarning" then
			local make = f.CreateFontString
			function f:CreateFontString(...)
				local r = make(self, ...)
				r._warning = true
				return r
			end
		end
		function f:SetDontSavePosition() end
		function f:SetToplevel() end
		if tmpl == "PortraitFrameTemplateNoCloseButton" then
			function f:SetTitle(text) self._title = text end
			function f:SetPortraitToAsset(file) self._portrait = file end
		elseif tmpl == "TabSystemTemplate" then
			for k, v in pairs(_G.TabSystemMixin) do f[k] = v end
		end
		if kind == "PlayerModel" then
			function f:SetUnit(u) self._u = state.units[u] end
			function f:GetDisplayInfo() return self._u and self._u.display or 0 end
		end
		if isForever and f.RegisterEvent then
			local was = f.RegisterEvent
			function f:RegisterEvent(ev)
				if ev:find("^COMBAT_LOG") then
					env.triedCombatLog = true
					error("ADDON_ACTION_FORBIDDEN: " .. ev)
				end
				return was(self, ev)
			end
		end
		return f
	end
	_G.GetBuildInfo = function() return "", "", "", isForever and 16001 or 11509 end
	_G.GetLocale = function() return opts.locale or "enUS" end
	_G.InCombatLockdown = function() return state.combat == true end
	_G.IsInInstance = function() return state.instance ~= nil, state.instance or "none" end
	_G.GetTime = function() return state.mono end
	_G.time = function() return state.epoch end
	_G.date = function(f, at) return f == "%H:%M" and "14:30" or f == "%m-%d %H:%M" and "12-27 14:30" or "2026-12-27 14:30" end
	_G.GetMoney = function() return state.money end
	_G.UnitXP = function() return state.xp end
	_G.UnitXPMax = function() return state.maxXP end
	_G.GetMaxPlayerLevel = function() return 60 end
	_G.GetRealZoneText = function() return state.zone end
	_G.GetSubZoneText = function() return state.sub end
	local function unit(field, fallback)
		return function(u)
			local x = state.units[u]
			if u == "player" and not x then return field == "guid" and "Player-1-ME" or field == "name" and "Me" or fallback end
			if not x then return fallback end
			if x.secret and (field == "guid" or field == "name") then return SECRET end
			return x[field]
		end
	end
	_G.UnitExists = function(u) return state.units[u] ~= nil end
	_G.UnitGUID, _G.UnitName, _G.UnitClassification = unit("guid"), unit("name"), unit("class", "normal")
	_G.UnitIsDead, _G.UnitIsTapDenied = unit("dead", false), unit("tapped", false)
	_G.UnitAffectingCombat = function(u) if u == "player" then return state.combat == true end return unit("combat", false)(u) end
	-- Players, and what the game tells of a fight with them
	_G.UnitIsPlayer = function(u) return u == "player" or (state.units[u] ~= nil and state.units[u].player == true) end
	_G.UnitIsUnit = function(a, b)
		local t = a:match("^(.*)target$")
		if t and state.units[t] then return b == "player" and state.units[t].onMe == true end
		return a == b
	end
	-- The spell a unit casts (`cast`) or channels (`channel`). WoW Forever hides the spell of any unit but ourselves and our pet
	-- (SecretWhenUnitSpellCastRestricted), unless the spell is one it tells (`told`); nothing is cast: nil on both
	local function spellOf(field)
		return function(u)
			local x = state.units[u]
			if x and isForever and x.hiddenNothing then return SECRET end -- should the game hide even that nothing is cast
			if not x or not x[field] then return nil end
			if isForever and not x.told then return hide(x[field]), SECRET, SECRET, SECRET, SECRET, false, SECRET, SECRET, SECRET, 1, 0 end
			return x[field], "", "icon", 0, 1500, false, "Cast-1", false, 133, 1, 0
		end
	end
	_G.UnitCastingInfo, _G.UnitChannelInfo = spellOf("cast"), spellOf("channel")
	_G.UnitFactionGroup = function(u) if u == "player" then return "Horde" end return unit("side")(u) end
	_G.UnitClass = function(u) local c = unit("playerClass")(u) return c, c end
	_G.UnitRace = unit("race")
	local SPELLS = { [8613] = "Skinning", [8618] = "Skinning", [1784] = "Stealth", [5215] = "Prowl", [1856] = "Vanish", [20580] = "Shadowmeld",
		[11392] = "Invisibility", [3680] = "Lesser Invisibility" }
	_G.C_Spell = { GetSpellName = function(id) return SPELLS[id] or "Spell " .. tostring(id) end, GetSpellTexture = function(id) return "icon" .. id end }
	_G.C_UnitAuras = { GetAuraDataByIndex = function(u, i, filter)
		eq(filter, "HELPFUL", "buffs only")
		local x = state.units[u]
		if x and x.secret then return SECRET end
		local name = x and x.buffs and x.buffs[i]
		return name and { name = name } or nil
	end }
	_G.C_PvP = { GetZonePVPInfo = function() return state.pvp or "contested" end }
	_G.UnitIsDeadOrGhost = function(u) if u == "player" then return state.dead == true end return unit("dead", false)(u) end
	_G.UnitCanAttack = function(u) return not (state.units[u] and state.units[u].harmless) end
	state.notices, state.sounds, state.hidden = {}, 0, {}
	_G.SOUNDKIT, _G.ChatTypeInfo, _G.RaidWarningFrame = { RAID_WARNING = 8959, ALARM_CLOCK_WARNING_3 = 12889 }, { RAID_WARNING = {} }, {}
	_G.PlaySound = function(id) state.sounds, state.sound = state.sounds + 1, id end
	_G.ACTION_SWING, _G.ACTION_ENVIRONMENTAL_DAMAGE_FALLING = "Melee", "Falling"
	-- `state.notices`: the warnings the player reads on the screen without a hidden part, `state.hidden`: the ones with one
	-- (and any other hidden text that is shown), `state.last`: the newest of both
	local function plainly(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	local function noticed(text)
		state.notices[#state.notices + 1] = plainly(text)
		state.last = plainly(text)
	end
	function state.warned(text, hidden) -- our own line, which holds the last two: the newest is its last line
		text = text:match("([^\n]*)$")
		if not hidden then return noticed(text) end
		state.hidden[#state.hidden + 1] = text
		state.last = plainly(text)
	end
	_G.UIErrorsFrame = { AddMessage = function(_, text) noticed(text) end } -- where a warning goes that found no other place
	_G.RaidWarningUtil, _G.RaidNotice_AddMessage = nil, nil -- WoW Forever has the old name only as a fallback that may be off
	if isForever then
		-- The raid warning's frame: its lines one under the other. It is the game's alone: what an addon writes into it stays
		-- marked as an addon's, and the game then fails on its next warning with a hidden text (`state.tainted`, which
		-- env.noErrors refuses). Whatever changes the lines tells OnLayoutUpdated. `state.raidWarning()`: somebody's raid
		-- warning, shown by the game; `state.fade()`: its lines are gone
		local rw = _G.RaidWarningFrame
		rw._lines = {}
		function rw:GetLowestMessage() return self._lines[#self._lines] end
		function rw:OnLayoutUpdated() end
		_G.RaidWarningUtil = { AddMessage = function() state.tainted = true end }
		function state.raidWarning()
			rw._lines[#rw._lines + 1] = makeRegion()
			rw:OnLayoutUpdated()
		end
		function state.fade()
			rw._lines = {}
			rw:OnLayoutUpdated()
		end
	else _G.RaidNotice_AddMessage = function(_, text) noticed(text) end end
	_G.GetTargetTradeMoney = function() return state.offered end -- the coin the other one put into the trade; nil: not told
	_G.C_CVar = { GetCVarBool = function() return state.meter ~= nil end }
	_G.C_DamageMeter, _G.C_DeathRecap, _G.C_CombatLog, _G.GetPlayerInfoByGUID = nil, nil, nil, nil
	_G.RAID_CLASS_COLORS, _G.LOCALIZED_CLASS_NAMES_MALE = { ROGUE = { r = 1, g = 0.96, b = 0.41 } }, { ROGUE = "Rogue" }
	_G.CLASS_ICON_TCOORDS = { ROGUE = { 0.5, 0.75, 0, 0.25 } }
	if isForever then
		_G.Enum.DamageMeterType = { DamageTaken = 7 }
		_G.C_DamageMeter = {
			GetAvailableCombatSessions = function()
				local l = {}
				for i in ipairs(state.meter or {}) do l[i] = { sessionID = i, name = "Combat " .. i } end
				if state.reversed then -- the game does not say in which order it lists them
					local r = {}
					for i = #l, 1, -1 do r[#r + 1] = l[i] end
					return r
				end
				return l
			end,
			GetCombatSessionSourceFromID = function(id, kind, who)
				eq(kind, 7, "damage taken")
				eq(who, "Player-1-ME", "our own")
				if state.combat then return { totalAmount = SECRET, combatSpells = SECRET } end
				local spells, total = {}, 0
				for i, d in ipairs(state.meter[id]) do
					total = total + d.amount
					spells[i] = { spellID = 1, totalAmount = d.amount, creatureName = "", combatSpellDetails = { unitName = d[1],
						unitClassFilename = d.class or "", isPet = d.pet == true, isMob = d.mob == true, amount = d.amount } }
				end
				return { totalAmount = total, combatSpells = spells }
			end,
		}
		_G.C_DeathRecap = { GetRecapEvents = function() return state.recap or {} end }
	else
		_G.C_CombatLog = { GetCurrentEventInfo = function() return unpack(state.line, 1, 20) end }
		_G.GetPlayerInfoByGUID = function(guid)
			local x = state.players[guid]
			if x then return "Rogue", "ROGUE", x, x, 2, "", "" end
		end
	end
	_G.UnitLevel = function(u) if u == "player" then return state.level end return unit("level")(u) end
	_G.UnitTokenFromGUID = function(guid) for u, x in pairs(state.units) do if x.guid == guid then return u end end end
	_G.issecretvalue = isHidden
	_G.C_Item = {
		GetItemInfo = function(id)
			local i = ITEMS[id]
			if not i or state.notLoaded == id then return nil end
			return i[1], link(id), i[2], 1, 1, "", "", 20, "", 1, i[3], i[4], i[5]
		end,
		GetItemInfoInstant = function(id) local i = ITEMS[id] if i then return id, "", "", "", 130000 + id, i[4], i[5] end end,
		RequestLoadItemDataByID = function(id) state.requested[id] = true end,
	}
	_G.C_AddOns = { IsAddOnLoaded = function(n) return n == "DungeonBookForever" and opts.dungeonBook == true end }
	_G.GetNumLootItems = function() return #state.loot end
	_G.GetLootSourceInfo = function(i) return unpack(state.loot[i].from or {}) end
	_G.GetLootSlotLink = function(i) return state.loot[i].id and link(state.loot[i].id) end
	_G.GetLootSlotInfo = function(i)
		local s = state.loot[i]
		if s.id then return 1, ITEMS[s.id][1], s.n or 1, nil, ITEMS[s.id][2] end
		return 1, "5 Silver", 0
	end
	_G.IsFishingLoot = function() return state.fishing == true end
	_G.InRepairMode = function() return state.repairMode == true end
	_G.RepairAllItems = function() for _, fn in ipairs(hooks) do fn() end end
	_G.hooksecurefunc = function(a, b, c)
		if a == "RepairAllItems" then hooks[#hooks + 1] = b return end
		local was = a[b]
		a[b] = function(...)
			local r = was(...)
			c(...)
			return r
		end
	end
	_G.SetPortraitTextureFromCreatureDisplayID = function(tex, id) state.portraits[tex] = id end
	_G.ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, { r = 1, g = 1, b = 1 }, { r = 0.1, g = 1, b = 0 } }
	_G.IsShiftKeyDown = function() return state.shift == true end
	_G.IsMouseButtonDown = function() return false end
	_G.GetCursorPosition = function() return 500, 900 end
	_G.C_Texture = { GetAtlasInfo = function() return isForever and {} or nil end }
	_G.C_Timer = {
		After = function(_, fn) timers[#timers + 1] = fn end,
		NewTicker = function(_, fn) state.tickers[#state.tickers + 1] = fn end,
	}
	local strings = isForever and { LOOT_ITEM_SELF = "You receive loot: %s", LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d" }
		or { LOOT_ITEM_SELF = "You receive loot: %s.", LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d." }
	for k, v in pairs(strings) do _G[k] = v end
	env.dot = isForever and "" or "."
	editGame()

	function env.runTimers()
		for _ = 1, 20 do
			local due = timers
			if #due == 0 then return end
			timers = {}
			for _, fn in ipairs(due) do fn() end
		end
	end
	function env.fire(ev, ...)
		for _, f in ipairs({ unpack(eventListeners[ev] or {}) }) do f._scripts.OnEvent(f, ev, ...) end
		env.runTimers()
	end
	function env.pass(seconds) -- time goes by, one tick a second
		for _ = 1, seconds do
			state.mono, state.epoch = state.mono + 1, state.epoch + 1
			for _, fn in ipairs(state.tickers) do fn() end
		end
	end
	function env.click(b, mouse) b._scripts.OnClick(b, mouse or "LeftButton") env.runTimers() end
	function env.tip(b)
		GameTooltip:ClearLines()
		b._scripts.OnEnter(b)
		return table.concat(GameTooltip._lines, "\n")
	end
	function env.slash(t) SlashCmdList.NOWFOREVER(t) env.runTimers() end
	function env.loot(id, n)
		env.fire("CHAT_MSG_LOOT", "You receive loot: " .. link(id) .. (n and "x" .. n or "") .. env.dot)
	end
	function env.now() return NowForeverCharDB.current end
	function env.noErrors()
		for _, m in ipairs(chatLog) do ok(not m:find("Error", 1, true), "no error in the chat: " .. m) end
		ok(not state.tainted, "nothing of ours was written into the game's raid warning")
	end

	for _, file in ipairs(FILES) do
		assert(loadfile(DIR .. "/" .. file))(ADDON, env.ns)
	end
	NowForeverDB, NowForeverCharDB = opts.db, opts.charDb
	env.fire("PLAYER_LOGIN")
	_G.EventRegistry:TriggerEvent("EDIT_MODE_LAYOUTS_UPDATED", _G.C_EditMode.GetLayouts())
	env.fire("PLAYER_ENTERING_WORLD", not opts.reload, opts.reload == true)
	env.noErrors()
	return env
end
-- Logs out and in again
local function again(env, opts, away)
	env.fire("PLAYER_LOGOUT")
	env.state.epoch = env.state.epoch + (away or 5)
	env.state.mono = env.state.mono + (away or 5)
	opts.db, opts.charDb, opts.state = NowForeverDB, NowForeverCharDB, env.state
	return login(opts)
end
local function guid(npc, n) return "Creature-0-3109-1-20-" .. npc .. "-0000" .. (n or 1) end
local function rare(n, more)
	local u = { guid = guid(3270, n), name = "Elder Mystic Razorsnout", class = "rare", level = 15, display = 6121 }
	for k, v in pairs(more or {}) do u[k] = v end
	return u
end
local function cells(grid)
	local n = 0
	for _, c in ipairs(grid.cells) do if c:IsShown() then n = n + 1 end end
	return grid.box:IsShown() and n or 0
end

for _, forever in ipairs({ true, false }) do
	print("--- " .. (forever and "WoW Forever 1.60" or "Classic Era 1.15"))

	print("1. Login: English, an empty session, the window is there")
	local env = login({ forever = forever })
	local ns, s = env.ns, env.now()
	eq(ns.lang, "en", "English on an English game")
	eq(NowForeverDB.lang, nil, "the language is not saved by itself")
	ok(NowForeverHud:IsVisible(), "the window shows")
	eq(NowForeverHud._money._name:GetText(), "Money", "its texts are English")
	eq(cells(NowForeverHud._rares) + cells(NowForeverHud._items), 0, "no empty rows of pictures")
	for name, texts in pairs({ LANG = { "deDE", "en" }, TR = { "trTR", "tr" } }) do
		eq(login({ forever = forever, locale = texts[1] }).ns.lang, texts[2], "language on " .. texts[1])
	end
	env = login({ forever = forever })
	ns, s = env.ns, env.now()
	local hud = NowForeverHud

	print("2. XP, a level, quests")
	env.state.xp = 950
	env.fire("PLAYER_XP_UPDATE", "player")
	eq(s.xp, 50, "XP of a kill")
	env.state.level = 21 -- the level is told first, the bar follows
	env.fire("PLAYER_LEVEL_UP", 21)
	eq(s.xp, 50, "nothing is counted until the bar follows")
	env.state.xp, env.state.maxXP = 30, 1200
	env.fire("PLAYER_XP_UPDATE", "player")
	eq(s.xp, 130, "the rest of the old bar and the new one")
	eq(s.levels, 1, "one level")
	env.fire("QUEST_TURNED_IN", 100, 70, 250)
	env.state.xp = 100
	env.fire("PLAYER_XP_UPDATE", "player")
	eq(s.xp, 200, "a quest's XP is part of the whole")
	eq(s.questXP, 70, "and known apart")
	env.pass(3600)
	local tip = env.tip(hud._xp)
	ok(tip:find("Per hour | 200", 1, true), "XP per hour: " .. tip)
	ok(tip:find("At this pace | 5:30:00", 1, true), "time to the next level")
	ok(tip:find("From kills and exploring | 130", 1, true), "the rest is from kills")
	ok(env.tip(hud._time):find("Mostly in | The Barrens", 1, true), "where most of the time went")
	eq(hud._quests._label:GetText(), "Quests (1)", "the finished quests")
	eq(hud._time._value:GetText(), "1:00:00", "the clock runs")

	print("3. Money: looted, quests, loot value; spending apart")
	env.fire("CHAT_MSG_MONEY", "You loot 3 Silver, 12 Copper")
	env.fire("CHAT_MSG_MONEY", "Your share of the loot is 1 Silver.")
	env.fire("CHAT_MSG_MONEY", "Ragnar loots 5 Gold.")
	eq(s.looted, 412, "only the player's own")
	eq(s.questMoney, 250, "a quest's money")
	env.loot(3000)
	env.loot(4000, 2)
	eq(s.vendor, 508, "what the loot sells for")
	env.fire("CHAT_MSG_LOOT", "You receive item: " .. ("|Hitem:3000|h[Fine Blade]|h") .. env.dot)
	eq(s.vendor, 508, "a thing bought or given is no loot")
	eq(#s.gather, 0, "a sword and grey fangs are no materials")
	local function spend(copper)
		env.state.money = env.state.money - copper
		env.fire("PLAYER_MONEY")
	end
	env.fire("MERCHANT_SHOW")
	env.state.money = env.state.money + 1000 -- sold
	env.fire("PLAYER_MONEY")
	RepairAllItems()
	spend(300)
	spend(40)
	env.state.repairMode = true
	spend(25)
	env.state.repairMode = false
	env.fire("MERCHANT_CLOSED")
	env.pass(5)
	spend(110)
	eq(s.repairs, 325, "repairs")
	eq(s.purchases, 40, "bought")
	eq(s.other, 110, "a flight")
	eq(s.looted + s.questMoney, 662, "spending and selling change nothing of the earnings")
	ok(hud._money._value:GetText():find("^6|T.*62|T"), "the window: 6 silver 62: " .. hud._money._value:GetText())
	tip = env.tip(hud._money)
	ok(tip:find("Repairs", 1, true) and tip:find("Bought from vendors", 1, true) and tip:find("Vendor value of the loot", 1, true), "all in the tooltip")
	env.click(hud._money, "RightButton")
	ok(hud._money._value:GetText():find("^11|T.*70|T") and hud._money._name:GetText() == "Money + loot", "right click counts the loot too")
	env.click(hud._money, "RightButton")

	print("4. Gathered: icon and count")
	env.loot(765, 3)
	env.loot(2770)
	env.loot(765)
	env.loot(2589, 2)
	env.loot(5500)
	env.loot(2318)
	env.state.fishing = true
	env.fire("LOOT_READY", true)
	env.fire("LOOT_CLOSED")
	env.state.fishing = false
	env.loot(9999) -- the line comes after the window
	local kinds = {}
	for _, g in ipairs(s.gather) do kinds[g.id] = g.k .. g.n end
	eq(kinds[765], "herb4", "herbs")
	eq(kinds[2770], "ore1", "ore")
	eq(kinds[2589], "cloth2", "cloth")
	eq(kinds[5500], "reagent1", "reagents")
	eq(kinds[2318], "leather1", "leather")
	eq(kinds[9999], "fish1", "fish")
	eq(cells(hud._items), 6, "six pictures")
	eq(hud._items.cells[1]._count:GetText(), "4", "herbs first, with their count")
	ok(env.tip(hud._items.cells[1]):find("Silverleaf", 1, true), "the item's name")
	env.state.notLoaded = 7777 -- the game does not know the price yet
	local before = s.vendor
	env.loot(7777, 2)
	eq(s.vendor, before, "an unknown price waits")
	ok(env.state.requested[7777], "and is asked for")
	env.state.notLoaded = nil
	env.fire("GET_ITEM_INFO_RECEIVED", 7777, true)
	eq(s.vendor, before + 200, "and is counted when it comes")
	env.fire("GET_ITEM_INFO_RECEIVED", 7777, true)
	eq(s.vendor, before + 200, "once")

	print("5. Rares")
	local function target(u)
		env.state.units.target = u
		env.fire("PLAYER_TARGET_CHANGED")
	end
	-- fought and killed as the target
	local r = rare(1)
	target(r)
	eq(#s.rares, 0, "seeing one is no kill")
	env.state.combat, r.combat = true, true
	env.fire("UNIT_HEALTH", "target")
	r.dead = true
	env.fire("UNIT_HEALTH", "target")
	env.state.combat = false
	env.fire("PARTY_KILL", "Player-1-1", r.guid)
	env.fire("UNIT_DIED", r.guid)
	eq(#s.rares, 1, "killed, counted once")
	eq(s.rares[1].zone .. "/" .. s.rares[1].sub, "The Barrens/The Crossroads", "its place")
	eq(s.rares[1].display, 6121, "its look")
	ok(env.tip(hud._rares.cells[1]):find("not looted", 1, true), "not looted yet")
	eq(env.state.portraits[hud._rares.cells[1]._icon], 6121, "a round portrait")
	-- its loot, beside another corpse's (area loot)
	env.state.loot = { { from = { r.guid, 1 } }, { id = 3000, from = { r.guid, 1 } }, { id = 2589, n = 5, from = { r.guid, 2, guid(3271), 3 } },
		{ id = 2592, from = { guid(3271), 1 } } }
	env.fire("LOOT_READY", true)
	env.fire("LOOT_OPENED", true)
	eq(#s.rares, 1, "still one")
	eq(#s.rares[1].items, 2, "only what is its own")
	eq(s.rares[1].items[2].n, 2, "its share of the cloth, once for both events")
	env.fire("LOOT_CLOSED")
	env.state.loot = { { id = 2318, from = { r.guid, 1 } } }
	env.fire("LOOT_OPENED", true)
	env.fire("LOOT_CLOSED")
	eq(#s.rares[1].items, 2, "its skin is no drop")
	tip = env.tip(hud._rares.cells[1])
	ok(tip:find("Elder Mystic Razorsnout", 1, true) and tip:find("Fine Blade", 1, true) and tip:find("Linen Cloth x2", 1, true)
		and tip:find("The Crossroads, The Barrens", 1, true), "name, place and drops: " .. tip)
	-- somebody else's
	target(rare(2, { tapped = true, combat = true }))
	env.state.units.target.dead = true
	env.state.combat = true
	env.fire("UNIT_HEALTH", "target")
	env.fire("UNIT_DIED", guid(3270, 2))
	env.state.combat = false
	eq(#s.rares, 1, "another player's kill is not counted")
	-- never targeted: known by its number when looted, or by the mouse on its corpse
	target(nil)
	env.state.loot = { { id = 3000, from = { guid(3270, 3), 1 } } }
	env.fire("LOOT_OPENED", true)
	env.fire("LOOT_CLOSED")
	eq(#s.rares, 2, "met before: known by its corpse")
	eq(s.rares[2].name, "Elder Mystic Razorsnout", "with its name")
	env.state.units.mouseover = { guid = guid(5555), name = "Gesharahan", class = "rareelite", dead = true, level = 20 }
	env.state.loot = { { id = 3000, from = { guid(5555), 1 } } }
	env.fire("LOOT_OPENED", true)
	env.fire("LOOT_CLOSED")
	env.state.units.mouseover = nil
	eq(#s.rares, 3, "a new one: by the mouse on its corpse")
	ok(env.tip(hud._rares.cells[3]):find("Rare elite", 1, true), "a rare elite")
	env.state.loot = { { id = 3000, from = { guid(42), 1 } } }
	env.fire("LOOT_OPENED", true)
	env.fire("LOOT_CLOSED")
	eq(#s.rares, 3, "a common creature is none")
	-- hidden values
	target(rare(9, { secret = true }))
	env.fire("PARTY_KILL", SECRET, SECRET)
	env.fire("CHAT_MSG_LOOT", SECRET)
	env.slash("rare")
	target(nil)
	eq(#s.rares, 3, "hidden values are left alone")
	env.noErrors()

	print("6. Reload, a short break, a long one, reset, older sessions")
	local xp = s.xp
	env = again(env, { forever = forever, reload = true })
	hud, s = NowForeverHud, env.now()
	eq(s.xp, xp, "/reload keeps the session")
	eq(cells(hud._rares), 3, "and its rares")
	local elapsed = env.ns.Tracker.elapsed()
	eq(elapsed, 3605, "the time between is not counted")
	env.state.loot = { { id = 3000, from = { guid(3270, 1), 1 } } }
	env.fire("LOOT_OPENED", true)
	env.fire("LOOT_CLOSED")
	eq(#s.rares, 3, "the same corpse after /reload is the same kill")
	env = again(env, { forever = forever }, 600)
	eq(env.now().xp, xp, "ten minutes away: the same session")
	env = again(env, { forever = forever }, 4000)
	eq(env.now().xp, 0, "an hour away: a new one")
	eq(#NowForeverCharDB.sessions, 1, "the old one is on the list")
	eq(NowForeverCharDB.sessions[1].xp, xp, "with what it earned")
	hud = NowForeverHud
	env.click(hud._reset)
	eq(#NowForeverCharDB.sessions, 1, "an empty session is not kept")
	env.fire("CHAT_MSG_MONEY", "You loot 7 Copper")
	env.click(hud._reset)
	eq(#NowForeverCharDB.sessions, 2, "reset puts it on the list")
	eq(env.now().looted, 0, "and starts from zero")
	for i = 1, 60 do
		env.fire("CHAT_MSG_MONEY", "You loot 7 Copper")
		env.slash("new")
	end
	eq(#NowForeverCharDB.sessions, 50, "fifty are kept")

	print("7. The big window")
	env = again(env, { forever = forever, reload = true })
	hud = NowForeverHud
	env.click(hud._sessions)
	local win = NowForeverFrame
	ok(win:IsVisible() and win._page == "sessions", "Sessions opens it")
	eq(UISpecialFrames[1], "NowForeverFrame", "Esc closes it")
	local list = win._sessions
	env.click(list._rows[2])
	ok(win._chosen == NowForeverCharDB.sessions[1], "a click chooses a session")
	local del = list._detail._delete
	ok(del:IsShown(), "it can be deleted")
	env.click(del)
	eq(#NowForeverCharDB.sessions, 50, "the first click asks")
	env.click(del)
	eq(#NowForeverCharDB.sessions, 49, "the second deletes")
	ok(not del:IsShown() and win._chosen == nil, "back at the running one, which has no Delete")
	env.click(hud._settings)
	ok(win._page == "settings" and win._settings:IsShown() and not list:IsShown(), "Settings")
	for _, cb in ipairs(win._settings._checks) do
		cb:SetChecked(not NowForeverDB[cb._key])
		local want = not NowForeverDB[cb._key]
		env.click(cb)
		eq(NowForeverDB[cb._key], want, "setting " .. cb._key)
		cb:SetChecked(not want)
		env.click(cb)
	end
	env.click(win._settings._langs[3])
	eq(hud._money._name:GetText(), "Para", "Turkish at once")
	eq(hud._time._name:GetText(), "Süre", "ü is in the game's font")
	env.click(win._settings._langs[1])
	eq(NowForeverDB.lang, nil, "back to the game's language")
	eq(hud._money._name:GetText(), "Money", "English again")
	env.click(hud._settings)
	ok(not win:IsShown(), "a second click closes it")

	print("8. Many of everything")
	for i = 1, 40 do
		ITEMS[20000 + i] = { "Thing " .. i, 1, 1, 7, 11 }
		env.loot(20000 + i)
		env.fire("PARTY_KILL", "Player-1-1", guid(3270, 100 + i))
	end
	eq(#env.now().rares, 40, "forty rares")
	eq(cells(hud._rares), 12, "two rows of them")
	eq(hud._rares.cells[12]._rest and #hud._rares.cells[12]._rest, 29, "the last says how many more")
	eq(hud._rares.cells[11]._entry, env.now().rares[40], "the newest are shown")
	eq(cells(hud._items), 24, "three rows of materials")
	eq(#hud._items.cells[24]._rest, 17, "and how many more")
	env.tip(hud._items.cells[24])
	env.click(hud._fold)
	eq(cells(hud._rares) + cells(hud._items), 0, "folded: the top row only")
	ok(hud._h < 80, "and small")
	env.click(hud._fold)
	env.slash("sessions")
	env.slash("help")
	env.slash("nonsense")

	print("9. The minimap button")
	local b = NowForeverMinimapButton
	ok(b and b:GetParent() == Minimap and b:IsShown(), "it is at the minimap")
	b._scripts.OnClick(b, "LeftButton")
	ok(not hud:IsVisible() and NowForeverDB.hudShown == false, "a click closes the window")
	b._scripts.OnClick(b, "LeftButton")
	ok(hud:IsVisible(), "and opens it")
	ok(env.tip(b):find("Shift + left click: hide this button", 1, true), "its tooltip says how to hide it")
	env.state.shift = true
	b._scripts.OnClick(b, "LeftButton")
	env.state.shift = false
	ok(not b:IsShown() and hud:IsVisible(), "Shift + left click hides the button only")
	env.slash("minimap")
	ok(b:IsShown(), "/now minimap brings it back")
	env.noErrors()

	print("10. In a dungeon beside Dungeon Book Forever")
	env = again(env, { forever = forever, reload = true, dungeonBook = true })
	hud = NowForeverHud
	env.state.instance = "party"
	env.fire("ZONE_CHANGED_NEW_AREA")
	ok(not hud:IsVisible(), "hidden there")
	env.fire("CHAT_MSG_MONEY", "You loot 9 Copper")
	eq(env.now().looted, 9, "but it goes on counting")
	env.slash("")
	ok(hud:IsVisible(), "the player can open it there")
	env.fire("PLAYER_REGEN_ENABLED")
	ok(hud:IsVisible(), "and it stays")
	env.state.instance = nil
	env.fire("ZONE_CHANGED_NEW_AREA")
	ok(hud:IsVisible(), "outside it shows")
	env.state.instance = "party"
	env.fire("ZONE_CHANGED_NEW_AREA")
	ok(not hud:IsVisible(), "the next dungeon hides it again")
	env = again(env, { forever = forever, reload = true })
	ok(NowForeverHud:IsVisible(), "without Dungeon Book Forever it stays")
	env.state.instance = nil

	print("11. Max level")
	env.state.level, env.state.xp, env.state.maxXP = 60, 0, 0
	env = again(env, { forever = forever }, 9000)
	env.fire("QUEST_TURNED_IN", 1, 5000, 100)
	env.fire("PLAYER_XP_UPDATE", "player")
	eq(env.now().questXP + env.now().xp, 0, "no XP at the last level")
	ok(not env.tip(NowForeverHud._xp):find("next level", 1, true), "and no next one")
	env.noErrors()

	print("12. Edit Mode, with the real LibEditMode")
	layouts.active, layouts.own = 1, { "Raid" }
	env = login({ forever = forever })
	hud, ns = NowForeverHud, env.ns
	local lem = ns.LibEditMode
	local box = lem.frameSelections[hud]
	ok(box, "it has a box")
	eq(box.system:GetSystemName(), "Now Forever", "with its name")
	near(hud:GetRight(), 1700, "its first place")
	env.slash("")
	ok(not hud:IsShown(), "closed")
	EditModeManagerFrame:Show()
	ok(hud:IsVisible(), "Edit Mode shows it")
	box:GetScript("OnMouseDown")(box)
	box:GetScript("OnDragStart")(box)
	hud:ClearAllPoints()
	hud:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 960 - hud._w / 2 + 5, 300)
	box:GetScript("OnDragStop")(box)
	near(hud:GetLeft() + hud._w / 2, 960, "dropped near the middle, it lands in the middle")
	local top = hud:GetTop()
	hud:SetHeight(hud._h + 60)
	near(hud:GetTop(), top, "it grows downwards")
	lem.frameSettings[hud][3].set(nil, 150)
	env.runTimers()
	near(hud:GetTop() * 1.5, top, "larger, its top stays")
	EditModeManagerFrame:Hide()
	ok(not hud:IsShown(), "closed again after Edit Mode")
	env.slash("")
	lem.frameSettings[hud][2].set(nil, true)
	env.fire("PLAYER_REGEN_DISABLED")
	ok(not hud:IsVisible(), "hidden in combat")
	env.fire("PLAYER_REGEN_ENABLED")
	ok(hud:IsVisible(), "back after it")
	lem.frameSettings[hud][2].set(nil, false)
	lem.frameSettings[hud][1].set(nil, "outside")
	env.state.instance = "raid"
	env.fire("ZONE_CHANGED_NEW_AREA")
	ok(not hud:IsVisible(), "outside dungeons and raids")
	env.state.instance = nil
	env.fire("ZONE_CHANGED_NEW_AREA")
	lem.frameSettings[hud][1].set(nil, "always")
	layouts.active = 2
	EventRegistry:TriggerEvent("EDIT_MODE_LAYOUTS_UPDATED", C_EditMode.GetLayouts())
	env.runTimers()
	near((hud:GetLeft() + hud._w / 2) * 1.5, 960, "a layout without a place of its own: the first one the player chose")
	env.slash("place")
	eq(next(NowForeverDB.editPlaces), nil, "/now place forgets them all")
	hud:GetScript("OnDragStart")(hud)
	hud:ClearAllPoints()
	hud:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 100, -100)
	hud:GetScript("OnDragStop")(hud)
	near(NowForeverDB.editPlaces.Raid[3], 150, "dragged by its title, the place is kept")
	env.noErrors()

	print("13. The clock, and hiding in combat")
	env = login({ forever = forever })
	hud, s = NowForeverHud, env.now()
	local full = hud:GetRight()
	env.click(hud._mini)
	ok(hud._clock:IsVisible() and not hud._body:IsVisible(), "only the clock is left")
	eq(hud._w .. "x" .. hud._h, "36x36", "and small")
	near(hud:GetRight(), full, "in the window's corner")
	env.fire("CHAT_MSG_MONEY", "You loot 7 Copper")
	ok(env.tip(hud._clock):find("Money | 7", 1, true), "it counts, and its tooltip says what: " .. env.tip(hud._clock))
	hud._clock:GetScript("OnDragStart")(hud._clock)
	ok(hud._onMouse, "dragging the clock")
	hud:ClearAllPoints()
	hud:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 200, -200)
	hud._clock:GetScript("OnDragStop")(hud._clock)
	ok(not hud._onMouse, "dropped")
	near(hud:GetLeft(), 200, "it stays there")
	env = again(env, { forever = forever, reload = true })
	hud = NowForeverHud
	ok(hud._clock:IsVisible(), "a clock after /reload too")
	near(hud:GetLeft(), 200, "at its place")
	env.click(hud._clock, "RightButton")
	ok(NowForeverFrame:IsVisible() and hud._clock:IsVisible(), "right click: the sessions")
	env.click(hud._clock)
	ok(hud._body:IsVisible() and not hud._clock:IsVisible() and hud._w == 280, "a click opens the window")
	near(hud:GetLeft(), 200, "from the same corner")
	env.click(hud._mini)
	env.slash("")
	ok(hud._body:IsVisible(), "/now opens it from the clock")
	env.slash("settings")
	for _, cb in ipairs(NowForeverFrame._settings._checks) do
		if cb._key == "hideInCombat" then
			ok(not cb:GetChecked(), "hiding in combat is off by default")
			cb:SetChecked(true)
			env.click(cb)
		end
	end
	env.click(hud._mini)
	env.fire("PLAYER_REGEN_DISABLED")
	ok(not hud:IsVisible() and not hud._clock:IsVisible(), "the clock hides in combat")
	env.slash("")
	ok(hud._body:IsVisible(), "opened by hand it shows, in combat too")
	env.slash("")
	ok(not hud:IsVisible() and not NowForeverDB.hudShown, "and can be closed there")
	env.slash("")
	env.fire("PLAYER_REGEN_ENABLED")
	ok(hud:IsVisible(), "after it, it is there")
	env.fire("PLAYER_REGEN_DISABLED")
	ok(not hud:IsVisible(), "the next fight hides it again")
	env.fire("PLAYER_REGEN_ENABLED")
	ok(hud:IsVisible(), "and it comes back")
	env.noErrors()

	print("14. Rares that are not ours")
	env = login({ forever = forever })
	s = env.now()
	local function look(u) env.state.units.target = u env.fire("PLAYER_TARGET_CHANGED") end
	local function open(g)
		env.state.loot = { { id = 2318, from = { g, 1 } } }
		env.fire("LOOT_OPENED", true)
		env.fire("LOOT_CLOSED")
	end
	look(rare(1, { tapped = true, dead = true }))
	open(guid(3270, 1))
	eq(#s.rares, 0, "the corpse of another player's rare")
	look(nil)
	env.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 8618)
	open(guid(3270, 2))
	eq(#s.rares, 0, "skinning one we never saw alive")
	local far = rare(3, { combat = true })
	env.state.combat = true
	look(far)
	env.state.combat, far.combat = false, false
	env.fire("PLAYER_REGEN_ENABLED")
	look(nil)
	env.fire("UNIT_DIED", far.guid)
	eq(#s.rares, 0, "one we ran from, killed by somebody else later")
	far = rare(4, { combat = true })
	env.state.combat = true
	look(far)
	look(nil)
	env.state.combat = false
	env.pass(90)
	env.fire("UNIT_DIED", far.guid)
	eq(#s.rares, 0, "nor when we never saw it go home")
	env.fire("PARTY_KILL", "Player-1-ME", guid(3270, 5))
	env.state.loot = { { id = 3000, from = { guid(3270, 5), 1 } } }
	env.fire("LOOT_OPENED", true)
	env.fire("LOOT_CLOSED")
	env.slash("new")
	open(guid(3270, 5))
	eq(#NowForeverCharDB.sessions[1].rares[1].items, 1, "its skin does not go to the session before")
	eq(#env.now().rares, 0, "nor to the new one")
	for i = 1, 40 do
		env.loot(20000 + i)
		env.fire("PARTY_KILL", "Player-1-ME", guid(3270, 100 + i))
	end
	env.fire("CHAT_MSG_MONEY", "You loot 7 Copper")
	env.slash("new")
	env.slash("sessions")
	win = NowForeverFrame
	env.click(win._sessions._rows[2])
	local d = win._sessions._detail
	local bottom = -d._items.box._points[1][3] + d._items.box._h
	ok(bottom <= d._height - 22, "a full session leaves room for Delete: " .. bottom .. " of " .. d._height)
	env.state.level, env.state.xp, env.state.maxXP = 59, 900, 1000
	env.fire("PLAYER_XP_UPDATE", "player")
	env = login({ forever = forever, state = env.state })
	env.state.level, env.state.xp, env.state.maxXP = 60, 0, 0
	env.fire("PLAYER_LEVEL_UP", 60)
	env.fire("PLAYER_XP_UPDATE", "player")
	eq(env.now().xp, 100, "the last bar is counted once")
	env.noErrors()

	print("15. Wanted: who attacked us")
	env = login({ forever = forever })
	hud, ns = NowForeverHud, env.ns
	ok(not (forever and env.triedCombatLog), "the combat log is never asked for on WoW Forever")
	local list2 = NowForeverCharDB.wanted
	local st = env.state
	st.players = { ["Player-1-STAB"] = "Human", ["Player-1-FRIEND"] = "Orc" }
	local function enemy(name, more)
		local u = { guid = "Player-1-" .. name:upper(), name = name, player = true, side = "Alliance", playerClass = "ROGUE", race = "Human", level = 23 }
		for k, v in pairs(more or {}) do u[k] = v end
		return u
	end
	-- One fight. `by`: { name, amount, mob =, pet =, class = } of what hit us
	local meter = {}
	local function fight(by, during)
		st.combat = true
		env.fire("PLAYER_REGEN_DISABLED")
		for _, hit in ipairs(by) do
			if forever then
				env.fire("UNIT_COMBAT", "player", "WOUND", "", SECRET, 1)
			else
				local flags = hit.mob and 0xa48 or hit.pet and 0x1148 or hit.friend and 0x514 or 0x548
				st.line = { 1, hit.sub or "SPELL_DAMAGE", false, (hit.mob and "Creature-0-1-1-1-5-1" or "Player-1-" .. hit[1]:upper()), hit[1], flags, 0,
					hit.to or "Player-1-ME", "Me", 0x511, 0, 1752, "Sinister Strike", 1, hit.aura }
				env.fire("COMBAT_LOG_EVENT_UNFILTERED")
			end
		end
		if during then during() end
		env.pass(1)
		if forever and st.meter then st.meter[#st.meter + 1] = by end
		st.combat = false
		env.fire("PLAYER_REGEN_ENABLED")
	end
	st.meter = meter
	-- near us, or with us as the target, but no blow
	st.units.nameplate1 = enemy("Lurker", { onMe = true, combat = true })
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	st.units.target = enemy("Lurker")
	env.fire("PLAYER_TARGET_CHANGED")
	fight({ { "Wolf", amount = 5, mob = true } })
	st.units.target = nil
	eq(#list2, 0, "a player near us, or looking at us while a wolf bites, is not listed")
	-- a real attack, from one we saw
	st.units.nameplate2 = enemy("Stab", { onMe = true, combat = true })
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
	fight({ { "Stab", amount = 50, class = "ROGUE" }, { "Stab", amount = 20, class = "ROGUE" }, { "Wolf", amount = 5, mob = true } })
	eq(#list2, 1, "one who hit us")
	local e = list2[1]
	eq(e.name .. "/" .. tostring(e.class) .. "/" .. tostring(e.race) .. "/" .. tostring(e.level), "Stab/ROGUE/Human/23", "who it is")
	eq(e.zone .. "/" .. e.sub .. "/" .. e.count .. "/" .. tostring(e.sure), "The Barrens/The Crossroads/1/true", "where, once, for certain")
	eq(hud._wanted._label:GetText(), "Wanted (1)", "the window says how many")
	env.pass(300)
	st.zone, st.sub = "Durotar", ""
	fight({ { "Stab", amount = 50, class = "ROGUE" } })
	eq(#list2 .. "/" .. e.count .. "/" .. e.zone .. "/" .. tostring(e.sub), "1/2/Durotar/nil", "the second time, elsewhere")
	-- an unseen one
	st.units.nameplate2 = nil
	env.pass(100)
	st.players["Player-1-SHADE"] = "NightElf"
	fight({ { "Shade", amount = 9, class = "ROGUE" } })
	eq(list2[1].name, "Shade", "the latest attack is on top")
	eq(list2[1].level, nil, "its level is not known")
	st.units.mouseover = enemy("Shade", { level = -1, race = "Night Elf" })
	env.fire("UPDATE_MOUSEOVER_UNIT")
	st.units.mouseover = nil
	eq(list2[1].level, -1, "seen after the blow, the rest is filled in")
	-- our own faction: a duel
	env.fire("DUEL_REQUESTED", "Friend")
	st.units.target = enemy("Friend", { side = "Horde", race = "Orc" })
	env.fire("PLAYER_TARGET_CHANGED")
	fight({ { "Friend", amount = 9, class = "ROGUE" } })
	st.units.target = nil
	env.fire("PLAYER_TARGET_CHANGED")
	eq(#list2, 2, "our own faction is not listed")
	-- a battleground
	st.instance = "pvp"
	env.fire("PLAYER_ENTERING_WORLD", false, false)
	env.pass(100)
	fight({ { "Shade", amount = 9, class = "ROGUE" }, { "Arena", amount = 9, class = "ROGUE" } })
	st.instance = nil
	env.fire("PLAYER_ENTERING_WORLD", false, false)
	eq(#list2 .. list2[1].count, "21", "a battleground is not counted")
	if forever then
		-- hidden while the next fight is on
		env.pass(100)
		st.combat = true
		env.fire("PLAYER_REGEN_DISABLED")
		st.meter[#st.meter + 1] = { { "Late", amount = 5, class = "ROGUE" } }
		env.fire("PLAYER_REGEN_ENABLED") -- and at once the next one
		eq(#list2, 2, "closed numbers are left alone")
		st.combat = false
		env.fire("PLAYER_REGEN_ENABLED")
		eq(#list2, 3, "and read when they open")
		-- the meter is off: guessed, and said so
		st.meter = nil
		env.fire("DAMAGE_METER_RESET")
		st.units.nameplate1 = nil
		st.units.nameplate3 = enemy("Maybe", { onMe = true, combat = true })
		st.units.nameplate4 = enemy("Passer", { onMe = false, combat = true })
		st.units.nameplate5 = enemy("Idle", { onMe = true, combat = false })
		for i = 3, 5 do env.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
		fight({ { "Maybe", amount = 1 } })
		eq(#list2 .. list2[1].name .. tostring(list2[1].sure), "4Maybefalse", "without the meter: only the one who fights us, as not certain")
		-- and the death recap makes it certain
		st.units.nameplate3, st.units.nameplate4, st.units.nameplate5 = nil, nil, nil
		st.recap = { { timestamp = 5, sourceName = "Maybe", sourceGUID = "Player-1-MAYBE" }, { timestamp = 4, sourceName = "Wolf", sourceGUID = "Creature-0-1-1-1-5-1" },
			{ timestamp = 3, sourceName = SECRET, sourceGUID = SECRET } }
		env.fire("PLAYER_DEAD")
		eq(#list2 .. tostring(list2[1].sure) .. list2[1].count, "4true1", "the death recap names the killer")
		env.pass(100)
		env.fire("PLAYER_DEAD")
		eq(list2[1].count, 1, "an old recap is not read twice")
	else
		env.pass(100)
		local before2 = #list2
		fight({ { "Thorny", sub = "DAMAGE_SHIELD" } })
		fight({ { "Hunterpet", pet = true, sub = "SWING_DAMAGE" } })
		fight({ { "Stranger", to = "Player-1-OTHER" } })
		fight({ { "Priest", sub = "SPELL_AURA_APPLIED", aura = "BUFF" } })
		eq(#list2, before2, "thorns, a pet, a fight beside us and a buff are no attack")
		st.players["Player-1-SAPPER"] = "Gnome"
		fight({ { "Sapper", sub = "SPELL_AURA_APPLIED", aura = "DEBUFF" } })
		eq(list2[1].name .. list2[1].race, "SapperGnome", "a sap is one")
		st.units.pet = { guid = "Pet-0-1-1-1-5-1" }
		st.players["Player-1-PETKILLER"] = "Dwarf"
		fight({ { "Petkiller", to = "Pet-0-1-1-1-5-1", sub = "SWING_MISSED" } })
		eq(list2[1].name, "Petkiller", "so is a blow at our pet, a miss too")
	end
	-- the page
	env.slash("wanted")
	win = NowForeverFrame
	ok(win._wanted:IsVisible() and win._page == "wanted", "/now wanted")
	local rows = win._wanted._rows
	eq(rows[1]._name:GetText(), list2[1].name, "a row for each")
	ok(win._wanted._note:GetText():find(forever and "damage meter is off" or "Read from the combat log", 1, true), "it says how it is known")
	local stab
	for _, r in ipairs(rows) do if r._entry.name == "Stab" then stab = r end end
	ok(stab._who:GetText() == "Level 23 Human Rogue" and stab._count:GetText() == "2 attacks", "what is known: " .. stab._who:GetText())
	ok(stab._when:GetText():find("^12%-27 14:30  %a"), "when and where, the date short so that the place fits: " .. stab._when:GetText())
	ok(env.tip(stab):find("Last attack | 2026-12-27 14:30", 1, true), "the whole date is in the tooltip")
	ok(env.tip(stab):find("Attacks | 2", 1, true), "its tooltip")
	-- it outlives the session and /reload
	local kept = #list2
	env.slash("new")
	eq(#NowForeverCharDB.wanted, kept, "a new session does not empty it")
	env = again(env, { forever = forever }, 9000)
	eq(#NowForeverCharDB.wanted, kept, "nor does a new day")
	env.fire("PLAYER_REGEN_DISABLED")
	env.fire("PLAYER_REGEN_ENABLED")
	eq(NowForeverCharDB.wanted[1].count, 1, "old fights are not counted again")
	env.click(NowForeverHud._wanted)
	win = NowForeverFrame
	local first = win._wanted._rows[1]
	env.click(first._remove)
	eq(#NowForeverCharDB.wanted, kept, "the first click asks")
	env.click(first._remove)
	eq(#NowForeverCharDB.wanted, kept - 1, "the second removes")
	eq(cells({ cells = win._wanted._rows, box = win._wanted }), kept - 1, "from the page too")
	env.noErrors()

	print("16. Warnings: an enemy has us as the target, or hides near us")
	env = login({ forever = forever })
	st = env.state
	NowForeverCharDB.wanted[1] = { name = "Stab", count = 3, first = 1, last = 1 }
	NowForeverDB.warnWanted = false -- its own scenario is the next one
	local function warned(text)
		local n = 0
		for _, list in ipairs({ st.notices, st.hidden }) do
			for _, m in ipairs(list) do if m:find(text, 1, true) then n = n + 1 end end
		end
		return n
	end
	st.units.nameplate1 = enemy("Stab")
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	env.pass(2)
	eq(#st.notices, 0, "an enemy near us who looks elsewhere: nothing")
	st.units.nameplate1.onMe = true
	env.pass(1)
	eq(warned("Stab [23] targets you (wanted: 3 attacks)"), 1, "he takes us as the target: a warning, and that he is wanted")
	eq(st.sounds .. "/" .. st.sound, "1/8959", "with the raid warning's sound")
	ok(env.chat[#env.chat]:find("targets you", 1, true), "in the chat too")
	env.pass(30)
	eq(#st.notices, 1, "once, for as long as it goes on")
	st.units.nameplate1.onMe = false
	env.pass(5)
	st.units.nameplate1.onMe = true
	env.pass(1)
	eq(#st.notices, 1, "looking away for a moment is not news")
	st.units.nameplate1.onMe = false
	env.pass(25)
	st.units.nameplate1.onMe = true
	env.pass(1)
	eq(#st.notices, 2, "later it is")
	st.units.nameplate2 = enemy("Friend", { side = "Horde", onMe = true })
	st.units.nameplate3 = enemy("Flagless", { onMe = true, harmless = true })
	st.units.nameplate4 = enemy("Ghost", { onMe = true, secret = true, buffs = { "Stealth" } })
	st.units.nameplate5 = { guid = guid(3270, 1), name = "Wolf", onMe = true }
	st.units.nameplate6 = enemy("Corpse", { onMe = true, dead = true })
	for i = 2, 6 do env.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
	env.pass(2)
	eq(#st.notices, 2, "our own faction, one who cannot attack us, a hidden name, a creature and a dead one: nothing")
	st.units.target = enemy("Caster", { onMe = true, level = -1 })
	env.pass(1)
	eq(warned("Caster [??] targets you"), 1, "our own target looks at us; far above our level")
	st.units.target = nil
	-- where nobody can attack, and the settings
	st.units.nameplate1.onMe = false
	env.pass(25)
	st.units.nameplate1.onMe = true
	local n = #st.notices
	st.pvp = "sanctuary"
	env.pass(1)
	st.pvp, st.instance = nil, "pvp"
	env.pass(1)
	st.instance, st.dead = nil, true
	env.pass(1)
	st.dead, NowForeverDB.warnTarget = false, false
	env.pass(1)
	eq(#st.notices, n, "not in a sanctuary, in a battleground, dead, or with the warning off")
	NowForeverDB.warnTarget, NowForeverDB.warnSound = true, false
	local sounds = st.sounds
	env.pass(1)
	eq(#st.notices .. "/" .. st.sounds, (n + 1) .. "/" .. sounds, "on again, without the sound")
	-- hiding
	st.units.nameplate7 = enemy("Sneak", { buffs = { "Mark of the Wild", "Stealth" } })
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
	env.pass(1)
	eq(warned("Sneak [23] is hiding near you: Stealth"), 1, "a hidden one we can see")
	env.pass(10)
	eq(warned("Sneak"), 1, "once")
	st.units.nameplate8 = enemy("Buffed", { buffs = { "Mark of the Wild" } })
	st.units.nameplate9 = enemy("Ally", { side = "Horde", buffs = { "Stealth" } })
	for i = 8, 9 do env.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
	NowForeverDB.warnStealth = false
	st.units.mouseover = enemy("Shade", { buffs = { "Shadowmeld" } })
	env.pass(1)
	NowForeverDB.warnStealth = true
	n = #st.notices
	st.units.mouseover = nil
	env.pass(1)
	eq(#st.notices, n, "other buffs, our own faction and the warning off: nothing")
	if not forever then
		st.players = { ["Player-1-PROWLER"] = "NightElf" }
		st.line = { 1, "SPELL_CAST_SUCCESS", false, "Player-1-PROWLER", "Prowler", 0x548, 0, "", nil, 0, 0, 5215, "Prowl", 1 }
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		st.line[2] = "SPELL_AURA_APPLIED"
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		eq(warned("Prowler is hiding near you: Prowl"), 1, "unseen, but heard in the combat log, once")
		n = #st.notices
		st.line = { 1, "SPELL_CAST_SUCCESS", false, "Player-1-ALLY", "Ally", 0x514, 0, "", nil, 0, 0, 1784, "Stealth", 1 }
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		st.line = { 1, "SPELL_CAST_SUCCESS", false, "Player-1-MAGE", "Mage", 0x548, 0, "", nil, 0, 0, 133, "Fireball", 4 }
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		st.line = { 1, "SPELL_CAST_SUCCESS", false, "Creature-0-1-1-1-5-1", "Cat", 0xa48, 0, "", nil, 0, 0, 5215, "Prowl", 1 }
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		eq(#st.notices, n, "our own faction's, another spell and a beast's prowl: nothing")
	end
	NowForeverDB.warnWanted = true
	env.noErrors()

	print("17. Wanted: one of the list is seen near us; added by hand, with a note")
	env = login({ forever = forever })
	st = env.state
	st.players = { ["Player-1-FAR"] = "Human" }
	local w = NowForeverCharDB.wanted
	w[1] = { name = "Stab", count = 3, first = 1, last = 1 }
	w[2] = { name = "Shade", count = 1, first = 1, last = 1, note = "ganks at the mill" }
	st.units.nameplate1 = enemy("Stab")
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	env.pass(1)
	eq(warned("Wanted nearby: Stab [23] (3 attacks)"), 1, "one of the list comes near: a warning")
	eq(st.sound, 8959, "with the raid warning's sound")
	env.pass(60)
	eq(#st.notices, 1, "once, for as long as he is there")
	st.units.nameplate1.onMe = true
	env.pass(1)
	eq(warned("Stab [23] targets you (wanted: 3 attacks)") .. "/" .. #st.notices, "1/2", "that he takes us as the target is other news")
	st.units.nameplate1 = nil
	env.fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
	env.pass(130)
	st.units.nameplate1 = enemy("Stab")
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	env.pass(1)
	eq(warned("Wanted nearby: Stab"), 2, "gone for a while and back: news again")
	st.units.nameplate2 = enemy("Shade", { onMe = true })
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
	env.pass(1)
	eq(warned("Shade [23] targets you (wanted: 1 attack)") .. "/" .. warned("Wanted nearby: Shade"), "1/0", "one warning says both")
	st.units.nameplate2 = nil
	env.fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
	env.pass(130)
	st.units.mouseover = enemy("Shade")
	env.pass(1)
	eq(warned("Wanted nearby: Shade [23] (1 attack): ganks at the mill"), 1, "with the note we wrote")
	st.units.mouseover = nil
	local n17 = #st.notices
	NowForeverDB.warnWanted = false
	env.pass(130)
	st.units.mouseover = enemy("Shade")
	env.pass(1)
	st.units.mouseover = nil
	eq(#st.notices, n17, "not with the warning off")
	NowForeverDB.warnWanted = true
	if not forever then
		w[3] = { name = "Far", count = 2, first = 1, last = 1 }
		st.line = { 1, "SPELL_CAST_SUCCESS", false, "Player-1-FAR", "Far-Realm", 0x548, 0, "", nil, 0, 0, 133, "Fireball", 4 }
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		eq(warned("Wanted nearby: Far (2 attacks)"), 1, "unseen, but heard in the combat log, once")
		table.remove(w, 3)
	end
	-- by hand
	st.units.target = enemy("Camper", { level = 60 })
	env.fire("PLAYER_TARGET_CHANGED")
	env.slash("wanted add")
	eq(#w .. w[1].name .. w[1].count .. tostring(w[1].manual) .. w[1].level, "3Camper0true60", "/now wanted add lists the target")
	env.pass(2)
	eq(warned("Wanted nearby: Camper"), 0, "one we have just listed is no news")
	env.slash("wanted add")
	eq(#w, 3, "not twice")
	st.units.target = enemy("Friend", { side = "Horde" })
	env.fire("PLAYER_TARGET_CHANGED")
	env.slash("wanted add")
	st.units.target = { guid = guid(3270, 1), name = "Wolf" }
	env.slash("wanted add")
	st.units.target = nil
	env.slash("wanted add")
	eq(#w, 3, "our own faction, a creature and no target: nothing")
	ok(env.chat[#env.chat]:find("Target a player of the other faction first", 1, true), "and it says why")
	env.slash("wanted")
	win = NowForeverFrame
	local row17 = win._wanted._rows[1]
	eq(row17._name:GetText() .. "/" .. row17._count:GetText(), "Camper/added by hand", "its row")
	ok(env.tip(row17):find("Added | ", 1, true) and not env.tip(row17):find("Last attack", 1, true), "its tooltip tells no attack")
	env.click(row17)
	local box = win._wanted._box
	ok(box and box:IsShown(), "a click on the row opens the note's box")
	box:SetText("  camps the |graveyard  ")
	box._scripts.OnEnterPressed(box)
	env.runTimers()
	eq(w[1].note, "camps the graveyard", "the note is kept, trimmed")
	ok(not box:IsShown() and row17._who:GetText():find("camps the graveyard", 1, true), "and shown in the row")
	ok(env.tip(row17):find("camps the graveyard", 1, true), "and in the tooltip")
	env.click(row17)
	box:SetText("")
	box._scripts.OnEnterPressed(box)
	env.runTimers()
	eq(w[1].note, nil, "an empty one takes it away")
	st.units.target = enemy("Second")
	env.fire("PLAYER_TARGET_CHANGED")
	env.click(win._wanted._add)
	eq(#w .. w[1].name, "4Second", "the page's button adds the target")
	-- an attack by one added by hand
	st.meter = {}
	fight({ { "Second", amount = 9, class = "ROGUE" } })
	eq(#w .. w[1].name .. w[1].count, "4Second1", "his first attack counts as one")
	st.units.target = nil
	st.units.nameplate5 = enemy("Fresh")
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
	env.pass(100)
	fight({ { "Fresh", amount = 5, class = "ROGUE" } })
	env.pass(2)
	eq(w[1].name .. "/" .. warned("Wanted nearby: Fresh"), "Fresh/0", "one who has just attacked is listed, and is no news")
	-- the note's box stays with its player when the list changes under it
	local rows17 = win._wanted._rows
	env.click(rows17[1])
	ok(box:IsShown() and box._entry == w[1] and rows17[1]._who:GetText() == "", "the box lies over the row's words")
	env.click(rows17[2])
	ok(box._entry == w[2] and rows17[2]._who:GetText() == "" and rows17[1]._who:GetText() ~= "", "another row: the first has its words back")
	local noted = w[2]
	env.pass(100)
	fight({ { "Shade", amount = 5, class = "ROGUE" } })
	eq(w[1].name .. "/" .. w[3].name, "Shade/" .. noted.name, "a new attack moves the rows")
	ok(box:IsShown() and box._entry == noted and rows17[3]._who:GetText() == "" and rows17[2]._who:GetText() ~= "", "the box moved with its player")
	box:SetText("moved")
	box._scripts.OnEnterPressed(box)
	env.runTimers()
	eq(noted.note, "moved", "and the note goes to the right one")
	env.click(rows17[1])
	env.click(rows17[1]._remove)
	env.click(rows17[1]._remove)
	ok(not box:IsShown(), "its player removed: the box goes")
	env.noErrors()

	print("18. A rare comes into view")
	env = login({ forever = forever })
	st = env.state
	st.units.nameplate1 = rare(1)
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	eq(warned("Rare nearby: Elder Mystic Razorsnout [15]") .. "/" .. tostring(st.sound), "1/12889", "a warning, with the alarm clock's sound")
	ok(env.chat[#env.chat]:find("Rare nearby", 1, true), "in the chat too")
	st.units.mouseover = st.units.nameplate1
	env.fire("UPDATE_MOUSEOVER_UNIT")
	st.units.mouseover = nil
	st.units.nameplate2 = rare(2)
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
	eq(#st.notices, 1, "once for each one, and not for another of its kind at once")
	st.units.nameplate3 = rare(3, { dead = true })
	st.units.nameplate4 = rare(4, { tapped = true })
	st.units.nameplate5 = { guid = guid(3271, 1), name = "Wolf", level = 12 }
	env.pass(130)
	for i = 3, 5 do env.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
	eq(#st.notices, 1, "a corpse, somebody else's and a common creature: nothing")
	NowForeverDB.warnRare = false
	st.units.nameplate6 = rare(6)
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
	eq(#st.notices, 1, "not with the warning off")
	NowForeverDB.warnRare, NowForeverDB.warnSound = true, false
	local sounds18 = st.sounds
	st.units.nameplate7 = rare(7, { class = "rareelite" })
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
	eq(warned("Rare nearby: Elder Mystic Razorsnout [15] (elite)") .. "/" .. st.sounds, "1/" .. sounds18, "later another one: news again, here without the sound")
	NowForeverDB.warnSound = true
	env.noErrors()

	print("19. What happened: the fights that hurt us, and the last blows before a death")
	env = login({ forever = forever })
	st = env.state
	st.players = { ["Player-1-STAB"] = "Human" }
	st.meter = {}
	local fights = NowForeverCharDB.fights
	-- One blow in the combat log. `hit`: { name, amount =, spell =, over =, mob =, world = "Falling" }
	local function logged(hit)
		local line = { 1, "SPELL_DAMAGE", false, "Player-1-" .. hit[1]:upper(), hit[1], 0x548, 0, "Player-1-ME", "Me", 0x511, 0 }
		if hit.mob then line[4], line[6] = "Creature-0-1-1-1-5-1", 0xa48 end
		if hit.world then
			line[2], line[4], line[5], line[6] = "ENVIRONMENTAL_DAMAGE", "", nil, 0
			line[12], line[13], line[14] = hit.world, hit.amount, -1
		elseif hit.spell then
			line[12], line[13], line[14], line[15], line[16] = 1752, hit.spell, 1, hit.amount, hit.over or -1
		else
			line[2], line[12], line[13], line[14] = "SWING_DAMAGE", hit.amount, hit.over or -1, 1
		end
		st.line = line
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
	end
	-- What the damage meter says of the same blows
	local function metered(hits)
		local by, list = {}, {}
		for _, hit in ipairs(hits) do
			local name = hit.world and "" or hit[1]
			if not by[name] then
				by[name] = { name, amount = 0, mob = hit.mob, class = not hit.mob and not hit.world and "ROGUE" or nil }
				list[#list + 1] = by[name]
			end
			by[name].amount = by[name].amount + hit.amount
		end
		st.meter[#st.meter + 1] = list
	end
	-- And the death recap: the latest first
	local function recapped(hits)
		local events = {}
		for i = #hits, 1, -1 do
			local hit = hits[i]
			events[#events + 1] = { timestamp = 500 + st.mono - (hit.ago or 0), event = hit.world and "ENVIRONMENTAL_DAMAGE" or hit.spell and "SPELL_DAMAGE" or "SWING_DAMAGE",
				sourceName = not hit.world and hit[1] or nil, sourceGUID = not hit.world and (hit.mob and "Creature-0-1-1-1-5-1" or "Player-1-" .. hit[1]:upper()) or nil,
				spellName = hit.spell, spellId = hit.spell and 1752 or nil, environmentalType = hit.world, amount = hit.amount, overkill = hit.over or -1 }
		end
		st.recap = events
	end
	-- A fight. `hits` in the order they fall; `wait` on one: seconds before the next. `dies`: "in" the fight, or "after" it ends
	local function battle(hits, dies)
		st.combat = true
		env.fire("PLAYER_REGEN_DISABLED")
		local ago = 0
		for i = #hits, 1, -1 do
			hits[i].ago = ago
			ago = ago + (hits[i - 1] and hits[i - 1].wait or 0)
		end
		for _, hit in ipairs(hits) do
			if not forever then logged(hit) end
			env.pass(hit.wait or 0)
		end
		if forever and st.meter then metered(hits) end
		if dies then recapped(hits) end
		if dies == "in" then env.fire("PLAYER_DEAD") end
		st.combat = false
		env.fire("PLAYER_REGEN_ENABLED")
		if dies == "after" then env.fire("PLAYER_DEAD") end
		env.pass(7)
	end
	battle({})
	eq(#fights, 0, "a fight that did not hurt us is not listed")
	battle({ { "Wolf", amount = 120, mob = true, wait = 5 }, { "Stab", amount = 300, spell = "Sinister Strike", wait = 7 }, { "Wolf", amount = 80, mob = true } })
	local f = fights[1]
	eq(#fights .. "/" .. f.total .. "/" .. #f.by .. "/" .. tostring(f.died), "1/500/2/nil", "one that did: what we took, from how many")
	eq(f.by[1].name .. f.by[1].amount .. f.by[1].kind .. tostring(f.by[1].class), "Stab300playerROGUE", "the most damage first; a player with the class")
	eq(f.by[2].name .. f.by[2].amount .. f.by[2].kind, "Wolf200mob", "then the creature, its blows added up")
	eq(f.zone .. "/" .. tostring(f.seconds), "The Barrens/12", "where, and how long")
	-- a death: the last ten blows
	env.pass(100)
	local deadly = {}
	for i = 1, 9 do deadly[i] = { "Wolf", amount = 10, mob = true } end
	deadly[10] = { "", amount = 300, world = "Falling", wait = 2 }
	deadly[11] = { "Stab", amount = 200, wait = 1 }
	deadly[12] = { "Stab", amount = 400, spell = "Backstab", over = 120 }
	battle(deadly, "in")
	f = fights[1]
	eq(#fights .. "/" .. f.total .. "/" .. tostring(f.died) .. "/" .. tostring(f.partial), "2/990/true/nil", "a death in a fight is that fight's")
	eq(f.by[1].name .. f.by[1].amount .. "," .. f.by[2].name .. f.by[2].amount .. tostring(f.by[2].kind) .. "," .. f.by[3].name .. f.by[3].amount,
		"Stab600,300nil,Wolf90", "who did it, the world's part without a name")
	eq(#f.last, 10, "the last ten blows, of twelve")
	local b1, b2, b3 = f.last[1], f.last[2], f.last[3]
	eq(b1.name .. "/" .. b1.spell .. "/" .. b1.amount .. "/" .. b1.over .. "/" .. ("%.1f"):format(b1.ago), "Stab/Backstab/400/120/0.0", "the blow that killed comes first")
	eq(b2.name .. "/" .. b2.spell .. "/" .. b2.amount .. "/" .. tostring(b2.over) .. "/" .. ("%.1f"):format(b2.ago), "Stab/Melee/200/nil/1.0", "then the one before it, a second earlier")
	eq(tostring(b3.name) .. "/" .. b3.spell .. "/" .. ("%.1f"):format(b3.ago), "nil/Falling/3.0", "a fall has no name")
	eq(f.last[10].name, "Wolf", "down to the tenth")
	local said = false
	for _, m in ipairs(env.chat) do said = said or m:find("You died. The last blow: Stab, Backstab, 400. More: /now recap", 1, true) ~= nil end
	ok(said, "one line in the chat")
	-- the page
	env.slash("recap")
	win = NowForeverFrame
	local page19 = win._recap
	local d19 = page19._detail
	ok(page19:IsVisible() and win._page == "recap", "/now recap")
	-- What the page says of the fight it shows: which one, its sum, the words that choose a list, the lines of the list.
	-- A line: "+ " with the tombstone, the damage ("!" where it is written large), the name, the smaller line
	local function detail()
		local d = NowForeverFrame._recap._detail
		local lines = { d._count:GetText(), d._title:GetText(), d._summary:GetText() }
		for _, tab in ipairs({ d._tabBlows, d._tabBy }) do
			if tab:IsShown() then lines[#lines + 1] = "[" .. tab._label:GetText() .. "]" end
		end
		for _, r in ipairs(d._rows) do
			if r:IsShown() then
				lines[#lines + 1] = (r._tomb:IsShown() and "+ " or "") .. (r._large:IsShown() and r._large:GetText() .. "!" or r._amount:GetText())
					.. "  " .. r._name:GetText() .. "  " .. r._sub:GetText()
			end
		end
		if d._none:IsShown() then lines[#lines + 1] = d._none:GetText() end
		return table.concat(lines, "\n")
	end
	local function has(text, wants, why)
		for _, want in ipairs(wants) do ok(("\n" .. text .. "\n"):find(want, 1, true), why .. ": " .. want .. "\n" .. text) end
	end
	local text19 = detail()
	has(text19, { "2 / 2", "The Barrens  14:30", "You died", "990 damage", "[The last blows]", "[Attackers (3)]", "\n+ -400!  Backstab  Stab\n",
		"\n-200  Melee  Stab\n", "\n-300  Falling  \n", "\n-10  Melee  Wolf\n" }, "a death opens on its last blows, as the game's own recap tells them")
	ok(not text19:find("attackers", 1, true) and not d19._none:IsShown(), "and nothing else")
	local shown19 = 0
	for _, r in ipairs(d19._rows) do shown19 = shown19 + (r:IsShown() and 1 or 0) end
	eq(shown19, 10, "all ten blows are open")
	eq(d19._rows[1]._icon._tex .. "," .. d19._rows[2]._icon._tex .. "," .. d19._rows[3]._icon._tex,
		"icon1752,icon6603,Interface\\Icons\\Spell_Magic_FeatherFall", "a blow has the picture of its spell, of a swing, of a fall")
	local tip19 = env.tip(d19._rows[1])
	ok(tip19:find("Backstab", 1, true) and tip19:find("By | Stab", 1, true) and tip19:find("Damage | 400", 1, true) and tip19:find("Overkill | 120", 1, true)
		and tip19:find("The blow that killed you.", 1, true), "the rest of a blow is in its tooltip: " .. tip19)
	ok(env.tip(d19._rows[2]):find("1.0 s before you died.", 1, true), "how long before the death too")
	-- the other word: who hit us
	env.click(d19._tabBy)
	text19 = detail()
	has(text19, { "[The last blows]", "[Attackers (3)]", "\n-600!  Stab  Rogue, 61%\n", "\n-300  Unknown  30%\n", "\n-90  Wolf  Creature, 9%\n" }, "the other word lists who hit us")
	ok(not text19:find("Backstab", 1, true) and not text19:find("+ ", 1, true), "in place of the blows: " .. text19)
	eq(d19._rows[1]._icon._tex .. "," .. d19._rows[3]._icon._tex, "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes,Interface\\Icons\\INV_Misc_MonsterClaw_04",
		"a player has the picture of the class, a creature its own")
	eq(env.tip(d19._rows[1]), "", "an attacker's line has no more to tell")
	env.click(d19._tabBlows)
	ok(detail():find("+ -400!  Backstab  Stab", 1, true), "and back")
	-- the arrows
	ok(d19._older:IsEnabled() and not d19._newer:IsEnabled(), "from the latest the arrow goes back only")
	env.click(d19._tabBy)
	env.click(d19._older)
	text19 = detail()
	has(text19, { "1 / 2", "500 damage   |   00:12", "[Attackers (2)]", "\n-300!  Stab  Rogue, 60%\n", "\n-200  Wolf  Creature, 40%\n" }, "the arrow shows the fight before it")
	ok(not text19:find("You died", 1, true) and not text19:find("last blows", 1, true), "one we lived through has its attackers only: " .. text19)
	ok(not d19._older:IsEnabled() and d19._newer:IsEnabled(), "from the oldest it goes forward only")
	env.click(d19._newer)
	ok(detail():find("2 / 2", 1, true) and detail():find("+ -400!  Backstab  Stab", 1, true), "another fight opens on its own list again: " .. detail())
	env.click(d19._older)
	env.slash("recap")
	ok(detail():find("990 damage", 1, true), "opened again, it shows the latest")
	ok(not page19._note:IsShown(), "nothing to say of the meter")
	-- died as the fight ended, and a fall with no fight at all
	env.pass(100)
	battle({ { "Stab", amount = 700, spell = "Eviscerate" } }, "after")
	f = fights[1]
	eq(#fights .. "/" .. f.total .. "/" .. tostring(f.died) .. "/" .. f.last[1].spell, "3/700/true/Eviscerate", "a death as the fight ends is that fight's too")
	env.pass(100)
	local fall = { { "", amount = 900, world = "Falling" } }
	fall[1].ago = 0
	if not forever then logged(fall[1]) end
	recapped(fall)
	env.fire("PLAYER_DEAD")
	env.pass(4)
	f = fights[1]
	eq(#fights .. "/" .. f.total .. "/" .. tostring(f.died) .. "/" .. f.last[1].spell .. "/" .. f.by[1].name, "4/900/true/Falling/", "a fall to death, with no fight")
	eq(f.partial, forever and true or nil, "where only the death recap tells, it is said")
	if forever then
		-- the meter is off: deaths only
		env.pass(100)
		st.meter = nil
		env.fire("DAMAGE_METER_RESET")
		battle({ { "Stab", amount = 50 } })
		eq(#fights, 4, "without the meter a fight we lived through is not seen")
		battle({ { "Stab", amount = 450, spell = "Backstab" } }, "in")
		f = fights[1]
		eq(#fights .. "/" .. f.total .. "/" .. tostring(f.partial) .. "/" .. f.by[1].name .. f.by[1].kind, "5/450/true/Stabplayer", "a death is, from its recap")
		env.slash("recap")
		ok(page19._note:IsShown() and page19._note:GetText():find("damage meter is off", 1, true), "and the page says why")
		ok(detail():find("450 damage (the last blows)", 1, true), "and that the sum is of the last blows")
		st.meter = {}
		env.fire("DAMAGE_METER_RESET")
		-- the game lists its fights the other way round: a death is still its fight's
		env.pass(100)
		battle({ { "Wolf", amount = 30, mob = true } })
		st.reversed = true
		battle({ { "Stab", amount = 60, spell = "Backstab" } }, "in")
		st.reversed = nil
		f = fights[1]
		eq(#fights .. "/" .. f.total .. "/" .. tostring(f.died) .. "/" .. tostring(f.partial), "7/60/true/nil", "in whatever order the meter lists them")
		-- a death the recap tells nothing of
		env.pass(100)
		st.combat = true
		env.fire("PLAYER_REGEN_DISABLED")
		st.meter[#st.meter + 1] = { { "Stab", amount = 77, class = "ROGUE" } }
		env.fire("PLAYER_DEAD") -- the recap is still the last death's
		st.combat = false
		env.fire("PLAYER_REGEN_ENABLED")
		env.pass(7)
		f = fights[1]
		eq(#fights .. "/" .. f.total .. "/" .. tostring(f.died) .. "/" .. #f.last, "8/77/true/0", "is a death all the same")
		env.slash("recap")
		ok(detail():find("You died", 1, true) and detail():find("The game gave no last blows.", 1, true), "and the page says so")
	else
		-- a fall we live through, and our own spell
		env.pass(100)
		logged({ "", amount = 40, world = "Falling" })
		eq(#fights, 4, "still open")
		env.pass(7)
		eq(#fights .. "/" .. fights[1].total .. "/" .. tostring(fights[1].died), "5/40/nil", "a fall we live through ends by itself")
		env.runTimers() -- the open page is painted a moment after the fight is kept
		ok(detail():find("5 / 5", 1, true) and detail():find("40 damage", 1, true) and not detail():find("00:", 1, true),
			"the open page shows it, and it took no time worth telling: " .. detail())
		st.line = { 1, "SPELL_DAMAGE", false, "Player-1-STAB", "Stab", 0x548, 0, "Player-1-OTHER", "Other", 0x511, 0, 1752, "Sinister Strike", 1, 99, -1 }
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		st.line = { 1, "SPELL_MISSED", false, "Player-1-STAB", "Stab", 0x548, 0, "Player-1-ME", "Me", 0x511, 0, 1752, "Sinister Strike", 1, "DODGE" }
		env.fire("COMBAT_LOG_EVENT_UNFILTERED")
		env.pass(7)
		eq(#fights, 5, "a blow at somebody else, and one that missed: nothing")
		-- a poison that goes on when the fight is over
		env.pass(100)
		battle({ { "Stab", amount = 100, spell = "Deadly Poison" } })
		for _ = 1, 4 do
			logged({ "Stab", amount = 7, spell = "Deadly Poison" })
			env.pass(4)
		end
		env.pass(7)
		eq(#fights .. "/" .. fights[1].total .. "/" .. fights[1].by[1].amount, "6/128/128", "its ticks are that fight's, not fights of their own")
		env.pass(100)
		battle({ { "Stab", amount = 100, spell = "Deadly Poison" } })
		logged({ "Stab", amount = 500, spell = "Deadly Poison", over = 20 })
		env.fire("PLAYER_DEAD")
		env.pass(7)
		f = fights[1]
		eq(#fights .. "/" .. f.total .. "/" .. tostring(f.died) .. "/" .. f.last[1].amount, "7/600/true/500", "and a tick that kills makes it the fight we died in")
	end
	-- kept, and not read twice
	local kept19 = #fights
	env = again(env, { forever = forever })
	st, fights = env.state, NowForeverCharDB.fights
	eq(#fights, kept19, "it outlives a /reload")
	env.fire("PLAYER_REGEN_DISABLED")
	env.fire("PLAYER_REGEN_ENABLED")
	env.pass(7)
	eq(#fights, kept19, "old fights are not listed again")
	-- a /reload in the middle of a fight: the numbers are closed when we come back
	local stab19 = env.ns.Wanted.find("Stab")
	local attacks19 = stab19 and stab19.count
	st.combat = true
	env.fire("PLAYER_REGEN_DISABLED")
	env = again(env, { forever = forever })
	st, fights = env.state, NowForeverCharDB.fights
	if forever then st.meter[#st.meter + 1] = { { "Wolf", amount = 5, mob = true } } else logged({ "Wolf", amount = 5, mob = true }) end
	st.combat = false
	env.fire("PLAYER_REGEN_ENABLED")
	env.pass(7)
	eq(#fights .. "/" .. fights[1].total, (kept19 + 1) .. "/5", "after a /reload in a fight only that fight is news")
	stab19 = env.ns.Wanted.find("Stab")
	eq(stab19 and stab19.count, attacks19, "and nobody of the old fights attacked us again")
	-- a death nothing is known of
	env.pass(100)
	env.fire("PLAYER_DEAD")
	env.pass(7)
	f = fights[1]
	eq(#fights .. "/" .. tostring(f.died) .. "/" .. #f.last .. "/" .. tostring(f.partial), (kept19 + 2) .. "/true/0/true", "a death nothing is known of is listed as one")
	env.slash("recap")
	local sum19 = NowForeverFrame._recap._detail._summary:GetText()
	ok(sum19:find("You died", 1, true) and not sum19:find("damage", 1, true), "with no sum made up: " .. sum19)
	ok(detail():find("The game gave no last blows.", 1, true), "no blows either")
	env.click(NowForeverFrame._recap._detail._tabBy)
	ok(detail():find("[Attackers (0)]", 1, true) and detail():find("The game did not say who hit you.", 1, true), "and nobody blamed: " .. detail())
	for i = 1, 40 do battle({ { "Wolf", amount = i, mob = true } }) end
	eq(#fights .. "/" .. fights[1].total, "30/40", "the last thirty are kept")
	-- many attackers: a line each
	env.pass(100)
	local crowd = {}
	for i = 1, 7 do crowd[i] = { "Foe" .. i, amount = 10 * i, mob = true } end
	battle(crowd, "in")
	env.slash("recap")
	text19 = detail()
	has(text19, { "30 / 30", "[Attackers (7)]", "\n+ -70!  Melee  Foe7\n", "\n-10  Melee  Foe1\n" }, "the blows of the crowd")
	local d19b = NowForeverFrame._recap._detail
	env.click(d19b._tabBy)
	text19 = detail()
	has(text19, { "\n-70!  Foe7  Creature, 25%\n", "\n-20  Foe2  Creature, 7%\n", "\n-10  Foe1  Creature, 4%\n" }, "and every one of the crowd")
	eq(d19b._child._h, 7 * 34, "the list is as long as its lines, to scroll where it does not fit")
	env.noErrors()

	print("20. The gathered materials are emptied or hidden apart from the session")
	env = login({ forever = forever })
	hud, s = NowForeverHud, env.now()
	ok(not hud._itemsHead:IsShown(), "nothing gathered: no row for it")
	env.fire("CHAT_MSG_MONEY", "You loot 7 Copper")
	env.loot(765, 4)
	env.loot(2589, 2)
	eq(cells(hud._items), 2, "two materials")
	ok(hud._itemsHead:IsShown(), "under a row of their own")
	eq(hud._itemsShown._label:GetText(), "Gathered (2)", "which counts them")
	local vendor20, high20 = s.vendor, hud._h
	env.click(hud._itemsReset)
	eq(cells(hud._items), 0, "its button empties the list")
	ok(not hud._itemsHead:IsShown() and hud._h < high20, "and the row goes with it")
	eq(s.looted .. "/" .. s.vendor .. "/" .. #s.gather, "7/" .. vendor20 .. "/2", "the session goes on with what it earned and gathered")
	env.loot(765, 3)
	eq(cells(hud._items), 1, "what comes next is listed")
	eq(hud._items.cells[1]._count:GetText(), "3", "counted from zero")
	local tip20 = env.tip(hud._items.cells[1])
	ok(tip20:find("Since the reset | 3", 1, true) and tip20:find("This session | 7", 1, true), "its tooltip has both numbers")
	env.click(hud._itemsShown)
	eq(cells(hud._items), 0, "a click on the word hides them")
	ok(hud._itemsHead:IsShown() and NowForeverDB.hudItems == false, "the row stays, to bring them back")
	ok(env.tip(hud._itemsShown):find("show the list", 1, true), "and says so")
	ok(hud._h < high20, "the window is lower")
	env.loot(2770)
	eq(hud._itemsShown._label:GetText(), "Gathered (2)", "hidden, they are still counted")
	env = again(env, { forever = forever, reload = true })
	hud, s = NowForeverHud, env.now()
	eq(cells(hud._items), 0, "hidden after a /reload too")
	env.click(hud._itemsShown)
	eq(cells(hud._items), 2, "a second click shows them")
	eq(hud._items.cells[1]._count:GetText(), "3", "and the list is still the one since it was emptied")
	env.click(hud._fold)
	ok(not hud._itemsHead:IsShown(), "folded: no row either")
	env.click(hud._fold)
	env.slash("sessions")
	eq(cells(NowForeverFrame._sessions._detail._items), 3, "the session's record has them all")
	env.slash("new")
	local old20 = NowForeverCharDB.sessions[1]
	eq(#old20.gather .. "/" .. old20.gather[1].n .. "/" .. tostring(old20.gather[1].h), "3/7/nil", "and keeps them when it ends")
	ok(not hud._itemsHead:IsShown(), "a new session has none")
	env.noErrors()

	print("21. The big window is the family's: the game's frame and tabs; a session's numbers as the small window's")
	env = login({ forever = forever })
	hud, s = NowForeverHud, env.now()
	env.state.xp = 1000
	env.fire("PLAYER_XP_UPDATE", "player")
	env.fire("CHAT_MSG_MONEY", "You loot 30 Silver")
	env.loot(2589, 2)
	env.pass(1800)
	env.slash("new")
	env.state.zone = "Ashenvale"
	env.fire("CHAT_MSG_MONEY", "You loot 5 Silver")
	env.pass(60)
	env.click(hud._sessions)
	win = NowForeverFrame
	eq(win._chrome._title, "Now Forever v" .. env.ns.VERSION, "the title bar has the name and the version")
	eq(win._chrome._portrait, "Interface\\AddOns\\NowForever\\Media\\Logo", "the logo is the portrait")
	eq(win._w .. "x" .. win._h, "614x540", "its size")
	local tabs21 = win._inset.TabSystem.tabs
	local function tabNames()
		local names = {}
		for i, b in ipairs(tabs21) do names[i] = (b.isSelected and "[" .. b:GetText() .. "]" or b:GetText()) end
		return table.concat(names, " ")
	end
	eq(tabNames(), "[Sessions] Wanted What happened Settings", "the game's tabs, the first chosen")
	ok(win._sessions:IsVisible() and not win._wanted:IsShown() and not win._recap:IsShown() and not win._settings:IsShown(),
		"one page at a time")
	ok(tabs21[1]._tabW <= math.floor(564 / 4), "four tabs never get wider than the window")
	eq(win._inset.TabSystem.minTabWidth, 104, "and each has room for its words")
	env.click(tabs21[2])
	eq(tabNames(), "Sessions [Wanted] What happened Settings", "a click on a tab chooses it")
	ok(win._wanted:IsVisible() and not win._sessions:IsShown() and win._page == "wanted", "and shows its page")
	env.click(hud._settings)
	eq(tabNames(), "Sessions Wanted What happened [Settings]", "the small window's words choose a tab too")
	env.click(win._settings._langs[3])
	eq(tabNames(), "Oturumlar Arananlar Bana ne oldu [Ayarlar]", "another language: the same tabs with new words")
	ok(win._settings:IsVisible() and win._inset.TabSystem._dirty, "still on its page, the tabs laid out again")
	env.click(win._settings._langs[1])
	eq(tabNames(), "Sessions Wanted What happened [Settings]", "and back")
	env.click(tabs21[1])
	local page21, d21 = win._sessions, win._sessions._detail
	-- the coins are pictures in the text: here they are words
	local function words21(text) return (text:gsub("|TInterface\\MoneyFrame\\UI%-(%a+)Icon[^|]*|t", " %1")) end
	local function row21(r)
		return words21(r._top:GetText() .. " / " .. r._bottom:GetText() .. " / " .. r._time:GetText() .. " / " .. r._sum:GetText())
	end
	eq(row21(page21._rows[1]), "This session / Ashenvale / 01:00 / 0 XP   5 Silver", "the running one: where, how long, what it brought")
	eq(row21(page21._rows[2]), "The Barrens / 12-27 14:30 / 30:00 / 100 XP   30 Silver", "an older one: where and when, the date short")
	ok(page21._rows[2]._bottom._w >= 40 and page21._rows[2]._bottom._w <= 232 - 12 - 8, "the date's room is what the numbers leave")
	local function detail21()
		local out = { d21._head:GetText() .. " / " .. d21._when:GetText() }
		for _, t in ipairs({ d21._time, d21._xp, d21._money }) do
			out[#out + 1] = t._name:GetText() .. ": " .. t._value:GetText() .. " (" .. t._pace:GetText() .. ")"
		end
		for _, l in ipairs(d21._lines) do
			if l[1]:IsShown() then out[#out + 1] = l[1]:GetText() .. ": " .. l[2]:GetText() end
		end
		return words21(table.concat(out, "\n"))
	end
	local now21 = detail21()
	ok(now21:find("This session / Ashenvale", 1, true), "the running session's head: " .. now21)
	ok(now21:find("Time: 01:00 (started 14:30)", 1, true), "its time, and when it began")
	ok(now21:find("Money: 5 Silver (3 Gold / hour)", 1, true), "the money as the small window counts it, with its pace: " .. now21)
	ok(not d21._delete:IsShown(), "the running one cannot be deleted")
	env.click(page21._rows[2])
	local old21 = detail21()
	ok(old21:find("The Barrens / 2026-12-27 14:30", 1, true), "an older session's head: " .. old21)
	ok(old21:find("Time: 30:00 (14:30 - 14:30)", 1, true), "from when to when")
	ok(old21:find("XP: 100 (200 / hour)", 1, true), "XP and its pace")
	ok(old21:find("Money: 30 Silver (60 Silver / hour)", 1, true), "coin only, as the small window is set")
	ok(old21:find("Quests finished: 0", 1, true) and old21:find("Vendor value of the loot: 26 Copper", 1, true)
		and old21:find("Spent (not taken off): 0 Copper", 1, true), "three lines for the rest")
	ok(not old21:find("level", 1, true), "no word about levels without one")
	eq(cells(d21._items), 1, "what it gathered")
	local xpTip21, moneyTip21 = env.tip(d21._xp), words21(env.tip(d21._money))
	ok(xpTip21:find("Per hour | 200", 1, true) and not xpTip21:find("next level", 1, true), "the XP tooltip of a past session: " .. xpTip21)
	ok(moneyTip21:find("Looted | 30 Silver", 1, true) and not moneyTip21:find("Right click", 1, true), "the money's parts, no right click here")
	ok(env.tip(d21._time):find("Ended | ", 1, true), "when it ended")
	NowForeverDB.withLoot = true
	env.click(page21._rows[2])
	ok(detail21():find("Money + loot: 30 Silver 26 Copper (60 Silver 52 Copper / hour)", 1, true),
		"with the loot's value, when the setting says so: " .. detail21())
	NowForeverDB.withLoot = false
	env.click(page21._rows[1])
	ok(env.tip(d21._xp):find("To the next level", 1, true), "the running session's XP tooltip keeps the next level")
	env.state.level = 21
	env.fire("PLAYER_LEVEL_UP", 21)
	env.state.xp, env.state.maxXP = 40, 1200
	env.fire("PLAYER_XP_UPDATE", "player")
	env.click(page21._rows[1])
	eq(d21._xp._name:GetText(), "XP  (+1 level)", "a level is told beside the XP")
	env.click(win._settings._langs[3])
	env.click(tabs21[1])
	eq(d21._xp._name:GetText() .. " / " .. d21._xp._pace:GetText():match("/ %a+"), "XP  (+1 seviye) / / saat", "in Turkish too")
	env.click(win._settings._langs[1])
	env.click(tabs21[1])
	env.click(win._close)
	ok(not win:IsShown(), "the game's close button closes it")
	env.noErrors()
	-- a client that has neither the portrait frame nor the tabs
	env = login({ forever = forever, plain = true })
	hud = NowForeverHud
	env.click(hud._sessions)
	win = NowForeverFrame
	ok(win:IsVisible() and win._sessions:IsVisible() and win._chrome == nil, "without the game's frame the window still opens")
	eq(win._tabs.sessions._label:GetText() .. "/" .. win._tabs.wanted._label:GetText(), "Sessions/Wanted", "with words as tabs")
	env.click(win._tabs.recap)
	ok(win._recap:IsVisible() and not win._sessions:IsShown() and win._page == "recap", "which choose the pages")
	env.click(win._tabs.settings)
	env.click(win._settings._langs[3])
	eq(win._tabs.settings._label:GetText(), "Ayarlar", "and take the new language")
	env.click(win._settings._langs[1])
	env.click(hud._settings)
	ok(not win:IsShown(), "a second click closes it")
	env.noErrors()

	print("22. A player's name in another alphabet is written in the game's font for it, not as boxes")
	local LATIN, CYRILLIC = "Fonts\\FRIZQT__.TTF", "Fonts\\FRIZQT___CYR.TTF"
	local ivan = "\208\152\208\178\208\176\208\189 \208\162\208\181\209\129\209\130" -- an invented name in Cyrillic letters
	for _, plain in ipairs({ false, true }) do -- with the game's font family, and on a client that does not tell its files
		env = login({ forever = forever, plain = plain })
		local kit = env.ns.Kit
		local fs = kit.text(UIParent, 12)
		local function written(text)
			kit.say(fs, text)
			return fs:GetText() == text and fs:GetFont() .. " " .. string.format("%g", fs._fontSize)
		end
		eq(written("Fake Gand\195\161lf"), LATIN .. " 12", "Latin letters, accents too: our own font")
		eq(written(ivan), CYRILLIC .. " 12", "Cyrillic: the game's font for it")
		eq(written("\234\185\128\236\178\160\236\136\152"), "Fonts\\2002.TTF 12", "Korean")
		eq(written("\229\188\160\228\184\137"), "Fonts\\ARKai_T.ttf " .. (plain and "12" or "15"), "Chinese, larger as the game draws it")
		eq(written("wait\226\128\166"), LATIN .. " 12", "back to our own for the next text; a mark is not an alphabet")
		table.insert(NowForeverCharDB.fights, 1, { at = env.state.epoch, zone = "Warsong Gulch", seconds = 74, total = 1408, died = true,
			by = { { name = "Mibor", kind = "player", class = "ROGUE", amount = 850 }, { name = ivan, kind = "player", class = "ROGUE", amount = 558 } },
			last = { { ago = 0, name = ivan, kind = "player", spell = "Aimed Shot", amount = 558, id = 19434 },
				{ ago = 2, name = "Mibor", kind = "player", spell = "Smite", amount = 850, id = 585 } } })
		env.slash("recap")
		local d22 = NowForeverFrame._recap._detail
		local function fonts22(r) return r._name:GetText() .. "=" .. r._name:GetFont() .. " " .. r._sub:GetText() .. "=" .. r._sub:GetFont() end
		eq(fonts22(d22._rows[1]), "Aimed Shot=" .. LATIN .. " " .. ivan .. "=" .. CYRILLIC, "the last blows: the caster's name in its alphabet")
		eq(fonts22(d22._rows[2]), "Smite=" .. LATIN .. " Mibor=" .. LATIN, "the others as before")
		env.click(d22._tabBy)
		eq(fonts22(d22._rows[2]), ivan .. "=" .. CYRILLIC .. " Rogue, 40%=" .. LATIN, "the attackers: the name itself")
		eq(fonts22(d22._rows[1]), "Mibor=" .. LATIN .. " Rogue, 60%=" .. LATIN, "a line that held the Cyrillic name has our font again")
		local list22 = env.ns.Wanted.list()
		list22[#list22 + 1] = { name = ivan, class = "ROGUE", count = 1, sure = true, first = env.state.epoch, last = env.state.epoch, zone = "Warsong Gulch" }
		env.slash("wanted")
		local row22
		for _, r in ipairs(NowForeverFrame._wanted._rows) do if r:IsShown() and r._entry.name == ivan then row22 = r end end
		ok(row22 and row22._name:GetText() == ivan and row22._name:GetFont() == CYRILLIC, "the Wanted list writes it the same way")
		env.noErrors()
	end

	print("23. Warnings: an enemy who has us as the target starts a spell")
	env = login({ forever = forever })
	st = env.state
	-- How many warnings the player has read on the screen, and the newest. Classic Era: in the raid warning's frame.
	-- WoW Forever: on a line of our own, which alone can show one with a hidden part
	local function plain(text) return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
	local function said(text)
		return #st.notices + #st.hidden .. " " .. (st.last or "") == text
	end
	st.units.nameplate1 = enemy("Mage", { onMe = true })
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	env.pass(1)
	ok(said("1 Mage [23] targets you"), "he takes us as the target")
	st.units.nameplate1.cast = "Fireball"
	env.fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-1", 133)
	-- Classic Era tells the spell. WoW Forever hides it from addons: the name can only be shown, on a line of our own
	ok(said("2 Mage [23] targets you, casting Fireball", forever), "he starts a spell: said at once, with its name")
	eq(st.sound, 8959, "with the raid warning's sound")
	ok(env.chat[#env.chat]:find("targets you, casting " .. (forever and "a spell" or "Fireball"), 1, true), "in the chat too, without a hidden name")
	local own = NowForeverWarning
	if forever then
		eq(#st.hidden .. "/" .. #st.notices, "1/1", "WoW Forever: one with a hidden part, after one without")
		ok(own:IsShown() and own:GetAlpha() == 1 and own._fade._playing, "our line is shown, and will fade")
		eq(plain(REAL[own._text:GetText()]), "Mage [23] targets you\nMage [23] targets you, casting Fireball",
			"it holds the last two warnings, the newer under the older")
		local function under() -- what our line hangs from
			local point, rel, relPoint = own:GetPoint()
			return point .. " " .. (rel == RaidWarningFrame and "frame" or rel == RaidWarningFrame:GetLowestMessage() and "lowest" or "?") .. " " .. relPoint
		end
		eq(under(), "TOP frame TOP", "where the raid warning's first line would be, while that holds nothing")
		st.raidWarning()
		eq(under(), "TOP lowest BOTTOM", "the game shows somebody's raid warning: ours moves under it")
		st.fade()
		eq(under(), "TOP frame TOP", "that one fades: ours moves back to the top")
		NowForeverCharDB.wanted[1] = { name = "Scout", count = 1, first = 1, last = 1 }
		st.units.mouseover = enemy("Scout")
		env.pass(1)
		eq(plain(REAL[own._text:GetText()]), "Mage [23] targets you, casting Fireball\nWanted nearby: Scout [23] (1 attack)",
			"another warning while ours is there takes the older one's place: two lines at most")
		st.units.mouseover = nil
		table.remove(NowForeverCharDB.wanted, 1)
		st.hidden[#st.hidden] = nil -- the rest of the scenario counts without it
		eq(own._fade._anims[1]._StartDelay .. "+" .. own._fade._anims[1]._Duration, "10+3", "for as long as the raid warning holds one")
		ok(issecretvalue(own._text:GetText()), "its text is never read back")
		own._fade._scripts.OnFinished()
		ok(not own:IsShown() and own._text:GetText() == "", "it goes, and the hidden text with it")
	else
		ok(own == nil and #st.hidden == 0, "Classic Era: in the raid warning's frame as the others")
	end
	env.pass(3)
	st.units.nameplate1.cast = "Frostbolt"
	env.fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-2", 116)
	env.pass(10)
	eq(#st.notices + #st.hidden, 2, "one spell after another is the same news")
	st.units.nameplate1.cast = nil
	env.pass(25)
	eq(#st.notices + #st.hidden, 2, "nor is it news that we are still the target")
	st.units.nameplate1.channel = "Arcane Missiles"
	env.pass(1)
	ok(said("3 Mage [23] targets you, casting Arcane Missiles", forever), "later it is; a channelled one, seen at the next look")
	ok(not forever or NowForeverWarning:IsShown(), "our line again")
	st.units.nameplate2 = enemy("Healer", { cast = "Heal" })
	st.units.nameplate3 = enemy("Friend", { side = "Horde", onMe = true, cast = "Heal" })
	st.units.nameplate4 = { guid = guid(3270, 1), name = "Wolf", onMe = true, cast = "Howl" }
	for i = 2, 4 do
		env.fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i)
		env.fire("UNIT_SPELLCAST_START", "nameplate" .. i, "Cast-3", 1)
	end
	st.units.party1 = enemy("Stranger", { onMe = true, cast = "Pyroblast" })
	env.fire("UNIT_SPELLCAST_START", "party1", "Cast-4", 1)
	env.fire("UNIT_SPELLCAST_START", "player", "Cast-5", 1)
	env.pass(2)
	eq(#st.notices + #st.hidden, 3, "one who looks elsewhere, our own faction, a creature and a unit we do not look at: nothing")
	st.units.target = enemy("Warlock", { onMe = true, cast = "Fear", told = true })
	env.fire("UNIT_SPELLCAST_START", "target", SECRET, SECRET)
	ok(said("4 Warlock [23] targets you, casting Fear"), "a spell the game tells is said by its name on both; the rest of the event may be hidden")
	env.fire("UNIT_SPELLCAST_START", SECRET, SECRET, SECRET)
	env.pass(2)
	eq(warned("Warlock"), 1, "once, and not as a target after it; a hidden unit is passed over")
	st.units.target = nil
	-- the settings, and where nobody can attack
	st.units.focus = enemy("Hunter", { onMe = true, cast = "Aimed Shot" })
	NowForeverDB.warnCast = false
	env.fire("UNIT_SPELLCAST_START", "focus", "Cast-6", 19434)
	eq(#st.notices + #st.hidden, 4, "with the warning off the event says nothing")
	env.pass(1)
	ok(said("5 Hunter [23] targets you"), "then only that he targets us")
	NowForeverDB.warnCast, NowForeverDB.warnTarget = true, false
	st.units.focus = enemy("Archer", { onMe = true, cast = "Aimed Shot" })
	st.pvp = "sanctuary"
	env.fire("UNIT_SPELLCAST_START", "focus", "Cast-7", 19434)
	env.pass(1)
	st.pvp, st.instance = nil, "pvp"
	env.fire("UNIT_SPELLCAST_START", "focus", "Cast-7", 19434)
	env.pass(1)
	st.instance = nil
	eq(#st.notices + #st.hidden, 5, "not in a sanctuary or a battleground")
	env.fire("UNIT_SPELLCAST_START", "focus", "Cast-7", 19434)
	ok(said("6 Archer [23] targets you, casting Aimed Shot", forever), "the spell is said with the target warning off")
	st.units.focus.cast = nil
	env.pass(30)
	eq(#st.notices + #st.hidden, 6, "and that he targets us is not")
	NowForeverDB.warnTarget = true
	st.units.focus = nil
	-- one of the Wanted list
	NowForeverCharDB.wanted[1] = { name = "Hexer", count = 3, first = 1, last = 1 }
	st.units.mouseover = enemy("Hexer", { onMe = true, cast = "Hex" })
	env.pass(1)
	ok(said("7 Hexer [23] targets you, casting Hex (wanted: 3 attacks)", forever), "a wanted one: one warning says all of it")
	st.units.mouseover = nil
	env.slash("settings")
	local has23 = false
	for _, cb in ipairs(NowForeverFrame._settings._checks) do has23 = has23 or (cb._key == "warnCast" and cb:GetChecked() == true) end
	ok(has23, "its switch is on the Settings page, on by default")
	env.noErrors()
	-- in Turkish the spell comes before the verb; and a client where our line cannot be made
	env = login({ forever = forever, locale = "trTR" })
	st = env.state
	st.noLine = true
	st.units.target = enemy("Mage", { onMe = true, cast = "Fireball" })
	env.pass(1)
	ok(said("1 Mage [23] seni hedef aldi, " .. (forever and "büyü" or "Fireball") .. " yapiyor"),
		"without a line of our own the top of the screen says it, without the hidden name")
	st.noLine = nil
	st.units.target = nil
	env.pass(30)
	st.units.focus = enemy("Priest", { onMe = true, channel = "Mind Flay" })
	env.pass(1)
	ok(said("2 Priest [23] seni hedef aldi, Mind Flay yapiyor", forever), "the hidden name between our own words")
	if forever then -- our line is made, but finds no place: it is taken away, and the top of the screen says it
		local own2 = NowForeverWarning
		function own2:SetPoint() error("no place") end
		st.units.focus = nil
		env.pass(30)
		st.units.focus = enemy("Shaman", { onMe = true, cast = "Lightning Bolt" })
		env.pass(1)
		ok(said("4 Shaman [23] seni hedef aldi, büyü yapiyor") and not own2:IsShown(), "a line without a place is not left half done")
	end
	env.noErrors()

	print("24. PWui Forever: the borders, rings and dividers follow its theme")
	-- As much of PWui's calls for other addons as Now Forever uses. `theme`: what its colours are multiplied with (nil:
	-- off), `boxOff`: the areas the player turned the theme off for. Its own art of ours is noted in `art`.
	local function fakePWui()
		local pw = { theme = { 0.5, 0.25, 0.1 }, boxOff = {}, listeners = {}, art = {}, windows = {} }
		local function on(area) return pw.theme ~= nil and not pw.boxOff[area] end
		_G.PWui = {
			Dark = function(tex, area) pw.art[#pw.art + 1] = { tex, area } end,
			Color = function(area, r, g, b)
				if not on(area) then return r, g, b end
				return r * pw.theme[1], g * pw.theme[2], b * pw.theme[3]
			end,
			Tint = function(area)
				if not on(area) then return false, false, 1, 1, 1 end
				return true, true, pw.theme[1], pw.theme[2], pw.theme[3]
			end,
			OnChange = function(fn)
				pw.listeners[#pw.listeners + 1] = fn
				fn()
			end,
			-- what PWui would find on the window: the frame's child, and the inset and tabs on that
			Window = function(win)
				local chrome = win._chrome
				pw.windows[#pw.windows + 1] = { win = win, inset = chrome and chrome.Inset == win._inset,
					tabs = chrome and chrome.TabSystem and #chrome.TabSystem.tabs or 0 }
			end,
		}
		function pw.change(theme)
			pw.theme = theme
			for _, fn in ipairs(pw.listeners) do fn() end
		end
		return pw
	end
	local function colour(t) return t and string.format("%.3f %.3f %.3f %.2f", t[1], t[2], t[3], t[4] or 1) or "none" end
	local function ringOf(b)
		for _, t in ipairs(b._textures) do
			if t._tex == "Interface\\Minimap\\MiniMap-TrackingBorder" then return t end
		end
	end
	local function dividerOf(frame)
		for _, t in ipairs(frame._textures) do
			if t._atlas == "QuestLog-frame-devider" or t._tex == "Interface\\QuestFrame\\UI-QuestLogTitleHighlight" then return t end
		end
	end
	-- A session with a rare in it, the screen's window and the big one on the sessions page
	local function open(o)
		local e = login(o)
		e.now().rares = { { name = "Elder Mystic Razorsnout", display = 6121, items = {}, zone = "The Barrens" } }
		e.ns.UI.update()
		e.ns.UI.openWindow("sessions")
		return e
	end
	-- Every colour of ours that could follow: the screen's window, its reset buttons, the clock's ring, a rare's ring on the
	-- screen and in the big window
	local function ours(e)
		local hud = NowForeverHud
		local t = { hud = colour(hud._body._border), reset = colour(hud._reset._border), items = colour(hud._itemsReset._border),
			clock = colour(ringOf(hud._clock)._vc), rare = colour(ringOf(hud._rares.cells[1])._vc),
			inWindow = colour(ringOf(NowForeverFrame._sessions._detail._rares.cells[1])._vc) }
		if not forever then -- Classic Era has no divider of the game's: a line with a colour of ours
			t.line, t.foot = colour(dividerOf(hud._body)._vc), colour(dividerOf(hud._foot)._vc)
			t.detailLine = colour(dividerOf(NowForeverFrame._sessions._detail)._vc)
		end
		return t
	end
	local function same(a, b, what)
		for k, v in pairs(a) do eq(b[k], v, what .. ": " .. k) end
	end

	PWui = nil
	env = open({ forever = forever })
	local plainly = ours(env)
	eq(plainly.hud, "0.460 0.400 0.300 0.92", "without PWui: our own border")
	eq(plainly.clock, "0.920 0.780 0.420 1.00", "and our own ring")
	env.noErrors()

	local pw = fakePWui()
	env = open({ forever = forever })
	local hud = NowForeverHud
	local detail = NowForeverFrame._sessions._detail
	eq(colour(hud._body._border), "0.230 0.100 0.030 0.92", "the screen's window: its border in the theme, its alpha kept")
	eq(colour(hud._reset._border), "0.310 0.125 0.024 0.95", "the new session button's border")
	eq(colour(hud._itemsReset._border), "0.310 0.125 0.024 0.95", "and the gathered materials'")
	for name, b in pairs({ clock = hud._clock, rare = hud._rares.cells[1], inWindow = detail._rares.cells[1] }) do
		eq(colour(ringOf(b)._vc), "0.500 0.250 0.100 1.00", "a ring as PWui paints the game's frames: " .. name)
		eq(ringOf(b)._grey, true, "its own gold taken out: " .. name)
	end
	if forever then
		local areas = {}
		for _, a in ipairs(pw.art) do areas[a[1]] = a[2] end
		eq(areas[dividerOf(hud._body)], "hud", "the divider of the game's art is PWui's to colour, with the screen's things")
		eq(areas[dividerOf(hud._foot)], "hud", "and the lower one")
		eq(areas[dividerOf(detail)], "windows", "one in the big window goes with the windows")
		eq(#pw.art, 3, "each handed over once, nothing else")
	else
		eq(colour(dividerOf(hud._body)._vc), "0.350 0.133 0.029 0.65", "a line of ours in the theme")
		eq(colour(dividerOf(hud._foot)._vc), "0.350 0.133 0.029 0.65", "and the lower one")
		eq(colour(dividerOf(detail)._vc), "0.350 0.133 0.029 0.65", "and the one in the big window")
		eq(#pw.art, 0, "nothing of the game's art to hand over")
	end
	local w = pw.windows[1]
	ok(#pw.windows == 1 and w.win == NowForeverFrame and w.inset and w.tabs == 4,
		"the big window is handed over once, its inset and four tabs where PWui looks")
	eq(#pw.listeners, 1, "one listener for all of them")

	pw.change({ 0.2, 0.2, 0.2 })
	eq(colour(hud._body._border), "0.092 0.080 0.060 0.92", "another theme: the border follows")
	eq(colour(ringOf(hud._rares.cells[1])._vc), "0.200 0.200 0.200 1.00", "and the rings")
	pw.boxOff.hud = true
	pw.change(pw.theme)
	eq(colour(hud._body._border), plainly.hud, "PWui's HUD box off: the screen's things in our own colours")
	eq(colour(ringOf(hud._clock)._vc), plainly.clock, "the clock's ring too")
	eq(ringOf(hud._clock)._grey, false, "with its gold back")
	eq(colour(ringOf(detail._rares.cells[1])._vc), "0.200 0.200 0.200 1.00", "the windows' things still in the theme")
	pw.boxOff.hud = nil
	pw.change(nil)
	same(plainly, ours(env), "PWui's theme off")
	eq(ringOf(detail._rares.cells[1])._grey, false, "nothing stays grey")
	env.noErrors()

	PWui = {} -- an older PWui, or another addon's global by that name
	env = open({ forever = forever })
	same(plainly, ours(env), "a PWui without these calls")
	env.noErrors()

	-- where the game's frame is missing, our own panel: its border follows too
	pw = fakePWui()
	env = login({ forever = forever, plain = true })
	env.ns.UI.openWindow("sessions")
	if forever then
		local seen
		for _, a in ipairs(pw.art) do seen = seen or (a[1]._atlas == "heavybronze-frame-basic" and a[2]) end
		eq(seen, "windows", "our own panel: the bronze frame's art is PWui's to colour")
	else
		eq(colour(NowForeverFrame._border), "0.410 0.160 0.036 0.95", "our own panel: its border in the theme")
	end
	env.noErrors()
	PWui = nil

	print("25. Coin from a trade (a tip, a sale by hand) is part of what the session earned")
	env = login({ forever = forever })
	local s25, hud25, DONE = env.now(), NowForeverHud, "Trade complete."
	local function purse(copper)
		env.state.money = env.state.money + copper
		env.fire("PLAYER_MONEY")
	end
	env.fire("TRADE_SHOW")
	env.fire("TRADE_CLOSED")
	env.fire("TRADE_CLOSED")
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	purse(5000)
	eq(s25.trade, 5000, "a tip: the game's line first, the coin a moment after it")
	env.fire("TRADE_SHOW")
	purse(250)
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	env.fire("TRADE_CLOSED")
	eq(s25.trade, 5250, "the coin first, the line after it")
	ok(hud25._money._value:GetText():find("^52|T.*50|T"), "the window counts it: " .. hud25._money._value:GetText())
	ok(env.tip(hud25._money):find("From trades | 52", 1, true), "and the tooltip says where it came from")
	env.fire("TRADE_SHOW") -- cancelled: nothing changed hands
	env.fire("TRADE_CLOSED")
	env.pass(5)
	purse(700) -- sold to a vendor, taken out of the mail
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	eq(s25.trade, 5250, "a cancelled trade and coin that came later are not counted")
	env.fire("TRADE_SHOW")
	env.fire("CHAT_MSG_MONEY", "Your share of the loot is 1 Silver.")
	purse(100)
	purse(300)
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	eq(s25.trade, 5550, "coin that a loot line counted while the trade was on is not counted twice")
	eq(s25.looted, 100, "it is loot")
	env.fire("TRADE_SHOW")
	purse(-400)
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	env.fire("TRADE_CLOSED")
	eq(s25.trade, 5550, "what we gave in a trade is spending")
	eq(s25.other, 400, "listed with the rest of it")
	env.fire("TRADE_SHOW") -- things alone, and a corpse looted soon after
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	env.fire("TRADE_CLOSED")
	env.pass(3)
	env.fire("CHAT_MSG_MONEY", "You loot 2 Silver")
	purse(200)
	eq(s25.trade, 5550, "a trade of things alone waits for no coin")
	env.fire("TRADE_SHOW")
	env.fire("UI_INFO_MESSAGE", DONE) -- a client that says the line alone
	purse(50)
	eq(s25.trade, 5600, "the line without a number before it")
	env.state.offered = 0 -- the game tells what the other one put into the trade: nothing
	env.fire("TRADE_SHOW")
	env.fire("TRADE_ACCEPT_UPDATE", 1, 1)
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	env.fire("TRADE_CLOSED")
	purse(900) -- sold to a vendor a moment later
	eq(s25.trade, 5600, "a trade the other one put no coin into waits for none")
	env.state.offered = 300
	env.fire("TRADE_SHOW")
	env.fire("TRADE_MONEY_CHANGED")
	env.fire("QUEST_TURNED_IN", 1, 0, 200)
	purse(200)
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	purse(300)
	eq(s25.trade .. "/" .. s25.questMoney, "5900/200", "a quest's coin while a trade is on is the quest's alone, and the trade's still comes")
	env.state.offered = nil
	env.fire("TRADE_SHOW")
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	env.fire("TRADE_CLOSED")
	env.fire("MERCHANT_SHOW")
	purse(150)
	env.fire("MERCHANT_CLOSED")
	eq(s25.trade, 5900, "nor is what a vendor pays right after a trade")
	env.noErrors()

	env = login({ forever = forever })
	env.fire("TRADE_SHOW")
	purse(60)
	env.fire("UI_INFO_MESSAGE", 123, DONE)
	env.ns.Tracker.reset()
	eq(#NowForeverCharDB.sessions, 1, "a session that earned nothing but a tip is kept")
	eq(NowForeverCharDB.sessions[1].trade, 60, "with its coin")
	local old25 = NowForeverCharDB.sessions[1]
	old25.trade = nil -- a session saved before trades were counted
	env.slash("sessions")
	env.click(NowForeverFrame._sessions._rows[1])
	env.noErrors()

	print("26. Warnings: two at once both stay on the screen; the game's raid warning is left alone; a hidden nothing is no spell")
	env = login({ forever = forever })
	local st26 = env.state
	local function line26() return (REAL[NowForeverWarning._text:GetText()] or NowForeverWarning._text:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
	st26.units.nameplate1 = enemy("Lurker", { onMe = true, buffs = { "Stealth" } })
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	env.pass(1)
	eq(#st26.notices .. " " .. st26.last, "2 Lurker [23] targets you", "one who hides and has us as the target: two warnings at the same moment")
	if forever then
		eq(line26(), "Lurker [23] is hiding near you: Stealth\nLurker [23] targets you", "WoW Forever: both on our own line, the newer under the older")
		ok(NowForeverWarning:IsShown() and not st26.tainted, "and nothing of ours in the game's raid warning")
	else
		ok(NowForeverWarning == nil, "Classic Era: both in the raid warning's frame")
	end
	st26.units.nameplate1 = nil
	env.pass(60)
	st26.units.target = enemy("Watcher", { onMe = true, hiddenNothing = true })
	env.pass(1)
	eq(#st26.notices + #st26.hidden .. " " .. st26.last, "3 Watcher [23] targets you", "a hidden nothing is no spell: only that he targets us")
	if forever then eq(line26(), "Watcher [23] targets you", "warnings that are over have left our line") end
	st26.units.target = nil
	env.pass(60)
	-- the alarm for a rare goes the same way
	env.ns.Alert.rare({ npc = 1, name = "Old Grizzlegut", level = 43, elite = true })
	eq(st26.last, "Rare nearby: Old Grizzlegut [43] (elite)", "a rare's alarm")
	ok(not forever or line26() == "Rare nearby: Old Grizzlegut [43] (elite)", "on the same line")
	env.noErrors()
end
print("sim: all passed")
