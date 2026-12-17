from __future__ import annotations

import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import murim_dev


class HarnessSyncTests(unittest.TestCase):
    def test_artifacts_include_every_harness_and_skill(self) -> None:
        artifacts = murim_dev.render_artifacts()
        expected_instruction_paths = {
            "AGENTS.md",
            ".github/copilot-instructions.md",
            ".cursor/rules/murim.mdc",
            ".opencode/AGENTS.md",
            ".kilocode/rules/01-murim.md",
            ".clinerules/01-murim.md",
            ".freebuff/rules/01-murim.md",
        }
        self.assertTrue(expected_instruction_paths.issubset({path.as_posix() for path in artifacts}))
        self.assertTrue(any(path.as_posix().endswith("/implement-godot-feature/SKILL.md") for path in artifacts))
        self.assertTrue(any(path.as_posix().endswith("/sprite-art-continuity/SKILL.md")
                            for path in artifacts))
        self.assertTrue(any("sprite-art-reviewer" in path.as_posix() for path in artifacts))

    def test_check_reports_missing_and_stale_files_without_writing(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            source_dir = root / murim_dev.SOURCE_ROOT
            (source_dir / "agents").mkdir(parents=True)
            (source_dir / "skills" / "sample").mkdir(parents=True)
            (source_dir / "project_instructions.md").write_text("instructions\n", encoding="utf-8")
            (source_dir / "agents" / "helper.md").write_text("agent\n", encoding="utf-8")
            (source_dir / "skills" / "sample" / "SKILL.md").write_text("skill\n", encoding="utf-8")

            problems = murim_dev.sync_artifacts(root, check=True)
            self.assertTrue(any("missing generated file" in problem for problem in problems))
            self.assertFalse((root / "AGENTS.md").exists())

            self.assertEqual([], murim_dev.sync_artifacts(root))
            self.assertEqual([], murim_dev.sync_artifacts(root, check=True))
            (root / "AGENTS.md").write_text("hand-edited\n", encoding="utf-8")
            problems = murim_dev.sync_artifacts(root, check=True)
            self.assertTrue(any("stale generated file: AGENTS.md" == problem for problem in problems))
            self.assertEqual("hand-edited\n", (root / "AGENTS.md").read_text(encoding="utf-8"))

    def test_check_only_harness_outputs_match_all_source_files(self) -> None:
        artifacts = murim_dev.render_artifacts()
        for relative, expected in artifacts.items():
            with self.subTest(path=relative):
                self.assertEqual(expected, (murim_dev.ROOT / relative).read_text(encoding="utf-8"))


class ProjectValidationTests(unittest.TestCase):
    def test_invalid_json_is_reported(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            for relative in ("project.godot", *murim_dev.REQUIRED_DOCS):
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text("present\n", encoding="utf-8")
            data_file = root / "data" / "example.json"
            data_file.parent.mkdir()
            data_file.write_text("{invalid", encoding="utf-8")

            problems = murim_dev.validate_project(root)
            self.assertTrue(any("Invalid JSON data/example.json" in problem for problem in problems))

    def test_godot_parse_diagnostics_are_not_mistaken_for_success(self) -> None:
        self.assertTrue(murim_dev.has_godot_errors("SCRIPT ERROR: Parse Error\n"))
        self.assertTrue(murim_dev.has_godot_errors("ERROR: Failed to load script\n"))
        self.assertFalse(murim_dev.has_godot_errors("Godot Engine v4.7\n"))

    def test_transient_godot_access_violation_is_retried_once(self) -> None:
        crash = subprocess.CompletedProcess([], 3221225477, "", "")
        success = subprocess.CompletedProcess([], 0, "Godot Engine v4.7\n", "")
        with mock.patch.object(murim_dev, "godot_executable", return_value="godot"), \
                mock.patch.object(murim_dev.subprocess, "run", side_effect=[crash, success]) as run:
            self.assertTrue(murim_dev.run_godot(["--headless", "--editor", "--quit"]))
            self.assertEqual(2, run.call_count)
        failure = subprocess.CompletedProcess([], 1, "", "ERROR: Failed\n")
        with mock.patch.object(murim_dev, "godot_executable", return_value="godot"), \
                mock.patch.object(murim_dev.subprocess, "run", return_value=failure) as run:
            self.assertFalse(murim_dev.run_godot(["--headless", "--editor", "--quit"]))
            self.assertEqual(1, run.call_count)

    def test_gdscript_lint_finds_trailing_whitespace_and_long_lines(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            script_dir = root / "scripts"
            script_dir.mkdir()
            (script_dir / "example.gd").write_text(
                "extends Node  \n" + "x" * 121 + "\n", encoding="utf-8"
            )

            problems = murim_dev.lint_gdscript(root)
            self.assertEqual(2, len(problems))
            self.assertIn("trailing whitespace", problems[0])
            self.assertIn("exceeds 120 columns", problems[1])

    def test_boundary_check_rejects_a_gap_in_the_room_wall(self) -> None:
        base = {
            "width": 20, "height": 12, "spawns": {"entry": [80, 90]},
            "collision": [
                {"x": 8, "y": 96, "w": 16, "h": 192},
                {"x": 312, "y": 96, "w": 16, "h": 192},
                {"x": 160, "y": 8, "w": 320, "h": 16},
                {"x": 160, "y": 184, "w": 320, "h": 16},
            ],
        }
        self.assertFalse(murim_dev._boundary_open(base))
        broken = {**base, "collision": base["collision"][:-1]}
        self.assertTrue(murim_dev._boundary_open(broken))

    def test_validation_rejects_unwired_npc_and_unmarked_exit(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            maps = root / "data" / "world"
            maps.mkdir(parents=True)
            (maps / "room.json").write_text(
                '{"schema_version": 1, "id": "room", "width": 4, "height": 4, '
                '"legend": {"g": "grass"}, "rows": ["gggg", "gggg", "gggg", "gggg"], '
                '"spawns": {"entry": [32, 32]}, "collision": [], '
                '"npcs": [{"id": "keeper", "x": 32, "y": 32, "message": "Hi"}], '
                '"portals": [{"id": "door", "x": 48, "y": 48, "w": 16, "h": 16, '
                              '"destination_map": "room", "destination_spawn": "entry"}]}',
                encoding="utf-8",
            )
            problems = murim_dev.validate_content_references(root)
            self.assertTrue(any("no dialogue or action" in problem for problem in problems), problems)
            self.assertTrue(any("no visual marker" in problem for problem in problems), problems)
            self.assertTrue(any("boundary is open" in problem for problem in problems), problems)

    def test_validation_checks_events_and_legacy_journal_conditions(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            events = root / "data" / "events"
            events.mkdir(parents=True)
            (events / "catastrophe.json").write_text(
                '{"schema_version": 1, "id": "catastrophe", "title": "Night", '
                '"message": "Fire.", "trigger_date": {"year": 1, "month": 1, "day": 8}, '
                '"requires_legacy_journal": ["missing_entry"], '
                '"forbids_legacy_journal": [], '
                '"journal": {"id": "catastrophe_entry", "text": "Fire fell."}, '
                '"regression": {"target_date": {"year": 1, "month": 31, "day": 1}, '
                '"summary": "Fire."}}',
                encoding="utf-8",
            )
            dialogue = root / "data" / "dialogue"
            dialogue.mkdir(parents=True)
            (dialogue / "guide.json").write_text(
                '{"schema_version": 1, "id": "guide", "speaker": "Guide", '
                '"start": [{"node": "hello"}], "nodes": {"hello": {"text": "Hi.", '
                '"options": [{"id": "warn", "text": "Beware.", '
                '"requires": {"legacy_journal": "unknown_entry"}}]}}}',
                encoding="utf-8",
            )
            problems = murim_dev.validate_content_references(root)
            self.assertTrue(
                any("unknown legacy journal 'missing_entry'" in problem for problem in problems),
                problems,
            )
            self.assertTrue(
                any("regression target_date is invalid" in problem for problem in problems),
                problems,
            )
            self.assertTrue(
                any("dialogue guide/hello: unknown legacy journal 'unknown_entry'" in problem
                    for problem in problems),
                problems,
            )


    def test_validation_checks_items_status_effects_and_battle_links(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)

            def write(relative: str, payload: dict) -> None:
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(json.dumps(payload), encoding="utf-8")

            icon = root / "assets" / "icons" / "item_potion.png"
            icon.parent.mkdir(parents=True)
            icon.write_bytes(b"")
            write("data/items/good_potion.json", {
                "schema_version": 2, "id": "good_potion", "name": "Good", "description": "Heals.",
                "category": "potion", "stackable": True, "icon": "icons/item_potion.png",
                "effect": {"kind": "heal_hp", "amount": 5, "contexts": ["battle", "field"]},
            })
            write("data/items/bad_category.json", {
                "schema_version": 2, "id": "bad_category", "name": "Bad", "description": "x",
                "category": "scroll", "stackable": True, "icon": "icons/item_potion.png",
            })
            write("data/items/bad_book.json", {
                "schema_version": 2, "id": "bad_book", "name": "Bad Book", "description": "x",
                "category": "skill_book", "stackable": True, "icon": "icons/missing.png",
                "teaches": {"technique_id": "missing_manual", "comprehension": 0},
            })
            write("data/items/bad_potion.json", {
                "schema_version": 2, "id": "bad_potion", "name": "Bad", "description": "x",
                "category": "potion", "stackable": True, "icon": "icons/item_potion.png",
                "effect": {"kind": "heal_hp", "amount": 0, "contexts": ["camp"]},
            })
            write("data/status_effects/broken_status.json", {
                "schema_version": 2, "id": "broken_status", "name": "", "description": "",
                "icon": "icons/missing_status.png", "target": "all", "duration": 0,
                "stacking": "stack", "resist_tags": ["", ""],
                "effects": {"turn_damage": 0, "unknown": 1},
            })
            technique_base = {
                "schema_version": 3, "qi_cost": 3, "hp_cost": 0, "power": 5,
                "description": "A test strike.", "discipline": "unarmed",
                "method_tags": ["normal"], "weapon_requirements": [], "accuracy": 100,
                "speed": 0, "status_effects": [], "mastery_scaling": {"power_per_10_mastery": 1},
                "fusion_tags": ["palm"], "fusion_role": "component",
                "learn_sources": ["teacher:instructor_seo"], "can_glean": False,
            }
            write("data/techniques/good_tech.json", {
                **technique_base, "id": "good_tech", "name": "Good", "brush_name": "Good",
            })
            write("data/techniques/bad_tech.json", {
                **technique_base, "id": "bad_tech", "name": "Bad", "brush_name": "Bad",
                "qi_cost": 0, "power": 1,
                "status_effects": [{"status_id": "ghost", "target": "all", "duration": 99}],
            })
            write("data/enemies/bad_enemy.json", {
                "schema_version": 1, "id": "bad_enemy",
                "attack_status_effects": [{"status_id": "ghost", "target": "player", "duration": 1}],
            })
            write("data/characters/bad_char.json", {
                "schema_version": 1, "id": "bad_char", "max_qi": 0,
                "starting_inventory": {"ghost": 0, "good_potion": 1},
            })
            write("data/battles/bad_battle.json", {
                "schema_version": 1, "id": "bad_battle", "player_id": "ghost_player",
                "enemy_id": "ghost_enemy", "technique_id": "ghost_tech", "item_id": "bad_book",
            })
            write("data/characters/good_char.json", {
                "schema_version": 1, "id": "good_char", "max_qi": 1,
                "starting_inventory": {"good_potion": 1},
            })
            write("data/battles/qi_battle.json", {
                "schema_version": 1, "id": "qi_battle", "player_id": "good_char",
                "enemy_id": "bad_enemy", "technique_id": "good_tech", "item_id": "good_potion",
            })
            problems = murim_dev.validate_content_references(root)
            expected_fragments = [
                "item bad_category: unknown category 'scroll'",
                "item bad_book: icon file is missing",
                "item bad_book: teaches comprehension must be between 1 and 100",
                "item bad_book: unknown technique 'missing_manual'",
                "item bad_potion: effect amount must be a positive integer",
                "item bad_potion: effect contexts must be unique battle/field values",
                "status effect broken_status: unsupported schema version",
                "status effect broken_status: target must be self or enemy",
                "status effect broken_status: duration must be between 1 and 10",
                "status effect broken_status: stacking must be refresh",
                "status effect broken_status: effects have missing or unsupported fields",
                "technique bad_tech: qi_cost must be a positive integer",
                "technique bad_tech: unknown status effect 'ghost'",
                "technique bad_tech: unsupported status effect target",
                "technique bad_tech: status effect duration must be between 1 and 10",
                "enemy bad_enemy: unknown status effect 'ghost'",
                "character bad_char: max_qi must be a positive integer",
                "character bad_char: unknown starting item 'ghost'",
                "character bad_char: starting item 'ghost' needs a positive quantity",
                "battle bad_battle: unknown player 'ghost_player'",
                "battle bad_battle: unknown enemy 'ghost_enemy'",
                "battle bad_battle: unknown technique 'ghost_tech'",
                "battle bad_battle: item 'bad_book' is not usable in battle",
                "battle qi_battle: technique costs more Qi than the player can hold",
            ]
            for fragment in expected_fragments:
                self.assertTrue(any(fragment in problem for problem in problems),
                                f"missing '{fragment}' in {problems}")

    def test_slice_content_validation_reports_bad_shops_world_and_water(self) -> None:
        with tempfile.TemporaryDirectory() as temp_dir:
            root = Path(temp_dir)
            def write(relative: str, payload: dict) -> None:
                path = root / relative
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(json.dumps(payload), encoding="utf-8")
            write("data/items/good.json", {"id": "good"})
            write("data/shops/broken.json", {
                "schema_version": 1, "id": "broken", "sell_rate_percent": 0,
                "stock": [{"item_id": "ghost", "price": 0, "stock": 0}],
            })
            write("data/recipes/bad_recipe.json", {
                "station": "campfire", "output_item_id": "ghost",
                "ingredients": {"ghost": 0}, "output_quantity": 0,
                "silver_cost": -1, "time_days": -1,
            })
            rows = ["....", "wwww", "....", "...."]
            write("data/world/broken.json", {
                "width": 4, "height": 4, "tile_size": 16, "legend": {".": "grass", "w": "water"},
                "rows": rows, "spawns": {"entry": [8, 56]},
                "collision": [
                    {"x": 2, "y": 32, "w": 4, "h": 64},
                    {"x": 62, "y": 32, "w": 4, "h": 64},
                    {"x": 32, "y": 2, "w": 64, "h": 4},
                    {"x": 32, "y": 62, "w": 64, "h": 4},
                    {"x": 24, "y": 24, "w": 8, "h": 8},
                ],
                "water_areas": [{"x": 0, "y": 16, "w": 80, "h": 16}],
                "harvest_nodes": [{"id": "spot", "item_id": "ghost", "quantity": 0,
                                   "respawn_days": 0, "x": 24, "y": 24}],
                "stations": [{"id": "Bench", "kind": "campfire", "x": 40, "y": 40}],
                "npcs": [{"id": "Keeper", "x": 40, "y": 40, "shop_id": "ghost"}],
                "encounter_zones": [{"id": "zone", "rect": [60, 0, 20, 16],
                                     "step_chance_percent": 0, "grace_steps": -1,
                                     "table": [{"encounter_id": "ghost", "weight": 0}]}],
            })
            problems = murim_dev.validate_slice_content(root)
            expected = [
                "shop broken: sell_rate_percent must be 1-100",
                "shop broken: unknown stock item 'ghost'",
                "recipe bad_recipe: station must be alchemy or forge",
                "map broken: water_area 0,16,80,16 leaves the water tiles",
                "map broken: harvest node 'spot' has unknown item 'ghost'",
                "map broken: station 'Bench' has unknown kind",
                "map broken: npc 'Keeper' references unknown shop 'ghost'",
                "map broken: encounter zone 'zone' leaves the map",
                "map broken: harvest spot is inside a collision wall",
            ]
            for fragment in expected:
                self.assertTrue(any(fragment in problem for problem in problems),
                                f"missing '{fragment}' in {problems}")


if __name__ == "__main__":
    unittest.main()
