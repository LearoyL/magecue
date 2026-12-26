local _, ns = ...

BINDING_NAME_MAGECUE_TOGGLE_OVERLAY = "MageCue: turn on or off"
BINDING_NAME_MAGECUE_TOGGLE_AOE = "MageCue: switch AoE mode"
BINDING_NAME_MAGECUE_TOGGLE_BURN = "MageCue: switch burn mode"
BINDING_NAME_MAGECUE_TOGGLE_FIRE = "MageCue: switch fire spells"

local categoryID

local function say(text) print("|cff69ccf0MageCue|r " .. text) end

-- Keeps an open settings page in step with changes made by a command or key.
local function notify(key)
	if categoryID then Settings.NotifyUpdate("MageCue_" .. key) end
end

local function refresh()
	ns.ApplyLayout()
	ns.LayoutButtons()
	ns.LayoutClickIcon()
	ns.UpdateMinimapButton()
end

local function setRecording(on)
	MageCueDB.logging = on
	if on then
		MageCueDB.log = {}
		ns.LogSpells()
	end
	say(on and "recording. Fight something, then stop the recording and reload."
		or "recording stopped. Type /reload to save it.")
end

local function resetPositions()
	for _, key in ipairs({ "point", "x", "y", "barPoint", "barX", "barY" }) do MageCueDB[key] = nil end
	MageCueDB.minimapAngle = ns.DEFAULTS.minimapAngle
	refresh()
	say(InCombatLockdown() and "positions reset. The clickable buttons move after combat." or "positions reset.")
end

function MageCue_ToggleOverlay()
	if not categoryID then return end -- not a mage
	MageCueDB.enabled = not MageCueDB.enabled
	refresh()
	notify("enabled")
	if InCombatLockdown() and MageCueDB.showButtons then
		say((MageCueDB.enabled and "on" or "off") .. ". The clickable buttons follow after combat.")
	end
end

local function setUnlocked(on)
	ns.state.unlocked = on
	refresh()
end

function MageCue_ToggleAoE()
	ns.state.aoe = not ns.state.aoe
	notify("aoe")
	say("AoE mode " .. (ns.state.aoe and "on" or "off"))
end

function MageCue_ToggleBurn()
	ns.state.burn = not ns.state.burn
	notify("burn")
	say("Burn mode " .. (ns.state.burn and "on: keep casting Arcane Blast at full stacks" or "off"))
end

function MageCue_ToggleFire()
	MageCueDB.useFire = not MageCueDB.useFire
	notify("useFire")
	say("Fire spells " .. (MageCueDB.useFire and "on" or "off"))
end

function ns.OpenOptions()
	if InCombatLockdown() then
		say("Options open after combat.")
	elseif categoryID then
		Settings.OpenToCategory(categoryID)
	end
end

function MageCue_OnCompartmentClick() ns.OpenOptions() end

