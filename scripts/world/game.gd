extends Node2D

const WorldMapScene = preload("res://scenes/world/village.tscn")
const WildsScene = preload("res://scenes/world/qinghe_wilds.tscn")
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
const LegacyStateModel = preload("res://scripts/legacy/legacy_state.gd")
const EventContentLoader = preload("res://scripts/events/event_content.gd")
const EventRules = preload("res://scripts/events/event_rules.gd")
const HarvestRules = preload("res://scripts/world/harvest_rules.gd")
const EncounterRules = preload("res://scripts/world/encounter_rules.gd")
const CultivationContentLoader = preload("res://scripts/progression/cultivation_content.gd")
const CultivationRules = preload("res://scripts/progression/cultivation_rules.gd")
const STEP_DISTANCE := 14.0
const QUEST_ID: StringName = &"qinghe_road_toll"
const BANDIT_QUEST_OUTCOME: StringName = &"defeated_bandit"

@onready var _map_container: Node2D = $MapContainer
@onready var _hud: Control = $CanvasLayer/HUD
@onready var _status_label: Label = $CanvasLayer/HUD/Panel/Status
@onready var _message_label: Label = $CanvasLayer/HUD/Panel/Message
@onready var _prompt_label: Label = $CanvasLayer/HUD/Panel/Prompt
@onready var _hint_label: Label = $CanvasLayer/HUD/Panel/TrainingHint
@onready var _pause_panel: PausePanel = $CanvasLayer/PausePanel
@onready var _status_panel: StatusInventoryPanel = $CanvasLayer/StatusInventoryPanel
@onready var _training_panel: TrainingPanel = $CanvasLayer/TrainingPanel
@onready var _dialogue_panel: DialoguePanel = $CanvasLayer/DialoguePanel
@onready var _shop_panel: ShopPanel = $CanvasLayer/ShopPanel
@onready var _crafting_panel: CraftingPanel = $CanvasLayer/CraftingPanel
@onready var _camera: CameraRig = $Camera
@onready var _ink: ScreenTransition = $TransitionLayer/Ink
@onready var _banner: QuestBanner = $CanvasLayer/QuestBanner
@onready var _hp_bar: ProgressBar = $CanvasLayer/HUD/Panel/HPBar
@onready var _qi_bar: ProgressBar = $CanvasLayer/HUD/Panel/QiBar
@onready var _hp_text: Label = $CanvasLayer/HUD/Panel/HPText
@onready var _qi_text: Label = $CanvasLayer/HUD/Panel/QiText
@onready var _silver_value: Label = $CanvasLayer/HUD/Panel/SilverValue
@onready var _insight_value: Label = $CanvasLayer/HUD/Panel/InsightValue
@onready var _silver_icon: TextureRect = $CanvasLayer/HUD/Panel/SilverIcon
@onready var _insight_icon: TextureRect = $CanvasLayer/HUD/Panel/InsightIcon
@onready var _quest_badge: TextureRect = $CanvasLayer/HUD/Panel/QuestBadge
@onready var _portrait: TextureRect = $CanvasLayer/HUD/Panel/Portrait

var current_map: WorldMap
var player: MurimPlayer
var character_state: CharacterState
var current_save_slot: SaveSlot
var timeline_state: TimelineState
var legacy_state: LegacyState
var save_slot_path: String = SaveSlotStorage.DEFAULT_PATH
var _battle_screen
var _hint_tween: Tween
var _vitals_tween: Tween
var _map_transitioning: bool = false
var _battle_pending: bool = false
var _character_definition: Dictionary = {}
var _event_definitions: Array = []
var _breakthrough_definition: Dictionary = {}
var _quest_definition: Dictionary = {}
var _dialogue_definition: Dictionary = {}
var _dialogue_node: StringName = &""
var _defeated_encounters: Dictionary = {}
var _encounter_rng := RandomNumberGenerator.new()
var _encounter_grace: Dictionary = {}
var _encounter_zone_id: String = ""
var _last_step_pos := Vector2.ZERO
var _step_distance: float = 0.0
var _pending_defeat_recovery: bool = false

func _ready() -> void:
	_hud.theme = MurimTheme.build()
	_style_hud()
	_pause_panel.save_requested.connect(_on_save_pressed)
	_pause_panel.load_requested.connect(_on_load_pressed)
	_pause_panel.resume_requested.connect(_resume_game)
	_pause_panel.meditate_requested.connect(_on_meditate_pressed)
	_pause_panel.status_requested.connect(_on_status_pressed)
	_status_panel.closed.connect(_on_status_panel_closed)
	_status_panel.character_changed.connect(_update_vitals)
	_status_panel.time_action_resolved.connect(_on_status_time_action)
	_shop_panel.closed.connect(_on_shop_closed)
	_shop_panel.character_changed.connect(_on_shop_character_changed)
	_crafting_panel.closed.connect(_on_crafting_closed)
	_crafting_panel.character_changed.connect(_update_vitals)
	_crafting_panel.time_action_resolved.connect(_on_crafting_time_action)
	_dialogue_panel.option_chosen.connect(_on_dialogue_option_chosen)
	_dialogue_panel.closed.connect(_on_dialogue_closed)
	_training_panel.closed.connect(_on_training_closed)
	_training_panel.action_resolved.connect(_on_training_action_resolved)
	_character_definition = BattleContentLoader.load_character_definition(&"young_disciple")
	if _character_definition.is_empty():
		return
	character_state = CharacterStateModel.from_definition(_character_definition)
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
	legacy_state = LegacyStateModel.empty()
	_event_definitions = EventContentLoader.load_all()
	change_map(&"village", &"entry")

