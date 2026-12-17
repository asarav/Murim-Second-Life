"""UI kit: gradient nine-slice frames, buttons, bars, icons and badges.

All colours come from the shared palette ramps, so the richer glass-like
frames still pass the art gate. Deep ink gradients, lit top edges, coloured
glow rims, gold hairlines and cinnabar seals replace the old flat fills.
"""

from __future__ import annotations

from .canvas import Canvas
from .palette import rgb, rgba


def _inside(x: int, y: int, x0: int, y0: int, x1: int, y1: int, radius: int) -> bool:
    if x < x0 or x > x1 or y < y0 or y > y1:
        return False
    cx = min(max(x, x0 + radius), x1 - radius)
    cy = min(max(y, y0 + radius), y1 - radius)
    dx = x - cx
    dy = y - cy
    return dx * dx + dy * dy <= radius * radius + radius


def _round_rect(c: Canvas, x0: int, y0: int, x1: int, y1: int, radius: int,
                color: str, alpha: int = 255) -> None:
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            if _inside(x, y, x0, y0, x1, y1, radius):
                c.px(x, y, color, alpha)


def _vertical_gradient(c: Canvas, x0: int, y0: int, x1: int, y1: int, radius: int,
                       colors: list[str], alpha: int = 255) -> None:
    height = max(1, y1 - y0)
    for y in range(y0, y1 + 1):
        t = (y - y0) / height
        index = min(len(colors) - 1, int(round(t * (len(colors) - 1))))
        color = colors[index]
        for x in range(x0, x1 + 1):
            if _inside(x, y, x0, y0, x1, y1, radius):
                c.px(x, y, color, alpha)


def window(border: int = 12) -> Canvas:
    """Glass-lacquer panel: lit gold top edge, deep ink glass, corner seal."""
    size = 64
    c = Canvas(size, size)
    # Coloured outer glow rim.
    _round_rect(c, 0, 0, size - 1, size - 1, 7, "gold_5", 64)
    _round_rect(c, 1, 1, size - 2, size - 2, 6, "ink_1", 255)
    # Gold frame, bright at the top and cooled toward the lower edge.
    for y in range(2, size - 2):
        t = (y - 2) / (size - 5)
        if t < 0.14:
            color = "gold_9"
        elif t < 0.4:
            color = "gold_7"
        elif t < 0.75:
            color = "gold_5"
        else:
            color = "sky_4"
        for x in range(2, size - 2):
            if _inside(x, y, 2, 2, size - 3, size - 3, 5):
                c.px(x, y, color)
    # Glass body: lit top band, uniform glass centre (stretched by nine-slice),
    # and a cooler shadow band along the bottom edge.
    for y in range(4, size - 4):
        if y <= 15:
            t = (y - 4) / 11
            if t < 0.3:
                color = "ink_6"
            elif t < 0.65:
                color = "ink_5"
            else:
                color = "ink_4"
        elif y >= 49:
            t = (y - 49) / 10
            color = "ink_4" if t < 0.35 else "ink_3" if t < 0.75 else "ink_2"
        else:
            color = "ink_4"
        for x in range(4, size - 4):
            if _inside(x, y, 4, 4, size - 5, size - 5, 4):
                c.px(x, y, color, 244)
    # Lit glass highlight and cool inner shadow hairline.
    c.rect(16, 5, 47, 5, "sky_4", 150)
    c.rect(22, 6, 41, 6, "paper_high", 80)
    c.rect(12, 59, 51, 59, "sky_2", 140)
    c.rect(14, 49, 49, 49, "ink_2", 90)
    # Corner brackets and a cinnabar seal.
    c.rect(7, 9, 15, 20, "cinnabar_6")
    c.rect(8, 10, 14, 19, "cinnabar_7")
    c.rect(9, 11, 13, 12, "cinnabar_9", 180)
    c.px(11, 14, "gold_8")
    c.px(12, 14, "gold_8")
    c.px(11, 15, "gold_8")
    for x, y, sx, sy in ((7, 22, 1, 1), (size - 8, 22, -1, 1),
                         (7, size - 23, 1, -1), (size - 8, size - 23, -1, -1)):
        c.rect(x, y, x + sx * 5, y, "gold_8")
        c.rect(x, y, x, y + sy * 5, "gold_8")
        c.px(x + sx * 2, y + sy * 2, "gold_9")
    return c


