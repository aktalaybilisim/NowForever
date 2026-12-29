local ADDON, ns = ...

ns.VERSION = "0.1.0"
ns.TITLE = "Now Forever"
ns.LOGO = "Interface\\AddOns\\NowForever\\Media\\Logo"
ns.MAX_SESSIONS = 50      -- older sessions kept for each character
ns.BREAK_SECONDS = 1800   -- away longer than this: a new session (when the setting is on)

-- WoW Forever hides some values from addons; such a value may not be compared or counted
function ns.isSecret(v)
	return type(issecretvalue) == "function" and issecretvalue(v) or false
end

-- What a game function answers first, or nil when it fails, is missing or the answer is hidden
function ns.ask(fn, ...)
	if type(fn) ~= "function" then return nil end
	local ok, v = pcall(fn, ...)
	if not ok or ns.isSecret(v) then return nil end
	return v
end

-- The game's fonts lack ş, ğ, ı, Ş, Ğ, İ
local LETTERS = {
	["\196\177"] = "i", ["\196\176"] = "I",
	["\196\159"] = "g", ["\196\158"] = "G",
	["\197\159"] = "s", ["\197\158"] = "S",
}
function ns.T(s)
	if type(s) ~= "string" then return s end
	return (s:gsub("[\196\197][\128-\191]", LETTERS))
end

-- English until the settings are read; then the player's choice, or the game's language (Core.lua)
ns.lang = "en"
function ns.L(tr, en)
	return ns.lang == "tr" and tr or en
end

-- Account-wide settings. No `lang` here: nil means "the game's language".
ns.DEFAULTS = {
	minimap = true,
	minimapAngle = 78,
	hudShown = true,
	hudCollapsed = false,    -- only its top row
	hudIcon = false,         -- shrunk to the clock
	hudItems = true,         -- it lists the gathered materials
	hudScale = 1,
	hudWhen = "always",
	hideInCombat = false,
	withLoot = false,        -- the money column counts the vendor value of the loot too
	hideInDungeon = true,    -- only where Dungeon Book Forever shows its own window
	newAfterBreak = true,
	warnTarget = true,       -- a player of the other faction takes us as the target (Alert.lua)
	warnCast = true,         -- that one starts a spell
	warnStealth = true,      -- one hides near us
	warnWanted = true,       -- one of the Wanted list is seen near us
	warnRare = true,         -- a rare comes into view
	warnSound = true,
	editPlaces = {},
	rares = {},              -- [npcID] = { name, level, elite, display }: rares met before
}

ns.CHAR_DEFAULTS = {
	sessions = {},           -- older ones, the newest first
	wanted = {},             -- players who attacked us, the latest first (Wanted.lua)
	fights = {},             -- the fights that hurt us, the latest first (Recap.lua)
}

-- What was gathered, in the order it is shown
ns.KINDS = { "herb", "ore", "leather", "fish", "cloth", "reagent" }
ns.KIND_NAME = {
	herb = { "Bitki", "Herb" }, ore = { "Maden", "Ore and stone" }, leather = { "Deri", "Leather" },
	fish = { "Balık", "Fish" }, cloth = { "Kumaş", "Cloth" }, reagent = { "Reagent", "Reagent" },
}

-- Classic Era files most trade goods under one subclass, so the common ones are told apart by number
local function set(kind, ...)
	for i = 1, select("#", ...) do ns.ITEM_KIND[select(i, ...)] = kind end
end
ns.ITEM_KIND = {}
set("herb", 765, 785, 2447, 2449, 2450, 2452, 2453, 3355, 3356, 3357, 3358, 3369, 3818, 3819, 3820, 3821, 4625, 8153, 8831,
	8836, 8838, 8839, 8845, 8846, 13463, 13464, 13465, 13466, 13467, 13468, 19726)
set("ore", 2770, 2771, 2772, 2775, 2776, 3858, 7911, 10620, 11370, 18562, -- ore
	2835, 2836, 2838, 7912, 12365, -- stone
	774, 818, 1206, 1210, 1529, 1705, 3864, 7909, 7910, 12361, 12363, 12364, 12799, 12800) -- gems
set("leather", 783, 2318, 2319, 2934, 4232, 4234, 4235, 4304, 5082, 5784, 5785, 6470, 6471, 7286, 7287, 7392, 8154, 8165, 8167,
	8169, 8170, 8171, 15408, 15412, 15414, 15415, 15416, 15417, 15419, 17012, 20381)
set("cloth", 2589, 2592, 4306, 4338, 14047, 14256)
set("fish", 4603, 6289, 6291, 6303, 6308, 6317, 6358, 6359, 6361, 6362, 6522, 8365, 13422, 13754, 13755, 13756, 13757, 13758,
	13759, 13760, 13888, 13889, 13893)
set("reagent", 7067, 7068, 7069, 7070, 7075, 7076, 7077, 7078, 7079, 7080, 7081, 7082, 7972, 10286, 12803, 12808)
