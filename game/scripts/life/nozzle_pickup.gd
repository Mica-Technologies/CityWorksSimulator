class_name NozzlePickup
extends StaticBody3D
## A hose nozzle put down on the floor at the end of its line. E picks it up again.

var line: HoseLine


func _ready() -> void:
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.045
	cyl.height = 0.32
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.6, 0.25)
	mat.metallic = 0.8
	mat.roughness = 0.3
	cyl.material = mat
	mesh.mesh = cyl
	mesh.rotation.x = PI / 2.0
	mesh.position.y = 0.05
	add_child(mesh)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 0.15, 0.4)
	col.shape = box
	col.position.y = 0.075
	add_child(col)


func interaction_text() -> String:
	return "[E] Pick up the hose nozzle%s" % (" (line charged)" if line and line.valve_open else "")


func interact(player: Node) -> void:
	if line:
		line.pick_up_nozzle(player)
