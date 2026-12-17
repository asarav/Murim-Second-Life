class_name ActorAnimator
extends Node

signal footstep

var sprite: AnimatedSprite2D
var facing: String = "down"
var moving: bool = false
var idle_action: String = ""
var _step_timer: Timer
var _life_timer: Timer
var _life_paused: bool = false
var _life_playing: bool = false
var _turning: bool = false
var _settling: bool = false
var _hurting: bool = false

func configure(sprite_node: AnimatedSprite2D, idle_kind: String = "") -> void:
	sprite = sprite_node
	idle_action = idle_kind
	_step_timer = Timer.new()
	_step_timer.wait_time = 0.38
	_step_timer.timeout.connect(_on_step)
	add_child(_step_timer)
	if idle_action != "":
		_life_timer = Timer.new()
		_life_timer.wait_time = 2.6 if idle_action != "practice" else 1.9
		_life_timer.timeout.connect(_on_life_beat)
		add_child(_life_timer)
	sprite.animation_finished.connect(_on_animation_finished)

func _ready() -> void:
	if _life_timer != null and _life_timer.is_inside_tree() and not _life_paused:
		_life_timer.start()

func set_motion(direction: Vector2, running: bool = false) -> void:
	if direction.length_squared() > 0.01:
		if sprite != null:
			sprite.speed_scale = 1.35 if running else 1.0
		if _step_timer != null:
			_step_timer.wait_time = 0.24 if running else 0.38
		var next := facing_for(direction)
		var turned := next != facing
		facing = next
		moving = true
		_life_playing = false
		_settling = false
		_hurting = false
		if turned and _play("turn_%s" % facing):
			# Pivot onto the new facing, then fall through into the walk.
			_turning = true
		elif not _turning:
			sprite.play("walk_%s" % facing)
		if _step_timer.is_stopped():
			_step_timer.start()
		return
	if moving:
		moving = false
		if sprite != null:
			sprite.speed_scale = 1.0
		_step_timer.stop()
		_turning = false
		if _play("settle_%s" % facing):
			_settling = true
			return
	moving = false
	_step_timer.stop()
	if not _life_playing and not _settling and not _turning:
		sprite.play("idle_%s" % facing)

func face_towards(direction: Vector2) -> void:
	if direction.length_squared() < 0.01:
		return
	var next := facing_for(direction)
	if next == facing:
		return
	facing = next
	if _life_playing:
		return
	if _play("turn_%s" % facing):
		_turning = true
	else:
		sprite.play("idle_%s" % facing)

static func facing_for(direction: Vector2) -> String:
	if absf(direction.x) > absf(direction.y):
		return "right" if direction.x > 0.0 else "left"
	return "down" if direction.y > 0.0 else "up"

func hurt() -> void:
	## One-shot drawn hurt frames, then back to the idle loop.
	if sprite == null or _life_paused:
		return
	_life_playing = false
	_turning = false
	_settling = false
	if _play("hurt_%s" % facing):
		_hurting = true

func set_life_paused(paused: bool) -> void:
	_life_paused = paused
	if _life_timer != null:
		if paused:
			_life_timer.stop()
		elif is_inside_tree():
			_life_timer.start()
	if paused and sprite != null:
		_life_playing = false
		_turning = false
		_settling = false
		_hurting = false
		sprite.play("idle_%s" % facing)

func _play(animation: String) -> bool:
	if sprite == null or sprite.sprite_frames == null:
		return false
	if not sprite.sprite_frames.has_animation(animation):
		return false
	sprite.play(animation)
	return true

func _on_step() -> void:
	footstep.emit()

func _on_life_beat() -> void:
	if sprite == null or moving or _life_paused or _life_playing or _turning or _hurting:
		return
	if idle_action == "scan":
		facing = "left" if facing != "left" else "right"
	var animation := "life_%s" % facing
	if not sprite.sprite_frames.has_animation(animation):
		return
	_life_playing = true
	sprite.play(animation)

func _on_animation_finished() -> void:
	if sprite == null:
		return
	var current := String(sprite.animation)
	if current.begins_with("turn_"):
		_turning = false
		if moving:
			sprite.play("walk_%s" % facing)
		elif _play("settle_%s" % facing):
			_settling = true
		else:
			sprite.play("idle_%s" % facing)
	elif current.begins_with("settle_"):
		_settling = false
		if not moving and not _life_playing:
			sprite.play("idle_%s" % facing)
	elif current.begins_with("hurt_"):
		_hurting = false
		if not moving:
			sprite.play("idle_%s" % facing)
	elif current.begins_with("life_"):
		_life_playing = false
		sprite.play("idle_%s" % facing)
