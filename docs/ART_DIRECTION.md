# Art Direction: Ink and Ember

Original Chinese Jianghu (Murim) pixel art for a top-down 2D presentation, drawn directly
with no 3D stage. The
setting is old China: hanfu, grey-tile roofs, lattice windows, Chinese place names and real
Chinese characters. Octopath Traveler II
and FINAL FANTASY RESONANCE are references for atmosphere, lighting, and readability only. No
asset, character, logo, or layout is copied from them.

## Technical frame

| Property | Value |
| --- | --- |
| Camera | Direct 2D draw, 1:1 world scale, no isometric grid, 640×360 shown at 1280×720 |
| Internal resolution | 640×360 |
| Window | 1280×720, integer scaling, nearest filtering |
| Tile grid | 16×16 for collision and structure; village ground is one 896×656 plate; wilds ground is one 896×704 plate with an 8-row drawn sky band (`sky_rows=8`) above the horizon |
| Character frame | 128×192 at 0.5 world scale, feet anchored at the node position, 128×26 soft shadow |
| Portrait | 128×128 painted plate, shown at 256 screen px in the dialogue frame |
| UI nine-slice | window 64×64 with 16 px margin; console 24×64 with 8 px margin; buttons 32×32 with 9 px margin |
| Palette | named roles plus twenty ten-step ramps, see `tools/art/palette.py`; painted plates sit outside it |
| Animation | 4 directions × 40 columns = 160 frames per sheet; idle 8, walk 12, life 8, turn 2, hurt 4, settle 6; battle sheet 40 frames (idle 4, windup 6, strike 10, guard 4, hurt 4, victory 4, defeat 8) |

## Palette roles

Colours are named by role, not by object, so new assets stay in family. The generator is the
single source: `tools/art/palette.py`.

- **Ink:** `ink #0b0f14`, `ink_soft #161d26`, `ink_edge #222c38`.
- **Paper and rice:** `paper #efe3c8`, `paper_mid #d8c7a2`, `paper_low #b9a67f`, `rice #e6d59b`.
- **Jade and moss:** `jade #4f7d5a`, `jade_low #35583f`, `moss #3f5a3a`, `pine #24352b`.
- **Clay and wood:** `clay #a9744a`, `wood #6b4a33`, `wood_low #4a3021`, `wood_dark #33231a`.
- **Warm light:** `lantern #f2b45c`, `lantern_high #ffd68f`, `ember #d9773a`, `gold #d9a33c`.
- **Accent:** `cinnabar #b23a34`, `steel #8b9aa8`, `skin #e8bf95`, `water #3f6f86`.
- **Manhwa notes:** `blossom #e8a2ab` and its light/dark steps for plum and peach;
  `roof #5a6a76` slate for grey-tile roofs (with `roof_high #8091a0` and
  `roof_low #414f5a`), and `jade_bright #77a878` for sunlit grass.

Every opaque pixel must use one of these colours. The asset gate rejects anything else.

Tone rule: sunlit paper, rice, moss and jade carry the large areas. Ink, ember and cinnabar are
small focal accents, never the cast of a whole scene. No sky, wall or ground plane may be
near-black across a large area, and every scene grade lifts shadows rather than crushing them.

The rule is numeric: on a 1280×720 capture, any region of at least 5% of the frame must average
relative luminance 0.30 or more, with no more than 20% of its pixels below 0.18. Large areas
measured this way are the village far ground, far grass, yard and roof, the inn header, ceiling, wall
and floor, the battle sky, grass strip, ground and command console, and the dialogue sky and
paper panel. Lantern and ember accents cover under 3% each and may sit brighter.

## Drawn plates

The plates are cut from AI-drawn art: the dawn sky, the pine ridge, the haze band, the
dusk battle gatehouse, the near branches and one full-room inn interior. Each reference lives
in `assets/reference/` and `tools/art/scenery.py` keys it, cover-crops or resize it to the size
the scene uses and snaps every pixel to the palette. The four portraits are painted too:
`tools/art/portraits.py` keys the bust out of its plain backdrop, crops it to head and shoulders,
resizes it to 128×128 and snaps it to the palette. `tools/art/backdrops.py` keeps only the
fallback portrait bust for a character without an AI reference.

