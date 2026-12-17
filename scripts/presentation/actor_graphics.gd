class_name ActorGraphics
extends RefCounted

const CELL := Vector2i(128, 192)
const BATTLE_CELL := Vector2i(128, 192)
const COLUMNS := 40
const LEGACY_COLUMNS := 22
const SCALE := 0.25
const DIRECTIONS := ["down", "left", "right", "up"]
const MODES := {
	"idle": {"start": 0, "count": 8, "speed": 7.0, "loop": true},
	"walk": {"start": 8, "count": 12, "speed": 16.0, "loop": true},
	"life": {"start": 20, "count": 8, "speed": 10.0, "loop": false},
	"turn": {"start": 28, "count": 2, "speed": 14.0, "loop": false},
	"hurt": {"start": 30, "count": 4, "speed": 12.0, "loop": false},
	"settle": {"start": 34, "count": 6, "speed": 12.0, "loop": false},
}
const LEGACY_MODES := {
	"idle": {"start": 0, "count": 4, "speed": 6.0, "loop": true},
	"walk": {"start": 4, "count": 8, "speed": 12.0, "loop": true},
	"life": {"start": 12, "count": 4, "speed": 8.0, "loop": false},
	"turn": {"start": 16, "count": 2, "speed": 14.0, "loop": false},
	"hurt": {"start": 18, "count": 2, "speed": 10.0, "loop": false},
	"settle": {"start": 20, "count": 2, "speed": 9.0, "loop": false},
}


## Column mapping for a sheet of this width: the forty-column layout, the
## legacy 22-column layout, or a clamped fallback for smaller sheets.
static func mode_specs(columns: int) -> Dictionary:
	if columns >= COLUMNS:
		return MODES
	if columns >= LEGACY_COLUMNS:
		return LEGACY_MODES
	var clamped := {}
	for mode in LEGACY_MODES:
		var spec: Dictionary = LEGACY_MODES[mode]
		var start := mini(int(spec["start"]), maxi(0, columns - 1))
		var count := clampi(int(spec["count"]), 1, maxi(1, columns - start))
		clamped[mode] = {"start": start, "count": count,
			"speed": spec["speed"], "loop": spec["loop"]}
	return clamped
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
	var columns := int(texture.get_width() / CELL.x) if texture != null else 0
	var specs := mode_specs(columns)
	for row in range(DIRECTIONS.size()):
		var direction: String = DIRECTIONS[row]
		for mode in specs:
			var spec: Dictionary = specs[mode]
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
	return _frames_from(LitTexture.wrap(path))


static func part_frames_for(sprite_id: String, part: String) -> SpriteFrames:
	var path := "res://assets/characters/%s_%s.png" % [sprite_id, part]
	return _frames_from(LitTexture.wrap(path))


const ENEMY_BATTLE_SPRITES := {
	"wild_boar": "wild_boar",
	"wild_serpent": "wild_serpent",
	"bandit": "bandit",
	"qinghe_roadside_bandit": "bandit",
	"bristleback_boar": "wild_boar",
	"green_ring_serpent": "wild_serpent",
}


## Map an encounter enemy id to the battle sheet that draws it.
static func battle_sprite_for(enemy_id: String) -> String:
	var key := enemy_id.to_lower()
	if ENEMY_BATTLE_SPRITES.has(key):
		return ENEMY_BATTLE_SPRITES[key]
	if key.contains("boar"):
		return "wild_boar"
	if key.contains("serpent") or key.contains("snake"):
		return "wild_serpent"
	if key.contains("bandit"):
		return "bandit"
	return "bandit"


