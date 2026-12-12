class_name CharacterState
extends RefCounted

const SAVE_RECORD_VERSION: int = 1
const ATTRIBUTE_IDS: Array[String] = [
	"strength",
	"agility",
	"constitution",
	"internal_energy",
	"comprehension",
	"martial_insight",
	"mental_fortitude",
]
const COMBAT_STAT_IDS: Array[String] = [
	"max_hp",
	"attack",
	"defense",
	"speed",
	"max_energy",
]
const SAVE_RECORD_KEYS: Array[String] = [
	"schema_version",
	"id",
	"name",
	"attributes",
	"realm_id",
	"combat_stats",
	"current_hp",
	"current_energy",
	"known_techniques",
	"equipment",
	"inventory",
	"silver",
	"training_insight",
]

var character_id: StringName = &""
var character_name: String = ""
var attributes: Dictionary = {}
var realm_id: StringName = &""
var combat_stats: Dictionary = {}
var current_hp: int = 0
var current_energy: int = 0
var known_techniques: Dictionary = {}
var equipment: Dictionary = {}
var inventory: Dictionary = {}
var silver: int = 0
var training_insight: int = 0

static func from_definition(definition: Dictionary) -> CharacterState:
	var combat_stats: Dictionary = {}
	for stat_id in COMBAT_STAT_IDS:
		if not definition.has(stat_id):
			push_error("Character definition is missing combat stat '%s'." % stat_id)
			return null
		combat_stats[stat_id] = definition[stat_id]

	var save_record := {
		"schema_version": SAVE_RECORD_VERSION,
		"id": definition.get("id", ""),
		"name": definition.get("name", ""),
		"attributes": definition.get("attributes", {}),
		"realm_id": definition.get("starting_realm_id", ""),
		"combat_stats": combat_stats,
		"current_hp": combat_stats.get("max_hp", 0),
		"current_energy": combat_stats.get("max_energy", 0),
		"known_techniques": {},
		"equipment": definition.get("starting_equipment", {"weapon_id": ""}),
		"inventory": definition.get("starting_inventory", {}),
		"silver": 0,
		"training_insight": 0,
	}
	return from_save_record(save_record)

static func from_save_record(record: Dictionary) -> CharacterState:
	var error_message := validate_save_record(record)
	if not error_message.is_empty():
		push_error("Invalid character save record: %s" % error_message)
		return null

	var state := CharacterState.new()
	state.character_id = StringName(record["id"])
	state.character_name = record["name"]
	state.realm_id = StringName(record["realm_id"])
	state.attributes = _normalized_integer_record(record["attributes"], ATTRIBUTE_IDS)
	state.combat_stats = _normalized_integer_record(record["combat_stats"], COMBAT_STAT_IDS)
	state.current_hp = int(record["current_hp"])
	state.current_energy = int(record["current_energy"])
	state.known_techniques = record["known_techniques"].duplicate(true)
	state.equipment = record["equipment"].duplicate(true)
	state.inventory = _normalized_integer_record(record["inventory"], record["inventory"].keys())
	state.silver = int(record["silver"])
	state.training_insight = int(record["training_insight"])
	return state

static func validate_save_record(record: Dictionary) -> String:
	if not _has_exact_keys(record, SAVE_RECORD_KEYS):
		return "character record has missing or unsupported fields"
	if not _is_integral_number(record["schema_version"]) \
	or int(record["schema_version"]) != SAVE_RECORD_VERSION:
		return "unsupported character record schema version"
	if not _is_nonempty_string(record.get("id")) or not _is_nonempty_string(record.get("name")):
		return "character ID and name are required"
	if not _is_nonempty_string(record.get("realm_id")):
		return "realm ID is required"

	var attribute_record: Variant = record.get("attributes")
	if not attribute_record is Dictionary or not _has_exact_keys(attribute_record, ATTRIBUTE_IDS):
		return "attributes must contain exactly the supported core attributes"
	for attribute_id in ATTRIBUTE_IDS:
		if not _is_integer_at_least(attribute_record, attribute_id, 1):
			return "attribute '%s' must be a positive integer" % attribute_id

	var stats_record: Variant = record.get("combat_stats")
	if not stats_record is Dictionary or not _has_exact_keys(stats_record, COMBAT_STAT_IDS):
		return "combat_stats must contain exactly the supported combat stats"
	for stat_id in COMBAT_STAT_IDS:
		var minimum: int = 1 if stat_id in ["max_hp", "max_energy"] else 0
		if not _is_integer_at_least(stats_record, stat_id, minimum):
			return "combat stat '%s' is invalid" % stat_id

	if not _is_integer_at_least(record, "current_hp", 0) \
	or record["current_hp"] > stats_record["max_hp"]:
		return "current_hp must be within max_hp"
	if not _is_integer_at_least(record, "current_energy", 0) \
	or record["current_energy"] > stats_record["max_energy"]:
		return "current_energy must be within max_energy"
	if not _validate_techniques(record.get("known_techniques")):
		return "known_techniques must contain valid comprehension, mastery, and execution state"
	if not _validate_equipment(record.get("equipment")):
		return "equipment must provide weapon_id and armor_id"
	if not _validate_inventory(record.get("inventory")):
		return "inventory must map item IDs to positive integer quantities"
	if not _is_integer_at_least(record, "silver", 0):
		return "silver must be a non-negative integer"
	if not _is_integer_at_least(record, "training_insight", 0):
		return "training_insight must be a non-negative integer"
	return ""

func to_save_record() -> Dictionary:
	return {
		"schema_version": SAVE_RECORD_VERSION,
		"id": String(character_id),
		"name": character_name,
		"attributes": attributes.duplicate(true),
		"realm_id": String(realm_id),
		"combat_stats": combat_stats.duplicate(true),
		"current_hp": current_hp,
		"current_energy": current_energy,
		"known_techniques": known_techniques.duplicate(true),
		"equipment": equipment.duplicate(true),
		"inventory": inventory.duplicate(true),
		"silver": silver,
		"training_insight": training_insight,
	}

static func _validate_techniques(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for technique_id in value:
		if not _is_nonempty_string(technique_id) or not value[technique_id] is Dictionary:
			return false
		var progress: Dictionary = value[technique_id]
		if not _is_integer_in_range(progress, "comprehension", 0, 100):
			return false
		if not _is_integer_in_range(progress, "mastery", 0, 100):
			return false
		if typeof(progress.get("execution_unlocked")) != TYPE_BOOL:
			return false
	return true

static func _validate_equipment(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for slot_id in ["weapon_id"]:
		if not value.has(slot_id) or typeof(value[slot_id]) != TYPE_STRING:
			return false
	return value.size() == 1

static func _validate_inventory(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for item_id in value:
		if not _is_nonempty_string(item_id) or not _is_integer_at_least(value, item_id, 1):
			return false
	return true

static func _is_integer_at_least(record: Dictionary, key: String, minimum: int) -> bool:
	return record.has(key) and _is_integral_number(record[key]) and int(record[key]) >= minimum

static func _is_integer_in_range(
	record: Dictionary,
	key: String,
	minimum: int,
	maximum: int
) -> bool:
	return _is_integer_at_least(record, key, minimum) and int(record[key]) <= maximum

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()

static func _has_exact_keys(record: Dictionary, expected_keys: Array) -> bool:
	if record.size() != expected_keys.size():
		return false
	for key in expected_keys:
		if not record.has(key):
			return false
	return true

static func _normalized_integer_record(record: Dictionary, keys: Array) -> Dictionary:
	var normalized: Dictionary = {}
	for key in keys:
		normalized[key] = int(record[key])
	return normalized
