extends Node2D

## Battle presentation harness: starts the roadside encounter, fires the
## technique, and saves frames so the cut-in, camera punch and hit callout can
## be read as a sequence.
##
##   godot --path . --resolution 1280x720 res://tools/battle_capture.tscn
##
## Frames land in captures/ under the user temp folder; pass
## `--capture-dir=<path>` to change it.

const BattleScene = preload("res://scenes/battle/battle_screen.tscn")
const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const BattleStateModel = preload("res://scripts/combat/battle_state.gd")

const FRAMES := 24
const SPACING := 0.06

var _out := ""


func _ready() -> void:
	_out = _argument("--capture-dir=", OS.get_user_data_dir().path_join("captures"))
	DirAccess.make_dir_recursive_absolute(_out)
	var content := BattleContentLoader.load_encounter(&"qinghe_roadside_bandit")
	var prepared := BattleContentLoader.prepare_encounter(content, null)
	if prepared.is_empty():
		prepared = content
	var battle := BattleScene.instantiate()
	battle.encounter_data = prepared
	add_child(battle)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().create_timer(0.7).timeout
	battle.choose_action(&"technique")
	for frame in FRAMES:
		for wait in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(
			"%s/battle_%02d.png" % [_out, frame])
		await get_tree().create_timer(SPACING).timeout
	print("CAPTURE_DIR %s" % _out)
	get_tree().quit()


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return fallback
