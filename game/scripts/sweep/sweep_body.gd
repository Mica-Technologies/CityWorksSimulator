class_name SweepBody
extends RefCounted
## What makes a truck a sweeper, at real sizes. A regenerative-air one: a fan in the round housing blows down the hose on one
## side into the pickup head, across the street under it, and up the hose on the other side into the hopper, where the dirt
## falls out and the air goes round again. Steel brooms bring the gutter to it. Every part that moves is a mesh of its own.

const HINGE := Vector3(0, 1.02, 2.55)      # the hopper tips about it
const LID := Vector3(0, 1.95, 3.11)        # and its door hangs here
const REAR := 1.45                          # the axle
const HEAD_Z := 0.50
const BROOM := Vector3(1.16, 0.0, -1.80)   # the middle of a broom that is down
const HOSE_TOP := 0.93
const RAM_A := Vector3(1.225, 2.02, 2.05)  # where a ram sits on the hopper, and where on the door
const RAM_B := Vector3(1.225, 1.50, 3.20)
const W := 1.15
const ORANGE := "#e2580a:0.32:0:0.5"
static var _c: Dictionary = Vehicles.also({})


static func _keep(key: String, make: Callable) -> ArrayMesh:
	if not _c.has(key):
		var s := Solid.new()
		make.call(s)
		_c[key] = s.mesh()
	return _c[key]


static func _bolt(s: Solid, at: Vector3, out: Vector3, r := 0.013) -> void:
	s.turned(at, out, [Vector2(r, 0.0), Vector2(r, r * 0.7), Vector2(0.0, r * 0.8)], "worn", 6, true)


## The hopper from the side, (z, y): round in front, where the fan is, and cut off at a slant for the door.
static func _side() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(0.20, 1.16), Vector2(0.06, 1.34)])
	for i in 13:
		var a := lerpf(PI * 1.02, PI * 0.5, i / 12.0)
		out.append(Vector2(0.74 + cos(a) * 0.76, 1.97 + sin(a) * 0.76))
	out.append_array(PackedVector2Array([Vector2(2.94, 2.73), Vector2(3.10, 2.57), Vector2(3.10, 1.95), Vector2(2.52, 0.96), Vector2(2.30, 0.96), Vector2(2.16, 1.16)]))
	return out


## A shape drawn from the side and rounded over at both edges.
static func _slab(s: Solid, line: PackedVector2Array, w: float, r: float, what: String) -> void:
	var n := line.size()
	var c := Vector2.ZERO
	for p in line:
		c += p / n
	var turn := -1.0 if Solid.ccw(line) else 1.0
	var ins := []
	var outs := []
	for i in n:
		var d0 := (line[i] - line[(i + n - 1) % n]).normalized()
		var d1 := (line[(i + 1) % n] - line[i]).normalized()
		var n0 := Vector2(-d0.y, d0.x) * turn
		var n1 := Vector2(-d1.y, d1.x) * turn
		var m := (n0 + n1).normalized()
		ins.append(line[i] - m * r / maxf(m.dot(n1), 0.5))
		outs.append([n0, n1, m])
	s.use(what)
	for k: float in [-1.0, 1.0]:
		var flat := PackedVector2Array(ins)
		var t := Geometry2D.triangulate_polygon(flat)
		var o := Vector3(k, 0, 0)
		for i in range(0, t.size(), 3):
			s.tri(Vector3(k * w, flat[t[i]].y, flat[t[i]].x), Vector3(k * w, flat[t[i + 1]].y, flat[t[i + 1]].x), Vector3(k * w, flat[t[i + 2]].y, flat[t[i + 2]].x), o, o, o)
		for j in 3:
			for i in n:
				var q := (i + 1) % n
				var pts := []
				var ns := []
				for e: Array in [[i, j], [q, j], [q, j + 1], [i, j + 1]]:
					var a: float = PI / 2.0 * e[1] / 3.0
					var at: Vector2 = (ins[e[0]] as Vector2).lerp(line[e[0]], sin(a))
					var nn: Vector2 = outs[e[0]][2] if (outs[e[0]][0] as Vector2).dot(outs[e[0]][1]) > 0.8 else outs[i][1]
					pts.append(Vector3(k * (w - r + r * cos(a)), at.y, at.x))
					ns.append(Vector3(k * cos(a), nn.y * sin(a), nn.x * sin(a)).normalized())
				s.quad4(pts, ns)
	for i in n:
		var q := (i + 1) % n
		var a := line[i]
		var b := line[q]
		var na: Vector2 = outs[i][2] if (outs[i][0] as Vector2).dot(outs[i][1]) > 0.8 else outs[i][1]
		var nb: Vector2 = outs[q][2] if (outs[q][0] as Vector2).dot(outs[q][1]) > 0.8 else outs[i][1]
		s.quad4([Vector3(-w + r, a.y, a.x), Vector3(-w + r, b.y, b.x), Vector3(w - r, b.y, b.x), Vector3(w - r, a.y, a.x)], [Vector3(0, na.y, na.x), Vector3(0, nb.y, nb.x), Vector3(0, nb.y, nb.x), Vector3(0, na.y, na.x)])


