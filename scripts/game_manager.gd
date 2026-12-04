extends Node3D
## Procedural race prototype: closed circuit, player, AI rivals and lightweight HUD.

const ArcadeCar = preload("res://scripts/arcade_car.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const Garage = preload("res://scripts/garage.gd")
const PowerupPickup = preload("res://scripts/powerup_pickup.gd")
const TrackHazard = preload("res://scripts/track_hazard.gd")
const TrackCatalog = preload("res://scripts/track_catalog.gd")
const TrackBuilder = preload("res://scripts/track_builder.gd")
const GraphicsSettings = preload("res://scripts/graphics_settings.gd")
const PhoneControllerServer = preload("res://scripts/phone_controller_server.gd")
const QRCode = preload("res://addons/kenyoni/qr_code/qr_code.gd")
const ControllerManager = preload("res://scripts/controller_manager.gd")
const SplitScreenCamera = preload("res://scripts/split_screen_camera.gd")
const VehicleCustomization = preload("res://scripts/vehicle_customization.gd")
const CareerProgression = preload("res://scripts/career_progression.gd")
const CareerEventCatalog = preload("res://scripts/career_event_catalog.gd")

const TRACK_POINT_COUNT := 48
const TRACK_RADIUS_X := 36.0
const TRACK_RADIUS_Z := 48.0
const TRACK_WIDTH := 18.0
const RIVAL_COUNT := 3
const HUMAN_FINISH_GRACE_SECONDS := 45.0
const WEATHER_IDS := ["clear", "mist", "rain", "snow", "sandstorm", "ion_storm", "low_gravity", "night"]

var current_track_id := "metro"
var current_weather_id := "clear"
var track_data: Dictionary = {}
var track_builder: Node3D
var player: CharacterBody3D
var rivals: Array[CharacterBody3D] = []
var route: PackedVector3Array = PackedVector3Array()
var speed_label: Label
var status_label: Label
var position_label: Label
var power_label: Label
var last_displayed_powerup := ""
var garage_ui: CanvasLayer
var paused := false
var graphics_ui: CanvasLayer
var phone_controller: Node
var phone_controller_label: Label
var phone_controller_button: Button
var phone_qr_panel: PanelContainer
var phone_qr_texture: TextureRect
var phone_qr_url_label: Label
var controller_manager: Node
var controller_status_panel: PanelContainer
var controller_status_label: Label
var local_player_cars: Dictionary = {}
var phone_player_cars: Dictionary = {}
var split_screen_root: Control
var split_cameras: Array[Camera3D] = []
var split_player_cars: Array[Node3D] = []
var split_hud_labels: Array[Label] = []
var hud_info_panel: PanelContainer
var camera_rig: Node3D
var chase_camera: Camera3D
var camera_mode := 0
var career_progression
var career_panel: PanelContainer
var career_info_label: Label
var race_result_panel: PanelContainer
var race_result_label: Label
var race_finished := false
var human_finish_wait_active := false
var human_finish_wait_elapsed := 0.0
var race_lap_target := 3
var current_event_id := ""
var current_event_data: Dictionary = {}
var event_panel: PanelContainer
var lap_time_label: Label
var race_elapsed_seconds := 0.0
var current_lap_seconds := 0.0
var last_lap_seconds := 0.0
var best_lap_seconds := 0.0
var best_lap_records: Dictionary = {}
var last_observed_laps := 0

static func sanitize_weather_id(value: String, fallback: String = "clear") -> String:
	var candidate := value.strip_edges().to_lower()
	var safe_fallback := fallback.strip_edges().to_lower()
	if not WEATHER_IDS.has(safe_fallback):
		safe_fallback = "clear"
	return candidate if WEATHER_IDS.has(candidate) else safe_fallback

static func sanitize_lap_target(value: Variant, fallback: int = 3) -> int:
	var safe_fallback := clampi(fallback, 1, 20)
	if typeof(value) != TYPE_INT:
		return safe_fallback
	return clampi(int(value), 1, 20)

static func sanitize_best_lap_records(value: Variant) -> Dictionary:
	var sanitized: Dictionary = {}
	if typeof(value) != TYPE_DICTIONARY:
		return sanitized
	for raw_key in value.keys():
		if sanitized.size() >= 128:
			break
		if typeof(raw_key) != TYPE_STRING:
			continue
		var key := CareerProgression.sanitize_event_id(str(raw_key))
		var raw_time: Variant = value[raw_key]
		if key.is_empty() or (typeof(raw_time) != TYPE_INT and typeof(raw_time) != TYPE_FLOAT):
			continue
		var lap_time := float(raw_time)
		if not is_finite(lap_time) or lap_time <= 0.0 or lap_time > 86400.0:
			continue
		sanitized[key] = lap_time
	return sanitized

func _get_timing_record_id() -> String:
	var raw_id := "event_%s" % current_event_id if not current_event_id.is_empty() else current_track_id
	return CareerProgression.sanitize_event_id(raw_id)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var event_config := ConfigFile.new()
	if event_config.load("user://jg_blur_event.cfg") == OK:
		current_event_id = CareerProgression.sanitize_event_id(str(event_config.get_value("event", "selected", "")))
	if not current_event_id.is_empty():
		current_event_data = CareerEventCatalog.get_event(current_event_id)
		if current_event_data.is_empty():
			current_event_id = ""
		else:
			race_lap_target = sanitize_lap_target(current_event_data.get("laps", 3))
			current_track_id = str(current_event_data.get("track", "coast"))
	var track_config := ConfigFile.new()
	if track_config.load("user://jg_blur_track.cfg") == OK and current_event_id.is_empty():
		current_track_id = str(track_config.get_value("track", "selected", "metro"))
	track_data = TrackCatalog.get_track(current_track_id)
	var timing_config := ConfigFile.new()
	if timing_config.load("user://jg_blur_timing.cfg") == OK:
		best_lap_records = sanitize_best_lap_records(timing_config.get_value("timing", "best_laps", {}))
		var legacy_best: Variant = timing_config.get_value("timing", "best_lap", 0.0)
		var safe_legacy := float(legacy_best) if (typeof(legacy_best) == TYPE_INT or typeof(legacy_best) == TYPE_FLOAT) and is_finite(float(legacy_best)) else 0.0
		var timing_id := _get_timing_record_id()
		if best_lap_records.has(timing_id):
			best_lap_seconds = float(best_lap_records[timing_id])
		elif best_lap_records.is_empty():
			best_lap_seconds = clampf(safe_legacy, 0.0, 86400.0)
		else:
			best_lap_seconds = 0.0
	var weather_config := ConfigFile.new()
	if weather_config.load("user://jg_blur_weather.cfg") == OK:
		current_weather_id = sanitize_weather_id(str(weather_config.get_value("weather", "selected", track_data.get("weather", "clear"))), str(track_data.get("weather", "clear")))
	else:
		current_weather_id = sanitize_weather_id(str(track_data.get("weather", "clear")))
	if not WEATHER_IDS.has(current_weather_id):
		current_weather_id = "clear"
	_apply_weather_profile()
	_build_environment()
	_generate_route()
	_build_track()
	_build_player()
	_build_rivals()
	_build_powerups()
	_build_track_hazards()
	controller_manager = ControllerManager.new()
	controller_manager.name = "ControllerManager"
	add_child(controller_manager)
	controller_manager.assignments_changed.connect(_on_controller_assignments_changed)
	_sync_local_players()
	career_progression = CareerProgression.new()
	if not current_event_id.is_empty() and not CareerEventCatalog.is_unlocked(current_event_id, career_progression.level, career_progression.victories):
		current_event_id = ""
		current_event_data.clear()
		race_lap_target = 3
	_build_hud()
	_build_garage()
	_build_touch_controls()

func _apply_weather_profile() -> void:
	track_data["weather"] = current_weather_id
	var base_grip := float(track_data.get("grip", 1.0))
	var grip_factors := {"clear": 1.0, "mist": 0.96, "rain": 0.78, "snow": 0.68, "sandstorm": 0.84, "ion_storm": 0.9, "low_gravity": 0.94, "night": 0.98}
	track_data["grip"] = clampf(base_grip * float(grip_factors.get(current_weather_id, 1.0)), 0.55, 1.1)
	var fog_values := {"clear": float(track_data.get("fog", 0.0)), "mist": 0.04, "rain": 0.018, "snow": 0.026, "sandstorm": 0.032, "ion_storm": 0.02, "low_gravity": 0.0, "night": 0.008}
	track_data["fog"] = float(fog_values.get(current_weather_id, 0.0))
	if current_weather_id == "night":
		track_data["sky"] = Color("#10182e")

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	var sky_material := ProceduralSkyMaterial.new()
	var urban_night := str(track_data.get("biome", "")) == "city"
	var night_sky := current_weather_id == "night" or urban_night
	sky_material.sky_top_color = Color("#07101f") if night_sky else Color("#27618f")
	sky_material.sky_horizon_color = track_data.get("sky", Color("#72bde8"))
	sky_material.ground_bottom_color = Color("#10151d") if night_sky else Color("#52634e")
	sky_material.ground_horizon_color = Color("#26394a") if night_sky else Color("#87917e")
	sky_material.sun_angle_max = 18.0
	sky_material.sun_curve = 0.12
	sky_material.use_debanding = true
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.background_color = track_data.get("sky", Color("#72bde8"))
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#52769c") if urban_night else Color(0.82, 0.86, 0.94)
	environment.ambient_light_energy = 0.48 if urban_night else (0.62 if current_weather_id == "night" else 1.05)
	# Filmic tonemapping and restrained bloom give headlights, neon and wet asphalt
	# a richer presentation without requiring a desktop-only renderer.
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.14
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_strength = 0.78
	environment.glow_bloom = 0.06
	environment.glow_hdr_threshold = 1.15
	var fog_density: float = maxf(float(track_data.get("fog", 0.0)), 0.022 if urban_night else 0.0)
	if fog_density > 0.0:
		environment.fog_enabled = true
		environment.fog_light_color = Color("#182c49") if night_sky else track_data.get("sky", Color("#72bde8"))
		environment.fog_aerial_perspective = 0.72 if urban_night else 0.5
		environment.fog_density = fog_density
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	sun.light_energy = 0.42 if urban_night else (0.58 if current_weather_id == "night" else (1.12 if track_data.get("weather", "clear") in ["rain", "mist", "snow", "sandstorm", "ion_storm"] else 1.35))
	sun.shadow_enabled = current_weather_id != "night" and not urban_night
	sun.shadow_bias = 0.035
	sun.directional_shadow_max_distance = 145.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.light_angular_distance = 0.45
	add_child(sun)
	graphics_ui = GraphicsSettings.new()
	graphics_ui.name = "GraphicsSettings"
	add_child(graphics_ui)
	graphics_ui.configure(world, sun)

func _generate_route() -> void:
	track_builder = TrackBuilder.new()
	track_builder.name = "GeneratedTrack"
	add_child(track_builder)
	route = track_builder.build(track_data)

func _build_track() -> void:
	# TrackBuilder creates the road, barriers, start line and biome landmarks.
	pass

static func get_weather_grip_multiplier(weather_id: String) -> float:
	match weather_id.strip_edges().to_lower():
		"rain":
			return 0.88
		"snow":
			return 0.78
		"sandstorm":
			return 0.90
		"ion_storm":
			return 0.94
		"mist":
			return 0.97
		_:
			return 1.0

func _configure_car_weather(car: ArcadeCar) -> void:
	if not is_instance_valid(car):
		return
	car.weather_gravity_multiplier = 0.62 if current_weather_id == "low_gravity" else 1.0
	var track_grip := float(track_data.get("grip", 1.0))
	car.surface_grip = clampf(track_grip * get_weather_grip_multiplier(current_weather_id), 0.55, 1.15)
	car.headlights_enabled = current_weather_id == "night" or str(track_data.get("biome", "")) == "city"

func _build_player() -> void:
	player = ArcadeCar.new()
	player.name = "PlayerCar"
	player.position = route[0] + Vector3(0.0, 0.1, -5.0)
	player.ai_waypoints = route
	player.surface_grip = float(track_data.get("grip", 1.0))
	_configure_car_weather(player)
	player.race_waypoint_index = 1
	# Orienta el chasis y la cámara según la primera sección real del circuito.
	var initial_direction := (route[1] - route[0]).normalized()
	player.rotation.y = atan2(-initial_direction.x, -initial_direction.z)
	player.camera_change_requested.connect(_on_player_camera_requested)
	player.pause_requested.connect(_on_player_pause_requested)
	add_child(player)

	camera_rig = Node3D.new()
	camera_rig.name = "ChaseCameraRig"
	camera_rig.position = Vector3(0, 2.8, 4.6)
	player.add_child(camera_rig)
	chase_camera = Camera3D.new()
	chase_camera.position = Vector3(0, 0.75, 2.4)
	chase_camera.rotation_degrees = Vector3(-12, 0, 0)
	chase_camera.current = true
	chase_camera.fov = 68
	camera_rig.add_child(chase_camera)
	_build_weather_effects(camera_rig)

func _build_weather_effects(parent: Node3D) -> void:
	var weather: String = str(track_data.get("weather", "clear"))
	if weather not in ["rain", "snow", "sandstorm", "ion_storm", "low_gravity"]:
		return

	var particles := CPUParticles3D.new()
	particles.name = "TrackWeatherParticles"
	particles.position = Vector3.ZERO
	particles.local_coords = true
	particles.emitting = true
	particles.lifetime = 1.35
	particles.preprocess = 0.8
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	particles.emission_box_extents = Vector3(26.0, 13.0, 26.0)

	var process := ParticleProcessMaterial.new()
	var particle_mesh: PrimitiveMesh
	var particle_color := Color("#b8d8ee")
	match weather:
		"rain":
			particles.amount = 90
			process.direction = Vector3(0.0, -1.0, 0.0)
			process.gravity = Vector3(0.0, -3.0, 0.0)
			process.spread = 5.0
			process.initial_velocity_min = 23.0
			process.initial_velocity_max = 29.0
			particle_mesh = BoxMesh.new()
			(particle_mesh as BoxMesh).size = Vector3(0.025, 0.75, 0.025)
			particle_color = Color(0.62, 0.78, 0.92, 0.62)
		"snow":
			particles.amount = 58
			process.direction = Vector3(0.0, -1.0, 0.0)
			process.gravity = Vector3(0.0, -0.45, 0.0)
			process.spread = 24.0
			process.initial_velocity_min = 0.8
			process.initial_velocity_max = 2.5
			particle_mesh = SphereMesh.new()
			(particle_mesh as SphereMesh).radius = 0.055
			(particle_mesh as SphereMesh).height = 0.11
			particle_color = Color("#f3f7ff", 0.88)
		"sandstorm":
			particles.amount = 62
			process.direction = Vector3(1.0, 0.08, 0.25)
			process.gravity = Vector3(0.0, -0.15, 0.0)
			process.spread = 32.0
			process.initial_velocity_min = 3.0
			process.initial_velocity_max = 8.0
			particle_mesh = SphereMesh.new()
			(particle_mesh as SphereMesh).radius = 0.055
			(particle_mesh as SphereMesh).height = 0.11
			particle_color = Color("#d9a56b", 0.58)
		"ion_storm":
			particles.amount = 36
			process.direction = Vector3(0.0, 0.4, 0.0)
			process.gravity = Vector3(0.0, 0.25, 0.0)
			process.spread = 55.0
			process.initial_velocity_min = 1.0
			process.initial_velocity_max = 4.0
			particle_mesh = SphereMesh.new()
			(particle_mesh as SphereMesh).radius = 0.09
			(particle_mesh as SphereMesh).height = 0.18
			particle_color = Color("#b96cff", 0.78)
		"low_gravity":
			particles.amount = 24
			process.direction = Vector3(0.0, 1.0, 0.0)
			process.gravity = Vector3.ZERO
			process.spread = 65.0
			process.initial_velocity_min = 0.3
			process.initial_velocity_max = 1.5
			particle_mesh = SphereMesh.new()
			(particle_mesh as SphereMesh).radius = 0.07
			(particle_mesh as SphereMesh).height = 0.14
			particle_color = Color("#71caff", 0.65)

	process.color = particle_color
	particles.process_material = process
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = particle_color
	particle_mesh.material = material
	particles.mesh = particle_mesh
	parent.add_child(particles)
	if is_instance_valid(graphics_ui):
		graphics_ui.register_weather_particles(particles)

func _build_rivals() -> void:
	for i in range(RIVAL_COUNT):
		var rival := ArcadeCar.new()
		rival.name = "AIRival%d" % (i + 1)
		rival.ai_controlled = true
		rival.ai_waypoints = route
		rival.surface_grip = float(track_data.get("grip", 1.0))
		_configure_car_weather(rival)
		rival.ai_target_index = (i * 2 + 3) % route.size()
		rival.race_waypoint_index = rival.ai_target_index
		var event_difficulty := int(current_event_data.get("difficulty", 1)) if not current_event_data.is_empty() else 1
		rival.ai_cruise_speed = (54.0 + float(i) * 4.0) * (1.0 + float(event_difficulty - 1) * 0.055)
		rival.ai_skill = clampf(0.78 + float(event_difficulty) * 0.045 + float(i) * 0.025, 0.78, 1.0)
		var spawn_index := (i * 2 + 2) % route.size()
		rival.position = route[spawn_index] + Vector3(0.0, 0.1, 0.0)
		var next_point := route[(spawn_index + 1) % route.size()]
		var direction := (next_point - route[spawn_index]).normalized()
		rival.rotation.y = atan2(-direction.x, -direction.z)
		add_child(rival)
		rivals.append(rival)

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	_build_split_screen(canvas)
	var panel := PanelContainer.new()
	hud_info_panel = panel
	panel.position = Vector2(12, 112)
	panel.custom_minimum_size = Vector2(330, 140)
	canvas.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)

	speed_label = Label.new()
	speed_label.add_theme_font_size_override("font_size", 28)
	speed_label.text = "000 km/h"
	stack.add_child(speed_label)

	status_label = Label.new()
	status_label.text = "JG BLUR RACING  •  %s / %s" % [str(current_event_data.get("name", track_data.get("name", "Circuito"))), str(track_data.get("weather", "clear")).to_upper()]
	stack.add_child(status_label)

	lap_time_label = Label.new()
	lap_time_label.text = "VUELTA: 00:00.00  |  MEJOR: --:--.--"
	stack.add_child(lap_time_label)

	position_label = Label.new()
	position_label.text = "POSICIÓN: 1 / 4"
	stack.add_child(position_label)

	power_label = Label.new()
	power_label.text = "PODER: VACÍO  |  E / BOTÓN X"
	stack.add_child(power_label)

	# Menú adaptable: los botones se reorganizan en varias filas en móviles.
	var top_menu := HFlowContainer.new()
	top_menu.name = "ResponsiveRaceMenu"
	top_menu.anchor_left = 0.0
	top_menu.anchor_right = 1.0
	top_menu.anchor_top = 0.0
	top_menu.anchor_bottom = 0.0
	top_menu.offset_left = 12.0
	top_menu.offset_top = 12.0
	top_menu.offset_right = -12.0
	top_menu.offset_bottom = 100.0
	top_menu.add_theme_constant_override("h_separation", 6)
	top_menu.add_theme_constant_override("v_separation", 6)
	# Ocultar temporalmente el menú superior mientras se construyen los gráficos.
	top_menu.visible = false
	canvas.add_child(top_menu)

	var map_button := Button.new()
	map_button.name = "TrackMenuButton"
	map_button.text = "MAPA"
	map_button.custom_minimum_size = Vector2(70, 42)
	map_button.add_theme_font_size_override("font_size", 12)
	map_button.pressed.connect(_cycle_track)
	top_menu.add_child(map_button)

	var garage_button := Button.new()
	garage_button.name = "GarageMenuButton"
	garage_button.text = "GARAGE"
	garage_button.custom_minimum_size = Vector2(76, 42)
	garage_button.add_theme_font_size_override("font_size", 12)
	garage_button.pressed.connect(_toggle_garage)
	top_menu.add_child(garage_button)

	var weather_button := Button.new()
	weather_button.name = "WeatherMenuButton"
	weather_button.text = "CLIMA"
	weather_button.custom_minimum_size = Vector2(72, 42)
	weather_button.add_theme_font_size_override("font_size", 12)
	weather_button.pressed.connect(_cycle_weather)
	top_menu.add_child(weather_button)

	var graphics_button := Button.new()
	graphics_button.name = "GraphicsMenuButton"
	graphics_button.text = "GRÁFICOS"
	graphics_button.custom_minimum_size = Vector2(92, 42)
	graphics_button.add_theme_font_size_override("font_size", 11)
	graphics_button.pressed.connect(_toggle_graphics)
	top_menu.add_child(graphics_button)

	var career_button := Button.new()
	career_button.name = "CareerMenuButton"
	career_button.text = "CARRERA"
	career_button.custom_minimum_size = Vector2(82, 42)
	career_button.add_theme_font_size_override("font_size", 12)
	career_button.pressed.connect(_toggle_career_panel)
	top_menu.add_child(career_button)

	phone_controller_button = Button.new()
	phone_controller_button.text = "MANDO MÓVIL"
	phone_controller_button.position = Vector2(12, 264)
	phone_controller_button.custom_minimum_size = Vector2(190, 48)
	phone_controller_button.pressed.connect(_toggle_phone_controller)
	canvas.add_child(phone_controller_button)

	phone_controller_label = Label.new()
	phone_controller_label.position = Vector2(12, 318)
	phone_controller_label.custom_minimum_size = Vector2(580, 44)
	phone_controller_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phone_controller_label.text = "Celular como mando: desactivado"
	canvas.add_child(phone_controller_label)

	var controller_button := Button.new()
	controller_button.text = "MANDOS"
	controller_button.position = Vector2(22, 650)
	controller_button.custom_minimum_size = Vector2(150, 42)
	controller_button.pressed.connect(_toggle_controller_status)
	canvas.add_child(controller_button)

	controller_status_panel = PanelContainer.new()
	controller_status_panel.position = Vector2(22, 470)
	controller_status_panel.custom_minimum_size = Vector2(330, 150)
	controller_status_panel.visible = false
	canvas.add_child(controller_status_panel)
	controller_status_label = Label.new()
	controller_status_label.text = controller_manager.call("get_status_text")
	controller_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controller_status_panel.add_child(controller_status_label)

	phone_qr_panel = PanelContainer.new()
	phone_qr_panel.position = Vector2(22, 246)
	phone_qr_panel.custom_minimum_size = Vector2(286, 340)
	phone_qr_panel.visible = false
	canvas.add_child(phone_qr_panel)
	var qr_stack := VBoxContainer.new()
	phone_qr_panel.add_child(qr_stack)
	phone_qr_url_label = Label.new()
	phone_qr_url_label.text = "Escanea con la cámara del celular"
	phone_qr_url_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qr_stack.add_child(phone_qr_url_label)
	phone_qr_texture = TextureRect.new()
	phone_qr_texture.custom_minimum_size = Vector2(260, 260)
	phone_qr_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	phone_qr_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	qr_stack.add_child(phone_qr_texture)
	var close_qr_button := Button.new()
	close_qr_button.text = "OCULTAR QR"
	close_qr_button.pressed.connect(func(): phone_qr_panel.visible = false)
	qr_stack.add_child(close_qr_button)



	career_panel = PanelContainer.new()
	career_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	career_panel.anchor_left = 0.5
	career_panel.anchor_top = 0.5
	career_panel.anchor_right = 0.5
	career_panel.anchor_bottom = 0.5
	career_panel.offset_left = -250
	career_panel.offset_top = -155
	career_panel.offset_right = 250
	career_panel.offset_bottom = 155
	career_panel.visible = false
	canvas.add_child(career_panel)
	var career_stack := VBoxContainer.new()
	career_panel.add_child(career_stack)
	var career_heading := Label.new()
	career_heading.text = "CARRERA DEL PILOTO"
	career_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	career_heading.add_theme_font_size_override("font_size", 22)
	career_stack.add_child(career_heading)
	career_info_label = Label.new()
	career_info_label.text = career_progression.get_summary()
	career_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	career_stack.add_child(career_info_label)
	var event_open_button := Button.new()
	event_open_button.text = "EVENTOS Y CAMPEONATOS"
	event_open_button.pressed.connect(_toggle_event_panel)
	career_stack.add_child(event_open_button)
	var career_close := Button.new()
	career_close.text = "VOLVER"
	career_close.pressed.connect(_close_career_panel)
	career_stack.add_child(career_close)

	event_panel = PanelContainer.new()
	event_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	event_panel.anchor_left = 0.5
	event_panel.anchor_top = 0.5
	event_panel.anchor_right = 0.5
	event_panel.anchor_bottom = 0.5
	event_panel.offset_left = -285
	event_panel.offset_top = -245
	event_panel.offset_right = 285
	event_panel.offset_bottom = 245
	event_panel.visible = false
	canvas.add_child(event_panel)
	var event_column := VBoxContainer.new()
	event_panel.add_child(event_column)
	var event_heading := Label.new()
	event_heading.text = "CALENDARIO DE COMPETICIÓN"
	event_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	event_heading.add_theme_font_size_override("font_size", 20)
	event_column.add_child(event_heading)
	var event_scroll := ScrollContainer.new()
	event_scroll.custom_minimum_size = Vector2(540, 390)
	event_column.add_child(event_scroll)
	var event_list := VBoxContainer.new()
	event_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	event_scroll.add_child(event_list)
	for event_data in CareerEventCatalog.get_all():
		var event_id := str(event_data["id"])
		var unlocked := CareerEventCatalog.is_unlocked(event_id, career_progression.level, career_progression.victories)
		var event_button := Button.new()
		var event_status := "DISPONIBLE" if unlocked else "BLOQUEADO: NIVEL %d / %d VICTORIAS" % [int(event_data["required_level"]), int(event_data["required_wins"])]
		event_button.text = "%s  |  %s vueltas  |  %d créditos  |  %s" % [str(event_data["name"]), str(event_data["laps"]), int(event_data["credits"]), event_status]
		event_button.disabled = not unlocked
		event_button.pressed.connect(_select_career_event.bind(event_id))
		event_list.add_child(event_button)
	var event_close := Button.new()
	event_close.text = "VOLVER A CARRERA"
	event_close.pressed.connect(_toggle_event_panel)
	event_column.add_child(event_close)

	race_result_panel = PanelContainer.new()
	race_result_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	race_result_panel.anchor_left = 0.5
	race_result_panel.anchor_top = 0.5
	race_result_panel.anchor_right = 0.5
	race_result_panel.anchor_bottom = 0.5
	race_result_panel.offset_left = -270
	race_result_panel.offset_top = -145
	race_result_panel.offset_right = 270
	race_result_panel.offset_bottom = 145
	race_result_panel.visible = false
	canvas.add_child(race_result_panel)
	var result_stack := VBoxContainer.new()
	race_result_panel.add_child(result_stack)
	var result_heading := Label.new()
	result_heading.text = "RESULTADO DE CARRERA"
	result_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_heading.add_theme_font_size_override("font_size", 22)
	result_stack.add_child(result_heading)
	race_result_label = Label.new()
	race_result_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result_stack.add_child(race_result_label)
	var replay_button := Button.new()
	replay_button.text = "VOLVER A CORRER"
	replay_button.pressed.connect(func(): get_tree().reload_current_scene())
	result_stack.add_child(replay_button)

	_refresh_split_screen()

