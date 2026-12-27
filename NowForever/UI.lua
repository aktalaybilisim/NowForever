local ADDON, ns = ...
local Kit, Parser, Tracker, Core = ns.Kit, ns.Parser, ns.Tracker, ns.Core
local L, T = ns.L, ns.T
local GOLD, PARCH, MUTED, WHITE = Kit.GOLD, Kit.PARCH, Kit.MUTED, Kit.WHITE

-- Two windows: the small one that stays on the screen, and the one with the older sessions and the settings.
local UI = {}
ns.UI = UI

local HUD = { w = 280, pad = 10, head = 25, stats = 38, foot = 19 }
local RARE, ITEM = 36, 26

local hud, win
local texts = {}     -- functions that write the words that never change but with the language
local queued = false

local function fixed(fn)
	texts[#texts + 1] = fn
	fn()
end

local function line(tip, tr, en, value, color)
	local c = color or WHITE
	tip:AddDoubleLine(T(L(tr, en)), T(value), 0.85, 0.82, 0.76, c[1], c[2], c[3])
end
local function title(tip, text) tip:AddLine(T(text), GOLD[1], GOLD[2], GOLD[3]) end
local function note(tip, text) tip:AddLine(T(text), 0.72, 0.70, 0.66, true) end

local function quality(q)
	local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
	if c then return c.r, c.g, c.b end
	return 1, 1, 1
end

local function clock(at) return date and date("%H:%M", at) or "" end
local function day(at) return date and date("%Y-%m-%d %H:%M", at) or "" end

local function coin(s) return (s.looted or 0) + (s.questMoney or 0) end
local function shownMoney(s) return coin(s) + (ns.db.withLoot and s.vendor or 0) end

-- ---------------------------------------------------------------------------------------------
-- Tooltips

local function timeTip(tip, s)
	title(tip, L("Bu oturum", "This session"))
	line(tip, "Süre", "Time", Parser.duration(Tracker.elapsed(s)))
	line(tip, "Başladı", "Started", day(s.startedAt))
	local zone = Parser.mainZone(s)
	if zone then line(tip, "En çok", "Mostly in", zone) end
end

local function xpTip(tip, s)
	local seconds = Tracker.elapsed(s)
	title(tip, "XP")
	line(tip, "Kazanılan", "Gained", Parser.number(s.xp))
	line(tip, "Görevlerden", "From quests", Parser.number(math.min(s.questXP, s.xp)))
	line(tip, "Yaratık ve keşiften", "From kills and exploring", Parser.number(s.xp - s.questXP))
	if s.levels > 0 then line(tip, "Seviye", "Levels", "+" .. s.levels, { 0.4, 0.95, 0.45 }) end
	line(tip, "Saatte", "Per hour", Parser.number(Parser.perHour(s.xp, seconds)))
	if Tracker.atMaxLevel() then return end
	local missing = Tracker.missingXP()
	if not missing then return end
	line(tip, "Seviyeye kalan", "To the next level", Parser.number(missing))
	local left = Parser.toNextLevel(missing, s.xp, seconds)
	line(tip, "Bu hızla", "At this pace", left and Parser.duration(left) or "-")
end

local function moneyTip(tip, s)
	local seconds = Tracker.elapsed(s)
	title(tip, L("Para", "Money"))
	line(tip, "Yerden toplanan", "Looted", Parser.money(s.looted))
	line(tip, "Görevlerden", "From quests", Parser.money(s.questMoney))
	line(tip, "Ganimetin satıcı değeri", "Vendor value of the loot", Parser.money(s.vendor))
	tip:AddLine(" ")
	line(tip, "Saatte, para", "Per hour, coin", Parser.money(Parser.perHour(coin(s), seconds), true))
	line(tip, "Saatte, ganimetle", "Per hour, with the loot", Parser.money(Parser.perHour(coin(s) + s.vendor, seconds), true))
	if s.repairs + s.purchases + s.other > 0 then
		tip:AddLine(" ")
		note(tip, L("Harcanan (kazançtan düşülmez)", "Spent (not taken off the earnings)"))
		if s.repairs > 0 then line(tip, "Tamir", "Repairs", Parser.money(s.repairs)) end
		if s.purchases > 0 then line(tip, "Satıcıdan alınan", "Bought from vendors", Parser.money(s.purchases)) end
		if s.other > 0 then line(tip, "Diğer (uçuş, eğitim, posta...)", "Other (flights, training, mail...)", Parser.money(s.other)) end
	end
	tip:AddLine(" ")
	tip:AddLine(T(ns.db.withLoot and L("Sağ tık: yalnız parayı göster", "Right click: show coin only")
		or L("Sağ tık: ganimetin değerini de say", "Right click: count the loot's value too")), 0.1, 1, 0.1)
end

local function questTip(tip, s)
	title(tip, L("Görevler", "Quests"))
	line(tip, "Biten", "Finished", tostring(s.quests))
	line(tip, "Verdikleri XP", "XP from them", Parser.number(s.questXP))
	line(tip, "Verdikleri para", "Money from them", Parser.money(s.questMoney))
end

local function rareTip(tip, r)
	title(tip, r.name or L("Nadir yaratık", "Rare creature"))
	local what = r.elite and L("Nadir seçkin", "Rare elite") or L("Nadir", "Rare")
	if r.level then what = what .. "  |  " .. L("Seviye ", "Level ") .. r.level end
	tip:AddLine(T(what), 0.55, 0.86, 1)
	if r.zone then line(tip, "Yer", "Place", r.sub and (r.sub .. ", " .. r.zone) or r.zone) end
	line(tip, "Saat", "Time", clock(r.at) .. "  (" .. Parser.duration(r.into) .. ")")
	tip:AddLine(" ")
	if #r.items == 0 then
		return note(tip, r.looted and L("Eşya düşmedi.", "No items dropped.") or L("Cesedi yağmalanmadı.", "Its corpse was not looted."))
	end
	title(tip, L("Düşenler", "Dropped"))
	for _, item in ipairs(r.items) do
		local name, q = item.name, item.q
		if not name then name, q = Tracker.itemName(item.id) end
		local text = "|T" .. Tracker.itemIcon(item.id) .. ":14:14|t " .. T(name or ("#" .. item.id)) .. (item.n > 1 and " x" .. item.n or "")
		tip:AddLine(text, quality(q))
	end
end

local function itemTip(tip, g)
	local name, q = Tracker.itemName(g.id)
	tip:AddLine(T(name or ("#" .. g.id)), quality(q))
	local kind = ns.KIND_NAME[g.k]
	if kind then tip:AddLine(T(L(kind[1], kind[2])), 0.72, 0.70, 0.66) end
	line(tip, "Bu oturumda", "This session", tostring(g.n))
	local each = Tracker.price(g.id)
	if each and each > 0 then line(tip, "Satıcı değeri", "Vendor value", Parser.money(each * g.n)) end
end

-- What did not fit
local function moreTip(tip, rest, isRare)
	title(tip, isRare and L("Diğer nadirler", "More rares") or L("Diğer malzemeler", "More materials"))
	for i, e in ipairs(rest) do
		if i > 25 then return note(tip, "...") end
		if isRare then tip:AddLine(T(e.name or "?"), 1, 1, 1)
		else
			local name, q = Tracker.itemName(e.id)
			tip:AddLine("|T" .. Tracker.itemIcon(e.id) .. ":14:14|t " .. T(name or ("#" .. e.id)) .. " x" .. e.n, quality(q))
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The two rows of pictures, used by both windows

local function cellTip(tip, cell)
	if cell._rest then moreTip(tip, cell._rest, cell._isRare)
	elseif cell._isRare then rareTip(tip, cell._entry)
	else itemTip(tip, cell._entry) end
end

-- A round picture in the minimap buttons' ring
local function roundButton(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(RARE, RARE)
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	b._icon = b:CreateTexture(nil, "ARTWORK")
	b._icon:SetSize(26, 26)
	b._icon:SetPoint("CENTER")
	local mask = b:CreateMaskTexture()
	mask:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(b._icon)
	b._icon:AddMaskTexture(mask)
	local ring = b:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(60, 60)
	ring:SetPoint("TOPLEFT")
	ring:SetVertexColor(0.92, 0.78, 0.42)
	return b
end

local function rareCell(parent)
	local b = roundButton(parent)
	b._more = Kit.text(b, 11, GOLD, "CENTER")
	b._more:SetPoint("CENTER")
	b._isRare = true
	Kit.tipOn(b, cellTip)
	return b
end

local function paintRare(b, r)
	local icon = b._icon
	icon:SetShown(r ~= nil)
	local look = r and (r.display or 0)
	if not r or b._look == look then return end -- (drawn again each second, a portrait may flicker)
	b._look = look
	icon:SetTexCoord(0, 1, 0, 1)
	if r.display and type(SetPortraitTextureFromCreatureDisplayID) == "function"
		and pcall(SetPortraitTextureFromCreatureDisplayID, icon, r.display) then return end
	icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
end

local function itemCell(parent)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(ITEM, ITEM)
	b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	b._icon = b:CreateTexture(nil, "ARTWORK")
	b._icon:SetAllPoints(b)
	b._icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	b._border = b:CreateTexture(nil, "OVERLAY")
	b._border:SetAllPoints(b)
	b._border:SetTexture("Interface\\Common\\WhiteIconFrame")
	b._count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
	b._count:SetPoint("BOTTOMRIGHT", -1, 2)
	b._more = Kit.text(b, 11, GOLD, "CENTER")
	b._more:SetPoint("CENTER")
	Kit.tipOn(b, cellTip)
	return b
end

local function paintItem(b, g)
	b._icon:SetShown(g ~= nil)
	b._border:SetShown(g ~= nil)
	b._count:SetShown(g ~= nil)
	if not g then return end
	b._icon:SetTexture(Tracker.itemIcon(g.id))
	b._count:SetText(g.n >= 1000 and "*" or g.n)
	local _, q = Tracker.itemName(g.id)
	b._border:SetVertexColor(quality(q))
end

-- `o`: make, paint, size, gap, perRow, rows, center
local function makeGrid(parent, width, o)
	local box, cells = CreateFrame("Frame", nil, parent), {}
	box:SetWidth(width)
	local grid = { box = box, cells = cells }
	-- Puts the list `y` under the parent's top; answers how high it is. The newest of `list` that fit are shown.
	function grid.paint(list, x, y)
		local n, most = #list, o.perRow * o.rows
		local rest
		if n > most then -- the last cell says how many more there are
			rest = {}
			local fits = {}
			for i, e in ipairs(list) do
				local out = o.dropOldest and i <= n - most + 1 or (not o.dropOldest and i >= most)
				table.insert(out and rest or fits, e)
			end
			list, n = fits, most
		end
		for i = 1, n do
			local b = cells[i]
			if not b then
				b = o.make(box)
				cells[i] = b
			end
			b._entry, b._rest = list[i], not list[i] and rest or nil
			o.paint(b, list[i])
			b._more:SetText(b._rest and "+" .. #rest or "")
			local row, at = math.floor((i - 1) / o.perRow), (i - 1) % o.perRow
			local inRow = math.min(o.perRow, n - row * o.perRow)
			local step = o.size + o.gap
			local left = o.center and math.floor((width - (inRow * step - o.gap)) / 2) or 0
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", left + at * step, -row * step)
			b:Show()
		end
		for i = n + 1, #cells do cells[i]:Hide() end
		box:SetShown(n > 0)
		if n == 0 then return 0 end
		local h = math.ceil(n / o.perRow) * (o.size + o.gap)
		box:SetHeight(h)
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", x, -y)
		return h
	end
	return grid
end

local function rareGrid(parent, width, center)
	return makeGrid(parent, width, { make = rareCell, paint = paintRare, size = RARE, gap = 5, rows = 2, center = center,
		perRow = math.floor((width + 5) / (RARE + 5)), dropOldest = true })
end
local function itemGrid(parent, width, center)
	return makeGrid(parent, width, { make = itemCell, paint = paintItem, size = ITEM, gap = 5, rows = 3, center = center,
		perRow = math.floor((width + 5) / (ITEM + 5)) })
end

-- ---------------------------------------------------------------------------------------------
-- The window on the screen

local function column(x, w, tip)
	local b = CreateFrame("Button", nil, hud._body)
	b:SetSize(w, 34)
	b:SetPoint("TOPLEFT", HUD.pad + x, -(HUD.head + 3))
	b._name = Kit.text(b, 9.5, MUTED)
	b._name:SetPoint("TOPLEFT", 2, -1)
	b._value = Kit.text(b, 13, WHITE)
	b._value:SetPoint("TOPLEFT", 2, -14)
	Kit.tipOn(b, function(tooltip)
		local s = Tracker.current()
		if s then tip(tooltip, s) end
	end)
	return b
end

local function setShown(on)
	ns.db.hudShown = on
	UI.update()
	hud:SetShown(on or ns.EditMode.isEditing())
	ns.EditMode.setOpened(on)
end

-- The clock, or the window
local function setIcon(on)
	GameTooltip:Hide()
	ns.db.hudIcon = on
	UI.update()
end

function UI.toggle()
	local open = ns.db.hudShown and hud:IsVisible() and not ns.db.hudIcon
	ns.db.hudIcon = false
	setShown(not open)
end

-- Edit Mode shows it even when it is closed
function UI.setPreview(on) hud:SetShown(on or ns.db.hudShown) end

local function clockTip(tip)
	local s = Tracker.current()
	title(tip, ns.TITLE)
	if s then
		local seconds = Tracker.elapsed(s)
		line(tip, "Süre", "Time", Parser.duration(seconds))
		line(tip, "XP", "XP", Parser.number(s.xp) .. "  (" .. Parser.number(Parser.perHour(s.xp, seconds)) .. L(" / saat)", " an hour)"))
		line(tip, "Para", "Money", Parser.money(shownMoney(s)))
		if #s.rares > 0 then line(tip, "Kesilen nadirler", "Rares killed", tostring(#s.rares)) end
		tip:AddLine(" ")
	end
	tip:AddLine(T(L("Sol tık: pencereyi aç", "Left click: open the window")), 0.1, 1, 0.1)
	tip:AddLine(T(L("Sağ tık: eski oturumlar", "Right click: older sessions")), 0.1, 1, 0.1)
	tip:AddLine(T(L("Sürükle: yerini değiştir", "Drag: move it")), 0.8, 0.8, 0.8)
end

local function buildClock(drop)
	local b = roundButton(hud)
	b:SetPoint("CENTER")
	b._icon:SetTexture(ns.LOGO)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then return UI.toggleWindow("sessions") end
		setIcon(false)
	end)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function()
		GameTooltip:Hide()
		hud:GetScript("OnDragStart")(hud)
	end)
	b:SetScript("OnDragStop", function() drop(hud) end)
	Kit.tipOn(b, clockTip)
	return b
end

local function buildHud()
	-- "When to show" hides the holder, so that the window itself goes on being open or closed
	local holder = CreateFrame("Frame", nil, UIParent)
	holder:SetAllPoints(UIParent)
	hud = CreateFrame("Frame", "NowForeverHud", holder)
	hud._holder = holder
	hud:SetSize(HUD.w, 100)
	hud:SetFrameStrata("LOW")
	hud:SetClampedToScreen(true)
	hud:SetMovable(true)
	hud:SetDontSavePosition(true)
	hud:EnableMouse(true)
	hud:RegisterForDrag("LeftButton")
	-- Everything but the clock, which stands alone
	local body = Kit.frame(nil, hud)
	body:SetAllPoints(hud)
	Kit.slimBack(body)
	hud._body = body
	local function drop(self)
		if not self._moving then return end
		self._moving = nil
		self:StopMovingOrSizing()
		ns.EditMode.saveWhereItIs()
	end
	hud:SetScript("OnDragStart", function(self)
		self:SetMovable(true) -- LibEditMode leaves it off
		self:StartMoving()
		self._moving = true
	end)
	hud:SetScript("OnDragStop", drop)
	hud:HookScript("OnHide", drop)
	hud._clock = buildClock(drop)

	local icon = body:CreateTexture(nil, "ARTWORK")
	icon:SetSize(15, 15)
	icon:SetPoint("TOPLEFT", 8, -6)
	icon:SetTexture(ns.LOGO)
	local name = Kit.text(body, 11.5, GOLD)
	name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
	name:SetText(ns.TITLE)

	local reset = Kit.resetButton(body, function()
		GameTooltip:Hide()
		Tracker.reset()
	end)
	reset:SetPoint("LEFT", name, "RIGHT", 6, 0)
	Kit.tipOn(reset, function(tip)
		title(tip, L("Yeni oturum", "New session"))
		note(tip, L("Bu oturumu listeye koyar, sayaçları sıfırdan başlatır.", "Puts this session on the list and starts again from zero."))
	end)
	hud._reset = reset

	local close = Kit.redButton(body, "close", 18, function() setShown(false) end)
	close:SetPoint("TOPRIGHT", -5, -4)
	hud._close = close
	local mini = Kit.redButton(body, "mini", 18, function() setIcon(true) end)
	mini:SetPoint("RIGHT", close, "LEFT", -2, 0)
	hud._mini = mini
	local fold = Kit.redButton(body, "condense", 18, function()
		ns.db.hudCollapsed = not ns.db.hudCollapsed
		UI.update()
	end)
	fold:SetPoint("RIGHT", mini, "LEFT", -2, 0)
	hud._fold = fold
	Kit.tipOn(close, function(tip) title(tip, L("Kapat (/now açar)", "Close (/now opens it)")) end)
	Kit.tipOn(mini, function(tip) title(tip, L("Saat ikonuna küçült", "Shrink to a clock")) end)
	Kit.tipOn(fold, function(tip)
		title(tip, ns.db.hudCollapsed and L("Hepsini göster", "Show everything") or L("Yalnız üst satır", "Top row only"))
	end)

	Kit.divider(body, -HUD.head)
	hud._time = column(0, 64, timeTip)
	hud._xp = column(68, 76, xpTip)
	hud._money = column(148, 112, moneyTip)
	hud._money:RegisterForClicks("RightButtonUp")
	hud._money:SetScript("OnClick", function(self)
		ns.db.withLoot = not ns.db.withLoot
		UI.update()
		UI.refreshSettings()
		self:GetScript("OnEnter")(self)
	end)

	hud._rares = rareGrid(body, HUD.w - 2 * HUD.pad, true)
	hud._items = itemGrid(body, HUD.w - 2 * HUD.pad, true)

	local foot = CreateFrame("Frame", nil, body)
	foot:SetHeight(HUD.foot)
	Kit.divider(foot, 0)
	hud._foot = foot
	hud._quests = Kit.link(foot, 10)
	hud._quests:SetPoint("LEFT", 0, -2)
	hud._quests._tip = function(self)
		local s = Tracker.current()
		if s then Kit.tip(self, function(tip) questTip(tip, s) end) end
	end
	local settings = Kit.link(foot, 10, function() UI.toggleWindow("settings") end)
	settings:SetPoint("RIGHT", 0, -2)
	local sessions = Kit.link(foot, 10, function() UI.toggleWindow("sessions") end)
	sessions:SetPoint("RIGHT", settings, "LEFT", -4, 0)
	local wanted = Kit.link(foot, 10, function() UI.toggleWindow("wanted") end)
	wanted:SetPoint("RIGHT", sessions, "LEFT", -4, 0)
	hud._sessions, hud._settings, hud._wanted = sessions, settings, wanted
	fixed(function()
		hud._time._name:SetText(T(L("Süre", "Time")))
		hud._xp._name:SetText("XP")
		sessions.say(L("Oturumlar", "Sessions"))
		settings.say(L("Ayarlar", "Settings"))
	end)
end

function UI.updateTime()
	if hud and hud:IsVisible() then hud._time._value:SetText(Parser.duration(Tracker.elapsed())) end
	if win and win:IsVisible() and win._page == "sessions" and win._chosen == nil then UI.paintDetail() end
end

function UI.update()
	local s = Tracker.current()
	if not (hud and s) then return end
	local clock = ns.db.hudIcon == true
	hud._clock:SetShown(clock)
	hud._body:SetShown(not clock)
	if clock then return hud:SetSize(RARE, RARE) end
	hud:SetWidth(HUD.w)
	hud._time._value:SetText(Parser.duration(Tracker.elapsed(s)))
	hud._xp._value:SetText(Parser.number(s.xp))
	hud._money._name:SetText(T(ns.db.withLoot and L("Para + ganimet", "Money + loot") or L("Para", "Money")))
	hud._money._value:SetText(Parser.money(shownMoney(s), true))

	local small = ns.db.hudCollapsed == true
	Kit.paintRed(hud._fold, small and "expand" or "condense")
	local y = HUD.head + HUD.stats + 2
	for _, part in ipairs({ { hud._rares, s.rares }, { hud._items, Parser.sortGathered(s.gather) } }) do
		local h = part[1].paint(small and {} or part[2], HUD.pad, y)
		if h > 0 then y = y + h + 2 end
	end
	hud._foot:SetShown(not small)
	if not small then
		hud._quests.say(L("Görevler (" .. s.quests .. ")", "Quests (" .. s.quests .. ")"), s.quests > 0 and PARCH or MUTED)
		local n = #ns.Wanted.list()
		hud._wanted.say(n > 0 and L("Aranan (" .. n .. ")", "Wanted (" .. n .. ")") or L("Aranan", "Wanted"), n > 0 and PARCH or MUTED)
		hud._foot:ClearAllPoints()
		hud._foot:SetPoint("TOPLEFT", HUD.pad - 2, -y)
		hud._foot:SetPoint("TOPRIGHT", -(HUD.pad - 2), -y)
		y = y + HUD.foot
	end
	hud:SetHeight(y + 5)
end

-- Many things change at once when a corpse is looted: one new picture for all of them
function UI.queue()
	if queued then return end
	queued = true
	C_Timer.After(0.1, function()
		queued = false
		UI.update()
		if not (win and win:IsVisible()) then return end
		if win._page == "sessions" then UI.paintSessions() elseif win._page == "wanted" then UI.paintWanted() end
	end)
end

-- A session began or ended
function UI.sessionChanged()
	UI.update()
	if win then
		win._chosen = nil
		if win:IsVisible() and win._page == "sessions" then UI.paintSessions() end
	end
end

-- ---------------------------------------------------------------------------------------------
-- The big window: sessions, the Wanted list and settings

local WIN = { w = 590, h = 484, list = 232, row = 38, top = 58 }

local function buildSessions(page)
	local scroll, child = Kit.scroll(page)
	scroll:SetPoint("TOPLEFT", 14, -WIN.top)
	scroll:SetPoint("BOTTOMLEFT", 14, 14)
	scroll:SetWidth(WIN.list)
	child:SetSize(WIN.list, 1)
	page._scroll, page._child, page._rows = scroll, child, {}

	local d = CreateFrame("Frame", nil, page)
	d:SetPoint("TOPLEFT", 14 + WIN.list + 26, -WIN.top)
	d:SetPoint("BOTTOMRIGHT", -16, 14)
	local width = WIN.w - WIN.list - 14 - 26 - 16
	d._head = Kit.text(d, 13, GOLD)
	d._head:SetPoint("TOPLEFT")
	d._lines = {}
	d._rares, d._items = rareGrid(d, width), itemGrid(d, width)
	d._rareHead, d._itemHead = Kit.text(d, 11, GOLD), Kit.text(d, 11, GOLD)
	d._delete = Kit.button(d, 104, 22, function()
		local s = win._chosen
		if not s then return end
		if win._sure ~= s then -- the first click asks
			win._sure = s
			return UI.paintDetail()
		end
		Tracker.delete(s)
		win._chosen, win._sure = nil, nil
		UI.paintSessions()
	end)
	d._delete:SetPoint("BOTTOMRIGHT")
	page._detail = d
end

local function sessionRow(page, i)
	local r = page._rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, page._child)
	r:SetSize(WIN.list, WIN.row)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * WIN.row)
	r._mark = r:CreateTexture(nil, "BACKGROUND")
	r._mark:SetAllPoints(r)
	r._mark:SetTexture(Kit.GLOW)
	r._mark:SetBlendMode("ADD")
	r._mark:SetVertexColor(1, 0.82, 0.3, 0.55)
	r:SetHighlightTexture(Kit.GLOW, "ADD")
	r._top, r._bottom = Kit.text(r, 11.5, PARCH), Kit.text(r, 10.5, MUTED)
	for _, fs in ipairs({ r._top, r._bottom }) do
		fs:SetWidth(WIN.list - 12)
		fs:SetWordWrap(false)
	end
	r._top:SetPoint("TOPLEFT", 6, -5)
	r._bottom:SetPoint("TOPLEFT", 6, -21)
	r:SetScript("OnClick", function(self)
		win._chosen, win._sure = self._session, nil
		UI.paintSessions()
	end)
	page._rows[i] = r
	return r
