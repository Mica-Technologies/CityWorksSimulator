class_name BusModels
extends RefCounted
## The shapes of a transit bus, built in code once for each length and shared by every bus of that length: the outside, the
## room in it, its glass, doors, ramp, bicycle rack, wipers and lamps, and one plain shape for whoever is far away.
## Where things are comes from BusRig, which moves the parts.

const W := BusRig.W
const FLOOR := BusRig.FLOOR
const HIGH := BusRig.HIGH
const BELT := BusRig.BELT
const TOP := BusRig.TOP
const CEILING := 2.402
const STEEL := Fittings.STEEL
const INK := Fittings.INK
const PAPER := Fittings.PAPER
const RUBBER := "#111112:0.88:0.0:0.6"
const PANEL := "#a3a5a2:0.62:0.0:0.35"
const EDGE := "#c4c7c8:0.34:0.75:0.4"
const DECK := "#43474b:0.86:0.0:0.5"
const RAIL := "#e0a50c:0.40:0.0:0.5"
const CLOTH := "#1f4f59:0.92:0.0:0.4"
const SHELL := "#5b6064:0.50:0.0:0.4"
const PARTS := ["shell", "room", "glass", "far", "ramp", "rack", "wiper", "tubes"]

static var _c := {}


## One part, by the name another player's game may ask for it with: "<length>:<part>", for a door "leaf_<how far
## it runs along Z in millimetres>" and "pane_...", and "lamp_<group>".
static func named(k: String) -> ArrayMesh:
	var kind := k.get_slice(":", 0)
	var part := k.get_slice(":", 1)
	if not BusRig.SPEC.has(kind):
		return null
	if part in PARTS or part.get_slice("_", 0) in ["leaf", "pane"] and part.get_slice("_", 1).is_valid_int() or part.begins_with("lamp_") and lamps(kind).has(part.trim_prefix("lamp_")):
		return get_(kind, part)
	return null


## The colors of the company, which the map says, are part of the key.
static func key(kind: String, part: String) -> String:
	return "%s:%s" % [kind, part] + (":%s" % "".join(Maps.livery("bus", BusRig.COLORS)) if part in ["shell", "far"] else "")


static func get_(kind: String, part: String) -> ArrayMesh:
	var k := key(kind, part)
	if _c.has(k):
		return _c[k]
	var q: Dictionary = BusRig.SPEC[kind]
	var s := FineSolid.new()
	s.thrifty = true
	var mat: Material = null
	match part:
		"shell": _shell(s, q)
		"room": _room(s, q)
		"far": _far(s, q)
		"ramp": _ramp(s)
		"rack": _rack(s)
		"wiper": _wiper(s)
		"glass":
			_glass(s, q)
			mat = Solid.glass()
		"tubes":
			_tubes(s, q)
			mat = StandardMaterial3D.new()
		_:
			if part.begins_with("leaf_"):
				_leaf(s, int(part.trim_prefix("leaf_")) / 1000.0)
			elif part.begins_with("pane_"):
				var x := int(part.trim_prefix("pane_")) / 1000.0
				s.span(Vector3(-0.005, FLOOR + 0.20, minf(x * 0.08, x * 0.90)), Vector3(0.005, 2.27, maxf(x * 0.08, x * 0.90)), "screen", 0.0)
				mat = Solid.glass()
			else:
				_lenses(s, lamps(kind)[part.trim_prefix("lamp_")])
				mat = StandardMaterial3D.new()
	var m := s.whole()
	if mat and m.get_surface_count():
		m.surface_set_material(0, mat)
	_c[k] = m
	return m


# ---------------------------------------------------------------- where things are

## Every seat: [place, which way it looks].
static func seats(q: Dictionary) -> Array:
	var out := []
	for z: float in q.left:
		for x: float in [-1.0, -0.55]:
			out.append([Vector3(x, FLOOR, z), 0.0])
	for z: float in q.right:
		for x: float in [1.0, 0.55]:
			out.append([Vector3(x, FLOOR, z), 0.0])
	for z: float in q.back:
		for x: float in [-1.0, -0.55, 0.55, 1.0]:
			out.append([Vector3(x, HIGH, z), 0.0])
	# Seats that fold up, facing the aisle, with the wheelchair's place across from them.
	for i in 2:
		out.append([Vector3(0.98, FLOOR, float(q.front) + 0.95 + i * 0.48), PI / 2.0])
	return out


static func doors(q: Dictionary) -> Array:
	return [[-float(q.l) + 0.42, -float(q.l) + 1.52], q.door2]


## Stretches of the side between the doors, for one side of it.
static func _gaps(q: Dictionary, k: float, inset := 0.0) -> Array:
	var n := -float(q.l)
	var l: float = q.l
	var d := doors(q)
	return [[n + 0.06, l - 0.04]] if k < 0.0 else [[n + 0.06, d[0][0] - inset], [d[0][1] + inset, d[1][0] - inset], [d[1][1] + inset, l - 0.04]]


## The windows on one side: [from, to] for each pane.
static func _panes(q: Dictionary, k: float) -> Array:
	var out := []
	for z: Array in _gaps(q, k):
		var a: float = maxf(z[0], -float(q.l) + 0.17)
		var b: float = minf(z[1], float(q.l) - 1.25)
		if b - a < 0.2:
			continue
		var m := maxi(1, roundi((b - a) / 1.45))
		for i in m:
			out.append([lerpf(a, b, float(i) / m), lerpf(a, b, float(i + 1) / m)])
	return out


## The lamps by group: [colour, round, [[place, half its size], ...]].
static func lamps(kind: String) -> Dictionary:
	var q: Dictionary = BusRig.SPEC[kind]
	var l: float = q.l
	var n := -l
	var amber := Color(1.0, 0.50, 0.05)
	var red := Color(1.0, 0.06, 0.03)
	var out := {"head": [Color(1.0, 0.96, 0.88), []], "left": [amber, []], "right": [amber, []], "brake_left": [red, []], "brake_right": [red, []], "back": [Color.WHITE, []], "marker": [amber, []], "tail": [red, []]}
	for k: float in [-1.0, 1.0]:
		var side := "left" if k < 0.0 else "right"
		for x: float in [0.89, 1.06]:
			out.head[1].append([Vector3(k * x, 0.835, n - 0.012), Vector3(0.066, 0.066, 0.022), true])
		out[side][1].append([Vector3(k * 1.16, 0.98, n - 0.002), Vector3(0.07, 0.04, 0.012), false])
		out[side][1].append([Vector3(k * (W + 0.006), 0.95, float(q.front) + 0.85), Vector3(0.008, 0.03, 0.06), false])
		out[side][1].append([Vector3(k * 1.12, 1.44, l + 0.010), Vector3(0.066, 0.066, 0.020), true])
		out["brake_" + side][1].append([Vector3(k * 1.12, 1.62, l + 0.010), Vector3(0.066, 0.066, 0.020), true])
		out.back[1].append([Vector3(k * 1.12, 1.26, l + 0.010), Vector3(0.066, 0.066, 0.020), true])
		out.marker[1].append([Vector3(k * 1.10, 2.94, n + 0.02), Vector3(0.05, 0.02, 0.012), false])
		out.tail[1].append([Vector3(k * 1.10, 2.90, l), Vector3(0.05, 0.02, 0.012), false])
	return out


static func _lenses(s: FineSolid, group: Array) -> void:
	for q: Array in group[1]:
		var half: Vector3 = q[1]
		if q[2]:
			var way := Vector3(0, 0, signf(q[0].z))
			s.turned(q[0], way, [Vector2(half.x, 0.0), Vector2(half.x * 0.96, half.z * 0.45), Vector2(half.x * 0.72, half.z * 0.8), Vector2(half.x * 0.36, half.z * 0.97), Vector2(0.0, half.z)], "white", 22)
		else:
			s.box(q[0], half, "white", 0.006)


# ---------------------------------------------------------------- outside

static func _rim(a: float, r: float, t: float) -> Vector2:
	return Vector2(a + cos(t) * r, 0.52 + sin(t) * r)


## A side panel with the wheels cut out of it. A wheel that is taller than the panel cuts it in two.
static func _side(s: Solid, k: float, z0: float, z1: float, axles: Array, what: String, y0: float, y1: float) -> void:
	var r := 0.62
	var low := asin(clampf((y0 - 0.52) / r, -1.0, 1.0))
	var high := asin(clampf((y1 - 0.52) / r, -1.0, 1.0))
	var line := PackedVector2Array([Vector2(z0, y0)])
	for a: float in axles:
		if a < z0 or a > z1:
			continue
		for i in 13:
			line.append(_rim(a, r, lerpf(PI - low, PI - high, i / 12.0)))
		if y1 < 0.52 + r:
			line.append(Vector2(line[0].x, y1))
			s.plate(line, k * (W - 0.045), k * W, what)
			line = PackedVector2Array()
		for i in 13:
			line.append(_rim(a, r, lerpf(high, low, i / 12.0)))
	line.append_array([Vector2(z1, y0), Vector2(z1, y1)])
	if line[0].y < y1 - 0.001:
		line.append(Vector2(line[0].x, y1))
	s.plate(line, k * (W - 0.045), k * W, what)


## A flap in the side of the bus: the gap round it, a hinge above and a latch below.
static func _flap(s: FineSolid, k: float, z: float, y: float, half: Vector2, what: String) -> void:
	s.box(Vector3(k * (W + 0.0008), y, z), Vector3(0.0012, half.y, half.x), "#0a0b0c:0.9:0:0.6", 0.0)
	s.box(Vector3(k * (W + 0.0015), y, z), Vector3(0.0025, half.y - 0.005, half.x - 0.005), what, 0.002)
	var l := s.level
	s.level = FineSolid.NEAR
	s.rod(Vector3(k * (W + 0.004), y + half.y - 0.010, z - half.x + 0.03), Vector3(k * (W + 0.004), y + half.y - 0.010, z + half.x - 0.03), 0.005, STEEL, 6)
	for e: float in [-1.0, 1.0]:
		s.turned(Vector3(k * (W + 0.004), y - half.y + 0.035, z + e * half.x * 0.6), Vector3(k, 0, 0), [Vector2(0.014, 0.0), Vector2(0.012, 0.003), Vector2(0.0, 0.003)], "chrome", 12)
		s.box(Vector3(k * (W + 0.0072), y - half.y + 0.035, z + e * half.x * 0.6), Vector3(0.0004, 0.002, 0.008), INK, 0.0)
	s.level = l


