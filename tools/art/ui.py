"""UI kit: nine-slice frames, buttons, bars, icons, badges."""

from __future__ import annotations

from .canvas import Canvas


def window(border: int = 12) -> Canvas:
    """Light paper sheet: 1 px ink, 1 px gold, inner hairline, cinnabar seal."""
    size = 48
    c = Canvas(size, size)
    c.rect(0, 0, size - 1, size - 1, "ink")
    c.rect(1, 1, size - 2, size - 2, "gold")
    c.rect(2, 2, size - 3, size - 3, "ink")
    c.rect(3, 3, size - 4, size - 4, "paper_mid")
    c.rect(4, 4, size - 5, size - 5, "paper")
    # The centre is stretched by the nine-slice, so it stays flat: a single
    # grain pixel there would smear into a large white block.
    c.box(5, 5, size - 6, size - 6, "paper_low")
    # A single cinnabar seal replaces the old heavy wooden frame.
    c.rect(4, 4, 11, 11, "cinnabar")
    c.rect(5, 5, 10, 10, "cinnabar_high")
    c.px(7, 7, "gold")
    c.px(8, 8, "gold")
    for x, y, sx, sy in ((size - 5, 4, -1, 1), (4, size - 5, 1, -1),
                         (size - 5, size - 5, -1, -1)):
        c.rect(x, y, x + sx * 4, y, "gold")
        c.rect(x, y, x, y + sy * 4, "gold")
    return c


def button(state: str) -> Canvas:
    """Paper button with ink text; hover and press use a cinnabar rule."""
    size = 24
    c = Canvas(size, size)
    if state == "disabled":
        c.rect(0, 0, size - 1, size - 1, "ink")
        c.rect(1, 1, size - 2, size - 2, "paper_low")
        c.rect(2, 2, size - 3, size - 3, "paper_mid")
        c.hline(2, size - 3, size - 3, "paper_low")
        return c
    c.rect(0, 0, size - 1, size - 1, "ink")
    c.rect(1, 1, size - 2, size - 2, "gold")
    c.rect(2, 2, size - 3, size - 3, "ink")
    fill = {"normal": "paper", "hover": "paper_high", "pressed": "paper_mid"}[state]
    c.rect(3, 3, size - 4, size - 4, fill)
    c.hline(3, size - 4, 3, "paper_high")
    if state == "hover":
        c.rect(3, size - 5, size - 4, size - 4, "cinnabar")
        c.px(3, 3, "cinnabar")
        c.px(size - 4, 3, "cinnabar")
    elif state == "pressed":
        c.rect(3, size - 5, size - 4, size - 4, "cinnabar_low")
        c.rect(3, 3, size - 4, 3, "paper_low")
    else:
        c.hline(3, size - 4, size - 4, "paper_low")
    return c


def bar_frame(width: int = 72, height: int = 12) -> Canvas:
    c = Canvas(width, height)
    c.rect(0, 0, width - 1, height - 1, "ink")
    c.rect(1, 1, width - 2, height - 2, "gold")
    c.rect(2, 2, width - 3, height - 3, "ink_soft")
    return c


def bar_fill(width: int = 64, height: int = 6, tone: str = "hp") -> Canvas:
    c = Canvas(width, height)
    base = {"hp": "cinnabar", "energy": "jade", "exp": "gold"}[tone]
    high = {"hp": "cinnabar_high", "energy": "jade_high", "exp": "rice_high"}[tone]
    c.rect(0, 0, width - 1, height - 1, base)
    c.hline(0, width - 1, 0, high)
    c.hline(0, width - 1, height - 1, "wood_dark")
    c.hline(0, width - 1, height - 2, base)
    return c


