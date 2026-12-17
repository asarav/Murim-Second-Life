class_name StatusInventoryPanel
extends Control

const ItemContent = preload("res://scripts/inventory/item_content.gd")
const InventoryRules = preload("res://scripts/inventory/inventory_rules.gd")
const CultivationContentLoader = preload("res://scripts/progression/cultivation_content.gd")
const CultivationRules = preload("res://scripts/progression/cultivation_rules.gd")

signal closed
signal character_changed
signal time_action_resolved(title: String, days: int, message: String, glyph: String, accent: Color)

@onready var _status_tab: Button = $Window/StatusTab
@onready var _inventory_tab: Button = $Window/InventoryTab
@onready var _cultivation_tab: Button = $Window/CultivationTab
@onready var _cultivation_page: Control = $Window/CultivationPage
@onready var _cultivation_summary: Label = $Window/CultivationPage/Summary
@onready var _cultivation_list: VBoxContainer = $Window/CultivationPage/ActionScroll/ActionList
@onready var _cultivation_feedback: Label = $Window/CultivationPage/Feedback
@onready var _close_button: Button = $Window/Close
@onready var _status_page: Control = $Window/StatusPage
@onready var _inventory_page: Control = $Window/InventoryPage
@onready var _summary: Label = $Window/StatusPage/Summary
@onready var _details: Label = $Window/StatusPage/Details
@onready var _item_list: VBoxContainer = $Window/InventoryPage/ItemScroll/ItemList
@onready var _feedback_label: Label = $Window/InventoryPage/Feedback
@onready var _empty_label: Label = $Window/InventoryPage/EmptyLabel
@onready var _detail_panel: Panel = $Window/InventoryPage/DetailPanel
@onready var _item_icon: TextureRect = $Window/InventoryPage/DetailPanel/ItemIcon
@onready var _item_name: Label = $Window/InventoryPage/DetailPanel/ItemName
@onready var _item_category: Label = $Window/InventoryPage/DetailPanel/ItemCategory
@onready var _item_description: Label = $Window/InventoryPage/DetailPanel/ItemDescription
@onready var _item_quantity: Label = $Window/InventoryPage/DetailPanel/ItemQuantity
@onready var _item_status: Label = $Window/InventoryPage/DetailPanel/ItemStatus
@onready var _action_button: Button = $Window/InventoryPage/DetailPanel/Action

var _character: CharacterState
var _timeline: TimelineState
var _legacy: LegacyState
var _item_definitions: Dictionary = {}
var _selected_item: StringName = &""
var _feedback: String = ""
var _item_buttons: Array = []
var _active_page: StringName = &"status"
var _home := Vector2.ZERO
var _busy: bool = false
var _methods: Dictionary = {}
var _styles: Dictionary = {}
var _meridians: Array = []
var _fusions: Dictionary = {}
var _cultivation_buttons: Array = []

func _ready() -> void:
	theme = MurimTheme.build()
	var title := $Window/Title as Label
	var serif := load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font
	if serif != null:
		title.add_theme_font_override("font", serif)
	_status_tab.pressed.connect(_on_status_tab_pressed)
	_inventory_tab.pressed.connect(_on_inventory_tab_pressed)
	_cultivation_tab.pressed.connect(_on_cultivation_tab_pressed)
	_close_button.pressed.connect(_on_close_pressed)
	_action_button.pressed.connect(_on_action_pressed)
	_item_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_home = ($Window as Control).position
	hide()

func open(character: CharacterState, timeline: TimelineState, legacy: LegacyState) -> void:
	_character = character
	_timeline = timeline
	_legacy = legacy
	_item_definitions = ItemContent.load_all()
	_methods = CultivationContentLoader.load_all_methods()
	_styles = CultivationContentLoader.load_all_styles()
	_meridians = CultivationContentLoader.load_all_meridians()
	_fusions = CultivationContentLoader.load_all_fusions()
	_busy = false
	_selected_item = &""
	_feedback = ""
	_refresh_status()
	_show_page(&"status")
	show()
	modulate.a = 1.0
	($Window as Control).position = _home
	if DisplayServer.get_name() != "headless":
		modulate.a = 0.0
		($Window as Control).position = _home + Vector2(0.0, 8.0)
		var tween := create_tween().set_parallel(true)
		tween.tween_property(self, "modulate:a", 1.0, 0.14)
		tween.tween_property($Window, "position", _home, 0.18) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	MenuNavigation.focus_first(_buttons())

func _show_page(page: StringName) -> void:
	_active_page = page
	_status_page.visible = page == &"status"
	_inventory_page.visible = page == &"inventory"
	_cultivation_page.visible = page == &"cultivation"
	_status_tab.button_pressed = page == &"status"
	_inventory_tab.button_pressed = page == &"inventory"
	_cultivation_tab.button_pressed = page == &"cultivation"
	_feedback = ""
	_feedback_label.text = ""
	_cultivation_feedback.text = ""
	if page == &"status":
		_refresh_status()
	elif page == &"inventory":
		_refresh_inventory()
	else:
		_refresh_cultivation()

