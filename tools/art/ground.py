"""Continuous ground plates for the village and the battlefield.

Both plates are built from AI-drawn tiles: grass, packed earth, courtyard and
stone. Each tile is snapped to the palette, then its luminance is mapped onto
the same colour ramp the field used, so the drawn texture keeps the scene's
values without a procedural fill underneath.

The plate is painted at PLATE_SCALE art pixels per world pixel and mapped onto
the same world size, so a larger scale raises texel density without moving the
map: the ground reads at screen resolution instead of as stretched blocks.
"""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image

from .canvas import Canvas
from .palette import rgba
from .strips import _palette, snap

TILE = 16
SKY_ROWS = 18
# Art pixels per world pixel. 2 gives one art pixel per screen pixel at 1280.
PLATE_SCALE = 2

COLORS = {
    name: rgba(name)
    for name in (
        "ink", "jade", "jade_high", "jade_low", "jade_bright", "moss", "moss_high",
        "moss_low", "pine", "leaf", "leaf_high", "leaf_low", "rice", "rice_high", "rice_low",
        "clay", "clay_high", "clay_low", "stone", "stone_high", "stone_low",
        "water", "water_high", "water_low", "blossom", "blossom_high", "blossom_low",
        "wood_low",
    )
}

REF = Path("assets/reference")
TILE_SIZE = 128

# terrain kind -> drawn AI tile
TILE_ART = {
    "grass": "scenery_ground.png",
    "dirt": "scenery_dirt.png",
    "yard": "scenery_yard.png",
    "stone": "scenery_stone.png",
}

# terrain kind -> luminance steps, so every tile lands in the scene's ramp.
# Seven steps keep the drawn pebbles, straw and cobbles readable; three or four
# flatten the tile into one soft blob.
SHADE_STEPS = {
    "grass": ((0.10, "moss"), (0.28, "jade_low"), (0.46, "jade"),
              (0.64, "jade_high"), (0.82, "jade_bright"), (1.01, "leaf_high")),
    "dirt": ((0.30, "clay_low"), (0.50, "clay"), (0.70, "clay_high"),
             (0.86, "rice_low"), (0.95, "rice"), (1.01, "rice_high")),
    "yard": ((0.30, "clay"), (0.48, "clay_high"), (0.66, "rice_low"),
             (0.82, "rice"), (0.94, "rice_high"), (1.01, "rice_high")),
    "stone": ((0.20, "ink"), (0.34, "stone_low"), (0.50, "stone"),
              (0.66, "stone_high"), (0.80, "rice_low"), (1.01, "rice")),
}

_TILE_CACHE: dict[str, Image.Image] = {}
_TILE_PIXELS: dict[str, object] = {}
# Per tile, the 5th and 95th percentile luminance of the drawn art. Each tile is
# normalised by its own range, so the dark grass field and the pale cobbles both
# use the whole ramp instead of collapsing into its darkest steps.
_TILE_RANGE: dict[str, tuple[float, float]] = {}


def tile(kind: str) -> Image.Image:
    """A drawn AI ground tile, snapped to the palette and loaded once."""
    if kind not in _TILE_CACHE:
        image = Image.open(REF / TILE_ART[kind]).convert("RGBA")
        if image.size != (TILE_SIZE, TILE_SIZE):
            image = image.resize((TILE_SIZE, TILE_SIZE), Image.LANCZOS)
        snapped = snap(image, _palette())
        pixels = snapped.load()
        values = sorted((pixels[x, y][0] + pixels[x, y][1] + pixels[x, y][2]) / 765.0
                        for x in range(TILE_SIZE) for y in range(TILE_SIZE))
        low = values[int(len(values) * 0.05)]
        high = values[int(len(values) * 0.95)]
        _TILE_RANGE[kind] = (low, max(low + 0.02, high))
        _TILE_CACHE[kind] = snapped
    return _TILE_CACHE[kind]


def _mirror(value: int, size: int = TILE_SIZE) -> int:
    """Mirror-repeat so the drawn tile joins itself with no visible seam."""
    value %= size * 2
    return value if value < size else size * 2 - 1 - value


def _hash(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFFFF) / 4294967295.0


def _smooth(x: float, y: float, scale: float) -> float:
    gx, gy = x / scale, y / scale
    x0, y0 = int(math.floor(gx)), int(math.floor(gy))
    fx, fy = gx - x0, gy - y0
    fx = fx * fx * (3.0 - 2.0 * fx)
    fy = fy * fy * (3.0 - 2.0 * fy)
    v00 = _hash(x0, y0)
    v10 = _hash(x0 + 1, y0)
    v01 = _hash(x0, y0 + 1)
    v11 = _hash(x0 + 1, y0 + 1)
    top = v00 + (v10 - v00) * fx
    bottom = v01 + (v11 - v01) * fx
    return top + (bottom - top) * fy


