class_name CompactBody
extends RefCounted
## A small sweeper for the places a truck does not fit, at real sizes: 1.3 m wide, with one seat in the middle of a glass cab
## that stands over the front wheels, two brooms out in front of it, a suction nozzle between the axles and a hopper that tips
## to the back. Nose along -Z, wheels on y = 0. Every part that moves is a mesh of its own, about where it turns.

const W := 0.64                       # half of it
const NOSE := -1.72
const BACK := -0.50                   # the wall behind the seat
const AXLE := -1.02
const REAR := 0.80
const TYRE := 0.33
const FLOOR := 0.46
const BELT := 0.98
const ROOF := 1.98
const SILL := 0.70                    # the foot of the windshield
const HINGE := Vector3(0, 0.80, 1.50)      # the hopper tips about it
const LID := Vector3(0, 1.57, 1.62)        # and its door hangs here
const BROOM := Vector3(0.60, 0, -1.86)
const BRUSH := 0.75                    # its brooms beside those of the big one
const HEAD_Z := -0.14
const HOSE_TOP := 0.80
const RAM_A := Vector3(0.42, 0.62, 0.42)
const RAM_B := Vector3(0.42, 0.82, -0.12)
## Where the driver has everything.
const SEAT := {"eye": Vector3(0, 1.56, -0.78), "rim": Vector3(0, 1.045, -1.22), "box": Vector3(0.40, 0.94, -0.92), "screen": Vector3(0.40, 1.18, -1.36), "side": 0.0, "front": -1.62, "belt": 1.12, "w": W, "dash": Vector3(0, 1.043, -1.3735)}
static var _c: Dictionary = Vehicles.also({})


static func _keep(key: String, make: Callable) -> ArrayMesh:
	if not _c.has(key):
		var s := Solid.new()
		make.call(s)
		_c[key] = s.mesh()
	return _c[key]


static func _span(s: Solid, k: float, x0: float, x1: float, lo: Vector2, hi: Vector2, what: String, r := 0.01) -> void:
	s.span(Vector3(minf(k * x0, k * x1), lo.x, lo.y), Vector3(maxf(k * x0, k * x1), hi.x, hi.y), what, r)


# ---------------------------------------------------------------- the cab

## The windshield, from over the brooms to the roof: it bows forward in the middle.
static func _pane(u: float, v: float, out := 0.0) -> Vector3:
	var x := lerpf(-1.0, 1.0, u)
	return Vector3(x * lerpf(W - 0.03, W - 0.09, v), lerpf(SILL, ROOF - 0.14, v), NOSE + 0.05 + 0.22 * v * v - 0.09 * (1.0 - x * x) - out)


## The panel under it.
static func _nose(x: float, y: float, out := 0.0) -> Vector3:
	var q := x / W
	return Vector3(x, y, NOSE + 0.05 - 0.09 * (1.0 - q * q) - 0.025 * sin(clampf((y - 0.40) / (SILL - 0.40), 0.0, 1.0) * PI) - out)


## A side of the cab from the front bumper to the wall behind the seat, cut out over the wheel.
static func _flank() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(NOSE + 0.05, 0.40), Vector2(NOSE + 0.05, BELT), Vector2(BACK, BELT), Vector2(BACK, 0.40)])
	for i in 13:
		var a := lerpf(0.18, PI - 0.18, i / 12.0)
		out.append(Vector2(AXLE + cos(a) * 0.40, TYRE + sin(a) * 0.40))
	return out


