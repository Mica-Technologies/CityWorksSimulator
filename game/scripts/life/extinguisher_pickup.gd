class_name ExtinguisherPickup
extends StaticBody3D
## A fire extinguisher the player has set down on the floor. E picks it up again; it remembers
## the mount it came from, how much charge is left and whether its pin is in.

var ext_id := ""
var source: Device
var charge := 1.0
var pin_in := true


func _ready() -> void:
	add_to_group("extinguisher_pickups")
	var mesh := MeshInstance3D.new()
	mesh.mesh = Catalogue.mesh(ext_id)
	add_child(mesh)
	var aabb := mesh.mesh.get_aabb() if mesh.mesh else AABB(Vector3(-0.1, 0, -0.1), Vector3(0.2, 0.5, 0.2))
	# Standing on its base.
	mesh.position = Vector3(-aabb.get_center().x, -aabb.position.y, -aabb.get_center().z)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = aabb.size.max(Vector3(0.12, 0.3, 0.12))
	col.shape = box
	col.position = Vector3(0, box.size.y / 2.0, 0)
	add_child(col)


func interaction_text() -> String:
	var spec: Dictionary = Hands.EXTINGUISHERS.get(ext_id, {"name": "Fire"})
	return "[E] Pick up the %s extinguisher (%d%%%s)" % [spec.name, int(charge * 100.0), "" if pin_in else ", pin pulled"]


func interact(player: Node) -> void:
	player.hands.take_pickup(self)
