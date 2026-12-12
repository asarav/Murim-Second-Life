# Technical Design

This document records implementation choices. [`GAME_DESIGN.md`](GAME_DESIGN.md) remains authoritative for game identity and mechanics. A design-level change requires the human's approval before implementation.

## Current baseline

The initial repository baseline contained design and handoff documents only. Milestones 1 and 2 are now playable; do not infer later features from the design roadmap.

## Locked decisions

- Use Godot 4 and GDScript. Keep the camera and exploration top-down, never isometric.
- Keep rules and persistence logic in reusable scripts, apart from scene/UI presentation.
- Give authored content stable IDs. Keep early content small and data-driven only where it improves reuse or validation.
- Keep persistent legacy, current timeline, and current character as separate save stores. Version saves and add explicit migrations; regression creates a new timeline rather than undoing mutations.
- Test deterministic rules without rendering or opening a game scene. Use scene-level checks for integration behavior.
- Prefer simple scenes and explicit ownership over global mutable state or speculative abstractions.

## First battle implementation choices

`GAME_DESIGN.md` specifies turn-based combat, speed-influenced turn order, attack/defend/technique/item commands, internal-energy costs, and victory/defeat. It does not prescribe a damage equation or first-encounter party size. These implementation choices support the first encounter without narrowing the later design:

- The first encounter is one protagonist against one roadside bandit. Encounter and combatant records use stable IDs in JSON; rules and effects remain in GDScript.
- Each round orders actors by descending speed; the protagonist acts first on a tie. The enemy uses a basic automatic attack when its turn arrives. The first encounter needs no target selection.
- Basic damage is `max(1, attacker.attack + technique_power - target.defense)`. Defend halves the next incoming hit (rounding down, minimum one).
- The one authored martial technique adds its power to the damage formula and consumes its energy cost. A healing item restores its authored amount and is limited by encounter quantity.
- The encounter awards authored silver and experience on victory only. These values live in the current game session; saving and character progression are Milestone 3 work.
- Defeat has no persistent penalty in this first encounter. The player can retry; victory disables the encounter for the current session.

## Project shape

```text
assets/       Original/generated project art
data/         Authored content
dev/          Canonical agent, skill, and harness sources
docs/         Implementation and contributor guidance
scenes/       Godot presentation and world scenes
scripts/      Gameplay rules and reusable systems
tests/        Deterministic unit and integration checks
tools/        Validation, harness synchronization, and test runner
```

Only add directories when a real feature needs them. Generated harness copies are not canonical; edit `dev/agent_sources/` and run the sync tool.

## Verification

`python tools/murim_dev.py check` is the project quality gate. It validates required project/content structure and JSON, checks GDScript whitespace/line length and parses the Godot project, runs Python and Godot unit/integration tests, and checks that all published harness files match their canonical sources.
