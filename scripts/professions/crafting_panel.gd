class_name CraftingPanel
extends Control

const ItemContent = preload("res://scripts/inventory/item_content.gd")
const CraftingContentLoader = preload("res://scripts/professions/crafting_content.gd")
const CraftingRules = preload("res://scripts/professions/crafting_rules.gd")

signal closed
signal character_changed
signal time_action_resolved(title: String, days: int, message: String, glyph: String, accent: Color)

@onready var _window: Panel = $Window
@onready var _title: Label = $Window/Title
@onready var _silver: Label = $Window/Silver
@onready var _close_button: Button = $Window/Close
@onready var _recipe_list: VBoxContainer = $Window/RecipeScroll/RecipeList
@onready var _feedback_label: Label = $Window/Feedback
@onready var _detail_panel: Panel = $Window/DetailPanel
@onready var _output_icon: TextureRect = $Window/DetailPanel/OutputIcon
@onready var _output_name: Label = $Window/DetailPanel/OutputName
@onready var _station_label: Label = $Window/DetailPanel/StationLabel
@onready var _description: Label = $Window/DetailPanel/Description
@onready var _ingredients: Label = $Window/DetailPanel/Ingredients
@onready var _costs: Label = $Window/DetailPanel/Costs
@onready var _status: Label = $Window/DetailPanel/Status
@onready var _action_button: Button = $Window/DetailPanel/Action

var _character: CharacterState
var _timeline: TimelineState
var _station_kind: String = ""
var _recipes: Array = []
var _item_definitions: Dictionary = {}
var _selected_recipe: StringName = &""
var _feedback: String = ""
var _recipe_buttons: Array = []
var _busy: bool = false
var _home := Vector2.ZERO

func _ready() -> void:
	theme = MurimTheme.build()
	var serif := load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font
	if serif != null:
		_title.add_theme_font_override("font", serif)
	_close_button.pressed.connect(_on_close_pressed)
	_action_button.pressed.connect(_on_action_pressed)
	_output_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_home = _window.position
	hide()

func open(character: CharacterState, timeline: TimelineState, station_id: StringName, kind: String) -> void:
	_character = character
	_timeline = timeline
	_station_kind = kind
	_item_definitions = ItemContent.load_all()
	var all_recipes: Dictionary = CraftingContentLoader.load_all_recipes()
	_recipes.clear()
	for recipe_id in all_recipes:
		var recipe: Dictionary = all_recipes[recipe_id]
		if String(recipe.get("station", "")) == kind:
			_recipes.append(recipe)
	_recipes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["name"]) < String(b["name"]))
	_title.text = "Forge" if kind == "forge" else "Alchemy Table"
	_selected_recipe = &""
	_feedback = ""
	_busy = false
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
	_feedback_label.text = _feedback
	for child in _recipe_list.get_children():
		_recipe_list.remove_child(child)
		child.queue_free()
	_recipe_buttons.clear()
	if _recipes.is_empty():
		_detail_panel.visible = false
		_selected_recipe = &""
		var empty := Label.new()
		empty.name = "EmptyLabel"
		empty.text = "No recipes for this station."
		empty.add_theme_font_size_override("font_size", 12)
		_recipe_list.add_child(empty)
		return
	var known_ids: Array[String] = []
	for recipe in _recipes:
		if _character.known_recipes.has(String(recipe["id"])):
			known_ids.append(String(recipe["id"]))
	if known_ids.is_empty():
		_detail_panel.visible = false
		_selected_recipe = &""
		var empty := Label.new()
		empty.name = "EmptyLabel"
		empty.text = "No recipes learned yet."
		empty.add_theme_font_size_override("font_size", 12)
		_recipe_list.add_child(empty)
		return
	if _selected_recipe.is_empty() or not known_ids.has(String(_selected_recipe)):
		_selected_recipe = StringName(known_ids[0])
	for recipe in _recipes:
		if not _character.known_recipes.has(String(recipe["id"])):
			continue
		_add_recipe_button(recipe)
	_update_detail()

