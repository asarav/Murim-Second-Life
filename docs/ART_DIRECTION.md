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
| Tile grid | 16×16 for collision and structure; village ground is one 896×656 plate |
| Character frame | 128×192 at 0.5 world scale, feet anchored at the node position, 128×26 soft shadow |
| Portrait | 96×96 painted plate, framed at 104×104 |
| UI nine-slice | 48×48 texture, 12 px texture margin; buttons 24×24, 6 px margin |
| Palette | 61 pixel-art roles, see `tools/art/palette.py`; painted plates sit outside it |
| Animation | 4 directions × 26 columns = 104 frames per sheet; idle 6 at 6 fps, walk 8 at 10 fps, life 8 at 7 fps, turn 2 at 14 fps, settle 2 at 9 fps |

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

The outdoor plates are cut from AI-drawn art: the dawn sky, the pine ridge, the haze band, the
dusk battle gatehouse and the near branches. Each reference lives in `assets/reference/` and
`tools/art/scenery.py` keys it, resizes it to the size the scene uses and snaps every pixel to
the palette. The inn back wall, floor and ceiling, and the four portraits, are still drawn in
code by `tools/art/backdrops.py`.

- Sources: `assets/reference/scenery_sky.png`, `scenery_hills.png`, `scenery_mist.png`,
  `scenery_battle.png`, `scenery_foreground.png`.
- Processing: deterministic. The reference is keyed, resized with LANCZOS and snapped to the
  nearest palette colour, so repeat builds are byte-identical.
- Manifest: each plate records its reference path and SHA-256. The gate verifies the hash and
  byte-identical repeat generation.
- Every prop an outdoor scene shows - the inn frontage, well, crates, barrels,
  banners, lanterns, stalls, benches, decals - is cut by `tools/art/props.py` from a drawn
  reference in `assets/reference/prop_<kind>.png`, keyed off its backdrop, scaled to the map
  cell and snapped to the palette. Only the inn's indoor furniture (counter, rug, tea scroll)
  is still drawn in code.
- The battle gate carries a 关 plaque drawn onto the snapped plate by
  `scenery._battle_plaque()`: a palette-colour board with a gold frame and a glyph from the
  vendored serif subset. No other lettering sits on a plate.
- Boundaries: plates never carry gameplay text, and characters, props, house and UI stay
  palette-limited. No plate is traced from an existing game, comic, or artist.

## Shape language

- 1 px tinted `ink_edge` outline on characters; 1 px on props; 2 px structural outlines on UI
  frames.
- Light from the top-left. Three to five value steps per material; no internal gradients.
- No anti-aliasing. No semi-transparent fades inside sprites; use dithered bands instead.
- Silhouette first: head shape, hair mass, robe hem, and one accent cloth identify each actor at
  1×. The head is about 20 px tall on a 56 px frame, with a square jaw, a shaped hair mass and a
  tied topknot, so the cast reads as young men and old masters rather than dolls.
- Costume is Chinese wuxia, never Japanese: cross-collar or wrap-front hanfu, daopao and
  changshan robes, wide hanging sleeves, a cloth sash, cloth boots, and a jian or dao. No geta,
  no kimono, happi or haori silhouette, no katana or tanto. The chibi proportions stay as they
  are; only the cultural styling changes.
- Detail density: clusters of 2–3 px, worn edges, and small colour breaks. Avoid single-pixel
  noise that reads as dirt at 2×.

## Animation

- Idle: breath, blink and cloth sway, 6 frames, 6 fps.
- Walk: 8 frames, 10 fps, a two-pixel stride, lifted boots, sleeve swing, body bob and dust on
  the footfall.
- Life: 8 authored frames at 7 fps, one per character: the disciple settles a hand on the
  sword, Seo throws a palm strike with a long beard and staff, the bandit scans with a scarf
  flick, the innkeeper wipes the counter with a cloth. The life animation is one-shot and
  pauses while the player interacts.
- Turn: 2 frames at 14 fps, one-shot. The silhouette pulls in edge-on and carries the lean
  toward the new side, then the state machine falls through into the walk or a settle.
- Settle: 2 frames at 9 fps, one-shot. The weight drops two pixels and the robe pulls in on
  contact, then the figure rises back into the idle stance. Movement always settles, never snaps.
- Facing is four-way. Movement carries a small lean.
- Battle poses are authored per combatant (48×64, six poses: idle ×2, windup, strike, hurt,
  guard), shown at exact 2×, not scaled overworld sprites. Turn-order pips and a real engine
  hit-stop (`Engine.time_scale`, skipped headless) sell the impact.
