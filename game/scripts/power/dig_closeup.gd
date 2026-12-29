class_name DigCloseup
## Holes in the ground and what goes with them: heaps of earth, the edge of a hole, a new patch in the street, the small digger,
## and the room below a grate in the sidewalk.

const EARTH: Array[String] = ["#432f1f:0.98:0.0:0.6", "#412e1e:0.98:0.0:0.6", "#453121:0.98:0.0:0.6", "#402d1d:0.98:0.0:0.6"]
const PAINT := "#a83f0b:0.60:0.0:1.0"
const DARK := "#1d1e20:0.62:0.0:0.8"
const STEEL := GearCloseup.STEEL
const INK := GearCloseup.INK
const PAPER := GearCloseup.PAPER


## A skin over rings of points, each quad in one of the shades, with normals across the edges.
static func _land(s: FineSolid, rings: Array, shades: Array[String], dice: RandomNumberGenerator, pick := Callable()) -> void:
	var many: int = rings[0].size()
	var lean := []
	for i in rings.size():
		var row := []
		for k in many:
			var along: Vector3 = rings[i][(k + 1) % many] - rings[i][(k + many - 1) % many]
			var down: Vector3 = rings[mini(i + 1, rings.size() - 1)][k] - rings[maxi(i - 1, 0)][k]
			var out := along.cross(down)
			row.append(Vector3.UP if out.length_squared() < 1e-10 else (out if out.y > 0.0 else -out).normalized())
		lean.append(row)
	for i in rings.size() - 1:
		for k in many:
			var j := (k + 1) % many
			s.use(pick.call(i, k) if pick.is_valid() else shades[dice.randi() % shades.size()])
			s.quad4([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]], [lean[i][k], lean[i][j], lean[i + 1][j], lean[i + 1][k]])


static func _clod(s: FineSolid, at: Vector3, r: float, dice: RandomNumberGenerator, what: String) -> void:
	var turn := Basis.from_euler(Vector3(dice.randf() * TAU, dice.randf() * TAU, 0))
	s.box(Transform3D(turn, at), Vector3(r, r * dice.randf_range(0.55, 0.85), r * dice.randf_range(0.6, 0.95)), what, 0.0)


## Earth that was tipped out beside a hole: half its length, its height, half its width.
static func heap(half: Vector3, seed_ := 6) -> ArrayMesh:
	return GearCloseup._of(["heap", half, seed_], func(s: FineSolid) -> void:
		var dice := RandomNumberGenerator.new()
		dice.seed = seed_
		for q: Array in [[FineSolid.NEAR, 26, 8], [FineSolid.FAR, 11, 3]]:
			s.level = q[0]
			var rings := []
			for i in int(q[2]) + 1:
				var t := float(i) / int(q[2])
				var ring := []
				for k in int(q[1]):
					var a := TAU * k / int(q[1])
					var w := 1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 5.0 + 2.0)
					# Two loads side by side: the top is a short ridge, and the sides lie as steep as earth will.
					var ridge := 0.86 + 0.14 * absf(sin(a))
					var h := pow(cos(t * PI / 2.0), 1.25) * ridge if i else 0.95
					var rough := 0.05 * sin(t * 1.0) * (1.0 if i > 0 and i < int(q[2]) else 0.0)
					ring.append(Vector3(cos(a) * half.x * t * w + dice.randf_range(-rough, rough) * half.x, h * half.y - 0.03 * t + dice.randf_range(-rough, rough) * half.y, sin(a) * half.z * t * w + dice.randf_range(-rough, rough) * half.z))
				rings.append(ring)
			_land(s, rings, EARTH, dice)
		s.level = FineSolid.NEAR
		# Clods that rolled down, and stones.
		for i in 34:
			var a := dice.randf() * TAU
			var t := dice.randf_range(0.35, 1.10)
			var r := dice.randf_range(0.018, 0.050) * minf(half.x, 1.0)
			_clod(s, Vector3(cos(a) * half.x * t, pow(cos(minf(t, 1.0) * PI / 2.0), 1.25) * half.y * (0.86 + 0.14 * absf(sin(a))) + r * 0.2, sin(a) * half.z * t), r, dice, "#7b746a:0.95:0.0:0.6" if i % 5 == 0 else EARTH[i % 4])
		s.level = FineSolid.ALL)