func _refresh_status() -> void:
	if _character == null:
		return
	var realm := String(_character.realm_id).replace("_", " ").capitalize()
	var date_text := "1年1月1日"
	if _timeline != null:
		date_text = _timeline.date_text()
	var life_count := 1
	if _legacy != null:
		life_count = _legacy.life_count
	_summary.text = "%s | %s\nLife %d | %s\nHP %d/%d | Qi %d/%d | Silver %d | Insight %d" % [
		_character.character_name,
		realm,
		life_count,
		date_text,
		_character.current_hp,
		_character.combat_stats["max_hp"],
		_character.current_qi,
		_character.combat_stats["max_qi"],
		_character.silver,
		_character.training_insight,
	]
	var attributes: Dictionary = _character.attributes
	var weapon_id := String(_character.equipment.get("weapon_id", ""))
	var weapon_text := "None"
	if not weapon_id.is_empty():
		weapon_text = weapon_id.replace("_", " ").capitalize()
	var technique: Dictionary = _character.known_techniques.get("straight_palm", {})
	var technique_text := "Not studied"
	if not technique.is_empty():
		technique_text = "Comprehension %d/100 | Mastery %d/100 | Execution %s" % [
			int(technique.get("comprehension", 0)),
			int(technique.get("mastery", 0)),
			"ready" if technique.get("execution_unlocked", false) else "locked",
		]
	_details.text = (
		"Attributes\n"
		+ "Strength %d | Agility %d | Constitution %d\n"
		+ "Internal Energy %d | Comprehension %d\n"
		+ "Martial Insight %d | Mental Fortitude %d\n\n"
		+ "Equipped weapon: %s\n"
		+ "Straight Palm: %s"
	) % [
		attributes["strength"],
		attributes["agility"],
		attributes["constitution"],
		attributes["internal_energy"],
		attributes["comprehension"],
		attributes["martial_insight"],
		attributes["mental_fortitude"],
		weapon_text,
		technique_text,
	]

func _refresh_inventory() -> void:
	for child in _item_list.get_children():
		_item_list.remove_child(child)
		child.queue_free()
	_item_buttons.clear()
	if _character == null:
		return
	var owned_ids: Array[String] = []
	for item_id in _item_definitions:
		if int(_character.inventory.get(String(item_id), 0)) > 0:
			owned_ids.append(String(item_id))
	if owned_ids.is_empty():
		_empty_label.visible = true
		_detail_panel.visible = false
		_selected_item = &""
		_feedback_label.text = _feedback
		return
	_empty_label.visible = false
	_detail_panel.visible = true
	for category in ItemContent.CATEGORIES:
		var category_ids: Array[String] = []
		for item_id in owned_ids:
			var definition: Dictionary = _item_definitions[item_id]
			if String(definition["category"]) == category:
				category_ids.append(item_id)
		if category_ids.is_empty():
			continue
		category_ids.sort_custom(func(a: String, b: String) -> bool:
			return String(_item_definitions[a]["name"]) < String(_item_definitions[b]["name"]))
		var heading := Label.new()
		heading.name = "Category_%s" % category
		heading.text = _category_label(category)
		heading.add_theme_font_size_override("font_size", 11)
		heading.add_theme_color_override("font_color", Color("#d9a33c"))
		heading.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		_item_list.add_child(heading)
		for item_id in category_ids:
			_add_item_button(item_id)
	if _selected_item.is_empty() or not owned_ids.has(String(_selected_item)):
		_selected_item = StringName(owned_ids[0])
	_update_item_details()

func _add_item_button(item_id: String) -> void:
	var definition: Dictionary = _item_definitions[item_id]
	var quantity := int(_character.inventory.get(item_id, 0))
	var button := Button.new()
	button.name = "Item_%s" % item_id
	button.text = "%s   x%d" % [definition["name"], quantity]
	button.icon = load("res://assets/" + String(definition["icon"])) as Texture2D
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 24)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0.0, 32.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(_on_item_pressed.bind(StringName(item_id)))
	button.focus_entered.connect(_on_item_focused.bind(StringName(item_id)))
	_item_list.add_child(button)
	_item_buttons.append(button)

func _on_item_pressed(item_id: StringName) -> void:
	_feedback = ""
	_selected_item = item_id
	_update_item_details()

func _on_item_focused(item_id: StringName) -> void:
	if item_id == _selected_item:
		return
	_feedback = ""
	_selected_item = item_id
	_update_item_details()

