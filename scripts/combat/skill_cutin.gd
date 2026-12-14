class_name SkillCutin
extends Control

## Street-Fighter style skill cut-in: two ink bands slide in, a brush-written
## technique name slams into place, everything fades, then the move plays.
## Characters come from the vendored OFL brush subset, never from an image.

signal finished

const BRUSH_FONT := "res://assets/fonts/MaShanZheng-Subset.ttf"
const BAND_H := 84.0

var running := false

var _top: ColorRect
var _bottom: ColorRect
var _glyph: Label
var _latin: Label
var _flash: ColorRect


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_top = _band(-BAND_H)
	_bottom = _band(268.0)
	_flash = ColorRect.new()
	_flash.color = Color(1.0, 0.93, 0.78, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_glyph = Label.new()
	_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_glyph.position = Vector2(0.0, 96.0)
	_glyph.size = Vector2(640.0, 136.0)
	_glyph.pivot_offset = Vector2(320.0, 68.0)
	_glyph.add_theme_font_override("font", load(BRUSH_FONT) as Font)
	_glyph.add_theme_font_size_override("font_size", 96)
	_glyph.add_theme_color_override("font_color", Color("#f7ead1"))
	_glyph.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_glyph.add_theme_constant_override("outline_size", 8)
	_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glyph)
	_latin = Label.new()
	_latin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_latin.position = Vector2(0.0, 236.0)
	_latin.size = Vector2(640.0, 24.0)
	_latin.add_theme_font_size_override("font_size", 14)
	_latin.add_theme_color_override("font_color", Color("#e2c58d"))
	_latin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_latin)


func _band(y: float) -> ColorRect:
	var band := ColorRect.new()
	band.color = Color(0.06, 0.045, 0.05, 0.94)
	band.position = Vector2(0.0, y)
	band.size = Vector2(640.0, BAND_H)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(band)
	return band


## Plays the cut-in and returns when it has finished.
func play(brush: String, latin: String) -> void:
	if running:
		return
	running = true
	visible = true
	modulate.a = 1.0
	_glyph.text = brush if not brush.is_empty() else "武"
	_latin.text = latin
	_glyph.scale = Vector2(1.45, 1.45)
	_glyph.modulate.a = 0.0
	_latin.modulate.a = 0.0
	_top.position.y = -BAND_H
	_bottom.position.y = 360.0
	var slide := create_tween().set_parallel(true)
	slide.tween_property(_top, "position:y", 58.0, 0.14)
	slide.tween_property(_bottom, "position:y", 264.0, 0.14)
	slide.tween_property(_glyph, "modulate:a", 1.0, 0.12)
	slide.tween_property(_glyph, "scale", Vector2.ONE, 0.24) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_property(_latin, "modulate:a", 1.0, 0.2)
	_flash.color.a = 0.55
	var dim := create_tween()
	dim.tween_property(_flash, "color:a", 0.0, 0.22)
	await get_tree().create_timer(0.62).timeout
	var out := create_tween()
	out.tween_property(self, "modulate:a", 0.0, 0.16)
	await out.finished
	visible = false
	running = false
	finished.emit()
