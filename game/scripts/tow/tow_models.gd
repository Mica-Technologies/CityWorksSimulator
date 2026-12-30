class_name TowModels
extends RefCounted
## The towing company's two trucks and what they carry, built in code at real sizes. Both stand on the same frame, nose
## along -Z, wheels on y = 0: a flatbed whose bed slides back and tilts to the ground, and a wrecker with a boom.
## The bed is a part of its own, its deck at y = 0 and its head at z = 0.

const P := {"cab": "long", "type": "tow", "l": 4.10, "w": 1.16, "top": 2.9, "body": [-0.95, 5.25], "floor": 1.16, "axles": [-3.05, 2.35]}
const LONG := 6.2                    # the bed
const TOOLS := ["broom", "absorbent", "skates", "dolly", "jump", "jack", "can", "kit", "triangle", "spare", "vest", "strap"]
const STEEL := Fittings.STEEL
const INK := Fittings.INK
const PAPER := Fittings.PAPER
const CHAIN := Fittings.CHAIN
static var _c := {}


static func cab() -> Array[ArrayMesh]:
	return RoadModels.cab()


## What another player's game asks for by its name, or null.
static func named(k: String) -> ArrayMesh:
	match k:
		"flatbed", "wrecker": return frame(k)
		"bed": return bed()
		"hook": return hook()
		"boomtrue", "boomfalse": return boom(k == "boomtrue")
		"bartrue", "barfalse": return bar(k == "bartrue")
		"far_flatbed", "far_wrecker", "far_bed", "far_boom": return far(k.trim_prefix("far_"))
	return tool(k.trim_prefix("t_")) if k.begins_with("t_") and k.trim_prefix("t_") in TOOLS else null


