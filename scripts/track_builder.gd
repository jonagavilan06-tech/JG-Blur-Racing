extends Node3D
class_name TrackBuilder
## Builds compact original low-poly circuits from TrackCatalog data.

const POINT_COUNT := 48

func build(track: Dictionary) -> PackedVector3Array:
	var route := PackedVector3Array()
	var radius_x: float = track.get("radius_x", 36.0)
	var radius_z: float = track.get("radius_z", 48.0)
	var width: float = track.get("width", 18.0)
	for i in range(POINT_COUNT):
		var angle := TAU * float(i) / float(POINT_COUNT)
		route.append(Vector3(sin(angle) * radius_x, 0.0, cos(angle) * radius_z))
	_add_box("Ground", Vector3(0, -0.72, 0), Vector3(170, 0.5, 170), track.get("ground", Color.GREEN))
	for i in range(route.size()):
		var a := route[i]
		var b := route[(i + 1) % route.size()]
		var direction := (b - a).normalized()
		var midpoint := (a + b) * 0.5
		var yaw := atan2(-direction.x, -direction.z)
		var length := a.distance_to(b) + 1.5
		_add_box("Road_%02d" % i, midpoint + Vector3.UP * -0.32, Vector3(width, 0.18, length), track.get("road", Color.DARK_GRAY), yaw)
		var side := Vector3(-direction.z, 0.0, direction.x)
		_add_box("BarrierOuter_%02d" % i, midpoint + side * (width * 0.56) + Vector3.UP * 0.15, Vector3(0.65, 1.1, length), track.get("barrier", Color.RED), yaw)
		_add_box("BarrierInner_%02d" % i, midpoint - side * (width * 0.56) + Vector3.UP * 0.15, Vector3(0.65, 1.1, length), track.get("barrier", Color.RED), yaw)
	_add_box("StartFinish", route[0] + Vector3.UP * -0.19, Vector3(width - 0.5, 0.035, 0.8), Color("#f4f2e8"), -PI * 0.5)
	_build_landmarks(route, track)
	return route

func _build_landmarks(route: PackedVector3Array, track: Dictionary) -> void:
	var biome: String = track.get("biome", "coast")
	for i in range(0, route.size(), 4):
		var p := route[i]
		var outward := Vector3(p.x, 0.0, p.z).normalized()
		var offset := outward * 17.0
		match biome:
			"forest":
				_add_tree(p + offset, 3.0 + float(i % 3))
			"city":
				_add_building(p + offset, 3.0 + float(i % 4))
			"desert":
				_add_rock(p + offset, 2.0 + float(i % 3))
			"alien":
				_add_crystal(p + offset, 3.0 + float(i % 3))
			"space":
				_add_star_pylon(p + offset, 3.0 + float(i % 3))
			_:
				_add_palm(p + offset, 3.5 + float(i % 3))

func _add_tree(at: Vector3, height: float) -> void:
	_add_cylinder(at + Vector3.UP * (height * 0.35), 0.35, height * 0.7, Color("#765037"))
	_add_cone(at + Vector3.UP * (height * 0.9), height * 0.9, Color("#236b39"))

func _add_palm(at: Vector3, height: float) -> void:
	_add_cylinder(at + Vector3.UP * (height * 0.5), 0.22, height, Color("#8d6942"))
	_add_cone(at + Vector3.UP * (height + 0.8), 2.0, Color("#26834d"))

func _add_building(at: Vector3, height: float) -> void:
	_add_box("CityBlock", at + Vector3.UP * (height * 0.5), Vector3(4.0, height, 4.0), Color("#65758c"))

func _add_rock(at: Vector3, height: float) -> void:
	_add_box("DesertRock", at + Vector3.UP * (height * 0.35), Vector3(3.5, height * 0.7, 2.8), Color("#9c6538"))

func _add_crystal(at: Vector3, height: float) -> void:
	_add_cone(at + Vector3.UP * (height * 0.5), height, Color("#b94bd1"))

func _add_star_pylon(at: Vector3, height: float) -> void:
	_add_cylinder(at + Vector3.UP * (height * 0.5), 0.3, height, Color("#5bbcff"))

func _add_box(label: String, at: Vector3, dimensions: Vector3, color: Color, yaw: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.name = label
	body.position = at
	body.rotation.y = yaw
	var mesh := MeshInstance3D.new()
	var shape_mesh := BoxMesh.new()
	shape_mesh.size = dimensions
	mesh.mesh = shape_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	mesh.material_override = material
	body.add_child(mesh)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = dimensions
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _add_cylinder(at: Vector3, radius: float, height: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = height
	mesh.mesh = cylinder
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	add_child(mesh)

func _add_cone(at: Vector3, height: float, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = height * 0.42
	cone.height = height
	mesh.mesh = cone
	mesh.position = at
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	add_child(mesh)
