extends Area3D
class_name PowerupPickup
## Original arcade power-up pickup. Reappears after a short cooldown.

@export_enum("pulse", "shield", "surge", "emp") var power_type := "pulse"
const RESPAWN_SECONDS := 9.0
var visual: MeshInstance3D

func _ready() -> void:
	monitoring = true
	monitorable = true
	var sphere := SphereShape3D.new()
	sphere.radius = 1.8
	var collision := CollisionShape3D.new()
	collision.shape = sphere
	add_child(collision)
	visual = MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.9
	mesh.height = 1.8
	visual.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	match power_type:
		"pulse":
			material.albedo_color = Color("#ff6847")
			material.emission = Color("#ff351c")
		"shield":
			material.albedo_color = Color("#36c9ff")
			material.emission = Color("#168dff")
		"surge":
			material.albedo_color = Color("#ffe34d")
			material.emission = Color("#ffb300")
		"emp":
			material.albedo_color = Color("#c58aff")
			material.emission = Color("#963cff")
	visual.material_override = material
	add_child(visual)
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if not body.has_method("collect_powerup"):
		return
	if not body.collect_powerup(power_type):
		return
	monitoring = false
	visual.visible = false
	var timer := get_tree().create_timer(RESPAWN_SECONDS)
	timer.timeout.connect(_respawn)

func _respawn() -> void:
	if not is_inside_tree():
		return
	visual.visible = true
	monitoring = true
