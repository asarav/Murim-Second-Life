class_name WindLayer
extends Node2D

## Drawn wind gusts. Two AnimatedSprite2D wisps play the twelve-frame wind
## keyframe strip cut from the AI-drawn wind sheet, ride the shared wind clock
## across the outdoor field and wrap off-screen. Nothing here paints a
## procedural gust: the visible streaks are the drawn cells.
const SHEET := "res://assets/scenery/wind.png"
const FRAMES := 12
const FPS := 5.5
const CELL := Vector2(128.0, 64.0)
const WISPS := [
	{"x": 0.12, "y": 0.28, "speed": 22.0, "scale": 0.55, "alpha": 0.26, "phase": 0.0, "frame": 0},
	{"x": 0.58, "y": 0.64, "speed": 18.0, "scale": 0.48, "alpha": 0.22, "phase": 2.6, "frame": 5},
]

## Region the wisps cross, in the parent's local coordinates.
@export var area_origin := Vector2(0.0, 286.0)
@export var area_size := Vector2(896.0, 330.0)
var _wisps: Array[AnimatedSprite2D] = []
var _clock := 0.0


func _ready() -> void:
	var frames := Scenery.sprite_frames(SHEET, FRAMES, FPS)
	for index in range(WISPS.size()):
		var spec: Dictionary = WISPS[index]
		var wisp := AnimatedSprite2D.new()
		wisp.name = "WindWisp%d" % index
		wisp.sprite_frames = frames
		wisp.centered = false
		wisp.scale = Vector2.ONE * float(spec["scale"])
		wisp.modulate = Color(1.0, 1.0, 1.0, float(spec["alpha"]))
		wisp.position = _start_position(spec)
		wisp.play("play")
		wisp.frame = int(spec["frame"])
		add_child(wisp)
		_wisps.append(wisp)


func _start_position(spec: Dictionary) -> Vector2:
	var span := area_size.x + CELL.x
	return Vector2(fmod(float(spec["x"]) * area_size.x, span) - CELL.x,
		area_origin.y + float(spec["y"]) * area_size.y)


func _process(delta: float) -> void:
	Wind.advance(delta)
	_clock += delta
	for index in range(_wisps.size()):
		var spec: Dictionary = WISPS[index]
		var wisp := _wisps[index]
		var push := 0.7 + 0.3 * Wind.gust_at(float(spec["phase"]))
		var speed := float(spec["speed"]) * push
		var span := area_size.x + CELL.x
		var travel := fmod(float(spec["x"]) * area_size.x + _clock * speed, span)
		wisp.position.x = travel - CELL.x
		wisp.position.y = area_origin.y + float(spec["y"]) * area_size.y \
			+ sin(_clock * 0.9 + float(spec["phase"])) * 3.0