func _process(_delta: float) -> void:
	_update_prompt()
	_update_encounters()

## One bottom prompt line: what E will do at the nearest activatable target,
## or the exploration controls when nothing is in reach.
func _update_prompt() -> void:
	var text := "WASD · Move  ·  Shift · Run  ·  Esc · Menu"
	if player != null and current_map != null:
		for target in current_map.interactables():
			if target is MurimInteractable and target.walk_in:
				continue
			if target.can_activate(player):
				var context := String(target.prompt)
				text = context if not context.is_empty() else "E · Interact"
				break
	if _prompt_label.text != text:
		_prompt_label.text = text

func _unhandled_input(event: InputEvent) -> void:
	# Screen transitions and the pending battle handoff own the input focus.
	if (_ink != null and _ink.is_busy()) or _battle_pending or _map_transitioning:
		return
	if event.is_action_pressed("menu"):
		if _battle_screen != null or _dialogue_panel.visible or _training_panel.visible \
				or _status_panel.visible or _shop_panel.visible or _crafting_panel.visible:
			return
		if _pause_panel.visible:
			_resume_game()
		else:
			_pause_game()
		get_viewport().set_input_as_handled()
		return
	if _battle_screen == null and not _dialogue_panel.visible \
	and not _training_panel.visible and not _pause_panel.visible \
	and not _status_panel.visible and not _shop_panel.visible \
	and not _crafting_panel.visible and event.is_action_pressed("interact"):
		try_interact()

## Esc or Start opens the pause menu; it owns Save and Load.
func _pause_game() -> void:
	_pause_panel.open()
	if player != null:
		player.set_physics_process(false)
	Sfx.play("click", -14.0)

func _resume_game() -> void:
	_pause_panel.close()
	if player != null:
		player.set_physics_process(true)
	Sfx.play("click", -14.0)

func _on_meditate_pressed() -> void:
	_resume_game()
	if character_state == null or timeline_state == null:
		return
	var method := CultivationContentLoader.load_method(character_state.active_method_id)
	if method.is_empty():
		_show_message("There is no active cultivation method.")
		return
	var result: Dictionary = CultivationRules.meditate(character_state, method)
	if not result.get("success", false):
		Sfx.play("click", -14.0)
		_show_message(String(result["message"]))
		return
	_update_vitals()
	if player != null:
		player.set_physics_process(false)
	var resume := func(_combined: String) -> void:
		_update_vitals()
		_refresh_time_display()
		if player != null and _battle_screen == null and not _dialogue_panel.visible:
			player.set_physics_process(true)
	_play_time_action("Meditate", int(result["days"]), String(result["message"]),
		"息", Color("#8bb6d6"), "res://assets/portraits/player.png", "Cultivation",
		resume, Callable(), Callable())

func _on_status_pressed() -> void:
	if character_state == null:
		return
	Sfx.play("click", -14.0)
	_pause_panel.close()
	_hud.hide()
	if current_map != null:
		current_map.set_actor_life_paused(true)
	if player != null:
		player.set_physics_process(false)
	_status_panel.open(character_state, timeline_state, legacy_state)

func _on_status_panel_closed() -> void:
	if current_map != null:
		current_map.set_actor_life_paused(false)
	_update_vitals()
	_hud.show()
	if player != null and _battle_screen == null:
		player.set_physics_process(true)

## Advances the calendar and resolves the first due authored event.
func advance_time(days: int = 1) -> Dictionary:
	if timeline_state == null or character_state == null or legacy_state == null:
		return {}
	if days <= 0:
		return {}
	timeline_state.advance_days(days)
	var event_definition: Dictionary = EventRules.available_event(
		_event_definitions, timeline_state, legacy_state
	)
	if event_definition.is_empty():
		_refresh_time_display()
		_refresh_harvest_nodes()
		return {
			"success": true,
			"message": "",
			"title": "",
			"event_id": &"",
			"regressed": false,
			"character": character_state,
			"timeline": timeline_state,
			"legacy": legacy_state,
		}
	var result: Dictionary = EventRules.resolve(
		event_definition,
		character_state,
		timeline_state,
		legacy_state,
		_character_definition
	)
	if not result["success"]:
		push_error("Event '%s' failed: %s" % [event_definition.get("id", ""), result["message"]])
		_refresh_time_display()
		return result
	var regressed: bool = result["regressed"]
	character_state = result["character"]
	timeline_state = result["timeline"]
	legacy_state = result["legacy"]
	if regressed:
		_reinstall_world_after_regression()
	else:
		_refresh_time_display()
		_refresh_harvest_nodes()
	_show_message(result["message"])
	_banner.announce(result["title"])
	return result

