"""Battle poses and the legacy 24x32 world frames.

The overworld now uses ``characters_hd`` at 48x64 with idle, walk, life, turn
and settle columns. This module still supplies the shared ``LOOKS`` palette
and the authored 48x64 battle poses used by the combat screen.
"""

from __future__ import annotations

from .canvas import Canvas

CELL_W = 24
CELL_H = 32
COLUMNS = 10
DIRECTIONS = ("down", "left", "right", "up")


class Look:
    def __init__(self, skin: str, skin_shadow: str, hair: str, hair_high: str,
                 robe: str, robe_high: str, robe_low: str, trim: str,
                 accent: str, inner: str = "rice_high", eye: str = "ink") -> None:
        self.skin = skin
        self.skin_shadow = skin_shadow
        self.hair = hair
        self.hair_high = hair_high
        self.robe = robe
        self.robe_high = robe_high
        self.robe_low = robe_low
        self.trim = trim
        self.accent = accent
        self.inner = inner
        self.eye = eye


LOOKS: dict[str, Look] = {
    "player": Look("skin", "skin_low", "ink_edge", "steel_low", "water",
                   "water_high", "water_low", "gold", "cinnabar"),
    "seo": Look("skin", "skin_low", "stone_high", "steel_high", "paper", "paper_high",
                "paper_mid", "jade", "jade_high", "rice_high"),
    "bandit": Look("skin_low", "clay_low", "clay_low", "clay", "clay_low",
                   "clay", "wood_low", "wood_dark", "cinnabar",
                   "clay_low"),
    "innkeeper": Look("skin", "skin_low", "ink_edge", "steel_low", "rice", "rice_high",
                      "rice_low", "cinnabar", "gold", "paper"),
}


def _stroke(c: Canvas, x0: int, y0: int, x1: int, y1: int, color: str,
            width: int = 1) -> None:
    steps = max(abs(x1 - x0), abs(y1 - y0))
    if steps == 0:
        c.rect(x0, y0, x0 + width - 1, y0 + width - 1, color)
        return
    for step in range(steps + 1):
        x = x0 + round((x1 - x0) * step / steps)
        y = y0 + round((y1 - y0) * step / steps)
        c.rect(x, y, x + width - 1, y + width - 1, color)


