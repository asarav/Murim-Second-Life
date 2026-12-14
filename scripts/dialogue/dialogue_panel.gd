class_name DialoguePanel
extends Control

signal option_chosen(option_id: StringName)
signal closed

@onready var _speaker: Label = $Window/Speaker
@onready var _text: Label = $Window/Text
@onready var _options: VBoxContainer = $Window/Options
@onready var _close_button: Button = $Window/Close
@onready var _portrait: TextureRect = $Window/Portrait
@onready var _portrait_frame: TextureRect = $Window/PortraitFrame
@onready var _nameplate: TextureRect = $Window/Nameplate
@onready var _window: Panel = $Window

var _type_tween: Tween
var _home := Vector2.ZERO

func _ready() -> void:
	theme = MurimTheme.build()
	_home = _window.position
	_portrait_frame.texture = load("res://assets/ui/portrait_frame.png")
	_nameplate.texture = load("res://assets/ui/nameplate.png")
	_close_button.pressed.connect(_on_close_pressed)
	hide()

func present(speaker: String, text: String, options: Array) -> void:
	_speaker.text = speaker
	_text.text = text
	_portrait.texture = load(ActorGraphics.portrait_path(speaker))
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	for option in options:
		var button := Button.new()
		button.name = "Option_%s" % option["id"]
		button.text = option["text"]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0.0, 24.0)
		button.add_theme_font_size_override("font_size", 14)
		button.pressed.connect(_on_option_pressed.bind(StringName(option["id"])))
		button.mouse_entered.connect(func() -> void: Sfx.play("click", -18.0, 1.2))
		_options.add_child(button)
	show()
	modulate.a = 0.0
	_window.position = _home + Vector2(0.0, 8.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.16)
	tween.tween_property(_window, "position", _home, 0.2)
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	_text.visible_characters = 0
	_type_tween = create_tween()
	_type_tween.tween_property(_text, "visible_characters", text.length(),
		maxf(0.15, text.length() / 55.0))

func close() -> void:
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	hide()

func _on_option_pressed(option_id: StringName) -> void:
	Sfx.play("click", -12.0)
	option_chosen.emit(option_id)

func _on_close_pressed() -> void:
	close()
	closed.emit()
