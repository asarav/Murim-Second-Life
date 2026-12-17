class_name BattleScreen
extends Control

const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const BattleStateModel = preload("res://scripts/combat/battle_state.gd")

## Techniques at or above this power get the full cut-in treatment.
const CUTIN_POWER := 6
const BRUSH_FONT := "res://assets/fonts/MaShanZheng-Subset.ttf"
const ACTOR_SCALE := Vector2(0.5, 0.5)
const SIDE_TILT := 0.08
const OVERHEAD_TILT := 0.86
const REST_TILT := 0.14
const TURN_STRIP_SIZE := Vector2(240.0, 32.0)
const TURN_STRIP_POSITION := Vector2(200.0, 122.0)
const TURN_STRIP_TILT := -2.0

signal completed(result: Dictionary)
signal closed

@export var encounter_id: StringName = &""
var encounter_data: Dictionary = {}

@onready var _player_status: Label = $Panel/Margin/Content/Combatants/PlayerCard/Rows/Header/PlayerStatus
@onready var _enemy_status: Label = $Panel/Margin/Content/Combatants/EnemyCard/Rows/Header/EnemyStatus
@onready var _enemy_note: Label = $Panel/Margin/Content/Combatants/EnemyCard/Rows/EnemyRow/EnemyNote
@onready var _player_hp_value: Label = $Panel/Margin/Content/Combatants/PlayerCard/Rows/Header/PlayerHpValue
@onready var _enemy_hp_value: Label = $Panel/Margin/Content/Combatants/EnemyCard/Rows/Header/EnemyHpValue
@onready var _player_qi_label: Label = \
	$Panel/Margin/Content/Combatants/PlayerCard/Rows/QiRow/PlayerQiLabel
@onready var _player_hp_bar: ProgressBar = $Panel/Margin/Content/Combatants/PlayerCard/Rows/PlayerHpBar
@onready var _enemy_hp_bar: ProgressBar = $Panel/Margin/Content/Combatants/EnemyCard/Rows/EnemyHpBar
@onready var _player_qi_bar: ProgressBar = \
	$Panel/Margin/Content/Combatants/PlayerCard/Rows/QiRow/PlayerQiBar
@onready var _player_status_row: HBoxContainer = \
	$Panel/Margin/Content/Combatants/PlayerCard/Rows/Header/StatusRow
@onready var _enemy_status_row: HBoxContainer = \
	$Panel/Margin/Content/Combatants/EnemyCard/Rows/Header/StatusRow
@onready var _battle_log: Label = $Panel/Margin/Content/BattleLog
@onready var _result_label: Label = $Panel/Margin/Content/Result
@onready var _attack_button: Button = $Panel/Margin/Content/Commands/Attack
@onready var _defend_button: Button = $Panel/Margin/Content/Commands/Defend
@onready var _technique_button: Button = $Panel/Margin/Content/Commands/Technique
@onready var _item_button: Button = $Panel/Margin/Content/Commands/Item
@onready var _return_button: Button = $Panel/Margin/Content/Return
@onready var _stage: BattleStage2D = $Stage
@onready var _player_pip: TextureRect = $Panel/Margin/Content/TurnOrder/PlayerPip
@onready var _enemy_pip: TextureRect = $Panel/Margin/Content/TurnOrder/EnemyPip

var state
var _completed_emitted: bool = false
var _victory_played: bool = false
var _player_sprite: AnimatedSprite2D
var _enemy_sprite: AnimatedSprite2D
var _enemy_sprite_id: String = "bandit"
var _pending_enemy_turn: bool = false
var _cutin: SkillCutin
var _player_home := BattleStage2D.PLAYER_HOME
var _enemy_home := BattleStage2D.ENEMY_HOME
var _stopping: bool = false
var _edge: ScreenTransition
var _overlay: ScreenTransition
var _clock: float = 0.0
var _intro_running: bool = false
var _action_running: bool = false
var _intro_card: Control
var _item_chooser: PanelContainer
var _intro_top: ColorRect
var _intro_bottom: ColorRect
var _intro_glyph: Label
var _intro_title: Label
var _intro_sub: Label
var _ui_material: CanvasItemMaterial


func _ready() -> void:
	theme = MurimTheme.build()
	_style_console()
	_style_bars()
	_player_pip.texture = load("res://assets/ui/pip_active.png")
	_enemy_pip.texture = load("res://assets/ui/pip.png")
	var content := encounter_data
	if content.is_empty():
		content = BattleContentLoader.load_encounter(encounter_id)
	if not content.is_empty():
		state = BattleStateModel.new(content)
		state.begin()
		_enemy_sprite_id = ActorGraphics.battle_sprite_for(String(state.enemy.get("id", "")))
	_build_stage()
	_unshade_interface()
	_attack_button.pressed.connect(_on_attack_pressed)
	_defend_button.pressed.connect(_on_defend_pressed)
	_technique_button.pressed.connect(_on_technique_pressed)
	_item_button.pressed.connect(_on_item_pressed)
	_return_button.pressed.connect(_on_return_pressed)
	_return_button.hide()
	_result_label.hide()
	if content.is_empty() or state == null:
		_disable_commands()
		return
	var title := $Panel/Margin/Content/Title as Label
	title.text = "%s Encounter" % String(state.enemy.get("name", "Battle"))
	_build_intro_card()
	_refresh()
	if not state.outcome.is_empty():
		_present_outcome()
	elif intro_available():
		_play_intro()
	_emit_completion_if_finished()


## Active turn pip pulses; the idle pip stays still.
func _process(delta: float) -> void:
	_clock += delta
	var active: TextureRect = null
	if state != null and state.outcome.is_empty():
		active = _player_pip if state.active_actor == &"player" else _enemy_pip
	var beat := 1.0 + sin(_clock * 5.0) * 0.12
	for pip in [_player_pip, _enemy_pip]:
		var rect := pip as TextureRect
		rect.pivot_offset = rect.size * 0.5
		rect.scale = Vector2(beat, beat) if rect == active else Vector2.ONE


