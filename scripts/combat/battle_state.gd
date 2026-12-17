class_name BattleState
extends RefCounted

const StatusRules = preload("res://scripts/status/status_rules.gd")
const DEFAULT_STYLE := {
	"id": "", "name": "Basic", "power_modifier": 0, "accuracy": 100, "speed_modifier": 0,
}

var player: Dictionary
var enemy: Dictionary
var technique: Dictionary
var item: Dictionary
var item_quantity: int
var battle_items: Array = []
var technique_lock_reason: String = "Technique is not unlocked."
var reward: Dictionary
var style: Dictionary = DEFAULT_STYLE.duplicate(true)
var glean_technique_id: String = ""
var status_definitions: Dictionary = {}
var active_actor: StringName = &""
var outcome: StringName = &""
var round_number: int = 0
var technique_available: bool = true
var technique_uses: int = 0
var item_uses: int = 0
var item_uses_by_id: Dictionary = {}
var last_enemy_guarded: bool = false
var log: Array[String] = []

var _turn_order: Array[StringName] = []
var _turn_index: int = 0
var _rng := RandomNumberGenerator.new()

func _init(encounter: Dictionary) -> void:
	player = encounter["player"].duplicate(true)
	enemy = encounter["enemy"].duplicate(true)
	technique = encounter["technique"].duplicate(true)
	item = encounter["item"].duplicate(true)
	item_quantity = encounter["item_quantity"]
	technique_available = encounter.get("technique_available", true)
	technique_lock_reason = String(encounter.get("technique_lock_reason", "Technique is not unlocked."))
	battle_items = encounter.get("battle_items", []).duplicate(true)
	if battle_items.is_empty():
		battle_items = [{
			"id": String(item.get("id", "")),
			"name": String(item.get("name", "Item")),
			"icon": String(item.get("icon", "")),
			"quantity": item_quantity,
			"effect": item.get("effect", {}).duplicate(true),
		}]
	reward = encounter["reward"].duplicate(true)
	status_definitions = encounter.get("status_definitions", {}).duplicate(true)
	style = encounter.get("style", DEFAULT_STYLE).duplicate(true)
	glean_technique_id = String(encounter.get("glean_technique_id", ""))
	_rng.seed = 20261216
	player["hp"] = player.get("current_hp", player["max_hp"])
	player["qi"] = player.get("current_qi", player["max_qi"])
	enemy["hp"] = enemy["max_hp"]
	player["statuses"] = player.get("statuses", []).duplicate(true)
	enemy["statuses"] = enemy.get("statuses", []).duplicate(true)

func begin() -> void:
	if round_number != 0:
		return
	log.append("%s faces %s." % [player["name"], enemy["name"]])
	_start_round()
	_enter_current_turn()

func can_use_technique() -> bool:
	return technique_unavailable_reason().is_empty()

func technique_unavailable_reason() -> String:
	if outcome != &"" or active_actor != &"player":
		return "Not your turn."
	if not technique_available:
		return technique_lock_reason if not technique_lock_reason.is_empty() else "Technique is not unlocked."
	if player["qi"] < int(technique.get("qi_cost", 0)):
		return "Not enough Qi."
	if player["hp"] <= int(technique.get("hp_cost", 0)):
		return "Not enough HP."
	return ""

func can_use_item() -> bool:
	return outcome.is_empty() and active_actor == &"player" \
		and item_quantity > 0 and _item_needed()

## Battle-usable items the disciple owns, with a reason when one cannot be used.
func item_options() -> Array:
	var options: Array[Dictionary] = []
	for entry in battle_items:
		var entry_id := String(entry.get("id", ""))
		var quantity := int(entry.get("quantity", 0))
		var reason := ""
		if quantity <= 0:
			reason = "None left."
		elif not _item_needed_for(entry.get("effect", {})):
			reason = "Not needed now."
		options.append({
			"id": entry_id,
			"name": String(entry.get("name", entry_id)),
			"icon": String(entry.get("icon", "")),
			"quantity": quantity,
			"reason": reason,
		})
	return options

func has_usable_item() -> bool:
	for option in item_options():
		if String(option["reason"]).is_empty():
			return true
	return false

func _select_item(item_id: String) -> bool:
	for entry in battle_items:
		if String(entry.get("id", "")) != item_id:
			continue
		if int(entry.get("quantity", 0)) <= 0:
			return false
		item = {
			"id": item_id,
			"name": String(entry.get("name", item_id)),
			"effect": entry.get("effect", {}).duplicate(true),
		}
		item_quantity = int(entry["quantity"])
		return true
	return false

func _item_needed_for(effect: Dictionary) -> bool:
	var kind := String(effect.get("kind", ""))
	match kind:
		"heal_hp":
			return player["hp"] < player["max_hp"]
		"restore_qi":
			return player["qi"] < player["max_qi"]
		"cure_poison":
			return player["hp"] < player["max_hp"] or _has_status(player, "poison")
		_:
			return false

