local addonName, ns = ...
local Arcane = ns.Arcane

-- Reads the fight using only values the client leaves readable in combat.
-- Exact mana and most buffs are "secret" to addons there, so stacks are counted
-- from the player's own casts and procs come from the spell's mana cost, its cast
-- time and, when the client shows one, the button glow. A missing glow proves nothing.

ns.VERSION = C_AddOns.GetAddOnMetadata(addonName, "Version")

ns.DEFAULTS = {
	enabled = true, showDisplay = true, opacity = 1, showGlow = true, showRange = true,
	showExtraRow = true, showRotationRow = false, clickIcon = true, showTooltips = false, useFire = true, powerStacks = 2,
	usePower = true, usePom = true, useGem = true, useEvocation = true,
	scale = 1, onlyInCombat = false, showNext = true, showCooldowns = true,
	showStacks = true, showKeybinds = true, maxStacks = 4, wrathStacks = 2, cheapFiller = false,
	recordFights = true, showBusy = true, showButtons = true, buttonScale = 1, showMinimap = true, minimapAngle = 215,
}

-- cooldown -> the setting that allows suggesting it
ns.COOLDOWN_SETTINGS = { power = "usePower", pom = "usePom", gem = "useGem", evocation = "useEvocation" }

local MANA = Enum.PowerType.Mana
local ARCANE_POWER_DURATION = 15
local FLAMESTRIKE_DURATION = 8
local GCD = 1.5
local QUEUE_WINDOW = 0.3 -- a press this close to the end of a channel no longer cuts it short
local SPENT_DELAY = 1 -- the client keeps showing a proc for a moment after it is spent
local LOG_LIMIT, LOG_KEEP = 12000, 9000 -- lines, trimmed between fights
local PRECAST_WINDOW = 5

local state = {
	ids = ns.ids, ready = {}, poor = {}, time = {}, far = {}, cooldownLeft = {}, stacksLeft = 0, stacks = 0, heat = 0, barrage = false, pom = false,
	unlocked = false, aoe = false, burn = false, noFire = false, maxStacks = 4, wrathStacks = 2,
}
ns.state = state

-- Other spells only ever wait for the global cooldown. Around a cast the client can
-- briefly report that as a real one, which made the icon blink.
local HAS_COOLDOWN = { wrath = true, fireblast = true, power = true, pom = true, evocation = true }

local onGCD = {}
local stacks, stacksEnd, stacksChanged = 0, 0, 0
local powerEnd, flamestrikeEnd = 0, 0
local castAt = {} -- when each spell last went off
local blastBaseCost, pyroBaseTime
local heatSpent, barrageSpent = 0, 0
local boss -- name of the boss being fought
local casting -- key of the spell being cast or channeled

local function plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function keyFromSpellID(spellID)
	spellID = plain(spellID)
	local info = spellID and C_Spell.GetSpellInfo(spellID)
	return info and ns.byName[info.name]
end

local function manaCost(id)
	local costs = id and C_Spell.GetSpellPowerCost(id)
	if not costs then return nil end
	for _, c in ipairs(costs) do
		if c.type == MANA then return plain(c.cost) end
	end
end

local function castTime(id)
	local info = id and C_Spell.GetSpellInfo(id)
	return info and plain(info.castTime)
end

-- Pyroblast's cast time measured against rank 1 Fireball, so haste cancels out.
local function pyroTime()
	local pyro, reference = castTime(ns.ids.pyro), castTime(ns.ids.fireball)
	if pyro and reference and reference > 0 then return pyro / reference end
end

local function auraIsReadable(ids)
	for _, id in ipairs(ids) do
		if C_Secrets and C_Secrets.ShouldSpellAuraBeSecret(id) then return false end
	end
	return true
end

-- Returns the stacks of a buff on the player, or nil when that can't be known.
local function auraStacks(ids)
	if not auraIsReadable(ids) then return nil end
	for _, id in ipairs(ids) do
		local aura = C_UnitAuras.GetPlayerAuraBySpellID(id)
		if issecretvalue and issecretvalue(aura) then return nil end
		if aura then
			local count = plain(aura.applications)
			return count and math.max(count, 1)
		end
	end
	-- In combat the client also returns nothing for a buff it is hiding.
	if InCombatLockdown() then return nil end
	return 0