## A hole that a bucket made: the earth it pushed up all round, dark in the middle.
static func pit() -> ArrayMesh:
	return GearCloseup._of("pit", func(s: FineSolid) -> void:
		var dice := RandomNumberGenerator.new()
		dice.seed = 11
		# Out from the middle: how far, how high.
		var line := [[0.0, 0.112], [0.50, 0.113], [0.66, 0.122], [0.74, 0.190], [0.86, 0.225], [0.98, 0.150], [1.10, 0.060], [1.24, -0.03]]
		var deep: Array[String] = ["#0e0a07:0.98:0.0:0.3", "#160f0a:0.98:0.0:0.4", "#2a1d13:0.98:0.0:0.5"]
		for q: Array in [[FineSolid.NEAR, 34], [FineSolid.FAR, 14]]:
			s.level = q[0]
			var rings := []
			for i in line.size():
				var ring := []
				for k in int(q[1]):
					var a := TAU * k / int(q[1])
					# More of a rectangle than an egg.
					var c := Vector2(cos(a), sin(a))
					c /= pow(pow(absf(c.x), 3.0) + pow(absf(c.y), 3.0), 1.0 / 3.0)
					var wild := 0.028 if i > 1 and i < 7 else 0.0
					ring.append(Vector3(c.x * 0.94 * float(line[i][0]) + dice.randf_range(-wild, wild), float(line[i][1]) + dice.randf_range(-wild, wild) * 0.9, c.y * 0.64 * float(line[i][0]) + dice.randf_range(-wild, wild)))
				rings.append(ring)
			_land(s, rings, EARTH, dice, func(i: int, _k: int) -> String: return deep[i] if i < 3 else EARTH[dice.randi() % 4])
		s.level = FineSolid.NEAR
		for i in 26:
			var a := dice.randf() * TAU
			var r := dice.randf_range(0.014, 0.042)
			var t := dice.randf_range(0.95, 1.38)
			_clod(s, Vector3(cos(a) * 1.0 * t, r * 0.3 + maxf(0.0, 1.15 - t) * 0.4, sin(a) * 0.70 * t), r, dice, EARTH[i % 4])
		s.level = FineSolid.ALL
		s.at = Transform3D(Basis.IDENTITY, Vector3(1.62, 0.0, 0.0))
		for q: Array in [[FineSolid.NEAR, 22, 6], [FineSolid.FAR, 9, 2]]:
			s.level = q[0]
			var rings := []
			for i in int(q[2]) + 1:
				var t := float(i) / int(q[2])
				var ring := []
				for k in int(q[1]):
					var a := TAU * k / int(q[1])
					var wild := 0.022 if i > 0 and i < int(q[2]) else 0.0
					ring.append(Vector3(cos(a) * 0.60 * t + dice.randf_range(-wild, wild), pow(cos(t * PI / 2.0), 1.25) * 0.40 - 0.03 * t + dice.randf_range(-wild, wild), sin(a) * 0.80 * t + dice.randf_range(-wild, wild)))
				rings.append(ring)
			_land(s, rings, EARTH, dice)
		s.level = FineSolid.ALL
		s.at = Transform3D.IDENTITY)