static func _stripes(s: Solid, x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	var n := int((x1 - x0) / 0.22)
	for i in n:
		s.span(Vector3(x0 + i * 0.22, y0, z), Vector3(x0 + i * 0.22 + 0.11, y1, z + 0.003), "red", 0.0)
		s.span(Vector3(x0 + i * 0.22 + 0.11, y0, z), Vector3(x0 + i * 0.22 + 0.22, y1, z + 0.003), "decal", 0.0)


## The frame behind the cab, with its lockers, mudguards and the rail the bed runs on.
static func frame(kind: String) -> ArrayMesh:
	if _c.has(kind):
		return _c[kind]
	var s := FineSolid.new()
	s.thrifty = true
	RoadModels.under(s, P.axles[1], 4.35, -0.75)
	for e: float in [-1.0, 1.0]:
		var o := Vector3(e, 0, 0)
		var arc := []
		for i in 11:
			var a := lerpf(0.25, PI - 0.25, i / 10.0)
			arc.append(Vector2(2.35 + cos(a) * 0.63, 0.40 + sin(a) * 0.60))
		s.sheet(arc, minf(e * 0.62, e * 1.13), maxf(e * 0.62, e * 1.13), 0.012, "black")
		# The flap behind the wheels, on its bar.
		s.span(Vector3(minf(e * 0.66, e * 1.11), 0.20, 2.955), Vector3(maxf(e * 0.66, e * 1.11), 0.62, 2.965), "rubber", 0.003)
		s.rod(Vector3(e * 0.62, 0.625, 2.96), Vector3(e * 1.13, 0.625, 2.96), 0.012, STEEL, 6)
		# Lockers, open to the side: a mat on the floor, a lip in front, a seam in the back, and a lamp in the ceiling.
		var z0 := -0.72 if e > 0.0 else 0.10
		var n := 5 if e > 0.0 else 3
		var step := 0.47 if e > 0.0 else 0.53
		var z1 := z0 + n * step
		s.span(Vector3(minf(e * 0.60, e * 1.14), 0.42, z0), Vector3(maxf(e * 0.60, e * 1.14), 0.443, z1), "red", 0.006)
		s.span(Vector3(minf(e * 0.60, e * 1.14), 0.96, z0), Vector3(maxf(e * 0.60, e * 1.14), 0.99, z1), "red", 0.006)
		s.span(Vector3(minf(e * 0.60, e * 0.62), 0.42, z0), Vector3(maxf(e * 0.60, e * 0.62), 0.99, z1), "#8d9092:0.55:0.35:0.8", 0.0)
		s.span(Vector3(minf(e * 1.125, e * 1.145), 0.415, z0), Vector3(maxf(e * 1.125, e * 1.145), 0.466, z1), "chrome", 0.004)
		# The shutter, rolled up above, with its handle bar.
		s.rod(Vector3(e * 1.085, 0.925, z0 + 0.02), Vector3(e * 1.085, 0.925, z1 - 0.02), 0.042, "#b4b7b8:0.4:0.6:0.7", 14)
		s.span(Vector3(minf(e * 1.105, e * 1.128), 0.868, z0 + 0.02), Vector3(maxf(e * 1.105, e * 1.128), 0.890, z1 - 0.02), "black", 0.005)
		for i in n + 1:
			var z := z0 + i * step
			s.span(Vector3(minf(e * 0.60, e * 1.14), 0.42, z - 0.012), Vector3(maxf(e * 0.60, e * 1.14), 0.99, z + 0.012), "red", 0.004)
			if i < n:
				s.span(Vector3(minf(e * 0.63, e * 1.12), 0.443, z + 0.02), Vector3(maxf(e * 0.63, e * 1.12), 0.450, z + step - 0.02), "rubber", 0.0)
				s.level = FineSolid.NEAR
				for k in 9:
					var q := z + 0.045 + k * (step - 0.09) / 8.0
					s.span(Vector3(minf(e * 0.64, e * 1.11), 0.450, q - 0.006), Vector3(maxf(e * 0.64, e * 1.11), 0.4525, q + 0.006), "#26262a:0.9:0:0.9", 0.0)
				s.span(Vector3(minf(e * 0.80, e * 0.90), 0.950, z + step * 0.3), Vector3(maxf(e * 0.80, e * 0.90), 0.960, z + step * 0.7), "lens", 0.003)
				for y: float in [0.52, 0.90]:
					s.bolt(Vector3(e * 0.62, y, z + 0.06), o, 0.006)
				s.level = FineSolid.ALL
		# The box the levers stand in: a plate with what each one does, a rail over them and a lamp under it.
		s.span(Vector3(minf(e * 0.60, e * 1.10), 0.62, 2.98), Vector3(maxf(e * 0.60, e * 1.10), 0.98, 3.74), "frame", 0.015)
		s.span(Vector3(minf(e * 1.09, e * 1.112), 0.635, 2.995), Vector3(maxf(e * 1.09, e * 1.112), 0.965, 3.725), "#a9acad:0.38:0.7:0.6", 0.006)
		s.span(Vector3(minf(e * 1.09, e * 1.20), 0.965, 2.98), Vector3(maxf(e * 1.09, e * 1.20), 0.980, 3.74), "frame", 0.004)
		s.level = FineSolid.NEAR
		s.span(Vector3(minf(e * 1.13, e * 1.17), 0.957, 3.12), Vector3(maxf(e * 1.13, e * 1.17), 0.965, 3.60), "lens", 0.002)
		var rows: Array = [["BED", "BACK", "FORWARD"], ["TILT", "UP", "DOWN"], ["WINCH", "IN", "OUT"], ["REACH", "OUT", "IN"], ["LIFT", "UP", "DOWN"]]
		if kind == "wrecker":
			rows[0] = ["BOOM", "OUT", "IN"]
			rows[1] = ["BOOM", "UP", "DOWN"]
		for i in 5:
			var z := 3.06 + i * 0.15
			var ink: String = ["red", "#d39a08:0.5", "#141416:0.5", "blue", "green"][i]
			Fittings.plate(s, Vector3(e * 1.112, 0.925, z), o, Vector2(0.062, 0.017), ink, [[rows[i][0], 0.018, 0.0, PAPER if i != 1 else INK]])
			Fittings.words(s, Vector3(e * 1.1128, 0.890, z), o, rows[i][1], 0.011, INK, 0.12)
			Fittings.words(s, Vector3(e * 1.1128, 0.776, z), o, rows[i][2], 0.011, INK, 0.12)
			s.box(Vector3(e * 1.113, 0.835, z), Vector3(0.0012, 0.040, 0.012), "#0b0c0d:0.8", 0.0)
			s.turned(Vector3(e * 1.112, 0.84, z), o, [Vector2(0.034, 0.0), Vector2(0.030, 0.005), Vector2(0.0, 0.005)], "rubber", 14)
		Fittings.plate(s, Vector3(e * 1.112, 0.665, 3.09), o, Vector2(0.080, 0.022), "#e2a512:0.5:0.0:0.6", [["STAND CLEAR OF THE ROPE", 0.011, 0.007, INK], ["AND THE BED", 0.011, -0.010, INK]])
		Fittings.words(s, Vector3(e * 1.1128, 0.742, 3.36), o, "WINCH CLUTCH", 0.012, INK)
		for y: float in [0.65, 0.95]:
			for z: float in [3.01, 3.71]:
				s.bolt(Vector3(e * 1.112, y, z), o, 0.005)
		s.level = FineSolid.ALL
		# The clutch's own handle.
		s.box(Vector3(e * 1.120, 0.70, 3.36), Vector3(0.008, 0.026, 0.055), "black", 0.006)
		s.box(Vector3(e * 1.140, 0.70, 3.375), Vector3(0.014, 0.012, 0.060), "red", 0.006)
		# Valves and hoses on the inside of the box, and the hose that goes forward along the frame.
		Fittings.hose(s, [Vector3(e * 0.62, 0.72, 3.00), Vector3(e * 0.56, 0.71, 2.80), Vector3(e * 0.50, 0.76, 2.40), Vector3(e * 0.50, 0.76, 0.4)], 0.014)
		# Steps at the tail.
		s.span(Vector3(minf(e * 0.70, e * 1.08), 0.585, 4.12), Vector3(maxf(e * 0.70, e * 1.08), 0.600, 4.36), "worn", 0.004)
	# What the work lamps sit in, on the wall of the cab.
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * 0.62, 2.50, -1.145), Vector3(0.075, 0.056, 0.026), Fittings.CAST, 0.010)
		s.box(Vector3(e * 0.62, 2.435, -1.150), Vector3(0.022, 0.024, 0.008), Fittings.CAST, 0.003)
	# The back: a deep bumper with a face of its own, the plate, tow eyes and the stripes.
	s.span(Vector3(-1.10, 0.58, 4.28), Vector3(1.10, 0.83, 4.355), "black", 0.018)
	_stripes(s, -1.10, 1.0, 0.765, 0.812, 4.356)
	s.box(Vector3(0.0, 0.665, 4.358), Vector3(0.155, 0.080, 0.004), "chrome", 0.004)
	s.box(Vector3(0.0, 0.665, 4.362), Vector3(0.148, 0.073, 0.002), "decal", 0.0)
	Fittings.words(s, Vector3(0.0, 0.660, 4.3645), Vector3.BACK, "TW 4127", 0.062, "#1c3f7a:0.5", 0.26)
	s.rod(Vector3(-0.05, 0.752, 4.37), Vector3(0.05, 0.752, 4.37), 0.010, "black", 8)
	for e: float in [-1.0, 1.0]:
		Fittings.ring(s, Vector3(e * 0.40, 0.655, 4.355), Vector3.BACK, Vector3.DOWN, 0.045, STEEL)
	# The sleeve the wheel-lift slides in, with its wear pads and the two cylinders that raise it.
	s.span(Vector3(-0.13, 0.36, 2.9), Vector3(0.13, 0.60, 4.40), "frame", 0.012)
	s.span(Vector3(-0.145, 0.345, 4.33), Vector3(0.145, 0.615, 4.41), "frame", 0.010)
	for e: float in [-1.0, 1.0]:
		s.rod(Vector3(e * 0.20, 0.50, 3.1), Vector3(e * 0.20, 0.50, 3.9), 0.045, "frame", 14)
		s.rod(Vector3(e * 0.20, 0.50, 3.9), Vector3(e * 0.20, 0.50, 4.25), 0.024, "rod", 12)
		s.box(Vector3(e * 0.20, 0.50, 4.28), Vector3(0.035, 0.05, 0.04), "frame", 0.01)
	if kind == "flatbed":
		for x: float in [-0.43, 0.43]:
			s.span(Vector3(x - 0.05, 1.05, -0.80), Vector3(x + 0.05, 1.075, 4.35), "worn", 0.0)
			# What the bed tips on.
			s.rod(Vector3(x - 0.07, 1.0, 4.35), Vector3(x + 0.07, 1.0, 4.35), 0.055, "worn", 16)
			s.box(Vector3(x, 0.92, 4.33), Vector3(0.05, 0.09, 0.07), "frame", 0.015)
		for x: float in [-0.20, 0.20]:
			s.rod(Vector3(x, 0.86, 1.6), Vector3(x, 0.97, 3.0), 0.055, "frame", 16)
			s.rod(Vector3(x, 0.97, 3.0), Vector3(x, 1.0, 3.5), 0.030, "rod", 14)
	else:
		_wrecker(s)
	_c[kind] = s.whole()
	return _c[kind]


