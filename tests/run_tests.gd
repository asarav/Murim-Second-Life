extends Node

const InteractionRules = preload("res://scripts/world/interaction_rules.gd")
const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const BattleStateModel = preload("res://scripts/combat/battle_state.gd")
const CharacterStateModel = preload("res://scripts/character/character_state.gd")
const SaveSlotModel = preload("res://scripts/save/save_slot.gd")
const SaveSlotStorage = preload("res://scripts/save/save_slot_storage.gd")
const ProgressionRules = preload("res://scripts/progression/progression_rules.gd")
const DialogueContentLoader = preload("res://scripts/dialogue/dialogue_content.gd")
const DialogueRules = preload("res://scripts/dialogue/dialogue_rules.gd")
const QuestContentLoader = preload("res://scripts/quests/quest_content.gd")
const QuestRules = preload("res://scripts/quests/quest_rules.gd")
const TimelineStateModel = preload("res://scripts/timeline/timeline_state.gd")
const DialoguePanelScene = preload("res://scenes/ui/dialogue_panel.tscn")
const BattleScene = preload("res://scenes/battle/battle_screen.tscn")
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
	_test_dialogue_rules()
	_test_timeline_contract()
	await _test_hud_and_panel_gating()
	await _test_dialogue_panel_wiring()
	await _test_village_to_inn_flow()
	await _test_complete_battle_flow()
	await _test_defeat_allows_retry()
	await _test_quest_outcome_persistence()
	await _test_defeated_outcome_persistence()
	_test_map_and_animation_contract()
	await _test_camera_contract()
	await _test_battle_presentation_contract()
	await _test_presentation_art_contract()
	_test_theme_and_audio_contract()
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
	_expect(game._camera.base_offset.y < 0,
		"the village camera should frame the horizon below the HUD")
	var message_label := game.get_node("CanvasLayer/HUD/Panel/Message") as Label

	game.player.position = _actor_spot(game, "InstructorSeo")
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "facing Instructor Seo should activate the NPC")
	_expect(message_label.text.begins_with("Instructor Seo:"), "NPC interaction should show dialogue")
	var dialogue_panel: Control = game.get_node("CanvasLayer/DialoguePanel")
	_expect(dialogue_panel.visible, "Instructor Seo interaction should open dialogue")
	_expect(not game.player.is_physics_processing(), "exploration input should pause during dialogue")
	dialogue_panel.get_node("Window/Options/Option_train").pressed.emit()
	var training_panel: Control = game.get_node("CanvasLayer/TrainingPanel")
	_expect(training_panel.visible, "the dialogue should open training")
	training_panel.get_node("Window/Close").pressed.emit()

	game.player.position = Vector2(465.0, 440.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "facing the village inn door should activate it")
	_expect(game.current_map.map_id == &"inn", "village door should transition into the inn")
	_expect(not game.get_node("Foreground").visible,
		"the inn should hide the outdoor foreground")

	game.player.position = Vector2(430.0, 290.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "facing the innkeeper should activate the NPC")
	_expect(message_label.text.begins_with("Innkeeper:"), "innkeeper interaction should show dialogue")

	game.player.position = Vector2(320.0, 280.0)
	game.player.facing = Vector2.DOWN
	_expect(game.try_interact(), "inn exit should be in range and in front of the player")
	_expect(game.current_map.map_id == &"village", "inn door should return to the village")
	_expect(game.get_node("Foreground").visible,
		"the village should restore the foreground")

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
	var timeline := TimelineStateModel.empty()
	timeline.quests["qinghe_road_toll"] = {"state": "completed", "outcome": "paid_bandit"}
	timeline.add_relationship(&"instructor_seo", -1)
	slot.current_timeline = timeline.to_save_record()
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
	_expect(
		restored.current_timeline["quests"]["qinghe_road_toll"]["outcome"] == "paid_bandit",
		"save slot should retain timeline quest data"
	)
	_expect(
		restored.current_timeline["relationships"]["instructor_seo"] == -1,
		"save slot should retain timeline relationships"
	)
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
	invalid_record = saved_record.duplicate(true)
	invalid_record["current_timeline"]["quests"]["qinghe_road_toll"]["state"] = "abandoned"
	_expect(
		not SaveSlotModel.validate_record(invalid_record).is_empty(),
		"save-slot validation should reject invalid timeline state"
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
	game.player.position = _actor_spot(game, "InstructorSeo")
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "Instructor Seo should open the progression interface")
	var dialogue_panel: Control = game.get_node("CanvasLayer/DialoguePanel")
	dialogue_panel.get_node("Window/Options/Option_train").pressed.emit()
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
	game.player.position = _actor_spot(game, "RoadsideBandit")
	game.player.facing = Vector2.UP
	var interact_event := InputEventAction.new()
	interact_event.action = &"interact"
	interact_event.pressed = true
	game._unhandled_input(interact_event)
	_expect(dialogue_panel.visible, "the bandit should open dialogue")
	dialogue_panel.get_node("Window/Options/Option_fight").pressed.emit()
	_expect(game._battle_screen != null, "battle initiation should show the battle interface")
	_expect(not dialogue_panel.visible, "starting a battle should close the dialogue")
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
		game.character_state.silver == 25 and game.character_state.training_insight == 30,
		"battle and quest rewards should reach the current character"
	)
	_expect(
		game.timeline_state.quest_outcome(&"qinghe_road_toll") == "defeated_bandit",
		"victory should settle the quest by force"
	)
	_expect(
		game.timeline_state.relationship(&"instructor_seo") == 1,
		"victory should raise Instructor Seo's relationship"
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
	game.player.position = _actor_spot(game, "InstructorSeo")
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "Instructor Seo should remain available after battle")
	dialogue_panel.get_node("Window/Options/Option_train").pressed.emit()
	training_panel.get_node("Window/Breakthrough").pressed.emit()
	_expect(game.character_state.realm_id == &"second_rate", "training interface should offer the breakthrough")
	_expect(game.character_state.training_insight == 25, "breakthrough should spend training insight")
	training_panel.get_node("Window/Close").pressed.emit()
	game.get_node("CanvasLayer/HUD/Panel/Save").pressed.emit()
	_expect(game._message_label.text == "Game saved.", "save button should write the current save slot")
	game.character_state.realm_id = &"third_rate"
	game.character_state.silver = 0
	game.get_node("CanvasLayer/HUD/Panel/Load").pressed.emit()
	_expect(game.character_state.realm_id == &"second_rate", "load button should restore the saved realm")
	_expect(game.character_state.silver == 25, "load button should restore character rewards")
	_expect(
		game.timeline_state.quest_outcome(&"qinghe_road_toll") == "defeated_bandit",
		"load button should restore the quest outcome"
	)
	_expect(
		game.character_state.current_hp == post_battle_hp
		and game.character_state.current_energy == post_battle_energy,
		"load button should restore current HP and energy"
	)
	_expect(
		game.character_state.known_techniques["straight_palm"]["mastery"] == 20,
		"load button should restore technique progress"
	)
	game.player.position = Vector2(465.0, 440.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "player should be able to leave after victory")
	game.player.position = Vector2(320.0, 280.0)
	game.player.facing = Vector2.DOWN
	_expect(game.try_interact(), "player should be able to return to the village")
	bandit = game.current_map.get_node("RoadsideBandit") as MurimInteractable
	_expect(not bandit.available, "victory should remain recorded after changing maps")
	_expect(
		game.character_state.silver == 25 and game.character_state.training_insight == 25,
		"rewards should remain in current-character state after map changes"
	)
	game.queue_free()
	await get_tree().process_frame
	_remove_test_save(test_save_path)

