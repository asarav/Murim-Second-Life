class_name ShopPanel
extends Control

const ItemContent = preload("res://scripts/inventory/item_content.gd")
const ShopContentLoader = preload("res://scripts/professions/shop_content.gd")
const ShopRules = preload("res://scripts/professions/shop_rules.gd")

signal closed
signal character_changed

@onready var _window: Panel = $Window
@onready var _title: Label = $Window/Title
@onready var _silver: Label = $Window/Silver
@onready var _buy_tab: Button = $Window/BuyTab
@onready var _sell_tab: Button = $Window/SellTab
@onready var _close_button: Button = $Window/Close
@onready var _item_list: VBoxContainer = $Window/ItemScroll/ItemList
@onready var _feedback_label: Label = $Window/Feedback
@onready var _detail_panel: Panel = $Window/DetailPanel
@onready var _item_icon: TextureRect = $Window/DetailPanel/ItemIcon
@onready var _item_name: Label = $Window/DetailPanel/ItemName
@onready var _item_category: Label = $Window/DetailPanel/ItemCategory
@onready var _item_description: Label = $Window/DetailPanel/ItemDescription
@onready var _item_price: Label = $Window/DetailPanel/ItemPrice
@onready var _item_stock: Label = $Window/DetailPanel/ItemStock
@onready var _item_status: Label = $Window/DetailPanel/ItemStatus
@onready var _action_button: Button = $Window/DetailPanel/Action

var _character: CharacterState
var _timeline: TimelineState
var _shop: Dictionary = {}
var _item_definitions: Dictionary = {}
var _tab: StringName = &"buy"
var _selected_item: StringName = &""
var _feedback: String = ""
var _item_buttons: Array = []
var _home := Vector2.ZERO

func _ready() -> void:
	theme = MurimTheme.build()
	var serif := load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font
	if serif != null:
		_title.add_theme_font_override("font", serif)
	_buy_tab.pressed.connect(_on_buy_tab_pressed)
	_sell_tab.pressed.connect(_on_sell_tab_pressed)
	_close_button.pressed.connect(_on_close_pressed)
	_action_button.pressed.connect(_on_action_pressed)
	_item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_home = _window.position
	hide()

func open(character: CharacterState, timeline: TimelineState, shop_id: StringName) -> void:
	_character = character
	_timeline = timeline
	_shop = ShopContentLoader.load_shop(shop_id)
	_item_definitions = ItemContent.load_all()
	_title.text = String(_shop.get("name", "Shop"))
	_tab = &"buy"
	_selected_item = &""
	_feedback = ""
	_refresh()
	show()
	modulate.a = 1.0
	_window.position = _home
	if DisplayServer.get_name() != "headless":
		modulate.a = 0.0
		_window.position = _home + Vector2(0.0, 8.0)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(self, "modulate:a", 1.0, 0.14)
		tween.tween_property(_window, "position", _home, 0.18) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	MenuNavigation.focus_first(_buttons())

func _refresh() -> void:
	if _character == null:
		return
	_silver.text = "Silver %d" % _character.silver
	_buy_tab.button_pressed = _tab == &"buy"
	_sell_tab.button_pressed = _tab == &"sell"
	_feedback_label.text = _feedback
	for child in _item_list.get_children():
		_item_list.remove_child(child)
		child.queue_free()
	_item_buttons.clear()
	var ids: Array[String] = []
	if _tab == &"buy":
		for entry in _shop.get("stock", []):
			ids.append(String(entry["item_id"]))
	else:
		for item_id in _item_definitions:
			if int(_character.inventory.get(String(item_id), 0)) > 0:
				ids.append(String(item_id))
		ids.sort_custom(func(a: String, b: String) -> bool:
			return String(_item_definitions[a]["name"]) < String(_item_definitions[b]["name"]))
	if ids.is_empty():
		_detail_panel.visible = false
		_selected_item = &""
		var empty := Label.new()
		empty.name = "EmptyLabel"
		empty.text = "Nothing to sell." if _tab == &"sell" else "This shop has no stock."
		empty.add_theme_font_size_override("font_size", 12)
		_item_list.add_child(empty)
		return
	if _selected_item.is_empty() or not ids.has(String(_selected_item)):
		_selected_item = StringName(ids[0])
	for item_id in ids:
		_add_item_button(item_id)
	_update_detail()

func _add_item_button(item_id: String) -> void:
	var definition: Dictionary = _item_definitions.get(item_id, {})
	if definition.is_empty():
		return
	var button := Button.new()
	button.name = "Item_%s" % item_id
	if _tab == &"buy":
		var entry := ShopRules.stock_entry(_shop, StringName(item_id))
		var remaining := ShopRules.stock_remaining(_timeline, _shop, StringName(item_id))
		button.text = "%s  %ds  x%d" % [definition["name"], int(entry["price"]), remaining]
	else:
		button.text = "%s  x%d" % [definition["name"], int(_character.inventory.get(item_id, 0))]
	button.icon = load("res://assets/" + String(definition["icon"])) as Texture2D
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 24)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0.0, 32.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(_on_item_pressed.bind(StringName(item_id)))
	button.focus_entered.connect(_on_item_focused.bind(StringName(item_id)))
	_item_list.add_child(button)
	_item_buttons.append(button)