## A wrecker's body: high sides with doors, and the mast of the boom between them.
static func _wrecker(s: FineSolid) -> void:
	s.span(Vector3(-1.16, 1.02, -0.95), Vector3(1.16, 1.085, 4.30), "worn", 0.01)
	_tread(s, Vector2(-0.66, 0.66), Vector2(1.0, 4.2), 1.085)
	for e: float in [-1.0, 1.0]:
		var o := Vector3(e, 0, 0)
		s.span(Vector3(minf(e * 0.70, e * 1.16), 1.085, -0.92), Vector3(maxf(e * 0.70, e * 1.16), 1.765, 3.70), "red", 0.035)
		# Treadplate along the top, with a bright edge, and a grab rail.
		s.span(Vector3(minf(e * 0.735, e * 1.125), 1.765, -0.88), Vector3(maxf(e * 0.735, e * 1.125), 1.772, 3.66), "#a5a8a9:0.42:0.75:0.8", 0.0)
		_tread(s, Vector2(minf(e * 0.75, e * 1.11), maxf(e * 0.75, e * 1.11)), Vector2(-0.84, 3.62), 1.772, 0.13)
		s.rod(Vector3(e * 0.76, 1.835, 0.2), Vector3(e * 0.76, 1.835, 3.4), 0.014, "chrome", 10)
		for i in 5:
			s.rod(Vector3(e * 0.76, 1.768, 0.24 + i * 0.78), Vector3(e * 0.76, 1.835, 0.24 + i * 0.78), 0.011, "chrome", 8)
		for i in 4:
			var z := -0.86 + i * 1.12
			var half := Vector3(0.007, 0.275, 0.515)
			var mid := Vector3(e * 1.163, 1.42, z + 0.545)
			# A gap with its rubber, the door in it with a pressed field, the hinge below its edge and two latches.
			s.box(mid - o * 0.004, half + Vector3(0, 0.010, 0.010), "#0e0e0f:0.95:0:0.8", 0.0)
			s.box(mid + o * 0.004, half, "red", 0.006)
			s.level = FineSolid.NEAR
			for q: Array in [[Vector3(0, 0.205, 0), Vector3(0.002, 0.004, 0.43)], [Vector3(0, -0.205, 0), Vector3(0.002, 0.004, 0.43)], [Vector3(0, 0, 0.43), Vector3(0.002, 0.209, 0.004)], [Vector3(0, 0, -0.43), Vector3(0.002, 0.209, 0.004)]]:
				s.box(mid + o * 0.012 + q[0], q[1], "red", 0.0018)
			s.level = FineSolid.ALL
			Fittings.hinge(s, Vector3(e * 1.172, 1.139, z + 0.08), Vector3(e * 1.172, 1.139, z + 1.01), o, 0.006)
			Fittings.latch(s, Vector3(e * 1.174, 1.645, z + 0.545), o)
		# A band that shines at night, marker lamps, and a flood lamp on the inside of the box.
		for i in 14:
			s.box(Vector3(e * 1.176, 1.183, -0.70 + i * 0.32), Vector3(0.0012, 0.022, 0.078), "red" if i % 2 else "decal", 0.0)
		for z: float in [-0.80, 3.60]:
			s.box(Vector3(e * 1.166, 1.115, z), Vector3(0.008, 0.016, 0.045), "#c25a06:0.25" if z < 0.0 else "#8a0f0c:0.25", 0.006)
		Fittings.work_lamp(s, Vector3(e * 0.93, 1.60, 3.72), Vector3.BACK, Vector2(0.075, 0.050))
		# Behind: chains and a J hook on their pegs.
		for i in 3:
			var x := e * (0.80 + i * 0.13)
			s.rod(Vector3(x, 1.48, 3.70), Vector3(x, 1.50, 3.77), 0.008, STEEL, 8)
			Fittings.chain(s, Fittings.hang(Vector3(x - 0.035, 1.475, 3.745), Vector3(x + 0.035, 1.475, 3.745), 0.20 + 0.05 * (i % 2), 8), 0.036, 0.0045)
	# The mast: two cheeks on a foot, with the boom's hinge pin through them, and the winch behind it.
	s.span(Vector3(-0.42, 1.085, -0.25), Vector3(0.42, 1.115, 1.05), "frame", 0.008)
	for e: float in [-1.0, 1.0]:
		s.plate(PackedVector2Array([Vector2(-0.15, 1.10), Vector2(0.95, 1.10), Vector2(0.95, 1.20), Vector2(0.62, 1.68), Vector2(0.30, 1.68), Vector2(-0.15, 1.35)]), minf(e * 0.155, e * 0.185), maxf(e * 0.155, e * 0.185), "red")
		s.turned(Vector3(e * 0.185, 1.62, 0.45), Vector3(e, 0, 0), [Vector2(0.075, 0.0), Vector2(0.075, 0.018), Vector2(0.050, 0.026), Vector2(0.0, 0.026)], STEEL, 18)
		s.level = FineSolid.NEAR
		for i in 5:
			s.bolt(Vector3(e * 0.36, 1.115, -0.16 + i * 0.28), Vector3.UP, 0.013)
		Fittings.bead(s, Vector3(e * 0.188, 1.117, -0.14), Vector3(e * 0.188, 1.117, 0.94), 0.007)
		s.level = FineSolid.ALL
		Fittings.hose(s, [Vector3(e * 0.10, 1.13, 1.02), Vector3(e * 0.12, 1.22, 1.14), Vector3(e * 0.10, 1.34, 1.12), Vector3(e * 0.05, 1.36, 1.00)], 0.012)
	s.rod(Vector3(-0.20, 1.62, 0.45), Vector3(0.20, 1.62, 0.45), 0.045, "steel", 16)
	Fittings.winch(s, Vector3(-0.04, 1.42, -0.02), 0.13, 0.085)


