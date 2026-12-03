extends CanvasLayer
## Multi-touch controls with independent finger tracking for Android.

var controls_root: Control
var touch_bindings: Dictionary = {}
var control_hitboxes: Dictionary = {}
var control_panels: Dictionary = {}
var control_styles: Dictionary = {}
var control_labels: Dictionary = {}

const TOUCH_ACTIONS := ["steer_left", "steer_right", "brake", "accelerate", "use_powerup", "boost", "change_camera", "pause_game"]

static func should_create_for_device(is_mobile: bool, touchscreen_available: bool) -> bool:
	return is_mobile or touchscreen_available

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_controls()
	get_viewport().size_changed.connect(_rebuild_controls)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if touch_bindings.has(touch.index):
				return
			var action := _action_at_position(touch.position)
			if action.is_empty():
				return
			touch_bindings[touch.index] = action
			Input.action_press(action)
			_set_control_pressed(action, true)
			get_viewport().set_input_as_handled()
		else:
			if not touch_bindings.has(touch.index):
				return
			var action := str(touch_bindings[touch.index])
			touch_bindings.erase(touch.index)
			if not _is_action_held(action):
				Input.action_release(action)
				_set_control_pressed(action, false)
			get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_release_all_actions()

func _action_at_position(point: Vector2) -> String:
	for action in ["pause_game", "change_camera", "use_powerup", "boost", "steer_left", "steer_right", "brake", "accelerate"]:
		if control_hitboxes.has(action):
			var hitbox: Rect2 = control_hitboxes[action]
			if hitbox.has_point(point):
				return action
	return ""

func _is_action_held(action: String) -> bool:
	for bound_action in touch_bindings.values():
		if str(bound_action) == action:
			return true
	return false

func _rebuild_controls() -> void:
	_release_all_actions()
	if is_instance_valid(controls_root):
		controls_root.free()
	_build_controls()

func _build_controls() -> void:
	controls_root = Control.new()
	controls_root.name = "ResponsiveTouchControls"
	controls_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(controls_root)
	control_hitboxes.clear()
	control_panels.clear()
	control_styles.clear()
	control_labels.clear()

	var viewport_size := get_viewport().get_visible_rect().size
	var scale_factor := clampf(minf(viewport_size.x / 1280.0, viewport_size.y / 720.0), 0.82, 1.18)
	var margin := 30.0 * scale_factor
	var gap := 14.0 * scale_factor

	# Steering remains in the lower-left area, with larger, rounder direction pads.
	var direction_size := Vector2(116.0, 98.0) * scale_factor
	var left_y := viewport_size.y - margin - direction_size.y
	_add_control("steer_left", "◀", Rect2(Vector2(margin, left_y), direction_size), "steer")
	_add_control("steer_right", "▶", Rect2(Vector2(margin + direction_size.x + gap, left_y), direction_size), "steer")

	# Real-car-inspired pedals: brake on the left, accelerator on the right.
	var pedal_size := Vector2(112.0, 168.0) * scale_factor
	var pedal_y := viewport_size.y - margin - pedal_size.y
	var accelerator_x := viewport_size.x - margin - pedal_size.x
	var brake_x := accelerator_x - gap - pedal_size.x
	_add_control("brake", "FRENO", Rect2(Vector2(brake_x, pedal_y), pedal_size), "brake")
	_add_control("accelerate", "ACELERAR", Rect2(Vector2(accelerator_x, pedal_y), pedal_size), "accelerate")

	var utility_size := Vector2(104.0, 58.0) * scale_factor
	var utility_y := pedal_y - utility_size.y - 14.0 * scale_factor
	_add_control("use_powerup", "PODER", Rect2(Vector2(brake_x, utility_y), utility_size), "utility")
	_add_control("boost", "TURBO", Rect2(Vector2(accelerator_x, utility_y), utility_size), "utility")

	var small_size := Vector2(96.0, 54.0) * scale_factor
	# Keep utility touch hitboxes below the race menu. On Android, _input runs
	# before GUI button dispatch, so overlapping hitboxes would swallow menu taps.
	var small_y := maxf(116.0, utility_y - small_size.y - gap)
	_add_control("change_camera", "CÁMARA", Rect2(Vector2(viewport_size.x - margin - small_size.x, small_y), small_size), "utility")
	_add_control("pause_game", "PAUSA", Rect2(Vector2(viewport_size.x - margin - small_size.x * 2.0 - gap, small_y), small_size), "utility")

