class_name VillageBackdrop
extends Node2D

## Four parallax planes: far sky (0.1), mid ridge (0.35), haze band (0.6) and
## the near foliage layer (0.9, drawn by `ForegroundDepth`).
## Each plane also drifts vertically by a small depth value, smallest for the
## sky. The drift is a few pixels over the whole camera range, so no plane
## ever slides off the screen and shows a blank band.
const LAYERS := [
	{"texture": "sky", "y": -50.0, "z": -34, "factor": 0.1, "depth": 0.015},
	{"texture": "hills", "y": 250.0, "z": -33, "factor": 0.35, "depth": 0.04},
	{"texture": "mist", "y": 200.0, "z": -32, "factor": 0.6, "depth": 0.07},
]

var _sprites: Array[Sprite2D] = []
var _factors: Array[float] = []
var _depths: Array[float] = []
var _layer_y: Array[float] = []
var sky_texture: Texture2D = null
## World y where the ground plate starts. When set, the ridge and mist planes
## sit just above that horizon instead of the village's 288 px line.
var horizon: float = 0.0

func _ready() -> void:
	for layer in LAYERS:
		var sprite := Sprite2D.new()
		sprite.name = String(layer["texture"]).capitalize()
		if String(layer["texture"]) == "sky" and sky_texture != null:
			sprite.texture = sky_texture
		else:
			sprite.texture = load("res://assets/backdrops/%s.png" % layer["texture"])
		sprite.centered = false
		var layer_y := float(layer["y"])
		if horizon > 0.0 and String(layer["texture"]) != "sky":
			layer_y = horizon + (layer_y - 288.0)
		sprite.position = Vector2(-320.0, layer_y)
		sprite.z_index = int(layer["z"])
		add_child(sprite)
		_sprites.append(sprite)
		_factors.append(float(layer["factor"]))
		_depths.append(float(layer["depth"]))
		_layer_y.append(layer_y)

func layer_count() -> int:
	return _sprites.size()

func scroll_factors() -> Array[float]:
	return _factors.duplicate()

func vertical_depths() -> Array[float]:
	return _depths.duplicate()

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	for index in range(_sprites.size()):
		var sprite := _sprites[index]
		sprite.position.x = -320.0 + (1.0 - _factors[index]) * camera.global_position.x
		sprite.position.y = _layer_y[index] \
			+ (camera.global_position.y - 180.0) * _depths[index]
