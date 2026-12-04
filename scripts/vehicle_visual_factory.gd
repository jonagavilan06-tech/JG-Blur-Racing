extends RefCounted
class_name VehicleVisualFactory
## Modelo nuevo del coche. El eje delantero es SIEMPRE -Z local.
## La física, el movimiento, la IA y los controles permanecen en ArcadeCar.

static func build(vehicle: Node3D, enable_headlights: bool) -> Dictionary:
	var paint := _material(Color("#087fd1"), 0.72, 0.22)
	paint.clearcoat_enabled = true
	paint.clearcoat = 0.88
	paint.clearcoat_roughness = 0.12
	var carbon := _material(Color("#101820"), 0.58, 0.28)
	var glass := _material(Color("#07131f"), 0.42, 0.12)
	var metal := _material(Color("#b8c7d5"), 0.9, 0.18)
	var rubber := _material(Color("#090c11"), 0.0, 0.88)
	var red := _emissive(Color("#ff203d"), 2.1)
	var white := _emissive(Color("#e6f5ff"), 3.0)
	var cyan := _emissive(Color("#16dfff"), 1.6)

	# Carrocería baja, ancha y con morro claramente apuntando a -Z.
	var body := MeshInstance3D.new()
	body.name = "OriginalPlaceholderBody"
	body.mesh = _body_mesh()
	body.material_override = paint
	body.position.y = 0.45
	body.set_meta("base_position_y", body.position.y)
	vehicle.add_child(body)
	_add_sphere(body, "Headlight", Vector3(-0.58, 0.08, -1.92), Vector3(0.42, 0.12, 0.07), white)
	_add_sphere(body, "HeadlightRight", Vector3(0.58, 0.08, -1.92), Vector3(0.42, 0.12, 0.07), white)

	# Cabina compacta y acristalada; el parabrisas delantero está en -Z.
	var cabin := MeshInstance3D.new()
	cabin.name = "Cabin"
	var cabin_mesh := SphereMesh.new()
	cabin_mesh.radius = 1.0
	cabin_mesh.height = 2.0
	cabin_mesh.radial_segments = 24
	cabin_mesh.rings = 12
	cabin.mesh = cabin_mesh
	cabin.scale = Vector3(0.72, 0.29, 0.82)
	cabin.position = Vector3(0.0, 1.0, -0.12)
	cabin.material_override = glass
	vehicle.add_child(cabin)

	_add_box(vehicle, "SculptedCabinRoof", Vector3(0.0, 1.245, -0.02), Vector3(1.05, 0.075, 0.86), paint)
	_add_box(vehicle, "HoodPanel", Vector3(0.0, 0.735, -1.12), Vector3(1.34, 0.045, 0.92), paint)
	_add_box(vehicle, "RearDeckPanel", Vector3(0.0, 0.70, 1.25), Vector3(1.34, 0.055, 0.66), paint)

	# Parabrisas inclinado y luneta trasera, separados de la pintura.
	_add_panel(vehicle, "FrontWindshield", PackedVector3Array([
		Vector3(-0.64, 0.76, -0.78), Vector3(0.64, 0.76, -0.78),
		Vector3(0.48, 1.19, -0.34), Vector3(-0.48, 1.19, -0.34)
	]), glass)
	_add_panel(vehicle, "RearWindow", PackedVector3Array([
		Vector3(-0.48, 1.19, 0.40), Vector3(0.48, 1.19, 0.40),
		Vector3(0.65, 0.76, 0.83), Vector3(-0.65, 0.76, 0.83)
	]), glass)
	for side in [-1.0, 1.0]:
		_add_panel(vehicle, "SideGlass", PackedVector3Array([
			Vector3(side * 0.76, 0.78, -0.55), Vector3(side * 0.76, 0.78, 0.55),
			Vector3(side * 0.68, 1.13, 0.38), Vector3(side * 0.68, 1.13, -0.30)
		]), glass)
		_add_box(vehicle, "SideSkirt", Vector3(side * 0.91, 0.20, 0.0), Vector3(0.13, 0.16, 2.55), carbon)
		_add_box(vehicle, "MirrorStem", Vector3(side * 0.82, 0.83, -0.55), Vector3(0.16, 0.07, 0.18), carbon)
		_add_sphere(vehicle, "SideMirror", Vector3(side * 0.91, 0.89, -0.55), Vector3(0.19, 0.12, 0.24), paint)

	# Ruedas: cuatro posiciones simétricas y llantas metálicas.
	for side in [-1.0, 1.0]:
		for axle_z in [-1.22, 1.22]:
			var wheel := MeshInstance3D.new()
			wheel.name = "Wheel_%s_%s" % [str(side), str(axle_z)]
			var tire := CylinderMesh.new()
			tire.top_radius = 0.43
			tire.bottom_radius = 0.43
			tire.height = 0.30
			tire.radial_segments = 24
			wheel.mesh = tire
			wheel.rotation_degrees.z = 90.0
			wheel.position = Vector3(side * 0.99, 0.25, axle_z)
			wheel.material_override = rubber
			vehicle.add_child(wheel)
			var rim := MeshInstance3D.new()
			rim.name = "AlloyRim"
			var rim_mesh := CylinderMesh.new()
			rim_mesh.top_radius = 0.255
			rim_mesh.bottom_radius = 0.255
			rim_mesh.height = 0.315
			rim_mesh.radial_segments = 20
			rim.mesh = rim_mesh
			rim.rotation_degrees.z = 90.0
			rim.material_override = metal
			wheel.add_child(rim)
			for spoke_index in range(5):
				var spoke := MeshInstance3D.new()
				spoke.name = "RimSpoke"
				var spoke_mesh := BoxMesh.new()
				spoke_mesh.size = Vector3(0.055, 0.065, 0.34)
				spoke.mesh = spoke_mesh
				spoke.position = Vector3(0.0, 0.0, 0.0)
				spoke.rotation.z = TAU * float(spoke_index) / 5.0
				spoke.material_override = metal
				wheel.add_child(spoke)
			var caliper := _box_node("BrakeCaliper", Vector3(-0.20, 0.15, 0.0), Vector3(0.15, 0.12, 0.20), _material(Color("#d93442"), 0.3, 0.32))
			wheel.add_child(caliper)

	# Nariz, entradas de aire y splitter: todos delante, sobre -Z.
	_add_box(vehicle, "FrontBumperTrim", Vector3(0.0, 0.245, -1.96), Vector3(1.82, 0.18, 0.16), carbon)
	_add_box(vehicle, "FrontFascia", Vector3(0.0, 0.31, -2.015), Vector3(1.42, 0.15, 0.08), carbon)
	_add_box(vehicle, "FrontSplitter", Vector3(0.0, 0.13, -2.04), Vector3(2.02, 0.055, 0.34), carbon)
	_add_box(vehicle, "FrontGrille", Vector3(0.0, 0.36, -2.015), Vector3(0.72, 0.12, 0.035), carbon)
	_add_box(vehicle, "RearDiffuser", Vector3(0.0, 0.14, 1.97), Vector3(1.7, 0.14, 0.25), carbon)

	# Luces: delanteras en Z negativo; traseras en Z positivo.
	for side in [-1.0, 1.0]:
		_add_box(vehicle, "HeadlightLens", Vector3(side * 0.61, 0.57, -1.88), Vector3(0.42, 0.10, 0.055), white)
		_add_box(vehicle, "TaillightLens", Vector3(side * 0.61, 0.54, 1.88), Vector3(0.43, 0.10, 0.055), red)
		_add_box(vehicle, "HoodVent", Vector3(side * 0.32, 0.77, -1.18), Vector3(0.18, 0.025, 0.42), carbon)

	var lights: Array[SpotLight3D] = []
	if enable_headlights:
		for side in [-1.0, 1.0]:
			var beam := SpotLight3D.new()
			beam.name = "ForwardHeadlightBeam"
			beam.position = Vector3(side * 0.61, 0.59, -1.91)
			beam.rotation = Vector3.ZERO
			beam.light_color = Color("#dceeff")
			beam.light_energy = 5.2
			beam.spot_range = 55.0
			beam.spot_angle = 42.0
			beam.shadow_enabled = false
			vehicle.add_child(beam)
			lights.append(beam)

	# Elementos configurables conservan los nombres que usa el garaje.
	var kit := Node3D.new()
	kit.name = "BodyKit"
	vehicle.add_child(kit)
	var front := _sphere_node("FrontBumper", Vector3(0.0, 0.20, -1.98), Vector3(2.0, 0.20, 0.26), cyan)
	kit.add_child(front)
	var rear := _sphere_node("RearBumper", Vector3(0.0, 0.20, 1.98), Vector3(2.0, 0.20, 0.26), cyan)
	kit.add_child(rear)
	var skirts := Node3D.new()
	skirts.name = "SideSkirts"
	kit.add_child(skirts)
	for side in [-1.0, 1.0]:
		skirts.add_child(_box_node("Skirt", Vector3(side * 0.98, 0.13, 0.0), Vector3(0.12, 0.18, 2.55), cyan))
	var spoiler := Node3D.new()
	spoiler.name = "Spoiler"
	kit.add_child(spoiler)
	spoiler.add_child(_box_node("Wing", Vector3(0.0, 1.12, 1.58), Vector3(2.08, 0.11, 0.34), carbon))
	for side in [-0.72, 0.72]:
		spoiler.add_child(_box_node("WingSupport", Vector3(side, 0.88, 1.58), Vector3(0.11, 0.46, 0.12), carbon))
	for side in [-1.0, 1.0]:
		var neon := _box_node("NeonLeft" if side < 0.0 else "NeonRight", Vector3(side * 0.88, 0.13, 0.0), Vector3(0.055, 0.035, 2.5), cyan)
		kit.add_child(neon)
		neon.visible = false
	var hood := _box_node("Hood", Vector3(0.0, 0.79, -1.05), Vector3(1.12, 0.045, 0.85), cyan)
	kit.add_child(hood)
	hood.visible = false

	var style_root := Node3D.new()
	style_root.name = "BodyStyleDetails"
	vehicle.add_child(style_root)
	for style_name in ["StreetRacer", "SupercarLow", "DragSpec"]:
		var style_node := Node3D.new()
		style_node.name = style_name
		style_root.add_child(style_node)
	style_root.get_node("StreetRacer").visible = true
	style_root.get_node("SupercarLow").visible = false
	style_root.get_node("DragSpec").visible = false

	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var collision_box := BoxShape3D.new()
	collision_box.size = Vector3(1.9, 1.1, 3.8)
	collision.shape = collision_box
	collision.position.y = 0.5
	vehicle.add_child(collision)

	return {"headlights": lights, "rear_material": red}


