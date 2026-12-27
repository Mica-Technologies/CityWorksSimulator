class_name VacBody
extends RefCounted
## What makes a truck a combination cleaner for storm drains, at real sizes: a blower behind the cab that pulls through the
## boom, a round tank for what comes up, tanks of clean water along both sides of it, and a reel of jetting hose on the front
## bumper. The tank tips for its door to empty. Every part that moves is a mesh of its own, about where it turns.

const HINGE := Vector3(0, 1.10, 2.80)      # the tank tips about it
const LID := Vector3(0, 2.74, 3.03)        # and its door hangs here
const MID := 1.98                           # the middle of the tank, and how thick it is
const R := 0.77
const BOOM := Vector3(0, 3.02, 0.42)       # what the boom turns on, on the tank
const LONG := 2.62                          # of its outer pipe
const OUT := 2.70                           # how far the inner one comes out of it
const REEL := Vector3(0, 1.02, -4.72)
const RAM_A := Vector3(0.93, 2.30, 2.12)
const RAM_B := Vector3(0.93, 2.22, 3.09)
const BAR := Vector3(0, 0.63, -0.10)       # how far the arrow bar of the sweeper is moved
const W := 1.15
const ALU := "#b9bec3:0.32:0.75:0.6"
static var _c: Dictionary = Vehicles.also({})


static func _keep(key: String, make: Callable) -> ArrayMesh:
	if not _c.has(key):
		var s := Solid.new()
		make.call(s)
		_c[key] = s.mesh()
	return _c[key]


## Along X, whichever side it is on.
static func _span(s: Solid, k: float, x0: float, x1: float, lo: Vector2, hi: Vector2, what: String, r := 0.01) -> void:
	s.span(Vector3(minf(k * x0, k * x1), lo.x, lo.y), Vector3(maxf(k * x0, k * x1), hi.x, hi.y), what, r)


## A water tank from behind: flat outside, hollow where the round one lies.
static func _saddle(k: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(k * 0.62, 1.17), Vector2(k * 1.12, 1.17), Vector2(k * W, 1.21), Vector2(k * W, 1.82), Vector2(k * 1.11, 1.88), Vector2(k * 0.86, 1.88)])
	for i in 5:
		var a := lerpf(-0.10, -0.78, i / 4.0)
		out.append(Vector2(k * cos(a) * (R + 0.05), MID + sin(a) * (R + 0.05)))
	return out


# ---------------------------------------------------------------- what stays on the frame

static func fixed() -> ArrayMesh:
	return _keep("fixed", func(s: Solid) -> void:
		DutyCab.frame(s, SweepBody.REAR, 2.95)
		_blower(s)
		for k: float in [-1.0, 1.0]:
			_flank(s, k)
		_front(s)
		# The bumper behind, with a step and a tow hook, and what the lamps sit on.
		s.span(Vector3(-1.13, 0.66, 2.96), Vector3(1.13, 0.90, 3.08), "white", 0.012)
		SweepBody.chevrons(s, -1.12, 1.12, 0.67, 0.89, 3.081, 0.13)
		s.span(Vector3(-0.42, 0.44, 2.90), Vector3(0.42, 0.50, 3.16), "worn", 0.008)
		for x: float in [-0.36, 0.36]:
			s.rod(Vector3(x, 0.48, 2.98), Vector3(x, 0.70, 2.98), 0.018, "frame", 8)
		for k: float in [-1.0, 1.0]:
			_span(s, k, 0.90, 1.13, Vector2(0.92, 2.96), Vector2(1.14, 3.05), "black", 0.012))


