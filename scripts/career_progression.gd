extends RefCounted
class_name CareerProgression
## Persistent offline career profile. Rewards are earned by finishing races.

const SAVE_PATH := "user://jg_blur_career.cfg"
const XP_PER_LEVEL := 250

var save_path := SAVE_PATH
var credits := 0
var experience := 0
var level := 1
var races_completed := 0
var victories := 0
var podiums := 0
var best_position := 0
var last_event := ""
var unlocked_items: Array[String] = ["body_street", "body_coupe", "paint_solid", "wheel_basic"]
var event_wins: Dictionary = {}

func _init() -> void:
	load_profile()

static func sanitize_counter(value: Variant, fallback: int = 0, maximum: int = 1000000000) -> int:
	var safe_maximum := maxi(0, maximum)
	var safe_fallback := clampi(fallback, 0, safe_maximum)
	if typeof(value) != TYPE_INT:
		return safe_fallback
	return clampi(int(value), 0, safe_maximum)

static func sanitize_level(value: Variant) -> int:
	if typeof(value) != TYPE_INT:
		return 1
	return clampi(int(value), 1, 1000000)

func _add_experience(amount: int) -> bool:
	var safe_amount := clampi(amount, 0, 1000000000)
	experience = mini(experience + safe_amount, 1000000000)
	var old_level := level
	while level < 1000000 and experience >= level * XP_PER_LEVEL:
		experience -= level * XP_PER_LEVEL
		level += 1
	return level > old_level

func load_profile() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	credits = sanitize_counter(config.get_value("career", "credits", 0))
	experience = sanitize_counter(config.get_value("career", "experience", 0))
	level = sanitize_level(config.get_value("career", "level", 1))
	races_completed = sanitize_counter(config.get_value("career", "races_completed", 0))
	victories = mini(sanitize_counter(config.get_value("career", "victories", 0)), races_completed)
	podiums = mini(sanitize_counter(config.get_value("career", "podiums", 0)), races_completed)
	best_position = sanitize_counter(config.get_value("career", "best_position", 0), 0, 64)
	last_event = sanitize_event_id(str(config.get_value("career", "last_event", "")))
	event_wins = sanitize_event_wins(config.get_value("career", "event_wins", {}))
	unlocked_items = sanitize_unlock_ids(config.get_value("career", "unlocked_items", ["body_street", "body_coupe", "paint_solid", "wheel_basic"]))

func sanitize_event_wins(value: Variant) -> Dictionary:
	var sanitized: Dictionary = {}
	if typeof(value) != TYPE_DICTIONARY:
		return sanitized
	for event_id in value.keys():
		if sanitized.size() >= 128:
			break
		if typeof(event_id) != TYPE_STRING:
			continue
		var key := sanitize_event_id(str(event_id))
		if key.is_empty():
			continue
		if typeof(value[event_id]) != TYPE_INT:
			continue
		var wins := int(value[event_id])
		if wins >= 0 and wins <= 1000000000:
			sanitized[key] = wins
	return sanitized