- Sources: `assets/reference/scenery_sky.png`, `scenery_hills.png`, `scenery_mist.png`,
  `scenery_battle.png`, `scenery_foreground.png`, `scenery_inn.png`; the keyframe scenery
  sources are `scenery_ground.png`, `scenery_grass.png`, `scenery_tree.png`,
  `scenery_water.png`, `scenery_wind.png` and `scenery_clouds.png`.
- Processing: deterministic. The reference is keyed, resized with LANCZOS and snapped to the
  nearest palette colour, so repeat builds are byte-identical.
- Manifest: each plate records its reference path and SHA-256. The gate verifies the hash and
  byte-identical repeat generation.
- Every prop an outdoor scene shows - the inn frontage, well, crates, barrels,
  banners, lanterns, stalls, benches, decals - is cut by `tools/art/props.py` from a drawn
  reference in `assets/reference/prop_<kind>.png`, keyed off its backdrop, scaled to the map
  cell and snapped to the palette. Indoor furniture and decor are placed on the painted inn
  floor plate with grounded shadows and base-aligned collision; the painted room plate owns
  the wall, counter, floor and ceiling beams.
- The battle gate carries a 关 plaque drawn onto the snapped plate by
  `scenery._battle_plaque()`: a palette-colour board with a gold frame and a glyph from the
  vendored serif subset. No other lettering sits on a plate.
- Boundaries: plates never carry gameplay text, and characters, props, house and UI stay
  palette-limited. No plate is traced from an existing game, comic, or artist.

## Shape language

- 1 px tinted `ink_edge` outline on characters; 1 px on props; 2 px structural outlines on UI
  frames.
- Light from the top-left. Three to five value steps per material. Character and prop sprites stay hard-edged pixel art with no internal gradients; the modern UI kit uses layered gradient nine-slices from the same palette ramps.
- No anti-aliasing on sprites. Use dithered bands instead of semi-transparent fades inside sprites; UI glow rims and shadows may use palette colours with partial alpha.
- Silhouette first: head shape, hair mass, robe hem, and one accent cloth identify each actor at
  1×. The head is about 20 px tall on a 56 px frame, with a square jaw, a shaped hair mass and a
  tied topknot, so the cast reads as young men and old masters rather than dolls.
- Costume is Chinese wuxia, never Japanese: cross-collar or wrap-front hanfu, daopao and
  changshan robes, wide hanging sleeves, a cloth sash, cloth boots, and a jian or dao. No geta,
  no kimono, happi or haori silhouette, no katana or tanto. The chibi proportions stay as they
  are; only the cultural styling changes.
- Detail density: clusters of 2–3 px, worn edges, and small colour breaks. Avoid single-pixel
  noise that reads as dirt at 2×.

## Sprite continuity and facing

- One character keeps one drawing family: all field actions and every battle cell derive from
  the character's own field side chibi baseline. Hurt and settle stay in the row's own view;
  no cell switches to a separate full-size drawing, another character, or another view.
- Side art faces left by contract. The field `left` row uses the left-facing drawn side cells,
  and the `right` row is an exact horizontal mirror of the `left` row. Front-view keys stay on
  the `down` row; back keys stay on the `up` row. Side rows keep side-profile action keys only.
- Raw drawn attack keys face mixed directions: every side key declares its facing in
  `tools/art/chibi.py` (`ATTACK_KEY_FACING`): player front, unused, unused, front; Seo front,
  left, left, right; bandit right, right, left, left; innkeeper front, unused, unused, front.
  Right-facing keys are mirrored to left before use, and the player's battle strip declares all
  four panels left in `tools/art/battle.py` (`STRIP_FACING`). No unmapped or `unused` key joins
  a sheet.
- Battle sheets normalize every side key to left, so idle, windup, strike, guard, hurt and
  victory face the same way as the idle baseline. `scripts/presentation/battle_stage_2d.gd`
  mirrors only the player (`flip_h = true`), because the player stands on the left and the
  bandit on the right already faces left toward the player. The manifest records the `facing`
  contract alongside `continuity` and `baseline` provenance.
