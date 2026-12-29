local ADDON, ns = ...
local Kit, Parser, Tracker, Core = ns.Kit, ns.Parser, ns.Tracker, ns.Core
local L, T = ns.L, ns.T
local GOLD, PARCH, MUTED, WHITE = Kit.GOLD, Kit.PARCH, Kit.MUTED, Kit.WHITE

-- Two windows: the small one that stays on the screen, and the one with the older sessions and the settings.
local UI = {}
ns.UI = UI

local HUD = { w = 280, pad = 10, head = 25, stats = 38, items = 17, foot = 19 }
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
-- For a row of a list, where the whole date does not fit beside the rest
local function shortDay(at) return date and date("%m-%d %H:%M", at) or "" end

local function coin(s) return (s.looted or 0) + (s.questMoney or 0) + (s.trade or 0) end
local function shownMoney(s) return coin(s) + (ns.db.withLoot and s.vendor or 0) end

-- ---------------------------------------------------------------------------------------------
-- Tooltips

local function timeTip(tip, s)
	local running = s == Tracker.current()
	title(tip, running and L("Bu oturum", "This session") or L("Süre", "Time"))
	line(tip, "Süre", "Time", Parser.duration(Tracker.elapsed(s)))
	line(tip, "Başladı", "Started", day(s.startedAt))
	if not running and s.endedAt then line(tip, "Bitti", "Ended", day(s.endedAt)) end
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
	if s ~= Tracker.current() or Tracker.atMaxLevel() then return end -- the next level is the running session's
	local missing = Tracker.missingXP()
	if not missing then return end
	line(tip, "Seviyeye kalan", "To the next level", Parser.number(missing))
	local left = Parser.toNextLevel(missing, s.xp, seconds)
	line(tip, "Bu hızla", "At this pace", left and Parser.duration(left) or "-")
end

-- `plain`: without the small window's right click
local function moneyTip(tip, s, plain)
	local seconds = Tracker.elapsed(s)
	title(tip, L("Para", "Money"))
	line(tip, "Yerden toplanan", "Looted", Parser.money(s.looted))
	line(tip, "Görevlerden", "From quests", Parser.money(s.questMoney))
	if (s.trade or 0) > 0 then line(tip, "Takaslardan", "From trades", Parser.money(s.trade)) end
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
	if plain then return end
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
	if g.all then line(tip, "Sıfırlamadan beri", "Since the reset", tostring(g.n)) end
	line(tip, "Bu oturumda", "This session", tostring(g.all or g.n))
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

