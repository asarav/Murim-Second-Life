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
const LegacyStateModel = preload("res://scripts/legacy/legacy_state.gd")
const RegressionRules = preload("res://scripts/timeline/regression_rules.gd")
const EventContentLoader = preload("res://scripts/events/event_content.gd")
const EventRules = preload("res://scripts/events/event_rules.gd")
const DialoguePanelScene = preload("res://scenes/ui/dialogue_panel.tscn")
const BattleScene = preload("res://scenes/battle/battle_screen.tscn")
const MainScene = preload("res://scenes/main.tscn")
const ItemContent = preload("res://scripts/inventory/item_content.gd")
const InventoryRules = preload("res://scripts/inventory/inventory_rules.gd")
const StatusContent = preload("res://scripts/status/status_content.gd")
const StatusRules = preload("res://scripts/status/status_rules.gd")


var _failures: int = 0

func _ready() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	_test_interaction_rules()
	_test_battle_rules()
	_test_character_state_contract()
	_test_save_slot_contract()
	_test_progression_rules()
	_test_item_and_status_rules()
	_test_first_breakthrough()
	_test_dialogue_rules()
	_test_timeline_contract()
	_test_legacy_event_and_regression_rules()
	await _test_hud_and_panel_gating()
	await _test_menu_navigation_contract()
	await _test_dialogue_panel_wiring()
	await _test_village_to_inn_flow()
	await _test_complete_battle_flow()
	await _test_status_inventory_panel()
	await _test_defeat_allows_retry()
	await _test_quest_outcome_persistence()
	await _test_defeated_outcome_persistence()
	await _test_time_and_regression_flow()
	await _test_training_time_contract()
	await _test_training_regression_flow()
	_test_map_and_animation_contract()
	await _test_roaming_enemy_contract()
	await _test_input_and_music_contract()
	await _test_camera_contract()
	await _test_battle_presentation_contract()
	await _test_battle_enemy_sprites()
	await _test_presentation_art_contract()
	await _test_dynamic_lighting_contract()
	await _test_transition_toolkit_contract()
	await _test_environment_art_contract()
	await _test_inn_collision_probes()
	await _test_interaction_prompt_contract()
	await _test_npc_collision_and_bubbles()
	await _test_village_walkability_probes()
	await _test_keyboard_edge_contract()
	await _test_ui_legibility_contract()
	await _test_ui_feedback_contract()
	_test_theme_and_audio_contract()
	_test_slice_rules_and_battle_items()
	await _test_slice_game_integration()
	await _test_slice_panels_and_layout()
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
	var requirements := training_panel.get_node("Window/Requirements") as Label
	_expect(requirements.text.contains("Straight Palm") and requirements.text.contains("20"),
		"training should show the breakthrough requirements block")
	training_panel.get_node("Window/Close").pressed.emit()

	game.player.position = Vector2(465.0, 440.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "facing the village inn door should activate it")
	_expect(game.current_map.map_id == &"inn", "village door should transition into the inn")
	_expect(not game.get_node("Foreground").visible,
		"the inn should hide the outdoor foreground")

	game.player.position = Vector2(430.0, 280.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "facing the innkeeper should activate the NPC")
	var inn_dialogue: Control = game.get_node("CanvasLayer/DialoguePanel")
	_expect(inn_dialogue.visible, "innkeeper interaction should open the dialogue panel")
	_expect(inn_dialogue.get_node("Window/Speaker").text == "Innkeeper",
		"innkeeper dialogue should use the authored speaker name")
	inn_dialogue.get_node("Window/Close").pressed.emit()
	await get_tree().process_frame

	game.player.position = Vector2(320.0, 262.0)
	game.current_map._process(0.016)
	_expect(game.current_map.map_id == &"village", "walking into the painted inn doorway should return to the village")
	_expect(not game.get_node("Foreground").visible,
		"the village should keep the foreground branch overlay hidden")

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
	_expect(state.player["hp"] == 37,
		"enemy counter should apply bleed and tick before the player's next turn")
	_expect(_has_status(state.player["statuses"], "bleed", 2),
		"an unguarded bandit hit should apply bleed for two turns")
	_expect(_log_contains(state, "suffers 1 damage from Bleed"),
		"bleed should write its tick line to the battle log")

	_expect(state.take_player_action(&"defend"), "player should be able to defend")
	_expect(state.player["hp"] == 34,
		"defend should halve the next hit and keep bleed ticking")
	_expect(not _has_status(state.player["statuses"], "guard", 0),
		"guard should end after it absorbs the enemy hit")
	_expect(_has_status(state.player["statuses"], "bleed", 1),
		"bleed should lose one remaining turn after the player acts")
	_expect(state.take_player_action(&"technique"), "player should be able to use a technique")
	_expect(state.player["qi"] == 3, "technique should spend its authored Qi cost")
	_expect(state.enemy["hp"] == 6, "technique power should increase damage")
	_expect(_has_status(state.enemy["statuses"], "stagger", 1),
		"Straight Palm should stagger the enemy and tick once after its turn")
	_expect(_has_status(state.player["statuses"], "bleed", 2),
		"the enemy's staggered attack should still apply bleed when unguarded")

	_expect(state.can_use_item(), "healing item should be available when injured")
	_expect(state.take_player_action(&"item"), "player should be able to use a healing item")
	_expect(state.player["hp"] == 39,
		"the restored HP should carry through the counter and bleed tick")
	_expect(state.item_quantity == 0, "item use should consume encounter quantity")
	_expect(state.item_uses == 1, "battle result should track consumed inventory items")
	_expect(not state.can_use_item(), "consumed item should no longer be available")

	var odd_damage_encounter: Dictionary = encounter.duplicate(true)
	odd_damage_encounter["enemy"]["attack"] = 5
	var odd_damage_state := BattleStateModel.new(odd_damage_encounter)
	odd_damage_state.begin()
	_expect(odd_damage_state.take_player_action(&"defend"), "defend should be available on the first turn")
	_expect(odd_damage_state.player["hp"] == 41, "defend should round half damage down")

	var insufficient_qi_state := BattleStateModel.new(encounter)
	insufficient_qi_state.begin()
	insufficient_qi_state.player["qi"] = 0
	_expect(
		not insufficient_qi_state.take_player_action(&"technique"),
		"technique should be rejected when Qi is insufficient"
	)
	_expect(
		insufficient_qi_state.enemy["hp"] == 25,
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
	_expect(fast_enemy_state.player["hp"] == 37,
		"faster enemy should attack and bleed should tick before player input")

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
	state.current_qi = 4
	var saved_record: Dictionary = state.to_save_record()
	_expect(int(saved_record["schema_version"]) == 3
		and saved_record.has("current_qi") and not saved_record.has("current_energy")
		and saved_record["combat_stats"].has("max_qi")
		and not saved_record["combat_stats"].has("max_energy")
		and saved_record.has("known_methods") and saved_record.has("active_style_id")
		and saved_record.has("opened_meridians") and saved_record.has("harvested_nodes"),
		"character records should use Qi and cultivation fields at schema version 3")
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
	_expect(restored.current_qi == 4 and int(restored.combat_stats["max_qi"]) == 6,
		"current and max Qi should round-trip")

	var legacy_record: Dictionary = saved_record.duplicate(true)
	legacy_record["schema_version"] = 1
	legacy_record["current_energy"] = legacy_record["current_qi"]
	legacy_record.erase("current_qi")
	legacy_record["combat_stats"]["max_energy"] = legacy_record["combat_stats"]["max_qi"]
	legacy_record["combat_stats"].erase("max_qi")
	for field in ["known_methods", "active_method_id", "known_styles", "active_style_id",
			"opened_meridians", "known_recipes", "harvested_nodes"]:
		legacy_record.erase(field)
	var migrated_character = CharacterStateModel.from_save_record(legacy_record)
	_expect(migrated_character != null,
		"version-1 character records should load through migration")
	if migrated_character != null:
		var migrated_saved: Dictionary = migrated_character.to_save_record()
		_expect(int(migrated_saved["schema_version"]) == 3
			and migrated_character.current_qi == 4
			and int(migrated_character.combat_stats["max_qi"]) == 6
			and migrated_character.inventory["healing_pill"] == 2
			and migrated_character.known_techniques["straight_palm"]["comprehension"] == 45
			and migrated_character.silver == 15 and migrated_character.training_insight == 3,
			"character migration should map energy to Qi and keep progression and inventory")

	var invalid_record: Dictionary = saved_record.duplicate(true)
	invalid_record["current_qi"] = 7
	_expect(
		not CharacterStateModel.validate_save_record(invalid_record).is_empty(),
		"record validation should reject current Qi above max Qi"
	)
	invalid_record = saved_record.duplicate(true)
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
	timeline.advance_days(7)
	timeline.record_event(&"qinghe_catastrophe")
	slot.current_timeline = timeline.to_save_record()
	var legacy := LegacyStateModel.empty()
	legacy.add_journal(
		&"qinghe_catastrophe",
		"On the eighth day, fire swept through Qinghe.",
		1,
		"1年1月8日"
	)
	legacy.retain_technique_comprehension(&"straight_palm", 25)
	slot.persistent_legacy = legacy.to_save_record()
	slot.settings["text_speed"] = "normal"
	slot.metadata["slot_name"] = "Test slot"

	var saved_record: Dictionary = slot.to_save_record()
	_expect(int(saved_record["schema_version"]) == 4,
		"save slots should write schema version 4")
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
		restored.persistent_legacy["journal"]["qinghe_catastrophe"]["text"].begins_with(
			"On the eighth day"
		),
		"save slot should retain legacy journal data separately"
	)
	_expect(
		int(restored.persistent_legacy["technique_comprehension"]["straight_palm"]) == 25,
		"save slot should retain technique comprehension separately"
	)
	_expect(
		int(restored.current_timeline["date"]["day"]) == 8
		and restored.current_timeline["events"].has("qinghe_catastrophe"),
		"save slot should retain timeline date and fired events"
	)
	_expect(restored.settings["text_speed"] == "normal", "save slot should retain settings")
	_expect(restored.metadata["slot_name"] == "Test slot", "save slot should retain metadata")

	var legacy_character: Dictionary = character.to_save_record()
	legacy_character["schema_version"] = 1
	legacy_character["current_energy"] = legacy_character["current_qi"]
	legacy_character.erase("current_qi")
	legacy_character["combat_stats"]["max_energy"] = legacy_character["combat_stats"]["max_qi"]
	legacy_character["combat_stats"].erase("max_qi")
	for field in ["known_methods", "active_method_id", "known_styles", "active_style_id",
			"opened_meridians", "known_recipes", "harvested_nodes"]:
		legacy_character.erase(field)
	legacy_character["inventory"] = {"healing_pill": 4}

	var migrated = SaveSlotModel.from_record(legacy_character)
	_expect(migrated != null, "character-only records should migrate into a versioned save slot")
	if migrated != null:
		var migrated_slot: Dictionary = migrated.to_save_record()
		_expect(
			int(migrated_slot["schema_version"]) == 4
			and int(migrated.current_character["schema_version"]) == 3
			and migrated.current_character.has("current_qi")
			and not migrated.current_character.has("current_energy")
			and migrated.current_character["inventory"]["healing_pill"] == 4
			and migrated.current_character["id"] == "young_disciple"
			and migrated.current_timeline.is_empty()
			and migrated.persistent_legacy.is_empty(),
			"character-only migration should preserve progress and inventory in a Qi slot"
		)

	var v1_slot := {
		"schema_version": 1,
		"current_character": legacy_character,
		"current_timeline": {
			"schema_version": 1,
			"quests": {"qinghe_road_toll": {"state": "completed", "outcome": "paid_bandit"}},
			"relationships": {"instructor_seo": -1},
		},
		"persistent_legacy": {},
		"settings": {"text_speed": "normal"},
		"metadata": {"slot_name": "Version one slot"},
	}
	_expect(SaveSlotModel.validate_record(v1_slot).is_empty(), "version-1 slots should be migratable")
	var migrated_v1 = SaveSlotModel.from_record(v1_slot)
	_expect(migrated_v1 != null, "version-1 slots should load through migration")
	if migrated_v1 != null:
		_expect(
			int(migrated_v1.to_save_record()["schema_version"]) == 4
			and int(migrated_v1.current_character["schema_version"]) == 3
			and int(migrated_v1.current_character["current_qi"]) == 6
			and int(migrated_v1.current_character["combat_stats"]["max_qi"]) == 6
			and migrated_v1.current_character["inventory"]["healing_pill"] == 4,
			"migrated slots should write the current schema and Qi character fields"
		)
		var migrated_timeline: Dictionary = migrated_v1.current_timeline
		_expect(
			int(migrated_timeline["schema_version"]) == 3
			and int(migrated_timeline["date"]["year"]) == 1
			and int(migrated_timeline["date"]["month"]) == 1
			and int(migrated_timeline["date"]["day"]) == 1
			and migrated_timeline["events"].is_empty()
			and migrated_timeline["quests"]["qinghe_road_toll"]["outcome"] == "paid_bandit",
			"version-1 timeline migration should add the start date and keep quest state"
		)
		_expect(
			migrated_v1.persistent_legacy.is_empty(),
			"version-1 empty legacy storage should stay valid after migration"
		)

	var v2_slot: Dictionary = saved_record.duplicate(true)
	v2_slot["schema_version"] = 2
	v2_slot["current_character"] = legacy_character
	v2_slot["metadata"]["slot_name"] = "Version two slot"
	_expect(SaveSlotModel.validate_record(v2_slot).is_empty(), "version-2 slots should be migratable")
	var migrated_v2 = SaveSlotModel.from_record(v2_slot)
	_expect(migrated_v2 != null, "version-2 slots should load through migration")
	if migrated_v2 != null:
		var migrated_v2_record: Dictionary = migrated_v2.to_save_record()
		_expect(
			int(migrated_v2_record["schema_version"]) == 4
			and int(migrated_v2.current_character["schema_version"]) == 3
			and int(migrated_v2.current_character["current_qi"]) == 6
			and migrated_v2.current_character["inventory"]["healing_pill"] == 4
			and migrated_v2.current_timeline["quests"]["qinghe_road_toll"]["outcome"] == "paid_bandit"
			and int(migrated_v2.current_timeline["date"]["day"]) == 8
			and migrated_v2.persistent_legacy["journal"].has("qinghe_catastrophe")
			and migrated_v2.metadata["slot_name"] == "Version two slot",
			"version-2 slot migration should keep timeline, legacy and slot metadata"
		)

	var invalid_record: Dictionary = saved_record.duplicate(true)
	invalid_record["schema_version"] = 5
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
	_expect(String(result["message"]).contains("Straight Palm"),
		"breakthrough failure should name the required technique")
	_expect(character.realm_id == &"third_rate", "failed breakthrough should not change realm")

	ProgressionRules.study_technique(character, &"straight_palm")
	result = ProgressionRules.attempt_breakthrough(character, definition)
	_expect(not result["success"] and String(result["message"]).contains("Straight Palm execution is locked")
		and String(result["message"]).contains("25 comprehension"),
		"breakthrough failure should explain the locked execution and comprehension target")
	ProgressionRules.practice_technique(character, &"straight_palm")
	result = ProgressionRules.attempt_breakthrough(character, definition)
	_expect(not result["success"] and String(result["message"]).contains("Straight Palm mastery is 0/20"),
		"breakthrough failure should show current and required mastery")
	ProgressionRules.record_technique_use(character, &"straight_palm")
	result = ProgressionRules.attempt_breakthrough(character, definition)
	_expect(not result["success"] and String(result["message"]).contains("Straight Palm mastery is 10/20"),
		"breakthrough failure should show the updated mastery progress")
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

func _test_item_and_status_rules() -> void:
	var items := ItemContent.load_all()
	_expect(items.size() >= 13, "authored items should load")
	for item_id in ["healing_pill", "straight_palm_manual", "travel_ration",
			"moonleaf_herb", "iron_ore", "iron_staff", "qi_pill", "antidote_pill"]:
		_expect(items.has(item_id), "item '%s' should load" % item_id)
	_expect(ItemContent.CATEGORIES.size() == 12,
		"the item schema should list all twelve categories")
	var pill: Dictionary = items.get("healing_pill", {})
	var manual: Dictionary = items.get("straight_palm_manual", {})
	var ration: Dictionary = items.get("travel_ration", {})
	_expect(pill.get("category") == "potion" and pill.get("icon") == "icons/item_healing_pill.png",
		"healing pill should be a potion with its drawn pill icon")
	_expect(manual.get("category") == "skill_book"
		and manual.get("icon") == "icons/item_skill_book.png",
		"Straight Palm Manual should be a skill book with its staged icon")
	_expect(ration.get("category") == "consumable"
		and ration.get("icon") == "icons/item_consumable_bread.png",
		"travel ration should be a consumable with its staged icon")
	if pill.is_empty() or manual.is_empty() or ration.is_empty():
		return

	var character := _load_starting_character_state()
	_expect(character != null, "starting character should be available for item tests")
	if character == null:
		return
	_expect(int(character.inventory.get("healing_pill", 0)) == 1
		and int(character.inventory.get("straight_palm_manual", 0)) == 1
		and int(character.inventory.get("travel_ration", 0)) == 2,
		"starting inventory should carry the pill, manual and two rations")

	var full_hp_result: Dictionary = InventoryRules.use_item(
		character, &"travel_ration", &"field", ration
	)
	var full_hp_reason := InventoryRules.unavailable_reason(character, ration, &"field")
	_expect(not full_hp_result["success"] and full_hp_reason == "HP is already full."
		and int(character.inventory.get("travel_ration", 0)) == 2,
		"failed field use at full HP should not consume the ration and should explain why")
	character.current_hp = 30
	var ration_result: Dictionary = InventoryRules.use_item(
		character, &"travel_ration", &"field", ration
	)
	_expect(ration_result["success"] and character.current_hp == 35
		and int(character.inventory.get("travel_ration", 0)) == 1,
		"travel ration should restore 5 HP and consume one item")
	var battle_ration: Dictionary = InventoryRules.use_item(
		character, &"travel_ration", &"battle", ration
	)
	_expect(not battle_ration["success"]
		and int(character.inventory.get("travel_ration", 0)) == 1,
		"field-only rations should not be usable in battle")

	var read_result: Dictionary = InventoryRules.use_item(
		character, &"straight_palm_manual", &"field", manual
	)
	_expect(read_result["success"]
		and int(character.known_techniques["straight_palm"]["comprehension"]) == 25
		and not character.inventory.has("straight_palm_manual")
		and character.known_techniques["straight_palm"]["execution_unlocked"] == false,
		"reading the manual should add 25 comprehension and consume the book")
	var battle_manual: Dictionary = InventoryRules.use_item(
		character, &"straight_palm_manual", &"battle", manual
	)
	_expect(not battle_manual["success"], "books should not be readable in battle")
	var pill_result: Dictionary = InventoryRules.use_item(
		character, &"healing_pill", &"field", pill
	)
	_expect(pill_result["success"] and character.current_hp == 42
		and not character.inventory.has("healing_pill"),
		"healing pill should heal up to max HP and be consumed")
	var missing_item: Dictionary = InventoryRules.use_item(
		character, &"healing_pill", &"field", pill
	)
	_expect(not missing_item["success"]
		and String(missing_item["message"]).contains("do not own"),
		"using an unowned item should fail and explain why")

	var capped := _load_starting_character_state()
	capped.known_techniques["straight_palm"] = {
		"comprehension": 100,
		"mastery": 25,
		"execution_unlocked": true,
	}
	var capped_read: Dictionary = InventoryRules.use_item(
		capped, &"straight_palm_manual", &"field", manual
	)
	_expect(not capped_read["success"]
		and int(capped.inventory.get("straight_palm_manual", 0)) == 1
		and int(capped.known_techniques["straight_palm"]["comprehension"]) == 100,
		"reading at max comprehension should fail without consuming the book")

	var definitions := StatusContent.load_all()
	_expect(definitions.has("guard") and definitions.has("stagger")
		and definitions.has("bleed") and definitions.has("poison"),
		"guard, stagger, bleed and poison should load")
	var bleed: Dictionary = definitions.get("bleed", {})
	var guard: Dictionary = definitions.get("guard", {})
	var stagger: Dictionary = definitions.get("stagger", {})
	if bleed.is_empty() or guard.is_empty() or stagger.is_empty():
		return
	var active: Array = []
	var applied: Dictionary = StatusRules.apply(active, bleed)
	_expect(applied["success"] and active.size() == 1 and int(active[0]["turns"]) == 2,
		"bleed should apply for two turns")
	active[0]["turns"] = 1
	var refreshed: Dictionary = StatusRules.apply(active, bleed)
	_expect(refreshed["refreshed"] and int(active[0]["turns"]) == 2,
		"reapplying a status should refresh it to the higher duration")
	var tick: Dictionary = StatusRules.turn_damage(active, definitions)
	_expect(int(tick["damage"]) == 1 and tick["events"].size() == 1,
		"bleed should deal one damage at turn start")
	StatusRules.end_turn(active, definitions)
	_expect(active.size() == 1 and int(active[0]["turns"]) == 1,
		"bleed should keep one turn after the first turn ends")
	var expired: Array = StatusRules.end_turn(active, definitions)
	_expect(active.is_empty() and expired.size() == 1 and expired[0]["status_id"] == "bleed",
		"bleed should expire after its second turn")
	var guarded: Array = []
	StatusRules.apply(guarded, guard)
	_expect(StatusRules.incoming_damage_percent(guarded, definitions) == 50,
		"guard should halve incoming damage")
	StatusRules.end_turn(guarded, definitions)
	_expect(guarded.size() == 1, "guard should wait for a hit instead of fading on its own turn")
	var consumed: Array = StatusRules.consume_on_hit(guarded, definitions)
	_expect(guarded.is_empty() and consumed == ["Guard"],
		"guard should end after it absorbs a hit")
	var staggered: Array = []
	StatusRules.apply(staggered, stagger)
	_expect(StatusRules.outgoing_modifier(staggered, definitions) == -2,
		"stagger should reduce outgoing damage by 2")
	var bad_status: Dictionary = bleed.duplicate(true)
	bad_status["effects"] = {"turn_damage": 0}
	_expect(not StatusRules.validate_definition(bad_status).is_empty(),
		"status validation should reject zero turn damage")

