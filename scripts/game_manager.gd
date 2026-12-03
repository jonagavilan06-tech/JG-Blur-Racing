extends Node3D
## Builds the first playable greybox scene. Art assets will replace these primitives
## as the vehicle, track and environment milestones progress.

const ArcadeCar = preload("res://scripts/arcade_car.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")

var player: CharacterBody3D
var speed_label: Label
var status_label: Label
var paused := false

func _ready() -> void:
	_build_environment()
	_build_track()
	_build_player()
	_build_hud()
	_build_touch_controls()

func _build_environment() -> void:
	var world := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = ProceduralSkyMaterial.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.62, 0.72)
	environment.ambient_light_energy = 0.65
	world.environment = environment
	add_child(world)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -25.0, 0.0)
	sun.light_energy = 1.1
	add_child(sun)

func _build_track() -> void:
	_add_box("Ground", Vector3(0, -0.65, 0), Vector3(150, 0.5, 150), Color(0.12, 0.30, 0.18))
	_add_box("Race asphalt", Vector3(0, -0.32, 0), Vector3(18, 0.18, 100), Color(0.12, 0.13, 0.15))
	_add_box("Left barrier", Vector3(-9.4, 0.15, 0), Vector3(0.7, 1.1, 100), Color(0.85, 0.18, 0.12))
	_add_box("Right barrier", Vector3(9.4, 0.15, 0), Vector3(0.7, 1.1, 100), Color(0.85, 0.18, 0.12))
	for z in range(-46, 50, 8):
		_add_box("Lane marker", Vector3(0, -0.205, z), Vector3(0.22, 0.025, 3.2), Color(0.92, 0.92, 0.86))
	_add_box("Start line", Vector3(0, -0.19, 32), Vector3(17.5, 0.035, 0.7), Color(0.95, 0.95, 0.95))

func _build_player() -> void:
	player = ArcadeCar.new()
	player.name = "PlayerCar"
	player.position = Vector3(0, 0.1, 20)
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

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(22, 18)
	panel.custom_minimum_size = Vector2(245, 82)
	canvas.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	speed_label = Label.new()
	speed_label.add_theme_font_size_override("font_size", 28)
	speed_label.text = "000 km/h"
	stack.add_child(speed_label)
	status_label = Label.new()
	status_label.text = "JG BLUR RACING  •  PROTOTIPO"
	stack.add_child(status_label)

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

func _build_touch_controls() -> void:
	if not DisplayServer.is_touchscreen_available():
		return
	var controls := TouchControls.new()
	controls.name = "TouchControls"
	add_child(controls)

func _add_box(label: String, at: Vector3, dimensions: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = at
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
	if is_instance_valid(player) and is_instance_valid(speed_label):
		speed_label.text = "%03d km/h" % roundi(player.current_speed * 3.6)

func _toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused
