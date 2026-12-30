class_name RigBodies
extends RefCounted
## The bodies of the paving train: the milling machine, the sweeper, the paver, the roller and the truck that brings the
## mix. One mesh for each, with the lamps on it. What turns is made apart, see `roll`.

const PAINT := "#cf970d:0.42:0:0.8"
const PANEL := "#2c2e31:0.55"        # the dark lower panels
const GRATE := "#5d6164:0.6:0.4"
const MIX := "#121212:0.95:0:0"
const BED := "#8d9498:0.5:0.25"
const DIAL := Vector3(0.0, 1.40, 1.075)  # the middle of the kettle's thermometer, on its tail
const HINGE := Vector3(0, 1.10, 3.40)  # what the load truck's bed tips about


static func mesh(kind: String) -> ArrayMesh:
	var s := FineSolid.new()
	var k := {}
	match kind:
		"mill": _mill(s, k)
		"broom": _broom(s, k)
		"paver": _paver(s, k)
		"roller": _roller(s, k)
		"dump": _dump(s, k)
		"dump_bed": _bed(s)
		"dump_load": _load(s)
		"dump_gate": _gate(s)
		"heap": _heap(s)
		"kettle": _kettle(s, k)
		"plate": RigCloseup.compactor(s, PAINT)
		"tack":
			RigCloseup.tack(s)
			for x: float in [-0.855, 0.855]:
				Vehicles.block(k, "tail", Vector3(x - 0.08, 0.75, 3.18), Vector3(x + 0.08, 0.87, 3.22))
		"kettle_hand": s.box(Vector3(0, 0.026, 0), Vector3(0.0035, 0.040, 0.001), "#e2580a:0.4", 0.0)
	RigCloseup.dress(s, kind)
	var m := s.mesh()
	if not k.is_empty():
		var lamps := Vehicles.commit(k)
		for i in lamps.get_surface_count():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lamps.surface_get_arrays(i))
			m.surface_set_material(m.get_surface_count() - 1, lamps.surface_get_material(i))
	return m


## What turns, about its own middle: the roller's drum, a sweeper's wheel, its brush.
static func roll(kind: String) -> ArrayMesh:
	var s := FineSolid.new()
	match kind:
		"roll_drum":
			for e: float in [-1.0, 1.0]:
				s.turned(Vector3.ZERO, Vector3.RIGHT * e, [Vector2(0.62, 0.0), Vector2(0.62, 0.838), Vector2(0.608, 0.85), Vector2(0.56, 0.85), Vector2(0.56, 0.72)], "steel", 48)
				s.turned(Vector3.ZERO, Vector3.RIGHT * e, [Vector2(0.56, 0.72), Vector2(0.22, 0.72), Vector2(0.20, 0.80), Vector2(0.0, 0.80)], "black", 32, true)
				for i in 8:
					var a := i * TAU / 8.0
					s.turned(Vector3(0.72 * e, sin(a) * 0.38, cos(a) * 0.38), Vector3.RIGHT * e, [Vector2(0.055, 0.0), Vector2(0.055, 0.02), Vector2(0.0, 0.02)], "worn", 10, true)
		"roll_wheel":
			for e: float in [-1.0, 1.0]:
				s.turned(Vector3.ZERO, Vector3.RIGHT * e, [Vector2(0.44, 0.0), Vector2(0.435, 0.10), Vector2(0.40, 0.145), Vector2(0.30, 0.15), Vector2(0.27, 0.13)], "rubber", 30)
				s.turned(Vector3.ZERO, Vector3.RIGHT * e, [Vector2(0.27, 0.13), Vector2(0.25, 0.06), Vector2(0.12, 0.05), Vector2(0.10, 0.10), Vector2(0.0, 0.11)], "decal", 24)
				for i in 6:
					var a := i * TAU / 6.0
					s.rod(Vector3(0.05 * e, sin(a) * 0.17, cos(a) * 0.17), Vector3(0.075 * e, sin(a) * 0.17, cos(a) * 0.17), 0.013, "steel", 6)
			for i in 22:
				var a := i * TAU / 22.0
				for e: float in [-1.0, 1.0]:
					s.box(Transform3D(Basis(Vector3.RIGHT, a + e * 0.07), Vector3.ZERO).translated_local(Vector3(e * 0.065, 0.440, 0)) * Transform3D(Basis(Vector3.UP, e * 0.5), Vector3.ZERO), Vector3(0.062, 0.009, 0.020), "rubber", 0.0)
		"roll_brush":
			s.rod(Vector3(-1.70, 0, 0), Vector3(1.70, 0, 0), 0.10, "steel", 14)
			# Wafers of bristles, some longer than others, set a little askew.
			for i in 42:
				var x := -1.64 + i * 0.08
				var r := 0.375 + 0.012 * sin(i * 2.4)
				s.turned(Vector3(x, 0, 0), Vector3(1, 0.05 * sin(i * 1.7), 0.05 * cos(i * 1.7)).normalized(), [Vector2(0.10, -0.016), Vector2(r, -0.034), Vector2(r, 0.034), Vector2(0.10, 0.016)], "#2f3b22:0.95" if i % 3 else "#1c2415:0.95", 26, true)
			for i in 10:
				var a := i * TAU / 10.0
				s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO).translated_local(Vector3(0, 0.374, 0)), Vector3(1.64, 0.010, 0.012), "#3d4a2c:0.95", 0.0)
	return s.mesh()


# --- shapes

## A side outline in (z, y) made solid from x0 to x1, its corners rounded by `r` and its long edges cut by `bev`.
static func hull(s: Solid, line: Array, x0: float, x1: float, what: String, r := 0.06, bev := 0.025) -> void:
	var p := PackedVector2Array(line)
	if Solid.ccw(p):
		p.reverse()
	if r > 0.0:
		var o := PackedVector2Array()
		for i in p.size():
			var a := p[(i + p.size() - 1) % p.size()]
			var b := p[i]
			var c := p[(i + 1) % p.size()]
			var k := minf(r, minf(a.distance_to(b), b.distance_to(c)) * 0.45)
			var u := b + (a - b).normalized() * k
			var w := b + (c - b).normalized() * k
			for q in 5:
				var t := q / 4.0
				o.append(u.lerp(b, t).lerp(b.lerp(w, t), t))
		p = o
	var n := p.size()
	var side := PackedVector2Array()    # outward from each edge
	for i in n:
		var d := (p[(i + 1) % n] - p[i]).normalized()
		side.append(Vector2(-d.y, d.x))
	var out := PackedVector2Array()     # and at each corner
	var inner := PackedVector2Array()
	for i in n:
		var a := side[(i + n - 1) % n]
		var m := (a + side[i]).normalized()
		out.append(m)
		inner.append(p[i] - m * bev / maxf(0.35, m.dot(side[i])))
	s.use(what)
	var lo := minf(x0, x1)
	var hi := maxf(x0, x1)
	var tris := Geometry2D.triangulate_polygon(inner)
	for e: float in [-1.0, 1.0]:
		var x := hi if e > 0.0 else lo
		var f := Vector3.RIGHT * e
		for i in range(0, tris.size(), 3):
			s.tri(Vector3(x, inner[tris[i]].y, inner[tris[i]].x), Vector3(x, inner[tris[i + 1]].y, inner[tris[i + 1]].x), Vector3(x, inner[tris[i + 2]].y, inner[tris[i + 2]].x), f, f, f)
	for i in n:
		var j := (i + 1) % n
		var smooth := side[(i + n - 1) % n].dot(side[i]) > 0.6
		var next := side[i].dot(side[j]) > 0.6
		var a := out[i] if smooth else side[i]
		var b := out[j] if next else side[i]
		var na := Vector3(0, a.y, a.x)
		var nb := Vector3(0, b.y, b.x)
		s.quad4([Vector3(lo + bev, p[i].y, p[i].x), Vector3(lo + bev, p[j].y, p[j].x), Vector3(hi - bev, p[j].y, p[j].x), Vector3(hi - bev, p[i].y, p[i].x)], [na, nb, nb, na])
		for e: float in [-1.0, 1.0]:
			var f := Vector3.RIGHT * e
			var x := hi if e > 0.0 else lo
			s.quad4([Vector3(x - e * bev, p[i].y, p[i].x), Vector3(x - e * bev, p[j].y, p[j].x), Vector3(x, inner[j].y, inner[j].x), Vector3(x, inner[i].y, inner[i].x)], [(na + f).normalized(), (nb + f).normalized(), (nb + f).normalized(), (na + f).normalized()])


