class_name MurimTheme
extends RefCounted

const WINDOW := "res://assets/ui/window.png"
const BUTTON := "res://assets/ui/button_%s.png"
const FONT := "res://assets/fonts/PixelifySans.ttf"

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 16
	var pixel_font := _pixel_font()
	if pixel_font != null:
		theme.default_font = pixel_font
	else:
		push_warning("Pixel font is missing; using the engine font.")
	var ink := Color("#222c38")
	var paper := Color("#f5ead2")
	var cinnabar := Color("#82211f")
	theme.set_color("font_color", "Label", ink)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	theme.set_constant("shadow_offset_x", "Label", 0)
	theme.set_constant("shadow_offset_y", "Label", 0)
	theme.set_color("font_color", "Button", ink)
	theme.set_color("font_hover_color", "Button", cinnabar)
	theme.set_color("font_pressed_color", "Button", Color("#161d26"))
	theme.set_color("font_disabled_color", "Button", Color("#7b6a52"))
	theme.set_color("font_color", "RichTextLabel", ink)

	var panel := StyleBoxTexture.new()
	panel.texture = load(WINDOW)
	panel.set_texture_margin_all(12)
	panel.content_margin_left = 4.0
	panel.content_margin_top = 4.0
	panel.content_margin_right = 4.0
	panel.content_margin_bottom = 4.0
	theme.set_stylebox("panel", "Panel", panel)
	theme.set_stylebox("panel", "PanelContainer", panel)

	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxTexture.new()
		style.texture = load(BUTTON % state)
		style.set_texture_margin_all(6)
		style.content_margin_left = 10.0
		style.content_margin_right = 10.0
		style.content_margin_top = 4.0
		style.content_margin_bottom = 4.0
		theme.set_stylebox(state, "Button", style)
	theme.set_stylebox("focus", "Button", theme.get_stylebox("hover", "Button"))

	var line_edit := StyleBoxTexture.new()
	line_edit.texture = load(WINDOW)
	line_edit.set_texture_margin_all(12)
	theme.set_stylebox("normal", "LineEdit", line_edit)
	theme.set_color("font_color", "LineEdit", ink)
	return theme

static func _pixel_font() -> Font:
	if not ResourceLoader.exists(FONT):
		return null
	var font := load(FONT) as FontFile
	if font == null:
		return null
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.hinting = TextServer.HINTING_NONE
	return font
