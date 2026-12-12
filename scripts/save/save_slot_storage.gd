class_name SaveSlotStorage
extends RefCounted

const DEFAULT_PATH: String = "user://murim_save_slot_1.json"

static func save_slot(slot: SaveSlot, path: String = DEFAULT_PATH) -> Dictionary:
	if slot == null:
		return _failure("No save slot was provided.")
	var record := slot.to_save_record()
	var validation_error := SaveSlot.validate_record(record)
	if not validation_error.is_empty():
		return _failure("Save slot is invalid: %s" % validation_error)

	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return _failure("Unable to open save file for writing: %s" % error_string(FileAccess.get_open_error()))
	file.store_string(JSON.stringify(record, "\t"))
	file.flush()
	var write_error := file.get_error()
	file.close()
	if write_error != OK:
		return _failure("Unable to write save file: %s" % error_string(write_error))
	return {"success": true, "message": "Game saved."}

static func load_slot(path: String = DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _failure("Save file does not exist.")
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _failure("Unable to open save file: %s" % error_string(FileAccess.get_open_error()))

	var parser := JSON.new()
	var parse_error := parser.parse(file.get_as_text())
	file.close()
	if parse_error != OK:
		return _failure(
			"Save file JSON is invalid at line %d: %s"
			% [parser.get_error_line(), parser.get_error_message()]
		)
	if not parser.data is Dictionary:
		return _failure("Save file root must be a JSON object.")

	var record: Dictionary = parser.data
	var validation_error := SaveSlot.validate_record(record)
	if not validation_error.is_empty():
		return _failure("Save file is invalid: %s" % validation_error)
	var slot := SaveSlot.from_record(record)
	if slot == null:
		return _failure("Save file could not be loaded.")
	return {"success": true, "message": "Game loaded.", "slot": slot}

static func _failure(message: String) -> Dictionary:
	return {"success": false, "message": message}
