class_name CraftingContent
extends RefCounted

const JsonRecord = preload("res://scripts/content/json_record.gd")
const STATIONS: Array[String] = ["alchemy", "forge"]
const RECIPE_KEYS: Array[String] = [
	"schema_version", "id", "name", "description", "station", "output_item_id",
	"output_quantity", "ingredients", "silver_cost", "time_days", "icon", "learn_sources",
]

static func load_recipe(recipe_id: StringName) -> Dictionary:
	var definition := JsonRecord.load_data("recipes", recipe_id, "Recipe")
	if definition.is_empty():
		return {}
	var error_message := validate_recipe(definition)
	if not error_message.is_empty():
		push_error("Invalid recipe '%s': %s" % [recipe_id, error_message])
		return {}
	return _normalize(definition)

static func load_all_recipes() -> Dictionary:
	var definitions: Dictionary = {}
	var directory := DirAccess.open("res://data/recipes")
	if directory == null:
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
		var recipe_id := entry.left(entry.length() - 5)
		var definition := load_recipe(StringName(recipe_id))
		if not definition.is_empty():
			definitions[recipe_id] = definition
	return definitions

static func validate_recipe(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, RECIPE_KEYS):
		return "Recipe has missing or unsupported fields."
	if not _is_integral_number(definition.get("schema_version")) \
	or int(definition["schema_version"]) != 1:
		return "Unsupported recipe schema version."
	for key in ["id", "name", "description", "output_item_id", "icon"]:
		if not _is_nonempty_string(definition[key]):
			return "Recipe '%s' must be a non-empty string." % key
	if not String(definition["icon"]).begins_with("icons/"):
		return "Recipe icon must point inside assets/icons/."
	if not STATIONS.has(definition["station"]):
		return "Recipe station is not supported."
	if not _is_integer_at_least(definition, "output_quantity", 1):
		return "Recipe output_quantity must be a positive integer."
	var ingredients: Variant = definition["ingredients"]
	if not ingredients is Dictionary or ingredients.is_empty():
		return "Recipe ingredients must be a non-empty object."
	for item_id in ingredients:
		if not _is_nonempty_string(item_id) or not _is_integer_at_least(ingredients, item_id, 1):
			return "Recipe ingredients must map item IDs to positive quantities."
	for key in ["silver_cost"]:
		if not _is_integer_at_least(definition, key, 0):
			return "Recipe %s must be a non-negative integer." % key
	if not _is_integer_at_least(definition, "time_days", 1):
		return "Recipe time_days must be at least 1."
	var sources: Variant = definition["learn_sources"]
	if not sources is Array:
		return "Recipe learn_sources must be a list."
	for source in sources:
		if not _is_nonempty_string(source):
			return "Recipe learn_sources must contain non-empty strings."
	return ""

static func _normalize(definition: Dictionary) -> Dictionary:
	var normalized := definition.duplicate(true)
	for key in ["schema_version", "output_quantity", "silver_cost", "time_days"]:
		normalized[key] = int(normalized[key])
	var ingredients: Dictionary = normalized["ingredients"]
	for item_id in ingredients:
		ingredients[item_id] = int(ingredients[item_id])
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

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
