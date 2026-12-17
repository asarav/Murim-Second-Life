"""Props cut from AI-drawn references and snapped to the palette.

Every prop an outdoor scene shows is cut from a drawn reference in
`assets/reference/`, scaled to the size the map already uses, keyed off its flat
backdrop and snapped to the project palette. No block of scenery - building,
crate, well or lantern - is painted in code any more.

Only the indoor furniture of the inn (counter, floor rug, tea scroll) stays
drawn in code, because it belongs to the indoor scene and is not scenery.
Lettering is never painted by the image model: the inn plaque 客栈, the
signpost 青河 and the training banner 武 are drawn from the licensed subsets
after the prop is snapped, in palette colours.
"""

from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image

from . import glyphs
from .canvas import Canvas
from .strips import _palette, snap

PROP_SIZE = 32
PROP_SIZES = {
    "house": (192, 128),
    "counter": (160, 48),
    "floor_rug": (112, 48),
    "table": (52, 42),
    "bench": (56, 34),
    "stool": (36, 34),
    "barrel": (42, 48),
    "crate": (40, 40),
    "target": (44, 54),
    "dummy": (44, 62),
    "signpost": (44, 54),
    "signpost_2": (44, 54),
    "banner": (44, 56),
    "stone_lantern": (40, 54),
    "lantern_post": (40, 58),
    "lantern_post_2": (40, 58),
    "stall": (64, 54),
    "well": (56, 56),
    "scroll": (32, 56),
    "decal_flowers": (64, 32),
    "decal_stones": (64, 32),
    "decal_petals": (64, 32),
    "herb_patch": (44, 36),
    "ore_rock": (44, 36),
    "forge": (68, 64),
    "alchemy_table": (56, 52),
}
FLAT_PROPS = {"floor_rug", "house", "decal_flowers", "decal_stones", "decal_petals"}

REF = Path("assets/reference")

# prop kind -> drawn reference. These are the props an outdoor scene shows.
PROP_ART = {
    "barrel": "prop_barrel.png",
    "bench": "prop_bench.png",
    "bucket": "prop_bucket.png",
    "crate": "prop_crate.png",
    "dummy": "prop_dummy.png",
    "firewood": "prop_firewood.png",
    "flowers": "prop_flowers.png",
    "hay": "prop_hay.png",
    "house": "prop_house.png",
    "lantern_post": "prop_lantern_post.png",
    "lantern_post_2": "prop_lantern_post_2.png",
    "pot": "prop_pot.png",
    "sack": "prop_sack.png",
    "signpost": "prop_signpost.png",
    "signpost_2": "prop_signpost_2.png",
    "stall": "prop_stall.png",
    "stone_lantern": "prop_stone_lantern.png",
    "stool": "prop_stool.png",
    "table": "prop_table.png",
    "target": "prop_target.png",
    "well": "prop_well.png",
    "banner": "prop_banner.png",
    "decal_flowers": "prop_decal_flowers.png",
    "decal_stones": "prop_decal_stones.png",
    "decal_petals": "prop_decal_petals.png",
    "herb_patch": "prop_herb_patch.png",
    "ore_rock": "prop_ore_rock.png",
    "forge": "prop_forge.png",
    "alchemy_table": "prop_alchemy_table.png",
}

# Kinds the hub records with an AI reference, in manifest order.
REFERENCE = {kind: f"reference/{name}" for kind, name in PROP_ART.items()}


