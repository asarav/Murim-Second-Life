class_name EventContent
extends RefCounted

const EventRules = preload("res://scripts/events/event_rules.gd")
const JsonRecord = preload("res://scripts/content/json_record.gd")


static func load_definition(event_id: StringName) -> Dictionary:
	var path := "res://data/events/%s.json" % event_id
	var definition := JsonRecord.load_object(path, String(event_id), "Event definition")
	if definition.is_empty():
		return {}
	var validation_error := EventRules.validate_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid event definition '%s': %s" % [path, validation_error])
		return {}
	return definition


static func load_all() -> Array:
	var definitions: Array = []
	var directory := DirAccess.open("res://data/events")
	if directory == null:
		push_error("Missing event content directory: res://data/events")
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
		var event_id := entry.left(entry.length() - 5)
		var definition := load_definition(StringName(event_id))
		if not definition.is_empty():
			definitions.append(definition)
	return definitions
