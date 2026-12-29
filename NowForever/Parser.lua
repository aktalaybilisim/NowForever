local ADDON, ns = ...

-- Rules without the game: unit tested (tools/test/unit_test.lua)
local Parser = {}
ns.Parser = Parser

local floor, max = math.floor, math.max

-- ---------------------------------------------------------------------------------------------
-- The game's own sentences ("You receive loot: %sx%d") as patterns, in every language

-- The pattern, and which argument each capture is ("%2$s ... %1$s")
function Parser.formatToPattern(fmt)
	if type(fmt) ~= "string" or fmt == "" then return nil end
	local parts, order, pos, seq = {}, {}, 1, 0
	local function literal(s) parts[#parts + 1] = (s:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")) end
	while true do
		local a, b, index, spec = fmt:find("%%(%d*)%$?([sd])", pos)
		if not a then break end
		literal(fmt:sub(pos, a - 1))
		seq = seq + 1
		order[seq] = tonumber(index) or seq
		parts[#parts + 1] = spec == "d" and "(%d+)" or "(.+)"
		pos = b + 1
	end
	literal(fmt:sub(pos))
	return "^" .. table.concat(parts) .. "$", order
end

function Parser.match(msg, rule)
	local caps = { msg:match(rule.pat) }
	if #caps == 0 then return nil end
	local out = {}
	for i, at in ipairs(rule.order) do out[at] = caps[i] end
	return out
end

local moneyRules, lootRules, coins

-- `strings`: the game's globals. The longer sentences go first: "You loot %s" fits all of them.
function Parser.build(strings)
	moneyRules, lootRules, coins = {}, {}, {}
	local function add(list, name, fallback, extra)
		local pat, order = Parser.formatToPattern(type(strings[name]) == "string" and strings[name] or fallback)
		if pat then list[#list + 1] = { pat = pat, order = order, extra = extra } end
	end
	add(moneyRules, "YOU_LOOT_MONEY_GUILD", "You loot %s (%s deposited to guild bank)")
	add(moneyRules, "LOOT_MONEY_SPLIT_GUILD", "Your share of the loot is %s. (%s deposited to guild bank)")
	add(moneyRules, "YOU_LOOT_MONEY_MOD", "You loot %s (+%s)", true)
	add(moneyRules, "LOOT_MONEY_SPLIT_MOD", "Your share of the loot is %s (+%s)", true)
	add(moneyRules, "LOOT_MONEY_SPLIT", "Your share of the loot is %s.")
	add(moneyRules, "YOU_LOOT_MONEY", "You loot %s")
	-- Only what was looted. "You receive item" is said for purchases, quest rewards, trades and mail too.
	add(lootRules, "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE", "You receive bonus loot: %sx%d")
	add(lootRules, "LOOT_ITEM_BONUS_ROLL_SELF", "You receive bonus loot: %s")
	add(lootRules, "LOOT_ITEM_SELF_MULTIPLE", "You receive loot: %sx%d")
	add(lootRules, "LOOT_ITEM_SELF", "You receive loot: %s")
	for _, c in ipairs({ { "GOLD_AMOUNT", "%d Gold", 10000 }, { "SILVER_AMOUNT", "%d Silver", 100 }, { "COPPER_AMOUNT", "%d Copper", 1 } }) do
		local pat = Parser.formatToPattern(type(strings[c[1]]) == "string" and strings[c[1]] or c[2])
		if pat then coins[#coins + 1] = { pat = pat:sub(2, -2), worth = c[3] } end
	end
end

-- "3 Silver, 12 Copper" -> 312
function Parser.coins(text)
	local sum = 0
	for _, c in ipairs(coins) do sum = sum + (tonumber((text:match(c.pat))) or 0) * c.worth end
	return sum
end

-- A CHAT_MSG_MONEY line -> copper, or nil when it is not the player's own money
function Parser.moneyLine(msg)
	if type(msg) ~= "string" then return nil end
	for _, rule in ipairs(moneyRules) do
		local caps = Parser.match(msg, rule)
		if caps then
			local sum = Parser.coins(caps[1]) + (rule.extra and Parser.coins(caps[2]) or 0)
			return sum > 0 and sum or nil
		end
	end
end

-- A CHAT_MSG_LOOT line -> item ID, count; nil when the player did not loot it
function Parser.lootLine(msg)
	if type(msg) ~= "string" then return nil end
	msg = msg:gsub("^|HlootHistory:%d+|h%[[^%]]+%]|h:%s*", "")
	for _, rule in ipairs(lootRules) do
		local caps = Parser.match(msg, rule)
		local id = caps and tonumber(caps[1]:match("item:(%d+)"))
		if id then return id, tonumber(caps[2]) or 1 end
	end
end

-- "Creature-0-3109-1-20-8546-00001A2B34" -> 8546
function Parser.npcID(guid)
	if type(guid) ~= "string" then return nil end
	local kind, id = guid:match("^(%a+)%-[^%-]+%-[^%-]+%-[^%-]+%-[^%-]+%-(%d+)%-")
	return (kind == "Creature" or kind == "Vehicle") and tonumber(id) or nil
end

-- ---------------------------------------------------------------------------------------------
-- XP

-- What was gained between two looks at the XP bar, { xp, max, level }, and how many levels. nil: the level has changed and
-- the bar has not yet (UnitLevel and UnitXP may change one after the other), so look again.
function Parser.xpGain(old, new)
	if new.max ~= old.max or new.xp < old.xp then
		return max(0, old.max - old.xp) + new.xp, max(1, new.level - old.level)
	elseif new.level > old.level then
		return nil
	end
	return new.xp - old.xp, 0
end

function Parser.perHour(amount, seconds)
	if not amount or (seconds or 0) < 1 then return 0 end
	return floor(amount * 3600 / seconds + 0.5)
end

-- Seconds until the next level at this session's pace, or nil
function Parser.toNextLevel(missing, gained, seconds)
	if not missing or missing <= 0 or (gained or 0) <= 0 or (seconds or 0) < 1 then return nil end
	return floor(missing * seconds / gained + 0.5)
end

-- ---------------------------------------------------------------------------------------------
-- What an item is: a key of ns.KINDS, or nil when it is not a material. `classID`, `subID`: the game's item classes.
local SUBCLASS = { [5] = "cloth", [6] = "leather", [7] = "ore", [9] = "herb" }
function Parser.kindOf(itemID, classID, subID, fishing)
	local known = ns.ITEM_KIND[itemID]
	if known then return known end
	if fishing and (classID == 0 or classID == 7) then return "fish" end
	if classID == 7 then return SUBCLASS[subID] or "reagent" end
	if classID == 5 then return "reagent" end
	if classID == 3 then return "ore" end -- a gem
end

-- The gathered items of a session, by kind and then as they came
function Parser.sortGathered(list)
	local rank, out = {}, {}
	for i, k in ipairs(ns.KINDS) do rank[k] = i end
	for i, g in ipairs(list or {}) do out[i] = { g = g, i = i } end
	table.sort(out, function(a, b)
		local ra, rb = rank[a.g.k] or 99, rank[b.g.k] or 99
		if ra ~= rb then return ra < rb end
		return a.i < b.i
	end)
	for i, e in ipairs(out) do out[i] = e.g end
	return out
end

-- What was gathered since the player emptied the list: an entry's `h` is how many it had then, `all` how many it has
function Parser.sinceReset(list)
	local out = {}
	for _, g in ipairs(list or {}) do
		local n = g.n - (g.h or 0)
		if n > 0 then out[#out + 1] = { id = g.id, n = n, k = g.k, all = g.h and g.n or nil } end
	end
	return out
end

-- Nothing in it worth keeping
function Parser.isEmpty(s)
	return (s.xp or 0) == 0 and (s.looted or 0) == 0 and (s.questMoney or 0) == 0 and (s.trade or 0) == 0 and (s.vendor or 0) == 0
		and (s.quests or 0) == 0 and #(s.rares or {}) == 0 and #(s.gather or {}) == 0
end

-- The zone the most time was spent in
function Parser.mainZone(s)
	local best, most
	for name, seconds in pairs(s.zones or {}) do
		if not most or seconds > most or (seconds == most and name < best) then best, most = name, seconds end
	end
	return best
end

-- ---------------------------------------------------------------------------------------------
-- Texts

function Parser.duration(seconds)
	local s = floor(max(0, tonumber(seconds) or 0))
	local h, m = floor(s / 3600), floor((s % 3600) / 60)
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s % 60) end
	return string.format("%02d:%02d", m, s % 60)
end

function Parser.number(n)
	local v = floor(max(0, tonumber(n) or 0) + 0.5)
	if v >= 1000000 then return string.format("%.2fM", v / 1000000) end
	if v >= 100000 then return string.format("%.1fk", v / 1000) end
	return (tostring(v):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- With the game's coin pictures. `short`: no copper beside gold.
local COIN = "%d|TInterface\\MoneyFrame\\UI-%sIcon:12:12:1:-1|t"
function Parser.money(copper, short)
	local c = floor(max(0, tonumber(copper) or 0))
	local g, s, k = floor(c / 10000), floor(c % 10000 / 100), c % 100
	local parts = {}
	if g > 0 then parts[#parts + 1] = COIN:format(g, "Gold") end
	if s > 0 then parts[#parts + 1] = COIN:format(s, "Silver") end
	if (k > 0 and not (short and g > 0)) or #parts == 0 then parts[#parts + 1] = COIN:format(k, "Copper") end
	return table.concat(parts, " ")
end