## Behind the cab: a white housing with the blower in it, its silencer on top, and on the right the place to work it from.
static func _blower(s: Solid) -> void:
	var line := PackedVector2Array([Vector2(-1.06, 1.00), Vector2(-0.22, 1.00), Vector2(-0.22, 2.42), Vector2(-0.36, 2.56), Vector2(-0.88, 2.56), Vector2(-1.06, 2.38)])
	SweepBody._slab(s, line, 1.06, 0.03, "white")
	s.rod(Vector3(-0.62, 2.70, -0.62), Vector3(0.42, 2.70, -0.62), 0.155, "#2a2b2d:0.65:0.2", 22)
	for x: float in [-0.44, 0.24]:
		s.turned(Vector3(x, 2.70, -0.62), Vector3.RIGHT, [Vector2(0.158, -0.02), Vector2(0.164, -0.02), Vector2(0.164, 0.02), Vector2(0.158, 0.02)], "steel", 22)
		s.span(Vector3(x - 0.03, 2.54, -0.70), Vector3(x + 0.03, 2.58, -0.54), "steel", 0.004)
	s.tube([Vector3(-0.60, 2.70, -0.62), Vector3(-0.72, 2.71, -0.62), Vector3(-0.78, 2.78, -0.62), Vector3(-0.78, 2.98, -0.62), Vector3(-0.78, 3.05, -0.57)], 0.062, "#7a5a3c:0.75:0.3", 12)
	# The duct over to the front of the tank, with the seal it parts at.
	s.tube([Vector3(0.52, 2.40, -0.30), Vector3(0.52, 2.44, -0.14), Vector3(0.40, 2.40, -0.02)], 0.115, "steel", 16)
	s.turned(Vector3(0.40, 2.40, -0.04), Vector3.BACK, [Vector2(0.10, -0.03), Vector2(0.155, -0.03), Vector2(0.155, 0.03), Vector2(0.10, 0.03)], "rubber", 20)
	for k: float in [-1.0, 1.0]:
		var x := k * 1.061
		var seam := [Vector3(x, 1.08, -1.00), Vector3(x, 2.34, -1.00), Vector3(x, 2.48, -0.86), Vector3(x, 2.48, -0.40), Vector3(x, 2.38, -0.28), Vector3(x, 1.08, -0.28)]
		s.tube(seam + [seam[0]], 0.004, "#0a0a0b:0.9", 5, false)
		for y: float in [1.24, 2.20]:
			s.box(Vector3(x, y, -0.995), Vector3(0.007, 0.022, 0.045), "steel", 0.004)
	# Louvers on the driver's side.
	s.span(Vector3(-1.066, 1.36, -0.92), Vector3(-1.060, 2.06, -0.36), "#0b0c0d:0.9", 0.0)
	for i in 10:
		s.box(Transform3D(Basis(Vector3.BACK, 0.5), Vector3(-1.072, 1.40 + i * 0.069, -0.64)), Vector3(0.004, 0.022, 0.28), "white", 0.002)
	# The panel on the right: gauges, levers, a red button, the hook of the remote.
	s.span(Vector3(1.055, 1.74, -0.92), Vector3(1.072, 2.12, -0.36), "#33363a:0.5:0.3", 0.006)
	for i in 3:
		var at := Vector3(1.072, 2.02, -0.82 + i * 0.18)
		s.turned(at, Vector3.RIGHT, [Vector2(0.052, 0.0), Vector2(0.052, 0.014), Vector2(0.044, 0.016)], "chrome", 18)
		s.turned(at, Vector3.RIGHT, [Vector2(0.044, 0.010), Vector2(0.0, 0.010)], "#eceae2:0.4:0:0.3", 18)
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.5 + i), at + Vector3(0.012, 0, 0)), Vector3(0.001, 0.034, 0.003), "red", 0.0)
	for i in 5:
		var z := -0.84 + i * 0.075
		s.rod(Vector3(1.07, 1.84, z), Vector3(1.125, 1.875, z), 0.007, "chrome", 6)
		s.turned(Vector3(1.125, 1.875, z), Vector3.RIGHT, [Vector2(0.0, -0.014), Vector2(0.016, 0.0), Vector2(0.0, 0.016)], "red" if i == 4 else "black", 10)
	s.turned(Vector3(1.072, 1.85, -0.42), Vector3.RIGHT, [Vector2(0.030, 0.0), Vector2(0.030, 0.020), Vector2(0.0, 0.026)], "red", 14)
	s.rod(Vector3(1.06, 1.66, -0.62), Vector3(1.13, 1.68, -0.62), 0.010, "steel", 8)


