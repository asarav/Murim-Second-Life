class_name ScenerySway
extends AnimatedSprite2D

## Wind motion for drawn scenery. The sprite plays its drawn frames as usual;
## this adds a whole-sprite lean on a sine clock so the cut grass, foliage and
## water never sit on a held frame between flipbook steps.
##
## Motion is snapped to whole pixels, so the art stays crisp at 1x.

@export var amplitude := 1.0
@export var speed := 1.1
@export var phase := 0.0
## Whole-pixel steps keep cut art crisp; water needs sub-pixel so its slow
## drift is always changing between frames.
@export var snap := true

var _home := Vector2.ZERO
var _clock := 0.0


func _ready() -> void:
	_home = position
	_clock = phase


func _process(delta: float) -> void:
	_clock += delta
	# Detuned waves: one sine alone holds still at its peaks, which shows up as
	# repeated identical frames in a capture.
	var offset := sin(_clock * speed) * amplitude
	offset += sin(_clock * speed * 1.7 + 1.1) * amplitude * 0.45
	offset += sin(_clock * speed * 3.1 + 2.3) * amplitude * 0.25
	position = _home + Vector2(roundf(offset) if snap else offset, 0.0)
