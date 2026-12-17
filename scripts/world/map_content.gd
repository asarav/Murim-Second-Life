class_name MapContent
extends RefCounted

const JsonRecord = preload("res://scripts/content/json_record.gd")
const MAP_FOLDER := "res://data/world/"
const TILE_SIZE := 16
# Terrain classes are painted by the continuous ground plates; the retired
# 16 px tile atlas no longer exists, so the legend names what is drawn.
const TERRAIN_NAMES := ["empty", "grass", "dirt", "road", "stone", "yard", "water"]

static func load_map(map_id: StringName) -> Dictionary:
	var path := "%s%s.json" % [MAP_FOLDER, map_id]
	var parsed := JsonRecord.load_object(path, String(map_id), "Map file")
	if parsed.is_empty():
		return {}
	var problems := validate_definition(parsed)
	if not problems.is_empty():
		for problem in problems:
			push_error("%s: %s" % [map_id, problem])
		return {}
	return parsed

static func validate_definition(definition: Dictionary) -> Array[String]:
	var problems: Array[String] = []
	if int(definition.get("schema_version", 0)) != 1:
		problems.append("unsupported schema_version")
	for key in ["id", "name", "legend", "rows", "spawns", "collision"]:
		if not definition.has(key):
			problems.append("missing %s" % key)
	if not problems.is_empty():
		return problems
	var width := int(definition.get("width", 0))
	var height := int(definition.get("height", 0))
	if width <= 0 or height <= 0:
		problems.append("width and height must be positive")
	var rows: Array = definition["rows"]
	if rows.size() != height:
		problems.append("rows count %d does not match height %d" % [rows.size(), height])
	var legend: Dictionary = definition["legend"]
	for index_row in range(rows.size()):
		var row := String(rows[index_row])
		if row.length() != width:
			problems.append("row %d has %d cells, expected %d" % [index_row, row.length(), width])
		for column in range(row.length()):
			var letter := row[column]
			if not legend.has(letter):
				problems.append("row %d uses unknown terrain letter '%s'" % [index_row, letter])
				break
	for letter in legend:
		var terrain := String(legend[letter])
		if not TERRAIN_NAMES.has(terrain):
			problems.append("legend '%s' points at unknown terrain '%s'" % [letter, terrain])
	var spawns: Dictionary = definition["spawns"]
	if spawns.is_empty():
		problems.append("at least one spawn is required")
	for spawn_id in spawns:
		var point: Variant = spawns[spawn_id]
		if not point is Array or point.size() != 2:
			problems.append("spawn '%s' must be [x, y]" % spawn_id)
			continue
		if not _inside(float(point[0]), float(point[1]), width, height):
			problems.append("spawn '%s' sits outside the map" % spawn_id)
	for entry in definition.get("npcs", []):
		if not entry is Dictionary:
			problems.append("npc entry must be an object")
			continue
		if not entry.has("id") or not entry.has("x") or not entry.has("y"):
			problems.append("npc entries need id, x and y")
		elif not _inside(float(entry["x"]), float(entry["y"]), width, height):
			problems.append("npc '%s' sits outside the map" % entry.get("id", "?"))
	for entry in definition.get("enemies", []):
		if not entry is Dictionary:
			problems.append("enemy entry must be an object")
			continue
		if not entry.has("id") or not entry.has("x") or not entry.has("y"):
			problems.append("enemy entries need id, x and y")
		elif not _inside(float(entry["x"]), float(entry["y"]), width, height):
			problems.append("enemy '%s' sits outside the map" % entry.get("id", "?"))
	for entry in definition.get("props", []):
		if not entry is Dictionary or not entry.has("kind"):
			problems.append("prop entries need a kind")
		elif not _inside(float(entry.get("x", -1)), float(entry.get("y", -1)), width, height):
			problems.append("prop '%s' sits outside the map" % entry.get("kind", "?"))
	for entry in definition.get("lights", []):
		if not entry is Dictionary or not _inside(float(entry.get("x", -1)),
				float(entry.get("y", -1)), width, height):
			problems.append("a light sits outside the map")
	return problems

static func _inside(x: float, y: float, width: int, height: int) -> bool:
	return x >= 0.0 and y >= 0.0 and x <= width * TILE_SIZE and y <= height * TILE_SIZE
