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
- Versioned current-character state contract seeded from the Young Disciple definition, with separate core attributes, realm, combat resources, technique comprehension/mastery/execution, equipment, inventory, and training insight; JSON round-trip and validation tests.
- Versioned save-slot envelope with distinct character, timeline, legacy, settings, and metadata domains; migrates character-only records and rejects invalid envelopes.
- Reusable martial progression rules for study, deliberate practice, execution unlocks, technique-use mastery, and optional insight-funded training; battle silver/insight now belong to current-character state.
- Authored and tested Third-rate-to-Second-rate breakthrough with attribute, Straight Palm execution/mastery, and training-insight prerequisites.
- Integrated the Training Staff weapon bonus and Healing Pill inventory into battle preparation and consumption.
- Added Instructor Seo's training/status panel, execution-gated battle techniques, and manual versioned save/load buttons.
- `tools/murim_dev.py` for project/content validation, GDScript style and Godot parse checks, Python and Godot tests, and deterministic harness synchronization with check-only drift detection.
- Canonical project instructions, two focused agents, and three skills published for GitHub Copilot, OpenCode, Cursor, Freebuff, Kilo Code, and Cline.
- `docs/NEXT_HARNESS.md` updated to reflect the verified Milestone 1 state and next milestone.
- Authored "Clear the Road" dialogue and quest: Instructor Seo offers the job, and the bandit can be fought or paid, with a different reward and a different change to Seo's standing per outcome.
- Dialogue definitions with conditional start nodes, option conditions, and effects; quest rules that apply authored rewards exactly once; and a validated `TimelineState` save domain for quest states and NPC relationships.
- Dialogue panel scene and wiring, plus unit and scene integration tests for conditions, both outcomes, and save/load persistence.

### Not yet implemented

- Time-sensitive quest conditions, calendar and time simulation, regression gameplay, authored pixel-art assets, and the wider Qinghe vertical-slice content remain future work.

## 0.0.0

- Repository created with the foundational design specification.