static func _flank(s: Solid, k: float) -> void:
	var x := k * W
	# The water: two tanks to a side, held down by straps, with a sight glass, and the stripe of the fleet along them.
	for q: Vector2 in [Vector2(-0.08, 1.20), Vector2(1.26, 2.56)]:
		s.wall(_saddle(k), q.x, q.y, "white")
		for z: float in [q.x + 0.24, q.y - 0.24]:
			_span(s, k, W - 0.004, W + 0.006, Vector2(1.18, z - 0.025), Vector2(1.86, z + 0.025), ALU, 0.003)
			_span(s, k, 0.88, W + 0.004, Vector2(1.876, z - 0.025), Vector2(1.886, z + 0.025), ALU, 0.003)
	_span(s, k, W, W + 0.0035, Vector2(1.255, -0.08), Vector2(1.385, 2.56), DutyCab.paint(), 0.0)
	_span(s, k, W, W + 0.0028, Vector2(1.225, -0.08), Vector2(1.415, 2.56), "decal", 0.0)
	s.rod(Vector3(x + k * 0.012, 1.46, 0.05), Vector3(x + k * 0.012, 1.80, 0.05), 0.010, "#9fc4d6:0.15", 8)
	# Where hydrant water goes in, on the driver's side; a drain cock on the other.
	if k < 0.0:
		s.tube([Vector3(-0.98, 1.88, 0.46), Vector3(-1.00, 1.98, 0.46), Vector3(-1.10, 2.00, 0.46), Vector3(-1.20, 1.96, 0.46), Vector3(-1.21, 1.60, 0.46), Vector3(-1.21, 1.06, 0.46)], 0.034, "steel", 10)
		s.turned(Vector3(-1.21, 1.00, 0.46), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.048, 0.0), Vector2(0.053, 0.02), Vector2(0.048, 0.07)], "red", 14)
	# The shelf under them, lamps' places and tape.
	_span(s, k, 0.60, W + 0.004, Vector2(1.125, -0.10), Vector2(1.17, 2.62), "frame", 0.008)
	for i in 14:
		_span(s, k, W + 0.004, W + 0.007, Vector2(1.135, 0.20 + i * 0.12), Vector2(1.162, 0.32 + i * 0.12), SweepBody.ORANGE if i % 2 else "decal", 0.0)
	# Boxes for tools before the wheels, and behind them.
	if k < 0.0:
		_span(s, k, 0.56, 1.13, Vector2(0.58, -0.96), Vector2(0.98, 0.0), "black", 0.014)
	else:
		s.rod(Vector3(0.82, 0.70, -0.96), Vector3(0.82, 0.70, -0.02), 0.235, "steel", 26)
		for z: float in [-0.80, -0.18]:
			s.turned(Vector3(0.82, 0.70, z), Vector3.BACK, [Vector2(0.238, -0.025), Vector2(0.243, -0.025), Vector2(0.243, 0.025), Vector2(0.238, 0.025)], "frame", 26)
	for q: Array in [[0.12, 0.70, 0.56], [2.22, 2.88, 0.72]]:
		_span(s, k, 0.56, 1.13, Vector2(q[2], q[0]), Vector2(1.10, q[1]), "white", 0.014)
		_span(s, k, 1.128, 1.134, Vector2(float(q[2]) + 0.05, float(q[0]) + 0.05), Vector2(1.05, float(q[1]) - 0.05), "white", 0.004)
		s.box(Vector3(k * 1.140, 1.00, (float(q[0]) + float(q[1])) / 2.0), Vector3(0.008, 0.018, 0.045), "chrome", 0.005)
	var arc := []
	for i in 15:
		var a := lerpf(0.05, PI - 0.05, i / 14.0)
		arc.append(Vector2(SweepBody.REAR + cos(a) * 0.64, 0.45 + sin(a) * 0.635))
	s.sheet(arc, minf(k * 0.58, k * W), maxf(k * 0.58, k * W), 0.010, "black")
	s.span(Vector3(minf(k * 0.62, k * 1.14), 0.20, 2.135), Vector3(maxf(k * 0.62, k * 1.14), 0.90, 2.147), "rubber", 0.004)
	# The rail the tank rests on and the shoulder of its hinge.
	_span(s, k, 0.36, 0.50, Vector2(1.04, 0.10), Vector2(1.15, 2.60), "frame", 0.01)
	s.rod(Vector3(k * 0.40, HINGE.y, HINGE.z), Vector3(k * 0.62, HINGE.y, HINGE.z), 0.055, "steel", 14)
	# Pipes for the tube to be made longer, on the driver's side; a cone holder on the other.
	if k < 0.0:
		for i in 2:
			s.tube([Vector3(-1.235, 1.62 + i * 0.0, 0.62 + i * 0.90), Vector3(-1.235, 1.62, 1.42 + i * 0.90)], 0.085, ALU, 16, false)
			for z: float in [0.64, 1.40]:
				s.turned(Vector3(-1.235, 1.62, z + i * 0.90), Vector3.BACK, [Vector2(0.086, -0.02), Vector2(0.105, -0.02), Vector2(0.105, 0.02), Vector2(0.086, 0.02)], ALU, 16)


