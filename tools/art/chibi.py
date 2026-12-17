"""Build chibi field sheets from AI-drawn keyframe cells.

Every action frame is an AI-drawn image converted to a 128x192 palette cell
by tools/art/strips.py and tools/art/refs.py. The sheets expand the drawn keys
with in-between cells built by whole-body transforms (foot-pivot lean, squash,
shear and offsets), so each animation plays a long set of distinct poses instead
of repeating a few keys. When a keyframe set is missing the builder falls back
to a soft warp of the static cell so the sheet stays complete, but the AI keys
are always preferred.
"""

from __future__ import annotations

import math
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image

from .canvas import Canvas
from .characters_hd import (CELL_H, CELL_W, COLUMNS, DIRECTIONS, HURT, IDLE,
                            LIFE, SETTLE, TURN, WALK, _frame_mode)
from .strips import _palette, palette_colors, snap_keep_alpha

REF = Path("assets/reference")
VIEWS = {"down": "front", "left": "side", "right": "side", "up": "back"}


def has_refs(character_id: str) -> bool:
    return all((REF / f"{character_id}_chibi_{view}.png").exists()
               for view in ("front", "side", "back"))


_PALETTE: list | None = None


def _snap(canvas: Canvas) -> Canvas:
    global _PALETTE
    if _PALETTE is None:
        _PALETTE = palette_colors()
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


_PALETTE_NP: np.ndarray | None = None


def _snap_image(image: Image.Image) -> Image.Image:
    """Vectorised palette snap that keeps the drawn alpha edge."""
    global _PALETTE_NP
    if _PALETTE_NP is None:
        _PALETTE_NP = _palette()
    return snap_keep_alpha(image, _PALETTE_NP)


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


def _shear(image: Image.Image, amount: float, anchor: float = 0.55) -> Image.Image:
    out = Image.new("RGBA", image.size, (0, 0, 0, 0))
    line = int(CELL_H * anchor)
    for y in range(CELL_H):
        shift = 0 if y < line else int(round(amount * (y - line) / max(1, CELL_H - line)))
        out.paste(image.crop((0, y, CELL_W, y + 1)), (shift, y))
    return out


