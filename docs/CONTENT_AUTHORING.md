# Content Authoring

Short workflow for adding a map, quest, or dialogue with the presentation pipeline.

## Before you start

```text
python tools/murim_dev.py validate
python tools/murim_dev.py assets --check
```

Both must pass. Read `docs/ART_DIRECTION.md` before you add art. For techniques, items, combatants, cultivation methods, styles, meridians, status effects, or fusion recipes, read `docs/CULTIVATION_AND_COMBAT.md` first and keep the current-slice versus planned status in mind.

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
Water areas get a drawn ripple surface, bobbing lily pads (below the actors) and occasional
sparkle glints; do not expect the water rectangle to read as water on its own. The ground plate
paints the shore from the water cells. Grass and road areas also get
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
  `min_relationship`, `legacy_journal` (a journal ID defined by an authored event).
- `effects`: `start_quest`, `settle_quest`, `pay_silver`, `begin_battle`, `open_training`.
- `next`: the node to show after the option resolves.

Referenced quests, battles, nodes, and journal IDs must exist; `validate` reports each broken
link. Teaching effects for techniques, styles, and methods are specified in
`docs/CULTIVATION_AND_COMBAT.md`; do not add them to dialogue until a later foundation slice
adds their data schema and validation.

## Add combat or cultivation content

The current slice has one technique, `data/techniques/straight_palm.json` (schema v2), with `id`,
`name`, `description`, `brush_name`, `qi_cost` (3), `power` and `status_effects`; it applies
`stagger` to the enemy for two turns. Starting equipment and items live in `data/equipment/` and
`data/items/`; items use schema v2 with `name`, `description`, `category`, `stackable`, `icon`
and the category-specific fields (`effect`, `teaches`, `equipment_slot` or `quest_id`). Status
effects live in `data/status_effects/<id>.json` with schema v1: `id`, `name`, `description`,
`icon`, `target`, `duration`, `stacking` (`refresh`), `resist_tags` and `effects`
(`incoming_damage_percent`, `outgoing_damage`, `turn_damage`, `ends_on_hit`). Character records
author attributes, `max_qi` and `starting_inventory` in `data/characters/young_disciple.json`.
`CharacterState` v2 and `SaveSlot` v3 own the Qi and item fields; older `Energy` records migrate
explicitly. When adding an item, pick one of the ten schema categories, give it an icon under
`assets/icons/`, keep cross-references valid, and add tests for any new rule. Planned methods,
styles, meridians, fusion recipes and teaching effects are still out of scope; do not add fields
for them before their loaders and validators exist, and do not put combat rules in scene scripts.

## Add a time event

Author `data/events/<id>.json` with `schema_version: 1`, a matching `id`, `title`, `message`, a
calendar `trigger_date` (`year`, `month`, `day` in the 12×30 calendar), and arrays
`requires_legacy_journal` and `forbids_legacy_journal`. Optionally add `journal` (`id`, `text`)
to record knowledge in persistent legacy, and `regression` (`target_date`, `summary`) to reset
the body and start a new life. Journal IDs referenced by other events or by dialogue
`legacy_journal` conditions must be defined by some event. Test an event in game by opening the
pause menu and choosing **Meditate (1 day)** until its trigger date; Day 8 of Year 1 fires the
first Qinghe catastrophe.

## Add art

1. Read `docs/ART_DIRECTION.md`; for cast, animation or battle art, also use the
   `sprite-art-continuity` skill.
2. Add the drawing function in `tools/art/` using palette names only.
3. Add the output path to `tools/art/hub.py` so the manifest and drift check include it. Third-party
   placeholder icons are separate: edit `tools/art/placeholders.py` and their CC0 sources under
   `assets/third_party/`; read `docs/THIRD_PARTY_ASSETS.md` first and do not treat them as final art. Props
   default to 32×32; declare a larger size in `props.PROP_SIZES` (the blossom tree is 48×64, the
   counter 160×48 and the tea scroll 32×56), and mark flat ground pieces in `props.FLAT_PROPS` so they get no shadow
   and draw below actors. `WorldBuilder` draws every prop as a `Sprite2D`, y-sorted against the
   actors. The village ground is special: `ground.py` reads the map rows and writes one
   1792×1312 plate at 2× density, so change the terrain layout there, not in retired ground
   tiles.
4. Keep one character on one baseline: derive every field and battle cell from the character's
   own field side chibi cells, keep hurt and settle in the row's own view, and never mix a
   separate full-size drawing or another view. Side art faces left: the left row faces left, the
   right row mirrors it exactly, and battle stage mirrors only the player. Declare raw attack-key
   facing in `tools/art/chibi.py` (`ATTACK_KEY_FACING`) or `tools/art/battle.py` (`STRIP_FACING`)
   and mirror right-facing keys to left before use; front-view keys stay on the down row and
   side-view keys stay on side rows. Keep the weapon sheathed or drawn per `battle.CONTINUITY`.
5. Run `python tools/murim_dev.py assets --sheet` and inspect the sheet at 2×: left-row side
   poses face left, right row mirrors, battle action cells share the idle facing, hurt/settle
   stay in view, and the weapon state is unchanged.
6. Run `python tools/murim_dev.py assets --check`; it must exit 0. Placeholder icons are
   regenerated from `assets/third_party/` and verified against their recorded hashes.
7. Look at the asset in the running game at 1280×720.

Never edit a generated PNG by hand. Change the generator and regenerate. `tests/test_facing.py`
pins the facing declarations and checks row mirroring, battle-key normalization, manifest
contracts and battle-stage flip wiring; `tests/test_assets.py` checks the palette, baseline
cells, grounding, hurt view widths and weapon state.

Text on art is never painted by an image model. Put real Chinese characters through
`tools/art/glyphs.py`, which uses the vendored OFL subsets; add a new glyph to the subset with
`fonttools` before you use it. The banner 武, signpost 青河, inn plaque 客栈, tea scroll 茶 and
battle gate 关 are the current set. Do not add fake or decorative lettering.

### Plates

The sky, hills, mist, wilds sky, battle vista, foreground and one inn interior plate, plus the
animated scenery strips (grass, tree, water, wind and clouds, including the `grass_2/3` and
`tree_2/3` variants) and the tileable grass ground tile, are cut from AI-drawn references by
`tools/art/scenery.py`; the four portraits are cut by `tools/art/portraits.py`.
`tools/art/backdrops.py` keeps only the fallback portrait bust for a character without an AI
reference. Every animated scene sheet is sliced by `tools/art/strips.py::slice_cells()` from its
own drawn keyframe sheet in `assets/reference/` (`scenery_grass.png`, `scenery_grass_2.png`,
`scenery_grass_3.png`, `scenery_tree.png`, `scenery_tree_2.png`, `scenery_tree_3.png`,
`scenery_water.png`, `scenery_wind.png`, `scenery_clouds.png`); clouds also pass through
`refs.key_flat_background()` first. The
village and battle ground plates in `tools/art/ground.py` copy pixels from drawn tiles:
the grass tile comes from `scenery.frames("ground")` (`strips.slice_cells()`), and the dirt,
yard and stone tiles come from `refs.tile()`.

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
