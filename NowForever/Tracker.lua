local ADDON, ns = ...
local Parser, ask = ns.Parser, ns.ask
local L, T = ns.L, ns.T

-- What the session earned. The combat log is never read: WoW Forever forbids it. A rare is known by what the game says of
-- a unit (UnitClassification) while it is the target, under the mouse or has a nameplate, and its kill by PARTY_KILL, by
-- its death while we fight it, or by its corpse being looted.
local Tracker = {}
ns.Tracker = Tracker

local P = {
	seen = {},        -- [guid] = what is known of a rare that was met
	seenCount = 0,
	window = {},      -- rares whose corpse is open in the loot window
}

local function now() return GetTime and GetTime() or 0 end
local function epoch() return time and time() or 0 end
local function number(v) return type(v) == "number" and v or nil end

local function session() return ns.charDb and ns.charDb.current end
Tracker.current = session

local function changed() ns.UI.queue() end

function Tracker.elapsed(s)
	s = s or session()
	if not s then return 0 end
	return (s.elapsed or 0) + (s == session() and P.anchor and now() - P.anchor or 0)
end

-- ---------------------------------------------------------------------------------------------
-- Sessions

local function newSession()
	ns.charDb.current = {
		startedAt = epoch(), elapsed = 0,
		xp = 0, levels = 0, quests = 0, questXP = 0,
		looted = 0, questMoney = 0, trade = 0, vendor = 0, -- earned, in copper
		repairs = 0, purchases = 0, other = 0,        -- spent
		rares = {}, gather = {}, zones = {},
		pending = {},                                 -- [itemID] = count: looted, its price is not loaded yet
	}
	P.anchor = now()
end

local function archive()
	local s = session()
	if not s then return end
	s.elapsed = Tracker.elapsed(s)
	s.endedAt = s.leftAt or epoch()
	s.leftAt, s.pending = nil, nil
	for _, r in ipairs(s.rares) do r.guid = nil end
	for _, g in ipairs(s.gather) do g.h = nil end
	ns.charDb.current = nil
	if Parser.isEmpty(s) then return end
	local list = ns.charDb.sessions
	table.insert(list, 1, s)
	while #list > ns.MAX_SESSIONS do table.remove(list) end
end

-- The player's own reset: the old session goes to the list
function Tracker.reset()
	archive()
	newSession()
	P.window = {}
	ns.UI.sessionChanged()
end

-- Empties the small window's list of materials only: the session goes on counting, and keeps what it gathered
function Tracker.resetItems()
	local s = session()
	if not s then return end
	for _, g in ipairs(s.gather) do g.h = g.n end
	ns.UI.update()
end

-- What the small window lists: gathered since that list was emptied
function Tracker.shownItems(s)
	return Parser.sortGathered(Parser.sinceReset(s.gather))
end

function Tracker.delete(s)
	for i, old in ipairs(ns.charDb.sessions) do
		if old == s then
			table.remove(ns.charDb.sessions, i)
			return
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Items

local function findItem(list, itemID)
	for _, item in ipairs(list) do
		if item.id == itemID then return item end
	end
end

-- What a vendor gives for it; nil while the game has not loaded the item (it is asked to)
local function price(itemID)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if type(fn) ~= "function" then return nil end
	local ok, name, _, _, _, _, _, _, _, _, _, sell = pcall(fn, itemID)
	if ok and name and not ns.isSecret(name) and not ns.isSecret(sell) then return tonumber(sell) or 0 end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
	return nil
end
Tracker.price = price

local function itemClass(itemID)
	local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
	if type(fn) ~= "function" then return nil end
	local ok, _, _, _, _, icon, classID, subID = pcall(fn, itemID)
	if ok then return classID, subID, icon end
end

function Tracker.itemIcon(itemID)
	local _, _, icon = itemClass(itemID)
	return icon or 134400 -- the game's question mark
end

-- Name and quality, or nil while they are not loaded
function Tracker.itemName(itemID)
	local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
	if type(fn) ~= "function" then return nil end
	local ok, name, _, quality = pcall(fn, itemID)
	if ok and name and not ns.isSecret(name) then return name, quality end
	if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
end

local function countPending(itemID)
	local s = session()
	local n = s and s.pending and s.pending[itemID]
	local each = n and price(itemID)
	if not each then return end
	s.pending[itemID] = nil
	s.vendor = s.vendor + each * n
	changed()