def _squash(image: Image.Image, sx: float, sy: float, dx: int = 0,
            dy: int = 0) -> Image.Image:
    out = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    width = max(1, round(CELL_W * sx))
    height = max(1, round(CELL_H * sy))
    scaled = image.resize((width, height), Image.LANCZOS)
    out.paste(scaled, ((CELL_W - width) // 2 + dx, CELL_H - height + dy), scaled)
    return out


def _lean(image: Image.Image, degrees: float) -> Image.Image:
    return image.rotate(degrees, resample=Image.BICUBIC,
                        center=(CELL_W / 2.0, CELL_H - 1.0))


def _pose(image: Image.Image, shear: float = 0.0, lean: float = 0.0,
          sx: float = 1.0, sy: float = 1.0, dx: int = 0,
          dy: int = 0) -> Image.Image:
    out = image
    if shear:
        out = _shear(out, shear)
    if sx != 1.0 or sy != 1.0:
        out = _squash(out, sx, sy)
    if lean:
        out = _lean(out, lean)
    if dx or dy:
        out = _shift(out, dx, dy)
    return out


def _variant(cell: Image.Image, shear: float = 0.0, lean: float = 0.0,
             sx: float = 1.0, sy: float = 1.0, dx: int = 0,
             dy: int = 0) -> Image.Image:
    """One in-between pose, snapped back onto the project palette."""
    if not (shear or lean or sx != 1.0 or sy != 1.0 or dx or dy):
        return cell.copy()
    return _snap_image(_pose(cell, shear=shear, lean=lean, sx=sx, sy=sy,
                             dx=dx, dy=dy))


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


def _settle_cell(character_id: str, view: str) -> Image.Image | None:
    cells = keys(character_id, "settle", 1, "_" + view)
    return cells[0] if cells else None


# Side sheets are drawn facing left. The right row mirrors the left row, so the
# left row must share one facing direction for every pose.
SIDE_FACING = "left"

# Facing of every raw drawn attack key, recorded from visual review of the
# source cell. "left" and "right" are side profiles; "front" is camera-facing;
# "unused" marks a key kept out of the sheets. A raw "right" key is mirrored
# before it can join a left-facing side sheet.
ATTACK_KEY_FACING = {
    "player": ("front", "unused", "unused", "front"),
    "seo": ("front", "left", "left", "right"),
    "bandit": ("right", "right", "left", "left"),
    "innkeeper": ("front", "unused", "unused", "front"),
    "wild_boar": ("left", "left", "left", "left"),
    "wild_serpent": ("left", "left", "left", "left"),
}

# Raw key indices kept per view; mirroring comes from ATTACK_KEY_FACING so the
# declaration is the single source of truth for every view. Raw AI action
# keyframes carry bleed from neighbouring strip panels (a floating sword, a cut
# sleeve), so only curated keys are kept. Side rows accept side-profile keys
# only; the front row accepts camera-facing keys only.
ACTION_KEYS = {
    "player": {"side": [], "front": [1, 4], "back": []},
    "seo": {"side": [3, 2, 4], "front": [], "back": []},
    "bandit": {"side": [3, 4, 2], "front": [], "back": []},
    "innkeeper": {"side": [], "front": [1, 4], "back": []},
}


def face_left(cell: Image.Image, facing: str) -> Image.Image:
    """Mirror a right-facing drawn cell onto the left-facing side baseline."""
    if facing == "right":
        return cell.transpose(Image.FLIP_LEFT_RIGHT)
    return cell


def facing_contract(character_id: str) -> dict:
    """Declared facing for the field sheet and its curated action keys."""
    facings = ATTACK_KEY_FACING.get(character_id, ())
    actions = {}
    for view, indices in ACTION_KEYS.get(character_id, {}).items():
        actions[view] = [facings[index - 1] for index in indices
                         if 0 < index <= len(facings)]
    return {
        "side_sheet": SIDE_FACING,
        "right_row": "mirror_of_left_row",
        "action_keys": actions,
    }

_ACTIONS: dict[tuple[str, str], list[Image.Image]] = {}


def _largest_component(image: Image.Image) -> tuple[Image.Image, float]:
    """Keep only the largest drawn figure; drop stray fragments and debris."""
    width, height = image.size
    pixels = image.load()
    seen = bytearray(width * height)
    components: list[tuple[int, list[tuple[int, int]]]] = []
    for y in range(height):
        for x in range(width):
            index = y * width + x
            if seen[index] or pixels[x, y][3] <= 96:
                continue
            seen[index] = 1
            queue = deque([(x, y)])
            points: list[tuple[int, int]] = []
            while queue:
                cx, cy = queue.popleft()
                points.append((cx, cy))
                for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                    if 0 <= nx < width and 0 <= ny < height:
                        neighbour = ny * width + nx
                        if not seen[neighbour] and pixels[nx, ny][3] > 96:
                            seen[neighbour] = 1
                            queue.append((nx, ny))
            components.append((len(points), points))
    if not components:
        return image, 1.0
    components.sort(key=lambda item: item[0], reverse=True)
    largest, points = components[0]
    debris = components[1][0] if len(components) > 1 else 0
    out = Image.new("RGBA", image.size, (0, 0, 0, 0))
    kept = out.load()
    for x, y in points:
        kept[x, y] = pixels[x, y]
    return out, debris / max(1, largest)


def _strip_puddle(image: Image.Image) -> Image.Image:
    """Drop the flat grey floor puddle some action keys carry at the feet."""
    out = image.copy()
    pixels = out.load()
    for y in range(int(CELL_H * 0.78), CELL_H):
        for x in range(CELL_W):
            r, g, b, a = pixels[x, y]
            if a == 0:
                continue
            average = (r + g + b) / 3.0
            if max(r, g, b) - min(r, g, b) <= 30 and average >= 115:
                pixels[x, y] = (0, 0, 0, 0)
    return out


def action_cells(character_id: str, view: str) -> list[Image.Image]:
    """Cleaned AI action cells for a view, mirrored to match the side sheet."""
    cache_key = (character_id, view)
    if cache_key in _ACTIONS:
        return _ACTIONS[cache_key]
    base = _base(character_id, view)
    base_box = base.getbbox() or (0, 0, CELL_W, CELL_H)
    base_h = base_box[3] - base_box[1]
    base_w = base_box[2] - base_box[0]
    raw = keys(character_id, "attack", 4)
    facings = ATTACK_KEY_FACING.get(character_id, ())
    cells: list[Image.Image] = []
    for index in ACTION_KEYS.get(character_id, {}).get(view, []):
        if index > len(raw) or index > len(facings):
            continue
        facing = facings[index - 1]
        if facing == "unused":
            continue
        if view == "side" and facing not in ("left", "right"):
            continue
        if view == "front" and facing != "front":
            continue
        if view == "back":
            continue
        cleaned, debris = _largest_component(raw[index - 1].convert("RGBA"))
        box = cleaned.getbbox()
        if box is None:
            continue
        width, height = box[2] - box[0], box[3] - box[1]
        if height < base_h * 0.72 or width < base_w * 0.55 or debris > 0.15:
            continue
        cleaned = _strip_puddle(cleaned)
        cells.append(face_left(cleaned, facing))
    _ACTIONS[cache_key] = cells
    return cells


def _idle_frames(character_id: str, view: str) -> list[Image.Image]:
    """Eight-frame breathing loop: drawn keys plus lifted and relaxed in-betweens."""
    cells = _idle_cells(character_id, view)
    if not cells:
        return []
    specs = (
        (0, {}),
        (0, {"sx": 1.012, "sy": 0.985, "dy": 1, "lean": 0.5}),
        (1, {"sx": 1.006, "sy": 0.992, "lean": 0.2}),
        (1, {"sx": 0.99, "sy": 1.012, "dy": -1, "lean": -0.4}),
        (2, {}),
        (2, {"sx": 1.012, "sy": 0.985, "dy": 1, "lean": -0.5}),
        (3, {"sx": 1.006, "sy": 0.992, "lean": -0.2}),
        (3, {"sx": 0.99, "sy": 1.012, "dy": -1, "lean": 0.4}),
    )
    return [_variant(cells[index % len(cells)], **ops) for index, ops in specs]


def _walk_frames(character_id: str, view: str) -> list[Image.Image]:
    """Twelve-frame walk cycle built from four drawn stride keys.

    Keys 0 and 2 are the opposing foot contact poses; keys 1 and 3 are the
    opposite-foot passing poses. Each key gets a weighted down beat and a light
    drive beat so the cycle rises and falls through both steps smoothly.
    """
    suffix = "" if view == "side" else ("_front" if view == "front" else "_back")
    cells = keys(character_id, "walk" + suffix, 4)
    if not cells:
        return []
    specs = (
        (0, {}),
        (0, {"sx": 1.018, "sy": 0.982, "dy": 1, "lean": 0.7}),
        (0, {"sx": 0.992, "sy": 1.014, "dy": -1, "lean": -0.5, "dx": -1}),
        (1, {}),
        (1, {"sx": 1.012, "sy": 0.99, "lean": -0.8, "dx": -1}),
        (1, {"sx": 0.992, "sy": 1.014, "dy": -1, "lean": 0.5}),
        (2, {}),
        (2, {"sx": 1.018, "sy": 0.982, "dy": 1, "lean": -0.7}),
        (2, {"sx": 0.992, "sy": 1.014, "dy": -1, "lean": 0.5, "dx": 1}),
        (3, {}),
        (3, {"sx": 1.012, "sy": 0.99, "lean": 0.8, "dx": 1}),
        (3, {"sx": 0.992, "sy": 1.014, "dy": -1, "lean": -0.5}),
    )
    return [_variant(cells[index % len(cells)], **ops) for index, ops in specs]


# Eight-beat life choreography per character. Sources: "act" is the cleaned
# drawn action key, "idle" a drawn idle key, "land" the drawn landing cell.
# Seo practices her palm strikes, the bandit scans left and right, the
# innkeeper wipes the counter and the disciple runs through a practice stance.
LIFE_STEPS = {
    "player": (
        ("idle", 0, {}),
        ("idle", 1, {"sx": 1.02, "sy": 0.96, "shear": -1.5, "lean": -1.2, "dy": 1, "dx": 2}),
        ("act", 0, {"sx": 1.02, "sy": 0.97, "shear": 2.5, "lean": 1.8, "dx": -2}),
        ("act", 1, {"shear": 3.0, "lean": 2.5, "dx": -3}),
        ("land", 0, {"sx": 1.02, "sy": 0.96, "shear": 3.5, "lean": 2.8, "dx": -4}),
        ("idle", 2, {"sx": 1.02, "sy": 0.95, "shear": 3.0, "lean": 2.0, "dx": -3}),
        ("idle", 3, {"sx": 1.01, "sy": 0.98, "shear": 1.5, "lean": 1.0, "dx": -1}),
        ("idle", 1, {"sx": 1.0, "sy": 1.0, "lean": -0.4}),
    ),
    "seo": (
        ("idle", 0, {}),
        ("idle", 1, {"sx": 1.02, "sy": 0.97, "shear": 2.0, "lean": 1.0, "dx": 2}),
        ("act", 0, {}),
        ("act", 1, {"sx": 1.02, "sy": 0.97, "shear": 2.0, "lean": 1.2, "dx": -1}),
        ("act", 2, {}),
        ("act", 3, {"sx": 1.02, "sy": 0.97, "shear": 2.0, "lean": 1.2, "dx": 1}),
        ("idle", 2, {"sx": 1.03, "sy": 0.95, "shear": 3.0, "lean": 1.8, "dx": 2}),
        ("idle", 3, {"sx": 1.01, "sy": 0.99, "lean": -0.5}),
    ),
    "bandit": (
        ("idle", 0, {}),
        ("idle", 0, {"sx": 1.02, "sy": 0.97, "shear": 2.5, "lean": 2.2, "dx": -4}),
        ("act", 0, {"sx": 1.0, "sy": 0.96, "shear": 3.0, "lean": 2.5, "dx": -5}),
        ("idle", 1, {"sx": 1.0, "sy": 1.01, "shear": 0.5, "lean": 0.0, "dx": -1}),
        ("idle", 2, {"sx": 1.02, "sy": 0.97, "shear": -2.5, "lean": -2.2, "dx": 4}),
        ("act", 1, {"sx": 1.0, "sy": 0.96, "shear": -3.0, "lean": -2.5, "dx": 5}),
        ("idle", 3, {"sx": 1.0, "sy": 1.01, "shear": -0.5, "lean": 0.0, "dx": 1}),
        ("idle", 0, {"sx": 1.01, "sy": 0.99, "lean": 0.4}),
    ),
    "innkeeper": (
        ("idle", 0, {}),
        ("act", 0, {"sx": 1.02, "sy": 0.95, "shear": 2.5, "lean": 1.8, "dx": -3, "dy": 1}),
        ("idle", 1, {"sx": 1.02, "sy": 0.94, "shear": 3.5, "lean": 2.4, "dx": -5, "dy": 1}),
        ("act", 1, {"sx": 1.01, "sy": 0.97, "shear": 1.5, "lean": 0.8, "dx": 3}),
        ("idle", 2, {"sx": 1.03, "sy": 0.94, "shear": -2.5, "lean": -2.2, "dx": 5, "dy": 1}),
        ("idle", 3, {"sx": 1.02, "sy": 0.96, "shear": -1.5, "lean": -1.0, "dx": -3}),
        ("act", 0, {"sx": 1.02, "sy": 0.95, "shear": 3.0, "lean": 2.0, "dx": 2, "dy": 1}),
        ("land", 0, {"sx": 1.0, "sy": 0.99, "shear": 1.2, "lean": 0.6, "dx": 0}),
    ),
}


def life_cells(character_id: str, view: str) -> list[Image.Image]:
    """Eight in-between poses for the character's idle 'life' action."""
    own = _idle_cells(character_id, view)
    if not own:
        return []
    other = own[1] if len(own) > 1 else own[0]
    action = action_cells(character_id, view)
    landing = _settle_cell(character_id, view) or other
    steps = LIFE_STEPS.get(character_id, LIFE_STEPS["player"])
    frames: list[Image.Image] = []
    for index, (source, slot, ops) in enumerate(steps):
        if source == "act":
            if action:
                cell = action[slot % len(action)]
                ops_used = ops
            else:
                cell = landing if slot % 2 == 0 else own[(slot + index) % len(own)]
                ops_used = ops or {"sx": 1.01, "sy": 0.99, "shear": 1.5,
                                   "lean": 0.6, "dx": -1 + slot}
        elif source == "land":
            cell = landing
            ops_used = ops
        else:
            cell = own[slot % len(own)]
            ops_used = ops
        frame = _variant(cell, **ops_used)
        attempt = 0
        while any(frame.tobytes() == previous.tobytes() for previous in frames):
            attempt += 1
            nudged = dict(ops_used)
            nudged["sx"] = nudged.get("sx", 1.0) * (1.012 + 0.004 * attempt)
            nudged["sy"] = nudged.get("sy", 1.0) * (0.988 - 0.004 * attempt)
            nudged["dy"] = nudged.get("dy", 0) + (1 if attempt % 2 else -1)
            frame = _variant(cell, **nudged)
        frames.append(frame)
    return frames


def _hurt_frames(character_id: str, view: str) -> list[Image.Image]:
    """Four recoil frames in the requested view's own chibi baseline.

    The drawn front hurt keys are kept for the down row. Side and back rows
    derive the recoil from their own idle keys so a hit never switches the
    character to a different view or drawing.
    """
    if view == "front":
        cells = keys(character_id, "hurt", 2)
        if cells:
            return [
                cells[0],
                _variant(cells[0], sx=0.98, sy=0.97, dx=-2, dy=1, shear=-1.5),
                cells[1],
                _variant(cells[1], sx=1.01, sy=0.99, dx=1, lean=0.8),
            ]
    own = _idle_cells(character_id, view)
    if not own:
        return []
    base = own[0]
    rest = own[1] if len(own) > 1 else base
    return [
        _variant(base, sx=1.03, sy=0.94, dx=4, dy=1, shear=1.5),
        _variant(base, sx=0.97, sy=0.95, dx=7, dy=1, shear=2.5),
        _variant(base, sx=1.01, sy=0.98, dx=4, dy=0, shear=0.8),
        _variant(rest, dx=1),
    ]


def _turn_frames(character_id: str, view: str) -> list[Image.Image]:
    own = _idle_cells(character_id, view)
    if not own:
        return []
    axis = "back" if view == "back" else "front"
    quarter = keys(character_id, "quarter_" + axis, 2)
    first = quarter[0] if quarter else _variant(own[0], sx=0.98, sy=0.99, dx=1)
    return [first, own[0]]


def _settle_frames(character_id: str, view: str) -> list[Image.Image]:
    """Six landing beats: drawn landing pose, absorb, ease, rebound and rest."""
    own = _idle_cells(character_id, view)
    landing = _settle_cell(character_id, view)
    if not own:
        return []
    base_land = landing if landing is not None else own[0]
    rest = own[1] if len(own) > 1 else own[0]
    return [
        base_land.copy(),
        _variant(base_land, sx=1.03, sy=0.94, dy=1, lean=0.8, shear=1.5),
        _variant(base_land, sx=1.01, sy=0.97, dx=1, lean=-0.4),
        _variant(own[0], sx=0.99, sy=1.02, dy=-1, lean=-0.6),
        _variant(rest, sx=1.015, sy=0.985, lean=0.4),
        own[2 % len(own)].copy(),
    ]


_MODE_CACHE: dict[tuple[str, str, str], list[Image.Image]] = {}


def _mode_frames(character_id: str, view: str, mode: str) -> list[Image.Image]:
    cache_key = (character_id, view, mode)
    cached = _MODE_CACHE.get(cache_key)
    if cached is not None:
        return cached
    if mode == "idle":
        frames = _idle_frames(character_id, view)
    elif mode == "walk":
        frames = _walk_frames(character_id, view)
    elif mode == "life":
        frames = life_cells(character_id, view)
    elif mode == "turn":
        frames = _turn_frames(character_id, view)
    elif mode == "hurt":
        frames = _hurt_frames(character_id, view)
    elif mode == "settle":
        frames = _settle_frames(character_id, view)
    else:
        frames = []
    _MODE_CACHE[cache_key] = frames
    return frames


def _fallback_cell(character_id: str, direction: str, mode: str,
                   local: int) -> Image.Image:
    base = _base(character_id, VIEWS[direction])
    counts = {"idle": IDLE, "walk": WALK, "life": LIFE, "turn": TURN,
              "hurt": HURT, "settle": SETTLE}
    count = max(1, counts.get(mode, 1))
    t = local / float(count) if count else 0.0
    if mode == "idle":
        image = _shift(base, 0, round(math.sin(t * math.tau)))
    elif mode == "walk":
        image = _pose(base, sx=1.01, sy=1.0 + 0.015 * abs(math.sin(t * math.tau)),
                      dy=-round(2 * abs(math.sin(t * math.tau))),
                      dx=round(2 * math.sin(t * math.tau)))
    elif mode == "life":
        image = _pose(base, shear=2.5, lean=1.5,
                      dx=round(-3 * math.sin(t * math.tau)), sx=1.02, sy=0.97)
    elif mode == "hurt":
        image = _tint(_shift(base, -3 if local == 0 else -1, 0),
                      (255, 92, 80), 0.22 if local == 0 else 0.1)
    elif mode == "settle":
        image = _pose(base, sx=1.02 - 0.02 * t, sy=0.95 + 0.05 * t,
                      dy=1 - round(t))
    else:
        image = _shift(base, round(math.sin(t * math.tau)), 0)
    return _snap_image(image)


def _compose_cell(character_id: str, direction: str, mode: str,
                  local: int) -> Image.Image:
    view = VIEWS[direction]
    frames = _mode_frames(character_id, view, mode)
    if not frames:
        image = _fallback_cell(character_id, direction, mode, local)
    else:
        image = frames[local % len(frames)].copy()
    if direction == "right":
        image = image.transpose(Image.FLIP_LEFT_RIGHT)
    return image


def build_frame(character_id: str, direction: str, mode: str, local: int) -> Canvas:
    return Canvas.from_image(_compose_cell(character_id, direction, mode, local))


def build_character(character_id: str) -> Canvas:
    sheet = Canvas(CELL_W * COLUMNS, CELL_H * len(DIRECTIONS))
    for row, direction in enumerate(DIRECTIONS):
        for column in range(COLUMNS):
            mode, local = _frame_mode(column)
            sheet.paste(Canvas.from_image(_compose_cell(character_id, direction,
                                                        mode, local)),
                        column * CELL_W, row * CELL_H)
    return sheet


PART_ORDER = ("body", "sleeve", "arm", "head", "weapon")


def _split_parts(image: Image.Image) -> dict[str, Image.Image]:
    """Cut one drawn cell into distinct, lightly overlapping body parts.

    Head, torso, back sleeve, front arm and weapon flank each carry their own
    pixels; the masks cover the whole figure in order so stacking the layers
    reconstructs the drawn sprite.
    """
    parts = {name: Image.new("RGBA", image.size, (0, 0, 0, 0)) for name in PART_ORDER}
    masks = {name: out.load() for name, out in parts.items()}
    box = image.getbbox()
    if box is None:
        return parts
    left, top, right, bottom = box
    width, height = right - left, bottom - top
    y_head = top + int(height * 0.34)
    y_body_top = top + int(height * 0.26)
    y_waist = top + int(height * 0.72)
    y_lower = top + int(height * 0.60)
    y_weapon = top + int(height * 0.18)
    x_mid = left + width // 2
    x_weapon = right - int(width * 0.28)
    source = image.load()
    for y in range(top, bottom):
        for x in range(left, right):
            pixel = source[x, y]
            if pixel[3] == 0:
                continue
            is_weapon = x >= x_weapon and y >= y_weapon
            if y <= y_head:
                masks["head"][x, y] = pixel
            if is_weapon:
                masks["weapon"][x, y] = pixel
                continue
            if y_body_top <= y <= y_waist:
                masks["body"][x, y] = pixel
            if y >= y_lower:
                masks["sleeve" if x < x_mid else "arm"][x, y] = pixel
    return parts


def build_part(character_id: str, direction: str, mode: str, local: int,
               part: str) -> Canvas:
    image = _compose_cell(character_id, direction, mode, local)
    return Canvas.from_image(_split_parts(image)[part])


def build_parts(character_id: str) -> dict[str, Canvas]:
    from .characters_hd import PART_NAMES

    sheets = {name: Canvas(CELL_W * COLUMNS, CELL_H * len(DIRECTIONS))
              for name in PART_NAMES}
    for row, direction in enumerate(DIRECTIONS):
        for column in range(COLUMNS):
            mode, local = _frame_mode(column)
            image = _compose_cell(character_id, direction, mode, local)
            parts = _split_parts(image)
            for name in PART_NAMES:
                sheets[name].paste(Canvas.from_image(parts[name]),
                                   column * CELL_W, row * CELL_H)
    return sheets
