class_name MurimTheme
extends RefCounted

const WINDOW := "res://assets/ui/window.png"
const CONSOLE_PANEL := "res://assets/ui/console_panel.png"
const BUTTON := "res://assets/ui/button_%s.png"
const FONT := "res://assets/fonts/PixelifySans.ttf"
const SERIF := "res://assets/fonts/ZCOOLXiaoWei-Subset.ttf"

const INK := Color("#0b0f14")
const INK_SOFT := Color("#161d26")
const INK_EDGE := Color("#2a3542")
const PAPER := Color("#f3e6cb")
const PAPER_HIGH := Color("#fff4d8")
const GOLD := Color("#d9a33c")
const GOLD_HIGH := Color("#ffd68f")
const CINNABAR := Color("#b23a34")
const MUTED := Color("#8d8a7e")


static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	var pixel_font := _pixel_font()
	var serif := _serif_font()
	if pixel_font != null:
		if serif != null:
			pixel_font.fallbacks = [serif]
		theme.default_font = pixel_font
	else:
		push_warning("Pixel font is missing; using the engine font.")
	if serif != null:
		theme.set_font("font", "HeaderLabel", serif)
		theme.set_type_variation("HeaderLabel", "Label")

	# Labels sit over the dark glass panels, so the default text is warm paper.
	theme.set_color("font_color", "Label", PAPER)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	theme.set_constant("shadow_offset_x", "Label", 0)
	theme.set_constant("shadow_offset_y", "Label", 0)
	theme.set_color("font_color", "RichTextLabel", PAPER)
	theme.set_color("default_color", "RichTextLabel", PAPER)

	theme.set_color("font_color", "Button", PAPER)
	theme.set_color("font_hover_color", "Button", GOLD_HIGH)
	theme.set_color("font_focus_color", "Button", GOLD_HIGH)
	theme.set_color("font_pressed_color", "Button", PAPER_HIGH)
	theme.set_color("font_hover_pressed_color", "Button", PAPER_HIGH)
	theme.set_color("font_disabled_color", "Button", MUTED)
	theme.set_color("font_outline_color", "Button", Color(0, 0, 0, 0))
	theme.set_constant("outline_size", "Button", 0)
	theme.set_font_size("font_size", "Button", 14)

	var panel := _texture_style(WINDOW, 16, 14, 11, 14, 11)
	theme.set_stylebox("panel", "Panel", panel)
	theme.set_stylebox("panel", "PanelContainer", panel)

	theme.set_stylebox("normal", "Button", _texture_style(
		BUTTON % "normal", 9, 12, 4, 12, 4))
	theme.set_stylebox("hover", "Button", _texture_style(
		BUTTON % "hover", 9, 12, 4, 12, 4))
	theme.set_stylebox("pressed", "Button", _texture_style(
		BUTTON % "pressed", 9, 12, 4, 12, 4))
	theme.set_stylebox("disabled", "Button", _texture_style(
		BUTTON % "disabled", 9, 12, 4, 12, 4))
	theme.set_stylebox("focus", "Button", _texture_style(
		BUTTON % "focus", 9, 15, 4, 12, 4))

	var line_edit := _texture_style(CONSOLE_PANEL, 8, 8, 5, 8, 5)
	theme.set_stylebox("normal", "LineEdit", line_edit)
	theme.set_color("font_color", "LineEdit", PAPER)
	theme.set_color("caret_color", "LineEdit", GOLD_HIGH)
	return theme


## Texture-backed nine-slice stylebox with optional content margins.
static func _texture_style(path: String, margin: int, left: float = 12.0,
		top: float = 4.0, right: float = 12.0, bottom: float = 4.0) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = load(path) as Texture2D
	style.set_texture_margin_all(float(margin))
	style.content_margin_left = left
	style.content_margin_top = top
	style.content_margin_right = right
	style.content_margin_bottom = bottom
	return style


static func console_style() -> StyleBoxTexture:
	return _texture_style(CONSOLE_PANEL, 8, 0.0, 4.0, 0.0, 4.0)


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


static func _serif_font() -> Font:
	if not ResourceLoader.exists(SERIF):
		return null
	return load(SERIF) as Font
