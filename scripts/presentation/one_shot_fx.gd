extends Sprite2D

var fps: float = 16.0
var _clock: float = 0.0

func _process(delta: float) -> void:
	_clock += delta
	var next_frame := int(_clock * fps)
	if next_frame >= hframes:
		queue_free()
		return
	frame = next_frame
