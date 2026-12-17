class_name BattleStage2D
extends Control

## The roadside encounter as a painted 2D set with a camera that can tilt from a
## side-on view (0) to a slightly overhead view (1). The tilt rolls the set a
## little, lifts the horizon and opens the ground plane, so the drawn art reads
## as a camera move instead of a flat sidescroller. No 3D. Combat rules stay in
## BattleState.

const BACKDROP := "res://assets/backdrops/battle.png"
const GROUND := "res://assets/backdrops/battle_ground.png"
const ACTOR_X := 108.0
const PLAYER_HOME := Vector2(320.0 - ACTOR_X, 250.0)
const ENEMY_HOME := Vector2(320.0 + ACTOR_X, 244.0)

const BACKDROP_Z := -20
const GROUND_Z := -10
const WIND_Z := -8
const GRASS_Z := -7
const SHADOW_Z := -2
const ACTOR_Z := 0

const STAGE_CENTRE := Vector2(320.0, 180.0)
const DEFAULT_TILT := 0.14
const TILT_ROLL_SIDE := -1.8
const TILT_ROLL_OVER := 2.0
const GROUND_BASE_Y := 176.0
const GROUND_TILT_RISE := 64.0
const BACKDROP_BLEED := 1.18
const GROUND_BLEED := 16.0

var _actors: Dictionary = {}
var _shadows: Dictionary = {}
var _backdrop: TextureRect
var _ground: TextureRect
var _key_light: DynamicSun
var _shake: float = 0.0
var _zoom: float = 1.0
var _zoom_target: float = 1.0
var _zoom_hold: float = 0.0
var _focus: Vector2 = STAGE_CENTRE
var _clock: float = 0.0
## Current camera tilt: 0 is side-on, 1 is slightly overhead.
var tilt: float = DEFAULT_TILT
var _tilt_target: float = DEFAULT_TILT


func _ready() -> void:
	set_process(false)
	pivot_offset = STAGE_CENTRE


func build(enemy_sprite_id: String = "bandit") -> void:
	if not _actors.is_empty():
		return
	var bleed := Vector2(640.0, 360.0) * (BACKDROP_BLEED - 1.0)
	_backdrop = _plate("Backdrop", BACKDROP, Vector2(-bleed.x * 0.5, -bleed.y * 0.5),
		Vector2(640.0, 360.0) + bleed, BACKDROP_Z)
	_ground = _plate("Ground", GROUND, Vector2(-GROUND_BLEED, GROUND_BASE_Y),
		Vector2(640.0 + GROUND_BLEED * 2.0, 360.0 + GROUND_BLEED - GROUND_BASE_Y),
		GROUND_Z)
	_add_wind()
	_add_grass()
	# The drawn battle art faces left. The player stands on the left, so it is
	# mirrored to face right; the enemy already faces left toward the player.
	_actors["player"] = _make_actor("player", PLAYER_HOME, true)
	_actors[enemy_sprite_id] = _make_actor(enemy_sprite_id, ENEMY_HOME, false)
	_add_key_light()
	_apply_layout()
	set_process(true)


