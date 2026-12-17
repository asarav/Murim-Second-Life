---
name: implement-godot-feature
description: Implement a small, testable feature in the active Murim Second Life Godot milestone.
---

# Implement a Godot feature

1. Read the next-harness handoff, the active milestone task, and relevant `GAME_DESIGN.md` sections.
2. Inspect existing call sites, scenes, scripts, data, and tests before choosing an implementation.
3. Separate deterministic game rules from scene/UI code. Reuse existing helpers and stable IDs.
4. Implement the smallest complete behavior without starting blocked milestones.
5. Add focused unit tests for deterministic behavior; add an integration test for scene or input wiring.
6. If the change touches sprites, animations, or battle staging, follow the `sprite-art-continuity` skill and `docs/ART_DIRECTION.md`: keep the character baseline and view, normalize facing to left, inspect the regenerated preview and running view, and run `tests/test_facing.py`.
7. Run focused tests and `python tools/murim_dev.py check`.
8. Update docs that describe changed architecture or verified project state. Report actual results and limitations.
