"""Fallback portrait busts, drawn from palette colours only.

The outdoor plates and the inn interior plates (wall, floor, ceiling) are cut
from AI-drawn art in `scenery.py`. What is left here is the fallback portrait
bust used when a character has no AI portrait reference.
"""

from __future__ import annotations

from .canvas import Canvas
from .palette import ramp

PORTRAIT_SIZE = 96


def portrait(character_id: str) -> Canvas:
    """A painted 96x96 bust: hair, face, eyes and robe, all palette pixels."""
    from .characters import LOOKS
    from .characters_hd import STYLE

    look = LOOKS[character_id]
    style = STYLE[character_id]
    hair = ramp(style["hair"])
    robe = ramp(style["robe"])
    accent = ramp(style["accent"])
    skin = ramp("skin")
    trim = ramp(style["trim"])
    c = Canvas(PORTRAIT_SIZE, PORTRAIT_SIZE)
    # Warm wash with a cool rim, so the bust sits in the same light as the map.
    for y in range(PORTRAIT_SIZE):
        tone = 0.0 if y < 24 else (y - 24) / 71.0
        c.hline(0, PORTRAIT_SIZE - 1, y, "clay_low" if tone < 0.5 else "wood")
    c.dither(0, 0, PORTRAIT_SIZE - 1, PORTRAIT_SIZE - 1, "clay_low", 5)
    c.disc(48, 40, 34, "wood_dark")
    # Shoulders and collar.
    c.rect(12, 66, 84, 95, robe[4])
    c.hline(12, 84, 66, robe[6])
    c.hline(12, 84, 95, robe[2])
    c.rect(38, 60, 58, 74, skin[5])
    for i in range(16):
        c.px(38 - i + 4, 66 + i, trim[6])
        c.px(58 + i - 4, 66 + i, trim[6])
    c.rect(42, 70, 54, 76, look.inner)
    c.rect(40, 84, 56, 88, accent[4])
    # Head: oval face, fringe, side locks, eyes, brows, nose, mouth.
    for y in range(20, 62):
        t = (y - 20) / 42.0
        half = 17 - int(7 * t * t)
        c.hline(48 - half, 48 + half, y, skin[6])
        c.px(48 - half, y, skin[5])
        c.px(48 + half, y, skin[5])
    c.hline(42, 54, 60, skin[4])
    c.hline(44, 52, 61, skin[3])
    c.rect(28, 34, 32, 48, skin[5])
    c.rect(64, 34, 68, 48, skin[5])
    c.ellipse(30, 8, 66, 52, hair[4])
    c.ellipse(32, 12, 64, 44, hair[5])
    c.ellipse(30, 6, 66, 28, hair[4])
    for x in range(31, 66):
        c.vline(x, 8, 16 + (x * 5 + 3) % 4, hair[4])
    for x in (34, 41, 48, 55, 62):
        c.vline(x, 10, 20, hair[7])
    for side in (-1, 1):
        c.rect(48 + side * 17, 20, 48 + side * 21, 52, hair[4])
        c.vline(48 + side * 19, 22, 50, hair[6])
        c.px(48 + side * 20, 53, hair[3])
    c.ellipse(38, 2, 58, 12, hair[4])
    c.ellipse(41, 4, 55, 10, hair[6])
    c.hline(39, 57, 11, trim[5])
    c.px(59, 6, trim[6])
    for ex in (36, 54):
        c.hline(ex, ex + 9, 32, hair[3])
        c.rect(ex, 35, ex + 9, 42, "paper_high")
        c.rect(ex + 3, 35, ex + 7, 42, ramp("water")[2])
        c.rect(ex + 4, 36, ex + 6, 40, "ink")
        c.px(ex + 3, 35, "paper_high")
        c.px(ex + 3, 36, "paper_high")
        c.hline(ex, ex + 9, 43, skin[4])
    c.px(47, 46, skin[4])
    c.px(48, 47, skin[3])
    c.px(49, 47, skin[4])
    c.hline(43, 53, 51, ramp("cinnabar")[2])
    c.hline(44, 52, 52, skin[8])
    c.px(31, 40, skin[8])
    c.px(65, 40, skin[8])
    if character_id == "seo":
        c.rect(36, 52, 60, 60, hair[4])
        c.rect(40, 60, 56, 70, hair[4])
        c.vline(44, 54, 68, hair[6])
        c.vline(52, 54, 66, hair[6])
    elif character_id == "bandit":
        for x, y in ((30, 8), (34, 4), (40, 6), (52, 4), (58, 7), (64, 10)):
            c.px(x, y, hair[4])
        c.px(38, 44, skin[3])
        c.px(38, 45, skin[3])
    elif character_id == "innkeeper":
        c.ellipse(56, 6, 72, 20, hair[4])
        c.ellipse(58, 8, 70, 18, hair[6])
        c.hline(56, 72, 16, trim[5])
    c.rect(0, 0, PORTRAIT_SIZE - 1, 1, "ink_soft")
    c.rect(0, PORTRAIT_SIZE - 2, PORTRAIT_SIZE - 1, PORTRAIT_SIZE - 1, "ink_soft")
    return c