- Never hand-edit a generated PNG. Change the generator, run `python tools/murim_dev.py
  assets --sheet`, and inspect the preview at 2×: left-row side poses face left, right row
  mirrors, battle action cells share idle facing, hurt/settle stay in view, and face, costume,
  proportions and palette stay consistent through every pose.
- Gates: `tests/test_facing.py` pins the facing declarations and checks exact left/right row
  mirroring, action-key mirroring, battle-key normalization, manifest facing contracts and
  battle-stage flip wiring; `tests/test_assets.py` checks palette, baseline equality, grounding,
  hurt view widths and weapon/sheath continuity. `assets --check` checks drift and provenance.

## Animation

- Idle: 8 frames at 7 fps, looping. Four drawn AI breathing keys alternate with lifted and
  relaxed in-betweens, plus a small whole-rig breath scale.
- Walk: 12 frames at 16 fps, looping. Four drawn walk keys (two contact, two passing) each get
  a weighted down beat and a light drive beat, so opposite-foot contact and passing poses cycle
  smoothly with a whole-rig bounce, movement lean and dust on the footfall.
- Life: 8 frames at 10 fps, one-shot. Side views use curated AI action keys cleaned to the
  largest connected figure and freed of floor puddles (Seo's palm strikes, the bandit's sword
  scan); other views blend the character's own drawn landing and idle cells. The disciple moves
  through a practice stance and the innkeeper sweeps a wipe left and right. The action pauses
  while the player interacts; Seo faces the yard and the innkeeper faces the counter so their
  actions read side-on.
- Turn: 2 frames at 14 fps, one-shot; the drawn three-quarter cell pivots onto the new facing
  and the whole rig carries a lean into the walk or settle.
- Hurt: 4 frames at 12 fps, one-shot; drawn recoil keys on the down row, and recoil beats derived from the row's own idle art for side and back views so the view never switches.
- Settle: 6 frames at 12 fps, one-shot; the drawn landing cell for the view (`settle_front`,
  `settle_side`, `settle_back`) absorbs, eases, rebounds through the idle keys and rests before
  returning to idle, with squash and stretch on the whole rig. Movement always settles, never
  snaps.
- Facing is four-way. Movement carries a small lean applied to the whole layered rig.
- The five layer sheets are distinct partitions of the drawn cell: head, torso, back sleeve,
  front arm and weapon each carry their own pixels, and stacking them rebuilds the figure. All
  layers follow the body's animation and frame and add a bounded local sway (head and weapon
  with the lean and stride, arm and sleeve counter-swing, recoil kick), while lean, bob,
  squash/stretch, recoil and hop move the whole `Layers` node so the figure stays fused.
- Battle poses are a forty-cell 128×192 sheet per combatant: idle 4 (the field side idle
  keys), windup 6 (ready, lift and coil), strike 10 (raised, slash, follow-through, palm/low
  follow-up and recover), guard 4 (braced stance), hurt 4 (knock-back beats), victory 4
  (sheathed proud rise), defeat 8 (grounded stagger, buckle, topple and rest). Every battle
  pose starts from the same side-view chibi baseline as the field sheet, using the character's
  own idle and side attack keys with whole-body transforms; no cell switches to a separate
  drawing. A six-pose fallback remains for a character without the baseline art. The wild
  enemies `wild_boar` and `wild_serpent` use the same forty-cell battle row, built from
  generated side-view beast references (`tools/art/refgen.py battle <id>`) through
  `tools/art/battle.py`. Turn-order
  pips pulse for the active combatant, both sides have full windup/lunge/strike/hurt
  choreography with afterimages, the enemy answers with its own attack, and a real engine
  hit-stop (`Engine.time_scale`, skipped headless) sells the impact.
- The battle camera tilts between side-on and slightly overhead, rolling the stage a little
  while the horizon lifts and the ground plane opens; the battle intro sweeps it from overhead
  to side-on behind an ink ambush card while both fighters enter from the wings.
- Effects are separate one-shot sheets: spark, slash, burst, ring, dust, embers, sparkle, petals,
  footstep, and mote; hits throw slash, burst, ring and sparkler layers with a popping number,
  and the pond adds occasional sparkle glints and bobbing lily pads.

