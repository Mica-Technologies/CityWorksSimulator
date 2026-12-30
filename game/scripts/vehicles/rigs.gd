class_name Rigs
extends RefCounted
## The fire department's big vehicles, in the same kit as the others: a pumper and a ladder truck. They share a
## flat-faced cab with four doors. Nose along -Z, wheels on y = 0.

const W := 1.22
const RED := "engine_paint"


static func v3(x: float, y: float, z: float) -> Vector3:
	return Vector3(x, y, z)


static func _b(kit: Dictionary, key: String, lo: Vector3, hi: Vector3, front := 0.0, back := 0.0, side := 0.0) -> void:
	Vehicles.block(kit, key, lo.min(hi), lo.max(hi), front, back, side)


## The same with its corners and edges rounded.
static func _soft(kit: Dictionary, key: String, lo: Vector3, hi: Vector3, r: float, e: float) -> void:
	Coachwork.pillow(kit, key, lo.min(hi), lo.max(hi), r, e)


## A flat pane on the side of the cab. It has no back, so whoever sits inside looks out through it. It leans in with the body.
static func _pane(kit: Dictionary, key: String, s: float, x: float, y0: float, y1: float, z0: float, z1: float) -> void:
	var near := z1 if s < 0.0 else z0
	var far := z0 if s < 0.0 else z1
	var lean := func(y: float) -> float: return s * (x - 0.04 * (y - 1.55) / 1.19)
	Vehicles.quad(kit, key, v3(lean.call(y0), y0, near), v3(lean.call(y0), y0, far), v3(lean.call(y1), y1, far), v3(lean.call(y1), y1, near))


static func _bar(kit: Dictionary, key: String, a: Vector3, b: Vector3, r: float, sides := 8) -> void:
	Hardware.tube(kit, key, [a, b], [r, r], sides)


## A wheel in a dark arch with a bright rim round it.
static func _arch(kit: Dictionary, s: float, z: float, r := 0.52) -> void:
	Vehicles.drum(kit, "trim", v3(s * (W - 0.20), r, z), r + 0.15, 0.42, false, -1.0, 28)
	var last := Vector3.ZERO
	for i in 13:
		var a := deg_to_rad(-6.0 + 192.0 * i / 12.0)
		var p := v3(s * (W + 0.012), r + sin(a) * (r + 0.17), z + cos(a) * (r + 0.17))
		if i:
			_bar(kit, "steel", last, p, 0.022, 6)
		last = p


## A roller shutter: a bright frame, slats and the bar that lifts it.
static func _shutter(kit: Dictionary, s: float, y0: float, y1: float, z0: float, z1: float) -> void:
	_b(kit, "rim", v3(s * (W - 0.03), y0, z0), v3(s * (W + 0.006), y1, z1))
	_b(kit, "steel", v3(s * (W - 0.02), y0 + 0.03, z0 + 0.04), v3(s * (W + 0.010), y1 - 0.03, z1 - 0.04))
	var y := y0 + 0.10
	while y < y1 - 0.05:
		_b(kit, "trim", v3(s * W, y, z0 + 0.04), v3(s * (W + 0.0115), y + 0.008, z1 - 0.04))
		y += 0.075
	_bar(kit, "rim", v3(s * (W + 0.035), y0 + 0.075, z0 + 0.10), v3(s * (W + 0.035), y0 + 0.075, z1 - 0.10), 0.014, 6)


