class_name Fx
extends RefCounted

static func sheet(parent: Node, path: String, frames: int, at: Vector2,
		fps: float = 16.0, scale: float = 1.0, sound: String = "",
		tone: Color = Color.WHITE) -> void:
	var sprite := _sprite(parent, path, frames, at, fps, scale)
	sprite.modulate = tone
	parent.add_child(sprite)
	if sound != "":
		Sfx.play(sound)

static func _sprite(parent: Node, path: String, frames: int, at: Vector2,
		fps: float, scale: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = load(path)
	sprite.hframes = frames
	sprite.centered = true
	sprite.position = at
	sprite.scale = Vector2(scale, scale)
	sprite.z_index = 30
	var one_shot: GDScript = preload("res://scripts/presentation/one_shot_fx.gd")
	sprite.set_script(one_shot)
	sprite.set("fps", fps)
	return sprite

static func dust(parent: Node, at: Vector2) -> void:
	sheet(parent, "res://assets/fx/dust.png", 6, at, 16.0, 1.0, "")

static func impact(parent: Node, at: Vector2, heavy: bool = false) -> void:
	sheet(parent, "res://assets/fx/spark.png", 6, at, 22.0, 1.6 if heavy else 1.2,
		"heavy_hit" if heavy else "hit")
	sheet(parent, "res://assets/fx/burst.png", 6, at, 26.0, 2.0 if heavy else 1.4, "")
	Sfx.play("cloth")

static func burst(parent: Node, at: Vector2, tone: Color = Color.WHITE,
		heavy: bool = false) -> void:
	sheet(parent, "res://assets/fx/burst.png", 6, at, 26.0,
		2.0 if heavy else 1.4, "", tone)

static func ring(parent: Node, at: Vector2, tone: Color = Color.WHITE,
		heavy: bool = false) -> void:
	sheet(parent, "res://assets/fx/ring.png", 6, at, 24.0,
		2.9 if heavy else 2.1, "", tone)

static func slash(parent: Node, at: Vector2, flip: bool = false,
		size: float = 1.0, tone: Color = Color.WHITE) -> void:
	sheet(parent, "res://assets/fx/slash.png" if not flip else "res://assets/fx/slash_flip.png",
		6, at, 20.0, size, "whoosh", tone)

## A fading copy of the actor's current drawn frame, left behind on a lunge.
static func ghost(parent: Node, sprite: AnimatedSprite2D,
		tone: Color = Color(0.8, 0.9, 1.0, 0.55)) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture == null:
		return
	var echo := Sprite2D.new()
	echo.texture = texture
	echo.centered = false
	echo.offset = sprite.offset
	echo.position = sprite.position
	echo.scale = sprite.scale
	echo.flip_h = sprite.flip_h
	echo.modulate = tone
	echo.z_index = 28
	parent.add_child(echo)
	var drift := -14.0 if sprite.flip_h else 14.0
	var tween := echo.create_tween().set_parallel(true)
	tween.tween_property(echo, "modulate:a", 0.0, 0.24)
	tween.tween_property(echo, "position:x", echo.position.x + drift, 0.24)
	tween.chain().tween_callback(echo.queue_free)

static func number(parent: Node, at: Vector2, amount: int, tone: Color) -> void:
	var label := Label.new()
	label.text = str(amount)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", tone)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.05, 1.0))
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_shadow_color", Color(0.04, 0.06, 0.08, 1.0))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.position = at + Vector2(-14.0, -24.0)
	label.pivot_offset = Vector2(18.0, 14.0)
	label.scale = Vector2(1.55, 1.55)
	label.modulate.a = 0.0
	label.z_index = 40
	parent.add_child(label)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "modulate:a", 1.0, 0.07)
	tween.tween_property(label, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", label.position.y - 30.0, 0.72) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.28).set_delay(0.46)
	tween.chain().tween_callback(label.queue_free)
