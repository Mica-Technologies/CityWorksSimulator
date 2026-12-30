class_name DutyCab
extends RefCounted
## The cab of a medium-duty truck with a sloped hood, at real sizes: round fenders that run into the hood, one big grille
## surround, lamps that go round the corner, a one-piece windshield. Nose along -Z, wheels on y = 0, +X is the kerb side.
## It has the driver where the old cab has them, so the wheel, the dials and the doors of a RoadTruck fit it as they are.
## What any truck on it needs is here: the skin, the glass, the room, the frame, the lamps by their kind, and a plain shape
## of a few hundred triangles for far away.

const NOSE := -4.10
const GLASS := -2.58                 # the foot of the windshield
const BACK := -1.16                  # the wall behind the seats
const AXLE := -3.05
const TYRE := 0.52
const WIDE := 1.02                   # half of it, at the doors
const BELT := 1.72
const ROOF := 2.68
const SILL := 0.95
const GREY := "#8f9396:0.45:0.25:0.8"
static var _c: Dictionary = Vehicles.also({})


## A smooth skin: `put` says where the corner (u, v) is, both 0 to 1, and it faces away from `inner`.
static func grid(s: Solid, what: String, nu: int, nv: int, put: Callable, inner: Callable) -> void:
	s.use(what)
	var p := []
	var m := []
	for i in nu + 1:
		var row := []
		var ms := []
		for k in nv + 1:
			var u := float(i) / nu
			var v := float(k) / nv
			var at: Vector3 = put.call(u, v)
			var du: Vector3 = (put.call(minf(u + 0.01, 1.0), v) as Vector3) - (put.call(maxf(u - 0.01, 0.0), v) as Vector3)
			var dv: Vector3 = (put.call(u, minf(v + 0.01, 1.0)) as Vector3) - (put.call(u, maxf(v - 0.01, 0.0)) as Vector3)
			var o := du.cross(dv)
			o = o.normalized() if o.length_squared() > 1e-14 else Vector3.UP
			if o.dot(at - (inner.call(at) as Vector3)) < 0.0:
				o = -o
			row.append(at)
			ms.append(o)
		p.append(row)
		m.append(ms)
	for i in nu:
		for k in nv:
			s.quad4([p[i][k], p[i + 1][k], p[i + 1][k + 1], p[i][k + 1]], [m[i][k], m[i + 1][k], m[i + 1][k + 1], m[i][k + 1]])


## A curve through points, 0 to 1.
static func _curve(l: Array, t: float) -> Vector2:
	var x := clampf(t, 0.0, 1.0) * (l.size() - 1)
	var i := mini(int(x), l.size() - 2)
	var a: Vector2 = l[maxi(i - 1, 0)]
	var b: Vector2 = l[i]
	var c: Vector2 = l[i + 1]
	var d: Vector2 = l[mini(i + 2, l.size() - 1)]
	return b.cubic_interpolate(c, a, d, x - i)


## Hood and fender cut across at `z`, from the middle of the hood out and down to the edge over the wheel.
static func _section(z: float) -> Array:
	var u := clampf((z - NOSE) / (GLASS - NOSE), 0.0, 1.0)
	var top := lerpf(1.40, 1.63, smoothstep(0.0, 1.0, u) * 0.6 + u * 0.4)
	var hood := lerpf(0.58, 0.82, u)
	var round_ := 1.05 + 0.25 * smoothstep(0.0, 0.62, u) - 0.06 * smoothstep(0.75, 1.0, u)
	var out := lerpf(1.13, 1.035, smoothstep(0.80, 1.0, u))
	var dz := z - AXLE
	var low := maxf(0.66, TYRE + sqrt(maxf(0.0, 0.36 - dz * dz)))
	return [Vector2(0.0, top + 0.035), Vector2(hood * 0.55, top + 0.028), Vector2(hood * 0.88, top - 0.005), Vector2(minf(hood + 0.03, out - 0.10), top - 0.10), Vector2(minf(hood + 0.09, out - 0.075), lerpf(round_, top, 0.32)),
		Vector2(minf(hood + 0.19, out - 0.05), round_ + 0.02), Vector2(out - 0.035, round_ - 0.045), Vector2(out, round_ - 0.12), Vector2(out, minf(low, round_ - 0.14))]


