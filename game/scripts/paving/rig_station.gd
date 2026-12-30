class_name RigStation
extends RefCounted
## Where somebody sits on a machine of the paving train: a sprung seat with armrests and a belt, and a desk with a screen,
## two gauges, switches, a stop button and levers. One mesh for each kind. The tack truck is a truck: it has the cab of the
## city's others, and only its frame is made here.

## The middle of the desk's face, half its width, the floor under it; the seat; and whether there is a wheel to turn.
const AT := {
	"mill": [Vector3(0.62, 2.96, 0.10), 0.32, 2.23, Vector3.ZERO, false],
	"broom": [Vector3(0.0, 1.39, -0.36), 0.30, 0.70, Vector3(0.0, 1.09, 0.38), true],
	"paver": [Vector3(1.10, 2.57, 0.42), 0.28, 1.89, Vector3(1.10, 2.31, 1.20), false],
	"roller": [Vector3(0.0, 2.05, -0.36), 0.31, 1.33, Vector3(0.0, 1.76, 0.50), true],
}
const TACK := Vector3(0, 0, 0.6)     # where the cab of a road truck goes on the tack truck's frame


## The face of the desk: its +Z looks at whoever sits there.
static func face(kind: String) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -0.62), AT[kind][0])


static func screen(kind: String) -> Transform3D:
	return face(kind).translated_local(Vector3(0.115 - float(AT[kind][1]), 0.028, 0.0155))


## The middle of the steering wheel, low enough to read the screen over it.
static func rim(kind: String) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -1.2), (AT[kind][0] as Vector3) + Vector3(0, -0.15, 0.26))


static func mesh(kind: String) -> ArrayMesh:
	var s := Solid.new()
	if kind == "tack":
		_frame(s)
		return s.mesh()
	var q: Array = AT[kind]
	_desk(s, kind, q)
	if q[3] != Vector3.ZERO:
		_seat(s, q[3])
		if kind == "paver":
			# The same on the other side, for whoever watches that edge.
			var other: Array = q.duplicate()
			other[0] = (q[0] as Vector3) * Vector3(-1, 1, 1)
			_desk(s, kind, other)
			_seat(s, (q[3] as Vector3) * Vector3(-1, 1, 1))
	return s.mesh()


static func _seat(s: Solid, top: Vector3) -> void:
	var on := Transform3D(Basis.IDENTITY, top)
	s.box(on * Vector3(0, -0.055, 0), Vector3(0.24, 0.055, 0.235), "seat", 0.045, 3)
	s.box(on * Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 0.27, 0.245)), Vector3(0.225, 0.28, 0.05), "seat", 0.045, 3)
	s.box(on * Vector3(0, -0.125, 0), Vector3(0.21, 0.02, 0.21), "trim", 0.01)
	for i in 4:
		s.box(on * Vector3(0, -0.165 - i * 0.034, 0), Vector3(0.155 - 0.012 * (i % 2), 0.015, 0.155 - 0.012 * (i % 2)), "rubber", 0.010)
	s.box(on * Vector3(0, -0.31, 0), Vector3(0.19, 0.018, 0.20), "trim", 0.008)
	for e: float in [-1.0, 1.0]:
		s.rod(on * Vector3(e * 0.255, 0.0, 0.20), on * Vector3(e * 0.275, 0.17, 0.19), 0.013, "trim", 8)
		s.box(on * Vector3(e * 0.28, 0.185, 0.05), Vector3(0.034, 0.022, 0.155), "trim", 0.018, 2)
		s.box(on * Vector3(e * 0.245, 0.0, 0.17), Vector3(0.010, 0.045, 0.018), "#c8331f:0.5", 0.004)
	s.sheet([Vector2(top.z + 0.18, top.y + 0.012), Vector2(top.z + 0.02, top.y + 0.010), Vector2(top.z - 0.10, top.y + 0.012)], top.x + 0.10, top.x + 0.148, 0.004, "#c85a10:0.8")


