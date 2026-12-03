extends SceneTree

func _initialize() -> void:
	var config := ConfigFile.new()
	var error := config.load("res://export_presets.cfg")
	if error != OK:
		push_error("Android export preset could not be loaded: %s" % error_string(error))
		quit(1)
		return
	if str(config.get_value("preset.0", "platform", "")) != "Android":
		push_error("Preset 0 is not an Android preset")
		quit(1)
		return
	var options := "preset.0.options"
	var required := {
		"package/unique_name": "com.jgblur.racing",
		"package/name": "JG Blur Racing",
		"package/show_in_android_tv": true,
		"permissions/internet": true,
		"permissions/access_network_state": true,
		"permissions/access_wifi_state": true,
		"architectures/armeabi-v7a": true,
		"architectures/arm64-v8a": true,
		"version/minimum_sdk": 23,
		"version/target_sdk": 35,
		"screen/orientation": 0
	}
	for key in required:
		if config.get_value(options, key, null) != required[key]:
			push_error("Android export preset option is missing or incorrect: %s" % key)
			quit(1)
			return
	print("JG Blur Racing Android-only export preset tests: PASS")
	quit(0)