## Orange and white stripes that fall away to both sides, in a rectangle of the plane z. For the back of a slow truck.
static func chevrons(s: Solid, x0: float, x1: float, y0: float, y1: float, z: float, wide := 0.15) -> void:
	for k: float in [-1.0, 1.0]:
		var a := maxf(0.0, minf(k * x0, k * x1))
		var b := maxf(k * x0, k * x1)
		if b <= 0.0:
			continue
		var room := PackedVector2Array([Vector2(a, y0), Vector2(b, y0), Vector2(b, y1), Vector2(a, y1)])
		var step := wide * 1.4142
		for i in range(-2, ceili((b + y1 - y0) / step) + 2):
			var c := y0 + i * step
			var band := PackedVector2Array([Vector2(-1.0, c + 1.0), Vector2(3.0, c - 3.0), Vector2(3.0, c - 3.0 + step), Vector2(-1.0, c + 1.0 + step)])
			for q: PackedVector2Array in Geometry2D.intersect_polygons(room, band):
				for v in q.size():
					q[v].x *= k
				s.wall(q, z, z + 0.002, ORANGE if i % 2 else "decal")


# ---------------------------------------------------------------- what stays on the frame

static func fixed() -> ArrayMesh:
	return _keep("fixed", func(s: Solid) -> void:
		DutyCab.frame(s, REAR, 2.75)
		_cabinet(s)
		_machine(s)
		# The skirt over the wheels, with its lamps' places, tape along its edge and a flap behind.
		for k: float in [-1.0, 1.0]:
			var skirt := PackedVector2Array([Vector2(0.62, 1.00), Vector2(0.62, 1.15), Vector2(2.42, 1.15), Vector2(2.42, 0.84), Vector2(2.24, 0.84)])
			for i in 13:
				var a := lerpf(0.36, PI - 0.62, i / 12.0)
				skirt.append(Vector2(REAR + cos(a) * 0.68, minf(1.10, TrashModels.TYRE + sin(a) * 0.62)))
			var x := k * (W + 0.005)
			s.plate(skirt, x - k * 0.04, x, "white")
			var arc := []
			for i in 15:
				var a := lerpf(0.05, PI - 0.05, i / 14.0)
				arc.append(Vector2(REAR + cos(a) * 0.64, 0.45 + sin(a) * 0.635))
			s.sheet(arc, minf(k * 0.58, k * W), maxf(k * 0.58, k * W), 0.010, "black")
			for i in 8:
				var z := 0.96 + i * 0.12
				s.wall(PackedVector2Array([Vector2(x, 1.118), Vector2(x + k * 0.002, 1.118), Vector2(x + k * 0.002, 1.146), Vector2(x, 1.146)]), z, z + 0.12, ORANGE if i % 2 else "decal")
			s.box(Vector3(x, 1.075, 0.72), Vector3(0.007, 0.022, 0.050), "#d85a06:0.2", 0.006)
			s.box(Vector3(x, 0.93, 2.35), Vector3(0.007, 0.045, 0.022), "#a30f10:0.2", 0.006)
			s.span(Vector3(minf(k * 0.62, k * 1.14), 0.20, 2.135), Vector3(maxf(k * 0.62, k * 1.14), 0.90, 2.147), "rubber", 0.004)
			s.span(Vector3(minf(k * 0.66, k * 1.10), 0.24, 2.147), Vector3(maxf(k * 0.66, k * 1.10), 0.27, 2.150), "worn", 0.0)
			# The rails the hopper rests on, and the shoulder of its hinge.
			s.span(Vector3(minf(k * 0.36, k * 0.50), 1.04, 0.10), Vector3(maxf(k * 0.36, k * 0.50), 1.13, 2.40), "frame", 0.01)
			s.rod(Vector3(k * 0.60, HINGE.y, HINGE.z), Vector3(k * 0.86, HINGE.y, HINGE.z), 0.055, "steel", 14)
		s.span(Vector3(-1.10, 0.80, 2.40), Vector3(1.10, 0.94, 2.46), "white", 0.012)
		s.span(Vector3(-0.45, 0.55, 2.42), Vector3(0.45, 0.63, 2.50), "black", 0.012))


static func _cabinet(s: Solid) -> void:
	# A tall cabinet behind the cab: the fuel for the fan's motor and the water. Bevelled at the top toward the cab.
	var line := PackedVector2Array([Vector2(-1.06, 0.98), Vector2(-0.56, 0.98), Vector2(-0.56, 2.84), Vector2(-0.86, 2.84), Vector2(-1.06, 2.62)])
	_slab(s, line, 1.12, 0.025, "white")
	for k: float in [-1.0, 1.0]:
		var x := k * 1.121
		var gap := [Vector3(x, 1.06, -1.00), Vector3(x, 2.52, -1.00), Vector3(x, 2.66, -0.88), Vector3(x, 2.72, -0.80), Vector3(x, 2.72, -0.62), Vector3(x, 1.06, -0.62)]
		s.tube(gap + [gap[0]], 0.004, "#0a0a0b:0.9", 5, false)
		for y: float in [1.24, 1.78, 2.34]:
			s.box(Vector3(x, y, -0.995), Vector3(0.007, 0.022, 0.045), "steel", 0.004)
		s.turned(Vector3(x, 1.50, -0.66), Vector3.RIGHT * k, [Vector2(0.028, 0.0), Vector2(0.026, 0.008), Vector2(0.012, 0.004), Vector2(0.0, 0.004)], "chrome", 14)
		# The hole it is lifted by.
		var hole := PackedVector2Array()
		for i in 16:
			var a := TAU * i / 16.0
			hole.append(Vector2(-0.81 + cos(a) * 0.045 + (0.06 if cos(a) > 0.0 else -0.06), 2.44 + sin(a) * 0.045))
		s.plate(hole, x - k * 0.002, x + k * 0.002, "#08080a:0.95")
	# Where the water goes in, on either side.
	for k: float in [-1.0, 1.0]:
		s.tube([Vector3(k * 1.12, 1.16, -0.80), Vector3(k * 1.17, 1.13, -0.80), Vector3(k * 1.18, 1.02, -0.80)], 0.032, "steel", 10)
		s.turned(Vector3(k * 1.18, 0.97, -0.80), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.045, 0.0), Vector2(0.050, 0.02), Vector2(0.045, 0.06)], "red", 14)


