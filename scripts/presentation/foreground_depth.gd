class_name ForegroundDepth
extends TextureRect

## Near foliage: the fastest plane, drawn above the world and below the HUD.
## A tiny shared-wind sway keeps the nearest branches moving with the breeze.
const SCROLL_FACTOR: float = 0.9
const VERTICAL_FACTOR: float = 0.10
const PAN_SCALE: float = 0.08

@export var camera_path: NodePath
var _camera: Camera2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera = get_node_or_null(camera_path) as Camera2D

func _process(delta: float) -> void:
	Wind.advance(delta)
	if _camera == null:
		return
	var sway := sin(Wind.time() * 0.9) * 2.0 * Wind.gust()
	position.x = -(_camera.global_position.x - 320.0) * SCROLL_FACTOR * PAN_SCALE + sway
	position.y = (_camera.global_position.y - 180.0) * VERTICAL_FACTOR \
		+ sin(Wind.time() * 1.3) * 1.5