func _add_recipe_button(recipe: Dictionary) -> void:
	var recipe_id := String(recipe["id"])
	var output: Dictionary = _item_definitions.get(String(recipe["output_item_id"]), {})
	var button := Button.new()
	button.name = "Recipe_%s" % recipe_id
	button.text = "%s  ·  %dd" % [String(recipe["name"]), int(recipe["time_days"])]
	if not output.is_empty():
		button.icon = load("res://assets/" + String(output["icon"])) as Texture2D
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", 24)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0.0, 32.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(_on_recipe_pressed.bind(StringName(recipe_id)))
	button.focus_entered.connect(_on_recipe_focused.bind(StringName(recipe_id)))
	_recipe_list.add_child(button)
	_recipe_buttons.append(button)

func _recipe_by_id(recipe_id: String) -> Dictionary:
	for recipe in _recipes:
		if String(recipe["id"]) == recipe_id:
			return recipe
	return {}

func _on_recipe_pressed(recipe_id: StringName) -> void:
	_feedback = ""
	_selected_recipe = recipe_id
	_update_detail()

func _on_recipe_focused(recipe_id: StringName) -> void:
	if recipe_id == _selected_recipe:
		return
	_feedback = ""
	_selected_recipe = recipe_id
	_update_detail()

func _update_detail() -> void:
	var recipe := _recipe_by_id(String(_selected_recipe))
	if recipe.is_empty():
		_detail_panel.visible = false
		return
	_detail_panel.visible = true
	var output_id := String(recipe["output_item_id"])
	var output: Dictionary = _item_definitions.get(output_id, {})
	_output_icon.texture = load("res://assets/" + String(output.get("icon", "icons/item_placeholder.png"))) as Texture2D
	_output_name.text = String(recipe["name"])
	_station_label.text = "Station: %s" % String(recipe["station"]).capitalize()
	_description.text = String(recipe.get("description", output.get("description", "")))
	var ingredient_lines: Array[String] = []
	var ingredients: Dictionary = recipe["ingredients"]
	for item_id in ingredients:
		var owned := int(_character.inventory.get(String(item_id), 0))
		var needed := int(ingredients[item_id])
		var item_name := String(_item_definitions.get(String(item_id), {}).get("name", String(item_id).capitalize()))
		ingredient_lines.append("%s %d/%d" % [item_name, owned, needed])
	_ingredients.text = "Ingredients: " + ", ".join(ingredient_lines)
	_costs.text = "Cost: %d silver · %d day%s" % [
		int(recipe["silver_cost"]), int(recipe["time_days"]),
		"" if int(recipe["time_days"]) == 1 else "s",
	]
	var reason := CraftingRules.unavailable_reason(_character, recipe, _item_definitions)
	_action_button.disabled = _busy or not reason.is_empty()
	_status.text = reason
	_feedback_label.text = _feedback

func _on_action_pressed() -> void:
	if _busy or _character == null or _selected_recipe.is_empty():
		return
	var recipe := _recipe_by_id(String(_selected_recipe))
	if recipe.is_empty():
		return
	var result: Dictionary = CraftingRules.craft(_character, recipe, _item_definitions)
	_feedback = String(result["message"])
	if not result.get("success", false):
		Sfx.play("click", -14.0)
		_refresh()
		return
	Sfx.play("chime", -14.0)
	character_changed.emit()
	_refresh()
	var days := int(result.get("days", 0))
	if days > 0:
		_busy = true
		_refresh()
		var accent := Color("#c98a4b") if _station_kind == "forge" else Color("#7fb069")
		var glyph := "锻" if _station_kind == "forge" else "丹"
		time_action_resolved.emit(String(recipe["name"]), days, _feedback, glyph, accent)
	else:
		MenuNavigation.focus_first(_buttons())

## Called by the game after the time stinger finishes.
func finish_time_action() -> void:
	_busy = false
	if visible:
		_refresh()
		_focus_selected_recipe()

func _focus_selected_recipe() -> void:
	if not _selected_recipe.is_empty():
		var button := _recipe_list.get_node_or_null("Recipe_%s" % String(_selected_recipe)) as Button
		if button != null and not button.disabled:
			button.grab_focus()
			return
	MenuNavigation.ensure_focus(self, _buttons(), _close_button)

func set_result_message(text: String) -> void:
	_feedback = text
	if visible:
		_refresh()

func close_now() -> void:
	_busy = false
	hide()
	closed.emit()

func _buttons() -> Array:
	var controls: Array = []
	controls.append_array(_recipe_buttons)
	if _detail_panel.visible:
		controls.append(_action_button)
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

func _on_close_pressed() -> void:
	if _busy:
		return
	Sfx.play("click", -14.0)
	hide()
	closed.emit()
