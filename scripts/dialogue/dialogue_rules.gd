class_name DialogueRules
extends RefCounted

const QuestRules = preload("res://scripts/quests/quest_rules.gd")

const SUPPORTED_SCHEMA_VERSION: int = 1
const DEFINITION_KEYS: Array[String] = ["schema_version", "id", "speaker", "start", "nodes"]
const CONDITION_KEYS: Array[String] = [
	"quest_id",
	"quest_state",
	"quest_outcome",
	"min_silver",
	"min_relationship",
	"relationship_npc_id",
	"legacy_journal",
]
const QUEST_STATE_CONDITIONS: Array[String] = ["not_started", "active", "completed", "unsettled"]
const EFFECT_KEYS: Array[String] = [
	"start_quest",
	"settle_quest",
	"pay_silver",
	"begin_battle",
	"open_training",
	"close_dialogue",
]
const OPTION_KEYS: Array[String] = ["id", "text", "requires", "effects", "next"]

static func start_node(definition: Dictionary, context: Dictionary) -> StringName:
	var start_entries: Array = definition.get("start", [])
	for entry in start_entries:
		if _conditions_met(entry.get("requires", {}), context):
			return StringName(entry["node"])
	return &""

static func available_options(
	definition: Dictionary,
	node_id: StringName,
	context: Dictionary
) -> Array:
	var result: Array = []
	for option in _node_options(definition, node_id):
		if _conditions_met(option.get("requires", {}), context):
			result.append({"id": option["id"], "text": option["text"]})
	return result

static func find_option(
	definition: Dictionary,
	node_id: StringName,
	option_id: StringName
) -> Dictionary:
	for option in _node_options(definition, node_id):
		if String(option["id"]) == String(option_id):
			return option
	return {}

static func apply_option(option: Dictionary, context: Dictionary) -> Dictionary:
	var effects: Dictionary = option.get("effects", {})
	if effects.is_empty():
		return _success("")
	var character: CharacterState = context.get("character")
	var timeline: TimelineState = context.get("timeline")
	if timeline == null:
		return _failure("Current timeline state is required.")
	var quest_definitions: Dictionary = context.get("quest_definitions", {})

	var settle_request: Dictionary = effects.get("settle_quest", {})
	var quest_definition: Dictionary = {}
	if not settle_request.is_empty():
		quest_definition = quest_definitions.get(settle_request["quest_id"], {})
		if quest_definition.is_empty():
			return _failure("Dialogue refers to an unknown quest.")
		var requested_outcome := String(settle_request["outcome"])
		if not quest_definition["outcomes"].has(requested_outcome):
			return _failure("Dialogue refers to an unknown quest outcome.")
		if timeline.quest_state(StringName(settle_request["quest_id"])) == &"completed":
			return _failure("The matter is already settled.")

	var pay_amount := int(effects.get("pay_silver", 0))
	if pay_amount > 0 and (character == null or character.silver < pay_amount):
		return _failure("Not enough silver.")
	if pay_amount > 0:
		character.silver -= pay_amount

	var result := _success("")
	if not settle_request.is_empty():
		var settle_result: Dictionary = QuestRules.record_objective(
			timeline,
			quest_definition,
			StringName(settle_request["outcome"]),
			character
		)
		if not settle_result["success"]:
			return _failure(settle_result["message"])
		result["message"] = settle_result["message"]
	if effects.has("start_quest"):
		var start_definition: Dictionary = quest_definitions.get(effects["start_quest"], {})
		if start_definition.is_empty():
			return _failure("Dialogue refers to an unknown quest.")
		var accept_result: Dictionary = QuestRules.accept_quest(timeline, start_definition)
		if not accept_result["success"]:
			return _failure(accept_result["message"])
		if String(result["message"]).is_empty():
			result["message"] = accept_result["message"]
	if effects.has("begin_battle"):
		result["encounter_id"] = StringName(effects["begin_battle"])
	result["open_training"] = bool(effects.get("open_training", false))
	result["close_dialogue"] = bool(effects.get("close_dialogue", false))
	return result

