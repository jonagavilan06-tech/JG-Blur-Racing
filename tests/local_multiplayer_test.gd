extends SceneTree

const PhoneControllerServer = preload("res://scripts/phone_controller_server.gd")
const ArcadeCar = preload("res://scripts/arcade_car.gd")
const PowerupPickup = preload("res://scripts/powerup_pickup.gd")
const CareerProgression = preload("res://scripts/career_progression.gd")
const VehicleCatalog = preload("res://scripts/vehicle_catalog.gd")
const VehicleCustomization = preload("res://scripts/vehicle_customization.gd")
const TrackCatalog = preload("res://scripts/track_catalog.gd")
const TrackHazard = preload("res://scripts/track_hazard.gd")
const TrackBuilder = preload("res://scripts/track_builder.gd")
const TouchControls = preload("res://scripts/touch_controls.gd")
const GraphicsSettings = preload("res://scripts/graphics_settings.gd")
const CareerEventCatalog = preload("res://scripts/career_event_catalog.gd")
const CareerShopCatalog = preload("res://scripts/career_shop_catalog.gd")
const ControllerManager = preload("res://scripts/controller_manager.gd")
const Garage = preload("res://scripts/garage.gd")
const GameManager = preload("res://scripts/game_manager.gd")
const SplitScreenCamera = preload("res://scripts/split_screen_camera.gd")

var test_failed := false

func _initialize() -> void:
	call_deferred("_run_all_tests")

func _run_all_tests() -> void:
	_test_phone_slot_allocation()
	_test_phone_session_identity()
	_test_phone_disconnect_safety()
	_test_http_request_line_validation()
	_test_http_header_validation()
	_test_http_content_length_validation()
	_test_phone_input_type_validation()
	_test_phone_payload_schema_validation()
	_test_career_save_data_validation()
	_test_career_event_win_limits()
	_test_controller_slot_stability()
	_test_controller_identifier_validation()
	_test_vehicle_customization_sanitization()
	_test_hazard_retrigger_limits()
	_test_career_counter_sanitization()
	_test_game_configuration_sanitization()
	_test_garage_saved_index_validation()
	_test_career_result_validation()
	_test_career_progression()
	_test_career_events_and_economy()
	_test_career_shop_catalog()
	_test_vehicle_performance_profiles()
	await _test_vehicle_visual_meshes()
	await _test_garage_responsive_layout()
	await _test_graphics_panel_responsive()
	_test_track_catalog()
	await _test_track_surface_visuals()
	_test_track_hazard_effects()
	_test_surface_hazard_profiles()
	_test_mobile_touch_controls()
	await _test_powerup_visual_container()
	_test_android_graphics_defaults()
	_test_virtual_car_input()
	_test_ai_driving_profiles()
	_test_driving_input_sanitization()
	_test_weather_physics_profiles()
	_test_ai_recovery_profiles()
	_test_weather_grip_profiles()
	_test_phone_session_expiry_validation()
	_test_phone_controller_page_focus_safety()
	_test_drift_and_collision_physics()
	_test_powerup_and_effect_validation()
	_test_race_time_formatting()
	_test_race_progress_ranking()
	_test_multiplayer_finish_gate()
	_test_reverse_steering()
	_test_track_hazard_lane_layout()
	_test_track_hazard_invalid_coordinates()
	_test_powerup_pickup_lane_layout()
	_test_player_race_progress()
	_test_best_lap_records()
	_test_split_camera_mapping()
	_test_split_camera_frame_rate_smoothing()
	_test_split_camera_speed_framing()
	_test_split_screen_render_scaling()
	if test_failed:
		quit(1)
		return
	print("JG Blur Racing automated logic tests: PASS")
	quit(0)

func _test_phone_slot_allocation() -> void:
	var server := PhoneControllerServer.new()
	server.set_reserved_players([1, "2", 2.5, 4])
	if server.reserved_players != [1, 4]:
		_fail("Phone server accepted malformed reserved player numbers")
		server.free()
		return
	var released_slots: Array[int] = []
	server.phone_input_received.connect(func(_client_id: String, player_number: int, states: Dictionary) -> void:
		if states == PhoneControllerServer.neutral_controller_states():
			released_slots.append(player_number)
	)
	server.phone_clients = {
		"phone-a": {"player": 1, "last_seen_ms": 100, "client_key": "test-key"},
		"phone-b": {"player": 2, "last_seen_ms": 100, "client_key": "test-key"},
		"phone-c": {"player": 3, "last_seen_ms": 100, "client_key": "test-key"}
	}
	server.set_reserved_players([1, 2])
	if not released_slots.has(1) or not released_slots.has(2) or not released_slots.has(3):
		_fail("Reassigning mobile players did not neutralize their previous vehicle inputs")
		server.free()
		return
	var assignments := server.get_player_assignments()
	if assignments.size() != 2:
		_fail("Phone allocation did not respect two reserved physical player slots")
		return
	if int(assignments[0]["player"]) != 3 or int(assignments[1]["player"]) != 4:
		_fail("Phone sessions were not moved into free J3/J4 slots")
		return
	server.set_reserved_players([])
	assignments = server.get_player_assignments()
	if not released_slots.has(4):
		_fail("Moving a phone from J4 did not release the old player input")
		server.free()
		return
	if assignments.size() != 2 or int(assignments[0]["player"]) != 1 or int(assignments[1]["player"]) != 2:
		_fail("Phone slots did not compact to J1/J2 after physical controllers disconnected")
		return
	server.phone_clients["phone-c"] = {"player": 3, "last_seen_ms": 100, "client_key": "test-key"}
	server.phone_clients["phone-d"] = {"player": 4, "last_seen_ms": 100, "client_key": "test-key"}
	server.set_reserved_players([])
	assignments = server.get_player_assignments()
	if assignments.size() != 4:
		_fail("Four independent phone sessions were not retained")
		return
	server.set_reserved_players([1, 2, 3, 4])
	if not server.get_player_assignments().is_empty():
		_fail("Phone sessions were not removed when all four physical slots were reserved")
		return
	server.stop_server()
	server.free()

func _test_phone_session_identity() -> void:
	var server := PhoneControllerServer.new()
	if server._is_new_phone_session({"player": 1, "last_seen_ms": 100, "client_key": "test-key"}):
		_fail("An existing phone assigned to J1 was incorrectly treated as a new session")
		return
	if server._is_new_phone_session({"player": 4, "last_seen_ms": 100, "client_key": "test-key"}):
		_fail("An existing phone assigned to J4 was incorrectly treated as a new session")
		return
	if not server._is_new_phone_session({}):
		_fail("A phone without a session record was not detected as new")
		return
	if not server._is_new_phone_session({"player": -1}):
		_fail("A phone with an invalid player slot was not detected as new")
	if not server._is_new_phone_session({"player": 1, "last_seen_ms": 100}):
		_fail("A phone session without its private client key was accepted")
		return
	server.free()

func _test_phone_disconnect_safety() -> void:
	var neutral := PhoneControllerServer.neutral_controller_states()
	if neutral.size() != PhoneControllerServer.ACTIONS.size():
		_fail("Phone disconnect safety did not release every supported control")
		return
	for action in PhoneControllerServer.ACTIONS:
		if not neutral.has(action) or bool(neutral[action]):
			_fail("Phone disconnect safety left a control active: %s" % action)
			return

func _test_http_request_line_validation() -> void:
	var valid := PhoneControllerServer.parse_request_line("POST /12345678/input HTTP/1.1")
	if not bool(valid.get("ok", false)) or str(valid.get("method", "")) != "POST" or str(valid.get("path", "")) != "/12345678/input":
		_fail("Valid phone controller HTTP request line was rejected")
		return
	for malformed_line in [
		"POST /input",
		"POST  /input HTTP/1.1",
		"POST /input HTTP/2.0",
		"POST input HTTP/1.1",
		"PO ST /input HTTP/1.1",
		"GET /input HTTP/1.1 extra"
	]:
		if bool(PhoneControllerServer.parse_request_line(malformed_line).get("ok", false)):
			_fail("Malformed HTTP request line was accepted: %s" % malformed_line)
			return

func _test_http_header_validation() -> void:
	var valid := PhoneControllerServer.validate_http_headers(PackedStringArray([
		"POST /session/input HTTP/1.1",
		"Host: 192.168.1.2:8765",
		"Content-Type: application/json",
		"Content-Length: 64"
	]))
	if not bool(valid.get("ok", false)):
		_fail("Valid browser HTTP headers were rejected")
		return
	for invalid_headers in [
		PackedStringArray(["POST / HTTP/1.1", " malformed: value"]),
		PackedStringArray(["POST / HTTP/1.1", "MissingColon"]),
		PackedStringArray(["POST / HTTP/1.1", "Bad Header: value"]),
		PackedStringArray(["POST / HTTP/1.1", "Host: local", "host: duplicate"]),
		PackedStringArray(["POST / HTTP/1.1", "X-Test: safe\u0001value"])
	]:
		if bool(PhoneControllerServer.validate_http_headers(invalid_headers).get("ok", false)):
			_fail("Malformed or ambiguous HTTP header fields were accepted")
			return

func _test_http_content_length_validation() -> void:
	var valid := PhoneControllerServer.parse_content_length(PackedStringArray(["POST / HTTP/1.1", "Content-Length: 128"]))
	if not bool(valid.get("ok", false)) or int(valid.get("length", -1)) != 128:
		_fail("Valid HTTP Content-Length was not parsed correctly")
		return
	var absent := PhoneControllerServer.parse_content_length(PackedStringArray(["GET / HTTP/1.1", "Host: local"]))
	if not bool(absent.get("ok", false)) or int(absent.get("length", -1)) != 0:
		_fail("A request without a body did not default to zero length")
		return
	for invalid_headers in [
		PackedStringArray(["Content-Length: 12", "content-length: 12"]),
		PackedStringArray(["Content-Length: -1"]),
		PackedStringArray(["Content-Length: abc"]),
		PackedStringArray(["Transfer-Encoding: chunked"]),
		PackedStringArray(["Content-Length: 2049"])
	]:
		var invalid := PhoneControllerServer.parse_content_length(invalid_headers)
		if bool(invalid.get("ok", false)):
			_fail("Malformed, ambiguous or oversized HTTP body headers were accepted")
			return

