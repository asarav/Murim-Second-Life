class_name MurimInteractable
extends Node2D

signal activated(
	message: String,
	destination_map: StringName,
	destination_spawn: StringName,
	encounter_id: StringName,
	dialogue_id: StringName
)
signal shop_activated(shop_id: StringName)
signal station_activated(station_id: StringName, kind: String)
signal harvest_activated(node_id: StringName)

@export var message: String = ""
@export var destination_map: StringName = &""
@export var destination_spawn: StringName = &""
@export var encounter_id: StringName = &""
@export var dialogue_id: StringName = &""
@export var shop_id: StringName = &""
@export var station_id: StringName = &""
@export var station_kind: String = ""
@export var harvest_node_id: StringName = &""
## Context shown by the HUD prompt when this target can be activated.
@export var prompt: String = ""
## A walk-in target opens by touching it, not only by pressing the key.
@export var walk_in: bool = false
@export var area: Vector2 = Vector2(40.0, 24.0)
var available: bool = true

func can_activate(player: MurimPlayer) -> bool:
	return available and InteractionRules.can_interact(
		player.global_position,
		player.facing,
		global_position
	)

## True when `point` stands inside the walk-in box of this target.
func contains_point(point: Vector2) -> bool:
	if not available or not walk_in:
		return false
	var half := area * 0.5
	return Rect2(global_position - half, area).has_point(point)

func activate() -> void:
	activated.emit(message, destination_map, destination_spawn, encounter_id, dialogue_id)
	if not shop_id.is_empty():
		shop_activated.emit(shop_id)
	if not station_id.is_empty():
		station_activated.emit(station_id, station_kind)
	if not harvest_node_id.is_empty():
		harvest_activated.emit(harvest_node_id)
