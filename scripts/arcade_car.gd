extends CharacterBody3D
class_name ArcadeCar

## Lightweight arcade handling baseline. Tune after profiling on real devices.
const MAX_FORWARD_SPEED := 77.78
const MAX_REVERSE_SPEED := 16.0
const ACCELERATION := 45.0
const BRAKE_FORCE := 60.0
const DRAG := 1.5
const STEERING_RATE := 1.5708
const BOOST_MULTIPLIER := 1.45
const BOOST_DURATION := 1.1
const POWERUP_DURATION := 3.0
const PULSE_RADIUS := 25.0
const POWERUP_TYPES := ["pulse", "shield", "surge", "emp"]
const EXTERNAL_ACTIONS := ["accelerate", "brake", "steer_left", "steer_right", "boost", "use_powerup", "pause_game", "change_camera"]
const Customization = preload("res://scripts/vehicle_customization.gd")
const VehicleCatalog = preload("res://scripts/vehicle_catalog.gd")

signal camera_change_requested(player_number: int)
signal pause_requested(player_number: int)

var surface_grip := 1.0
var weather_gravity_multiplier := 1.0
var vehicle_grip := 1.0
var suspension_response := 1.0
var body_roll_factor := 1.0
var max_forward_speed := MAX_FORWARD_SPEED
var max_reverse_speed := MAX_REVERSE_SPEED
var acceleration_force := ACCELERATION
var brake_force := BRAKE_FORCE
var steering_rate := STEERING_RATE
var current_speed := 0.0
var boost_time := 0.0
var steering_input := 0.0
var throttle_input := 0.0
var ai_controlled := false
var local_player_controlled := false
var player_device_id := -1
var local_player_number := 1
var external_input_enabled := false
var external_input_states: Dictionary = {}
var previous_external_states: Dictionary = {}
var ai_waypoints: PackedVector3Array = PackedVector3Array()
var ai_target_index := 0
var ai_cruise_speed := 27.0
var ai_skill := 0.88
var ai_lane_offset := 0.0
var ai_traffic_scan_timer := 0.0
var ai_cached_traffic_offset := 0.0
var ai_power_scan_timer := 0.0
var ai_cached_nearest_rival_distance := INF
var ai_cached_nearest_human_distance := INF
var drift_intensity := 0.0
var collision_recovery_time := 0.0
var race_waypoint_index := 1
var race_laps := 0
var race_finish_locked := false
var held_powerup := ""
var shield_time := 0.0
var slow_time := 0.0
var slow_multiplier := 1.0
var oil_grip_time := 0.0
var oil_grip_multiplier := 1.0
var emp_time := 0.0
var active_power_time := 0.0
var powerup_label: Label
var boost_particles: CPUParticles3D
var drift_particles: CPUParticles3D
var rear_light_material: StandardMaterial3D
var headlight_lights: Array[SpotLight3D] = []
var headlights_enabled := false

func _ready() -> void:
	name = "ArcadeCar"
	add_to_group("race_cars")
	var imported_car_loaded := _build_imported_sports_car()
	if not imported_car_loaded:
		_build_placeholder_car()
		_build_style_visuals()
		_build_real_car_panels()
	_build_boost_effect()
	_build_drift_effect()
	apply_customization(Customization.new())
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	floor_snap_length = 0.4

func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return

	if race_finish_locked:
		throttle_input = 0.0
		steering_input = 0.0
	elif ai_controlled:
		_update_ai_inputs()
		_update_ai_powerup_usage(delta)
	else:
		if external_input_enabled:
			_read_external_inputs()
		elif local_player_controlled and player_device_id >= 0:
			_read_gamepad_inputs()
		else:
			throttle_input = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
			steering_input = Input.get_action_strength("steer_right") - Input.get_action_strength("steer_left")
	throttle_input = sanitize_control_axis(throttle_input)
	steering_input = sanitize_control_axis(steering_input)
	if not is_finite(current_speed):
		current_speed = 0.0
	if not is_finite(velocity.x) or not is_finite(velocity.y) or not is_finite(velocity.z):
		velocity = Vector3.ZERO
	if not ai_controlled and not race_finish_locked:
		_update_player_race_progress()

	if not race_finish_locked and not ai_controlled and emp_time <= 0.0 and _player_action_just_pressed("boost") and boost_time <= 0.0 and current_speed > 5.0:
		boost_time = BOOST_DURATION
	if boost_time > 0.0:
		boost_time = maxf(0.0, boost_time - delta)
	if is_instance_valid(boost_particles):
		boost_particles.emitting = boost_time > 0.0
	if is_instance_valid(rear_light_material):
		rear_light_material.emission_energy_multiplier = calculate_brake_light_energy(throttle_input)
	_update_headlight_intensity()
	shield_time = maxf(0.0, shield_time - delta)
	emp_time = maxf(0.0, emp_time - delta)
	slow_time = maxf(0.0, slow_time - delta)
	if slow_time <= 0.0:
		slow_multiplier = 1.0
	oil_grip_time = maxf(0.0, oil_grip_time - delta)
	if oil_grip_time <= 0.0:
		oil_grip_multiplier = 1.0
	if active_power_time > 0.0:
		active_power_time = maxf(0.0, active_power_time - delta)
	if not race_finish_locked and not ai_controlled and _player_action_just_pressed("use_powerup"):
		activate_powerup()
	if not race_finish_locked and (local_player_controlled or external_input_enabled) and _player_action_just_pressed("change_camera"):
		camera_change_requested.emit(local_player_number)
	if not race_finish_locked and (local_player_controlled or external_input_enabled) and _player_action_just_pressed("pause_game"):
		pause_requested.emit(local_player_number)

	var speed_limit := ai_cruise_speed if ai_controlled else max_forward_speed
	if boost_time > 0.0:
		speed_limit *= BOOST_MULTIPLIER
	speed_limit *= slow_multiplier
	if emp_time > 0.0:
		speed_limit *= 0.72
		current_speed = clampf(current_speed, -max_reverse_speed * 0.72, speed_limit)
	if throttle_input > 0.0:
		current_speed = move_toward(current_speed, speed_limit, acceleration_force * delta)
	elif throttle_input < 0.0:
		# El pedal de freno solo desacelera; no activa marcha atrás al mantenerlo.
		current_speed = move_toward(current_speed, 0.0, brake_force * delta)
	else:
		var speed_ratio_for_drag := clampf(absf(current_speed) / maxf(max_forward_speed, 1.0), 0.0, 1.0)
		var aerodynamic_drag := speed_ratio_for_drag * 0.72
		current_speed = move_toward(current_speed, 0.0, (DRAG + aerodynamic_drag) * delta)

	var steering_factor := clampf(absf(current_speed) / 10.0, 0.0, 1.0)
	var base_grip := clampf(calculate_effective_grip(surface_grip, vehicle_grip, oil_grip_multiplier), 0.55, 1.15)
	var speed_ratio_for_aero := clampf(absf(current_speed) / maxf(max_forward_speed, 1.0), 0.0, 1.0)
	var aerodynamic_grip := 1.0 + speed_ratio_for_aero * 0.14
	var drift_target := calculate_drift_intensity(current_speed, steering_input, base_grip)
	drift_intensity = move_toward(drift_intensity, drift_target, delta * 2.8)
	var steering_grip := lerpf(1.0, 0.78, drift_intensity)
	var steering_direction := calculate_steering_direction_factor(current_speed)
	rotate_y(-steering_input * steering_rate * steering_factor * clampf(base_grip * steering_grip, 0.55, 1.05) * steering_direction * delta)
	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	var lateral_velocity := right * velocity.dot(right)
	var drift_push := right * steering_input * drift_intensity * minf(absf(current_speed), 32.0) * 0.30 * delta
	lateral_velocity += drift_push
	var traction := base_grip * aerodynamic_grip * lerpf(1.0, 0.48, drift_intensity)
	lateral_velocity = lateral_velocity.move_toward(Vector3.ZERO, 5.0 * traction * delta)
	velocity.x = forward.x * current_speed + lateral_velocity.x
	velocity.z = forward.z * current_speed + lateral_velocity.z
	# Downforce increases with speed, improving high-speed stability while preserving
	# the existing weather gravity and jump behavior.
	velocity.y -= (22.0 + speed_ratio_for_aero * 4.5) * sanitize_weather_gravity_multiplier(weather_gravity_multiplier) * delta
	_update_visual_handling(delta)
	var velocity_before_collision := velocity
	move_and_slide()
	if get_slide_collision_count() > 0 and collision_recovery_time <= 0.0:
		var collision := get_slide_collision(0)
		var collision_normal := collision.get_normal()
		if absf(collision_normal.y) < 0.65:
			var normal_velocity := velocity_before_collision.dot(collision_normal)
			var impact := clampf(absf(normal_velocity) / maxf(max_forward_speed, 1.0), 0.0, 1.0)
			current_speed = calculate_collision_speed(current_speed, impact)
			var tangent_velocity := velocity_before_collision - collision_normal * normal_velocity
			var retained_tangent := tangent_velocity * calculate_collision_tangent_retention(impact)
			var rebound := calculate_collision_bounce(normal_velocity, impact) if normal_velocity < -1.2 else 0.0
			velocity = retained_tangent + collision_normal * rebound
			collision_recovery_time = 0.28
	else:
		collision_recovery_time = maxf(0.0, collision_recovery_time - delta)
	if is_on_floor():
		velocity.y = -0.5
	if is_instance_valid(drift_particles):
		drift_particles.emitting = drift_intensity > 0.32 and absf(current_speed) > 16.0