static func _shell(s: FineSolid, q: Dictionary) -> void:
	var l: float = q.l
	var n := -l
	var ax := [float(q.front), float(q.rear)]
	var col: Array = Maps.livery("bus", BusRig.COLORS)
	var body: String = col[0] + ":0.34:0.0:0.8"
	var skirt: String = col[1] + ":0.34:0.0:0.9"
	var stripe: String = col[2] + ":0.4:0.0:0.7"
	for k: float in [-1.0, 1.0]:
		var o := Vector3(k, 0, 0)
		for z: Array in _gaps(q, k):
			_side(s, k, z[0], z[1], ax, skirt, 0.30, 0.86)
			_side(s, k, z[0], z[1], ax, body, 0.86, BELT)
			# The stripe, with a rubber rail under it that takes the knocks, and a bright edge along the foot.
			for part: Vector2 in _clear(z[0], z[1], ax, 0.635):
				s.span(Vector3(minf(k * W, k * (W + 0.006)), 0.815, part.x), Vector3(maxf(k * W, k * (W + 0.006)), 0.872, part.y), stripe, 0.0)
				s.box(Vector3(k * (W + 0.004), 0.795, (part.x + part.y) / 2.0), Vector3(0.012, 0.016, (part.y - part.x) / 2.0), RUBBER, 0.008)
				s.span(Vector3(minf(k * (W - 0.01), k * (W + 0.004)), 0.292, part.x), Vector3(maxf(k * (W - 0.01), k * (W + 0.004)), 0.312, part.y), EDGE, 0.0)
			# Where one panel ends and the next begins.
			s.level = FineSolid.NEAR
			var m := int((float(z[1]) - float(z[0])) / 1.22)
			for i in m:
				var at: float = lerpf(z[0], z[1], (i + 1.0) / (m + 1.0))
				if absf(at - float(ax[0])) > 0.68 and absf(at - float(ax[1])) > 0.68:
					s.box(Vector3(k * (W + 0.0003), 0.55, at), Vector3(0.0006, 0.235, 0.0022), "#101213:0.8:0:0.6", 0.0)
					for y in 5:
						s.bolt(Vector3(k * W, 0.36 + y * 0.095, at + 0.022), o, 0.0045, skirt, 5)
			s.level = FineSolid.ALL
			if z[1] > l - 1.0:
				s.span(Vector3(minf(k * (W - 0.045), k * W), BELT, maxf(l - 1.25, z[0])), Vector3(maxf(k * (W - 0.045), k * W), TOP, z[1]), body, 0.0)
		s.span(Vector3(minf(k * (W - 0.05), k * W), TOP - 0.03, n + 0.10), Vector3(maxf(k * (W - 0.05), k * W), TOP + 0.10, l - 0.05), body, 0.0)
		# A gutter along the roof.
		s.tube([Vector3(k * (W + 0.002), 2.523, n + 0.25), Vector3(k * (W + 0.002), 2.523, l - 0.12)], 0.006, body, 6)
		# Windows: rubber all round, the slider at the top with its rail, and the post between two of them.
		for p: Array in _panes(q, k):
			var a: float = p[0]
			var b: float = p[1]
			var x := Vector2(minf(k * (W - 0.055), k * (W - 0.004)), maxf(k * (W - 0.055), k * (W - 0.004)))
			s.span(Vector3(x.x, BELT - 0.004, a), Vector3(x.y, BELT + 0.026, b), RUBBER, 0.006)
			s.span(Vector3(x.x, TOP - 0.026, a), Vector3(x.y, TOP + 0.004, b), RUBBER, 0.006)
			for e: Array in [[a, a + 0.036], [b - 0.036, b]]:
				s.span(Vector3(x.x, BELT, e[0]), Vector3(x.y, TOP, e[1]), RUBBER, 0.006)
			for c: Array in [[a + 0.036, 1.0], [b - 0.036, -1.0]]:
				for y: Array in [[BELT + 0.026, 1.0], [TOP - 0.026, -1.0]]:
					s.level = FineSolid.NEAR
					s.tri(Vector3(k * (W - 0.0055), y[0], c[0]), Vector3(k * (W - 0.0055), y[0] + y[1] * 0.030, c[0]), Vector3(k * (W - 0.0055), y[0], c[0] + c[1] * 0.030), o, o, o)
					s.level = FineSolid.ALL
			if b - a > 0.8:
				s.span(Vector3(minf(k * (W - 0.045), k * (W - 0.008)), 2.022, a + 0.03), Vector3(maxf(k * (W - 0.045), k * (W - 0.008)), 2.048, b - 0.03), RUBBER, 0.004)
		# The wheels stand in black wells.
		for i in 2:
			var a: float = ax[i]
			var line := PackedVector2Array()
			var well := []
			for j in 17:
				line.append(_rim(a, 0.625, PI * 1.12 - PI * 1.24 * j / 16.0))
				well.append(_rim(a, 0.618, PI * 1.12 - PI * 1.24 * j / 16.0))
			s.plate(line, minf(k * 0.802, k * 0.806), maxf(k * 0.802, k * 0.806), "#0b0b0c:0.95:0.0:0.6")
			s.sheet(well, minf(k * 0.80, k * (W - 0.044)), maxf(k * 0.80, k * (W - 0.044)), 0.010, "#0b0b0c:0.95:0.0:0.6")
			var arc := []
			for j in 21:
				var t := _rim(a, 0.622, PI * 1.10 - PI * 1.20 * j / 20.0)
				arc.append(Vector3(k * (W + 0.004), t.y, t.x))
			s.tube(arc, 0.014, RUBBER, 6)
		# Flaps: fuel, batteries and the air dryer on the street side, the heater on the other.
		for f: Array in ([[float(q.rear) - 1.05, 0.58, 0.27, 0.17], [float(q.front) + 1.45, 0.56, 0.34, 0.20], [float(q.rear) + 1.35, 0.57, 0.36, 0.21]] if k < 0.0 else [[float(q.rear) + 1.35, 0.57, 0.36, 0.21]]):
			if f[0] + f[2] < l - 0.08:
				_flap(s, k, f[0], f[1], Vector2(f[2], f[3]), skirt)
	Fittings.plate(s, Vector3(-W - 0.0046, 0.67, float(q.rear) - 1.05), Vector3.LEFT, Vector2(0.075, 0.020), PAPER, [["DIESEL ONLY", 0.018, 0.0, "#1f5a2c:0.5"]])
	Fittings.words(s, Vector3(W + 0.0008, 1.02, doors(q)[0][1] + 0.29), Vector3.RIGHT, "ENTER HERE", 0.045, "#26323a:0.5", 0.5)
	Fittings.words(s, Vector3(W + 0.0008, 1.02, doors(q)[1][1] + 0.42), Vector3.RIGHT, "EXIT", 0.055, "#26323a:0.5")
	# Roof: gutters, seams, two hatches, and the air conditioning in its cowl with fans and louvers.
	s.box(Vector3(0, 2.72, 0), Vector3(W, 0.31, l - 0.03), body, 0.13, 1)
	s.box(Vector3(0, 3.10, 0.6), Vector3(0.82, 0.13, 1.35), "#cfcfca:0.5", 0.08)
	for z: float in [-0.35, 0.60, 1.55]:
		s.turned(Vector3(0, 3.228, z), Vector3.UP, [Vector2(0.34, 0.0), Vector2(0.33, 0.014), Vector2(0.30, 0.014), Vector2(0.30, 0.002), Vector2(0.0, 0.002)], "trim", 24)
		s.level = FineSolid.NEAR
		for i in 4:
			s.box(Transform3D(Basis(Vector3.UP, i * PI / 4.0), Vector3(0, 3.240, z)), Vector3(0.31, 0.003, 0.004), STEEL, 0.0)
		s.level = FineSolid.ALL
	for k: float in [-1.0, 1.0]:
		for i in 6:
			s.box(Vector3(k * 0.822, 3.05 + i * 0.022, 0.6), Vector3(0.004, 0.005, 1.10), "#5d6062:0.6", 0.0)
	for z: float in [-l * 0.55, l * 0.62]:
		s.box(Vector3(0, 3.035, z), Vector3(0.34, 0.012, 0.34), body, 0.010)
		s.box(Vector3(0, 3.055, z), Vector3(0.30, 0.025, 0.30), "#c9cac5:0.5", 0.020)
	s.rod(Vector3(0.45, 3.02, n + 1.0), Vector3(0.45, 3.30, n + 1.12), 0.004, "black", 5)
	s.turned(Vector3(-0.35, 3.02, n + 1.2), Vector3.UP, [Vector2(0.09, 0.0), Vector2(0.085, 0.035), Vector2(0.05, 0.055), Vector2(0.0, 0.06)], "white", 16)
	_front(s, q, body)
	_back(s, q, body)
	# Frame and axles under it.
	s.box(Vector3(0, 0.33, 0), Vector3(0.45, 0.055, l - 0.6), "frame", 0.02)
	for a: float in ax:
		s.rod(Vector3(-1.0, 0.52, a), Vector3(1.0, 0.52, a), 0.07, "frame", 10)
		s.box(Vector3(0, 0.26, a - 0.5), Vector3(0.18, 0.05, 0.25), "frame", 0.02)
	# The big mirrors on their arms. Their faces belong to whoever drives.
	for m: Array in [[Vector3(1.42, 1.98, n - 0.16), 1.0], [Vector3(-1.50, 1.78, n + 0.34), -1.0]]:
		var at: Vector3 = m[0]
		var k: float = m[1]
		s.tube([Vector3(k * (W - 0.05), 2.45, n + (0.05 if k > 0.0 else 0.30)), Vector3(lerpf(k * W, at.x, 0.6), 2.455, lerpf(n + (0.05 if k > 0.0 else 0.30), at.z, 0.7)), Vector3(at.x, 2.40, at.z), at + Vector3(0, 0.18, 0)], 0.018, "trim", 10)
		s.turned(Vector3(k * (W - 0.02), 2.45, n + (0.05 if k > 0.0 else 0.30)), Vector3(k, 0, 0), [Vector2(0.045, 0.0), Vector2(0.040, 0.020), Vector2(0.0, 0.022)], "trim", 14)
		s.box(at, Vector3(0.115, 0.20, 0.035), "trim", 0.032)
		Fittings.mirror(s, Transform3D(Basis.IDENTITY, at + Vector3(0, 0, 0.0355)), Vector2(0.106, 0.186), 0.12, W)
		s.box(at + Vector3(0, -0.29, 0), Vector3(0.105, 0.075, 0.035), "trim", 0.032)
		Fittings.mirror(s, Transform3D(Basis.IDENTITY, at + Vector3(0, -0.29, 0.0355)), Vector2(0.09, 0.06), 0.35, W)
		s.rod(at + Vector3(0, -0.22, 0), at + Vector3(0, -0.19, 0), 0.014, "trim", 8)