## World lighting

- The visible light is 2D: `CanvasModulate` sets the map ambient tint and one warm additive
  `PointLight2D` sits at every data-declared map light, so the street and the inn floor get warm
  pools with distance falloff. Lanterns flicker, drift slightly and cast real-time shadows through
  `LightOccluder2D` silhouettes on props and actors. Outdoor maps also carry a `DynamicSun`
  (`DirectionalLight2D`) that sweeps in angle and casts moving directional shadows; the inn has
  none. Soft ground shadows under props, actors and battle fighters are `DynamicShadow` sprites
  that drift and stretch with the wind clock; drawn sun shafts sway with `LightShaft`.
- A per-map 2D grade shader runs over the village, inn and wilds, while battle keeps its rich
  violet dusk grade. The outdoor and inn profiles are near-neutral (lift 0, gamma/gain 1, low
  haze/bloom/bleed/rolloff/tilt-shift, saturation 1.12, light vignette); `WorldEnvironment` glow
  and adjustment are disabled. `DynamicSun` energy is 0.28/0.26 and outdoor map lights use a
  0.85 multiplier, so painted colours stay readable. The grade still adds drifting cloud/canopy
  shade, warm dapple and a slow sun sway so the light keeps moving.
- Water areas declared in map data play a four-frame drawn ripple sheet cut from an AI strip
  (`assets/scenery/water.png`), four drawn pond keyframes cut by `strips.slice_cells()` from
  `assets/reference/scenery_water.png`. The surface renders beneath the ground plate so the
  pond hole clips it to an organic outline; no mask is painted in the art tool, and the additive
  caustic shader was removed.
- The village is 56×41 tiles: rows 0–17 (288 px) are an open sky zone, then the full-height
  village. The 2D `VillageBackdrop` draws the 1280×692 dawn sky at 0.1, the 1280×260 pine ridge
  at 0.35 and the 1280×170 mist band at 0.6. The near foreground branch overlay is hidden in
  village and wilds gameplay so it no longer covers the scene. A shared wind clock drives grass,
  trees, petals, clouds and drawn wind gusts (`assets/scenery/wind.png`, twelve gust keyframes
  cut from the drawn `scenery_wind.png` strip by `strips.slice_cells()`). The village and battle
  fields each carry a `WindLayer` of two playing `AnimatedSprite2D` wisps at about 18–22 px/s,
  and the sky carries three drifting drawn cloud windows at 2.6 px/s. Sway lean, wind/cloud
  drift and the grade shader's cloud/canopy shade are additive motion and lighting layers: the
  grass, tree, water, wind and cloud sprites still play and show their drawn art.
- Outdoor trees, grass clumps, lantern posts and signposts mix drawn variants by a deterministic
  position hash: `tree_2` pine, `tree_3` ginkgo, `grass_2` reeds, `grass_3` flowering grass and
  the second lantern/sign drawings. Village lanterns and signposts and the wilds signposts mix
  both variants. The village ambient is near white (`#fffaf0`), the wilds
  `#f8faf0` and the inn `#fff4e4`; the grass is sunlit jade, the roofs slate grey tile, and the
  orchard trees mix plum blossom, pine and ginkgo.
- The village ground is one continuous 896×656 plate built from the map rows by
  `tools/art/ground.py`. Every terrain class copies pixels from AI-drawn tiles
  (`scenery_ground.png`, `scenery_dirt.png`, `scenery_stone.png`, `scenery_yard.png`): the
  grass tile is cut by `scenery.frames("ground")` through `strips.slice_cells()`, and the
  other tiles are snapped to the palette by `refs.tile()`. Every plate pixel comes from a drawn
  tile; there is no procedural noise, ramp or painted fill underneath, and no 16 px tile atlas.
- The Qinghe wilds use `backdrops/wilds_ground.png`, assembled by the same `ground.py` path
  from the drawn grass tile with a transparent pond cut-out, so the drawn water sheet shows
  through. The wilds scene (`scenes/world/qinghe_wilds.tscn`) uses the same drawn grass, tree,
  water, wind and cloud layers and the `backdrops/wilds_sky.png` backdrop.
