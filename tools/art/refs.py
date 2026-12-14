"""Convert one AI reference image to a 128x192 cell on the project palette."""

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


if __name__ == "__main__":
    convert(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 168)
