"""Small deterministic pixel canvas helpers built on Pillow.

Only palette colours are used. No anti-aliasing, no gradients, no text baked
into art. Everything is nearest-neighbour and reproducible from a seed.
"""

from __future__ import annotations

import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from .palette import rgba

TRANSPARENT = (0, 0, 0, 0)


class Canvas:
    def __init__(self, width: int, height: int, fill: str | None = None) -> None:
        self.width = width
        self.height = height
        self.image = Image.new("RGBA", (width, height), TRANSPARENT)
        self.draw = ImageDraw.Draw(self.image)
        if fill is not None:
            self.rect(0, 0, width - 1, height - 1, fill)

    def px(self, x: int, y: int, color: str, alpha: int = 255) -> None:
        if 0 <= x < self.width and 0 <= y < self.height:
            self.image.putpixel((x, y), rgba(color, alpha))

    def rect(self, x0: int, y0: int, x1: int, y1: int, color: str, alpha: int = 255) -> None:
        if x1 < x0 or y1 < y0:
            return
        self.draw.rectangle((x0, y0, x1, y1), fill=rgba(color, alpha))

    def box(self, x0: int, y0: int, x1: int, y1: int, color: str) -> None:
        self.rect(x0, y0, x1, y0, color)
        self.rect(x0, y1, x1, y1, color)
        self.rect(x0, y0, x0, y1, color)
        self.rect(x1, y0, x1, y1, color)

    def hline(self, x0: int, x1: int, y: int, color: str) -> None:
        self.rect(x0, y, x1, y, color)

    def vline(self, x: int, y0: int, y1: int, color: str) -> None:
        self.rect(x, y0, x, y1, color)

    def disc(self, cx: int, cy: int, radius: int, color: str) -> None:
        self.draw.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=rgba(color))

    def ellipse(self, x0: int, y0: int, x1: int, y1: int, color: str) -> None:
        self.draw.ellipse((x0, y0, x1, y1), fill=rgba(color))

    def dither(self, x0: int, y0: int, x1: int, y1: int, color: str, step: int = 2) -> None:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if (x + y) % step == 0:
                    self.px(x, y, color)

    def noise(self, x0: int, y0: int, x1: int, y1: int, color: str, rng: random.Random,
              chance: float = 0.15) -> None:
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                if rng.random() < chance:
                    self.px(x, y, color)

    def outline(self, color: str = "ink") -> None:
        """Add an outline outside opaque pixels."""
        source = self.image.copy()
        pixels = source.load()
        for y in range(self.height):
            for x in range(self.width):
                if pixels[x, y][3] != 0:
                    continue
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < self.width and 0 <= ny < self.height:
                        if pixels[nx, ny][3] != 0:
                            self.image.putpixel((x, y), rgba(color))
                            break

    def paste(self, other: "Canvas", x: int, y: int) -> None:
        self.image.alpha_composite(other.image, (x, y))

    @classmethod
    def from_image(cls, image: Image.Image) -> "Canvas":
        result = cls(image.width, image.height)
        result.image = image.convert("RGBA")
        result.draw = ImageDraw.Draw(result.image)
        return result

    def flipped(self) -> "Canvas":
        result = Canvas(self.width, self.height)
        result.image = self.image.transpose(Image.FLIP_LEFT_RIGHT)
        result.draw = ImageDraw.Draw(result.image)
        return result

    def blurred(self, radius: float) -> "Canvas":
        result = Canvas(self.width, self.height)
        result.image = self.image.filter(ImageFilter.GaussianBlur(radius))
        result.draw = ImageDraw.Draw(result.image)
        return result

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        self.image.save(path, format="PNG", optimize=False)


def sheet(frames: list[Canvas], columns: int, cell_width: int, cell_height: int) -> Canvas:
    rows = (len(frames) + columns - 1) // columns
    result = Canvas(columns * cell_width, rows * cell_height)
    for index, frame in enumerate(frames):
        result.paste(frame, (index % columns) * cell_width, (index // columns) * cell_height)
    return result