- The roadside battle field carries barrels, crates, sacks, firewood, hay and blossom trees at
  several depths, with a row of uneven tree and bank heights where the ground meets the vista, so
  no straight seam shows.
- The 16 px tile atlas is retired entirely. Map legends now name seven terrain classes (grass,
  dirt, road, stone, yard, water, empty); the continuous plates are the only surface art. The
  house is one 192×128 prop cut from `assets/reference/prop_house.png`: a grey-tile roof with a
  rolled ridge and upturned ends, timber-framed plaster, lattice windows, a door aligned to the
  map portal, and a 客栈 (inn) name plaque in real brush characters drawn on top of the snapped
  plate. The old roof, wall, door and foundation cells are empty rows. Fence, gate and
  window tile art is gone with the atlas. The village's 12 blossom trees are 96×128 drawn
  tree strips (blossom, pine and ginkgo variants).
- The roadside battle field gets its own continuous 1280×360 plate (drawn at half size)
  (`backdrops/battle_ground.png`) under the drawn vista, both 2D sprites in the battle set: a packed-earth road with two wheel
  ruts and pebbles, four grass values, clumps, flowers, stones, reeds, and a torn opaque grass
  fringe that meets the painting through dithered alpha instead of a straight band. No terrain
  cells draw in the battle.
- Furniture and landmarks are cut from a drawn reference each and sized by the map: table,
  bench, stool, barrel, crate, target, dummy, signpost, banner, stone lantern, lantern post,
  stall, well, bucket, hay, sack, pot, firewood, flowers and the three ground decals. Each is
  keyed, scaled to its map cell, snapped to the palette and given the same soft ink edge. The
  house is 192×128. The signpost reads 青河 and the banner 武 in real glyphs.
- The inn is one painted warm interior plate (`assets/backdrops/inn.png`, 640×368) cut by
  `scenery.py` from `scenery_inn.png`: the back wall, counter, floor and ceiling beams share one
  perspective and one light. A 160×48 counter with jars and a 112×48 medallion rug sit on the
  floor. The inn rows are empty; the plate, counter and rug are the only surfaces, so no covered
  tile art remains. The painted back doorway is the walk-in exit with a collision gap through the
  back wall, the bottom edge is closed, side walls match the room and the outdoor lantern-post
  props are gone; map lights align to the painted wall lanterns and the exit sign sits above the
  doorway. Data-declared lantern lights flicker with a stronger sway, and drifting lantern motes
  (`InnMotes`) move through the room.
- `WorldEnvironment` glow and adjustment are disabled so they no longer wash the outdoor plates. `tools/art/normals.py` derives deterministic normal maps from ground plates, the battle backdrop, props, actor/battle sheets and animated scenery sheets; they live under `assets/normals/` as `kind: "normal"` manifest entries. `tools/art/materials.py` derives matching specular maps (`assets/specular/`, `kind: "specular"`) and a shininess profile table; steel, gold, lantern glass and water reflect strongly, stone/roof/clay/jade catch a medium sheen, and cloth, skin, wood, paper and foliage stay nearly matte. `LitTexture` attaches both maps through `CanvasTexture`, so the warm `PointLight2D` lanterns and `DynamicSun` lights brighten the lit side of ground, props, actors, foliage and water, with stronger highlights on shiny materials. Battle adds a subtle upper-left `StageKeyLight` and keeps UI material unshaded. Battle shadows use explicit stage layers (Backdrop −20, Ground −10, Wind −8, Grass −7, Shadows −2, Actors 0) and follow their fighter during the intro slide and fade.
- `SceneGrade` keeps the village, inn and wilds near-neutral with saturation 1.12 and a light vignette, while battle keeps the rich violet-dusk grade. The shader still carries moving cloud/canopy shade, dappled sun flecks, gentle edge tilt-shift and light grain where the map profile enables them.
- Interactive foliage: the player joins the `player` group and `ScenerySway` bends grass and blossom trees away from a passing player. NPCs show a world-space `E`/`…` interaction bubble within 48 px and have a small `StaticBody2D` footprint; holding `Shift` runs at 1.6× with faster walk frames.
- Depth comes from scale, overlap, soft swaying shadows, real-time 2D lantern and sun shadows cast through `LightOccluder2D` silhouettes, additive light pools and the painted backdrop. The near foreground branch overlay is hidden in gameplay, so it does not cover the scene. There is no 3D geometry; the shadows are simple 2D cut-out occluder casts, not a 3D shadow map.
- Every surface is texture art
  on those planes. Shadows are cut-out shadows: a prop's shadow follows its painted silhouette,
  not a modelled volume.

