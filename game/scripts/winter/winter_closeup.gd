class_name WinterCloseup
extends RefCounted
## What somebody sees who stands beside the plow truck or in the salt yard: the blade and what is bolted to it, snow that
## looks like snow, the loader, the brine tank, the shovel. PlowModels gives out the meshes and keeps them.

const INK := TrashCloseup.INK
const PAPER := TrashCloseup.PAPER
const SNOW := "#dfe5ec:0.95:0:0"
const PAINT := "#d09a0e:0.42:0:0.9"
const BARE := "#a4a6a4:0.26:0.85:0.4"     # an edge that the street has polished
const FACE_X := TrashCloseup.FACE_X
const FACE_BACK := TrashCloseup.FACE_BACK


## A surface over a grid of points, shaded as one round shape. `at` gives the point for a row and a column.
static func _skin(s: Solid, rows: int, cols: int, at: Callable, what: String, round_ := true, out := Vector3.ZERO) -> void:
	var p := []
	for i in rows + 1:
		p.append(range(cols + (0 if round_ else 1)).map(func(k: int) -> Vector3: return at.call(i, k)))
	var m: int = p[0].size()
	var ns := []
	for i in rows + 1:
		var l := []
		for k in m:
			var a: Vector3 = p[mini(i + 1, rows)][k] - p[maxi(i - 1, 0)][k]
			var b: Vector3 = p[i][(k + 1) % m if round_ else mini(k + 1, m - 1)] - p[i][(k + m - 1) % m if round_ else maxi(k - 1, 0)]
			var q := a.cross(b)
			var way: Vector3 = p[i][k] - out
			l.append((q if q.dot(way) >= 0.0 else -q).normalized() if q.length_squared() > 1e-12 else way.normalized())
		ns.append(l)
	s.use(what)
	for i in rows:
		for k in (m if round_ else m - 1):
			var j := (k + 1) % m
			s.quad4([p[i][k], p[i][j], p[i + 1][j], p[i + 1][k]], [ns[i][k], ns[i][j], ns[i + 1][j], ns[i + 1][k]])


## A curve through points in (z, y), `n` steps between each two.
static func _curve(line: Array, n: int) -> Array:
	var out := []
	for i in line.size() - 1:
		for k in n:
			out.append((line[i] as Vector2).cubic_interpolate(line[i + 1], line[maxi(i - 1, 0)], line[mini(i + 2, line.size() - 1)], float(k) / n))
	out.append(line[-1])
	return out


# ---------------------------------------------------------------- the blade and the wing

## `face` is the outline of the blade in (z, y), `w` half its width, `high` how tall it is.
static func blade(s: FineSolid, face: Array, w: float, high: float) -> void:
	s.level = FineSolid.NEAR
	RigCloseup.curved(s, _curve(face, 5), -w, w, PAINT)
	s.level = FineSolid.FAR
	RigCloseup.curved(s, face, -w, w, PAINT)
	s.level = FineSolid.NEAR
	# Snow has scoured the paint off its foot, here more and there less.
	var low := _curve(face, 5)
	var on := func(x: float, up: float) -> Vector3:
		var i := clampi(int(up), 0, low.size() - 2)
		var q: Vector2 = (low[i] as Vector2).lerp(low[i + 1], up - i)
		var d := ((low[i + 1] as Vector2) - (low[i] as Vector2)).normalized()
		return Vector3(x, q.y, q.x) + Vector3(0, d.x, -d.y) * 0.0075
	_skin(s, 6, 72, func(i: int, k: int) -> Vector3:
		var x := lerpf(-w + 0.02, w - 0.02, k / 72.0)
		return on.call(x, 1.0 + (3.6 + 1.7 * sin(x * 2.3 + 0.6) + 1.0 * sin(x * 7.1) + 0.6 * sin(x * 19.0) + 0.45 * sin(x * 43.0)) * i / 6.0), "#8f8d82:0.36:0.55:0.7", false, Vector3(0, 0.4, 50.0))
	s.level = FineSolid.ALL
	# The edge that scrapes, in three pieces, with the bolts that hold it and shoes at both ends.
	for i in 3:
		var a := lerpf(-w, w, i / 3.0) + 0.004
		var b := lerpf(-w, w, (i + 1) / 3.0) - 0.004
		s.span(Vector3(a, 0.0, -0.152), Vector3(b, 0.17, -0.118), "worn", 0.004)
		s.span(Vector3(a, -0.002, -0.156), Vector3(b, 0.030, -0.116), BARE, 0.004)
		for k in 4:
			s.bolt(Vector3(lerpf(a, b, (k + 0.5) / 4.0), 0.115, -0.152), Vector3.FORWARD, 0.013)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(e * (w - 0.10) - 0.07, 0.0, -0.10), Vector3(e * (w - 0.10) + 0.07, 0.030, 0.10), "worn", 0.012)
		s.rod(Vector3(e * (w - 0.10), 0.02, 0.0), Vector3(e * (w - 0.10), 0.30, 0.03), 0.020, "steel", 8)
	# Ribs behind, and two beams across them.
	var back := _curve(face, 2)
	for i in 7:
		var x := -w + 0.06 + i * (w * 2.0 - 0.12) / 6.0
		var line := back.duplicate()
		var rear := [Vector2(-0.16, high - 0.015), Vector2(0.04, high * 0.86), Vector2(0.105, high * 0.60), Vector2(0.105, high * 0.30), Vector2(0.02, 0.06)]
		RigBodies.hull(s, line + rear, x - 0.012, x + 0.012, PAINT, 0.0, 0.002)
	for y: float in [0.32, 0.74]:
		s.span(Vector3(-w + 0.04, y, 0.05), Vector3(w - 0.04, y + 0.09, 0.14), PAINT, 0.012)
	for e: float in [-1.0, 1.0]:
		var end := face.duplicate()
		RigBodies.hull(s, end + [Vector2(-0.10, high), Vector2(0.08, high * 0.80), Vector2(0.08, 0.08)], e * (w - 0.018), e * w, PAINT, 0.02, 0.003)
		# The springs that let it trip over a manhole, and the rams that turn it.
		s.rod(Vector3(e * 0.62, 0.40, 0.17), Vector3(e * 0.62, 0.86, 0.12), 0.012, "rod", 8)
		s.level = FineSolid.FAR
		s.rod(Vector3(e * 0.62, 0.44, 0.17), Vector3(e * 0.62, 0.80, 0.13), 0.045, "black", 8)
		s.level = FineSolid.NEAR
		var coil := []
		for k in 81:
			var a := TAU * k / 9.0
			var t := k / 80.0
			coil.append(Vector3(e * 0.62 + cos(a) * 0.042, lerpf(0.44, 0.80, t), lerpf(0.17, 0.13, t) + sin(a) * 0.042))
		s.tube(coil, 0.011, "black", 6)
		s.level = FineSolid.ALL
		s.rod(Vector3(e * 0.95, 0.42, 0.12), Vector3(e * 0.36, 0.44, 0.60), 0.024, "rod", 10)
		s.rod(Vector3(e * 0.66, 0.43, 0.35), Vector3(e * 0.36, 0.44, 0.60), 0.040, "black", 12)
		s.box(Vector3(e * 0.95, 0.42, 0.13), Vector3(0.030, 0.055, 0.035), "steel", 0.010)
		s.level = FineSolid.NEAR
		s.tube([Vector3(e * 0.40, 0.49, 0.55), Vector3(e * 0.38, 0.58, 0.52), Vector3(e * 0.24, 0.62, 0.56), Vector3(e * 0.12, 0.54, 0.72)], 0.011, "hose", 7)
		s.level = FineSolid.ALL
		# The rods the driver finds its ends by, with a flag.
		s.rod(Vector3(e * (w - 0.04), high - 0.05, -0.20), Vector3(e * (w - 0.04), high + 0.72, -0.22), 0.011, "orange", 8)
		s.turned(Vector3(e * (w - 0.04), high - 0.05, -0.20), Vector3.UP, [Vector2(0.030, 0.0), Vector2(0.026, 0.05), Vector2(0.015, 0.09)], "black", 10)
		s.box(Vector3(e * (w - 0.04) - e * 0.055, high + 0.66, -0.22), Vector3(0.050, 0.040, 0.002), "orange", 0.0)
	# A rubber flap keeps the snow off the windshield, under a strip of bolts.
	s.level = FineSolid.NEAR
	var flap := func(i: int, k: int) -> Vector3:
		var x := lerpf(-w, w, k / 30.0)
		var t := i / 6.0
		return Vector3(x, high + 0.012 - t * t * 0.055 + sin(x * 9.0) * 0.010 * t, lerpf(-0.26, -0.52, t))
	_skin(s, 6, 30, flap, "rubber", false, Vector3(0, -50, 0))
	_skin(s, 6, 30, func(i: int, k: int) -> Vector3: return (flap.call(i, k) as Vector3) - Vector3(0, 0.010, 0), "rubber", false, Vector3(0, 50, 0))
	s.level = FineSolid.FAR
	s.span(Vector3(-w, high - 0.02, -0.52), Vector3(w, high + 0.01, -0.26), "rubber", 0.0)
	s.level = FineSolid.ALL
	s.span(Vector3(-w, high + 0.006, -0.31), Vector3(w, high + 0.016, -0.25), "steel", 0.003)
	for i in 12:
		s.bolt(Vector3(lerpf(-w + 0.10, w - 0.10, i / 11.0), high + 0.016, -0.28), Vector3.UP, 0.010)