func _reinstall_world_after_regression() -> void:
	_pause_panel.close()
	_close_all_panels_for_regression()
	_defeated_encounters.clear()
	_encounter_grace.clear()
	_encounter_zone_id = ""
	_step_distance = 0.0
	if not _map_transitioning:
		var next_map := _prepare_map(&"village", &"entry")
		if next_map != null:
			_install_map(next_map, &"village", &"entry")
	if player != null:
		player.set_physics_process(true)
	_refresh_time_display()

func _refresh_time_display() -> void:
	if _status_label == null or timeline_state == null or legacy_state == null:
		return
	var place := "Qinghe County — Village"
	if current_map != null:
		match current_map.map_id:
			&"inn":
				place = "Qinghe County — Inn"
			&"qinghe_wilds":
				place = "Qinghe Wilds"
			_:
				place = "Qinghe County — Village"
	_status_label.text = "%s · %s · Life %d" % [
		place, timeline_state.date_text(), legacy_state.life_count,
	]

## The music of the map the player stands on.
func play_map_theme() -> void:
	if current_map == null:
		Music.play("village")
		return
	match current_map.map_id:
		&"inn":
			Music.play("inn")
		&"qinghe_wilds":
			Music.play("wilds")
		_:
			Music.play("village")

func _prepare_map(map_id: StringName, spawn_id: StringName) -> WorldMap:
	var scenes: Dictionary = {
		&"village": WorldMapScene,
		&"qinghe_wilds": WildsScene,
		&"inn": InnScene,
	}
	if not scenes.has(map_id):
		push_error("Cannot transition to unknown map '%s'." % map_id)
		return null
	var next_map: WorldMap = scenes[map_id].instantiate()
	next_map.configure()
	if not next_map.has_spawn(spawn_id):
		push_error("Cannot transition to '%s': spawn '%s' is missing." % [map_id, spawn_id])
		next_map.free()
		return null
	return next_map

func change_map(map_id: StringName, spawn_id: StringName) -> bool:
	if _map_transitioning:
		return false
	var next_map := _prepare_map(map_id, spawn_id)
	if next_map == null:
		return false
	if current_map == null:
		# First map at boot: no wipe from an empty screen.
		_install_map(next_map, map_id, spawn_id)
		return true
	_map_transitioning = true
	current_map.process_mode = Node.PROCESS_MODE_DISABLED
	if player != null:
		player.set_physics_process(false)
	# The map swaps under full ink, then the new scene is revealed. Headless
	# runs call the callback at once, so tests stay synchronous.
	_ink.wipe(func() -> void:
		_map_transitioning = false
		_install_map(next_map, map_id, spawn_id))
	return true

func _install_map(next_map: WorldMap, map_id: StringName, spawn_id: StringName) -> void:
	if not is_inside_tree():
		next_map.free()
		return
	if current_map != null:
		_map_container.remove_child(current_map)
		current_map.queue_free()
	current_map = next_map
	_map_container.add_child(current_map)
	current_map.interaction_requested.connect(_on_interaction_requested)
	current_map.enemy_contact.connect(_on_enemy_contact)
	current_map.shop_requested.connect(_on_shop_requested)
	current_map.station_requested.connect(_on_station_requested)
	current_map.harvest_requested.connect(_on_harvest_requested)
	_apply_defeated_encounters()
	_apply_quest_state()
	_update_quest_hint()

	player = PlayerScene.instantiate()
	player.position = current_map.get_spawn(spawn_id)
	current_map.add_child(player)
	current_map.set_player(player)
	_last_step_pos = player.position
	_step_distance = 0.0
	_encounter_zone_id = ""
	_encounter_rng.seed = 20261216
	current_map.refresh_harvest_nodes(character_state, _current_day())
	_camera.configure(player, current_map.world_rect)
	var framing: Array = current_map.definition.get("camera_offset", [0, 0])
	_camera.set_base_offset(Vector2(float(framing[0]), float(framing[1])))
	var foreground := get_node_or_null("Foreground") as CanvasLayer
	if foreground != null:
		foreground.visible = false
	var grade := get_node_or_null("Atmosphere/Grade") as SceneGrade
	if grade != null:
		grade.apply(String(map_id))
	_refresh_time_display()
	_message_label.text = ""
	_update_vitals()
	play_map_theme()
	_update_prompt()