func _test_phone_input_type_validation() -> void:
	for client_id in ["phone_01", "abc-XYZ-123", "a"]:
		if not PhoneControllerServer.is_valid_client_id(client_id):
			_fail("A valid phone client identifier was rejected")
			return
	for valid_key in ["100000000000", "999999999999"]:
		if not PhoneControllerServer.is_valid_client_key(valid_key):
			_fail("A valid 12-digit phone session key was rejected")
			return
	for invalid_key in ["", "123", "abcdefghijkl", "12345678901x", "1234567890123"]:
		if PhoneControllerServer.is_valid_client_key(invalid_key):
			_fail("An invalid phone session key was accepted")
			return
	for client_id in ["", "../phone", "phone id", "phone/01", "x".repeat(65), "phone\\\\id"]:
		if PhoneControllerServer.is_valid_client_id(client_id):
			_fail("An unsafe phone client identifier was accepted")
			return
	var complete_payload := {
		"accelerate": true, "brake": false, "steer_left": false, "steer_right": true,
		"boost": true, "use_powerup": false, "pause_game": false, "change_camera": false
	}
	var valid := PhoneControllerServer.parse_controller_states(complete_payload)
	if not bool(valid.get("ok", false)):
		_fail("Complete boolean controller input was rejected")
		return
	var states: Dictionary = valid.get("states", {})
	if not bool(states.get("accelerate", false)) or bool(states.get("brake", true)) or not bool(states.get("steer_right", false)):
		_fail("Controller boolean states were not preserved")
		return
	for invalid_value in ["false", 1, null, {}]:
		var malformed := complete_payload.duplicate()
		malformed["accelerate"] = invalid_value
		if bool(PhoneControllerServer.parse_controller_states(malformed).get("ok", false)):
			_fail("Non-boolean controller input was accepted")
			return
	var incomplete := complete_payload.duplicate()
	incomplete.erase("boost")
	if bool(PhoneControllerServer.parse_controller_states(incomplete).get("ok", false)):
		_fail("Incomplete phone controller payload was accepted")
		return

func _test_phone_payload_schema_validation() -> void:
	var valid_payload := {
		"client_id": "phone-01",
		"client_key": "123456789012",
		"accelerate": true, "brake": false, "steer_left": false, "steer_right": true,
		"boost": false, "use_powerup": false, "pause_game": false, "change_camera": false
	}
	var valid := PhoneControllerServer.validate_controller_payload(valid_payload)
	if not bool(valid.get("ok", false)) or str(valid.get("client_id", "")) != "phone-01":
		_fail("A complete mobile controller payload was rejected")
		return
	var numeric_id := valid_payload.duplicate()
	numeric_id["client_id"] = 123
	if bool(PhoneControllerServer.validate_controller_payload(numeric_id).get("ok", false)):
		_fail("A numeric phone identifier was silently converted to text")
		return
	var numeric_key := valid_payload.duplicate()
	numeric_key["client_key"] = 123456789012
	if bool(PhoneControllerServer.validate_controller_payload(numeric_key).get("ok", false)):
		_fail("A numeric phone session key was silently converted to text")
		return
	var unknown_field := valid_payload.duplicate()
	unknown_field["admin"] = true
	if bool(PhoneControllerServer.validate_controller_payload(unknown_field).get("ok", false)):
		_fail("An unexpected mobile controller payload field was accepted")
		return
	var missing_id := valid_payload.duplicate()
	missing_id.erase("client_id")
	if bool(PhoneControllerServer.validate_controller_payload(missing_id).get("ok", false)):
		_fail("A mobile controller payload without a client ID was accepted")
		return

func _test_career_save_data_validation() -> void:
	var career := CareerProgression.new()
	if CareerProgression.sanitize_event_id(" coast_01 ") != "coast_01" or CareerProgression.sanitize_event_id("../coast") != "" or CareerProgression.sanitize_event_id(" ") != "" or CareerProgression.sanitize_event_id("x".repeat(65)) != "":
		_fail("Career event identifiers were not normalized and restricted safely")
		return
	var valid: Dictionary = career.sanitize_event_wins({"coast": 3, "forest": 0, "metro": -2, "": 8, 7: 2})
	if int(valid.get("coast", 0)) != 3 or int(valid.get("forest", -1)) != 0 or valid.has("metro") or valid.has("") or valid.has("7"):
		_fail("Career event-win save data was not sanitized correctly")
		return
	if not career.sanitize_event_wins("corrupt").is_empty():
		_fail("Invalid career event-win save data was not safely rejected")
	var test_save_path := "user://jg_blur_test_career_validation.cfg"
	var save_config := ConfigFile.new()
	save_config.set_value("career", "races_completed", 3)
	save_config.set_value("career", "victories", 9)
	save_config.set_value("career", "podiums", 8)
	save_config.set_value("career", "best_position", 1000)
	if save_config.save(test_save_path) != OK:
		_fail("Career counter validation test could not write its temporary save")
		return
	career.save_path = test_save_path
	career.load_profile()
	if career.races_completed != 3 or career.victories != 3 or career.podiums != 3 or career.best_position != 64:
		_fail("Career profile loading did not bound race, victory, podium and best-position counters")
		return
	var malformed_save := ConfigFile.new()
	malformed_save.set_value("career", "races_completed", "many")
	malformed_save.set_value("career", "victories", 5)
	malformed_save.set_value("career", "podiums", 4)
	if malformed_save.save(test_save_path) != OK:
		_fail("Career malformed-save test could not replace its temporary file")
		return
	career.load_profile()
	if career.races_completed != 0 or career.victories != 0 or career.podiums != 0:
		_fail("Malformed career race counters were not rejected safely")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save_path))

	var malformed := career.sanitize_event_wins({"float": 2.5, "numeric_string": "4", "huge": 1000000001})
	if not malformed.is_empty():
		_fail("Non-integer or excessive career win counters were accepted")
		return
	var unsafe_keys := career.sanitize_event_wins({"../outside": 5, "bad key": 3, " coast_02 ": 2})
	if unsafe_keys.size() != 1 or int(unsafe_keys.get("coast_02", 0)) != 2:
		_fail("Career event-win keys were not restricted to safe identifiers")
		return
	var safe_unlocks := CareerProgression.sanitize_unlock_ids(["spoiler_carbon", "../outside", "bad key", 7, "spoiler_carbon"])
	if safe_unlocks.size() != 5 or not safe_unlocks.has("spoiler_carbon") or safe_unlocks.has("../outside") or safe_unlocks.has("bad key"):
		_fail("Saved career unlock identifiers were not sanitized safely")
		return
	var invalid_purchase := career.purchase_item("../outside", 0)
	if bool(invalid_purchase.get("ok", false)):
		_fail("Career shop accepted an unsafe item identifier")

func _test_controller_slot_stability() -> void:
	var normalized_devices := ControllerManager.sanitize_connected_devices([4, 4, -1, "7", 7, 9])
	if normalized_devices != [4, 7, 9]:
		_fail("Gamepad hotplug list did not remove duplicate or malformed device IDs")
		return
	var initial := ControllerManager.reconcile_slots([], [4, 7], {4: "DualSense", 7: "Xbox"})
	if initial.size() != 2 or int(initial[0]["player"]) != 1 or int(initial[1]["player"]) != 2:
		_fail("New physical controllers were not assigned to the first free player slots")
		return
	var one_disconnected := ControllerManager.reconcile_slots(initial, [7], {7: "Xbox"})
	if one_disconnected.size() != 1 or int(one_disconnected[0]["player"]) != 2 or int(one_disconnected[0]["device_id"]) != 7:
		_fail("Disconnecting J1 unexpectedly shifted the remaining controller out of J2")
		return
	var replacement_connected := ControllerManager.reconcile_slots(one_disconnected, [7, 9], {7: "Xbox", 9: "DualSense"})
	if replacement_connected.size() != 2 or int(replacement_connected[0]["player"]) != 1 or int(replacement_connected[0]["device_id"]) != 9 or int(replacement_connected[1]["player"]) != 2:
		_fail("A replacement controller did not take the free slot while preserving J2")
		return
	if ControllerManager.sanitize_device_name("  DualSense\n\tWireless  ") != "DualSenseWireless":
		_fail("Controller display names did not remove control characters and surrounding whitespace")
		return
	if ControllerManager.sanitize_device_name("\n\t").is_empty() or ControllerManager.sanitize_device_name("X".repeat(80)).length() > 32:
		_fail("Controller display names did not use a safe fallback or maximum length")

func _test_garage_responsive_layout() -> void:
	var garage := Garage.new()
	root.add_child(garage)
	await process_frame
	if not is_instance_valid(garage.panel):
		_fail("Garage responsive panel was not created")
		garage.queue_free()
		await process_frame
		return
	if garage.panel.anchor_left > 0.05 or garage.panel.anchor_right < 0.95 or garage.panel.anchor_top > 0.06 or garage.panel.anchor_bottom < 0.94:
		_fail("Garage panel still uses fixed-size positioning instead of responsive screen anchors")
		garage.queue_free()
		await process_frame
		return
	var scroll := garage.panel.get_child(0) as ScrollContainer
	if scroll == null or scroll.custom_minimum_size.x > 0.0 or scroll.custom_minimum_size.y > 0.0:
		_fail("Garage content still enforces a minimum width or height that can overflow a phone display")
	garage.queue_free()
	await process_frame

func _test_garage_saved_index_validation() -> void:
	if Garage.sanitize_index(-20, 7) != 0 or Garage.sanitize_index(99, 7) != 7:
		_fail("Garage saved indices were not clamped to their available options")
		return
	if Garage.sanitize_index("corrupt", 7, 2) != 2 or Garage.sanitize_index(INF, 7, 1) != 1:
		_fail("Garage invalid saved values did not fall back safely")
		return
	if Garage.sanitize_index(2.6, 7) != 3:
		_fail("Garage numeric saved indices were not normalized consistently")

func _test_career_result_validation() -> void:
	var valid := CareerProgression.sanitize_race_result(2, 4)
	if not bool(valid.get("ok", false)) or int(valid.get("position", 0)) != 2 or int(valid.get("total", 0)) != 4:
		_fail("Valid race result was rejected or altered")
		return
	for invalid_result in [[0, 4], [5, 4], [1, 0], [1, 65], [-1, 4], ["1", 4], [1, 4.5]]:
		var rejected := CareerProgression.sanitize_race_result(invalid_result[0], invalid_result[1])
		if bool(rejected.get("ok", false)):
			_fail("Invalid race result was accepted: %s" % str(invalid_result))
			return
	var career := CareerProgression.new()
	career.save_path = "user://jg_blur_invalid_race_test.cfg"
	career.credits = 900
	career.races_completed = 3
	var rejected_reward := career.record_race(0, 4, "coast")
	if bool(rejected_reward.get("ok", false)) or career.credits != 900 or career.races_completed != 3:
		_fail("Rejected race result incorrectly changed career rewards or statistics")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))