def _key(image: Image.Image) -> Image.Image:
    """Key the drawn reference's backdrop, including its soft corner glow.

    The image model paints a light grey backdrop with a warm glow running in
    from one corner, so one flat key colour leaves a pale wedge around the
    prop. The backdrop colour is modelled by interpolating the four corner
    colours, and a border flood fill keys anything close to that model. The
    fill stops at the prop, so no hole opens inside it.
    """
    rgba = image.convert("RGBA")
    pixels = rgba.load()
    width, height = rgba.size
    corners = [pixels[3, 3], pixels[width - 4, 3], pixels[3, height - 4],
               pixels[width - 4, height - 4]]

    def model(x: int, y: int) -> tuple[float, float, float]:
        tx = x / max(1, width - 1)
        ty = y / max(1, height - 1)
        top = [corners[0][i] + (corners[1][i] - corners[0][i]) * tx for i in range(3)]
        bottom = [corners[2][i] + (corners[3][i] - corners[2][i]) * tx for i in range(3)]
        return tuple(top[i] + (bottom[i] - top[i]) * ty for i in range(3))

    queue = deque()
    for x in range(width):
        queue.append((x, 0))
        queue.append((x, height - 1))
    for y in range(height):
        queue.append((0, y))
        queue.append((width - 1, y))
    seen = bytearray(width * height)
    tolerance = 30
    while queue:
        x, y = queue.popleft()
        if x < 0 or y < 0 or x >= width or y >= height:
            continue
        index = y * width + x
        if seen[index]:
            continue
        seen[index] = 1
        color = pixels[x, y]
        expected = model(x, y)
        near_model = max(abs(color[i] - expected[i]) for i in range(3)) < tolerance
        # The glow corner is brighter than the corner average predicts, so a
        # pale, flat pixel also counts as backdrop. Strong colours and the dark
        # outlines around every object stop the fill.
        pale = min(color[:3]) > 120 and max(color[:3]) - min(color[:3]) < 30
        if not (near_model or pale):
            continue
        pixels[x, y] = (0, 0, 0, 0)
        queue.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return rgba


