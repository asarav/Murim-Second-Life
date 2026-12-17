"""Prepare AI-drawn reference images for the cast, props and icons.

This helper is used once when a generated reference arrives, not during the
normal `tools.art.hub` build. It turns a full-size generated character drawing
into the 128x192 cast cell the chibi pipeline expects, keys its flat backdrop,
snaps it to the project palette, and derives the idle, walk, settle, turn and
hurt key cells from that same drawn cell so a new NPC animates with the
established forty-column contract.

Usage:
    python -m tools.art.refgen cell <src> <out.png>
    python -m tools.art.refgen npc <character_id>
    python -m tools.art.refgen portrait <src> <out.png>
    python -m tools.art.refgen raw <src> <out.png>
    python -m tools.art.refgen battle <character_id>

`npc` expects `<id>_chibi_front.png`, `_side.png` and `_back.png` to already
exist in `assets/reference/` and writes the derived key cells beside them.
"""

from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image

from . import chibi
from .characters_hd import CELL_H, CELL_W
from .props import _key
from .strips import _palette, snap

REF = Path("assets/reference")
VIEWS = ("front", "side", "back")


def _hard_alpha(image: Image.Image) -> Image.Image:
    alpha = image.getchannel("A").point(lambda value: 255 if value > 96 else 0)
    image.putalpha(alpha)
    return image


