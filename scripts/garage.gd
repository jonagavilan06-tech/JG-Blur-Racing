extends CanvasLayer
## In-race vehicle customization with persistent local selections.

const Customization = preload("res://scripts/vehicle_customization.gd")
const CareerProgression = preload("res://scripts/career_progression.gd")
const CareerShopCatalog = preload("res://scripts/career_shop_catalog.gd")
const SAVE_PATH := "user://jg_blur_garage.cfg"

var target_car: Node
var settings
var career
var panel: PanelContainer
var career_balance_label: Label
var garage_notice_label: Label
var paint_index := 0
var wheel_index := 0
var ride_index := 1
var wheel_size_index := 1
var spoiler_index := 0
var bumper_index := 0
var skirt_index := 0
var hood_index := 0
var vehicle_index := 0
var vehicle_class_index := 0
var tint_index := 1
var neon_index := 0
var vinyl_index := 0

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
var body_styles: Array[String] = ["Original", "Street", "Sport", "Racing"]
var vehicle_styles: Array[String] = ["Coupé", "Muscle", "Compacto deportivo"]
var vehicle_classes: Array[String] = ["Callejero", "Velocista", "Muscle", "Drift", "Rally", "Gran Turismo", "Hyperdeportivo", "Todoterreno", "Eléctrico", "Prototipo de pista"]
var tint_styles: Array[String] = ["Claro", "Oscuro", "Muy oscuro", "Azulado"]
var vinyl_styles: Array[String] = ["Sin vinilo", "Dos franjas", "Carrera", "Personalizado"]
var neon_colors: Array[Color] = [Color("#20d8ff"), Color("#ff2f92"), Color("#7cff3a"), Color("#b45cff")]

var paint_label: Label
var wheel_label: Label
var ride_label: Label
var size_label: Label
var spoiler_label: Label
var bumper_label: Label
var skirt_label: Label
var hood_label: Label
var vehicle_label: Label
var vehicle_class_label: Label
var tint_label: Label
var neon_label: Label
var vinyl_label: Label

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	settings = Customization.new()
	career = CareerProgression.new()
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
	scroll.custom_minimum_size = Vector2.ZERO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	scroll.add_child(column)

	var heading := Label.new()
	heading.text = "JG GARAGE  |  PERSONALIZACIÓN"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 20)
	column.add_child(heading)
	career_balance_label = Label.new()
	career_balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(career_balance_label)
	garage_notice_label = Label.new()
	garage_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	garage_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(garage_notice_label)

	paint_label = _add_option(column, "PINTURA", "Cambiar pintura")
	wheel_label = _add_option(column, "RUEDAS", "Cambiar color")
	ride_label = _add_option(column, "SUSPENSIÓN", "Cambiar altura")
	size_label = _add_option(column, "TAMAÑO DE RUEDAS", "Cambiar tamaño")
	spoiler_label = _add_option(column, "ALERÓN", "Cambiar estilo")
	bumper_label = _add_option(column, "PARACHOQUES", "Cambiar estilo")
	skirt_label = _add_option(column, "FALDONES", "Cambiar estilo")
	hood_label = _add_option(column, "CAPÓ", "Cambiar estilo")
	vehicle_label = _add_option(column, "CARROCERÍA", "Cambiar modelo")
	vehicle_class_label = _add_option(column, "CLASE DE VEHÍCULO", "Cambiar rendimiento")
	tint_label = _add_option(column, "CRISTALES", "Cambiar tono")
	neon_label = _add_option(column, "NEONES", "Activar / cambiar")
	vinyl_label = _add_option(column, "VINILOS", "Cambiar diseño")

	var close_button := Button.new()
	close_button.text = "VOLVER A LA CARRERA"
	close_button.pressed.connect(_close_panel)
	column.add_child(close_button)

func _add_option(parent: VBoxContainer, caption: String, button_text: String) -> Label:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 155
	row.add_child(label)
	var value := Label.new()
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(value)
	var button := Button.new()
	button.text = button_text
	button.pressed.connect(_cycle.bind(caption))
	row.add_child(button)
	return value

func toggle_panel() -> void:
	if not is_instance_valid(panel):
		return
	panel.visible = not panel.visible
	get_tree().paused = panel.visible

func _close_panel() -> void:
	panel.visible = false
	get_tree().paused = false

