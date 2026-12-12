extends Node

const InteractionRules = preload("res://scripts/world/interaction_rules.gd")
const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const BattleStateModel = preload("res://scripts/combat/battle_state.gd")
const CharacterStateModel = preload("res://scripts/character/character_state.gd")
const SaveSlotModel = preload("res://scripts/save/save_slot.gd")
const SaveSlotStorage = preload("res://scripts/save/save_slot_storage.gd")
const ProgressionRules = preload("res://scripts/progression/progression_rules.gd")
const MainScene = preload("res://scenes/main.tscn")

var _failures: int = 0

func _ready() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	_test_interaction_rules()
	_test_battle_rules()
	_test_character_state_contract()
	_test_save_slot_contract()
	_test_progression_rules()
	_test_first_breakthrough()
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
	var training_panel: Control = game.get_node("CanvasLayer/TrainingPanel")
	_expect(training_panel.visible, "Instructor Seo interaction should open training")
	training_panel.get_node("Window/Close").pressed.emit()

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
	encounter["item_quantity"] = 1
	encounter["technique_available"] = true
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
	_expect(state.item_uses == 1, "battle result should track consumed inventory items")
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
	_expect(
		victory_state.result()["training_insight"] == 20,
		"victory should grant training insight rather than character experience"
	)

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

func _test_character_state_contract() -> void:
	var state := _load_starting_character_state()
	_expect(state != null, "character definition should initialize progression state")
	if state == null:
		return
	_expect(state.realm_id == &"third_rate", "new character should begin in the authored realm")
	_expect(state.attributes["comprehension"] == 4, "core attributes should load from stable content")
	_expect(state.known_techniques.is_empty(), "new character should not start with learned techniques")

	state.attributes["strength"] = 6
	state.known_techniques["straight_palm"] = {
		"comprehension": 45,
		"mastery": 20,
		"execution_unlocked": false,
	}
	state.equipment["weapon_id"] = "training_staff"
	state.inventory["healing_pill"] = 2
	state.silver = 15
	state.training_insight = 3
	var saved_record: Dictionary = state.to_save_record()
	var json_record: Variant = JSON.parse_string(JSON.stringify(saved_record))
	_expect(json_record is Dictionary, "character record should encode as a JSON object")
	if not json_record is Dictionary:
		return
	var restored = CharacterStateModel.from_save_record(json_record)
	_expect(restored != null, "valid character state should survive serialization")
	if restored == null:
		return
	_expect(restored.attributes["strength"] == 6, "attributes should round-trip")
	_expect(
		restored.attributes["martial_insight"] == 4 and restored.training_insight == 3,
		"core martial insight and spendable training insight should remain separate"
	)
	_expect(
		restored.known_techniques["straight_palm"]["execution_unlocked"] == false,
		"technique comprehension/mastery should remain distinct from execution"
	)
	_expect(restored.inventory["healing_pill"] == 2, "inventory quantities should round-trip")
	_expect(restored.silver == 15 and restored.training_insight == 3, "rewards should round-trip")

	var invalid_record: Dictionary = saved_record.duplicate(true)
	invalid_record["current_hp"] = 999
	_expect(
		not CharacterStateModel.validate_save_record(invalid_record).is_empty(),
		"record validation should reject current HP above max HP"
	)
	invalid_record = saved_record.duplicate(true)
	invalid_record["attributes"]["unrecognized_attribute"] = 1
	_expect(
		not CharacterStateModel.validate_save_record(invalid_record).is_empty(),
		"record validation should reject unsupported fields rather than drop them"
	)

func _test_save_slot_contract() -> void:
	var character := _load_starting_character_state()
	_expect(character != null, "starting character should be available for save-slot tests")
	if character == null:
		return
	var slot = SaveSlotModel.from_character_state(character)
	slot.current_timeline["day"] = 1
	slot.persistent_legacy["known_manuals"] = ["straight_palm_manual"]
	slot.settings["text_speed"] = "normal"
	slot.metadata["slot_name"] = "Test slot"

	var saved_record: Dictionary = slot.to_save_record()
	var json_record: Variant = JSON.parse_string(JSON.stringify(saved_record))
	_expect(json_record is Dictionary, "save slot should encode as a JSON object")
	if not json_record is Dictionary:
		return
	var restored = SaveSlotModel.from_record(json_record)
	_expect(restored != null, "versioned save slot should survive JSON round-trip")
	if restored == null:
		return
	_expect(
		restored.current_character["id"] == "young_disciple",
		"save slot should retain current-character data"
	)
	_expect(restored.current_timeline["day"] == 1, "save slot should retain timeline data")
	_expect(
		restored.persistent_legacy["known_manuals"][0] == "straight_palm_manual",
		"save slot should retain legacy data separately"
	)
	_expect(restored.settings["text_speed"] == "normal", "save slot should retain settings")
	_expect(restored.metadata["slot_name"] == "Test slot", "save slot should retain metadata")

	var migrated = SaveSlotModel.from_record(character.to_save_record())
	_expect(migrated != null, "character-only records should migrate into a versioned save slot")
	if migrated != null:
		_expect(
			migrated.current_character["id"] == "young_disciple"
			and migrated.current_timeline.is_empty()
			and migrated.persistent_legacy.is_empty(),
			"migration should preserve the character and initialize separate empty domains"
		)

	var invalid_record: Dictionary = saved_record.duplicate(true)
	invalid_record["schema_version"] = 2
	_expect(
		not SaveSlotModel.validate_record(invalid_record).is_empty(),
		"save-slot validation should reject unsupported schema versions"
	)
	invalid_record = saved_record.duplicate(true)
	invalid_record["persistent_legacy"] = []
	_expect(
		not SaveSlotModel.validate_record(invalid_record).is_empty(),
		"save-slot validation should reject malformed domain containers"
	)

