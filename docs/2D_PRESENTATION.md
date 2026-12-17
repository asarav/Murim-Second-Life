# 2D presentation

The slice is drawn entirely in 2D. Outdoor scenes include the village and the Qinghe Wilds; the wilds ground plate carries an 8-row (128 px) drawn sky band above the horizon, with the backdrop ridge/mist planes shifted to that horizon, a cloud-showing camera offset and a generated `theme_wilds.wav` ambience track. Petals and motes follow the active camera so they cover the view anywhere on the map. There is no 3D stage, no `Node3D` and no
`SubViewport`. Every outdoor and indoor plate, strip, sprite and portrait is cut
from AI-drawn art and snapped to the project palette; no procedural painter
draws the environment any more.

## Layers

| Layer | Node | Notes |
| --- | --- | --- |
| Sky and far mountains | `Backdrop` (`VillageBackdrop`) | Three drawn planes: sky 1280×692 at 0.1, ridge 1280×260 at 0.35, mist 1280×170 at 0.6 |
| Ground | `VillageGround` `Sprite2D` | 2× plate, 1792×1312, 1:1 detail, wrapped in a `CanvasTexture` with its derived normal and specular maps |
| Props and buildings | `Sprite2D` per prop | Drawn references, keyed, snapped and scaled to the map cell; wrapped in `CanvasTexture` with normal and specular maps |
| Actors | `AnimatedSprite2D` under `LayeredActor` | 128×192 cell at 0.5 world scale |
| HUD | `CanvasLayer` | 640×360 design space, scaled to the window |

The base view is 640×360 shown at 1280×720, so one world unit is two screen
pixels. The cast is drawn at one art pixel per screen pixel: a 128×192 cell at
0.5 world scale is 128×192 screen pixels at the target resolution.

## Cast

- `tools/art/chibi.py` builds each cast sheet from AI-drawn reference cells in
  `assets/reference/<id>_chibi_*.png`. The sheet is four directions by forty
  columns: idle 8, walk 12, life 8, turn 2, hurt 4, settle 6 (160 frames).
  Drawn keyframes are expanded with in-between cells built by whole-body
  transforms (foot-pivot lean, squash, shear and offsets) around the nearest key
  and snapped back to the palette, so every animated group has distinct poses
  with no repeated or static frame.
- Side art faces left by contract. The left row keeps every pose facing left;
  the right row is an exact horizontal mirror of the left row. Raw drawn action
  keys do not all face left, so each raw key declares its facing in
  `chibi.ATTACK_KEY_FACING` (`front`, `left`, `right` or `unused`); right-facing
  keys are mirrored, front keys stay on the down row, and side rows keep only
  side-profile keys. `chibi.facing_contract` records this per character in the
  manifest.
- Idle alternates the four drawn breathing keys with lifted and relaxed
  in-betweens. Walk builds twelve frames from four drawn stride keys (two
  contact, two passing), with a weighted down beat and a light drive beat per
  key, so opposite-foot contact and passing poses alternate through the loop.
- Life actions are a real eight-beat performance. Seo runs through her cleaned
  drawn palm strikes (side-profile keys only), the bandit scans left and right
  with his sword keys, the innkeeper sweeps a wipe across the counter and the
  disciple moves through a practice stance; views without curated action keys
  blend the character's own drawn landing and idle cells with lean and shear.
  Each character also runs a short life beat (`practice`, `scan`, `wipe`).
- Settle plays six beats around the drawn landing cell for the correct view
  (`settle_front`, `settle_side`, `settle_back`): landing, absorb, ease, rebound,
  rest and idle. Hurt has four recoil cells and turn has the quarter pose then
  the facing pose. The down-row hurt uses the drawn front hurt keys; side and
  back hurt derive their recoil from the row's own idle keys, so getting hit
  never switches the sprite to another view or drawing.
- `ActorGraphics` maps the forty-column layout at 7/16/10/14/12/12 fps (idle,
  walk, life, turn, hurt, settle). A legacy 22-column sheet falls back to the
  old 4/8/4/2/2/2 mapping, and a smaller sheet clamps every mode inside the
  texture width.
- The drawn keys come from the same palette-snapped source art as the base
  cells; `tools/art/characters_hd.py` keeps the code-drawn fallback only for a
  character with no reference art.
- Every material uses a ten-value ramp from `tools/art/palette.py`; shadows lean
  blue-violet and highlights lean warm gold. The outline is supplied by the
  drawn cells.

