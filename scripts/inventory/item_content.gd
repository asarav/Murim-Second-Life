class_name ItemContent
extends RefCounted

const SCHEMA_VERSION: int = 2
const CATEGORIES: Array[String] = [
	"skill_book",
	"cultivation_book",
	"external_arts_book",
	"elixir",
	"potion",
	"alchemy_material",
	"building_material",
	"crafting_material",
	"weapon",
	"clothing",
	"consumable",
	"quest_item",
]
const COMMON_KEYS: Array[String] = [
	"schema_version",
	"id",
	"name",
	"description",
	"category",
	"stackable",
	"icon",
]
const EFFECT_CONTEXTS: Array[String] = ["battle", "field"]
const BOOK_CATEGORIES: Array[String] = [
	"skill_book",
	"cultivation_book",
	"external_arts_book",
]
const EFFECT_CATEGORIES: Array[String] = ["elixir", "potion", "consumable"]

static func load_definition(item_id: StringName) -> Dictionary:
	var definition := JsonRecord.load_data("items", item_id, "Item definition", SCHEMA_VERSION)
	if definition.is_empty():
		return {}
	var validation_error := validate_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid item definition '%s': %s" % [item_id, validation_error])
		return {}
	return _normalized(definition)

static func load_all() -> Dictionary:
	var definitions: Dictionary = {}
	var directory := DirAccess.open("res://data/items")
	if directory == null:
		push_error("Missing item content directory: res://data/items")
		return definitions
	var file_names: Array[String] = []
	directory.list_dir_begin()
	var file_name := directory.get_next()
	while not file_name.is_empty():
		if not directory.current_is_dir() and file_name.ends_with(".json"):
			file_names.append(file_name)
		file_name = directory.get_next()
	directory.list_dir_end()
	file_names.sort()
	for entry in file_names:
		var item_id := entry.left(entry.length() - 5)
		var definition := load_definition(StringName(item_id))
		if not definition.is_empty():
			definitions[item_id] = definition
	return definitions

static func validate_definition(definition: Dictionary) -> String:
	if not _is_integral_number(definition.get("schema_version")) \
	or int(definition["schema_version"]) != SCHEMA_VERSION:
		return "Unsupported item schema version."
	if not CATEGORIES.has(definition.get("category")):
		return "Item category is not supported."
	var category := String(definition["category"])
	var expected_keys: Array = COMMON_KEYS.duplicate()
	if category in BOOK_CATEGORIES:
		expected_keys.append("teaches")
	elif category in EFFECT_CATEGORIES:
		expected_keys.append("effect")
	elif category == "clothing":
		expected_keys.append("equipment_slot")
	elif category == "weapon":
		expected_keys.append("equipment_id")
	elif category == "quest_item":
		expected_keys.append("quest_id")
	if not _has_exact_keys(definition, expected_keys):
		return "Item has missing or unsupported fields."
	for key in ["id", "name", "description"]:
		if not _is_nonempty_string(definition[key]):
			return "Item '%s' must be a non-empty string." % key
	if typeof(definition["stackable"]) != TYPE_BOOL:
		return "Item stackable must be a boolean."
	if not _is_nonempty_string(definition["icon"]) \
	or not String(definition["icon"]).begins_with("icons/"):
		return "Item icon must point inside assets/icons/."
	if definition.has("effect"):
		var effect_error := _validate_effect(definition["effect"])
		if not effect_error.is_empty():
			return effect_error
	if definition.has("teaches"):
		var teaches_error := _validate_teaches(definition["teaches"])
		if not teaches_error.is_empty():
			return teaches_error
	if definition.has("equipment_slot") and not _is_nonempty_string(definition["equipment_slot"]):
		return "Item equipment_slot must be a non-empty string."
	if definition.has("equipment_id") and not _is_nonempty_string(definition["equipment_id"]):
		return "Item equipment_id must be a non-empty string."
	if definition.has("quest_id") and not _is_nonempty_string(definition["quest_id"]):
		return "Item quest_id must be a non-empty string."
	return ""

static func _validate_effect(value: Variant) -> String:
	if not value is Dictionary or not _has_exact_keys(value, ["kind", "amount", "contexts"]):
		return "Item effect has missing or unsupported fields."
	if not ["heal_hp", "restore_qi", "cure_poison"].has(value["kind"]):
		return "Item effect kind is not supported."
	if not _is_integer_at_least(value, "amount", 1):
		return "Item effect amount must be a positive integer."
	var contexts: Variant = value["contexts"]
	if not contexts is Array or contexts.is_empty():
		return "Item effect contexts must be a non-empty list."
	var seen: Dictionary = {}
	for context in contexts:
		if not _is_nonempty_string(context) or not EFFECT_CONTEXTS.has(context):
			return "Item effect context is not supported."
		if seen.has(context):
			return "Item effect contexts must be unique."
		seen[context] = true
	return ""

static func _validate_teaches(value: Variant) -> String:
	if not value is Dictionary:
		return "Item teaches must be an object."
	for key in value:
		if not ["technique_id", "style_id", "method_id", "recipe_id", "comprehension",
				"unlock_execution"].has(key):
			return "Item teaches has an unsupported field."
	if not _is_integer_in_range(value, "comprehension", 1, 100):
		return "Item teaches comprehension must be between 1 and 100."
	var target_keys: Array[String] = []
	for key in ["technique_id", "style_id", "method_id", "recipe_id"]:
		if value.has(key):
			if not _is_nonempty_string(value[key]):
				return "Item teaches target must be a non-empty string."
			target_keys.append(key)
	if target_keys.size() != 1:
		return "Item teaches needs exactly one target ID."
	if value.has("unlock_execution"):
		if typeof(value["unlock_execution"]) != TYPE_BOOL:
			return "Item teaches unlock_execution must be a boolean."
		if not value.has("technique_id"):
			return "Only technique books can unlock execution."
	return ""

static func _normalized(definition: Dictionary) -> Dictionary:
	var normalized := definition.duplicate(true)
	normalized["schema_version"] = int(normalized["schema_version"])
	if normalized.has("effect"):
		normalized["effect"]["amount"] = int(normalized["effect"]["amount"])
	if normalized.has("teaches"):
		normalized["teaches"]["comprehension"] = int(normalized["teaches"]["comprehension"])
	return normalized

static func _has_exact_keys(record: Dictionary, expected_keys: Array) -> bool:
	if record.size() != expected_keys.size():
		return false
	for key in expected_keys:
		if not record.has(key):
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
	return record.has(key) and _is_integral_number(record[key]) \
		and int(record[key]) >= minimum and int(record[key]) <= maximum

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