func _item_needed() -> bool:
	return _item_needed_for(item.get("effect", {}))

func _has_status(actor: Dictionary, status_id: String) -> bool:
	for entry in actor.get("statuses", []):
		if entry is Dictionary and String(entry.get("id", "")) == status_id:
			return true
	return false

func take_player_action(action: StringName, item_id: String = "") -> bool:
	## Deterministic convenience wrapper used by headless tests: resolves the
	## player's action and, if the fight continues, the enemy's answer.
	if not take_player_action_only(action, item_id):
		return false
	if outcome.is_empty() and active_actor == &"enemy":
		take_enemy_turn()
	return true

func take_player_action_only(action: StringName, item_id: String = "") -> bool:
	if outcome != &"" or active_actor != &"player":
		return false

	match action:
		&"attack":
			var attack_accuracy := clampi(int(style.get("accuracy", 100)), 1, 100)
			if attack_accuracy >= 100 or _rng.randi_range(1, 100) <= attack_accuracy:
				_deal_damage(player, enemy, int(style.get("power_modifier", 0)))
				log.append("%s attacks %s." % [player["name"], enemy["name"]])
			else:
				log.append("%s's attack misses %s." % [player["name"], enemy["name"]])
		&"defend":
			log.append("%s takes a guarded stance." % player["name"])
			_apply_status(player, "guard", 0)
		&"technique":
			if not can_use_technique():
				return false
			var qi_cost := int(technique.get("qi_cost", 0))
			var hp_cost := int(technique.get("hp_cost", 0))
			player["qi"] -= qi_cost
			if hp_cost > 0:
				player["hp"] = maxi(1, player["hp"] - hp_cost)
				log.append("%s's %s costs %d HP." % [player["name"], technique["name"], hp_cost])
			var technique_accuracy := clampi(int(technique.get("accuracy", 100)), 1, 100)
			var technique_hit := technique_accuracy >= 100 \
				or _rng.randi_range(1, 100) <= technique_accuracy
			technique_uses += 1
			log.append("%s uses %s." % [player["name"], technique["name"]])
			if technique_hit:
				_deal_damage(player, enemy, technique["power"])
				if enemy["hp"] > 0:
					_apply_status_entries(player, enemy, technique.get("status_effects", []))
			else:
				log.append("%s's %s misses %s." % [
					player["name"], technique["name"], enemy["name"],
				])
		&"item":
			if not item_id.is_empty() and not _select_item(item_id):
				return false
			if not can_use_item():
				return false
			_use_item()
		_:
			return false

	_check_outcome()
	if outcome.is_empty():
		_end_actor_turn(&"player")
		_advance_turn_cursor()
	return true

## Resolve only the enemy's turn. The battle screen calls this at the enemy's
## impact frame so HP, Qi and the log update when the blow lands.
func take_enemy_turn() -> Dictionary:
	var before_player: int = player["hp"]
	var before_enemy: int = enemy["hp"]
	last_enemy_guarded = false
	if outcome.is_empty() and active_actor == &"enemy":
		_enter_current_turn()
	return {
		"guarded": last_enemy_guarded,
		"player_damage": maxi(0, before_player - int(player["hp"])),
		"enemy_damage": maxi(0, before_enemy - int(enemy["hp"])),
		"outcome": outcome,
	}

func _use_item() -> void:
	var effect: Dictionary = item["effect"]
	var kind := String(effect.get("kind", "heal_hp"))
	var amount := int(effect.get("amount", 0))
	match kind:
		"restore_qi":
			var restored_qi: int = mini(amount, player["max_qi"] - player["qi"])
			player["qi"] += restored_qi
			log.append("%s uses %s and restores %d Qi." % [
				player["name"], item["name"], restored_qi,
			])
		"cure_poison":
			var cleared := StatusRules.remove(player["statuses"], "poison")
			var restored_hp: int = mini(amount, player["max_hp"] - player["hp"])
			player["hp"] += restored_hp
			if cleared and restored_hp > 0:
				log.append("%s uses %s. Poison cleared and %d HP restored." % [
					player["name"], item["name"], restored_hp,
				])
			elif cleared:
				log.append("%s uses %s. Poison cleared." % [player["name"], item["name"]])
			else:
				log.append("%s uses %s and restores %d HP." % [
					player["name"], item["name"], restored_hp,
				])
		_:
			var restored: int = mini(amount, player["max_hp"] - player["hp"])
			player["hp"] += restored
			log.append("%s uses %s and restores %d HP." % [
				player["name"], item["name"], restored,
			])
	item_quantity -= 1
	item_uses += 1
	var used_id := String(item.get("id", ""))
	item_uses_by_id[used_id] = int(item_uses_by_id.get(used_id, 0)) + 1
	for entry in battle_items:
		if String(entry.get("id", "")) == used_id:
			entry["quantity"] = maxi(0, int(entry.get("quantity", 0)) - 1)
			break

