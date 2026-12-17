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
    "docs/CULTIVATION_AND_COMBAT.md",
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


def _solid_prop_kinds(root: Path) -> set[str]:
    import re

    source = root / "scripts" / "world" / "world_builder.gd"
    if not source.is_file():
        return set()
    match = re.search(r"const SOLID := \{(.*?)\n\}", source.read_text(encoding="utf-8"), re.S)
    if not match:
        return set()
    return set(re.findall(r'"(\w+)": Vector2', match.group(1)))


def _boundary_open(definition: dict) -> bool:
    """Flood-fill walkable 8 px cells; True if any region reaches the map edge."""
    width = int(definition.get("width", 0))
    height = int(definition.get("height", 0))
    if width <= 0 or height <= 0:
        return True
    cell = 8
    cols = width * 16 // cell
    rows = height * 16 // cell
    rects: list[tuple[float, float, float, float]] = []
    for entry in definition.get("collision", []):
        try:
            cx, cy = float(entry["x"]), float(entry["y"])
            w, h = float(entry["w"]), float(entry["h"])
        except (KeyError, TypeError, ValueError):
            continue
        rects.append((cx - w * 0.5, cy - h * 0.5, cx + w * 0.5, cy + h * 0.5))

    def blocked(x: float, y: float) -> bool:
        return any(x0 - 0.01 <= x <= x1 + 0.01 and y0 - 0.01 <= y <= y1 + 0.01
                   for x0, y0, x1, y1 in rects)

    starts: list[tuple[int, int]] = []
    for point in definition.get("spawns", {}).values():
        if not isinstance(point, list) or len(point) != 2:
            continue
        ix, iy = int(float(point[0]) // cell), int(float(point[1]) // cell)
        if 0 <= ix < cols and 0 <= iy < rows and not blocked((ix + 0.5) * cell, (iy + 0.5) * cell):
            starts.append((ix, iy))
    if not starts:
        return True
    seen = {starts[0]}
    stack = [starts[0]]
    while stack:
        ix, iy = stack.pop()
        if ix == 0 or iy == 0 or ix == cols - 1 or iy == rows - 1:
            return True
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = ix + dx, iy + dy
            if not (0 <= nx < cols and 0 <= ny < rows):
                continue
            if (nx, ny) in seen:
                continue
            if blocked((nx + 0.5) * cell, (ny + 0.5) * cell):
                continue
            seen.add((nx, ny))
            stack.append((nx, ny))
    return False


def _valid_calendar_date(value: object) -> bool:
    if not isinstance(value, dict):
        return False
    parts: list[int] = []
    for key in ("year", "month", "day"):
        part = value.get(key)
        if not isinstance(part, int) or isinstance(part, bool):
            return False
        parts.append(part)
    return parts[0] >= 1 and 1 <= parts[1] <= 12 and 1 <= parts[2] <= 30


def _is_integer(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _valid_icon_file(root: Path, icon: object) -> bool:
    return isinstance(icon, str) and icon.startswith("icons/") and (root / "assets" / icon).is_file()


def _validate_status_entries(
    entries: object,
    allowed_targets: set[str],
    status_ids: set[str],
    label: str,
    problems: list[str],
) -> None:
    if not isinstance(entries, list):
        problems.append(f"{label}: status effects must be a list")
        return
    for entry in entries:
        if not isinstance(entry, dict) or set(entry) != {"status_id", "target", "duration"}:
            problems.append(f"{label}: malformed status effect entry")
            continue
        status_id = entry.get("status_id")
        if not isinstance(status_id, str) or not status_id:
            problems.append(f"{label}: status effect needs a stable ID")
        elif status_id not in status_ids:
            problems.append(f"{label}: unknown status effect '{status_id}'")
        if entry.get("target") not in allowed_targets:
            problems.append(f"{label}: unsupported status effect target")
        duration = entry.get("duration")
        if not _is_integer(duration) or not 1 <= duration <= 10:
            problems.append(f"{label}: status effect duration must be between 1 and 10")


def _validate_item_record(
    root: Path,
    item_id: str,
    item: dict,
    quests: set[str],
    techniques: set[str],
    styles: set[str],
    methods: set[str],
    recipes: set[str],
    problems: list[str],
) -> None:
    label = f"item {item_id}"
    categories = {
        "skill_book", "cultivation_book", "external_arts_book", "elixir", "potion",
        "alchemy_material", "building_material", "clothing", "consumable", "quest_item",
        "crafting_material", "weapon",
    }
    if item.get("schema_version") != 2 or not _is_integer(item.get("schema_version")):
        problems.append(f"{label}: unsupported schema version")
    if item.get("id") != item_id:
        problems.append(f"{label}: id must match its file name")
    for field in ("name", "description"):
        value = item.get(field)
        if not isinstance(value, str) or not value:
            problems.append(f"{label}: {field} must be non-empty")
    category = item.get("category")
    if category not in categories:
        problems.append(f"{label}: unknown category '{category}'")
        return
    if not isinstance(item.get("stackable"), bool):
        problems.append(f"{label}: stackable must be a boolean")
    if not _valid_icon_file(root, item.get("icon")):
        problems.append(f"{label}: icon file is missing or outside assets/icons/")
    common = {"schema_version", "id", "name", "description", "category", "stackable", "icon"}
    extra = set()
    if category in {"elixir", "potion", "consumable"}:
        extra = {"effect"}
    elif category in {"skill_book", "cultivation_book", "external_arts_book"}:
        extra = {"teaches"}
    elif category == "clothing":
        extra = {"equipment_slot"}
    elif category == "weapon":
        extra = {"equipment_id"}
    elif category == "quest_item":
        extra = {"quest_id"}
    if set(item) != common | extra:
        problems.append(f"{label}: missing or unsupported fields for category '{category}'")
    if "effect" in extra:
        effect = item.get("effect")
        if not isinstance(effect, dict) or set(effect) != {"kind", "amount", "contexts"}:
            problems.append(f"{label}: effect has missing or unsupported fields")
        else:
            if effect.get("kind") not in {"heal_hp", "restore_qi", "cure_poison"}:
                problems.append(f"{label}: unsupported effect kind '{effect.get('kind')}'")
            amount = effect.get("amount")
            if not _is_integer(amount) or amount < 1:
                problems.append(f"{label}: effect amount must be a positive integer")
            contexts = effect.get("contexts")
            if not isinstance(contexts, list) or not contexts or any(
                context not in {"battle", "field"} for context in contexts
            ) or len(set(contexts)) != len(contexts):
                problems.append(f"{label}: effect contexts must be unique battle/field values")
    if "teaches" in extra:
        teaches = item.get("teaches")
        allowed = {"technique_id", "style_id", "method_id", "recipe_id",
                   "comprehension", "unlock_execution"}
        if not isinstance(teaches, dict) or set(teaches) - allowed:
            problems.append(f"{label}: teaches has unsupported fields")
        else:
            targets = [key for key in ("technique_id", "style_id", "method_id", "recipe_id")
                       if isinstance(teaches.get(key), str) and teaches.get(key)]
            if len(targets) != 1:
                problems.append(f"{label}: teaches needs exactly one target ID")
            comprehension = teaches.get("comprehension")
            if not _is_integer(comprehension) or not 1 <= comprehension <= 100:
                problems.append(f"{label}: teaches comprehension must be between 1 and 100")
            if "unlock_execution" in teaches and not isinstance(teaches["unlock_execution"], bool):
                problems.append(f"{label}: teaches unlock_execution must be a boolean")
            if "technique_id" in targets and teaches["technique_id"] not in techniques:
                problems.append(f"{label}: unknown technique '{teaches['technique_id']}'")
            if "style_id" in targets and teaches["style_id"] not in styles:
                problems.append(f"{label}: unknown style '{teaches['style_id']}'")
            if "method_id" in targets and teaches["method_id"] not in methods:
                problems.append(f"{label}: unknown method '{teaches['method_id']}'")
            if "recipe_id" in targets and teaches["recipe_id"] not in recipes:
                problems.append(f"{label}: unknown recipe '{teaches['recipe_id']}'")
    if "equipment_slot" in extra:
        value = item.get("equipment_slot")
        if not isinstance(value, str) or not value:
            problems.append(f"{label}: equipment_slot must be non-empty")
    if "equipment_id" in extra:
        equipment_id = item.get("equipment_id")
        if not isinstance(equipment_id, str) or not equipment_id:
            problems.append(f"{label}: equipment_id must be non-empty")
        elif not (root / f"data/equipment/{equipment_id}.json").is_file():
            problems.append(f"{label}: unknown equipment '{equipment_id}'")
    if "quest_id" in extra:
        value = item.get("quest_id")
        if not isinstance(value, str) or not value:
            problems.append(f"{label}: quest_id must be non-empty")
        elif value not in quests:
            problems.append(f"{label}: unknown quest '{value}'")


def validate_content_references(root: Path = ROOT) -> list[str]:
    """Cross-check map, dialogue, quest, battle, and event references."""
    problems: list[str] = []
    quests = _content_ids(root, "quests")
    battles = _content_ids(root, "battles")
    enemies = _content_ids(root, "enemies")
    maps = _content_ids(root, "world")
    events = _content_ids(root, "events")
    characters = _content_ids(root, "characters")
    items = _content_ids(root, "items")
    status_effects = _content_ids(root, "status_effects")
    techniques = _content_ids(root, "techniques")
    styles = _content_ids(root, "styles")
    methods = _content_ids(root, "cultivation_methods")
    recipes = _content_ids(root, "recipes")
    event_definitions: dict[str, dict] = {}
    event_journal_ids: set[str] = set()
    for event_id in sorted(events):
        event = _load_json(root, f"data/events/{event_id}.json")
        event_definitions[event_id] = event
        journal = event.get("journal")
        if isinstance(journal, dict):
            journal_id = journal.get("id")
            if isinstance(journal_id, str) and journal_id:
                event_journal_ids.add(journal_id)

    for event_id, event in sorted(event_definitions.items()):
        if event.get("schema_version") != 1:
            problems.append(f"event {event_id}: unsupported schema version")
        if event.get("id") != event_id:
            problems.append(f"event {event_id}: id must match its file name")
        for field in ("title", "message"):
            if not isinstance(event.get(field), str) or not event.get(field):
                problems.append(f"event {event_id}: {field} must be non-empty")
        if not _valid_calendar_date(event.get("trigger_date")):
            problems.append(f"event {event_id}: trigger_date is invalid")
        journal_lists: dict[str, list[str]] = {}
        for field in ("requires_legacy_journal", "forbids_legacy_journal"):
            value = event.get(field)
            if not isinstance(value, list) or not all(
                isinstance(item, str) and item for item in value
            ):
                problems.append(f"event {event_id}: {field} must be a list of journal IDs")
                continue
            journal_lists[field] = value
            for journal_id in value:
                if journal_id not in event_journal_ids:
                    problems.append(
                        f"event {event_id}: unknown legacy journal '{journal_id}'"
                    )
        required = set(journal_lists.get("requires_legacy_journal", []))
        forbidden = set(journal_lists.get("forbids_legacy_journal", []))
        if required & forbidden:
            problems.append(f"event {event_id}: journal cannot be both required and forbidden")
        if "journal" in event:
            journal = event["journal"]
            if not isinstance(journal, dict) or not all(
                isinstance(journal.get(key), str) and journal.get(key) for key in ("id", "text")
            ):
                problems.append(f"event {event_id}: journal needs a stable id and text")
        if "regression" in event:
            regression = event["regression"]
            if not isinstance(regression, dict):
                problems.append(f"event {event_id}: regression must be an object")
            else:
                if not _valid_calendar_date(regression.get("target_date")):
                    problems.append(f"event {event_id}: regression target_date is invalid")
                summary = regression.get("summary")
                if not isinstance(summary, str) or not summary:
                    problems.append(f"event {event_id}: regression summary must be non-empty")

    item_definitions: dict[str, dict] = {}
    for item_id in sorted(items):
        item = _load_json(root, f"data/items/{item_id}.json")
        item_definitions[item_id] = item
        _validate_item_record(
            root, item_id, item, quests, techniques, styles, methods, recipes, problems
        )

    for status_id in sorted(status_effects):
        status = _load_json(root, f"data/status_effects/{status_id}.json")
        label = f"status effect {status_id}"
        if status.get("schema_version") != 1 or not _is_integer(status.get("schema_version")):
            problems.append(f"{label}: unsupported schema version")
        if status.get("id") != status_id:
            problems.append(f"{label}: id must match its file name")
        for field in ("name", "description"):
            value = status.get(field)
            if not isinstance(value, str) or not value:
                problems.append(f"{label}: {field} must be non-empty")
        if not _valid_icon_file(root, status.get("icon")):
            problems.append(f"{label}: icon file is missing or outside assets/icons/")
        if status.get("target") not in {"self", "enemy"}:
            problems.append(f"{label}: target must be self or enemy")
        duration = status.get("duration")
        if not _is_integer(duration) or not 1 <= duration <= 10:
            problems.append(f"{label}: duration must be between 1 and 10")
        if status.get("stacking") != "refresh":
            problems.append(f"{label}: stacking must be refresh")
        tags = status.get("resist_tags")
        if not isinstance(tags, list) or any(
            not isinstance(tag, str) or not tag for tag in tags
        ) or len(set(tags)) != len(tags):
            problems.append(f"{label}: resist_tags must be unique non-empty strings")
        effects = status.get("effects")
        allowed_effects = {
            "incoming_damage_percent", "outgoing_damage", "turn_damage", "ends_on_hit",
        }
        if not isinstance(effects, dict) or not effects or set(effects) - allowed_effects:
            problems.append(f"{label}: effects have missing or unsupported fields")
        else:
            if "incoming_damage_percent" in effects:
                value = effects["incoming_damage_percent"]
                if not _is_integer(value) or not 1 <= value <= 100:
                    problems.append(f"{label}: incoming_damage_percent must be 1-100")
            if "outgoing_damage" in effects:
                value = effects["outgoing_damage"]
                if not _is_integer(value) or abs(value) > 99:
                    problems.append(f"{label}: outgoing_damage must be a small integer")
            if "turn_damage" in effects:
                value = effects["turn_damage"]
                if not _is_integer(value) or value < 1:
                    problems.append(f"{label}: turn_damage must be a positive integer")
            if "ends_on_hit" in effects and not isinstance(effects["ends_on_hit"], bool):
                problems.append(f"{label}: ends_on_hit must be a boolean")

    for technique_id in sorted(techniques):
        technique = _load_json(root, f"data/techniques/{technique_id}.json")
        label = f"technique {technique_id}"
        if technique.get("schema_version") != 3 \
                or not _is_integer(technique.get("schema_version")):
            problems.append(f"{label}: unsupported schema version")
        if technique.get("id") != technique_id:
            problems.append(f"{label}: id must match its file name")
        for field in ("name", "brush_name", "description", "discipline"):
            value = technique.get(field)
            if not isinstance(value, str) or not value:
                problems.append(f"{label}: {field} must be non-empty")
        for field in ("qi_cost", "power"):
            value = technique.get(field)
            if not _is_integer(value) or value < 1:
                problems.append(f"{label}: {field} must be a positive integer")
        hp_cost = technique.get("hp_cost")
        if not _is_integer(hp_cost) or hp_cost < 0:
            problems.append(f"{label}: hp_cost must be a non-negative integer")
        accuracy = technique.get("accuracy")
        if not _is_integer(accuracy) or not 1 <= accuracy <= 100:
            problems.append(f"{label}: accuracy must be between 1 and 100")
        speed = technique.get("speed")
        if not _is_integer(speed) or abs(speed) > 20:
            problems.append(f"{label}: speed must be a small integer")
        for field in ("method_tags", "weapon_requirements", "fusion_tags", "learn_sources"):
            value = technique.get(field)
            if not isinstance(value, list) or any(
                not isinstance(entry, str) or not entry for entry in value
            ) or len(set(value)) != len(value):
                problems.append(f"{label}: {field} must be unique non-empty strings")
        if technique.get("fusion_role") not in {"component", "result"}:
            problems.append(f"{label}: fusion_role must be component or result")
        if not isinstance(technique.get("can_glean"), bool):
            problems.append(f"{label}: can_glean must be a boolean")
        scaling = technique.get("mastery_scaling")
        if not isinstance(scaling, dict) or not scaling:
            problems.append(f"{label}: mastery_scaling must be an object")
        elif any(not _is_integer(value) or value < 0 for value in scaling.values()):
            problems.append(f"{label}: mastery_scaling values must be non-negative integers")
        _validate_status_entries(
            technique.get("status_effects"), {"enemy", "self"}, status_effects, label, problems
        )

    for character_id in sorted(characters):
        character = _load_json(root, f"data/characters/{character_id}.json")
        label = f"character {character_id}"
        max_qi = character.get("max_qi")
        if not _is_integer(max_qi) or max_qi < 1:
            problems.append(f"{label}: max_qi must be a positive integer")
        inventory = character.get("starting_inventory")
        if not isinstance(inventory, dict):
            problems.append(f"{label}: starting_inventory must be an object")
        else:
            for item_id, quantity in inventory.items():
                if item_id not in item_definitions:
                    problems.append(f"{label}: unknown starting item '{item_id}'")
                if not _is_integer(quantity) or quantity < 1:
                    problems.append(f"{label}: starting item '{item_id}' needs a positive quantity")

    for enemy_id in sorted(enemies):
        enemy = _load_json(root, f"data/enemies/{enemy_id}.json")
        if "attack_status_effects" in enemy:
            _validate_status_entries(
                enemy.get("attack_status_effects"), {"player"}, status_effects,
                f"enemy {enemy_id}", problems
            )

    terrain_names = {"empty", "grass", "dirt", "road", "stone", "yard", "water"}
    solid_kinds = _solid_prop_kinds(root)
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
        for collision in definition.get("collision", []):
            try:
                if float(collision["w"]) <= 0 or float(collision["h"]) <= 0:
                    problems.append(f"map {map_id}: collision wall must have positive size")
            except (KeyError, TypeError, ValueError):
                problems.append(f"map {map_id}: collision wall needs x, y, w and h")
        if _boundary_open(definition):
            problems.append(f"map {map_id}: walkable boundary is open")
        for npc in definition.get("npcs", []):
            dialogue_id = npc.get("dialogue")
            encounter_id = npc.get("encounter")
            shop_id = npc.get("shop_id")
            if not dialogue_id and not encounter_id and not shop_id:
                problems.append(f"map {map_id}: npc '{npc.get('id')}' has no dialogue or action")
            if shop_id and not (root / f"data/shops/{shop_id}.json").is_file():
                problems.append(f"map {map_id}: npc '{npc.get('id')}' has missing shop")
            if dialogue_id and not (root / f"data/dialogue/{dialogue_id}.json").is_file():
                problems.append(f"map {map_id}: npc '{npc.get('id')}' has missing dialogue")
            if encounter_id and encounter_id not in battles:
                problems.append(f"map {map_id}: npc '{npc.get('id')}' has missing battle")
            sprite = npc.get("sprite")
            if sprite and not (root / f"assets/characters/{sprite}.png").is_file():
                problems.append(f"map {map_id}: npc '{npc.get('id')}' has missing sprite")
        prop_kinds = [prop.get("kind") for prop in definition.get("props", [])]
        for prop in definition.get("props", []):
            kind = prop.get("kind")
            # Grass clumps and blossom trees are drawn scenery sheets, not props.
            if kind in ("decal_grass", "blossom_tree"):
                variants = (("grass", "grass_2", "grass_3") if kind == "decal_grass"
                            else ("tree", "tree_2", "tree_3"))
                for variant in variants:
                    if not (root / f"assets/scenery/{variant}.png").is_file():
                        problems.append(f"map {map_id}: missing scenery '{variant}'")
                continue
            if kind and not (root / f"assets/props/{kind}.png").is_file():
                problems.append(f"map {map_id}: missing prop '{kind}'")
            if kind in ("lantern_post", "signpost"):
                variant = f"{kind}_2"
                if not (root / f"assets/props/{variant}.png").is_file():
                    problems.append(f"map {map_id}: missing prop variant '{variant}'")
            if kind in solid_kinds and (not isinstance(prop.get("x"), (int, float))
                                        or not isinstance(prop.get("y"), (int, float))):
                problems.append(f"map {map_id}: solid prop '{kind}' needs numeric x and y")
        for portal in definition.get("portals", []):
            target = portal.get("destination_map")
            if target and target not in maps:
                problems.append(f"map {map_id}: portal '{portal.get('id')}' targets missing map")
            elif target:
                target_definition = _load_json(root, f"data/world/{target}.json")
                if portal.get("destination_spawn") not in target_definition.get("spawns", {}):
                    problems.append(
                        f"map {map_id}: portal '{portal.get('id')}' targets missing spawn")
            visual = portal.get("visual")
            if not visual:
                problems.append(f"map {map_id}: portal '{portal.get('id')}' has no visual marker")
            elif visual == "house":
                if "house" not in prop_kinds:
                    problems.append(f"map {map_id}: portal '{portal.get('id')}' has no house marker")
            elif visual == "inn_exit_sign":
                if map_id != "inn" or not portal.get("walk_in"):
                    problems.append(
                        f"map {map_id}: portal '{portal.get('id')}' cannot use the inn exit sign")
            elif visual == "signpost":
                if "signpost" not in prop_kinds:
                    problems.append(
                        f"map {map_id}: portal '{portal.get('id')}' has no signpost marker")
            else:
                problems.append(
                    f"map {map_id}: portal '{portal.get('id')}' has unknown visual '{visual}'")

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
            conditions = entry.get("requires", {})
            if not isinstance(conditions, dict):
                conditions = {}
            quest_id = conditions.get("quest_id")
            if quest_id and quest_id not in quests:
                problems.append(f"dialogue {dialogue_id}: start requires missing quest '{quest_id}'")
            legacy_journal = conditions.get("legacy_journal")
            if legacy_journal and legacy_journal not in event_journal_ids:
                problems.append(
                    f"dialogue {dialogue_id}: start requires unknown legacy journal '{legacy_journal}'"
                )
        for node_id, node in dialogue.get("nodes", {}).items():
            for option in node.get("options", []):
                conditions = option.get("requires", {})
                if isinstance(conditions, dict):
                    legacy_journal = conditions.get("legacy_journal")
                    if legacy_journal and legacy_journal not in event_journal_ids:
                        problems.append(
                            f"dialogue {dialogue_id}/{node_id}: unknown legacy journal "
                            f"'{legacy_journal}'"
                        )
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
        label = f"battle {battle_id}"
        enemy_id = battle.get("enemy_id")
        if enemy_id and enemy_id not in enemies:
            problems.append(f"{label}: unknown enemy '{enemy_id}'")
        player_id = battle.get("player_id")
        character = {}
        if player_id and player_id not in characters:
            problems.append(f"{label}: unknown player '{player_id}'")
        elif player_id:
            character = _load_json(root, f"data/characters/{player_id}.json")
        technique_id = battle.get("technique_id")
        technique = {}
        if technique_id and technique_id not in techniques:
            problems.append(f"{label}: unknown technique '{technique_id}'")
        elif technique_id:
            technique = _load_json(root, f"data/techniques/{technique_id}.json")
        item_id = battle.get("item_id")
        if item_id and item_id not in item_definitions:
            problems.append(f"{label}: unknown item '{item_id}'")
        elif item_id:
            effect = item_definitions[item_id].get("effect")
            contexts = effect.get("contexts", []) if isinstance(effect, dict) else []
            if "battle" not in contexts:
                problems.append(f"{label}: item '{item_id}' is not usable in battle")
        if character and technique:
            qi_cost = technique.get("qi_cost")
            max_qi = character.get("max_qi")
            if _is_integer(qi_cost) and _is_integer(max_qi) and qi_cost > max_qi:
                problems.append(f"{label}: technique costs more Qi than the player can hold")
    return problems


def _rect_contains_point(rects: list[tuple[float, float, float, float]], x: float, y: float,
                         margin: float = 0.0) -> bool:
    return any(x0 - margin <= x <= x1 + margin and y0 - margin <= y <= y1 + margin
               for x0, y0, x1, y1 in rects)


def _reachable_cells(definition: dict, starts: list[tuple[float, float]],
                     targets: list[tuple[str, float, float]],
                     blocked: list[tuple[float, float, float, float]]) -> list[str]:
    """BFS on an 8 px grid from spawns, returning target labels not reached."""
    width = int(definition.get("width", 0)) * 16
    height = int(definition.get("height", 0)) * 16
    cell = 8
    cols, rows = width // cell, height // cell
    queue: list[tuple[int, int]] = []
    seen: set[tuple[int, int]] = set()
    for sx, sy in starts:
        ix, iy = int(sx // cell), int(sy // cell)
        if 0 <= ix < cols and 0 <= iy < rows and not _rect_contains_point(
            blocked, (ix + 0.5) * cell, (iy + 0.5) * cell, 5.0
        ):
            if (ix, iy) not in seen:
                seen.add((ix, iy))
                queue.append((ix, iy))
    while queue:
        ix, iy = queue.pop(0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = ix + dx, iy + dy
            if not (0 <= nx < cols and 0 <= ny < rows) or (nx, ny) in seen:
                continue
            cx, cy = (nx + 0.5) * cell, (ny + 0.5) * cell
            if _rect_contains_point(blocked, cx, cy, 5.0):
                continue
            seen.add((nx, ny))
            queue.append((nx, ny))
    missing: list[str] = []
    for label, tx, ty in targets:
        found = False
        radius = 2
        tx_i, ty_i = int(tx // cell), int(ty // cell)
        for oy in range(-radius, radius + 1):
            for ox in range(-radius, radius + 1):
                if (tx_i + ox, ty_i + oy) in seen:
                    found = True
                    break
            if found:
                break
        if not found:
            missing.append(label)
    return missing


def validate_slice_content(root: Path = ROOT) -> list[str]:
    """Cross-check shops, recipes, cultivation data, world systems and reachability."""
    problems: list[str] = []
    items = _content_ids(root, "items")
    equipment = _content_ids(root, "equipment")
    recipes = _content_ids(root, "recipes")
    methods = _content_ids(root, "cultivation_methods")
    styles = _content_ids(root, "styles")
    meridians = _content_ids(root, "meridians")
    techniques = _content_ids(root, "techniques")
    fusions = _content_ids(root, "fusions")
    battles = _content_ids(root, "battles")
    characters = _content_ids(root, "characters")
    realms = {"third_rate", "second_rate"}
    shops = _content_ids(root, "shops")

    for shop_id in sorted(shops):
        shop = _load_json(root, f"data/shops/{shop_id}.json")
        label = f"shop {shop_id}"
        if shop.get("schema_version") != 1 or shop.get("id") != shop_id:
            problems.append(f"{label}: schema_version or id is invalid")
        rate = shop.get("sell_rate_percent")
        if not _is_integer(rate) or not 1 <= rate <= 100:
            problems.append(f"{label}: sell_rate_percent must be 1-100")
        stock = shop.get("stock")
        if not isinstance(stock, list) or not stock:
            problems.append(f"{label}: stock must be a non-empty list")
            continue
        seen_items: set[str] = set()
        for entry in stock:
            if not isinstance(entry, dict):
                problems.append(f"{label}: stock entry must be an object")
                continue
            item_id = entry.get("item_id")
            if item_id not in items:
                problems.append(f"{label}: unknown stock item '{item_id}'")
            if not isinstance(item_id, str) or item_id in seen_items:
                problems.append(f"{label}: duplicate or invalid stock item '{item_id}'")
            seen_items.add(str(item_id))
            price = entry.get("price")
            count = entry.get("stock")
            if not _is_integer(price) or price < 1:
                problems.append(f"{label}: stock '{item_id}' needs a positive integer price")
            if not _is_integer(count) or count < 1:
                problems.append(f"{label}: stock '{item_id}' needs a positive integer stock")

    for recipe_id in sorted(recipes):
        recipe = _load_json(root, f"data/recipes/{recipe_id}.json")
        label = f"recipe {recipe_id}"
        if recipe.get("station") not in {"alchemy", "forge"}:
            problems.append(f"{label}: station must be alchemy or forge")
        if recipe.get("output_item_id") not in items:
            problems.append(f"{label}: unknown output item '{recipe.get('output_item_id')}'")
        ingredients = recipe.get("ingredients")
        if not isinstance(ingredients, dict) or not ingredients:
            problems.append(f"{label}: ingredients must be a non-empty object")
        else:
            for item_id, quantity in ingredients.items():
                if item_id not in items:
                    problems.append(f"{label}: unknown ingredient '{item_id}'")
                if not _is_integer(quantity) or quantity < 1:
                    problems.append(f"{label}: ingredient '{item_id}' needs a positive quantity")
        for field in ("output_quantity", "silver_cost", "time_days"):
            if not _is_integer(recipe.get(field)) or int(recipe[field]) < 0:
                problems.append(f"{label}: {field} must be a non-negative integer")

    for method_id in sorted(methods):
        method = _load_json(root, f"data/cultivation_methods/{method_id}.json")
        label = f"cultivation method {method_id}"
        if not isinstance(method.get("family"), str) or not method.get("family"):
            problems.append(f"{label}: family must be non-empty")
        realm_ids = method.get("realm_ids")
        if not isinstance(realm_ids, list) or not realm_ids or any(r not in realms for r in realm_ids):
            problems.append(f"{label}: realm_ids must reference known realms")
        meridian_ids = method.get("meridian_ids")
        if not isinstance(meridian_ids, list) or not meridian_ids:
            problems.append(f"{label}: meridian_ids must be a non-empty list")
        else:
            for meridian_id in meridian_ids:
                if meridian_id not in meridians:
                    problems.append(f"{label}: unknown meridian '{meridian_id}'")
        action = method.get("training_action")
        if not isinstance(action, dict) or not _is_integer(action.get("time_days")) \
                or int(action["time_days"]) < 1:
            problems.append(f"{label}: training_action needs a positive time_days")

    for style_id in sorted(styles):
        style = _load_json(root, f"data/styles/{style_id}.json")
        label = f"style {style_id}"
        families = style.get("weapon_families")
        if not isinstance(families, list) or any(not isinstance(f, str) or not f for f in families):
            problems.append(f"{label}: weapon_families must be a list of strings")
        cost = style.get("learn_cost")
        if not isinstance(cost, dict) or not _is_integer(cost.get("days")) \
                or not _is_integer(cost.get("insight")) or cost["days"] < 0 or cost["insight"] < 0:
            problems.append(f"{label}: learn_cost needs non-negative days and insight")

    for meridian_id in sorted(meridians):
        meridian = _load_json(root, f"data/meridians/{meridian_id}.json")
        label = f"meridian {meridian_id}"
        if meridian.get("realm_id") not in realms:
            problems.append(f"{label}: unknown realm '{meridian.get('realm_id')}'")
        for field in ("order", "insight_cost", "time_days", "qi_bonus"):
            if not _is_integer(meridian.get(field)) or int(meridian[field]) < 0:
                problems.append(f"{label}: {field} must be a non-negative integer")
    chain = sorted(
        (_load_json(root, f"data/meridians/{m}.json") for m in meridians),
        key=lambda record: int(record.get("order", 0)),
    )
    orders = [int(record.get("order", 0)) for record in chain]
    if orders != list(range(1, len(orders) + 1)):
        problems.append("meridians: order values must form 1..N without gaps")

    for fusion_id in sorted(fusions):
        fusion = _load_json(root, f"data/fusions/{fusion_id}.json")
        label = f"fusion {fusion_id}"
        parents = fusion.get("parent_technique_ids")
        if not isinstance(parents, list) or len(parents) != 2:
            problems.append(f"{label}: parent_technique_ids must list two techniques")
        else:
            for technique_id in parents:
                if technique_id not in techniques:
                    problems.append(f"{label}: unknown parent technique '{technique_id}'")
        if fusion.get("result_technique_id") not in techniques:
            problems.append(f"{label}: unknown result technique '{fusion.get('result_technique_id')}'")

    for equipment_id in sorted(equipment):
        record = _load_json(root, f"data/equipment/{equipment_id}.json")
        label = f"equipment {equipment_id}"
        if record.get("kind") != "weapon" or not isinstance(record.get("family"), str):
            problems.append(f"{label}: weapon needs a family")
        if not _is_integer(record.get("attack_bonus")) or int(record["attack_bonus"]) < 0:
            problems.append(f"{label}: attack_bonus must be non-negative")

    for character_id in sorted(characters):
        character = _load_json(root, f"data/characters/{character_id}.json")
        label = f"character {character_id}"
        if character.get("starting_method_id") not in methods:
            problems.append(f"{label}: unknown starting_method_id")
        if character.get("starting_style_id") not in styles:
            problems.append(f"{label}: unknown starting_style_id")
        weapon_id = (character.get("starting_equipment") or {}).get("weapon_id")
        if weapon_id and weapon_id not in equipment:
            problems.append(f"{label}: unknown starting weapon '{weapon_id}'")
        for recipe_id in character.get("starting_recipes", []):
            if recipe_id not in recipes:
                problems.append(f"{label}: unknown starting recipe '{recipe_id}'")
        for item_id in character.get("starting_inventory", {}):
            if item_id not in items:
                problems.append(f"{label}: unknown starting item '{item_id}'")

    solid_props = _solid_prop_kinds(root)
    for map_id in sorted(_content_ids(root, "world")):
        definition = _load_json(root, f"data/world/{map_id}.json")
        label = f"map {map_id}"
        tile = int(definition.get("tile_size", 16))
        width_px = int(definition.get("width", 0)) * tile
        height_px = int(definition.get("height", 0)) * tile
        blocked: list[tuple[float, float, float, float]] = []
        for entry in definition.get("collision", []):
            try:
                cx, cy, w, h = (float(entry[k]) for k in ("x", "y", "w", "h"))
            except (KeyError, TypeError, ValueError):
                continue
            blocked.append((cx - w * 0.5, cy - h * 0.5, cx + w * 0.5, cy + h * 0.5))

        rows = definition.get("rows", [])
        legend = definition.get("legend", {})
        water_cells = [
            (x, y) for y, row in enumerate(rows) for x, ch in enumerate(row)
            if legend.get(ch) == "water"
        ]
        if water_cells:
            bounds = (
                min(x for x, _ in water_cells) * tile, min(y for _, y in water_cells) * tile,
                (max(x for x, _ in water_cells) + 1) * tile, (max(y for _, y in water_cells) + 1) * tile,
            )
            for area in definition.get("water_areas", []):
                try:
                    ax, ay, aw, ah = (int(area[k]) for k in ("x", "y", "w", "h"))
                except (KeyError, TypeError, ValueError):
                    problems.append(f"{label}: water_area needs x, y, w, h")
                    continue
                if ax < bounds[0] or ay < bounds[1] or ax + aw > bounds[2] or ay + ah > bounds[3]:
                    problems.append(f"{label}: water_area {ax},{ay},{aw},{ah} leaves the water tiles")
        elif definition.get("water_areas"):
            problems.append(f"{label}: water_areas exist without water tiles")

        harvest_ids: set[str] = set()
        for node in definition.get("harvest_nodes", []):
            node_id = node.get("id")
            if not isinstance(node_id, str) or not node_id or node_id in harvest_ids:
                problems.append(f"{label}: harvest node id is missing or duplicated")
            harvest_ids.add(str(node_id))
            if node.get("item_id") not in items:
                problems.append(f"{label}: harvest node '{node_id}' has unknown item '{node.get('item_id')}'")
            if not _is_integer(node.get("respawn_days")) or int(node.get("respawn_days")) < 1:
                problems.append(f"{label}: harvest node '{node_id}' needs positive respawn_days")
            if not _is_integer(node.get("quantity")) or int(node.get("quantity")) < 1:
                problems.append(f"{label}: harvest node '{node_id}' needs positive quantity")
        for station in definition.get("stations", []):
            if station.get("kind") not in {"alchemy", "forge"}:
                problems.append(f"{label}: station '{station.get('id')}' has unknown kind")
            sprite = station.get("sprite")
            if sprite and not (root / f"assets/props/{sprite}.png").is_file():
                problems.append(f"{label}: station '{station.get('id')}' has missing prop '{sprite}'")

        zone_ids: set[str] = set()
        for zone in definition.get("encounter_zones", []):
            zone_id = str(zone.get("id", ""))
            if not zone_id or zone_id in zone_ids:
                problems.append(f"{label}: encounter zone id is missing or duplicated")
            zone_ids.add(zone_id)
            rect = zone.get("rect")
            if not isinstance(rect, list) or len(rect) != 4:
                problems.append(f"{label}: encounter zone '{zone_id}' needs [x, y, w, h]")
                continue
            x, y, w, h = (float(v) for v in rect)
            if w <= 0 or h <= 0 or x < 0 or y < 0 or x + w > width_px or y + h > height_px:
                problems.append(f"{label}: encounter zone '{zone_id}' leaves the map")
            if not _is_integer(zone.get("step_chance_percent")) \
                    or not 1 <= int(zone["step_chance_percent"]) <= 100:
                problems.append(f"{label}: encounter zone '{zone_id}' chance must be 1-100")
            if not _is_integer(zone.get("grace_steps")) or int(zone["grace_steps"]) < 0:
                problems.append(f"{label}: encounter zone '{zone_id}' grace_steps must be >= 0")
            table = zone.get("table")
            if not isinstance(table, list) or not table:
                problems.append(f"{label}: encounter zone '{zone_id}' needs a table")
                continue
            for entry in table:
                if not isinstance(entry, dict) or entry.get("encounter_id") not in battles:
                    problems.append(f"{label}: encounter zone '{zone_id}' has unknown battle")
                elif not _is_integer(entry.get("weight")) or int(entry["weight"]) < 1:
                    problems.append(f"{label}: encounter zone '{zone_id}' weights must be positive")

        for npc in definition.get("npcs", []):
            shop_id = npc.get("shop_id")
            if shop_id and shop_id not in shops:
                problems.append(f"{label}: npc '{npc.get('id')}' references unknown shop '{shop_id}'")

        points: list[tuple[str, float, float]] = []
        starts: list[tuple[float, float]] = []
        for spawn_id, point in definition.get("spawns", {}).items():
            if isinstance(point, list) and len(point) == 2:
                starts.append((float(point[0]), float(point[1])))
                points.append((f"spawn {spawn_id}", float(point[0]), float(point[1])))
        for portal in definition.get("portals", []):
            points.append((f"portal {portal.get('id')}", float(portal.get("x", 0)), float(portal.get("y", 0))))
        for npc in definition.get("npcs", []):
            points.append((f"npc {npc.get('id')}", float(npc.get("x", 0)), float(npc.get("y", 0))))
        for station in definition.get("stations", []):
            points.append((f"station {station.get('id')}",
                           float(station.get("x", 0)), float(station.get("y", 0))))
        for node in definition.get("harvest_nodes", []):
            points.append((f"harvest {node.get('id')}", float(node.get("x", 0)), float(node.get("y", 0))))
        for enemy in definition.get("enemies", []):
            points.append((f"enemy {enemy.get('id')}", float(enemy.get("x", 0)), float(enemy.get("y", 0))))
        for prop in definition.get("props", []):
            if prop.get("kind") in solid_props and not isinstance(prop.get("x"), (int, float)):
                problems.append(f"{label}: solid prop '{prop.get('kind')}' needs numeric coordinates")
        for point_label, px, py in points:
            if not (0 <= px <= width_px and 0 <= py <= height_px):
                problems.append(f"{label}: {point_label} leaves the map")
            elif _rect_contains_point(blocked, px, py):
                problems.append(f"{label}: {point_label} is inside a collision wall")
        if starts:
            missing = _reachable_cells(definition, starts, points, blocked)
            for point_label in missing:
                problems.append(f"{label}: {point_label} is not reachable from a spawn")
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
    problems.extend(validate_slice_content(root))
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


# Windows access violation (0xC0000005) seen occasionally during Godot's asset
# reimport. It is transient: a second launch imports the same cache cleanly.
TRANSIENT_GODOT_STATUSES = (3221225477, -1073741819)


def is_transient_godot_crash(returncode: int) -> bool:
    return returncode in TRANSIENT_GODOT_STATUSES


def run_command(command: list[str], cwd: Path = ROOT) -> bool:
    print(f"+ {' '.join(command)}")
    try:
        result = subprocess.run(command, cwd=cwd, check=False)
    except OSError as exc:
        print(f"ERROR: could not run command: {exc}", file=sys.stderr)
        return False
    return result.returncode == 0


def run_godot(arguments: list[str], retries: int = 1) -> bool:
    executable = godot_executable()
    if executable is None:
        print("ERROR: Godot 4 was not found on PATH.", file=sys.stderr)
        return False
    command = [executable, *arguments]
    attempt = 0
    while True:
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
        if attempt < retries and is_transient_godot_crash(result.returncode):
            attempt += 1
            print(f"WARNING: Godot exited with transient crash status "
                  f"{result.returncode}; retrying ({attempt}/{retries}).", file=sys.stderr)
            continue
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
    # test_assets_match_their_generator verifies the generated assets, so do
    # not run the same full rebuild twice in one check.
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
