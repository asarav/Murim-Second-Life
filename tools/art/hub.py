"""Build every generated asset, verify drift, and preview the set."""





from __future__ import annotations





import hashlib


import io


import json


import numpy as np


import random


import shutil


import tempfile


from pathlib import Path





from PIL import Image, ImageDraw





from . import audio, backdrops, battle, characters, characters_hd, chibi, fx, ground, icons, materials, normals, palette, placeholders, portraits, props, scenery, ui


from .canvas import Canvas





GENERATED_BY = "tools/art"


PROJECT_ROOT = Path(__file__).resolve().parents[2]


CHARACTERS = ("player", "seo", "bandit", "innkeeper", "merchant", "apothecary", "smith")


PROP_NAMES = ("crate", "barrel", "lantern_post", "lantern_post_2", "bench", "banner", "sack", "firewood",


              "dummy", "target", "stall", "pot", "stone_lantern", "scroll",


              "flowers", "stool", "table", "bucket", "hay",


              "signpost", "signpost_2", "well", "house", "counter", "floor_rug",


              "decal_flowers", "decal_stones", "decal_petals",


              "herb_patch", "ore_rock", "forge", "alchemy_table")





def _entry(path: str, kind: str, width: int, height: int, generator: str,


           frames: int = 1, source: str = "generated", note: str = "",


           reference: str = "", licence: str = "") -> dict:


    entry = {


        "path": path,


        "kind": kind,


        "width": width,


        "height": height,


        "frames": frames,


        "generator": generator,


        "palette_version": palette.PALETTE_VERSION,


        "source": source,


        "licence": licence or ("project-owned" if source == "generated" else "ai-generated"),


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


                  "scenery", "audio", "icons", "normals", "specular")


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


    normal_entries: list[dict] = []


    specular_entries: list[dict] = []


    spec_profiles: dict[str, dict] = {}





    def save(canvas: Canvas, relative: str, kind: str, generator: str,


             frames: int = 1, source: str = "generated", note: str = "",


             reference: str = "", licence: str = "", normal: bool = False) -> None:


        canvas.save(assets / relative)


        entries.append(_entry(relative, kind, canvas.width, canvas.height, generator,


                              frames, source, note, reference, licence))


        if normal:


            derived = normals.normal_canvas(canvas.image)


            derived_relative = f"normals/{relative}"


            derived.save(assets / derived_relative)


            normal_entries.append(_entry(derived_relative, "normal", derived.width,


                                         derived.height, "normals.py", 1, "generated",


                                         f"normal map derived from {relative}"))


            specular = materials.specular_canvas(canvas.image)


            specular_relative = f"specular/{relative}"


            specular.save(assets / specular_relative)


            specular_entries.append(_entry(specular_relative, "specular", specular.width,


                                           specular.height, "materials.py", 1,


                                           "generated",


                                           f"specular map derived from {relative}"))


            profile, shininess = materials.profile_for(relative, canvas.image)


            spec_profiles[relative] = {"profile": profile, "shininess": shininess}





    for character_id in CHARACTERS:


        save(characters_hd.build_character(character_id), f"characters/{character_id}.png",


             "character", "characters_hd.py",


             characters_hd.COLUMNS * len(characters_hd.DIRECTIONS), normal=True)


        entries[-1]["facing"] = chibi.facing_contract(character_id)


        for part, canvas in characters_hd.build_parts(character_id).items():


            save(canvas, f"characters/{character_id}_{part}.png", "character",


                 "characters_hd.py",


                 characters_hd.COLUMNS * len(characters_hd.DIRECTIONS), normal=True)


        if portraits.has_reference(character_id):


            save(portraits.build(character_id), f"portraits/{character_id}.png", "portrait",


                 "portraits.py", 1, "generated", "bust cut from an AI reference",


                 f"reference/portrait_{character_id}.png")


        else:


            save(backdrops.portrait(character_id), f"portraits/{character_id}.png", "portrait",


                 "backdrops.py")


    for character_id in ("player", "bandit", "wild_boar", "wild_serpent"):


        save(characters_hd.build_battle(character_id), f"characters/{character_id}_battle.png",


             "character", "characters_hd.py",


             characters_hd.battle_frame_count(character_id), normal=True)


        entries[-1]["continuity"] = battle.continuity(character_id)


        entries[-1]["baseline"] = battle.baseline(character_id)


        entries[-1]["facing"] = battle.facing_contract(character_id)


    shadow = characters_hd.build_shadow()


    save(shadow, "characters/shadow.png", "shadow", "characters_hd.py")





    for name in PROP_NAMES:


        reference = props.REFERENCE.get(name, "")


        save(props.build(name), f"props/{name}.png", "prop", "props.py",


             reference=reference,


             note="prop cut from an AI reference" if reference else "", normal=True)


    save(ui.window(), "ui/window.png", "ui", "ui.py")


    save(ui.console_panel(), "ui/console_panel.png", "ui", "ui.py")


    for state in ("normal", "hover", "pressed", "disabled", "focus"):


        save(ui.button(state), f"ui/button_{state}.png", "ui", "ui.py")


    save(ui.bar_frame(), "ui/bar_frame.png", "ui", "ui.py")


    for tone in ("hp", "energy", "exp"):


        save(ui.bar_fill(tone=tone), f"ui/bar_{tone}.png", "ui", "ui.py")


    for kind in ("silver", "insight", "technique", "quest", "lock", "arrow", "heart"):


        save(ui.icon(kind), f"ui/icon_{kind}.png", "ui", "ui.py")


    save(ui.nameplate(), "ui/nameplate.png", "ui", "ui.py")


    save(ui.portrait_frame(), "ui/portrait_frame.png", "ui", "ui.py")


    save(ui.quest_badge(), "ui/quest_badge.png", "ui", "ui.py")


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


    save(sheet(fx.burst_frames(), 6), "fx/burst.png", "fx", "fx.py", 6)


    save(sheet(fx.ring_frames(), 6), "fx/ring.png", "fx", "fx.py", 6)


    save(sheet(fx.dust_frames(), 6), "fx/dust.png", "fx", "fx.py", 6)


    save(sheet(fx.ember_frames(), 6), "fx/embers.png", "fx", "fx.py", 6)


    save(sheet(fx.petal_frames(), 3), "fx/petal.png", "fx", "fx.py", 3)


    save(sheet(fx.sparkle_frames(), 4), "fx/sparkle.png", "fx", "fx.py", 4)


    save(sheet(fx.footstep_frames(), 6), "fx/footstep.png", "fx", "fx.py", 6)


    save(fx.mote(), "fx/mote.png", "fx", "fx.py")


    save(scenery.sheet("ground"), "scenery/ground.png", "scenery", "scenery.py", 1,


         "generated", "tileable drawn grass ground tile cut by strips.slice_cells",


         "reference/scenery_ground.png")


    save(scenery.sheet("grass"), "scenery/grass.png", "scenery", "scenery.py", 4,


         "generated", "grass sway keyframes cut from an AI strip by strips.slice_cells",


         "reference/scenery_grass.png", normal=True)

    save(scenery.sheet("grass_2"), "scenery/grass_2.png", "scenery", "scenery.py", 4,
         "generated", "reed grass sway keyframes cut from an AI strip by strips.slice_cells",
         "reference/scenery_grass_2.png", normal=True)
    save(scenery.sheet("grass_3"), "scenery/grass_3.png", "scenery", "scenery.py", 4,
         "generated", "flowering grass sway keyframes cut from an AI strip by strips.slice_cells",
         "reference/scenery_grass_3.png", normal=True)


    save(scenery.sheet("tree"), "scenery/tree.png", "scenery", "scenery.py", 3,


         "generated", "blossom tree sway keyframes cut from an AI strip by strips.slice_cells",


         "reference/scenery_tree.png", normal=True)

    save(scenery.sheet("tree_2"), "scenery/tree_2.png", "scenery", "scenery.py", 3,
         "generated", "pine tree sway keyframes cut from an AI strip by strips.slice_cells",
         "reference/scenery_tree_2.png", normal=True)
    save(scenery.sheet("tree_3"), "scenery/tree_3.png", "scenery", "scenery.py", 3,
         "generated", "ginkgo tree sway keyframes cut from an AI strip by strips.slice_cells",
         "reference/scenery_tree_3.png", normal=True)


    save(scenery.sheet("water"), "scenery/water.png", "scenery", "scenery.py", 4,


         "generated", "water ripple keyframes cut from an AI strip by strips.slice_cells",


         "reference/scenery_water.png", normal=True)


    save(scenery.sheet("wind"), "scenery/wind.png", "scenery", "scenery.py", 12,


         "generated", "wind gust keyframes cut from an AI strip by strips.slice_cells",


         "reference/scenery_wind.png", normal=True)


    save(scenery.sheet("clouds"), "backdrops/clouds.png", "scenery", "scenery.py", 4,


         "generated", "cloud drift keyframes cut from an AI strip by refs and strips.slice_cells",


         "reference/scenery_clouds.png")


    scenery_pipelines = {


        "scenery/ground.png": "strips.slice_cells",


        "scenery/grass.png": "strips.slice_cells",

        "scenery/grass_2.png": "strips.slice_cells",
        "scenery/grass_3.png": "strips.slice_cells",


        "scenery/tree.png": "strips.slice_cells",

        "scenery/tree_2.png": "strips.slice_cells",
        "scenery/tree_3.png": "strips.slice_cells",


        "scenery/water.png": "strips.slice_cells",


        "scenery/wind.png": "strips.slice_cells",


        "backdrops/clouds.png": "refs.key_flat_background -> strips.slice_cells",


    }


    for entry in entries:


        if entry["path"] in scenery_pipelines:


            entry["pipeline"] = scenery_pipelines[entry["path"]]


            entry["keyframe_source"] = "assets/reference/" + scenery.SPECS[


                "clouds" if entry["path"] == "backdrops/clouds.png"


                else entry["path"].rsplit("/", 1)[-1].removesuffix(".png")


            ][0]


    save(fx.lily(), "fx/lily.png", "fx", "fx.py")


    save(fx.glow(), "fx/glow.png", "fx", "fx.py")


    save(fx.moon_pool(), "fx/moon_pool.png", "fx", "fx.py")





    for icon in placeholders.build():


        save(icon["canvas"], f"icons/{icon['name']}.png", "icon", "placeholders.py",


             1, "third_party", icon["note"], icon["source"], icon["licence"])


        entries[-1]["placeholder"] = True


        entries[-1]["role"] = icon["role"]


        entries[-1]["author"] = icon["author"]


        entries[-1]["source_url"] = icon["source_url"]





    for name in icons.ICONS:


        source, _size = icons.ICONS[name]


        save(icons.build(name), f"icons/{name}.png", "icon", "icons.py", 1,


             "generated", "icon cut from an AI-drawn reference and palette snapped",


             f"reference/{source}")


        entries[-1]["role"] = name





    save(scenery.plate("wilds_sky"), "backdrops/wilds_sky.png", "backdrop",


         "scenery.py", 1, "generated", "forest-edge wilds sky cut from an AI plate",


         "reference/scenery_wilds_sky.png")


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


         "reference/scenery_battle.png", normal=True)


    save(scenery.plate("inn"), "backdrops/inn.png", "backdrop", "scenery.py", 1,


         "generated", "full inn interior cut from one AI plate",


         "reference/scenery_inn.png")


    village = json.loads((PROJECT_ROOT / "data" / "world" / "village.json").read_text(


        encoding="utf-8"))


    wilds = json.loads((PROJECT_ROOT / "data" / "world" / "qinghe_wilds.json").read_text(


        encoding="utf-8"))


    terrain_refs = [f"reference/{ground.TILE_ART[kind]}"


                    for kind in ("grass", "dirt", "yard", "stone")]


    for relative, canvas, note in (


        ("backdrops/village_ground.png", ground.village_ground(village),


         "continuous village field built from AI-drawn grass, earth, yard and stone tiles"),


        ("backdrops/wilds_ground.png", ground.village_ground(wilds, sky_rows=8),


         "wilds field built from AI-drawn grass tiles with a pond cut-out"),


        ("backdrops/battle_ground.png", ground.battle_ground(),


         "continuous roadside field built from AI-drawn grass, earth, yard and stone tiles"),


    ):


        save(canvas, relative, "backdrop", "ground.py", 1, "generated", note, terrain_refs[0],


             normal=True)


        entries[-1]["provenance"]["references"] = [


            {


                "source": "assets/" + reference,


                "sha256": hashlib.sha256(


                    (PROJECT_ROOT / "assets" / reference).read_bytes()).hexdigest(),


            }


            for reference in terrain_refs


        ]


        entries[-1]["pipeline"] = ["scenery.py:scenery.frames/strips.slice_cells",


                                   "ground.py:refs.tile", "strips.slice_cells"]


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





    if spec_profiles:


        profiles_relative = "specular/profiles.json"


        profiles_path = assets / profiles_relative


        profiles_path.parent.mkdir(parents=True, exist_ok=True)


        profiles_path.write_text(json.dumps({


            "generator": "materials.py",


            "profiles": dict(sorted(spec_profiles.items())),


        }, indent=2) + "\n", encoding="utf-8")


        entries.append(_entry(profiles_relative, "index", 0, 0, "materials.py", 1,


                              "generated",


                              "specular shininess profiles derived from generated art"))


    entries.extend(normal_entries)


    entries.extend(specular_entries)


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


    allowed_packed = np.array(


        [(r << 16) | (g << 8) | b for r, g, b in allowed], dtype=np.uint32)


    for entry in manifest["entries"]:


        path = assets / entry["path"]


        if not path.exists():


            problems.append(f"missing asset: {entry['path']}")


            continue


        if entry["kind"] in ("audio", "index", "font", "licence"):


            continue


        provenance = entry.get("provenance", {})


        if entry["source"] == "ai" and not provenance:


            problems.append(f"{entry['path']}: missing AI provenance source")


        if entry["source"] == "third_party":


            if not provenance:


                problems.append(f"{entry['path']}: missing third-party provenance source")


            if not entry.get("licence"):


                problems.append(f"{entry['path']}: missing third-party licence")


        if provenance:


            sources = [provenance] + list(provenance.get("references", []))


            for item in sources:


                source = root / item.get("source", "")


                if not source.is_file():


                    problems.append(f"{entry['path']}: missing provenance source")


                elif hashlib.sha256(source.read_bytes()).hexdigest() != item.get("sha256"):


                    problems.append(f"{entry['path']}: provenance hash mismatch")


        try:


            with Image.open(path) as image:


                image.load()


                if image.size != (entry["width"], entry["height"]):


                    problems.append(


                        f"{entry['path']}: size {image.size} != {entry['width']}x{entry['height']}")


                if entry["source"] == "ai" or entry["kind"] in ("normal", "specular"):


                    continue


                if image.mode != "RGBA":


                    continue


                pixels = np.asarray(image, dtype=np.uint8)


                alpha = pixels[..., 3]


                opaque = alpha != 0


                off_palette = 0


                if np.any(opaque):


                    packed = ((pixels[..., 0].astype(np.uint32) << 16)


                              | (pixels[..., 1].astype(np.uint32) << 8)


                              | pixels[..., 2].astype(np.uint32))


                    off_palette = int(np.count_nonzero(


                        ~np.isin(packed[opaque], allowed_packed)))


                if off_palette:


                    problems.append(f"{entry['path']}: {off_palette} off-palette pixels")


                if entry["kind"] in ("character", "prop", "fx") and alpha.size:


                    if np.unique(alpha).tolist() == [255]:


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


            if current.read_bytes() != fresh.read_bytes():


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


        ("CAST - 128x192 sheets at 1x (idle 8 / walk 12 / life 8 / turn 2 / hurt 4 / settle 6)",


         [(assets / "characters" / f"{name}.png", 1.0, False) for name in CHARACTERS]


         + [(assets / "characters" / "shadow.png", 2.0, False)]),


        ("BATTLE POSES - 128x192 at 2x",


         [(assets / "characters" / f"{name}_battle.png", 2.0, False)


          for name in ("player", "bandit", "wild_boar", "wild_serpent")]),


        ("PORTRAITS - 128x128 at 2x",


         [(assets / "portraits" / f"{name}.png", 2.0, False) for name in CHARACTERS]),


        ("PROPS - 2x",


         [(path, 2.0, False) for path in sorted((assets / "props").glob("*.png"))]),


        ("UI - 2x",


         [(path, 2.0, False) for path in sorted((assets / "ui").glob("*.png"))]),


        ("ICONS - third-party CC0 placeholders and AI-drawn icons, palette-snapped - 2x",


         [(path, 2.0, False) for path in sorted((assets / "icons").glob("*.png"))]),


        ("FX - 2x",


         [(path, 2.0, False) for path in sorted((assets / "fx").glob("*.png"))]),


        ("SCENERY - 2x (ground tile, grass 4 frames, tree 3 frames, water 4 frames, wind 12 frames)",


         [(path, 2.0, False) for path in sorted((assets / "scenery").glob("*.png"))]),


        ("BACKDROPS - fit to 560 px",


         [(path, 560.0 / Image.open(path).width, True) for path in backdrop_paths]),


    ]





    # Grow the sheet past 1800 when a cell needs it, so nothing is cropped off


    # the right edge (the forty-column cast sheets are 5120 px wide at 1x).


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
