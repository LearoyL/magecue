local _, ns = ...

-- Highest rank first. The first rank the player knows is the one shown.
-- If none of the listed ranks is known, the spell is looked up by name, so a
-- new rank still works before this table is updated.
ns.SPELLS = {
	blast     = { 1239700, 400574 },                                           -- Arcane Blast
	wrath     = { 1326082, 1326081, 1326080, 1326079 },                        -- Arcane Wrath
	missiles  = { 25345, 10212, 10211, 8417, 8416, 5145, 5144, 5143 },         -- Arcane Missiles
	pyro      = { 18809, 12526, 12525, 12524, 12523, 12522, 12505, 11366 },    -- Pyroblast
	fireblast = { 10199, 10197, 8413, 8412, 2138, 2137, 2136 },                -- Fire Blast
	scorch    = { 10207, 10206, 10205, 8446, 8445, 8444, 2948 },               -- Scorch
	fireball  = { 133 },                                                       -- Fireball, rank 1 on purpose: cheap filler
	flamestrike = { 10216, 10215, 8423, 8422, 2121, 2120 },                    -- Flamestrike
	explosion = { 10202, 10201, 8439, 8438, 8437, 1449 },                      -- Arcane Explosion
	power     = { 12042 },                                                     -- Arcane Power
	pom       = { 12043 },                                                     -- Presence of Mind
	evocation = { 12051 },                                                     -- Evocation
}

ns.AURAS = {
	heating = { 400625 },         -- Heating Up
	barrage = { 400589, 400588 }, -- Missile Barrage: buff, talent
}

-- Conjured mana gems, best first.
ns.GEMS = { 8008, 8007, 5513, 5514 }

ns.ids = {}    -- key -> spell ID to show and query
ns.byName = {} -- localized spell name -> key

function ns.ResolveSpells()
	wipe(ns.ids)
	wipe(ns.byName)
	for key, ranks in pairs(ns.SPELLS) do
		local name
		for _, id in ipairs(ranks) do
			local info = C_Spell.GetSpellInfo(id)
			name = name or (info and info.name)
			if not ns.ids[key] and C_SpellBook.IsSpellKnown(id) then
				ns.ids[key] = id
			end
		end
		if not ns.ids[key] and name then
			local info = C_Spell.GetSpellInfo(name)
			if info and C_SpellBook.IsSpellKnown(info.spellID) then
				ns.ids[key] = info.spellID
			end
		end
		if name then
			ns.byName[name] = key
		end
	end
end