func _test_progression_rules() -> void:
	var character := _load_starting_character_state()
	_expect(character != null, "starting character should be available for progression tests")
	if character == null:
		return

	var result: Dictionary = ProgressionRules.practice_technique(character, &"straight_palm")
	_expect(not result["success"], "unknown techniques should not be practiceable")
	result = ProgressionRules.study_technique(character, &"straight_palm")
	_expect(result["success"], "study should grant technique comprehension")
	_expect(
		character.known_techniques["straight_palm"]["comprehension"] == 25,
		"study should increase comprehension without unlocking execution"
	)
	result = ProgressionRules.record_technique_use(character, &"straight_palm")
	_expect(not result["success"], "battle use should not build mastery before execution is unlocked")

	result = ProgressionRules.practice_technique(character, &"straight_palm")
	_expect(result["success"], "deliberate practice should unlock technique execution")
	_expect(
		character.known_techniques["straight_palm"]["execution_unlocked"],
		"practice should persist the execution unlock"
	)
	result = ProgressionRules.record_technique_use(character, &"straight_palm")
	_expect(result["success"], "battle use should build mastery after execution is unlocked")
	_expect(character.known_techniques["straight_palm"]["mastery"] == 10, "battle use should add mastery")

	result = ProgressionRules.practice_technique(character, &"straight_palm", true)
	_expect(not result["success"], "focused practice should require earned insight")
	_expect(character.training_insight == 0, "failed focused practice should not spend insight")
	character.training_insight = 1
	result = ProgressionRules.practice_technique(character, &"straight_palm", true)
	_expect(result["success"], "earned insight should support focused practice")
	_expect(character.training_insight == 0, "focused practice should consume its insight cost")
	_expect(character.known_techniques["straight_palm"]["mastery"] == 15, "focused practice should improve mastery")

func _test_first_breakthrough() -> void:
	var character := _load_starting_character_state()
	var file := FileAccess.open(
		"res://data/breakthroughs/third_to_second_rate.json",
		FileAccess.READ
	)
	_expect(character != null, "starting character should be available for breakthrough tests")
	_expect(file != null, "authored breakthrough prerequisites should be readable")
	if character == null or file == null:
		return
	var definition: Variant = JSON.parse_string(file.get_as_text())
	_expect(definition is Dictionary, "breakthrough prerequisites should be valid JSON")
	if not definition is Dictionary:
		return

	var result: Dictionary = ProgressionRules.attempt_breakthrough(character, definition)
	_expect(not result["success"], "breakthrough should require studied and mastered technique")
	_expect(character.realm_id == &"third_rate", "failed breakthrough should not change realm")

	ProgressionRules.study_technique(character, &"straight_palm")
	ProgressionRules.practice_technique(character, &"straight_palm")
	ProgressionRules.record_technique_use(character, &"straight_palm")
	ProgressionRules.record_technique_use(character, &"straight_palm")
	character.training_insight = 5
	result = ProgressionRules.attempt_breakthrough(character, definition)
	_expect(result["success"], "authored prerequisites should permit the first breakthrough")
	_expect(character.realm_id == &"second_rate", "successful breakthrough should advance the realm")
	_expect(character.training_insight == 0, "breakthrough should spend its authored insight cost")

	var invalid_definition: Dictionary = definition.duplicate(true)
	invalid_definition["schema_version"] = 2
	_expect(
		not ProgressionRules.attempt_breakthrough(character, invalid_definition)["success"],
		"breakthrough rules should reject unsupported definition versions"
	)

func _load_starting_character_state() -> CharacterState:
	var file := FileAccess.open("res://data/characters/young_disciple.json", FileAccess.READ)
	if file == null:
		_expect(false, "starting character definition should be readable")
		return null
	var definition: Variant = JSON.parse_string(file.get_as_text())
	if not definition is Dictionary:
		_expect(false, "starting character definition should be valid JSON")
		return null
	return CharacterStateModel.from_definition(definition)

func _remove_test_save(path: String) -> void:
	if FileAccess.file_exists(path):
		var error := DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		_expect(error == OK, "temporary integration save should be removable")

