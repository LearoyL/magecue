# MageCue display spec

Files are in `Media/`, load from `Interface\AddOns\MageCue\Media\`. All TGA: 32-bit, uncompressed, straight alpha.
Not yet loaded in the game client; the mockup images were composited from these same files with multiply-tint and additive blending.

## One rule for the 256 px set
Every `icon_*` file is 256x256 and the icon window is the middle 128 px.
So draw each at **2x the icon size, centred on the icon** (64 px icon -> 128x128 texture). Never SetAllPoints(icon).
`SetVertexColor` multiplies, so all tintable files are white or grey.

| File | Size | Layer (back to front) | Blend | Tint | Use |
|---|---|---|---|---|---|
| icon_glow | 256 | 1 | ADD, alpha 0.95 | spec for proc, gold for burst | proc, burst |
| icon_burst | 256 | 2 | BLEND | gold | burst: corner blades |
| icon_proc | 256 | 2 | BLEND | spec color mixed 45% to white | proc: side chevrons |
| (game spell icon) | icon size | 3 | BLEND | white | TexCoord 0.07-0.93, desaturate when blocked |
| icon_mask | 256 | mask on 3 | - | - | MaskTexture at 2x icon size, CLAMPTOBLACKADDITIVE wrap |
| icon_blocked | 256 | 4 | BLEND | red | blocked: slash |
| icon_border | 256 | 5 | BLEND | none | always, includes a soft drop shadow |
| icon_sweep | 256 | 6 | BLEND | state color | inlay in the border channel, see below |
| key_plate | 128x64 | 7 | BLEND | none | 56x28 at 64 px icon, 67x28 for 3+ characters |
| pip_empty / pip_full | 64 | 7 | BLEND | none / spec | 24x24 at 64 px icon |
| addon_icon | 64 | - | - | - | TOC IconTexture |

**icon_sweep does two jobs.** As a plain texture it is the colored inlay: alpha 1 when idle, 0.3 while the global cooldown or a cast runs.
As the Cooldown frame's swipe (`SetSwipeTexture(path)` + `SetSwipeColor(state color)`, Cooldown frame also at 2x icon size, `SetDrawEdge(false)`, `SetDrawBling(false)`, `SetHideCountdownNumbers(true)`) it drains around the border, so the icon itself is never darkened.

## Colors
| Name | Hex | r, g, b |
|---|---|---|
| arcane | #C98BFF | 0.788, 0.545, 1.000 |
| fire | #FF8A3D | 1.000, 0.541, 0.239 |
| frost | #63CCFF | 0.388, 0.800, 1.000 |
| burst gold | #FFD25A | 1.000, 0.824, 0.353 |
| blocked red | #FF5548 | 1.000, 0.333, 0.282 |

A new spec only needs its color.

## States (each has its own shape, so none relies on color)
- **press**: border + inlay in spec color.
- **proc**: add icon_glow + icon_proc. Pulse the pair's alpha 1 -> 0.6 -> 1 over 0.8 s.
- **burst** (Arcane Power, Presence of Mind, trinkets): inlay gold, add icon_glow + icon_burst. No pulse; pop scale 1.12 -> 1 over 0.15 s on entry.
- **blocked** (out of range, cannot cast): inlay red, icon desaturated and 0.6 bright, icon_blocked on.

The additive glow vanishes on snow, so keep the blades and chevrons on whenever the glow is.

## Layout at a 64 px main icon (offsets from its centre, y up; scale the whole parent frame)
| Element | Size | Offset |
|---|---|---|
| Main icon | 64 | 0, 0 |
| Key plate, key text | 56x28, font 26 | 0, -38 |
| Arcane Blast pips | 24 each | x = -24, -8, 8, 24; y = +50 |
| Next icon | 36, vertex color 0.72, inlay alpha 0.45 | +97, -6 |
| Next key text | font 17, #DCDCEB, outline | +97, -38 |
| Ready cooldown strip | 28, inlay gold, 40 px apart, centred | y = -84 |
| Strip key text | font 15, #F2E6BF, outline | y = -109 |

Default screen position: horizontally centred, just under the character.
Pips are for arcane only; hide them for other specs. If the stack count is unavailable, hide the row; do not show empty pips.

## Key text
`BarlowCondensed-Bold.ttf` (SIL Open Font License; ship `BarlowCondensed-OFL.txt` with it). White, no outline on the plate.
Shorten modifiers to one letter: Shift-4 -> S4, Ctrl-R -> CR, Alt-2 -> A2, Mouse Button 4 -> M4. If the spell is unbound, hide the plate.
