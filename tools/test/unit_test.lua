-- The rules without the game: Parser.lua
local DIR = "%DIR%"
local ns = {}
for _, f in ipairs({ "Data.lua", "Parser.lua" }) do
	assert(loadfile(DIR .. "/" .. f))("NowForever", ns)
end
local P, n = ns.Parser, 0
local function eq(got, want, what)
	n = n + 1
	if got ~= want then error(what .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2) end
end
eq(ns.DEFAULTS.lang, nil, "no default language")
eq(ns.lang, "en", "English while the files load")

P.build({})
local LINK = "|cff1eff00|Hitem:3000::::::::20|h[Blade x3 (rare)]|h|r"
eq(P.lootLine("You receive loot: " .. LINK), 3000, "one item")
eq(select(2, P.lootLine("You receive loot: " .. LINK)), 1, "one of it")
eq(select(2, P.lootLine("You receive loot: " .. LINK .. "x12")), 12, "a stack")
eq(P.lootLine("|HlootHistory:5|h[Loot]|h: You receive loot: " .. LINK), 3000, "with the loot history link")
eq(P.lootLine("Ragnar receives loot: " .. LINK), nil, "another player's")
eq(P.lootLine("You create: " .. LINK .. "."), nil, "crafted")
eq(P.moneyLine("You loot 1 Gold, 2 Silver, 3 Copper"), 10203, "all coins")
eq(P.moneyLine("You loot 2 Silver (+50 Copper)"), 250, "with a bonus")
eq(P.moneyLine("You loot 2 Silver (5 Copper deposited to guild bank)"), 200, "the guild's part is not ours")
eq(P.moneyLine("Ragnar loots 5 Gold."), nil, "another player's money")
eq(P.moneyLine(nil), nil, "nothing")

-- Another word order and language
P.build({ LOOT_ITEM_SELF = "Ihr erhaltet Beute: %s.", LOOT_ITEM_SELF_MULTIPLE = "%2$dx %1$s erbeutet.", YOU_LOOT_MONEY = "Ihr plündert %s",
	GOLD_AMOUNT = "%d Gold", SILVER_AMOUNT = "%d Silber", COPPER_AMOUNT = "%d Kupfer" })
eq(select(2, P.lootLine("4x " .. LINK .. " erbeutet.")), 4, "numbered arguments")
eq(P.moneyLine("Ihr plündert 2 Silber, 9 Kupfer"), 209, "German coins")

eq(P.npcID("Creature-0-3109-1-20-8546-00001A2B34"), 8546, "a creature")
eq(P.npcID("Pet-0-3109-1-20-8546-00001A2B34"), nil, "a pet")
eq(P.npcID("Player-1-00001"), nil, "a player")

local function bar(xp, max, level) return { xp = xp, max = max, level = level } end
eq(P.xpGain(bar(10, 100, 5), bar(60, 100, 5)), 50, "a kill")
eq(P.xpGain(bar(90, 100, 5), bar(5, 120, 6)), 15, "a level")
eq(P.xpGain(bar(90, 100, 5), bar(90, 100, 6)), nil, "the level first: wait")
eq(P.xpGain(bar(90, 100, 5), bar(5, 120, 5)), 15, "the bar first")
eq(select(2, P.xpGain(bar(90, 100, 5), bar(5, 120, 5))), 1, "and it is a level")
eq(P.toNextLevel(1000, 500, 3600), 7200, "pace")
eq(P.toNextLevel(1000, 0, 3600), nil, "no pace")
eq(P.perHour(100, 0), 0, "no time yet")

eq(P.kindOf(765, 7, 0), "herb", "Classic Era's subclass 0, by number")
eq(P.kindOf(1, 7, 9), "herb", "by subclass")
eq(P.kindOf(1, 7, 0), "reagent", "a trade good")
eq(P.kindOf(1, 5, 0), "reagent", "a reagent")
eq(P.kindOf(1, 0, 0), nil, "food")
eq(P.kindOf(1, 0, 0, true), "fish", "food from the water")
eq(P.kindOf(1, 2, 7, true), nil, "a sword from the water")
eq(P.kindOf(1, nil, nil), nil, "unknown")

eq(P.duration(59), "00:59", "seconds")
eq(P.duration(3661), "1:01:01", "hours")
eq(P.number(1234), "1,234", "thousands")
eq(P.number(123456), "123.5k", "many")
eq(P.money(0):sub(1, 2), "0|", "nothing")
eq(P.money(10203, true):find("Copper"), nil, "short: no copper beside gold")
eq(P.mainZone({ zones = { A = 5, B = 9 } }), "B", "the main zone")
local since = P.sinceReset({ { id = 1, n = 5, k = "herb", h = 5 }, { id = 2, n = 7, k = "ore", h = 3 }, { id = 3, n = 2, k = "fish" } })
eq(#since .. "/" .. since[1].id .. "/" .. since[1].n .. "/" .. since[1].all .. "/" .. since[2].n .. "/" .. tostring(since[2].all),
	"2/2/4/7/2/nil", "gathered since the list was emptied")
print("unit: " .. n .. " checks passed")
