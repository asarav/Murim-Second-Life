class_name BattleScreen
extends Control

const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const BattleStateModel = preload("res://scripts/combat/battle_state.gd")

signal completed(result: Dictionary)
signal closed

@export var encounter_id: StringName = &""
var encounter_data: Dictionary = {}

@onready var _player_status: Label = $Panel/Margin/Content/Combatants/PlayerStatus
@onready var _enemy_status: Label = $Panel/Margin/Content/Combatants/EnemyStatus
@onready var _battle_log: Label = $Panel/Margin/Content/BattleLog
@onready var _result_label: Label = $Panel/Margin/Content/Result
@onready var _attack_button: Button = $Panel/Margin/Content/Commands/Attack
@onready var _defend_button: Button = $Panel/Margin/Content/Commands/Defend
@onready var _technique_button: Button = $Panel/Margin/Content/Commands/Technique
@onready var _item_button: Button = $Panel/Margin/Content/Commands/Item
@onready var _return_button: Button = $Panel/Margin/Content/Return

var state
var _completed_emitted: bool = false

func _ready() -> void:
	_attack_button.pressed.connect(_on_attack_pressed)
	_defend_button.pressed.connect(_on_defend_pressed)
	_technique_button.pressed.connect(_on_technique_pressed)
	_item_button.pressed.connect(_on_item_pressed)
	_return_button.pressed.connect(_on_return_pressed)
	_return_button.hide()
	_result_label.hide()
	var content := encounter_data
	if content.is_empty():
		content = BattleContentLoader.load_encounter(encounter_id)
	if content.is_empty():
		_disable_commands()
		return
	state = BattleStateModel.new(content)
	state.begin()
	_refresh()
	_emit_completion_if_finished()

func choose_action(action: StringName) -> bool:
	if state == null or not state.take_player_action(action):
		return false
	_refresh()
	_emit_completion_if_finished()
	return true

func _refresh() -> void:
	_player_status.text = "%s  HP %d/%d  Energy %d/%d" % [
		state.player["name"],
		state.player["hp"],
		state.player["max_hp"],
		state.player["energy"],
		state.player["max_energy"],
	]
	_enemy_status.text = "%s  HP %d/%d" % [
		state.enemy["name"],
		state.enemy["hp"],
		state.enemy["max_hp"],
	]
	var first_line: int = maxi(0, state.log.size() - 4)
	_battle_log.text = "\n".join(state.log.slice(first_line))
	_attack_button.disabled = not state.outcome.is_empty() or state.active_actor != &"player"
	_defend_button.disabled = _attack_button.disabled
	_technique_button.disabled = _attack_button.disabled or not state.can_use_technique()
	_item_button.disabled = _attack_button.disabled or not state.can_use_item()
	if not state.outcome.is_empty():
		var result: Dictionary = state.result()
		if state.outcome == &"victory":
			_result_label.text = "Victory! +%d silver, +%d training insight" % [
				result["silver"],
				result["training_insight"],
			]
		else:
			_result_label.text = "Defeat. You can try again."
		_result_label.show()
		_return_button.show()

func _emit_completion_if_finished() -> void:
	if state != null and not state.outcome.is_empty() and not _completed_emitted:
		_completed_emitted = true
		completed.emit(state.result())

func _disable_commands() -> void:
	_attack_button.disabled = true
	_defend_button.disabled = true
	_technique_button.disabled = true
	_item_button.disabled = true
	_result_label.text = "Battle content could not be loaded."
	_result_label.show()
	_return_button.show()

func _on_attack_pressed() -> void:
	choose_action(&"attack")

func _on_defend_pressed() -> void:
	choose_action(&"defend")

func _on_technique_pressed() -> void:
	choose_action(&"technique")

func _on_item_pressed() -> void:
	choose_action(&"item")

func _on_return_pressed() -> void:
	if state != null and not state.outcome.is_empty():
		closed.emit()