static func _machine(s: Solid) -> void:
	# Between the cabinet and the hopper: the motor of the fan, its radiator, its silencer, and what works the rams.
	s.span(Vector3(-0.62, 1.06, -0.52), Vector3(0.62, 1.80, 0.02), "black", 0.03)
	s.span(Vector3(-0.44, 1.80, -0.44), Vector3(0.44, 2.04, -0.06), "#33363a:0.5:0.3", 0.04)
	for i in 5:
		s.rod(Vector3(-0.32 + i * 0.16, 2.02, -0.40), Vector3(-0.32 + i * 0.16, 2.07, -0.10), 0.035, "#4b4f54:0.5:0.4", 8)
	s.rod(Vector3(-0.66, 1.42, -0.24), Vector3(-0.90, 1.42, -0.24), 0.16, "black", 18)
	# The radiator looks out on the right, behind a sheet with holes.
	s.span(Vector3(0.62, 1.98, -0.50), Vector3(0.98, 2.64, -0.02), "white", 0.02)
	s.span(Vector3(0.978, 2.04, -0.44), Vector3(0.984, 2.58, -0.08), "#0b0c0d:0.9", 0.0)
	for i in 9:
		s.box(Vector3(0.988, 2.08 + i * 0.058, -0.26), Vector3(0.006, 0.010, 0.18), "#3b3e42:0.5:0.4", 0.004)
	# The silencer on the left stands on its pipe, a flap on top against the rain.
	s.tube([Vector3(-0.58, 1.62, -0.20), Vector3(-0.80, 1.62, -0.22), Vector3(-0.86, 1.78, -0.24), Vector3(-0.86, 2.06, -0.24)], 0.040, "#7a5a3c:0.75:0.3", 10)
	s.turned(Vector3(-0.86, 2.04, -0.24), Vector3.UP, [Vector2(0.04, 0.0), Vector2(0.15, 0.03), Vector2(0.16, 0.06), Vector2(0.16, 0.74), Vector2(0.15, 0.78), Vector2(0.045, 0.80), Vector2(0.045, 0.90), Vector2(0.038, 0.90), Vector2(0.0, 0.86)], "#2a2b2d:0.65:0.2", 22)
	for y: float in [2.18, 2.66]:
		s.turned(Vector3(-0.86, y, -0.24), Vector3.UP, [Vector2(0.162, -0.018), Vector2(0.166, -0.018), Vector2(0.166, 0.018), Vector2(0.162, 0.018)], "steel", 22)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(-0.86, 2.965, -0.225)), Vector3(0.05, 0.004, 0.055), "worn", 0.002)
	# Valves with their hoses, a filter, a black box.
	s.span(Vector3(-0.98, 1.20, -0.46), Vector3(-0.70, 1.34, -0.10), "steel", 0.01)
	for i in 6:
		var z := -0.42 + i * 0.056
		s.rod(Vector3(-0.92, 1.33, z), Vector3(-0.92, 1.40, z), 0.014, "worn", 6)
		s.tube([Vector3(-0.84, 1.20, z), Vector3(-0.86, 1.12, z + 0.02), Vector3(-0.66, 1.08, z + 0.05)], 0.012, "hose", 5)
	s.rod(Vector3(-1.00, 1.60, -0.42), Vector3(-1.00, 1.80, -0.42), 0.052, "#1d3a63:0.4", 14)
	s.rod(Vector3(-1.00, 1.80, -0.42), Vector3(-1.00, 1.83, -0.42), 0.058, "steel", 14)
	# A box for tools on the left of the frame, the tank on the right with a deck for the sacks.
	s.span(Vector3(-1.12, 0.66, -0.52), Vector3(-0.56, 0.96, -0.02), "black", 0.012)
	s.span(Vector3(-1.13, 0.86, -0.54), Vector3(-0.55, 0.975, 0.0), "black", 0.012)
	s.box(Vector3(-1.136, 0.84, -0.27), Vector3(0.008, 0.045, 0.018), "chrome", 0.005)
	s.rod(Vector3(0.82, 0.70, -0.96), Vector3(0.82, 0.70, -0.02), 0.235, "steel", 26)
	for z: float in [-0.80, -0.18]:
		s.turned(Vector3(0.82, 0.70, z), Vector3.BACK, [Vector2(0.238, -0.025), Vector2(0.243, -0.025), Vector2(0.243, 0.025), Vector2(0.238, 0.025)], "frame", 26)
	s.span(Vector3(0.58, 0.96, -0.54), Vector3(1.12, 0.985, 0.04), "black", 0.006)
	s.tube([Vector3(1.10, 0.98, -0.52), Vector3(1.10, 1.10, -0.52), Vector3(1.10, 1.10, 0.02), Vector3(1.10, 0.98, 0.02)], 0.010, "steel", 6)
	# The funnels under the hopper that the hoses hang on.
	for k: float in [-1.0, 1.0]:
		var top := [Vector3(-0.17, 1.16, -0.20), Vector3(0.17, 1.16, -0.20), Vector3(0.17, 1.16, 0.22), Vector3(-0.17, 1.16, 0.22)]
		s.use("black")
		for i in 16:
			var q := [i, i + 1]
			var up := []
			var low := []
			for e: int in q:
				var a := TAU * e / 16.0
				var d := Vector2(cos(a), sin(a))
				var m := 1.0 / maxf(absf(d.x), absf(d.y))
				up.append(Vector3(k * 0.96 + d.x * m * 0.17, 1.17, 0.36 + d.y * m * 0.20))
				low.append(Vector3(k * 0.96 + d.x * 0.148, HOSE_TOP - 0.02, 0.36 + d.y * 0.148))
			var o: Vector3 = ((up[0] + up[1]) / 2.0 - Vector3(k * 0.96, 1.17, 0.36)).normalized()
			s.quad(up[0], up[1], low[1], low[0], o)
		s.box(Vector3(k * 0.96, 1.165, 0.36), Vector3(0.195, 0.012, 0.225), "black", 0.004)
		# Chains the head hangs on.
		for z: float in [HEAD_Z - 0.28, HEAD_Z + 0.28]:
			for i in 7:
				s.box(Transform3D(Basis(Vector3.UP, PI / 2.0 * (i % 2)), Vector3(k * 0.62, 0.88 - i * 0.05, z)), Vector3(0.012, 0.030, 0.004), "worn", 0.003)
	# Water in front of the bumper lays the dust, and there is some at each broom.
	s.rod(Vector3(-0.96, 0.375, -4.18), Vector3(0.96, 0.375, -4.18), 0.016, "steel", 8)
	for i in 7:
		s.box(Vector3(-0.90 + i * 0.30, 0.355, -4.18), Vector3(0.012, 0.018, 0.012), "#b98a2e:0.35:0.8", 0.003)