static func sanitize_external_inputs(states: Dictionary) -> Dictionary:
	var safe_states: Dictionary = {}
	for action in EXTERNAL_ACTIONS:
		var value: Variant = states.get(action, false)
		safe_states[action] = value if typeof(value) == TYPE_BOOL else false
	return safe_states

static func sanitize_effect_duration(value: float, maximum: float = 30.0) -> float:
	if not is_finite(value):
		return 0.0
	return clampf(value, 0.0, maximum)

func set_external_input(states: Dictionary) -> void:
	external_input_states = sanitize_external_inputs(states)

func _read_external_inputs() -> void:
	throttle_input = float(bool(external_input_states.get("accelerate", false))) - float(bool(external_input_states.get("brake", false)))
	steering_input = float(bool(external_input_states.get("steer_right", false))) - float(bool(external_input_states.get("steer_left", false)))

func _external_action_just_pressed(action: String) -> bool:
	var current := bool(external_input_states.get(action, false))
	var previous := bool(previous_external_states.get(action, false))
	previous_external_states[action] = current
	return current and not previous

func _read_gamepad_inputs() -> void:
	var steer_axis := Input.get_joy_axis(player_device_id, JOY_AXIS_LEFT_X)
	var steer_magnitude := absf(steer_axis)
	if steer_magnitude < 0.12:
		steering_input = 0.0
	else:
		steering_input = signf(steer_axis) * inverse_lerp(0.12, 1.0, steer_magnitude)
	if Input.is_joy_button_pressed(player_device_id, JOY_BUTTON_DPAD_LEFT):
		steering_input = -1.0
	elif Input.is_joy_button_pressed(player_device_id, JOY_BUTTON_DPAD_RIGHT):
		steering_input = 1.0
	var accelerate_axis := Input.get_joy_axis(player_device_id, JOY_AXIS_TRIGGER_RIGHT)
	var brake_axis := Input.get_joy_axis(player_device_id, JOY_AXIS_TRIGGER_LEFT)
	var zero_based_triggers := accelerate_axis >= -0.05 and brake_axis >= -0.05
	var accelerate_value := maxf(0.0, accelerate_axis) if zero_based_triggers else maxf(0.0, (accelerate_axis + 1.0) * 0.5)
	var brake_value := maxf(0.0, brake_axis) if zero_based_triggers else maxf(0.0, (brake_axis + 1.0) * 0.5)
	throttle_input = accelerate_value - brake_value

func _player_action_just_pressed(action: String) -> bool:
	if external_input_enabled:
		return _external_action_just_pressed(action)
	if not local_player_controlled or player_device_id < 0:
		return Input.is_action_just_pressed(action)
	var button_index := -1
	match action:
		"boost": button_index = JOY_BUTTON_A
		"use_powerup": button_index = JOY_BUTTON_X
		"change_camera": button_index = JOY_BUTTON_Y
		"pause_game": button_index = JOY_BUTTON_START
	if button_index < 0:
		return false
	return _was_joy_button_pressed(button_index)

func _was_joy_button_pressed(button_index: int) -> bool:
	var key := "joy_%d_button_%d" % [player_device_id, button_index]
	var previous := bool(get_meta(key, false))
	var current := Input.is_joy_button_pressed(player_device_id, button_index)
	set_meta(key, current)
	return current and not previous

func _update_visual_handling(delta: float) -> void:
	var real_model := get_node_or_null("RealSportsCarModel") as Node3D
	if real_model:
		var impact_compression := -0.055 if collision_recovery_time > 0.0 else 0.0
		real_model.position.y = lerpf(real_model.position.y, 0.54 + impact_compression, clampf(delta * 16.0 * suspension_response, 0.0, 1.0))
		var target_roll := -steering_input * clampf(absf(current_speed) / max_forward_speed, 0.0, 1.0) * 0.055 * body_roll_factor
		real_model.rotation.z = lerpf(real_model.rotation.z, target_roll, clampf(delta * 7.0, 0.0, 1.0))
		real_model.rotation.y = lerpf(real_model.rotation.y, -steering_input * drift_intensity * 0.08, clampf(delta * 5.0, 0.0, 1.0))
		var pitch_target := -throttle_input * 0.028
		real_model.rotation.x = lerpf(real_model.rotation.x, pitch_target, clampf(delta * 5.5, 0.0, 1.0))
	var chassis := get_node_or_null("OriginalPlaceholderBody") as MeshInstance3D
	if chassis:
		var base_body_height := float(chassis.get_meta("base_position_y", chassis.position.y))
		var impact_compression := -0.055 if collision_recovery_time > 0.0 else 0.0
		chassis.position.y = lerpf(chassis.position.y, base_body_height + impact_compression, clampf(delta * 16.0 * suspension_response, 0.0, 1.0))
		var target_roll := -steering_input * clampf(absf(current_speed) / max_forward_speed, 0.0, 1.0) * 0.075 * body_roll_factor
		chassis.rotation.z = lerpf(chassis.rotation.z, target_roll, clampf(delta * 7.0, 0.0, 1.0))
		var drift_yaw := -steering_input * drift_intensity * 0.12
		chassis.rotation.y = lerpf(chassis.rotation.y, drift_yaw, clampf(delta * 5.0, 0.0, 1.0))
	for wheel in get_children():
		if wheel is MeshInstance3D and wheel.name.begins_with("Wheel_") and wheel.name.contains("_-1.2"):
			wheel.rotation.y = -steering_input * 0.24