func _update_item_details() -> void:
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
	_item_quantity.text = "Owned: %d" % int(_character.inventory.get(item_id, 0))
	var action := InventoryRules.action_for(definition)
	var label := InventoryRules.action_label(definition)
	_action_button.visible = not label.is_empty()
	_action_button.text = label if not label.is_empty() else "No action"
	var reason := InventoryRules.unavailable_reason(_character, definition, &"field")
	if action.is_empty():
		reason = "This item has no field action."
	_action_button.disabled = not reason.is_empty()
	_item_status.text = reason
	_feedback_label.text = _feedback

func _on_action_pressed() -> void:
	if _character == null or _selected_item.is_empty():
		return
	var item_id := String(_selected_item)
	if not _item_definitions.has(item_id):
		return
	var result: Dictionary = InventoryRules.use_item(
		_character,
		_selected_item,
		&"field",
		_item_definitions[item_id]
	)
	_feedback = String(result["message"])
	if result["success"]:
		Sfx.play("chime", -14.0)
		_refresh_status()
		_refresh_inventory()
		character_changed.emit()
	else:
		Sfx.play("click", -14.0)
		_refresh_inventory()
	_focus_selected_item()

## After an item action the focused Action button may vanish or become
## disabled; put focus back on the selected row so keyboard play continues.
func _focus_selected_item() -> void:
	if _selected_item.is_empty():
		MenuNavigation.ensure_focus(self, _buttons(), _close_button)
		return
	var button := _item_list.get_node_or_null("Item_%s" % String(_selected_item)) as Button
	if button != null:
		button.grab_focus()
	else:
		MenuNavigation.ensure_focus(self, _buttons(), _close_button)

func _refresh() -> void:
	_refresh_status()
	if _active_page == &"inventory":
		_refresh_inventory()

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

func _refresh_cultivation() -> void:
	for child in _cultivation_list.get_children():
		_cultivation_list.remove_child(child)
		child.queue_free()
	_cultivation_buttons.clear()
	if _character == null:
		return
	var method: Dictionary = _methods.get(String(_character.active_method_id), {})
	var method_name := String(method.get("name", String(_character.active_method_id)))
	var method_progress := int(_character.known_methods.get(String(_character.active_method_id), 0))
	var style: Dictionary = _styles.get(String(_character.active_style_id), {})
	var style_name := String(style.get("name", String(_character.active_style_id)))
	var known_method_names: Array[String] = []
	for method_id in _character.known_methods:
		known_method_names.append(String(_methods.get(String(method_id), {}).get("name", String(method_id))))
	var known_style_names: Array[String] = []
	for style_id in _character.known_styles:
		known_style_names.append(String(_styles.get(String(style_id), {}).get("name", String(style_id))))
	_cultivation_summary.text = (
		"Active method: %s (%d/100) · Active style: %s\n"
		+ "Known methods: %s · Known styles: %s\n"
		+ "Meridians opened: %d/%d · Insight %d · Silver %d"
	) % [
		method_name, method_progress, style_name,
		", ".join(known_method_names), ", ".join(known_style_names),
		_character.opened_meridians.size(), _meridians.size(),
		_character.training_insight, _character.silver,
	]
	var next_meridian := CultivationRules.next_meridian(_character, _meridians)
	if not next_meridian.is_empty():
		var reason := CultivationRules.meridian_unavailable_reason(_character, next_meridian, _meridians)
		var text := "Open %s · %d insight · %dd" % [
			String(next_meridian["name"]), int(next_meridian["insight_cost"]), int(next_meridian["time_days"]),
		]
		if not reason.is_empty():
			text += " — %s" % reason
		_add_cultivation_button("Meridian_%s" % String(next_meridian["id"]), text, reason,
			_on_meridian_pressed.bind(next_meridian))
	for method_id in _character.known_methods:
		if String(method_id) == String(_character.active_method_id):
			continue
		var candidate: Dictionary = _methods.get(String(method_id), {})
		if candidate.is_empty():
			continue
		var cost: Dictionary = candidate["active_change_cost"]
		var reason := ""
		if not candidate["realm_ids"].has(String(_character.realm_id)):
			reason = "Your realm cannot practice this method."
		elif _character.training_insight < int(cost["insight"]):
			reason = "Not enough training insight."
		var text := "Practice %s · %d insight · %dd" % [
			String(candidate["name"]), int(cost["insight"]), int(cost["days"]),
		]
		if not reason.is_empty():
			text += " — %s" % reason
		_add_cultivation_button("Method_%s" % String(method_id), text, reason,
			_on_method_pressed.bind(candidate))
	var weapon_family := CultivationRules.weapon_family(_character)
	for style_id in _character.known_styles:
		if String(style_id) == String(_character.active_style_id):
			continue
		var candidate: Dictionary = _styles.get(String(style_id), {})
		if candidate.is_empty():
			continue
		var reason := CultivationRules.style_requirements_met(_character, candidate, weapon_family)
		var text := "Use style: %s" % String(candidate["name"])
		if not reason.is_empty():
			text += " — %s" % reason
		_add_cultivation_button("Style_%s" % String(style_id), text, reason,
			_on_style_pressed.bind(candidate))
	for fusion_id in _fusions:
		var fusion: Dictionary = _fusions[fusion_id]
		var reason := CultivationRules.fusion_unavailable_reason(_character, fusion)
		var text := "Fuse %s · %d silver · %d insight · %dd" % [
			String(fusion["name"]), int(fusion["silver_cost"]), int(fusion["insight_cost"]), int(fusion["time_days"]),
		]
		if not reason.is_empty():
			text += " — %s" % reason
		_add_cultivation_button("Fusion_%s" % String(fusion["id"]), text, reason,
			_on_fusion_pressed.bind(fusion))
	if _cultivation_buttons.is_empty():
		var label := Label.new()
		label.text = "No cultivation actions available."
		label.add_theme_font_size_override("font_size", 12)
		_cultivation_list.add_child(label)
	_cultivation_feedback.text = _feedback

