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

func _init() -> void:
	load_profile()

func load_profile() -> void:
	var config := ConfigFile.new()
	if config.load(save_path) != OK:
		return
	credits = maxi(0, int(config.get_value("career", "credits", 0)))
	experience = maxi(0, int(config.get_value("career", "experience", 0)))
	level = maxi(1, int(config.get_value("career", "level", 1)))
	races_completed = maxi(0, int(config.get_value("career", "races_completed", 0)))
	victories = maxi(0, int(config.get_value("career", "victories", 0)))
	podiums = maxi(0, int(config.get_value("career", "podiums", 0)))
	best_position = maxi(0, int(config.get_value("career", "best_position", 0)))
	last_event = str(config.get_value("career", "last_event", ""))

func record_race(position: int, total_racers: int, event_id: String) -> Dictionary:
	var safe_total := maxi(1, total_racers)
	var safe_position := clampi(position, 1, safe_total)
	var reward_table := {
		1: {"credits": 500, "xp": 140},
		2: {"credits": 350, "xp": 105},
		3: {"credits": 250, "xp": 80}
	}
	var reward: Dictionary = reward_table.get(safe_position, {"credits": 120, "xp": 45})
	var old_level := level
	credits += int(reward["credits"])
	experience += int(reward["xp"])
	races_completed += 1
	if safe_position == 1:
		victories += 1
	if safe_position <= 3:
		podiums += 1
	if best_position == 0 or safe_position < best_position:
		best_position = safe_position
	last_event = event_id
	while experience >= level * XP_PER_LEVEL:
		experience -= level * XP_PER_LEVEL
		level += 1
	save_profile()
	return {
		"position": safe_position,
		"total": safe_total,
		"credits": int(reward["credits"]),
		"xp": int(reward["xp"]),
		"level_up": level > old_level,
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
	config.save(save_path)

func get_summary() -> String:
	var best_text := "—" if best_position == 0 else str(best_position)
	return "NIVEL %d  |  XP %d/%d\nCRÉDITOS %d\nCARRERAS %d  |  VICTORIAS %d  |  PODIOS %d\nMEJOR POSICIÓN: %s" % [
		level, experience, level * XP_PER_LEVEL, credits, races_completed, victories, podiums, best_text
	]