end

local function overlayed(id)
	return id and plain(C_SpellActivationOverlay.IsSpellOverlayed(id)) or false
end

-- The timer starts with the first stack and later casts do not refresh it.
local function addStack(now)
	if stacks == 0 or now >= stacksEnd then
		stacks, stacksEnd = 0, now + Arcane.STACK_DURATION
	end
	stacks, stacksChanged = math.min(stacks + 1, Arcane.MAX_STACKS), now
end

local function updateStacks(now)
	if stacks > 0 and now >= stacksEnd then stacks = 0 end
	local cost = manaCost(ns.ids.blast)
	if not cost or cost <= 0 then return end -- a free cast says nothing about stacks

	if not InCombatLockdown() and stacks == 0 then
		blastBaseCost = math.min(blastBaseCost or cost, cost)
	end
	-- The cost follows the real buff. It is left alone for a moment after a cast,
	-- because the buff arrives slightly later than the cast event.
	if blastBaseCost and stacks > 0 and now - stacksChanged > 0.5 and cost <= blastBaseCost * 1.35 then
		stacks = 0
	end
end

local function updateProcs(now)
	local ids = ns.ids
	local blastCost, blastTime = manaCost(ids.blast), castTime(ids.blast)
	state.pom = blastTime == 0

	if now - barrageSpent < SPENT_DELAY then
		state.barrage = false
	else
		local count = auraStacks(ns.AURAS.barrage)
		if count then
			state.barrage = count > 0
		else
			-- Clearcasting also makes Arcane Missiles free, but then Arcane Blast is free too.
			state.barrage = overlayed(ids.missiles)
				or (manaCost(ids.missiles) == 0 and blastCost ~= nil and blastCost > 0)
		end
	end

	if now - heatSpent < SPENT_DELAY then
		state.heat = 0
	else
		local count = auraStacks(ns.AURAS.heating)
		local time = pyroTime()
		if count == 0 and time and time > 0 and not state.pom then
			pyroBaseTime = time
		end
		if count then
			state.heat = math.min(count, 3)
		elseif overlayed(ids.pyro) then
			state.heat = 3
		elseif time and not state.pom then
			-- Each stack takes a quarter off the cast.
			pyroBaseTime = math.max(pyroBaseTime or time, time)
			local ratio = pyroBaseTime > 0 and time / pyroBaseTime or 1
			state.heat = math.max(0, math.min(3, math.floor((1 - ratio) / 0.25 + 0.5)))
		end
	end
end

local function updateCooldowns()
	for key, id in pairs(ns.ids) do
		local cd = C_Spell.GetSpellCooldown(id)
		-- isActive and isOnGCD are never secret.
		state.ready[key] = not HAS_COOLDOWN[key] or not cd or not cd.isActive or onGCD[key] == true
		local _, poor = C_Spell.IsSpellUsable(id)
		state.poor[key] = plain(poor) or false
		state.far[key] = C_Spell.IsSpellInRange(id, "target") == false
		state.cooldownLeft[key] = castAt[key] and castAt[key] + Arcane.COOLDOWN - GetTime() or 0
		state.time[key] = math.max((castTime(id) or 0) / 1000, GCD)
	end

	state.gem, state.gemReady = nil, false
	for _, item in ipairs(ns.GEMS) do
		if (plain(C_Item.GetItemCount(item)) or 0) > 0 then
			local start, duration = C_Item.GetItemCooldown(item)
			start, duration = plain(start), plain(duration)
			state.gem = item
			state.gemReady = start ~= nil and duration ~= nil and (start == 0 or duration <= 1.5)
			break
		end
	end
end