end

local function onLoot(msg)
	local s = session()
	local id, n = Parser.lootLine(msg)
	if not (s and id) then return end
	s.pending = s.pending or {}
	s.pending[id] = (s.pending[id] or 0) + n
	countPending(id)

	local classID, subID = itemClass(id)
	local fishing = P.fishing or (P.fishedAt and now() - P.fishedAt < 2)
	local kind = Parser.kindOf(id, classID, subID, fishing)
	if kind then
		local found = findItem(s.gather, id)
		if found then found.n = found.n + n else s.gather[#s.gather + 1] = { id = id, n = n, k = kind } end
	end
	changed()
end

-- ---------------------------------------------------------------------------------------------
-- Money: earned from the game's own lines, spent from what the purse lost

local function onMoneyLine(msg)
	local s, copper = session(), Parser.moneyLine(msg)
	if not (s and copper) then return end
	s.looted = s.looted + copper
	if P.trade then P.trade.counted = P.trade.counted + copper end
	changed()
end

-- Coin from a trade (a tip, a sale by hand): what the purse gained while the trade was on, once the game says "Trade
-- complete.". The purse may change before that line or after it. Coin that a loot line or a quest counted meanwhile is
-- left out. `offered`: the coin the other one put into the trade, when the game tells: with none, nothing is waited for.
local TRADE_WAIT = 2 -- seconds after its window closed in which a trade's line and its coin may still come

local function trading()
	local t = P.trade
	if t and t.ends and now() > t.ends then t, P.trade = nil, nil end
	return t
end

local function settleTrade(t)
	P.trade = nil
	local s, got = session(), t.gained - t.counted
	if not s or got <= 0 then return end
	s.trade = (s.trade or 0) + got
	changed()
end

local function onTradeLine(a, b)
	local msg = type(b) == "string" and b or a
	local t = trading()
	if not t or ns.isSecret(msg) or msg ~= (ERR_TRADE_COMPLETE or "Trade complete.") then return end
	t.done = true
	t.ends = t.ends or now() + TRADE_WAIT
	if t.gained > t.counted then settleTrade(t)
	elseif t.offered == 0 then P.trade = nil end -- things alone: what the purse gains next is not this trade's
end

local function onTradeOffer()
	if P.trade then P.trade.offered = number(ask(GetTargetTradeMoney)) end
end

local function onPurse()
	local cur = number(ask(GetMoney))
	if not cur then return end
	local lost = (P.purse or cur) - cur
	P.purse = cur
	local s = session()
	if not s or lost == 0 then return end
	if lost < 0 then -- it grew: loot and quests are counted from their own lines, only a trade's coin from the purse
		local trade = trading()
		if trade then
			trade.gained = trade.gained - lost
			if trade.done and trade.gained > trade.counted then settleTrade(trade) end
		end
		return
	end
	local t = now()
	if P.merchant or (P.merchantLeft and t - P.merchantLeft < 1.5) then
		if (P.repairAt and t - P.repairAt < 3) or ask(InRepairMode) then
			s.repairs = s.repairs + lost
			P.repairAt = nil
		else
			s.purchases = s.purchases + lost
		end
	else
		s.other = s.other + lost
	end
	changed()
end

-- ---------------------------------------------------------------------------------------------
-- XP and quests

local function readXP()
	local xp, most, level = number(ask(UnitXP, "player")), number(ask(UnitXPMax, "player")), number(ask(UnitLevel, "player"))
	if xp and most and most > 0 and level then return { xp = xp, max = most, level = level } end
end

function Tracker.atMaxLevel()
	local level, most = number(ask(UnitLevel, "player")), number(ask(GetMaxPlayerLevel)) or 60
	return level ~= nil and level >= most
end

function Tracker.missingXP()
	local x = not Tracker.atMaxLevel() and readXP()
	return x and x.max - x.xp or nil
end

local function onXP()
	local new, old = readXP(), P.bar
	if not new then
		if old and Tracker.atMaxLevel() then -- the last level: its bar is gone
			local s = session()
			if s then s.xp, s.levels = s.xp + old.max - old.xp, s.levels + 1 end
			P.bar = nil
			changed()
		end
		return
	end
	if not old then
		P.bar = new
		return
	end
	local gained, levels = Parser.xpGain(old, new)
	if not gained then return end
	if levels > 0 then new.level = math.max(new.level, old.level + 1) end
	P.bar = new
	local s = session()
	if s and gained > 0 then
		s.xp, s.levels = s.xp + gained, s.levels + levels
		changed()
	end
end

local function onQuest(_, xp, money)
	local s = session()
	if not s then return end
	s.quests = s.quests + 1
	if not Tracker.atMaxLevel() then s.questXP = s.questXP + (tonumber(xp) or 0) end
	s.questMoney = s.questMoney + (tonumber(money) or 0)
	if P.trade then P.trade.counted = P.trade.counted + (tonumber(money) or 0) end
	changed()
end

-- ---------------------------------------------------------------------------------------------
-- Rares

local model, modelGUID

-- The number of the creature's look, for its round portrait: only a model knows it. One tiny frame for all of them.
local function readDisplay(unit, info)
	local t = now()
	if info.display or info.displayTries >= 4 or (info.displayAsked and t - info.displayAsked < 1) then return end
	info.displayTries, info.displayAsked = info.displayTries + 1, t
	if not model then
		local ok, m = pcall(CreateFrame, "PlayerModel", nil, UIParent)
		if not ok or not m then return end
		model = m
		model:SetSize(2, 2)
		model:SetPoint("BOTTOMLEFT")
		model:SetAlpha(0)
	end
	model:Show()
	modelGUID = info.guid
	if not pcall(model.SetUnit, model, unit) then return end
	C_Timer.After(0.2, function()
		if modelGUID ~= info.guid then return end -- another one is in it by now
		local id = number(ask(model.GetDisplayInfo, model))
		model:Hide()
		if id and id > 0 then
			info.display = id
			if ns.db.rares[info.npc] then ns.db.rares[info.npc].display = id end
			if info.kill then
				info.kill.display = id
				changed()
			end
		end
	end)
end

local function place()
	local zone, sub = ask(GetRealZoneText) or ask(GetZoneText), ask(GetSubZoneText)
	if zone == "" then zone = nil end
	if sub == "" or sub == zone then sub = nil end
	return zone, sub
end
Tracker.place = place

local function markKilled(info)
	local s = session()
	if not s then return end
	if info.kill then return info.kill end
	for _, r in ipairs(s.rares) do -- the same corpse, after a /reload
		if r.guid == info.guid then
			info.kill = r
			return r
		end
	end
	local zone, sub = place()
	local r = {
		guid = info.guid, npc = info.npc, name = info.name, level = info.level, elite = info.elite, display = info.display,
		zone = zone, sub = sub, at = epoch(), into = math.floor(Tracker.elapsed(s)), items = {},
	}
	s.rares[#s.rares + 1] = r
	info.kill = r
	changed()
	return r
end

local function remember(guid, info)
	if P.seenCount >= 300 then P.seen, P.seenCount = {}, 0 end
	info.guid, info.npc, info.displayTries = guid, Parser.npcID(guid), 0
	P.seen[guid] = info
	P.seenCount = P.seenCount + 1
	return info
end

-- Looks at a unit; answers what is known of it when it is a rare
local function look(unit)
	if not ask(UnitExists, unit) then return nil end
	local guid = ask(UnitGUID, unit)
	if type(guid) ~= "string" then return nil end
	local info = P.seen[guid]
	if not info then
		local class = ask(UnitClassification, unit)
		if (class ~= "rare" and class ~= "rareelite") or not Parser.npcID(guid) then return nil end
		info = remember(guid, { elite = class == "rareelite" or nil })
	end
	info.name = info.name or ask(UnitName, unit)
	local level = number(ask(UnitLevel, unit))
	if level and level > 0 then info.level = level end
	local known = ns.db.rares[info.npc] or {}
	ns.db.rares[info.npc] = known
	known.name, known.level, known.elite = info.name or known.name, info.level or known.level, info.elite
	info.display = info.display or known.display
	readDisplay(unit, info)
	-- Somebody else's
	info.denied = ask(UnitIsTapDenied, unit) or nil
	if info.denied then
		info.fought = nil
		return info
	end
	if ask(UnitIsDead, unit) then
		if info.fought then markKilled(info) end
	else
		if not info.told and info.name then -- once for each one met
			info.told = true
			ns.Alert.rare(info)
		end
		local fighting = ask(UnitAffectingCombat, unit)
		if fighting and ask(UnitAffectingCombat, "player") then info.fought = now()
		elseif fighting == false then info.fought = nil end -- it went home
	end
	return info
end

-- A corpse whose unit was never looked at: by its number, if this rare was met before
local function lookByGUID(guid)
	if P.seen[guid] then return P.seen[guid] end
	local npc = Parser.npcID(guid)
	local known = npc and ns.db.rares[npc]
	if known then
		return remember(guid, { name = known.name, level = known.level, elite = known.elite, display = known.display })
	end
end

local function onPartyKill(_, guid)
	local info = type(guid) == "string" and lookByGUID(guid)
	if info then markKilled(info) end
end

local function onDied(guid)
	local info = P.seen[guid]
	if not (info and info.fought) or now() - info.fought > 60 then return end
	local unit = ask(UnitTokenFromGUID, guid)
	if unit and ask(UnitIsTapDenied, unit) then return end
	markKilled(info)
end

local function rareOfCorpse(guid)
	local info = P.seen[guid]
	if info then return info end
	local units = { "target", "mouseover", "softinteract", "npc" }
	units[#units + 1] = ask(UnitTokenFromGUID, guid)
	for _, unit in ipairs(units) do
		if ask(UnitGUID, unit) == guid then return look(unit) end
	end
	return lookByGUID(guid)
end

-- What dropped is read from the loot window, which says which corpse each item is from. LOOT_READY and LOOT_OPENED show the
-- same window, and a full bag opens it again: the larger count of the two is the right one. A corpse whose window was closed
-- is done, and what comes after our Skinning is a skin, maybe from another player's kill.
local function readLootWindow()
	P.fishing = ask(IsFishingLoot) and true or false
	if P.skinnedAt and now() - P.skinnedAt < 3 then return end
	local slots = number(ask(GetNumLootItems)) or 0
	if type(GetLootSourceInfo) ~= "function" then return end
	local drops, corpses = {}, {}
	for slot = 1, slots do
		local from = { pcall(GetLootSourceInfo, slot) }
		if from[1] then
			local link = ask(GetLootSlotLink, slot)
			local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
			local name, count, quality
			if id then
				local ok, _, slotName, slotCount, _, q = pcall(GetLootSlotInfo, slot)
				if ok then
					name = not ns.isSecret(slotName) and slotName or nil
					count = not ns.isSecret(slotCount) and number(slotCount) or nil
					quality = not ns.isSecret(q) and number(q) or nil
				end
			end
			for i = 2, #from, 2 do -- guid, count, guid, count
				local guid, n = from[i], from[i + 1]
				if type(guid) == "string" and not ns.isSecret(guid) and Parser.npcID(guid) then
					corpses[guid] = true
					if id then
						if ns.isSecret(n) or type(n) ~= "number" or n < 1 then n = #from <= 3 and count or 1 end
						local list = drops[guid] or {}
						drops[guid] = list
						local d = findItem(list, id)
						if d then d.n = d.n + n else list[#list + 1] = { id = id, name = name, q = quality, n = n } end
					end
				end
			end
		end
	end
	for guid in pairs(corpses) do
		local info = rareOfCorpse(guid)
		local r = info and not info.denied and markKilled(info)
		if r and not r.sealed then
			r.looted = true
			P.window[r] = true
			for _, d in ipairs(drops[guid] or {}) do
				local old = findItem(r.items, d.id)
				if old then old.n = math.max(old.n, d.n) else r.items[#r.items + 1] = d end
			end
			changed()
		end
	end
end

local SKINNING = 8613 -- its ranks share the name
local function spellName(id) return ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, id) end

local function onLootClosed()
	if P.fishing then P.fishedAt = now() end
	P.fishing, P.skinnedAt = false, nil
	for r in pairs(P.window) do r.sealed = true end
	P.window = {}
end

-- /now rare: what the game says of the target, for a screenshot when a rare was missed
function Tracker.report()
	local function say(name, fn, ...)
		local ok, v = pcall(fn, ...)
		if not ok then v = "error" elseif ns.isSecret(v) then v = "hidden" end
		ns.Print(name .. " = |cffffffff" .. tostring(v) .. "|r")
	end
	if not ask(UnitExists, "target") then
		return ns.Print(L("Önce bir yaratığı hedef al.", "Target a creature first."))
	end
	say("name", UnitName, "target")
	say("classification", UnitClassification, "target")
	say("GUID", UnitGUID, "target")
	say("dead", UnitIsDead, "target")
	say("tapped by others", UnitIsTapDenied, "target")
	local info = look("target")
	ns.Print("rare = |cffffffff" .. tostring(info ~= nil) .. "|r, fought = |cffffffff" .. tostring(info and info.fought or false)
		.. "|r, counted = |cffffffff" .. tostring(info and info.kill ~= nil or false) .. "|r, look = |cffffffff"
		.. tostring(info and info.display) .. "|r")
end

-- ---------------------------------------------------------------------------------------------
-- Start

local function tick()
	local s = session()
	if not s then return end
	local zone = place()
	if zone then s.zones[zone] = (s.zones[zone] or 0) + 1 end
	ns.UI.updateTime()
end

local function onEnteringWorld(isLogin, isReload)
	P.purse = P.purse or number(ask(GetMoney))
	P.bar = P.bar or readXP()
	if P.started then return end
	P.started = true
	local s = session()
	if s then
		local away = s.leftAt and epoch() - s.leftAt or 0
		if ns.db.newAfterBreak and not isReload and away > ns.BREAK_SECONDS then
			archive()
			s = nil
		else
			s.leftAt = nil
			P.anchor = now()
			for id in pairs(s.pending or {}) do countPending(id) end
		end
	end
	if not s then newSession() end
	if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(1, tick) end
	ns.UI.sessionChanged()
end

function Tracker.init()
	local on = ns.on
	on("PLAYER_ENTERING_WORLD", onEnteringWorld)
	on("PLAYER_LOGOUT", function()
		local s = session()
		if not s then return end
		s.elapsed = Tracker.elapsed(s)
		s.leftAt = epoch()
		P.anchor = nil
	end)

	on("PLAYER_XP_UPDATE", onXP)
	on("PLAYER_LEVEL_UP", onXP)
	on("QUEST_TURNED_IN", onQuest)

	on("CHAT_MSG_MONEY", onMoneyLine)
	on("PLAYER_MONEY", onPurse)
	on("MERCHANT_SHOW", function()
		P.merchant = true
		if P.trade and P.trade.done then P.trade = nil end -- what the purse gains now is a sale
	end)
	on("MERCHANT_CLOSED", function()
		P.merchant = nil
		P.merchantLeft = now()
	end)
	on("TRADE_SHOW", function() P.trade = { gained = 0, counted = 0 } end)
	on("TRADE_CLOSED", function() -- said at a finished trade and at a cancelled one, sometimes twice
		if P.trade then P.trade.ends = P.trade.ends or now() + TRADE_WAIT end
	end)
	on("TRADE_MONEY_CHANGED", onTradeOffer)
	on("TRADE_ACCEPT_UPDATE", onTradeOffer)
	on("UI_INFO_MESSAGE", onTradeLine)
	if type(hooksecurefunc) == "function" and type(RepairAllItems) == "function" then
		hooksecurefunc("RepairAllItems", function(fromGuild)
			if not fromGuild then P.repairAt = now() end
		end)
	end

	on("CHAT_MSG_LOOT", onLoot)
	on("GET_ITEM_INFO_RECEIVED", function(itemID)
		if itemID then countPending(itemID) end
	end)
	on("UNIT_SPELLCAST_SUCCEEDED", function(_, _, spellID)
		local name = spellName(spellID)
		if name and name == spellName(SKINNING) then P.skinnedAt = now() end
	end, "player")
	on("LOOT_READY", readLootWindow)
	on("LOOT_OPENED", readLootWindow)
	on("LOOT_CLOSED", onLootClosed)

	on("PLAYER_TARGET_CHANGED", function()
		P.targetIsRare = look("target") ~= nil
	end)
	on("UNIT_HEALTH", function() -- of the target only: it dies, or our first blow lands
		if P.targetIsRare then look("target") end
	end, "target")
	on("UPDATE_MOUSEOVER_UNIT", function() look("mouseover") end)
	on("NAME_PLATE_UNIT_ADDED", function(unit) look(unit) end)
	for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
		on(event, function() P.targetIsRare = look("target") ~= nil end)
	end
	on("PARTY_KILL", onPartyKill)
	on("UNIT_DIED", onDied)
end
