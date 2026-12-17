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
var _portrait_tween: Tween
var _breath_tween: Tween
var _home := Vector2.ZERO
var _portrait_home := Vector2.ZERO
var _last_speaker: String = ""
var _blip_timer: Timer
var _typing: bool = false
## The key that opened the panel must not also pick the first option.
var _accept_guard_ms: int = 0


func _ready() -> void:
	theme = MurimTheme.build()
	var serif := load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font
	if serif != null:
		_speaker.add_theme_font_override("font", serif)
		_speaker.add_theme_font_size_override("font_size", 18)
	_home = _window.position
	_portrait_home = _portrait.position
	_portrait_frame.texture = load("res://assets/ui/portrait_frame.png")
	_nameplate.texture = load("res://assets/ui/nameplate.png")
	_close_button.pressed.connect(_on_close_pressed)
	_blip_timer = Timer.new()
	_blip_timer.wait_time = 0.06
	_blip_timer.timeout.connect(_on_type_blip)
	add_child(_blip_timer)
	hide()


func present(speaker: String, text: String, options: Array) -> void:
	_speaker.text = speaker
	_text.text = text
	var accent := _accent_for(speaker)
	_speaker.add_theme_color_override("font_color", accent)
	_nameplate.modulate = Color.WHITE.lerp(accent, 0.35)
	_portrait.texture = load(ActorGraphics.portrait_path(speaker))
	for child in _options.get_children():
		_options.remove_child(child)
		child.queue_free()
	var first_button: Button = null
	var index := 0
	for option in options:
		var button := Button.new()
		button.name = "Option_%s" % option["id"]
		button.text = option["text"]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0.0, 24.0)
		button.add_theme_font_size_override("font_size", 14)
		button.modulate.a = 0.0
		button.pressed.connect(_on_option_pressed.bind(StringName(option["id"])))
		button.mouse_entered.connect(func() -> void: Sfx.play("click", -18.0, 1.2))
		_options.add_child(button)
		_reveal_option(button, index)
		if first_button == null:
			first_button = button
		index += 1
	show()
	_accept_guard_ms = Time.get_ticks_msec() + 180
	if first_button != null:
		first_button.grab_focus()
	modulate.a = 0.0
	_window.position = _home + Vector2(0.0, 8.0)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "modulate:a", 1.0, 0.16)
	tween.tween_property(_window, "position", _home, 0.2)
	_play_portrait(speaker)
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	_text.visible_characters = 0
	_typing = true
	_blip_timer.start()
	_type_tween = create_tween()
	_type_tween.tween_property(_text, "visible_characters", text.length(),
		maxf(0.15, text.length() / 55.0))
	_type_tween.tween_callback(func() -> void:
		_typing = false
		_blip_timer.stop())

## Each speaker gets their own nameplate accent colour.
func _accent_for(speaker: String) -> Color:
	var normalized := speaker.to_lower()
	if normalized.contains("seo"):
		return Color("#9fd8b8")
	if normalized.contains("bandit"):
		return Color("#f08a7a")
	if normalized.contains("innkeeper"):
		return Color("#ffd68f")
	return Color("#f7ebd6")

## Portrait slides and scales in when the speaker changes, then breathes.
func _play_portrait(speaker: String) -> void:
	if speaker == _last_speaker and _last_speaker != "":
		return
	_last_speaker = speaker
	if _portrait_tween != null and _portrait_tween.is_valid():
		_portrait_tween.kill()
	if _breath_tween != null and _breath_tween.is_valid():
		_breath_tween.kill()
	_portrait.pivot_offset = _portrait.size * 0.5
	_portrait.position = _portrait_home + Vector2(-12.0, 0.0)
	_portrait.scale = Vector2(0.9, 0.9)
	_portrait.modulate.a = 0.0
	_portrait_tween = create_tween().set_parallel(true)
	_portrait_tween.tween_property(_portrait, "position", _portrait_home, 0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_portrait_tween.tween_property(_portrait, "scale", Vector2.ONE, 0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_portrait_tween.tween_property(_portrait, "modulate:a", 1.0, 0.16)
	_portrait_tween.chain().tween_callback(_start_portrait_breath)

func _start_portrait_breath() -> void:
	if _portrait == null:
		return
	_portrait.scale = Vector2.ONE
	_breath_tween = create_tween().set_loops()
	_breath_tween.tween_property(_portrait, "scale", Vector2(1.015, 1.03), 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_breath_tween.tween_property(_portrait, "scale", Vector2.ONE, 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _on_type_blip() -> void:
	if not _typing or not visible:
		return
	var shown := _text.visible_characters
	if shown <= 0 or shown >= _text.text.length():
		return
	if shown % 3 == 0:
		Sfx.play("click", -28.0, 1.6)

func _reveal_option(button: Button, index: int) -> void:
	await get_tree().process_frame
	if not is_instance_valid(button) or not is_inside_tree():
		return
	button.position.x = 12.0
	var tween := button.create_tween().set_parallel(true)
	tween.tween_property(button, "modulate:a", 1.0, 0.16).set_delay(index * 0.06)
	tween.tween_property(button, "position:x", 0.0, 0.18).set_delay(index * 0.06) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func close() -> void:
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()
	_typing = false
	if _blip_timer != null:
		_blip_timer.stop()
	hide()

## Accept during the typewriter and menu navigation run in _input, before the
## focused option button or the built-in focus walker can act on the key.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _typing and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_finish_typewriter()
		return
	_handle_navigation(event)

func _finish_typewriter() -> void:
	_text.visible_characters = _text.text.length()
	_typing = false
	_blip_timer.stop()
	if _type_tween != null and _type_tween.is_valid():
		_type_tween.kill()

## Options answer to the keyboard, the gamepad and the number row, so a mouse
## is not needed to move the story.
func _unhandled_input(event: InputEvent) -> void:
	_handle_navigation(event)

func _handle_navigation(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_close_pressed()
		return
	if _typing and event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_finish_typewriter()
		return
	if Time.get_ticks_msec() < _accept_guard_ms:
		return
	var buttons: Array = _options.get_children()
	buttons.append(_close_button)
	if MenuNavigation.handle(self, buttons, event):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var index := int(event.physical_keycode) - KEY_1
	if index < 0 or index >= _options.get_child_count():
		return
	var button := _options.get_child(index) as Button
	if button == null:
		return
	get_viewport().set_input_as_handled()
	button.pressed.emit()

func _on_option_pressed(option_id: StringName) -> void:
	Sfx.play("click", -12.0)
	option_chosen.emit(option_id)

func _on_close_pressed() -> void:
	close()
	closed.emit()
