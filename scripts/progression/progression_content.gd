class_name ProgressionContent
extends RefCounted

const ProgressionRules = preload("res://scripts/progression/progression_rules.gd")
const SUPPORTED_SCHEMA_VERSION: int = 1

static func load_breakthrough_definition(breakthrough_id: StringName) -> Dictionary:
	var path := "res://data/breakthroughs/%s.json" % breakthrough_id
	if not FileAccess.file_exists(path):
		push_error("Missing breakthrough definition: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Unable to read breakthrough definition: %s" % path)
		return {}
	var definition: Variant = JSON.parse_string(file.get_as_text())
	if not definition is Dictionary:
		push_error("Breakthrough definition must be a JSON object: %s" % path)
		return {}
	if definition.get("schema_version") != SUPPORTED_SCHEMA_VERSION \
	or definition.get("id") != String(breakthrough_id):
		push_error("Breakthrough definition '%s' has an invalid schema version or ID." % path)
		return {}
	var validation_error := ProgressionRules.validate_breakthrough_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid breakthrough definition '%s': %s" % [path, validation_error])
		return {}
	return definition
