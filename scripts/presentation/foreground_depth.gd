class_name ForegroundDepth
extends TextureRect

## Near foliage: the fastest plane, drawn above the world and below the HUD.
const SCROLL_FACTOR: float = 0.9
const VERTICAL_FACTOR: float = 0.10
const BASE_OFFSET: float = -320.0

@export var camera_path: NodePath
var _camera: Camera2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera = get_node_or_null(camera_path) as Camera2D

func _process(_delta: float) -> void:
	if _camera == null:
		return
	position.x = BASE_OFFSET - (_camera.global_position.x - 320.0) * SCROLL_FACTOR
	position.y = (_camera.global_position.y - 180.0) * VERTICAL_FACTOR \
		+ sin(Time.get_ticks_msec() / 2400.0) * 1.5
