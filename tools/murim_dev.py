#!/usr/bin/env python3
"""Project validation and reproducible harness-file synchronization."""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE_ROOT = Path("dev/agent_sources")
REQUIRED_DOCS = (
    "GAME_DESIGN.md",
    "TECHNICAL_DESIGN.md",
    "docs/IMPLEMENTATION_PLAN.md",
    "docs/HD2D_PRESENTATION.md",
    "docs/CONTENT_AND_DATA.md",
    "docs/GUARDRAILS.md",
    "docs/HARNESS_AND_AGENTS.md",
    "docs/NEXT_HARNESS.md",
)
INSTRUCTION_OUTPUTS = {
    "AGENTS.md": "plain",
    ".github/copilot-instructions.md": "plain",
    ".cursor/rules/murim.mdc": "cursor",
    ".opencode/AGENTS.md": "plain",
    ".kilocode/rules/01-murim.md": "plain",
    ".clinerules/01-murim.md": "plain",
    ".freebuff/rules/01-murim.md": "plain",
}
AGENT_OUTPUT_DIRS = (
    ".github/agents",
    ".cursor/agents",
    ".opencode/agents",
    ".kilocode/agents",
    ".clinerules/agents",
    ".freebuff/agents",
)
SKILL_OUTPUT_DIRS = (
    ".github/skills",
    ".cursor/skills",
    ".opencode/skills",
    ".kilocode/skills",
    ".clinerules/skills",
    ".freebuff/skills",
)