func _plate(node_name: String, path: String, at: Vector2, size: Vector2,
		layer_z: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = node_name
	rect.texture = LitTexture.wrap(path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.position = at
	rect.size = size
	rect.z_index = layer_z
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rect)
	return rect


## Where each combatant stands, in stage coordinates. Effects and numbers use
## these homes so they land on the drawn actor.
func home_of(sprite_id: String) -> Vector2:
	return PLAYER_HOME if sprite_id == "player" else ENEMY_HOME


func _add_wind() -> void:
	## Drawn gusts crossing the roadside field, on the same clock as the grass.
	var wind := WindLayer.new()
	wind.name = "WindLayer"
	wind.area_origin = Vector2(0.0, 96.0)
	wind.area_size = Vector2(640.0, 190.0)
	wind.z_index = WIND_Z
	add_child(wind)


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
		grass.z_index = GRASS_Z
		add_child(grass)


## Subtle warm key light from the upper-left, matching the battle's painted
## flare. It brightens the lit side of fighters, grass, ground and backdrop;
## battle has no cast shadows from it because the stage carries no occluders.
func _add_key_light() -> void:
	var sun := DynamicSun.new()
	sun.name = "StageKeyLight"
	sun.color = Color("#ffd9b0")
	sun.energy = 0.34
	sun.height = 0.5
	sun.max_distance = 2600.0
	sun.base_angle_deg = -32.0
	sun.swing_degrees = 5.0
	sun.swing_speed = 0.1
	sun.pulse = 0.06
	sun.shadow_enabled = false
	var visual_layer := _canvas_layer_index()
	sun.range_layer_min = visual_layer
	sun.range_layer_max = visual_layer
	add_child(sun)
	_key_light = sun


func _canvas_layer_index() -> int:
	var node: Node = get_parent()
	while node != null:
		if node is CanvasLayer:
			return (node as CanvasLayer).layer
		node = node.get_parent()
	return 0


func actor(sprite_id: String) -> AnimatedSprite2D:
	return _actors.get(sprite_id) as AnimatedSprite2D


func shake(amount: float) -> void:
	_shake = clampf(_shake + amount * 0.35, 0.0, 6.0)


## A one-frame punch-in that eases back, used on heavy hits.
func punch(amount: float) -> void:
	_zoom = maxf(_zoom, 1.0 + amount)
	_zoom_hold = 0.12


## Sweep the camera between the side-on view (0) and the slightly overhead
## view (1). The move eases in `_process`, so callers set a target and let it
## play.
func set_tilt(amount: float) -> void:
	_tilt_target = clampf(amount, 0.0, 1.0)


## Jump straight to a tilt with no easing, for the start of the intro.
func tilt_now(amount: float) -> void:
	_tilt_target = clampf(amount, 0.0, 1.0)
	tilt = _tilt_target
	_apply_layout()


## Opening pose for the battle intro: overhead and pushed in, then easing to
## the normal side-on framing.
func start_intro() -> void:
	_zoom = 1.16
	_zoom_target = 1.0
	_zoom_hold = 0.0
	_focus = STAGE_CENTRE
	tilt = 1.0
	_tilt_target = DEFAULT_TILT
	_apply_layout()


## Pushes the camera toward a world point and holds a light zoom. A third
## argument also sets the tilt target, so cinematic hits can angle overhead.
func focus_on(point: Vector2, amount: float, tilt_amount: float = -1.0) -> void:
	_focus = point
	_zoom_target = 1.0 + amount
	if tilt_amount >= 0.0:
		_tilt_target = clampf(tilt_amount, 0.0, 1.0)


func settle() -> void:
	_focus = STAGE_CENTRE
	_zoom_target = 1.0
	_zoom_hold = 0.0
	_tilt_target = DEFAULT_TILT


func _process(delta: float) -> void:
	_clock += delta
	if _shake > 0.01:
		_shake = maxf(0.0, _shake - delta * 14.0)
	if _zoom_hold > 0.0:
		_zoom_hold = maxf(0.0, _zoom_hold - delta)
	else:
		_zoom = lerpf(_zoom, _zoom_target, minf(1.0, delta * 7.0))
	tilt = lerpf(tilt, _tilt_target, minf(1.0, delta * 5.0))
	var jolt := Vector2.ZERO
	if _shake > 0.01:
		jolt = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake * 2.0
	_apply_layout(jolt)


func _apply_layout(jolt: Vector2 = Vector2.ZERO) -> void:
	# A slow drift keeps the camera alive instead of freezing on one angle.
	var view_tilt := clampf(tilt + sin(_clock * 0.7) * 0.035, 0.0, 1.0)
	scale = Vector2(_zoom, _zoom)
	rotation = deg_to_rad(lerpf(TILT_ROLL_SIDE, TILT_ROLL_OVER, view_tilt))
	var drift := (_focus - STAGE_CENTRE) * (1.0 - _zoom)
	position = drift + jolt
	if _backdrop != null:
		var bleed := Vector2(640.0, 360.0) * (BACKDROP_BLEED - 1.0)
		_backdrop.position = Vector2(-bleed.x * 0.5, -bleed.y * 0.5 - 18.0 * view_tilt)
	if _ground != null:
		var top := GROUND_BASE_Y - GROUND_TILT_RISE * view_tilt
		_ground.position = Vector2(-GROUND_BLEED, top)
		_ground.size = Vector2(640.0 + GROUND_BLEED * 2.0, (360.0 + GROUND_BLEED) - top)


func _make_actor(sprite_id: String, home: Vector2, flipped: bool) -> AnimatedSprite2D:
	var view := AnimatedSprite2D.new()
	view.name = "PlayerActor" if sprite_id == "player" else "EnemyActor"
	view.sprite_frames = ActorGraphics.battle_frames_for(sprite_id)
	view.centered = false
	view.offset = Vector2(-64.0, -192.0)
	view.scale = Vector2(0.5, 0.5)
	view.flip_h = flipped
	view.position = home
	view.z_index = ACTOR_Z
	view.play("idle")
	## A soft wind-swayed shadow grounds each fighter on the painted field. It
	## follows the fighter so the intro slide and defeat fade keep it attached.
	var shadow := DynamicShadow.new()
	shadow.name = "PlayerShadow" if sprite_id == "player" else "EnemyShadow"
	shadow.texture = load("res://assets/characters/shadow.png")
	shadow.centered = true
	shadow.position = home + Vector2(0.0, 2.0)
	shadow.scale = Vector2(0.46, 0.46)
	shadow.modulate = Color(1.0, 1.0, 1.0, 0.55)
	shadow.sway = 3.2
	shadow.z_index = SHADOW_Z
	add_child(shadow)
	_shadows[sprite_id] = shadow
	add_child(view)
	shadow.follow(view, Vector2(0.0, 2.0))
	return view