func _test_status_inventory_panel() -> void:
	var test_save_path := "user://murim_test_status_panel_save.json"
	_remove_test_save(test_save_path)
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.save_slot_path = test_save_path
	var hud: Control = game.get_node("CanvasLayer/HUD")
	var panel: Control = game.get_node("CanvasLayer/StatusInventoryPanel")
	var pause: Control = game.get_node("CanvasLayer/PausePanel")
	game._pause_game()
	await get_tree().process_frame
	_expect(pause.visible, "pause should open before the status command")
	_press_pause_command(game, "Status")
	await get_tree().process_frame
	_expect(panel.visible and not pause.visible,
		"the Status pause command should open the status panel")
	_expect(not hud.visible, "the status panel should hide the HUD")
	_expect(not game.player.is_physics_processing(),
		"the status panel should freeze exploration")
	var summary := panel.get_node("Window/StatusPage/Summary") as Label
	var details := panel.get_node("Window/StatusPage/Details") as Label
	_expect(summary.text.contains("Young Disciple") and summary.text.contains("Qi 6/6")
		and summary.text.contains("1年1月1日")
		and summary.text.contains("Life 1"),
		"the Status tab should show the character, Qi, date and life count")
	_expect(details.text.contains("Strength 5") and details.text.contains("Training Staff")
		and details.text.contains("Straight Palm: Not studied"),
		"the Status tab should show attributes, equipment and technique progress")
	game.player.position = _actor_spot(game, "InstructorSeo")
	game.player.facing = Vector2.UP
	game._unhandled_input(_action_event(&"interact"))
	_expect(not game.get_node("CanvasLayer/DialoguePanel").visible,
		"the status panel should block world interaction")
	game._unhandled_input(_action_event(&"menu"))
	_expect(panel.visible and not pause.visible,
		"the status panel should block pause input")
	(panel.get_node("Window/InventoryTab") as Button).pressed.emit()
	await get_tree().process_frame
	_expect(panel.get_node("Window/InventoryPage").visible,
		"Inventory tab should switch pages")
	_expect((panel.get_node("Window/InventoryTab") as Button).button_pressed
		and not (panel.get_node("Window/StatusTab") as Button).button_pressed,
		"the Inventory tab should be marked as the active tab")
	var feedback_label := panel.get_node("Window/InventoryPage/Feedback") as Label
	_expect(feedback_label != null, "the inventory should carry a feedback line")
	var item_list := panel.get_node("Window/InventoryPage/ItemScroll/ItemList") as VBoxContainer
	_expect(item_list.get_node_or_null("Item_healing_pill") is Button
		and item_list.get_node_or_null("Item_straight_palm_manual") is Button
		and item_list.get_node_or_null("Item_travel_ration") is Button,
		"the inventory should group all owned items with stable row names")
	var headings: Array[String] = []
	for child in item_list.get_children():
		if child is Label:
			headings.append((child as Label).text)
	_expect(headings.has("Skill Books") and headings.has("Potions")
		and headings.has("Consumables"),
		"owned items should show their category headings")
	var manual_button := item_list.get_node("Item_straight_palm_manual") as Button
	_expect(manual_button.icon != null, "item rows should show their staged icon")
	manual_button.pressed.emit()
	var action := panel.get_node("Window/InventoryPage/DetailPanel/Action") as Button
	_expect(action.text == "Read" and not action.disabled,
		"the manual should offer a Read action")
	action.pressed.emit()
	await get_tree().process_frame
	_expect(int(game.character_state.known_techniques["straight_palm"]["comprehension"]) == 25
		and not game.character_state.inventory.has("straight_palm_manual"),
		"the inventory panel should study Straight Palm and consume the manual")
	_expect(item_list.get_node_or_null("Item_straight_palm_manual") == null,
		"a consumed book should disappear from the inventory list")
	var status_label := panel.get_node("Window/InventoryPage/DetailPanel/ItemStatus") as Label
	_expect(feedback_label.text.contains("Read Straight Palm Manual"),
		"the panel should report a successful item action in the feedback line")
	_expect(not status_label.text.contains("Read Straight Palm Manual"),
		"the item status line should not keep feedback from a consumed item")
	var read_focus: Control = panel.get_viewport().gui_get_focus_owner()
	_expect(read_focus is Button and not (read_focus as Button).disabled
		and String(read_focus.name).begins_with("Item_"),
		"focus should return to the selected item row after reading a book")
	game.character_state.current_hp = 40
	(panel.get_node("Window/StatusTab") as Button).pressed.emit()
	_expect((panel.get_node("Window/StatusTab") as Button).button_pressed
		and not (panel.get_node("Window/InventoryTab") as Button).button_pressed,
		"the Status tab should be marked as the active tab")
	(panel.get_node("Window/InventoryTab") as Button).pressed.emit()
	await get_tree().process_frame
	var ration_button := item_list.get_node("Item_travel_ration") as Button
	ration_button.pressed.emit()
	_expect(action.text == "Use" and not action.disabled,
		"the ration should be usable when HP is below maximum")
	_expect(feedback_label.text.is_empty(),
		"choosing another item should clear earlier action feedback")
	action.pressed.emit()
	await get_tree().process_frame
	_expect(game.character_state.current_hp == 42
		and int(game.character_state.inventory.get("travel_ration", 0)) == 1,
		"using a ration in the panel should heal and consume one")
	_expect(feedback_label.text.contains("Used Travel Ration"),
		"the feedback line should report the ration use")
	var ration_focus: Control = panel.get_viewport().gui_get_focus_owner()
	_expect(ration_focus == item_list.get_node("Item_travel_ration"),
		"focus should stay on the used item row after the action refreshes")
	var pill_button := item_list.get_node("Item_healing_pill") as Button
	pill_button.pressed.emit()
	_expect(action.disabled and status_label.text.contains("HP is already full"),
		"a full-HP character should see why the healing pill cannot be used")
	_expect(feedback_label.text.is_empty(),
		"the detail status should show the disabled reason, not stale feedback")
	action.pressed.emit()
	_expect(game.character_state.inventory.has("healing_pill"),
		"a failed field use should not consume the healing pill")
	var failed_focus: Control = panel.get_viewport().gui_get_focus_owner()
	_expect(failed_focus != null and failed_focus == item_list.get_node_or_null("Item_healing_pill"),
		"focus should move to the selected row when the Action button is disabled")
	(panel.get_node("Window/Close") as Button).pressed.emit()
	await get_tree().process_frame
	_expect(not panel.visible and hud.visible and game.player.is_physics_processing(),
		"closing the panel should restore the HUD and exploration")
	_expect((game.get_node("CanvasLayer/HUD/Panel/QiText") as Label).text == "Qi  6 / 6",
		"the HUD should use the Qi label after closing the panel")
	game._pause_game()
	_press_pause_command(game, "Save")
	game.character_state.inventory["travel_ration"] = 0
	game.character_state.inventory["healing_pill"] = 5
	_press_pause_command(game, "Load")
	_expect(not game.character_state.inventory.has("straight_palm_manual")
		and int(game.character_state.inventory.get("travel_ration", 0)) == 1
		and int(game.character_state.inventory.get("healing_pill", 0)) == 1
		and int(game.character_state.known_techniques["straight_palm"]["comprehension"]) == 25,
		"save and load should keep consumed items and comprehension")
	game.queue_free()
	await get_tree().process_frame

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
	var item_command := battle.get_node("Panel/Margin/Content/Commands/Item") as Button
	item_command.grab_focus()
	item_command.pressed.emit()
	var chooser := battle.get_node_or_null("ItemChooser") as Control
	_expect(chooser != null, "item button should open the battle item chooser")
	var chosen: Button = null
	if chooser != null:
		for child in chooser.get_child(0).get_children():
			if child is Button and not (child as Button).disabled:
				chosen = child
				break
	_expect(chosen != null, "the chooser should list an enabled Healing Pill")
	if chosen != null:
		chosen.pressed.emit()
	_expect(battle.state.item_quantity == 0 and battle.state.player["hp"] == 37,
		"item chooser should consume the healing item and keep the bleed state")
	var item_focus: Control = battle.get_viewport().gui_get_focus_owner()
	_expect(item_focus is Button and not (item_focus as Button).disabled
		and item_focus != item_command,
		"battle focus should move off a command that becomes disabled")
	battle.get_node("Panel/Margin/Content/Commands/Technique").pressed.emit()
	_expect(battle.state.player["qi"] == 3, "technique button should spend Qi")
	_expect(battle.state.enemy["hp"] == 4 and battle.state.player["hp"] == 34,
		"Straight Palm should stagger the enemy and reduce its counter damage")
	var enemy_badges := battle.get_node(
		"Panel/Margin/Content/Combatants/EnemyCard/Rows/Header/StatusRow"
	)
	var player_badges := battle.get_node(
		"Panel/Margin/Content/Combatants/PlayerCard/Rows/Header/StatusRow"
	)
	_expect(enemy_badges.get_node_or_null("Status_stagger") != null
		and enemy_badges.get_node("Status_stagger/Turns").text == "1"
		and enemy_badges.get_node("Status_stagger/Icon").texture != null,
		"the enemy card should show a stagger badge with icon and remaining turns")
	_expect(player_badges.get_node_or_null("Status_bleed") != null
		and player_badges.get_node("Status_bleed/Turns").text == "2"
		and player_badges.get_node("Status_bleed/Icon").texture != null,
		"the player card should show a bleed badge with icon and remaining turns")
	battle.get_node("Panel/Margin/Content/Commands/Technique").pressed.emit()
	_expect(battle.state.outcome == &"victory", "attack button should finish the encounter")
	_expect(battle.state.technique_uses == 2, "battle should record technique use for mastery")
	var post_battle_hp: int = battle.state.player["hp"]
	var post_battle_qi: int = battle.state.player["qi"]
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
		and game.character_state.current_qi == post_battle_qi,
		"victory should preserve current HP and Qi in character state"
	)
	_expect(
		not game.character_state.inventory.has("healing_pill"),
		"battle item use should consume the current-character inventory item"
	)

	var return_button := battle.get_node("Panel/Margin/Content/Return") as Button
	await get_tree().create_timer(0.65).timeout
	_expect(return_button.visible
		and battle.get_viewport().gui_get_focus_owner() == return_button,
		"battle focus should move to Return when the outcome appears")
	return_button.pressed.emit()
	await get_tree().process_frame
	_expect(game._battle_screen == null, "return command should close the battle screen")
	_expect(game.player.is_physics_processing(), "returning should resume exploration")
	var bandit := game.current_map.get_node("RoadsideBandit") as Node2D
	_expect(not bandit.available, "victory should disable this encounter for the session")
	game.player.position = _actor_spot(game, "InstructorSeo")
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "Instructor Seo should remain available after battle")
	dialogue_panel.get_node("Window/Options/Option_train").pressed.emit()
	training_panel.get_node("Window/Breakthrough").pressed.emit()
	_expect(game.character_state.realm_id == &"second_rate", "training interface should offer the breakthrough")
	_expect(game.character_state.training_insight == 25, "breakthrough should spend training insight")
	training_panel.get_node("Window/Close").pressed.emit()
	_press_pause_command(game, "Save")
	_expect(game._message_label.text == "Game saved.", "save button should write the current save slot")
	game.character_state.realm_id = &"third_rate"
	game.character_state.silver = 0
	_press_pause_command(game, "Load")
	_expect(game.character_state.realm_id == &"second_rate", "load button should restore the saved realm")
	_expect(game.character_state.silver == 25, "load button should restore character rewards")
	_expect(
		game.timeline_state.quest_outcome(&"qinghe_road_toll") == "defeated_bandit",
		"load button should restore the quest outcome"
	)
	_expect(
		game.character_state.current_hp == post_battle_hp
		and game.character_state.current_qi == post_battle_qi,
		"load button should restore current HP and Qi"
	)
	_expect(
		game.character_state.known_techniques["straight_palm"]["mastery"] == 20,
		"load button should restore technique progress"
	)
	game.player.position = Vector2(465.0, 440.0)
	game.player.facing = Vector2.UP
	_expect(game.try_interact(), "player should be able to leave after victory")
	game.player.position = Vector2(320.0, 262.0)
	game.current_map._process(0.016)
	_expect(game.current_map.map_id == &"village", "player should be able to return to the village")
	bandit = game.current_map.get_node("RoadsideBandit") as Node2D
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
	game.character_state.current_hp = 1
	game.character_state.current_qi = 0
	_expect(battle.choose_action(&"attack"), "player action should advance to the enemy turn")
	_expect(battle.state.outcome == &"defeat", "enemy attack should be able to defeat the player")
	_expect(battle.state.player["hp"] == 0,
		"the defeat result should keep the battle HP at zero")
	_expect(
		game.character_state.silver == 0 and game.character_state.training_insight == 0,
		"defeat should grant no character rewards"
	)
	_expect(
		game.character_state.current_hp == 1,
		"defeat recovery should wait until the result screen closes"
	)
	_expect(
		game.timeline_state.quest_state(&"qinghe_road_toll") == &"not_started",
		"defeat should not settle the quest"
	)
	battle.get_node("Panel/Margin/Content/Return").pressed.emit()
	await get_tree().process_frame
	_expect(
		game.character_state.current_hp == game.character_state.combat_stats["max_hp"]
			and game.character_state.current_qi == game.character_state.combat_stats["max_qi"],
		"closing the defeat result should restore HP and Qi for a no-penalty retry"
	)
	_expect(game._message_label.text.contains("Recovered at Qinghe"),
		"closing the defeat result should explain the recovery")

	var bandit := game.current_map.get_node("RoadsideBandit") as Node2D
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
		not _has_option(offer_options, "warn_seo"),
		"Seo's previous-life warning should stay hidden without the journal entry"
	)
	var legacy_for_dialogue := LegacyStateModel.empty()
	legacy_for_dialogue.add_journal(
		&"qinghe_catastrophe",
		"Fire swept through Qinghe.",
		1,
		"1年1月8日"
	)
	var legacy_context := context.duplicate()
	legacy_context["legacy"] = legacy_for_dialogue
	_expect(
		_has_option(
			DialogueRules.available_options(seo, &"greeting_offer", legacy_context),
			"warn_seo"
		),
		"previous-life journal knowledge should unlock Seo's warning option"
	)
	_expect(
		DialogueRules.find_option(seo, &"greeting_offer", &"warn_seo").get("next") == "qinghe_warning",
		"Seo's warning option should lead to the new knowledge node"
	)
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
	broken["nodes"]["greeting_offer"]["options"][1]["requires"] = {"legacy_journal": ""}
	_expect(
		not DialogueRules.validate_definition(broken).is_empty(),
		"dialogue validation should require a stable legacy journal ID"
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
	var fresh_record := timeline.to_save_record()
	_expect(
		int(fresh_record["schema_version"]) == 3
		and int(fresh_record["date"]["year"]) == 1
		and int(fresh_record["date"]["month"]) == 1
		and int(fresh_record["date"]["day"]) == 1
		and fresh_record["events"].is_empty(),
		"a fresh timeline should start on 1年1月1日 with no fired events"
	)
	var calendar := TimelineStateModel.empty()
	calendar.advance_days(29)
	_expect(calendar.date_text() == "1年1月30日", "day advancement should stop at day 30")
	calendar.advance_days(1)
	_expect(calendar.date_text() == "1年2月1日", "advancement should roll into the next month")
	calendar.advance_days(329)
	_expect(
		calendar.date_text() == "1年12月30日",
		"advancement should reach the last day of the year"
	)
	calendar.advance_days(1)
	_expect(calendar.date_text() == "2年1月1日", "advancement should roll into the next year")
	_expect(
		timeline.quest_state(&"qinghe_road_toll") == &"not_started",
		"an absent quest should read as not started"
	)
	timeline.quests["qinghe_road_toll"] = {"state": "completed", "outcome": "defeated_bandit"}
	timeline.add_relationship(&"instructor_seo", 1)
	timeline.record_event(&"qinghe_catastrophe")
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
	_expect(
		restored.has_event(&"qinghe_catastrophe")
		and int(restored.events["qinghe_catastrophe"]["day"]) == 0,
		"fired events and their firing day should round-trip"
	)
	var migrated_timeline := TimelineStateModel.from_record({
		"schema_version": 1,
		"quests": {"qinghe_road_toll": {"state": "completed", "outcome": "paid_bandit"}},
		"relationships": {"instructor_seo": 1},
	})
	_expect(
		migrated_timeline != null
		and migrated_timeline.date_text() == "1年1月1日"
		and migrated_timeline.quest_outcome(&"qinghe_road_toll") == "paid_bandit"
		and migrated_timeline.events.is_empty(),
		"version-1 timelines should migrate to the calendar schema"
	)

	var invalid: Dictionary = record.duplicate(true)
	invalid["schema_version"] = 4
	_expect(
		not TimelineStateModel.validate_record(invalid).is_empty(),
		"timeline validation should reject unsupported versions"
	)
	invalid = record.duplicate(true)
	invalid["date"]["day"] = 31
	_expect(
		not TimelineStateModel.validate_record(invalid).is_empty(),
		"timeline validation should reject an invalid calendar date"
	)
	invalid = record.duplicate(true)
	invalid["events"]["qinghe_catastrophe"]["day"] = -1
	_expect(
		not TimelineStateModel.validate_record(invalid).is_empty(),
		"timeline validation should reject a negative event day"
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

func _test_legacy_event_and_regression_rules() -> void:
	var legacy := LegacyStateModel.empty()
	_expect(LegacyStateModel.validate_record({}).is_empty(),
		"an empty legacy record should stay valid")
	_expect(LegacyStateModel.validate_record(legacy.to_save_record()).is_empty(),
		"a fresh legacy record should validate")
	_expect(legacy.life_count == 1, "a new legacy should start in life one")
	legacy.add_journal(
		&"qinghe_catastrophe",
		"The night of embers took Qinghe.",
		1,
		"1年1月8日"
	)
	_expect(legacy.knows_journal(&"qinghe_catastrophe"),
		"legacy should remember recorded journal entries")
	var restored_legacy := LegacyStateModel.from_record(legacy.to_save_record())
	_expect(
		restored_legacy != null and restored_legacy.knows_journal(&"qinghe_catastrophe"),
		"legacy journal entries should survive serialization"
	)
	var invalid_legacy: Dictionary = legacy.to_save_record()
	invalid_legacy["life_count"] = 0
	_expect(
		not LegacyStateModel.validate_record(invalid_legacy).is_empty(),
		"legacy validation should reject a non-positive life count"
	)
	invalid_legacy = legacy.to_save_record()
	invalid_legacy["technique_comprehension"]["straight_palm"] = 101
	_expect(
		not LegacyStateModel.validate_record(invalid_legacy).is_empty(),
		"legacy validation should reject out-of-range comprehension"
	)
	invalid_legacy = legacy.to_save_record()
	invalid_legacy["journal"] = []
	_expect(
		not LegacyStateModel.validate_record(invalid_legacy).is_empty(),
		"legacy validation should reject malformed journal records"
	)

	var events := EventContentLoader.load_all()
	_expect(events.size() == 2, "authored time events should load")
	var catastrophe := EventContentLoader.load_definition(&"qinghe_catastrophe")
	var averted := EventContentLoader.load_definition(&"qinghe_catastrophe_averted")
	_expect(not catastrophe.is_empty() and not averted.is_empty(),
		"both authored Qinghe events should validate")
	if catastrophe.is_empty() or averted.is_empty():
		return
	_expect(EventRules.validate_definition(catastrophe).is_empty(),
		"the first-life event definition should validate")
	var event_timeline := TimelineStateModel.empty()
	var empty_legacy := LegacyStateModel.empty()
	_expect(not EventRules.is_due(catastrophe, event_timeline, empty_legacy),
		"events should wait for their trigger date")
	event_timeline.advance_days(7)
	var first_due: Dictionary = EventRules.available_event(events, event_timeline, empty_legacy)
	_expect(first_due.get("id") == "qinghe_catastrophe",
		"the first life should schedule the catastrophe")
	var knowing_legacy := LegacyStateModel.empty()
	knowing_legacy.add_journal(
		&"qinghe_catastrophe", "Fire swept Qinghe.", 1, "1年1月8日"
	)
	var second_due: Dictionary = EventRules.available_event(
		events, event_timeline, knowing_legacy
	)
	_expect(second_due.get("id") == "qinghe_catastrophe_averted",
		"journal knowledge should select the changed second-life event")
	var broken_event: Dictionary = catastrophe.duplicate(true)
	broken_event["trigger_date"]["day"] = 31
	_expect(not EventRules.validate_definition(broken_event).is_empty(),
		"event validation should reject an invalid trigger date")
	broken_event = catastrophe.duplicate(true)
	broken_event["requires_legacy_journal"] = ["qinghe_catastrophe"]
	_expect(not EventRules.validate_definition(broken_event).is_empty(),
		"event validation should reject contradictory journal conditions")

	var character := _load_starting_character_state()
	_expect(character != null, "starting character should be available for regression tests")
	if character == null:
		return
	ProgressionRules.study_technique(character, &"straight_palm")
	ProgressionRules.study_technique(character, &"straight_palm")
	ProgressionRules.practice_technique(character, &"straight_palm")
	ProgressionRules.record_technique_use(character, &"straight_palm")
	character.attributes["strength"] = 9
	character.realm_id = &"second_rate"
	character.current_hp = 5
	character.current_qi = 1
	character.silver = 30
	character.training_insight = 4
	character.inventory["healing_pill"] = 3
	character.equipment["weapon_id"] = ""
	var old_timeline := TimelineStateModel.empty()
	old_timeline.advance_days(7)
	old_timeline.quests["qinghe_road_toll"] = {
		"state": "completed", "outcome": "defeated_bandit",
	}
	old_timeline.add_relationship(&"instructor_seo", 1)
	old_timeline.record_event(&"qinghe_catastrophe")
	var old_legacy := LegacyStateModel.empty()
	old_legacy.add_journal(
		&"qinghe_catastrophe", "The night of embers took Qinghe.", 1, "1年1月8日"
	)
	var origin := _load_content("characters", "young_disciple")
	var result: Dictionary = RegressionRules.regress(
		character,
		old_timeline,
		old_legacy,
		{"year": 1, "month": 1, "day": 1},
		"Qinghe burned on the eighth day.",
		origin
	)
	_expect(result["success"], "valid regression inputs should create a new life")
	if not result["success"]:
		return
	var new_character: CharacterState = result["character"]
	var new_timeline: TimelineState = result["timeline"]
	var new_legacy: LegacyState = result["legacy"]
	_expect(
		new_character.attributes["strength"] == 5
		and new_character.realm_id == &"third_rate"
		and new_character.silver == 0
		and new_character.training_insight == 0
		and new_character.current_hp == 42
		and new_character.current_qi == 6
		and new_character.inventory.get("healing_pill", 0) == 1
		and new_character.inventory.get("straight_palm_manual", 0) == 1
		and new_character.inventory.get("travel_ration", 0) == 2
		and new_character.equipment["weapon_id"] == "training_staff",
		"regression should reset the body, realm, resources, equipment, and inventory"
	)
	var palm: Dictionary = new_character.known_techniques.get("straight_palm", {})
	_expect(
		palm.get("comprehension") == 50
		and palm.get("mastery") == 0
		and palm.get("execution_unlocked") == false,
		"regression should reapply retained comprehension but not execution or mastery"
	)
	_expect(
		new_timeline.date_text() == "1年1月1日"
		and new_timeline.quest_state(&"qinghe_road_toll") == &"not_started"
		and new_timeline.relationship(&"instructor_seo") == 0
		and new_timeline.events.is_empty(),
		"regression should initialize a fresh timeline at the target date"
	)
	_expect(
		new_legacy.life_count == 2
		and new_legacy.knows_journal(&"qinghe_catastrophe")
		and new_legacy.comprehension(&"straight_palm") == 50
		and new_legacy.previous_lives.size() == 1
		and int(new_legacy.previous_lives[0]["life"]) == 1
		and new_legacy.previous_lives[0]["ended_date"] == "1年1月8日"
		and new_legacy.previous_lives[0]["timeline"]["quests"]["qinghe_road_toll"]["outcome"]
		== "defeated_bandit",
		"regression should retain journal, comprehension, and previous-life history"
	)
	_expect(LegacyStateModel.validate_record(new_legacy.to_save_record()).is_empty(),
		"a regressed legacy record should validate")
	var failed: Dictionary = RegressionRules.regress(
		character, old_timeline, old_legacy, {"year": 1, "month": 1, "day": 1}, "Bad origin.", {}
	)
	_expect(not failed["success"], "regression should fail without a valid origin definition")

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

	_press_pause_command(game, "Save")
	_expect(game._message_label.text == "Game saved.", "the save should include the current timeline")
	game.timeline_state = TimelineStateModel.empty()
	game.character_state.silver = 0
	game.character_state.training_insight = 0
	_press_pause_command(game, "Load")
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
	var hidden_bandit = _bandit(reloaded)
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

func _test_training_time_contract() -> void:
	_expect(ProgressionRules.training_time_days(&"study") == 1,
		"Study should cost one day")
	_expect(ProgressionRules.training_time_days(&"practice") == 1,
		"Practice should cost one day")
	_expect(ProgressionRules.training_time_days(&"focused_practice") == 2,
		"Focused Practice should cost two days")
	_expect(ProgressionRules.training_time_days(&"breakthrough") == 2,
		"Breakthrough should cost two days")
	_expect(ProgressionRules.training_time_days(&"unknown_action") == 0,
		"unknown actions should cost no time")

	# Full Study -> Practice -> Focused Practice -> Breakthrough flow on the
	# standalone panel: successful actions emit their day cost, failures do not.
	var character := _load_starting_character_state()
	var definition: Variant = JSON.parse_string(FileAccess.get_file_as_string(
		"res://data/breakthroughs/third_to_second_rate.json"))
	_expect(definition is Dictionary and character != null,
		"training flow fixtures should load")
	if not definition is Dictionary or character == null:
		return
	character.training_insight = 10
	var timeline := TimelineStateModel.empty()
	var resolving: Array = []
	var training: Control = load("res://scenes/ui/training_panel.tscn").instantiate()
	add_child(training)
	await get_tree().process_frame
	training.action_resolved.connect(func(action_id: StringName, days: int, message: String) -> void:
		resolving.append([action_id, days, message]))
	training.open(character, definition, timeline)
	await get_tree().process_frame
	_expect(training.get_node("Window/TimeLine").text.contains("1年1月1日")
		and training.get_node("Window/TimeLine").text.contains("Successful actions pass time"),
		"training should show the current date and the time-cost rule")
	_expect(training.get_node("Window/Study").text.contains("1d")
		and training.get_node("Window/Practice").text.contains("1d")
		and training.get_node("Window/FocusedPractice").text.contains("2d")
		and training.get_node("Window/Breakthrough").text.contains("2d"),
		"every training button should show its day cost before clicking")
	training.get_node("Window/Study").pressed.emit()
	training.get_node("Window/Practice").pressed.emit()
	for _round in range(4):
		training.get_node("Window/FocusedPractice").pressed.emit()
	training.get_node("Window/Breakthrough").pressed.emit()
	_expect(character.realm_id == &"second_rate",
		"the full instructor flow should reach the breakthrough")
	_expect(character.known_techniques["straight_palm"]["mastery"] == 20,
		"focused practice should build the mastery needed for breakthrough")
	_expect(resolving.size() == 7, "each successful instructor action should emit once")
	if resolving.size() == 7:
		var expected_ids := [&"study", &"practice", &"focused_practice", &"focused_practice",
			&"focused_practice", &"focused_practice", &"breakthrough"]
		var expected_days := [1, 1, 2, 2, 2, 2, 2]
		for index in range(7):
			_expect(resolving[index][0] == expected_ids[index]
				and resolving[index][1] == expected_days[index]
				and not String(resolving[index][2]).is_empty(),
				"successful action %d should report its action id, day cost and message" % index)
	var count_before := resolving.size()
	training.get_node("Window/Practice").pressed.emit()
	_expect(resolving.size() == count_before,
		"a failed instructor action should not emit action_resolved")
	training.queue_free()
	await get_tree().process_frame

	# In Game, a successful action advances the date under the Stinger; a
	# failed action keeps the date and the refreshed panel stays usable.
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	var game_panel: Control = game.get_node("CanvasLayer/TrainingPanel")
	var game_resolved: Array = []
	game_panel.action_resolved.connect(
		func(action_id: StringName, days: int, message: String) -> void:
			game_resolved.append([action_id, days, message]))
	var dialogue := _open_seo_dialogue(game)
	_expect(_press_option(dialogue, "train"), "Seo should open training for the time-flow test")
	await get_tree().process_frame
	game_panel.get_node("Window/Study").pressed.emit()
	_expect(game_resolved.size() == 1 and game_resolved[0][1] == 1,
		"successful Study should emit its day cost once")
	_expect(game.timeline_state.date_text() == "1年1月2日",
		"successful Study should advance the calendar by one day")
	_expect(game_panel.visible and not game_panel.is_busy(),
		"the training panel should stay open and responsive after the Stinger")
	_expect(game_panel.get_node("Window/TimeLine").text.contains("1年1月2日")
		and game_panel.get_node("Window/Message").text.contains("1 day passes"),
		"the refreshed panel should show the new date and result message")
	var focused := get_viewport().gui_get_focus_owner() as Button
	_expect(focused != null and game_panel.is_ancestor_of(focused) and not focused.disabled,
		"focus should stay on an enabled training action after time passes")
	game_panel.get_node("Window/Practice").pressed.emit()
	_expect(game.timeline_state.date_text() == "1年1月3日",
		"successful Practice should advance the calendar by one day")
	var resolved_before_fail := game_resolved.size()
	game_panel.get_node("Window/Practice").pressed.emit()
	_expect(game_resolved.size() == resolved_before_fail,
		"failed Practice should emit no action_resolved")
	_expect(game.timeline_state.date_text() == "1年1月3日",
		"failed Practice should cost no time")
	_expect(game_panel.visible and not game_panel.is_busy(),
		"failed actions should leave the panel open without a transition lock")
	game_panel.get_node("Window/Close").pressed.emit()
	await get_tree().process_frame
	game.queue_free()
	await get_tree().process_frame


func _test_training_regression_flow() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	# Move to Day 7 so the next Study day resolves the Day 8 catastrophe.
	game.timeline_state.advance_days(6)
	game._refresh_time_display()
	var panel: Control = game.get_node("CanvasLayer/TrainingPanel")
	var dialogue := _open_seo_dialogue(game)
	_expect(_press_option(dialogue, "train"), "training should open on Day 7")
	await get_tree().process_frame
	_expect(panel.get_node("Window/TimeLine").text.contains("1年1月7日"),
		"the training date line should show Day 7 before the lesson")
	panel.get_node("Window/Study").pressed.emit()
	await get_tree().process_frame
	_expect(not panel.visible and not panel.is_busy(),
		"a Day 8 regression during training should close the panel cleanly")
	_expect(game.timeline_state.date_text() == "1年1月1日"
		and game.legacy_state.life_count == 2,
		"the lesson's day advance should trigger the normal regression pipeline")
	_expect(game.current_map != null and game.current_map.map_id == &"village"
		and game.get_node("CanvasLayer/HUD").visible
		and game.player.is_physics_processing(),
		"regression should reveal the rebuilt village and restore HUD and player control")
	_expect(game._message_label.text.contains("Flames swallow Qinghe"),
		"the catastrophe message should show in the HUD after training closes")
	var focus := get_viewport().gui_get_focus_owner()
	_expect(focus == null or not panel.is_ancestor_of(focus),
		"focus should not stay trapped inside the closed training panel")
	game.queue_free()
	await get_tree().process_frame


func _test_transition_toolkit_contract() -> void:
	var shader := load("res://scripts/presentation/transition.gdshader") as Shader
	_expect(shader != null, "the shared transition shader should load")
	if shader != null:
		for token in ["mode == 1", "mode == 2", "mode == 3", "mode == 4",
				"screen_texture", "progress", "flash", "pulse"]:
			_expect(shader.code.contains(token),
				"the transition shader should implement %s" % token)
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	_expect(game.get_node_or_null("TransitionLayer/TransitionCopy") is BackBufferCopy,
		"the transition layer should carry a BackBufferCopy for the Battle Swirl")
	_expect(game.get_node_or_null("Atmosphere/Grade") is SceneGrade,
		"the main scene should grade each map through SceneGrade")
	var transition := ScreenTransition.new()
	transition.size = Vector2(640.0, 360.0)
	add_child(transition)
	await get_tree().process_frame
	_expect(not transition.transitions_enabled(),
		"transitions should be skipped under the headless runner")
	var counts := {"wipe": 0, "swirl": 0, "iris": 0, "stinger_mid": 0,
		"stinger_done": 0, "eyecatch_mid": 0, "eyecatch_done": 0}
	transition.wipe(func() -> void: counts["wipe"] = int(counts["wipe"]) + 1)
	transition.battle_swirl(func() -> void: counts["swirl"] = int(counts["swirl"]) + 1)
	transition.iris(func() -> void: counts["iris"] = int(counts["iris"]) + 1)
	transition.stinger("Study", "Instructor Seo · +1 day",
		func() -> void: counts["stinger_mid"] = int(counts["stinger_mid"]) + 1,
		func() -> void: counts["stinger_done"] = int(counts["stinger_done"]) + 1,
		{"glyph": "武", "accent": Color("#d9a33c"),
		"portrait": "res://assets/portraits/seo.png"})
	transition.eyecatch("VICTORY", "+25 silver",
		func() -> void: counts["eyecatch_mid"] = int(counts["eyecatch_mid"]) + 1,
		func() -> void: counts["eyecatch_done"] = int(counts["eyecatch_done"]) + 1,
		{"glyph": "武", "portrait": "res://assets/portraits/player.png"})
	for key in ["wipe", "swirl", "iris", "stinger_mid", "stinger_done",
			"eyecatch_mid", "eyecatch_done"]:
		_expect(int(counts[key]) == 1,
			"%s should run its callback synchronously in headless runs" % key)
	_expect(not transition.is_busy(),
		"headless transitions should leave the controller idle")
	transition.set_card("Breakthrough", "Instructor Seo · +2 days",
		{"glyph": "破", "portrait": "res://assets/portraits/seo.png"})
	_expect(transition._card_title.text == "Breakthrough"
		and transition._card_subtitle.text.contains("2 days")
		and transition._card_glyph.text == "破"
		and transition._card_portrait.texture != null,
		"the Stinger/Eyecatch card should show its title, subtitle, glyph and portrait")
	transition.queue_free()
	var cutin := SkillCutin.new()
	add_child(cutin)
	await get_tree().process_frame
	var finished: Array = [false]
	cutin.finished.connect(func() -> void: finished[0] = true)
	cutin.play("崩山掌", "Mountain Cleave",
		{"portrait": "res://assets/portraits/seo.png", "accent": Color("#d05248")})
	_expect(finished[0] and not cutin.running,
		"the shared Cut-In should finish at once in headless runs")
	cutin.queue_free()
	game.queue_free()
	await get_tree().process_frame


func _test_time_and_regression_flow() -> void:
	var test_save_path := "user://murim_test_regression_save.json"
	_remove_test_save(test_save_path)
	var seo := _load_content("dialogue", "instructor_seo")
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.save_slot_path = test_save_path
	var status := game.get_node("CanvasLayer/HUD/Panel/Status") as Label
	_expect(
		status.text.contains("1年1月1日") and status.text.contains("Life 1"),
		"the HUD should show the starting date and life count"
	)
	game.character_state.silver = 25
	game.character_state.training_insight = 4
	game.character_state.inventory["healing_pill"] = 3
	var dialogue := _open_seo_dialogue(game)
	_expect(not _has_panel_option(dialogue, "warn_seo"),
		"Seo's warning option should stay hidden before regression")
	_expect(_press_option(dialogue, "accept_quest"), "Seo should accept the first-life quest")
	_press_option(dialogue, "leave")
	dialogue = _open_seo_dialogue(game)
	_expect(_has_panel_option(dialogue, "train"), "Seo should still offer training")
	dialogue.get_node("Window/Options/Option_train").pressed.emit()
	var training_panel: Control = game.get_node("CanvasLayer/TrainingPanel")
	training_panel.get_node("Window/Study").pressed.emit()
	_expect(
		int(game.character_state.known_techniques["straight_palm"]["comprehension"]) == 25,
		"first-life study should raise Straight Palm comprehension"
	)
	training_panel.get_node("Window/Close").pressed.emit()
	await get_tree().process_frame
	# Study passed one day, so five meditations reach Day 7 without the event.
	for _day in range(5):
		_press_pause_command(game, "Meditate")
	_expect(
		game.timeline_state.date_text() == "1年1月7日"
		and game.legacy_state.life_count == 1
		and not game.legacy_state.knows_journal(&"qinghe_catastrophe"),
		"study plus five meditation days should reach Day 7 without triggering the event"
	)
	_expect(
		game.timeline_state.quest_state(&"qinghe_road_toll") == &"active",
		"the first-life quest should remain active before the catastrophe"
	)
	_press_pause_command(game, "Meditate")
	_expect(
		game.timeline_state.date_text() == "1年1月1日"
		and game.legacy_state.life_count == 2,
		"the seventh meditation day should trigger regression to a new life"
	)
	_expect(
		game.legacy_state.knows_journal(&"qinghe_catastrophe")
		and game.legacy_state.journal["qinghe_catastrophe"]["date"] == "1年1月8日"
		and game.legacy_state.previous_lives.size() == 1,
		"regression should record the first-life journal, compact date and history"
	)
	_expect(
		game.timeline_state.quest_state(&"qinghe_road_toll") == &"not_started"
		and game.timeline_state.events.is_empty()
		and game.timeline_state.relationship(&"instructor_seo") == 0,
		"regression should create a fresh timeline"
	)
	var regressed_character = game.character_state
	_expect(
		regressed_character.silver == 0
		and regressed_character.training_insight == 0
		and regressed_character.current_qi == 6
		and regressed_character.inventory.get("healing_pill", 0) == 1
		and regressed_character.inventory.get("straight_palm_manual", 0) == 1
		and regressed_character.inventory.get("travel_ration", 0) == 2
		and regressed_character.realm_id == &"third_rate",
		"regression should reset body rewards and starting inventory"
	)
	var regressed_palm: Dictionary = regressed_character.known_techniques.get(
		"straight_palm", {}
	)
	_expect(
		int(regressed_palm.get("comprehension", 0)) == 25
		and int(regressed_palm.get("mastery", 0)) == 0
		and regressed_palm.get("execution_unlocked", false) == false,
		"regression should keep comprehension but lock execution and reset mastery"
	)
	_expect(
		status.text.contains("1年1月1日") and status.text.contains("Life 2"),
		"the HUD should update to the new life and date after regression"
	)
	var bandit = _bandit(game)
	_expect(
		game.current_map.map_id == &"village"
		and bandit != null and bandit.visible and bandit.available,
		"regression should rebuild the village with the bandit available again"
	)
	_expect(
		game.player.position.distance_to(game.current_map.get_spawn(&"entry")) < 1.0,
		"regression should return the player to the village entry"
	)
	_expect(game._message_label.text.contains("Flames swallow Qinghe"),
		"the catastrophe message should show in the HUD lane")
	_press_pause_command(game, "Save")
	_expect(game._message_label.text == "Game saved.", "the new life should save")
	game.character_state.silver = 99
	game.timeline_state.advance_days(1)
	_press_pause_command(game, "Load")
	_expect(
		game.timeline_state.date_text() == "1年1月1日"
		and game.legacy_state.life_count == 2
		and game.legacy_state.knows_journal(&"qinghe_catastrophe")
		and game.character_state.silver == 0
		and int(game.character_state.known_techniques["straight_palm"]["comprehension"]) == 25
		and not game.character_state.known_techniques["straight_palm"]["execution_unlocked"],
		"loading should restore the regressed timeline, legacy, and reset body"
	)
	for _day in range(7):
		_press_pause_command(game, "Meditate")
	_expect(
		game.timeline_state.date_text() == "1年1月8日"
		and game.legacy_state.life_count == 2
		and game.legacy_state.knows_journal(&"qinghe_catastrophe_averted")
		and game.timeline_state.has_event(&"qinghe_catastrophe_averted")
		and not game.timeline_state.has_event(&"qinghe_catastrophe"),
		"the second life should trigger the changed event instead of regressing again"
	)
	_expect(game._message_label.text.contains("You know the night of embers is coming"),
		"the changed event message should show")
	_expect(game.legacy_state.previous_lives.size() == 1,
		"the changed event should not regress again")
	dialogue = _open_seo_dialogue(game)
	_expect(_has_panel_option(dialogue, "warn_seo"),
		"Seo should offer the previous-life warning option after regression")
	_expect(_press_option(dialogue, "warn_seo"), "the warning option should be selectable")
	_expect(
		dialogue.get_node("Window/Text").text == seo["nodes"]["qinghe_warning"]["text"],
		"the warning option should show the new Seo node"
	)
	_press_option(dialogue, "leave")
	_press_pause_command(game, "Save")
	_expect(game._message_label.text == "Game saved.", "the second life should save")
	game.queue_free()
	await get_tree().process_frame
	var reloaded := await _load_game(test_save_path)
	_expect(
		reloaded.timeline_state.date_text() == "1年1月8日"
		and reloaded.legacy_state.life_count == 2
		and reloaded.legacy_state.knows_journal(&"qinghe_catastrophe")
		and reloaded.legacy_state.knows_journal(&"qinghe_catastrophe_averted")
		and reloaded.character_state.silver == 0
		and int(reloaded.character_state.known_techniques["straight_palm"]["comprehension"]) == 25
		and not reloaded.character_state.known_techniques["straight_palm"]["execution_unlocked"],
		"a fresh session should restore the second-life date, events, legacy, and body"
	)
	var reloaded_status := reloaded.get_node("CanvasLayer/HUD/Panel/Status") as Label
	_expect(
		reloaded_status.text.contains("1年1月8日")
		and reloaded_status.text.contains("Life 2"),
		"a loaded session should show the saved date and life count"
	)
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
	_press_pause_command(game, "Save")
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
	var hidden_bandit = _bandit(reloaded)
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
	var inn_portals: Array = inn.get("portals", [])
	_expect(inn_portals.size() == 1 and bool(inn_portals[0].get("walk_in", false)),
		"the inn exit should be a visible walk-in portal")
	_expect(is_equal_approx(float(inn_portals[0].get("y", 0.0)), 258.0),
		"the inn exit should sit at the painted back doorway threshold")
	var bottom_walls := 0
	for entry in inn.get("collision", []):
		if float(entry.get("y", 0.0)) >= 352.0 and float(entry.get("w", 0.0)) >= 600.0:
			bottom_walls += 1
	_expect(bottom_walls >= 1, "the inn bottom edge should be fully closed")
	_expect(not inn_kinds.has("lantern_post"),
		"the inn should not place outdoor lantern posts indoors")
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
	_expect(frames.get_frame_count("walk_down") == 12, "walk cycles should have twelve frames")
	_expect(frames.get_animation_speed("idle_down") == 7.0, "idle should play at 7 fps")
	_expect(frames.get_animation_speed("walk_down") == 16.0, "walk should play at 16 fps")
	_expect(frames.get_animation_speed("life_down") == 10.0, "life should play at 10 fps")
	_expect(frames.get_animation_speed("turn_down") == 14.0, "turn should play at 14 fps")
	_expect(frames.get_animation_speed("hurt_down") == 12.0, "hurt should play at 12 fps")
	_expect(frames.get_animation_speed("settle_down") == 12.0, "settle should play at 12 fps")
	var new_specs := ActorGraphics.mode_specs(40)
	_expect(int(new_specs["idle"]["start"]) == 0 and int(new_specs["idle"]["count"]) == 8,
		"the forty-column layout should map idle to columns 0-7")
	_expect(int(new_specs["walk"]["start"]) == 8 and int(new_specs["walk"]["count"]) == 12,
		"the forty-column layout should map walk to columns 8-19")
	_expect(int(new_specs["life"]["start"]) == 20 and int(new_specs["life"]["count"]) == 8,
		"the forty-column layout should map life to columns 20-27")
	_expect(int(new_specs["settle"]["start"]) == 34 and int(new_specs["settle"]["count"]) == 6,
		"the forty-column layout should map settle to columns 34-39")
	var legacy_specs := ActorGraphics.mode_specs(22)
	_expect(int(legacy_specs["idle"]["count"]) == 4
		and int(legacy_specs["walk"]["start"]) == 4
		and int(legacy_specs["walk"]["count"]) == 8
		and int(legacy_specs["settle"]["start"]) == 20
		and int(legacy_specs["settle"]["count"]) == 2,
		"a 22-column sheet should fall back to the legacy mapping")
	for columns in [1, 8, 16, 21]:
		var small_specs := ActorGraphics.mode_specs(columns)
		for mode in small_specs:
			var spec: Dictionary = small_specs[mode]
			_expect(int(spec["start"]) >= 0 and int(spec["count"]) >= 1
				and int(spec["start"]) + int(spec["count"]) <= columns,
				"a %d-column sheet should keep %s inside the texture" % [columns, mode])
	_expect(ActorGraphics.CELL == Vector2i(128, 192), "the cast should be drawn at 128x192")
	var actor_height := float(ActorGraphics.CELL.y) * ActorGraphics.SCALE
	_expect(actor_height >= 40.0 and actor_height <= 56.0,
		"a standing actor should be 40-56 world pixels tall, like Chrono Trigger")
	_expect(128.0 / actor_height >= 2.5,
		"the house plate should stand at least 2.5 times an actor's height")
	var idle_frame := frames.get_frame_texture("idle_down", 0) as AtlasTexture
	_expect(idle_frame != null and idle_frame.region.size == Vector2(128, 192),
		"overworld frames should be cropped to the 128x192 cell")
	var battle_frames := ActorGraphics.battle_frames_for("player")
	var battle_frame := battle_frames.get_frame_texture("strike", 0)
	_expect(battle_frame is AtlasTexture and battle_frame.region.size == Vector2(128, 192),
		"battle poses should use the same 128x192 cell")
	_expect(battle_frames.get_frame_count("idle") == 4, "battle idle should have four frames")
	_expect(battle_frames.get_frame_count("windup") == 6, "battle windup should have six frames")
	_expect(battle_frames.get_frame_count("strike") == 10, "battle strike should have ten frames")
	_expect(battle_frames.get_frame_count("hurt") == 4, "battle hurt should have four frames")
	_expect(battle_frames.get_frame_count("guard") == 4, "battle guard should have four frames")
	_expect(battle_frames.get_frame_count("victory") == 4, "battle victory should have four frames")
	_expect(battle_frames.get_frame_count("defeat") == 8, "battle defeat should have eight frames")
	_expect(battle_frames.get_animation_loop("idle"), "battle idle should loop")
	_expect(not battle_frames.get_animation_loop("strike"), "battle strike should not loop")
	_expect(frames.get_frame_count("idle_down") == 8, "idle cycles should have eight frames")
	_expect(frames.get_frame_count("life_down") == 8, "life actions should have eight frames")
	_expect(frames.get_frame_count("turn_down") == 2, "turns should have two frames")
	_expect(frames.get_frame_count("hurt_down") == 4, "hurt reactions should have four frames")
	_expect(frames.get_frame_count("settle_down") == 6, "settles should have six frames")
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

func _test_roaming_enemy_contract() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	var enemy := game.current_map.get_node_or_null("RoadsideBandit") as RoamingEnemy
	_expect(enemy != null, "the village should place the roadside enemy")
	if enemy != null:
		_expect(enemy.get_node_or_null("Body") is CollisionShape2D,
			"the roaming enemy should be solid")
		_expect(enemy.aggro > 0.0 and enemy.contact > 0.0,
			"the enemy should declare an aggro and a contact range")
		game.player.position = enemy.position + Vector2(-24.0, 0.0)
		enemy._physics_process(1.0 / 60.0)
		_expect(enemy.velocity.length() > 0.0, "the enemy should chase a nearby player")
		_expect(enemy._chasing and enemy._alert.visible,
			"the enemy should pop an alert mark when it starts to chase")
		game.player.position = enemy.position + Vector2(-8.0, 0.0)
		enemy._physics_process(1.0 / 60.0)
		_expect(game.player._animator._hurting,
			"enemy contact should play the player's drawn hurt pose")
		await get_tree().create_timer(0.45).timeout
		var dialogue: Control = game.get_node("CanvasLayer/DialoguePanel")
		_expect(dialogue.visible, "touching the enemy should open its dialogue")
		if dialogue.visible:
			dialogue.get_node("Window/Close").pressed.emit()
			await get_tree().process_frame
		# A calm enemy with the player far away walks back to its post.
		enemy.position = enemy.home + Vector2(80.0, 0.0)
		game.player.position = enemy.home + Vector2(-400.0, 0.0)
		enemy._physics_process(1.0 / 60.0)
		_expect(enemy.velocity.x < 0.0, "a calm enemy should walk back to its post")
		_expect(not enemy._chasing and not enemy._alert.visible,
			"the enemy should drop its alert when the player leaves range")
		# A player near a bandit that has strayed outside its post ring must not
		# keep the chase alive.
		enemy.position = enemy.home + Vector2(180.0, 0.0)
		game.player.position = enemy.position + Vector2(-8.0, 0.0)
		enemy._physics_process(1.0 / 60.0)
		_expect(not enemy._chasing, "the enemy should not chase outside its post ring")
		_expect(enemy.velocity.x < 0.0, "the enemy should return home after leaving its ring")
		enemy.stop()
		await get_tree().process_frame
		var enemy_body := enemy.get_node_or_null("Body") as CollisionShape2D
		_expect(enemy.collision_layer == 0 and enemy.collision_mask == 0,
			"a defeated enemy should drop its collision layers")
		_expect(enemy_body != null and enemy_body.disabled,
			"a defeated enemy should disable its collision shape so it leaves no wall")
		_expect(not enemy.visible and not enemy.available,
			"a defeated enemy should be hidden and non-interactive")

	# Walking into the inn door opens the inn; no key press needed.
	game.player.position = Vector2(465.0, 410.0)
	game.current_map._process(0.0)
	_expect(game.current_map.map_id == &"inn", "walking into the door should enter the inn")
	game.queue_free()
	await get_tree().process_frame

	# Solid props and a sway that bends instead of sliding.
	var parent := Node2D.new()
	add_child(parent)
	WorldBuilder.build(parent, MapContent.load_map(&"village"))
	var solids := 0
	for child in parent.get_children():
		if child is StaticBody2D:
			solids += 1
	_expect(solids >= 10, "village props should carry solid bases")
	var barrel := parent.get_node_or_null("Solid_barrel") as StaticBody2D
	_expect(barrel != null, "a barrel should block the player")
	_expect(parent.get_node_or_null("Solid_decal_flowers") == null,
		"ground decals should stay walkable")
	parent.queue_free()

	var sway := ScenerySway.new()
	add_child(sway)
	sway.position = Vector2(10.0, 20.0)
	sway._process(0.35)
	_expect(absf(sway.rotation) > 0.001, "sway should lean the sprite from its base")
	_expect(sway.position == Vector2(10.0, 20.0), "sway should not slide the sprite sideways")
	sway.queue_free()
	await get_tree().process_frame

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
	var player_card := battle.get_node_or_null("Panel/Margin/Content/Combatants/PlayerCard") as PanelContainer
	var enemy_card := battle.get_node_or_null("Panel/Margin/Content/Combatants/EnemyCard") as PanelContainer
	_expect(player_card != null and enemy_card != null,
		"the battle should show compact party and enemy cards")
	var player_hp_bar := battle.get_node_or_null(
		"Panel/Margin/Content/Combatants/PlayerCard/Rows/PlayerHpBar") as ProgressBar
	var enemy_hp_bar := battle.get_node_or_null(
		"Panel/Margin/Content/Combatants/EnemyCard/Rows/EnemyHpBar") as ProgressBar
	var qi_bar := battle.get_node_or_null(
		"Panel/Margin/Content/Combatants/PlayerCard/Rows/QiRow/PlayerQiBar") as ProgressBar
	_expect(player_hp_bar != null and enemy_hp_bar != null and qi_bar != null,
		"the party and enemy cards should carry HP and Qi bars")
	if player_card != null and enemy_card != null:
		_expect(player_card.get_global_rect().end.y <= 112.0
			and enemy_card.get_global_rect().end.y <= 112.0,
			"the combatant cards should sit in the top lane above the turn pips")
	if player_hp_bar != null and enemy_hp_bar != null and qi_bar != null:
		_expect(player_hp_bar.get_theme_stylebox("fill") is StyleBoxTexture
			and enemy_hp_bar.get_theme_stylebox("fill") is StyleBoxTexture
			and qi_bar.get_theme_stylebox("fill") is StyleBoxTexture,
			"battle bars should reuse the textured HUD bar art")
		_expect(player_hp_bar.value == battle.state.player["hp"]
			and player_hp_bar.max_value == battle.state.player["max_hp"],
			"the player HP bar should mirror battle state")
		_expect(enemy_hp_bar.value == battle.state.enemy["hp"]
			and qi_bar.value == battle.state.player["qi"]
			and qi_bar.max_value == battle.state.player["max_qi"],
			"enemy HP and player Qi bars should mirror battle state")
	_expect((battle.get_node(
		"Panel/Margin/Content/Combatants/PlayerCard/Rows/QiRow/PlayerQiLabel") as Label).text
		== "Qi 6/6", "the player card should label Qi")
	_expect((battle.get_node("Panel/Margin/Content/Combatants/PlayerCard/Rows/Header/PlayerStatus") as Label).text
		== String(battle.state.player["name"]), "the party card should name the player")
	_expect((battle.get_node("Panel/Margin/Content/Combatants/EnemyCard/Rows/Header/EnemyStatus") as Label).text
		== String(battle.state.enemy["name"]), "the enemy card should name the enemy")
	_expect(battle._enemy_note.text == String(battle.state.enemy["name"]),
		"the enemy note should use the encounter enemy name, not a static toll keeper")
	_expect((battle.get_node("Panel/Margin/Content/Title") as Label).text.contains(String(battle.state.enemy["name"])),
		"the battle title should name the encounter enemy")
	var result_rect := (battle.get_node("Panel/Margin/Content/Result") as Label).get_global_rect()
	_expect(result_rect.position.y >= maxf(battle._player_home.y, battle._enemy_home.y),
		"the battle result line should sit below the fighters")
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
		_expect((stage.get_node("PlayerActor") as AnimatedSprite2D).flip_h,
			"the player should face right toward the enemy")
		_expect(not (stage.get_node("EnemyActor") as AnimatedSprite2D).flip_h,
			"the enemy should face left toward the player")
		_expect(battle._player_home == BattleStage2D.PLAYER_HOME
			and battle._enemy_home == BattleStage2D.ENEMY_HOME,
			"battle effects should use the stage actor homes")
		var ground := stage.get_node("Ground") as TextureRect
		var side_roll := stage.rotation
		var side_ground_y := ground.position.y
		stage.set_tilt(1.0)
		for step in 12:
			stage._process(0.1)
		_expect(stage.tilt > 0.9, "the battle camera should tilt toward slightly overhead")
		_expect(not is_equal_approx(stage.rotation, side_roll),
			"camera tilt should roll the stage a little")
		_expect(ground.position.y < side_ground_y,
			"the overhead angle should open the ground plane upward")
		stage.settle()
		for step in 12:
			stage._process(0.1)
		_expect(absf(stage.tilt - BattleStage2D.DEFAULT_TILT) < 0.1,
			"the battle camera should ease back to its resting tilt")
		stage.shake(9.0)
		await get_tree().process_frame
		_expect(stage.position.length() > 0.0, "the battle stage should shake on a hit")
		stage._shake = 0.0
		await get_tree().process_frame
		_expect(is_zero_approx(stage.position.length()),
			"the battle shake should settle back to centre")
	_expect(battle.get_node_or_null("SkillCutin") is SkillCutin,
		"the battle should carry the shared cut-in overlay")
	var overlay := battle.get_node_or_null("TransitionOverlay") as ScreenTransition
	_expect(overlay != null and overlay.z_index >= 60,
		"the battle should carry a full-screen transition overlay above its UI")
	_expect(not battle._turn_handoff_banner(),
		"the turn-handoff turn strip should stay off in a headless run")
	_expect(not overlay.is_busy(),
		"the full-screen overlay should stay idle on a turn handoff")
	var turn_strip: Control = battle._build_turn_strip("YOUR TURN", "Round 2", Color("#6e9c72"))
	_expect(turn_strip.name == "TurnStrip"
		and turn_strip.size.x <= 640.0 * 0.5 and turn_strip.size.y <= 360.0 * 0.5,
		"the battle turn strip should cover only part of the screen")
	_expect(turn_strip.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and turn_strip.z_index < 60,
		"the turn strip should ignore input and stay below the full-screen overlay")
	_expect((turn_strip.get_node("Title") as Label).text == "YOUR TURN"
		and (turn_strip.get_node("Subtitle") as Label).text == "Round 2",
		"the turn strip should show the turn owner and round")
	var battle_log := battle.get_node("Panel/Margin/Content/BattleLog") as Label
	var console_panel := battle.get_node("Panel/Margin/Content/Console") as Panel
	var log_rect := battle_log.get_global_rect()
	var console_rect := console_panel.get_global_rect()
	_expect(console_rect.encloses(log_rect),
		"the battle log should sit inside the command console")
	_expect(turn_strip.position.y + turn_strip.size.y <= log_rect.position.y
		and turn_strip.position.y + turn_strip.size.y <= battle._attack_button.get_global_rect().position.y,
		"the turn strip should stay clear of the battle log and command row")
	_expect(not log_rect.intersects(battle._attack_button.get_global_rect()),
		"the battle log should stay clear of the command buttons")
	turn_strip.free()
	_expect(battle.get_node_or_null("IntroCard") != null,
		"the battle should carry the ambush intro card")
	_expect(not battle.intro_available() and not battle.intro_running(),
		"the intro should stay off in a headless run")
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
	for sprite in [battle._player_sprite, battle._enemy_sprite]:
		var pose_frames: SpriteFrames = sprite.sprite_frames
		_expect(pose_frames.has_animation("defeat"),
			"battle sprites should carry a defeat animation")
		_expect(pose_frames.get_frame_count("defeat") == 8,
			"defeat should play eight drawn knockdown frames")
		_expect(pose_frames.get_frame_count("strike") == 10,
			"strike should play its ten-frame drawn slash sequence")
		_expect(pose_frames.get_frame_count("windup") == 6,
			"windup should play six drawn draw-windup frames")
		_expect(pose_frames.get_frame_count("hurt") == 4,
			"hurt should play four recoil frames")
		_expect(pose_frames.get_frame_count("victory") == 4,
			"victory should play four rise frames")
		_expect(pose_frames.get_frame_count("guard") == 4,
			"guard should play four drawn block frames")
	for fx_name in ["burst", "ring", "slash"]:
		_expect(load("res://assets/fx/%s.png" % fx_name) is Texture2D,
			"the battle hit effects should load: %s" % fx_name)
	var attack_button := battle.get_node("Panel/Margin/Content/Commands/Attack") as Button
	var defend_button := battle.get_node("Panel/Margin/Content/Commands/Defend") as Button
	_expect(get_viewport().gui_get_focus_owner() == attack_button,
		"the battle command row should focus Attack when it opens")
	battle._unhandled_input(_action_event(&"ui_right"))
	_expect(get_viewport().gui_get_focus_owner() == defend_button,
		"ui_right should move battle focus to Defend")
	battle._unhandled_input(_action_event(&"ui_left"))
	_expect(get_viewport().gui_get_focus_owner() == attack_button,
		"ui_left should move battle focus back to Attack")
	_expect(battle.choose_action(&"attack"), "the staged battle should accept an attack")
	_expect(enemy_hp_bar != null and enemy_hp_bar.value == battle.state.enemy["hp"],
		"the enemy HP bar should drop when an attack lands")
	_expect(battle._player_sprite.animation == StringName("windup")
		or battle._player_sprite.animation == StringName("strike"),
		"an attack should start a drawn strike sequence")
	_expect(is_zero_approx(battle._player_sprite.rotation),
		"an attack should keep the sprite upright instead of rotating it")
	var player_home: Vector2 = battle._player_home
	var enemy_home: Vector2 = battle._enemy_home
	await get_tree().create_timer(0.3).timeout
	_expect(battle._player_sprite.position.x > player_home.x + 10.0,
		"the attacker should lunge toward the target during the strike")
	await get_tree().create_timer(1.2).timeout
	_expect(battle._player_sprite.position.is_equal_approx(player_home),
		"the attacker should return home after the lunge")
	_expect(battle._enemy_sprite.position.is_equal_approx(enemy_home),
		"the target should react in place without sliding across the stage")
	_expect(is_zero_approx(battle._enemy_sprite.rotation),
		"a hit reaction should not rotate the enemy sprite")
	var battle_sheet := (load("res://assets/characters/player_battle.png") as Texture2D).get_image()
	var first_defeat := battle_sheet.get_region(Rect2i(32 * 128, 0, 128, 192))
	var last_defeat := battle_sheet.get_region(Rect2i(39 * 128, 0, 128, 192))
	var first_box := first_defeat.get_used_rect()
	var last_box := last_defeat.get_used_rect()
	_expect(last_box.size.y < first_box.size.y * 0.75,
		"defeat frames should fold down into a drawn knockdown, not just rotate")
	battle.queue_free()
	await get_tree().process_frame


func _test_battle_enemy_sprites() -> void:
	_expect(ActorGraphics.battle_sprite_for("wild_boar") == "wild_boar",
		"wild boar encounters should use the boar battle sheet")
	_expect(ActorGraphics.battle_sprite_for("wild_serpent") == "wild_serpent",
		"wild serpent encounters should use the serpent battle sheet")
	_expect(ActorGraphics.battle_sprite_for("qinghe_roadside_bandit") == "bandit",
		"bandit encounters should use the bandit battle sheet")
	var character := _load_starting_character_state()
	var content := BattleContentLoader.load_encounter(&"qinghe_wilds_boar")
	var prepared := BattleContentLoader.prepare_encounter(content, character)
	var battle := BattleScene.instantiate()
	battle.encounter_data = prepared
	add_child(battle)
	await get_tree().process_frame
	_expect(battle._enemy_sprite_id == "wild_boar", "the boar battle should stage the boar sprite")
	_expect(battle._enemy_sprite != null and battle._enemy_sprite.sprite_frames.get_frame_count("idle") == 4,
		"the boar battle should load the drawn boar battle sheet")
	_expect(battle._enemy_note.text == "Bristleback Boar",
		"the boar battle note should name the boar, not the toll keeper")
	_expect((battle.get_node("Panel/Margin/Content/Title") as Label).text.contains("Bristleback Boar"),
		"the boar battle title should name the boar")
	battle.queue_free()
	await get_tree().process_frame


func _test_presentation_art_contract() -> void:
	var shader := load("res://scripts/presentation/grade.gdshader") as Shader
	_expect(shader != null, "the per-map grade shader should load")
	if shader != null:
		for uniform in ["lift", "gamma", "gain", "saturation", "vignette", "split"]:
			_expect(shader.code.contains(uniform),
				"the grade shader should expose %s" % uniform)
	if shader != null:
		for uniform in ["shadow_tint", "highlight_tint", "rolloff", "color_bleed",
				"bloom", "haze", "haze_color", "flare", "flare_pos", "shafts",
				"tilt_shift", "grain"]:
			_expect(shader.code.contains(uniform),
				"the grade shader should expose atmospheric control %s" % uniform)
	for map_id in ["village", "inn", "battle"]:
		_expect(SceneGrade.SCRIPTS.has(map_id),
			"the %s map should have a colour script" % map_id)
		var script: Dictionary = SceneGrade.SCRIPTS.get(map_id, {})
		for key in ["shadow_tint", "highlight_tint", "rolloff", "bloom", "haze",
				"haze_color", "flare", "flare_pos", "shafts", "tilt_shift",
				"color_bleed", "grain"]:
			_expect(script.has(key),
				"the %s map script should set %s" % [map_id, key])
	if SceneGrade.SCRIPTS.has("village") and SceneGrade.SCRIPTS.has("battle"):
		_expect(SceneGrade.SCRIPTS["village"]["flare_pos"] != SceneGrade.SCRIPTS["battle"]["flare_pos"],
			"each map should carry its own sun position")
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
			"res://assets/backdrops/foreground.png", "res://assets/backdrops/inn.png"]:
		_expect(load(path) is Texture2D, "%s should be a drawn plate" % path)
	var manifest_text := FileAccess.get_file_as_string("res://assets/manifest.json")
	var manifest: Dictionary = JSON.parse_string(manifest_text)
	var ai_count := 0
	var third_party_count := 0
	for entry in manifest["entries"]:
		var source := String(entry.get("source", ""))
		var entry_path := String(entry.get("path", "?"))
		_expect(source in ["generated", "vendored", "ai", "third_party"],
			"every asset should record its provenance: %s" % entry_path)
		if source == "ai":
			ai_count += 1
			_expect(String(entry.get("note", "")) != "",
				"an AI asset should record a note: %s" % entry_path)
		elif source == "third_party":
			third_party_count += 1
			_expect(entry.get("placeholder", false),
				"a third-party asset should be a placeholder: %s" % entry_path)
			_expect(String(entry.get("licence", "")) == "CC0 1.0",
				"a third-party asset should record its licence: %s" % entry_path)
			var origin := String(entry.get("provenance", {}).get("source", ""))
			_expect(origin.begins_with("assets/third_party/"),
				"a third-party asset should record its source file: %s" % entry_path)
			_expect(load("res://assets/" + entry_path) is Texture2D,
				"a placeholder icon should import as a texture: %s" % entry_path)
	_expect(ai_count >= 1, "the AI reference plate should be recorded")
	_expect(third_party_count >= 20,
		"the curated CC0 placeholder icon set should be recorded")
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
			"the sleeve, front arm, head and weapon should follow the body frame")
		rig.recoil(4.0)
		rig._process(0.016)
		_expect(rig.position.length() > 0.0 or absf(rig.rotation) > 0.0,
			"the recoil should move the whole layered rig")
		rig.set_lean(0.08)
		for step in 8:
			rig._process(0.05)
		_expect(absf(rig.rotation - 0.08) < 0.03,
			"lean should rotate the whole layered rig")
		var following := true
		var swaying := true
		for part in ["Sleeve", "FrontArm", "Head", "Weapon"]:
			var layer := rig.get_node_or_null(part) as AnimatedSprite2D
			if layer == null:
				following = false
				continue
			if layer.animation != rig.body.animation or layer.frame != rig.body.frame:
				following = false
			if absf(layer.rotation) < 0.0001 and layer.position.length() < 0.0001:
				swaying = false
			if absf(layer.rotation) > 0.1 or layer.position.length() > 2.0:
				swaying = false
		_expect(following, "head, weapon, arm and sleeve should follow the body frame")
		_expect(swaying, "head, weapon, arm and sleeve should carry bounded secondary sway")
		rig.body.frame = 3
		rig._process(0.016)
		var synced := true
		for part in ["Sleeve", "FrontArm", "Head", "Weapon"]:
			var layer := rig.get_node_or_null(part) as AnimatedSprite2D
			if layer != null and layer.frame != 3:
				synced = false
		_expect(synced, "all part layers should follow a new body frame")
		rig.reset_pose()
		var reset := true
		for part in ["Sleeve", "FrontArm", "Head", "Weapon"]:
			var layer := rig.get_node_or_null(part) as AnimatedSprite2D
			if layer != null and (layer.position != Vector2.ZERO or layer.rotation != 0.0):
				reset = false
		_expect(reset, "reset_pose should clear the part sway")
	probe.queue_free()
	for part in ActorGraphics.PART_NODES:
		_expect(load("res://assets/characters/player_%s.png" % part) is Texture2D,
			"every layer should have its own sheet: %s" % part)