func _update_ai_inputs() -> void:
	if ai_waypoints.size() < 3:
		throttle_input = 0.0
		steering_input = 0.0
		return

	ai_target_index = posmod(ai_target_index, ai_waypoints.size())
	var current_waypoint := ai_waypoints[ai_target_index]
	if global_position.distance_to(current_waypoint) < 8.0:
		var previous_index := ai_target_index
		ai_target_index = (ai_target_index + 1) % ai_waypoints.size()
		if ai_target_index < previous_index:
			race_laps += 1
		race_waypoint_index = ai_target_index

	var lookahead := clampi(1 + roundi(absf(current_speed) / 22.0), 1, 3)
	var target_index := (ai_target_index + lookahead) % ai_waypoints.size()
	var target := ai_waypoints[target_index]
	var current_direction := (ai_waypoints[(ai_target_index + 1) % ai_waypoints.size()] - ai_waypoints[ai_target_index]).normalized()
	var next_direction := (ai_waypoints[(ai_target_index + 2) % ai_waypoints.size()] - ai_waypoints[(ai_target_index + 1) % ai_waypoints.size()]).normalized()
	var corner_angle := acos(clampf(current_direction.dot(next_direction), -1.0, 1.0))
	var corner_factor := calculate_ai_corner_speed_factor(corner_angle, surface_grip, ai_skill)
	var desired_speed := ai_cruise_speed * corner_factor
	var recovery_distance := global_position.distance_to(current_waypoint)
	var recovering := is_ai_recovery_needed(recovery_distance)
	if recovering:
		target = current_waypoint
		ai_lane_offset = move_toward(ai_lane_offset, 0.0, 8.0 * get_physics_process_delta_time())
		desired_speed = minf(desired_speed, ai_cruise_speed * 0.58)

	ai_traffic_scan_timer -= get_physics_process_delta_time()
	if ai_traffic_scan_timer <= 0.0:
		ai_traffic_scan_timer = 0.18
		ai_cached_traffic_offset = 0.0
		for other in get_tree().get_nodes_in_group("race_cars"):
			if other == self or not is_instance_valid(other) or not other is Node3D:
				continue
			var relative := global_transform.affine_inverse() * (other as Node3D).global_position
			var forward_distance := -relative.z
			if forward_distance > 1.0 and forward_distance < 11.0 and absf(relative.x) < 3.8:
				ai_cached_traffic_offset = choose_ai_overtake_side(relative.x)
				break
	var traffic_offset := ai_cached_traffic_offset
	if not is_zero_approx(traffic_offset):
		desired_speed = maxf(desired_speed, ai_cruise_speed * 0.92)
	ai_lane_offset = move_toward(ai_lane_offset, traffic_offset, 5.0 * get_physics_process_delta_time())
	target += global_transform.basis.x * ai_lane_offset
	var local_target := global_transform.affine_inverse() * target
	if recovering:
		steering_input = calculate_ai_recovery_steering(local_target)
	else:
		var heading_error := atan2(local_target.x, -local_target.z)
		steering_input = clampf(heading_error * lerpf(1.55, 2.0, clampf(ai_skill, 0.0, 1.0)), -1.0, 1.0)

	if current_speed > desired_speed + 1.5:
		throttle_input = -1.0
	elif current_speed < desired_speed - 1.0:
		throttle_input = 1.0
	else:
		throttle_input = 0.0

static func is_ai_recovery_needed(distance_to_waypoint: float, recovery_distance: float = 20.0) -> bool:
	if not is_finite(distance_to_waypoint) or not is_finite(recovery_distance):
		return true
	return distance_to_waypoint > clampf(recovery_distance, 8.0, 60.0)

static func calculate_ai_recovery_steering(local_target: Vector3) -> float:
	if not is_finite(local_target.x) or not is_finite(local_target.y) or not is_finite(local_target.z):
		return 0.0
	var flat_target := Vector2(local_target.x, -local_target.z)
	if flat_target.length_squared() <= 0.0001:
		return 0.0
	return clampf(atan2(flat_target.x, flat_target.y) * 1.9, -1.0, 1.0)

static func calculate_steering_direction_factor(speed: float) -> float:
	if not is_finite(speed):
		return 1.0
	return -1.0 if speed < -0.5 else 1.0

static func sanitize_weather_gravity_multiplier(value: float) -> float:
	if not is_finite(value):
		return 1.0
	return clampf(value, 0.45, 1.15)

static func sanitize_control_axis(value: float) -> float:
	if not is_finite(value):
		return 0.0
	return clampf(value, -1.0, 1.0)

static func calculate_drift_intensity(speed: float, steering: float, grip: float) -> float:
	if not is_finite(speed) or not is_finite(steering) or not is_finite(grip):
		return 0.0
	var safe_speed := clampf(absf(speed), 0.0, 1000.0)
	var safe_steering := sanitize_control_axis(steering)
	var safe_grip := clampf(grip, 0.3, 1.5)
	var speed_factor := clampf((safe_speed - 13.0) / 25.0, 0.0, 1.0)
	var steering_factor := clampf((absf(safe_steering) - 0.28) / 0.72, 0.0, 1.0)
	var low_grip_factor := clampf(1.18 - safe_grip, 0.35, 0.9)
	return clampf(speed_factor * steering_factor * low_grip_factor * 1.65, 0.0, 1.0)

static func sanitize_collision_impact(impact: float) -> float:
	if not is_finite(impact):
		return 0.0
	return clampf(impact, 0.0, 1.0)

static func calculate_collision_speed(speed: float, impact: float) -> float:
	if not is_finite(speed):
		return 0.0
	var severity := sanitize_collision_impact(impact)
	return speed * (1.0 - severity * 0.42)

static func calculate_collision_bounce(normal_velocity: float, impact: float) -> float:
	if not is_finite(normal_velocity):
		return 0.0
	var severity := sanitize_collision_impact(impact)
	return clampf(absf(normal_velocity) * 0.18 * severity, 0.0, 7.5)

static func calculate_collision_tangent_retention(impact: float) -> float:
	return lerpf(1.0, 0.38, sanitize_collision_impact(impact))

static func calculate_brake_light_energy(throttle: float) -> float:
	return 2.7 if throttle < -0.05 else 1.6

static func sanitize_grip_component(value: float, fallback: float, minimum: float, maximum: float) -> float:
	if not is_finite(value):
		return fallback
	return clampf(value, minimum, maximum)

static func calculate_effective_grip(surface_value: float, vehicle_value: float, oil_multiplier: float) -> float:
	var safe_surface := sanitize_grip_component(surface_value, 1.0, 0.3, 1.5)
	var safe_vehicle := sanitize_grip_component(vehicle_value, 1.0, 0.3, 1.5)
	var safe_oil := sanitize_grip_component(oil_multiplier, 1.0, 0.35, 1.0)
	return safe_surface * safe_vehicle * safe_oil

static func calculate_ai_corner_speed_factor(corner_angle: float, grip: float, skill: float = 0.88) -> float:
	var safe_angle := clampf(corner_angle, 0.0, PI) if is_finite(corner_angle) else 0.0
	var safe_grip := clampf(grip, 0.55, 1.1) if is_finite(grip) else 1.0
	var safe_skill := clampf(skill, 0.0, 1.0) if is_finite(skill) else 0.88
	var severity := clampf((safe_angle - 0.12) / 1.35, 0.0, 1.0)
	var skill_factor := lerpf(0.94, 1.0, safe_skill)
	return clampf((1.0 - severity * 0.38) * safe_grip * skill_factor, 0.48, 1.0)

func _update_ai_powerup_usage(delta: float) -> void:
	if held_powerup.is_empty():
		ai_power_scan_timer = 0.0
		return
	if held_powerup == "shield" and should_ai_use_shield(slow_time > 0.0, oil_grip_time > 0.0, emp_time > 0.0):
		activate_powerup()
		return
	if held_powerup == "surge" and should_ai_use_powerup("surge", INF, current_speed, ai_cruise_speed, false, boost_time > 0.0):
		activate_powerup()
		return
	if held_powerup != "emp" and held_powerup != "pulse":
		return
	ai_power_scan_timer -= delta
	if ai_power_scan_timer > 0.0:
		return
	ai_power_scan_timer = 0.2
	ai_cached_nearest_rival_distance = INF
	ai_cached_nearest_human_distance = INF
	for other in get_tree().get_nodes_in_group("race_cars"):
		if other == self or not is_instance_valid(other) or not other is Node3D:
			continue
		var distance := global_position.distance_to((other as Node3D).global_position)
		ai_cached_nearest_rival_distance = minf(ai_cached_nearest_rival_distance, distance)
		if not bool(other.get("ai_controlled")):
			ai_cached_nearest_human_distance = minf(ai_cached_nearest_human_distance, distance)
	if held_powerup == "emp" and should_ai_use_powerup("emp", ai_cached_nearest_rival_distance, current_speed, ai_cruise_speed, false, false):
		activate_powerup()
	elif held_powerup == "pulse" and should_ai_use_powerup("pulse", ai_cached_nearest_human_distance, current_speed, ai_cruise_speed, false, false):
		activate_powerup()

