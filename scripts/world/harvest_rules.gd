class_name HarvestRules
extends RefCounted

static func available(character: CharacterState, node: Dictionary, current_day: int) -> bool:
	if character == null:
		return false
	var node_id := String(node.get("id", ""))
	if node_id.is_empty():
		return false
	if not character.harvested_nodes.has(node_id):
		return true
	var harvested_day := int(character.harvested_nodes[node_id])
	return current_day - harvested_day >= int(node.get("respawn_days", 1))

static func unavailable_reason(character: CharacterState, node: Dictionary, current_day: int) -> String:
	if character == null:
		return "Current-character state is required."
	if String(node.get("id", "")).is_empty():
		return "Unknown harvest spot."
	if available(character, node, current_day):
		return ""
	var harvested_day := int(character.harvested_nodes[String(node["id"])])
	var remaining := int(node.get("respawn_days", 1)) - (current_day - harvested_day)
	return "Regrows in %d %s." % [maxi(1, remaining), "day" if remaining == 1 else "days"]

static func harvest(character: CharacterState, node: Dictionary, current_day: int) -> Dictionary:
	if character == null:
		return _failure("Current-character state is required.")
	var character_error := CharacterState.validate_save_record(character.to_save_record())
	if not character_error.is_empty():
		return _failure("Current-character state is invalid: %s" % character_error)
	var item_id := String(node.get("item_id", ""))
	if item_id.is_empty():
		return _failure("Unknown harvest spot.")
	var reason := unavailable_reason(character, node, current_day)
	if not reason.is_empty():
		return _failure(reason)
	var quantity := maxi(1, int(node.get("quantity", 1)))
	character.inventory[item_id] = int(character.inventory.get(item_id, 0)) + quantity
	character.harvested_nodes[String(node["id"])] = current_day
	return {
		"success": true,
		"message": "Gathered %s x%d." % [item_id.capitalize(), quantity],
		"item_id": item_id,
		"quantity": quantity,
	}

static func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message}