func _test_dynamic_lighting_contract() -> void:
	var shader := load("res://scripts/presentation/grade.gdshader") as Shader
	_expect(shader != null, "the grade shader should load for dynamic light")
	var dynamic_uniforms := ["cloud_shade", "shade_tint", "dapple", "shade_scale",
		"shade_speed", "shade_drift", "sun_sway"]
	if shader != null:
		for uniform in dynamic_uniforms:
			_expect(shader.code.contains(uniform),
				"the grade shader should expose dynamic light control %s" % uniform)
	for map_id in SceneGrade.SCRIPTS:
		var script: Dictionary = SceneGrade.SCRIPTS[map_id]
		for key in dynamic_uniforms:
			_expect(script.has(key),
				"the %s map script should set dynamic light %s" % [map_id, key])
	_expect(SceneGrade.SCRIPTS["wilds"]["cloud_shade"]
		> SceneGrade.SCRIPTS["inn"]["cloud_shade"],
		"outdoor canopy shade should be stronger than the inn lamp haze")
	var map := Node2D.new()
	add_child(map)
	var summary := WorldBuilder.build(map, MapContent.load_map("village"))
	await get_tree().process_frame
	_expect(int(summary.get("occluders", 0)) >= 10,
		"the village should place prop silhouettes for cast lantern shadows")
	var lights := map.get_node_or_null("Lights")
	var shadowed := 0
	if lights != null:
		for child in lights.get_children():
			if child is PointLight2D and (child as PointLight2D).shadow_enabled:
				shadowed += 1
	_expect(shadowed >= 3, "the village lanterns should cast real-time shadows")
	var sun := map.get_node_or_null("SunLight") as DynamicSun
	_expect(sun != null and sun.shadow_enabled,
		"outdoor maps should cast moving shadows from a dynamic sun light")
	if sun != null:
		var before_angle := sun.rotation
		var before_energy := sun.energy
		for _step in range(5):
			sun._process(0.4)
		_expect(not is_equal_approx(sun.rotation, before_angle)
			or not is_equal_approx(sun.energy, before_energy),
			"the sun light should sweep and breathe over time")
	_expect(map.find_children("*", "LightOccluder2D", true, false).size() >= 10,
		"prop light occluders should exist in the village")
	var ground_shadow: DynamicShadow = null
	var shaft: LightShaft = null
	for child in map.get_children():
		if child is DynamicShadow and ground_shadow == null:
			ground_shadow = child
		elif child is LightShaft and shaft == null:
			shaft = child
	_expect(ground_shadow != null, "village props should carry swaying ground shadows")
	if ground_shadow != null:
		var before_position := ground_shadow.position
		var before_scale := ground_shadow.scale
		for _step in range(4):
			ground_shadow._process(0.18)
		_expect(not ground_shadow.position.is_equal_approx(before_position)
			or not ground_shadow.scale.is_equal_approx(before_scale),
			"ground shadows should drift and stretch with the wind clock")
	_expect(shaft != null, "the village should carry animated drawn sun shafts")
	if shaft != null:
		var before_rotation := shaft.rotation
		var before_alpha := shaft.modulate.a
		for _step in range(4):
			shaft._process(0.18)
		_expect(not is_equal_approx(shaft.rotation, before_rotation)
			or not is_equal_approx(shaft.modulate.a, before_alpha),
			"sun shafts should sway and breathe")
	map.queue_free()
	var probe := Node2D.new()
	add_child(probe)
	ActorGraphics.attach_actor(probe, "player")
	_expect(probe.get_node_or_null("Shadow") is DynamicShadow,
		"actors should carry a dynamic ground shadow")
	var occluder := probe.get_node_or_null("Occluder") as LightOccluder2D
	_expect(occluder != null and occluder.occluder != null,
		"actors should carry an occluder for moving lantern shadows")
	probe.queue_free()
	var stage := BattleStage2D.new()
	stage.size = Vector2(640.0, 360.0)
	add_child(stage)
	stage.build()
	var player_shadow := stage.get_node_or_null("PlayerShadow") as DynamicShadow
	var enemy_shadow := stage.get_node_or_null("EnemyShadow") as DynamicShadow
	var stage_backdrop := stage.get_node_or_null("Backdrop") as TextureRect
	var stage_ground := stage.get_node_or_null("Ground") as TextureRect
	var player_actor := stage.get_node_or_null("PlayerActor") as AnimatedSprite2D
	var enemy_actor := stage.get_node_or_null("EnemyActor") as AnimatedSprite2D
	_expect(player_shadow != null and enemy_shadow != null,
		"battle actors should carry dynamic shadows on the field")
	if player_shadow != null and enemy_shadow != null \
			and stage_backdrop != null and stage_ground != null \
			and player_actor != null and enemy_actor != null:
		_expect(stage_backdrop.z_index == BattleStage2D.BACKDROP_Z
			and stage_ground.z_index == BattleStage2D.GROUND_Z
			and stage.get_node("WindLayer").z_index == BattleStage2D.WIND_Z
			and player_shadow.z_index == BattleStage2D.SHADOW_Z
			and player_actor.z_index == BattleStage2D.ACTOR_Z,
			"battle stage layers should keep the explicit back-to-front order")
		for shadow in [player_shadow, enemy_shadow]:
			_expect(shadow.z_index > stage_ground.z_index
				and shadow.z_index < player_actor.z_index,
				"battle shadows should draw above the ground and behind the actors")
		player_shadow._process(0.0)
		var before_x := player_shadow.position.x
		player_actor.position.x -= 80.0
		player_shadow._process(0.0)
		_expect(is_equal_approx(player_shadow.position.x, before_x - 80.0),
			"battle shadows should follow a fighter intro slide")
		player_actor.modulate.a = 0.4
		player_shadow._process(0.0)
		var dim_alpha := player_shadow.modulate.a
		player_actor.modulate.a = 1.0
		player_shadow._process(0.0)
		var full_alpha := player_shadow.modulate.a
		_expect(absf(dim_alpha - full_alpha * 0.4) < 0.01 and full_alpha > 0.0,
			"battle shadows should fade with the fighter alpha")
	var key_light := stage.get_node_or_null("StageKeyLight") as DynamicSun
	_expect(key_light != null and key_light.energy > 0.0
		and key_light.base_angle_deg < 0.0 and not key_light.shadow_enabled,
		"battle should carry its subtle upper-left key light without cast shadows")
	if player_actor != null:
		player_actor.modulate = Color.WHITE
	stage.queue_free()
	await get_tree().process_frame
	for path in ["res://assets/backdrops/village_ground.png",
			"res://assets/backdrops/battle.png",
			"res://assets/backdrops/battle_ground.png",
			"res://assets/props/house.png", "res://assets/characters/player.png",
			"res://assets/characters/player_weapon.png",
			"res://assets/characters/player_battle.png",
			"res://assets/scenery/grass.png", "res://assets/scenery/tree.png",
			"res://assets/scenery/water.png", "res://assets/scenery/wind.png"]:
		var lit := LitTexture.wrap(path)
		_expect(lit is CanvasTexture, "%s should be wrapped for 2D lighting" % path)
		if lit is CanvasTexture:
			var canvas := lit as CanvasTexture
			_expect(canvas.normal_texture != null and canvas.specular_texture != null
				and canvas.specular_shininess > 1.0,
				"%s should receive normal and specular lighting" % path)


