class_name ProgressionRules
extends RefCounted

const STUDY_COMPREHENSION_GAIN: int = 25
const PRACTICE_INSIGHT_COST: int = 1
const PRACTICE_MASTERY_GAIN: int = 5
const TECHNIQUE_USE_MASTERY_GAIN: int = 10
const MAX_TECHNIQUE_PROGRESS: int = 100
## Only a successful instructor action passes time. These are easy to tune.
const TRAINING_ACTION_TIME_DAYS := {
	&"study": 1,
	&"practice": 1,
	&"focused_practice": 2,
	&"breakthrough": 2,
	&"learn_style": 1,
}

static func training_time_days(action_id: StringName) -> int:
	return int(TRAINING_ACTION_TIME_DAYS.get(action_id, 0))

static func study_technique(character: CharacterState, technique_id: StringName) -> Dictionary:
	return add_technique_comprehension(character, technique_id, STUDY_COMPREHENSION_GAIN)

static func add_technique_comprehension(
	character: CharacterState,
	technique_id: StringName,
	amount: int
) -> Dictionary:
	var error_message := _validate_character_and_id(character, technique_id)
	if not error_message.is_empty():
		return _failure(error_message)
	if amount <= 0:
		return _failure("Comprehension gain must be a positive integer.")

	var key := String(technique_id)
	var progress: Dictionary = character.known_techniques.get(key, {
		"comprehension": 0,
		"mastery": 0,
		"execution_unlocked": false,
	})
	if progress["comprehension"] >= MAX_TECHNIQUE_PROGRESS:
		return _failure("Technique comprehension is already at its limit.")
	progress["comprehension"] = mini(
		MAX_TECHNIQUE_PROGRESS,
		progress["comprehension"] + amount
	)
	character.known_techniques[key] = progress
	return _success("Technique study improved comprehension.")

static func practice_technique(
	character: CharacterState,
	technique_id: StringName,
	spend_insight: bool = false
) -> Dictionary:
	var error_message := _validate_character_and_id(character, technique_id)
	if not error_message.is_empty():
		return _failure(error_message)
	var key := String(technique_id)
	if not character.known_techniques.has(key):
		return _failure("Study the technique before practicing it.")

	var progress: Dictionary = character.known_techniques[key]
	if progress["comprehension"] < STUDY_COMPREHENSION_GAIN:
		return _failure("More comprehension is needed before practice.")
	if progress["execution_unlocked"] and not spend_insight:
		return _failure("Technique execution is already unlocked.")
	if spend_insight and character.training_insight < PRACTICE_INSIGHT_COST:
		return _failure("Not enough training insight for focused practice.")
	if spend_insight and progress["mastery"] >= MAX_TECHNIQUE_PROGRESS:
		return _failure("Technique mastery is already at its limit.")

	progress["execution_unlocked"] = true
	if spend_insight:
		character.training_insight -= PRACTICE_INSIGHT_COST
		progress["mastery"] = mini(
			MAX_TECHNIQUE_PROGRESS,
			progress["mastery"] + PRACTICE_MASTERY_GAIN
		)
	character.known_techniques[key] = progress
	return _success("Practice unlocked execution." if not spend_insight else
		"Focused practice improved technique mastery.")

static func record_technique_use(
	character: CharacterState,
	technique_id: StringName
) -> Dictionary:
	var error_message := _validate_character_and_id(character, technique_id)
	if not error_message.is_empty():
		return _failure(error_message)
	var key := String(technique_id)
	if not character.known_techniques.has(key):
		return _failure("Technique use cannot build mastery before study.")

	var progress: Dictionary = character.known_techniques[key]
	if not progress["execution_unlocked"]:
		return _failure("Technique execution must be unlocked before battle use.")
	if progress["mastery"] >= MAX_TECHNIQUE_PROGRESS:
		return _failure("Technique mastery is already at its limit.")

	progress["mastery"] = mini(
		MAX_TECHNIQUE_PROGRESS,
		progress["mastery"] + TECHNIQUE_USE_MASTERY_GAIN
	)
	character.known_techniques[key] = progress
	return _success("Battle use improved technique mastery.")

