# Murim: Second Life

A top-down pixel-art JRPG set in an original Chinese Jianghu (Murim) world. The protagonist lives through the collapse of the martial world, dies, and wakes years earlier with memories intact and a body that has to be trained all over again.

Exploration stays on a 2D grid for collision, interaction and saves. The village, the inn and the roadside battle are drawn directly in 2D with a 128×192 pixel cast, soft shadow sprites, additive lantern pools and painted plates. See `docs/2D_PRESENTATION.md` for the layer stack and the cast budget.

The design source of truth is [`GAME_DESIGN.md`](GAME_DESIGN.md). The architecture and the active build order are in [`TECHNICAL_DESIGN.md`](TECHNICAL_DESIGN.md) and [`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md). If you are an automated coding agent picking this repository up cold, start at [`docs/NEXT_HARNESS.md`](docs/NEXT_HARNESS.md).

## Play the current slice

Requires [Godot 4.7](https://godotengine.org/) or newer on the `PATH` as `godot`.

```text
godot --path .
```

The playable slice includes Qinghe village, the inn interior, the first roadside encounter, and a small martial-progression loop with manual saving.

| Input | Action |
| --- | --- |
| Arrow keys or WASD | Move |
| E or Enter | Talk to a character, or enter a door you are facing |
| Mouse | Choose battle commands |

Talk to Instructor Seo to study and practice Straight Palm, unlock its battle command, build mastery in combat, and attempt the first Third-rate-to-Second-rate breakthrough. The Young Disciple starts with a Training Staff and one Healing Pill; battle rewards and item use update character state. Use the HUD Save and Load buttons to store one versioned slot under Godot's `user://` directory. The save format already separates character, timeline, legacy, settings, and metadata domains.

## Checks

Python 3.11+ from the standard library only. No pip packages.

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

The current slice is presentation-complete for what exists: original generated pixel art, a 128×192 animated cast at one art pixel per screen pixel, a data-driven village and inn, a 2D battle stage with soft shadows and additive lantern light, portraits, staged battle effects, and generated sound. Save/load still supports one manual slot and is not automatic. Current HP and energy persist after victory; defeat restores them for a no-penalty retry. Attributes are authored, but attribute-to-combat-stat formulas are not implemented. The timeline stores quests and relationships; regression, the calendar, and the wider vertical slice remain future milestones. Regenerate art with `python tools/murim_dev.py assets` and review it with `--sheet`.