# ---------------------------------------------------------------- the hopper

static func hopper() -> ArrayMesh:
	return _keep("hopper", func(s: Solid) -> void:
		s.at = Transform3D(Basis.IDENTITY, -HINGE)
		_slab(s, _side(), W, 0.045, "white")
		for k: float in [-1.0, 1.0]:
			_flank(s, k)
		# Hatches and a seam on the roof, a cage round the beacon.
		for z: float in [1.28, 2.10]:
			s.span(Vector3(-0.42, 2.728, z), Vector3(0.42, 2.752, z + 0.60), "white", 0.010)
			for x: float in [-0.36, 0.36]:
				_bolt(s, Vector3(x, 2.752, z + 0.06), Vector3.UP)
				_bolt(s, Vector3(x, 2.752, z + 0.54), Vector3.UP)
		s.span(Vector3(-W + 0.05, 2.728, 1.02), Vector3(W - 0.05, 2.742, 1.08), "white", 0.004)
		cage(s, Vector3(0, 2.86, 2.93))
		_back(s))


## A wire cage about a beacon.
static func cage(s: Solid, at: Vector3) -> void:
	s.turned(at, Vector3.UP, [Vector2(0.10, -0.02), Vector2(0.10, 0.0), Vector2(0.0, 0.0)], "trim", 18, true)
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		s.tube([at + d * 0.105, at + d * 0.112 + Vector3(0, 0.13, 0), at + d * 0.075 + Vector3(0, 0.21, 0), at + Vector3(0, 0.228, 0)], 0.0045, "steel", 5)
	for q: Array in [[0.055, 0.110], [0.140, 0.110]]:
		var ring := []
		for i in 17:
			ring.append(at + Vector3(cos(TAU * i / 16.0) * float(q[1]), q[0], sin(TAU * i / 16.0) * float(q[1])))
		s.tube(ring, 0.0045, "steel", 5, false)