def prepare_cell(src: str | Path, out: str | Path, max_h: int = 180,
                 max_w: int = 116) -> Path:
    """Key, crop, snap and place one drawn figure on the 128x192 baseline."""
    image = _key(Image.open(src).convert("RGBA"))
    box = image.getbbox()
    if box is None:
        raise ValueError(f"{src} has no figure")
    image = image.crop(box)
    scale = min(max_w / image.width, max_h / image.height)
    size = (max(1, round(image.width * scale)), max(1, round(image.height * scale)))
    image = _hard_alpha(snap(image.resize(size, Image.LANCZOS), _palette()))
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    cell.alpha_composite(image, ((CELL_W - image.width) // 2, CELL_H - 2 - image.height))
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    cell.save(out)
    return Path(out)


def prepare_portrait(src: str | Path, out: str | Path) -> Path:
    """Save a square drawn bust reference the portrait cutter can crop."""
    image = Image.open(src).convert("RGB")
    if image.width != image.height:
        side = min(image.size)
        left = (image.width - side) // 2
        top = (image.height - side) // 2
        image = image.crop((left, top, left + side, top + side))
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    image.save(out)
    return Path(out)


def prepare_raw(src: str | Path, out: str | Path) -> Path:
    """Copy one generated PNG reference into assets/reference."""
    image = Image.open(src).convert("RGBA")
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    image.save(out)
    return Path(out)


def _variant(cell: Image.Image, **ops) -> Image.Image:
    return chibi._variant(cell, **ops)


def _key_cells(cell: Image.Image) -> list[Image.Image]:
    return [
        cell.copy(),
        _variant(cell, sx=1.012, sy=0.985, dy=1, lean=0.5),
        _variant(cell, sx=0.99, sy=1.012, dy=-1, lean=-0.4),
        _variant(cell, sx=1.006, sy=0.992, dx=1),
    ]


def _walk_cells(cell: Image.Image) -> list[Image.Image]:
    return [
        _variant(cell, sx=1.01, sy=1.0, dx=-2, dy=-1),
        _variant(cell, sx=1.0, sy=1.02, dy=-2, lean=-1.2),
        _variant(cell, sx=1.01, sy=1.0, dx=2, dy=-1),
        _variant(cell, sx=1.0, sy=1.02, dy=-2, lean=1.2),
    ]


def _drop_ground_shadow(image: Image.Image) -> Image.Image:
    """Remove the neutral grey ground shadow the image model paints under a
    beast, so the battle sheet keeps only the drawn figure."""
    out = image.convert("RGBA")
    pixels = out.load()
    for y in range(out.height):
        for x in range(out.width):
            red, green, blue, alpha = pixels[x, y]
            if alpha == 0:
                continue
            spread = max(red, green, blue) - min(red, green, blue)
            average = (red + green + blue) / 3.0
            if spread <= 18 and 118 <= average <= 218:
                pixels[x, y] = (0, 0, 0, 0)
    return out


def _prepare_battle_cell(src: Path) -> Image.Image:
    """Key, drop the ground shadow, fit and snap one drawn beast cell."""
    image = _drop_ground_shadow(_key(Image.open(src).convert("RGBA")))
    box = image.getbbox()
    if box is None:
        raise ValueError(f"{src} has no figure")
    image = image.crop(box)
    scale = min(116 / image.width, 180 / image.height)
    size = (max(1, round(image.width * scale)), max(1, round(image.height * scale)))
    image = _hard_alpha(snap(image.resize(size, Image.LANCZOS), _palette()))
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    cell.alpha_composite(image, ((CELL_W - image.width) // 2, CELL_H - 2 - image.height))
    return cell


def derive_battle_keys(character_id: str) -> list[Path]:
    """Write the side idle and attack keys for a drawn beast battle sheet.

    Expects `{id}_battle_idle_raw.jpg` and `{id}_battle_attack_raw.jpg` in
    assets/reference. The drawn idle cell becomes the side baseline and the
    drawn attack cell becomes the strike key; whole-body variants fill the
    four-key sets that tools/art/battle.py expands into the full pose row.
    """
    written: list[Path] = []
    idle = _prepare_battle_cell(REF / f"{character_id}_battle_idle_raw.jpg")
    attack = _prepare_battle_cell(REF / f"{character_id}_battle_attack_raw.jpg")
    idle.save(REF / f"{character_id}_chibi_side.png")
    written.append(REF / f"{character_id}_chibi_side.png")
    idle_keys = (
        idle,
        _variant(idle, sx=1.012, sy=0.985, dy=1, lean=0.5),
        _variant(idle, sx=0.99, sy=1.012, dy=-1, lean=-0.4),
        _variant(idle, sx=1.006, sy=0.992, dx=1),
    )
    for index, frame in enumerate(idle_keys, start=1):
        path = REF / f"{character_id}_chibi_idle_side_{index}.png"
        _hard_alpha(frame).save(path)
        written.append(path)
    attack_keys = (
        attack,
        _variant(attack, sx=1.01, sy=1.0, dy=-1, lean=-1.5),
        _variant(attack, sx=1.03, sy=0.97, dx=-2, shear=-1.0, lean=-3.0),
        _variant(attack, sx=1.04, sy=0.94, dx=-3, dy=1, shear=-1.5, lean=-1.0),
    )
    for index, frame in enumerate(attack_keys, start=1):
        path = REF / f"{character_id}_chibi_attack_{index}.png"
        _hard_alpha(frame).save(path)
        written.append(path)
    return written


def derive_npc_keys(character_id: str) -> list[Path]:
    """Write idle, walk, settle, quarter and hurt cells from the drawn views."""
    written: list[Path] = []
    bases = {view: Image.open(REF / f"{character_id}_chibi_{view}.png").convert("RGBA")
             for view in VIEWS}
    for view, base in bases.items():
        prefix = "" if view == "front" else "_" + view
        for index, frame in enumerate(_key_cells(base), start=1):
            path = REF / f"{character_id}_chibi_idle{prefix}_{index}.png"
            _hard_alpha(frame).save(path)
            written.append(path)
    for view, base in bases.items():
        prefix = "" if view == "side" else "_" + view
        for index, frame in enumerate(_walk_cells(base), start=1):
            path = REF / f"{character_id}_chibi_walk{prefix}_{index}.png"
            _hard_alpha(frame).save(path)
            written.append(path)
    for view, base in bases.items():
        path = REF / f"{character_id}_chibi_settle_{view}_1.png"
        _hard_alpha(_variant(base, sx=1.03, sy=0.95, dy=1, lean=0.8, shear=1.5)).save(path)
        written.append(path)
    for view, base in bases.items():
        for index, frame in enumerate((
            _variant(base, sx=0.98, sy=0.99, dx=1, shear=1.0),
            _variant(base, sx=0.96, sy=0.995, dx=2, shear=0.5),
        ), start=1):
            path = REF / f"{character_id}_chibi_quarter_{view}_{index}.png"
            _hard_alpha(frame).save(path)
            written.append(path)
    front = bases["front"]
    for index, frame in enumerate((
        chibi._snap_image(chibi._tint(chibi._shift(front, -3, 0), (255, 92, 80), 0.22)),
        chibi._snap_image(chibi._tint(chibi._shift(front, -1, 0), (255, 92, 80), 0.10)),
    ), start=1):
        frame = _hard_alpha(frame)
        path = REF / f"{character_id}_chibi_hurt_{index}.png"
        frame.save(path)
        written.append(path)
    return written


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print(__doc__)
        return 1
    command = argv[1]
    if command == "cell" and len(argv) == 4:
        print(prepare_cell(argv[2], argv[3]))
    elif command == "npc" and len(argv) == 3:
        for path in derive_npc_keys(argv[2]):
            print(path)
    elif command == "battle" and len(argv) == 3:
        for path in derive_battle_keys(argv[2]):
            print(path)
    elif command == "portrait" and len(argv) == 4:
        print(prepare_portrait(argv[2], argv[3]))
    elif command == "raw" and len(argv) == 4:
        print(prepare_raw(argv[2], argv[3]))
    else:
        print(__doc__)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
