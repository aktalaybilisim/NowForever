local ADDON, ns = ...
local ask, L = ns.ask, ns.L

-- The Wanted list: players of the other faction who attacked us. It is kept for the character, apart from the sessions.
-- Being near us, or having us as a target, is no attack. What counts as one:
--   Classic Era   the combat log: their blow, spell or curse on us or our pet
--   WoW Forever   addons may not read the combat log there. After the fight the game's own damage meter says whose damage we
--                 took, and after a death the death recap does. If the meter gave nothing, an enemy who was in a fight and had
--                 us as the target while we were being hit is listed as "likely" (sure = false).
local Wanted = {}
ns.Wanted = Wanted

local MOST = 200       -- entries kept
local SAME = 60        -- seconds: another blow of the same attack
local PLAYER_FLAG, HOSTILE_FLAG = 0x400, 0x40 -- COMBATLOG_OBJECT_TYPE_PLAYER, COMBATLOG_OBJECT_REACTION_HOSTILE
local SIDE = { Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance",
	Orc = "Horde", Scourge = "Horde", Tauren = "Horde", Troll = "Horde" }

local P = {
	people = {}, peopleCount = 0,  -- [name] = what was seen of a player, listed or not
	fight = 0,                     -- the number of the fight we are in, or the last one
	counted = {},                  -- [name] = the fight they were counted in
	plates = {},                   -- [unit] = true: the players' nameplates on the screen
	suspects = {},                 -- [name] = the fight they had us as a target in
	meter = {}, meterLast = 0,     -- [sessionID] = { [name] = damage already read }
}