func _build_split_screen(canvas: CanvasLayer) -> void:
	split_screen_root = Control.new()
	split_screen_root.name = "SplitScreenRoot"
	split_screen_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	split_screen_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split_screen_root.visible = false
	canvas.add_child(split_screen_root)
	get_viewport().size_changed.connect(_refresh_split_screen)

static func calculate_split_render_scale(base_scale: float, player_count: int) -> float:
	var safe_scale := clampf(base_scale, 0.5, 1.0) if is_finite(base_scale) else 0.75
	var safe_count := clampi(player_count, 2, 4)
	var load_factor := 0.88 if safe_count == 2 else 0.74
	return clampf(safe_scale * load_factor, 0.45, 0.88)

func _refresh_split_screen() -> void:
	if not is_instance_valid(split_screen_root):
		return
	var players: Array[Node3D] = []
	if is_instance_valid(player):
		players.append(player)
	for device_id in local_player_cars.keys():
		var car: Node3D = local_player_cars[device_id]
		if is_instance_valid(car) and car != player:
			players.append(car)
	for client_id in phone_player_cars.keys():
		var phone_car: Node3D = phone_player_cars[client_id]
		if is_instance_valid(phone_car) and phone_car != player:
			players.append(phone_car)
	players.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return int(a.get("local_player_number")) < int(b.get("local_player_number"))
	)
	for child in split_screen_root.get_children():
		child.queue_free()
	split_cameras.clear()
	split_player_cars.clear()
	split_hud_labels.clear()
	var split_active := players.size() > 1
	split_screen_root.visible = split_active
	if is_instance_valid(hud_info_panel):
		hud_info_panel.visible = not split_active
	if is_instance_valid(chase_camera):
		chase_camera.current = not split_active
	if not split_active:
		return
	var columns := 2
	var rows := 1 if players.size() == 2 else 2
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var cell_size := Vector2i(
		maxi(1, int(viewport_size.x / float(columns))),
		maxi(1, int(viewport_size.y / float(rows)))
	)
	for index in range(players.size()):
		split_player_cars.append(players[index])
		var left := float(index % columns) / float(columns)
		var top := float(int(index / columns)) / float(rows)
		var container := SubViewportContainer.new()
		container.name = "PlayerView%d" % (index + 1)
		container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		container.anchor_left = left
		container.anchor_right = left + 1.0 / float(columns)
		container.anchor_top = top
		container.anchor_bottom = top + 1.0 / float(rows)
		container.offset_left = 0.0
		container.offset_top = 0.0
		container.offset_right = 0.0
		container.offset_bottom = 0.0
		container.stretch = true
		container.mouse_filter = Control.MOUSE_FILTER_IGNORE
		split_screen_root.add_child(container)
		var sub_viewport := SubViewport.new()
		sub_viewport.name = "PlayerViewport%d" % (index + 1)
		sub_viewport.size = cell_size
		sub_viewport.world_3d = get_viewport().world_3d
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		sub_viewport.handle_input_locally = false
		var base_render_scale := 0.85
		if is_instance_valid(graphics_ui):
			base_render_scale = float(graphics_ui.get("render_scale"))
		var split_render_scale := calculate_split_render_scale(base_render_scale, players.size())
		container.add_child(sub_viewport)
		sub_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		sub_viewport.scaling_3d_scale = split_render_scale
		sub_viewport.msaa_3d = Viewport.MSAA_DISABLED
		var split_camera := Camera3D.new()
		split_camera.name = "PlayerCamera%d" % (index + 1)
		split_camera.set_script(SplitScreenCamera)
		split_camera.set("target", players[index])
		sub_viewport.add_child(split_camera)
		split_camera.make_current()
		split_cameras.append(split_camera)
		var player_tag := Label.new()
		player_tag.text = "J%d  |  000 km/h  |  VUELTA 1" % (index + 1)
		player_tag.position = Vector2(left * viewport_size.x + 14.0, top * viewport_size.y + 12.0)
		player_tag.add_theme_font_size_override("font_size", 20)
		player_tag.add_theme_constant_override("outline_size", 4)
		player_tag.add_theme_color_override("font_outline_color", Color("#101827"))
		player_tag.add_theme_color_override("font_color", Color("#ffffff"))
		player_tag.add_theme_color_override("font_shadow_color", Color("#101827"))
		player_tag.add_theme_constant_override("shadow_offset_x", 2)
		player_tag.add_theme_constant_override("shadow_offset_y", 2)
		player_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		split_screen_root.add_child(player_tag)
		split_hud_labels.append(player_tag)
	var vertical_divider := ColorRect.new()
	vertical_divider.color = Color("#101827")
	vertical_divider.anchor_left = 0.5
	vertical_divider.anchor_right = 0.5
	vertical_divider.anchor_top = 0.0
	vertical_divider.anchor_bottom = 1.0
	vertical_divider.offset_left = -2.0
	vertical_divider.offset_right = 2.0
	vertical_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	split_screen_root.add_child(vertical_divider)
	if players.size() > 2:
		var horizontal_divider := ColorRect.new()
		horizontal_divider.color = Color("#101827")
		horizontal_divider.anchor_left = 0.0
		horizontal_divider.anchor_right = 1.0
		horizontal_divider.anchor_top = 0.5
		horizontal_divider.anchor_bottom = 0.5
		horizontal_divider.offset_top = -2.0
		horizontal_divider.offset_bottom = 2.0
		horizontal_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
		split_screen_root.add_child(horizontal_divider)