static func attempt_breakthrough(
	character: CharacterState,
	definition: Dictionary
) -> Dictionary:
	var error_message := _validate_character(character)
	if not error_message.is_empty():
		return _failure(error_message)
	error_message = validate_breakthrough_definition(definition)
	if not error_message.is_empty():
		return _failure(error_message)
	if character.realm_id != StringName(definition["from_realm_id"]):
		return _failure("Character is not in the breakthrough's required starting realm.")

	var prerequisites: Dictionary = definition["prerequisites"]
	var technique_id := String(prerequisites["technique_id"])
	var technique_name := technique_id.replace("_", " ").capitalize()
	var required_mastery := int(prerequisites["minimum_technique_mastery"])
	if not character.known_techniques.has(technique_id):
		return _failure("%s has not been studied. Study it with Instructor Seo first." % technique_name)
	var technique_progress: Dictionary = character.known_techniques[technique_id]
	if not technique_progress["execution_unlocked"]:
		return _failure("%s execution is locked. Study to %d comprehension, then Practice." % [
			technique_name, STUDY_COMPREHENSION_GAIN,
		])
	if technique_progress["mastery"] < required_mastery:
		return _failure("%s mastery is %d/%d. Use Insight Practice or battle use." % [
			technique_name, int(technique_progress["mastery"]), required_mastery,
		])

	var required_attributes: Dictionary = prerequisites["minimum_attributes"]
	for attribute_id in required_attributes:
		if character.attributes[attribute_id] < required_attributes[attribute_id]:
			var attribute_name := String(attribute_id).replace("_", " ").capitalize()
			return _failure("%s is %d/%d. Train attributes before the breakthrough." % [
				attribute_name,
				int(character.attributes[attribute_id]),
				int(required_attributes[attribute_id]),
			])

	var insight_cost: int = prerequisites["training_insight_cost"]
	if character.training_insight < insight_cost:
		return _failure("Training insight is %d/%d. Earn insight from battles and training." % [
			character.training_insight, insight_cost,
		])

	character.training_insight -= insight_cost
	character.realm_id = StringName(definition["to_realm_id"])
	return _success("Martial breakthrough succeeded.")

static func _validate_character_and_id(
	character: CharacterState,
	technique_id: StringName
) -> String:
	if technique_id.is_empty():
		return "A stable technique ID is required."
	return _validate_character(character)

static func _validate_character(character: CharacterState) -> String:
	if character == null:
		return "Current-character state is required."
	return CharacterState.validate_save_record(character.to_save_record())

static func validate_breakthrough_definition(definition: Dictionary) -> String:
	var expected_keys: Array[String] = [
		"schema_version",
		"id",
		"from_realm_id",
		"to_realm_id",
		"prerequisites",
	]
	if not _has_exact_keys(definition, expected_keys):
		return "Breakthrough definition has missing or unsupported fields."
	if not _is_integral_number(definition["schema_version"]) \
	or int(definition["schema_version"]) != 1:
		return "Unsupported breakthrough schema version."
	for key in ["id", "from_realm_id", "to_realm_id"]:
		if not _is_nonempty_string(definition[key]):
			return "Breakthrough IDs must be non-empty strings."
	if definition["from_realm_id"] == definition["to_realm_id"]:
		return "Breakthrough must change the character's realm."

	var prerequisites: Variant = definition["prerequisites"]
	if not prerequisites is Dictionary:
		return "Breakthrough prerequisites must be an object."
	var prerequisite_keys: Array[String] = [
		"minimum_attributes",
		"technique_id",
		"minimum_technique_mastery",
		"training_insight_cost",
	]
	if not _has_exact_keys(prerequisites, prerequisite_keys):
		return "Breakthrough prerequisites have missing or unsupported fields."
	if not prerequisites["minimum_attributes"] is Dictionary:
		return "Minimum attributes must be an object."
	for attribute_id in prerequisites["minimum_attributes"]:
		if not CharacterState.ATTRIBUTE_IDS.has(attribute_id) \
		or not _is_integer_at_least(prerequisites["minimum_attributes"], attribute_id, 1):
			return "Breakthrough contains an invalid minimum attribute."
	if not _is_nonempty_string(prerequisites["technique_id"]):
		return "Breakthrough requires a stable technique ID."
	if not _is_integer_in_range(prerequisites, "minimum_technique_mastery", 0, MAX_TECHNIQUE_PROGRESS):
		return "Breakthrough technique mastery requirement is invalid."
	if not _is_integer_at_least(prerequisites, "training_insight_cost", 0):
		return "Breakthrough training insight cost is invalid."
	return ""

static func _success(message: String) -> Dictionary:
	return {"success": true, "message": message}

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

static func _is_integer_in_range(record: Dictionary, key: String, minimum: int, maximum: int) -> bool:
	return _is_integer_at_least(record, key, minimum) and int(record[key]) <= maximum

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
