class_name ActorGraphics
extends RefCounted

const CELL := Vector2i(128, 192)
const BATTLE_CELL := Vector2i(128, 192)
const COLUMNS := 22
const SCALE := 0.25
const DIRECTIONS := ["down", "left", "right", "up"]
const MODES := {
	"idle": {"start": 0, "count": 4, "speed": 6.0, "loop": true},
	"walk": {"start": 4, "count": 8, "speed": 12.0, "loop": true},
	"life": {"start": 12, "count": 4, "speed": 8.0, "loop": false},
	"turn": {"start": 16, "count": 2, "speed": 14.0, "loop": false},
	"hurt": {"start": 18, "count": 2, "speed": 10.0, "loop": false},
	"settle": {"start": 20, "count": 2, "speed": 9.0, "loop": false},
}
const PART_NODES := {
	"body": "Sprite",
	"sleeve": "Sleeve",
	"arm": "FrontArm",
	"head": "Head",
	"weapon": "Weapon",
}
const SHEETS := {
	"player": "res://assets/characters/player.png",
	"seo": "res://assets/characters/seo.png",
	"bandit": "res://assets/characters/bandit.png",
	"innkeeper": "res://assets/characters/innkeeper.png",
}


static func _frames_from(texture: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for row in range(DIRECTIONS.size()):
		var direction: String = DIRECTIONS[row]
		for mode in MODES:
			var spec: Dictionary = MODES[mode]
			var animation := "%s_%s" % [mode, direction]
			frames.add_animation(animation)
			frames.set_animation_loop(animation, bool(spec["loop"]))
			frames.set_animation_speed(animation, float(spec["speed"]))
			var start: int = int(spec["start"])
			for offset in range(int(spec["count"])):
				var frame := AtlasTexture.new()
				frame.atlas = texture
				frame.region = Rect2(Vector2((start + offset) * CELL.x, row * CELL.y), CELL)
				frames.add_frame(animation, frame)
	return frames


static func frames_for(sprite_id: String) -> SpriteFrames:
	var path: String = SHEETS.get(sprite_id, SHEETS["player"])
	return _frames_from(load(path) as Texture2D)


static func part_frames_for(sprite_id: String, part: String) -> SpriteFrames:
	var path := "res://assets/characters/%s_%s.png" % [sprite_id, part]
	return _frames_from(load(path) as Texture2D)


const BATTLE_SHEETS := {
	"player": "res://assets/characters/player_battle.png",
	"bandit": "res://assets/characters/bandit_battle.png",
}

static func battle_frames_for(sprite_id: String) -> SpriteFrames:
	var path: String = BATTLE_SHEETS.get(sprite_id, BATTLE_SHEETS["player"])
	var texture := load(path) as Texture2D
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	for mode in ["idle", "windup", "strike", "hurt", "guard", "victory"]:
		frames.add_animation(mode)
		frames.set_animation_loop(mode, false)
		frames.set_animation_speed(mode, 1.0)
		var start := ["idle", "windup", "strike", "hurt", "guard", "victory"].find(mode)
		var frame := AtlasTexture.new()
		frame.atlas = texture
		frame.region = Rect2(Vector2(start * BATTLE_CELL.x, 0.0), BATTLE_CELL)
		frames.add_frame(mode, frame)
	return frames


static func attach_actor(parent: Node2D, sprite_id: String, facing: String = "down") -> AnimatedSprite2D:
	var shadow := Sprite2D.new()
	shadow.name = "Shadow"
	shadow.texture = load("res://assets/characters/shadow.png")
	shadow.centered = false
	shadow.offset = Vector2(-64.0, -13.0)
	shadow.scale = Vector2(SCALE, SCALE)
	shadow.z_index = -1
	parent.add_child(shadow)
	var layers := LayeredActor.new()
	layers.name = "Layers"
	parent.add_child(layers)
	var body := _make_layer(layers, sprite_id, "body", facing)
	var parts: Dictionary = {}
	for part in ["sleeve", "arm", "head", "weapon"]:
		parts[part] = _make_layer(layers, sprite_id, part, facing)
	layers.configure(body, parts)
	return body


static func _make_layer(parent: Node2D, sprite_id: String, part: String,
		facing: String) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.name = String(PART_NODES[part])
	if part == "body":
		sprite.sprite_frames = frames_for(sprite_id)
	else:
		sprite.sprite_frames = part_frames_for(sprite_id, part)
	sprite.centered = false
	sprite.offset = Vector2(-64.0, -192.0)
	sprite.scale = Vector2(SCALE, SCALE)
	sprite.play("idle_%s" % facing)
	parent.add_child(sprite)
	return sprite


static func portrait_path(speaker: String) -> String:
	var normalized := speaker.to_lower()
	if normalized.contains("seo"):
		return "res://assets/portraits/seo.png"
	if normalized.contains("bandit"):
		return "res://assets/portraits/bandit.png"
	if normalized.contains("innkeeper"):
		return "res://assets/portraits/innkeeper.png"
	return "res://assets/portraits/player.png"
