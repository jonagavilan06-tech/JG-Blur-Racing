extends Area3D
class_name TrackHazard
## Lightweight reusable track surface effect. Each racer has its own re-trigger cooldown.

@export_enum("oil", "boost", "mud", "ice") var hazard_type := "oil"
const REENTRY_COOLDOWN_MS := 2600
var last_trigger_by_car: Dictionary = {}

static func sanitize_hazard_type(value: String) -> String:
	var candidate := value.strip_edges().to_lower()
	return candidate if candidate in ["oil", "boost", "mud", "ice"] else "oil"

func _ready() -> void:
	hazard_type = sanitize_hazard_type(hazard_type)
	monitoring = true
	monitorable = false
	collision_layer = 0
	collision_mask = 1
	var trigger_shape := SphereShape3D.new()
	trigger_shape.radius = 2.15
	var trigger := CollisionShape3D.new()
	trigger.shape = trigger_shape
	trigger.position.y = 0.35
	add_child(trigger)
	var visual := MeshInstance3D.new()
	visual.name = "HazardVisual"
	var disc := CylinderMesh.new()
	disc.top_radius = 1.65
	disc.bottom_radius = 1.65
	disc.height = 0.055
	disc.radial_segments = 20
	visual.mesh = disc
	visual.position.y = 0.04
	var material := StandardMaterial3D.new()
	material.metallic = 0.18
	material.roughness = 0.32
	match hazard_type:
		"boost":
			material.albedo_color = Color("#22c9f4")
			material.emission_enabled = true
			material.emission = Color("#087fae")
			material.emission_energy_multiplier = 0.8
		"mud":
			material.albedo_color = Color("#76502f")
			material.roughness = 0.94
		"ice":
			material.albedo_color = Color("#a8e8ff")
			material.metallic = 0.12
			material.roughness = 0.12
		_:
			material.albedo_color = Color("#252b32")
			material.roughness = 0.16
	visual.material_override = material
	add_child(visual)
	body_entered.connect(_on_body_entered)

static func get_oldest_trigger_id(history: Dictionary) -> int:
	var oldest_id := -1
	var oldest_time := 9223372036854775807
	for raw_id in history.keys():
		if typeof(raw_id) != TYPE_INT:
			continue
		var raw_time: Variant = history[raw_id]
		if typeof(raw_time) != TYPE_INT:
			continue
		if int(raw_time) < oldest_time:
			oldest_time = int(raw_time)
			oldest_id = int(raw_id)
	return oldest_id


static func is_retrigger_blocked(last_trigger_value: Variant, now_ms: int, cooldown_ms: int = REENTRY_COOLDOWN_MS) -> bool:
	if typeof(last_trigger_value) != TYPE_INT or now_ms < 0 or cooldown_ms <= 0:
		return false
	var last_trigger := int(last_trigger_value)
	if last_trigger < 0 or last_trigger > now_ms:
		return false
	return now_ms - last_trigger < cooldown_ms

func _on_body_entered(body: Node3D) -> void:
	if not body.is_in_group("race_cars"):
		return
	var car_id := body.get_instance_id()
	var now := Time.get_ticks_msec()
	if is_retrigger_blocked(last_trigger_by_car.get(car_id, null), now):
		return
	if last_trigger_by_car.size() >= 128:
		for stored_id in last_trigger_by_car.keys():
			var stored_time := int(last_trigger_by_car[stored_id])
			if now - stored_time > 60000 or not is_instance_valid(instance_from_id(int(stored_id))):
				last_trigger_by_car.erase(stored_id)
		if last_trigger_by_car.size() >= 128:
			var oldest_id := get_oldest_trigger_id(last_trigger_by_car)
			if oldest_id >= 0:
				last_trigger_by_car.erase(oldest_id)
	last_trigger_by_car[car_id] = now
	var effect := get_effect_profile(hazard_type)
	if hazard_type == "boost" and body.has_method("grant_track_boost"):
		body.grant_track_boost(float(effect["boost_seconds"]))
	elif body.has_method("apply_surface_effect"):
		body.apply_surface_effect(float(effect["duration"]), float(effect["multiplier"]), float(effect["grip_multiplier"]))

static func get_effect_profile(type: String) -> Dictionary:
	match sanitize_hazard_type(type):
		"oil":
			return {"duration": 1.5, "multiplier": 0.72, "grip_multiplier": 0.62}
		"boost":
			return {"boost_seconds": 0.8}
		"mud":
			return {"duration": 1.8, "multiplier": 0.82, "grip_multiplier": 0.76}
		"ice":
			return {"duration": 2.2, "multiplier": 0.9, "grip_multiplier": 0.48}
	return {"duration": 1.5, "multiplier": 0.72, "grip_multiplier": 0.62}
