class_name TrainingPanel
extends Control

const ProgressionRules = preload("res://scripts/progression/progression_rules.gd")
const CultivationContentLoader = preload("res://scripts/progression/cultivation_content.gd")
const CultivationRules = preload("res://scripts/progression/cultivation_rules.gd")
const LEARN_STYLE_ID: StringName = &"iron_staff_form"

signal closed
signal action_resolved(action_id: StringName, days: int, message: String)

@onready var _window: Panel = $Window
@onready var _summary: Label = $Window/CharacterSummary
@onready var _time_line: Label = $Window/TimeLine
@onready var _requirements: Label = $Window/Requirements
@onready var _message: Label = $Window/Message
@onready var _study_button: Button = $Window/Study
@onready var _practice_button: Button = $Window/Practice
@onready var _focused_practice_button: Button = $Window/FocusedPractice
@onready var _breakthrough_button: Button = $Window/Breakthrough
@onready var _learn_staff_button: Button = $Window/LearnStaff
@onready var _close_button: Button = $Window/Close
@onready var _portrait: TextureRect = $Window/Portrait

var _character: CharacterState
var _timeline: TimelineState
var _breakthrough_definition: Dictionary = {}
var _learn_style: Dictionary = {}
var _busy: bool = false
var _home := Vector2.ZERO
var _focus_after_busy: Button

func _ready() -> void:
	theme = MurimTheme.build()
	var title := $Window/Title as Label
	var serif := load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font
	if serif != null:
		title.add_theme_font_override("font", serif)
	_portrait.texture = load("res://assets/portraits/seo.png")
	_learn_style = CultivationContentLoader.load_style(LEARN_STYLE_ID)
	_home = _window.position
	_study_button.pressed.connect(_on_study_pressed)
	_practice_button.pressed.connect(_on_practice_pressed)
	_focused_practice_button.pressed.connect(_on_focused_practice_pressed)
	_breakthrough_button.pressed.connect(_on_breakthrough_pressed)
	_learn_staff_button.pressed.connect(_on_learn_staff_pressed)
	_close_button.pressed.connect(_on_close_pressed)
	for button in _buttons():
		(button as Button).add_theme_color_override("font_disabled_color", Color("#a89a80"))
	hide()

func open(character: CharacterState, breakthrough_definition: Dictionary,
		timeline: TimelineState = null) -> void:
	_character = character
	_breakthrough_definition = breakthrough_definition
	if timeline != null:
		_timeline = timeline
	_busy = false
	_message.text = "Instructor Seo offers a lesson in Straight Palm."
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

func update_character(character: CharacterState, timeline: TimelineState = null) -> void:
	_character = character
	if timeline != null:
		_timeline = timeline
	_refresh()

## Locks the action row while the transition and time passage play.
func set_busy(busy: bool) -> void:
	_busy = busy
	if busy:
		var current := get_viewport().gui_get_focus_owner() as Button
		if current != null and _buttons().has(current):
			_focus_after_busy = current
		for button in _buttons():
			(button as Button).disabled = true
		return
	_refresh()
	if visible:
		if _focus_after_busy != null and _buttons().has(_focus_after_busy) \
				and not _focus_after_busy.disabled:
			_focus_after_busy.grab_focus()
		else:
			MenuNavigation.focus_first(_buttons())

func is_busy() -> bool:
	return _busy

func _refresh() -> void:
	if _character == null:
		return
	var technique: Dictionary = _character.known_techniques.get("straight_palm", {})
	var technique_status := "Not studied"
	if not technique.is_empty():
		technique_status = "Compr. %d · Mastery %d · %s" % [
			int(technique["comprehension"]),
			int(technique["mastery"]),
			"ready" if technique["execution_unlocked"] else "locked",
		]
	_summary.text = "%s · %s\nHP %d/%d · Qi %d/%d\nSilver %d · Insight %d\nStraight Palm: %s" % [
		_character.character_name,
		String(_character.realm_id).replace("_", " ").capitalize(),
		_character.current_hp,
		_character.combat_stats["max_hp"],
		_character.current_qi,
		_character.combat_stats["max_qi"],
		_character.silver,
		_character.training_insight,
		technique_status,
	]
	if _timeline != null:
		_time_line.text = "%s · Successful actions pass time" % _timeline.date_text()
	else:
		_time_line.text = "Study 1d · Practice 1d · Insight 2d · Breakthrough 2d"
	var requirements_text := _breakthrough_requirements_text()
	_requirements.text = requirements_text
	_breakthrough_button.tooltip_text = requirements_text
	_practice_button.disabled = _busy or technique.is_empty() or technique["execution_unlocked"]
	_focused_practice_button.disabled = _busy or technique.is_empty() \
		or technique["comprehension"] < ProgressionRules.STUDY_COMPREHENSION_GAIN \
		or _character.training_insight < ProgressionRules.PRACTICE_INSIGHT_COST \
		or technique["mastery"] >= ProgressionRules.MAX_TECHNIQUE_PROGRESS
	_breakthrough_button.disabled = _busy or _character.realm_id != &"third_rate"
	_study_button.disabled = _busy
	_close_button.disabled = _busy
	if _learn_style.is_empty():
		_learn_staff_button.disabled = true
		_learn_staff_button.text = "Learn Staff"
		_learn_staff_button.tooltip_text = "Style record is missing."
	elif _character.known_styles.has(String(LEARN_STYLE_ID)):
		_learn_staff_button.disabled = true
		_learn_staff_button.text = "Staff Form known"
		_learn_staff_button.tooltip_text = "You already know Iron Staff Form."
	else:
		var cost: Dictionary = _learn_style["learn_cost"]
		_learn_staff_button.text = "Learn Staff · %dd" % int(cost["days"])
		var reason := ""
		if _character.training_insight < int(cost["insight"]):
			reason = "Not enough training insight."
		_learn_staff_button.disabled = _busy or not reason.is_empty()
		_learn_staff_button.tooltip_text = reason if not reason.is_empty() \
			else "Learn Iron Staff Form (%d insight, %d day)." % [
				int(cost["insight"]), int(cost["days"]),
			]