static func _flank(s: Solid, k: float) -> void:
	var o := Vector3.RIGHT * k
	var x := k * W
	# The round cover of the fan with its bolts.
	s.turned(Vector3(x, 1.97, 0.76), o, [Vector2(0.615, 0.0), Vector2(0.615, 0.012), Vector2(0.60, 0.016), Vector2(0.0, 0.016)], "white", 44)
	for i in 14:
		var a := TAU * (i + 0.5) / 14.0
		_bolt(s, Vector3(x + k * 0.016, 1.97 + sin(a) * 0.57, 0.76 + cos(a) * 0.57), o)
	if k < 0.0:
		# The duct over it: a box of sheet metal, with a cover plate of its own.
		s.span(Vector3(x - 0.115, 1.72, -0.10), Vector3(x + 0.01, 2.14, 1.34), "white", 0.012)
		s.span(Vector3(x - 0.120, 1.77, 0.52), Vector3(x - 0.114, 2.09, 0.98), "white", 0.004)
		for z: float in [0.56, 0.94]:
			for y: float in [1.81, 2.05]:
				_bolt(s, Vector3(x - 0.120, y, z), o, 0.010)
		s.span(Vector3(x - 0.117, 1.73, 0.375), Vector3(x - 0.1145, 2.13, 0.381), "#0a0a0b:0.9", 0.0)
		for y: float in [1.82, 2.04]:
			s.turned(Vector3(x - 0.1145, y, 0.24), o, [Vector2(0.026, 0.0012), Vector2(0.0, 0.0012)], "#08080a:0.95", 12, true)
	else:
		# On the other side the fan's bearing, and the way in for a look.
		s.turned(Vector3(x + 0.016, 1.97, 0.76), o, [Vector2(0.13, 0.0), Vector2(0.12, 0.03), Vector2(0.06, 0.04), Vector2(0.05, 0.07), Vector2(0.0, 0.075)], "grey", 22)
	# Posts and rails that keep the sheets flat.
	s.span(Vector3(minf(x, x + k * 0.05), 1.18, 1.40), Vector3(maxf(x, x + k * 0.05), 2.68, 1.49), "white", 0.010)
	for i in 6:
		_bolt(s, Vector3(x + k * 0.05, 1.30 + i * 0.24, 1.445), o)
	s.span(Vector3(minf(x, x + k * 0.045), 2.00, 1.49), Vector3(maxf(x, x + k * 0.045), 2.055, 3.08), "white", 0.008)
	s.span(Vector3(minf(x, x + k * 0.055), 1.165, 0.62), Vector3(maxf(x, x + k * 0.055), 1.20, 2.10), "white", 0.006)
	# A brace along the slant, where the door closes.
	s.tube([Vector3(x + k * 0.012, 1.94, 3.06), Vector3(x + k * 0.012, 1.00, 2.50)], 0.034, "white", 6)
	# The hatch, open behind a screen, with its lid hanging down.
	s.span(Vector3(minf(x, x + k * 0.004), 1.62, 1.62), Vector3(maxf(x, x + k * 0.004), 1.90, 2.28), "#0b0c0d:0.95", 0.0)
	for i in 10:
		s.span(Vector3(minf(x, x + k * 0.008), 1.62, 1.66 + i * 0.062), Vector3(maxf(x, x + k * 0.008), 1.90, 1.667 + i * 0.062), "worn", 0.0)
	for i in 5:
		s.span(Vector3(minf(x, x + k * 0.008), 1.665 + i * 0.05, 1.62), Vector3(maxf(x, x + k * 0.008), 1.671 + i * 0.05, 2.28), "worn", 0.0)
	s.box(Transform3D(Basis(Vector3.BACK, k * 0.16), Vector3(x + k * 0.030, 1.50, 1.95)), Vector3(0.006, 0.115, 0.33), "white", 0.004)
	for q: Array in [[1.60, 1.56, 1.92, 0.012], [1.60, 1.92, 1.935, 0.014]]:
		s.span(Vector3(minf(x, x + k * float(q[3])), q[1], 1.595), Vector3(maxf(x, x + k * float(q[3])), q[2], 1.62), "white", 0.0)
		s.span(Vector3(minf(x, x + k * float(q[3])), q[1], 2.28), Vector3(maxf(x, x + k * float(q[3])), q[2], 2.305), "white", 0.0)
	s.box(Vector3(x + k * 0.055, 1.60, 1.445), Vector3(0.005, 0.055, 0.024), "#e06a08:0.18", 0.005)
	# Where the ram sits.
	s.box(Vector3(x + k * 0.03, RAM_A.y + 0.01, RAM_A.z - 0.02), Vector3(0.035, 0.06, 0.07), "white", 0.010)
	s.rod(Vector3(x, RAM_A.y, RAM_A.z), Vector3(x + k * 0.115, RAM_A.y, RAM_A.z), 0.022, "steel", 10)


