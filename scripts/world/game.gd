extends Node2D

const WorldMapScene = preload("res://scenes/world/village.tscn")
const InnScene = preload("res://scenes/world/inn.tscn")
const PlayerScene = preload("res://scenes/characters/player.tscn")
const BattleScene = preload("res://scenes/battle/battle_screen.tscn")
const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")

@onready var _map_container: Node2D = $MapContainer
@onready var _status_label: Label = $CanvasLayer/HUD/Panel/Status
@onready var _message_label: Label = $CanvasLayer/HUD/Panel/Message

var current_map: WorldMap
var player: MurimPlayer
var silver: int = 0
var experience: int = 0
var _battle_screen
var _defeated_encounters: Dictionary = {}

func _ready() -> void:
	change_map(&"village", &"entry")

func _unhandled_input(event: InputEvent) -> void:
	if _battle_screen == null and event.is_action_pressed("interact"):
		try_interact()

func change_map(map_id: StringName, spawn_id: StringName) -> bool:
	var scenes: Dictionary = {
		&"village": WorldMapScene,
		&"inn": InnScene,
	}
	if not scenes.has(map_id):
		push_error("Cannot transition to unknown map '%s'." % map_id)
		return false

	var next_map: WorldMap = scenes[map_id].instantiate()
	next_map.configure()
	if not next_map.has_spawn(spawn_id):
		push_error("Cannot transition to '%s': spawn '%s' is missing." % [map_id, spawn_id])
		next_map.free()
		return false

	if current_map != null:
		_map_container.remove_child(current_map)
		current_map.queue_free()
	current_map = next_map
	_map_container.add_child(current_map)
	current_map.interaction_requested.connect(_on_interaction_requested)
	_apply_defeated_encounters()

	player = PlayerScene.instantiate()
	player.position = current_map.get_spawn(spawn_id)
	current_map.add_child(player)
	_status_label.text = "Qinghe County — %s" % ("Village" if map_id == &"village" else "County Inn")
	_message_label.text = "WASD / arrows: move    E / Enter: interact"
	return true

func begin_battle(encounter_id: StringName) -> bool:
	if _battle_screen != null:
		return false
	var content: Dictionary = BattleContentLoader.load_encounter(encounter_id)
	if content.is_empty():
		return false
	_battle_screen = BattleScene.instantiate() as BattleScreen
	_battle_screen.encounter_id = encounter_id
	_battle_screen.encounter_data = content
	_battle_screen.completed.connect(_on_battle_completed)
	_battle_screen.closed.connect(_on_battle_closed)
	_map_container.hide()
	player.set_physics_process(false)
	add_child(_battle_screen)
	return true

func try_interact() -> bool:
	if current_map == null or player == null:
		return false
	for target in current_map.interactables():
		if target.can_activate(player):
			target.activate()
			return true
	return false

func _on_interaction_requested(
	message: String,
	destination_map: StringName,
	destination_spawn: StringName,
	encounter_id: StringName
) -> void:
	_message_label.text = message
	if not encounter_id.is_empty():
		begin_battle(encounter_id)
	elif not destination_map.is_empty():
		change_map(destination_map, destination_spawn)

func _on_battle_completed(result: Dictionary) -> void:
	if result["outcome"] == &"victory":
		silver += result["silver"]
		experience += result["experience"]
		_defeated_encounters[_battle_screen.encounter_id] = true
		for interactable in current_map.interactables():
			if interactable.encounter_id == _battle_screen.encounter_id:
				interactable.available = false
		_message_label.text = "Victory! Earned %d silver and %d experience." % [
			result["silver"],
			result["experience"],
		]

func _on_battle_closed() -> void:
	if _battle_screen != null:
		_battle_screen.queue_free()
		_battle_screen = null
	_map_container.show()
	player.set_physics_process(true)

func _apply_defeated_encounters() -> void:
	for interactable in current_map.interactables():
		if _defeated_encounters.has(interactable.encounter_id):
			interactable.available = false