static func _body_mesh() -> ArrayMesh:
	var sections := [
		Vector3(0.56, 0.25, -2.03), Vector3(0.72, 0.34, -1.82),
		Vector3(0.84, 0.43, -1.45), Vector3(0.91, 0.48, -0.95),
		Vector3(0.96, 0.49, -0.35), Vector3(0.96, 0.49, 0.55),
		Vector3(0.91, 0.45, 1.15), Vector3(0.82, 0.38, 1.62),
		Vector3(0.68, 0.29, 1.96)
	]
	var rings: Array[PackedVector3Array] = []
	for section_value in sections:
		var section: Vector3 = section_value
		var w: float = section.x
		var h: float = section.y
		var z: float = section.z
		rings.append(PackedVector3Array([
			Vector3(-w * 0.86, 0.015, z), Vector3(-w, h * 0.35, z),
			Vector3(-w * 0.88, h * 0.82, z), Vector3(-w * 0.58, h, z),
			Vector3(w * 0.58, h, z), Vector3(w * 0.88, h * 0.82, z),
			Vector3(w, h * 0.35, z), Vector3(w * 0.86, 0.015, z)
		]))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for section_index in range(rings.size() - 1):
		var near_ring := rings[section_index]
		var far_ring := rings[section_index + 1]
		for edge in range(near_ring.size()):
			var next_edge := (edge + 1) % near_ring.size()
			# Orden invertido para que las normales apunten hacia fuera.
			surface.add_vertex(near_ring[edge])
			surface.add_vertex(far_ring[next_edge])
			surface.add_vertex(near_ring[next_edge])
			surface.add_vertex(near_ring[edge])
			surface.add_vertex(far_ring[edge])
			surface.add_vertex(far_ring[next_edge])
	# Tapas delantera y trasera: evitan que la malla quede abierta.
	var front_center := Vector3(0.0, 0.22, sections[0].z)
	var rear_center := Vector3(0.0, 0.22, sections[sections.size() - 1].z)
	for edge in range(rings[0].size()):
		var next_edge := (edge + 1) % rings[0].size()
		surface.add_vertex(front_center)
		surface.add_vertex(rings[0][edge])
		surface.add_vertex(rings[0][next_edge])
		var last_ring := rings[rings.size() - 1]
		surface.add_vertex(rear_center)
		surface.add_vertex(last_ring[next_edge])
		surface.add_vertex(last_ring[edge])
	surface.generate_normals()
	return surface.commit()


