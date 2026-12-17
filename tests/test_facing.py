"""Sprite facing contract: declarations, mirrored rows, battle keys and stage."""

from __future__ import annotations

import json
import unittest
from pathlib import Path

from PIL import Image, ImageChops

from tools.art import battle, chibi, strips

ROOT = Path(__file__).resolve().parents[1]


def cell(sheet: Image.Image, column: int, row: int = 0) -> Image.Image:
    return sheet.crop((column * 128, row * 192, (column + 1) * 128, (row + 1) * 192))


def same(left: Image.Image, right: Image.Image) -> bool:
    return ImageChops.difference(left, right).getbbox() is None


class SpriteFacingTests(unittest.TestCase):
    def test_declared_facing_contract(self) -> None:
        self.assertEqual("left", chibi.SIDE_FACING)
        self.assertEqual(
            {
                "player": ("front", "unused", "unused", "front"),
                "seo": ("front", "left", "left", "right"),
                "bandit": ("right", "right", "left", "left"),
                "innkeeper": ("front", "unused", "unused", "front"),
                "wild_boar": ("left", "left", "left", "left"),
                "wild_serpent": ("left", "left", "left", "left"),
            },
            chibi.ATTACK_KEY_FACING,
            "raw attack key facing must be checked visually before this table changes",
        )
        self.assertEqual(
            {"player": ("left", "left", "left", "left")}, battle.STRIP_FACING)
        for character_id, views in chibi.ACTION_KEYS.items():
            facings = chibi.ATTACK_KEY_FACING[character_id]
            for view, indices in views.items():
                for index in indices:
                    facing = facings[index - 1]
                    self.assertNotEqual("unused", facing, (character_id, view, index))
                    if view == "side":
                        self.assertIn(facing, ("left", "right"),
                                      f"{character_id} side action {index} must be a side profile")
                    elif view == "front":
                        self.assertEqual("front", facing,
                                         f"{character_id} front action {index} must face the camera")
                    else:
                        self.fail(f"{character_id} has an unsupported action view {view}")

    def test_side_actions_mirror_declared_facing_to_left(self) -> None:
        for character_id in ("seo", "bandit"):
            raw = chibi.keys(character_id, "attack", 4)
            facings = chibi.ATTACK_KEY_FACING[character_id]
            expected = []
            for index in chibi.ACTION_KEYS[character_id]["side"]:
                cleaned, _debris = chibi._largest_component(raw[index - 1].convert("RGBA"))
                cleaned = chibi._strip_puddle(cleaned)
                expected.append(chibi.face_left(cleaned, facings[index - 1]))
            actual = chibi.action_cells(character_id, "side")
            self.assertEqual(len(expected), len(actual), character_id)
            for index, (want, got) in enumerate(zip(expected, actual)):
                self.assertTrue(same(want, got),
                                f"{character_id} side action {index} is not normalized to left")
            for view in ("front", "back"):
                self.assertEqual([], chibi.action_cells(character_id, view), (character_id, view))

    def test_field_right_rows_are_exact_mirrors_of_left_rows(self) -> None:
        for character_id in ("player", "seo", "bandit", "innkeeper"):
            with Image.open(ROOT / "assets" / "characters" / f"{character_id}.png") as image:
                sheet = image.convert("RGBA")
            for column in range(40):
                left = cell(sheet, column, 1)
                right = cell(sheet, column, 2)
                self.assertTrue(
                    same(left.transpose(Image.FLIP_LEFT_RIGHT), right),
                    f"{character_id} column {column}: right row must mirror the left row",
                )
            self.assertEqual(40, sheet.width // 128, character_id)

    def test_battle_attack_keys_are_normalized_to_left(self) -> None:
        raw = chibi.keys("bandit", "attack", 4)
        facings = chibi.ATTACK_KEY_FACING["bandit"]
        expected = []
        for index in range(4):
            drawn = raw[index].convert("RGBA")
            expected.append(battle._clean(chibi.face_left(drawn, facings[index])))
        actual = battle._attack_keys("bandit")
        self.assertEqual(len(expected), len(actual), "bandit needs four side attack keys")
        for index, (want, got) in enumerate(zip(expected, actual)):
            self.assertTrue(same(want, got),
                            f"bandit battle key {index} is not mirrored to the left baseline")
        self.assertEqual(4, len(battle._attack_keys("player")))

    def test_manifest_and_stage_record_facing_contract(self) -> None:
        manifest = json.loads((ROOT / "assets" / "manifest.json").read_text(encoding="utf-8"))
        entries = {entry["path"]: entry for entry in manifest["entries"]}
        for character_id in ("player", "seo", "bandit", "innkeeper"):
            entry = entries[f"characters/{character_id}.png"]
            self.assertEqual(chibi.facing_contract(character_id), entry.get("facing"),
                             character_id)
        for character_id in ("player", "bandit"):
            entry = entries[f"characters/{character_id}_battle.png"]
            self.assertEqual(battle.facing_contract(character_id), entry.get("facing"),
                             character_id)
        self.assertEqual(
            {
                "baseline": "left",
                "attack_sources": ["left", "left", "left", "left"],
                "normalized": "left",
                "stage_mirror": True,
            },
            entries["characters/player_battle.png"]["facing"],
        )
        self.assertEqual(
            {
                "baseline": "left",
                "attack_sources": ["right", "right", "left", "left"],
                "normalized": "left",
                "stage_mirror": False,
            },
            entries["characters/bandit_battle.png"]["facing"],
        )
        stage = (ROOT / "scripts" / "presentation" / "battle_stage_2d.gd").read_text(
            encoding="utf-8")
        self.assertIn('_make_actor("player", PLAYER_HOME, true)', stage,
                      "the left player stands on the left and must be mirrored right")
        self.assertIn('_make_actor(enemy_sprite_id, ENEMY_HOME, false)', stage,
                      "the enemy stands on the right and already faces left")
        self.assertIn("view.flip_h = flipped", stage)


if __name__ == "__main__":
    unittest.main()
