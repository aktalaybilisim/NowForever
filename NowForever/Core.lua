local ADDON, ns = ...
local L, T = ns.L, ns.T

local Core = {}
ns.Core = Core

function ns.Print(msg)
	local chat = DEFAULT_CHAT_FRAME
	if chat then chat:AddMessage("|cffffd200" .. ns.TITLE .. ":|r " .. T(tostring(msg))) end
end

-- One frame for all events. An error is said in the chat, where a screenshot shows it. An event with a hidden value
-- is dropped, for nothing may be done with it, unless its handler asked for it as it is (`raw`).
local frame = CreateFrame("Frame")
local handlers, raws = {}, {}
frame:SetScript("OnEvent", function(_, event, ...)
	for i = 1, raws[event] and 0 or select("#", ...) do
		if ns.isSecret((select(i, ...))) then return end
	end
	for _, fn in ipairs(handlers[event] or {}) do
		local ok, err = pcall(fn, ...)
		if not ok then ns.Print("Error (" .. event .. "): " .. tostring(err)) end
	end
end)

-- `unit`: only for that unit; `raw`: also with hidden values in it
function ns.on(event, fn, unit, raw)
	if not handlers[event] then
		local ok
		if unit and frame.RegisterUnitEvent then ok = pcall(frame.RegisterUnitEvent, frame, event, unit)
		else ok = pcall(frame.RegisterEvent, frame, event) end
		if not ok then return end -- a client without it
		handlers[event] = {}
	end
	raws[event] = raw
	table.insert(handlers[event], fn)
end

local function copyDefaults(to, from)
	for k, v in pairs(from) do
		if type(v) == "table" then
			if type(to[k]) ~= "table" then to[k] = {} end
			copyDefaults(to[k], v)
		elseif to[k] == nil then
			to[k] = v
		end
	end
end

function Core.applyLanguage()
	local db = ns.db
	if db.lang ~= "tr" and db.lang ~= "en" then db.lang = nil end
	ns.lang = db.lang or ((GetLocale and GetLocale() == "trTR") and "tr" or "en")
end

-- "tr", "en" or nil: the game's language
function Core.setLanguage(lang)
	ns.db.lang = lang
	Core.applyLanguage()
	ns.UI.refreshTexts()
end

function Core.dungeonBookLoaded()
	local fn = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
	return ns.ask(fn, "DungeonBookForever") and true or false
end

function Core.inDungeon()
	if type(IsInInstance) ~= "function" then return false end
	local ok, inside, kind = pcall(IsInInstance)
	return ok and inside == true and (kind == "party" or kind == "raid")
end

function Core.setMinimap(on)
	ns.MinimapButton.show(on)
	ns.UI.refreshSettings()
end

-- ---------------------------------------------------------------------------------------------
-- /now

local function help()
	ns.Print(ns.VERSION)
	for _, line in ipairs({
		{ "/now", "pencereyi aç / kapat", "open / close the window" },
		{ "/now sessions", "eski oturumlar", "older sessions" },
		{ "/now wanted", "sana saldıranların listesi", "the list of those who attacked you" },
		{ "/now wanted add", "hedefini listeye ekle", "put your target on that list" },
		{ "/now recap", "bana ne oldu: son savaşlar ve ölümler", "what happened: the last fights and deaths" },
		{ "/now new", "yeni oturum başlat (eskisi listeye girer)", "start a new session (the old one goes to the list)" },
		{ "/now settings", "ayarlar", "settings" },
		{ "/now minimap", "minimap düğmesini göster / gizle", "show / hide the minimap button" },
		{ "/now place", "pencereyi ilk yerine koy", "put the window back in its first place" },
		{ "/now lang en | tr | auto", "dil", "language" },
		{ "/now rare", "oyunun hedefin hakkında ne söylediğini yaz", "print what the game says about your target" },
	}) do ns.Print("|cffffffff" .. line[1] .. "|r  " .. L(line[2], line[3])) end
end

local commands = {
	[""] = function() ns.UI.toggle() end,
	sessions = function() ns.UI.openWindow("sessions") end,
	wanted = function() ns.UI.openWindow("wanted") end,
	recap = function() ns.UI.openWindow("recap") end,
	settings = function() ns.UI.openWindow("settings") end,
	new = function() ns.Tracker.reset() end,
	minimap = function() Core.setMinimap(not ns.db.minimap) end,
	place = function() ns.EditMode.reset() end,
	rare = function() ns.Tracker.report() end,
	help = help,
}
commands.reset = commands.new

local function slash(text)
	local word, rest = (text or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
	if word == "lang" then
		if rest == "tr" or rest == "en" then Core.setLanguage(rest)
		elseif rest == "auto" then Core.setLanguage(nil)
		else help() end
		return
	end
	if word == "wanted" and rest == "add" then return ns.Wanted.add("target") end
	(commands[word] or help)()
end

function NowForever_OnAddonCompartmentClick() ns.UI.toggle() end

ns.on("PLAYER_LOGIN", function()
	NowForeverDB = type(NowForeverDB) == "table" and NowForeverDB or {}
	NowForeverCharDB = type(NowForeverCharDB) == "table" and NowForeverCharDB or {}
	ns.db, ns.charDb = NowForeverDB, NowForeverCharDB
	copyDefaults(ns.db, ns.DEFAULTS)
	copyDefaults(ns.charDb, ns.CHAR_DEFAULTS)
	Core.applyLanguage()
	SLASH_NOWFOREVER1, SLASH_NOWFOREVER2 = "/now", "/nowforever"
	SlashCmdList.NOWFOREVER = slash
	ns.Parser.build(_G)
	ns.Tracker.init()
	ns.Wanted.init()
	ns.Alert.init()
	ns.Recap.init()
	ns.UI.init()
	ns.EditMode.init()
	ns.MinimapButton.build({
		name = "NowForeverMinimapButton", title = ns.TITLE, icon = ns.LOGO, db = ns.db, angle = ns.DEFAULTS.minimapAngle,
		slash = "/now minimap", open = ns.UI.toggle, changed = ns.UI.refreshSettings,
		right = function() ns.UI.toggleWindow("sessions") end, rightText = { "eski oturumlar", "older sessions" },
	})
end)
