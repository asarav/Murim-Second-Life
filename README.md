# Murim: Second Life

A top-down pixel-art JRPG set in an original Korean Murim world. The protagonist lives through the collapse of the martial world, dies, and wakes years earlier with memories intact and a body that has to be trained all over again.

The design source of truth is [`GAME_DESIGN.md`](GAME_DESIGN.md). The architecture and the active build order are in [`TECHNICAL_DESIGN.md`](TECHNICAL_DESIGN.md) and [`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md). If you are an automated coding agent picking this repository up cold, start at [`docs/NEXT_HARNESS.md`](docs/NEXT_HARNESS.md).

## Play the current slice

Requires [Godot 4.7](https://godotengine.org/) or newer on the `PATH` as `godot`.

```text
godot --path .
```

The playable slice includes Qinghe village, the inn interior, and the first roadside encounter.

| Input | Action |
| --- | --- |
| Arrow keys or WASD | Move |
| E or Enter | Talk, or enter a door you are facing |
| Mouse | Choose battle commands |

The player can explore the village, talk to Instructor Seo and the innkeeper, enter the inn, and challenge the roadside bandit. The battle supports attack, defend, Straight Palm, and one Healing Pill; victory awards session-only silver and experience, while defeat allows a retry. Save/load, quests, and in-world regression are later milestones.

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
| `assets/` | Project art (not yet authored). |
| `tests/` | Godot headless tests for deterministic rules. |
| `tools/` | Validation, lint, harness sync, tests. |
| `dev/agent_sources/` | Canonical text for project instructions, agents, and skills. |

## Current limit

The game is a foundation, not a vertical slice of the full loop. Exploration and one complete battle work. Training progression, quests, saving, timeline changes, and regression remain future milestones.
