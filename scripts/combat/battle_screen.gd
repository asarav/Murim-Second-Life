class_name BattleScreen
extends Control

const BattleContentLoader = preload("res://scripts/combat/battle_content.gd")
const BattleStateModel = preload("res://scripts/combat/battle_state.gd")

## Techniques at or above this power get the full cut-in treatment.
const CUTIN_POWER := 6
const BRUSH_FONT := "res://assets/fonts/MaShanZheng-Subset.ttf"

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
@onready var _stage: BattleStage2D = $Stage
@onready var _player_pip: TextureRect = $Panel/Margin/Content/TurnOrder/PlayerPip
@onready var _enemy_pip: TextureRect = $Panel/Margin/Content/TurnOrder/EnemyPip

var state
var _completed_emitted: bool = false
var _victory_played: bool = false
var _player_sprite: AnimatedSprite2D
var _enemy_sprite: AnimatedSprite2D
var _cutin: SkillCutin
var _player_home := Vector2(160.0, 252.0)
var _enemy_home := Vector2(480.0, 244.0)
var _stopping: bool = false

func _ready() -> void:
	theme = MurimTheme.build()
	_style_console()
	var title := $Panel/Margin/Content/Title as Label
	title.text = "Qinghe Roadside Encounter"
	_player_pip.texture = load("res://assets/ui/pip_active.png")
	_enemy_pip.texture = load("res://assets/ui/pip.png")
	_build_stage()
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
	if state == null:
		return false
	var before_player: int = state.player["hp"]
	var before_enemy: int = state.enemy["hp"]
	if not state.take_player_action(action):
		return false
	_refresh()
	_play_action(action, before_player - state.player["hp"], before_enemy - state.enemy["hp"])
	_emit_completion_if_finished()
	return true

func _style_console() -> void:
	var console := $Panel/Margin/Content/Console as Panel
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#4f3826")
	box.bg_color.a = 0.92
	box.border_color = Color("#d9a33c")
	box.border_width_top = 1
	console.add_theme_stylebox_override("panel", box)
	var paper := Color("#f3e6cb")
	for label in [$Panel/Margin/Content/Combatants/PlayerStatus,
			$Panel/Margin/Content/Combatants/EnemyStatus,
			$Panel/Margin/Content/BattleLog, $Panel/Margin/Content/Result]:
		(label as Label).add_theme_color_override("font_color", paper)
	($Panel/Margin/Content/Title as Label).add_theme_color_override("font_color",
		Color("#ffd68f"))

func _build_stage() -> void:
	_stage.build()
	_player_sprite = _stage.actor("player")
	_enemy_sprite = _stage.actor("bandit")
	_bob_actor(_player_sprite)
	_bob_actor(_enemy_sprite)
	_cutin = SkillCutin.new()
	_cutin.name = "SkillCutin"
	add_child(_cutin)
	# Below the command panel and the status labels.
	move_child(_cutin, get_node("Panel").get_index())

func _bob_actor(sprite: AnimatedSprite2D) -> void:
	if sprite == null:
		return
	var home := sprite.position.y
	var bob := sprite.create_tween().set_loops()
	bob.tween_property(sprite, "position:y", home + 1.6, 1.1).set_trans(Tween.TRANS_SINE)
	bob.tween_property(sprite, "position:y", home, 1.1).set_trans(Tween.TRANS_SINE)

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
	var first_line: int = maxi(0, state.log.size() - 3)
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
	_item_button.disabled = _attack_button.disabled or not state.can_use_item()
	if not state.outcome.is_empty():
		var result: Dictionary = state.result()
		if state.outcome == &"victory":
			_result_label.text = "Victory! +%d silver, +%d training insight" % [
				result["silver"],
				result["training_insight"],
			]
			_play_victory()
		else:
			_result_label.text = "Defeat. You can try again."
		_result_label.show()
		_return_button.show()