## A crawler: a belt of pads round two wheels, with rollers between them.
static func track(s: Solid, x: float, z: float, l: float, r: float, w: float) -> void:
	var half := l / 2.0 - r
	var ring := []
	for q: float in [1.0, -1.0]:
		for i in 9:
			var a := (PI / 2.0 - PI * i / 8.0) if q > 0.0 else (-PI / 2.0 - PI * i / 8.0)
			ring.append(Vector2(z + q * half + cos(a) * (r - 0.03), r + sin(a) * (r - 0.03)))
	hull(s, ring, x - w / 2.0 + 0.02, x + w / 2.0 - 0.02, "rubber", 0.0, 0.01)
	var way := half * 4.0 + TAU * r
	var n := int(way / 0.13)
	for i in n:
		var t := way * i / n
		var at: Vector2
		var a := 0.0
		if t < half * 2.0:
			at = Vector2(-half + t, r)
		elif t < half * 2.0 + PI * r:
			a = (t - half * 2.0) / r
			at = Vector2(half + sin(a) * r, cos(a) * r)
		elif t < half * 4.0 + PI * r:
			a = PI
			at = Vector2(half - (t - half * 2.0 - PI * r), -r)
		else:
			a = PI + (t - half * 4.0 - PI * r) / r
			at = Vector2(-half + sin(a) * r, cos(a) * r)
		s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(x, r + at.y, z + at.x)) * Transform3D(Basis.IDENTITY, Vector3(0, -0.018, 0)), Vector3(w / 2.0, 0.018, 0.045), "#232425:0.9", 0.0)
	for e: float in [-1.0, 1.0]:
		var o := Vector3.RIGHT * e
		var face := x + e * (w / 2.0 - 0.025)
		hull(s, [Vector2(z - half, r * 0.72), Vector2(z + half, r * 0.72), Vector2(z + half, r * 1.35), Vector2(z - half, r * 1.35)], face, face + e * 0.018, PANEL, 0.03, 0.004)
		for q: float in [-1.0, 1.0]:
			s.turned(Vector3(face, r, z + q * half), o, [Vector2(r * 0.70, 0.0), Vector2(r * 0.70, 0.03), Vector2(r * 0.55, 0.035), Vector2(r * 0.30, 0.02), Vector2(r * 0.28, 0.05), Vector2(0.0, 0.055)], "worn", 20)
		for i in 4:
			s.turned(Vector3(face, r * 0.45, z + (i - 1.5) * half * 0.42), o, [Vector2(r * 0.27, 0.0), Vector2(r * 0.27, 0.03), Vector2(0.0, 0.035)], "worn", 12, true)


## A handrail along points at foot height, with a middle bar.
static func rail(s: Solid, feet: Array, high := 1.0, what := PAINT) -> void:
	var up := Vector3(0, high, 0)
	for p: Vector3 in feet:
		s.rod(p, p + up, 0.019, what, 8)
	for h: float in [0.52, 1.0]:
		var bar := []
		for p: Vector3 in feet:
			bar.append(p + up * h)
		s.tube(bar, 0.019 if h > 0.9 else 0.014, what, 8)


## Rungs up the side of a machine at x, from low to high.
static func ladder(s: Solid, x: float, z: float, y0: float, y1: float, what := "black") -> void:
	for e: float in [-0.19, 0.19]:
		s.rod(Vector3(x, y0, z + e), Vector3(x, y1, z + e), 0.017, what, 8)
	for i in int((y1 - y0) / 0.29) + 1:
		s.box(Vector3(x, y0 + 0.03 + i * 0.29, z), Vector3(0.035, 0.012, 0.19), "steel", 0.004)


## What follows is only for a look from close by, if it is made for one.
static func _near(s: Solid, on: bool) -> void:
	if s is FineSolid:
		(s as FineSolid).level = FineSolid.NEAR if on else FineSolid.ALL


## Slots for air in a side: a dark field with slats in it.
static func louvre(s: Solid, x: float, k: float, y0: float, y1: float, z0: float, z1: float) -> void:
	_near(s, true)
	s.span(Vector3(minf(x, x + k * 0.006), y0, z0), Vector3(maxf(x, x + k * 0.006), y1, z1), "#0c0d0e:0.8", 0.0)
	var n := int((y1 - y0) / 0.055)
	for i in n:
		s.box(Transform3D(Basis(Vector3.BACK, k * 0.6), Vector3(x + k * 0.012, y0 + (i + 0.5) * (y1 - y0) / n, (z0 + z1) / 2.0)), Vector3(0.018, 0.004, (z1 - z0) / 2.0 - 0.01), PANEL, 0.0)
	_near(s, false)


## A door in a side: the gap round it, two hinges and a latch.
static func door(s: Solid, x: float, k: float, y0: float, y1: float, z0: float, z1: float) -> void:
	_near(s, true)
	var o := x + k * 0.0015
	for q: Array in [[y0, y0 + 0.008, z0, z1], [y1 - 0.008, y1, z0, z1], [y0, y1, z0, z0 + 0.008], [y0, y1, z1 - 0.008, z1]]:
		s.span(Vector3(minf(x - k * 0.002, o), q[0], q[2]), Vector3(maxf(x - k * 0.002, o), q[1], q[3]), "#1a1a1a:0.9", 0.0)
	s.box(Vector3(x + k * 0.008, (y0 + y1) / 2.0, z1 - 0.09), Vector3(0.010, 0.045, 0.022), "black", 0.006)
	for y: float in [y0 + 0.10, y1 - 0.10]:
		s.rod(Vector3(x + k * 0.006, y - 0.035, z0 + 0.012), Vector3(x + k * 0.006, y + 0.035, z0 + 0.012), 0.009, "steel", 6)
	_near(s, false)


## Red and white tape across something, facing z.
static func tape(s: Solid, x0: float, x1: float, y: float, z: float, k: float, n := 8) -> void:
	for i in n:
		s.span(Vector3(lerpf(x0, x1, float(i) / n), y - 0.03, minf(z, z + k * 0.003)), Vector3(lerpf(x0, x1, float(i + 1) / n), y + 0.03, maxf(z, z + k * 0.003)), "decal" if i % 2 else "red", 0.0)


static func canopy(s: Solid, k: Dictionary, z: float, l: float, w: float, floor_: float, h: float) -> void:
	for x: float in [-1.0, 1.0]:
		for q: float in [-1.0, 1.0]:
			s.box(Vector3(x * (w / 2.0 - 0.05), floor_ + h / 2.0, z + q * (l / 2.0 - 0.05)), Vector3(0.028, h / 2.0, 0.028), "black", 0.012)
			s.box(Vector3(x * (w / 2.0 - 0.05), floor_ + 0.01, z + q * (l / 2.0 - 0.05)), Vector3(0.065, 0.010, 0.065), "black", 0.004)
	var crown := func(p: Vector3) -> Vector3: return p + Vector3(0, 0.045 * (1.0 - pow(p.x / (w / 2.0 + 0.08), 2.0)), 0)
	s.box(Vector3(0, floor_ + h + 0.035, z), Vector3(w / 2.0 + 0.08, 0.035, l / 2.0 + 0.14), PAINT, 0.030, 5, crown)
	s.box(Vector3(0, floor_ + h - 0.012, z), Vector3(w / 2.0 - 0.01, 0.012, l / 2.0 + 0.04), "liner", 0.004)
	s.turned(Vector3(0, floor_ + h + 0.10, z), Vector3.UP, [Vector2(0.085, 0.0), Vector2(0.085, 0.03), Vector2(0.0, 0.03)], "black", 16, true)
	Vehicles.drum(k, "amber", Vector3(0, floor_ + h + 0.19, z), 0.065, 0.12, true)
	# Work lamps under its front edge.
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(x * (w / 2.0 - 0.16), floor_ + h - 0.075, z - l / 2.0 - 0.07), Vector3(0.075, 0.045, 0.035), "black", 0.012)
		_lamp(k, "head", Vector3(x * (w / 2.0 - 0.16), floor_ + h - 0.075, z - l / 2.0 - 0.108), 0.032, 0.012)


## A round lamp that faces along the machine.
static func _lamp(k: Dictionary, key: String, at: Vector3, r: float, deep := 0.03) -> void:
	var n := 16
	for q: float in [-1.0, 1.0]:
		var z := at.z + q * deep / 2.0
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var c := Vector3(at.x, at.y, z)
			var p := c + Vector3(cos(a), sin(a), 0) * r
			var w := c + Vector3(cos(b), sin(b), 0) * r
			if q > 0.0:
				Vehicles.quad(k, key, c, c, w, p)
			else:
				Vehicles.quad(k, key, c, c, p, w)


