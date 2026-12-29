class_name Coachwork
extends RefCounted
## Rounded shapes for the kits of Vehicles and Hardware: panels with eased edges, things turned on a lathe, and
## the skin of a big flat-sided vehicle, whose corners are round in plan and whose roof curves in from its walls.
## Every face is turned to look away from the middle of what it belongs to.


static func v3(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


## Four corners in order, seen from the side away from `inside`. One that has no size is left out.
static func face(kit: Dictionary, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inside: Vector3, g := -1) -> void:
	var n := (c - a).cross(b - d)
	if n.length_squared() < 1.0e-14:
		return
	if n.dot((a + b + c + d) / 4.0 - inside) > 0.0:
		Vehicles.quad(kit, key, a, b, c, d, g)
	else:
		Vehicles.quad(kit, key, d, c, b, a, g)


## Rings of as many points each, joined one to the next: `closed` when the last point of a ring meets its first.
static func skin(kit: Dictionary, key: String, rings: Array, closed := true, g := 1) -> void:
	for i in rings.size() - 1:
		var p: Array = rings[i]
		var q: Array = rings[i + 1]
		var mid := (_middle(p) + _middle(q)) / 2.0
		for k in p.size() if closed else p.size() - 1:
			var n := (k + 1) % p.size()
			face(kit, key, p[k], p[n], q[n], q[k], mid, g)


## Closes a ring of points with a flat end that looks away from `inside`.
static func lid(kit: Dictionary, key: String, ring: Array, inside: Vector3) -> void:
	var m := _middle(ring)
	var st := Vehicles._st(kit, key)
	for k in ring.size():
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % ring.size()]
		if (b - m).cross(a - m).dot(m - inside) < 0.0:
			var c := a
			a = b
			b = c
		for v: Vector3 in [m, a, b]:
			st.set_smooth_group(-1)
			st.set_color(Color.WHITE)
			st.add_vertex(v)


static func _middle(ring: Array) -> Vector3:
	var m := Vector3.ZERO
	for p: Vector3 in ring:
		m += p
	return m / ring.size()


## A box whose corners are round in plan (`r`) and whose upper and lower edges are eased (`e`). Small things, and
## edges eased by little, are cut straight across: `seg` below 3 cuts the corners so as well.
static func pillow(kit: Dictionary, key: String, lo: Vector3, hi: Vector3, r := 0.03, e := 0.012, seg := 3) -> void:
	r = minf(r, minf(hi.x - lo.x, hi.z - lo.z) * 0.49)
	e = minf(e, minf((hi.y - lo.y) * 0.49, r * 0.98))
	var rings := []
	var plain := seg < 3 or e < 0.02
	seg = 1 if seg < 3 else seg
	for q: Array in [[lo.y, e], [lo.y + e, 0.0], [hi.y - e, 0.0], [hi.y, e]] if plain else [[lo.y, e], [lo.y + e * 0.3, e * 0.3], [lo.y + e, 0.0], [hi.y - e, 0.0], [hi.y - e * 0.3, e * 0.3], [hi.y, e]]:
		var ring := []
		for c in 4:
			var at := v3(hi.x - r if c in [0, 3] else lo.x + r, q[0], hi.z - r if c < 2 else lo.z + r)
			for i in seg + 1:
				var a := (c + float(i) / seg) * PI / 2.0
				ring.append(at + v3(cos(a), 0, sin(a)) * (r - float(q[1])))
		rings.append(ring)
	skin(kit, key, rings)
	var mid := (lo + hi) / 2.0
	lid(kit, key, rings[0], mid)
	lid(kit, key, rings[-1], mid)


