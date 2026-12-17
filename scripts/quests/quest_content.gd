class_name QuestContent
extends RefCounted

const QuestRules = preload("res://scripts/quests/quest_rules.gd")
const JsonRecord = preload("res://scripts/content/json_record.gd")


static func load_quest(quest_id: StringName) -> Dictionary:
	var path := "res://data/quests/%s.json" % quest_id
	var definition := JsonRecord.load_object(path, String(quest_id), "Quest definition")
	if definition.is_empty():
		return {}
	var validation_error := QuestRules.validate_quest_definition(definition)
	if not validation_error.is_empty():
		push_error("Invalid quest definition '%s': %s" % [path, validation_error])
		return {}
	return definition