func _test_career_progression() -> void:
	var career := CareerProgression.new()
	career.save_path = "user://jg_blur_career_test.cfg"
	career.credits = 0
	career.experience = 0
	career.level = 1
	career.races_completed = 0
	career.victories = 0
	career.podiums = 0
	career.best_position = 0
	var reward := career.record_race(1, 4, "coast")
	if int(reward["credits"]) != 500 or int(reward["xp"]) != 140:
		_fail("First-place career rewards are incorrect")
		return
	if career.races_completed != 1 or career.victories != 1 or career.podiums != 1:
		_fail("Career race, victory or podium statistics were not updated")
		return
	if career.get_event_win_count("coast") != 1:
		_fail("Career did not record a win for its event identifier")
		return
	if not career.get_summary().contains("EVENTOS GANADOS: 1"):
		_fail("Career summary mislabeled event victories as completed championships")
		return
	var second_win := career.record_race(1, 4, "forest")
	if not bool(second_win["level_up"]) or career.level != 2 or career.experience != 30:
		_fail("Career level did not increase after reaching the XP threshold")
		return
	var second_place := career.record_race(2, 4, "metro")
	if int(second_place["credits"]) != 350 or career.credits != 1350:
		_fail("Second-place reward calculation is incorrect")
		return
	var loaded := CareerProgression.new()
	loaded.save_path = career.save_path
	loaded.load_profile()
	if loaded.credits != 1350 or loaded.last_event != "metro" or loaded.victories != 2 or loaded.get_event_win_count("coast") != 1 or loaded.get_event_win_count("forest") != 1:
		_fail("Career profile did not persist all updated statistics and event wins")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))