## A round thing about the line `way` from `at`: [radius, how far along] pairs. `flutes` presses that share of its
## radius into every other side, as the prisms of a lens or the ribs of a cap are. An end with a radius stays open.
static func lathe(kit: Dictionary, key: String, at: Vector3, way: Vector3, line: Array, sides := 16, flutes := 0.0) -> void:
	var y := way.normalized()
	var x := y.cross(Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.FORWARD).normalized()
	var z := x.cross(y)
	if key == "head" or key == "tail":
		kit[Vehicles.LENS] = [at, line.reduce(func(m: float, q: Array) -> float: return maxf(m, q[0]), 0.01)]
	for j in line.size() - 1:
		var a: Array = line[j]
		var b: Array = line[j + 1]
		# A step out or in along the way is a flat ring: it looks to the side its slope does.
		var slope := Vector2(float(b[1]) - float(a[1]), float(a[0]) - float(b[0]))
		for i in sides:
			var p := []
			for q: Array in [[i, a], [i + 1, a], [i + 1, b], [i, b]]:
				var t: float = TAU * q[0] / sides
				var s := 1.0 - (flutes if int(q[0]) % 2 else 0.0)
				p.append(at + y * float(q[1][1]) + (x * cos(t) + z * sin(t)) * float(q[1][0]) * s)
			var m := TAU * (i + 0.5) / sides
			var out := (x * cos(m) + z * sin(m)) * slope.x + y * slope.y
			face(kit, key, p[0], p[1], p[2], p[3], ((p[0] + p[1] + p[2] + p[3]) as Vector3) / 4.0 - out, 1 if flutes == 0.0 else -1)
	kit.erase(Vehicles.LENS)


## A tyre about the x axis with round shoulders and its sidewalls down to the rim. The kit has to know its hub.
static func tyre(kit: Dictionary, at: Vector3, r: float, w: float, sides := 20) -> void:
	var h := w / 2.0
	lathe(kit, "wheel:0", at, Vector3.RIGHT, [[r * 0.68, -h], [r * 0.93, -h], [r, -h * 0.72], [r, h * 0.72], [r * 0.93, h], [r * 0.68, h]], sides)


## A truck's wheel: a deep steel dish with hand holes and a ring of nuts. A `twin` has its mate behind it and its
## dish turned in, `sunk` metres; the one that steers has its hub standing out.
static func truck_wheel(kit: Dictionary, at: Vector3, r: float, w: float, twin := false, sunk := 0.13) -> void:
	var s := signf(at.x)
	var out := v3(s, 0, 0)
	Vehicles.hub(kit, at, r)
	tyre(kit, at, r, w)
	if twin:
		tyre(kit, at - out * (w + 0.05), r, w)
	var h := w / 2.0
	var deep := h - sunk if twin else h - 0.03
	lathe(kit, "wheel:1", at, out, [[r * 0.70, h - 0.012], [r * 0.66, h + 0.004], [r * 0.57, deep], [r * 0.30, deep + (0.0 if twin else 0.014)]], 18)
	lathe(kit, "wheel:2", at, out, [[r * 0.30, deep], [r * 0.28, deep + 0.014], [r * 0.17, deep + 0.014], [r * 0.14, deep + 0.092], [0.0, deep + 0.098]], 12)
	# Behind the holes it is dark.
	for i in 6:
		var a := TAU * i / 6.0
		lathe(kit, "wheel:5", at + v3(0, sin(a), cos(a)) * r * 0.45, out, [[r * 0.075, deep + 0.017], [0.0, deep + 0.017]], 7)
	for i in 8:
		var p := at + v3(0, sin(TAU * i / 8.0), cos(TAU * i / 8.0)) * r * 0.225 + out * (deep + 0.02)
		Vehicles.block(kit, "wheel:2", p - Vector3.ONE * 0.012, p + Vector3.ONE * 0.012)
	# The inner face, seen from under the truck.
	lathe(kit, "wheel:3", at - out * (w + 0.05 if twin else 0.0), -out, [[r * 0.70, h - 0.03], [0.0, h - 0.03]], 14)
	kit.erase(Vehicles.HUB)


## A tall mirror on two arms, and the small round one under it.
static func truck_mirror(kit: Dictionary, s: float, x: float, y: float, z: float) -> void:
	var out := x + 0.17
	for h: float in [y + 0.16, y - 0.18]:
		Hardware.tube(kit, "trim", [v3(s * (x - 0.06), h, z + 0.10), v3(s * out, h, z)], [0.011, 0.011], 6)
	pillow(kit, "trim", v3(s * out - 0.085, y - 0.20, z - 0.05), v3(s * out + 0.085, y + 0.20, z + 0.03), 0.03, 0.02)
	Vehicles.block(kit, "glass", v3(s * out - 0.068, y - 0.17, z + 0.028), v3(s * out + 0.068, y + 0.17, z + 0.034))
	lathe(kit, "trim", v3(s * out, y - 0.29, z - 0.02), v3(0, 0, 1), [[0.0, -0.03], [0.05, -0.012], [0.068, 0.018], [0.068, 0.026]], 14)
	lathe(kit, "glass", v3(s * out, y - 0.29, z), v3(0, 0, 1), [[0.062, 0.004], [0.04, 0.012], [0.0, 0.016]], 14)