## Battle sheets

`tools/art/battle.py` builds one row of forty 128×192 cells per combatant:

| Columns | Frames | Pose | Source |
| --- | --- | --- | --- |
| 0–3 | 4 | idle | the field sheet's four side-view breathing keys |
| 4–9 | 6 | windup | the character's own side attack keys: ready, lift and coil |
| 10–19 | 10 | strike | raised, slash, follow-through and recover from the side attack keys |
| 20–23 | 4 | guard | a braced stance built from the same side attack baseline |
| 24–27 | 4 | hurt | four knock-back beats from the same side baseline |
| 28–31 | 4 | victory | the sheathed side idle keys with a proud rise |
| 32–39 | 8 | defeat | a progressive grounded topple from the side baseline |

Every battle pose is built from the same side-view chibi baseline as the field
sheet: the four `idle_side` keys, the clean side attack keys and whole-body
transforms (lean, squash, shear and offsets). The player's side attack keys are
sliced from `assets/reference/player_attack_strip.jpg`; the bandit uses his four
`bandit_chibi_attack_*` side cells. Enclosed paper wedges and the strip's floor
line are removed before the keys are used. Every side key is normalized to the
left-facing baseline before the poses are built: the player's strip panels and
the bandit's raw attack keys declare their facing in `battle.STRIP_FACING` and
`chibi.ATTACK_KEY_FACING`, and right-facing cells are mirrored. All idle,
windup, strike, guard, hurt and victory cells therefore face left like the idle
baseline. No cell switches to a separate full-size drawing, so face,
proportions, costume and palette stay constant through attack, guard, hurt,
victory and defeat. `scripts/presentation/battle_stage_2d.gd` mirrors only the
player (`flip_h = true`): the player stands on the left and must face right,
while the bandit on the right already faces left. No runtime rotation or stage
translation is used. The disciple keeps the jian and the bandit the dao: both
are sheathed in idle and victory, drawn for the attack poses. The stable item ID
`training_staff` is kept for save compatibility; the display name reads as the
disciple's jian. When a character has no field baseline, the sheet keeps the
legacy fallback mapping. The manifest records the frame count
(`characters_hd.battle_frame_count`), the weapon continuity contract, the
`baseline` reference cells with their SHA-256 hashes and the `facing` contract.

## Backdrops and strips

`tools/art/scenery.py` cuts every plate from an AI reference in
`assets/reference/` and snaps it to the palette:

| Plate | Reference | Size | Cut |
| --- | --- | --- | --- |
| `sky` | `scenery_sky.png` | 1280×692 | full frame |
| `hills` | `scenery_hills.png` | 1280×260 | ridge keyed out, sky cropped |
| `mist` | `scenery_mist.png` | 1280×170 | soft alpha from luminance |
| `battle` | `scenery_battle.png` | 640×360 | full frame, lifted for the dusk grade, plus the 关 plaque |
| `foreground` | `scenery_foreground.png` | 1280×360 | branches keyed out |
| `inn` | `scenery_inn.png` | 640×368 | full-room interior plate with back wall, counter, floor and ceiling beams |
| `wilds_sky` | `scenery_wilds_sky.png` | 1280×692 | full frame for Qinghe Wilds |

`scenery.sheet()` does the same for the animated scenery, all through
`tools/art/strips.py::slice_cells()`: `ground` (one tileable 256×256 drawn grass
tile), `grass` (4 frames of 96×48 from a 2×2 keyframe sheet), `tree` (3 frames
of 96×128), `water` (4 frames of 64×32 from a 2×2 pond keyframe sheet), `wind`
(12 frames of 128×64 from a 4×3 gust keyframe sheet) and `clouds` (4 frames of
320×96 from a 4-column sky keyframe sheet, keyed by `refs.key_flat_background()`
before slicing). Outdoor art variants are cut the same way: `grass_2` (reeds)
and `grass_3` (flowering grass) from `scenery_grass_2/3.png`, `tree_2` (pine)
and `tree_3` (ginkgo) from `scenery_tree_2/3.png`, plus `lantern_post_2` and
`signpost_2` from `prop_lantern_post_2.png` and `prop_signpost_2.png`.
`WorldBuilder` picks a variant deterministically from the prop position hash,
so every map mixes the drawn shapes without random flicker. Every frame on the
animated sheets and the ground tile comes from a drawn keyframe source in
`assets/reference/`; no procedural mask, sprite-derived bend or painted fill is
used. The village and battle ground
plates are tile maps built by `tools/art/ground.py` from the drawn terrain
tiles: the grass tile is the `strips.slice_cells()` output of
`scenery_ground.png` (through `scenery.frames("ground")`), and the earth, yard
and stone tiles are snapped to the palette by `refs.tile()`. Every plate pixel
is copied from one of those drawn tiles; there is no procedural noise, colour
ramp or painted fill underneath. The water surface renders beneath the ground
plate, so the pond hole clips the drawn water cell to its organic outline.