## The frame that carries the blade: two arms, the ring it turns on with its pin holes, the ram that lifts it.
static func push_frame(s: FineSolid) -> void:
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(e * 0.18, 0.36, 0.10), Vector3(e * 0.55, 0.42, 0.80)], 0.055, PAINT, 12)
		s.box(Vector3(e * 0.55, 0.42, 0.80), Vector3(0.022, 0.085, 0.075), PAINT, 0.012)
		s.bolt(Vector3(e * 0.572, 0.42, 0.80), Vector3.RIGHT * e, 0.022)
	s.span(Vector3(-0.60, 0.34, 0.74), Vector3(0.60, 0.50, 0.86), "black", 0.016)
	s.turned(Vector3(0, 0.30, 0.10), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.10, 0.0), Vector2(0.10, 0.20), Vector2(0.07, 0.215), Vector2(0.0, 0.215)], "steel", 20)
	s.turned(Vector3(0, 0.345, 0.34), Vector3.UP, [Vector2(0.0, -0.016), Vector2(0.23, -0.016), Vector2(0.235, 0.0), Vector2(0.23, 0.016), Vector2(0.0, 0.016)], PAINT, 28)
	s.level = FineSolid.NEAR
	for i in 9:
		var a := lerpf(0.25, PI - 0.25, i / 8.0)
		s.turned(Vector3(cos(a) * 0.195, 0.3615, 0.34 + sin(a) * 0.195), Vector3.UP, [Vector2(0.016, 0.0), Vector2(0.0, 0.0005)], "#0a0a0a:0.9", 10, true)
	# Chains to the bumper, in case a pin breaks.
	for e: float in [-1.0, 1.0]:
		for i in 7:
			var t := i / 6.0
			var p := Vector3(e * lerpf(0.24, 0.42, t), lerpf(0.36, 0.52, t) - sin(PI * t) * 0.12, lerpf(0.26, 0.78, t))
			s.box(Transform3D(Basis.from_euler(Vector3(-0.3, 0.2 * e, (PI / 2.0) * (i % 2))), p), Vector3(0.022, 0.007, 0.048), "worn", 0.007)
	s.level = FineSolid.ALL


## A flat plate with a curl at the top, `l` long, that hangs at the right side of the truck and looks to the right.
static func wing(s: FineSolid, l: float) -> void:
	var line := [Vector2(0.045, 0.0), Vector2(0.004, 0.16), Vector2(0.0, 0.40), Vector2(0.012, 0.62), Vector2(0.055, 0.78), Vector2(0.14, 0.865)]
	# `curved` bends along the truck, a wing across it.
	var was := s.at
	s.at = was * Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3.ZERO)
	var turned := line.map(func(q: Vector2) -> Vector2: return Vector2(-q.x, q.y))
	s.level = FineSolid.NEAR
	RigCloseup.curved(s, _curve(turned, 4), 0.0, l, PAINT)
	s.level = FineSolid.FAR
	RigCloseup.curved(s, turned, 0.0, l, PAINT)
	s.level = FineSolid.ALL
	s.at = was
	s.span(Vector3(0.012, 0.0, 0.0), Vector3(0.050, 0.145, l), "worn", 0.005)
	s.span(Vector3(0.010, -0.002, 0.0), Vector3(0.054, 0.026, l), BARE, 0.004)
	for i in 8:
		s.bolt(Vector3(0.050, 0.095, 0.16 + i * (l - 0.32) / 7.0), Vector3.RIGHT, 0.012)
	for i in 5:
		var z := 0.08 + i * 0.56
		s.wall(PackedVector2Array([Vector2(-0.075, 0.08), Vector2(0.0, 0.08), Vector2(-0.004, 0.40), Vector2(0.006, 0.62), Vector2(0.045, 0.78), Vector2(-0.075, 0.66)]), z, z + 0.022, PAINT)
	for y: float in [0.24, 0.58]:
		s.span(Vector3(-0.090, y, 0.04), Vector3(-0.045, y + 0.07, l - 0.06), PAINT, 0.010)
	# The hinge ahead, its pin, and the eye the cable lifts it by.
	s.rod(Vector3(-0.03, 0.05, 0.0), Vector3(-0.03, 0.80, 0.0), 0.030, "steel", 12)
	for y: float in [0.16, 0.44, 0.70]:
		s.rod(Vector3(-0.03, y - 0.05, 0.0), Vector3(-0.03, y + 0.05, 0.0), 0.044, "black", 12)
	s.rod(Vector3(0.02, 0.78, l - 0.04), Vector3(0.02, 1.45, l - 0.04), 0.011, "orange", 8)
	s.box(Vector3(0.02, 1.40, l - 0.095), Vector3(0.002, 0.040, 0.050), "orange", 0.0)
	s.level = FineSolid.NEAR
	TrashCloseup.say(s, Vector3(0.0145, 0.44, l * 0.5), FACE_X, INK, "KEEP CLEAR OF THE WING", 0.075, l * 0.72)
	for i in 9:
		s.wall(PackedVector2Array([Vector2(0.0072, 0.24), Vector2(0.0082, 0.24), Vector2(0.0082, 0.30), Vector2(0.0072, 0.30)]), 0.12 + i * 0.25, 0.24 + i * 0.25, "red" if i % 2 else "decal")
	s.level = FineSolid.ALL


