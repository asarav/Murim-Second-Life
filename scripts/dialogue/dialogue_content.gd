class_name DialogueContent
extends RefCounted

const DialogueRules = preload("res://scripts/dialogue/dialogue_rules.gd")

static func load_definition(dialogue_id: StringName) -> Dictionary:
	var path := "res://data/dialogue/%s.json" % dialogue_id
	if not FileAccess.file_exists(path):
		push_error("Missing dialogue definition: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Unable to read dialogue definition: %s" % path)
		return {}
	var definition: Variant = JSON.parse_string(file.get_as_text())
	if not definition is Dictionary:
		push_error("Dialogue definition must be a JSON object: %s" % path)
		return {}
	if definition.get("id") != String(dialogue_id):
		push_error("Dialogue definition '%s' has an invalid ID." % path)
		return {}
	var validation_error := DialogueRules.validate_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid dialogue definition '%s': %s" % [path, validation_error])
		return {}
	return definition