func _cycle(option: String) -> void:
	match option:
		"PINTURA":
			paint_index = (paint_index + 1) % paint_colors.size()
		"RUEDAS":
			wheel_index = (wheel_index + 1) % wheel_colors.size()
		"SUSPENSIÓN":
			ride_index = (ride_index + 1) % ride_heights.size()
		"TAMAÑO DE RUEDAS":
			wheel_size_index = (wheel_size_index + 1) % wheel_scales.size()
		"ALERÓN":
			spoiler_index = (spoiler_index + 1) % body_styles.size()
		"PARACHOQUES":
			bumper_index = (bumper_index + 1) % body_styles.size()
		"FALDONES":
			skirt_index = (skirt_index + 1) % body_styles.size()
		"CAPÓ":
			hood_index = (hood_index + 1) % body_styles.size()
		"CARROCERÍA":
			vehicle_index = (vehicle_index + 1) % vehicle_styles.size()
		"CLASE DE VEHÍCULO":
			vehicle_class_index = (vehicle_class_index + 1) % vehicle_classes.size()
		"CRISTALES":
			tint_index = (tint_index + 1) % tint_styles.size()
		"NEONES":
			neon_index = (neon_index + 1) % (neon_colors.size() + 1)
		"VINILOS":
			vinyl_index = (vinyl_index + 1) % vinyl_styles.size()
	if not _ensure_selected_item_unlocked(option):
		_update_labels()
		return
	_update_settings_from_indices()
	_update_labels()
	_apply()
	_save_settings()

func _ensure_selected_item_unlocked(option: String) -> bool:
	var part := ""
	var selected_style := -1
	match option:
		"ALERÓN":
			part = "spoiler"
			selected_style = spoiler_index
		"PARACHOQUES":
			part = "bumper"
			selected_style = bumper_index
		"FALDONES":
			part = "skirt"
			selected_style = skirt_index
		"CAPÓ":
			part = "hood"
			selected_style = hood_index
	if part.is_empty():
		return true
	var unlock := CareerShopCatalog.get_unlock(part, selected_style)
	if unlock.is_empty():
		return true
	career.load_profile()
	var item_id := str(unlock["id"])
	if career.has_item(item_id):
		garage_notice_label.text = "DESBLOQUEADO: %s" % str(unlock["name"])
		return true
	var purchase: Dictionary = career.purchase_item(item_id, int(unlock["price"]), int(unlock["level"]))
	if bool(purchase.get("ok", false)):
		garage_notice_label.text = "COMPRADO: %s" % str(unlock["name"])
		return true
	match str(purchase.get("reason", "")):
		"level":
			garage_notice_label.text = "REQUIERE NIVEL %d: %s" % [int(unlock["level"]), str(unlock["name"])]
		"credits":
			garage_notice_label.text = "FALTAN CRÉDITOS: %s — COSTO %d" % [str(unlock["name"]), int(unlock["price"])]
		_:
			garage_notice_label.text = "NO SE PUDO DESBLOQUEAR: %s" % str(unlock["name"])
	var fallback_style := maxi(0, selected_style - 1)
	match option:
		"ALERÓN": spoiler_index = fallback_style
		"PARACHOQUES": bumper_index = fallback_style
		"FALDONES": skirt_index = fallback_style
		"CAPÓ": hood_index = fallback_style
	return false

func _update_settings_from_indices() -> void:
	settings.paint_color = paint_colors[paint_index]
	settings.wheel_color = wheel_colors[wheel_index]
	settings.ride_height = ride_heights[ride_index]
	settings.wheel_scale = wheel_scales[wheel_size_index]
	settings.spoiler_style = spoiler_index
	settings.bumper_style = bumper_index
	settings.skirt_style = skirt_index
	settings.hood_style = hood_index
	settings.vehicle_style = vehicle_index
	settings.vehicle_class = vehicle_class_index
	settings.window_tint = tint_index
	settings.neon_enabled = neon_index > 0
	settings.neon_color = neon_colors[(neon_index - 1) % neon_colors.size()] if neon_index > 0 else neon_colors[0]
	settings.vinyl_style = vinyl_index
	settings.vinyl_color = Color("#f4f2e8") if vinyl_index < 2 else Color("#f4c430")

