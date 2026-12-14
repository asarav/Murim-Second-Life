class_name SceneGrade
extends ColorRect

## Per-map colour script on top of the grade shader. The village is warm dawn
## gold over cool jade shadow, the inn is amber lamplight over deep brown
## shadow, and the battle is violet dusk with an ember rim.

const SCRIPTS := {
	"village": {
		"lift": 0.015, "gamma": 1.02, "gain": 1.02, "saturation": 1.08,
		"vignette": 0.28, "split": 0.62,
	},
	"inn": {
		"lift": 0.03, "gamma": 1.06, "gain": 1.03, "saturation": 1.10,
		"vignette": 0.36, "split": 0.82,
	},
	"battle": {
		"lift": 0.02, "gamma": 1.05, "gain": 1.06, "saturation": 1.12,
		"vignette": 0.40, "split": 0.32,
	},
}

var script_id: String = "village"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apply("village")


func apply(map_id: String) -> void:
	script_id = map_id if SCRIPTS.has(map_id) else "village"
	var shader_material := material as ShaderMaterial
	if shader_material == null:
		return
	for key in SCRIPTS[script_id]:
		shader_material.set_shader_parameter(key, SCRIPTS[script_id][key])


func parameters() -> Dictionary:
	return SCRIPTS.get(script_id, {}).duplicate()
