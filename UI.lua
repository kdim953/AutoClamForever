local ADDON, ns = ...

--[[
    One window, two tabs. Every widget is a stock Blizzard template, which is the
    "Blizzard" theme. The "EllesmereUI" theme hands those same widgets to
    EllesmereUI's public skinning API (EllesmereUI/SKINNING_API.md), so the
    window follows the player's live EUI accent, font and background style.
    EUI paints once and can't be undone, so switching back needs a reload.
]]

local WINDOW_WIDTH, WINDOW_HEIGHT = 640, 580
local ROW_HEIGHT = 26

local window, statusText
local generalControls = {}
local list = { rows = {}, filter = "ALL" }
local picker

--------------------------------------------------------------------------------
-- Theme
--------------------------------------------------------------------------------

local skin -- EllesmereUI's skinning facade, once EUI hands it over
local accentHeaders = {}
local accentSliders = {}

if EllesmereUI and EllesmereUI.RegisterSkin then
	EllesmereUI.RegisterSkin(ADDON, function(S)
		skin = S
		if S.OnLooksChanged then
			S.OnLooksChanged(function()
				ns.RecolorHeaders()
			end)
		end
	end)
end

function ns.IsEUIAvailable()
	return EllesmereUI ~= nil and EllesmereUI.RegisterSkin ~= nil
end

local function UseEUI()
	return skin ~= nil and ns.db.theme == "EUI" and (not skin.IsEnabled or skin.IsEnabled())
end

local Theme = {}

function Theme.Font(fontString)
	if fontString and UseEUI() then
		skin.Font(fontString)
	end
end

function Theme.Button(button)
	if UseEUI() then
		skin.Button(button)
		if skin.StateButtonLabel then
			skin.StateButtonLabel(button)
		end
		Theme.Font(button:GetFontString())
	end
end

function Theme.Check(check)
	if UseEUI() then
		skin.Checkbox(check)
	end
end

-- Call after the box is anchored, so EUI's padding lands where it should.
function Theme.EditBox(box)
	if UseEUI() then
		skin.EditBox(box, { padInput = true })
		Theme.Font(box)
	end
end

function ns.RecolorHeaders()
	for _, header in ipairs(accentHeaders) do
		if UseEUI() and skin.GetAccentColor then
			header:SetTextColor(skin.GetAccentColor())
		else
			header:SetTextColor(NORMAL_FONT_COLOR:GetRGB())
		end
	end
	for _, slider in ipairs(accentSliders) do
		slider.Recolor()
	end
end

--------------------------------------------------------------------------------
-- Widget helpers
--------------------------------------------------------------------------------

local function ShowTextTooltip(owner, title, text)
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(title, 1, 1, 1)
	if text then
		GameTooltip:AddLine(text, nil, nil, nil, true)
	end
	GameTooltip:Show()
end

local function AddTooltip(frame, title, text)
	frame:HookScript("OnEnter", function(self)
		ShowTextTooltip(self, title, type(text) == "function" and text() or text)
	end)
	frame:HookScript("OnLeave", GameTooltip_Hide)
end

local function Text(parent, font, text)
	local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlight")
	fs:SetJustifyH("LEFT")
	if text then
		fs:SetText(text)
	end
	Theme.Font(fs)
	return fs
end

