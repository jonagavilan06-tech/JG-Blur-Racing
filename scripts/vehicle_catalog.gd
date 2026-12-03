extends RefCounted
class_name VehicleCatalog
## Six original handling classes. These are tuning profiles, not licensed real-world cars.

const VEHICLES := [
	{"id": "street", "name": "Callejero", "top_speed": 40.0, "acceleration": 25.0, "braking": 38.0, "steering": 1.9, "grip": 1.0},
	{"id": "sprint", "name": "Velocista", "top_speed": 46.0, "acceleration": 27.0, "braking": 36.0, "steering": 1.65, "grip": 0.94},
	{"id": "muscle", "name": "Muscle", "top_speed": 48.0, "acceleration": 22.0, "braking": 35.0, "steering": 1.38, "grip": 0.88},
	{"id": "drift", "name": "Drift", "top_speed": 42.0, "acceleration": 24.0, "braking": 37.0, "steering": 2.15, "grip": 0.78},
	{"id": "rally", "name": "Rally", "top_speed": 39.0, "acceleration": 26.0, "braking": 41.0, "steering": 1.88, "grip": 1.12},
	{"id": "gt", "name": "Gran Turismo", "top_speed": 45.0, "acceleration": 25.0, "braking": 43.0, "steering": 1.72, "grip": 1.06}
]

static func get_count() -> int:
	return VEHICLES.size()

static func get_vehicle(index: int) -> Dictionary:
	return VEHICLES[clampi(index, 0, VEHICLES.size() - 1)].duplicate(true)

static func get_names() -> PackedStringArray:
	var names := PackedStringArray()
	for vehicle in VEHICLES:
		names.append(str(vehicle["name"]))
	return names
