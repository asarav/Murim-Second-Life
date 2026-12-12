class_name InteractionRules
extends RefCounted

static func can_interact(
	player_position: Vector2,
	facing: Vector2,
	target_position: Vector2,
	max_distance: float = 34.0,
	min_facing_dot: float = 0.35
) -> bool:
	var to_target := target_position - player_position
	if to_target.length_squared() > max_distance * max_distance:
		return false
	if to_target.is_zero_approx() or facing.is_zero_approx():
		return false
	return facing.normalized().dot(to_target.normalized()) >= min_facing_dot