static func stack(s: Solid, at: Vector3, high: float) -> void:
	s.turned(at, Vector3.UP, [Vector2(0.095, 0.0), Vector2(0.095, high * 0.55), Vector2(0.05, high * 0.62), Vector2(0.05, high)], "worn", 18)
	s.tube([at + Vector3(0, high - 0.02, 0), at + Vector3(0, high + 0.07, 0.02), at + Vector3(0, high + 0.12, 0.11)], 0.052, "worn", 14, false)


# --- the machines

static func _mill(s: Solid, k: Dictionary) -> void:
	for e: float in [-1.0, 1.0]:
		for z: float in [-2.7, 2.7]:
			track(s, e * 0.94, z, 1.5, 0.30, 0.30)
			# A leg that goes up and down, in its sleeve.
			s.rod(Vector3(e * 0.94, 0.42, z), Vector3(e * 0.94, 1.25, z), 0.075, "rod", 18)
			s.turned(Vector3(e * 0.94, 0.86, z), Vector3.UP, [Vector2(0.15, 0.0), Vector2(0.17, 0.02), Vector2(0.17, 0.40)], PAINT, 20)
			hull(s, [Vector2(z - 0.24, 0.40), Vector2(z + 0.24, 0.40), Vector2(z + 0.12, 0.66), Vector2(z - 0.12, 0.66)], e * 0.94 - 0.17, e * 0.94 + 0.17, PAINT, 0.03, 0.012)
	# The body: a long nose down to the belt, the platform, the engine behind it.
	hull(s, [Vector2(-3.20, 1.12), Vector2(-3.52, 1.50), Vector2(-3.34, 1.90), Vector2(-1.4, 2.19), Vector2(1.34, 2.19), Vector2(1.42, 2.66), Vector2(3.05, 2.60), Vector2(3.42, 2.32), Vector2(3.46, 1.12)], -1.14, 1.14, PAINT, 0.10, 0.045)
	hull(s, [Vector2(-3.05, 1.02), Vector2(3.36, 1.02), Vector2(3.36, 1.36), Vector2(-3.18, 1.36)], -1.15, 1.15, PANEL, 0.05, 0.015)
	for e: float in [-1.0, 1.0]:
		louvre(s, e * 1.14, e, 1.62, 2.34, 2.10, 3.10)
		door(s, e * 1.14, e, 1.46, 2.42, 1.48, 2.02)
		door(s, e * 1.14, e, 1.44, 2.04, -1.30, -0.30)
		door(s, e * 1.14, e, 1.44, 2.02, -0.24, 0.90)
	for i in 11:
		s.span(Vector3(-0.92, 1.50 + i * 0.075, 3.44), Vector3(0.92, 1.525 + i * 0.075, 3.475 - maxf(0.0, i - 9) * 0.03), PANEL, 0.004)
	tape(s, -1.05, 1.05, 1.42, 3.46, 1.0)
	for i in 9:
		s.span(Vector3(-0.72, 2.655 - i * 0.004, 1.62 + i * 0.15), Vector3(0.72, 2.672 - i * 0.004, 1.70 + i * 0.15), PANEL, 0.004)
	stack(s, Vector3(-0.86, 2.62, 1.66), 0.62)
	# Water and fuel, filled from the top.
	for x: float in [-0.55, 0.45]:
		s.turned(Vector3(x, 2.06, -2.0 + x * 0.3), Vector3(0, 1, -0.14).normalized(), [Vector2(0.15, 0.0), Vector2(0.15, 0.08), Vector2(0.12, 0.10), Vector2(0.0, 0.10)], "black", 20)
	# The drum's box, right across the lane, its side plates on the ground and the teeth under it.
	hull(s, [Vector2(-0.42, 0.16), Vector2(-0.50, 0.78), Vector2(-0.24, 1.14), Vector2(0.84, 1.14), Vector2(1.10, 0.78), Vector2(1.02, 0.16)], -1.62, 1.62, PAINT, 0.07, 0.02)
	for e: float in [-1.0, 1.0]:
		hull(s, [Vector2(-0.62, 0.03), Vector2(-0.72, 0.13), Vector2(-0.56, 0.62), Vector2(1.16, 0.62), Vector2(1.32, 0.13), Vector2(1.22, 0.03)], e * 1.625, e * 1.68, PANEL, 0.05, 0.010)
		for z: float in [-0.25, 0.85]:
			s.rod(Vector3(e * 1.70, 0.50, z), Vector3(e * 1.70, 0.98, z), 0.035, "rod", 12)
			s.rod(Vector3(e * 1.70, 0.76, z), Vector3(e * 1.70, 1.10, z), 0.055, "black", 12)
		for i in 5:
			s.box(Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(e * 1.622, 0.88, -0.12 + i * 0.21)), Vector3(0.004, 0.115, 0.038), "black", 0.0)
	s.rod(Vector3(-1.6, 0.36, 0.3), Vector3(1.6, 0.36, 0.3), 0.29, "worn", 20)
	for i in 62:
		var a := i * 1.7
		s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(-1.57 + i * 0.0515, 0.36, 0.3)).translated_local(Vector3(0, 0.325, 0)) * Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3.ZERO), Vector3(0.018, 0.045, 0.018), "steel", 0.0)
	_boom(s)
	# The platform, its rails, and a way up on the left.
	s.box(Vector3(0, 2.205, 0.62), Vector3(1.10, 0.020, 0.66), GRATE, 0.006)
	for i in 12:
		s.span(Vector3(-1.06, 2.224, 0.02 + i * 0.105), Vector3(1.06, 2.231, 0.035 + i * 0.105), "#3c3f42:0.7", 0.0)
	canopy(s, k, 0.62, 1.36, 2.14, 2.22, 2.08)
	rail(s, [Vector3(1.09, 2.2, -0.02), Vector3(1.09, 2.2, 0.62), Vector3(1.09, 2.2, 1.26)])
	rail(s, [Vector3(-1.09, 2.2, -0.02), Vector3(-1.09, 2.2, 0.60)])
	ladder(s, -1.20, 0.94, 1.18, 3.05)
	for x: float in [-0.78, 0.78]:
		s.box(Vector3(x, 1.68, -3.47), Vector3(0.12, 0.085, 0.05), "black", 0.02)
		_lamp(k, "head", Vector3(x, 1.68, -3.525), 0.062)
		_lamp(k, "tail", Vector3(x * 1.2, 1.30, 3.49), 0.055)


## The mill's belt: one straight arm out ahead of it that lifts what it cuts into a truck.
static func _boom(s: Solid) -> void:
	var a := Vector3(0, 1.28, -2.95)
	var b := Vector3(0, 3.30, -7.55)
	var l := a.distance_to(b)
	var was := s.at
	s.at = Transform3D(Basis.looking_at(b - a, Vector3.UP), a)
	for e: float in [-1.0, 1.0]:
		# A box girder each side, with its bracing.
		s.span(Vector3(e * 0.47 - 0.03, 0.20, -l), Vector3(e * 0.47 + 0.03, 0.29, 0.0), PAINT, 0.010)
		s.span(Vector3(e * 0.47 - 0.03, -0.18, -l + 0.12), Vector3(e * 0.47 + 0.03, -0.10, 0.0), PAINT, 0.010)
		var n := 9
		for i in n:
			var z0 := -l * i / n - 0.02
			var z1 := -l * (i + 1) / n + 0.04
			s.rod(Vector3(e * 0.47, -0.12 if i % 2 else 0.22, z0), Vector3(e * 0.47, 0.22 if i % 2 else -0.12, z1), 0.020, PAINT, 8)
		s.span(Vector3(e * 0.445 - 0.004, 0.02, -l + 0.05), Vector3(e * 0.445 + 0.004, 0.30, -0.02), PANEL, 0.0)
	# The belt over its rollers, cleats on it, and the head that throws it off.
	s.span(Vector3(-0.42, 0.11, -l), Vector3(0.42, 0.13, 0.0), "rubber", 0.0)
	s.span(Vector3(-0.42, -0.06, -l), Vector3(0.42, -0.04, 0.0), "rubber", 0.0)
	for i in 24:
		s.span(Vector3(-0.38, 0.13, -l * (i + 0.5) / 24.0 - 0.012), Vector3(0.38, 0.155, -l * (i + 0.5) / 24.0 + 0.012), "#2a2a2b:0.9", 0.0)
	for z: float in [-0.02, -l]:
		s.rod(Vector3(-0.46, 0.035, z), Vector3(0.46, 0.035, z), 0.095, "rubber", 16)
	hull(s, [Vector2(-l - 0.26, -0.22), Vector2(-l - 0.30, 0.34), Vector2(-l + 0.10, 0.42), Vector2(-l + 0.75, 0.36), Vector2(-l + 0.75, 0.30), Vector2(-l - 0.05, 0.30), Vector2(-l - 0.20, 0.10), Vector2(-l - 0.20, -0.22)], -0.52, 0.52, PAINT, 0.03, 0.012)
	s.at = was
	# What holds it up: a post on the nose, and a stay to each side.
	var hold := a.lerp(b, 0.50)
	for e: float in [-1.0, 1.0]:
		s.rod(Vector3(e * 0.62, 1.95, -3.05), Vector3(e * 0.62, 2.72, -3.25), 0.038, PAINT, 12)
		s.rod(Vector3(e * 0.62, 2.70, -3.25), hold + Vector3(e * 0.50, 0.27, 0), 0.016, "steel", 8)
		s.rod(Vector3(e * 0.62, 1.30, -3.3), a.lerp(b, 0.30) + Vector3(e * 0.50, -0.12, 0), 0.040, "black", 12)
	s.rod(Vector3(-0.62, 2.72, -3.25), Vector3(0.62, 2.72, -3.25), 0.030, PAINT, 12)


