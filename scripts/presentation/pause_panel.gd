class_name PausePanel
extends Control

## The pause menu. It holds the status, time, save and load commands, so the
## HUD bar keeps only the status line. Every command is reachable with the
## keyboard, a gamepad or the mouse.

signal resume_requested
signal meditate_requested
signal status_requested
signal save_requested
signal load_requested

@onready var _resume: Button = $Window/Buttons/Resume
@onready var _meditate_button: Button = $Window/Buttons/Meditate
@onready var _status_button: Button = $Window/Buttons/Status
@onready var _save_button: Button = $Window/Buttons/Save
@onready var _load_button: Button = $Window/Buttons/Load
@onready var _window: Panel = $Window

var _home := Vector2.ZERO

func _ready() -> void:
	theme = MurimTheme.build()
	var title := $Window/Title as Label
	var serif := load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font
	if serif != null:
		title.add_theme_font_override("font", serif)
		title.add_theme_font_size_override("font_size", 20)
	_home = _window.position
	_resume.pressed.connect(func() -> void: resume_requested.emit())
	_meditate_button.pressed.connect(func() -> void: meditate_requested.emit())
	_status_button.pressed.connect(func() -> void: status_requested.emit())
	_save_button.pressed.connect(func() -> void: save_requested.emit())
	_load_button.pressed.connect(func() -> void: load_requested.emit())
	hide()

func open() -> void:
	show()
	modulate.a = 0.0
	_window.position = _home + Vector2(0.0, 8.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.12)
	tween.tween_property(_window, "position", _home, 0.16)
	MenuNavigation.focus_first(_buttons())

func close() -> void:
	hide()

func set_commands_enabled(enabled: bool) -> void:
	_meditate_button.disabled = not enabled
	_status_button.disabled = not enabled
	_save_button.disabled = not enabled
	_load_button.disabled = not enabled

func _buttons() -> Array:
	return [_resume, _meditate_button, _status_button, _save_button, _load_button]

func _input(event: InputEvent) -> void:
	_handle_menu_event(event)

func _unhandled_input(event: InputEvent) -> void:
	_handle_menu_event(event)

func _handle_menu_event(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("menu") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
		return
	if MenuNavigation.handle(self, _buttons(), event):
		get_viewport().set_input_as_handled()