static func validate_definition(definition: Dictionary) -> String:
	if not _has_exact_keys(definition, DEFINITION_KEYS):
		return "Dialogue definition has missing or unsupported fields."
	if not _is_integral_number(definition["schema_version"]) \
	or int(definition["schema_version"]) != SUPPORTED_SCHEMA_VERSION:
		return "Unsupported dialogue schema version."
	for key in ["id", "speaker"]:
		if not _is_nonempty_string(definition[key]):
			return "Dialogue '%s' must be a non-empty string." % key

	var nodes: Variant = definition["nodes"]
	if not nodes is Dictionary or nodes.is_empty():
		return "Dialogue nodes must be a non-empty object."
	var start_entries: Variant = definition["start"]
	if not start_entries is Array or start_entries.is_empty():
		return "Dialogue start must be a non-empty list."
	var has_default_start := false
	for entry in start_entries:
		if not entry is Dictionary or not _has_required_keys(entry, ["node"], ["node", "requires"]):
			return "Dialogue start entries have missing or unsupported fields."
		if not _is_nonempty_string(entry["node"]) or not nodes.has(entry["node"]):
			return "Dialogue start entry points at an unknown node."
		if entry.has("requires"):
			var condition_error := _validate_conditions(entry["requires"])
			if not condition_error.is_empty():
				return condition_error
		else:
			has_default_start = true
	if not has_default_start:
		return "Dialogue start needs an unconditioned default entry."

	for node_id in nodes:
		if not _is_nonempty_string(node_id):
			return "Dialogue node IDs must be non-empty strings."
		var node_error := _validate_node(nodes[node_id], nodes)
		if not node_error.is_empty():
			return "Node '%s': %s" % [node_id, node_error]
	return ""

static func _validate_node(node: Variant, nodes: Dictionary) -> String:
	if not node is Dictionary or not _has_exact_keys(node, ["text", "options"]):
		return "node has missing or unsupported fields"
	if not _is_nonempty_string(node["text"]):
		return "node text must be a non-empty string"
	var options: Variant = node["options"]
	if not options is Array or options.is_empty():
		return "node options must be a non-empty list"
	var seen_options: Dictionary = {}
	for option in options:
		if not option is Dictionary or not _has_required_keys(option, ["id", "text"], OPTION_KEYS):
			return "option has missing or unsupported fields"
		if not _is_nonempty_string(option["id"]) or seen_options.has(option["id"]):
			return "option IDs must be unique non-empty strings"
		seen_options[option["id"]] = true
		if not _is_nonempty_string(option["text"]):
			return "option text must be a non-empty string"
		if option.has("requires"):
			var condition_error := _validate_conditions(option["requires"])
			if not condition_error.is_empty():
				return condition_error
		if option.has("effects"):
			var effect_error := _validate_effects(option["effects"])
			if not effect_error.is_empty():
				return effect_error
		if option.has("next"):
			if not _is_nonempty_string(option["next"]) or not nodes.has(option["next"]):
				return "option target is an unknown node"
	return ""

static func _validate_conditions(conditions: Variant) -> String:
	if not conditions is Dictionary or conditions.is_empty():
		return "conditions must be a non-empty object"
	for key in conditions:
		if not CONDITION_KEYS.has(key):
			return "unsupported dialogue condition '%s'" % key
	if conditions.has("quest_id") and not _is_nonempty_string(conditions["quest_id"]):
		return "quest condition needs a stable quest ID"
	if conditions.has("quest_state"):
		if not conditions.has("quest_id"):
			return "quest state conditions need a quest ID"
		if not _is_nonempty_string(conditions["quest_state"]) \
		or not QUEST_STATE_CONDITIONS.has(conditions["quest_state"]):
			return "quest state condition is unsupported"
	if conditions.has("quest_outcome"):
		if not conditions.has("quest_id") or not _is_nonempty_string(conditions["quest_outcome"]):
			return "quest outcome conditions need a quest ID and outcome"
	if conditions.has("min_silver") and not _is_integer_at_least(conditions, "min_silver", 0):
		return "minimum silver condition must be a non-negative integer"
	if conditions.has("min_relationship"):
		if not conditions.has("relationship_npc_id"):
			return "relationship conditions need an NPC ID"
		if not _is_integral_number(conditions["min_relationship"]):
			return "minimum relationship condition must be an integer"
	if conditions.has("relationship_npc_id") \
	and not _is_nonempty_string(conditions["relationship_npc_id"]):
		return "relationship conditions need a stable NPC ID"
	if conditions.has("legacy_journal") \
	and not _is_nonempty_string(conditions["legacy_journal"]):
		return "legacy journal conditions need a stable journal entry ID"
	return ""