## The parts of a stretch that are clear of the wheels.
static func _clear(z0: float, z1: float, ax: Array, r: float) -> Array:
	var out := []
	var a := z0
	for x: float in ax:
		if x > z0 and x < z1:
			out.append(Vector2(a, x - r))
			a = x + r
	out.append(Vector2(a, z1))
	return out.filter(func(v: Vector2) -> bool: return v.y - v.x > 0.02)


static func _front(s: FineSolid, q: Dictionary, body: String) -> void:
	var n := -float(q.l)
	# The bumper has a rubber face and steps at its ends; the panel over it a crease and a badge of nobody's.
	s.box(Vector3(0, 0.50, n + 0.02), Vector3(W, 0.17, 0.10), "trim", 0.07)
	s.box(Vector3(0, 0.575, n - 0.081), Vector3(W - 0.14, 0.030, 0.007), RUBBER, 0.006)
	s.box(Vector3(0, 0.405, n - 0.079), Vector3(W - 0.30, 0.020, 0.006), RUBBER, 0.005)
	for k: float in [-1.0, 1.0]:
		s.box(Vector3(k * 0.62, 0.49, n - 0.079), Vector3(0.075, 0.030, 0.006), "#0a0a0b:0.9", 0.004)
	s.box(Vector3(0, 0.90, n + 0.06), Vector3(W - 0.01, 0.27, 0.06), body, 0.05)
	s.box(Vector3(0, 0.735, n - 0.0005), Vector3(0.66, 0.045, 0.003), "#17181a:0.7", 0.002)
	for i in 3:
		s.box(Vector3(0, 0.707 + i * 0.028, n - 0.004), Vector3(0.65, 0.005, 0.004), "grey", 0.002)
	s.level = FineSolid.NEAR
	s.box(Vector3(0, 1.032, n - 0.0006), Vector3(0.62, 0.0015, 0.0006), "#1a1c1d:0.8", 0.0)
	for x: float in [-0.61, 0.61]:
		s.box(Vector3(x, 0.915, n - 0.0006), Vector3(0.0015, 0.118, 0.0006), "#1a1c1d:0.8", 0.0)
		s.turned(Vector3(x * 0.92, 1.005, n), Vector3.FORWARD, [Vector2(0.013, 0.0), Vector2(0.011, 0.003), Vector2(0.0, 0.003)], "chrome", 12)
	s.level = FineSolid.ALL
	# Cowl, windshield posts with their rubber, and the box for the sign.
	s.span(Vector3(-W + 0.05, 1.10, n + 0.02), Vector3(W - 0.05, 1.17, n + 0.10), "trim", 0.02)
	s.span(Vector3(-W + 0.10, 1.166, n + 0.030), Vector3(W - 0.10, 1.186, n + 0.075), RUBBER, 0.006)
	s.span(Vector3(-W + 0.10, TOP - 0.036, n + 0.030), Vector3(W - 0.10, TOP - 0.014, n + 0.075), RUBBER, 0.006)
	s.box(Vector3(0, 2.62, n + 0.10), Vector3(W - 0.02, 0.24, 0.10), "trim", 0.06)
	s.box(Vector3(0, 2.62, n - 0.0005), Vector3(W - 0.16, 0.155, 0.002), "screen", 0.0)
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(0, 2.62 + e * 0.160, n - 0.001), Vector3(W - 0.15, 0.007, 0.004), RUBBER, 0.002)
	s.span(Vector3(-0.018, 1.15, n + 0.025), Vector3(0.018, TOP, n + 0.085), "trim", 0.012)
	for k: float in [-1.0, 1.0]:
		# The corner post goes round from the windshield to the side window.
		s.span(Vector3(minf(k * (W - 0.115), k * (W - 0.004)), 1.12, n + 0.020), Vector3(maxf(k * (W - 0.115), k * (W - 0.004)), TOP + 0.03, n + 0.180), "trim", 0.045)
	# The lamps in their dark frames, each in a bright ring, and a plate.
	for k: float in [-1.0, 1.0]:
		s.box(Vector3(k * 0.975, 0.835, n - 0.001), Vector3(0.180, 0.095, 0.006), "black", 0.005)
		for x: float in [0.89, 1.06]:
			s.turned(Vector3(k * x, 0.835, n - 0.006), Vector3.FORWARD, [Vector2(0.080, 0.0), Vector2(0.079, 0.010), Vector2(0.073, 0.012), Vector2(0.066, 0.002)], "chrome", 24)
		s.box(Vector3(k * 1.16, 0.98, n - 0.0005), Vector3(0.080, 0.050, 0.004), "black", 0.003)
	s.box(Vector3(0, 0.50, n - 0.083), Vector3(0.152, 0.076, 0.004), "white", 0.002)
	Fittings.words(s, Vector3(0, 0.495, n - 0.0878), Vector3.FORWARD, "BUS 206", 0.060, "#1c3f7a:0.5", 0.27)
	Fittings.words(s, Vector3(0, 0.560, n - 0.0878), Vector3.FORWARD, "TRANSIT", 0.014, "#1c3f7a:0.5")


static func _back(s: FineSolid, q: Dictionary, body: String) -> void:
	var l: float = q.l
	s.box(Vector3(0, 1.45, l - 0.05), Vector3(W - 0.01, 1.15, 0.05), body, 0.04)
	s.box(Vector3(0, 0.45, l + 0.01), Vector3(W, 0.15, 0.09), "trim", 0.06)
	s.box(Vector3(0, 0.49, l + 0.101), Vector3(W - 0.14, 0.026, 0.006), RUBBER, 0.005)
	# The door of the engine: a grille in a frame, two latches and its hinges, with a second flap under the sign.
	s.span(Vector3(-1.00, 0.66, l - 0.01), Vector3(1.00, 1.34, l + 0.004), "#0a0b0c:0.9", 0.0)
	s.span(Vector3(-0.994, 0.666, l - 0.01), Vector3(0.994, 1.334, l + 0.008), body, 0.003)
	s.span(Vector3(-0.90, 0.72, l - 0.01), Vector3(0.90, 1.28, l + 0.0085), "#0c0d0e:0.9", 0.0)
	for i in 11:
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3(0, 0.755 + i * 0.049, l + 0.012)), Vector3(0.885, 0.018, 0.003), "grey", 0.0)
	for x: float in [-0.45, 0.0, 0.45]:
		s.box(Vector3(x, 1.0, l + 0.022), Vector3(0.008, 0.285, 0.005), "grey", 0.002)
	for x: float in [-0.949, 0.949]:
		Fittings.latch(s, Vector3(x, 0.98, l + 0.010), Vector3.BACK, 0.030)
	for x: float in [-0.70, 0.70]:
		s.rod(Vector3(x - 0.06, 1.345, l + 0.010), Vector3(x + 0.06, 1.345, l + 0.010), 0.011, STEEL, 8)
	s.box(Vector3(0, 2.14, l + 0.002), Vector3(0.66, 0.20, 0.008), RUBBER, 0.006)
	s.span(Vector3(-0.62, 1.98, l + 0.002), Vector3(0.62, 2.30, l + 0.012), "screen", 0.0)
	s.level = FineSolid.NEAR
	for y: float in [1.86, 2.44]:
		s.box(Vector3(0, y, l + 0.0004), Vector3(1.05, 0.0018, 0.0008), "#1a1c1d:0.8", 0.0)
	s.level = FineSolid.ALL
	for k: float in [-1.0, 1.0]:
		s.box(Vector3(k * 1.12, 1.44, l + 0.002), Vector3(0.090, 0.285, 0.006), "black", 0.005)
		for y: float in [1.26, 1.44, 1.62]:
			s.turned(Vector3(k * 1.12, y, l + 0.007), Vector3.BACK, [Vector2(0.078, 0.0), Vector2(0.076, 0.008), Vector2(0.070, 0.009), Vector2(0.066, 0.002)], "#2a2b2e:0.4", 22)
		s.box(Vector3(k * 1.12, 0.70, l + 0.004), Vector3(0.035, 0.022, 0.005), "#8a0f0c:0.2", 0.004)
	s.box(Vector3(-0.60, 1.53, l + 0.004), Vector3(0.170, 0.094, 0.006), "black", 0.004)
	s.box(Vector3(-0.60, 1.53, l + 0.010), Vector3(0.152, 0.076, 0.004), "white", 0.002)
	Fittings.words(s, Vector3(-0.60, 1.525, l + 0.0148), Vector3.BACK, "BUS 206", 0.060, "#1c3f7a:0.5", 0.27)
	Fittings.plate(s, Vector3(0.45, 1.56, l + 0.002), Vector3.BACK, Vector2(0.36, 0.085), "#e2a512:0.5:0.0:0.6", [["THIS BUS STOPS OFTEN", 0.040, 0.030, INK], ["PLEASE LEAVE US SOME ROOM", 0.028, -0.034, INK]])
	# The pipe, high up at the corner.
	s.rod(Vector3(-0.95, 2.95, l - 0.20), Vector3(-0.95, 3.12, l - 0.16), 0.055, "#4a4744:0.6:0.5:1.0", 14)