## The skin of a bus or of a truck's square cab. `p`: w (half its width), z0 and z1, rf and rb (how round its front
## and rear corners are), levels [[height, how far in]], stops (places along its sides), fronts (places across its
## ends), axles and r (its wheels), rake [[height, how far back the front has gone]]. `what` is asked of the middle
## of each piece and the way it looks what it is made of.
static func hull(kit: Dictionary, p: Dictionary, what: Callable) -> void:
	var w: float = p.w
	var half := []                  # [x, z, normal x, normal z], from the middle of the front round to that of the back
	var rf: float = p.rf
	var rb: float = p.rb
	for x: float in p.fronts:
		half.append([x, p.z0, 0.0, -1.0])
	for i in range(1, 6):
		var a := PI / 2.0 * i / 6.0
		half.append([w - rf + sin(a) * rf, float(p.z0) + rf - cos(a) * rf, sin(a), -cos(a)])
	var arch: float = float(p.r) + 0.06
	var zs: Array[float] = [float(p.z0) + rf, float(p.z1) - rb]
	for z: float in p.stops:
		zs.append(z)
	for a: float in p.axles:
		for k in 9:
			zs.append(a + arch * cos(PI * k / 8.0))
	zs.sort()
	for i in zs.size():
		if zs[i] >= float(p.z0) + rf and zs[i] <= float(p.z1) - rb and (i == 0 or zs[i] - zs[i - 1] > 0.004):
			half.append([w, zs[i], 1.0, 0.0])
	for i in range(1, 6):
		var a := PI / 2.0 * i / 6.0
		half.append([w - rb + cos(a) * rb, float(p.z1) - rb + sin(a) * rb, cos(a), sin(a)])
	var ends: Array = p.fronts.duplicate()
	ends.reverse()
	for x: float in ends:
		half.append([x, p.z1, 0.0, 1.0])
	var rake: Array = p.rake
	var rings := []
	for l: Array in p.levels:
		var ring := []
		for q: Array in half:
			var y: float = l[0]
			if q[2] == 1.0:
				for a: float in p.axles:
					var d := absf(float(q[1]) - a)
					if d < arch:
						y = maxf(y, float(p.r) + sqrt(arch * arch - d * d))
			var z: float = float(q[1]) - float(q[3]) * float(l[1])
			var gone := Vehicles._along(rake, l[0])
			if q[2] == 1.0:
				# The side gives way to the corner that has come back.
				z = maxf(z, float(p.z0) + rf + gone)
			elif float(q[3]) < 0.0:
				z += gone
			ring.append(v3(float(q[0]) - float(q[2]) * float(l[1]), y, z))
		rings.append(ring)
	for i in rings.size() - 1:
		for k in half.size() - 1:
			var c := [rings[i][k], rings[i][k + 1], rings[i + 1][k + 1], rings[i + 1][k]]
			var mid: Vector3 = (c[0] + c[1] + c[2] + c[3]) / 4.0
			# Asked by level, not by height: over a wheel the lower ones are pushed up.
			var level: float = (float(p.levels[i][0]) + float(p.levels[i + 1][0])) / 2.0
			var n := v3(float(half[k][2]) + float(half[k + 1][2]), 0, float(half[k][3]) + float(half[k + 1][3])).normalized()
			for s: float in [1.0, -1.0]:
				var key: String = what.call(v3(mid.x * s, level, mid.z), v3(n.x * s, 0, n.z))
				var m := v3(s, 1, 1)
				face(kit, key, c[0] * m, c[1] * m, c[2] * m, c[3] * m, (mid - n - v3(0, 0.3, 0)) * m, 1)
	# The roof, from one side to the other.
	var top: Array = rings[-1]
	for k in half.size() - 1:
		var a: Vector3 = top[k]
		var b: Vector3 = top[k + 1]
		if absf(a.z - b.z) > 0.0005:
			face(kit, "paint", a, b, v3(-b.x, b.y, b.z), v3(-a.x, a.y, a.z), (a + b) / 2.0 * v3(0, 1, 1) - Vector3.UP, 1)