static func _broom(s: Solid, k: Dictionary) -> void:
	# The engine behind, under a sloping hood.
	hull(s, [Vector2(0.62, 0.52), Vector2(0.60, 0.98), Vector2(0.74, 1.40), Vector2(1.55, 1.36), Vector2(2.02, 1.18), Vector2(2.08, 0.52)], -0.60, 0.60, PAINT, 0.10, 0.045)
	hull(s, [Vector2(-1.75, 0.42), Vector2(-1.80, 0.60), Vector2(0.66, 0.62), Vector2(2.05, 0.62), Vector2(2.05, 0.42)], -0.44, 0.44, "frame", 0.04, 0.012)
	for e: float in [-1.0, 1.0]:
		louvre(s, e * 0.60, e, 0.80, 1.16, 1.28, 1.90)
		door(s, e * 0.60, e, 0.66, 1.26, 0.76, 1.22)
	for i in 8:
		s.span(Vector3(-0.46, 0.66 + i * 0.06, 2.07), Vector3(0.46, 0.685 + i * 0.06, 2.095), PANEL, 0.004)
	s.span(Vector3(-0.66, 0.42, 2.06), Vector3(0.66, 0.58, 2.16), "black", 0.02)
	tape(s, -0.60, 0.60, 0.50, 2.16, 1.0)
	# The orange triangle that says it is slow.
	s.wall(PackedVector2Array([Vector2(-0.17, 1.16), Vector2(0.17, 1.16), Vector2(0.0, 1.44)]), 2.045, 2.055, "red")
	s.wall(PackedVector2Array([Vector2(-0.125, 1.185), Vector2(0.125, 1.185), Vector2(0.0, 1.395)]), 2.055, 2.060, "orange")
	s.rod(Vector3(0, 1.0, 2.02), Vector3(0, 1.20, 2.045), 0.014, "black", 8)
	stack(s, Vector3(0.42, 1.36, 0.90), 0.52)
	# The floor, a cowl ahead of the knees, a step each side, mudguards.
	s.box(Vector3(0, 0.675, 0.06), Vector3(0.68, 0.025, 0.76), GRATE, 0.008)
	hull(s, [Vector2(-0.70, 0.62), Vector2(-0.78, 0.86), Vector2(-0.70, 1.14), Vector2(-0.56, 1.14), Vector2(-0.52, 0.62)], -0.60, 0.60, PAINT, 0.05, 0.03)
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * 0.72, 0.44, 0.10), Vector3(0.09, 0.012, 0.22), GRATE, 0.004)
		for z: float in [-0.10, 0.30]:
			s.rod(Vector3(e * 0.66, 0.66, z), Vector3(e * 0.74, 0.44, z), 0.014, "black", 8)
		for z: float in [-0.95, 1.15]:
			var arc := []
			for i in 13:
				var a := lerpf(0.15, PI - 0.15, i / 12.0)
				arc.append(Vector2(z + cos(a) * 0.54, 0.44 + sin(a) * 0.54))
			s.sheet(arc, e * 0.60 if e > 0.0 else -0.98, e * 0.98 if e > 0.0 else -0.60, 0.014, "black")
			s.rod(Vector3(e * 0.30, 0.44, z), Vector3(e * 0.68, 0.44, z), 0.06, "frame", 12)
	canopy(s, k, 0.12, 1.50, 1.36, 0.70, 1.80)
	# The hood over the brush, its ends, the arms that carry it and a flap against stones.
	var over := []
	for i in 23:
		var a := lerpf(0.10, 2.65, i / 22.0)
		over.append(Vector2(-2.2 + cos(a) * 0.47, 0.42 + sin(a) * 0.47))
	RigCloseup.curved(s, over, -1.74, 1.74, PAINT)
	for e: float in [-1.0, 1.0]:
		var end := [Vector2(-2.2, 0.34)]
		for q: Vector2 in over:
			end.append(q)
		hull(s, end, e * 1.735, e * 1.755, PAINT, 0.0, 0.004)
		s.turned(Vector3(e * 1.755, 0.42, -2.2), Vector3.RIGHT * e, [Vector2(0.11, 0.0), Vector2(0.11, 0.06), Vector2(0.07, 0.10), Vector2(0.0, 0.10)], "black", 18)
		s.tube([Vector3(e * 0.36, 0.52, -1.35), Vector3(e * 0.36, 0.70, -1.62), Vector3(e * 0.36, 0.84, -1.95)], 0.045, "black", 12)
		s.rod(Vector3(e * 0.18, 0.62, -1.15), Vector3(e * 0.18, 0.86, -1.90), 0.024, "rod", 10)
		s.box(Vector3(e * 0.52, 0.98, -0.78), Vector3(0.085, 0.065, 0.05), "black", 0.016)
		_lamp(k, "head", Vector3(e * 0.52, 0.98, -0.835), 0.050)
		_lamp(k, "tail", Vector3(e * 0.52, 0.72, 2.10), 0.045)
	s.sheet([Vector2(-1.74, 0.46), Vector2(-1.70, 0.28), Vector2(-1.71, 0.10)], -1.70, 1.70, 0.010, "rubber")
	s.tube([Vector3(0.30, 0.62, -0.85), Vector3(0.62, 0.72, -1.30), Vector3(1.30, 0.93, -2.05), Vector3(1.80, 0.70, -2.18), Vector3(1.82, 0.44, -2.2)], 0.016, "hose", 8)