static func _cab(kit: Dictionary, f: float) -> void:
	var back := f + 3.70
	_b(kit, "trim", v3(-0.6, 0.42, f + 0.3), v3(0.6, 0.95, back))
	# With no lid: whoever sits in it looks down into the footwell.
	var lo := [v3(-W, 0.55, f), v3(W, 0.55, f), v3(W, 0.55, back), v3(-W, 0.55, back)]
	var hi := [v3(-W, 1.55, f + 0.03), v3(W, 1.55, f + 0.03), v3(W, 1.55, back), v3(-W, 1.55, back)]
	for i in 4:
		Vehicles.quad(kit, RED, lo[i], lo[(i + 1) % 4], hi[(i + 1) % 4], hi[i])
	# The upper half leans back at the front. The roof is raised over the crew.
	_b(kit, RED, v3(-W, 1.55, f + 0.03), v3(W, 2.74, back), 0.20, 0.0, 0.04)
	_b(kit, "white", v3(-W + 0.05, 2.74, f + 0.24), v3(W - 0.05, 2.90, back), 0.10, 0.0, 0.06)
	_b(kit, "white", v3(-W + 0.09, 2.88, f + 0.80), v3(W - 0.09, 3.11, back - 0.02), 0.14, 0.04, 0.08)
	kit[Vehicles.ROOM] = Vector4(f + 1.36, f + 3.06, 2.26, 1.12)
	var slope := func(y: float) -> float: return f + 0.03 + 0.20 * (y - 1.55) / 1.19 - 0.006
	for s: float in [-1.0, 1.0]:
		# Half of the windshield, and its wiper, which lies along the foot of it: see Wipers.
		var x0 := s * 0.03
		var x1 := s * 1.10
		var p := [v3(x0, 1.66, slope.call(1.66)), v3(x1, 1.66, slope.call(1.66)), v3(x1 - s * 0.03, 2.60, slope.call(2.60)), v3(x0, 2.60, slope.call(2.60))]
		if s < 0.0:
			p.reverse()
		Vehicles.quad(kit, "glass", p[0], p[1], p[2], p[3])
		var foot := -0.88 if s < 0.0 else 0.05
		_bar(kit, "trim", v3(foot, 1.63, slope.call(1.63) - 0.02), v3(foot + 0.88, 1.67, slope.call(1.67) - 0.02), 0.010, 5)
		# Side windows: the front door, over the wheel, the crew's door.
		for q: Array in [[0.40, 1.28, 1.62], [1.52, 2.42, 1.80], [2.66, 3.46, 1.62]]:
			_pane(kit, "trim", s, W + 0.004, q[2] - 0.03, 2.60, f + q[0] - 0.03, f + q[1] + 0.03)
			_pane(kit, "glass", s, W + 0.009, q[2], 2.57, f + q[0], f + q[1])
		for z: float in [0.30, 1.40, 2.56, 3.58]:
			_b(kit, "trim", v3(s * (W - 0.01), 0.60, f + z), v3(s * (W + 0.0025), 2.68, f + z + 0.012))
		for z: float in [1.14, 3.32]:
			_b(kit, "rim", v3(s * W, 1.40, f + z), v3(s * (W + 0.022), 1.45, f + z + 0.17))
		for z: float in [1.36, 2.60]:
			_bar(kit, "rim", v3(s * (W + 0.055), 1.05, f + z), v3(s * (W + 0.055), 2.25, f + z), 0.017)
			for y: float in [1.05, 2.25]:
				_bar(kit, "rim", v3(s * (W - 0.02), y, f + z), v3(s * (W + 0.055), y, f + z), 0.017, 6)
		# Steps under the doors.
		for q: Array in [[0.38, 1.32], [2.80, 3.60]]:
			_b(kit, "steel", v3(s * (W - 0.30), 0.40, f + q[0]), v3(s * (W + 0.02), 0.55, f + q[1]))
			for i in 6:
				var z: float = f + lerpf(q[0], q[1], (i + 0.5) / 6.0)
				_b(kit, "trim", v3(s * (W - 0.24), 0.55, z - 0.03), v3(s * (W + 0.0), 0.556, z + 0.03))
		# Mirrors.
		_bar(kit, "trim", v3(s * (W - 0.05), 2.30, f + 0.16), v3(s * (W + 0.26), 2.30, f + 0.02), 0.014, 6)
		_soft(kit, "trim", v3(s * (W + 0.17), 1.80, f - 0.03), v3(s * (W + 0.37), 2.36, f + 0.06), 0.035, 0.03)
		# The lamps: two each side over warning lights, in bright frames.
		_b(kit, "rim", v3(s * 0.66, 0.92, f - 0.035), v3(s * 1.17, 1.20, f + 0.10))
		for x: float in [0.795, 1.035]:
			Coachwork.lathe(kit, "steel", v3(s * x, 1.06, f - 0.034), v3(0, 0, -1), [[0.118, 0.0], [0.114, 0.018], [0.100, 0.022]], 20)
			Coachwork.lathe(kit, "head", v3(s * x, 1.06, f - 0.034), v3(0, 0, -1), [[0.100, 0.014], [0.070, 0.030], [0.0, 0.038]], 20)
		_b(kit, "rim", v3(s * 0.66, 1.26, f - 0.035), v3(s * 1.05, 1.44, f + 0.10))
		_b(kit, "tail", v3(s * 0.68, 1.29, f - 0.042), v3(s * 0.92, 1.41, f + 0.05))
		_b(kit, "amber", v3(s * 1.10, 1.28, f - 0.030), v3(s * 1.18, 1.42, f + 0.05))
		# Air horns on the bumper's wings.
		Vehicles.drum(kit, "rim", v3(s * 0.86, 0.90, f - 0.30), 0.05, 0.36)
		# The white band down the side.
		_b(kit, "white", v3(s * (W - 0.01), 1.10, f + 0.10), v3(s * (W + 0.004), 1.30, back))
		_b(kit, "yellow", v3(s * (W - 0.01), 1.315, f + 0.10), v3(s * (W + 0.004), 1.34, back))
		_arch(kit, s, f + 2.05)
	# The grille and the bumper with its siren and bell.
	_b(kit, "rim", v3(-0.60, 0.82, f - 0.03), v3(0.60, 1.50, f + 0.1), 0.0, 0.0, 0.02)
	for i in 7:
		_b(kit, "trim", v3(-0.55, 0.87 + i * 0.085, f - 0.036), v3(0.55, 0.92 + i * 0.085, f + 0.05))
	_b(kit, "white", v3(-0.28, 1.53, f - 0.012), v3(0.28, 1.60, f + 0.05))
	_soft(kit, "rim", v3(-W - 0.02, 0.44, f - 0.52), v3(W + 0.02, 0.80, f + 0.02), 0.10, 0.035)
	for y: float in [0.56, 0.68]:
		for s: float in [-1.0, 1.0]:
			_b(kit, "white" if y < 0.6 else RED, v3(s * 0.80, y - 0.03, f - 0.523), v3(s * 1.12, y + 0.03, f - 0.50))
	_b(kit, "trim", v3(-0.50, 0.80, f - 0.46), v3(0.38, 0.82, f - 0.04))
	_b(kit, "cloth", v3(-0.46, 0.80, f - 0.42), v3(0.34, 0.86, f - 0.10), 0.03, 0.03, 0.03)
	_b(kit, "trim", v3(-0.62, 0.52, f - 0.528), v3(-0.30, 0.72, f - 0.45))
	Hardware.tube(kit, "rim", [v3(0.62, 0.95, f - 0.12), v3(0.62, 0.95, f - 0.30), v3(0.62, 0.95, f - 0.44)], [0.07, 0.12, 0.15], 18)
	Hardware.tube(kit, "trim", [v3(0.62, 0.95, f - 0.438), v3(0.62, 0.95, f - 0.445)], [0.125, 0.125], 18)
	# The bar on the roof. The lights that flash on a run are laid over it.
	_b(kit, "trim", v3(-1.06, 3.10, f + 0.98), v3(1.06, 3.15, f + 1.42))
	for i in 5:
		var x := -1.04 + i * 0.42
		_soft(kit, "white" if i == 2 else "tail", v3(x + 0.015, 3.14, f + 1.04), v3(x + 0.385, 3.28, f + 1.36), 0.05, 0.03)
	_b(kit, "trim", v3(-0.5, 2.62, f + 0.20), v3(0.5, 2.72, f + 0.23))
	kit.erase(Vehicles.ROOM)


