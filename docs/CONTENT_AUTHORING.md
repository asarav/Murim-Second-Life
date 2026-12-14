# Content Authoring

Short workflow for adding a map, quest, or dialogue with the presentation pipeline.

## Before you start

```text
python tools/murim_dev.py validate
python tools/murim_dev.py assets --check
```

Both must pass. Read `docs/ART_DIRECTION.md` before you add art.

## Add a map

```text
python tools/murim_dev.py new-map east_road
```

This writes `data/world/east_road.json` with a valid 40×23 grass field, one entry spawn, and the
legend letters `g` and `d`. Edit the JSON directly:

| Field | Meaning |
| --- | --- |
| `width`, `height` | Map size in tiles |
| `legend` | Letter → terrain class: `grass`, `dirt`, `road`, `stone`, `yard`, `water`, `empty` |
| `rows` | One string per row, one letter per tile |
| `spawns` | Spawn ID → `[x, y]` in pixels |
| `collision` | `{x, y, w, h}` rectangles in pixels, centered like `StaticBody2D` |
| `props` | `{kind, x, y}`; `kind` is a file in `assets/props` |
| `lights` | `{x, y, radius, energy, color}` lantern points |
| `npcs` | `{id, sprite, x, y, facing, idle, message, dialogue, encounter}` |
| `portals` | `{id, x, y, message, destination_map, destination_spawn}` |
| `water_areas` | `{x, y, w, h}` rectangles that receive the shimmer overlay |
| `effects` | `{kind, x, y, scale, alpha}`; `kind` is `moon_pool`, `lily`, or `light_shaft` |
| `ambient` | Canvas tint colour; Qinghe uses warm dawn `#fff0dc` |

The special terrain `empty` (letter `.` in the village) is fully transparent. Use it for sky
gaps that show a backdrop plane behind the map; do not use it where collision is needed.

Rules:

- Rows must match `width` and `height`.
- Every letter must exist in the legend, and every legend value must be one of the seven terrain
  classes in `MapContent.TERRAIN_NAMES`.
- Terrain letters name what the continuous plate paints; there is no tile atlas. The village
  ground plate is generated from this layout. The house is a `house` prop at (480, 432) covering
  rows 19–26 and columns 24–35; those cells are `empty` under the plate. A new map needs its own
  continuous ground plate before its terrain will draw.
- Tree and bush letters have been converted to `blossom_tree` props; do not reintroduce the old
  lollipop tile art.
- NPC and prop coordinates must sit inside the map.
- A portal's destination map and spawn must exist.
- Keep gameplay anchors on the same pixels the interaction tests use. The interaction range is
  34 px and the target must be in front of the player.

Register the map in `scripts/world/game.gd` (`change_map`) when the player can travel there.
For a village-style layout, keep the map wider than the viewport and leave an empty row zone
(18 rows in Qinghe); give the zone a collision bar so the player cannot walk into it. The 2D
camera rig follows and clamps to the map, so the zone reads as the far edge of the ground plate
and the drawn vista carries the distance. `camera_offset: [0, -40]` moves the 2D camera rig
used for dialogue focus. The village rows below the zone keep full height.
Water areas get a calm surface, a low caustic,
lilies, and an automatic stone/reeds rim; do not expect the water rectangle to read as water on
its own. The ground plate paints the shore from the water cells. Grass and road areas also get
seeded grass, flower, stone and petal decals; they never land on walls, water, or the yard. The
inn rows are all `empty`; its painted wall/floor and counter/rug props are added by
`WorldBuilder`. Keep its collision and prop anchors as they are unless you intend to change the
room's layout; do not add floor or wall letters back.

## Add a quest

```text
python tools/murim_dev.py new-quest east_road_patrol --name "Patrol the East Road"
```

Fill `objective`, `outcomes`, and rewards. Every outcome needs a unique ID; dialogue and battle
code settles one of them. Rewards apply once through `QuestRules`.

## Add a dialogue

```text
python tools/murim_dev.py new-dialogue east_guard --speaker "East Road Guard"
```

Nodes contain `text` and `options`. An option may carry:

- `requires`: `quest_id`, `quest_state`, `quest_outcome`, `min_silver`, `relationship_npc_id`,
  `min_relationship`.
- `effects`: `start_quest`, `settle_quest`, `pay_silver`, `begin_battle`, `open_training`.
- `next`: the node to show after the option resolves.

Referenced quests, battles, and nodes must exist; `validate` reports each broken link.

## Add art

1. Add the drawing function in `tools/art/` using palette names only.
2. Add the output path to `tools/art/hub.py` so the manifest and drift check include it. Props
   default to 32×32; declare a larger size in `props.PROP_SIZES` (the blossom tree is 48×64, the
   counter 160×48 and the tea scroll 32×56), and mark flat ground pieces in `props.FLAT_PROPS` so they get no shadow
   and draw below actors. `WorldBuilder` draws every prop as a `Sprite2D`, y-sorted against the
   actors. The village ground is special: `ground.py` reads the map rows and writes one
   1792×1312 plate at 2× density, so change the terrain layout there, not in retired ground
   tiles.
3. Run `python tools/murim_dev.py assets --sheet` and inspect the sheet at 2×.
4. Run `python tools/murim_dev.py assets --check`; it must exit 0.
5. Look at the asset in the running game at 1280×720.

Never edit a generated PNG by hand. Change the generator and regenerate.

Text on art is never painted by an image model. Put real Chinese characters through
`tools/art/glyphs.py`, which uses the vendored OFL subsets; add a new glyph to the subset with
`fonttools` before you use it. The banner 武, signpost 青河, inn plaque 客栈, tea scroll 茶 and
battle gate 关 are the current set. Do not add fake or decorative lettering.

### Plates

The sky, hills, mist, battle vista and foreground are cut from AI-drawn references by
`tools/art/scenery.py`. The inn wall, floor and ceiling and the four portraits are drawn in code
by `tools/art/backdrops.py`.

1. To replace an outdoor plate, add a reference image to `assets/reference/` and point the
   `PLATES` table in `scenery.py` at it. Never hand-edit the generated PNG.
2. Keep the result deterministic: key, resize, snap to the palette, no random values.
3. The manifest stores the reference path and SHA-256; `assets --check` verifies the hash and
   byte-identical repeat generation.
4. Do not hand-edit the output, and do not trace an existing game, comic, or artist.

## Worked example: one new roadside NPC

```json
{
  "id": "RoadsideGuard",
  "sprite": "seo",
  "x": 520,
  "y": 300,
  "facing": "left",
  "idle": "scan",
  "message": "Roadside Guard: The east road is watched.",
  "dialogue": "east_guard"
}
```

Add it to `npcs`, run `validate`, launch the game, and interact from 520,330 facing up. Confirm
the speaker plate, portrait, typewriter, and close button behave.

## Checks

```text
python tools/murim_dev.py validate
python tools/murim_dev.py assets --check
python tools/murim_dev.py check
```

The full check also parses GDScript, runs the Godot tests, and verifies the generated harness
files. Report the real result; do not call a map finished from JSON alone.
