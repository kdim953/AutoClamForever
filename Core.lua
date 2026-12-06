local ADDON, ns = ...

ns.NAME = "AutoClam Forever"
ns.VERSION = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?"
ns.ICON = "Interface\\Icons\\INV_Misc_Shell_03"

ns.OPEN = "OPEN"
ns.IGNORE = "IGNORE"
local REMOVED = "REMOVED"

-- Account-wide settings. Only the player's changes to the Openables List are
-- saved (in `actions`), so new or corrected data in a later release reaches
-- every item the player never touched.
local DEFAULTS = {
	enabled = true,
	minFreeSlots = 4,
	outsideInstancesOnly = false,
	soloOnly = false,
	openWithFishingPole = false,
	sealReceivedLockboxes = true,
	receivedLockboxes = {}, -- [itemGUID] = last seen (time()); lockboxes that arrived locked from another player
	statusMessages = true,
	ignoreNotices = true,
	autoLootWarning = true,
	theme = "BLIZZARD", -- "BLIZZARD" | "EUI"
	minimap = { hide = false },
	actions = {}, -- [itemID] = "OPEN" | "IGNORE" | "REMOVED"
}
ns.DEFAULTS = DEFAULTS
ns.MIN_FREE_SLOTS_MAX = 20

--------------------------------------------------------------------------------
-- Chat
--------------------------------------------------------------------------------

local PREFIX = "|cff4fc3f7AutoClam|r: "

function ns.Print(fmt, ...)
	local msg = select("#", ...) > 0 and fmt:format(...) or fmt
	DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
end

function ns.ItemLink(itemID)
	local _, link = C_Item.GetItemInfo(itemID)
	return link or ("item " .. itemID)
end

--------------------------------------------------------------------------------
-- Saved variables
--------------------------------------------------------------------------------

local function ApplyDefaults(db, defaults)
	for key, value in pairs(defaults) do
		if db[key] == nil then
			db[key] = type(value) == "table" and CopyTable(value) or value
		elseif type(value) == "table" and type(db[key]) == "table" then
			ApplyDefaults(db[key], value)
		end
	end
end

local function LoadDB()
	AUTOCLAMFOREVER_DB = AUTOCLAMFOREVER_DB or {}
	ApplyDefaults(AUTOCLAMFOREVER_DB, DEFAULTS)
	local db = AUTOCLAMFOREVER_DB
	db.minFreeSlots = math.max(0, math.min(ns.MIN_FREE_SLOTS_MAX, math.floor(tonumber(db.minFreeSlots) or 4)))
	ns.db = db
end

--------------------------------------------------------------------------------
-- Openables List
--------------------------------------------------------------------------------

-- What the shipped data says to do with an item; nil for anything not shipped.
function ns.GetDefaultAction(itemID)
	if not ns.CONTAINERS[itemID] then
		return nil
	end
	return ns.DEFAULT_IGNORE[itemID] and ns.IGNORE or ns.OPEN
end

-- OPEN, IGNORE, or nil when the item isn't on the list (never added, or removed).
function ns.GetAction(itemID)
	local saved = ns.db.actions[itemID]
	if saved == ns.OPEN or saved == ns.IGNORE then
		return saved
	end
	if saved == REMOVED then
		return nil
	end
	return ns.GetDefaultAction(itemID)
end

function ns.IsUserAdded(itemID)
	return ns.CONTAINERS[itemID] == nil
end

local function ListChanged()
	ns.RequestScan()
	if ns.RefreshUI then
		ns.RefreshUI()
	end
end

function ns.SetAction(itemID, action)
	if not ns.GetAction(itemID) or (action ~= ns.OPEN and action ~= ns.IGNORE) then
		return
	end
	-- Store only a departure from the default.
	ns.db.actions[itemID] = action ~= ns.GetDefaultAction(itemID) and action or nil
	ListChanged()
end

-- Using gear or a bag would equip it, so only items without a slot may join.
local function IsEquippable(itemID)
	local equipLoc = select(4, C_Item.GetItemInfoInstant(itemID))
	return equipLoc ~= nil and equipLoc ~= "" and equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE"
end

-- Returns true, or false and a reason to show the player.
function ns.AddItem(itemID)
	itemID = tonumber(itemID)
	if not itemID or not C_Item.DoesItemExistByID(itemID) then
		return false, "That isn't a known item."
	end
	if IsEquippable(itemID) then
		return false, "Gear and bags can't be added: opening them would equip them."
	end
	if ns.GetAction(itemID) then
		return false, "Already on the list."
	end
	-- A removed shipped item returns to its default; anything else joins as Open.
	ns.db.actions[itemID] = ns.GetDefaultAction(itemID) == nil and ns.OPEN or nil
	ListChanged()
	return true
end

function ns.RemoveItem(itemID)
	ns.db.actions[itemID] = ns.CONTAINERS[itemID] and REMOVED or nil
	ListChanged()
end

