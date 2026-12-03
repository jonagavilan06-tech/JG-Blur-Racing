extends CanvasLayer
## On-screen controls for phones/tablets. Buttons map to the same Input actions
## used by keyboard and physical gamepads, keeping input handling centralized.

func _ready() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	_add_hold_button(root, "◀", "steer_left", Vector2(24, -112), Vector2(82, 82), true)
	_add_hold_button(root, "▶", "steer_right", Vector2(116, -112), Vector2(82, 82), true)
	_add_hold_button(root, "FRENO", "brake", Vector2(-206, -112), Vector2(88, 82), false)
	_add_hold_button(root, "GAS", "accelerate", Vector2(-108, -112), Vector2(88, 82), false)
	_add_hold_button(root, "BOOST", "boost", Vector2(-108, -210), Vector2(88, 76), false)

func _add_hold_button(parent: Control, caption: String, action: String, offset: Vector2, dimensions: Vector2, left_side: bool) -> void:
	var button := TouchActionButton.new()
	button.text = caption
	button.action_name = action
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
	parent.add_child(button)

class TouchActionButton extends Button:
	var action_name := ""
	var is_held := false
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			_set_held(event.pressed)
		elif event is InputEventScreenDrag:
			_set_held(true)
	func _pressed() -> void:
		_set_held(true)
	func _button_up() -> void:
		_set_held(false)
	func _set_held(value: bool) -> void:
		if action_name.is_empty() or is_held == value:
			return
		is_held = value
		if value:
			Input.action_press(action_name)
		else:
			Input.action_release(action_name)
	func _exit_tree() -> void:
		if is_held:
			Input.action_release(action_name)
