class_name EventRules
extends RefCounted

const SUPPORTED_SCHEMA_VERSION: int = 1
const REQUIRED_KEYS: Array[String] = [
	"schema_version",
	"id",
	"title",
	"message",
	"trigger_date",
	"requires_legacy_journal",
	"forbids_legacy_journal",
]
const SUPPORTED_KEYS: Array[String] = [
	"schema_version",
	"id",
	"title",
	"message",
	"trigger_date",
	"requires_legacy_journal",
	"forbids_legacy_journal",
	"journal",
	"regression",
]
const JOURNAL_KEYS: Array[String] = ["id", "text"]
const REGRESSION_KEYS: Array[String] = ["target_date", "summary"]
const TimelineStateModel = preload("res://scripts/timeline/timeline_state.gd")
const LegacyStateModel = preload("res://scripts/legacy/legacy_state.gd")
const RegressionRules = preload("res://scripts/timeline/regression_rules.gd")

static func validate_definition(definition: Dictionary) -> String:
	if not _has_supported_keys(definition, REQUIRED_KEYS, SUPPORTED_KEYS):
		return "Event definition has missing or unsupported fields."
	if not _is_integral_number(definition["schema_version"]) \
	or int(definition["schema_version"]) != SUPPORTED_SCHEMA_VERSION:
		return "Unsupported event schema version."
	for key in ["id", "title", "message"]:
		if not _is_nonempty_string(definition[key]):
			return "Event '%s' must be a non-empty string." % key
	var date_error := TimelineStateModel.validate_date(definition["trigger_date"])
	if not date_error.is_empty():
		return "Event trigger_date is invalid: %s" % date_error
	for key in ["requires_legacy_journal", "forbids_legacy_journal"]:
		if not _is_string_array(definition[key]):
			return "Event '%s' must be a list of journal IDs." % key
	var required: Array = definition["requires_legacy_journal"]
	var forbidden: Array = definition["forbids_legacy_journal"]
	for journal_id in required:
		if forbidden.has(journal_id):
			return "Event cannot both require and forbid the same journal entry."
	if definition.has("journal"):
		var journal: Variant = definition["journal"]
		if not journal is Dictionary or not _has_exact_keys(journal, JOURNAL_KEYS):
			return "Event journal has missing or unsupported fields."
		for key in JOURNAL_KEYS:
			if not _is_nonempty_string(journal[key]):
				return "Event journal '%s' must be non-empty." % key
	if definition.has("regression"):
		var regression: Variant = definition["regression"]
		if not regression is Dictionary or not _has_exact_keys(regression, REGRESSION_KEYS):
			return "Event regression has missing or unsupported fields."
		var target_error := TimelineStateModel.validate_date(regression["target_date"])
		if not target_error.is_empty():
			return "Event regression target_date is invalid: %s" % target_error
		if not _is_nonempty_string(regression["summary"]):
			return "Event regression summary must be non-empty."
	return ""

static func is_due(definition: Dictionary, timeline: TimelineState, legacy: LegacyState) -> bool:
	if definition.is_empty() or timeline == null or legacy == null:
		return false
	var event_id := StringName(definition.get("id", ""))
	if event_id.is_empty() or timeline.has_event(event_id):
		return false
	var trigger_date: Variant = definition.get("trigger_date")
	if not trigger_date is Dictionary:
		return false
	if TimelineStateModel.total_days(timeline.date) \
	< TimelineStateModel.total_days(trigger_date):
		return false
	for journal_id in definition.get("requires_legacy_journal", []):
		if not legacy.knows_journal(StringName(journal_id)):
			return false
	for journal_id in definition.get("forbids_legacy_journal", []):
		if legacy.knows_journal(StringName(journal_id)):
			return false
	return true

static func available_event(
	definitions: Array,
	timeline: TimelineState,
	legacy: LegacyState
) -> Dictionary:
	var best: Dictionary = {}
	var best_specificity: int = -1
	for definition in definitions:
		if not definition is Dictionary or not is_due(definition, timeline, legacy):
			continue
		var required: Array = definition.get("requires_legacy_journal", [])
		var specificity := required.size()
		if specificity > best_specificity:
			best = definition
			best_specificity = specificity
	return best

static func resolve(
	definition: Dictionary,
	character: CharacterState,
	timeline: TimelineState,
	legacy: LegacyState,
	origin_definition: Dictionary
) -> Dictionary:
	var definition_error := validate_definition(definition)
	if not definition_error.is_empty():
		return _failure(definition_error)
	if character == null:
		return _failure("Current-character state is required.")
	var character_error := CharacterState.validate_save_record(character.to_save_record())
	if not character_error.is_empty():
		return _failure("Current-character state is invalid: %s" % character_error)
	if timeline == null or legacy == null:
		return _failure("Current timeline and legacy state are required.")
	var new_timeline := TimelineStateModel.from_record(timeline.to_save_record())
	var new_legacy := LegacyStateModel.from_record(legacy.to_save_record())
	if new_timeline == null or new_legacy == null:
		return _failure("Event state could not be copied.")
	new_timeline.record_event(StringName(definition["id"]))
	if definition.has("journal"):
		var journal: Dictionary = definition["journal"]
		new_legacy.add_journal(
			StringName(journal["id"]),
			String(journal["text"]),
			new_legacy.life_count,
			new_timeline.date_text()
		)

	var new_character: CharacterState = character
	var new_timeline_result: TimelineState = new_timeline
	var new_legacy_result: LegacyState = new_legacy
	var regressed := false
	if definition.has("regression"):
		var regression: Dictionary = definition["regression"]
		var regression_result: Dictionary = RegressionRules.regress(
			character,
			new_timeline,
			new_legacy,
			regression["target_date"],
			String(regression["summary"]),
			origin_definition
		)
		if not regression_result["success"]:
			return _failure(regression_result["message"])
		new_character = regression_result["character"]
		new_timeline_result = regression_result["timeline"]
		new_legacy_result = regression_result["legacy"]
		regressed = true

	return {
		"success": true,
		"message": String(definition["message"]),
		"title": String(definition["title"]),
		"event_id": StringName(definition["id"]),
		"regressed": regressed,
		"character": new_character,
		"timeline": new_timeline_result,
		"legacy": new_legacy_result,
	}

static func _failure(message: String) -> Dictionary:
	return {
		"success": false,
		"message": message,
		"title": "",
		"event_id": &"",
		"regressed": false,
		"character": null,
		"timeline": null,
		"legacy": null,
	}

static func _has_supported_keys(
	record: Dictionary,
	required_keys: Array,
	supported_keys: Array
) -> bool:
	for key in required_keys:
		if not record.has(key):
			return false
	for key in record:
		if not supported_keys.has(key):
			return false
	return true

static func _has_exact_keys(record: Dictionary, expected_keys: Array) -> bool:
	if record.size() != expected_keys.size():
		return false
	for key in expected_keys:
		if not record.has(key):
			return false
	return true

static func _is_string_array(value: Variant) -> bool:
	if not value is Array:
		return false
	for item in value:
		if not _is_nonempty_string(item):
			return false
	return true

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