## The arms on the bumper that the reel hangs in, a guide for the hose, and the pump's pipe to it.
static func _front(s: Solid) -> void:
	for k: float in [-1.0, 1.0]:
		_span(s, k, 0.47, 0.52, Vector2(0.52, -4.44), Vector2(0.66, -4.02), "white", 0.01)
		s.plate(PackedVector2Array([Vector2(-4.44, 0.52), Vector2(-4.36, 0.66), Vector2(-4.62, 1.10), Vector2(-4.80, 1.12), Vector2(-4.84, 0.96), Vector2(-4.66, 0.52)]), minf(k * 0.47, k * 0.51), maxf(k * 0.47, k * 0.51), "white")
		s.turned(Vector3(k * 0.51, REEL.y, REEL.z), Vector3.RIGHT * k, [Vector2(0.07, 0.0), Vector2(0.065, 0.025), Vector2(0.03, 0.035), Vector2(0.0, 0.035)], "steel", 16)
	s.rod(Vector3(-0.47, 0.58, -4.52), Vector3(0.47, 0.58, -4.52), 0.035, "frame", 10)
	s.rod(Vector3(-0.47, 1.40, -5.06), Vector3(0.47, 1.40, -5.06), 0.012, "chrome", 8)
	for k: float in [-1.0, 1.0]:
		s.tube([Vector3(k * 0.49, 1.08, -4.76), Vector3(k * 0.49, 1.34, -4.92), Vector3(k * 0.47, 1.40, -5.06)], 0.014, "steel", 6)
	s.span(Vector3(-0.07, 1.36, -5.10), Vector3(0.07, 1.44, -5.02), "steel", 0.01)
	s.tube([Vector3(0.55, REEL.y, REEL.z), Vector3(0.60, REEL.y, REEL.z), Vector3(0.62, 0.90, -4.62), Vector3(0.62, 0.62, -4.40), Vector3(0.62, 0.58, -4.10)], 0.022, "hose", 8)


# ---------------------------------------------------------------- the tank