static func _glass(s: FineSolid, q: Dictionary) -> void:
	var n := -float(q.l)
	for k: float in [-1.0, 1.0]:
		for p: Array in _panes(q, k):
			s.span(Vector3(minf(k * (W - 0.030), k * (W - 0.018)), BELT, p[0]), Vector3(maxf(k * (W - 0.030), k * (W - 0.018)), TOP, p[1]), "screen", 0.0)
	s.span(Vector3(-W + 0.09, 1.16, n + 0.05), Vector3(W - 0.09, TOP, n + 0.062), "screen", 0.0)
	# The pane beside the driver's shoulder.
	s.span(Vector3(-0.98, 1.53, n + 1.980), Vector3(-0.44, 2.10, n + 1.988), "screen", 0.0)


# ---------------------------------------------------------------- inside

static func _room(s: FineSolid, q: Dictionary) -> void:
	var l: float = q.l
	var n := -l
	var ax := [float(q.front), float(q.rear)]
	var step: float = q.step
	var d := doors(q)
	var mid := (FLOOR + HIGH) / 2.0
	# The floor: low to the back door and beyond, then up two steps over the axle and the engine. The aisle is ribbed.
	s.span(Vector3(-W + 0.05, 0.31, n + 0.10), Vector3(W - 0.05, FLOOR, step - 0.30), DECK, 0.0)
	s.span(Vector3(-W + 0.05, 0.31, step - 0.30), Vector3(W - 0.05, mid, step), DECK, 0.0)
	s.span(Vector3(-W + 0.05, 0.60, step), Vector3(W - 0.05, HIGH, l - 0.10), DECK, 0.0)
	for a: Array in [[FLOOR, n + 2.05, step - 0.34], [HIGH, step + 0.06, l - 0.66]]:
		s.span(Vector3(-0.27, a[0], a[1]), Vector3(0.27, a[0] + 0.002, a[2]), "#34383c:0.88:0.0:0.6", 0.0)
		s.level = FineSolid.NEAR
		for i in 17:
			s.span(Vector3(-0.258 + i * 0.032, a[0] + 0.002, a[1]), Vector3(-0.246 + i * 0.032, a[0] + 0.0045, a[2]), "#3f4448:0.85:0.0:0.6", 0.0)
		s.level = FineSolid.ALL
	for y: float in [mid, HIGH]:
		var z := step - (0.31 if y < HIGH - 0.01 else 0.01)
		s.span(Vector3(-0.45, y - 0.034, z), Vector3(0.45, y + 0.004, z + 0.045), RAIL, 0.003)
		s.level = FineSolid.NEAR
		for i in 3:
			s.span(Vector3(-0.44, y + 0.004, z + 0.008 + i * 0.012), Vector3(0.44, y + 0.0055, z + 0.014 + i * 0.012), "#8d6a0c:0.8", 0.0)
		s.level = FineSolid.ALL
		s.span(Vector3(-0.45, y - 0.215, z + 0.008), Vector3(0.45, y - 0.034, z + 0.012), "#7e8284:0.45:0.5:0.6", 0.0)
	for z: Array in d:
		s.span(Vector3(W - 0.115, FLOOR - 0.01, z[0]), Vector3(W - 0.045, FLOOR + 0.004, z[1]), RAIL, 0.0)
		s.level = FineSolid.NEAR
		for i in 4:
			s.span(Vector3(W - 0.108 + i * 0.016, FLOOR + 0.004, z[0] + 0.02), Vector3(W - 0.101 + i * 0.016, FLOOR + 0.006, z[1] - 0.02), "#8d6a0c:0.8", 0.0)
		s.level = FineSolid.ALL
	_walls(s, q)
	for k: float in [-1.0, 1.0]:
		# The boxes over the wheels, hollow for the wells.
		for b: Array in [[ax[0], FLOOR], [ax[1], HIGH]]:
			var x := Vector2(minf(k * (W - 0.055), k * 0.78), maxf(k * (W - 0.055), k * 0.78))
			s.span(Vector3(minf(k * 0.78, k * 0.80), b[1], b[0] - 0.67), Vector3(maxf(k * 0.78, k * 0.80), 1.17, b[0] + 0.67), PANEL, 0.009)
			s.span(Vector3(x.x, 1.150, b[0] - 0.67), Vector3(x.y, 1.17, b[0] + 0.67), PANEL, 0.009)
			for e: float in [-1.0, 1.0]:
				s.span(Vector3(x.x, b[1], b[0] + e * 0.66 - 0.01), Vector3(x.y, 1.17, b[0] + e * 0.66 + 0.01), PANEL, 0.009)
			s.box(Vector3(k * 0.779, 1.171, b[0]), Vector3(0.012, 0.004, 0.665), EDGE, 0.003)
		s.span(Vector3(minf(k * 0.779, k * 0.783), FLOOR, ax[0] - 0.60), Vector3(maxf(k * 0.779, k * 0.783), FLOOR + 0.12, ax[0] + 0.60), EDGE, 0.0)
	# The shelf over the engine, with its hatch.
	s.span(Vector3(-W + 0.05, HIGH, l - 0.62), Vector3(W - 0.05, HIGH + 0.42, l - 0.10), PANEL, 0.03)
	s.box(Vector3(0, HIGH + 0.21, l - 0.6215), Vector3(0.40, 0.15, 0.003), PANEL, 0.002)
	for x: float in [-0.33, 0.33]:
		s.turned(Vector3(x, HIGH + 0.30, l - 0.624), Vector3.FORWARD, [Vector2(0.013, 0.0), Vector2(0.011, 0.003), Vector2(0.0, 0.003)], "chrome", 10)
	# The inside of the front, below the windshield.
	s.span(Vector3(-0.02, FLOOR, n + 0.122), Vector3(W - 0.06, 1.105, n + 0.136), PANEL, 0.004)
	s.span(Vector3(-0.02, FLOOR + 0.02, n + 0.134), Vector3(W - 0.06, FLOOR + 0.13, n + 0.139), EDGE, 0.0)
	_cab(s, n)
	for a: Array in seats(q):
		_seat(s, a[0], a[1])
	# The wheelchair's place: a rail, a padded board to lean on, belts on their reels.
	var a: float = float(q.front) + 0.95
	s.rod(Vector3(-W + 0.10, FLOOR + 0.78, a - 0.25), Vector3(-W + 0.10, FLOOR + 0.78, a + 0.86), 0.016, RAIL, 10)
	for z: float in [a - 0.20, a + 0.30, a + 0.80]:
		s.rod(Vector3(-W + 0.055, FLOOR + 0.78, z), Vector3(-W + 0.10, FLOOR + 0.78, z), 0.010, RAIL, 8)
	s.span(Vector3(-1.18, FLOOR + 0.2, a + 0.86), Vector3(-0.55, 1.45, a + 0.90), SHELL, 0.015)
	s.box(Vector3(-0.865, 1.10, a + 0.848), Vector3(0.25, 0.27, 0.016), CLOTH, 0.014)
	for x: float in [-1.10, -0.63]:
		s.rod(Vector3(x, FLOOR, a + 0.88), Vector3(x, FLOOR + 0.22, a + 0.88), 0.018, "steel", 10)
	Fittings.roll(s, Vector3(-W + 0.085, FLOOR + 0.50, a + 0.55), Vector3.RIGHT, 0.045, 0.020, "#2b3a55:0.85")
	Fittings.strap(s, [Vector3(-W + 0.085, FLOOR + 0.46, a + 0.55), Vector3(-W + 0.085, FLOOR + 0.12, a + 0.50)], Vector3.RIGHT, 0.020, "#2b3a55:0.85")
	Fittings.plate(s, Vector3(-W + 0.066, FLOOR + 0.64, a + 0.15), Vector3.RIGHT, Vector2(0.20, 0.055), "blue", [["PLEASE GIVE UP THIS PLACE", 0.024, 0.018, PAPER], ["FOR A WHEELCHAIR", 0.024, -0.020, PAPER]])
	_rails(s, q)
	# A fire extinguisher behind the driver, in its bracket.
	var e := Vector3(-0.55, FLOOR + 0.14, n + 2.12)
	s.turned(e, Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.058, 0.0), Vector2(0.065, 0.010), Vector2(0.065, 0.33), Vector2(0.050, 0.372), Vector2(0.022, 0.39), Vector2(0.020, 0.41), Vector2(0.0, 0.41)], "#b3130d:0.28:0.0:0.4", 20)
	s.box(e + Vector3(0, 0.43, 0), Vector3(0.016, 0.022, 0.016), "chrome", 0.004)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.25), e + Vector3(0, 0.465, 0.02)), Vector3(0.009, 0.004, 0.050), "black", 0.003)
	s.turned(e + Vector3(0.018, 0.435, 0), Vector3.RIGHT, [Vector2(0.016, 0.0), Vector2(0.016, 0.006), Vector2(0.0, 0.007)], "white", 12)
	s.tube([e + Vector3(-0.01, 0.43, 0.01), e + Vector3(-0.07, 0.40, 0.03), e + Vector3(-0.078, 0.25, 0.03), e + Vector3(-0.070, 0.12, 0.03)], [0.006, 0.006, 0.007, 0.012], "black", 8)
	Fittings.plate(s, e + Vector3(0, 0.20, 0.0665), Vector3.BACK, Vector2(0.034, 0.060), PAPER, [["FIRE", 0.016, 0.030, "red"], ["PULL THE PIN", 0.008, 0.004, INK], ["AIM LOW", 0.008, -0.014, INK], ["SQUEEZE", 0.008, -0.032, INK]])
	s.box(e + Vector3(0, 0.27, 0), Vector3(0.068, 0.010, 0.068), STEEL, 0.004)


