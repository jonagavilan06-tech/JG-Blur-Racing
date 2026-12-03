extends Node
class_name PhoneControllerServer
## Local Wi-Fi phone controllers with separate client identities and player slots.

signal phone_slots_changed(assignments: Array[Dictionary])
signal phone_input_received(client_id: String, player_number: int, states: Dictionary)

const PORT := 8765
const ACTIONS := ["accelerate", "brake", "steer_left", "steer_right", "boost", "use_powerup", "pause_game", "change_camera"]
const PHONE_TIMEOUT_MS := 4000
const CLIENT_TIMEOUT_MS := 5000
const MAX_CONNECTIONS := 12
const MAX_REQUEST_BYTES := 8192
const MAX_BODY_BYTES := 2048
const PHONE_PLAYER_NUMBERS := [1, 2, 3, 4]

var server := TCPServer.new()
var clients: Array[Dictionary] = []
var phone_clients: Dictionary = {}
var reserved_players: Array[int] = []
var session_token := ""
var local_url := ""
var active := false

func set_reserved_players(player_numbers: Array) -> void:
	var next_reserved: Array[int] = []
	for value in player_numbers:
		if typeof(value) != TYPE_INT:
			continue
		var number := int(value)
		if number >= 1 and number <= 4 and not next_reserved.has(number):
			next_reserved.append(number)
	reserved_players = next_reserved
	_reassign_phone_slots()

func start_server() -> String:
	if active:
		return local_url
	var error := server.listen(PORT, "0.0.0.0")
	if error != OK:
		return "No se pudo abrir el puerto %d (error %d)" % [PORT, error]
	session_token = str(randi_range(10000000, 99999999))
	var address := _get_lan_address()
	if address.is_empty():
		server.stop()
		return "No se encontró una dirección Wi-Fi local"
	local_url = "http://%s:%d/%s" % [address, PORT, session_token]
	active = true
	return local_url

func stop_server() -> void:
	for client_id in phone_clients.keys():
		var data: Dictionary = phone_clients[client_id]
		var player_number := int(data.get("player", -1))
		if player_number >= 1 and player_number <= 4:
			phone_input_received.emit(str(client_id), player_number, neutral_controller_states())
	for client in clients:
		var peer: StreamPeerTCP = client.get("peer")
		if is_instance_valid(peer):
			peer.disconnect_from_host()
	clients.clear()
	server.stop()
	active = false
	local_url = ""
	session_token = ""
	phone_clients.clear()
	phone_slots_changed.emit(get_player_assignments())

func _exit_tree() -> void:
	stop_server()

func _process(_delta: float) -> void:
	if not active:
		return
	while server.is_connection_available():
		var peer := server.take_connection()
		if peer:
			peer.set_no_delay(true)
			if clients.size() >= MAX_CONNECTIONS:
				_respond(peer, 503, "Service Unavailable", "Servidor ocupado; intenta de nuevo")
				continue
			clients.append({"peer": peer, "buffer": PackedByteArray(), "created_ms": Time.get_ticks_msec()})
	for index in range(clients.size() - 1, -1, -1):
		var client: Dictionary = clients[index]
		var peer: StreamPeerTCP = client["peer"]
		if Time.get_ticks_msec() - int(client.get("created_ms", Time.get_ticks_msec())) > CLIENT_TIMEOUT_MS:
			peer.disconnect_from_host()
			clients.remove_at(index)
			continue
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			clients.remove_at(index)
			continue
		var available := peer.get_available_bytes()
		if available > 0:
			var packet := peer.get_data(available)
			if packet[0] == OK:
				var buffer: PackedByteArray = client["buffer"]
				buffer.append_array(packet[1])
				client["buffer"] = buffer
				clients[index] = client
				if buffer.size() > MAX_REQUEST_BYTES:
					_respond(peer, 413, "Payload Too Large", "Solicitud demasiado grande")
					clients.remove_at(index)
					continue
		var request_buffer: PackedByteArray = client["buffer"]
		var request_text: String = request_buffer.get_string_from_utf8()
		var header_end := request_text.find("\r\n\r\n")
		if header_end < 0:
			continue
		var headers_text := request_text.substr(0, header_end)
		var header_lines := headers_text.split("\r\n")
		if header_lines.is_empty():
			_respond(peer, 400, "Bad Request", "Solicitud no válida")
			clients.remove_at(index)
			continue
		var request_info := parse_request_line(str(header_lines[0]))
		if not bool(request_info.get("ok", false)):
			_respond(peer, 400, "Bad Request", "Línea de solicitud no válida")
			clients.remove_at(index)
			continue
		var method := str(request_info["method"])
		var path := str(request_info["path"])
		if header_end > 4096:
			_respond(peer, 431, "Request Header Fields Too Large", "Cabeceras demasiado grandes")
			clients.remove_at(index)
			continue
		var header_validation := validate_http_headers(PackedStringArray(header_lines))
		if not bool(header_validation.get("ok", false)):
			_respond(peer, 400, "Bad Request", "Campos HTTP no válidos")
			clients.remove_at(index)
			continue
		var content_info := parse_content_length(PackedStringArray(header_lines))
		if not bool(content_info.get("ok", false)):
			var status := 413 if str(content_info.get("reason", "")) == "too_large" else 400
			var reason := "Payload Too Large" if status == 413 else "Bad Request"
			var message := "Contenido demasiado grande" if status == 413 else "Cabeceras HTTP no válidas"
			_respond(peer, status, reason, message)
			clients.remove_at(index)
			continue
		var content_length := int(content_info.get("length", 0))
		var body_start := header_end + 4
		var body := request_text.substr(body_start)
		var body_size := body.to_utf8_buffer().size()
		if body_size < content_length:
			continue
		if body_size != content_length:
			_respond(peer, 400, "Bad Request", "Longitud del contenido no válida")
			clients.remove_at(index)
			continue
		_handle_request(peer, method, path, body)
		clients.remove_at(index)
	_expire_phone_clients()

