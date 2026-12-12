extends Node

const InteractionRules = preload("res://scripts/world/interaction_rules.gd")
const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const BattleStateModel = preload("res://scripts/combat/battle_state.gd")
const MainScene = preload("res://scenes/main.tscn")

var _failures: int = 0

func _ready() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	_test_interaction_rules()
	_test_battle_rules()
	await _test_village_to_inn_flow()
	await _test_complete_battle_flow()
	await _test_defeat_allows_retry()
	if _failures == 0:
		print("Godot tests passed.")
	else:
		printerr("Godot tests failed: %d" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)

func _test_interaction_rules() -> void:
	_expect(
		InteractionRules.can_interact(Vector2.ZERO, Vector2.RIGHT, Vector2(20.0, 0.0)),
		"nearby target in front should be interactable"
	)
	_expect(
		not InteractionRules.can_interact(Vector2.ZERO, Vector2.RIGHT, Vector2(35.0, 0.0)),
		"target outside interaction range should not be interactable"
	)
	_expect(
		not InteractionRules.can_interact(Vector2.ZERO, Vector2.RIGHT, Vector2(-20.0, 0.0)),
		"target behind the player should not be interactable"
	)
	_expect(
		not InteractionRules.can_interact(Vector2.ZERO, Vector2.ZERO, Vector2(1.0, 0.0)),
		"zero facing direction should not interact"
	)

func _test_village_to_inn_flow() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	_expect(game.current_map.map_id == &"village", "game should start in Qinghe village")
	_expect(game.current_map.has_spawn(&"entry"), "village should define its entry spawn")
	var message_label := game.get_node("CanvasLayer/HUD/Panel/Message") as Label

	game.player.position = Vector2(218.0, 248.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "facing Instructor Seo should activate the NPC")
	_expect(message_label.text.begins_with("Instructor Seo:"), "NPC interaction should show dialogue")

	game.player.position = Vector2(465.0, 248.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "facing the village inn door should activate it")
	_expect(game.current_map.map_id == &"inn", "village door should transition into the inn")

	game.player.position = Vector2(430.0, 185.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "facing the innkeeper should activate the NPC")
	_expect(message_label.text.begins_with("Innkeeper:"), "innkeeper interaction should show dialogue")

	game.player.position = Vector2(320.0, 280.0)
	game.player.facing = Vector2.DOWN
	_expect(game.try_interact(), "inn exit should be in range and in front of the player")
	_expect(game.current_map.map_id == &"village", "inn door should return to the village")

	game.queue_free()
	await get_tree().process_frame

func _test_battle_rules() -> void:
	var encounter := BattleContentLoader.load_encounter(&"qinghe_roadside_bandit")
	_expect(not encounter.is_empty(), "battle content should load all stable-ID references")
	var state := BattleStateModel.new(encounter)
	state.begin()
	_expect(state.active_actor == &"player", "higher speed should give the player the first turn")
	_expect(state.take_player_action(&"attack"), "player should be able to attack")
	_expect(state.enemy["hp"] == 19, "attack damage should use attack minus defense")
	_expect(state.player["hp"] == 38, "enemy should counter after the player action")

	_expect(state.take_player_action(&"defend"), "player should be able to defend")
	_expect(state.player["hp"] == 36, "defend should halve the next hit, rounded down")
	_expect(state.take_player_action(&"technique"), "player should be able to use a technique")
	_expect(state.player["energy"] == 3, "technique should spend its authored energy cost")
	_expect(state.enemy["hp"] == 6, "technique power should increase damage")

	_expect(state.can_use_item(), "healing item should be available when injured")
	_expect(state.take_player_action(&"item"), "player should be able to use a healing item")
	_expect(state.player["hp"] == 38, "healing should restore the authored amount up to max HP")
	_expect(state.item_quantity == 0, "item use should consume encounter quantity")
	_expect(not state.can_use_item(), "consumed item should no longer be available")

	var odd_damage_encounter: Dictionary = encounter.duplicate(true)
	odd_damage_encounter["enemy"]["attack"] = 5
	var odd_damage_state := BattleStateModel.new(odd_damage_encounter)
	odd_damage_state.begin()
	_expect(odd_damage_state.take_player_action(&"defend"), "defend should be available on the first turn")
	_expect(odd_damage_state.player["hp"] == 41, "defend should round half damage down")

	var insufficient_energy_state := BattleStateModel.new(encounter)
	insufficient_energy_state.begin()
	insufficient_energy_state.player["energy"] = 0
	_expect(
		not insufficient_energy_state.take_player_action(&"technique"),
		"technique should be rejected when energy is insufficient"
	)
	_expect(
		insufficient_energy_state.enemy["hp"] == 25,
		"rejected actions should not advance or mutate the encounter"
	)

	var tie_encounter: Dictionary = encounter.duplicate(true)
	tie_encounter["player"]["speed"] = tie_encounter["enemy"]["speed"]
	var tie_state := BattleStateModel.new(tie_encounter)
	tie_state.begin()
	_expect(tie_state.active_actor == &"player", "the player should win speed ties")

	var weak_enemy_encounter: Dictionary = encounter.duplicate(true)
	weak_enemy_encounter["enemy"]["max_hp"] = 1
	var victory_state := BattleStateModel.new(weak_enemy_encounter)
	victory_state.begin()
	_expect(victory_state.take_player_action(&"attack"), "winning attack should resolve")
	_expect(victory_state.outcome == &"victory", "defeating the enemy should win the encounter")
	_expect(victory_state.result()["silver"] == 15, "victory should grant authored silver")

	var fast_enemy_encounter: Dictionary = encounter.duplicate(true)
	fast_enemy_encounter["player"]["speed"] = 4
	var fast_enemy_state := BattleStateModel.new(fast_enemy_encounter)
	fast_enemy_state.begin()
	_expect(fast_enemy_state.active_actor == &"player", "faster enemy should act before the player")
	_expect(fast_enemy_state.player["hp"] == 38, "faster enemy should attack before player input")

	var defeat_encounter: Dictionary = encounter.duplicate(true)
	defeat_encounter["player"]["max_hp"] = 1
	var defeat_state := BattleStateModel.new(defeat_encounter)
	defeat_state.begin()
	_expect(defeat_state.take_player_action(&"defend"), "player should act before the slower enemy")
	_expect(defeat_state.outcome == &"defeat", "zero player HP should end in defeat")
	_expect(defeat_state.result()["silver"] == 0, "defeat should not grant victory rewards")