func _scenery_frame_key(sprite: AnimatedSprite2D) -> String:
	if sprite == null or sprite.sprite_frames == null:
		return ""
	var texture := sprite.sprite_frames.get_frame_texture("play", sprite.frame) as AtlasTexture
	if texture == null:
		return str(sprite.frame)
	return "%d:%s" % [sprite.frame, texture.region]


func _scenery_atlas_path(sprite: AnimatedSprite2D) -> String:
	if sprite == null or sprite.sprite_frames == null:
		return ""
	var texture := sprite.sprite_frames.get_frame_texture("play", 0) as AtlasTexture
	if texture == null or texture.atlas == null:
		return ""
	return LitTexture.source_path(texture.atlas)


func _test_environment_art_contract() -> void:
	var manifest: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/manifest.json"))
	var drawn := {}
	for entry in manifest["entries"]:
		var path := String(entry.get("path", ""))
		if path in ["scenery/grass.png", "scenery/grass_2.png", "scenery/grass_3.png",
				"scenery/tree.png", "scenery/tree_2.png", "scenery/tree_3.png",
				"scenery/water.png", "scenery/wind.png", "scenery/ground.png",
				"backdrops/clouds.png", "backdrops/village_ground.png",
				"backdrops/wilds_ground.png", "backdrops/battle_ground.png"]:
			drawn[path] = entry.get("provenance", {})
	_expect(drawn.size() == 13, "every drawn scenery strip and variant should be recorded")
	for path in drawn:
		var provenance: Dictionary = drawn[path]
		_expect(String(provenance.get("source", "")).begins_with("assets/reference/scenery_"),
			"%s should come from a drawn AI strip" % path)
		_expect(String(provenance.get("sha256", "")).length() == 64,
			"%s should record its source hash" % path)
	var normal_entries := {}
	var specular_entries := {}
	for entry in manifest["entries"]:
		var entry_path := String(entry.get("path", ""))
		if String(entry.get("kind", "")) == "normal":
			normal_entries[entry_path] = entry
		elif String(entry.get("kind", "")) == "specular":
			specular_entries[entry_path] = entry
	var profile_doc: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://assets/specular/profiles.json"))
	var profiles: Dictionary = profile_doc.get("profiles", {}) if profile_doc is Dictionary else {}
	_expect(normal_entries.size() >= 60 and normal_entries.size() == specular_entries.size(),
		"the manifest should pair every normal map with a specular map")
	for normal_path in normal_entries:
		var relative: String = String(normal_path).trim_prefix("normals/")
		var spec_path: String = "specular/" + relative
		_expect(specular_entries.has(spec_path),
			"%s should carry a matching specular map" % normal_path)
		_expect(FileAccess.file_exists("res://assets/normals/" + relative)
			and FileAccess.file_exists("res://assets/" + spec_path),
			"%s normal and specular maps should exist on disk" % relative)
		var profile: Dictionary = profiles.get(relative, {})
		_expect(float(profile.get("shininess", 0.0)) > 1.0,
			"%s should carry a shininess profile above 1" % relative)
	for spec_path in specular_entries:
		var relative: String = String(spec_path).trim_prefix("specular/")
		_expect(normal_entries.has("normals/" + relative),
			"%s should carry a matching normal map" % spec_path)
	var holder := Node2D.new()
	add_child(holder)
	WorldBuilder.build(holder, MapContent.load_map("village"))
	await get_tree().process_frame
	var ground_plate := holder.get_node_or_null("VillageGround") as Sprite2D
	_expect(ground_plate != null and ground_plate.texture != null
		and LitTexture.source_path(ground_plate.texture) == "res://assets/backdrops/village_ground.png",
		"the village ground grass should load the drawn ground plate")
	_expect(ground_plate.texture is CanvasTexture
		and (ground_plate.texture as CanvasTexture).normal_texture != null,
		"the village ground plate should attach its derived normal map")
	var normal_paths := ["normals/backdrops/village_ground.png",
		"normals/backdrops/battle_ground.png", "normals/backdrops/battle.png",
		"normals/props/house.png", "normals/characters/player.png",
		"normals/characters/player_battle.png", "normals/scenery/grass.png",
		"normals/scenery/tree.png", "normals/scenery/water.png",
		"normals/scenery/wind.png"]
	var normal_found := {}
	var specular_found := {}
	for entry in manifest["entries"]:
		var entry_path := String(entry.get("path", ""))
		if entry_path in normal_paths:
			normal_found[entry_path] = entry
		if entry_path.begins_with("specular/"):
			specular_found[entry_path] = entry
	_expect(normal_found.size() == normal_paths.size(),
		"derived normal maps should be recorded for ground, props, actors and scenery")
	for path in normal_found:
		var entry: Dictionary = normal_found[path]
		_expect(String(entry.get("kind", "")) == "normal"
			and String(entry.get("generator", "")) == "normals.py"
			and String(entry.get("source", "")) == "generated",
			"%s should be a generated normal asset" % path)
		_expect(FileAccess.file_exists("res://assets/" + path),
			"%s should exist on disk" % path)
		var specular_path: String = path.replace("normals/", "specular/")
		_expect(specular_found.has(specular_path), "%s should carry a specular map" % path)
		if specular_found.has(specular_path):
			var specular_entry: Dictionary = specular_found[specular_path]
			_expect(String(specular_entry.get("kind", "")) == "specular"
				and String(specular_entry.get("generator", "")) == "materials.py"
				and String(specular_entry.get("source", "")) == "generated",
				"%s should be a generated specular asset" % specular_path)
			_expect(FileAccess.file_exists("res://assets/" + specular_path),
				"%s should exist on disk" % specular_path)
	_expect(specular_found.size() >= normal_found.size()
		and specular_found.has("specular/profiles.json"),
		"the manifest should record specular maps and their shininess profiles")
	var lit_ground := ground_plate.texture as CanvasTexture
	_expect(lit_ground != null and lit_ground.specular_texture != null
		and lit_ground.specular_shininess > 1.0,
		"the village ground plate should attach its derived specular map")
	var village_backdrop := holder.get_node_or_null("Backdrop") as VillageBackdrop
	_expect(village_backdrop != null and village_backdrop.layer_count() == 3,
		"the village backdrop should carry sky, ridge and mist planes")
	for layer_name in ["Sky", "Hills", "Mist"]:
		var layer := village_backdrop.get_node_or_null(layer_name) as Sprite2D if village_backdrop != null else null
		_expect(layer != null and layer.texture != null
			and layer.texture.resource_path.begins_with("res://assets/backdrops/"),
			"village backdrop %s should load a drawn plate" % layer_name)
	var swaying := 0
	var still := 0
	var procedural_nodes := 0
	var village_grass_paths := {}
	var village_tree_paths := {}
	var village_signposts := {}
	var grass_sprite: ScenerySway = null
	var tree_sprite: ScenerySway = null
	for child in holder.get_children():
		if child is ColorRect or child is Polygon2D or child is Line2D:
			procedural_nodes += 1
		if child is Sprite2D and child.texture != null:
			var prop_source := LitTexture.source_path(child.texture)
			if prop_source.begins_with("res://assets/props/signpost"):
				village_signposts[prop_source] = true
		if child is ScenerySway:
			swaying += 1
			if not child.is_playing() or child.sprite_frames.get_frame_count("play") < 2:
				still += 1
			var atlas_path := _scenery_atlas_path(child)
			if atlas_path.begins_with("res://assets/scenery/grass"):
				village_grass_paths[atlas_path] = true
			elif atlas_path.begins_with("res://assets/scenery/tree"):
				village_tree_paths[atlas_path] = true
			if child.sprite_frames.get_frame_count("play") == 3:
				if tree_sprite == null:
					tree_sprite = child
			elif grass_sprite == null:
				grass_sprite = child
	_expect(swaying >= 2, "the village should place drawn grass and blossom trees")
	_expect(still == 0, "every swaying grass clump and tree should play its drawn frames")
	_expect(village_grass_paths.size() >= 2,
		"the village should mix drawn grass variants")
	_expect(village_tree_paths.size() >= 2,
		"the village should mix drawn tree variants")
	_expect(village_signposts.size() >= 2,
		"the village should mix both drawn signpost variants")
	_expect(procedural_nodes == 0,
		"the village environment should not draw procedural shape nodes")
	var petals := holder.get_node_or_null("Petals") as GPUParticles2D
	_expect(petals != null and petals.texture is AtlasTexture
		and (petals.texture as AtlasTexture).atlas != null
		and (petals.texture as AtlasTexture).atlas.resource_path == "res://assets/fx/petal.png"
		and (petals.texture as AtlasTexture).region.size == Vector2(8.0, 8.0),
		"wind petals should draw one petal frame, not the whole three-frame strip")
	_expect(grass_sprite != null and tree_sprite != null,
		"the village should use separate drawn grass and blossom tree strips")
	var water := holder.get_node_or_null("Water") as AnimatedSprite2D
	_expect(water != null and water.is_playing()
		and water.sprite_frames.get_frame_count("play") == 4,
		"the pond should play its four drawn ripple frames")
	_expect(water != null and ground_plate != null
		and water.z_index < ground_plate.z_index,
		"the drawn water surface should sit under the ground plate, clipped by the pond hole")
	var cloud_sprite: Sprite2D = null
	var clouds := holder.get_node_or_null("CloudLayer") as CloudLayer
	_expect(clouds != null and clouds.get_child_count() == 3,
		"the sky should carry three fixed drawn cloud windows")
	if clouds != null:
		var windows := {}
		for child in clouds.get_children():
			var sprite := child as Sprite2D
			windows[int(sprite.region_rect.position.x)] = true
		_expect(windows.size() == 3, "each cloud should use its own drawn window")
		cloud_sprite = clouds.get_child(0) as Sprite2D
		var region_before := cloud_sprite.region_rect
		var x_before := cloud_sprite.position.x
		var y_before := cloud_sprite.position.y
		clouds._process(0.3)
		_expect(cloud_sprite.region_rect == region_before,
			"clouds should drift, not morph to another window")
		_expect(not is_equal_approx(cloud_sprite.position.x, x_before)
			or not is_equal_approx(cloud_sprite.position.y, y_before),
			"clouds should drift and bob across the sky")
	var wind_layer := holder.get_node_or_null("WindLayer") as WindLayer
	_expect(wind_layer != null and wind_layer.get_child_count() == 2,
		"the village should carry two drawn wind wisps")
	var wind_sprite: AnimatedSprite2D = null
	if wind_layer != null and wind_layer.get_child_count() > 0:
		wind_sprite = wind_layer.get_child(0) as AnimatedSprite2D
		_expect(wind_sprite != null and wind_sprite.is_playing()
			and wind_sprite.sprite_frames.get_frame_count("play") == 12,
			"the wind wisps should play twelve drawn gust keyframes")
	_expect(_scenery_atlas_path(grass_sprite) == "res://assets/scenery/grass.png",
		"village grass should load the drawn grass strip")
	_expect(_scenery_atlas_path(tree_sprite).begins_with("res://assets/scenery/tree"),
		"village blossom trees should load a drawn tree strip")
	_expect(_scenery_atlas_path(water) == "res://assets/scenery/water.png",
		"the pond should load the drawn water strip")
	_expect(_scenery_atlas_path(wind_sprite) == "res://assets/scenery/wind.png",
		"the wind layer should load the drawn wind strip")
	var grass_atlas := grass_sprite.sprite_frames.get_frame_texture("play", 0) as AtlasTexture
	_expect(grass_atlas != null and grass_atlas.atlas is CanvasTexture
		and (grass_atlas.atlas as CanvasTexture).normal_texture != null
		and (grass_atlas.atlas as CanvasTexture).specular_texture != null
		and (grass_atlas.atlas as CanvasTexture).specular_shininess > 1.0,
		"drawn scenery frames should receive normal and specular lighting")
	var water_atlas := water.sprite_frames.get_frame_texture("play", 0) as AtlasTexture
	_expect(water_atlas != null and water_atlas.atlas is CanvasTexture
		and (water_atlas.atlas as CanvasTexture).specular_texture != null
		and (water_atlas.atlas as CanvasTexture).specular_shininess > 1.0,
		"water frames should carry a glossy specular response")
	_expect(cloud_sprite != null and cloud_sprite.texture != null
		and cloud_sprite.texture.resource_path == "res://assets/backdrops/clouds.png",
		"the sky clouds should load the drawn cloud sheet")
	# Watch the real scene over time: each drawn animation must advance frames
	# or regions between consecutive samples, the plants must sway, and the
	# clouds and wind must move.
	var seen_frames := {"grass": {}, "tree": {}, "water": {}, "wind": {}}
	var last_frame := {"grass": "", "tree": "", "water": "", "wind": ""}
	var changed_on_next_sample := {"grass": false, "tree": false, "water": false, "wind": false}
	var transitions := {"grass": 0, "tree": 0, "water": 0, "wind": 0, "clouds": 0}
	var grass_min := INF
	var grass_max := -INF
	var tree_min := INF
	var tree_max := -INF
	var wind_x_before := wind_sprite.position.x if wind_sprite != null else 0.0
	var cloud_x_before := cloud_sprite.position.x if cloud_sprite != null else 0.0
	var cloud_prev_x := cloud_x_before
	var cloud_changed_on_next_sample := false
	var cloud_region_before := cloud_sprite.region_rect if cloud_sprite != null else Rect2()
	for _sample in range(34):
		await get_tree().create_timer(0.06).timeout
		if cloud_sprite != null:
			if absf(cloud_sprite.position.x - cloud_prev_x) > 0.001:
				cloud_changed_on_next_sample = true
				transitions["clouds"] += 1
			cloud_prev_x = cloud_sprite.position.x
		if grass_sprite != null:
			var grass_key := _scenery_frame_key(grass_sprite)
			seen_frames["grass"][grass_key] = true
			if String(last_frame["grass"]) != "" and grass_key != String(last_frame["grass"]):
				changed_on_next_sample["grass"] = true
				transitions["grass"] += 1
			last_frame["grass"] = grass_key
			grass_min = minf(grass_min, grass_sprite.rotation)
			grass_max = maxf(grass_max, grass_sprite.rotation)
		if tree_sprite != null:
			var tree_key := _scenery_frame_key(tree_sprite)
			seen_frames["tree"][tree_key] = true
			if String(last_frame["tree"]) != "" and tree_key != String(last_frame["tree"]):
				changed_on_next_sample["tree"] = true
				transitions["tree"] += 1
			last_frame["tree"] = tree_key
			tree_min = minf(tree_min, tree_sprite.rotation)
			tree_max = maxf(tree_max, tree_sprite.rotation)
		if water != null:
			var water_key := _scenery_frame_key(water)
			seen_frames["water"][water_key] = true
			if String(last_frame["water"]) != "" and water_key != String(last_frame["water"]):
				changed_on_next_sample["water"] = true
				transitions["water"] += 1
			last_frame["water"] = water_key
		if wind_sprite != null:
			var wind_key := _scenery_frame_key(wind_sprite)
			seen_frames["wind"][wind_key] = true
			if String(last_frame["wind"]) != "" and wind_key != String(last_frame["wind"]):
				changed_on_next_sample["wind"] = true
				transitions["wind"] += 1
			last_frame["wind"] = wind_key
	_expect(seen_frames["grass"].size() >= 2,
		"grass should change drawn frames over time")
	_expect(seen_frames["tree"].size() >= 2,
		"blossom trees should change drawn frames over time")
	_expect(seen_frames["water"].size() >= 2,
		"the pond should change drawn ripple regions over time")
	_expect(seen_frames["wind"].size() >= 4,
		"the wind layer should change drawn gust frames over time")
	_expect(changed_on_next_sample["grass"],
		"grass frames should differ between consecutive samples")
	_expect(changed_on_next_sample["tree"],
		"tree frames should differ between consecutive samples")
	_expect(changed_on_next_sample["water"],
		"water frames should differ between consecutive samples")
	_expect(changed_on_next_sample["wind"],
		"wind frames should differ between consecutive samples")
	_expect(cloud_changed_on_next_sample,
		"cloud position should differ between consecutive samples")
	_expect(grass_max - grass_min > 0.001,
		"drawn grass should sway on the wind clock over time")
	_expect(tree_max - tree_min > 0.001,
		"drawn blossom trees should sway on the wind clock over time")
	if wind_sprite != null:
		_expect(absf(wind_sprite.position.x - wind_x_before) > 0.5,
			"wind wisps should travel across the field over time")
	if clouds != null and cloud_sprite != null:
		_expect(absf(cloud_sprite.position.x - cloud_x_before) > 0.1,
			"clouds should keep drifting across the sky over time")
		_expect(cloud_sprite.region_rect == cloud_region_before,
			"each drifting cloud should keep its fixed drawn window")
	var wind_dx := absf(wind_sprite.position.x - wind_x_before) if wind_sprite != null else 0.0
	var cloud_dx := absf(cloud_sprite.position.x - cloud_x_before) if cloud_sprite != null else 0.0
	print(("ENV_EVIDENCE samples=34 interval=0.06 grass_frames=%d grass_transitions=%d "
		+ "grass_sway_rad=%.4f tree_frames=%d tree_transitions=%d tree_sway_rad=%.4f "
		+ "water_frames=%d water_transitions=%d wind_frames=%d wind_transitions=%d "
		+ "wind_dx=%.2f cloud_dx=%.2f cloud_transitions=%d") % [
		seen_frames["grass"].size(), transitions["grass"], grass_max - grass_min,
		seen_frames["tree"].size(), transitions["tree"], tree_max - tree_min,
		seen_frames["water"].size(), transitions["water"],
		seen_frames["wind"].size(), transitions["wind"], wind_dx, cloud_dx,
		transitions["clouds"]])
	var bobbing := 0
	for child in holder.get_children():
		if child is Bobber:
			bobbing += 1
			_expect((child as Bobber).z_index < 0,
				"lily pads should draw below the actors")
	_expect(bobbing >= 4, "the pond should carry bobbing lily pads")
	_expect(holder.get_node_or_null("PondGlint") is WaterGlint,
		"the pond should carry occasional glints")
	# Interactive foliage: a passing player bends nearby grass away.
	if grass_sprite != null:
		var passer := Node2D.new()
		passer.add_to_group("player")
		holder.add_child(passer)
		passer.global_position = grass_sprite.global_position + Vector2(-18.0, 0.0)
		for _step in range(10):
			grass_sprite._process(0.08)
		_expect(grass_sprite._bend > 0.5,
			"nearby grass should bend away from the passing player")
		passer.queue_free()
	holder.queue_free()
	# The Qinghe wilds use the same drawn strips, ground tile and sky art.
	var wilds_manifest := {}
	for entry in manifest["entries"]:
		if String(entry.get("path", "")) == "backdrops/wilds_sky.png":
			wilds_manifest = entry.get("provenance", {})
	_expect(String(wilds_manifest.get("source", "")) == "assets/reference/scenery_wilds_sky.png",
		"the wilds sky should come from its drawn AI plate")
	var wilds := Node2D.new()
	add_child(wilds)
	WorldBuilder.build(wilds, MapContent.load_map("qinghe_wilds"))
	await get_tree().process_frame
	var wilds_ground := wilds.get_node_or_null("WildsGround") as Sprite2D
	_expect(wilds_ground != null and wilds_ground.texture != null
		and LitTexture.source_path(wilds_ground.texture) == "res://assets/backdrops/wilds_ground.png",
		"the wilds ground should load the drawn grass ground plate")
	_expect(wilds_ground != null and wilds_ground.texture is CanvasTexture
		and (wilds_ground.texture as CanvasTexture).normal_texture != null,
		"the wilds ground plate should attach its derived normal map")
	var wilds_backdrop := wilds.get_node_or_null("Backdrop") as VillageBackdrop
	var wilds_sky := wilds_backdrop.get_node_or_null("Sky") as Sprite2D if wilds_backdrop != null else null
	_expect(wilds_sky != null and wilds_sky.texture != null
		and wilds_sky.texture.resource_path == "res://assets/backdrops/wilds_sky.png",
		"the wilds backdrop should load the drawn wilds sky")
	for layer_name in ["Hills", "Mist"]:
		var layer := wilds_backdrop.get_node_or_null(layer_name) as Sprite2D if wilds_backdrop != null else null
		_expect(layer != null and layer.texture != null
			and layer.texture.resource_path.begins_with("res://assets/backdrops/"),
			"wilds backdrop %s should load a drawn plate" % layer_name)
	var wilds_grass: ScenerySway = null
	var wilds_tree: ScenerySway = null
	var wilds_swaying := 0
	var wilds_procedural := 0
	var wilds_grass_paths := {}
	var wilds_tree_paths := {}
	var wilds_signposts := {}
	for child in wilds.get_children():
		if child is ColorRect or child is Polygon2D or child is Line2D:
			wilds_procedural += 1
		if child is Sprite2D and child.texture != null:
			var prop_source := LitTexture.source_path(child.texture)
			if prop_source.begins_with("res://assets/props/signpost"):
				wilds_signposts[prop_source] = true
		if child is ScenerySway:
			wilds_swaying += 1
			if not child.is_playing() or child.sprite_frames.get_frame_count("play") < 2:
				wilds_swaying = -100
			var atlas_path := _scenery_atlas_path(child)
			if atlas_path.begins_with("res://assets/scenery/grass"):
				wilds_grass_paths[atlas_path] = true
			elif atlas_path.begins_with("res://assets/scenery/tree"):
				wilds_tree_paths[atlas_path] = true
			if child.sprite_frames.get_frame_count("play") == 3:
				if wilds_tree == null:
					wilds_tree = child
			elif wilds_grass == null:
				wilds_grass = child
	_expect(wilds_swaying >= 2, "the wilds should place playing drawn grass and blossom trees")
	_expect(wilds_grass_paths.size() >= 2,
		"the wilds should mix drawn grass variants")
	_expect(wilds_tree_paths.size() >= 2,
		"the wilds should mix drawn tree variants")
	_expect(wilds_signposts.size() >= 2,
		"the wilds should mix both drawn signpost variants")
	_expect(wilds_procedural == 0,
		"the wilds environment should not draw procedural shape nodes")
	_expect(wilds_grass != null and _scenery_atlas_path(wilds_grass).begins_with("res://assets/scenery/grass"),
		"wilds grass should load a drawn grass strip")
	_expect(wilds_tree != null and _scenery_atlas_path(wilds_tree).begins_with("res://assets/scenery/tree"),
		"wilds trees should load a drawn tree strip")
	var wilds_water := wilds.get_node_or_null("Water") as AnimatedSprite2D
	_expect(wilds_water != null and wilds_water.is_playing()
		and wilds_water.sprite_frames.get_frame_count("play") == 4
		and _scenery_atlas_path(wilds_water) == "res://assets/scenery/water.png",
		"the wilds pond should play its drawn ripple frames")
	_expect(wilds_water != null and wilds_ground != null
		and wilds_water.z_index < wilds_ground.z_index,
		"the wilds water should sit under the ground plate, clipped by the pond hole")
	var wilds_clouds := wilds.get_node_or_null("CloudLayer") as CloudLayer
	_expect(wilds_clouds != null and wilds_clouds.get_child_count() == 3,
		"the wilds sky should carry three drawn cloud windows")
	if wilds_clouds != null and wilds_clouds.get_child_count() > 0:
		var wilds_cloud := wilds_clouds.get_child(0) as Sprite2D
		var wilds_cloud_x := wilds_cloud.position.x
		wilds_clouds._process(0.3)
		_expect(not is_equal_approx(wilds_cloud.position.x, wilds_cloud_x),
			"wilds clouds should drift across the sky")
	var wilds_wind := wilds.get_node_or_null("WindLayer") as WindLayer
	_expect(wilds_wind != null and wilds_wind.get_child_count() == 2,
		"the wilds should carry two drawn wind wisps")
	if wilds_wind != null and wilds_wind.get_child_count() > 0:
		var wilds_wisp := wilds_wind.get_child(0) as AnimatedSprite2D
		_expect(wilds_wisp != null and wilds_wisp.is_playing()
			and wilds_wisp.sprite_frames.get_frame_count("play") == 12
			and _scenery_atlas_path(wilds_wisp) == "res://assets/scenery/wind.png",
			"wilds wind wisps should play the drawn gust strip")
	wilds.queue_free()
	var stage := BattleStage2D.new()
	stage.size = Vector2(640.0, 360.0)
	add_child(stage)
	stage.build()
	await get_tree().process_frame
	var stage_backdrop := stage.get_node_or_null("Backdrop") as TextureRect
	var stage_ground := stage.get_node_or_null("Ground") as TextureRect
	_expect(stage_backdrop != null and stage_backdrop.texture != null
		and LitTexture.source_path(stage_backdrop.texture) == "res://assets/backdrops/battle.png",
		"the battle stage should load the drawn battle backdrop")
	_expect(stage_backdrop != null and stage_backdrop.texture is CanvasTexture
		and (stage_backdrop.texture as CanvasTexture).normal_texture != null
		and (stage_backdrop.texture as CanvasTexture).specular_texture != null
		and (stage_backdrop.texture as CanvasTexture).specular_shininess > 1.0,
		"the battle backdrop should attach normal and specular maps")
	_expect(stage_ground != null and stage_ground.texture != null
		and LitTexture.source_path(stage_ground.texture) == "res://assets/backdrops/battle_ground.png",
		"the battle field should load the drawn ground plate")
	_expect(stage_ground.texture is CanvasTexture
		and (stage_ground.texture as CanvasTexture).normal_texture != null
		and (stage_ground.texture as CanvasTexture).specular_texture != null
		and (stage_ground.texture as CanvasTexture).specular_shininess > 1.0,
		"the battle ground plate should attach derived normal and specular maps")
	var stage_wind := stage.get_node_or_null("WindLayer") as WindLayer
	_expect(stage_wind != null and stage_wind.get_child_count() == 2,
		"the battle field should carry drawn wind wisps")
	if stage_wind != null and stage_wind.get_child_count() > 0:
		_expect(_scenery_atlas_path(stage_wind.get_child(0) as AnimatedSprite2D)
			== "res://assets/scenery/wind.png",
			"battle wind should load the drawn wind strip")
	var stage_grass := 0
	for child in stage.get_children():
		if child is ScenerySway:
			stage_grass += 1
			_expect(child.is_playing(), "battle grass should play its drawn frames")
			_expect(_scenery_atlas_path(child as AnimatedSprite2D)
				== "res://assets/scenery/grass.png",
				"battle grass should load the drawn grass strip")
	_expect(stage_grass >= 2, "the battle field should place drawn swaying grass")
	stage.queue_free()
	var inn_holder := Node2D.new()
	add_child(inn_holder)
	WorldBuilder.build(inn_holder, MapContent.load_map(&"inn"))
	_expect(inn_holder.get_node_or_null("InnMotes") is GPUParticles2D,
		"the inn should carry drifting lantern motes")
	_expect(inn_holder.get_node_or_null("InnPlate") is Sprite2D,
		"the inn should draw one continuous drawn room plate")
	_expect(inn_holder.get_node_or_null("InnWall") == null
		and inn_holder.get_node_or_null("InnFloor") == null
		and inn_holder.get_node_or_null("InnCeiling") == null,
		"the old three-band inn overlays should be gone")
	_expect(inn_holder.get_node_or_null("InnExitSign") is Label,
		"the inn exit should have a visible sign")
	var solid_footprints := 0
	for child in inn_holder.get_children():
		if String(child.name).begins_with("Solid_"):
			solid_footprints += 1
	var solid_props := 0
	for entry in MapContent.load_map(&"inn").get("props", []):
		if WorldBuilder.SOLID.has(String(entry.get("kind", ""))):
			solid_props += 1
	_expect(solid_footprints == solid_props and solid_props > 0,
		"every solid inn prop should build its base-aligned footprint")
	inn_holder.queue_free()


