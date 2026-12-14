class_name LayeredActor
extends Node2D

## Five draw layers per actor: body, back sleeve, front arm, head and weapon.
## The body sprite drives the frame and every layer copies it. The drawn frames
## already carry the stride and the head, so the rig only adds one whole-figure
## bob plus a recoil nudge on the front arm and weapon. Nothing moves the head
## on its own, which used to tear it away from the neck.

const PART_NODES := {
	"sleeve": "Sleeve",
	"arm": "FrontArm",
	"head": "Head",
	"weapon": "Weapon",
}

var body: AnimatedSprite2D
var parts: Dictionary = {}
var _time: float = 0.0
var _recoil: float = 0.0


func configure(body_sprite: AnimatedSprite2D, part_sprites: Dictionary) -> void:
	body = body_sprite
	parts = part_sprites
	for layer in parts.values():
		(layer as AnimatedSprite2D).speed_scale = 0.0


func recoil(amount: float = 3.0) -> void:
	_recoil = clampf(amount, 0.0, 8.0)


func _process(delta: float) -> void:
	if body == null:
		return
	for layer in parts.values():
		var part := layer as AnimatedSprite2D
		if part.animation != body.animation:
			part.animation = body.animation
		part.frame = body.frame
	_time += delta
	_recoil = maxf(0.0, _recoil - delta * 7.0)

	var animation := String(body.animation)
	var walking := animation.begins_with("walk")
	# A smooth clock, so the bob never steps with the frame rate.
	var phase := sin(_time * (10.0 if walking else 2.6))
	# One rigid bob for the whole figure. Every layer inherits it, so the head
	# stays fused to the neck and the silhouette moves as one body.
	var bob := -absf(phase) * (0.8 if walking else 0.35)
	position.y = bob - _recoil * 0.5

	for layer in parts.values():
		(layer as AnimatedSprite2D).position = Vector2.ZERO

	var sleeve := parts["sleeve"] as AnimatedSprite2D
	sleeve.rotation = 0.0

	var head := parts["head"] as AnimatedSprite2D
	head.rotation = 0.0

	# The front arm and weapon take the recoil impulse only; the swing itself is
	# in the drawn frames.
	var arm := parts["arm"] as AnimatedSprite2D
	arm.position = Vector2(_recoil * 0.7, _recoil * 0.4)
	arm.rotation = deg_to_rad(_recoil * 1.6)
	var weapon := parts["weapon"] as AnimatedSprite2D
	weapon.position = arm.position * 1.25
	weapon.rotation = arm.rotation * 1.35
