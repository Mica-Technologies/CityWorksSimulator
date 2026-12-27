class_name TowMess
extends Node3D
## What a crash leaves on the road: glass and plastic to sweep up, and oil and coolant to soak up. The pieces are the
## crash's own. The broom gathers them and the absorbent turns a wet spot dry; then that is swept up as well.

const WIDE := 0.55                   # how far round the broom it takes hold

var lots: Array[MultiMesh] = []
var spots: Array[Dictionary] = []    # {node, soak}
var total := 0
var left := 0
var _gone := {}


## Takes over what lies there from the crash that left it.
func gather(bits: Array) -> void:
	for n: Variant in bits:
		if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh.has_meta("lie"):
			var m := (n as MultiMeshInstance3D).multimesh
			lots.append(m)
			_gone[m] = {}
			total += m.instance_count - _under(m)
		elif n is Decal and is_instance_valid(n):
			spots.append({"node": n, "soak": 0.0})
	left = total


## What still lies there, for the save.
func kept() -> Dictionary:
	var at := PackedFloat32Array()
	for m in lots:
		var lie: PackedVector3Array = m.get_meta("lie")
		for i in lie.size():
			if not _gone[m].has(i):
				at.append_array([lie[i].x, lie[i].y, lie[i].z])
	return {"lie": Unfinished.squeeze(at), "total": total, "spots": spots.map(func(s: Dictionary) -> Array: return [(s.node as Decal).global_position, (s.node as Decal).size, (s.node as Decal).rotation.y, s.soak])}


## Lays it out again. How each piece is turned is left to chance.
func keep(d: Dictionary, bit: Mesh) -> void:
	var at := Unfinished.spread(d.lie)
	var n := at.size() / 3
	if n > 0:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_colors = true
		m.mesh = bit
		m.instance_count = n
		var lie := PackedVector3Array()
		for i in n:
			lie.append(Vector3(at[i * 3], at[i * 3 + 1], at[i * 3 + 2]))
			m.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 2.4).scaled(Vector3(0.6 + fmod(i * 0.37, 1.2), 0.7, 0.6 + fmod(i * 0.61, 1.2))), lie[i]))
			m.set_instance_color(i, [Color(0.55, 0.64, 0.66), Color(0.55, 0.64, 0.66), Color(0.03, 0.03, 0.035), Color(0.30, 0.02, 0.02), Color(0.75, 0.32, 0.03)][i % 5])
		m.set_meta("lie", lie)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		add_child(mi)
		lots.append(m)
		_gone[m] = {}
	left = n
	total = d.total
	for q: Array in d.spots:
		var s := Decal.new()
		s.texture_albedo = Crashes.soft()
		s.size = q[1]
		s.cull_mask = 1
		s.modulate = _wet(q[3])
		add_child(s)
		s.global_position = q[0]
		s.rotation.y = q[2]
		spots.append({"node": s, "soak": q[3]})


static func _wet(soaked: float) -> Color:
	return Color(0.012, 0.016, 0.013).lerp(Color(0.36, 0.31, 0.23), soaked)


## What slid in under a parked car cannot be got at with a broom, and nobody asks for it.
func _under(m: MultiMesh) -> int:
	var space := get_world_3d().direct_space_state
	var lie: PackedVector3Array = m.get_meta("lie")
	for i in lie.size():
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(lie[i] + Vector3(0, 1.8, 0), lie[i], 1))
		if not hit.is_empty() and hit.position.y - lie[i].y > 0.35:
			_hide(m, i)
	return _gone[m].size()


func _hide(m: MultiMesh, i: int) -> void:
	m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), (m.get_meta("lie") as PackedVector3Array)[i] - Vector3(0, 2, 0)))
	_gone[m][i] = true


func clean() -> bool:
	return left <= total * 0.06


func dry() -> bool:
	return spots.is_empty()


func share() -> float:
	return 1.0 - float(left) / maxf(1.0, total)


func sweep(at: Vector3, delta: float) -> int:
	var n := 0
	for m in lots:
		var gone: Dictionary = _gone[m]
		var lie: PackedVector3Array = m.get_meta("lie")
		for i in lie.size():
			if gone.has(i):
				continue
			if Vector2(lie[i].x - at.x, lie[i].z - at.z).length() < WIDE:
				_hide(m, i)
				n += 1
	left -= n
	for s in spots.duplicate():
		if s.soak >= 1.0 and _over(s, at):
			var d: Decal = s.node
			d.size = Vector3(maxf(0.05, d.size.x - delta * 0.9), 1.0, maxf(0.05, d.size.z - delta * 0.9))
			if d.size.x < 0.4:
				d.visible = false
				spots.erase(s)
	return n


func soak(at: Vector3, delta: float) -> bool:
	for s in spots:
		if s.soak < 1.0 and _over(s, at):
			# It spreads for a while after the crash, until there is something on it.
			var spreads: Tween = s.node.get_meta("spreads", null)
			if spreads and spreads.is_valid():
				spreads.kill()
			s.soak = minf(1.0, float(s.soak) + delta / 3.0)
			(s.node as Decal).modulate = _wet(s.soak)
			return true
	return false


func _over(s: Dictionary, at: Vector3) -> bool:
	var d: Decal = s.node
	return Vector2(d.global_position.x - at.x, d.global_position.z - at.z).length() < maxf(0.8, d.size.x * 0.6)


## The nearest thing left to do: [what for, where], or [].
func next(from: Vector3) -> Array:
	for s in spots:
		if s.soak < 1.0:
			return ["absorbent", (s.node as Decal).global_position]
	if not spots.is_empty():
		return ["broom", (spots[0].node as Decal).global_position]
	if clean():
		return []
	var best := Vector3.INF
	for m in lots:
		var lie: PackedVector3Array = m.get_meta("lie")
		for i in lie.size():
			if not _gone[m].has(i):
				var p := lie[i]
				if best == Vector3.INF or p.distance_squared_to(from) < best.distance_squared_to(from):
					best = p
	return ["broom", best] if best != Vector3.INF else []
