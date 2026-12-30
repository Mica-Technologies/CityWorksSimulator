class_name MetroBed
extends Node3D
## What lies along the metro's tracks, near whoever is there: clips and plates that hold the rails, the board over the third rail and
## its insulators, and in the tunnel cables on brackets, a pipe and places to step out of the way. The map has the plain rails, slab
## and walls; this is put round them. A shape is 4 metres long and goes on each stretch between two points of a track, 48 metres of
## them to one MultiMesh, so that what is farther off is drawn simply.

const LONG := 4.0
const MANY := 12
const FAR := 150.0
const WALL := 2.25                  # from the middle of the outer track to the wall of the tunnel

const IRON := Color(0.075, 0.072, 0.070)
const RUST := Color(0.19, 0.125, 0.085)
const HOOD := Color(0.60, 0.42, 0.10)

static var _shapes := {}

var net: MetroNet
var _on := {}                       # "warp0 12": Node3D
var _last := Vector3.INF


## `under` when what is below the ground is to be seen, `some` when there is anybody to see any of it.
func update(at: Vector3, some: bool, under: bool) -> void:
	if not some:
		if not _on.is_empty():
			for n: Node3D in _on.values():
				n.queue_free()
			_on.clear()
			_last = Vector3.INF
		return
	if at.distance_to(_last) > 12.0:
		_last = at
		for t: MetroNet.Track in net.tracks.values():
			if t.kind != "main":
				continue
			for c in ceili((t.pts.size() - 1) / float(MANY)):
				var a := t.pts[c * MANY]
				var b := t.pts[mini(t.pts.size() - 1, (c + 1) * MANY)]
				var id := "%s %d" % [t.id, c]
				var d := Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at)
				if d < FAR and not _on.has(id):
					_on[id] = _lay(t, c)
				elif d > FAR + 40.0 and _on.has(id):
					_on[id].queue_free()
					_on.erase(id)
	for n: Node3D in _on.values():
		n.visible = under or not n.get_meta("roofed")