func _on_controller_assignments_changed(_slots: Array[Dictionary]) -> void:
	_sync_local_players()
	if is_instance_valid(controller_status_label) and is_instance_valid(controller_manager):
		controller_status_label.text = controller_manager.call("get_status_text")

func _sync_local_players() -> void:
	if not is_instance_valid(controller_manager) or not is_instance_valid(player):
		return
	var slots: Array = controller_manager.get("slots")
	var previous_cars: Dictionary = local_player_cars.duplicate()
	var next_cars: Dictionary = {}
	player.local_player_controlled = not slots.is_empty()
	player.player_device_id = int(slots[0]["device_id"]) if not slots.is_empty() else -1
	player.local_player_number = 1
	if not slots.is_empty():
		next_cars[player.player_device_id] = player
	for index in range(1, slots.size()):
		var slot: Dictionary = slots[index]
		var player_number := int(slot["player"])
		var device_id := int(slot["device_id"])
		var extra_car: ArcadeCar
		if previous_cars.has(device_id) and previous_cars[device_id] != player and is_instance_valid(previous_cars[device_id]):
			extra_car = previous_cars[device_id] as ArcadeCar
			extra_car.local_player_number = player_number
			extra_car.player_device_id = device_id
			extra_car.local_player_controlled = true
		else:
			extra_car = ArcadeCar.new()
			extra_car.name = "LocalPlayer%d" % player_number
			extra_car.local_player_controlled = true
			extra_car.player_device_id = device_id
			extra_car.local_player_number = player_number
			extra_car.ai_waypoints = route
			extra_car.surface_grip = float(track_data.get("grip", 1.0))
			_configure_car_weather(extra_car)
			extra_car.race_waypoint_index = 1
			extra_car.camera_change_requested.connect(_on_player_camera_requested)
			extra_car.pause_requested.connect(_on_player_pause_requested)
			var spawn_position := route[0] + Vector3(float(player_number - 1) * 2.4, 0.1, -5.0)
			if player.current_speed > 2.0:
				spawn_position = player.global_position + player.global_basis * Vector3(float(player_number - 1) * 2.4, 0.1, 4.0)
				extra_car.race_laps = player.race_laps
				extra_car.race_waypoint_index = _nearest_route_index(spawn_position)
			extra_car.position = spawn_position
			extra_car.rotation.y = player.rotation.y
			add_child(extra_car)
			var player_appearance = VehicleCustomization.new()
			var player_colors := [Color("#ff6b35"), Color("#a8e063"), Color("#bd7cff")]
			var player_accents := [Color("#ffd166"), Color("#d9ff70"), Color("#f5a3ff")]
			var color_index := clampi(player_number - 2, 0, player_colors.size() - 1)
			player_appearance.paint_color = player_colors[color_index]
			player_appearance.accent_color = player_accents[color_index]
			player_appearance.neon_enabled = true
			player_appearance.neon_color = player_appearance.accent_color
			extra_car.apply_customization(player_appearance)
		next_cars[device_id] = extra_car
	for existing_id in previous_cars.keys():
		var old_car: Node = previous_cars[existing_id]
		if old_car != player and not next_cars.has(existing_id) and is_instance_valid(old_car):
			old_car.remove_from_group("race_cars")
			old_car.queue_free()
	local_player_cars = next_cars
	if is_instance_valid(controller_status_label):
		controller_status_label.text = controller_manager.call("get_status_text")
	if is_instance_valid(phone_controller):
		phone_controller.call("set_reserved_players", _get_reserved_player_numbers())
	else:
		_refresh_split_screen()