func begin_battle(encounter_id: StringName) -> bool:
	if _battle_screen != null or _battle_pending:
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
	_battle_pending = true
	if player != null:
		player.set_physics_process(false)
	# Battle Swirl carries the overworld into the encounter.
	_ink.battle_swirl(func() -> void:
		_battle_pending = false
		_open_battle(encounter_id, content), 0.32)
	return true

func _open_battle(encounter_id: StringName, content: Dictionary) -> void:
	if not is_inside_tree():
		return
	_battle_screen = BattleScene.instantiate() as BattleScreen
	_battle_screen.encounter_id = encounter_id
	_battle_screen.encounter_data = content
	_battle_screen.completed.connect(_on_battle_completed)
	_battle_screen.closed.connect(_on_battle_closed)
	_map_container.hide()
	_hud.hide()
	var grade := get_node_or_null("Atmosphere/Grade") as SceneGrade
	if grade != null:
		grade.apply("battle")
	var foreground := get_node_or_null("Foreground") as CanvasLayer
	if foreground != null:
		foreground.hide()
	_pause_panel.set_commands_enabled(false)
	player.set_physics_process(false)
	Music.play("battle")
	var battle_layer := get_node_or_null("BattleLayer") as CanvasLayer
	if battle_layer != null:
		battle_layer.add_child(_battle_screen)
	else:
		add_child(_battle_screen)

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
	if _map_transitioning or _battle_pending or _battle_screen != null:
		return
	if _shop_panel.visible or _crafting_panel.visible or _status_panel.visible:
		return
	Sfx.play("click", -16.0)
	_message_label.text = message
	if not dialogue_id.is_empty():
		open_dialogue(dialogue_id)
	elif not encounter_id.is_empty():
		begin_battle(encounter_id)
	elif not destination_map.is_empty():
		change_map(destination_map, destination_spawn)

## The roaming enemy touched the player. Hold the player, flash the beat, then
## hand over to the dialogue (or straight to the battle when there is none).
func _on_enemy_contact(enemy: RoamingEnemy) -> void:
	if _battle_screen != null or _dialogue_panel.visible or _training_panel.visible \
			or _status_panel.visible or _shop_panel.visible or _crafting_panel.visible \
			or _pause_panel.visible or _battle_pending \
			or (_ink != null and _ink.is_busy()):
		return
	if enemy == null or not is_instance_valid(enemy) or not enemy.available:
		return
	_message_label.text = enemy.message
	Sfx.play("whoosh", -14.0)
	Fx.sheet(_map_container, "res://assets/fx/sparkle.png", 4,
		_map_container.to_local(enemy.global_position) + Vector2(0.0, -44.0), 14.0, 1.2, "")
	_ink.pulse(Color("#b23a34"))
	if player != null:
		player.hurt(enemy.global_position)
		player.set_physics_process(false)
	_camera.focus_on(enemy.global_position + Vector2(0.0, -12.0))
	await get_tree().create_timer(0.28).timeout
	if not is_inside_tree() or _battle_screen != null:
		return
	var opened := false
	if not enemy.dialogue_id.is_empty():
		opened = open_dialogue(enemy.dialogue_id)
	elif not enemy.encounter_id.is_empty():
		opened = begin_battle(enemy.encounter_id)
	if not opened:
		player.set_physics_process(true)
		_camera.release_focus()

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
	_hud.hide()
	if current_map != null:
		current_map.set_actor_life_paused(true)
	if player != null:
		player.set_physics_process(false)
		_camera.focus_on(player.global_position + Vector2(0.0, -14.0))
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
	var quest_before := QuestRules.quest_state(timeline_state, QUEST_ID)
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
	_apply_quest_state()
	_update_quest_hint()
	_announce_quest(quest_before)
	var encounter_id: StringName = result["encounter_id"]
	if not encounter_id.is_empty():
		_close_dialogue()
		begin_battle(encounter_id)
		return
	if result["open_training"]:
		_close_dialogue()
		if current_map != null:
			current_map.set_actor_life_paused(true)
		_training_panel.open(character_state, _breakthrough_definition, timeline_state)
		_hud.hide()
		if player != null:
			player.set_physics_process(false)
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
		"legacy": legacy_state,
		"quest_definitions": {String(QUEST_ID): _quest_definition},
	}

func _close_dialogue() -> void:
	_dialogue_definition = {}
	_dialogue_node = &""
	if current_map != null:
		current_map.set_actor_life_paused(false)
	_dialogue_panel.close()
	_camera.release_focus()
	if _battle_screen == null and not _training_panel.visible:
		_hud.show()
	if player != null and _battle_screen == null:
		player.set_physics_process(true)

func _on_dialogue_closed() -> void:
	_dialogue_definition = {}
	_dialogue_node = &""
	if current_map != null:
		current_map.set_actor_life_paused(false)
	_camera.release_focus()
	if _battle_screen == null and not _training_panel.visible:
		_hud.show()
	if player != null and _battle_screen == null:
		player.set_physics_process(true)

