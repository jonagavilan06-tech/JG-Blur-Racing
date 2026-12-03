extends Camera3D
## Independent chase camera used inside each local split-screen SubViewport.

var target: Node3D
var follow_distance := 8.5
var follow_height := 3.8
var look_height := 1.0
var smoothing := 6.5

func _ready() -> void:
	follow_distance = sanitize_follow_value(follow_distance, 8.5, 2.0, 30.0)
	follow_height = sanitize_follow_value(follow_height, 3.8, 1.0, 15.0)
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
	var desired_position := target.global_position + target.global_basis * Vector3(0.0, follow_height, follow_distance)
	var blend := calculate_follow_blend(delta, smoothing)
	global_position = global_position.lerp(desired_position, blend)
	var look_target := target.global_position + Vector3.UP * look_height
	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)

static func sanitize_follow_value(value: float, fallback: float, minimum: float, maximum: float) -> float:
	if not is_finite(value):
		return fallback
	return clampf(value, minimum, maximum)

static func calculate_follow_blend(delta: float, smoothing_value: float) -> float:
	var safe_delta := sanitize_follow_value(delta, 0.0, 0.0, 0.25)
	var safe_smoothing := sanitize_follow_value(smoothing_value, 6.5, 0.1, 20.0)
	return clampf(1.0 - exp(-safe_smoothing * safe_delta), 0.0, 1.0)
