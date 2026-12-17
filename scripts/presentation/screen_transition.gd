class_name ScreenTransition
extends ColorRect

## Reusable screen transitions: Screen Wipe, Battle Swirl, Iris In/Out,
## Stinger and Eyecatch. Every transition runs its mid callback at full cover
## and completes synchronously under the headless test runner.

signal transition_finished

const STYLE_WIPE := 0
const STYLE_SWIRL := 1
const STYLE_IRIS := 2
const STYLE_STINGER := 3
const STYLE_EYECATCH := 4
const BRUSH_FONT := "res://assets/fonts/MaShanZheng-Subset.ttf"
const SERIF_FONT := "res://assets/fonts/ZCOOLXiaoWei-Subset.ttf"
const INK := Color("#0b0f14")
const GOLD := Color("#d9a33c")
const GOLD_HIGH := Color("#ffd68f")
const PAPER := Color("#f3e6cb")
const CINNABAR := Color("#b23a34")

var _busy: bool = false
var _shader: ShaderMaterial
var _style_tween: Tween
var _card: Control
var _card_portrait_frame: TextureRect
var _card_portrait: TextureRect
var _card_glyph: Label
var _card_title: Label
var _card_subtitle: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader = ShaderMaterial.new()
	_shader.shader = load("res://scripts/presentation/transition.gdshader")
	_shader.set_shader_parameter("progress", 0.0)
	_shader.set_shader_parameter("flash", 0.0)
	_shader.set_shader_parameter("pulse", 0.0)
	material = _shader
	color = Color.WHITE
	_build_card()


func transitions_enabled() -> bool:
	return DisplayServer.get_name() != "headless"


func is_busy() -> bool:
	return _busy


func _build_card() -> void:
	_card = Control.new()
	_card.name = "Card"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.position = Vector2.ZERO
	_card.size = Vector2(640.0, 360.0)
	_card.visible = false
	add_child(_card)
	_card_portrait_frame = TextureRect.new()
	_card_portrait_frame.name = "PortraitFrame"
	_card_portrait_frame.texture = load("res://assets/ui/portrait_frame.png") as Texture2D
	_card_portrait_frame.position = Vector2(52.0, 118.0)
	_card_portrait_frame.size = Vector2(108.0, 108.0)
	_card_portrait_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_portrait_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_card_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_portrait_frame)
	_card_portrait = TextureRect.new()
	_card_portrait.name = "Portrait"
	_card_portrait.position = Vector2(58.0, 124.0)
	_card_portrait.size = Vector2(96.0, 96.0)
	_card_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_card_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_card_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_portrait)
	_card_glyph = Label.new()
	_card_glyph.name = "Glyph"
	_card_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_glyph.position = Vector2(172.0, 102.0)
	_card_glyph.size = Vector2(148.0, 126.0)
	_card_glyph.pivot_offset = Vector2(74.0, 63.0)
	_card_glyph.add_theme_font_override("font", load(BRUSH_FONT) as Font)
	_card_glyph.add_theme_font_size_override("font_size", 92)
	_card_glyph.add_theme_color_override("font_color", Color("#f7ead1"))
	_card_glyph.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_card_glyph.add_theme_constant_override("outline_size", 8)
	_card_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_glyph)
	_card_title = Label.new()
	_card_title.name = "Title"
	_card_title.position = Vector2(326.0, 122.0)
	_card_title.size = Vector2(292.0, 34.0)
	_card_title.add_theme_font_override("font", load(SERIF_FONT) as Font)
	_card_title.add_theme_font_size_override("font_size", 24)
	_card_title.add_theme_color_override("font_color", GOLD_HIGH)
	_card_title.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_card_title.add_theme_constant_override("outline_size", 3)
	_card_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_title)
	_card_subtitle = Label.new()
	_card_subtitle.name = "Subtitle"
	_card_subtitle.position = Vector2(326.0, 160.0)
	_card_subtitle.size = Vector2(292.0, 48.0)
	_card_subtitle.add_theme_font_size_override("font_size", 12)
	_card_subtitle.add_theme_color_override("font_color", PAPER)
	_card_subtitle.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_card_subtitle.add_theme_constant_override("outline_size", 2)
	_card_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_subtitle)


func _layout_card(options: Dictionary) -> void:
	var portrait_path := String(options.get("portrait", ""))
	var has_portrait := not portrait_path.is_empty()
	_card_portrait_frame.visible = has_portrait
	_card_portrait.visible = has_portrait
	if has_portrait:
		_card_portrait.texture = load(portrait_path) as Texture2D
		_card_glyph.position = Vector2(172.0, 102.0)
		_card_title.position = Vector2(326.0, 122.0)
		_card_subtitle.position = Vector2(326.0, 160.0)
		_card_title.size = Vector2(292.0, 34.0)
		_card_subtitle.size = Vector2(292.0, 48.0)
	else:
		_card_glyph.position = Vector2(96.0, 102.0)
		_card_title.position = Vector2(250.0, 122.0)
		_card_subtitle.position = Vector2(250.0, 160.0)
		_card_title.size = Vector2(340.0, 34.0)
		_card_subtitle.size = Vector2(340.0, 48.0)


