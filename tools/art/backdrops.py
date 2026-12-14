"""Indoor plates and portrait busts, drawn from palette colours only.

The outdoor plates (sky, hills, mist, battle vista, foreground) are cut from
AI-drawn art in `scenery.py`. What is left here is the inn interior and the
four portrait busts: 1:1 pixel art at the target density, no resampling.
"""

from __future__ import annotations

import random

from .canvas import Canvas
from .palette import ramp

WIDTH = 640
INN_FLOOR_WIDTH = 640
INN_FLOOR_HEIGHT = 144


def inn_floor() -> Canvas:
    """A large warm plank floor; the counter and rug are props on top."""
    c = Canvas(INN_FLOOR_WIDTH, INN_FLOOR_HEIGHT)
    c.rect(0, 0, INN_FLOOR_WIDTH - 1, INN_FLOOR_HEIGHT - 1, "wood_high")
    rng = random.Random(77)
    board = 26
    # Long boards run away from the camera; butt joints are rare and staggered.
    for column in range(0, INN_FLOOR_WIDTH, board):
        c.vline(column, 0, INN_FLOOR_HEIGHT - 1, "wood_dark")
        c.vline(column + 1, 0, INN_FLOOR_HEIGHT - 1, "wood_high")
        c.vline(column + 2, 0, INN_FLOOR_HEIGHT - 1, "wood_low")
        joint = (column * 73) % 150
        for y in range(joint, INN_FLOOR_HEIGHT, 150):
            c.hline(column + 3, column + board - 1, y, "wood_dark")
            c.hline(column + 4, column + board - 1, y + 1, "wood_low")
        for _ in range(18):
            y = rng.randrange(4, INN_FLOOR_HEIGHT - 6)
            x = rng.randrange(column + 4, column + board - 3)
            c.vline(x, y, y + rng.randrange(3, 10), "wood_low")
            c.px(x, y, "wood_high")
        # Long grain, not a diagonal dither: the old hatch read as noise.
        for _ in range(10):
            gy = rng.randrange(2, INN_FLOOR_HEIGHT - 4)
            gx = rng.randrange(column + 4, column + board - 3)
            c.vline(gx, gy, gy + rng.randrange(6, 22), "wood_high")
            c.px(gx + 1, gy + 2, "wood")
    # Soft contact shadow at the wall and a darker rim at the far edge.
    # Warm lamp falloff from the back wall, deep shadow at the near edge.
    for y in range(0, 46):
        if y % 3 == 0:
            c.dither(0, y, INN_FLOOR_WIDTH - 1, y, "lantern", 7)
    c.dither(0, 0, INN_FLOOR_WIDTH - 1, 5, "wood_dark", 2)
    for y in range(104, INN_FLOOR_HEIGHT):
        c.dither(0, y, INN_FLOOR_WIDTH - 1, y, "clay_low", 5)
    c.dither(0, INN_FLOOR_HEIGHT - 3, INN_FLOOR_WIDTH - 1, INN_FLOOR_HEIGHT - 1,
             "wood_dark", 2)
    return c


def inn_ceiling() -> Canvas:
    """Warm timber ceiling above the inn back wall, so the frame has no void.

    Lantern light reaches this far, so the ceiling carries the same warm timber
    values as the room instead of a near-black band: it runs from `wood_high`
    at the back to `clay` and a lit `rice_low` course above the wall.
    """
    c = Canvas(INN_FLOOR_WIDTH, 112)
    for y in range(112):
        if y < 30:
            colour = "wood_high"
        elif y < 74:
            colour = "clay"
        else:
            colour = "rice_low"
        c.hline(0, INN_FLOOR_WIDTH - 1, y, colour)
    # Dithered steps between the bands, so there is no hard line.
    c.dither(0, 22, INN_FLOOR_WIDTH - 1, 38, "clay", 2)
    c.dither(0, 66, INN_FLOOR_WIDTH - 1, 82, "rice_low", 3)
    # Two timber beams so the ceiling reads as structure, not a void.
    for y in (40, 78):
        c.rect(0, y, INN_FLOOR_WIDTH - 1, y + 6, "wood_low")
        c.hline(0, INN_FLOOR_WIDTH - 1, y, "wood_high")
        c.hline(0, INN_FLOOR_WIDTH - 1, y + 7, "wood_dark")
    return c


def inn_wash() -> Canvas:
    c = Canvas(WIDTH, 360)
    c.rect(0, 0, WIDTH - 1, 359, "ink_soft")
    c.dither(0, 0, WIDTH - 1, 359, "wood_dark", 4)
    c.rect(0, 0, WIDTH - 1, 60, "wood_low")
    c.rect(0, 300, WIDTH - 1, 359, "wood_dark")
    return c


def inn_wall() -> Canvas:
    """Amber inn back wall, 640x112: timber, lit lattice, shelves, jars."""
    c = Canvas(WIDTH, 112)
    wood = ramp("wood")
    gold = ramp("gold")
    paper = ramp("paper")
    clay = ramp("clay")
    c.rect(0, 0, WIDTH - 1, 111, "wood_dark")
    c.rect(0, 6, WIDTH - 1, 108, wood[3])
    c.dither(0, 8, WIDTH - 1, 106, wood[4], 4)
    c.hline(0, WIDTH - 1, 6, wood[5])
    c.hline(0, WIDTH - 1, 108, wood[2])
    for x in range(0, WIDTH, 80):
        c.rect(x, 0, x + 6, 111, wood[2])
        c.vline(x + 1, 0, 111, wood[5])
        c.vline(x + 5, 0, 111, wood[1])
    # Three lit lattice windows with an amber pool under each.
    for x in (78, 270, 462):
        c.rect(x, 20, x + 100, 78, "ink_soft")
        c.rect(x + 4, 24, x + 96, 74, gold[8])
        c.rect(x + 4, 24, x + 96, 40, gold[9])
        for gx in range(x + 4, x + 97, 12):
            c.vline(gx, 24, 74, wood[2])
        for gy in range(24, 75, 10):
            c.hline(x + 4, x + 96, gy, wood[3])
        for gy in (78, 84, 90):
            c.dither(x - 10, gy, x + 110, gy + 2, gold[6], 2)
    # Shelves with jars between the windows.
    for x in (196, 388, 580):
        c.rect(x, 58, x + 34, 61, wood[2])
        c.hline(x, x + 33, 58, wood[5])
        for i in range(3):
            jar = x + 2 + i * 10
            c.rect(jar, 44, jar + 7, 57, clay[4])
            c.rect(jar + 1, 45, jar + 6, 49, clay[6])
            c.px(jar + 3, 43, clay[2])
    c.rect(0, 96, WIDTH - 1, 111, wood[2])
    c.hline(0, WIDTH - 1, 96, wood[6])
    return c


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
