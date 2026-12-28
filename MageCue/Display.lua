local _, ns = ...

local MEDIA = "Interface\\AddOns\\MageCue\\Media\\"
local COOLDOWN_KEYS = { "power", "pom", "gem", "evocation" }
local UPDATE_RATE = 0.05

local root, main, nextIcon, status
local cooldowns, pips = {}, {}

local BAR_BINDINGS = {
	{ 1, "ACTIONBUTTON" }, { 61, "MULTIACTIONBAR1BUTTON" }, { 49, "MULTIACTIONBAR2BUTTON" },
	{ 25, "MULTIACTIONBAR3BUTTON" }, { 37, "MULTIACTIONBAR4BUTTON" }, { 145, "MULTIACTIONBAR5BUTTON" },
	{ 157, "MULTIACTIONBAR6BUTTON" }, { 169, "MULTIACTIONBAR7BUTTON" },
}

local COLORS = {
	arcane = { 0.788, 0.545, 1 },
	proc = { 0.883, 0.75, 1 },
	gold = { 1, 0.824, 0.353 },
	red = { 1, 0.333, 0.282 },
}

local keyCache = {}
local MODIFIERS = { { "SHIFT%-", "S" }, { "CTRL%-", "C" }, { "ALT%-", "A" }, { "MOUSEWHEELUP", "WU" },
	{ "MOUSEWHEELDOWN", "WD" }, { "BUTTON", "M" }, { "NUMPAD", "N" } }

local function findKey(spellID)
	local slots = C_ActionBar.FindSpellActionButtons(spellID)
	for _, slot in ipairs(slots or {}) do
		for _, bar in ipairs(BAR_BINDINGS) do
			local index = slot - bar[1] + 1
			if index >= 1 and index <= 12 then
				local key = GetBindingKey(bar[2] .. index)
				if key then
					for _, m in ipairs(MODIFIERS) do key = key:gsub(m[1], m[2]) end
					return key
				end
			end
		end
	end
	return ""
end

local function keybindFor(spellID)
	keyCache[spellID] = keyCache[spellID] or findKey(spellID)
	return keyCache[spellID]
end

-- The artwork is 256 px with the icon window in its middle 128 px, so every
-- piece is drawn at twice the icon size.
local function addArt(f, size, file, layer, level, color, blend)
	local t = f:CreateTexture(nil, layer, nil, level)
	t:SetPoint("CENTER")
	t:SetSize(size * 2, size * 2)
	t:SetTexture(MEDIA .. file .. ".tga")
	if color then t:SetVertexColor(unpack(color)) end
	if blend then t:SetBlendMode(blend) end
	return t
end

