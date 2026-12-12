class_name BattleContent
extends RefCounted

const SUPPORTED_SCHEMA_VERSION: int = 1
const CharacterStateModel = preload("res://scripts/character/character_state.gd")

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
	var technique := _load_record("techniques", StringName(technique_id))
	var item := _load_record("items", StringName(item_id))
	if player.is_empty() or enemy.is_empty() or technique.is_empty() or item.is_empty():
		return {}
	if not _validate_combatant(player, true) or not _validate_combatant(enemy, false):
		return {}
	if not _has_positive_integer(technique, "energy_cost") \
	or not _has_positive_integer(technique, "power"):
		push_error("Technique '%s' has invalid energy cost or power." % technique_id)
		return {}
	if technique["energy_cost"] > player["max_energy"]:
		push_error("Technique '%s' costs more energy than '%s' can hold." % [technique_id, player_id])
		return {}
	if not _has_positive_integer(item, "healing"):
		push_error("Item '%s' has invalid healing." % item_id)
		return {}
	var reward: Variant = encounter.get("reward")
	if not reward is Dictionary \
	or not _has_nonnegative_integer(reward, "silver") \
	or not _has_nonnegative_integer(reward, "training_insight"):
		push_error("Battle '%s' has an invalid reward record." % encounter_id)
		return {}

	_normalize_integers(player, ["max_hp", "attack", "defense", "speed", "max_energy"])
	_normalize_integers(enemy, ["max_hp", "attack", "defense", "speed"])
	_normalize_integers(technique, ["energy_cost", "power"])
	_normalize_integers(item, ["healing"])
	_normalize_integers(reward, ["silver", "training_insight"])
	return {
		"id": encounter_id,
		"player": player,
		"enemy": enemy,
		"technique": technique,
		"item": item,
		"item_quantity": 0,
		"reward": reward.duplicate(true),
	}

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
	player["current_energy"] = character.current_energy
	var weapon_id := StringName(character.equipment["weapon_id"])
	if not weapon_id.is_empty():
		var weapon := _load_record("equipment", weapon_id)
		if weapon.is_empty():
			return {}
		if weapon.get("kind") != "weapon" or not _has_nonnegative_integer(weapon, "attack_bonus"):
			push_error("Equipment '%s' has an invalid weapon definition." % weapon_id)
			return {}
		player["attack"] += int(weapon["attack_bonus"])

	prepared["item_quantity"] = character.inventory.get(
		String(prepared["item"]["id"]),
		0
	)
	var technique_progress: Dictionary = character.known_techniques.get(
		String(prepared["technique"]["id"]),
		{}
	)
	prepared["technique_available"] = technique_progress.get("execution_unlocked", false)
	return prepared

static func _load_record(folder: String, record_id: StringName) -> Dictionary:
	var path := "res://data/%s/%s.json" % [folder, record_id]
	if not FileAccess.file_exists(path):
		push_error("Missing content record: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Unable to read content record: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_error("Content record must be a JSON object: %s" % path)
		return {}
	if parsed.get("schema_version") != SUPPORTED_SCHEMA_VERSION \
	or parsed.get("id") != String(record_id):
		push_error("Content record '%s' has an invalid schema version or ID." % path)
		return {}
	return parsed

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
	if is_player and not _has_positive_integer(record, "max_energy"):
		push_error("Player '%s' has invalid max_energy." % record.get("id", ""))
		return false
	return true

static func _has_positive_integer(record: Dictionary, key: String) -> bool:
	return record.has(key) and _is_integral_number(record[key]) and record[key] > 0

static func _has_nonnegative_integer(record: Dictionary, key: String) -> bool:
	return record.has(key) and _is_integral_number(record[key]) and record[key] >= 0

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _normalize_integers(record: Dictionary, keys: Array[String]) -> void:
	for key in keys:
		record[key] = int(record[key])