def _drawn(kind: str) -> Canvas:
    """Cut a drawn reference to the prop's own cell, keyed and snapped."""
    target = PROP_SIZES.get(kind, (PROP_SIZE, PROP_SIZE))
    image = _key(Image.open(REF / PROP_ART[kind]).convert("RGBA"))
    box = image.getbbox()
    if box is None:
        raise ValueError(f"{PROP_ART[kind]} has no object")
    image = image.crop(box)
    scale = min(target[0] / image.width, target[1] / image.height)
    size = (max(1, round(image.width * scale)), max(1, round(image.height * scale)))
    part = snap(image.resize(size, Image.LANCZOS), _palette())
    canvas = Canvas(*target)
    # Ground line at the bottom of the cell, as the code-drawn props had.
    canvas.paste(Canvas.from_image(part),
                 (target[0] - size[0]) // 2, target[1] - size[1])
    return canvas


def _labels(kind: str, canvas: Canvas) -> None:
    """Real glyphs on the three props that carry a name."""
    if kind == "house":
        # 客栈 (inn) on the signboard above the door.
        canvas.rect(72, 42, 118, 62, "ink")
        canvas.box(73, 43, 117, 61, "gold")
        canvas.rect(75, 45, 115, 59, "wood_dark")
        glyphs.draw(canvas, "客", 80, 45, 15, "gold", "brush", "ink")
        glyphs.draw(canvas, "栈", 98, 45, 15, "gold", "brush", "ink")
    elif kind == "signpost":
        glyphs.draw(canvas, "青", 12, 19, 10, "rice", "serif", "ink")
        glyphs.draw(canvas, "河", 23, 19, 10, "rice", "serif", "ink")
    elif kind == "signpost_2":
        glyphs.draw(canvas, "山", 12, 19, 10, "rice", "serif", "ink")
        glyphs.draw(canvas, "河", 23, 19, 10, "rice", "serif", "ink")
    elif kind == "banner":
        glyphs.draw(canvas, "武", 14, 13, 15, "rice", "brush", "ink")


def _soft_edge(c: Canvas) -> None:
    """A two-ring soft edge: an inner ink ring at 160 alpha and a faint halo.

    A hard one-pixel ink ring made every prop read as a cut-out sticker. The
    partial alpha and the warm top rim keep the props inside the painted light.
    """
    from .palette import rgba

    source = c.image.copy()
    pixels = source.load()
    ring: list[tuple[int, int]] = []
    for y in range(c.height):
        for x in range(c.width):
            if pixels[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < c.width and 0 <= ny < c.height and pixels[nx, ny][3] > 0:
                    ring.append((x, y))
                    break
    for x, y in ring:
        c.image.putpixel((x, y), rgba("ink", 160))
        if y > 0 and c.image.getpixel((x, y - 1))[3] == 0:
            c.image.putpixel((x, y), rgba("rice_high", 120))
    for x, y in ring:
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < c.width and 0 <= ny < c.height and c.image.getpixel((nx, ny))[3] == 0:
                c.image.putpixel((nx, ny), rgba("ink", 45))


def _counter(c: Canvas) -> None:
    c.rect(4, 14, 155, 43, "wood")
    c.rect(4, 14, 155, 16, "wood_low")
    c.rect(2, 9, 157, 14, "wood_high")
    c.hline(2, 157, 9, "wood_high")
    c.hline(2, 157, 10, "gold")
    c.hline(2, 157, 13, "wood_low")
    for x in (20, 52, 84, 116, 148):
        c.vline(x, 16, 42, "wood_dark")
        c.vline(x + 1, 16, 41, "wood_low")
    for x in (36, 68, 100, 132):
        c.rect(x, 22, x + 16, 26, "wood_high")
        c.rect(x + 2, 23, x + 14, 25, "wood")
        c.px(x + 8, 24, "gold")
    c.rect(4, 36, 155, 38, "wood_low")
    c.hline(4, 155, 39, "wood_high")
    c.rect(6, 44, 12, 47, "wood_dark")
    c.rect(147, 44, 153, 47, "wood_dark")
    # Jars, a tea set and a folded cloth on the counter top.
    c.ellipse(28, 2, 40, 12, "clay_low")
    c.ellipse(30, 3, 38, 10, "clay")
    c.rect(31, 0, 37, 4, "clay")
    c.hline(31, 37, 1, "clay_high")
    c.ellipse(48, 4, 56, 11, "jade_low")
    c.ellipse(49, 5, 55, 10, "jade")
    c.px(51, 5, "jade_high")
    c.ellipse(74, 4, 88, 12, "clay")
    c.ellipse(76, 4, 86, 9, "clay_high")
    c.hline(77, 85, 5, "rice_low")
    c.rect(92, 5, 102, 11, "wood_low")
    c.hline(93, 101, 5, "gold")
    c.rect(110, 7, 122, 12, "rice_low")
    c.rect(111, 7, 121, 10, "rice")
    c.rect(124, 4, 134, 6, "steel_low")
    c.px(129, 4, "steel_high")
    c.px(140, 8, "lantern")


def _floor_rug(c: Canvas) -> None:
    c.rect(2, 6, 109, 44, "cinnabar_low")
    c.rect(4, 8, 107, 42, "cinnabar")
    c.box(6, 10, 105, 40, "rice_low")
    c.box(8, 12, 103, 38, "cinnabar_high")
    c.ellipse(38, 16, 74, 36, "rice_low")
    c.ellipse(40, 18, 72, 34, "cinnabar_low")
    c.disc(56, 26, 5, "gold")
    c.disc(56, 26, 3, "rice")
    for x in (14, 98):
        c.rect(x, 18, x + 4, 22, "gold")
        c.rect(x, 28, x + 4, 32, "gold")
    for x in range(4, 110, 4):
        c.px(x, 44, "rice_low")
        c.px(x + 1, 45, "rice_low")
        c.px(x, 5, "rice_low")


def _scroll(c: Canvas) -> None:
    c.rect(5, 6, 26, 50, "rice_low")
    c.rect(6, 7, 25, 49, "rice")
    c.rect(7, 8, 24, 48, "rice_high")
    c.rect(4, 4, 27, 7, "wood_low")
    c.rect(5, 49, 26, 52, "wood_low")
    c.hline(6, 25, 5, "wood_high")
    c.hline(6, 25, 50, "wood_high")
    c.px(15, 3, "ink")
    c.px(15, 2, "ink")
    # Real character: 茶 (tea), from the licensed brush subset.
    glyphs.draw(c, "茶", 7, 15, 18, "ink", "brush")
    c.rect(17, 40, 21, 44, "cinnabar")
    c.px(18, 41, "cinnabar_high")
    c.rect(6, 12, 8, 27, "wood")
    c.rect(23, 12, 25, 27, "wood")
    c.px(7, 12, "gold")
    c.px(24, 27, "gold")


INDOOR = {"counter": _counter, "floor_rug": _floor_rug, "scroll": _scroll}


def build(kind: str) -> Canvas:
    if kind in PROP_ART:
        canvas = _drawn(kind)
        _labels(kind, canvas)
        if kind not in FLAT_PROPS:
            _soft_edge(canvas)
        return canvas
    if kind not in INDOOR:
        raise KeyError(f"unknown prop '{kind}'")
    width, height = PROP_SIZES.get(kind, (PROP_SIZE, PROP_SIZE))
    canvas = Canvas(width, height)
    INDOOR[kind](canvas)
    if kind not in FLAT_PROPS:
        _soft_edge(canvas)
    return canvas