local function Header(parent, text)
	local fs = Text(parent, "GameFontNormalLarge", text)
	accentHeaders[#accentHeaders + 1] = fs
	return fs
end

local function Button(parent, text, width)
	local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	button:SetSize(width or 100, 22)
	button:SetText(text)
	Theme.Button(button)
	-- Pin the label to the button: a re-fonted label otherwise keeps the width
	-- it measured with the old font and wraps ("Ope / n").
	local label = button:GetFontString()
	label:ClearAllPoints()
	label:SetPoint("LEFT", 2, 0)
	label:SetPoint("RIGHT", -2, 0)
	label:SetWordWrap(false)
	return button
end

-- A horizontal 0..max slider with its value beside it. Blizzard theme: the
-- stock settings slider. EllesmereUI theme: EUI's slider look (thin track,
-- accent fill, round accent thumb, an editable value box), drawn here because
-- the skinning API has no slider primitive.
local function Slider(parent, minValue, maxValue, get, set)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(250, 22)

	if not UseEUI() then
		local slider = CreateFrame("Frame", nil, holder, "MinimalSliderWithSteppersTemplate")
		slider:SetAllPoints()
		local right = MinimalSliderWithSteppersMixin.Label.Right
		slider:Init(get(), minValue, maxValue, maxValue - minValue, {
			[right] = CreateMinimalSliderFormatter(right, function(value)
				return WHITE_FONT_COLOR:WrapTextInColorCode(tostring(math.floor(value + 0.5)))
			end),
		})
		slider:RegisterCallback(MinimalSliderWithSteppersMixin.Event.OnValueChanged, function(_, value)
			value = math.floor(value + 0.5)
			if value ~= get() then
				set(value)
			end
		end, holder)
		holder.Refresh = function()
			slider:SetValue(get())
		end
		holder.hitFrame = slider.Slider or slider
		return holder
	end

	local slider = CreateFrame("Slider", nil, holder)
	slider:SetOrientation("HORIZONTAL")
	slider:SetPoint("LEFT", 6, 0)
	slider:SetSize(190, 16)
	slider:SetMinMaxValues(minValue, maxValue)
	slider:SetValueStep(1)
	slider:SetObeyStepOnDrag(true)
	slider:EnableMouseWheel(true)

	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetHeight(4)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	track:SetColorTexture(1, 1, 1, 0.12)

	local thumb = slider:CreateTexture(nil, "OVERLAY")
	thumb:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
	thumb:SetSize(12, 12)
	slider:SetThumbTexture(thumb)

	local fill = slider:CreateTexture(nil, "BORDER")
	fill:SetHeight(4)
	fill:SetPoint("LEFT", track, "LEFT")
	fill:SetPoint("RIGHT", thumb, "CENTER")

	local box = CreateFrame("EditBox", nil, holder)
	box:SetSize(36, 20)
	box:SetPoint("LEFT", slider, "RIGHT", 12, 0)
	box:SetAutoFocus(false)
	box:SetNumeric(true)
	box:SetMaxLetters(2)
	box:SetJustifyH("CENTER")
	box:SetFontObject("GameFontHighlight")
	skin.EditBox(box)
	Theme.Font(box)

	slider.Recolor = function()
		local r, g, b = skin.GetAccentColor()
		thumb:SetVertexColor(r, g, b, 1)
		fill:SetColorTexture(r, g, b, 0.8)
	end
	slider.Recolor()
	accentSliders[#accentSliders + 1] = slider

	local updating = false
	slider:SetScript("OnValueChanged", function(_, value)
		value = math.floor(value + 0.5)
		if not box:HasFocus() then
			box:SetText(value)
		end
		if not updating and value ~= get() then
			set(value)
		end
	end)
	slider:SetScript("OnMouseWheel", function(self, delta)
		self:SetValue(self:GetValue() + delta)
	end)
	local function Commit(self)
		local value = math.max(minValue, math.min(maxValue, tonumber(self:GetText()) or get()))
		self:ClearFocus()
		slider:SetValue(value)
		self:SetText(value)
	end
	box:SetScript("OnEnterPressed", Commit)
	box:SetScript("OnEditFocusLost", function(self)
		self:SetText(get())
	end)
	box:SetScript("OnEscapePressed", box.ClearFocus)

	holder.Refresh = function()
		updating = true
		slider:SetValue(get())
		box:SetText(get())
		updating = false
	end
	holder.hitFrame = slider
	return holder
end

-- Themes offered in the dropdown. `available` decides whether it can be picked.
ns.THEMES = {
	{ key = "BLIZZARD", label = "Blizzard" },
	{ key = "EUI", label = "EllesmereUI", available = function() return ns.IsEUIAvailable() end },
}

local function ThemeDropdown(parent)
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	dropdown:SetWidth(180)
	dropdown:SetupMenu(function(_, root)
		for _, theme in ipairs(ns.THEMES) do
			local radio = root:CreateRadio(theme.label, function()
				return ns.db.theme == theme.key
			end, function()
				if ns.db.theme ~= theme.key then
					ns.db.theme = theme.key
					StaticPopup_Show("AUTOCLAMFOREVER_RELOAD")
				end
			end, theme.key)
			if theme.available and not theme.available() then
				radio:SetEnabled(false)
				radio:SetTooltip(function(tooltip)
					GameTooltip_SetTitle(tooltip, theme.label)
					GameTooltip_AddNormalLine(tooltip, "Needs " .. theme.label .. ", which isn't loaded.")
				end)
			end
		end
	end)
	if UseEUI() then
		skin.Dropdown(dropdown)
	end
	dropdown.Refresh = function(self)
		self:GenerateMenu()
	end
	generalControls[#generalControls + 1] = dropdown
	return dropdown
end

local function Checkbox(parent, label, tooltip, get, set)
	local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
	check:SetSize(26, 26)
	local fs = check.Text or check.text
	fs:SetFontObject("GameFontHighlight")
	fs:SetText(label)
	fs:ClearAllPoints()
	fs:SetPoint("LEFT", check, "RIGHT", 4, 1)
	Theme.Font(fs)
	Theme.Check(check)
	check:SetScript("OnClick", function(self)
		set(self:GetChecked() and true or false)
		ns.RefreshUI()
	end)
	check.Refresh = function(self)
		self:SetChecked(get())
	end
	if tooltip then
		AddTooltip(check, label, tooltip)
	end
	generalControls[#generalControls + 1] = check
	return check
end

local function EditBox(parent, width)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(width, 20)
	box:SetAutoFocus(false)
	box:SetScript("OnEscapePressed", box.ClearFocus)
	return box
end

--------------------------------------------------------------------------------
-- Popups
--------------------------------------------------------------------------------

StaticPopupDialogs.AUTOCLAMFOREVER_RELOAD = {
	text = "Reload the UI now to switch the AutoClam Forever theme?",
	button1 = RELOADUI or "Reload UI",
	button2 = LATER or "Later",
	OnAccept = function()
		ReloadUI()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

StaticPopupDialogs.AUTOCLAMFOREVER_RESTORE = {
	text = "Restore the Openables List to its defaults?\n\nItems you added are removed and every Open/Ignore change is undone.",
	button1 = YES,
	button2 = NO,
	OnAccept = function()
		ns.RestoreDefaults()
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

--------------------------------------------------------------------------------
-- General tab
--------------------------------------------------------------------------------

local function BuildGeneral(page)
	local db = ns.db
	local y = -4
	local function Place(widget, x, gap)
		widget:SetPoint("TOPLEFT", page, "TOPLEFT", x or 0, y)
		y = y - (gap or 28)
	end

	Place(Header(page, "Auto-opening"), 4, 24)

	Place(Checkbox(page, "Open containers automatically",
		"Clams, coin purses, crates and unlocked lockboxes set to Open in the Openables List are opened for you.",
		function() return db.enabled end,
		function(v) ns.SetEnabled(v) end), 8)

	-- Minimum free bag slots.
	local slotsRow = CreateFrame("Frame", nil, page)
	slotsRow:SetSize(460, 26)
	Place(slotsRow, 40, 32)
	local label = Text(slotsRow, "GameFontHighlight", "Bag slots to keep free")
	label:SetPoint("LEFT", 0, 0)
	local slider = Slider(slotsRow, 0, ns.MIN_FREE_SLOTS_MAX,
		function() return db.minFreeSlots end,
		function(value)
			db.minFreeSlots = value
			ns.RequestScan()
			ns.RefreshStatus()
		end)
	slider:SetPoint("LEFT", label, "RIGHT", 14, 0)
	generalControls[#generalControls + 1] = slider
	AddTooltip(slider.hitFrame, "Bag slots to keep free",
		"Opening pauses while you have fewer free slots than this, so drops still have room. "
			.. "Profession bags don't count. 0 means never pause.")

	Place(Checkbox(page, "Only outside dungeons and raids",
		"Hold containers until you leave the instance, keeping slots free for drops.",
		function() return db.outsideInstancesOnly end,
		function(v) db.outsideInstancesOnly = v; ns.RequestScan() end), 36)
	Place(Checkbox(page, "Only when not in a group",
		"Hold containers while you're in a party or raid.",
		function() return db.soloOnly end,
		function(v) db.soloOnly = v; ns.RequestScan() end), 36)
	Place(Checkbox(page, "Keep opening with a fishing pole equipped",
		"Off by default, so opening clams doesn't interrupt your fishing. They open once you swap the pole out.",
		function() return db.openWithFishingPole end,
		function(v) db.openWithFishingPole = v; ns.RequestScan() end), 36)
	Place(Checkbox(page, "Leave other players' lockboxes sealed",
		"For rogues picking boxes for others: a lockbox that arrives still locked by mail, trade or from "
			.. "the guild bank is never opened automatically, even after you pick it.\n\n"
			.. "Your own lockboxes still open once picked, and a box that comes back to you already unlocked opens as usual.",
		function() return db.sealReceivedLockboxes end,
		function(v) db.sealReceivedLockboxes = v; ns.RequestScan() end), 36, 40)

	Place(Header(page, "Messages"), 4, 24)
	Place(Checkbox(page, "Say when opening pauses for bag space",
		"A chat line when containers are waiting but your bags are too full, and another when it resumes.",
		function() return db.statusMessages end,
		function(v) db.statusMessages = v end), 8)
	Place(Checkbox(page, "Say when an ignored container lands in my bags",
		"A chat line the first time each ignored container shows up in your bags this session.",
		function() return db.ignoreNotices end,
		function(v) db.ignoreNotices = v end), 8)
	local warn = Checkbox(page, "Warn at login when Auto Loot is off",
		"Without Auto Loot, every opened container leaves a loot window for you to click.",
		function() return db.autoLootWarning end,
		function(v) db.autoLootWarning = v end)
	Place(warn, 8, 40)
	local autoLoot = Button(page, "Turn on Auto Loot", 140)
	autoLoot:SetPoint("LEFT", warn.Text or warn.text, "RIGHT", 12, 0)
	autoLoot:SetScript("OnClick", function()
		C_CVar.SetCVar("autoLootDefault", "1")
		ns.RefreshUI()
	end)
	autoLoot.Refresh = function(self)
		self:SetShown(not ns.IsAutoLootOn())
	end
	generalControls[#generalControls + 1] = autoLoot

	Place(Header(page, "Display"), 4, 24)
	Place(Checkbox(page, "Show minimap button",
		"Left-click it to turn auto-opening on or off, right-click for this window.",
		function() return not db.minimap.hide end,
		function(v) ns.SetMinimapShown(v) end), 8)
	local themeRow = CreateFrame("Frame", nil, page)
	themeRow:SetSize(400, 28)
	Place(themeRow, 14)
	local themeLabel = Text(themeRow, "GameFontHighlight", "Window theme")
	themeLabel:SetPoint("LEFT", 0, 0)
	local themes = ThemeDropdown(themeRow)
	themes:SetPoint("LEFT", themeLabel, "RIGHT", 14, 0)
	AddTooltip(themes, "Window theme",
		"Blizzard: the stock game look.\nEllesmereUI: follows your EUI accent color, font and background. "
			.. "EllesmereUI can also turn third-party skins off per addon.\n\nSwitching needs a UI reload.")
end

--------------------------------------------------------------------------------
-- Openables List tab
--------------------------------------------------------------------------------

local NOTES = {
	RAID = "Raid drop: worth more sealed",
	UNIQUE = "Holds a unique item",
	BOP = "Holds Bind on Pickup loot",
}

local function NoteFor(itemID)
	if ns.IsUserAdded(itemID) then
		return "Added by you"
	end
	if ns.DEFAULT_IGNORE[itemID] then
		return NOTES[ns.DEFAULT_IGNORE[itemID]]
	end
	if ns.LOCKED[itemID] then
		return "Locked: opens once unlocked"
	end
	return ""
end

local function DisplayName(itemID)
	return C_Item.GetItemNameByID(itemID) or ns.CONTAINERS[itemID] or ("Item " .. itemID)
end

local function ItemsInBags()
	local inBags = {}
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID then
				inBags[itemID] = true
			end
		end
	end
	return inBags
end

local FILTERS = { "ALL", "OPEN", "IGNORE", "BAGS" }
local FILTER_LABELS = { ALL = "Show: All", OPEN = "Show: Open", IGNORE = "Show: Ignore", BAGS = "Show: In my bags" }

local function TryAdd(input)
	local itemID = ns.ParseItem(input)
	if not itemID then
		ns.Print("Type an item ID, shift-click an item link, or drag an item onto the box.")
		return false
	end
	local ok, why = ns.AddItem(itemID)
	if ok then
		ns.Print("Added %s, set to Open.", ns.ItemLink(itemID))
		list.search:SetText("")
	else
		ns.Print("%s: %s", ns.ItemLink(itemID), why)
	end
	return ok
end

local function AddFromCursor()
	local kind, itemID = GetCursorInfo()
	if kind == "item" and itemID then
		ClearCursor()
		TryAdd(itemID)
		return true
	end
	return false
end

local function UpdateRow(row, itemID)
	row.itemID = itemID
	row.icon:SetTexture(C_Item.GetItemIconByID(itemID))
	row.name:SetText(DisplayName(itemID))
	local quality = C_Item.GetItemQualityByID(itemID)
	local color = quality and ITEM_QUALITY_COLORS[quality]
	if color then
		row.name:SetTextColor(color.r, color.g, color.b)
	else
		row.name:SetTextColor(1, 1, 1)
	end
	row.note:SetText(NoteFor(itemID))
	local action = ns.GetAction(itemID)
	if action == ns.IGNORE then
		row.action:SetText("|cffff9933Ignore|r")
	else
		row.action:SetText("|cff40ff40Open|r")
	end
	row:Show()
end

local function CreateRow(content, index)
	local row = CreateFrame("Button", nil, content)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", 0, -(index - 1) * ROW_HEIGHT)
	row:SetPoint("RIGHT", content, "RIGHT", 0, 0)

	local stripe = row:CreateTexture(nil, "BACKGROUND")
	stripe:SetAllPoints()
	stripe:SetColorTexture(1, 1, 1, index % 2 == 0 and 0.03 or 0)
	local highlight = row:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.08)

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", 4, 0)
	if UseEUI() then
		skin.SquareIcon(row.icon, row)
	end

	row.remove = Button(row, "X", 24)
	row.remove:SetPoint("RIGHT", -2, 0)
	row.remove:SetScript("OnClick", function()
		ns.RemoveItem(row.itemID)
	end)
	AddTooltip(row.remove, "Remove from the list", "AutoClam Forever stops opening it. Add it back any time; Restore Defaults brings back every shipped item.")

	row.action = Button(row, "", 70)
	row.action:SetPoint("RIGHT", row.remove, "LEFT", -4, 0)
	row.action:SetScript("OnClick", function()
		local now = ns.GetAction(row.itemID)
		ns.SetAction(row.itemID, now == ns.IGNORE and ns.OPEN or ns.IGNORE)
	end)
	AddTooltip(row.action, "Open or Ignore", "Open: opened automatically.\nIgnore: left sealed, to sell, trade or open yourself.")

	row.note = Text(row, "GameFontDisableSmall")
	row.note:SetWidth(180)
	row.note:SetPoint("RIGHT", row.action, "LEFT", -10, 0)
	row.note:SetWordWrap(false)

	row.name = Text(row, "GameFontHighlight")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
	row.name:SetPoint("RIGHT", row.note, "LEFT", -8, 0)
	row.name:SetWordWrap(false)

	row:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(self.itemID)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Item ID " .. self.itemID, 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", GameTooltip_Hide)
	row:SetScript("OnReceiveDrag", AddFromCursor)
	row:SetScript("OnClick", function(self)
		if IsModifiedClick("CHATLINK") then
			local _, link = C_Item.GetItemInfo(self.itemID)
			if link then
				ChatEdit_InsertLink(link)
			end
		end
	end)
	return row
end

local function RefreshList()
	if not list.content then
		return
	end
	local search = strtrim(list.search:GetText() or ""):lower()
	local inBags = list.filter == "BAGS" and ItemsInBags()
	local shown, openCount, ignoreCount, needsData = {}, 0, 0, false

	for _, itemID in ipairs(ns.GetListedItems()) do
		local action = ns.GetAction(itemID)
		if action == ns.OPEN then
			openCount = openCount + 1
		else
			ignoreCount = ignoreCount + 1
		end
		local name = DisplayName(itemID)
		if not C_Item.GetItemNameByID(itemID) then
			needsData = true
			C_Item.RequestLoadItemDataByID(itemID)
		end
		local keep = (list.filter == "ALL")
			or (list.filter == "OPEN" and action == ns.OPEN)
			or (list.filter == "IGNORE" and action == ns.IGNORE)
			or (inBags and inBags[itemID])
		if keep and search ~= "" then
			keep = name:lower():find(search, 1, true) ~= nil or tostring(itemID) == search
		end
		if keep then
			shown[#shown + 1] = { id = itemID, sortName = name:lower() }
		end
	end
	table.sort(shown, function(a, b)
		if a.sortName ~= b.sortName then
			return a.sortName < b.sortName
		end
		return a.id < b.id
	end)

	for index, entry in ipairs(shown) do
		local row = list.rows[index] or CreateRow(list.content, index)
		list.rows[index] = row
		UpdateRow(row, entry.id)
	end
	for index = #shown + 1, #list.rows do
		list.rows[index]:Hide()
	end
	list.content:SetHeight(math.max(1, #shown * ROW_HEIGHT))
	list.empty:SetShown(#shown == 0)
	list.count:SetFormattedText("%d listed: |cff40ff40%d Open|r, |cffff9933%d Ignore|r", openCount + ignoreCount, openCount, ignoreCount)
	list.waitingForData = needsData
end

-- Item names arrive from the server in bursts; redraw at most twice a second.
local refreshQueued = false
ns.On("GET_ITEM_INFO_RECEIVED", function()
	if refreshQueued or not (window and window:IsShown() and list.waitingForData) then
		return
	end
	refreshQueued = true
	C_Timer.After(0.5, function()
		refreshQueued = false
		if window:IsShown() then
			RefreshList()
		end
	end)
end)

-- "Add from Bags": the containers you carry that aren't on the list yet.
local function RefreshPicker()
	for _, button in ipairs(picker.buttons) do
		button:Hide()
	end
	local found, seen = 0, {}
	for bag = 0, NUM_BAG_SLOTS do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID and not seen[itemID] and not ns.GetAction(itemID) and ns.IsOpenableInBag(bag, slot) then
				seen[itemID] = true
				found = found + 1
				local button = picker.buttons[found]
				if not button then
					button = CreateFrame("Button", nil, picker)
					button:SetSize(32, 32)
					button.icon = button:CreateTexture(nil, "ARTWORK")
					button.icon:SetAllPoints()
					button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
					local col, rowIndex = (found - 1) % 8, math.floor((found - 1) / 8)
					button:SetPoint("TOPLEFT", 10 + col * 36, -30 - rowIndex * 36)
					button:SetScript("OnEnter", function(self)
						GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
						GameTooltip:SetItemByID(self.itemID)
						GameTooltip:AddLine("Click to add it to the list.", 0.25, 1, 0.25)
						GameTooltip:Show()
					end)
					button:SetScript("OnLeave", GameTooltip_Hide)
					button:SetScript("OnClick", function(self)
						TryAdd(self.itemID)
						RefreshPicker()
					end)
					if UseEUI() then
						skin.SquareIcon(button.icon, button)
					end
					picker.buttons[found] = button
				end
				button.itemID = itemID
				button.icon:SetTexture(C_Item.GetItemIconByID(itemID))
				button:Show()
			end
		end
	end
	local rows = math.max(1, math.ceil(found / 8))
	picker:SetHeight(42 + rows * 36)
	picker.empty:SetShown(found == 0)
end

local function BuildPicker(anchor)
	picker = CreateFrame("Frame", nil, window, "TooltipBackdropTemplate")
	picker:SetSize(8 * 36 + 16, 80)
	picker:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
	picker:SetFrameStrata("DIALOG")
	picker:EnableMouse(true)
	picker.buttons = {}
	if UseEUI() then
		skin.Panel(picker)
	end
	local title = Text(picker, "GameFontNormal", "Containers in your bags not on the list")
	title:SetPoint("TOPLEFT", 10, -10)
	picker.empty = Text(picker, "GameFontDisable", "None right now.")
	picker.empty:SetPoint("TOPLEFT", 10, -34)
	picker:Hide()
	picker:SetScript("OnShow", RefreshPicker)
end

local function BuildList(page)
	local intro = Text(page, "GameFontHighlight",
		"Containers set to |cff40ff40Open|r are opened for you. |cffff9933Ignore|r leaves them sealed to sell, trade or open yourself.")
	intro:SetPoint("TOPLEFT", 4, -2)
	intro:SetPoint("RIGHT", page, "RIGHT", -4, 0)

	-- Add row: type an ID, shift-click a link, or drop an item on the box.
	local addBox = EditBox(page, 220)
	addBox:SetPoint("TOPLEFT", 10, -30)
	Theme.EditBox(addBox)
	local placeholder = Text(addBox, "GameFontDisable", "Item ID, link, or drop an item")
	placeholder:SetPoint("LEFT", 2, 0)
	local function UpdatePlaceholder()
		placeholder:SetShown(addBox:GetText() == "" and not addBox:HasFocus())
	end
	addBox:HookScript("OnTextChanged", UpdatePlaceholder)
	addBox:HookScript("OnEditFocusGained", UpdatePlaceholder)
	addBox:HookScript("OnEditFocusLost", UpdatePlaceholder)
	addBox:SetScript("OnEnterPressed", function(self)
		if TryAdd(self:GetText()) then
			self:SetText("")
		end
		self:ClearFocus()
	end)
	addBox:SetScript("OnReceiveDrag", AddFromCursor)
	addBox:HookScript("OnMouseDown", AddFromCursor)
	if ChatEdit_InsertLink then
		hooksecurefunc("ChatEdit_InsertLink", function(link)
			if link and addBox:HasFocus() then
				addBox:SetText(link)
			end
		end)
	end
	list.addBox = addBox

	local add = Button(page, "Add", 60)
	add:SetPoint("LEFT", addBox, "RIGHT", 6, 0)
	add:SetScript("OnClick", function()
		if TryAdd(addBox:GetText()) then
			addBox:SetText("")
		end
		addBox:ClearFocus()
	end)

	local fromBags = Button(page, "Add from Bags", 120)
	fromBags:SetPoint("LEFT", add, "RIGHT", 6, 0)
	fromBags:SetScript("OnClick", function()
		picker:SetShown(not picker:IsShown())
	end)
	BuildPicker(fromBags)

	local restore = Button(page, "Restore Defaults", 130)
	restore:SetPoint("TOPRIGHT", page, "TOPRIGHT", -4, -29)
	restore:SetScript("OnClick", function()
		StaticPopup_Show("AUTOCLAMFOREVER_RESTORE")
	end)

	-- Search and filter row.
	local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
	search:SetSize(200, 20)
	search:SetPoint("TOPLEFT", 10, -60)
	search:SetAutoFocus(false)
	Theme.EditBox(search)
	search:HookScript("OnTextChanged", RefreshList)
	list.search = search

	local filter = Button(page, FILTER_LABELS.ALL, 140)
	filter:SetPoint("LEFT", search, "RIGHT", 8, 0)
	filter:SetScript("OnClick", function(self)
		local nextIndex = 1
		for index, key in ipairs(FILTERS) do
			if key == list.filter then
				nextIndex = index % #FILTERS + 1
			end
		end
		list.filter = FILTERS[nextIndex]
		self:SetText(FILTER_LABELS[list.filter])
		RefreshList()
	end)

	list.count = Text(page, "GameFontHighlightSmall")
	list.count:SetPoint("RIGHT", page, "TOPRIGHT", -8, -70)
	list.count:SetJustifyH("RIGHT")

	-- The list itself.
	local scroll = CreateFrame("ScrollFrame", nil, page, "ScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 4, -88)
	scroll:SetPoint("BOTTOMRIGHT", -26, 4)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(1, 1)
	scroll:SetScrollChild(content)
	scroll:SetScript("OnSizeChanged", function(self, width)
		content:SetWidth(width)
	end)
	scroll:SetScript("OnReceiveDrag", AddFromCursor)
	if UseEUI() and scroll.ScrollBar then
		skin.ScrollBar(scroll.ScrollBar)
	end
	list.content = content

	list.empty = Text(page, "GameFontDisable", "Nothing matches.")
	list.empty:SetPoint("TOP", scroll, "TOP", 0, -20)
end

--------------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------------

local function UpdateStatus()
	local reason, busy = ns.GetHoldReason()
	local state
	if not ns.db.enabled then
		state = "|cffff4040Off|r"
	elseif reason and not busy then
		state = "|cffffb347Paused|r (" .. reason:lower() .. ")"
	else
		state = "|cff40ff40On|r"
	end
	statusText:SetFormattedText("Auto-opening: %s     Waiting to open: %d", state, ns.waiting)
end

function ns.RefreshStatus()
	ns.UpdateBroker()
	if window and window:IsShown() then
		UpdateStatus()
	end
end

local function SelectTab(index)
	PanelTemplates_SetTab(window, index)
	window.pages[1]:SetShown(index == 1)
	window.pages[2]:SetShown(index == 2)
	picker:Hide()
	if skin and skin.SetTabSelection and UseEUI() then
		for i, tab in ipairs(window.Tabs) do
			skin.SetTabSelection(tab, i == index)
		end
	end
	ns.RefreshUI()
end

local function BuildWindow()
	window = CreateFrame("Frame", "AutoClamForeverWindow", UIParent, "ButtonFrameTemplate")
	window:SetSize(WINDOW_WIDTH, WINDOW_HEIGHT)
	window:SetPoint("CENTER")
	window:SetFrameStrata("HIGH")
	window:SetToplevel(true)
	window:SetMovable(true)
	window:SetClampedToScreen(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", window.StartMoving)
	window:SetScript("OnDragStop", window.StopMovingOrSizing)
	tinsert(UISpecialFrames, window:GetName())

	if window.SetTitle then
		window:SetTitle(ns.NAME)
	else
		window.TitleText:SetText(ns.NAME)
	end
	if UseEUI() then
		if ButtonFrameTemplate_HidePortrait then
			ButtonFrameTemplate_HidePortrait(window)
		end
	elseif window.SetPortraitToAsset then
		window:SetPortraitToAsset(ns.ICON)
	end

	statusText = Text(window, "GameFontHighlight")
	statusText:SetPoint("TOPLEFT", 70, -36)
	if UseEUI() then
		statusText:SetPoint("TOPLEFT", 14, -36)
	end

	local version = Text(window, "GameFontDisableSmall", "v" .. ns.VERSION .. "  -  /acf help")
	version:SetPoint("BOTTOMRIGHT", -12, 8)
	version:SetJustifyH("RIGHT")

	window.pages = {}
	for index = 1, 2 do
		local page = CreateFrame("Frame", nil, window.Inset)
		page:SetPoint("TOPLEFT", 12, -12)
		page:SetPoint("BOTTOMRIGHT", -10, 8)
		window.pages[index] = page
	end

	window.Tabs = {}
	for index, label in ipairs({ "General", "Openables List" }) do
		local tab = CreateFrame("Button", "AutoClamForeverWindowTab" .. index, window, "PanelTabButtonTemplate")
		tab:SetID(index)
		tab:SetText(label)
		if index == 1 then
			tab:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 12, 2)
		else
			tab:SetPoint("LEFT", window.Tabs[index - 1], "RIGHT", 4, 0)
		end
		tab:SetScript("OnClick", function()
			SelectTab(index)
		end)
		if PanelTemplates_TabResize then
			PanelTemplates_TabResize(tab, 0)
		end
		window.Tabs[index] = tab
	end
	PanelTemplates_SetNumTabs(window, 2)

	BuildGeneral(window.pages[1])
	BuildList(window.pages[2])

	if UseEUI() then
		skin.Shell(window)
		if window.Inset then
			skin.Inset(window.Inset)
		end
		if window.CloseButton then
			skin.CloseButton(window.CloseButton)
		end
		for _, tab in ipairs(window.Tabs) do
			skin.Tab(tab)
		end
		Theme.Font(window.TitleText or (window.TitleContainer and window.TitleContainer.TitleText))
	end
	ns.RecolorHeaders()

	window:SetScript("OnShow", function()
		ns.RefreshUI()
	end)
	window:SetScript("OnHide", function()
		picker:Hide()
	end)
	window:Hide()
	SelectTab(1)
end

function ns.RefreshUI()
	ns.UpdateBroker()
	if not (window and window:IsShown()) then
		return
	end
	UpdateStatus()
	if window.pages[1]:IsShown() then
		for _, control in ipairs(generalControls) do
			control:Refresh()
		end
	else
		RefreshList()
		if picker:IsShown() then
			RefreshPicker()
		end
	end
end

function ns.ToggleWindow(tab)
	if not window then
		BuildWindow()
	end
	if window:IsShown() and not tab then
		window:Hide()
	else
		window:Show()
		if tab then
			SelectTab(tab)
		end
	end
end

-- Keep the open window's status and bag-based views current.
ns.On("BAG_UPDATE_DELAYED", function()
	if window and window:IsShown() then
		C_Timer.After(0.3, ns.RefreshUI)
	end
end)

--------------------------------------------------------------------------------
-- Entry in Blizzard's Settings
--------------------------------------------------------------------------------

ns.On("PLAYER_LOGIN", function()
	if not (Settings and Settings.RegisterCanvasLayoutCategory) then
		return
	end
	local panel = CreateFrame("Frame")
	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalHuge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(ns.NAME)
	local body = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	body:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
	body:SetText("All settings and the Openables List live in AutoClam Forever's own window.")
	local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	open:SetSize(200, 26)
	open:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -14)
	open:SetText("Open AutoClam Forever")
	open:SetScript("OnClick", function()
		if SettingsPanel and SettingsPanel:IsShown() then
			HideUIPanel(SettingsPanel)
		end
		ns.ToggleWindow(1)
	end)
	local category = Settings.RegisterCanvasLayoutCategory(panel, ns.NAME)
	Settings.RegisterAddOnCategory(category)
end)
