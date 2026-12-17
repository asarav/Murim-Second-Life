class_name QuestBanner
extends Label

var _tween: Tween
var _home_y: float = 80.0

func _ready() -> void:
	modulate.a = 0.0
	z_index = 20
	_home_y = position.y

func announce(text: String, tone: Color = Color("#f2b45c")) -> void:
	self.text = text
	add_theme_color_override("font_color", tone)
	add_theme_font_size_override("font_size", 17)
	if _tween != null and _tween.is_valid():
		_tween.kill()
	# Slide in inside the scene's banner lane, never over the play field.
	position.y = _home_y - 10.0
	modulate.a = 0.0
	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, 0.25)
	_tween.tween_property(self, "position:y", _home_y, 0.35)
	_tween.chain().tween_interval(1.6)
	_tween.chain().tween_property(self, "modulate:a", 0.0, 0.4)
	Sfx.play("chime")