local function now() return GetTime and GetTime() or 0 end
local function epoch() return time and time() or 0 end
local function clean(v) if not ns.isSecret(v) and v ~= nil then return v end end -- hidden: not even compared with nil
local function text(v) v = clean(v) if type(v) == "string" and v ~= "" then return v end end
local function number(v) v = clean(v) if type(v) == "number" then return v end end
local function second(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, _, v = pcall(fn, ...)
	if ok then return clean(v) end
end
local function has(flags, flag) return type(flags) == "number" and flags % (2 * flag) >= flag end

function Wanted.list() return ns.charDb.wanted end
function Wanted.isHostilePlayer(flags) return has(flags, PLAYER_FLAG) and has(flags, HOSTILE_FLAG) end

local function find(name)
	for i, e in ipairs(ns.charDb.wanted) do
		if e.name == name then return e, i end
	end
end

Wanted.find = find

function Wanted.remove(entry)
	for i, e in ipairs(ns.charDb.wanted) do
		if e == entry then
			table.remove(ns.charDb.wanted, i)
			P.counted[e.name] = nil
			return ns.UI.queue()
		end
	end
end

-- ---------------------------------------------------------------------------------------------
-- Who is who

-- "Name" and "Realm" of "Name-Realm"
local function split(full)
	local name, realm = full:match("^([^%-]+)%-(.+)$")
	return name or full, realm
end

local function person(name, realm)
	local p = P.people[name]
	if not p then
		if P.peopleCount >= 400 then P.people, P.peopleCount = {}, 0 end
		p = { name = name }
		P.people[name] = p
		P.peopleCount = P.peopleCount + 1
	end
	p.realm = realm or p.realm
	return p
end

local function fill(e, p)
	for _, k in ipairs({ "realm", "class", "race", "level" }) do e[k] = p[k] or e[k] end
end

-- Remembers what the game says of a player; listing is another matter
local function learn(unit)
	if not ask(UnitIsPlayer, unit) or ask(UnitIsUnit, unit, "player") then return nil end
	local name = text(ask(UnitName, unit))
	if not name or name == UNKNOWNOBJECT then return nil end
	local p = person(name, text(second(UnitName, unit)))
	p.side = text(ask(UnitFactionGroup, unit)) or p.side
	p.class = text(second(UnitClass, unit)) or p.class
	p.race = text(ask(UnitRace, unit)) or p.race
	p.level = number(ask(UnitLevel, unit)) or p.level -- -1: far above us
	local e = find(name)
	if e and epoch() - e.last < 300 then fill(e, p) end -- seen only after the first blow
	return p
end

local function learnGUID(guid, full)
	local unit = ask(UnitTokenFromGUID, guid)
	local p = unit and learn(unit)
	if p then return p end
	p = person(split(full))
	if type(GetPlayerInfoByGUID) == "function" then
		local ok, _, class, race, raceFile = pcall(GetPlayerInfoByGUID, guid)
		if ok then
			p.class, p.race = text(class) or p.class, text(race) or p.race
			p.side = p.side or SIDE[text(raceFile) or ""]
		end
	end
	return p
end

Wanted.learn, Wanted.learnGUID, Wanted.plates = learn, learnGUID, P.plates

-- true, false, or nil when it cannot be told
local function isEnemy(p)
	local mine = ask(UnitFactionGroup, "player")
	local side = p.side or text(ask(UnitFactionGroup, p.name)) -- a name answers for our own group
	if not mine or not side or side == "Neutral" then return nil end
	return side ~= mine
end

Wanted.isEnemy = isEnemy

-- A player who hurt us and whose faction is not known is an enemy, unless it was a duel
local function mayList(p)
	local enemy = isEnemy(p)
	if enemy ~= nil then return enemy end
	return not (P.duelAt and now() - P.duelAt < 30)
end

-- ---------------------------------------------------------------------------------------------
-- Listing

local function inBattleground()
	if type(IsInInstance) ~= "function" then return false end
	local ok, _, kind = pcall(IsInInstance)
	return ok and (kind == "pvp" or kind == "arena")
end

Wanted.inBattleground = inBattleground

local function attacked(p, sure, fight)
	if inBattleground() then return end -- everybody attacks everybody there
	local list, at = ns.charDb.wanted, epoch()
	local e, i = find(p.name)
	if e then
		if i > 1 then table.insert(list, 1, table.remove(list, i)) end -- the latest attack comes first
	else
		e = { name = p.name, first = at, last = 0, count = 0 }
		table.insert(list, 1, e)
		while #list > MOST do table.remove(list) end
	end
	if P.counted[p.name] ~= fight and at - e.last >= SAME then e.count = e.count + 1 end
	P.counted[p.name] = fight
	e.last, e.sure = at, sure or e.sure or false
	e.zone, e.sub = ns.Tracker.place()
	fill(e, p)
	ns.Alert.seen(p.name) -- no news to the "Wanted nearby" warning
	ns.UI.queue()
end

-- Lists the player of the other faction that `unit` is, with no attack. Says in the chat what came of it.
function Wanted.add(unit)
	local p = learn(unit)
	if not p then
		return ns.Print(L("Önce karşı taraftan bir oyuncuyu hedef al.", "Target a player of the other faction first."))
	end
	if isEnemy(p) ~= true then
		return ns.Print(L(p.name .. " karşı taraftan değil.", p.name .. " is not of the other faction."))
	end
	if find(p.name) then
		return ns.Print(L(p.name .. " zaten listede.", p.name .. " is on the list already."))
	end
	local list = ns.charDb.wanted
	local e = { name = p.name, first = epoch(), last = 0, count = 0, sure = true, manual = true }
	e.zone, e.sub = ns.Tracker.place()
	fill(e, p)
	table.insert(list, 1, e)
	while #list > MOST do table.remove(list) end
	ns.Alert.seen(p.name)
	ns.Print(L(p.name .. " Arananlar listesine eklendi.", p.name .. " was added to the Wanted list."))
	ns.UI.queue()
	return e
end

-- A few words of the player's own about one of them; an empty one takes it away
function Wanted.setNote(entry, note)
	note = type(note) == "string" and note:gsub("|", ""):match("^%s*(.-)%s*$") or ""
	entry.note = note ~= "" and note or nil
	ns.UI.queue()
end

-- ---------------------------------------------------------------------------------------------
-- Classic Era: the combat log

local combatInfo

local function onCombatLog()
	local ok, _, what, _, guid, name, flags, _, to, _, _, _, _, _, _, aura = pcall(combatInfo)
	if not ok or not Wanted.isHostilePlayer(flags) or type(name) ~= "string" then return end
	if to == nil or guid == to or (to ~= P.me and to ~= ask(UnitGUID, "pet")) then return end
	if what:find("^DAMAGE_SHIELD") then return end -- we hit their thorns
	if what:find("_DAMAGE$") or what:find("_MISSED$") or what:find("_DRAIN$") or what:find("_LEECH$")
		or (what == "SPELL_AURA_APPLIED" and aura == "DEBUFF") then
		local p = learnGUID(guid, name)
		if mayList(p) then attacked(p, true, P.fight) end
	end
end

-- ---------------------------------------------------------------------------------------------
-- WoW Forever: the damage meter after a fight, the death recap, and who had us as the target

-- Reads the damage we took from each player. Answers true when the meter knew of the fight, false when it has nothing, nil
-- when it is still closed (it is, in a fight). `silent`: only remembers what is there already.
local function readMeter(silent)
	local m, kind = C_DamageMeter, Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageTaken
	local fights = m and kind and ask(m.GetAvailableCombatSessions)
	if type(fights) ~= "table" then return false end
	local me, myName = ask(UnitGUID, "player"), ask(UnitName, "player")
	local newest = 0
	for _, f in ipairs(fights) do newest = math.max(newest, number(f.sessionID) or 0) end
	local answered, last = false, P.meterLast
	for _, f in ipairs(fights) do
		local id = number(f.sessionID)
		if id and id >= P.meterLast then
			-- Until the meter was read once in full (a /reload in a fight), only the fight that has just ended is news
			local quiet = silent or (not P.primed and id ~= newest)
			local ok, source = pcall(m.GetCombatSessionSourceFromID, id, kind, me)
			if not ok then return false end
			if ns.isSecret(source) or (source and ns.isSecret(source.totalAmount)) then return nil end
			local seen = P.meter[id]
			seen = seen or { [0] = 0 }
			P.meter[id] = seen
			local total = source and number(source.totalAmount) or 0
			if total > seen[0] then answered, seen[0] = answered or not quiet, total end
			local took = {}
			for _, spell in ipairs(source and clean(source.combatSpells) or {}) do
				local d = clean(spell.combatSpellDetails)
				local full, amount = d and text(d.unitName), d and (number(d.amount) or number(spell.totalAmount))
				if full and amount and clean(d.isMob) == false then
					local name, realm = split(full)
					local class = text(d.unitClassFilename)
					local known = P.people[name]
					-- A pet goes by its owner's name, or it is nobody's we know
					if name ~= myName and (known or (class and clean(d.isPet) ~= true)) then
						local t = took[name] or { amount = 0, realm = realm, class = class }
						took[name] = t
						t.amount = t.amount + amount
					end
				end
			end
			for name, t in pairs(took) do
				if t.amount > (seen[name] or 0) then
					seen[name] = t.amount
					if not quiet then
						local p = person(name, t.realm)
						p.class = p.class or t.class
						if mayList(p) then attacked(p, true, P.fight) end
					end
				end
			end
			last = math.max(last, id)
		end
	end
	for id in pairs(P.meter) do if id < last then P.meter[id] = nil end end
	P.meterLast, P.primed = last, true
	return answered
end

-- Looks who has us as the target while we are being hit
local function watch()
	if not P.fighting or not P.hitAt or now() - P.hitAt > 2 then return end
	local function look(unit)
		if not ask(UnitIsPlayer, unit) then return end
		local p = learn(unit)
		if p and isEnemy(p) and ask(UnitAffectingCombat, unit) and ask(UnitIsUnit, unit .. "target", "player") then
			P.suspects[p.name] = P.fight
		end
	end
	look("target")
	look("focus")
	for unit in pairs(P.plates) do look(unit) end
end

-- A little after the fight, when the game shows its numbers again
local function settle()
	if P.fighting then return end -- the next one ends too
	local answered = readMeter()
	if answered == nil then return end
	if not answered then
		for name, fight in pairs(P.suspects) do attacked(person(name), false, fight) end
	end
	P.suspects = {}
end

local function readRecap(silent)
	local events = C_DeathRecap and ask(C_DeathRecap.GetRecapEvents)
	local first = type(events) == "table" and events[1]
	local stamp = first and number(first.timestamp)
	if not stamp or stamp == P.recapStamp then return false end -- none, or the last death's
	P.recapStamp = stamp
	if silent then return true end
	for _, e in ipairs(events) do
		local full, guid = text(e.sourceName), text(e.sourceGUID)
		if full and full ~= ask(UnitName, "player") then
			local isPlayer = guid and guid:find("^Player%-") or has(number(e.sourceFlags), PLAYER_FLAG)
			local p = isPlayer and (guid and learnGUID(guid, full) or person(split(full))) or P.people[(split(full))]
			if p and mayList(p) then attacked(p, true, P.fight) end
		end
	end
	return true
end

-- Classic Era's combat log reader, or nil
function Wanted.combatLog() return combatInfo end

-- Is the game's own damage meter there to say who hit us? nil where the combat log does
function Wanted.meterOn()
	if combatInfo then return nil end
	return ask(C_CVar and C_CVar.GetCVarBool, "damageMeterEnabled") == true
end

-- ---------------------------------------------------------------------------------------------

function Wanted.init()
	local on = ns.on
	P.me = ask(UnitGUID, "player")
	P.fighting = ask(UnitAffectingCombat, "player") == true
	for _, unit in ipairs({ "target", "mouseover" }) do
		on(unit == "target" and "PLAYER_TARGET_CHANGED" or "UPDATE_MOUSEOVER_UNIT", function() learn(unit) end)
	end
	on("NAME_PLATE_UNIT_ADDED", function(unit) P.plates[unit] = learn(unit) and true or nil end)
	on("NAME_PLATE_UNIT_REMOVED", function(unit) P.plates[unit] = nil end)
	for _, event in ipairs({ "DUEL_REQUESTED", "DUEL_INBOUNDS", "DUEL_FINISHED" }) do
		on(event, function() P.duelAt = now() end)
	end
	on("PLAYER_ENTERING_WORLD", function()
		P.me = ask(UnitGUID, "player") or P.me
		if P.battleground and not combatInfo then -- what happened there stays there
			readMeter(true)
			readRecap(true)
			P.suspects = {}
		end
		P.battleground = inBattleground()
	end)
	on("PLAYER_REGEN_DISABLED", function() P.fighting, P.fight = true, P.fight + 1 end)

	-- Never on WoW Forever, not even in a pcall: the game tells the player that the addon was blocked
	local build = select(4, GetBuildInfo())
	if type(build) == "number" and build < 16000 then
		combatInfo = C_CombatLog and C_CombatLog.GetCurrentEventInfo or CombatLogGetCurrentEventInfo
		on("PLAYER_REGEN_ENABLED", function() P.fighting = false end)
		if combatInfo then on("COMBAT_LOG_EVENT_UNFILTERED", onCombatLog) end
		return
	end

	on("PLAYER_REGEN_ENABLED", function()
		P.fighting = false
		C_Timer.After(1, settle)
	end)
	on("UNIT_COMBAT", function(_, what) -- (the amount is always hidden)
		if not ns.isSecret(what) and what == "WOUND" then P.hitAt = now() end
	end, "player", true)
	on("PLAYER_DEAD", function()
		C_Timer.After(0.5, function()
			if not readRecap() then C_Timer.After(2, function() readRecap() end) end
		end)
	end)
	on("DAMAGE_METER_RESET", function() P.meter, P.meterLast = {}, 0 end)
	C_Timer.NewTicker(0.5, watch)
	-- What is there from before a /reload was dealt with then
	readMeter(true)
	readRecap(true)
end
