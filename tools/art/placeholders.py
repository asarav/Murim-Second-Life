"""Curated CC0 placeholder icons for the planned inventory and cultivation UI.

These icons are not final art and are not wired into a panel yet. Each one is
cut from a selected third-party source under assets/third_party, snapped to the
Ink and Ember palette with binary alpha, and optionally given the project's
1 px ink outline. Licence, author and source hashes are recorded in the
manifest.
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image

from .canvas import Canvas
from .strips import _palette, snap

PROJECT_ROOT = Path(__file__).resolve().parents[2]
SOURCE_ROOT = PROJECT_ROOT / "assets" / "third_party"

PACKS = {
    "idylwild": {
        "name": "Idylwild's Inventory and Idylwild's Arcanum",
        "author": "Idylwild",
        "licence": "CC0 1.0",
        "source_url": "https://opengameart.org/content/idylwilds-inventory",
    },
    "chequered_ink": {
        "name": "16px Inventory Icons",
        "author": "Daniel / Chequered Ink",
        "licence": "CC0 1.0",
        "source_url": "https://chequered.ink/16px-inventory-icons",
    },
    "pixel_archer": {
        "name": "Chinese Icons",
        "author": "Pixel Archer",
        "licence": "CC0 1.0",
        "source_url": "https://opengameart.org/content/chinese-icons",
    },
}

# output name: (pack, source file, options, intended placeholder role)
ICONS = {
    "item_skill_book": ("idylwild", "inventory_book.png", {}, "skill book item"),
    "item_cultivation_book": ("idylwild", "arcanum_grimoire_open.png", {},
                              "cultivation manual item"),
    "item_external_arts_book": ("idylwild", "arcanum_scroll_bound_1.png", {},
                                "external-arts book item"),
    "item_elixir": ("idylwild", "arcanum_potion_full_1.png", {}, "elixir item"),
    "item_potion": ("idylwild", "arcanum_potion_bottle_2.png", {}, "potion item"),
    "item_alchemy_mortar": ("idylwild", "arcanum_mortar_and_pestle.png", {},
                            "alchemy material or tool"),
    "item_alchemy_herb": ("idylwild", "inventory_herb.png", {}, "alchemy herb"),
    "item_alchemy_root": ("idylwild", "arcanum_mandrake_root.png", {},
                          "alchemy root"),
    "item_alchemy_mushroom": ("idylwild", "inventory_mushroom.png", {},
                              "alchemy mushroom"),
    "item_building_ingot": ("idylwild", "inventory_iron_ingot.png", {},
                            "building material ingot"),
    "item_building_ore": ("idylwild", "inventory_iron_ore.png", {},
                          "building material ore"),
    "item_building_log": ("idylwild", "inventory_log.png", {},
                          "building material log"),
    "item_clothing_silk": ("idylwild", "inventory_silk.png", {}, "clothing silk"),
    "item_clothing_cloth": ("idylwild", "inventory_cloth.png", {},
                            "clothing cloth"),
    "item_consumable_bread": ("idylwild", "inventory_bread.png", {},
                              "consumable food"),
    "item_consumable_apple": ("idylwild", "inventory_apple.png", {},
                              "consumable food"),
    "item_quest_key": ("idylwild", "inventory_gold_key.png", {}, "quest item key"),
    "item_quest_note": ("idylwild", "inventory_parchment.png", {},
                        "quest item note"),
    "status_guard": ("chequered_ink", "guard.png", {}, "guard status effect"),
    "status_poison": ("chequered_ink", "poison.png", {}, "poison status effect"),
    "status_bleed": ("chequered_ink", "bleed.png", {}, "bleed status effect"),
    "status_stagger": ("chequered_ink", "stagger.png", {},
                       "stagger status effect"),
    "symbol_coin": ("pixel_archer", "chinese_icons.png",
                    {"cell": (0, 0), "outline": True}, "cash coin symbol"),
    "symbol_gem": ("pixel_archer", "chinese_icons.png",
                   {"cell": (1, 0), "outline": True}, "gem symbol"),
    "symbol_sycee": ("pixel_archer", "chinese_icons.png",
                     {"cell": (0, 1), "outline": True}, "silver ingot symbol"),
    "symbol_blossom": ("pixel_archer", "chinese_icons.png",
                       {"cell": (1, 1), "outline": True}, "plum blossom symbol"),
    "symbol_yin_yang": ("pixel_archer", "chinese_icons.png",
                        {"cell": (1, 2), "outline": True}, "yin-yang symbol"),
    "symbol_scroll": ("pixel_archer", "chinese_icons.png",
                      {"cell": (2, 2), "outline": True}, "scroll symbol"),
}


def _prepare(path: Path, options: dict) -> Canvas:
    image = Image.open(path).convert("RGBA")
    cell = options.get("cell")
    if cell is not None:
        column, row = cell
        image = image.crop((column * 16, row * 16, (column + 1) * 16, (row + 1) * 16))
    snapped = snap(image, _palette())
    if not options.get("outline"):
        return Canvas.from_image(snapped)
    canvas = Canvas(snapped.width + 2, snapped.height + 2)
    canvas.image.alpha_composite(snapped, (1, 1))
    canvas.outline("ink")
    return canvas


def build() -> list[dict]:
    """Return the curated placeholder icons in stable name order."""
    records = []
    for name in sorted(ICONS):
        pack, filename, options, role = ICONS[name]
        source = SOURCE_ROOT / pack / filename
        if not source.is_file():
            raise FileNotFoundError(f"Missing third-party icon source: {source}")
        info = PACKS[pack]
        records.append({
            "name": name,
            "canvas": _prepare(source, options),
            "author": info["author"],
            "licence": info["licence"],
            "source_url": info["source_url"],
            "source": f"third_party/{pack}/{filename}",
            "role": role,
            "note": f"CC0 placeholder for {role}; not final art",
        })
    return records