static func tank() -> ArrayMesh:
	return _keep("tank", func(s: Solid) -> void:
		s.at = Transform3D(Basis.IDENTITY, -HINGE)
		s.turned(Vector3(0, MID, 0), Vector3.BACK, [Vector2(0.0, -0.10), Vector2(0.36, -0.07), Vector2(0.62, 0.02), Vector2(0.735, 0.13), Vector2(R, 0.24), Vector2(R, 2.94)], "white", 44)
		s.turned(Vector3(0, MID, 2.98), Vector3.BACK, [Vector2(R, -0.05), Vector2(R + 0.055, -0.045), Vector2(R + 0.055, 0.045), Vector2(R - 0.02, 0.045)], "white", 44, true)
		for z: float in [0.30, 1.00, 1.70, 2.40]:
			s.turned(Vector3(0, MID, z), Vector3.BACK, [Vector2(R, -0.03), Vector2(R + 0.030, -0.026), Vector2(R + 0.030, 0.026), Vector2(R, 0.03)], "white", 44, true)
		# What it lies on.
		for k: float in [-1.0, 1.0]:
			_span(s, k, 0.34, 0.52, Vector2(1.15, 0.14), Vector2(1.40, 2.86), "white", 0.01)
			s.rod(Vector3(k * 0.64, HINGE.y, HINGE.z), Vector3(k * 0.36, HINGE.y, HINGE.z), 0.075, "white", 14)
			s.box(Vector3(k * 0.80, RAM_A.y, RAM_A.z), Vector3(0.10, 0.05, 0.06), "white", 0.01)
			s.rod(Vector3(k * 0.86, RAM_A.y, RAM_A.z), Vector3(k * 1.00, RAM_A.y, RAM_A.z), 0.022, "steel", 10)
		# On top: the turret of the boom, a walk with rails to it, the bracket the boom rests in.
		s.turned(Vector3(0, 2.72, BOOM.z), Vector3.UP, [Vector2(0.30, 0.0), Vector2(0.30, 0.07), Vector2(0.24, 0.08), Vector2(0.21, 0.10), Vector2(0.21, 0.16), Vector2(0.0, 0.16)], "white", 28)
		for i in 10:
			var a := TAU * i / 10.0
			SweepBody._bolt(s, Vector3(cos(a) * 0.265, 2.80, BOOM.z + sin(a) * 0.265), Vector3.UP)
		for x: float in [-0.12, 0.12]:
			s.rod(Vector3(x, 2.70, 2.62), Vector3(x, 2.98, 2.62), 0.018, "steel", 8)
		s.span(Vector3(-0.16, 2.80, 2.59), Vector3(0.16, 2.84, 2.65), "rubber", 0.006)
		# The bracket of the arrow bar, and the beacon's.
		s.box(Vector3(0, 2.855, 3.035), Vector3(0.70, 0.040, 0.030), "black", 0.006)
		for x: float in [-0.52, 0.52]:
			s.span(Vector3(x - 0.02, 2.50, 2.99), Vector3(x + 0.02, 2.83, 3.02), "steel", 0.004)
		SweepBody.cage(s, Vector3(-0.60, 2.93, 2.80))
		s.rod(Vector3(-0.60, 2.55, 2.80), Vector3(-0.60, 2.92, 2.80), 0.022, "steel", 8)
		# A glass to see how full it is.
		s.rod(Vector3(0.70, 2.20, -0.02 + 0.16), Vector3(0.52, 2.52, 0.14), 0.010, "#9fc4d6:0.15", 8)
		s.box(Vector3(0, 2.50, 3.05), Vector3(0.045, 0.036, 0.035), "black", 0.008))


## Round like the tank and hung at the top, with clamps round its rim and a pipe to let water off.
static func door() -> ArrayMesh:
	return _keep("door", func(s: Solid) -> void:
		s.at = Transform3D(Basis.IDENTITY, -LID)
		s.turned(Vector3(0, MID, 3.03), Vector3.BACK, [Vector2(R + 0.05, 0.0), Vector2(R + 0.05, 0.045), Vector2(R - 0.03, 0.055), Vector2(0.60, 0.13), Vector2(0.34, 0.19), Vector2(0.0, 0.21)], "white", 44)
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			if sin(a) > 0.8:
				continue
			var at := Vector3(cos(a) * (R + 0.035), MID + sin(a) * (R + 0.035), 3.06)
			s.box(Transform3D(Basis(Vector3.BACK, a), at), Vector3(0.05, 0.030, 0.035), "steel", 0.006)
			s.rod(at + Vector3(0, 0, 0.03), at + Vector3(0, 0, 0.075), 0.012, "worn", 6)
		for x: float in [-0.22, 0.22]:
			s.span(Vector3(x - 0.03, LID.y - 0.10, 3.00), Vector3(x + 0.03, LID.y + 0.05, 3.10), "white", 0.008)
		s.rod(Vector3(-0.26, LID.y, LID.z), Vector3(0.26, LID.y, LID.z), 0.020, "steel", 10)
		for k: float in [-1.0, 1.0]:
			s.box(Vector3(k * 0.82, RAM_B.y, RAM_B.z - 0.01), Vector3(0.07, 0.045, 0.035), "white", 0.008)
			s.rod(Vector3(k * 0.86, RAM_B.y, RAM_B.z), Vector3(k * 1.00, RAM_B.y, RAM_B.z), 0.022, "steel", 10)
		# Rings of tape, a handle, the pipe with its valve.
		s.tube([Vector3(0.30, 1.42, 3.17), Vector3(0.30, 1.42, 3.27), Vector3(0.30, 1.34, 3.30), Vector3(0.30, 1.16, 3.30)], 0.050, "steel", 12)
		s.rod(Vector3(0.30, 1.42, 3.24), Vector3(0.42, 1.42, 3.24), 0.010, "red", 6)
		for y: float in [1.86, 2.02]:
			s.span(Vector3(-0.34, y, 3.215), Vector3(0.34, y + 0.07, 3.246), SweepBody.ORANGE, 0.0))