static func _paver(s: Solid, k: Dictionary) -> void:
	for e: float in [-1.0, 1.0]:
		track(s, e * 0.95, 0.2, 3.3, 0.36, 0.38)
	# The body, its engine under a hood that falls away toward the hopper.
	hull(s, [Vector2(-1.12, 0.66), Vector2(-1.12, 1.30), Vector2(-0.95, 1.52), Vector2(0.24, 1.80), Vector2(1.74, 1.80), Vector2(1.82, 0.66)], -1.16, 1.16, PAINT, 0.07, 0.035)
	hull(s, [Vector2(-1.02, 0.74), Vector2(1.74, 0.74), Vector2(1.74, 1.02), Vector2(-1.06, 1.02)], -1.17, 1.17, PANEL, 0.04, 0.012)
	for i in 9:
		var z := -0.80 + i * 0.105
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.23), Vector3(0, 1.555 + (z + 0.80) * 0.236, z)), Vector3(0.70, 0.010, 0.030), PANEL, 0.004)
	for e: float in [-1.0, 1.0]:
		louvre(s, e * 1.16, e, 1.12, 1.42, -0.80, 0.10)
		door(s, e * 1.16, e, 1.08, 1.70, 0.34, 1.02)
		door(s, e * 1.16, e, 1.08, 1.70, 1.08, 1.66)
	stack(s, Vector3(-0.86, 1.66, -0.12), 0.72)
	# The hopper: a floor with two chains in it, wings on hinges, an apron ahead and the rollers that push the truck.
	s.span(Vector3(-1.06, 0.46, -3.02), Vector3(1.06, 0.64, -1.10), PANEL, 0.015)
	for i in 14:
		s.span(Vector3(-0.92, 0.64, -2.95 + i * 0.13), Vector3(0.92, 0.66, -2.92 + i * 0.13), "worn", 0.0)
	for e: float in [-1.0, 1.0]:
		var wing := Transform3D(Basis(Vector3.BACK, e * 0.88), Vector3(e * 1.05, 0.62, -2.06))
		var was := s.at
		s.at = s.at * wing
		s.span(Vector3(minf(0.0, e * 0.95), -0.02, -0.95), Vector3(maxf(0.0, e * 0.95), 0.02, 0.92), PAINT, 0.010)
		for i in 4:
			s.span(Vector3(minf(e * 0.05, e * 0.92), -0.08, -0.90 + i * 0.58), Vector3(maxf(e * 0.05, e * 0.92), -0.015, -0.84 + i * 0.58), PAINT, 0.006)
		s.span(Vector3(minf(e * 0.02, e * 0.93), 0.02, -0.93), Vector3(maxf(e * 0.02, e * 0.93), 0.028, 0.90), "worn", 0.0)
		s.at = was
		s.rod(Vector3(e * 1.05, 0.62, -3.02), Vector3(e * 1.05, 0.62, -1.12), 0.035, "black", 12)
		s.rod(Vector3(e * 0.98, 0.50, -1.45), Vector3(e * 1.42, 0.98, -1.45), 0.032, "rod", 10)
		# A wall behind each wing closes the hopper.
		s.wall(PackedVector2Array([Vector2(e * 1.04, 0.60), Vector2(e * 1.66, 1.36), Vector2(e * 1.10, 1.36)]), -1.15, -1.11, PAINT)
		s.turned(Vector3(e * 0.62 - 0.32, 0.50, -3.16), Vector3.RIGHT, [Vector2(0.0, 0.0), Vector2(0.115, 0.0), Vector2(0.12, 0.02), Vector2(0.12, 0.62), Vector2(0.115, 0.64), Vector2(0.0, 0.64)], "worn", 20)
	s.span(Vector3(-1.10, 0.36, -3.10), Vector3(1.10, 0.50, -3.00), PAINT, 0.015)
	s.sheet([Vector2(-3.02, 0.50), Vector2(-3.10, 0.66), Vector2(-3.09, 0.80)], -1.04, 1.04, 0.018, "rubber")
	# The arms that tow the screed, the auger ahead of it, the screed, a walk behind it.
	for e: float in [-1.0, 1.0]:
		hull(s, [Vector2(-0.62, 0.74), Vector2(-0.62, 0.92), Vector2(1.55, 0.96), Vector2(2.62, 0.62), Vector2(2.62, 0.40), Vector2(1.45, 0.76)], e * 1.22, e * 1.33, PAINT, 0.05, 0.015)
		s.turned(Vector3(e * 1.33, 0.83, -0.45), Vector3.RIGHT * e, [Vector2(0.08, 0.0), Vector2(0.08, 0.03), Vector2(0.0, 0.035)], "steel", 16)
		s.rod(Vector3(e * 1.05, 1.52, 1.86), Vector3(e * 1.18, 0.55, 2.52), 0.030, "rod", 10)
		s.rod(Vector3(e * 1.05, 1.52, 1.86), Vector3(e * 1.12, 1.02, 2.20), 0.050, "black", 12)
		s.span(Vector3(e * 1.69 - 0.02, 0.02, 1.92), Vector3(e * 1.69 + 0.02, 0.44, 3.02), PAINT, 0.012)
		s.rod(Vector3(e * 1.60, 0.40, 2.60), Vector3(e * 1.60, 0.80, 2.60), 0.018, "steel", 8)
		s.rod(Vector3(e * 1.60, 0.80, 2.52), Vector3(e * 1.60, 0.80, 2.68), 0.014, "black", 8)
	s.rod(Vector3(-1.62, 0.36, 2.06), Vector3(1.62, 0.36, 2.06), 0.05, "steel", 12)
	for e: float in [-1.0, 1.0]:
		# Two blades that wind outward.
		var n := 96
		for i in n:
			var a := i * TAU / 16.0
			var b := (i + 1) * TAU / 16.0
			var xa := e * (0.10 + 1.5 * i / n)
			var xb := e * (0.10 + 1.5 * (i + 1) / n)
			s.use("worn")
			var p := [Vector3(xa, 0.36 + sin(a) * 0.05, 2.06 + cos(a) * 0.05), Vector3(xa, 0.36 + sin(a) * 0.19, 2.06 + cos(a) * 0.19), Vector3(xb, 0.36 + sin(b) * 0.19, 2.06 + cos(b) * 0.19), Vector3(xb, 0.36 + sin(b) * 0.05, 2.06 + cos(b) * 0.05)]
			for f: float in [-1.0, 1.0]:
				var o := Vector3.RIGHT * f
				var d := o * 0.004
				s.quad4([p[0] + d, p[1] + d, p[2] + d, p[3] + d], [o, o, o, o])
	hull(s, [Vector2(2.38, 0.03), Vector2(2.36, 0.34), Vector2(2.48, 0.44), Vector2(2.96, 0.44), Vector2(3.04, 0.34), Vector2(3.04, 0.03)], -1.66, 1.66, PAINT, 0.03, 0.012)
	s.span(Vector3(-1.67, 0.015, 2.36), Vector3(1.67, 0.055, 3.06), "steel", 0.006)
	for x: float in [-1.1, -0.36, 0.36, 1.1]:
		s.box(Vector3(x, 0.452, 2.70), Vector3(0.26, 0.012, 0.17), PANEL, 0.006)
	s.span(Vector3(-1.62, 0.33, 3.06), Vector3(1.62, 0.36, 3.42), GRATE, 0.006)
	for i in 30:
		s.span(Vector3(-1.60 + i * 0.11, 0.36, 3.07), Vector3(-1.585 + i * 0.11, 0.366, 3.41), "#3c3f42:0.7", 0.0)
	tape(s, -1.62, 1.62, 0.29, 3.05, 1.0, 14)
	for x: float in [-1.40, 1.40]:
		_panel(s, Vector3(x, 0.44, 2.84))
	# The platform, wider than the machine: whoever drives sits out at the edge to see along it.
	s.box(Vector3(0, 1.875, 0.98), Vector3(1.44, 0.024, 0.74), GRATE, 0.008)
	for i in 14:
		s.span(Vector3(-1.40, 1.898, 0.28 + i * 0.105), Vector3(1.40, 1.905, 0.295 + i * 0.105), "#3c3f42:0.7", 0.0)
	for e: float in [-1.0, 1.0]:
		s.rod(Vector3(e * 1.14, 1.50, 0.98), Vector3(e * 1.40, 1.85, 0.98), 0.028, "black", 10)
		rail(s, [Vector3(e * 1.40, 1.89, 0.60), Vector3(e * 1.40, 1.89, 1.62)], 0.72)
		_lamp(k, "tail", Vector3(e * 1.02, 1.60, 1.84), 0.055)
		s.box(Vector3(e * 0.98, 1.44, -1.04), Vector3(0.09, 0.065, 0.05), "black", 0.016)
		_lamp(k, "head", Vector3(e * 0.98, 1.44, -1.095), 0.050)
	rail(s, [Vector3(-0.42, 1.89, 1.68), Vector3(0.42, 1.89, 1.68)], 0.95)
	for e: float in [-0.20, 0.20]:
		s.rod(Vector3(e - 0.70, 0.62, 1.92), Vector3(e - 0.70, 1.86, 1.80), 0.017, "black", 8)
	for i in 5:
		s.box(Vector3(-0.70, 0.66 + i * 0.27, 1.916 - i * 0.026), Vector3(0.20, 0.012, 0.035), "steel", 0.004)
	canopy(s, k, 0.98, 1.56, 2.86, 1.89, 2.05)