function ns.CreateOptions()
	local category, layout = Settings.RegisterVerticalLayoutCategory("MageCue")

	local function header(name)
		layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(name))
	end
	local function saved(key, name)
		local default = ns.DEFAULTS[key]
		local s = Settings.RegisterAddOnSetting(category, "MageCue_" .. key, key, MageCueDB, type(default), name, default)
		s:SetValueChangedCallback(refresh)
		return s
	end
	local function checkbox(key, name, tip)
		Settings.CreateCheckbox(category, saved(key, name), tip)
	end
	local function slider(key, name, tip, low, high, step, format)
		local options = Settings.CreateSliderOptions(low, high, step)
		options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, format)
		Settings.CreateSlider(category, saved(key, name), options, tip)
	end
	local function switch(key, name, tip, get, set)
		local s = Settings.RegisterProxySetting(category, "MageCue_" .. key, "boolean", name, false, get, set)
		Settings.CreateCheckbox(category, s, tip)
	end
	local function button(name, text, tip, click)
		layout:AddInitializer(CreateSettingsButtonInitializer(name, text, click, tip, true))
	end
	local function percent(value) return ("%d%%"):format(value * 100 + 0.5) end
	local function whole(value) return ("%d"):format(value + 0.5) end

	header("General")
	checkbox("enabled", "Turn MageCue on", "Off hides everything except the minimap button.")
	checkbox("onlyInCombat", "Only show in combat", "Otherwise MageCue also shows when you target an enemy.")
	switch("unlocked", "Move things", "Turn on to drag the display and the clickable buttons, then turn it off again. It also turns off when you reload.",
		function() return ns.state.unlocked end, setUnlocked)
	button("Positions", "Reset positions", "Puts the display, the clickable buttons and the minimap button back where they started.", resetPositions)
	checkbox("showMinimap", "Minimap button", "Left-click turns MageCue on or off. Right-click opens this page.")
	button("Key bindings", "Open key bindings", "Bind keys for AoE mode, burn mode and fire spells. They are in the AddOns section.", function()
		Settings.OpenToCategory(Settings.KEYBINDINGS_CATEGORY_ID)
	end)

	header("Next button display")
	checkbox("showDisplay", "Show the display", "The big icon with the button to press now.")
	slider("scale", "Size", nil, 0.5, 2.5, 0.1, percent)
	slider("opacity", "Opacity", nil, 0.2, 1, 0.1, percent)
	checkbox("clickIcon", "Click the icon to cast", "One spot to click. The icon says which mouse button to use. Left-click steps through a fixed order of Fire Blast, Arcane Blast, Arcane Wrath and Scorch. Alt and left-click casts Arcane Blast when the next step is not ready. Right-click casts Arcane Missiles. Shift and left-click casts Pyroblast. Ctrl and click is for AoE. The stack settings under Rotation do not apply while this is on.")
	checkbox("showNext", "Show the button after this one", "A smaller icon for the likely next cast.")
	checkbox("showStacks", "Show Arcane Blast stacks")
	checkbox("showKeybinds", "Show key bindings", "Also applies to the clickable buttons.")
	checkbox("showGlow", "Glow on procs", "Glows for Missile Barrage and for Pyroblast at 3 Heating Up stacks.")
	checkbox("showRange", "Warn when out of range", "Turns the icon red when your target is too far away.")

	header("Clickable buttons")
	checkbox("showButtons", "Show clickable buttons", "One button per spell. The one to press lights up. Changes made in combat apply afterwards.")
	checkbox("showRotationRow", "Show rotation row", "A separate button for every rotation spell.")
	checkbox("showExtraRow", "Show cooldown and AoE row", "Arcane Power, Presence of Mind, Evocation, Flamestrike and Arcane Explosion.")
	checkbox("showTooltips", "Show spell tooltips", "Shows the spell's description when you hover over a clickable button.")
	slider("buttonScale", "Size", nil, 0.5, 2.5, 0.1, percent)

	header("Rotation")
	switch("aoe", "AoE mode", "Shows Flamestrike and Arcane Explosion. Turns off when you reload.",
		function() return ns.state.aoe end, function(value) ns.state.aoe = value end)
	switch("burn", "Burn mode", "Keeps casting Arcane Blast at full stacks. For short fights. Turns off when you reload.",
		function() return ns.state.burn end, function(value) ns.state.burn = value end)
	checkbox("useFire", "Use fire spells", "Fire Blast, Pyroblast, Scorch, Fireball and Flamestrike. Turn off for targets that are immune to fire.")
	slider("maxStacks", "Arcane Blast stacks to build", "Lower this if you run out of mana.", 1, 4, 1, whole)
	slider("wrathStacks", "Arcane Wrath from this many stacks", "Below this, Arcane Blast comes first. In MythicSim, 2 stacks did slightly more damage than 3 or 4.", 0, 4, 1, whole)
	checkbox("cheapFiller", "Fill with rank 1 Fireball", "Saves mana. Off uses Scorch until Arcane Blast costs more mana than you have.")

	header("Cooldowns")
	checkbox("showCooldowns", "Show cooldown icons", "The row under the big icon. An icon glows when it is time to use it.")
	checkbox("usePower", "Suggest Arcane Power")
	slider("powerStacks", "Arcane Power from this many stacks", "How many Arcane Blast stacks to have first.", 0, 4, 1, whole)
	checkbox("usePom", "Suggest Presence of Mind", "Shown together with Arcane Power, when Arcane Wrath is ready.")
	checkbox("useGem", "Suggest mana gems", "When you can't afford Arcane Blast.")
	checkbox("useEvocation", "Suggest Evocation", "When you can't afford Arcane Blast and have no mana gem ready.")

	header("Testing")
	switch("logging", "Record fights", "Saves what MageCue saw and suggested, so mistakes can be found. Starting clears the last recording.",
		function() return MageCueDB.logging or false end, setRecording)
	button("Save recording", "Reload", "Stops the recording and reloads the game's interface, which writes the recording to disk.", function()
		MageCueDB.logging = false
		ReloadUI()
	end)
	button("Current readings", "Print to chat", "Lists your stacks, procs and spells as MageCue sees them right now.", ns.PrintDebug)

	Settings.RegisterAddOnCategory(category)
	categoryID = category:GetID()
end

local commands = {
	[""] = ns.OpenOptions,
	aoe = MageCue_ToggleAoE,
	burn = MageCue_ToggleBurn,
	nofire = MageCue_ToggleFire,
	reset = resetPositions,
	debug = function() ns.PrintDebug() end,
	lock = function()
		setUnlocked(not ns.state.unlocked)
		notify("unlocked")
		say(ns.state.unlocked and "drag things where you want them, then type /mcue lock again" or "locked")
	end,
	log = function()
		setRecording(not MageCueDB.logging)
		notify("logging")
	end,
}

SLASH_MAGECUE1, SLASH_MAGECUE2 = "/magecue", "/mcue"
SlashCmdList.MAGECUE = function(msg)
	if not categoryID then
		say("only works on a mage.")
		return
	end
	local command = commands[(msg or ""):lower():match("^%s*(.-)%s*$")]
	if command then
		command()
	else
		say("commands: /mcue, /mcue lock, /mcue aoe, /mcue burn, /mcue nofire, /mcue reset, /mcue log, /mcue debug")
	end
end