def _step(value: float, steps: tuple[tuple[float, str], ...]) -> str:
    for limit, name in steps:
        if value < limit:
            return name
    return steps[-1][1]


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


def _shade(kind: str, ax: int, ay: int, drift: int = 0) -> str:
    """Drawn tile light, lifted into the ramp for that terrain.

    The drawn tiles are high contrast; passing their luminance through the
    same steps the field used keeps the texture and the scene values.
    """
    if kind not in _TILE_PIXELS:
        _TILE_PIXELS[kind] = tile(kind).load()
    red, green, blue, alpha = _TILE_PIXELS[kind][_mirror(ax), _mirror(ay)]
    if kind not in _TILE_RANGE:
        tile(kind)
    light = (red + green + blue) / 765.0 if alpha else 0.5
    low, high = _TILE_RANGE[kind]
    light = min(1.0, max(0.0, (light - low) / (high - low)))
    broad = (_smooth(ax + 41 + drift, ay + 73, 120.0 * PLATE_SCALE) * 0.55
             + _smooth(ax + drift, ay, 33.0 * PLATE_SCALE) * 0.45)
    # The drawn tile carries the texture, so it holds most of the weight; the
    # broad noise only breaks up the repeat.
    value = light * 0.80 + 0.10 + broad * 0.10
    return _step(min(1.0, value), SHADE_STEPS[kind])


def _neighbour_kind(grid: list[list[str | None]], x: int, y: int,
                    cell_x: int, cell_y: int) -> str | None:
    local_x, local_y = x % TILE, y % TILE
    candidates: list[tuple[int, int]] = []
    if local_x < 3:
        candidates.append((cell_x - 1, cell_y))
    elif local_x > TILE - 4:
        candidates.append((cell_x + 1, cell_y))
    if local_y < 3:
        candidates.append((cell_x, cell_y - 1))
    elif local_y > TILE - 4:
        candidates.append((cell_x, cell_y + 1))
    for nx, ny in candidates:
        if 0 <= ny < len(grid) and 0 <= nx < len(grid[ny]):
            value = grid[ny][nx]
            if value is not None:
                return value
    return None


def village_ground(definition: dict) -> Canvas:
    grid = _grid(definition)
    scale = PLATE_SCALE
    world_w = int(definition["width"]) * TILE
    world_h = int(definition["height"]) * TILE
    width = world_w * scale
    height = world_h * scale
    c = Canvas(width, height)
    pixels = c.image.load()
    terrain = [[None] * world_w for _ in range(world_h)]
    top = SKY_ROWS * TILE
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
        row = terrain[wy]
        for wx in range(world_w):
            cell_x = wx // TILE
            kind = grid[cell_y][cell_x]
            if kind is None:
                continue
            edge = _neighbour_kind(grid, wx, wy, cell_x, cell_y)
            if edge is not None and edge != kind:
                distance = min(wx % TILE, TILE - 1 - wx % TILE, wy % TILE,
                               TILE - 1 - wy % TILE)
                if distance < 6:
                    chance = 0.10 + 0.10 * (6 - distance)
                    if _hash(wx + 7, wy + 5) < chance:
                        kind = edge
            row[wx] = kind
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
                            pixels[ax, ay] = COLORS[_shade("grass", ax, ay)]
                    else:
                        pixels[ax, ay] = COLORS[_shade(kind, ax, ay)]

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
    the field the drawn grass tile. The top edge dithers into the vista.
    """
    scale = PLATE_SCALE
    c = Canvas(width * scale, height * scale)
    pixels = c.image.load()
    plate_w = width * scale
    plate_h = height * scale
    for y in range(plate_h):
        wy = y // scale
        for x in range(plate_w):
            wx = x // scale
            wobble = 5.0 * math.sin(wx * 0.017) + 3.0 * math.sin(wx * 0.043 + 1.3)
            road_top = 48.0 + wobble
            road_bottom = 124.0 + 4.0 * math.sin(wx * 0.021 + 2.1)
            road = road_top <= wy <= road_bottom
            if road and (abs(wy - road_top) < 1.2 or abs(wy - road_bottom) < 1.2):
                # A darker drawn-dirt pixel marks the rut; a stone line read as
                # a grey outline instead of a road edge.
                pixels[x, y] = COLORS["clay_low"]
            elif road:
                pixels[x, y] = COLORS[_shade("dirt", x, y)]
            else:
                pixels[x, y] = COLORS[_shade("grass", x, y, drift=600 * scale)]

    # Dither the top edge into the drawn horizon; no hard horizontal seam.
    for y in range(16 * scale):
        wy = y // scale
        for x in range(plate_w):
            red, green, blue, _alpha = pixels[x, y]
            ordered = 0.5 if (x + y) % (2 * scale) == 0 else 0.0
            fade = max(0.0, (wy - 2 + ordered) / 14.0)
            pixels[x, y] = (red, green, blue, int(255 * min(1.0, fade)))

    return c