static func should_ai_use_shield(slowed: bool, oil_slipping: bool, emp_disrupted: bool) -> bool:
	return slowed or oil_slipping or emp_disrupted

static func should_ai_use_powerup(power_type: String, target_distance: float, current_speed_value: float, cruise_speed: float, slowed: bool, boosting: bool) -> bool:
	match power_type:
		"pulse":
			return target_distance <= PULSE_RADIUS
		"shield":
			return slowed
		"surge":
			return current_speed_value > cruise_speed * 0.6 and not boosting
		"emp":
			return target_distance <= 18.0
	return false

static func choose_ai_overtake_side(relative_x: float) -> float:
	if not is_finite(relative_x):
		return -3.1
	return -3.1 if relative_x >= 0.0 else 3.1

static func advance_race_progress(waypoint_index: int, laps: int, waypoint_count: int, distance_to_waypoint: float, threshold: float = 8.0) -> Dictionary:
	if waypoint_count <= 0:
		return {"waypoint_index": 0, "laps": clampi(laps, 0, 1000000000), "advanced": false}
	var safe_index := clampi(waypoint_index, 0, waypoint_count - 1)
	var safe_laps := clampi(laps, 0, 1000000000)
	if not is_finite(distance_to_waypoint) or not is_finite(threshold) or threshold <= 0.0 or distance_to_waypoint >= threshold:
		return {"waypoint_index": safe_index, "laps": safe_laps, "advanced": false}
	var next_index := (safe_index + 1) % waypoint_count
	if next_index < safe_index:
		safe_laps = mini(safe_laps + 1, 1000000000)
	return {"waypoint_index": next_index, "laps": safe_laps, "advanced": true}

func _update_player_race_progress() -> void:
	if ai_waypoints.is_empty():
		return
	var current_index := clampi(race_waypoint_index, 0, ai_waypoints.size() - 1)
	var distance := global_position.distance_to(ai_waypoints[current_index])
	var progress := advance_race_progress(current_index, race_laps, ai_waypoints.size(), distance)
	race_waypoint_index = int(progress["waypoint_index"])
	race_laps = int(progress["laps"])

func collect_powerup(power_type: String) -> bool:
	if not POWERUP_TYPES.has(power_type) or not held_powerup.is_empty():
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
			activate_shield(POWERUP_DURATION)
		"surge":
				boost_time = maxf(boost_time, BOOST_DURATION * 2.0)
		"emp":
			for rival in get_tree().get_nodes_in_group("race_cars"):
				if rival == self or not is_instance_valid(rival):
					continue
				if global_position.distance_to(rival.global_position) <= 18.0 and rival.has_method("apply_emp"):
					rival.apply_emp(1.8)
	held_powerup = ""

func activate_shield(duration: float) -> void:
	var safe_duration := sanitize_effect_duration(duration)
	if safe_duration <= 0.0:
		return
	shield_time = maxf(shield_time, safe_duration)
	slow_time = 0.0
	slow_multiplier = 1.0
	oil_grip_time = 0.0
	oil_grip_multiplier = 1.0
	emp_time = 0.0

func apply_emp(duration: float) -> void:
	var safe_duration := sanitize_effect_duration(duration)
	if safe_duration <= 0.0 or shield_time > 0.0:
		return
	emp_time = maxf(emp_time, safe_duration)
	boost_time = 0.0

func apply_slow(duration: float, multiplier: float) -> void:
	var safe_duration := sanitize_effect_duration(duration)
	if safe_duration <= 0.0 or shield_time > 0.0:
		return
	var safe_multiplier := sanitize_grip_component(multiplier, 1.0, 0.2, 1.0)
	if safe_multiplier >= 1.0:
		return
	slow_time = maxf(slow_time, safe_duration)
	slow_multiplier = minf(slow_multiplier, safe_multiplier)

func apply_oil_effect(duration: float, speed_multiplier: float, grip_multiplier: float) -> void:
	apply_surface_effect(duration, speed_multiplier, grip_multiplier)

func apply_surface_effect(duration: float, speed_multiplier: float, grip_multiplier: float) -> void:
	var safe_duration := sanitize_effect_duration(duration)
	if shield_time > 0.0 or safe_duration <= 0.0:
		return
	apply_slow(safe_duration, speed_multiplier)
	var safe_grip := sanitize_grip_component(grip_multiplier, 1.0, 0.35, 1.0)
	oil_grip_time = maxf(oil_grip_time, safe_duration)
	oil_grip_multiplier = minf(oil_grip_multiplier, safe_grip)

func grant_track_boost(duration: float) -> bool:
	var safe_duration := sanitize_effect_duration(duration, 10.0)
	if emp_time > 0.0 or safe_duration <= 0.0:
		return false
	boost_time = maxf(boost_time, safe_duration)
	return true