function ns.RestoreDefaults()
	wipe(ns.db.actions)
	ListChanged()
end

-- Every listed item ID, shipped and player-added.
function ns.GetListedItems()
	local ids = {}
	for itemID in pairs(ns.CONTAINERS) do
		if ns.GetAction(itemID) then
			ids[#ids + 1] = itemID
		end
	end
	for itemID in pairs(ns.db.actions) do
		if ns.IsUserAdded(itemID) and ns.GetAction(itemID) then
			ids[#ids + 1] = itemID
		end
	end
	return ids
end

-- Pulls an item ID out of a number, an item link, or "item:123" text.
function ns.ParseItem(text)
	if type(text) == "number" then
		return text
	end
	if type(text) ~= "string" then
		return nil
	end
	text = strtrim(text)
	return tonumber(text) or tonumber(text:match("item:(%d+)"))
end

--------------------------------------------------------------------------------
-- Auto Loot
--------------------------------------------------------------------------------

function ns.IsAutoLootOn()
	return C_CVar.GetCVarBool("autoLootDefault")
end

local function WarnAboutAutoLoot()
	if ns.db.enabled and ns.db.autoLootWarning and not ns.IsAutoLootOn() then
		ns.Print(
			"|cffff7f3fAuto Loot is off|r, so every container it opens leaves a loot window for you to click. "
				.. "Type |cffffd100/acf autoloot|r to turn it on (or Options > Controls > Auto Loot)."
		)
	end
end

--------------------------------------------------------------------------------
-- Slash commands
--------------------------------------------------------------------------------

local function SetEnabled(value)
	ns.db.enabled = value
	ns.Print("Auto-opening %s.", value and "|cff40ff40on|r" or "|cffff4040off|r")
	if value then
		WarnAboutAutoLoot()
	end
	ListChanged()
end
ns.SetEnabled = SetEnabled

local function AddFromSlash(rest, action)
	local itemID = ns.ParseItem(rest)
	if not itemID then
		ns.Print("Give an item ID or shift-click an item link, e.g. |cffffd100/acf %s 7973|r.", action == ns.IGNORE and "ignore" or "add")
		return
	end
	if not ns.GetAction(itemID) then
		local ok, why = ns.AddItem(itemID)
		if not ok then
			ns.Print(why)
			return
		end
	end
	ns.SetAction(itemID, action)
	ns.Print("%s is set to %s.", ns.ItemLink(itemID), action == ns.IGNORE and "Ignore" or "Open")
end

local function SlashHandler(input)
	local cmd, rest = strtrim(input or ""):match("^(%S*)%s*(.-)$")
	cmd = cmd:lower()
	if cmd == "" or cmd == "options" or cmd == "config" then
		ns.ToggleWindow()
	elseif cmd == "toggle" then
		SetEnabled(not ns.db.enabled)
	elseif cmd == "on" then
		SetEnabled(true)
	elseif cmd == "off" then
		SetEnabled(false)
	elseif cmd == "autoloot" then
		C_CVar.SetCVar("autoLootDefault", "1")
		ns.Print("Auto Loot turned on.")
	elseif cmd == "add" then
		AddFromSlash(rest, ns.OPEN)
	elseif cmd == "ignore" then
		AddFromSlash(rest, ns.IGNORE)
	else
		ns.Print("Commands:")
		ns.Print("  |cffffd100/acf|r  open the options window")
		ns.Print("  |cffffd100/acf toggle|r, |cffffd100on|r, |cffffd100off|r  switch auto-opening")
		ns.Print("  |cffffd100/acf add <item>|r, |cffffd100/acf ignore <item>|r  set an item to Open or Ignore")
		ns.Print("  |cffffd100/acf autoloot|r  turn on the game's Auto Loot")
	end
end

SLASH_AUTOCLAMFOREVER1 = "/acf"
SLASH_AUTOCLAMFOREVER2 = "/autoclam"
SlashCmdList.AUTOCLAMFOREVER = SlashHandler

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

-- Modules add handlers with ns.On(event, fn); several modules may share one event.
local handlers = {}
local eventFrame = CreateFrame("Frame")

function ns.On(event, fn)
	if not handlers[event] then
		handlers[event] = {}
		eventFrame:RegisterEvent(event)
	end
	table.insert(handlers[event], fn)
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
	for _, fn in ipairs(handlers[event]) do
		fn(...)
	end
end)

eventFrame:RegisterEvent("ADDON_LOADED")
handlers.ADDON_LOADED = {
	function(name)
		if name ~= ADDON then
			return
		end
		LoadDB()
		for _, fn in ipairs(ns.loadCallbacks or {}) do
			fn()
		end
	end,
}

function ns.OnDBReady(fn)
	ns.loadCallbacks = ns.loadCallbacks or {}
	table.insert(ns.loadCallbacks, fn)
end

ns.On("PLAYER_LOGIN", function()
	C_Timer.After(6, WarnAboutAutoLoot)
end)