## The lip round a wheel's opening.
static func _flare(kit: Dictionary, x: float, y: float, z: float, r: float) -> void:
	var pts := []
	var rs := []
	for i in 13:
		var a := deg_to_rad(2.0 + 176.0 * i / 12.0)
		pts.append(v3(x, y + sin(a) * r, z + cos(a) * r))
		rs.append(0.022)
	Hardware.tube(kit, "trim", pts, rs, 6)


## A city bus: low floor, two doors on the curb side, big glass, its number over the windscreen.
static func bus(kit: Dictionary) -> void:
	var l: float = Vehicles.LENGTH.bus / 2.0
	var ax := [-l + 2.5, l - 3.0]
	var doors := [[-l + 0.52, -l + 1.66], [0.42, 1.62]]
	var posts: Array[float] = []
	for i in 7:
		posts.append(-l + 1.86 + i * 1.42)
	var stops: Array[float] = [-l + 0.44, l - 0.42]
	for q: float in posts:
		stops.append_array([q - 0.035, q + 0.035])
	for d: Array in doors:
		var m: float = (d[0] + d[1]) / 2.0
		stops.append_array([d[0], d[0] + 0.05, m - 0.03, m + 0.03, d[1] - 0.05, d[1]])
	var own: Array = Maps.livery("bus", [])
	var band: String = "col:" + str(own[1]).trim_prefix("#") if own else "stripe"
	var what := func(at: Vector3, n: Vector3) -> String:
		if at.y < 0.40:
			return "trim"
		if n.z < -0.3:
			return "glass" if (at.y > 1.06 and at.y < 2.42) or (at.y > 2.50 and at.y < 2.74 and absf(at.x) < 0.90) else "paint"
		if n.z > 0.3:
			return "glass" if at.y > 1.40 and at.y < 2.42 and absf(at.x) < 0.95 else (band if at.y > 0.97 and at.y < 1.06 else "paint")
		if at.x > 0.0 and at.y < 2.42:
			for d: Array in doors:
				if at.z > d[0] and at.z < d[1]:
					var m: float = (d[0] + d[1]) / 2.0
					return "trim" if at.z < d[0] + 0.05 or at.z > d[1] - 0.05 or absf(at.z - m) < 0.03 else "glass"
		if at.y > 1.16 and at.y < 2.42 and at.z > -l + 0.44 and at.z < l - 0.42:
			for q: float in posts:
				if absf(at.z - q) < 0.035:
					return "trim"
			return "glass"
		return band if at.y > 0.97 and at.y < 1.06 else "paint"
	kit[Vehicles.ROOM] = Vector4(-l + 1.75, l - 1.1, 1.62, 1.18)
	hull(kit, {"w": 1.27, "z0": -l, "z1": l, "rf": 0.22, "rb": 0.15, "axles": ax, "r": 0.48, "stops": stops, "fronts": [0.0, 0.90, 0.95, 1.05],
		"rake": [[0.30, 0.0], [1.0, 0.0], [2.42, 0.13], [3.02, 0.20]],
		"levels": [[0.30, 0.03], [0.40, 0.0], [0.70, 0.0], [0.97, 0.0], [1.06, 0.0], [1.16, 0.004], [1.40, 0.008], [2.42, 0.035], [2.50, 0.038], [2.74, 0.05], [2.88, 0.10], [2.97, 0.22], [3.02, 0.45]]}, what)
	kit.erase(Vehicles.ROOM)
	Vehicles.block(kit, "trim", v3(-1.0, 0.26, -l + 0.3), v3(1.0, 1.0, l - 0.3))
	for z: float in ax:
		for s: float in [-1.0, 1.0]:
			truck_wheel(kit, v3(s * 1.10, 0.48, z), 0.48, 0.28, z > 0.0)
	# The front: bumper, lamps, the wipers and the lights over the glass.
	pillow(kit, "trim", v3(-1.16, 0.30, -l - 0.03), v3(1.16, 0.56, -l + 0.20), 0.10, 0.03)
	Vehicles.block(kit, "white", v3(-0.152, 0.36, -l - 0.036), v3(0.152, 0.512, -l - 0.028))
	for s: float in [-1.0, 1.0]:
		for q: Array in [[0.74, "head"], [0.95, "head"], [0.56, "amber"]]:
			var at := v3(s * float(q[0]), 0.77, -l)
			lathe(kit, "trim", at, v3(0, 0, -1), [[0.092, 0.0], [0.092, 0.012], [0.082, 0.014]], 16)
			lathe(kit, q[1], at, v3(0, 0, -1), [[0.082, 0.010], [0.05, 0.020], [0.0, 0.023]], 16)
		Hardware.tube(kit, "trim", [v3(s * 0.22, 1.02, -l - 0.012), v3(s * 0.30, 1.30, -l + 0.005), v3(s * 0.62, 1.86, -l + 0.075)], [0.012, 0.010, 0.008], 6)
		Hardware.tube(kit, "trim", [v3(s * 0.60, 1.42, -l + 0.018), v3(s * 0.64, 2.24, -l + 0.125)], [0.010, 0.010], 6)
		# The mirrors hang from arms over the corners.
		Hardware.tube(kit, "trim", [v3(s * 1.16, 2.60, -l + 0.26), v3(s * 1.36, 2.56, -l + 0.12), v3(s * 1.42, 2.34, -l + 0.10)], [0.016, 0.016, 0.014], 8)
		pillow(kit, "trim", v3(s * 1.42 - 0.10, 1.92, -l + 0.05), v3(s * 1.42 + 0.10, 2.34, -l + 0.15), 0.04, 0.03)
		Vehicles.block(kit, "glass", v3(s * 1.42 - 0.08, 1.96, -l + 0.148), v3(s * 1.42 + 0.08, 2.30, -l + 0.154))
		# Lamps along the skirt, and those at the back.
		for z: float in [-l + 1.9, 0.0, l - 1.6]:
			pillow(kit, "amber", v3(s * 1.268 - 0.012, 0.80, z - 0.05), v3(s * 1.268 + 0.012, 0.84, z + 0.05), 0.01, 0.006, 2)
		for q: Array in [[1.28, "tail"], [1.12, "amber"], [0.86, "tail"], [0.72, "white"]]:
			var at := v3(s * 1.0, q[0], l)
			lathe(kit, "trim", at, v3(0, 0, 1), [[0.075, 0.0], [0.075, 0.010], [0.066, 0.012]], 14)
			lathe(kit, q[1], at, v3(0, 0, 1), [[0.066, 0.008], [0.04, 0.017], [0.0, 0.020]], 14)
		pillow(kit, "tail", v3(s * 0.98 - 0.10, 2.60, l - 0.06), v3(s * 0.98 + 0.10, 2.66, l - 0.028), 0.01, 0.008, 2)
	for i in 5:
		pillow(kit, "amber", v3(-0.60 + i * 0.30 - 0.04, 2.90, -l + 0.28), v3(-0.60 + i * 0.30 + 0.04, 2.95, -l + 0.36), 0.015, 0.008, 2)
	# The engine breathes through its door.
	Vehicles.block(kit, "trim", v3(-0.72, 0.62, l - 0.01), v3(0.72, 0.94, l + 0.006))
	for i in 6:
		Vehicles.block(kit, "steel", v3(-0.70, 0.645 + i * 0.05, l), v3(0.70, 0.662 + i * 0.05, l + 0.012), 0.0, 0.006)
	Vehicles.block(kit, "white", v3(-0.152, 1.14, l), v3(0.152, 1.292, l + 0.010))
	pillow(kit, "trim", v3(-1.18, 0.30, l - 0.18), v3(1.18, 0.54, l + 0.03), 0.08, 0.03)
	# On the roof: the air conditioner, and two hatches.
	pillow(kit, "paint", v3(-0.78, 2.98, l - 3.9), v3(0.78, 3.17, l - 1.9), 0.16, 0.05)
	for i in 2:
		lathe(kit, "trim", v3(0, 3.165, l - 3.35 + i * 0.9), Vector3.UP, [[0.30, 0.0], [0.30, 0.02], [0.25, 0.024], [0.0, 0.012]], 18)
	for z: float in [-2.6, 0.2]:
		pillow(kit, "white", v3(-0.32, 3.0, z - 0.32), v3(0.32, 3.065, z + 0.32), 0.06, 0.02)