## True while the opening ambush card and camera sweep are playing.
func intro_running() -> bool:
	return _intro_running


## The command row answers to the keyboard, the gamepad and number keys.
func _input(event: InputEvent) -> void:
	_handle_menu_event(event)

func _unhandled_input(event: InputEvent) -> void:
	_handle_menu_event(event)

func _handle_menu_event(event: InputEvent) -> void:
	if _item_chooser != null and _item_chooser.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu"):
			get_viewport().set_input_as_handled()
			_close_item_chooser()
		return
	if _intro_running or _action_running or (_overlay != null and _overlay.is_busy()):
		return
	if event.is_action_pressed("ui_cancel") and _return_button.visible:
		get_viewport().set_input_as_handled()
		_return_button.pressed.emit()
		return
	if MenuNavigation.handle(self, _command_buttons(), event):
		get_viewport().set_input_as_handled()
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var index := int(event.physical_keycode) - KEY_1
	if index < 0 or index > 3:
		return
	var button: Button = [_attack_button, _defend_button, _technique_button,
		_item_button][index]
	if button == null or button.disabled:
		return
	get_viewport().set_input_as_handled()
	button.pressed.emit()


func choose_action(action: StringName, item_id: String = "") -> bool:
	if state == null or _intro_running or _action_running \
			or (_overlay != null and _overlay.is_busy()):
		return false
	_close_item_chooser()
	var before_player: int = state.player["hp"]
	var before_enemy: int = state.enemy["hp"]
	if DisplayServer.get_name() == "headless":
		if not state.take_player_action(action, item_id):
			return false
		_refresh()
		var player_damage: int = before_player - state.player["hp"]
		var enemy_damage: int = before_enemy - state.enemy["hp"]
		_play_action(action, player_damage, enemy_damage)
		if not state.outcome.is_empty():
			_defer_result()
		_emit_completion_if_finished()
		return true
	if not state.take_player_action_only(action, item_id):
		return false
	var self_damage: int = before_player - int(state.player["hp"])
	var enemy_damage: int = before_enemy - int(state.enemy["hp"])
	_pending_enemy_turn = state.outcome.is_empty() and state.active_actor == &"enemy"
	_action_running = true
	_set_commands_enabled(false)
	var immediate := action == &"defend" or action == &"item" \
		or (action == &"technique" and enemy_damage == 0)
	if immediate:
		_refresh()
	_play_action(action, self_damage, enemy_damage)
	if not state.outcome.is_empty():
		_defer_result()
		_emit_completion_if_finished()
	return true


func _finish_action() -> void:
	if state != null and state.outcome.is_empty():
		_refresh()
		_turn_handoff_banner()
	_action_running = false
	if state != null and state.outcome.is_empty():
		_report_turn()

## Compact turn strip on the handoff back to the player. It stays inside the
## upper-centre of the field and never takes control away. Headless skips it.
func _turn_handoff_banner() -> bool:
	if state == null or not state.outcome.is_empty():
		return false
	return _turn_strip("YOUR TURN", "Round %d" % state.round_number, Color("#6e9c72"))

## Partial-screen turn strip shared by the player handoff and the enemy turn.
## It slides and fades over the field, ignores the mouse and frees itself.
func _turn_strip(title: String, subtitle: String, tone: Color) -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var strip := _build_turn_strip(title, subtitle, tone)
	add_child(strip)
	var final_x := TURN_STRIP_POSITION.x
	var tween := create_tween().set_parallel(true)
	tween.tween_property(strip, "modulate:a", 1.0, 0.1)
	tween.tween_property(strip, "position:x", final_x, 0.16) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.chain().tween_interval(0.26)
	tween.chain().tween_property(strip, "modulate:a", 0.0, 0.16)
	tween.chain().tween_callback(strip.queue_free)
	return true

