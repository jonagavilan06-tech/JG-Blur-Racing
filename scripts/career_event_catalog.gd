extends RefCounted
class_name CareerEventCatalog
## Original offline career events. Requirements and payouts are data-driven.

const EVENTS := [
	{"id":"coast_sprint","name":"Amanecer costero","type":"sprint","track":"coast","laps":2,"difficulty":1,"required_level":1,"required_wins":0,"credits":180,"xp":55},
	{"id":"forest_cup","name":"Copa del bosque","type":"championship","track":"forest","laps":3,"difficulty":1,"required_level":1,"required_wins":0,"credits":240,"xp":70},
	{"id":"metro_elite","name":"Neón urbano","type":"circuit","track":"metro","laps":3,"difficulty":2,"required_level":2,"required_wins":1,"credits":320,"xp":90},
	{"id":"desert_rush","name":"Furia del desierto","type":"time_attack","track":"desert","laps":2,"difficulty":2,"required_level":2,"required_wins":1,"credits":350,"xp":100},
	{"id":"alien_trial","name":"Prueba extraterrestre","type":"sprint","track":"alien","laps":3,"difficulty":2,"required_level":3,"required_wins":2,"credits":420,"xp":115},
	{"id":"galaxy_gp","name":"Gran Premio orbital","type":"championship","track":"galaxy","laps":3,"difficulty":3,"required_level":4,"required_wins":3,"credits":520,"xp":140},
	{"id":"mountain_ice","name":"Cumbre helada","type":"circuit","track":"mountain","laps":3,"difficulty":3,"required_level":5,"required_wins":4,"credits":600,"xp":160},
	{"id":"volcano_run","name":"Ruta volcánica","type":"sprint","track":"volcano","laps":3,"difficulty":3,"required_level":6,"required_wins":5,"credits":680,"xp":180},
	{"id":"canyon_duel","name":"Duelo del cañón","type":"duel","track":"canyon","laps":4,"difficulty":3,"required_level":7,"required_wins":6,"credits":760,"xp":200},
	{"id":"neon_endurance","name":"Resistencia neón","type":"endurance","track":"metro","laps":6,"difficulty":4,"required_level":8,"required_wins":8,"credits":900,"xp":240},
	{"id":"planet_final","name":"Final del planeta","type":"championship","track":"alien","laps":5,"difficulty":4,"required_level":10,"required_wins":10,"credits":1100,"xp":290},
	{"id":"star_champion","name":"Campeón estelar","type":"championship","track":"galaxy","laps":6,"difficulty":5,"required_level":12,"required_wins":12,"credits":1500,"xp":380}
]

static func get_all() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event in EVENTS:
		result.append(event.duplicate(true))
	return result

static func get_event(event_id: String) -> Dictionary:
	for event in EVENTS:
		if str(event["id"]) == event_id:
			return event.duplicate(true)
	return {}

static func is_unlocked(event_id: String, player_level: int, player_wins: int) -> bool:
	var event := get_event(event_id)
	if event.is_empty():
		return false
	return player_level >= int(event["required_level"]) and player_wins >= int(event["required_wins"])

static func get_available(player_level: int, player_wins: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for event in EVENTS:
		if is_unlocked(str(event["id"]), player_level, player_wins):
			result.append(event.duplicate(true))
	return result

static func get_type_names() -> PackedStringArray:
	return PackedStringArray(["Sprint", "Circuito", "Contrarreloj", "Duelo", "Resistencia", "Campeonato"])