## New asphalt over a hole that was filled: cut square, tamped by hand, and sealed with tar along the cut.
static func patch() -> ArrayMesh:
	return GearCloseup._of("patch", func(s: FineSolid) -> void:
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		var half := Vector2(0.86, 1.16)
		s.level = FineSolid.FAR
		s.span(Vector3(-half.x, -0.03, -half.y), Vector3(half.x, 0.015, half.y), "#1a1a1b:0.96:0.0:0.4", 0.0)
		s.level = FineSolid.NEAR
		var shades: Array[String] = ["#1b1b1c:0.97:0.0:0.3", "#202021:0.97:0.0:0.3", "#171718:0.97:0.0:0.3", "#1d1d1d:0.97:0.0:0.4"]
		const NX := 14
		const NZ := 18
		var high := {}
		for i in NX + 1:
			for j in NZ + 1:
				var edge: bool = i in [0, NX] or j in [0, NZ]
				high[Vector2i(i, j)] = Vector3(lerpf(-half.x, half.x, float(i) / NX), 0.004 if edge else 0.013 + dice.randf_range(-0.003, 0.004), lerpf(-half.y, half.y, float(j) / NZ))
		var lean := func(i: int, j: int) -> Vector3:
			var a: Vector3 = high[Vector2i(mini(i + 1, NX), j)] - high[Vector2i(maxi(i - 1, 0), j)]
			var b: Vector3 = high[Vector2i(i, mini(j + 1, NZ))] - high[Vector2i(i, maxi(j - 1, 0))]
			return b.cross(a).normalized()
		for i in NX:
			for j in NZ:
				s.use(shades[dice.randi() % 4])
				s.quad4([high[Vector2i(i, j)], high[Vector2i(i + 1, j)], high[Vector2i(i + 1, j + 1)], high[Vector2i(i, j + 1)]], [lean.call(i, j), lean.call(i + 1, j), lean.call(i + 1, j + 1), lean.call(i, j + 1)])
		# The band of tar, poured by hand and so never quite straight.
		s.use("#070708:0.30:0.0:0.2")
		for side in 4:
			var long := half.y if side % 2 else half.x
			var out := half.x if side % 2 else half.y
			var turn := Basis(Vector3.UP, side * PI / 2.0)
			var was := Vector2(0.035, 0.035)
			for i in 14:
				var a := lerpf(-long - 0.03, long + 0.03, i / 14.0)
				var b := lerpf(-long - 0.03, long + 0.03, (i + 1) / 14.0)
				var now := Vector2(dice.randf_range(0.022, 0.050), dice.randf_range(0.022, 0.050))
				var p: Array = [Vector3(a, 0.0165, out - was.x), Vector3(b, 0.0165, out - now.x), Vector3(b, 0.0165, out + now.y), Vector3(a, 0.0165, out + was.y)]
				s.quad(turn * p[0], turn * p[1], turn * p[2], turn * p[3], Vector3.UP)
				was = now
		for i in 22:
			var a := dice.randf() * TAU
			_clod(s, Vector3(cos(a) * half.x * dice.randf_range(1.1, 1.4), 0.004, sin(a) * half.y * dice.randf_range(1.05, 1.3)), dice.randf_range(0.004, 0.010), dice, shades[i % 4])
		s.level = FineSolid.ALL)