func _test_defeat_allows_retry() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.player.position = _actor_spot(game, "RoadsideBandit")
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "bandit should start the encounter for a defeat test")
	var dialogue_panel: Control = game.get_node("CanvasLayer/DialoguePanel")
	dialogue_panel.get_node("Window/Options/Option_fight").pressed.emit()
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
	_expect(
		game.timeline_state.quest_state(&"qinghe_road_toll") == &"not_started",
		"defeat should not settle the quest"
	)
	battle.get_node("Panel/Margin/Content/Return").pressed.emit()
	await get_tree().process_frame

	var bandit := game.current_map.get_node("RoadsideBandit") as MurimInteractable
	_expect(bandit.available, "defeat should leave the encounter available")
	_expect(game.try_interact(), "player should be able to retry after defeat")
	dialogue_panel.get_node("Window/Options/Option_fight").pressed.emit()
	_expect(game._battle_screen != null, "retry should reopen the battle interface")
	game.queue_free()
	await get_tree().process_frame

func _test_dialogue_rules() -> void:
	var quest := _load_content("quests", "qinghe_road_toll")
	var seo := _load_content("dialogue", "instructor_seo")
	var bandit := _load_content("dialogue", "roadside_bandit")
	_expect(
		not quest.is_empty() and not seo.is_empty() and not bandit.is_empty(),
		"authored dialogue and quest content should load"
	)
	if quest.is_empty() or seo.is_empty() or bandit.is_empty():
		return
	_expect(DialogueRules.validate_definition(seo).is_empty(), "authored dialogue should validate")
	_expect(QuestRules.validate_quest_definition(quest).is_empty(), "authored quest should validate")

	var character := _load_starting_character_state()
	var timeline := TimelineStateModel.empty()
	var context := _dialogue_context(timeline, character, quest)
	_expect(
		DialogueRules.start_node(seo, context) == &"greeting_offer",
		"an unstarted quest should select the quest offer"
	)
	var offer_options := DialogueRules.available_options(seo, &"greeting_offer", context)
	_expect(_has_option(offer_options, "accept_quest"), "Seo should offer the quest")
	_expect(_has_option(offer_options, "train"), "Seo should offer training")
	_expect(
		not _has_option(DialogueRules.available_options(bandit, &"demand", context), "pay"),
		"the toll option should need ten silver"
	)
	character.silver = 10
	_expect(
		_has_option(DialogueRules.available_options(bandit, &"demand", context), "pay"),
		"ten silver should reveal the toll option"
	)

	var accept_result := DialogueRules.apply_option(
		DialogueRules.find_option(seo, &"greeting_offer", &"accept_quest"),
		context
	)
	_expect(accept_result["success"], "accepting the quest should succeed")
	_expect(
		QuestRules.quest_state(timeline, &"qinghe_road_toll") == &"active",
		"accepting should activate the quest"
	)
	_expect(
		DialogueRules.start_node(seo, context) == &"greeting_active",
		"Seo should acknowledge an active quest"
	)

	var pay_option := DialogueRules.find_option(bandit, &"demand", &"pay")
	var pay_result := DialogueRules.apply_option(pay_option, context)
	_expect(pay_result["success"], "paying the toll should settle the quest")
	_expect(character.silver == 0, "the toll should cost ten silver")
	_expect(
		timeline.quest_outcome(&"qinghe_road_toll") == "paid_bandit",
		"paying should record the paid outcome"
	)
	_expect(
		timeline.relationship(&"instructor_seo") == -1,
		"paying should lower Instructor Seo's relationship"
	)
	_expect(
		character.training_insight == 5,
		"the paid outcome should award training insight only"
	)
	_expect(
		DialogueRules.start_node(seo, context) == &"greeting_paid",
		"Seo should acknowledge the paid outcome"
	)
	_expect(
		not _has_option(DialogueRules.available_options(bandit, &"demand", context), "fight"),
		"a settled toll should not offer the fight"
	)
	_expect(
		not _has_option(DialogueRules.available_options(bandit, &"demand", context), "pay"),
		"a settled toll should not be payable again"
	)
	_expect(
		not DialogueRules.apply_option(pay_option, context)["success"],
		"a repeated settlement should be rejected"
	)

	var fighter := _load_starting_character_state()
	var fight_timeline := TimelineStateModel.empty()
	var fight_context := _dialogue_context(fight_timeline, fighter, quest)
	var fight_result := QuestRules.record_objective(
		fight_timeline,
		quest,
		&"defeated_bandit",
		fighter
	)
	_expect(fight_result["success"], "defeating the bandit should settle the quest")
	_expect(
		fighter.silver == 10 and fighter.training_insight == 10,
		"defeat should award the authored silver and insight"
	)
	_expect(
		fight_timeline.relationship(&"instructor_seo") == 1,
		"defeat should raise Instructor Seo's relationship"
	)
	_expect(
		_has_option(
			DialogueRules.available_options(seo, &"greeting_defeated", fight_context),
			"ask_road"
		),
		"trust should unlock Seo's advice"
	)
	_expect(
		not _has_option(
			DialogueRules.available_options(seo, &"greeting_defeated", context),
			"ask_road"
		),
		"distrust should hide Seo's advice"
	)
	var repeat_result := QuestRules.record_objective(
		fight_timeline,
		quest,
		&"defeated_bandit",
		fighter
	)
	_expect(not repeat_result["success"], "a settled quest should not settle twice")
	_expect(fighter.silver == 10, "a repeated event should not change rewards")

	var broken: Dictionary = seo.duplicate(true)
	broken["start"] = [{"node": "missing_node"}]
	_expect(
		not DialogueRules.validate_definition(broken).is_empty(),
		"dialogue validation should reject an unknown start node"
	)
	broken = seo.duplicate(true)
	broken["nodes"]["greeting_offer"]["options"][0]["next"] = "missing_node"
	_expect(
		not DialogueRules.validate_definition(broken).is_empty(),
		"dialogue validation should reject an unknown option target"
	)
	broken = seo.duplicate(true)
	broken["nodes"]["greeting_offer"]["options"][0]["requires"] = {"min_silver": -1}
	_expect(
		not DialogueRules.validate_definition(broken).is_empty(),
		"dialogue validation should reject an invalid condition"
	)
	broken = seo.duplicate(true)
	broken["nodes"]["greeting_offer"]["options"][1]["id"] = "accept_quest"
	_expect(
		not DialogueRules.validate_definition(broken).is_empty(),
		"dialogue validation should reject duplicate option IDs"
	)
	var broken_quest: Dictionary = quest.duplicate(true)
	broken_quest["outcomes"]["paid_bandit"]["reward"]["silver"] = -1
	_expect(
		not QuestRules.validate_quest_definition(broken_quest).is_empty(),
		"quest validation should reject a negative reward"
	)