## The paint, the glass and the room.
static func cab() -> Array[ArrayMesh]:
	if _c.has("cab"):
		return _c.cab
	var s := Solid.new()
	var g := Solid.new()
	var inner := func(p: Vector3) -> Vector3: return p + Vector3(0, 0, 1.0)
	DutyCab.grid(s, "white", 14, 5, func(u: float, v: float) -> Vector3: return _nose(lerpf(-W, W, u), lerpf(0.40, SILL, v)), inner)
	g.use("screen")
	DutyCab.grid(g, "screen", 14, 6, func(u: float, v: float) -> Vector3: return _pane(u, v), inner)
	var rim := []
	for i in 13:
		rim.append(_pane(i / 12.0, 0.0, 0.003))
	for i in 5:
		rim.append(_pane(1.0, (i + 1) / 5.0, 0.003))
	for i in 12:
		rim.append(_pane(1.0 - (i + 1) / 12.0, 1.0, 0.003))
	for i in 5:
		rim.append(_pane(0.0, 1.0 - (i + 1) / 5.0, 0.003))
	s.tube(rim, 0.013, "rubber", 6, false)
	for k: float in [-1.0, 1.0]:
		_side(s, g, k)
	# The roof hangs over the glass a little.
	var dome := func(q: Vector3) -> Vector3:
		var x := q.x / (W - 0.05)
		return Vector3(q.x, q.y - (0.025 * x * x if q.y > 0.0 else 0.0), q.z - (0.07 * (1.0 - x * x) if q.z < -0.3 else 0.0))
	s.box(Vector3(0, ROOF - 0.07, -1.02), Vector3(W - 0.05, 0.065, 0.54), "white", 0.045, 6, dome)
	# An air conditioner on it.
	s.box(Vector3(0, ROOF + 0.045, -0.82), Vector3(0.30, 0.055, 0.24), "white", 0.035, 2)
	for i in 6:
		s.box(Vector3(0, ROOF + 0.045, -1.062 - i * 0.001 + 0.0), Vector3(0.24 - i * 0.03, 0.034 - i * 0.005, 0.003), "black" if i % 2 == 0 else "trim", 0.0)
	s.span(Vector3(-W + 0.04, 0.42, BACK - 0.04), Vector3(W - 0.04, 1.34, BACK), "white", 0.01)
	for k: float in [-1.0, 1.0]:
		_span(s, k, 0.34, W - 0.07, Vector2(1.34, BACK - 0.04), Vector2(ROOF - 0.12, BACK), "white", 0.0)
	s.span(Vector3(-0.34, 1.74, BACK - 0.04), Vector3(0.34, ROOF - 0.12, BACK), "white", 0.0)
	g.quad(Vector3(-0.34, 1.34, BACK - 0.02), Vector3(0.34, 1.34, BACK - 0.02), Vector3(0.34, 1.74, BACK - 0.02), Vector3(-0.34, 1.74, BACK - 0.02), Vector3.BACK)
	# One long wiper, and black round the lamps.
	s.tube([_pane(0.16, 0.02, 0.03), _pane(0.30, 0.03, 0.026), _pane(0.50, 0.04, 0.020)], 0.008, "trim", 6)
	s.tube([_pane(0.28, 0.035, 0.014), _pane(0.46, 0.045, 0.014), _pane(0.64, 0.05, 0.014), _pane(0.84, 0.06, 0.014)], 0.008, "black", 6)
	for k: float in [-1.0, 1.0]:
		DutyCab.grid(s, "#141517:0.5", 5, 2, func(u: float, v: float) -> Vector3: return _nose(k * lerpf(0.30, 0.61, u), lerpf(0.47, 0.63, v), 0.004), inner)
	# The bumper, which the arms of the brooms are bolted to.
	s.box(Vector3(0, 0.385, NOSE + 0.03), Vector3(W - 0.02, 0.055, 0.06), DutyCab.GREY, 0.025, 6, func(q: Vector3) -> Vector3: return Vector3(q.x, q.y, q.z - 0.09 * (1.0 - pow(q.x / W, 2.0))))
	s.box(_nose(0, 0.55, 0.004), Vector3(0.12, 0.055, 0.004), "decal", 0.003)
	var i := Solid.new()
	_room(i)
	_c.cab = [s.mesh(), g.mesh(Solid.glass()), i.mesh()] as Array[ArrayMesh]
	return _c.cab


