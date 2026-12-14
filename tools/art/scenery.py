"""Environment art cut from AI-drawn strips.

Each strip holds several drawn frames of the same thing: a grass clump swaying,
a blossom tree swaying, water rippling, clouds drifting. The frames are cut,
scaled to the cell the scene already uses, snapped to the project palette and
packed into one horizontal sheet that an AnimatedSprite2D plays.
"""

from __future__ import annotations

from pathlib import Path

from collections import deque

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

from . import glyphs
from .canvas import Canvas
from .strips import _palette, _remove_background, slice_cells, snap

REF = Path("assets/reference")

# name -> (source strip, frame count, cell size, target figure height)
COLUMNS = {"grass": 2, "clouds": 4}

SPECS = {
    # One tileable drawn ground tile: the village grass field is painted from it
    # instead of procedural blades.
    "ground": ("scenery_ground.png", 1, (128, 128), 128),
    "grass": ("scenery_grass.png", 4, (96, 48), 44),
    "tree": ("scenery_tree.png", 3, (96, 128), 122),
    "water": ("scenery_water.png", 4, (64, 32), 36),
    "clouds": ("scenery_clouds.png", 4, (320, 96), 92),
}

# Water is one painted sheet, so each frame is a window of it. The windows skip
# the seams between the painted panels.
WATER_WINDOWS = ((40, 24, 440, 344), (500, 24, 900, 344),
                 (40, 408, 440, 728), (500, 408, 900, 728))



