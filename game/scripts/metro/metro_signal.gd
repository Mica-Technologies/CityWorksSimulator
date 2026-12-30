class_name MetroSignal
extends Node3D
## A signal beside the track and the train stop that goes with it: an arm by the rail that stands up while the signal is red and would
## put the brakes on for whoever goes by. What it shows is MetroSim's; a train is stopped by MetroSim as well, not by the arm.
## The middle of the head is where this stands. X is to the right for whoever comes along, Z toward them.

const UP := 2.55                    # from the top of the rail to the middle of the head
const OUT := 1.95                   # from the middle of the track
const WALL := 2.25                  # where a tunnel's wall is
const ROWS := [-0.30, 0.0, 0.30]    # red below, yellow, green above
const SOOT := Color(0.030, 0.031, 0.034)
const GRAY := Color(0.22, 0.23, 0.23)
const RUST := Color(0.20, 0.135, 0.095)

static var _shapes := {}
static var _look: Array[Material] = []

var shows := -1
var roofed := false
var _lens: MeshInstance3D
var _arm: MeshInstance3D
var _up := false


## Where the head of a signal is and which way it faces.
static func place(net: MetroNet, s: Dictionary) -> Transform3D:
	var t: MetroNet.Track = net.tracks[s.t]
	var d := t.dir(s.s) * float(s.way)
	d.y = 0.0
	d = d.normalized()
	return Transform3D(Basis.looking_at(d, Vector3.UP), t.at(s.s) + d.cross(Vector3.UP) * _side(t, s) * OUT + Vector3(0, UP, 0))


## On the outer side, away from the other track: 1 when that is on the right of whoever comes along.
static func _side(t: MetroNet.Track, s: Dictionary) -> int:
	return (1 if t.k == 0 else -1) * int(s.way)


## What is written on it: the line, the track and how far along it is, in tens of meters.
static func number(net: MetroNet, s: Dictionary) -> String:
	var t: MetroNet.Track = net.tracks[s.t]
	return "%s%d %03d" % [net.lines[t.line].letter, t.k + 1, roundi(float(s.s) / 10.0)]


static func make(net: MetroNet, s: Dictionary) -> MetroSignal:
	var n := MetroSignal.new()
	var t: MetroNet.Track = net.tracks[s.t]
	var side := _side(t, s)
	n.transform = place(net, s)
	n.roofed = t.roofed(s.s)
	var other: MetroNet.Track = net.tracks[t.line + str(1 - t.k)]
	var apart := 1e9
	var c := t.at(s.s)
	for j in other.pts.size() - 1:
		if absf(other.pts[j].x - c.x) + absf(other.pts[j].z - c.z) < 60.0:
			apart = minf(apart, Geometry3D.get_closest_point_to_segment(c, other.pts[j], other.pts[j + 1]).distance_to(c))
	# The third rail is on the outer side where the tracks lie far apart; the train stop is on the other one.
	var by := side if apart < 6.0 else -side
	n._put(_shape("head %d %s" % [side, n.roofed], _head.bind(float(side), n.roofed)))
	n._put(_shape("stop %d %d %s" % [side, by, n.roofed], _stop.bind(float(side), float(by), n.roofed)))
	n._lens = n._put(_shape("lens", _glass))
	n._arm = n._put(_shape("arm %d %s" % [by, n.roofed], _lever.bind(float(by), n.roofed)))
	n._arm.position = Vector3(-side * OUT + by * 1.06, -UP - 0.055, 0.0)
	n._arm.rotation.x = PI / 2.0
	var l := MetroKit.words(n, number(net, s), Vector3(0, -0.68, 0.003), 0.085, Color(0.03, 0.03, 0.03))
	l.visibility_range_end = 45.0
	return n