static func barrel() -> ArrayMesh:
	return _keep("barrel", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			var x := k * RAM_A.x
			s.rod(Vector3(x, 0, 0.0), Vector3(x, 0, 0.84), 0.038, "white", 14)
			s.rod(Vector3(x, 0, 0.82), Vector3(x, 0, 0.88), 0.043, "grey", 14)
			s.box(Vector3(x, 0, 0), Vector3(0.020, 0.040, 0.040), "white", 0.016))


static func ram() -> ArrayMesh:
	return _keep("ram", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			var x := k * RAM_A.x
			s.rod(Vector3(x, 0, 0), Vector3(x, 0, -0.76), 0.022, "rod", 12)
			s.box(Vector3(x, 0, 0), Vector3(0.020, 0.036, 0.036), "steel", 0.016))


# ---------------------------------------------------------------- the boom and the reel

## The outer pipe of the boom, along Z from what it turns on, with its beam, the ram that lifts it and the bend into the tank.
static func boom() -> ArrayMesh:
	return _keep("boom", func(s: Solid) -> void:
		s.turned(Vector3(0, -0.14, 0), Vector3.UP, [Vector2(0.20, 0.0), Vector2(0.20, 0.05), Vector2(0.14, 0.06), Vector2(0.14, 0.12)], "grey", 24)
		s.tube([Vector3(0, -0.10, 0), Vector3(0, 0.04, 0.02), Vector3(0, 0.10, 0.12), Vector3(0, 0.10, LONG)], 0.118, "white", 20)
		s.turned(Vector3(0, 0.10, LONG), Vector3.BACK, [Vector2(0.118, -0.05), Vector2(0.142, -0.05), Vector2(0.142, 0.03), Vector2(0.108, 0.03)], ALU, 20)
		s.span(Vector3(-0.05, -0.07, 0.14), Vector3(0.05, 0.0, LONG - 0.06), "white", 0.01)
		for z: float in [0.55, 1.40, 2.25]:
			s.turned(Vector3(0, 0.10, z), Vector3.BACK, [Vector2(0.119, -0.02), Vector2(0.126, -0.02), Vector2(0.126, 0.02), Vector2(0.119, 0.02)], ALU, 20)
		for k: float in [-1.0, 1.0]:
			s.span(Vector3(k * 0.085 - 0.012, -0.12, -0.06), Vector3(k * 0.085 + 0.012, 0.06, 0.16), "white", 0.006)
			_span(s, k, 0.117, 0.121, Vector2(0.075, 0.75), Vector2(0.125, 2.05), SweepBody.ORANGE, 0.0)
		s.tube([Vector3(0.14, 0.02, 0.20), Vector3(0.14, 0.02, LONG - 0.2)], 0.014, "hose", 6))


## What slides out of it, about the end of the boom when it is in: the bend, a length of ribbed hose and a lamp.
static func inner() -> ArrayMesh:
	return _keep("inner", func(s: Solid) -> void:
		s.tube([Vector3(0, 0.10, -OUT + 0.02), Vector3(0, 0.10, 0.10), Vector3(0, 0.08, 0.22), Vector3(0, 0.0, 0.30), Vector3(0, -0.10, 0.32)], 0.100, ALU, 18)
		for i in 5:
			s.turned(Vector3(0, -0.12 - i * 0.035, 0.32), Vector3.DOWN, [Vector2(0.100, 0.0), Vector2(0.116, 0.010), Vector2(0.116, 0.022), Vector2(0.100, 0.034)], "hose", 16)
		s.box(Vector3(0, 0.215, 0.05), Vector3(0.05, 0.012, 0.08), "steel", 0.004))