func _lay(t: MetroNet.Track, c: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var other: MetroNet.Track = net.tracks[t.line + str(1 - t.k)]
	var sets := {}
	var roofed := true
	for i in range(c * MANY, mini((c + 1) * MANY, t.pts.size() - 1)):
		var a := t.pts[i]
		var b := t.pts[i + 1]
		var u := (t.s[i] + t.s[i + 1]) / 2.0
		var roof := t.roofed(u)
		roofed = roofed and roof
		# How far the other track is says on which side the third rail lies.
		var apart := 1e9
		for j in range(maxi(0, i - 12), mini(other.pts.size() - 1, i + 12)):
			apart = minf(apart, Geometry3D.get_closest_point_to_segment((a + b) / 2.0, other.pts[j], other.pts[j + 1]).distance_to((a + b) / 2.0))
		var there := net.stations.values().any(func(s: MetroNet.Station) -> bool: return s.line == t.line and u > s.at[t.k][0] - 2.0 and u < s.at[t.k][1] + 2.0)
		var kind := ("tunnel" if roof and not there else ("slab" if roof else "ties")) + ("_out" if apart > 6.0 else "_in") + ("_niche" if roof and not there and i % MANY == 6 else "")
		var d := b - a
		var out := Vector3(-d.z, 0, d.x).normalized() * (1.0 if t.k == 0 else -1.0)
		# X runs along the track with Z to the outer side of it.
		var x := d if Vector3.UP.cross(out).dot(d) > 0.0 else -d
		var from := a if x == d else b
		var li := func(k: int) -> float: return 0.0 if not roof else (0.24 if there else 0.075 + 0.17 * maxf(0.0, cos(PI * k * 4.0 / 10.0)))
		var l := [li.call(i), li.call(i + 1)]
		if x != d:
			l.reverse()
		if not sets.has(kind):
			sets[kind] = []
		sets[kind].append([Transform3D(Basis(x / LONG, Vector3.UP, out), from), Color(l[0] + 0.001, l[1] + 0.001, 0, 0)])
	var lamps := _lights(t, c)
	if not lamps.is_empty():
		sets.tunnel_lamp = lamps
	for kind: String in sets:
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.mesh = _shape(kind)
		m.instance_count = sets[kind].size()
		for i in m.instance_count:
			m.set_instance_transform(i, sets[kind][i][0])
			m.set_instance_custom_data(i, sets[kind][i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not kind.begins_with("ties"):
			mi.layers = MetroSquares.LAYER
			mi.set_instance_shader_parameter("below", 1.0)
		root.add_child(mi)
	root.set_meta("roofed", roofed)
	return root


## The fixtures round the lamps that the map has on the outer wall every 20 metres, counted along the middle of the line.
func _lights(t: MetroNet.Track, c: int) -> Array:
	var out := []
	var other: MetroNet.Track = net.tracks[t.line + str(1 - t.k)]
	var n := t.pts.size() - 1
	var step := (float(net.lines[t.line].length) + (300.0 if t.k == 0 or net.main != t.line else 225.0)) / n
	var stops := net.stations.values().filter(func(s: MetroNet.Station) -> bool: return s.line == t.line)
	for j in range(ceili(c * MANY * step / 20.0), ceili(mini((c + 1) * MANY, n) * step / 20.0)):
		var a := j * 20.0 / step
		var i := mini(floori(a), n - 1)
		var u := lerpf(t.s[i], t.s[i + 1], a - i)
		if not t.roofed(u + 2.0) or stops.any(func(s: MetroNet.Station) -> bool: return u > s.at[t.k][0] - 0.02 and u < s.at[t.k][1] - 0.02):
			continue
		# They hang square to the middle of the line, where the tracks part from it as well.
		var d := t.dir(u)
		d.y = 0.0
		d = d.normalized()
		if i < other.pts.size() - 1:
			var e := other.pts[i + 1] - other.pts[i]
			e.y = 0.0
			d = (d + e.normalized()).normalized()
		var side := Vector3(-d.z, 0, d.x) * (1.0 if t.k == 0 else -1.0)
		out.append([Transform3D(Basis(Vector3.UP.cross(side), Vector3.UP, side), t.pts[i].lerp(t.pts[i + 1], a - i) + side * WALL + Vector3(0, 3.06, 0)), Color(1, 1, 0, 0)])
	return out


## A lamp in a cage: X along the wall, Z into it. The map's own lamp, a bar 1 m long and 12 cm deep, is inside the glass.
static func _lamp(k: MetroKit) -> void:
	k.soft(Vector3(-0.58, -0.105, -0.022), Vector3(0.58, 0.115, 0.0), IRON * 2.4, MetroKit.METAL, 0.26, 0.006, "b")
	k.soft(Vector3(-0.512, -0.072, -0.133), Vector3(0.512, 0.072, -0.01), Color(1.0, 0.95, 0.84), MetroKit.LAMP, 0.95, 0.030, "b")
	for m: float in [-1.0, 1.0]:
		k.soft(Vector3(minf(m * 0.500, m * 0.575), -0.086, -0.146), Vector3(maxf(m * 0.500, m * 0.575), 0.086, -0.01), IRON * 2.0, MetroKit.PAINT, 0.30, 0.018, "b")
	# A hood over it, that keeps the light out of the operator's eyes.
	k.box(Vector3(-0.58, 0.088, -0.185), Vector3(0.58, 0.098, 0.0), IRON * 2.0, MetroKit.METAL, 0.36, "b")
	k.level = MetroKit.NEAR
	for i in 7:
		var x := -0.42 + 0.14 * i
		k.pipe([Vector3(x, -0.100, -0.015), Vector3(x, -0.092, -0.125), Vector3(x, -0.060, -0.158), Vector3(x, 0.060, -0.158), Vector3(x, 0.090, -0.130)], 0.0042, IRON * 1.5, MetroKit.METAL, 0.30, 5)
	for y: float in [-0.045, 0.045]:
		k.bar(Vector3(-0.51, y, -0.160), Vector3(0.51, y, -0.160), 0.0042, IRON * 1.5, MetroKit.METAL, 0.30, 5)
	for m: float in [-1.0, 1.0]:
		k.turned(Vector3(m * 0.545, -0.092, -0.022), Vector3.FORWARD, [Vector2(0.009, 0.0), Vector2(0.009, 0.008), Vector2(0.0, 0.009)], RUST, MetroKit.METAL, 0.3, 6)
	# The wires come out of the pipe along the wall (see below), by way of a box.
	k.soft(Vector3(0.62, 0.085, -0.075), Vector3(0.76, 0.225, 0.0), IRON * 2.6, MetroKit.METAL, 0.24, 0.008, "b")
	k.bar(Vector3(0.57, 0.02, -0.045), Vector3(0.69, 0.02, -0.045), 0.012, IRON * 2.4, MetroKit.METAL, 0.28, 6)
	k.bar(Vector3(0.69, 0.02, -0.045), Vector3(0.69, 0.10, -0.045), 0.012, IRON * 2.4, MetroKit.METAL, 0.28, 6)
	k.level = MetroKit.ALL


static func _shape(kind: String) -> ArrayMesh:
	if _shapes.has(kind):
		return _shapes[kind]
	if kind == "tunnel_lamp":
		var one := MetroKit.new()
		_lamp(one)
		_shapes[kind] = one.mesh()
		return _shapes[kind]
	# The light here is a share of what falls on the stretch (the shader's INSTANCE_CUSTOM).
	var k := MetroKit.new()
	var tunnel := kind.begins_with("tunnel")
	var slab := not kind.begins_with("ties")
	for z: float in [-0.753, 0.753]:
		# The foot of the rail, and what holds it.
		if slab:
			for m: float in [-1.0, 1.0]:
				k.bent([Vector3(0, -0.165, z + m * 0.075), Vector3(LONG, -0.165, z + m * 0.075), Vector3(LONG, -0.140, z + m * 0.030), Vector3(0, -0.140, z + m * 0.030)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], RUST, MetroKit.PAINT, 0.8)
		k.level = MetroKit.NEAR
		if slab:
			for i in 6:
				var x := (i + 0.5) * LONG / 6.0
				k.box(Vector3(x - 0.10, -0.17, z - 0.20), Vector3(x + 0.10, -0.150, z + 0.20), IRON * 1.7, MetroKit.PAINT, 0.75, "d")
				for m: float in [-1.0, 1.0]:
					k.box(Vector3(x - 0.025, -0.150, minf(z + m * 0.045, z + m * 0.115)), Vector3(x + 0.025, -0.115, maxf(z + m * 0.045, z + m * 0.115)), RUST * 1.3, MetroKit.METAL, 0.9, "d")
					k.bar(Vector3(x, -0.150, z + m * 0.150), Vector3(x, -0.105, z + m * 0.150), 0.016, RUST, MetroKit.METAL, 0.9, 6)
		k.level = MetroKit.ALL
	# The third rail: a steel rail under a board, on insulators.
	var o := 1.38 if "_out" in kind else -1.38
	k.box(Vector3(0, 0.035, o - 0.094), Vector3(LONG, 0.150, o + 0.094), IRON * 1.5, MetroKit.METAL, 0.5, "lrd")
	var top := [Vector2(-0.125, 0.105), Vector2(-0.130, 0.195), Vector2(-0.105, 0.225), Vector2(0.105, 0.225), Vector2(0.130, 0.195), Vector2(0.125, 0.105)]
	for i in top.size() - 1:
		var p: Vector2 = top[i]
		var q: Vector2 = top[i + 1]
		var n := Vector3(0, q.x - p.x, -(q.y - p.y)).normalized()
		k.bent([Vector3(0, p.y, o + p.x), Vector3(LONG, p.y, o + p.x), Vector3(LONG, q.y, o + q.x), Vector3(0, q.y, o + q.x)], [n, n, n, n], HOOD, MetroKit.PAINT, 0.95 if i == 2 else 0.7)
	k.level = MetroKit.NEAR
	k.box(Vector3(LONG / 2.0 - 0.10, 0.10, o - 0.134), Vector3(LONG / 2.0 + 0.10, 0.231, o + 0.134), HOOD * 0.8, MetroKit.PAINT, 0.8, "d")
	var low := -0.5 if slab else -0.2
	for x: float in [1.0, 3.0]:
		k.turned(Vector3(x, low, o), Vector3.UP, [Vector2(0.10, 0.0), Vector2(0.10, 0.04), Vector2(0.055, 0.07), Vector2(0.075, 0.12), Vector2(0.050, 0.16), Vector2(0.070, 0.21), Vector2(0.050, absf(low) + 0.035)], Color(0.40, 0.36, 0.31), MetroKit.PAINT, 0.7, 10)
	k.level = MetroKit.ALL
	if tunnel:
		var w := 2.25
		# Cables, on arms, with a slack to them; and the pipe for the fire department under them.
		for q: Array in [[2.145, 0.052, IRON], [2.345, 0.052, IRON], [2.545, 0.052, IRON * 1.5]]:
			for r: Array in [[MetroKit.NEAR, 8, 7], [MetroKit.FAR, 2, 4]]:
				k.level = r[0]
				for i: int in r[1]:
					var a: float = LONG * i / r[1]
					var b: float = LONG * (i + 1) / r[1]
					var sag := func(x: float) -> float: return -0.030 * absf(sin(PI * (x - 1.0) / 2.0))
					k.bar(Vector3(a, q[0] + sag.call(a), w - 0.115), Vector3(b, q[0] + sag.call(b), w - 0.115), q[1], q[2], MetroKit.PAINT, 0.8, r[2])
		k.level = MetroKit.ALL
		k.bar(Vector3(0, 0.95, w - 0.12), Vector3(LONG, 0.95, w - 0.12), 0.062, Color(0.30, 0.035, 0.025), MetroKit.PAINT, 0.85, 8)
		# The pipe with the wires of the lamps.
		k.bar(Vector3(0, 3.215, w - 0.045), Vector3(LONG, 3.215, w - 0.045), 0.016, IRON * 2.6, MetroKit.METAL, 0.8, 5)
		k.level = MetroKit.NEAR
		for x: float in [1.0, 3.0]:
			k.box(Vector3(x - 0.015, 3.185, w - 0.070), Vector3(x + 0.015, 3.245, w), RUST * 1.2, MetroKit.METAL, 0.8, "b")
			k.box(Vector3(x - 0.022, 2.04, w - 0.05), Vector3(x + 0.022, 2.68, w), RUST * 1.2, MetroKit.METAL, 0.8, "b")
			for y: float in [2.075, 2.275, 2.475]:
				k.box(Vector3(x - 0.022, y, w - 0.19), Vector3(x + 0.022, y + 0.016, w), RUST * 1.2, MetroKit.METAL, 0.9, "b")
		k.box(Vector3(1.96, 0.86, w - 0.20), Vector3(2.04, 1.03, w), RUST * 1.2, MetroKit.METAL, 0.8, "b")
		k.turned(Vector3(2.35, 0.95, w - 0.12), Vector3.RIGHT, [Vector2(0.062, -0.09), Vector2(0.085, -0.08), Vector2(0.085, 0.08), Vector2(0.062, 0.09)], Color(0.30, 0.035, 0.025), MetroKit.PAINT, 0.8, 12)
		k.level = MetroKit.ALL
	if kind.ends_with("_niche"):
		# A place to step out of the way: a dark recess with a white edge and a lamp over it.
		var f := 2.25 - 0.012
		var white := Color(0.62, 0.62, 0.58)
		for r: Array in [[3.02, 3.98, -0.5, 1.62, white, 0.0], [3.10, 3.90, -0.5, 1.54, Color(0.02, 0.02, 0.021), 0.002]]:
			k.quad(Vector3(r[0], r[2], f - r[5]), Vector3(r[1], r[2], f - r[5]), Vector3(r[1], r[3], f - r[5]), Vector3(r[0], r[3], f - r[5]), r[4], MetroKit.PAINT, 0.9, Vector3.FORWARD)
		k.bar(Vector3(3.5, 0.95, f - 0.10), Vector3(3.5, 0.95, f - 0.01), 0.02, IRON, MetroKit.PAINT, 0.4, 6)
		k.soft(Vector3(3.42, 1.68, f - 0.07), Vector3(3.58, 1.80, f + 0.01), Color(0.10, 0.28, 1.0), MetroKit.LAMP, 0.7, 0.01, "b")
	_shapes[kind] = k.mesh()
	return _shapes[kind]
