class_name CultivationRules
extends RefCounted

const CultivationContentLoader = preload("res://scripts/progression/cultivation_content.gd")
const MAX_PROGRESS: int = 100
const REALM_ORDER := {"third_rate": 1, "second_rate": 2}

static func realm_rank(realm_id: StringName) -> int:
	return int(REALM_ORDER.get(String(realm_id), 0))

## One meditation session with the active method. Advances progress; each full
## cycle grants insight and permanent Qi growth. A demonic method can cost HP.
static func meditate(character: CharacterState, method_definition: Dictionary) -> Dictionary:
	var error_message := _validate_character(character)
	if not error_message.is_empty():
		return _failure(error_message)
	var method_error := CultivationContentLoader.validate_method(method_definition)
	if not method_error.is_empty():
		return _failure(method_error)
	var method_id := String(method_definition["id"])
	if String(character.active_method_id) != method_id:
		return _failure("That method is not active.")
	if not character.known_methods.has(method_id):
		return _failure("The active method is not known.")
	var action: Dictionary = method_definition["training_action"]
	var hp_cost := int(action["hp_cost"])
	if character.current_hp - hp_cost < 1:
		return _failure("Not enough HP to meditate with this method.")
	var progress := int(character.known_methods[method_id]) + int(action["progress_gain"])
	var cycles := int(progress / MAX_PROGRESS)
	progress = progress % MAX_PROGRESS
	var insight_gain := cycles * int(action["insight_on_complete"])
	var qi_gain := cycles * int(action["qi_on_complete"])
	character.known_methods[method_id] = progress
	character.current_hp -= hp_cost
	character.training_insight += insight_gain
	if qi_gain > 0:
		character.combat_stats["max_qi"] = int(character.combat_stats["max_qi"]) + qi_gain
		character.current_qi = mini(
			int(character.combat_stats["max_qi"]),
			character.current_qi + qi_gain
		)
	var message := "Meditation deepens %s (+%d progress)." % [
		String(method_definition["name"]), int(action["progress_gain"]),
	]
	if hp_cost > 0:
		message += " The art burns %d HP." % hp_cost
	if cycles > 0:
		message += " A cycle completes:"
		if insight_gain > 0:
			message += " +%d insight" % insight_gain
		if qi_gain > 0:
			message += " +%d max Qi" % qi_gain
		message += "."
	return {
		"success": true,
		"message": message,
		"days": int(action["time_days"]),
		"progress_gain": int(action["progress_gain"]),
		"cycles": cycles,
		"insight_gain": insight_gain,
		"qi_gain": qi_gain,
		"hp_cost": hp_cost,
	}

static func next_meridian(character: CharacterState, meridians: Array) -> Dictionary:
	for meridian in meridians:
		if not character.opened_meridians.has(String(meridian["id"])):
			return meridian
	return {}

static func meridian_unavailable_reason(
	character: CharacterState,
	meridian: Dictionary,
	meridians: Array
) -> String:
	if character == null:
		return "Current-character state is required."
	var meridian_id := String(meridian.get("id", ""))
	if meridian_id.is_empty():
		return "Unknown meridian."
	if character.opened_meridians.has(meridian_id):
		return "Already opened."
	var next := next_meridian(character, meridians)
	if next.is_empty() or String(next["id"]) != meridian_id:
		return "Open the earlier meridians first."
	if realm_rank(character.realm_id) < realm_rank(StringName(meridian["realm_id"])):
		return "Requires a higher realm."
	if character.training_insight < int(meridian["insight_cost"]):
		return "Not enough training insight."
	return ""

static func open_meridian(
	character: CharacterState,
	meridian: Dictionary,
	meridians: Array
) -> Dictionary:
	var error_message := _validate_character(character)
	if not error_message.is_empty():
		return _failure(error_message)
	var meridian_error := CultivationContentLoader.validate_meridian(meridian)
	if not meridian_error.is_empty():
		return _failure(meridian_error)
	var reason := meridian_unavailable_reason(character, meridian, meridians)
	if not reason.is_empty():
		return _failure(reason)
	character.training_insight -= int(meridian["insight_cost"])
	character.opened_meridians.append(String(meridian["id"]))
	var bonus := int(meridian["qi_bonus"])
	character.combat_stats["max_qi"] = int(character.combat_stats["max_qi"]) + bonus
	character.current_qi = mini(int(character.combat_stats["max_qi"]), character.current_qi + bonus)
	return {
		"success": true,
		"message": "Opened %s. Max Qi +%d." % [String(meridian["name"]), bonus],
		"days": int(meridian["time_days"]),
		"qi_bonus": bonus,
	}

static func style_requirements_met(
	character: CharacterState,
	style_definition: Dictionary,
	weapon_family: String
) -> String:
	var families: Array = style_definition.get("weapon_families", [])
	if not families.is_empty() and not families.has(weapon_family):
		return "Requires a %s." % String(families[0])
	var attributes: Dictionary = style_definition.get("minimum_attributes", {})
	for attribute_id in attributes:
		if int(character.attributes.get(attribute_id, 0)) < int(attributes[attribute_id]):
			return "Requires %s %d." % [String(attribute_id).capitalize(), int(attributes[attribute_id])]
	return ""