static func parse_request_line(line: String) -> Dictionary:
	var parts := line.split(" ", true)
	if parts.size() != 3 or parts[0].is_empty() or parts[1].is_empty():
		return {"ok": false, "reason": "invalid_parts"}
	if parts[2] != "HTTP/1.0" and parts[2] != "HTTP/1.1":
		return {"ok": false, "reason": "invalid_version"}
	var method := str(parts[0])
	for character in method:
		var code := character.unicode_at(0)
		var valid_character := (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or character in ["-", "_", "."]
		if not valid_character:
			return {"ok": false, "reason": "invalid_method"}
	var path := str(parts[1])
	if not path.begins_with("/") or path.contains("#") or path.contains("\\"):
		return {"ok": false, "reason": "invalid_path"}
	for character in path:
		var code := character.unicode_at(0)
		if code < 33 or code == 127:
			return {"ok": false, "reason": "invalid_path"}
	return {"ok": true, "method": method, "path": path, "version": str(parts[2])}

static func is_valid_client_id(client_id: String) -> bool:
	if client_id.is_empty() or client_id.length() > 64:
		return false
	for index in range(client_id.length()):
		var codepoint := client_id.unicode_at(index)
		var is_digit := codepoint >= 48 and codepoint <= 57
		var is_upper := codepoint >= 65 and codepoint <= 90
		var is_lower := codepoint >= 97 and codepoint <= 122
		if not (is_digit or is_upper or is_lower or codepoint == 45 or codepoint == 95):
			return false
	return true

static func is_valid_client_key(client_key: String) -> bool:
	if client_key.length() != 12:
		return false
	for index in range(client_key.length()):
		var codepoint := client_key.unicode_at(index)
		if codepoint < 48 or codepoint > 57:
			return false
	return true

static func neutral_controller_states() -> Dictionary:
	var states: Dictionary = {}
	for action in ACTIONS:
		states[action] = false
	return states

static func parse_controller_states(payload: Dictionary) -> Dictionary:
	var states: Dictionary = {}
	for action in ACTIONS:
		if not payload.has(action):
			return {"ok": false, "reason": "missing_action", "action": action}
		var value: Variant = payload[action]
		if typeof(value) != TYPE_BOOL:
			return {"ok": false, "reason": "invalid_action_type", "action": action}
		states[action] = value
	return {"ok": true, "states": states}

static func validate_controller_payload(payload: Dictionary) -> Dictionary:
	if not payload.has("client_id") or typeof(payload["client_id"]) != TYPE_STRING:
		return {"ok": false, "reason": "invalid_client_id"}
	if payload.has("client_key") and typeof(payload["client_key"]) != TYPE_STRING:
		return {"ok": false, "reason": "invalid_client_key"}
	var allowed_keys := ACTIONS + ["client_id", "client_key"]
	for key in payload.keys():
		if typeof(key) != TYPE_STRING or not allowed_keys.has(str(key)):
			return {"ok": false, "reason": "unknown_field"}
	var input_result := parse_controller_states(payload)
	if not bool(input_result.get("ok", false)):
		return input_result
	return {"ok": true, "client_id": str(payload["client_id"]), "client_key": str(payload.get("client_key", "")), "states": input_result["states"]}

static func validate_http_headers(headers: PackedStringArray) -> Dictionary:
	var seen_names: Array[String] = []
	for index in range(1, headers.size()):
		var line := str(headers[index])
		if line.is_empty() or line.begins_with(" ") or line.begins_with("\t"):
			return {"ok": false, "reason": "invalid_header_line"}
		var separator := line.find(":")
		if separator <= 0:
			return {"ok": false, "reason": "invalid_header_name"}
		var name := line.substr(0, separator)
		for character in name:
			var code := character.unicode_at(0)
			var valid_character := (code >= 65 and code <= 90) or (code >= 97 and code <= 122) or (code >= 48 and code <= 57) or character in ["!", "#", "$", "%", "&", "'", "*", "+", "-", ".", "^", "_", "`", "|", "~"]
			if not valid_character:
				return {"ok": false, "reason": "invalid_header_name"}
		var normalized_name := name.to_lower()
		if seen_names.has(normalized_name):
			return {"ok": false, "reason": "duplicate_header"}
		seen_names.append(normalized_name)
		var value := line.substr(separator + 1)
		for character in value:
			var code := character.unicode_at(0)
			if (code < 32 and code != 9) or code == 127:
				return {"ok": false, "reason": "invalid_header_value"}
	return {"ok": true}

static func parse_content_length(headers: PackedStringArray) -> Dictionary:
	var content_length := -1
	for header in headers:
		var normalized := str(header).strip_edges().to_lower()
		if normalized.begins_with("transfer-encoding:"):
			return {"ok": false, "reason": "unsupported_transfer_encoding"}
		if not normalized.begins_with("content-length:"):
			continue
		if content_length >= 0:
			return {"ok": false, "reason": "duplicate_content_length"}
		var raw_value := normalized.get_slice(":", 1).strip_edges()
		if raw_value.is_empty() or not raw_value.is_valid_int():
			return {"ok": false, "reason": "invalid_content_length"}
		content_length = int(raw_value)
		if content_length < 0:
			return {"ok": false, "reason": "invalid_content_length"}
	if content_length < 0:
		content_length = 0
	if content_length > MAX_BODY_BYTES:
		return {"ok": false, "reason": "too_large"}
	return {"ok": true, "length": content_length}

func _handle_request(peer: StreamPeerTCP, method: String, path: String, body: String) -> void:
	var expected_path := "/" + session_token
	if method == "GET" and path == expected_path:
		_respond(peer, 200, "OK", _controller_page(), "text/html; charset=utf-8")
		return
	if path != expected_path + "/input":
		_respond(peer, 404, "Not Found", "Sesión no encontrada")
		return
	if method != "POST":
		_respond(peer, 405, "Method Not Allowed", "Método no permitido")
		return
	var parsed: Variant = JSON.parse_string(body)
	if typeof(parsed) != TYPE_DICTIONARY:
		_respond(peer, 400, "Bad Request", "Datos no válidos")
		return
	var payload_validation := validate_controller_payload(parsed)
	if not bool(payload_validation.get("ok", false)):
		_respond(peer, 400, "Bad Request", "Datos de mando no válidos")
		return
	var client_id := str(payload_validation["client_id"]).strip_edges()
	if not is_valid_client_id(client_id):
		_respond(peer, 400, "Bad Request", "Identificador de teléfono no válido")
		return
	var states: Dictionary = payload_validation["states"]
	var client_data: Dictionary = phone_clients.get(client_id, {})
	var player_number := int(client_data.get("player", -1))
	var now := Time.get_ticks_msec()
	var is_new_phone := _is_new_phone_session(client_data)
	if is_new_phone:
		player_number = _allocate_phone_slot()
		if player_number < 0:
			_respond(peer, 429, "Too Many Requests", "No quedan plazas libres para teléfonos")
			return
		client_data = {"player": player_number, "last_seen_ms": now, "client_key": str(randi_range(100000000000, 999999999999))}
	else:
		var supplied_key := str(payload_validation.get("client_key", ""))
		if not is_valid_client_key(supplied_key) or supplied_key != str(client_data.get("client_key", "")):
			_respond(peer, 403, "Forbidden", "Clave de sesión no válida")
			return
		client_data["last_seen_ms"] = now
	phone_clients[client_id] = client_data
	if is_new_phone:
		phone_slots_changed.emit(get_player_assignments())
	phone_input_received.emit(client_id, player_number, states)
	_respond(peer, 200, "OK", JSON.stringify({"connected": true, "player": player_number, "client_key": str(client_data.get("client_key", ""))}), "application/json")

func _is_new_phone_session(client_data: Dictionary) -> bool:
	return client_data.is_empty() or not client_data.has("player") or not client_data.has("client_key") or int(client_data.get("player", -1)) < 1

func _allocate_phone_slot() -> int:
	var occupied: Array[int] = []
	for client_id in phone_clients.keys():
		var data: Dictionary = phone_clients[client_id]
		occupied.append(int(data.get("player", -1)))
	return _find_free_phone_slot(occupied)

func _find_free_phone_slot(occupied: Array[int]) -> int:
	for player_number in PHONE_PLAYER_NUMBERS:
		if not reserved_players.has(player_number) and not occupied.has(player_number):
			return player_number
	return -1

func _reassign_phone_slots() -> void:
	var occupied: Array[int] = []
	var client_ids: Array = phone_clients.keys()
	client_ids.sort()
	for client_id in client_ids:
		var data: Dictionary = phone_clients[client_id]
		var player_number := _find_free_phone_slot(occupied)
		if player_number < 0:
			var removed_player := int(data.get("player", -1))
			if removed_player >= 1 and removed_player <= 4:
				phone_input_received.emit(str(client_id), removed_player, neutral_controller_states())
			phone_clients.erase(client_id)
			continue
		var previous_player := int(data.get("player", -1))
		if previous_player >= 1 and previous_player <= 4 and previous_player != player_number:
			phone_input_received.emit(str(client_id), previous_player, neutral_controller_states())
		data["player"] = player_number
		phone_clients[client_id] = data
		occupied.append(player_number)
	phone_slots_changed.emit(get_player_assignments())

static func is_phone_session_expired(last_seen_value: Variant, now_ms: int, timeout_ms: int) -> bool:
	if typeof(last_seen_value) != TYPE_INT or now_ms < 0 or timeout_ms <= 0:
		return true
	var last_seen := int(last_seen_value)
	if last_seen < 0 or last_seen > now_ms:
		return true
	return now_ms - last_seen > timeout_ms

func _expire_phone_clients() -> void:
	var now := Time.get_ticks_msec()
	var changed := false
	for client_id in phone_clients.keys():
		var data: Dictionary = phone_clients[client_id]
		if is_phone_session_expired(data.get("last_seen_ms", null), now, PHONE_TIMEOUT_MS):
			var player_number := int(data.get("player", -1))
			if player_number >= 1 and player_number <= 4:
				phone_input_received.emit(str(client_id), player_number, neutral_controller_states())
			phone_clients.erase(client_id)
			changed = true
	if changed:
		phone_slots_changed.emit(get_player_assignments())

func get_player_assignments() -> Array[Dictionary]:
	var assignments: Array[Dictionary] = []
	for client_id in phone_clients.keys():
		var data: Dictionary = phone_clients[client_id]
		assignments.append({"client_id": str(client_id), "player": int(data.get("player", -1))})
	assignments.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["player"]) < int(b["player"])
	)
	return assignments

