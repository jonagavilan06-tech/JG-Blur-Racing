extends RefCounted
class_name CareerShopCatalog
## Optional visual body-kit styles earned with in-game credits.

const UNLOCKS := {
	"spoiler:2": {"id":"spoiler_carbon","name":"Alerón carbono","price":450,"level":2},
	"spoiler:3": {"id":"spoiler_aero","name":"Alerón aerodinámico","price":750,"level":4},
	"bumper:2": {"id":"bumper_race","name":"Parachoques racing","price":350,"level":2},
	"bumper:3": {"id":"bumper_pro","name":"Parachoques profesional","price":650,"level":4},
	"skirt:2": {"id":"skirt_aero","name":"Faldones aerodinámicos","price":300,"level":2},
	"skirt:3": {"id":"skirt_race","name":"Faldones de competición","price":600,"level":4},
	"hood:2": {"id":"hood_vented","name":"Capó ventilado","price":300,"level":2},
	"hood:3": {"id":"hood_carbon","name":"Capó de carbono","price":700,"level":4}
}

static func sanitize_part_id(part: String) -> String:
	var candidate := part.strip_edges().to_lower()
	return candidate if candidate in ["spoiler", "bumper", "skirt", "hood"] else ""

static func get_unlock(part: String, style_index: int) -> Dictionary:
	var safe_part := sanitize_part_id(part)
	if safe_part.is_empty() or style_index < 0 or style_index > 3:
		return {}
	return UNLOCKS.get("%s:%d" % [safe_part, style_index], {}).duplicate(true)

static func get_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for key in UNLOCKS:
		result.append(UNLOCKS[key].duplicate(true))
	return result
