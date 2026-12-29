local ADDON, ns = ...
local ask, L = ns.ask, ns.L

-- "What happened": the fights that hurt us. Who hit us and for how much, and after a death the last blows before it.
-- Kept for the character, the latest first.
--   Classic Era   the combat log, blow by blow
--   WoW Forever   addons may not read the combat log there. After the fight the game's own damage meter says whose damage we
--                 took, and after a death the game's death recap gives the last blows. With the meter off only deaths are seen.
local Recap = {}
ns.Recap = Recap

local MOST = 30          -- fights kept
local BLOWS = 10         -- last blows kept of a death
local NEAR = 60          -- seconds before a death that still belong to it
local IDLE = 6           -- seconds without a blow, out of combat, that end what was not a fight (a fall, a poison that goes on)
local AFTER = 15         -- seconds after that in which a blow by the same attacker still belongs to it
local PLAYER_FLAG, PET_FLAG, GUARDIAN_FLAG = 0x400, 0x1000, 0x2000

local P = {
	blows = {},              -- Classic Era: the last blows, the newest first
	fight = 0,               -- the number of the fight we are in, or the last one
	read = {}, readLast = 0, -- WoW Forever: [sessionID] = { total, record }
}

local function now() return GetTime and GetTime() or 0 end
local function epoch() return time and time() or 0 end
local function clean(v) if not ns.isSecret(v) and v ~= nil then return v end end -- hidden: not even compared with nil
local function text(v) v = clean(v) if type(v) == "string" and v ~= "" then return v end end
local function number(v) v = clean(v) if type(v) == "number" then return v end end
local function has(flags, flag) return type(flags) == "number" and flags % (2 * flag) >= flag end
local function short(full) return full:match("^([^%-]+)%-.+$") or full end -- "Name" of "Name-Realm"

function Recap.list() return ns.charDb.fights end

local function byAmount(a, b)
	if a.amount ~= b.amount then return a.amount > b.amount end
	return a.name < b.name
end

