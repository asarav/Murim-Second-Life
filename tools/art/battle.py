"""Full-size battle sheets built from each character's field chibi baseline.

Each combatant sheet is one row of forty 128x192 cells:

    idle 0-3 | windup 4-9 | strike 10-19 | guard 20-23 | hurt 24-27
    | victory 28-31 | defeat 32-39

Every pose starts from the same side-view chibi art that the field sheet uses:
the four idle keys, the character's clean side attack keys, and the same idle
keys for the sheathed victory pose. Whole-body transforms (squash, lean, shear
and offsets) and a progressive grounded topple expand those baseline keys into
the full sequence, so proportions, face, costume and palette never switch to a
separate drawing. The player's side attack keys are sliced from the existing
chibi strip; the bandit uses his four drawn side attack keys. Every side key is
normalized to the left-facing baseline (raw attack keys that face right are
mirrored), so attack, guard, hurt, victory and defeat share the idle facing.
"""

from __future__ import annotations

from pathlib import Path
import hashlib

from PIL import Image

from .canvas import Canvas
from .strips import _palette, snap

REF = Path("assets/reference")
CELL_W, CELL_H = 128, 192
POSES = (("idle", 4), ("windup", 6), ("strike", 10), ("guard", 4),
         ("hurt", 4), ("victory", 4), ("defeat", 8))
TOTAL = sum(count for _, count in POSES)
LEGACY_POSES = ("idle", "windup", "strike", "hurt", "guard", "victory")
CONTINUITY = {
    "player": {"weapon": "jian", "display_name": "Disciple's Jian",
               "sheathed": ["idle", "victory"],
               "drawn": ["windup", "strike", "guard", "hurt", "defeat"]},
    "bandit": {"weapon": "dao", "display_name": "Bandit's Dao",
               "sheathed": ["idle", "victory"],
               "drawn": ["windup", "strike", "guard", "hurt", "defeat"]},
    "wild_boar": {"weapon": "tusks", "display_name": "Bristleback Tusks",
                  "sheathed": ["idle", "victory"],
                  "drawn": ["windup", "strike", "guard", "hurt", "defeat"]},
    "wild_serpent": {"weapon": "fangs", "display_name": "Venom Fangs",
                     "sheathed": ["idle", "victory"],
                     "drawn": ["windup", "strike", "guard", "hurt", "defeat"]},
}
# The player has one clean side-view chibi strip; the bandit has four drawn
# side cells. Both sets share the field idle_side baseline.
ATTACK_STRIP = {"player": "player_attack_strip.jpg"}
# Facing of each strip panel, from visual review of the source art. Side art
# is normalized to face left before it reaches the sheet.
STRIP_FACING = {"player": ("left", "left", "left", "left")}

# Strip slicing keeps the palette-snapped art but can leave enclosed backdrop
# wedges between limbs. These are warm paper tones below the waist.
_PLAYER_WEDGE_MIN = 96


def continuity(character_id: str) -> dict:
    """Canonical weapon and sheath state contract for a battle sheet."""
    return {key: list(value) if isinstance(value, list) else value
            for key, value in CONTINUITY[character_id].items()}


def baseline_sources(character_id: str) -> list[str]:
    """Reference cells that define the character's battle baseline."""
    names = [f"{character_id}_chibi_idle_side_{index}.png" for index in range(1, 5)]
    if character_id in ATTACK_STRIP:
        names.append(ATTACK_STRIP[character_id])
    else:
        names += [f"{character_id}_chibi_attack_{index}.png" for index in range(1, 5)]
    return names


def baseline(character_id: str) -> dict:
    """Manifest provenance for the baseline cells used by the battle sheet."""
    sources = []
    for name in baseline_sources(character_id):
        path = REF / name
        sources.append({
            "source": f"assets/reference/{name}",
            "sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
        })
    return {"basis": "field_side_chibi", "sources": sources}


def facing_contract(character_id: str) -> dict:
    """Declared facing for the battle sheet and its in-game stage mirror."""
    from . import chibi

    if character_id in ATTACK_STRIP:
        sources = list(STRIP_FACING.get(character_id, ()))
    else:
        sources = [facing for facing in chibi.ATTACK_KEY_FACING.get(character_id, ())
                   if facing in ("left", "right")]
    return {
        "baseline": chibi.SIDE_FACING,
        "attack_sources": sources,
        "normalized": chibi.SIDE_FACING,
        "stage_mirror": character_id == "player",
    }


def has_ref(character_id: str) -> bool:
    return all((REF / name).exists() for name in baseline_sources(character_id))