func apply_customization(config) -> void:
	var vehicle_profile: Dictionary = VehicleCatalog.get_vehicle(int(config.vehicle_class))
	max_forward_speed = float(vehicle_profile["top_speed"])
	max_reverse_speed = MAX_REVERSE_SPEED * (max_forward_speed / MAX_FORWARD_SPEED)
	acceleration_force = float(vehicle_profile["acceleration"])
	brake_force = float(vehicle_profile["braking"])
	steering_rate = float(vehicle_profile["steering"])
	vehicle_grip = float(vehicle_profile["grip"])
	suspension_response = float(vehicle_profile.get("suspension_response", 1.0))
	body_roll_factor = float(vehicle_profile.get("body_roll_factor", 1.0))
	var chassis := get_node_or_null("OriginalPlaceholderBody") as MeshInstance3D
	var cabin := get_node_or_null("Cabin") as MeshInstance3D
	var style_index := clampi(int(config.vehicle_style), 0, 2)
	var body_sizes := [Vector3(0.95, 0.34, 1.9), Vector3(1.025, 0.36, 2.1), Vector3(0.91, 0.31, 1.73)]
	var body_heights := [0.45, 0.48, 0.42]
	var hitbox_sizes := [Vector3(1.9, 1.1, 3.8), Vector3(2.05, 1.15, 4.2), Vector3(1.82, 1.0, 3.45)]
	var collision_shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if chassis:
		chassis.scale = body_sizes[style_index]
		chassis.position.y = body_heights[style_index]
		chassis.set_meta("base_position_y", chassis.position.y)
	if collision_shape and collision_shape.shape is BoxShape3D:
		(collision_shape.shape as BoxShape3D).size = hitbox_sizes[style_index]
	var class_shape_factors := [
		Vector3(1.0, 1.0, 1.0), Vector3(0.94, 0.92, 1.04),
		Vector3(1.08, 1.05, 1.04), Vector3(0.98, 0.9, 0.98),
		Vector3(1.0, 1.08, 1.0), Vector3(1.02, 0.92, 1.08),
		Vector3(1.03, 0.88, 1.1), Vector3(1.12, 1.12, 1.02),
		Vector3(0.96, 0.94, 0.98), Vector3(1.08, 0.78, 1.14)
	]
	var body_factor: Vector3 = class_shape_factors[clampi(int(config.vehicle_class), 0, class_shape_factors.size() - 1)]
	if chassis:
		chassis.scale = body_sizes[style_index] * body_factor
		chassis.set_meta("base_position_y", chassis.position.y)
	if collision_shape and collision_shape.shape is BoxShape3D:
		(collision_shape.shape as BoxShape3D).size = hitbox_sizes[style_index] * body_factor
	if cabin and cabin.mesh is SphereMesh:
		match int(config.vehicle_style):
			0:
				cabin.scale = Vector3(0.72, 0.29, 0.82)
				cabin.position = Vector3(0, 1.0, -0.15)
			1:
				cabin.scale = Vector3(0.75, 0.29, 0.75)
				cabin.position = Vector3(0, 1.04, 0.12)
			2:
				cabin.scale = Vector3(0.68, 0.25, 0.69)
				cabin.position = Vector3(0, 0.92, -0.22)
		var cabin_sizes := [Vector3(0.72, 0.29, 0.82), Vector3(0.75, 0.29, 0.75), Vector3(0.68, 0.25, 0.69)]
		cabin.scale = cabin_sizes[style_index] * Vector3(body_factor.x, 1.0, body_factor.z)
	if cabin and cabin.material_override:
		var glass_material := (cabin.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		var tint_colors := [Color("#243c4c"), Color("#102b3b"), Color("#07141e"), Color("#536b78")]
		glass_material.albedo_color = tint_colors[clampi(int(config.window_tint), 0, tint_colors.size() - 1)]
		glass_material.metallic = 0.28
		glass_material.roughness = 0.18
		cabin.material_override = glass_material
	for stripe_name in ["VinylStripeLeft", "VinylStripeRight"]:
		var stripe := chassis.get_node_or_null(stripe_name) as MeshInstance3D if chassis else null
		if stripe and stripe.material_override:
			var vinyl := (stripe.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			vinyl.albedo_color = config.vinyl_color
			stripe.material_override = vinyl
			stripe.visible = int(config.vinyl_style) > 0
	var neon_material := StandardMaterial3D.new()
	neon_material.albedo_color = config.neon_color
	neon_material.emission_enabled = true
	neon_material.emission = config.neon_color
	neon_material.emission_energy_multiplier = 1.4
	for neon_name in ["NeonLeft", "NeonRight"]:
		var neon := get_node_or_null("BodyKit/" + neon_name) as MeshInstance3D
		if neon:
			neon.visible = bool(config.neon_enabled)
			neon.material_override = neon_material
	if chassis and chassis.material_override is StandardMaterial3D:
		var paint := (chassis.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		paint.albedo_color = config.paint_color
		paint.metallic = config.paint_metallic
		paint.roughness = config.paint_roughness
		paint.clearcoat_enabled = config.paint_metallic > 0.25
		paint.clearcoat = 0.72 if config.paint_metallic > 0.25 else 0.0
		paint.clearcoat_roughness = clampf(config.paint_roughness * 0.35, 0.04, 0.35)
		chassis.material_override = paint
	for panel_name in ["RoofPanel", "HoodPanel", "RearDeckPanel"]:
		var paint_panel := get_node_or_null(panel_name) as MeshInstance3D
		if paint_panel and paint_panel.material_override is StandardMaterial3D:
			var panel_paint := (paint_panel.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			panel_paint.albedo_color = config.paint_color
			panel_paint.metallic = config.paint_metallic
			panel_paint.roughness = config.paint_roughness
			paint_panel.material_override = panel_paint
	var spoiler := get_node_or_null("BodyKit/Spoiler") as Node3D
	var front_bumper := get_node_or_null("BodyKit/FrontBumper") as Node3D
	var rear_bumper := get_node_or_null("BodyKit/RearBumper") as Node3D
	var side_skirts := get_node_or_null("BodyKit/SideSkirts") as Node3D
	var hood := get_node_or_null("BodyKit/Hood") as MeshInstance3D
	if spoiler:
		spoiler.visible = int(config.spoiler_style) > 0
		spoiler.scale = Vector3(1.0 + float(config.spoiler_style) * 0.12, 1.0, 1.0)
	if front_bumper:
		front_bumper.scale.x = 1.0 + float(config.bumper_style) * 0.08
	if rear_bumper:
		rear_bumper.scale.x = 1.0 + float(config.bumper_style) * 0.08
	if side_skirts:
		side_skirts.visible = int(config.skirt_style) > 0
		side_skirts.scale.y = 1.0 + float(config.skirt_style) * 0.08
	if hood and hood.material_override:
		var hood_material := (hood.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		hood_material.albedo_color = config.accent_color if int(config.hood_style) > 0 else config.paint_color
		hood.material_override = hood_material
		hood.visible = int(config.hood_style) > 0
	for wheel in get_children():
		if wheel is MeshInstance3D and wheel.name.begins_with("Wheel_") and wheel.material_override:
			var rubber := (wheel.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			rubber.albedo_color = config.wheel_color
			wheel.material_override = rubber
			var wheel_side := signf(wheel.position.x)
			var wheel_front := signf(wheel.position.z)
			wheel.position.x = wheel_side * (1.0 + (body_factor.x - 1.0) * 0.8)
			wheel.position.z = wheel_front * (1.2 + (body_factor.z - 1.0) * 0.7)
			wheel.position.y = config.ride_height + 0.25
			var drag_rear_factor := 1.0
			if style_index == 2 and wheel_front > 0.0:
				drag_rear_factor = 1.38
			wheel.scale = Vector3(config.wheel_scale * drag_rear_factor, config.wheel_scale, config.wheel_scale * drag_rear_factor)
	var style_details := get_node_or_null("BodyStyleDetails") as Node3D
	if style_details:
		var street_details := style_details.get_node_or_null("StreetRacer")
		var supercar_details := style_details.get_node_or_null("SupercarLow")
		var drag_details := style_details.get_node_or_null("DragSpec")
		if street_details: street_details.visible = style_index == 0
		if supercar_details: supercar_details.visible = style_index == 1
		if drag_details: drag_details.visible = style_index == 2


func _build_style_visuals() -> void:
	# Piezas específicas por categoría. Se mantienen ligeras para Android.
	var root := Node3D.new()
	root.name = "BodyStyleDetails"
	add_child(root)

	var street := Node3D.new()
	street.name = "StreetRacer"
	root.add_child(street)
	var flare_material := StandardMaterial3D.new()
	flare_material.albedo_color = Color("#202832")
	flare_material.metallic = 0.38
	flare_material.roughness = 0.3
	for side in [-1.0, 1.0]:
		for wheel_z in [-1.2, 1.2]:
			_add_style_box(street, "WidebodyFlare", Vector3(side * 0.99, 0.57, wheel_z), Vector3(0.16, 0.27, 0.82), flare_material)
	_add_style_box(street, "FrontSplitter", Vector3(0.0, 0.12, -2.06), Vector3(2.05, 0.07, 0.38), flare_material)
	_add_style_box(street, "RearDiffuser", Vector3(0.0, 0.12, 2.02), Vector3(1.72, 0.12, 0.34), flare_material)
	_add_style_box(street, "LeftSideSkirt", Vector3(-0.91, 0.23, 0.0), Vector3(0.13, 0.16, 2.45), flare_material)
	_add_style_box(street, "RightSideSkirt", Vector3(0.91, 0.23, 0.0), Vector3(0.13, 0.16, 2.45), flare_material)
	_add_style_box(street, "RearWingBlade", Vector3(0.0, 1.24, 1.62), Vector3(2.05, 0.10, 0.34), flare_material)
	for side in [-0.72, 0.72]:
		_add_style_box(street, "RearWingSupport", Vector3(side, 0.91, 1.62), Vector3(0.10, 0.58, 0.12), flare_material)
	for side in [-0.38, 0.0, 0.38]:
		_add_style_box(street, "HoodVent", Vector3(side, 0.72, -1.18), Vector3(0.16, 0.025, 0.48), flare_material)

	var supercar := Node3D.new()
	supercar.name = "SupercarLow"
	root.add_child(supercar)
	var intake_material := StandardMaterial3D.new()
	intake_material.albedo_color = Color("#101820")
	intake_material.metallic = 0.5
	intake_material.roughness = 0.24
	for side in [-1.0, 1.0]:
		_add_style_box(supercar, "SideAirIntake", Vector3(side * 0.91, 0.49, 0.48), Vector3(0.045, 0.23, 0.68), intake_material)
	_add_style_box(supercar, "LowFrontSplitter", Vector3(0.0, 0.10, -2.08), Vector3(2.0, 0.06, 0.42), intake_material)
	for side in [-0.48, 0.0, 0.48]:
		_add_style_box(supercar, "DiffuserFin", Vector3(side, 0.12, 1.98), Vector3(0.055, 0.18, 0.34), intake_material)

	var drag := Node3D.new()
	drag.name = "DragSpec"
	root.add_child(drag)
	var scoop_material := StandardMaterial3D.new()
	scoop_material.albedo_color = Color("#171b20")
	scoop_material.metallic = 0.58
	scoop_material.roughness = 0.27
	_add_style_box(drag, "HoodScoopBase", Vector3(0.0, 0.84, -1.02), Vector3(0.72, 0.20, 0.62), scoop_material)
	_add_style_box(drag, "HoodScoopOpening", Vector3(0.0, 0.96, -1.08), Vector3(0.48, 0.035, 0.40), _make_emissive_material(Color("#080b10"), 0.0))
	_add_style_box(drag, "DragRearWing", Vector3(0.0, 1.22, 1.62), Vector3(2.12, 0.10, 0.38), scoop_material)
	for side in [-0.78, 0.78]:
		_add_style_box(drag, "DragWingSupport", Vector3(side, 0.96, 1.62), Vector3(0.10, 0.48, 0.12), scoop_material)

	street.visible = true
	supercar.visible = false
	drag.visible = false


func _add_style_box(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	part.mesh = mesh
	part.position = at
	part.material_override = material
	parent.add_child(part)



func _build_real_car_panels() -> void:
	var dark_carbon := StandardMaterial3D.new()
	dark_carbon.albedo_color = Color("#111820")
	dark_carbon.metallic = 0.42
	dark_carbon.roughness = 0.3
	var glass_material := StandardMaterial3D.new()
	glass_material.albedo_color = Color("#07131c")
	glass_material.metallic = 0.48
	glass_material.roughness = 0.12
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_material.albedo_color.a = 0.92
	glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var roof_material := StandardMaterial3D.new()
	roof_material.albedo_color = Color("#202a34")
	roof_material.metallic = 0.68
	roof_material.roughness = 0.24
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#8796a4")
	metal.metallic = 0.88
	metal.roughness = 0.2
	# Cabin roof and sloped safety glass replace the flat, box-like cockpit.
	var roof := MeshInstance3D.new()
	roof.name = "SculptedCabinRoof"
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(1.18, 0.105, 0.92)
	roof.mesh = roof_mesh
	roof.position = Vector3(0.0, 1.075, 0.04)
	roof.material_override = roof_material
	add_child(roof)
	_add_car_glass_panel("FrontWindshield", PackedVector3Array([
		Vector3(-0.69, 0.73, -0.70), Vector3(0.69, 0.73, -0.70),
		Vector3(0.53, 1.02, -0.35), Vector3(-0.53, 1.02, -0.35)
	]), glass_material)
	_add_car_glass_panel("RearWindow", PackedVector3Array([
		Vector3(-0.53, 1.02, 0.43), Vector3(0.53, 1.02, 0.43),
		Vector3(0.70, 0.72, 0.78), Vector3(-0.70, 0.72, 0.78)
	]), glass_material)
	for side in [-1.0, 1.0]:
		_add_style_box(self, "FrontAirIntake", Vector3(side * 0.48, 0.34, -2.035), Vector3(0.48, 0.16, 0.045), dark_carbon)
		_add_style_box(self, "HoodHeatExtractor", Vector3(side * 0.34, 0.72, -1.13), Vector3(0.22, 0.025, 0.44), dark_carbon)
		_add_car_glass_panel(
			"SideWindowLeft" if side < 0.0 else "SideWindowRight",
			PackedVector3Array([
				Vector3(side * 0.82, 0.79, -0.55),
				Vector3(side * 0.82, 0.79, 0.45),
				Vector3(side * 0.82, 1.02, 0.38),
				Vector3(side * 0.82, 1.02, -0.32)
			]),
			glass_material
		)
		_add_style_box(self, "CarbonSideSkirt", Vector3(side * 0.91, 0.22, 0.0), Vector3(0.12, 0.14, 2.45), dark_carbon)
		_add_style_box(self, "ExhaustTip", Vector3(side * 0.42, 0.27, 2.04), Vector3(0.20, 0.15, 0.24), metal)
	for side in [-0.52, -0.26, 0.0, 0.26, 0.52]:
		_add_style_box(self, "RearDiffuserFin", Vector3(side, 0.12, 1.91), Vector3(0.045, 0.16, 0.38), dark_carbon)
	_add_style_box(self, "CarbonFrontSplitter", Vector3(0.0, 0.105, -2.08), Vector3(1.92, 0.055, 0.34), dark_carbon)


func _add_car_glass_panel(label: String, corners: PackedVector3Array, material: Material) -> void:
	if corners.size() != 4:
		return
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.add_vertex(corners[0])
	surface.add_vertex(corners[1])
	surface.add_vertex(corners[2])
	surface.add_vertex(corners[0])
	surface.add_vertex(corners[2])
	surface.add_vertex(corners[3])
	surface.generate_normals()
	var panel := MeshInstance3D.new()
	panel.name = label
	panel.mesh = surface.commit()
	panel.material_override = material
	add_child(panel)


func _create_racing_body_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Perfil longitudinal con frontal bajo, hombros anchos y cola corta.
	var sections := [
		Vector3(0.58, 0.22, -2.02),
		Vector3(0.72, 0.31, -1.86),
		Vector3(0.84, 0.39, -1.58),
		Vector3(0.91, 0.46, -1.12),
		Vector3(0.94, 0.49, -0.55),
		Vector3(0.94, 0.49, 0.55),
		Vector3(0.91, 0.46, 1.12),
		Vector3(0.86, 0.40, 1.55),
		Vector3(0.76, 0.33, 1.82),
		Vector3(0.63, 0.25, 1.98)
	]
	var rings: Array[PackedVector3Array] = []
	for section in sections:
		var w: float = section.x
		var h: float = section.y
		var z: float = section.z
		var ring := PackedVector3Array([
			Vector3(-w * 0.92, 0.015, z),
			Vector3(-w, h * 0.25, z),
			Vector3(-w * 0.91, h * 0.62, z),
			Vector3(-w * 0.68, h * 0.94, z),
			Vector3(w * 0.68, h * 0.94, z),
			Vector3(w * 0.91, h * 0.62, z),
			Vector3(w, h * 0.25, z),
			Vector3(w * 0.92, 0.015, z)
		])
		rings.append(ring)
	for section_index in range(rings.size() - 1):
		var near_ring := rings[section_index]
		var far_ring := rings[section_index + 1]
		for edge in range(near_ring.size()):
			var next_edge := (edge + 1) % near_ring.size()
			var a: Vector3 = near_ring[edge]
			var b: Vector3 = near_ring[next_edge]
			var c: Vector3 = far_ring[next_edge]
			var d: Vector3 = far_ring[edge]
			surface.add_vertex(a)
			surface.add_vertex(b)
			surface.add_vertex(c)
			surface.add_vertex(a)
			surface.add_vertex(c)
			surface.add_vertex(d)
	# Cierra ambos extremos para que la carrocería no quede abierta.
	var front_center := Vector3(0.0, 0.18, sections[0].z)
	var rear_center := Vector3(0.0, 0.18, sections[sections.size() - 1].z)
	for edge in range(rings[0].size()):
		var next_edge := (edge + 1) % rings[0].size()
		surface.add_vertex(front_center)
		surface.add_vertex(rings[0][next_edge])
		surface.add_vertex(rings[0][edge])
		var last_ring := rings[rings.size() - 1]
		surface.add_vertex(rear_center)
		surface.add_vertex(last_ring[edge])
		surface.add_vertex(last_ring[next_edge])
	surface.generate_normals()
	return surface.commit()


func _build_imported_sports_car() -> bool:
	var model_resource: Resource = load("res://assets/models/red_sports_car.glb")
	if not model_resource is PackedScene:
		return false

	var model_root := (model_resource as PackedScene).instantiate()
	if not model_root is Node3D:
		model_root.free()
		return false

	model_root.name = "RealSportsCarModel"
	# El GLB de origen viene orientado hacia +Z; el vehículo conduce hacia -Z.
	# Girarlo 180° alinea morro, faros, aceleración y cámara de persecución.
	model_root.rotation.y = PI
	model_root.scale = Vector3(2.0, 2.0, 2.0)
	model_root.position = Vector3(0.0, 0.54, 0.0)
	add_child(model_root)

	# Mantiene una colisión de tamaño real aunque el modelo visual sea externo.
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.1, 3.8)
	collision.shape = shape
	collision.position.y = 0.5
	add_child(collision)

	var headlight_material := _make_emissive_material(Color("#dff6ff"), 2.4)
	rear_light_material = _make_emissive_material(Color("#ff263f"), 1.6)
	for side in [-1.0, 1.0]:
		var headlamp := MeshInstance3D.new()
		headlamp.name = "RealHeadlampLens"
		var headlamp_mesh := BoxMesh.new()
		headlamp_mesh.size = Vector3(0.30, 0.075, 0.045)
		headlamp.mesh = headlamp_mesh
		headlamp.position = Vector3(side * 0.55, 0.56, -1.88)
		headlamp.material_override = headlight_material
		add_child(headlamp)
		var tail_lamp := MeshInstance3D.new()
		tail_lamp.name = "RealTailLampLens"
		var tail_mesh := BoxMesh.new()
		tail_mesh.size = Vector3(0.34, 0.085, 0.045)
		tail_lamp.mesh = tail_mesh
		tail_lamp.position = Vector3(side * 0.55, 0.55, 1.88)
		tail_lamp.material_override = rear_light_material
		add_child(tail_lamp)
		if not ai_controlled:
			var beam := SpotLight3D.new()
			beam.name = "HeadlightBeam"
			beam.position = Vector3(side * 0.55, 0.58, -1.88)
			beam.rotation_degrees = Vector3(-3.0, 0.0, 0.0)
			beam.light_color = Color("#dceeff")
			beam.light_energy = 3.2
			beam.spot_range = 42.0
			beam.spot_angle = 34.0
			beam.shadow_enabled = false
			add_child(beam)
			headlight_lights.append(beam)

	return true


func _build_placeholder_car() -> void:
	var chassis := MeshInstance3D.new()
	chassis.name = "OriginalPlaceholderBody"
	# Carrocería baja y facetada: capó, laterales y parte trasera forman
	# una sola malla optimizada en lugar de una esfera estirada.
	chassis.mesh = _create_racing_body_mesh()
	chassis.scale = Vector3.ONE
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.04, 0.48, 0.88)
	paint.metallic = 0.45
	paint.roughness = 0.32
	chassis.material_override = paint
	chassis.position.y = 0.45
	chassis.set_meta("base_position_y", chassis.position.y)
	add_child(chassis)
	var headlight_material := _make_emissive_material(Color("#dff6ff"), 2.4)
	rear_light_material = _make_emissive_material(Color("#ff263f"), 1.6)
	for side in [-1.0, 1.0]:
		_add_light_strip(chassis, "Headlight", Vector3(side * 0.58, 0.08, -1.92), Vector3(0.42, 0.12, 0.04), headlight_material)
		_add_light_strip(chassis, "Taillight", Vector3(side * 0.58, 0.08, 1.92), Vector3(0.42, 0.12, 0.04), rear_light_material)
		# Focos reales para iluminar la carretera; solo el coche del jugador los usa.
		if not ai_controlled:
			var beam := SpotLight3D.new()
			beam.name = "HeadlightBeam"
			beam.position = Vector3(side * 0.55, 0.58, -1.88)
			beam.rotation_degrees = Vector3(-3.0, 0.0, 0.0)
			beam.light_color = Color("#dceeff")
			beam.light_energy = 3.2
			beam.spot_range = 42.0
			beam.spot_angle = 34.0
			beam.shadow_enabled = false
			add_child(beam)
			headlight_lights.append(beam)
	for side in [-1.0, 1.0]:
		var stripe := MeshInstance3D.new()
		stripe.name = "VinylStripeLeft" if side < 0.0 else "VinylStripeRight"
		var stripe_mesh := BoxMesh.new()
		stripe_mesh.size = Vector3(0.16, 0.018, 3.15)
		stripe.mesh = stripe_mesh
		stripe.position = Vector3(side * 0.34, 0.334, 0.0)
		var stripe_material := StandardMaterial3D.new()
		stripe_material.albedo_color = Color("#f4f2e8")
		stripe.material_override = stripe_material
		stripe.visible = false
		chassis.add_child(stripe)

	var hood_panel := MeshInstance3D.new()
	hood_panel.name = "HoodPanel"
	var hood_panel_mesh := BoxMesh.new()
	hood_panel_mesh.size = Vector3(1.38, 0.10, 0.88)
	hood_panel.mesh = hood_panel_mesh
	hood_panel.position = Vector3(0.0, 0.73, -1.04)
	hood_panel.material_override = paint
	add_child(hood_panel)

	var rear_deck := MeshInstance3D.new()
	rear_deck.name = "RearDeckPanel"
	var rear_deck_mesh := BoxMesh.new()
	rear_deck_mesh.size = Vector3(1.38, 0.10, 0.72)
	rear_deck.mesh = rear_deck_mesh
	rear_deck.position = Vector3(0.0, 0.72, 1.18)
	rear_deck.material_override = paint
	add_child(rear_deck)

	var grille_material := StandardMaterial3D.new()
	grille_material.albedo_color = Color("#101820")
	grille_material.metallic = 0.42
	for side in [-1.0, 1.0]:
		var door_trim := MeshInstance3D.new()
		door_trim.name = "DoorTrim"
		var trim_mesh := BoxMesh.new()
		trim_mesh.size = Vector3(0.035, 0.28, 0.82)
		door_trim.mesh = trim_mesh
		door_trim.position = Vector3(side * 0.945, 0.56, 0.08)
		door_trim.material_override = grille_material
		add_child(door_trim)

	var front_grille := MeshInstance3D.new()
	front_grille.name = "FrontGrille"
	var grille_mesh := BoxMesh.new()
	grille_mesh.size = Vector3(0.66, 0.12, 0.035)
	front_grille.mesh = grille_mesh
	front_grille.position = Vector3(0.0, 0.34, -2.005)
	front_grille.material_override = grille_material
	add_child(front_grille)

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
			var hub := MeshInstance3D.new()
			hub.name = "WheelHub"
			var hub_mesh := CylinderMesh.new()
			hub_mesh.top_radius = 0.22
			hub_mesh.bottom_radius = 0.22
			hub_mesh.height = 0.30
			hub_mesh.radial_segments = 16
			hub.mesh = hub_mesh
			var hub_material := StandardMaterial3D.new()
			hub_material.albedo_color = Color("#a9b8c8")
			hub_material.metallic = 0.78
			hub_material.roughness = 0.24
			hub.material_override = hub_material
			wheel.add_child(hub)

			# Five metallic spokes and a colored brake caliper make each wheel read as a racing rim.
			var rim_material := StandardMaterial3D.new()
			rim_material.albedo_color = Color("#d7e2ed")
			rim_material.metallic = 0.86
			rim_material.roughness = 0.2
			for spoke_index in range(5):
				var spoke_angle: float = TAU * float(spoke_index) / 5.0
				var spoke := MeshInstance3D.new()
				spoke.name = "RimSpoke"
				var spoke_mesh := BoxMesh.new()
				spoke_mesh.size = Vector3(0.085, 0.075, 0.34)
				spoke.mesh = spoke_mesh
				spoke.position = Vector3(sin(spoke_angle) * 0.13, 0.17, cos(spoke_angle) * 0.13)
				spoke.rotation.y = spoke_angle
				spoke.material_override = rim_material
				wheel.add_child(spoke)

			var brake_caliper := MeshInstance3D.new()
			brake_caliper.name = "BrakeCaliper"
			var caliper_mesh := BoxMesh.new()
			caliper_mesh.size = Vector3(0.16, 0.12, 0.22)
			brake_caliper.mesh = caliper_mesh
			brake_caliper.position = Vector3(-0.22, 0.16, -0.08)
			var caliper_material := StandardMaterial3D.new()
			caliper_material.albedo_color = Color("#d93442")
			caliper_material.metallic = 0.28
			brake_caliper.material_override = caliper_material
			wheel.add_child(brake_caliper)

	var mirror_material := StandardMaterial3D.new()
	mirror_material.albedo_color = Color("#102b3b")
	mirror_material.metallic = 0.32
	mirror_material.roughness = 0.22
	for side in [-1.0, 1.0]:
		var mirror := MeshInstance3D.new()
		mirror.name = "SideMirror"
		var mirror_mesh := SphereMesh.new()
		mirror_mesh.radius = 0.18
		mirror_mesh.height = 0.24
		mirror_mesh.radial_segments = 12
		mirror_mesh.rings = 8
		mirror.mesh = mirror_mesh
		mirror.scale = Vector3(1.25, 0.72, 0.9)
		mirror.position = Vector3(side * 0.88, 0.83, -0.42)
		mirror.material_override = mirror_material
		add_child(mirror)

	var front_fascia := MeshInstance3D.new()
	front_fascia.name = "FrontFascia"
	var fascia_mesh := BoxMesh.new()
	fascia_mesh.size = Vector3(1.42, 0.15, 0.08)
	front_fascia.mesh = fascia_mesh
	front_fascia.position = Vector3(0.0, 0.25, -1.94)
	var fascia_material := StandardMaterial3D.new()
	fascia_material.albedo_color = Color("#17232d")
	fascia_material.metallic = 0.25
	front_fascia.material_override = fascia_material
	add_child(front_fascia)

	var kit := Node3D.new()
	kit.name = "BodyKit"
	add_child(kit)
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color("#20d8ff")
	accent.metallic = 0.35
	accent.roughness = 0.3
	_add_kit_box(kit, "FrontBumper", Vector3(0, 0.20, -1.98), Vector3(2.0, 0.24, 0.32), accent)
	_add_kit_box(kit, "RearBumper", Vector3(0, 0.20, 1.98), Vector3(2.0, 0.24, 0.32), accent)
	var skirts := Node3D.new()
	skirts.name = "SideSkirts"
	kit.add_child(skirts)
	for side in [-1.0, 1.0]:
		_add_kit_box(skirts, "Skirt", Vector3(side * 0.98, 0.12, 0.0), Vector3(0.16, 0.22, 2.6), accent)
	var spoiler := Node3D.new()
	spoiler.name = "Spoiler"
	kit.add_child(spoiler)
	_add_kit_box(spoiler, "Wing", Vector3(0, 1.12, 1.55), Vector3(2.1, 0.12, 0.42), accent)
	for side in [-0.72, 0.72]:
		_add_kit_box(spoiler, "Support", Vector3(side, 0.86, 1.55), Vector3(0.12, 0.48, 0.12), accent)
	for side in [-1.0, 1.0]:
		var neon := MeshInstance3D.new()
		neon.name = "NeonLeft" if side < 0.0 else "NeonRight"
		var neon_mesh := BoxMesh.new()
		neon_mesh.size = Vector3(0.055, 0.035, 2.5)
		neon.mesh = neon_mesh
		neon.position = Vector3(side * 0.88, 0.13, 0.0)
		neon.visible = false
		kit.add_child(neon)
	var hood := MeshInstance3D.new()
	hood.name = "Hood"
	var hood_mesh := BoxMesh.new()
	hood_mesh.size = Vector3(1.12, 0.07, 1.0)
	hood.mesh = hood_mesh
	hood.position = Vector3(0, 0.77, -0.95)
	hood.material_override = accent
	kit.add_child(hood)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.1, 3.8)
	collision.shape = shape
	collision.position.y = 0.5
	add_child(collision)

func _build_boost_effect() -> void:
	boost_particles = CPUParticles3D.new()
	boost_particles.name = "BoostExhaustParticles"
	boost_particles.position = Vector3(0.0, 0.35, 2.0)
	boost_particles.amount = 12
	boost_particles.lifetime = 0.28
	boost_particles.emitting = false
	boost_particles.local_coords = true
	boost_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	boost_particles.emission_box_extents = Vector3(0.48, 0.12, 0.08)
	boost_particles.direction = Vector3(0.0, 0.0, 1.0)
	boost_particles.spread = 12.0
	boost_particles.initial_velocity_min = 3.0
	boost_particles.initial_velocity_max = 6.0
	boost_particles.gravity = Vector3.ZERO
	boost_particles.scale_amount_min = 0.08
	boost_particles.scale_amount_max = 0.22
	var flame := SphereMesh.new()
	flame.radius = 0.11
	flame.height = 0.22
	boost_particles.mesh = flame
	boost_particles.mesh.material = _make_emissive_material(Color("#39dfff"), 2.8)
	boost_particles.add_to_group("graphics_weather")
	boost_particles.set_meta("base_amount", boost_particles.amount)
	add_child(boost_particles)
	var graphics_manager := get_tree().get_first_node_in_group("graphics_settings")
	if is_instance_valid(graphics_manager) and graphics_manager.has_method("register_weather_particles"):
		graphics_manager.register_weather_particles(boost_particles)

func _build_drift_effect() -> void:
	drift_particles = CPUParticles3D.new()
	drift_particles.name = "DriftTireSmoke"
	drift_particles.position = Vector3(0.0, 0.18, 1.05)
	drift_particles.amount = 20
	drift_particles.lifetime = 0.78
	drift_particles.emitting = false
	drift_particles.local_coords = true
	drift_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drift_particles.emission_box_extents = Vector3(0.82, 0.06, 0.22)
	drift_particles.direction = Vector3(0.0, 0.3, 1.0)
	drift_particles.spread = 38.0
	drift_particles.initial_velocity_min = 1.0
	drift_particles.initial_velocity_max = 3.2
	drift_particles.gravity = Vector3(0.0, 0.35, 0.0)
	drift_particles.scale_amount_min = 0.11
	drift_particles.scale_amount_max = 0.27
	var smoke := SphereMesh.new()
	smoke.radius = 0.24
	smoke.height = 0.48
	var smoke_material := StandardMaterial3D.new()
	smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke_material.albedo_color = Color(0.76, 0.82, 0.90, 0.30)
	smoke.material = smoke_material
	drift_particles.mesh = smoke
	drift_particles.add_to_group("graphics_weather")
	drift_particles.set_meta("base_amount", drift_particles.amount)
	add_child(drift_particles)
	var graphics_manager := get_tree().get_first_node_in_group("graphics_settings")
	if is_instance_valid(graphics_manager) and graphics_manager.has_method("register_weather_particles"):
		graphics_manager.register_weather_particles(drift_particles)

func _update_headlight_intensity() -> void:
	if headlight_lights.is_empty():
		return
	var speed_ratio := clampf(absf(current_speed) / maxf(max_forward_speed, 1.0), 0.0, 1.0)
	var energy := 4.0 * (0.8 + speed_ratio * 0.5)
	for lamp in headlight_lights:
		if is_instance_valid(lamp):
			lamp.visible = headlights_enabled
			lamp.light_energy = energy

func _make_emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material

func _add_light_strip(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, material: StandardMaterial3D) -> void:
	var light_mesh := MeshInstance3D.new()
	light_mesh.name = label
	var lens := SphereMesh.new()
	lens.radial_segments = 16
	lens.rings = 8
	light_mesh.mesh = lens
	light_mesh.scale = dimensions * 0.5
	light_mesh.position = at
	light_mesh.material_override = material
	parent.add_child(light_mesh)

func _add_kit_box(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, material: StandardMaterial3D) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	var rounded_part := SphereMesh.new()
	rounded_part.radial_segments = 16
	rounded_part.rings = 8
	part.mesh = rounded_part
	part.scale = dimensions * 0.5
	part.position = at
	part.material_override = material
	parent.add_child(part)
