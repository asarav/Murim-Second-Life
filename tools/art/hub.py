"""Build every generated asset, verify drift, and preview the set."""

from __future__ import annotations

import hashlib
import io
import json
import random
import shutil
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw

from . import audio, backdrops, characters, characters_hd, fx, ground, palette, props, scenery, ui
from .canvas import Canvas

GENERATED_BY = "tools/art"
PROJECT_ROOT = Path(__file__).resolve().parents[2]
CHARACTERS = ("player", "seo", "bandit", "innkeeper")
PROP_NAMES = ("crate", "barrel", "lantern_post", "bench", "banner", "sack", "firewood",
              "dummy", "target", "stall", "pot", "stone_lantern", "scroll",
              "flowers", "stool", "table", "bucket", "hay",
              "signpost", "well", "house", "counter", "floor_rug",
              "decal_flowers", "decal_stones", "decal_petals")

def _entry(path: str, kind: str, width: int, height: int, generator: str,
           frames: int = 1, source: str = "generated", note: str = "",
           reference: str = "") -> dict:
    entry = {
        "path": path,
        "kind": kind,
        "width": width,
        "height": height,
        "frames": frames,
        "generator": generator,
        "palette_version": palette.PALETTE_VERSION,
        "source": source,
        "licence": "project-owned" if source == "generated" else "ai-generated",
    }
    if note:
        entry["note"] = note
    if source == "ai":
        plate = PROJECT_ROOT / "assets" / generator
        entry["provenance"] = {
            "source": "assets/" + generator,
            "sha256": hashlib.sha256(plate.read_bytes()).hexdigest(),
        }
    elif reference:
        strip = PROJECT_ROOT / "assets" / reference
        entry["provenance"] = {
            "source": "assets/" + reference,
            "sha256": hashlib.sha256(strip.read_bytes()).hexdigest(),
        }
    return entry


GENERATED_DIRS = ("characters", "portraits", "props", "ui", "fx", "backdrops",
                  "scenery", "audio")
RETIRED_DIRS = ("tiles",)
VENDORED = ("fonts",)