func set_card(title: String, subtitle: String, options: Dictionary = {}) -> void:
	_card_title.text = title
	_card_subtitle.text = subtitle
	var glyph := String(options.get("glyph", "武"))
	_card_glyph.text = glyph if not glyph.is_empty() else "武"
	var accent: Color = options.get("accent", GOLD)
	_card_title.add_theme_color_override("font_color", GOLD_HIGH.lerp(accent, 0.2))
	_layout_card(options)


func _set_progress(value: float) -> void:
	if _shader != null:
		_shader.set_shader_parameter("progress", clampf(value, 0.0, 1.0))


func _apply_style(style: int, options: Dictionary = {}) -> void:
	if _shader == null:
		return
	_shader.set_shader_parameter("mode", style)
	_shader.set_shader_parameter("progress", 0.0)
	_shader.set_shader_parameter("flash", 0.0)
	_shader.set_shader_parameter("pulse", 0.0)
	_shader.set_shader_parameter("ink", options.get("ink", INK))
	_shader.set_shader_parameter("accent", options.get("accent", GOLD))
	_shader.set_shader_parameter("highlight", options.get("highlight", GOLD_HIGH))
	_shader.set_shader_parameter("center", options.get("center", Vector2(0.5, 0.5)))


func _kill_style_tween() -> void:
	if _style_tween != null and _style_tween.is_valid():
		_style_tween.kill()
	_style_tween = null


