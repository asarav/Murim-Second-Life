class_name WorldBuilder
extends RefCounted

const GROUND_PLATE := "res://assets/backdrops/village_ground.png"
const GLOW := "res://assets/fx/glow.png"
const PETAL := "res://assets/fx/petal.png"

## Solid footprint of each prop, measured from its base in world pixels.
## Props the player should not walk through get a body at their base. Decals,
## flowers on the ground and the house get none: the house wall comes from the
## map's own frontage collision, which leaves the doorway open.
const SOLID := {
	"well": Vector2(44.0, 16.0),
	"stall": Vector2(56.0, 14.0),
	"bench": Vector2(56.0, 18.0),
	"table": Vector2(52.0, 24.0),
	"stool": Vector2(24.0, 14.0),
	"barrel": Vector2(42.0, 24.0),
	"crate": Vector2(40.0, 22.0),
	"target": Vector2(28.0, 9.0),
	"dummy": Vector2(22.0, 9.0),
	"signpost": Vector2(9.0, 8.0),
	"banner": Vector2(9.0, 8.0),
	"stone_lantern": Vector2(26.0, 11.0),
	"lantern_post": Vector2(12.0, 12.0),
	"pot": Vector2(24.0, 16.0),
	"bucket": Vector2(20.0, 12.0),
	"hay": Vector2(26.0, 11.0),
	"firewood": Vector2(24.0, 10.0),
	"sack": Vector2(20.0, 9.0),
	"flowers": Vector2(16.0, 8.0),
	"blossom_tree": Vector2(12.0, 9.0),
	"counter": Vector2(160.0, 40.0),
	"herb_patch": Vector2(20.0, 10.0),
	"ore_rock": Vector2(24.0, 12.0),
	"forge": Vector2(40.0, 16.0),
	"alchemy_table": Vector2(32.0, 14.0),
}

## Silhouettes that block map lanterns and cast real-time 2D shadows. Width and
## height are in world pixels, anchored at the prop's ground point.
const OCCLUDERS := {
	"lantern_post": Vector2(7.0, 46.0),
	"blossom_tree": Vector2(14.0, 54.0),
	"signpost": Vector2(9.0, 40.0),
	"well": Vector2(36.0, 28.0),
	"stall": Vector2(54.0, 44.0),
	"bench": Vector2(50.0, 18.0),
	"table": Vector2(46.0, 26.0),
	"stool": Vector2(18.0, 16.0),
	"barrel": Vector2(28.0, 34.0),
	"crate": Vector2(28.0, 28.0),
	"target": Vector2(14.0, 36.0),
	"dummy": Vector2(14.0, 34.0),
	"banner": Vector2(6.0, 46.0),
	"stone_lantern": Vector2(18.0, 36.0),
	"pot": Vector2(18.0, 20.0),
	"hay": Vector2(32.0, 22.0),
	"firewood": Vector2(28.0, 16.0),
	"sack": Vector2(20.0, 22.0),
	"counter": Vector2(130.0, 34.0),
	"forge": Vector2(44.0, 38.0),
	"alchemy_table": Vector2(40.0, 28.0),
}

