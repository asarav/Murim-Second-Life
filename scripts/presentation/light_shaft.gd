class_name LightShaft
extends Sprite2D

## A drawn sun shaft that sways, breathes and fades with the shared wind clock.
## It keeps its drawn texture and only animates placement, lean and opacity, so
## light beams moving through the scene never look pasted on.

@export var sway_degrees: float = 1.2
@export var drift: float = 3.0
@export var pulse: float = 0.16
@export var speed: float = 0.55

var _clock: float = 0.0
var _phase: float = 0.0
var _base_position := Vector2.ZERO
var _base_scale := Vector2.ONE
var _base_alpha: float = 1.0


func _ready() -> void:
	_phase = float(get_instance_id() % 67) * 0.43
	_base_position = position
	_base_scale = scale
	_base_alpha = modulate.a


func _process(delta: float) -> void:
	Wind.advance(delta)
	_clock += delta
	var gust := 0.65 + 0.35 * Wind.gust_at(_phase)
	rotation = deg_to_rad(sin(_clock * speed + _phase) * sway_degrees * gust)
	position = _base_position + Vector2(sin(_clock * speed * 0.7 + _phase) * drift, 0.0)
	var wave := sin(_clock * speed * 1.3 + _phase)
	scale = _base_scale * Vector2(1.0 + wave * 0.04, 1.0 + wave * 0.03)
	modulate.a = clampf(_base_alpha * (0.84 + 0.16 * sin(_clock * speed * 1.7 + _phase)),
		0.0, 1.0)
