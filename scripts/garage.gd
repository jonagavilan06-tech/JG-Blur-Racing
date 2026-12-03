extends CanvasLayer
## Lightweight in-race garage. Changes are applied immediately and saved locally.

const Customization = preload("res://scripts/vehicle_customization.gd")
const SAVE_PATH := "user://jg_blur_garage.cfg"

var target_car: Node
var settings
var panel: PanelContainer
var paint_index := 0
var wheel_index := 0
var ride_index := 1
var wheel_size_index := 1

var paint_colors: Array[Color] = [
	Color("#0878d1"), Color("#e53935"), Color("#f4c430"),
	Color("#eeeeee"), Color("#252a32"), Color("#22a06b"),
	Color("#9b59b6"), Color("#ff6f00")
]
var wheel_colors: Array[Color] = [
	Color("#17191d"), Color("#b8bec7"), Color("#d4a017"), Color("#d94b35")
]
var ride_heights: Array[float] = [-0.05, 0.0, 0.12, 0.24]
var wheel_scales: Array[float] = [0.9, 1.0, 1.1, 1.18]

var paint_label: Label
var wheel_label: Label
var ride_label: Label
var size_label: Label
var spoiler_label: Label
var bumper_label: Label
var skirt_label: Label
var hood_label: Label
var spoiler_index := 0
var bumper_index := 0
var skirt_index := 0
var hood_index := 0
var body_styles: Array[String] = ["Original", "Street", "Sport", "Racing"]

func _ready() -> void:
	settings = Customization.new()
	_load_settings()
	_build_ui()
	_apply()

func set_target(car: Node) -> void:
	target_car = car
	if is_node_ready():
		_apply()

func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -230
	panel.offset_top = -210
	panel.offset_right = 230
	panel.offset_bottom = 210
	root.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var heading := Label.new()
	heading.text = "JG GARAGE  |  PERSONALIZACIÓN"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 20)
	column.add_child(heading)

	paint_label = _add_option(column, "PINTURA", "Cambiar pintura")
	wheel_label = _add_option(column, "RUEDAS", "Cambiar color")
	ride_label = _add_option(column, "SUSPENSIÓN", "Cambiar altura")
	size_label = _add_option(column, "TAMAÑO DE RUEDAS", "Cambiar tamaño")
	spoiler_label = _add_option(column, "ALERÓN", "Cambiar estilo")
	bumper_label = _add_option(column, "PARACHOQUES", "Cambiar estilo")
	skirt_label = _add_option(column, "FALDONES", "Cambiar estilo")
	hood_label = _add_option(column, "CAPÓ", "Cambiar estilo")

	var close_button := Button.new()
	close_button.text = "VOLVER A LA CARRERA"
	close_button.pressed.connect(func(): panel.visible = false)
	column.add_child(close_button)

func _add_option(parent: VBoxContainer, caption: String, button_text: String) -> Label:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 170
	row.add_child(label)
	var value := Label.new()
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(value)
	var button := Button.new()
	button.text = button_text
	button.pressed.connect(_cycle.bind(caption))
	row.add_child(button)
	return value

func _cycle(option: String) -> void:
	match option:
		"PINTURA":
			paint_index = (paint_index + 1) % paint_colors.size()
			settings.paint_color = paint_colors[paint_index]
		"RUEDAS":
			wheel_index = (wheel_index + 1) % wheel_colors.size()
			settings.wheel_color = wheel_colors[wheel_index]
		"SUSPENSIÓN":
			ride_index = (ride_index + 1) % ride_heights.size()
			settings.ride_height = ride_heights[ride_index]
		"TAMAÑO DE RUEDAS":
			wheel_size_index = (wheel_size_index + 1) % wheel_scales.size()
			settings.wheel_scale = wheel_scales[wheel_size_index]
	settings.spoiler_style = spoiler_index
	settings.bumper_style = bumper_index
	settings.skirt_style = skirt_index
	settings.hood_style = hood_index
		"ALERÓN":
			spoiler_index = (spoiler_index + 1) % body_styles.size()
			settings.spoiler_style = spoiler_index
		"PARACHOQUES":
			bumper_index = (bumper_index + 1) % body_styles.size()
			settings.bumper_style = bumper_index
		"FALDONES":
			skirt_index = (skirt_index + 1) % body_styles.size()
			settings.skirt_style = skirt_index
		"CAPÓ":
			hood_index = (hood_index + 1) % body_styles.size()
			settings.hood_style = hood_index
	_update_labels()
	_apply()
	_save_settings()

func _update_labels() -> void:
	paint_label.text = paint_colors[paint_index].to_html(false)
	wheel_label.text = wheel_colors[wheel_index].to_html(false)
	ride_label.text = "%+.2f" % ride_heights[ride_index]
	size_label.text = "%.2fx" % wheel_scales[wheel_size_index]
	spoiler_label.text = body_styles[spoiler_index]
	bumper_label.text = body_styles[bumper_index]
	skirt_label.text = body_styles[skirt_index]
	hood_label.text = body_styles[hood_index]

func _apply() -> void:
	if is_instance_valid(target_car) and target_car.has_method("apply_customization"):
		target_car.apply_customization(settings)
	_update_labels()

func _save_settings() -> void:
	var file := ConfigFile.new()
	file.set_value("garage", "paint_index", paint_index)
	file.set_value("garage", "wheel_index", wheel_index)
	file.set_value("garage", "ride_index", ride_index)
	file.set_value("garage", "wheel_size_index", wheel_size_index)
	file.set_value("garage", "spoiler_index", spoiler_index)
	file.set_value("garage", "bumper_index", bumper_index)
	file.set_value("garage", "skirt_index", skirt_index)
	file.set_value("garage", "hood_index", hood_index)
	file.save(SAVE_PATH)

func _load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) != OK:
		_update_settings_from_indices()
		return
	paint_index = clampi(int(file.get_value("garage", "paint_index", 0)), 0, paint_colors.size() - 1)
	wheel_index = clampi(int(file.get_value("garage", "wheel_index", 0)), 0, wheel_colors.size() - 1)
	ride_index = clampi(int(file.get_value("garage", "ride_index", 1)), 0, ride_heights.size() - 1)
	wheel_size_index = clampi(int(file.get_value("garage", "wheel_size_index", 1)), 0, wheel_scales.size() - 1)
	spoiler_index = clampi(int(file.get_value("garage", "spoiler_index", 0)), 0, 3)
	bumper_index = clampi(int(file.get_value("garage", "bumper_index", 0)), 0, 3)
	skirt_index = clampi(int(file.get_value("garage", "skirt_index", 0)), 0, 3)
	hood_index = clampi(int(file.get_value("garage", "hood_index", 0)), 0, 3)
	_update_settings_from_indices()

func _update_settings_from_indices() -> void:
	settings.paint_color = paint_colors[paint_index]
	settings.wheel_color = wheel_colors[wheel_index]
	settings.ride_height = ride_heights[ride_index]
	settings.wheel_scale = wheel_scales[wheel_size_index]
