extends CanvasLayer
## Runtime graphics presets designed for low-memory Android TV through powerful PCs.

const SAVE_PATH := "user://jg_blur_graphics.cfg"
const PRESETS := {
	"tv": {
		"name": "TV - RENDIMIENTO",
		"scale": 0.65,
		"fps": 30,
		"shadows": false,
		"msaa": Viewport.MSAA_DISABLED
	},
	"balanced": {
		"name": "EQUILIBRADO",
		"scale": 0.82,
		"fps": 60,
		"shadows": false,
		"msaa": Viewport.MSAA_DISABLED
	},
	"realistic": {
		"name": "REALISTA",
		"scale": 1.0,
		"fps": 60,
		"shadows": true,
		"msaa": Viewport.MSAA_2X
	},
	"ultra": {
		"name": "ULTRA - PC POTENTE",
		"scale": 1.0,
		"fps": 60,
		"shadows": true,
		"msaa": Viewport.MSAA_4X
	}
}

var world_environment: WorldEnvironment
var key_light: DirectionalLight3D
var selected_preset := "tv"
var panel: PanelContainer
var preset_picker: OptionButton
var info_label: Label

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		selected_preset = str(config.get_value("graphics", "preset", "tv"))
	if not PRESETS.has(selected_preset):
		selected_preset = "tv"
	_build_panel()
	_apply_preset(selected_preset)

func configure(environment_node: WorldEnvironment, light_node: DirectionalLight3D) -> void:
	world_environment = environment_node
	key_light = light_node
	if is_node_ready():
		_apply_preset(selected_preset)

func register_weather_particles(particles: CPUParticles3D) -> void:
	particles.add_to_group("graphics_weather")
	particles.set_meta("base_amount", particles.amount)
	_apply_weather_quality()

func _apply_weather_quality() -> void:
	var factors := {"tv": 0.35, "balanced": 0.65, "realistic": 1.0, "ultra": 1.35}
	var factor: float = float(factors.get(selected_preset, 0.35))
	for particles in get_tree().get_nodes_in_group("graphics_weather"):
		if is_instance_valid(particles):
			var base_amount := int(particles.get_meta("base_amount", particles.amount))
			particles.amount = clampi(roundi(float(base_amount) * factor), 8, 128)

func _build_panel() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -250
	panel.offset_top = -145
	panel.offset_right = 250
	panel.offset_bottom = 145
	panel.visible = false
	root.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var heading := Label.new()
	heading.text = "AJUSTES GRÁFICOS  |  CALIDAD 3D"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 20)
	column.add_child(heading)

	preset_picker = OptionButton.new()
	preset_picker.add_item("TV - Rendimiento", 0)
	preset_picker.add_item("Equilibrado", 1)
	preset_picker.add_item("Realista", 2)
	preset_picker.add_item("Ultra - PC potente", 3)
	preset_picker.item_selected.connect(_on_preset_selected)
	column.add_child(preset_picker)

	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size.y = 72
	column.add_child(info_label)

	var close_button := Button.new()
	close_button.text = "VOLVER A LA CARRERA"
	close_button.pressed.connect(_close_panel)
	column.add_child(close_button)

func toggle_panel() -> void:
	if not is_instance_valid(panel):
		return
	panel.visible = not panel.visible
	get_tree().paused = panel.visible

func _close_panel() -> void:
	panel.visible = false
	get_tree().paused = false

func _on_preset_selected(index: int) -> void:
	var ids := ["tv", "balanced", "realistic", "ultra"]
	_apply_preset(ids[clampi(index, 0, ids.size() - 1)])
	var config := ConfigFile.new()
	config.set_value("graphics", "preset", selected_preset)
	config.save(SAVE_PATH)

func _apply_preset(preset_id: String) -> void:
	selected_preset = preset_id
	var profile: Dictionary = PRESETS[selected_preset]
	Engine.max_fps = int(profile["fps"])
	var viewport := get_viewport()
	if viewport:
		RenderingServer.viewport_set_scaling_3d_mode(viewport.get_viewport_rid(), Viewport.SCALING_3D_MODE_BILINEAR)
		RenderingServer.viewport_set_scaling_3d_scale(viewport.get_viewport_rid(), float(profile["scale"]))
		RenderingServer.viewport_set_msaa_3d(viewport.get_viewport_rid(), int(profile["msaa"]))
	if is_instance_valid(key_light):
		key_light.shadow_enabled = bool(profile["shadows"])
	_apply_weather_quality()
	if is_instance_valid(preset_picker):
		var ids := ["tv", "balanced", "realistic", "ultra"]
		preset_picker.select(ids.find(selected_preset))
	if is_instance_valid(info_label):
		info_label.text = "%s\nResolución 3D: %d%%  |  Límite: %d FPS  |  Sombras: %s" % [
			profile["name"],
			roundi(float(profile["scale"]) * 100.0),
			int(profile["fps"]),
			"SÍ" if bool(profile["shadows"]) else "NO"
		]