func _get_reserved_player_numbers() -> Array:
	var reserved: Array = []
	if is_instance_valid(controller_manager):
		for slot in controller_manager.get("slots"):
			reserved.append(int(slot["player"]))
	return reserved

func _sync_phone_players(_assignments: Array[Dictionary] = []) -> void:
	var assignments: Array = []
	if is_instance_valid(phone_controller) and bool(phone_controller.get("active")):
		assignments = phone_controller.call("get_player_assignments")
	var previous_cars: Dictionary = phone_player_cars.duplicate()
	var next_cars: Dictionary = {}
	var main_phone_assigned := false
	for assignment in assignments:
		var client_id := str(assignment["client_id"])
		var player_number := int(assignment["player"])
		if player_number == 1:
			if previous_cars.has(client_id) and previous_cars[client_id] != player and is_instance_valid(previous_cars[client_id]):
				_copy_local_car_state(previous_cars[client_id] as ArcadeCar, player)
			player.external_input_enabled = true
			player.local_player_number = 1
			main_phone_assigned = true
			next_cars[client_id] = player
			continue
		var phone_car: ArcadeCar
		if previous_cars.has(client_id) and previous_cars[client_id] != player and is_instance_valid(previous_cars[client_id]):
			phone_car = previous_cars[client_id] as ArcadeCar
			phone_car.local_player_number = player_number
		else:
			phone_car = ArcadeCar.new()
			phone_car.name = "PhonePlayer%d" % player_number
			phone_car.external_input_enabled = true
			phone_car.local_player_number = player_number
			phone_car.ai_waypoints = route
			phone_car.surface_grip = float(track_data.get("grip", 1.0))
			_configure_car_weather(phone_car)
			phone_car.race_waypoint_index = 1
			phone_car.camera_change_requested.connect(_on_player_camera_requested)
			phone_car.pause_requested.connect(_on_player_pause_requested)
			if previous_cars.has(client_id) and previous_cars[client_id] == player:
				_copy_local_car_state(player, phone_car)
			else:
				var spawn_position := route[0] + Vector3(float(player_number - 1) * 2.4, 0.1, -5.0)
				if player.current_speed > 2.0:
					spawn_position = player.global_position + player.global_basis * Vector3(float(player_number - 1) * 2.4, 0.1, 4.0)
					phone_car.race_laps = player.race_laps
					phone_car.race_waypoint_index = _nearest_route_index(spawn_position)
				phone_car.position = spawn_position
				phone_car.rotation.y = player.rotation.y
			add_child(phone_car)
			var phone_appearance = VehicleCustomization.new()
			var phone_colors := [Color("#ff6b35"), Color("#a8e063"), Color("#bd7cff")]
			var phone_accents := [Color("#ffd166"), Color("#d9ff70"), Color("#f5a3ff")]
			var color_index := clampi(player_number - 2, 0, phone_colors.size() - 1)
			if previous_cars.has(client_id) and previous_cars[client_id] == player:
				color_index = clampi(player_number - 2, 0, phone_colors.size() - 1)
			phone_appearance.paint_color = phone_colors[color_index]
			phone_appearance.accent_color = phone_accents[color_index]
			phone_appearance.neon_enabled = true
			phone_appearance.neon_color = phone_appearance.accent_color
			phone_car.apply_customization(phone_appearance)
		next_cars[client_id] = phone_car
	player.external_input_enabled = main_phone_assigned
	for old_id in previous_cars.keys():
		var old_car: Node = previous_cars[old_id]
		var next_car: Node = next_cars.get(old_id)
		if old_car != next_car and old_car != player and is_instance_valid(old_car):
			old_car.remove_from_group("race_cars")
			old_car.queue_free()
	phone_player_cars = next_cars
	if is_instance_valid(phone_controller_label):
		if is_instance_valid(phone_controller) and bool(phone_controller.get("active")):
			var connected_slots: PackedStringArray = []
			for assignment in assignments:
				connected_slots.append("J%d" % int(assignment["player"]))
			if connected_slots.is_empty():
				phone_controller_label.text = "Mando móvil activo · esperando teléfonos (máximo 4 jugadores en total)"
			else:
				phone_controller_label.text = "Teléfonos conectados: %s (%d/4)" % [", ".join(connected_slots), connected_slots.size()]
		else:
			phone_controller_label.text = "Celular como mando: desactivado"
	_refresh_split_screen()