static func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


static func _emissive(color: Color, energy: float) -> StandardMaterial3D:
	var material := _material(color, 0.0, 0.25)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	return material


static func _box_node(label: String, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	part.mesh = mesh
	part.position = at
	part.material_override = material
	return part


static func _sphere_node(label: String, at: Vector3, dimensions: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 8
	part.mesh = mesh
	part.position = at
	part.scale = dimensions * 0.5
	part.material_override = material
	return part


static func _add_box(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, material: Material) -> void:
	parent.add_child(_box_node(label, at, dimensions, material))


static func _add_sphere(parent: Node3D, label: String, at: Vector3, dimensions: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.name = label
	var mesh := SphereMesh.new()
	mesh.radial_segments = 16
	mesh.rings = 8
	part.mesh = mesh
	part.position = at
	part.scale = dimensions
	part.material_override = material
	parent.add_child(part)


static func _add_panel(parent: Node3D, label: String, corners: PackedVector3Array, material: Material) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.add_vertex(corners[0])
	surface.add_vertex(corners[1])
	surface.add_vertex(corners[2])
	surface.add_vertex(corners[0])
	surface.add_vertex(corners[2])
	surface.add_vertex(corners[3])
	surface.generate_normals()
	var panel := MeshInstance3D.new()
	panel.name = label
	panel.mesh = surface.commit()
	panel.material_override = material
	parent.add_child(panel)