## Snow that a blade rolls ahead of it: lumps in a loose roll, thinner at its ends, 0.42 round and 3.1 long.
static func roll(s: FineSolid) -> void:
	var f := FastNoiseLite.new()
	f.seed = 5
	f.frequency = 1.0
	f.fractal_octaves = 3
	var make := func(rows: int, cols: int) -> Callable:
		return func(i: int, k: int) -> Vector3:
			var t := float(i) / rows
			var x := lerpf(-1.55, 1.55, t)
			var a := TAU * k / cols
			var end := pow(1.0 - pow(absf(t * 2.0 - 1.0), 5.0), 0.6)
			# A crest that curls forward, on lumps of all sizes.
			var r := 0.42 * end * (0.90 + 0.34 * f.get_noise_3d(x * 1.7, cos(a) * 0.9, sin(a) * 0.9) + 0.22 * f.get_noise_3d(x * 5.0, cos(a) * 2.4, sin(a) * 2.4))
			return Vector3(x + 0.05 * f.get_noise_2d(x * 3.0, a), cos(a) * r, sin(a) * r)
	s.level = FineSolid.NEAR
	_grid(s, 60, 24, make.call(60, 24), SNOW)
	# Clods that fall off it.
	for i in 26:
		var a := i * 2.4
		var x := -1.45 + i * 0.116
		var r := 0.030 + 0.030 * absf(sin(i * 5.1))
		_clod(s, Vector3(x, cos(a) * 0.40, sin(a) * 0.40), r, i, f)
	s.level = FineSolid.FAR
	_grid(s, 14, 8, make.call(14, 8), SNOW)
	s.level = FineSolid.ALL


## A closed roll along x: like `_skin`, but outward is away from its axis.
static func _grid(s: Solid, rows: int, cols: int, at: Callable, what: String) -> void:
	var p := []
	for i in rows + 1:
		p.append(range(cols).map(func(k: int) -> Vector3: return at.call(i, k)))
	s.use(what)
	var norm := func(i: int, k: int) -> Vector3:
		var a: Vector3 = p[mini(i + 1, rows)][k] - p[maxi(i - 1, 0)][k]
		var b: Vector3 = p[i][(k + 1) % cols] - p[i][(k + cols - 1) % cols]
		var q := a.cross(b)
		var way: Vector3 = p[i][k] * Vector3(0, 1, 1)
		if q.length_squared() < 1e-12:
			return Vector3.RIGHT * (1.0 if i > rows / 2 else -1.0)
		return (q if q.dot(way) >= 0.0 else -q).normalized()
	for i in rows:
		for k in cols:
			var j := (k + 1) % cols
			s.quad4([p[i][k], p[i][j], p[i + 1][j], p[i + 1][k]], [norm.call(i, k), norm.call(i, j), norm.call(i + 1, j), norm.call(i + 1, k)])


static func _clod(s: Solid, at: Vector3, r: float, n: int, f: FastNoiseLite) -> void:
	_skin(s, 5, 8, func(i: int, k: int) -> Vector3:
		var b := PI * i / 5.0
		var a := TAU * k / 8.0
		var d := Vector3(sin(b) * cos(a), cos(b), sin(b) * sin(a))
		return at + d * r * (1.0 + 0.5 * f.get_noise_3dv(d * 1.4 + Vector3(n, 0, 0))), SNOW, true, at)


## A bank left by a blade, about 0.8 high and 1.05 round: soft at its foot, with clods lying on it.
static func mound(s: FineSolid, n: int) -> void:
	var f := FastNoiseLite.new()
	f.seed = n
	f.frequency = 0.9
	f.fractal_octaves = 3
	var high := func(x: float, z: float) -> float:
		var r := sqrt(x * x + z * z) / 1.05
		return 0.80 * pow(maxf(0.0, 1.0 - r * r), 0.95) * (1.0 + 0.42 * f.get_noise_2d(x * 1.6, z * 1.6)) + 0.035 * f.get_noise_2d(x * 9.0, z * 9.0) * (1.0 - r) - 0.03
	_skin(s, 20, 40, func(i: int, k: int) -> Vector3:
		var r := pow(i / 20.0, 0.85) * 1.05
		var a := TAU * k / 40.0
		return Vector3(cos(a) * r, high.call(cos(a) * r, sin(a) * r), sin(a) * r), SNOW, true, Vector3(0, -3, 0))
	for i in 12:
		var a := i * 2.4 + n
		var r := 0.20 + 0.60 * fmod(i * 0.618, 1.0)
		var c := 0.035 + 0.045 * absf(sin(i * 3.7 + n))
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = maxf(0.0, high.call(p.x, p.z)) - c * 0.15
		_clod(s, p, c, i, f)
	s.afar()
	_skin(s, 7, 14, func(i: int, k: int) -> Vector3:
		var r := i / 7.0 * 1.05
		var a := TAU * k / 14.0
		return Vector3(cos(a) * r, high.call(cos(a) * r, sin(a) * r), sin(a) * r), SNOW, true, Vector3(0, -3, 0))
	s.level = FineSolid.ALL


## In the hands: a scoop of blue plastic with ribs, a steel strip to scrape with, a wooden shaft and a D of a grip.
static func shovel(s: FineSolid) -> void:
	const BLUE := "#1d4f86:0.42:0:0.6"
	const WOOD := "#9a7040:0.55:0:0.5"
	s.tube([Vector3(0, 0, -0.60), Vector3(0, 0, -0.45), Vector3(0, 0, 0.60)], [0.0165, 0.0175, 0.0155], WOOD, 16)
	s.box(Vector3(0, 0, 0.625), Vector3(0.020, 0.016, 0.028), "black", 0.010, 2)
	s.tube([Vector3(0, 0, 0.63), Vector3(-0.045, 0, 0.655), Vector3(-0.066, 0, 0.690), Vector3(-0.060, 0, 0.730)], 0.0115, "black", 10)
	s.tube([Vector3(0, 0, 0.63), Vector3(0.045, 0, 0.655), Vector3(0.066, 0, 0.690), Vector3(0.060, 0, 0.730)], 0.0115, "black", 10)
	s.tube([Vector3(-0.066, 0, 0.730), Vector3(0.066, 0, 0.730)], 0.0165, "black", 14)
	var pan := func(n: int, m: int, lift: float) -> Callable:
		return func(i: int, k: int) -> Vector3:
			var t := float(i) / n
			var x := lerpf(-0.24, 0.24, float(k) / m)
			var side := pow(absf(x) / 0.24, 6.0)
			var y := -0.030 - 0.028 * sin(PI * minf(1.0, t * 1.15)) + 0.085 * pow(t, 5.0) + side * 0.050 * t
			return Vector3(x * lerpf(1.0, 0.94, t), y + lift, lerpf(-1.02, -0.545, t))
	for q: Array in [[FineSolid.NEAR, 16, 24], [FineSolid.FAR, 4, 4]]:
		s.level = q[0]
		_skin(s, q[1], q[2], pan.call(q[1], q[2], 0.003), BLUE, false, Vector3(0, -5, -0.8))
		_skin(s, q[1], q[2], pan.call(q[1], q[2], -0.003), BLUE, false, Vector3(0, 5, -0.8))
	s.level = FineSolid.ALL
	s.box(Vector3(0, -0.030, -1.020), Vector3(0.241, 0.0045, 0.018), "#b4b7b8:0.25:0.8:0.3", 0.003)
	# The socket the shaft goes into, and ribs that fan out from it.
	s.tube([Vector3(0, -0.002, -0.40), Vector3(0, 0.0, -0.52), Vector3(0, 0.002, -0.62), Vector3(0, -0.012, -0.68), Vector3(0, -0.036, -0.74), Vector3(0, -0.053, -0.82)], [0.0225, 0.0240, 0.0235, 0.0210, 0.0150, 0.0040], BLUE, 14)
	s.level = FineSolid.NEAR
	for x: float in [-0.17, -0.085, 0.085, 0.17]:
		s.tube([Vector3(x * 0.95, 0.006, -0.61), Vector3(x, -0.030, -0.70), Vector3(x, -0.050, -0.80), Vector3(x, -0.0525, -0.88), Vector3(x, -0.0325, -0.99)], [0.001, 0.0045, 0.0045, 0.0045, 0.001], BLUE, 6)
	for x: float in [-0.21, -0.07, 0.07, 0.21]:
		s.bolt(Vector3(x, -0.0255, -1.018), Vector3.UP, 0.0045)
	for z: float in [-0.44, -0.50]:
		s.bolt(Vector3(0, 0.0215, z), Vector3.UP, 0.0045)
	s.level = FineSolid.ALL


# ---------------------------------------------------------------- the truck

## On the bed that PlowModels.bed draws: straps, hoses, bolts and what is written there.
static func dress_bed(s: FineSolid) -> void:
	for e: float in [-1.0, 1.0]:
		# The brine tanks: straps, a lid, a scale to read them by and the hose that joins them.
		for z: float in [0.05, 1.75]:
			var o := -1.0 if z < 1.0 else 1.0
			s.turned(Vector3(e * 0.86, 1.36, z), Vector3.BACK * o, [Vector2(0.20, 0.0), Vector2(0.185, 0.035), Vector2(0.13, 0.060), Vector2(0.0, 0.070)], "decal", 24)
		s.level = FineSolid.NEAR
		for z: float in [0.36, 0.90, 1.44]:
			s.turned(Vector3(e * 0.86, 1.36, z), Vector3.BACK, [Vector2(0.201, -0.022), Vector2(0.205, -0.020), Vector2(0.205, 0.020), Vector2(0.201, 0.022)], "worn", 28)
			s.bolt(Vector3(e * 1.066, 1.36, z), Vector3.RIGHT * e, 0.011)
		s.turned(Vector3(e * 0.90, 1.548, 0.64), Vector3.UP, [Vector2(0.060, 0.0), Vector2(0.060, 0.025), Vector2(0.050, 0.034), Vector2(0.0, 0.034)], "black", 16)
		TrashCloseup.say(s, Vector3(e * 1.0615, 1.40, 1.17), FACE_X if e > 0.0 else FACE_X.transposed(), "#1c4a7c:0.5", "SALT BRINE", 0.050, 0.44)
		s.tube([Vector3(e * 0.86, 1.18, 1.60), Vector3(e * 0.86, 1.04, 1.90), Vector3(e * 0.80, 0.82, 2.30), Vector3(e * 0.72, 0.56, 2.60)], 0.016, "hose", 8)
		# Bolts through the feet of the stakes.
		for i in 6:
			s.bolt(Vector3(e * 1.045, 1.131, -0.70 + i * 0.67), Vector3.UP, 0.010)
		# Nozzles of the bar.
		for i in 5:
			var x := e * (0.10 + i * 0.235)
			s.turned(Vector3(x, 0.500, 2.62), Vector3.DOWN, [Vector2(0.014, 0.0), Vector2(0.014, 0.022), Vector2(0.007, 0.040), Vector2(0.0, 0.040)], "#8a6a2e:0.4:0.7", 8)
		s.level = FineSolid.ALL
	# The tail: a hood over the end of the conveyor, its motor with two hoses, a skirt round the plate that spins.
	RigBodies.hull(s, [Vector2(2.70, 1.10), Vector2(2.70, 1.40), Vector2(2.86, 1.40), Vector2(3.05, 1.22), Vector2(3.05, 0.98), Vector2(2.96, 0.90)], -0.335, 0.335, "#83868a:0.45:0.5:1.0", 0.05, 0.014)
	s.turned(Vector3(0.335, 1.14, 2.84), Vector3.RIGHT, [Vector2(0.075, 0.0), Vector2(0.075, 0.05), Vector2(0.060, 0.065), Vector2(0.060, 0.15), Vector2(0.050, 0.165), Vector2(0.0, 0.165)], "black", 18)
	s.level = FineSolid.NEAR
	for d: float in [0.0, 0.055]:
		s.tube([Vector3(0.43 + d, 1.20, 2.84), Vector3(0.44 + d, 1.30, 2.82), Vector3(0.62 + d, 1.27, 2.74), Vector3(0.80 + d * 0.5, 1.16, 2.66)], 0.013, "hose", 8)
	RigCloseup.danger(s, Vector3(0.0, 1.10, 3.0515), FACE_BACK, Vector2(0.15, 0.085), ["THE PLATE SPINS", "STAY OFF THE TAIL", "WHILE IT SPREADS"])
	for x: float in [-0.30, 0.30]:
		for y: float in [1.00, 1.20]:
			s.bolt(Vector3(x, y, 3.05), Vector3.BACK, 0.010)
	TrashCloseup.say(s, Vector3(0.0, 1.80, 2.7215), FACE_BACK, PAPER, "SALT", 0.20, 1.0)
	s.level = FineSolid.ALL
	var skirt := []
	for i in 13:
		var a := PI + PI * i / 12.0
		skirt.append(Vector3(cos(a) * 0.33, 0.60, 3.05 + sin(a) * 0.33))
	for i in 12:
		s.use("rubber")
		for f: float in [-1.0, 1.0]:
			var a: Vector3 = skirt[i]
			var b: Vector3 = skirt[i + 1]
			var o := ((a + b) * 0.5 - Vector3(0, 0.60, 3.05)).normalized() * f
			s.quad4([a + o * 0.004, b + o * 0.004, b + o * 0.004 - Vector3(0, 0.13, 0), a + o * 0.004 - Vector3(0, 0.13, 0)], [o, o, o, o])
	# The grate over the hopper has bars along it too.
	for x: float in [-0.70, -0.35, 0.0, 0.35, 0.70]:
		s.span(Vector3(x - 0.012, 2.112, -0.80), Vector3(x + 0.012, 2.128, 2.70), "worn", 0.0)