const BATTLE_SHEETS := {
	"player": "res://assets/characters/player_battle.png",
	"bandit": "res://assets/characters/bandit_battle.png",
	"wild_boar": "res://assets/characters/wild_boar_battle.png",
	"wild_serpent": "res://assets/characters/wild_serpent_battle.png",
}
const BATTLE_MODES := [
	{"mode": "idle", "start": 0, "count": 4, "speed": 5.0, "loop": true},
	{"mode": "windup", "start": 4, "count": 6, "speed": 14.0, "loop": false},
	{"mode": "strike", "start": 10, "count": 10, "speed": 18.0, "loop": false},
	{"mode": "guard", "start": 20, "count": 4, "speed": 8.0, "loop": false},
	{"mode": "hurt", "start": 24, "count": 4, "speed": 8.0, "loop": false},
	{"mode": "victory", "start": 28, "count": 4, "speed": 6.0, "loop": false},
	{"mode": "defeat", "start": 32, "count": 8, "speed": 7.0, "loop": false},
]
const COMPACT_BATTLE_MODES := [
	{"mode": "idle", "start": 0, "count": 4, "speed": 5.0, "loop": true},
	{"mode": "windup", "start": 4, "count": 2, "speed": 8.0, "loop": false},
	{"mode": "strike", "start": 6, "count": 4, "speed": 12.0, "loop": false},
	{"mode": "hurt", "start": 10, "count": 2, "speed": 6.0, "loop": false},
	{"mode": "guard", "start": 12, "count": 1, "speed": 1.0, "loop": false},
	{"mode": "victory", "start": 13, "count": 2, "speed": 3.0, "loop": false},
	{"mode": "defeat", "start": 10, "count": 2, "speed": 6.0, "loop": false},
]
const BATTLE_COLUMNS := 40
const COMPACT_BATTLE_COLUMNS := 15

static func _battle_frame(texture: Texture2D, column: int) -> AtlasTexture:
	var frame := AtlasTexture.new()
	frame.atlas = texture
	frame.region = Rect2(Vector2(column * BATTLE_CELL.x, 0.0), BATTLE_CELL)
	return frame


static func battle_frames_for(sprite_id: String) -> SpriteFrames:
	var path: String = BATTLE_SHEETS.get(sprite_id, BATTLE_SHEETS["player"])
	var texture := LitTexture.wrap(path)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	var columns := int(texture.get_width() / BATTLE_CELL.x)
	var legacy := columns < COMPACT_BATTLE_COLUMNS
	var compact := not legacy and columns < BATTLE_COLUMNS
	for index in range(BATTLE_MODES.size()):
		var spec: Dictionary = BATTLE_MODES[index]
		var mode: String = spec["mode"]
		if compact:
			spec = COMPACT_BATTLE_MODES[index]
		frames.add_animation(mode)
		frames.set_animation_loop(mode, bool(spec["loop"]))
		frames.set_animation_speed(mode, float(spec["speed"]))
		if legacy:
			var legacy_start := index if mode != "defeat" else 3
			frames.add_frame(mode, _battle_frame(texture, legacy_start))
			continue
		for offset in range(int(spec["count"])):
			frames.add_frame(mode, _battle_frame(texture, int(spec["start"]) + offset))
	return frames


static func attach_actor(parent: Node2D, sprite_id: String, facing: String = "down") -> AnimatedSprite2D:
	var shadow := DynamicShadow.new()
	shadow.name = "Shadow"
	shadow.texture = load("res://assets/characters/shadow.png")
	shadow.centered = false
	shadow.offset = Vector2(-64.0, -13.0)
	shadow.scale = Vector2(SCALE, SCALE)
	shadow.modulate = Color(1.0, 1.0, 1.0, 0.88)
	shadow.sway = 2.2
	shadow.z_index = -1
	parent.add_child(shadow)
	# A simple body occluder lets the map lanterns cast moving shadows from
	# this actor as they walk past.
	var occluder := LightOccluder2D.new()
	occluder.name = "Occluder"
	var silhouette := OccluderPolygon2D.new()
	silhouette.polygon = PackedVector2Array([
		Vector2(-6.0, -44.0), Vector2(6.0, -44.0), Vector2(7.0, -10.0),
		Vector2(4.0, 0.0), Vector2(-4.0, 0.0), Vector2(-7.0, -10.0),
	])
	occluder.occluder = silhouette
	parent.add_child(occluder)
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
	# Every layer, body included, reads its own part sheet so stacking the five
	# layers rebuilds the drawn figure without repeated pixels.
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