def _clean(image: Image.Image) -> Image.Image:
    """Drop neighbour debris and keep the figure, then snap to the palette."""
    from . import chibi

    cleaned, _debris = chibi._largest_component(image.convert("RGBA"))
    if cleaned.getbbox() is not None:
        image = cleaned
    return snap(image, _palette())


def _attack_keys(character_id: str) -> list[Image.Image]:
    """Drawn side-view attack keys normalized to the left baseline, cleaned."""
    from . import chibi, strips

    if character_id in ATTACK_STRIP:
        cells = strips.slice_cells(REF / ATTACK_STRIP[character_id], 4,
                                   (CELL_W, CELL_H), 170, ground=192)
        facings = STRIP_FACING.get(character_id, ())
        trimmed = []
        for index, cell in enumerate(cells):
            cell = cell.convert("RGBA")
            facing = facings[index] if index < len(facings) else chibi.SIDE_FACING
            cell = chibi.face_left(cell, facing)
            pixels = cell.load()
            for y in range(_PLAYER_WEDGE_MIN, CELL_H):
                for x in range(CELL_W):
                    red, green, blue, alpha = pixels[x, y]
                    if (alpha and red > 215 and green > 205 and blue > 165
                            and abs(red - green) < 18 and 10 <= green - blue <= 40):
                        pixels[x, y] = (0, 0, 0, 0)
            # The strip carries a pale floor line along the bottom edge. Drop
            # long neutral runs there, but keep short shoe-sole highlights.
            for y in range(178, CELL_H):
                run = 0
                for x in range(CELL_W + 1):
                    neutral = False
                    if x < CELL_W:
                        red, green, blue, alpha = pixels[x, y]
                        neutral = (alpha > 0 and max(red, green, blue)
                                   - min(red, green, blue) <= 35
                                   and (red + green + blue) / 3.0 >= 120)
                    if neutral:
                        run += 1
                    else:
                        if run >= 8:
                            for edge in range(x - run, x):
                                pixels[edge, y] = (0, 0, 0, 0)
                        run = 0
            trimmed.append(_clean(cell))
        return trimmed
    raw = chibi.keys(character_id, "attack", 4)
    facings = chibi.ATTACK_KEY_FACING.get(character_id, ())
    keys: list[Image.Image] = []
    for index, cell in enumerate(raw):
        facing = facings[index] if index < len(facings) else "unused"
        if facing not in ("left", "right"):
            continue
        cell = chibi.face_left(cell.convert("RGBA"), facing)
        keys.append(_clean(cell))
    return keys


def _idle(character_id: str) -> list[Image.Image]:
    from . import chibi

    cells = chibi.keys(character_id, "idle_side", 4)
    if len(cells) == 4:
        return [cell.convert("RGBA") for cell in cells]
    return [Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0)) for _ in range(4)]


def _pose(cell: Image.Image, **ops) -> Image.Image:
    """Whole-body palette-snapped pose variant anchored at the feet."""
    from . import chibi

    return chibi._variant(cell, **ops)


def _attack_poses(character_id: str, keys: list[Image.Image]
                  ) -> tuple[list[Image.Image], list[Image.Image]]:
    """Windup and strike beats built from the four drawn side attack keys."""
    if character_id == "player":
        ready, raised, slash, follow = keys
    else:
        ready, raised, slash, follow = keys[1], keys[2], keys[3], keys[0]
    windup = [
        _pose(ready, dx=1, dy=1, sx=1.0, sy=0.99),
        _pose(raised, dx=1, dy=1, sx=1.01, sy=1.0),
        _pose(raised, dx=2, dy=1, sx=1.01, sy=1.0, lean=0.8),
        _pose(raised, dx=3, dy=1, sx=1.02, sy=1.0, lean=1.2),
        _pose(raised, dx=2, dy=0, sx=1.01, sy=1.01, shear=-0.8),
        _pose(raised, dx=1, dy=0, sx=1.0, sy=1.0, lean=-0.6),
    ]
    strike = [
        raised,
        _pose(raised, dx=-1, dy=0, sx=0.985, sy=1.02, lean=-1.5),
        _pose(slash, dx=-1, dy=1, sx=1.02, sy=0.975),
        _pose(slash, dx=-2, dy=1, sx=1.03, sy=0.955, shear=-1.0),
        _pose(slash, dx=-3, dy=2, sx=1.04, sy=0.94, shear=-1.5),
        _pose(follow, dx=-1, dy=1, sx=1.025, sy=0.96),
        _pose(follow, dx=-2, dy=2, sx=1.04, sy=0.94, shear=-1.0),
        _pose(ready, dx=-1, dy=1, sx=1.015, sy=0.975),
        ready,
        _pose(ready, dx=1, dy=0, sx=0.99, sy=1.01),
    ]
    return windup, strike


