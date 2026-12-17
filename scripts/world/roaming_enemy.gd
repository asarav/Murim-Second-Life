class_name RoamingEnemy
extends CharacterBody2D

## A visible enemy that lives on the map, Chrono Trigger style.
##
## It wanders around its post, chases the player when they come within aggro
## range, and is solid, so the player cannot walk through it. When it touches
## the player it emits `contact_started` and the game takes over. It also
## answers the "press E" interaction, so a careful player can start the
## encounter by talking first.

signal activated(
	message: String,
	destination_map: StringName,
	destination_spawn: StringName,
	encounter_id: StringName,
	dialogue_id: StringName
)
signal contact_started(enemy: RoamingEnemy)

@export var message: String = ""
@export var destination_map: StringName = &""
@export var destination_spawn: StringName = &""
@export var encounter_id: StringName = &""
@export var dialogue_id: StringName = &""
## Context shown by the HUD prompt when the player can confront this enemy.
@export var prompt: String = ""
@export var sprite_id: String = "bandit"
@export var idle_action: String = "scan"
## Distance at which the enemy notices and chases the player.
@export var aggro: float = 110.0
## Distance at which the enemy touches the player and the encounter starts.
@export var contact: float = 14.0
@export var speed: float = 52.0
## How far the enemy wanders from its post while the player is away.
@export var post_radius: float = 22.0

var available: bool = true
var player: MurimPlayer
var home: Vector2 = Vector2.ZERO

var _animator: ActorAnimator
var _sprite: AnimatedSprite2D
var _rig: LayeredActor
var _alert: Label
var _alert_tween: Tween
var _chasing: bool = false
var _dust_timer: float = 0.0
var _wander: Vector2 = Vector2.ZERO
var _wait: float = 0.0
var _touching: bool = false
var _blocked_for: float = 0.0
var _sidestep_left: float = 0.0
var _sidestep_dir := Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	home = position
	_rng.seed = int(String(name).hash()) & 0x7fffffff
	collision_layer = 1
	collision_mask = 1
	var shape := CollisionShape2D.new()
	shape.name = "Body"
	var box := RectangleShape2D.new()
	box.size = Vector2(12.0, 8.0)
	shape.shape = box
	shape.position = Vector2(0.0, -4.0)
	add_child(shape)
	_sprite = ActorGraphics.attach_actor(self, sprite_id, "down")
	_rig = _sprite.get_parent() as LayeredActor
	_alert = Label.new()
	_alert.name = "Alert"
	_alert.text = "!"
	_alert.add_theme_font_size_override("font_size", 16)
	_alert.add_theme_color_override("font_color", Color("#f25c4a"))
	_alert.add_theme_color_override("font_outline_color", Color("#1b110d"))
	_alert.add_theme_constant_override("outline_size", 4)
	_alert.position = Vector2(-3.0, -72.0)
	_alert.z_index = 6
	_alert.visible = false
	add_child(_alert)
	var animator := ActorAnimator.new()
	animator.name = "Animator"
	add_child(animator)
	animator.configure(_sprite, idle_action)
	_animator = animator
	_wander = home


func can_activate(walker: MurimPlayer) -> bool:
	return available and InteractionRules.can_interact(
		walker.global_position,
		walker.facing,
		global_position
	)


func activate() -> void:
	activated.emit(message, destination_map, destination_spawn, encounter_id, dialogue_id)


func stop() -> void:
	available = false
	visible = false
	velocity = Vector2.ZERO
	collision_layer = 0
	collision_mask = 0
	var body := get_node_or_null("Body") as CollisionShape2D
	if body != null:
		body.set_deferred("disabled", true)
	if _alert != null:
		_alert.visible = false
	if _rig != null:
		_rig.visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not available or player == null or not is_instance_valid(player):
		return
	if not player.is_physics_processing():
		# A dialogue, a panel or a battle owns the player: stand still.
		_halt()
		return
	var to_player := player.global_position - global_position
	var distance := to_player.length()
	# The bandit owns a post, not the whole road. It only notices a player who
	# is inside the aggro ring around that post, so walking away ends the chase
	# even when the bandit has already run a long way from home.
	var player_near_post := player.global_position.distance_to(home) <= aggro
	if player_near_post and distance <= contact:
		_halt()
		_face(to_player)
		if not _touching:
			_touching = true
			if _rig != null:
				_rig.recoil(3.0)
			contact_started.emit(self)
		return
	_touching = false
	if player_near_post and distance <= aggro:
		if not _chasing:
			_begin_aggro()
		_chase(to_player, delta)
		return
	if _chasing:
		_end_aggro()
	_wander_around_home(delta)

## The moment the enemy notices the player: an alert mark, a hop and a sound.
func _begin_aggro() -> void:
	_chasing = true
	_dust_timer = 0.16
	if _rig != null:
		_rig.hop(3.0)
	_pop_alert()
	Sfx.play("chime", -16.0, 1.5)

func _end_aggro() -> void:
	_chasing = false
	_dust_timer = 0.0
	_blocked_for = 0.0
	_sidestep_left = 0.0
	if _alert_tween != null and _alert_tween.is_valid():
		_alert_tween.kill()
	if _alert != null:
		_alert.visible = false
		_alert.scale = Vector2.ONE
		_alert.modulate.a = 1.0

func _pop_alert() -> void:
	if _alert == null:
		return
	if _alert_tween != null and _alert_tween.is_valid():
		_alert_tween.kill()
	_alert.visible = true
	_alert.modulate.a = 1.0
	_alert.scale = Vector2(0.4, 0.4)
	_alert.position = Vector2(-3.0, -72.0)
	_alert_tween = _alert.create_tween()
	_alert_tween.set_parallel(true)
	_alert_tween.tween_property(_alert, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_alert_tween.tween_property(_alert, "position:y", -78.0, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_alert_tween.chain().tween_interval(0.25)
	_alert_tween.chain().tween_property(_alert, "modulate:a", 0.0, 0.18)
	_alert_tween.chain().tween_callback(func() -> void: _alert.visible = false)

## A straight chase jams on furniture and on the corner of a building. When the
## body stops making progress, step sideways for a moment and try again.
func _chase(to_player: Vector2, delta: float) -> void:
	var want := to_player.normalized()
	_dust_timer -= delta
	if _dust_timer <= 0.0:
		_dust_timer = 0.3
		var parent := get_parent()
		if parent != null:
			Fx.dust(parent, global_position + Vector2(0.0, -2.0))
	if _sidestep_left > 0.0:
		_sidestep_left -= delta
		_step(_sidestep_dir * speed * 0.8)
		return
	_step(want * speed)
	if get_real_velocity().length() < speed * 0.3:
		_blocked_for += delta
	else:
		_blocked_for = 0.0
	if _blocked_for > 0.4:
		_blocked_for = 0.0
		_sidestep_left = 0.5
		_sidestep_dir = Vector2(-want.y, want.x) * (1.0 if _rng.randf() < 0.5 else -1.0)


func _wander_around_home(delta: float) -> void:
	var to_home := home - global_position
	if to_home.length() > post_radius:
		_step(to_home.normalized() * speed * 0.55)
		return
	if _wait > 0.0:
		_wait -= delta
		_halt()
		return
	var to_wander := _wander - global_position
	if to_wander.length() < 3.0:
		_choose_wander()
		_halt()
		return
	_step(to_wander.normalized() * speed * 0.35)


func _choose_wander() -> void:
	_wait = _rng.randf_range(0.7, 1.9)
	_wander = home + Vector2(
		_rng.randf_range(-post_radius, post_radius),
		_rng.randf_range(-post_radius * 0.6, post_radius * 0.6)
	)


func _step(direction: Vector2) -> void:
	velocity = direction
	if _animator != null:
		_animator.set_motion(direction)
	if _rig != null:
		_rig.set_lean(clampf(direction.x / maxf(1.0, speed), -1.0, 1.0) * 0.05)
	move_and_slide()


func _halt() -> void:
	velocity = Vector2.ZERO
	if _animator != null:
		_animator.set_motion(Vector2.ZERO)
	if _rig != null:
		_rig.set_lean(0.0)


func _face(direction: Vector2) -> void:
	if _animator != null:
		_animator.face_towards(direction)
