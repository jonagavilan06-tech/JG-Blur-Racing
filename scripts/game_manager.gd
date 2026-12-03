extends Node3D
## Procedural race prototype: closed circuit, player, AI rivals and lightweight HUD.

const ArcadeCar = preload("res://scripts/arcade_car.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const Garage = preload("res://scripts/garage.gd")
const PowerupPickup = preload("res://scripts/powerup_pickup.gd")
const TrackCatalog = preload("res://scripts/track_catalog.gd")
const TrackBuilder = preload("res://scripts/track_builder.gd")
const GraphicsSettings = preload("res://scripts/graphics_settings.gd")

const TRACK_POINT_COUNT := 48
const TRACK_RADIUS_X := 36.0
const TRACK_RADIUS_Z := 48.0
const TRACK_WIDTH := 18.0
const RIVAL_COUNT := 3

var current_track_id := "coast"
var track_data: Dictionary = {}
var track_builder: Node3D
var player: CharacterBody3D
var rivals: Array[CharacterBody3D] = []
var route: PackedVector3Array = PackedVector3Array()
var speed_label: Label
var status_label: Label
var position_label: Label
var power_label: Label
var garage_ui: CanvasLayer
var paused := false
var graphics_ui: CanvasLayer

func _ready() -> void:
	var track_config := ConfigFile.new()
	if track_config.load("user://jg_blur_track.cfg") == OK:
		current_track_id = str(track_config.get_value("track", "selected", "coast"))
	track_data = TrackCatalog.get_track(current_track_id)
	_build_environment()
	_generate_route()
	_build_track()
	_build_player()
	_build_rivals()
	_build_powerups()
	_build_hud()
	_build_garage()
	_build_touch_controls()

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = track_data.get("sky", Color("#72bde8"))
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.66, 0.72)
	environment.ambient_light_energy = 0.7
	var fog_density: float = track_data.get("fog", 0.0)
	if fog_density > 0.0:
		environment.fog_enabled = true
		environment.fog_light_color = track_data.get("sky", Color("#72bde8"))
		environment.fog_density = fog_density
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	sun.light_energy = 0.75 if track_data.get("weather", "clear") in ["rain", "mist", "sandstorm", "ion_storm"] else 1.1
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

func _build_player() -> void:
	player = ArcadeCar.new()
	player.name = "PlayerCar"
	player.position = route[0] + Vector3(0.0, 0.1, -5.0)
	player.ai_waypoints = route
	player.surface_grip = float(track_data.get("grip", 1.0))
	player.race_waypoint_index = 1
	player.rotation.y = -PI * 0.5
	add_child(player)

	var camera_rig := Node3D.new()
	camera_rig.name = "ChaseCameraRig"
	camera_rig.position = Vector3(0, 3.8, 8.5)
	player.add_child(camera_rig)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.2, 5.5)
	camera.rotation_degrees = Vector3(-12, 0, 0)
	camera.current = true
	camera.fov = 72
	camera_rig.add_child(camera)

func _build_rivals() -> void:
	for i in range(RIVAL_COUNT):
		var rival := ArcadeCar.new()
		rival.name = "AIRival%d" % (i + 1)
		rival.ai_controlled = true
		rival.ai_waypoints = route
		rival.surface_grip = float(track_data.get("grip", 1.0))
		rival.ai_target_index = (i * 2 + 3) % route.size()
		rival.race_waypoint_index = rival.ai_target_index
		rival.ai_cruise_speed = 25.0 + float(i) * 2.0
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
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 18)
	panel.custom_minimum_size = Vector2(270, 112)
	canvas.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)

	speed_label = Label.new()
	speed_label.add_theme_font_size_override("font_size", 28)
	speed_label.text = "000 km/h"
	stack.add_child(speed_label)

	status_label = Label.new()
	status_label.text = "JG BLUR RACING  •  %s / %s" % [track_data.get("name", "Circuito"), str(track_data.get("weather", "clear")).to_upper()]
	stack.add_child(status_label)

	position_label = Label.new()
	position_label.text = "POSICIÓN: 1 / 4"
	stack.add_child(position_label)

	power_label = Label.new()
	power_label.text = "PODER: VACÍO  |  E / BOTÓN X"
	stack.add_child(power_label)

\tvar map_button := Button.new()
	map_button.text = "MAPA"
	map_button.anchor_left = 1.0
	map_button.anchor_right = 1.0
	map_button.offset_left = -372
	map_button.offset_top = 18
	map_button.offset_right = -262
	map_button.offset_bottom = 62
	map_button.pressed.connect(_cycle_track)
	canvas.add_child(map_button)

	var garage_button := Button.new()
	garage_button.text = "GARAGE"
	garage_button.anchor_left = 1.0
	garage_button.anchor_right = 1.0
	garage_button.offset_left = -252
	garage_button.offset_top = 18
	garage_button.offset_right = -142
	garage_button.offset_bottom = 62
	garage_button.pressed.connect(_toggle_garage)
	canvas.add_child(garage_button)

	var graphics_button := Button.new()
	graphics_button.text = "GRÁFICOS"
	graphics_button.anchor_left = 1.0
	graphics_button.anchor_right = 1.0
	graphics_button.offset_left = -492
	graphics_button.offset_top = 18
	graphics_button.offset_right = -382
	graphics_button.offset_bottom = 62
	graphics_button.pressed.connect(_toggle_graphics)
	canvas.add_child(graphics_button)

	var pause_button := Button.new()
	pause_button.text = "PAUSA"
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -132
	pause_button.offset_top = 18
	pause_button.offset_right = -22
	pause_button.offset_bottom = 62
	pause_button.pressed.connect(_toggle_pause)
	canvas.add_child(pause_button)

func _build_powerups() -> void:
	var types := ["pulse", "shield", "surge"]
	for i in range(6):
		var pickup := PowerupPickup.new()
		pickup.name = "PowerupPickup_%02d" % i
		pickup.power_type = types[i % types.size()]
		var route_index := (i * 7 + 5) % route.size()
		pickup.position = route[route_index] + Vector3.UP * 1.2
		add_child(pickup)

func _build_garage() -> void:
	garage_ui = Garage.new()
	garage_ui.name = "GarageUI"
	garage_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(garage_ui)
	garage_ui.set_target(player)

func _cycle_track() -> void:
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
	if not DisplayServer.is_touchscreen_available():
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

func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	speed_label.text = "%03d km/h" % roundi(player.current_speed * 3.6)
	var player_progress := player.race_laps * route.size() + player.race_waypoint_index
	var place := 1
	for rival in rivals:
		if is_instance_valid(rival):
			var rival_progress := rival.race_laps * route.size() + rival.race_waypoint_index
			if rival_progress > player_progress:
				place += 1
	position_label.text = "VUELTA: %d  |  POSICIÓN: %d / %d" % [player.race_laps + 1, place, RIVAL_COUNT + 1]
	var power_name := "VACÍO"
	match player.held_powerup:
		"pulse": power_name = "PULSO"
		"shield": power_name = "ESCUDO"
		"surge": power_name = "SOBRECARGA"
	power_label.text = "PODER: %s  |  E / BOTÓN X" % power_name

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