# ---------------------------------------------------------------- the yard

## The loader without its arm: [the machine, the arm with its bucket]. The arm turns about (0, 1.45, -0.65).
static func loader(s: FineSolid, a: FineSolid) -> void:
	# Behind: the engine under a hood that falls away, a weight at the end; ahead: the frame that carries the arm.
	RigBodies.hull(s, [Vector2(0.10, 0.72), Vector2(0.10, 1.42), Vector2(0.86, 1.52), Vector2(1.60, 1.48), Vector2(2.12, 1.34), Vector2(2.20, 1.20), Vector2(2.20, 0.72)], -0.62, 0.62, PAINT, 0.10, 0.045)
	RigBodies.hull(s, [Vector2(1.72, 0.52), Vector2(1.72, 0.98), Vector2(2.24, 0.98), Vector2(2.36, 0.88), Vector2(2.36, 0.60), Vector2(2.26, 0.52)], -0.84, 0.84, "#26282b:0.6:0.1:1.0", 0.06, 0.03)
	RigBodies.hull(s, [Vector2(-1.52, 0.50), Vector2(-1.56, 0.86), Vector2(-1.10, 1.30), Vector2(-0.86, 1.60), Vector2(-0.50, 1.60), Vector2(-0.18, 1.20), Vector2(-0.10, 0.56)], -0.30, 0.30, PAINT, 0.08, 0.03)
	for e: float in [-1.0, 1.0]:
		RigBodies.hull(s, [Vector2(-1.20, 0.80), Vector2(-0.86, 1.60), Vector2(-0.46, 1.60), Vector2(-0.24, 0.80)], e * 0.46, e * 0.53, PAINT, 0.10, 0.015)
	s.box(Vector3(0, 0.62, -0.55), Vector3(0.50, 0.12, 0.75), "frame", 0.03)
	s.box(Vector3(0, 0.62, 1.0), Vector3(0.46, 0.13, 1.0), "frame", 0.03)
	s.rod(Vector3(0, 0.44, 0.08), Vector3(0, 1.16, 0.08), 0.075, "steel", 16)
	s.rod(Vector3(-0.56, 1.45, -0.65), Vector3(0.56, 1.45, -0.65), 0.055, "steel", 16)
	for e: float in [-1.0, 1.0]:
		var o := Vector3.RIGHT * e
		RigBodies.louvre(s, e * 0.62, e, 0.98, 1.34, 1.24, 1.98)
		RigBodies.door(s, e * 0.62, e, 0.80, 1.40, 0.62, 1.16)
		for z: float in [-0.95, 1.35]:
			_tyre(s, Vector3(e * 0.92, 0.62, z), o)
			s.rod(Vector3(e * 0.30, 0.62, z), Vector3(e * 0.80, 0.62, z), 0.10, "frame", 14)
			# A fender over it.
			var arc := []
			for i in 13:
				var q := lerpf(0.55, PI - 0.55, i / 12.0)
				arc.append(Vector2(z + cos(q) * 0.72, 0.62 + sin(q) * 0.72))
			RigCloseup.curved(s, arc, minf(e * 0.66, e * 1.12), maxf(e * 0.66, e * 1.12), "#1b1c1e:0.7:0:0.9")
		# Steps up to the seat, with a rail.
		for i in 3:
			s.box(Vector3(e * 0.80, 0.56 + i * 0.26, 0.24), Vector3(0.13, 0.014, 0.15), "#5d6164:0.6:0.4", 0.005)
		for z: float in [0.09, 0.39]:
			s.rod(Vector3(e * 0.90, 0.54, z), Vector3(e * 0.72, 1.16, z), 0.016, "black", 8)
		s.tube([Vector3(e * 0.64, 1.42, -0.06), Vector3(e * 0.70, 1.44, -0.08), Vector3(e * 0.70, 2.15, -0.08), Vector3(e * 0.62, 2.20, -0.06)], 0.014, "yellow", 8)
		s.level = FineSolid.NEAR
		RigCloseup.danger(s, Vector3(e * 0.6215, 1.18, 0.36), FACE_X if e > 0.0 else FACE_X.transposed(), Vector2(0.095, 0.065), ["IT BENDS HERE", "STAY OUT"])
		s.level = FineSolid.ALL
	# The cab: posts, a floor, the roof with lamps, a wheel, a seat and two levers.
	s.box(Vector3(0, 1.44, 0.42), Vector3(0.60, 0.03, 0.56), "#3c3f42:0.7:0.2", 0.01)
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(e * 0.56, 1.44, -0.12), Vector3(e * 0.56, 1.90, -0.10), Vector3(e * 0.54, 2.66, 0.02)], 0.036, "black", 10)
		s.tube([Vector3(e * 0.56, 1.44, 0.94), Vector3(e * 0.54, 2.66, 0.88)], 0.036, "black", 10)
		s.box(Vector3(e * 0.42, 2.60, -0.20), Vector3(0.080, 0.050, 0.045), "black", 0.016, 2)
		s.box(Vector3(e * 0.42, 2.60, -0.247), Vector3(0.068, 0.038, 0.004), "lens", 0.004)
		s.box(Vector3(e * 0.30, 1.86, 0.62), Vector3(0.035, 0.022, 0.15), "trim", 0.016, 2)
		s.box(Vector3(e * 0.52, 1.18, 2.205), Vector3(0.070, 0.045, 0.012), "red", 0.010)
	s.box(Vector3(0, 2.70, 0.42), Vector3(0.68, 0.045, 0.66), PAINT, 0.040, 3)
	s.box(Vector3(0, 1.66, 0.54), Vector3(0.23, 0.055, 0.23), "seat", 0.045, 3)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0, 1.95, 0.78)), Vector3(0.22, 0.27, 0.05), "seat", 0.045, 3)
	s.box(Vector3(0, 1.53, 0.54), Vector3(0.15, 0.08, 0.15), "rubber", 0.02)
	RigBodies.hull(s, [Vector2(-0.16, 1.45), Vector2(-0.16, 1.90), Vector2(-0.10, 1.96), Vector2(0.04, 1.86), Vector2(0.00, 1.45)], -0.26, 0.26, "trim", 0.03, 0.014)
	var ring := []
	var tilt := Basis(Vector3.RIGHT, 0.55)
	for i in 29:
		ring.append(Vector3(0, 2.02, 0.14) + tilt * Vector3(cos(TAU * i / 28.0) * 0.19, 0, sin(TAU * i / 28.0) * 0.19))
	s.tube(ring, 0.013, "trim", 8, false)
	s.rod(Vector3(0, 1.86, -0.02), Vector3(0, 2.02, 0.14), 0.022, "trim", 10)
	for q: float in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		s.rod(Vector3(0, 2.02, 0.14), Vector3(0, 2.02, 0.14) + tilt * Vector3(sin(q) * 0.185, 0, -cos(q) * 0.185), 0.009, "trim", 6)
	for x: float in [0.34, 0.41]:
		s.rod(Vector3(x, 1.72, 0.34), Vector3(x, 1.94, 0.30), 0.007, "steel", 8)
		s.turned(Vector3(x, 1.94, 0.30), Vector3.UP, [Vector2(0.008, -0.015), Vector2(0.020, 0.0), Vector2(0.018, 0.018), Vector2(0.0, 0.024)], "red" if x < 0.4 else "black", 12)
	s.box(Vector3(0.375, 1.64, 0.34), Vector3(0.065, 0.10, 0.09), "trim", 0.02)
	s.turned(Vector3(0.3, 2.74, 0.75), Vector3.UP, [Vector2(0.075, 0.0), Vector2(0.075, 0.02), Vector2(0.065, 0.025), Vector2(0.058, 0.12), Vector2(0.035, 0.145), Vector2(0.0, 0.15)], "orange", 18)
	RigBodies.stack(s, Vector3(-0.32, 1.46, 1.34), 0.62)
	for i in 7:
		s.box(Vector3(0, 1.02 + i * 0.038, 2.206), Vector3(0.38, 0.010, 0.006), "#0c0d0e:0.8", 0.0)
	RigBodies.tape(s, -0.80, 0.80, 0.76, 2.362, 1.0, 10)
	s.level = FineSolid.NEAR
	s.turned(Vector3(0.28, 1.485, 1.10), Vector3.UP, [Vector2(0.055, 0.0), Vector2(0.055, 0.04), Vector2(0.0, 0.05)], "black", 16)
	TrashCloseup.say(s, Vector3(0, 0.62, 2.3615), FACE_BACK, PAPER, "SALT YARD", 0.075, 1.3)
	s.level = FineSolid.ALL
	# The arm: two plates that bend down to the bucket, a pipe between them, the ram and the link that tip it.
	for e: float in [-1.0, 1.0]:
		RigBodies.hull(a, [Vector2(0.10, 0.09), Vector2(0.10, -0.09), Vector2(-0.85, -0.05), Vector2(-1.30, -0.32), Vector2(-1.70, -0.76), Vector2(-1.84, -0.66), Vector2(-1.42, -0.10), Vector2(-0.95, 0.19)], e * 0.36, e * 0.43, PAINT, 0.10, 0.014)
		a.turned(Vector3(e * 0.43, 0, 0), Vector3.RIGHT * e, [Vector2(0.070, 0.0), Vector2(0.070, 0.02), Vector2(0.0, 0.026)], "steel", 16)
		a.turned(Vector3(e * 0.43, -0.68, -1.74), Vector3.RIGHT * e, [Vector2(0.050, 0.0), Vector2(0.050, 0.02), Vector2(0.0, 0.026)], "steel", 14)
		a.level = FineSolid.NEAR
		a.tube([Vector3(e * 0.35, 0.02, -0.05), Vector3(e * 0.34, 0.06, -0.60), Vector3(e * 0.34, 0.02, -1.00)], 0.012, "hose", 7)
		a.level = FineSolid.ALL
	a.rod(Vector3(-0.38, -0.02, -0.98), Vector3(0.38, -0.02, -0.98), 0.080, PAINT, 16)
	a.rod(Vector3(0, 0.14, -0.10), Vector3(0, 0.26, -0.62), 0.052, "black", 14)
	a.rod(Vector3(0, 0.26, -0.62), Vector3(0, 0.33, -0.95), 0.028, "rod", 12)
	RigBodies.hull(a, [Vector2(-0.90, 0.38), Vector2(-0.94, 0.28), Vector2(-1.03, -0.10), Vector2(-1.03, -0.30), Vector2(-1.12, -0.30), Vector2(-1.08, 0.10), Vector2(-1.00, 0.38)], -0.055, 0.055, PAINT, 0.03, 0.010)
	a.rod(Vector3(0, -0.24, -1.08), Vector3(0, -0.36, -1.72), 0.036, "steel", 10)
	# The bucket: a floor and a round back, thick lips, a bolted edge.
	var back := _curve([Vector2(-2.55, -0.94), Vector2(-2.05, -0.965), Vector2(-1.78, -0.86), Vector2(-1.68, -0.62), Vector2(-1.70, -0.36), Vector2(-1.85, -0.10)], 4)
	RigCloseup.curved(a, back, -1.15, 1.15, "worn")
	RigCloseup.curved(a, back.map(func(q: Vector2) -> Vector2: return q + Vector2(0.018, -0.014)), -1.15, 1.15, PAINT)
	for e: float in [-1.0, 1.0]:
		RigBodies.hull(a, back + [Vector2(-1.94, -0.14)], e * 1.13, e * 1.165, "worn", 0.0, 0.006)
		a.box(Transform3D(Basis(Vector3.RIGHT, -0.91), Vector3(e * 1.148, -0.53, -2.24)), Vector3(0.022, 0.030, 0.50), "steel", 0.006)
	a.span(Vector3(-1.17, -0.985, -2.62), Vector3(1.17, -0.945, -2.36), BARE, 0.012)
	a.span(Vector3(-1.16, -0.12, -1.90), Vector3(1.16, -0.07, -1.82), PAINT, 0.012)
	for i in 10:
		a.bolt(Vector3(-1.05 + i * 0.2333, -0.945, -2.46), Vector3.UP, 0.014)
	for x: float in [-0.39, 0.0, 0.39]:
		RigBodies.hull(a, [Vector2(-1.70, -0.28), Vector2(-1.66, -0.72), Vector2(-1.76, -0.88), Vector2(-1.82, -0.60), Vector2(-1.80, -0.30)], x - 0.02, x + 0.02, PAINT, 0.02, 0.006)
	# From afar, a few plain shapes.
	s.afar()
	s.box(Vector3(0, 1.10, 1.15), Vector3(0.62, 0.38, 1.05), PAINT, 0.0)
	s.box(Vector3(0, 0.75, 2.0), Vector3(0.84, 0.23, 0.32), "#26282b:0.6:0.1:1.0", 0.0)
	s.box(Vector3(0, 1.05, -0.82), Vector3(0.50, 0.50, 0.50), PAINT, 0.0)
	s.box(Vector3(0, 0.62, 0.2), Vector3(0.48, 0.12, 1.7), "frame", 0.0)
	s.box(Vector3(0, 1.85, 0.62), Vector3(0.23, 0.38, 0.22), "seat", 0.0)
	s.box(Vector3(0, 1.68, -0.08), Vector3(0.26, 0.24, 0.08), "trim", 0.0)
	s.box(Vector3(0, 2.70, 0.42), Vector3(0.68, 0.045, 0.66), PAINT, 0.0)
	s.rod(Vector3(-0.32, 1.46, 1.34), Vector3(-0.32, 2.10, 1.34), 0.07, "worn", 6)
	for e: float in [-1.0, 1.0]:
		for z: float in [-0.95, 1.35]:
			s.turned(Vector3(e * 0.92, 0.62, z), Vector3.RIGHT * e, [Vector2(0.32, 0.14), Vector2(0.52, 0.18), Vector2(0.62, 0.11), Vector2(0.62, -0.11), Vector2(0.52, -0.18), Vector2(0.0, -0.16)], "rubber", 14)
			s.turned(Vector3(e * 0.92, 0.62, z), Vector3.RIGHT * e, [Vector2(0.33, 0.10), Vector2(0.0, 0.09)], PAINT, 10)
			s.box(Vector3(e * 0.89, 1.32, z), Vector3(0.23, 0.015, 0.40), "black", 0.0)
		for z: float in [-0.10, 0.92]:
			s.rod(Vector3(e * 0.56, 1.44, z), Vector3(e * 0.54, 2.66, z), 0.036, "black", 5)
	s.level = FineSolid.ALL
	a.afar()
	for e: float in [-1.0, 1.0]:
		a.tube([Vector3(e * 0.40, 0.0, 0.0), Vector3(e * 0.40, 0.07, -0.95), Vector3(e * 0.40, -0.70, -1.77)], 0.10, PAINT, 5)
		a.plate(PackedVector2Array([Vector2(-2.55, -0.94), Vector2(-1.85, -0.10), Vector2(-1.68, -0.45), Vector2(-1.78, -0.86), Vector2(-2.05, -0.965)]), e * 1.13, e * 1.165, "worn")
	a.sheet([Vector2(-2.60, -0.96), Vector2(-2.05, -0.965), Vector2(-1.78, -0.86), Vector2(-1.68, -0.62), Vector2(-1.70, -0.36), Vector2(-1.85, -0.10)], -1.15, 1.15, 0.03, "worn")
	a.level = FineSolid.ALL