def _head(c: Canvas, look: Look, character_id: str, facing: str, top: int,
          blink: bool) -> None:
    """A 12 px head with a 14 px hair silhouette, drawn per direction."""
    if facing == "down":
        # Hair mass behind the face, with a high topknot and side locks.
        c.ellipse(5, top - 1, 18, top + 9, look.hair)
        c.rect(5, top + 2, 6, top + 10, look.hair)
        c.rect(17, top + 2, 18, top + 10, look.hair)
        c.rect(6, top + 2, 17, top + 11, look.skin)
        c.rect(6, top + 9, 17, top + 11, look.skin_shadow)
        c.rect(7, top + 8, 16, top + 10, look.skin)
        c.rect(6, top + 10, 17, top + 10, look.skin_shadow)
        # Bangs: a soft centre part with two sharp locks.
        c.rect(6, top + 1, 17, top + 3, look.hair)
        c.px(7, top + 3, look.hair)
        c.px(10, top + 2, look.hair_high)
        c.px(15, top + 3, look.hair)
        c.px(16, top + 2, look.hair_high)
        c.px(6, top + 4, look.hair)
        c.px(17, top + 4, look.hair)
        if character_id == "player":
            c.rect(10, top - 1, 13, top + 2, look.hair)
            c.hline(9, 14, top, look.trim)
            c.px(10, top - 1, look.hair_high)
            c.px(13, top + 1, look.hair_high)
            c.px(18, top + 4, look.hair)
            c.px(18, top + 5, look.hair_high)
            c.px(18, top + 6, look.hair)
        elif character_id == "seo":
            c.rect(9, top - 2, 14, top + 1, look.hair)
            c.hline(10, 13, top - 1, look.trim)
            c.px(10, top - 2, look.hair_high)
            c.px(13, top, look.hair_high)
            c.rect(8, top + 9, 15, top + 12, look.hair)
            c.hline(9, 10, top + 10, look.skin_shadow)
            c.px(12, top + 11, look.skin_shadow)
            c.px(13, top + 9, look.skin_shadow)
        elif character_id == "bandit":
            for x, y in ((7, top), (9, top - 1), (12, top - 2), (15, top - 1),
                         (17, top + 1)):
                c.px(x, y, look.hair)
                c.px(x + 1, y + 1, look.hair_high)
            c.rect(6, top + 7, 17, top + 11, look.accent)
            c.hline(7, 16, top + 7, look.robe_high)
            c.px(8, top + 4, look.skin_shadow)
            c.px(8, top + 5, look.skin_shadow)
        elif character_id == "innkeeper":
            c.ellipse(16, top + 1, 21, top + 7, look.hair)
            c.px(18, top + 1, look.hair_high)
            c.px(20, top + 3, look.hair_high)
            c.rect(17, top + 1, 21, top + 2, look.trim)
            c.px(22, top + 3, look.hair)
            c.px(22, top + 4, look.trim)
            c.px(10, top + 12, look.skin)
            c.px(13, top + 12, look.skin)
            c.rect(10, top + 8, 13, top + 9, look.accent)
            c.px(9, top + 9, look.skin_shadow)
            c.px(14, top + 9, look.skin_shadow)

        # Brows and eyes. Two pixels wide so the face reads at 2x.
        if character_id == "bandit":
            c.hline(8, 10, top + 4, look.hair)
            c.hline(13, 15, top + 4, look.hair)
            c.px(8, top + 5, look.hair)
            c.px(15, top + 5, look.hair)
        else:
            c.hline(8, 10, top + 4, look.hair)
            c.hline(13, 15, top + 4, look.hair)
        if blink:
            c.hline(8, 10, top + 7, look.eye)
            c.hline(13, 15, top + 7, look.eye)
        else:
            c.rect(8, top + 7, 10, top + 7, look.eye)
            c.rect(13, top + 7, 15, top + 7, look.eye)
            c.px(9, top + 7, "white")
            c.px(14, top + 7, "white")
            c.px(9, top + 6, look.skin_shadow)
            c.px(14, top + 6, look.skin_shadow)
        c.px(12, top + 9, look.skin_shadow)
        c.px(11, top + 8, "skin_high")
        if character_id != "bandit":
            c.hline(10, 13, top + 10, look.skin_shadow)
            c.px(10, top + 10, look.skin_shadow)
        # Warm rim on the top-left, as if dawn light crosses the face.
        c.px(7, top + 3, look.skin_shadow)
        c.px(7, top + 5, "skin_high")
        c.px(11, top + 2, "skin_high")

    elif facing == "up":
        c.ellipse(5, top - 1, 18, top + 10, look.hair)
        c.rect(5, top + 1, 18, top + 11, look.hair)
        c.rect(6, top + 2, 17, top + 8, look.hair_high)
        c.rect(6, top + 8, 17, top + 10, look.hair)
        c.px(8, top + 2, look.hair_high)
        c.px(14, top + 3, look.hair_high)
        c.px(11, top + 6, look.hair_high)
        c.rect(9, top + 10, 14, top + 12, look.skin_shadow)
        c.px(10, top + 11, look.skin)
        c.px(13, top + 11, look.skin)
        if character_id == "player":
            c.rect(10, top - 1, 13, top + 2, look.hair)
            c.hline(9, 14, top, look.trim)
            c.px(10, top - 1, look.hair_high)
            c.px(18, top + 5, look.hair_high)
            c.rect(14, top + 7, 16, top + 13, look.hair)
            c.px(15, top + 9, look.hair_high)
            c.px(15, top + 11, look.hair_high)
        elif character_id == "seo":
            c.rect(9, top - 2, 14, top + 1, look.hair)
            c.hline(10, 13, top - 1, look.trim)
            c.px(10, top - 2, look.hair_high)
        elif character_id == "bandit":
            c.rect(6, top + 7, 17, top + 10, look.accent)
            c.rect(7, top + 7, 17, top + 8, look.robe_high)
        elif character_id == "innkeeper":
            c.ellipse(9, top + 1, 17, top + 8, look.hair)
            c.rect(11, top - 1, 15, top + 3, look.hair)
            c.hline(11, 15, top + 1, look.trim)
            c.px(19, top + 4, look.hair_high)

    else:  # left profile; right is mirrored later
        c.ellipse(9, top - 1, 20, top + 10, look.hair)
        c.rect(13, top + 1, 19, top + 10, look.hair)
        c.rect(5, top + 3, 14, top + 11, look.skin)
        c.rect(5, top + 9, 14, top + 11, look.skin_shadow)
        c.rect(9, top + 2, 13, top + 5, look.hair)
        c.px(13, top + 2, look.hair_high)
        c.px(5, top + 6, "skin_high")
        c.rect(4, top + 6, 5, top + 8, look.skin)
        c.px(4, top + 7, look.skin_shadow)
        c.rect(6, top + 10, 12, top + 11, look.skin_shadow)
        c.px(6, top + 4, look.hair)
        c.px(10, top + 3, look.hair_high)
        if character_id == "player":
            c.rect(9, top - 1, 12, top + 2, look.hair)
            c.hline(8, 13, top, look.trim)
            c.px(9, top - 1, look.hair_high)
            c.px(16, top + 4, look.hair_high)
            if character_id == "player":
                c.rect(15, top + 6, 17, top + 12, look.hair)
                c.px(16, top + 8, look.hair_high)
                c.px(16, top + 10, look.hair_high)
        elif character_id == "seo":
            c.rect(8, top - 2, 12, top + 1, look.hair)
            c.hline(9, 12, top - 1, look.trim)
            c.rect(6, top + 9, 12, top + 12, look.hair)
            c.px(5, top + 10, look.hair)
        elif character_id == "bandit":
            c.rect(5, top + 7, 14, top + 11, look.accent)
            c.hline(6, 13, top + 7, look.robe_high)
            c.px(6, top + 3, look.skin_shadow)
            c.px(6, top + 4, look.skin_shadow)
            c.px(3, top + 1, look.hair)
            c.px(4, top + 2, look.hair)
        elif character_id == "innkeeper":
            c.ellipse(15, top + 1, 20, top + 7, look.hair)
            c.px(17, top + 1, look.hair_high)
            c.rect(16, top + 1, 20, top + 2, look.trim)
            c.px(20, top + 3, look.trim)
            c.px(6, top + 8, look.skin_shadow)
        if blink:
            c.hline(5, 7, top + 7, look.eye)
        else:
            c.rect(5, top + 7, 7, top + 7, look.eye)
            c.px(6, top + 7, "white")
            c.px(6, top + 6, look.skin_shadow)
        c.hline(6, 8, top + 4, look.hair)
        c.px(5, top + 9, look.skin_shadow)
        if character_id != "bandit":
            c.hline(5, 7, top + 10, look.skin_shadow)
    c.rect(10, top + 12, 13, top + 13, look.skin_shadow)


