"""Build chibi field sheets from AI-drawn keyframe cells.

Every action frame is an AI-drawn image converted to a 128x192 palette cell
by tools/art/strips.py and tools/art/refs.py. The sheet plays those drawn
poses in order; it does not move parts of one still around. When a keyframe
set is missing the builder falls back to a soft warp of the static cell so the
sheet stays complete, but the AI keys are always preferred.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

from .canvas import Canvas
from .palette import allowed_colors
from .characters_hd import CELL_H, CELL_W, COLUMNS, DIRECTIONS, _frame_mode

REF = Path("assets/reference")
VIEWS = {"down": "front", "left": "side", "right": "side", "up": "back"}


def has_refs(character_id: str) -> bool:
    return all((REF / f"{character_id}_chibi_{view}.png").exists()
               for view in ("front", "side", "back"))


_PALETTE: list | None = None


def _snap(canvas: Canvas) -> Canvas:
    global _PALETTE
    if _PALETTE is None:
        _PALETTE = [(int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16))
                    if isinstance(c, str) else tuple(c[:3])
                    for c in allowed_colors()]
    image = canvas.image
    lookup: dict = {}
    for _count, color in image.getcolors(maxcolors=1 << 20) or []:
        rgb = color[:3]
        if rgb in lookup or color[3] == 0:
            continue
        lookup[rgb] = min(
            _PALETTE,
            key=lambda p: (p[0] - rgb[0]) ** 2 + (p[1] - rgb[1]) ** 2 + (p[2] - rgb[2]) ** 2,
        )
    pixels = image.load()
    for y in range(image.height):
        for x in range(image.width):
            r, g, b, a = pixels[x, y]
            if a == 0:
                continue
            target = lookup.get((r, g, b))
            if target is not None and target != (r, g, b):
                pixels[x, y] = (target[0], target[1], target[2], a)
    return canvas


_BASES: dict[tuple[str, str], Image.Image] = {}
_KEYS: dict[tuple[str, str, int], list[Image.Image]] = {}


def _base(character_id: str, view: str) -> Image.Image:
    cached = _BASES.get((character_id, view))
    if cached is not None:
        return cached
    image = Image.open(REF / f"{character_id}_chibi_{view}.png").convert("RGBA")
    if image.size != (CELL_W, CELL_H):
        cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        cell.paste(image, (0, CELL_H - image.height))
        image = cell
    image = _snap(Canvas.from_image(image)).image
    hard = image.copy()
    alpha = hard.getchannel("A").point(lambda value: 255 if value > 96 else 0)
    hard.putalpha(alpha)
    _BASES[(character_id, view)] = hard
    return hard


def keys(character_id: str, action: str, count: int, view: str = "") -> list[Image.Image]:
    """AI-drawn cells for one action, or an empty list when not generated."""
    cached = _KEYS.get((character_id, action + view, count))
    if cached is not None:
        return cached
    cells = []
    for index in range(1, count + 1):
        path = REF / f"{character_id}_chibi_{action}{view}_{index}.png"
        if not path.exists():
            return []
        cells.append(Image.open(path).convert("RGBA"))
    _KEYS[(character_id, action + view, count)] = cells
    return cells


def _shift(image: Image.Image, dx: int = 0, dy: int = 0) -> Image.Image:
    out = Image.new("RGBA", image.size, (0, 0, 0, 0))
    out.paste(image, (dx, dy), image)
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


IDLE_VIEW = {"front": "", "side": "_side", "back": "_back"}
# Some drawn idle strips raise a hand on the last cell; the loop returns to the
# neutral pose instead of popping into it.
IDLE_ORDER = (0, 1, 0, 2)


def _idle_cells(character_id: str, view: str) -> list[Image.Image]:
    return keys(character_id, "idle" + IDLE_VIEW[view], 4)


def _drawn(character_id: str, direction: str, mode: str, local: int) -> Image.Image | None:
    """Return an AI-drawn pose for this slot, or None when no keys exist."""
    view = VIEWS[direction]
    if mode == "idle":
        cells = _idle_cells(character_id, view)
        if not cells:
            return None
        return cells[IDLE_ORDER[local % len(IDLE_ORDER)]]
    if mode == "walk":
        suffix = "" if view == "side" else ("_front" if view == "front" else "_back")
        cells = keys(character_id, "walk" + suffix, 4)
        if not cells:
            return None
        return cells[local % len(cells)]
    if mode == "turn":
        own = _idle_cells(character_id, view)
        if not own:
            return None
        # Cell 0 is a drawn three-quarter facing between the facing the actor
        # leaves and the one it arrives at; cell 1 is the arrival. The rig is
        # still on the old facing when the turn starts, so the played order is
        # old facing -> three-quarter -> new facing, a real rotation.
        axis = "back" if view == "back" else "front"
        quarter = keys(character_id, "quarter_" + axis, 2)
        if local == 0 and quarter:
            return quarter[0]
        return own[0]
    if mode == "settle":
        own = _idle_cells(character_id, view)
        if not own:
            return None
        landing = keys(character_id, "settle", 1, IDLE_VIEW[view])
        # A distinct drawn landing pose, then back into the idle loop.
        if local == 0 and landing:
            return landing[0]
        return own[1] if len(own) > 1 else own[0]
    if mode == "attack":
        cells = keys(character_id, "attack", 4)
        if cells and view == "side":
            return cells[local % len(cells)]
        return None
    if mode == "hurt":
        cells = keys(character_id, "hurt", 2)
        if cells:
            return cells[local % len(cells)]
        return None
    return None


def build_frame(character_id: str, direction: str, mode: str, local: int) -> Canvas:
    drawn = _drawn(character_id, direction, mode, local)
    if drawn is None:
        base = _base(character_id, VIEWS[direction])
        # Soft fallback: a whole-sprite beat, not moved body parts.
        sway = (0, -1, 0, 1)[local % 4] if mode in ("idle", "settle", "turn") else 0
        lunge = 4 if mode == "attack" and local == 2 else 0
        recoil = -3 if mode == "hurt" and local == 0 else 0
        image = _shift(base, lunge + recoil, sway)
        if mode == "hurt" and local == 0:
            image = _tint(image, (255, 92, 80), 0.22)
        return _snap(Canvas.from_image(image))
    image = drawn
    if direction == "right":
        image = image.transpose(Image.FLIP_LEFT_RIGHT)
    return Canvas.from_image(image)


def build_character(character_id: str) -> Canvas:
    sheet = Canvas(CELL_W * COLUMNS, CELL_H * len(DIRECTIONS))
    for row, direction in enumerate(DIRECTIONS):
        for column in range(COLUMNS):
            mode, local = _frame_mode(column)
            sheet.paste(build_frame(character_id, direction, mode, local),
                        column * CELL_W, row * CELL_H)
    return sheet


def build_part(character_id: str, direction: str, mode: str, local: int, part: str) -> Canvas:
    cell = build_frame(character_id, direction, mode, local)
    image = cell.image
    box = image.getbbox() or (0, 0, CELL_W, CELL_H)
    top, bottom = box[1], box[3]
    height = max(1, bottom - top)
    head = top + int(height * 0.46)
    waist = top + int(height * 0.74)
    if part == "head":
        keep = Image.new("RGBA", image.size, (0, 0, 0, 0))
        keep.paste(image.crop((0, 0, CELL_W, head)), (0, 0))
        return Canvas.from_image(keep)
    if part == "weapon":
        keep = Image.new("RGBA", image.size, (0, 0, 0, 0))
        keep.paste(image.crop((CELL_W // 2, waist, CELL_W, CELL_H)), (CELL_W // 2, waist))
        return Canvas.from_image(keep)
    if part in ("body", "arm", "sleeve"):
        keep = Image.new("RGBA", image.size, (0, 0, 0, 0))
        keep.paste(image.crop((0, head, CELL_W, CELL_H)), (0, head))
        return Canvas.from_image(keep)
    keep = Image.new("RGBA", image.size, (0, 0, 0, 0))
    keep.paste(image.crop((0, head, CELL_W, bottom)), (0, head))
    return Canvas.from_image(keep)


def build_parts(character_id: str) -> dict[str, Canvas]:
    from .characters_hd import PART_NAMES

    sheets = {name: Canvas(CELL_W * COLUMNS, CELL_H * len(DIRECTIONS))
              for name in PART_NAMES}
    for row, direction in enumerate(DIRECTIONS):
        for column in range(COLUMNS):
            mode, local = _frame_mode(column)
            for name in PART_NAMES:
                part = build_part(character_id, direction, mode, local, name)
                sheets[name].paste(part, column * CELL_W, row * CELL_H)
    return sheets
