local ADDON, ns = ...
local ask, L = ns.ask, ns.L

-- Warnings, on the screen, in the chat and with a sound.
-- About players of the other faction, outside battlegrounds and sanctuaries:
--   one takes us as the target   seen on a unit we can look at: a nameplate, our target, our focus, under the mouse
--   that one starts a spell      seen the same way, as it starts. Classic Era names the spell. WoW Forever hides the spell of
--                                any unit but ourselves and our pet (SecretWhenUnitSpellCastRestricted): there its name is
--                                shown unread, and the chat says "a spell", unless the game tells that one. It is the
--                                caster's target that is known, not the spell's
--                                (PlayerIsSpellTarget is hidden on WoW Forever): one who has us as the target and heals
--                                themself is said too, so the words say no more than that
--   one hides near us          Classic Era hears Stealth, Prowl, Vanish, Shadowmeld and the invisibility potions in the combat
--                                log, seen or not. WoW Forever closes the combat log to addons, so there only one we can see
--                                is caught, by the buff on it.
--   one of the Wanted list       seen the same way; Classic Era also hears whatever they do within the combat log's reach
-- And about a rare that comes into view (Tracker.lua looks at the units).
-- On the screen: Classic Era's raid warning. WoW Forever: a line of our own in its place, for every warning. What an addon
-- writes into the game's raid warning there stays marked as an addon's (its counter, its lines' order), and the game's
-- own code then fails on the next warning whose text is hidden (a raid leader's, in a dungeon or a battleground).
local Alert = {}
ns.Alert = Alert

local AGAIN = 20         -- seconds without us as the target before the same player is news again
local CAST_AGAIN = 20    -- seconds without a spell from the same player before the next one is news again
local HIDDEN_AGAIN = 30
local SEEN_AGAIN = 120   -- a Wanted player who was out of sight this long is news again
local RARE_AGAIN = 120
local HIDING = { 1784, 5215, 1856, 20580, 11392, 3680 } -- Stealth, Prowl, Vanish, Shadowmeld, Invisibility, Lesser Invisibility
local P = { onMe = {}, casts = {}, hidden = {}, seen = {}, rares = {}, names = {} }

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

local function attacks(e)
	return L(e.count .. " saldırı", e.count .. (e.count == 1 and " attack" or " attacks"))
end

-- One who is on the Wanted list is said to be
local function wanted(p)
	local e = ns.Wanted.find(p.name)
	if not e then return "" end
	return L(" (aranıyor", " (wanted") .. (e.count > 0 and ": " .. attacks(e) or "") .. ")"
end

-- Our own line: the raid warning's font and colour, where its next line would be, for as long as it holds one; the last
-- two warnings, the newer under the older. A text may have a part the game hides: that may be joined and shown, never
-- read, compared or measured. `parts`: { before, the hidden part or "", after }. Answers whether it is on the screen
local HOLD, FADE, LINES = 10, 3, 2
local line
local recent = {} -- what the line says, the oldest first: { parts =, at = }

-- Under the raid warning's lowest line, or at its top when it holds none; again whenever its lines change. Answers whether
-- it has a place
local function place()
	if not line or not line:IsShown() then return false end
	local frame, low = RaidWarningFrame, nil
	if frame and type(frame.GetLowestMessage) == "function" then
		local ok, fs = pcall(frame.GetLowestMessage, frame)
		low = ok and fs or nil
	end
	line:ClearAllPoints()
	if low and pcall(line.SetPoint, line, "TOP", low, "BOTTOM", 0, 0) then return true end
	if frame and pcall(line.SetPoint, line, "TOP", frame, "TOP", 0, 0) then return true end
	return (pcall(line.SetPoint, line, "TOP", UIParent, "TOP", 0, -182))
end

local function showOwn(parts, color)
	local t = now()
	for i = #recent, 1, -1 do
		if t - recent[i].at > HOLD then table.remove(recent, i) end
	end
	while #recent >= LINES do table.remove(recent, 1) end
	recent[#recent + 1] = { parts = parts, at = t }
	local ok = pcall(function()
		if not line then
			local f = CreateFrame("Frame", "NowForeverWarning", UIParent)
			f:SetFrameStrata("HIGH")
			f:SetSize(800, 20)
			f._text = f:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
			f._text:SetPoint("TOP")
			f._text:SetWidth(800)
			f._text:SetJustifyH("CENTER")
			f._fade = f:CreateAnimationGroup()
			if f._fade.SetToFinalAlpha then f._fade:SetToFinalAlpha(true) end -- no flash before it is hidden
			local out = f._fade:CreateAnimation("Alpha")
			out:SetFromAlpha(1)
			out:SetToAlpha(0)
			out:SetStartDelay(HOLD)
			out:SetDuration(FADE)
			f._fade:SetScript("OnFinished", function() f:Hide() end)
			f:SetScript("OnHide", function() -- with the text goes what made it hidden
				recent = {}
				if f._text.ClearText then f._text:ClearText() else f._text:SetText("") end
			end)
			line = f
			if RaidWarningFrame and type(RaidWarningFrame.OnLayoutUpdated) == "function" and hooksecurefunc then
				hooksecurefunc(RaidWarningFrame, "OnLayoutUpdated", function() pcall(place) end)
			end
		end
		if color then line._text:SetTextColor(color.r, color.g, color.b) end
		local text = ""
		for i, m in ipairs(recent) do text = text .. (i > 1 and "\n" or "") .. m.parts[1] .. m.parts[2] .. m.parts[3] end
		line._text:SetText(text)
		line._fade:Stop()
		line:SetAlpha(1)
		line:Show()
		line._fade:Play()
	end)
	if ok then
		local placed, there = pcall(place)
		if placed and there then return true end
	end
	recent = {}
	if line then pcall(line.Hide, line) end -- half done is worse than the chat alone
	return false
end

-- `rare`: the alarm clock's sound, else the raid warning's. `parts`: the same text with a part the game hides, for the
-- screen alone; `text` is then what can be said without it
local function warn(text, rare, parts)
	text = ns.T(text)
	local color = ChatTypeInfo and ChatTypeInfo.RAID_WARNING
	local shown = false
	if parts or RaidWarningUtil then -- WoW Forever (there the old name only passes on to the new one)
		shown = showOwn(parts or { text, "", "" }, color)
	elseif color and RaidNotice_AddMessage and RaidWarningFrame then
		shown = pcall(RaidNotice_AddMessage, RaidWarningFrame, text, color)
	end
	if not shown and UIErrorsFrame then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, text, 1, 0.3, 0.2) end
	ns.Print(text)
	if ns.db.warnSound and PlaySound then
		local kit = SOUNDKIT or {}
		pcall(PlaySound, rare and (kit.ALARM_CLOCK_WARNING_3 or 12889) or (kit.RAID_WARNING or 8959))
	end
end

-- Each answers whether it spoke
local function hiddenSeen(p, buff)
	local t, last = now(), P.hidden[p.name]
	P.hidden[p.name] = t
	if last and t - last <= HIDDEN_AGAIN then return false end
	warn(L(who(p) .. " yakınında gizleniyor: " .. buff, who(p) .. " is hiding near you: " .. buff) .. wanted(p))
	return true
end

local function targetsUs(p)
	local t, last = now(), P.onMe[p.name]
	P.onMe[p.name] = t -- for as long as it goes on, it is the same news
	if last and t - last <= AGAIN then return false end
	warn(L(who(p) .. " seni hedef aldı", who(p) .. " targets you") .. wanted(p))
	return true
end

-- `spell`: its name. `hidden`: the game hides it, so it goes to the screen only, between two texts of ours, and the chat
-- says "a spell"
local function castsAtUs(p, spell, hidden)
	local t, last = now(), P.casts[p.name]
	P.casts[p.name] = t -- one spell after another is the same news
	P.onMe[p.name] = t  -- and that we are the target is said with it
	if last and t - last <= CAST_AGAIN then return false end
	local head, tail = L(who(p) .. " seni hedef aldı, ", who(p) .. " targets you, "), wanted(p)
	if hidden then
		warn(head .. L("büyü yapıyor", "casting a spell") .. tail, false,
			{ ns.T(head .. L("", "casting ")), spell, ns.T(L(" yapıyor", "") .. tail) })
	else
		warn(head .. L(spell .. " yapıyor", "casting " .. spell) .. tail)
	end
	return true
end

-- `spoke`: another warning has just named this player as wanted
local function wantedSeen(p, e, spoke)
	local t, last = now(), P.seen[p.name]
	P.seen[p.name] = t
	if spoke or (last and t - last <= SEEN_AGAIN) then return end
	warn(L("Aranan yakınında: ", "Wanted nearby: ") .. who(p) .. (e.count > 0 and " (" .. attacks(e) .. ")" or "")
		.. (e.note and ": " .. e.note or ""))
end

-- One who has just been put on the Wanted list is no news
function Alert.seen(name) P.seen[name] = now() end

-- The name of the buff that hides this unit, if it has one and the game tells
local function hiding(unit)
	local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
	for i = 1, 40 do
		local name
		if get then
			local ok, aura = pcall(get, unit, i, "HELPFUL")
			if not ok or ns.isSecret(aura) or aura == nil then return nil end
			name = aura.name
		else
			name = ask(UnitBuff, unit, i)
		end
		if ns.isSecret(name) or name == nil then return nil end -- hidden: not even compared with nil
		if P.names[name] then return name end
	end
end

-- Whether this unit casts or channels a spell: "named" or "hidden" with the spell's name, nil when it does neither. Of a
-- hidden name only its kind is asked: the game gives plain nil when nothing is cast, and should it hide that too, a
-- hidden nothing is no spell
local function casting(unit)
	for i = 1, 2 do
		local fn = i == 1 and UnitCastingInfo or UnitChannelInfo
		if type(fn) == "function" then
			local ok, name = pcall(fn, unit)
			if ok and ns.isSecret(name) then
				local known, kind = pcall(type, name)
				if not known or kind == "string" then return "hidden", name end
			elseif ok and type(name) == "string" and name ~= "" then return "named", name end
		end
	end
end

local function check(unit)
	local p = ns.Wanted.learn(unit)
	if not p then return end
	local enemy = ns.Wanted.isEnemy(p) -- nil: the game does not say
	local e = ns.db.warnWanted and enemy ~= false and ns.Wanted.find(p.name) or nil
	if enemy ~= true and not e then return end
	if ask(UnitIsDeadOrGhost, unit) or ask(UnitCanAttack, unit, "player") == false then return end
	local spoke = false
	if enemy and ns.db.warnStealth then
		local buff = hiding(unit)
		if buff then spoke = hiddenSeen(p, buff) end
	end
	if enemy and (ns.db.warnTarget or ns.db.warnCast) and ask(UnitIsUnit, unit .. "target", "player") then
		local how, spell
		if ns.db.warnCast then how, spell = casting(unit) end
		if how then spoke = castsAtUs(p, spell, how == "hidden") or spoke
		elseif ns.db.warnTarget then spoke = targetsUs(p) or spoke end
	end
	if e then wantedSeen(p, e, spoke) end
end

-- One unit that fails does not silence the others; the error is said once, where a screenshot shows it
local function look(unit)
	local ok, err = pcall(check, unit)
	if ok or P.failed then return end
	P.failed = true
	ns.Print("Error (warnings): " .. tostring(err))
end

local function tick()
	if not (ns.db.warnTarget or ns.db.warnCast or ns.db.warnStealth or ns.db.warnWanted) or quiet() then return end
	look("target")
	look("focus")
	look("mouseover")
	for unit in pairs(ns.Wanted.plates) do look(unit) end
end

-- A spell is said as it starts, not at the next look. Only the unit is read: the rest of the event may be hidden
local function onCast(unit)
	if not ns.db.warnCast or ns.isSecret(unit) or type(unit) ~= "string" then return end
	if not (unit == "target" or unit == "focus" or unit == "mouseover" or ns.Wanted.plates[unit]) or quiet() then return end
	look(unit)
end

-- Classic Era: an enemy who hides, or a Wanted one who does anything, within the combat log's reach, seen or not
local function onCombatLog()
	if not (ns.db.warnStealth or ns.db.warnWanted) then return end
	local ok, _, what, _, guid, name, flags, _, _, _, _, _, _, spell = pcall(ns.Wanted.combatLog())
	if not ok or type(name) ~= "string" or type(guid) ~= "string" or not ns.Wanted.isHostilePlayer(flags) then return end
	local hides = ns.db.warnStealth and (what == "SPELL_CAST_SUCCESS" or what == "SPELL_AURA_APPLIED") and type(spell) == "string"
		and P.names[spell]
	local e = ns.db.warnWanted and ns.Wanted.find(name:match("^([^%-]+)")) or nil
	if not (hides or e) or quiet() then return end
	local p = ns.Wanted.learnGUID(guid, name)
	local spoke = hides and hiddenSeen(p, spell) or false
	if e then wantedSeen(p, e, spoke) end
end

-- A rare that is alive and not somebody else's came into view. `info`: { npc, name, level, elite }
function Alert.rare(info)
	if not ns.db.warnRare or not info.name then return end
	local key = info.npc or info.name
	local t, last = now(), P.rares[key]
	P.rares[key] = t
	if last and t - last <= RARE_AGAIN then return end
	warn(L("Nadir yakınında: ", "Rare nearby: ") .. info.name .. (info.level and " [" .. info.level .. "]" or "")
		.. (info.elite and L(" (elit)", " (elite)") or ""), true)
end

-- After Wanted.init
function Alert.init()
	for _, id in ipairs(HIDING) do
		local name = ask(C_Spell and C_Spell.GetSpellName or GetSpellInfo, id)
		if type(name) == "string" and name ~= "" then P.names[name] = true end
	end
	ns.on("PLAYER_ENTERING_WORLD", function() P.onMe, P.casts, P.hidden, P.seen = {}, {}, {}, {} end)
	if ns.Wanted.combatLog() then ns.on("COMBAT_LOG_EVENT_UNFILTERED", onCombatLog) end
	ns.on("UNIT_SPELLCAST_START", onCast, nil, true)
	ns.on("UNIT_SPELLCAST_CHANNEL_START", onCast, nil, true)
	C_Timer.NewTicker(0.5, tick)
end