func _test_complete_battle_flow() -> void:
	var test_save_path := "user://murim_test_game_save.json"
	_remove_test_save(test_save_path)
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.save_slot_path = test_save_path
	game.player.position = Vector2(218.0, 248.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "Instructor Seo should open the progression interface")
	var training_panel: Control = game.get_node("CanvasLayer/TrainingPanel")
	training_panel.get_node("Window/Study").pressed.emit()
	_expect(
		game.character_state.known_techniques["straight_palm"]["comprehension"] == 25,
		"training interface should teach technique comprehension"
	)
	training_panel.get_node("Window/Practice").pressed.emit()
	_expect(
		game.character_state.known_techniques["straight_palm"]["execution_unlocked"],
		"training interface should unlock technique execution through practice"
	)
	training_panel.get_node("Window/Close").pressed.emit()
	game.player.position = Vector2(320.0, 248.0)
	game.player.facing = Vector2.UP
	var interact_event := InputEventAction.new()
	interact_event.action = &"interact"
	interact_event.pressed = true
	game._unhandled_input(interact_event)
	_expect(game._battle_screen != null, "battle initiation should show the battle interface")
	_expect(not game.player.is_physics_processing(), "exploration input should pause during battle")

	var battle: Node = game._battle_screen
	_expect(battle.state.player["attack"] == 9, "equipped weapon should improve battle attack")
	_expect(battle.state.item_quantity == 1, "battle should use the current inventory quantity")
	battle.get_node("Panel/Margin/Content/Commands/Attack").pressed.emit()
	_expect(battle.state.enemy["hp"] == 18, "attack button should include the equipped weapon bonus")
	battle.get_node("Panel/Margin/Content/Commands/Item").pressed.emit()
	_expect(battle.state.item_quantity == 0, "item button should consume the healing item")
	battle.get_node("Panel/Margin/Content/Commands/Technique").pressed.emit()
	_expect(battle.state.player["energy"] == 3, "technique button should spend energy")
	battle.get_node("Panel/Margin/Content/Commands/Technique").pressed.emit()
	_expect(battle.state.outcome == &"victory", "attack button should finish the encounter")
	_expect(battle.state.technique_uses == 2, "battle should record technique use for mastery")
	var post_battle_hp: int = battle.state.player["hp"]
	var post_battle_energy: int = battle.state.player["energy"]
	_expect(
		game.character_state.silver == 15 and game.character_state.training_insight == 20,
		"victory rewards should reach the current character"
	)
	_expect(
		game.character_state.known_techniques["straight_palm"]["mastery"] == 20,
		"battle technique use should improve current-character mastery"
	)
	_expect(
		game.character_state.current_hp == post_battle_hp
		and game.character_state.current_energy == post_battle_energy,
		"victory should preserve current HP and energy in character state"
	)
	_expect(
		not game.character_state.inventory.has("healing_pill"),
		"battle item use should consume the current-character inventory item"
	)

	var return_button := battle.get_node("Panel/Margin/Content/Return") as Button
	return_button.pressed.emit()
	await get_tree().process_frame
	_expect(game._battle_screen == null, "return command should close the battle screen")
	_expect(game.player.is_physics_processing(), "returning should resume exploration")
	var bandit := game.current_map.get_node("RoadsideBandit") as MurimInteractable
	_expect(not bandit.available, "victory should disable this encounter for the session")
	game.player.position = Vector2(218.0, 248.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "Instructor Seo should remain available after battle")
	training_panel.get_node("Window/Breakthrough").pressed.emit()
	_expect(game.character_state.realm_id == &"second_rate", "training interface should offer the breakthrough")
	_expect(game.character_state.training_insight == 15, "breakthrough should spend training insight")
	training_panel.get_node("Window/Close").pressed.emit()
	game.get_node("CanvasLayer/HUD/Panel/Save").pressed.emit()
	_expect(game._message_label.text == "Game saved.", "save button should write the current save slot")
	game.character_state.realm_id = &"third_rate"
	game.character_state.silver = 0
	game.get_node("CanvasLayer/HUD/Panel/Load").pressed.emit()
	_expect(game.character_state.realm_id == &"second_rate", "load button should restore the saved realm")
	_expect(game.character_state.silver == 15, "load button should restore character rewards")
	_expect(
		game.character_state.current_hp == post_battle_hp
		and game.character_state.current_energy == post_battle_energy,
		"load button should restore current HP and energy"
	)
	_expect(
		game.character_state.known_techniques["straight_palm"]["mastery"] == 20,
		"load button should restore technique progress"
	)
	game.player.position = Vector2(465.0, 248.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "player should be able to leave after victory")
	game.player.position = Vector2(320.0, 280.0)
	game.player.facing = Vector2.DOWN
	_expect(game.try_interact(), "player should be able to return to the village")
	bandit = game.current_map.get_node("RoadsideBandit") as MurimInteractable
	_expect(not bandit.available, "victory should remain recorded after changing maps")
	_expect(
		game.character_state.silver == 15 and game.character_state.training_insight == 15,
		"rewards should remain in current-character state after map changes"
	)
	game.queue_free()
	await get_tree().process_frame
	_remove_test_save(test_save_path)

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
	_expect(
		game.character_state.silver == 0 and game.character_state.training_insight == 0,
		"defeat should grant no character rewards"
	)
	_expect(
		game.character_state.current_hp == game.character_state.combat_stats["max_hp"],
		"defeat should restore current HP to allow a no-penalty retry"
	)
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
