class_name WorldMap
extends Node2D

signal interaction_requested(
	message: String,
	destination_map: StringName,
	destination_spawn: StringName,
	encounter_id: StringName,
	dialogue_id: StringName
)

@export var map_id: StringName = &"village"
var definition: Dictionary = {}
var world_rect := Rect2(0.0, 0.0, 640.0, 360.0)
var _spawn_points: Dictionary = {}
var _hidden_characters: Dictionary = {}
var _is_configured: bool = false

func _ready() -> void:
	configure()

func configure() -> void:
	if _is_configured:
		return
	_is_configured = true
	definition = MapContent.load_map(map_id)
	if definition.is_empty():
		push_error("Map '%s' could not be loaded." % map_id)
		return
	world_rect = Rect2(0.0, 0.0, float(definition["width"]) * MapContent.TILE_SIZE,
		float(definition["height"]) * MapContent.TILE_SIZE)
	for spawn_id in definition["spawns"]:
		var point: Array = definition["spawns"][spawn_id]
		_spawn_points[StringName(spawn_id)] = Vector2(float(point[0]), float(point[1]))
	WorldBuilder.build(self, definition)
	_spawn_interactables()
	_build_boundaries()

func has_spawn(spawn_id: StringName) -> bool:
	return _spawn_points.has(spawn_id)

func get_spawn(spawn_id: StringName) -> Vector2:
	if not has_spawn(spawn_id):
		push_error("Map '%s' has no spawn point '%s'." % [map_id, spawn_id])
		return Vector2.ZERO
	return _spawn_points[spawn_id]

func interactables() -> Array[MurimInteractable]:
	var result: Array[MurimInteractable] = []
	for child in get_children():
		if child is MurimInteractable:
			result.append(child)
	return result

func hide_character(character_name: StringName) -> void:
	if _hidden_characters.has(String(character_name)):
		return
	_hidden_characters[String(character_name)] = true
	for target in interactables():
		if target.name == character_name:
			target.available = false
			target.visible = false

func set_actor_life_paused(paused: bool) -> void:
	for child in get_children():
		var animator := child.get_node_or_null("Animator") as ActorAnimator
		if animator != null:
			animator.set_life_paused(paused)

func _spawn_interactables() -> void:
	for entry in definition.get("npcs", []):
		var target := _add_interactable(
			StringName(entry["id"]),
			Vector2(float(entry["x"]), float(entry["y"])),
			String(entry.get("message", "")),
			&"", &"",
			StringName(entry.get("encounter", "")),
			StringName(entry.get("dialogue", ""))
		)
		var sprite := ActorGraphics.attach_actor(target, String(entry.get("sprite", "player")),
			String(entry.get("facing", "down")))
		var animator := ActorAnimator.new()
		animator.name = "Animator"
		target.add_child(animator)
		animator.configure(sprite, String(entry.get("idle", "")))
	for entry in definition.get("portals", []):
		_add_interactable(
			StringName(entry["id"]),
			Vector2(float(entry["x"]), float(entry["y"])),
			String(entry.get("message", "")),
			StringName(entry.get("destination_map", "")),
			StringName(entry.get("destination_spawn", ""))
		)

func _add_interactable(
	node_name: StringName,
	at: Vector2,
	response: String,
	next_map: StringName,
	next_spawn: StringName,
	next_encounter: StringName = &"",
	dialogue_id: StringName = &""
) -> MurimInteractable:
	var target := MurimInteractable.new()
	target.name = node_name
	target.position = at
	target.message = response
	target.destination_map = next_map
	target.destination_spawn = next_spawn
	target.encounter_id = next_encounter
	target.dialogue_id = dialogue_id
	target.activated.connect(_on_interactable_activated)
	add_child(target)
	return target

func _on_interactable_activated(
	message: String,
	destination_map: StringName,
	destination_spawn: StringName,
	encounter_id: StringName,
	dialogue_id: StringName
) -> void:
	interaction_requested.emit(
		message,
		destination_map,
		destination_spawn,
		encounter_id,
		dialogue_id
	)

func _build_boundaries() -> void:
	for entry in definition.get("collision", []):
		_add_wall(
			Vector2(float(entry["x"]), float(entry["y"])),
			Vector2(float(entry["w"]), float(entry["h"]))
		)

func _add_wall(at: Vector2, dimensions: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = at
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = dimensions
	shape.shape = rectangle
	body.add_child(shape)
	add_child(body)