def _body(c: Canvas, look: Look, character_id: str, facing: str, top: int,
          step: int, bob: int, sway: int) -> None:
    """Torso, layered collar, sash, wide sleeves and a long robe."""
    body = top + 13
    hem = 29 - (1 if bob else 0) - (0 if step == 0 else 0)
    swing = step * 2

    if facing == "up":
        c.rect(4, body, 19, body + 7, look.robe_low)
        c.rect(5, body + 1, 18, body + 7, look.robe)
        c.rect(6, body + 1, 17, body + 6, look.robe_high)
        c.rect(7, body + 2, 16, body + 2, look.robe_high)
        for x in (8, 12, 16):
            c.vline(x, body + 2, body + 6, look.robe_low)
        c.rect(4, body + 6, 19, body + 7, look.trim)
        c.rect(10, body + 6, 13, body + 8, look.trim)
        c.rect(11, body + 7, 13, body + 10, look.trim)
        c.px(12, body + 8, look.accent)
        c.rect(5, body + 7, 18, hem, look.robe)
        c.rect(5, hem - 2, 18, hem, look.robe_low)
        c.hline(5, 18, hem, look.trim)
        c.vline(9, body + 8, hem - 1, look.robe_low)
        c.vline(14, body + 8, hem - 1, look.robe_low)
        c.rect(4, body + 1, 5, body + 5, look.robe_low)
        c.rect(18, body + 1, 19, body + 5, look.robe_low)
    elif facing == "down":
        c.rect(4, body, 19, body + 7, look.robe_low)
        c.rect(5, body + 1, 18, body + 7, look.robe)
        c.rect(6, body + 1, 17, body + 6, look.robe_high)
        c.rect(7, body + 1, 16, body + 2, look.robe_high)
        c.rect(8, body + 3, 15, body + 4, look.robe_low)
        # Cream inner collar in a V, then the robe lapels.
        c.rect(9, body + 1, 14, body + 4, look.inner)
        c.rect(10, body + 2, 13, body + 5, look.inner)
        c.px(11, body + 3, look.inner)
        c.px(12, body + 3, look.inner)
        c.vline(9, body + 1, body + 4, look.trim)
        c.vline(14, body + 1, body + 4, look.trim)
        c.px(10, body + 2, look.skin_shadow if character_id != "seo" else look.hair)
        c.px(13, body + 2, look.skin_shadow if character_id != "seo" else look.hair)
        c.rect(4, body + 6, 19, body + 7, look.trim)
        c.rect(11, body + 5, 13, body + 7, look.accent)
        c.px(12, body + 6, look.trim)
        c.rect(5, body + 7, 18, hem, look.robe)
        c.rect(5, body + 7, 11, hem, look.robe_low)
        c.rect(12, body + 7, 16, hem, look.robe_high)
        c.px(12, body + 7, look.robe_low)
        c.vline(12, body + 8, hem - 1, look.robe_low)
        c.rect(5, hem - 2, 18, hem, look.robe_low)
        c.hline(5, 18, hem, look.trim)
        c.rect(4, body + 7, 5, body + 12, look.accent)
        c.px(4, body + 12, look.trim)
        c.px(17, body + 11, look.robe_high)
        # The front hand rests near the sash.
        c.px(2, body + 7, look.skin)
        c.px(2, body + 8, look.skin_shadow)
        c.px(19, body + 7, look.skin)
        c.px(19, body + 8, look.skin_shadow)
    else:  # left
        c.rect(5, body, 18, body + 7, look.robe_low)
        c.rect(6, body + 1, 18, body + 7, look.robe)
        c.rect(7, body + 1, 15, body + 6, look.robe_high)
        c.rect(11, body + 1, 18, body + 7, look.robe_low)
        c.rect(5, body + 1, 6, body + 4, look.inner)
        c.px(6, body + 2, look.inner)
        c.px(7, body + 3, look.trim)
        c.rect(5, body + 6, 18, body + 7, look.trim)
        c.rect(11, body + 5, 13, body + 7, look.accent)
        c.rect(5, body + 7, 18, hem, look.robe)
        c.rect(6, body + 7, 10, hem, look.robe_low)
        c.rect(13, body + 7, 17, hem, look.robe_low)
        c.vline(11, body + 8, hem - 1, look.robe_low)
        c.rect(5, hem - 2, 18, hem, look.robe_low)
        c.hline(5, 18, hem, look.trim)
        c.px(5, body + 7, look.skin)
        c.px(5, body + 8, look.skin_shadow)
        c.px(18, body + 6, look.robe_high)

    # Wide sleeves, with a swing on the walk and a cuff trim.
    left_swing = swing if facing != "up" else 0
    right_swing = -swing if facing != "up" else 0
    c.rect(2, body + 1 + left_swing, 5, body + 6 + left_swing, look.robe_low)
    c.rect(2, body + 5 + left_swing, 5, body + 6 + left_swing, look.trim)
    c.rect(18, body + 1 + right_swing, 21, body + 6 + right_swing, look.robe_low)
    c.rect(18, body + 5 + right_swing, 21, body + 6 + right_swing, look.trim)
    c.px(2, body + 2 + left_swing, look.robe_high)
    c.px(21, body + 2 + right_swing, look.robe_high)
    # Sleeve fold and inner shadow.
    c.vline(5, body + 2 + left_swing, body + 5 + left_swing, look.robe)
    c.vline(18, body + 2 + right_swing, body + 5 + right_swing, look.robe)

    if character_id == "seo":
        # Staff hand: the right sleeve is gathered around the shaft.
        c.rect(18, body + 5, 21, body + 6, look.trim)
        c.px(20, body + 6, look.skin)
        c.px(20, body + 5, look.skin_shadow)
    if character_id == "innkeeper":
        # A cloth hangs from the front hand, for the wipe idle.
        c.rect(2, body + 7, 4, body + 9 + sway, "water_high")
        c.px(2, body + 9 + sway, "paper")

    # Boots stay on the baseline while the robe bobs.
    lift_left = 1 if step > 0 else 0
    lift_right = 1 if step < 0 else 0
    stride = 2 if step != 0 else 0
    c.rect(7 - stride, 30 - lift_left, 10 - stride, 31, "ink_soft")
    c.rect(13 + stride, 30 - lift_right, 16 + stride, 31, "ink_soft")
    c.hline(7 - stride, 10 - stride, 30 - lift_left, "wood_low")
    c.hline(13 + stride, 16 + stride, 30 - lift_right, "wood_low")
    c.px(7 - stride, 31, "ink")
    c.px(16 + stride, 31, "ink")


