class_name WorldBuilder
extends RefCounted

const GROUND_PLATE := "res://assets/backdrops/village_ground.png"
const GLOW := "res://assets/fx/glow.png"
const PETAL := "res://assets/fx/petal.png"

static func build(parent: Node2D, definition: Dictionary) -> Dictionary:
	parent.y_sort_enabled = true
	if definition.get("id", "") == "village":
		var plate := Sprite2D.new()
		plate.name = "VillageGround"
		plate.texture = load(GROUND_PLATE)
		plate.centered = false
		# The plate is painted at 2x for crisp detail; draw it at half size so
		# its stones and ruts match the 16 px world tiles and the props.
		plate.scale = Vector2(0.5, 0.5)
		# Halving a nearest-filtered plate drops every other texel and shows a
		# grid, so filter the ground smoothly. Props stay crisp and nearest.
		plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		plate.z_index = -10
		parent.add_child(plate)

	if definition.get("id", "") == "inn":
		_add_inn_overlays(parent)
	var prop_count := 0
	for entry in definition.get("props", []):
		var kind := String(entry.get("kind", ""))
		var at := Vector2(float(entry["x"]), float(entry["y"]))
		var scenery_frames := 4 if kind == "decal_grass" else 3 if kind == "blossom_tree" else 0
		var texture: Texture2D = null
		var size := Vector2.ZERO
		if scenery_frames == 0:
			texture = load("res://assets/props/%s.png" % kind) as Texture2D
			if texture == null:
				push_warning("Unknown prop '%s' in map '%s'." % [kind, definition.get("id", "?")])
				continue
			size = texture.get_size()
		else:
			var sheet := "res://assets/scenery/%s.png" % ("grass" if kind == "decal_grass" else "tree")
			size = Scenery.frame_size(sheet, scenery_frames)
		var flat := kind.begins_with("decal_") or kind in ["floor_rug", "house"]
		var width := size.x
		var height := size.y
		if not flat and kind != "counter":
			var shadow := Sprite2D.new()
			shadow.texture = load("res://assets/characters/shadow.png")
			shadow.centered = false
			var spread := maxf(1.0, width / 40.0)
			shadow.offset = Vector2(-20.0 * spread, -8.0)
			shadow.scale = Vector2(spread, 0.8)
			shadow.modulate = Color(1.0, 1.0, 1.0, 0.45)
			shadow.position = at
			shadow.z_index = -1
			parent.add_child(shadow)
		var sprite: Node2D
		if kind == "decal_grass":
			var grass := Scenery.swaying("res://assets/scenery/grass.png", 4, 7.0,
				2.0, 2.8, float(at.x + at.y) * 0.05)
			grass.frame = int(abs(at.x * 7.0 + at.y)) % 4
			grass.centered = false
			grass.offset = Vector2(-width * 0.5, -height)
			grass.position = at
			grass.z_index = -4
			sprite = grass
		elif kind == "blossom_tree":
			var tree := Scenery.swaying("res://assets/scenery/tree.png", 3, 2.0,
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
		light.energy = float(entry.get("energy", 1.0))
		light.texture_scale = float(entry.get("radius", 64)) / 48.0
		light.position = Vector2(float(entry["x"]), float(entry["y"]))
		light.shadow_enabled = false
		light.set_script(LightFlicker)
		light.set("base_energy", light.energy)
		lights.add_child(light)
		light_count += 1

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
		# A little larger than the map's water footprint so the drawn pond edge
		# lands on grass and no backdrop shows at the corners of the hole.
		water.scale = Vector2((float(area["w"]) + 16.0) / 64.0,
			(float(area["h"]) + 12.0) / 32.0)
		water.z_index = -7
		# Lift the drawn water out of the warm scene grade so it still reads as water.
		water.modulate = Color(1.25, 1.35, 1.55)
		parent.add_child(water)
		effect_count += 1
	for entry in definition.get("effects", []):
		var kind := String(entry.get("kind", ""))
		var texture := load("res://assets/fx/%s.png" % kind) as Texture2D
		if texture == null:
			continue
		var sprite := Sprite2D.new()
		sprite.texture = texture
		sprite.position = Vector2(float(entry["x"]), float(entry["y"]))
		sprite.scale = Vector2.ONE * float(entry.get("scale", 1.0))
		sprite.modulate.a = float(entry.get("alpha", 0.5))
		sprite.z_index = -6 if kind == "moon_pool" else 4
		parent.add_child(sprite)
		effect_count += 1

	var backdrop_layers := 0
	if definition.get("id", "") == "village":
		var backdrop := VillageBackdrop.new()
		backdrop.name = "Backdrop"
		parent.add_child(backdrop)
		var clouds := CloudLayer.new()
		clouds.name = "CloudLayer"
		parent.add_child(clouds)
		backdrop_layers = backdrop.layer_count()
		_add_petals(parent)
		_add_motes(parent)

	return {"props": prop_count, "lights": light_count,
		"npcs": definition.get("npcs", []).size(), "effects": effect_count,
		"backdrop": backdrop_layers}

static func _add_inn_overlays(parent: Node2D) -> void:
	var ceiling := Sprite2D.new()
	ceiling.name = "InnCeiling"
	ceiling.texture = load("res://assets/backdrops/inn_ceiling.png")
	ceiling.centered = false
	ceiling.position = Vector2(0.0, 0.0)
	ceiling.z_index = -10
	parent.add_child(ceiling)
	var wall := Sprite2D.new()
	wall.name = "InnWall"
	wall.texture = load("res://assets/backdrops/inn_wall.png")
	wall.centered = false
	wall.position = Vector2(0.0, 112.0)
	wall.z_index = -9
	parent.add_child(wall)
	var floor := Sprite2D.new()
	floor.name = "InnFloor"
	floor.texture = load("res://assets/backdrops/inn_floor.png")
	floor.centered = false
	floor.position = Vector2(0.0, 224.0)
	floor.z_index = -9
	parent.add_child(floor)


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
		if kind == "decal_grass":
			var grass := Scenery.swaying("res://assets/scenery/grass.png", 4, 7.0,
				2.0, 2.8, float(at.x + at.y) * 0.07)
			grass.frame = int(abs(at.x * 13.0 + at.y)) % 4
			grass.centered = false
			grass.offset = Vector2(-48.0, -48.0)
			grass.position = at
			grass.z_index = -4
			sprite = grass
		else:
			var texture := load("res://assets/props/%s.png" % kind) as Texture2D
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

static func _add_petals(parent: Node2D) -> void:
	var petals := GPUParticles2D.new()
	petals.name = "Petals"
	petals.amount = 18
	petals.lifetime = 7.0
	petals.preprocess = 3.0
	petals.texture = load(PETAL)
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