`Scenery.swaying()` plays a strip and leans it with the wind;
`Scenery.animated()` plays a strip in place. `WindLayer` mounts two
`AnimatedSprite2D` wisps that play the twelve drawn gust frames at 5.5 fps while
drifting across the village and roadside fields at about 18–22 px/s on the
shared wind clock. `CloudLayer` mounts three clouds, each keeping one fixed
320×96 window of the cloud sheet (no morphing between windows), drifting at its
own slow speed (2.6 px/s base) and depth, bobbing gently on the shared wind
clock and wrapping off-screen.

Motion check: `godot --path . --resolution 1280x720 res://tools/env_capture.tscn
-- --capture-dir=<dir>` saves 16 frames of the real village and prints one
`MOTION n->n` line per frame pair with the changed pixel count inside the water,
foliage, cloud and wind regions, plus a `MOTION_SUMMARY` line. It exits 1 if
any region never changes. The headless tests also watch the live village for
about two seconds, assert that grass, trees, water and wind frames and cloud
positions differ between consecutive samples, and print an `ENV_EVIDENCE` line
with the observed frame counts, transitions, sway range and drift distances.

The battle gate keeps its identity: `_battle_plaque()` draws the 关 sign board on
the gatehouse beam after the plate is snapped, so the board and its frame use
palette colours and the glyph comes from the vendored serif subset.

## Battle

`BattleStage2D` is a `Control` with a drawn backdrop, a ground plate and two
`AnimatedSprite2D` combatants at `PLAYER_HOME` (212, 250) and `ENEMY_HOME`
(428, 244). The drawn battle art faces left, so the player (left side) is
mirrored to face right and the enemy faces left toward the player. The stage
exposes `home_of(id)`; `BattleScreen` uses those homes for every effect, number,
focus and lunge anchor, and parents stage effects to the stage so they follow
the camera.

The camera tilts between a side-on view (`tilt = 0`) and a slightly overhead
view (`tilt = 1`): the stage rolls a few degrees, the backdrop lifts, and the
ground plane opens upward while the sky compresses. `set_tilt(amount)` eases to
a target, `tilt_now(amount)` jumps for the opening shot, `start_intro()` sets
the overhead push-in, and `focus_on(point, amount, tilt_amount)` can angle a
cinematic hit. The resting pose is `DEFAULT_TILT` (0.14). `shake()` jolts the
control, `punch()` snaps a short zoom in and eases back, and `settle()` returns
focus, zoom and tilt to rest.

Battle entry plays in two beats: `Game.begin_battle` runs the Battle Swirl (spiral
screen warp, radial speed lines and a cover flash) under the existing `IntroCard`,
then `BattleScreen._play_intro()` sweeps the camera from overhead to side-on while
both fighters slide in from the wings with dust, and the ambush card slides two
ink bands in around a brush `武` emblem and the fighters' names. Battle exit plays
an Iris Out back to the overworld, closing the battle at full cover and restoring
the map grade, HUD and music. The intro is skipped under
`DisplayServer.get_name() == "headless"` so tests stay instant. The command row is
held while the choreography plays.

`BattleScreen` choreography:

- The intro lasts about 3.4 seconds: ink wipe, overhead road shot, the disciple
  walks in from the left with dust, the bandit enters from the right aiming a
  weapon, the hero draws into stance, the name cards settle and the command row
  slides in. Headless runs skip the timing so tests stay instant.
- The enemy sprite is chosen from the encounter enemy id through
  `ActorGraphics.battle_sprite_for()`: bandits use `bandit`, boars use
  `wild_boar` and serpents use `wild_serpent`. The battle title, intro card and
  enemy note all use the encounter enemy name; there is no static toll-keeper
  label.