static func engine(kit: Dictionary) -> void:
	var l: float = Vehicles.LENGTH.engine / 2.0
	var f := -l
	_cab(kit, f)
	_b(kit, "trim", v3(-0.55, 0.42, f + 3.6), v3(0.55, 0.92, l - 0.1))
	# The pump: bright panels with gauges and valves, hose laid across over it.
	var a := f + 3.76
	_b(kit, RED, v3(-W + 0.06, 0.70, a - 0.03), v3(W - 0.06, 2.46, a + 1.06))
	for s: float in [-1.0, 1.0]:
		_b(kit, "steel", v3(s * (W - 0.08), 0.62, a), v3(s * (W - 0.01), 2.36, a + 1.0))
		for q: Array in [[0.26, 2.12, 0.105], [0.60, 2.12, 0.105], [0.18, 1.86, 0.055], [0.33, 1.86, 0.055], [0.48, 1.86, 0.055], [0.63, 1.86, 0.055], [0.78, 1.86, 0.055]]:
			Vehicles.drum(kit, "rim", v3(s * (W - 0.005), q[1], a + q[0]), q[2], 0.03, false, -1.0, 18)
			Vehicles.drum(kit, "white", v3(s * (W - 0.003), q[1], a + q[0]), q[2] * 0.82, 0.034, false, -1.0, 18)
			_b(kit, "trim", v3(s * (W + 0.012), q[1] - 0.004, a + q[0] - 0.003), v3(s * (W + 0.016), q[1] + q[2] * 0.6, a + q[0] + 0.004))
		for i in 6:
			_b(kit, "trim", v3(s * (W - 0.02), 1.64, a + 0.10 + i * 0.14), v3(s * (W - 0.004), 1.76, a + 0.20 + i * 0.14))
			_bar(kit, "rim", v3(s * W, 1.70, a + 0.15 + i * 0.14), v3(s * (W + 0.055), 1.68, a + 0.15 + i * 0.14), 0.008, 5)
			Vehicles.drum(kit, ["tail", "yellow", "white", "amber", "trim", "stripe"][i], v3(s * (W + 0.06), 1.68, a + 0.15 + i * 0.14), 0.022, 0.03, false, -1.0, 10)
		for q: Array in [[0.24, 1.42], [0.62, 1.42], [0.24, 1.16]]:
			Vehicles.drum(kit, "rim", v3(s * (W + 0.03), q[1], a + q[0]), 0.075, 0.12, false, -1.0, 14)
			Vehicles.drum(kit, "trim", v3(s * (W + 0.075), q[1], a + q[0]), 0.05, 0.04, false, -1.0, 8)
		Vehicles.drum(kit, "rim", v3(s * (W + 0.05), 0.98, a + 0.64), 0.165, 0.18, false, -1.0, 20)
		for i in 3:
			var t := TAU * i / 3.0
			_bar(kit, "rim", v3(s * (W + 0.13), 0.98 + sin(t) * 0.12, a + 0.64 + cos(t) * 0.12), v3(s * (W + 0.13), 0.98 + sin(t) * 0.21, a + 0.64 + cos(t) * 0.21), 0.014, 6)
		_b(kit, "steel", v3(s * (W - 0.28), 0.38, a), v3(s * (W + 0.06), 0.52, a + 1.0))
		for q: Array in [[0.12, "yellow"], [0.42, "stripe"], [0.72, "yellow"]]:
			_b(kit, q[1], v3(s * (W - 0.30), 2.46, a + q[0]), v3(s * (W - 0.05), 2.66, a + q[0] + 0.22), 0.02, 0.02, 0.02)
			_b(kit, "rim", v3(s * (W - 0.07), 2.50, a + q[0] + 0.07), v3(s * (W + 0.02), 2.58, a + q[0] + 0.15))
	for q: Array in [[0.12, "yellow"], [0.42, "stripe"], [0.72, "yellow"]]:
		_b(kit, q[1], v3(-W + 0.28, 2.46, a + q[0]), v3(W - 0.28, 2.68, a + q[0] + 0.22))
	_b(kit, "rim", v3(-W + 0.06, 2.44, a - 0.02), v3(W - 0.06, 2.72, a + 0.06))
	# The body: lockers behind shutters, the hose bed over them.
	var b := a + 1.06
	_b(kit, RED, v3(-W, 0.62, b), v3(W, 2.52, l))
	var ax := l - 2.45
	for s: float in [-1.0, 1.0]:
		_shutter(kit, s, 0.70, 2.38, b + 0.05, ax - 0.86)
		_shutter(kit, s, 1.42, 2.38, ax - 0.80, ax + 0.80)
		_shutter(kit, s, 0.70, 2.38, ax + 0.86, l - 0.10)
		_arch(kit, s, ax)
		_b(kit, "white", v3(s * (W - 0.01), 2.41, b), v3(s * (W + 0.004), 2.49, l))
		_b(kit, RED, v3(s * (W - 0.08), 2.52, b + 0.02), v3(s * W, 3.0, l - 0.02), 0.0, 0.0, 0.0)
		_bar(kit, "rim", v3(s * (W - 0.04), 3.05, b + 0.1), v3(s * (W - 0.04), 3.05, l - 0.1), 0.02)
		_bar(kit, "rim", v3(s * (W + 0.05), 2.45, b + 0.12), v3(s * (W + 0.05), 2.45, l - 0.12), 0.014, 6)
		for i in 5:
			_b(kit, "tail" if i % 2 else "amber", v3(s * W, 2.54, b + 0.3 + i * 1.02), v3(s * (W + 0.012), 2.60, b + 0.44 + i * 1.02))
	_b(kit, RED, v3(-W, 2.52, b), v3(W, 2.98, b + 0.06))
	_b(kit, "trim", v3(-W + 0.08, 2.50, b + 0.06), v3(W - 0.08, 2.60, l - 0.05))
	# Hose in long folds, wide yellow and narrower white.
	var x := -W + 0.12
	var i := 0
	while x < W - 0.20:
		var wide := 0.115 if i % 9 < 6 else 0.07
		_b(kit, "yellow" if i % 9 < 6 else "hose_white", v3(x, 2.58, b + 0.35 + 0.05 * (i % 2)), v3(x + wide - 0.012, 2.86 + 0.02 * (i % 3), l - 0.16 - 0.03 * (i % 2)), 0.03, 0.03, 0.01)
		x += wide
		i += 1
	# Ladders on edge along the right side.
	for q: Array in [[W - 0.30, 0.0], [W - 0.20, 0.35]]:
		for y: float in [2.72, 3.12]:
			_b(kit, "rim", v3(q[0], y, b + 0.2 + q[1]), v3(q[0] + 0.045, y + 0.06, l - 0.1))
		for j in 12:
			_bar(kit, "rim", v3(q[0] + 0.022, 2.75, b + 0.55 + j * 0.29), v3(q[0] + 0.022, 3.15, b + 0.55 + j * 0.29), 0.014, 5)
	_tailboard(kit, l, 2.46)
	_wheels(kit, [f + 2.05], 1)
	_wheels(kit, [ax], 2)