static func _side(s: Solid, g: Solid, k: float) -> void:
	s.plate(_flank(), k * (W - 0.035), k * W, "white")
	# The liner over the wheel.
	var arc := []
	for i in 13:
		var a := lerpf(0.0, PI, i / 12.0)
		arc.append(Vector2(AXLE - cos(a) * 0.395, TYRE + sin(a) * 0.395))
	s.sheet(arc, minf(k * 0.34, k * (W - 0.01)), maxf(k * 0.34, k * (W - 0.01)), 0.008, "black")
	var top := W - 0.09
	var foot := Vector3(k * (W - 0.03), SILL, NOSE + 0.055)
	s.tube([foot, Vector3(k * (W - 0.04), BELT + 0.1, NOSE + 0.085), Vector3(k * (top + 0.005), ROOF - 0.12, NOSE + 0.275)], 0.034, "white", 10)
	s.tube([Vector3(k * (W - 0.03), BELT, -0.62), Vector3(k * top, ROOF - 0.12, -0.63)], 0.030, "white", 10)
	s.tube([Vector3(k * (W - 0.04), 0.42, BACK - 0.03), Vector3(k * (W - 0.04), BELT, BACK - 0.03), Vector3(k * (top - 0.01), ROOF - 0.12, BACK - 0.04)], 0.036, "white", 10)
	# The door is nearly all glass, in a rubber, and below it goes over the wheel.
	var at := func(z: float, y: float) -> Vector3: return Vector3(k * lerpf(W - 0.012, top + 0.012, (y - BELT) / (ROOF - 0.12 - BELT)), y, z)
	var pane := [at.call(-1.60, BELT + 0.02), at.call(-0.68, BELT + 0.02), at.call(-0.68, ROOF - 0.17), at.call(-1.43, ROOF - 0.17), at.call(-1.52, BELT + 0.52)]
	g.use("screen")
	var o := Vector3(k, 0.05, 0).normalized()
	for i in range(1, pane.size() - 1):
		g.tri(pane[0], pane[i], pane[i + 1], o, o, o)
	g.quad(at.call(-0.59, BELT + 0.02), at.call(-0.54, BELT + 0.02), at.call(-0.54, ROOF - 0.17), at.call(-0.59, ROOF - 0.17), o)
	s.tube(pane + [pane[0]], 0.012, "rubber", 6, false)
	var gap := []
	for q: Vector2 in [Vector2(-1.61, BELT - 0.01), Vector2(-1.61, 0.80), Vector2(-1.52, 0.765), Vector2(-0.70, 0.765), Vector2(-0.64, 0.80), Vector2(-0.64, BELT - 0.01)]:
		gap.append(Vector3(k * (W + 0.0005), q.y, q.x))
	s.tube(gap, 0.004, "#0a0a0b:0.9", 5)
	s.box(Vector3(k * (W + 0.012), 0.925, -0.74), Vector3(0.010, 0.013, 0.055), "black", 0.007)
	s.tube([Vector3(k * W, 0.90, -0.575), Vector3(k * (W + 0.045), 0.94, -0.575), Vector3(k * (W + 0.040), 1.50, -0.58), Vector3(k * (W - 0.05), 1.54, -0.58)], 0.011, "chrome", 8)
	# A step behind the wheel, and a mirror on an arm.
	_span(s, k, 0.46, W + 0.02, Vector2(0.38, -0.60), Vector2(0.405, BACK), "worn", 0.005)
	s.tube([Vector3(k * (W - 0.07), 1.66, NOSE + 0.24), Vector3(k * (W + 0.10), 1.70, NOSE + 0.08), Vector3(k * (W + 0.12), 1.58, NOSE + 0.06)], 0.011, "trim", 8)
	s.box(Vector3(k * (W + 0.12), 1.44, NOSE + 0.06), Vector3(0.070, 0.135, 0.032), "trim", 0.028)
	Fittings.mirror(s, Transform3D(Basis.IDENTITY, Vector3(k * (W + 0.12), 1.44, NOSE + 0.0925)), Vector2(0.060, 0.120), 0.16, W)
	# The stripe with its two thin lines, under the glass.
	for q: Array in [[0.825, 0.895, DutyCab.paint()], [0.815, 0.821, "#c9ccce:0.2:0.5:0.4"], [0.899, 0.905, "#c9ccce:0.2:0.5:0.4"]]:
		_span(s, k, W, W + 0.002, Vector2(q[0], NOSE + 0.07), Vector2(q[1], BACK - 0.01), q[2], 0.0)


static func _room(i: Solid) -> void:
	i.span(Vector3(-W + 0.05, FLOOR - 0.03, NOSE + 0.06), Vector3(W - 0.05, FLOOR, BACK - 0.05), "trim", 0.0)
	for k: float in [-1.0, 1.0]:
		# What covers the wheels beside the feet.
		_span(i, k, 0.33, W - 0.05, Vector2(FLOOR, -1.44), Vector2(0.75, -0.60), "trim", 0.03)
		_span(i, k, W - 0.055, W - 0.038, Vector2(0.72, NOSE + 0.08), Vector2(BELT, BACK - 0.05), "dash", 0.006)
		i.tube([Vector3(k * (W - 0.065), BELT, NOSE + 0.10), Vector3(k * (W - 0.13), ROOF - 0.15, NOSE + 0.30)], 0.030, "liner", 8)
		_span(i, k, 0.36, W - 0.11, Vector2(1.34, BACK - 0.055), Vector2(ROOF - 0.14, BACK - 0.042), "liner", 0.0)
	i.span(Vector3(-W + 0.10, ROOF - 0.155, NOSE + 0.28), Vector3(W - 0.10, ROOF - 0.135, BACK - 0.04), "liner", 0.004)
	i.span(Vector3(-W + 0.06, FLOOR, BACK - 0.055), Vector3(W - 0.06, 1.34, BACK - 0.042), "liner", 0.0)
	# The dash is only as wide as the wheel: beside it one looks down at the brooms.
	i.box(Vector3(0, 0.88, NOSE + 0.24), Vector3(0.27, 0.13, 0.13), "dash", 0.05, 2)
	i.box(Vector3(0, 0.62, NOSE + 0.22), Vector3(0.14, 0.17, 0.09), "dash", 0.04)
	i.box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 1.01, -1.43)), Vector3(0.24, 0.10, 0.05), "dash", 0.03)
	i.box(Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 1.041, -1.376)), Vector3(0.205, 0.072, 0.004), "screen", 0.0)
	i.tube([Vector3(0, FLOOR + 0.05, -1.46), Vector3(0, 1.03, -1.235)], 0.030, "trim", 10)
	TrashModels._seat(i, 0.0, FLOOR + 0.27, -0.76)
	# The switches at the right hand, and the screen before them.
	i.box(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.40, 0.86, -0.92)), Vector3(0.135, 0.075, 0.20), "trim", 0.03)
	i.box(Vector3(0.40, 0.76, -0.90), Vector3(0.05, 0.09, 0.06), "trim", 0.02)
	i.box(readout().translated_local(Vector3(0, 0, -0.001)), Vector3(0.155, 0.105, 0.018), "trim", 0.014)
	i.tube([Vector3(0.40, 1.10, -1.38), Vector3(0.36, 0.94, -1.44)], 0.014, "trim", 8)
	for x: float in [-0.10, 0.11]:
		i.box(Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(x, FLOOR + 0.08, -1.42)), Vector3(0.035, 0.055, 0.008), "black", 0.006)


