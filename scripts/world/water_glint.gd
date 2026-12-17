class_name WaterGlint
extends Node2D

## Occasional sparkle glints on the pond surface, built from the drawn sparkle
## effect sheet. Glints sit just above the water and below the actors.

const SHEET := "res://assets/fx/sparkle.png"

@export var extents := Vector2(60.0, 30.0)
@export var min_delay := 0.5
@export var max_delay := 1.5

var _timer: float = 0.35
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = -6
	_rng.seed = int(absf(position.x) * 31.0 + absf(position.y) * 17.0) & 0x7fffffff


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = _rng.randf_range(min_delay, max_delay)
	_spawn()


func _spawn() -> void:
	var sparkle := Sprite2D.new()
	sparkle.texture = load(SHEET) as Texture2D
	sparkle.hframes = 4
	sparkle.position = Vector2(_rng.randf_range(-extents.x, extents.x),
		_rng.randf_range(-extents.y, extents.y) * 0.6)
	sparkle.scale = Vector2.ONE * _rng.randf_range(0.7, 1.1)
	sparkle.modulate = Color(1.4, 1.35, 1.15, 0.9)
	var one_shot: GDScript = preload("res://scripts/presentation/one_shot_fx.gd")
	sparkle.set_script(one_shot)
	sparkle.set("fps", 8.0)
	add_child(sparkle)
