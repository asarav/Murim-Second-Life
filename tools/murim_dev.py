#!/usr/bin/env python3
"""Project validation and reproducible harness-file synchronization."""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

try:
    from art import hub as art_hub
except ImportError:  # pragma: no cover - supports `python -m tools.murim_dev`
    from tools.art import hub as art_hub

ROOT = Path(__file__).resolve().parents[1]
SOURCE_ROOT = Path("dev/agent_sources")
REQUIRED_DOCS = (
    "GAME_DESIGN.md",
    "TECHNICAL_DESIGN.md",
    "docs/IMPLEMENTATION_PLAN.md",
    "docs/2D_PRESENTATION.md",
    "docs/ART_DIRECTION.md",
    "docs/CONTENT_AUTHORING.md",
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


def _load_json(root: Path, relative: str) -> dict:
    path = root / relative
    if not path.is_file():
        return {}
    try:
        parsed = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}
    return parsed if isinstance(parsed, dict) else {}


def _content_ids(root: Path, folder: str) -> set[str]:
    folder_path = root / "data" / folder
    if not folder_path.is_dir():
        return set()
    return {path.stem for path in folder_path.glob("*.json")}


def validate_content_references(root: Path = ROOT) -> list[str]:
    """Cross-check map, dialogue, quest, and battle references."""
    problems: list[str] = []
    quests = _content_ids(root, "quests")
    battles = _content_ids(root, "battles")
    enemies = _content_ids(root, "enemies")
    maps = _content_ids(root, "world")

    terrain_names = {"empty", "grass", "dirt", "road", "stone", "yard", "water"}
    for map_id in maps:
        definition = _load_json(root, f"data/world/{map_id}.json")
        if not definition:
            continue
        width = int(definition.get("width", 0))
        height = int(definition.get("height", 0))
        rows = definition.get("rows", [])
        legend = definition.get("legend", {})
        if len(rows) != height or any(len(str(row)) != width for row in rows):
            problems.append(f"map {map_id}: rows do not match width/height")
        for letter, terrain in legend.items():
            if terrain not in terrain_names:
                problems.append(f"map {map_id}: legend '{letter}' uses unknown terrain '{terrain}'")
        spawns = definition.get("spawns", {})
        for spawn_id, point in spawns.items():
            if not isinstance(point, list) or len(point) != 2:
                problems.append(f"map {map_id}: spawn '{spawn_id}' is malformed")
        for npc in definition.get("npcs", []):
            dialogue_id = npc.get("dialogue")
            if dialogue_id and not (root / f"data/dialogue/{dialogue_id}.json").is_file():
                problems.append(f"map {map_id}: npc '{npc.get('id')}' has missing dialogue")
            encounter_id = npc.get("encounter")
            if encounter_id and encounter_id not in battles:
                problems.append(f"map {map_id}: npc '{npc.get('id')}' has missing battle")
            sprite = npc.get("sprite")
            if sprite and not (root / f"assets/characters/{sprite}.png").is_file():
                problems.append(f"map {map_id}: npc '{npc.get('id')}' has missing sprite")
        for prop in definition.get("props", []):
            kind = prop.get("kind")
            # Grass clumps and blossom trees are drawn scenery sheets, not props.
            if kind in ("decal_grass", "blossom_tree"):
                if not (root / f"assets/scenery/{'grass' if kind == 'decal_grass' else 'tree'}.png").is_file():
                    problems.append(f"map {map_id}: missing scenery '{kind}'")
                continue
            if kind and not (root / f"assets/props/{kind}.png").is_file():
                problems.append(f"map {map_id}: missing prop '{kind}'")
        for portal in definition.get("portals", []):
            target = portal.get("destination_map")
            if target and target not in maps:
                problems.append(f"map {map_id}: portal '{portal.get('id')}' targets missing map")
            elif target:
                target_definition = _load_json(root, f"data/world/{target}.json")
                if portal.get("destination_spawn") not in target_definition.get("spawns", {}):
                    problems.append(
                        f"map {map_id}: portal '{portal.get('id')}' targets missing spawn")

    for quest_id in quests:
        quest = _load_json(root, f"data/quests/{quest_id}.json")
        for outcome, record in quest.get("outcomes", {}).items():
            if not isinstance(record, dict):
                problems.append(f"quest {quest_id}: outcome '{outcome}' is malformed")
        if not quest.get("outcomes"):
            problems.append(f"quest {quest_id}: at least one outcome is required")

    for dialogue_path in sorted((root / "data/dialogue").glob("*.json")):
        dialogue_id = dialogue_path.stem
        dialogue = _load_json(root, f"data/dialogue/{dialogue_id}.json")
        for entry in dialogue.get("start", []):
            quest_id = entry.get("requires", {}).get("quest_id")
            if quest_id and quest_id not in quests:
                problems.append(f"dialogue {dialogue_id}: start requires missing quest '{quest_id}'")
        for node_id, node in dialogue.get("nodes", {}).items():
            for option in node.get("options", []):
                effects = option.get("effects", {})
                quest_id = effects.get("start_quest")
                if quest_id and quest_id not in quests:
                    problems.append(f"dialogue {dialogue_id}/{node_id}: unknown quest '{quest_id}'")
                settle = effects.get("settle_quest", {})
                if isinstance(settle, dict):
                    quest_id = settle.get("quest_id")
                    if quest_id and quest_id not in quests:
                        problems.append(
                            f"dialogue {dialogue_id}/{node_id}: unknown settle quest '{quest_id}'")
                encounter_id = effects.get("begin_battle")
                if encounter_id and encounter_id not in battles:
                    problems.append(
                        f"dialogue {dialogue_id}/{node_id}: unknown battle '{encounter_id}'")
                next_node = option.get("next")
                if next_node and next_node not in dialogue.get("nodes", {}):
                    problems.append(
                        f"dialogue {dialogue_id}/{node_id}: option points at missing node")

    for battle_id in battles:
        battle = _load_json(root, f"data/battles/{battle_id}.json")
        enemy_id = battle.get("enemy_id")
        if enemy_id and enemy_id not in enemies:
            problems.append(f"battle {battle_id}: unknown enemy '{enemy_id}'")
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
    problems.extend(validate_content_references(root))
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