static func readout() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -0.45) * Basis(Vector3.RIGHT, -0.22), SEAT.screen)


## The lamps of the cab by their kind.
static func lamps() -> Dictionary:
	var out := {}
	for kind: String in ["head", "left", "right", "amber"]:
		out[kind] = Solid.new()
	var inner := func(p: Vector3) -> Vector3: return p + Vector3(0, 0, 1.0)
	for k: float in [-1.0, 1.0]:
		DutyCab.grid(out.head, "lens", 4, 2, func(u: float, v: float) -> Vector3: return _nose(k * lerpf(0.325, 0.495, u), lerpf(0.49, 0.61, v), 0.010), inner)
		DutyCab.grid(out["left" if k < 0.0 else "right"], "lens", 2, 2, func(u: float, v: float) -> Vector3: return _nose(k * lerpf(0.515, 0.595, u), lerpf(0.49, 0.61, v), 0.010), inner)
		(out.amber as Solid).box(Vector3(k * 0.44, ROOF - 0.030, NOSE + 0.26), Vector3(0.040, 0.018, 0.030), "lens", 0.014)
	return out


# ---------------------------------------------------------------- what stays on the frame

static func fixed() -> ArrayMesh:
	return _keep("fixed", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			_span(s, k, 0.26, 0.33, Vector2(0.34, NOSE + 0.08), Vector2(0.44, 1.58), "frame", 0.01)
			# The clean water, on both sides between the wheels, with a lid and a strap.
			_span(s, k, 0.36, W - 0.01, Vector2(0.38, -0.40), Vector2(0.74, 0.34), "#c4c8c6:0.5", 0.05)
			for z: float in [-0.24, 0.18]:
				_span(s, k, 0.355, W - 0.004, Vector2(0.375, z - 0.02), Vector2(0.745, z + 0.02), "black", 0.012)
			var fender := []
			for i in 13:
				var a := lerpf(0.05, PI - 0.05, i / 12.0)
				fender.append(Vector2(REAR - cos(a) * 0.40, TYRE + sin(a) * 0.40))
			s.sheet(fender, minf(k * 0.36, k * W), maxf(k * 0.36, k * W), 0.016, "black")
			s.span(Vector3(minf(k * 0.40, k * 0.60), 0.16, 1.24), Vector3(maxf(k * 0.40, k * 0.60), 0.42, 1.252), "rubber", 0.003)
			# What the hopper turns on, and the foot of its ram.
			_span(s, k, 0.30, 0.38, Vector2(0.42, 1.42), Vector2(0.86, 1.58), "frame", 0.012)
			_span(s, k, 0.33, 0.45, Vector2(0.44, 0.38), Vector2(0.60, 0.46), "frame", 0.010)
			s.rod(Vector3(k * 0.36, RAM_A.y, RAM_A.z), Vector3(k * 0.47, RAM_A.y, RAM_A.z), 0.018, "steel", 8)
		for z: float in [AXLE, REAR]:
			s.rod(Vector3(-0.44, TYRE, z), Vector3(0.44, TYRE, z), 0.045, "frame", 10)
			for x: float in [-0.29, 0.29]:
				for i in 2:
					s.box(Vector3(x, 0.29 - i * 0.02, z), Vector3(0.028, 0.008, 0.30 - i * 0.10), "frame", 0.002)
		for z: float in [-0.62, 0.42, 1.30]:
			s.span(Vector3(-0.28, 0.36, z - 0.03), Vector3(0.28, 0.42, z + 0.03), "frame", 0.006)
		# Diesel, on the right behind the wheel.
		s.span(Vector3(0.38, 0.43, 1.27), Vector3(0.635, 0.71, 1.57), "black", 0.03)
		# The engine lies low behind, with its radiator between the wheels.
		s.box(Vector3(0, 0.55, 0.86), Vector3(0.24, 0.16, 0.30), "#3a3d40:0.6:0.3", 0.03)
		s.box(Vector3(0.05, 0.71, 0.86), Vector3(0.12, 0.03, 0.22), "worn", 0.015)
		s.turned(Vector3(0, 0.55, 0.55), Vector3.FORWARD, [Vector2(0.14, 0.0), Vector2(0.14, 0.03), Vector2(0.05, 0.04), Vector2(0.0, 0.04)], "black", 18)
		s.tube([Vector3(-0.18, 0.48, 1.10), Vector3(-0.22, 0.34, 1.28), Vector3(-0.22, 0.32, 1.66)], 0.028, "#7a5a3c:0.75:0.3", 10)
		# Behind the cab the fan, with its louvers.
		s.span(Vector3(-0.58, 0.78, BACK + 0.02), Vector3(0.58, 1.74, -0.31), "white", 0.03)
		for k: float in [-1.0, 1.0]:
			_span(s, k, 0.579, 0.583, Vector2(0.92, BACK + 0.05), Vector2(1.60, -0.34), "#0b0c0d:0.9", 0.0)
			for i in 9:
				s.box(Transform3D(Basis(Vector3.BACK, k * -0.5), Vector3(k * 0.588, 0.96 + i * 0.075, -0.395)), Vector3(0.004, 0.022, 0.055), "white", 0.002)
		s.turned(Vector3(0.26, 1.74, -0.40), Vector3.UP, [Vector2(0.075, 0.0), Vector2(0.075, 0.12), Vector2(0.095, 0.13), Vector2(0.095, 0.16), Vector2(0.0, 0.18)], "black", 16)
		# The bumper behind, with the places of the lamps.
		s.span(Vector3(-W + 0.01, 0.42, 1.60), Vector3(W - 0.01, 0.62, 1.665), "white", 0.014)
		SweepBody.chevrons(s, -0.30, 0.30, 0.43, 0.61, 1.6655, 0.11)
		for k: float in [-1.0, 1.0]:
			_span(s, k, 0.33, W - 0.02, Vector2(0.45, 1.66), Vector2(0.59, 1.678), "black", 0.012)
		s.span(Vector3(-0.14, 0.28, 1.56), Vector3(0.14, 0.40, 1.575), "decal", 0.003)
		s.tube([Vector3(-0.05, 0.42, 1.62), Vector3(-0.05, 0.38, 1.72), Vector3(0.05, 0.38, 1.72), Vector3(0.05, 0.42, 1.62)], 0.012, "steel", 8))


