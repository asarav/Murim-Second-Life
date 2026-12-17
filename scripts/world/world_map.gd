class_name WorldMap
extends Node2D

signal interaction_requested(
	message: String,
	destination_map: StringName,
	destination_spawn: StringName,
	encounter_id: StringName,
	dialogue_id: StringName
)
signal enemy_contact(enemy: RoamingEnemy)
signal shop_requested(shop_id: StringName)
signal station_requested(station_id: StringName, kind: String)
signal harvest_requested(node_id: StringName)

@export var map_id: StringName = &"village"
var definition: Dictionary = {}
var world_rect := Rect2(0.0, 0.0, 640.0, 360.0)
var player: MurimPlayer
var _spawn_points: Dictionary = {}
var _hidden_characters: Dictionary = {}
var _harvest_definitions: Dictionary = {}
var _is_configured: bool = false
var _portal_cooldown: float = 0.0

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
	_spawn_enemies()
	_build_boundaries()

func has_spawn(spawn_id: StringName) -> bool:
	return _spawn_points.has(spawn_id)

func get_spawn(spawn_id: StringName) -> Vector2:
	if not has_spawn(spawn_id):
		push_error("Map '%s' has no spawn point '%s'." % [map_id, spawn_id])
		return Vector2.ZERO
	return _spawn_points[spawn_id]

func set_player(walker: MurimPlayer) -> void:
	player = walker
	for target in interactables():
		if target is RoamingEnemy:
			target.player = walker

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not player.is_physics_processing():
		_hide_bubbles()
		return
	_portal_cooldown = maxf(0.0, _portal_cooldown - delta)
	_update_bubbles()
	for target in interactables():
		if not target is MurimInteractable:
			continue
		if target.contains_point(player.global_position):
			if _portal_cooldown <= 0.0:
				_portal_cooldown = 0.6
				target.activate()
			return
		# A walk-in door sits inside the building's front wall, so a player who
		# steps up to it would hide behind the house art. Lift the player above
		# the building near the threshold.
		if target.walk_in:
			var reveal: Vector2 = Vector2(target.area) * 0.5 + Vector2(34.0, 34.0)
			if Rect2(target.global_position - reveal, reveal * 2.0) 			.has_point(player.global_position):
				player.z_index = 2
				return
	player.z_index = 0

func _update_bubbles() -> void:
	for target in interactables():
		var bubble := target.get_node_or_null("Bubble") as Label
		if bubble == null:
			continue
		var nearby: bool = target.global_position.distance_to(player.global_position) <= 48.0
		var near: bool = target.available and nearby
		bubble.visible = near
		if near:
			bubble.text = "E" if target.can_activate(player) else "…"

func _hide_bubbles() -> void:
	for target in interactables():
		var bubble := target.get_node_or_null("Bubble") as Label
		if bubble != null:
			bubble.visible = false

## Every node the player can talk to, touch or fight. NPCs and doors are
## `MurimInteractable` nodes; roaming enemies are `CharacterBody2D` bodies that
## answer the same calls.
func interactables() -> Array:
	var result: Array = []
	for child in get_children():
		if child is MurimInteractable or child is RoamingEnemy:
			result.append(child)
	return result

func enemies() -> Array[RoamingEnemy]:
	var result: Array[RoamingEnemy] = []
	for child in get_children():
		if child is RoamingEnemy:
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
			if target is RoamingEnemy:
				target.stop()

func set_actor_life_paused(paused: bool) -> void:
	for child in get_children():
		var animator := child.get_node_or_null("Animator") as ActorAnimator
		if animator != null:
			animator.set_life_paused(paused)

## Shows only the harvest spots that are ready today. A gathered spot hides
## until its respawn day, then returns when time passes or the map reloads.
func refresh_harvest_nodes(character: CharacterState, current_day: int) -> void:
	for target in interactables():
		if not target is MurimInteractable:
			continue
		var node_id := String(target.harvest_node_id)
		if node_id.is_empty():
			continue
		var definition: Dictionary = _harvest_definitions.get(node_id, {})
		if definition.is_empty():
			continue
		var ready := HarvestRules.available(character, definition, current_day)
		target.available = ready
		target.visible = ready

