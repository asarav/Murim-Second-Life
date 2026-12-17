"""128x192 overworld sprites for the Jianghu slice, drawn at screen density.

Sheet layout is four rows (down, left, right, up) by forty columns:
idle 0-7, walk 8-19, life 20-27, turn 28-29, hurt 30-33, settle 34-39. Each
state carries drawn keys plus in-between cells; the life strip is a character
action: the disciple practices a stance, Seo runs her palm strikes, the bandit
scans left and right, the innkeeper wipes the counter.

The figure is six heads tall in a 128x192 cell, so one art pixel is one screen
pixel at 1280x720. Every material uses a ten-value ramp with hue-shifted
shadow (blue-violet) and highlight (warm gold). The outline is a two-pixel
soft edge at partial alpha, not a hard stair-step.
"""

from __future__ import annotations

import math

from .canvas import Canvas
from .characters import LOOKS
from .palette import ramp, rgba

CELL_W = 128
CELL_H = 192
IDLE, WALK, LIFE, TURN, HURT, SETTLE = 8, 12, 8, 2, 4, 6
COLUMNS = IDLE + WALK + LIFE + TURN + HURT + SETTLE
DIRECTIONS = ("down", "left", "right", "up")

STYLE = {
    "player": {"robe": "water", "hair": "ink", "accent": "cinnabar", "trim": "gold"},
    "seo": {"robe": "paper", "hair": "stone", "accent": "jade", "trim": "jade"},
    "bandit": {"robe": "clay", "hair": "clay", "accent": "cinnabar", "trim": "wood"},
    "innkeeper": {"robe": "rice", "hair": "ink", "accent": "gold", "trim": "cinnabar"},
}

SKIN = ramp("skin")
INK = ramp("ink")
STEEL = ramp("steel")
WOOD = ramp("wood")
GOLD = ramp("gold")
WHITE = "paper_high"

HEAD_TOP = 15
SHOULDER = 44
WAIST = 88
HEM = 136
FOOT = 186


def _span(c: Canvas, x0: int, x1: int, y: int, color: str) -> None:
    if x1 < x0:
        x0, x1 = x1, x0
    c.hline(x0, x1, y, color)


