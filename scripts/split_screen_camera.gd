extends Camera3D
## Independent chase camera used inside each local split-screen SubViewport.

var target: Node3D
var follow_distance := 6.5
var follow_height := 3.0
var look_height := 1.0
var smoothing := 6.5

func _ready() -> void:
	follow_distance = sanitize_follow_value(follow_distance, 6.5, 2.0, 30.0)
	follow_height = sanitize_follow_value(follow_height, 3.0, 1.0, 15.0)
	look_height = sanitize_follow_value(look_height, 1.0, 0.0, 5.0)
	smoothing = sanitize_follow_value(smoothing, 6.5, 0.1, 20.0)
	fov = 72.0
	current = true
	if is_instance_valid(target):
		global_position = target.global_position + target.global_basis * Vector3(0.0, follow_height, follow_distance)
		look_at(target.global_position + Vector3.UP * look_height, Vector3.UP)

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var blend := calculate_follow_blend(delta, smoothing)
	if follow_distance > 0.0:
		var target_speed := absf(float(target.get("current_speed")))
		var maximum_speed := float(target.get("max_forward_speed"))
		var desired_distance := calculate_speed_follow_distance(target_speed, maximum_speed, 6.5, 2.0)
		follow_distance = lerpf(follow_distance, desired_distance, calculate_follow_blend(delta, 2.5))
	var desired_position := target.global_position + target.global_basis * Vector3(0.0, follow_height, follow_distance)
	global_position = global_position.lerp(desired_position, blend)
	var look_target := target.global_position + Vector3.UP * look_height
	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)

static func sanitize_follow_value(value: float, fallback: float, minimum: float, maximum: float) -> float:
	if not is_finite(value):
		return fallback
	return clampf(value, minimum, maximum)

static func calculate_speed_follow_distance(speed: float, maximum_speed: float, base_distance: float = 6.5, extra_distance: float = 2.0) -> float:
	var safe_base := sanitize_follow_value(base_distance, 6.5, 2.0, 30.0)
	var safe_extra := sanitize_follow_value(extra_distance, 2.0, 0.0, 10.0)
	if not is_finite(speed) or not is_finite(maximum_speed) or maximum_speed <= 0.0:
		return safe_base
	var speed_ratio := clampf(absf(speed) / maximum_speed, 0.0, 1.0)
	return safe_base + safe_extra * speed_ratio

static func calculate_follow_blend(delta: float, smoothing_value: float) -> float:
	var safe_delta := sanitize_follow_value(delta, 0.0, 0.0, 0.25)
	var safe_smoothing := sanitize_follow_value(smoothing_value, 6.5, 0.1, 20.0)
	return clampf(1.0 - exp(-safe_smoothing * safe_delta), 0.0, 1.0)
