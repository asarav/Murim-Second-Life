# 2D presentation

The slice is drawn entirely in 2D. There is no 3D stage, no `Node3D` and no
`SubViewport`. Every outdoor plate, tile and sprite is cut from AI-drawn art
and snapped to the project palette; no procedural painter draws the
environment any more.

## Layers

| Layer | Node | Notes |
| --- | --- | --- |
| Sky and far mountains | `Backdrop` `TextureRect` | Drawn plate, 640×360 |
| Ground | `VillageGround` `Sprite2D` | 2× plate, 1792×1312, 1:1 detail |
| Props and buildings | `Sprite2D` per prop | Drawn references, keyed, snapped and scaled to the map cell |
| Actors | `AnimatedSprite2D` | 128×192 cell at 0.5 world scale |
| HUD | `CanvasLayer` | 640×360 design space, scaled to the window |

The base view is 640×360 shown at 1280×720, so one world unit is two screen
pixels. The cast is drawn at one art pixel per screen pixel: a 128×192 cell at
0.5 world scale is 128×192 screen pixels at the target resolution.

## Cast

- `tools/art/characters_hd.py` draws four directions by sixteen columns:
  idle 4, walk 6, life 3, turn 1, settle 2.
- The figure is about six heads tall. The face carries brows, a four-pixel eye
  with sclera, iris, pupil and catchlight, a nose shadow and a mouth. The hair
  has a fringe, strand lines, tapered side locks and a topknot. The robe has a
  crossed hanfu collar, a sash with a knot and hanging ends, wide sleeves with
  cuffs, a folded skirt and a hem band. Hands have fingers; boots have a toe,
  a strap and a sole.
- Every material uses a ten-value ramp from `tools/art/palette.py`. Shadows
  lean blue-violet and highlights lean warm gold; there are no grey ramps.
- The outline is a two-pixel soft edge at 150 and 50 alpha, not a hard
  one-pixel stair-step.
- Battle poses are six side-view frames in one row: idle, windup, strike,
  hurt, guard, victory.

## Backdrops

`tools/art/scenery.py` cuts every outdoor plate from an AI reference in
`assets/reference/` and snaps it to the palette:

| Plate | Reference | Size | Cut |
| --- | --- | --- | --- |
| `sky` | `scenery_sky.png` | 1280×692 | full frame |
| `hills` | `scenery_hills.png` | 1280×260 | ridge keyed out, sky cropped |
| `mist` | `scenery_mist.png` | 1280×170 | soft alpha from luminance |
| `battle` | `scenery_battle.png` | 640×360 | full frame, lifted for the dusk grade, plus the 关 plaque |
| `foreground` | `scenery_foreground.png` | 1280×360 | branches keyed out |

`scenery.sheet()` does the same for the animated strips: `grass` (4 frames),
`tree` (3), `water` (4) and `clouds` (4). `Scenery.swaying()` plays a strip and
leans it with the wind; `Scenery.animated()` plays a strip in place.

The battle gate keeps its identity: `_battle_plaque()` draws the 关 sign board on
the gatehouse beam after the plate is snapped, so the board and its frame use
palette colours and the glyph comes from the vendored serif subset. No sky,
hill, mist, water or cloud pixels are painted by code; the old gradient haze
band and the battle fog rectangle are gone.

## Battle

`BattleStage2D` is a `Control` with a drawn backdrop, a ground plate and two
`AnimatedSprite2D` combatants. It also carries a simple camera: `shake()` jolts
the control, `punch()` snaps a short zoom in and eases back, and
`focus_on(point, amount)` pushes toward a world point before settling with
`settle()`. Combat rules, turn order and the command bar are unchanged.

Techniques at `CUTIN_POWER` or above play a skill cut-in (`SkillCutin`): two ink
bands slide in, the technique's `brush_name` (`崩山掌` for `straight_palm`) is
drawn with the vendored OFL brush font, the scene holds, then the strike lands
with a camera punch and a `破` callout. The cut-in is skipped under
`DisplayServer.get_name() == "headless"` so tests stay instant. Brush characters
are real glyphs from `assets/fonts`; add a character to the subset before using
it.

## Palette

`PALETTE_VERSION` is 4. Twenty hue families each carry ten values, plus the
named roles the older art uses. `allowed_colors()` is the gate: a generated
pixel that is not in the table fails the asset check.

## Grade

`scripts/presentation/grade.gdshader` reads the screen through a
`BackBufferCopy` and applies lift, gamma, gain, saturation, a warm-cool split
and a vignette. `SceneGrade` holds one colour script per map:

- village: warm gold split, cool jade shadow, light vignette;
- inn: amber split, deep brown shadow, stronger vignette;
- battle: violet split with an ember rim.

The `WorldEnvironment` adds HDR 2D glow above the threshold, so lantern pools
and the sun bloom.

## Parallax

Four planes: sky 0.1, mid ridge 0.35, mist 0.6 and near foliage 0.9. The mist
plane sits at y 200 so its haze lands on the ridge line, and the cloud layer
drifts across the sky above it.

## Layers and motion

Every actor is five `AnimatedSprite2D` nodes under a `LayeredActor`: body
(`Sprite`), back sleeve (`Sleeve`), front arm (`FrontArm`), head (`Head`) and
weapon (`Weapon`). Each part has its own 16-column sheet. The body drives the
frame; every layer copies it, then moves on its own: bob and lean on the body,
cloth sway on the sleeve, arm swing on the front arm, a counter-bob on the
head, and a recoil impulse that lands on the front arm and the weapon.

## Still to do

- The inn interior plates (`inn_wall`, `inn_floor`, `inn_ceiling`) are still
  drawn in code. They are indoor art, so the outdoor pass did not touch them.
