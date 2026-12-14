class_name LightFlicker
extends PointLight2D

@export var base_energy: float = 1.0
@export var speed: float = 2.2
var _phase: float = 0.0
var _clock: float = 0.0

func _ready() -> void:
	_phase = float(get_instance_id() % 97) * 0.37
	base_energy = energy

func _process(delta: float) -> void:
	_clock += delta
	var warm := sin(_clock * speed + _phase) * 0.05
	var quick := sin(_clock * 7.3 + _phase * 2.0) * 0.025
	energy = base_energy * (1.0 + warm + quick)