## On the bumper behind.
static func back_lamps() -> Dictionary:
	var out := {}
	for kind: String in ["left", "right", "tail", "brake", "back"]:
		out[kind] = Solid.new()
	for k: float in [-1.0, 1.0]:
		(out["left" if k < 0.0 else "right"] as Solid).box(Vector3(k * 0.565, 0.52, 1.682), Vector3(0.040, 0.050, 0.008), "lens", 0.007)
		(out.brake as Solid).box(Vector3(k * 0.480, 0.545, 1.682), Vector3(0.036, 0.026, 0.008), "lens", 0.007)
		(out.tail as Solid).box(Vector3(k * 0.480, 0.490, 1.682), Vector3(0.036, 0.022, 0.008), "lens", 0.007)
		(out.back as Solid).box(Vector3(k * 0.390, 0.52, 1.682), Vector3(0.036, 0.050, 0.008), "lens", 0.007)
	return out


# ---------------------------------------------------------------- the hopper

static func _box_line() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-0.27, 0.80), Vector2(-0.27, 1.64), Vector2(-0.13, 1.80), Vector2(1.36, 1.80), Vector2(1.61, 1.60), Vector2(1.61, 0.84), Vector2(1.50, 0.76), Vector2(0.10, 0.76)])


static func hopper() -> ArrayMesh:
	return _keep("hopper", func(s: Solid) -> void:
		s.at = Transform3D(Basis.IDENTITY, -HINGE)
		SweepBody._slab(s, _box_line(), W - 0.01, 0.035, "white")
		for k: float in [-1.0, 1.0]:
			var x := k * (W - 0.01)
			for q: Array in [[0.93, 1.03, "#e2580a:0.32:0:0.5"], [0.915, 0.923, "#c9ccce:0.2:0.5:0.4"], [1.037, 1.045, "#c9ccce:0.2:0.5:0.4"]]:
				s.span(Vector3(minf(x, x + k * 0.002), q[0], -0.22), Vector3(maxf(x, x + k * 0.002), q[1], 1.56), q[2], 0.0)
			DutyCab.badge(s, Vector3(x + k * 0.0022, 1.38, 0.10), k, 0.125)
			# A hatch to look in by, with two hinges and a catch.
			var seam := [Vector3(x, 1.18, 0.78), Vector3(x, 1.66, 0.78), Vector3(x, 1.66, 1.30), Vector3(x, 1.18, 1.30)]
			s.tube(seam + [seam[0]], 0.004, "#0a0a0b:0.9", 5, false)
			for z: float in [0.88, 1.20]:
				s.box(Vector3(x, 1.665, z), Vector3(0.008, 0.018, 0.04), "steel", 0.004)
			s.box(Vector3(x, 1.215, 1.04), Vector3(0.012, 0.022, 0.035), "black", 0.006)
			s.span(Vector3(minf(k * 0.30, k * 0.46), 0.78, RAM_B.z - 0.04), Vector3(maxf(k * 0.30, k * 0.46), 0.86, RAM_B.z + 0.04), "frame", 0.01)
		# The lid on top, and what carries the beacon and the lights to the back.
		s.box(Vector3(0, 1.81, 0.50), Vector3(0.36, 0.014, 0.36), "white", 0.010)
		for x: float in [-0.22, 0.22]:
			s.box(Vector3(x, 1.826, 0.13), Vector3(0.035, 0.012, 0.025), "steel", 0.005)
		s.span(Vector3(-0.56, 1.79, 1.26), Vector3(0.56, 1.83, 1.36), "white", 0.010)
		s.box(Vector3(0, 1.865, 1.355), Vector3(0.545, 0.034, 0.024), "black", 0.006)
		s.box(Vector3(0, 1.735, 1.475), Vector3(0.035, 0.030, 0.030), "black", 0.007))