func _respond(peer: StreamPeerTCP, status: int, reason: String, body: String, content_type: String = "text/plain; charset=utf-8") -> void:
	var body_bytes := body.to_utf8_buffer()
	var header := "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\nContent-Security-Policy: default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'none'\r\nConnection: close\r\n\r\n" % [status, reason, content_type, body_bytes.size()]
	peer.put_data(header.to_utf8_buffer())
	peer.put_data(body_bytes)
	peer.poll()
	peer.disconnect_from_host()

func _get_lan_address() -> String:
	for address in IP.get_local_addresses():
		if address.contains(":") or address == "127.0.0.1":
			continue
		if address.begins_with("192.168.") or address.begins_with("10.") or _is_private_172(address):
			return address
	return ""

func _is_private_172(address: String) -> bool:
	if not address.begins_with("172."):
		return false
	var parts := address.split(".")
	if parts.size() < 2:
		return false
	var second := int(parts[1])
	return second >= 16 and second <= 31

func _controller_page() -> String:
	return """<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1,user-scalable=no"><meta name="theme-color" content="#101827"><title>JG Blur Racing Controller</title>
<style>
*{box-sizing:border-box;touch-action:none}body{margin:0;background:radial-gradient(circle at top,#263b59,#101827 65%);color:#fff;font-family:Arial,sans-serif;min-height:100vh;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:18px;user-select:none}.top{text-align:center;margin-bottom:18px}.top b{letter-spacing:2px;color:#59dcff}.top small{display:block;color:#b8c6d8;margin-top:6px}.pad{width:min(100%,650px);display:grid;grid-template-columns:1fr 1fr;gap:14px}.group{display:grid;gap:12px}.steer{grid-template-columns:1fr 1fr}.btn{border:1px solid #ffffff35;border-radius:20px;background:#ffffff18;color:white;font-weight:800;font-size:clamp(18px,4vw,26px);min-height:82px;box-shadow:0 8px 24px #0005;backdrop-filter:blur(8px)}.btn.active,.btn:active{background:#168bbd;border-color:#75e3ff;transform:scale(.97)}.small{font-size:16px;min-height:66px}.status{margin-top:16px;color:#b9d4e8;font-size:13px}
</style></head><body><div class="top"><b>JG BLUR RACING</b><small>MANDO MÓVIL · Cada teléfono ocupa su propia plaza</small></div>
<div class="pad"><div class="group steer"><button class="btn" data-a="steer_left">◀</button><button class="btn" data-a="steer_right">▶</button><button class="btn small" data-a="brake">FRENO</button><button class="btn small" data-a="accelerate">ACELERAR</button></div><div class="group"><button class="btn" data-a="boost">BOOST</button><button class="btn" data-a="use_powerup">PODER</button><button class="btn small" data-a="change_camera">CÁMARA</button><button class="btn small" data-a="pause_game">PAUSA</button><div class="status" id="status">Conectando con la TV…</div></div></div>
<script>
const state={accelerate:false,brake:false,steer_left:false,steer_right:false,boost:false,use_powerup:false,pause_game:false,change_camera:false};
let clientId='';try{clientId=sessionStorage.getItem('jgbr-client-id')||'';if(!clientId){clientId='phone-'+Math.random().toString(36).slice(2)+Date.now().toString(36);sessionStorage.setItem('jgbr-client-id',clientId)}}catch(e){clientId='phone-'+Math.random().toString(36).slice(2)+Date.now().toString(36)}
let busy=false;let clientKey='';try{clientKey=sessionStorage.getItem('jgbr-client-key')||''}catch(e){}
function send(){if(busy)return;busy=true;const payload=Object.assign({client_id:clientId,client_key:clientKey},state);fetch(location.pathname+'/input',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload),cache:'no-store'}).then(r=>{if(!r.ok)throw new Error('HTTP '+r.status);return r.json()}).then(data=>{clientKey=data.client_key||clientKey;try{sessionStorage.setItem('jgbr-client-key',clientKey)}catch(e){}document.getElementById('status').textContent='Conectado · J'+data.player}).catch(()=>{document.getElementById('status').textContent='Sin plaza o conexión · revisa la TV'}).finally(()=>busy=false)}
document.querySelectorAll('[data-a]').forEach(b=>{const a=b.dataset.a;const down=e=>{e.preventDefault();state[a]=true;b.classList.add('active');send()};const up=e=>{e.preventDefault();state[a]=false;b.classList.remove('active');send()};b.addEventListener('pointerdown',down);['pointerup','pointercancel','pointerleave'].forEach(ev=>b.addEventListener(ev,up))});
function releaseAll(){let changed=false;for(const k in state){if(state[k])changed=true;state[k]=false}document.querySelectorAll('[data-a]').forEach(b=>b.classList.remove('active'));if(changed)send()}
document.addEventListener('visibilitychange',()=>{if(document.hidden)releaseAll()});window.addEventListener('blur',releaseAll);
setInterval(send,120);window.addEventListener('pagehide',releaseAll);
</script></body></html>"""