func _test_timeline_contract() -> void:
	var timeline := TimelineStateModel.empty()
	_expect(
		TimelineStateModel.validate_record({}).is_empty(),
		"an empty timeline record should stay valid"
	)
	_expect(
		TimelineStateModel.validate_record(timeline.to_save_record()).is_empty(),
		"a fresh timeline should validate"
	)
	_expect(
		timeline.quest_state(&"qinghe_road_toll") == &"not_started",
		"an absent quest should read as not started"
	)
	timeline.quests["qinghe_road_toll"] = {"state": "completed", "outcome": "defeated_bandit"}
	timeline.add_relationship(&"instructor_seo", 1)
	var record := timeline.to_save_record()
	var json_record: Variant = JSON.parse_string(JSON.stringify(record))
	_expect(json_record is Dictionary, "timeline record should encode as a JSON object")
	if not json_record is Dictionary:
		return
	var restored := TimelineStateModel.from_record(json_record)
	_expect(restored != null, "valid timeline state should survive serialization")
	if restored == null:
		return
	_expect(
		restored.quest_outcome(&"qinghe_road_toll") == "defeated_bandit",
		"quest outcomes should round-trip"
	)
	_expect(restored.relationship(&"instructor_seo") == 1, "relationships should round-trip")

	var invalid: Dictionary = record.duplicate(true)
	invalid["schema_version"] = 2
	_expect(
		not TimelineStateModel.validate_record(invalid).is_empty(),
		"timeline validation should reject unsupported versions"
	)
	invalid = record.duplicate(true)
	invalid["quests"]["qinghe_road_toll"]["state"] = "abandoned"
	_expect(
		not TimelineStateModel.validate_record(invalid).is_empty(),
		"timeline validation should reject unsupported quest states"
	)
	invalid = record.duplicate(true)
	invalid["relationships"]["instructor_seo"] = 1.5
	_expect(
		not TimelineStateModel.validate_record(invalid).is_empty(),
		"timeline validation should reject fractional relationships"
	)
	invalid = record.duplicate(true)
	invalid["quests"] = []
	_expect(
		not TimelineStateModel.validate_record(invalid).is_empty(),
		"timeline validation should reject malformed quests"
	)
	invalid = record.duplicate(true)
	invalid["quests"]["qinghe_road_toll"]["outcome"] = ""
	_expect(
		not TimelineStateModel.validate_record(invalid).is_empty(),
		"timeline validation should reject an empty outcome"
	)