func _build_turn_strip(title: String, subtitle: String, tone: Color) -> Control:
	var strip := Control.new()
	strip.name = "TurnStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.position = TURN_STRIP_POSITION - Vector2(22.0, 0.0)
	strip.size = TURN_STRIP_SIZE
	strip.pivot_offset = TURN_STRIP_SIZE * 0.5
	strip.rotation = deg_to_rad(TURN_STRIP_TILT)
	strip.modulate.a = 0.0
	strip.z_index = 45
	var band := ColorRect.new()
	band.name = "Band"
	band.color = Color(0.045, 0.038, 0.052, 0.9)
	band.size = TURN_STRIP_SIZE
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(band)
	var rule := ColorRect.new()
	rule.name = "Rule"
	rule.color = tone
	rule.position = Vector2(0.0, TURN_STRIP_SIZE.y - 2.0)
	rule.size = Vector2(TURN_STRIP_SIZE.x, 2.0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(rule)
	var title_label := Label.new()
	title_label.name = "Title"
	title_label.text = title
	title_label.position = Vector2(12.0, 2.0)
	title_label.size = Vector2(132.0, 26.0)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.add_theme_font_override("font",
		load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font)
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", tone.lerp(Color("#fff4d8"), 0.55))
	title_label.add_theme_color_override("font_outline_color", Color("#1b110d"))
	title_label.add_theme_constant_override("outline_size", 4)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(title_label)
	var subtitle_label := Label.new()
	subtitle_label.name = "Subtitle"
	subtitle_label.text = subtitle
	subtitle_label.position = Vector2(128.0, 4.0)
	subtitle_label.size = Vector2(100.0, 22.0)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	subtitle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle_label.add_theme_font_size_override("font_size", 10)
	subtitle_label.add_theme_color_override("font_color", Color("#f3e6cb"))
	subtitle_label.add_theme_color_override("font_outline_color", Color("#1b110d"))
	subtitle_label.add_theme_constant_override("outline_size", 2)
	subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_child(subtitle_label)
	_unshade_tree(strip)
	return strip

func _ui_light_material() -> CanvasItemMaterial:
	if _ui_material == null:
		_ui_material = CanvasItemMaterial.new()
		_ui_material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _ui_material

func _unshade_tree(node: Node) -> void:
	# Keep custom shader materials (transitions, cut-ins); only clear default
	# drawing so the stage key light does not brighten interface art.
	if node is CanvasItem and (node as CanvasItem).material == null:
		(node as CanvasItem).material = _ui_light_material()
	for child in node.get_children():
		_unshade_tree(child)

func _unshade_interface() -> void:
	for child in get_children():
		if child == _stage:
			continue
		_unshade_tree(child)


func _style_console() -> void:
	var console := $Panel/Margin/Content/Console as Panel
	console.add_theme_stylebox_override("panel", MurimTheme.console_style())
	var paper := Color("#f3e6cb")
	for label in [$Panel/Margin/Content/Combatants/PlayerCard/Rows/Header/PlayerStatus,
			$Panel/Margin/Content/Combatants/EnemyCard/Rows/Header/EnemyStatus,
			$Panel/Margin/Content/Combatants/PlayerCard/Rows/Header/PlayerHpValue,
			$Panel/Margin/Content/Combatants/EnemyCard/Rows/Header/EnemyHpValue,
			$Panel/Margin/Content/Combatants/PlayerCard/Rows/QiRow/PlayerQiLabel]:
		(label as Label).add_theme_color_override("font_color", paper)
		(label as Label).add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	for label in [$Panel/Margin/Content/BattleLog, $Panel/Margin/Content/Result]:
		(label as Label).add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	var title := $Panel/Margin/Content/Title as Label
	title.add_theme_color_override("font_color", Color("#ffd68f"))
	var serif := load("res://assets/fonts/ZCOOLXiaoWei-Subset.ttf") as Font
	if serif != null:
		title.add_theme_font_override("font", serif)
		title.add_theme_font_size_override("font_size", 18)


func _style_bars() -> void:
	var frame := StyleBoxTexture.new()
	frame.texture = load("res://assets/ui/bar_frame.png")
	frame.set_texture_margin_all(3)
	var hp := StyleBoxTexture.new()
	hp.texture = load("res://assets/ui/bar_hp.png")
	hp.set_texture_margin_all(3)
	var qi_style := StyleBoxTexture.new()
	qi_style.texture = load("res://assets/ui/bar_energy.png")
	qi_style.set_texture_margin_all(3)
	for bar in [_player_hp_bar, _enemy_hp_bar]:
		(bar as ProgressBar).add_theme_stylebox_override("background", frame)
		(bar as ProgressBar).add_theme_stylebox_override("fill", hp)
	_player_qi_bar.add_theme_stylebox_override("background", frame)
	_player_qi_bar.add_theme_stylebox_override("fill", qi_style)


func _build_stage() -> void:
	_stage.build(_enemy_sprite_id)
	# Effects, numbers and focus use the stage's actor homes, so they land on
	# the drawn combatants instead of the retired 160/480 anchors.
	_player_home = _stage.home_of("player")
	_enemy_home = _stage.home_of(_enemy_sprite_id)
	_player_sprite = _stage.actor("player")
	_enemy_sprite = _stage.actor(_enemy_sprite_id)
	_edge = ScreenTransition.new()
	_edge.name = "EdgePulse"
	_edge.size = Vector2(640.0, 360.0)
	add_child(_edge)
	move_child(_edge, get_node("Panel").get_index())
	_cutin = SkillCutin.new()
	_cutin.name = "SkillCutin"
	_cutin.position = Vector2.ZERO
	_cutin.size = Vector2(640.0, 360.0)
	add_child(_cutin)
	# Below the command panel and the status labels.
	move_child(_cutin, get_node("Panel").get_index())
	# Full-screen transition layer above the command panel and intro card.
	_overlay = ScreenTransition.new()
	_overlay.name = "TransitionOverlay"
	_overlay.size = Vector2(640.0, 360.0)
	_overlay.z_index = 60
	add_child(_overlay)


## The ambush card: two ink bands slide in with the fighters' names and a big
## brush emblem between them, then clear for the fight.
func _build_intro_card() -> void:
	if _intro_card != null or state == null:
		return
	_intro_card = Control.new()
	_intro_card.name = "IntroCard"
	_intro_card.size = Vector2(640.0, 360.0)
	_intro_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_card.z_index = 20
	_intro_card.visible = false
	add_child(_intro_card)
	_intro_top = _intro_band()
	_intro_bottom = _intro_band()
	_intro_title = Label.new()
	_intro_title.name = "Title"
	_intro_title.text = String(state.enemy.get("name", "AMBUSH")).to_upper()
	_intro_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_title.position = Vector2(0.0, 13.0)
	_intro_title.size = Vector2(640.0, 30.0)
	_intro_title.add_theme_font_size_override("font_size", 20)
	_intro_title.add_theme_color_override("font_color", Color("#ffd68f"))
	_intro_title.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_intro_title.add_theme_constant_override("outline_size", 3)
	_intro_top.add_child(_intro_title)
	_intro_sub = Label.new()
	_intro_sub.name = "Subtitle"
	_intro_sub.text = "%s  vs  %s" % [state.player["name"], state.enemy["name"]]
	_intro_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_sub.position = Vector2(0.0, 17.0)
	_intro_sub.size = Vector2(640.0, 24.0)
	_intro_sub.add_theme_font_size_override("font_size", 13)
	_intro_sub.add_theme_color_override("font_color", Color("#f3e6cb"))
	_intro_sub.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_intro_sub.add_theme_constant_override("outline_size", 2)
	_intro_bottom.add_child(_intro_sub)
	_intro_glyph = Label.new()
	_intro_glyph.name = "Emblem"
	_intro_glyph.text = "武"
	_intro_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_intro_glyph.position = Vector2(0.0, 108.0)
	_intro_glyph.size = Vector2(640.0, 142.0)
	_intro_glyph.pivot_offset = Vector2(320.0, 71.0)
	_intro_glyph.add_theme_font_override("font", load(BRUSH_FONT) as Font)
	_intro_glyph.add_theme_font_size_override("font_size", 104)
	_intro_glyph.add_theme_color_override("font_color", Color("#f7ead1"))
	_intro_glyph.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_intro_glyph.add_theme_constant_override("outline_size", 10)
	_intro_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_card.add_child(_intro_glyph)
	_unshade_tree(_intro_card)


func _intro_band() -> ColorRect:
	var band := ColorRect.new()
	band.color = Color(0.06, 0.045, 0.05, 0.92)
	band.size = Vector2(640.0, 56.0)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_card.add_child(band)
	var edge := ColorRect.new()
	edge.color = Color(0.85, 0.64, 0.24, 0.9)
	edge.size = Vector2(640.0, 2.0)
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(edge)
	var lower := ColorRect.new()
	lower.color = edge.color
	lower.position = Vector2(0.0, 54.0)
	lower.size = Vector2(640.0, 2.0)
	lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(lower)
	return band


## True when the battle intro card and camera sweep should play. Headless runs
## (tests) skip it so the battle stays deterministic and instant.
func intro_available() -> bool:
	return DisplayServer.get_name() != "headless" and _stage != null and _intro_card != null


## Battle entry: the camera starts overhead and sweeps down to the side view,
## both fighters slide in from the wings, and the ambush card announces them.
func _play_intro() -> void:
	if not intro_available() or _intro_running:
		return
	_intro_running = true
	_set_commands_enabled(false)
	_battle_log.visible = false
	_result_label.hide()
	_intro_card.visible = true
	_intro_card.modulate.a = 1.0
	_intro_top.position = Vector2(0.0, -64.0)
	_intro_bottom.position = Vector2(0.0, 360.0)
	_intro_glyph.modulate.a = 0.0
	_intro_glyph.scale = Vector2(1.5, 1.5)
	_stage.start_intro()
	if _edge != null:
		_edge.flash(Color("#f2b45c"), 0.55, 0.4)
	if _player_sprite != null:
		_player_sprite.position = Vector2(_player_home.x - 120.0, _player_home.y)
		_player_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
		var pin := create_tween().set_parallel(true)
		pin.tween_property(_player_sprite, "position:x", _player_home.x, 0.8) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		pin.tween_property(_player_sprite, "modulate:a", 1.0, 0.3)
	if _enemy_sprite != null:
		_enemy_sprite.position = Vector2(_enemy_home.x + 120.0, _enemy_home.y)
		_enemy_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
		var ein := create_tween().set_parallel(true)
		ein.tween_property(_enemy_sprite, "position:x", _enemy_home.x, 0.8) \
			.set_delay(0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		ein.tween_property(_enemy_sprite, "modulate:a", 1.0, 0.3).set_delay(0.25)
	Sfx.play("whoosh", -12.0)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	var fx_root := _fx_parent()
	Fx.dust(fx_root, _player_home + Vector2(0.0, -4.0))
	Fx.dust(fx_root, _enemy_home + Vector2(0.0, -4.0))
	Sfx.play("hit", -20.0, 1.4)
	var slide := create_tween().set_parallel(true)
	slide.tween_property(_intro_top, "position:y", 50.0, 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_property(_intro_bottom, "position:y", 254.0, 0.28) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_property(_intro_glyph, "modulate:a", 1.0, 0.18)
	slide.tween_property(_intro_glyph, "scale", Vector2.ONE, 0.34) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.9).timeout
	if not is_inside_tree():
		return
	if _player_sprite != null:
		_player_sprite.play("windup")
		Sfx.play("whoosh", -14.0)
	await get_tree().create_timer(0.55).timeout
	if not is_inside_tree():
		return
	if _player_sprite != null:
		_player_sprite.play("idle")
	var out := create_tween()
	out.tween_property(_intro_card, "modulate:a", 0.0, 0.3)
	await out.finished
	if not is_inside_tree():
		return
	_intro_card.visible = false
	_stage.settle()
	_intro_running = false
	_battle_log.visible = true
	if state != null and state.outcome.is_empty():
		_refresh()
	else:
		_set_commands_enabled(false)


func _refresh() -> void:
	_player_status.text = String(state.player["name"])
	_player_hp_value.text = "HP %d/%d" % [state.player["hp"], state.player["max_hp"]]
	_player_hp_bar.max_value = state.player["max_hp"]
	_player_hp_bar.value = state.player["hp"]
	_player_qi_label.text = "Qi %d/%d" % [state.player["qi"], state.player["max_qi"]]
	_player_qi_bar.max_value = state.player["max_qi"]
	_player_qi_bar.value = state.player["qi"]
	_enemy_status.text = String(state.enemy["name"])
	_enemy_note.text = String(state.enemy.get("name", ""))
	_enemy_hp_value.text = "HP %d/%d" % [state.enemy["hp"], state.enemy["max_hp"]]
	_enemy_hp_bar.max_value = state.enemy["max_hp"]
	_enemy_hp_bar.value = state.enemy["hp"]
	_refresh_status_badges()
	var first_line: int = maxi(0, state.log.size() - 1)
	_battle_log.text = "\n".join(state.log.slice(first_line))
	var player_active: bool = state.active_actor == &"player" and state.outcome.is_empty()
	var dim := Color(1.0, 1.0, 1.0, 0.45) if not state.outcome.is_empty() else Color.WHITE
	_player_pip.modulate = dim
	_enemy_pip.modulate = dim
	_player_pip.texture = load("res://assets/ui/pip_active.png" if player_active
		else "res://assets/ui/pip.png")
	_enemy_pip.texture = load("res://assets/ui/pip_active.png" if not player_active
		else "res://assets/ui/pip.png")
	_attack_button.disabled = not state.outcome.is_empty() or state.active_actor != &"player"
	_defend_button.disabled = _attack_button.disabled
	_technique_button.disabled = _attack_button.disabled or not state.can_use_technique()
	_item_button.disabled = _attack_button.disabled or not state.has_usable_item()
	if not state.outcome.is_empty():
		var result: Dictionary = state.result()
		if state.outcome == &"victory":
			_result_label.text = "Victory! +%d silver, +%d training insight" % [
				result["silver"],
				result["training_insight"],
			]
		else:
			_result_label.text = "Defeat. Return to recover HP and Qi."
		_result_label.show()
		_return_button.show()
		MenuNavigation.ensure_focus(self, _command_buttons(), _return_button)
	else:
		MenuNavigation.ensure_focus(self, _command_buttons())


func _refresh_status_badges() -> void:
	if state == null:
		return
	_fill_status_row(_player_status_row, state.player.get("statuses", []))
	_fill_status_row(_enemy_status_row, state.enemy.get("statuses", []))

func _fill_status_row(row: HBoxContainer, active_statuses: Array) -> void:
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	for entry in active_statuses:
		if not entry is Dictionary:
			continue
		var status_id := String(entry.get("id", ""))
		var definition: Dictionary = state.status_definitions.get(status_id, {})
		if definition.is_empty():
			continue
		var badge := HBoxContainer.new()
		badge.name = "Status_%s" % status_id
		badge.add_theme_constant_override("separation", 1)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.tooltip_text = "%s: %s" % [definition["name"], definition["description"]]
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = load("res://assets/" + String(definition["icon"])) as Texture2D
		icon.custom_minimum_size = Vector2(16.0, 16.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(icon)
		var turns := Label.new()
		turns.name = "Turns"
		turns.text = str(int(entry.get("turns", 0)))
		turns.add_theme_font_size_override("font_size", 9)
		turns.add_theme_color_override("font_color", Color("#f3e6cb"))
		turns.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		badge.add_child(turns)
		row.add_child(badge)

func _defer_result() -> void:
	_result_label.hide()
	_return_button.hide()


func _show_result() -> void:
	_result_label.show()
	_return_button.show()
	MenuNavigation.ensure_focus(self, _command_buttons(), _return_button)


func _fx_parent() -> Node:
	return _stage if _stage != null else self


func _set_tilt(amount: float) -> void:
	if _stage != null:
		_stage.set_tilt(amount)


func _play_action(action: StringName, player_damage: int, enemy_damage: int) -> void:
	if action == &"technique" and enemy_damage > 0 and cinematic_available():
		_play_cinematic(player_damage, enemy_damage)
		return
	if action == &"defend":
		_set_tilt(0.2)
		player_pose("guard")
		var shield := _player_home + Vector2(0.0, -48.0)
		Fx.burst(_fx_parent(), shield, Color("#9fd8e8"), false)
		Fx.ring(_fx_parent(), shield, Color("#bfeaff"), false)
		Fx.sheet(_fx_parent(), "res://assets/fx/sparkle.png", 4, shield, 12.0, 1.4)
		Sfx.play("cloth", -10.0)
		get_tree().create_timer(0.42).timeout.connect(func() -> void:
			if _player_sprite != null and state != null and state.outcome.is_empty():
				player_pose("idle"))
		_after_player_action(0.55)
		return
	if action == &"technique" and enemy_damage == 0:
		Fx.burst(_fx_parent(), _player_home + Vector2(0.0, -48.0), Color("#ffe7a8"), false)
		Fx.sheet(_fx_parent(), "res://assets/fx/sparkle.png", 4,
			_player_home + Vector2(0.0, -40.0), 10.0, 1.4)
		_after_player_action(0.55)
		return
	if action == &"item":
		Fx.sheet(_fx_parent(), "res://assets/fx/sparkle.png", 4,
			_player_home + Vector2(0.0, -40.0), 8.0, 1.4, "heal")
		Fx.ring(_fx_parent(), _player_home + Vector2(0.0, -44.0), Color("#a8e6a0"), false)
		_after_player_action(0.55)
		return
	_player_attack(enemy_damage)


func _after_player_action(delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		if state == null:
			return
		if not state.outcome.is_empty():
			_emit_completion_if_finished()
			_present_outcome()
		elif _pending_enemy_turn:
			_begin_enemy_turn()
		else:
			_finish_action())


func _contact_point(from_home: Vector2, target_home: Vector2) -> Vector2:
	var direction := target_home - from_home
	if direction.length_squared() < 0.01:
		return from_home
	return target_home - direction.normalized() * 66.0


func _player_attack(enemy_damage: int) -> void:
	if _player_sprite == null:
		_after_player_action(0.0)
		return
	_set_tilt(SIDE_TILT)
	_player_sprite.play("windup")
	Sfx.play("whoosh", -12.0)
	var contact := _contact_point(_player_home, _enemy_home)
	var lunge := create_tween()
	lunge.tween_property(_player_sprite, "position", contact, 0.22) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(0.38).timeout.connect(func() -> void:
		if _player_sprite == null:
			return
		_player_sprite.play("strike")
		Fx.ghost(_fx_parent(), _player_sprite, Color(0.78, 0.9, 1.0, 0.55))
		Sfx.play("whoosh", -10.0)
		get_tree().create_timer(0.28).timeout.connect(func() -> void:
			if _player_sprite == null:
				return
			if enemy_damage > 0:
				_hit_enemy(enemy_damage)
				_hit_stop()
			_refresh()
			Fx.ghost(_fx_parent(), _player_sprite, Color(0.85, 0.95, 1.0, 0.4))
			var back := create_tween()
			back.tween_property(_player_sprite, "position", _player_home, 0.24) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			back.tween_callback(func() -> void:
				if _player_sprite != null and state != null and state.outcome.is_empty():
					player_pose("idle")
				if state == null:
					return
				if not state.outcome.is_empty():
					_emit_completion_if_finished()
					_present_outcome()
				elif _pending_enemy_turn:
					_begin_enemy_turn()
				else:
					_finish_action())))


## Player's strike lands: drawn slash, gold burst, shockwave ring, hit sparks,
## damage number, screen flash, shake, punch-in and a tilt kick.
func _hit_enemy(damage: int, glyph: bool = true) -> void:
	if _enemy_sprite == null:
		return
	var heavy := damage >= 18
	var fx_root := _fx_parent()
	var at := _enemy_sprite.position
	var chest := at + Vector2(0.0, -50.0)
	_enemy_sprite.play("hurt")
	_flash(_enemy_sprite, Color(1.0, 0.97, 0.88), 0.24)
	Fx.slash(fx_root, at + Vector2(-4.0, -46.0), false, 2.2 if heavy else 1.7)
	Fx.impact(fx_root, chest, heavy)
	Fx.burst(fx_root, chest, Color(1.0, 0.92, 0.7), heavy)
	Fx.ring(fx_root, chest, Color(1.0, 0.85, 0.55), heavy)
	Fx.number(fx_root, at + Vector2(-8.0, -94.0), damage, Color("#ffd68f"))
	for index in 3:
		Fx.sheet(fx_root, "res://assets/fx/sparkle.png", 4,
			chest + Vector2(-26.0 + index * 26.0, -14.0 + (index % 2) * 24.0),
			12.0, 0.9, "", Color(1.0, 0.9, 0.65))
	if heavy:
		Fx.sheet(fx_root, "res://assets/fx/embers.png", 6, chest, 10.0, 2.0)
		if glyph:
			_glyph_pop("破", at + Vector2(-46.0, -124.0))
	if _edge != null:
		_edge.flash(Color("#ffe8b0"), 0.42 if heavy else 0.24, 0.22)
	_shake_stage(11.0 if heavy else 6.5)
	if _stage != null:
		_stage.punch(0.06 if heavy else 0.03)
		_stage.set_tilt(0.5 if heavy else 0.4)
	# The hurt frames carry the reaction; the sprite stays planted in place.
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if _enemy_sprite == null:
			return
		if state != null and state.outcome.is_empty():
			_enemy_sprite.play("idle")
			_set_tilt(SIDE_TILT))


## Enemy turn: overhead camera, windup, lunge to contact, strike, then the
## enemy turn resolves at the impact frame so HP and the log update on the hit.
func _begin_enemy_turn() -> void:
	if _enemy_sprite == null or _player_sprite == null or state == null:
		_finish_action()
		return
	if state.outcome != &"" or state.active_actor != &"enemy":
		_finish_action()
		return
	_turn_strip("ENEMY TURN", "Round %d" % state.round_number, Color("#d05248"))
	_set_tilt(OVERHEAD_TILT)
	_enemy_sprite.play("windup")
	Sfx.play("whoosh", -12.0, 0.85)
	var contact := _contact_point(_enemy_home, _player_home)
	var lunge := create_tween()
	lunge.tween_property(_enemy_sprite, "position", contact, 0.22) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	get_tree().create_timer(0.38).timeout.connect(func() -> void:
		if _enemy_sprite == null:
			return
		_enemy_sprite.play("strike")
		Fx.ghost(_fx_parent(), _enemy_sprite, Color(1.0, 0.62, 0.55, 0.5))
		Sfx.play("whoosh", -10.0, 0.85)
		get_tree().create_timer(0.28).timeout.connect(func() -> void:
			if _enemy_sprite == null or state == null:
				return
			var result: Dictionary = state.take_enemy_turn()
			var damage := int(result.get("player_damage", 0))
			var guarded := bool(result.get("guarded", false))
			_refresh()
			_hit_player(damage, guarded)
			if not guarded:
				_hit_stop(0.09)
			Fx.ghost(_fx_parent(), _enemy_sprite, Color(1.0, 0.7, 0.6, 0.38))
			var back := create_tween()
			back.tween_property(_enemy_sprite, "position", _enemy_home, 0.24) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			back.tween_callback(func() -> void:
				if _enemy_sprite != null and state != null and state.outcome.is_empty():
					_enemy_sprite.play("idle")
				if _player_sprite != null and state != null and state.outcome.is_empty():
					player_pose("idle")
				if state == null:
					return
				if not state.outcome.is_empty():
					_emit_completion_if_finished()
					_present_outcome()
				else:
					_set_tilt(REST_TILT)
					_finish_action())))


## Enemy's strike lands on the player: red slash and burst with edge pulse and
## flash, sparks, red number, shake and punch, or a blue guard
## shield when the player defended.
func _hit_player(damage: int, guarded: bool) -> void:
	if _player_sprite == null:
		return
	var fx_root := _fx_parent()
	var at := _player_sprite.position
	var chest := at + Vector2(0.0, -48.0)
	if guarded:
		player_pose("guard")
		_flash(_player_sprite, Color("#9fd8e8"), 0.22)
		Fx.burst(fx_root, chest, Color("#9fd8e8"), false)
		Fx.ring(fx_root, chest, Color("#bfeaff"), false)
		Fx.sheet(fx_root, "res://assets/fx/sparkle.png", 4, chest, 12.0, 1.5)
		Fx.number(fx_root, at + Vector2(-8.0, -94.0), damage, Color("#a8d8e8"))
		if _edge != null:
			_edge.flash(Color("#9fd8e8"), 0.24, 0.18)
		_shake_stage(3.0)
		Sfx.play("cloth", -8.0)
		if _stage != null:
			_stage.punch(0.015)
	else:
		var heavy := damage >= 18
		_player_sprite.play("hurt")
		_flash(_player_sprite, Color("#ff9a86"), 0.24)
		Fx.slash(fx_root, at + Vector2(4.0, -46.0), true, 2.0 if heavy else 1.6,
			Color(1.0, 0.72, 0.65))
		Fx.impact(fx_root, chest, heavy)
		Fx.burst(fx_root, chest, Color(1.0, 0.55, 0.45), heavy)
		Fx.ring(fx_root, chest, Color(1.0, 0.5, 0.42), heavy)
		Fx.number(fx_root, at + Vector2(-8.0, -94.0), damage, Color("#ff7a68"))
		for index in 3:
			Fx.sheet(fx_root, "res://assets/fx/sparkle.png", 4,
				chest + Vector2(-24.0 + index * 24.0, -12.0 + (index % 2) * 22.0),
				12.0, 0.9, "", Color(1.0, 0.58, 0.48))
		if heavy:
			Fx.sheet(fx_root, "res://assets/fx/embers.png", 6, chest, 10.0, 1.8)
			_glyph_pop("破", at + Vector2(-46.0, -124.0), Color("#ff8a72"))
		if _edge != null:
			_edge.pulse(Color("#b23a34"))
			_edge.flash(Color("#c53a32"), 0.32 if heavy else 0.2, 0.22)
		_shake_stage(10.0 if heavy else 6.5)
		if _stage != null:
			_stage.punch(0.055)
		# The hurt frames carry the reaction; no sprite slide is played.
	if _stage != null:
		_stage.set_tilt(0.55)


func player_pose(pose: String) -> void:
	if _player_sprite != null and _player_sprite.sprite_frames.has_animation(pose):
		_player_sprite.play(pose)


func _hit_stop(duration: float = 0.16) -> void:
	if _stopping or DisplayServer.get_name() == "headless":
		return
	_stopping = true
	Engine.time_scale = 0.05
	await get_tree().create_timer(duration, true, false, true).timeout
	Engine.time_scale = 1.0
	_stopping = false


func _exit_tree() -> void:
	if Engine.time_scale < 1.0:
		Engine.time_scale = 1.0


func _flash(sprite: AnimatedSprite2D, tone: Color, duration: float = 0.18) -> void:
	if sprite == null:
		return
	sprite.modulate = tone
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, duration)


func _shake_stage(amount: float) -> void:
	if _stage != null:
		_stage.shake(amount)


## True when the skill cut-in should play. Headless runs (tests) skip it so the
## battle stays deterministic and instant.
func cinematic_available() -> bool:
	if DisplayServer.get_name() == "headless" or _cutin == null or state == null:
		return false
	return int(state.technique.get("power", 0)) >= CUTIN_POWER


## Freeze-frame skill cut-in: brush name, then the strike lands with a punch-in.
func _play_cinematic(player_damage: int, enemy_damage: int) -> void:
	_action_running = true
	_set_commands_enabled(false)
	# The log sits over the cut-in bands, so it waits until the move lands.
	_battle_log.visible = false
	_result_label.visible = false
	if _stage != null:
		_stage.focus_on(_enemy_home + Vector2(0.0, -60.0), 0.08, OVERHEAD_TILT)
	var brush := String(state.technique.get("brush_name", "武"))
	_cutin.play(brush, String(state.technique.get("name", "")))
	await _cutin.finished
	if not is_inside_tree():
		return
	_glyph_pop("破", _enemy_home + Vector2(-46.0, -124.0))
	if _stage != null:
		_stage.punch(0.07)
	_hit_enemy(enemy_damage, false)
	_refresh()
	_shake_stage(10.0)
	if _stage != null:
		get_tree().create_timer(1.1).timeout.connect(_stage.settle)
	if _edge != null:
		_edge.flash(Color("#ffe8b0"), 0.35, 0.22)
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		_battle_log.visible = true
		if state == null:
			return
		if not state.outcome.is_empty():
			_action_running = false
			_set_commands_enabled(false)
			_emit_completion_if_finished()
			_present_outcome()
		elif _pending_enemy_turn:
			_begin_enemy_turn()
		else:
			_finish_action())


