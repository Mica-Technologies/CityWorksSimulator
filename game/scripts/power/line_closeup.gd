class_name LineCloseup
extends Node3D
## The power poles near the eye, with all that somebody at the foot or in the bucket sees of them: bolts and braces, the sheds
## of the insulators, the fins of an old transformer, its size and the number of the pole. The plain one of the map steps aside
## while one of these stands in its place, so that thousands of poles cost no more than they did. The models are `name~near`
## in tools/world/pole_prefabs.mjs; a map without them keeps the plain ones.

## From how near a pole is drawn in full, by the setting for detail. It stays until it is a little farther than that.
const NEAR: Array[float] = [0.0, 45.0, 65.0]
const STAY := 6.0
const READ := 16.0                  # from where one can read what is written on it

var world: World
var _on := {}                       # pole, or -1 less the number of one of the high line: [where, its node, the plain ones: [what draws them, number, place]]
var _due := 0.0


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = 0.2
	var cam := get_viewport().get_camera_3d()
	if cam:
		look(cam.global_position)


## Puts the poles around a place in full, and takes away those left behind.
func look(from: Vector3) -> void:
	var reach := NEAR[clampi(GameState.g_detail, 0, NEAR.size() - 1)]
	for id: int in _on.keys():
		if _far(_on[id][0], from) > reach + STAY or _on[id][2].any(func(q: Array) -> bool: return not is_instance_valid(q[0])):
			_drop(id)
	if reach <= 0.0 or world.grid == null:
		return
	var g := world.grid
	var lo := g.key(from - Vector3(reach, 0, reach))
	var hi := g.key(from + Vector3(reach, 0, reach))
	for x in range(lo.x, hi.x + 1):
		for z in range(lo.y, hi.y + 1):
			var k := Vector2i(x, z)
			if world.near_square(k) == null:
				continue
			for i: int in g._poles_in.get(k, PackedInt32Array()):
				if not _on.has(i) and _far(g.pole_at(i), from) < reach:
					_stand(i, g.pole_at(i), g.pole_parts(i) + ["line_conduit"])
			for i: int in g.tall_in(k):
				if not _on.has(-1 - i) and _far(g.high_at(i).origin, from) < reach:
					_stand(-1 - i, g.high_at(i).origin, [g.high_name(i)])
	for id: int in _on:
		if id >= 0:
			_letter(id, _on[id][1], _far(_on[id][0], from) < READ)


## Before something at a place is taken down or put back: the plain ones are there again.
func leave(at: Vector3) -> void:
	for id: int in _on.keys():
		if absf(_on[id][0].x - at.x) < 0.5 and absf(_on[id][0].z - at.z) < 0.5:
			_drop(id)


static func _far(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _drop(id: int) -> void:
	for q: Array in _on[id][2]:
		if is_instance_valid(q[0]):
			(q[0] as MultiMeshInstance3D).multimesh.set_instance_transform(q[1], q[2])
	_on[id][1].queue_free()
	_on.erase(id)


func _stand(id: int, at: Vector3, parts: Array) -> void:
	var root := Node3D.new()
	add_child(root)
	var plain := []
	for name_: String in parts:
		var m: Mesh = world._prefabs.get(name_ + "~near")
		if m == null or world.grid.hidden.has(World.gone_key(name_, at)):
			continue
		var was := world.step_aside(name_, at)
		if was.is_empty():
			continue
		plain.append(was)
		var n := MeshInstance3D.new()
		n.name = name_
		n.mesh = m
		n.cast_shadow = (was[0] as MultiMeshInstance3D).cast_shadow
		root.add_child(n)
		n.global_transform = was[2]
	_on[id] = [at, root, plain]


## The number of a pole on its plate, and on its transformer how much that can take.
func _letter(i: int, root: Node3D, on: bool) -> void:
	if root.has_meta("read") == on:
		return
	if not on:
		root.remove_meta("read")
		for c in root.get_children():
			for l in c.get_children():
				l.queue_free()
		return
	root.set_meta("read", true)
	var g := world.grid
	for c in root.get_children():
		if c.name.begins_with("line_tx"):
			var big := c.name.contains("big")
			var r := 0.29 if big else 0.225
			var mid := Vector3(0.51 if big else 0.445, 9.58 if big else 9.63, 0)
			var way := Basis(Vector3.UP, 0.75) * Vector3(0, 0, -1)
			_words(c, str(int(g.tx_kva(g.tx_of_pole(i)))), Transform3D(Basis.looking_at(way, Vector3.UP), mid + way * (r + 0.012)), 0.13, Color(0.03, 0.03, 0.035))
		elif c.name.begins_with("pole_") and not c.name.begins_with("pole_high") and c.name != "pole_stub":
			# In yellow letters on an arm of wood, on some poles of a line in the desert.
			if Maps.here().get("power", {}).get("desert", false) and i % 3 == 0 and c.name in ["pole_utility", "pole_double", "pole_dense"]:
				_words(c, "HIGH VOLTAGE", Transform3D(Basis.looking_at(Vector3.LEFT, Vector3.UP), Vector3(-0.196, 10.81, 0.62)), 0.085, Color(0.80, 0.60, 0.06))
			var n := g.pole_name(i).trim_prefix("Pole ")
			for q in 2:
				_words(c, n.substr(0, 2) if q == 0 else n.substr(2), Transform3D(Basis.IDENTITY, Vector3(0.026 if not c.name.contains("metal") else 0.0, 1.885 - q * 0.15, -0.176)), 0.10, Color(0.80, 0.81, 0.78))


func _words(to: Node3D, text: String, at: Transform3D, high: float, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.pixel_size = high / 46.0
	l.outline_size = 0
	l.modulate = color
	l.shaded = true
	l.double_sided = false
	# Its front is at +Z, and ours at -Z.
	l.transform = at * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	to.add_child(l)