func _put(m: Mesh) -> MeshInstance3D:
	var mi := MetroKit.node(self, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if roofed:
		mi.layers = MetroSquares.LAYER
		mi.set_instance_shader_parameter("below", 1.0)
	return mi


## 0 red, 1 yellow, 2 green. `busy` while a train is over the arm: it only comes up behind the last car.
func show_(a: int, busy: bool) -> void:
	var first := shows < 0
	if a != shows:
		shows = a
		if _look.is_empty():
			for c: Color in [Color(1.0, 0.06, 0.04), Color(1.0, 0.62, 0.05), Color(0.1, 1.0, 0.45)]:
				_look.append(MetroKit.glow(c, 3.0))
		_lens.material_override = _look[a]
		_lens.position.y = ROWS[a]
	var up := a == 0 and not (busy and not _up)
	if up != _up:
		_up = up
		var to := 0.0 if up else PI / 2.0
		if first:
			_arm.rotation.x = to
		else:
			create_tween().tween_property(_arm, "rotation:x", to, 0.5).set_trans(Tween.TRANS_SINE)


# ---------------------------------------------------------------- shapes

static func _shape(id: String, fill: Callable) -> ArrayMesh:
	if not _shapes.has(id):
		var k := MetroKit.new()
		fill.call(k)
		_shapes[id] = k.mesh()
	return _shapes[id]


static func _head(k: MetroKit, side: float, roof: bool) -> void:
	var l := 0.17 if roof else 0.0
	# A plate behind it, so that the lamps stand out against whatever is there.
	k.soft(Vector3(-0.23, -0.54, -0.035), Vector3(0.23, 0.54, -0.022), SOOT, MetroKit.PAINT, l * 0.6, 0.006)
	for i in 3:
		var y: float = ROWS[i]
		k.soft(Vector3(-0.142, y - 0.146, -0.20), Vector3(0.142, y + 0.146, 0.0), SOOT * 1.5, MetroKit.PAINT, l, 0.016)
		k.turned(Vector3(0, y, 0), Vector3.BACK, [Vector2(0.112, 0.0), Vector2(0.112, 0.012), Vector2(0.092, 0.016), Vector2(0.086, 0.008)], SOOT * 1.8, MetroKit.PAINT, l, 16)
		k.disc(Vector3(0, y, 0.010), Vector3.BACK, 0.088, [Color(0.11, 0.012, 0.010), Color(0.12, 0.070, 0.008), Color(0.010, 0.075, 0.035)][i], MetroKit.PAINT, l, 16)
		# The hood: open below, so that rain and dust fall out.
		for j in 10:
			var a := deg_to_rad(-25.0 + 23.0 * j)
			var b := deg_to_rad(-25.0 + 23.0 * (j + 1))
			for q: Array in [[0.108, 1.0, SOOT * 1.8], [0.104, -1.0, SOOT * 0.6]]:
				var p0 := Vector3(cos(a), sin(a), 0)
				var p1 := Vector3(cos(b), sin(b), 0)
				var r: float = q[0]
				# Longer above than at the sides.
				var z0 := 0.12 + 0.10 * maxf(0.0, sin(a))
				var z1 := 0.12 + 0.10 * maxf(0.0, sin(b))
				k.bent([p0 * r + Vector3(0, y, 0), p1 * r + Vector3(0, y, 0), p1 * r + Vector3(0, y, z1), p0 * r + Vector3(0, y, z0)], [p0 * q[1], p1 * q[1], p1 * q[1], p0 * q[1]], q[2], MetroKit.PAINT, l)
		k.level = MetroKit.NEAR
		for e: float in [-1.0, 1.0]:
			k.box(Vector3(-0.158 if side > 0.0 else 0.140, y + e * 0.085 - 0.025, -0.045), Vector3(-0.140 if side > 0.0 else 0.158, y + e * 0.085 + 0.025, -0.012), GRAY, MetroKit.METAL, l)
			k.turned(Vector3(side * 0.122, y + e * 0.122, 0.0), Vector3.BACK, [Vector2(0.009, 0.0), Vector2(0.009, 0.007), Vector2(0.0, 0.009)], GRAY, MetroKit.METAL, l, 6)
		k.level = MetroKit.ALL
	k.soft(Vector3(-0.21, -0.755, -0.012), Vector3(0.21, -0.605, 0.0), Color(0.62, 0.62, 0.58), MetroKit.PAINT, 0.5 if roof else 0.0, 0.004)
	k.bar(Vector3(0, -0.60, -0.03), Vector3(0, -0.44, -0.03), 0.014, GRAY, MetroKit.METAL, l, 6)
	k.box(Vector3(-0.02, -0.74, -0.04), Vector3(0.02, -0.52, -0.012), GRAY, MetroKit.METAL, l, "b")
	var z := -0.27
	if roof:
		# On two arms from the wall, over and under the cables.
		var w := side * (WALL - OUT)
		k.bar(Vector3(0, -0.92, z), Vector3(0, 0.60, z), 0.030, GRAY, MetroKit.METAL, l, 10)
		for y: float in [0.52, -0.84]:
			k.bar(Vector3(0, y, z), Vector3(w, y, z), 0.026, GRAY, MetroKit.METAL, l, 8)
			k.soft(Vector3(minf(w, w - side * 0.018), y - 0.09, z - 0.09), Vector3(maxf(w, w - side * 0.018), y + 0.09, z + 0.09), GRAY, MetroKit.METAL, l, 0.005)
			k.level = MetroKit.NEAR
			for a: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				k.turned(Vector3(w - side * 0.018, y + a.y * 0.062, z + a.x * 0.062), Vector3(-side, 0, 0), [Vector2(0.012, 0.0), Vector2(0.012, 0.012), Vector2(0.0, 0.013)], RUST, MetroKit.METAL, l, 6)
			k.level = MetroKit.ALL
		# Its box on the wall, and the wires in a pipe.
		var b := w - side * 0.13
		k.soft(Vector3(minf(b, w), -1.34, -0.86), Vector3(maxf(b, w), -0.98, -0.58), GRAY * 1.1, MetroKit.PAINT, l, 0.012)
		k.pipe([Vector3(0, 0.30, -0.20), Vector3(0, 0.30, -0.44), Vector3(w * 0.75, 0.30, -0.72), Vector3(w * 0.75, -0.98, -0.72)], 0.014, SOOT * 2.0, MetroKit.PAINT, l, 6)
		k.level = MetroKit.NEAR
		k.box(Vector3(minf(b, b - side * 0.006), -1.20, -0.63), Vector3(maxf(b, b - side * 0.006), -1.12, -0.61), SOOT, MetroKit.METAL, l)
		k.level = MetroKit.ALL
	else:
		# Out in the open: a post on a footing, and rungs up the back for whoever has to see to it.
		k.bar(Vector3(0, -UP - 0.22, z), Vector3(0, 0.62, z), 0.055, GRAY, MetroKit.METAL, l, 12)
		k.turned(Vector3(0, 0.62, z), Vector3.UP, [Vector2(0.062, -0.03), Vector2(0.062, 0.0), Vector2(0.0, 0.03)], GRAY, MetroKit.METAL, l, 12)
		k.soft(Vector3(-0.22, -UP - 0.60, z - 0.22), Vector3(0.22, -UP - 0.10, z + 0.22), Color(0.40, 0.39, 0.37), MetroKit.CONCRETE, l, 0.03)
		k.soft(Vector3(-0.13, -UP - 0.10, z - 0.13), Vector3(0.13, -UP - 0.08, z + 0.13), GRAY, MetroKit.METAL, l, 0.005)
		for y: float in [0.30, -0.30]:
			k.box(Vector3(-0.05, y - 0.03, z), Vector3(0.05, y + 0.03, -0.19), GRAY, MetroKit.METAL, l)
		for x: float in [-0.17, 0.17]:
			k.bar(Vector3(x, -UP + 0.10, z - 0.20), Vector3(x, 0.45, z - 0.20), 0.016, GRAY, MetroKit.METAL, l, 6)
		var y := -UP + 0.30
		while y < 0.40:
			k.bar(Vector3(-0.17, y, z - 0.20), Vector3(0.17, y, z - 0.20), 0.011, GRAY, MetroKit.METAL, l, 5)
			y += 0.30
		for q: float in [-1.9, -0.75, 0.30]:
			for x: float in [-0.17, 0.17]:
				k.bar(Vector3(x, q, z - 0.20), Vector3(0, q, z), 0.011, GRAY, MetroKit.METAL, l, 5)
		k.soft(Vector3(-0.16, -1.75, z - 0.02), Vector3(0.16, -1.30, z + 0.20), GRAY * 1.1, MetroKit.PAINT, l, 0.012)
		k.bar(Vector3(0.09, -1.32, z + 0.10), Vector3(0.09, -0.40, z + 0.10), 0.014, SOOT * 2.0, MetroKit.PAINT, l, 6)


static func _glass(k: MetroKit) -> void:
	k.turned(Vector3.ZERO, Vector3.BACK, [Vector2(0.087, 0.012), Vector2(0.080, 0.024), Vector2(0.050, 0.034), Vector2(0.0, 0.038)], Color.WHITE, MetroKit.PAINT, 0.0, 16)


## The machine that moves the arm, bolted down beside the rail.
static func _stop(k: MetroKit, side: float, by: float, roof: bool) -> void:
	var l := 0.15 if roof else 0.0
	var mid := -side * OUT
	var a := mid + by * 0.93
	var b := mid + by * 1.20
	k.soft(Vector3(minf(a, b), -UP - 0.17, -0.62), Vector3(maxf(a, b), -UP - 0.015, -0.16), GRAY * 0.9, MetroKit.PAINT, l, 0.018)
	k.box(Vector3(minf(a, b), -UP - 0.17, -0.16), Vector3(maxf(a, b), -UP - 0.145, 0.14), RUST, MetroKit.METAL, l)
	k.level = MetroKit.NEAR
	for z: float in [-0.56, -0.22]:
		for q: float in [0.97, 1.16]:
			k.turned(Vector3(mid + by * q, -UP - 0.015, z), Vector3.UP, [Vector2(0.013, 0.0), Vector2(0.013, 0.010), Vector2(0.0, 0.011)], RUST, MetroKit.METAL, l, 6)
	for q: float in [0.985, 1.135]:
		k.box(Vector3(mid + by * q - 0.012, -UP - 0.150, -0.045), Vector3(mid + by * q + 0.012, -UP - 0.025, 0.045), RUST, MetroKit.METAL, l)
	k.bar(Vector3(mid + by * 0.97, -UP - 0.055, 0), Vector3(mid + by * 1.15, -UP - 0.055, 0), 0.014, GRAY, MetroKit.METAL, l, 8)
	k.bar(Vector3(mid + by * 1.02, -UP - 0.10, -0.16), Vector3(mid + by * 1.02, -UP - 0.10, 0.0), 0.012, GRAY, MetroKit.METAL, l, 6)
	k.level = MetroKit.ALL


## The arm, standing up from its pin. It lies down toward the train when the way is clear.
static func _lever(k: MetroKit, _by: float, roof: bool) -> void:
	var l := 0.34 if roof else 0.0
	var c := Color(0.86, 0.55, 0.035)
	k.soft(Vector3(-0.022, -0.02, -0.014), Vector3(0.022, 0.150, 0.014), c, MetroKit.PAINT, l, 0.005)
	k.soft(Vector3(-0.060, 0.135, -0.018), Vector3(0.060, 0.180, 0.018), c, MetroKit.PAINT, l, 0.007)
