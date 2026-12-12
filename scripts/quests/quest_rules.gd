class_name QuestRules
extends RefCounted

const SUPPORTED_SCHEMA_VERSION: int = 1
const DEFINITION_KEYS: Array[String] = [
	"schema_version",
	"id",
	"name",
	"giver_npc_id",
	"objective",
	"outcomes",
]

static func quest_state(timeline: TimelineState, quest_id: StringName) -> StringName:
	if timeline == null:
		return &"not_started"
	return timeline.quest_state(quest_id)

static func accept_quest(timeline: TimelineState, definition: Dictionary) -> Dictionary:
	var error_message := validate_quest_definition(definition)
	if not error_message.is_empty():
		return _failure(error_message)
	if timeline == null:
		return _failure("Current timeline state is required.")
	var quest_id := StringName(definition["id"])
	var state := timeline.quest_state(quest_id)
	if state == &"active":
		return _failure("The quest is already active.")
	if state == &"completed":
		return _failure("The quest is already settled.")
	timeline.quests[String(quest_id)] = {"state": "active"}
	return {
		"success": true,
		"message": "Quest accepted: %s" % definition["objective"]["description"],
	}

static func record_objective(
	timeline: TimelineState,
	definition: Dictionary,
	outcome: StringName,
	character: CharacterState
) -> Dictionary:
	var error_message := validate_quest_definition(definition)
	if not error_message.is_empty():
		return _failure(error_message)
	if timeline == null:
		return _failure("Current timeline state is required.")
	if character == null:
		return _failure("Current-character state is required.")
	return complete_quest(timeline, definition, outcome, character)

static func complete_quest(
	timeline: TimelineState,
	definition: Dictionary,
	outcome: StringName,
	character: CharacterState
) -> Dictionary:
	var error_message := validate_quest_definition(definition)
	if not error_message.is_empty():
		return _failure(error_message)
	if timeline == null:
		return _failure("Current timeline state is required.")
	if character == null:
		return _failure("Current-character state is required.")
	var quest_id := StringName(definition["id"])
	if timeline.quest_state(quest_id) == &"completed":
		return _failure("The quest is already settled.")
	var outcome_key := String(outcome)
	var outcomes: Dictionary = definition["outcomes"]
	if not outcomes.has(outcome_key):
		return _failure("Unknown quest outcome '%s'." % outcome_key)

	var outcome_record: Dictionary = outcomes[outcome_key]
	var reward: Dictionary = outcome_record["reward"]
	var relationship: Dictionary = outcome_record["relationship"]
	character.silver += int(reward["silver"])
	character.training_insight += int(reward["training_insight"])
	timeline.add_relationship(StringName(relationship["npc_id"]), int(relationship["change"]))
	timeline.quests[String(quest_id)] = {"state": "completed", "outcome": outcome_key}
	return {
		"success": true,
		"message": "Quest settled: %s (+%d silver, +%d training insight)" % [
			outcome_record["summary"],
			reward["silver"],
			reward["training_insight"],
		],
	}

static func validate_quest_definition(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, DEFINITION_KEYS):
		return "Quest definition has missing or unsupported fields."
	if not _is_integral_number(definition["schema_version"]) \
	or int(definition["schema_version"]) != SUPPORTED_SCHEMA_VERSION:
		return "Unsupported quest schema version."
	for key in ["id", "name", "giver_npc_id"]:
		if not _is_nonempty_string(definition[key]):
			return "Quest '%s' must be a non-empty string." % key

	var objective: Variant = definition["objective"]
	if not objective is Dictionary or not _has_exact_keys(objective, ["id", "description"]):
		return "Quest objective has missing or unsupported fields."
	for key in ["id", "description"]:
		if not _is_nonempty_string(objective[key]):
			return "Quest objective '%s' must be a non-empty string." % key

	var outcomes: Variant = definition["outcomes"]
	if not outcomes is Dictionary or outcomes.is_empty():
		return "Quest outcomes must be a non-empty object."
	for outcome_id in outcomes:
		if not _is_nonempty_string(outcome_id) or not outcomes[outcome_id] is Dictionary:
			return "Quest outcomes must map stable IDs to objects."
		var outcome: Dictionary = outcomes[outcome_id]
		if not _has_exact_keys(outcome, ["summary", "reward", "relationship"]):
			return "Quest outcome '%s' has missing or unsupported fields." % outcome_id
		if not _is_nonempty_string(outcome["summary"]):
			return "Quest outcome '%s' needs a summary." % outcome_id
		var reward: Variant = outcome["reward"]
		if not reward is Dictionary or not _has_exact_keys(reward, ["silver", "training_insight"]):
			return "Quest outcome '%s' has an invalid reward." % outcome_id
		for reward_id in ["silver", "training_insight"]:
			if not _is_integer_at_least(reward, reward_id, 0):
				return "Quest outcome '%s' reward must be a non-negative integer." % outcome_id
		var relationship: Variant = outcome["relationship"]
		if not relationship is Dictionary \
		or not _has_exact_keys(relationship, ["npc_id", "change"]):
			return "Quest outcome '%s' has an invalid relationship record." % outcome_id
		if not _is_nonempty_string(relationship["npc_id"]):
			return "Quest outcome '%s' needs a stable NPC ID." % outcome_id
		if not _is_integral_number(relationship["change"]):
			return "Quest outcome '%s' relationship change must be an integer." % outcome_id
	return ""

static func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message}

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
