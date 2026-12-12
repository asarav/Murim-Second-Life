class_name BattleState
extends RefCounted

var player: Dictionary
var enemy: Dictionary
var technique: Dictionary
var item: Dictionary
var item_quantity: int
var reward: Dictionary
var active_actor: StringName = &""
var outcome: StringName = &""
var round_number: int = 0
var technique_available: bool = true
var technique_uses: int = 0
var item_uses: int = 0
var log: Array[String] = []

var _turn_order: Array[StringName] = []
var _turn_index: int = 0
var _player_defending: bool = false

func _init(encounter: Dictionary) -> void:
	player = encounter["player"].duplicate(true)
	enemy = encounter["enemy"].duplicate(true)
	technique = encounter["technique"].duplicate(true)
	item = encounter["item"].duplicate(true)
	item_quantity = encounter["item_quantity"]
	technique_available = encounter.get("technique_available", true)
	reward = encounter["reward"].duplicate(true)
	player["hp"] = player.get("current_hp", player["max_hp"])
	player["energy"] = player.get("current_energy", player["max_energy"])
	enemy["hp"] = enemy["max_hp"]

func begin() -> void:
	if round_number != 0:
		return
	log.append("%s faces %s." % [player["name"], enemy["name"]])
	_start_round()
	_resolve_automatic_enemy_turns()

func can_use_technique() -> bool:
	return technique_available and outcome.is_empty() and active_actor == &"player" \
		and player["energy"] >= technique["energy_cost"]

func can_use_item() -> bool:
	return outcome.is_empty() and active_actor == &"player" \
		and item_quantity > 0 and player["hp"] < player["max_hp"]

func take_player_action(action: StringName) -> bool:
	if outcome != &"" or active_actor != &"player":
		return false

	match action:
		&"attack":
			_deal_damage(player, enemy, 0, false)
			log.append("%s attacks %s." % [player["name"], enemy["name"]])
		&"defend":
			_player_defending = true
			log.append("%s takes a guarded stance." % player["name"])
		&"technique":
			if not can_use_technique():
				return false
			player["energy"] -= technique["energy_cost"]
			_deal_damage(player, enemy, technique["power"], false)
			technique_uses += 1
			log.append("%s uses %s." % [player["name"], technique["name"]])
		&"item":
			if not can_use_item():
				return false
			var restored: int = mini(item["healing"], player["max_hp"] - player["hp"])
			player["hp"] += restored
			item_quantity -= 1
			item_uses += 1
			log.append("%s uses %s and restores %d HP." % [player["name"], item["name"], restored])
		_:
			return false

	_check_outcome()
	if outcome.is_empty():
		_advance_turn()
	return true

func result() -> Dictionary:
	var silver: int = reward["silver"] if outcome == &"victory" else 0
	var training_insight: int = reward["training_insight"] if outcome == &"victory" else 0
	return {
		"outcome": outcome,
		"silver": silver,
		"training_insight": training_insight,
		"technique_id": technique["id"],
		"technique_uses": technique_uses,
		"item_id": item["id"],
		"item_uses": item_uses,
		"current_hp": player["hp"],
		"current_energy": player["energy"],
	}

func _start_round() -> void:
	round_number += 1
	if player["speed"] >= enemy["speed"]:
		_turn_order = [&"player", &"enemy"]
	else:
		_turn_order = [&"enemy", &"player"]
	_turn_index = 0
	active_actor = _turn_order[_turn_index]

func _advance_turn() -> void:
	_turn_index += 1
	if _turn_index >= _turn_order.size():
		_start_round()
	else:
		active_actor = _turn_order[_turn_index]
	_resolve_automatic_enemy_turns()

func _resolve_automatic_enemy_turns() -> void:
	while active_actor == &"enemy" and outcome.is_empty():
		_deal_damage(enemy, player, 0, true)
		log.append("%s attacks %s." % [enemy["name"], player["name"]])
		_check_outcome()
		if not outcome.is_empty():
			return
		_turn_index += 1
		if _turn_index >= _turn_order.size():
			_start_round()
		else:
			active_actor = _turn_order[_turn_index]

func _deal_damage(
	attacker: Dictionary,
	target: Dictionary,
	technique_power: int,
	target_is_player: bool
) -> void:
	var damage: int = maxi(1, attacker["attack"] + technique_power - target["defense"])
	if target_is_player and _player_defending:
		damage = maxi(1, floori(damage / 2.0))
		_player_defending = false
	target["hp"] = maxi(0, target["hp"] - damage)
	log.append("%s takes %d damage." % [target["name"], damage])

func _check_outcome() -> void:
	if enemy["hp"] <= 0:
		outcome = &"victory"
		log.append("%s is defeated." % enemy["name"])
	elif player["hp"] <= 0:
		outcome = &"defeat"
		log.append("%s is defeated." % player["name"])