func _test_career_events_and_economy() -> void:
	var events := CareerEventCatalog.get_all()
	if events.size() < 12:
		_fail("Career event catalog should contain at least twelve events")
		return
	if not CareerEventCatalog.is_unlocked("coast_sprint", 1, 0):
		_fail("The first career event should be available from the start")
		return
	if CareerEventCatalog.is_unlocked("star_champion", 11, 12):
		_fail("The final championship unlocked below its required level")
		return
	if not CareerEventCatalog.is_unlocked("star_champion", 12, 12):
		_fail("The final championship did not unlock at its exact requirements")
		return
	var career := CareerProgression.new()
	career.save_path = "user://jg_blur_economy_test.cfg"
	career.credits = 1000
	career.level = 3
	career.victories = 0
	career.experience = 0
	career.unlocked_items = ["body_street", "body_coupe", "paint_solid", "wheel_basic"]
	var purchase := career.purchase_item("spoiler_carbon", 450, 2)
	if not bool(purchase["ok"]) or career.credits != 550 or not career.has_item("spoiler_carbon"):
		_fail("Career item purchase did not deduct credits and unlock the item")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))
		return
	var duplicate_purchase := career.purchase_item("spoiler_carbon", 100, 1)
	if bool(duplicate_purchase["ok"]) or career.credits != 550:
		_fail("Already-owned item was charged twice")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))
		return
	var level_purchase := career.purchase_item("body_aero", 100, 4)
	if str(level_purchase["reason"]) != "level" or career.credits != 550:
		_fail("Level-gated item purchase incorrectly charged credits")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))
		return
	var locked_event := career.record_event_race("star_champion", 1, 4)
	if bool(locked_event.get("ok", false)) or str(locked_event.get("reason", "")) != "locked":
		_fail("A locked championship could be entered before its requirements")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))
		return
	var event_result := career.record_event_race("coast_sprint", 1, 4)
	if not bool(event_result.get("ok", false)) or int(event_result.get("event_bonus_credits", 0)) != 180:
		_fail("Unlocked career event did not award its configured first-place bonus")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))
		return
	var poor_purchase := career.purchase_item("turbo_stage_2", 2000, 1)
	if str(poor_purchase["reason"]) != "credits" or career.credits != 1230:
		_fail("Unaffordable item purchase incorrectly changed the balance")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))
		return
	var loaded := CareerProgression.new()
	loaded.save_path = career.save_path
	loaded.load_profile()
	if not loaded.has_item("spoiler_carbon") or loaded.credits != 1230 or loaded.races_completed != 1:
		_fail("Purchased unlocks, event reward, race counter or remaining credits were not saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(career.save_path))

func _test_career_shop_catalog() -> void:
	var spoiler := CareerShopCatalog.get_unlock("spoiler", 2)
	if str(spoiler.get("id", "")) != "spoiler_carbon" or int(spoiler.get("price", 0)) != 450:
		_fail("Garage spoiler unlock does not match the tested career economy")
		return
	var hood := CareerShopCatalog.get_unlock("hood", 3)
	if str(hood.get("id", "")) != "hood_carbon" or int(hood.get("level", 0)) != 4:
		_fail("Advanced hood unlock is missing its level requirement")
		return
	if not CareerShopCatalog.get_unlock("bumper", 0).is_empty():
		_fail("Base body-kit styles should remain available without purchase")
		return
	if not CareerShopCatalog.get_unlock("../spoiler", 2).is_empty() or not CareerShopCatalog.get_unlock("spoiler", 99).is_empty():
		_fail("Invalid shop part or style identifiers were accepted")

func _test_vehicle_performance_profiles() -> void:
	if VehicleCatalog.get_count() != 10 or VehicleCatalog.get_names().size() != 10:
		_fail("The vehicle catalog does not contain ten handling classes")
		return
	if VehicleCatalog.sanitize_vehicle_index(-5) != 0 or VehicleCatalog.sanitize_vehicle_index(99) != 9 or VehicleCatalog.sanitize_vehicle_index("3") != 0:
		_fail("Vehicle catalog index validation did not use safe bounds")
		return
	var customization := VehicleCustomization.new()
	customization.vehicle_class = 3
	var car := ArcadeCar.new()
	car.apply_customization(customization)
	if not is_equal_approx(car.max_forward_speed, 70.83):
		_fail("Drift class top speed was not applied")
		car.free()
		return
	if not is_equal_approx(car.steering_rate, 1.72) or not is_equal_approx(car.vehicle_grip, 0.78):
		_fail("Drift class steering or grip was not applied")
		car.free()
		return
	customization.vehicle_class = 1
	car.apply_customization(customization)
	if not is_equal_approx(car.max_forward_speed, 75.0) or not is_equal_approx(car.acceleration_force, 47.0):
		_fail("Sprint class speed or acceleration was not applied")
	customization.vehicle_class = 6
	car.apply_customization(customization)
	if not is_equal_approx(car.max_forward_speed, 77.78) or not is_equal_approx(car.acceleration_force, 49.0):
		_fail("Hypercar handling profile was not applied")
		car.free()
		return
	customization.vehicle_class = 7
	car.apply_customization(customization)
	if not is_equal_approx(car.vehicle_grip, 1.2):
		_fail("Off-road handling profile did not provide its higher grip")
		car.free()
		return
	customization.vehicle_class = 8
	car.apply_customization(customization)
	if not is_equal_approx(car.acceleration_force, 50.0):
		_fail("Electric handling profile did not provide its acceleration")
		car.free()
		return
	customization.vehicle_class = 9
	car.apply_customization(customization)
	if not is_equal_approx(car.brake_force, 66.0) or not is_equal_approx(car.vehicle_grip, 1.14):
		_fail("Track prototype handling profile was not applied")
		car.free()
		return
	if car.suspension_response <= 1.0 or car.body_roll_factor >= 1.0:
		_fail("Track prototype suspension or body-roll profile was not applied")
		car.free()
		return
	customization.vehicle_class = 7
	car.apply_customization(customization)
	if car.suspension_response >= 1.0 or car.body_roll_factor <= 1.0:
		_fail("Off-road suspension did not use a softer, higher-roll setup")
	car.free()

func _test_vehicle_visual_meshes() -> void:
	var car := ArcadeCar.new()
	root.add_child(car)
	await process_frame
	var imported_model := car.get_node_or_null("RealSportsCarModel") as Node3D
	if imported_model:
		var imported_meshes := imported_model.find_children("*", "MeshInstance3D", true, false)
		var collision := car.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if imported_meshes.is_empty() or collision == null or car.rear_light_material == null:
			_fail("Imported sports car must contain a visible 3D mesh, collision and brake-light material")
			car.queue_free()
			await process_frame
			return
		if not imported_model.scale.is_equal_approx(Vector3(2.0, 2.0, 2.0)):
			_fail("Imported sports car scale is not calibrated to the race vehicle")
			car.queue_free()
			await process_frame
			return
		var imported_scale := imported_model.scale
		var imported_customization := VehicleCustomization.new()
		imported_customization.vehicle_class = 7
		car.apply_customization(imported_customization)
		car.apply_customization(imported_customization)
		if not imported_model.scale.is_equal_approx(imported_scale):
			_fail("Vehicle customization changed the imported model scale cumulatively")
		car.queue_free()
		await process_frame
		return
	var chassis := car.get_node_or_null("OriginalPlaceholderBody") as MeshInstance3D
	var roof := car.get_node_or_null("SculptedCabinRoof") as MeshInstance3D
	var windshield := car.get_node_or_null("FrontWindshield") as MeshInstance3D
	if chassis == null or not chassis.mesh is ArrayMesh or roof == null or roof.mesh == null or windshield == null or windshield.mesh == null:
		_fail("Vehicle must use the optimized body mesh, sculpted roof and sloped windshield")
		car.queue_free()
		await process_frame
		return
	if car.get_node_or_null("FrontFascia") == null:
		_fail("Vehicle front fascia detail is missing")
		car.queue_free()
		await process_frame
		return
	if car.rear_light_material == null or not is_equal_approx(ArcadeCar.calculate_brake_light_energy(-1.0), 2.7) or not is_equal_approx(ArcadeCar.calculate_brake_light_energy(1.0), 1.6):
		_fail("Brake lights do not brighten consistently when braking")
		car.queue_free()
		await process_frame
		return
	var baseline_height := float(chassis.get_meta("base_position_y", -1.0))
	if baseline_height <= 0.0:
		_fail("Vehicle suspension baseline was not stored for impact animation")
		car.queue_free()
		await process_frame
		return
	var rounded_bumper := car.get_node_or_null("BodyKit/FrontBumper") as MeshInstance3D
	var rounded_headlight := car.get_node_or_null("OriginalPlaceholderBody/Headlight") as MeshInstance3D
	if rounded_bumper == null or not rounded_bumper.mesh is SphereMesh or rounded_headlight == null or not rounded_headlight.mesh is SphereMesh:
		_fail("Vehicle bumpers and light lenses must use rounded meshes")
		car.queue_free()
		await process_frame
		return
	var street_scale := chassis.scale
	var customization := VehicleCustomization.new()
	customization.vehicle_class = 7
	car.apply_customization(customization)
	if is_equal_approx(chassis.scale.x, street_scale.x):
		_fail("Off-road class did not receive its wider visual silhouette")
		car.queue_free()
		await process_frame
		return
	var first_class_scale := chassis.scale
	car.apply_customization(customization)
	if not chassis.scale.is_equal_approx(first_class_scale):
		_fail("Applying the same vehicle customization twice changed its dimensions cumulatively")
		car.queue_free()
		await process_frame
		return
	var front_wheels := 0
	var rear_wheels := 0
	for wheel in car.get_children():
		if wheel is MeshInstance3D and wheel.name.begins_with("Wheel_"):
			if wheel.get_node_or_null("RimSpoke") == null or wheel.get_node_or_null("BrakeCaliper") == null:
				_fail("Racing wheels must include metallic spokes and visible brake calipers")
				car.queue_free()
				await process_frame
				return
			if wheel.position.z < 0.0:
				front_wheels += 1
			elif wheel.position.z > 0.0:
				rear_wheels += 1
	if front_wheels != 2 or rear_wheels != 2:
		_fail("Vehicle class sizing moved front and rear wheels to the wrong ends")
	car.queue_free()
	await process_frame

func _test_track_catalog() -> void:
	var safe_dimensions := TrackBuilder.sanitize_dimensions({"radius_x": -5, "radius_z": 1000.0, "width": "invalid"})
	if not is_equal_approx(float(safe_dimensions["radius_x"]), 120.0) or not is_equal_approx(float(safe_dimensions["radius_z"]), 650.0) or not is_equal_approx(float(safe_dimensions["width"]), 19.0):
		_fail("Procedural track dimensions were not safely clamped")
		return
	var missing_barrier := TrackBuilder.sanitize_visuals({"ground": Color.GREEN, "road": Color.DARK_GRAY})
	if missing_barrier["barrier"] != Color.RED:
		_fail("Track visual sanitizer did not provide a default barrier color when the key was absent")
		return
	var safe_visuals := TrackBuilder.sanitize_visuals({"ground": "red", "road": INF, "barrier": null, "biome": "../outside"})
	if typeof(safe_visuals["ground"]) != TYPE_COLOR or typeof(safe_visuals["road"]) != TYPE_COLOR or typeof(safe_visuals["barrier"]) != TYPE_COLOR or str(safe_visuals["biome"]) != "coast":
		_fail("Procedural track builder did not sanitize invalid visual colors or biome metadata")
		return
	var builder := TrackBuilder.new()
	var generated_route := builder.build({"radius_x": 36.0, "radius_z": 48.0, "width": 18.0, "ground": "invalid", "road": INF, "barrier": null, "biome": "../invalid"})
	if generated_route.size() != TrackBuilder.POINT_COUNT or builder.get_node_or_null("BarrierOuter_00") == null or builder.get_node_or_null("ReflectorLens") == null:
		_fail("Track build passed unsanitized barrier colors into generated geometry")
		builder.free()
		return
	if builder.get_node_or_null("StartGateLeft") == null or builder.get_node_or_null("StartGateRight") == null or builder.get_node_or_null("StartGateHeader") == null or builder.get_node_or_null("StartGateLabel") == null:
		_fail("Generated circuit is missing its illuminated start and finish gantry")
		builder.free()
		return
	if builder.get_node_or_null("CircuitGantryBeam") == null or builder.get_node_or_null("CircuitGantrySupport") == null:
		_fail("Expanded circuit is missing its overhead racing gantries")
		builder.free()
		return
	if builder.get_node_or_null("GrandstandRoof") == null or builder.get_node_or_null("GrandstandSeatRow") == null:
		_fail("Expanded circuit is missing its roadside grandstands")
		builder.free()
		return
	builder.free()
	var mountain_builder := TrackBuilder.new()
	mountain_builder.build({"radius_x": 80.0, "radius_z": 110.0, "width": 18.0, "ground": Color.GRAY, "road": Color.DARK_GRAY, "barrier": Color.WHITE, "biome": "mountain"})
	if mountain_builder.get_node_or_null("DistantTerrainPeak") == null or mountain_builder.get_node_or_null("TunnelPortalHeader") == null or mountain_builder.get_node_or_null("TunnelRoof") == null:
		_fail("Mountain circuit is missing its terrain peaks or tunnel structures")
		mountain_builder.free()
		return
	mountain_builder.free()
	var city_builder := TrackBuilder.new()
	city_builder.build({"radius_x": 80.0, "radius_z": 110.0, "width": 18.0, "ground": Color.GRAY, "road": Color.DARK_GRAY, "barrier": Color.WHITE, "biome": "city"})
	if city_builder.get_node_or_null("DistantMesa") != null or city_builder.get_node_or_null("OverpassDeck") == null:
		_fail("City circuit is missing its elevated overpass or has incorrect biome terrain")
		city_builder.free()
		return
	city_builder.free()
	var valid_visuals := TrackBuilder.sanitize_visuals({"ground": Color.BLUE, "road": Color.GRAY, "barrier": Color.WHITE, "biome": "canyon"})
	if valid_visuals["ground"] != Color.BLUE or str(valid_visuals["biome"]) != "canyon":
		_fail("Track visual sanitizer changed valid biome or color values")
		return
	if TrackCatalog.sanitize_track_id("  METRO ") != "metro" or TrackCatalog.sanitize_track_id("../outside") != "coast" or TrackCatalog.has_track("missing"):
		_fail("Track identifiers were not normalized or safely rejected")
		return
	if str(TrackCatalog.get_track("../outside").get("name", "")) != str(TrackCatalog.get_track("coast").get("name", "")):
		_fail("Unknown track identifiers did not fall back to the default track")
		return
	var ids := TrackCatalog.get_ids()
	if ids.size() != 9:
		_fail("The track catalog should contain nine environments")
		return
	for track_id in ["coast", "forest", "metro", "desert", "alien", "galaxy", "mountain", "volcano", "canyon"]:
		if not ids.has(track_id):
			_fail("Missing track preset: %s" % track_id)
			return
	if str(TrackCatalog.get_track("mountain").get("weather")) != "snow":
		_fail("Mountain track does not start with snow weather")
		return
	if str(TrackCatalog.get_track("volcano").get("layout")) != "volcanic":
		_fail("Volcano track does not use its unique route layout")
		return
	if str(TrackCatalog.get_track("canyon").get("biome")) != "canyon":
		_fail("Canyon biome metadata is missing")
	if TrackHazard.sanitize_hazard_type("../invalid") != "oil" or TrackHazard.sanitize_hazard_type(" BOOST ") != "boost":
		_fail("Track hazard identifiers were not normalized to supported types")
		return
	var oil_effect := TrackHazard.get_effect_profile("oil")
	var boost_effect := TrackHazard.get_effect_profile("boost")
	if float(oil_effect.get("multiplier", 1.0)) >= 1.0 or float(oil_effect.get("duration", 0.0)) <= 0.0:
		_fail("Oil hazard does not apply a timed grip/speed penalty")
		return
	if float(boost_effect.get("boost_seconds", 0.0)) <= 0.0:
		_fail("Boost strip does not provide a temporary boost")

func _test_hazard_retrigger_limits() -> void:
	if not TrackHazard.is_retrigger_blocked(1000, 2000, 2600):
		_fail("Hazard re-entry cooldown did not block an early retrigger")
		return
	if TrackHazard.is_retrigger_blocked(1000, 3600, 2600) or TrackHazard.is_retrigger_blocked(-1, 1500) or TrackHazard.is_retrigger_blocked(2000, 1500):
		_fail("Hazard re-entry cooldown did not handle expiry or invalid timestamps safely")
		return
	if TrackHazard.is_retrigger_blocked("1000", 1500):
		_fail("Hazard cooldown accepted a malformed saved timestamp")
		return
	var history := {1: 100, 2: 200, 3: 300}
	if TrackHazard.get_oldest_trigger_id(history) != 1 or TrackHazard.get_oldest_trigger_id({}) != -1:
		_fail("Hazard cooldown registry did not identify its oldest entry safely")

func _test_track_hazard_effects() -> void:
	var oil := TrackHazard.get_effect_profile("oil")
	var boost := TrackHazard.get_effect_profile("boost")
	if float(oil.get("grip_multiplier", 1.0)) >= 1.0 or float(oil.get("multiplier", 1.0)) >= 1.0:
		_fail("Oil hazard must reduce both traction and speed")
		return
	var car := ArcadeCar.new()
	car.surface_grip = 1.0
	car.vehicle_grip = 1.0
	car.apply_oil_effect(float(oil["duration"]), float(oil["multiplier"]), float(oil["grip_multiplier"]))
	if car.oil_grip_time <= 0.0 or ArcadeCar.calculate_effective_grip(1.0, 1.0, car.oil_grip_multiplier) >= 1.0:
		_fail("Oil patch did not apply a temporary traction penalty")
		car.free()
		return
	car.shield_time = 2.0
	car.apply_oil_effect(2.0, 0.5, 0.4)
	if not is_equal_approx(car.oil_grip_multiplier, float(oil["grip_multiplier"])):
		_fail("Shield did not protect the racer from oil traction effects")
		car.free()
		return
	car.shield_time = 0.0
	car.apply_slow(2.0, 0.5)
	car.oil_grip_time = 2.0
	car.oil_grip_multiplier = 0.4
	car.emp_time = 1.0
	car.activate_shield(2.5)
	if car.shield_time <= 0.0 or car.slow_time != 0.0 or car.oil_grip_time != 0.0 or car.emp_time != 0.0 or not is_equal_approx(car.slow_multiplier, 1.0) or not is_equal_approx(car.oil_grip_multiplier, 1.0):
		_fail("Shield activation did not cleanse existing speed, oil and EMP debuffs")
		car.free()
		return
	car.shield_time = 0.0
	car.emp_time = 1.0
	if car.grant_track_boost(float(boost["boost_seconds"])) or car.boost_time > 0.0:
		_fail("EMP did not block a track boost strip")
		car.free()
		return
	car.emp_time = 0.0
	if not car.grant_track_boost(float(boost["boost_seconds"])) or car.boost_time <= 0.0:
		_fail("Boost strip failed to grant its temporary speed boost")
	car.free()

func _test_surface_hazard_profiles() -> void:
	if not is_equal_approx(ArcadeCar.calculate_effective_grip(INF, 1.0, 1.0), 1.0):
		_fail("Non-finite surface grip did not use its safe fallback")
		return
	if ArcadeCar.calculate_effective_grip(-50.0, 50.0, 2.0) > 1.5:
		_fail("Extreme grip values were not bounded")
		return
	var mud := TrackHazard.get_effect_profile("mud")
	var ice := TrackHazard.get_effect_profile("ice")
	if float(mud.get("grip_multiplier", 1.0)) >= 1.0 or float(ice.get("grip_multiplier", 1.0)) >= float(mud.get("grip_multiplier", 1.0)):
		_fail("Mud and ice surface hazards do not have distinct traction penalties")
		return
	if GameManager.resolve_surface_hazard("mountain", "clear") != "ice":
		_fail("Mountain tracks should use ice surface hazards")
		return
	if GameManager.resolve_surface_hazard("forest", "clear") != "mud" or GameManager.resolve_surface_hazard("coast", "rain") != "mud":
		_fail("Forest and rainy tracks should use mud surface hazards")
		return
	if TrackBuilder.sanitize_layout("../invalid") != "coastal" or TrackBuilder.sanitize_layout(" VOLCANIC ") != "volcanic":
		_fail("Circuit builder did not validate route layout presets")
		return
	if TrackBuilder.sanitize_weather("unknown") != "clear" or TrackBuilder.sanitize_weather(" ION_STORM ") != "ion_storm":
		_fail("Circuit builder did not validate weather presets")
		return
	var car := ArcadeCar.new()
	car.apply_surface_effect(float(ice["duration"]), float(ice["multiplier"]), float(ice["grip_multiplier"]))
	if car.oil_grip_time <= 0.0 or car.oil_grip_multiplier >= 0.5:
		_fail("Ice surface hazard did not apply its stronger temporary traction loss")
	car.free()

func _test_mobile_touch_controls() -> void:
	if not TouchControls.should_create_for_device(true, false):
		_fail("Android phone must create touch controls even when DisplayServer reports no touchscreen")
		return
	if not TouchControls.should_create_for_device(false, true):
		_fail("Touchscreen desktop must create touch controls")
		return
	if TouchControls.should_create_for_device(false, false):
		_fail("Non-touch desktop must not create mobile touch controls")
		return
	var controls := TouchControls.new()
	root.add_child(controls)
	if not is_instance_valid(controls.controls_root) or controls.controls_root.get_child_count() != 8:
		_fail("Mobile touch layer did not create all eight visual controls")
		controls.free()
		return
	for required_action in ["steer_left", "steer_right", "brake", "accelerate", "use_powerup", "boost", "change_camera", "pause_game"]:
		if not controls.control_hitboxes.has(required_action):
			_fail("Mobile touch layer is missing hit detection for: %s" % required_action)
			controls.free()
			return
	controls.set_powerup_type("shield")
	var power_button_label := controls.control_labels.get("use_powerup") as Label
	if not is_instance_valid(power_button_label) or power_button_label.text != "ESCUDO":
		_fail("Touch power button did not display the collected power-up type")
		controls.free()
		return
	controls.set_powerup_type("")
	if power_button_label.text != "PODER":
		_fail("Touch power button did not return to its empty state")
		controls.free()
		return
	var viewport_rect := get_root().get_visible_rect()
	for action in controls.control_hitboxes.keys():
		var bounds: Rect2 = controls.control_hitboxes[action]
		if not viewport_rect.encloses(bounds):
			_fail("Touch control was positioned outside the visible phone screen: %s" % action)
			controls.free()
			return
	for utility_action in ["change_camera", "pause_game"]:
		var utility_bounds: Rect2 = controls.control_hitboxes[utility_action]
		if utility_bounds.position.y < 112.0:
			_fail("Touch utility control overlaps the top race menu: %s" % utility_action)
			controls.free()
			return
	if not controls._action_at_position(Vector2(20.0, 30.0)).is_empty():
		_fail("Top race menu tap was intercepted by the mobile touch layer")
		controls.free()
		return
	var brake_bounds: Rect2 = controls.control_hitboxes["brake"]
	var pedal_bounds: Rect2 = controls.control_hitboxes["accelerate"]
	if brake_bounds.size.x < 100.0 or pedal_bounds.size.y < 150.0:
		_fail("Brake and accelerator pedals are too small for reliable touch input")
		controls.free()
		return
	var accelerate_rect: Rect2 = controls.control_hitboxes["accelerate"]
	var steer_rect: Rect2 = controls.control_hitboxes["steer_right"]
	var accelerate_touch := InputEventScreenTouch.new()
	accelerate_touch.index = 0
	accelerate_touch.position = accelerate_rect.get_center()
	accelerate_touch.pressed = true
	controls._input(accelerate_touch)
	var steer_touch := InputEventScreenTouch.new()
	steer_touch.index = 1
	steer_touch.position = steer_rect.get_center()
	steer_touch.pressed = true
	controls._input(steer_touch)
	if not Input.is_action_pressed("accelerate") or not Input.is_action_pressed("steer_right"):
		_fail("Two independent fingers could not accelerate and steer at the same time")
		controls.free()
		return
	var release_accelerate := InputEventScreenTouch.new()
	release_accelerate.index = 0
	release_accelerate.pressed = false
	controls._input(release_accelerate)
	if Input.is_action_pressed("accelerate") or not Input.is_action_pressed("steer_right"):
		_fail("Releasing one finger did not release only its own driving action")
		controls.free()
		return
	var release_steer := InputEventScreenTouch.new()
	release_steer.index = 1
	release_steer.pressed = false
	controls._input(release_steer)
	if Input.is_action_pressed("steer_right"):
		_fail("Steering action remained pressed after its finger was released")
		controls.free()
		return
	controls._press_action("accelerate")
	controls._rebuild_controls()
	if Input.is_action_pressed("accelerate"):
		_fail("Touch input remained stuck after controls were rebuilt")
		controls.free()
		return
	controls._press_action("accelerate")
	controls.free()
	if Input.is_action_pressed("accelerate"):
		_fail("Touch input remained pressed after its control layer was removed")

func _test_android_graphics_defaults() -> void:
	if not is_equal_approx(GraphicsSettings.sanitize_render_scale(-2.0), 0.85) or not is_equal_approx(GraphicsSettings.sanitize_render_scale(2.0), 1.0) or not is_equal_approx(GraphicsSettings.sanitize_render_scale(INF), 0.85):
		_fail("Invalid saved 3D render scale was not normalized")
		return
	if GraphicsSettings.sanitize_fps_limit(999) != 30 or GraphicsSettings.sanitize_fps_limit(45) != 45:
		_fail("Invalid saved FPS limit was not normalized")
		return
	if GraphicsSettings.sanitize_msaa_level(999) != Viewport.MSAA_4X or GraphicsSettings.sanitize_msaa_level(-1) != Viewport.MSAA_DISABLED:
		_fail("Invalid saved MSAA setting was not clamped")
		return
	if not GraphicsSettings.sanitize_boolean(true, false) or GraphicsSettings.sanitize_boolean("true", false) or not GraphicsSettings.sanitize_boolean("false", true):
		_fail("Saved graphics booleans were not type-checked with safe fallbacks")
		return
	if GraphicsSettings.get_default_profile(true, true) != "balanced":
		_fail("Android phone should default to balanced graphics")
		return
	if GraphicsSettings.get_default_profile(true, false) != "tv":
		_fail("Android TV without touchscreen should default to TV performance graphics")
		return
	if GraphicsSettings.get_default_profile(false, false) != "tv":
		_fail("Non-touch display fallback should use the TV performance profile")
	if GraphicsSettings.get_default_render_scale("tv") < 0.85:
		_fail("TV graphics default resolution is too low for a clean image")
	var tv_particles := GraphicsSettings.get_scaled_particle_amount(16, "tv")
	var ultra_particles := GraphicsSettings.get_scaled_particle_amount(16, "ultra")
	if tv_particles >= ultra_particles or tv_particles < 4:
		_fail("Graphics profiles did not scale particle budgets safely for TV performance")
		return
	if GraphicsSettings.sanitize_profile_id(" ULTRA ") != "ultra" or GraphicsSettings.sanitize_profile_id("../invalid") != "tv":
		_fail("Unknown graphics profile did not fall back to the TV-safe preset")
		return
	if GraphicsSettings.get_scaled_particle_amount(0, "tv") != 0 or GraphicsSettings.get_scaled_particle_amount(10000, "ultra") > 128:
		_fail("Weather particle budget did not respect disabled and maximum counts")

func _test_graphics_panel_responsive() -> void:
	var graphics := GraphicsSettings.new()
	root.add_child(graphics)
	await process_frame
	if not is_instance_valid(graphics.panel):
		_fail("Graphics settings panel was not created")
		graphics.queue_free()
		await process_frame
		return
	if graphics.panel.anchor_left > 0.05 or graphics.panel.anchor_right < 0.95 or graphics.panel.anchor_top > 0.06 or graphics.panel.anchor_bottom < 0.94:
		_fail("Graphics panel still uses fixed-size positioning instead of responsive screen anchors")
		graphics.queue_free()
		await process_frame
		return
	var scroll := graphics.panel.get_child(0) as ScrollContainer
	if scroll == null:
		_fail("Graphics controls are not contained in a scrollable panel")
	graphics.queue_free()
	await process_frame

func _test_virtual_car_input() -> void:
	var car := ArcadeCar.new()
	car.external_input_enabled = true
	car.set_external_input({
		"accelerate": true,
		"brake": false,
		"steer_left": false,
		"steer_right": true,
		"boost": true
	})
	car._read_external_inputs()
	if not is_equal_approx(car.throttle_input, 1.0) or not is_equal_approx(car.steering_input, 1.0):
		_fail("Phone controls did not produce independent throttle and steering values")
		car.free()
		return
	if not car._player_action_just_pressed("boost"):
		_fail("Phone boost press was not detected")
		car.free()
		return
	if car._player_action_just_pressed("boost"):
		_fail("Held phone boost was incorrectly repeated as a new press")
		car.free()
		return
	car.set_external_input({"boost": false})
	car._player_action_just_pressed("boost")
	car.set_external_input({"boost": true})
	if not car._player_action_just_pressed("boost"):
		_fail("Phone boost did not re-arm after release")
	car.set_external_input({"accelerate": "true", "steer_left": 1, "boost": true, "unknown": true})
	car._read_external_inputs()
	if not is_equal_approx(car.throttle_input, 0.0) or not is_equal_approx(car.steering_input, 0.0) or car._player_action_just_pressed("boost"):
		_fail("Malformed external controller values were not rejected safely")
		car.free()
		return
	car.free()

func _test_ai_driving_profiles() -> void:
	var gentle := ArcadeCar.calculate_ai_corner_speed_factor(0.2, 1.0, 0.9)
	var sharp := ArcadeCar.calculate_ai_corner_speed_factor(1.2, 1.0, 0.9)
	var low_grip := ArcadeCar.calculate_ai_corner_speed_factor(1.2, 0.65, 0.9)
	if gentle <= sharp or sharp <= low_grip:
		_fail("AI corner speed did not respond correctly to bend severity and surface grip")
		return
	if ArcadeCar.choose_ai_overtake_side(1.5) >= 0.0 or ArcadeCar.choose_ai_overtake_side(-1.5) <= 0.0:
		_fail("AI overtake side did not choose the clear side of nearby traffic")
		return
	if not ArcadeCar.should_ai_use_powerup("emp", 12.0, 20.0, 27.0, false, false) or ArcadeCar.should_ai_use_powerup("emp", 22.0, 20.0, 27.0, false, false):
		_fail("AI EMP activation range is incorrect")
		return
	var emp_target := ArcadeCar.new()
	emp_target.boost_time = 0.8
	emp_target.apply_emp(1.8)
	if emp_target.emp_time < 1.8 or emp_target.boost_time != 0.0:
		_fail("EMP did not disable active boost and apply its disruption timer")
		emp_target.free()
		return
	emp_target.emp_time = 0.0
	emp_target.shield_time = 2.0
	emp_target.apply_emp(1.8)
	if emp_target.emp_time != 0.0:
		_fail("Shield did not protect a racer from EMP")
	emp_target.free()
	if not ArcadeCar.should_ai_use_powerup("pulse", 12.0, 20.0, 27.0, false, false):
		_fail("AI did not use pulse against a nearby human racer")
		return
	if not ArcadeCar.should_ai_use_powerup("shield", 30.0, 20.0, 27.0, true, false):
		_fail("AI did not activate a shield while slowed")
		return
	if not ArcadeCar.should_ai_use_powerup("surge", 30.0, 20.0, 27.0, false, false) or ArcadeCar.should_ai_use_powerup("surge", 20.0, 27.0, 27.0, false, true):
		_fail("AI surge activation conditions are incorrect")

	if not ArcadeCar.should_ai_use_shield(false, true, false) or not ArcadeCar.should_ai_use_shield(false, false, true) or ArcadeCar.should_ai_use_shield(false, false, false):
		_fail("AI shield decision did not react to oil, EMP and safe conditions")
		return
	if not ArcadeCar.should_ai_use_powerup("emp", 17.0, 20.0, 27.0, false, false) or ArcadeCar.should_ai_use_powerup("emp", 19.0, 20.0, 27.0, false, false):
		_fail("AI EMP tactical range is incorrect")
		return
	if not ArcadeCar.should_ai_use_powerup("pulse", 25.0, 20.0, 27.0, false, false) or ArcadeCar.should_ai_use_powerup("pulse", 26.0, 20.0, 27.0, false, false):
		_fail("AI pulse tactical range is incorrect")
		return
func _test_weather_physics_profiles() -> void:
	if not is_equal_approx(ArcadeCar.sanitize_weather_gravity_multiplier(0.62), 0.62):
		_fail("Low-gravity weather multiplier was not preserved")
		return
	if not is_equal_approx(ArcadeCar.sanitize_weather_gravity_multiplier(NAN), 1.0):
		_fail("Invalid weather gravity multiplier did not use normal gravity")
		return
	if not is_equal_approx(ArcadeCar.sanitize_weather_gravity_multiplier(0.01), 0.45) or not is_equal_approx(ArcadeCar.sanitize_weather_gravity_multiplier(5.0), 1.15):
		_fail("Weather gravity multiplier was not clamped to safe physics bounds")
		return

func _test_ai_recovery_profiles() -> void:
	if ArcadeCar.is_ai_recovery_needed(25.0) != true or ArcadeCar.is_ai_recovery_needed(10.0) != false:
		_fail("AI off-route recovery threshold did not distinguish normal and recovery distances")
		return
	if not ArcadeCar.is_ai_recovery_needed(NAN):
		_fail("AI recovery did not activate its safe fallback for a non-finite distance")
		return
	var left := ArcadeCar.calculate_ai_recovery_steering(Vector3(-8.0, 0.0, -10.0))
	var right := ArcadeCar.calculate_ai_recovery_steering(Vector3(8.0, 0.0, -10.0))
	if left >= 0.0 or right <= 0.0:
		_fail("AI recovery steering did not point toward the waypoint")
		return
	if absf(ArcadeCar.calculate_ai_recovery_steering(Vector3(INF, 0.0, 0.0))) > 0.001:
		_fail("AI recovery steering propagated non-finite waypoint coordinates")

func _test_weather_grip_profiles() -> void:
	if not is_equal_approx(GameManager.get_weather_grip_multiplier("rain"), 0.88):
		_fail("Rain weather did not reduce vehicle grip")
		return
	if not is_equal_approx(GameManager.get_weather_grip_multiplier("snow"), 0.78):
		_fail("Snow weather did not apply its lower grip profile")
		return
	if not is_equal_approx(GameManager.get_weather_grip_multiplier("clear"), 1.0) or not is_equal_approx(GameManager.get_weather_grip_multiplier("unknown"), 1.0):
		_fail("Clear or unknown weather did not preserve safe normal grip")

func _test_phone_controller_page_focus_safety() -> void:
	var server := PhoneControllerServer.new()
	var page := server._controller_page()
	if not page.contains("function releaseAll()") or not page.contains("document.hidden") or not page.contains("addEventListener('blur',releaseAll)"):
		_fail("Mobile controller page does not release held controls when hidden or unfocused")
	server.free()

func _test_phone_session_expiry_validation() -> void:
	if not PhoneControllerServer.is_phone_session_expired("100", 200, 50):
		_fail("Phone session expiry accepted a string timestamp")
		return
	if not PhoneControllerServer.is_phone_session_expired(250, 200, 50):
		_fail("Phone session expiry accepted a timestamp from the future")
		return
	if not PhoneControllerServer.is_phone_session_expired(-1, 200, 50):
		_fail("Phone session expiry accepted a negative timestamp")
		return
	if PhoneControllerServer.is_phone_session_expired(175, 200, 50):
		_fail("Phone session expired before its timeout elapsed")
		return
	if not PhoneControllerServer.is_phone_session_expired(100, 200, 50):
		_fail("Phone session remained active after its timeout elapsed")

func _test_driving_input_sanitization() -> void:
	if ArcadeCar.sanitize_control_axis(NAN) != 0.0 or ArcadeCar.sanitize_control_axis(INF) != 0.0:
		_fail("Non-finite driving control axes were not neutralized")
		return
	if ArcadeCar.sanitize_control_axis(-2.0) != -1.0 or ArcadeCar.sanitize_control_axis(2.0) != 1.0:
		_fail("Driving control axes escaped the normalized -1..1 range")
		return
	if ArcadeCar.calculate_drift_intensity(INF, 1.0, 0.7) != 0.0 or ArcadeCar.calculate_drift_intensity(30.0, NAN, 0.7) != 0.0 or ArcadeCar.calculate_drift_intensity(30.0, 1.0, INF) != 0.0:
		_fail("Drift calculation propagated non-finite driving inputs")
		return
	var safe_corner := ArcadeCar.calculate_ai_corner_speed_factor(NAN, INF, NAN)
	if not is_finite(safe_corner) or safe_corner < 0.48 or safe_corner > 1.0:
		_fail("AI corner speed calculation did not recover from invalid tuning inputs")
		return
	if ArcadeCar.choose_ai_overtake_side(NAN) != -3.1:
		_fail("AI overtake side did not use its deterministic fallback for invalid traffic position")

func _test_drift_and_collision_physics() -> void:
	var straight_grip := ArcadeCar.calculate_drift_intensity(32.0, 0.0, 1.0)
	var corner_drift := ArcadeCar.calculate_drift_intensity(32.0, 1.0, 1.0)
	var wet_drift := ArcadeCar.calculate_drift_intensity(32.0, 1.0, 0.7)
	if straight_grip != 0.0 or corner_drift <= 0.0 or wet_drift <= corner_drift:
		_fail("Drift intensity did not respond to speed, steering and low-grip surfaces")
		return
	var no_impact := ArcadeCar.calculate_collision_speed(35.0, 0.0)
	var hard_impact := ArcadeCar.calculate_collision_speed(35.0, 1.0)
	if not is_equal_approx(no_impact, 35.0) or hard_impact >= no_impact or hard_impact < 20.0:
		_fail("Collision response did not reduce speed proportionally to impact severity")
		return
	var no_bounce := ArcadeCar.calculate_collision_bounce(-20.0, 0.0)
	var hard_bounce := ArcadeCar.calculate_collision_bounce(-35.0, 1.0)
	if no_bounce != 0.0 or hard_bounce <= 0.0 or hard_bounce > 7.5:
		_fail("Collision rebound impulse is missing or exceeds its safety cap")
		return
	if ArcadeCar.sanitize_collision_impact(NAN) != 0.0 or ArcadeCar.sanitize_collision_impact(INF) != 0.0 or ArcadeCar.sanitize_collision_impact(-1.0) != 0.0 or ArcadeCar.sanitize_collision_impact(2.0) != 1.0:
		_fail("Collision impact sanitizer did not reject non-finite or clamp out-of-range values")
		return
	if ArcadeCar.calculate_collision_speed(INF, 1.0) != 0.0 or ArcadeCar.calculate_collision_bounce(NAN, 1.0) != 0.0:
		_fail("Collision calculations allowed non-finite velocity values")
		return
	var no_collision_retention := ArcadeCar.calculate_collision_tangent_retention(0.0)
	var hard_collision_retention := ArcadeCar.calculate_collision_tangent_retention(1.0)
	if not is_equal_approx(no_collision_retention, 1.0) or hard_collision_retention >= no_collision_retention or hard_collision_retention < 0.35:
		_fail("Collision response did not damp lateral movement within its safe range")
		return

func _test_powerup_and_effect_validation() -> void:
	var car := ArcadeCar.new()
	if car.collect_powerup("unknown") or car.held_powerup != "":
		_fail("Unknown power-up type was accepted")
		car.free()
		return
	if not car.collect_powerup("emp") or car.collect_powerup("pulse"):
		_fail("Power-up inventory did not enforce one valid held item")
		car.free()
		return
	car.held_powerup = ""
	car.apply_slow(0.0, 0.2)
	car.apply_emp(-1.0)
	car.activate_shield(0.0)
	car.apply_slow(INF, 0.2)
	car.apply_emp(NAN)
	car.activate_shield(INF)
	car.apply_surface_effect(2.0, NAN, INF)
	if car.grant_track_boost(INF):
		_fail("Non-finite boost duration was accepted")
		car.free()
		return
	if car.slow_time > 0.0 or car.emp_time > 0.0 or car.shield_time > 0.0 or not is_equal_approx(car.slow_multiplier, 1.0):
		_fail("Zero or negative effect duration changed racer status")
	car.free()

func _test_race_time_formatting() -> void:
	if GameManager.format_race_time(0.0) != "00:00.00":
		_fail("Race timer did not format a zero time correctly")
		return
	if GameManager.format_race_time(65.238) != "01:05.24":
		_fail("Race timer did not format minutes, seconds and hundredths correctly")
		return
	if GameManager.format_race_time(-3.0) != "00:00.00":
		_fail("Race timer did not clamp negative times to zero")

func _test_race_progress_ranking() -> void:
	var before_waypoint := GameManager.calculate_race_progress_score(1, 8, 48, 0.001, 10.0)
	var after_waypoint := GameManager.calculate_race_progress_score(1, 9, 48, 9.999, 10.0)
	if absf(before_waypoint - after_waypoint) > 0.001:
		_fail("Race progress ranking jumped when crossing a waypoint")
		return
	var closer_to_next := GameManager.calculate_race_progress_score(1, 9, 48, 2.0, 10.0)
	var farther_from_next := GameManager.calculate_race_progress_score(1, 9, 48, 8.0, 10.0)
	if closer_to_next <= farther_from_next:
		_fail("Race standings did not distinguish racers on the same waypoint segment")
		return
	if GameManager.calculate_race_progress_score(-3, 90, 48, NAN, 0.0) != 0.0:
		_fail("Race progress ranking did not safely handle invalid route measurements")

func _test_multiplayer_finish_gate() -> void:
	if not GameManager.should_finish_race_for_humans([3], 3, 0.0):
		_fail("Race finish gate incorrectly waits when the only human player has finished")
		return
	if not GameManager.should_finish_race_for_humans([3, 3], 3, 0.0):
		_fail("Race finish gate did not finish when every human player completed the target laps")
		return
	if GameManager.should_finish_race_for_humans([3, 2], 3, 20.0, 45.0):
		_fail("Race finish gate ended before the remaining human player had time to finish")
		return
	if not GameManager.should_finish_race_for_humans([3, 2], 3, 45.0, 45.0):
		_fail("Race finish gate did not enforce the maximum wait after a human player finished")
		return
	if GameManager.should_finish_race_for_humans([], 3, 90.0, 45.0):
		_fail("Race finish gate accepted an empty human-player roster")
		return
	if GameManager.should_finish_race_for_humans([3, "3"], 3, 0.0):
		_fail("Race finish gate accepted a malformed human lap counter")

func _test_reverse_steering() -> void:
	if ArcadeCar.calculate_steering_direction_factor(25.0) != 1.0:
		_fail("Forward steering direction factor was incorrect")
		return
	if ArcadeCar.calculate_steering_direction_factor(-4.0) != -1.0:
		_fail("Reverse steering did not invert the yaw direction")
		return
	if ArcadeCar.calculate_steering_direction_factor(-0.4) != 1.0 or ArcadeCar.calculate_steering_direction_factor(NAN) != 1.0:
		_fail("Steering direction did not safely handle near-zero or invalid speed")

func _test_track_hazard_lane_layout() -> void:
	var route := PackedVector3Array()
	for index in range(12):
		var angle := TAU * float(index) / 12.0
		route.append(Vector3(sin(angle) * 30.0, 0.0, cos(angle) * 40.0))
	var center := GameManager.calculate_track_hazard_position(route, 4, 0.0)
	var left := GameManager.calculate_track_hazard_position(route, 4, -3.2)
	var right := GameManager.calculate_track_hazard_position(route, 4, 3.2)
	if absf(center.distance_to(left) - 3.2) > 0.01 or absf(center.distance_to(right) - 3.2) > 0.01:
		_fail("Track hazards did not spread across distinct driving lanes")
		return
	if GameManager.get_track_hazard_lane_offset(0) != -3.2 or GameManager.get_track_hazard_lane_offset(1) != 3.2 or GameManager.get_track_hazard_lane_offset(2) != 0.0:
		_fail("Track hazard lane rotation did not alternate left, right and center")
		return
	var tangent := (route[5] - route[3]).normalized()
	var displacement := left - center
	if absf(displacement.dot(tangent)) > 0.01:
		_fail("Track hazard lane offset was not perpendicular to the route direction")
		return
	if GameManager.calculate_track_hazard_position(PackedVector3Array(), 0, 2.0) != Vector3.ZERO:
		_fail("Track hazard position did not safely handle an empty route")

func _test_track_hazard_invalid_coordinates() -> void:
	if GameManager.is_finite_vector3(Vector3(1.0, 2.0, 3.0)) == false:
		_fail("Finite route coordinates were incorrectly rejected")
		return
	if GameManager.is_finite_vector3(Vector3(NAN, 0.0, 0.0)) or GameManager.is_finite_vector3(Vector3(0.0, INF, 0.0)):
		_fail("Non-finite route coordinates were incorrectly accepted")
		return
	var invalid_route := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(NAN, 0.0, 4.0),
		Vector3(4.0, 0.0, 4.0),
		Vector3(4.0, 0.0, 0.0)
	])
	if GameManager.calculate_track_hazard_position(invalid_route, 0, 2.0) != Vector3.ZERO:
		_fail("Track hazard placement propagated a non-finite route coordinate")
		return
	var valid_route := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 10.0),
		Vector3(10.0, 0.0, 10.0),
		Vector3(10.0, 0.0, 0.0)
	])
	var safe_position := GameManager.calculate_track_hazard_position(valid_route, 0, 99.0)
	if not GameManager.is_finite_vector3(safe_position) or safe_position.distance_to(valid_route[0]) > 5.1:
		_fail("Track hazard lane offset escaped its bounded safe range")
		return