func result() -> Dictionary:
	var silver: int = reward["silver"] if outcome == &"victory" else 0
	var training_insight: int = reward["training_insight"] if outcome == &"victory" else 0
	var gleaned := ""
	if outcome == &"victory" and technique_uses > 0 and not glean_technique_id.is_empty():
		gleaned = glean_technique_id
	return {
		"outcome": outcome,
		"silver": silver,
		"training_insight": training_insight,
		"technique_id": technique["id"],
		"technique_uses": technique_uses,
		"item_id": item["id"],
		"item_uses": item_uses,
		"item_uses_by_id": item_uses_by_id.duplicate(true),
		"current_hp": player["hp"],
		"current_qi": player["qi"],
		"gleaned_technique_id": gleaned,
	}

func _start_round() -> void:
	round_number += 1
	if player["speed"] >= enemy["speed"]:
		_turn_order = [&"player", &"enemy"]
	else:
		_turn_order = [&"enemy", &"player"]
	_turn_index = 0
	active_actor = _turn_order[_turn_index]

func _advance_turn_cursor() -> void:
	_turn_index += 1
	if _turn_index >= _turn_order.size():
		_start_round()
	else:
		active_actor = _turn_order[_turn_index]

func _enter_current_turn() -> void:
	while outcome.is_empty():
		_tick_turn_start(active_actor)
		_check_outcome()
		if not outcome.is_empty():
			return
		if active_actor == &"enemy":
			_enemy_take_turn()
			_check_outcome()
			if not outcome.is_empty():
				return
			_end_actor_turn(&"enemy")
			_advance_turn_cursor()
		else:
			return

func _enemy_take_turn() -> void:
	var guarded := _deal_damage(enemy, player, 0)
	last_enemy_guarded = guarded
	log.append("%s attacks %s." % [enemy["name"], player["name"]])
	if player["hp"] > 0 and not guarded:
		_apply_status_entries(enemy, player, enemy.get("attack_status_effects", []))

func _tick_turn_start(actor_id: StringName) -> void:
	var actor: Dictionary = _actor(actor_id)
	var tick: Dictionary = StatusRules.turn_damage(
		actor.get("statuses", []),
		status_definitions
	)
	var total := int(tick["damage"])
	if total <= 0:
		return
	for event in tick["events"]:
		log.append("%s suffers %d damage from %s." % [
			actor["name"], int(event["amount"]), String(event["name"]),
		])
	actor["hp"] = maxi(0, actor["hp"] - total)

func _end_actor_turn(actor_id: StringName) -> void:
	var actor: Dictionary = _actor(actor_id)
	var expired: Array = StatusRules.end_turn(
		actor.get("statuses", []),
		status_definitions
	)
	for event in expired:
		log.append("%s's %s fades." % [actor["name"], String(event["name"])])

func _apply_status(actor: Dictionary, status_id: String, turns_override: int) -> void:
	if not status_definitions.has(status_id):
		push_error("Battle is missing status definition '%s'." % status_id)
		return
	var definition: Dictionary = status_definitions[status_id]
	var result: Dictionary = StatusRules.apply(
		actor.get("statuses", []),
		definition,
		turns_override
	)
	if not result.get("success", false):
		push_error(String(result.get("message", "Status effect could not be applied.")))
		return
	log.append("%s: %s" % [actor["name"], String(result["message"])])

func _apply_status_entries(source: Dictionary, opponent: Dictionary, entries: Array) -> void:
	for entry in entries:
		if not entry is Dictionary:
			continue
		var actor: Dictionary = source \
			if String(entry.get("target", "")) == "self" else opponent
		_apply_status(actor, String(entry.get("status_id", "")), int(entry.get("duration", 0)))

func _actor(actor_id: StringName) -> Dictionary:
	return player if actor_id == &"player" else enemy

func _deal_damage(
	attacker: Dictionary,
	target: Dictionary,
	technique_power: int
) -> bool:
	var outgoing: int = StatusRules.outgoing_modifier(
		attacker.get("statuses", []),
		status_definitions
	)
	var damage: int = maxi(1, int(attacker["attack"]) + technique_power + outgoing
		- int(target["defense"]))
	var guarded := false
	var percent: int = StatusRules.incoming_damage_percent(
		target.get("statuses", []),
		status_definitions
	)
	if percent < 100:
		guarded = true
		damage = maxi(1, floori(damage * float(percent) / 100.0))
		var consumed: Array[String] = StatusRules.consume_on_hit(
			target.get("statuses", []),
			status_definitions
		)
		for status_name in consumed:
			log.append("%s's %s absorbs part of the blow." % [target["name"], status_name])
	target["hp"] = maxi(0, target["hp"] - damage)
	log.append("%s takes %d damage." % [target["name"], damage])
	return guarded

func _check_outcome() -> void:
	if enemy["hp"] <= 0:
		outcome = &"victory"
		log.append("%s is defeated." % enemy["name"])
	elif player["hp"] <= 0:
		outcome = &"defeat"
		log.append("%s is defeated." % player["name"])