## Panels under the windows with bright strips over their joints, sills, a heater along the floor, and above the windows
## a slanted board with cards in it, up to the ceiling with its hatches and speakers.
static func _walls(s: FineSolid, q: Dictionary) -> void:
	var l: float = q.l
	var n := -l
	var ax := [float(q.front), float(q.rear)]
	var step: float = q.step
	var ads := [["#17505f:0.5", "HOLD ON, WE STOP OFTEN", PAPER], ["#d8a21c:0.5", "ONE FARE, TWO HOURS, ANY BUS", INK], ["#8d2d20:0.5", "SEE SOMETHING ODD? TELL THE DRIVER", PAPER], ["#e4e3dc:0.5", "LOST AND FOUND: ASK AT THE GARAGE", "#17505f:0.5"], ["#2d6a3c:0.5", "PLEASE LET PEOPLE OFF FIRST", PAPER]]
	var card := 0
	for k: float in [-1.0, 1.0]:
		var o := Vector3(-k, 0, 0)
		var x0 := k * (W - 0.046)
		var x1 := k * (W - 0.062)
		for z: Array in _gaps(q, k):
			for p: Vector2 in _clear(z[0] + 0.02, z[1] - 0.05, ax, 0.60):
				s.span(Vector3(minf(x0, x1), FLOOR, p.x), Vector3(maxf(x0, x1), BELT + 0.004, p.y), PANEL, 0.0)
			s.span(Vector3(minf(x0, k * (W - 0.080)), BELT - 0.012, z[0] + 0.02), Vector3(maxf(x0, k * (W - 0.080)), BELT + 0.010, minf(z[1], l - 0.10)), EDGE, 0.004)
			# A heater under a grille along the foot of the wall.
			for p: Vector2 in _clear(maxf(z[0] + 0.1, n + 2.1 if k < 0.0 else z[0] + 0.1), minf(z[1] - 0.1, step - 0.35), ax, 0.68):
				if p.y - p.x < 0.4:
					continue
				s.span(Vector3(minf(x1, k * (W - 0.125)), FLOOR + 0.02, p.x), Vector3(maxf(x1, k * (W - 0.125)), FLOOR + 0.15, p.y), "#8b8f91:0.42:0.55:0.5", 0.010)
				s.level = FineSolid.NEAR
				for i in int((p.y - p.x) / 0.04) - 1:
					s.box(Vector3(k * (W - 0.1255), FLOOR + 0.085, p.x + 0.04 + i * 0.04), Vector3(0.0008, 0.040, 0.008), "#0c0d0e:0.9", 0.0)
				s.level = FineSolid.ALL
		# The wall behind the last window.
		s.span(Vector3(minf(x0, x1), BELT, l - 1.25), Vector3(maxf(x0, x1), CEILING, l - 0.10), PANEL, 0.0)
		for p: Array in _panes(q, k):
			# A cover on the post between two windows, and strips over the joints below it.
			s.span(Vector3(minf(k * (W - 0.052), k * (W - 0.070)), BELT, p[1] - 0.038), Vector3(maxf(k * (W - 0.052), k * (W - 0.070)), CEILING, p[1] + 0.038), PANEL, 0.006)
			if absf(float(p[1]) - float(ax[0])) > 0.70 and absf(float(p[1]) - float(ax[1])) > 0.70:
				s.box(Vector3(k * (W - 0.063), (FLOOR + BELT) / 2.0, p[1] - 0.02), Vector3(0.0015, (BELT - FLOOR) / 2.0 - 0.01, 0.012), EDGE, 0.0)
			if p[1] - p[0] > 0.8:
				# The latch of the slider, and the red bar that lets the whole window out.
				s.box(Vector3(k * (W - 0.049), 2.056, (p[0] + p[1]) / 2.0), Vector3(0.010, 0.012, 0.035), "black", 0.004)
				s.box(Vector3(k * (W - 0.072), BELT + 0.028, (p[0] + p[1]) / 2.0), Vector3(0.007, 0.008, 0.13), "#c01c12:0.4", 0.005)
				Fittings.plate(s, Vector3(k * (W - 0.0805), BELT - 0.045, (p[0] + p[1]) / 2.0), o, Vector2(0.13, 0.018), "#c01c12:0.5", [["EMERGENCY EXIT  PULL THE RED BAR", 0.013, 0.0, PAPER]])
				s.box(Vector3(k * (W - 0.071), BELT - 0.045, (p[0] + p[1]) / 2.0), Vector3(0.009, 0.020, 0.132), "#c01c12:0.5", 0.002)
		# The slanted board over the windows. It begins behind the driver.
		var from := n + 2.05
		var a := Vector3(k * (W - 0.058), 2.235, from)
		var b := Vector3(k * (W - 0.205), CEILING, from)
		var out := Vector3(-k, -0.88, 0).normalized()
		var far := Vector3(0, 0, l - 0.10 - from)
		s.use(PANEL)
		s.quad(a, a + far, b + far, b, out)
		s.quad(a, b, Vector3(k * (W - 0.05), CEILING, from), a, Vector3.FORWARD)
		s.box(a + far / 2.0 + Vector3(-k * 0.002, -0.004, 0), Vector3(0.008, 0.006, far.z / 2.0), EDGE, 0.002)
		s.box(b + far / 2.0 + Vector3(-k * 0.004, -0.002, 0), Vector3(0.010, 0.006, far.z / 2.0), EDGE, 0.002)
		var many := int(far.z / 0.95)
		for i in many:
			var c: Array = ads[card % ads.size()]
			card += 1 if i % 3 != 2 else 2
			var p := (a + b) / 2.0 + Vector3(0, 0, (i + 0.5) * far.z / many) + out * 0.002
			var was := s.at
			s.at = Transform3D(Basis.looking_at(out, Vector3.UP), p)
			s.box(Vector3.ZERO, Vector3(0.36, 0.088, 0.0012), c[0], 0.0)
			s.text(c[2], c[1], 0.046, Vector3(0, 0, -0.0022), 0.66)
			s.at = was
	# The ceiling with its seams, the hatch and the speakers.
	s.span(Vector3(-W + 0.06, CEILING, n + 0.16), Vector3(W - 0.06, CEILING + 0.006, l - 0.10), "#b6b8b4:0.70:0.0:0.25", 0.0)
	s.span(Vector3(-W + 0.06, HIGH, l - 0.112), Vector3(W - 0.06, CEILING, l - 0.10), PANEL, 0.0)
	s.level = FineSolid.NEAR
	for i in int(l * 2.0 / 1.2) - 1:
		s.box(Vector3(0, CEILING - 0.0004, n + 1.4 + i * 1.2), Vector3(W - 0.22, 0.0008, 0.003), "#6d706e:0.8", 0.0)
	for z: float in [-l * 0.30, l * 0.20, l * 0.70]:
		for k: float in [-1.0, 1.0]:
			s.turned(Vector3(k * 0.30, CEILING, z), Vector3.DOWN, [Vector2(0.075, 0.0), Vector2(0.072, 0.006), Vector2(0.0, 0.006)], "#3c3f41:0.7", 18)
	s.level = FineSolid.ALL
	for z: float in [-l * 0.55, l * 0.62]:
		s.box(Vector3(0, CEILING - 0.008, z), Vector3(0.32, 0.012, 0.32), "#cfd0cb:0.6:0.0:0.2", 0.008)
		s.box(Vector3(0, CEILING - 0.030, z + 0.20), Vector3(0.10, 0.008, 0.012), "#c01c12:0.4", 0.005)
		var was := s.at
		s.at = Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, CEILING - 0.0205, z - 0.10))
		s.text("#c01c12:0.5", "EMERGENCY EXIT", 0.030, Vector3.ZERO, 0.40)
		s.at = was


static func _pole(s: FineSolid, x: float, z: float, y0: float, button := true) -> void:
	s.rod(Vector3(x, y0, z), Vector3(x, CEILING, z), 0.0165, RAIL, 12)
	for e: Array in [[y0, Vector3.UP], [CEILING, Vector3.DOWN]]:
		s.turned(Vector3(x, e[0], z), e[1], [Vector2(0.042, 0.0), Vector2(0.041, 0.006), Vector2(0.024, 0.010), Vector2(0.022, 0.030), Vector2(0.0165, 0.034)], RAIL, 14)
	if button:
		s.box(Vector3(x, y0 + 1.02, z), Vector3(0.027, 0.048, 0.030), "#c01c12:0.42", 0.010)
		s.turned(Vector3(x, y0 + 1.012, z - 0.030), Vector3.FORWARD, [Vector2(0.018, 0.0), Vector2(0.017, 0.006), Vector2(0.0, 0.008)], "#e9e6da:0.4", 14)
		Fittings.words(s, Vector3(x, y0 + 1.047, z - 0.0306), Vector3.FORWARD, "STOP", 0.013, PAPER)


