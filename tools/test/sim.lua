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
local SECRET = setmetatable({}, { __eq = function() error("a secret was compared") end, __lt = function() error("a secret was compared") end,
	__add = function() error("a secret was counted") end, __index = function() error("a secret was read") end })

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
		function r:SetVertexColor() end
		function r:SetBlendMode() end
		function r:SetDesaturated() end
		function r:AddMaskTexture() end
		function r:SetFont(f, sz, fl) self._font, self._fontSize, self._fontFlags = f, sz, fl end
		function r:GetFont() return self._font or "Fonts\\FRIZQT__.TTF", self._fontSize or 12, self._fontFlags or "" end
		function r:SetText(t) self._text = tostring(t or "") end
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
		function f:SetBackdropBorderColor() end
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
		function f:CreateTexture() return makeRegion() end
		function f:CreateMaskTexture() return makeRegion() end
		function f:CreateFontString() return makeRegion() end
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
	_G.UISpecialFrames, _G.SlashCmdList = {}, {}
	_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chatLog[#chatLog + 1] = m end }
	_G.CreateFrame = function(kind, name, parent, tmpl)
		local f = makeFrame(kind, name, parent, tmpl)
		function f:SetDontSavePosition() end
		function f:SetToplevel() end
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
	_G.date = function(f, at) return f == "%H:%M" and "14:30" or "2026-12-27 14:30" end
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
	_G.UnitFactionGroup = function(u) if u == "player" then return "Horde" end return unit("side")(u) end
	_G.UnitClass = function(u) local c = unit("playerClass")(u) return c, c end
	_G.UnitRace = unit("race")
	local SPELLS = { [8613] = "Skinning", [8618] = "Skinning", [1784] = "Stealth", [5215] = "Prowl", [1856] = "Vanish", [20580] = "Shadowmeld",
		[11392] = "Invisibility", [3680] = "Lesser Invisibility" }
	_G.C_Spell = { GetSpellName = function(id) return SPELLS[id] or "Spell " .. tostring(id) end }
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
	state.notices, state.sounds = {}, 0
	_G.SOUNDKIT, _G.ChatTypeInfo, _G.RaidWarningFrame = { RAID_WARNING = 8959 }, { RAID_WARNING = {} }, {}
	_G.PlaySound = function(id) eq(id, 8959, "the raid warning's sound") state.sounds = state.sounds + 1 end
	_G.RaidNotice_AddMessage = function(_, text) state.notices[#state.notices + 1] = (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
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
		_G.C_CombatLog = { GetCurrentEventInfo = function() return unpack(state.line, 1, 15) end }
		_G.GetPlayerInfoByGUID = function(guid)
			local x = state.players[guid]
			if x then return "Rogue", "ROGUE", x, x, 2, "", "" end
		end
	end
	_G.UnitLevel = function(u) if u == "player" then return state.level end return unit("level")(u) end
	_G.UnitTokenFromGUID = function(guid) for u, x in pairs(state.units) do if x.guid == guid then return u end end end
	_G.issecretvalue = function(v) return rawequal(v, SECRET) end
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
	ok(bottom <= win._h - 58 - 14 - 22, "a full session leaves room for Delete: " .. bottom)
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
	local function warned(text)
		local n = 0
		for _, m in ipairs(st.notices) do if m:find(text, 1, true) then n = n + 1 end end
		return n
	end
	st.units.nameplate1 = enemy("Stab")
	env.fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
	env.pass(2)
	eq(#st.notices, 0, "an enemy near us who looks elsewhere: nothing")
	st.units.nameplate1.onMe = true
	env.pass(1)
	eq(warned("Stab [23] targets you (wanted: 3 attacks)"), 1, "he takes us as the target: a warning, and that he is wanted")
	eq(st.sounds, 1, "with a sound")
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
	env.noErrors()
end
print("sim: all passed")
