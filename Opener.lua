local _, ns = ...

--[[
    How opening works

    Nothing is queued. Each step walks the bags for the first item set to Open
    and uses it, then waits for the game to answer with a loot window before the
    next one. Walking ~100 slots is cheap, and it means no stale queue entries
    when items move, stack or get sold.

    Steps run only while there is work:
      * bag, combat, group, equipment and loot events request a step;
      * a step that opens something schedules the next one;
      * a "busy" hold (casting, a vendor/mail/bank window, the loot window, an
        item on the cursor...) has no reliable end event, so it re-checks once a
        second, and only while something is waiting to be opened;
      * every other hold (off, instance, group, fishing pole, bag space, combat)
        stops until the event that lifts it.
]]

local C_Container, C_Item, GetTime = C_Container, C_Item, GetTime

local STEP_INTERVAL = 0.25 -- seconds between opens
local BUSY_RECHECK = 1 -- seconds between checks while the player is busy
local ANSWER_TIMEOUT = 1.5 -- seconds an open waits for its loot window
local REFUSAL_LIMIT = 3 -- unanswered opens before an item is skipped until level-up or reload
local WORLD_LOAD_DELAY = 3 -- seconds after a loading screen before the first step

local stepScheduled = false
local pendingItem, pendingAt = nil, 0 -- the open still waiting for its loot window
local refusals, skipped = {}, {} -- [itemID] = count / true
local bagsFullAt = nil -- free-slot count when an open hit "Inventory is full"
local pauseAnnounced = false
local seenIgnored, ignoredSeeded = {}, false

--------------------------------------------------------------------------------
-- Player state
--------------------------------------------------------------------------------

function ns.CountFreeSlots()
	local free = 0
	for bag = 0, NUM_BAG_SLOTS do
		local slots, family = C_Container.GetContainerNumFreeSlots(bag)
		-- Profession bags (quivers, soul and herb bags) can't hold container loot.
		if slots and (family == nil or family == 0) then
			free = free + slots
		end
	end
	return free
end

local function IsFishingPoleEquipped()
	local link = GetInventoryItemLink("player", INVSLOT_MAINHAND or 16)
	if not link then
		return false
	end
	local _, _, _, _, _, classID, subclassID = C_Item.GetItemInfoInstant(link)
	return classID == Enum.ItemClass.Weapon and subclassID == Enum.ItemWeaponSubclass.Fishingpole
end

-- On WoW Forever aura and cast reads can be "secret" values that error when
-- compared; when the game says they would be, treat the player as busy.
local function SecretAuras()
	return C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()
end

local function SecretCasting()
	return C_Secrets
		and C_Secrets.ShouldUnitSpellCastingBeSecret
		and C_Secrets.ShouldUnitSpellCastingBeSecret("player")
end

local SHADOWMELD = 20580

local function IsHidden()
	if IsStealthed() then
		return true
	end
	if SecretAuras() then
		return true
	end
	return C_UnitAuras.GetPlayerAuraBySpellID and C_UnitAuras.GetPlayerAuraBySpellID(SHADOWMELD) ~= nil
end

local function IsCasting()
	return SecretCasting() or UnitCastingInfo("player") ~= nil or UnitChannelInfo("player") ~= nil
end

-- Using an item while one of these is open would sell, mail, bank or trade it.
local INTERACTION_FRAMES = {
	"MerchantFrame",
	"MailFrame",
	"TradeFrame",
	"BankFrame",
	"GuildBankFrame",
	"AuctionFrame",
	"AuctionHouseFrame",
	"GossipFrame",
	"QuestFrame",
	"LootFrame",
}

local function IsInteracting()
	for _, name in ipairs(INTERACTION_FRAMES) do
		local frame = _G[name]
		if frame and frame:IsShown() then
			return true
		end
	end
	return false
end

-- Things the player is in the middle of that no event reliably reports the end of.
local function IsBusy()
	if IsCasting() or IsInteracting() or IsHidden() or CursorHasItem() then
		return true
	end
	if StaticPopup1 and StaticPopup1:IsShown() then
		return true
	end
	-- Don't shuffle bags under an item the player is reading.
	if GameTooltip:IsShown() and GameTooltip:GetItem() then
		return true
	end
	return false
end

-- Why opening is on hold, or nil. The second value is true for a "busy" hold
-- that has to be polled; the third is true when the hold is about bag space,
-- the only kind worth a chat message (combat or a vendor visit would spam it).
function ns.GetHoldReason()
	local db = ns.db
	if not db.enabled then
		return "Auto-opening is off", false
	end
	if db.outsideInstancesOnly and IsInInstance() then
		return "In a dungeon or raid", false
	end
	if db.soloOnly and IsInGroup() then
		return "In a group", false
	end
	if not db.openWithFishingPole and IsFishingPoleEquipped() then
		return "Fishing pole equipped", false
	end
	local free = ns.CountFreeSlots()
	if free < db.minFreeSlots then
		return ("Fewer than %d free bag slots"):format(db.minFreeSlots), false, true
	end
	if bagsFullAt then
		if free > bagsFullAt then
			bagsFullAt = nil
		else
			return "Bags are full", false, true
		end
	end
	if UnitAffectingCombat("player") then
		return "In combat", false
	end
	if IsBusy() then
		return "Busy", true
	end
	return nil
