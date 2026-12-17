class_name DynamicShadow
extends Sprite2D

## Ground shadow that drifts and stretches with the shared wind clock. Anchors
## keep the soft contact shadow under the actor or prop while its edge sways,
## so shadows read as living light instead of one frozen ellipse.

@export var sway: float = 2.5
@export var stretch: float = 0.07
@export var pulse: float = 0.06
@export var speed: float = 0.9

var _clock: float = 0.0
var _phase: float = 0.0
var _base_position := Vector2.ZERO
var _base_scale := Vector2.ONE
var _base_alpha: float = 1.0
var _follow: Node2D = null
var _follow_offset := Vector2.ZERO


func _ready() -> void:
	_phase = float(get_instance_id() % 89) * 0.37
	_base_position = position
	_base_scale = scale
	_base_alpha = modulate.a


## Optional follow target: the shadow keeps its base under the target and its
## opacity follows the target's alpha, so an intro slide or defeat fade keeps
## the shadow attached and visible only while the sprite is visible.
func follow(target: Node2D, offset: Vector2 = Vector2.ZERO) -> void:
	_follow = target
	_follow_offset = offset
	if is_instance_valid(_follow):
		_base_position = _follow.position + _follow_offset


func _process(delta: float) -> void:
	Wind.advance(delta)
	_clock += delta
	var anchor := _base_position
	var target_alpha := 1.0
	if is_instance_valid(_follow):
		anchor = _follow.position + _follow_offset
		target_alpha = clampf(_follow.modulate.a, 0.0, 1.0)
	var gust := 0.65 + 0.35 * Wind.gust_at(_phase)
	var drift := sin(_clock * speed + _phase) \
		+ 0.35 * sin(_clock * speed * 2.3 + _phase * 1.7)
	position = anchor + Vector2(drift * sway * gust, 0.0)
	var sway_wave := sin(_clock * speed * 0.8 + _phase)
	scale = _base_scale * Vector2(1.0 + sway_wave * stretch,
		1.0 - sway_wave * stretch * 0.5)
	modulate.a = clampf(_base_alpha * target_alpha
		* (1.0 + sin(_clock * speed * 1.6 + _phase) * pulse), 0.0, 1.0)
