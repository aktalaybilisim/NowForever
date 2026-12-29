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
	fs._size = size
	fs:SetFont(font(), size, "")
	local c = color or Kit.PARCH
	fs:SetTextColor(c[1], c[2], c[3])
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.95)
	fs:SetJustifyH(justify or "LEFT")
	return fs
end

-- Our font is the game's for this client's own letters: a player's name in another alphabet would be boxes, as a
-- Cyrillic one was among the attackers in Warsong Gulch. The game keeps a font for each alphabet; a text of a player
-- gets the one its letters need. Each: the game's name for it, the bytes that tell it, its file where the game
-- does not say.
local ALPHABETS = {
	{ "russian", "[\208-\212][\128-\191]", "Fonts\\FRIZQT___CYR.TTF" }, -- U+0400 to U+052F
	{ "korean", "[\234-\237][\128-\191][\128-\191]", "Fonts\\2002.TTF" }, -- U+A000 to U+DFFF, the syllables
	{ "simplifiedchinese", "[\227-\233][\128-\191][\128-\191]", "Fonts\\ARKai_T.ttf" }, -- U+3000 to U+9FFF, kana too
}
local alphabetFonts = {}

-- The file for an alphabet, and how much larger the game draws it than Latin letters
local function alphabetFont(i)
	local known = alphabetFonts[i]
	if known then return known[1], known[2] end
	local file, scale = ALPHABETS[i][3], 1
	local base = GameFontNormal
	if base and base.GetFontObjectForAlphabet then
		local ok, theirs, larger = pcall(function()
			local f, h = base:GetFontObjectForAlphabet(ALPHABETS[i][1]):GetFont()
			local _, latin = base:GetFontObjectForAlphabet("roman"):GetFont()
			return f, h / latin
		end)
		if ok and type(theirs) == "string" and not ns.isSecret(theirs) and theirs ~= "" then
			file = theirs
			if type(larger) == "number" and not ns.isSecret(larger) and larger >= 1 and larger <= 1.5 then scale = larger end
		end
	end
	alphabetFonts[i] = { file, scale }
	return file, scale
end

-- Writes a text that may be in any alphabet: a player's name, a note
function Kit.say(fs, text)
	local which
	if type(text) == "string" and not ns.isSecret(text) then
		for i, a in ipairs(ALPHABETS) do
			if text:find(a[2]) then
				which = i
				break
			end
		end
	end
	if fs._alphabet ~= which then
		fs._alphabet = which
		local file, scale = font(), 1
		if which then file, scale = alphabetFont(which) end
		if not pcall(fs.SetFont, fs, file, fs._size * scale, "") then
			fs:SetFont(font(), fs._size, "") -- a file this client lacks: our own again
		end
	end
	fs:SetText(text)
end

function Kit.width(fs)
	local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
	return type(w) == "number" and not ns.isSecret(w) and w or 0
end

-- PWui Forever, our addon that puts the game's own interface in one theme (dark, bronze, a colour): with it our borders,
-- rings and dividers follow that theme. Without it, with its theme off or its box for the area off, they keep the colours
-- written here. Areas are PWui's: "windows" for what is in or around a window, "hud" for what stays on the screen.
local function pwui(call)
	local fn = type(PWui) == "table" and PWui[call]
	return type(fn) == "function" and fn or nil
end