end

local function sessionName(s)
	local zone = Parser.mainZone(s)
	return (s and s.startedAt and day(s.startedAt) or "") .. (zone and "  " .. zone or "")
end

function UI.paintSessions()
	local page = win._sessions
	local list = ns.charDb.sessions
	for i = 0, #list do
		local r, s = sessionRow(page, i + 1), list[i] or Tracker.current()
		r._session = list[i] -- nil: the one that is running
		r._top:SetText(T(i == 0 and L("Bu oturum", "This session") or sessionName(s)))
		r._bottom:SetText(T(Parser.duration(Tracker.elapsed(s)) .. "  |  " .. Parser.number(s.xp) .. " XP  |  " .. Parser.money(coin(s), true)))
		r._mark:SetShown(win._chosen == list[i])
		r:Show()
	end
	for i = #list + 2, #page._rows do page._rows[i]:Hide() end
	page._child:SetHeight((#list + 1) * WIN.row)
	page._scroll.sync()
	UI.paintDetail()
end

function UI.paintDetail()
	local d = win._sessions._detail
	local s = win._chosen or Tracker.current()
	if not s then return end
	local seconds = Tracker.elapsed(s)
	d._head:SetText(T(win._chosen and sessionName(s) or L("Bu oturum", "This session")))
	local rows = {
		{ L("Süre", "Time"), Parser.duration(seconds) },
		{ "XP", Parser.number(s.xp) .. (s.levels > 0 and "  (+" .. s.levels .. L(" seviye)", s.levels > 1 and " levels)" or " level)") or "") },
		{ L("Saatte XP", "XP per hour"), Parser.number(Parser.perHour(s.xp, seconds)) },
		{ L("Biten görevler", "Quests finished"), s.quests .. (s.questXP > 0 and "  (" .. Parser.number(s.questXP) .. " XP)" or "") },
		{ L("Yerden toplanan para", "Money looted"), Parser.money(s.looted) },
		{ L("Görevlerden para", "Money from quests"), Parser.money(s.questMoney) },
		{ L("Ganimetin satıcı değeri", "Vendor value of the loot"), Parser.money(s.vendor) },
		{ L("Saatte para (ganimetle)", "Gold per hour (with loot)"), Parser.money(Parser.perHour(coin(s) + s.vendor, seconds), true) },
		{ L("Harcanan (kazançtan düşülmez)", "Spent (not taken off)"), Parser.money(s.repairs + s.purchases + s.other) },
	}
	local y = 22
	for i, row in ipairs(rows) do
		local l = d._lines[i]
		if not l then
			l = { Kit.text(d, 11, MUTED), Kit.text(d, 11, WHITE, "RIGHT") }
			d._lines[i] = l
		end
		l[1]:SetPoint("TOPLEFT", 0, -y)
		l[2]:SetPoint("TOPRIGHT", 0, -y)
		l[1]:SetText(T(row[1]))
		l[2]:SetText(T(row[2]))
		y = y + 16
	end
	y = y + 8
	local function part(head, grid, list, text)
		head:SetShown(#list > 0)
		if #list > 0 then
			head:SetPoint("TOPLEFT", 0, -y)
			head:SetText(T(text .. " (" .. #list .. ")"))
			y = y + 17
		end
		y = y + grid.paint(list, 0, y)
		if #list > 0 then y = y + 4 end
	end
	part(d._rareHead, d._rares, s.rares, L("Kesilen nadirler", "Rares killed"))
	part(d._itemHead, d._items, Parser.sortGathered(s.gather), L("Toplananlar", "Gathered"))
	d._delete:SetShown(win._chosen ~= nil)
	d._delete.say(win._sure and win._sure == win._chosen and L("Emin misin?", "Sure?") or L("Sil", "Delete"))
end

-- Who attacked us (Wanted.lua)

local function className(class)
	return class and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class) or nil
end

-- "Level 23 Orc Warrior", of what is known
local function whoIs(e)
	local parts = {}
	if e.level then parts[1] = L("Seviye ", "Level ") .. (e.level > 0 and e.level or "??") end
	parts[#parts + 1] = e.race
	parts[#parts + 1] = className(e.class)
	return table.concat(parts, " ")
end

local function attacks(e) return L(e.count .. " saldırı", e.count .. (e.count == 1 and " attack" or " attacks")) end

local function wantedTip(tip, row)
	local e = row._entry
	title(tip, e.name .. (e.realm and "-" .. e.realm or ""))
	local who = whoIs(e)
	if who ~= "" then tip:AddLine(T(who), 0.55, 0.86, 1) end
	line(tip, "Saldırı", "Attacks", tostring(e.count))
	line(tip, "Son saldırı", "Last attack", day(e.last))
	if e.zone then line(tip, "Yer", "Place", e.sub and (e.sub .. ", " .. e.zone) or e.zone) end
	line(tip, "İlk saldırı", "First attack", day(e.first))
	if not e.sure then
		tip:AddLine(" ")
		note(tip, L("Kesin değil: hasar alırken seni hedef almıştı ve savaştaydı, ama oyun kimin vurduğunu söylemedi.",
			"Not certain: this player was fighting and had you as the target while you were being hit, but the game did not say who hit you."))
	end
end

local function buildWanted(page)
	local scroll, child = Kit.scroll(page)
	scroll:SetPoint("TOPLEFT", 14, -WIN.top)
	scroll:SetPoint("BOTTOMRIGHT", -32, 58)
	child:SetSize(WIN.w - 46, 1)
	page._scroll, page._child, page._rows = scroll, child, {}
	page._empty = Kit.text(page, 12, MUTED, "CENTER")
	page._empty:SetPoint("TOP", 0, -WIN.top - 60)
	page._note = Kit.text(page, 10.5, MUTED)
	page._note:SetPoint("BOTTOMLEFT", 18, 16)
	page._note:SetWidth(WIN.w - 36)
	page._note:SetSpacing(2)
end

local function wantedRow(page, i)
	local r = page._rows[i]
	if r then return r end
	local width = WIN.w - 46
	r = CreateFrame("Button", nil, page._child)
	r:SetSize(width, WIN.row)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * WIN.row)
	r:SetHighlightTexture(Kit.GLOW, "ADD")
	r._icon = r:CreateTexture(nil, "ARTWORK")
	r._icon:SetSize(28, 28)
	r._icon:SetPoint("LEFT", 4, 0)
	r._name, r._who = Kit.text(r, 12.5, PARCH), Kit.text(r, 10.5, MUTED)
	r._count, r._when = Kit.text(r, 11, WHITE), Kit.text(r, 10.5, MUTED)
	for k, at in pairs({ _name = { 40, -5, 220 }, _who = { 40, -21, 220 }, _count = { 268, -5, 180 }, _when = { 268, -21, 180 } }) do
		r[k]:SetPoint("TOPLEFT", at[1], at[2])
		r[k]:SetWidth(at[3])
		r[k]:SetWordWrap(false)
	end
	r._remove = Kit.button(r, 78, 20, function()
		if win._sure ~= r._entry then -- the first click asks
			win._sure = r._entry
			return UI.paintWanted()
		end
		win._sure = nil
		ns.Wanted.remove(r._entry)
	end)
	r._remove:SetPoint("RIGHT", -10, 0)
	Kit.tipOn(r, wantedTip)
	page._rows[i] = r
	return r
end

function UI.paintWanted()
	local page, list = win._wanted, ns.Wanted.list()
	for i, e in ipairs(list) do
		local r = wantedRow(page, i)
		r._entry = e
		local at = e.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[e.class]
		if at then
			r._icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
			r._icon:SetTexCoord(at[1], at[2], at[3], at[4])
		else
			r._icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
			r._icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		end
		local c = e.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.class]
		r._name:SetTextColor(c and c.r or PARCH[1], c and c.g or PARCH[2], c and c.b or PARCH[3])
		r._name:SetText(e.name) -- a player's name as it is
		r._who:SetText(T(whoIs(e)))
		r._count:SetText(T(attacks(e) .. (e.sure and "" or L("  (kesin değil)", "  (not certain)"))))
		r._when:SetText(T(day(e.last) .. (e.zone and "  " .. e.zone or "")))
		r._remove.say(win._sure == e and L("Emin misin?", "Sure?") or L("Çıkar", "Remove"))
		r:Show()
	end
	for i = #list + 1, #page._rows do page._rows[i]:Hide() end
	page._child:SetHeight(math.max(1, #list * WIN.row))
	page._scroll.sync()
	page._empty:SetShown(#list == 0)
	page._empty:SetText(T(L("Sana saldıran karşı taraftan oyuncular burada listelenir.", "Players of the other faction who attack you are listed here.")))
	local meter = ns.Wanted.meterOn()
	page._note:SetText(T(meter == nil and L("Savaş kaydından okunur: sana ya da hayvanına vuran, büyü yapan her karşı taraf oyuncusu. Yeni oturum listeyi silmez.",
			"Read from the combat log: every player of the other faction who hits you or your pet, or casts on you. A new session does not empty it.")
		or meter and L("Savaş bitince oyunun hasar ölçerinden, ölünce ölüm özetinden okunur. Hasar vermeyen saldırı görülmez. Yeni oturum listeyi silmez.",
			"Read after the fight from the game's damage meter, and from the death recap. An attack that did no damage is not seen. A new session does not empty it.")
		or L("Oyunun hasar ölçeri kapalı, bu yüzden saldıranlar çoğunlukla tahmin edilir. Kesin olması için aç: Seçenekler > Advanced Options > Damage Meter.",
			"The game's damage meter is off, so attackers are mostly guessed. To be certain, turn it on: Options > Advanced Options > Damage Meter.")))
end

local LANGUAGES = { { nil, "Oyunun dili", "Game's language" }, { "en", "English", "English" }, { "tr", "Türkçe", "Türkçe" } }

local function buildSettings(page)
	page._checks = {}
	local y = WIN.top + 4
	local function check(key, tr, en, apply)
		local cb = Kit.check(page, function(self)
			local on = self:GetChecked() and true or false
			ns.db[key] = on
			if apply then apply(on) end
		end)
		cb:SetPoint("TOPLEFT", 20, -y)
		cb._key = key
		page._checks[#page._checks + 1] = cb
		fixed(function() cb.say(L(tr, en)) end)
		y = y + 27
	end
	check("minimap", "Minimap düğmesini göster", "Show the minimap button", ns.MinimapButton.show)
	check("withLoot", "Pencerede ganimetin satıcı değerini de paraya ekle", "Add the loot's vendor value to the money in the window",
		UI.update)
	check("hideInDungeon", "Dungeon Book Forever varken zindanlarda gizle", "Hide in dungeons when Dungeon Book Forever is there",
		function() ns.EditMode.updateShown() end)
	check("hideInCombat", "Savaşta gizle (saat ikonu da gizlenir)", "Hide in combat (the clock too)", function() ns.EditMode.updateShown() end)
	check("newAfterBreak", "Yarım saatten uzun aradan sonra yeni oturum başlat", "Start a new session after a break of more than half an hour")

	check("warnTarget", "Karşı taraftan biri seni hedef alınca uyar", "Warn when a player of the other faction targets you")
	check("warnStealth", "Yakınında gizlenen düşmanı haber ver", "Warn about an enemy hiding near you")
	check("warnSound", "Uyarılarda ses çal", "Play a sound with the warnings")

	y = y + 10
	local head = Kit.text(page, 11.5, GOLD)
	head:SetPoint("TOPLEFT", 20, -y)
	y = y + 20
	page._langs = {}
	local before
	for i, lang in ipairs(LANGUAGES) do
		local b = Kit.link(page, 11.5, function() Core.setLanguage(lang[1]) end)
		if before then b:SetPoint("LEFT", before, "RIGHT", 14, 0) else b:SetPoint("TOPLEFT", 16, -y) end
		before = b
		page._langs[i] = b
	end
	y = y + 34
	local where = Kit.text(page, 11, MUTED)
	where:SetPoint("TOPLEFT", 20, -y)
	where:SetWidth(WIN.w - 40)
	where:SetSpacing(3)
	fixed(function()
		head:SetText(T(L("Dil", "Language")))
		where:SetText(T(L("Pencerenin yeri, boyutu ve ne zaman görüneceği oyunun Düzen Modu'nda ayarlanır (Esc > Düzen Modu). Başlığından da sürüklenir. /now place ilk yerine koyar.",
			"The window's place, size and when it shows are set in the game's Edit Mode (Esc > Edit Mode). It can be dragged by its title too. /now place puts it back.")))
	end)
end

function UI.refreshSettings()
	if not win then return end
	for _, cb in ipairs(win._settings._checks) do cb:SetChecked(ns.db[cb._key] == true) end
	for i, lang in ipairs(LANGUAGES) do
		win._settings._langs[i].say(L(lang[2], lang[3]), ns.db.lang == lang[1] and GOLD or MUTED)
	end
end

local PAGES = { { "sessions", "Oturumlar", "Sessions" }, { "wanted", "Arananlar", "Wanted" }, { "settings", "Ayarlar", "Settings" } }

local function showPage(name)
	win._page, win._sure = name, nil
	for _, p in ipairs(PAGES) do
		win["_" .. p[1]]:SetShown(name == p[1])
		win._tabs[p[1]].say(L(p[2], p[3]), name == p[1] and GOLD or MUTED)
	end
	if name == "sessions" then UI.paintSessions() elseif name == "wanted" then UI.paintWanted() else UI.refreshSettings() end
end

local function buildWindow()
	win = Kit.frame("NowForeverFrame", UIParent)
	win:Hide()
	win:SetSize(WIN.w, WIN.h)
	win:SetPoint("CENTER", 0, 40)
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:RegisterForDrag("LeftButton")
	win:SetScript("OnDragStart", win.StartMoving)
	win:SetScript("OnDragStop", win.StopMovingOrSizing)
	win:HookScript("OnHide", win.StopMovingOrSizing)
	Kit.windowBack(win)
	table.insert(UISpecialFrames, "NowForeverFrame") -- Esc closes it

	local name = Kit.text(win, 14, GOLD, "CENTER")
	name:SetPoint("TOP", 0, -11)
	name:SetText(ns.TITLE)
	local close = Kit.redButton(win, "close", 22, function() win:Hide() end)
	close:SetFrameLevel(win:GetFrameLevel() + 20)
	close:SetPoint("TOPRIGHT", -6, -6)
	win._tabs = {}
	local before
	for _, p in ipairs(PAGES) do
		local page = p[1]
		local b = Kit.link(win, 12, function() showPage(page) end)
		if before then b:SetPoint("LEFT", before, "RIGHT", 14, 0) else b:SetPoint("TOPLEFT", 14, -30) end
		before = b
		win._tabs[page] = b
		win["_" .. page] = CreateFrame("Frame", nil, win)
		win["_" .. page]:SetAllPoints(win)
	end
	Kit.divider(win, -50)
	buildSessions(win._sessions)
	buildWanted(win._wanted)
	buildSettings(win._settings)
end

function UI.openWindow(page)
	if not win then buildWindow() end
	win:Show()
	showPage(page)
end

function UI.toggleWindow(page)
	if win and win:IsShown() and win._page == page then win:Hide() else UI.openWindow(page) end
end

function UI.refreshTexts()
	for _, fn in ipairs(texts) do fn() end
	UI.update()
	ns.EditMode.refreshTexts()
	if win and win._page then showPage(win._page) end
end

function UI.init()
	buildHud()
	hud:SetShown(ns.db.hudShown)
	-- Names and colours of items that came late
	ns.on("GET_ITEM_INFO_RECEIVED", function(itemID)
		local s = Tracker.current()
		for _, g in ipairs(s and s.gather or {}) do
			if g.id == itemID then return UI.queue() end
		end
	end)
end
