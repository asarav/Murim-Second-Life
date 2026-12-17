# Murim: Second Life

A top-down pixel-art JRPG set in an original Chinese Jianghu (Murim) world. The protagonist lives through the collapse of the martial world, dies, and wakes years earlier with memories intact and a body that has to be trained all over again.

Exploration stays on a 2D grid for collision, interaction and saves. The village, the inn and the roadside battle are drawn directly in 2D with a 128×192 pixel cast, soft shadow sprites, additive lantern pools and painted plates. See `docs/2D_PRESENTATION.md` for the layer stack and the cast budget.

The design source of truth is [`GAME_DESIGN.md`](GAME_DESIGN.md). The detailed cultivation, combat, and inventory model is in [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md). The architecture and the active build order are in [`TECHNICAL_DESIGN.md`](TECHNICAL_DESIGN.md) and [`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md). If you are an automated coding agent picking this repository up cold, start at [`docs/NEXT_HARNESS.md`](docs/NEXT_HARNESS.md).

## Screenshots

| Qinghe Village | Training with Instructor Seo |
| --- | --- |
| ![Qinghe Village exploration](docs/screenshots/village.png) | ![Training with Instructor Seo](docs/screenshots/training.png) |
| **Roadside battle** | **Status and inventory** |
| ![Roadside battle](docs/screenshots/battle.png) | ![Status and inventory panel](docs/screenshots/inventory.png) |
| **Training stinger** | **The inn** |
| ![Training stinger](docs/screenshots/training-stinger.png) | ![The inn interior](docs/screenshots/inn.png) |

## Play the current slice

Requires [Godot 4.7](https://godotengine.org/) or newer on the `PATH` as `godot`.

```text
godot --path .
```

The playable slice includes Qinghe village, the inn interior, the first roadside encounter, a small martial-progression loop, manual saving, and the first scripted life regression. Use **Meditate (1 day)** in the pause menu to advance the calendar and trigger the authored Qinghe events.

| Input | Action |
| --- | --- |
| Arrow keys or WASD | Move |
| E or Enter | Talk to a character, or enter a door you are facing |
| Mouse | Choose battle commands |

Talk to Instructor Seo to study and practice Straight Palm, unlock its battle command, build mastery in combat, and attempt the first Third-rate-to-Second-rate breakthrough. The Young Disciple starts with a Training Staff, one Healing Pill, one Straight Palm Manual and two Travel Rations. Open **Status** in the pause menu to view the character sheet and use or read inventory items; battle rewards and item use update character state. On the eighth day, the first-life catastrophe triggers regression into a new life: knowledge and technique comprehension survive, but body resources and possessions reset to the authored starting inventory. The HUD shows the date and life count. Use the Save and Load buttons in the pause menu to store one versioned slot under Godot's `user://` directory. The save format separates character, timeline, legacy, settings, and metadata domains.

Qi is the internal-energy resource and is shown as **Qi** in the HUD, battle card, training panel and status panel. Current and maximum Qi use `current_qi` and `max_qi`, and Straight Palm's `qi_cost` is its Qi cost. The first cultivation and inventory slice adds unified item data across all ten categories, item use/read rules, status effects (`guard`, `stagger`, `bleed`), explicit save migrations to `CharacterState` v2 and `SaveSlot` v3, and the Status/Inventory panel. The remaining cultivation foundation adds learnable methods (`normal`, `demonic`, `origin_qi`) with one active method, health technique costs, one active external style for basic attacks, meridians that raise Qi capacity and gate breakthroughs, fusion recipes, teachers, gleaning, and meditation progress. Knowledge survives regression; attributes, Qi capacity, meridians, realm, execution, mastery, inventory and silver reset. See [`docs/CULTIVATION_AND_COMBAT.md`](docs/CULTIVATION_AND_COMBAT.md); methods, styles, meridians, fusion, meditation progress and Milestone 6 content are not live yet.

## Checks

Python 3.11+ with Pillow and numpy installed for the art tooling and checks:

```text
pip install -r requirements.txt
```

The rest of the tooling uses the standard library.

```text
python tools/murim_dev.py check
```

`check` regenerates nothing. It validates content files, lints GDScript against the project rules, confirms agent and skill files match their sources, and runs the Godot headless tests. Run it before a commit.

Useful pieces of that command:

```text
python tools/murim_dev.py validate
python tools/murim_dev.py lint
python tools/murim_dev.py test
python tools/murim_dev.py sync --check
```

## Regenerating harness files

Agents and skills are generated from `dev/agent_sources/`. Edit the source, then run:

```text
python tools/murim_dev.py sync
```

Do not hand-edit files marked as generated. `sync --check` fails when a published copy drifts.

## Repository map

| Path | Role |
| --- | --- |
| `GAME_DESIGN.md` | What the game is. Mechanics and fantasy. |
| `docs/CULTIVATION_AND_COMBAT.md` | Cultivation methods, techniques, styles, meridians, inventory, learning, and regression retention design. |
| `TECHNICAL_DESIGN.md` | How the project is built, and the decisions that are already locked. |
| `docs/IMPLEMENTATION_PLAN.md` | Milestone sequence, file-level tasks, exit tests. |
| `docs/NEXT_HARNESS.md` | First file for a coding agent that was not in the original session. |
| `data/` | Authored content. Maps, dialogue, origin stats. |
| `scripts/` | Rules and presentation. Combat rules do not live in UI scripts. |
| `scenes/` | Godot scenes. |
| `assets/` | Generated project art, painted plates and audio, rebuilt by `tools/art`. |
| `tests/` | Godot headless tests for deterministic rules. |
| `tools/` | Validation, lint, harness sync, tests. |
| `dev/agent_sources/` | Canonical text for project instructions, agents, and skills. |

## Current limit

The current slice is presentation-complete for what exists: original generated pixel art, a 128×192 animated cast at one art pixel per screen pixel, a data-driven village and inn, a 2D battle stage with soft shadows and additive lantern light, portraits, staged battle effects, and generated sound. Outdoor art comes from AI-drawn keyframe references cut and palette-snapped by `tools/art/refs.py` and `tools/art/strips.py`: the ground grass tile, four-frame grass sway, three-frame blossom-tree sway, four-frame water ripple, twelve-frame drawn wind gusts and four fixed cloud windows. Headless tests watch the real village and check that those drawn frames or regions change between consecutive samples and that clouds drift. Save/load still supports one manual slot and is not automatic. Current HP and Qi persist after victory; defeat restores them for a no-penalty retry. Attributes are authored, but attribute-to-combat-stat formulas are not implemented. The timeline stores a 12-month × 30-day calendar, quests, relationships, and fired events; persistent legacy stores the life journal, previous-life history, and retained technique comprehension. Milestone 5A (calendar, authored events, and regression) is implemented. The first slice of the cultivation and inventory foundation (Qi naming and save migrations, unified items, status effects and the Status/Inventory panel) is implemented; the foundation itself is not complete yet and more foundation slices remain before the wider vertical slice. Regenerate art with `python tools/murim_dev.py assets` and review it with `--sheet`.