- The player's attack plays the six-frame `windup`, then lunges to a contact
  point near the target while the ten-frame `strike` begins. Slash, burst, ring,
  spark and sparkle effects are placed at the current sprite position. Player
  and enemy damage numbers and the `BattleLog` refresh at the hit frame, not at
  button click. The attacker returns home after the strike with no sprite
  rotation. Heavy hits add embers and `破`; the enemy plays its four-frame hurt
  recoil.
- The enemy's turn resolves after the player's strike returns. The camera tilts
  toward overhead and the enemy plays its six-frame windup, lunges to contact,
  plays the ten-frame strike, and only then calls `BattleState.take_enemy_turn()`
  so HP, Qi and the log update at impact. A hit on the player adds a flipped
  red slash, red burst and ring, sparks, a red number, a red edge pulse and
  screen flash, knockback and shake; the player plays the four-frame hurt
  recoil. Defend plays the drawn guard sequence with a blue guard burst, ring,
  sparkle and smaller blue damage. The headless API keeps
  `take_player_action()` as the one-call wrapper.
- Victory plays the player's four-frame `victory` rise while the enemy plays
  the eight-frame drawn `defeat` knockdown and holds the last frame before
  fading out. Defeat plays the player's eight-frame drawn `defeat` knockdown,
  the enemy's victory pose, a dark tint, red edge pulse and flash. The eight
  defeat cells are distinct drawn squash/shear/lean/shift poses, not one pose
  rotated; the final cell has a wide, low lying silhouette. The defeat result
  stays at 0 HP, and `Game._close_battle()` restores HP and Qi only after the
  result closes, with the message `Recovered at Qinghe; HP and Qi restored.`
- There is one encounter heading, one readable command log line and one result
  line. The duplicate offset log shadow is gone. Both fighters keep drifting
  idle frames with a small bob; the active turn pip pulses in `_process`.

The current battle keeps its basic attack and one technique (`straight_palm`),
now with Qi costs and the `guard`, `stagger` and `bleed` status effects shown as
icon-and-turn badges on both combatant cards. Active external styles, separate
health costs, more status effects and gleaning remain future foundation work in
[`docs/CULTIVATION_AND_COMBAT.md`](CULTIVATION_AND_COMBAT.md). Techniques at `CUTIN_POWER` or above play the shared Cut-In (`SkillCutin`): angled full-screen
bands, a rim-lit portrait frame, slash lines and the technique's `brush_name`
(`崩山掌` for `straight_palm`) in the vendored OFL brush font slam into place,
then the strike lands with a camera punch and a `破` callout. The cut-in is skipped
under `DisplayServer.get_name() == "headless"` so tests stay instant. Brush
characters are real glyphs from `assets/fonts`; add a character to the subset
before using it. Inside battle, a compact `TurnStrip` (240×32 px at the upper-centre of the
640×360 field) announces `YOUR TURN` with the round number; the same
non-blocking strip announces `ENEMY TURN`. It slides and fades over part of the
field, ignores the mouse, and hands command input back immediately. Victory and
Defeat still play a full-screen Eyecatch card over the reveal while Return
keeps focus on the result. Full-screen transitions stay for battle entry/exit
and outcomes, and for overworld actions.

## Transitions and Cut-In

`scripts/presentation/transition.gdshader` and `ScreenTransition` provide one
shared transition toolkit for world, menus and battle:

- **Screen Wipe**: brush-grain gradient sweep; `wipe(mid, duration, tone)` keeps
  its signature and runs `mid` at full cover.
- **Battle Swirl**: screen-texture spiral warp, radial speed lines and a cover
  flash. It reads the screen through `BackBufferCopy` (`TransitionCopy` in
  `TransitionLayer`, `GradeCopy` in `Atmosphere`).
- **Stinger Transition**: diagonal ink/gold/cinnabar bands sweep over the screen,
  hold a title/subtitle card with brush glyph and portrait, run `mid` at full
  cover, then sweep away and call `done`. Overworld time actions use it; battle
  turn handoffs use the partial-screen `TurnStrip` instead.
- **Iris In/Out**: circular emblem aperture closing and opening to hide a scene
  change; `iris(mid, center, duration)` runs `mid` at full cover.
- **Eyecatch**: short full-screen title card with brush glyph, portrait accent and
  result/date line (`eyecatch(title, subtitle, mid, done, options)`).

