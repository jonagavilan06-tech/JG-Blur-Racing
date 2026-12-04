extends Node3D
class_name TrackBuilder
## Builds expanded original arcade-racing environments from TrackCatalog data.

const POINT_COUNT := 128

static func _safe_dimension(value: Variant, fallback: float, minimum: float, maximum: float) -> float:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return fallback
	var numeric := float(value)
	if not is_finite(numeric):
		return fallback
	return clampf(numeric, minimum, maximum)

static func sanitize_layout(value: String) -> String:
	var candidate := value.strip_edges().to_lower()
	return candidate if candidate in ["coastal", "forest", "metro", "desert", "alien", "orbital", "mountain", "volcanic", "canyon"] else "coastal"

static func sanitize_weather(value: String) -> String:
	var candidate := value.strip_edges().to_lower()
	return candidate if candidate in ["clear", "mist", "rain", "snow", "sandstorm", "ion_storm", "low_gravity", "night"] else "clear"

static func sanitize_dimensions(track: Dictionary) -> Dictionary:
	return {
		"radius_x": _safe_dimension(track.get("radius_x", 220.0), 220.0, 120.0, 420.0),
		"radius_z": _safe_dimension(track.get("radius_z", 360.0), 360.0, 180.0, 650.0),
		"width": _safe_dimension(track.get("width", 19.0), 19.0, 14.0, 24.0)
	}

static func sanitize_visuals(track: Dictionary) -> Dictionary:
	var safe_track := track.duplicate(true)
	var ground_value: Variant = track.get("ground", Color.GREEN)
	var road_value: Variant = track.get("road", Color.DARK_GRAY)
	var barrier_value: Variant = track.get("barrier", Color.RED)
	safe_track["ground"] = ground_value if typeof(ground_value) == TYPE_COLOR else Color.GREEN
	safe_track["road"] = road_value if typeof(road_value) == TYPE_COLOR else Color.DARK_GRAY
	safe_track["barrier"] = barrier_value if typeof(barrier_value) == TYPE_COLOR else Color.RED
	var biome := str(track.get("biome", "coast")).strip_edges().to_lower()
	var allowed_biomes := ["coast", "forest", "city", "desert", "alien", "space", "mountain", "volcano", "canyon"]
	safe_track["biome"] = biome if biome in allowed_biomes else "coast"
	return safe_track

func _generate_irregular_circuit(radius_x: float, radius_z: float, layout: String) -> PackedVector3Array:
	var route := PackedVector3Array()
	var anchors := PackedVector3Array()
	var shape := [
		Vector2(0.00, -1.00),
		Vector2(0.43, -0.98),
		Vector2(0.80, -0.83),
		Vector2(0.99, -0.52),
		Vector2(0.96, -0.12),
		Vector2(0.79, 0.18),
		Vector2(0.57, 0.36),
		Vector2(0.47, 0.70),
		Vector2(0.19, 0.96),
		Vector2(-0.28, 0.99),
		Vector2(-0.70, 0.80),
		Vector2(-0.98, 0.43),
		Vector2(-0.93, 0.02),
		Vector2(-0.68, -0.34),
		Vector2(-0.49, -0.72),
		Vector2(-0.18, -0.91)
	]
	var biome_scale := 1.0
	match layout:
		"forest": biome_scale = 1.035
		"metro": biome_scale = 0.985
		"desert": biome_scale = 1.02
		"alien", "orbital": biome_scale = 1.045
		"mountain", "volcanic", "canyon": biome_scale = 1.06
	for point in shape:
		anchors.append(Vector3(point.x * radius_x * biome_scale, 0.0, point.y * radius_z * biome_scale))
	var samples_per_section := maxi(4, int(ceil(float(POINT_COUNT) / float(anchors.size()))))
	for section in range(anchors.size()):
		var p0: Vector3 = anchors[(section - 1 + anchors.size()) % anchors.size()]
		var p1: Vector3 = anchors[section]
		var p2: Vector3 = anchors[(section + 1) % anchors.size()]
		var p3: Vector3 = anchors[(section + 2) % anchors.size()]
		for sample in range(samples_per_section):
			var t := float(sample) / float(samples_per_section)
			var t2 := t * t
			var t3 := t2 * t
			var point := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			route_point_guard(point)
			route.append(point)
	return route

func route_point_guard(point: Vector3) -> void:
	# Protege el generador ante valores no finitos sin alterar puntos válidos.
	if not is_finite(point.x) or not is_finite(point.z):
		push_error("El generador de circuito produjo un punto no válido.")

func build(track: Dictionary) -> PackedVector3Array:
	var route := PackedVector3Array()
	var safe_track := sanitize_visuals(track)
	var dimensions := sanitize_dimensions(safe_track)
	var radius_x: float = dimensions["radius_x"]
	var radius_z: float = dimensions["radius_z"]
	var width: float = clampf(float(dimensions["width"]) * 1.15, 20.0, 26.0)
	var layout := sanitize_layout(str(safe_track.get("layout", "coastal")))
	# Trazado inspirado en el generador del código MainGame enviado:
	# segmentos largos, cambios de dirección variados y curvas enlazadas.
	# Se cierra el recorrido para conservar las vueltas, rivales y cronometraje.
	route = _generate_irregular_circuit(radius_x, radius_z, layout)
	var weather := sanitize_weather(str(safe_track.get("weather", "clear")))
	var ground_color: Color = safe_track["ground"]
	if weather == "snow":
		ground_color = Color("#dce7ef")
	var ground_extent := maxf(radius_x, radius_z) * 3.0 + 100.0
	_add_box("Ground", Vector3(0, -0.72, 0), Vector3(ground_extent, 0.5, ground_extent), ground_color)
	_apply_real_ground_material(ground_color, str(safe_track.get("biome", "coast")))
	if str(safe_track.get("biome", "coast")) == "coast":
		_build_coastal_ocean(dimensions)
	_build_continuous_road_surface(route, width, safe_track, weather)
	if str(safe_track.get("biome", "")) == "city" or weather in ["night", "rain"]:
		_build_neon_road_edges(route, width, weather)
	for i in range(route.size()):
		var a := route[i]
		var b := route[(i + 1) % route.size()]
		var direction := (b - a).normalized()
		var midpoint := (a + b) * 0.5
		var side := Vector3(-direction.z, 0.0, direction.x)
		var yaw := atan2(-direction.x, -direction.z)
		var length := a.distance_to(b) + 1.5
		var road_roughness := 0.72
		var road_metallic := 0.0
		var road_color: Color = safe_track["road"]
		if weather == "snow":
			road_color = Color("#b8c5cf")
			road_roughness = 0.42
			road_metallic = 0.12
		if weather == "rain":
			road_roughness = 0.24
			road_metallic = 0.32
		elif weather == "sandstorm":
			road_roughness = 0.88
		elif weather == "ion_storm":
			road_roughness = 0.38
			road_metallic = 0.22
		# The continuous asphalt ribbon below replaces the old overlapping road slabs.
		_add_barrier("BarrierOuter_%02d" % i, midpoint + side * (width * 0.56) + Vector3.UP * 0.15, length, safe_track["barrier"], yaw)
		_add_barrier("BarrierInner_%02d" % i, midpoint - side * (width * 0.56) + Vector3.UP * 0.15, length, safe_track["barrier"], yaw)
		if i % 6 == 0:
			_add_track_reflector(midpoint + side * (width * 0.56) + Vector3.UP * 0.82, safe_track)
			_add_track_reflector(midpoint - side * (width * 0.56) + Vector3.UP * 0.82, safe_track)
	_add_box("StartFinish", route[0] + Vector3.UP * -0.19, Vector3(width - 0.5, 0.035, 0.8), Color("#f4f2e8"), -PI * 0.5)
	_build_start_finish_gate(route, width)
	_build_race_infrastructure(route, width, safe_track)
	# La decoración anterior fue sustituida por los biomas detallados nuevos.
	_build_horizon(route, safe_track, dimensions)
	if str(safe_track.get("biome", "")) == "city":
		_build_secondary_city_skyline(dimensions)
	_build_biome_terrain(route, safe_track, dimensions)
	_build_route_structures(route, width, safe_track)
	_build_real_environment(route, width, safe_track, dimensions)
	_build_real_roadside_details(route, width, safe_track, weather)
	if weather == "night" or str(safe_track.get("biome", "")) in ["city", "space"]:
		_build_roadside_lighting(route, width)
	return route