func _test_complete_battle_flow() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.player.position = Vector2(320.0, 248.0)
	game.player.facing = Vector2.UP
	var interact_event := InputEventAction.new()
	interact_event.action = &"interact"
	interact_event.pressed = true
	game._unhandled_input(interact_event)
	_expect(game._battle_screen != null, "battle initiation should show the battle interface")
	_expect(not game.player.is_physics_processing(), "exploration input should pause during battle")

	var battle: Node = game._battle_screen
	battle.get_node("Panel/Margin/Content/Commands/Attack").pressed.emit()
	_expect(battle.state.enemy["hp"] == 19, "attack button should apply its command")
	battle.get_node("Panel/Margin/Content/Commands/Item").pressed.emit()
	_expect(battle.state.item_quantity == 0, "item button should consume the healing item")
	battle.get_node("Panel/Margin/Content/Commands/Technique").pressed.emit()
	_expect(battle.state.player["energy"] == 3, "technique button should spend energy")
	battle.get_node("Panel/Margin/Content/Commands/Attack").pressed.emit()
	_expect(battle.state.outcome == &"victory", "attack button should finish the encounter")
	_expect(battle.state.outcome == &"victory", "encounter should reach its victory result")
	_expect(game.silver == 15 and game.experience == 20, "victory rewards should reach the game session")

	var return_button := battle.get_node("Panel/Margin/Content/Return") as Button
	return_button.pressed.emit()
	await get_tree().process_frame
	_expect(game._battle_screen == null, "return command should close the battle screen")
	_expect(game.player.is_physics_processing(), "returning should resume exploration")
	var bandit := game.current_map.get_node("RoadsideBandit") as MurimInteractable
	_expect(not bandit.available, "victory should disable this encounter for the session")
	game.player.position = Vector2(465.0, 248.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "player should be able to leave after victory")
	game.player.position = Vector2(320.0, 280.0)
	game.player.facing = Vector2.DOWN
	_expect(game.try_interact(), "player should be able to return to the village")
	bandit = game.current_map.get_node("RoadsideBandit") as MurimInteractable
	_expect(not bandit.available, "victory should remain recorded after changing maps")
	_expect(game.silver == 15 and game.experience == 20, "rewards should remain for the current session")
	game.queue_free()
	await get_tree().process_frame

func _test_defeat_allows_retry() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.player.position = Vector2(320.0, 248.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "bandit should start the encounter for a defeat test")
	var battle: Node = game._battle_screen
	battle.state.player["hp"] = 1
	_expect(battle.choose_action(&"attack"), "player action should advance to the enemy turn")
	_expect(battle.state.outcome == &"defeat", "enemy attack should be able to defeat the player")
	_expect(game.silver == 0 and game.experience == 0, "defeat should grant no rewards")
	battle.get_node("Panel/Margin/Content/Return").pressed.emit()
	await get_tree().process_frame

	var bandit := game.current_map.get_node("RoadsideBandit") as MurimInteractable
	_expect(bandit.available, "defeat should leave the encounter available")
	_expect(game.try_interact(), "player should be able to retry after defeat")
	_expect(game._battle_screen != null, "retry should reopen the battle interface")
	game.queue_free()
	await get_tree().process_frame

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	printerr("FAIL: %s" % message)
	_failures += 1
