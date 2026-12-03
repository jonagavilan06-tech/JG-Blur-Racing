extends Spatial

func _ready():
	_build_camera_and_light()
	_build_road()
	_build_car()
	_build_environment_props()

func _build_camera_and_light():
	var camera = Camera.new()
	camera.name = "PrototypeCamera"
	camera.current = true
	camera.translation = Vector3(0, 7, 15)
	add_child(camera)
	camera.look_at(Vector3(0, 0, 0), Vector3.UP)

	var light = DirectionalLight.new()
	light.name = "Sun"
	light.rotation_degrees = Vector3(-48, -25, 0)
	light.light_energy = 1.0
	add_child(light)

func _build_road():
	var road = MeshInstance.new()
	road.name = "Road"
	var road_mesh = CubeMesh.new()
	road_mesh.size = Vector3(14, 0.25, 42)
	road.mesh = road_mesh
	road.translation = Vector3(0, -0.45, 0)
	var road_material = SpatialMaterial.new()
	road_material.albedo_color = Color("#343b45")
	road_material.roughness = 0.86
	road.set_surface_material(0, road_material)
	add_child(road)

	for index in range(9):
		var stripe = MeshInstance.new()
		var stripe_mesh = CubeMesh.new()
		stripe_mesh.size = Vector3(0.16, 0.035, 1.5)
		stripe.mesh = stripe_mesh
		stripe.translation = Vector3(0, -0.29, -18 + index * 4.5)
		var stripe_material = SpatialMaterial.new()
		stripe_material.albedo_color = Color("#e8edf2")
		stripe.set_surface_material(0, stripe_material)
		add_child(stripe)

func _build_car():
	var body = MeshInstance.new()
	body.name = "RoundedCarBody"
	var body_mesh = SphereMesh.new()
	body_mesh.radius = 1.0
	body_mesh.height = 2.0
	body_mesh.radial_segments = 24
	body_mesh.rings = 12
	body.mesh = body_mesh
	body.scale = Vector3(1.0, 0.34, 1.9)
	body.translation = Vector3(0, 0.1, 2.0)
	var paint = SpatialMaterial.new()
	paint.albedo_color = Color("#167cc5")
	paint.metallic = 0.42
	paint.roughness = 0.3
	body.set_surface_material(0, paint)
	add_child(body)

	var cabin = MeshInstance.new()
	cabin.name = "RoundedCabin"
	var cabin_mesh = SphereMesh.new()
	cabin_mesh.radius = 1.0
	cabin_mesh.height = 2.0
	cabin_mesh.radial_segments = 20
	cabin_mesh.rings = 10
	cabin.mesh = cabin_mesh
	cabin.scale = Vector3(0.7, 0.29, 0.78)
	cabin.translation = Vector3(0, 0.65, 1.9)
	var glass = SpatialMaterial.new()
	glass.albedo_color = Color("#173344")
	glass.metallic = 0.25
	glass.roughness = 0.18
	cabin.set_surface_material(0, glass)
	add_child(cabin)

	for side in [-1, 1]:
		for offset in [-1.2, 1.2]:
			var wheel = MeshInstance.new()
			var wheel_mesh = CylinderMesh.new()
			wheel_mesh.top_radius = 0.38
			wheel_mesh.bottom_radius = 0.38
			wheel_mesh.height = 0.28
			wheel.mesh = wheel_mesh
			wheel.rotation_degrees.z = 90
			wheel.translation = Vector3(side * 0.92, -0.05, 2.0 + offset)
			var rubber = SpatialMaterial.new()
			rubber.albedo_color = Color("#17191d")
			wheel.set_surface_material(0, rubber)
			add_child(wheel)

func _build_environment_props():
	for side in [-1, 1]:
		for index in range(5):
			var prop = MeshInstance.new()
			var prop_mesh = SphereMesh.new()
			prop_mesh.radius = 1.0
			prop_mesh.height = 2.0
			prop.mesh = prop_mesh
			prop.scale = Vector3(1.0, 2.0 + float(index % 2), 1.0)
			prop.translation = Vector3(side * 10.0, 1.0, -16.0 + index * 8.0)
			var material = SpatialMaterial.new()
			material.albedo_color = Color("#356b48") if side < 0 else Color("#526276")
			prop.set_surface_material(0, material)
			add_child(prop)
