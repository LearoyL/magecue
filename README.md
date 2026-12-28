# MageCue

A World of Warcraft Forever addon that shows an arcane mage which button to press next. You make every press yourself, and one click casts one spell.

Built for level 60 on client 1.60.1 (Interface 16001). It only runs on a mage.

## Install

1. Copy the `MageCue` folder (the one with `MageCue.toc` in it) into `World of Warcraft\_forever_\Interface\AddOns`.
2. Restart the game, or type `/reload` if you are updating.

## Clicking the big icon

The icon says which click to use.

| Click | Casts |
|---|---|
| Left | The next step of a fixed order: Fire Blast, Arcane Blast x3, Fire Blast, Arcane Blast, Arcane Wrath, Scorch |
| Alt + left | Arcane Blast, for when the next step is not ready |
| Right | Arcane Missiles |
| Shift + left | Pyroblast |
| Ctrl + left | Arcane Explosion |
| Ctrl + right | Flamestrike |

The icon is dark during a cast or the global cooldown. It clears and its border fills up until the next press counts.

Left-click the minimap button to turn MageCue on or off. Right-click it for settings.

## Commands

| Command | Does |
|---|---|
| `/mcue` | Opens the settings |
| `/mcue lock` | Lets you move things, then locks them again |
| `/mcue aoe` | Switches AoE mode |
| `/mcue burn` | Switches burn mode |
| `/mcue nofire` | Switches fire spells on or off |
| `/mcue reset` | Resets positions |
| `/mcue log` | Turns fight recording on or off |
| `/mcue debug` | Prints what MageCue sees right now |

## Fight recordings

MageCue records every fight: your casts and clicks, what it suggested, and your damage by spell. The game writes them to `WTF\Account\<account>\SavedVariables\MageCue.lua` when you `/reload` or log out. Only recent fights are kept.

## What is in here

- `MageCue/`: the addon, ready to copy into the game
- `art/`: the display's design notes and the scripts that drew the textures
- `docs/arcane-mage-priority.md`: the rotation, with the logs and sims behind it
- `docs/rotation-helper-approach.md`: what the game lets addons read in combat

The font in `MageCue/Media` is Barlow Condensed, under the SIL Open Font License (`BarlowCondensed-OFL.txt`).
