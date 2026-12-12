class_name MurimPlayer
extends CharacterBody2D

@export var speed: float = 112.0
var facing: Vector2 = Vector2.DOWN

func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if not direction.is_zero_approx():
		facing = direction
	velocity = direction * speed
	move_and_slide()

func _draw() -> void:
	draw_rect(Rect2(-6.0, -9.0, 12.0, 16.0), Color("#26364f"))
	draw_rect(Rect2(-4.0, -7.0, 8.0, 7.0), Color("#e8bf95"))
	draw_rect(Rect2(-5.0, 0.0, 10.0, 7.0), Color("#6a86a8"))
	var marker := facing.normalized() * 5.0
	draw_rect(Rect2(marker - Vector2(1.0, 1.0), Vector2(3.0, 3.0)), Color("#f3d37a"))
