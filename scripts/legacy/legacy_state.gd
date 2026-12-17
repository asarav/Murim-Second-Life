class_name LegacyState
extends RefCounted

const SCHEMA_VERSION: int = 2
const RECORD_KEYS: Array[String] = [
	"schema_version", "life_count", "journal", "previous_lives", "technique_comprehension",
	"method_knowledge", "style_knowledge",
]
const V1_RECORD_KEYS: Array[String] = [
	"schema_version", "life_count", "journal", "previous_lives", "technique_comprehension",
]
const JOURNAL_KEYS: Array[String] = ["text", "life", "date"]
const PREVIOUS_LIFE_KEYS: Array[String] = ["life", "ended_date", "summary", "timeline"]
const TimelineStateModel = preload("res://scripts/timeline/timeline_state.gd")

var life_count: int = 1
var journal: Dictionary = {}
var previous_lives: Array = []
var technique_comprehension: Dictionary = {}
var method_knowledge: Dictionary = {}
var style_knowledge: Dictionary = {}

static func empty() -> LegacyState:
	return LegacyState.new()

static func migrate_record(record: Dictionary) -> Dictionary:
	if record.is_empty():
		return {}
	if _is_integral_number(record.get("schema_version")) \
	and int(record["schema_version"]) == 1 \
	and _has_exact_keys(record, V1_RECORD_KEYS):
		var migrated := record.duplicate(true)
		migrated["schema_version"] = SCHEMA_VERSION
		migrated["method_knowledge"] = {}
		migrated["style_knowledge"] = {}
		return migrated
	return record.duplicate(true)

static func from_record(record: Dictionary) -> LegacyState:
	var migrated := migrate_record(record)
	var error_message := validate_record(migrated)
	if not error_message.is_empty():
		push_error("Invalid legacy save record: %s" % error_message)
		return null
	var state := LegacyState.new()
	if migrated.is_empty():
		return state
	state.life_count = int(migrated["life_count"])
	state.journal = {}
	for entry_id in migrated["journal"]:
		var entry: Dictionary = migrated["journal"][entry_id]
		state.journal[String(entry_id)] = {
			"text": String(entry["text"]),
			"life": int(entry["life"]),
			"date": String(entry["date"]),
		}
	state.previous_lives = []
	for previous_life in migrated["previous_lives"]:
		var timeline_record: Dictionary = previous_life["timeline"]
		state.previous_lives.append({
			"life": int(previous_life["life"]),
			"ended_date": String(previous_life["ended_date"]),
			"summary": String(previous_life["summary"]),
			"timeline": TimelineStateModel.migrate_record(timeline_record),
		})
	state.technique_comprehension = {}
	for technique_id in migrated["technique_comprehension"]:
		state.technique_comprehension[String(technique_id)] = int(
			migrated["technique_comprehension"][technique_id]
		)
	state.method_knowledge = {}
	for method_id in migrated["method_knowledge"]:
		state.method_knowledge[String(method_id)] = int(migrated["method_knowledge"][method_id])
	state.style_knowledge = {}
	for style_id in migrated["style_knowledge"]:
		state.style_knowledge[String(style_id)] = true
	return state

