---
name: author-game-content
description: Add validated, stable-ID game content within the active Murim Second Life milestone.
---

# Author game content

1. Read `docs/CONTENT_AND_DATA.md` and the relevant design section.
2. Confirm the content is needed by the active milestone before creating it.
3. Use a stable ID, the repository's existing content representation, and references that validate.
4. Add or update schema/content checks and tests for meaningful conditions.
5. Run `python tools/murim_dev.py check`; do not hide malformed data behind runtime defaults.
