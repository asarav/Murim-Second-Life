"""Painted bust portraits cut from AI-drawn references.

Each cast member has one drawn bust in `assets/reference/portrait_<id>.png`.
The bust is cropped around the head, resized to the size the dialogue uses,
lifted a little and snapped to the project palette, so the portrait sits in the
same light and the same colour family as the drawn world.

The character is drawn in Korean manhwa murim style: crisp ink line art,
ink-wash cel shading, sharp angular faces, Chinese hanfu costume. The prompts
that made each reference are recorded in `assets/reference/PORTRAIT_PROMPTS.md`.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageEnhance

from .canvas import Canvas
from .strips import _palette, snap

# The dialogue shows a 128 px plate, so the drawn bust is cut to 128.
PORTRAIT_SIZE = 128
REF = Path("assets/reference")

# Share of the source kept. The model frames head and shoulders, so a square
# crop around the middle drops the empty corners and keeps the face large.
CROP = 0.74
# Framing is high in these references; bias the crop up to keep the whole hair.
HEAD_BIAS = 0.05


def reference(character_id: str) -> Path:
    return REF / f"portrait_{character_id}.png"


def has_reference(character_id: str) -> bool:
    return reference(character_id).is_file()


def build(character_id: str) -> Canvas:
    """Crop, size and palette-snap one drawn bust."""
    image = Image.open(reference(character_id)).convert("RGBA")
    side = int(min(image.size) * CROP)
    left = (image.width - side) // 2
    top = max(0, int((image.height - side) * 0.5 - image.height * HEAD_BIAS))
    image = image.crop((left, top, left + side, top + side))
    image = image.resize((PORTRAIT_SIZE, PORTRAIT_SIZE), Image.LANCZOS)
    # A heavy palette snap flattens the manhwa shading; a small contrast lift
    # keeps the cheekbones and the collar readable at dialogue size.
    image = ImageEnhance.Contrast(image).enhance(1.08)
    return Canvas.from_image(snap(image, _palette()))