## The back of a rig: chevrons, lamps, rails and the step.
static func _tailboard(kit: Dictionary, l: float, top: float) -> void:
	var z := l + 0.004
	var lo := 0.72
	var h := top - lo
	# Slanted bands from the middle down to each side, red and yellow by turns.
	for s: float in [-1.0, 1.0]:
		var n := 11
		for i in n:
			var key := "yellow" if i % 2 else RED
			var y0 := lo - 0.9 + i * 0.26
			var pts := PackedVector2Array([Vector2(0.0, y0 + 0.9), Vector2(0.0, y0 + 1.16), Vector2(0.92, y0 + 0.26), Vector2(0.92, y0)])
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(pts, PackedVector2Array([Vector2(0.0, lo), Vector2(0.0, lo + h), Vector2(0.92, lo + h), Vector2(0.92, lo)])):
				if Geometry2D.is_polygon_clockwise(poly):
					poly.reverse()
				for j in range(1, poly.size() - 1):
					var t := [v3(poly[0].x * s, poly[0].y, z), v3(poly[j].x * s, poly[j].y, z), v3(poly[j + 1].x * s, poly[j + 1].y, z)]
					if s > 0.0:
						t.reverse()
					var st := Vehicles._st(kit, key)
					for q: Vector3 in t:
						st.set_smooth_group(-1)
						st.set_color(Color.WHITE)
						st.add_vertex(q)
		_b(kit, "rim", v3(s * 0.96, 0.78, l - 0.05), v3(s * 1.16, 1.62, l + 0.014))
		for q: Array in [["tail", 1.47], ["amber", 1.21], ["white", 0.95]]:
			Coachwork.lathe(kit, q[0], v3(s * 1.06, q[1], l + 0.013), v3(0, 0, 1), [[0.082, 0.0], [0.076, 0.016], [0.0, 0.026]], 16)
		var up := 2.88 if top > 2.0 else 1.99
		_b(kit, "trim", v3(s * 0.80, up, l - 0.10), v3(s * 1.10, up + 0.22, l + 0.02))
		_b(kit, "tail", v3(s * 0.82, up + 0.04, l - 0.05), v3(s * 1.08, up + 0.19, l + 0.03))
		_bar(kit, "rim", v3(s * 1.06, 1.68, l + 0.07), v3(s * 1.06, top - 0.08, l + 0.07), 0.018)
	_b(kit, "steel", v3(-W + 0.02, 0.44, l - 0.05), v3(W - 0.02, 0.66, l + 0.42))
	_b(kit, "trim", v3(-W + 0.05, 0.66, l + 0.03), v3(W - 0.05, 0.668, l + 0.40))
	_bar(kit, "rim", v3(-0.70, top - 0.02, l + 0.06), v3(0.70, top - 0.02, l + 0.06), 0.018)
	_b(kit, "white", v3(-0.152, 0.50, l + 0.42), v3(0.152, 0.652, l + 0.43))


