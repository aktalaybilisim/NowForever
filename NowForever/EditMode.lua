local ADDON, ns = ...
local L, T = ns.L, ns.T

-- The game's Edit Mode (through LibEditMode in libs\LibEditMode, its own license) for the window that stays on the screen:
-- a box with its name, a place for each Edit Mode layout, the magnets of Snap.lua, "when to show" and a size. Without Edit
-- Mode, or if the library fails, the window still works and is dragged by its title.
local EditMode = {}
ns.EditMode = EditMode

local FIRST = { "TOPRIGHT", -220, -300 } -- under Dungeon Book Forever's run window
local WHEN = {
	{ "always", "Her zaman", "Always" },
	{ "outside", "Zindan ve baskın dışında", "Outside dungeons and raids" },
}

local lem             -- the library, once the box is in Edit Mode
local editing, fighting, waiting = false, false, false
local opened = false  -- the player opened it where it hides: it stays until it would show by itself again
local default = { point = FIRST[1], x = FIRST[2], y = FIRST[3] }
local whenSetting, combatSetting, sizeSetting, button

local function window() return NowForeverHud end

function EditMode.isEditing() return editing end

-- ---------------------------------------------------------------------------------------------
-- Places: { point, relativePoint, x, y } in UIParent's units, whatever the window's size. db.hudPoint is for a layout
-- without a place of its own, and for a client without Edit Mode.

local function layoutName()
	return lem and lem.GetActiveLayoutName and ns.ask(lem.GetActiveLayoutName, lem) or nil
end

local function scale() return math.max(0.5, math.min(1.5, tonumber(ns.db.hudScale) or 1)) end

local function place()
	local f, s = window(), scale()
	f:SetScale(s)
	default.x, default.y = FIRST[2] / s, FIRST[3] / s
	local layout = layoutName()
	local p = layout and ns.db.editPlaces[layout] or ns.db.hudPoint or { FIRST[1], FIRST[1], FIRST[2], FIRST[3] }
	f:ClearAllPoints()
	f:SetPoint(p[1], UIParent, p[2], p[3] / s, p[4] / s)
end
EditMode.place = place

-- Keeps where the window is now, hung by its top: it grows downwards
function EditMode.saveWhereItIs()
	local f = window()
	local s = f:GetScale()
	local l, r, t = f:GetLeft(), f:GetRight(), f:GetTop()
	if not (l and r and t) then return end
	l, r, t = l * s, r * s, t * s
	local w, h = UIParent:GetSize()
	local mid = (l + r) / 2 - w / 2
	local point, x = "TOP", mid
	if l < w - r and l < math.abs(mid) then point, x = "TOPLEFT", l
	elseif w - r < math.abs(mid) then point, x = "TOPRIGHT", r - w end
	local p, layout = { point, point, x, t - h }, layoutName()
	if layout then ns.db.editPlaces[layout] = p end
	if not layout or not ns.db.hudPoint then ns.db.hudPoint = p end
	place()
end

function EditMode.reset()
	ns.db.editPlaces, ns.db.hudPoint = {}, nil
	place()
end

-- ---------------------------------------------------------------------------------------------
-- When to show

-- Dungeon Book Forever shows a window of its own for the run
local function hides()
	local db, dungeon = ns.db, ns.Core.inDungeon()
	return (db.hideInCombat and fighting) or (dungeon and db.hudWhen == "outside")
		or (dungeon and db.hideInDungeon and ns.Core.dungeonBookLoaded()) or false
end

function EditMode.updateShown()
	local hide = not editing and hides()
	opened = opened and hide
	window()._holder:SetShown(not hide or opened)
end

-- The player opened or closed the window himself
function EditMode.setOpened(on)
	opened = on and hides()
	EditMode.updateShown()
end

-- ---------------------------------------------------------------------------------------------
-- Edit Mode

-- The dialog reads the window again: not while the mouse is down, or the slider is built anew under the player's hand
local function refreshDialog()
	if waiting then return end
	waiting = true
	local function try()
		if IsMouseButtonDown and IsMouseButtonDown("LeftButton") then return C_Timer.After(0.1, try) end
		waiting = false
		pcall(lem.RefreshFrameSettings, lem, window())
	end
	C_Timer.After(0, try)
end

