class_name MurimInteractable
extends Node2D

signal activated(
	message: String,
	destination_map: StringName,
	destination_spawn: StringName,
	encounter_id: StringName,
	interaction_id: StringName
)

@export var message: String = ""
@export var destination_map: StringName = &""
@export var destination_spawn: StringName = &""
@export var encounter_id: StringName = &""
@export var interaction_id: StringName = &""
var available: bool = true

func can_activate(player: MurimPlayer) -> bool:
	return available and InteractionRules.can_interact(
		player.global_position,
		player.facing,
		global_position
	)

func activate() -> void:
	activated.emit(message, destination_map, destination_spawn, encounter_id, interaction_id)
