class_name TimelineState
extends RefCounted

const SCHEMA_VERSION: int = 3
const RECORD_KEYS: Array[String] = [
	"schema_version", "date", "quests", "relationships", "events", "shop_purchases",
]
const V2_RECORD_KEYS: Array[String] = [
	"schema_version", "date", "quests", "relationships", "events",
]
const DATE_KEYS: Array[String] = ["year", "month", "day"]
const EVENT_KEYS: Array[String] = ["day"]
const SHOP_PURCHASE_KEYS: Array[String] = ["day", "counts"]
const QUEST_STATES: Array[String] = ["active", "completed"]
const MONTHS_PER_YEAR: int = 12
const DAYS_PER_MONTH: int = 30
const DAYS_PER_YEAR: int = MONTHS_PER_YEAR * DAYS_PER_MONTH
const START_DATE: Dictionary = {"year": 1, "month": 1, "day": 1}

var date: Dictionary = START_DATE.duplicate()
var quests: Dictionary = {}
var relationships: Dictionary = {}
var events: Dictionary = {}
var shop_purchases: Dictionary = {}

static func empty(start_date: Dictionary = {}) -> TimelineState:
	var state := TimelineState.new()
	if not start_date.is_empty():
		state.date = start_date.duplicate()
	return state

static func migrate_record(record: Dictionary) -> Dictionary:
	if record.is_empty():
		return {}
	if _is_integral_number(record.get("schema_version")) \
	and int(record["schema_version"]) == 1:
		if not _has_exact_keys(record, ["schema_version", "quests", "relationships"]):
			return record.duplicate(true)
		if not record["quests"] is Dictionary or not record["relationships"] is Dictionary:
			return record.duplicate(true)
		return {
			"schema_version": SCHEMA_VERSION,
			"date": START_DATE.duplicate(),
			"quests": record["quests"].duplicate(true),
			"relationships": record["relationships"].duplicate(true),
			"events": {},
			"shop_purchases": {},
		}
	if _is_integral_number(record.get("schema_version")) \
	and int(record["schema_version"]) == 2 \
	and _has_exact_keys(record, V2_RECORD_KEYS):
		var migrated := record.duplicate(true)
		migrated["schema_version"] = SCHEMA_VERSION
		migrated["shop_purchases"] = {}
		return migrated
	return record.duplicate(true)

static func from_record(record: Dictionary) -> TimelineState:
	var candidate := migrate_record(record)
	var error_message := validate_record(candidate)
	if not error_message.is_empty():
		push_error("Invalid timeline save record: %s" % error_message)
		return null
	var state := TimelineState.new()
	if candidate.is_empty():
		return state
	var saved_date: Dictionary = candidate["date"]
	state.date = {
		"year": int(saved_date["year"]),
		"month": int(saved_date["month"]),
		"day": int(saved_date["day"]),
	}
	state.quests = candidate["quests"].duplicate(true)
	state.relationships = candidate["relationships"].duplicate(true)
	state.events = {}
	for event_id in candidate["events"]:
		state.events[String(event_id)] = {"day": int(candidate["events"][event_id]["day"])}
	state.shop_purchases = {}
	for shop_id in candidate["shop_purchases"]:
		var entry: Dictionary = candidate["shop_purchases"][shop_id]
		var counts: Dictionary = {}
		for item_id in entry["counts"]:
			counts[String(item_id)] = int(entry["counts"][item_id])
		state.shop_purchases[String(shop_id)] = {"day": int(entry["day"]), "counts": counts}
	return state

static func validate_record(record: Dictionary) -> String:
	if record.is_empty():
		return ""
	if not _has_exact_keys(record, RECORD_KEYS):
		return "timeline record has missing or unsupported fields"
	if not _is_integral_number(record["schema_version"]) \
	or int(record["schema_version"]) != SCHEMA_VERSION:
		return "unsupported timeline schema version"
	var date_error := validate_date(record["date"])
	if not date_error.is_empty():
		return "timeline date is invalid: %s" % date_error
	var quest_records: Variant = record["quests"]
	if not quest_records is Dictionary:
		return "timeline quests must be an object"
	for quest_id in quest_records:
		if not _is_nonempty_string(quest_id) or not quest_records[quest_id] is Dictionary:
			return "timeline quests must map stable IDs to objects"
		var quest_record: Dictionary = quest_records[quest_id]
		if not _has_exact_keys(quest_record, ["state"]) \
		and not _has_exact_keys(quest_record, ["state", "outcome"]):
			return "timeline quest record has missing or unsupported fields"
		if not _is_nonempty_string(quest_record["state"]) \
		or not QUEST_STATES.has(quest_record["state"]):
			return "timeline quest state is unsupported"
		if quest_record["state"] == "completed":
			if not quest_record.has("outcome") or not _is_nonempty_string(quest_record["outcome"]):
				return "completed quests must record an outcome"
		elif quest_record.has("outcome"):
			return "unsettled quests must not record an outcome"
	var relationship_records: Variant = record["relationships"]
	if not relationship_records is Dictionary:
		return "timeline relationships must be an object"
	for npc_id in relationship_records:
		if not _is_nonempty_string(npc_id) or not _is_integral_number(relationship_records[npc_id]):
			return "relationships must map stable NPC IDs to integer values"
	var event_records: Variant = record["events"]
	if not event_records is Dictionary:
		return "timeline events must be an object"
	for event_id in event_records:
		if not _is_nonempty_string(event_id) or not event_records[event_id] is Dictionary:
			return "timeline events must map stable IDs to objects"
		var event_record: Dictionary = event_records[event_id]
		if not _has_exact_keys(event_record, EVENT_KEYS):
			return "timeline event record has missing or unsupported fields"
		if not _is_integral_number(event_record["day"]) or int(event_record["day"]) < 0:
			return "timeline event day must be a non-negative integer"
	var purchase_records: Variant = record["shop_purchases"]
	if not purchase_records is Dictionary:
		return "timeline shop_purchases must be an object"
	for shop_id in purchase_records:
		if not _is_nonempty_string(shop_id) or not purchase_records[shop_id] is Dictionary:
			return "timeline shop_purchases must map stable shop IDs to objects"
		var purchase: Dictionary = purchase_records[shop_id]
		if not _has_exact_keys(purchase, SHOP_PURCHASE_KEYS):
			return "timeline shop purchase record has missing or unsupported fields"
		if not _is_integral_number(purchase["day"]) or int(purchase["day"]) < 0:
			return "timeline shop purchase day must be a non-negative integer"
		if not purchase["counts"] is Dictionary:
			return "timeline shop purchase counts must be an object"
		for item_id in purchase["counts"]:
			if not _is_nonempty_string(item_id) \
			or not _is_integral_number(purchase["counts"][item_id]) \
			or int(purchase["counts"][item_id]) < 1:
				return "timeline shop purchase counts must map item IDs to positive integers"
	return ""