static func _back(s: Solid) -> void:
	var z := 3.10
	# The lip over the door, with the lamps in its shade.
	s.span(Vector3(-W, 2.135, z - 0.01), Vector3(W, 2.150, z + 0.115), "white", 0.004)
	s.span(Vector3(-W, 2.105, z + 0.105), Vector3(W, 2.150, z + 0.115), "white", 0.003)
	for x: float in [-0.56, 0.56]:
		s.box(Vector3(x, 2.045, z + 0.012), Vector3(0.145, 0.055, 0.014), "black", 0.010)
	for x: float in [-0.27, 0.27]:
		s.turned(Vector3(x, 2.045, z), Vector3.BACK, [Vector2(0.056, 0.0), Vector2(0.062, 0.05), Vector2(0.056, 0.055), Vector2(0.050, 0.045), Vector2(0.0, 0.045)], "black", 20)
	# The camera that shows what is behind.
	s.box(Vector3(0, 2.055, z + 0.03), Vector3(0.045, 0.040, 0.035), "black", 0.008)
	s.turned(Vector3(0, 2.055, z + 0.065), Vector3.BACK, [Vector2(0.024, 0.0), Vector2(0.022, 0.010), Vector2(0.0, 0.006)], "mirror", 14)
	for x: float in [-1.06, 1.06]:
		s.box(Vector3(x, 2.045, z + 0.012), Vector3(0.040, 0.062, 0.014), "black", 0.010)
	# The housing of the arrow bar.
	s.box(Vector3(0, 2.225, z + 0.035), Vector3(0.70, 0.040, 0.030), "black", 0.006)
	s.box(Vector3(0, 2.215, z + 0.010), Vector3(0.12, 0.060, 0.012), "black", 0.004)
	# Three red ones high up, on a bracket of their own.
	s.span(Vector3(-0.30, 2.64, z - 0.12), Vector3(0.30, 2.83, z + 0.03), "white", 0.010)
	for x: float in [-0.19, 0.0, 0.19]:
		s.box(Vector3(x, 2.765, z + 0.032), Vector3(0.056, 0.034, 0.006), "black", 0.005)
	# The triangle of a slow truck.
	var tri := func(r: float, c: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in 3:
			var a := PI / 2.0 + TAU * i / 3.0
			for e: float in [c, -c]:
				var d := Vector2(cos(a), sin(a))
				out.append(Vector2(0.0, 2.40) + d * r + Vector2(d.y, -d.x) * e + Vector2(0, -0.01))
		return out
	s.wall(tri.call(0.215, 0.028), z, z + 0.006, "#8f0f12:0.25")
	s.wall(tri.call(0.145, 0.004), z + 0.006, z + 0.008, "#f0480c:0.6")
	# A plate where someone can get in, bolted on.
	s.span(Vector3(0.56, 2.24 + 0.05, z), Vector3(0.90, 2.56, z + 0.006), "white", 0.004)
	for x: float in [0.59, 0.87]:
		for y: float in [2.32, 2.53]:
			_bolt(s, Vector3(x, y, z + 0.006), Vector3.BACK, 0.010)
	s.tube([Vector3(-0.44, 2.16, z + 0.01), Vector3(-0.44, 2.62, z + 0.01)], 0.012, "black", 6)


## The door: a trough as wide as the hopper that narrows to a lip below. It hangs at the top.
static func door() -> ArrayMesh:
	return _keep("door", func(s: Solid) -> void:
		s.at = Transform3D(Basis.IDENTITY, -LID)
		var l := [[3.115, 1.955, 1.13], [3.36, 1.90, 1.13], [3.36, 1.27, 1.13], [2.70, 0.86, 0.84], [2.535, 0.94, 0.84]]
		var put := func(q: Array, k: float) -> Vector3: return Vector3(k * float(q[2]), q[1], q[0])
		for i in 5:
			var a: Array = l[i]
			var b: Array = l[(i + 1) % 5]
			var d := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])).normalized()
			var o := Vector3(0, d.x, -d.y)
			s.use("steel" if i == 2 else ("#0d0c0b:0.95" if i == 4 else "white"))
			if o.dot(Vector3(0, 1.45 - (float(a[1]) + float(b[1])) / 2.0, 3.02 - (float(a[0]) + float(b[0])) / 2.0)) > 0.0:
				o = -o
			s.quad(put.call(a, -1.0), put.call(a, 1.0), put.call(b, 1.0), put.call(b, -1.0), o)
		s.use("white")
		for k: float in [-1.0, 1.0]:
			for t: Array in [[0, 1, 2], [0, 2, 4], [2, 3, 4]]:
				var a: Vector3 = put.call(l[t[0]], k)
				var b: Vector3 = put.call(l[t[1]], k)
				var c: Vector3 = put.call(l[t[2]], k)
				var o := (b - a).cross(c - a).normalized()
				o = o if o.x * k > 0.0 else -o
				s.tri(a, b, c, o, o, o)
			# The arms it swings on carry the lamps.
			s.span(Vector3(k * 0.80 - 0.05, 1.36, 3.355), Vector3(k * 0.80 + 0.05, 2.02, 3.415), "white", 0.010)
			s.span(Vector3(k * 0.80 - 0.05, 1.94, 3.10), Vector3(k * 0.80 + 0.05, 2.03, 3.415), "white", 0.010)
			s.box(Vector3(k * 0.80, 1.76, 3.435), Vector3(0.105, 0.115, 0.026), "black", 0.014)
			s.rod(Vector3(k * 1.13, RAM_B.y, RAM_B.z), Vector3(k * 1.265, RAM_B.y, RAM_B.z), 0.022, "steel", 10)
			s.box(Vector3(k * 1.135, RAM_B.y, RAM_B.z), Vector3(0.012, 0.07, 0.07), "white", 0.006)
		chevrons(s, -1.12, 1.12, 1.29, 1.88, 3.3602)
		s.span(Vector3(-1.13, 1.262, 3.34), Vector3(1.13, 1.284, 3.372), "white", 0.004)
		# A plate for the number, at the right.
		s.box(Vector3(0.52, 1.52, 3.366), Vector3(0.155, 0.080, 0.004), "decal", 0.004))


## Both rams at once: they do the same. The barrel lies along +Z from its pin, the rod along -Z from its own.
static func barrel() -> ArrayMesh:
	return _keep("barrel", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			var x := k * RAM_A.x
			s.rod(Vector3(x, 0, 0.0), Vector3(x, 0, 0.86), 0.042, "white", 16)
			s.rod(Vector3(x, 0, 0.84), Vector3(x, 0, 0.90), 0.047, "grey", 16)
			s.box(Vector3(x, 0, 0), Vector3(0.022, 0.045, 0.045), "white", 0.02)
			s.tube([Vector3(x, 0.05, 0.12), Vector3(x, 0.075, 0.20), Vector3(x, 0.075, 0.70), Vector3(x, 0.045, 0.80)], 0.009, "steel", 6))


static func ram() -> ArrayMesh:
	return _keep("ram", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			var x := k * RAM_A.x
			s.rod(Vector3(x, 0, 0), Vector3(x, 0, -0.72), 0.024, "rod", 12)
			s.box(Vector3(x, 0, 0), Vector3(0.022, 0.040, 0.040), "steel", 0.018))


# ---------------------------------------------------------------- what is on the street

