local ADDON, ns = ...
local ask, L = ns.ask, ns.L

-- Warnings about players of the other faction, outside battlegrounds and sanctuaries:
--   one takes us as the target   seen on a unit we can look at: a nameplate, our target, our focus, under the mouse
--   one hides near us            Classic Era hears Stealth, Prowl, Vanish, Shadowmeld and the invisibility potions in the combat
--                                log, seen or not. WoW Forever closes the combat log to addons, so there only one we can see
--                                is caught, by the buff on it.
local Alert = {}
ns.Alert = Alert

local AGAIN = 20         -- seconds without us as the target before the same player is news again
local HIDDEN_AGAIN = 30
local HIDING = { 1784, 5215, 1856, 20580, 11392, 3680 } -- Stealth, Prowl, Vanish, Shadowmeld, Invisibility, Lesser Invisibility
local P = { onMe = {}, hidden = {}, names = {} }

local function now() return GetTime and GetTime() or 0 end

local function quiet()
	if ns.Wanted.inBattleground() then return true end
	return ask(C_PvP and C_PvP.GetZonePVPInfo or GetZonePVPInfo) == "sanctuary" or ask(UnitIsDeadOrGhost, "player") == true
end

-- "Name [23]", in the colour of the class
local function who(p)
	local name = p.name
	local c = p.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[p.class]
	if c then
		name = ("|cff%02x%02x%02x%s|r"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5), name)
	end
	if p.level then name = name .. " [" .. (p.level > 0 and p.level or "??") .. "]" end
	return name
end

-- One who is on the Wanted list is said to be
local function wanted(p)
	local e = ns.Wanted.find(p.name)
	if not e then return "" end
	return L(" (aranıyor: " .. e.count .. " saldırı)", " (wanted: " .. e.count .. (e.count == 1 and " attack)" or " attacks)"))
end

local function warn(text)
	text = ns.T(text)
	local shown = false
	if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo and ChatTypeInfo.RAID_WARNING then
		shown = pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo.RAID_WARNING)
	end
	if not shown and UIErrorsFrame then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, text, 1, 0.3, 0.2) end
	ns.Print(text)
	if ns.db.warnSound and PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959) end
end

local function hiddenSeen(p, buff)
	local t, last = now(), P.hidden[p.name]
	P.hidden[p.name] = t
	if last and t - last <= HIDDEN_AGAIN then return end
	warn(L(who(p) .. " yakınında gizleniyor: " .. buff, who(p) .. " is hiding near you: " .. buff) .. wanted(p))
end

-- The name of the buff that hides this unit, if it has one and the game tells
local function hiding(unit)
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	for i = 1, 40 do
		local name
		if get then
			local ok, aura = pcall(get, unit, i, "HELPFUL")
			if not ok or aura == nil or ns.isSecret(aura) then return nil end
			name = aura.name
		else
			name = ask(UnitBuff, unit, i)
		end
		if name == nil or ns.isSecret(name) then return nil end
		if P.names[name] then return name end
	end
end

local function check(unit)
	local p = ns.Wanted.learn(unit)
	if not p or ns.Wanted.isEnemy(p) ~= true then return end
	if ask(UnitIsDeadOrGhost, unit) or ask(UnitCanAttack, unit, "player") == false then return end
	if ns.db.warnStealth then
		local buff = hiding(unit)
		if buff then hiddenSeen(p, buff) end
	end
	if ns.db.warnTarget and ask(UnitIsUnit, unit .. "target", "player") then
		local t, last = now(), P.onMe[p.name]
		P.onMe[p.name] = t -- for as long as it goes on, it is the same news
		if not last or t - last > AGAIN then
			warn(L(who(p) .. " seni hedef aldı", who(p) .. " targets you") .. wanted(p))
		end
	end
end

local function tick()
	if not (ns.db.warnTarget or ns.db.warnStealth) or quiet() then return end
	check("target")
	check("focus")
	check("mouseover")
	for unit in pairs(ns.Wanted.plates) do check(unit) end
end

-- Classic Era: an enemy who hides within the combat log's reach, seen or not
local function onCombatLog()
	if not ns.db.warnStealth then return end
	local ok, _, what, _, guid, name, flags, _, _, _, _, _, _, spell = pcall(ns.Wanted.combatLog())
	if not ok or (what ~= "SPELL_CAST_SUCCESS" and what ~= "SPELL_AURA_APPLIED") then return end
	if type(spell) ~= "string" or not P.names[spell] or type(name) ~= "string" or type(guid) ~= "string" then return end
	if not ns.Wanted.isHostilePlayer(flags) or quiet() then return end
	hiddenSeen(ns.Wanted.learnGUID(guid, name), spell)
end

-- After Wanted.init
function Alert.init()
	for _, id in ipairs(HIDING) do
		local name = ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, id)
		if type(name) == "string" and name ~= "" then P.names[name] = true end
	end
	ns.on("PLAYER_ENTERING_WORLD", function() P.onMe, P.hidden = {}, {} end)
	if ns.Wanted.combatLog() then ns.on("COMBAT_LOG_EVENT_UNFILTERED", onCombatLog) end
	C_Timer.NewTicker(0.5, tick)
end