-- paint() colours a piece of ours: now, and again with every change of the theme
local paints, listening = {}, false
local function follow(paint)
	paints[#paints + 1] = paint
	paint()
	local onChange = not listening and pwui("OnChange")
	if onChange then
		listening = true
		onChange(function() for _, p in ipairs(paints) do p() end end)
	end
end

-- A plain colour of ours (a backdrop's border, a line): set(region, r, g, b, a) with it as the theme has it
local function colored(region, set, area, r, g, b, a)
	follow(function()
		local cr, cg, cb = r, g, b
		local color = pwui("Color")
		if color then cr, cg, cb = color(area, r, g, b) end
		set(region, cr, cg, cb, a)
	end)
end

-- The game's art whose colour we never set ourselves: PWui colours it from now on
local function followArt(tex, area)
	local dark = pwui("Dark")
	if dark then dark(tex, area) end
end

-- A ring around a picture: the game's art with a colour of ours. In a theme it is painted as PWui paints the game's frames
function Kit.ring(tex, area)
	follow(function()
		local tint = pwui("Tint")
		local on, grey, r, g, b
		if tint then
			on, grey, r, g, b = tint(area)
			if tex.SetDesaturated then tex:SetDesaturated(on and grey or false) end
		end
		if on then tex:SetVertexColor(r, g, b) else tex:SetVertexColor(0.92, 0.78, 0.42) end
	end)
end

-- PWui themes a window that Esc closes by itself: its border and background, and the inset and tabs where the game's
-- windows keep them (Inset, TabSystem on the frame). Ours are one level deeper, so they are named there, and PWui is
-- asked at once so that the window does not flash bright the first time it opens.
function Kit.dress(win)
	local frame = win._chrome
	if frame then frame.Inset, frame.TabSystem = win._inset, win._inset.TabSystem end
	local dress = pwui("Window")
	if dress then dress(win) end
end

function Kit.divider(parent, y, area)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetPoint("TOPLEFT", 4, y)
	line:SetPoint("TOPRIGHT", -4, y)
	if Kit.art(line, "QuestLog-frame-devider", GLOW) then
		line:SetHeight(4)
		line:SetAlpha(0.92)
		followArt(line, area or "windows")
	else
		line:SetHeight(2)
		colored(line, line.SetVertexColor, area or "windows", 0.70, 0.53, 0.29, 0.65)
	end
	return line
end

-- The small window that stays on the screen
function Kit.slimBack(f)
	f:SetBackdrop({ bgFile = TIP_BG, edgeFile = TIP_BORDER, tile = true, tileSize = 16, edgeSize = 10,
		insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	f:SetBackdropColor(0.05, 0.05, 0.06, 0.92)
	colored(f, f.SetBackdropBorderColor, "hud", 0.46, 0.40, 0.30, 0.92)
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
		followArt(border, "windows")
		f:SetClampRectInsets(-8, 8, 10, -10)
	else
		f:SetBackdrop({ edgeFile = TIP_BORDER, edgeSize = 14 })
		colored(f, f.SetBackdropBorderColor, "windows", 0.82, 0.64, 0.36, 0.95)
	end
end

function Kit.frame(name, parent)
	return CreateFrame("Frame", name, parent, BACKDROP)
end

-- The family's window (as Buff Up Forever, Docks Forever and Bag Forever have it): the game's portrait frame with the
-- addon's logo and its name and version in the title bar, the game's close button, an inset for the pages and room for
-- the tabs above it. Where a client lacks the frame: a panel of our own with the same places.
-- Answers the inset and the layer the tabs' fallback is drawn on.
function Kit.chrome(win, title, logo)
	local ok, content = pcall(CreateFrame, "Frame", nil, win, "PortraitFrameTemplateNoCloseButton")
	if not (ok and content) then
		Kit.windowBack(win)
		win:RegisterForDrag("LeftButton")
		win:SetScript("OnDragStart", win.StartMoving)
		win:SetScript("OnDragStop", win.StopMovingOrSizing)
		local name = Kit.text(win, 14, Kit.GOLD, "CENTER")
		name:SetPoint("TOP", 0, -11)
		name:SetText(title)
		local close = Kit.redButton(win, "close", 22, function() win:Hide() end)
		close:SetFrameLevel(win:GetFrameLevel() + 20)
		close:SetPoint("TOPRIGHT", -6, -6)
		Kit.divider(win, -80)
		local plain = CreateFrame("Frame", nil, win)
		plain:SetPoint("TOPLEFT", win, "TOPLEFT", 12, -86)
		plain:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 14)
		return plain, win
	end
	content:SetAllPoints(win)
	if content.SetTitle then content:SetTitle(title) end
	if content.SetPortraitToAsset then pcall(content.SetPortraitToAsset, content, logo) end
	local okInset, inset = pcall(CreateFrame, "Frame", nil, content, "InsetFrameTemplate")
	if not (okInset and inset) then inset = CreateFrame("Frame", nil, content) end
	inset:SetPoint("TOPLEFT", content, "TOPLEFT", 12, -86)
	inset:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -12, 14)
	-- dragged by its title bar
	local drag = CreateFrame("Frame", nil, win)
	drag:SetPoint("TOPLEFT", win, "TOPLEFT", 60, 0)
	drag:SetPoint("TOPRIGHT", win, "TOPRIGHT", -30, 0)
	drag:SetHeight(28)
	drag:SetFrameLevel(content:GetFrameLevel() + 5)
	drag:EnableMouse(true)
	drag:RegisterForDrag("LeftButton")
	drag:SetScript("OnDragStart", function() win:StartMoving() end)
	drag:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
	-- the close button goes over the frame's own pieces: the portrait frame draws its title bar on high levels
	local top = CreateFrame("Frame", nil, win)
	top:SetAllPoints(win)
	local close = CreateFrame("Button", nil, top, "UIPanelCloseButton")
	close:ClearAllPoints()
	close:SetSize(19, 19)
	close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -4, -1)
	close:SetScript("OnClick", function() win:Hide() end)
	local function highest(f, best)
		best = math.max(best or 0, f:GetFrameLevel())
		if f.GetChildren then
			for _, child in ipairs({ f:GetChildren() }) do best = highest(child, best) end
		end
		return best
	end
	win:HookScript("OnShow", function()
		local level = highest(content) + 5
		top:SetFrameLevel(level)
		close:SetFrameLevel(level + 2)
	end)
	win._chrome, win._close = content, close
	return inset, top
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
function Kit.resetButton(parent, onClick, size)
	size = size or 18
	local b = CreateFrame("Button", nil, parent, BACKDROP)
	b:SetSize(size, size)
	b:SetBackdrop({ bgFile = DARK_BG, edgeFile = TIP_BORDER, tile = true, tileSize = 12, edgeSize = 8,
		insets = { left = 2, right = 2, top = 2, bottom = 2 } })
	b:SetBackdropColor(0.08, 0.07, 0.06, 0.92)
	colored(b, b.SetBackdropBorderColor, "hud", 0.62, 0.50, 0.24, 0.95)
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetSize(size - 7, size - 7)
	icon:SetPoint("CENTER")
	Kit.art(icon, "UI-RefreshButton", "Interface\\Buttons\\UI-RefreshButton")
	icon:SetVertexColor(1, 0.86, 0.34)
	b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight")
	b:SetScript("OnClick", onClick)
	return b
end

-- The game's own button, as in the family's other windows
function Kit.button(parent, w, h, onClick)
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	function b.say(text) b:SetText(T(text)) end
	b:SetSize(w, h)
	b:SetScript("OnClick", onClick)
	return b
end

-- The game's own check box, as in the family's other windows
function Kit.check(parent, onClick)
	local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	cb:SetSize(24, 24)
	cb._label = Kit.text(parent, 11.5, Kit.PARCH)
	cb._label:SetPoint("LEFT", cb, "RIGHT", 2, 1)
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
