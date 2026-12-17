class_name BattleContent
extends RefCounted

const CharacterStateModel = preload("res://scripts/character/character_state.gd")
const ItemContent = preload("res://scripts/inventory/item_content.gd")
const StatusContent = preload("res://scripts/status/status_content.gd")
const StatusRules = preload("res://scripts/status/status_rules.gd")
const CultivationContentLoader = preload("res://scripts/progression/cultivation_content.gd")
const CultivationRules = preload("res://scripts/progression/cultivation_rules.gd")
const JsonRecord = preload("res://scripts/content/json_record.gd")
const TECHNIQUE_SCHEMA_VERSION: int = 3
const BASIC_STYLE := {
	"id": "", "name": "Basic", "power_modifier": 0, "accuracy": 100, "speed_modifier": 0,
}

static func load_encounter(encounter_id: StringName) -> Dictionary:
	var encounter := _load_record("battles", encounter_id)
	if encounter.is_empty():
		return {}

	var player_id := _read_id(encounter, "player_id", "battle")
	var enemy_id := _read_id(encounter, "enemy_id", "battle")
	var technique_id := _read_id(encounter, "technique_id", "battle")
	var item_id := _read_id(encounter, "item_id", "battle")
	if player_id.is_empty() or enemy_id.is_empty() or technique_id.is_empty() or item_id.is_empty():
		return {}

	var player := _load_record("characters", StringName(player_id))
	var enemy := _load_record("enemies", StringName(enemy_id))
	var technique := _load_record("techniques", StringName(technique_id), TECHNIQUE_SCHEMA_VERSION)
	var item := ItemContent.load_definition(StringName(item_id))
	if player.is_empty() or enemy.is_empty() or technique.is_empty() or item.is_empty():
		return {}
	if not _validate_combatant(player, true) or not _validate_combatant(enemy, false):
		return {}
	var technique_error := validate_technique(technique)
	if not technique_error.is_empty():
		push_error("Technique '%s' is invalid: %s" % [technique_id, technique_error])
		return {}
	if int(technique["qi_cost"]) > int(player["max_qi"]):
		push_error("Technique '%s' costs more Qi than '%s' can hold." % [technique_id, player_id])
		return {}
	if int(technique["hp_cost"]) >= int(player["max_hp"]):
		push_error("Technique '%s' costs too much HP for '%s'." % [technique_id, player_id])
		return {}
	var status_definitions: Dictionary = StatusContent.load_all()
	var technique_status_error := _collect_status_effects(
		technique.get("status_effects"),
		["enemy", "self"],
		"Technique '%s'" % technique_id,
		status_definitions
	)
	if not technique_status_error.is_empty():
		push_error(technique_status_error)
		return {}
	var enemy_statuses: Variant = enemy.get("attack_status_effects", [])
	var enemy_status_error := _collect_status_effects(
		enemy_statuses,
		["player"],
		"Enemy '%s'" % enemy_id,
		status_definitions
	)
	if not enemy_status_error.is_empty():
		push_error(enemy_status_error)
		return {}
	var effect: Dictionary = item.get("effect", {})
	var contexts: Variant = effect.get("contexts", [])
	if not ["heal_hp", "restore_qi", "cure_poison"].has(effect.get("kind")) \
	or not contexts is Array or not contexts.has("battle"):
		push_error("Item '%s' is not usable in battle." % item_id)
		return {}
	var reward: Variant = encounter.get("reward")
	if not reward is Dictionary \
	or not _has_nonnegative_integer(reward, "silver") \
	or not _has_nonnegative_integer(reward, "training_insight"):
		push_error("Battle '%s' has an invalid reward record." % encounter_id)
		return {}
	var glean_ids: Array = []
	var glean_error := _collect_glean_techniques(enemy, glean_ids)
	if not glean_error.is_empty():
		push_error(glean_error)
		return {}

	_normalize_integers(player, ["max_hp", "attack", "defense", "speed", "max_qi"])
	_normalize_integers(enemy, ["max_hp", "attack", "defense", "speed"])
	_normalize_technique(technique)
	_normalize_effect_entries(technique["status_effects"])
	if enemy.has("attack_status_effects"):
		_normalize_effect_entries(enemy["attack_status_effects"])
	_normalize_integers(reward, ["silver", "training_insight"])
	return {
		"id": encounter_id,
		"player": player,
		"enemy": enemy,
		"technique": technique,
		"item": item,
		"item_quantity": 0,
		"reward": reward.duplicate(true),
		"status_definitions": status_definitions,
		"glean_technique_ids": glean_ids,
	}

