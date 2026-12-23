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
		if n is MultiMeshInstance3D:
			lots.append((n as MultiMeshInstance3D).multimesh)
			_gone[(n as MultiMeshInstance3D).multimesh] = {}
			total += (n as MultiMeshInstance3D).multimesh.instance_count
		elif n is Decal and is_instance_valid(n):
			spots.append({"node": n, "soak": 0.0})
	left = total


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
		for i in m.instance_count:
			if gone.has(i):
				continue
			var t := m.get_instance_transform(i)
			if Vector2(t.origin.x - at.x, t.origin.z - at.z).length() < WIDE:
				m.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), t.origin - Vector3(0, 2, 0)))
				gone[i] = true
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
			s.soak = minf(1.0, float(s.soak) + delta / 3.0)
			(s.node as Decal).modulate = Color(0.012, 0.016, 0.013).lerp(Color(0.36, 0.31, 0.23), s.soak)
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
		for i in m.instance_count:
			if not _gone[m].has(i):
				var p := m.get_instance_transform(i).origin
				if best == Vector3.INF or p.distance_squared_to(from) < best.distance_squared_to(from):
					best = p
	return ["broom", best] if best != Vector3.INF else []
