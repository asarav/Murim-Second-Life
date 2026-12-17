# Murim: Second Life — Project Instructions

## Authority and scope

- Read `docs/NEXT_HARNESS.md` first, then `GAME_DESIGN.md` and the active milestone guidance in `docs/`.
- `GAME_DESIGN.md` is authoritative for game identity and mechanics. Do not silently reinterpret it or reopen a documented technical decision.
- Work only on the active milestone's first unblocked task. A later milestone stays blocked until the active exit check passes.
- Prefer the smallest playable and testable change. Do not build hypothetical systems or empty scaffolding.

## Engineering rules

- Use Godot 4 and readable GDScript. Keep game rules and persistence logic out of UI/scene presentation scripts.
- Keep authored content stable-ID based and validate it. Do not create data files for content not needed by the active feature.
- Preserve separate persistent legacy, current timeline, and current character state in save architecture. A regression creates a new timeline, not an undo stack.
- Inspect nearby code and its tests before editing. Preserve existing behavior and follow established project patterns.
- Add or update focused unit tests for deterministic behavior changes and integration tests for scene/input wiring. Do not claim completion from static scaffolding alone.
- Edit canonical agent/skill files only under `dev/agent_sources/`. Regenerate published copies with `python tools/murim_dev.py sync`; never hand-edit generated outputs.
- Keep sprite art on one character baseline and one view per row. Never mix a separate full-size drawing or another view into an action, hurt, settle, or battle sheet. Side art faces left: the left row faces left, the right row mirrors it, and battle stage mirrors only the player. Declare raw attack-key facing in `tools/art/chibi.py` or `tools/art/battle.py` and mirror right-facing keys before use. Follow `docs/ART_DIRECTION.md` and the `sprite-art-continuity` skill.
- Never hand-edit generated PNGs. After a sprite change, regenerate assets, inspect `assets/preview.png` for facing, view, baseline and weapon continuity, and run `tests/test_facing.py` / `tests/test_assets.py`.
- Run `python tools/murim_dev.py check` before reporting completion. Report which checks actually ran and any unavailable prerequisites.

## Completion report

State the behavior implemented, the files/components changed, the tests and checks run with their actual result, and any remaining limitations. Do not claim tests passed if they were skipped or failed.