## The box at each end of the screed that the crew works it from.
static func _panel(s: Solid, at: Vector3) -> void:
	s.rod(at, at + Vector3(0, 0.62, 0), 0.028, "black", 10)
	var on := Transform3D(Basis(Vector3.RIGHT, 0.75), at + Vector3(0, 0.72, 0.02))
	s.box(on, Vector3(0.16, 0.035, 0.12), PAINT, 0.016)
	s.box(on.translated_local(Vector3(0, 0.036, 0)), Vector3(0.145, 0.004, 0.105), "#17191c:0.7", 0.003)
	s.box(on.translated_local(Vector3(-0.06, 0.042, -0.035)), Vector3(0.060, 0.002, 0.036), "screen", 0.0)
	for i in 6:
		s.turned(on * Vector3(-0.105 + i * 0.042, 0.040, 0.055), on.basis.y, [Vector2(0.012, 0.0), Vector2(0.012, 0.014), Vector2(0.0, 0.015)], ["grey", "grey", PAINT][i % 3], 10, true)
	s.turned(on * Vector3(0.090, 0.040, -0.035), on.basis.y, [Vector2(0.022, 0.0), Vector2(0.022, 0.020), Vector2(0.0, 0.024)], "red", 14)


static func _roller(s: Solid, k: Dictionary) -> void:
	for q: float in [-1.0, 1.0]:
		var side := func(l: Array) -> Array:
			var o := []
			for p: Vector2 in l:
				o.append(Vector2(p.x * q, p.y))
			return o
		# A hood over each drum, and a yoke down to its axle.
		hull(s, side.call([Vector2(0.92, 1.29), Vector2(0.90, 1.44), Vector2(1.10, 1.52), Vector2(2.05, 1.46), Vector2(2.36, 1.30), Vector2(2.40, 1.16), Vector2(2.24, 1.13), Vector2(2.10, 1.29)]), -0.96, 0.96, PAINT, 0.05, 0.035)
		for e: float in [-1.0, 1.0]:
			hull(s, side.call([Vector2(0.78, 1.32), Vector2(2.22, 1.32), Vector2(2.14, 1.00), Vector2(1.90, 0.52), Vector2(1.76, 0.42), Vector2(1.48, 0.42), Vector2(1.34, 0.52), Vector2(1.00, 0.86), Vector2(0.78, 0.92)]), e * 0.885, e * 0.965, PAINT, 0.09, 0.018)
			s.turned(Vector3(e * 0.965, 0.62, q * 1.62), Vector3.RIGHT * e, [Vector2(0.13, 0.0), Vector2(0.13, 0.025), Vector2(0.09, 0.045), Vector2(0.0, 0.045)], "black", 20)
			for i in 6:
				var a := i * TAU / 6.0
				s.rod(Vector3(e * 0.988, 0.62 + sin(a) * 0.108, q * 1.62 + cos(a) * 0.108), Vector3(e * 1.000, 0.62 + sin(a) * 0.108, q * 1.62 + cos(a) * 0.108), 0.011, "steel", 6)
			s.box(Vector3(e * 0.66, 1.34, q * 2.36), Vector3(0.10, 0.065, 0.045), "black", 0.018)
			_lamp(k, "head" if q < 0.0 else "tail", Vector3(e * 0.66, 1.34, q * 2.41), 0.050)
		# Water on the drum from a bar with nozzles, and a scraper to keep mix off it.
		s.rod(Vector3(-0.84, 1.12, q * 2.18), Vector3(0.84, 1.12, q * 2.18), 0.020, "steel", 10)
		for i in 9:
			s.rod(Vector3(-0.76 + i * 0.19, 1.12, q * 2.18), Vector3(-0.76 + i * 0.19, 1.06, q * 2.14), 0.011, "red", 6)
		s.box(Transform3D(Basis(Vector3.RIGHT, q * 0.5), Vector3(0, 0.98, q * 0.99)), Vector3(0.84, 0.05, 0.010), "rubber", 0.0)
		s.turned(Vector3(-0.42, 1.50, q * 1.45), Vector3.UP, [Vector2(0.085, 0.0), Vector2(0.085, 0.045), Vector2(0.0, 0.055)], "black", 18)
		for e: float in [-1.0, 1.0]:
			s.tube([Vector3(e * 0.70, 1.48, q * 1.02), Vector3(e * 0.70, 1.57, q * 1.02), Vector3(e * 0.70, 1.57, q * 1.26), Vector3(e * 0.70, 1.48, q * 1.26)], 0.011, "black", 8)
	# The middle: the joint it bends at, the engine's sides, steps, the platform.
	hull(s, [Vector2(-0.80, 0.52), Vector2(-0.88, 0.80), Vector2(-0.88, 1.27), Vector2(0.88, 1.27), Vector2(0.88, 0.80), Vector2(0.80, 0.52)], -0.66, 0.66, PANEL, 0.06, 0.03)
	s.rod(Vector3(0, 0.44, 0), Vector3(0, 0.60, 0), 0.16, "frame", 20)
	for e: float in [-1.0, 1.0]:
		hull(s, [Vector2(-0.34, 0.62), Vector2(-0.40, 1.22), Vector2(0.66, 1.22), Vector2(0.60, 0.62)], e * 0.66, e * 0.80, PAINT, 0.06, 0.025)
		louvre(s, e * 0.80, e, 0.76, 1.10, 0.08, 0.52)
		for i in 2:
			s.box(Vector3(e * 0.84, 0.50 + i * 0.36, -0.58), Vector3(0.12, 0.013, 0.17), GRATE, 0.004)
		for z: float in [-0.74, -0.42]:
			s.rod(Vector3(e * 0.92, 0.48, z), Vector3(e * 0.84, 1.30, z), 0.014, "black", 8)
	s.box(Vector3(0, 1.305, 0.10), Vector3(0.88, 0.024, 0.90), GRATE, 0.008)
	for i in 16:
		s.span(Vector3(-0.85, 1.328, -0.74 + i * 0.11), Vector3(0.85, 1.334, -0.725 + i * 0.11), "#3c3f42:0.7", 0.0)
	canopy(s, k, 0.10, 1.70, 1.70, 1.32, 1.95)
	for e: float in [-1.0, 1.0]:
		rail(s, [Vector3(e * 0.86, 1.32, -0.28), Vector3(e * 0.86, 1.32, 0.90)], 0.90)


## What is in the paver's hopper when it is full. The machine lets it down as it is laid.
static func _heap(s: Solid) -> void:
	var warp := func(p: Vector3) -> Vector3:
		var u := clampf(p.x / 1.34, -1.0, 1.0)
		var v := clampf(p.z / 0.90, -1.0, 1.0)
		if p.y < 0.0:
			return Vector3(p.x * 0.74, -0.30, p.z)
		return Vector3(p.x, 0.34 * (1.0 - u * u) * (1.0 - 0.55 * v * v) + 0.20 * u * u + 0.022 * sin(p.x * 17.0 + p.z * 5.0) * cos(p.z * 13.0 - p.x * 3.0), p.z)
	s.box(Vector3(0, 0.30, 0), Vector3(1.34, 0.30, 0.90), MIX, 0.0, 16, warp)


# --- the truck that brings the mix: its cab is the city's other trucks' and is put on by whoever builds it

static func _dump(s: Solid, k: Dictionary) -> void:
	RoadModels.under(s, 1.60, 3.36, -0.35)
	# The second axle behind, and springs between the two.
	s.rod(Vector3(-0.92, TrashModels.TYRE, 2.78), Vector3(0.92, TrashModels.TYRE, 2.78), 0.062, "frame", 12)
	s.turned(Vector3(0, TrashModels.TYRE, 2.78), Vector3.BACK, [Vector2(0.0, -0.20), Vector2(0.13, -0.18), Vector2(0.19, -0.08), Vector2(0.20, 0.05), Vector2(0.14, 0.16), Vector2(0.0, 0.19)], "frame", 18)
	s.span(Vector3(-0.75, 0.52, 3.32), Vector3(0.75, 0.68, 3.40), "black", 0.02)
	tape(s, -0.70, 0.70, 0.60, 3.40, 1.0)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(e * 0.90 - 0.14, 0.72, 3.28), Vector3(e * 0.90 + 0.14, 0.86, 3.37), "black", 0.015)
		_lamp(k, "tail", Vector3(e * 0.90, 0.79, 3.385), 0.055)
	# The ram behind the cab.
	s.rod(Vector3(0, 0.95, -0.95), Vector3(0, 1.75, -0.95), 0.10, "black", 16)