func _on_item_pressed(item_id: StringName) -> void:
	_feedback = ""
	_selected_item = item_id
	_update_detail()

func _on_item_focused(item_id: StringName) -> void:
	if item_id == _selected_item:
		return
	_feedback = ""
	_selected_item = item_id
	_update_detail()

func _update_detail() -> void:
	var item_id := String(_selected_item)
	if item_id.is_empty() or not _item_definitions.has(item_id):
		_detail_panel.visible = false
		return
	_detail_panel.visible = true
	var definition: Dictionary = _item_definitions[item_id]
	_item_icon.texture = load("res://assets/" + String(definition["icon"])) as Texture2D
	_item_name.text = String(definition["name"])
	_item_category.text = _category_label(String(definition["category"]))
	_item_description.text = String(definition["description"])
	var reason := ""
	if _tab == &"buy":
		var entry := ShopRules.stock_entry(_shop, StringName(item_id))
		_item_price.text = "Buy price: %d silver" % int(entry.get("price", 0))
		_item_stock.text = "Stock left today: %d" % ShopRules.stock_remaining(_timeline, _shop, StringName(item_id))
		reason = ShopRules.buy_unavailable_reason(_character, _timeline, _shop, StringName(item_id))
		_action_button.text = "Buy"
	else:
		_item_price.text = "Sell price: %d silver" % ShopRules.sell_price(_shop, definition)
		_item_stock.text = "Owned: %d" % int(_character.inventory.get(item_id, 0))
		reason = ShopRules.sell_unavailable_reason(_character, _shop, definition)
		_action_button.text = "Sell"
	_action_button.disabled = not reason.is_empty()
	_item_status.text = reason
	_feedback_label.text = _feedback

func _on_action_pressed() -> void:
	if _character == null or _selected_item.is_empty():
		return
	var item_id := String(_selected_item)
	if not _item_definitions.has(item_id):
		return
	var result: Dictionary
	if _tab == &"buy":
		result = ShopRules.buy(_character, _timeline, _shop, _selected_item, 1)
	else:
		result = ShopRules.sell(_character, _shop, _item_definitions[item_id], 1)
	_feedback = String(result["message"])
	if result.get("success", false):
		Sfx.play("chime", -14.0)
		character_changed.emit()
	else:
		Sfx.play("click", -14.0)
	_refresh()
	_focus_selected_item()

func _focus_selected_item() -> void:
	if _selected_item.is_empty():
		MenuNavigation.ensure_focus(self, _buttons(), _close_button)
		return
	var button := _item_list.get_node_or_null("Item_%s" % String(_selected_item)) as Button
	if button != null:
		button.grab_focus()
	else:
		MenuNavigation.ensure_focus(self, _buttons(), _close_button)

func _category_label(category: String) -> String:
	match category:
		"crafting_material":
			return "Crafting Materials"
		"weapon":
			return "Weapons"
		"skill_book":
			return "Skill Books"
		"cultivation_book":
			return "Cultivation Manuals"
		"external_arts_book":
			return "External Arts Manuals"
		"elixir":
			return "Elixirs"
		"potion":
			return "Potions"
		"alchemy_material":
			return "Alchemy Materials"
		"building_material":
			return "Building Materials"
		"clothing":
			return "Clothing"
		"consumable":
			return "Consumables"
		"quest_item":
			return "Quest Items"
		_:
			return category.capitalize()

func _buttons() -> Array:
	var controls: Array = [_buy_tab, _sell_tab]
	controls.append_array(_item_buttons)
	if _detail_panel.visible:
		controls.append(_action_button)
	controls.append(_close_button)
	return controls

func _input(event: InputEvent) -> void:
	_handle_menu_event(event)

func _unhandled_input(event: InputEvent) -> void:
	_handle_menu_event(event)

func _handle_menu_event(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
		return
	if MenuNavigation.handle(self, _buttons(), event):
		get_viewport().set_input_as_handled()

func _on_buy_tab_pressed() -> void:
	Sfx.play("click", -14.0)
	_tab = &"buy"
	_selected_item = &""
	_feedback = ""
	_refresh()
	MenuNavigation.focus_first(_buttons())

func _on_sell_tab_pressed() -> void:
	Sfx.play("click", -14.0)
	_tab = &"sell"
	_selected_item = &""
	_feedback = ""
	_refresh()
	MenuNavigation.focus_first(_buttons())

func _on_close_pressed() -> void:
	Sfx.play("click", -14.0)
	hide()
	closed.emit()

func close_now() -> void:
	hide()
	closed.emit()