## The head: a low box as wide as the truck, on runners, with curtains of rubber round it and a neck at either end.
static func head() -> ArrayMesh:
	return _keep("head", func(s: Solid) -> void:
		var line := PackedVector2Array([Vector2(-0.37, 0.05), Vector2(-0.34, 0.16), Vector2(-0.24, 0.235), Vector2(0.24, 0.235), Vector2(0.34, 0.16), Vector2(0.37, 0.05)])
		_slab(s, line, 1.10, 0.012, "#1c1d1f:0.55:0.15")
		for z: float in [-0.375, -0.02, 0.375]:
			s.span(Vector3(-1.09, 0.0, z - 0.008), Vector3(1.09, 0.11, z + 0.008), "rubber", 0.003)
		for i in 10:
			for z: float in [-0.352, 0.352]:
				_bolt(s, Vector3(-0.99 + i * 0.22, 0.10, z), Vector3(0, 0.2, signf(z)), 0.011)
		for k: float in [-1.0, 1.0]:
			# A runner, turned up at both ends, and the plate behind it.
			var run := [Vector2(-0.46, 0.085), Vector2(-0.38, 0.018), Vector2(-0.30, 0.008), Vector2(0.30, 0.008), Vector2(0.38, 0.018), Vector2(0.46, 0.085)]
			s.sheet(run, minf(k * 1.075, k * 1.15), maxf(k * 1.075, k * 1.15), 0.016, "worn")
			s.plate(PackedVector2Array([Vector2(-0.40, 0.03), Vector2(-0.33, 0.20), Vector2(0.33, 0.20), Vector2(0.40, 0.03)]), k * 1.10, k * 1.118, "black")
			for z: float in [-0.26, 0.0, 0.26]:
				_bolt(s, Vector3(k * 1.118, 0.10, z), Vector3.RIGHT * k, 0.016)
			s.turned(Vector3(k * 0.90, 0.21, 0.0), Vector3.UP, [Vector2(0.20, 0.0), Vector2(0.185, 0.03), Vector2(0.152, 0.06), Vector2(0.150, 0.22)], "black", 22)
			s.turned(Vector3(k * 0.90, 0.40, 0.0), Vector3.UP, [Vector2(0.162, -0.012), Vector2(0.168, -0.012), Vector2(0.168, 0.012), Vector2(0.162, 0.012)], "steel", 22)
			s.box(Vector3(k * 0.62, 0.27, -0.28), Vector3(0.02, 0.045, 0.03), "black", 0.006)
			s.box(Vector3(k * 0.62, 0.27, 0.28), Vector3(0.02, 0.045, 0.03), "black", 0.006)
		# The links that pull it along.
		for x: float in [-0.52, 0.52]:
			s.tube([Vector3(x, 0.20, -0.30), Vector3(x, 0.52, -0.86)], 0.024, "black", 8))


## Both hoses, a metre long: they are made shorter by as much as the head has come up.
static func hoses() -> ArrayMesh:
	return _keep("hoses", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			var pts := []
			var rs := []
			for i in 45:
				var u := i / 44.0
				pts.append(Vector3(k * lerpf(0.96, 0.90, u), -u, lerpf(0.36, HEAD_Z, smoothstep(0.0, 1.0, u)) - 0.0))
				rs.append(0.150 + (0.012 if i % 2 else 0.0))
			s.tube(pts, rs, "hose", 18, false)
			for u: float in [0.05, 0.95]:
				s.turned(Vector3(k * lerpf(0.96, 0.90, u), -u, lerpf(0.36, HEAD_Z, smoothstep(0.0, 1.0, u))), Vector3.UP, [Vector2(0.166, -0.022), Vector2(0.171, -0.022), Vector2(0.171, 0.022), Vector2(0.166, 0.022)], "steel", 18))


## A broom: a steel disc and wire that stands out from under it in tufts, about the middle of its foot.
static func broom() -> ArrayMesh:
	return _keep("broom", func(s: Solid) -> void:
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, 0.335), Vector2(0.13, 0.335), Vector2(0.16, 0.300), Vector2(0.385, 0.285), Vector2(0.400, 0.275), Vector2(0.400, 0.255), Vector2(0.38, 0.245), Vector2(0.0, 0.245)], "#9da0a1:0.5:0.5", 30)
		for i in 10:
			var a := TAU * i / 10.0
			_bolt(s, Vector3(cos(a) * 0.33, 0.290, sin(a) * 0.33), Vector3.UP, 0.016)
		# Dark behind the tufts, so that it is a thick brush and not a comb.
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.37, 0.25), Vector2(0.475, 0.04), Vector2(0.34, 0.035), Vector2(0.24, 0.25)], "#211d18:0.95", 26, true)
		var r := RandomNumberGenerator.new()
		r.seed = 5
		for i in 110:
			var a := TAU * (i + r.randf_range(-0.3, 0.3)) / 110.0
			var o := Vector3(cos(a), 0, sin(a))
			var t := Vector3(-o.z, 0, o.x)
			var e := i % 3
			var far_ := r.randf_range(0.515, 0.560) - e * 0.035
			s.use(["#5b5245:0.8", "#3c362d:0.85", "#6d614f:0.8"][r.randi() % 3])
			var top := o * (0.390 - e * 0.03) + Vector3(0, 0.255, 0)
			var tip := o * far_ + t * r.randf_range(0.01, 0.07) + Vector3(0, r.randf_range(-0.004, 0.018), 0)
			var n := (o + Vector3(0, 0.5, 0) + t * r.randf_range(-0.6, 0.6)).normalized()
			s.quad(top - t * 0.007, top + t * 0.007, tip + t * 0.0125, tip - t * 0.0125, n))