## Its bed, about the hinge near the tail: ribbed sides, a lip over the cab, and a floor that reaches out over the hopper.
static func _bed(s: Solid) -> void:
	var l := 4.25
	var t := 0.55
	s.span(Vector3(-1.18, 0.02, -l), Vector3(1.18, 0.12, t), BED, 0.01)
	for i in 9:
		s.span(Vector3(-0.60, -0.06, -l + 0.15 + i * 0.52), Vector3(0.60, 0.03, -l + 0.23 + i * 0.52), "frame", 0.0)
	for e: float in [-1.0, 1.0]:
		hull(s, [Vector2(-l, 0.08), Vector2(-l, 1.42), Vector2(t - 0.02, 1.42), Vector2(t + 0.03, 0.08)], e * 1.14, e * 1.20, BED, 0.02, 0.010)
		s.span(Vector3(e * 1.19 - 0.055, 1.36, -l), Vector3(e * 1.19 + 0.055, 1.46, t - 0.02), BED, 0.018)
		for i in 9:
			var z := -l + 0.10 + i * 0.565
			hull(s, [Vector2(z, 0.06), Vector2(z, 1.38), Vector2(z + 0.09, 1.38), Vector2(z + 0.09, 0.06)], e * 1.19, e * 1.25, BED, 0.01, 0.015)
		s.rod(Vector3(e * 1.14, 1.44, t - 0.05), Vector3(e * 1.14, 1.44, t + 0.08), 0.030, "steel", 10)
	s.span(Vector3(-1.18, 0.05, -l - 0.05), Vector3(1.18, 1.78, -l + 0.02), BED, 0.015)
	for i in 5:
		s.span(Vector3(-0.92 + i * 0.44, 0.10, -l - 0.10), Vector3(-0.84 + i * 0.44, 1.72, -l - 0.04), BED, 0.01)
	hull(s, [Vector2(-l - 0.80, 1.80), Vector2(-l - 0.80, 1.86), Vector2(-l + 0.03, 1.80), Vector2(-l + 0.03, 1.72)], -1.16, 1.16, BED, 0.0, 0.008)
	# The tarpaulin, rolled up at the front.
	s.rod(Vector3(-1.10, 1.90, -l - 0.10), Vector3(1.10, 1.90, -l - 0.10), 0.085, "#1d2a22:0.9", 14)


## The mix in it, from its floor up.
static func _load(s: Solid) -> void:
	s.box(Vector3(0, 0.45, -1.85), Vector3(1.13, 0.45, 2.34), MIX, 0.0, 12, func(p: Vector3) -> Vector3:
		return p if p.y < 0.0 else Vector3(p.x, p.y + 0.42 * (1.0 - pow(p.x / 1.13, 2.0)) * (0.65 + 0.35 * cos(p.z * 2.4)) + 0.02 * sin(p.x * 19.0 + p.z * 7.0) - 0.25 * pow(absf(p.z) / 2.34, 6.0), p.z))


## The gate at the back of the bed, hung from its top edge.
static func _gate(s: Solid) -> void:
	s.span(Vector3(-1.12, -1.34, -0.03), Vector3(1.12, 0.0, 0.03), BED, 0.012)
	for i in 5:
		s.span(Vector3(-0.98 + i * 0.47, -1.30, 0.03), Vector3(-0.90 + i * 0.47, -0.04, 0.075), BED, 0.01)
	for y: float in [-1.30, -0.08]:
		s.span(Vector3(-1.10, y, 0.03), Vector3(1.10, y + 0.06, 0.07), BED, 0.01)
	tape(s, -1.05, 1.05, -0.62, 0.076, 1.0, 10)


# --- the crack sealer's kettle