def _weapon(c: Canvas, look: Look, character_id: str, facing: str, top: int) -> None:
    body = top + 13
    if character_id == "seo":
        x = 21 if facing != "left" else 0
        c.vline(x, top + 5, 31, "wood")
        c.px(x + 1, top + 6, "wood_high")
        c.rect(x - 1, top + 7, x + 1, top + 8, "steel_high")
        c.px(x, 31, "steel_low")
    elif character_id == "player":
        # Sword hilt at the left hip, quiet but readable.
        c.px(4, body + 5, "steel_high")
        c.px(3, body + 6, "steel")
        c.px(3, body + 7, "gold")
        c.px(2, body + 8, "wood_dark")
    elif character_id == "bandit":
        c.px(18, body + 6, "steel_high")
        c.px(19, body + 5, "steel")
        c.px(20, body + 4, "gold")
        c.px(21, body + 3, "wood_dark")


def _draw(look: Look, character_id: str, direction: str, frame: int, mode: str) -> Canvas:
    c = Canvas(CELL_W, CELL_H)
    facing = "left" if direction == "right" else direction
    flip = direction == "right"
    if mode == "idle":
        bob = 1 if frame in (1, 2) else 0
        blink = frame == 2
    else:
        bob = 1 if frame in (1, 4) else 0
        blink = False
    step = (-1, 0, 1, 0, 1, 0)[frame % 6] if mode == "walk" else 0
    sway = 1 if (mode == "idle" and frame == 3) or (mode == "walk" and frame in (2, 5)) else 0
    top = 2 - bob
    _head(c, look, character_id, facing, top, blink)
    _body(c, look, character_id, facing, top, step, bob, sway)
    _weapon(c, look, character_id, facing, top)
    c.outline("ink")
    if flip:
        c = c.flipped()
    return c


