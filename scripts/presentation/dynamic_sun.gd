class_name DynamicSun
extends DirectionalLight2D

## Outdoor key light that sweeps a few degrees over time and casts real 2D
## shadows through the map's LightOccluder2D silhouettes. The slow swing moves
## tree, prop and actor shadows across the ground while staying in the warm
## direction of the map's painted sun.

@export var base_angle_deg: float = 32.0
@export var swing_degrees: float = 7.0
@export var swing_speed: float = 0.12
@export var pulse: float = 0.07
@export var base_energy: float = 0.48

var _clock: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	_phase = float(get_instance_id() % 71) * 0.31
	base_energy = energy
	rotation = deg_to_rad(base_angle_deg)


func _process(delta: float) -> void:
	_clock += delta
	var swing := sin(_clock * swing_speed + _phase) \
		+ 0.25 * sin(_clock * swing_speed * 2.3 + _phase * 1.4)
	rotation = deg_to_rad(base_angle_deg + swing * swing_degrees)
	energy = base_energy * (1.0 + sin(_clock * swing_speed * 1.7 + _phase) * pulse)
