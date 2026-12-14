extends Node2D

## Environment motion review harness. Builds the village with the same
## WorldBuilder the game uses, then saves frames of the real scene a fraction of
## a second apart so cloud drift, water ripple and grass sway can be read.
##
##   godot --path . --resolution 1280x720 res://tools/env_capture.tscn
##
## Frames land in captures/ under the user temp folder. Pass
## `--capture-dir=<path>` to change it and `--camera=x,y` to move the view.

const FRAMES := 16
const SPACING := 0.15

var _out := ""


func _ready() -> void:
	_out = _argument("--capture-dir=", OS.get_user_data_dir().path_join("captures"))
	DirAccess.make_dir_recursive_absolute(_out)
	var battle := _argument("--scene=", "village") == "battle"
	var world: Node2D
	if battle:
		# BattleStage2D is a Control, so mount it inside a plain node.
		var stage := BattleStage2D.new()
		stage.name = "Stage"
		stage.size = Vector2(640.0, 360.0)
		add_child(stage)
		stage.build()
	else:
		world = Node2D.new()
		world.name = "World"
		world.y_sort_enabled = true
		add_child(world)
		WorldBuilder.build(world, MapContent.load_map("village"))
	var camera: Camera2D = null
	if not battle:
		# The battle stage is a Control and draws in canvas space, so it must not
		# be moved by the capture camera.
		camera = Camera2D.new()
		camera.name = "CaptureCamera"
		camera.position = _camera_position()
		camera.make_current()
		add_child(camera)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().create_timer(0.6).timeout
	# Pump one full frame interval and throw it away: the first read of the
	# viewport can repeat the boot frame, which would show up as a still pair.
	for wait in 3:
		await RenderingServer.frame_post_draw
	await get_tree().create_timer(SPACING).timeout
	for frame in FRAMES:
		for wait in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(
			"%s/%s_%d.png" % [_out, "battle" if battle else "village", frame])
		await get_tree().create_timer(SPACING).timeout
	print("CAPTURE_DIR %s" % _out)
	if camera != null:
		print("CAMERA %s" % camera.position)
	var water: Node = world.get_node_or_null("Water") if world != null else null
	if water is AnimatedSprite2D:
		print("WATER pos=%s scale=%s frames=%s playing=%s" % [
			water.position, water.scale, water.sprite_frames.get_frame_count("play"),
			water.is_playing()])
	get_tree().quit()


func _camera_position() -> Vector2:
	var text := _argument("--camera=", "")
	if text.is_empty():
		return Vector2(320.0, 300.0)
	var parts := text.split(",")
	return Vector2(float(parts[0]), float(parts[1]))


func _argument(prefix: String, fallback: String) -> String:
	for argument in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return fallback
