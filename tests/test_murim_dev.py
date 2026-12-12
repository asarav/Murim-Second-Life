from __future__ import annotations

import tempfile
import unittest
from pathlib import Path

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


if __name__ == "__main__":
    unittest.main()
