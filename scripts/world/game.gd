extends Node2D

const WorldMapScene = preload("res://scenes/world/village.tscn")
const InnScene = preload("res://scenes/world/inn.tscn")
const PlayerScene = preload("res://scenes/characters/player.tscn")
const BattleScene = preload("res://scenes/battle/battle_screen.tscn")
const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const CharacterStateModel = preload("res://scripts/character/character_state.gd")
const ProgressionRules = preload("res://scripts/progression/progression_rules.gd")
const ProgressionContentLoader = preload("res://scripts/progression/progression_content.gd")
const SaveSlotModel = preload("res://scripts/save/save_slot.gd")
const SaveSlotStorage = preload("res://scripts/save/save_slot_storage.gd")
const DialogueContentLoader = preload("res://scripts/dialogue/dialogue_content.gd")
const DialogueRules = preload("res://scripts/dialogue/dialogue_rules.gd")
const QuestContentLoader = preload("res://scripts/quests/quest_content.gd")
const QuestRules = preload("res://scripts/quests/quest_rules.gd")
const TimelineStateModel = preload("res://scripts/timeline/timeline_state.gd")
const QUEST_ID: StringName = &"qinghe_road_toll"
const BANDIT_QUEST_OUTCOME: StringName = &"defeated_bandit"

@onready var _map_container: Node2D = $MapContainer
@onready var _status_label: Label = $CanvasLayer/HUD/Panel/Status
@onready var _message_label: Label = $CanvasLayer/HUD/Panel/Message
@onready var _save_button: Button = $CanvasLayer/HUD/Panel/Save
@onready var _load_button: Button = $CanvasLayer/HUD/Panel/Load
@onready var _training_panel: TrainingPanel = $CanvasLayer/TrainingPanel
@onready var _dialogue_panel: DialoguePanel = $CanvasLayer/DialoguePanel

var current_map: WorldMap
var player: MurimPlayer
var character_state: CharacterState
var current_save_slot: SaveSlot
var timeline_state: TimelineState
var save_slot_path: String = SaveSlotStorage.DEFAULT_PATH
var _battle_screen
var _breakthrough_definition: Dictionary = {}
var _quest_definition: Dictionary = {}
var _dialogue_definition: Dictionary = {}
var _dialogue_node: StringName = &""
var _defeated_encounters: Dictionary = {}

func _ready() -> void:
	_save_button.pressed.connect(_on_save_pressed)
	_load_button.pressed.connect(_on_load_pressed)
	_dialogue_panel.option_chosen.connect(_on_dialogue_option_chosen)
	_dialogue_panel.closed.connect(_on_dialogue_closed)
	var definition := BattleContentLoader.load_character_definition(&"young_disciple")
	if definition.is_empty():
		return
	character_state = CharacterStateModel.from_definition(definition)
	if character_state == null:
		return
	current_save_slot = SaveSlotModel.from_character_state(character_state)
	_breakthrough_definition = ProgressionContentLoader.load_breakthrough_definition(
		&"third_to_second_rate"
	)
	if _breakthrough_definition.is_empty():
		return
	_quest_definition = QuestContentLoader.load_quest(QUEST_ID)
	if _quest_definition.is_empty():
		return
	timeline_state = TimelineStateModel.empty()
	change_map(&"village", &"entry")

func _unhandled_input(event: InputEvent) -> void:
	if _battle_screen == null and not _dialogue_panel.visible \
	and event.is_action_pressed("interact"):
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
	if character_state == null:
		push_error("Cannot begin battle without current-character state.")
		return false
	var content: Dictionary = BattleContentLoader.load_encounter(encounter_id)
	if content.is_empty():
		return false
	content = BattleContentLoader.prepare_encounter(content, character_state)
	if content.is_empty():
		return false
	_battle_screen = BattleScene.instantiate() as BattleScreen
	_battle_screen.encounter_id = encounter_id
	_battle_screen.encounter_data = content
	_battle_screen.completed.connect(_on_battle_completed)
	_battle_screen.closed.connect(_on_battle_closed)
	_map_container.hide()
	_save_button.disabled = true
	_load_button.disabled = true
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
	encounter_id: StringName,
	dialogue_id: StringName
) -> void:
	_message_label.text = message
	if not dialogue_id.is_empty():
		open_dialogue(dialogue_id)
	elif not encounter_id.is_empty():
		begin_battle(encounter_id)
	elif not destination_map.is_empty():
		change_map(destination_map, destination_spawn)

func open_dialogue(dialogue_id: StringName) -> bool:
	if _battle_screen != null or _dialogue_panel.visible:
		return false
	var definition: Dictionary = DialogueContentLoader.load_definition(dialogue_id)
	if definition.is_empty():
		return false
	var start_node := DialogueRules.start_node(definition, _dialogue_context())
	if start_node.is_empty():
		push_error("Dialogue '%s' has no available start node." % dialogue_id)
		return false
	_dialogue_definition = definition
	_dialogue_node = start_node
	if player != null:
		player.set_physics_process(false)
	_present_dialogue_node()
	return true

func _present_dialogue_node() -> void:
	var nodes: Dictionary = _dialogue_definition["nodes"]
	var node: Variant = nodes.get(String(_dialogue_node))
	if not node is Dictionary:
		push_error("Dialogue node '%s' is missing." % _dialogue_node)
		_close_dialogue()
		return
	var options := DialogueRules.available_options(
		_dialogue_definition,
		_dialogue_node,
		_dialogue_context()
	)
	_dialogue_panel.present(_dialogue_definition["speaker"], node["text"], options)

