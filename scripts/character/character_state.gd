class_name CharacterState
extends RefCounted

const SAVE_RECORD_VERSION: int = 3
const DEFAULT_METHOD_ID: String = "qinghe_inner_art"
const DEFAULT_STYLE_ID: String = "qinghe_fist"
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
	"max_qi",
]
const SAVE_RECORD_KEYS: Array[String] = [
	"schema_version",
	"id",
	"name",
	"attributes",
	"realm_id",
	"combat_stats",
	"current_hp",
	"current_qi",
	"known_techniques",
	"equipment",
	"inventory",
	"silver",
	"training_insight",
	"known_methods",
	"active_method_id",
	"known_styles",
	"active_style_id",
	"opened_meridians",
	"known_recipes",
	"harvested_nodes",
]
const V2_RECORD_KEYS: Array[String] = [
	"schema_version",
	"id",
	"name",
	"attributes",
	"realm_id",
	"combat_stats",
	"current_hp",
	"current_qi",
	"known_techniques",
	"equipment",
	"inventory",
	"silver",
	"training_insight",
]
const LEGACY_V1_COMBAT_STAT_IDS: Array[String] = [
	"max_hp",
	"attack",
	"defense",
	"speed",
	"max_energy",
]
const LEGACY_V1_RECORD_KEYS: Array[String] = [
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
var current_qi: int = 0
var known_techniques: Dictionary = {}
var equipment: Dictionary = {}
var inventory: Dictionary = {}
var silver: int = 0
var training_insight: int = 0
var known_methods: Dictionary = {}
var active_method_id: StringName = &""
var known_styles: Dictionary = {}
var active_style_id: StringName = &""
var opened_meridians: Array[String] = []
var known_recipes: Dictionary = {}
var harvested_nodes: Dictionary = {}

static func from_definition(definition: Dictionary) -> CharacterState:
	var combat_stats: Dictionary = {}
	for stat_id in COMBAT_STAT_IDS:
		if not definition.has(stat_id):
			push_error("Character definition is missing combat stat '%s'." % stat_id)
			return null
		combat_stats[stat_id] = definition[stat_id]

	var method_id := String(definition.get("starting_method_id", DEFAULT_METHOD_ID))
	var style_id := String(definition.get("starting_style_id", DEFAULT_STYLE_ID))
	var known_recipes: Dictionary = {}
	for recipe_id in definition.get("starting_recipes", []):
		known_recipes[String(recipe_id)] = true
	var save_record := {
		"schema_version": SAVE_RECORD_VERSION,
		"id": definition.get("id", ""),
		"name": definition.get("name", ""),
		"attributes": definition.get("attributes", {}),
		"realm_id": definition.get("starting_realm_id", ""),
		"combat_stats": combat_stats,
		"current_hp": combat_stats.get("max_hp", 0),
		"current_qi": combat_stats.get("max_qi", 0),
		"known_techniques": {},
		"equipment": definition.get("starting_equipment", {"weapon_id": ""}),
		"inventory": definition.get("starting_inventory", {}),
		"silver": 0,
		"training_insight": 0,
		"known_methods": {method_id: 0},
		"active_method_id": method_id,
		"known_styles": {style_id: true},
		"active_style_id": style_id,
		"opened_meridians": [],
		"known_recipes": known_recipes,
		"harvested_nodes": {},
	}
	return from_save_record(save_record)

static func migrate_record(record: Dictionary) -> Dictionary:
	if _is_record_version(record, SAVE_RECORD_VERSION, SAVE_RECORD_KEYS):
		return record.duplicate(true)
	if _is_record_version(record, 2, V2_RECORD_KEYS):
		return _migrate_v2_to_v3(record)
	if _is_record_version(record, 1, LEGACY_V1_RECORD_KEYS):
		var migrated := record.duplicate(true)
		migrated["schema_version"] = 2
		var stats_record: Variant = record["combat_stats"]
		if stats_record is Dictionary:
			var stats: Dictionary = stats_record.duplicate(true)
			if stats.has("max_energy") and not stats.has("max_qi"):
				stats["max_qi"] = stats["max_energy"]
			stats.erase("max_energy")
			migrated["combat_stats"] = stats
		if migrated.has("current_energy") and not migrated.has("current_qi"):
			migrated["current_qi"] = migrated["current_energy"]
		migrated.erase("current_energy")
		return _migrate_v2_to_v3(migrated)
	return record.duplicate(true)

static func _migrate_v2_to_v3(record: Dictionary) -> Dictionary:
	var migrated := record.duplicate(true)
	migrated["schema_version"] = SAVE_RECORD_VERSION
	migrated["known_methods"] = {DEFAULT_METHOD_ID: 0}
	migrated["active_method_id"] = DEFAULT_METHOD_ID
	migrated["known_styles"] = {DEFAULT_STYLE_ID: true}
	migrated["active_style_id"] = DEFAULT_STYLE_ID
	migrated["opened_meridians"] = []
	migrated["known_recipes"] = {}
	migrated["harvested_nodes"] = {}
	return migrated

static func from_save_record(record: Dictionary) -> CharacterState:
	var migrated := migrate_record(record)
	var error_message := validate_save_record(migrated)
	if not error_message.is_empty():
		push_error("Invalid character save record: %s" % error_message)
		return null

	var state := CharacterState.new()
	state.character_id = StringName(migrated["id"])
	state.character_name = migrated["name"]
	state.realm_id = StringName(migrated["realm_id"])
	state.attributes = _normalized_integer_record(migrated["attributes"], ATTRIBUTE_IDS)
	state.combat_stats = _normalized_integer_record(migrated["combat_stats"], COMBAT_STAT_IDS)
	state.current_hp = int(migrated["current_hp"])
	state.current_qi = int(migrated["current_qi"])
	state.known_techniques = migrated["known_techniques"].duplicate(true)
	state.equipment = migrated["equipment"].duplicate(true)
	state.inventory = _normalized_integer_record(migrated["inventory"], migrated["inventory"].keys())
	state.silver = int(migrated["silver"])
	state.training_insight = int(migrated["training_insight"])
	state.known_methods = _normalized_integer_record(
		migrated["known_methods"], migrated["known_methods"].keys()
	)
	state.active_method_id = StringName(migrated["active_method_id"])
	state.known_styles = migrated["known_styles"].duplicate(true)
	state.active_style_id = StringName(migrated["active_style_id"])
	state.opened_meridians = []
	for meridian_id in migrated["opened_meridians"]:
		state.opened_meridians.append(String(meridian_id))
	state.known_recipes = migrated["known_recipes"].duplicate(true)
	state.harvested_nodes = _normalized_integer_record(
		migrated["harvested_nodes"], migrated["harvested_nodes"].keys()
	)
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
		var minimum: int = 1 if stat_id in ["max_hp", "max_qi"] else 0
		if not _is_integer_at_least(stats_record, stat_id, minimum):
			return "combat stat '%s' is invalid" % stat_id

	if not _is_integer_at_least(record, "current_hp", 0) \
	or record["current_hp"] > stats_record["max_hp"]:
		return "current_hp must be within max_hp"
	if not _is_integer_at_least(record, "current_qi", 0) \
	or record["current_qi"] > stats_record["max_qi"]:
		return "current_qi must be within max_qi"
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
	if not _validate_methods(record.get("known_methods"), record.get("active_method_id")):
		return "known_methods must map method IDs to progress and include the active method"
	if not _validate_styles(record.get("known_styles"), record.get("active_style_id")):
		return "known_styles must map style IDs to true and include the active style"
	if not _validate_id_list(record.get("opened_meridians")):
		return "opened_meridians must be a list of unique meridian IDs"
	if not _validate_flag_map(record.get("known_recipes")):
		return "known_recipes must map recipe IDs to true"
	if not _validate_harvested_nodes(record.get("harvested_nodes")):
		return "harvested_nodes must map node IDs to non-negative days"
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
		"current_qi": current_qi,
		"known_techniques": known_techniques.duplicate(true),
		"equipment": equipment.duplicate(true),
		"inventory": inventory.duplicate(true),
		"silver": silver,
		"training_insight": training_insight,
		"known_methods": known_methods.duplicate(true),
		"active_method_id": String(active_method_id),
		"known_styles": known_styles.duplicate(true),
		"active_style_id": String(active_style_id),
		"opened_meridians": opened_meridians.duplicate(),
		"known_recipes": known_recipes.duplicate(true),
		"harvested_nodes": harvested_nodes.duplicate(true),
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

static func _validate_methods(value: Variant, active: Variant) -> bool:
	if not value is Dictionary or not _is_nonempty_string(active):
		return false
	for method_id in value:
		if not _is_nonempty_string(method_id):
			return false
		if not _is_integer_in_range(value, method_id, 0, 100):
			return false
	return value.has(active)

static func _validate_styles(value: Variant, active: Variant) -> bool:
	if not value is Dictionary or not _is_nonempty_string(active):
		return false
	for style_id in value:
		if not _is_nonempty_string(style_id) or typeof(value[style_id]) != TYPE_BOOL:
			return false
		if not value[style_id]:
			return false
	return value.has(active)

static func _validate_id_list(value: Variant) -> bool:
	if not value is Array:
		return false
	var seen: Dictionary = {}
	for entry in value:
		if not _is_nonempty_string(entry) or seen.has(entry):
			return false
		seen[entry] = true
	return true

static func _validate_flag_map(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for key in value:
		if not _is_nonempty_string(key) or typeof(value[key]) != TYPE_BOOL or not value[key]:
			return false
	return true

static func _validate_harvested_nodes(value: Variant) -> bool:
	if not value is Dictionary:
		return false
	for node_id in value:
		if not _is_nonempty_string(node_id) or not _is_integer_at_least(value, node_id, 0):
			return false
	return true

static func _is_record_version(record: Dictionary, version: int, keys: Array) -> bool:
	return _is_integral_number(record.get("schema_version")) \
		and int(record["schema_version"]) == version \
		and _has_exact_keys(record, keys)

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