func _build_coastal_ocean(dimensions: Dictionary) -> void:
	# A broad animated ocean ring surrounds the coastal circuit without covering
	# the beach, roadside props, or the drivable surface.
	var shoreline_radius := maxf(float(dimensions["radius_x"]), float(dimensions["radius_z"])) + 58.0
	var ocean_radius := shoreline_radius + 190.0
	var segments := 96
	var surface_tool := SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(segments):
		var angle_a := TAU * float(index) / float(segments)
		var angle_b := TAU * float(index + 1) / float(segments)
		var inner_a := Vector3(cos(angle_a) * shoreline_radius, -0.405, sin(angle_a) * shoreline_radius)
		var inner_b := Vector3(cos(angle_b) * shoreline_radius, -0.405, sin(angle_b) * shoreline_radius)
		var outer_a := Vector3(cos(angle_a) * ocean_radius, -0.405, sin(angle_a) * ocean_radius)
		var outer_b := Vector3(cos(angle_b) * ocean_radius, -0.405, sin(angle_b) * ocean_radius)
		var color_inner := Color("#36b8c4")
		var color_outer := Color("#17618d")
		surface_tool.set_color(color_inner)
		surface_tool.set_uv(Vector2(float(index) / float(segments), 0.0))
		surface_tool.add_vertex(inner_a)
		surface_tool.set_color(color_outer)
		surface_tool.set_uv(Vector2(float(index + 1) / float(segments), 1.0))
		surface_tool.add_vertex(outer_b)
		surface_tool.set_color(color_outer)
		surface_tool.set_uv(Vector2(float(index) / float(segments), 1.0))
		surface_tool.add_vertex(outer_a)
		surface_tool.set_color(color_inner)
		surface_tool.set_uv(Vector2(float(index) / float(segments), 0.0))
		surface_tool.add_vertex(inner_a)
		surface_tool.set_color(color_inner)
		surface_tool.set_uv(Vector2(float(index + 1) / float(segments), 0.0))
		surface_tool.add_vertex(inner_b)
		surface_tool.set_color(color_outer)
		surface_tool.set_uv(Vector2(float(index + 1) / float(segments), 1.0))
		surface_tool.add_vertex(outer_b)
	surface_tool.generate_normals()
	var ocean := MeshInstance3D.new()
	ocean.name = "CoastalAnimatedOcean"
	ocean.mesh = surface_tool.commit()
	var ocean_shader := Shader.new()
	ocean_shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
void fragment() {
	float swell = sin(UV.x * 118.0 + TIME * 0.42) * 0.025;
	float ripple = sin(UV.y * 82.0 - TIME * 0.31 + UV.x * 24.0) * 0.018;
	float foam = smoothstep(0.965, 1.0, sin(UV.x * 175.0 + UV.y * 36.0 + TIME * 0.55) * 0.5 + 0.5);
	ALBEDO = COLOR.rgb * (0.94 + swell + ripple) + vec3(0.08, 0.16, 0.17) * foam * 0.24;
	ROUGHNESS = 0.22;
	METALLIC = 0.16;
}
"""
	var ocean_material := ShaderMaterial.new()
	ocean_material.shader = ocean_shader
	ocean.material_override = ocean_material
	add_child(ocean)


func _build_continuous_road_surface(route: PackedVector3Array, width: float, track: Dictionary, weather: String) -> void:
	if route.size() < 3:
		return
	var road_color: Color = track.get("road", Color.DARK_GRAY).lightened(0.24)
	if weather == "snow":
		road_color = Color("#9eabb6")
	var wetness := 0.0
	if weather == "rain":
		wetness = 0.82
	elif weather == "mist":
		wetness = 0.18
	elif weather == "night":
		wetness = 0.34
	elif weather == "snow":
		wetness = 0.28
	var surface_tool := SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var accumulated_distance := 0.0
	var previous_center := route[0]
	for index in range(route.size()):
		var previous := route[(index - 1 + route.size()) % route.size()]
		var next := route[(index + 1) % route.size()]
		var tangent := (next - previous).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x).normalized()
		var center := route[index] + Vector3.UP * -0.222
		if index > 0:
			accumulated_distance += previous_center.distance_to(route[index])
		previous_center = route[index]
		var left := center - side * (width * 0.5)
		var right := center + side * (width * 0.5)
		var next_index := (index + 1) % route.size()
		var next_previous := route[(next_index - 1 + route.size()) % route.size()]
		var next_next := route[(next_index + 1) % route.size()]
		var next_tangent := (next_next - next_previous).normalized()
		var next_side := Vector3(-next_tangent.z, 0.0, next_tangent.x).normalized()
		var next_center := route[next_index] + Vector3.UP * -0.222
		var next_left := next_center - next_side * (width * 0.5)
		var next_right := next_center + next_side * (width * 0.5)
		var next_distance := accumulated_distance + center.distance_to(next_center)
		surface_tool.set_uv(Vector2(0.0, accumulated_distance / 5.0))
		surface_tool.add_vertex(left)
		surface_tool.set_uv(Vector2(1.0, accumulated_distance / 5.0))
		surface_tool.add_vertex(right)
		surface_tool.set_uv(Vector2(1.0, next_distance / 5.0))
		surface_tool.add_vertex(next_right)
		surface_tool.set_uv(Vector2(0.0, accumulated_distance / 5.0))
		surface_tool.add_vertex(left)
		surface_tool.set_uv(Vector2(1.0, next_distance / 5.0))
		surface_tool.add_vertex(next_right)
		surface_tool.set_uv(Vector2(0.0, next_distance / 5.0))
		surface_tool.add_vertex(next_left)
	surface_tool.generate_normals()
	var road_instance := MeshInstance3D.new()
	road_instance.name = "ContinuousAsphaltSurface"
	road_instance.mesh = surface_tool.commit()
	# Real CC0 asphalt texture is downloaded by the Android build workflow.
	var asphalt_texture: Texture2D = null
	var asphalt_normal: Texture2D = null
	var asphalt_roughness: Texture2D = null
	var asphalt_texture_path := "res://assets/textures/asphalt_01_diff_1k.jpg"
	var asphalt_normal_path := "res://assets/textures/asphalt_01_nor_gl_1k.png"
	var asphalt_roughness_path := "res://assets/textures/asphalt_01_rough_1k.jpg"
	if ResourceLoader.exists(asphalt_texture_path):
		asphalt_texture = load(asphalt_texture_path) as Texture2D
	if ResourceLoader.exists(asphalt_normal_path):
		asphalt_normal = load(asphalt_normal_path) as Texture2D
	if ResourceLoader.exists(asphalt_roughness_path):
		asphalt_roughness = load(asphalt_roughness_path) as Texture2D
	var asphalt_shader := Shader.new()
	asphalt_shader.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform vec4 asphalt_color : source_color = vec4(0.12, 0.14, 0.17, 1.0);
uniform sampler2D asphalt_texture : source_color, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, repeat_enable;
uniform sampler2D asphalt_roughness : repeat_enable;
uniform bool use_asphalt_texture = false;
uniform bool use_asphalt_normal = false;
uniform bool use_asphalt_roughness = false;
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
float asphalt_hash(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453);
}
void fragment() {
	vec2 fine_uv = floor(UV * vec2(230.0, 420.0));
	vec2 broad_uv = floor(UV * vec2(11.0, 23.0));
	float grain = asphalt_hash(fine_uv);
	float aggregate = asphalt_hash(floor(UV * vec2(74.0, 136.0)));
	float variation = asphalt_hash(broad_uv);
	float surface_value = 0.90 + (grain - 0.5) * 0.105 + (aggregate - 0.5) * 0.055 + (variation - 0.5) * 0.065;
	float wear_noise = asphalt_hash(vec2(floor(UV.y * 1.7), floor(UV.x * 9.0)));
	float tire_left = exp(-pow((UV.x - 0.31) * 38.0, 2.0));
	float tire_right = exp(-pow((UV.x - 0.69) * 38.0, 2.0));
	float rubber_wear = max(tire_left, tire_right) * (0.42 + wear_noise * 0.58);
	float fine_pitting = smoothstep(0.72, 0.98, grain) * 0.035;
	vec3 photographed_asphalt = texture(asphalt_texture, UV * vec2(1.0, 0.20)).rgb;
	vec3 base_surface = asphalt_color.rgb * surface_value;
	if (use_asphalt_texture) {
		base_surface = photographed_asphalt * 0.92;
	}
	ALBEDO = base_surface * (1.0 - rubber_wear * 0.12) - vec3(fine_pitting);
	float cyan_reflection = exp(-pow((UV.x - 0.095) * 25.0, 2.0)) + exp(-pow((UV.x - 0.905) * 25.0, 2.0));
	float magenta_reflection = exp(-pow((UV.x - 0.16) * 31.0, 2.0)) + exp(-pow((UV.x - 0.84) * 31.0, 2.0));
	float reflected_light = 0.35 + 0.65 * sin(UV.y * 0.13 + sin(UV.x * 19.0) * 1.4);
	vec3 wet_neon = vec3(0.015, 0.22, 0.34) * cyan_reflection + vec3(0.28, 0.018, 0.10) * magenta_reflection;
	ALBEDO += wet_neon * max(wetness - 0.12, 0.0) * max(reflected_light, 0.0) * 0.8;
	EMISSION = wet_neon * max(wetness - 0.12, 0.0) * max(reflected_light, 0.0) * 0.45;
	if (use_asphalt_normal) {
		NORMAL_MAP = texture(asphalt_normal, UV * vec2(1.0, 0.20)).rgb;
		NORMAL_MAP_DEPTH = 0.72;
	}
	float material_roughness = use_asphalt_roughness ? texture(asphalt_roughness, UV * vec2(1.0, 0.20)).r : 0.92;
	ROUGHNESS = mix(material_roughness, 0.22, wetness);
	METALLIC = wetness * 0.18;
}
"""
	var road_material := ShaderMaterial.new()
	road_material.shader = asphalt_shader
	road_material.set_shader_parameter("asphalt_color", road_color)
	if asphalt_texture != null:
		road_material.set_shader_parameter("asphalt_texture", asphalt_texture)
		road_material.set_shader_parameter("use_asphalt_texture", true)
	if asphalt_normal != null:
		road_material.set_shader_parameter("asphalt_normal", asphalt_normal)
		road_material.set_shader_parameter("use_asphalt_normal", true)
	if asphalt_roughness != null:
		road_material.set_shader_parameter("asphalt_roughness", asphalt_roughness)
		road_material.set_shader_parameter("use_asphalt_roughness", true)
	road_material.set_shader_parameter("wetness", wetness)
	road_instance.material_override = road_material
	add_child(road_instance)



