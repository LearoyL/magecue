# Arcane mage priority, WoW Forever level 60

Checked 25 December 2026, patch 1.60.1, after the December 22 mage tuning.
Build: 32/16/3 "Arcane Fire" (guides: Mobalytics, talentsforever). I did not read talents from the logs.

Evidence tags: [LOG] counted in Warcraft Logs casts, [GUIDE] from written guides, [DATA] Wowhead spell data, [GUESS] my judgement, [SIM] Learoy's MythicSim runs.

## Single-target priority (recheck after every cast)

| # | Press | When | Evidence |
|---|---|---|---|
| 1 | Pyroblast 18809 | Heating Up at 3 stacks (cast is 1.5 sec) | GUIDE; LOG: 83 of 86 Pyroblasts took 1.5 sec or less, the other 3 were instant |
| 2 | Fire Blast 10199 | Off cooldown | GUIDE; LOG: median gap 7.2 sec on a 6 sec cooldown |
| 3 | Arcane Missiles 25345 if known, else 10212 | Missile Barrage is up | GUIDE; LOG: median 1.5 sec after the proc, and never channelled without it |
| 4 | Arcane Blast 1239700 | 0 or 1 Arcane Blast stacks | LOG |
| 5 | Arcane Wrath 1326082 | Off cooldown at 2 or more stacks | SIM: best of 2, 3 and 4; LOG is mixed from 2 stacks up |
| 6 | Arcane Blast 1239700 | Under 4 stacks | GUIDE and LOG |
| 7 | Filler: Scorch 10207, or Fireball rank 1 (133) to save mana | 4 stacks, everything else on cooldown | LOG: both are used, see below |

Fire-immune target: drop 1, 2 and the Fire filler. [GUIDE]

### Arcane Wrath or Arcane Blast first?
Guides disagree. Wrath-or-Blast choices with Wrath ready and no Missile Barrage, all 10 parses together [LOG]:

| Blast stacks | Chose Blast | Chose Wrath |
|---|---|---|
| 0 | 31 | 9 |
| 1 | 30 | 8 |
| 2 | 34 | 27 |
| 3 | 21 | 13 |
| 4 | 13 | 13 |

Players clearly build first at 0-1 stacks. From 2 up it is mixed and differs by player (one used Wrath only at 4 stacks, another at any count).
Final default: 2 stacks, tested on December 26 (see "Wrath at 2, 3 or 4 stacks"). It was briefly 4, copied from the sim's preset before it was tested. Keep it a setting.

### How often each spell is cast [LOG]

Added after Learoy questioned the Wrath rate. They were right: the first version of rule 5 pushed Wrath nearly every cooldown.

| Player | Fight | Blast | Wrath | Fire Blast | Missiles (channels) | Pyroblast | Filler | Wraths/min |
|---|---|---|---|---|---|---|---|---|
| Fox Two | 2:14 | 19 | 8 | 18 | 8 | 7 | 0 | 3.6 |
| Weedzard Fm | 3:05 | 35 | 7 | 26 | 14 | 11 | 0 | 2.3 |
| Musc Scuzza | 2:53 | 23 | 6 | 23 | 7 | 10 | 2 | 2.1 |
| Bing Qilin | 1:55 | 25 | 1 | 17 | 12 | 7 | 1 | 0.5 |
| Tethal Pwns | 3:20 | 28 | 10 | 28 | 17 | 12 | 1 | 3.0 |
| Aristhotle Forever | 3:28 | 30 | 14 | 29 | 12 | 11 | 5 | 4.0 |
| Ad Block | 2:42 | 19 | 8 | 16 | 9 | 6 | 6 | 3.0 |
| Ayumu Uehara | 2:44 | 24 | 12 | 20 | 14 | 9 | 2 | 4.4 |
| Marsartemis Exo | 2:34 | 27 | 8 | 18 | 11 | 7 | 2 | 3.1 |
| Melvin Dinkwobble | 2:13 | 29 | 5 | 15 | 10 | 6 | 2 | 2.3 |
| **Total** | 27:08 | 259 | 79 | 210 | 114 | 86 | 21 | 2.9 |
| **Per minute** | | 9.5 | 2.9 | 7.7 | 4.2 | 3.2 | 0.8 | |