func _test_dialogue_panel_wiring() -> void:
	var panel: Control = DialoguePanelScene.instantiate()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	_expect(not panel.visible, "a fresh dialogue panel should start hidden")
	panel.present("Instructor Seo", "The road is not safe.", [
		{"id": "accept_quest", "text": "I will deal with the bandit."},
		{"id": "train", "text": "Show me Straight Palm again."},
		{"id": "leave", "text": "Later."},
	])
	_expect(panel.visible, "presenting dialogue should show the panel")
	_expect(
		panel.get_node("Window/Speaker").text == "Instructor Seo",
		"the panel should show the speaker"
	)
	_expect(
		panel.get_node("Window/Text").text == "The road is not safe.",
		"the panel should show the node text"
	)
	_expect(panel.get_node("Window/Text").visible_characters == 0,
		"the typewriter should start the line unrevealed")
	var options: Control = panel.get_node("Window/Options")
	_expect(options.get_child_count() == 3, "the panel should create one button per available option")
	var train_button := panel.get_node_or_null("Window/Options/Option_train") as Button
	_expect(train_button != null, "option buttons should carry stable names")
	if train_button != null:
		_expect(
			train_button.text == "Show me Straight Palm again.",
			"option buttons should show authored text"
		)
	panel.present("Instructor Seo", "Good.", [{"id": "leave", "text": "I understand."}])
	_expect(options.get_child_count() == 1, "a new node should replace the option buttons")
	panel.queue_free()
	await get_tree().process_frame

func _test_quest_outcome_persistence() -> void:
	var test_save_path := "user://murim_test_quest_save.json"
	_remove_test_save(test_save_path)
	var seo := _load_content("dialogue", "instructor_seo")
	var bandit := _load_content("dialogue", "roadside_bandit")
	_expect(not seo.is_empty() and not bandit.is_empty(), "paid-path dialogue should load")
	if seo.is_empty() or bandit.is_empty():
		return

	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.save_slot_path = test_save_path
	game.character_state.silver = 12

	var dialogue := _open_seo_dialogue(game)
	_expect(dialogue.visible, "the quest giver should use the dialogue panel")
	_expect(not game.player.is_physics_processing(), "dialogue should pause exploration")
	_expect(_press_option(dialogue, "accept_quest"), "Seo should offer the quest")
	_expect(
		game.timeline_state.quest_state(&"qinghe_road_toll") == &"active",
		"the dialogue option should accept the quest"
	)
	_press_option(dialogue, "leave")
	_expect(not dialogue.visible, "leaving should close the dialogue")
	_expect(game.player.is_physics_processing(), "closing the dialogue should resume exploration")

	dialogue = _open_bandit_dialogue(game)
	_expect(_has_panel_option(dialogue, "fight"), "an unsettled road should offer the fight")
	_expect(_has_panel_option(dialogue, "pay"), "twelve silver should offer the toll")
	_expect(_press_option(dialogue, "pay"), "enough silver should offer the toll")
	_expect(game.character_state.silver == 2, "paying should spend ten silver")
	_expect(
		game.timeline_state.quest_outcome(&"qinghe_road_toll") == "paid_bandit",
		"paying should settle the quest through dialogue"
	)
	_expect(
		game.timeline_state.relationship(&"instructor_seo") == -1,
		"settling should update the NPC relationship once"
	)
	_expect(game.character_state.training_insight == 5, "the paid outcome should award insight")
	_expect(not _bandit(game).visible, "paying the toll should hide the bandit figure")
	_press_option(dialogue, "leave")

	game.get_node("CanvasLayer/HUD/Panel/Save").pressed.emit()
	_expect(game._message_label.text == "Game saved.", "the save should include the current timeline")
	game.timeline_state = TimelineStateModel.empty()
	game.character_state.silver = 0
	game.character_state.training_insight = 0
	game.get_node("CanvasLayer/HUD/Panel/Load").pressed.emit()
	_expect(
		game.timeline_state.quest_outcome(&"qinghe_road_toll") == "paid_bandit",
		"loading should restore the paid outcome"
	)
	_expect(
		game.timeline_state.relationship(&"instructor_seo") == -1,
		"loading should not re-apply the relationship change"
	)
	_expect(
		game.character_state.silver == 2 and game.character_state.training_insight == 5,
		"loading should not re-apply the reward"
	)
	game.queue_free()
	await get_tree().process_frame

	var reloaded := await _load_game(test_save_path)
	_expect(
		reloaded.timeline_state.quest_outcome(&"qinghe_road_toll") == "paid_bandit",
		"a fresh session should load the paid outcome"
	)
	_expect(
		DialogueRules.start_node(seo, _game_dialogue_context(reloaded)) == &"greeting_paid",
		"Seo should greet the paid outcome after a reload"
	)
	dialogue = _open_seo_dialogue(reloaded)
	_expect(
		dialogue.get_node("Window/Speaker").text == "Instructor Seo",
		"the reloaded dialogue should name the speaker"
	)
	_expect(
		dialogue.get_node("Window/Text").text == seo["nodes"]["greeting_paid"]["text"],
		"Seo's post-reload text should match the paid outcome"
	)
	_press_option(dialogue, "leave")
	var hidden_bandit := _bandit(reloaded)
	_expect(
		hidden_bandit != null and not hidden_bandit.visible,
		"a reloaded paid quest should hide the bandit figure"
	)
	_expect(
		hidden_bandit != null and not hidden_bandit.available,
		"a reloaded paid quest should remove the bandit interaction"
	)
	reloaded.player.position = _actor_spot(reloaded, "RoadsideBandit")
	reloaded.player.facing = Vector2.UP
	_expect(not reloaded.try_interact(), "a removed bandit should not open dialogue")
	reloaded.queue_free()
	await get_tree().process_frame
	_remove_test_save(test_save_path)