function ns.UpdateState()
	local now = GetTime()
	local db = MageCueDB
	updateStacks(now)
	updateProcs(now)
	updateCooldowns()
	state.stacks = stacks
	state.stacksLeft = stacks > 0 and stacksEnd - now or 0
	state.powerActive = now < powerEnd
	state.moving = plain(GetUnitSpeed("player") or 0) ~= 0
	state.inCombat = UnitAffectingCombat("player")
	state.maxStacks = db.maxStacks
	state.wrathStacks = db.wrathStacks
	state.powerStacks = db.powerStacks
	state.sequence, state.step = ns.GetSequence()
	state.useGem = db.useGem
	state.noFire = not db.useFire
	state.cheapFiller = db.cheapFiller
	state.flamestrikeUp = now < flamestrikeEnd
	return state
end

local function secondsLeft(info)
	local endTime = plain(select(5, info("player")))
	return endTime and math.max(endTime / 1000 - GetTime(), 0) or 0
end

-- When the current cast or channel started and when it ends, or nil.
function ns.CastTimes()
	for _, info in ipairs({ UnitCastingInfo, UnitChannelInfo }) do
		local _, _, _, start, finish = info("player")
		start, finish = plain(start), plain(finish)
		if start and finish then return start / 1000, finish / 1000 end
	end
end

-- Returns the spell to press now, the likely one after it, the cooldowns to use, and
-- whether to wait because pressing now would cut a channel short, and which click to use.
function ns.Recommend()
	local s = ns.UpdateState()
	if not ns.ids.blast then
		-- Not an arcane build this list knows. Show Blizzard's own suggestion.
		local id = C_AssistedCombat and C_AssistedCombat.IsAvailable() and C_AssistedCombat.GetNextCastSpell(false)
		return plain(id), nil, {}
	end
	if casting then s = Arcane.Apply(s, casting, secondsLeft(UnitCastingInfo)) end
	local now = Arcane.Pick(s)
	local after = now and Arcane.Pick(Arcane.Apply(s, now))
	local wait = secondsLeft(UnitChannelInfo) > QUEUE_WINDOW
		or (s.sequence ~= nil and now ~= nil and s.ready[now] == false)
	local use = Arcane.Cooldowns(s)
	for key, setting in pairs(ns.COOLDOWN_SETTINGS) do
		if not MageCueDB[setting] then use[key] = nil end
	end
	ns.LogSignals(now, after, use, wait)
	return now and ns.ids[now], after and ns.ids[after], use, wait, s.sequence and ns.ClickFor(now, s)
end

local events = CreateFrame("Frame")
ns.events = events
events:RegisterEvent("ADDON_LOADED")

-- Calls the function and returns whether it worked. The last error is saved with the
-- settings, because the game may not show it.
function ns.Try(func, ...)
	return xpcall(func, function(message)
		MageCueDB.lastError = ("%s v=%s %s"):format(date("%Y-%m-%d %H:%M:%S"), ns.VERSION, tostring(message))
		geterrorhandler()(message)
	end, ...)
end

local handlers = {}

function handlers.ADDON_LOADED(name)
	if name ~= addonName then return end
	events:UnregisterEvent("ADDON_LOADED")
	MageCueDB = MageCueDB or {}
	-- 0.10.0 saved a default of 4 stacks, which simmed slightly worse than 2.
	if MageCueDB.wrathRule == 2 and MageCueDB.wrathStacks == 4 then MageCueDB.wrathStacks = nil end
	MageCueDB.wrathBlasts, MageCueDB.wrathRule = nil, 3
	MageCueDB.logging = nil -- up to 0.10 recording had to be started by hand
	MageCueDB.log = MageCueDB.log or {}
	for k, v in pairs(ns.DEFAULTS) do
		if MageCueDB[k] == nil then MageCueDB[k] = v end
	end
	if select(2, UnitClass("player")) ~= "MAGE" then return end

	events:RegisterEvent("PLAYER_LOGIN")
	events:RegisterEvent("SPELLS_CHANGED")
	events:RegisterEvent("SPELL_UPDATE_COOLDOWN")
	events:RegisterEvent("PLAYER_DEAD")
	events:RegisterEvent("PLAYER_REGEN_DISABLED")
	events:RegisterEvent("PLAYER_REGEN_ENABLED")
	events:RegisterEvent("ENCOUNTER_START")
	events:RegisterEvent("ENCOUNTER_END")
	events:RegisterEvent("UI_ERROR_MESSAGE")
	for _, e in ipairs({ "START", "STOP", "FAILED", "INTERRUPTED", "SUCCEEDED", "CHANNEL_START", "CHANNEL_STOP" }) do
		events:RegisterUnitEvent("UNIT_SPELLCAST_" .. e, "player")
	end