static func validate_technique(technique: Dictionary) -> String:
	var expected_keys: Array[String] = [
		"schema_version", "id", "name", "description", "brush_name", "qi_cost", "hp_cost",
		"power", "discipline", "method_tags", "weapon_requirements", "accuracy", "speed",
		"status_effects", "mastery_scaling", "fusion_tags", "fusion_role", "learn_sources",
		"can_glean",
	]
	if not _has_exact_keys(technique, expected_keys):
		return "technique has missing or unsupported fields"
	if not _is_integral_number(technique.get("schema_version")) \
	or int(technique["schema_version"]) != TECHNIQUE_SCHEMA_VERSION:
		return "unsupported technique schema version"
	for key in ["name", "description", "brush_name", "discipline"]:
		if not _is_nonempty_string(technique.get(key)):
			return "'%s' must be a non-empty string" % key
	for key in ["qi_cost", "hp_cost"]:
		if not _has_nonnegative_integer(technique, key):
			return "'%s' must be a non-negative integer" % key
	if int(technique["qi_cost"]) + int(technique["hp_cost"]) < 1:
		return "technique must cost Qi or HP"
	if not _has_positive_integer(technique, "power"):
		return "power must be a positive integer"
	if not _is_integer_in_range(technique, "accuracy", 1, 100):
		return "accuracy must be between 1 and 100"
	if not _is_integral_number(technique.get("speed")) \
	or absi(int(technique["speed"])) > 20:
		return "speed must be a small integer"
	if typeof(technique.get("can_glean")) != TYPE_BOOL:
		return "can_glean must be a boolean"
	if not ["component", "result", "none"].has(technique.get("fusion_role")):
		return "fusion_role is not supported"
	for key in ["method_tags", "weapon_requirements", "fusion_tags", "learn_sources"]:
		var value: Variant = technique.get(key)
		if not value is Array:
			return "'%s' must be a list" % key
		for entry in value:
			if not _is_nonempty_string(entry):
				return "'%s' must contain non-empty strings" % key
	var scaling: Variant = technique.get("mastery_scaling")
	if not scaling is Dictionary or scaling.size() != 1 \
	or not scaling.has("power_per_10_mastery") \
	or not _has_nonnegative_integer(scaling, "power_per_10_mastery"):
		return "mastery_scaling must hold power_per_10_mastery"
	if not technique.get("status_effects") is Array:
		return "status_effects must be a list"
	return ""

static func load_character_definition(character_id: StringName) -> Dictionary:
	return _load_record("characters", character_id)

