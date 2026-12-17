extends Node

## Plays the real game scene with simulated keyboard input and saves a frame at
## each beat, so the flow can be checked the way a player sees it: pause
## navigation, the Status/Inventory panel, item read/use, save/load feedback,
## Seo dialogue and training, road walking, bandit aggro, leash, return and
## contact, the battle and its status badges, the inn and the inn exit.
##
##   godot --path . --resolution 1280x720 res://tools/play_test.tscn -- \
##       --capture-dir=<path>

const MainScene = preload("res://scenes/main.tscn")
const CaptureUtil = preload("res://tools/capture_util.gd")

var _out := ""
var _game: Node
var _frame := 0


func _ready() -> void:
	_out = CaptureUtil.capture_dir("play")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_game = MainScene.instantiate()
	add_child(_game)
	_game.save_slot_path = _out.path_join("playtest_save.json")
	await get_tree().create_timer(0.9).timeout
	await _shot("1_spawn")
	await _capture_environment_motion()

	# Pause navigation and the Status/Inventory panel using real keys.
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.3).timeout
	print("PAUSE_OPEN %s focus=%s" % [_game._pause_panel.visible, _focused_name()])
	await _shot("1_pause")
	await _tap_key(KEY_S)
	print("PAUSE_FOCUS_MEDITATE %s" % _focused_name())
	await _tap_key(KEY_S)
	print("PAUSE_FOCUS_STATUS %s" % _focused_name())
	await _shot("1_pause_focus_status")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	print("STATUS_PANEL open=%s pause=%s hud=%s focus=%s" % [
		_game._status_panel.visible, _game._pause_panel.visible,
		_game._hud.visible, _focused_name()])
	await _shot("1_status_panel")
	await _tap_key(KEY_S)
	print("STATUS_TAB_FOCUS %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.25).timeout
	print("INVENTORY_TABS status=%s inventory=%s focus=%s" % [
		_game._status_panel._status_tab.button_pressed,
		_game._status_panel._inventory_tab.button_pressed, _focused_name()])
	await _shot("1_inventory_panel")
	await _focus_until(KEY_S, "Item_straight_palm_manual", 6)
	var item_name := _game._status_panel._item_name as Label
	var action_button := _game._status_panel._action_button as Button
	print("INVENTORY_MANUAL focus=%s item=%s action=%s disabled=%s" % [
		_focused_name(), item_name.text, action_button.text, action_button.disabled])
	await _shot("1_inventory_manual")
	await _focus_until(KEY_W, "Action", 8)
	print("INVENTORY_ACTION focus=%s item=%s action=%s disabled=%s" % [
		_focused_name(), item_name.text, action_button.text, action_button.disabled])
	await _shot("1_inventory_action")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	print("INVENTORY_AFTER_READ comp=%d manual=%d focus=%s feedback=%s status=%s" % [
		int(_game.character_state.known_techniques["straight_palm"]["comprehension"]),
		int(_game.character_state.inventory.get("straight_palm_manual", 0)),
		_focused_name(), _game._status_panel._feedback_label.text,
		_game._status_panel._item_status.text])
	await _shot("1_inventory_read")
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.25).timeout
	print("STATUS_CLOSED panel=%s hud=%s" % [
		_game._status_panel.visible, _game._hud.visible])
	await _shot("1_hud_after_inventory")

	# Save and load feedback using real keys.
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.2).timeout
	await _tap_key(KEY_S)
	await _tap_key(KEY_S)
	await _tap_key(KEY_S)
	print("PAUSE_FOCUS_SAVE %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.2).timeout
	print("SAVE_FEEDBACK %s" % _game._message_label.text)
	await _shot("1_pause_saved")
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.25).timeout
	await _shot("1_hud_saved")
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.2).timeout
	await _tap_key(KEY_S)
	await _tap_key(KEY_S)
	await _tap_key(KEY_S)
	await _tap_key(KEY_S)
	print("PAUSE_FOCUS_LOAD %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.2).timeout
	print("LOAD_FEEDBACK %s" % _game._message_label.text)
	await _shot("1_pause_loaded")
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.25).timeout

	# Instructor Seo: contextual prompt, dialogue typing, training keys.
	_game.player.position = Vector2(304.0, 388.0)
	_game.player.facing = Vector2.UP
	await get_tree().process_frame
	await _shot("2_prompt_seo")
	print("PROMPT_SEO %s" % _game._prompt_label.text)
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.35).timeout
	await _shot("2_dialogue_seo_typing")
	await _finish_dialogue_typing()
	await _shot("2_dialogue_seo")
	print("SEO_DIALOGUE_FOCUS %s" % _focused_name())
	await _focus_until(KEY_S, "Option_train", 4)
	print("SEO_FOCUS_TRAIN %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.4).timeout
	await _shot("2_training_open")
	print("TRAINING_FOCUS %s" % _focused_name())
	print("TRAINING_PRACTICE_DISABLED %s" % _game._training_panel._practice_button.disabled)
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.34).timeout
	await _shot("2_training_stinger")
	await _wait_for_training_idle()
	await _shot("2_training_study")
	print("TRAINING_AFTER_STUDY date=%s message=%s focus=%s" % [
		_game.timeline_state.date_text(),
		_game._training_panel._message.text, _focused_name()])
	await _tap_key(KEY_S)
	print("TRAINING_FOCUS_PRACTICE %s disabled=%s" % [
		_focused_name(), _game._training_panel._practice_button.disabled])
	await _shot("2_training_practice_ready")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.34).timeout
	await _shot("2_training_practice_stinger")
	await _wait_for_training_idle()
	await _shot("2_training_practiced")
	print("TRAINING_AFTER_PRACTICE date=%s message=%s focus=%s" % [
		_game.timeline_state.date_text(),
		_game._training_panel._message.text, _focused_name()])
	await _focus_until(KEY_S, "Breakthrough", 6)
	print("TRAINING_FOCUS_BREAKTHROUGH %s" % _focused_name())
	await _shot("2_training_breakthrough_focus")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.25).timeout
	await _shot("2_training_breakthrough_try")
	print("TRAINING_BREAKTHROUGH %s" % _game._training_panel._message.text)
	await _focus_until(KEY_S, "Close", 5)
	print("TRAINING_FOCUS_CLOSE %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.35).timeout

	# Seo's remaining options: accept the quest, then leave on the active node.
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.3).timeout
	await _finish_dialogue_typing()
	print("SEO_FOCUS_ACCEPT %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	await _finish_dialogue_typing()
	await _shot("2_dialogue_seo_accepted")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.25).timeout
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.3).timeout
	await _finish_dialogue_typing()
	await _shot("2_dialogue_seo_active")
	await _focus_until(KEY_S, "Option_leave", 4)
	print("SEO_FOCUS_LEAVE %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout

	# Bandit aggro, leash return, road walk and contact.
	var enemy: RoamingEnemy = _game.current_map.get_node_or_null("RoadsideBandit") as RoamingEnemy
	if enemy != null:
		_game.player.position = Vector2(350.0, 470.0)
		_game.player.facing = Vector2.RIGHT
		await get_tree().create_timer(0.45).timeout
		print("BANDIT_AGGRO chasing=%s pos=%s" % [enemy._chasing, enemy.position])
		await _shot("3_bandit_aggro")
		_game.player.position = Vector2(250.0, 456.0)
		await get_tree().create_timer(1.5).timeout
		print("BANDIT_LEASH chasing=%s dist_home=%.1f" % [
			enemy._chasing, enemy.position.distance_to(enemy.home)])
		await _shot("3_bandit_leash")
	_game.player.position = Vector2(250.0, 456.0)
	_game.player.facing = Vector2.RIGHT
	await _hold("move_right", 0.55)
	await _shot("3_road")
	print("ROAD_POS %s" % _game.player.position)
	var met: bool = await _wait_for(func() -> bool: return _game._dialogue_panel.visible, 6.0)
	print("CONTACT %s pos=%s bandit=%s" % [
		met, _game.player.position,
		_game.current_map.get_node_or_null("RoadsideBandit").position])
	await get_tree().create_timer(0.35).timeout
	await _shot("3_contact_dialogue")
	await _finish_dialogue_typing()
	await _shot("3_bandit_dialogue")
	print("BANDIT_FOCUS %s" % _focused_name())
	await _focus_until(KEY_S, "Option_fight", 4)
	print("BANDIT_FOCUS_FIGHT %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.22).timeout
	await _shot("4_battle_entry_swirl")
	var battle: Node = _game._battle_screen
	if battle == null:
		await _wait_for(func() -> bool: return _game._battle_screen != null, 3.0)
		battle = _game._battle_screen
	if battle != null:
		await get_tree().create_timer(1.15).timeout
		await _shot("4_battle_intro")
		var waited := 0.0
		while battle.intro_running() and waited < 5.0:
			await get_tree().create_timer(0.05).timeout
			waited += 0.05
		await get_tree().create_timer(0.2).timeout
		await _shot("4_battle_idle")
		print("BATTLE_FOCUS %s" % _focused_name())
		await _focus_until(KEY_D, "Attack", 6)
		await _tap_key(KEY_ENTER)
		await get_tree().create_timer(0.46).timeout
		await _shot("4_battle_attack")
		await get_tree().create_timer(0.32).timeout
		await _shot("4_battle_hit")
		await _wait_for_action(battle, "ENEMY TURN", "4_battle_turn_strip_enemy")
		print("BATTLE_ENEMY_HP %d PLAYER_HP %d" % [
			battle.state.enemy["hp"], battle.state.player["hp"]])
		await _focus_until(KEY_D, "Defend", 6)
		print("BATTLE_FOCUS_DEFEND %s" % _focused_name())
		await _tap_key(KEY_ENTER)
		await get_tree().create_timer(0.28).timeout
		await _shot("4_battle_guard")
		await _wait_for_action(battle)
		var player_strip := _find_turn_strip(battle, "YOUR TURN")
		if player_strip != null:
			await get_tree().create_timer(0.06).timeout
			await _shot("4_battle_turn_strip_player")
		await _focus_until(KEY_D, "Technique", 6)
		print("BATTLE_FOCUS_TECHNIQUE %s disabled=%s" % [
			_focused_name(), battle._technique_button.disabled])
		await _tap_key(KEY_ENTER)
		await get_tree().create_timer(0.35).timeout
		await _shot("4_battle_technique")
		await get_tree().create_timer(0.32).timeout
		await _shot("4_battle_cutin")
		await get_tree().create_timer(0.45).timeout
		await _shot("4_battle_technique_hit")
		await _wait_for_action(battle)
		await _shot("4_battle_status_badges")
		print("BATTLE_STATUS_BADGES enemy=%s player=%s" % [
			_status_nodes(battle.get_node(
				"Panel/Margin/Content/Combatants/EnemyCard/Rows/Header/StatusRow")),
			_status_nodes(battle.get_node(
				"Panel/Margin/Content/Combatants/PlayerCard/Rows/Header/StatusRow"))])
		await _focus_until(KEY_D, "Item", 6)
		print("BATTLE_FOCUS_ITEM %s disabled=%s" % [
			_focused_name(), battle._item_button.disabled])
		if not battle._item_button.disabled:
			await _tap_key(KEY_ENTER)
			await get_tree().create_timer(0.3).timeout
			await _shot("4_battle_item_chooser")
			print("BATTLE_ITEM_CHOOSER %s" % str(battle.get_node_or_null("ItemChooser") != null))
			if battle.get_node_or_null("ItemChooser") != null:
				await _tap_key(KEY_ENTER)
			await get_tree().create_timer(0.3).timeout
			await _wait_for_action(battle)
			print("BATTLE_AFTER_ITEM focus=%s item_disabled=%s" % [
				_focused_name(), battle._item_button.disabled])
		var guard := 0
		while battle.state.outcome.is_empty() and guard < 8:
			guard += 1
			await _focus_until(KEY_D, "Attack", 8)
			await _tap_key(KEY_ENTER)
			await get_tree().create_timer(0.3).timeout
			await _wait_for_action(battle)
		print("BATTLE_OUTCOME %s" % battle.state.outcome)
		await get_tree().create_timer(0.42).timeout
		await _shot("4_battle_outcome_eyecatch")
		var eyecatch_wait := 0.0
		while battle._overlay.is_busy() and eyecatch_wait < 3.0:
			await get_tree().create_timer(0.05).timeout
			eyecatch_wait += 0.05
		await _shot("4_battle_result")
		print("BATTLE_RESULT_FOCUS %s return_visible=%s" % [
			_focused_name(), battle._return_button.visible])
		await _focus_until(KEY_D, "Return", 8)
		print("BATTLE_FOCUS_RETURN %s" % _focused_name())
		await _shot("4_battle_victory")
		await _tap_key(KEY_ENTER)
		var closed: bool = await _wait_for(func() -> bool: return _game._battle_screen == null, 4.0)
		print("BATTLE_CLOSED %s" % closed)
		await get_tree().create_timer(0.1).timeout
		await _shot("5_battle_exit_iris")
		await get_tree().create_timer(0.5).timeout
	await _shot("5_village_after")
	print("VILLAGE_AFTER map=%s bandit=%s" % [
		_game.current_map.map_id,
		_game.current_map.get_node_or_null("RoadsideBandit").available])

	# Status/Inventory panel after battle: HP is injured, so use a Travel Ration.
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.2).timeout
	await _tap_key(KEY_S)
	await _tap_key(KEY_S)
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	await _tap_key(KEY_S)
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.25).timeout
	await _shot("5_after_battle_inventory")
	print("AFTER_BATTLE_INVENTORY focus=%s hp=%d" % [
		_focused_name(), _game.character_state.current_hp])
	await _focus_until(KEY_S, "Item_travel_ration", 6)
	await _focus_until(KEY_S, "Action", 4)
	print("AFTER_BATTLE_ACTION focus=%s item=%s action=%s disabled=%s" % [
		_focused_name(), item_name.text, action_button.text, action_button.disabled])
	await _shot("5_after_battle_ration_ready")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	await _shot("5_after_battle_ration_used")
	print("AFTER_BATTLE_RATION hp=%d rations=%d focus=%s feedback=%s status=%s" % [
		_game.character_state.current_hp,
		int(_game.character_state.inventory.get("travel_ration", 0)),
		_focused_name(), _game._status_panel._feedback_label.text,
		_game._status_panel._item_status.text])
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.25).timeout

	# Post-defeat Seo dialogue: ask about the road, then leave.
	_game.player.position = Vector2(304.0, 388.0)
	_game.player.facing = Vector2.UP
	await get_tree().process_frame
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.35).timeout
	await _finish_dialogue_typing()
	await _shot("5_dialogue_seo_defeated")
	print("SEO_DEFEATED_FOCUS %s" % _focused_name())
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	await _finish_dialogue_typing()
	await _shot("5_dialogue_seo_advice")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout

	# Inn door, innkeeper behind the counter and the inn exit.
	_game.player.position = Vector2(465.0, 440.0)
	_game.player.facing = Vector2.UP
	await get_tree().process_frame
	await _shot("5_prompt_inn_door")
	print("PROMPT_INN_DOOR %s" % _game._prompt_label.text)
	_game.player.position = Vector2(465.0, 420.0)
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_for(func() -> bool: return _game.current_map.map_id == &"inn", 3.0)
	await get_tree().create_timer(0.9).timeout
	await _shot("6_inn")
	print("INN_MAP %s prompt=%s" % [_game.current_map.map_id, _game._prompt_label.text])
	_game.player.position = Vector2(430.0, 280.0)
	_game.player.facing = Vector2.UP
	await get_tree().process_frame
	await _shot("6_innkeeper_prompt")
	print("PROMPT_INNKEEPER %s" % _game._prompt_label.text)
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.4).timeout
	await _shot("6_innkeeper_dialogue_typing")
	await _finish_dialogue_typing()
	await _shot("6_innkeeper_dialogue")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.35).timeout
	await _finish_dialogue_typing()
	await _shot("6_innkeeper_road")
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.3).timeout
	_game.player.position = Vector2(320.0, 262.0)
	_game.player.facing = Vector2.UP
	await get_tree().process_frame
	await _shot("7_inn_exit_prompt")
	print("PROMPT_INN_EXIT %s" % _game._prompt_label.text)
	await _wait_for(func() -> bool: return _game.current_map.map_id == &"village", 3.0)
	await get_tree().create_timer(0.9).timeout
	await _shot("7_village_exit")
	print("VILLAGE_EXIT_MAP %s pos=%s" % [_game.current_map.map_id, _game.player.position])

	# Wilds travel, tall grass, harvest and return to the village.
	_game.player.position = Vector2(820.0, 528.0)
	_game.player.facing = Vector2.RIGHT
	await get_tree().process_frame
	await get_tree().process_frame
	print("PROMPT_WILDS_GATE %s" % _game._prompt_label.text)
	await _shot("8_prompt_wilds_gate")
	_game.player.position = Vector2(856.0, 528.0)
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_for(func() -> bool: return _game.current_map.map_id == &"qinghe_wilds", 3.0)
	await get_tree().create_timer(0.9).timeout
	await _shot("8_wilds")
	print("WILDS_MAP %s status=%s foreground=%s music=%s player=%s cam=%s depth=%s" % [
		_game.current_map.map_id, _game._status_label.text,
		_game.get_node("Foreground").visible, Music.current, _game.player.position,
		_game._camera.global_position, _game.get_node("Foreground/Depth").position])
	_game.character_state.inventory.erase("moonleaf_herb")
	_game.player.position = Vector2(552.0, 244.0)
	_game.player.facing = Vector2.UP
	await get_tree().process_frame
	await get_tree().process_frame
	print("PROMPT_HARVEST %s" % _game._prompt_label.text)
	await _shot("8_prompt_harvest")
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.3).timeout
	await _shot("8_wilds_harvest")
	print("HARVEST moonleaf=%d node_visible=%s message=%s" % [
		int(_game.character_state.inventory.get("moonleaf_herb", 0)),
		_game.current_map.get_node("wilds_moonleaf_pond").visible, _game._message_label.text])

	# Tall grass encounter: real movement inside the north zone with seeded rolls.
	_game.player.position = Vector2(180.0, 280.0)
	_game.player.facing = Vector2.RIGHT
	await get_tree().process_frame
	var encounter_started := false
	for step in range(80):
		_game.player.position = Vector2(180.0 + (12.0 if step % 2 == 0 else 0.0), 280.0)
		_game._update_encounters()
		if _game._battle_screen != null or _game._battle_pending:
			encounter_started = true
			break
	await _wait_for(func() -> bool: return _game._battle_screen != null, 3.0)
	await get_tree().create_timer(0.3).timeout
	await _shot("8_wilds_encounter")
	print("ENCOUNTER started=%s battle=%s" % [
		encounter_started, _game._battle_screen != null])
	if _game._battle_screen != null:
		_game._close_battle()
		await get_tree().create_timer(0.6).timeout
	_game.player.position = Vector2(44.0, 416.0)
	_game.player.facing = Vector2.LEFT
	await get_tree().process_frame
	await get_tree().process_frame
	await _wait_for(func() -> bool: return _game.current_map.map_id == &"village", 3.0)
	await get_tree().create_timer(0.9).timeout
	await _shot("8_village_return")

	# Merchant shop: buy a Healing Pill, switch to the sell tab and close.
	_game.player.position = Vector2(566.0, 524.0)
	_game.player.facing = Vector2.UP
	await get_tree().process_frame
	await get_tree().process_frame
	print("PROMPT_SHOP %s" % _game._prompt_label.text)
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.4).timeout
	await _shot("9_shop_open")
	if _game._shop_panel.visible:
		var pill_button := _game._shop_panel._item_list.get_node("Item_healing_pill") as Button
		pill_button.grab_focus()
		await get_tree().process_frame
		print("SHOP_FOCUS_PILL %s" % _focused_name())
		await _tap_key(KEY_ENTER)
		var shop_action := _game._shop_panel._action_button as Button
		shop_action.grab_focus()
		await get_tree().process_frame
		await _tap_key(KEY_ENTER)
		await get_tree().create_timer(0.25).timeout
		await _shot("9_shop_bought")
		print("SHOP_BUY silver=%d pills=%d feedback=%s" % [
			_game.character_state.silver,
			int(_game.character_state.inventory.get("healing_pill", 0)),
			_game._shop_panel._feedback_label.text])
		_game._shop_panel._sell_tab.pressed.emit()
		await get_tree().process_frame
		await _shot("9_shop_sell")
		await _tap_key(KEY_ESCAPE)
		await get_tree().create_timer(0.3).timeout
	print("SHOP_CLOSED panel=%s hud=%s" % [_game._shop_panel.visible, _game._hud.visible])

	# Alchemy table: craft a Healing Pill with the shared time card.
	_game.character_state.inventory["moonleaf_herb"] = 2
	_game.player.position = Vector2(348.0, 574.0)
	_game.player.facing = Vector2.DOWN
	await get_tree().process_frame
	await get_tree().process_frame
	print("PROMPT_ALCHEMY %s" % _game._prompt_label.text)
	await _tap_key(KEY_E)
	await get_tree().create_timer(0.4).timeout
	await _shot("9_alchemy_open")
	if _game._crafting_panel.visible:
		var recipe_button := _game._crafting_panel._recipe_list.get_node("Recipe_healing_pill_recipe") as Button
		recipe_button.grab_focus()
		await get_tree().process_frame
		print("ALCHEMY_FOCUS_RECIPE %s" % _focused_name())
		await _tap_key(KEY_ENTER)
		var craft_action := _game._crafting_panel._action_button as Button
		craft_action.grab_focus()
		await get_tree().process_frame
		await _tap_key(KEY_ENTER)
		await get_tree().create_timer(0.34).timeout
		await _shot("9_alchemy_stinger")
		await _wait_for_training_idle()
		await _shot("9_alchemy_crafted")
		print("ALCHEMY date=%s herbs=%d feedback=%s" % [
			_game.timeline_state.date_text(),
			int(_game.character_state.inventory.get("moonleaf_herb", 0)),
			_game._crafting_panel._feedback_label.text])
		await _tap_key(KEY_ESCAPE)
		await get_tree().create_timer(0.3).timeout
	print("ALCHEMY_CLOSED panel=%s hud=%s" % [_game._crafting_panel.visible, _game._hud.visible])

	# Pause Meditate uses the active method and shows its time card.
	await _tap_key(KEY_ESCAPE)
	await get_tree().create_timer(0.2).timeout
	await _focus_until(KEY_S, "Meditate", 6)
	await _tap_key(KEY_ENTER)
	await get_tree().create_timer(0.34).timeout
	await _shot("9_meditate_stinger")
	await _wait_for_training_idle()
	await _shot("9_meditate_done")
	print("MEDITATE date=%s progress=%d" % [
		_game.timeline_state.date_text(),
		int(_game.character_state.known_methods.get("qinghe_inner_art", 0))])
	print("FINAL_MAP %s pos=%s" % [_game.current_map.map_id, _game.player.position])
	print("CAPTURE %d frames" % _frame)
	print("CAPTURE_DIR %s" % _out)
	var save_path := _out.path_join("playtest_save.json")
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	# Release the audio playbacks and let the audio thread drop them before
	# quitting, so the run exits with no leaked stream instances.
	Music.stop()
	Sfx.stop_all()
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()


