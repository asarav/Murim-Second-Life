class_name JsonRecord
extends RefCounted

## Reads one authored JSON object from disk and checks its identity.
## Content loaders keep their own domain validation; this only covers the
## shared file, JSON, ID and schema checks.

const DEFAULT_SCHEMA_VERSION: int = 1


static func load_data(folder: String, record_id: StringName, label: String,
		schema_version: int = DEFAULT_SCHEMA_VERSION) -> Dictionary:
	var path := "res://data/%s/%s.json" % [folder, record_id]
	return load_object(path, String(record_id), label, schema_version)


static func load_object(path: String, expected_id: String, label: String,
		schema_version: int = DEFAULT_SCHEMA_VERSION) -> Dictionary:
	var lower_label := label.to_lower()
	if not FileAccess.file_exists(path):
		push_error("Missing %s: %s" % [lower_label, path])
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Unable to read %s: %s" % [lower_label, path])
		return {}
	var text := file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("%s must be a JSON object: %s" % [label, path])
		return {}
	if parsed.get("id") != expected_id:
		push_error("%s '%s' has an invalid ID." % [label, path])
		return {}
	if schema_version > 0 and parsed.get("schema_version") != schema_version:
		push_error("%s '%s' has an invalid schema version." % [label, path])
		return {}
	return parsed