func _test_defeated_outcome_persistence() -> void:
	var test_save_path := "user://murim_test_defeated_save.json"
	_remove_test_save(test_save_path)
	var seo := _load_content("dialogue", "instructor_seo")
	var bandit := _load_content("dialogue", "roadside_bandit")
	_expect(not seo.is_empty() and not bandit.is_empty(), "defeated-path dialogue should load")
	if seo.is_empty() or bandit.is_empty():
		return

	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.save_slot_path = test_save_path

	var dialogue := _open_seo_dialogue(game)
	_expect(_press_option(dialogue, "accept_quest"), "the defeated path should start from the offer")
	_expect(
		game.timeline_state.quest_state(&"qinghe_road_toll") == &"active",
		"the defeated path should accept the quest"
	)
	_press_option(dialogue, "leave")

	dialogue = _open_bandit_dialogue(game)
	_expect(_press_option(dialogue, "fight"), "an unsettled road should offer the fight")
	_expect(not dialogue.visible, "starting the battle should close the dialogue")
	_expect(not game.get_node("CanvasLayer/HUD").visible, "the battle should hide the HUD")
	var battle: Node = game._battle_screen
	_expect(battle != null, "the fight option should start the encounter")
	if battle == null:
		game.queue_free()
		return
	var guard := 0
	while battle.state.outcome.is_empty() and guard < 20:
		guard += 1
		battle.choose_action(&"attack")
	_expect(battle.state.outcome == &"victory", "attacking should win the bandit encounter")
	_expect(
		game.timeline_state.quest_outcome(&"qinghe_road_toll") == "defeated_bandit",
		"victory should settle the quest by force"
	)
	_expect(
		game.timeline_state.relationship(&"instructor_seo") == 1,
		"victory should raise the relationship once"
	)
	_expect(
		game.character_state.silver == 25 and game.character_state.training_insight == 30,
		"battle and quest rewards should apply once"
	)
	battle.get_node("Panel/Margin/Content/Return").pressed.emit()
	await get_tree().process_frame
	_expect(game.get_node("CanvasLayer/HUD").visible, "returning from battle should restore the HUD")
	_expect(not _bandit(game).visible, "victory should hide the bandit figure")
	game.get_node("CanvasLayer/HUD/Panel/Save").pressed.emit()
	_expect(game._message_label.text == "Game saved.", "the defeated outcome should save")
	game.queue_free()
	await get_tree().process_frame

	var reloaded := await _load_game(test_save_path)
	_expect(
		reloaded.timeline_state.quest_outcome(&"qinghe_road_toll") == "defeated_bandit",
		"a fresh session should load the forced outcome"
	)
	_expect(
		reloaded.timeline_state.relationship(&"instructor_seo") == 1,
		"the reload should not re-apply the relationship change"
	)
	_expect(
		reloaded.character_state.silver == 25 and reloaded.character_state.training_insight == 30,
		"the reload should not re-apply the reward"
	)
	_expect(
		DialogueRules.start_node(seo, _game_dialogue_context(reloaded)) == &"greeting_defeated",
		"Seo should greet the forced outcome after a reload"
	)
	dialogue = _open_seo_dialogue(reloaded)
	_expect(
		dialogue.get_node("Window/Text").text == seo["nodes"]["greeting_defeated"]["text"],
		"Seo's post-reload text should match the forced outcome"
	)
	_press_option(dialogue, "leave")
	var hidden_bandit := _bandit(reloaded)
	_expect(
		hidden_bandit != null and not hidden_bandit.visible,
		"a reloaded forced outcome should hide the bandit figure"
	)
	_expect(
		hidden_bandit != null and not hidden_bandit.available,
		"a reloaded forced outcome should remove the bandit interaction"
	)
	reloaded.player.position = _actor_spot(reloaded, "RoadsideBandit")
	reloaded.player.facing = Vector2.UP
	_expect(not reloaded.try_interact(), "the removed bandit should not open dialogue")
	reloaded.queue_free()
	await get_tree().process_frame
	_remove_test_save(test_save_path)

func _test_hud_and_panel_gating() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	var hud: Control = game.get_node("CanvasLayer/HUD")
	var message: Label = game.get_node("CanvasLayer/HUD/Panel/Message")
	var dialogue: Control = game.get_node("CanvasLayer/DialoguePanel")
	var training: Control = game.get_node("CanvasLayer/TrainingPanel")
	_expect(hud.visible, "the HUD should be visible while exploring")
	var scrim := game.get_node("CanvasLayer/HUD/Scrim") as TextureRect
	_expect(scrim.offset_bottom <= 80.0, "the HUD wash should stay a thin frame")
	_expect(
		message.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART,
		"the HUD message should wrap long messages"
	)
	_expect(_open_seo_dialogue(game).visible, "Seo should open dialogue")
	_expect(not hud.visible, "dialogue should hide the HUD so text is not covered")
	_press_option(dialogue, "train")
	_expect(training.visible, "training should open from the dialogue")
	_expect(not hud.visible, "training should keep the HUD hidden")
	_expect(not game.player.is_physics_processing(), "training should pause exploration")
	game.player.position = _actor_spot(game, "RoadsideBandit")
	game.player.facing = Vector2.UP
	var interact_event := InputEventAction.new()
	interact_event.action = &"interact"
	interact_event.pressed = true
	game._unhandled_input(interact_event)
	_expect(not dialogue.visible, "training should block world interaction")
	training.get_node("Window/Close").pressed.emit()
	await get_tree().process_frame
	_expect(hud.visible, "closing training should restore the HUD")
	_expect(game.player.is_physics_processing(), "closing training should resume exploration")
	game.queue_free()
	await get_tree().process_frame