## UI

- Modern dark glass/lacquer gradient nine-slices with lit gold top edges, rounded corners,
  coloured glow rims, gold hairlines and cinnabar seals. `ui/window.png` frames panels;
  `ui/button_normal/hover/pressed/disabled/focus.png` give buttons gradient fills with a bright
  left accent bar and extra padding on focus; `ui/console_panel.png` styles the battle console;
  `ui/bar_frame.png` and `ui/bar_hp/energy/exp.png` give glowing gradient bars; `ui/nameplate.png`
  and `ui/portrait_frame.png` are rim-lit plates; `ui/hud_scrim.png` is a soft cool ink wash with
  a warm gold rule. All use the existing palette ramps, so `PALETTE_VERSION` stays 4.
- The finished UI kit in `assets/ui/` stays custom and palette-limited. The third-party CC0
  puzzle pieces staged in `assets/icons/` are placeholders for the future inventory and status
  UI only; they are not used by the current HUD, battle or training screens. See
  [`docs/THIRD_PARTY_ASSETS.md`](THIRD_PARTY_ASSETS.md).
- The HUD sits on a thin warm ink wash (`wood_dark`, `#33231a`), 76 px tall at 30% peak alpha
  that fades to nothing before its foot, with a gold rule. It is not a black bar: the daylight
  shows through under the title. Labels carry a two-pixel `ink` shadow instead of a heavier card, and
the battle title and status lines carry a one-pixel ink outline, so cream text stays readable
over a light sky.
- The vignette peaks at 96/255 alpha and starts at 62% of the half-diagonal, so it frames the
  image without darkening the middle of any scene.
- The battle HUD is a screen-space overlay: top scrim, title, statuses, turn pips, a caption-style
  log, and a bottom console with gradient command buttons. The command console uses the generated
  `console_panel.png` glass plate with a lit gold top rule, and it never moves with the world
  camera.
- UI uses the vendored **Pixelify Sans** (SIL OFL 1.1) with antialiasing, subpixel positioning,
  and hinting disabled; if the file is missing, `MurimTheme` falls back to the engine font.
- Chinese display glyphs use vendored **Ma Shan Zheng** (brush) and **ZCOOL XiaoWei** (serif),
  both SIL OFL 1.1, subset to the characters the slice uses (武 青河 客栈 茶 关 崩山掌 破, the
  calendar date glyphs 年 月 日 and 0-9, and a few future signs). `tools/art/glyphs.py` thresholds the font to hard pixels; no image prompt is ever
  asked to draw text. The training banner reads 武, the signpost 青河, the inn plaque 客栈, the
  and the tea scroll 茶.
- Text is at least 12 px, ink on paper or paper on ink, and wraps at word boundaries. UI lives on
  its own canvas layer. Disabled buttons keep readable muted text.
- Dialogue shows a painted portrait in a rim-lit gradient frame that slides and scales in on a speaker change and then breathes, a speaker plate with a per-speaker accent colour, a typewriter line with a quiet character blip, and staggered option buttons. The HUD bars tween and currency values pop on change; the quest banner announces its text inside the scene's top lane; map changes use the brush-edge Screen Wipe, battle entry uses Battle Swirl, battle exit uses Iris Out, training and overworld time actions use Stinger cards, battle turn handoffs use a compact partial-screen `TurnStrip`, outcomes use Eyecatch cards, and techniques use the shared Cut-In; damage fires a red edge pulse.

## Asset layout and provenance