-- { [key] = { name, kind, class, amount } } as a list, the most damage first
local function ranked(by)
	local list = {}
	for _, a in pairs(by) do list[#list + 1] = a end
	table.sort(list, byAmount)
	return list
end

-- `name`: "" when the game does not say who
local function add(by, name, kind, class, amount)
	local a = by[name]
	if not a then
		a = { name = name, kind = kind, class = class, amount = 0 }
		by[name] = a
	end
	a.amount, a.class = a.amount + amount, a.class or class
end

local function push(r)
	local list = ns.charDb.fights
	r.zone, r.sub = ns.Tracker.place()
	r.at = epoch()
	table.insert(list, 1, r)
	while #list > MOST do table.remove(list) end
	ns.UI.queue()
	return r
end

-- We died in this fight. One line in the chat; the rest is on the page. `last`: the last blows, maybe none
local function died(r, last)
	r.died, r.last = true, last
	local b, parts = last[1], {}
	if b then
		if b.name then parts[#parts + 1] = b.name end
		if b.spell then parts[#parts + 1] = b.spell end
		if b.amount then parts[#parts + 1] = ns.Parser.number(b.amount) end
	end
	ns.Print(L("Öldün.", "You died.") .. (#parts > 0 and L(" Son vuruş: ", " The last blow: ") .. table.concat(parts, ", ") .. "." or "")
		.. L(" Ayrıntı: /now recap", " More: /now recap"))
	ns.UI.queue()
end

-- ---------------------------------------------------------------------------------------------
-- Classic Era: the combat log

local combatInfo

local function close()
	local c = P.cur
	P.cur = nil
	if not c or (c.total <= 0 and not c.last) then return end
	local r = push({ seconds = math.floor(math.max(0, c.ended - c.start) + 0.5), total = c.total, by = ranked(c.by),
		partial = c.last and #c.last == 0 and c.total <= 0 or nil }) -- a death the combat log told nothing of
	if c.last then
		P.closed = nil
		died(r, c.last)
	else
		P.closed = { record = r, at = now() }
	end
end

-- A poison that goes on when the fight is over: its blows are that fight's, not fights of their own
local function late(t, key, amount)
	local was = P.closed
	if not was or P.fighting or t - was.at > AFTER then return false end
	for _, a in ipairs(was.record.by) do
		if a.name == key then
			a.amount, was.record.total, was.at = a.amount + amount, was.record.total + amount, t
			table.sort(was.record.by, byAmount)
			ns.UI.queue()
			return true
		end
	end
	return false
end

-- `id`, `swing`, `world`: what the page finds the blow's picture by (a spell, a swing, what the world did)
local function blow(name, kind, class, spell, amount, over, id, swing, world)
	local t = now()
	table.insert(P.blows, 1, { t = t, name = name, spell = spell, amount = amount, over = over, id = id, swing = swing, world = world })
	P.blows[BLOWS + 1] = nil
	local c = P.cur
	if not c then
		if late(t, name or "", amount) then return end
		c = { start = P.fighting and P.fightAt or t, by = {}, total = 0 }
		P.cur = c
	end
	add(c.by, name or "", kind, class, amount)
	c.total, c.ended = c.total + amount, t
end

local function onCombatLog()
	local ok, _, what, _, guid, name, flags, _, to, _, _, _, a, b, c, d, e = pcall(combatInfo)
	if not ok or to == nil or to ~= P.me or type(what) ~= "string" then return end
	local spell, amount, over, id, swing, world
	if what == "SWING_DAMAGE" then
		spell, amount, over, swing = ACTION_SWING or "Melee", a, b, true
	elseif what == "ENVIRONMENTAL_DAMAGE" then
		world = type(a) == "string" and a:upper() or "?"
		spell, amount, over = type(a) == "string" and (_G["ACTION_ENVIRONMENTAL_DAMAGE_" .. world] or a) or nil, b, c
		name = nil -- the world's
	elseif what:find("_DAMAGE$") or what == "DAMAGE_SHIELD" or what == "DAMAGE_SPLIT" then
		spell, amount, over = type(b) == "string" and b or nil, d, e
		id = type(a) == "number" and a > 0 and a or nil
	else
		return
	end
	if type(amount) ~= "number" then return end
	local kind, class
	if type(name) ~= "string" then
		name = nil
	elseif guid == to then
		kind = "player" -- our own spell
	elseif has(flags, PLAYER_FLAG) then
		local p = type(guid) == "string" and ns.Wanted.learnGUID(guid, name)
		kind, class, name = "player", p and p.class, p and p.name or short(name)
	elseif has(flags, PET_FLAG) or has(flags, GUARDIAN_FLAG) then
		kind = "pet"
	else
		kind = "mob"
	end
	blow(name, kind, class, spell, amount, type(over) == "number" and over > 0 and over or nil, id, swing, world)
end

local function onDeathLogged()
	local at = now()
	C_Timer.After(0.3, function() -- the blow that killed may be written a moment later
		local last = {}
		for _, b in ipairs(P.blows) do
			if at - b.t <= NEAR then
				last[#last + 1] = { ago = math.max(0, math.floor((at - b.t) * 10 + 0.5) / 10), name = b.name, spell = b.spell, amount = b.amount, over = b.over,
					id = b.id, swing = b.swing, world = b.world }
			end
		end
		P.blows = {}
		local was = P.closed
		if not P.cur and was and at - was.at <= AFTER then -- killed by what went on after the fight
			P.closed = nil
			return died(was.record, last)
		end
		P.cur = P.cur or { start = at, by = {}, total = 0 }
		P.cur.last, P.cur.ended = last, P.cur.ended or at
		close()
	end)
end

-- ---------------------------------------------------------------------------------------------
-- WoW Forever: the damage meter after a fight, the death recap after a death

local function spellName(id)
	return text(ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, id))
end

local function attach(death)
	P.death = nil
	died(P.latest.record, death.last)
end

-- Makes a fight of each one the meter has news of. Answers true when it made one, false when there was nothing, nil when
-- the numbers are still closed (they are, in a fight). `silent`: only remembers what is there already.
local function readMeter(silent)
	local m, kind = C_DamageMeter, Enum and Enum.DamageMeterType and Enum.DamageMeterType.DamageTaken
	local fights = m and kind and ask(m.GetAvailableCombatSessions)
	if type(fights) ~= "table" then return false end
	local me = ask(UnitGUID, "player")
	local newest = 0
	for _, f in ipairs(fights) do newest = math.max(newest, number(f.sessionID) or 0) end
	local made, last = false, P.readLast
	for _, f in ipairs(fights) do
		local id = number(f.sessionID)
		if id and id >= P.readLast then
			local ok, source = pcall(m.GetCombatSessionSourceFromID, id, kind, me)
			if not ok then return false end
			if ns.isSecret(source) or (source and ns.isSecret(source.totalAmount)) then return nil end
			local total = source and number(source.totalAmount) or 0
			local seen = P.read[id] or { total = 0 }
			P.read[id] = seen
			if total > seen.total then
				seen.total = total
				-- Until the meter was read once in full (a /reload in a fight), only the fight that has just ended is news
				if not (silent or (not P.primed and id ~= newest)) then
					local by = {}
					for _, spell in ipairs(clean(source.combatSpells) or {}) do
						local d = clean(spell.combatSpellDetails)
						local amount = d and number(d.amount) or number(spell.totalAmount)
						if amount then
							local mob, pet = d and clean(d.isMob) == true, d and clean(d.isPet) == true
							local name = d and text(d.unitName) or text(spell.creatureName) or ""
							local class = not mob and not pet and d and text(d.unitClassFilename) or nil
							add(by, mob and name or short(name), mob and "mob" or pet and "pet" or (name ~= "" and "player" or nil), class, amount)
						end
					end
					local r = seen.record
					if r then -- the same fight, read again
						r.total, r.by = total, ranked(by)
						ns.UI.queue()
					else
						local seconds = number(f.durationSeconds) or (id == newest and P.fightAt and P.endAt and P.endAt - P.fightAt) or nil
						r = push({ seconds = seconds and math.floor(math.max(0, seconds) + 0.5) or nil, total = total, by = ranked(by) })
						seen.record = r
					end
					if id == newest then P.latest = { record = r, fight = P.fight } end
					made = true
				end
			end
			last = math.max(last, id)
		end
	end
	for id in pairs(P.read) do if id < last then P.read[id] = nil end end
	P.readLast, P.primed = last, true
	if made and P.death and P.death.fight and P.latest and P.latest.fight == P.death.fight then attach(P.death) end
	return made
end

-- A little after the fight, when the game shows its numbers again
local function settle(tries)
	if P.fighting then -- the next one ends too
		P.settling = false
		return
	end
	if readMeter() == nil and tries < 3 then
		return C_Timer.After(2, function() settle(tries + 1) end)
	end
	P.settling = false
end

-- A death the meter told nothing of: what the recap knows is all there is
local function flush()
	local death = P.death
	if not death then return end
	if death.fight and (P.fighting or P.settling) and now() - death.at < 20 then -- the meter may still tell of this fight
		return C_Timer.After(2, flush)
	end
	P.death = nil
	local by, total = {}, 0
	for _, b in ipairs(death.last) do
		if b.amount then
			add(by, b.name or "", b.kind, nil, b.amount)
			total = total + b.amount
		end
	end
	died(push({ total = total, by = ranked(by), partial = true }), death.last)
end

-- We died. `last`: the last blows, maybe none; `fight`: the number of the fight it happened in, if in one
local function onDeath(last, fight)
	local death = { last = last, fight = fight, at = now() }
	P.death = death
	if fight and P.latest and P.latest.fight == fight and not P.latest.record.died then
		attach(death)
	else
		C_Timer.After(4, flush)
	end
end

-- The last blows of a death that was not read before, or nil when the game gives none
local function readRecap(silent)
	local events = C_DeathRecap and ask(C_DeathRecap.GetRecapEvents)
	local first = type(events) == "table" and events[1]
	local stamp = first and number(first.timestamp)
	if not stamp or stamp == P.recapStamp then return nil end -- none, or the last death's
	P.recapStamp = stamp
	if silent then return {} end
	local latest = stamp
	for _, e in ipairs(events) do latest = math.max(latest, number(e.timestamp) or latest) end
	local last = {}
	for i, e in ipairs(events) do -- the blow that killed comes first
		if i > BLOWS then break end
		local what, guid = text(e.event), text(e.sourceGUID)
		local spell = text(e.spellName)
		local swing, world
		if what == "SWING_DAMAGE" then
			spell, swing = ACTION_SWING or spell, true
		elseif what == "ENVIRONMENTAL_DAMAGE" then
			local kind = text(e.environmentalType)
			world = kind and kind:upper() or "?"
			spell = kind and (_G["ACTION_ENVIRONMENTAL_DAMAGE_" .. world] or kind) or spell
		end
		spell = spell or (number(e.spellId) and spellName(e.spellId))
		local name = clean(e.hideCaster) ~= true and text(e.sourceName) or nil
		local kind = guid and (guid:find("^Player%-") and "player" or guid:find("^Pet%-") and "pet" or guid:find("^Creature%-") and "mob") or nil
		local over = number(e.overkill)
		last[#last + 1] = { ago = math.max(0, math.floor((latest - (number(e.timestamp) or latest)) * 10 + 0.5) / 10),
			name = name and (kind == "player" and short(name) or name), kind = kind, spell = spell, amount = number(e.amount),
			over = over and over > 0 and over or nil, id = not swing and not world and number(e.spellId) or nil, swing = swing, world = world }
	end
	return last
end

-- Is the game's own damage meter there to say who hit us? nil where the combat log does
function Recap.meterOn() return ns.Wanted.meterOn() end

-- ---------------------------------------------------------------------------------------------

-- After Wanted.init
function Recap.init()
	local on = ns.on
	P.me = ask(UnitGUID, "player")
	P.fighting = ask(UnitAffectingCombat, "player") == true
	on("PLAYER_ENTERING_WORLD", function() P.me = ask(UnitGUID, "player") or P.me end)
	on("PLAYER_REGEN_DISABLED", function() P.fighting, P.fight, P.fightAt = true, P.fight + 1, now() end)

	combatInfo = ns.Wanted.combatLog() -- Classic Era's, or nil: never asked for on WoW Forever
	if combatInfo then
		on("PLAYER_REGEN_ENABLED", function() P.fighting = false end)
		on("COMBAT_LOG_EVENT_UNFILTERED", onCombatLog)
		on("PLAYER_DEAD", onDeathLogged)
		C_Timer.NewTicker(1, function()
			if P.cur and not P.fighting and now() - P.cur.ended >= IDLE then close() end
		end)
		return
	end

	on("PLAYER_REGEN_ENABLED", function()
		P.fighting, P.settling, P.endAt = false, true, now()
		C_Timer.After(1, function() settle(0) end)
	end)
	on("PLAYER_DEAD", function()
		-- Ours is this fight's when we die in it, or as it ends
		local fight = (P.fighting or (P.endAt and now() - P.endAt <= 3)) and P.fight or nil
		C_Timer.After(0.5, function()
			local last = readRecap()
			if last then return onDeath(last, fight) end
			C_Timer.After(2, function() onDeath(readRecap() or {}, fight) end) -- a death all the same, with no blows to show
		end)
	end)
	on("DAMAGE_METER_RESET", function() P.read, P.readLast = {}, 0 end)
	-- What is there from before a /reload was dealt with then
	readMeter(true)
	readRecap(true)
end
