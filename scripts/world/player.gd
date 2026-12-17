class_name MurimPlayer
extends CharacterBody2D

const ACCELERATION := 900.0
const BRAKING := 1300.0
const RUN_MULTIPLIER := 1.6

@export var speed: float = 112.0
var facing: Vector2 = Vector2.DOWN
var is_running: bool = false
var _animator: ActorAnimator
var _sprite: AnimatedSprite2D
var _rig: LayeredActor
var _lean: float = 0.0

func _ready() -> void:
	add_to_group("player")
	_sprite = ActorGraphics.attach_actor(self, "player")
	_rig = _sprite.get_parent() as LayeredActor
	var animator := ActorAnimator.new()
	animator.name = "Animator"
	add_child(animator)
	animator.configure(_sprite)
	animator.footstep.connect(_on_footstep)
	_animator = animator

func _physics_process(delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction.length_squared() > 1.0:
		direction = direction.normalized()
	is_running = Input.is_action_pressed("run") and not direction.is_zero_approx()
	var move_speed := speed * (RUN_MULTIPLIER if is_running else 1.0)
	var target := direction * move_speed
	var rate := ACCELERATION if not direction.is_zero_approx() else BRAKING
	velocity = velocity.move_toward(target, rate * delta)
	if not direction.is_zero_approx():
		facing = direction
		if _animator != null:
			_animator.set_motion(direction, is_running)
	elif _animator != null:
		_animator.set_motion(Vector2.ZERO)
	var tilt := clampf(velocity.x / move_speed, -1.0, 1.0) * 0.05
	_lean = lerpf(_lean, tilt, minf(1.0, delta * 8.0))
	if _rig != null:
		# The whole layered rig leans, so the head and weapon stay fused.
		_rig.set_lean(_lean)
	move_and_slide()

func hurt(from: Vector2) -> void:
	## Drawn hurt pose, a short knockback away from the attacker and dust.
	if _animator != null:
		_animator.hurt()
	if _rig != null:
		_rig.recoil(4.0)
	var away := global_position - from
	if away.length_squared() < 0.01:
		away = -facing
	if is_inside_tree():
		var home := position
		var tween := create_tween()
		tween.tween_property(self, "position", home + away.normalized() * 9.0, 0.08) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(self, "position", home, 0.16)
		Fx.dust(get_parent(), global_position + Vector2(0.0, -2.0))

func _on_footstep() -> void:
	if velocity.length_squared() < 400.0:
		return
	Fx.sheet(get_parent(), "res://assets/fx/footstep.png", 6,
		global_position + Vector2(0.0, -2.0), 18.0, 1.0)
	Sfx.play("footstep", -24.0, randf_range(0.9, 1.1))