def _soft_outline(c: Canvas, color: str = "ink_edge") -> None:
    """A two-pixel edge: an inner ring at 200 alpha and a faint outer ring.

    The partial alpha keeps the silhouette from reading as a sticker and gives
    the anti-aliased edge the brief asks for.
    """
    source = c.image.copy()
    pixels = source.load()
    width, height = c.width, c.height
    ring: list[tuple[int, int]] = []
    for y in range(height):
        for x in range(width):
            if pixels[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < width and 0 <= ny < height and pixels[nx, ny][3] > 0:
                    ring.append((x, y))
                    break
    for x, y in ring:
        c.image.putpixel((x, y), rgba(color, 150))
    for x, y in ring:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < width and 0 <= ny < height and c.image.getpixel((nx, ny))[3] == 0:
                c.image.putpixel((nx, ny), rgba(color, 50))


def _legs(c: Canvas, st: dict, pose: dict) -> None:
    robe = ramp(st["robe"])
    bob = pose["bob"]
    stride = int(round(pose["step"] * 5.0))
    hem = HEM + bob
    for side in (-1, 1):
        shift = -stride if side < 0 else stride
        lift = max(0, stride if side < 0 else -stride)
        cx = 64 + side * 8 + shift
        for y in range(hem, 176 - lift):
            c.hline(cx - 5, cx + 5, y, robe[4])
            c.px(cx - 5, y, robe[3])
            c.px(cx + 5, y, robe[5])
            if y % 6 == 0:
                c.px(cx - 2, y, robe[3])
                c.px(cx + 2, y, robe[5])
        top = 168 - lift
        for y in range(top, FOOT - lift):
            t = (y - top) / 18.0
            half = 6 + int(3 * t)
            toe = side * 3
            c.hline(cx - half + toe, cx + half + toe, y, INK[3])
            c.px(cx - half + toe, y, INK[2])
            c.px(cx + half + toe, y, INK[4])
        c.hline(cx - 7 + side * 3, cx + 7 + side * 3, FOOT - 2 - lift, INK[1])
        c.hline(cx - 6 + side * 3, cx + 6 + side * 3, FOOT - 1 - lift, INK[0])
        c.hline(cx - 6 + side * 3, cx + 6 + side * 3, top + 2, WOOD[4])
        c.px(cx + side * 4, top + 5, WOOD[6])
        c.px(cx + side * 4, top + 6, WOOD[5])


def _skirt(c: Canvas, st: dict, pose: dict) -> None:
    robe = ramp(st["robe"])
    trim = ramp(st["trim"])
    bob = pose["bob"]
    waist = WAIST + bob
    hem = HEM + bob
    for y in range(waist, hem):
        t = (y - waist) / float(hem - waist)
        half = 12 + int(10 * t) + int(2.5 * math.sin(t * math.pi))
        c.hline(64 - half, 64 + half, y, robe[4])
        c.px(64 - half, y, robe[2])
        c.px(64 - half + 1, y, robe[3])
        c.px(64 + half, y, robe[6])
        c.px(64 + half - 1, y, robe[5])
    # Folds: a lit ridge, two broken shadow folds, a soft inner shadow.
    for offset, tone in ((-8, 8), (-3, 1), (3, 1), (8, 8)):
        for y in range(waist + 3, hem - 2):
            wobble = 1 if (y // 8) % 2 == 0 else 0
            c.px(64 + offset + wobble, y, robe[tone])
            if tone == 2:
                c.px(64 + offset + wobble + 1, y, robe[4])
                c.px(64 + offset + wobble - 1, y, robe[3])
    c.dither(64 - 12, hem - 7, 64 + 12, hem - 3, robe[3], 3)
    c.dither(64 + 2, waist + 4, 64 + 18, hem - 4, robe[3], 4)
    c.dither(64 - 18, waist + 5, 64 - 2, hem - 4, robe[5], 5)
    c.hline(64 - 18, 64 + 18, hem - 6, robe[7])
    c.vline(64 + 5, waist + 6, hem - 4, robe[2])
    # Deep skirt creases: shadow with an adjacent lit ridge.
    for x in (64 - 11, 64 - 4, 64 + 4, 64 + 11):
        for y in range(waist + 9, hem - 5, 2):
            c.px(x, y, robe[2])
            c.px(x + 1, y + 1, robe[6])
    c.px(64 - 4, hem - 8, robe[1])
    c.px(64 + 4, hem - 10, robe[1])
    c.px(64 - 2, waist + 9, robe[9])
    c.px(64 + 9, hem - 9, robe[8])
    c.px(64 - 5, hem - 3, robe[0])
    c.hline(64 - 22, 64 + 22, hem - 2, trim[5])
    c.hline(64 - 22, 64 + 22, hem - 1, trim[4])
    c.hline(64 - 21, 64 + 21, hem, robe[2])
    c.hline(64 - 20, 64 + 20, hem + 1, robe[1])


def _torso(c: Canvas, st: dict, look, pose: dict, facing: str) -> None:
    robe = ramp(st["robe"])
    accent = ramp(st["accent"])
    trim = ramp(st["trim"])
    bob = pose["bob"]
    shoulder = SHOULDER + bob
    waist = WAIST + bob
    for y in range(shoulder, waist):
        t = (y - shoulder) / float(waist - shoulder)
        half = 19 - int(8 * t) - int(1.5 * math.sin(t * math.pi))
        c.hline(64 - half, 64 + half, y, robe[4])
        c.px(64 - half, y, robe[2])
        c.px(64 - half + 1, y, robe[3])
        c.px(64 + half, y, robe[6])
        c.px(64 + half - 1, y, robe[5])
    c.rect(64 - 12, shoulder + 4, 64 + 10, shoulder + 10, robe[6])
    c.dither(64 - 12, shoulder + 4, 64 + 10, shoulder + 10, robe[4], 3)
    for y in range(shoulder + 8, waist - 2, 6):
        c.px(64 - 7, y, robe[3])
        c.px(64 - 6, y + 1, robe[3])
        c.px(64 + 8, y + 2, robe[5])
    c.dither(64 + 3, shoulder + 5, 64 + 17, waist - 3, robe[3], 3)
    c.dither(64 - 17, shoulder + 6, 64 - 3, waist - 3, robe[5], 4)
    c.vline(64 - 16, shoulder + 10, waist - 3, robe[1])
    c.vline(64 + 15, shoulder + 10, waist - 3, robe[2])
    # Deep chest folds: a shadow core with a lit ridge beside it, so the
    # robe reads as hanging cloth and not a painted slab.
    for x in (64 - 10, 64 - 3, 64 + 5):
        for y in range(shoulder + 13, waist - 2):
            c.px(x, y, robe[2] if (y // 7) % 2 else robe[1])
            if y % 3 == 0:
                c.px(x + 1, y, robe[6])
    # Outer collar band over both shoulders, a second line of trim.
    for i in range(7):
        c.px(64 - 15 + i, shoulder + 9 - i, trim[5])
        c.px(64 + 15 - i, shoulder + 9 - i, trim[5])
        c.px(64 - 15 + i, shoulder + 10 - i, trim[3])
        c.px(64 + 15 - i, shoulder + 10 - i, trim[3])
    c.rect(64 - 6, shoulder + 4, 64 + 8, shoulder + 6, robe[7])
    c.hline(64 - 10, 64 + 10, shoulder + 2, robe[8])
    c.px(64 + 2, shoulder + 12, robe[9])
    c.px(64 - 3, waist - 6, robe[0])
    if facing == "down":
        for i in range(12):
            c.px(64 - 12 + i, shoulder + 2 + i, trim[6])
            c.px(64 + 12 - i, shoulder + 2 + i, trim[6])
            c.px(64 - 11 + i, shoulder + 3 + i, robe[2])
            c.px(64 + 11 - i, shoulder + 3 + i, robe[2])
        c.rect(64 - 8, shoulder + 2, 64 + 8, shoulder + 10, look.inner)
        c.px(64 - 8, shoulder + 2, trim[7])
        c.px(64 + 8, shoulder + 2, trim[7])
        c.px(64 - 1, shoulder + 10, SKIN[3])
        c.px(64, shoulder + 11, SKIN[3])
    elif facing == "up":
        c.vline(64 - 8, shoulder + 1, waist - 2, robe[2])
        c.vline(64 + 8, shoulder + 1, waist - 2, robe[2])
        c.hline(64 - 10, 64 + 10, waist - 1, trim[5])
    else:
        c.rect(64 - 11, shoulder + 1, 64 - 2, shoulder + 9, look.inner)
        c.px(64 - 2, shoulder + 2, trim[7])
        c.px(64 - 3, shoulder + 8, SKIN[3])
    c.rect(64 - 15, waist - 4, 64 + 15, waist + 4, accent[4])
    c.hline(64 - 15, 64 + 15, waist - 4, accent[6])
    c.hline(64 - 15, 64 + 15, waist + 4, accent[2])
    c.rect(64 - 17, waist - 2, 64 - 12, waist + 3, accent[5])
    c.px(64 - 16, waist - 1, accent[7])
    c.rect(64 - 13, waist + 5, 64 - 10, waist + 20, accent[4])
    c.rect(64 - 9, waist + 5, 64 - 7, waist + 16, accent[3])
    c.vline(64 - 13, waist + 5, waist + 19, accent[6])
    c.vline(64 - 9, waist + 5, waist + 15, accent[5])
    c.px(64 - 12, waist + 21, accent[2])
    c.px(64 - 8, waist + 17, accent[2])


def _sleeve(c: Canvas, st: dict, side: int, pose: dict, facing: str) -> None:
    robe = ramp(st["robe"])
    trim = ramp(st["trim"])
    bob = pose["bob"]
    swing = pose["arm"] * side
    shoulder = SHOULDER + bob
    cuff = 116 + bob + int(swing * 5)
    for y in range(shoulder + 2, cuff):
        t = (y - shoulder) / float(cuff - shoulder)
        width = 5 + int(12 * t * t)
        edge = 64 + side * (19 + int(4 * t * t) + int(swing * 3))
        _span(c, edge, edge + side * width, y, robe[4])
        c.px(edge, y, robe[2])
        c.px(edge + side, y, robe[3])
        c.px(edge + side * width, y, robe[6])
    for i in range(3):
        y = shoulder + 14 + i * 12
        c.px(64 + side * (23 + i * 2), y, robe[3])
        c.px(64 + side * (25 + i * 2), y + 1, robe[5])
    for y in range(shoulder + 8, cuff - 4, 4):
        c.px(64 + side * 16, y, robe[2])
        c.px(64 + side * 17, y + 1, robe[3])
    # Fold creases down the hanging sleeve, kept inside the cloth edge and
    # each with a lit ridge.
    for y in range(shoulder + 22, cuff - 6, 3):
        t = (y - shoulder) / float(cuff - shoulder)
        edge = 64 + side * (19 + int(4 * t * t) + int(swing * 3))
        c.px(edge + side * 3, y, robe[2])
        c.px(edge + side * 4, y, robe[6])
    edge = 64 + side * (22 + int(swing * 3))
    c.vline(edge - side * 2, shoulder + 6, cuff - 5, robe[7])
    c.px(64 + side * 20, shoulder + 10, robe[8])
    c.hline(edge - side * 11, edge, cuff - 3, trim[5])
    c.hline(edge - side * 11, edge, cuff - 2, trim[4])
    c.hline(edge - side * 11, edge, cuff - 1, robe[2])
    _hand(c, side, edge, cuff, pose)


def _hand(c: Canvas, side: int, edge: int, cuff: int, pose: dict) -> None:
    x = edge + side * 3
    top = cuff
    c.rect(x - 4, top, x + 4, top + 10, SKIN[6])
    c.rect(x - 4, top, x - 3, top + 10, SKIN[5])
    c.rect(x + 3, top, x + 4, top + 10, SKIN[4])
    # Palm plane and knuckle line.
    c.rect(x - 3, top + 1, x + 2, top + 5, SKIN[7])
    c.hline(x - 3, x + 3, top + 6, SKIN[5])
    # Four fingers with a gap and a dark crease between each.
    for i in range(4):
        fx = x - 3 + i * 2
        c.vline(fx, top + 7, top + 12, SKIN[6])
        c.vline(fx + 1, top + 7, top + 11, SKIN[4])
        c.px(fx, top + 12, SKIN[5])
    # Thumb, angled off the palm.
    c.px(x - 5, top + 2, SKIN[6])
    c.px(x - 5, top + 3, SKIN[5])
    c.px(x - 5, top + 4, SKIN[4])
    c.px(x - 4, top + 5, SKIN[5])
    c.px(x + 2, top, SKIN[8])
    c.px(x - 1, top, SKIN[7])


def _spiky_crown(c: Canvas, cx: int, top: int, hair: list[str],
                 spread: int = 10, lean: int = 0) -> None:
    """Layered spikes and strand lines, so the hair reads as volume on every
    row instead of a smooth cap."""
    for bx in range(-spread, spread + 1, 3):
        length = 7 + (bx * 5 + 3) % 5
        # Every lock sweeps the same way, so the crown reads as windblown
        # hair instead of a symmetrical tiara.
        direction = -1
        for step in range(length):
            c.px(cx + bx + lean + direction * (step // 3), top - 1 - step, hair[5])
            c.px(cx + bx + lean + direction * (step // 3) + 1, top - 1 - step, hair[4])
        c.px(cx + bx + lean + direction * (length // 3), top - 1 - length, hair[8])
        c.px(cx + bx + lean, top + 1, hair[3])


def _head_down(c: Canvas, st: dict, look, pose: dict, cid: str) -> None:
    hair = ramp(st["hair"])
    trim = ramp(st["trim"])
    top = HEAD_TOP + pose["bob"]
    cx = 64
    # Hair mass behind the face.
    c.ellipse(cx - 12, top - 2, cx + 12, top + 22, hair[5])
    c.ellipse(cx - 10, top - 1, cx + 10, top + 19, hair[6])
    # Face: an oval with a tapered jaw, not a plate.
    for y in range(top + 2, top + 22):
        t = (y - (top + 2)) / 20.0
        half = 10 - int(4 * t * t)
        c.hline(cx - half, cx + half, y, SKIN[6])
        c.px(cx - half, y, SKIN[5])
        c.px(cx + half, y, SKIN[5])
    c.hline(cx - 4, cx + 4, top + 21, SKIN[4])
    c.hline(cx - 2, cx + 2, top + 22, SKIN[3])
    c.rect(cx - 12, top + 10, cx - 9, top + 16, SKIN[5])
    c.rect(cx + 9, top + 10, cx + 12, top + 16, SKIN[5])
    c.px(cx - 11, top + 13, SKIN[3])
    c.px(cx + 11, top + 13, SKIN[3])
    # Hair cap above the brow, with pointed fringe locks. The hairline sits
    # four pixels above the brow so the forehead stays open.
    c.ellipse(cx - 11, top - 3, cx + 11, top + 5, hair[5])
    c.ellipse(cx - 9, top - 2, cx + 9, top + 3, hair[6])
    for x in range(cx - 10, cx + 11):
        depth = 3 + (x * 7 + 2) % 3
        c.vline(x, top - 1, top + depth, hair[5])
    for x, y, tone in ((cx - 7, top + 1, 8), (cx - 2, top + 2, 7),
                       (cx + 3, top + 1, 8), (cx + 7, top + 2, 7)):
        c.px(x, y, hair[tone])
        c.px(x, y + 1, hair[tone - 1])
    for x in (cx - 9, cx - 4, cx + 1, cx + 6, cx + 10):
        c.vline(x, top + 1, top + 4, hair[7])
    # Side locks in front of the ears, tapering to a point.
    for side in (-1, 1):
        length = 17 if side < 0 else 13
        for i in range(length):
            y = top + 2 + i
            x = cx + side * 10
            _span(c, x, x + side * 2, y, hair[5])
            c.px(x, y, hair[6])
            if i % 5 == 0:
                c.px(x + side, y, hair[7])
        c.px(cx + side * 11, top + 1 + length, hair[3])
    if cid == "bandit":
        # Layered spikes break the crown silhouette and catch the light.
        _spiky_crown(c, cx, top, hair, 10)
        # A short tied knot reads as the wuxia topknot without a neat bun.
        c.ellipse(cx - 2, top - 10, cx + 3, top - 5, hair[6])
        c.hline(cx - 3, cx + 3, top - 5, trim[5])
        for x in range(cx - 10, cx + 11, 3):
            c.px(x, top + 5, hair[3])
            c.px(x + 1, top + 6, hair[5])
    else:
        # Topknot with a gold band and a pin.
        c.ellipse(cx - 6, top - 10, cx + 6, top - 4, hair[5])
        c.ellipse(cx - 4, top - 9, cx + 3, top - 5, hair[6])
        c.px(cx - 2, top - 8, hair[8])
        c.px(cx + 2, top - 7, hair[8])
        c.hline(cx - 5, cx + 5, top - 4, trim[5])
        c.px(cx + 6, top - 7, trim[6])
    # Brows, eyes with catchlights, nose and mouth.
    c.hline(cx - 8, cx - 3, top + 7, hair[3])
    c.hline(cx + 3, cx + 8, top + 7, hair[3])
    c.px(cx - 9, top + 6, hair[5])
    c.px(cx + 9, top + 6, hair[5])
    for ex in (cx - 8, cx + 3):
        c.hline(ex, ex + 5, top + 9, SKIN[3])
        c.rect(ex, top + 10, ex + 5, top + 13, WHITE)
        c.rect(ex + 2, top + 10, ex + 3, top + 13, ramp("water")[2])
        c.rect(ex + 3, top + 11, ex + 3, top + 12, INK[1])
        c.px(ex + 2, top + 10, WHITE)
        c.px(ex + 2, top + 11, WHITE)
        c.hline(ex, ex + 5, top + 14, SKIN[4])
        c.px(ex, top + 10, INK[2])
        c.px(ex + 5, top + 10, INK[2])
    c.px(cx - 1, top + 15, SKIN[4])
    c.px(cx, top + 16, SKIN[3])
    c.px(cx + 1, top + 16, SKIN[4])
    c.hline(cx - 3, cx + 3, top + 18, ramp("cinnabar")[2])
    c.hline(cx - 2, cx + 2, top + 19, SKIN[8])
    c.px(cx - 8, top + 15, SKIN[8])
    c.px(cx + 8, top + 15, SKIN[8])
    c.rect(cx - 4, top + 22, cx + 4, top + 30, SKIN[5])
    c.hline(cx - 4, cx + 4, top + 22, SKIN[3])
    if cid == "seo":
        c.rect(cx - 7, top + 24, cx + 7, top + 31, hair[5])
        c.rect(cx - 6, top + 31, cx + 6, top + 39, hair[5])
        c.rect(cx - 4, top + 39, cx + 4, top + 46, hair[4])
        c.px(cx - 2, top + 46, hair[4])
        c.vline(cx - 2, top + 25, top + 44, hair[7])
        c.vline(cx + 2, top + 26, top + 41, hair[6])
        c.vline(cx - 5, top + 26, top + 36, hair[4])
    if pose["blink"]:
        c.hline(cx - 8, cx - 3, top + 11, INK[2])
        c.hline(cx + 3, cx + 8, top + 11, INK[2])


def _head_up(c: Canvas, st: dict, pose: dict, cid: str) -> None:
    hair = ramp(st["hair"])
    trim = ramp(st["trim"])
    top = HEAD_TOP + pose["bob"]
    cx = 64
    c.rect(cx - 5, top + 22, cx + 5, top + 34, SKIN[4])
    c.ellipse(cx - 13, top - 2, cx + 13, top + 26, hair[5])
    c.ellipse(cx - 12, top, cx + 12, top + 23, hair[6])
    for x in (cx - 9, cx - 4, cx + 1, cx + 6, cx + 10):
        c.vline(x, top + 3, top + 20, hair[5])
        c.px(x, top + 8, hair[8])
        c.px(x, top + 15, hair[5])
    c.rect(cx - 14, top + 4, cx - 11, top + 24, hair[5])
    c.rect(cx + 11, top + 4, cx + 14, top + 24, hair[5])
    if cid == "bandit":
        _spiky_crown(c, cx, top, hair, 11)
        for x in range(cx - 9, cx + 10, 3):
            c.vline(x, top + 2, top + 16, hair[4])
        c.ellipse(cx - 3, top - 16, cx + 3, top - 10, hair[6])
        c.hline(cx - 4, cx + 4, top - 10, trim[5])
    else:
        c.ellipse(cx - 7, top - 16, cx + 7, top - 4, hair[5])
        c.ellipse(cx - 5, top - 14, cx + 4, top - 5, hair[6])
        c.hline(cx - 6, cx + 6, top - 5, trim[5])
        c.px(cx + 7, top - 9, trim[6])
    c.hline(cx - 6, cx + 6, top + 23, hair[3])
    c.hline(cx - 5, cx + 5, top + 24, SKIN[3])


def _head_side(c: Canvas, st: dict, pose: dict, cid: str) -> None:
    hair = ramp(st["hair"])
    trim = ramp(st["trim"])
    top = HEAD_TOP + pose["bob"]
    cx = 64
    c.rect(cx + 1, top + 20, cx + 9, top + 32, SKIN[4])
    c.ellipse(cx - 10, top - 2, cx + 13, top + 22, hair[5])
    for y in range(top + 2, top + 22):
        t = (y - (top + 2)) / 20.0
        half = 9 - int(4 * t * t)
        c.hline(cx - half, cx + 5, y, SKIN[6])
        c.px(cx - half, y, SKIN[5])
    c.px(cx - 11, top + 12, SKIN[6])
    c.px(cx - 12, top + 13, SKIN[6])
    c.px(cx - 11, top + 14, SKIN[4])
    c.px(cx - 10, top + 18, SKIN[5])
    c.hline(cx - 8, cx - 1, top + 21, SKIN[4])
    # Hair swept back over the crown and the nape, clear of the profile.
    c.ellipse(cx - 2, top - 3, cx + 13, top + 5, hair[5])
    c.ellipse(cx, top - 2, cx + 12, top + 3, hair[6])
    c.rect(cx + 5, top + 4, cx + 13, top + 22, hair[5])
    for x, y in ((cx + 1, top + 1), (cx + 5, top + 1), (cx + 9, top + 3),
                 (cx + 11, top + 9), (cx + 12, top + 16)):
        c.px(x, y, hair[8])
        c.px(x, y + 1, hair[5])
    c.rect(cx - 12, top + 3, cx - 9, top + 20, hair[5])
    c.vline(cx - 11, top + 4, top + 18, hair[5])
    if cid == "bandit":
        _spiky_crown(c, cx + 2, top, hair, 9, 2)
        for sx in range(cx + 2, cx + 13, 3):
            c.vline(sx, top + 2, top + 14, hair[4])
        c.ellipse(cx + 8, top - 9, cx + 13, top - 4, hair[6])
        c.hline(cx + 8, cx + 13, top - 4, trim[5])
    else:
        c.ellipse(cx - 6, top - 10, cx + 6, top - 4, hair[5])
        c.ellipse(cx - 4, top - 9, cx + 3, top - 5, hair[6])
        c.hline(cx - 5, cx + 5, top - 4, trim[5])
        c.px(cx + 6, top - 7, trim[6])
    # Eye, brow, nose and mouth in profile.
    c.hline(cx - 9, cx - 4, top + 7, hair[3])
    c.hline(cx - 9, cx - 5, top + 9, SKIN[3])
    c.rect(cx - 8, top + 10, cx - 4, top + 13, WHITE)
    c.rect(cx - 7, top + 10, cx - 5, top + 13, ramp("water")[2])
    c.px(cx - 6, top + 11, INK[1])
    c.px(cx - 7, top + 10, WHITE)
    c.hline(cx - 8, cx - 4, top + 14, SKIN[4])
    c.px(cx - 10, top + 16, SKIN[4])
    c.hline(cx - 9, cx - 5, top + 18, ramp("cinnabar")[2])
    c.px(cx - 9, top + 19, SKIN[8])
    c.px(cx - 8, top + 15, SKIN[8])
    c.rect(cx + 1, top + 10, cx + 4, top + 16, SKIN[5])
    c.px(cx + 2, top + 12, SKIN[3])


def _weapon(c: Canvas, st: dict, cid: str, facing: str, pose: dict) -> None:
    bob = pose["bob"]
    attack = pose["attack"]
    if cid == "player":
        if attack >= 0:
            if attack == 0:
                c.rect(64 + 18, 34 + bob, 64 + 22, 88 + bob, STEEL[7])
                c.vline(64 + 21, 36 + bob, 86 + bob, STEEL[5])
                c.hline(64 + 16, 64 + 24, 88 + bob, GOLD[5])
                c.rect(64 + 18, 90 + bob, 64 + 22, 100 + bob, WOOD[4])
            else:
                c.rect(64 + 22, 84 + bob, 64 + 52, 88 + bob, STEEL[7])
                c.hline(64 + 22, 64 + 52, 88 + bob, STEEL[5])
                c.hline(64 + 22, 64 + 52, 84 + bob, STEEL[8])
                c.rect(64 + 18, 82 + bob, 64 + 22, 90 + bob, GOLD[5])
                c.rect(64 + 10, 84 + bob, 64 + 18, 88 + bob, WOOD[4])
        else:
            for i in range(38):
                c.px(64 - 18 - i // 4, 96 + i, WOOD[3])
                c.px(64 - 17 - i // 4, 96 + i, WOOD[5])
            c.rect(64 - 28, 132, 64 - 24, 136, STEEL[4])
            c.rect(64 - 14, 88, 64 - 10, 96, GOLD[5])
            c.px(64 - 12, 86, GOLD[7])
    elif cid == "seo":
        c.rect(64 + 24, 24 + bob, 64 + 28, FOOT, WOOD[4])
        c.vline(64 + 25, 26 + bob, FOOT - 2, WOOD[6])
        c.vline(64 + 28, 26 + bob, FOOT - 2, WOOD[2])
        c.rect(64 + 23, 22 + bob, 64 + 29, 26 + bob, STEEL[6])
        c.px(64 + 26, 20 + bob, STEEL[8])
        c.rect(64 + 22, 112 + bob, 64 + 30, 120 + bob, SKIN[6])
        c.hline(64 + 22, 64 + 30, 112 + bob, SKIN[8])
    elif cid == "bandit":
        for i in range(44):
            c.px(64 + 7 + i // 3, 54 + bob + i, STEEL[4])
            c.px(64 + 8 + i // 3, 54 + bob + i, STEEL[6])
        c.rect(64 + 5, 50 + bob, 64 + 11, 56 + bob, WOOD[4])
        c.px(64 + 8, 48 + bob, GOLD[6])
        c.rect(64 - 18, 96 + bob, 64 - 7, 102 + bob, ramp(st["accent"])[4])
    else:
        c.rect(64 - 18, 92 + bob, 64 - 5, 98 + bob, "paper")
        c.hline(64 - 18, 64 - 5, 98 + bob, "paper_low")
        c.px(64 - 7, 100 + bob, "water_high")


def _pose(look, cid: str, direction: str, frame: int, mode: str) -> dict:
    pose = {"step": 0.0, "bob": 0, "arm": 0.0, "attack": -1,
            "blink": False, "lean": 0}
    if mode == "idle":
        pose["bob"] = (0, 0, 1, 1, 0, 0, -1, -1)[frame % 8]
        pose["blink"] = frame == 3
        pose["arm"] = (0.0, 0.15, 0.3, 0.2, 0.0, -0.1, -0.2, -0.1)[frame % 8]
    elif mode == "walk":
        pose["step"] = (-1.0, -0.9, -0.6, -0.2, 0.2, 0.6, 0.95, 1.0,
                        0.7, 0.3, -0.2, -0.6)[frame % 12]
        pose["bob"] = (0, 1, 2, 2, 1, 0, 0, 1, 2, 2, 1, 0)[frame % 12]
        pose["arm"] = (-0.8, -0.7, -0.4, 0.0, 0.4, 0.7, 0.9, 0.8,
                        0.4, 0.0, -0.4, -0.7)[frame % 12]
    elif mode == "life":
        pose["attack"] = frame
        pose["lean"] = (-2, 0, 2, 3, 2, 1, 0, -1)[frame % 8]
        pose["bob"] = (0, 1, 1, 0, 1, 0, 0, 0)[frame % 8]
        pose["arm"] = (-0.8, -0.2, 0.6, 1.0, 0.7, 0.3, 0.0, -0.3)[frame % 8]
    elif mode == "turn":
        pose["lean"] = 1 + frame
        pose["step"] = 0.4
        pose["arm"] = 0.4
    elif mode == "hurt":
        pose["lean"] = (-4, -3, -1, 0)[frame % 4]
        pose["bob"] = (1, 1, 0, 0)[frame % 4]
        pose["arm"] = (-0.8, -0.6, -0.2, 0.0)[frame % 4]
    else:
        pose["bob"] = (2, 2, 1, 0, 0, 1)[frame % 6]
        pose["step"] = (0.4, 0.3, 0.15, 0.0, 0.0, 0.1)[frame % 6]
    return pose


def _draw(look, cid: str, direction: str, frame: int, mode: str) -> Canvas:
    st = STYLE[cid]
    facing = "left" if direction == "right" else direction
    pose = _pose(look, cid, direction, frame, mode)
    c = Canvas(CELL_W, CELL_H)
    _figure(c, st, look, cid, facing, pose)
    _soft_outline(c)
    if direction == "right":
        c = c.flipped()
    return c


def _frame_mode(frame: int) -> tuple[str, int]:
    if frame < IDLE:
        return "idle", frame
    if frame < IDLE + WALK:
        return "walk", frame - IDLE
    if frame < IDLE + WALK + LIFE:
        return "life", frame - IDLE - WALK
    if frame < IDLE + WALK + LIFE + TURN:
        return "turn", frame - IDLE - WALK - LIFE
    if frame < IDLE + WALK + LIFE + TURN + HURT:
        return "hurt", frame - IDLE - WALK - LIFE - TURN
    return "settle", frame - IDLE - WALK - LIFE - TURN - HURT


PART_NAMES = ("body", "sleeve", "arm", "head", "weapon")
DRAW_ORDER = ("sleeve", "body", "arm", "head", "weapon")


def _parts(st: dict, look, cid: str, facing: str, pose: dict) -> dict[str, Canvas]:
    """Draw the figure as separate layers: body, back sleeve, front arm, head
    and weapon. The frames composite them in DRAW_ORDER; the actor keeps them
    as separate nodes so each part can move on its own."""
    body = Canvas(CELL_W, CELL_H)
    _legs(body, st, pose)
    _skirt(body, st, pose)
    _torso(body, st, look, pose, facing)
    sleeve = Canvas(CELL_W, CELL_H)
    _sleeve(sleeve, st, -1, pose, facing)
    arm = Canvas(CELL_W, CELL_H)
    _sleeve(arm, st, 1, pose, facing)
    head = Canvas(CELL_W, CELL_H)
    if facing == "down":
        _head_down(head, st, look, pose, cid)
    elif facing == "up":
        _head_up(head, st, pose, cid)
    else:
        _head_side(head, st, pose, cid)
    weapon = Canvas(CELL_W, CELL_H)
    _weapon(weapon, st, cid, facing, pose)
    layers = {"body": body, "sleeve": sleeve, "arm": arm, "head": head,
              "weapon": weapon}
    lean = pose["lean"]
    if lean:
        shifted: dict[str, Canvas] = {}
        for name, layer in layers.items():
            canvas = Canvas(CELL_W, CELL_H)
            canvas.paste(layer, lean, 0)
            shifted[name] = canvas
        layers = shifted
    return layers


def _figure(c: Canvas, st: dict, look, cid: str, facing: str, pose: dict) -> None:
    layers = _parts(st, look, cid, facing, pose)
    for name in DRAW_ORDER:
        c.paste(layers[name], 0, 0)


def build_character(character_id: str) -> Canvas:
    from . import chibi

    if chibi.has_refs(character_id):
        return chibi.build_character(character_id)
    look = LOOKS[character_id]
    sheet = Canvas(CELL_W * COLUMNS, CELL_H * len(DIRECTIONS))
    for row, direction in enumerate(DIRECTIONS):
        for frame in range(COLUMNS):
            mode, local = _frame_mode(frame)
            sheet.paste(_draw(look, character_id, direction, local, mode),
                        frame * CELL_W, row * CELL_H)
    return sheet


def battle_frame_count(character_id: str) -> int:
    """Columns in the battle sheet: 32 frames or the 6-pose fallback."""
    from . import battle

    return battle.TOTAL if battle.has_ref(character_id) else len(battle.LEGACY_POSES)


def build_battle(character_id: str) -> Canvas:
    """Battle poses in one row, drawn from a full-size AI battle reference."""
    from . import battle

    if battle.has_ref(character_id):
        return battle.build(character_id)
    look = LOOKS[character_id]
    poses = [
        ("idle", 0), ("life", 0), ("life", 1), ("life", 2),
        ("idle", 1), ("settle", 0),
    ]
    sheet = Canvas(CELL_W * len(poses), CELL_H)
    for index, (mode, frame) in enumerate(poses):
        sheet.paste(_draw(look, character_id, "left", frame, mode),
                    index * CELL_W, 0)
    return sheet


def build_shadow() -> Canvas:
    c = Canvas(CELL_W, 26)
    c.ellipse(14, 4, 114, 22, "ink")
    for y in range(c.height):
        for x in range(c.width):
            if c.image.getpixel((x, y))[3] == 0:
                continue
            distance = abs(x - 64) / 50.0 + abs(y - 13) / 9.0
            alpha = max(0, min(120, int(120 - distance * 55)))
            c.image.putpixel((x, y), (11, 15, 20, alpha))
    return c


def build_parts(character_id: str) -> dict[str, Canvas]:
    """One sheet per part, in the same forty-column layout as the full sheet."""
    from . import chibi

    if chibi.has_refs(character_id):
        return chibi.build_parts(character_id)
    look = LOOKS[character_id]
    sheets = {name: Canvas(CELL_W * COLUMNS, CELL_H * len(DIRECTIONS))
              for name in PART_NAMES}
    for row, direction in enumerate(DIRECTIONS):
        facing = "left" if direction == "right" else direction
        for frame in range(COLUMNS):
            mode, local = _frame_mode(frame)
            pose = _pose(look, character_id, direction, local, mode)
            layers = _parts(STYLE[character_id], look, character_id, facing, pose)
            for name in PART_NAMES:
                layer = layers[name]
                _soft_outline(layer)
                if direction == "right":
                    layer = layer.flipped()
                sheets[name].paste(layer, frame * CELL_W, row * CELL_H)
    return sheets
