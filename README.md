# Murim: Second Life

A top-down pixel-art JRPG set in an original Korean Murim world. The protagonist lives through the collapse of the martial world, dies, and wakes years earlier with memories intact and a body that has to be trained all over again.

The design source of truth is [`GAME_DESIGN.md`](GAME_DESIGN.md). The architecture and the active build order are in [`TECHNICAL_DESIGN.md`](TECHNICAL_DESIGN.md) and [`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md). If you are an automated coding agent picking this repository up cold, start at [`docs/NEXT_HARNESS.md`](docs/NEXT_HARNESS.md).

## Play the current slice

Requires [Godot 4.7](https://godotengine.org/) or newer on the `PATH` as `godot`.

```text
godot --path .
```

The slice is Qinghe County at dusk, plus the inn interior.

| Input | Action |
| --- | --- |
| Arrow keys or WASD | Move |
| E or Enter | Talk, or enter a door you are facing |
| F5 | Save slot 1 |
| F9 | Load slot 1 |

The player can walk the village, talk to Instructor Seo and the innkeeper, enter the inn, and leave again. Position, the open map, and the legacy/timeline/character split survive save and load. This is Milestone 1. Combat, quests, and an in-world regression are later milestones. The regression *state rules* already exist and are tested so later story work does not invent a second save model.

## Checks

Python 3.11+ from the standard library only. No pip packages.

```text
python tools/murim_dev.py check
```

`check` regenerates nothing. It validates content files, lints GDScript against the project rules, confirms agent and skill files match their sources, and runs the Godot headless tests. Run it before a commit. The git `pre-commit` hook installed by `python tools/murim_dev.py install-hooks` runs the same command.

Useful pieces of that command:

```text
python tools/murim_dev.py validate
python tools/murim_dev.py lint
python tools/murim_dev.py test
python tools/murim_dev.py sync --check
python tools/murim_dev.py screenshot
```

`screenshot` writes `build/preview_village.png` and `build/preview_inn.png`. That folder is gitignored.

## Regenerating art and harness files

Pixel art under `assets/` is generated from `tools/generate_art.py` and committed so a fresh clone runs without a generation step. Edit the generator, then run:

```text
python tools/murim_dev.py generate-art
```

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
| `scripts/` | Rules and presentation. Rules do not live in UI scripts. |
| `scenes/` | Godot scenes. |
| `assets/` | Committed generated art. |
| `tests/` | Godot headless tests for deterministic rules. |
| `tools/` | Validation, lint, art, harness sync, tests. |
| `dev/agent_sources/` | Canonical text for project instructions, agents, and skills. |

## Current limit

The game is a foundation, not a vertical slice of the full loop. Exploration of two maps works. The defining loop in the design document (train, fight, earn, change history, regress) is specified and partially structured in save data, and it is not yet playable beyond walking and talking.
