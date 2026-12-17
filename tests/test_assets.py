"""Generated asset gates: coverage, palette, and byte-level determinism."""

from __future__ import annotations

import hashlib
import json
import unittest
from pathlib import Path

from tools import murim_dev
from tools.art import hub, palette

ROOT = Path(__file__).resolve().parents[1]


class GeneratedAssetTests(unittest.TestCase):
    def test_manifest_covers_every_asset(self) -> None:
        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        self.assertGreaterEqual(len(manifest["entries"]), 60)
        for entry in manifest["entries"]:
            self.assertTrue((ROOT / "assets" / entry["path"]).is_file(), entry["path"])
            if entry["source"] == "generated":
                self.assertTrue((ROOT / "tools" / "art" / entry["generator"]).is_file(),
                                entry["generator"])
                self.assertEqual(entry["palette_version"], palette.PALETTE_VERSION)
        fonts = {entry["path"]: entry for entry in manifest["entries"]
                 if entry["kind"] in ("font", "licence")}
        self.assertIn("fonts/PixelifySans.ttf", fonts, "the vendored font should be recorded")
        self.assertIn("fonts/OFL.txt", fonts, "the font licence should be recorded")
        for entry in fonts.values():
            self.assertEqual("vendored", entry["source"])
            self.assertEqual("SIL Open Font License 1.1", entry["licence"])

    def test_ai_assets_record_their_provenance(self) -> None:
        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        ai = [entry for entry in manifest["entries"] if entry["source"] == "ai"]
        self.assertTrue(ai, "the AI reference plate should be recorded")
        for entry in manifest["entries"]:
            self.assertIn(entry["source"], ("generated", "vendored", "ai", "third_party"),
                          entry["path"])
            if entry["source"] == "ai":
                self.assertTrue(entry.get("note"), entry["path"])
                self.assertTrue((ROOT / "assets" / entry["generator"]).is_file(),
                                entry["generator"])
    def test_portraits_come_from_drawn_references(self) -> None:
        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        for name in ("player", "seo", "bandit", "innkeeper"):
            entry = next(e for e in manifest["entries"]
                         if e["path"] == f"portraits/{name}.png")
            self.assertEqual("generated", entry["source"])
            self.assertEqual("portraits.py", entry["generator"])
            provenance = entry.get("provenance", {})
            self.assertEqual(f"assets/reference/portrait_{name}.png",
                             provenance.get("source"), name)
            self.assertEqual(64, len(provenance.get("sha256", "")), name)

    def test_environment_art_comes_from_drawn_references(self) -> None:
        from tools.art import ground

        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        expected = {"scenery/grass.png", "scenery/grass_2.png", "scenery/grass_3.png",
                    "scenery/tree.png", "scenery/tree_2.png", "scenery/tree_3.png",
                    "scenery/water.png", "scenery/wind.png", "scenery/ground.png",
                    "backdrops/clouds.png",
                    "backdrops/sky.png", "backdrops/hills.png", "backdrops/mist.png",
                    "backdrops/battle.png", "backdrops/foreground.png",
                    "backdrops/village_ground.png", "backdrops/wilds_ground.png",
                    "backdrops/battle_ground.png", "backdrops/inn.png",
                    "backdrops/wilds_sky.png"}
        found = {}
        for entry in manifest["entries"]:
            if entry["path"] in expected:
                found[entry["path"]] = entry.get("provenance", {})
        self.assertEqual(expected, set(found), "every drawn scenery strip should be recorded")
        for path, provenance in found.items():
            source = provenance.get("source", "")
            self.assertTrue(source.startswith("assets/reference/scenery_"), (path, source))
            source_path = ROOT / source
            self.assertTrue(source_path.is_file(), source)
            self.assertEqual(hashlib.sha256(source_path.read_bytes()).hexdigest(),
                             provenance.get("sha256"), path)
        for plate in ("backdrops/village_ground.png", "backdrops/wilds_ground.png",
                      "backdrops/battle_ground.png"):
            entry = next(e for e in manifest["entries"] if e["path"] == plate)
            self.assertEqual("ground.py", entry["generator"], plate)
            self.assertIn("AI-drawn", entry.get("note", ""), plate)
            refs = entry.get("provenance", {}).get("references", [])
            self.assertEqual(
                ["assets/reference/" + ground.TILE_ART[kind]
                 for kind in ("grass", "dirt", "yard", "stone")],
                [item.get("source") for item in refs], plate)
            for item in refs:
                source_path = ROOT / item["source"]
                self.assertTrue(source_path.is_file(), item["source"])
                self.assertEqual(hashlib.sha256(source_path.read_bytes()).hexdigest(),
                                 item["sha256"], plate)
        entry = next(e for e in manifest["entries"] if e["path"] == "backdrops/inn.png")
        self.assertEqual("scenery.py", entry["generator"], "backdrops/inn.png")
        for kind, source in ground.TILE_ART.items():
            self.assertTrue(source.startswith("scenery_"), (kind, source))
            self.assertTrue((ROOT / "assets" / "reference" / source).is_file(), source)

    def test_scenery_sheets_have_distinct_animation_frames(self) -> None:
        from PIL import Image

        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        entries = {entry["path"]: entry for entry in manifest["entries"]}
        sheets = {
            "scenery/grass.png": (4, 96, 48),
            "scenery/grass_2.png": (4, 96, 48),
            "scenery/grass_3.png": (4, 96, 48),
            "scenery/tree.png": (3, 96, 128),
            "scenery/tree_2.png": (3, 96, 128),
            "scenery/tree_3.png": (3, 96, 128),
            "scenery/water.png": (4, 64, 32),
            "scenery/wind.png": (12, 128, 64),
            "backdrops/clouds.png": (4, 320, 96),
        }
        for path, (count, width, height) in sheets.items():
            entry = entries[path]
            self.assertEqual(count, entry["frames"], f"{path} frame count")
            self.assertEqual((count * width, height), (entry["width"], entry["height"]),
                             f"{path} sheet size")
            with Image.open(ROOT / "assets" / path) as image:
                sheet = image.convert("RGBA")
            cells = [sheet.crop((index * width, 0, (index + 1) * width, height))
                     for index in range(count)]
            for index, cell in enumerate(cells):
                self.assertIsNotNone(cell.getbbox(), f"{path} frame {index} should draw art")
            self.assertEqual(count, len({cell.tobytes() for cell in cells}),
                             f"{path} should hold {count} distinct animation frames")

        wind = entries["scenery/wind.png"]
        self.assertIn("AI strip", wind.get("note", ""),
                      "the wind sheet should be cut from a drawn keyframe strip")
        self.assertIn("strips.slice_cells", wind.get("pipeline", ""),
                      "the wind sheet should record the strips pipeline")
        self.assertEqual("assets/reference/scenery_wind.png",
                         wind.get("provenance", {}).get("source"))
        expected_sources = {
            "scenery/ground.png": "assets/reference/scenery_ground.png",
            "scenery/grass.png": "assets/reference/scenery_grass.png",
            "scenery/grass_2.png": "assets/reference/scenery_grass_2.png",
            "scenery/grass_3.png": "assets/reference/scenery_grass_3.png",
            "scenery/tree.png": "assets/reference/scenery_tree.png",
            "scenery/tree_2.png": "assets/reference/scenery_tree_2.png",
            "scenery/tree_3.png": "assets/reference/scenery_tree_3.png",
            "scenery/water.png": "assets/reference/scenery_water.png",
            "scenery/wind.png": "assets/reference/scenery_wind.png",
            "backdrops/clouds.png": "assets/reference/scenery_clouds.png",
        }
        for path, source in expected_sources.items():
            entry = entries[path]
            self.assertEqual(source, entry.get("keyframe_source"), path)
            self.assertTrue(entry.get("pipeline", "").endswith("strips.slice_cells"), path)

    def test_cast_and_battle_sheets_animate(self) -> None:
        from PIL import Image, ImageChops

        def cell(sheet: Image.Image, column: int, row: int = 0) -> Image.Image:
            return sheet.crop((column * 128, row * 192, (column + 1) * 128, (row + 1) * 192))

        def distinct(cells: list[Image.Image]) -> int:
            return len({item.tobytes() for item in cells})

        def same(left: Image.Image, right: Image.Image) -> bool:
            return ImageChops.difference(left, right).getbbox() is None

        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        for name in ("player", "seo", "bandit", "innkeeper"):
            with Image.open(ROOT / "assets" / "characters" / f"{name}.png") as image:
                sheet = image.convert("RGBA")
            self.assertEqual(40, sheet.width // 128, f"{name} sheet should have 40 columns")
            for row in range(4):
                idle = [cell(sheet, column, row) for column in range(0, 8)]
                self.assertEqual(8, distinct(idle), f"{name} row {row} idle should have 8 poses")
                walk = [cell(sheet, column, row) for column in range(8, 20)]
                self.assertEqual(12, distinct(walk), f"{name} row {row} walk should have 12 poses")
                self.assertFalse(same(walk[0], walk[6]),
                                 f"{name} row {row} walk contacts should show opposite feet")
                self.assertFalse(same(walk[3], walk[9]),
                                 f"{name} row {row} walk passing poses should alternate")
                life = [cell(sheet, column, row) for column in range(20, 28)]
                self.assertEqual(8, distinct(life), f"{name} row {row} life should have 8 poses")
                turn = [cell(sheet, column, row) for column in range(28, 30)]
                self.assertEqual(2, distinct(turn), f"{name} row {row} turn should have 2 poses")
                hurt = [cell(sheet, column, row) for column in range(30, 34)]
                self.assertEqual(4, distinct(hurt), f"{name} row {row} hurt should have 4 poses")
                idle_widths = [cell(sheet, column, row).getbbox()[2]
                               - cell(sheet, column, row).getbbox()[0]
                               for column in range(8)]
                hurt_widths = [item.getbbox()[2] - item.getbbox()[0] for item in hurt]
                self.assertLessEqual(
                    max(hurt_widths), max(idle_widths) * 1.4,
                    f"{name} row {row} hurt should recoil in the row's own view")
                settle = [cell(sheet, column, row) for column in range(34, 40)]
                self.assertEqual(6, distinct(settle), f"{name} row {row} settle should have 6 poses")
                self.assertFalse(any(same(settle[0], pose) for pose in idle),
                                 f"{name} row {row} settle should start on the landing pose")
            for suffix in ("", "_body", "_sleeve", "_arm", "_head", "_weapon"):
                entry = next(e for e in manifest["entries"]
                             if e["path"] == f"characters/{name}{suffix}.png")
                self.assertEqual(160, entry["frames"],
                                 f"{name}{suffix} should record all 160 frames")
            full = cell(sheet, 8, 0)
            pieces = {}
            for part in ("body", "sleeve", "arm", "head", "weapon"):
                with Image.open(ROOT / "assets" / "characters" /
                                f"{name}_{part}.png") as image:
                    piece = cell(image.convert("RGBA"), 8, 0)
                self.assertIsNotNone(piece.getbbox(), f"{name} {part} should draw pixels")
                pieces[part] = piece
            self.assertEqual(5, len({piece.tobytes() for piece in pieces.values()}),
                             f"{name} rig parts should be five distinct layers")
            combined = Image.new("L", full.size, 0)
            for piece in pieces.values():
                combined = ImageChops.lighter(combined, piece.getchannel("A"))
            self.assertEqual(full.getchannel("A").tobytes(), combined.tobytes(),
                             f"{name} rig parts should reconstruct the drawn figure")
        for name in ("player", "bandit"):
            with Image.open(ROOT / "assets" / "characters" / f"{name}_battle.png") as image:
                sheet = image.convert("RGBA")
            self.assertEqual(40, sheet.width // 128, f"{name} battle sheet should have 40 columns")
            groups = {
                "idle": (range(0, 4), 4),
                "windup": (range(4, 10), 6),
                "strike": (range(10, 20), 10),
                "guard": (range(20, 24), 4),
                "hurt": (range(24, 28), 4),
                "victory": (range(28, 32), 4),
                "defeat": (range(32, 40), 8),
            }
            for pose, (columns, expected) in groups.items():
                cells = [cell(sheet, column) for column in columns]
                self.assertEqual(expected, distinct(cells),
                                 f"{name} battle {pose} should have {expected} distinct poses")
            for column in range(40):
                box = cell(sheet, column).getbbox()
                self.assertIsNotNone(box, f"{name} battle cell {column} should draw a figure")
                self.assertGreaterEqual(
                    box[3], 190,
                    f"{name} battle cell {column} should stay on the common ground line")
            for index in range(4):
                with Image.open(ROOT / "assets" / "reference" /
                                f"{name}_chibi_idle_side_{index + 1}.png") as image:
                    baseline_cell = image.convert("RGBA")
                self.assertTrue(same(cell(sheet, index), baseline_cell),
                                f"{name} battle idle should be the field side baseline")
            final_defeat = cell(sheet, 39)
            box = final_defeat.getbbox()
            self.assertIsNotNone(box, f"{name} defeat should end on a drawn pose")
            self.assertLess(box[3] - box[1], 110,
                            f"{name} defeat should finish low on the ground, not upright")
            self.assertGreater(box[2] - box[0], box[3] - box[1],
                               f"{name} defeat should lie wide on the ground")
        for name in ("player", "bandit"):
            entry = next(e for e in manifest["entries"]
                         if e["path"] == f"characters/{name}_battle.png")
            self.assertEqual(40, entry["frames"], f"{name} battle frames should be recorded")
            contract = entry.get("continuity", {})
            self.assertEqual("jian" if name == "player" else "dao", contract.get("weapon"),
                             f"{name} should record its canonical weapon")
            self.assertEqual(["idle", "victory"], contract.get("sheathed"),
                             f"{name} should be sheathed in idle and victory")
            for pose in ("windup", "strike", "guard"):
                self.assertIn(pose, contract.get("drawn", []),
                              f"{name} {pose} should be a drawn-weapon state")
            with Image.open(ROOT / "assets" / "characters" / f"{name}_battle.png") as image:
                sheet = image.convert("RGBA")
            groups = {
                "idle": range(0, 4), "windup": range(4, 10), "strike": range(10, 20),
                "guard": range(20, 24), "hurt": range(24, 28),
                "victory": range(28, 32), "defeat": range(32, 40),
            }
            scabbard = {palette.rgb(key) for key in
                        ("wood", "wood_high", "wood_low", "wood_dark", "ink", "ink_soft")}
            for pose in ("idle", "victory"):
                pixels = 0
                for column in groups[pose]:
                    for pixel in cell(sheet, column).getdata():
                        if pixel[3] > 0 and pixel[:3] in scabbard:
                            pixels += 1
                self.assertGreater(pixels, 100,
                                   f"{name} {pose} should still show the worn scabbard")
            for pose in ("windup", "strike"):
                steel = 0
                for column in groups[pose]:
                    for r, g, b, alpha in cell(sheet, column).getdata():
                        if alpha > 200 and max(r, g, b) - min(r, g, b) <= 35 \
                                and (r + g + b) / 3 >= 110:
                            steel += 1
                self.assertGreater(steel, 1500,
                                   f"{name} {pose} should draw the bright blade")
            for pose in ("idle", "victory"):
                steel = 0
                for column in groups[pose]:
                    for r, g, b, alpha in cell(sheet, column).getdata():
                        if alpha > 200 and max(r, g, b) - min(r, g, b) <= 35 \
                                and (r + g + b) / 3 >= 110:
                            steel += 1
                self.assertLess(steel, 1000,
                                f"{name} {pose} should keep the blade sheathed")
        for name in ("player", "bandit"):
            entry = next(e for e in manifest["entries"]
                         if e["path"] == f"characters/{name}_battle.png")
            source = entry.get("baseline", {})
            self.assertEqual("field_side_chibi", source.get("basis"),
                             f"{name} battle sheet should record its field baseline")
            expected = [f"assets/reference/{name}_chibi_idle_side_{index}.png"
                        for index in range(1, 5)]
            if name == "player":
                expected.append("assets/reference/player_attack_strip.jpg")
            else:
                expected += [f"assets/reference/{name}_chibi_attack_{index}.png"
                             for index in range(1, 5)]
            records = {record["source"]: record["sha256"]
                       for record in source.get("sources", [])}
            self.assertEqual(set(expected), set(records),
                             f"{name} battle sheet should use only its field baseline")
            for path, digest in records.items():
                self.assertTrue((ROOT / path).is_file(), path)
                self.assertEqual(
                    digest, hashlib.sha256((ROOT / path).read_bytes()).hexdigest(), path)
        for fx_name in ("burst", "ring"):
            entry = next(e for e in manifest["entries"] if e["path"] == f"fx/{fx_name}.png")
            self.assertEqual(6, entry["frames"], f"{fx_name} should be a six-frame hit effect")
            with Image.open(ROOT / "assets" / "fx" / f"{fx_name}.png") as image:
                sheet = image.convert("RGBA")
            self.assertEqual(6, sheet.width // 64, f"{fx_name} sheet should hold six 64px frames")

    def test_outdoor_props_come_from_drawn_references(self) -> None:
        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        drawn = {"barrel", "bench", "bucket", "crate", "dummy", "firewood",
                 "flowers", "hay", "house", "lantern_post", "lantern_post_2",
                 "pot", "sack", "signpost", "signpost_2", "stall", "stone_lantern",
                 "stool", "table",
                 "target", "well", "banner", "decal_flowers", "decal_stones",
                 "decal_petals"}
        for entry in manifest["entries"]:
            if entry["kind"] != "prop":
                continue
            name = entry["path"].rsplit("/", 1)[-1].removesuffix(".png")
            if name not in drawn:
                continue
            source = entry.get("provenance", {}).get("source", "")
            self.assertTrue(source.startswith("assets/reference/prop_"),
                            f"{name} should come from a drawn reference, got {source!r}")

    def test_placeholder_icons_are_curated_cc0_sources(self) -> None:
        from PIL import Image
        from tools.art import placeholders

        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        entries = {entry["path"]: entry for entry in manifest["entries"]
                   if entry["kind"] == "icon" and entry.get("source") == "third_party"}
        expected = {f"icons/{name}.png" for name in placeholders.ICONS}
        self.assertEqual(expected, set(entries),
                         "every curated placeholder icon should be recorded")
        allowed = palette.allowed_colors()
        for path, entry in entries.items():
            self.assertEqual("third_party", entry["source"], path)
            self.assertEqual("placeholders.py", entry["generator"], path)
            self.assertEqual("CC0 1.0", entry["licence"], path)
            self.assertTrue(entry.get("placeholder"), path)
            self.assertTrue(entry.get("author"), path)
            self.assertTrue(entry.get("source_url", "").startswith("https://"), path)
            self.assertTrue(entry.get("role"), path)
            provenance = entry.get("provenance", {})
            source = provenance.get("source", "")
            self.assertTrue(source.startswith("assets/third_party/"), (path, source))
            source_path = ROOT / source
            self.assertTrue(source_path.is_file(), source)
            self.assertEqual(hashlib.sha256(source_path.read_bytes()).hexdigest(),
                             provenance.get("sha256"), path)
            with Image.open(ROOT / "assets" / path) as image:
                icon = image.convert("RGBA")
            self.assertEqual((entry["width"], entry["height"]), icon.size, path)
            pixels = list(icon.getdata())
            opaques = {pixel[:3] for pixel in pixels if pixel[3] > 0}
            alphas = {pixel[3] for pixel in pixels}
            self.assertTrue(opaques.issubset(allowed), path)
            self.assertEqual({0, 255}, alphas, path)
        for pack in {record[0] for record in placeholders.ICONS.values()}:
            licence_path = ROOT / "assets" / "third_party" / pack / "LICENSE.txt"
            self.assertTrue(licence_path.is_file(), pack)
            self.assertIn("CC0 1.0", licence_path.read_text(encoding="utf-8"), pack)
        required = {"status_guard", "status_poison", "status_bleed", "status_stagger",
                    "item_skill_book", "item_cultivation_book", "item_external_arts_book",
                    "item_elixir", "item_potion", "item_alchemy_herb",
                    "item_clothing_silk", "symbol_sycee", "symbol_coin"}
        self.assertTrue(required.issubset(placeholders.ICONS),
                        "core placeholder roles should exist")

    def test_drawn_icons_come_from_ai_references(self) -> None:
        from PIL import Image
        from tools.art import icons

        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        entries = {entry["path"]: entry for entry in manifest["entries"]
                   if entry["kind"] == "icon" and entry.get("source") == "generated"}
        expected = {f"icons/{name}.png" for name in icons.ICONS}
        self.assertEqual(expected, set(entries),
                         "every drawn icon should be recorded")
        allowed = palette.allowed_colors()
        for path, entry in entries.items():
            self.assertEqual("icons.py", entry["generator"], path)
            self.assertTrue(entry.get("role"), path)
            provenance = entry.get("provenance", {})
            source = provenance.get("source", "")
            self.assertTrue(source.startswith("assets/reference/icon_"), (path, source))
            source_path = ROOT / source
            self.assertTrue(source_path.is_file(), source)
            self.assertEqual(hashlib.sha256(source_path.read_bytes()).hexdigest(),
                             provenance.get("sha256"), path)
            with Image.open(ROOT / "assets" / path) as image:
                icon = image.convert("RGBA")
            self.assertEqual((entry["width"], entry["height"]), icon.size, path)
            pixels = list(icon.getdata())
            opaques = {pixel[:3] for pixel in pixels if pixel[3] > 0}
            self.assertTrue(opaques.issubset(allowed), path)
            self.assertIn(0, {pixel[3] for pixel in pixels}, path)

    def test_gradient_ui_and_normal_assets_are_recorded(self) -> None:
        import numpy as np
        from PIL import Image

        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        entries = {entry["path"]: entry for entry in manifest["entries"]}
        ui_expected = {
            "ui/window.png", "ui/console_panel.png", "ui/button_normal.png",
            "ui/button_hover.png", "ui/button_pressed.png", "ui/button_disabled.png",
            "ui/button_focus.png", "ui/bar_frame.png", "ui/bar_hp.png",
            "ui/bar_energy.png", "ui/bar_exp.png", "ui/nameplate.png",
            "ui/portrait_frame.png", "ui/hud_scrim.png",
        }
        for path in sorted(ui_expected):
            entry = entries.get(path)
            self.assertIsNotNone(entry, path)
            self.assertEqual("ui.py", entry["generator"], path)
            self.assertEqual("ui", entry["kind"], path)
            self.assertEqual(palette.PALETTE_VERSION, entry["palette_version"], path)
        with Image.open(ROOT / "assets" / "ui" / "window.png") as image:
            window = image.convert("RGBA")
        colors = {pixel[:3] for pixel in window.getdata() if pixel[3] > 200}
        self.assertGreaterEqual(len(colors), 4, "window should be a layered gradient panel")
        self.assertGreater(window.getpixel((32, 2))[:3], window.getpixel((32, 54))[:3],
                           "window should be lit at the top and darker at the bottom")

        normals = {path: entry for path, entry in entries.items()
                   if entry.get("kind") == "normal"}
        self.assertGreaterEqual(len(normals), 30,
                                "ground, props and actors should have derived normal maps")
        for required in ("backdrops/village_ground.png", "backdrops/battle_ground.png",
                         "props/house.png", "characters/player.png",
                         "characters/player_body.png", "characters/player_battle.png"):
            self.assertIn("normals/" + required, normals, required)
        for path, entry in normals.items():
            self.assertEqual("generated", entry["source"], path)
            self.assertEqual("normals.py", entry["generator"], path)
            diffuse = path[len("normals/"):]
            self.assertIn(diffuse, entries, path)
            with Image.open(ROOT / "assets" / path) as image:
                normal = image.convert("RGBA")
            self.assertEqual((entries[diffuse]["width"], entries[diffuse]["height"]),
                             normal.size, path)
            self.assertEqual(255, normal.getchannel("A").getextrema()[0], path)
            blue = float(np.asarray(normal, dtype=np.float32)[..., 2].mean())
            self.assertGreater(blue, 200, f"{path} should point mostly outward")

    def test_specular_maps_are_recorded_and_material_driven(self) -> None:
        import numpy as np
        from PIL import Image
        from tools.art import materials

        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        entries = {entry["path"]: entry for entry in manifest["entries"]}
        normals = {path for path, entry in entries.items() if entry.get("kind") == "normal"}
        specular = {path: entry for path, entry in entries.items()
                    if entry.get("kind") == "specular"}
        normal_files = {f"normals/{path.relative_to(ROOT / 'assets' / 'normals').as_posix()}"
                        for path in (ROOT / "assets" / "normals").rglob("*.png")}
        specular_files = {f"specular/{path.relative_to(ROOT / 'assets' / 'specular').as_posix()}"
                          for path in (ROOT / "assets" / "specular").rglob("*.png")}
        self.assertEqual(normal_files, normals, "every normal file should be recorded")
        self.assertEqual(specular_files, set(specular), "every specular file should be recorded")
        self.assertGreaterEqual(len(normals), 60)
        profiles_entry = entries.get("specular/profiles.json")
        self.assertIsNotNone(profiles_entry, "specular profiles should be recorded")
        self.assertEqual("index", profiles_entry["kind"])
        self.assertEqual("materials.py", profiles_entry["generator"])
        profiles = json.loads((ROOT / "assets" / "specular" / "profiles.json")
                              .read_text(encoding="utf-8"))["profiles"]
        self.assertEqual({path[len("normals/"):] for path in normals}, set(profiles))
        self.assertEqual({path[len("normals/"):] for path in normals},
                         {path[len("specular/"):] for path in specular})
        for path in normals:
            relative = path[len("normals/"):]
            specular_path = "specular/" + relative
            self.assertIn(relative, entries, path)
            self.assertIn(specular_path, specular, path)
            self.assertEqual("normal", entries[path]["kind"], path)
            self.assertEqual("normals.py", entries[path]["generator"], path)
            self.assertEqual("generated", entries[path]["source"], path)
            self.assertEqual("specular", specular[specular_path]["kind"], specular_path)
            self.assertEqual("materials.py", specular[specular_path]["generator"], specular_path)
            self.assertEqual("generated", specular[specular_path]["source"], specular_path)
            profile = profiles[relative]
            self.assertIn(profile["profile"], materials.PROFILE_SHININESS, relative)
            self.assertGreater(profile["shininess"], 1.0, relative)
            self.assertEqual(profile["shininess"],
                             materials.PROFILE_SHININESS[profile["profile"]], relative)
            size = (entries[relative]["width"], entries[relative]["height"])
            self.assertEqual(size, (entries[path]["width"], entries[path]["height"]), path)
            self.assertEqual(size, (specular[specular_path]["width"],
                                   specular[specular_path]["height"]), specular_path)
            with Image.open(ROOT / "assets" / specular_path) as image:
                spec = np.asarray(image.convert("RGBA"), dtype=np.uint8)
            self.assertEqual(size, (spec.shape[1], spec.shape[0]), specular_path)
            transparent = spec[..., 3] == 0
            self.assertTrue(np.all(spec[transparent][:, :3] == 0), specular_path)
        for required in ("specular/backdrops/village_ground.png",
                         "specular/backdrops/battle.png",
                         "specular/props/house.png",
                         "specular/characters/player_weapon.png",
                         "specular/characters/player_battle.png",
                         "specular/scenery/grass.png", "specular/scenery/water.png"):
            self.assertIn(required, specular, required)
        self.assertGreaterEqual(profiles["scenery/water.png"]["shininess"], 60.0)
        self.assertGreaterEqual(profiles["characters/player_weapon.png"]["shininess"], 50.0)
        self.assertLess(profiles["characters/player_body.png"]["shininess"], 20.0)
        self.assertLess(profiles["scenery/grass.png"]["shininess"], 20.0)

        def load_rgba(relative: str):
            with Image.open(ROOT / "assets" / relative) as image:
                return np.asarray(image.convert("RGBA"), dtype=np.uint8)

        def family_mean(diffuse_relative: str, prefixes: tuple[str, ...]) -> float:
            diffuse = load_rgba(diffuse_relative)
            spec = load_rgba("specular/" + diffuse_relative)
            opaque = (diffuse[..., 3] >= 200) & (spec[..., 3] >= 200)
            family_packed = {
                (r << 16) | (g << 8) | b
                for name in palette.PALETTE
                if name.startswith(prefixes)
                for r, g, b in (palette.rgb(name),)
            }
            packed = ((diffuse[..., 0].astype(np.uint32) << 16)
                      | (diffuse[..., 1].astype(np.uint32) << 8)
                      | diffuse[..., 2].astype(np.uint32))
            keys = np.fromiter(family_packed, dtype=np.uint32)
            mask = opaque & np.isin(packed, keys)
            if not np.any(mask):
                return 0.0
            return float(spec[mask][:, :3].mean())

        self.assertGreater(family_mean("characters/player_weapon.png", ("steel",)), 120.0)
        self.assertLess(family_mean("characters/player_body.png", ("cloth", "skin")), 45.0)
        self.assertGreater(family_mean("scenery/water.png", ("water",)), 90.0)
        self.assertLess(family_mean("scenery/tree.png", ("leaf", "moss", "blossom", "wood")), 40.0)
        self.assertGreater(family_mean("props/forge.png", ("steel", "lantern", "gold")), 90.0)

    def test_palette_families_have_specular_rules(self) -> None:
        from tools.art import materials

        used = set()
        for name in palette.PALETTE:
            family = materials._family_for(name)
            self.assertIn(family, materials.FAMILY_SPECS, name)
            used.add(family)
        self.assertEqual(set(materials.FAMILY_SPECS), used)
        self.assertEqual("paper", materials._family_for("white"))
        with self.assertRaises(ValueError):
            materials._family_for("unclassified_material")
        for relative in ("scenery/water.png", "characters/player_weapon.png",
                         "characters/player_body.png", "props/house.png"):
            profile, shininess = materials.profile_for(relative, None)
            self.assertIn(profile, materials.PROFILE_SHININESS)
            self.assertEqual(shininess, materials.PROFILE_SHININESS[profile])
            self.assertGreater(shininess, 1.0)

    def test_assets_match_their_generator(self) -> None:
        problems = hub.check(ROOT)
        self.assertEqual([], problems)

    def test_character_parts_have_shading_depth(self) -> None:
        from PIL import Image

        for character in ("player", "seo", "bandit", "innkeeper"):
            for part in ("body", "sleeve", "arm", "head", "weapon"):
                path = ROOT / "assets" / "characters" / f"{character}_{part}.png"
                self.assertTrue(path.is_file(), path.name)
                image = Image.open(path).convert("RGBA")
                frame = image.crop((0, 0, 128, 192))
                colors = {pixel[:3] for pixel in frame.getdata() if pixel[3] > 0}
                floor = 4 if part == "weapon" else 8
                self.assertGreaterEqual(
                    len(colors), floor,
                    f"{path.name} has {len(colors)} values, below the {floor} floor")

    def test_content_references_resolve(self) -> None:
        self.assertEqual([], murim_dev.validate_content_references(ROOT))


if __name__ == "__main__":
    unittest.main()
