class_name LayeredActor
extends Node2D

## Five draw layers per actor: body, back sleeve, front arm, head and weapon.
## The body sprite drives the frame and every layer copies its animation and
## frame. Each layer also carries a small bounded secondary sway (head and
## weapon follow the body's rhythm, arm and sleeve counter-swing), while the
## big pose motion (lean, bob, squash, recoil, hop) moves this whole node so the
## figure never tears apart.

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
var _lean: float = 0.0
var _lean_target: float = 0.0
var _squash: float = 0.0
var _hop: float = 0.0
var _last_animation: String = ""


func configure(body_sprite: AnimatedSprite2D, part_sprites: Dictionary) -> void:
	body = body_sprite
	parts = part_sprites
	for layer in parts.values():
		(layer as AnimatedSprite2D).speed_scale = 0.0


func recoil(amount: float = 3.0) -> void:
	_recoil = clampf(amount, 0.0, 8.0)


func set_lean(radians: float) -> void:
	_lean_target = clampf(radians, -0.12, 0.12)


func hop(height: float = 2.5) -> void:
	_hop = maxf(_hop, height)


func reset_pose() -> void:
	_recoil = 0.0
	_lean = 0.0
	_lean_target = 0.0
	_squash = 0.0
	_hop = 0.0
	rotation = 0.0
	scale = Vector2.ONE
	position = Vector2.ZERO
	for layer in parts.values():
		var part := layer as AnimatedSprite2D
		part.position = Vector2.ZERO
		part.rotation = 0.0


func _process(delta: float) -> void:
	if body == null:
		return
	_time += delta
	_recoil = maxf(0.0, _recoil - delta * 24.0)
	_hop = maxf(0.0, _hop - delta * 16.0)
	_squash = maxf(0.0, _squash - delta * 5.0)
	_lean = lerpf(_lean, _lean_target, minf(1.0, delta * 10.0))

	var animation := String(body.animation)
	var mode := animation.get_slice("_", 0)
	if animation != _last_animation:
		_last_animation = animation
		if mode == "settle" or mode == "hurt":
			_squash = 1.0
		if mode == "turn":
			# Pivot lean toward the new facing, easing back to the walk lean.
			if animation.ends_with("_right"):
				_lean = 0.1
			elif animation.ends_with("_left"):
				_lean = -0.1

	var bob := 0.0
	var squash := _squash
	match mode:
		"idle":
			bob = sin(_time * 2.6) * 0.35
		"walk":
			bob = -absf(sin(_time * 9.5)) * 0.9
		"life":
			bob = -absf(sin(_time * 5.5)) * 0.8
			squash = maxf(squash, absf(sin(_time * 5.5)) * 0.5)
		"settle":
			squash = maxf(squash, absf(sin(_time * 9.0)) * 0.4)
	var breath := sin(_time * 2.4) * 0.012 if mode == "idle" else 0.0
	scale = Vector2(1.0 + squash * 0.04 - breath * 0.5, 1.0 - squash * 0.06 + breath)
	rotation = _lean - _recoil * 0.018
	position = Vector2(-_recoil * 0.35, bob - _hop + _recoil * 0.12)

	# Secondary sway: every layer stays on the body's frame but carries a small
	# local swing so head, weapon, arm and sleeve feel alive and linked.
	var sway := sin(_time * 2.4) * 0.012 + _lean * 0.25
	var stride := sin(_time * 12.0) * 0.012 if mode == "walk" else 0.0
	var bounce := absf(sin(_time * 9.5)) if mode == "walk" else 0.0
	var follow := sin(_time * 2.4) * 0.18
	for layer in parts.values():
		var part := layer as AnimatedSprite2D
		if part.animation != body.animation:
			part.animation = body.animation
		part.frame = body.frame
	var head := parts.get("head") as AnimatedSprite2D
	if head != null:
		head.rotation = sway * 0.6 - _recoil * 0.004
		head.position = Vector2(-_recoil * 0.08, follow - bounce * 0.12)
	var weapon := parts.get("weapon") as AnimatedSprite2D
	if weapon != null:
		weapon.rotation = sway * 1.1 + _recoil * 0.006 + stride
		weapon.position = Vector2(-_recoil * 0.22, -bounce * 0.35)
	var arm := parts.get("arm") as AnimatedSprite2D
	if arm != null:
		arm.rotation = sway * 0.35 + stride * 0.5
		arm.position = Vector2(0.0, -bounce * 0.2)
	var sleeve := parts.get("sleeve") as AnimatedSprite2D
	if sleeve != null:
		sleeve.rotation = -sway * 0.25 - stride * 0.35
		sleeve.position = Vector2(0.0, bounce * 0.15 + follow * 0.5)
