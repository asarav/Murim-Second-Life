---
name: sprite-art-continuity
description: Preserve character baseline, view, facing, and palette continuity when adding or changing sprite art in Murim Second Life.
---

# Preserve sprite art continuity

1. Read `docs/ART_DIRECTION.md` and `docs/2D_PRESENTATION.md` before editing cast or battle art.
2. Reuse the character's existing field side chibi baseline (`assets/reference/<id>_chibi_*`) and the character's own drawn keys. Never mix a separate full-size drawing, another character, or another view into an action, hurt, settle or battle sheet.
3. Treat side-facing art as a left-facing contract: the field left row faces left, the right row mirrors it exactly, and the battle stage mirrors only the player. Side rows use side-profile keys only; the down row uses camera-facing keys only.
4. Declare the facing of every raw drawn attack key in `tools/art/chibi.py` (`ATTACK_KEY_FACING`) or `tools/art/battle.py` (`STRIP_FACING`). Mirror right-facing keys to left before use; mark unusable keys `unused`. Do not rely on the raw key order or guess a mirror flag in a view table.
5. Keep hurt and settle in the row's own view, keep the weapon sheathed or drawn per `battle.CONTINUITY`, and keep every cell palette-limited, grounded on the common ground line, and derived from the baseline reference recorded in the manifest.
6. Never hand-edit a generated PNG. Change the generator, run `python tools/murim_dev.py assets --sheet`, and inspect `assets/preview.png` at 2x: left-row side poses face left, right row mirrors, battle idle/windup/strike/guard/hurt/victory share idle facing, hurt/settle stay in view, and face/costume/palette match idle.
7. Update the pinned declarations in `tests/test_facing.py` only after visually checking the source keys, then run `python tools/murim_dev.py check` and report actual results.
