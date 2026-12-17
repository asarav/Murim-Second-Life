class_name StatusRules
extends RefCounted

const DEFINITION_KEYS: Array[String] = [
	"schema_version",
	"id",
	"name",
	"description",
	"icon",
	"target",
	"duration",
	"stacking",
	"resist_tags",
	"effects",
]
const TARGETS: Array[String] = ["self", "enemy"]
const EFFECT_KEYS: Array[String] = [
	"incoming_damage_percent",
	"outgoing_damage",
	"turn_damage",
	"ends_on_hit",
]
const ENTRY_KEYS: Array[String] = ["status_id", "target", "duration"]
const MAX_DURATION: int = 10

static func validate_definition(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, DEFINITION_KEYS):
		return "Status effect definition has missing or unsupported fields."
	if not _is_integral_number(definition["schema_version"]) \
	or int(definition["schema_version"]) != 1:
		return "Unsupported status effect schema version."
	for key in ["id", "name", "description", "icon"]:
		if not _is_nonempty_string(definition[key]):
			return "Status effect '%s' must be a non-empty string." % key
	if not String(definition["icon"]).begins_with("icons/"):
		return "Status effect icon must point inside assets/icons/."
	if not TARGETS.has(definition["target"]):
		return "Status effect target must be 'self' or 'enemy'."
	if not _is_integer_in_range(definition, "duration", 1, MAX_DURATION):
		return "Status effect duration must be between 1 and %d." % MAX_DURATION
	if definition["stacking"] != "refresh":
		return "Only refresh stacking is supported."
	var tags: Variant = definition["resist_tags"]
	if not tags is Array:
		return "Status effect resist_tags must be a list."
	var seen_tags: Dictionary = {}
	for tag in tags:
		if not _is_nonempty_string(tag) or seen_tags.has(tag):
			return "Status effect resist_tags must contain unique non-empty strings."
		seen_tags[tag] = true
	var effects_error := _validate_effects(definition["effects"])
	if not effects_error.is_empty():
		return effects_error
	return ""

static func validate_effect_entry(entry: Variant, allowed_targets: Array) -> String:
	if not entry is Dictionary or not _has_exact_keys(entry, ENTRY_KEYS):
		return "status effect entry has missing or unsupported fields"
	if not _is_nonempty_string(entry["status_id"]):
		return "status effect entry needs a stable status ID"
	if not allowed_targets.has(entry["target"]):
		return "status effect entry has an unsupported target"
	if not _is_integer_in_range(entry, "duration", 1, MAX_DURATION):
		return "status effect entry duration must be between 1 and %d" % MAX_DURATION
	return ""

static func apply(
	active_statuses: Array,
	definition: Dictionary,
	turns_override: int = 0
) -> Dictionary:
	var status_id := String(definition.get("id", ""))
	var status_name := String(definition.get("name", status_id))
	if status_id.is_empty() or status_name.is_empty():
		return {"success": false, "message": "Status effect definition is invalid."}
	var turns := turns_override if turns_override > 0 else int(definition.get("duration", 1))
	turns = clampi(turns, 1, MAX_DURATION)
	for entry in active_statuses:
		if entry is Dictionary and String(entry.get("id", "")) == status_id:
			var refreshed := maxi(int(entry.get("turns", 0)), turns)
			entry["turns"] = refreshed
			return {
				"success": true,
				"refreshed": true,
				"turns": refreshed,
				"tag": "status_refreshed",
				"message": "%s refreshed (%d %s)." % [
					status_name, refreshed, _turn_word(refreshed),
				],
			}
	active_statuses.append({"id": status_id, "turns": turns})
	return {
		"success": true,
		"refreshed": false,
		"turns": turns,
		"tag": "status_applied",
		"message": "%s (%d %s)." % [status_name, turns, _turn_word(turns)],
	}

static func remove(active_statuses: Array, status_id: String) -> bool:
	for index in range(active_statuses.size()):
		var entry: Variant = active_statuses[index]
		if entry is Dictionary and String(entry.get("id", "")) == status_id:
			active_statuses.remove_at(index)
			return true
	return false