## A small trailer with a round tank in a jacket, a burner under it that is worked from the tail, a lid on top for the
## blocks, and the hose on its reel by the tongue.
static func _kettle(s: Solid, k: Dictionary) -> void:
	var paint := "#c4501a:0.42"
	# The trailer: two rails, a tongue that closes to the coupler, a jack with its wheel, chains.
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(e * 0.50 - 0.03, 0.40, -1.20), Vector3(e * 0.50 + 0.03, 0.50, 1.22), "black", 0.010)
		s.rod(Vector3(e * 0.50, 0.45, -1.15), Vector3(e * 0.04, 0.45, -2.02), 0.036, "black", 10)
		s.tube([Vector3(e * 0.09, 0.42, -1.92), Vector3(e * 0.14, 0.24, -2.02), Vector3(e * 0.06, 0.36, -2.18)], 0.009, "steel", 6)
	for z: float in [-1.17, -0.62, 0.62, 1.19]:
		s.span(Vector3(-0.50, 0.41, z - 0.03), Vector3(0.50, 0.49, z + 0.03), "black", 0.008)
	s.box(Vector3(0, 0.46, -2.12), Vector3(0.055, 0.045, 0.13), "steel", 0.03, 2)
	s.rod(Vector3(0, 0.50, -2.10), Vector3(0, 0.55, -2.02), 0.012, "steel", 8)
	s.rod(Vector3(0.12, 0.22, -1.78), Vector3(0.12, 0.92, -1.78), 0.030, "steel", 12)
	s.rod(Vector3(0.12, 0.92, -1.78), Vector3(0.24, 0.92, -1.78), 0.010, "steel", 8)
	s.rod(Vector3(0.24, 0.92, -1.78), Vector3(0.24, 1.00, -1.78), 0.015, "black", 8)
	s.turned(Vector3(0.095, 0.10, -1.78), Vector3.RIGHT, [Vector2(0.0, 0.0), Vector2(0.10, 0.0), Vector2(0.10, 0.05), Vector2(0.0, 0.05)], "rubber", 18, true)
	s.span(Vector3(0.085, 0.09, -1.80), Vector3(0.155, 0.24, -1.76), "steel", 0.004)
	# One axle, its wheels, fenders with a stay each.
	s.rod(Vector3(-0.72, 0.34, 0.12), Vector3(0.72, 0.34, 0.12), 0.034, "black", 12)
	for e: float in [-1.0, 1.0]:
		var o := Vector3.RIGHT * e
		s.turned(Vector3(e * 0.64, 0.34, 0.12), o, [Vector2(0.19, 0.0), Vector2(0.31, 0.0), Vector2(0.335, 0.025), Vector2(0.34, 0.10), Vector2(0.335, 0.175), Vector2(0.31, 0.20), Vector2(0.20, 0.20), Vector2(0.19, 0.17)], "rubber", 28)
		s.turned(Vector3(e * 0.64, 0.34, 0.12), o, [Vector2(0.19, 0.17), Vector2(0.17, 0.12), Vector2(0.09, 0.13), Vector2(0.07, 0.17), Vector2(0.0, 0.18)], "decal", 22)
		for i in 5:
			var a := i * TAU / 5.0
			s.rod(Vector3(e * 0.76, 0.34 + sin(a) * 0.12, 0.12 + cos(a) * 0.12), Vector3(e * 0.785, 0.34 + sin(a) * 0.12, 0.12 + cos(a) * 0.12), 0.011, "steel", 6)
		var arc := []
		for i in 15:
			var a := lerpf(0.05, PI - 0.05, i / 14.0)
			arc.append(Vector2(0.12 + cos(a) * 0.42, 0.36 + sin(a) * 0.42))
		s.sheet(arc, minf(e * 0.60, e * 0.88), maxf(e * 0.60, e * 0.88), 0.012, "black")
		s.rod(Vector3(e * 0.50, 0.47, 0.12), Vector3(e * 0.64, 0.77, 0.12), 0.014, "black", 8)
		# Tail lamps on a bracket, a reflector on the side.
		s.box(Vector3(e * 0.58, 0.50, 1.20), Vector3(0.10, 0.060, 0.030), "black", 0.014)
		_lamp(k, "tail", Vector3(e * 0.58, 0.50, 1.235), 0.042, 0.016)
		s.box(Vector3(e * 0.536, 0.45, -0.95), Vector3(0.004, 0.022, 0.045), "#d8780a:0.25", 0.004)
	s.span(Vector3(-0.50, 0.40, 1.17), Vector3(0.50, 0.50, 1.23), "black", 0.010)
	tape(s, -0.40, 0.40, 0.45, 1.231, 1.0, 6)
	# The tank in its jacket, with dished ends, bands and saddles.
	s.turned(Vector3(0, 1.02, 0), Vector3.BACK, [Vector2(0.0, -0.86), Vector2(0.26, -0.835), Vector2(0.42, -0.775), Vector2(0.48, -0.70), Vector2(0.48, 0.66), Vector2(0.42, 0.72), Vector2(0.0, 0.73)], paint, 40)
	for z: float in [-0.66, -0.02, 0.62]:
		s.turned(Vector3(0, 1.02, z), Vector3.BACK, [Vector2(0.480, -0.025), Vector2(0.488, -0.022), Vector2(0.488, 0.022), Vector2(0.480, 0.025)], "steel", 40)
	for z: float in [-0.52, 0.48]:
		var cup := PackedVector2Array([Vector2(-0.46, 0.49), Vector2(0.46, 0.49)])
		for i in 13:
			var a := lerpf(-0.42, -PI + 0.42, i / 12.0)
			cup.append(Vector2(cos(a) * 0.475, 1.02 + sin(a) * 0.475))
		s.wall(cup, z - 0.03, z + 0.03, "black")
	# The lid a block goes in by: a raised neck, the lid on its hinge, a handle, a splash of old sealer.
	s.box(Vector3(0, 1.50, -0.16), Vector3(0.23, 0.045, 0.21), paint, 0.015)
	s.box(Vector3(0, 1.560, -0.16), Vector3(0.255, 0.018, 0.235), "black", 0.012)
	s.rod(Vector3(-0.25, 1.562, 0.085), Vector3(0.25, 1.562, 0.085), 0.014, "steel", 10)
	s.tube([Vector3(-0.09, 1.575, -0.33), Vector3(-0.09, 1.635, -0.33), Vector3(0.09, 1.635, -0.33), Vector3(0.09, 1.575, -0.33)], 0.011, "steel", 8)
	s.box(Vector3(0.24, 1.44, -0.12), Vector3(0.035, 0.05, 0.10), "#0b0b0c:0.4", 0.02)
	# The burner's box at the tail, with a door, a gas line and what it is lit by.
	s.span(Vector3(-0.34, 0.50, 0.70), Vector3(0.34, 1.24, 1.06), paint, 0.030)
	s.span(Vector3(-0.27, 0.56, 1.058), Vector3(0.27, 0.86, 1.070), "black", 0.006)
	for i in 5:
		s.span(Vector3(-0.21, 0.61 + i * 0.045, 1.069), Vector3(0.21, 0.63 + i * 0.045, 1.073), "#050505:0.9", 0.0)
	s.rod(Vector3(0.19, 0.82, 1.075), Vector3(0.24, 0.82, 1.095), 0.010, "steel", 8)
	s.span(Vector3(-0.26, 0.92, 1.058), Vector3(0.26, 1.18, 1.072), "#17191c:0.7", 0.006)
	s.turned(Vector3(-0.16, 1.05, 1.070), Vector3.BACK, [Vector2(0.040, 0.0), Vector2(0.038, 0.030), Vector2(0.0, 0.034)], "red", 18)
	for i in 3:
		s.turned(Vector3(-0.03 + i * 0.10, 1.10, 1.070), Vector3.BACK, [Vector2(0.018, 0.0), Vector2(0.016, 0.014), Vector2(0.0, 0.016)], ["green", PAINT, "grey"][i], 14)
		s.span(Vector3(-0.055 + i * 0.10, 1.005, 1.071), Vector3(-0.005 + i * 0.10, 1.025, 1.074), "decal", 0.0)
	# The thermometer: a face on the jacket above, its ring and its marks. The hand is a part of its own.
	s.span(Vector3(-0.05, 1.20, 0.74), Vector3(0.05, 1.40, 1.02), "black", 0.012)
	s.turned(Vector3(DIAL.x, DIAL.y, DIAL.z - 0.055), Vector3.BACK, [Vector2(0.0, 0.0), Vector2(0.105, 0.0), Vector2(0.110, 0.01), Vector2(0.110, 0.058), Vector2(0.100, 0.062), Vector2(0.097, 0.048)], "chrome", 32)
	s.turned(Vector3(DIAL.x, DIAL.y, DIAL.z - 0.007), Vector3.BACK, [Vector2(0.097, 0.0), Vector2(0.0, 0.0)], "decal", 32, true)
	for i in 11:
		# From 0 to 500 degrees; red where the sealer burns.
		var a := hand(i * 50.0)
		s.box(Transform3D(Basis(Vector3.BACK, a), DIAL) * Transform3D(Basis.IDENTITY, Vector3(0, 0.080, -0.005)), Vector3(0.0022, 0.012 if i % 2 == 0 else 0.007, 0.0012), "red" if i >= 8 else "black", 0.0)
	s.turned(DIAL, Vector3.BACK, [Vector2(0.012, -0.004), Vector2(0.010, 0.006), Vector2(0.0, 0.007)], "black", 12)
	# The flue, with a guard round it and a cap against rain.
	s.tube([Vector3(0.40, 0.86, 0.86), Vector3(0.40, 1.20, 0.86), Vector3(0.40, 2.02, 0.86)], 0.052, "worn", 18)
	s.box(Vector3(0.36, 0.84, 0.86), Vector3(0.07, 0.07, 0.07), "worn", 0.02)
	s.turned(Vector3(0.40, 1.28, 0.86), Vector3.UP, [Vector2(0.072, 0.0), Vector2(0.072, 0.44)], "grey", 18)
	for i in 3:
		var a := i * TAU / 3.0
		s.rod(Vector3(0.40 + cos(a) * 0.045, 2.0, 0.86 + sin(a) * 0.045), Vector3(0.40 + cos(a) * 0.045, 2.09, 0.86 + sin(a) * 0.045), 0.006, "steel", 6)
	s.turned(Vector3(0.40, 2.08, 0.86), Vector3.UP, [Vector2(0.095, 0.0), Vector2(0.0, 0.045)], "worn", 20)
	# By the tongue: the gas bottle in its ring, and the hose on its reel.
	s.span(Vector3(-0.54, 0.50, -1.24), Vector3(0.54, 0.525, -0.60), GRATE, 0.004)
	s.turned(Vector3(-0.34, 0.525, -1.02), Vector3.UP, [Vector2(0.13, 0.0), Vector2(0.145, 0.04), Vector2(0.145, 0.36), Vector2(0.09, 0.44), Vector2(0.035, 0.46), Vector2(0.035, 0.53), Vector2(0.0, 0.53)], "decal", 22)
	s.turned(Vector3(-0.34, 0.76, -1.02), Vector3.UP, [Vector2(0.146, -0.015), Vector2(0.156, -0.015), Vector2(0.156, 0.015), Vector2(0.146, 0.015)], "black", 22)
	s.tube([Vector3(-0.34, 1.03, -1.02), Vector3(-0.50, 1.02, -0.92), Vector3(-0.55, 0.60, -0.55), Vector3(-0.55, 0.55, 0.60), Vector3(-0.36, 0.62, 0.84)], 0.010, "hose", 8)
	for x: float in [0.02, 0.46]:
		s.turned(Vector3(x - 0.008, 0.80, -1.02), Vector3.RIGHT, [Vector2(0.0, 0.0), Vector2(0.24, 0.0), Vector2(0.245, 0.008), Vector2(0.24, 0.016), Vector2(0.0, 0.016)], "black", 26)
		s.span(Vector3(x - 0.02, 0.52, -1.05), Vector3(x + 0.02, 0.80, -0.99), "black", 0.005)
	for i in 9:
		s.turned(Vector3(0.055 + i * 0.045, 0.80, -1.02), Vector3.RIGHT, [Vector2(0.14, -0.022), Vector2(0.185, -0.018), Vector2(0.198, 0.0), Vector2(0.185, 0.018), Vector2(0.14, 0.022)], "hose", 24)
	s.tube([Vector3(0.42, 0.90, -0.86), Vector3(0.56, 1.02, -0.72), Vector3(0.60, 1.10, -0.50), Vector3(0.60, 1.16, -0.30)], 0.021, "hose", 10)
	# The rest for the wand along the side away from the road: two hooks and the shoe its tip stands in.
	for z: float in [-0.44, 0.44]:
		s.rod(Vector3(0.44, 1.16, z), Vector3(0.58, 1.16, z), 0.012, "steel", 8)
		s.tube([Vector3(0.56, 1.16, z), Vector3(0.60, 1.13, z), Vector3(0.65, 1.14, z), Vector3(0.665, 1.20, z)], 0.012, "steel", 8)
	s.span(Vector3(0.52, 0.66, 0.70), Vector3(0.64, 0.80, 0.82), "black", 0.010)
	s.rod(Vector3(0.34, 0.72, 0.76), Vector3(0.54, 0.72, 0.76), 0.012, "steel", 8)


## How the thermometer's hand is turned at so many degrees.
static func hand(degrees: float) -> float:
	return lerpf(2.2, -2.2, clampf(degrees / 500.0, 0.0, 1.0))