end

function handlers.PLAYER_LOGIN()
	ns.ResolveSpells()
	-- One broken part must not keep the others from loading.
	ns.Try(ns.CreateDisplay)
	ns.Try(ns.CreateButtons)
	ns.Try(ns.CreateClickIcon)
	ns.Try(ns.CreateMinimapButton)
	ns.Try(ns.CreateOptions)
end

function handlers.SPELLS_CHANGED()
	ns.ResolveSpells()
	ns.LayoutButtons()
	ns.LayoutClickIcon()
	blastBaseCost, pyroBaseTime = nil, nil
end

function handlers.SPELL_UPDATE_COOLDOWN()
	-- isOnGCD can only be trusted while this event is being handled.
	for key, id in pairs(ns.ids) do
		local cd = C_Spell.GetSpellCooldown(id)
		onGCD[key] = cd and cd.isOnGCD
	end
end

function handlers.UI_ERROR_MESSAGE(_, message)
	ns.Log("error", plain(message))
end

function handlers.PLAYER_REGEN_DISABLED()
	ns.StartRecording()
end

function handlers.PLAYER_REGEN_ENABLED()
	ns.StopRecording()
end

function handlers.ENCOUNTER_START(_, name)
	boss = plain(name) or "hidden"
	ns.Log("boss", boss)
end

function handlers.ENCOUNTER_END()
	boss = nil
end

function handlers.PLAYER_DEAD()
	ns.Log("died", "")
	stacks, powerEnd, casting = 0, 0, nil
end

function handlers.UNIT_SPELLCAST_START(_, _, spellID)
	casting = keyFromSpellID(spellID)
	ns.Log("start", casting or plain(spellID) or "hidden")
end
handlers.UNIT_SPELLCAST_CHANNEL_START = function(_, _, spellID)
	-- The proc is spent when the channel starts, so there is nothing left to apply.
	casting = nil
	if keyFromSpellID(spellID) == "missiles" then barrageSpent = GetTime() end
end

local function stopCast() casting = nil end
handlers.UNIT_SPELLCAST_STOP = stopCast
handlers.UNIT_SPELLCAST_INTERRUPTED = stopCast
handlers.UNIT_SPELLCAST_CHANNEL_STOP = stopCast
handlers.UNIT_SPELLCAST_FAILED = function() end -- a failed key press does not end the current cast

function handlers.UNIT_SPELLCAST_SUCCEEDED(_, _, spellID)
	local key = keyFromSpellID(spellID)
	ns.Log("cast", key or plain(spellID) or "hidden")
	if not key then return end
	local now = GetTime()
	castAt[key] = now
	if key == casting then casting = nil end
	if key == "blast" then
		addStack(now)
	elseif key == "pyro" then
		heatSpent = now
	elseif key == "power" then
		powerEnd = now + ARCANE_POWER_DURATION
	elseif key == "flamestrike" then
		flamestrikeEnd = now + FLAMESTRIKE_DURATION
	end
end

events:SetScript("OnEvent", function(_, event, ...)
	handlers[event](...)
end)

-- Every fight is recorded: casts, clicks, errors and each change in what the addon
-- believes, so the tracking and the rotation can be checked afterwards. The game writes
-- it to disk on /reload and on logout.
local recording = false
local lastSignals