func _build_neon_road_edges(route: PackedVector3Array, width: float, weather: String) -> void:
	if route.size() < 3:
		return
	var cyan_material := ShaderMaterial.new()
	var neon_shader := Shader.new()
	neon_shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_opaque;
uniform vec4 neon_color : source_color = vec4(0.05, 0.78, 1.0, 1.0);
void fragment() {
	float pulse = 0.78 + 0.22 * sin(UV.y * 2.4 - TIME * 2.6);
	ALBEDO = neon_color.rgb * pulse;
	EMISSION = neon_color.rgb * (1.8 + pulse * 1.2);
}
"""
	cyan_material.shader = neon_shader
	cyan_material.set_shader_parameter("neon_color", Color("#24dfff"))
	var magenta_material := ShaderMaterial.new()
	magenta_material.shader = neon_shader
	magenta_material.set_shader_parameter("neon_color", Color("#ff315f"))
	for direction_value in [-1.0, 1.0]:
		var direction: float = float(direction_value)
		var surface: SurfaceTool = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var distance_along: float = 0.0
		var previous_center: Vector3 = route[0]
		for index in range(route.size()):
			var previous: Vector3 = route[(index - 1 + route.size()) % route.size()]
			var next: Vector3 = route[(index + 1) % route.size()]
			var tangent: Vector3 = (next - previous).normalized()
			var side: Vector3 = Vector3(-tangent.z, 0.0, tangent.x).normalized()
			var center: Vector3 = route[index] + side * direction * (width * 0.485) + Vector3.UP * -0.145
			if index > 0:
				distance_along += previous_center.distance_to(route[index])
			previous_center = route[index]
			var next_index: int = (index + 1) % route.size()
			var next_previous: Vector3 = route[(next_index - 1 + route.size()) % route.size()]
			var next_next: Vector3 = route[(next_index + 1) % route.size()]
			var next_tangent: Vector3 = (next_next - next_previous).normalized()
			var next_side: Vector3 = Vector3(-next_tangent.z, 0.0, next_tangent.x).normalized()
			var next_center: Vector3 = route[next_index] + next_side * direction * (width * 0.485) + Vector3.UP * -0.145
			var edge_width: float = 0.16 if weather != "rain" else 0.20
			var outward: Vector3 = side * direction * edge_width
			var next_outward: Vector3 = next_side * direction * edge_width
			var left: Vector3 = center - outward
			var right: Vector3 = center + outward
			var next_left: Vector3 = next_center - next_outward
			var next_right: Vector3 = next_center + next_outward
			var uv_start: float = distance_along / 4.0
			var uv_end: float = (distance_along + center.distance_to(next_center)) / 4.0
			surface.set_uv(Vector2(0.0, uv_start))
			surface.add_vertex(left)
			surface.set_uv(Vector2(1.0, uv_start))
			surface.add_vertex(right)
			surface.set_uv(Vector2(1.0, uv_end))
			surface.add_vertex(next_right)
			surface.set_uv(Vector2(0.0, uv_start))
			surface.add_vertex(left)
			surface.set_uv(Vector2(1.0, uv_end))
			surface.add_vertex(next_right)
			surface.set_uv(Vector2(0.0, uv_end))
			surface.add_vertex(next_left)
		var neon_mesh: MeshInstance3D = MeshInstance3D.new()
		neon_mesh.name = "NeonWetRoadEdge_Cyan" if direction < 0.0 else "NeonWetRoadEdge_Magenta"
		neon_mesh.mesh = surface.commit()
		neon_mesh.material_override = cyan_material if direction < 0.0 else magenta_material
		add_child(neon_mesh)


func _build_curve_curbs(route: PackedVector3Array, width: float) -> void:
	if route.size() < 4:
		return
	for index in range(route.size()):
		var previous := route[(index - 1 + route.size()) % route.size()]
		var center := route[index]
		var next := route[(index + 1) % route.size()]
		var incoming := (center - previous).normalized()
		var outgoing := (next - center).normalized()
		var turn_strength := incoming.cross(outgoing).y
		if absf(turn_strength) < 0.035:
			continue
		var forward := (next - previous).normalized()
		var side := Vector3(-forward.z, 0.0, forward.x).normalized()
		var outer_side := -signf(turn_strength)
		var midpoint := center + side * outer_side * (width * 0.455) + Vector3.UP * -0.125
		var yaw := atan2(-forward.x, -forward.z)
		var curb_color := Color("#e84b48") if index % 2 == 0 else Color("#f0eee6")
		_add_visual_box("CurveRumbleStrip_%02d" % index, midpoint, Vector3(0.82, 0.11, 5.6), curb_color, yaw)


func _build_horizon(route: PackedVector3Array, track: Dictionary, dimensions: Dictionary) -> void:
	var biome := str(track.get("biome", "coast"))
	var horizon_radius := maxf(float(dimensions["radius_x"]), float(dimensions["radius_z"])) + 62.0
	var feature_count := 48 if biome == "city" else 20
	for index in range(feature_count):
		var angle := TAU * float(index) / float(feature_count)
		var distance_variant := 1.0 + float(index % (6 if biome == "city" else 3)) * (0.105 if biome == "city" else 0.12)
		var at := Vector3(cos(angle) * horizon_radius * distance_variant, 0.0, sin(angle) * horizon_radius * distance_variant)
		var height := (18.0 + float((index * 13) % 48)) if biome == "city" else (13.0 + float((index * 7) % 17))
		match biome:
			"city":
				_add_horizon_building(at, height, index)
			"forest":
				_add_tree(at, height)
			"desert", "canyon":
				_add_cone(at + Vector3.UP * (height * 0.5), height, Color("#8f6046") if biome == "canyon" else Color("#a97943"))
			"mountain":
				_add_snow_pine(at, height)
			"volcano":
				_add_lava_spire(at, height)
			"alien":
				_add_crystal(at, height)
			"space":
				_add_star_pylon(at, height)
			_:
				_add_palm(at, height * 0.62)


func _build_secondary_city_skyline(dimensions: Dictionary) -> void:
	# Segundo anillo de edificios: añade profundidad a la ciudad sin crear
	# cientos de nodos individuales ni afectar la superficie de conducción.
	var radius := maxf(float(dimensions["radius_x"]), float(dimensions["radius_z"])) + 168.0
	var building_mesh := BoxMesh.new()
	building_mesh.size = Vector3.ONE
	var building_material := StandardMaterial3D.new()
	building_material.albedo_color = Color("#17283b")
	building_material.metallic = 0.24
	building_material.roughness = 0.86
	var buildings := _create_multimesh("DistantMetroSkylineBuildings", building_mesh, building_material)
	var window_mesh := BoxMesh.new()
	window_mesh.size = Vector3.ONE
	var window_material := StandardMaterial3D.new()
	window_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	window_material.albedo_color = Color("#62cce8")
	window_material.emission_enabled = true
	window_material.emission = Color("#39bfe9")
	window_material.emission_energy_multiplier = 0.72
	var windows := _create_multimesh("DistantMetroSkylineWindows", window_mesh, window_material)
	var building_transforms: Array[Transform3D] = []
	var window_transforms: Array[Transform3D] = []
	# El anillo interior mantiene los edificios cercanos; el exterior añade
	# una segunda profundidad de rascacielos para que el horizonte no se vea vacío.
	for index in range(56):
		var angle := TAU * float(index) / 56.0
		var is_outer_ring := index >= 32
		var distance := radius + float(index % 4) * 13.0
		if is_outer_ring:
			distance = radius + 285.0 + float(index % 5) * 22.0
		var at := Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		var height := 28.0 + float((index * 17) % 55)
		var building_width := 10.0 + float((index * 7) % 9)
		var building_depth := 10.0 + float((index * 11) % 8)
		if is_outer_ring:
			height = 36.0 + float((index * 19) % 68)
			building_width = 13.0 + float((index * 7) % 12)
			building_depth = 12.0 + float((index * 11) % 11)
		var yaw := angle + PI * 0.5 + float(index % 3) * 0.12
		var basis := Basis(Vector3.UP, yaw)
		building_transforms.append(Transform3D(basis.scaled(Vector3(building_width, height, building_depth)), at + Vector3.UP * (height * 0.5)))
		var floors := maxi(3, int(height / 7.0))
		var columns := maxi(2, int(building_width / 4.5))
		for floor_index in range(floors):
			var window_y := 3.0 + float(floor_index) * (height - 6.0) / float(floors)
			for column in range(columns):
				var window_x := -building_width * 0.5 + (float(column) + 0.5) * building_width / float(columns)
				var window_width := minf(1.0, building_width / float(columns) * 0.48)
				var front_position := at + basis * Vector3(window_x, window_y, building_depth * 0.5 + 0.07)
				var side_position := at + basis * Vector3(building_width * 0.5 + 0.07, window_y, -building_depth * 0.5 + (float(column) + 0.5) * building_depth / float(columns))
				var window_scale := Vector3(window_width, 0.72, 0.10)
				window_transforms.append(Transform3D(basis.scaled(window_scale), front_position))
				window_transforms.append(Transform3D((basis * Basis(Vector3.UP, PI * 0.5)).scaled(Vector3(0.10, 0.72, window_width)), side_position))
	_set_multimesh_transforms(buildings, building_transforms)
	_set_multimesh_transforms(windows, window_transforms)



func _build_biome_terrain(route: PackedVector3Array, track: Dictionary, dimensions: Dictionary) -> void:
	var biome := str(track.get("biome", "coast"))
	var horizon := maxf(float(dimensions["radius_x"]), float(dimensions["radius_z"])) + 92.0
	var peak_count := 14
	for index in range(peak_count):
		var angle := TAU * float(index) / float(peak_count)
		var distance := horizon + float(index % 4) * 15.0
		var base := Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
		var height := 24.0 + float((index * 11) % 27)
		match biome:
			"mountain":
				_add_terrain_peak(base, height * 1.65, Color("#71899b"), Color("#e2edf4"))
			"canyon":
				_add_terrain_mesa(base, height * 1.2, Color("#a85f42"))
			"desert":
				_add_terrain_mesa(base, height * 0.85, Color("#c18a4c"))
			"volcano":
				_add_terrain_peak(base, height * 1.45, Color("#332b30"), Color("#ff6535"))
			"coast":
				_add_terrain_peak(base, height * 0.72, Color("#788d83"), Color("#a9b4a0"))
			"forest":
				_add_terrain_peak(base, height * 0.62, Color("#294a39"), Color("#41634a"))
			_:
				_add_terrain_peak(base, height * 0.55, Color("#393b66"), Color("#7e6cc4"))


func _add_terrain_peak(at: Vector3, height: float, base_color: Color, cap_color: Color) -> void:
	var peak := MeshInstance3D.new()
	peak.name = "DistantTerrainPeak"
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = height * 0.52
	mesh.height = height
	mesh.radial_segments = 7
	mesh.rings = 1
	peak.mesh = mesh
	peak.position = at + Vector3.UP * (height * 0.5 - 1.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = base_color
	material.roughness = 1.0
	peak.material_override = material
	add_child(peak)
	if height > 48.0:
		var cap := MeshInstance3D.new()
		cap.name = "DistantTerrainCap"
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.0
		cap_mesh.bottom_radius = height * 0.17
		cap_mesh.height = height * 0.28
		cap_mesh.radial_segments = 7
		cap.mesh = cap_mesh
		cap.position = at + Vector3.UP * (height * 0.88)
		var cap_material := StandardMaterial3D.new()
		cap_material.albedo_color = cap_color
		cap_material.roughness = 0.96
		cap.material_override = cap_material
		add_child(cap)


func _add_terrain_mesa(at: Vector3, height: float, color: Color) -> void:
	var mesa := MeshInstance3D.new()
	mesa.name = "DistantMesa"
	var mesh := CylinderMesh.new()
	mesh.top_radius = height * 0.28
	mesh.bottom_radius = height * 0.52
	mesh.height = height
	mesh.radial_segments = 6
	mesh.rings = 1
	mesa.mesh = mesh
	mesa.scale = Vector3(1.55, 1.0, 1.15)
	mesa.position = at + Vector3.UP * (height * 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mesa.material_override = material
	add_child(mesa)


func _build_route_structures(route: PackedVector3Array, width: float, track: Dictionary) -> void:
	var biome := str(track.get("biome", "coast"))
	if biome in ["mountain", "canyon", "forest"]:
		_build_tunnel_portal(route, 10, width, Color("#26394a"))
		_build_tunnel_portal(route, 42, width, Color("#26394a"))
	elif biome in ["city", "space", "volcano"]:
		_build_overpass(route, 34, width, Color("#26384b"))


func _build_tunnel_portal(route: PackedVector3Array, index: int, width: float, color: Color) -> void:
	var previous := route[(index - 1 + route.size()) % route.size()]
	var next := route[(index + 1) % route.size()]
	var forward := (next - previous).normalized()
	var side := Vector3(-forward.z, 0.0, forward.x)
	var center := route[index]
	var yaw := atan2(-forward.x, -forward.z)
	var offset := width * 0.5 + 1.35
	for direction in [-1.0, 1.0]:
		_add_visual_box("TunnelPortalPillar", center + side * direction * offset + Vector3.UP * 3.35, Vector3(1.15, 6.7, 1.25), color, yaw)
		_add_visual_box("TunnelPortalFoot", center + side * direction * offset + Vector3.UP * 0.25, Vector3(1.8, 0.5, 2.0), Color("#405367"), yaw)
	_add_visual_box("TunnelPortalHeader", center + Vector3.UP * 6.55, Vector3(width + 4.4, 1.1, 1.4), color, yaw)
	_add_visual_box("TunnelRoof", center - forward * 4.2 + Vector3.UP * 7.0, Vector3(width + 4.4, 0.65, 9.0), Color("#172432"), yaw)
	_add_visual_box("TunnelRoofRib", center - forward * 8.3 + Vector3.UP * 6.7, Vector3(width + 4.4, 0.38, 0.48), Color("#516579"), yaw)
	_add_emissive_box("TunnelPortalStrip", center + Vector3.UP * 6.05, Vector3(width + 3.8, 0.12, 0.16), Color("#20cce9"))


func _build_overpass(route: PackedVector3Array, index: int, width: float, color: Color) -> void:
	var previous := route[(index - 1 + route.size()) % route.size()]
	var next := route[(index + 1) % route.size()]
	var forward := (next - previous).normalized()
	var side := Vector3(-forward.z, 0.0, forward.x)
	var center := route[index]
	var yaw := atan2(-forward.x, -forward.z)
	var span := width + 16.0
	for direction in [-1.0, 1.0]:
		_add_visual_box("OverpassSupport", center + side * direction * (span * 0.43) + Vector3.UP * 4.0, Vector3(1.0, 8.0, 1.2), color, yaw)
	_add_visual_box("OverpassDeck", center + Vector3.UP * 8.0, Vector3(span, 1.1, 7.0), Color("#172637"), yaw)
	_add_visual_box("OverpassEdgeGlow", center + Vector3.UP * 8.62, Vector3(span - 1.0, 0.12, 0.18), Color("#20cce9"), yaw)


func _add_horizon_building(at: Vector3, height: float, index: int) -> void:
	var building := MeshInstance3D.new()
	building.name = "DistantCityTower_%02d" % index
	var mesh := BoxMesh.new()
	mesh.size = Vector3(8.0 + float(index % 3) * 2.0, height, 8.0)
	building.mesh = mesh
	building.position = at + Vector3.UP * (height * 0.5)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#202d42") if index % 2 == 0 else Color("#2b354a")
	material.roughness = 0.88
	building.material_override = material
	add_child(building)
	for row in range(1, mini(5, floori(height / 4.0))):
		var window := MeshInstance3D.new()
		window.name = "DistantTowerWindow"
		var window_mesh := BoxMesh.new()
		window_mesh.size = Vector3(0.42, 0.75, 0.08)
		window.mesh = window_mesh
		window.position = at + Vector3(-2.0 + float(row % 3) * 1.8, float(row) * 3.0, -4.06)
		var window_material := StandardMaterial3D.new()
		window_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		window_material.albedo_color = Color("#48cce8") if (row + index) % 2 == 0 else Color("#ffbd68")
		window_material.emission_enabled = true
		window_material.emission = window_material.albedo_color
		window_material.emission_energy_multiplier = 1.15
		window.material_override = window_material
		add_child(window)

func _build_roadside_lighting(route: PackedVector3Array, width: float) -> void:
	var lamp_path := "res://assets/models/city_street_lamp_lod2.glb"
	var lamp_scene: PackedScene = null
	if ResourceLoader.exists(lamp_path):
		lamp_scene = load(lamp_path) as PackedScene
	for index in range(0, route.size(), 8):
		var previous := route[(index - 1 + route.size()) % route.size()]
		var next := route[(index + 1) % route.size()]
		var forward := (next - previous).normalized()
		var side := Vector3(-forward.z, 0.0, forward.x)
		var center := route[index]
		for direction in [-1.0, 1.0]:
			var base: Vector3 = center + side * float(direction) * (width * 0.72 + 2.8)
			if lamp_scene != null:
				var lamp := lamp_scene.instantiate() as Node3D
				if lamp != null:
					lamp.name = "ImportedCityStreetLamp"
					lamp.position = base
					lamp.rotation.y = atan2(-forward.x, -forward.z)
					lamp.scale = Vector3.ONE * 1.0
					add_child(lamp)
			else:
				_add_visual_box("StreetLightPole", base + Vector3.UP * 3.0, Vector3(0.16, 6.0, 0.16), Color("#26384b"))
				_add_visual_box("StreetLightArm", base + Vector3.UP * 5.7 - forward * 0.65, Vector3(0.14, 0.14, 1.45), Color("#26384b"))
				_add_emissive_box("StreetLightGlow", base + Vector3.UP * 5.58 - forward * 1.15, Vector3(0.72, 0.16, 0.38), Color("#8cecff"))

func _build_start_finish_gate(route: PackedVector3Array, width: float) -> void:
	if route.size() < 2:
		return
	var direction: Vector3 = (route[1] - route[0]).normalized()
	var side: Vector3 = Vector3(-direction.z, 0.0, direction.x)
	var yaw: float = atan2(-direction.x, -direction.z)
	var gate_center: Vector3 = route[0]
	var post_offset: float = width * 0.5 + 1.05
	var post_material: Color = Color("#182b3c")
	_add_visual_box("StartGateLeft", gate_center + side * post_offset + Vector3.UP * 2.5, Vector3(0.42, 5.0, 0.5), post_material, yaw)
	_add_visual_box("StartGateRight", gate_center - side * post_offset + Vector3.UP * 2.5, Vector3(0.42, 5.0, 0.5), post_material, yaw)
	_add_visual_box("StartGateHeader", gate_center + Vector3.UP * 5.0, Vector3(width + 2.5, 0.58, 0.62), Color("#101c2a"), yaw)
	_add_visual_box("StartGateAccent", gate_center + Vector3.UP * 4.62, Vector3(width + 2.25, 0.10, 0.68), Color("#19c8ed"), yaw)
	_add_visual_box("StartGateDisplay", gate_center + Vector3.UP * 5.48, Vector3(width * 0.62, 0.62, 0.12), Color("#07121e"), yaw)
	var gate_label := Label3D.new()
	gate_label.name = "StartGateLabel"
	gate_label.text = "JG  RACING"
	gate_label.font_size = 48
	gate_label.pixel_size = 0.01
	gate_label.outline_size = 8
	gate_label.modulate = Color("#eafaff")
	gate_label.position = gate_center + Vector3.UP * 5.31 + direction * 0.38
	gate_label.rotation.y = yaw
	add_child(gate_label)
	for index in range(8):
		var light_color: Color = Color("#25d9ff") if index % 2 == 0 else Color("#ff4056")
		var light_x: float = -width * 0.29 + float(index) * width * 0.58 / 7.0
		_add_emissive_box("StartGateLight", gate_center + side * light_x + Vector3.UP * 5.02, Vector3(0.22, 0.20, 0.10), light_color)


func _build_race_infrastructure(route: PackedVector3Array, width: float, track: Dictionary) -> void:
	if route.size() < 32:
		return
	# Four original overhead gantries break up the horizon and make the circuit feel larger.
	for index in [12, 28, 44, 60]:
		var previous := route[(index - 1 + route.size()) % route.size()]
		var next := route[(index + 1) % route.size()]
		var forward := (next - previous).normalized()
		var side := Vector3(-forward.z, 0.0, forward.x)
		var center := route[index]
		var yaw := atan2(-forward.x, -forward.z)
		var support_offset := width * 0.5 + 2.0
		for direction in [-1.0, 1.0]:
			_add_visual_box("CircuitGantrySupport", center + side * direction * support_offset + Vector3.UP * 3.1, Vector3(0.48, 6.2, 0.58), Color("#182a3d"), yaw)
			_add_visual_box("CircuitGantryFoot", center + side * direction * support_offset + Vector3.UP * 0.22, Vector3(1.35, 0.34, 1.2), Color("#30465c"), yaw)
		_add_visual_box("CircuitGantryBeam", center + Vector3.UP * 6.0, Vector3(width + 4.8, 0.72, 0.72), Color("#101d2b"), yaw)
		_add_visual_box("CircuitGantryStripe", center + Vector3.UP * 5.54, Vector3(width + 4.5, 0.12, 0.78), Color("#19c8ed"), yaw)
		for light_index in range(9):
			var light_x := -width * 0.42 + float(light_index) * width * 0.105
			var light_color := Color("#25d9ff") if light_index % 2 == 0 else Color("#ff4056")
			_add_emissive_box("GantrySignal", center + side * light_x + Vector3.UP * 6.05, Vector3(0.34, 0.18, 0.10), light_color)
	# Grandstands are placed well outside the barriers, never on the racing surface.
	for index in [20, 52]:
		_build_track_grandstand(route, index, width, track)


func _build_track_grandstand(route: PackedVector3Array, index: int, width: float, track: Dictionary) -> void:
	var previous := route[(index - 1 + route.size()) % route.size()]
	var next := route[(index + 1) % route.size()]
	var forward := (next - previous).normalized()
	var side := Vector3(-forward.z, 0.0, forward.x)
	var yaw := atan2(-forward.x, -forward.z)
	var center := route[index] + side * (width * 0.5 + 10.5)
	var frame_color := Color("#26384b")
	var seat_colors := [Color("#e34455"), Color("#e8edf2"), Color("#27b9d7")]
	_add_visual_box("GrandstandBase", center + Vector3.UP * 0.35, Vector3(13.0, 0.7, 5.6), Color("#182432"), yaw)
	for row in range(4):
		var row_height := 0.75 + float(row) * 0.48
		var row_depth := -1.7 + float(row) * 1.05
		_add_visual_box("GrandstandSeatRow", center + Vector3(0.0, row_height, row_depth), Vector3(12.0, 0.22, 0.72), seat_colors[row % seat_colors.size()], yaw)
		_add_visual_box("GrandstandRiser", center + Vector3(0.0, row_height - 0.24, row_depth + 0.34), Vector3(12.0, 0.42, 0.18), frame_color, yaw)
	_add_visual_box("GrandstandRoof", center + Vector3.UP * 3.25 + Vector3(0.0, 0.0, 0.1), Vector3(13.8, 0.34, 6.8), Color("#111d2b"), yaw)
	_add_visual_box("GrandstandRoofAccent", center + Vector3.UP * 3.05 + Vector3(0.0, 0.0, -3.1), Vector3(13.4, 0.12, 0.16), Color("#20cce9"), yaw)
	for support_x in [-5.8, 5.8]:
		_add_visual_box("GrandstandRoofPost", center + Vector3(support_x, 1.75, 2.45), Vector3(0.28, 3.2, 0.28), frame_color, yaw)
	_add_emissive_box("GrandstandSignGlow", center + Vector3(0.0, 2.35, -2.95), Vector3(4.8, 0.46, 0.12), Color("#20cce9"))


func _add_barrier(label: String, at: Vector3, length: float, color: Color, yaw: float) -> void:
	var barrier := StaticBody3D.new()
	barrier.name = label
	barrier.position = at
	barrier.rotation.y = yaw
	var guardrail_path := "res://assets/models/guardrail_section_lod2.glb"
	var guardrail_scene: PackedScene = null
	if ResourceLoader.exists(guardrail_path):
		guardrail_scene = load(guardrail_path) as PackedScene
	if guardrail_scene != null:
		var guardrail := guardrail_scene.instantiate() as Node3D
		if guardrail != null:
			guardrail.name = "ImportedCC0Guardrail"
			guardrail.rotation.y = PI * 0.5
			guardrail.scale = Vector3(length / 4.32, 1.0, 1.0)
			guardrail.position.x = -length * 0.5
			barrier.add_child(guardrail)
	else:
		var visual := MeshInstance3D.new()
		visual.name = "RoundedRail"
		var rail := CapsuleMesh.new()
		rail.radius = 0.34
		rail.height = maxf(length, 0.7)
		rail.radial_segments = 10
		rail.rings = 4
		visual.mesh = rail
		visual.rotation.x = PI * 0.5
		visual.scale = Vector3(1.0, 1.0, 1.45)
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.48
		material.metallic = 0.12
		visual.material_override = material
		barrier.add_child(visual)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.68, 1.1, length)
	collision.shape = shape
	barrier.add_child(collision)
	add_child(barrier)

func _add_track_reflector(at: Vector3, track: Dictionary) -> void:
	var post := MeshInstance3D.new()
	post.name = "TrackReflector"
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.075
	post_mesh.bottom_radius = 0.11
	post_mesh.height = 0.48
	post_mesh.radial_segments = 8
	post.mesh = post_mesh
	post.position = at
	var post_material := StandardMaterial3D.new()
	post_material.albedo_color = track.get("barrier", Color.RED).lightened(0.18)
	post_material.roughness = 0.42
	post.material_override = post_material
	add_child(post)
	var lens := MeshInstance3D.new()
	lens.name = "ReflectorLens"
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 0.095
	lens_mesh.height = 0.19
	lens_mesh.radial_segments = 10
	lens_mesh.rings = 6
	lens.mesh = lens_mesh
	lens.position = at + Vector3.UP * 0.08
	var lens_material := StandardMaterial3D.new()
	lens_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_material.albedo_color = Color("#dff8ff")
	lens_material.emission_enabled = true
	lens_material.emission = Color("#b9edff")
	lens_material.emission_energy_multiplier = 1.1
	lens.material_override = lens_material
	add_child(lens)

func _build_landmarks(route: PackedVector3Array, track: Dictionary) -> void:
	var biome: String = track.get("biome", "coast")
	# Populate both sides of the circuit so the track does not look empty.
	for i in range(0, route.size(), 3):
		var p := route[i]
		var outward := Vector3(p.x, 0.0, p.z).normalized()
		var lateral := Vector3(-outward.z, 0.0, outward.x)
		for side in [-1.0, 1.0]:
			var offset: Vector3 = outward * 24.0 + lateral * side * 9.0
			var landmark_position: Vector3 = p + offset
			var height_variant := 3.0 + float(posmod(i + int(side * 2.0), 3))
			match biome:
				"forest":
					_add_tree(landmark_position, height_variant)
				"city":
					_add_building(landmark_position, height_variant)
				"desert":
					_add_rock(landmark_position, 2.0 + float(i % 3))
				"alien":
					_add_crystal(landmark_position, height_variant)
				"space":
					_add_star_pylon(landmark_position, height_variant)
				"mountain":
					_add_snow_pine(landmark_position, 4.0 + float(i % 3))
				"volcano":
					_add_lava_spire(landmark_position, 3.5 + float(i % 3))
				"canyon":
					_add_canyon_arch(landmark_position, 4.0 + float(i % 3))
				_:
					_add_palm(landmark_position, 3.5 + float(i % 3))

func _add_snow_pine(at: Vector3, height: float) -> void:
	_add_cylinder(at + Vector3.UP * (height * 0.28), 0.24, height * 0.56, Color("#5b514b"))
	_add_cone(at + Vector3.UP * (height * 0.72), height * 0.82, Color("#dce8f0"))
	_add_cone(at + Vector3.UP * (height * 0.52), height * 0.62, Color("#8eafc4"))

func _add_lava_spire(at: Vector3, height: float) -> void:
	_add_cone(at + Vector3.UP * (height * 0.5), height, Color("#30282c"))
	_add_emissive_box("LavaVein", at + Vector3(0.0, height * 0.42, 0.0), Vector3(0.18, height * 0.55, 0.22), Color("#ff5529"))

func _add_canyon_arch(at: Vector3, height: float) -> void:
	_add_cylinder(at + Vector3(-2.0, height * 0.5, 0.0), 0.55, height, Color("#9c573e"))
	_add_cylinder(at + Vector3(2.0, height * 0.5, 0.0), 0.55, height, Color("#ad6345"))
	var crown := MeshInstance3D.new()
	crown.name = "CanyonArchCrown"
	var crown_mesh := SphereMesh.new()
	crown_mesh.radial_segments = 16
	crown_mesh.rings = 8
	crown.mesh = crown_mesh
	crown.scale = Vector3(2.55, 0.5, 0.75)
	crown.position = at + Vector3(0.0, height, 0.0)
	var crown_material := StandardMaterial3D.new()
	crown_material.albedo_color = Color("#b9754f")
	crown_material.roughness = 0.86
	crown.material_override = crown_material
	add_child(crown)

func _add_tree(at: Vector3, height: float) -> void:
	_add_cylinder(at + Vector3.UP * (height * 0.35), 0.35, height * 0.7, Color("#765037"))
	_add_cone(at + Vector3.UP * (height * 0.52), height * 0.68, Color("#1d5733"))
	_add_cone(at + Vector3.UP * (height * 0.76), height * 0.62, Color("#287744"))
	_add_cone(at + Vector3.UP * (height * 0.98), height * 0.48, Color("#378c4d"))

func _add_palm(at: Vector3, height: float) -> void:
	_add_cylinder(at + Vector3.UP * (height * 0.5), 0.22, height, Color("#8d6942"))
	_add_cone(at + Vector3.UP * (height + 0.8), 2.0, Color("#26834d"))

func _add_building(at: Vector3, height: float) -> void:
	_add_box("CityBlock", at + Vector3.UP * (height * 0.5), Vector3(4.0, height, 4.0), Color("#35445b"))
	var window_colors := [Color("#35d9f2"), Color("#ffb347"), Color("#b77cff")]
	var rows := maxi(1, floori(height / 1.35))
	for row in range(rows):
		var y := 0.55 + float(row) * 1.15
		for column in range(3):
			var x := -1.25 + float(column) * 1.25
			var glow: Color = window_colors[(row + column) % window_colors.size()]
			_add_emissive_box("CityWindow", at + Vector3(x, y, -2.035), Vector3(0.48, 0.48, 0.045), glow)
			if column < 2:
				_add_emissive_box("CitySideWindow", at + Vector3(2.035, y, -0.75 + float(column) * 1.5), Vector3(0.045, 0.48, 0.48), glow)
	_add_emissive_box("CityRoofSign", at + Vector3(0, height + 0.12, -1.2), Vector3(1.8, 0.12, 0.12), Color("#23cce8"))

func _add_emissive_box(label: String, at: Vector3, dimensions: Vector3, color: Color) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = label
	mesh_instance.position = at
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.8
	mesh_instance.material_override = material
	add_child(mesh_instance)

func _add_rock(at: Vector3, height: float) -> void:
	var rock := MeshInstance3D.new()
	rock.name = "DesertRock"
	var rock_mesh := SphereMesh.new()
	rock_mesh.radial_segments = 14
	rock_mesh.rings = 8
	rock.mesh = rock_mesh
	rock.scale = Vector3(1.75, height * 0.35, 1.4)
	rock.position = at + Vector3.UP * (height * 0.35)
	var rock_material := StandardMaterial3D.new()
	rock_material.albedo_color = Color("#9c6538")
	rock_material.roughness = 0.94
	rock.material_override = rock_material
	add_child(rock)

func _add_crystal(at: Vector3, height: float) -> void:
	_add_cone(at + Vector3.UP * (height * 0.5), height, Color("#b94bd1"))

func _add_star_pylon(at: Vector3, height: float) -> void:
	_add_cylinder(at + Vector3.UP * (height * 0.5), 0.3, height, Color("#5bbcff"))

func _add_visual_box(label: String, at: Vector3, dimensions: Vector3, color: Color, yaw: float = 0.0) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = label
	mesh_instance.position = at
	mesh_instance.rotation.y = yaw
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	mesh_instance.material_override = material
	add_child(mesh_instance)

func _add_box(label: String, at: Vector3, dimensions: Vector3, color: Color, yaw: float = 0.0, roughness: float = 0.9, metallic: float = 0.0) -> void:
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
	material.roughness = roughness
	material.metallic = metallic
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


# =============================================================================
# REALISTIC ENVIRONMENT PASS — terrain, roadside vegetation and architecture
# =============================================================================

func _apply_real_ground_material(base_color: Color, biome: String) -> void:
	var ground := get_node_or_null("Ground") as StaticBody3D
	if not ground:
		return
	var mesh_instance := ground.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if not mesh_instance:
		return
	var ground_texture: Texture2D = null
	var ground_normal: Texture2D = null
	var ground_roughness: Texture2D = null
	var use_dirt := biome in ["desert", "canyon", "volcano"]
	var ground_texture_path := "res://assets/textures/grass_ground_diff_1k.jpg" if not use_dirt else "res://assets/textures/dirt_diff_1k.jpg"
	var ground_normal_path := "res://assets/textures/grass_ground_nor_gl_1k.png" if not use_dirt else "res://assets/textures/dirt_nor_gl_1k.png"
	var ground_roughness_path := "res://assets/textures/dirt_rough_1k.jpg" if use_dirt else ""
	if ResourceLoader.exists(ground_texture_path):
		ground_texture = load(ground_texture_path) as Texture2D
	if ResourceLoader.exists(ground_normal_path):
		ground_normal = load(ground_normal_path) as Texture2D
	if not ground_roughness_path.is_empty() and ResourceLoader.exists(ground_roughness_path):
		ground_roughness = load(ground_roughness_path) as Texture2D
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 base_tint : source_color = vec4(0.12, 0.25, 0.12, 1.0);
uniform sampler2D ground_texture : source_color, repeat_enable;
uniform sampler2D ground_normal : hint_normal, repeat_enable;
uniform sampler2D ground_roughness : repeat_enable;
uniform bool use_ground_texture = false;
uniform bool use_ground_normal = false;
uniform bool use_ground_roughness = false;
uniform float roughness_value = 0.96;
float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 p = UV * 180.0;
	float fine = noise2(p * 1.7);
	float broad = noise2(p * 0.16);
	float patches = noise2(p * 0.035);
	float detail = mix(fine, broad, 0.42);
	vec3 dark_tint = base_tint.rgb * 0.62;
	vec3 light_tint = base_tint.rgb * 1.22;
	vec3 ground_color = mix(dark_tint, light_tint, detail);
	ground_color *= mix(0.78, 1.18, patches);
	if (use_ground_texture) {
		vec3 photographed_ground = texture(ground_texture, UV * 42.0).rgb;
		ground_color = photographed_ground * base_tint.rgb * 2.1;
	}
	ALBEDO = ground_color;
	if (use_ground_normal) {
		NORMAL_MAP = texture(ground_normal, UV * 42.0).rgb;
		NORMAL_MAP_DEPTH = 0.62;
	}
	ROUGHNESS = use_ground_roughness ? texture(ground_roughness, UV * 42.0).r : roughness_value;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	var tint := base_color
	match biome:
		"forest": tint = Color("#315b36")
		"city": tint = Color("#59615e")
		"desert", "canyon": tint = Color("#9b744b")
		"mountain": tint = Color("#78837e")
		"volcano": tint = Color("#393436")
		"alien", "space": tint = Color("#34364f")
		_: tint = Color("#66845a")
	material.set_shader_parameter("base_tint", tint)
	if ground_texture != null and biome not in ["city", "alien", "space"]:
		material.set_shader_parameter("ground_texture", ground_texture)
		material.set_shader_parameter("use_ground_texture", true)
	if ground_normal != null and biome not in ["city", "alien", "space"]:
		material.set_shader_parameter("ground_normal", ground_normal)
		material.set_shader_parameter("use_ground_normal", true)
	if ground_roughness != null:
		material.set_shader_parameter("ground_roughness", ground_roughness)
		material.set_shader_parameter("use_ground_roughness", true)
	mesh_instance.material_override = material


func _build_real_environment(route: PackedVector3Array, width: float, track: Dictionary, dimensions: Dictionary) -> void:
	if route.size() < 8:
		return
	var biome := str(track.get("biome", "coast"))
	match biome:
		"forest":
			_build_tree_belts(route, width, 4.0, 3)
			_build_woodland_clearings(route, width)
		"city":
			_build_city_district(route, width)
		"coast":
			_build_coastal_vegetation(route, width)
			_build_coastal_cliffs(route, dimensions)
		"desert":
			_build_desert_dunes(route, width)
		"mountain":
			_build_mountain_pines(route, width)
		"canyon":
			_build_canyon_walls(route, width)
		"volcano":
			_build_volcanic_terrain(route, width)
		"alien", "space":
			_build_alien_landscape(route, width, biome)
		_:
			_build_tree_belts(route, width, 8.0, 2)
	# High-detail CC0 GLBs replace part of the old primitive scenery near the road.
	if biome in ["forest", "mountain", "coast"]:
		_add_real_tree_models(route, width)
	if biome in ["mountain", "canyon", "desert", "volcano", "coast"]:
		_add_real_rock_models(route, width)


func _add_real_tree_models(route: PackedVector3Array, width: float) -> void:
	var model_path := "res://assets/models/fir_tree.glb"
	if not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	var placed := 0
	for index in range(7, route.size(), 24):
		var previous := route[(index - 1 + route.size()) % route.size()]
		var next := route[(index + 1) % route.size()]
		var tangent := (next - previous).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		var direction := -1.0 if placed % 2 == 0 else 1.0
		var offset := width * 0.5 + 17.0 + float(placed % 3) * 5.0
		var tree := packed.instantiate() as Node3D
		if tree == null:
			continue
		tree.name = "RealFirTree_%02d" % placed
		tree.scale = Vector3.ONE * (2.0 + float(placed % 2) * 0.22)
		tree.position = route[index] + side * direction * offset
		tree.rotation.y = float((index * 13) % 628) / 100.0
		add_child(tree)
		placed += 1
		if placed >= 6:
			break


func _add_real_rock_models(route: PackedVector3Array, width: float) -> void:
	var model_path := "res://assets/models/limestone_boulder.glb"
	if not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	var placed := 0
	for index in range(16, route.size(), 32):
		var previous := route[(index - 1 + route.size()) % route.size()]
		var next := route[(index + 1) % route.size()]
		var tangent := (next - previous).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		var direction := -1.0 if placed % 2 == 0 else 1.0
		var offset := width * 0.5 + 26.0 + float(placed % 2) * 8.0
		var rock := packed.instantiate() as Node3D
		if rock == null:
			continue
		rock.name = "RealLimestoneBoulder_%02d" % placed
		rock.scale = Vector3.ONE * (2.1 + float(placed % 3) * 0.32)
		rock.position = route[index] + side * direction * offset
		rock.rotation.y = float((index * 19) % 628) / 100.0
		add_child(rock)
		placed += 1
		if placed >= 4:
			break


func _build_tree_belts(route: PackedVector3Array, width: float, spacing: float, rows: int) -> void:
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.20
	trunk_mesh.bottom_radius = 0.31
	trunk_mesh.height = 4.2
	trunk_mesh.radial_segments = 7
	var leaf_mesh := SphereMesh.new()
	leaf_mesh.radius = 1.75
	leaf_mesh.height = 3.8
	leaf_mesh.radial_segments = 9
	leaf_mesh.rings = 6
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color("#60442e")
	trunk_material.roughness = 1.0
	var leaf_material := StandardMaterial3D.new()
	leaf_material.albedo_color = Color("#245a35")
	leaf_material.roughness = 0.92
	var trunks := _create_multimesh("ForestTreeTrunks", trunk_mesh, trunk_material)
	var crowns := _create_multimesh("ForestTreeCanopies", leaf_mesh, leaf_material)
	var transforms_trunk: Array[Transform3D] = []
	var transforms_leaf: Array[Transform3D] = []
	for index in range(0, route.size(), 3):
		var previous := route[(index - 1 + route.size()) % route.size()]
		var next := route[(index + 1) % route.size()]
		var tangent := (next - previous).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		for direction in [-1.0, 1.0]:
			for row in range(rows):
				var offset := width * 0.5 + 8.0 + float(row) * spacing + float((index * 7 + row * 11) % 5)
				var base: Vector3 = route[index] + side * direction * offset
				var height_scale := 0.82 + float((index * 13 + row * 3) % 8) * 0.055
				var yaw := float((index * 17 + row * 31) % 628) / 100.0
				transforms_trunk.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0, height_scale, 1.0)), base + Vector3.UP * (2.1 * height_scale)))
				transforms_leaf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(1.0, height_scale, 1.0)), base + Vector3.UP * (4.4 * height_scale)))
	_set_multimesh_transforms(trunks, transforms_trunk)
	_set_multimesh_transforms(crowns, transforms_leaf)


func _create_multimesh(label: String, mesh: Mesh, material: Material) -> MultiMeshInstance3D:
	var instance := MultiMeshInstance3D.new()
	instance.name = label
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	instance.multimesh = multi
	instance.material_override = material
	add_child(instance)
	return instance


func _set_multimesh_transforms(instance: MultiMeshInstance3D, transforms: Array[Transform3D]) -> void:
	if not instance or not instance.multimesh:
		return
	instance.multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		instance.multimesh.set_instance_transform(index, transforms[index])


func _build_coastal_vegetation(route: PackedVector3Array, width: float) -> void:
	var palm_trunk := CylinderMesh.new()
	palm_trunk.top_radius = 0.12
	palm_trunk.bottom_radius = 0.25
	palm_trunk.height = 6.0
	palm_trunk.radial_segments = 7
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.9
	crown_mesh.height = 1.1
	crown_mesh.radial_segments = 10
	crown_mesh.rings = 5
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color("#8b6842")
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color("#277447")
	var trunks := _create_multimesh("CoastalPalmTrunks", palm_trunk, trunk_mat)
	var crowns := _create_multimesh("CoastalPalmCrowns", crown_mesh, leaf_mat)
	var trunk_transforms: Array[Transform3D] = []
	var crown_transforms: Array[Transform3D] = []
	for index in range(1, route.size(), 5):
		var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		for direction in [-1.0, 1.0]:
			var base: Vector3 = route[index] + side * direction * (width * 0.5 + 17.0 + float(index % 4) * 3.0)
			trunk_transforms.append(Transform3D(Basis.IDENTITY, base + Vector3.UP * 3.0))
			crown_transforms.append(Transform3D(Basis.IDENTITY, base + Vector3.UP * 6.5))
	_set_multimesh_transforms(trunks, trunk_transforms)
	_set_multimesh_transforms(crowns, crown_transforms)


func _build_city_district(route: PackedVector3Array, width: float) -> void:
	var tower_path := "res://assets/models/pencil_building_lod2.glb"
	var shop_path := "res://assets/models/storefront_module_lod1.glb"
	var tower_scene: PackedScene = null
	var shop_scene: PackedScene = null
	if ResourceLoader.exists(tower_path):
		tower_scene = load(tower_path) as PackedScene
	if ResourceLoader.exists(shop_path):
		shop_scene = load(shop_path) as PackedScene
	if tower_scene == null:
		_build_city_district_fallback(route, width)
		return
	var placed := 0
	# Más módulos por circuito para formar una ciudad continua y no unos pocos edificios aislados.
	for index in range(0, route.size(), 4):
		var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		for direction in [-1.0, 1.0]:
			var base: Vector3 = route[index] + side * direction * (width * 0.5 + 29.0 + float(placed % 3) * 5.0)
			if placed % 2 == 0 and shop_scene != null:
				var shop := shop_scene.instantiate() as Node3D
				if shop != null:
					shop.name = "ImportedStorefrontModule_%02d" % placed
					shop.position = base
					shop.rotation.y = atan2(-tangent.x, -tangent.z)
					add_child(shop)
			var tower := tower_scene.instantiate() as Node3D
			if tower != null:
				tower.name = "ImportedTexturedCityBuilding_%02d" % placed
				tower.position = base + Vector3.UP * (0.0 if placed % 3 != 0 else 6.0)
				var tower_height_scale := 2.15 + float(placed % 5) * 0.34
				tower.scale = Vector3(1.15, tower_height_scale, 1.15)
				tower.rotation.y = atan2(-tangent.x, -tangent.z) + float((placed % 3) - 1) * 0.12
				add_child(tower)
			placed += 1
			if placed >= 64:
				return


func _build_city_district_fallback(route: PackedVector3Array, width: float) -> void:
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color("#3b4654")
	concrete.metallic = 0.18
	concrete.roughness = 0.82
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#172e43")
	glass.metallic = 0.62
	glass.roughness = 0.16
	var window_material := StandardMaterial3D.new()
	window_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	window_material.albedo_color = Color("#8bdff2")
	window_material.emission_enabled = true
	window_material.emission = Color("#64c9ed")
	window_material.emission_energy_multiplier = 0.65
	for index in range(0, route.size(), 8):
		var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		for direction in [-1.0, 1.0]:
			var base: Vector3 = route[index] + side * direction * (width * 0.5 + 22.0)
			var height := 17.0 + float((index * 7 + int(direction * 3.0)) % 27)
			var box := BoxMesh.new()
			box.size = Vector3(9.0, height, 10.0)
			var building := MeshInstance3D.new()
			building.name = "FallbackCityBuilding_%03d_%d" % [index, int(direction)]
			building.mesh = box
			building.position = base + Vector3.UP * (height * 0.5)
			building.material_override = concrete if index % 3 != 0 else glass
			add_child(building)
			var facade := MeshInstance3D.new()
			var facade_mesh := BoxMesh.new()
			facade_mesh.size = Vector3(6.5, height * 0.62, 0.055)
			facade.mesh = facade_mesh
			facade.position = base + Vector3(0.0, height * 0.52, -5.04)
			facade.material_override = window_material
			add_child(facade)


func _build_coastal_cliffs(route: PackedVector3Array, dimensions: Dictionary) -> void:
	var radius := maxf(float(dimensions["radius_x"]), float(dimensions["radius_z"])) + 80.0
	for index in range(24):
		var angle := TAU * float(index) / 24.0
		var distance := radius + float(index % 4) * 9.0
		var height := 8.0 + float((index * 9) % 15)
		_add_terrain_mesa(Vector3(cos(angle) * distance, 0.0, sin(angle) * distance), height, Color("#6b806d"))


func _build_woodland_clearings(route: PackedVector3Array, width: float) -> void:
	for index in range(8, route.size(), 24):
		var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		var center := route[index] + side * (width * 0.5 + 23.0)
		_add_visual_box("ForestRangerCabin", center + Vector3.UP * 1.5, Vector3(7.0, 3.0, 6.0), Color("#594431"), atan2(-tangent.x, -tangent.z))
		_add_visual_box("ForestCabinRoof", center + Vector3.UP * 3.3, Vector3(8.0, 0.45, 7.0), Color("#282d31"), atan2(-tangent.x, -tangent.z))


func _build_mountain_pines(route: PackedVector3Array, width: float) -> void:
	_build_tree_belts(route, width, 13.0, 2)
	for index in range(0, route.size(), 14):
		var at: Vector3 = route[index] + Vector3(0.0, 0.0, -38.0)
		_add_terrain_peak(at, 34.0 + float(index % 3) * 8.0, Color("#667783"), Color("#dfeaf0"))


func _build_canyon_walls(route: PackedVector3Array, width: float) -> void:
	for index in range(0, route.size(), 7):
		var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		for direction in [-1.0, 1.0]:
			var height := 17.0 + float((index * 5) % 18)
			var at: Vector3 = route[index] + side * direction * (width * 0.5 + 36.0)
			_add_terrain_mesa(at, height, Color("#99583e") if direction < 0.0 else Color("#b46c4c"))


func _build_desert_dunes(route: PackedVector3Array, width: float) -> void:
	for index in range(0, route.size(), 8):
		var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		for direction in [-1.0, 1.0]:
			var dune: Vector3 = route[index] + side * direction * (width * 0.5 + 34.0 + float(index % 5) * 4.0)
			_add_terrain_mesa(dune, 7.0 + float(index % 4) * 2.0, Color("#b8874f"))


func _build_volcanic_terrain(route: PackedVector3Array, width: float) -> void:
	for index in range(0, route.size(), 8):
		var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		for direction in [-1.0, 1.0]:
			var peak: Vector3 = route[index] + side * direction * (width * 0.5 + 40.0)
			_add_terrain_peak(peak, 22.0 + float(index % 4) * 5.0, Color("#343238"), Color("#fa5c32"))


func _build_alien_landscape(route: PackedVector3Array, width: float, biome: String) -> void:
	var crystal_material := StandardMaterial3D.new()
	crystal_material.albedo_color = Color("#6c4c9b")
	crystal_material.metallic = 0.25
	crystal_material.roughness = 0.28
	for index in range(0, route.size(), 6):
		var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		for direction in [-1.0, 1.0]:
			var at: Vector3 = route[index] + side * direction * (width * 0.5 + 26.0 + float(index % 3) * 5.0)
			var crystal := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.0
			mesh.bottom_radius = 2.4
			mesh.height = 12.0 + float(index % 5) * 2.0
			mesh.radial_segments = 6
			crystal.mesh = mesh
			crystal.position = at + Vector3.UP * (mesh.height * 0.5)
			crystal.rotation.z = float((index % 5) - 2) * 0.06
			crystal.material_override = crystal_material
			add_child(crystal)


func _build_real_roadside_details(route: PackedVector3Array, width: float, track: Dictionary, weather: String) -> void:
	if route.size() < 3:
		return
	var line_material := StandardMaterial3D.new()
	line_material.albedo_color = Color("#f4f1df")
	line_material.roughness = 0.7
	var curb_red := StandardMaterial3D.new()
	curb_red.albedo_color = Color("#c92d32")
	curb_red.roughness = 0.78
	var curb_white := StandardMaterial3D.new()
	curb_white.albedo_color = Color("#e8e4dc")
	curb_white.roughness = 0.78
	var edge_mesh := BoxMesh.new()
	edge_mesh.size = Vector3(0.18, 0.028, 4.6)
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(0.38, 0.11, 4.45)
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.16, 0.022, 3.0)
	var edge_instance := _create_multimesh("ContinuousRoadEdgeLines", edge_mesh, line_material)
	var red_kerbs := _create_multimesh("RedRacingKerbs", curb_mesh, curb_red)
	var white_kerbs := _create_multimesh("WhiteRacingKerbs", curb_mesh, curb_white)
	var center_dashes := _create_multimesh("RoadCenterDashes", dash_mesh, line_material)
	var edge_transforms: Array[Transform3D] = []
	var red_transforms: Array[Transform3D] = []
	var white_transforms: Array[Transform3D] = []
	var dash_transforms: Array[Transform3D] = []
	for index in range(0, route.size(), 2):
		var previous := route[(index - 1 + route.size()) % route.size()]
		var next := route[(index + 1) % route.size()]
		var tangent := (next - previous).normalized()
		var side := Vector3(-tangent.z, 0.0, tangent.x)
		var center := route[index] + Vector3.UP * -0.18
		var yaw := atan2(-tangent.x, -tangent.z)
		var basis := Basis(Vector3.UP, yaw)
		for direction in [-1.0, 1.0]:
			var edge_position: Vector3 = center + side * direction * (width * 0.475)
			edge_transforms.append(Transform3D(basis, edge_position))
			var curb_position: Vector3 = center + side * direction * (width * 0.49) + Vector3.UP * 0.035
			var curb_transform := Transform3D(basis, curb_position)
			if (index / 2) % 2 == 0:
				red_transforms.append(curb_transform)
			else:
				white_transforms.append(curb_transform)
		if index % 8 == 0:
			dash_transforms.append(Transform3D(basis, center + Vector3.UP * 0.008))
	_set_multimesh_transforms(edge_instance, edge_transforms)
	_set_multimesh_transforms(red_kerbs, red_transforms)
	_set_multimesh_transforms(white_kerbs, white_transforms)
	_set_multimesh_transforms(center_dashes, dash_transforms)
	if weather == "rain":
		# Small reflective roadside markers make wet weather readable without
		# adding expensive dynamic lights or transparent particle overdraw.
		for index in range(0, route.size(), 8):
			var tangent := (route[(index + 1) % route.size()] - route[(index - 1 + route.size()) % route.size()]).normalized()
			var side := Vector3(-tangent.z, 0.0, tangent.x)
			for direction in [-1.0, 1.0]:
				_add_emissive_box("WetRoadReflector", route[index] + side * direction * (width * 0.56) + Vector3.UP * 0.52, Vector3(0.16, 0.20, 0.10), Color("#b8eaff"))