def _guard(hurt_base: Image.Image) -> list[Image.Image]:
    """Four brace beats held in the same side-view baseline."""
    return [
        _pose(hurt_base, dx=-1, dy=1, sx=1.02, sy=0.965, shear=-1.0),
        _pose(hurt_base, dx=-2, dy=1, sx=1.035, sy=0.945, shear=-1.5, lean=-0.8),
        _pose(hurt_base, dx=-2, dy=2, sx=1.04, sy=0.935, shear=-1.0, lean=-1.2),
        _pose(hurt_base, dx=-1, dy=1, sx=1.02, sy=0.965, shear=-0.5),
    ]


def _hurt(hurt_base: Image.Image) -> list[Image.Image]:
    """Four recoil beats knocked back from the same side-view baseline."""
    return [
        _pose(hurt_base, dx=4, dy=1, sx=1.03, sy=0.95, shear=1.5, lean=1.5),
        _pose(hurt_base, dx=7, dy=2, sx=0.97, sy=0.94, shear=2.5, lean=2.5),
        _pose(hurt_base, dx=5, dy=1, sx=1.005, sy=0.975, shear=1.0, lean=1.0),
        _pose(hurt_base, dx=1, dy=0, sx=1.0, sy=1.0),
    ]


def _victory(idle_side: list[Image.Image]) -> list[Image.Image]:
    """Four sheathed victory beats from the same side idle keys."""
    return [
        idle_side[0],
        _pose(idle_side[0], dx=0, dy=-1, sx=0.985, sy=1.025, lean=-0.8),
        _pose(idle_side[1], dx=0, dy=-2, sx=0.98, sy=1.035, lean=-1.2),
        _pose(idle_side[0], dx=0, dy=-1, sx=0.995, sy=1.012),
    ]


def _defeat(hurt_base: Image.Image) -> list[Image.Image]:
    """Eight drawn knockdown beats: hit, stagger, knees, buckle, fall, rest.

    Each beat is a distinct grounded pose built from the same side-view
    baseline with squash, shear, lean and horizontal shift. The figure folds
    and drops onto the ground instead of rotating one hurt frame.
    """
    return [
        _pose(hurt_base, dx=2, dy=0, sx=1.02, sy=0.97, shear=1.5, lean=1.5),
        _pose(hurt_base, dx=4, dy=0, sx=1.05, sy=0.90, shear=2.5, lean=2.5),
        _pose(hurt_base, dx=5, dy=0, sx=1.10, sy=0.78, shear=3.0, lean=3.0),
        _pose(hurt_base, dx=6, dy=0, sx=1.16, sy=0.62, shear=3.5, lean=3.5),
        _pose(hurt_base, dx=7, dy=0, sx=1.22, sy=0.46, shear=4.0, lean=4.0),
        _pose(hurt_base, dx=8, dy=0, sx=1.28, sy=0.34, shear=4.5, lean=4.5),
        _pose(hurt_base, dx=9, dy=0, sx=1.32, sy=0.26, shear=5.0, lean=5.0),
        _pose(hurt_base, dx=9, dy=0, sx=1.34, sy=0.22, shear=5.0, lean=5.0),
    ]


def build(character_id: str) -> Canvas:
    idle_side = _idle(character_id)
    keys = _attack_keys(character_id)
    if len(keys) == 4:
        windup, strike = _attack_poses(character_id, keys)
        ready = keys[0] if character_id == "player" else keys[1]
        guard = _guard(ready)
        hurt = _hurt(ready)
        victory = _victory(idle_side)
        defeat = _defeat(ready)
    else:
        windup, strike, guard, hurt, victory, defeat = [], [], [], [], [], []
    groups = {
        "idle": idle_side,
        "windup": windup,
        "strike": strike,
        "guard": guard,
        "hurt": hurt,
        "victory": victory,
        "defeat": defeat,
    }
    sheet = Canvas(CELL_W * TOTAL, CELL_H)
    column = 0
    for pose, count in POSES:
        cells = groups[pose]
        if not cells:
            cells = idle_side
        for index in range(count):
            cell = cells[min(index, len(cells) - 1)]
            sheet.paste(Canvas.from_image(cell), column * CELL_W, 0)
            column += 1
    return sheet