end

--------------------------------------------------------------------------------
-- Bag reads
--------------------------------------------------------------------------------

local function TooltipHasLine(bag, slot, text)
	local data = C_TooltipInfo and C_TooltipInfo.GetBagItem(bag, slot)
	if not data or not data.lines then
		return false
	end
	for _, line in ipairs(data.lines) do
		if line.leftText == text then
			return true
		end
	end
	return false
end

function ns.IsOpenableInBag(bag, slot)
	return TooltipHasLine(bag, slot, ITEM_OPENABLE)
end

local function IsStillLocked(bag, slot, itemID)
	-- Only shipped lockboxes and player-added items can be locked; the rest skip
	-- the tooltip read.
	if not ns.LOCKED[itemID] and not ns.IsUserAdded(itemID) then
		return false
	end
	return TooltipHasLine(bag, slot, LOCKED)
end

local function MeetsLevel(itemID, level)
	local required = select(5, C_Item.GetItemInfo(itemID)) or ns.REQUIRED_LEVEL[itemID]
	return not required or required <= level
end

--------------------------------------------------------------------------------
-- Other players' lockboxes
--------------------------------------------------------------------------------

--[[
    Rogues get lockboxes mailed or traded to them to pick for their owners. A
    lockbox that arrives *still locked* through the mailbox, a trade or the guild
    bank is someone else's: it's remembered by its item GUID (which survives bag
    sorting and relogs) and never opened automatically, even once picked. A box
    that arrives already unlocked (the owner getting it back from the rogue)
    opens as usual, and so do boxes the player looted themselves.

    Items can land a moment after the window closes (a finished trade), so
    "receiving" lasts RECEIVE_GRACE seconds past the close.
]]
local RECEIVING_FRAMES = { "MailFrame", "TradeFrame", "GuildBankFrame" }
local RECEIVE_GRACE = 5
local RECEIVED_KEEP_SECONDS = 60 * 24 * 60 * 60 -- forget a box unseen for 60 days
local receivingUntil = 0
local knownLockboxes, lockboxesSeeded = {}, false
local toldSealed = {}

local function IsReceiving()
	if GetTime() < receivingUntil then
		return true
	end
	for _, name in ipairs(RECEIVING_FRAMES) do
		local frame = _G[name]
		if frame and frame:IsShown() then
			return true
		end
	end
	return false
end

local function SlotGUID(bag, slot)
	local location = ItemLocation:CreateFromBagAndSlot(bag, slot)
	return location and location:IsValid() and C_Item.GetItemGUID(location) or nil
end

-- Learns where each lockbox came from the first time it's seen. Returns the
-- box's GUID when it's another player's and should stay sealed.
local function OthersLockboxGUID(bag, slot, itemID)
	if not ns.LOCKED[itemID] and not ns.IsUserAdded(itemID) then
		return nil
	end
	local guid = SlotGUID(bag, slot)
	if not guid then
		return nil
	end
	local received = ns.db.receivedLockboxes
	if not knownLockboxes[guid] then
		knownLockboxes[guid] = true
		-- The first scan of a session only learns what's already there.
		if lockboxesSeeded and not received[guid] and IsReceiving() and TooltipHasLine(bag, slot, LOCKED) then
			received[guid] = time()
		end
	end
	if not received[guid] then
		return nil
	end
	received[guid] = time() -- last seen, for pruning
	return ns.db.sealReceivedLockboxes and guid or nil
end

ns.OnDBReady(function()
	local cutoff = time() - RECEIVED_KEEP_SECONDS
	for guid, seen in pairs(ns.db.receivedLockboxes) do
		if seen < cutoff then
			ns.db.receivedLockboxes[guid] = nil
		end
	end
end)

for _, event in ipairs({ "MAIL_CLOSED", "TRADE_CLOSED", "GUILDBANKFRAME_CLOSED" }) do
	ns.On(event, function()
		receivingUntil = GetTime() + RECEIVE_GRACE
	end)
end