## The raised pattern of a treadplate: short bars, every other one across. `x` and `z` from and to, `every` metres.
static func _tread(s: FineSolid, x: Vector2, z: Vector2, y: float, every := 0.17) -> void:
	var was := s.level
	s.level = FineSolid.NEAR
	s.use("#9b9c98:0.36:0.75:0.7")
	var nx := maxi(1, int((x.y - x.x) / every))
	var nz := int((z.y - z.x) / every)
	for i in nx:
		for k in nz:
			var p := Vector3(lerpf(x.x, x.y, (i + 0.5) / nx), y, lerpf(z.x, z.y, (k + 0.5) / nz))
			var a := Vector3(1, 0, 1).normalized() if (i + k) % 2 else Vector3(1, 0, -1).normalized()
			var b := Vector3(-a.z, 0, a.x)
			var h := Vector3(0, 0.0025, 0)
			var l := a * every * 0.30
			var w := b * every * 0.055
			# A ridge with two sloping sides: four triangles.
			s.tri(p - l, p + w + h * 0.0, p + l, (b + Vector3.UP * 2.0).normalized(), (b + Vector3.UP).normalized(), (b + Vector3.UP * 2.0).normalized())
			s.tri(p - l + h * 0.1, p - w, p + l, (-b + Vector3.UP * 2.0).normalized(), (-b + Vector3.UP).normalized(), (-b + Vector3.UP * 2.0).normalized())
			s.tri(p - l * 0.8 + h, p + w * 0.7 + h, p + l * 0.8 + h, Vector3.UP, Vector3.UP, Vector3.UP)
			s.tri(p - l * 0.8 + h, p - w * 0.7 + h, p + l * 0.8 + h, Vector3.UP, Vector3.UP, Vector3.UP)
	s.level = was


## From far away, a few plain shapes: either truck, and what moves on it, "bed" or "boom".
static func far(what: String) -> ArrayMesh:
	var k := "far_" + what
	if _c.has(k):
		return _c[k]
	var s := Solid.new()
	match what:
		"bed":
			s.span(Vector3(-1.23, -0.12, 0.0), Vector3(1.23, 0.0, LONG), "red", 0.0)
			s.span(Vector3(-1.16, 0.0, 0.05), Vector3(1.16, 0.006, LONG - 0.02), "worn", 0.0)
			s.span(Vector3(-1.17, 0.0, 0.0), Vector3(1.17, 0.26, 0.05), "red", 0.0)
			for x: float in [-1.10, -0.40, 0.40, 1.10]:
				s.span(Vector3(x - 0.03, 0.26, 0.0), Vector3(x + 0.03, 1.08, 0.05), "red", 0.0)
			for y: float in [0.62, 1.08]:
				s.span(Vector3(-1.13, y, 0.0), Vector3(1.13, y + 0.05, 0.05), "red", 0.0)
			s.span(Vector3(-0.27, 0.02, 0.10), Vector3(0.52, 0.32, 0.38), "frame", 0.0)
		"boom":
			s.span(Vector3(-0.12, -0.13, -0.15), Vector3(0.12, 0.13, 2.95), "red", 0.0)
			s.span(Vector3(-0.09, -0.10, 2.95), Vector3(0.09, 0.10, 3.36), "white", 0.0)
		_:
			DutyCab.far(s, P.axles[1], 0.0)
			s.span(Vector3(-0.47, 0.80, -1.2), Vector3(0.47, 1.04, 4.30), "frame", 0.0)
			s.span(Vector3(-1.10, 0.60, 4.28), Vector3(1.10, 0.82, 4.36), "black", 0.0)
			s.span(Vector3(-0.72, 2.66, -1.68), Vector3(0.72, 2.84, -1.42), "#7a3204:0.4", 0.0)
			s.span(Vector3(-1.0, 0.36, 4.36), Vector3(1.0, 0.47, 4.50), "frame", 0.0)
			for e: float in [-1.0, 1.0]:
				var z := Vector2(-0.72, 1.63) if e > 0.0 else Vector2(0.10, 1.69)
				s.span(Vector3(minf(e * 0.60, e * 1.14), 0.42, z.x), Vector3(maxf(e * 0.60, e * 1.14), 0.99, z.y), "red", 0.0)
				s.span(Vector3(minf(e * 0.60, e * 1.12), 0.66, 2.98), Vector3(maxf(e * 0.60, e * 1.12), 0.98, 3.74), "trim", 0.0)
				s.span(Vector3(minf(e * 0.62, e * 1.13), 0.99, 1.80), Vector3(maxf(e * 0.62, e * 1.13), 1.02, 2.90), "black", 0.0)
				if what == "wrecker":
					s.span(Vector3(minf(e * 0.70, e * 1.16), 1.09, -0.92), Vector3(maxf(e * 0.70, e * 1.16), 1.78, 3.70), "red", 0.0)
			if what == "wrecker":
				s.span(Vector3(-1.16, 1.02, -0.95), Vector3(1.16, 1.09, 4.30), "worn", 0.0)
				s.span(Vector3(-0.34, 1.09, -0.1), Vector3(0.34, 1.65, 0.9), "frame", 0.0)
	_c[k] = s.mesh()
	return _c[k]