func _test_map_and_animation_contract() -> void:
	var village := MapContent.load_map(&"village")
	_expect(not village.is_empty(), "the village map should load from data")
	_expect(MapContent.validate_definition(village).is_empty(), "the village map should validate")
	var inn := MapContent.load_map(&"inn")
	_expect(not inn.is_empty(), "the inn map should load from data")
	_expect(not MapContent.TERRAIN_NAMES.is_empty(), "maps should declare their terrain classes")
	_expect(int(village["width"]) == 56, "the village should be wide enough to pan")
	_expect(int(village["height"]) == 41, "the village should reserve a tall sky zone")
	for row_index in range(0, 18):
		_expect(String(village["rows"][row_index]).replace(".", "").is_empty(),
			"village rows 0..17 should be the open sky zone")
	_expect(village.get("camera_offset", [0, 0])[1] < 0,
		"the village should frame the horizon below the HUD")
	_expect(int(inn["height"]) == 23, "the inn should keep its room height")
	_expect(String(inn["rows"][8]).replace("e", "").is_empty(),
		"the inn should leave its back wall to the painted overlay")
	_expect(String(inn["rows"][10]).replace("e", "").is_empty(),
		"the inn should leave its lit windows to the painted overlay")
	var inn_kinds: Array = []
	for prop in inn["props"]:
		inn_kinds.append(String(prop.get("kind", "")))
	_expect(inn_kinds.has("counter") and inn_kinds.has("floor_rug"),
		"the inn should place its painted counter and rug props")
	var house_count := 0
	for prop in village["props"]:
		if String(prop.get("kind", "")) == "house":
			house_count += 1
	_expect(house_count == 1, "the village should place one continuous house plate")
	_expect(village.has("water_areas"), "the village should declare water shimmer areas")
	var parent := Node2D.new()
	add_child(parent)
	var summary := WorldBuilder.build(parent, village)
	_expect(not summary.has("tiles"), "the builder should no longer place a tile atlas")
	_expect(summary["props"] >= 15, "the village should place its props")
	_expect(summary["lights"] >= 3, "the village should place lantern lights")
	_expect(summary.get("effects", 0) >= 3, "the village should place water and light effects")
	_expect(summary.get("backdrop", 0) == 3, "the village should build three backdrop planes")
	var backdrop := parent.get_node_or_null("Backdrop") as VillageBackdrop
	_expect(backdrop != null, "the village should add a parallax backdrop")
	if backdrop != null:
		var factors := backdrop.scroll_factors()
		_expect(factors.size() == 3, "the vista, the ridge and the mist should each have a plane")
		_expect(factors[0] < factors[1] and factors[1] < factors[2],
			"backdrop planes should be ordered far to near")
		_expect(ForegroundDepth.SCROLL_FACTOR > factors[2],
			"the near foreground should move faster than the mist")
		var depths := backdrop.vertical_depths()
		_expect(depths.size() == 3 and depths[0] < depths[1] and depths[1] < depths[2],
			"the planes should also drift vertically, far to near")
		_expect(depths[2] < 0.1 and ForegroundDepth.VERTICAL_FACTOR > depths[2],
			"the near foreground should drift most, but only a few pixels")
	_expect(parent.get_node_or_null("Structure") == null,
		"the retired structure tile layer should be gone")
	var house := parent.get_node_or_null("House") as Sprite2D
	_expect(house != null, "the village should draw its house plate")
	if house != null and house.texture != null:
		_expect(house.texture.get_width() == 192 and house.texture.get_height() == 128,
			"the house plate should cover the old 12x8 tile footprint")
	var plate := parent.get_node_or_null("VillageGround") as Sprite2D
	_expect(plate != null, "the village should draw its continuous ground plate")
	if plate != null and plate.texture != null:
		_expect(plate.texture.get_width() == 1792 and plate.texture.get_height() == 1312,
			"the ground plate should cover the whole village at 2x density")
		_expect(plate.scale == Vector2(0.5, 0.5),
			"the 2x ground plate should draw at half size so its detail matches the props")
	_expect(parent.get_node_or_null("Ambient") is CanvasModulate,
		"the builder should tint the map ambient")
	parent.queue_free()

	var frames := ActorGraphics.frames_for("seo")
	_expect(frames.get_animation_names().size() == 24,
		"each character should have twenty-four animations")
	_expect(frames.get_frame_count("walk_down") == 8, "walk cycles should have eight frames")
	_expect(ActorGraphics.CELL == Vector2i(128, 192), "the cast should be drawn at 128x192")
	var actor_height := float(ActorGraphics.CELL.y) * ActorGraphics.SCALE
	_expect(actor_height >= 40.0 and actor_height <= 56.0,
		"a standing actor should be 40-56 world pixels tall, like Chrono Trigger")
	_expect(128.0 / actor_height >= 2.5,
		"the house plate should stand at least 2.5 times an actor's height")
	var idle_frame := frames.get_frame_texture("idle_down", 0) as AtlasTexture
	_expect(idle_frame != null and idle_frame.region.size == Vector2(128, 192),
		"overworld frames should be cropped to the 128x192 cell")
	var battle_frame := ActorGraphics.battle_frames_for("player").get_frame_texture("strike", 0)
	_expect(battle_frame is AtlasTexture and battle_frame.region.size == Vector2(128, 192),
		"battle poses should use the same 128x192 cell")
	_expect(frames.get_frame_count("idle_down") == 4, "idle cycles should have four frames")
	_expect(frames.get_frame_count("life_down") == 4, "life actions should have four frames")
	_expect(frames.get_frame_count("turn_down") == 2, "turns should have two frames")
	_expect(frames.get_frame_count("settle_down") == 2, "settles should have two frames")
	_expect(not frames.get_animation_loop("turn_down"), "a turn should not loop")
	_expect(not frames.get_animation_loop("settle_down"), "a settle should not loop")
	var holder := Node2D.new()
	add_child(holder)
	var sprite := ActorGraphics.attach_actor(holder, "seo")
	var animator := ActorAnimator.new()
	holder.add_child(animator)
	animator.configure(sprite)
	animator.set_motion(Vector2.LEFT)
	_expect(animator.facing == "left", "moving left should face the actor left")
	_expect(sprite.animation == &"turn_left", "a facing change should play the turn frame")
	sprite.animation_finished.emit()
	_expect(sprite.animation == &"walk_left", "the turn should fall through into the walk")
	animator.set_motion(Vector2.ZERO)
	_expect(sprite.animation == &"settle_left", "stopping should settle before idle")
	sprite.animation_finished.emit()
	_expect(sprite.animation == &"idle_left", "the settle should return to idle")
	holder.queue_free()