static func _desk(s: Solid, kind: String, q: Array) -> void:
	var w: float = q[1]
	var mid: Vector3 = q[0]
	var on := Transform3D(Basis(Vector3.RIGHT, -0.62), mid)
	s.span(Vector3(mid.x - w * 0.55, q[2], mid.z - 0.10), Vector3(mid.x + w * 0.55, mid.y - 0.06, mid.z - 0.005), "trim", 0.02)
	s.span(Vector3(mid.x - w * 0.62, q[2], mid.z - 0.13), Vector3(mid.x + w * 0.62, float(q[2]) + 0.025, mid.z + 0.03), "steel", 0.006)
	s.box(on.translated_local(Vector3(0, 0, -0.045)), Vector3(w + 0.018, 0.142, 0.050), RigBodies.PAINT, 0.022, 2)
	s.box(on.translated_local(Vector3(0, 0, 0.002)), Vector3(w, 0.124, 0.006), "#17191c:0.7", 0.005)
	var put := func(x: float, y: float, z: float) -> Transform3D: return on.translated_local(Vector3(x, y, z))
	# The screen, with a hood over it against the sun.
	var at: Vector2 = Vector2(0.115 - w, 0.028)
	s.box(put.call(at.x, at.y, 0.009), Vector3(0.100, 0.074, 0.005), "trim", 0.004)
	s.box(put.call(at.x, at.y, 0.0142), Vector3(0.091, 0.064, 0.0005), "screen", 0.0)
	s.box(put.call(at.x, at.y + 0.080, 0.028), Vector3(0.104, 0.004, 0.026), "trim", 0.003)
	# Fuel, and how warm the engine is.
	for i in 2:
		_gauge(s, put.call(at.x + 0.162 + i * 0.112, 0.045, 0.008), 0.046, [0.75, -0.25][i])
	# A row of switches with a mark under each, and the button that stops everything.
	for i in 6:
		var x := -w + 0.045 + i * 0.058
		s.box(put.call(x, -0.082, 0.009), Vector3(0.017, 0.023, 0.003), "#0a0b0c:0.5", 0.0)
		s.box((put.call(x, -0.082, 0.013) as Transform3D) * Transform3D(Basis(Vector3.RIGHT, 0.2 if i % 2 else -0.2), Vector3.ZERO), Vector3(0.0125, 0.018, 0.005), "grey", 0.003)
		s.box(put.call(x, -0.112, 0.0085), Vector3(0.012, 0.0025, 0.0006), ["#e08a1e:0.4", "#d8dadb:0.4", "#58b36a:0.4"][i % 3], 0.0)
	var out := on.basis.z
	var stop: Vector3 = (put.call(w - 0.052, -0.070, 0.008) as Transform3D).origin
	s.turned(stop, out, [Vector2(0.036, 0.0), Vector2(0.036, 0.003), Vector2(0.0, 0.003)], RigBodies.PAINT, 20, true)
	s.turned(stop, out, [Vector2(0.014, 0.0), Vector2(0.014, 0.018), Vector2(0.026, 0.020), Vector2(0.025, 0.030), Vector2(0.0, 0.034)], "red", 18)
	match kind:
		"mill", "paver":
			# One lever to drive, two to raise the ends, in a gaiter each.
			for i in 3:
				_lever(s, on, Vector3(w + 0.055, 0.055 - i * 0.055, -0.01), 0.17 if i == 0 else 0.10, ["black", "red", RigBodies.PAINT][i])
			s.box(put.call(w + 0.055, 0.0, -0.035), Vector3(0.036, 0.120, 0.022), "trim", 0.012)
		_:
			_lever(s, on, Vector3(w + 0.040, 0.0, -0.01), 0.18, "black")
			s.box(put.call(w + 0.040, 0.0, -0.035), Vector3(0.030, 0.060, 0.022), "trim", 0.012)
	if q[4]:
		# The wheel, on a column out of the desk's foot, with a knob to turn it with one hand.
		var turn := rim(kind)
		var hub := turn.origin
		s.rod(Vector3(mid.x, float(q[2]) + 0.05, mid.z + 0.02), hub, 0.022, "trim", 10)
		var ring := []
		for k in 29:
			ring.append(turn * Vector3(cos(TAU * k / 28.0) * 0.19, sin(TAU * k / 28.0) * 0.19, 0))
		s.tube(ring, 0.014, "black", 8, false)
		s.turned(hub, turn.basis.z, [Vector2(0.045, -0.02), Vector2(0.045, 0.008), Vector2(0.030, 0.018), Vector2(0.0, 0.020)], "trim", 18)
		for a: float in [PI / 2.0, PI * 7.0 / 6.0, PI * 11.0 / 6.0]:
			s.tube([hub, turn * Vector3(cos(a) * 0.186, sin(a) * 0.186, 0)], 0.010, "trim", 6)
		var knob := turn * Vector3(-0.150, 0.117, 0.0)
		s.turned(knob, turn.basis.z, [Vector2(0.010, 0.0), Vector2(0.012, 0.03), Vector2(0.021, 0.040), Vector2(0.019, 0.062), Vector2(0.0, 0.066)], "black", 14)


