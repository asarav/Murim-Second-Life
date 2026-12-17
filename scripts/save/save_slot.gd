class_name SaveSlot
extends RefCounted

const SCHEMA_VERSION: int = 4
const SLOT_KEYS: Array[String] = [
	"schema_version",
	"current_character",
	"current_timeline",
	"persistent_legacy",
	"settings",
	"metadata",
]
const CharacterStateModel = preload("res://scripts/character/character_state.gd")
const TimelineStateModel = preload("res://scripts/timeline/timeline_state.gd")
const LegacyStateModel = preload("res://scripts/legacy/legacy_state.gd")

var current_character: Dictionary = {}
var current_timeline: Dictionary = {}
var persistent_legacy: Dictionary = {}
var settings: Dictionary = {}
var metadata: Dictionary = {}

static func from_character_state(character: CharacterState) -> SaveSlot:
	if character == null:
		push_error("Cannot create a save slot without current-character state.")
		return null
	var slot := SaveSlot.new()
	slot.current_character = character.to_save_record()
	return slot

static func from_record(record: Dictionary) -> SaveSlot:
	var error_message := validate_record(record)
	if not error_message.is_empty():
		push_error("Invalid save slot: %s" % error_message)
		return null

	var slot_record := _migrate_record(record)
	var slot := SaveSlot.new()
	slot.current_character = slot_record["current_character"].duplicate(true)
	slot.current_timeline = slot_record["current_timeline"].duplicate(true)
	slot.persistent_legacy = slot_record["persistent_legacy"].duplicate(true)
	slot.settings = slot_record["settings"].duplicate(true)
	slot.metadata = slot_record["metadata"].duplicate(true)
	return slot

static func validate_record(record: Dictionary) -> String:
	if _is_character_only_record(record):
		var migrated_character := CharacterStateModel.migrate_record(record)
		var character_error := CharacterStateModel.validate_save_record(migrated_character)
		if not character_error.is_empty():
			return "legacy character record cannot be migrated: %s" % character_error
		return _validate_slot_record(_migrate_character_only_record(record))
	return _validate_slot_record(_migrate_record(record))

func to_save_record() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"current_character": current_character.duplicate(true),
		"current_timeline": current_timeline.duplicate(true),
		"persistent_legacy": persistent_legacy.duplicate(true),
		"settings": settings.duplicate(true),
		"metadata": metadata.duplicate(true),
	}

static func _validate_slot_record(record: Dictionary) -> String:
	if not _has_exact_keys(record, SLOT_KEYS):
		return "save slot has missing or unsupported fields"
	if not _is_integral_number(record["schema_version"]) \
	or int(record["schema_version"]) != SCHEMA_VERSION:
		return "unsupported save-slot schema version"
	if not record["current_character"] is Dictionary:
		return "current_character must be an object"
	var character_error := CharacterStateModel.validate_save_record(record["current_character"])
	if not character_error.is_empty():
		return "current_character is invalid: %s" % character_error
	for domain_id in ["current_timeline", "persistent_legacy", "settings", "metadata"]:
		if not record[domain_id] is Dictionary:
			return "%s must be an object" % domain_id
	var timeline_error := TimelineStateModel.validate_record(record["current_timeline"])
	if not timeline_error.is_empty():
		return "current_timeline is invalid: %s" % timeline_error
	var legacy_error := LegacyStateModel.validate_record(record["persistent_legacy"])
	if not legacy_error.is_empty():
		return "persistent_legacy is invalid: %s" % legacy_error
	return ""

static func _is_character_only_record(record: Dictionary) -> bool:
	return record.has("id") and record.has("attributes") and not record.has("current_character")

static func _migrate_record(record: Dictionary) -> Dictionary:
	if _is_character_only_record(record):
		return _migrate_character_only_record(record)
	if _is_integral_number(record.get("schema_version")) \
	and _has_exact_keys(record, SLOT_KEYS):
		var version := int(record["schema_version"])
		if version in [1, 2, 3]:
			var migrated := record.duplicate(true)
			migrated["schema_version"] = SCHEMA_VERSION
			if record["current_character"] is Dictionary:
				migrated["current_character"] = CharacterStateModel.migrate_record(
					record["current_character"]
				)
			if record["current_timeline"] is Dictionary:
				migrated["current_timeline"] = TimelineStateModel.migrate_record(
					record["current_timeline"]
				)
			if record["persistent_legacy"] is Dictionary:
				migrated["persistent_legacy"] = LegacyStateModel.migrate_record(
					record["persistent_legacy"]
				)
			return migrated
	return record.duplicate(true)

static func _migrate_character_only_record(record: Dictionary) -> Dictionary:
	if not _is_character_only_record(record):
		return record.duplicate(true)
	return {
		"schema_version": SCHEMA_VERSION,
		"current_character": CharacterStateModel.migrate_record(record),
		"current_timeline": {},
		"persistent_legacy": {},
		"settings": {},
		"metadata": {},
	}

static func _has_exact_keys(record: Dictionary, expected_keys: Array) -> bool:
	if record.size() != expected_keys.size():
		return false
	for key in expected_keys:
		if not record.has(key):
			return false
	return true

static func _is_integral_number(value: Variant) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var numeric_value: float = float(value)
	return numeric_value == floorf(numeric_value)