def button(state: str) -> Canvas:
    """Gradient glass button; focus uses a bright gold rim and left accent bar."""
    size = 32
    c = Canvas(size, size)
    if state == "disabled":
        _round_rect(c, 0, 0, size - 1, size - 1, 5, "ink_2", 220)
        _round_rect(c, 1, 1, size - 2, size - 2, 4, "ink_4", 255)
        _round_rect(c, 2, 2, size - 3, size - 3, 3, "ink_2", 255)
        _vertical_gradient(c, 3, 3, size - 4, size - 4, 3,
                           ["ink_3", "ink_2", "ink_2", "ink_1"], 240)
        c.rect(6, 8, size - 7, 8, "ink_4", 120)
        return c
    accent = {
        "normal": ("steel_5", 90),
        "hover": ("gold_7", 120),
        "pressed": ("gold_6", 80),
        "focus": ("gold_8", 140),
    }[state]
    _round_rect(c, 0, 0, size - 1, size - 1, 5, accent[0], accent[1])
    _round_rect(c, 1, 1, size - 2, size - 2, 4, "ink_1", 255)
    border = "gold_8" if state in ("hover", "focus") else "gold_6" if state == "pressed" else "steel_4"
    _round_rect(c, 1, 1, size - 2, size - 2, 4, border, 255)
    _round_rect(c, 2, 2, size - 3, size - 3, 3, "ink_2", 255)
    if state == "focus":
        fills = ["wood_4", "wood_3", "ink_4", "ink_3"]
    elif state == "hover":
        fills = ["sky_4", "sky_2", "ink_5", "ink_4"]
    elif state == "pressed":
        fills = ["ink_2", "ink_3", "wood_2", "wood_1"]
    else:
        fills = ["sky_3", "sky_2", "ink_5", "ink_3"]
    _vertical_gradient(c, 3, 3, size - 4, size - 4, 3, fills, 248)
    # Lit top edge and soft bottom shade.
    c.rect(6, 4, size - 7, 4, "gold_8" if state in ("hover", "focus") else "sky_5", 120)
    c.rect(5, 5, size - 6, 5, "paper_high", 60)
    c.rect(5, size - 5, size - 6, size - 5, "ink_1", 170)
    c.rect(5, size - 6, size - 6, size - 6, "wood_2" if state == "pressed" else "ink_2", 120)
    if state == "focus":
        # Bright left caret bar, visibly wider and brighter than the normal rim.
        c.rect(2, 4, 5, size - 5, "gold_8")
        c.rect(3, 5, 4, size - 6, "lantern_9")
        c.rect(6, 4, 6, size - 5, "gold_6")
    elif state == "hover":
        c.rect(3, 4, 4, size - 5, "gold_7", 180)
    elif state == "pressed":
        c.rect(4, size - 5, size - 5, size - 5, "cinnabar_6", 200)
        c.rect(4, 4, size - 5, 4, "ink_1", 140)
    else:
        c.rect(3, 8, 3, size - 9, "sky_4", 90)
        c.rect(size - 4, 8, size - 4, size - 9, "sky_4", 70)
    return c


def console_panel() -> Canvas:
    """Wide bottom battle console: cool glass top-lit rule above deep ink."""
    width, height = 24, 64
    c = Canvas(width, height)
    for y in range(height):
        t = y / (height - 1)
        if y <= 2:
            color = "gold_8" if y == 0 else "gold_6"
        elif y == 3:
            color = "sky_4"
        elif t < 0.28:
            color = "sky_2"
        elif t < 0.62:
            color = "ink_5"
        elif t < 0.88:
            color = "ink_4"
        else:
            color = "ink_2"
        alpha = 248 if y > 2 else 235
        c.rect(0, y, width - 1, y, color, alpha)
    c.rect(0, height - 2, width - 1, height - 2, "cinnabar_5", 120)
    c.rect(0, height - 1, width - 1, height - 1, "ink_1", 255)
    c.rect(0, 8, width - 1, 8, "gold_4", 45)
    return c


def bar_frame(width: int = 72, height: int = 12) -> Canvas:
    c = Canvas(width, height)
    _round_rect(c, 0, 0, width - 1, height - 1, 4, "ink_1", 255)
    _round_rect(c, 1, 1, width - 2, height - 2, 3, "gold_6", 255)
    _round_rect(c, 2, 2, width - 3, height - 3, 2, "ink_2", 255)
    c.rect(4, 2, width - 5, 2, "ink_1", 220)
    c.rect(4, height - 3, width - 5, height - 3, "gold_3", 70)
    return c