func _on_training_closed() -> void:
	if current_map != null:
		current_map.set_actor_life_paused(false)
	_update_vitals()
	_hud.show()
	if player != null and _battle_screen == null:
		player.set_physics_process(true)

## A successful instructor action passes time under a Stinger card. The time
## advance resolves due events at full cover; a regression closes the lesson
## and returns the player to the rebuilt village.
func _on_training_action_resolved(action_id: StringName, days: int, message: String) -> void:
	var info := _training_action_info(action_id)
	_training_panel.set_busy(true)
	var refresh := func(combined: String) -> void:
		_training_panel.update_character(character_state, timeline_state)
		_training_panel.set_result_message(combined)
	var finish := func() -> void:
		if _training_panel != null and is_instance_valid(_training_panel):
			_training_panel.set_busy(false)
	var close_panel := func() -> void:
		_training_panel.close_now()
	_play_time_action(String(info["title"]), days, message, String(info["glyph"]),
		info["accent"], "res://assets/portraits/seo.png", "Instructor Seo", refresh, finish, close_panel)

## One shared time-passing card for training, cultivation actions, meditation and
## crafting. The time advance resolves due events under full cover; regression
## closes the active panel and returns to the rebuilt village.
func _play_time_action(
	title: String,
	days: int,
	message: String,
	glyph: String,
	accent: Color,
	portrait: String,
	actor_label: String,
	refresh: Callable,
	finish: Callable,
	close_panel: Callable
) -> void:
	var day_word := "day" if days == 1 else "days"
	var done := func() -> void:
		if finish.is_valid():
			finish.call()
	var mid := func() -> Dictionary:
		var advance_result: Dictionary = advance_time(days)
		var date_text := timeline_state.date_text() if timeline_state != null else ""
		var event_title := String(advance_result.get("title", ""))
		var event_message := String(advance_result.get("message", ""))
		if bool(advance_result.get("regressed", false)):
			var life := legacy_state.life_count if legacy_state != null else 1
			if close_panel.is_valid():
				close_panel.call()
			return {
				"title": event_title if not event_title.is_empty() else title,
				"subtitle": "Life %d · %s" % [life, date_text],
			}
		var combined := message
		combined += " %d %s%s." % [days, day_word, " passes" if days == 1 else " pass"]
		if not event_message.is_empty():
			combined += " " + event_message
		if refresh.is_valid():
			refresh.call(combined)
		return {
			"title": event_title if not event_title.is_empty() else title,
			"subtitle": "%s · +%d %s" % [date_text, days, day_word],
		}
	_ink.stinger(title, "%s · +%d %s" % [actor_label, days, day_word], mid, done, {
		"glyph": glyph,
		"portrait": portrait,
		"accent": accent,
	})

func _current_day() -> int:
	if timeline_state == null:
		return 0
	return TimelineState.total_days(timeline_state.date)

func _close_all_panels_for_regression() -> void:
	if _dialogue_panel.visible:
		_dialogue_panel.close()
	if _training_panel.visible:
		_training_panel.close_now()
	if _status_panel.visible:
		_status_panel.close_now()
	if _shop_panel.visible:
		_shop_panel.close_now()
	if _crafting_panel.visible:
		_crafting_panel.close_now()
	if _hud != null:
		_hud.show()

func _on_shop_requested(shop_id: StringName) -> void:
	if current_map == null or character_state == null or timeline_state == null:
		return
	if _battle_screen != null or _ink.is_busy() or _map_transitioning:
		return
	Sfx.play("click", -14.0)
	_pause_panel.close()
	_hud.hide()
	current_map.set_actor_life_paused(true)
	if player != null:
		player.set_physics_process(false)
	_shop_panel.open(character_state, timeline_state, shop_id)

func _on_shop_closed() -> void:
	if current_map != null:
		current_map.set_actor_life_paused(false)
	_update_vitals()
	_hud.show()
	if player != null and _battle_screen == null and not _dialogue_panel.visible:
		player.set_physics_process(true)

func _on_shop_character_changed() -> void:
	_update_vitals()

func _on_station_requested(station_id: StringName, kind: String) -> void:
	if current_map == null or character_state == null or timeline_state == null:
		return
	if _battle_screen != null or _ink.is_busy() or _map_transitioning:
		return
	Sfx.play("click", -14.0)
	_pause_panel.close()
	_hud.hide()
	current_map.set_actor_life_paused(true)
	if player != null:
		player.set_physics_process(false)
	_crafting_panel.open(character_state, timeline_state, station_id, kind)

func _on_crafting_closed() -> void:
	if current_map != null:
		current_map.set_actor_life_paused(false)
	_update_vitals()
	_refresh_time_display()
	_hud.show()
	if player != null and _battle_screen == null and not _dialogue_panel.visible:
		player.set_physics_process(true)

