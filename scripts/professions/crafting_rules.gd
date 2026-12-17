class_name CraftingRules
extends RefCounted

const CraftingContentLoader = preload("res://scripts/professions/crafting_content.gd")

static func unavailable_reason(
	character: CharacterState,
	recipe: Dictionary,
	item_definitions: Dictionary = {}
) -> String:
	if character == null:
		return "Current-character state is required."
	var recipe_id := String(recipe.get("id", ""))
	if recipe_id.is_empty():
		return "Unknown recipe."
	if not character.known_recipes.has(recipe_id):
		return "Recipe not learned."
	var ingredients: Dictionary = recipe.get("ingredients", {})
	for item_id in ingredients:
		var owned := int(character.inventory.get(String(item_id), 0))
		var needed := int(ingredients[item_id])
		if owned < needed:
			return "Need %d more %s." % [needed - owned, _item_name(String(item_id), item_definitions)]
	if character.silver < int(recipe.get("silver_cost", 0)):
		return "Not enough silver."
	return ""

static func craft(
	character: CharacterState,
	recipe: Dictionary,
	item_definitions: Dictionary = {}
) -> Dictionary:
	if character == null:
		return _failure("Current-character state is required.")
	var character_error := CharacterState.validate_save_record(character.to_save_record())
	if not character_error.is_empty():
		return _failure("Current-character state is invalid: %s" % character_error)
	var recipe_error := CraftingContentLoader.validate_recipe(recipe)
	if not recipe_error.is_empty():
		return _failure(recipe_error)
	var reason := unavailable_reason(character, recipe, item_definitions)
	if not reason.is_empty():
		return _failure(reason)
	var ingredients: Dictionary = recipe["ingredients"]
	for item_id in ingredients:
		_remove_item(character, String(item_id), int(ingredients[item_id]))
	character.silver -= int(recipe["silver_cost"])
	var output_id := String(recipe["output_item_id"])
	var quantity := int(recipe["output_quantity"])
	character.inventory[output_id] = int(character.inventory.get(output_id, 0)) + quantity
	return {
		"success": true,
		"message": "Crafted %s x%d." % [_item_name(output_id, item_definitions), quantity],
		"days": int(recipe["time_days"]),
		"output_item_id": output_id,
		"output_quantity": quantity,
	}

static func _remove_item(character: CharacterState, item_id: String, quantity: int) -> void:
	var remaining := int(character.inventory.get(item_id, 0)) - quantity
	if remaining <= 0:
		character.inventory.erase(item_id)
	else:
		character.inventory[item_id] = remaining

static func _item_name(item_id: String, item_definitions: Dictionary) -> String:
	var definition: Variant = item_definitions.get(item_id)
	if definition is Dictionary and definition.has("name"):
		return String(definition["name"])
	return item_id.capitalize()

static func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message, "days": 0}
