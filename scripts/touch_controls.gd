extends CanvasLayer
## Responsive phone controls. Uses the same actions as gamepads and keyboard.

var controls_root: Control
const TOUCH_ACTIONS := ["steer_left", "steer_right", "brake", "accelerate", "use_powerup", "boost", "change_camera", "pause_game"]

static func should_create_for_device(is_mobile: bool, touchscreen_available: bool) -> bool:
	return is_mobile or touchscreen_available

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_controls()
	get_viewport().size_changed.connect(_rebuild_controls)

func _rebuild_controls() -> void:
	_release_all_actions()
	if is_instance_valid(controls_root):
		controls_root.free()
	_build_controls()

func _build_controls() -> void:
	controls_root = Control.new()
	controls_root.name = "ResponsiveTouchControls"
	controls_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	controls_root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(controls_root)
	var viewport_size := get_viewport().get_visible_rect().size
	var scale_factor := clampf(minf(viewport_size.x / 1280.0, viewport_size.y / 720.0), 0.62, 1.0)
	var button_size := Vector2(104.0, 92.0) * scale_factor
	var gap := 12.0 * scale_factor
	var margin := 26.0 * scale_factor
	var left_x := margin
	var bottom_y := -margin
	_add_button(controls_root, "◀", "steer_left", Vector2(left_x, bottom_y - button_size.y), button_size, true)
	_add_button(controls_root, "▶", "steer_right", Vector2(left_x + button_size.x + gap, bottom_y - button_size.y), button_size, true)
	var right_size := Vector2(116.0, 92.0) * scale_factor
	var right_x := -margin - right_size.x
	_add_button(controls_root, "FRENO", "brake", Vector2(right_x - right_size.x - gap, bottom_y - right_size.y), right_size, false)
	_add_button(controls_root, "GAS", "accelerate", Vector2(right_x, bottom_y - right_size.y), right_size, false)
	_add_button(controls_root, "PODER", "use_powerup", Vector2(right_x - right_size.x - gap, bottom_y - right_size.y - right_size.y - gap), right_size, false)
	_add_button(controls_root, "BOOST", "boost", Vector2(right_x, bottom_y - right_size.y - right_size.y - gap), right_size, false)
	var utility_size := Vector2(82.0, 56.0) * scale_factor
	_add_button(controls_root, "CÁMARA", "change_camera", Vector2(-margin - utility_size.x, margin), utility_size, false)
	_add_button(controls_root, "PAUSA", "pause_game", Vector2(-margin - utility_size.x * 2.0 - gap, margin), utility_size, false)

func _add_button(parent: Control, caption: String, action: String, offset: Vector2, dimensions: Vector2, left_side: bool) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = dimensions
	button.size = dimensions
	button.anchor_left = 0.0 if left_side else 1.0
	button.anchor_right = 0.0 if left_side else 1.0
	button.anchor_top = 1.0 if offset.y < 0.0 else 0.0
	button.anchor_bottom = button.anchor_top
	button.offset_left = offset.x
	button.offset_top = offset.y
	button.offset_right = offset.x + dimensions.x
	button.offset_bottom = offset.y + dimensions.y
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", maxi(12, roundi(19.0 * dimensions.x / 116.0)))
	button.add_theme_color_override("font_color", Color("#ffffff"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("#dff8ff"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.025, 0.075, 0.12, 0.66)
	normal.border_color = Color(0.16, 0.72, 1.0, 0.9)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(22)
	normal.shadow_color = Color(0, 0, 0, 0.28)
	normal.shadow_size = 5
	button.add_theme_stylebox_override("normal", normal)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.05, 0.42, 0.62, 0.94)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover", normal)
	button.button_down.connect(_press_action.bind(action))
	button.button_up.connect(_release_action.bind(action))
	parent.add_child(button)

func _release_all_actions() -> void:
	for action in TOUCH_ACTIONS:
		Input.action_release(action)

func _exit_tree() -> void:
	_release_all_actions()

func _press_action(action: String) -> void:
	if TOUCH_ACTIONS.has(action):
		Input.action_press(action)

func _release_action(action: String) -> void:
	if TOUCH_ACTIONS.has(action):
		Input.action_release(action)