func _copy_local_car_state(source: ArcadeCar, target: ArcadeCar) -> void:
	target.global_position = source.global_position
	target.global_rotation = source.global_rotation
	target.current_speed = source.current_speed
	target.velocity = source.velocity
	target.race_laps = source.race_laps
	target.race_waypoint_index = source.race_waypoint_index
	target.held_powerup = source.held_powerup
	target.boost_time = source.boost_time
	target.shield_time = source.shield_time
	target.slow_time = source.slow_time
	target.slow_multiplier = source.slow_multiplier
	target.emp_time = source.emp_time

func _on_phone_input_received(client_id: String, _player_number: int, states: Dictionary) -> void:
	if phone_player_cars.has(client_id):
		var phone_car: Node = phone_player_cars[client_id]
		if is_instance_valid(phone_car):
			phone_car.call("set_external_input", states)

static func resolve_split_camera_index(player_numbers: Array, player_number: int) -> int:
	for index in range(player_numbers.size()):
		if int(player_numbers[index]) == player_number:
			return index
	return -1

func _on_player_camera_requested(player_number: int) -> void:
	if split_cameras.is_empty():
		_toggle_camera()
		return
	var player_numbers: Array[int] = []
	for split_car in split_player_cars:
		if is_instance_valid(split_car):
			player_numbers.append(int(split_car.get("local_player_number")))
	var camera_index := resolve_split_camera_index(player_numbers, player_number)
	if camera_index < 0:
		return
	var split_camera := split_cameras[camera_index]
	var is_front_view := float(split_camera.get("follow_distance")) > 0.0
	if is_front_view:
		split_camera.set("follow_height", 1.45)
		split_camera.set("follow_distance", -0.35)
		split_camera.fov = 88.0
	else:
		split_camera.set("follow_height", 3.8)
		split_camera.set("follow_distance", 8.5)
		split_camera.fov = 72.0