func _test_powerup_pickup_lane_layout() -> void:
	var sample_route := PackedVector3Array([
		Vector3(0.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 10.0),
		Vector3(10.0, 0.0, 10.0),
		Vector3(10.0, 0.0, 0.0)
	])
	var left := GameManager.calculate_powerup_pickup_position(sample_route, 0, -3.2)
	var right := GameManager.calculate_powerup_pickup_position(sample_route, 0, 3.2)
	var center := GameManager.calculate_powerup_pickup_position(sample_route, 0, 0.0)
	if not GameManager.is_finite_vector3(left) or not GameManager.is_finite_vector3(right) or not GameManager.is_finite_vector3(center):
		_fail("Power-up pickup placement produced non-finite coordinates")
		return
	if left.distance_to(right) < 6.0 or center.distance_to(left) < 2.5 or center.distance_to(right) < 2.5:
		_fail("Power-up pickups did not spread across the road lanes")
		return
	if not is_equal_approx(left.y, 1.2) or not is_equal_approx(right.y, 1.2) or not is_equal_approx(center.y, 1.2):
		_fail("Power-up pickups did not keep their intended height above the road")
		return
	if GameManager.calculate_powerup_pickup_position(PackedVector3Array(), 0, 0.0) != Vector3.ZERO:
		_fail("Power-up placement did not safely handle an empty route")