## A tyre with lugs like a tractor's, on a yellow rim.
static func _tyre(s: FineSolid, at: Vector3, o: Vector3) -> void:
	s.level = FineSolid.FAR
	s.turned(at, o, [Vector2(0.30, 0.13), Vector2(0.52, 0.18), Vector2(0.62, 0.12), Vector2(0.62, -0.12), Vector2(0.52, -0.18), Vector2(0.0, -0.16)], "rubber", 16)
	s.turned(at, o, [Vector2(0.31, 0.10), Vector2(0.0, 0.09)], PAINT, 12)
	s.level = FineSolid.NEAR
	s.turned(at, o, [Vector2(0.31, 0.125), Vector2(0.34, 0.165), Vector2(0.42, 0.185), Vector2(0.52, 0.180), Vector2(0.565, 0.155), Vector2(0.585, 0.11), Vector2(0.590, 0.0), Vector2(0.585, -0.11), Vector2(0.565, -0.155), Vector2(0.52, -0.180), Vector2(0.42, -0.185), Vector2(0.34, -0.165), Vector2(0.31, -0.125)], "rubber", 40)
	for i in 22:
		for e: float in [-1.0, 1.0]:
			var a := TAU * (i + (0.5 if e > 0.0 else 0.0)) / 22.0
			var on := Transform3D(Basis(Vector3.RIGHT, a), at) * Transform3D(Basis(Vector3.UP, e * 0.55), Vector3(e * 0.085, 0.597, 0))
			s.box(on, Vector3(0.092, 0.024, 0.021), "rubber", 0.0)
	s.turned(at, o, [Vector2(0.325, 0.150), Vector2(0.325, 0.125), Vector2(0.290, 0.115), Vector2(0.270, 0.030), Vector2(0.18, 0.020), Vector2(0.17, 0.060), Vector2(0.11, 0.085), Vector2(0.0, 0.090)], PAINT, 32)
	s.turned(at, -o, [Vector2(0.31, 0.12), Vector2(0.0, 0.10)], "frame", 24)
	for i in 10:
		var a := TAU * i / 10.0
		s.bolt(at + o * 0.022 + Vector3(0, cos(a), sin(a)) * 0.225, o, 0.014)
	s.level = FineSolid.ALL