static func build(parent: Node2D, definition: Dictionary) -> Dictionary:
	parent.y_sort_enabled = true
	if definition.get("id", "") == "village":
		var plate := Sprite2D.new()
		plate.name = "VillageGround"
		plate.texture = LitTexture.wrap(GROUND_PLATE)
		plate.centered = false
		# The plate is painted at 2x for crisp detail; draw it at half size so
		# its stones and ruts match the 16 px world tiles and the props.
		plate.scale = Vector2(0.5, 0.5)
		# Halving a nearest-filtered plate drops every other texel and shows a
		# grid, so filter the ground smoothly. Props stay crisp and nearest.
		plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		plate.z_index = -10
		parent.add_child(plate)

	if definition.get("id", "") == "qinghe_wilds":
		# The wilds plate is the same drawn grass tile assembled at 2x with a
		# pond cut-out, so the drawn water sheet shows through the hole.
		var wilds_ground := Sprite2D.new()
		wilds_ground.name = "WildsGround"
		wilds_ground.texture = LitTexture.wrap("res://assets/backdrops/wilds_ground.png")
		wilds_ground.centered = false
		wilds_ground.scale = Vector2(0.5, 0.5)
		wilds_ground.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		wilds_ground.z_index = -10
		parent.add_child(wilds_ground)

	if definition.get("id", "") == "inn":
		_add_inn_overlays(parent)
		_add_inn_motes(parent)
	var prop_count := 0
	var occluder_count := 0
	for entry in definition.get("props", []):
		var kind := String(entry.get("kind", ""))
		var at := Vector2(float(entry["x"]), float(entry["y"]))
		var art_kind := _variant_kind(kind, at)
		var scenery_frames := 4 if kind == "decal_grass" else 3 if kind == "blossom_tree" else 0
		var sheet := ""
		var texture: Texture2D = null
		var size := Vector2.ZERO
		if scenery_frames == 0:
			texture = LitTexture.wrap("res://assets/props/%s.png" % art_kind)
			if texture == null:
				push_warning("Unknown prop '%s' in map '%s'." % [kind, definition.get("id", "?")])
				continue
			size = texture.get_size()
		else:
			sheet = "res://assets/scenery/%s.png" % art_kind
			size = Scenery.frame_size(sheet, scenery_frames)
		var flat := kind.begins_with("decal_") or kind in ["floor_rug", "house"]
		var width := size.x
		var height := size.y
		if not flat:
			var shadow := DynamicShadow.new()
			shadow.texture = load("res://assets/characters/shadow.png")
			shadow.centered = false
			var spread := maxf(1.0, width / 40.0)
			shadow.offset = Vector2(-20.0 * spread, -8.0)
			shadow.scale = Vector2(spread, 0.8)
			shadow.modulate = Color(1.0, 1.0, 1.0, 0.45)
			shadow.position = at
			shadow.sway = clampf(width * 0.04, 2.0, 5.0)
			shadow.z_index = -1
			parent.add_child(shadow)
		var sprite: Node2D
		if kind == "decal_grass":
			var grass := Scenery.swaying(sheet, 4, 7.0,
				2.0, 2.8, float(at.x + at.y) * 0.05)
			grass.frame = int(abs(at.x * 7.0 + at.y)) % 4
			grass.centered = false
			grass.offset = Vector2(-width * 0.5, -height)
			grass.position = at
			grass.z_index = -4
			sprite = grass
		elif kind == "blossom_tree":
			var tree := Scenery.swaying(sheet, 3, 2.0,
				2.0, 2.8, float(at.x) * 0.02)
			tree.centered = false
			tree.offset = Vector2(-width * 0.5, -height)
			tree.position = at
			sprite = tree
		else:
			var still := Sprite2D.new()
			still.texture = texture
			still.centered = false
			still.offset = Vector2(-width * 0.5, -height)
			still.position = at
			if flat:
				still.z_index = -4
			sprite = still
		if kind == "house":
			sprite.name = "House"
		parent.add_child(sprite)
		if _add_light_occluder(parent, kind, at, prop_count):
			occluder_count += 1
		_add_footprint(parent, kind, at, prop_count)
		prop_count += 1
	if definition.get("id", "") == "village":
		prop_count += _add_ground_detail(parent, definition)

	var lights := Node2D.new()
	lights.name = "Lights"
	lights.z_index = 8
	parent.add_child(lights)
	var light_count := 0
	for entry in definition.get("lights", []):
		var light := PointLight2D.new()
		light.texture = load(GLOW)
		light.color = Color(String(entry.get("color", "#f2b45c")))
		light.energy = float(entry.get("energy", 1.0)) * 0.85
		light.texture_scale = float(entry.get("radius", 64)) / 44.0
		light.position = Vector2(float(entry["x"]), float(entry["y"]))
		light.shadow_enabled = true
		light.shadow_color = Color(0.04, 0.05, 0.12, 0.7)
		light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		light.shadow_filter_smooth = 2.4
		light.set_script(LightFlicker)
		light.set("base_energy", light.energy)
		lights.add_child(light)
		light_count += 1

	var sun_added := _add_sun_light(parent, String(definition.get("id", "")))
	var ambient := CanvasModulate.new()
	ambient.name = "Ambient"
	ambient.color = Color(String(definition.get("ambient", "#ffffff")))
	parent.add_child(ambient)

	var effect_count := 0
	for area in definition.get("water_areas", []):
		# The pond is a surface, not a swinging sprite: its drawn ripple frames
		# carry the motion, so it does not slide sideways as one slab.
		var water := Scenery.animated("res://assets/scenery/water.png", 4, 9.0)
		water.name = "Water"
		water.centered = true
		water.position = Vector2(float(area["x"]) + float(area["w"]) * 0.5,
			float(area["y"]) + float(area["h"]) * 0.5)
		# A little larger than the map's water footprint so the drawn water sheet
		# fills the pond hole; the ground plate sits above it and clips the drawn
		# surface to the hole's organic outline.
		water.scale = Vector2((float(area["w"]) + 16.0) / 64.0,
			(float(area["h"]) + 12.0) / 32.0)
		water.z_index = -11

		parent.add_child(water)
		var glint := WaterGlint.new()
		glint.name = "PondGlint"
		glint.position = Vector2(float(area["x"]) + float(area["w"]) * 0.5,
			float(area["y"]) + float(area["h"]) * 0.5)
		glint.extents = Vector2(maxf(8.0, float(area["w"]) * 0.5 - 14.0),
			maxf(6.0, float(area["h"]) * 0.5 - 10.0))
		parent.add_child(glint)
		effect_count += 1
	var effects: Array = definition.get("effects", [])
	for effect_index in effects.size():
		var entry: Dictionary = effects[effect_index]
		var kind := String(entry.get("kind", ""))
		var texture := load("res://assets/fx/%s.png" % kind) as Texture2D
		if texture == null:
			continue
		var at := Vector2(float(entry["x"]), float(entry["y"]))
		if kind == "lily":
			# Lily pads float below the actors and bob on the ripples.
			var lily := Bobber.new()
			lily.texture = texture
			lily.position = at
			lily.scale = Vector2.ONE * float(entry.get("scale", 1.0))
			lily.modulate.a = float(entry.get("alpha", 0.5))
			lily.amplitude = 1.4
			lily.speed = 1.1 + 0.22 * float(effect_index)
			lily.phase = at.x * 0.05
			lily.z_index = -5
			parent.add_child(lily)
			effect_count += 1
			continue
		if kind == "light_shaft":
			var shaft := LightShaft.new()
			shaft.texture = texture
			shaft.position = at
			shaft.scale = Vector2.ONE * float(entry.get("scale", 1.0))
			shaft.modulate.a = float(entry.get("alpha", 0.5))
			shaft.z_index = 4
			parent.add_child(shaft)
			effect_count += 1
			continue
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.position = at
		sprite.scale = Vector2.ONE * float(entry.get("scale", 1.0))
		sprite.modulate.a = float(entry.get("alpha", 0.5))
		sprite.z_index = -6 if kind == "moon_pool" else 4
		parent.add_child(sprite)
		effect_count += 1

	var backdrop_layers := 0
	if definition.get("id", "") == "village" or definition.get("id", "") == "qinghe_wilds":
		var backdrop := VillageBackdrop.new()
		backdrop.name = "Backdrop"
		if definition.get("id", "") == "qinghe_wilds":
			backdrop.sky_texture = load("res://assets/backdrops/wilds_sky.png")
			backdrop.horizon = 128.0
		parent.add_child(backdrop)
		var clouds := CloudLayer.new()
		clouds.name = "CloudLayer"
		parent.add_child(clouds)
		var wind := WindLayer.new()
		wind.name = "WindLayer"
		var world_width := float(definition.get("width", 56)) * float(MapContent.TILE_SIZE)
		var world_height := float(definition.get("height", 41)) * float(MapContent.TILE_SIZE)
		var horizon_y := 128.0 if definition.get("id", "") == "qinghe_wilds" else 288.0
		wind.area_origin = Vector2(0.0, horizon_y)
		wind.area_size = Vector2(world_width, world_height - horizon_y - 24.0)
		parent.add_child(wind)
		backdrop_layers = backdrop.layer_count()
		_add_petals(parent)
		_add_motes(parent)

	return {"props": prop_count, "lights": light_count,
		"occluders": occluder_count, "sun": sun_added,
		"npcs": definition.get("npcs", []).size(), "effects": effect_count,
		"backdrop": backdrop_layers}

