extends RefCounted
class_name VehicleCatalog
## Ten original handling classes. These are tuning profiles, not licensed real-world cars.

const VEHICLES := [
	{"id": "street", "name": "Callejero", "top_speed": 40.0, "acceleration": 25.0, "braking": 38.0, "steering": 1.9, "grip": 1.0, "suspension_response": 1.0, "body_roll_factor": 1.0},
	{"id": "sprint", "name": "Velocista", "top_speed": 46.0, "acceleration": 27.0, "braking": 36.0, "steering": 1.65, "grip": 0.94, "suspension_response": 1.08, "body_roll_factor": 0.82},
	{"id": "muscle", "name": "Muscle", "top_speed": 48.0, "acceleration": 22.0, "braking": 35.0, "steering": 1.38, "grip": 0.88, "suspension_response": 0.82, "body_roll_factor": 1.18},
	{"id": "drift", "name": "Drift", "top_speed": 42.0, "acceleration": 24.0, "braking": 37.0, "steering": 2.15, "grip": 0.78, "suspension_response": 0.96, "body_roll_factor": 1.12},
	{"id": "rally", "name": "Rally", "top_speed": 39.0, "acceleration": 26.0, "braking": 41.0, "steering": 1.88, "grip": 1.12, "suspension_response": 0.72, "body_roll_factor": 1.24},
	{"id": "gt", "name": "Gran Turismo", "top_speed": 45.0, "acceleration": 25.0, "braking": 43.0, "steering": 1.72, "grip": 1.06, "suspension_response": 1.16, "body_roll_factor": 0.76},
	{"id": "hyper", "name": "Hyperdeportivo", "top_speed": 53.0, "acceleration": 29.0, "braking": 39.0, "steering": 1.62, "grip": 1.02, "suspension_response": 1.24, "body_roll_factor": 0.68},
	{"id": "offroad", "name": "Todoterreno", "top_speed": 38.0, "acceleration": 25.0, "braking": 40.0, "steering": 1.78, "grip": 1.2, "suspension_response": 0.66, "body_roll_factor": 1.3},
	{"id": "electric", "name": "Eléctrico", "top_speed": 44.0, "acceleration": 31.0, "braking": 42.0, "steering": 1.82, "grip": 1.04, "suspension_response": 1.12, "body_roll_factor": 0.9},
	{"id": "prototype", "name": "Prototipo de pista", "top_speed": 50.0, "acceleration": 27.0, "braking": 46.0, "steering": 1.92, "grip": 1.14, "suspension_response": 1.3, "body_roll_factor": 0.62}
]

static func get_count() -> int:
	return VEHICLES.size()

static func sanitize_vehicle_index(value: Variant, fallback: int = 0) -> int:
	if typeof(value) != TYPE_INT:
		return clampi(fallback, 0, VEHICLES.size() - 1)
	return clampi(int(value), 0, VEHICLES.size() - 1)

static func get_vehicle(index: int) -> Dictionary:
	return VEHICLES[sanitize_vehicle_index(index)].duplicate(true)

static func get_names() -> PackedStringArray:
	var names := PackedStringArray()
	for vehicle in VEHICLES:
		names.append(str(vehicle["name"]))
	return names