## Three still frames from the spawn view check that the drawn water, foliage,
## clouds and wind change between frames; one line reports the changed pixels.
func _capture_environment_motion() -> void:
	var shots: Array[Image] = []
	# The HUD covers the sky lane from the spawn camera, so the stills hide it
	# for the three frames to show the drifting clouds as well as ground art.
	_game._hud.visible = false
	await get_tree().process_frame
	for step in 3:
		await _shot("1_env_motion")
		shots.append(get_viewport().get_texture().get_image())
		if step < 2:
			await get_tree().create_timer(0.5).timeout
	_game._hud.visible = true
	await get_tree().process_frame
	var regions := _environment_regions(_game.current_map)
	var parts: PackedStringArray = []
	for key in ["water", "foliage", "clouds", "wind"]:
		var changed := 0
		for index in range(1, shots.size()):
			changed += _changed_region_pixels(shots[index - 1], shots[index], regions.get(key, []))
		parts.append("%s=%d" % [key, changed])
	print("PLAYTEST_ENV_MOTION pairs=%d %s" % [shots.size() - 1, " ".join(parts)])

## Screen-space rects of the drawn water, swaying foliage, clouds and wind in
## the current map, for the motion check above.
func _environment_regions(map: Node) -> Dictionary:
	var regions := {"water": [], "foliage": [], "clouds": [], "wind": []}
	if map == null:
		return regions
	var water := map.get_node_or_null("Water") as AnimatedSprite2D
	if water != null:
		regions["water"].append(_sprite_screen_rect(water))
	for child in map.get_children():
		if child is ScenerySway:
			regions["foliage"].append(_sprite_screen_rect(child))
		elif child is CloudLayer:
			for cloud in child.get_children():
				if cloud is Sprite2D and cloud.region_enabled:
					regions["clouds"].append(_rect_screen_rect(cloud,
						Rect2(Vector2.ZERO, cloud.region_rect.size)))
		elif child is WindLayer:
			for wisp in child.get_children():
				if wisp is AnimatedSprite2D:
					regions["wind"].append(_sprite_screen_rect(wisp))
	return regions

