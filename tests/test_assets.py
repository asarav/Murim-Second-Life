"""Generated asset gates: coverage, palette, and byte-level determinism."""

from __future__ import annotations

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
            self.assertIn(entry["source"], ("generated", "vendored", "ai"),
                          entry["path"])
            if entry["source"] == "ai":
                self.assertTrue(entry.get("note"), entry["path"])
                self.assertTrue((ROOT / "assets" / entry["generator"]).is_file(),
                                entry["generator"])
        for name in ("player", "seo", "bandit", "innkeeper"):
            entry = next(e for e in manifest["entries"]
                         if e["path"] == f"portraits/{name}.png")
            self.assertEqual("generated", entry["source"])
            self.assertEqual("backdrops.py", entry["generator"])

    def test_outdoor_props_come_from_drawn_references(self) -> None:
        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        drawn = {"barrel", "bench", "bucket", "crate", "dummy", "firewood",
                 "flowers", "hay", "house", "lantern_post", "pot", "sack",
                 "signpost", "stall", "stone_lantern", "stool", "table",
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
