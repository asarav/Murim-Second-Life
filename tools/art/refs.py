"""Convert AI-drawn reference images into project-ready palette cells.

`convert` cuts one drawn figure into a 128x192 character cell; `tile` snaps a
drawn terrain tile to the palette at the cell size a ground plate uses; and
`key_flat_background` removes the flat backdrop around a drawn scenery strip
before `strips.slice_cells` cuts its keyframes.
"""

import sys
from pathlib import Path

from PIL import Image

from .strips import CELL, _palette, _remove_background, snap


def convert(src: str | Path, out: str | Path, height: int = 168) -> Path:
    image = _remove_background(Image.open(src))
    box = image.getbbox()
    if box is None:
        raise ValueError(f"{src} has no figure")
    image = image.crop(box)
    scale = height / image.height
    image = image.resize((max(1, round(image.width * scale)), height), Image.LANCZOS)
    image = snap(image, _palette())
    cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
    cell.paste(image, ((CELL[0] - image.width) // 2, CELL[1] - image.height - 4), image)
    cell.save(out)
    print("cell", out, image.size)
    return Path(out)


def key_flat_background(image: Image.Image, tolerance: int = 34) -> Image.Image:
    """Key a flat coloured backdrop out everywhere, not only from the border.

    Some drawn strips put a coloured panel behind each frame, so a border
    flood fill would leave a rectangle around the subject. Every pixel close
    to the corner colour becomes transparent; the drawn subject is untouched.
    """
    out = image.convert("RGBA")
    pixels = out.load()
    corner = pixels[2, 2]
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = pixels[x, y]
            if a and abs(r - corner[0]) < tolerance and abs(g - corner[1]) < tolerance \
                    and abs(b - corner[2]) < tolerance:
                pixels[x, y] = (0, 0, 0, 0)
    return out


def tile(src: str | Path, size: tuple[int, int]) -> Image.Image:
    """Resize one drawn terrain tile to `size` and snap it to the palette."""
    image = Image.open(src).convert("RGBA")
    if image.size != size:
        image = image.resize(size, Image.LANCZOS)
    return snap(image, _palette())


if __name__ == "__main__":
    convert(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 168)
