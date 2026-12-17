class_name SkillCutin
extends Control

## Shared Cut-In: angled full-screen bands, a rim-lit portrait, slash lines and
## a brush-written technique name slam into place before the move plays.
## Works for both battle techniques and other dramatic interrupts. Headless
## runs skip the animation and emit `finished` at once so tests stay instant.

signal finished

const BRUSH_FONT := "res://assets/fonts/MaShanZheng-Subset.ttf"
const SERIF_FONT := "res://assets/fonts/ZCOOLXiaoWei-Subset.ttf"
const INK := Color(0.05, 0.04, 0.055)
const GOLD_HIGH := Color("#ffd68f")
const PAPER := Color("#f7ead1")

var running := false

var _backdrop: CutinBackdrop
var _portrait_frame: TextureRect
var _portrait: TextureRect
var _glyph: Label
var _latin: Label
var _flash: ColorRect


class CutinBackdrop extends Control:
	var reveal: float = 0.0
	var tone: Color = Color("#d9a33c")

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var top_slide := (1.0 - reveal) * -w
		var bottom_slide := (1.0 - reveal) * w
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.035, 0.05, 0.3 * reveal))
		# Top angled ink band.
		draw_colored_polygon(PackedVector2Array([
			Vector2(top_slide - 40.0, -80.0), Vector2(top_slide + w * 0.86, -80.0),
			Vector2(top_slide + w * 0.78, 158.0), Vector2(top_slide - 40.0, 158.0),
		]), Color(INK.r, INK.g, INK.b, 0.95))
		draw_line(Vector2(top_slide - 40.0, 158.0),
			Vector2(top_slide + w * 0.78, 158.0), Color(GOLD_HIGH.r, GOLD_HIGH.g, GOLD_HIGH.b, 0.95), 3.0)
		# Bottom angled band sweeping the other way.
		draw_colored_polygon(PackedVector2Array([
			Vector2(bottom_slide - w * 0.64, 206.0), Vector2(bottom_slide + 60.0, 206.0),
			Vector2(bottom_slide + 60.0, h + 80.0), Vector2(bottom_slide - w * 0.5, h + 80.0),
		]), Color(INK.r, INK.g, INK.b, 0.95))
		draw_line(Vector2(bottom_slide - w * 0.64, 206.0),
			Vector2(bottom_slide + 60.0, 206.0), Color(tone.r, tone.g, tone.b, 0.9), 2.0)
		# Cinnabar slash wedge behind the portrait.
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.34, 44.0), Vector2(w * 0.62, 44.0),
			Vector2(w * 0.46, 208.0), Vector2(w * 0.18, 208.0),
		]), Color(tone.r, tone.g, tone.b, 0.34 * reveal))
		# Speed lines.
		for index in range(10):
			var y := 22.0 + index * 33.0
			var alpha := (0.22 if index % 3 != 0 else 0.4) * reveal
			var start_x := -60.0 + top_slide * 0.35
			draw_line(Vector2(start_x, y), Vector2(w * 0.58 + start_x, y - 78.0),
				Color(1.0, 0.84, 0.56, alpha), 2.0 if index % 3 == 0 else 1.0)
		# Portrait halo.
		draw_circle(Vector2(134.0, 184.0), 86.0, Color(tone.r, tone.g, tone.b, 0.22 * reveal))
		draw_arc(Vector2(134.0, 184.0), 76.0, -1.3, 0.9, 32,
			Color(GOLD_HIGH.r, GOLD_HIGH.g, GOLD_HIGH.b, 0.7 * reveal), 3.0)


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(640.0, 360.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_backdrop = CutinBackdrop.new()
	_backdrop.position = Vector2.ZERO
	_backdrop.size = Vector2(640.0, 360.0)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.93, 0.78, 0.0)
	_flash.position = Vector2.ZERO
	_flash.size = Vector2(640.0, 360.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_portrait_frame = TextureRect.new()
	_portrait_frame.name = "PortraitFrame"
	_portrait_frame.texture = load("res://assets/ui/portrait_frame.png") as Texture2D
	_portrait_frame.position = Vector2(64.0, 96.0)
	_portrait_frame.size = Vector2(144.0, 144.0)
	_portrait_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_frame.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait_frame)
	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.position = Vector2(72.0, 104.0)
	_portrait.size = Vector2(128.0, 128.0)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)
	_glyph = Label.new()
	_glyph.name = "Glyph"
	_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_glyph.position = Vector2(220.0, 72.0)
	_glyph.size = Vector2(380.0, 140.0)
	_glyph.pivot_offset = Vector2(190.0, 70.0)
	_glyph.add_theme_font_override("font", load(BRUSH_FONT) as Font)
	_glyph.add_theme_font_size_override("font_size", 104)
	_glyph.add_theme_color_override("font_color", PAPER)
	_glyph.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_glyph.add_theme_constant_override("outline_size", 10)
	_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glyph)
	_latin = Label.new()
	_latin.name = "Latin"
	_latin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_latin.position = Vector2(220.0, 220.0)
	_latin.size = Vector2(380.0, 28.0)
	_latin.add_theme_font_override("font", load(SERIF_FONT) as Font)
	_latin.add_theme_font_size_override("font_size", 22)
	_latin.add_theme_color_override("font_color", GOLD_HIGH)
	_latin.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_latin.add_theme_constant_override("outline_size", 4)
	_latin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_latin)


