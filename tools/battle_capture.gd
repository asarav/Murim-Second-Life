extends Node2D

## Battle presentation harness: starts the roadside encounter, saves the battle
## intro, the technique cut-in and hit effects, the victory knockdown, then a
## defeat run so the camera tilt, damage effects and defeat animation can all be
## read as frame sequences.
##
##   godot --path . --resolution 1280x720 res://tools/battle_capture.tscn
##
## Frames land in captures/ under the user temp folder; pass
## `--capture-dir=<path>` to change it.

const BattleScene = preload("res://scenes/battle/battle_screen.tscn")
const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const CaptureUtil = preload("res://tools/capture_util.gd")

const SPACING := 0.06
const ATTACK_SPACING := 0.035
const INTRO_FRAMES := 12
const ATTACK_FRAMES := 30
const ACTION_FRAMES := 26
const VICTORY_FRAMES := 24
const DEFEAT_FRAMES := 52

var _out := ""


func _ready() -> void:
	_out = CaptureUtil.capture_dir("captures")
	var content := BattleContentLoader.load_encounter(&"qinghe_roadside_bandit")
	var prepared := BattleContentLoader.prepare_encounter(content, null)
	if prepared.is_empty():
		prepared = content
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0

	# Run 0: a plain attack, densely sampled so windup, strike and the enemy's
	# hurt recoil can be read as a continuous pose sequence.
	var attack_battle := BattleScene.instantiate()
	attack_battle.encounter_data = prepared
	add_child(attack_battle)
	await _wait_intro(attack_battle)
	await _capture("idle", 2)
	attack_battle.choose_action(&"attack")
	await _capture("attack", ATTACK_FRAMES, ATTACK_SPACING)
	attack_battle.queue_free()
	await get_tree().process_frame

	# Run 1: intro sweep, technique and hit effects, then victory knockdown.
	var battle := BattleScene.instantiate()
	battle.encounter_data = prepared
	add_child(battle)
	await _capture("intro", INTRO_FRAMES)
	await _wait_intro(battle)
	battle.choose_action(&"technique")
	await _capture("battle", ACTION_FRAMES)
	if battle.state != null:
		var guard := 0
		while battle.state.outcome.is_empty() and guard < 12:
			guard += 1
			await get_tree().create_timer(2.05).timeout
			battle.choose_action(&"attack")
		if not battle.state.outcome.is_empty():
			await get_tree().create_timer(0.55).timeout
			await _capture("victory", VICTORY_FRAMES)
	battle.queue_free()
	await get_tree().process_frame

	# Run 2: hold guard so the drawn block pose and shield effect play.
	var guard_battle := BattleScene.instantiate()
	guard_battle.encounter_data = prepared
	add_child(guard_battle)
	await _wait_intro(guard_battle)
	guard_battle.choose_action(&"defend")
	await _capture("guard", 14)
	guard_battle.queue_free()
	await get_tree().process_frame

	# Run 3: one hit kills the player, so the enemy strike and defeat play.
	var defeat_data: Dictionary = prepared.duplicate(true)
	defeat_data["player"]["current_hp"] = 1
	var defeat := BattleScene.instantiate()
	defeat.encounter_data = defeat_data
	add_child(defeat)
	await _wait_intro(defeat)
	defeat.choose_action(&"attack")
	await _capture("defeat", DEFEAT_FRAMES)
	defeat.queue_free()
	await get_tree().process_frame
	print("CAPTURE_DIR %s" % _out)
	get_tree().quit()


func _capture(label: String, frames: int, spacing: float = SPACING) -> void:
	for frame in frames:
		await CaptureUtil.save_frame(get_tree(), "%s/%s_%02d.png" % [_out, label, frame])
		await get_tree().create_timer(spacing).timeout


func _wait_intro(battle: Node) -> void:
	var waited := 0.0
	while battle.intro_running() and waited < 5.0:
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	await get_tree().create_timer(0.2).timeout