```text
assets/backdrops/village_ground.png      (1792×1312 continuous village plate, drawn at half size)
assets/normals/...                        (derived normal maps for ground plates, battle backdrop, props, cast, battle and scenery sheets)
assets/specular/...                       (derived specular maps and shininess profiles for those same sprites)
assets/backdrops/battle_ground.png       (1280×360 continuous roadside plate, drawn at half size)
assets/props/house.png                   (192×128 continuous house plate)
assets/characters/<id>.png, shadow.png   (128×192 cast sheets; 40-frame battle sheets on the field baseline)
assets/portraits/<id>.png                 (painted busts cut from AI references, 128×128)
assets/props/*.png
assets/ui/*.png
assets/icons/*.png                        (third-party CC0 placeholder icons, 16–32 px, palette-snapped)
assets/fx/*.png
assets/backdrops/*.png                    (sky, hills, mist, wilds_sky, clouds, village_ground, wilds_ground, battle, battle_ground, foreground, inn)
assets/scenery/*.png                      (drawn ground tile, grass/tree/water/wind strips, cut from AI references)
assets/backdrops/clouds.png               (four drawn cloud windows cut from the AI cloud strip)
assets/reference/scenery_*.png            (AI sources for the outdoor and inn plates and strips)
assets/third_party/<pack>/...              (selected CC0 icon sources + LICENSE.txt for assets/icons)
assets/audio/*.wav
assets/fonts/PixelifySans.ttf + OFL.txt
assets/fonts/MaShanZheng-Subset.ttf + OFL-MaShanZheng.txt
assets/fonts/ZCOOLXiaoWei-Subset.ttf + OFL-ZCOOLXiaoWei.txt
assets/manifest.json
assets/preview.png
```

Every pixel file comes from `tools/art` with the palette and fixed seeds. The manifest records
the generator, size, frame count, and licence. AI-made plates are recorded as `"source": "ai"`
with their source path and SHA-256; art cut from an AI reference (strips, props, portraits and
the inn plates) is recorded as `"source": "generated"` with a `provenance` reference path and
SHA-256. Everything is regenerated deterministically from the committed sources in
`assets/reference/` by `tools/art`. Font files are vendored, not generated: the manifest marks
them `"source": "vendored"` with the SIL Open Font License 1.1, and the build preserves
`assets/fonts` when it regenerates. The project owns the generated output; Pixelify Sans
remains under the OFL.

Placeholder icons under `assets/icons/` are generated by `tools/art/placeholders.py` from
selected CC0 files in `assets/third_party/`. The manifest records `"source": "third_party"`,
`"placeholder": true`, the role, author, source URL, `CC0 1.0`, and the source file SHA-256.
They are not final art; the item icons and guard/stagger/bleed status badges are wired into the Status/Inventory panel and battle cards, while the remaining icons stay staged for later cultivation UI. See
[`docs/THIRD_PARTY_ASSETS.md`](THIRD_PARTY_ASSETS.md) for the catalog, fit notes and the packs
that were rejected for visual mismatch.

New item icons, method emblems and craft symbols are AI-drawn references cut by
`tools/art/icons.py` (`icons/item_healing_pill.png`, `item_herb.png`, `item_ore.png`,
`item_qi_pill.png`, `item_antidote.png`, `item_iron_staff.png`, `item_alchemy_notes.png`,
the three manual icons, `icon_method_{normal,demonic,origin}.png`, `icon_style_{fist,staff}.png`
and `symbol_{meridian,fusion,forge,alchemy}.png`). The drawn NPCs `merchant`, `apothecary`
and `smith` join the cast sheets and portraits (side views face left), the drawn props
`herb_patch`, `ore_rock`, `forge` and `alchemy_table` join the prop set. The wilds plates
`backdrops/wilds_sky.png` and `backdrops/wilds_ground.png` come from
`assets/reference/scenery_wilds_sky.png` and the drawn grass tile. Reference
notes live in `assets/reference/AI_ART_PROMPTS.md`.

## Gates

`python tools/murim_dev.py assets --check` must pass:

- every manifest entry exists and matches its recorded size;
- every pixel entry has no off-palette pixels;
- sprites have real transparency;
- every painted or third-party entry has a source file and a matching SHA-256, and every
  third-party entry records its licence;
- two consecutive generations are byte-identical;
- the committed assets equal a fresh generation.

Build a review sheet with `python tools/murim_dev.py assets --sheet` and inspect it at 2×.