static func _add_sun_light(parent: Node2D, map_id: String) -> bool:
	## Outdoor maps get a slow-sweeping key light. It reads as the sun that
	## matches each map's painted flare and casts moving shadows through the
	## prop and actor occluders. Interiors stay lantern-lit only.
	if map_id != "village" and map_id != "qinghe_wilds":
		return false
	var sun := DynamicSun.new()
	sun.name = "SunLight"
	sun.color = Color("#ffd6a0") if map_id == "village" else Color("#ffe4b0")
	sun.energy = 0.28 if map_id == "village" else 0.26
	sun.height = 0.5
	sun.max_distance = 2600.0
	sun.base_angle_deg = 32.0 if map_id == "village" else 30.0
	sun.swing_degrees = 7.0 if map_id == "village" else 5.0
	sun.shadow_enabled = true
	sun.shadow_color = Color(0.04, 0.05, 0.12, 0.5)
	sun.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	sun.shadow_filter_smooth = 2.5
	parent.add_child(sun)
	return true

static func _add_light_occluder(parent: Node2D, kind: String, at: Vector2,
		index: int = 0) -> bool:
	## Adds a tapered shadow caster for props that can stand between a lantern
	## and the ground. Flat decals, the house plate and tiny herbs stay exempt.
	if not OCCLUDERS.has(kind):
		return false
	var size: Vector2 = OCCLUDERS[kind]
	var occluder := LightOccluder2D.new()
	occluder.name = "LightOccluder_%s_%d" % [kind, index]
	occluder.position = at
	var polygon := OccluderPolygon2D.new()
	var half := size.x * 0.5
	polygon.polygon = PackedVector2Array([
		Vector2(-half, 0.0), Vector2(half, 0.0),
		Vector2(half * 0.8, -size.y), Vector2(-half * 0.8, -size.y),
	])
	occluder.occluder = polygon
	parent.add_child(occluder)
	return true