static func door() -> ArrayMesh:
	return _keep("door", func(s: Solid) -> void:
		s.at = Transform3D(Basis.IDENTITY, -LID)
		s.wall(PackedVector2Array([Vector2(-0.57, 0.88), Vector2(0.57, 0.88), Vector2(0.57, 1.54), Vector2(0.52, 1.58), Vector2(-0.52, 1.58), Vector2(-0.57, 1.54)]), 1.612, 1.650, "white")
		SweepBody.chevrons(s, -0.55, 0.55, 0.90, 1.34, 1.6505, 0.13)
		s.tube([Vector3(-0.57, 0.88, 1.63), Vector3(0.57, 0.88, 1.63), Vector3(0.57, 1.54, 1.63), Vector3(-0.57, 1.54, 1.63), Vector3(-0.57, 0.88, 1.63)], 0.013, "rubber", 6, false)
		for x: float in [-0.36, 0.36]:
			s.box(Vector3(x, 1.585, 1.635), Vector3(0.05, 0.020, 0.030), "steel", 0.008)
			s.box(Vector3(x, 0.89, 1.658), Vector3(0.022, 0.045, 0.012), "steel", 0.005))


static func beacon_at() -> Vector3:
	return Vector3(0, 1.83, 1.18)


## Both cylinders under the hopper, half a metre long, and the rods in them, a metre long: those are drawn as long as they are out.
static func barrel() -> ArrayMesh:
	return _keep("barrel", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			s.rod(Vector3(k * RAM_A.x, 0, 0), Vector3(k * RAM_A.x, 0, 0.46), 0.034, "white", 12)
			s.rod(Vector3(k * RAM_A.x, 0, 0.44), Vector3(k * RAM_A.x, 0, 0.48), 0.038, "grey", 12))


static func ram() -> ArrayMesh:
	return _keep("ram", func(s: Solid) -> void:
		for k: float in [-1.0, 1.0]:
			s.rod(Vector3(k * RAM_A.x, 0, 0), Vector3(k * RAM_A.x, 0, -1.0), 0.020, "rod", 10))


# ---------------------------------------------------------------- what is on the street