## Screen Wipe: a brush-grain gradient sweep. Swaps at full cover.
func wipe(mid: Callable, duration: float = 0.22, tone: Color = INK) -> void:
	if not transitions_enabled():
		if mid.is_valid():
			mid.call()
		return
	if _busy:
		return
	_busy = true
	_kill_style_tween()
	_apply_style(STYLE_WIPE, {"ink": tone})
	_card.visible = false
	Sfx.play("whoosh", -18.0)
	_style_tween = create_tween()
	_style_tween.tween_method(_set_progress, 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_style_tween.tween_callback(func() -> void:
		if mid.is_valid():
			mid.call())
	_style_tween.tween_method(_set_progress, 1.0, 0.0, duration * 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_style_tween.tween_callback(func() -> void:
		_busy = false
		transition_finished.emit())


## Battle Swirl: spiral screen warp, radial speed lines and a cover flash.
func battle_swirl(mid: Callable, duration: float = 0.34) -> void:
	if not transitions_enabled():
		if mid.is_valid():
			mid.call()
		return
	if _busy:
		return
	_busy = true
	_kill_style_tween()
	_apply_style(STYLE_SWIRL, {"accent": CINNABAR, "highlight": GOLD_HIGH,
		"flash_color": Color("#ffe8b0")})
	_card.visible = false
	Sfx.play("whoosh", -10.0, 0.8)
	_style_tween = create_tween()
	_style_tween.tween_method(_set_progress, 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_style_tween.tween_callback(func() -> void:
		_shader.set_shader_parameter("flash_color", Color("#ffe8b0"))
		_shader.set_shader_parameter("flash", 0.65)
		if mid.is_valid():
			mid.call())
	_style_tween.tween_method(func(value: float) -> void:
		_shader.set_shader_parameter("flash", value), 0.65, 0.0, duration * 0.8)
	_style_tween.parallel().tween_method(_set_progress, 1.0, 0.0, duration * 1.25) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_style_tween.tween_callback(func() -> void:
		_busy = false
		transition_finished.emit())


## Iris In/Out: the screen closes to the emblem point and opens on the new scene.
func iris(mid: Callable, center: Vector2 = Vector2(0.5, 0.5), duration: float = 0.3) -> void:
	if not transitions_enabled():
		if mid.is_valid():
			mid.call()
		return
	if _busy:
		return
	_busy = true
	_kill_style_tween()
	_apply_style(STYLE_IRIS, {"center": center})
	_card.visible = false
	Sfx.play("whoosh", -16.0, 1.15)
	_style_tween = create_tween()
	_style_tween.tween_method(_set_progress, 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_style_tween.tween_callback(func() -> void:
		if mid.is_valid():
			mid.call())
	_style_tween.tween_method(_set_progress, 1.0, 0.0, duration * 1.2) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_style_tween.tween_callback(func() -> void:
		_busy = false
		transition_finished.emit())


## Stinger Transition: diagonal bands sweep over the screen, hold the card,
## run mid at full cover, then sweep away and call done.
func stinger(title: String, subtitle: String, mid: Callable = Callable(),
		done: Callable = Callable(), options: Dictionary = {}) -> void:
	if not transitions_enabled():
		if mid.is_valid():
			mid.call()
		if done.is_valid():
			done.call()
		return
	if _busy:
		return
	_busy = true
	_kill_style_tween()
	_apply_style(STYLE_STINGER, options)
	set_card(title, subtitle, options)
	_card.visible = false
	_card.modulate.a = 0.0
	_card.scale = Vector2(1.04, 1.04)
	_card.pivot_offset = size * 0.5 if size.x > 0.0 else Vector2(320.0, 180.0)
	Sfx.play("whoosh", -12.0)
	var cover_time := float(options.get("cover_time", 0.2))
	var hold_time := float(options.get("hold_time", 0.38))
	var out_time := float(options.get("out_time", 0.22))
	_style_tween = create_tween()
	_style_tween.tween_method(_set_progress, 0.0, 1.0, cover_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await _style_tween.finished
	if not is_inside_tree():
		return
	if mid.is_valid():
		var result: Variant = mid.call()
		if result is Dictionary:
			set_card(String(result.get("title", title)),
				String(result.get("subtitle", subtitle)), options)
	_card.visible = true
	var card_in := create_tween().set_parallel(true)
	card_in.tween_property(_card, "modulate:a", 1.0, 0.1)
	card_in.tween_property(_card, "scale", Vector2.ONE, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(hold_time).timeout
	if not is_inside_tree():
		return
	var out_tween := create_tween().set_parallel(true)
	out_tween.tween_method(_set_progress, 1.0, 0.0, out_time) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	out_tween.tween_property(_card, "modulate:a", 0.0, out_time * 0.7)
	await out_tween.finished
	if not is_inside_tree():
		return
	_card.visible = false
	_busy = false
	if done.is_valid():
		done.call()
	transition_finished.emit()


## Eyecatch: a brief full-screen title card used for chapter beats, outcomes
## and significant results.
func eyecatch(title: String, subtitle: String, mid: Callable = Callable(),
		done: Callable = Callable(), options: Dictionary = {}) -> void:
	var merged := options.duplicate()
	merged["cover_time"] = float(options.get("cover_time", 0.14))
	merged["hold_time"] = float(options.get("hold_time", 0.42))
	merged["out_time"] = float(options.get("out_time", 0.2))
	if not transitions_enabled():
		if mid.is_valid():
			mid.call()
		if done.is_valid():
			done.call()
		return
	if _busy:
		return
	_busy = true
	_kill_style_tween()
	_apply_style(STYLE_EYECATCH, merged)
	set_card(title, subtitle, merged)
	_card.visible = false
	_card.modulate.a = 0.0
	_card.scale = Vector2(1.06, 1.06)
	_card.pivot_offset = size * 0.5 if size.x > 0.0 else Vector2(320.0, 180.0)
	Sfx.play("chime", -15.0, 1.1)
	var cover_time := float(merged["cover_time"])
	var hold_time := float(merged["hold_time"])
	var out_time := float(merged["out_time"])
	_style_tween = create_tween()
	_style_tween.tween_method(_set_progress, 0.0, 1.0, cover_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await _style_tween.finished
	if not is_inside_tree():
		return
	if mid.is_valid():
		var result: Variant = mid.call()
		if result is Dictionary:
			set_card(String(result.get("title", title)),
				String(result.get("subtitle", subtitle)), merged)
	_card.visible = true
	var card_in := create_tween().set_parallel(true)
	card_in.tween_property(_card, "modulate:a", 1.0, 0.08)
	card_in.tween_property(_card, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(hold_time).timeout
	if not is_inside_tree():
		return
	var out_tween := create_tween().set_parallel(true)
	out_tween.tween_method(_set_progress, 1.0, 0.0, out_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	out_tween.tween_property(_card, "modulate:a", 0.0, out_time * 0.75)
	await out_tween.finished
	if not is_inside_tree():
		return
	_card.visible = false
	_busy = false
	if done.is_valid():
		done.call()
	transition_finished.emit()


func flash(color: Color = Color("#f2b45c"), strength: float = 1.0,
		duration: float = 0.25) -> void:
	if not transitions_enabled() or _shader == null:
		return
	var peak := clampf(strength, 0.0, 1.0)
	_shader.set_shader_parameter("flash_color", color)
	_shader.set_shader_parameter("flash", peak)
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void:
		_shader.set_shader_parameter("flash", value), peak, 0.0, duration)


## Red edge pulse for damage: the border flares and fades, centre stays clear.
func pulse(color: Color = Color("#b23a34")) -> void:
	if not transitions_enabled() or _shader == null:
		return
	_shader.set_shader_parameter("pulse_color", color)
	_shader.set_shader_parameter("pulse", 1.0)
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void:
		_shader.set_shader_parameter("pulse", value), 1.0, 0.0, 0.45)