def build_character(character_id: str) -> Canvas:
    look = LOOKS[character_id]
    sheet = Canvas(CELL_W * COLUMNS, CELL_H * 4)
    for row, direction in enumerate(DIRECTIONS):
        for frame in range(COLUMNS):
            mode = "idle" if frame < 4 else "walk"
            local = frame if mode == "idle" else frame - 4
            sheet.paste(_draw(look, character_id, direction, local, mode),
                        frame * CELL_W, row * CELL_H)
    return sheet


def build_shadow() -> Canvas:
    c = Canvas(CELL_W, 10)
    c.ellipse(2, 2, 21, 9, "ink")
    for y in range(c.height):
        for x in range(c.width):
            if c.image.getpixel((x, y))[3] != 0:
                c.image.putpixel((x, y), (11, 15, 20, 105))
    return c


BATTLE_POSES = ("idle_a", "idle_b", "windup", "strike", "hurt", "guard")
BATTLE_W, BATTLE_H = 48, 64


def _battle_head(c: Canvas, look: Look, character_id: str, pose: str, lean: int,
                 bob: int) -> None:
    top = 7 - bob
    head_x = 16 + lean
    c.ellipse(head_x - 1, top - 1, head_x + 15, top + 11, look.hair)
    c.rect(head_x - 1, top + 2, head_x + 0, top + 12, look.hair)
    c.rect(head_x + 13, top + 2, head_x + 15, top + 12, look.hair)
    c.rect(head_x + 1, top + 2, head_x + 13, top + 13, look.skin)
    c.rect(head_x + 1, top + 11, head_x + 13, top + 13, look.skin_shadow)
    c.rect(head_x + 1, top + 12, head_x + 13, top + 13, look.skin_shadow)
    c.rect(head_x + 1, top + 1, head_x + 13, top + 4, look.hair)
    c.px(head_x + 3, top + 2, look.hair_high)
    c.px(head_x + 10, top + 2, look.hair_high)
    c.px(head_x, top + 3, look.hair)
    c.px(head_x + 14, top + 3, look.hair)
    if character_id == "player":
        c.rect(head_x + 5, top - 4, head_x + 9, top, look.hair)
        c.hline(head_x + 4, head_x + 10, top - 1, look.trim)
        c.px(head_x + 5, top - 4, look.hair_high)
        c.px(head_x + 15, top + 4, look.hair_high)
    elif character_id == "bandit":
        c.rect(head_x + 1, top + 8, head_x + 13, top + 13, look.accent)
        c.hline(head_x + 2, head_x + 12, top + 8, look.robe_high)
        c.px(head_x + 3, top + 5, look.skin_shadow)
        c.px(head_x + 3, top + 6, look.skin_shadow)
        for x, y in ((head_x, top + 1), (head_x + 2, top - 2), (head_x + 8, top - 3)):
            c.px(x, y, look.hair)
    c.hline(head_x + 2, head_x + 5, top + 5, look.hair)
    c.hline(head_x + 8, head_x + 11, top + 5, look.hair)
    if pose == "hurt":
        c.hline(head_x + 2, head_x + 4, top + 7, look.eye)
        c.hline(head_x + 8, head_x + 10, top + 7, look.eye)
    else:
        # Two-pixel-square eyes with a white catchlight, matching the overworld
        # face so the battle pose still looks like the same character.
        c.hline(head_x + 2, head_x + 4, top + 6, look.skin_shadow)
        c.hline(head_x + 8, head_x + 10, top + 6, look.skin_shadow)
        c.rect(head_x + 2, top + 7, head_x + 3, top + 8, look.eye)
        c.rect(head_x + 8, top + 7, head_x + 9, top + 8, look.eye)
        c.px(head_x + 3, top + 7, "white")
        c.px(head_x + 9, top + 7, "white")
        c.px(head_x + 2, top + 9, look.skin_shadow)
        c.px(head_x + 8, top + 9, look.skin_shadow)
    c.px(head_x + 7, top + 9, look.skin_shadow)
    if character_id != "bandit":
        c.hline(head_x + 5, head_x + 9, top + 10, look.skin_shadow)
    c.rect(head_x + 5, top + 13, head_x + 10, top + 15, look.skin_shadow)
    c.px(head_x + 2, top + 4, "skin_high")