static func validate_record(record: Dictionary) -> String:
	if record.is_empty():
		return ""
	if not _has_exact_keys(record, RECORD_KEYS):
		return "legacy record has missing or unsupported fields"
	if not _is_integral_number(record["schema_version"]) \
	or int(record["schema_version"]) != SCHEMA_VERSION:
		return "unsupported legacy schema version"
	if not _is_integer_at_least(record, "life_count", 1):
		return "legacy life_count must be a positive integer"
	var journal_records: Variant = record["journal"]
	if not journal_records is Dictionary:
		return "legacy journal must be an object"
	for entry_id in journal_records:
		if not _is_nonempty_string(entry_id) or not journal_records[entry_id] is Dictionary:
			return "legacy journal must map stable IDs to objects"
		var entry: Dictionary = journal_records[entry_id]
		if not _has_exact_keys(entry, JOURNAL_KEYS):
			return "legacy journal entry has missing or unsupported fields"
		if not _is_nonempty_string(entry["text"]):
			return "legacy journal text must be non-empty"
		if not _is_integer_at_least(entry, "life", 1) \
		or int(entry["life"]) > int(record["life_count"]):
			return "legacy journal life must be within the current life count"
		if not _is_nonempty_string(entry["date"]):
			return "legacy journal date must be non-empty"
	var previous_records: Variant = record["previous_lives"]
	if not previous_records is Array:
		return "legacy previous_lives must be a list"
	var seen_lives: Dictionary = {}
	for previous_life in previous_records:
		if not previous_life is Dictionary or not _has_exact_keys(previous_life, PREVIOUS_LIFE_KEYS):
			return "legacy previous-life record has missing or unsupported fields"
		if not _is_integer_at_least(previous_life, "life", 1) \
		or int(previous_life["life"]) >= int(record["life_count"]):
			return "previous-life life must be older than the current life"
		if seen_lives.has(int(previous_life["life"])):
			return "previous-life life numbers must be unique"
		seen_lives[int(previous_life["life"])] = true
		if not _is_nonempty_string(previous_life["ended_date"]):
			return "previous-life ended_date must be non-empty"
		if not _is_nonempty_string(previous_life["summary"]):
			return "previous-life summary must be non-empty"
		if not previous_life["timeline"] is Dictionary:
			return "previous-life timeline must be an object"
		var timeline_record: Dictionary = previous_life["timeline"]
		if timeline_record.is_empty():
			return "previous-life timeline must not be empty"
		var timeline_error: String = TimelineStateModel.validate_record(timeline_record)
		if not timeline_error.is_empty():
			return "previous-life timeline is invalid: %s" % timeline_error
	if previous_records.size() != int(record["life_count"]) - 1:
		return "legacy life_count must equal previous lives plus one"
	var comprehension_records: Variant = record["technique_comprehension"]
	if not comprehension_records is Dictionary:
		return "legacy technique_comprehension must be an object"
	for technique_id in comprehension_records:
		if not _is_nonempty_string(technique_id):
			return "legacy technique comprehension needs stable technique IDs"
		if not _is_integral_number(comprehension_records[technique_id]) \
		or int(comprehension_records[technique_id]) < 0 \
		or int(comprehension_records[technique_id]) > 100:
			return "legacy technique comprehension must be between 0 and 100"
	var method_records: Variant = record["method_knowledge"]
	if not method_records is Dictionary:
		return "legacy method_knowledge must be an object"
	for method_id in method_records:
		if not _is_nonempty_string(method_id):
			return "legacy method knowledge needs stable method IDs"
		if not _is_integral_number(method_records[method_id]) \
		or int(method_records[method_id]) < 0 or int(method_records[method_id]) > 100:
			return "legacy method knowledge must be between 0 and 100"
	var style_records: Variant = record["style_knowledge"]
	if not style_records is Dictionary:
		return "legacy style_knowledge must be an object"
	for style_id in style_records:
		if not _is_nonempty_string(style_id) or typeof(style_records[style_id]) != TYPE_BOOL \
		or not style_records[style_id]:
			return "legacy style knowledge must map stable style IDs to true"
	return ""

func to_save_record() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"life_count": life_count,
		"journal": journal.duplicate(true),
		"previous_lives": previous_lives.duplicate(true),
		"technique_comprehension": technique_comprehension.duplicate(true),
		"method_knowledge": method_knowledge.duplicate(true),
		"style_knowledge": style_knowledge.duplicate(true),
	}

func knows_journal(entry_id: StringName) -> bool:
	if entry_id.is_empty():
		return false
	return journal.has(String(entry_id))

func add_journal(entry_id: StringName, text: String, life: int, date: String) -> bool:
	if entry_id.is_empty() or text.is_empty() or date.is_empty():
		return false
	if journal.has(String(entry_id)):
		return false
	journal[String(entry_id)] = {"text": text, "life": life, "date": date}
	return true

func comprehension(technique_id: StringName) -> int:
	return int(technique_comprehension.get(String(technique_id), 0))

func retain_technique_comprehension(technique_id: StringName, value: int) -> void:
	if technique_id.is_empty():
		return
	var existing := comprehension(technique_id)
	var updated := clampi(maxi(existing, value), 0, 100)
	if updated > 0:
		technique_comprehension[String(technique_id)] = updated

func method_progress(method_id: StringName) -> int:
	return int(method_knowledge.get(String(method_id), 0))

func knows_method(method_id: StringName) -> bool:
	return method_knowledge.has(String(method_id))

func retain_method_knowledge(method_id: StringName, progress: int) -> void:
	if method_id.is_empty():
		return
	var existing := method_progress(method_id)
	method_knowledge[String(method_id)] = clampi(maxi(existing, progress), 0, 100)

func knows_style(style_id: StringName) -> bool:
	return style_knowledge.has(String(style_id))

func retain_style(style_id: StringName) -> void:
	if style_id.is_empty():
		return
	style_knowledge[String(style_id)] = true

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
