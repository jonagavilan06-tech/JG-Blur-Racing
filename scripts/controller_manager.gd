extends Node
class_name ControllerManager
## Detects and assigns up to four physical gamepads to stable player slots.

signal assignments_changed(slots: Array[Dictionary])

const MAX_PLAYERS := 4

var slots: Array[Dictionary] = []

func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	refresh_devices()

func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)

func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	refresh_devices()

func refresh_devices() -> void:
	var devices := Input.get_connected_joypads()
	devices.sort()
	var next_slots: Array[Dictionary] = []
	for index in range(mini(devices.size(), MAX_PLAYERS)):
		var device_id: int = devices[index]
		next_slots.append({
			"player": index + 1,
			"device_id": device_id,
			"device_name": Input.get_joy_name(device_id)
		})
	if next_slots != slots:
		slots = next_slots
		assignments_changed.emit(slots)

func get_status_text() -> String:
	if slots.is_empty():
		return "MANDOS: ninguno conectado · conecta un mando Bluetooth/USB"
	var lines: PackedStringArray = ["MANDOS DETECTADOS: %d/%d" % [slots.size(), MAX_PLAYERS]]
	for slot in slots:
		lines.append("J%d · %s" % [int(slot["player"]), str(slot["device_name"])])
	var total_devices := Input.get_connected_joypads().size()
	if total_devices > MAX_PLAYERS:
		lines.append("+%d mando(s) sin asignar" % (total_devices - MAX_PLAYERS))
	return "\n".join(lines)

func get_assigned_device(player_number: int) -> int:
	for slot in slots:
		if int(slot["player"]) == player_number:
			return int(slot["device_id"])
	return -1
