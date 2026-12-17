class_name ProgressionContent
extends RefCounted

const ProgressionRules = preload("res://scripts/progression/progression_rules.gd")
const JsonRecord = preload("res://scripts/content/json_record.gd")


static func load_breakthrough_definition(breakthrough_id: StringName) -> Dictionary:
	var path := "res://data/breakthroughs/%s.json" % breakthrough_id
	var definition := JsonRecord.load_object(path, String(breakthrough_id),
		"Breakthrough definition")
	if definition.is_empty():
		return {}
	var validation_error := ProgressionRules.validate_breakthrough_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid breakthrough definition '%s': %s" % [path, validation_error])
		return {}
	return definition
