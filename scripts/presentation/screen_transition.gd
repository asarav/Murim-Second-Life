class_name ScreenTransition
extends ColorRect

var _busy: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/presentation/ink_wipe.gdshader")
	material.set_shader_parameter("progress", 0.0)
	self.material = material

func wipe(mid: Callable, duration: float = 0.22) -> void:
	if _busy:
		mid.call()
		return
	_busy = true
	var shader := material as ShaderMaterial
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void:
		shader.set_shader_parameter("progress", value), 0.0, 1.0, duration)
	tween.tween_callback(mid)
	tween.tween_method(func(value: float) -> void:
		shader.set_shader_parameter("progress", value), 1.0, 0.0, duration * 1.4)
	tween.tween_callback(func() -> void: _busy = false)

func flash(color: Color = Color("#f2b45c")) -> void:
	var shader := material as ShaderMaterial
	shader.set_shader_parameter("flash_color", color)
	shader.set_shader_parameter("flash", 1.0)
	var tween := create_tween()
	tween.tween_method(func(value: float) -> void:
		shader.set_shader_parameter("flash", value), 1.0, 0.0, 0.25)
