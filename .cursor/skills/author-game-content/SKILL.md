---
name: author-game-content
description: Add validated, stable-ID game content within the active Murim Second Life milestone.
---

# Author game content

1. Read `docs/CONTENT_AND_DATA.md` and the relevant design section.
2. Confirm the content is needed by the active milestone before creating it.
3. Use a stable ID, the repository's existing content representation, and references that validate.
4. Add or update schema/content checks and tests for meaningful conditions.
5. For cast or sprite art, read `docs/ART_DIRECTION.md` and use the `sprite-art-continuity` skill: reuse the character baseline, keep one facing/view per row, declare raw key facing, regenerate and inspect the contact sheet, and never hand-edit generated PNGs.
6. Run `python tools/murim_dev.py check`; do not hide malformed data behind runtime defaults.
