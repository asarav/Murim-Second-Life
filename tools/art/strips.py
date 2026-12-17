"""Slice an AI-drawn sprite or scenery strip into aligned palette cells.

Usage: python -m tools.art.strips <src.jpg> <prefix> <count> [height]
Writes assets/reference/<prefix>_1..n.png at the given figure height.
All frames share one scale and one ground line, so the animation does not pop.
"""

from collections import deque
import sys
from pathlib import Path

import numpy as np
from PIL import Image

from .palette import allowed_colors

CELL = (128, 192)
REF = Path("assets/reference")


def _remove_background(image: Image.Image | str | Path) -> Image.Image:
    if isinstance(image, Image.Image):
        source = image.convert("RGBA")
    else:
        source = Image.open(image).convert("RGBA")
    width, height = source.size
    raw = source.load()
    corners = [raw[2, 2], raw[width - 3, 2], raw[2, height - 3], raw[width - 3, height - 3]]
    bg = tuple(sorted(c[i] for c in corners)[2] for i in range(3))
    rgba = source.copy()
    pixels = rgba.load()

    def is_bg(color):
        return (abs(color[0] - bg[0]) < 26 and abs(color[1] - bg[1]) < 26
                and abs(color[2] - bg[2]) < 26
                and max(color[0], color[1], color[2])
                - min(color[0], color[1], color[2]) < 16)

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
        if not is_bg(raw[x, y]):
            continue
        pixels[x, y] = (0, 0, 0, 0)
        queue.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return rgba


def palette_colors() -> list[tuple[int, int, int]]:
    colors = []
    for c in allowed_colors():
        if isinstance(c, str):
            colors.append((int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16)))
        else:
            colors.append(tuple(c[:3]))
    return colors


def _palette() -> np.ndarray:
    return np.array(palette_colors(), dtype=np.int32)


def snap(part: Image.Image, palette: np.ndarray) -> Image.Image:
    alpha = part.getchannel("A").point(lambda value: 255 if value > 96 else 0)
    rgb = np.array(part.convert("RGB"), dtype=np.int32).reshape(-1, 3)
    dist = ((rgb[:, None, :] - palette[None, :, :]) ** 2).sum(axis=2)
    nearest = palette[dist.argmin(axis=1)].reshape(part.height, part.width, 3)
    snapped = Image.fromarray(nearest.astype(np.uint8), "RGB").convert("RGBA")
    snapped.putalpha(alpha)
    return snapped


def snap_keep_alpha(image: Image.Image, palette: np.ndarray) -> Image.Image:
    """Snap RGB to the palette and keep the drawn alpha edge unchanged."""
    arr = np.array(image.convert("RGBA"), dtype=np.int32)
    rgb = arr[..., :3].reshape(-1, 3)
    dist = ((rgb[:, None, :] - palette[None, :, :]) ** 2).sum(axis=2)
    nearest = palette[dist.argmin(axis=1)].reshape(arr.shape[0], arr.shape[1], 3)
    out = np.dstack([nearest, arr[..., 3]]).astype(np.uint8)
    return Image.fromarray(out, "RGBA")


def slice_cells(src: str | Path | Image.Image, count: int, cell_size: tuple[int, int],
                height: int, ground: int | None = None,
                columns: int | None = None, center_vertical: bool = False) -> list[Image.Image]:
    """Cut a drawn strip into `count` cells of `cell_size`, one shared scale.

    `src` may be a file path or a PIL image already keyed by `refs.py`.
    """
    image = _remove_background(src)
    img_w, img_h = image.size
    if columns is None:
        columns = count
        if count == 4 and img_h and img_w / img_h < 2.0:
            columns = 2
    rows = (count + columns - 1) // columns
    step_x, step_y = img_w // columns, img_h // rows
    parts = []
    for index in range(count):
        x0 = (index % columns) * step_x
        y0 = (index // columns) * step_y
        part = image.crop((x0, y0, x0 + step_x, y0 + step_y))
        box = part.getbbox()
        if box is None:
            raise ValueError(f"frame {index + 1} of {src} is empty")
        parts.append(part.crop(box))
    tallest = max(part.height for part in parts)
    scale = height / tallest
    palette = _palette()
    cells = []
    for part in parts:
        size = (max(1, round(part.width * scale)), max(1, round(part.height * scale)))
        scaled = part.resize(size, Image.LANCZOS)
        snapped = snap(scaled, palette)
        cell = Image.new("RGBA", cell_size, (0, 0, 0, 0))
        if center_vertical:
            y = (cell_size[1] - snapped.height) // 2
        else:
            bottom = ground if ground is not None else cell_size[1]
            y = max(0, min(cell_size[1] - snapped.height, bottom - snapped.height))
        cell.paste(snapped, ((cell_size[0] - snapped.width) // 2, y), snapped)
        cells.append(cell)
    return cells


def slice_strip(src: str | Path, prefix: str, count: int, height: int = 168,
                ground: int = 188) -> list[Path]:
    image = _remove_background(Image.open(src))
    width, step = image.size[0], image.size[0] // count
    palette = _palette()
    parts = []
    for index in range(count):
        part = image.crop((index * step, 0, (index + 1) * step, image.size[1]))
        box = part.getbbox()
        if box is None:
            raise ValueError(f"frame {index + 1} of {src} is empty")
        parts.append(part.crop(box))

    tallest = max(part.height for part in parts)
    scale = height / tallest
    written = []
    for index, part in enumerate(parts):
        size = (max(1, round(part.width * scale)), max(1, round(part.height * scale)))
        scaled = part.resize(size, Image.LANCZOS)
        snapped = snap(scaled, palette)
        cell = Image.new("RGBA", CELL, (0, 0, 0, 0))
        x = (CELL[0] - snapped.width) // 2
        y = min(CELL[1] - snapped.height, ground - snapped.height)
        cell.paste(snapped, (x, max(0, y)), snapped)
        path = REF / f"{prefix}_{index + 1}.png"
        cell.save(path)
        written.append(path)
    print(f"{prefix}: {count} frames at {height}px")
    return written


if __name__ == "__main__":
    slice_strip(sys.argv[1], sys.argv[2], int(sys.argv[3]),
                int(sys.argv[4]) if len(sys.argv) > 4 else 168)