Every transition calls its callbacks synchronously when
`DisplayServer.get_name() == "headless"`; otherwise it locks input via `is_busy()`
and ignores a second request until it finishes. `SkillCutin` is the shared Cut-In
overlay used by battle (`TransitionOverlay` plus `SkillCutin` under `BattleScreen`).
Training Stingers show Seo's portrait, the action name and the days passed; the
Day 8 regression closes the training panel at full cover. The shared cues are
`whoosh`, `chime` and `click`.

## Palette

`PALETTE_VERSION` is 4. Twenty hue families each carry ten values, plus the
named roles the older art uses. `allowed_colors()` is the gate: a generated
pixel that is not in the table fails the asset check.

## Grade and atmosphere

`scripts/presentation/grade.gdshader` reads the screen through a
`BackBufferCopy` and applies the original lift, gamma, gain, saturation,
warm-cool split and vignette plus Shinkai-style atmospheric controls:
blue-violet `shadow_tint`, warm `highlight_tint`, smooth highlight `rolloff`,
light-wrap `color_bleed`, screen-space `bloom`, horizon `haze`/`haze_color`,
soft `flare`/`flare_pos`, warm `shafts`, `tilt_shift` edge blur and light
`grain`. Dynamic light uniforms add drifting cloud/canopy shade (`cloud_shade`,
`shade_tint`, `shade_scale`, `shade_speed`, `shade_drift`), warm dapple
(`dapple`) and a slow sun sway (`sun_sway`) that moves the flare and shafts.
`SceneGrade` holds one script per map:

- village: near-neutral outdoor grade (lift 0, gamma/gain 1, low haze, bloom,
  bleed, rolloff and tilt-shift), saturation 1.12 and a light vignette;
- inn: near-neutral warm lamplight with a light vignette;
- wilds: near-neutral outdoor grade with slightly stronger cloud shade (0.16)
  than the inn (0.03) and light vignette;
- battle: keeps the rich violet dusk grade with an ember rim, a left-side flare
  and stronger tilt-shift.

`WorldEnvironment` glow and adjustment are disabled; the grade shader carries
the saturation and contrast. Map ambient colours are near white (`#fffaf0`
village, `#f8faf0` wilds, `#fff4e4` inn), `DynamicSun` energy is 0.28/0.26 and
outdoor lights use a 0.85 multiplier so the painted colours stay readable
instead of washing out.

### 2D lighting, normal maps and material specularity

`tools/art/normals.py` derives deterministic normal maps from existing generated
art, and `tools/art/hub.py` records them as `kind: "normal"` entries under
`assets/normals/` for ground plates, the battle backdrop, props, cast sheets,
battle sheets and the animated scenery sheets (grass, tree, water, wind).
`tools/art/materials.py` derives matching specular maps under
`assets/specular/` (`kind: "specular"`) plus `assets/specular/profiles.json`,
which sets one shininess value per asset. Pixels are classified by exact Ink
and Ember palette family and luminance: steel, gold, lantern glass and water
reflect strongly; clay, roof, stone and jade catch a moderate sheen; cloth,
skin, wood, paper, leaf and moss stay mostly matte. Transparent pixels are
black in the specular map. Both derived kinds rebuild byte-for-byte and are
exempt from the palette gate because they are lighting data, not visible colour
pixels.

`LitTexture.wrap()` caches a `CanvasTexture` that pairs each diffuse texture
with its normal map, specular map, `specular_color` and `specular_shininess`
(above 1 enables the highlight; higher values make it tighter and glossier).
`WorldBuilder`, `BattleStage2D`, `ActorGraphics` and `Scenery.sprite_frames()`
use it, so ground, props, actors, grass, trees, water and wind all brighten on
the side facing a light. The existing `CanvasModulate` ambient and additive
`PointLight2D` lanterns shade and glint the props, actors, scenery and water.
Lanterns flicker in energy and drift a pixel or so, and cast real-time 2D
shadows through `LightOccluder2D` silhouettes placed on props and actors.
Outdoor maps add `DynamicSun` (`DirectionalLight2D`), which sweeps its angle
slowly and casts moving shadows from those same occluders. The inn stays
lantern-lit only. Battle adds a subtle warm `StageKeyLight` (`DynamicSun`) from
the upper-left to match its painted flare; battle UI controls are marked
unshaded so the stage light does not wash over the interface.

