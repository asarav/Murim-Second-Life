extends Node2D

## Motion review harness. Plays the player, Seo, the bandit and the innkeeper
## side by side at speed 1.0 and saves a frame sequence per state so the
## animation can be inspected as a sequence, not a single pose.
##
##   godot --path . --resolution 1280x720 res://tools/motion_capture.tscn
##
## Frames land in captures/ under the user temp folder by default. Pass a folder
## with `--capture-dir=<path>` to change it.

const IDS := ["player", "seo", "bandit", "innkeeper"]
const STATES := [
	"idle_down", "idle_left", "idle_right", "idle_up",
	"walk_down", "walk_left", "walk_up",
	"turn_down", "turn_left", "turn_up",
	"settle_left",
]
const FRAMES := 8
const SPACING := 0.07

var _out: String = ""
var _actors: Array[AnimatedSprite2D] = []


func _ready() -> void:
	_out = _capture_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	var background := ColorRect.new()
	background.color = Color(0.16, 0.19, 0.14)
	background.size = Vector2(640, 360)
	add_child(background)
	for index in IDS.size():
		var holder := Node2D.new()
		holder.position = Vector2(90 + index * 140, 280)
		add_child(holder)
		var body := ActorGraphics.attach_actor(holder, IDS[index], "down")
		body.speed_scale = 1.0
		body.play("idle_down")
		_actors.append(body)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await get_tree().create_timer(0.6).timeout
	for state in STATES:
		for actor in _actors:
			actor.play(state)
		for frame in FRAMES:
			for wait in 3:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(
				"%s/%s_%d.png" % [_out, state, frame])
			await get_tree().create_timer(SPACING).timeout
	print("CAPTURE_DIR %s" % _out)
	print("CAPTURE_STATES %s" % ", ".join(STATES))
	get_tree().quit()


func _capture_dir() -> String:
	for argument in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if argument.begins_with("--capture-dir="):
			return argument.trim_prefix("--capture-dir=")
	return OS.get_user_data_dir().path_join("captures")