## A box truck: a square cab that tips over its engine, and a plain white box with a door that rolls up.
static func box_truck(kit: Dictionary) -> void:
	var l: float = Vehicles.LENGTH.truck / 2.0
	var ax := [-l + 1.15, l - 1.9]
	var back := -l + 2.08
	var what := func(at: Vector3, n: Vector3) -> String:
		if at.y < 0.62:
			return "trim"
		if n.z < -0.3:
			return "glass" if at.y > 1.36 and at.y < 2.14 else ("trim" if at.y > 0.98 and at.y < 1.20 and absf(at.x) < 0.66 else "paint")
		if absf(n.x) > 0.7 and at.y > 1.42 and at.y < 2.14 and at.z > -l + 0.40 and at.z < back - 0.42:
			return "trim" if absf(at.z + l - 0.62) < 0.02 else "glass"
		return "paint"
	kit[Vehicles.ROOM] = Vector4(-l + 1.62, -l, 1.86, 0.94)
	hull(kit, {"w": 1.05, "z0": -l, "z1": back, "rf": 0.20, "rb": 0.06, "axles": [ax[0]], "r": 0.46, "fronts": [0.0, 0.66, 0.85],
		"stops": [-l + 0.40, -l + 0.60, -l + 0.64, back - 0.42],
		"rake": [[0.50, 0.0], [1.20, 0.02], [2.14, 0.24], [2.40, 0.38]],
		"levels": [[0.52, 0.02], [0.62, 0.0], [0.98, 0.0], [1.20, 0.0], [1.36, 0.006], [1.42, 0.010], [2.14, 0.085], [2.24, 0.11], [2.33, 0.17], [2.38, 0.30]]}, what)
	kit.erase(Vehicles.ROOM)
	for s: float in [-1.0, 1.0]:
		# The door: its gaps and its handle.
		for z: float in [-l + 0.36, back - 0.36]:
			face(kit, "trim", v3(s * 1.052, 1.06 if z < -l + 1.0 else 0.66, z), v3(s * 1.052, 1.06 if z < -l + 1.0 else 0.66, z + 0.010), v3(s * 1.046, 1.42, z + 0.010), v3(s * 1.046, 1.42, z), v3(0, 1.2, z))
		pillow(kit, "trim", v3(s * 1.055 - 0.014, 1.27, back - 0.58), v3(s * 1.055 + 0.014, 1.31, back - 0.42), 0.01, 0.008, 2)
		truck_mirror(kit, s, 1.03, 1.74, -l + 0.42)
		# Lamps in the bumper, the turn signals beside the grille.
		lathe(kit, "trim", v3(s * 0.78, 0.80, -l + 0.006), v3(0, 0, -1), [[0.115, 0.0], [0.115, 0.018], [0.10, 0.020]], 18)
		lathe(kit, "head", v3(s * 0.78, 0.80, -l + 0.006), v3(0, 0, -1), [[0.10, 0.014], [0.06, 0.026], [0.0, 0.030]], 18)
		pillow(kit, "amber", v3(s * 0.86 - 0.07, 1.02, -l - 0.012), v3(s * 0.86 + 0.07, 1.09, -l + 0.12), 0.02, 0.012)
		Hardware.tube(kit, "trim", [v3(s * 0.12, 1.36, -l + 0.02), v3(s * 0.60, 1.46, -l + 0.055)], [0.011, 0.008], 6)
		# Under the box: the tank and the battery, the guards behind the wheels.
		pillow(kit, "steel" if s < 0.0 else "trim", v3(s * 0.90 - 0.20, 0.46, -0.95), v3(s * 0.90 + 0.20, 0.86, 0.05), 0.12, 0.05)
		Vehicles.block(kit, "trim", v3(s * 0.96 - 0.17, 0.26, ax[1] + 0.60), v3(s * 0.96 + 0.17, 0.98, ax[1] + 0.615))
	for i in 4:
		Vehicles.block(kit, "steel", v3(-0.62, 1.005 + i * 0.05, -l - 0.010), v3(0.62, 1.020 + i * 0.05, -l + 0.03))
	pillow(kit, "steel", v3(-1.04, 0.46, -l - 0.03), v3(1.04, 0.66, -l + 0.16), 0.09, 0.03)
	Vehicles.block(kit, "white", v3(-0.152, 0.49, -l - 0.038), v3(0.152, 0.64, -l - 0.028))
	for i in 5:
		pillow(kit, "amber", v3(-0.56 + i * 0.28 - 0.045, 2.33, -l + 0.50), v3(-0.56 + i * 0.28 + 0.045, 2.41, -l + 0.60), 0.015, 0.01, 2)
	# The frame.
	for s: float in [-1.0, 1.0]:
		Vehicles.block(kit, "trim", v3(s * 0.42 - 0.05, 0.62, -l + 0.5), v3(s * 0.42 + 0.05, 0.90, l - 0.06))
	Vehicles.block(kit, "trim", v3(-0.42, 0.52, -l + 0.4), v3(0.42, 0.86, -l + 2.0))
	Hardware.tube(kit, "trim", [v3(-0.9, 0.46, ax[1]), v3(0.9, 0.46, ax[1])], [0.075, 0.075], 10)
	# The box: panels between bright rails, with a deck under it.
	var z0 := -l + 2.25
	Vehicles.block(kit, "white", v3(-1.20, 1.06, z0 + 0.02), v3(1.20, 3.31, l - 0.02))
	Vehicles.block(kit, "steel", v3(-1.19, 0.94, z0 + 0.04), v3(1.19, 1.06, l - 0.02))
	for s: float in [-1.0, 1.0]:
		for y: float in [1.02, 3.24]:
			pillow(kit, "rim", v3(s * 1.20 - 0.03, y, z0), v3(s * 1.20 + 0.022, y + 0.11, l), 0.02, 0.014, 2)
		for z: float in [z0, l - 0.09]:
			pillow(kit, "rim", v3(s * 1.19 - 0.06, 1.04, z), v3(s * 1.19 + 0.034, 3.33, z + 0.09), 0.025, 0.014, 3)
		var n := 9
		for i in range(1, n):
			var z := lerpf(z0 + 0.09, l - 0.09, float(i) / n)
			Vehicles.block(kit, "white", v3(s * 1.204 - 0.006, 1.13, z - 0.02), v3(s * 1.204 + 0.006, 3.24, z + 0.02), 0.006, 0.006)
		# The tape that shows at night, red and white, and lamps at the corners.
		for i in 10:
			var z := lerpf(z0 + 0.35, l - 0.35, i / 9.0)
			Vehicles.block(kit, "tail" if i % 2 else "white", v3(s * 1.218 - 0.006, 1.05, z - 0.14), v3(s * 1.218 + 0.006, 1.10, z + 0.14))
		pillow(kit, "amber", v3(s * 1.222 - 0.014, 3.265, z0 + 0.10), v3(s * 1.222 + 0.014, 3.315, z0 + 0.20), 0.012, 0.008, 2)
		pillow(kit, "tail", v3(s * 0.98 - 0.12, 0.72, l - 0.05), v3(s * 0.98 + 0.12, 0.86, l + 0.004), 0.02, 0.012)
		Vehicles.block(kit, "trim", v3(s * 0.60 - 0.04, 0.44, l - 0.12), v3(s * 0.60 + 0.04, 0.94, l - 0.04))
	pillow(kit, "rim", v3(-1.21, 3.29, z0), v3(1.21, 3.35, l), 0.03, 0.02)
	# The door at the back, slat over slat, and the bar a car would meet.
	for i in 8:
		Vehicles.block(kit, "white", v3(-1.06, 1.12 + i * 0.262, l - 0.03), v3(1.06, 1.374 + i * 0.262, l - 0.004), 0.0, 0.004)
	Vehicles.block(kit, "steel", v3(-0.09, 1.16, l - 0.01), v3(0.09, 1.30, l + 0.012))
	pillow(kit, "steel", v3(-1.14, 0.42, l - 0.12), v3(1.14, 0.54, l), 0.03, 0.02)
	Vehicles.block(kit, "white", v3(0.35, 0.60, l - 0.05), v3(0.654, 0.752, l - 0.035))
	for i in 3:
		pillow(kit, "tail", v3(-0.18 + i * 0.18 - 0.04, 3.255, l - 0.004), v3(-0.18 + i * 0.18 + 0.04, 3.295, l + 0.012), 0.008, 0.006, 2)
	for z: float in ax:
		for s: float in [-1.0, 1.0]:
			truck_wheel(kit, v3(s * 0.98, 0.46, z), 0.46, 0.26, z > 0.0)