func _on_player_pause_requested(_player_number: int) -> void:
	_toggle_pause()

func _toggle_controller_status() -> void:
	if not is_instance_valid(controller_manager):
		return
	controller_manager.call("refresh_devices")
	controller_status_label.text = controller_manager.call("get_status_text")
	controller_status_panel.visible = not controller_status_panel.visible

func _toggle_phone_controller() -> void:
	if not is_instance_valid(phone_controller):
		phone_controller = PhoneControllerServer.new()
		phone_controller.name = "PhoneControllerServer"
		phone_controller.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(phone_controller)
		phone_controller.phone_slots_changed.connect(_sync_phone_players)
		phone_controller.phone_input_received.connect(_on_phone_input_received)
	phone_controller.call("set_reserved_players", _get_reserved_player_numbers())
	if bool(phone_controller.get("active")):
		phone_controller.call("stop_server")
		phone_controller_button.text = "MANDO MÓVIL"
		phone_controller_label.text = "Celular como mando: desactivado"
		phone_qr_panel.visible = false
	else:
		var result: String = phone_controller.call("start_server")
		if result.begins_with("http://"):
			phone_controller_button.text = "CERRAR MANDO"
			phone_controller_label.text = "Conecta teléfonos a la misma Wi-Fi; cada uno ocupa una plaza libre"
			phone_qr_url_label.text = result
			var qr := QRCode.new(QRCode.ErrorCorrection.MEDIUM)
			qr.put_byte(result.to_utf8_buffer())
			var qr_image: Image = QRCode.generate_image(qr.encode(), 6, Color.WHITE, Color("#101827"), 4)
			phone_qr_texture.texture = ImageTexture.create_from_image(qr_image)
			phone_qr_panel.visible = true
		else:
			phone_controller_label.text = result
			phone_qr_panel.visible = false

func _build_powerups() -> void:
	var types := ["pulse", "shield", "surge", "emp"]
	for i in range(6):
		var pickup := PowerupPickup.new()
		pickup.name = "PowerupPickup_%02d" % i
		pickup.power_type = types[i % types.size()]
		var route_index := (i * 7 + 5) % route.size()
		var lane_offset := get_track_hazard_lane_offset(i)
		pickup.position = calculate_powerup_pickup_position(route, route_index, lane_offset)
		add_child(pickup)

static func resolve_surface_hazard(track_id: String, weather_id: String) -> String:
	if weather_id == "snow" or track_id == "mountain":
		return "ice"
	if track_id in ["forest", "canyon"] or weather_id == "rain":
		return "mud"
	return "oil"

static func get_track_hazard_lane_offset(index: int) -> float:
	match posmod(index, 3):
		0:
			return -3.2
		1:
			return 3.2
		_:
			return 0.0

static func is_finite_vector3(value: Vector3) -> bool:
	return is_finite(value.x) and is_finite(value.y) and is_finite(value.z)

static func calculate_track_hazard_position(track_route: PackedVector3Array, route_index: int, lane_offset: float) -> Vector3:
	if track_route.size() < 3 or not is_finite(lane_offset):
		return Vector3.ZERO
	var safe_index := posmod(route_index, track_route.size())
	var previous := track_route[(safe_index - 1 + track_route.size()) % track_route.size()]
	var center := track_route[safe_index]
	var next := track_route[(safe_index + 1) % track_route.size()]
	if not is_finite_vector3(previous) or not is_finite_vector3(center) or not is_finite_vector3(next):
		return Vector3.ZERO
	var forward := next - previous
	forward.y = 0.0
	if forward.length_squared() <= 0.0001:
		return center + Vector3.UP * -0.12
	forward = forward.normalized()
	var lateral := Vector3(-forward.z, 0.0, forward.x)
	var position := center + lateral * clampf(lane_offset, -5.0, 5.0) + Vector3.UP * -0.12
	return position if is_finite_vector3(position) else Vector3.ZERO

static func calculate_powerup_pickup_position(track_route: PackedVector3Array, route_index: int, lane_offset: float) -> Vector3:
	if track_route.size() < 3 or not is_finite(lane_offset):
		return Vector3.ZERO
	var safe_index := posmod(route_index, track_route.size())
	var previous := track_route[(safe_index - 1 + track_route.size()) % track_route.size()]
	var center := track_route[safe_index]
	var next := track_route[(safe_index + 1) % track_route.size()]
	if not is_finite_vector3(previous) or not is_finite_vector3(center) or not is_finite_vector3(next):
		return Vector3.ZERO
	var road_position := calculate_track_hazard_position(track_route, safe_index, lane_offset)
	if not is_finite_vector3(road_position):
		return Vector3.ZERO
	return road_position + Vector3.UP * 1.32

func _build_track_hazards() -> void:
	var hazard_points := [8, 17, 22, 30, 38, 43]
	var surface_hazard := resolve_surface_hazard(current_track_id, current_weather_id)
	var hazard_types := ["boost", surface_hazard, "oil", "boost", surface_hazard, "oil"]
	for i in range(hazard_points.size()):
		var hazard := TrackHazard.new()
		hazard.name = "TrackHazard_%02d" % i
		hazard.hazard_type = hazard_types[i]
		var route_index: int = hazard_points[i] % route.size()
		var lane_offset := get_track_hazard_lane_offset(i)
		hazard.position = calculate_track_hazard_position(route, route_index, lane_offset)
		add_child(hazard)