## How far back the front is at a distance from the middle: the corners go round.
static func _round(x: float) -> float:
	return pow(absf(x) / 1.13, 3.2) * 0.30


static func _skin(k: float, u: float, v: float) -> Vector3:
	var z := lerpf(NOSE, GLASS, u)
	var p := _curve(_section(z), v)
	return Vector3(p.x * k, p.y, z + _round(p.x) * pow(1.0 - u, 2.0))


## The front, from the edge of the hood down. A little fuller below the edge than at it.
static func _face(x: float, y: float, top: float, out := 0.0) -> Vector3:
	var u := clampf((top - y) / maxf(top - 0.66, 0.01), 0.0, 1.0)
	return Vector3(x, y, NOSE + _round(x) - 0.055 * sin(minf(u * 2.6, 1.0) * PI / 2.0) - out)


## Where the hood ends in front, at a distance from the middle.
static func _edge(x: float) -> float:
	var l := _section(NOSE)
	var a := 0.0
	var b := 1.0
	for i in 18:
		var m := (a + b) / 2.0
		if _curve(l, m).x < absf(x):
			a = m
		else:
			b = m
	return _curve(l, a).y


static func _on_face(x: float, y: float, out: float) -> Vector3:
	return _face(x, y, _edge(x), out)


## The windshield: it bows forward, and its corners stand by the doors.
static func _pane(u: float, v: float, out := 0.0) -> Vector3:
	var x := lerpf(-1.0, 1.0, u)
	var y := lerpf(BELT - 0.10, ROOF - 0.15, v)
	return Vector3(x * lerpf(WIDE - 0.045, WIDE - 0.115, v), y, GLASS + 0.03 + 0.27 * v - (0.13 - 0.04 * v) * (1.0 - x * x) - out)


## The paint, the glass, the room behind it. `plain` is without the stripe and the badge, for a truck that brings its own.
static func cab(plain := false) -> Array[ArrayMesh]:
	var key := "plain" if plain else "cab"
	if _c.has(key):
		return _c[key]
	var s := Solid.new()
	var g := Solid.new()
	var mid := func(p: Vector3) -> Vector3: return Vector3(p.x * 0.55, 0.55, clampf(p.z, -3.5, -3.0))
	for k: float in [-1.0, 1.0]:
		grid(s, "white", 22, 26, func(u: float, v: float) -> Vector3: return _skin(k, u, v), mid)
		grid(s, "white", 6, 26, func(u: float, v: float) -> Vector3:
			var q := _curve(_section(NOSE), v)
			return _face(q.x * k, lerpf(q.y, 0.66, u), q.y), func(p: Vector3) -> Vector3: return Vector3(p.x * 0.8, 1.0, p.z + 0.6))
		_fender(s, k)
		_side(s, g, k, plain)
	_front(s)
	_roof(s, g)
	for k: float in [-1.0, 1.0]:
		_mirror(s, k)
	var room := TrashModels.cab(RoadModels.P)[2]
	_c[key] = [s.mesh(), g.mesh(Solid.glass()), room] as Array[ArrayMesh]
	return _c[key]


static func _fender(s: Solid, k: float) -> void:
	# The dark liner over the wheel, the tail of the fender behind it, and its rolled edge.
	var arc := []
	var tail := []
	for i in 17:
		var a := lerpf(-0.05, PI + 0.05, i / 16.0)
		arc.append(Vector2(AXLE - cos(a) * 0.612, TYRE + sin(a) * 0.606))
	for i in 8:
		var a := lerpf(0.72, -0.02, i / 7.0)
		tail.append(Vector2(AXLE + cos(a) * 0.625, TYRE + sin(a) * 0.61))
	s.sheet(arc, minf(k * 0.60, k * 1.10), maxf(k * 0.60, k * 1.10), 0.010, "black")
	s.sheet(tail, minf(k * 0.66, k * 1.085), maxf(k * 0.66, k * 1.085), 0.028, "white")
	# A louvre in the side of the hood.
	var on := Transform3D(Basis(Vector3.UP, k * 0.13) * Basis(Vector3.BACK, k * 0.42), Vector3(k * 0.872, 1.455, -2.92))
	s.box(on, Vector3(0.010, 0.050, 0.17), GREY, 0.009)
	for i in 5:
		s.box(on.translated_local(Vector3(k * 0.010, -0.032 + i * 0.016, 0)), Vector3(0.003, 0.0045, 0.145), "#0b0b0c:0.9", 0.0)
	# A convex mirror on a stalk, to see the front corner by.
	var foot := Vector3(k * 1.02, 1.24, -3.42)
	var head := Vector3(k * 1.06, 1.80, -3.50)
	s.tube([foot, head], 0.009, "chrome", 6)
	s.tube([Vector3(k * 0.90, 1.32, -3.24), foot.lerp(head, 0.45)], 0.007, "chrome", 6)
	s.turned(head, Vector3(0, 0.05, 1).normalized(), [Vector2(0.0, -0.030), Vector2(0.07, -0.024), Vector2(0.115, -0.006), Vector2(0.120, 0.004), Vector2(0.112, 0.010)], "trim", 20)
	s.turned(head, Vector3(0, 0.05, 1).normalized(), [Vector2(0.112, 0.009), Vector2(0.06, 0.020), Vector2(0.0, 0.024)], "mirror", 20)


