local _, ns = ...

-- The priority list. This file only does logic: it takes a plain table that
-- describes the fight and returns a spell key, so it can be tested without the game.
--
-- s.ids            spells the player knows
-- s.stacks         Arcane Blast stacks, 0 to 4
-- s.stacksLeft     seconds until all stacks drop
-- s.time[key]      cast time in seconds, at least one global cooldown
-- s.barrage        Missile Barrage is up
-- s.heat           Heating Up stacks, 0 to 3
-- s.pom            Presence of Mind is active
-- s.powerActive    Arcane Power is active
-- s.ready[key]     the spell is off cooldown
-- s.poor[key]      there is not enough mana for the spell
-- s.moving, s.aoe, s.burn
-- s.noFire         the target is immune to fire
-- s.flamestrikeUp  the last Flamestrike is still burning
-- s.maxStacks      Arcane Blast stacks to build
-- s.wrathStacks    how many stacks Arcane Wrath waits for
-- s.powerStacks    from this many stacks, Arcane Power is suggested
-- s.useGem         mana gems may be suggested
-- s.sequence       set while the big icon is clicked: the spells its left-click steps
--                  through, and s.step is the one the next left-click casts
-- s.cooldownLeft[key], s.far[key]  about how long until it is ready, and out of range
-- s.cheapFiller    always fill with rank 1 Fireball instead of Scorch

local Arcane = {}
ns.Arcane = Arcane

Arcane.MAX_STACKS = 4
Arcane.STACK_DURATION = 18
Arcane.COOLDOWN = 6 -- of Arcane Wrath and talented Fire Blast, from the end of the cast
Arcane.WORTH_FILLING = 1 -- seconds

local FIRE = { pyro = true, fireblast = true, scorch = true, fireball = true, flamestrike = true }
Arcane.FIRE = FIRE

local function can(s, key)
	if s.noFire and FIRE[key] then return false end
	return s.ids[key] and s.ready[key] ~= false and not s.poor[key]
end

local function filler(s)
	-- Exact mana is hidden, so "low" means Arcane Blast can't be paid for.
	local low = s.cheapFiller or s.poor.blast
	if can(s, "scorch") and not (low and can(s, "fireball")) then return "scorch" end
	if can(s, "fireball") then return "fireball" end
end

-- With one spot to click, left-click has a fixed next spell. Procs come first, because
-- they have their own click, and otherwise the icon shows what left-click will do.
local function pickForClicks(s)
	local step = s.sequence[s.step]
	if s.aoe then
		if can(s, "flamestrike") and not s.flamestrikeUp and not s.moving then return "flamestrike" end
		if can(s, "explosion") then return "explosion" end
	end
	if s.heat >= 3 and can(s, "pyro") then return "pyro" end
	if s.barrage and can(s, "missiles") and not (step == "fireblast" and can(s, step)) then return "missiles" end

	-- Left-click can't skip a spell. When its turn would mean standing around, fill the
	-- time with Arcane Blast, which has its own click and doesn't move the order on.
	local stuck = s.far[step] or (s.ready[step] == false and (s.cooldownLeft[step] or 0) > Arcane.WORTH_FILLING)
	if stuck and can(s, "blast") and not s.far.blast then return "blast" end
	return step
end

function Arcane.Pick(s)
	if s.sequence then return pickForClicks(s) end

	-- Presence of Mind makes the next cast instant, so spend it on a slow spell.
	if s.pom then
		if can(s, "wrath") then return "wrath" end
		if can(s, "pyro") then return "pyro" end
		if can(s, "blast") then return "blast" end
	end

	if s.heat >= 3 and can(s, "pyro") then return "pyro" end
	if can(s, "fireblast") then return "fireblast" end

	if s.aoe then
		if can(s, "flamestrike") and not s.flamestrikeUp and not s.moving then return "flamestrike" end
		if can(s, "explosion") then return "explosion" end
	end

	if s.barrage and can(s, "missiles") then return "missiles" end
	-- The bonus counts when the cast lands, so the stacks have to last that long.
	if s.stacks >= math.min(s.wrathStacks, s.maxStacks) and can(s, "wrath")
		and (s.stacks == 0 or s.stacksLeft > s.time.wrath) then return "wrath" end
	if s.stacks < s.maxStacks and can(s, "blast") then return "blast" end
	if s.burn and can(s, "blast") then return "blast" end
	return filler(s) or (can(s, "blast") and "blast") or nil
end

-- What the fight looks like after a spell has been cast, which takes the given seconds. Used for the "next" icon
-- and to look past the cast that is already in progress.
function Arcane.Apply(s, key, seconds)
	local n = {}
	for k, v in pairs(s) do n[k] = v end
	n.ready = {}
	for k, v in pairs(s.ready) do n.ready[k] = v end

	n.cooldownLeft = {}
	for k, v in pairs(s.cooldownLeft) do n.cooldownLeft[k] = v - (seconds or s.time[key]) end
	n.stacksLeft = s.stacksLeft - (seconds or s.time[key])
	if n.stacksLeft <= 0 then n.stacks, n.stacksLeft = 0, 0 end

	if s.sequence and key == s.sequence[s.step] then
		n.step = s.step % #s.sequence + 1
	end

	if key == "blast" then
		if n.stacks == 0 then n.stacksLeft = Arcane.STACK_DURATION end
		n.stacks = math.min(n.stacks + 1, Arcane.MAX_STACKS)
	elseif key == "missiles" then
		n.barrage = false
	elseif key == "pyro" then
		n.heat = 0
	elseif key == "fireblast" then
		n.heat = math.min(s.heat + 1, 3)
		n.ready.fireblast = false
		n.cooldownLeft.fireblast = Arcane.COOLDOWN
	elseif key == "flamestrike" then
		n.flamestrikeUp = true
	elseif key == "wrath" then
		n.ready.wrath = false
		n.cooldownLeft.wrath = Arcane.COOLDOWN
	end
	if key == "blast" or key == "pyro" or key == "wrath" or key == "fireball" or key == "scorch"
		or key == "flamestrike" then
		n.pom = false
	end
	return n
end

-- Cooldowns to press together with the rotation. Returns a set of keys.
function Arcane.Cooldowns(s)
	local use = {}
	if not s.inCombat then return use end
	if can(s, "power") and s.stacks >= math.min(s.powerStacks, s.maxStacks) then
		use.power = true
	end
	if can(s, "pom") and not s.pom and not s.aoe and can(s, "wrath")
		and (s.powerActive or not s.ids.power or not s.ready.power) then
		use.pom = true
	end
	if s.poor.blast then
		if s.gemReady and s.useGem ~= false then
			use.gem = true
		elseif can(s, "evocation") and not s.powerActive then
			use.evocation = true
		end
	end
	return use
end