func _update_labels() -> void:
	if not is_instance_valid(paint_label):
		return
	paint_label.text = paint_colors[paint_index].to_html(false)
	wheel_label.text = wheel_colors[wheel_index].to_html(false)
	ride_label.text = "%+.2f" % ride_heights[ride_index]
	size_label.text = "%.2fx" % wheel_scales[wheel_size_index]
	spoiler_label.text = body_styles[spoiler_index]
	bumper_label.text = body_styles[bumper_index]
	skirt_label.text = body_styles[skirt_index]
	hood_label.text = body_styles[hood_index]
	vehicle_label.text = vehicle_styles[vehicle_index]
	vehicle_class_label.text = vehicle_classes[vehicle_class_index]
	tint_label.text = tint_styles[tint_index]
	neon_label.text = "Desactivado" if neon_index == 0 else neon_colors[neon_index - 1].to_html(false)
	vinyl_label.text = vinyl_styles[vinyl_index]
	if is_instance_valid(career_balance_label):
		career.load_profile()
		career_balance_label.text = "CRÉDITOS DISPONIBLES: %d" % career.credits

func _apply() -> void:
	_update_settings_from_indices()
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
	file.set_value("garage", "vehicle_index", vehicle_index)
	file.set_value("garage", "vehicle_class_index", vehicle_class_index)
	file.set_value("garage", "tint_index", tint_index)
	file.set_value("garage", "neon_index", neon_index)
	file.set_value("garage", "vinyl_index", vinyl_index)
	var save_error := file.save(SAVE_PATH)
	if save_error != OK and is_instance_valid(garage_notice_label):
		garage_notice_label.text = "ERROR AL GUARDAR: %s" % error_string(save_error)

func _load_settings() -> void:
	var file := ConfigFile.new()
	if file.load(SAVE_PATH) == OK:
		paint_index = sanitize_index(file.get_value("garage", "paint_index", 0), paint_colors.size() - 1)
		wheel_index = sanitize_index(file.get_value("garage", "wheel_index", 0), wheel_colors.size() - 1)
		ride_index = sanitize_index(file.get_value("garage", "ride_index", 1), ride_heights.size() - 1, 1)
		wheel_size_index = sanitize_index(file.get_value("garage", "wheel_size_index", 1), wheel_scales.size() - 1, 1)
		spoiler_index = sanitize_index(file.get_value("garage", "spoiler_index", 0), 3)
		bumper_index = sanitize_index(file.get_value("garage", "bumper_index", 0), 3)
		skirt_index = sanitize_index(file.get_value("garage", "skirt_index", 0), 3)
		hood_index = sanitize_index(file.get_value("garage", "hood_index", 0), 3)
		vehicle_index = sanitize_index(file.get_value("garage", "vehicle_index", 0), vehicle_styles.size() - 1)
		vehicle_class_index = sanitize_index(file.get_value("garage", "vehicle_class_index", 0), vehicle_classes.size() - 1)
		tint_index = sanitize_index(file.get_value("garage", "tint_index", 1), tint_styles.size() - 1, 1)
		neon_index = sanitize_index(file.get_value("garage", "neon_index", 0), neon_colors.size())
		vinyl_index = sanitize_index(file.get_value("garage", "vinyl_index", 0), vinyl_styles.size() - 1)
	career.load_profile()
	if spoiler_index == 2 and not career.has_item("spoiler_carbon"):
		spoiler_index = 1
	elif spoiler_index == 3 and not career.has_item("spoiler_aero"):
		spoiler_index = 2 if career.has_item("spoiler_carbon") else 1
	if bumper_index == 2 and not career.has_item("bumper_race"):
		bumper_index = 1
	elif bumper_index == 3 and not career.has_item("bumper_pro"):
		bumper_index = 2 if career.has_item("bumper_race") else 1
	if skirt_index == 2 and not career.has_item("skirt_aero"):
		skirt_index = 1
	elif skirt_index == 3 and not career.has_item("skirt_race"):
		skirt_index = 2 if career.has_item("skirt_aero") else 1
	if hood_index == 2 and not career.has_item("hood_vented"):
		hood_index = 1
	elif hood_index == 3 and not career.has_item("hood_carbon"):
		hood_index = 2 if career.has_item("hood_vented") else 1
	_update_settings_from_indices()

static func sanitize_index(value: Variant, maximum: int, fallback: int = 0) -> int:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return clampi(fallback, 0, maxi(0, maximum))
	var numeric_value := float(value)
	if not is_finite(numeric_value):
		return clampi(fallback, 0, maxi(0, maximum))
	return clampi(roundi(numeric_value), 0, maxi(0, maximum))