static func validate_date(value: Variant) -> String:
	if not value is Dictionary or not _has_exact_keys(value, DATE_KEYS):
		return "date must provide year, month, and day"
	for key in DATE_KEYS:
		if not _is_integral_number(value[key]):
			return "date fields must be integers"
	if int(value["year"]) < 1:
		return "year must be at least 1"
	if int(value["month"]) < 1 or int(value["month"]) > MONTHS_PER_YEAR:
		return "month must be between 1 and %d" % MONTHS_PER_YEAR
	if int(value["day"]) < 1 or int(value["day"]) > DAYS_PER_MONTH:
		return "day must be between 1 and %d" % DAYS_PER_MONTH
	return ""

static func total_days(value: Dictionary) -> int:
	return (
		(int(value["year"]) - 1) * DAYS_PER_YEAR
		+ (int(value["month"]) - 1) * DAYS_PER_MONTH
		+ (int(value["day"]) - 1)
	)

static func date_from_days(total: int) -> Dictionary:
	var safe_total: int = maxi(total, 0)
	var year_offset := int(safe_total / DAYS_PER_YEAR)
	var day_of_year := safe_total - year_offset * DAYS_PER_YEAR
	var month_offset := int(day_of_year / DAYS_PER_MONTH)
	var day_offset := day_of_year - month_offset * DAYS_PER_MONTH
	return {
		"year": year_offset + 1,
		"month": month_offset + 1,
		"day": day_offset + 1,
	}

func to_save_record() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"date": date.duplicate(true),
		"quests": quests.duplicate(true),
		"relationships": relationships.duplicate(true),
		"events": events.duplicate(true),
		"shop_purchases": shop_purchases.duplicate(true),
	}

func advance_days(days: int) -> void:
	if days <= 0:
		return
	date = date_from_days(total_days(date) + days)

func date_text() -> String:
	return "%d年%d月%d日" % [
		int(date.get("year", 1)),
		int(date.get("month", 1)),
		int(date.get("day", 1)),
	]

func has_event(event_id: StringName) -> bool:
	return events.has(String(event_id))

func record_event(event_id: StringName) -> void:
	if event_id.is_empty():
		return
	events[String(event_id)] = {"day": total_days(date)}

func quest_state(quest_id: StringName) -> StringName:
	var quest_record: Variant = quests.get(String(quest_id))
	if not quest_record is Dictionary:
		return &"not_started"
	return StringName(quest_record.get("state", "not_started"))

func quest_outcome(quest_id: StringName) -> String:
	var quest_record: Variant = quests.get(String(quest_id))
	if not quest_record is Dictionary or quest_record.get("state") != "completed":
		return ""
	return String(quest_record.get("outcome", ""))

func relationship(npc_id: StringName) -> int:
	return int(relationships.get(String(npc_id), 0))

func add_relationship(npc_id: StringName, change: int) -> void:
	var key := String(npc_id)
	relationships[key] = int(relationships.get(key, 0)) + change

## Purchases made today at one shop. Yesterday's counts restock at midnight.
func shop_purchase_count(shop_id: StringName, item_id: StringName) -> int:
	var entry: Variant = shop_purchases.get(String(shop_id))
	if not entry is Dictionary:
		return 0
	if int(entry.get("day", -1)) != total_days(date):
		return 0
	return int(entry.get("counts", {}).get(String(item_id), 0))

func record_shop_purchase(shop_id: StringName, item_id: StringName, quantity: int) -> void:
	if shop_id.is_empty() or item_id.is_empty() or quantity <= 0:
		return
	var today := total_days(date)
	var entry: Variant = shop_purchases.get(String(shop_id))
	var counts: Dictionary = {}
	if entry is Dictionary and int(entry.get("day", -1)) == today:
		counts = entry.get("counts", {}).duplicate(true)
	counts[String(item_id)] = int(counts.get(String(item_id), 0)) + quantity
	shop_purchases[String(shop_id)] = {"day": today, "counts": counts}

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

static func _is_nonempty_string(value: Variant) -> bool:
	return typeof(value) == TYPE_STRING and not value.is_empty()
