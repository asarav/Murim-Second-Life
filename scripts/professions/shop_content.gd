class_name ShopContent
extends RefCounted

const JsonRecord = preload("res://scripts/content/json_record.gd")
const SHOP_KEYS: Array[String] = [
	"schema_version", "id", "name", "description", "sell_rate_percent", "stock",
]
const STOCK_KEYS: Array[String] = ["item_id", "price", "stock"]

static func load_shop(shop_id: StringName) -> Dictionary:
	var definition := JsonRecord.load_data("shops", shop_id, "Shop")
	if definition.is_empty():
		return {}
	var error_message := validate_shop(definition)
	if not error_message.is_empty():
		push_error("Invalid shop '%s': %s" % [shop_id, error_message])
		return {}
	return _normalize(definition)

static func load_all_shops() -> Dictionary:
	var definitions: Dictionary = {}
	var directory := DirAccess.open("res://data/shops")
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
		var shop_id := entry.left(entry.length() - 5)
		var definition := load_shop(StringName(shop_id))
		if not definition.is_empty():
			definitions[shop_id] = definition
	return definitions

static func validate_shop(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, SHOP_KEYS):
		return "Shop has missing or unsupported fields."
	if not _is_integral_number(definition.get("schema_version")) \
	or int(definition["schema_version"]) != 1:
		return "Unsupported shop schema version."
	for key in ["id", "name", "description"]:
		if not _is_nonempty_string(definition[key]):
			return "Shop '%s' must be a non-empty string." % key
	if not _is_integer_in_range(definition, "sell_rate_percent", 1, 100):
		return "Shop sell_rate_percent must be between 1 and 100."
	var stock: Variant = definition["stock"]
	if not stock is Array or stock.is_empty():
		return "Shop stock must be a non-empty list."
	var seen: Dictionary = {}
	for entry in stock:
		if not entry is Dictionary or not _has_exact_keys(entry, STOCK_KEYS):
			return "Shop stock entry has missing or unsupported fields."
		if not _is_nonempty_string(entry["item_id"]):
			return "Shop stock needs a stable item ID."
		if seen.has(entry["item_id"]):
			return "Shop stock must not list an item twice."
		seen[entry["item_id"]] = true
		if not _is_integer_at_least(entry, "price", 1):
			return "Shop stock price must be a positive integer."
		if not _is_integer_at_least(entry, "stock", 1):
			return "Shop stock count must be a positive integer."
	return ""

static func _normalize(definition: Dictionary) -> Dictionary:
	var normalized := definition.duplicate(true)
	normalized["schema_version"] = int(normalized["schema_version"])
	normalized["sell_rate_percent"] = int(normalized["sell_rate_percent"])
	for entry in normalized["stock"]:
		entry["price"] = int(entry["price"])
		entry["stock"] = int(entry["stock"])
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

static func _is_integer_in_range(record: Dictionary, key: String, minimum: int, maximum: int) -> bool:
	return _is_integer_at_least(record, key, minimum) and int(record[key]) <= maximum

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