func _test_inn_collision_probes() -> void:
	var map := WorldMap.new()
	map.map_id = &"inn"
	add_child(map)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := map.get_world_2d().direct_space_state
	_expect(_ray_blocked(space, Vector2(200.0, 340.0), Vector2(200.0, 360.0)),
		"the inn bottom edge should block movement")
	_expect(_ray_blocked(space, Vector2(560.0, 340.0), Vector2(560.0, 360.0)),
		"the inn bottom edge should block movement on the right")
	_expect(_ray_blocked(space, Vector2(40.0, 250.0), Vector2(5.0, 250.0)),
		"the inn left wall should block movement")
	_expect(_ray_blocked(space, Vector2(600.0, 250.0), Vector2(639.0, 250.0)),
		"the inn right wall should block movement")
	_expect(_ray_blocked(space, Vector2(200.0, 260.0), Vector2(200.0, 240.0)),
		"the painted back wall should block movement")
	_expect(not _ray_blocked(space, Vector2(320.0, 270.0), Vector2(320.0, 240.0)),
		"the painted back doorway should stay open")
	_expect(_ray_blocked(space, Vector2(170.0, 260.0), Vector2(170.0, 292.0)),
		"the inn table should block movement at its body, not its top")
	var portal := map.get_node_or_null("VillageDoor") as MurimInteractable
	_expect(portal != null and portal.contains_point(Vector2(320.0, 258.0)),
		"the inn doorway threshold should trigger a walk-in portal")
	_expect(portal != null and not portal.contains_point(Vector2(320.0, 282.0)),
		"the inn entry spawn should sit outside the exit mat")
	var counter := map.get_node_or_null("Solid_counter") as StaticBody2D
	var npc := map.get_node_or_null("Innkeeper") as Node2D
	_expect(counter != null and npc != null, "the inn should place the counter and innkeeper")
	if counter != null and npc != null:
		_expect(npc.position.y < counter.position.y,
			"the innkeeper should stand behind the counter so it draws in front of her")
		_expect(not _ray_blocked(space, Vector2(430.0, 300.0), Vector2(430.0, 276.0)),
			"the guest-side spot in front of the counter should be reachable")
		_expect(InteractionRules.can_interact(Vector2(430.0, 280.0), Vector2.UP, npc.position),
			"the innkeeper should stay reachable from the guest side of the counter")
		_expect(_ray_blocked(space, Vector2(430.0, 300.0), Vector2(430.0, 250.0)),
			"the counter should block walking through it to the innkeeper")
	map.queue_free()
	await get_tree().process_frame