func _add_cultivation_button(node_name: String, text: String, reason: String, callback: Callable) -> void:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0.0, 28.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_color_override("font_disabled_color", Color("#a89a80"))
	button.disabled = _busy or not reason.is_empty()
	button.tooltip_text = reason
	button.pressed.connect(callback)
	_cultivation_list.add_child(button)
	_cultivation_buttons.append(button)

func _on_meridian_pressed(meridian: Dictionary) -> void:
	_resolve_cultivation_action(CultivationRules.open_meridian(_character, meridian, _meridians),
		"Open %s" % String(meridian["name"]), "脉", Color("#d9a33c"))

func _on_method_pressed(method: Dictionary) -> void:
	_resolve_cultivation_action(CultivationRules.switch_method(_character, method),
		String(method["name"]), "功", Color("#8bb6d6"))

func _on_style_pressed(style: Dictionary) -> void:
	_resolve_cultivation_action(
		CultivationRules.switch_style(_character, style, CultivationRules.weapon_family(_character)),
		String(style["name"]), "武", Color("#c98a4b"))

func _on_fusion_pressed(fusion: Dictionary) -> void:
	_resolve_cultivation_action(CultivationRules.fuse_techniques(_character, fusion),
		String(fusion["name"]), "合", Color("#b23a34"))

func _resolve_cultivation_action(result: Dictionary, title: String, glyph: String, accent: Color) -> void:
	if _busy:
		return
	_feedback = String(result["message"])
	if not result.get("success", false):
		Sfx.play("click", -14.0)
		_cultivation_feedback.text = _feedback
		_refresh_cultivation()
		MenuNavigation.focus_first(_buttons())
		return
	Sfx.play("chime", -14.0)
	character_changed.emit()
	_refresh_status()
	_refresh_cultivation()
	var days := int(result.get("days", 0))
	if days > 0:
		_busy = true
		_refresh_cultivation()
		time_action_resolved.emit(title, days, _feedback, glyph, accent)
	else:
		MenuNavigation.focus_first(_buttons())

## Called by the game after the time stinger finishes.
func finish_time_action() -> void:
	_busy = false
	if visible:
		_refresh_status()
		_refresh_cultivation()
		MenuNavigation.focus_first(_buttons())

func set_result_message(text: String) -> void:
	_feedback = text
	if visible:
		_refresh_status()
		_refresh_cultivation()

func close_now() -> void:
	_busy = false
	hide()
	closed.emit()

func _buttons() -> Array:
	var controls: Array = [_status_tab, _inventory_tab, _cultivation_tab]
	if _inventory_page.visible:
		controls.append_array(_item_buttons)
		if _action_button.visible:
			controls.append(_action_button)
	elif _cultivation_page.visible:
		controls.append_array(_cultivation_buttons)
	controls.append(_close_button)
	return controls

func _input(event: InputEvent) -> void:
	_handle_menu_event(event)

func _unhandled_input(event: InputEvent) -> void:
	_handle_menu_event(event)

func _handle_menu_event(event: InputEvent) -> void:
	if not visible or _busy:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
		return
	if MenuNavigation.handle(self, _buttons(), event):
		get_viewport().set_input_as_handled()

func _on_status_tab_pressed() -> void:
	Sfx.play("click", -14.0)
	_show_page(&"status")

func _on_inventory_tab_pressed() -> void:
	Sfx.play("click", -14.0)
	_show_page(&"inventory")

func _on_cultivation_tab_pressed() -> void:
	Sfx.play("click", -14.0)
	_show_page(&"cultivation")

func _on_close_pressed() -> void:
	Sfx.play("click", -14.0)
	hide()
	closed.emit()
