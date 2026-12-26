local _, ns = ...

-- A row of clickable spell buttons. The client only lets an addon button cast a
-- spell that was fixed before combat, so each button keeps one spell and the
-- one to press lights up. Nothing here casts without a click.
--
-- The bar holds protected buttons, so it can't be moved, resized, shown or
-- hidden by the addon in combat. Changes made then are applied afterwards.

local ROWS = {
	{ "blast", "missiles", "wrath", "fireblast", "pyro", "scorch", "fireball" },
	{ "power", "pom", "evocation", "flamestrike", "explosion" },
}
local SIZE, GAP = 40, 12

local bar, handle
local buttons = {}
local pending = false

local function createButton(key)
	local b = CreateFrame("Button", "MageCueButton_" .. key, bar, "SecureActionButtonTemplate")
	b:SetSize(SIZE, SIZE)
	b:RegisterForClicks("AnyUp", "AnyDown") -- the template acts on only one of the two
	b:SetAttribute("type", "spell")
	b.art = ns.UI.CreateIcon(b, SIZE, 15, -SIZE / 2 + 5)
	b.art:SetPoint("CENTER")
	b:SetScript("OnEnter", function(self)
		if not MageCueDB.showTooltips then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(ns.ids[key])
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return b
end

function ns.LayoutButtons()
	if not bar then return end
	if InCombatLockdown() then
		pending = true
		return
	end
	pending = false

	local db = MageCueDB
	local widest = 1
	local shown = { db.showRotationRow, db.showExtraRow }
	local rows = 0
	for row, keys in ipairs(ROWS) do
		local column = 0
		if shown[row] then rows = rows + 1 end
		for _, key in ipairs(keys) do
			local id = ns.ids[key]
			if id and shown[row] then
				local b = buttons[key] or createButton(key)
				buttons[key] = b
				b:SetAttribute("spell", id)
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", bar, "TOPLEFT", column * (SIZE + GAP), -(rows - 1) * (SIZE + GAP))
				b:Show()
				column = column + 1
			elseif buttons[key] then
				buttons[key]:Hide()
			end
		end
		widest = math.max(widest, column)
	end

	bar:SetSize(widest * (SIZE + GAP) - GAP, math.max(rows, 1) * (SIZE + GAP) - GAP)
	bar:SetScale(db.buttonScale)
	bar:ClearAllPoints()
	bar:SetPoint(db.barPoint or "CENTER", UIParent, db.barPoint or "CENTER", db.barX or 320, db.barY or -100)
	handle:SetShown(ns.state.unlocked)

	if not (db.enabled and db.showButtons) then
		RegisterStateDriver(bar, "visibility", "hide")
	elseif ns.state.unlocked then
		RegisterStateDriver(bar, "visibility", "show")
	elseif db.onlyInCombat then
		RegisterStateDriver(bar, "visibility", "[combat] show; hide")
	else
		RegisterStateDriver(bar, "visibility", "[combat][harm,nodead] show; hide")
	end
end

-- Only changes artwork, which is allowed in combat.
function ns.UpdateButtons(now, use)
	if not bar or not MageCueDB.showButtons then return end
	local s = ns.state
	for key, b in pairs(buttons) do
		local id = ns.ids[key]
		if id then
			local press = id == now or use[key] or false
			ns.UI.SetSpell(b.art, id, MageCueDB.showKeybinds)
			ns.UI.Highlight(b.art, press)
			b.art.icon:SetDesaturated(not s.ready[key] or s.poor[key] or false)
			local shade = press and 1 or 0.6
			b.art.icon:SetVertexColor(shade, shade, shade)
			b.art.inlay:SetAlpha(press and 1 or 0.3)
		end
	end
end

function ns.CreateButtons()
	bar = CreateFrame("Frame", "MageCueButtons", UIParent)
	bar:SetMovable(true)
	bar:SetClampedToScreen(true)

	handle = CreateFrame("Frame", nil, bar)
	handle:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", 0, 8)
	handle:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 0, 8)
	handle:SetHeight(18)
	handle:EnableMouse(true)
	handle:RegisterForDrag("LeftButton")
	local back = handle:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetColorTexture(0, 0, 0, 0.6)
	local label = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label:SetPoint("CENTER")
	label:SetText("Drag to move")

	local dragging = false
	local function stop()
		if not dragging then return end
		dragging = false
		bar:StopMovingOrSizing()
		local point, _, _, x, y = bar:GetPoint()
		MageCueDB.barPoint, MageCueDB.barX, MageCueDB.barY = point, x, y
		ns.LayoutButtons()
	end
	handle:SetScript("OnDragStart", function()
		if InCombatLockdown() then return end
		dragging = true
		bar:StartMoving()
	end)
	handle:SetScript("OnDragStop", stop)

	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("PLAYER_REGEN_DISABLED")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	watcher:SetScript("OnEvent", function(_, event)
		if event == "PLAYER_REGEN_DISABLED" then
			stop() -- the last moment the bar may still be moved
		elseif pending then
			ns.LayoutButtons()
		end
	end)

	ns.LayoutButtons()
end