def _read_required(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8")
    except OSError as exc:
        raise ValueError(f"Unable to read required source {path}: {exc}") from exc


def render_artifacts(root: Path = ROOT) -> dict[Path, str]:
    """Render every generated instruction, agent, and skill copy."""
    source = root / SOURCE_ROOT
    instructions = _read_required(source / "project_instructions.md")
    outputs: dict[Path, str] = {}
    for relative, kind in INSTRUCTION_OUTPUTS.items():
        if kind == "cursor":
            content = (
                "---\n"
                "description: Project instructions for Murim Second Life.\n"
                "alwaysApply: true\n"
                "---\n\n"
                f"{instructions}"
            )
        else:
            content = instructions
        outputs[Path(relative)] = content

    for category, output_dirs in (
        ("agents", AGENT_OUTPUT_DIRS),
        ("skills", SKILL_OUTPUT_DIRS),
    ):
        source_dir = source / category
        for source_file in sorted(source_dir.glob("*.md")) if category == "agents" else sorted(source_dir.glob("*/SKILL.md")):
            source_content = _read_required(source_file)
            for output_dir in output_dirs:
                if category == "agents":
                    relative = Path(output_dir) / f"{source_file.stem}.agent.md"
                    if output_dir != ".github/agents":
                        relative = Path(output_dir) / f"{source_file.stem}.md"
                else:
                    relative = Path(output_dir) / source_file.parent.name / "SKILL.md"
                outputs[relative] = source_content
    return outputs


def sync_artifacts(root: Path = ROOT, check: bool = False) -> list[str]:
    """Write generated copies, or report all missing/stale copies in check mode."""
    try:
        artifacts = render_artifacts(root)
    except ValueError as exc:
        return [str(exc)]

    problems: list[str] = []
    for relative, expected in sorted(artifacts.items(), key=lambda item: str(item[0])):
        target = root / relative
        try:
            actual = target.read_text(encoding="utf-8")
        except FileNotFoundError:
            actual = None
        except OSError as exc:
            problems.append(f"Unable to read {relative}: {exc}")
            continue

        if actual == expected:
            continue
        if check:
            state = "missing" if actual is None else "stale"
            problems.append(f"{state} generated file: {relative}")
            continue
        try:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(expected, encoding="utf-8", newline="\n")
        except OSError as exc:
            problems.append(f"Unable to write {relative}: {exc}")
    return problems


def validate_project(root: Path = ROOT) -> list[str]:
    problems = [
        f"Missing required project file: {relative}"
        for relative in ("project.godot", *REQUIRED_DOCS)
        if not (root / relative).is_file()
    ]
    for json_path in sorted((root / "data").rglob("*.json")) if (root / "data").exists() else ():
        try:
            json.loads(json_path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as exc:
            problems.append(f"Invalid JSON {json_path.relative_to(root).as_posix()}: {exc}")
    return problems


def lint_gdscript(root: Path = ROOT) -> list[str]:
    problems: list[str] = []
    for folder in ("scripts", "tests"):
        source_dir = root / folder
        if not source_dir.exists():
            continue
        for path in sorted(source_dir.rglob("*.gd")):
            try:
                lines = path.read_text(encoding="utf-8").splitlines()
            except OSError as exc:
                problems.append(f"Unable to read GDScript {path.relative_to(root)}: {exc}")
                continue
            for line_number, line in enumerate(lines, start=1):
                if line.rstrip(" \t") != line:
                    problems.append(
                        f"{path.relative_to(root)}:{line_number}: trailing whitespace"
                    )
                if len(line.expandtabs(4)) > 120:
                    problems.append(
                        f"{path.relative_to(root)}:{line_number}: exceeds 120 columns"
                    )
    return problems


def godot_executable() -> str | None:
    return shutil.which("godot") or shutil.which("godot4")


def has_godot_errors(output: str) -> bool:
    return any(marker in output for marker in ("SCRIPT ERROR:", "Parse Error:", "ERROR:"))


def run_command(command: list[str], cwd: Path = ROOT) -> bool:
    print(f"+ {' '.join(command)}")
    try:
        result = subprocess.run(command, cwd=cwd, check=False)
    except OSError as exc:
        print(f"ERROR: could not run command: {exc}", file=sys.stderr)
        return False
    return result.returncode == 0


def run_godot(arguments: list[str]) -> bool:
    executable = godot_executable()
    if executable is None:
        print("ERROR: Godot 4 was not found on PATH.", file=sys.stderr)
        return False
    command = [executable, *arguments]
    print(f"+ {' '.join(command)}")
    try:
        result = subprocess.run(
            command,
            cwd=ROOT,
            check=False,
            capture_output=True,
            text=True,
            timeout=120,
        )
    except subprocess.TimeoutExpired:
        print("ERROR: Godot command timed out after 120 seconds.", file=sys.stderr)
        return False
    except OSError as exc:
        print(f"ERROR: could not run Godot: {exc}", file=sys.stderr)
        return False

    output = result.stdout + result.stderr
    if output:
        print(output, end="" if output.endswith("\n") else "\n")
    has_errors = has_godot_errors(output)
    if result.returncode != 0:
        print(f"ERROR: Godot exited with status {result.returncode}.", file=sys.stderr)
    if has_errors:
        print("ERROR: Godot reported script or project errors.", file=sys.stderr)
    return result.returncode == 0 and not has_errors


def check_sync() -> bool:
    problems = sync_artifacts(check=True)
    if problems:
        for problem in problems:
            print(f"ERROR: {problem}", file=sys.stderr)
        return False
    print("Harness outputs match their canonical sources.")
    return True


def run_tests() -> bool:
    python_ok = run_command(
        [sys.executable, "-m", "unittest", "discover", "-s", "tests", "-p", "test_*.py"]
    )
    godot_ok = run_godot(["--headless", "--path", str(ROOT), "--scene", "res://tests/test_runner.tscn"])
    return python_ok and godot_ok


def run_lint() -> bool:
    problems = lint_gdscript()
    if problems:
        for problem in problems:
            print(f"ERROR: {problem}", file=sys.stderr)
    else:
        print("GDScript style checks passed.")
    parse_ok = run_godot(["--headless", "--editor", "--path", str(ROOT), "--quit"])
    return not problems and parse_ok


def run_check() -> bool:
    results = []
    problems = validate_project()
    if problems:
        for problem in problems:
            print(f"ERROR: {problem}", file=sys.stderr)
        results.append(False)
    else:
        print("Project and content validation passed.")
        results.append(True)
    results.append(run_lint())
    results.append(check_sync())
    results.append(run_tests())
    if all(results):
        print("All Murim project checks passed.")
        return True
    print("Murim project checks failed.", file=sys.stderr)
    return False


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    subparsers = parser.add_subparsers(dest="command", required=True)
    subparsers.add_parser("check", help="Run validation, GDScript parse, sync, and tests")
    subparsers.add_parser("validate", help="Validate project files and JSON content")
    subparsers.add_parser("lint", help="Parse the project with Godot headless")
    sync_parser = subparsers.add_parser("sync", help="Publish canonical agent and skill files")
    sync_parser.add_argument("--check", action="store_true", help="Report drift without writing")
    subparsers.add_parser("test", help="Run Python and Godot unit/integration tests")
    args = parser.parse_args(argv)

    if args.command == "check":
        success = run_check()
    elif args.command == "validate":
        problems = validate_project()
        for problem in problems:
            print(f"ERROR: {problem}", file=sys.stderr)
        success = not problems
        if success:
            print("Project and content validation passed.")
    elif args.command == "lint":
        success = run_lint()
    elif args.command == "sync":
        problems = sync_artifacts(check=args.check)
        for problem in problems:
            print(f"ERROR: {problem}", file=sys.stderr)
        success = not problems
        if success:
            print("Harness outputs match their canonical sources." if args.check else "Harness files synchronized.")
    else:
        success = run_tests()
    return 0 if success else 1


if __name__ == "__main__":
    raise SystemExit(main())