## The nozzle that is dragged along between the wheels, on two rollers.
static func head() -> ArrayMesh:
	return _keep("head", func(s: Solid) -> void:
		SweepBody._slab(s, PackedVector2Array([Vector2(-0.19, 0.045), Vector2(-0.15, 0.17), Vector2(-0.08, 0.22), Vector2(0.08, 0.22), Vector2(0.15, 0.17), Vector2(0.19, 0.045)]), 0.55, 0.010, "#1c1d1f:0.55:0.15")
		for z: float in [-0.188, 0.188]:
			s.span(Vector3(-0.55, 0.0, z - 0.006), Vector3(0.55, 0.09, z + 0.006), "rubber", 0.002)
			for i in 6:
				SweepBody._bolt(s, Vector3(-0.475 + i * 0.19, 0.075, z), Vector3(0, 0.2, signf(z)), 0.009)
		for k: float in [-1.0, 1.0]:
			s.rod(Vector3(k * 0.558, 0.055, 0.06), Vector3(k * 0.598, 0.055, 0.06), 0.055, "rubber", 14)
			s.rod(Vector3(k * 0.550, 0.055, 0.06), Vector3(k * 0.602, 0.055, 0.06), 0.018, "steel", 8)
			s.tube([Vector3(k * 0.24, 0.18, -0.14), Vector3(k * 0.24, 0.36, -0.40)], 0.016, "black", 8)
		s.turned(Vector3(0, 0.20, 0), Vector3.UP, [Vector2(0.17, 0.0), Vector2(0.155, 0.03), Vector2(0.125, 0.06), Vector2(0.122, 0.16)], "black", 18))


## The hose from the nozzle up into the hopper, a metre long.
static func hoses() -> ArrayMesh:
	return _keep("hoses", func(s: Solid) -> void:
		var pts := []
		var rs := []
		for i in 31:
			var u := i / 30.0
			pts.append(Vector3(0, -u, lerpf(-0.10, HEAD_Z, smoothstep(0.0, 1.0, u))))
			rs.append(0.122 + (0.010 if i % 2 else 0.0))
		s.tube(pts, rs, "hose", 16, false))


## What carries a broom: a motor on top, and an arm in two parts back to the bumper. For the right side.
static func arm() -> ArrayMesh:
	return _keep("arm", func(s: Solid) -> void:
		s.rod(Vector3(0, 0.25, 0), Vector3(0, 0.30, 0), 0.042, "black", 12)
		s.rod(Vector3(0, 0.30, 0), Vector3(0, 0.40, 0), 0.056, "#2a2b2d:0.5:0.2", 14)
		s.tube([Vector3(-0.02, 0.35, 0.02), Vector3(-0.16, 0.40, 0.08), Vector3(-0.30, 0.38, 0.16)], 0.028, "black", 8)
		s.tube([Vector3(0.02, 0.39, 0.03), Vector3(-0.10, 0.46, 0.09), Vector3(-0.28, 0.42, 0.17)], 0.009, "hose", 5)
		s.tube([Vector3(0.0, 0.39, 0.05), Vector3(-0.13, 0.44, 0.11), Vector3(-0.28, 0.40, 0.19)], 0.009, "hose", 5)
		s.tube([Vector3(0.07, 0.30, -0.09), Vector3(0.07, 0.33, -0.25), Vector3(0.05, 0.28, -0.34)], 0.006, "steel", 5))


static func wheel(back: bool) -> ArrayMesh:
	return _keep("wheel%d" % int(back), func(s: Solid) -> void:
		var line := []
		for q: Array in [[0.19, -0.080], [0.26, -0.092], [0.305, -0.090], [0.322, -0.078], [TYRE, -0.058], [TYRE, 0.058], [0.322, 0.078], [0.305, 0.090], [0.26, 0.092], [0.19, 0.080]]:
			line.append(Vector2(q[0], q[1]))
		s.turned(Vector3.ZERO, Vector3.RIGHT, line, "rubber", 32)
		for x: float in [-0.032, 0.0, 0.032]:
			s.turned(Vector3.ZERO, Vector3.RIGHT, [Vector2(TYRE + 0.001, x - 0.004), Vector2(TYRE + 0.001, x + 0.004)], "#060606:0.95", 32)
		for i in 28:
			var a := TAU * i / 28.0
			for e: float in [-0.068, 0.068]:
				s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(e, cos(a) * 0.321, sin(a) * 0.321)), Vector3(0.012, 0.008, 0.015), "rubber", 0.0)
		s.turned(Vector3.ZERO, Vector3.RIGHT, [Vector2(0.198, 0.082), Vector2(0.198, 0.072), Vector2(0.178, 0.064), Vector2(0.168, 0.020), Vector2(0.125, 0.048 if back else 0.064), Vector2(0.07, 0.052 if back else 0.072), Vector2(0.062, 0.085), Vector2(0.0, 0.092)], "rim", 28)
		s.turned(Vector3.ZERO, Vector3.LEFT, [Vector2(0.198, 0.080), Vector2(0.17, 0.02), Vector2(0.0, 0.02)], "frame", 20)
		for i in 5:
			var a := TAU * i / 5.0
			s.rod(Vector3(0.04, cos(a) * 0.098, sin(a) * 0.098), Vector3(0.078, cos(a) * 0.098, sin(a) * 0.098), 0.011, "steel", 6))


