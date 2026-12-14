"""Full-size turn-based battle sheets built from an AI-drawn battle reference.

The reference is a whole character cell at near full cell height. Each pose is
that same drawn figure moved as one body (lunge, recoil, crouch, tilt) with a
slash arc added on the strike, so no limb is cut and shoved around.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

from .canvas import Canvas
from .palette import rgb
from .strips import _palette, snap

REF = Path("assets/reference")
CELL_W, CELL_H = 128, 192
POSES = ("idle", "windup", "strike", "hurt", "guard", "victory")


def has_ref(character_id: str) -> bool:
    return (REF / f"{character_id}_battle_front.png").exists()


def _load(character_id: str) -> Image.Image:
    image = Image.open(REF / f"{character_id}_battle_front.png").convert("RGBA")
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    cell.paste(image, ((CELL_W - image.width) // 2, CELL_H - image.height), image)
    alpha = cell.getchannel("A").point(lambda value: 255 if value > 96 else 0)
    cell.putalpha(alpha)
    pixels = cell.load()
    for y in range(CELL_H):
        for x in range(CELL_W):
            r, g, b, a = pixels[x, y]
            if a and max(r, g, b) - min(r, g, b) < 18 and (r + g + b) / 3 > 180:
                pixels[x, y] = (0, 0, 0, 0)
    return cell


def _move(image: Image.Image, dx: int, dy: int) -> Image.Image:
    out = Image.new("RGBA", image.size, (0, 0, 0, 0))
    out.paste(image, (dx, dy), image)
    return out


def _shear(image: Image.Image, amount: float, anchor: float = 0.55) -> Image.Image:
    out = Image.new("RGBA", image.size, (0, 0, 0, 0))
    line = int(CELL_H * anchor)
    for y in range(CELL_H):
        shift = 0 if y < line else int(round(amount * (y - line) / max(1, CELL_H - line)))
        out.paste(image.crop((0, y, CELL_W, y + 1)), (shift, y))
    return out


def _tint(image: Image.Image, color: tuple[int, int, int], strength: float) -> Image.Image:
    out = image.copy()
    pixels = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = pixels[x, y]
            if a == 0:
                continue
            pixels[x, y] = (int(r * (1 - strength) + color[0] * strength),
                            int(g * (1 - strength) + color[1] * strength),
                            int(b * (1 - strength) + color[2] * strength), a)
    return out


def _slash(image: Image.Image, pale: str, bright: str) -> Image.Image:
    out = image.copy()
    pixels = out.load()
    for y in range(28, 132):
        t = (y - 28) / 104.0
        x = int(round(14 + t * 96 - 30 * t * t))
        for step in range(3):
            if 0 <= x + step < CELL_W:
                pixels[x + step, y] = (*rgb(pale if step == 0 else bright), 210)
    return out


def build(character_id: str) -> Canvas:
    base = _load(character_id)
    frames = {
        "idle": base,
        "windup": _move(_shear(base, -3.0), -5, 0),
        "strike": _move(_shear(base, 4.0), 12, 2),
        "hurt": _move(_shear(base, -5.0), -7, 3),
        "guard": _move(base, 0, 3),
        "victory": _move(base, 0, -4),
    }
    frames["strike"] = _slash(frames["strike"], "steel", "paper")
    frames["hurt"] = _tint(frames["hurt"], (255, 96, 84), 0.18)
    sheet = Canvas(CELL_W * len(POSES), CELL_H)
    palette = _palette()
    for index, pose in enumerate(POSES):
        sheet.paste(Canvas.from_image(snap(frames[pose], palette)), index * CELL_W, 0)
    return sheet