def icon(kind: str) -> Canvas:
    c = Canvas(12, 12)
    if kind == "silver":
        c.disc(6, 6, 5, "gold")
        c.disc(6, 6, 4, "rice")
        c.rect(5, 4, 6, 7, "gold")
        c.px(5, 6, "paper_high")
    elif kind == "insight":
        c.rect(2, 1, 4, 10, "wood")
        c.rect(3, 2, 3, 9, "rice")
        c.rect(5, 9, 10, 10, "ink_soft")
        c.px(10, 9, "ink")
        c.rect(5, 8, 8, 8, "gold")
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
    """Full-width ink strip with a gold rule and a right-hand seal."""
    c = Canvas(300, 28)
    c.rect(0, 0, 299, 27, "ink")
    c.rect(1, 1, 298, 26, "gold")
    c.rect(2, 2, 297, 25, "ink_soft")
    c.hline(4, 295, 4, "wood_low")
    c.hline(4, 295, 23, "gold")
    c.rect(280, 6, 292, 20, "cinnabar")
    c.rect(282, 8, 290, 18, "cinnabar_high")
    c.rect(285, 11, 287, 15, "rice")
    c.px(286, 12, "cinnabar_low")
    c.px(286, 14, "cinnabar_low")
    return c


def portrait_frame() -> Canvas:
    size = 104
    c = Canvas(size, size)
    c.rect(0, 0, size - 1, size - 1, "ink")
    c.rect(1, 1, size - 2, size - 2, "gold")
    c.rect(2, 2, size - 3, size - 3, "ink")
    c.rect(3, 3, size - 4, size - 4, "ink_soft")
    for x, y, sx, sy in ((0, 0, 1, 1), (size - 1, 0, -1, 1), (0, size - 1, 1, -1),
                         (size - 1, size - 1, -1, -1)):
        c.rect(x, y, x + sx * 9, y, "cinnabar")
        c.rect(x, y, x, y + sy * 9, "cinnabar")
    return c


def quest_badge() -> Canvas:
    c = Canvas(24, 24)
    c.disc(12, 12, 10, "ink")
    c.disc(12, 12, 9, "gold")
    c.disc(12, 12, 7, "cinnabar")
    c.rect(11, 5, 12, 13, "rice")
    c.rect(11, 15, 12, 17, "rice")
    c.px(11, 7, "paper_high")
    return c


def damage_plate() -> Canvas:
    c = Canvas(40, 14)
    c.rect(0, 0, 39, 13, "ink")
    c.rect(1, 1, 38, 12, "cinnabar_low")
    c.rect(2, 2, 37, 11, "cinnabar")
    c.hline(3, 36, 2, "cinnabar_high")
    return c


def pip() -> Canvas:
    c = Canvas(8, 8)
    c.rect(0, 0, 7, 7, "ink")
    c.rect(1, 1, 6, 6, "gold")
    c.rect(2, 2, 5, 5, "rice")
    return c


def pip_active() -> Canvas:
    c = pip()
    c.rect(1, 1, 6, 6, "cinnabar")
    c.rect(2, 2, 5, 5, "cinnabar_high")
    return c


def hud_scrim(width: int = 640, height: int = 76) -> Canvas:
    """Thin warm wash so HUD text reads over a bright vista without a bar.

    A 76 px fade, not a black band: the top is a 30% warm wash, light enough
    that no scene carries a near-black band, and the labels carry their own
    one-pixel shadow for contrast instead of a heavy card.
    """
    c = Canvas(width, height)
    for y in range(height):
        fade = max(0.0, 1.0 - y / (height - 1)) ** 0.7
        alpha = int(78 * fade)
        if alpha <= 0:
            continue
        for x in range(width):
            c.image.putpixel((x, y), (51, 35, 26, alpha))
    for x in range(20, width - 20):
        c.image.putpixel((x, height - 2), (217, 163, 60, 90))
    return c


def vignette(width: int = 640, height: int = 360) -> Canvas:
    c = Canvas(width, height)
    for y in range(height):
        for x in range(width):
            dx = abs(x - width / 2) / (width / 2)
            dy = abs(y - height / 2) / (height / 2)
            strength = max(0.0, dx * dx + dy * dy - 0.62)
            alpha = min(96, int(strength * 96))
            if alpha:
                c.image.putpixel((x, y), (11, 15, 20, alpha))
    return c


def light_shaft(width: int = 64, height: int = 160) -> Canvas:
    c = Canvas(width, height)
    for y in range(height):
        falloff = 1.0 - y / height
        half = int(6 + 14 * (y / height))
        for x in range(width // 2 - half, width // 2 + half):
            edge = 1.0 - abs(x - width / 2) / max(1, half)
            alpha = int(70 * falloff * edge)
            if alpha > 0 and (x + y) % 3 != 0:
                c.image.putpixel((x, y), (242, 180, 92, alpha))
    return c
