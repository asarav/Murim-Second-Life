class_name CameraEmitter
extends GPUParticles2D

## Keeps a particle emitter anchored to the visible view, so petals and motes
## cover the screen wherever the camera walks instead of one fixed world spot.

var view_offset := Vector2.ZERO


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var top_left := camera.get_screen_center_position() - Vector2(320.0, 180.0)
	global_position = top_left + view_offset + Vector2(320.0, 0.0)