func _test_powerup_visual_container() -> void:
	var pickup := PowerupPickup.new()
	pickup.power_type = "shield"
	root.add_child(pickup)
	await process_frame
	if not is_instance_valid(pickup.visual):
		_fail("Power-up pickup did not create its visual container")
		pickup.queue_free()
		return
	for required_part in ["PowerupContainer", "PowerupFace", "PowerupMark", "PowerupName", "PowerupEnergyRing", "PowerupTopGlow"]:
		if pickup.visual.get_node_or_null(required_part) == null:
			_fail("Power-up visual is missing a required component: %s" % required_part)
			pickup.queue_free()
			return
	var mark := pickup.visual.get_node("PowerupMark") as Label3D
	if mark.text != "S" or not is_instance_valid(pickup.power_light):
		_fail("Power-up type marker or colored glow light was not configured")
		pickup.queue_free()
		return
	pickup.queue_free()
	await process_frame

func _test_player_race_progress() -> void:
	var before_line := ArcadeCar.advance_race_progress(12, 2, 48, 9.0)
	if int(before_line["waypoint_index"]) != 12 or int(before_line["laps"]) != 2 or bool(before_line["advanced"]):
		_fail("Race progress advanced before reaching the next waypoint")
		return
	var middle := ArcadeCar.advance_race_progress(12, 2, 48, 2.0)
	if int(middle["waypoint_index"]) != 13 or int(middle["laps"]) != 2 or not bool(middle["advanced"]):
		_fail("Player race progress did not advance at a reached waypoint")
		return
	var finish_line := ArcadeCar.advance_race_progress(47, 2, 48, 1.0)
	if int(finish_line["waypoint_index"]) != 0 or int(finish_line["laps"]) != 3:
		_fail("Player lap counter did not increment when crossing the start/finish waypoint")
		return
	var invalid := ArcadeCar.advance_race_progress(8, 4, 0, 0.0)
	if int(invalid["waypoint_index"]) != 0 or int(invalid["laps"]) != 4:
		_fail("Race progress did not safely handle an empty route")