func _ray_blocked(space: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(from, to)
	return not space.intersect_ray(query).is_empty()

func _collect_ui(node: Node, labels: Array, buttons: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return
	if node is Label:
		labels.append(node)
	elif node is Button:
		buttons.append(node)
	for child in node.get_children():
		_collect_ui(child, labels, buttons)

func _assert_ui_legible(root: Node, context: String) -> void:
	var labels: Array = []
	var buttons: Array = []
	_collect_ui(root, labels, buttons)
	for control in labels + buttons:
		var item := control as Control
		var font_color := item.get_theme_color("font_color")
		var shadow := item.get_theme_color("font_shadow_color")
		var offset := Vector2(item.get_theme_constant("shadow_offset_x"),
			item.get_theme_constant("shadow_offset_y"))
		if shadow.a > 0.05 and offset.length_squared() >= 1.0 \
				and absf(shadow.r - font_color.r) < 0.02 \
				and absf(shadow.g - font_color.g) < 0.02 \
				and absf(shadow.b - font_color.b) < 0.02:
			_expect(false, "%s: %s has a same-colour offset shadow" % [context, item.name])
	for button in buttons:
		var style := (button as Button).get_theme_stylebox("focus")
		var focus_bg := _style_center_color(style)
		if focus_bg.a > 0.05:
			var focus_color := (button as Button).get_theme_color("font_focus_color")
			_expect(_contrast(focus_color, focus_bg) >= 4.5,
				"%s: focused button %s lacks text contrast" % [context, button.name])
	var boxes: Array = []
	for label in labels:
		var text := (label as Label).text.strip_edges()
		if text.is_empty():
			continue
		var rect := (label as Label).get_global_rect()
		if rect.size.x <= 1.0 or rect.size.y <= 1.0:
			continue
		boxes.append([label, rect])
	for first in boxes.size():
		for second in range(first + 1, boxes.size()):
			var a: Rect2 = boxes[first][1]
			var b: Rect2 = boxes[second][1]
			var overlap := a.intersection(b)
			if overlap.size.x <= 0.0 or overlap.size.y <= 0.0:
				continue
			var smaller := minf(a.get_area(), b.get_area())
			if smaller > 0.0 and overlap.get_area() / smaller > 0.35:
				_expect(false, "%s: labels overlap: %s and %s" % [
					context, (boxes[first][0] as Label).name, (boxes[second][0] as Label).name])

func _test_ui_legibility_contract() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_ui_legible(game.get_node("CanvasLayer"), "village HUD")
	game._pause_game()
	await get_tree().process_frame
	_assert_ui_legible(game.get_node("CanvasLayer/PausePanel"), "pause")
	_press_pause_command(game, "Status")
	await get_tree().process_frame
	_assert_ui_legible(game.get_node("CanvasLayer/StatusInventoryPanel"), "status panel")
	var panel := game.get_node("CanvasLayer/StatusInventoryPanel")
	(panel.get_node("Window/InventoryTab") as Button).pressed.emit()
	await get_tree().process_frame
	_assert_ui_legible(panel, "inventory panel")
	(panel.get_node("Window/Close") as Button).pressed.emit()
	await get_tree().process_frame
	_expect(game.open_dialogue(&"instructor_seo"), "Seo dialogue should open for the legibility check")
	await get_tree().process_frame
	_assert_ui_legible(game.get_node("CanvasLayer/DialoguePanel"), "dialogue")
	var train := game.get_node("CanvasLayer/DialoguePanel/Window/Options/Option_train") as Button
	if train != null:
		train.pressed.emit()
	await get_tree().process_frame
	_assert_ui_legible(game.get_node("CanvasLayer/TrainingPanel"), "training")
	var close := game.get_node("CanvasLayer/TrainingPanel/Window/Close") as Button
	if close != null and game.get_node("CanvasLayer/TrainingPanel").visible:
		close.pressed.emit()
	await get_tree().process_frame
	game.queue_free()
	await get_tree().process_frame
	var character := _load_starting_character_state()
	var content := BattleContentLoader.load_encounter(&"qinghe_roadside_bandit")
	var battle := BattleScene.instantiate()
	battle.encounter_data = BattleContentLoader.prepare_encounter(content, character)
	add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_ui_legible(battle, "battle")
	battle.queue_free()
	await get_tree().process_frame

func _test_ui_feedback_contract() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	var banner := game.get_node("CanvasLayer/QuestBanner") as QuestBanner
	_expect(banner != null, "the scene should carry the quest banner")
	if banner != null:
		banner.announce("Quest accepted: Clear the Road")
		_expect(banner.text == "Quest accepted: Clear the Road",
			"the quest banner should show its announced text")
		_expect(banner._home_y >= 79.0 and banner._home_y <= 106.0,
			"the quest banner should stay inside its scene lane")
		_expect(banner.position.y <= banner._home_y and banner.position.y >= 60.0,
			"the banner should slide down inside the lane, not mid-screen")
		var settle_wait := 0.0
		while settle_wait < 1.0 and not is_equal_approx(banner.position.y, banner._home_y):
			await get_tree().create_timer(0.05).timeout
			settle_wait += 0.05
		_expect(is_equal_approx(banner.position.y, banner._home_y),
			"the banner should settle in its lane")
	var transition := ScreenTransition.new()
	transition.size = Vector2(640.0, 360.0)
	add_child(transition)
	await get_tree().process_frame
	var called: Array = [false]
	transition.wipe(func() -> void: called[0] = true)
	_expect(called[0], "the ink wipe should run its callback in headless runs")
	transition.flash(Color("#f2b45c"))
	transition.pulse(Color("#b23a34"))
	transition.queue_free()
	var panel: Control = DialoguePanelScene.instantiate()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	panel.present("Instructor Seo", "The road is not safe.", [
		{"id": "accept_quest", "text": "I will deal with the bandit."},
		{"id": "teach", "text": "Show me the form."},
	])
	var seo_tone: Color = panel._speaker.get_theme_color("font_color")
	_expect(panel._portrait_tween != null, "the portrait should animate on speaker change")
	var first_option := panel.get_node("Window/Options/Option_accept_quest") as Button
	_expect(first_option != null and first_option.modulate.a < 1.0,
		"options should fade in staggered, not appear at once")
	panel.present("Roadside Bandit", "Pay the toll.", [{"id": "leave", "text": "No."}])
	var bandit_tone: Color = panel._speaker.get_theme_color("font_color")
	_expect(seo_tone != bandit_tone, "each speaker should get their own nameplate accent")
	panel.close()
	await get_tree().process_frame
	panel.queue_free()
	game.queue_free()
	await get_tree().process_frame

func _style_center_color(style: StyleBox) -> Color:
	if style is StyleBoxFlat:
		return (style as StyleBoxFlat).bg_color
	if style is StyleBoxTexture:
		var texture := (style as StyleBoxTexture).texture
		if texture != null:
			var image := texture.get_image()
			if image != null and image.get_width() > 0 and image.get_height() > 0:
				return image.get_pixel(image.get_width() / 2, image.get_height() / 2)
	return Color(0.0, 0.0, 0.0, 0.0)


func _test_theme_and_audio_contract() -> void:
	var theme := MurimTheme.build()
	_expect(theme.get_stylebox("panel", "Panel") != null, "the theme should skin panels")
	_expect(theme.default_font != null, "the theme should load the vendored pixel font")
	var date_font := theme.default_font as Font
	var serif_font := load(MurimTheme.SERIF) as Font
	_expect(serif_font != null and serif_font.has_char("年".unicode_at(0))
		and serif_font.has_char("月".unicode_at(0))
		and serif_font.has_char("日".unicode_at(0)),
		"the serif subset should carry the Chinese year, month and day glyphs")
	_expect(date_font != null and not date_font.fallbacks.is_empty()
		and date_font.fallbacks[0] == serif_font,
		"the default pixel font should fall back to the Chinese serif subset")
	_expect(theme.get_stylebox("normal", "Button") != null, "the theme should skin buttons")
	_expect(theme.get_color("font_focus_color", "Button") != theme.get_color("font_color", "Button"),
		"focused buttons should use their own high-contrast text colour")
	var panel_style := theme.get_stylebox("panel", "Panel") as StyleBoxTexture
	var focus_style := theme.get_stylebox("focus", "Button") as StyleBoxTexture
	var normal_style := theme.get_stylebox("normal", "Button") as StyleBoxTexture
	var pressed_style := theme.get_stylebox("pressed", "Button") as StyleBoxTexture
	var disabled_style := theme.get_stylebox("disabled", "Button") as StyleBoxTexture
	var hover_style := theme.get_stylebox("hover", "Button") as StyleBoxTexture
	_expect(panel_style != null and panel_style.texture != null
		and panel_style.texture.resource_path == MurimTheme.WINDOW,
		"panels should use the gradient window texture")
	_expect(focus_style != null and normal_style != null and pressed_style != null
		and disabled_style != null and hover_style != null
		and focus_style.texture != null and normal_style.texture != null,
		"buttons should use textured gradient styleboxes for every state")
	if panel_style != null and panel_style.texture != null \
			and focus_style != null and focus_style.texture != null \
			and normal_style != null and normal_style.texture != null:
		_expect(panel_style.texture_margin_left >= 12.0
			and normal_style.texture_margin_left >= 6.0,
			"textured styleboxes should keep nine-slice margins")
		_expect(_contrast(theme.get_color("font_focus_color", "Button"),
			_style_center_color(focus_style)) >= 4.5,
			"focused button text should stay readable on its gradient background")
		_expect(_contrast(theme.get_color("font_color", "Button"),
			_style_center_color(normal_style)) >= 4.5,
			"normal button text should stay readable on its gradient background")
		_expect(_contrast(theme.get_color("font_color", "Label"),
			_style_center_color(panel_style)) >= 4.5,
			"panel label text should stay readable on the glass panel")
		var focus_image := focus_style.texture.get_image()
		var normal_image := normal_style.texture.get_image()
		if focus_image != null and normal_image != null:
			var focus_bar := focus_image.get_pixel(3, 16).get_luminance()
			var normal_edge := normal_image.get_pixel(3, 16).get_luminance()
			_expect(focus_bar > normal_edge + 0.15,
				"the focused row should carry a brighter left accent bar")
		_expect(focus_style.content_margin_left > normal_style.content_margin_left,
			"the focused style should reserve room for its left accent bar")
	for state in ["hover", "pressed", "disabled", "focus"]:
		var style := theme.get_stylebox(state, "Button") as StyleBoxTexture
		var expected := "res://assets/ui/button_%s.png" % state
		_expect(style != null and style.texture != null
			and style.texture.resource_path == expected,
			"button %s should use its generated gradient texture" % state)
	_expect(theme.get_stylebox("normal", "LineEdit") is StyleBoxTexture,
		"the line edit should reuse the gradient console panel")
	_expect(MurimTheme.console_style().texture.resource_path == MurimTheme.CONSOLE_PANEL,
		"the battle console should style itself from the generated console panel")
	for sound in ["footstep", "hit", "whoosh", "chime"]:
		_expect(ResourceLoader.exists("res://assets/audio/%s.wav" % sound),
			"generated sound '%s' should exist" % sound)
	_expect(load("res://assets/backdrops/battle_ground.png") is Texture2D,
		"the roadside battle ground plate should import")

func _test_menu_navigation_contract() -> void:
	for action in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		var expected: Array = {"ui_up": [KEY_W, KEY_UP], "ui_down": [KEY_S, KEY_DOWN],
			"ui_left": [KEY_A, KEY_LEFT], "ui_right": [KEY_D, KEY_RIGHT]}[action]
		for key in expected:
			_expect(_action_has_key(action, key), "%s should bind key %s" % [action, key])
	var pause: Control = load("res://scenes/ui/pause_panel.tscn").instantiate()
	add_child(pause)
	await get_tree().process_frame
	pause.open()
	await get_tree().process_frame
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Resume"),
		"the pause menu should focus Resume when it opens")
	pause._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Meditate"),
		"ui_down should move pause focus to Meditate")
	pause._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Status"),
		"ui_down should move pause focus to Status")
	pause._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Save"),
		"ui_down should move pause focus to Save")
	pause._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Load"),
		"ui_down should move pause focus to Load")
	pause._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Resume"),
		"ui_down should wrap pause focus back to Resume")
	pause._unhandled_input(_action_event(&"ui_up"))
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Load"),
		"ui_up should wrap pause focus from Resume to Load")
	pause.close()
	pause.queue_free()
	await get_tree().process_frame
	var panel: Control = DialoguePanelScene.instantiate()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	panel.present("Instructor Seo", "Choose.", [
		{"id": "first", "text": "First."}, {"id": "second", "text": "Second."}])
	panel._accept_guard_ms = 0
	await get_tree().process_frame
	var dialogue_text := panel.get_node("Window/Text") as Label
	panel._unhandled_input(_action_event(&"ui_accept"))
	_expect(dialogue_text.visible_characters == dialogue_text.text.length(),
		"ui_accept should finish the typewriter before selecting an option")
	panel._unhandled_input(_action_event(&"ui_up"))
	_expect(get_viewport().gui_get_focus_owner() == panel.get_node("Window/Close"),
		"ui_up should wrap dialogue focus from the first option to Close")
	panel._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == panel.get_node("Window/Options/Option_first"),
		"ui_down should wrap dialogue focus from Close to the first option")
	panel._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == panel.get_node("Window/Options/Option_second"),
		"ui_down should move dialogue focus to the next option")
	panel._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == panel.get_node("Window/Close"),
		"ui_down should reach Close after the last option")
	panel.close()
	panel.queue_free()
	await get_tree().process_frame
	var training: Control = load("res://scenes/ui/training_panel.tscn").instantiate()
	add_child(training)
	await get_tree().process_frame
	training.open(_load_starting_character_state(), {})
	await get_tree().process_frame
	_expect(get_viewport().gui_get_focus_owner() == training.get_node("Window/Study"),
		"training should focus Study first")
	training._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == training.get_node("Window/Breakthrough"),
		"training ui_down should skip disabled Practice and Focused Practice")
	training._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == training.get_node("Window/Close"),
		"training ui_down should reach Close")
	training._unhandled_input(_action_event(&"ui_down"))
	_expect(get_viewport().gui_get_focus_owner() == training.get_node("Window/Study"),
		"training ui_down should wrap back to Study")
	training._unhandled_input(_action_event(&"ui_up"))
	_expect(get_viewport().gui_get_focus_owner() == training.get_node("Window/Close"),
		"training ui_up should wrap from Study to Close")
	training.queue_free()
	await get_tree().process_frame