func _on_crafting_time_action(title: String, days: int, message: String, glyph: String, accent: Color) -> void:
	var refresh := func(combined: String) -> void:
		_crafting_panel.set_result_message(combined)
		_update_vitals()
		_refresh_time_display()
	var finish := func() -> void:
		_crafting_panel.finish_time_action()
	var close_panel := func() -> void:
		_crafting_panel.close_now()
	_play_time_action(title, days, message, glyph, accent, "res://assets/portraits/player.png",
		"Crafting" if title != "Forge" else "Forge", refresh, finish, close_panel)

func _on_status_time_action(title: String, days: int, message: String, glyph: String, accent: Color) -> void:
	var refresh := func(combined: String) -> void:
		_status_panel.set_result_message(combined)
		_update_vitals()
		_refresh_time_display()
	var finish := func() -> void:
		_status_panel.finish_time_action()
	var close_panel := func() -> void:
		_status_panel.close_now()
	_play_time_action(title, days, message, glyph, accent, "res://assets/portraits/player.png",
		"Cultivation", refresh, finish, close_panel)

func _on_harvest_requested(node_id: StringName) -> void:
	if current_map == null or character_state == null or timeline_state == null:
		return
	var node: Dictionary = {}
	for entry in current_map.definition.get("harvest_nodes", []):
		if String(entry.get("id", "")) == String(node_id):
			node = entry
			break
	if node.is_empty():
		return
	var result: Dictionary = HarvestRules.harvest(character_state, node, _current_day())
	if not result.get("success", false):
		Sfx.play("click", -14.0)
		_show_message(String(result["message"]))
		return
	Sfx.play("chime", -14.0)
	_show_message(String(result["message"]))
	var spot := current_map.get_node_or_null(String(node_id)) as Node2D
	if spot != null:
		Fx.sheet(_map_container, "res://assets/fx/sparkle.png", 4,
			_map_container.to_local(spot.global_position) + Vector2(0.0, -10.0), 16.0, 1.1, "")
	current_map.refresh_harvest_nodes(character_state, _current_day())
	_update_vitals()

func _update_encounters() -> void:
	if current_map == null or player == null or character_state == null:
		return
	if _battle_screen != null or _battle_pending or _map_transitioning:
		return
	if _ink != null and _ink.is_busy():
		return
	if not player.is_physics_processing():
		return
	if _dialogue_panel.visible or _training_panel.visible or _status_panel.visible \
			or _shop_panel.visible or _crafting_panel.visible or _pause_panel.visible:
		return
	var moved := player.global_position.distance_to(_last_step_pos)
	_last_step_pos = player.global_position
	if moved > 64.0:
		moved = 0.0
	_step_distance += moved
	if _step_distance < STEP_DISTANCE:
		return
	_step_distance = 0.0
	var zone: Dictionary = EncounterRules.zone_at(current_map.definition, player.global_position)
	if zone.is_empty():
		_encounter_zone_id = ""
		return
	var zone_id := String(zone.get("id", ""))
	if zone_id != _encounter_zone_id:
		_encounter_zone_id = zone_id
		_encounter_grace[zone_id] = int(zone.get("grace_steps", 0))
		return
	var grace := int(_encounter_grace.get(zone_id, 0))
	if grace > 0:
		_encounter_grace[zone_id] = grace - 1
		return
	var encounter_id: StringName = EncounterRules.roll(zone, _encounter_rng)
	if encounter_id.is_empty():
		return
	_encounter_grace[zone_id] = int(zone.get("grace_steps", 0))
	begin_battle(encounter_id)

func _training_action_info(action_id: StringName) -> Dictionary:
	match action_id:
		&"study":
			return {"title": "Study", "glyph": "武", "accent": Color("#d9a33c")}
		&"practice":
			return {"title": "Practice", "glyph": "武", "accent": Color("#6e9c72")}
		&"focused_practice":
			return {"title": "Insight Practice", "glyph": "武", "accent": Color("#8bb6d6")}
		&"breakthrough":
			return {"title": "Breakthrough", "glyph": "破", "accent": Color("#d05248")}
	return {"title": String(action_id).capitalize(), "glyph": "武", "accent": Color("#d9a33c")}

func _refresh_harvest_nodes() -> void:
	if current_map != null and character_state != null:
		current_map.refresh_harvest_nodes(character_state, _current_day())