## The sliding bed: a steel deck with rails, stake pockets, a headboard and the winch at its head.
static func bed() -> ArrayMesh:
	if _c.has("bed"):
		return _c.bed
	var s := FineSolid.new()
	s.thrifty = true
	s.span(Vector3(-1.17, -0.055, 0.0), Vector3(1.17, 0.0, LONG - 0.35), "#6e6c66:0.44:0.65:1.0", 0.004)
	# The tail is a wedge, so that a tire can climb it, with cleats on it.
	s.plate(PackedVector2Array([Vector2(LONG - 0.36, 0.0), Vector2(LONG, 0.0), Vector2(LONG, -0.018), Vector2(LONG - 0.36, -0.075)]), -1.17, 1.17, "worn")
	for i in 5:
		s.span(Vector3(-1.10, 0.0, LONG - 0.33 + i * 0.065), Vector3(1.10, 0.005, LONG - 0.318 + i * 0.065), "steel", 0.0)
	_tread(s, Vector2(-1.14, 1.14), Vector2(0.44, LONG - 0.38), 0.0005, 0.155)
	# Bright tracks where the tires have run, and the seams between the plates of the deck.
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(e * 0.76 - 0.13, 0.0, 0.7), Vector3(e * 0.76 + 0.13, 0.0004, LONG - 0.02), "#8b8881:0.36:0.75:0.8", 0.0)
	for i in 4:
		s.span(Vector3(-1.165, 0.0, 1.45 + i * 1.10), Vector3(1.165, 0.0012, 1.459 + i * 1.10), "#3b3935:0.7:0.4:1.0", 0.0)
	for e: float in [-1.0, 1.0]:
		var o := Vector3(e, 0, 0)
		# The side rail: a channel with a lip above and below, pockets for stakes, and rings to tie to.
		s.span(Vector3(minf(e * 1.17, e * 1.215), -0.13, 0.0), Vector3(maxf(e * 1.17, e * 1.215), 0.040, LONG - 0.10), "red", 0.006)
		s.span(Vector3(minf(e * 1.17, e * 1.234), 0.022, 0.0), Vector3(maxf(e * 1.17, e * 1.234), 0.045, LONG - 0.10), "red", 0.008)
		s.span(Vector3(minf(e * 1.17, e * 1.234), -0.134, 0.0), Vector3(maxf(e * 1.17, e * 1.234), -0.112, LONG - 0.10), "red", 0.008)
		s.span(Vector3(minf(e * 1.18, e * 1.226), -0.116, LONG - 0.118), Vector3(maxf(e * 1.18, e * 1.226), 0.036, LONG - 0.092), "red", 0.004)
		s.span(Vector3(e * 0.36 - 0.05, -0.085, 0.10), Vector3(e * 0.36 + 0.05, -0.055, LONG - 0.5), "frame", 0.0)
		for i in 6:
			var z := 0.56 + i * 0.95
			s.span(Vector3(minf(e * 1.20, e * 1.236), -0.114, z - 0.066), Vector3(maxf(e * 1.20, e * 1.236), 0.024, z + 0.066), "red", 0.005)
			s.box(Vector3(e * 1.205, 0.0456, z), Vector3(0.018, 0.0006, 0.038), "#08080a:0.95:0:0.5", 0.0)
			s.box(Vector3(e * 1.2365, -0.030, z), Vector3(0.0006, 0.014, 0.040), "#08080a:0.95:0:0.5", 0.0)
			# Beside it a slot for a chain in the deck: a round hole with a slit.
			var hole := Vector3(e * 1.06, 0.0012, z)
			s.turned(hole - Vector3(0, 0.0004, 0), Vector3.UP, [Vector2(0.034, 0.0), Vector2(0.034, 0.0016), Vector2(0.028, 0.0018)], "steel", 16)
			s.turned(hole, Vector3.UP, [Vector2(0.028, 0.0), Vector2(0.0, 0.0002)], "#08080a:0.95:0:0.3", 16)
			s.box(hole + Vector3(-e * 0.050, 0, 0), Vector3(0.030, 0.0006, 0.008), "#08080a:0.95:0:0.3", 0.0)
			if i % 2:
				Fittings.ring(s, Vector3(e * 1.216, -0.035, z + 0.30), o, Vector3.DOWN, 0.030)
		for i in 5:
			var z := 0.95 + i * 1.05
			s.box(Vector3(e * 1.219, -0.082, z), Vector3(0.006, 0.020, 0.050), "black", 0.005)
			s.box(Vector3(e * 1.225, -0.082, z), Vector3(0.006, 0.013, 0.042), "#d2650a:0.2" if i < 4 else "#a01510:0.2", 0.005)
		for i in 9:
			s.box(Vector3(e * 1.2155, 0.002, 0.30 + i * 0.64), Vector3(0.001, 0.013, 0.13), "decal" if i % 2 else "red", 0.0)
		# Two chains with their hooks, hung over the headboard, and two straps rolled up with their ratchets.
		var at := Vector3(e * 0.72, 0.60, 0.075)
		for k in 2:
			var x := at.x + k * 0.10 - 0.05
			Fittings.chain(s, Fittings.hang(Vector3(x - 0.035, 0.665, 0.066), Vector3(x + 0.035, 0.665, 0.066), 0.30 - k * 0.05, 8))
			Fittings.chain(s, [Vector3(x - 0.035, 0.67, 0.064), Vector3(x - 0.030, 0.685, 0.030), Vector3(x + 0.030, 0.685, 0.030), Vector3(x + 0.035, 0.67, 0.064)])
		_grab(s, Vector3(at.x + 0.02, 0.375, 0.085))
		Fittings.roll(s, Vector3(e * 1.02, 0.065, 0.22), Vector3.RIGHT, 0.062)
		Fittings.ratchet(s, Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(e * 1.02, 0.004, 0.36)))
		Fittings.strap(s, [Vector3(e * 1.02, 0.004, 0.24), Vector3(e * 1.02, 0.012, 0.34)], Vector3.RIGHT)
	# Headboard: a kick plate, square tube with feet welded on, and mesh behind the glass.
	s.span(Vector3(-1.17, 0.0, 0.0), Vector3(1.17, 0.26, 0.05), "red", 0.01)
	s.span(Vector3(-1.10, 0.05, 0.0495), Vector3(-0.46, 0.21, 0.053), "red", 0.006)
	s.span(Vector3(0.62, 0.05, 0.0495), Vector3(1.10, 0.21, 0.053), "red", 0.006)
	for x: float in [-1.10, -0.40, 0.40, 1.10]:
		s.span(Vector3(x - 0.03, 0.24, 0.0), Vector3(x + 0.03, 1.10, 0.05), "red", 0.010)
		s.level = FineSolid.NEAR
		s.span(Vector3(x - 0.05, 0.256, -0.004), Vector3(x + 0.05, 0.266, 0.054), "red", 0.003)
		s.level = FineSolid.ALL
	for y: float in [0.62, 1.08]:
		s.span(Vector3(-1.13, y, 0.0), Vector3(1.13, y + 0.05, 0.05), "red", 0.010)
	s.level = FineSolid.NEAR
	for i in 19:
		s.rod(Vector3(-0.36 + i * 0.04, 0.67, 0.025), Vector3(-0.36 + i * 0.04, 1.08, 0.025), 0.0022, "black", 4)
	for i in 10:
		s.rod(Vector3(-0.37, 0.69 + i * 0.04, 0.027), Vector3(0.37, 0.69 + i * 0.04, 0.027), 0.0022, "black", 4)
	Fittings.plate(s, Vector3(0.86, 0.13, 0.054), Vector3.BACK, Vector2(0.17, 0.055), "#e2a512:0.5:0.0:0.6", [["CHAIN OR STRAP ALL FOUR", 0.020, 0.018, INK], ["WHEELS BEFORE YOU DRIVE", 0.020, -0.016, INK]])
	Fittings.plate(s, Vector3(-0.78, 0.13, 0.054), Vector3.BACK, Vector2(0.17, 0.055), "decal", [["MOST ON THE BED", 0.019, 0.022, INK], ["10,000 LB", 0.030, -0.020, "red"]])
	s.level = FineSolid.ALL
	# The winch, and a fairlead with rollers that the rope comes out of.
	Fittings.winch(s, Vector3(0.0, 0.175, 0.24), 0.20, 0.080)
	s.span(Vector3(-0.30, 0.0, 0.10), Vector3(0.30, 0.014, 0.38), "frame", 0.004)
	for x: float in [-0.20, 0.20]:
		s.box(Vector3(x, 0.080, 0.405), Vector3(0.010, 0.066, 0.022), "frame", 0.006)
	s.rod(Vector3(-0.19, 0.055, 0.405), Vector3(0.19, 0.055, 0.405), 0.020, "steel", 14)
	s.rod(Vector3(-0.19, 0.120, 0.405), Vector3(0.19, 0.120, 0.405), 0.012, "steel", 10)
	# The roller at the tail, in its two ears, and the stripes under it.
	s.rod(Vector3(-1.0, -0.02, LONG - 0.02), Vector3(1.0, -0.02, LONG - 0.02), 0.022, "steel", 14)
	for x: float in [-1.02, 0.0, 1.02]:
		s.box(Vector3(x, -0.028, LONG - 0.025), Vector3(0.014, 0.024, 0.026), "frame", 0.005)
	_stripes(s, -1.1, 1.0, -0.10, -0.045, LONG - 0.02)
	_c.bed = s.whole()
	return _c.bed