func _sprite_screen_rect(sprite: AnimatedSprite2D) -> Rect2:
	var texture := sprite.sprite_frames.get_frame_texture("play", 0)
	if texture == null:
		return Rect2()
	var size := texture.get_size()
	var top_left: Vector2 = sprite.offset - (size * 0.5 if sprite.centered else Vector2.ZERO)
	return _rect_screen_rect(sprite, Rect2(top_left, size))

func _rect_screen_rect(node: Node2D, local: Rect2) -> Rect2:
	var xf: Transform2D = get_viewport().get_canvas_transform() * node.get_global_transform()
	var rect := Rect2(xf * local.position, Vector2.ZERO)
	for corner in [local.position + Vector2(local.size.x, 0.0),
			local.position + Vector2(0.0, local.size.y), local.end]:
		rect = rect.expand(xf * corner)
	return rect

func _changed_region_pixels(before: Image, after: Image, regions: Array) -> int:
	var a := before.duplicate() as Image
	var b := after.duplicate() as Image
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var data_a := a.get_data()
	var data_b := b.get_data()
	var size := a.get_size()
	var view_size := get_viewport().get_visible_rect().size
	var scale := Vector2(size) / view_size
	var bounds := Rect2i(Vector2i.ZERO, size)
	var changed := 0
	for item in regions:
		var rect: Rect2 = item
		var scaled := Rect2(rect.position * scale, rect.size * scale).intersection(Rect2(bounds))
		for y in range(int(scaled.position.y), int(scaled.end.y), 2):
			var row := y * size.x * 3
			for x in range(int(scaled.position.x), int(scaled.end.x), 2):
				var index := row + x * 3
				var delta := absi(data_a[index] - data_b[index]) \
					+ absi(data_a[index + 1] - data_b[index + 1]) \
					+ absi(data_a[index + 2] - data_b[index + 2])
				if delta > 24:
					changed += 1
	return changed