def _battle_pose(look: Look, character_id: str, pose: str) -> Canvas:
    c = Canvas(BATTLE_W, BATTLE_H)
    bob = 1 if pose == "idle_b" else 0
    lean = {"windup": -2, "strike": 4, "hurt": -4, "guard": 0}.get(pose, 0)
    base = 22 + lean
    top = 8 - bob
    _battle_head(c, look, character_id, pose, lean, bob)

    # Boots and long robe skirt.
    c.rect(base - 10, 59, base - 5, 63, look.robe_low)
    c.rect(base + 3, 59, base + 8, 63, look.robe_low)
    c.hline(base - 10, base - 5, 62, "ink_soft")
    c.hline(base + 3, base + 8, 62, "ink_soft")
    c.rect(base - 11, 32, base + 11, 60, look.robe)
    c.rect(base - 11, 32, base - 6, 60, look.robe_low)
    c.rect(base + 5, 32, base + 11, 60, look.robe_high)
    c.vline(base, 33, 59, look.robe_low)
    c.hline(base - 11, base + 11, 59, look.robe_low)
    c.hline(base - 11, base + 11, 60, look.trim)
    c.px(base - 9, 57, look.robe_high)
    c.px(base + 7, 55, look.robe_high)
    # Fold shadows give the long skirt depth instead of a flat panel.
    c.vline(base - 6, 34, 58, look.robe_low)
    c.vline(base + 4, 36, 58, look.robe_high)
    for y in range(36, 58, 4):
        c.px(base + 8, y, look.robe_low)
    c.rect(base - 11, 26, base + 11, 32, look.robe_low)
    c.rect(base - 9, 24, base + 9, 31, look.robe)
    c.rect(base - 7, 25, base + 7, 30, look.robe_high)
    # Collar, inner robe and sash.
    c.rect(base - 5, 24, base + 5, 27, look.inner)
    c.px(base, 25, look.inner)
    c.vline(base - 5, 24, 27, look.trim)
    c.vline(base + 5, 24, 27, look.trim)
    c.rect(base - 10, 29, base + 10, 31, look.trim)
    c.rect(base - 2, 28, base + 1, 31, look.accent)
    c.px(base, 30, look.trim)

    # Arms per pose, with wide sleeves and visible hands.
    if pose == "strike":
        c.rect(base + 8, 25, base + 17, 30, look.robe)
        c.rect(base + 15, 25, base + 19, 29, look.robe_high)
        c.rect(base + 18, 26, base + 20, 28, look.skin)
        c.rect(base - 11, 27, base - 5, 35, look.robe_low)
        c.px(base - 9, 35, look.skin_shadow)
    elif pose == "windup":
        c.rect(base - 12, 18, base - 5, 25, look.robe_low)
        c.rect(base - 14, 15, base - 10, 20, look.robe)
        c.rect(base - 14, 13, base - 11, 16, look.skin)
        c.rect(base + 8, 27, base + 13, 47, look.robe)
        c.px(base + 11, 47, look.skin_shadow)
    elif pose == "hurt":
        c.rect(base - 12, 18, base - 5, 27, look.robe)
        c.rect(base + 6, 20, base + 13, 28, look.robe)
        c.rect(base - 11, 16, base - 7, 20, look.skin)
        c.rect(base + 8, 16, base + 12, 20, look.skin)
    elif pose == "guard":
        c.rect(base - 13, 26, base + 13, 31, look.robe_low)
        c.hline(base - 12, base + 12, 27, look.robe_high)
        c.rect(base - 7, 23, base - 3, 28, look.skin)
        c.rect(base + 4, 23, base + 8, 28, look.skin)
    else:
        c.rect(base - 13, 25, base - 9, 46, look.robe_low)
        c.rect(base + 9, 25, base + 13, 46, look.robe)
        c.px(base - 12, 46, look.skin_shadow)
        c.px(base + 12, 46, look.skin_shadow)

    # Weapon.
    if character_id == "bandit":
        if pose == "strike":
            _stroke(c, base + 12, 29, base + 24, 20, "steel", 2)
            _stroke(c, base + 22, 22, base + 25, 19, "steel_high", 1)
            c.px(base + 24, 20, "white")
        elif pose == "windup":
            _stroke(c, base - 14, 24, base - 20, 6, "steel_low", 2)
            c.px(base - 20, 7, "steel_high")
        elif pose == "hurt":
            _stroke(c, base + 10, 56, base + 16, 27, "steel_low", 2)
        elif pose == "guard":
            _stroke(c, base - 6, 12, base + 2, 54, "steel", 2)
            c.px(base - 5, 13, "steel_high")
        else:
            _stroke(c, base + 14, 24, base + 17, 55, "steel", 2)
            c.px(base + 17, 54, "steel_high")
    else:
        if pose == "strike":
            _stroke(c, base + 12, 27, base + 25, 23, "wood", 2)
            _stroke(c, base + 23, 24, base + 26, 23, "steel_high", 2)
        elif pose == "windup":
            _stroke(c, base - 13, 30, base - 5, 8, "wood", 2)
            c.px(base - 5, 7, "steel_high")
        elif pose == "hurt":
            _stroke(c, base + 9, 57, base + 15, 27, "wood", 2)
        elif pose == "guard":
            _stroke(c, base - 3, 13, base + 2, 53, "wood", 2)
            c.px(base + 1, 12, "steel_high")
        else:
            _stroke(c, base + 15, 16, base + 15, 58, "wood", 2)
            c.rect(base + 14, 13, base + 16, 17, "steel_high")
    c.outline("ink")
    return c