## Plays the cut-in and returns when it has finished. The optional dictionary
## accepts {"portrait": path, "accent": Color, "glyph": replacement}.
func play(brush: String, latin: String, options: Dictionary = {}) -> void:
	if running:
		return
	if DisplayServer.get_name() == "headless":
		visible = false
		running = false
		finished.emit()
		return
	running = true
	visible = true
	modulate.a = 1.0
	var accent: Color = options.get("accent", Color("#d9a33c"))
	var portrait_path := String(options.get("portrait", "res://assets/portraits/player.png"))
	_backdrop.tone = accent
	_backdrop.reveal = 0.0
	_portrait.texture = load(portrait_path) as Texture2D
	_portrait_frame.visible = _portrait.texture != null
	_portrait.visible = _portrait.texture != null
	_portrait.modulate = Color(1.0, 0.95, 0.86, 0.0)
	_portrait_frame.modulate = Color(1.0, 0.92, 0.78, 0.0)
	_glyph.text = brush if not brush.is_empty() else String(options.get("glyph", "武"))
	_latin.text = latin
	_glyph.scale = Vector2(1.55, 1.55)
	_glyph.modulate.a = 0.0
	_glyph.add_theme_color_override("font_color", PAPER.lerp(accent, 0.12))
	_latin.modulate.a = 0.0
	_flash.color.a = 0.55
	Sfx.play("whoosh", -10.0, 0.95)
	_backdrop.queue_redraw()
	var slide := create_tween().set_parallel(true)
	slide.tween_property(_glyph, "modulate:a", 1.0, 0.1)
	slide.tween_property(_glyph, "scale", Vector2.ONE, 0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_property(_latin, "modulate:a", 1.0, 0.2)
	slide.tween_property(_portrait, "modulate:a", 1.0, 0.14)
	slide.tween_property(_portrait_frame, "modulate:a", 1.0, 0.14)
	slide.tween_method(func(value: float) -> void:
		_backdrop.reveal = value
		_backdrop.queue_redraw(), 0.0, 1.0, 0.18)
	slide.tween_property(_flash, "color:a", 0.0, 0.24)
	var portrait_in := create_tween()
	_portrait.position = Vector2(54.0, 104.0)
	portrait_in.tween_property(_portrait, "position:x", 72.0, 0.24) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.58).timeout
	if not is_inside_tree():
		return
	var out := create_tween()
	out.tween_property(self, "modulate:a", 0.0, 0.16)
	await out.finished
	if not is_inside_tree():
		return
	visible = false
	running = false
	finished.emit()
