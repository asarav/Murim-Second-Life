class_name InventoryRules
extends RefCounted

const ProgressionRules = preload("res://scripts/progression/progression_rules.gd")
const ItemContent = preload("res://scripts/inventory/item_content.gd")
const CultivationContentLoader = preload("res://scripts/progression/cultivation_content.gd")
const CultivationRules = preload("res://scripts/progression/cultivation_rules.gd")

static func action_for(item: Dictionary) -> StringName:
	if item.has("teaches"):
		return &"read"
	if item.has("effect"):
		return &"use"
	if String(item.get("category", "")) == "weapon":
		return &"equip"
	return &""

static func action_label(item: Dictionary) -> String:
	match action_for(item):
		&"read":
			return "Read"
		&"use":
			return "Use"
		&"equip":
			return "Equip"
		_:
			return ""

static func unavailable_reason(
	character: CharacterState,
	item: Dictionary,
	context: StringName
) -> String:
	if character == null:
		return "Current-character state is required."
	var item_id := String(item.get("id", ""))
	if item_id.is_empty() or int(character.inventory.get(item_id, 0)) <= 0:
		return "You do not own this item."
	var action := action_for(item)
	if action.is_empty():
		return "This item has no field action."
	if action == &"use":
		var effect: Dictionary = item.get("effect", {})
		var contexts: Variant = effect.get("contexts", [])
		if not contexts is Array or not contexts.has(String(context)):
			return "This item cannot be used in battle." if context == &"battle" \
				else "This item cannot be used here."
		match String(effect.get("kind", "")):
			"heal_hp", "cure_poison":
				if character.current_hp >= int(character.combat_stats["max_hp"]):
					return "HP is already full."
			"restore_qi":
				if character.current_qi >= int(character.combat_stats["max_qi"]):
					return "Qi is already full."
			_:
				return "This item cannot be used here."
		return ""
	if action == &"read":
		if context != &"field":
			return "Books can only be read outside battle."
		var teaches: Dictionary = item.get("teaches", {})
		if teaches.has("technique_id"):
			var technique_id := String(teaches["technique_id"])
			var progress: Dictionary = character.known_techniques.get(technique_id, {})
			var comprehension := int(progress.get("comprehension", 0))
			var unlock := bool(teaches.get("unlock_execution", false))
			if comprehension >= ProgressionRules.MAX_TECHNIQUE_PROGRESS \
			and (not unlock or bool(progress.get("execution_unlocked", false))):
				return "Comprehension is already at its limit."
			return ""
		if teaches.has("style_id"):
			if character.known_styles.has(String(teaches["style_id"])):
				return "You already know this style."
			return ""
		if teaches.has("method_id"):
			if character.known_methods.has(String(teaches["method_id"])):
				return "You already know this method."
			return ""
		if teaches.has("recipe_id"):
			if character.known_recipes.has(String(teaches["recipe_id"])):
				return "You already know this recipe."
			return ""
		return "This book cannot be read yet."
	if action == &"equip":
		if context != &"field":
			return "Weapons can only be equipped outside battle."
		var equipment_id := String(item.get("equipment_id", ""))
		if equipment_id.is_empty():
			return "This weapon cannot be equipped."
		if String(character.equipment.get("weapon_id", "")) == equipment_id:
			return "Already equipped."
		return ""
	return "This item cannot be used here."