static func _gauge(s: Solid, on: Transform3D, r: float, says: float) -> void:
	var o := on.basis.z
	s.turned(on.origin, o, [Vector2(r, 0.0), Vector2(r, 0.008), Vector2(r * 0.88, 0.010), Vector2(r * 0.86, 0.004)], "chrome", 26)
	s.turned(on.origin, o, [Vector2(r * 0.87, 0.004), Vector2(0.0, 0.004)], "#0b0c0e:0.5", 26, true)
	for i in 9:
		var a := lerpf(PI * 1.2, -PI * 0.2, i / 8.0)
		var m := on * Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * r * 0.70 + Vector3(0, 0, 0.0045))
		s.box(m, Vector3(r * (0.10 if i % 4 else 0.15), 0.0011, 0.0003), "#c8331f:0.5" if i == 8 else "decal", 0.0)
	var n := lerpf(PI * 1.2, -PI * 0.2, says * 0.5 + 0.5)
	s.box(on * Transform3D(Basis(Vector3.BACK, n), Vector3(cos(n), sin(n), 0) * r * 0.26 + Vector3(0, 0, 0.0060)), Vector3(r * 0.38, 0.0014, 0.0004), "#e2580a:0.4", 0.0)
	s.turned(on.origin, o, [Vector2(r * 0.12, 0.005), Vector2(r * 0.10, 0.008), Vector2(0.0, 0.008)], "trim", 10)


static func _lever(s: Solid, on: Transform3D, foot: Vector3, high: float, knob: String) -> void:
	var a := on * foot
	var b := on * (foot + Vector3(0, 0.02, high))
	s.turned(a, on.basis.z, [Vector2(0.024, 0.0), Vector2(0.019, 0.015), Vector2(0.021, 0.020), Vector2(0.012, 0.038)], "rubber", 12)
	s.rod(a, b, 0.006, "steel", 8)
	s.turned(b, on.basis.z, [Vector2(0.007, -0.022), Vector2(0.017, -0.008), Vector2(0.019, 0.006), Vector2(0.012, 0.018), Vector2(0.0, 0.021)], knob, 14)


## The tack truck behind its cab: the frame, mudguards, a walkway beside the tank and the ladder to its lid.
static func _frame(s: Solid) -> void:
	s.at = Transform3D(Basis.IDENTITY, TACK)
	RoadModels.under(s, 1.30, 2.60, -0.30)
	s.at = Transform3D.IDENTITY
	for e: float in [-1.0, 1.0]:
		var arc := []
		for i in 11:
			var a := lerpf(0.25, PI - 0.25, i / 10.0)
			arc.append(Vector2(1.90 + cos(a) * 0.63, 0.40 + sin(a) * 0.62))
		s.sheet(arc, minf(e * 0.62, e * 1.13), maxf(e * 0.62, e * 1.13), 0.012, "black")
		for z: float in [0.1, 1.3, 2.6]:
			s.span(Vector3(minf(e * 0.30, e * 0.62), 0.80, z), Vector3(maxf(e * 0.30, e * 0.62), 1.12, z + 0.08), "frame", 0.01)
	# The bumper its tail lamps are on, with tape.
	s.span(Vector3(-1.08, 0.70, 3.06), Vector3(1.08, 0.92, 3.18), "black", 0.015)
	for i in 6:
		s.span(Vector3(-0.66 + i * 0.22, 0.78, 3.181), Vector3(-0.55 + i * 0.22, 0.84, 3.184), "red", 0.0)
		s.span(Vector3(-0.55 + i * 0.22, 0.78, 3.181), Vector3(-0.44 + i * 0.22, 0.84, 3.184), "decal", 0.0)
	for x: float in [0.80, 1.04]:
		s.rod(Vector3(x, 0.55, 2.95), Vector3(x * 0.62, 2.30, 2.95), 0.014, "steel", 8)
	for i in 6:
		var k := (i + 0.5) / 6.0
		s.rod(Vector3(lerpf(0.80, 0.50, k), lerpf(0.55, 2.30, k), 2.95), Vector3(lerpf(1.04, 0.645, k), lerpf(0.55, 2.30, k), 2.95), 0.010, "steel", 6)


## What the machine says of itself, in the few words that fit on its screen.
static func words(r: Rig) -> String:
	var pace := "%d FT/MIN" % (roundi(absf(r.v) * 196.85 / 5.0) * 5)
	match r.kind:
		"mill": return "DRUM %s\n%s" % ["DOWN" if r.on else "UP", pace]
		"broom": return "BROOM %s\n%s" % ["ON" if r.on else "OFF", pace]
		"tack": return "BAR %s\n%s" % ["OPEN" if r.on else "SHUT", pace]
		"paver": return "%s\nMIX %.1f T\nSCREED %d F" % [pace, r.mix, roundi(r.screed / 5.0) * 5]
	return "WATER %s\n%s" % ["ON" if r.on else "OFF", pace]