## A small digger on rubber tracks, its boom toward the hole. `up`: the bucket is out of it.
static func digger(up: bool) -> ArrayMesh:
	return GearCloseup._of(["digger", up], func(s: FineSolid) -> void:
		var along := func(z: float, y: float, r: float, from: float, to: float) -> PackedVector2Array:
			var l := PackedVector2Array()
			for k in 9:
				l.append(Vector2(to + sin(PI * k / 8.0) * r, y + cos(PI * k / 8.0) * r) + Vector2(z, 0))
			for k in 9:
				l.append(Vector2(from - sin(PI * k / 8.0) * r, y - cos(PI * k / 8.0) * r) + Vector2(z, 0))
			return l
		for e: float in [-1.0, 1.0]:
			# A belt with cleats round an idler, a sprocket and three rollers.
			s.plate(along.call(0.0, 0.225, 0.215, 2.03, 3.37), e * 0.62 - 0.150, e * 0.62 + 0.150, "rubber")
			s.level = FineSolid.NEAR
			s.plate(along.call(0.0, 0.225, 0.150, 2.05, 3.35), e * 0.62 + e * 0.1505, e * 0.62 + e * 0.152, DARK)
			for q: Array in [[2.04, 0.145], [3.36, 0.150], [2.40, 0.07], [2.70, 0.07], [3.00, 0.07]]:
				s.turned(Vector3(e * 0.772, 0.225 if q[1] > 0.1 else 0.13, q[0]), Vector3(e, 0, 0), [Vector2(q[1], 0.0), Vector2(q[1], 0.012), Vector2(float(q[1]) * 0.75, 0.016), Vector2(float(q[1]) * 0.70, 0.006), Vector2(float(q[1]) * 0.35, 0.006), Vector2(float(q[1]) * 0.30, 0.026), Vector2(0.0, 0.028)], PAINT if q[1] > 0.1 else DARK, 16)
			for i in 11:
				for y: float in [0.004, 0.446]:
					s.box(Vector3(e * 0.62, y, 2.03 + i * 0.134), Vector3(0.150, 0.010, 0.022), "rubber", 0.0)
			for k in 5:
				for end: float in [-1.0, 1.0]:
					var a := PI * (k + 0.5) / 5.0
					s.box(Transform3D(Basis(Vector3.RIGHT, end * (a - PI / 2.0)), Vector3(e * 0.62, 0.225 + cos(a) * 0.220, (3.37 if end > 0.0 else 2.03) + end * sin(a) * 0.220)), Vector3(0.150, 0.022, 0.010), "rubber", 0.0)
			s.level = FineSolid.ALL
		s.box(Vector3(0, 0.36, 2.7), Vector3(0.47, 0.09, 0.42), DARK, 0.02)
		s.turned(Vector3(0, 0.44, 2.72), Vector3.UP, [Vector2(0.36, 0.0), Vector2(0.36, 0.06), Vector2(0.0, 0.06)], DARK, 20)
		# The blade behind the tracks.
		s.sheet([Vector2(3.80, 0.06), Vector2(3.77, 0.16), Vector2(3.77, 0.26), Vector2(3.81, 0.36)], -0.74, 0.74, 0.022, PAINT)
		for e: float in [-1.0, 1.0]:
			s.span(Vector3(e * 0.33 - 0.03, 0.17, 3.0), Vector3(e * 0.33 + 0.03, 0.25, 3.77), PAINT, 0.006)
		# The house: a floor, a rounded hood over the engine behind the seat, grilles, a light and its name.
		s.box(Vector3(0, 0.56, 2.90), Vector3(0.72, 0.055, 0.70), PAINT, 0.03)
		s.box(Vector3(0, 0.815, 3.30), Vector3(0.71, 0.235, 0.34), PAINT, 0.10)
		s.box(Vector3(0, 0.68, 2.40), Vector3(0.70, 0.09, 0.16), PAINT, 0.05)
		s.level = FineSolid.NEAR
		s.box(Vector3(0, 0.619, 2.72), Vector3(0.60, 0.006, 0.26), DARK, 0.0)
		for i in 8:
			s.box(Vector3(0, 0.72 + i * 0.026, 3.640), Vector3(0.40, 0.007, 0.004), DARK, 0.0)
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * 0.711, 0.74 + i * 0.022, 3.32), Vector3(0.003, 0.006, 0.17), DARK, 0.0)
		for e: float in [-1.0, 1.0]:
			s.at = Transform3D(Basis(Vector3.UP, -e * PI / 2.0), Vector3(e * 0.722, 0.56, 2.86))
			s.text(PAPER, "BURROW 18", 0.052, Vector3.ZERO, 0.6)
			s.at = Transform3D.IDENTITY
		s.tube([Vector3(0.50, 1.02, 3.44), Vector3(0.50, 1.20, 3.44), Vector3(0.50, 1.25, 3.50)], 0.024, DARK, 10)
		# The levers, on a stand at either hand.
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * 0.36, 0.86, 2.74), Vector3(0.055, 0.24, 0.10), DARK, 0.02)
			s.tube([Vector3(e * 0.36, 1.09, 2.68), Vector3(e * 0.35, 1.24, 2.64)], 0.009, STEEL, 7)
			s.turned(Vector3(e * 0.35, 1.23, 2.64), Vector3(0, 1, -0.2).normalized(), [Vector2(0.012, 0.0), Vector2(0.019, 0.02), Vector2(0.017, 0.07), Vector2(0.0, 0.085)], DARK, 10)
			s.tube([Vector3(e * 0.10, 0.62, 2.44), Vector3(e * 0.10, 0.95, 2.40), Vector3(e * 0.10, 1.02, 2.36)], 0.010, STEEL, 7)
		s.level = FineSolid.ALL
		s.box(Vector3(0, 0.90, 2.90), Vector3(0.24, 0.13, 0.22), DARK, 0.03)
		s.box(Vector3(0, 1.06, 2.88), Vector3(0.25, 0.055, 0.24), "seat", 0.045)
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0, 1.36, 3.12)), Vector3(0.24, 0.27, 0.055), "seat", 0.05)
		# Four posts and a roof.
		for e: float in [-1.0, 1.0]:
			s.tube([Vector3(e * 0.62, 0.62, 2.36), Vector3(e * 0.62, 2.12, 2.42), Vector3(e * 0.60, 2.25, 2.52), Vector3(e * 0.60, 2.26, 3.36), Vector3(e * 0.62, 2.14, 3.48), Vector3(e * 0.62, 0.95, 3.50)], 0.026, DARK, 8)
		s.box(Vector3(0, 2.300, 2.95), Vector3(0.70, 0.035, 0.64), PAINT, 0.033)
		s.box(Vector3(0.42, 2.20, 2.38), Vector3(0.055, 0.035, 0.03), DARK, 0.01)
		s.box(Vector3(0.42, 2.20, 2.348), Vector3(0.045, 0.026, 0.002), "lens", 0.0)
		# Boom, stick, link and bucket, each lying in its own line in (z, y).
		var lift := 0.85 if up else 0.0
		var a := Vector2(2.15, 0.85)
		var b := Vector2(1.35, 2.25 + lift * 0.4)
		var c := Vector2(0.55, 2.05 + lift)
		var d := Vector2(0.22, 0.72 + lift)
		var bar := func(line: Array, thick: Array, half: float, what: String) -> void:
			var l := PackedVector2Array()
			var r := PackedVector2Array()
			for i in line.size():
				var w := ((line[mini(i + 1, line.size() - 1)] as Vector2) - (line[maxi(i - 1, 0)] as Vector2)).normalized()
				l.append(line[i] + Vector2(-w.y, w.x) * thick[i])
				r.append(line[i] - Vector2(-w.y, w.x) * thick[i])
			r.reverse()
			l.append_array(r)
			s.plate(l, -half, half, what)
		s.box(Vector3(0, 0.74, 2.22), Vector3(0.16, 0.20, 0.12), DARK, 0.03)
		bar.call([a, a.lerp(b, 0.5) + Vector2(-0.10, 0.06), b, b.lerp(c, 0.5) + Vector2(0.0, 0.03), c], [0.09, 0.14, 0.15, 0.11, 0.07], 0.075, PAINT)
		var way := (d - c).normalized()
		bar.call([c - way * 0.24, c, c.lerp(d, 0.5), d], [0.05, 0.10, 0.08, 0.05], 0.060, PAINT)
		var at3 := func(p: Vector2, x := 0.0) -> Vector3: return Vector3(x, p.y, p.x)
		for q: Array in [[a, 0.13], [c, 0.12], [d, 0.17]]:
			s.rod(at3.call(q[0], -float(q[1])), at3.call(q[0], q[1]), 0.034, STEEL, 12)
		# The cylinders that move them: a black barrel and a bright rod out of it.
		for q: Array in [[a + Vector2(-0.10, -0.16), a.lerp(b, 0.62) + Vector2(-0.10, -0.12), 0.042], [b + Vector2(0.02, 0.16), c - way * 0.22, 0.038], [c - way * 0.10 + Vector2(-0.13, 0.0), d - way * 0.26 + Vector2(-0.12, 0.0), 0.034]]:
			var m: Vector2 = (q[0] as Vector2).lerp(q[1], 0.62)
			s.rod(at3.call(q[0]), at3.call(m), q[2], DARK, 12)
			s.rod(at3.call(m), at3.call(q[1]), float(q[2]) * 0.55, "rod", 10)
			for p: Vector2 in [q[0], q[1]]:
				s.rod(at3.call(p, -0.055), at3.call(p, 0.055), 0.022, STEEL, 8)
		s.level = FineSolid.NEAR
		for x: float in [-0.022, 0.022]:
			s.tube([at3.call(a + Vector2(0.05, 0.10), x), at3.call(a.lerp(b, 0.5) + Vector2(0.02, 0.21), x), at3.call(b + Vector2(0.06, 0.18), x), at3.call(b.lerp(c, 0.55) + Vector2(0, 0.20), x), at3.call(c + Vector2(0.03, 0.18), x)], 0.011, "hose", 6)
		s.level = FineSolid.ALL
		for x: float in [-0.075, 0.075]:
			s.rod(at3.call(d - way * 0.26 + Vector2(-0.12, 0.0), x), at3.call(d + Vector2(-0.13, -0.06), x), 0.016, STEEL, 8)
		# The bucket: a curled sheet between two cheeks, with teeth and earth that stuck to it.
		var curl: Array = [d + Vector2(-0.18, -0.02), d + Vector2(0.03, -0.01), d + Vector2(0.13, -0.12), d + Vector2(0.14, -0.27), d + Vector2(0.06, -0.40), d + Vector2(-0.10, -0.45), d + Vector2(-0.26, -0.46)]
		s.sheet(curl, -0.24, 0.24, 0.018, DARK)
		var cheek := PackedVector2Array(curl)
		cheek.append(d + Vector2(-0.24, -0.24))
		for x: float in [-0.245, 0.235]:
			s.plate(cheek, x, x + 0.010, DARK)
		s.level = FineSolid.NEAR
		for i in 5:
			var x := -0.20 + i * 0.10
			s.sheet([d + Vector2(-0.22, -0.46), d + Vector2(-0.29, -0.465), d + Vector2(-0.35, -0.475)], x - 0.022, x + 0.022, 0.026, STEEL)
		var dice := RandomNumberGenerator.new()
		dice.seed = 4
		for i in 14:
			_clod(s, Vector3(dice.randf_range(-0.2, 0.2), d.y - 0.42 + dice.randf_range(0.0, 0.05), d.x + dice.randf_range(-0.15, 0.04)), dice.randf_range(0.02, 0.05), dice, EARTH[i % 4])
		s.level = FineSolid.ALL)


