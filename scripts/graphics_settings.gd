extends CanvasLayer
## Mobile-first runtime graphics profiles and manual controls for Android phones.

const SAVE_PATH := "user://jg_blur_graphics.cfg"
const PRESETS := {
	"tv": {"name": "TV - RENDIMIENTO", "scale": 0.85, "fps": 30, "shadows": false, "msaa": Viewport.MSAA_DISABLED},
	"balanced": {"name": "EQUILIBRADO", "scale": 0.90, "fps": 60, "shadows": false, "msaa": Viewport.MSAA_DISABLED},
	"realistic": {"name": "REALISTA", "scale": 1.0, "fps": 60, "shadows": true, "msaa": Viewport.MSAA_2X},
	"ultra": {"name": "ULTRA - ANDROID POTENTE", "scale": 1.0, "fps": 60, "shadows": true, "msaa": Viewport.MSAA_4X}
}

var world_environment: WorldEnvironment
var key_light: DirectionalLight3D
var selected_preset := "tv"
var render_scale := 0.85
var fps_limit := 30
var shadows_enabled := false
var msaa_level := Viewport.MSAA_DISABLED
var panel: PanelContainer
var preset_picker: OptionButton
var scale_slider: HSlider
var fps_picker: OptionButton
var shadows_toggle: CheckBox
var msaa_picker: OptionButton
var info_label: Label

func _ready() -> void:
	layer = 10
	add_to_group("graphics_settings")
	process_mode = Node.PROCESS_MODE_ALWAYS
	selected_preset = get_default_profile(OS.has_feature("android"), OS.has_feature("android") or DisplayServer.is_touchscreen_available())
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		selected_preset = str(config.get_value("graphics", "preset", selected_preset))
	if not PRESETS.has(selected_preset):
		selected_preset = "tv"
	var profile: Dictionary = PRESETS[selected_preset]
	render_scale = sanitize_render_scale(float(config.get_value("graphics", "scale", profile["scale"])))
	fps_limit = sanitize_fps_limit(int(config.get_value("graphics", "fps", profile["fps"])))
	shadows_enabled = sanitize_boolean(config.get_value("graphics", "shadows", profile["shadows"]), bool(profile["shadows"]))
	msaa_level = sanitize_msaa_level(int(config.get_value("graphics", "msaa", profile["msaa"])))
	_build_panel()
	_apply_settings()

static func sanitize_render_scale(value: float) -> float:
	if not is_finite(value):
		return 0.85
	return clampf(value, 0.85, 1.0)

static func sanitize_fps_limit(value: int) -> int:
	return value if value in [30, 45, 60] else 30

static func sanitize_msaa_level(value: int) -> int:
	return clampi(value, Viewport.MSAA_DISABLED, Viewport.MSAA_4X)

static func sanitize_profile_id(profile_id: String) -> String:
	var candidate := profile_id.strip_edges().to_lower()
	return candidate if PRESETS.has(candidate) else "tv"

static func sanitize_boolean(value: Variant, fallback: bool = false) -> bool:
	return value if typeof(value) == TYPE_BOOL else fallback

static func get_default_profile(is_android: bool, has_touchscreen: bool) -> String:
	return "realistic" if is_android and has_touchscreen else "balanced"

static func get_default_render_scale(profile_id: String) -> float:
	var profile: Dictionary = PRESETS[sanitize_profile_id(profile_id)]
	return float(profile["scale"])

func configure(environment_node: WorldEnvironment, light_node: DirectionalLight3D) -> void:
	world_environment = environment_node
	key_light = light_node
	if is_node_ready():
		_apply_settings()

func register_weather_particles(particles: CPUParticles3D) -> void:
	if not is_instance_valid(particles):
		return
	particles.add_to_group("graphics_weather")
	particles.set_meta("base_amount", particles.amount)
	_apply_weather_quality()

func _apply_weather_quality() -> void:
	for particles in get_tree().get_nodes_in_group("graphics_weather"):
		if is_instance_valid(particles):
			var base_amount := int(particles.get_meta("base_amount", particles.amount))
			particles.amount = get_scaled_particle_amount(base_amount, selected_preset)

static func get_scaled_particle_amount(base_amount: int, profile_id: String) -> int:
	var factors := {"tv": 0.35, "balanced": 0.65, "realistic": 1.0, "ultra": 1.35}
	var factor: float = float(factors.get(sanitize_profile_id(profile_id), 0.35))
	if base_amount <= 0:
		return 0
	return clampi(roundi(float(mini(base_amount, 512)) * factor), 4, 128)