func _spawn_interactables() -> void:
	for entry in definition.get("npcs", []):
		var target := _add_interactable(
			StringName(entry["id"]),
			Vector2(float(entry["x"]), float(entry["y"])),
			String(entry.get("message", "")),
			&"", &"",
			StringName(entry.get("encounter", "")),
			StringName(entry.get("dialogue", "")),
			false, Vector2(40.0, 24.0), String(entry.get("prompt", ""))
		)
		var sprite := ActorGraphics.attach_actor(target, String(entry.get("sprite", "player")),
			String(entry.get("facing", "down")))
		var animator := ActorAnimator.new()
		animator.name = "Animator"
		target.add_child(animator)
		animator.configure(sprite, String(entry.get("idle", "")))
		_add_npc_body(target)
		_add_bubble(target)
		if entry.has("shop_id"):
			target.shop_id = StringName(entry["shop_id"])
			target.shop_activated.connect(_on_shop_activated)
	for entry in definition.get("portals", []):
		_add_interactable(
			StringName(entry["id"]),
			Vector2(float(entry["x"]), float(entry["y"])),
			String(entry.get("message", "")),
			StringName(entry.get("destination_map", "")),
			StringName(entry.get("destination_spawn", "")),
			&"", &"",
			bool(entry.get("walk_in", false)),
			Vector2(float(entry.get("area", [40.0, 24.0])[0]),
				float(entry.get("area", [40.0, 24.0])[1])),
			String(entry.get("prompt", ""))
		)
	for entry in definition.get("stations", []):
		var station := _add_interactable(
			StringName(entry["id"]),
			Vector2(float(entry["x"]), float(entry["y"])),
			String(entry.get("message", "")),
			&"", &"", &"", &"", false, Vector2(40.0, 24.0),
			String(entry.get("prompt", ""))
		)
		station.station_id = StringName(entry.get("id", ""))
		station.station_kind = String(entry.get("kind", ""))
		_add_prop_sprite(station, String(entry.get("sprite", "")))
		station.station_activated.connect(_on_station_activated)
	for entry in definition.get("harvest_nodes", []):
		_harvest_definitions[String(entry["id"])] = entry
		var harvest_node := _add_interactable(
			StringName(entry["id"]),
			Vector2(float(entry["x"]), float(entry["y"])),
			String(entry.get("message", "")),
			&"", &"", &"", &"", false, Vector2(40.0, 24.0),
			String(entry.get("prompt", ""))
		)
		harvest_node.harvest_node_id = StringName(entry.get("id", ""))
		_add_prop_sprite(harvest_node, String(entry.get("sprite", "herb_patch")))
		harvest_node.harvest_activated.connect(_on_harvest_activated)

func _add_npc_body(target: Node2D) -> void:
	## A small solid footprint so the player cannot walk through a person.
	var body := StaticBody2D.new()
	body.name = "Body"
	body.position = Vector2(0.0, -4.0)
	body.collision_layer = 1
	body.collision_mask = 1
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = Vector2(12.0, 8.0)
	shape.shape = box
	body.add_child(shape)
	target.add_child(body)

func _add_bubble(target: Node2D) -> void:
	## World-space interaction cue above a person or roaming enemy.
	var bubble := Label.new()
	bubble.name = "Bubble"
	bubble.text = "E"
	bubble.position = Vector2(-8.0, -78.0)
	bubble.size = Vector2(16.0, 16.0)
	bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bubble.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bubble.add_theme_font_size_override("font_size", 11)
	bubble.add_theme_color_override("font_color", Color("#fff4d8"))
	bubble.add_theme_color_override("font_outline_color", Color("#1b110d"))
	bubble.add_theme_constant_override("outline_size", 3)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.z_index = 7
	bubble.visible = false
	target.add_child(bubble)

func _add_prop_sprite(target: MurimInteractable, kind: String) -> void:
	if kind.is_empty():
		return
	var texture := LitTexture.wrap("res://assets/props/%s.png" % kind)
	if texture == null:
		push_warning("Unknown prop '%s' for interactable '%s'." % [kind, target.name])
		return
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = texture
	sprite.centered = false
	var size := texture.get_size()
	sprite.offset = Vector2(-size.x * 0.5, -size.y)
	target.add_child(sprite)

func _on_shop_activated(shop_id: StringName) -> void:
	shop_requested.emit(shop_id)

func _on_station_activated(station_id: StringName, kind: String) -> void:
	station_requested.emit(station_id, kind)

func _on_harvest_activated(node_id: StringName) -> void:
	harvest_requested.emit(node_id)

func _spawn_enemies() -> void:
	for entry in definition.get("enemies", []):
		var enemy := RoamingEnemy.new()
		enemy.name = StringName(entry["id"])
		enemy.position = Vector2(float(entry["x"]), float(entry["y"]))
		enemy.sprite_id = String(entry.get("sprite", "bandit"))
		enemy.idle_action = String(entry.get("idle", ""))
		enemy.message = String(entry.get("message", ""))
		enemy.encounter_id = StringName(entry.get("encounter", ""))
		enemy.dialogue_id = StringName(entry.get("dialogue", ""))
		enemy.prompt = String(entry.get("prompt", ""))
		enemy.aggro = float(entry.get("aggro", 110.0))
		enemy.contact = float(entry.get("contact", 14.0))
		enemy.speed = float(entry.get("speed", 52.0))
		enemy.post_radius = float(entry.get("post_radius", 22.0))
		enemy.activated.connect(_on_interactable_activated)
		enemy.contact_started.connect(_on_enemy_contact)
		add_child(enemy)
		_add_bubble(enemy)

func _add_interactable(
	node_name: StringName,
	at: Vector2,
	response: String,
	next_map: StringName,
	next_spawn: StringName,
	next_encounter: StringName = &"",
	dialogue_id: StringName = &"",
	touch: bool = false,
	touch_area: Vector2 = Vector2(40.0, 24.0),
	prompt: String = ""
) -> MurimInteractable:
	var target := MurimInteractable.new()
	target.name = node_name
	target.position = at
	target.message = response
	target.prompt = prompt
	target.destination_map = next_map
	target.destination_spawn = next_spawn
	target.encounter_id = next_encounter
	target.dialogue_id = dialogue_id
	target.walk_in = touch
	target.area = touch_area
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

func _on_enemy_contact(enemy: RoamingEnemy) -> void:
	enemy_contact.emit(enemy)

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
