class_name EncounterRules
extends RefCounted

## Random encounters in tall-grass zones. The roll is deterministic for a given
## RandomNumberGenerator state, so tests and playtests can pin the seed.

static func zone_at(definition: Dictionary, position: Vector2) -> Dictionary:
	for zone in definition.get("encounter_zones", []):
		if not zone is Dictionary:
			continue
		var rect: Array = zone.get("rect", [])
		if rect.size() != 4:
			continue
		var area := Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
		if area.has_point(position):
			return zone
	return {}

static func roll(zone: Dictionary, rng: RandomNumberGenerator) -> StringName:
	if zone.is_empty() or rng == null:
		return &""
	var chance := int(zone.get("step_chance_percent", 0))
	if chance <= 0:
		return &""
	if rng.randi_range(1, 100) > chance:
		return &""
	var table: Array = zone.get("table", [])
	var total_weight := 0
	for entry in table:
		if entry is Dictionary:
			total_weight += maxi(0, int(entry.get("weight", 0)))
	if total_weight <= 0:
		return &""
	var pick := rng.randi_range(1, total_weight)
	for entry in table:
		if not entry is Dictionary:
			continue
		pick -= maxi(0, int(entry.get("weight", 0)))
		if pick <= 0:
			return StringName(entry.get("encounter_id", ""))
	return &""

static func validate_zone(zone: Dictionary) -> String:
	for key in ["id", "rect", "step_chance_percent", "grace_steps", "table"]:
		if not zone.has(key):
			return "encounter zone is missing '%s'" % key
	var rect: Variant = zone["rect"]
	if not rect is Array or rect.size() != 4:
		return "encounter zone rect must be [x, y, w, h]"
	for value in rect:
		if not (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT):
			return "encounter zone rect must be numeric"
	var chance: Variant = zone["step_chance_percent"]
	if not (typeof(chance) == TYPE_INT or typeof(chance) == TYPE_FLOAT) \
	or int(chance) < 1 or int(chance) > 100:
		return "encounter zone chance must be between 1 and 100"
	var grace: Variant = zone["grace_steps"]
	if not (typeof(grace) == TYPE_INT or typeof(grace) == TYPE_FLOAT) or int(grace) < 0:
		return "encounter zone grace_steps must be non-negative"
	var table: Variant = zone["table"]
	if not table is Array or table.is_empty():
		return "encounter zone table must be a non-empty list"
	for entry in table:
		if not entry is Dictionary or not entry.has("encounter_id") or not entry.has("weight"):
			return "encounter zone table entries need encounter_id and weight"
		if int(entry["weight"]) < 1:
			return "encounter zone weights must be positive"
	return ""
