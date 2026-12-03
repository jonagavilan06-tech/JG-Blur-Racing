extends CharacterBody3D
class_name ArcadeCar

## Lightweight arcade handling baseline. Tune after profiling on real devices.
const MAX_FORWARD_SPEED := 42.0
const MAX_REVERSE_SPEED := 12.0
const ACCELERATION := 24.0
const BRAKE_FORCE := 38.0
const DRAG := 8.0
const STEERING_RATE := 1.85
const BOOST_MULTIPLIER := 1.45
const BOOST_DURATION := 1.1
const POWERUP_DURATION := 3.0
const PULSE_RADIUS := 25.0
const Customization = preload("res://scripts/vehicle_customization.gd")

var surface_grip := 1.0
var current_speed := 0.0
var boost_time := 0.0
var steering_input := 0.0
var throttle_input := 0.0
var ai_controlled := false
var ai_waypoints: PackedVector3Array = PackedVector3Array()
var ai_target_index := 0
var ai_cruise_speed := 27.0
var race_waypoint_index := 1
var race_laps := 0
var held_powerup := ""
var shield_time := 0.0
var slow_time := 0.0
var slow_multiplier := 1.0
var active_power_time := 0.0
var powerup_label: Label

func _ready() -> void:
	name = "ArcadeCar"
	add_to_group("race_cars")
	_build_placeholder_car()
	apply_customization(Customization.new())
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.4

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return

	if ai_controlled:
		_update_ai_inputs()
	else:
		throttle_input = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
		steering_input = Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
		_update_player_race_progress()

	if not ai_controlled and Input.is_action_just_pressed("boost") and boost_time <= 0.0 and current_speed > 5.0:
		boost_time = BOOST_DURATION
	if boost_time > 0.0:
		boost_time = maxf(0.0, boost_time - delta)
	shield_time = maxf(0.0, shield_time - delta)
	slow_time = maxf(0.0, slow_time - delta)
	if slow_time <= 0.0:
		slow_multiplier = 1.0
	if active_power_time > 0.0:
		active_power_time = maxf(0.0, active_power_time - delta)
	if not ai_controlled and Input.is_action_just_pressed("use_powerup"):
		activate_powerup()

	var speed_limit := MAX_FORWARD_SPEED
	if boost_time > 0.0:
		speed_limit *= BOOST_MULTIPLIER
	speed_limit *= slow_multiplier
	if ai_controlled:
		speed_limit = ai_cruise_speed
	if throttle_input > 0.0:
		current_speed = move_toward(current_speed, speed_limit, ACCELERATION * delta)
	elif throttle_input < 0.0:
		if current_speed > 1.0:
			current_speed = move_toward(current_speed, 0.0, BRAKE_FORCE * delta)
		else:
			current_speed = move_toward(current_speed, -MAX_REVERSE_SPEED, ACCELERATION * 0.55 * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, DRAG * delta)

	var steering_factor := clampf(absf(current_speed) / 10.0, 0.0, 1.0)
	rotate_y(-steering_input * STEERING_RATE * steering_factor * clampf(surface_grip, 0.65, 1.05) * delta)
	var forward := -global_transform.basis.z
	velocity.x = forward.x * current_speed
	velocity.z = forward.z * current_speed
	velocity.y -= 22.0 * delta
	move_and_slide()
	if is_on_floor():
		velocity.y = -0.5

func _update_ai_inputs() -> void:
	if ai_waypoints.is_empty():
		throttle_input = 0.0
		steering_input = 0.0
		return

	ai_target_index = ai_target_index % ai_waypoints.size()
	var target := ai_waypoints[ai_target_index]
	var local_target := global_transform.affine_inverse() * target
	if Vector2(local_target.x, local_target.z).length() < 8.0:
		var previous_index := ai_target_index
		ai_target_index = (ai_target_index + 1) % ai_waypoints.size()
		if ai_target_index < previous_index:
			race_laps += 1
		race_waypoint_index = ai_target_index
		target = ai_waypoints[ai_target_index]
		local_target = global_transform.affine_inverse() * target

	var heading_error := atan2(local_target.x, -local_target.z)
	steering_input = clampf(heading_error * 1.6, -1.0, 1.0)
	throttle_input = 1.0
	if absf(heading_error) > 1.0:
		throttle_input = 0.45

