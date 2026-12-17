class_name CultivationContent
extends RefCounted

const JsonRecord = preload("res://scripts/content/json_record.gd")
const FAMILIES: Array[String] = ["normal", "demonic", "origin_qi"]
const REALMS: Array[String] = ["third_rate", "second_rate"]
const METHOD_KEYS: Array[String] = [
	"schema_version", "id", "name", "description", "family", "tags", "technique_tags",
	"icon", "training_action", "meridian_ids", "realm_ids", "active_change_cost", "learn_sources",
]
const TRAINING_ACTION_KEYS: Array[String] = [
	"time_days", "progress_gain", "insight_on_complete", "qi_on_complete", "hp_cost",
]
const CHANGE_COST_KEYS: Array[String] = ["days", "insight"]
const STYLE_KEYS: Array[String] = [
	"schema_version", "id", "name", "description", "discipline", "power_modifier", "accuracy",
	"speed_modifier", "weapon_families", "minimum_attributes", "icon", "learn_cost", "learn_sources",
]
const MERIDIAN_KEYS: Array[String] = [
	"schema_version", "id", "name", "description", "order", "qi_bonus", "insight_cost",
	"time_days", "realm_id", "icon",
]
const FUSION_KEYS: Array[String] = [
	"schema_version", "id", "name", "description", "parent_technique_ids",
	"result_technique_id", "silver_cost", "insight_cost", "time_days", "icon",
]

static func load_method(method_id: StringName) -> Dictionary:
	var definition := JsonRecord.load_data("cultivation_methods", method_id, "Cultivation method")
	if definition.is_empty():
		return {}
	var error_message := validate_method(definition)
	if not error_message.is_empty():
		push_error("Invalid cultivation method '%s': %s" % [method_id, error_message])
		return {}
	return _normalize_method(definition)

static func load_all_methods() -> Dictionary:
	return _load_all("cultivation_methods", "Cultivation method", validate_method, _normalize_method)

static func load_style(style_id: StringName) -> Dictionary:
	var definition := JsonRecord.load_data("styles", style_id, "Style")
	if definition.is_empty():
		return {}
	var error_message := validate_style(definition)
	if not error_message.is_empty():
		push_error("Invalid style '%s': %s" % [style_id, error_message])
		return {}
	return _normalize_style(definition)

static func load_all_styles() -> Dictionary:
	return _load_all("styles", "Style", validate_style, _normalize_style)

static func load_meridian(meridian_id: StringName) -> Dictionary:
	var definition := JsonRecord.load_data("meridians", meridian_id, "Meridian")
	if definition.is_empty():
		return {}
	var error_message := validate_meridian(definition)
	if not error_message.is_empty():
		push_error("Invalid meridian '%s': %s" % [meridian_id, error_message])
		return {}
	return _normalize_meridian(definition)

static func load_all_meridians() -> Array:
	var definitions: Array = []
	var directory := DirAccess.open("res://data/meridians")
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
		var definition := load_meridian(StringName(entry.left(entry.length() - 5)))
		if not definition.is_empty():
			definitions.append(definition)
	definitions.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["order"]) < int(b["order"]))
	return definitions

static func load_fusion(fusion_id: StringName) -> Dictionary:
	var definition := JsonRecord.load_data("fusions", fusion_id, "Fusion recipe")
	if definition.is_empty():
		return {}
	var error_message := validate_fusion(definition)
	if not error_message.is_empty():
		push_error("Invalid fusion '%s': %s" % [fusion_id, error_message])
		return {}
	return _normalize_fusion(definition)

static func load_all_fusions() -> Dictionary:
	return _load_all("fusions", "Fusion recipe", validate_fusion, _normalize_fusion)