static func prepare_encounter(
	encounter: Dictionary,
	character: CharacterState
) -> Dictionary:
	if encounter.is_empty():
		push_error("Cannot prepare an empty battle encounter.")
		return {}
	if character == null:
		push_error("Cannot prepare a battle without current-character state.")
		return {}
	var character_error := CharacterState.validate_save_record(character.to_save_record())
	if not character_error.is_empty():
		push_error("Cannot prepare battle from invalid character state: %s" % character_error)
		return {}

	var prepared := encounter.duplicate(true)
	var player: Dictionary = prepared["player"]
	for stat_id in CharacterStateModel.COMBAT_STAT_IDS:
		player[stat_id] = character.combat_stats[stat_id]
	player["current_hp"] = character.current_hp
	player["current_qi"] = character.current_qi
	var weapon_id := StringName(character.equipment["weapon_id"])
	var weapon_family := "unarmed"
	if not weapon_id.is_empty():
		var weapon := _load_record("equipment", weapon_id)
		if weapon.is_empty():
			return {}
		if weapon.get("kind") != "weapon" or not _has_nonnegative_integer(weapon, "attack_bonus"):
			push_error("Equipment '%s' has an invalid weapon definition." % weapon_id)
			return {}
		player["attack"] += int(weapon["attack_bonus"])
		weapon_family = String(weapon.get("family", "unarmed"))

	# The active style shapes the basic attack when its requirements are met.
	var style: Dictionary = BASIC_STYLE.duplicate(true)
	var style_definition := CultivationContentLoader.load_style(character.active_style_id)
	if not style_definition.is_empty() \
	and CultivationRules.style_requirements_met(character, style_definition, weapon_family).is_empty():
		style = {
			"id": String(style_definition["id"]),
			"name": String(style_definition["name"]),
			"power_modifier": int(style_definition["power_modifier"]),
			"accuracy": int(style_definition["accuracy"]),
			"speed_modifier": int(style_definition["speed_modifier"]),
		}
		player["speed"] = int(player["speed"]) + int(style["speed_modifier"])
	prepared["style"] = style

	var technique: Dictionary = prepared["technique"]
	var technique_progress: Dictionary = character.known_techniques.get(
		String(technique["id"]),
		{}
	)
	var unlocked: bool = technique_progress.get("execution_unlocked", false)
	var lock_reason := "Technique is not unlocked."
	if unlocked:
		var method := CultivationContentLoader.load_method(character.active_method_id)
		var allowed_tags: Array = []
		for key in ["family", "tags", "technique_tags"]:
			var values: Variant = method.get(key, [])
			if values is Array:
				allowed_tags.append_array(values)
		var weapon_requirements: Array = technique.get("weapon_requirements", [])
		var method_tags: Array = technique.get("method_tags", [])
		if not weapon_requirements.is_empty() and not weapon_requirements.has(weapon_family):
			unlocked = false
			lock_reason = "Requires %s." % weapon_requirements[0]
		elif not method_tags.is_empty() and not _tags_match(method_tags, allowed_tags):
			unlocked = false
			lock_reason = "Your method cannot channel this technique."
	prepared["technique_available"] = unlocked
	prepared["technique_lock_reason"] = lock_reason
	if technique_progress is Dictionary and not technique_progress.is_empty():
		var scaling: Dictionary = technique.get("mastery_scaling", {})
		var mastery := int(technique_progress.get("mastery", 0))
		technique["power"] = int(technique["power"]) \
			+ int(scaling.get("power_per_10_mastery", 0)) * int(mastery / 10)

	prepared["glean_technique_id"] = ""
	for glean_id in prepared.get("glean_technique_ids", []):
		if not character.known_techniques.has(String(glean_id)):
			prepared["glean_technique_id"] = String(glean_id)
			break

	prepared["item_quantity"] = character.inventory.get(
		String(prepared["item"]["id"]),
		0
	)
	var battle_items: Array = []
	for item_id in ItemContent.load_all():
		var quantity := int(character.inventory.get(item_id, 0))
		if quantity <= 0:
			continue
		var definition: Dictionary = ItemContent.load_definition(StringName(item_id))
		var effect: Dictionary = definition.get("effect", {})
		if definition.is_empty() or effect.is_empty():
			continue
		var contexts: Variant = effect.get("contexts", [])
		if not contexts is Array or not contexts.has("battle"):
			continue
		if not ["heal_hp", "restore_qi", "cure_poison"].has(String(effect.get("kind", ""))):
			continue
		battle_items.append({
			"id": String(item_id),
			"name": String(definition.get("name", item_id)),
			"icon": String(definition.get("icon", "")),
			"quantity": quantity,
			"effect": effect.duplicate(true),
		})
	battle_items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["id"]) < String(b["id"]))
	prepared["battle_items"] = battle_items
	return prepared