def bar_fill(width: int = 64, height: int = 6, tone: str = "hp") -> Canvas:
    c = Canvas(width, height)
    family = {"hp": "cinnabar", "energy": "jade", "exp": "lantern"}[tone]
    if tone == "exp":
        stops = ["lantern_9", "gold_7", "gold_6", "lantern_5"]
    elif tone == "hp":
        stops = ["cinnabar_8", "cinnabar_7", "cinnabar_6", "cinnabar_4"]
    else:
        stops = ["jade_8", "jade_7", "jade_5", "jade_4"]
    height_span = max(1, height - 1)
    for y in range(height):
        index = min(len(stops) - 1, int(round(y / height_span * (len(stops) - 1))))
        c.rect(0, y, width - 1, y, stops[index])
    c.rect(0, 0, width - 1, 0, "paper_high", 150)
    c.rect(1, 1, width - 2, 1, "white", 70)
    c.rect(0, height - 1, width - 1, height - 1, "ink_1", 150)
    if height >= 6:
        c.rect(2, height - 2, width - 3, height - 2, family + "_5", 80)
    return c


def icon(kind: str) -> Canvas:
    c = Canvas(12, 12)
    if kind == "silver":
        c.disc(6, 6, 5, "ink")
        c.disc(6, 6, 4, "gold_7")
        c.disc(6, 6, 3, "rice")
        c.rect(5, 4, 6, 7, "gold_5")
        c.px(5, 5, "paper_high")
    elif kind == "insight":
        c.rect(2, 1, 4, 10, "wood_4")
        c.rect(3, 2, 3, 9, "rice")
        c.rect(5, 9, 10, 10, "ink_soft")
        c.px(10, 9, "ink")
        c.rect(5, 8, 8, 8, "gold_7")
    elif kind == "technique":
        c.ellipse(2, 2, 10, 10, "skin")
        c.rect(4, 4, 7, 7, "skin_low")
        c.rect(3, 2, 8, 3, "rice")
        c.px(5, 6, "cinnabar")
    elif kind == "quest":
        c.rect(2, 1, 9, 11, "rice")
        c.rect(3, 2, 8, 10, "paper")
        c.hline(4, 7, 4, "cinnabar")
        c.hline(4, 8, 6, "ink_edge")
        c.hline(4, 7, 8, "ink_edge")
        c.rect(2, 1, 2, 11, "gold_6")
    elif kind == "lock":
        c.rect(3, 5, 8, 10, "steel")
        c.box(3, 5, 8, 10, "steel_low")
        c.rect(4, 2, 7, 5, "steel_low")
        c.rect(5, 2, 6, 5, "ink_soft")
        c.px(5, 7, "ink")
    elif kind == "arrow":
        c.rect(5, 2, 6, 8, "rice")
        c.rect(3, 7, 8, 8, "rice")
        c.px(2, 8, "rice")
        c.px(9, 8, "rice")
        c.px(4, 9, "rice")
        c.px(7, 9, "rice")
    elif kind == "heart":
        c.disc(4, 4, 3, "cinnabar")
        c.disc(8, 4, 3, "cinnabar")
        c.rect(2, 5, 10, 8, "cinnabar")
        c.rect(4, 8, 8, 9, "cinnabar")
        c.px(3, 3, "cinnabar_high")
    c.outline("ink")
    return c


def nameplate() -> Canvas:
    """Gradient ink strip with a lit gold rule and a right-hand seal."""
    width, height = 300, 28
    c = Canvas(width, height)
    for y in range(height):
        t = y / (height - 1)
        if y == 0:
            color = "gold_9"
        elif y == 1:
            color = "gold_7"
        elif t < 0.25:
            color = "sky_2"
        elif t < 0.72:
            color = "ink_4"
        elif t < 0.9:
            color = "ink_3"
        else:
            color = "gold_5"
        c.rect(0, y, width - 1, y, color, 255 if y in (0, 1, height - 1) else 245)
    c.rect(2, 3, width - 3, 3, "sky_4", 110)
    c.rect(4, 4, width - 5, 4, "paper_high", 45)
    c.rect(4, 23, 295, 23, "gold_4")

    c.rect(278, 5, 294, 21, "gold_6")
    c.rect(279, 6, 293, 20, "cinnabar_6")
    _vertical_gradient(c, 281, 8, 291, 18, 2, ["cinnabar_7", "cinnabar_5", "cinnabar_4"])
    c.px(286, 10, "rice")
    c.px(286, 15, "rice")
    c.px(283, 12, "rice")
    c.px(289, 12, "rice")
    c.rect(285, 12, 287, 13, "rice")
    c.px(286, 12, "cinnabar_low")
    return c