func _focused_name() -> String:
	var owner := get_viewport().gui_get_focus_owner()
	return String(owner.name) if owner != null else "<none>"


func _status_nodes(row: Node) -> String:
	if row == null:
		return "<missing>"
	var names: PackedStringArray = []
	for child in row.get_children():
		var turns := child.get_node_or_null("Turns") as Label
		var turns_text := turns.text if turns != null else "?"
		names.append("%s:%s" % [child.name, turns_text])
	return ", ".join(names) if not names.is_empty() else "<none>"


func _focus_until(key: int, target_name: String, limit: int) -> bool:
	for step in limit:
		if _focused_name() == target_name:
			return true
		await _tap_key(key)
		await get_tree().process_frame
	return _focused_name() == target_name


func _finish_dialogue_typing() -> void:
	if not _game._dialogue_panel.visible:
		return
	var text := _game._dialogue_panel.get_node("Window/Text") as Label
	if text.visible_characters < text.text.length():
		await _tap_key(KEY_ENTER)
		await get_tree().create_timer(0.12).timeout


func _wait_for_training_idle() -> void:
	var waited := 0.0
	while (_game._training_panel.is_busy() or _game._ink.is_busy()) and waited < 4.0:
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	await get_tree().process_frame


func _find_turn_strip(battle: Node, title: String) -> Control:
	for child in battle.get_children():
		if not (child is Control) or not String(child.name).begins_with("TurnStrip"):
			continue
		var title_label := child.get_node_or_null("Title") as Label
		if title_label != null and title_label.text == title:
			return child as Control
	return null

