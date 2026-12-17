class_name ScenerySway
extends AnimatedSprite2D

## Wind motion for drawn scenery. The sprite plays its drawn frames as usual;
## this leans it about its own base on a sine clock, so the cut grass and the
## blossom trees bend in the wind instead of sliding sideways. The lean scales
## with the shared wind gust, so every plant in the scene sways together.
##
## The sprite origin already sits at the base of the art, so a rotation leans
## the whole plant from the ground. Passing players also push nearby foliage
## away as a small interactive-foliage touch.

## Peak lean in degrees. Two degrees is a visible sway on a 128 px tree.
@export var amplitude := 2.0
@export var speed := 1.1
@export var phase := 0.0

const PLAYER_PUSH_RADIUS := 46.0
const PLAYER_PUSH_DEGREES := 7.0

var _clock := 0.0
var _player: Node2D
var _bend := 0.0


func _ready() -> void:
	_clock = phase


func _process(delta: float) -> void:
	Wind.advance(delta)
	_clock += delta
	# Passing player bends nearby grass and blossom trees away from the path.
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	var push_target := 0.0
	if _player != null and _player.is_visible_in_tree():
		var away: Vector2 = global_position - _player.global_position
		var distance := away.length()
		if distance < PLAYER_PUSH_RADIUS:
			var side := 1.0 if away.x >= 0.0 else -1.0
			push_target = side * (1.0 - distance / PLAYER_PUSH_RADIUS) * PLAYER_PUSH_DEGREES
	_bend = lerpf(_bend, push_target, minf(1.0, delta * 7.0))
	# Detuned waves: one sine alone holds still at its peaks, which shows up as
	# repeated identical frames in a capture.
	var lean := sin(_clock * speed)
	lean += sin(_clock * speed * 1.7 + 1.1) * 0.45
	lean += sin(_clock * speed * 3.1 + 2.3) * 0.25
	rotation = deg_to_rad(lean * amplitude * Wind.gust_at(phase) + _bend)