## A brush character that pops, swells and fades, like a fighting-game sound
## effect. Uses the vendored Chinese subset, never an image.
func _glyph_pop(brush: String, at: Vector2, tone: Color = Color("#f7ead1")) -> void:
	var label := Label.new()
	label.text = brush
	label.add_theme_font_override("font", load(BRUSH_FONT) as Font)
	label.add_theme_font_size_override("font_size", 64)
	label.add_theme_color_override("font_color", tone)
	label.add_theme_color_override("font_outline_color", Color("#1b110d"))
	label.add_theme_constant_override("outline_size", 6)
	label.position = at
	label.pivot_offset = Vector2(24.0, 32.0)
	label.modulate.a = 0.0
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 40
	_fx_parent().add_child(label)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "modulate:a", 1.0, 0.07)
	tween.tween_property(label, "scale", Vector2(1.3, 1.3), 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", at.y - 22.0, 0.45)
	tween.chain().tween_property(label, "modulate:a", 0.0, 0.22)
	tween.chain().tween_callback(label.queue_free)


func _command_buttons() -> Array:
	return [_attack_button, _defend_button, _technique_button, _item_button,
		_return_button]


func _set_commands_enabled(on: bool) -> void:
	for button in [_attack_button, _defend_button, _technique_button, _item_button]:
		(button as Button).disabled = not on


## Re-enable the command row once the cut-in has finished and update its state.
func _report_turn() -> void:
	_refresh()
	for button in [_attack_button, _defend_button, _technique_button, _item_button]:
		if not (button as Button).disabled:
			_attack_button.grab_focus()
			break


func _present_outcome() -> void:
	if state == null or state.outcome.is_empty():
		return
	var victory: bool = state.outcome == &"victory"
	var result: Dictionary = state.result()
	var subtitle := ""
	if victory:
		subtitle = "+%d silver · +%d insight" % [result["silver"], result["training_insight"]]
	else:
		subtitle = "The road is not finished."
	if _overlay != null and _overlay.transitions_enabled() and not _overlay.is_busy():
		# Eyecatch holds while the result panel and victory/defeat pose reveal.
		_set_commands_enabled(false)
		var finish := func() -> void:
			if not is_inside_tree():
				return
			if victory:
				_play_victory()
			else:
				_play_defeat()
		_overlay.eyecatch("VICTORY" if victory else "DEFEAT", subtitle,
			finish, Callable(), {
				"glyph": "武" if victory else "破",
				"portrait": "res://assets/portraits/player.png",
				"accent": Color("#d9a33c") if victory else Color("#d05248"),
			})
		return
	_show_result()
	if victory:
		_play_victory()
	else:
		_play_defeat()


func _play_victory() -> void:
	if _victory_played:
		return
	_victory_played = true
	_show_result()
	Sfx.play("chime")
	if _stage != null:
		_stage.focus_on(_enemy_home + Vector2(0.0, -54.0), 0.04, 0.62)
	if _player_sprite != null:
		_player_sprite.position = _player_home
		_player_sprite.scale = ACTOR_SCALE
		_player_sprite.play("victory")
	var fx_root := _fx_parent()
	Fx.sheet(fx_root, "res://assets/fx/embers.png", 6,
		_enemy_home + Vector2(0.0, -40.0), 8.0, 2.4)
	Fx.burst(fx_root, _enemy_home + Vector2(0.0, -54.0), Color(1.0, 0.9, 0.66), true)
	if _enemy_sprite != null:
		_enemy_sprite.position = _enemy_home
		_enemy_sprite.scale = ACTOR_SCALE
		_enemy_sprite.play("defeat")
		_enemy_sprite.modulate = Color(1.0, 0.92, 0.86, 1.0)
		var tween := create_tween()
		tween.tween_interval(1.35)
		tween.tween_property(_enemy_sprite, "modulate", Color(1.35, 1.12, 0.85, 0.9), 0.2)
		tween.tween_property(_enemy_sprite, "modulate:a", 0.0, 0.5)
	var banner := _result_label
	banner.modulate.a = 0.0
	var drop := create_tween()
	drop.tween_property(banner, "modulate:a", 1.0, 0.3).set_delay(1.25)


func _play_defeat() -> void:
	if _victory_played:
		return
	_victory_played = true
	_show_result()
	Sfx.play("heavy_hit", -6.0, 0.7)
	if _stage != null:
		_stage.focus_on(_player_home + Vector2(0.0, -44.0), 0.05, 0.92)
	if _player_sprite != null:
		_player_sprite.position = _player_home
		_player_sprite.scale = ACTOR_SCALE
		_player_sprite.play("defeat")
		var dim := create_tween()
		dim.tween_property(_player_sprite, "modulate", Color(0.86, 0.82, 0.88, 1.0), 0.35)
	if _enemy_sprite != null:
		_enemy_sprite.position = _enemy_home
		_enemy_sprite.scale = ACTOR_SCALE
		_enemy_sprite.play("victory")
	if _edge != null:
		_edge.pulse(Color("#b23a34"))
		_edge.flash(Color("#8a2320"), 0.35, 0.4)
	var banner := _result_label
	banner.modulate.a = 0.0
	var drop := create_tween()
	drop.tween_property(banner, "modulate:a", 1.0, 0.3).set_delay(1.2)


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
	_return_button.grab_focus()


func _on_attack_pressed() -> void:
	if not _intro_running:
		choose_action(&"attack")


func _on_defend_pressed() -> void:
	if not _intro_running:
		choose_action(&"defend")


func _on_technique_pressed() -> void:
	if not _intro_running:
		choose_action(&"technique")


func _on_item_pressed() -> void:
	if _intro_running or state == null:
		return
	_open_item_chooser()

## Small chooser listing every battle-usable item the disciple owns, with
## counts and a reason when an item cannot be used right now.
func _open_item_chooser() -> void:
	_close_item_chooser()
	var options: Array = state.item_options()
	if options.is_empty():
		return
	_item_chooser = PanelContainer.new()
	_item_chooser.name = "ItemChooser"
	_item_chooser.position = Vector2(188.0, 122.0)
	_item_chooser.custom_minimum_size = Vector2(264.0, 0.0)
	_item_chooser.z_index = 55
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#1d1512f2")
	style.border_color = Color("#d9a33c")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(8.0)
	_item_chooser.add_theme_stylebox_override("panel", style)
	add_child(_item_chooser)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_item_chooser.add_child(column)
	var title := Label.new()
	title.text = "Use Item"
	title.add_theme_font_size_override("font_size", 11)
	title.add_theme_color_override("font_color", Color("#f3e6cb"))
	column.add_child(title)
	var first_button: Button = null
	for option in options:
		var button := Button.new()
		var reason := String(option["reason"])
		button.text = "%s ×%d" % [String(option["name"]), int(option["quantity"])]
		if not reason.is_empty():
			button.text += " — " + reason
			button.disabled = true
			button.tooltip_text = reason
		button.add_theme_font_size_override("font_size", 10)
		button.pressed.connect(func() -> void:
			_close_item_chooser()
			choose_action(&"item", String(option["id"])))
		column.add_child(button)
		if first_button == null and not button.disabled:
			first_button = button
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.add_theme_font_size_override("font_size", 10)
	cancel.pressed.connect(_close_item_chooser)
	column.add_child(cancel)
	if first_button != null:
		first_button.grab_focus()
	else:
		cancel.grab_focus()
	_unshade_tree(_item_chooser)

func _close_item_chooser() -> void:
	if _item_chooser != null and is_instance_valid(_item_chooser):
		_item_chooser.queue_free()
	_item_chooser = null


func _on_return_pressed() -> void:
	if state != null and not state.outcome.is_empty():
		Sfx.play("click")
		closed.emit()
