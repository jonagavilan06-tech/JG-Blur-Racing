extends Camera3D
## Independent chase camera used inside each local split-screen SubViewport.

var target: Node3D
var follow_distance := 8.5
var follow_height := 3.8
var look_height := 1.0
var smoothing := 6.5

func _ready() -> void:
	fov = 72.0
	current = true
	if is_instance_valid(target):
		global_position = target.global_position + target.global_basis * Vector3(0.0, follow_height, follow_distance)
		look_at(target.global_position + Vector3.UP * look_height, Vector3.UP)

func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	var desired_position := target.global_position + target.global_basis * Vector3(0.0, follow_height, follow_distance)
	var blend := clampf(delta * smoothing, 0.0, 1.0)
	global_position = global_position.lerp(desired_position, blend)
	var look_target := target.global_position + Vector3.UP * look_height
	if global_position.distance_squared_to(look_target) > 0.01:
		look_at(look_target, Vector3.UP)