## A grab hook on the end of a chain, as wide as a hand.
static func _grab(s: FineSolid, p: Vector3) -> void:
	var pts := []
	for i in 9:
		var a := lerpf(PI * 0.5, -PI * 0.75, i / 8.0)
		pts.append(p + Vector3(cos(a) * 0.026, -0.035 + sin(a) * 0.030, 0))
	s.tube([p + Vector3(0, 0.030, 0), p] + pts, [0.008, 0.009, 0.010, 0.011, 0.012, 0.012, 0.011, 0.010, 0.009, 0.008, 0.005], CHAIN, 7)


## The boom, along +Z from its hinge, and the part that slides out of it.
static func boom(inner: bool) -> ArrayMesh:
	var k := "boom%s" % inner
	if not _c.has(k):
		var s := FineSolid.new()
		s.thrifty = true
		if inner:
			s.span(Vector3(-0.085, -0.095, 0.2), Vector3(0.085, 0.095, 3.20), "white", 0.012)
			# Marks that say how far it is out.
			for i in 8:
				Fittings.words(s, Vector3(0.0855, 0.0, 2.75 - i * 0.30), Vector3.RIGHT, str(i + 1), 0.055, INK)
				Fittings.words(s, Vector3(-0.0855, 0.0, 2.75 - i * 0.30), Vector3.LEFT, str(i + 1), 0.055, INK)
			# The head: two cheeks, a sheave with a groove that the rope runs over, its pin, and a guard.
			for e: float in [-1.0, 1.0]:
				s.plate(PackedVector2Array([Vector2(3.02, -0.10), Vector2(3.30, -0.10), Vector2(3.40, -0.02), Vector2(3.40, 0.08), Vector2(3.32, 0.15), Vector2(3.02, 0.11)]), minf(e * 0.092, e * 0.112), maxf(e * 0.092, e * 0.112), "red")
				s.turned(Vector3(e * 0.112, 0.03, 3.25), Vector3(e, 0, 0), [Vector2(0.036, 0.0), Vector2(0.036, 0.010), Vector2(0.024, 0.016), Vector2(0.0, 0.016)], STEEL, 14)
				s.level = FineSolid.NEAR
				for z: float in [3.07, 3.14]:
					s.bolt(Vector3(e * 0.112, -0.05, z), Vector3(e, 0, 0), 0.010)
				s.level = FineSolid.ALL
			s.turned(Vector3(0, 0.03, 3.25), Vector3.RIGHT, [Vector2(0.0, -0.034), Vector2(0.100, -0.034), Vector2(0.104, -0.026), Vector2(0.084, -0.006), Vector2(0.084, 0.006), Vector2(0.104, 0.026), Vector2(0.100, 0.034), Vector2(0.0, 0.034)], STEEL, 26)
			s.rod(Vector3(-0.09, 0.125, 3.33), Vector3(0.09, 0.125, 3.33), 0.012, STEEL, 8)
			s.rod(Vector3(0, 0.123, 0.4), Vector3(0, 0.134, 3.25), 0.0065, Fittings.ROPE, 6)
			# Where the rope comes down to the hook.
			s.rod(Vector3(0, 0.03, 3.338), Vector3(0, -0.17, 3.300), 0.0065, Fittings.ROPE, 6)
			Fittings.work_lamp(s, Vector3(0, -0.145, 3.02), Vector3(0, -0.85, 0.5).normalized(), Vector2(0.060, 0.038))
		else:
			s.span(Vector3(-0.12, -0.13, -0.15), Vector3(0.12, 0.13, 2.92), "red", 0.015)
			# The collar at its mouth with the pads the inner one slides on, and stiffeners along the sides.
			s.span(Vector3(-0.135, -0.145, 2.84), Vector3(0.135, 0.145, 2.95), "red", 0.010)
			s.span(Vector3(-0.095, -0.108, 2.945), Vector3(0.095, 0.108, 2.953), "black", 0.002)
			for e: float in [-1.0, 1.0]:
				var o := Vector3(e, 0, 0)
				s.span(Vector3(minf(e * 0.12, e * 0.128), -0.030, 0.25), Vector3(maxf(e * 0.12, e * 0.128), 0.030, 2.60), "red", 0.004)
				s.turned(Vector3(e * 0.12, 0, 0), o, [Vector2(0.080, 0.0), Vector2(0.080, 0.012), Vector2(0.0, 0.012)], "red", 18)
				s.level = FineSolid.NEAR
				for q: Vector2 in [Vector2(-0.10, 2.87), Vector2(0.10, 2.87), Vector2(-0.10, 2.92), Vector2(0.10, 2.92)]:
					s.bolt(Vector3(e * 0.135, q.x, q.y), o, 0.009)
				s.level = FineSolid.ALL
				for i in 6:
					s.box(Vector3(e * 0.1205, -0.085, 0.55 + i * 0.36), Vector3(0.0012, 0.018, 0.09), "decal" if i % 2 else "#a01510:0.3", 0.0)
				Fittings.words(s, Vector3(e * 0.1206, 0.075, 1.45), o, "KEEP OUT FROM UNDER THE BOOM", 0.036, PAPER, 1.1)
			# The cylinder that raises it, in its ears, with the bright rod out of its end.
			s.box(Vector3(0, -0.155, 1.30), Vector3(0.050, 0.040, 0.060), "red", 0.012)
			s.rod(Vector3(0, -0.215, 0.34), Vector3(0, -0.195, 0.98), 0.055, "frame", 18)
			s.rod(Vector3(0, -0.195, 0.98), Vector3(0, -0.185, 1.27), 0.030, "rod", 14)
			s.rod(Vector3(-0.065, -0.180, 1.30), Vector3(0.065, -0.180, 1.30), 0.022, STEEL, 12)
			Fittings.hose(s, [Vector3(0.05, -0.20, 0.92), Vector3(0.10, -0.17, 0.80), Vector3(0.105, -0.15, 0.5), Vector3(0.09, -0.17, 0.10)], 0.010)
			# The rope along its top, over two small rollers.
			s.rod(Vector3(0, 0.150, -0.30), Vector3(0, 0.150, 2.95), 0.0065, Fittings.ROPE, 6)
			for z: float in [-0.08, 1.5, 2.80]:
				s.rod(Vector3(-0.030, 0.139, z), Vector3(0.030, 0.139, z), 0.009, STEEL, 8)
				for e: float in [-1.0, 1.0]:
					s.box(Vector3(e * 0.034, 0.142, z), Vector3(0.004, 0.018, 0.014), "red", 0.002)
		_c[k] = s.whole()
	return _c[k]


