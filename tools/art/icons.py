"""Item icons and emblems cut from AI-drawn references and snapped to the palette.

Each icon has one drawn reference in `assets/reference/icon_<name>.png` on a
flat light backdrop. The backdrop is keyed off, the figure is cropped, scaled
to the icon cell, snapped to the project palette and centred. Item icons fill a
32x32 cell; emblems and symbols fill a 24x24 cell.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

from .canvas import Canvas
from .props import _key
from .strips import _palette, snap

REF = Path("assets/reference")
ITEM_SIZE = 32
SYMBOL_SIZE = 24

# output name -> (drawn reference file, cell size)
ICONS = {
    "item_healing_pill": ("icon_item_healing_pill.png", ITEM_SIZE),
    "item_herb": ("icon_item_herb.png", ITEM_SIZE),
    "item_ore": ("icon_item_ore.png", ITEM_SIZE),
    "item_qi_pill": ("icon_item_qi_pill.png", ITEM_SIZE),
    "item_antidote": ("icon_item_antidote.png", ITEM_SIZE),
    "item_iron_staff": ("icon_item_iron_staff.png", ITEM_SIZE),
    "item_alchemy_notes": ("icon_item_alchemy_notes.png", ITEM_SIZE),
    "item_ember_breath_manual": ("icon_item_ember_breath_manual.png", ITEM_SIZE),
    "item_iron_staff_manual": ("icon_item_iron_staff_manual.png", ITEM_SIZE),
    "item_venom_palm_manual": ("icon_item_venom_palm_manual.png", ITEM_SIZE),
    "icon_method_normal": ("icon_method_normal.png", SYMBOL_SIZE),
    "icon_method_demonic": ("icon_method_demonic.png", SYMBOL_SIZE),
    "icon_method_origin": ("icon_method_origin.png", SYMBOL_SIZE),
    "icon_style_fist": ("icon_style_fist.png", SYMBOL_SIZE),
    "icon_style_staff": ("icon_style_staff.png", SYMBOL_SIZE),
    "symbol_meridian": ("icon_symbol_meridian.png", SYMBOL_SIZE),
    "symbol_fusion": ("icon_symbol_fusion.png", SYMBOL_SIZE),
    "symbol_forge": ("icon_symbol_forge.png", SYMBOL_SIZE),
    "symbol_alchemy": ("icon_symbol_alchemy.png", SYMBOL_SIZE),
}


def has_reference(name: str) -> bool:
    if name not in ICONS:
        return False
    return (REF / ICONS[name][0]).is_file()


def build(name: str) -> Canvas:
    """Key, crop, fit and palette-snap one drawn icon into its cell."""
    source, size = ICONS[name]
    image = _key(Image.open(REF / source).convert("RGBA"))
    box = image.getbbox()
    if box is None:
        raise ValueError(f"{source} has no icon")
    image = image.crop(box)
    usable = max(1, size - 2)
    scale = min(usable / image.width, usable / image.height)
    resized = image.resize((max(1, round(image.width * scale)),
                            max(1, round(image.height * scale))), Image.LANCZOS)
    part = snap(resized, _palette())
    canvas = Canvas(size, size)
    canvas.paste(Canvas.from_image(part),
                 (size - part.width) // 2, (size - part.height) // 2)
    return canvas
