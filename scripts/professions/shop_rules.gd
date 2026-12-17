class_name ShopRules
extends RefCounted

const ShopContentLoader = preload("res://scripts/professions/shop_content.gd")
const CATEGORY_BASE_VALUE := {
	"potion": 8, "elixir": 10, "consumable": 2, "crafting_material": 2,
	"skill_book": 12, "cultivation_book": 15, "external_arts_book": 15,
	"weapon": 20, "clothing": 10, "building_material": 2, "alchemy_material": 2,
	"quest_item": 0,
}

static func stock_entry(shop: Dictionary, item_id: StringName) -> Dictionary:
	for entry in shop.get("stock", []):
		if String(entry.get("item_id", "")) == String(item_id):
			return entry
	return {}

static func stock_remaining(timeline: TimelineState, shop: Dictionary, item_id: StringName) -> int:
	var entry := stock_entry(shop, item_id)
	if entry.is_empty():
		return 0
	var bought := timeline.shop_purchase_count(StringName(shop["id"]), item_id) if timeline != null else 0
	return maxi(0, int(entry["stock"]) - bought)

static func buy_unavailable_reason(
	character: CharacterState,
	timeline: TimelineState,
	shop: Dictionary,
	item_id: StringName
) -> String:
	if character == null:
		return "Current-character state is required."
	var entry := stock_entry(shop, item_id)
	if entry.is_empty():
		return "This shop does not sell that."
	if stock_remaining(timeline, shop, item_id) <= 0:
		return "Sold out until tomorrow."
	if character.silver < int(entry["price"]):
		return "Not enough silver."
	return ""

static func buy(
	character: CharacterState,
	timeline: TimelineState,
	shop: Dictionary,
	item_id: StringName,
	quantity: int = 1
) -> Dictionary:
	if character == null or timeline == null:
		return _failure("Current-character and timeline state are required.")
	if quantity < 1:
		return _failure("Quantity must be at least 1.")
	var shop_error := ShopContentLoader.validate_shop(shop)
	if not shop_error.is_empty():
		return _failure(shop_error)
	var entry := stock_entry(shop, item_id)
	if entry.is_empty():
		return _failure("This shop does not sell that.")
	var remaining := stock_remaining(timeline, shop, item_id)
	if remaining < quantity:
		return _failure("Sold out until tomorrow." if remaining <= 0 else "Only %d left today." % remaining)
	var total := int(entry["price"]) * quantity
	if character.silver < total:
		return _failure("Not enough silver.")
	character.silver -= total
	character.inventory[String(item_id)] = int(character.inventory.get(String(item_id), 0)) + quantity
	timeline.record_shop_purchase(StringName(shop["id"]), item_id, quantity)
	return {
		"success": true,
		"message": "Bought %s x%d for %d silver." % [String(item_id).capitalize(), quantity, total],
		"item_id": String(item_id),
		"quantity": quantity,
		"total_price": total,
	}

static func sell_price(shop: Dictionary, item_definition: Dictionary) -> int:
	var item_id := String(item_definition.get("id", ""))
	var entry := stock_entry(shop, StringName(item_id))
	var base := 0
	if not entry.is_empty():
		base = int(entry["price"])
	else:
		base = int(CATEGORY_BASE_VALUE.get(String(item_definition.get("category", "")), 1))
	if base <= 0:
		return 0
	return maxi(1, floori(float(base) * float(shop.get("sell_rate_percent", 50)) / 100.0))

static func sell_unavailable_reason(
	character: CharacterState,
	shop: Dictionary,
	item_definition: Dictionary
) -> String:
	if character == null:
		return "Current-character state is required."
	var item_id := String(item_definition.get("id", ""))
	if item_id.is_empty() or int(character.inventory.get(item_id, 0)) <= 0:
		return "You do not own this item."
	if String(item_definition.get("category", "")) == "quest_item":
		return "Quest items cannot be sold."
	var equipment_id := String(item_definition.get("equipment_id", ""))
	if not equipment_id.is_empty() and String(character.equipment.get("weapon_id", "")) == equipment_id:
		return "Equipped gear cannot be sold."
	if sell_price(shop, item_definition) <= 0:
		return "This shop will not buy that."
	return ""

static func sell(
	character: CharacterState,
	shop: Dictionary,
	item_definition: Dictionary,
	quantity: int = 1
) -> Dictionary:
	if character == null:
		return _failure("Current-character state is required.")
	if quantity < 1:
		return _failure("Quantity must be at least 1.")
	var shop_error := ShopContentLoader.validate_shop(shop)
	if not shop_error.is_empty():
		return _failure(shop_error)
	var item_id := String(item_definition.get("id", ""))
	if int(character.inventory.get(item_id, 0)) < quantity:
		return _failure("You do not own that many.")
	var reason := sell_unavailable_reason(character, shop, item_definition)
	if not reason.is_empty():
		return _failure(reason)
	var total := sell_price(shop, item_definition) * quantity
	var remaining := int(character.inventory[item_id]) - quantity
	if remaining <= 0:
		character.inventory.erase(item_id)
	else:
		character.inventory[item_id] = remaining
	character.silver += total
	return {
		"success": true,
		"message": "Sold %s x%d for %d silver." % [String(item_definition.get("name", item_id)), quantity, total],
		"item_id": item_id,
		"quantity": quantity,
		"total_price": total,
	}

static func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message}