static func _side(s: Solid, g: Solid, k: float, plain: bool) -> void:
	var x0 := minf(k * (WIDE - 0.05), k * WIDE)
	var x1 := maxf(k * (WIDE - 0.05), k * WIDE)
	var lo := [Vector2(GLASS - 0.02, 1.16), Vector2(GLASS - 0.02, BELT), Vector2(BACK - 0.05, BELT), Vector2(BACK - 0.05, SILL - 0.13), Vector2(GLASS + 0.30, SILL - 0.13), Vector2(GLASS + 0.10, SILL + 0.02)]
	var side := PackedVector2Array(lo)
	if k < 0.0:
		s.plate(side, x1, x0, "white")
	else:
		s.plate(side, x0, x1, "white")
	var top := WIDE - 0.075
	var post := GLASS + 1.17
	# The corner behind, round from the sill to the roof, and the wall between it and the door.
	s.tube([Vector3(k * (WIDE - 0.06), SILL - 0.12, BACK - 0.06), Vector3(k * (WIDE - 0.06), BELT, BACK - 0.06), Vector3(k * (top - 0.045), ROOF - 0.12, BACK - 0.07)], 0.06, "white", 14)
	s.quad(Vector3(k * WIDE, BELT, post - 0.01), Vector3(k * WIDE, BELT, BACK - 0.05), Vector3(k * (top + 0.012), ROOF - 0.10, BACK - 0.06), Vector3(k * (top + 0.012), ROOF - 0.10, post - 0.01), Vector3(k, 0.06, 0).normalized())
	# Beside the windshield, and over the door.
	s.tube([Vector3(k * (WIDE - 0.035), BELT - 0.16, GLASS + 0.015), Vector3(k * (WIDE - 0.040), BELT, GLASS + 0.055), Vector3(k * (top - 0.02), ROOF - 0.13, GLASS + 0.325)], [0.045, 0.048, 0.050], "white", 12)
	s.box(Vector3(k * (top - 0.018), ROOF - 0.095, (GLASS + 0.30 + BACK) / 2.0), Vector3(0.045, 0.055, (BACK - GLASS - 0.30) / 2.0), "white", 0.03)
	# The glass of the door in its rubber, with a bar where the small pane begins.
	var gx := k * (WIDE - 0.012)
	var tx := k * (top + 0.002)
	var at := func(z: float, y: float) -> Vector3: return Vector3(lerpf(gx, tx, (y - BELT) / (ROOF - 0.15 - BELT)), y, z)
	var pane := []
	for q: Vector2 in [Vector2(GLASS + 0.12, BELT + 0.05), Vector2(GLASS + 0.17, BELT + 0.015), Vector2(post - 0.12, BELT + 0.015), Vector2(post - 0.05, BELT + 0.08), Vector2(post - 0.05, ROOF - 0.24), Vector2(post - 0.12, ROOF - 0.17), Vector2(GLASS + 0.44, ROOF - 0.17), Vector2(GLASS + 0.37, ROOF - 0.21)]:
		pane.append(at.call(q.x, q.y))
	g.use("screen")
	for i in range(1, pane.size() - 1):
		var o := Vector3(k, 0.06, 0).normalized()
		g.tri(pane[0], pane[i], pane[i + 1], o, o, o)
	s.tube(pane + [pane[0]], 0.013, "rubber", 6, false)
	s.tube([at.call(GLASS + 0.36, BELT + 0.02), at.call(GLASS + 0.47, ROOF - 0.18)], 0.010, "trim", 6)
	# The frame of the door round the glass.
	s.use("white")
	var ring := [at.call(GLASS + 0.06, BELT), at.call(GLASS + 0.12, BELT), at.call(post, BELT), at.call(post, BELT + 0.05), at.call(post, ROOF - 0.2), at.call(post, ROOF - 0.13), at.call(GLASS + 0.40, ROOF - 0.13), at.call(GLASS + 0.33, ROOF - 0.17)]
	for i in 8:
		var o := Vector3(k, 0.06, 0).normalized()
		s.quad(ring[i], ring[(i + 1) % 8], pane[(i + 1) % 8], pane[i], o)
	# The gap round the door, its handle, the rail to pull oneself up by.
	var gap := []
	for q: Vector2 in [Vector2(GLASS + 0.07, BELT - 0.02), Vector2(GLASS + 0.07, 1.20), Vector2(GLASS + 0.16, 1.02), Vector2(GLASS + 0.27, SILL), Vector2(post - 0.07, SILL), Vector2(post, SILL + 0.07), Vector2(post, BELT - 0.02)]:
		gap.append(Vector3(k * (WIDE + 0.0005), q.y, q.x))
	s.tube(gap, 0.0045, "#0a0a0b:0.9", 5)
	s.box(Vector3(k * (WIDE + 0.002), BELT - 0.17, post - 0.14), Vector3(0.006, 0.040, 0.085), "trim", 0.005)
	s.box(Vector3(k * (WIDE + 0.014), BELT - 0.165, post - 0.14), Vector3(0.010, 0.014, 0.065), "black", 0.008)
	s.tube([Vector3(k * WIDE, BELT - 0.40, post + 0.10), Vector3(k * (WIDE + 0.055), BELT - 0.36, post + 0.10), Vector3(k * (WIDE + 0.050), ROOF - 0.42, post + 0.10), Vector3(k * (WIDE - 0.03), ROOF - 0.38, post + 0.10)], 0.014, "chrome", 10)
	# Two steps: a plate with holes in it, and a stirrup below.
	s.span(Vector3(k * 0.74, 0.60, GLASS + 0.18), Vector3(k * 0.76, 0.86, post + 0.05), "black", 0.004)
	s.span(Vector3(k * 0.76, 0.585, GLASS + 0.18), Vector3(k * 1.07, 0.62, post + 0.05), "black", 0.008)
	for i in 12:
		for m in 3:
			s.turned(Vector3(k * (0.83 + m * 0.09), 0.621, GLASS + 0.25 + i * 0.082), Vector3.UP, [Vector2(0.024, 0.0), Vector2(0.020, 0.006), Vector2(0.013, 0.006), Vector2(0.012, 0.0)], "worn", 7)
	s.tube([Vector3(k * 0.98, 0.60, GLASS + 0.24), Vector3(k * 1.00, 0.36, GLASS + 0.27), Vector3(k * 1.00, 0.36, GLASS + 0.56), Vector3(k * 0.98, 0.60, GLASS + 0.59)], 0.016, "black", 8)
	if not plain:
		stripe(s, k)
		badge(s, Vector3(k * (WIDE + 0.0022), 1.32, -1.98), k, 0.115)
	# The lining of the pillar, for whoever sits inside.
	s.tube([Vector3(k * (WIDE - 0.058), BELT, GLASS + 0.085), Vector3(k * (top - 0.040), ROOF - 0.14, GLASS + 0.350)], 0.046, "liner", 10)