func _test_camera_contract() -> void:
	var target := Node2D.new()
	add_child(target)
	target.position = Vector2(20.0, 20.0)
	var rig := CameraRig.new()
	add_child(rig)
	rig.configure(target, Rect2(0.0, 0.0, 640.0, 368.0))
	await get_tree().process_frame
	_expect(rig.global_position.x >= 319.0, "the camera should clamp to the left map edge")
	_expect(rig.global_position.y >= 179.0, "the camera should clamp to the top map edge")
	rig.add_trauma(1.0)
	await get_tree().create_timer(0.35).timeout
	_expect(rig.trauma < 0.6, "camera shake should decay")
	rig.queue_free()
	target.queue_free()

func _test_battle_presentation_contract() -> void:
	var character := _load_starting_character_state()
	var content := BattleContentLoader.load_encounter(&"qinghe_roadside_bandit")
	var prepared := BattleContentLoader.prepare_encounter(content, character)
	var battle := BattleScene.instantiate()
	battle.encounter_data = prepared
	add_child(battle)
	await get_tree().process_frame
	_expect(battle.get_node_or_null("Panel/Margin/Content/TurnOrder/PlayerPip") != null,
		"the battle should show turn-order pips")
	var stage := battle.get_node_or_null("Stage") as BattleStage2D
	_expect(stage != null, "the battle should present a 2D stage")
	if stage != null:
		_expect(stage.get_node_or_null("Backdrop") != null,
			"the battle should paint a backdrop")
		_expect(stage.get_node_or_null("Ground") != null,
			"the battle should paint a ground plate")
		_expect(stage.get_node_or_null("PlayerActor") is AnimatedSprite2D,
			"the battle should stage the player in 2D")
		_expect(stage.get_node_or_null("EnemyActor") is AnimatedSprite2D,
			"the battle should stage the enemy in 2D")
		stage.shake(9.0)
		await get_tree().process_frame
		_expect(stage.position.length() > 0.0, "the battle stage should shake on a hit")
		stage._shake = 0.0
		await get_tree().process_frame
		_expect(is_zero_approx(stage.position.length()),
			"the battle shake should settle back to centre")
	_expect(battle.get_node_or_null("SkillCutin") != null,
		"the battle should carry a skill cut-in overlay")
	_expect(prepared["technique"].get("brush_name", "") != "",
		"the technique should carry a brush-written name")
	_expect(not battle.cinematic_available(),
		"the cut-in should stay off in a headless run")
	if stage != null:
		stage.punch(0.08)
		stage._process(0.05)
		_expect(stage.scale.x > 1.0, "a heavy hit should punch the battle camera in")
		stage.settle()
		stage._process(0.6)
		_expect(is_equal_approx(stage.scale.x, 1.0),
			"the battle camera should settle back to full frame")
	_expect(battle._player_sprite.sprite_frames.has_animation("strike"),
		"battle sprites should carry authored poses")
	_expect(battle.choose_action(&"attack"), "the staged battle should accept an attack")
	battle.queue_free()
	await get_tree().process_frame