## The room under a grate: walls that still show the boards they were poured in, a ladder up to the light, the transformer, the
## protector bolted to its end, cables on racks, a sump and its pump. Its size is what the job's walls to walk into have.
static func vault() -> ArrayMesh:
	return GearCloseup._of("vault", func(s: FineSolid) -> void:
		const WALL := "#7d7a72:0.94:0.0:1.0"
		const LINE := "#5e5b54:0.96:0.0:1.0"
		const WET := "#3b3934:0.55:0.0:0.9"
		const TANK := "#5c6468:0.50:0.1:1.0"
		const BOX := "#3c5a49:0.48:0.0:1.0"
		s.use("#5d5a53:0.90:0.0:1.0")
		s.quad(Vector3(-3, 0, -1.5), Vector3(3, 0, -1.5), Vector3(3, 0, 1.5), Vector3(-3, 0, 1.5), Vector3.UP)
		s.use(WALL)
		s.quad(Vector3(-3, 3, -1.5), Vector3(3, 3, -1.5), Vector3(3, 3, 1.5), Vector3(-3, 3, 1.5), Vector3.DOWN)
		for e: float in [-1.0, 1.0]:
			for i in 3:
				var y := float(i)
				s.use(WALL if i else "#6b675e:0.92:0.0:1.0")
				s.quad(Vector3(-3, y, e * 1.5), Vector3(3, y, e * 1.5), Vector3(3, y + 1, e * 1.5), Vector3(-3, y + 1, e * 1.5), Vector3(0, 0, -e))
				s.quad(Vector3(e * 3, y, -1.5), Vector3(e * 3, y, 1.5), Vector3(e * 3, y + 1, 1.5), Vector3(e * 3, y + 1, -1.5), Vector3(-e, 0, 0))
			for y: float in [1.0, 2.0]:
				s.box(Vector3(0, y, e * 1.498), Vector3(3.0, 0.006, 0.004), LINE, 0.0)
				s.box(Vector3(e * 2.998, y, 0), Vector3(0.004, 0.006, 1.5), LINE, 0.0)
			for x: float in [-1.8, -0.6, 0.6, 1.8]:
				s.box(Vector3(x, 1.5, e * 1.498), Vector3(0.005, 1.5, 0.004), LINE, 0.0)
				for y: float in [0.5, 1.5, 2.5]:
					s.turned(Vector3(x + 0.6, y, e * 1.499), Vector3(0, 0, -e), [Vector2(0.018, 0.0), Vector2(0.0, 0.001)], LINE, 8)
			# Where water comes down it, from the joint of the roof.
			for q: Array in [[-1.1, 0.10, 1.5], [0.9, 0.07, 2.1], [2.5, 0.13, 1.2]]:
				s.box(Vector3(float(q[0]) * e, 3.0 - float(q[2]) / 2.0, e * 1.499), Vector3(q[1], float(q[2]) / 2.0, 0.0008), "#67635a:0.70:0.0:1.0", 0.0)
		# The sump under its grate, a pump, and the wet round it.
		s.turned(Vector3(2.35, 0.0, -1.0), Vector3.UP, [Vector2(0.62, 0.001), Vector2(0.0, 0.002)], WET, 20)
		s.turned(Vector3(1.0, 0.0, -0.75), Vector3.UP, [Vector2(0.45, 0.001), Vector2(0.0, 0.002)], WET, 16)
		s.box(Vector3(2.45, 0.004, -1.05), Vector3(0.26, 0.004, 0.26), "#080808:0.9:0.0:0.2", 0.0)
		for i in 9:
			s.box(Vector3(2.23 + i * 0.055, 0.012, -1.05), Vector3(0.006, 0.010, 0.26), STEEL, 0.0)
		s.turned(Vector3(2.45, 0.02, -1.05), Vector3.UP, [Vector2(0.10, 0.0), Vector2(0.10, 0.20), Vector2(0.07, 0.24), Vector2(0.0, 0.25)], DARK, 16)
		s.tube([Vector3(2.45, 0.25, -1.05), Vector3(2.45, 0.34, -1.10), Vector3(2.50, 0.42, -1.42), Vector3(2.50, 0.60, -1.46), Vector3(2.50, 2.98, -1.46)], 0.025, "#a7a9a6:0.6:0.0:0.8", 9)
		# The transformer: a tank between fins on rails, its gauges, its plate, and the bushings at the top.
		s.box(Vector3(1.5, 1.00, 0.85), Vector3(1.06, 0.70, 0.40), TANK, 0.03)
		s.box(Vector3(1.5, 1.715, 0.85), Vector3(1.10, 0.022, 0.44), TANK, 0.008)
		for x: float in [0.75, 2.25]:
			s.box(Vector3(x, 0.15, 0.85), Vector3(0.07, 0.15, 0.46), DARK, 0.01)
		for i in 15:
			s.box(Vector3(1.02 + i * 0.105, 1.0, 0.375), Vector3(0.007, 0.56, 0.085), TANK, 0.004)
		for y: float in [0.50, 1.50]:
			s.rod(Vector3(0.98, y, 0.36), Vector3(2.53, y, 0.36), 0.030, TANK, 10)
		s.at = Transform3D(Basis.IDENTITY, Vector3(0.72, 1.30, 0.447))
		GearCloseup.face(s, Vector3(0, 0.12, 0), 0.062, ["0", "100", "200", "300"], "°F", 0.5, 0.8)
		s.label(Vector3(0, -0.14, 0), Vector2(0.10, 0.085), STEEL, [["NETWORK TRANSFORMER", 0.012, 0.055, INK], ["500 KVA   3 PHASE", 0.012, 0.030, INK], ["12470 V - 216/125 V", 0.012, 0.006, INK], ["OIL 240 GAL", 0.012, -0.018, INK], ["OSSERLY", 0.014, -0.052, INK]])
		s.at = Transform3D.IDENTITY
		for i in 3:
			s.turned(Vector3(1.0 + i * 0.5, 1.73, 0.85), Vector3.UP, [Vector2(0.075, 0.0), Vector2(0.075, 0.05), Vector2(0.05, 0.07), Vector2(0.05, 0.22), Vector2(0.03, 0.26), Vector2(0.0, 0.26)], DARK, 14)
			s.tube([Vector3(1.0 + i * 0.5, 1.95, 0.85), Vector3(1.0 + i * 0.5, 2.25, 0.87), Vector3(1.0 + i * 0.5 + 0.12, 2.42 + i * 0.09, 1.15), Vector3(1.4 + i * 0.5, 2.45 + i * 0.09, 1.38), Vector3(3.0, 2.45 + i * 0.09, 1.38)], 0.036, GearCloseup.JACKET, 9)
		# The protector: a heavy case with a bolted door, a window, a handle that says OPEN or CLOSED, and its relays below.
		var p := Vector3(-0.15, 1.15, 0.95)
		s.box(p, Vector3(0.48, 0.75, 0.385), BOX, 0.03)
		s.box(p + Vector3(0, 0, -0.392), Vector3(0.44, 0.71, 0.012), BOX, 0.010)
		for i in 7:
			for e: float in [-1.0, 1.0]:
				s.bolt(p + Vector3(e * 0.415, -0.66 + i * 0.22, -0.404), Vector3.FORWARD, 0.013)
				if i < 5:
					s.bolt(p + Vector3(-0.30 + i * 0.15, e * 0.685, -0.404), Vector3.FORWARD, 0.013)
		var f := p.z - 0.4045
		s.box(Vector3(-0.15, 1.42, f), Vector3(0.20, 0.14, 0.010), DARK, 0.02)
		s.box(Vector3(-0.15, 1.42, f - 0.0105), Vector3(0.175, 0.115, 0.0006), "#16201f:0.08:0.2:0.0", 0.0)
		for i in 3:
			s.box(Vector3(-0.25 + i * 0.10, 1.42, f - 0.0115), Vector3(0.028, 0.075, 0.0004), "#8d5a30:0.3:0.6:0.2", 0.0)
		s.label(Vector3(-0.15, 1.225, f - 0.001), Vector2(0.17, 0.032), INK, [["NETWORK PROTECTOR 412", 0.020, 0.0, PAPER]])
		s.warning(Vector3(0.12, 0.62, f - 0.001), Vector2(0.085, 0.085), "216 VOLTS")
		s.box(Vector3(-0.15, 0.95, f - 0.012), Vector3(0.21, 0.13, 0.014), DARK, 0.012)
		for i in 2:
			s.box(Vector3(-0.05 - i * 0.20, 0.97, f - 0.0275), Vector3(0.075, 0.075, 0.002), "#a4a8a5:0.45:0.2:0.4", 0.004)
			for k in 3:
				s.turned(Vector3(-0.01 - i * 0.20 - k * 0.04, 1.01, f - 0.030), Vector3.FORWARD, [Vector2(0.007, 0.0), Vector2(0.007, 0.003), Vector2(0.0, 0.005)], ["#1fae3f:0.2", "#c2200f:0.2", "#c79a12:0.2"][k], 10)
			s.text(INK, ["MASTER", "PHASING"][i], 0.014, Vector3(-0.05 - i * 0.20, 0.945, f - 0.0302), 0.13)
		s.turned(Vector3(-0.42, 0.62, f), Vector3.FORWARD, [Vector2(0.045, 0.0), Vector2(0.045, 0.02), Vector2(0.0, 0.022)], STEEL, 16)
		s.box(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-0.42, 0.62, f - 0.034) + Basis(Vector3.BACK, 0.5) * Vector3(0, 0.07, 0)), Vector3(0.014, 0.095, 0.010), "#b01714:0.45:0.0:0.6", 0.006)
		# Its bars out of the top, and the cables of the street on their racks.
		for i in 4:
			var x := -0.45 + i * 0.2
			s.box(Vector3(x, 1.98, 0.95), Vector3(0.030, 0.10, 0.007), GearCloseup.COPPER, 0.002)
			s.bolt(Vector3(x, 2.03, 0.943), Vector3.FORWARD, 0.012)
			s.tube([Vector3(x, 2.03, 0.96), Vector3(x, 2.40, 0.97), Vector3(x, 2.58, 1.10), Vector3(x, 2.62, 1.40), Vector3(x, 2.62, 1.50)], 0.026, GearCloseup.JACKET, 9)
		for x: float in [-2.4, -1.5]:
			s.box(Vector3(x, 1.45, 1.475), Vector3(0.028, 0.95, 0.022), STEEL, 0.004)
		for i in 3:
			var y := 1.2 + i * 0.5
			s.tube([Vector3(-3.0, y, 1.36), Vector3(-2.4, y + 0.005, 1.36), Vector3(-1.95, y - 0.035, 1.36), Vector3(-1.5, y + 0.005, 1.36), Vector3(-1.05, y + 0.02, 1.37), Vector3(-0.85, y + 0.10, 1.40), Vector3(-0.80, y + 0.30, 1.42), Vector3(-0.80, 2.98, 1.42)], 0.040, GearCloseup.JACKET, 10)
			for x: float in [-2.4, -1.5]:
				s.box(Vector3(x, y - 0.075, 1.38), Vector3(0.022, 0.012, 0.085), STEEL, 0.003)
				s.box(Vector3(x, y - 0.050, 1.365), Vector3(0.040, 0.016, 0.055), "#8b4a2c:0.25:0.0:0.4", 0.008)
			s.turned(Vector3(-1.72, y - 0.018, 1.36), Vector3.LEFT, [Vector2(0.042, 0.0), Vector2(0.060, 0.03), Vector2(0.062, 0.36), Vector2(0.042, 0.40)], DARK, 12)
			s.label(Vector3(-1.28, y + 0.012, 1.318), Vector2(0.045, 0.018), "#d9a312:0.5:0.0:0.5", [["FDR 4%d" % (i + 1), 0.015, 0.0, INK]])
		# The ladder, with its feet in the floor.
		for x: float in [-2.75, -2.35]:
			s.rod(Vector3(x, 0, -1.40), Vector3(x, 3.0, -1.40), 0.022, "#c0920f:0.55:0.1:1.0", 10)
			for y: float in [0.35, 1.5, 2.65]:
				s.box(Vector3(x, y, -1.45), Vector3(0.020, 0.030, 0.05), STEEL, 0.004)
		for i in 9:
			s.rod(Vector3(-2.75, 0.3 + i * 0.3, -1.40), Vector3(-2.35, 0.3 + i * 0.3, -1.40), 0.014, "#c0920f:0.55:0.1:1.0", 8)
		# Two lamps in cages, on their pipe, where the light comes from.
		s.rod(Vector3(-2.95, 2.95, -0.5), Vector3(2.95, 2.95, -0.5), 0.014, STEEL, 8)
		for x: float in [-1.6, 1.4]:
			s.turned(Vector3(x, 2.97, -0.5), Vector3.DOWN, [Vector2(0.07, 0.0), Vector2(0.07, 0.05), Vector2(0.05, 0.06), Vector2(0.05, 0.13), Vector2(0.03, 0.17), Vector2(0.0, 0.18)], "#f3e3bf:0.2:0.0:0.0", 14)
			for k in 4:
				var u := Vector3(cos(k * PI / 2.0), 0, sin(k * PI / 2.0))
				s.tube([Vector3(x, 2.92, -0.5) + u * 0.066, Vector3(x, 2.83, -0.5) + u * 0.066, Vector3(x, 2.77, -0.5) + u * 0.03, Vector3(x, 2.765, -0.5)], 0.004, STEEL, 5))