static func use_item(
	character: CharacterState,
	item_id: StringName,
	context: StringName,
	item_definition: Dictionary
) -> Dictionary:
	if character == null:
		return _failure("Current-character state is required.")
	var character_error := CharacterState.validate_save_record(character.to_save_record())
	if not character_error.is_empty():
		return _failure("Current-character state is invalid: %s" % character_error)
	var item_error := ItemContent.validate_definition(item_definition)
	if not item_error.is_empty():
		return _failure(item_error)
	if StringName(item_definition.get("id", "")) != item_id:
		return _failure("Item definition does not match the requested item.")
	var reason := unavailable_reason(character, item_definition, context)
	if not reason.is_empty():
		return _failure(reason)
	var action := action_for(item_definition)
	if action == &"use":
		var effect: Dictionary = item_definition["effect"]
		var kind := String(effect["kind"])
		if kind == "restore_qi":
			var restored_qi := mini(
				int(effect["amount"]),
				int(character.combat_stats["max_qi"]) - character.current_qi
			)
			character.current_qi += restored_qi
			_consume(character, String(item_id))
			return _success(
				"Used %s. Restored %d Qi." % [item_definition["name"], restored_qi],
				&"use", item_id, {"restored_qi": restored_qi}
			)
		var restored := mini(
			int(effect["amount"]),
			int(character.combat_stats["max_hp"]) - character.current_hp
		)
		character.current_hp += restored
		_consume(character, String(item_id))
		return _success(
			"Used %s. Restored %d HP." % [item_definition["name"], restored],
			&"use", item_id, {"restored_hp": restored}
		)
	if action == &"read":
		var teaches: Dictionary = item_definition["teaches"]
		var amount := int(teaches["comprehension"])
		if teaches.has("technique_id"):
			var technique_id := StringName(teaches["technique_id"])
			var study_result: Dictionary = ProgressionRules.add_technique_comprehension(
				character, technique_id, amount
			)
			if not study_result["success"]:
				return _failure(study_result["message"])
			if bool(teaches.get("unlock_execution", false)):
				var progress: Dictionary = character.known_techniques[String(technique_id)]
				progress["execution_unlocked"] = true
				character.known_techniques[String(technique_id)] = progress
			_consume(character, String(item_id))
			return _success(
				"Read %s. %s" % [item_definition["name"], study_result["message"]],
				&"read", item_id, {"comprehension_gain": amount}
			)
		if teaches.has("style_id"):
			var style := CultivationContentLoader.load_style(StringName(teaches["style_id"]))
			if style.is_empty():
				return _failure("The style record is missing.")
			# A manual teaches its form outright: no insight is spent and no day passes.
			var style_id := String(style["id"])
			if character.known_styles.has(style_id):
				return _failure("You already know this style.")
			character.known_styles[style_id] = true
			_consume(character, String(item_id))
			return _success(
				"Read %s. Learned %s." % [item_definition["name"], String(style["name"])],
				&"read", item_id, {"learned_style_id": style_id}
			)
		if teaches.has("method_id"):
			var method := CultivationContentLoader.load_method(StringName(teaches["method_id"]))
			if method.is_empty():
				return _failure("The method record is missing.")
			var method_result := CultivationRules.learn_method(character, method)
			if not method_result["success"]:
				return _failure(method_result["message"])
			_consume(character, String(item_id))
			return _success(
				"Read %s. %s" % [item_definition["name"], method_result["message"]],
				&"read", item_id, {"learned_method_id": String(method["id"])}
			)
		if teaches.has("recipe_id"):
			var recipe_id := String(teaches["recipe_id"])
			if character.known_recipes.has(recipe_id):
				return _failure("You already know this recipe.")
			character.known_recipes[recipe_id] = true
			_consume(character, String(item_id))
			return _success(
				"Read %s. Learned a new recipe." % item_definition["name"],
				&"read", item_id, {"learned_recipe_id": recipe_id}
			)
		return _failure("This book cannot be read yet.")
	if action == &"equip":
		var equipment_id := String(item_definition["equipment_id"])
		var previous := String(character.equipment.get("weapon_id", ""))
		character.equipment["weapon_id"] = equipment_id
		_consume(character, String(item_id))
		if not previous.is_empty() and previous != equipment_id:
			_return_weapon_item(character, previous)
		return _success(
			"Equipped %s." % item_definition["name"],
			&"equip", item_id, {"equipment_id": equipment_id}
		)
	return _failure("This item cannot be used here.")

## When a new weapon replaces an old one, the old weapon returns to the pack if
## it has an item record.
static func _return_weapon_item(character: CharacterState, equipment_id: String) -> void:
	var directory := DirAccess.open("res://data/items")
	if directory == null:
		return
	directory.list_dir_begin()
	var file_name := directory.get_next()
	while not file_name.is_empty():
		if not directory.current_is_dir() and file_name.ends_with(".json"):
			var item_id := file_name.left(file_name.length() - 5)
			var definition := ItemContent.load_definition(StringName(item_id))
			if String(definition.get("equipment_id", "")) == equipment_id:
				character.inventory[item_id] = int(character.inventory.get(item_id, 0)) + 1
				break
		file_name = directory.get_next()
	directory.list_dir_end()

static func _consume(character: CharacterState, item_id: String) -> void:
	var quantity := int(character.inventory.get(item_id, 0))
	if quantity <= 1:
		character.inventory.erase(item_id)
	else:
		character.inventory[item_id] = quantity - 1

static func _success(
	message: String,
	action: StringName,
	item_id: StringName,
	extra: Dictionary = {}
) -> Dictionary:
	var result := {
		"success": true,
		"message": message,
		"action": action,
		"consumed_item_id": item_id,
	}
	for key in extra:
		result[key] = extra[key]
	return result

static func _failure(message: String) -> Dictionary:
	return {
		"success": false,
		"message": message,
		"action": &"",
		"consumed_item_id": &"",
	}
