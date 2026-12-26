# Rotation helper approach for WoW Forever (checked 2026-12-25)

**Recommendation:** a small standalone addon with its own arcane priority list. It only displays the next button.

## The game
- WoW Forever launched 4 Nov 2026, level cap 60. Client 1.60.1, latest source build 71619 (22 Dec), `## Interface: 16001`.
- It uses the modern (Midnight 12.1.5-family) addon API, including "secret values". https://www.wowhead.com/news/wow-forever-will-have-addon-changes-from-midnight-382921

## Readable in combat
| Need | Status | Use |
|---|---|---|
| Own casts | Readable | `UNIT_SPELLCAST_*` for player |
| Cooldown ready | Times secret; `isActive`, `isOnGCD` never secret | `C_Spell.GetSpellCooldown` (isOnGCD only trustworthy during SPELL_UPDATE_COOLDOWN) |
| Mana amount | Secret by default | `IsSpellUsable` second return (out of mana), plus an estimate from casts |
| Own buffs | Hidden (`GetPlayerAuraBySpellID` gave a silent nil in tests with another mage proc, so nil does not mean absent) | see procs |
| Target health | Secret | do not use |
| Spell cost, cast time | No secret flag in the docs | `GetSpellPowerCost`, `GetSpellInfo().castTime` |

Source: Blizzard API docs, https://github.com/Gethe/wow-ui-source (branch forever).

## Procs
- **Glow events: do not rely on them.** A live probe (build 71037, frost mage) logged no `SHOW` or `GLOW_*` event and `IsSpellOverlayed` stayed false for Fingers of Frost. Missile Barrage and Heating Up were not tested, so this is likely but unproven for them. https://github.com/Spotnick2/GlassActionBars/blob/main/docs/FOREVER-PROBE.md
- **Cooldown Manager:** Mage Tracker and MageProcs say they read procs from Blizzard's Cooldown Manager in combat. MaxDps does this through `isActive` on the items of `BuffIconCooldownViewer` / `BuffBarCooldownViewer`, checking `issecretvalue`. It needs the Cooldown Manager on and the buff in Tracked Buffs. https://www.curseforge.com/wow/addons/mage-tracker , https://sheephappens.app/en/addons/ , https://github.com/kaminaris/MaxDps/blob/master/SecretHelper.lua
- **Inference (MageKit):** Missile Barrage = Arcane Missiles costs 0 while other damage spells still cost mana (if those are free too it is Clearcasting, so unknown). Heating Up stacks = Pyroblast cast time / Fireball cast time against a ratio learned out of combat, 25% per stack. Ignore these mid-cast and for 1.5 s after a spending cast. https://github.com/aydinfurkan/wow-addons (no licence file, so reuse the idea, not the code)
- **Arcane Blast stacks:** count own casts; all stacks drop 18 s after the first. https://www.curseforge.com/wow/addons/forever-arcane-blast-tracker
- **Display only:** Blizzard's AuraContainer can show an icon while a buff is up, but addon code cannot read the result, so it cannot drive a priority list.
- IDs used by those addons: Arcane Blast 400574 (debuff 400573), Missile Barrage 400589, Heating Up 400625, Clearcasting 12536, Presence of Mind 12043. Spells have ranks: resolve the known rank.

## Blizzard's Assisted Combat
The API exists, but TOA Rotation Helper reports `C_AssistedCombat.IsAvailable()` = false, "WRONG_WORLD_STATE_EXPRESSION", with no rotation spells (Nov 2026, priest). Not confirmed on a mage. Check `IsAvailable()` and treat it as absent. https://github.com/toaweb-development/toarotationhelper (MIT)

## Options compared
| Option | Verdict |
|---|---|
| Standalone addon | Best: can combine cast tracking, cooldown flags and proc checks |
| WeakAuras style | WeakAuras does not run on Forever; replacements can show auras but not decide from hidden ones. https://www.icy-veins.com/wow-forever/news/no-weakauras-in-wow-forever-heres-what-to-use-instead/ |
| MaxDps | Closest existing option, updated 21 Dec, lists arcane mage. When mana is hidden it treats it as unlimited, a poor fit for a mana-bound spec |
| Hekili Forever | Lists arcane mage; last version found 0.3.0, 22 Oct, before launch |
| Forever Rotation / Rotation Helper Forever | Support mage; authors tested mainly other classes; neither explains proc detection |

## In-game checks still needed
1. In combat with each proc up, print cost of Arcane Missiles and cast times of Pyroblast and Fireball, with `issecretvalue`.
2. Same moment: `IsSpellOverlayed` for both spells, and Cooldown Manager `isActive`.
3. `/dump C_AssistedCombat.IsAvailable()` on the mage.

Risk: Blizzard can hide more data in any patch, so keep each proc check separate and let it return "unknown".

## Blizzard's rules
- Blizzard's stated aim is that addons should not give a competitive advantage in combat, and it names addons that "drive combat decisions and recommendations" as what the hidden data is meant to curb. The article names no penalty for them. https://news.blizzard.com/en-us/article/24246290/combat-philosophy-and-addon-disarmament-in-midnight
- Rotation helpers for Forever are openly listed on CurseForge. Reading procs indirectly goes against the spirit of the change, so a patch may close it.
- Keep the addon display only: no pressing buttons, no one-button macro.
