local _, ns = ...

local button

local function place()
	local angle = math.rad(MageCueDB.minimapAngle)
	local x, y = math.cos(angle), math.sin(angle)
	-- Other addons can make the minimap square and announce it with GetMinimapShape.
	if GetMinimapShape and GetMinimapShape() == "SQUARE" then
		local edge = math.max(math.abs(x), math.abs(y))
		x, y = x / edge, y / edge
	end
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER",
		x * (Minimap:GetWidth() / 2 + 5), y * (Minimap:GetHeight() / 2 + 5))
end

local function followCursor()
	local mapX, mapY = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	MageCueDB.minimapAngle = math.deg(math.atan2(y / scale - mapY, x / scale - mapX))
	place()
end

local function showTooltip()
	GameTooltip:SetOwner(button, "ANCHOR_LEFT")
	GameTooltip:SetText("MageCue")
	GameTooltip:AddLine("Left-click: turn MageCue " .. (MageCueDB.enabled and "off" or "on") .. "", 1, 1, 1)
	GameTooltip:AddLine("Right-click: settings", 1, 1, 1)
	GameTooltip:AddLine("Drag: move this button", 1, 1, 1)
	GameTooltip:Show()
end

function ns.UpdateMinimapButton()
	button:SetShown(MageCueDB.showMinimap)
	button.icon:SetDesaturated(not MageCueDB.enabled)
	place()
end

function ns.CreateMinimapButton()
	button = CreateFrame("Button", "MageCueMinimapButton", Minimap)
	button:SetSize(31, 31)
	button:SetFrameStrata("MEDIUM")
	button:SetFrameLevel(8)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local icon = button:CreateTexture(nil, "ARTWORK")
	button.icon = icon
	icon:SetSize(20, 20)
	icon:SetPoint("CENTER")
	icon:SetTexture("Interface\\AddOns\\MageCue\\Media\\addon_icon.tga")
	local ring = button:CreateTexture(nil, "OVERLAY")
	ring:SetSize(53, 53)
	ring:SetPoint("TOPLEFT")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

	button:SetScript("OnClick", function(_, mouseButton)
		if mouseButton == "RightButton" then
			ns.OpenOptions()
		else
			MageCue_ToggleOverlay()
			showTooltip()
		end
	end)
	button:SetScript("OnDragStart", function()
		GameTooltip:Hide()
		button:SetScript("OnUpdate", followCursor)
	end)
	button:SetScript("OnDragStop", function() button:SetScript("OnUpdate", nil) end)
	button:SetScript("OnEnter", showTooltip)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)

	ns.UpdateMinimapButton()
end