func _build_garage() -> void:
	garage_ui = Garage.new()
	garage_ui.name = "GarageUI"
	garage_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(garage_ui)
	garage_ui.set_target(player)

func _cycle_weather() -> void:
	var current_index := WEATHER_IDS.find(current_weather_id)
	current_weather_id = WEATHER_IDS[(current_index + 1) % WEATHER_IDS.size()]
	var weather_config := ConfigFile.new()
	weather_config.set_value("weather", "selected", current_weather_id)
	weather_config.save("user://jg_blur_weather.cfg")
	get_tree().reload_current_scene()

func _cycle_track() -> void:
	current_event_id = ""
	current_event_data.clear()
	race_lap_target = 3
	var event_config := ConfigFile.new()
	event_config.set_value("event", "selected", "")
	event_config.save("user://jg_blur_event.cfg")
	var ids: PackedStringArray = TrackCatalog.get_ids()
	var current_index := ids.find(current_track_id)
	current_track_id = ids[(current_index + 1) % ids.size()]
	var track_config := ConfigFile.new()
	track_config.set_value("track", "selected", current_track_id)
	track_config.save("user://jg_blur_track.cfg")
	get_tree().reload_current_scene()

func _toggle_garage() -> void:
	if is_instance_valid(garage_ui) and garage_ui.panel:
		garage_ui.panel.visible = not garage_ui.panel.visible
		get_tree().paused = garage_ui.panel.visible
		paused = garage_ui.panel.visible

func _build_touch_controls() -> void:
	# Android exports can report no touchscreen through DisplayServer on some
	# devices/drivers. The platform feature is the reliable fallback.
	var is_mobile := OS.has_feature("android") or OS.has_feature("ios")
	if not TouchControls.should_create_for_device(is_mobile, DisplayServer.is_touchscreen_available()):
		return
	var controls := TouchControls.new()
	controls.name = "TouchControls"
	add_child(controls)

func _add_box(label: String, at: Vector3, dimensions: Vector3, color: Color) -> void:
	_add_oriented_box(label, at, dimensions, 0.0, color)