static func _collect_glean_techniques(enemy: Dictionary, glean_ids: Array) -> String:
	var entries: Variant = enemy.get("glean_technique_ids", [])
	if not entries is Array:
		return "Enemy '%s' glean_technique_ids must be a list." % enemy.get("id", "")
	for entry in entries:
		if not _is_nonempty_string(entry):
			return "Enemy '%s' has an invalid glean technique ID." % enemy.get("id", "")
		var gleaned := _load_record("techniques", StringName(entry), TECHNIQUE_SCHEMA_VERSION)
		if gleaned.is_empty() or not bool(gleaned.get("can_glean", false)):
			return "Glean technique '%s' must exist and set can_glean." % entry
		glean_ids.append(String(entry))
	return ""

static func _load_record(
	folder: String,
	record_id: StringName,
	schema_version: int = 1
) -> Dictionary:
	return JsonRecord.load_data(folder, record_id, "Content record", schema_version)

static func _collect_status_effects(
	entries: Variant,
	allowed_targets: Array,
	label: String,
	status_definitions: Dictionary
) -> String:
	if not entries is Array:
		return "%s status_effects must be a list." % label
	for entry in entries:
		var entry_error := StatusRules.validate_effect_entry(entry, allowed_targets)
		if not entry_error.is_empty():
			return "%s: %s." % [label, entry_error]
		var status_id := String(entry["status_id"])
		if not status_definitions.has(status_id):
			var definition := StatusContent.load_definition(StringName(status_id))
			if definition.is_empty():
				return "%s refers to unknown status effect '%s'." % [label, status_id]
			status_definitions[status_id] = definition
	return ""

static func _normalize_effect_entries(entries: Array) -> void:
	for entry in entries:
		entry["duration"] = int(entry["duration"])

static func _normalize_technique(technique: Dictionary) -> void:
	for key in ["qi_cost", "hp_cost", "power", "accuracy", "speed"]:
		technique[key] = int(technique[key])
	var scaling: Dictionary = technique["mastery_scaling"]
	scaling["power_per_10_mastery"] = int(scaling["power_per_10_mastery"])

static func _read_id(record: Dictionary, key: String, record_name: String) -> String:
	var value: Variant = record.get(key)
	if value is String and not value.is_empty():
		return value
	push_error("Content record '%s' requires a non-empty '%s'." % [record_name, key])
	return ""

static func _validate_combatant(record: Dictionary, is_player: bool) -> bool:
	for key in ["max_hp", "speed"]:
		if not _has_positive_integer(record, key):
			push_error("Combatant '%s' has invalid '%s'." % [record.get("id", ""), key])
			return false
	for key in ["attack", "defense"]:
		if not _has_nonnegative_integer(record, key):
			push_error("Combatant '%s' has invalid '%s'." % [record.get("id", ""), key])
			return false
	if is_player and not _has_positive_integer(record, "max_qi"):
		push_error("Player '%s' has invalid max_qi." % record.get("id", ""))
		return false
	return true

static func _has_positive_integer(record: Dictionary, key: String) -> bool:
	return record.has(key) and _is_integral_number(record[key]) and record[key] > 0

static func _has_nonnegative_integer(record: Dictionary, key: String) -> bool:
	return record.has(key) and _is_integral_number(record[key]) and record[key] >= 0

static func _is_integer_in_range(record: Dictionary, key: String, minimum: int, maximum: int) -> bool:
	return record.has(key) and _is_integral_number(record[key]) \
		and int(record[key]) >= minimum and int(record[key]) <= maximum

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _normalize_integers(record: Dictionary, keys: Array[String]) -> void:
	for key in keys:
		record[key] = int(record[key])

static func _has_exact_keys(record: Dictionary, expected_keys: Array) -> bool:
	if record.size() != expected_keys.size():
		return false
	for key in expected_keys:
		if not record.has(key):
			return false
	return true

static func _tags_match(required: Array, allowed: Array) -> bool:
	for tag in required:
		if allowed.has(tag):
			return true
	return false
