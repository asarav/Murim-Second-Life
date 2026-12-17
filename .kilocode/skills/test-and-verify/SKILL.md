---
name: test-and-verify
description: Add focused regression tests and run Murim Second Life's enforced quality checks.
---

# Test and verify

1. Read `docs/GUARDRAILS.md`; identify behavior that should fail before the fix and pass after it.
2. Put deterministic rules in unit tests that do not require rendering. Cover boundaries and invalid inputs when relevant.
3. Use a scene-level integration check for behavior that depends on scene composition, transitions, or input.
4. For sprite, animation, or battle-art changes, run `tests/test_facing.py` and `tests/test_assets.py` and inspect `assets/preview.png` for facing, view, baseline and weapon continuity before the full check.
5. Run the focused test first, then `python tools/murim_dev.py check`.
6. Confirm `sync --check` detects source/output drift. Never run sync as a substitute for checking.
7. Report exact commands and pass/fail results. A missing runtime is a blocker, not a pass.