func _test_interaction_prompt_contract() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	var prompt := game.get_node("CanvasLayer/HUD/Panel/Prompt") as Label
	_expect(prompt.text.contains("WASD") and prompt.text.contains("Shift · Run")
		and prompt.text.contains("Esc · Menu"),
		"the HUD should show movement, run and menu keys when nothing is in reach")
	game.player.position = _actor_spot(game, "InstructorSeo")
	game.player.facing = Vector2.UP
	game._update_prompt()
	_expect(prompt.text == "E · Talk to Instructor Seo",
		"Seo should show a contextual talk prompt")
	game.player.position = Vector2(465.0, 440.0)
	game.player.facing = Vector2.UP
	game._update_prompt()
	_expect(prompt.text.contains("WASD") and prompt.text.contains("Shift · Run"),
		"the walk-in inn door should not show an E prompt")
	_expect(game.try_interact(), "the inn door should still activate on interact")
	await get_tree().process_frame
	game.player.position = Vector2(430.0, 280.0)
	game.player.facing = Vector2.UP
	game._update_prompt()
	_expect(prompt.text == "E · Talk to Innkeeper", "the innkeeper should show a talk prompt")
	game.player.position = Vector2(320.0, 262.0)
	game._update_prompt()
	_expect(prompt.text.contains("WASD") and prompt.text.contains("Shift · Run"),
		"the walk-in inn exit should not show an E prompt")
	game.current_map._process(0.016)
	_expect(game.current_map.map_id == &"village", "walking into the inn doorway should return to the village")
	var enemy := game.current_map.get_node_or_null("RoadsideBandit") as RoamingEnemy
	_expect(enemy != null, "the village should keep its roadside bandit")
	if enemy != null:
		game.player.position = enemy.position + Vector2(-20.0, 0.0)
		game.player.facing = Vector2.RIGHT
		game._update_prompt()
		_expect(prompt.text == "E · Confront the bandit",
			"the bandit should show a confront prompt")
		enemy.stop()
		game._update_prompt()
		_expect(prompt.text.contains("WASD") and prompt.text.contains("Esc · Menu"),
			"a defeated bandit should drop the confront prompt")
	# Right-edge walk-in to the wilds and left-edge walk-in back, with spawns
	# outside the trigger boxes so the return does not bounce.
	game.player.position = Vector2(856.0, 528.0)
	game.current_map._process(0.016)
	_expect(game.current_map.map_id == &"qinghe_wilds",
		"walking into the right edge gate should enter the wilds")
	_expect(game.player.position.is_equal_approx(Vector2(192.0, 440.0)),
		"the wilds entry spawn should sit outside the return gate")
	game.current_map._process(0.016)
	_expect(game.current_map.map_id == &"qinghe_wilds",
		"the wilds entry spawn should not immediately bounce back")
	game.player.position = Vector2(44.0, 416.0)
	game.current_map._process(0.016)
	_expect(game.current_map.map_id == &"village",
		"walking into the left edge gate should return to the village")
	_expect(game.player.position.is_equal_approx(Vector2(800.0, 528.0)),
		"the village return spawn should sit outside the wilds gate")
	game.queue_free()
	await get_tree().process_frame


func _test_npc_collision_and_bubbles() -> void:
	var map := WorldMap.new()
	map.map_id = &"village"
	add_child(map)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var npc := map.get_node_or_null("InstructorSeo") as Node2D
	_expect(npc != null, "the village should place Instructor Seo")
	if npc != null:
		var body := npc.get_node_or_null("Body") as StaticBody2D
		_expect(body != null, "NPCs should carry a StaticBody2D footprint")
		var space := map.get_world_2d().direct_space_state
		_expect(_ray_blocked(space, npc.position + Vector2(0.0, 30.0),
			npc.position + Vector2(0.0, -22.0)),
			"an NPC footprint should block the player from walking through")
		var bubble := npc.get_node_or_null("Bubble") as Label
		_expect(bubble != null, "NPCs should carry a world-space interaction bubble")
		if bubble != null:
			var player := MurimPlayer.new()
			player.position = npc.position + Vector2(0.0, -28.0)
			player.facing = Vector2.DOWN
			map.add_child(player)
			await get_tree().process_frame
			map.player = player
			map._update_bubbles()
			_expect(bubble.visible and bubble.text in ["E", "…"],
				"the NPC bubble should show when the player is in range")
			player.position = npc.position + Vector2(160.0, 0.0)
			map._update_bubbles()
			_expect(not bubble.visible, "the NPC bubble should hide when the player is far")
			player.position = npc.position + Vector2(0.0, -28.0)
			map._update_bubbles()
			player.set_physics_process(false)
			map._process(0.016)
			_expect(not bubble.visible,
				"NPC bubbles should hide while dialogue, panels or battle freeze the player")
			player.queue_free()
	var bandit := map.get_node_or_null("RoadsideBandit") as RoamingEnemy
	_expect(bandit != null, "the map should place the roaming bandit")
	if bandit != null:
		var enemy_bubble := bandit.get_node_or_null("Bubble") as Label
		_expect(enemy_bubble != null, "roaming enemies should carry an interaction bubble")
		if enemy_bubble != null:
			map.player.position = bandit.position + Vector2(-20.0, 0.0)
			map.player.facing = Vector2.RIGHT
			map.player.set_physics_process(true)
			map._update_bubbles()
			_expect(enemy_bubble.visible and enemy_bubble.text == "E",
				"the bandit bubble should show a confront cue in range")
			bandit.stop()
			map._update_bubbles()
			_expect(not enemy_bubble.visible,
				"a defeated bandit should hide its interaction bubble")
	map.queue_free()
	await get_tree().process_frame


func _prop_footprint(entry: Dictionary, kind: String) -> Rect2:
	var size: Vector2 = WorldBuilder.SOLID.get(kind, Vector2.ZERO)
	var at := Vector2(float(entry["x"]), float(entry["y"]))
	var centre := at + Vector2(0.0, 2.0 - size.y * 0.5)
	return Rect2(centre - size * 0.5, size)


func _test_village_walkability_probes() -> void:
	var map := WorldMap.new()
	map.map_id = &"village"
	add_child(map)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := map.get_world_2d().direct_space_state
	_expect(_ray_blocked(space, Vector2(88.0, 410.0), Vector2(88.0, 320.0)),
		"the pond bed should block movement across the water")
	_expect(not _ray_blocked(space, Vector2(180.0, 330.0), Vector2(180.0, 372.0)),
		"grass beside the pond rim should stay walkable")
	_expect(not _ray_blocked(space, Vector2(330.0, 454.0), Vector2(330.0, 478.0)),
		"the village road should stay walkable")
	_expect(not _ray_blocked(space, Vector2(260.0, 456.0), Vector2(395.0, 456.0)),
		"the road lane from the entry toward the bandit post should stay clear")
	_expect(_ray_blocked(space, Vector2(420.0, 420.0), Vector2(420.0, 360.0)),
		"the inn front wall should block movement")
	_expect(not _ray_blocked(space, Vector2(466.0, 430.0), Vector2(466.0, 403.0)),
		"the inn doorway approach should stay walkable")
	var yard_kinds := ["table", "stool", "target", "dummy"]
	var yard_rects: Array = []
	for entry in MapContent.load_map(&"village").get("props", []):
		var kind := String(entry.get("kind", ""))
		if kind in yard_kinds:
			yard_rects.append([kind, _prop_footprint(entry, kind)])
	for first in yard_rects.size():
		for second in range(first + 1, yard_rects.size()):
			var overlap: Rect2 = (yard_rects[first][1] as Rect2).intersection(
				yard_rects[second][1] as Rect2)
			_expect(overlap.get_area() <= 0.01,
				"training-yard props %s and %s should not stack footprints" % [
					yard_rects[first][0], yard_rects[second][0]])
	var enemy := map.get_node_or_null("RoadsideBandit") as RoamingEnemy
	_expect(enemy != null, "the village walkability map should carry the bandit")
	if enemy != null:
		enemy.stop()
		await get_tree().physics_frame
		await get_tree().physics_frame
		_expect(not _ray_blocked(space, enemy.home + Vector2(-16.0, 0.0),
			enemy.home + Vector2(16.0, 0.0)),
			"the defeated bandit post should be walkable right away")
	map.queue_free()
	await get_tree().process_frame
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game._defeated_encounters[&"qinghe_roadside_bandit"] = true
	game.change_map(&"inn", &"entry")
	await get_tree().process_frame
	game.change_map(&"village", &"inn_exit")
	await get_tree().physics_frame
	await get_tree().physics_frame
	var reentered_enemy := game.current_map.get_node_or_null("RoadsideBandit") as RoamingEnemy
	var spot := Vector2(402.0, 470.0)
	if reentered_enemy != null:
		spot = reentered_enemy.home
		_expect(not reentered_enemy.available and not reentered_enemy.visible,
			"a cleared bandit should stay removed after re-entering the village")
	var village_space: PhysicsDirectSpaceState2D = game.current_map.get_world_2d().direct_space_state
	_expect(not _ray_blocked(village_space, spot + Vector2(-16.0, 0.0),
		spot + Vector2(16.0, 0.0)),
		"the cleared bandit tile should stay walkable after re-entering the village")
	game.queue_free()
	await get_tree().process_frame


func _test_keyboard_edge_contract() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game._pause_game()
	await get_tree().process_frame
	var pause := game.get_node("CanvasLayer/PausePanel") as Control
	_expect(pause.visible, "pause should open before the Esc edge check")
	get_viewport().push_input(_action_event(&"menu"))
	await get_tree().process_frame
	_expect(not pause.visible and game.player.is_physics_processing(),
		"one Esc/menu press should close pause once and resume movement")
	get_viewport().push_input(_action_event(&"menu"))
	await get_tree().process_frame
	_expect(pause.visible, "a second Esc/menu press should reopen pause once")
	get_viewport().push_input(_action_event(&"menu"))
	await get_tree().process_frame
	_expect(not pause.visible, "pause should close on the next single press")
	game._pause_game()
	await get_tree().process_frame
	_tap_key(KEY_S)
	await get_tree().process_frame
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Meditate"),
		"pressing S should move pause focus one step to Meditate")
	_tap_key(KEY_W)
	await get_tree().process_frame
	_expect(get_viewport().gui_get_focus_owner() == pause.get_node("Window/Buttons/Resume"),
		"pressing W should move pause focus back to Resume")
	_tap_key(KEY_ESCAPE)
	await get_tree().process_frame
	_expect(not pause.visible, "a real Esc key press should close pause once")
	game.queue_free()
	await get_tree().process_frame

	var panel: Control = DialoguePanelScene.instantiate()
	get_tree().root.add_child(panel)
	await get_tree().process_frame
	var chosen: Array = []
	panel.option_chosen.connect(func(id: StringName) -> void: chosen.append(id))
	panel.present("Instructor Seo", "The road east is not safe enough to walk alone.", [
		{"id": "first", "text": "First."}, {"id": "second", "text": "Second."}])
	panel._accept_guard_ms = 0
	await get_tree().process_frame
	var text_label := panel.get_node("Window/Text") as Label
	_expect(text_label.visible_characters < text_label.text.length(),
		"dialogue text should still be typing before the accept check")
	_tap_key(KEY_ENTER)
	await get_tree().process_frame
	_expect(text_label.visible_characters == text_label.text.length(),
		"Enter should complete the typewriter first")
	_expect(chosen.is_empty(), "finishing the typewriter should not confirm an option")
	_expect(get_viewport().gui_get_focus_owner() == panel.get_node("Window/Options/Option_first"),
		"the first dialogue option should keep focus after the typewriter")
	_tap_key(KEY_ENTER)
	await get_tree().process_frame
	_expect(chosen == [&"first"], "Enter should confirm the focused dialogue option")
	panel.present("Instructor Seo", "Pick one.", [
		{"id": "first", "text": "First."}, {"id": "second", "text": "Second."}])
	panel._accept_guard_ms = 0
	await get_tree().process_frame
	panel._unhandled_input(_action_event(&"ui_accept"))
	await get_tree().process_frame
	_tap_key(KEY_S)
	await get_tree().process_frame
	_expect(get_viewport().gui_get_focus_owner() == panel.get_node("Window/Options/Option_second"),
		"pressing S should move dialogue focus one step to the second option")
	panel.close()
	panel.queue_free()
	await get_tree().process_frame


