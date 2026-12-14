class_name Fx
extends RefCounted

static func sheet(parent: Node, path: String, frames: int, at: Vector2,
		fps: float = 16.0, scale: float = 1.0, sound: String = "") -> void:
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
	parent.add_child(sprite)
	if sound != "":
		Sfx.play(sound)

static func dust(parent: Node, at: Vector2) -> void:
	sheet(parent, "res://assets/fx/dust.png", 6, at, 16.0, 1.0, "")

static func impact(parent: Node, at: Vector2, heavy: bool = false) -> void:
	sheet(parent, "res://assets/fx/spark.png", 6, at, 22.0, 1.3 if heavy else 1.0,
		"heavy_hit" if heavy else "hit")
	Sfx.play("cloth")

static func slash(parent: Node, at: Vector2, flip: bool = false) -> void:
	sheet(parent, "res://assets/fx/slash.png" if not flip else "res://assets/fx/slash_flip.png",
		6, at, 20.0, 1.0, "whoosh")

static func number(parent: Node, at: Vector2, amount: int, tone: Color) -> void:
	var label := Label.new()
	label.text = str(amount)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", tone)
	label.add_theme_color_override("font_shadow_color", Color(0.04, 0.06, 0.08, 1.0))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.position = at + Vector2(-10.0, -20.0)
	label.z_index = 40
	parent.add_child(label)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector2(0.0, -26.0), 0.7)
	tween.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.2)
	tween.chain().tween_callback(label.queue_free)
