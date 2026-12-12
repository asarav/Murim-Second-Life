class_name DialoguePanel
extends Control

signal option_chosen(option_id: StringName)
signal closed

@onready var _speaker: Label = $Window/Speaker
@onready var _text: Label = $Window/Text
@onready var _options: VBoxContainer = $Window/Options
@onready var _close_button: Button = $Window/Close

func _ready() -> void:
	_close_button.pressed.connect(_on_close_pressed)
	hide()

func present(speaker: String, text: String, options: Array) -> void:
	_speaker.text = speaker
	_text.text = text
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	for option in options:
		var button := Button.new()
		button.name = "Option_%s" % option["id"]
		button.text = option["text"]
		button.custom_minimum_size = Vector2(0.0, 26.0)
		button.pressed.connect(_on_option_pressed.bind(StringName(option["id"])))
		_options.add_child(button)
	show()

func close() -> void:
	hide()

func _on_option_pressed(option_id: StringName) -> void:
	option_chosen.emit(option_id)

func _on_close_pressed() -> void:
	hide()
	closed.emit()