static func _rails(s: FineSolid, q: Dictionary) -> void:
	var l: float = q.l
	var n := -l
	var d := doors(q)
	for k: float in [-1.0, 1.0]:
		var a := n + 2.05
		var b := l - 0.8
		s.tube([Vector3(k * 0.42, CEILING, a - 0.06), Vector3(k * 0.42, 2.22, a), Vector3(k * 0.42, 2.18, a + 0.05), Vector3(k * 0.42, 2.18, b - 0.05), Vector3(k * 0.42, 2.22, b), Vector3(k * 0.42, CEILING, b + 0.06)], 0.0155, RAIL, 10)
		var many := int((b - a) / 1.3)
		for i in many - 1:
			var z := lerpf(a, b, (i + 1.0) / many)
			s.rod(Vector3(k * 0.42, 2.18, z), Vector3(k * 0.42, CEILING, z), 0.011, RAIL, 8)
			s.turned(Vector3(k * 0.42, CEILING, z), Vector3.DOWN, [Vector2(0.034, 0.0), Vector2(0.032, 0.006), Vector2(0.011, 0.012)], RAIL, 12)
		# Loops to hold on to, where people stand.
		s.level = FineSolid.NEAR
		var z := float(q.front) + 0.70
		while z < float(q.step) - 0.4:
			s.box(Vector3(k * 0.42, 2.115, z), Vector3(0.003, 0.080, 0.014), "#2a2b2e:0.8", 0.002)
			var ring := []
			for i in 13:
				var t := TAU * i / 12.0
				ring.append(Vector3(k * 0.42, 1.985 - cos(t) * 0.052, z + sin(t) * (0.050 if cos(t) < 0.0 else 0.058)))
			s.tube(ring, 0.0065, "#e9e6da:0.4", 6, false)
			z += 0.52
		s.level = FineSolid.ALL
		# The cord to ask for a stop, from clip to clip under the slanted board.
		for p: Array in _panes(q, k):
			if p[0] > n + 1.9 or k > 0.0 and p[0] > n + 0.9:
				var x := k * (W - 0.085)
				s.tube(Fittings.hang(Vector3(x, 2.150, p[0]), Vector3(x, 2.150, p[1]), 0.045, 6), 0.0035, "#e8c01c:0.5", 5, false)
				s.level = FineSolid.NEAR
				s.box(Vector3(k * (W - 0.078), 2.150, p[1]), Vector3(0.010, 0.010, 0.008), STEEL, 0.003)
				s.level = FineSolid.ALL
	for z: float in [d[0][1] + 0.05, d[1][0] - 0.05, d[1][1] + 0.05]:
		var y := FLOOR if z < float(q.step) - 0.30 else ((FLOOR + HIGH) / 2.0 if z < float(q.step) else HIGH)
		_pole(s, 0.78, z, y)
		# A low screen between the door and the seats.
		s.tube([Vector3(0.78, y + 0.82, z), Vector3(W - 0.12, y + 0.82, z), Vector3(W - 0.075, y + 0.78, z)], 0.013, RAIL, 8)
		s.span(Vector3(0.81, y + 0.16, z - 0.005), Vector3(W - 0.085, y + 0.76, z + 0.005), SHELL, 0.004)
	_pole(s, -0.38, n + 2.05, FLOOR)


## One seat: a plastic shell with two pads in cloth, a grab handle on its shoulder and a foot of bent tube.
static func _seat(s: FineSolid, at: Vector3, yaw: float) -> void:
	var was := s.at
	s.at = Transform3D(Basis(Vector3.UP, yaw), at)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(0, 0.405, 0.0)), Vector3(0.215, 0.022, 0.215), SHELL, 0.018)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(0, 0.438, -0.012)), Vector3(0.190, 0.024, 0.185), CLOTH, 0.020)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.775, 0.245)), Vector3(0.217, 0.372, 0.020), SHELL, 0.018)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.800, 0.222)), Vector3(0.186, 0.315, 0.020), CLOTH, 0.018)
	s.level = FineSolid.NEAR
	# Piping round the pads, a darker field in the cloth, and the pan's lip behind.
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.800, 0.222)).translated_local(Vector3(0, 0.02, -0.0202)), Vector3(0.120, 0.235, 0.0006), "#286672:0.92:0.0:0.4", 0.0)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(0, 0.438, -0.012)).translated_local(Vector3(0, 0.0242, 0.0)), Vector3(0.120, 0.0006, 0.150), "#286672:0.92:0.0:0.4", 0.0)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.775, 0.245)).translated_local(Vector3(0, -0.02, 0.0204)), Vector3(0.165, 0.270, 0.0010), "#4e5357:0.6:0.0:0.4", 0.0)
	for e: float in [-1.0, 1.0]:
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(e * 0.203, 0.430, 0.0)), Vector3(0.010, 0.016, 0.200), SHELL, 0.008)
	s.level = FineSolid.ALL
	if yaw == 0.0:
		s.rod(Vector3(0.0, 0.02, 0.10), Vector3(0.0, 0.385, 0.03), 0.024, STEEL, 12)
		s.turned(Vector3(0.0, 0.0, 0.10), Vector3.UP, [Vector2(0.060, 0.0), Vector2(0.058, 0.010), Vector2(0.030, 0.016), Vector2(0.024, 0.040)], STEEL, 14)
		s.box(Vector3(0.0, 0.375, 0.0), Vector3(0.195, 0.012, 0.030), "frame", 0.005)
		var o := signf(at.x)
		# The handle is on the side of the aisle.
		s.tube([Vector3(-o * 0.205, 0.98, 0.262), Vector3(-o * 0.205, 1.150, 0.282), Vector3(-o * 0.170, 1.195, 0.288), Vector3(-o * 0.060, 1.195, 0.288), Vector3(-o * 0.030, 1.130, 0.280)], 0.0125, RAIL, 8)
	else:
		# Those that fold up hang on the wall.
		s.box(Vector3(0.0, 0.36, 0.17), Vector3(0.150, 0.030, 0.035), "frame", 0.010)
		for e: float in [-1.0, 1.0]:
			s.tube([Vector3(e * 0.14, 0.375, 0.17), Vector3(e * 0.14, 0.385, -0.10)], 0.010, STEEL, 8)
	s.at = was


## The driver's place: a platform, the dash, the seat, the wall behind with a window in it, the pedals and the farebox.
static func _cab(s: FineSolid, n: float) -> void:
	s.span(Vector3(-W + 0.05, FLOOR, n + 0.12), Vector3(-0.38, FLOOR + 0.14, n + 1.95), "#2c2f32:0.88:0.0:0.6", 0.02)
	s.span(Vector3(-0.386, FLOOR + 0.112, n + 0.70), Vector3(-0.374, FLOOR + 0.142, n + 1.95), RAIL, 0.003)
	s.level = FineSolid.NEAR
	for i in 12:
		s.span(Vector3(-1.02, FLOOR + 0.14, n + 0.62 + i * 0.05), Vector3(-0.46, FLOOR + 0.143, n + 0.64 + i * 0.05), "#3a3e42:0.85:0.0:0.6", 0.0)
	s.level = FineSolid.ALL
	s.box(Vector3(-0.62, 0.98, n + 0.36), Vector3(0.62, 0.17, 0.24), "dash", 0.05, 2)
	s.box(Vector3(-0.62, 1.147, n + 0.30), Vector3(0.60, 0.006, 0.16), "#303236:0.92:0.0:0.4", 0.004)
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(-0.74, 1.17, n + 0.47)), Vector3(0.34, 0.09, 0.05), "trim", 0.03)
	# Vents along the foot of the windshield.
	s.level = FineSolid.NEAR
	for i in 26:
		s.box(Vector3(-1.17 + i * 0.044, 1.1535, n + 0.185), Vector3(0.015, 0.0008, 0.022), "#07080a:0.95", 0.0)
	s.level = FineSolid.ALL
	# The column with its boot and two stalks.
	s.tube([Vector3(-0.74, 0.60, n + 0.45), Vector3(-0.74, 1.10, n + 0.80)], 0.036, "trim", 12)
	s.tube([Vector3(-0.74, 0.86, n + 0.632), Vector3(-0.74, 1.07, n + 0.779)], [0.055, 0.050], "dash", 14)
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(-0.74, 1.055, n + 0.785), Vector3(-0.74 + e * 0.13, 1.085, n + 0.775), Vector3(-0.74 + e * 0.175, 1.100, n + 0.780)], [0.007, 0.007, 0.011], "black", 8)
	# Pedals: the brake wide and flat, the gas long.
	for p: Array in [[-0.60, 0.030, 0.095, 0.62], [-0.78, 0.050, 0.050, 0.60]]:
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(p[0], FLOOR + 0.215, n + p[3])), Vector3(p[1], 0.008, p[2]), RUBBER, 0.005)
		s.rod(Vector3(p[0], FLOOR + 0.14, n + p[3] - 0.06), Vector3(p[0], FLOOR + 0.20, n + p[3] - 0.01), 0.010, STEEL, 8)
		s.level = FineSolid.NEAR
		for i in 5:
			s.box(Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(p[0], FLOOR + 0.215, n + p[3])).translated_local(Vector3(0, 0.009, (i - 2) * p[2] * 0.36)), Vector3(p[1] * 0.85, 0.0018, 0.004), "#2b2b2d:0.8", 0.0)
		s.level = FineSolid.ALL
	TrashModels._seat(s, -0.74, FLOOR + 0.60, n + 1.42)
	# Air under the seat: a bellows on its foot.
	for i in 3:
		s.turned(Vector3(-0.74, FLOOR + 0.17 + i * 0.045, n + 1.42), Vector3.UP, [Vector2(0.085, 0.0), Vector2(0.105, 0.020), Vector2(0.085, 0.042)], "black", 18)
	# The wall behind: a frame with a window from the shoulder up, a coat hook and a card for the day.
	s.span(Vector3(-W + 0.06, FLOOR + 0.1, n + 1.965), Vector3(-0.40, 1.52, n + 2.000), PANEL, 0.01)
	for q: Array in [[Vector3(-0.985, 1.51, 0), Vector3(-0.965, 2.13, 0)], [Vector3(-0.435, 1.51, 0), Vector3(-0.405, 2.13, 0)], [Vector3(-0.985, 2.10, 0), Vector3(-0.405, 2.13, 0)], [Vector3(-0.985, 1.51, 0), Vector3(-0.405, 1.54, 0)]]:
		s.span((q[0] as Vector3) + Vector3(0, 0, n + 1.968), (q[1] as Vector3) + Vector3(0, 0, n + 2.000), "trim", 0.006)
	s.span(Vector3(-W + 0.06, 1.51, n + 1.968), Vector3(-0.985, 2.13, n + 2.000), PANEL, 0.006)
	Fittings.plate(s, Vector3(-0.82, 1.30, n + 2.002), Vector3.BACK, Vector2(0.17, 0.11), PAPER, [["EXACT FARE PLEASE", 0.026, 0.062, "#17505f:0.5"], ["THE DRIVER HAS NO CHANGE", 0.017, 0.016, INK], ["STAND BEHIND THE LINE", 0.017, -0.022, INK], ["WHILE THE BUS IS MOVING", 0.017, -0.055, INK]])
	# The side console, soft on top, with a cup and its tray, and the wall below it.
	s.box(Vector3(-W + 0.14, 1.02, n + 1.10), Vector3(0.08, 0.05, 0.42), "dash", 0.024, 2)
	s.span(Vector3(-W + 0.05, FLOOR, n + 0.6), Vector3(-W + 0.10, BELT, n + 1.95), "dash", 0.008)
	s.box(Vector3(-W + 0.16, 0.995, n + 1.74), Vector3(0.075, 0.010, 0.10), "trim", 0.008)
	s.turned(Vector3(-W + 0.165, 1.004, n + 1.74), Vector3.UP, [Vector2(0.026, 0.0), Vector2(0.036, 0.095), Vector2(0.038, 0.098), Vector2(0.037, 0.104), Vector2(0.024, 0.107), Vector2(0.0, 0.107)], "#e7e2d6:0.7", 18)
	s.turned(Vector3(-W + 0.165, 1.030, n + 1.74), Vector3.UP, [Vector2(0.0302, 0.0), Vector2(0.0345, 0.040)], "#7a5636:0.9", 18)
	# Over the windshield: a board with a shade rolled up under it, two small fans' worth of vents, and the round mirror
	# that shows who stands in the aisle.
	s.span(Vector3(-W + 0.07, 2.375, n + 0.10), Vector3(W - 0.07, CEILING + 0.02, n + 0.42), "#3b3e42:0.8:0.0:0.3", 0.02)
	s.span(Vector3(-W + 0.10, 2.440, n + 0.205), Vector3(W - 0.10, 2.66, n + 0.212), "#1b1d1f:0.7", 0.0)
	s.rod(Vector3(-1.13, 2.352, n + 0.150), Vector3(-0.08, 2.352, n + 0.150), 0.022, "#1f2123:0.8", 12)
	s.span(Vector3(-1.12, 2.300, n + 0.1475), Vector3(-0.09, 2.352, n + 0.1495), "#17181a:0.85", 0.0)
	s.rod(Vector3(-1.13, 2.300, n + 0.1485), Vector3(-0.08, 2.300, n + 0.1485), 0.007, STEEL, 8)
	s.rod(Vector3(-0.22, 2.38, n + 0.36), Vector3(-0.22, 2.31, n + 0.34), 0.008, "trim", 8)
	s.turned(Vector3(-0.22, 2.235, n + 0.335), Vector3(-0.28, -0.12, 0.95).normalized(), [Vector2(0.0, -0.022), Vector2(0.070, -0.016), Vector2(0.096, -0.004), Vector2(0.098, 0.003), Vector2(0.092, 0.005)], "trim", 24)
	s.turned(Vector3(-0.22, 2.235, n + 0.335), Vector3(-0.28, -0.12, 0.95).normalized(), [Vector2(0.092, 0.004), Vector2(0.075, 0.011), Vector2(0.050, 0.017), Vector2(0.025, 0.020), Vector2(0.0, 0.021)], "mirror", 24)
	# Covers on the corner posts, as thick as they have to be.
	for k: float in [-1.0, 1.0]:
		s.span(Vector3(minf(k * (W - 0.125), k * (W - 0.060)), 1.12, n + 0.085), Vector3(maxf(k * (W - 0.125), k * (W - 0.060)), 2.40, n + 0.190), "#4a4d51:0.8:0.0:0.3", 0.025)
	_farebox(s, Vector3(-0.12, FLOOR, n + 1.05))