func _add_oriented_box(label: String, at: Vector3, dimensions: Vector3, yaw: float, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = at
	body.rotation.y = yaw
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	mesh.material_override = material
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _process(delta: float) -> void:
	if not paused and not race_finished:
		race_elapsed_seconds += delta
		current_lap_seconds += delta
		if is_instance_valid(player):
			var completed_laps := int(player.get("race_laps"))
			if completed_laps > last_observed_laps:
				last_lap_seconds = current_lap_seconds
				current_lap_seconds = 0.0
				last_observed_laps = completed_laps
				if best_lap_seconds <= 0.0 or last_lap_seconds < best_lap_seconds:
					best_lap_seconds = last_lap_seconds
					var timing_config := ConfigFile.new()
					var timing_id := _get_timing_record_id()
					if not timing_id.is_empty():
						best_lap_records[timing_id] = best_lap_seconds
						timing_config.set_value("timing", "best_laps", best_lap_records)
						timing_config.set_value("timing", "best_lap", best_lap_seconds)
						timing_config.save("user://jg_blur_timing.cfg")
		if is_instance_valid(lap_time_label):
			var current_time_text := format_race_time(current_lap_seconds)
			var best_time_text := format_race_time(best_lap_seconds) if best_lap_seconds > 0.0 else "--:--.--"
			lap_time_label.text = "VUELTA: %s  |  MEJOR: %s" % [current_time_text, best_time_text]
	var primary_uses_gamepad: bool = is_instance_valid(player) and bool(player.get("local_player_controlled"))
	if not primary_uses_gamepad:
		if Input.is_action_just_pressed("pause_game"):
			_toggle_pause()
		if Input.is_action_just_pressed("change_camera"):
			_toggle_camera()
	if not is_instance_valid(player):
		return
	speed_label.text = "%03d km/h" % roundi(float(player.get("current_speed")) * 3.6)
	if is_instance_valid(chase_camera):
		var top_speed := maxf(float(player.get("max_forward_speed")), 1.0)
		var speed_ratio := clampf(absf(float(player.get("current_speed"))) / top_speed, 0.0, 1.0)
		var target_fov := 70.0 + speed_ratio * 12.0
		chase_camera.fov = lerpf(chase_camera.fov, target_fov, clampf(delta * 5.0, 0.0, 1.0))
	var racers := get_tree().get_nodes_in_group("race_cars")
	var player_progress := _get_race_progress_score(player)
	var place := 1
	for racer in racers:
		if racer == player or not is_instance_valid(racer):
			continue
		if _get_race_progress_score(racer) > player_progress:
			place += 1
	position_label.text = "VUELTA: %d / %d  |  POSICIÓN: %d / %d" % [mini(int(player.get("race_laps")) + 1, race_lap_target), race_lap_target, place, racers.size()]
	var power_name := "VACÍO"
	match str(player.get("held_powerup")):
		"pulse": power_name = "PULSO"
		"shield": power_name = "ESCUDO"
		"surge": power_name = "SOBRECARGA"
		"emp": power_name = "EMP"
	power_label.text = "PODER: %s  |  TOCAR PODER / X" % power_name
	var power_colors := {"PULSO": Color("#ff795f"), "ESCUDO": Color("#53d7ff"), "SOBRECARGA": Color("#ffe06a"), "EMP": Color("#d6a0ff"), "VACÍO": Color("#dce7f0")}
	power_label.add_theme_color_override("font_color", power_colors.get(power_name, Color.WHITE))
	var held_powerup_id := str(player.get("held_powerup"))
	if held_powerup_id != last_displayed_powerup:
		last_displayed_powerup = held_powerup_id
		var touch_layer := get_node_or_null("TouchControls")
		if is_instance_valid(touch_layer) and touch_layer.has_method("set_powerup_type"):
			touch_layer.call("set_powerup_type", held_powerup_id)
	for index in range(mini(split_player_cars.size(), split_hud_labels.size())):
		var split_car := split_player_cars[index]
		if is_instance_valid(split_car):
			var split_progress := _get_race_progress_score(split_car)
			var split_place := 1
			var all_racers := racers
			for other_car in all_racers:
				if other_car == split_car or not is_instance_valid(other_car):
					continue
				if _get_race_progress_score(other_car) > split_progress:
					split_place += 1
			var held_power := str(split_car.get("held_powerup")).to_upper()
			if held_power.is_empty():
				held_power = "VACÍO"
			split_hud_labels[index].text = "J%d | %03d km/h | V%d/%d | P%d/%d | %s" % [
				int(split_car.get("local_player_number")),
				roundi(float(split_car.get("current_speed")) * 3.6),
				mini(int(split_car.get("race_laps")) + 1, race_lap_target),
				race_lap_target,
				split_place,
				all_racers.size(),
				held_power
			]

	if not paused and not race_finished and is_instance_valid(player) and _update_human_finish_gate(delta):
		_finish_race()

static func should_finish_race_for_humans(human_lap_counts: Array, lap_target: int, wait_elapsed: float, grace_seconds: float = HUMAN_FINISH_GRACE_SECONDS) -> bool:
	if human_lap_counts.is_empty():
		return false
	var safe_target := clampi(lap_target, 1, 20)
	var safe_grace := grace_seconds if is_finite(grace_seconds) and grace_seconds > 0.0 else HUMAN_FINISH_GRACE_SECONDS
	var safe_elapsed := maxf(0.0, wait_elapsed) if is_finite(wait_elapsed) else 0.0
	if safe_elapsed >= safe_grace:
		return true
	for lap_value in human_lap_counts:
		if typeof(lap_value) != TYPE_INT or int(lap_value) < safe_target:
			return false
	return true

func _update_human_finish_gate(delta: float) -> bool:
	var human_lap_counts: Array = []
	var has_finished_human := false
	for racer in get_tree().get_nodes_in_group("race_cars"):
		if not is_instance_valid(racer) or bool(racer.get("ai_controlled")):
			continue
		var completed_laps := int(racer.get("race_laps"))
		human_lap_counts.append(completed_laps)
		if completed_laps >= race_lap_target:
			racer.set("race_finish_locked", true)
			has_finished_human = true
	if not has_finished_human:
		return false
	if not human_finish_wait_active:
		human_finish_wait_active = true
		human_finish_wait_elapsed = 0.0
	else:
		human_finish_wait_elapsed += maxf(0.0, delta) if is_finite(delta) else 0.0
	var finished_count := 0
	for laps in human_lap_counts:
		if typeof(laps) == TYPE_INT and int(laps) >= race_lap_target:
			finished_count += 1
	if is_instance_valid(status_label):
		status_label.text = "META: %d/%d jugadores humanos · espera máxima %ds" % [
			finished_count,
			human_lap_counts.size(),
			maxi(0, ceili(HUMAN_FINISH_GRACE_SECONDS - human_finish_wait_elapsed))
		]
	return should_finish_race_for_humans(human_lap_counts, race_lap_target, human_finish_wait_elapsed)

func _nearest_route_index(world_position: Vector3) -> int:
	var best_index := 0
	var best_distance := INF
	for i in range(route.size()):
		var distance := world_position.distance_squared_to(route[i])
		if distance < best_distance:
			best_distance = distance
			best_index = i
	return best_index

func _toggle_graphics() -> void:
	if is_instance_valid(graphics_ui):
		graphics_ui.toggle_panel()

func _toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused

func _toggle_camera() -> void:
	camera_mode = (camera_mode + 1) % 2
	if not split_cameras.is_empty():
		for split_camera in split_cameras:
			if camera_mode == 1:
				# Segunda vista de persecución cercana, siempre detrás del vehículo.
				split_camera.set("follow_height", 2.15)
				split_camera.set("follow_distance", 4.3)
				split_camera.fov = 78.0
			else:
				split_camera.set("follow_height", 3.0)
				split_camera.set("follow_distance", 6.5)
				split_camera.fov = 68.0
		return
	if not is_instance_valid(camera_rig) or not is_instance_valid(chase_camera):
		return
	if camera_mode == 1:
		# Vista cercana tipo chase: la cámara permanece detrás, nunca delante.
		camera_rig.position = Vector3(0.0, 2.0, 3.0)
		chase_camera.position = Vector3(0.0, 0.55, 1.3)
		chase_camera.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
		chase_camera.fov = 78.0
	else:
		camera_rig.position = Vector3(0.0, 2.8, 4.6)
		chase_camera.position = Vector3(0.0, 0.75, 2.4)
		chase_camera.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
		chase_camera.fov = 68.0


static func calculate_race_progress_score(laps: int, waypoint_index: int, waypoint_count: int, distance_to_waypoint: float, segment_length: float) -> float:
	if waypoint_count <= 0 or not is_finite(distance_to_waypoint) or not is_finite(segment_length) or segment_length <= 0.001:
		return 0.0
	var safe_laps := maxi(0, laps)
	var safe_index := clampi(waypoint_index, 0, waypoint_count - 1)
	var segment_fraction := clampf(distance_to_waypoint / segment_length, 0.0, 1.0)
	return float(safe_laps * waypoint_count + safe_index) - segment_fraction

func _get_race_progress_score(racer: Node3D) -> float:
	if route.size() < 2 or not is_instance_valid(racer) or not is_finite_vector3(racer.global_position):
		return 0.0
	var waypoint_index := clampi(int(racer.get("race_waypoint_index")), 0, route.size() - 1)
	var previous_index := (waypoint_index - 1 + route.size()) % route.size()
	var segment_vector := route[waypoint_index] - route[previous_index]
	var segment_length := segment_vector.length()
	if segment_length <= 0.001:
		return float(maxi(0, int(racer.get("race_laps")) * route.size() + waypoint_index))
	var segment_direction := segment_vector / segment_length
	var from_segment_start := racer.global_position - route[previous_index]
	var progress_along_segment := clampf(from_segment_start.dot(segment_direction), 0.0, segment_length)
	var distance_to_waypoint := segment_length - progress_along_segment
	return calculate_race_progress_score(
		int(racer.get("race_laps")),
		waypoint_index,
		route.size(),
		distance_to_waypoint,
		segment_length
	)

func _calculate_race_position(target_car: Node3D) -> int:
	var target_progress := _get_race_progress_score(target_car)
	var place := 1
	var racers := get_tree().get_nodes_in_group("race_cars")
	for racer in racers:
		if racer == target_car or not is_instance_valid(racer):
			continue
		if _get_race_progress_score(racer) > target_progress:
			place += 1
	return place

func _finish_race() -> void:
	if race_finished or not is_instance_valid(player) or not is_instance_valid(race_result_panel):
		return
	race_finished = true
	var total_racers := get_tree().get_nodes_in_group("race_cars").size()
	var place := _calculate_race_position(player)
	var reward: Dictionary
	if not current_event_id.is_empty():
		reward = career_progression.record_event_race(current_event_id, place, total_racers)
		if not bool(reward.get("ok", false)):
			reward = career_progression.record_race(place, total_racers, current_track_id)
	else:
		reward = career_progression.record_race(place, total_racers, current_track_id)
	var level_message := "\n¡SUBISTE AL NIVEL %d!" % int(reward["level"]) if bool(reward["level_up"]) else ""
	race_result_label.text = "%s: %s\nPosición final: %d / %d\nTiempo total: %s\nMejor vuelta: %s\nRecompensa: %d créditos\nExperiencia: +%d XP%s\n\nEl progreso se guarda en este dispositivo." % [
		"Evento" if not current_event_id.is_empty() else "Circuito",
		str(current_event_data.get("name", track_data.get("name", current_track_id))),
		place,
		total_racers,
		format_race_time(race_elapsed_seconds),
		format_race_time(best_lap_seconds) if best_lap_seconds > 0.0 else "--:--.--",
		int(reward["credits"]),
		int(reward["xp"]),
		level_message
	]
	career_info_label.text = career_progression.get_summary()
	race_result_panel.visible = true
	paused = true
	get_tree().paused = true

static func format_race_time(time_seconds: float) -> String:
	var safe_time := maxf(0.0, time_seconds) if is_finite(time_seconds) else 0.0
	var minutes := floori(safe_time / 60.0)
	var seconds := fmod(safe_time, 60.0)
	return "%02d:%05.2f" % [minutes, seconds]

func _toggle_event_panel() -> void:
	if not is_instance_valid(event_panel):
		return
	event_panel.visible = not event_panel.visible
	career_panel.visible = not event_panel.visible
	paused = event_panel.visible or career_panel.visible or race_finished
	get_tree().paused = paused

func _select_career_event(event_id: String) -> void:
	var event_data := CareerEventCatalog.get_event(event_id)
	if event_data.is_empty() or not CareerEventCatalog.is_unlocked(event_id, career_progression.level, career_progression.victories):
		return
	current_event_id = event_id
	var event_config := ConfigFile.new()
	event_config.set_value("event", "selected", event_id)
	event_config.save("user://jg_blur_event.cfg")
	var track_config := ConfigFile.new()
	track_config.set_value("track", "selected", str(event_data["track"]))
	track_config.save("user://jg_blur_track.cfg")
	var weather_config := ConfigFile.new()
	weather_config.set_value("weather", "selected", str(TrackCatalog.get_track(str(event_data["track"])).get("weather", "clear")))
	weather_config.save("user://jg_blur_weather.cfg")
	get_tree().paused = false
	get_tree().reload_current_scene()

func _toggle_career_panel() -> void:
	if not is_instance_valid(career_panel):
		return
	career_panel.visible = not career_panel.visible
	career_info_label.text = career_progression.get_summary()
	paused = career_panel.visible or race_finished
	get_tree().paused = paused

func _close_career_panel() -> void:
	if is_instance_valid(career_panel):
		career_panel.visible = false
	paused = race_finished
	get_tree().paused = paused