def build(root: Path) -> dict:
    assets = root / "assets"
    for name in GENERATED_DIRS + RETIRED_DIRS:
        shutil.rmtree(assets / name, ignore_errors=True)
    for name in ("manifest.json", "preview.png"):
        path = assets / name
        if path.exists():
            path.unlink()
    entries: list[dict] = []

    def save(canvas: Canvas, relative: str, kind: str, generator: str,
             frames: int = 1, source: str = "generated", note: str = "",
             reference: str = "") -> None:
        canvas.save(assets / relative)
        entries.append(_entry(relative, kind, canvas.width, canvas.height, generator,
                              frames, source, note, reference))

    for character_id in CHARACTERS:
        save(characters_hd.build_character(character_id), f"characters/{character_id}.png",
             "character", "characters_hd.py",
             characters_hd.COLUMNS * len(characters_hd.DIRECTIONS))
        for part, canvas in characters_hd.build_parts(character_id).items():
            save(canvas, f"characters/{character_id}_{part}.png", "character",
                 "characters_hd.py",
                 characters_hd.COLUMNS * len(characters_hd.DIRECTIONS))
        save(backdrops.portrait(character_id), f"portraits/{character_id}.png", "portrait",
             "backdrops.py")
    for character_id in ("player", "bandit"):
        save(characters_hd.build_battle(character_id), f"characters/{character_id}_battle.png",
             "character", "characters_hd.py", 6)
    shadow = characters_hd.build_shadow()
    save(shadow, "characters/shadow.png", "shadow", "characters_hd.py")

    for name in PROP_NAMES:
        reference = props.REFERENCE.get(name, "")
        save(props.build(name), f"props/{name}.png", "prop", "props.py",
             reference=reference,
             note="prop cut from an AI reference" if reference else "")
    save(ui.window(), "ui/window.png", "ui", "ui.py")
    for state in ("normal", "hover", "pressed", "disabled"):
        save(ui.button(state), f"ui/button_{state}.png", "ui", "ui.py")
    save(ui.bar_frame(), "ui/bar_frame.png", "ui", "ui.py")
    for tone in ("hp", "energy", "exp"):
        save(ui.bar_fill(tone=tone), f"ui/bar_{tone}.png", "ui", "ui.py")
    for kind in ("silver", "insight", "technique", "quest", "lock", "arrow", "heart"):
        save(ui.icon(kind), f"ui/icon_{kind}.png", "ui", "ui.py")
    save(ui.nameplate(), "ui/nameplate.png", "ui", "ui.py")
    save(ui.portrait_frame(), "ui/portrait_frame.png", "ui", "ui.py")
    save(ui.quest_badge(), "ui/quest_badge.png", "ui", "ui.py")
    save(ui.damage_plate(), "ui/damage_plate.png", "ui", "ui.py")
    save(ui.pip(), "ui/pip.png", "ui", "ui.py")
    save(ui.pip_active(), "ui/pip_active.png", "ui", "ui.py")
    save(ui.hud_scrim(), "ui/hud_scrim.png", "ui", "ui.py")
    save(ui.vignette(), "ui/vignette.png", "overlay", "ui.py")
    save(ui.light_shaft(), "fx/light_shaft.png", "fx", "ui.py")

    def sheet(frames: list[Canvas], columns: int) -> Canvas:
        cell_w, cell_h = frames[0].width, frames[0].height
        rows = (len(frames) + columns - 1) // columns
        result = Canvas(columns * cell_w, rows * cell_h)
        for index, frame in enumerate(frames):
            result.paste(frame, (index % columns) * cell_w, (index // columns) * cell_h)
        return result

    save(sheet(fx.spark_frames(), 6), "fx/spark.png", "fx", "fx.py", 6)
    save(sheet(fx.slash_frames(), 6), "fx/slash.png", "fx", "fx.py", 6)
    save(sheet(fx.slash_frames(flip=True), 6), "fx/slash_flip.png", "fx", "fx.py", 6)
    save(sheet(fx.dust_frames(), 6), "fx/dust.png", "fx", "fx.py", 6)
    save(sheet(fx.ember_frames(), 6), "fx/embers.png", "fx", "fx.py", 6)
    save(sheet(fx.petal_frames(), 3), "fx/petal.png", "fx", "fx.py", 3)
    save(sheet(fx.sparkle_frames(), 4), "fx/sparkle.png", "fx", "fx.py", 4)
    save(sheet(fx.footstep_frames(), 6), "fx/footstep.png", "fx", "fx.py", 6)
    save(fx.mote(), "fx/mote.png", "fx", "fx.py")
    save(scenery.sheet("ground"), "scenery/ground.png", "scenery", "scenery.py", 1,
         "generated", "tileable grass ground tile cut from an AI strip",
         "reference/scenery_ground.png")
    save(scenery.sheet("grass"), "scenery/grass.png", "scenery", "scenery.py", 4,
         "generated", "grass sway frames cut from an AI strip",
         "reference/scenery_grass.png")
    save(scenery.sheet("tree"), "scenery/tree.png", "scenery", "scenery.py", 3,
         "generated", "blossom tree sway frames cut from an AI strip",
         "reference/scenery_tree.png")
    save(scenery.sheet("water"), "scenery/water.png", "scenery", "scenery.py", 4,
         "generated", "water ripple frames cut from an AI strip",
         "reference/scenery_water.png")
    save(scenery.sheet("clouds"), "backdrops/clouds.png", "scenery", "scenery.py", 4,
         "generated", "cloud drift frames cut from an AI strip",
         "reference/scenery_clouds.png")
    save(fx.lily(), "fx/lily.png", "fx", "fx.py")
    save(fx.glow(), "fx/glow.png", "fx", "fx.py")
    save(fx.moon_pool(), "fx/moon_pool.png", "fx", "fx.py")

    save(scenery.plate("sky"), "backdrops/sky.png", "backdrop",
         "reference/scenery_sky.png", 1, "ai",
         "AI-generated dawn sky, palette-snapped by scenery.py")
    save(scenery.plate("hills"), "backdrops/hills.png", "backdrop", "scenery.py", 1,
         "generated", "pine ridge cut from an AI plate",
         "reference/scenery_hills.png")
    save(scenery.plate("mist"), "backdrops/mist.png", "backdrop", "scenery.py", 1,
         "generated", "haze band cut from an AI plate",
         "reference/scenery_mist.png")
    save(scenery.plate("battle"), "backdrops/battle.png", "backdrop", "scenery.py", 1,
         "generated", "dusk gatehouse cut from an AI plate",
         "reference/scenery_battle.png")
    save(backdrops.inn_wall(), "backdrops/inn_wall.png", "backdrop", "backdrops.py")
    save(backdrops.inn_floor(), "backdrops/inn_floor.png", "backdrop", "backdrops.py")
    save(backdrops.inn_ceiling(), "backdrops/inn_ceiling.png", "backdrop", "backdrops.py")
    village = json.loads((PROJECT_ROOT / "data" / "world" / "village.json").read_text(
        encoding="utf-8"))
    save(ground.village_ground(village), "backdrops/village_ground.png", "backdrop",
         "ground.py")
    save(ground.battle_ground(), "backdrops/battle_ground.png", "backdrop", "ground.py")
    save(backdrops.inn_wash(), "backdrops/inn_wash.png", "backdrop", "backdrops.py")
    save(scenery.plate("foreground"), "backdrops/foreground.png", "backdrop",
         "scenery.py", 1, "generated", "near branches cut from an AI plate",
         "reference/scenery_foreground.png")

    audio.build_all(assets / "audio")
    for wav in sorted((assets / "audio").glob("*.wav")):
        entries.append({
            "path": f"audio/{wav.name}", "kind": "audio", "width": 0, "height": 0,
            "frames": 1, "generator": "audio.py", "source": "generated",
            "licence": "project-owned", "palette_version": palette.PALETTE_VERSION,
        })

    for folder in VENDORED:
        for path in sorted((assets / folder).glob("*")):
            if path.suffix.lower() == ".import" or path.name.startswith("."):
                continue
            kind = "licence" if path.suffix.lower() in (".txt", ".md") else "font"
            if path.suffix.lower() == ".ttf":
                kind = "font"
            entries.append({
                "path": f"{folder}/{path.name}", "kind": kind, "width": 0, "height": 0,
                "frames": 1, "generator": "vendored", "source": "vendored",
                "licence": "SIL Open Font License 1.1", "palette_version": 0,
            })

    manifest = {"generator": GENERATED_BY, "entries": sorted(entries, key=lambda e: e["path"])}
    (assets / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n",
                                          encoding="utf-8")
    return manifest


def _image_bytes(image: Image.Image) -> bytes:
    buffer = io.BytesIO()
    image.save(buffer, format="PNG", optimize=False)
    return buffer.getvalue()


def _problems(root: Path, manifest: dict) -> list[str]:
    assets = root / "assets"
    problems: list[str] = []
    allowed = palette.allowed_colors()
    for entry in manifest["entries"]:
        path = assets / entry["path"]
        if not path.exists():
            problems.append(f"missing asset: {entry['path']}")
            continue
        if entry["kind"] in ("audio", "index", "font", "licence"):
            continue
        if entry["source"] == "ai":
            provenance = entry.get("provenance", {})
            source = root / provenance.get("source", "")
            if not provenance or not source.is_file():
                problems.append(f"{entry['path']}: missing AI provenance source")
            elif hashlib.sha256(source.read_bytes()).hexdigest() != provenance.get("sha256"):
                problems.append(f"{entry['path']}: AI provenance hash mismatch")
        try:
            with Image.open(path) as image:
                image.load()
                if image.size != (entry["width"], entry["height"]):
                    problems.append(
                        f"{entry['path']}: size {image.size} != {entry['width']}x{entry['height']}")
                if entry["source"] == "ai":
                    continue
                if image.mode != "RGBA":
                    continue
                pixels = image.getdata()
                off_palette = 0
                for red, green, blue, alpha in pixels:
                    if alpha == 0:
                        continue
                    if (red, green, blue) not in allowed:
                        off_palette += 1
                if off_palette:
                    problems.append(f"{entry['path']}: {off_palette} off-palette pixels")
                if entry["kind"] in ("character", "prop", "fx"):
                    alphas = {pixel[3] for pixel in pixels}
                    if alphas == {255}:
                        problems.append(f"{entry['path']}: sprite has no transparent pixels")
        except Exception as error:  # pragma: no cover - reported, not raised
            problems.append(f"{entry['path']}: cannot read image ({error})")
    return problems


def check(root: Path) -> list[str]:
    problems: list[str] = []
    assets = root / "assets"
    manifest_path = assets / "manifest.json"
    if not manifest_path.exists():
        return ["assets/manifest.json is missing; run `python tools/murim_dev.py assets`"]
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    problems.extend(_problems(root, manifest))
    with tempfile.TemporaryDirectory() as temp:
        temp_root = Path(temp)
        if (assets / "fonts").is_dir():
            shutil.copytree(assets / "fonts", temp_root / "assets" / "fonts")
        rebuilt = build(temp_root)
        if rebuilt != manifest:
            problems.append("assets/manifest.json does not match a fresh generation")
        for entry in manifest["entries"]:
            if entry["kind"] in ("audio", "font", "licence"):
                continue
            fresh = temp_root / "assets" / entry["path"]
            current = assets / entry["path"]
            if not current.exists() or not fresh.exists():
                continue
            if entry["kind"] == "index":
                if current.read_bytes() != fresh.read_bytes():
                    problems.append(f"drifted: {entry['path']}")
                continue
            with Image.open(current) as a, Image.open(fresh) as b:
                if _image_bytes(a.convert("RGBA")) != _image_bytes(b.convert("RGBA")):
                    problems.append(f"drifted: {entry['path']}")
        for wav in sorted((assets / "audio").glob("*.wav")):
            fresh = temp_root / "assets" / "audio" / wav.name
            if not fresh.exists() or wav.read_bytes() != fresh.read_bytes():
                problems.append(f"drifted: audio/{wav.name}")
    return problems


def _preview_image(path: Path, scale: float, smooth: bool) -> Image.Image:
    with Image.open(path) as image:
        canvas = image.convert("RGBA")
    if scale == 1.0:
        return canvas
    size = (max(1, round(canvas.width * scale)), max(1, round(canvas.height * scale)))
    return canvas.resize(size, Image.LANCZOS if smooth else Image.NEAREST)


def build_preview(root: Path) -> Path:
    """Labelled contact sheet: every generated image, grouped, at review scale."""
    assets = root / "assets"
    width, pad, label_h = 1800, 18, 15
    backdrop_paths = sorted((assets / "backdrops").glob("*.png"))
    groups: list[tuple[str, list[tuple[Path, float, bool]]]] = [
        ("CAST - 128x192 sheets at 2x (idle 4 / walk 6 / action 3 / turn 1 / settle 2)",
         [(assets / "characters" / f"{name}.png", 2.0, False) for name in CHARACTERS]
         + [(assets / "characters" / "shadow.png", 2.0, False)]),
        ("BATTLE POSES - 128x192 at 2x",
         [(assets / "characters" / f"{name}_battle.png", 2.0, False)
          for name in ("player", "bandit")]),
        ("PORTRAITS - 96x96 at 2x",
         [(assets / "portraits" / f"{name}.png", 2.0, False) for name in CHARACTERS]),
        ("PROPS - 2x",
         [(path, 2.0, False) for path in sorted((assets / "props").glob("*.png"))]),
        ("UI - 2x",
         [(path, 2.0, False) for path in sorted((assets / "ui").glob("*.png"))]),
        ("FX - 2x",
         [(path, 2.0, False) for path in sorted((assets / "fx").glob("*.png"))]),
        ("BACKDROPS - fit to 560 px",
         [(path, 560.0 / Image.open(path).width, True) for path in backdrop_paths]),
    ]

    # Grow the sheet past 1800 when a single 2x cell needs it, so nothing is
    # cropped off the right edge (the 26-column cast sheets are 2080 wide).
    for _, items in groups:
        for path, scale, _ in items:
            if path.exists():
                width = max(width, pad * 2 + int(Image.open(path).width * scale))

    # One layout pass places every cell; a second pass draws them.
    placed: list[tuple[str, list[tuple[Image.Image, str, int, int]]]] = []
    total = pad
    for title, items in groups:
        y = total + 22
        x = pad
        row_h = 0
        cells: list[tuple[Image.Image, str, int, int]] = []
        for path, scale, smooth in items:
            if not path.exists():
                continue
            image = _preview_image(path, scale, smooth)
            if cells and x + image.width > width - pad:
                y += row_h + label_h + pad
                x = pad
                row_h = 0
            cells.append((image, path.stem, x, y))
            x += image.width + pad
            row_h = max(row_h, image.height)
        if cells:
            total = y + row_h + label_h + pad
            placed.append((title, cells))

    sheet = Image.new("RGBA", (width, total + pad), (22, 26, 32, 255))
    draw = ImageDraw.Draw(sheet)
    for title, cells in placed:
        first_y = min(cell[3] for cell in cells)
        draw.text((pad, first_y - 20), title, fill=(247, 239, 220, 255))
        for image, name, x, y in cells:
            sheet.alpha_composite(image, (x, y))
            draw.text((x, y + image.height + 2), name, fill=(176, 168, 150, 255))
    target = assets / "preview.png"
    sheet.save(target, format="PNG")
    return target


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[2]
    random.seed(0)
    manifest = build(root)
    print(f"Generated {len(manifest['entries'])} entries")
    print(build_preview(root))
    problems = check(root)
    for problem in problems:
        print("FAIL:", problem)
    raise SystemExit(1 if problems else 0)
