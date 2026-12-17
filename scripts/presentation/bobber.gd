class_name Bobber
extends Sprite2D

## Gentle vertical bob for floating things like lily pads, riding the ripples.

@export var amplitude: float = 1.4
@export var speed: float = 1.2
@export var phase: float = 0.0

var _clock: float = 0.0
var _base_y: float = 0.0


func _ready() -> void:
	_base_y = position.y
	_clock = phase


func _process(delta: float) -> void:
	Wind.advance(delta)
	_clock += delta
	position.y = _base_y + sin(_clock * speed) * amplitude