## From far away.
static func far() -> ArrayMesh:
	return _keep("far", func(s: Solid) -> void:
		var inner := func(p: Vector3) -> Vector3: return p + Vector3(0, 0, 1.0)
		DutyCab.grid(s, "white", 4, 1, func(u: float, v: float) -> Vector3: return _nose(lerpf(-W, W, u), lerpf(0.36, SILL, v)), inner)
		DutyCab.grid(s, "#14181c:0.2", 4, 2, func(u: float, v: float) -> Vector3: return _pane(u, v), inner)
		s.span(Vector3(-W, 0.72, NOSE + 0.06), Vector3(W, BELT, BACK), "white", 0.0)
		s.plate(PackedVector2Array([Vector2(NOSE + 0.07, BELT), Vector2(-0.60, BELT), Vector2(-0.60, ROOF - 0.13), Vector2(NOSE + 0.28, ROOF - 0.13)]), -W + 0.04, W - 0.04, "#14181c:0.2")
		s.span(Vector3(-W + 0.04, 0.42, -0.60), Vector3(W - 0.04, ROOF - 0.13, BACK), "white", 0.0)
		s.span(Vector3(-W + 0.05, ROOF - 0.13, NOSE + 0.18), Vector3(W - 0.05, ROOF, BACK), "white", 0.0)
		s.span(Vector3(-0.30, ROOF, -1.06), Vector3(0.30, ROOF + 0.10, -0.58), "white", 0.0)
		s.span(Vector3(-0.58, 0.78, BACK), Vector3(0.58, 1.74, -0.26), "#5b5e60:0.6", 0.0)
		s.plate(_box_line(), -W + 0.01, W - 0.01, "white")
		s.span(Vector3(-W + 0.01, 0.38, -0.40), Vector3(W - 0.01, 0.74, 0.34), "#c4c8c6:0.5", 0.0)
		s.span(Vector3(-0.33, 0.34, NOSE + 0.1), Vector3(0.33, 0.70, 1.58), "frame", 0.0)
		s.span(Vector3(-W + 0.01, 0.42, 1.60), Vector3(W - 0.01, 0.62, 1.665), "white", 0.0)
		s.span(Vector3(0.33, 0.43, 1.27), Vector3(0.635, 0.71, 1.57), "black", 0.0)
		SweepBody.chevrons(s, -0.55, 0.55, 0.90, 1.34, 1.652, 0.26)
		s.span(Vector3(-0.55, 0.02, HEAD_Z - 0.19), Vector3(0.55, 0.20, HEAD_Z + 0.19), "black", 0.0)
		for k: float in [-1.0, 1.0]:
			_span(s, k, W - 0.01, W + 0.004, Vector2(0.825, NOSE + 0.07), Vector2(0.895, BACK), "#e2580a:0.35", 0.0)
			_span(s, k, W - 0.012, W - 0.004, Vector2(0.93, -0.22), Vector2(1.03, 1.56), "#e2580a:0.35", 0.0)
			_span(s, k, 0.32, 0.60, Vector2(0.48, NOSE + 0.0), Vector2(0.62, NOSE + 0.05), "lens", 0.0)
			_span(s, k, W + 0.05, W + 0.19, Vector2(1.30, NOSE + 0.03), Vector2(1.58, NOSE + 0.09), "trim", 0.0)
			s.turned(Vector3(k * BROOM.x, 0.03, BROOM.z), Vector3.UP, [Vector2(0.40, 0.0), Vector2(0.29, 0.21), Vector2(0.0, 0.23)], "#4b463d:0.8", 9, true)
			for z: float in [AXLE, REAR]:
				s.turned(Vector3(k * 0.36, TYRE, z), Vector3.RIGHT * k, [Vector2(TYRE, 0.0), Vector2(TYRE, 0.18), Vector2(0.19, 0.18)], "rubber", 12, true)
				s.turned(Vector3(k * 0.539, TYRE, z), Vector3.RIGHT * k, [Vector2(0.19, 0.0), Vector2(0.0, 0.0)], "rim", 12, true))