## The stripe of the city's own trucks, orange unless the map has another color for it.
static func paint() -> String:
	var own: Array = Maps.livery("works", [])
	return (str(own[0]) if own.size() == 4 else "#e2580a") + ":0.32:0:0.5"


## The color of its letters, and the two lines on the door.
static func letters() -> Color:
	var own: Array = Maps.livery("works", [])
	return Color.html(str(own[1])) if own.size() == 4 else Color(0.09, 0.21, 0.36)


static func words() -> Array:
	var own: Array = Maps.livery("works_words", [])
	return (own if own.size() == 2 else Fleet.WORDS).map(func(w: String) -> String: return w.format({"CITY": Maps.city()}).to_upper())


## The stripe with a thin white line of foil along either edge, over the door and out on the fender.
static func stripe(s: Solid, k: float) -> void:
	for q: Array in [[1.255, 1.385, paint()], [1.240, 1.249, "#c9ccce:0.2:0.5:0.4"], [1.391, 1.400, "#c9ccce:0.2:0.5:0.4"]]:
		s.span(Vector3(minf(k * WIDE, k * (WIDE + 0.0022)), q[0], GLASS + 0.085), Vector3(maxf(k * WIDE, k * (WIDE + 0.0022)), q[1], BACK - 0.06), q[2], 0.0)


