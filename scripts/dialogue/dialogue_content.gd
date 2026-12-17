class_name DialogueContent
extends RefCounted

const DialogueRules = preload("res://scripts/dialogue/dialogue_rules.gd")
const JsonRecord = preload("res://scripts/content/json_record.gd")


static func load_definition(dialogue_id: StringName) -> Dictionary:
	var path := "res://data/dialogue/%s.json" % dialogue_id
	var definition := JsonRecord.load_object(path, String(dialogue_id), "Dialogue definition")
	if definition.is_empty():
		return {}
	var validation_error := DialogueRules.validate_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid dialogue definition '%s': %s" % [path, validation_error])
		return {}
	return definition