- Effects are separate one-shot sheets: spark, slash, dust, embers, sparkle, petals, footstep,
  mote, and water caustics.

## World lighting

- The visible light is 2D: `CanvasModulate` sets the map ambient tint and one warm additive
  `PointLight2D` sits at every data-declared map light, so the street and the inn floor get warm
  pools with distance falloff. Shadow sprites under actors and props ground them; the prop art
  carries a baked directional shadow.
- A per-map 2D grade shader (lift/gamma/gain, saturation, vignette, warm-cool split) and HDR
  glow run over the plates and the additive pools.
- Water areas declared in map data play a four-frame drawn ripple sheet cut from an AI strip
  (`assets/scenery/water.png`) with a soft pond mask, scaled slightly past the water rectangle so
  its edge lands on grass instead of showing the backdrop. The surface is drawn art only; the
  additive caustic shader was removed.
- The village is 56×41 tiles: rows 0–17 (288 px) are an open sky zone, then the full-height
  village. The 2D `VillageBackdrop` (painted 1280×692 dawn vista at 0.1, derived 1280×170 mist
  band at 0.35) draws in the map and carries the distance. A blurred foreground
  leaf-and-blossom CanvasLayer draws over it at 0.9, and interiors hide it. Four-layer parallax
  is planned; the backdrop and mist move today.
- The village ambient is warm dawn (`#fff0dc`), the grass is sunlit jade, the roofs are slate
  grey tile, and the orchard trees are plum blossom. A soft haze band hides the seam between the
  painted horizon and the ground plate.
- The village ground is one continuous 896×656 plate generated from the map rows by
  `tools/art/ground.py`. Grass uses four jade values plus moss shadow clumps and bright sun
  patches, with clumps of two-pixel blades, clover, blossom and rice flowers, bare-earth patches
  and small stones. The packed-earth road gets two continuous wheel ruts, three-by-two pebbles,
  clay patches and a ragged grass fringe; the training yard gets clay rake grooves, stone kerbs, footprints,
  straw and grass tufts; the pond gets a broken stone and reed shore. All noise is seeded and
  hashed; there are no tile seams, no 16 px motifs and no anti-aliasing.
- The roadside battle field carries barrels, crates, sacks, firewood, hay and blossom trees at
  several depths, with a row of uneven tree and bank heights where the ground meets the vista, so
  no straight seam shows.
- The 16 px tile atlas is retired entirely. Map legends now name seven terrain classes (grass,
  dirt, road, stone, yard, water, empty); the continuous plates are the only surface art. The
  house is one 192×128 prop cut from `assets/reference/prop_house.png`: a grey-tile roof with a
  rolled ridge and upturned ends, timber-framed plaster, lattice windows, a door aligned to the
  map portal, and a 客栈 (inn) name plaque in real brush characters drawn on top of the snapped
  plate. The old roof, wall, door and foundation cells are empty rows. Fence, gate and
  window tile art is gone with the atlas. The 11 tree cells in
  the village are 48×64 drawn blossom-tree strips.
- The roadside battle field gets its own continuous 640×180 plate
  (`backdrops/battle_ground.png`) under the drawn vista, both 2D sprites in the battle set: a packed-earth road with two wheel
  ruts and pebbles, four grass values, clumps, flowers, stones, reeds, and a torn opaque grass
  fringe that meets the painting through dithered alpha instead of a straight band. No terrain
  cells draw in the battle.
- Furniture and landmarks are cut from a drawn reference each and sized by the map: table,
  bench, stool, barrel, crate, target, dummy, signpost, banner, stone lantern, lantern post,
  stall, well, bucket, hay, sack, pot, firewood, flowers and the three ground decals. Each is
  keyed, scaled to its map cell, snapped to the palette and given the same soft ink edge. The
  house is 192×128. The signpost reads 青河 and the banner 武 in real glyphs.
- The inn is a painted warm interior on real geometry: a 640×112 lantern/lattice/shelf back wall
  stands in front of a depth block, four modelled timber beams hang overhead, a continuous
  640×144 vertical plank floor runs under the room, and a 160×48 counter with jars and a 112×48
  medallion rug sit on it. The inn rows are empty; the wall, floor, counter and rug are the only
  surfaces, so no covered tile art remains. The lantern positions are real omni lights. The
  ceiling is still painted art: the stage builds the four beams and no ceiling slab, and
  `backdrops/inn_ceiling.png` stays in the hidden 2D map.