static func learn_style(character: CharacterState, style_definition: Dictionary) -> Dictionary:
	var error_message := _validate_character(character)
	if not error_message.is_empty():
		return _failure(error_message)
	var style_error := CultivationContentLoader.validate_style(style_definition)
	if not style_error.is_empty():
		return _failure(style_error)
	var style_id := String(style_definition["id"])
	if character.known_styles.has(style_id):
		return _failure("You already know this style.")
	var cost: Dictionary = style_definition["learn_cost"]
	if character.training_insight < int(cost["insight"]):
		return _failure("Not enough training insight.")
	character.training_insight -= int(cost["insight"])
	character.known_styles[style_id] = true
	return {
		"success": true,
		"message": "Learned %s." % String(style_definition["name"]),
		"days": int(cost["days"]),
	}

static func learn_method(character: CharacterState, method_definition: Dictionary) -> Dictionary:
	var error_message := _validate_character(character)
	if not error_message.is_empty():
		return _failure(error_message)
	var method_error := CultivationContentLoader.validate_method(method_definition)
	if not method_error.is_empty():
		return _failure(method_error)
	var method_id := String(method_definition["id"])
	if character.known_methods.has(method_id):
		return _failure("You already know this method.")
	if not method_definition["realm_ids"].has(String(character.realm_id)):
		return _failure("Your realm cannot practice this method.")
	character.known_methods[method_id] = 0
	return {
		"success": true,
		"message": "Learned %s." % String(method_definition["name"]),
		"days": 0,
	}

static func switch_method(character: CharacterState, method_definition: Dictionary) -> Dictionary:
	var error_message := _validate_character(character)
	if not error_message.is_empty():
		return _failure(error_message)
	var method_error := CultivationContentLoader.validate_method(method_definition)
	if not method_error.is_empty():
		return _failure(method_error)
	var method_id := String(method_definition["id"])
	if not character.known_methods.has(method_id):
		return _failure("Learn the method before making it active.")
	if String(character.active_method_id) == method_id:
		return _failure("That method is already active.")
	if not method_definition["realm_ids"].has(String(character.realm_id)):
		return _failure("Your realm cannot practice this method.")
	var cost: Dictionary = method_definition["active_change_cost"]
	if character.training_insight < int(cost["insight"]):
		return _failure("Not enough training insight.")
	character.training_insight -= int(cost["insight"])
	character.active_method_id = StringName(method_id)
	return {
		"success": true,
		"message": "Now practicing %s." % String(method_definition["name"]),
		"days": int(cost["days"]),
	}

static func switch_style(
	character: CharacterState,
	style_definition: Dictionary,
	weapon_family: String
) -> Dictionary:
	var error_message := _validate_character(character)
	if not error_message.is_empty():
		return _failure(error_message)
	var style_error := CultivationContentLoader.validate_style(style_definition)
	if not style_error.is_empty():
		return _failure(style_error)
	var style_id := String(style_definition["id"])
	if not character.known_styles.has(style_id):
		return _failure("Learn the style before using it.")
	if String(character.active_style_id) == style_id:
		return _failure("That style is already active.")
	var requirement := style_requirements_met(character, style_definition, weapon_family)
	if not requirement.is_empty():
		return _failure(requirement)
	character.active_style_id = StringName(style_id)
	return {
		"success": true,
		"message": "Now using %s." % String(style_definition["name"]),
		"days": 0,
	}

static func fusion_unavailable_reason(character: CharacterState, fusion: Dictionary) -> String:
	if character == null:
		return "Current-character state is required."
	var result_id := String(fusion.get("result_technique_id", ""))
	if result_id.is_empty():
		return "Unknown fusion."
	if character.known_techniques.has(result_id):
		return "Already known."
	for parent_id in fusion.get("parent_technique_ids", []):
		var progress: Variant = character.known_techniques.get(String(parent_id))
		if not progress is Dictionary or not progress.get("execution_unlocked", false):
			return "Both parent techniques must be learned and ready."
	if character.silver < int(fusion["silver_cost"]):
		return "Not enough silver."
	if character.training_insight < int(fusion["insight_cost"]):
		return "Not enough training insight."
	return ""

static func fuse_techniques(character: CharacterState, fusion: Dictionary) -> Dictionary:
	var error_message := _validate_character(character)
	if not error_message.is_empty():
		return _failure(error_message)
	var fusion_error := CultivationContentLoader.validate_fusion(fusion)
	if not fusion_error.is_empty():
		return _failure(fusion_error)
	var reason := fusion_unavailable_reason(character, fusion)
	if not reason.is_empty():
		return _failure(reason)
	character.silver -= int(fusion["silver_cost"])
	character.training_insight -= int(fusion["insight_cost"])
	character.known_techniques[String(fusion["result_technique_id"])] = {
		"comprehension": 25,
		"mastery": 0,
		"execution_unlocked": true,
	}
	return {
		"success": true,
		"message": "Fused a new technique: %s." % String(fusion["name"]),
		"days": int(fusion["time_days"]),
		"technique_id": String(fusion["result_technique_id"]),
	}

## Weapon family of the equipped weapon; unarmed when nothing is equipped.
static func weapon_family(character: CharacterState) -> String:
	if character == null:
		return "unarmed"
	var weapon_id := String(character.equipment.get("weapon_id", ""))
	if weapon_id.is_empty():
		return "unarmed"
	var path := "res://data/equipment/%s.json" % weapon_id
	if not FileAccess.file_exists(path):
		return "unarmed"
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return "unarmed"
	return String(parsed.get("family", "unarmed"))

static func _validate_character(character: CharacterState) -> String:
	if character == null:
		return "Current-character state is required."
	return CharacterState.validate_save_record(character.to_save_record())

static func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message, "days": 0}