## The wheel-lift's bar across, with the two arms that go round the tires.
static func bar(arms: bool) -> ArrayMesh:
	var k := "bar%s" % arms
	if not _c.has(k):
		var s := FineSolid.new()
		s.thrifty = true
		if arms:
			# An L of thick tube, with a pad of rubber on the inside, the pin that holds it and a strap over the tire.
			for e: float in [-1.0, 1.0]:
				s.span(Vector3(e * 0.78 - 0.15, -0.040, 0.305), Vector3(e * 0.78 + 0.18, 0.040, 0.375), "yellow", 0.018)
				s.span(Vector3(minf(e * 0.93, e * 0.99), -0.040, -0.10), Vector3(maxf(e * 0.93, e * 0.99), 0.040, 0.375), "yellow", 0.018)
				s.span(Vector3(e * 0.78 - 0.13, -0.030, 0.296), Vector3(e * 0.78 + 0.13, 0.030, 0.306), "rubber", 0.003)
				s.box(Vector3(e * 0.96, 0.0, -0.10), Vector3(0.042, 0.052, 0.050), "frame", 0.010)
				s.rod(Vector3(e * 0.96, -0.02, -0.09), Vector3(e * 0.96, 0.095, -0.09), 0.012, STEEL, 10)
				Fittings.ring(s, Vector3(e * 0.96, 0.085, -0.09), Vector3(0, 0, 1), Vector3.UP, 0.022)
				s.level = FineSolid.NEAR
				s.plate(PackedVector2Array([Vector2(0.24, -0.004), Vector2(0.31, -0.004), Vector2(0.31, 0.004), Vector2(0.24, 0.004)]), minf(e * 0.86, e * 0.94), maxf(e * 0.86, e * 0.94), "yellow")
				for i in 4:
					s.box(Vector3(e * 0.78 - 0.09 + i * 0.06, 0.0, 0.3755), Vector3(0.015, 0.030, 0.0008), INK, 0.0)
				s.level = FineSolid.ALL
		else:
			s.span(Vector3(-1.0, -0.055, -0.40), Vector3(1.0, 0.055, -0.28), "frame", 0.016)
			# Its middle turns on a pin between two plates.
			for y: float in [-0.068, 0.062]:
				s.span(Vector3(-0.17, y, -0.47), Vector3(0.17, y + 0.012, -0.255), "frame", 0.004)
			s.turned(Vector3(0, 0.074, -0.34), Vector3.UP, [Vector2(0.050, 0.0), Vector2(0.050, 0.012), Vector2(0.032, 0.022), Vector2(0.0, 0.022)], STEEL, 16)
			# The arm it slides on, worn bright where it runs in the sleeve, with holes for the locking pin.
			s.span(Vector3(-0.09, -0.06, -2.6), Vector3(0.09, 0.06, -0.36), "#8a8780:0.34:0.75:0.8", 0.010)
			for i in 6:
				s.box(Vector3(0, 0.0605, -0.62 - i * 0.30), Vector3(0.016, 0.0006, 0.016), "#0b0b0c:0.9", 0.0)
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * 1.003, 0, -0.34), Vector3(0.005, 0.050, 0.055), "yellow", 0.003)
				# A cradle for the tire: a curved plate with ribs, and the socket the arm goes into.
				s.plate(PackedVector2Array([Vector2(-0.42, 0.052), Vector2(-0.28, 0.052), Vector2(-0.268, 0.066), Vector2(-0.30, 0.074), Vector2(-0.42, 0.105), Vector2(-0.432, 0.098)]), e * 0.78 - 0.14, e * 0.78 + 0.14, "yellow")
				s.span(Vector3(e * 0.78 - 0.14, -0.045, -0.288), Vector3(e * 0.78 + 0.14, 0.055, -0.272), "yellow", 0.004)
				s.box(Vector3(e * 0.96, 0.0, -0.225), Vector3(0.046, 0.056, 0.060), "frame", 0.010)
				s.level = FineSolid.NEAR
				for i in 5:
					s.box(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(e * 0.78 - 0.11 + i * 0.055, 0.092, -0.36)), Vector3(0.006, 0.004, 0.055), "yellow", 0.002)
				for x: float in [0.35, 0.55]:
					s.bolt(Vector3(e * x, 0.055, -0.34), Vector3.UP, 0.012)
				s.level = FineSolid.ALL
				# A chain with its hook lies along the bar.
				Fittings.chain(s, [Vector3(e * 0.20, 0.064, -0.315), Vector3(e * 0.40, 0.064, -0.318), Vector3(e * 0.60, 0.064, -0.312)])
				Fittings.ring(s, Vector3(e * 0.62, 0.0, -0.28), Vector3.BACK, Vector3.DOWN, 0.030)
		_c[k] = s.whole()
	return _c[k]