def build_battle(character_id: str) -> Canvas:
    look = LOOKS[character_id]
    sheet = Canvas(BATTLE_W * len(BATTLE_POSES), BATTLE_H)
    for index, pose in enumerate(BATTLE_POSES):
        sheet.paste(_battle_pose(look, character_id, pose), index * BATTLE_W, 0)
    return sheet


def build_portrait(character_id: str) -> Canvas:
    """Fallback pixel portrait; the painted plate is the shipped portrait."""
    look = LOOKS[character_id]
    c = Canvas(96, 96)
    c.rect(0, 0, 95, 95, "ink_soft")
    c.disc(48, 44, 34, "jade_low")
    c.disc(48, 40, 30, "jade")
    c.ellipse(8, 60, 88, 118, look.robe_low)
    c.ellipse(12, 58, 84, 112, look.robe)
    c.rect(40, 54, 56, 68, look.skin_shadow)
    c.rect(42, 54, 54, 64, look.skin)
    c.ellipse(26, 16, 70, 62, "ink")
    c.ellipse(28, 18, 68, 60, look.skin)
    c.ellipse(24, 10, 72, 34, look.hair)
    c.rect(24, 20, 30, 44, look.hair)
    c.rect(66, 18, 72, 44, look.hair)
    c.ellipse(30, 12, 62, 24, look.hair_high)
    c.rect(36, 32, 41, 35, "ink")
    c.rect(55, 32, 60, 35, "ink")
    c.px(38, 33, "white")
    c.px(57, 33, "white")
    c.hline(34, 42, 29, look.hair)
    c.hline(54, 62, 29, look.hair)
    c.hline(44, 52, 48, look.skin_shadow)
    c.outline("ink")
    return c