-- Walks the bags once. Returns the first item to open (bag, slot, itemID) and
-- how many are waiting; also tells the player about newly looted ignored items.
local function ScanBags()
	local level = UnitLevel("player")
	local firstBag, firstSlot, firstID
	local waiting = 0
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			local action = itemID and ns.GetAction(itemID)
			local othersGUID = action == ns.OPEN and OthersLockboxGUID(bag, slot, itemID)
			if othersGUID then
				-- Say so once, when it's unlocked and would otherwise have opened.
				if not toldSealed[othersGUID] and ns.db.enabled and not IsStillLocked(bag, slot, itemID) then
					toldSealed[othersGUID] = true
					ns.Print(
						"%s came from another player, so it stays sealed. Open it yourself if it's yours to open.",
						C_Container.GetContainerItemLink(bag, slot) or ns.ItemLink(itemID)
					)
				end
			elseif action == ns.OPEN then
				if not skipped[itemID] and MeetsLevel(itemID, level) and not IsStillLocked(bag, slot, itemID) then
					local count = C_Container.GetContainerItemInfo(bag, slot)
					waiting = waiting + (count and count.stackCount or 1)
					if not firstBag then
						firstBag, firstSlot, firstID = bag, slot, itemID
					end
				end
			elseif action == ns.IGNORE and not seenIgnored[itemID] then
				seenIgnored[itemID] = true
				-- The first scan of a session only learns what's already there.
				if ignoredSeeded and ns.db.enabled and ns.db.ignoreNotices then
					ns.Print("%s is on Ignore, so it stays sealed.", C_Container.GetContainerItemLink(bag, slot) or ns.ItemLink(itemID))
				end
			end
		end
	end
	ignoredSeeded = true
	lockboxesSeeded = true
	return firstBag, firstSlot, firstID, waiting
end

ns.waiting = 0

--------------------------------------------------------------------------------
-- Steps
--------------------------------------------------------------------------------

local Step

local function Schedule(delay)
	if stepScheduled then
		return
	end
	stepScheduled = true
	C_Timer.After(delay, Step)
end

-- Ask for a step soon; repeated calls in a burst of events collapse into one.
function ns.RequestScan(delay)
	if ns.db then
		Schedule(delay or 0.2)
	end
end

local function AnnouncePause(reason)
	if pauseAnnounced or not ns.db.statusMessages then
		return
	end
	pauseAnnounced = true
	ns.Print("Paused with %d to open: %s.", ns.waiting, reason:lower())
end

local function AnnounceResume()
	if pauseAnnounced then
		pauseAnnounced = false
		if ns.db.statusMessages then
			ns.Print("Resumed.")
		end
	end
end

-- An open that got no loot window in time counts as refused (a holiday item out
-- of season, an unmet requirement no API reports...). Enough refusals in a row
-- and the item is left alone until the next level-up or reload.
local function CheckPendingOpen()
	if not pendingItem then
		return true
	end
	if GetTime() - pendingAt < ANSWER_TIMEOUT then
		return false
	end
	local count = (refusals[pendingItem] or 0) + 1
	refusals[pendingItem] = count
	if count >= REFUSAL_LIMIT then
		skipped[pendingItem] = true
	end
	pendingItem = nil
	return true
end

Step = function()
	stepScheduled = false
	local bag, slot, itemID, waiting = ScanBags()
	ns.waiting = waiting
	ns.UpdateBroker()

	local reason, busy, space = ns.GetHoldReason()
	if reason then
		if pendingItem then
			pendingAt = GetTime() -- a cast or loot window isn't a refusal
		end
		if waiting > 0 then
			if busy then
				Schedule(BUSY_RECHECK)
			elseif space then
				AnnouncePause(reason)
			end
		end
		return
	end

	if not CheckPendingOpen() then
		Schedule(STEP_INTERVAL)
		return
	end
	if not bag then
		return
	end

	AnnounceResume()
	pendingItem, pendingAt = itemID, GetTime()
	C_Container.UseContainerItem(bag, slot)
	Schedule(STEP_INTERVAL)
end

--------------------------------------------------------------------------------
-- Events
--------------------------------------------------------------------------------

local function Rescan()
	ns.RequestScan()
end

for _, event in ipairs({
	"BAG_UPDATE_DELAYED",
	"PLAYER_REGEN_ENABLED",
	"LOOT_CLOSED",
	"GROUP_ROSTER_UPDATE",
	"PLAYER_EQUIPMENT_CHANGED",
	"UPDATE_STEALTH",
}) do
	ns.On(event, Rescan)
end

ns.On("PLAYER_ENTERING_WORLD", function()
	ns.RequestScan(WORLD_LOAD_DELAY)
end)

-- The loot window answers the last open: the game accepted it.
ns.On("LOOT_OPENED", function()
	if pendingItem then
		refusals[pendingItem] = nil
		pendingItem = nil
	end
end)

-- A new level can lift a level requirement, so skipped items get another try.
ns.On("PLAYER_LEVEL_UP", function()
	wipe(refusals)
	wipe(skipped)
	ns.RequestScan(1)
end)

ns.On("UI_ERROR_MESSAGE", function(errorType, message)
	local full = (LE_GAME_ERR_INV_FULL and errorType == LE_GAME_ERR_INV_FULL) or message == ERR_INV_FULL
	if full and ns.db.enabled and pendingItem and not bagsFullAt then
		bagsFullAt = ns.CountFreeSlots()
		if ns.db.statusMessages then
			ns.Print("Bags are full. Opening resumes once a slot frees up.")
			pauseAnnounced = true
		end
	end
end)