## The hook on the end of the rope, along -Z, with its latch, swivel and the thimble the rope is spliced round, and the
## two short chains of a bridle with a J on each.
static func hook() -> ArrayMesh:
	if not _c.has("hook"):
		var s := FineSolid.new()
		s.thrifty = true
		var pts := [Vector3(0, 0, 0.055), Vector3(0, 0, 0.030)]
		var fat := [0.011, 0.012]
		for i in 13:
			var a := lerpf(PI * 0.62, -PI * 0.90, i / 12.0)
			pts.append(Vector3(0, -0.028 + sin(a) * 0.043, -0.036 + cos(a) * 0.047))
			fat.append([0.013, 0.014, 0.015, 0.016, 0.0165, 0.017, 0.017, 0.0165, 0.016, 0.015, 0.013, 0.011, 0.007][i])
		s.tube(pts, fat, "red", 10)
		s.turned(Vector3(0, 0, 0.055), Vector3.BACK, [Vector2(0.0, -0.004), Vector2(0.020, -0.004), Vector2(0.024, 0.004), Vector2(0.024, 0.018), Vector2(0.016, 0.026), Vector2(0.0, 0.026)], STEEL, 14)
		# The latch over its mouth, on a spring.
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.85), Vector3(0, -0.032, 0.004)), Vector3(0.0095, 0.0022, 0.030), STEEL, 0.002)
		s.rod(Vector3(-0.013, -0.006, 0.026), Vector3(0.013, -0.006, 0.026), 0.0045, STEEL, 8)
		var eye := []
		for i in 13:
			var a := TAU * i / 12.0
			eye.append(Vector3(sin(a) * 0.019, 0, 0.102 - cos(a) * 0.024))
		s.tube(eye, 0.0065, Fittings.ROPE, 6, false)
		s.rod(Vector3(0, 0, 0.128), Vector3(0, 0, 0.180), 0.0125, "#a9a294:0.4:0.7:0.6", 10)
		s.level = FineSolid.NEAR
		for i in 3:
			s.rod(Vector3(0, 0, 0.138 + i * 0.013), Vector3(0, 0, 0.143 + i * 0.013), 0.0135, "#8d877a:0.5:0.7:0.8", 10)
		s.level = FineSolid.ALL
		for e: float in [-1.0, 1.0]:
			var line := [Vector3(e * 0.012, -0.072, -0.045), Vector3(e * 0.10, -0.092, -0.09), Vector3(e * 0.21, -0.082, -0.145), Vector3(e * 0.30, -0.045, -0.188)]
			Fittings.chain(s, line, 0.032, 0.0040)
			var j := []
			for i in 8:
				var a := lerpf(0.0, PI * 1.05, i / 7.0)
				j.append(Vector3(e * (0.30 + 0.05 * i / 7.0), -0.045 + 0.028 * (1.0 - cos(a)) * 0.9, -0.188 - sin(a) * 0.035 - 0.012 * i / 7.0))
			s.tube(j, 0.0075, STEEL, 7)
		_c.hook = s.whole()
	return _c.hook


## A tool as it is held or stands in its locker: long ones along -Z.
static func tool(name_: String) -> ArrayMesh:
	var k := "t_" + name_
	if not _c.has(k):
		_c[k] = TowTools.make(name_)
	return _c[k]
