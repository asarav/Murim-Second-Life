"""Continuous ground plates assembled from AI-drawn terrain tiles.

The village and battle fields are tile maps assembled from drawn keyframe
sources only: the grass tile is cut by `scenery.frames("ground")` through
`strips.slice_cells()`, and the earth, yard and stone tiles are snapped to the
palette by `refs.tile()`. Every ground pixel is copied from one of those drawn
tiles; there is no procedural noise, colour ramp or painted fill underneath.

The plate is painted at PLATE_SCALE art pixels per world pixel and mapped onto
the same world size, so a larger scale raises texel density without moving the
map: the ground reads at screen resolution instead of as stretched blocks.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

from . import refs
from .canvas import Canvas
from .scenery import frames as scenery_frames

PLATE_SCALE = 2
SKY_ROWS = 18
TILE = 16
TILE_SIZE = 256
REF = Path("assets/reference")

# terrain kind -> drawn AI tile reference
TILE_ART = {
    "grass": "scenery_ground.png",
    "dirt": "scenery_dirt.png",
    "yard": "scenery_yard.png",
    "stone": "scenery_stone.png",
}

_TILE_CACHE: dict[str, Image.Image] = {}
_TILE_PIXELS: dict[str, object] = {}


def tile(kind: str) -> Image.Image:
    """One drawn AI terrain tile converted by the strips/refs pipeline."""
    if kind not in _TILE_CACHE:
        if kind == "grass":
            image = scenery_frames("ground")[0]
        else:
            image = refs.tile(REF / TILE_ART[kind], (TILE_SIZE, TILE_SIZE))
        _TILE_CACHE[kind] = image
        _TILE_PIXELS[kind] = image.load()
    return _TILE_CACHE[kind]


def _pixel(kind: str, ax: int, ay: int) -> tuple[int, int, int, int]:
    """Fetch the drawn tile pixel with mirror repeat, so tiles join seamlessly."""
    if kind not in _TILE_PIXELS:
        tile(kind)
    mx = ax % (TILE_SIZE * 2)
    my = ay % (TILE_SIZE * 2)
    if mx >= TILE_SIZE:
        mx = TILE_SIZE * 2 - 1 - mx
    if my >= TILE_SIZE:
        my = TILE_SIZE * 2 - 1 - my
    return _TILE_PIXELS[kind][mx, my]


def _terrain(name: str) -> str | None:
    if name == "empty":
        return None
    if name in ("grass", "dirt", "road", "stone", "yard", "water"):
        return "dirt" if name in ("road", "stone") else name
    # Legacy tile names are kept readable for old data and tests.
    if name.startswith("water"):
        return "water"
    if name.startswith("yard"):
        return "yard"
    if name.startswith(("dirt", "road", "stone")):
        return "dirt"
    return "grass"


def _grid(definition: dict) -> list[list[str | None]]:
    legend: dict = definition["legend"]
    result: list[list[str | None]] = []
    for row in definition["rows"]:
        result.append([_terrain(str(legend.get(letter, ""))) for letter in str(row)])
    return result


def village_ground(definition: dict, sky_rows: int | None = None) -> Canvas:
    grid = _grid(definition)
    scale = PLATE_SCALE
    world_w = int(definition["width"]) * TILE
    world_h = int(definition["height"]) * TILE
    width = world_w * scale
    height = world_h * scale
    c = Canvas(width, height)
    pixels = c.image.load()
    top = (SKY_ROWS if sky_rows is None else sky_rows) * TILE
    # Pond footprint in world pixels: the drawn water sheet fills this oval.
    water_cells = [(cx, cy) for cy, row in enumerate(grid)
                   for cx, value in enumerate(row) if value == "water"]
    if water_cells:
        xs = [cell[0] for cell in water_cells]
        ys = [cell[1] for cell in water_cells]
        pond = (min(xs) * TILE, min(ys) * TILE,
                (max(xs) - min(xs) + 1) * TILE, (max(ys) - min(ys) + 1) * TILE)
    else:
        pond = (0, 0, 1, 1)

    for wy in range(top, world_h):
        cell_y = wy // TILE
        for wx in range(world_w):
            cell_x = wx // TILE
            kind = grid[cell_y][cell_x]
            if kind is None:
                continue
            for oy in range(scale):
                ay = wy * scale + oy
                for ox in range(scale):
                    ax = wx * scale + ox
                    if kind == "water":
                        # The pond is a hole so the drawn water sheet shows
                        # through. The corners keep the drawn grass, so no grey
                        # stone block sits in the middle of the field.
                        nx = (wx - pond[0]) / max(1.0, pond[2] * 0.5)
                        ny = (wy - pond[1]) / max(1.0, pond[3] * 0.5)
                        if nx * nx + ny * ny <= 1.0:
                            pixels[ax, ay] = (0, 0, 0, 0)
                        else:
                            pixels[ax, ay] = _pixel("grass", ax, ay)
                    else:
                        pixels[ax, ay] = _pixel(kind, ax, ay)

    # Dissolve the top edge of the ground into the drawn vista, so the horizon
    # never shows a hard straight seam.
    art_top = top * scale
    band = 16 * scale
    for y in range(art_top, art_top + band):
        alpha = int(255 * (y - art_top) / band)
        for x in range(width):
            red, green, blue, old = pixels[x, y]
            if old == 0:
                continue
            pixels[x, y] = (red, green, blue, alpha)

    return c


BATTLE_WIDTH = 640
BATTLE_HEIGHT = 180


def battle_ground(width: int = BATTLE_WIDTH, height: int = BATTLE_HEIGHT) -> Canvas:
    """Continuous roadside field under the drawn battle vista.

    The road is the drawn earth tile, its shoulders the drawn stone tile, and
    the field the drawn grass tile. Every pixel is a drawn tile pixel placed by
    the map band; the top edge fades into the vista.
    """
    scale = PLATE_SCALE
    c = Canvas(width * scale, height * scale)
    pixels = c.image.load()
    plate_w = width * scale
    plate_h = height * scale
    road_top, road_bottom = 48, 124
    for y in range(plate_h):
        wy = y // scale
        road = road_top <= wy <= road_bottom
        shoulder = wy in (road_top, road_bottom)
        for x in range(plate_w):
            if shoulder:
                pixels[x, y] = _pixel("stone", x, y)
            elif road:
                pixels[x, y] = _pixel("dirt", x, y)
            else:
                pixels[x, y] = _pixel("grass", x + 600 * scale, y)

    # Dither the top edge into the drawn horizon; no hard horizontal seam.
    for y in range(16 * scale):
        wy = y // scale
        for x in range(plate_w):
            red, green, blue, _alpha = pixels[x, y]
            ordered = 0.5 if (x + y) % (2 * scale) == 0 else 0.0
            fade = max(0.0, (wy - 2 + ordered) / 14.0)
            pixels[x, y] = (red, green, blue, int(255 * min(1.0, fade)))

    return c