func _tap_key(keycode: int) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		get_viewport().push_input(event)


func _actor_spot(game: Node, actor_id: String) -> Vector2:
	var node := game.current_map.get_node_or_null(actor_id) as Node2D
	_expect(node != null, "the map should place %s" % actor_id)
	if node == null:
		return Vector2.ZERO
	return node.position + Vector2(0.0, 32.0)

func _bandit(game: Node):
	return game.current_map.get_node_or_null("RoadsideBandit")

func _press_pause_command(game: Node, command: String) -> void:
	var panel: Control = game.get_node("CanvasLayer/PausePanel")
	panel.open()
	(panel.get_node("Window/Buttons/%s" % command) as Button).pressed.emit()
	panel.close()

func _action_event(action: StringName) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event

func _key_event(keycode: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	event.pressed = true
	return event

func _test_input_and_music_contract() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	_expect(Music.current == "village", "the village should start its own theme")
	_expect(InputMap.has_action("run") and _action_has_key(&"run", KEY_SHIFT),
		"the run action should be bound to Shift")
	Input.action_press("move_right")
	game.player.velocity = Vector2.ZERO
	game.player._physics_process(0.3)
	var walk_velocity: float = game.player.velocity.x
	Input.action_press("run")
	game.player.velocity = Vector2.ZERO
	game.player._physics_process(0.3)
	_expect(game.player.is_running and game.player.velocity.x > walk_velocity * 1.3,
		"holding run should move the player faster than walking")
	Input.action_release("run")
	Input.action_release("move_right")
	game._unhandled_input(_action_event(&"menu"))
	_expect(game._pause_panel.visible, "the menu key should open the pause panel")
	_expect(not game.player.is_physics_processing(), "a paused game should hold the player")
	game._unhandled_input(_action_event(&"menu"))
	_expect(not game._pause_panel.visible, "the menu key should close the pause panel")
	_expect(game.player.is_physics_processing(), "closing the pause should free the player")
	var dialogue: Control = _open_seo_dialogue(game)
	_expect(dialogue.visible, "Seo should open the dialogue")
	var chosen: Array = []
	dialogue.option_chosen.connect(func(id: StringName) -> void: chosen.append(id))
	dialogue._accept_guard_ms = 0
	dialogue._unhandled_input(_key_event(KEY_1))
	await get_tree().process_frame
	_expect(not chosen.is_empty(), "the number row should choose a dialogue option")
	game.change_map(&"inn", &"entry")
	await get_tree().process_frame
	_expect(Music.current == "inn", "the inn should switch the music")
	game.begin_battle(&"qinghe_roadside_bandit")
	_expect(Music.current == "battle", "an encounter should switch to the battle theme")
	game.queue_free()
	await get_tree().process_frame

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

func _has_status(active_statuses: Array, status_id: String, turns: int) -> bool:
	for entry in active_statuses:
		if entry is Dictionary and String(entry.get("id", "")) == status_id \
			and (turns <= 0 or int(entry.get("turns", 0)) == turns):
			return true
	return false

func _log_contains(state: BattleState, fragment: String) -> bool:
	for line in state.log:
		if String(line).contains(fragment):
			return true
	return false

func _has_panel_option(dialogue: Control, option_id: String) -> bool:
	return dialogue.get_node_or_null("Window/Options/Option_%s" % option_id) != null

func _game_dialogue_context(game: Node) -> Dictionary:
	return {
		"timeline": game.timeline_state,
		"character": game.character_state,
		"legacy": game.legacy_state,
		"quest_definitions": {"qinghe_road_toll": game._quest_definition},
	}

func _load_game(save_path: String) -> Node:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	game.save_slot_path = save_path
	_press_pause_command(game, "Load")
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

func _action_has_key(action: StringName, keycode: int) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and event.physical_keycode == keycode:
			return true
	return false


func _contrast(left: Color, right: Color) -> float:
	var l1 := _luminance(left)
	var l2 := _luminance(right)
	return (maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05)


func _luminance(color: Color) -> float:
	var values := []
	for channel in [color.r, color.g, color.b]:
		values.append(channel / 12.92 if channel <= 0.03928 else pow((channel + 0.055) / 1.055, 2.4))
	return 0.2126 * values[0] + 0.7152 * values[1] + 0.0722 * values[2]


func _test_slice_rules_and_battle_items() -> void:
	# Shop, crafting, harvest and encounter rules.
	var character := _load_starting_character_state()
	character.silver = 200
	var timeline := TimelineStateModel.empty()
	var shop: Dictionary = ShopContent.load_shop(&"qinghe_apothecary")
	_expect(not shop.is_empty(), "the apothecary shop should load")
	var bought: Dictionary = ShopRules.buy(character, timeline, shop, &"antidote_pill", 1)
	_expect(bought["success"] and character.inventory.get("antidote_pill", 0) == 1
		and character.silver == 188, "buying an antidote should cost silver and add the item")
	_expect(ShopRules.stock_remaining(timeline, shop, &"antidote_pill") == 2,
		"buying should reduce today's stock")
	var sold: Dictionary = ShopRules.sell(character, shop,
		ItemContent.load_definition(&"antidote_pill"), 1)
	_expect(sold["success"] and not character.inventory.has("antidote_pill"),
		"selling should remove the item and pay silver")
	character.inventory["moonleaf_herb"] = 2
	var recipe: Dictionary = CraftingContent.load_recipe(&"healing_pill_recipe")
	var crafted: Dictionary = CraftingRules.craft(character, recipe, ItemContent.load_all())
	_expect(crafted["success"] and int(crafted["days"]) == 1
		and character.inventory.get("healing_pill", 0) == 2
		and not character.inventory.has("moonleaf_herb"),
		"crafting a healing pill should consume herbs, add the pill and report its day")
	var node := {"id": "test_spot", "item_id": "moonleaf_herb", "quantity": 1, "respawn_days": 3}
	var harvest: Dictionary = HarvestRules.harvest(character, node, 10)
	_expect(harvest["success"] and character.inventory.get("moonleaf_herb", 0) == 1,
		"harvesting should add the item")
	_expect(not HarvestRules.harvest(character, node, 11)["success"],
		"a gathered spot should refuse a second harvest before respawn")
	_expect(HarvestRules.available(character, node, 13),
		"a gathered spot should return on its respawn day")
	var wilds: Dictionary = MapContent.load_map(&"qinghe_wilds")
	_expect(not wilds.is_empty(), "wilds map should load")
	_expect(EncounterRules.zone_at(wilds, Vector2(200.0, 260.0)).get("id") == "tall_grass_north",
		"the north tall grass should be an encounter zone")
	_expect(EncounterRules.zone_at(wilds, Vector2(500.0, 500.0)).get("id") == "tall_grass_east",
		"the east tall grass should be an encounter zone")
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261216
	var rolled := false
	var zone: Dictionary = EncounterRules.zone_at(wilds, Vector2(200.0, 260.0))
	for _roll in range(80):
		if not EncounterRules.roll(zone, rng).is_empty():
			rolled = true
			break
	_expect(rolled, "seeded encounter rolls should produce an encounter")

	# Meditation, meridians, style switch, fusion and weapon family.
	var cultivator := _load_starting_character_state()
	var method: Dictionary = CultivationContent.load_method(&"qinghe_inner_art")
	var before_qi := int(cultivator.combat_stats["max_qi"])
	var meditated := CultivationRules.meditate(cultivator, method)
	_expect(meditated["success"] and int(meditated["days"]) == 1
		and int(cultivator.known_methods["qinghe_inner_art"]) == 25,
		"meditation should add progress and pass one day")
	for _session in range(3):
		CultivationRules.meditate(cultivator, method)
	_expect(int(cultivator.known_methods["qinghe_inner_art"]) == 0
		and cultivator.training_insight == 1
		and int(cultivator.combat_stats["max_qi"]) == before_qi + 1,
		"a full meditation cycle should grant insight and permanent Qi")
	cultivator.known_methods["ember_breath"] = 0
	cultivator.active_method_id = &"ember_breath"
	cultivator.current_hp = 2
	var ember: Dictionary = CultivationContent.load_method(&"ember_breath")
	var day_hp := cultivator.current_hp
	var failed_meditate: Dictionary = CultivationRules.meditate(cultivator, ember)
	_expect(not failed_meditate["success"] and cultivator.current_hp == day_hp,
		"a failed meditation should not cost HP or time")
	cultivator.active_method_id = &"qinghe_inner_art"
	var meridians: Array = CultivationContent.load_all_meridians()
	var lung: Dictionary = CultivationContent.load_meridian(&"lung_gate")
	var heart: Dictionary = CultivationContent.load_meridian(&"heart_gate")
	cultivator.training_insight = 5
	_expect(not CultivationRules.open_meridian(cultivator, heart, meridians)["success"],
		"meridians must open in chain order")
	_expect(CultivationRules.open_meridian(cultivator, lung, meridians)["success"],
		"the first meridian should open when affordable")
	cultivator.known_methods["origin_breath"] = 0
	cultivator.realm_id = &"second_rate"
	cultivator.training_insight = 5
	var origin: Dictionary = CultivationContent.load_method(&"origin_breath")
	var switched: Dictionary = CultivationRules.switch_method(cultivator, origin)
	_expect(switched["success"] and cultivator.active_method_id == &"origin_breath",
		"a known method should become active")
	cultivator.known_styles["iron_staff_form"] = true
	var staff_style: Dictionary = CultivationContent.load_style(&"iron_staff_form")
	_expect(not CultivationRules.switch_style(cultivator, staff_style, "unarmed")["success"],
		"a staff style should refuse an unarmed disciple")
	cultivator.equipment["weapon_id"] = "training_staff"
	_expect(CultivationRules.weapon_family(cultivator) == "staff",
		"weapon family should come from the equipped weapon")
	_expect(CultivationRules.switch_style(cultivator, staff_style, "staff")["success"],
		"a staff style should equip with a staff")
	cultivator.silver = 100
	cultivator.training_insight = 5
	cultivator.known_techniques["straight_palm"] = {
		"comprehension": 100, "mastery": 0, "execution_unlocked": true,
	}
	cultivator.known_techniques["bandit_slash"] = {
		"comprehension": 100, "mastery": 50, "execution_unlocked": true,
	}
	var fusion: Dictionary = CultivationContent.load_fusion(&"landslide_palm_fusion")
	_expect(CultivationRules.fuse_techniques(cultivator, fusion)["success"]
		and cultivator.known_techniques.has("landslide_palm"),
		"fusion should create Landslide Palm from both ready parents")

	# Manual learning teaches a style with no insight cost.
	var reader := _load_starting_character_state()
	var manual: Dictionary = ItemContent.load_definition(&"iron_staff_manual")
	reader.inventory["iron_staff_manual"] = 1
	var read: Dictionary = InventoryRules.use_item(reader, &"iron_staff_manual", &"field", manual)
	_expect(read["success"] and reader.known_styles.has("iron_staff_form")
		and reader.training_insight == 0 and not reader.inventory.has("iron_staff_manual"),
		"Iron Staff Manual should teach the style without spending insight")
	reader.inventory["iron_staff_manual"] = 1
	var failed_read: Dictionary = InventoryRules.use_item(reader, &"iron_staff_manual", &"field", manual)
	_expect(not failed_read["success"] and reader.inventory.get("iron_staff_manual", 0) == 1,
		"a failed manual read should consume nothing")
	var antidote: Dictionary = ItemContent.load_definition(&"antidote_pill")
	reader.inventory["antidote_pill"] = 1
	_expect(not InventoryRules.use_item(reader, &"antidote_pill", &"field", antidote)["success"],
		"antidote should be battle-only")
	reader.inventory["iron_staff"] = 1
	var equipped: Dictionary = InventoryRules.use_item(reader, &"iron_staff", &"field",
		ItemContent.load_definition(&"iron_staff"))
	_expect(equipped["success"] and reader.equipment["weapon_id"] == "iron_staff"
		and not reader.inventory.has("iron_staff")
		and CultivationRules.weapon_family(reader) == "staff",
		"equipping a weapon should consume its item and change the weapon family")

	# Glean fix, requirement lock, poison and battle item chooser.
	var bandit: Dictionary = BattleContentLoader.load_encounter(&"qinghe_roadside_bandit")
	var prepared: Dictionary = BattleContentLoader.prepare_encounter(bandit, _load_starting_character_state())
	_expect(String(prepared.get("glean_technique_id", "")) == "bandit_slash",
		"glean should come from the enemy's glean_technique_ids")
	var locked_encounter: Dictionary = bandit.duplicate(true)
	locked_encounter["technique"]["weapon_requirements"] = ["saber"]
	var unlocked_character := _load_starting_character_state()
	unlocked_character.known_techniques["straight_palm"] = {
		"comprehension": 100, "mastery": 20, "execution_unlocked": true,
	}
	var locked: Dictionary = BattleContentLoader.prepare_encounter(locked_encounter, unlocked_character)
	_expect(not bool(locked.get("technique_available", true))
		and String(locked.get("technique_lock_reason", "")).contains("Requires"),
		"an authored weapon requirement should lock the technique with a reason")
	var serpent: Dictionary = BattleContentLoader.load_encounter(&"qinghe_wilds_serpent")
	var fighter := _load_starting_character_state()
	fighter.inventory["antidote_pill"] = 1
	fighter.inventory["qi_pill"] = 1
	var prepared_serpent: Dictionary = BattleContentLoader.prepare_encounter(serpent, fighter)
	_expect((prepared_serpent.get("battle_items", []) as Array).size() >= 2,
		"battle should list all owned battle-usable items")
	var state := BattleStateModel.new(prepared_serpent)
	state.begin()
	state.player["hp"] = 20
	state.player["qi"] = 1
	state._apply_status(state.player, "poison", 3)
	var option_names: Array = []
	for option in state.item_options():
		option_names.append(option["id"])
	_expect(option_names.has("antidote_pill") and option_names.has("qi_pill") and option_names.has("healing_pill"),
		"item options should list owned pills")
	_expect(state.take_player_action(&"item", "qi_pill"), "the chosen Qi pill should be usable")
	_expect(state.active_actor == &"enemy" or state.player["qi"] >= 4,
		"using a Qi pill should restore Qi")
	state.outcome = &""
	state.active_actor = &"player"
	state.enemy["attack_status_effects"] = []
	state.player["hp"] = 20
	state._apply_status(state.player, "poison", 3)
	_expect(state.take_player_action(&"item", "antidote_pill")
		and not _has_status(state.player["statuses"], "poison", 0),
		"antidote should clear poison in battle")
	var result: Dictionary = state.result()
	_expect(int((result.get("item_uses_by_id", {}) as Dictionary).get("antidote_pill", 0)) >= 1,
		"battle result should track each used item by id")


func _test_slice_game_integration() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	var hud: Control = game.get_node("CanvasLayer/HUD")
	var status_label := game.get_node("CanvasLayer/HUD/Panel/Status") as Label
	_expect(game.current_map.map_id == &"village", "game should start in the village")
	game.change_map(&"qinghe_wilds", &"entry")
	await get_tree().process_frame
	_expect(game.current_map.map_id == &"qinghe_wilds", "wilds map scene should register and load")
	_expect(status_label.text.contains("Qinghe Wilds"), "HUD should show the wilds place name")
	_expect(not game.get_node("Foreground").visible,
		"wilds should keep the foreground branch overlay hidden")
	_expect(Music.current == "wilds", "wilds should play its ambience track")
	var shop_panel: Control = game.get_node("CanvasLayer/ShopPanel")
	game.current_map.shop_requested.emit(&"qinghe_apothecary")
	_expect(shop_panel.visible and not hud.visible and not game.player.is_physics_processing(),
		"requesting a shop should open the panel and freeze the map")
	shop_panel.close_now()
	_expect(not shop_panel.visible and hud.visible and game.player.is_physics_processing(),
		"closing the shop should restore the HUD and player control")
	var crafting_panel: Control = game.get_node("CanvasLayer/CraftingPanel")
	game.current_map.station_requested.emit(&"AlchemyTable", "alchemy")
	_expect(crafting_panel.visible and not hud.visible, "station request should open crafting")
	crafting_panel.close_now()
	_expect(not crafting_panel.visible and hud.visible, "closing crafting should restore the HUD")
	game.change_map(&"village", &"entry")
	await get_tree().process_frame
	game.character_state.inventory.erase("moonleaf_herb")
	game.current_map.harvest_requested.emit(&"village_moonleaf_south")
	_expect(game.character_state.inventory.get("moonleaf_herb", 0) == 1,
		"harvest request should add the gathered item")
	var spot := game.current_map.get_node_or_null("village_moonleaf_south") as Node2D
	_expect(spot != null and not spot.visible, "a gathered spot should hide until respawn")
	game.current_map.refresh_harvest_nodes(game.character_state, game._current_day() + 3)
	_expect(spot != null and spot.visible, "a gathered spot should reappear on its respawn day")
	game.current_map.harvest_requested.emit(&"village_moonleaf_south")
	_expect(game.character_state.inventory.get("moonleaf_herb", 0) == 1,
		"harvesting a hidden spot again should not add items")

	# Meditation uses the active method and costs a day on success only.
	var day_before: String = game.timeline_state.date_text()
	game._on_meditate_pressed()
	_expect(int(game.character_state.known_methods["qinghe_inner_art"]) == 25,
		"pause Meditate should use the active method")
	_expect(game.timeline_state.date_text() != day_before, "successful meditation should pass a day")
	game.character_state.known_methods["ember_breath"] = 0
	game.character_state.active_method_id = &"ember_breath"
	game.character_state.current_hp = 2
	var day_low_hp: String = game.timeline_state.date_text()
	game._on_meditate_pressed()
	_expect(game.timeline_state.date_text() == day_low_hp and game.character_state.current_hp == 2,
		"failed meditation should cost no time")
	game.character_state.active_method_id = &"qinghe_inner_art"
	game.character_state.current_hp = 42

	# Wilds tall grass encounter triggers with seeded rolls.
	game.change_map(&"qinghe_wilds", &"entry")
	await get_tree().process_frame
	game.player.position = Vector2(180.0, 280.0)
	game._last_step_pos = game.player.position
	game._encounter_zone_id = "tall_grass_north"
	game._encounter_grace["tall_grass_north"] = 0
	var triggered := false
	for index in range(120):
		game.player.position = Vector2(180.0 + (12.0 if index % 2 == 0 else 0.0), 280.0)
		game._update_encounters()
		if game._battle_screen != null or game._battle_pending:
			triggered = true
			break
	_expect(triggered, "walking in tall grass should eventually start an encounter")

	# Glean application and status regression handling.
	game._battle_screen = null
	game._battle_pending = false
	if game._ink != null:
		game._ink._busy = false
	game.change_map(&"village", &"entry")
	await get_tree().process_frame
	game._apply_gleaned_technique({"gleaned_technique_id": "bandit_slash"})
	_expect(game.character_state.known_techniques.has("bandit_slash")
		and not game.character_state.known_techniques["bandit_slash"]["execution_unlocked"]
		and int(game.character_state.known_techniques["bandit_slash"]["comprehension"]) == 25,
		"glean should grant partial comprehension with execution locked")
	game.timeline_state.advance_days(5)
	game._refresh_time_display()
	var status_panel: Control = game.get_node("CanvasLayer/StatusInventoryPanel")
	status_panel.open(game.character_state, game.timeline_state, game.legacy_state)
	status_panel.time_action_resolved.emit("Cultivate", 1, "Cultivated.", "修", Color("#8bb6d6"))
	await get_tree().process_frame
	_expect(not status_panel.visible and game.legacy_state.life_count == 2,
		"a status time action on the catastrophe day should regress and close the panel")
	_expect(hud.visible and game.player.is_physics_processing(),
		"regression from a status action should restore the HUD and player")
	game.queue_free()
	await get_tree().process_frame


func _test_slice_panels_and_layout() -> void:
	var game: Node = MainScene.instantiate()
	get_tree().root.add_child(game)
	await get_tree().process_frame
	var frame := Rect2(0.0, 0.0, 640.0, 360.0)
	var shop_panel: Control = game.get_node("CanvasLayer/ShopPanel")
	var crafting_panel: Control = game.get_node("CanvasLayer/CraftingPanel")
	_expect(shop_panel != null and crafting_panel != null,
		"main scene should carry ShopPanel and CraftingPanel")
	shop_panel.open(game.character_state, game.timeline_state, &"qinghe_general_store")
	await get_tree().process_frame
	_expect(frame.encloses(shop_panel.get_node("Window").get_global_rect()),
		"the shop window should stay inside 640x360")
	crafting_panel.open(game.character_state, game.timeline_state, &"AlchemyTable", "alchemy")
	await get_tree().process_frame
	_expect(frame.encloses(crafting_panel.get_node("Window").get_global_rect()),
		"the crafting window should stay inside 640x360")
	for panel in [shop_panel, crafting_panel]:
		var window := panel.get_node("Window") as Control
		for child in window.find_children("*", "Control", true, false):
			var control := child as Control
			if not control.visible:
				continue
			if control is Label or control is Button:
				_expect(frame.encloses(control.get_global_rect()),
					"%s control '%s' should stay inside the frame" % [panel.name, control.name])
			_expect(window.get_global_rect().encloses(control.get_global_rect()),
				"%s control '%s' should stay inside its window" % [panel.name, control.name])
	shop_panel.close_now()
	crafting_panel.close_now()
	game.queue_free()
	await get_tree().process_frame


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	printerr("FAIL: %s" % message)
	_failures += 1
