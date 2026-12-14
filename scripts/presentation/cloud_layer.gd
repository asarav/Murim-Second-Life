class_name CloudLayer
extends Node2D

## Drifting AI cloud band. Each cloud is a 320x96 window of the clouds sheet;
## the window advances over time and the clouds slide across the sky.
const SHEET := "res://assets/backdrops/clouds.png"
const FRAME_W := 320.0
const FRAME_H := 96.0
const SPAN := 1280.0
const DRIFT := 8.0
# Drawn shapes differ a lot, so the strip plays forward then back and the loop
# point is a shape it already showed.
const ORDER := [0, 1, 2, 3, 2, 1]

var _clouds: Array[Sprite2D] = []
var _travel := 0.0
var _clock := 0.0


func _ready() -> void:
	z_index = 3
	var texture := load(SHEET) as Texture2D
	for index in range(3):
		var cloud := Sprite2D.new()
		cloud.texture = texture
		cloud.centered = false
		cloud.region_enabled = true
		cloud.region_rect = Rect2(0.0, 0.0, FRAME_W, FRAME_H)
		cloud.position = Vector2(index * 430.0 - 120.0, 92.0 + index * 36.0)
		cloud.modulate = Color(1.8, 1.7, 1.6, 0.9 - index * 0.12)
		add_child(cloud)
		_clouds.append(cloud)


func _process(delta: float) -> void:
	_travel = fmod(_travel + DRIFT * delta, SPAN)
	_clock += delta
	var frame: int = ORDER[int(_clock * 2.0) % ORDER.size()]
	for index in range(_clouds.size()):
		var cloud := _clouds[index]
		cloud.region_rect = Rect2(frame * FRAME_W, 0.0, FRAME_W, FRAME_H)
		var x := fmod(index * 430.0 + _travel * (0.8 + index * 0.2), SPAN) - 120.0
		cloud.position.x = x