- `WorldEnvironment` adds a restrained glow, contrast, saturation, SSAO and fog. No normal maps.
- Depth comes from scale, overlap, soft shadows, additive light pools, the painted backdrop and a
  blurred foreground foliage layer that drifts against the camera (`foreground_depth.gd`). There
  is no 3D geometry, no depth of field and no real-time shadow map.
- Every surface is texture art
  on those planes. Shadows are cut-out shadows: a prop's shadow follows its painted silhouette,
  not a modelled volume.

## UI

- Light paper sheets with a 1 px ink line, a gold hairline, and a cinnabar seal. Buttons are paper
  with ink text and a cinnabar rule on hover; the nameplate is an ink strip with a right-hand
  seal; the portrait frame is a thin ink-and-gold plate.
- The HUD sits on a thin warm ink wash (`wood_dark`, `#33231a`), 76 px tall at 30% peak alpha
  that fades to nothing before its foot, with a gold rule. It is not a black bar: the daylight
  shows through under the title. Labels carry a two-pixel `ink` shadow instead of a heavier card, and
the battle title and status lines carry a one-pixel ink outline, so cream text stays readable
over a light sky.
- The vignette peaks at 96/255 alpha and starts at 62% of the half-diagonal, so it frames the
  image without darkening the middle of any scene.
- The battle HUD is a screen-space overlay: top scrim, title, statuses, turn pips, a caption-style
  log, and a bottom console with paper command buttons. The command console uses warm timber
  `#4f3826` at 92% alpha, not a near-black plate, and it never moves with the world camera.
- UI uses the vendored **Pixelify Sans** (SIL OFL 1.1) with antialiasing, subpixel positioning,
  and hinting disabled; if the file is missing, `MurimTheme` falls back to the engine font.
- Chinese display glyphs use vendored **Ma Shan Zheng** (brush) and **ZCOOL XiaoWei** (serif),
  both SIL OFL 1.1, subset to the characters the slice uses (武 青河 客栈 茶 关 崩山掌 破 and a few future
  signs). `tools/art/glyphs.py` thresholds the font to hard pixels; no image prompt is ever
  asked to draw text. The training banner reads 武, the signpost 青河, the inn plaque 客栈, the
  and the tea scroll 茶.
- Text is at least 12 px, ink on paper or paper on ink, and wraps at word boundaries. UI lives on
  its own canvas layer. Disabled buttons keep readable muted text.
- Dialogue always shows a painted portrait, speaker plate, and a typewriter line.

## Asset layout and provenance

```text
tools/art/source/*.jpg + PROVENANCE.md   (committed painted sources)
assets/backdrops/village_ground.png      (896×656 continuous village plate)
assets/backdrops/battle_ground.png       (640×180 continuous roadside plate)
assets/props/house.png                   (192×128 continuous house plate)
assets/characters/<id>.png, shadow.png   (48×64 frames, 48×64 battle poses)
assets/portraits/<id>.png                 (painted plates, 96×96)
assets/props/*.png
assets/ui/*.png
assets/fx/*.png
assets/backdrops/*.png                    (sky, hills, mist, battle, foreground, inn wall/floor)
assets/reference/scenery_*.png            (AI sources for the outdoor plates and strips)
assets/audio/*.wav
assets/fonts/PixelifySans.ttf + OFL.txt
assets/fonts/MaShanZheng-Subset.ttf + OFL-MaShanZheng.txt
assets/fonts/ZCOOLXiaoWei-Subset.ttf + OFL-ZCOOLXiaoWei.txt
assets/manifest.json
assets/preview.png
```

Every pixel file comes from `tools/art` with the palette and fixed seeds. The manifest records
the generator, size, frame count, and licence. Painted plates are recorded as `"source": "ai"`
with their source path, SHA-256, tool, and prompt; they are regenerated from the committed
sources by `painted.py`. Font files are vendored, not generated: the manifest marks them
`"source": "vendored"` with the SIL Open Font License 1.1, and the build preserves `assets/fonts`
when it regenerates. The project owns the generated output; Pixelify Sans remains under the OFL.

## Gates

`python tools/murim_dev.py assets --check` must pass:

- every manifest entry exists and matches its recorded size;
- every pixel entry has no off-palette pixels;
- sprites have real transparency;
- every painted entry has a source file and a matching SHA-256;
- two consecutive generations are byte-identical;
- the committed assets equal a fresh generation.

Build a review sheet with `python tools/murim_dev.py assets --sheet` and inspect it at 2×.
