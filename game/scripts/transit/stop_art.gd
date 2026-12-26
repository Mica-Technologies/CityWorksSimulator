class_name StopArt
extends RefCounted
## The signs of the bus company: the flag at a stop with its routes, and the one that says a lane is for buses.

const WHITE := Color(0.95, 0.96, 0.95)
const BLACK := Color(0.05, 0.05, 0.05)


## A flag seen from both ways along the street: a bus, the stop's name and the routes that call.
static func stop(root: Node3D, l: Dictionary) -> void:
	var own: Array = Maps.livery("bus", [])
	var teal := Color.html(own[1]) if own else Color(0.05, 0.33, 0.38)
	var gold := Color.html(own[2]) if own else Color(0.85, 0.60, 0.17)
	SignArt.plate(root, 0.46, 0.66, teal, WHITE, 0.0, true)
	for back: bool in [false, true]:
		var k := -1.0 if back else 1.0
		var z := 0.004 * k
		_bus(root, Vector3(0, 0.205, z * 0.9), k, teal)
		SignArt.text(root, "BUS STOP", 0.052, WHITE, Vector3(0, 0.075, z), 0.40, back)
		SignArt.text(root, str(l.t), 0.034, WHITE, Vector3(0, 0.0, z), 0.40, back)
		var list: Array = l.get("r", [])
		for i in list.size():
			var x := (i - (list.size() - 1) / 2.0) * 0.125 * k
			var chip := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.108, 0.084, 0.001)
			chip.mesh = b
			chip.position = Vector3(x, -0.115, 0.0032 * k)
			chip.material_override = SignArt.paint(gold)
			chip.visibility_range_end = 120.0
			root.add_child(chip)
			SignArt.text(root, str(list[i]), 0.056, BLACK, Vector3(x, -0.115, z * 1.15), 0.09, back)
		SignArt.text(root, "Stop %d" % int(l.get("n", 0)), 0.028, WHITE, Vector3(0, -0.225, z), 0.40, back)


static func _bus(root: Node3D, at: Vector3, k: float, teal: Color) -> void:
	for q: Array in [[Vector3(0, 0.01, 0), Vector2(0.21, 0.105), WHITE], [Vector3(-0.045 * k, 0.03, 0), Vector2(0.075, 0.035), teal], [Vector3(0.045 * k, 0.03, 0), Vector2(0.075, 0.035), teal], [Vector3(-0.06, -0.05, 0), Vector2(0.036, 0.03), WHITE], [Vector3(0.06, -0.05, 0), Vector2(0.036, 0.03), WHITE]]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(q[1].x, q[1].y, 0.001)
		mi.mesh = b
		mi.position = at + q[0] + Vector3(0, 0, 0.0008 * k if q[2] == teal else 0.0)
		mi.material_override = SignArt.paint(q[2])
		mi.visibility_range_end = 120.0
		root.add_child(mi)


## RIGHT LANE, BUSES AND RIGHT TURNS ONLY.
static func lane(root: Node3D) -> void:
	SignArt.plate(root, 0.762, 1.067, Color(0.93, 0.94, 0.93), BLACK)
	for q: Array in [["RIGHT LANE", 0.34, 0.10], ["BUSES AND", 0.13, 0.10], ["RIGHT TURNS", -0.08, 0.10], ["ONLY", -0.32, 0.14]]:
		SignArt.text(root, q[0], q[2], BLACK, Vector3(0, q[1], 0.005), 0.68)


## BUS LANE ENDS: from here the lane is everybody's.
static func lane_ends(root: Node3D) -> void:
	SignArt.plate(root, 0.762, 1.067, Color(0.93, 0.94, 0.93), BLACK)
	for q: Array in [["BUS", 0.30, 0.16], ["LANE", 0.02, 0.16], ["ENDS", -0.28, 0.16]]:
		SignArt.text(root, q[0], q[2], BLACK, Vector3(0, q[1], 0.005), 0.68)
