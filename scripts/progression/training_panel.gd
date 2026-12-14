class_name TrainingPanel
extends Control

const ProgressionRules = preload("res://scripts/progression/progression_rules.gd")

signal closed

@onready var _summary: Label = $Window/CharacterSummary
@onready var _message: Label = $Window/Message
@onready var _study_button: Button = $Window/Study
@onready var _practice_button: Button = $Window/Practice
@onready var _focused_practice_button: Button = $Window/FocusedPractice
@onready var _breakthrough_button: Button = $Window/Breakthrough
@onready var _close_button: Button = $Window/Close
@onready var _portrait: TextureRect = $Window/Portrait

var _character: CharacterState
var _breakthrough_definition: Dictionary = {}

func _ready() -> void:
	theme = MurimTheme.build()
	_portrait.texture = load("res://assets/portraits/seo.png")
	_study_button.pressed.connect(_on_study_pressed)
	_practice_button.pressed.connect(_on_practice_pressed)
	_focused_practice_button.pressed.connect(_on_focused_practice_pressed)
	_breakthrough_button.pressed.connect(_on_breakthrough_pressed)
	_close_button.pressed.connect(_on_close_pressed)
	hide()

func open(character: CharacterState, breakthrough_definition: Dictionary) -> void:
	_character = character
	_breakthrough_definition = breakthrough_definition
	_message.text = "Instructor Seo offers a lesson in Straight Palm."
	_refresh()
	show()

func update_character(character: CharacterState) -> void:
	_character = character
	_refresh()

func _refresh() -> void:
	if _character == null:
		return
	var technique: Dictionary = _character.known_techniques.get("straight_palm", {})
	var technique_status := "Not studied"
	if not technique.is_empty():
		technique_status = "Comprehension %d | Mastery %d | Execution %s" % [
			technique["comprehension"],
			technique["mastery"],
			"ready" if technique["execution_unlocked"] else "locked",
		]
	_summary.text = "%s | %s\nHP %d/%d | Energy %d/%d | Silver %d | Insight %d\nStraight Palm: %s" % [
		_character.character_name,
		String(_character.realm_id).replace("_", " ").capitalize(),
		_character.current_hp,
		_character.combat_stats["max_hp"],
		_character.current_energy,
		_character.combat_stats["max_energy"],
		_character.silver,
		_character.training_insight,
		technique_status,
	]
	_practice_button.disabled = technique.is_empty() or technique["execution_unlocked"]
	_focused_practice_button.disabled = technique.is_empty() \
		or technique["comprehension"] < ProgressionRules.STUDY_COMPREHENSION_GAIN \
		or _character.training_insight < ProgressionRules.PRACTICE_INSIGHT_COST \
		or technique["mastery"] >= ProgressionRules.MAX_TECHNIQUE_PROGRESS
	_breakthrough_button.disabled = _character.realm_id != &"third_rate"

func _on_study_pressed() -> void:
	_show_result(ProgressionRules.study_technique(_character, &"straight_palm"))

func _on_practice_pressed() -> void:
	_show_result(ProgressionRules.practice_technique(_character, &"straight_palm"))

func _on_focused_practice_pressed() -> void:
	_show_result(ProgressionRules.practice_technique(_character, &"straight_palm", true))

func _on_breakthrough_pressed() -> void:
	_show_result(ProgressionRules.attempt_breakthrough(_character, _breakthrough_definition))

func _on_close_pressed() -> void:
	Sfx.play("click")
	hide()
	closed.emit()

func _show_result(result: Dictionary) -> void:
	_message.text = result["message"]
	_refresh()
	_message.modulate = Color("#ffd68f")
	var tween := create_tween()
	tween.tween_property(_message, "modulate", Color.WHITE, 0.6)