static func _validate_effects(effects: Variant) -> String:
	if not effects is Dictionary or effects.is_empty():
		return "effects must be a non-empty object"
	for key in effects:
		if not EFFECT_KEYS.has(key):
			return "unsupported dialogue effect '%s'" % key
	if effects.has("start_quest") and not _is_nonempty_string(effects["start_quest"]):
		return "start_quest effect needs a stable quest ID"
	if effects.has("begin_battle") and not _is_nonempty_string(effects["begin_battle"]):
		return "begin_battle effect needs a stable encounter ID"
	if effects.has("pay_silver") and not _is_integer_at_least(effects, "pay_silver", 0):
		return "pay_silver effect must be a non-negative integer"
	for flag in ["open_training", "close_dialogue"]:
		if effects.has(flag) and typeof(effects[flag]) != TYPE_BOOL:
			return "%s effect must be a boolean" % flag
	if effects.has("settle_quest"):
		var settle: Variant = effects["settle_quest"]
		if not settle is Dictionary or not _has_exact_keys(settle, ["quest_id", "outcome"]):
			return "settle_quest effect needs a quest ID and outcome"
		for key in ["quest_id", "outcome"]:
			if not _is_nonempty_string(settle[key]):
				return "settle_quest effect needs a stable quest ID and outcome"
	return ""

static func _conditions_met(conditions: Dictionary, context: Dictionary) -> bool:
	if conditions.is_empty():
		return true
	var timeline: TimelineState = context.get("timeline")
	var character: CharacterState = context.get("character")
	if conditions.has("quest_id"):
		if timeline == null:
			return false
		var quest_id := StringName(conditions["quest_id"])
		var state := timeline.quest_state(quest_id)
		if conditions.has("quest_state"):
			var wanted_state := String(conditions["quest_state"])
			if wanted_state == "unsettled":
				if state == &"completed":
					return false
			elif String(state) != wanted_state:
				return false
		if conditions.has("quest_outcome"):
			if state != &"completed":
				return false
			if timeline.quest_outcome(quest_id) != conditions["quest_outcome"]:
				return false
	if conditions.has("min_silver"):
		if character == null or character.silver < int(conditions["min_silver"]):
			return false
	if conditions.has("min_relationship"):
		if timeline == null:
			return false
		var npc_id := StringName(conditions["relationship_npc_id"])
		if timeline.relationship(npc_id) < int(conditions["min_relationship"]):
			return false
	if conditions.has("legacy_journal"):
		var legacy: LegacyState = context.get("legacy")
		if legacy == null:
			return false
		if not legacy.knows_journal(StringName(conditions["legacy_journal"])):
			return false
	return true

static func _node_options(definition: Dictionary, node_id: StringName) -> Array:
	var nodes: Dictionary = definition.get("nodes", {})
	var node: Variant = nodes.get(String(node_id))
	if not node is Dictionary:
		return []
	return node.get("options", [])

static func _success(message: String) -> Dictionary:
	return {
		"success": true,
		"message": message,
		"encounter_id": &"",
		"open_training": false,
		"close_dialogue": false,
	}

static func _failure(message: String) -> Dictionary:
	return {
		"success": false,
		"message": message,
		"encounter_id": &"",
		"open_training": false,
		"close_dialogue": false,
	}

static func _has_exact_keys(record: Dictionary, expected_keys: Array) -> bool:
	if record.size() != expected_keys.size():
		return false
	for key in expected_keys:
		if not record.has(key):
			return false
	return true

static func _has_required_keys(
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

static func _is_integer_at_least(record: Dictionary, key: String, minimum: int) -> bool:
	return record.has(key) and _is_integral_number(record[key]) and int(record[key]) >= minimum

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