def _pond_mask(size: tuple[int, int]) -> Image.Image:
    """Soft organic pond edge, so the surface is not a hard rectangle."""
    width, height = size
    mask = Image.new("L", size, 0)
    draw = ImageDraw.Draw(mask)
    # Rounded ends and a slightly pinched middle read as a carved pond.
    inset = 4
    draw.ellipse((inset, inset, width - inset, height - inset), fill=255)
    draw.rectangle((inset, inset + height // 4, width - inset, height - inset - height // 4),
                   fill=255)
    return mask.filter(ImageFilter.GaussianBlur(2.0))


def _water_frames() -> list[Image.Image]:
    source, count, cell, height = SPECS["water"]
    image = _remove_background(Image.open(REF / source))
    palette = _palette()
    mask = _pond_mask(cell)
    cells = []
    for window in WATER_WINDOWS[:count]:
        part = image.crop(window)
        scaled = part.resize(cell, Image.LANCZOS)
        cell_image = Image.new("RGBA", cell, (0, 0, 0, 0))
        cell_image.paste(snap(scaled, palette), (0, 0))
        alpha = cell_image.getchannel("A")
        alpha = Image.composite(alpha, Image.new("L", cell, 0), mask)
        cell_image.putalpha(alpha)
        cells.append(cell_image)
    return cells


def _key_flat_background(image: Image.Image, tolerance: int = 34) -> Image.Image:
    """Drop a flat backdrop colour everywhere, not only from the border.

    The cloud sheet paints its blue panel behind the cloud only, so a border
    flood fill leaves a blue block. Keying the colour everywhere clears it.
    """
    out = image.copy()
    pixels = out.load()
    corner = pixels[2, 2]
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = pixels[x, y]
            if a and abs(r - corner[0]) < tolerance and abs(g - corner[1]) < tolerance \
                    and abs(b - corner[2]) < tolerance:
                pixels[x, y] = (0, 0, 0, 0)
    return out


# name -> source plate, target size, key the flat backdrop out, crop top fraction
PLATES = {
    "sky": ("scenery_sky.png", (1280, 692), False, 0.0),
    "hills": ("scenery_hills.png", (1280, 260), True, 0.45),
    "mist": ("scenery_mist.png", (1280, 170), True, 0.0),
    "battle": ("scenery_battle.png", (640, 360), False, 0.0),
    "foreground": ("scenery_foreground.png", (1280, 360), True, 0.0),
}


# Battle gate plaque: the 关 sign on the gatehouse beam.
PLAQUE = (312, 147, 36, 26)


def _battle_plaque(canvas: Canvas) -> None:
    """Hang the gate's 关 sign under the eave of the drawn battle plate.

    The image model never draws text, so the board is pixel art in the palette
    and the glyph comes from the licensed serif subset.
    """
    left, top, width, height = PLAQUE
    right, bottom = left + width - 1, top + height - 1
    for x in (left + 6, right - 6):
        canvas.vline(x, top - 4, top, "ink")
        canvas.px(x - 1, top - 4, "wood_low")
    canvas.rect(left, top, right, bottom, "ink")
    canvas.box(left + 1, top + 1, right - 1, bottom - 1, "gold")
    canvas.rect(left + 3, top + 3, right - 3, bottom - 3, "wood_dark")
    canvas.hline(left + 3, right - 3, top + 4, "wood")
    canvas.hline(left + 3, right - 3, bottom - 4, "ink")
    glyphs.draw(canvas, "关", left + 8, top + 4, 16, "gold", "serif", "ink")


def _soften(canvas: Canvas, strength: float) -> None:
    """Fade a plate's alpha at its top and bottom edge so it blends in."""
    pixels = canvas.image.load()
    for y in range(canvas.height):
        t = y / max(1, canvas.height - 1)
        ramp = min(1.0, t * 3.0) * min(1.0, (1.0 - t) * 3.0)
        for x in range(canvas.width):
            red, green, blue, alpha = pixels[x, y]
            if alpha:
                pixels[x, y] = (red, green, blue, int(alpha * strength * ramp))


def _cut(image: Image.Image, tolerance: int = 12) -> Image.Image:
    """Flood the flat backdrop out from the border with a tight tolerance.

    The wide key used for clouds eats the pale haze on a ridge, so a plate
    keeps only the pixels that differ from the corner colour.
    """
    width, height = image.size
    rgba = image.convert("RGBA")
    pixels = rgba.load()
    corner = pixels[2, 2]

    def is_bg(color: tuple[int, int, int, int]) -> bool:
        return (abs(color[0] - corner[0]) < tolerance
                and abs(color[1] - corner[1]) < tolerance
                and abs(color[2] - corner[2]) < tolerance)

    seen = bytearray(width * height)
    queue = deque()
    for x in range(width):
        queue.append((x, 0))
        queue.append((x, height - 1))
    for y in range(height):
        queue.append((0, y))
        queue.append((width - 1, y))
    while queue:
        x, y = queue.popleft()
        if x < 0 or y < 0 or x >= width or y >= height:
            continue
        index = y * width + x
        if seen[index]:
            continue
        seen[index] = 1
        if not is_bg(pixels[x, y]):
            continue
        pixels[x, y] = (0, 0, 0, 0)
        queue.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return rgba


def _mist_alpha(image: Image.Image) -> Image.Image:
    """Soft alpha from luminance, so a haze band fades instead of cutting out."""
    return image.convert("L").point(lambda value: max(0, min(255, (value - 220) * 10)))


def plate(name: str) -> Canvas:
    """A whole backdrop cut from an AI-drawn plate, snapped to the palette."""
    source, size, cut, crop = PLATES[name]
    image = Image.open(REF / source).convert("RGBA")
    if crop:
        # Keep the ridge, drop the empty sky above it: the plate sits at the
        # horizon, so its crest must be at the top of the plate.
        image = image.crop((0, int(image.height * crop), image.width, image.height))
    if name == "mist":
        alpha = _mist_alpha(image).resize(size, Image.LANCZOS)
        canvas = Canvas.from_image(snap(image.resize(size, Image.LANCZOS), _palette()))
        canvas.image.putalpha(alpha)
        _soften(canvas, 0.7)
        return canvas
    if cut:
        image = _cut(image)
    image = image.resize(size, Image.LANCZOS)
    if name == "battle":
        # The drawn dusk plate is dark; lift it so the palette keeps its detail.
        image = ImageEnhance.Brightness(image).enhance(1.5)
    canvas = Canvas.from_image(snap(image, _palette()))
    if name == "battle":
        _battle_plaque(canvas)
    return canvas


def frames(name: str) -> list[Image.Image]:
    if name == "water":
        return _water_frames()
    source, count, cell, height = SPECS[name]
    if name == "clouds":
        keyed = _key_flat_background(_remove_background(Image.open(REF / source)))
        temp = REF / "_clouds_keyed.png"
        keyed.save(temp)
        try:
            return slice_cells(temp, count, cell, height,
                               columns=COLUMNS.get(name))
        finally:
            temp.unlink(missing_ok=True)
    return slice_cells(REF / source, count, cell, height,
                       columns=COLUMNS.get(name))


def sheet(name: str) -> Canvas:
    cells = frames(name)
    cell_w, cell_h = SPECS[name][2]
    canvas = Canvas(cell_w * len(cells), cell_h)
    for index, cell in enumerate(cells):
        canvas.paste(Canvas.from_image(cell), index * cell_w, 0)
    return canvas