static func outgoing_modifier(active_statuses: Array, definitions: Dictionary) -> int:
	var modifier := 0
	for entry in active_statuses:
		if not entry is Dictionary:
			continue
		var definition: Dictionary = definitions.get(String(entry.get("id", "")), {})
		var effects: Dictionary = definition.get("effects", {})
		if effects.has("outgoing_damage"):
			modifier += int(effects["outgoing_damage"])
	return modifier

static func incoming_damage_percent(active_statuses: Array, definitions: Dictionary) -> int:
	var percent := 100
	for entry in active_statuses:
		if not entry is Dictionary:
			continue
		var definition: Dictionary = definitions.get(String(entry.get("id", "")), {})
		var effects: Dictionary = definition.get("effects", {})
		if effects.has("incoming_damage_percent"):
			percent = mini(percent, int(effects["incoming_damage_percent"]))
	return percent

static func consume_on_hit(active_statuses: Array, definitions: Dictionary) -> Array[String]:
	var consumed: Array[String] = []
	for index in range(active_statuses.size() - 1, -1, -1):
		var entry: Variant = active_statuses[index]
		if not entry is Dictionary:
			continue
		var definition: Dictionary = definitions.get(String(entry.get("id", "")), {})
		var effects: Dictionary = definition.get("effects", {})
		if effects.get("ends_on_hit", false):
			consumed.append(String(definition.get("name", entry.get("id", ""))))
			active_statuses.remove_at(index)
	consumed.reverse()
	return consumed

static func turn_damage(active_statuses: Array, definitions: Dictionary) -> Dictionary:
	var total := 0
	var events: Array = []
	for entry in active_statuses:
		if not entry is Dictionary:
			continue
		var status_id := String(entry.get("id", ""))
		var definition: Dictionary = definitions.get(status_id, {})
		var effects: Dictionary = definition.get("effects", {})
		var amount := int(effects.get("turn_damage", 0))
		if amount <= 0:
			continue
		total += amount
		events.append({
			"status_id": status_id,
			"name": String(definition.get("name", status_id)),
			"amount": amount,
		})
	return {"damage": total, "events": events}

static func end_turn(active_statuses: Array, definitions: Dictionary) -> Array:
	var expired: Array = []
	for index in range(active_statuses.size() - 1, -1, -1):
		var entry: Variant = active_statuses[index]
		if not entry is Dictionary:
			continue
		var status_id := String(entry.get("id", ""))
		var definition: Dictionary = definitions.get(status_id, {})
		var effects: Dictionary = definition.get("effects", {})
		if effects.get("ends_on_hit", false):
			continue
		entry["turns"] = int(entry.get("turns", 0)) - 1
		if int(entry["turns"]) > 0:
			continue
		expired.append({
			"status_id": status_id,
			"name": String(definition.get("name", status_id)),
		})
		active_statuses.remove_at(index)
	expired.reverse()
	return expired

static func _turn_word(turns: int) -> String:
	return "turn" if turns == 1 else "turns"

static func _validate_effects(value: Variant) -> String:
	if not value is Dictionary or value.is_empty():
		return "Status effect effects must be a non-empty object."
	for key in value:
		if not EFFECT_KEYS.has(key):
			return "Unsupported status effect field '%s'." % key
	if value.has("incoming_damage_percent"):
		if not _is_integer_in_range(value, "incoming_damage_percent", 1, 100):
			return "incoming_damage_percent must be between 1 and 100."
	if value.has("outgoing_damage"):
		if not _is_integral_number(value["outgoing_damage"]) \
		or absi(int(value["outgoing_damage"])) > 99:
			return "outgoing_damage must be a small integer."
	if value.has("turn_damage") and not _is_integer_at_least(value, "turn_damage", 1):
		return "turn_damage must be a positive integer."
	if value.has("ends_on_hit") and typeof(value["ends_on_hit"]) != TYPE_BOOL:
		return "ends_on_hit must be a boolean."
	return ""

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
	return _is_integer_at_least(record, key, minimum) and int(record[key]) <= maximum

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