-- A round picture in the minimap buttons' ring. area: PWui's, for the ring (the screen's when not said)
local function roundButton(parent, area)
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
	Kit.ring(ring, area or "hud")
	return b
end

local function rareCell(parent, area)
	local b = roundButton(parent, area)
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

local function rareGrid(parent, width, center, area)
	return makeGrid(parent, width, { make = function(box) return rareCell(box, area) end, paint = paintRare, size = RARE, gap = 5,
		rows = 2, center = center, perRow = math.floor((width + 5) / (RARE + 5)), dropOldest = true })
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

	Kit.divider(body, -HUD.head, "hud")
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

	-- The materials' own row: a word that hides them, and a button that empties their list and nothing else
	local head = CreateFrame("Frame", nil, body)
	head:SetHeight(HUD.items)
	hud._itemsHead = head
	local shown = Kit.link(head, 10, function(self)
		ns.db.hudItems = not ns.db.hudItems
		UI.update()
		self:GetScript("OnEnter")(self)
	end)
	shown:SetPoint("LEFT", 0, 0)
	shown._tip = function(self)
		Kit.tip(self, function(tip)
			title(tip, L("Toplananlar", "Gathered"))
			tip:AddLine(T(ns.db.hudItems and L("Tıkla: listeyi gizle", "Click: hide the list")
				or L("Tıkla: listeyi göster", "Click: show the list")), 0.1, 1, 0.1)
		end)
	end
	hud._itemsShown = shown
	local empty = Kit.resetButton(head, function()
		GameTooltip:Hide()
		Tracker.resetItems()
	end, 15)
	empty:SetPoint("RIGHT", -2, 0)
	Kit.tipOn(empty, function(tip)
		title(tip, L("Toplananları sıfırla", "Reset the gathered"))
		note(tip, L("Yalnız bu listeyi boşaltır: süre, XP ve para saymaya devam eder. Oturumun kaydında hepsi durur.",
			"Empties this list only: time, XP and money go on counting. The session's record keeps them all."))
	end)
	hud._itemsReset = empty

	local foot = CreateFrame("Frame", nil, body)
	foot:SetHeight(HUD.foot)
	Kit.divider(foot, 0, "hud")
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
	local h = hud._rares.paint(small and {} or s.rares, HUD.pad, y)
	if h > 0 then y = y + h + 2 end
	local items = small and {} or Tracker.shownItems(s)
	hud._itemsHead:SetShown(#items > 0)
	if #items > 0 then
		local open = ns.db.hudItems ~= false
		hud._itemsShown.say(L("Toplananlar (" .. #items .. ")", "Gathered (" .. #items .. ")"), open and PARCH or MUTED)
		hud._itemsHead:ClearAllPoints()
		hud._itemsHead:SetPoint("TOPLEFT", HUD.pad - 2, -y)
		hud._itemsHead:SetPoint("TOPRIGHT", -(HUD.pad - 2), -y)
		y = y + HUD.items
		if not open then items = {} end
	end
	h = hud._items.paint(items, HUD.pad, y)
	if h > 0 then y = y + h + 2 end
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
		if win._page == "sessions" then UI.paintSessions() elseif win._page == "wanted" then UI.paintWanted()
		elseif win._page == "recap" then UI.paintRecap() end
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
-- The big window: sessions, the Wanted list, what happened and settings

-- The window, and the inset the pages lie in (w, h): Kit.chrome leaves 12 at the sides, 86 above and 14 under it
local WIN = { frameW = 614, frameH = 540, w = 590, h = 440, list = 232, row = 38, top = 12 }

-- The session that is looked at: the chosen one, else the one that runs
local function shownSession() return win._chosen or Tracker.current() end

-- A number of the session, written as the small window writes it: the name, the number, and how fast it came
local function tile(d, x, w, tip)
	local b = CreateFrame("Button", nil, d)
	b:SetSize(w, 50)
	b:SetPoint("TOPLEFT", x, -46)
	b._name = Kit.text(b, 10.5, MUTED)
	b._name:SetPoint("TOPLEFT", 0, 0)
	b._value = Kit.text(b, 15, WHITE)
	b._value:SetPoint("TOPLEFT", 0, -15)
	b._pace = Kit.text(b, 10.5, MUTED)
	b._pace:SetPoint("TOPLEFT", 0, -36)
	Kit.tipOn(b, function(tooltip)
		local s = shownSession()
		if s then tip(tooltip, s) end
	end)
	return b
end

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
	d._height = WIN.h - WIN.top - 14
	d._head = Kit.text(d, 14, GOLD)
	d._head:SetPoint("TOPLEFT")
	d._when = Kit.text(d, 10.5, MUTED)
	d._when:SetPoint("TOPLEFT", 0, -19)
	for _, fs in ipairs({ d._head, d._when }) do
		fs:SetWidth(width)
		fs:SetWordWrap(false)
	end
	Kit.divider(d, -36)
	d._time = tile(d, 0, 80, timeTip)
	d._xp = tile(d, 84, 100, xpTip)
	d._money = tile(d, 190, width - 190, function(tip, s) moneyTip(tip, s, true) end)
	d._lines = {}
	d._rares, d._items = rareGrid(d, width, nil, "windows"), itemGrid(d, width)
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

-- Where and how long above, when and what it brought under them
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
	r._time, r._sum = Kit.text(r, 11.5, WHITE, "RIGHT"), Kit.text(r, 10.5, MUTED, "RIGHT")
	r._top:SetWidth(WIN.list - 12 - 62)
	r._top:SetWordWrap(false)
	r._bottom:SetWordWrap(false)
	r._top:SetPoint("TOPLEFT", 6, -5)
	r._bottom:SetPoint("TOPLEFT", 6, -21)
	r._time:SetPoint("TOPRIGHT", -6, -5)
	r._sum:SetPoint("TOPRIGHT", -6, -21)
	r:SetScript("OnClick", function(self)
		win._chosen, win._sure = self._session, nil
		UI.paintSessions()
	end)
	page._rows[i] = r
	return r
end

-- A session's two names: "This session" and where, or where and when (`short`: the date as a list's row has it)
local function sessionNames(s, running, short)
	local zone, at = Parser.mainZone(s), s.startedAt and (short and shortDay or day)(s.startedAt) or ""
	if running then return L("Bu oturum", "This session"), zone or "" end
	if zone then return zone, at end
	return at, ""
end

function UI.paintSessions()
	local page = win._sessions
	local list = ns.charDb.sessions
	for i = 0, #list do
		local r, s = sessionRow(page, i + 1), list[i] or Tracker.current()
		r._session = list[i] -- nil: the one that is running
		local top, bottom = sessionNames(s, i == 0, true)
		r._top:SetText(T(top))
		r._time:SetText(Parser.duration(Tracker.elapsed(s)))
		r._sum:SetText(Parser.number(s.xp) .. " XP   " .. Parser.money(coin(s), true))
		-- the lower line's left half gets what the numbers leave
		r._bottom:SetWidth(math.max(40, WIN.list - 12 - math.ceil(Kit.width(r._sum)) - 8))
		r._bottom:SetText(T(bottom))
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
	local s = shownSession()
	if not s then return end
	local seconds = Tracker.elapsed(s)
	local head, when = sessionNames(s, not win._chosen)
	d._head:SetText(T(head))
	d._when:SetText(T(when))
	-- the three numbers of the small window, each with its pace
	d._time._name:SetText(T(L("Süre", "Time")))
	d._time._value:SetText(Parser.duration(seconds))
	local from = s.startedAt and clock(s.startedAt) or ""
	d._time._pace:SetText(T(win._chosen and s.endedAt and from .. " - " .. clock(s.endedAt) or L("başladı ", "started ") .. from))
	local hour = L(" / saat", " / hour")
	d._xp._name:SetText(T("XP" .. (s.levels > 0 and "  (+" .. s.levels .. L(" seviye)", s.levels > 1 and " levels)" or " level)") or "")))
	d._xp._value:SetText(Parser.number(s.xp))
	d._xp._pace:SetText(T(Parser.number(Parser.perHour(s.xp, seconds)) .. hour))
	d._money._name:SetText(T(ns.db.withLoot and L("Para + ganimet", "Money + loot") or L("Para", "Money")))
	d._money._value:SetText(Parser.money(shownMoney(s), true))
	d._money._pace:SetText(T(Parser.money(Parser.perHour(shownMoney(s), seconds), true) .. hour))
	-- what the numbers above do not say
	local rows = {
		{ L("Biten görevler", "Quests finished"), s.quests .. (s.questXP > 0 and "  (" .. Parser.number(s.questXP) .. " XP)" or "") },
		{ L("Ganimetin satıcı değeri", "Vendor value of the loot"), Parser.money(s.vendor) },
		{ L("Harcanan (kazançtan düşülmez)", "Spent (not taken off)"), Parser.money(s.repairs + s.purchases + s.other) },
	}
	local y = 106
	for i, row in ipairs(rows) do
		local l = d._lines[i]
		if not l then
			l = { Kit.text(d, 11, MUTED), Kit.text(d, 11, WHITE, "RIGHT") }
			d._lines[i] = l
		end
		l[1]:ClearAllPoints()
		l[2]:ClearAllPoints()
		l[1]:SetPoint("TOPLEFT", 0, -y)
		l[2]:SetPoint("TOPRIGHT", 0, -y)
		l[1]:SetText(T(row[1]))
		l[2]:SetText(T(row[2]))
		l[1]:Show()
		l[2]:Show()
		y = y + 17
	end
	for i = #rows + 1, #d._lines do
		d._lines[i][1]:Hide()
		d._lines[i][2]:Hide()
	end
	y = y + 10
	local function part(head, grid, list, text)
		head:SetShown(#list > 0)
		if #list > 0 then
			head:ClearAllPoints()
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

local function attacks(e)
	if e.count == 0 then return L("elle eklendi", "added by hand") end
	return L(e.count .. " saldırı", e.count .. (e.count == 1 and " attack" or " attacks"))
end

local function wantedTip(tip, row)
	local e = row._entry
	title(tip, e.name .. (e.realm and "-" .. e.realm or ""))
	local who = whoIs(e)
	if who ~= "" then tip:AddLine(T(who), 0.55, 0.86, 1) end
	if e.note then tip:AddLine(T(e.note), 1, 1, 1, true) end
	if e.count > 0 then
		line(tip, "Saldırı", "Attacks", tostring(e.count))
		line(tip, "Son saldırı", "Last attack", day(e.last))
	end
	if e.zone then line(tip, "Yer", "Place", e.sub and (e.sub .. ", " .. e.zone) or e.zone) end
	if e.manual then line(tip, "Eklendi", "Added", day(e.first)) else line(tip, "İlk saldırı", "First attack", day(e.first)) end
	if not e.sure then
		tip:AddLine(" ")
		note(tip, L("Kesin değil: hasar alırken seni hedef almıştı ve savaştaydı, ama oyun kimin vurduğunu söylemedi.",
			"Not certain: this player was fighting and had you as the target while you were being hit, but the game did not say who hit you."))
	end
	tip:AddLine(" ")
	note(tip, L("Tıkla: not yaz (Enter kaydeder)", "Click: write a note (Enter keeps it)"))
end

local function buildWanted(page)
	local scroll, child = Kit.scroll(page)
	scroll:SetPoint("TOPLEFT", 14, -WIN.top)
	scroll:SetPoint("BOTTOMRIGHT", -32, 64)
	child:SetSize(WIN.w - 46, 1)
	page._scroll, page._child, page._rows = scroll, child, {}
	page._empty = Kit.text(page, 12, MUTED, "CENTER")
	page._empty:SetPoint("TOP", 0, -WIN.top - 60)
	page._note = Kit.text(page, 10.5, MUTED)
	page._note:SetPoint("BOTTOMLEFT", 18, 16)
	page._note:SetWidth(WIN.w - 36 - 124)
	page._note:SetSpacing(2)
	page._add = Kit.button(page, 108, 22, function() ns.Wanted.add("target") end)
	page._add:SetPoint("BOTTOMRIGHT", -18, 20)
	fixed(function() page._add.say(L("Hedefi ekle", "Add target")) end)
end

-- One box for the notes, laid over the row that was clicked
local function editNote(page, row)
	local box = page._box
	if not box then
		local ok, made = pcall(CreateFrame, "EditBox", nil, page._child, "InputBoxTemplate")
		if not ok or not made then return end
		box = made
		box:Hide()
		box:SetAutoFocus(false)
		box:SetSize(214, 18)
		box:SetMaxLetters(60)
		box:SetScript("OnEnterPressed", function(self)
			local e = self._entry
			self:Hide()
			if e then ns.Wanted.setNote(e, self:GetText()) end
		end)
		box:SetScript("OnEscapePressed", function(self) self:Hide() end)
		box:SetScript("OnEditFocusLost", function(self) self:Hide() end)
		box:SetScript("OnHide", function() UI.queue() end) -- the row's own words come back
		page._box = box
	end
	box._entry = row._entry
	box:SetFrameLevel((row:GetFrameLevel() or 0) + 3) -- above every row, the ones made later too
	box:SetText(row._entry.note or "")
	box:Show()
	box:SetFocus()
	UI.paintWanted() -- lays it over its row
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
	for k, at in pairs({ _name = { 40, -5, 190 }, _who = { 40, -21, 190 }, _count = { 238, -5, 210 }, _when = { 238, -21, 210 } }) do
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
	r:SetScript("OnClick", function(self) editNote(page, self) end)
	Kit.tipOn(r, wantedTip)
	page._rows[i] = r
	return r
end

function UI.paintWanted()
	local page, list = win._wanted, ns.Wanted.list()
	local box = page._box and page._box:IsShown() and page._box or nil
	local boxRow
	for i, e in ipairs(list) do
		local r = wantedRow(page, i)
		r._entry = e
		if box and box._entry == e then boxRow = r end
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
		Kit.say(r._name, e.name) -- a player's name as it is, in its own alphabet
		local who = whoIs(e)
		Kit.say(r._who, T(who .. (e.note and (who ~= "" and "  " or "") .. "|cffffd100" .. e.note .. "|r" or "")))
		r._count:SetText(T(attacks(e) .. (e.sure and "" or L("  (kesin değil)", "  (not certain)"))))
		r._when:SetText(T(shortDay(e.last > 0 and e.last or e.first) .. (e.zone and "  " .. e.zone or "")))
		r._remove.say(win._sure == e and L("Emin misin?", "Sure?") or L("Çıkar", "Remove"))
		r:Show()
	end
	for i = #list + 1, #page._rows do page._rows[i]:Hide() end
	if boxRow then -- the note being written stays with its player, wherever the row went
		box:ClearAllPoints()
		box:SetPoint("TOPLEFT", boxRow, "TOPLEFT", 46, -19)
		boxRow._who:SetText("")
	elseif box then
		box:Hide()
	end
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

-- What happened to us (Recap.lua): one fight at a time, each line drawn as the game's own Death Recap draws a blow

local BLOOD, BLOOD_BRIGHT, GREY = { 0.9, 0.12, 0.1 }, { 1, 0.1, 0.08 }, { 0.6, 0.6, 0.6 }
local RECAP = { pad = 22, col = 400, top = 68, row = 32, gap = 2, words = 156 }
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local CLASS_ART = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
local WORLD_ICON = { DROWNING = "Spell_Shadow_DemonBreath", FALLING = "Spell_Magic_FeatherFall", FIRE = "Spell_Fire_Fire", LAVA = "Spell_Fire_Fire",
	SLIME = "INV_Misc_Slime_01" }

-- Its name and colour: a player in the colour of the class
local function attacker(a)
	local c = a.kind == "player" and a.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[a.class]
	return a.name ~= "" and a.name or L("Bilinmeyen", "Unknown"), c and { c.r, c.g, c.b } or (a.kind == "player" and WHITE or PARCH)
end

-- What it is and its share of the damage: "Rogue, 61%"
local function attackerLine(a, total)
	local what = a.kind == "player" and (className(a.class) or L("Oyuncu", "Player")) or a.kind == "pet" and L("Hayvan", "Pet")
		or a.kind == "mob" and L("Yaratık", "Creature") or nil
	local share = total > 0 and math.floor(a.amount / total * 100 + 0.5) or nil
	local percent = share and L("%" .. share, share .. "%") or nil
	return what and percent and what .. ", " .. percent or what or percent or ""
end

-- Its picture: the class of a player, one picture each for pets, creatures and the world
local function attackerIcon(a)
	local at = a.kind == "player" and a.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[a.class]
	if at then return CLASS_ART, at end
	return "Interface\\Icons\\" .. (a.kind == "player" and "INV_Misc_QuestionMark" or a.kind == "pet" and "Ability_Hunter_BeastCall"
		or a.kind == "mob" and "INV_Misc_MonsterClaw_04" or "Ability_Creature_Cursed_05")
end

-- The picture of a blow: its spell's, and the game's own for a swing or for what the world did
local function blowIcon(b)
	if b.world then return "Interface\\Icons\\" .. (WORLD_ICON[b.world] or "Ability_Creature_Cursed_05") end
	local swing = b.swing or b.spell == (ACTION_SWING or "Melee") -- (a fight kept before blows said what they were)
	local consts = Constants and Constants.DeathRecapConsts
	-- by its number; a blow kept without one by its name, which the game knows only for our own spells
	local icon = ns.ask(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture, swing and (consts and consts.SWING_DAMAGE_SPELL_ID or 6603) or b.id or b.spell)
	return icon or "Interface\\Icons\\" .. (swing and "Ability_MeleeDamage" or "INV_Misc_QuestionMark")
end

-- A death the game told nothing of: no sum to show
local function unknown(f) return f.partial and #(f.last or {}) == 0 end

-- The game's own arrow, to the left or to the right
local function arrow(parent, back, onClick, tr, en)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(22, 22)
	b._art = b:CreateTexture(nil, "ARTWORK")
	b._art:SetAllPoints(b)
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	b:SetScript("OnClick", onClick)
	Kit.tipOn(b, function(tip) title(tip, L(tr, en)) end)
	function b.paint(on)
		local atlas, file = back and "common-icon-backarrow" or "common-icon-forwardarrow", back and "Prev" or "Next"
		Kit.art(b._art, atlas .. (on and "" or "-disable"), "Interface\\Buttons\\UI-SpellbookIcon-" .. file .. "Page-" .. (on and "Up" or "Disabled"))
		b:SetEnabled(on)
	end
	return b
end

local function buildRecap(page)
	local d = CreateFrame("Frame", nil, page)
	d:SetPoint("TOPLEFT", RECAP.pad, -WIN.top)
	d:SetPoint("BOTTOMRIGHT", -RECAP.pad, 14)
	d._width, d._height = WIN.w - 2 * RECAP.pad, WIN.h - WIN.top - 14
	local function step(by) -- to an older fight (1) or a newer one (-1)
		local list, at = ns.Recap.list(), 1
		for i, one in ipairs(list) do if one == win._fight then at = i end end
		local to = math.max(1, math.min(#list, at + by))
		win._fight = to > 1 and list[to] or nil -- nil: the latest, whichever it is by then
		UI.paintRecap()
	end
	d._older = arrow(d, true, function() step(1) end, "Daha eski savaş", "An older fight")
	d._newer = arrow(d, false, function() step(-1) end, "Daha yeni savaş", "A newer fight")
	d._older:SetPoint("TOPLEFT")
	d._newer:SetPoint("TOPRIGHT")
	d._title = Kit.text(d, 13, GOLD, "CENTER")
	d._title:SetPoint("TOP", 0, -4)
	d._title:SetWidth(d._width - 150)
	d._title:SetWordWrap(false)
	d._count = Kit.text(d, 10.5, MUTED, "RIGHT")
	d._count:SetPoint("RIGHT", d._newer, "LEFT", -6, 0)
	d._summary = Kit.text(d, 11.5, PARCH, "CENTER")
	d._summary:SetPoint("TOP", 0, -26)
	d._summary:SetWidth(d._width)
	d._summary:SetWordWrap(false)
	-- Which list is shown: what killed us, or who hit us
	local function tab(view)
		return Kit.link(d, 11.5, function()
			win._view = view
			UI.paintRecap()
		end)
	end
	d._tabBlows, d._tabBy = tab("blows"), tab("by")
	local scroll, child = Kit.scroll(d)
	scroll:SetPoint("TOPLEFT", (d._width - RECAP.col) / 2, -RECAP.top)
	scroll:SetSize(RECAP.col, d._height - RECAP.top)
	child:SetSize(RECAP.col, 1)
	d._scroll, d._child, d._rows = scroll, child, {}
	d._none = Kit.text(d, 11.5, MUTED, "CENTER")
	d._none:SetPoint("TOP", 0, -RECAP.top - 30)
	d._none:SetWidth(RECAP.col)
	page._detail = d
	page._empty = Kit.text(page, 12, MUTED, "CENTER")
	page._empty:SetPoint("TOP", 0, -WIN.top - 60)
	page._empty:SetWidth(WIN.w - 120)
	page._empty:SetSpacing(3)
	page._note = Kit.text(page, 10.5, MUTED) -- said when the game's damage meter is off
	page._note:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT")
	page._note:SetWidth(d._width)
	page._note:SetSpacing(2)
end

-- A line as the Death Recap draws one: the damage in red, a picture, a name, and a smaller line under the name
local function recapRow(d, i)
	local r = d._rows[i]
	if r then return r end
	r = CreateFrame("Button", nil, d._child)
	r:SetSize(RECAP.col, RECAP.row)
	r:SetPoint("TOPLEFT", 0, -(i - 1) * (RECAP.row + RECAP.gap))
	r:SetHighlightTexture(Kit.GLOW, "ADD")
	r._tomb = r:CreateTexture(nil, "ARTWORK") -- on the blow that killed
	r._tomb:SetPoint("LEFT", 6, 0)
	if Kit.art(r._tomb, "deathrecap-icon-tombstone", SKULL) then r._tomb:SetSize(15, 20) else r._tomb:SetSize(18, 18) end
	r._amount, r._large = Kit.text(r, 12.5, BLOOD, "RIGHT"), Kit.text(r, 16, BLOOD_BRIGHT, "RIGHT") -- the large one: the hardest
	for _, fs in ipairs({ r._amount, r._large }) do
		fs:SetPoint("RIGHT", r, "LEFT", 104, 0)
		fs:SetWidth(78)
		fs:SetWordWrap(false)
	end
	r._icon = r:CreateTexture(nil, "ARTWORK")
	r._icon:SetSize(28, 28)
	r._icon:SetPoint("LEFT", 118, 0)
	r._border = r:CreateTexture(nil, "OVERLAY")
	r._border:SetSize(32, 32)
	r._border:SetPoint("CENTER", r._icon)
	r._border:SetShown(Kit.hasAtlas("deathrecap-iconborder") and Kit.art(r._border, "deathrecap-iconborder"))
	r._name, r._sub = Kit.text(r, 12, GOLD), Kit.text(r, 10.5, GREY)
	r._sub:SetPoint("TOPLEFT", RECAP.words, -18)
	for _, fs in ipairs({ r._name, r._sub }) do
		fs:SetWidth(RECAP.col - RECAP.words - 4)
		fs:SetWordWrap(false)
	end
	r:SetScript("OnEnter", function(self)
		local b = self._blow -- an attacker's line says all it knows
		if not b then return end
		Kit.tip(self, function(tip)
			title(tip, b.spell or L("Bilinmeyen", "Unknown"))
			if b.name then line(tip, "Vuran", "By", b.name) end
			line(tip, "Hasar", "Damage", b.amount and Parser.number(b.amount) or "?")
			if b.over then line(tip, "Fazlası", "Overkill", Parser.number(b.over)) end
			note(tip, self._first and L("Seni öldüren vuruş.", "The blow that killed you.")
				or ("%.1f"):format(b.ago or 0) .. L(" sn sonra öldün.", " s before you died."))
		end)
	end)
	r:SetScript("OnLeave", function() GameTooltip:Hide() end)
	d._rows[i] = r
	return r
end

-- Fills a line. `most`: the hardest of its list, written larger. `at`: where the picture is cut from, for a class
local function fill(r, amount, most, icon, at, name, color, sub)
	local text = amount and "-" .. Parser.number(amount) or "?"
	r._amount:SetText(text)
	r._large:SetText(text)
	r._amount:SetShown(not most)
	r._large:SetShown(most)
	r._icon:SetTexture(icon)
	if at then r._icon:SetTexCoord(at[1], at[2], at[3], at[4]) else r._icon:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
	r._name:ClearAllPoints()
	if sub == "" then r._name:SetPoint("LEFT", RECAP.words, 0) else r._name:SetPoint("TOPLEFT", RECAP.words, -3) end
	Kit.say(r._name, T(name)) -- a player's name, or a spell's with its caster under it: in any alphabet
	r._name:SetTextColor(color[1], color[2], color[3])
	Kit.say(r._sub, T(sub))
	r:Show()
end

function UI.paintRecap()
	local page, list = win._recap, ns.Recap.list()
	local d, at = page._detail, 1
	for i, one in ipairs(list) do if one == win._fight then at = i end end
	local f = list[at] -- the latest, until another is picked
	local meter = ns.Recap.meterOn() -- nil: the combat log tells
	page._empty:SetShown(#list == 0)
	page._empty:SetText(T(L("Hasar aldığın savaşlar burada görünür: kim vurdu, ne kadar vurdu. Ölürsen ölmeden önceki son vuruşlar da yazılır.",
		"The fights that hurt you show here: who hit you, and for how much. If you die, the last blows before it are listed too.")))
	page._note:SetShown(meter == false)
	page._note:SetText(T(L("Oyunun hasar ölçeri kapalı: yalnızca ölümler yazılır. Savaşları da görmek için aç: Seçenekler > Advanced Options > Damage Meter.",
		"The game's damage meter is off: only deaths are listed. To see the fights too, turn it on: Options > Advanced Options > Damage Meter.")))
	d:SetShown(f ~= nil)
	if not f then return end

	-- Which fight, and what it came to
	d._older.paint(at < #list)
	d._newer.paint(at > 1)
	d._count:SetText((#list - at + 1) .. " / " .. #list)
	local today = date and date("%Y-%m-%d", f.at) == date("%Y-%m-%d")
	d._title:SetText(T((f.sub and f.sub .. ", " or "") .. (f.zone or L("Bilinmeyen yer", "Unknown place")) .. "  " .. (today and clock(f.at) or day(f.at))))
	local sum = {}
	if f.died then sum[#sum + 1] = "|T" .. SKULL .. ":14:14|t |cffff6152" .. L("Öldün", "You died") .. "|r" end
	if not unknown(f) then
		sum[#sum + 1] = Parser.number(f.total) .. L(" hasar", " damage") .. (f.partial and L(" (son vuruşlar)", " (the last blows)") or "")
	end
	if f.seconds and f.seconds > 0 then sum[#sum + 1] = Parser.duration(f.seconds) end
	d._summary:SetText(T(table.concat(sum, "   |   ")))

	-- One list at a time: after a death the last blows, and behind the other word who hit us
	local moved = d._showing ~= f
	if moved then d._showing, win._view = f, nil end
	local view = f.died and (win._view or "blows") or "by"
	if moved or d._view ~= view then d._scroll:SetVerticalScroll(0) end
	d._view = view
	d._tabBlows:SetShown(f.died == true)
	d._tabBlows:ClearAllPoints()
	d._tabBy:ClearAllPoints()
	if f.died then
		d._tabBlows:SetPoint("TOPRIGHT", d, "TOP", -14, -45)
		d._tabBy:SetPoint("TOPLEFT", d, "TOP", 14, -45)
	else
		d._tabBy:SetPoint("TOP", d, "TOP", 0, -45)
	end
	d._tabBlows.say(L("Son vuruşlar", "The last blows"), view == "blows" and GOLD or MUTED)
	d._tabBy.say(L("Saldıranlar", "Attackers") .. " (" .. #f.by .. ")", view == "by" and GOLD or MUTED)

	local n = 0
	if view == "blows" then -- the one that killed comes first, as in the game's own
		local blows, hardest = f.last or {}, 1
		for i, b in ipairs(blows) do
			if (b.amount or 0) > (blows[hardest].amount or 0) then hardest = i end
		end
		for i, b in ipairs(blows) do
			local r = recapRow(d, i)
			r._blow, r._first = b, i == 1
			r._tomb:SetShown(i == 1)
			fill(r, b.amount, i == hardest, blowIcon(b), nil, b.spell or L("Bilinmeyen", "Unknown"), GOLD, b.name or "")
		end
		n = #blows
	else
		for i, a in ipairs(f.by) do
			local r = recapRow(d, i)
			r._blow = nil
			r._tomb:Hide()
			local icon, cut = attackerIcon(a)
			local name, color = attacker(a)
			fill(r, a.amount, i == 1, icon, cut, name, color, attackerLine(a, f.total))
		end
		n = #f.by
	end
	for i = n + 1, #d._rows do d._rows[i]:Hide() end
	d._none:SetShown(n == 0)
	d._none:SetText(T(view == "blows" and L("Oyun son vuruşları vermedi.", "The game gave no last blows.")
		or L("Oyun kimin vurduğunu söylemedi.", "The game did not say who hit you.")))
	d._child:SetHeight(math.max(1, n * (RECAP.row + RECAP.gap)))
	d._scroll:SetHeight(d._height - RECAP.top - (meter == false and 36 or 0))
	d._scroll.sync()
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
		cb:SetPoint("TOPLEFT", 15, -y)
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
	check("warnCast", "Seni hedef alan düşman büyü yapmaya başlayınca uyar", "Warn when an enemy who targets you starts casting a spell")
	check("warnStealth", "Yakınında gizlenen düşmanı haber ver", "Warn about an enemy hiding near you")
	check("warnWanted", "Arananlar listesinden biri yakınında görününce uyar", "Warn when someone on the Wanted list is seen near you")
	check("warnRare", "Bir nadir görününce haber ver", "Tell me when a rare comes into view")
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

local PAGES = { { "sessions", "Oturumlar", "Sessions" }, { "wanted", "Arananlar", "Wanted" }, { "recap", "Bana ne oldu", "What happened" },
	{ "settings", "Ayarlar", "Settings" } }

-- A page came to the front
local function entered(name)
	win._page, win._sure, win._fight, win._view = name, nil, nil, nil -- the latest fight, until another is picked
	if name == "sessions" then UI.paintSessions() elseif name == "wanted" then UI.paintWanted()
	elseif name == "recap" then UI.paintRecap() else UI.refreshSettings() end
end

local function showPage(name) win._select(name) end

-- The game's own tabs above the inset, as in the family's other windows
local function gameTabs(inset)
	local tabs = CreateFrame("Frame", nil, inset, "TabSystemTemplate")
	tabs.tabTemplate = "TabSystemTopButtonTemplate"
	-- never wider than the window (the game reads this when a tab is added)
	tabs.maxTabWidth = math.floor((WIN.w - 18 - 8) / #PAGES) - (tabs.spacing or 1)
	-- the game leaves a long word 5 px at each side ("What happened" touched its tab's edges): all four a little wider
	tabs.minTabWidth = math.min(104, tabs.maxTabWidth)
	TabSystemMixin.OnLoad(tabs)
	tabs:SetPoint("BOTTOMLEFT", inset, "TOPLEFT", 18, 0)
	inset.TabSystem = tabs
	Mixin(inset, TabSystemOwnerMixin)
	TabSystemOwnerMixin.OnLoad(inset)
	inset:SetTabSystem(tabs)
	local ids = {}
	for _, p in ipairs(PAGES) do
		local name = p[1]
		ids[name] = inset:AddNamedTab(T(L(p[2], p[3])), win["_" .. name])
		inset:SetTabCallback(ids[name], function() entered(name) end)
	end
	win._select = function(name) inset:SetTab(ids[name]) end
	-- Another language: the same tabs with new words (not the tab's Init, which would also unselect it)
	win._retitle = function()
		for _, p in ipairs(PAGES) do
			local b, text = tabs:GetTabButton(ids[p[1]]), T(L(p[2], p[3]))
			b.tabText = text
			b.Text:SetWidth(0) -- its own width again, before the tab measures it
			b:SetText(text)
			b:UpdateTabWidth()
		end
		if tabs.MarkDirty then tabs:MarkDirty() end
	end
end

-- Words as tabs, where the game's tabs are missing
local function wordTabs(inset, top)
	local words, before = {}, nil
	for _, p in ipairs(PAGES) do
		local name = p[1]
		local b = Kit.link(top, 12, function() showPage(name) end)
		if before then b:SetPoint("LEFT", before, "RIGHT", 14, 0) else b:SetPoint("BOTTOMLEFT", inset, "TOPLEFT", 4, 12) end
		before, words[name] = b, b
	end
	win._tabs, win._retitle = words, nil
	win._select = function(name)
		for _, p in ipairs(PAGES) do
			win["_" .. p[1]]:SetShown(name == p[1])
			words[p[1]].say(L(p[2], p[3]), name == p[1] and GOLD or MUTED)
		end
		entered(name)
	end
end

local function buildWindow()
	win = Kit.frame("NowForeverFrame", UIParent)
	win:Hide()
	win:SetSize(WIN.frameW, WIN.frameH)
	win:SetPoint("CENTER", 0, 40)
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	win:SetMovable(true)
	win:EnableMouse(true)
	win:HookScript("OnHide", win.StopMovingOrSizing)
	table.insert(UISpecialFrames, "NowForeverFrame") -- Esc closes it

	local inset, top = Kit.chrome(win, ns.TITLE .. " v" .. ns.VERSION, ns.LOGO)
	win._inset = inset
	for _, p in ipairs(PAGES) do
		local page = CreateFrame("Frame", nil, inset)
		page:SetAllPoints(inset)
		page:Hide()
		win["_" .. p[1]] = page
	end
	buildSessions(win._sessions)
	buildWanted(win._wanted)
	buildRecap(win._recap)
	buildSettings(win._settings)
	if not (TabSystemMixin and TabSystemOwnerMixin and Mixin and pcall(gameTabs, inset)) then
		if inset.TabSystem then inset.TabSystem:Hide() end
		wordTabs(inset, top)
	end
	Kit.dress(win) -- after the tabs are made: they are dressed with the frame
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
	if not win then return end
	if win._retitle then pcall(win._retitle) end
	if win._page then showPage(win._page) end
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