## The reel, about its axle: two rims and what is left of the hose on it.
static func reel() -> ArrayMesh:
	return _keep("reel", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			var ring := []
			for i in 25:
				ring.append(Vector3(k * 0.43, cos(TAU * i / 24.0) * 0.40, sin(TAU * i / 24.0) * 0.40))
			s.tube(ring, 0.017, "white", 7, false)
			for i in 6:
				var a := TAU * i / 6.0
				s.rod(Vector3(k * 0.43, cos(a) * 0.05, sin(a) * 0.05), Vector3(k * 0.43, cos(a) * 0.395, sin(a) * 0.395), 0.013, "white", 6)
		s.rod(Vector3(-0.46, 0, 0), Vector3(0.46, 0, 0), 0.045, "steel", 14)
		# Lay by lay, so that it reads as hose.
		var line := [Vector2(0.10, -0.415), Vector2(0.29, -0.415)]
		for i in 18:
			var x := -0.415 + i * 0.0461
			line.append_array([Vector2(0.314, x + 0.012), Vector2(0.314, x + 0.034), Vector2(0.298, x + 0.046)])
		line.append(Vector2(0.10, 0.415))
		s.turned(Vector3.ZERO, Vector3.RIGHT, line, "#d9651a:0.55", 22)
		s.rod(Vector3(0.10, 0.325, 0.0), Vector3(0.10, 0.18, 0.30), 0.020, "#d9651a:0.55", 8))


# ---------------------------------------------------------------- the lamps, and from far away

## On the frame, so that they stay where they are when the tank tips.
static func lamps() -> Dictionary:
	var out := {}
	for kind: String in ["left", "right", "tail", "brake", "back", "amber"]:
		out[kind] = Solid.new()
	for k: float in [-1.0, 1.0]:
		(out["left" if k < 0.0 else "right"] as Solid).box(Vector3(k * 1.015, 1.090, 3.056), Vector3(0.085, 0.026, 0.010), "lens", 0.007)
		(out.brake as Solid).box(Vector3(k * 1.015, 1.030, 3.056), Vector3(0.085, 0.026, 0.010), "lens", 0.007)
		(out.back as Solid).box(Vector3(k * 1.015, 0.970, 3.056), Vector3(0.085, 0.020, 0.010), "lens", 0.007)
		(out.tail as Solid).box(Vector3(k * 1.155, 1.146, 2.50), Vector3(0.006, 0.014, 0.040), "lens", 0.004)
		(out.amber as Solid).box(Vector3(k * 1.155, 1.146, 0.02), Vector3(0.006, 0.014, 0.040), "lens", 0.004)
	for x: float in [-0.19, 0.0, 0.19]:
		(out.tail as Solid).box(Vector3(x, 0.965, 3.085), Vector3(0.042, 0.018, 0.008), "lens", 0.006)
	return out


static func far() -> ArrayMesh:
	return _keep("far", func(s: Solid) -> void:
		DutyCab.far(s, SweepBody.REAR)
		s.span(Vector3(-1.06, 1.00, -1.06), Vector3(1.06, 2.54, -0.22), "white", 0.0)
		s.turned(Vector3(0, MID, 0), Vector3.BACK, [Vector2(0.0, -0.10), Vector2(0.62, 0.02), Vector2(R, 0.24), Vector2(R, 3.06), Vector2(0.0, 3.22)], "white", 12)
		for k: float in [-1.0, 1.0]:
			_span(s, k, 0.60, W, Vector2(1.13, -0.08), Vector2(1.88, 2.56), "white", 0.0)
			_span(s, k, W, W + 0.004, Vector2(1.255, -0.08), Vector2(1.385, 2.56), DutyCab.paint(), 0.0)
			_span(s, k, 0.56, 1.13 if k < 0.0 else 1.04, Vector2(0.58, -0.96), Vector2(1.10, 0.70), "black", 0.0)
			_span(s, k, 0.56, 1.13, Vector2(0.72, 2.22), Vector2(1.10, 2.88), "white", 0.0)
		SweepBody.chevrons(s, -1.12, 1.12, 0.67, 0.89, 3.08, 0.40)
		s.span(Vector3(-0.70, 2.81, 3.00), Vector3(0.70, 2.90, 3.06), "black", 0.0)
		s.rod(Vector3(0, 3.12, 0.42), Vector3(0, 3.12, 3.20), 0.12, "white", 6)
		s.rod(Vector3(0, 2.72, 0.42), Vector3(0, 3.02, 0.42), 0.22, "white", 6)
		s.rod(Vector3(-0.44, REEL.y, REEL.z), Vector3(0.44, REEL.y, REEL.z), 0.36, "#d9651a:0.55", 9))