static func _front(s: Solid) -> void:
	# The surround of the grille, and two openings with bars across.
	var line := func(w0: float, w1: float, y0: float, y1: float, r: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for q: Array in [[w1, y1, 0.0], [-w1, y1, 0.25], [-w0, y0, 0.5], [w0, y0, 0.75]]:
			for i in 6:
				var a := TAU * (float(q[2]) + 0.05 * i)
				out.append(Vector2(q[0] - signf(q[0]) * r + cos(a) * r, q[1] + (-r if q[1] == y1 else r) + sin(a) * r))
		return out
	var z := NOSE - 0.058
	s.wall(line.call(0.50, 0.63, 0.70, 1.37, 0.10), z + 0.06, z - 0.022, GREY)
	for q: Array in [[0.505, 0.555, 0.985, 1.30, 7], [0.42, 0.455, 0.755, 0.925, 3]]:
		s.wall(line.call(q[0], q[1], q[2], q[3], 0.045), z - 0.0215, z - 0.024, "#08090a:0.95")
		for i in int(q[4]):
			var y := lerpf(q[2] + 0.03, q[3] - 0.03, float(i) / (int(q[4]) - 1))
			var w := lerpf(q[0], q[1], (y - q[2]) / (q[3] - q[2])) - 0.012
			s.box(Vector3(0, y, z - 0.034), Vector3(w, 0.0105, 0.012), "#a6aaad:0.4:0.3:0.8", 0.005)
		for x: float in [-0.24, 0.24]:
			s.box(Vector3(x, (float(q[2]) + float(q[3])) / 2.0, z - 0.032), Vector3(0.026, (float(q[3]) - float(q[2])) / 2.0, 0.011), GREY, 0.005)
	# Black round the lamps.
	for k: float in [-1.0, 1.0]:
		grid(s, "#141517:0.5", 8, 3, func(u: float, v: float) -> Vector3: return _lens(k, lerpf(-0.04, 1.04, u), lerpf(-0.09, 1.09, v), 0.006), func(p: Vector3) -> Vector3: return p + Vector3(-k * 0.3, 0, 1.0))
	# The bumper goes round the corners too.
	var bend := func(q: Vector3) -> Vector3:
		var x := absf(q.x) / 1.16
		return Vector3(q.x, q.y + 0.02 * x * x, q.z + pow(x, 3.0) * 0.36)
	s.box(Vector3(0, 0.53, NOSE - 0.13), Vector3(1.16, 0.135, 0.075), GREY, 0.045, 10, bend)
	s.box(Vector3(0, 0.50, NOSE - 0.204), Vector3(0.46, 0.055, 0.004), "#0a0a0b:0.9", 0.003)
	s.box(Vector3(0, 0.56, NOSE - 0.212), Vector3(0.155, 0.078, 0.004), "decal", 0.003)
	for x: float in [-0.60, 0.60]:
		s.turned(Vector3(x, 0.53, NOSE - 0.170), Vector3.FORWARD, [Vector2(0.050, 0.0), Vector2(0.046, 0.012), Vector2(0.032, 0.012), Vector2(0.0, 0.004)], "#0a0a0b:0.9", 14)
	s.span(Vector3(-0.86, 0.60, NOSE - 0.02), Vector3(0.86, 0.72, NOSE + 0.05), "black", 0.01)
	# The shelf where the wipers live, and the wipers.
	grid(s, "trim", 10, 1, func(u: float, v: float) -> Vector3:
		var p := _pane(u, 0.0)
		return Vector3(p.x, BELT - 0.115 + 0.02 * v, p.z - 0.12 * (1.0 - v) + 0.03), func(p: Vector3) -> Vector3: return p - Vector3(0, 1, 0))
	for x: float in [0.10, 0.52]:
		s.tube([_pane(x, 0.02, 0.03), _pane(x + 0.10, 0.035, 0.030), _pane(x + 0.24, 0.045, 0.022)], 0.008, "trim", 6)
		s.tube([_pane(x + 0.10, 0.045, 0.016), _pane(x + 0.20, 0.05, 0.016), _pane(x + 0.31, 0.055, 0.016), _pane(x + 0.41, 0.06, 0.016)], 0.008, "black", 6)


static func _roof(s: Solid, g: Solid) -> void:
	var dome := func(q: Vector3) -> Vector3:
		var x := q.x / (WIDE - 0.07)
		var z := q.z / 0.62
		# Lower toward the front and to the sides, and it bows forward over the glass.
		return Vector3(q.x, q.y - (0.030 * x * x + 0.055 * pow(clampf(-z, 0.0, 1.0), 3.0) + 0.015 * z * z if q.y > -0.02 else 0.0), q.z - (0.085 * (1.0 - x * x) if z < 0.0 else 0.0) * clampf(-z, 0.0, 1.0))
	s.box(Vector3(0, ROOF - 0.055, -1.715), Vector3(WIDE - 0.07, 0.075, 0.585), "white", 0.055, 6, dome)
	g.use("screen")
	grid(g, "screen", 14, 5, func(u: float, v: float) -> Vector3: return _pane(u, v), func(p: Vector3) -> Vector3: return Vector3(p.x * 0.5, 1.9, p.z + 1.0))
	var rim := []
	for i in 13:
		rim.append(_pane(i / 12.0, 0.0, 0.004))
	for i in 5:
		rim.append(_pane(1.0, (i + 1) / 5.0, 0.004))
	for i in 12:
		rim.append(_pane(1.0 - (i + 1) / 12.0, 1.0, 0.004))
	for i in 5:
		rim.append(_pane(0.0, 1.0 - (i + 1) / 5.0, 0.004))
	s.tube(rim, 0.015, "rubber", 6, false)
	# The wall behind, with its window.
	s.span(Vector3(-WIDE + 0.06, SILL - 0.10, BACK - 0.06), Vector3(WIDE - 0.06, BELT + 0.20, BACK), "white", 0.01)
	for k: float in [-1.0, 1.0]:
		s.span(Vector3(minf(k * 0.44, k * (WIDE - 0.10)), BELT + 0.18, BACK - 0.06), Vector3(maxf(k * 0.44, k * (WIDE - 0.10)), ROOF - 0.08, BACK), "white", 0.0)
	s.span(Vector3(-0.46, BELT + 0.62, BACK - 0.06), Vector3(0.46, ROOF - 0.08, BACK), "white", 0.0)
	g.quad(Vector3(-0.44, BELT + 0.18, BACK - 0.01), Vector3(0.44, BELT + 0.18, BACK - 0.01), Vector3(0.44, BELT + 0.64, BACK - 0.01), Vector3(-0.44, BELT + 0.64, BACK - 0.01), Vector3.BACK)


static func _mirror(s: Solid, k: float) -> void:
	var x := k * (WIDE + 0.27)
	var z := GLASS + 0.10
	s.tube([Vector3(k * (WIDE - 0.03), BELT + 0.72, z + 0.16), Vector3(k * (WIDE + 0.18), BELT + 0.76, z + 0.02), Vector3(x, BELT + 0.70, z), Vector3(x, BELT - 0.12, z), Vector3(k * (WIDE + 0.16), BELT - 0.19, z + 0.02), Vector3(k * WIDE, BELT - 0.17, z + 0.10)], 0.017, "trim", 10)
	for q: Array in [[0.46, 0.195, 0.100], [0.10, 0.085, 0.095]]:
		s.box(Vector3(x, BELT + float(q[0]), z - 0.005), Vector3(q[2], q[1], 0.055), "chrome" if q[1] > 0.1 else "trim", 0.05)
		Fittings.mirror(s, Transform3D(Basis.IDENTITY, Vector3(x, BELT + float(q[0]), z + 0.0515)), Vector2(float(q[2]) - 0.016, float(q[1]) - 0.016), 0.12 if q[1] > 0.1 else 0.35, 1.16)


## A point of the headlamp, which lies in the corner of the fender: u goes outward, v up.
static func _lens(k: float, u: float, v: float, out: float) -> Vector3:
	var x := lerpf(0.70, 1.10, u)
	return _on_face(k * x, lerpf(lerpf(0.81, 0.85, u), lerpf(0.90, 0.985, u), v), out) + Vector3(k * out * u, 0, 0)


## The lamps of the cab by their kind: "head", "turnl", "turnr", "marker". Each goes on a material of its own.
static func lamps() -> Dictionary:
	var out := {}
	for kind: String in ["head", "turnl", "turnr", "marker"]:
		out[kind] = Solid.new()
	for k: float in [-1.0, 1.0]:
		var in_ := func(p: Vector3) -> Vector3: return p + Vector3(-k * 0.3, 0, 1.0)
		grid(out.head, "lens", 6, 3, func(u: float, v: float) -> Vector3: return _lens(k, u * 0.80, v, 0.012), in_)
		grid(out["turnl" if k < 0.0 else "turnr"], "lens", 3, 3, func(u: float, v: float) -> Vector3: return _lens(k, 0.83 + u * 0.17, v, 0.012), in_)
	for x: float in [-0.74, -0.24, 0.0, 0.24, 0.74]:
		(out.marker as Solid).box(Vector3(x, ROOF - 0.035 - 0.03 * x * x, GLASS + 0.40 - 0.07 * (1.0 - x * x)), Vector3(0.048, 0.026, 0.050), "lens", 0.022)
	return out


## The frame under a truck, back to `back`: rails, axles, springs, the air tanks. Nothing hangs beside it between the wheels.
static func frame(s: Solid, rear: float, back: float) -> void:
	for x: float in [-0.43, 0.43]:
		s.box(Vector3(x, 0.93, (NOSE + 0.35 + back) / 2.0), Vector3(0.045, 0.13, (back - NOSE - 0.35) / 2.0), "frame", 0.012)
	for i in int((back - NOSE) / 1.1):
		s.span(Vector3(-0.42, 0.85, NOSE + 0.9 + i * 1.1), Vector3(0.42, 1.00, NOSE + 1.0 + i * 1.1), "frame", 0.01)
	for z: float in [AXLE, rear]:
		s.rod(Vector3(-0.92, TYRE, z), Vector3(0.92, TYRE, z), 0.062, "frame", 12)
		for x: float in [-0.52, 0.52]:
			for i in 3:
				s.box(Vector3(x, 0.60 + i * 0.026, z), Vector3(0.045, 0.010, 0.58 - i * 0.14), "frame", 0.003)
	s.turned(Vector3(0, TYRE, rear), Vector3.BACK, [Vector2(0.0, -0.20), Vector2(0.13, -0.18), Vector2(0.19, -0.08), Vector2(0.20, 0.05), Vector2(0.14, 0.16), Vector2(0.0, 0.19)], "frame", 18)
	s.rod(Vector3(0, 0.66, -2.4), Vector3(0, 0.58, rear - 0.2), 0.05, "steel", 10)
	for x: float in [-0.26, 0.26]:
		s.turned(Vector3(x, 0.60, rear + 0.24), Vector3.BACK, [Vector2(0.0, -0.09), Vector2(0.085, -0.08), Vector2(0.09, 0.07), Vector2(0.03, 0.09), Vector2(0.0, 0.10)], "frame", 14)


## The cab and the wheels as they look from far away. `low`: where the stripe on the door begins, 0 for a cab without one.
static func far(s: Solid, rear: float, low := 1.255) -> void:
	var mid := func(p: Vector3) -> Vector3: return Vector3(p.x * 0.55, 0.55, clampf(p.z, -3.5, -3.0))
	for k: float in [-1.0, 1.0]:
		grid(s, "white", 6, 8, func(u: float, v: float) -> Vector3: return _skin(k, u, v), mid)
		grid(s, "white", 1, 8, func(u: float, v: float) -> Vector3:
			var q := _curve(_section(NOSE), v)
			return _face(q.x * k, lerpf(q.y, 0.66, u), q.y), func(p: Vector3) -> Vector3: return Vector3(p.x * 0.8, 1.0, p.z + 0.6))
		s.span(Vector3(minf(k * 0.72, k * 1.06), 0.82, NOSE + 0.02), Vector3(maxf(k * 0.72, k * 1.06), 0.94, NOSE + 0.12), "lens", 0.0)
	s.span(Vector3(-0.56, 0.74, NOSE - 0.09), Vector3(0.56, 1.34, NOSE - 0.05), "#4a4d50:0.6", 0.0)
	s.span(Vector3(-1.09, 0.42, NOSE - 0.12), Vector3(1.09, 0.67, NOSE + 0.1), GREY, 0.0)
	s.span(Vector3(-WIDE, SILL - 0.13, GLASS), Vector3(WIDE, BELT, BACK), "white", 0.0)
	s.span(Vector3(-WIDE + 0.05, BELT, GLASS + 0.12), Vector3(WIDE - 0.05, ROOF - 0.13, GLASS + 1.12), "#14181c:0.2", 0.0)
	s.span(Vector3(-WIDE + 0.05, BELT, GLASS + 1.12), Vector3(WIDE - 0.05, ROOF - 0.13, BACK), "white", 0.0)
	s.span(Vector3(-WIDE + 0.07, ROOF - 0.13, GLASS + 0.2), Vector3(WIDE - 0.07, ROOF, BACK), "white", 0.0)
	for k: float in [-1.0, 1.0]:
		if low > 0.0:
			s.span(Vector3(minf(k * WIDE, k * (WIDE + 0.01)), low, GLASS), Vector3(maxf(k * WIDE, k * (WIDE + 0.01)), low + 0.13, BACK), paint().get_slice(":", 0) + ":0.35", 0.0)
		s.span(Vector3(minf(k * 1.19, k * 1.39), BELT, GLASS + 0.05), Vector3(maxf(k * 1.19, k * 1.39), BELT + 0.66, GLASS + 0.15), "trim", 0.0)
		for z: float in [AXLE, rear]:
			var w := 0.28 if z == AXLE else 0.60
			s.turned(Vector3(k * (1.14 - w), TYRE, z), Vector3.RIGHT * k, [Vector2(TYRE, 0.0), Vector2(TYRE, w), Vector2(0.29, w)], "rubber", 12, true)
			s.turned(Vector3(k * (1.13), TYRE, z), Vector3.RIGHT * k, [Vector2(0.29, 0.0), Vector2(0.0, 0.0)], "rim", 12, true)
	s.span(Vector3(-0.47, 0.80, GLASS), Vector3(0.47, 1.06, rear + 0.9), "frame", 0.0)


## The badge on a door: a ring in the city's blue, water and a bridge in it. It is nobody's real one.
static func badge(s: Solid, at: Vector3, k: float, r := 0.12) -> void:
	var o := Vector3.RIGHT * k
	s.turned(at, o, [Vector2(r, 0.0), Vector2(r, 0.003), Vector2(r * 0.74, 0.003)], "#17355c:0.35:0:0.5", 28, true)
	s.turned(at, o, [Vector2(r * 0.74, 0.0032), Vector2(0.0, 0.0032)], "#e6e4da:0.4:0:0.5", 28, true)
	for i in 2:
		s.span(at + Vector3(minf(0.0, k * 0.005), -r * (0.42 + i * 0.16), -r * (0.52 - i * 0.12)), at + Vector3(maxf(0.0, k * 0.005), -r * (0.34 + i * 0.16), r * (0.52 - i * 0.12)), "#2f6ea5:0.4", 0.0)
	var arch := []
	for i in 9:
		var a := PI * i / 8.0
		arch.append(Vector2(at.z - cos(a) * r * 0.55, at.y - r * 0.22 + sin(a) * r * 0.46))
	s.sheet(arch, minf(at.x + k * 0.003, at.x + k * 0.0055), maxf(at.x + k * 0.003, at.x + k * 0.0055), r * 0.09, "#17355c:0.4")
	s.span(at + Vector3(minf(0.0, k * 0.0055), -r * 0.24, -r * 0.62), at + Vector3(maxf(0.0, k * 0.0055), -r * 0.15, r * 0.62), "#17355c:0.4", 0.0)
