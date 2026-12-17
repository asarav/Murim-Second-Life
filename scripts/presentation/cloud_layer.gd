class_name CloudLayer
extends Node2D

## Drifting AI cloud band. Each cloud keeps one fixed drawn window of the
## clouds sheet (no morphing), drifts across the sky at its own speed and depth,
## bobs gently on the shared wind clock and wraps off-screen.
##
## The band is camera-anchored with light horizontal parallax, so its clouds
## always sit in the sky lane above the village horizon: below the HUD in the
## normal play view, in front of the painted backdrop planes and behind the
## ground plate, props and actors. `z_index` keeps that layering.
const SHEET := "res://assets/backdrops/clouds.png"
const FRAME_W := 320.0
const FRAME_H := 96.0
const VIEW_SIZE := Vector2(640.0, 360.0)
const SPAN := 900.0
const DRIFT := 2.6
const PARALLAX := 0.25
## `y` is the sprite top in view pixels, chosen so each drawn cloud crown sits
## in the sky band just below the HUD in the normal village view.
const CLOUDS := [
	{"frame": 0, "x": 70.0, "y": 6.0, "speed": 1.0, "alpha": 0.55, "phase": 0.0},
	{"frame": 1, "x": 330.0, "y": 14.0, "speed": 0.8, "alpha": 0.5, "phase": 1.7},
	{"frame": 2, "x": 600.0, "y": 2.0, "speed": 0.65, "alpha": 0.45, "phase": 3.1},
]

var _clouds: Array[Sprite2D] = []
var _travel := 0.0


func _ready() -> void:
	# In front of the backdrop planes (-34..-32) and behind the ground plate
	# (-10) and the village props, so clouds show in the sky lane only.
	z_index = -31
	var texture := load(SHEET) as Texture2D
	for index in range(CLOUDS.size()):
		var spec: Dictionary = CLOUDS[index]
		var cloud := Sprite2D.new()
		cloud.texture = texture
		cloud.centered = false
		cloud.region_enabled = true
		cloud.region_rect = Rect2(int(spec["frame"]) * FRAME_W, 0.0, FRAME_W, FRAME_H)
		cloud.modulate = Color(1.05, 1.05, 1.05, float(spec["alpha"]))
		add_child(cloud)
		_clouds.append(cloud)
	_layout(_travel)


func _process(delta: float) -> void:
	Wind.advance(delta)
	_travel += delta
	_layout(_travel)


func _layout(travel: float) -> void:
	var top_left := Vector2.ZERO
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		top_left = camera.get_screen_center_position() - VIEW_SIZE * 0.5
	for index in range(_clouds.size()):
		var spec: Dictionary = CLOUDS[index]
		var cloud := _clouds[index]
		var push := 0.6 + 0.4 * Wind.gust_at(float(spec["phase"]))
		var drift := travel * DRIFT * float(spec["speed"]) * push
		var screen_x := fposmod(float(spec["x"]) + drift
			- top_left.x * (1.0 - PARALLAX), SPAN)
		cloud.position = Vector2(
			top_left.x + screen_x - FRAME_W * 0.5,
			top_left.y + float(spec["y"])
				+ sin(travel * 0.6 + float(spec["phase"])) * 1.5
		)