func _test_best_lap_records() -> void:
	var sanitized: Dictionary = GameManager.sanitize_best_lap_records({"coast": 83.5, "event_sprint": 74, "../bad": 60, "nan": NAN, "negative": -4.0, "too_long": 90000.0, "wrong_type": "fast"})
	if sanitized.size() != 2 or not is_equal_approx(float(sanitized.get("coast", 0.0)), 83.5) or int(sanitized.get("event_sprint", 0.0)) != 74:
		_fail("Per-track best-lap records did not reject malformed or unsafe values")
		return
	var oversized_records: Dictionary = {}
	for index in range(140):
		oversized_records["track_%03d" % index] = 60.0 + float(index)
	var bounded_records := GameManager.sanitize_best_lap_records(oversized_records)
	if bounded_records.size() != 128:
		_fail("Saved best-lap history was not capped at 128 entries")

func _test_split_camera_mapping() -> void:
	if GameManager.resolve_split_camera_index([2, 4], 2) != 0:
		_fail("Split camera mapping did not locate player J2 in a sparse player list")
		return
	if GameManager.resolve_split_camera_index([2, 4], 4) != 1:
		_fail("Split camera mapping did not locate player J4 in a sparse player list")
		return
	if GameManager.resolve_split_camera_index([2, 4], 1) != -1:
		_fail("Split camera mapping returned a camera for a player without a viewport")

