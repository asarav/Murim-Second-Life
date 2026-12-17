class_name SceneGrade
extends ColorRect

## Per-map atmosphere script on top of the grade shader. The outdoor maps keep
## their painted colours close to the source art: only a light vignette, a
## gentle saturation lift and the moving cloud/canopy shade remain. The inn is
## warm lamplight; the battle map keeps its richer dusk grade.

const SCRIPTS := {
	"village": {
		"lift": 0.0, "gamma": 1.0, "gain": 1.0, "saturation": 1.12,
		"vignette": 0.12, "split": 0.5,
		"shadow_tint": Vector3(0.94, 0.96, 1.02),
		"highlight_tint": Vector3(1.02, 1.0, 0.96),
		"rolloff": 0.12, "color_bleed": 0.04, "bloom": 0.06,
		"haze": 0.02, "haze_color": Vector3(1.0, 0.9, 0.78),
		"flare": 0.08, "flare_pos": Vector2(0.82, 0.16), "shafts": 0.06,
		"tilt_shift": 0.0, "grain": 0.008,
		"cloud_shade": 0.12, "shade_tint": Vector3(0.78, 0.86, 0.98),
		"dapple": 0.05, "shade_scale": 2.6, "shade_speed": 0.036,
		"shade_drift": 0.38, "sun_sway": 0.022,
	},
	"inn": {
		"lift": 0.0, "gamma": 1.0, "gain": 1.0, "saturation": 1.1,
		"vignette": 0.18, "split": 0.6,
		"shadow_tint": Vector3(0.92, 0.9, 1.0),
		"highlight_tint": Vector3(1.04, 1.0, 0.94),
		"rolloff": 0.14, "color_bleed": 0.04, "bloom": 0.06,
		"haze": 0.02, "haze_color": Vector3(1.0, 0.82, 0.62),
		"flare": 0.06, "flare_pos": Vector2(0.25, 0.2), "shafts": 0.04,
		"tilt_shift": 0.0, "grain": 0.008,
		"cloud_shade": 0.03, "shade_tint": Vector3(0.9, 0.84, 0.78),
		"dapple": 0.015, "shade_scale": 1.3, "shade_speed": 0.018,
		"shade_drift": 0.16, "sun_sway": 0.008,
	},
	"wilds": {
		"lift": 0.0, "gamma": 1.0, "gain": 1.0, "saturation": 1.12,
		"vignette": 0.14, "split": 0.55,
		"shadow_tint": Vector3(0.92, 0.98, 1.02),
		"highlight_tint": Vector3(1.0, 1.02, 0.95),
		"rolloff": 0.12, "color_bleed": 0.04, "bloom": 0.06,
		"haze": 0.02, "haze_color": Vector3(0.9, 0.96, 0.84),
		"flare": 0.06, "flare_pos": Vector2(0.74, 0.14), "shafts": 0.05,
		"tilt_shift": 0.0, "grain": 0.008,
		"cloud_shade": 0.16, "shade_tint": Vector3(0.74, 0.86, 0.94),
		"dapple": 0.07, "shade_scale": 2.2, "shade_speed": 0.032,
		"shade_drift": 0.42, "sun_sway": 0.018,
	},
	"battle": {
		"lift": 0.02, "gamma": 1.04, "gain": 1.06, "saturation": 1.16,
		"vignette": 0.4, "split": 0.30,
		"shadow_tint": Vector3(0.76, 0.80, 1.14),
		"highlight_tint": Vector3(1.10, 0.94, 0.82),
		"rolloff": 0.5, "color_bleed": 0.22, "bloom": 0.34,
		"haze": 0.14, "haze_color": Vector3(0.92, 0.60, 0.58),
		"flare": 0.22, "flare_pos": Vector2(0.2, 0.25), "shafts": 0.16,
		"tilt_shift": 0.18, "grain": 0.022,
		"cloud_shade": 0.16, "shade_tint": Vector3(0.76, 0.76, 0.94),
		"dapple": 0.06, "shade_scale": 2.8, "shade_speed": 0.04,
		"shade_drift": 0.30, "sun_sway": 0.025,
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
