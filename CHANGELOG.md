# Changelog

The project uses this file for player-visible and architecture-visible changes. Design intent stays in `GAME_DESIGN.md`. Locked technical decisions stay in `TECHNICAL_DESIGN.md`.

## Unreleased

### Added

- Technical design, milestone plan, presentation/content guidance, agent workflow, and enforceable development guardrails.
- Godot 4.7 project with a playable top-down Qinghe village and county inn, collision, Instructor Seo and innkeeper interactions, and door transitions.
- First complete turn-based encounter, initiated by interacting with the roadside bandit; includes speed order, attack, defend, energy-cost technique, healing item, victory/defeat, session rewards, and retry after defeat.
- Stable-ID JSON records for the protagonist, roadside bandit, Straight Palm, Healing Pill, and encounter, with runtime reference/schema/stat validation.
- Basic battle UI and return-to-village flow; victory disables the encounter for the current session.
- Unit tests for interaction rules and Python tooling, plus a Godot integration test covering the village-to-inn round trip.
- Godot unit/integration coverage for combat math, turn order, command constraints, defeat, complete victory/rewards, and scene transitions.
- `tools/murim_dev.py` for project/content validation, GDScript style and Godot parse checks, Python and Godot tests, and deterministic harness synchronization with check-only drift detection.
- Canonical project instructions, two focused agents, and three skills published for GitHub Copilot, OpenCode, Cursor, Freebuff, Kilo Code, and Cline.
- `docs/NEXT_HARNESS.md` updated to reflect the verified Milestone 1 state and next milestone.

### Not yet implemented

- Save/load, quests, regression gameplay, authored pixel-art assets, and the wider Qinghe vertical-slice content remain future work.

## 0.0.0

- Repository created with the foundational design specification.
