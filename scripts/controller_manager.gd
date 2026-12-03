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
	var device_names: Dictionary = {}
	for device_id in devices:
		device_names[int(device_id)] = Input.get_joy_name(int(device_id))
	var next_slots := reconcile_slots(slots, devices, device_names)
	if next_slots != slots:
		slots = next_slots
		assignments_changed.emit(slots)

static func sanitize_player_number(value: Variant) -> int:
	if typeof(value) != TYPE_INT:
		return -1
	var player_number := int(value)
	return player_number if player_number >= 1 and player_number <= MAX_PLAYERS else -1

static func sanitize_device_id(value: Variant) -> int:
	if typeof(value) != TYPE_INT:
		return -1
	return int(value) if int(value) >= 0 else -1

static func sanitize_connected_devices(connected_devices: Array) -> Array[int]:
	var safe_devices: Array[int] = []
	for value in connected_devices:
		var device_id := sanitize_device_id(value)
		if device_id >= 0 and not safe_devices.has(device_id):
			safe_devices.append(device_id)
	return safe_devices

static func reconcile_slots(current_slots: Array, connected_devices: Array, device_names: Dictionary) -> Array[Dictionary]:
	var safe_devices := sanitize_connected_devices(connected_devices)
	var next_slots: Array[Dictionary] = []
	var occupied_players: Array[int] = []
	var retained_devices: Array[int] = []
	for current in current_slots:
		if not current is Dictionary:
			continue
		var device_id := sanitize_device_id(current.get("device_id", -1))
		var player_number := sanitize_player_number(current.get("player", -1))
		if not safe_devices.has(device_id) or player_number < 1 or player_number > MAX_PLAYERS:
			continue
		if retained_devices.has(device_id) or occupied_players.has(player_number):
			continue
		next_slots.append({
			"player": player_number,
			"device_id": device_id,
			"device_name": sanitize_device_name(device_names.get(device_id, current.get("device_name", "Mando")))
		})
		retained_devices.append(device_id)
		occupied_players.append(player_number)
	for device_value in safe_devices:
		var device_id := sanitize_device_id(device_value)
		if device_id < 0:
			continue
		if retained_devices.has(device_id) or next_slots.size() >= MAX_PLAYERS:
			continue
		var free_player := -1
		for candidate in range(1, MAX_PLAYERS + 1):
			if not occupied_players.has(candidate):
				free_player = candidate
				break
		if free_player < 0:
			break
		next_slots.append({
			"player": free_player,
			"device_id": device_id,
			"device_name": sanitize_device_name(device_names.get(device_id, "Mando"))
		})
		retained_devices.append(device_id)
		occupied_players.append(free_player)
	next_slots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["player"]) < int(b["player"])
	)
	return next_slots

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

static func sanitize_device_name(value: Variant) -> String:
	var raw_name := str(value).strip_edges()
	var safe_name := ""
	for index in range(raw_name.length()):
		var codepoint := raw_name.unicode_at(index)
		if codepoint < 32 or codepoint == 127:
			continue
		safe_name += String.chr(codepoint)
		if safe_name.length() >= 32:
			break
	safe_name = safe_name.strip_edges()
	return safe_name if not safe_name.is_empty() else "Mando"