func _play_action(action: StringName, player_damage: int, enemy_damage: int) -> void:
	if action == &"technique" and enemy_damage > 0 and cinematic_available():
		_play_cinematic(player_damage, enemy_damage)
		return
	# The stage places the combatants in world units, not at the 2D screen
	# anchors used for effects, so the lunge starts from the sprite itself.
	var player_home_x: float = _player_sprite.position.x if _player_sprite != null else 0.0
	if action == &"defend":
		_player_sprite.play("guard")
		get_tree().create_timer(0.35).timeout.connect(func() -> void:
			player_pose("idle"))
	else:
		_player_sprite.play("windup")
		get_tree().create_timer(0.09).timeout.connect(func() -> void:
			player_pose("strike")
			if enemy_damage > 0:
				_hit_stop())
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			player_pose("idle"))
	if enemy_damage > 0:
		get_tree().create_timer(0.22).timeout.connect(func() -> void:
			_enemy_sprite.play("hurt"))
		get_tree().create_timer(0.5).timeout.connect(func() -> void:
			_enemy_sprite.play("idle"))
		var lunge := create_tween()
		lunge.tween_property(_player_sprite, "position:x", player_home_x + 34.0, 0.10)
		lunge.tween_callback(func() -> void:
			Fx.slash(self, _enemy_home + Vector2(-4.0, -46.0), false)
			_flash(_enemy_sprite, Color("#f7f3ea"))
			Fx.number(self, _enemy_home + Vector2(-6.0, -96.0), enemy_damage, Color("#ffd68f"))
			Fx.impact(self, _enemy_home + Vector2(0.0, -44.0), enemy_damage >= 20)
			_shake_stage(5.0 if enemy_damage < 20 else 9.0)
			if _stage != null:
				_stage.punch(0.02 if enemy_damage < 20 else 0.05)
			if enemy_damage >= 20:
				_glyph_pop("破", _enemy_home + Vector2(-46.0, -120.0)))
		lunge.tween_property(_player_sprite, "position:x", player_home_x, 0.16)
	if player_damage > 0:
		get_tree().create_timer(0.24).timeout.connect(func() -> void:
			_flash(_player_sprite, Color("#d05248"))
			Fx.number(self, _player_home + Vector2(-4.0, -96.0), player_damage, Color("#d05248"))
			_shake_stage(4.0))
	if action == &"defend":
		Fx.sheet(self, "res://assets/fx/sparkle.png", 4, _player_home + Vector2(0.0, -40.0), 10.0, 1.4)
	if action == &"technique" and enemy_damage == 0:
		Fx.sheet(self, "res://assets/fx/sparkle.png", 4, _player_home + Vector2(0.0, -40.0), 10.0, 1.4)
	if action == &"item":
		Fx.sheet(self, "res://assets/fx/sparkle.png", 4, _player_home + Vector2(0.0, -40.0), 8.0, 1.2, "heal")

func player_pose(pose: String) -> void:
	if _player_sprite != null and _player_sprite.sprite_frames.has_animation(pose):
		_player_sprite.play(pose)

func _hit_stop() -> void:
	if _stopping or DisplayServer.get_name() == "headless":
		return
	_stopping = true
	Engine.time_scale = 0.05
	await get_tree().create_timer(0.16, true, false, true).timeout
	Engine.time_scale = 1.0
	_stopping = false

func _exit_tree() -> void:
	if Engine.time_scale < 1.0:
		Engine.time_scale = 1.0

func _flash(sprite: AnimatedSprite2D, tone: Color) -> void:
	if sprite == null:
		return
	sprite.modulate = tone
	var tween := create_tween()
	tween.tween_property(sprite, "modulate", Color.WHITE, 0.18)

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
	_set_commands_enabled(false)
	# The log sits over the cut-in bands, so it waits until the move lands.
	_battle_log.visible = false
	_result_label.visible = false
	if _stage != null:
		_stage.focus_on(_enemy_home + Vector2(0.0, -60.0), 0.08)
	var brush := String(state.technique.get("brush_name", "武"))
	_cutin.play(brush, String(state.technique.get("name", "")))
	await _cutin.finished
	_glyph_pop("破", _enemy_home + Vector2(-46.0, -120.0))
	if _stage != null:
		_stage.punch(0.07)
	Fx.slash(self, _enemy_home + Vector2(-4.0, -46.0), false)
	Fx.impact(self, _enemy_home + Vector2(0.0, -44.0), true)
	Fx.number(self, _enemy_home + Vector2(-6.0, -96.0), enemy_damage, Color("#ffd68f"))
	_flash(_enemy_sprite, Color("#f7f3ea"))
	_shake_stage(10.0)
	_enemy_sprite.play("hurt")
	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if _enemy_sprite != null:
			_enemy_sprite.play("idle"))
	if _stage != null:
		get_tree().create_timer(1.1).timeout.connect(_stage.settle)
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		_battle_log.visible = true
		_set_commands_enabled(true)
		_refresh())
	if player_damage > 0:
		_flash(_player_sprite, Color("#d05248"))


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
	add_child(label)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "modulate:a", 1.0, 0.07)
	tween.tween_property(label, "scale", Vector2(1.3, 1.3), 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", at.y - 22.0, 0.45)
	tween.chain().tween_property(label, "modulate:a", 0.0, 0.22)
	tween.chain().tween_callback(label.queue_free)


func _set_commands_enabled(on: bool) -> void:
	for button in [_attack_button, _defend_button, _technique_button, _item_button]:
		(button as Button).disabled = not on

func _play_victory() -> void:
	if _victory_played:
		return
	_victory_played = true
	Sfx.play("chime")
	Fx.sheet(self, "res://assets/fx/embers.png", 6, _enemy_home + Vector2(0.0, -40.0), 8.0, 2.4)
	var tween := create_tween()
	tween.tween_property(_enemy_sprite, "modulate", Color(1.4, 1.1, 0.8, 1.0), 0.2)
	tween.tween_property(_enemy_sprite, "modulate:a", 0.0, 0.8)
	var banner := _result_label
	banner.modulate.a = 0.0
	var drop := create_tween()
	drop.tween_property(banner, "modulate:a", 1.0, 0.3)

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
		Sfx.play("click")
		closed.emit()
