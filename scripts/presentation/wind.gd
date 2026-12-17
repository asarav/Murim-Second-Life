class_name Wind
extends RefCounted

## One shared wind clock for the drawing: grass, trees, petals, clouds and the
## foreground layer all read the same gust, so the whole scene breathes
## together instead of each prop running a separate sine.

static var _time: float = 0.0
static var _frame: int = -1


static func advance(delta: float) -> void:
	# Several wind-driven nodes call this every frame; advance the clock once.
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_time += delta


static func time() -> float:
	return _time


static func gust() -> float:
	# A slow gust swell with a faster flutter on top.
	return 0.65 + 0.35 * sin(_time * 0.8) + 0.15 * sin(_time * 2.1 + 0.7)


static func gust_at(phase: float) -> float:
	return gust() * (0.75 + 0.25 * sin(_time * 1.3 + phase))