- Median gap between two Wraths: 14.9 sec (69 gaps), or 14.2 sec leaving out gaps with Arcane Explosion in them.
- Median Arcane Blasts between two Wraths: 2 (average 3.3 Blasts per Wrath cast). Most common count: 2, then 3, then 4.
- Range is wide: Bing Qilin cast it once in 1:55, Ayumu Uehara 12 times in 2:44. Both ranked first on their boss, so the logs do not show which rate is better.
- Four of these fights include 12 or more Arcane Explosions, which lowers every single-target rate a little.

Fixed order: see the sim section below.

### Learoy's own sims [SIM]
MythicSim, WoW Forever 1.60.1, level 60 troll, 32/16/3, single target, 4 min +/- 30 sec, 3,000 runs each.
b9e502e4: 752.1 DPS (Sorcerer's Belt). 53cd7f93: 751.4 DPS (Magician's Cord). Settings and other gear match; the gap is inside the +/- 1.1 error, so the belts tie.

| Per minute | Blast | Wrath | Fire Blast | Missiles (channels) | Pyroblast | Scorch |
|---|---|---|---|---|---|---|
| Sims | 10.4 | 1.7 | 7.7 | 4.2 | 3.5 | 3.6 |
| Top logs | 9.5 | 2.9 | 7.7 | 4.2 | 3.2 | 0.8 (all fillers) |

The sim follows a preset rule list, so 1.7 Wraths a minute is the result of its rules, not proof that they are best. Its main rules, in order:
1. Pyroblast at 3 Heating Up if Fire Blast is ready within 1.5 sec, Heating Up is about to expire, or Arcane Blast is at 4 stacks.
2. Fire Blast if Heating Up is under 3.
3. Arcane Missiles on Missile Barrage.
4. Evocation under 15% mana with 20+ sec left.
5. Arcane Blast if there are no stacks; then cooldowns; then Arcane Blast to 4 stacks while holding 3 Heating Up.
6. Presence of Mind at 4 stacks, into Pyroblast (top logs mostly used Wrath, 8 of 10).
7. Arcane Wrath at 4 stacks, or 3 under 30% mana, or 2 under 20%, if the stacks outlast the cast.
8. Scorch under the same conditions, else Arcane Blast.
Precast is Pyroblast 7.5 sec before the pull. The rules treat 3+ targets separately.

Suggested fixed order [GUESS built from SIM and LOG]: Fire Blast, Arcane Blast x3, Fire Blast, Arcane Blast, Arcane Wrath, Scorch.
About 13.7 sec before procs. My estimate with procs at full uptime: 13 Blasts, 3.2 Wraths, 6.5 Fire Blasts, 3.2 Scorches a minute. Without the Scorch it is about 14.5 Blasts and 3.6 Wraths, above both sims and logs.

### Wrath at 2, 3 or 4 stacks [SIM]
Learoy's mage (b9e502e4 gear), single target, 4 min, 10,000 runs each, same seed. Only the main Wrath rule changed.
https://www.mythicsim.com/wow-forever/compare/07536cba-7c9f-4961-b4b3-eeaa06b91f3f

| Wrath from | DPS | Against 4 stacks | Wraths/min | Blasts/min | Scorches/min |
|---|---|---|---|---|---|
| 2 stacks | 756.1 | +0.61% (+/- 0.23) | 2.4 | 10.0 | 3.0 |
| 3 stacks | 753.9 | +0.32% (+/- 0.23) | 2.0 | 10.3 | 3.3 |
| 4 stacks (preset) | 751.5 | baseline | 1.7 | 10.4 | 3.6 |

2 stacks is a real but tiny gain, about 5 DPS. Mana spent is almost the same. 1 stack and MageCue's fixed click order were not tested. Other gear could change the result.

### Filler
Rarely pressed: about 20 casts in 10 fights. Five players used Fireball rank 1, three used Scorch (one of them a low rank, 8445), two used neither. Nobody used Frostbolt. [LOG]
Default to Scorch (more damage per cast [DATA: 190-223 vs 16-25]); switch to Fireball rank 1 (30 mana vs 150) when low.

## Opener
1. Precast Arcane Wrath or Arcane Blast. LOG: first logged cast was Blast for 4, Wrath for 3, and Pyroblast, Fire Blast or Flamestrike for 1 each.
2. Fire Blast as the precast finishes.
3. Arcane Blast to 2-4 stacks.
4. Arcane Power + racial + trinket + Major Spellblasting Potion once stacks are up, ideally with Missile Barrage ready.
5. Spend Missile Barrage, Presence of Mind into Arcane Wrath, then the normal list.