## What carries it: a motor on top, and an arm back to the frame. For the right side; the other one is turned about.
static func arm() -> ArrayMesh:
	return _keep("arm", func(s: Solid) -> void:
		s.rod(Vector3(0, 0.33, 0), Vector3(0, 0.40, 0), 0.055, "black", 14)
		s.rod(Vector3(0, 0.40, 0), Vector3(0, 0.53, 0), 0.075, "#2a2b2d:0.5:0.2", 16)
		s.rod(Vector3(0, 0.53, 0), Vector3(0, 0.55, 0), 0.05, "worn", 12)
		s.tube([Vector3(-0.03, 0.46, 0), Vector3(-0.30, 0.52, 0.10), Vector3(-0.62, 0.62, 0.16)], 0.038, "black", 10)
		s.tube([Vector3(0.03, 0.51, 0.05), Vector3(-0.10, 0.60, 0.12), Vector3(-0.60, 0.68, 0.24)], 0.012, "hose", 6)
		s.tube([Vector3(0.0, 0.51, 0.07), Vector3(-0.14, 0.57, 0.14), Vector3(-0.60, 0.66, 0.27)], 0.012, "hose", 6)
		s.tube([Vector3(0.10, 0.40, -0.12), Vector3(0.10, 0.44, -0.34), Vector3(0.08, 0.38, -0.46)], 0.008, "steel", 5))


# ---------------------------------------------------------------- lamps, and from far away

## Lamps of the hopper by their kind, then those of the door.
static func lamps() -> Dictionary:
	var out := {}
	for kind: String in ["left", "right", "tail", "work"]:
		out[kind] = Solid.new()
		(out[kind] as Solid).at = Transform3D(Basis.IDENTITY, -HINGE)
	var z := 3.10
	for k: float in [-1.0, 1.0]:
		(out["left" if k < 0.0 else "right"] as Solid).box(Vector3(k * 0.56, 2.045, z + 0.028), Vector3(0.115, 0.036, 0.010), "lens", 0.009)
		(out.tail as Solid).box(Vector3(k * 1.06, 2.045, z + 0.028), Vector3(0.022, 0.044, 0.010), "lens", 0.009)
		(out.work as Solid).turned(Vector3(k * 0.27, 2.045, z + 0.046), Vector3.BACK, [Vector2(0.050, 0.0), Vector2(0.0, 0.004)], "lens", 18)
	for x: float in [-0.19, 0.0, 0.19]:
		(out.tail as Solid).box(Vector3(x, 2.765, z + 0.040), Vector3(0.042, 0.021, 0.008), "lens", 0.007)
	return out


static func door_lamps() -> Dictionary:
	var out := {}
	for kind: String in ["tail", "brake", "back"]:
		out[kind] = Solid.new()
		(out[kind] as Solid).at = Transform3D(Basis.IDENTITY, -LID)
	for k: float in [-1.0, 1.0]:
		(out.back as Solid).box(Vector3(k * 0.80, 1.838, 3.464), Vector3(0.090, 0.022, 0.008), "lens", 0.006)
		(out.brake as Solid).box(Vector3(k * 0.80, 1.768, 3.464), Vector3(0.090, 0.040, 0.010), "lens", 0.008)
		(out.tail as Solid).box(Vector3(k * 0.80, 1.688, 3.464), Vector3(0.090, 0.034, 0.010), "lens", 0.008)
	return out


## The arrow bar, eight lamps in one mesh: UV2 is not needed, the red of a corner says which of them it is.
static func bar() -> ArrayMesh:
	if not _c.has("bar"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 8:
			var x := -0.595 + i * 0.17
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				st.set_color(Color(i / 8.0, 0, 0))
				st.set_uv(Vector2(q[0], q[1]))
				st.set_normal(Vector3.BACK)
				st.add_vertex(Vector3(x + (float(q[0]) - 0.5) * 0.15, 2.225 + (0.5 - float(q[1])) * 0.056, 3.166) - HINGE)
		_c.bar = st.commit()
	return _c.bar


static func beacon() -> Solid:
	var s := Solid.new()
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.066, 0.0), Vector2(0.068, 0.02), Vector2(0.066, 0.15), Vector2(0.056, 0.17), Vector2(0.0, 0.175)], "lens", 20)
	return s


static func far() -> ArrayMesh:
	return _keep("far", func(s: Solid) -> void:
		DutyCab.far(s, REAR)
		s.span(Vector3(-1.12, 0.98, -1.06), Vector3(1.12, 2.80, -0.56), "white", 0.0)
		s.span(Vector3(-0.95, 0.70, -0.56), Vector3(0.95, 2.05, 0.10), "black", 0.0)
		s.plate(_side(), -W, W, "white")
		s.plate(PackedVector2Array([Vector2(3.11, 1.95), Vector2(3.36, 1.90), Vector2(3.36, 1.27), Vector2(2.70, 0.86), Vector2(2.53, 0.94)]), -1.1, 1.1, "white")
		chevrons(s, -1.12, 1.12, 1.29, 1.88, 3.362, 0.28)
		s.span(Vector3(-0.70, 2.18, 3.09), Vector3(0.70, 2.27, 3.13), "black", 0.0)
		s.span(Vector3(-1.10, 0.04, HEAD_Z - 0.36), Vector3(1.10, 0.24, HEAD_Z + 0.36), "black", 0.0)
		for k: float in [-1.0, 1.0]:
			s.rod(Vector3(k * 0.93, 0.20, HEAD_Z), Vector3(k * 0.93, 1.16, 0.40), 0.15, "black", 6)
			s.turned(Vector3(k * BROOM.x * 0.88, 0.05, BROOM.z), Vector3.UP, [Vector2(0.52, 0.0), Vector2(0.38, 0.28), Vector2(0.0, 0.30)], "#4b463d:0.8", 10, true))
