extends SceneTree

var failures := 0

func _initialize() -> void:
	call_deferred("_run_validation")

func _run_validation() -> void:
	_scan_scripts("res://scripts")
	_scan_scripts("res://addons")
	_scan_scripts("res://tests")
	if failures > 0:
		quit(1)
		return
	var packed_scene := load("res://scenes/main.tscn") as PackedScene
	if packed_scene == null:
		push_error("Main scene could not be loaded")
		quit(1)
		return
	var instance := packed_scene.instantiate()
	if instance == null:
		push_error("Main scene could not be instantiated")
		quit(1)
		return
	root.add_child(instance)
	for _frame in range(5):
		await process_frame
	if not is_instance_valid(instance):
		push_error("Main scene was freed during startup validation")
		quit(1)
		return
	instance.queue_free()
	print("JG Blur Racing strict script and main-scene validation: PASS")
	quit(0)

func _scan_scripts(directory_path: String) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		push_error("Could not open validation directory: %s" % directory_path)
		failures += 1
		return
	directory.list_dir_begin()
	while true:
		var entry := directory.get_next()
		if entry.is_empty():
			break
		if entry.begins_with("."):
			continue
		var full_path := directory_path.path_join(entry)
		if directory.current_is_dir():
			_scan_scripts(full_path)
		elif entry.ends_with(".gd"):
			var script := load(full_path) as Script
			if script == null:
				push_error("GDScript failed to load: %s" % full_path)
				failures += 1
	directory.list_dir_end()