func _on_battle_completed(result: Dictionary) -> void:
	var quest_before := QuestRules.quest_state(timeline_state, QUEST_ID)
	_consume_battle_items(result)
	if result["outcome"] == &"victory":
		character_state.current_hp = result["current_hp"]
		character_state.current_qi = result["current_qi"]
		_pending_defeat_recovery = false
	else:
		# Keep the defeat result at 0 HP; the overworld restores HP and Qi
		# when the result screen closes, with a clear recovery message.
		_pending_defeat_recovery = true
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
				if interactable is RoamingEnemy:
					interactable.stop()
		var victory := "Victory! +%d silver, +%d insight." % [
			result["silver"],
			result["training_insight"],
		]
		var glean_message := _apply_gleaned_technique(result)
		if not glean_message.is_empty():
			victory += " " + glean_message
		var quest_result: Dictionary = QuestRules.record_objective(
			timeline_state,
			_quest_definition,
			BANDIT_QUEST_OUTCOME,
			character_state
		)
		if quest_result["success"]:
			victory += " Quest settled."
		_show_message(victory)
		_apply_quest_state()
		_update_quest_hint()
		_announce_quest(quest_before)
	_update_vitals()

## A victorious battle can glean partial understanding of an enemy technique.
## Execution stays locked until the disciple studies or unlocks it normally.
func _apply_gleaned_technique(result: Dictionary) -> String:
	var gleaned := String(result.get("gleaned_technique_id", ""))
	if gleaned.is_empty() or character_state == null:
		return ""
	var progress: Dictionary = character_state.known_techniques.get(gleaned, {})
	if progress.is_empty():
		character_state.known_techniques[gleaned] = {
			"comprehension": 25,
			"mastery": 0,
			"execution_unlocked": false,
		}
	else:
		progress["comprehension"] = mini(100, int(progress.get("comprehension", 0)) + 25)
		character_state.known_techniques[gleaned] = progress
	return "Gleaned %s (+25 comprehension)." % gleaned.replace("_", " ").capitalize()

func _consume_battle_items(result: Dictionary) -> void:
	var uses_by_id: Dictionary = result.get("item_uses_by_id", {})
	if uses_by_id.is_empty():
		uses_by_id = {String(result["item_id"]): int(result["item_uses"])}
	for item_id in uses_by_id:
		var item_uses := int(uses_by_id[item_id])
		if item_uses == 0:
			continue
		var available_quantity: int = character_state.inventory.get(item_id, 0)
		if item_uses > available_quantity:
			push_error("Battle consumed more '%s' items than the character owned." % item_id)
			continue
		var remaining_quantity: int = available_quantity - item_uses
		if remaining_quantity == 0:
			character_state.inventory.erase(item_id)
		else:
			character_state.inventory[item_id] = remaining_quantity

func _on_battle_closed() -> void:
	# Iris Out returns the battle field to the overworld.
	_ink.iris(_close_battle, Vector2(0.5, 0.52), 0.3)

func _close_battle() -> void:
	if not is_inside_tree():
		return
	if _battle_screen != null:
		_battle_screen.visible = false
		_battle_screen.queue_free()
		_battle_screen = null
	var recovered := _pending_defeat_recovery
	if recovered:
		character_state.current_hp = character_state.combat_stats["max_hp"]
		character_state.current_qi = character_state.combat_stats["max_qi"]
		_pending_defeat_recovery = false
	_update_vitals()
	_map_container.show()
	_hud.show()
	if recovered:
		_show_message("Recovered at Qinghe; HP and Qi restored.")
	var grade := get_node_or_null("Atmosphere/Grade") as SceneGrade
	if grade != null and current_map != null:
		grade.apply(String(current_map.map_id))
	var foreground := get_node_or_null("Foreground") as CanvasLayer
	if foreground != null:
		foreground.visible = false
	_pause_panel.set_commands_enabled(true)
	_encounter_zone_id = ""
	_encounter_grace.clear()
	_step_distance = 0.0
	if player != null:
		player.set_physics_process(true)
		_last_step_pos = player.global_position
	play_map_theme()

## The HUD has one message lane: a new message takes the quest hint's row
## until it has been read, so the two lines never print on top of each other.
func _show_message(text: String) -> void:
	_message_label.text = text
	_hint_label.visible = false
	if _hint_tween != null and _hint_tween.is_valid():
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_interval(3.5)
	_hint_tween.tween_callback(func() -> void: _hint_label.visible = true)

func _on_save_pressed() -> void:
	Sfx.play("click", -12.0)
	if character_state == null or current_save_slot == null:
		_message_label.text = "There is no current character to save."
		return
	current_save_slot.current_character = character_state.to_save_record()
	current_save_slot.current_timeline = timeline_state.to_save_record()
	current_save_slot.persistent_legacy = legacy_state.to_save_record()
	var result: Dictionary = SaveSlotStorage.save_slot(current_save_slot, save_slot_path)
	_show_message(result["message"])
	_update_vitals()
	_ink.flash(Color("#f2b45c"))
	Sfx.play("chime", -14.0)