def check_assets() -> bool:
    problems = art_hub.check(ROOT)
    if problems:
        for problem in problems:
            print(f"ERROR: {problem}", file=sys.stderr)
        return False
    print("Generated assets match their sources.")
    return True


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
    results.append(check_assets())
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
    assets_parser = subparsers.add_parser("assets", help="Regenerate or verify generated art")
    assets_parser.add_argument("--check", action="store_true", help="Report drift without writing")
    assets_parser.add_argument("--sheet", action="store_true", help="Build the review contact sheet")
    for name, help_text in (
        ("new-map", "Scaffold a new world map"),
        ("new-quest", "Scaffold a new quest"),
        ("new-dialogue", "Scaffold a new dialogue"),
    ):
        scaffold = subparsers.add_parser(name, help=help_text)
        scaffold.add_argument("content_id")
        scaffold.add_argument("--name", default="")
        scaffold.add_argument("--speaker", default="Speaker")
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
    elif args.command == "assets":
        if args.check:
            success = check_assets()
        else:
            art_hub.build(ROOT)
            print("Generated assets written.")
            if args.sheet:
                print(f"Contact sheet: {art_hub.build_preview(ROOT)}")
            success = True
    elif args.command == "new-map":
        success = scaffold_map(args.content_id)
    elif args.command == "new-quest":
        success = scaffold_quest(args.content_id, args.name)
    elif args.command == "new-dialogue":
        success = scaffold_dialogue(args.content_id, args.speaker)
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


def scaffold_map(content_id: str) -> bool:
    target = ROOT / "data" / "world" / f"{content_id}.json"
    if target.exists():
        print(f"ERROR: {target.relative_to(ROOT)} already exists.", file=sys.stderr)
        return False
    width, height = 40, 23
    rows = ["g" * width for _ in range(height)]
    rows[-1] = "d" * width
    definition = {
        "schema_version": 1,
        "id": content_id,
        "name": content_id.replace("_", " ").title(),
        "tile_size": 16,
        "width": width,
        "height": height,
        "ambient": "#c8d3e0",
        "legend": {"g": "grass", "d": "dirt"},
        "rows": rows,
        "spawns": {"entry": [width * 8, height * 16 - 48]},
        "collision": [],
        "props": [],
        "lights": [],
        "npcs": [],
        "portals": [],
    }
    target.write_text(json.dumps(definition, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {target.relative_to(ROOT)}")
    return True


def scaffold_quest(content_id: str, name: str) -> bool:
    target = ROOT / "data" / "quests" / f"{content_id}.json"
    if target.exists():
        print(f"ERROR: {target.relative_to(ROOT)} already exists.", file=sys.stderr)
        return False
    definition = {
        "schema_version": 1,
        "id": content_id,
        "name": name or content_id.replace("_", " ").title(),
        "giver_npc_id": "instructor_seo",
        "objective": {"id": "objective", "description": "Describe the objective."},
        "outcomes": {
            "resolution": {
                "summary": "Describe the outcome.",
                "reward": {"silver": 0, "training_insight": 0},
                "relationship": {"npc_id": "instructor_seo", "change": 0},
            }
        },
    }
    target.write_text(json.dumps(definition, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {target.relative_to(ROOT)}")
    return True


def scaffold_dialogue(content_id: str, speaker: str) -> bool:
    target = ROOT / "data" / "dialogue" / f"{content_id}.json"
    if target.exists():
        print(f"ERROR: {target.relative_to(ROOT)} already exists.", file=sys.stderr)
        return False
    definition = {
        "schema_version": 1,
        "id": content_id,
        "speaker": speaker,
        "start": [{"node": "greeting"}],
        "nodes": {
            "greeting": {
                "text": "Write the greeting here.",
                "options": [{"id": "leave", "text": "Leave."}],
            }
        },
    }
    target.write_text(json.dumps(definition, indent=2) + "\n", encoding="utf-8")
    print(f"Wrote {target.relative_to(ROOT)}")
    return True


if __name__ == "__main__":
    raise SystemExit(main())
