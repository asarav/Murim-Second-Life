extends Node2D

## Motion review harness. Plays the player, Seo, the bandit and the innkeeper
## side by side at speed 1.0 and saves a frame sequence per state so the
## animation can be inspected as a sequence, not a single pose.
##
##   godot --path . --resolution 1280x720 res://tools/motion_capture.tscn
##
## Frames land in captures/ under the user temp folder by default. Pass a folder
## with `--capture-dir=<path>` to change it.

const CaptureUtil = preload("res://tools/capture_util.gd")
const IDS := ["player", "seo", "bandit", "innkeeper"]
const STATES := [
	"idle_down", "idle_left", "idle_right", "idle_up",
	"walk_down", "walk_left", "walk_right", "walk_up",
	"turn_down", "turn_left", "turn_up",
	"life_down", "life_left", "life_right", "life_up",
	"settle_down", "settle_left", "settle_right", "settle_up",
]
const FRAMES := 12
const SPACING := 0.07

var _out: String = ""
var _actors: Array[AnimatedSprite2D] = []


func _ready() -> void:
	_out = CaptureUtil.capture_dir("captures")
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
			await CaptureUtil.save_frame(get_tree(), "%s/%s_%d.png" % [_out, state, frame])
			await get_tree().create_timer(SPACING).timeout
	print("CAPTURE_DIR %s" % _out)
	print("CAPTURE_STATES %s" % ", ".join(STATES))
	get_tree().quit()
