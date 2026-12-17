class_name LightFlicker
extends PointLight2D

@export var base_energy: float = 1.0
@export var speed: float = 2.2
## A tiny sway of the light source itself. With cast shadows on, this makes the
## edges of nearby shadows breathe with the flame.
@export var drift: float = 1.1
var _phase: float = 0.0
var _clock: float = 0.0
var _base_position := Vector2.ZERO

func _ready() -> void:
	_phase = float(get_instance_id() % 97) * 0.37
	base_energy = energy
	_base_position = position

func _process(delta: float) -> void:
	_clock += delta
	var warm := sin(_clock * speed + _phase) * 0.09
	var quick := sin(_clock * 7.3 + _phase * 2.0) * 0.05
	energy = base_energy * (1.0 + warm + quick)
	position = _base_position + Vector2(sin(_clock * 1.7 + _phase),
		cos(_clock * 1.3 + _phase * 1.7)) * drift