func _build_panel() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	panel = PanelContainer.new()
	panel.anchor_left = 0.04
	panel.anchor_top = 0.05
	panel.anchor_right = 0.96
	panel.anchor_bottom = 0.95
	panel.offset_left = 0.0
	panel.offset_top = 0.0
	panel.offset_right = 0.0
	panel.offset_bottom = 0.0
	panel.visible = false
	root.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 9)
	scroll.add_child(column)

	var heading := Label.new()
	heading.text = "AJUSTES GRÁFICOS  |  CALIDAD 3D"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 20)
	column.add_child(heading)

	preset_picker = OptionButton.new()
	preset_picker.add_item("TV - Rendimiento", 0)
	preset_picker.add_item("Equilibrado", 1)
	preset_picker.add_item("Realista", 2)
	preset_picker.add_item("Ultra - Android potente", 3)
	preset_picker.item_selected.connect(_on_preset_selected)
	column.add_child(preset_picker)

	var scale_row := HBoxContainer.new()
	column.add_child(scale_row)
	var scale_label := Label.new()
	scale_label.text = "Resolución 3D"
	scale_label.custom_minimum_size.x = 145
	scale_row.add_child(scale_label)
	scale_slider = HSlider.new()
	scale_slider.min_value = 85
	scale_slider.max_value = 100
	scale_slider.step = 5
	scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_slider.value_changed.connect(_on_scale_changed)
	scale_row.add_child(scale_slider)

	var fps_row := HBoxContainer.new()
	column.add_child(fps_row)
	var fps_label := Label.new()
	fps_label.text = "Límite de FPS"
	fps_label.custom_minimum_size.x = 145
	fps_row.add_child(fps_label)
	fps_picker = OptionButton.new()
	fps_picker.add_item("30 FPS", 30)
	fps_picker.add_item("45 FPS", 45)
	fps_picker.add_item("60 FPS", 60)
	fps_picker.item_selected.connect(_on_fps_selected)
	fps_row.add_child(fps_picker)

	shadows_toggle = CheckBox.new()
	shadows_toggle.text = "Sombras dinámicas"
	shadows_toggle.toggled.connect(_on_shadows_toggled)
	column.add_child(shadows_toggle)

	var msaa_row := HBoxContainer.new()
	column.add_child(msaa_row)
	var msaa_label := Label.new()
	msaa_label.text = "Antialiasing"
	msaa_label.custom_minimum_size.x = 145
	msaa_row.add_child(msaa_label)
	msaa_picker = OptionButton.new()
	msaa_picker.add_item("Desactivado", 0)
	msaa_picker.add_item("MSAA 2x", 1)
	msaa_picker.add_item("MSAA 4x", 2)
	msaa_picker.item_selected.connect(_on_msaa_selected)
	msaa_row.add_child(msaa_picker)

	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.custom_minimum_size.y = 38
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
	selected_preset = ids[clampi(index, 0, ids.size() - 1)]
	var profile: Dictionary = PRESETS[selected_preset]
	render_scale = float(profile["scale"])
	fps_limit = int(profile["fps"])
	shadows_enabled = bool(profile["shadows"])
	msaa_level = int(profile["msaa"])
	_apply_settings()
	_save_settings()

func _on_scale_changed(value: float) -> void:
	render_scale = value / 100.0
	_apply_settings()
	_save_settings()

func _on_fps_selected(index: int) -> void:
	fps_limit = [30, 45, 60][clampi(index, 0, 2)]
	_apply_settings()
	_save_settings()

func _on_shadows_toggled(enabled: bool) -> void:
	shadows_enabled = enabled
	_apply_settings()
	_save_settings()

func _on_msaa_selected(index: int) -> void:
	msaa_level = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(index, 0, 2)]
	_apply_settings()
	_save_settings()

func _apply_settings() -> void:
	Engine.max_fps = fps_limit
	var viewport := get_viewport()
	if viewport:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		viewport.scaling_3d_scale = render_scale
		viewport.msaa_3d = msaa_level
	if is_instance_valid(key_light):
		key_light.shadow_enabled = shadows_enabled
	_apply_weather_quality()
	if is_instance_valid(world_environment) and is_instance_valid(world_environment.environment):
		var environment := world_environment.environment
		environment.glow_enabled = selected_preset != "tv"
		environment.glow_intensity = 0.36 if selected_preset == "balanced" else (0.62 if selected_preset == "realistic" else 0.78)
		environment.glow_strength = 0.72
		environment.glow_bloom = 0.045 if selected_preset == "balanced" else 0.07
		environment.adjustment_enabled = true
		environment.adjustment_contrast = 1.06 if selected_preset == "tv" else 1.10
		environment.adjustment_saturation = 1.08 if selected_preset == "tv" else 1.16
	if is_instance_valid(preset_picker):
		var ids := ["tv", "balanced", "realistic", "ultra"]
		preset_picker.select(ids.find(selected_preset))
	if is_instance_valid(scale_slider):
		scale_slider.set_value_no_signal(render_scale * 100.0)
	if is_instance_valid(fps_picker):
		fps_picker.select([30, 45, 60].find(fps_limit))
	if is_instance_valid(shadows_toggle):
		shadows_toggle.set_pressed_no_signal(shadows_enabled)
	if is_instance_valid(msaa_picker):
		msaa_picker.select(msaa_level)
	if is_instance_valid(info_label):
		info_label.text = "%d%% de resolución 3D  |  %d FPS  |  Sombras: %s" % [
			roundi(render_scale * 100.0),
			fps_limit,
			"SÍ" if shadows_enabled else "NO"
		]

func _save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("graphics", "preset", selected_preset)
	config.set_value("graphics", "scale", render_scale)
	config.set_value("graphics", "fps", fps_limit)
	config.set_value("graphics", "shadows", shadows_enabled)
	config.set_value("graphics", "msaa", msaa_level)
	var save_error := config.save(SAVE_PATH)
	if save_error != OK and is_instance_valid(info_label):
		info_label.text = "ERROR AL GUARDAR AJUSTES: %s" % error_string(save_error)
