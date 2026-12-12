class_name TimelineState
extends RefCounted

const SCHEMA_VERSION: int = 1
const RECORD_KEYS: Array[String] = ["schema_version", "quests", "relationships"]
const QUEST_STATES: Array[String] = ["active", "completed"]

var quests: Dictionary = {}
var relationships: Dictionary = {}

static func empty() -> TimelineState:
	return TimelineState.new()

static func from_record(record: Dictionary) -> TimelineState:
	var error_message := validate_record(record)
	if not error_message.is_empty():
		push_error("Invalid timeline save record: %s" % error_message)
		return null
	var state := TimelineState.new()
	if record.is_empty():
		return state
	state.quests = record["quests"].duplicate(true)
	state.relationships = record["relationships"].duplicate(true)
	return state

static func validate_record(record: Dictionary) -> String:
	if record.is_empty():
		return ""
	if not _has_exact_keys(record, RECORD_KEYS):
		return "timeline record has missing or unsupported fields"
	if not _is_integral_number(record["schema_version"]) \
	or int(record["schema_version"]) != SCHEMA_VERSION:
		return "unsupported timeline schema version"
	var quest_records: Variant = record["quests"]
	if not quest_records is Dictionary:
		return "timeline quests must be an object"
	for quest_id in quest_records:
		if not _is_nonempty_string(quest_id) or not quest_records[quest_id] is Dictionary:
			return "timeline quests must map stable IDs to objects"
		var quest_record: Dictionary = quest_records[quest_id]
		if not _has_exact_keys(quest_record, ["state"]) \
		and not _has_exact_keys(quest_record, ["state", "outcome"]):
			return "timeline quest record has missing or unsupported fields"
		if not _is_nonempty_string(quest_record["state"]) \
		or not QUEST_STATES.has(quest_record["state"]):
			return "timeline quest state is unsupported"
		if quest_record["state"] == "completed":
			if not quest_record.has("outcome") or not _is_nonempty_string(quest_record["outcome"]):
				return "completed quests must record an outcome"
		elif quest_record.has("outcome"):
			return "unsettled quests must not record an outcome"
	var relationship_records: Variant = record["relationships"]
	if not relationship_records is Dictionary:
		return "timeline relationships must be an object"
	for npc_id in relationship_records:
		if not _is_nonempty_string(npc_id) or not _is_integral_number(relationship_records[npc_id]):
			return "relationships must map stable NPC IDs to integer values"
	return ""

func to_save_record() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"quests": quests.duplicate(true),
		"relationships": relationships.duplicate(true),
	}

func quest_state(quest_id: StringName) -> StringName:
	var quest_record: Variant = quests.get(String(quest_id))
	if not quest_record is Dictionary:
		return &"not_started"
	return StringName(quest_record.get("state", "not_started"))

func quest_outcome(quest_id: StringName) -> String:
	var quest_record: Variant = quests.get(String(quest_id))
	if not quest_record is Dictionary or quest_record.get("state") != "completed":
		return ""
	return String(quest_record.get("outcome", ""))

func relationship(npc_id: StringName) -> int:
	return int(relationships.get(String(npc_id), 0))

func add_relationship(npc_id: StringName, change: int) -> void:
	var key := String(npc_id)
	relationships[key] = int(relationships.get(key, 0)) + change

static func _has_exact_keys(record: Dictionary, expected_keys: Array) -> bool:
	if record.size() != expected_keys.size():
		return false
	for key in expected_keys:
		if not record.has(key):
			return false
	return true

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