-- Makes the big icon clickable. WoW fixes what a button does before combat, so
-- this is an invisible button over the icon with one fixed macro per click.
-- A macro stops at the first spell, even one on cooldown, and it can't see procs.
-- So left-click steps through a fixed order, procs have their own click, and the
-- icon names the click to use.
--
-- Arcane Wrath and Fire Blast need 6 seconds to come back, counted from the end of
-- the cast. The spells in between fill that time, and with procs a round takes about
-- as long as top players leave between two Arcane Wraths.
-- One click casts one spell.

local holder, clicker
local clickPending = false
local sequence, sequenceText

local ORDER = { "fireblast", "blast", "blast", "blast", "fireblast", "blast", "wrath", "scorch" }
local ORDER_WITHOUT_FIRE = { "blast", "blast", "blast", "blast", "wrath" }

local CLICKS = {
	fireblast = "LEFT", wrath = "LEFT", blast = "LEFT", scorch = "LEFT",
	missiles = "RIGHT", pyro = "SHIFT L", explosion = "CTRL L", flamestrike = "CTRL R",
}

_G["BINDING_NAME_CLICK MageCueClickButton:LeftButton"] = "MageCue: rotation (left-click)"
_G["BINDING_NAME_CLICK MageCueClickButton:RightButton"] = "MageCue: Arcane Missiles (right-click)"
_G["BINDING_NAME_CLICK MageCueClickButton:Pyro"] = "MageCue: Pyroblast (shift-click)"

local function spellName(key)
	if ns.Arcane.FIRE[key] and not MageCueDB.useFire then return nil end
	local id = ns.ids[key]
	return id and C_Spell.GetSpellInfo(id).name
end

local function macro(key)
	local name = spellName(key)
	return name and "/cast [nochanneling] " .. name or ""
end

local function buildSequence()
	local names = {}
	sequence = {}
	for _, key in ipairs(MageCueDB.useFire and ORDER or ORDER_WITHOUT_FIRE) do
		local name = spellName(key)
		if name then
			sequence[#sequence + 1] = key
			names[#names + 1] = name
		end
	end
	sequenceText = table.concat(names, ", ")
	return "/castsequence [nochanneling] " .. sequenceText
end

-- The spells left-click steps through and the position it is at, or nil when the
-- icon isn't clickable. The game keeps the position, so the icon can't drift from it.
function ns.GetSequence()
	if not ns.IsClickIconOn() or not sequence or #sequence == 0 then return nil end
	return sequence, QueryCastSequence(sequenceText)
end

function ns.IsClickIconOn()
	local db = MageCueDB
	return db.clickIcon and db.showDisplay and db.enabled
end

-- The click that casts the spell, or nil.
function ns.ClickFor(key, s)
	if key == "blast" and s.sequence[s.step] ~= "blast" then return "ALT L" end
	return CLICKS[key]
end

function ns.LayoutClickIcon()
	if not clicker then return end
	if InCombatLockdown() then
		clickPending = true
		return
	end
	clickPending = false

	clicker:SetAttribute("macrotext1", buildSequence())
	clicker:SetAttribute("macrotext2", macro("missiles"))
	clicker:SetAttribute("alt-macrotext1", macro("blast"))
	clicker:SetAttribute("shift-macrotext1", macro("pyro"))
	clicker:SetAttribute("macrotext-Pyro", macro("pyro")) -- only for its key binding
	clicker:SetAttribute("ctrl-macrotext1", macro("explosion"))
	clicker:SetAttribute("ctrl-macrotext2", macro("flamestrike"))

	-- Follows the display by using the same numbers. Anchoring to it would make the
	-- display protected too, and then it couldn't change in combat.
	ns.UI.PlaceDisplay(holder)
	if ns.IsClickIconOn() and not ns.state.unlocked then
		RegisterStateDriver(holder, "visibility", MageCueDB.onlyInCombat and "[combat] show; hide" or "[combat][harm,nodead] show; hide")
	else
		RegisterStateDriver(holder, "visibility", "hide")
	end
end

function ns.CreateClickIcon()
	holder = CreateFrame("Frame", "MageCueClickHolder", UIParent)
	clicker = CreateFrame("Button", "MageCueClickButton", holder, "SecureActionButtonTemplate")
	clicker:SetSize(92, 98) -- the icon and the label under it
	clicker:SetPoint("CENTER", 0, 7)
	clicker:SetFrameStrata("HIGH")
	clicker:RegisterForClicks("AnyUp", "AnyDown") -- the template acts on only one of the two
	clicker:SetAttribute("*type*", "macro")
	clicker:SetScript("PostClick", function(_, mouseButton, down)
		ns.Log("click", mouseButton .. (down and " down" or " up"))
	end)

	local watcher = CreateFrame("Frame")
	watcher:RegisterEvent("PLAYER_REGEN_ENABLED")
	watcher:SetScript("OnEvent", function()
		if clickPending then ns.LayoutClickIcon() end
	end)
	ns.LayoutClickIcon()
	-- Other mouse buttons keep whatever the player bound them to. Last, so that a
	-- refusal by the client can't stop the rest.
	pcall(clicker.SetPassThroughButtons, clicker, "MiddleButton", "Button4", "Button5")
end