static func validate_method(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, METHOD_KEYS):
		return "Cultivation method has missing or unsupported fields."
	if not _is_schema_one(definition):
		return "Unsupported cultivation method schema version."
	for key in ["id", "name", "description", "icon"]:
		if not _is_nonempty_string(definition[key]):
			return "Cultivation method '%s' must be a non-empty string." % key
	if not String(definition["icon"]).begins_with("icons/"):
		return "Cultivation method icon must point inside assets/icons/."
	if not FAMILIES.has(definition["family"]):
		return "Cultivation method family is not supported."
	for key in ["tags", "technique_tags", "meridian_ids", "realm_ids", "learn_sources"]:
		if not _is_string_list(definition[key], key in ["meridian_ids", "realm_ids"]):
			return "Cultivation method '%s' must be a list of unique non-empty strings." % key
	for realm_id in definition["realm_ids"]:
		if not REALMS.has(realm_id):
			return "Cultivation method realm '%s' is not supported." % realm_id
	var action: Variant = definition["training_action"]
	if not action is Dictionary or not _has_exact_keys(action, TRAINING_ACTION_KEYS):
		return "Cultivation method training_action has missing or unsupported fields."
	if not _is_integer_in_range(action, "time_days", 1, 30):
		return "Cultivation method time_days must be between 1 and 30."
	if not _is_integer_in_range(action, "progress_gain", 1, 100):
		return "Cultivation method progress_gain must be between 1 and 100."
	for key in ["insight_on_complete", "qi_on_complete", "hp_cost"]:
		if not _is_integer_at_least(action, key, 0):
			return "Cultivation method %s must be a non-negative integer." % key
	var change: Variant = definition["active_change_cost"]
	if not change is Dictionary or not _has_exact_keys(change, CHANGE_COST_KEYS):
		return "Cultivation method active_change_cost has missing or unsupported fields."
	for key in CHANGE_COST_KEYS:
		if not _is_integer_at_least(change, key, 0):
			return "Cultivation method active_change_cost %s must be non-negative." % key
	return ""

static func validate_style(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, STYLE_KEYS):
		return "Style has missing or unsupported fields."
	if not _is_schema_one(definition):
		return "Unsupported style schema version."
	for key in ["id", "name", "description", "discipline", "icon"]:
		if not _is_nonempty_string(definition[key]):
			return "Style '%s' must be a non-empty string." % key
	if not String(definition["icon"]).begins_with("icons/"):
		return "Style icon must point inside assets/icons/."
	if not _is_integer_in_range(definition, "accuracy", 1, 100):
		return "Style accuracy must be between 1 and 100."
	for key in ["power_modifier", "speed_modifier"]:
		if not _is_integral_number(definition[key]) or absi(int(definition[key])) > 20:
			return "Style %s must be a small integer." % key
	if not _is_string_list(definition["weapon_families"], false):
		return "Style weapon_families must be a list of unique non-empty strings."
	var attributes: Variant = definition["minimum_attributes"]
	if not attributes is Dictionary:
		return "Style minimum_attributes must be an object."
	for attribute_id in attributes:
		if not CharacterState.ATTRIBUTE_IDS.has(attribute_id) \
		or not _is_integer_at_least(attributes, attribute_id, 1):
			return "Style contains an invalid minimum attribute."
	var cost: Variant = definition["learn_cost"]
	if not cost is Dictionary or not _has_exact_keys(cost, CHANGE_COST_KEYS):
		return "Style learn_cost has missing or unsupported fields."
	for key in CHANGE_COST_KEYS:
		if not _is_integer_at_least(cost, key, 0):
			return "Style learn_cost %s must be non-negative." % key
	if not _is_string_list(definition["learn_sources"], false):
		return "Style learn_sources must be a list of unique non-empty strings."
	return ""

static func validate_meridian(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, MERIDIAN_KEYS):
		return "Meridian has missing or unsupported fields."
	if not _is_schema_one(definition):
		return "Unsupported meridian schema version."
	for key in ["id", "name", "description", "icon"]:
		if not _is_nonempty_string(definition[key]):
			return "Meridian '%s' must be a non-empty string." % key
	if not String(definition["icon"]).begins_with("icons/"):
		return "Meridian icon must point inside assets/icons/."
	if not _is_integer_in_range(definition, "order", 1, 99):
		return "Meridian order must be between 1 and 99."
	if not _is_integer_in_range(definition, "qi_bonus", 1, 99):
		return "Meridian qi_bonus must be between 1 and 99."
	for key in ["insight_cost", "time_days"]:
		if not _is_integer_at_least(definition, key, 0):
			return "Meridian %s must be a non-negative integer." % key
	if not _is_integer_at_least(definition, "time_days", 1):
		return "Meridian time_days must be at least 1."
	if not REALMS.has(definition["realm_id"]):
		return "Meridian realm is not supported."
	return ""