local function createIcon(parent, size, color, accent, accentColor, keySize, keyY)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(size, size)
	f.glow = addArt(f, size, "icon_glow", "BACKGROUND", 1, color, "ADD")
	f.accent = addArt(f, size, accent, "BACKGROUND", 2, accentColor)
	f.glow:Hide()
	f.accent:Hide()

	f.icon = f:CreateTexture(nil, "ARTWORK", nil, 0)
	f.icon:SetAllPoints()
	f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	local mask = f:CreateMaskTexture()
	mask:SetPoint("CENTER")
	mask:SetSize(size * 2, size * 2)
	mask:SetTexture(MEDIA .. "icon_mask.tga", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	f.icon:AddMaskTexture(mask)

	f.blocked = addArt(f, size, "icon_blocked", "ARTWORK", 1, COLORS.red)
	f.blocked:Hide()
	addArt(f, size, "icon_border", "ARTWORK", 2)
	f.inlay = addArt(f, size, "icon_sweep", "ARTWORK", 3, color)

	f.key = f:CreateFontString(nil, "OVERLAY")
	f.key:SetFont(MEDIA .. "BarlowCondensed-Bold.ttf", keySize, "OUTLINE")
	f.key:SetPoint("CENTER", 0, keyY)
	return f
end

local function setSpell(f, spellID, showKey, label)
	if f.spellID ~= spellID then
		f.spellID = spellID
		f.icon:SetTexture(spellID and C_Spell.GetSpellTexture(spellID))
	end
	local key = label or spellID and showKey and keybindFor(spellID) or ""
	f.key:SetText(key)
	if f.plate then
		f.plate:SetShown(key ~= "")
		f.plate:SetWidth(#key > 5 and 88 or #key > 2 and 72 or 56)
	end
end

local function highlight(f, on)
	f.glow:SetShown(on)
	f.accent:SetShown(on)
end

-- Shared with the clickable buttons, which use the arcane look at another size.
ns.UI = {
	PlaceDisplay = function(f)
		local db = MageCueDB
		f:SetSize(200, 220)
		f:SetScale(db.scale)
		f:ClearAllPoints()
		f:SetPoint(db.point or "CENTER", UIParent, db.point or "CENTER", db.x or 0, db.y or -80)
	end,
	SetSpell = setSpell,
	Highlight = highlight,
	CreateIcon = function(parent, size, keySize, keyY)
		return createIcon(parent, size, COLORS.arcane, "icon_proc", COLORS.proc, keySize, keyY)
	end,
}

function ns.ApplyLayout()
	local db = MageCueDB
	ns.UI.PlaceDisplay(root)
	root.content:SetAlpha(db.opacity)
	local movable = db.enabled and db.showDisplay and ns.state.unlocked
	root:EnableMouse(movable)
	root.mover:SetShown(movable)
end

-- One of the two sweeps on the big icon. The artwork is twice the icon size, like the rest.
local function addSweep(parent, size, file, filling, r, g, b, a)
	local sweep = CreateFrame("Cooldown", nil, parent, "CooldownFrameTemplate")
	sweep:ClearAllPoints()
	sweep:SetPoint("CENTER")
	sweep:SetSize(size * 2, size * 2)
	sweep:SetSwipeTexture(MEDIA .. file .. ".tga")
	sweep:SetSwipeColor(r, g, b, a)
	sweep:SetReverse(filling)
	sweep:SetDrawEdge(false)
	sweep:SetDrawBling(false)
	sweep:SetHideCountdownNumbers(true)
	sweep.noCooldownCount = true -- keeps cooldown text addons from putting numbers on it
	return sweep
end

-- Shows how long until the spell can be pressed: the rest of the current cast or channel,
-- or else of the global cooldown. The length of a cooldown is secret in combat, so it goes
-- straight from the game to the sweep. Whether there is one is not secret.
local function showBusy(spellID)
	local start, finish = ns.CastTimes()
	local cooldown = spellID and C_Spell.GetSpellCooldown(spellID)
	local busy = MageCueDB.showBusy and (start ~= nil or cooldown ~= nil and cooldown.isActive)
	local duration = busy and not start and C_Spell.GetSpellCooldownDuration(spellID)
	for _, sweep in ipairs(main.sweeps) do
		if busy and start then
			sweep:SetCooldown(start, finish - start)
		elseif duration then
			sweep:SetCooldownFromDurationObject(duration)
		else
			sweep:Clear()
		end
	end
	main.inlay:SetAlpha(busy and 0.3 or 1)
end

local function hasTarget()
	return UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target")
end

local function update()
	local db = MageCueDB
	local fighting = UnitAffectingCombat("player")
	local target = hasTarget()
	local active = target or fighting
	if UnitIsDeadOrGhost("player") or (db.onlyInCombat and not fighting) or not db.enabled then active = false end
	root.content:SetShown(active and db.showDisplay)
	if not active then
		ns.UpdateButtons(nil, {})
		return
	end

	local now, after, use, wait, click = ns.Recommend()
	if wait then use = {} end
	local s = ns.state
	ns.UpdateButtons(not wait and now or nil, use)
	main:SetShown(now ~= nil)
	main:SetAlpha(wait and 0.35 or 1)
	setSpell(main, now, db.showKeybinds, click)
	if not ns.Try(showBusy, now) then main.sweeps = {} end
	local inRange = now and target and C_Spell.IsSpellInRange(now, "target")
	local blocked = db.showRange and inRange == false
	local shade = blocked and 0.6 or 1
	main.icon:SetVertexColor(shade, shade, shade)
	main.icon:SetDesaturated(blocked)
	main.blocked:SetShown(blocked)
	main.inlay:SetVertexColor(unpack(blocked and COLORS.red or COLORS.arcane))
	local proc = db.showGlow and not wait and not blocked and now ~= nil
		and ((s.barrage and now == ns.ids.missiles) or (s.heat >= 3 and now == ns.ids.pyro))
	highlight(main, proc)
	if proc then
		local pulse = 0.8 + 0.2 * math.cos(GetTime() * 2 * math.pi / 0.8)
		main.glow:SetAlpha(pulse)
		main.accent:SetAlpha(pulse)
	end

	nextIcon:SetShown(db.showNext and after ~= nil)
	setSpell(nextIcon, after, db.showKeybinds)

	for i, pip in ipairs(pips) do
		pip:SetShown(db.showStacks and i <= s.stacks)
		pip.empty:SetShown(db.showStacks and i > s.stacks)
	end

	for _, key in ipairs(COOLDOWN_KEYS) do
		local f = cooldowns[key]
		local ready
		if key == "gem" then
			f:SetShown(db.showCooldowns and db.useGem and s.gem ~= nil)
			if s.gem then f.icon:SetTexture(C_Item.GetItemIconByID(s.gem)) end
			ready = s.gemReady
		else
			local id = ns.ids[key]
			f:SetShown(db.showCooldowns and db[ns.COOLDOWN_SETTINGS[key]] and id ~= nil)
			if id then setSpell(f, id, db.showKeybinds) end
			ready = s.ready[key]
		end
		f.icon:SetDesaturated(not ready)
		f:SetAlpha(use[key] and 1 or ready and 0.6 or 0.3)
		highlight(f, use[key] or false)
	end

	status:SetText((wait and "Wait " or "") .. (s.aoe and "AoE " or "") .. (s.burn and "Burn " or "") .. (s.noFire and "No fire" or ""))
end

function ns.CreateDisplay()
	root = CreateFrame("Frame", "MageCueFrame", UIParent)
	root:SetMovable(true)
	root:SetClampedToScreen(true)
	root:RegisterForDrag("LeftButton")
	root:SetScript("OnDragStart", root.StartMoving)
	root:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local point, _, _, x, y = self:GetPoint()
		MageCueDB.point, MageCueDB.x, MageCueDB.y = point, x, y
		ns.ApplyLayout()
		ns.LayoutClickIcon()
	end)
	root.mover = root:CreateTexture(nil, "BACKGROUND")
	root.mover:SetAllPoints()
	root.mover:SetColorTexture(0, 0, 0, 0.35)

	root.content = CreateFrame("Frame", nil, root)
	root.content:SetAllPoints()

	main = createIcon(root.content, 64, COLORS.arcane, "icon_proc", COLORS.proc, 26, -38)
	main:SetPoint("CENTER", 0, 20)
	main.key:SetFont(MEDIA .. "BarlowCondensed-Bold.ttf", 26, "")
	main.sweeps = {}
	ns.Try(function()
		local r, g, b = unpack(COLORS.arcane)
		main.sweeps = {
			addSweep(main, 64, "icon_mask", false, 0, 0, 0, 0.7),
			addSweep(main, 64, "icon_sweep", true, r, g, b, 1),
		}
	end)
	local labels = CreateFrame("Frame", nil, main) -- keeps the key above the sweeps
	labels:SetAllPoints()
	labels:SetFrameLevel(main:GetFrameLevel() + 5)
	main.key:SetParent(labels)
	main.plate = labels:CreateTexture(nil, "OVERLAY", nil, -1)
	main.plate:SetSize(56, 28)
	main.plate:SetPoint("CENTER", 0, -38)
	main.plate:SetTexture(MEDIA .. "key_plate.tga")

	nextIcon = createIcon(root.content, 36, COLORS.arcane, "icon_proc", COLORS.proc, 17, -32)
	nextIcon:SetPoint("CENTER", main, 97, -6)
	nextIcon.icon:SetVertexColor(0.72, 0.72, 0.72)
	nextIcon.inlay:SetAlpha(0.45)
	nextIcon.key:SetTextColor(0.86, 0.86, 0.92)

	for i = 1, ns.Arcane.MAX_STACKS do
		local function piece(file)
			local t = root.content:CreateTexture(nil, "OVERLAY")
			t:SetSize(24, 24)
			t:SetPoint("CENTER", main, (i - 2.5) * 16, 50)
			t:SetTexture(MEDIA .. file)
			return t
		end
		local pip = piece("pip_full.tga")
		pip:SetVertexColor(unpack(COLORS.arcane))
		pip.empty = piece("pip_empty.tga")
		pips[i] = pip
	end
	for i, key in ipairs(COOLDOWN_KEYS) do
		local f = createIcon(root.content, 28, COLORS.gold, "icon_burst", COLORS.gold, 15, -25)
		f:SetPoint("CENTER", main, (i - 2.5) * 40, -84)
		f.key:SetTextColor(0.95, 0.9, 0.75)
		cooldowns[key] = f
	end
	status = root.content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	status:SetPoint("BOTTOM", main, "TOP", 0, 32)

	ns.ApplyLayout()

	local bindings = CreateFrame("Frame")
	bindings:RegisterEvent("UPDATE_BINDINGS")
	bindings:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
	bindings:SetScript("OnEvent", function() wipe(keyCache) end)

	local elapsed = 0
	root:SetScript("OnUpdate", function(_, dt)
		elapsed = elapsed + dt
		if elapsed < UPDATE_RATE then return end
		elapsed = 0
		update()
	end)
end