def portrait_frame() -> Canvas:
    size = 104
    c = Canvas(size, size)
    _round_rect(c, 0, 0, size - 1, size - 1, 8, "gold_4", 70)
    _round_rect(c, 1, 1, size - 2, size - 2, 7, "ink_1", 255)
    for y in range(2, size - 2):
        t = (y - 2) / (size - 5)
        color = "gold_9" if t < 0.15 else "gold_7" if t < 0.45 else "gold_5" if t < 0.8 else "sky_4"
        for x in range(2, size - 2):
            if _inside(x, y, 2, 2, size - 3, size - 3, 6):
                c.px(x, y, color)
    _round_rect(c, 4, 4, size - 5, size - 5, 4, "ink_2", 255)
    _vertical_gradient(c, 5, 5, size - 6, size - 6, 4, ["ink_5", "ink_4", "ink_3", "ink_2"], 248)
    # Inner shadow and warm rim on the glass.
    c.rect(8, 8, size - 9, 8, "ink_1", 150)
    c.rect(8, 9, size - 9, 9, "gold_4", 60)
    for x, y, sx, sy in ((4, 4, 1, 1), (size - 5, 4, -1, 1),
                         (4, size - 5, 1, -1), (size - 5, size - 5, -1, -1)):
        c.rect(x, y, x + sx * 12, y, "cinnabar_6")
        c.rect(x, y, x, y + sy * 12, "cinnabar_6")
        c.rect(x + sx, y + sy, x + sx * 10, y + sy, "gold_8")
    return c


def quest_badge() -> Canvas:
    c = Canvas(24, 24)
    c.disc(12, 12, 11, "gold_5")

    c.disc(12, 12, 10, "ink")
    c.disc(12, 12, 9, "gold_7")
    c.disc(12, 11, 7, "cinnabar_7")
    c.disc(12, 10, 5, "cinnabar_6")
    c.rect(11, 5, 12, 13, "rice")
    c.rect(11, 15, 12, 17, "rice")
    c.px(11, 7, "paper_high")
    c.px(8, 8, "paper_high")
    return c


def pip() -> Canvas:
    c = Canvas(8, 8)
    _round_rect(c, 0, 0, 7, 7, 4, "ink", 255)
    _round_rect(c, 1, 1, 6, 6, 3, "gold_5", 255)
    _round_rect(c, 2, 2, 5, 5, 2, "ink_4", 255)
    c.px(2, 2, "gold_8")
    return c


def pip_active() -> Canvas:
    c = pip()
    _round_rect(c, 1, 1, 6, 6, 3, "cinnabar_8", 255)
    _round_rect(c, 2, 2, 5, 5, 2, "cinnabar_7", 255)
    c.px(2, 2, "lantern_9")
    c.px(5, 5, "cinnabar_4")
    return c


def hud_scrim(width: int = 640, height: int = 76) -> Canvas:
    """Soft cool ink wash behind the HUD, with a warm top glow and gold rule."""
    c = Canvas(width, height)
    ink = rgb("ink_0")
    for y in range(height):
        fade = max(0.0, 1.0 - y / (height - 1)) ** 0.62
        alpha = int(150 * fade)
        if alpha <= 0:
            continue
        for x in range(width):
            c.image.putpixel((x, y), (ink[0], ink[1], ink[2], alpha))
    # Subtle twilight-blue lift in the upper band and a lit gold hairline below.
    for x in range(0, width, 2):
        if x % 4 == 0:
            c.image.putpixel((x, 2), rgba("sky_5", 22))
            c.image.putpixel((x + 1, 3), rgba("sky_5", 14))
    for x in range(20, width - 20):
        c.image.putpixel((x, height - 2), rgba("gold_7", 165))
        c.image.putpixel((x, height - 3), rgba("gold_9", 60))
    return c


def vignette(width: int = 640, height: int = 360) -> Canvas:
    c = Canvas(width, height)
    shadow = rgb("ink_0")
    for y in range(height):
        for x in range(width):
            dx = abs(x - width / 2) / (width / 2)
            dy = abs(y - height / 2) / (height / 2)
            strength = max(0.0, dx * dx + dy * dy - 0.62)
            alpha = min(104, int(strength * 104))
            if alpha:
                c.image.putpixel((x, y), (shadow[0], shadow[1], shadow[2], alpha))
    return c


def light_shaft(width: int = 64, height: int = 160) -> Canvas:
    c = Canvas(width, height)
    for y in range(height):
        falloff = 1.0 - y / height
        half = int(6 + 14 * (y / height))
        for x in range(width // 2 - half, width // 2 + half):
            edge = 1.0 - abs(x - width / 2) / max(1, half)
            alpha = int(78 * falloff * edge)
            if alpha > 0 and (x + y) % 3 != 0:
                c.image.putpixel((x, y), rgba("lantern", alpha))
    return c