func _on_dialogue_option_chosen(option_id: StringName) -> void:
	var option := DialogueRules.find_option(_dialogue_definition, _dialogue_node, option_id)
	if option.is_empty():
		push_error("Dialogue option '%s' is missing." % option_id)
		return
	var result := DialogueRules.apply_option(option, _dialogue_context())
	if not result["success"]:
		_message_label.text = result["message"]
		return
	if not String(result["message"]).is_empty():
		_message_label.text = result["message"]
	var encounter_id: StringName = result["encounter_id"]
	if not encounter_id.is_empty():
		_close_dialogue()
		begin_battle(encounter_id)
		return
	if result["open_training"]:
		_close_dialogue()
		_training_panel.open(character_state, _breakthrough_definition)
		return
	if result["close_dialogue"] or not option.has("next"):
		_close_dialogue()
		return
	_dialogue_node = StringName(option["next"])
	_present_dialogue_node()

func _dialogue_context() -> Dictionary:
	return {
		"timeline": timeline_state,
		"character": character_state,
		"quest_definitions": {String(QUEST_ID): _quest_definition},
	}

func _close_dialogue() -> void:
	_dialogue_definition = {}
	_dialogue_node = &""
	_dialogue_panel.close()
	if player != null and _battle_screen == null:
		player.set_physics_process(true)

func _on_dialogue_closed() -> void:
	_dialogue_definition = {}
	_dialogue_node = &""
	if player != null and _battle_screen == null:
		player.set_physics_process(true)

func _on_battle_completed(result: Dictionary) -> void:
	_consume_battle_items(result)
	if result["outcome"] == &"victory":
		character_state.current_hp = result["current_hp"]
		character_state.current_energy = result["current_energy"]
	else:
		character_state.current_hp = character_state.combat_stats["max_hp"]
		character_state.current_energy = character_state.combat_stats["max_energy"]
	var technique_progress: Variant = character_state.known_techniques.get(
		String(result["technique_id"])
	)
	if result["technique_uses"] > 0 \
	and technique_progress is Dictionary \
	and technique_progress.get("execution_unlocked", false):
		for _use_index in range(result["technique_uses"]):
			var progression_result: Dictionary = ProgressionRules.record_technique_use(
				character_state,
				StringName(result["technique_id"])
			)
			if not progression_result["success"]:
				push_error(progression_result["message"])
				break
	if result["outcome"] == &"victory":
		character_state.silver += result["silver"]
		character_state.training_insight += result["training_insight"]
		_defeated_encounters[_battle_screen.encounter_id] = true
		for interactable in current_map.interactables():
			if interactable.encounter_id == _battle_screen.encounter_id:
				interactable.available = false
		_message_label.text = "Victory! Earned %d silver and %d training insight." % [
			result["silver"],
			result["training_insight"],
		]
		var quest_result: Dictionary = QuestRules.record_objective(
			timeline_state,
			_quest_definition,
			BANDIT_QUEST_OUTCOME,
			character_state
		)
		if quest_result["success"]:
			_message_label.text += " " + quest_result["message"]

func _consume_battle_items(result: Dictionary) -> void:
	var item_id: String = result["item_id"]
	var item_uses: int = result["item_uses"]
	if item_uses == 0:
		return
	var available_quantity: int = character_state.inventory.get(item_id, 0)
	if item_uses > available_quantity:
		push_error("Battle consumed more '%s' items than the character owned." % item_id)
		return
	var remaining_quantity: int = available_quantity - item_uses
	if remaining_quantity == 0:
		character_state.inventory.erase(item_id)
	else:
		character_state.inventory[item_id] = remaining_quantity

func _on_battle_closed() -> void:
	if _battle_screen != null:
		_battle_screen.queue_free()
		_battle_screen = null
	_map_container.show()
	_save_button.disabled = false
	_load_button.disabled = false
	player.set_physics_process(true)

func _on_save_pressed() -> void:
	if character_state == null or current_save_slot == null:
		_message_label.text = "There is no current character to save."
		return
	current_save_slot.current_character = character_state.to_save_record()
	current_save_slot.current_timeline = timeline_state.to_save_record()
	var result: Dictionary = SaveSlotStorage.save_slot(current_save_slot, save_slot_path)
	_message_label.text = result["message"]

func _on_load_pressed() -> void:
	var result: Dictionary = SaveSlotStorage.load_slot(save_slot_path)
	if not result["success"]:
		_message_label.text = result["message"]
		return
	var loaded_slot: SaveSlot = result["slot"]
	var loaded_character := CharacterStateModel.from_save_record(loaded_slot.current_character)
	if loaded_character == null:
		_message_label.text = "The saved character could not be restored."
		return
	var loaded_timeline := TimelineStateModel.from_record(loaded_slot.current_timeline)
	if loaded_timeline == null:
		_message_label.text = "The saved timeline could not be restored."
		return
	character_state = loaded_character
	timeline_state = loaded_timeline
	current_save_slot = loaded_slot
	_training_panel.update_character(character_state)
	_message_label.text = result["message"]

func _apply_defeated_encounters() -> void:
	for interactable in current_map.interactables():
		if _defeated_encounters.has(interactable.encounter_id):
			interactable.available = false
