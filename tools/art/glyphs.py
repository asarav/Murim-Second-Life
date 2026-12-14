"""Real Chinese characters drawn from vendored OFL subset fonts.

The image model never draws text: every glyph here comes from a licensed
font, is thresholded to hard pixels, and is placed deterministically. The
subset contains only the characters the slice needs, which keeps the fonts
small and makes an accidental nonsense glyph impossible.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

from .canvas import Canvas

ROOT = Path(__file__).resolve().parents[2]
FONT_DIR = ROOT / "assets" / "fonts"
FAMILIES = {
    "brush": "MaShanZheng-Subset.ttf",
    "serif": "ZCOOLXiaoWei-Subset.ttf",
}
_cache: dict[tuple[str, int], ImageFont.FreeTypeFont] = {}


def _font(family: str, size: int) -> ImageFont.FreeTypeFont:
    key = (family, size)
    if key not in _cache:
        _cache[key] = ImageFont.truetype(str(FONT_DIR / FAMILIES[family]), size)
    return _cache[key]


def draw(c: Canvas, text: str, x: int, y: int, size: int, color: str,
         family: str = "serif", outline: str | None = None) -> tuple[int, int]:
    """Draw ``text`` at 1:1 pixel scale. Returns the inked width and height."""
    font = _font(family, size)
    left, top, right, bottom = font.getbbox(text)
    pad = 2
    width = max(1, right - left + pad * 2)
    height = max(1, bottom - top + pad * 2)
    mask = Image.new("L", (width, height), 0)
    ImageDraw.Draw(mask).text((pad - left, pad - top), text, font=font, fill=255)
    pixels = mask.load()
    for py in range(height):
        for px in range(width):
            if pixels[px, py] < 90:
                continue
            if outline is not None:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    c.px(x + px + dx, y + py + dy, outline)
    for py in range(height):
        for px in range(width):
            if pixels[px, py] >= 90:
                c.px(x + px, y + py, color)
    return width, height