static func _wheels(kit: Dictionary, zs: Array, across: int) -> void:
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			Coachwork.truck_wheel(kit, v3(s * (W - 0.115), 0.52, z), 0.52, 0.30, across == 2, 0.02)


## A ladder truck: the aerial is carried over the cab, on a turntable at the back over two axles.
static func ladder(kit: Dictionary) -> void:
	var l: float = Vehicles.LENGTH.ladder / 2.0
	var f := -l
	_cab(kit, f)
	_b(kit, "trim", v3(-0.55, 0.42, f + 3.6), v3(0.55, 0.92, l - 0.1))
	var b := f + 3.78
	_b(kit, RED, v3(-W, 0.62, b), v3(W, 1.95, l))
	_b(kit, "steel", v3(-W + 0.03, 1.95, b), v3(W - 0.03, 1.985, l))
	var axles := [l - 3.35, l - 1.95]
	for s: float in [-1.0, 1.0]:
		var z := b + 0.06
		for i in 3:
			_shutter(kit, s, 0.70, 1.86, z, z + 1.32)
			z += 1.38
		_shutter(kit, s, 1.34, 1.86, z + 0.02, axles[1] + 0.72)
		_shutter(kit, s, 0.70, 1.86, axles[1] + 0.80, l - 0.10)
		for ax: float in axles:
			_arch(kit, s, ax)
		_b(kit, "white", v3(s * (W - 0.01), 1.875, b), v3(s * (W + 0.004), 1.94, l))
		_bar(kit, "rim", v3(s * (W - 0.05), 2.42, b + 0.1), v3(s * (W - 0.05), 2.42, l - 2.9), 0.018)
		for i in 5:
			_bar(kit, "rim", v3(s * (W - 0.05), 1.95, b + 0.1 + i * 1.18), v3(s * (W - 0.05), 2.42, b + 0.1 + i * 1.18), 0.014, 6)
		# An outrigger, drawn in: its beam's end and foot.
		_b(kit, "rim", v3(s * (W - 0.10), 0.52, b + 0.62), v3(s * (W + 0.03), 0.66, b + 0.86))
		_b(kit, "yellow", v3(s * (W - 0.02), 0.40, axles[1] + 0.95), v3(s * (W + 0.03), 0.58, axles[1] + 1.25))
	# The turntable and the ladder's cradle.
	var t := v3(0, 1.98, l - 1.75)
	Vehicles.drum(kit, "steel", t + v3(0, 0.10, 0), 0.98, 0.20, true, -1.0, 30)
	Vehicles.drum(kit, "trim", t + v3(0, 0.22, 0), 0.86, 0.06, true, -1.0, 30)
	for s: float in [-1.0, 1.0]:
		_b(kit, "white", t + v3(s * 0.42, 0.24, -0.30), t + v3(s * 0.56, 1.12, 0.62), 0.10, 0.22)
		_bar(kit, "rim", t + v3(s * 0.34, 0.36, -0.45), t + v3(s * 0.34, 0.98, -1.75), 0.055, 12)
		_bar(kit, "steel", t + v3(s * 0.34, 0.30, -0.10), t + v3(s * 0.34, 0.68, -1.05), 0.085, 12)
		_bar(kit, "rim", t + v3(s * 0.92, 0.2, 0.55), t + v3(s * 0.92, 1.1, 0.55), 0.016)
		_bar(kit, "rim", t + v3(s * 0.92, 1.1, 0.55), t + v3(s * 0.92, 1.1, -0.20), 0.016)
	_b(kit, "white", t + v3(-1.0, 0.24, 0.0), t + v3(-0.68, 1.02, 0.42), 0.05)
	_b(kit, "trim", t + v3(-0.98, 1.0, 0.05), t + v3(-0.70, 1.08, 0.40), 0.12)
	# Four sections, one in another, each a pair of trusses with rungs between.
	var y := 3.02
	for i in 4:
		var half := 0.46 - i * 0.075
		var z0 := t.z + 0.55 - i * 0.22
		var z1 := f - 0.10 - i * 0.24
		var h := 0.52 - i * 0.055
		var y0 := y + i * 0.045
		for s: float in [-1.0, 1.0]:
			_b(kit, "rim", v3(s * half - 0.028, y0, z1), v3(s * half + 0.028, y0 + 0.07, z0))
			_b(kit, "rim", v3(s * half - 0.02, y0 + h - 0.045, z1 + 0.25), v3(s * half + 0.02, y0 + h, z0))
			var n := int((z0 - z1) / 0.62)
			for j in n:
				var p := lerpf(z1 + 0.3, z0 - 0.05, float(j) / n)
				var q := lerpf(z1 + 0.3, z0 - 0.05, float(j + 1) / n)
				_bar(kit, "rim", v3(s * half, y0 + 0.05, p), v3(s * half, y0 + h - 0.03, (p + q) / 2.0), 0.014, 5)
				_bar(kit, "rim", v3(s * half, y0 + h - 0.03, (p + q) / 2.0), v3(s * half, y0 + 0.05, q), 0.014, 5)
		if i in [0, 3]:
			var n := int((z0 - z1) / 0.34)
			for j in n:
				_bar(kit, "rim", v3(-half, y0 + 0.04, z1 + 0.15 + j * 0.34), v3(half, y0 + 0.04, z1 + 0.15 + j * 0.34), 0.017, 5)
	# The nozzle at its tip, and the rest it lies on behind the cab.
	_bar(kit, "tail", v3(0, y + 0.10, f - 0.72), v3(0, y + 0.16, f - 1.16), 0.055, 12)
	_b(kit, "trim", v3(-0.52, 1.96, b + 0.35), v3(0.52, 3.0, b + 0.47), 0.02, 0.02, 0.30)
	_tailboard(kit, l, 1.90)
	_wheels(kit, [f + 2.05], 1)
	_wheels(kit, axles, 2)