func _test_split_camera_speed_framing() -> void:
	var slow_distance := SplitScreenCamera.calculate_speed_follow_distance(0.0, 42.0)
	var fast_distance := SplitScreenCamera.calculate_speed_follow_distance(42.0, 42.0)
	var half_distance := SplitScreenCamera.calculate_speed_follow_distance(21.0, 42.0)
	if not is_equal_approx(slow_distance, 6.5) or not is_equal_approx(fast_distance, 8.5) or not is_equal_approx(half_distance, 7.5):
		_fail("Split-screen chase camera does not widen its view with vehicle speed")
		return
	if not is_equal_approx(SplitScreenCamera.calculate_speed_follow_distance(80.0, 0.0), 6.5) or not is_equal_approx(SplitScreenCamera.calculate_speed_follow_distance(INF, 42.0), 6.5):
		_fail("Split-screen camera did not safely handle invalid speed data")

func _test_split_screen_render_scaling() -> void:
	var two_players := GameManager.calculate_split_render_scale(0.85, 2)
	var four_players := GameManager.calculate_split_render_scale(0.85, 4)
	if not is_equal_approx(two_players, 0.748) or not is_equal_approx(four_players, 0.629):
		_fail("Split-screen render scale does not adapt to the number of active players")
		return
	if GameManager.calculate_split_render_scale(INF, 4) > 0.75 or GameManager.calculate_split_render_scale(2.0, 2) > 0.88:
		_fail("Split-screen render scale did not enforce safe finite limits")

func _test_split_camera_frame_rate_smoothing() -> void:
	var blend_30 := SplitScreenCamera.calculate_follow_blend(1.0 / 30.0, 6.5)
	var blend_60 := SplitScreenCamera.calculate_follow_blend(1.0 / 60.0, 6.5)
	var blend_120 := SplitScreenCamera.calculate_follow_blend(1.0 / 120.0, 6.5)
	var remaining_30 := pow(1.0 - blend_30, 30.0)
	var remaining_60 := pow(1.0 - blend_60, 60.0)
	var remaining_120 := pow(1.0 - blend_120, 120.0)
	if absf(remaining_30 - remaining_60) > 0.001 or absf(remaining_60 - remaining_120) > 0.001:
		_fail("Split-screen camera smoothing changed with frame rate")

	if SplitScreenCamera.calculate_follow_blend(INF, 6.5) != 0.0 or SplitScreenCamera.calculate_follow_blend(0.016, INF) <= 0.0:
		_fail("Non-finite camera frame times or smoothing values were not safely handled")

func _test_controller_identifier_validation() -> void:
	if ControllerManager.sanitize_player_number(5) != -1 or ControllerManager.sanitize_player_number(2.5) != -1 or ControllerManager.sanitize_player_number(4) != 4:
		_fail("Physical controller player-slot validation accepted an invalid value")
		return
	if ControllerManager.sanitize_device_id(-1) != -1 or ControllerManager.sanitize_device_id("3") != -1 or ControllerManager.sanitize_device_id(3) != 3:
		_fail("Physical controller device identifier validation is incorrect")
		return
	var reconciled := ControllerManager.reconcile_slots(
		[{"player": 99, "device_id": 1}, {"player": 2.5, "device_id": 2}, {"player": 2, "device_id": 3}],
		[3],
		{3: "Valid"}
	)
	if reconciled.size() != 1 or int(reconciled[0]["player"]) != 2 or int(reconciled[0]["device_id"]) != 3:
		_fail("Controller reconciliation did not discard malformed saved slot assignments")

func _test_vehicle_customization_sanitization() -> void:
	var config := VehicleCustomization.new()
	config.paint_color = Color(INF, -4.0, 2.0, NAN)
	config.wheel_color = Color(-2.0, 0.5, 4.0, 1.5)
	config.accent_color = Color(2.0, -1.0, 0.4, 1.0)
	config.neon_color = Color(NAN, 0.0, 0.0, 1.0)
	config.vinyl_color = Color(0.1, 0.2, 0.3, INF)
	config.paint_metallic = INF
	config.ride_height = -5.0
	config.wheel_scale = 8.0
	config.vehicle_class = 99
	config.window_tint = -5
	config.sanitize()
	if config.paint_color != Color(0.04, 0.48, 0.88) or config.neon_color != Color("#20d8ff"):
		_fail("Non-finite customization colors did not use safe defaults")
		return
	if config.wheel_color != Color(0.0, 0.5, 1.0, 1.0) or config.accent_color != Color(1.0, 0.0, 0.4, 1.0):
		_fail("Customization color channels were not clamped to valid ranges")
		return
	if not is_equal_approx(config.paint_metallic, 0.45) or not is_equal_approx(config.ride_height, -0.1) or not is_equal_approx(config.wheel_scale, 1.2):
		_fail("Customization numeric settings were not safely bounded")
		return
	if config.vehicle_class != 9 or config.window_tint != 0:
		_fail("Customization style indices were not clamped")
		return

	var customization := VehicleCustomization.new()
	customization.paint_metallic = INF
	customization.paint_roughness = -5.0
	customization.ride_height = 8.0
	customization.wheel_scale = 0.1
	customization.vehicle_class = 99
	customization.window_tint = -2
	customization.spoiler_style = 99
	var copy := customization.duplicate_for_editing()
	if not is_equal_approx(copy.paint_metallic, 0.45) or not is_equal_approx(copy.paint_roughness, 0.0):
		_fail("Vehicle paint material values were not sanitized")
		return
	if not is_equal_approx(copy.ride_height, 0.5) or not is_equal_approx(copy.wheel_scale, 0.85):
		_fail("Vehicle ride height or wheel scale escaped its safe range")
		return
	if copy.vehicle_class != 9 or copy.window_tint < 0 or copy.window_tint > 3 or copy.spoiler_style != 3:
		_fail("Vehicle customization style indices were not clamped")
		return
	if VehicleCustomization.sanitize_style_index("invalid", 3, 1) != 1:
		_fail("Invalid vehicle style type did not use its safe fallback")

func _test_career_event_win_limits() -> void:
	if CareerProgression.sanitize_counter("20", 7, 10) != 7 or CareerProgression.sanitize_counter(99, -5, 10) != 10:
		_fail("Career counters did not safely normalize malformed fallbacks and upper bounds")
		return
	var oversized: Dictionary = {}
	for index in range(140):
		oversized["event_%03d" % index] = 1
	var safe_wins := CareerProgression.new()
	var sanitized := safe_wins.sanitize_event_wins(oversized)
	if sanitized.size() != 128:
		_fail("Career event win history was not bounded to a safe number of entries")
		return
	if not CareerProgression.should_record_event_win(sanitized, "event_000") or CareerProgression.should_record_event_win(sanitized, "new_event") or CareerProgression.should_record_event_win(sanitized, "../unsafe"):
		_fail("Career event wins exceeded the 128-key cap or rejected an existing event")

func _test_career_counter_sanitization() -> void:
	if CareerProgression.sanitize_counter(-5) != 0 or CareerProgression.sanitize_counter(2000000000) != 1000000000:
		_fail("Career counters were not clamped to their persistent safe range")
		return
	if CareerProgression.sanitize_counter(3.5, 7) != 7 or CareerProgression.sanitize_level(0) != 1 or CareerProgression.sanitize_level(2000000) != 1000000:
		_fail("Career level or counter type validation failed")

func _test_game_configuration_sanitization() -> void:
	if GameManager.sanitize_weather_id(" RAIN ") != "rain" or GameManager.sanitize_weather_id("unknown") != "clear":
		_fail("Saved weather identifiers were not normalized to supported presets")
		return
	if GameManager.sanitize_lap_target(0) != 1 or GameManager.sanitize_lap_target(50) != 20 or GameManager.sanitize_lap_target(2.5) != 3:
		_fail("Race lap count was not bounded or type-checked")
		return
	if GameManager.sanitize_lap_target("invalid", -5) != 1 or GameManager.sanitize_lap_target(null, 50) != 20:
		_fail("Invalid race lap fallbacks were not clamped to the supported range")
		return
	if GameManager.format_race_time(INF) != "00:00.00" or GameManager.format_race_time(NAN) != "00:00.00":
		_fail("Race timer did not safely handle non-finite saved or runtime values")


func _test_track_surface_visuals() -> void:
	var builder := TrackBuilder.new()
	root.add_child(builder)
	var route := builder.build({
		"layout": "metro",
		"biome": "city",
		"weather": "rain",
		"road": Color("#303943"),
		"barrier": Color("#d94c4c"),
		"ground": Color("#303b32")
	})
	var asphalt := builder.get_node_or_null("ContinuousAsphaltSurface") as MeshInstance3D
	if route.size() != TrackBuilder.POINT_COUNT or asphalt == null:
		_fail("Track builder did not create the continuous asphalt surface")
		builder.queue_free()
		return
	if asphalt.mesh == null or asphalt.mesh.get_surface_count() != 1:
		_fail("Continuous asphalt surface did not produce a valid single mesh")
		builder.queue_free()
		return
	var vertices: PackedVector3Array = asphalt.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if vertices.size() < TrackBuilder.POINT_COUNT * 6:
		_fail("Continuous asphalt surface is missing road vertices")
		builder.queue_free()
		return
	var asphalt_material := asphalt.material_override as ShaderMaterial
	if asphalt_material == null or not is_equal_approx(float(asphalt_material.get_shader_parameter("wetness")), 0.82):
		_fail("Rain weather did not apply the wet asphalt material profile")
		builder.queue_free()
		return
	var red_kerbs := builder.get_node_or_null("RedRacingKerbs") as MultiMeshInstance3D
	var white_kerbs := builder.get_node_or_null("WhiteRacingKerbs") as MultiMeshInstance3D
	if red_kerbs == null or white_kerbs == null or red_kerbs.multimesh == null or white_kerbs.multimesh == null or red_kerbs.multimesh.instance_count == 0 or white_kerbs.multimesh.instance_count == 0:
		_fail("Track must generate alternating red and white racing kerbs with MultiMesh")
		builder.queue_free()
		return
	builder.queue_free()
	await process_frame

func _fail(message: String) -> void:
	test_failed = true
	push_error(message)