func _test_presentation_art_contract() -> void:
	var shader := load("res://scripts/presentation/grade.gdshader") as Shader
	_expect(shader != null, "the per-map grade shader should load")
	if shader != null:
		for uniform in ["lift", "gamma", "gain", "saturation", "vignette", "split"]:
			_expect(shader.code.contains(uniform),
				"the grade shader should expose %s" % uniform)
	for map_id in ["village", "inn", "battle"]:
		_expect(SceneGrade.SCRIPTS.has(map_id),
			"the %s map should have a colour script" % map_id)
	var backdrop := VillageBackdrop.new()
	add_child(backdrop)
	await get_tree().process_frame
	_expect(backdrop.layer_count() == 3,
		"the village backdrop should carry three parallax planes")
	_expect(backdrop.scroll_factors() == [0.1, 0.35, 0.6],
		"the far planes should scroll at 0.1, 0.35 and 0.6")
	_expect(is_equal_approx(ForegroundDepth.SCROLL_FACTOR, 0.9),
		"the near foliage should be the 0.9 parallax plane")
	backdrop.queue_free()
	for path in ["res://assets/backdrops/sky.png", "res://assets/backdrops/hills.png",
			"res://assets/backdrops/mist.png", "res://assets/backdrops/battle.png",
			"res://assets/backdrops/foreground.png", "res://assets/backdrops/inn_wall.png"]:
		_expect(load(path) is Texture2D, "%s should be a drawn plate" % path)
	var manifest_text := FileAccess.get_file_as_string("res://assets/manifest.json")
	var manifest: Dictionary = JSON.parse_string(manifest_text)
	var ai_count := 0
	for entry in manifest["entries"]:
		var source := String(entry.get("source", ""))
		_expect(source in ["generated", "vendored", "ai"],
			"every asset should record its provenance: %s" % entry.get("path", "?"))
		if source == "ai":
			ai_count += 1
			_expect(String(entry.get("note", "")) != "",
				"an AI asset should record a note: %s" % entry.get("path", "?"))
	_expect(ai_count >= 1, "the AI reference plate should be recorded")
	_expect(load("res://assets/backdrops/sky.png") is Texture2D,
		"the AI-derived sky plate should load")
	# Every outdoor plate must be cut from a drawn reference, not painted in code.
	var drawn_plates := {}
	for entry in manifest["entries"]:
		var plate_path := String(entry.get("path", ""))
		if plate_path in ["backdrops/sky.png", "backdrops/hills.png",
				"backdrops/mist.png", "backdrops/battle.png",
				"backdrops/foreground.png"]:
			drawn_plates[plate_path] = String(entry.get("provenance", {}).get("source", ""))
	_expect(drawn_plates.size() == 5, "all five outdoor plates should be recorded")
	for plate_path in drawn_plates:
		_expect(String(drawn_plates[plate_path]).begins_with("assets/reference/scenery_"),
			"%s should come from a drawn reference" % plate_path)
	# The drawn gate keeps its 关 plaque: an ink board with a gold frame and glyph.
	var gate := (load("res://assets/backdrops/battle.png") as Texture2D).get_image()
	_expect(gate.get_pixel(312, 147).get_luminance() < 0.12,
		"the battle gate plaque should open on an ink board")
	var gold := 0
	for y in range(149, 171):
		for x in range(314, 346):
			var color := gate.get_pixel(x, y)
			if color.r > 0.6 and color.g > 0.4 and color.b < 0.4:
				gold += 1
	_expect(gold >= 40, "the battle gate plaque should carry its gold frame and glyph")
	_expect(load("res://assets/portraits/player.png") is Texture2D,
		"the portraits should be painted pixel art")
	var probe := Node2D.new()
	add_child(probe)
	ActorGraphics.attach_actor(probe, "player")
	var rig := probe.get_node_or_null("Layers") as LayeredActor
	_expect(rig != null, "actors should have a layered part rig")
	if rig != null:
		for part in ["Sprite", "Sleeve", "FrontArm", "Head", "Weapon"]:
			_expect(rig.get_node_or_null(part) is AnimatedSprite2D,
				"the rig should carry a %s layer" % part)
		_expect(rig.parts.size() == 4,
			"the sleeve, front arm, head and weapon should move on their own")
		rig.recoil(4.0)
		rig._process(0.016)
		_expect((rig.parts["weapon"] as AnimatedSprite2D).position.length() > 0.0,
			"the recoil should land on the weapon")
		_expect((rig.parts["arm"] as AnimatedSprite2D).rotation != 0.0,
			"the front arm should drive its own swing")
	probe.queue_free()
	for part in ActorGraphics.PART_NODES:
		_expect(load("res://assets/characters/player_%s.png" % part) is Texture2D,
			"every layer should have its own sheet: %s" % part)


func _test_theme_and_audio_contract() -> void:
	var theme := MurimTheme.build()
	_expect(theme.get_stylebox("panel", "Panel") != null, "the theme should skin panels")
	_expect(theme.default_font != null, "the theme should load the vendored pixel font")
	_expect(theme.get_stylebox("normal", "Button") != null, "the theme should skin buttons")
	for sound in ["footstep", "hit", "whoosh", "chime"]:
		_expect(ResourceLoader.exists("res://assets/audio/%s.wav" % sound),
			"generated sound '%s' should exist" % sound)
	_expect(load("res://assets/backdrops/battle_ground.png") is Texture2D,
		"the roadside battle ground plate should import")

func _actor_spot(game: Node, actor_id: String) -> Vector2:
	var node := game.current_map.get_node_or_null(actor_id) as Node2D
	_expect(node != null, "the map should place %s" % actor_id)
	if node == null:
		return Vector2.ZERO
	return node.position + Vector2(0.0, 32.0)

func _bandit(game: Node) -> MurimInteractable:
	return game.current_map.get_node_or_null("RoadsideBandit") as MurimInteractable

func _open_seo_dialogue(game: Node) -> Control:
	game.player.position = _actor_spot(game, "InstructorSeo")
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "Instructor Seo should open his dialogue")
	return game.get_node("CanvasLayer/DialoguePanel")

func _open_bandit_dialogue(game: Node) -> Control:
	game.player.position = _actor_spot(game, "RoadsideBandit")
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "the bandit should open his dialogue")
	return game.get_node("CanvasLayer/DialoguePanel")

func _press_option(dialogue: Control, option_id: String) -> bool:
	var button := dialogue.get_node_or_null("Window/Options/Option_%s" % option_id) as Button
	if button == null:
		_expect(false, "dialogue option '%s' should be available" % option_id)
		return false
	button.pressed.emit()
	return true

func _has_panel_option(dialogue: Control, option_id: String) -> bool:
	return dialogue.get_node_or_null("Window/Options/Option_%s" % option_id) != null

func _game_dialogue_context(game: Node) -> Dictionary:
	return {
		"timeline": game.timeline_state,
		"character": game.character_state,
		"quest_definitions": {"qinghe_road_toll": game._quest_definition},
	}

func _load_game(save_path: String) -> Node:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.save_slot_path = save_path
	game.get_node("CanvasLayer/HUD/Panel/Load").pressed.emit()
	return game

func _load_content(folder: String, content_id: String) -> Dictionary:
	var file := FileAccess.open("res://data/%s/%s.json" % [folder, content_id], FileAccess.READ)
	if file == null:
		_expect(false, "content record '%s/%s' should be readable" % [folder, content_id])
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		_expect(false, "content record '%s/%s' should be a JSON object" % [folder, content_id])
		return {}
	return parsed

func _dialogue_context(
	timeline: TimelineState,
	character: CharacterState,
	quest: Dictionary
) -> Dictionary:
	return {
		"timeline": timeline,
		"character": character,
		"quest_definitions": {"qinghe_road_toll": quest},
	}

func _has_option(options: Array, option_id: String) -> bool:
	for option in options:
		if String(option["id"]) == option_id:
			return true
	return false

func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	printerr("FAIL: %s" % message)
	_failures += 1