## Cooldowns
- Arcane Power 12042 (3 min cooldown, 15 sec, +30% damage and mana cost [DATA]): LOG: 7 of 11 uses had Missile Barrage up, 10 of 11 had 2+ stacks, 6 of 10 players used it in the first 15 sec.
- Presence of Mind 12043 (3 min): LOG: 8 of 10 went into Arcane Wrath, 2 into Pyroblast. Suggest it inside Arcane Power with Wrath ready.
- Evocation 12051 (8 sec channel, 8 min): GUIDE: under about 15% mana with 20+ sec left. LOG: 3 of 10 used it, at 1:12, 2:29 and 2:54.
- Mana gem / potion / rune: as soon as the full restore fits. GUIDE; LOG: gems and potions used from about 0:10 on.

## Mechanics [DATA]
| Effect | Buff ID | Talent ID | Details |
|---|---|---|---|
| Arcane Blast stacks | 400573 | 400574 | Max 4. 18 sec from the FIRST stack, never refreshes, then drops to 0. +12% Intellect as spell damage and +100% Blast cost per stack |
| Heating Up | 400625 | 400624 | 20 sec, max 3. Pyroblast cast -25% per stack. Fire Blast hit gives 1, crit gives 2; crits from Scorch, Fireball give 1 |
| Missile Barrage | 400589 | 400588 | 15 sec. 40% from Arcane Blast, 20% from Wrath, Fireball, Frostbolt. Missiles free, 2.5 sec channel. Consumed when the channel starts (GUIDE) |

- Arcane Wrath is ranked: 1326079 (lvl 25), 1326080 (36), 1326081 (48), **1326082 (60)**. Guides quote the rank 1 ID.
- Arcane Missiles ticks log as 10274; that is not the castable spell.
- Fire Blast is 8 sec, 6 sec with Improved Fire Blast 11078. Wrath is 3.5 sec cast, 6 sec cooldown.
- Eureka! (gnome) 1259817, Blood Fury 20572, Berserking 20554. Major Spellblasting Potion logs as 1251932.

## AoE
Flamestrike 10216 (one active at a time, 8 sec), then Arcane Explosion 10202, still pressing Fire Blast on cooldown and Pyroblast at 3 stacks.
LOG: one parse only (Yurii Mage, Bandalar, 1,822 DPS), which did exactly this for most of the fight. Switch at 3+ targets in 10 yards [GUESS]; no source gives a number.

## Limits
- 10 single-target parses, all Hyjal Summit kills from December 23-24, from the top 4 on their boss. This shows what top players do, not proof it is optimal.
- Arcane Blast stack counts were worked out from cast order and the 18 sec timer. Mana was not read.
- Blizzard says more mage changes are expected in January.

## Sources
Logs (forever.warcraftlogs.com/reports/...): ZvBKjpCGPyMdJXAz fight 35 (Ad Block), qGPwkVCDQB46tyLN 77 (Marsartemis Exo), AH7Z3ayjN1Xcwv4P 38 (Bing Qilin), 68DNpw7XLbRfAnH9 49 (Weedzard Fm), MTgnph4PxGQRr1jt 34 (Tethal Pwns), 3VFK91gJ4hHBmZPv 14 (Fox Two), pvA6GTzmfk2ZVWcF 36 (Ayumu Uehara), 6XZRyGDFH8BjAb7g 16 (Musc Scuzza), rd6kgfVFambAXT1N 29 (Melvin Dinkwobble), X68AGjBm1MncvQWN 41 (Aristhotle Forever); AoE: Z1nmcLzp7RhGybjv 1 (Yurii Mage)
Guides: https://www.wowhead.com/forever/guide/classes/mage/arcane/rotation-cooldowns-pve-dps · https://www.method.gg/wow-forever/class-guides/arcane-mage/rotation-and-playstyle · https://www.icy-veins.com/wow-forever/arcane-mage-ranged-dps-pve-rotation-cooldowns-abilities · https://theforeverguides.com/classes/mage/arcane-rotation/ · https://conquestcapped.com/guides/wow-forever/wow-forever-arcane-mage-rotation/ · https://mobalytics.gg/wow-forever/classes/arcane-mage-guide
Tuning: https://us.forums.blizzard.com/en/wow/t/mage-tuning-incoming-december-22/2457893
