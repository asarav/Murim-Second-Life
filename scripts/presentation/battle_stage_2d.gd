class_name BattleStage2D
extends Control

## The roadside encounter as a painted 2D set: a backdrop, a ground plate and
## two animated combatants. No 3D. Combat rules stay in BattleState.

const BACKDROP := "res://assets/backdrops/battle.png"
const GROUND := "res://assets/backdrops/battle_ground.png"
const ACTOR_X := 108.0
const PLAYER_HOME := Vector2(320.0 - ACTOR_X, 250.0)
const ENEMY_HOME := Vector2(320.0 + ACTOR_X, 244.0)

const STAGE_CENTRE := Vector2(320.0, 180.0)

var _actors: Dictionary = {}
var _shake: float = 0.0
var _zoom: float = 1.0
var _zoom_target: float = 1.0
var _zoom_hold: float = 0.0
var _focus: Vector2 = STAGE_CENTRE


func _ready() -> void:
	set_process(false)
	pivot_offset = STAGE_CENTRE


func build() -> void:
	if not _actors.is_empty():
		return
	var backdrop := TextureRect.new()
	backdrop.name = "Backdrop"
	backdrop.texture = load(BACKDROP) as Texture2D
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.size = Vector2(640.0, 360.0)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var ground := TextureRect.new()
	ground.name = "Ground"
	ground.texture = load(GROUND) as Texture2D
	ground.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ground.stretch_mode = TextureRect.STRETCH_SCALE
	ground.position = Vector2(0.0, 176.0)
	ground.size = Vector2(640.0, 184.0)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	_add_grass()
	_actors["player"] = _make_actor("player", PLAYER_HOME, false)
	_actors["bandit"] = _make_actor("bandit", ENEMY_HOME, true)
	set_process(true)


func _add_grass() -> void:
	## Drawn wind-swayed clumps along the field edges, so the roadside reads as
	## the same drawn world as the village.
	# Kept above the command bar, so the sway is on screen and not hidden.
	var clumps := [Vector2(24.0, 300.0), Vector2(92.0, 306.0),
		Vector2(548.0, 304.0), Vector2(616.0, 298.0)]
	for index in clumps.size():
		var at: Vector2 = clumps[index]
		# Slightly quicker flipbook than the village clumps so the battle field
		# always shows a new drawn cell between capture samples.
		var grass := Scenery.swaying("res://assets/scenery/grass.png", 4, 7.0,
			2.0, 2.8, (at.x + at.y) * 0.07)
		grass.name = "Grass"
		grass.centered = false
		grass.offset = Vector2(-48.0, -48.0)
		grass.position = at
		add_child(grass)


func actor(sprite_id: String) -> AnimatedSprite2D:
	return _actors.get(sprite_id) as AnimatedSprite2D


func shake(amount: float) -> void:
	_shake = clampf(_shake + amount * 0.35, 0.0, 6.0)


## A one-frame punch-in that eases back, used on heavy hits.
func punch(amount: float) -> void:
	_zoom = maxf(_zoom, 1.0 + amount)
	_zoom_hold = 0.12


## Pushes the camera toward a world point and holds a light zoom.
func focus_on(point: Vector2, amount: float) -> void:
	_focus = point
	_zoom_target = 1.0 + amount


func settle() -> void:
	_focus = STAGE_CENTRE
	_zoom_target = 1.0
	_zoom_hold = 0.0


func _process(delta: float) -> void:
	if _shake > 0.01:
		_shake = maxf(0.0, _shake - delta * 14.0)
	if _zoom_hold > 0.0:
		_zoom_hold = maxf(0.0, _zoom_hold - delta)
	else:
		_zoom = lerpf(_zoom, _zoom_target, minf(1.0, delta * 7.0))
	scale = Vector2(_zoom, _zoom)
	var drift := (_focus - STAGE_CENTRE) * (1.0 - _zoom)
	var jolt := Vector2.ZERO
	if _shake > 0.01:
		jolt = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * 2.0
	position = drift + jolt


func _make_actor(sprite_id: String, home: Vector2, flipped: bool) -> AnimatedSprite2D:
	var view := AnimatedSprite2D.new()
	view.name = "PlayerActor" if sprite_id == "player" else "EnemyActor"
	view.sprite_frames = ActorGraphics.battle_frames_for(sprite_id)
	view.centered = false
	view.offset = Vector2(-64.0, -192.0)
	view.scale = Vector2(0.5, 0.5)
	view.flip_h = flipped
	view.position = home
	view.play("idle")
	add_child(view)
	return view
