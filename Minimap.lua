local ADDON, ns = ...

local LDB = LibStub("LibDataBroker-1.1")
local LDBIcon = LibStub("LibDBIcon-1.0")

local broker

local function ShowTooltip(tooltip)
	tooltip:AddDoubleLine(ns.NAME, "v" .. ns.VERSION, 0.31, 0.76, 0.97, 0.6, 0.6, 0.6)
	tooltip:AddLine(" ")

	local reason, busy = ns.GetHoldReason()
	if not ns.db.enabled then
		tooltip:AddDoubleLine("Auto-opening", "Off", 1, 1, 1, 1, 0.25, 0.25)
	elseif reason and not busy then
		tooltip:AddDoubleLine("Auto-opening", "Paused", 1, 1, 1, 1, 0.65, 0.2)
		tooltip:AddLine(reason, 0.8, 0.8, 0.8)
	else
		tooltip:AddDoubleLine("Auto-opening", "On", 1, 1, 1, 0.25, 1, 0.25)
	end
	tooltip:AddDoubleLine("Waiting to open", tostring(ns.waiting), 1, 1, 1, 1, 1, 1)
	tooltip:AddDoubleLine(
		"Free bag slots",
		("%d (keeps %d)"):format(ns.CountFreeSlots(), ns.db.minFreeSlots),
		1, 1, 1, 1, 1, 1
	)
	if not ns.IsAutoLootOn() then
		tooltip:AddLine(" ")
		tooltip:AddLine("Auto Loot is off: /acf autoloot", 1, 0.5, 0.25)
	end

	tooltip:AddLine(" ")
	tooltip:AddLine("|cffffd100Left-click|r  turn auto-opening on or off", 0.8, 0.8, 0.8)
	tooltip:AddLine("|cffffd100Right-click|r  options", 0.8, 0.8, 0.8)
end

-- Grey when off, amber when held back by settings or bag space.
function ns.UpdateBroker()
	if not broker then
		return
	end
	local r, g, b = 1, 1, 1
	if not ns.db.enabled then
		r, g, b = 0.45, 0.45, 0.45
	else
		local reason, busy = ns.GetHoldReason()
		if reason and not busy and ns.waiting > 0 then
			r, g, b = 1, 0.7, 0.3
		end
	end
	broker.iconR, broker.iconG, broker.iconB = r, g, b
	broker.text = ns.waiting > 0 and tostring(ns.waiting) or ""
end

function ns.SetMinimapShown(shown)
	ns.db.minimap.hide = not shown
	if shown then
		LDBIcon:Show(ADDON)
	else
		LDBIcon:Hide(ADDON)
	end
end

ns.OnDBReady(function()
	broker = LDB:NewDataObject(ADDON, {
		type = "data source",
		label = ns.NAME,
		text = "",
		icon = ns.ICON,
		OnClick = function(_, button)
			if button == "RightButton" then
				ns.ToggleWindow()
			else
				ns.SetEnabled(not ns.db.enabled)
			end
		end,
		OnTooltipShow = ShowTooltip,
	})
	LDBIcon:Register(ADDON, broker, ns.db.minimap)
	ns.UpdateBroker()
end)