func _on_load_pressed() -> void:
	Sfx.play("click", -12.0)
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
	var loaded_legacy := LegacyStateModel.from_record(loaded_slot.persistent_legacy)
	if loaded_legacy == null:
		_message_label.text = "The saved legacy could not be restored."
		return
	character_state = loaded_character
	timeline_state = loaded_timeline
	legacy_state = loaded_legacy
	current_save_slot = loaded_slot
	_training_panel.update_character(character_state)
	_apply_quest_state()
	_update_quest_hint()
	_update_vitals()
	_refresh_time_display()
	_refresh_harvest_nodes()
	_ink.flash(Color("#f2b45c"))
	_message_label.text = result["message"]

func _apply_quest_state() -> void:
	if current_map == null or timeline_state == null:
		return
	if QuestRules.quest_state(timeline_state, QUEST_ID) == &"completed":
		current_map.hide_character(&"RoadsideBandit")

func _update_quest_hint() -> void:
	if timeline_state == null:
		return
	if current_map != null and current_map.map_id == &"inn":
		_hint_label.text = ""
		_quest_badge.visible = false
		return
	_quest_badge.visible = true
	var state := QuestRules.quest_state(timeline_state, QUEST_ID)
	if state == &"completed":
		if timeline_state.quest_outcome(QUEST_ID) == "defeated_bandit":
			_hint_label.text = "Clear the Road: settled by force."
		else:
			_hint_label.text = "Clear the Road: settled with silver."
	elif state == &"active":
		_hint_label.text = "Clear the Road: deal with the roadside bandit."
	else:
		_hint_label.text = "Talk to Instructor Seo about the road."
	_quest_badge.visible = not _hint_label.text.is_empty()

func _apply_defeated_encounters() -> void:
	for interactable in current_map.interactables():
		if _defeated_encounters.has(interactable.encounter_id):
			interactable.available = false
			if interactable is RoamingEnemy:
				interactable.stop()

func _style_hud() -> void:
	var serif := load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font
	if serif != null:
		_status_label.add_theme_font_override("font", serif)
		_status_label.add_theme_font_size_override("font_size", 16)
	var frame := StyleBoxTexture.new()
	frame.texture = load("res://assets/ui/bar_frame.png")
	frame.set_texture_margin_all(3)
	var hp := StyleBoxTexture.new()
	hp.texture = load("res://assets/ui/bar_hp.png")
	hp.set_texture_margin_all(3)
	var qi_style := StyleBoxTexture.new()
	qi_style.texture = load("res://assets/ui/bar_energy.png")
	qi_style.set_texture_margin_all(3)
	_hp_bar.add_theme_stylebox_override("background", frame)
	_hp_bar.add_theme_stylebox_override("fill", hp)
	_qi_bar.add_theme_stylebox_override("background", frame)
	_qi_bar.add_theme_stylebox_override("fill", qi_style)
	_portrait.texture = load("res://assets/portraits/player.png")
	_silver_icon.texture = load("res://assets/ui/icon_silver.png")
	_insight_icon.texture = load("res://assets/ui/icon_insight.png")
	_quest_badge.texture = load("res://assets/ui/quest_badge.png")

func _update_vitals() -> void:
	if character_state == null:
		return
	var max_hp: int = character_state.combat_stats["max_hp"]
	var max_qi: int = character_state.combat_stats["max_qi"]
	var hp: int = character_state.current_hp
	var qi: int = character_state.current_qi
	var silver := str(character_state.silver)
	var insight := str(character_state.training_insight)
	_hp_text.text = "HP  %d / %d" % [hp, max_hp]
	_qi_text.text = "Qi  %d / %d" % [qi, max_qi]
	if DisplayServer.get_name() == "headless":
		_hp_bar.max_value = max_hp
		_hp_bar.value = hp
		_qi_bar.max_value = max_qi
		_qi_bar.value = qi
		_silver_value.text = silver
		_insight_value.text = insight
		return
	if _vitals_tween != null and _vitals_tween.is_valid():
		_vitals_tween.kill()
	_hp_bar.max_value = max_hp
	_qi_bar.max_value = max_qi
	_vitals_tween = create_tween().set_parallel(true)
	_vitals_tween.tween_property(_hp_bar, "value", float(hp), 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_vitals_tween.tween_property(_qi_bar, "value", float(qi), 0.3) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _silver_value.text != silver:
		var first_silver := _silver_value.text.is_empty()
		_silver_value.text = silver
		if not first_silver:
			_pop_value(_silver_value)
	if _insight_value.text != insight:
		var first_insight := _insight_value.text.is_empty()
		_insight_value.text = insight
		if not first_insight:
			_pop_value(_insight_value)

func _pop_value(label: Label) -> void:
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(1.3, 1.3)
	var tween := label.create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _announce_quest(previous: StringName) -> void:
	if timeline_state == null:
		return
	var state := QuestRules.quest_state(timeline_state, QUEST_ID)
	if state == previous:
		return
	if state == &"active":
		_banner.announce("Quest accepted: Clear the Road")
	elif state == &"completed":
		_banner.announce("Quest settled: Clear the Road", Color("#d9a33c"))