func _add_control(action: String, caption: String, rect: Rect2, style: String) -> void:
	control_hitboxes[action] = rect
	var panel := Panel.new()
	panel.name = "Touch_" + action
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.set_border_width_all(2)
	box.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	box.shadow_size = 5
	if style == "steer":
		box.bg_color = Color(0.025, 0.075, 0.12, 0.78)
		box.border_color = Color(0.20, 0.76, 1.0, 0.96)
		box.set_corner_radius_all(30)
	elif style == "brake":
		box.bg_color = Color(0.34, 0.055, 0.045, 0.88)
		box.border_color = Color(1.0, 0.30, 0.22, 0.98)
		box.corner_radius_top_left = 25
		box.corner_radius_top_right = 25
		box.corner_radius_bottom_left = 12
		box.corner_radius_bottom_right = 12
	else:
		box.bg_color = Color(0.035, 0.22, 0.16, 0.88) if style == "accelerate" else Color(0.025, 0.075, 0.12, 0.82)
		box.border_color = Color(0.25, 1.0, 0.58, 0.98) if style == "accelerate" else Color(0.16, 0.72, 1.0, 0.9)
		box.set_corner_radius_all(18 if style == "utility" else 12)
	panel.add_theme_stylebox_override("panel", box)
	control_panels[action] = panel
	control_styles[action] = box.duplicate()
	controls_root.add_child(panel)

	if style == "brake" or style == "accelerate":
		for groove_index in range(3):
			var groove := ColorRect.new()
			groove.color = Color(1.0, 1.0, 1.0, 0.22)
			groove.size = Vector2(rect.size.x * 0.52, maxf(3.0, 4.0 * rect.size.x / 112.0))
			groove.position = Vector2((rect.size.x - groove.size.x) * 0.5, rect.size.y * 0.20 + groove_index * 11.0 * rect.size.x / 112.0)
			groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
			panel.add_child(groove)

	var label := Label.new()
	label.text = caption
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color("#ffffff"))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_font_size_override("font_size", maxi(14, roundi((25.0 if style == "steer" else 17.0) * rect.size.x / 112.0)))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(label)
	control_labels[action] = label

func set_powerup_type(power_type: String) -> void:
	var label := control_labels.get("use_powerup") as Label
	if not is_instance_valid(label):
		return
	match power_type:
		"pulse": label.text = "PULSO"
		"shield": label.text = "ESCUDO"
		"surge": label.text = "TURBO"
		"emp": label.text = "EMP"
		_: label.text = "PODER"

func _release_all_actions() -> void:
	touch_bindings.clear()
	for action in TOUCH_ACTIONS:
		Input.action_release(action)
		_set_control_pressed(action, false)

func _set_control_pressed(action: String, pressed: bool) -> void:
	var panel := control_panels.get(action) as Panel
	if not is_instance_valid(panel):
		return
	var style := control_styles.get(action) as StyleBoxFlat
	if not is_instance_valid(style):
		return
	var active := style.duplicate() as StyleBoxFlat
	if pressed:
		active.bg_color = active.bg_color.lightened(0.24)
		active.border_color = Color.WHITE
		active.shadow_size = 2
		panel.add_theme_stylebox_override("panel", active)
	else:
		panel.add_theme_stylebox_override("panel", style)

func _exit_tree() -> void:
	_release_all_actions()

# Kept as direct helpers for automated input-state tests.
func _press_action(action: String) -> void:
	if TOUCH_ACTIONS.has(action):
		Input.action_press(action)

func _release_action(action: String) -> void:
	if TOUCH_ACTIONS.has(action):
		Input.action_release(action)
