class_name MurimPlayer
extends CharacterBody2D

const ACCELERATION := 900.0
const BRAKING := 1300.0

@export var speed: float = 112.0
var facing: Vector2 = Vector2.DOWN
var _animator: ActorAnimator
var _sprite: AnimatedSprite2D
var _lean: float = 0.0

func _ready() -> void:
	_sprite = ActorGraphics.attach_actor(self, "player")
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
	var target := direction * speed
	var rate := ACCELERATION if not direction.is_zero_approx() else BRAKING
	velocity = velocity.move_toward(target, rate * delta)
	if not direction.is_zero_approx():
		facing = direction
		if _animator != null:
			_animator.set_motion(direction)
	elif _animator != null:
		_animator.set_motion(Vector2.ZERO)
	var tilt := clampf(velocity.x / speed, -1.0, 1.0) * 0.05
	_lean = lerpf(_lean, tilt, minf(1.0, delta * 8.0))
	if _sprite != null:
		_sprite.rotation = _lean
	move_and_slide()

func _on_footstep() -> void:
	if velocity.length_squared() < 400.0:
		return
	Fx.sheet(get_parent(), "res://assets/fx/footstep.png", 6,
		global_position + Vector2(0.0, -2.0), 18.0, 1.0)
	Sfx.play("footstep", -24.0, randf_range(0.9, 1.1))
