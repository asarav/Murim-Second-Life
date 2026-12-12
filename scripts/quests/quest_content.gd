class_name QuestContent
extends RefCounted

const QuestRules = preload("res://scripts/quests/quest_rules.gd")

static func load_quest(quest_id: StringName) -> Dictionary:
	var path := "res://data/quests/%s.json" % quest_id
	if not FileAccess.file_exists(path):
		push_error("Missing quest definition: %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Unable to read quest definition: %s" % path)
		return {}
	var definition: Variant = JSON.parse_string(file.get_as_text())
	if not definition is Dictionary:
		push_error("Quest definition must be a JSON object: %s" % path)
		return {}
	if definition.get("id") != String(quest_id):
		push_error("Quest definition '%s' has an invalid ID." % path)
		return {}
	var validation_error := QuestRules.validate_quest_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid quest definition '%s': %s" % [path, validation_error])
		return {}
	return definition