`DynamicShadow` replaces the static ground-shadow sprites under props, actors
and battle fighters: each shadow drifts and stretches with the shared wind
clock. Battle stage layers are explicit: Backdrop −20, Ground −10, Wind −8,
Grass −7, Shadows −2, Actors 0, so fighter shadows draw above the opaque field
and below the fighters. Battle shadows call `follow()` on their fighter, which
keeps each shadow anchored during the intro slide and fades it with the
fighter's alpha. Drawn `light_shaft` effects use `LightShaft`, which sways,
breathes and fades in opacity. The grade shader adds moving cloud/canopy shade
and warm sun flecks over the scene, while `sun_sway` keeps the flare and rays
alive. The inn keeps drifting lantern motes and the shared wind clock still
drives all scenery motion.

## Parallax and wind

Four planes: sky 0.1, mid ridge 0.35, mist 0.6 and near foliage 0.9. The mist
plane sits at y 200 so its haze lands on the ridge line, and the cloud layer
drifts across the sky above it. The `Foreground` branch overlay stays hidden in
village and wilds gameplay (`main.tscn` and `Game` both hide it), so it no
longer covers the scene; `ForegroundDepth` remains only as a parked utility. A
shared wind clock (`scripts/presentation/wind.gd`) drives every wind-read node:
`ScenerySway` grass and blossom trees play their drawn frames and scale their
lean by the gust, `WindLayer` plays and carries the drawn wind gusts,
`CloudLayer` clouds drift and bob with it, and `WindPetals` pushes the petal
drift. These motions are additive to drawn-frame playback: grass and trees keep
playing their drawn strips, wind wisps keep playing their twelve drawn gust
frames, and clouds keep their fixed drawn windows. `ScenerySway` lean,
wind/cloud drift and the grade shader's screen-space cloud/canopy shade are
approved lighting and motion layers, not replacement environment drawing.
Interactive foliage: the player joins the `player` group, and
`ScenerySway` bends nearby grass and blossom trees up to 7 degrees away from a
passing player inside its 46 px push radius, easing back afterwards.

## Layers and motion

Every actor is five `AnimatedSprite2D` nodes under a `LayeredActor`: body
(`Sprite`), back sleeve (`Sleeve`), front arm (`FrontArm`), head (`Head`) and
weapon (`Weapon`). `tools/art/chibi.py` cuts each drawn cell into five distinct
overlapping masks (head, torso, back sleeve, front arm, weapon) so every layer
holds its own pixels and stacking the five layers rebuilds the drawn figure.
All five layers read their own part sheet, copy the body's animation and frame
every tick, and add a bounded local secondary sway: head and weapon swing with
the body's lean and stride, arm and sleeve counter-swing, and recoil kicks the
weapon and head slightly. The large pose motion still moves the whole `Layers`
node: idle breath, walk bounce and lean, life bounce, turn lean, settle landing
squash (with stretch/scale), hurt squash, a recoil offset and rotation, and a
`hop()` impulse. `MurimPlayer` sends its movement lean through
`LayeredActor.set_lean()` rather than rotating one layer, and `reset_pose()`
clears both the rig and the part sway.

`RoamingEnemy` anchors its chase to its authored `home` post: it engages only
when the player is inside `aggro_distance` of that post, drops the alert and
returns home when the player leaves the ring, and re-engages only after the
player comes back in range. It shows an alert `!`, a hop and chime, and chases
with footstep dust. On defeat, `stop()` disables its collision layer, mask and
shape, hides the alert and rig, and stops interaction, so the tile is walkable
at once and after re-entering the map.

## Water, props and UI feedback

- `Bobber` lily pads sit at z −5 (above the water at z −7, below the actors)
  and bob gently; `WaterGlint` spawns occasional drawn `sparkle.png` glints over
  the pond at z −6.
- Props are `Sprite2D` nodes with a `StaticBody2D` footprint at their base
  (`WorldBuilder.SOLID`), so barrels, benches and trees block the player while
  round decals stay walkable. Trees, grass clumps, lantern posts and signposts
  select drawn variants deterministically by position hash; village lanterns
  and signposts mix both variants, and the wilds signposts mix both variants.
- NPCs and roaming enemies show a world-space interaction bubble above their
  heads when the player is within 48 px (`E` when an interaction is possible,
  `…` otherwise). Bubbles hide during dialogue, panels, battle and transitions.
  NPCs also carry a small `StaticBody2D` footprint so the player cannot walk
  through them while interaction range still works.
