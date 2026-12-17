class_name StatusContent
extends RefCounted

const StatusRules = preload("res://scripts/status/status_rules.gd")
const JsonRecord = preload("res://scripts/content/json_record.gd")

static func load_definition(status_id: StringName) -> Dictionary:
	var path := "res://data/status_effects/%s.json" % status_id
	var definition := JsonRecord.load_object(path, String(status_id), "Status effect definition")
	if definition.is_empty():
		return {}
	var validation_error := StatusRules.validate_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid status effect definition '%s': %s" % [path, validation_error])
		return {}
	var normalized := definition.duplicate(true)
	normalized["schema_version"] = int(normalized["schema_version"])
	normalized["duration"] = int(normalized["duration"])
	var effects: Dictionary = normalized["effects"]
	for key in ["incoming_damage_percent", "outgoing_damage", "turn_damage"]:
		if effects.has(key):
			effects[key] = int(effects[key])
	return normalized

static func load_all() -> Dictionary:
	var definitions: Dictionary = {}
	var directory := DirAccess.open("res://data/status_effects")
	if directory == null:
		push_error("Missing status effect content directory: res://data/status_effects")
		return definitions
	var file_names: Array[String] = []
	directory.list_dir_begin()
	var file_name := directory.get_next()
	while not file_name.is_empty():
		if not directory.current_is_dir() and file_name.ends_with(".json"):
			file_names.append(file_name)
		file_name = directory.get_next()
	directory.list_dir_end()
	file_names.sort()
	for entry in file_names:
		var status_id := entry.left(entry.length() - 5)
		var definition := load_definition(StringName(status_id))
		if not definition.is_empty():
			definitions[status_id] = definition
	return definitions