static func _add_footprint(parent: Node2D, kind: String, at: Vector2, index: int = 0) -> void:
	## A solid base under a prop, so the player walks around it, not through it.
	if not SOLID.has(kind):
		return
	var size: Vector2 = SOLID[kind]
	var body := StaticBody2D.new()
	var base_name := "Solid_%s" % kind
	body.name = base_name if not parent.has_node(base_name) \
		else "%s_%d" % [base_name, index]
	body.position = at + Vector2(0.0, 2.0 - size.y * 0.5)
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)


static func _variant_kind(kind: String, at: Vector2) -> String:
	## Deterministic art variant per placed prop, so repeated trees, grass,
	## lanterns and signs do not all share one drawing.
	var hash_value := int(abs(at.x * 73856093.0 + at.y * 19349663.0))
	match kind:
		"blossom_tree":
			return ["tree", "tree_2", "tree_3"][hash_value % 3]
		"decal_grass":
			return ["grass", "grass_2", "grass_3"][hash_value % 3]
		"lantern_post":
			return ["lantern_post", "lantern_post_2"][(hash_value / 7) % 2]
		"signpost":
			return ["signpost", "signpost_2"][(hash_value / 7) % 2]
	return kind


static func _add_inn_overlays(parent: Node2D) -> void:
	# One drawn room plate: ceiling, walls, counter and floor share one
	# perspective and one light, so the inn no longer reads as three bands.
	var plate := Sprite2D.new()
	plate.name = "InnPlate"
	plate.texture = load("res://assets/backdrops/inn.png")
	plate.centered = false
	plate.position = Vector2.ZERO
	plate.z_index = -10
	parent.add_child(plate)
	var sign := Label.new()
	sign.name = "InnExitSign"
	sign.text = "Exit  ·  Qinghe Village"
	sign.position = Vector2(320.0, 100.0)
	sign.size = Vector2(220.0, 20.0)
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.add_theme_font_size_override("font_size", 11)
	sign.add_theme_color_override("font_color", Color("#ffd68f"))
	sign.add_theme_color_override("font_outline_color", Color("#0b0f14"))
	sign.add_theme_constant_override("outline_size", 3)
	sign.z_index = 9
	parent.add_child(sign)