func _breakthrough_requirements_text() -> String:
	if _breakthrough_definition.is_empty():
		return "Breakthrough requirements are unavailable."
	var prerequisites: Dictionary = _breakthrough_definition.get("prerequisites", {})
	var technique_id := String(prerequisites.get("technique_id", ""))
	var technique_name := technique_id.replace("_", " ").capitalize()
	var technique: Dictionary = _character.known_techniques.get(technique_id, {})
	var required_mastery := int(prerequisites.get("minimum_technique_mastery", 0))
	var mastery := int(technique.get("mastery", 0))
	var execution := bool(technique.get("execution_unlocked", false))
	var insight_cost := int(prerequisites.get("training_insight_cost", 0))
	var attribute_parts: Array[String] = []
	var required_attributes: Dictionary = prerequisites.get("minimum_attributes", {})
	for attribute_id in required_attributes:
		var current := int(_character.attributes.get(attribute_id, 0))
		var required := int(required_attributes[attribute_id])
		attribute_parts.append("%s %d/%d (%s)" % [
			String(attribute_id).replace("_", " ").capitalize(),
			current, required, "met" if current >= required else "need",
		])
	return "Breakthrough · %s execution: %s\n%s mastery %d/%d (%s) · Insight %d/%d (%s)\n%s" % [
		technique_name,
		"met" if execution else "locked",
		technique_name,
		mastery,
		required_mastery,
		"met" if mastery >= required_mastery else "need",
		_character.training_insight,
		insight_cost,
		"met" if _character.training_insight >= insight_cost else "need",
		" · ".join(attribute_parts),
	]

func _on_study_pressed() -> void:
	if _busy:
		return
	_resolve_action(&"study", ProgressionRules.study_technique(_character, &"straight_palm"))

func _on_practice_pressed() -> void:
	if _busy:
		return
	_resolve_action(&"practice", ProgressionRules.practice_technique(_character, &"straight_palm"))

func _on_focused_practice_pressed() -> void:
	if _busy:
		return
	_resolve_action(&"focused_practice",
		ProgressionRules.practice_technique(_character, &"straight_palm", true))

func _on_breakthrough_pressed() -> void:
	if _busy:
		return
	_resolve_action(&"breakthrough",
		ProgressionRules.attempt_breakthrough(_character, _breakthrough_definition))

func _on_learn_staff_pressed() -> void:
	if _busy or _learn_style.is_empty():
		return
	_resolve_action(&"learn_style", CultivationRules.learn_style(_character, _learn_style))

func _buttons() -> Array:
	return [_study_button, _practice_button, _focused_practice_button,
		_breakthrough_button, _learn_staff_button, _close_button]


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
	Sfx.play("click")
	hide()
	closed.emit()

## Closes without a click cue, used when a due event ends the lesson.
func close_now() -> void:
	_busy = false
	hide()
	closed.emit()

func set_result_message(text: String) -> void:
	_message.text = text
	_flash_message()

func _resolve_action(action_id: StringName, result: Dictionary) -> void:
	_show_result(result)
	if not result.get("success", false):
		return
	var days := ProgressionRules.training_time_days(action_id)
	if days <= 0:
		days = int(result.get("days", 0))
	if days > 0:
		action_resolved.emit(action_id, days, String(result["message"]))

func _show_result(result: Dictionary) -> void:
	_message.text = result["message"]
	_refresh()
	_flash_message()

func _flash_message() -> void:
	_message.modulate = Color("#ffd68f")
	var tween := create_tween()
	tween.tween_property(_message, "modulate", Color.WHITE, 0.6)
