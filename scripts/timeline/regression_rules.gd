class_name RegressionRules
extends RefCounted

const CharacterStateModel = preload("res://scripts/character/character_state.gd")
const TimelineStateModel = preload("res://scripts/timeline/timeline_state.gd")
const LegacyStateModel = preload("res://scripts/legacy/legacy_state.gd")

static func regress(
	character: CharacterState,
	timeline: TimelineState,
	legacy: LegacyState,
	target_date: Dictionary,
	summary: String,
	origin_definition: Dictionary
) -> Dictionary:
	if character == null:
		return _failure("Current-character state is required.")
	var character_error := CharacterState.validate_save_record(character.to_save_record())
	if not character_error.is_empty():
		return _failure("Current-character state is invalid: %s" % character_error)
	if timeline == null:
		return _failure("Current timeline state is required.")
	var timeline_error := TimelineState.validate_record(timeline.to_save_record())
	if not timeline_error.is_empty():
		return _failure("Current timeline state is invalid: %s" % timeline_error)
	if legacy == null:
		return _failure("Persistent legacy state is required.")
	var legacy_error := LegacyState.validate_record(legacy.to_save_record())
	if not legacy_error.is_empty():
		return _failure("Persistent legacy state is invalid: %s" % legacy_error)
	var date_error := TimelineState.validate_date(target_date)
	if not date_error.is_empty():
		return _failure("Regression target date is invalid: %s" % date_error)
	if summary.is_empty():
		return _failure("Regression summary is required.")
	var origin_error := _origin_definition_error(origin_definition)
	if not origin_error.is_empty():
		return _failure("Origin definition is invalid: %s" % origin_error)

	var new_character := CharacterStateModel.from_definition(origin_definition)
	if new_character == null:
		return _failure("Origin definition could not initialize the regressed body.")
	var new_timeline := TimelineStateModel.empty(target_date)
	var new_legacy := LegacyStateModel.from_record(legacy.to_save_record())
	if new_legacy == null:
		return _failure("Persistent legacy state could not be copied.")

	for technique_id in character.known_techniques:
		var progress: Variant = character.known_techniques[technique_id]
		if not progress is Dictionary:
			continue
		var comprehension := int(progress.get("comprehension", 0))
		if comprehension > 0:
			new_legacy.retain_technique_comprehension(StringName(technique_id), comprehension)
	for method_id in character.known_methods:
		new_legacy.retain_method_knowledge(
			StringName(method_id), int(character.known_methods[method_id])
		)
	for style_id in character.known_styles:
		new_legacy.retain_style(StringName(style_id))

	new_legacy.previous_lives.append({
		"life": legacy.life_count,
		"ended_date": timeline.date_text(),
		"summary": summary,
		"timeline": timeline.to_save_record(),
	})
	new_legacy.life_count += 1

	for technique_id in new_legacy.technique_comprehension:
		var retained := int(new_legacy.technique_comprehension[technique_id])
		if retained <= 0:
			continue
		new_character.known_techniques[String(technique_id)] = {
			"comprehension": retained,
			"mastery": 0,
			"execution_unlocked": false,
		}
	# Method and style knowledge survives; the body and its active choices reset.
	for method_id in new_legacy.method_knowledge:
		new_character.known_methods[String(method_id)] = int(new_legacy.method_knowledge[method_id])
	for style_id in new_legacy.style_knowledge:
		new_character.known_styles[String(style_id)] = true

	return {
		"success": true,
		"message": "A new life begins.",
		"character": new_character,
		"timeline": new_timeline,
		"legacy": new_legacy,
	}

static func _origin_definition_error(definition: Dictionary) -> String:
	for stat_id in CharacterStateModel.COMBAT_STAT_IDS:
		if not definition.has(stat_id):
			return "missing combat stat '%s'" % stat_id
		if not _is_integral_number(definition[stat_id]):
			return "combat stat '%s' must be an integer" % stat_id
	var combat_stats: Dictionary = {}
	for stat_id in CharacterStateModel.COMBAT_STAT_IDS:
		combat_stats[stat_id] = int(definition[stat_id])
	var method_id := String(definition.get("starting_method_id", CharacterStateModel.DEFAULT_METHOD_ID))
	var style_id := String(definition.get("starting_style_id", CharacterStateModel.DEFAULT_STYLE_ID))
	var known_recipes: Dictionary = {}
	for recipe_id in definition.get("starting_recipes", []):
		known_recipes[String(recipe_id)] = true
	var candidate := {
		"schema_version": CharacterStateModel.SAVE_RECORD_VERSION,
		"id": definition.get("id", ""),
		"name": definition.get("name", ""),
		"attributes": definition.get("attributes", {}),
		"realm_id": definition.get("starting_realm_id", ""),
		"combat_stats": combat_stats,
		"current_hp": combat_stats["max_hp"],
		"current_qi": combat_stats["max_qi"],
		"known_techniques": {},
		"equipment": definition.get("starting_equipment", {"weapon_id": ""}),
		"inventory": definition.get("starting_inventory", {}),
		"silver": 0,
		"training_insight": 0,
		"known_methods": {method_id: 0},
		"active_method_id": method_id,
		"known_styles": {style_id: true},
		"active_style_id": style_id,
		"opened_meridians": [],
		"known_recipes": known_recipes,
		"harvested_nodes": {},
	}
	return CharacterStateModel.validate_save_record(candidate)

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)

static func _failure(message: String) -> Dictionary:
	return {
		"success": false,
		"message": message,
		"character": null,
		"timeline": null,
		"legacy": null,
	}
