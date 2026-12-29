class_name Strollers
extends Node3D
## People out for a walk along the river: a few near the player, along the walks the map has under `riverwalk`. They only
## go up and down there and never into a street. Each computer in a company has its own, as nobody has business with them.

const MOST := 6
const NEAR := 95.0           # m, one comes into being no nearer than this, except as the player gets there
const FAR := 130.0
const GONE := 165.0

class Stroller:
	var node: Human
	var line := 0
	var at := 0.0            # points along the line
	var way := 1             # up or down it
	var side := 0.0          # m to the right of the middle
	var pace := 1.2

var world: World
var hour := 10.0
var raining := false
var list: Array[Stroller] = []
var _lines: Array[PackedVector3Array] = []
var _wide: Array[float] = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(w: World) -> void:
	world = w
	for q: Dictionary in w.net.get("riverwalk", {}).get("walks", []):
		if q.w < 2.9 or q.pts.size() < 90:
			continue
		var line := PackedVector3Array()
		for i in q.pts.size() / 3:
			line.append(Vector3(q.pts[i * 3], q.pts[i * 3 + 1], q.pts[i * 3 + 2]))
		_lines.append(line)
		_wide.append(q.w)


## Where the player is, once a picture.
func near(focus: Vector3, delta: float) -> void:
	if _lines.is_empty():
		return
	_t -= delta
	if _t <= 0.0:
		_t = 1.5
		_more(focus)
	for i in range(list.size() - 1, -1, -1):
		if not _go(list[i], focus, delta):
			list[i].node.queue_free()
			list.remove_at(i)


func most() -> int:
	return int(MOST * clampf(Traffic.DEMAND[int(hour) % 24], 0.0, 1.0) * (0.4 if raining else 1.0))


func _more(focus: Vector3) -> void:
	if list.size() >= most():
		return
	var best := -1
	var gap := FAR * FAR
	var k := 0
	for i in _lines.size():
		# Every fourth point will do to see whether the walk is near at all.
		for j in range(0, _lines[i].size(), 4):
			var d := _lines[i][j].distance_squared_to(focus)
			if d < gap:
				gap = d
				best = i
				k = j
	if best < 0:
		return
	# The first of them are there already as the player comes along; later ones come from farther off.
	var first := list.is_empty() and gap > 60.0 * 60.0
	for n in mini(3, most()) if first else 1:
		var s := Stroller.new()
		s.line = best
		var line := _lines[best]
		var up := 1 if _rng.randf() < 0.5 else -1
		var j := k
		var far := _rng.randf_range(65.0 if first else NEAR, FAR)
		while j > 0 and j < line.size() - 1 and line[j].distance_to(focus) < far:
			j += up
		if line[j].distance_to(focus) < NEAR and not first:
			return
		s.at = clampf(j, 0.0, line.size() - 1.01)
		s.way = -up if _rng.randf() < 0.75 else up
		s.side = _rng.randf_range(0.35, _wide[best] / 2.0 - 0.6)
		s.node = Human.make(_rng.randi() % 1000000)
		s.node.umbrella = raining and _rng.randf() < 0.7
		s.node.phone = not s.node.umbrella and _rng.randf() < 0.1
		s.pace = _rng.randf_range(1.0, 1.4) * (1.0 - 0.28 * maxf(0.0, s.node.look.age - 0.6))
		add_child(s.node)
		s.node.position = _place(s)
		list.append(s)


func _place(s: Stroller) -> Vector3:
	var line := _lines[s.line]
	var i := clampi(int(s.at), 0, line.size() - 2)
	var f := (line[i + 1] - line[i]).normalized() * s.way
	var p := line[i].lerp(line[i + 1], s.at - i) + f.cross(Vector3.UP).normalized() * s.side
	return Vector3(p.x, world.ground(p, p.y, p.y + 1.6), p.z)


func _go(s: Stroller, focus: Vector3, delta: float) -> bool:
	var line := _lines[s.line]
	var i := clampi(int(s.at), 0, line.size() - 2)
	s.at += s.way * s.pace * delta / maxf(line[i].distance_to(line[i + 1]), 0.1)
	if s.at <= 0.0 or s.at >= line.size() - 1.0:
		# The end of the walk: back again, on the other side of it.
		s.way = -s.way
		s.at = clampf(s.at, 0.0, line.size() - 1.01)
	var to := _place(s)
	var f := to - s.node.position
	s.node.position = s.node.position.lerp(to, minf(1.0, delta * 6.0))
	f.y = 0.0
	if f.length() > 0.01:
		s.node.basis = s.node.basis.slerp(Basis.looking_at(f.normalized(), Vector3.UP), minf(1.0, delta * 6.0)).orthonormalized()
	s.node.walk(s.pace, delta)
	return s.node.position.distance_squared_to(focus) < GONE * GONE


func clear() -> void:
	for s in list:
		s.node.queue_free()
	list.clear()
