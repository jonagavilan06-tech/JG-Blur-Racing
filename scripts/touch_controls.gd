extends CanvasLayer
## On-screen controls for phones/tablets. They feed the same Input actions as
## keyboard and gamepads, so gameplay code remains platform-independent.

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_add_hold_button(root, "◀", "steer_left", Vector2(24, -112), Vector2(82, 82), true)
	_add_hold_button(root, "▶", "steer_right", Vector2(116, -112), Vector2(82, 82), true)
	_add_hold_button(root, "FRENO", "brake", Vector2(-206, -112), Vector2(88, 82), false)
	_add_hold_button(root, "GAS", "accelerate", Vector2(-108, -112), Vector2(88, 82), false)
	_add_hold_button(root, "BOOST", "boost", Vector2(-108, -210), Vector2(88, 76), false)
	_add_hold_button(root, "PODER", "use_powerup", Vector2(-206, -210), Vector2(88, 76), false)

func _add_hold_button(parent: Control, caption: String, action: String, offset: Vector2, dimensions: Vector2, left_side: bool) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = dimensions
	button.size = dimensions
	button.anchor_left = 0.0 if left_side else 1.0
	button.anchor_right = 0.0 if left_side else 1.0
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_left = offset.x
	button.offset_top = offset.y
	button.offset_right = offset.x + dimensions.x
	button.offset_bottom = offset.y + dimensions.y
	button.focus_mode = Control.FOCUS_NONE
	button.modulate = Color(1, 1, 1, 0.78)
	button.button_down.connect(_press_action.bind(action))
	button.button_up.connect(_release_action.bind(action))
	parent.add_child(button)

func _press_action(action: String) -> void:
	Input.action_press(action)

func _release_action(action: String) -> void:
	Input.action_release(action)