- `ScreenTransition` covers map wipes, Battle Swirl entry, Iris Out exit,
  Stingers for training and overworld time actions, Eyecatch cards for outcomes
  and the shared Cut-In for techniques. Battle turn handoffs use the compact
  partial-screen `TurnStrip` instead of a full-screen transition. Headless runs call `mid` and `done` synchronously
  so tests stay fast; `pulse()` flashes a red edge for damage and `flash()` gives
  the warm save/load flash.
- `QuestBanner.announce()` now sets `self.text` and slides inside its scene lane
  (home y captured in `_ready`, 80–106 in `main.tscn`) instead of landing
  mid-screen.
- The HUD tweens HP and Qi bars and pops the silver/insight labels when they
  change (headless assigns values instantly). The HUD, battle card, training panel and Status/Inventory panel all use the Qi label.
  Current and maximum Qi use `current_qi` and `max_qi` fields; the panel also shows active
  battle statuses as 16×16 icon badges on both combatant cards and uses 32×32 item icons (see
  [`docs/CULTIVATION_AND_COMBAT.md`](CULTIVATION_AND_COMBAT.md)).
- `DialoguePanel` slides and scales the portrait in on a speaker change, then
  breathes it gently; each speaker gets their own nameplate accent; the
  typewriter plays a quiet blip every few characters; option buttons fade and
  slide in staggered.
- The inn adds drifting lantern motes and a stronger lantern flicker; the old
  unused `fx/dust_mote`, `fx/hit_flash`, `ui/damage_plate`, `backdrops/inn_wash`
  and the chibi `attack` branch are removed.
- `tools/play_test.tscn` drives the real game scene with simulated input and
  saves a frame at every beat of the flow.

## Menus, theme and guardrail checks

`MurimTheme` builds modern glass/lacquer panels and buttons from generated
gradient `StyleBoxTexture` nine-slices (`window.png`, `button_normal/hover/
pressed/disabled/focus.png`, `console_panel.png`, `bar_frame.png`, bar fills,
nameplate, portrait frame, HUD scrim). The frames use deep ink gradients, lit
warm top edges, gold hairlines, subtle coloured glow rims, rounded corners and
cinnabar seals; focused buttons get a bright left accent bar and extra content
margin. Text stays warm cream on dark glass: `font_focus_color` and
`font_hover_pressed_color` are kept high-contrast and the theme test samples
the texture centre pixels against the font colours (>= 4.5). Status, training,
pause and dialogue panels slide/fade in, portraits breathe, HUD bars tween and
value labels pop on change. W/A/S/D are bound to `ui_up/down/left/right` next to
the arrows and gamepad bindings. `MenuNavigation` is the one keyboard helper:
WASD and arrows move focus and wrap, Enter/Space/E confirm, and Esc backs out.
It runs in dialogue, pause, training and battle commands.

The inn uses one 640×368 drawn plate (`InnPlate`) with grounded furniture and
base-aligned collision. The painted back doorway is the walk-in exit: the
`VillageDoor` portal sits at the threshold `(320, 258)` with a collision gap in
the back wall, the bottom edge is fully closed, side walls match the painted
room, and the `entry`/`village_exit` spawns sit just inside the doorway. The
outdoor lantern-post props are removed from the inn and lights align to the
painted wall lanterns; `InnExitSign` sits above the doorway. The innkeeper opens
the authored `data/dialogue/innkeeper.json` dialogue panel with the HUD hidden;
HUD toasts are reserved for portals and short messages.

Outdoor exits are walk-in zones: the right edge of the village leads to the
wilds and the left edge of the wilds leads back, both without an E prompt and
with a short portal cooldown plus return spawns outside the trigger. Holding
`Shift` (or a gamepad shoulder button) runs at 1.6× walking speed with faster
walk frames and footsteps; the HUD and pause controls show `Shift · Run`.

The regression contracts live in `tests/run_tests.gd` and `tests/test_assets.py`
and run inside `python tools/murim_dev.py check`: UI key bindings (including
Shift run) and simulated menu navigation; theme contrast and focus colours;
enemy post leash and defeated collision removal; inn plate, painted doorway
portal, closed bottom and aligned walls; fully enclosed indoor map; battle pose
counts, distinct defeat poses, boar/serpent battle sheets and names, lunge
contact positions, impact-time HP refresh and defeat recovery after close;
character progression, Straight Palm study/practice, named breakthrough
requirements and training requirements block; NPC collision and bubbles; outdoor
walk-in exits and cooldown; drawn environment strips and variants, their
provenance, and headless frame-change checks for grass, trees, water shimmer,
wind sway and drifting clouds.