function EditMode.refreshTexts()
	if not lem then return end
	window().editModeName = ns.TITLE
	whenSetting.name = T(L("Ne zaman görünsün", "When to show"))
	whenSetting.desc = T(L("Açık pencere yalnız bu zamanlarda görünür. Düzen Modu'nda her zaman görünür.",
		"The open window shows only at these times. In Edit Mode it always shows."))
	combatSetting.name = T(L("Savaşta gizle", "Hide in combat"))
	for i, w in ipairs(WHEN) do whenSetting.values[i] = { text = T(L(w[2], w[3])), value = w[1] } end
	sizeSetting.name = T(L("Boyut", "Size"))
	button.text = T(L("Now Forever ayarları", "Now Forever settings"))
end

local function setEditing(on)
	editing = on
	ns.UI.setPreview(on)
	EditMode.updateShown()
end

local function tenths(v) return math.floor((tonumber(v) or 0) * 10 + 0.5) / 10 end

local function hook()
	local lib, f = ns.LibEditMode, window()
	if not (lib and lib.AddFrame and lib.SettingType and EditModeManagerFrame and ns.Snap) then return end
	lem = lib
	whenSetting = {
		kind = lem.SettingType.Dropdown, default = "always", values = {},
		get = function() return ns.db.hudWhen end,
		set = function(_, v)
			ns.db.hudWhen = v
			EditMode.updateShown()
		end,
	}
	combatSetting = {
		kind = lem.SettingType.Checkbox, default = false,
		get = function() return ns.db.hideInCombat end,
		set = function(_, v)
			ns.db.hideInCombat = v == true
			ns.UI.refreshSettings()
		end,
	}
	sizeSetting = {
		kind = lem.SettingType.Slider, default = 100, minValue = 50, maxValue = 150, valueStep = 5,
		formatter = function(v)
			v = math.floor((tonumber(v) or 0) + 0.5)
			return L("%" .. v, v .. "%")
		end,
		get = function() return math.floor(scale() * 100 + 0.5) end,
		set = function(_, v)
			ns.db.hudScale = (tonumber(v) or 100) / 100
			place()
			refreshDialog()
		end,
	}
	button = { click = function() ns.UI.openWindow("settings") end }
	EditMode.refreshTexts()
	lem:AddFrame(f, EditMode.saveWhereItIs, default)
	ns.Snap.attach(lem, f)
	lem:AddFrameSettings(f, { whenSetting, combatSetting, sizeSetting })
	lem:AddFrameSettingsButtons(f, { button })
	lem:RegisterCallback("enter", function() setEditing(true) end)
	lem:RegisterCallback("exit", function() setEditing(false) end)
	lem:RegisterCallback("layout", place)
	lem:RegisterCallback("create", function(name, _, source)
		local all = ns.db.editPlaces
		local from = all[source or layoutName() or ""]
		if type(name) ~= "string" or all[name] or not from then return end -- (the library can name an old layout here)
		all[name] = { from[1], from[2], from[3], from[4] }
	end)
	lem:RegisterCallback("rename", function(old, new)
		local all = ns.db.editPlaces
		all[new], all[old] = all[old], nil
	end)
	lem:RegisterCallback("delete", function(name) ns.db.editPlaces[name] = nil end)
	-- The library looks at the number of the layout in use only: a new one may take the number of the last one
	EventRegistry:RegisterFrameEventAndCallback("EDIT_MODE_LAYOUTS_UPDATED", function() C_Timer.After(0, place) end, EditMode)
	-- A number typed in its X or Y box in a fight moves the window but is not saved: back to its place
	hooksecurefunc(lem.internal, "MoveParentToPoint", function(_, box)
		if InCombatLockdown() and box.parent == f then place() end
	end)
	-- Its X and Y boxes show raw numbers (-3.0517578125e-05)
	if lem.internal.dialog and lem.internal.dialog.Coords then
		hooksecurefunc(lem.internal.dialog.Coords, "Update", function(coords)
			for _, box in ipairs({ coords.XEditBox, coords.YEditBox }) do
				box.value = tenths(box.value)
				box:SetText(box.value)
			end
		end)
	end
end

-- At login, after the window is built
function EditMode.init()
	fighting = InCombatLockdown() == true
	local ok, err = pcall(hook)
	if not ok then
		lem = nil
		ns.Print("Error (Edit Mode): " .. tostring(err))
	end
	place()
	EditMode.updateShown()
	ns.on("PLAYER_REGEN_DISABLED", function()
		fighting = true
		EditMode.updateShown()
	end)
	ns.on("PLAYER_REGEN_ENABLED", function()
		fighting = false
		EditMode.updateShown()
	end)
	ns.on("PLAYER_ENTERING_WORLD", EditMode.updateShown)
	ns.on("ZONE_CHANGED_NEW_AREA", EditMode.updateShown)
end
