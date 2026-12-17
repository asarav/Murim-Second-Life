# Development Guardrails

## For every change

1. Read the applicable design and technical guidance and inspect existing code before editing.
2. Keep the change within the active milestone and preserve existing behavior.
3. Add or update focused unit tests for changed deterministic behavior. Add scene/integration coverage when a feature depends on scene wiring or input.
4. Run `python tools/murim_dev.py check`. Fix failures before claiming completion or publishing a change. If a required tool is unavailable, state that explicitly and do not claim its checks passed.
5. Update technical documentation when architecture or data formats change; keep the README and handoff aligned with verified behavior.

## Quality gate

The single `check` command must run:

- project/content validation;
- GDScript parsing/linting using the project's Godot runtime;
- deterministic unit tests and scene-level integration tests;
- Python unit tests for developer tooling; and
- harness synchronization in check-only mode, which fails on missing or stale generated copies.

Keep focused subcommands available for diagnosis. Checks must be deterministic and must not rewrite source files in check mode.

## Sprite art continuity and facing

- One character has one baseline: field and battle art derive from the character's own field side chibi cells. Never mix a separate full-size drawing, another character, or another view into an action, hurt, settle, or battle sheet.
- Side art faces left by contract: the field left row faces left, the right row mirrors it exactly, and the battle stage flips only the player. Raw attack keys face mixed directions; declare each key in `tools/art/chibi.py` (`ATTACK_KEY_FACING`) or `tools/art/battle.py` (`STRIP_FACING`) and normalize right-facing keys to left before use. Never place a front-view key on a side row or a side-view key on the down row.
- Keep hurt and settle in the row's own view, keep the weapon sheathed or drawn per `battle.CONTINUITY`, and keep every cell palette-limited and grounded on the common ground line.
- Do not hand-edit generated PNGs. Change the generator, run `python tools/murim_dev.py assets --sheet`, inspect the preview at 2x (plus the running game) for facing and view continuity, then run `python tools/murim_dev.py check`.
- Gates: `tests/test_facing.py` pins the declared facing tables, checks exact left/right row mirroring, action-key mirroring, battle-key normalization, manifest facing contracts and battle-stage flip wiring. `tests/test_assets.py` checks palette, field baseline equality, grounding, hurt view widths and weapon state. `assets --check` checks drift and provenance.

## Cultivation, combat, and inventory

- Read `docs/CULTIVATION_AND_COMBAT.md` before adding techniques, methods, styles, meridians, status effects, fusion recipes, or inventory categories. `GAME_DESIGN.md` remains the source of truth for mechanics.
- Qi is the canonical name for the internal-energy resource. UI labels read Qi, `CharacterState` v2 stores `current_qi` and combat stat `max_qi`, and Straight Palm uses `qi_cost` in schema v2. Keep the explicit character and save-slot migrations that map old `Energy` records (`max_energy`, `current_energy`, `energy_cost`) loadable; do not rename canonical fields again without a new migration.
- Keep known methods and styles separate from the one active method/style, keep opened meridians and Qi capacity in current-character/body state, and keep retained comprehension and journal knowledge in persistent legacy. Regression resets the body, not knowledge.
- Keep combat rules out of UI and scene scripts. A new content schema needs stable IDs, loaders, validation and cross-reference checks, deterministic rule tests, and save migration tests before the feature is complete.

## Scope and safety

- Do not skip a red milestone exit check to start later gameplay.
- Do not add empty subsystems or dependencies without a current use.
- Do not hand-edit generated harness copies or generated assets.
- Do not claim a feature is complete because a class, menu, or scene exists; verify the behavior and persistence required by the feature.
- Use only original or appropriately licensed assets.
