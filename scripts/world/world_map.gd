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
var _spawn_points: Dictionary = {}
var _is_configured: bool = false

func _ready() -> void:
	configure()

func configure() -> void:
	if _is_configured:
		return
	_is_configured = true
	_configure_map()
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

func _configure_map() -> void:
	if map_id == &"village":
		_spawn_points = {
			&"entry": Vector2(315.0, 300.0),
			&"inn_exit": Vector2(465.0, 244.0),
		}
		_add_interactable(
			&"InstructorSeo",
			Vector2(218.0, 218.0),
			"Instructor Seo: Practice the basics before you venture beyond Qinghe.",
			&"",
			&"",
			&"",
			&"instructor_seo"
		)
		_add_interactable(
			&"InnDoor",
			Vector2(465.0, 218.0),
			"You step into the county inn.",
			&"inn",
			&"entry"
		)
		_add_interactable(
			&"RoadsideBandit",
			Vector2(320.0, 218.0),
			"A roadside bandit blocks your path!",
			&"",
			&"",
			&"qinghe_roadside_bandit",
			&"roadside_bandit"
		)
	elif map_id == &"inn":
		_spawn_points = {
			&"entry": Vector2(320.0, 280.0),
			&"village_exit": Vector2(320.0, 310.0),
		}
		_add_interactable(
			&"Innkeeper",
			Vector2(430.0, 155.0),
			"Innkeeper: Welcome. The road is quiet tonight.",
			&"",
			&""
		)
		_add_interactable(
			&"VillageDoor",
			Vector2(320.0, 310.0),
			"You step back out into Qinghe County.",
			&"village",
			&"inn_exit"
		)
	else:
		push_error("Unknown map ID '%s'." % map_id)

func _add_interactable(
	node_name: StringName,
	at: Vector2,
	response: String,
	next_map: StringName,
	next_spawn: StringName,
	next_encounter: StringName = &"",
	dialogue_id: StringName = &""
) -> void:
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
	if map_id == &"village":
		_add_wall(Vector2(320.0, 8.0), Vector2(640.0, 16.0))
		_add_wall(Vector2(8.0, 180.0), Vector2(16.0, 360.0))
		_add_wall(Vector2(632.0, 180.0), Vector2(16.0, 360.0))
		_add_wall(Vector2(320.0, 352.0), Vector2(640.0, 16.0))
		_add_wall(Vector2(400.0, 164.0), Vector2(16.0, 120.0))
		_add_wall(Vector2(548.0, 164.0), Vector2(16.0, 120.0))
		_add_wall(Vector2(473.0, 108.0), Vector2(166.0, 16.0))
		_add_wall(Vector2(423.0, 218.0), Vector2(62.0, 12.0))
		_add_wall(Vector2(523.0, 218.0), Vector2(50.0, 12.0))
	elif map_id == &"inn":
		_add_wall(Vector2(320.0, 8.0), Vector2(640.0, 16.0))
		_add_wall(Vector2(8.0, 180.0), Vector2(16.0, 360.0))
		_add_wall(Vector2(632.0, 180.0), Vector2(16.0, 360.0))
		_add_wall(Vector2(150.0, 352.0), Vector2(300.0, 16.0))
		_add_wall(Vector2(490.0, 352.0), Vector2(300.0, 16.0))

func _add_wall(at: Vector2, dimensions: Vector2) -> void:
	var body := StaticBody2D.new()
	body.position = at
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = dimensions
	shape.shape = rectangle
	body.add_child(shape)
	add_child(body)

func _draw() -> void:
	if map_id == &"village":
		_draw_village()
	elif map_id == &"inn":
		_draw_inn()

func _draw_village() -> void:
	draw_rect(Rect2(0.0, 0.0, 640.0, 360.0), Color("#536d4c"))
	for x in range(0, 640, 32):
		for y in range(70, 360, 32):
			draw_rect(Rect2(x, y, 30.0, 30.0), Color("#5d7954"))
	draw_rect(Rect2(0.0, 258.0, 640.0, 76.0), Color("#b69a70"))
	draw_rect(Rect2(400.0, 108.0, 148.0, 112.0), Color("#8b6045"))
	draw_rect(Rect2(412.0, 120.0, 124.0, 88.0), Color("#c59b67"))
	draw_rect(Rect2(438.0, 178.0, 54.0, 42.0), Color("#533a32"))
	draw_rect(Rect2(454.0, 184.0, 22.0, 36.0), Color("#a96848"))
	draw_rect(Rect2(207.0, 206.0, 22.0, 25.0), Color("#a34f42"))
	draw_rect(Rect2(211.0, 198.0, 14.0, 11.0), Color("#e3bd94"))
	draw_rect(Rect2(309.0, 207.0, 22.0, 25.0), Color("#453f4b"))
	draw_rect(Rect2(312.0, 198.0, 16.0, 12.0), Color("#bd906f"))
	draw_rect(Rect2(58.0, 285.0, 18.0, 18.0), Color("#745e41"))
	draw_rect(Rect2(566.0, 285.0, 18.0, 18.0), Color("#745e41"))

func _draw_inn() -> void:
	draw_rect(Rect2(0.0, 0.0, 640.0, 360.0), Color("#514944"))
	for x in range(16, 640, 32):
		draw_rect(Rect2(x, 24.0, 2.0, 312.0), Color("#66574b"))
	for y in range(32, 336, 32):
		draw_rect(Rect2(16.0, y, 608.0, 2.0), Color("#66574b"))
	draw_rect(Rect2(36.0, 48.0, 568.0, 22.0), Color("#765641"))
	draw_rect(Rect2(42.0, 76.0, 120.0, 58.0), Color("#8f714e"))
	draw_rect(Rect2(478.0, 76.0, 120.0, 58.0), Color("#8f714e"))
	draw_rect(Rect2(398.0, 142.0, 64.0, 32.0), Color("#9b6544"))
	draw_rect(Rect2(392.0, 134.0, 76.0, 12.0), Color("#c29a68"))
	draw_rect(Rect2(292.0, 308.0, 56.0, 20.0), Color("#a96848"))