## A slim foot, a cabinet with a window over the coins, a slot for bills, and a plate for cards with its waves on it.
static func _farebox(s: FineSolid, f: Vector3) -> void:
	var z := -0.28
	s.box(f + Vector3(0, 0.010, z), Vector3(0.115, 0.010, 0.120), STEEL, 0.006)
	for x: float in [-0.09, 0.09]:
		for y: float in [-0.095, 0.095]:
			s.bolt(f + Vector3(x, 0.020, z + y), Vector3.UP, 0.009)
	s.box(f + Vector3(0, 0.36, z), Vector3(0.070, 0.35, 0.080), "#7f8386:0.36:0.7:0.6", 0.014)
	s.box(f + Vector3(0, 0.36, z + 0.0805), Vector3(0.052, 0.20, 0.0015), "#8b8f92:0.36:0.7:0.6", 0.0012)
	s.turned(f + Vector3(0.030, 0.40, z + 0.082), Vector3.BACK, [Vector2(0.012, 0.0), Vector2(0.011, 0.006), Vector2(0.0, 0.006)], "chrome", 12)
	s.box(f + Vector3(0, 0.80, z), Vector3(0.098, 0.115, 0.110), "#2a2d31:0.5:0.0:0.4", 0.020)
	s.box(f + Vector3(0, 0.945, z), Vector3(0.104, 0.030, 0.116), "#7f8386:0.34:0.75:0.5", 0.012)
	# The clear bowl the coins go into.
	s.box(f + Vector3(-0.030, 0.985, z - 0.045), Vector3(0.050, 0.022, 0.050), "#93a2a8:0.12:0.2:0.1", 0.010)
	s.turned(f + Vector3(-0.030, 1.003, z - 0.045), Vector3.UP, [Vector2(0.040, 0.0), Vector2(0.036, 0.007), Vector2(0.024, 0.003), Vector2(0.0, 0.001)], "chrome", 18)
	# For the rider: a screen, the slot for bills, and the card plate, tipped toward the door.
	s.box(f + Vector3(0.0985, 0.845, z), Vector3(0.0015, 0.030, 0.075), "screen", 0.0)
	Fittings.words(s, f + Vector3(0.1008, 0.852, z), Vector3.RIGHT, "PAY HERE", 0.020, "#8fe0a0:0.4")
	Fittings.words(s, f + Vector3(0.1008, 0.828, z), Vector3.RIGHT, "CARD, COINS OR BILLS", 0.009, "#8fe0a0:0.4", 0.14)
	s.box(f + Vector3(0.100, 0.775, z), Vector3(0.006, 0.010, 0.048), "black", 0.004)
	s.box(f + Vector3(0.1062, 0.775, z), Vector3(0.0006, 0.0025, 0.040), "#030303:0.9", 0.0)
	Fittings.words(s, f + Vector3(0.0986, 0.752, z), Vector3.RIGHT, "BILLS FACE UP", 0.009, PAPER)
	var on := Transform3D(Basis(Vector3.BACK, -0.45), f + Vector3(0.070, 1.030, z + 0.050))
	s.box(on.translated_local(Vector3(0, -0.018, 0)), Vector3(0.056, 0.014, 0.060), "black", 0.010)
	s.box(on, Vector3(0.050, 0.005, 0.054), "#1f5fa8:0.30", 0.004)
	var was := s.at
	s.at = s.at * on * Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.0054, 0))
	s.level = FineSolid.NEAR
	for i in 3:
		var arc := []
		for j in 7:
			var a := lerpf(-0.75, 0.75, j / 6.0)
			arc.append(Vector3(sin(a) * (0.012 + i * 0.010), -0.012 + cos(a) * (0.012 + i * 0.010), 0.0))
		s.tube(arc, 0.0016, "decal", 4)
	s.level = FineSolid.ALL
	s.at = was
	# For the driver: a small display and four keys on the other side.
	s.box(f + Vector3(-0.0985, 0.845, z + 0.01), Vector3(0.0015, 0.024, 0.060), "#0d1a14:0.3", 0.0)
	Fittings.words(s, f + Vector3(-0.1008, 0.845, z + 0.01), Vector3.LEFT, "READY", 0.018, "#7fe08a:0.4")
	for i in 4:
		s.box(f + Vector3(-0.100, 0.785, z - 0.035 + i * 0.030), Vector3(0.004, 0.009, 0.010), ["#c8331f:0.5", "grey", "grey", "#2d8a45:0.5"][i], 0.003)


# ---------------------------------------------------------------- what moves