func _update_player_race_progress() -> void:
	if ai_waypoints.is_empty():
		return
	race_waypoint_index = clampi(race_waypoint_index, 0, ai_waypoints.size() - 1)
	if global_position.distance_to(ai_waypoints[race_waypoint_index]) < 8.0:
		var previous_index := race_waypoint_index
		race_waypoint_index = (race_waypoint_index + 1) % ai_waypoints.size()
		if race_waypoint_index < previous_index:
			race_laps += 1

func collect_powerup(power_type: String) -> bool:
	if not held_powerup.is_empty():
		return false
	held_powerup = power_type
	return true

func activate_powerup() -> void:
	if held_powerup.is_empty():
		return
	match held_powerup:
		"pulse":
			if not ai_waypoints.is_empty():
				for rival in get_tree().get_nodes_in_group("race_cars"):
					if rival == self or not is_instance_valid(rival):
						continue
					if global_position.distance_to(rival.global_position) <= PULSE_RADIUS and rival.has_method("apply_slow"):
						rival.apply_slow(2.4, 0.5)
		"shield":
				shield_time = POWERUP_DURATION
		"surge":
				boost_time = maxf(boost_time, BOOST_DURATION * 2.0)
	held_powerup = ""

func apply_slow(duration: float, multiplier: float) -> void:
	if shield_time > 0.0:
		return
	slow_time = maxf(slow_time, duration)
	slow_multiplier = minf(slow_multiplier, clampf(multiplier, 0.2, 1.0))

func apply_customization(config) -> void:
	var chassis := get_node_or_null("OriginalPlaceholderBody") as MeshInstance3D
	if chassis and chassis.material_override:
		var paint := (chassis.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		paint.albedo_color = config.paint_color
		paint.metallic = config.paint_metallic
		paint.roughness = config.paint_roughness
		chassis.material_override = paint
	for wheel in get_children():
		if wheel is MeshInstance3D and wheel.name.begins_with("Wheel_") and wheel.material_override:
			var rubber := (wheel.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			rubber.albedo_color = config.wheel_color
			wheel.material_override = rubber
			wheel.position.y = config.ride_height + 0.25
			wheel.scale = Vector3.ONE * config.wheel_scale

func _build_placeholder_car() -> void:
	var chassis := MeshInstance3D.new()
	chassis.name = "OriginalPlaceholderBody"
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.9, 0.65, 3.8)
	chassis.mesh = body_mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.04, 0.48, 0.88)
	paint.metallic = 0.45
	paint.roughness = 0.32
	chassis.material_override = paint
	chassis.position.y = 0.45
	add_child(chassis)

	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.45, 0.55, 1.65)
	cabin.mesh = cabin_mesh
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.035, 0.12, 0.17)
	glass.metallic = 0.2
	cabin.material_override = glass
	cabin.position = Vector3(0, 1.0, -0.15)
	add_child(cabin)

	for x in [-1.0, 1.0]:
		for z in [-1.2, 1.2]:
			var wheel := MeshInstance3D.new()
			wheel.name = "Wheel_%s_%s" % [str(x), str(z)]
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.43
			wheel_mesh.bottom_radius = 0.43
			wheel_mesh.height = 0.28
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90
			wheel.position = Vector3(x, 0.25, z)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = Color(0.025, 0.025, 0.03)
			wheel.material_override = rubber
			add_child(wheel)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.1, 3.8)
	collision.shape = shape
	collision.position.y = 0.5
	add_child(collision)
