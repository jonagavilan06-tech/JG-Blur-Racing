extends Area3D
class_name PowerupPickup
## Floating, illuminated arcade power-up container with a clear type marker.

signal collected(power_type: String)

@export_enum("pulse", "shield", "surge", "emp") var power_type := "pulse"
const RESPAWN_SECONDS := 9.0
var visual: Node3D
var power_light: OmniLight3D
var time_alive := 0.0
var base_visual_height := 0.0

const POWER_COLORS := {
	"pulse": Color("#ff5538"),
	"shield": Color("#27c9ff"),
	"surge": Color("#ffd43b"),
	"emp": Color("#bd79ff")
}
const POWER_MARKS := {
	"pulse": "P",
	"shield": "S",
	"surge": "⚡",
	"emp": "EMP"
}
const POWER_NAMES := {
	"pulse": "PULSO",
	"shield": "ESCUDO",
	"surge": "TURBO",
	"emp": "EMP"
}

func _ready() -> void:
	monitoring = true
	monitorable = true
	collision_layer = 0
	collision_mask = 1
	var sphere := SphereShape3D.new()
	sphere.radius = 2.0
	var collision := CollisionShape3D.new()
	collision.shape = sphere
	add_child(collision)

	visual = Node3D.new()
	visual.name = "PowerupVisual"
	add_child(visual)
	base_visual_height = 0.0

	var glow_material := StandardMaterial3D.new()
	glow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_material.albedo_color = POWER_COLORS.get(power_type, Color.WHITE)
	glow_material.emission_enabled = true
	glow_material.emission = POWER_COLORS.get(power_type, Color.WHITE)
	glow_material.emission_energy_multiplier = 2.2
	glow_material.roughness = 0.28

	var container := MeshInstance3D.new()
	container.name = "PowerupContainer"
	var container_mesh := BoxMesh.new()
	container_mesh.size = Vector3(1.35, 1.15, 0.62)
	container.mesh = container_mesh
	container.material_override = glow_material
	visual.add_child(container)

	var inner_face := MeshInstance3D.new()
	inner_face.name = "PowerupFace"
	var face_mesh := BoxMesh.new()
	face_mesh.size = Vector3(1.05, 0.84, 0.08)
	inner_face.mesh = face_mesh
	inner_face.position.z = -0.36
	var face_material := StandardMaterial3D.new()
	face_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face_material.albedo_color = Color("#101c2c")
	face_material.emission_enabled = true
	face_material.emission = Color("#172d45")
	face_material.emission_energy_multiplier = 0.65
	inner_face.material_override = face_material
	visual.add_child(inner_face)

	var mark := Label3D.new()
	mark.name = "PowerupMark"
	mark.text = str(POWER_MARKS.get(power_type, "?"))
	mark.font_size = 72 if power_type != "emp" else 54
	mark.pixel_size = 0.009
	mark.outline_size = 12
	mark.modulate = Color.WHITE
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.position = Vector3(0.0, 0.0, -0.43)
	visual.add_child(mark)

	var name_label := Label3D.new()
	name_label.name = "PowerupName"
	name_label.text = str(POWER_NAMES.get(power_type, "PODER"))
	name_label.font_size = 22
	name_label.pixel_size = 0.006
	name_label.outline_size = 8
	name_label.modulate = Color.WHITE
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.position = Vector3(0.0, -0.83, 0.0)
	visual.add_child(name_label)

	var ring := MeshInstance3D.new()
	ring.name = "PowerupEnergyRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.82
	ring_mesh.outer_radius = 0.94
	ring_mesh.rings = 8
	ring_mesh.ring_segments = 32
	ring.mesh = ring_mesh
	ring.rotation.x = PI * 0.5
	var ring_material := glow_material.duplicate() as StandardMaterial3D
	ring_material.emission_energy_multiplier = 3.0
	ring.material_override = ring_material
	visual.add_child(ring)

	var top_glow := MeshInstance3D.new()
	top_glow.name = "PowerupTopGlow"
	var glow_mesh := SphereMesh.new()
	glow_mesh.radius = 0.18
	glow_mesh.height = 0.36
	top_glow.mesh = glow_mesh
	top_glow.position.y = 0.78
	top_glow.material_override = ring_material
	visual.add_child(top_glow)

	power_light = OmniLight3D.new()
	power_light.name = "PowerupGlowLight"
	power_light.light_color = POWER_COLORS.get(power_type, Color.WHITE)
	power_light.light_energy = 1.35
	power_light.omni_range = 5.0
	visual.add_child(power_light)
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	if not is_instance_valid(visual) or not visual.visible:
		return
	time_alive += delta
	visual.position.y = base_visual_height + sin(time_alive * 2.6) * 0.20
	visual.rotation.y += delta * 0.85
	var pulse := 1.0 + sin(time_alive * 4.0) * 0.035
	visual.scale = Vector3.ONE * pulse

func _on_body_entered(body: Node3D) -> void:
	if not body.has_method("collect_powerup"):
		return
	if not body.collect_powerup(power_type):
		return
	collected.emit(power_type)
	monitoring = false
	visual.visible = false
	if is_instance_valid(power_light):
		power_light.visible = false
	var timer := get_tree().create_timer(RESPAWN_SECONDS)
	timer.timeout.connect(_respawn)

func _respawn() -> void:
	if not is_inside_tree():
		return
	time_alive = 0.0
	visual.visible = true
	if is_instance_valid(power_light):
		power_light.visible = true
	monitoring = true