## A leaf of a door, from its hinge `x` metres along Z to the middle.
static func _leaf(s: FineSolid, x: float) -> void:
	var o := signf(x)
	var b := func(z0: float, z1: float, y0: float, y1: float, t: float, what: String, r: float) -> void:
		s.span(Vector3(-t, y0, minf(z0, z1)), Vector3(t, y1, maxf(z0, z1)), what, r)
	const ALU := "#3a3d41:0.42:0.5:0.6"
	b.call(0.01 * o, x, FLOOR + 0.02, FLOOR + 0.20, 0.020, ALU, 0.004)
	b.call(0.01 * o, x, 2.27, 2.35, 0.020, ALU, 0.004)
	b.call(0.0, 0.055 * o, FLOOR + 0.02, 2.35, 0.021, ALU, 0.006)
	b.call(x - 0.070 * o, x - 0.018 * o, FLOOR + 0.02, 2.35, 0.021, ALU, 0.006)
	b.call(x - 0.020 * o, x, FLOOR + 0.02, 2.35, 0.017, RUBBER, 0.012)
	b.call(0.05 * o, x - 0.06 * o, FLOOR + 0.004, FLOOR + 0.024, 0.008, RUBBER, 0.0)
	# Rubber round the glass.
	for y: Array in [[FLOOR + 0.195, FLOOR + 0.212], [2.258, 2.275]]:
		b.call(0.05 * o, x - 0.065 * o, y[0], y[1], 0.014, RUBBER, 0.003)
	for z: float in [0.056, absf(x) - 0.071]:
		b.call((z - 0.007) * o, (z + 0.007) * o, FLOOR + 0.20, 2.27, 0.014, RUBBER, 0.003)
	# A scuff plate below, and the bar to hold, on two feet, inside.
	s.span(Vector3(-0.0225, FLOOR + 0.035, minf(0.06 * o, x - 0.08 * o)), Vector3(-0.0195, FLOOR + 0.17, maxf(0.06 * o, x - 0.08 * o)), EDGE, 0.0)
	s.tube([Vector3(-0.018, 0.93, x * 0.74), Vector3(-0.062, 0.95, x * 0.74), Vector3(-0.066, 0.98, x * 0.74), Vector3(-0.066, 1.52, x * 0.62), Vector3(-0.062, 1.55, x * 0.61), Vector3(-0.018, 1.57, x * 0.61)], 0.0125, RAIL, 10)
	# Arms at the top and the foot, on the post it turns with.
	s.rod(Vector3(-0.030, FLOOR + 0.02, 0.012 * o), Vector3(-0.030, 2.37, 0.012 * o), 0.014, STEEL, 10)
	for y: float in [FLOOR + 0.10, 2.31]:
		s.box(Vector3(-0.030, y, 0.10 * o), Vector3(0.012, 0.014, 0.09), STEEL, 0.004)
	Fittings.plate(s, Vector3(-0.0232, 2.31, x * 0.55), Vector3.LEFT, Vector2(0.10, 0.022), "#c01c12:0.5", [["WATCH YOUR STEP", 0.017, 0.0, PAPER]])


static func _ramp(s: FineSolid) -> void:
	s.span(Vector3(0.0, 0.0, -0.42), Vector3(1.15, 0.022, 0.42), "#5d6164:0.85:0.2", 0.004)
	s.span(Vector3(0.06, 0.022, -0.385), Vector3(1.08, 0.0232, 0.385), "#2b2c2e:0.97:0.0:0.8", 0.0)
	s.level = FineSolid.NEAR
	for i in 13:
		s.span(Vector3(0.09 + i * 0.075, 0.0232, -0.375), Vector3(0.098 + i * 0.075, 0.0255, 0.375), "#55595c:0.6:0.5:0.8", 0.0)
	s.level = FineSolid.ALL
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(0.02, -0.004, minf(e * 0.422, e * 0.395)), Vector3(1.13, 0.050, maxf(e * 0.422, e * 0.395)), RAIL, 0.006)
	s.span(Vector3(1.09, -0.004, -0.42), Vector3(1.16, 0.026, 0.42), RAIL, 0.004)
	s.rod(Vector3(0.0, 0.012, -0.42), Vector3(0.0, 0.012, 0.42), 0.013, STEEL, 10)
	# The loop a driver lifts it by when its motor will not, and what to know about it underneath.
	s.box(Vector3(0.93, 0.0238, 0.0), Vector3(0.020, 0.0008, 0.060), "#c01c12:0.6", 0.0)
	var was := s.at
	s.at = Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.55, -0.0006, 0.0))
	s.text(RAIL, "RAMP  STAND CLEAR", 0.055, Vector3.ZERO, 0.70)
	s.at = was


static func _rack(s: FineSolid) -> void:
	for x: float in [-0.7, 0.7]:
		s.rod(Vector3(x, 0.0, 0.0), Vector3(x, 0.47, -0.06), 0.018, "steel", 10)
		s.box(Vector3(x, 0.0, 0.03), Vector3(0.028, 0.035, 0.035), "frame", 0.008)
	s.rod(Vector3(-0.72, 0.0, 0.0), Vector3(0.72, 0.0, 0.0), 0.014, "steel", 10)
	# Two trays, bent to a V for the wheels, and between them the arm with its spring that goes over a tire.
	for y: float in [0.13, 0.36]:
		var p := Vector3(0, y, -0.012 - y * 0.12)
		for e: float in [-1.0, 1.0]:
			s.rod(p + Vector3(-0.72, e * 0.032, 0), p + Vector3(0.72, e * 0.032, 0), 0.010, "steel", 8)
		s.level = FineSolid.NEAR
		for i in 13:
			var x := -0.66 + i * 0.11
			s.tube([p + Vector3(x, 0.032, 0), p + Vector3(x, 0.0, 0.020), p + Vector3(x, -0.032, 0)], 0.005, "steel", 5, false)
		s.level = FineSolid.ALL
		s.tube([p + Vector3(0.50, 0.03, -0.010), p + Vector3(0.50, 0.03, -0.034), p + Vector3(0.16, 0.03, -0.038), p + Vector3(0.12, 0.0, -0.034)], 0.011, RAIL, 8)
	s.rod(Vector3(-0.72, 0.47, -0.06), Vector3(0.72, 0.47, -0.06), 0.014, "steel", 10)
	s.box(Vector3(0, 0.47, -0.066), Vector3(0.09, 0.022, 0.012), RAIL, 0.006)
	Fittings.words(s, Vector3(0, 0.47, -0.0786), Vector3.FORWARD, "SQUEEZE, THEN LOWER", 0.012, INK, 0.16)


static func _wiper(s: FineSolid) -> void:
	s.rod(Vector3.ZERO, Vector3(0.30, 0.012, -0.016), 0.0095, "trim", 8)
	s.rod(Vector3(0.28, 0.012, -0.016), Vector3(0.54, 0.008, -0.012), 0.006, "trim", 6)
	for x: float in [0.10, 0.18]:
		s.rod(Vector3(x, 0.018, -0.014), Vector3(x + 0.05, 0.018, -0.014), 0.005, STEEL, 6)
	s.box(Vector3(0.52, 0.0, 0.002), Vector3(0.40, 0.009, 0.005), "black", 0.003)
	s.tube([Vector3(0.22, 0.004, -0.002), Vector3(0.52, 0.010, -0.012), Vector3(0.82, 0.004, -0.002)], 0.005, "trim", 6)
	s.box(Vector3(0.52, -0.012, 0.006), Vector3(0.40, 0.005, 0.002), RUBBER, 0.0)
	s.turned(Vector3(0, 0, -0.016), Vector3.BACK, [Vector2(0.0, 0.0), Vector2(0.018, 0.0), Vector2(0.024, 0.005), Vector2(0.024, 0.026), Vector2(0.0, 0.026)], "trim", 14)


## The two long lamps in the ceiling.
static func _tubes(s: FineSolid, q: Dictionary) -> void:
	for k: float in [-1.0, 1.0]:
		var z := -float(q.l) + 2.30
		while z < float(q.l) - 1.0:
			s.box(Vector3(k * 0.68, CEILING - 0.006, z + 0.55), Vector3(0.070, 0.012, 0.54), "white", 0.010)
			z += 1.20


# ---------------------------------------------------------------- far away

static func _far(s: FineSolid, q: Dictionary) -> void:
	var l: float = q.l
	var n := -l
	var col: Array = Maps.livery("bus", BusRig.COLORS)
	var body: String = col[0] + ":0.34:0.0:0.8"
	s.span(Vector3(-W, 0.30, n), Vector3(W, 0.82, l), col[1] + ":0.34:0.0:0.9", 0.0)
	s.span(Vector3(-W, 0.82, n), Vector3(W, 0.87, l), col[2] + ":0.4:0.0:0.7", 0.0)
	s.span(Vector3(-W, 0.87, n), Vector3(W, BELT, l), body, 0.0)
	s.span(Vector3(-W + 0.03, BELT, n + 0.04), Vector3(W - 0.03, TOP, l - 1.25), "#10161a:0.10:0.2:0.1", 0.0)
	s.span(Vector3(-W, BELT, l - 1.25), Vector3(W, TOP, l), body, 0.0)
	s.box(Vector3(0, 2.715, 0), Vector3(W, 0.315, l - 0.03), body, 0.13, 1)
	s.span(Vector3(-W + 0.02, TOP, n - 0.001), Vector3(W - 0.02, 2.86, n + 0.05), "trim", 0.0)
	s.span(Vector3(-0.82, 3.0, -0.75), Vector3(0.82, 3.23, 1.95), "#cfcfca:0.5", 0.0)
	s.span(Vector3(-W, 0.35, n - 0.08), Vector3(W, 0.65, n), "trim", 0.0)
	s.span(Vector3(-W, 0.30, l), Vector3(W, 0.60, l + 0.10), "trim", 0.0)
	s.span(Vector3(-0.95, 0.72, l), Vector3(0.95, 1.30, l + 0.01), "trim", 0.0)
	s.span(Vector3(-0.62, 1.98, l), Vector3(0.62, 2.30, l + 0.012), "screen", 0.0)
	for k: float in [-1.0, 1.0]:
		for p: Array in _panes(q, k):
			s.span(Vector3(minf(k * (W - 0.03), k * (W - 0.004)), BELT, p[1] - 0.05), Vector3(maxf(k * (W - 0.03), k * (W - 0.004)), TOP, p[1] + 0.05), "trim", 0.0)
		for a: float in [q.front, q.rear]:
			s.turned(Vector3(k * (W - 0.02), 0.52, a), Vector3(k, 0, 0), [Vector2(0.60, 0.022), Vector2(0.0, 0.024)], "#060606:0.95", 14)
			s.turned(Vector3(k * (W - 0.02), 0.52, a), Vector3(k, 0, 0), [Vector2(0.52, 0.026), Vector2(0.28, 0.030)], "rubber", 14)
			s.turned(Vector3(k * (W - 0.02), 0.52, a), Vector3(k, 0, 0), [Vector2(0.28, 0.030), Vector2(0.0, 0.034)], "rim", 10)
	for z: Array in doors(q):
		s.span(Vector3(W - 0.01, FLOOR, z[0]), Vector3(W + 0.002, 2.35, z[1]), "#14181b:0.2:0.1:0.2", 0.0)
