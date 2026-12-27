local ADDON, ns = ...
local T, ask = ns.T, ns.ask

-- The pieces the windows are made of, all from the game's own art: WoW Forever's where it has it, Classic Era's else.
-- (The same look as Dungeon Book Forever's windows.)
local Kit = {}
ns.Kit = Kit

local DARK_BG = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark"
local ROCK_BG = "Interface\\FrameGeneral\\UI-Background-Rock"
local TIP_BG = "Interface\\Tooltips\\UI-Tooltip-Background"
local TIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local GLOW = "Interface\\QuestFrame\\UI-QuestLogTitleHighlight"
local BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil
Kit.GLOW = GLOW

Kit.GOLD = { 1, 0.82, 0 }
Kit.PARCH = { 0.93, 0.85, 0.68 }
Kit.MUTED = { 0.66, 0.64, 0.58 }
Kit.WHITE = { 0.96, 0.96, 0.96 }

function Kit.hasAtlas(name)
	return ask(C_Texture and C_Texture.GetAtlasInfo, name) ~= nil
end

local function setAtlas(tex, name, ownSize)
	return tex.SetAtlas ~= nil and pcall(tex.SetAtlas, tex, name, ownSize)
end

function Kit.art(tex, atlas, file)
	if Kit.hasAtlas(atlas) and setAtlas(tex, atlas, false) then return true end
	tex:SetTexture(file)
	return false
end

local function font()
	local f = GameFontNormal and GameFontNormal.GetFont and ask(GameFontNormal.GetFont, GameFontNormal)
	return type(f) == "string" and f ~= "" and f or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

function Kit.text(parent, size, color, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFont(font(), size, "")
	local c = color or Kit.PARCH
	fs:SetTextColor(c[1], c[2], c[3])
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.95)
	fs:SetJustifyH(justify or "LEFT")
	return fs
end

function Kit.width(fs)
	local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
	return type(w) == "number" and not ns.isSecret(w) and w or 0
end

function Kit.divider(parent, y)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetPoint("TOPLEFT", 4, y)
	line:SetPoint("TOPRIGHT", -4, y)
	if Kit.art(line, "QuestLog-frame-devider", GLOW) then
		line:SetHeight(4)
		line:SetAlpha(0.92)
	else
		line:SetHeight(2)
		line:SetVertexColor(0.70, 0.53, 0.29, 0.65)
	end
	return line
end

-- The small window that stays on the screen
function Kit.slimBack(f)
	f:SetBackdrop({ bgFile = TIP_BG, edgeFile = TIP_BORDER, tile = true, tileSize = 16, edgeSize = 10,
		insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	f:SetBackdropColor(0.05, 0.05, 0.06, 0.92)
	f:SetBackdropBorderColor(0.46, 0.40, 0.30, 0.92)
end

-- The big one
function Kit.windowBack(f)
	local rock = f:CreateTexture(nil, "BACKGROUND", nil, -6)
	rock:SetPoint("TOPLEFT", 3, -3)
	rock:SetPoint("BOTTOMRIGHT", -3, 3)
	rock:SetTexture(ROCK_BG, "REPEAT", "REPEAT")
	rock:SetHorizTile(true)
	rock:SetVertTile(true)
	rock:SetVertexColor(0.55, 0.50, 0.45, 1)
	local wash = f:CreateTexture(nil, "BACKGROUND", nil, -4)
	wash:SetPoint("TOPLEFT", 3, -3)
	wash:SetPoint("BOTTOMRIGHT", -3, 3)
	wash:SetTexture(DARK_BG)
	wash:SetVertexColor(0.06, 0.05, 0.04, 0.72)
	if Kit.hasAtlas("heavybronze-frame-basic") then
		local over = CreateFrame("Frame", nil, f)
		over:SetAllPoints(f)
		over:SetFrameLevel(f:GetFrameLevel() + 18)
		local border = over:CreateTexture(nil, "BORDER")
		border:SetPoint("TOPLEFT", f, "TOPLEFT", -7, 10)
		border:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 7, -10)
		setAtlas(border, "heavybronze-frame-basic", false)
		f:SetClampRectInsets(-8, 8, 10, -10)
	else
		f:SetBackdrop({ edgeFile = TIP_BORDER, edgeSize = 14 })
		f:SetBackdropBorderColor(0.82, 0.64, 0.36, 0.95)
	end
end

function Kit.frame(name, parent)
	return CreateFrame("Frame", name, parent, BACKDROP)
end

local RED = {
	close = { "RedButton-Exit", "Interface\\Buttons\\UI-Panel-MinimizeButton-" },
	condense = { "RedButton-Condense", "Interface\\Buttons\\UI-Panel-CollapseButton-" },
	mini = { "RedButton-MiniCondense", "Interface\\Buttons\\UI-Panel-SmallerButton-" },
	expand = { "RedButton-Expand", "Interface\\Buttons\\UI-Panel-ExpandButton-" },
}
function Kit.paintRed(b, kind)
	Kit.art(b._up, RED[kind][1], RED[kind][2] .. "Up")
	Kit.art(b._down, RED[kind][1] .. "-Pressed", RED[kind][2] .. "Down")
end

function Kit.redButton(parent, kind, size, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(size, size)
	b._up, b._down = b:CreateTexture(nil, "ARTWORK"), b:CreateTexture(nil, "ARTWORK")
	b._up:SetAllPoints(b)
	b._down:SetAllPoints(b)
	b:SetNormalTexture(b._up)
	b:SetPushedTexture(b._down)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints(b)
	Kit.art(hl, "RedButton-Highlight", "Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
	hl:SetBlendMode("ADD")
	b:SetHighlightTexture(hl)
	b:SetScript("OnClick", onClick)
	Kit.paintRed(b, kind)
	return b
end

-- A round arrow in a small box
function Kit.resetButton(parent, onClick)
	local b = CreateFrame("Button", nil, parent, BACKDROP)
	b:SetSize(18, 18)
	b:SetBackdrop({ bgFile = DARK_BG, edgeFile = TIP_BORDER, tile = true, tileSize = 12, edgeSize = 8,
		insets = { left = 2, right = 2, top = 2, bottom = 2 } })
	b:SetBackdropColor(0.08, 0.07, 0.06, 0.92)
	b:SetBackdropBorderColor(0.62, 0.50, 0.24, 0.95)
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(11, 11)
	icon:SetPoint("CENTER")
	Kit.art(icon, "UI-RefreshButton", "Interface\\Buttons\\UI-RefreshButton")
	icon:SetVertexColor(1, 0.86, 0.34)
	b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
	b:SetScript("OnClick", onClick)
	return b
end

function Kit.button(parent, w, h, onClick)
	local b
	if Kit.hasAtlas("common-dropdown-c-button") then
		b = CreateFrame("Button", nil, parent)
		local bg = b:CreateTexture(nil, "BACKGROUND")
		bg:SetPoint("TOPLEFT", -6, 6)
		bg:SetPoint("BOTTOMRIGHT", 6, -6)
		setAtlas(bg, "common-dropdown-c-button", false)
		b._label = Kit.text(b, 11, Kit.GOLD, "CENTER")
		b._label:SetPoint("CENTER")
		b:SetScript("OnEnter", function(self)
			setAtlas(bg, "common-dropdown-c-button-hover-1", false)
			self._label:SetTextColor(1, 1, 1)
		end)
		b:SetScript("OnLeave", function(self)
			setAtlas(bg, "common-dropdown-c-button", false)
			self._label:SetTextColor(Kit.GOLD[1], Kit.GOLD[2], Kit.GOLD[3])
		end)
		b:SetScript("OnMouseDown", function() setAtlas(bg, "common-dropdown-c-button-pressed-1", false) end)
		b:SetScript("OnMouseUp", function() setAtlas(bg, "common-dropdown-c-button", false) end)
		function b.say(text) b._label:SetText(T(text)) end
	else
		b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
		function b.say(text) b:SetText(T(text)) end
	end
	b:SetSize(w, h)
	b:SetScript("OnClick", onClick)
	return b
end

function Kit.check(parent, onClick)
	local cb
	if Kit.hasAtlas("questlog-icon-ticksquare") and Kit.hasAtlas("questlog-icon-checkmark-yellow") then
		cb = CreateFrame("CheckButton", nil, parent)
		cb:SetSize(18, 18)
		local box = cb:CreateTexture(nil, "BACKGROUND")
		box:SetAllPoints(cb)
		setAtlas(box, "questlog-icon-ticksquare", false)
		local mark = cb:CreateTexture(nil, "OVERLAY")
		mark:SetPoint("CENTER", 1, 1)
		mark:SetSize(16, 16)
		setAtlas(mark, "questlog-icon-checkmark-yellow", false)
		cb:SetCheckedTexture(mark)
	else
		cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
		cb:SetSize(20, 20)
	end
	cb._label = Kit.text(parent, 11.5, Kit.PARCH)
	cb._label:SetPoint("LEFT", cb, "RIGHT", 6, 0)
	function cb.say(text)
		cb._label:SetText(T(text))
		cb:SetHitRectInsets(0, -(Kit.width(cb._label) + 8), 0, 0)
	end
	cb:SetScript("OnClick", onClick)
	return cb
end

-- A word that can be clicked or pointed at
function Kit.link(parent, size, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(17)
	b._label = Kit.text(b, size, Kit.MUTED, "CENTER")
	b._label:SetPoint("CENTER")
	b._color = Kit.MUTED
	function b.say(text, color)
		b._color = color or b._color
		b._label:SetText(T(text))
		b._label:SetTextColor(b._color[1], b._color[2], b._color[3])
		b:SetWidth(math.ceil(Kit.width(b._label)) + 8)
	end
	b:SetScript("OnEnter", function(self)
		self._label:SetTextColor(1, 0.92, 0.6)
		if self._tip then self._tip(self) end
	end)
	b:SetScript("OnLeave", function(self)
		self._label:SetTextColor(self._color[1], self._color[2], self._color[3])
		GameTooltip:Hide()
	end)
	b:SetScript("OnClick", onClick)
	return b
end

-- Shows a tooltip beside `owner`, on the side that has room. `fill` writes it.
function Kit.tip(owner, fill)
	local x, k = owner:GetCenter(), owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local left = type(x) == "number" and not ns.isSecret(x) and x * k > UIParent:GetWidth() / 2
	GameTooltip:SetOwner(owner, left and "ANCHOR_LEFT" or "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	fill(GameTooltip)
	GameTooltip:Show()
end

function Kit.tipOn(frame, fill)
	frame:SetScript("OnEnter", function(self) Kit.tip(self, function(tip) fill(tip, self) end) end)
	frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function Kit.scroll(parent)
	local scroll = CreateFrame("ScrollFrame", nil, parent)
	local child = CreateFrame("Frame", nil, scroll)
	scroll:SetScrollChild(child)
	local bar
	if Kit.hasAtlas("QuestLog-frame-devider") then
		local ok, sb = pcall(CreateFrame, "EventFrame", nil, parent, "MinimalScrollBar")
		if ok and sb and sb.SetScrollPercentage then
			bar = sb
			bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 4, 0)
			bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 4, 0)
		end
	end
	local syncing = false
	local function range() return math.max(0, child:GetHeight() - scroll:GetHeight()) end
	function scroll.sync()
		local r, view = range(), scroll:GetHeight()
		if scroll:GetVerticalScroll() > r then scroll:SetVerticalScroll(r) end
		if not bar then return end
		bar:SetShown(r > 1)
		if r <= 1 then return end
		syncing = true
		bar:SetVisibleExtentPercentage(view / (view + r))
		bar:SetScrollPercentage(scroll:GetVerticalScroll() / r, true)
		syncing = false
	end
	if bar then
		bar:RegisterCallback("OnScroll", function(_, at)
			if not syncing then scroll:SetVerticalScroll((at or 0) * range()) end
		end, bar)
	end
	scroll:EnableMouseWheel(true)
	scroll:SetScript("OnMouseWheel", function(self, delta)
		self:SetVerticalScroll(math.max(0, math.min(range(), self:GetVerticalScroll() - delta * 42)))
		self.sync()
	end)
	return scroll, child
end