## The tank the trucks are filled from: a tall one of plastic on a slab, with a scale, a ladder, a pump and its hose.
static func brine_tank(s: FineSolid) -> void:
	const POLY := "#c6c5b6:0.52:0:0.9"
	s.box(Vector3(0, 0.03, -0.18), Vector3(1.12, 0.05, 1.28), "concrete", 0.02)
	var line := [Vector2(0.0, 0.06), Vector2(0.88, 0.06), Vector2(0.90, 0.10)]
	for y: float in [0.5, 1.0, 1.5, 2.0]:
		line.append_array([Vector2(0.90, y - 0.055), Vector2(0.918, y - 0.035), Vector2(0.918, y + 0.035), Vector2(0.90, y + 0.055)])
	line.append_array([Vector2(0.90, 2.12), Vector2(0.885, 2.19), Vector2(0.78, 2.32), Vector2(0.55, 2.44), Vector2(0.27, 2.50), Vector2(0.0, 2.50)])
	s.level = FineSolid.NEAR
	s.turned(Vector3.ZERO, Vector3.UP, line, POLY, 56)
	s.level = FineSolid.FAR
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.90, 0.06), Vector2(0.90, 2.14), Vector2(0.62, 2.42), Vector2(0.0, 2.50)], POLY, 18)
	s.level = FineSolid.ALL
	s.turned(Vector3(0, 2.49, 0), Vector3.UP, [Vector2(0.24, 0.0), Vector2(0.24, 0.06), Vector2(0.26, 0.06), Vector2(0.26, 0.10), Vector2(0.20, 0.12), Vector2(0.0, 0.125)], "black", 26)
	s.tube([Vector3(0.45, 2.40, 0.30), Vector3(0.45, 2.62, 0.30), Vector3(0.50, 2.66, 0.34), Vector3(0.55, 2.60, 0.38)], 0.030, POLY, 10)
	# Two straps down to the slab.
	for q: float in [0.7, PI - 0.7, PI + 0.9, TAU - 0.9]:
		var d := Vector3(cos(q), 0, sin(q))
		s.tube([d * 0.45 + Vector3(0, 2.49, 0), d * 0.80 + Vector3(0, 2.325, 0), d * 0.925 + Vector3(0, 2.15, 0), d * 0.930 + Vector3(0, 0.12, 0), d * 0.98 + Vector3(0, 0.085, 0)], 0.010, "worn", 6)
		s.bolt(d * 0.98 + Vector3(0, 0.082, 0), Vector3.UP, 0.018)
	s.level = FineSolid.NEAR
	# How full it is, in gallons, and what is in it.
	for i in 15:
		var y := 0.30 + i * 0.12
		var a := -PI / 2.0 + 0.62
		var d := Vector3(cos(a), 0, sin(a))
		var on := Basis(Vector3.UP, -a - PI / 2.0)
		s.box(Transform3D(on, d * 0.921 + Vector3(0, y, 0)), Vector3(0.050 if i % 5 == 0 else 0.026, 0.004, 0.0015), INK, 0.0)
		if i % 5 == 0 and i > 0:
			TrashCloseup.say(s, d * 0.924 + Vector3(0, y + 0.012, 0) + on * Vector3(-0.115, 0, 0.008), on, INK, "%d" % (i * 100), 0.045)
	TrashCloseup.say(s, Vector3(0, 1.74, -0.9215), Basis.IDENTITY, "#1c4a7c:0.5", "SALT BRINE", 0.115, 0.62)
	TrashCloseup.say(s, Vector3(0, 1.62, -0.9215), Basis.IDENTITY, INK, "23 PERCENT. DO NOT DRINK.", 0.040, 0.55)
	s.level = FineSolid.ALL
	# The outlet with its valve, the pump with a motor on it, and the hose the trucks are filled with.
	s.turned(Vector3(0, 0.25, -0.88), Vector3.FORWARD, [Vector2(0.085, 0.0), Vector2(0.085, 0.035), Vector2(0.045, 0.04), Vector2(0.045, 0.13)], "black", 18)
	s.box(Vector3(0, 0.25, -1.045), Vector3(0.050, 0.058, 0.040), "#8a6a2e:0.4:0.7", 0.014, 2)
	s.rod(Vector3(0, 0.30, -1.045), Vector3(0, 0.335, -1.045), 0.010, "steel", 8)
	s.box(Vector3(0.060, 0.342, -1.045), Vector3(0.085, 0.007, 0.014), "red", 0.006)
	s.box(Vector3(0, 0.115, -1.22), Vector3(0.24, 0.035, 0.14), "frame", 0.01)
	s.turned(Vector3(-0.05, 0.25, -1.20), Vector3.RIGHT, [Vector2(0.0, -0.05), Vector2(0.095, -0.05), Vector2(0.105, -0.03), Vector2(0.105, 0.03), Vector2(0.075, 0.05), Vector2(0.040, 0.06)], "#23507d:0.45:0.2:0.9", 22)
	s.turned(Vector3(0.02, 0.25, -1.20), Vector3.RIGHT, [Vector2(0.074, 0.0), Vector2(0.080, 0.02), Vector2(0.080, 0.19), Vector2(0.070, 0.21), Vector2(0.0, 0.21)], "#23507d:0.45:0.2:0.9", 20)
	s.level = FineSolid.NEAR
	for i in 14:
		var a := TAU * i / 14.0
		s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(0.13, 0.25 + cos(a) * 0.084, -1.20 + sin(a) * 0.084)), Vector3(0.075, 0.006, 0.0025), "#23507d:0.45:0.2:0.9", 0.0)
	s.level = FineSolid.ALL
	s.tube([Vector3(-0.05, 0.34, -1.20), Vector3(-0.05, 0.62, -1.19), Vector3(-0.05, 0.80, -1.12)], 0.030, "black", 12)
	# The box it is switched on at, on a post.
	s.box(Vector3(0.0, 0.62, -1.09), Vector3(0.022, 0.56, 0.022), "steel", 0.006)
	s.box(Vector3(0, 0.98, -1.15), Vector3(0.115, 0.145, 0.055), "#6c7074:0.5:0.2", 0.014, 2)
	s.level = FineSolid.NEAR
	s.label(Vector3(0, 1.075, -1.2058), Vector2(0.085, 0.030), PAPER, [["FILL A TRUCK", 0.020, 0.008, INK], ["GREEN STARTS IT", 0.012, -0.015, INK]])
	s.level = FineSolid.ALL
	for q: Array in [[-0.045, "#1f8a3c:0.35"], [0.045, "red"]]:
		s.turned(Vector3(q[0], 0.985, -1.205), Vector3.FORWARD, [Vector2(0.030, 0.0), Vector2(0.030, 0.008), Vector2(0.024, 0.010)], "steel", 18)
		s.turned(Vector3(q[0], 0.985, -1.205), Vector3.FORWARD, [Vector2(0.023, 0.006), Vector2(0.022, 0.018), Vector2(0.0, 0.021)], q[1], 18)
	s.level = FineSolid.NEAR
	for i in 4:
		var loop := []
		for k in 33:
			var a := TAU * k / 32.0
			loop.append(Vector3(0.42 + cos(a) * (0.20 + i * 0.010), 0.98 + sin(a) * (0.24 + i * 0.010), -1.02 - i * 0.034))
		s.tube(loop, 0.017, "hose", 7, false)
	s.level = FineSolid.FAR
	s.turned(Vector3(0.42, 0.98, -1.00), Vector3.FORWARD, [Vector2(0.18, 0.0), Vector2(0.26, 0.0), Vector2(0.26, 0.13), Vector2(0.18, 0.13)], "hose", 10)
	s.level = FineSolid.ALL
	s.box(Vector3(0.42, 1.205, -1.03), Vector3(0.050, 0.014, 0.12), "steel", 0.006)
	s.tube([Vector3(0.62, 0.98, -1.12), Vector3(0.63, 0.70, -1.12), Vector3(0.60, 0.60, -1.13)], 0.018, "hose", 8)
	s.turned(Vector3(0.60, 0.61, -1.13), Vector3.DOWN, [Vector2(0.024, 0.0), Vector2(0.032, 0.01), Vector2(0.032, 0.09), Vector2(0.026, 0.10), Vector2(0.0, 0.10)], "#a8843a:0.35:0.8", 14)
	s.afar()
	s.box(Vector3(0, 0.03, -0.18), Vector3(1.12, 0.05, 1.28), "concrete", 0.0)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.90, 0.06), Vector2(0.90, 2.14), Vector2(0.62, 2.42), Vector2(0.0, 2.50)], POLY, 20)
	s.turned(Vector3(0, 2.49, 0), Vector3.UP, [Vector2(0.25, 0.0), Vector2(0.25, 0.11), Vector2(0.0, 0.12)], "black", 12)
	s.box(Vector3(0, 0.98, -1.15), Vector3(0.115, 0.145, 0.055), "#6c7074:0.5:0.2", 0.0)
	s.box(Vector3(0, 0.45, -1.09), Vector3(0.03, 0.40, 0.03), "black", 0.0)
	s.box(Vector3(0.05, 0.22, -1.20), Vector3(0.18, 0.12, 0.10), "#23507d:0.45:0.2:0.9", 0.0)
	s.turned(Vector3(0.42, 0.98, -1.00), Vector3.FORWARD, [Vector2(0.18, 0.0), Vector2(0.26, 0.0), Vector2(0.26, 0.13), Vector2(0.18, 0.13)], "hose", 10)
	s.level = FineSolid.ALL