function ns.Log(kind, text)
	if not recording then return end
	local log = MageCueDB.log
	log[#log + 1] = ("%.2f %s %s"):format(GetTime(), kind, tostring(text))
end

local function trimLog()
	local log = MageCueDB.log
	if #log <= LOG_LIMIT then return end
	local kept = {}
	for i = #log - LOG_KEEP + 1, #log do kept[#kept + 1] = log[i] end
	MageCueDB.log = kept
end

function ns.StartRecording()
	if not MageCueDB.recordFights then return end
	trimLog()
	recording, lastSignals = true, nil
	local db = MageCueDB
	ns.Log("fight", ("%s v=%s zone=%s on=%s click=%s fire=%s aoe=%s maxStacks=%d wrathStacks=%d"):format(
		date("%Y-%m-%d %H:%M:%S"), ns.VERSION, plain(GetRealZoneText()) or "hidden", tostring(db.enabled), tostring(db.clickIcon),
		tostring(db.useFire), tostring(state.aoe), db.maxStacks, db.wrathStacks))
	if boss then ns.Log("boss", boss) end -- a boss pull can come just before combat
	-- The spell that starts a fight goes off just before it.
	for key, at in pairs(castAt) do
		local ago = GetTime() - at
		if ago < PRECAST_WINDOW then ns.Log("precast", ("%s %.2f"):format(key, ago)) end
	end
end

-- The player's own damage by spell, from the game's damage meter. It is hidden in combat.
local function logDamage()
	if InCombatLockdown() or not C_DamageMeter or not C_DamageMeter.IsDamageMeterAvailable() then return end
	local current = Enum.DamageMeterSessionType.Current
	local source = C_DamageMeter.GetCombatSessionSourceFromType(current, Enum.DamageMeterType.DamageDone, UnitGUID("player"))
	local spells = {}
	for _, spell in ipairs(source and source.combatSpells or {}) do
		local id, amount = plain(spell.spellID), plain(spell.totalAmount)
		if id and amount then spells[#spells + 1] = ("%d=%d"):format(id, amount) end
	end
	recording = true
	ns.Log("damage", ("seconds=%s %s"):format(tostring(plain(C_DamageMeter.GetSessionDurationSeconds(current))), table.concat(spells, " ")))
	recording = false
end

function ns.StopRecording()
	if not recording then return end
	ns.Log("end", "")
	recording = false
	C_Timer.After(1, logDamage)
end

function ns.LogSignals(now, after, use, wait)
	if not recording then return end
	local ids = ns.ids
	local cooldowns = {}
	for key in pairs(use) do cooldowns[#cooldowns + 1] = key end
	table.sort(cooldowns)
	local text = ("show=%s next=%s step=%s use=%s wait=%s ab=%d mb=%s heat=%d pom=%s | costAB=%s costAM=%s timeAB=%s timePyro=%s"):format(
		tostring(now), tostring(after), tostring(state.step), table.concat(cooldowns, "+"), tostring(wait), state.stacks, tostring(state.barrage), state.heat, tostring(state.pom),
		tostring(manaCost(ids.blast)), tostring(manaCost(ids.missiles)),
		tostring(castTime(ids.blast)), tostring(castTime(ids.pyro)))
	if text ~= lastSignals then
		lastSignals = text
		ns.Log("state", text)
	end
end

function ns.PrintDebug()
	if MageCueClickHolder then print("|cff69ccf0MageCue|r " .. ns.VERSION .. ", clickable icon: " .. (MageCueClickHolder:IsVisible() and "ready" or "hidden, target an enemy first")) end
	local s = ns.UpdateState()
	local function line(label, value) print("|cff69ccf0MageCue|r " .. label .. ": " .. tostring(value)) end
	line("Arcane Blast stacks", s.stacks)
	line("Missile Barrage", s.barrage)
	line("Heating Up stacks", s.heat)
	line("Presence of Mind", s.pom)
	line("Barrage buff readable", auraIsReadable(ns.AURAS.barrage))
	line("Heating Up buff readable", auraIsReadable(ns.AURAS.heating))
	line("Missiles glow", overlayed(ns.ids.missiles))
	line("Pyroblast glow", overlayed(ns.ids.pyro))
	line("Arcane Blast cost", manaCost(ns.ids.blast))
	line("Arcane Missiles cost", manaCost(ns.ids.missiles))
	line("Pyroblast cast time", castTime(ns.ids.pyro))
	for key in pairs(ns.SPELLS) do
		local id = ns.ids[key]
		line(key, id and (id .. (s.ready[key] and ", ready" or ", on cooldown") .. (s.poor[key] and ", no mana" or "")) or "not known")
	end
end