static func sanitize_event_id(value: String) -> String:
	var safe_id := value.strip_edges()
	if safe_id.is_empty() or safe_id.length() > 64:
		return ""
	for character in safe_id:
		var code := character.unicode_at(0)
		var valid := (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or character in ["_", "-", "."]
		if not valid:
			return ""
	return safe_id

static func sanitize_unlock_ids(value: Variant) -> Array[String]:
	var sanitized: Array[String] = ["body_street", "body_coupe", "paint_solid", "wheel_basic"]
	if typeof(value) != TYPE_ARRAY:
		return sanitized
	for raw_id in value:
		if typeof(raw_id) != TYPE_STRING:
			continue
		var item_id := sanitize_event_id(str(raw_id))
		if item_id.is_empty() or sanitized.has(item_id):
			continue
		if sanitized.size() >= 128:
			break
		sanitized.append(item_id)
	return sanitized

static func sanitize_race_result(position: Variant, total_racers: Variant) -> Dictionary:
	if typeof(position) != TYPE_INT or typeof(total_racers) != TYPE_INT:
		return {"ok": false, "reason": "invalid_race_result"}
	var safe_total := int(total_racers)
	var safe_position := int(position)
	if safe_total < 1 or safe_total > 64 or safe_position < 1 or safe_position > safe_total:
		return {"ok": false, "reason": "invalid_race_result"}
	return {"ok": true, "position": safe_position, "total": safe_total}

static func should_record_event_win(history: Variant, event_id: String) -> bool:
	if typeof(history) != TYPE_DICTIONARY:
		return false
	var safe_event_id := sanitize_event_id(event_id)
	if safe_event_id.is_empty():
		return false
	return history.has(safe_event_id) or history.size() < 128


func record_race(position: int, total_racers: int, event_id: String) -> Dictionary:
	var validated_result := sanitize_race_result(position, total_racers)
	if not bool(validated_result.get("ok", false)):
		return validated_result
	var safe_total := int(validated_result["total"])
	var safe_position := int(validated_result["position"])
	var safe_event_id := sanitize_event_id(event_id)
	var reward_table := {
		1: {"credits": 500, "xp": 140},
		2: {"credits": 350, "xp": 105},
		3: {"credits": 250, "xp": 80}
	}
	var reward: Dictionary = reward_table.get(safe_position, {"credits": 120, "xp": 45})
	credits = mini(credits + int(reward["credits"]), 1000000000)
	var level_up := _add_experience(int(reward["xp"]))
	races_completed = mini(races_completed + 1, 1000000000)
	if safe_position == 1:
		victories = mini(victories + 1, 1000000000)
	if safe_position <= 3:
		podiums = mini(podiums + 1, 1000000000)
	if best_position == 0 or safe_position < best_position:
		best_position = safe_position
	last_event = safe_event_id
	if safe_position == 1 and should_record_event_win(event_wins, safe_event_id):
		event_wins[safe_event_id] = mini(int(event_wins.get(safe_event_id, 0)) + 1, 1000000000)
	save_profile()
	return {
		"ok": true,
		"position": safe_position,
		"total": safe_total,
		"credits": int(reward["credits"]),
		"xp": int(reward["xp"]),
		"level_up": level_up,
		"level": level
	}

func save_profile() -> void:
	var config := ConfigFile.new()
	config.set_value("career", "credits", credits)
	config.set_value("career", "experience", experience)
	config.set_value("career", "level", level)
	config.set_value("career", "races_completed", races_completed)
	config.set_value("career", "victories", victories)
	config.set_value("career", "podiums", podiums)
	config.set_value("career", "best_position", best_position)
	config.set_value("career", "last_event", last_event)
	config.set_value("career", "event_wins", event_wins)
	config.set_value("career", "unlocked_items", unlocked_items)
	config.save(save_path)

func record_event_race(event_id: String, position: int, total_racers: int) -> Dictionary:
	var event := CareerEventCatalog.get_event(event_id)
	if event.is_empty():
		return {"ok": false, "reason": "unknown_event"}
	if not CareerEventCatalog.is_unlocked(event_id, level, victories):
		return {"ok": false, "reason": "locked"}
	var result := record_race(position, total_racers, event_id)
	if not bool(result.get("ok", false)):
		return result
	var safe_position := int(result["position"])
	var payout_factor := 1.0 if safe_position == 1 else (0.7 if safe_position == 2 else (0.5 if safe_position == 3 else 0.25))
	var bonus_credits := int(round(float(event["credits"]) * payout_factor))
	var bonus_xp := int(round(float(event["xp"]) * payout_factor))
	credits = mini(credits + bonus_credits, 1000000000)
	var bonus_level_up := _add_experience(bonus_xp)
	save_profile()
	result["event_bonus_credits"] = bonus_credits
	result["event_bonus_xp"] = bonus_xp
	result["credits"] = int(result["credits"]) + bonus_credits
	result["xp"] = int(result["xp"]) + bonus_xp
	result["level_up"] = bool(result["level_up"]) or bonus_level_up
	result["level"] = level
	result["ok"] = true
	return result

func has_item(item_id: String) -> bool:
	return unlocked_items.has(item_id)

func purchase_item(item_id: String, price: int, required_level: int = 1) -> Dictionary:
	item_id = sanitize_event_id(item_id)
	if item_id.is_empty() or price < 0 or price > 1000000000 or required_level < 1 or required_level > 1000000:
		return {"ok": false, "reason": "invalid"}
	if has_item(item_id):
		return {"ok": false, "reason": "owned"}
	if level < required_level:
		return {"ok": false, "reason": "level", "required_level": required_level}
	if credits < price:
		return {"ok": false, "reason": "credits", "required_credits": price}
	credits -= price
	unlocked_items.append(item_id)
	save_profile()
	return {"ok": true, "item_id": item_id, "remaining_credits": credits}

func grant_item(item_id: String) -> void:
	item_id = sanitize_event_id(item_id)
	if item_id.is_empty() or has_item(item_id) or unlocked_items.size() >= 128:
		return
	unlocked_items.append(item_id)
	save_profile()

func get_unlocked_items() -> PackedStringArray:
	var result := PackedStringArray()
	for item_id in unlocked_items:
		result.append(item_id)
	return result

func get_event_win_count(event_id: String) -> int:
	var safe_event_id := sanitize_event_id(event_id)
	return maxi(0, int(event_wins.get(safe_event_id, 0)))

func get_total_event_wins() -> int:
	var total := 0
	for count in event_wins.values():
		total = mini(total + maxi(0, int(count)), 1000000000)
	return total

func get_summary() -> String:
	var best_text := "—" if best_position == 0 else str(best_position)
	return "NIVEL %d  |  XP %d/%d\nCRÉDITOS %d\nCARRERAS %d  |  VICTORIAS %d  |  PODIOS %d\nEVENTOS GANADOS: %d\nMEJOR POSICIÓN: %s" % [
		level, experience, level * XP_PER_LEVEL, credits, races_completed, victories, podiums, get_total_event_wins(), best_text
	]
