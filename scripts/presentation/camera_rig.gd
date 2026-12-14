class_name CameraRig
extends Camera2D

var target: Node2D
var world_rect := Rect2(0.0, 0.0, 640.0, 368.0)
var trauma: float = 0.0
var _focus_offset := Vector2.ZERO
var _focus_zoom := Vector2.ONE
var base_offset := Vector2.ZERO
var _shake_seed := RandomNumberGenerator.new()
var _follow_speed := 7.0
var _time: float = 0.0

func _ready() -> void:
	enabled = true
	_shake_seed.seed = 7

func configure(follow: Node2D, bounds: Rect2) -> void:
	target = follow
	world_rect = bounds
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)
	_snap_to_target()

func set_bounds(bounds: Rect2) -> void:
	world_rect = bounds
	limit_left = int(bounds.position.x)
	limit_top = int(bounds.position.y)
	limit_right = int(bounds.end.x)
	limit_bottom = int(bounds.end.y)

func set_base_offset(offset: Vector2) -> void:
	base_offset = offset
	_snap_to_target()

func add_trauma(amount: float) -> void:
	trauma = clampf(trauma + amount, 0.0, 1.0)

func focus_on(point: Vector2, zoom_amount: float = 1.12) -> void:
	var anchor := global_position
	if target != null and is_instance_valid(target):
		anchor = target.global_position
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "_focus_offset", (point - anchor) * 0.35, 0.35)
	tween.tween_property(self, "_focus_zoom", Vector2(zoom_amount, zoom_amount), 0.35)

func release_focus() -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "_focus_offset", Vector2.ZERO, 0.3)
	tween.tween_property(self, "_focus_zoom", Vector2.ONE, 0.3)

func _process(delta: float) -> void:
	_time += delta
	if target != null and is_instance_valid(target):
		var lookahead := Vector2.ZERO
		if target is MurimPlayer:
			var walker := target as MurimPlayer
			lookahead = walker.velocity.limit_length(1.0) * 16.0
		var desired := target.global_position + base_offset + _focus_offset + lookahead \
			+ Vector2(0.0, -18.0)
		if global_position.distance_to(desired) > 6.0:
			global_position = global_position.lerp(desired, minf(1.0, delta * _follow_speed))
		else:
			global_position += Vector2(sin(_time * 0.55), cos(_time * 0.8)) * 6.0 * delta
	_clamp()
	if trauma > 0.0:
		var amount := trauma * trauma * 4.5
		offset = Vector2(
			_shake_seed.randf_range(-amount, amount),
			_shake_seed.randf_range(-amount, amount)
		)
		trauma = maxf(0.0, trauma - delta * 2.4)
	else:
		offset = Vector2.ZERO
	zoom = zoom.lerp(_focus_zoom, minf(1.0, delta * 8.0))

func _snap_to_target() -> void:
	if target != null and is_instance_valid(target):
		global_position = target.global_position + base_offset + Vector2(0.0, -18.0)
	_clamp()

func _clamp() -> void:
	var half := get_viewport_rect().size * 0.5
	global_position.x = clampf(global_position.x, world_rect.position.x + half.x,
		maxf(world_rect.position.x + half.x, world_rect.end.x - half.x))
	global_position.y = clampf(global_position.y, world_rect.position.y + half.y,
		maxf(world_rect.position.y + half.y, world_rect.end.y - half.y))