static func validate_fusion(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, FUSION_KEYS):
		return "Fusion recipe has missing or unsupported fields."
	if not _is_schema_one(definition):
		return "Unsupported fusion schema version."
	for key in ["id", "name", "description", "result_technique_id", "icon"]:
		if not _is_nonempty_string(definition[key]):
			return "Fusion '%s' must be a non-empty string." % key
	if not String(definition["icon"]).begins_with("icons/"):
		return "Fusion icon must point inside assets/icons/."
	var parents: Variant = definition["parent_technique_ids"]
	if not parents is Array or parents.size() != 2 or not _is_string_list(parents, true):
		return "Fusion needs exactly two unique parent techniques."
	if parents.has(definition["result_technique_id"]):
		return "Fusion result must differ from its parents."
	for key in ["silver_cost", "insight_cost"]:
		if not _is_integer_at_least(definition, key, 0):
			return "Fusion %s must be a non-negative integer." % key
	if not _is_integer_in_range(definition, "time_days", 1, 30):
		return "Fusion time_days must be between 1 and 30."
	return ""

static func _load_all(
	folder: String,
	label: String,
	validator: Callable,
	normalizer: Callable
) -> Dictionary:
	var definitions: Dictionary = {}
	var directory := DirAccess.open("res://data/%s" % folder)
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
		var record_id := entry.left(entry.length() - 5)
		var definition := JsonRecord.load_data(folder, StringName(record_id), label)
		if definition.is_empty():
			continue
		var error_message: String = validator.call(definition)
		if not error_message.is_empty():
			push_error("Invalid %s '%s': %s" % [label.to_lower(), record_id, error_message])
			continue
		definitions[record_id] = normalizer.call(definition)
	return definitions

static func _normalize_method(definition: Dictionary) -> Dictionary:
	var normalized := definition.duplicate(true)
	normalized["schema_version"] = int(normalized["schema_version"])
	var action: Dictionary = normalized["training_action"]
	for key in TRAINING_ACTION_KEYS:
		action[key] = int(action[key])
	var change: Dictionary = normalized["active_change_cost"]
	for key in CHANGE_COST_KEYS:
		change[key] = int(change[key])
	return normalized

static func _normalize_style(definition: Dictionary) -> Dictionary:
	var normalized := definition.duplicate(true)
	normalized["schema_version"] = int(normalized["schema_version"])
	for key in ["power_modifier", "accuracy", "speed_modifier"]:
		normalized[key] = int(normalized[key])
	var cost: Dictionary = normalized["learn_cost"]
	for key in CHANGE_COST_KEYS:
		cost[key] = int(cost[key])
	var attributes: Dictionary = normalized["minimum_attributes"]
	for attribute_id in attributes:
		attributes[attribute_id] = int(attributes[attribute_id])
	return normalized

static func _normalize_meridian(definition: Dictionary) -> Dictionary:
	var normalized := definition.duplicate(true)
	for key in ["schema_version", "order", "qi_bonus", "insight_cost", "time_days"]:
		normalized[key] = int(normalized[key])
	return normalized

static func _normalize_fusion(definition: Dictionary) -> Dictionary:
	var normalized := definition.duplicate(true)
	for key in ["schema_version", "silver_cost", "insight_cost", "time_days"]:
		normalized[key] = int(normalized[key])
	return normalized

static func _is_schema_one(definition: Dictionary) -> bool:
	return _is_integral_number(definition.get("schema_version")) \
		and int(definition["schema_version"]) == 1

static func _is_string_list(value: Variant, unique: bool) -> bool:
	if not value is Array:
		return false
	var seen: Dictionary = {}
	for entry in value:
		if not _is_nonempty_string(entry):
			return false
		if unique and seen.has(entry):
			return false
		seen[entry] = true
	return true

static func _has_exact_keys(record: Dictionary, expected_keys: Array) -> bool:
	if record.size() != expected_keys.size():
		return false
	for key in expected_keys:
		if not record.has(key):
			return false
	return true

static func _is_integer_at_least(record: Dictionary, key: String, minimum: int) -> bool:
	return record.has(key) and _is_integral_number(record[key]) and int(record[key]) >= minimum

static func _is_integer_in_range(record: Dictionary, key: String, minimum: int, maximum: int) -> bool:
	return _is_integer_at_least(record, key, minimum) and int(record[key]) <= maximum

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
