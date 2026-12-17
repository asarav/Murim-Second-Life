class_name WindPetals
extends GPUParticles2D

## Petal drift follows the shared wind clock, so gusts carry the blossoms the
## same way they lean the grass and the trees.

var _material: ParticleProcessMaterial


func _ready() -> void:
	_material = process_material as ParticleProcessMaterial
	if _material == null:
		set_process(false)


func _process(delta: float) -> void:
	Wind.advance(delta)
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		var top_left := camera.get_screen_center_position() - Vector2(320.0, 180.0)
		global_position = top_left + Vector2(320.0, 10.0)
	if _material == null:
		return
	_material.gravity.x = 2.0 + Wind.gust() * 9.0
	_material.direction.x = 0.25 + Wind.gust_at(0.4) * 0.35