static func _add_ground_detail(parent: Node2D, definition: Dictionary) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(definition.get("id", "map").hash()) & 0x7fffffff
	var cycle := ["decal_grass", "decal_grass", "decal_flowers", "decal_stones",
		"decal_petals", "decal_grass", "decal_flowers"]
	var placed := 0
	var attempts := 0
	while placed < 24 and attempts < 220:
		attempts += 1
		var at := Vector2(rng.randf_range(24.0, 872.0), rng.randf_range(304.0, 632.0))
		var tile := _tile_name_at(definition, at)
		var kind: String = cycle[placed % cycle.size()]
		if kind == "decal_stones":
			if not (tile.begins_with("dirt") or tile.begins_with("road")
					or tile.begins_with("stone")):
				continue
		elif not tile.begins_with("grass"):
			continue
		var sprite: Node2D
		var art_kind := _variant_kind(kind, at)
		if kind == "decal_grass":
			var grass := Scenery.swaying("res://assets/scenery/%s.png" % art_kind, 4, 7.0,
				2.0, 2.8, float(at.x + at.y) * 0.07)
			grass.frame = int(abs(at.x * 13.0 + at.y)) % 4
			grass.centered = false
			grass.offset = Vector2(-48.0, -48.0)
			grass.position = at
			grass.z_index = -4
			sprite = grass
		else:
			var texture := load("res://assets/props/%s.png" % art_kind) as Texture2D
			if texture == null:
				continue
			var still := Sprite2D.new()
			still.texture = texture
			still.centered = false
			still.offset = Vector2(-texture.get_width() * 0.5, -texture.get_height())
			still.position = at
			still.z_index = -4
			sprite = still
		parent.add_child(sprite)
		placed += 1
	return placed

static func _tile_name_at(definition: Dictionary, at: Vector2) -> String:
	var x := int(at.x / MapContent.TILE_SIZE)
	var y := int(at.y / MapContent.TILE_SIZE)
	var rows: Array = definition.get("rows", [])
	if y < 0 or y >= rows.size():
		return ""
	var row := String(rows[y])
	if x < 0 or x >= row.length():
		return ""
	return String(definition.get("legend", {}).get(row[x], ""))

static func _add_motes(parent: Node2D) -> void:
	var motes := GPUParticles2D.new()
	motes.name = "Motes"
	motes.amount = 24
	motes.lifetime = 5.0
	motes.preprocess = 2.0
	motes.texture = load("res://assets/fx/mote.png")
	motes.position = Vector2(320.0, 180.0)
	motes.z_index = 3
	motes.set_script(CameraEmitter)
	motes.set("view_offset", Vector2(0.0, 0.0))
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(320.0, 170.0, 1.0)
	material.direction = Vector3(0.2, -1.0, 0.0)
	material.spread = 40.0
	material.initial_velocity_min = 3.0
	material.initial_velocity_max = 7.0
	material.gravity = Vector3(0.0, -2.0, 0.0)
	material.scale_min = 0.5
	material.scale_max = 1.0
	motes.process_material = material
	parent.add_child(motes)

static func _add_inn_motes(parent: Node2D) -> void:
	## Warm dust drifting in the inn lantern light.
	var motes := GPUParticles2D.new()
	motes.name = "InnMotes"
	motes.amount = 16
	motes.lifetime = 6.0
	motes.preprocess = 2.0
	motes.texture = load("res://assets/fx/mote.png")
	motes.position = Vector2(320.0, 230.0)
	motes.z_index = 3
	motes.modulate = Color(1.0, 0.82, 0.6, 0.7)
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(280.0, 90.0, 1.0)
	material.direction = Vector3(0.1, -1.0, 0.0)
	material.spread = 50.0
	material.initial_velocity_min = 2.0
	material.initial_velocity_max = 5.0
	material.gravity = Vector3(0.0, -1.5, 0.0)
	material.scale_min = 0.5
	material.scale_max = 0.9
	motes.process_material = material
	parent.add_child(motes)

static func _add_petals(parent: Node2D) -> void:
	var petals := WindPetals.new()
	petals.name = "Petals"
	petals.amount = 18
	petals.lifetime = 7.0
	petals.preprocess = 3.0
	var petal_sheet := load(PETAL) as Texture2D
	if petal_sheet != null:
		# The petal sheet holds three 8x8 frames; a particle draws one frame,
		# not the whole strip (which would read as three red dots per petal).
		var petal_frame := AtlasTexture.new()
		petal_frame.atlas = petal_sheet
		petal_frame.region = Rect2(0.0, 0.0,
			petal_sheet.get_width() / 3.0, float(petal_sheet.get_height()))
		petals.texture = petal_frame
	petals.position = Vector2(320.0, 10.0)
	petals.z_index = 12
	var material := ParticleProcessMaterial.new()
	material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	material.emission_box_extents = Vector3(320.0, 8.0, 1.0)
	material.direction = Vector3(0.4, 1.0, 0.0)
	material.spread = 25.0
	material.initial_velocity_min = 8.0
	material.initial_velocity_max = 18.0
	material.gravity = Vector3(3.0, 12.0, 0.0)
	material.scale_min = 0.6
	material.scale_max = 1.1
	petals.process_material = material
	parent.add_child(petals)