func _wait_for_action(battle: Node, capture_title: String = "",
		capture_label: String = "4_battle_turn_strip") -> void:
	var waited := 0.0
	var strip_shot := false
	while waited < 4.0:
		if not capture_title.is_empty() and not strip_shot:
			var strip := _find_turn_strip(battle, capture_title)
			if strip != null:
				await get_tree().create_timer(0.06).timeout
				await _shot(capture_label)
				strip_shot = true
		if battle.state.outcome.is_empty() and not battle._action_running \
				and not battle._attack_button.disabled \
				and (battle._overlay == null or not battle._overlay.is_busy()):
			return
		if not battle.state.outcome.is_empty() and battle._return_button.visible:
			return
		await get_tree().create_timer(0.05).timeout
		waited += 0.05


func _tap_key(keycode: int) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		get_viewport().push_input(event)
	await get_tree().process_frame


func _hold(action: String, seconds: float) -> void:
	Input.action_press(action)
	await get_tree().create_timer(seconds).timeout
	Input.action_release(action)
	await get_tree().process_frame


func _wait_for(check: Callable, limit: float) -> bool:
	var waited := 0.0
	while waited < limit:
		if check.call():
			return true
		await get_tree().create_timer(0.05).timeout
		waited += 0.05
	return false


func _shot(label: String) -> void:
	await CaptureUtil.save_frame(get_tree(), "%s/%s_%02d.png" % [_out, label, _frame])
	_frame += 1
