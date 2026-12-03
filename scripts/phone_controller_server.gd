extends Node
class_name PhoneControllerServer
## Lightweight HTTP controller hosted by the game on the local Wi-Fi network.
## A phone browser opens the session URL and sends held-button states.

const PORT := 8765
const ACTIONS := ["accelerate", "brake", "steer_left", "steer_right", "boost", "use_powerup", "pause_game", "change_camera"]
const INPUT_TIMEOUT_MS := 1600
const CLIENT_TIMEOUT_MS := 5000
const MAX_REQUEST_BYTES := 8192
const MAX_BODY_BYTES := 2048

var server := TCPServer.new()
var clients: Array[Dictionary] = []
var session_token := ""
var local_url := ""
var active := false
var last_input_ms := 0
var current_states: Dictionary = {}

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
	last_input_ms = Time.get_ticks_msec()
	for action in ACTIONS:
		current_states[action] = false
	return local_url

func stop_server() -> void:
	for action in ACTIONS:
		Input.action_release(action)
	for client in clients:
		var peer: StreamPeerTCP = client.get("peer")
		if is_instance_valid(peer):
			peer.disconnect_from_host()
	clients.clear()
	server.stop()
	active = false
	local_url = ""
	session_token = ""

func _exit_tree() -> void:
	stop_server()

func _process(_delta: float) -> void:
	if not active:
		return
	while server.is_connection_available():
		var peer := server.take_connection()
		if peer:
			peer.set_no_delay(true)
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
		var request_parts := header_lines[0].split(" ")
		if request_parts.size() < 2:
			_respond(peer, 400, "Bad Request", "Solicitud no válida")
			clients.remove_at(index)
			continue
		var method: String = request_parts[0]
		var path: String = request_parts[1]
		if header_end > 4096:
			_respond(peer, 431, "Request Header Fields Too Large", "Cabeceras demasiado grandes")
			clients.remove_at(index)
			continue
		var content_length := 0
		for header in header_lines:
			var lower_header: String = header.to_lower()
			if lower_header.begins_with("content-length:"):
				content_length = int(header.get_slice(":", 1).strip_edges())
		if content_length < 0 or content_length > MAX_BODY_BYTES:
			_respond(peer, 413, "Payload Too Large", "Contenido demasiado grande")
			clients.remove_at(index)
			continue
		var body_start := header_end + 4
		var body := request_text.substr(body_start)
		if body.to_utf8_buffer().size() < content_length:
			continue
		_handle_request(peer, method, path, body)
		clients.remove_at(index)
	if Time.get_ticks_msec() - last_input_ms > INPUT_TIMEOUT_MS:
		_release_all_actions()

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
	for action in ACTIONS:
		var pressed := bool(parsed.get(action, false))
		if pressed != bool(current_states.get(action, false)):
			if pressed:
				Input.action_press(action)
			else:
				Input.action_release(action)
			current_states[action] = pressed
	last_input_ms = Time.get_ticks_msec()
	_respond(peer, 200, "OK", "{\"connected\":true}", "application/json")

func _release_all_actions() -> void:
	for action in ACTIONS:
		if bool(current_states.get(action, false)):
			Input.action_release(action)
		current_states[action] = false

func _respond(peer: StreamPeerTCP, status: int, reason: String, body: String, content_type: String = "text/plain; charset=utf-8") -> void:
	var body_bytes := body.to_utf8_buffer()
	var header := "HTTP/1.1 %d %s\r\nContent-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n" % [status, reason, content_type, body_bytes.size()]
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
</style></head><body><div class="top"><b>JG BLUR RACING</b><small>MANDO MÓVIL · Mantén pulsados los controles</small></div>
<div class="pad"><div class="group steer"><button class="btn" data-a="steer_left">◀</button><button class="btn" data-a="steer_right">▶</button><button class="btn small" data-a="brake">FRENO</button><button class="btn small" data-a="accelerate">ACELERAR</button></div><div class="group"><button class="btn" data-a="boost">BOOST</button><button class="btn" data-a="use_powerup">PODER</button><button class="btn small" data-a="change_camera">CÁMARA</button><button class="btn small" data-a="pause_game">PAUSA</button><div class="status" id="status">Conectando con la TV…</div></div></div>
<script>
const state={accelerate:false,brake:false,steer_left:false,steer_right:false,boost:false,use_powerup:false,pause_game:false,change_camera:false};let busy=false;
function send(){if(busy)return;busy=true;fetch(location.pathname+'/input',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(state),cache:'no-store'}).then(r=>{document.getElementById('status').textContent=r.ok?'Conectado a la TV':'Reconectando…'}).catch(()=>{document.getElementById('status').textContent='Sin conexión · revisa el Wi-Fi'}).finally(()=>busy=false)}
document.querySelectorAll('[data-a]').forEach(b=>{const a=b.dataset.a;const down=e=>{e.preventDefault();state[a]=true;b.classList.add('active');send()};const up=e=>{e.preventDefault();state[a]=false;b.classList.remove('active');send()};b.addEventListener('pointerdown',down);['pointerup','pointercancel','pointerleave'].forEach(ev=>b.addEventListener(ev,up))});
setInterval(send,120);window.addEventListener('pagehide',()=>{for(const k in state)state[k]=false;send()});
</script></body></html>"""
