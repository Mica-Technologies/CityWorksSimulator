class_name TowTools
extends RefCounted
## What hangs in the lockers of a tow truck, at real sizes. TowModels keeps the finished ones. Long things lie along -Z,
## and what stands on a shelf has its label to -Z.

const STEEL := Fittings.STEEL
const INK := Fittings.INK
const PAPER := Fittings.PAPER
const GRIP := "#1b1b1d:0.88:0.0:0.4"


static func make(what: String) -> ArrayMesh:
	var s := FineSolid.new()
	s.thrifty = true
	match what:
		"broom": _broom(s)
		"absorbent": _absorbent(s)
		"skates": _skates(s)
		"dolly": _dolly(s)
		"jump": _jump(s)
		"jack": _jack(s)
		"can": _can(s)
		"kit": _kit(s)
		"triangle": _triangle(s)
		"spare": _spare(s)
		"vest": _vest(s)
		"strap":
			Fittings.roll(s, Vector3(0, 0.030, -0.03), Vector3.RIGHT, 0.030)
			Fittings.ratchet(s, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.03)))
	return s.whole()


static func _broom(s: FineSolid) -> void:
	s.rod(Vector3(0, 0.05, -0.64), Vector3(0, 0.0, 0.72), 0.013, "#b98a50:0.55:0.0:0.6", 12)
	s.rod(Vector3(0, 0.0045, 0.60), Vector3(0, 0.0, 0.75), 0.0165, GRIP, 12)
	s.box(Vector3(0, 0.022, -0.66), Vector3(0.24, 0.018, 0.034), "#a4713c:0.6:0.0:0.6", 0.008)
	# The socket the handle is screwed into, with its two stays.
	s.rod(Vector3(0, 0.045, -0.60), Vector3(0, 0.049, -0.70), 0.020, "red", 12)
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(0, 0.040, -0.50), Vector3(e * 0.10, 0.043, -0.64)], 0.005, STEEL, 6)
		s.bolt(Vector3(e * 0.10, 0.040, -0.645), Vector3.UP, 0.006)
	# Bristles in tufts, three deep; from farther off a block.
	s.level = FineSolid.FAR
	s.span(Vector3(-0.232, -0.070, -0.690), Vector3(0.232, 0.006, -0.630), "black", 0.0)
	s.level = FineSolid.NEAR
	for i in 19:
		for z in 3:
			var p := Vector3(-0.225 + i * 0.025, 0.006, -0.683 + z * 0.023)
			var lean := Vector3((i % 3 - 1) * 0.005, -0.076, (z - 1) * 0.010)
			s.tube([p, p + lean], [0.007, 0.0105], "#141416:0.95" if (i + z) % 4 else "#2c2c30:0.95", 5)


static func _absorbent(s: FineSolid) -> void:
	# A jug with a grip moulded into its corner, a cap and a label.
	s.box(Vector3(0, 0.140, 0), Vector3(0.115, 0.140, 0.078), "white", 0.030, 2)
	s.turned(Vector3(-0.035, 0.27, 0), Vector3.UP, [Vector2(0.078, 0.0), Vector2(0.060, 0.022), Vector2(0.042, 0.034), Vector2(0.042, 0.040)], "white", 18)
	s.turned(Vector3(-0.035, 0.306, 0), Vector3.UP, [Vector2(0.047, 0.0), Vector2(0.047, 0.026), Vector2(0.041, 0.032), Vector2(0.0, 0.032)], "red", 18)
	s.level = FineSolid.NEAR
	for i in 18:
		var a := TAU * i / 18.0
		s.box(Transform3D(Basis(Vector3.UP, -a), Vector3(-0.035 + cos(a) * 0.047, 0.319, sin(a) * 0.047)), Vector3(0.0015, 0.011, 0.003), "red", 0.0)
	s.level = FineSolid.ALL
	s.tube([Vector3(0.020, 0.292, 0), Vector3(0.060, 0.318, 0), Vector3(0.105, 0.306, 0), Vector3(0.112, 0.262, 0), Vector3(0.106, 0.215, 0)], 0.014, "white", 10)
	for z: float in [-1.0, 1.0]:
		var o := Vector3(0, 0, z)
		s.box(Vector3(-0.005, 0.135, z * 0.0785), Vector3(0.084, 0.088, 0.001), "#1c4a7c:0.45:0.0:0.5", 0.0)
		s.box(Vector3(-0.005, 0.176, z * 0.0797), Vector3(0.084, 0.024, 0.0004), "#e8b30c:0.45:0.0:0.5", 0.0)
		Fittings.words(s, Vector3(-0.005, 0.176, z * 0.0806), o, "SOAK UP", 0.028, INK, 0.15)
		Fittings.words(s, Vector3(-0.005, 0.135, z * 0.0800), o, "OIL ABSORBENT", 0.015, PAPER, 0.15)
		Fittings.words(s, Vector3(-0.005, 0.107, z * 0.0800), o, "POUR ON, LET IT SIT,", 0.0085, PAPER, 0.14)
		Fittings.words(s, Vector3(-0.005, 0.092, z * 0.0800), o, "SWEEP IT UP", 0.0085, PAPER, 0.14)
		Fittings.words(s, Vector3(-0.005, 0.064, z * 0.0800), o, "NET 12 LB", 0.0085, PAPER, 0.14)


static func _skates(s: FineSolid) -> void:
	# Two of them, one in the other: a tray of slippery plastic with a rim to hold the tire, ribs, and a hole to pull it by.
	const PLASTIC := "#d9a70f:0.38:0.0:0.8"
	for i in 2:
		var y := 0.012 + i * 0.075
		s.span(Vector3(-0.125, y, -0.205), Vector3(0.125, y + 0.014, 0.205), PLASTIC, 0.006)
		for e: float in [-1.0, 1.0]:
			s.box(Transform3D(Basis(Vector3.RIGHT, e * 0.55), Vector3(0, y + 0.030, e * 0.200)), Vector3(0.125, 0.030, 0.007), PLASTIC, 0.006)
			s.span(Vector3(minf(e * 0.110, e * 0.125), y + 0.006, -0.19), Vector3(maxf(e * 0.110, e * 0.125), y + 0.034, 0.19), PLASTIC, 0.006)
			s.box(Transform3D(Basis(Vector3.RIGHT, e * 0.55), Vector3(0, y + 0.036, e * 0.2115)), Vector3(0.038, 0.009, 0.0006), INK, 0.0)
		s.level = FineSolid.NEAR
		for k in 7:
			s.span(Vector3(-0.108, y + 0.013, -0.156 + k * 0.050), Vector3(0.108, y + 0.0175, -0.148 + k * 0.050), PLASTIC, 0.0015)
		s.level = FineSolid.ALL
	var was := s.at
	s.at = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 0.1055, 0.0))
	s.text(INK, "WHEEL SKATE", 0.026, Vector3.ZERO, 0.19)
	s.at = was


static func _dolly(s: FineSolid) -> void:
	# A frame of square tube on four small tires, folded up, with the bar that lifts it.
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(0, 0.125, e * 0.17), Vector3(0.225, 0.020, 0.020), "yellow", 0.006)
		s.box(Vector3(e * 0.205, 0.135, 0), Vector3(0.018, 0.018, 0.165), "yellow", 0.006)
		for z: float in [-0.17, 0.17]:
			var p := Vector3(e * 0.262, 0.10, z)
			var o := Vector3(e, 0, 0)
			s.turned(p, o, [Vector2(0.062, -0.034), Vector2(0.088, -0.036), Vector2(0.098, -0.026), Vector2(0.100, -0.010), Vector2(0.100, 0.010), Vector2(0.098, 0.026), Vector2(0.088, 0.036), Vector2(0.062, 0.034)], "rubber", 20)
			s.turned(p, o, [Vector2(0.064, 0.033), Vector2(0.058, 0.036), Vector2(0.050, 0.018), Vector2(0.026, 0.020), Vector2(0.024, 0.034), Vector2(0.0, 0.036)], "rim", 18)
			s.turned(p, -o, [Vector2(0.064, 0.033), Vector2(0.050, 0.020), Vector2(0.0, 0.020)], "rim", 14)
			for i in 5:
				var a := TAU * i / 5.0
				s.bolt(p + o * 0.019 + Vector3(0, cos(a), sin(a)) * 0.037, o, 0.005)
			s.level = FineSolid.NEAR
			for i in 24:
				var a := TAU * i / 24.0
				for w: float in [-1.0, 1.0]:
					s.box(Transform3D(Basis(Vector3.RIGHT, a + w * 0.06), p + Vector3(w * 0.015, 0, 0) + Vector3(0, cos(a + w * 0.06), sin(a + w * 0.06)) * 0.100), Vector3(0.010, 0.0016, 0.007), "rubber", 0.0)
			s.level = FineSolid.ALL
	# The axles that the tire rests on, and the ratchet that brings them together.
	for z: float in [-0.075, 0.075]:
		s.rod(Vector3(-0.21, 0.165, z), Vector3(0.21, 0.165, z), 0.017, STEEL, 12)
	s.box(Vector3(0.10, 0.165, 0), Vector3(0.022, 0.026, 0.090), "red", 0.007)
	s.rod(Vector3(0.135, 0.175, 0.13), Vector3(0.135, 0.185, -0.15), 0.011, STEEL, 10)
	s.rod(Vector3(0.135, 0.181, -0.05), Vector3(0.135, 0.186, -0.17), 0.015, GRIP, 10)
	Fittings.plate(s, Vector3(0, 0.125, -0.1905), Vector3.FORWARD, Vector2(0.11, 0.014), "decal", [["LOCK BOTH PINS BEFORE YOU ROLL", 0.010, 0.0, INK]])


static func _jump(s: FineSolid) -> void:
	s.box(Vector3(0, 0.125, 0), Vector3(0.145, 0.120, 0.082), "red", 0.026, 2)
	s.box(Vector3(0, 0.030, 0), Vector3(0.150, 0.030, 0.087), "black", 0.018)
	s.box(Vector3(0, 0.222, 0), Vector3(0.148, 0.030, 0.085), "black", 0.018)
	# The grip over it, soft where the hand goes.
	s.tube([Vector3(-0.105, 0.245, 0), Vector3(-0.092, 0.305, 0), Vector3(-0.060, 0.325, 0), Vector3(0.060, 0.325, 0), Vector3(0.092, 0.305, 0), Vector3(0.105, 0.245, 0)], 0.013, "black", 10)
	s.rod(Vector3(-0.055, 0.325, 0), Vector3(0.055, 0.325, 0), 0.0175, GRIP, 12)
	# Its face: how full it is, the switch, a lamp, and a label.
	s.box(Vector3(0.0, 0.140, -0.0815), Vector3(0.112, 0.062, 0.0025), "#1a1b1e:0.5", 0.002)
	s.box(Vector3(0.052, 0.155, -0.0846), Vector3(0.048, 0.030, 0.0015), "screen", 0.0)
	s.level = FineSolid.NEAR
	Fittings.words(s, Vector3(0.052, 0.158, -0.0866), Vector3.FORWARD, "12.8 V", 0.018, "#7fe08a:0.4")
	for i in 5:
		s.box(Vector3(0.078 - i * 0.013, 0.135, -0.0866), Vector3(0.005, 0.004, 0.0003), "#7fe08a:0.4" if i < 4 else "#28402b:0.4", 0.0)
	s.level = FineSolid.ALL
	s.turned(Vector3(-0.060, 0.158, -0.084), Vector3.FORWARD, [Vector2(0.024, 0.0), Vector2(0.024, 0.006), Vector2(0.018, 0.010), Vector2(0.0, 0.010)], "red", 16)
	Fittings.words(s, Vector3(-0.060, 0.123, -0.0846), Vector3.FORWARD, "BOOST", 0.012, PAPER)
	Fittings.words(s, Vector3(0.0, 0.096, -0.0846), Vector3.FORWARD, "JUMP STARTER  12 V", 0.014, PAPER, 0.20)
	# The clamps, parked on the sides, each on its thick cable.
	for e: float in [-1.0, 1.0]:
		var ink := "red" if e > 0.0 else "#1c1c1f:0.5"
		s.tube([Vector3(e * 0.120, 0.045, 0.055), Vector3(e * 0.185, 0.035, 0.050), Vector3(e * 0.200, 0.060, 0.010), Vector3(e * 0.178, 0.085, -0.010)], 0.0085, ink, 8)
		for q: float in [-1.0, 1.0]:
			var tip := Vector3(e * 0.166, 0.215, q * 0.004)
			s.tube([Vector3(e * 0.166, 0.090, q * 0.030), Vector3(e * 0.166, 0.140, q * 0.014), Vector3(e * 0.166, 0.185, q * 0.017), tip], [0.010, 0.010, 0.008, 0.005], ink, 8)
			s.level = FineSolid.NEAR
			for i in 4:
				s.box(Vector3(e * 0.166, 0.186 + i * 0.008, q * 0.0085), Vector3(0.008, 0.002, 0.003), "copper", 0.0)
			s.level = FineSolid.ALL
		s.rod(Vector3(e * 0.154, 0.150, 0), Vector3(e * 0.178, 0.150, 0), 0.007, STEEL, 10)
		s.box(Vector3(e * 0.150, 0.150, 0), Vector3(0.008, 0.030, 0.020), "black", 0.005)


static func _jack(s: FineSolid) -> void:
	# A low floor jack: two side plates, the arm with its saddle, casters behind, and the socket for the handle.
	for e: float in [-1.0, 1.0]:
		s.plate(PackedVector2Array([Vector2(-0.225, 0.040), Vector2(-0.225, 0.075), Vector2(-0.10, 0.095), Vector2(0.10, 0.120), Vector2(0.225, 0.120), Vector2(0.225, 0.045), Vector2(0.0, 0.030)]), minf(e * 0.088, e * 0.096), maxf(e * 0.088, e * 0.096), "red")
		s.rod(Vector3(e * 0.098, 0.045, -0.185), Vector3(e * 0.126, 0.045, -0.185), 0.045, STEEL, 18)
		s.rod(Vector3(e * 0.128, 0.045, -0.185), Vector3(e * 0.132, 0.045, -0.185), 0.014, "black", 10)
		s.rod(Vector3(e * 0.075 - 0.012, 0.028, 0.195), Vector3(e * 0.075 + 0.012, 0.028, 0.195), 0.028, "black", 16)
		s.box(Vector3(e * 0.075, 0.055, 0.180), Vector3(0.018, 0.020, 0.018), STEEL, 0.004)
		s.bolt(Vector3(e * 0.096, 0.085, 0.06), Vector3(e, 0, 0), 0.011)
		s.bolt(Vector3(e * 0.096, 0.090, 0.17), Vector3(e, 0, 0), 0.009)
		Fittings.words(s, Vector3(e * 0.0966, 0.074, -0.03), Vector3(e, 0, 0), "3 TON", 0.022, PAPER)
	s.span(Vector3(-0.090, 0.040, -0.215), Vector3(0.090, 0.052, 0.215), "frame", 0.003)
	s.plate(PackedVector2Array([Vector2(-0.215, 0.098), Vector2(-0.215, 0.120), Vector2(0.080, 0.110), Vector2(0.080, 0.070)]), -0.036, 0.036, "red")
	s.turned(Vector3(0, 0.116, -0.175), Vector3.UP, [Vector2(0.026, 0.0), Vector2(0.026, 0.014), Vector2(0.046, 0.018), Vector2(0.046, 0.032), Vector2(0.040, 0.032), Vector2(0.036, 0.026), Vector2(0.0, 0.026)], "rubber", 20)
	s.rod(Vector3(0, 0.080, 0.08), Vector3(0, 0.086, 0.18), 0.026, STEEL, 14)
	s.rod(Vector3(0, 0.082, 0.02), Vector3(0, 0.080, 0.08), 0.012, "rod", 10)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(0, 0.150, 0.205)), Vector3(0.026, 0.040, 0.022), "red", 0.008)
	s.rod(Vector3(0, 0.150, 0.205), Vector3(0, 0.395, 0.262), 0.0125, STEEL, 12)
	s.rod(Vector3(0, 0.330, 0.247), Vector3(0, 0.445, 0.273), 0.0165, GRIP, 12)
	# The lug wrench, laid across it: four arms with a socket on each.
	var p := Vector3(0.0, 0.148, 0.035)
	for d: Vector3 in [Vector3(1, 0, 0.35).normalized(), Vector3(-0.35, 0, 1).normalized()]:
		var l := 0.155 if absf(d.x) > 0.5 else 0.115
		s.rod(p - d * l, p + d * l, 0.0075, "chrome", 10)
		for e: float in [-1.0, 1.0]:
			s.rod(p + d * e * (l - 0.012), p + d * e * (l + 0.020), 0.0135, "chrome", 12)
			s.level = FineSolid.NEAR
			s.rod(p + d * e * (l + 0.0195), p + d * e * (l + 0.0205), 0.0095, INK, 6)
			s.level = FineSolid.ALL


static func _can(s: FineSolid) -> void:
	const PLASTIC := "#b81a12:0.42:0.0:0.6"
	s.box(Vector3(0, 0.145, 0), Vector3(0.090, 0.145, 0.125), PLASTIC, 0.026, 2)
	s.box(Vector3(0, 0.290, 0.012), Vector3(0.050, 0.016, 0.085), PLASTIC, 0.012)
	# A pressed field on each side with what is in it, and ribs round the foot.
	for e: float in [-1.0, 1.0]:
		var o := Vector3(e, 0, 0)
		s.level = FineSolid.NEAR
		for y: float in [0.030, 0.258]:
			s.box(Vector3(e * 0.0905, y, 0), Vector3(0.002, 0.004, 0.092), PLASTIC, 0.0015)
		for z: float in [-0.092, 0.092]:
			s.box(Vector3(e * 0.0905, 0.144, z), Vector3(0.002, 0.118, 0.004), PLASTIC, 0.0015)
		s.level = FineSolid.ALL
		Fittings.words(s, Vector3(e * 0.0912, 0.200, 0), o, "GASOLINE", 0.028, "#e8b30c:0.5", 0.165)
		Fittings.words(s, Vector3(e * 0.0912, 0.150, 0), o, "2 GALLONS", 0.017, "#e8b30c:0.5", 0.15)
		Fittings.words(s, Vector3(e * 0.0912, 0.105, 0), o, "DANGER: FLAMMABLE", 0.012, "#e8b30c:0.5", 0.16)
		Fittings.words(s, Vector3(e * 0.0912, 0.080, 0), o, "KEEP AWAY FROM HEAT", 0.010, "#e8b30c:0.5", 0.16)
	# The grip along the top, the vent behind, and the spout in its ring.
	s.tube([Vector3(0, 0.298, 0.095), Vector3(0, 0.338, 0.080), Vector3(0, 0.350, 0.050), Vector3(0, 0.350, -0.005), Vector3(0, 0.335, -0.030), Vector3(0, 0.300, -0.035)], 0.0125, PLASTIC, 10)
	s.turned(Vector3(0, 0.285, -0.085), Vector3(0, 0.88, -0.47).normalized(), [Vector2(0.032, 0.0), Vector2(0.032, 0.012), Vector2(0.036, 0.013), Vector2(0.036, 0.034), Vector2(0.026, 0.040), Vector2(0.0, 0.040)], "black", 18)
	s.tube([Vector3(0, 0.315, -0.100), Vector3(0, 0.350, -0.120), Vector3(0, 0.368, -0.160), Vector3(0, 0.362, -0.250)], [0.021, 0.018, 0.015, 0.011], "yellow", 12)
	s.rod(Vector3(0, 0.3615, -0.244), Vector3(0, 0.3605, -0.262), 0.0135, "black", 12)
	s.turned(Vector3(0.028, 0.302, 0.080), Vector3.UP, [Vector2(0.011, 0.0), Vector2(0.011, 0.012), Vector2(0.0, 0.013)], "yellow", 12)


static func _kit(s: FineSolid) -> void:
	# A zipped bag, open on top: the wedge that air goes into, its bulb, and the long rod with its grabber.
	s.box(Vector3(0, 0.045, 0), Vector3(0.120, 0.045, 0.165), "#1d1e21:0.92:0.0:0.5", 0.020, 2)
	s.box(Vector3(0, 0.078, 0), Vector3(0.122, 0.006, 0.167), "#2a2b2f:0.92:0.0:0.4", 0.005)
	s.level = FineSolid.NEAR
	for i in 34:
		s.box(Vector3(-0.1215, 0.078, -0.150 + i * 0.009), Vector3(0.0014, 0.0025, 0.0028), "chrome", 0.0)
	s.level = FineSolid.ALL
	Fittings.plate(s, Vector3(0, 0.043, -0.1655), Vector3.FORWARD, Vector2(0.070, 0.020), "#c8331f:0.6", [["LOCKOUT KIT", 0.018, 0.0, PAPER]])
	s.tube([Vector3(-0.118, 0.055, 0.06), Vector3(-0.150, 0.070, 0.045), Vector3(-0.150, 0.070, -0.045), Vector3(-0.118, 0.055, -0.06)], 0.008, GRIP, 8)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.05), Vector3(-0.045, 0.100, -0.045)), Vector3(0.055, 0.010, 0.075), "blue", 0.009)
	s.level = FineSolid.NEAR
	for z: float in [-0.112, 0.022]:
		s.box(Vector3(-0.045, 0.108, z), Vector3(0.050, 0.0015, 0.002), "#0f2f55:0.8", 0.0)
	s.level = FineSolid.ALL
	s.tube([Vector3(-0.045, 0.100, 0.030), Vector3(-0.040, 0.105, 0.065), Vector3(-0.015, 0.098, 0.100), Vector3(-0.045, 0.108, 0.120)], 0.0045, "black", 7)
	s.turned(Vector3(-0.045, 0.108, 0.115), Vector3(-1, 0, 0.2).normalized(), [Vector2(0.0, -0.018), Vector2(0.012, -0.016), Vector2(0.024, 0.0), Vector2(0.026, 0.014), Vector2(0.018, 0.034), Vector2(0.0, 0.040)], "black", 14)
	s.rod(Vector3(0.070, 0.105, 0.20), Vector3(0.070, 0.105, -0.60), 0.0042, "red", 8)
	s.tube([Vector3(0.070, 0.105, -0.59), Vector3(0.070, 0.107, -0.625), Vector3(0.074, 0.124, -0.640)], 0.005, GRIP, 7)
	s.rod(Vector3(0.070, 0.105, 0.08), Vector3(0.070, 0.105, 0.21), 0.0095, GRIP, 10)
	s.box(Vector3(0.030, 0.092, -0.06), Vector3(0.014, 0.004, 0.060), "yellow", 0.003)
	s.box(Vector3(0.030, 0.092, 0.07), Vector3(0.012, 0.004, 0.050), "#b98a50:0.6", 0.003)


static func _triangle(s: FineSolid) -> void:
	# Two bands: glowing orange inside, red that throws the light back round it, on a weighted foot with folding legs.
	var tips := [Vector2(-0.215, 0.045), Vector2(0.215, 0.045), Vector2(0.0, 0.418)]
	var mid := Vector2(0, 0.169)
	var ring := func(a: float, b: float, z: float, what: String) -> void:
		s.use(what)
		for i in 3:
			for e: float in [-1.0, 1.0]:
				var q := []
				for r: Vector2 in [Vector2(i, a), Vector2(i + 1, a), Vector2(i + 1, b), Vector2(i, b)]:
					var p: Vector2 = mid + ((tips[int(r.x) % 3] as Vector2) - mid) * r.y
					q.append(Vector3(p.x, p.y, z * e))
				s.quad(q[0], q[1], q[2], q[3], Vector3(0, 0, e))
	const FRAME := "#c81c0c:0.35:0.0:0.3"
	for i in 3:
		var a: Vector2 = mid + ((tips[i] as Vector2) - mid) * 0.87
		var b: Vector2 = mid + ((tips[(i + 1) % 3] as Vector2) - mid) * 0.87
		var d := (b - a).normalized()
		var x := Vector3(d.x, d.y, 0)
		s.box(Transform3D(Basis(x, Vector3(-d.y, d.x, 0), Vector3.BACK), Vector3((a.x + b.x) / 2.0, (a.y + b.y) / 2.0, 0)), Vector3(a.distance_to(b) / 2.0 + 0.022, 0.026, 0.005), FRAME, 0.004)
		s.turned(Vector3(tips[i].x, tips[i].y, 0) * 1.0 + Vector3(mid.x - tips[i].x, mid.y - tips[i].y, 0) * 0.13, Vector3.BACK, [Vector2(0.0, -0.007), Vector2(0.020, -0.007), Vector2(0.022, 0.0), Vector2(0.020, 0.007), Vector2(0.0, 0.007)], FRAME, 12)
	ring.call(0.93, 0.84, 0.0054, "#f03a1c:0.16:0.2:0.1")
	ring.call(0.825, 0.76, 0.0054, "#ff6a12:0.5:0.0:0.1")
	s.level = FineSolid.NEAR
	for i in 3:
		for k in 11:
			for e: float in [-1.0, 1.0]:
				var a: Vector2 = mid + ((tips[i] as Vector2) - mid) * 0.885
				var b: Vector2 = mid + ((tips[(i + 1) % 3] as Vector2) - mid) * 0.885
				var p := a.lerp(b, (k + 1.0) / 12.0)
				var d := (b - a).normalized()
				s.box(Transform3D(Basis(Vector3(d.x, d.y, 0), Vector3(-d.y, d.x, 0), Vector3.BACK), Vector3(p.x, p.y, e * 0.0056)), Vector3(0.0009, 0.010, 0.0004), "#9c1408:0.3", 0.0)
	s.level = FineSolid.ALL
	s.box(Vector3(0, 0.022, 0), Vector3(0.120, 0.012, 0.024), "black", 0.006)
	for e: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			s.tube([Vector3(e * 0.10, 0.018, z * 0.012), Vector3(e * 0.165, 0.010, z * 0.105)], [0.008, 0.006], "black", 7)
			s.box(Vector3(e * 0.167, 0.006, z * 0.108), Vector3(0.012, 0.006, 0.012), "rubber", 0.004)


static func _spare(s: FineSolid) -> void:
	var p := Vector3(0, 0.34, 0)
	for e: float in [-1.0, 1.0]:
		var o := Vector3(e, 0, 0)
		s.turned(p, o, [Vector2(0.335, 0.0), Vector2(0.335, 0.056), Vector2(0.333, 0.074), Vector2(0.322, 0.090), Vector2(0.295, 0.101), Vector2(0.255, 0.104), Vector2(0.215, 0.096), Vector2(0.203, 0.082)], "rubber", 36)
		s.level = FineSolid.NEAR
		s.turned(p, o, [Vector2(0.276, 0.1030), Vector2(0.274, 0.1055), Vector2(0.270, 0.1055), Vector2(0.268, 0.1035)], "rubber", 36)
		# Blocks of tread on the shoulders.
		for i in 40:
			var a := TAU * i / 40.0
			var out := Vector3(0, cos(a), sin(a))
			s.box(Transform3D(Basis(Vector3.RIGHT, a), p + out * 0.3355 + o * 0.058), Vector3(0.018, 0.003, 0.019), "rubber", 0.0)
			s.box(Transform3D(Basis(Vector3.RIGHT, a + 0.04) * Basis(Vector3.UP, e * 0.3), p + out * 0.3365 + o * 0.018), Vector3(0.014, 0.003, 0.018), "rubber", 0.0)
		s.level = FineSolid.ALL
	# A steel wheel: the lip, the well, a dished disc with its holes, five nuts and a hub.
	s.turned(p, Vector3.RIGHT, [Vector2(0.200, 0.080), Vector2(0.209, 0.092), Vector2(0.206, 0.094), Vector2(0.196, 0.082), Vector2(0.186, 0.060), Vector2(0.182, 0.020), Vector2(0.150, 0.030), Vector2(0.110, 0.052), Vector2(0.075, 0.050), Vector2(0.050, 0.036), Vector2(0.032, 0.036), Vector2(0.032, 0.054), Vector2(0.0, 0.056)], "rim", 32)
	s.turned(p, Vector3.LEFT, [Vector2(0.200, 0.080), Vector2(0.209, 0.092), Vector2(0.206, 0.094), Vector2(0.196, 0.082), Vector2(0.186, 0.050), Vector2(0.182, -0.018), Vector2(0.110, -0.050), Vector2(0.0, -0.034)], "rim", 28)
	for i in 5:
		var a := TAU * i / 5.0
		var out := Vector3(0, cos(a), sin(a))
		s.bolt(p + Vector3(0.049, 0, 0) + out * 0.064, Vector3.RIGHT, 0.0095)
		var b := a + TAU / 10.0
		var out2 := Vector3(0, cos(b), sin(b))
		s.turned(p + Vector3(0.0405, 0, 0) + out2 * 0.133, (Vector3.RIGHT + out2 * 0.5).normalized(), [Vector2(0.017, 0.0), Vector2(0.0, 0.0006)], "#0b0b0c:0.95", 12)
	s.rod(p + Vector3(0.050, 0.182, 0.0), p + Vector3(0.078, 0.176, 0.0), 0.004, "black", 6)


static func _vest(s: FineSolid) -> void:
	# On its hook by the shoulders: two front halves with arm holes, tapes that shine, a zip and a pocket.
	const LIME := "#b9dc14:0.8:0.0:0.4"
	const TAPE := "#d9dcdc:0.28:0.35:0.3"
	var fold := func(z: float, y: float) -> float: return 0.007 * sin(z * 46.0 + y * 3.0) * (1.0 - y * 0.8)
	var out := func(e: float, z: float, y: float) -> Vector3: return Vector3(e * (0.016 + 0.016 * (1.0 - y / 0.56)) + fold.call(z, y), y, z)
	# Half its width at this height, and where the neck or the arm cuts in.
	var wide := func(y: float) -> float: return 0.172 if y < 0.28 else (lerpf(0.172, 0.122, clampf((y - 0.28) / 0.07, 0.0, 1.0)) if y < 0.44 else lerpf(0.122, 0.135, (y - 0.44) / 0.12))
	var neck := func(y: float) -> float: return 0.0 if y < 0.34 else (y - 0.34) / 0.22 * 0.065
	for e: float in [-1.0, 1.0]:
		for h: float in [-1.0, 1.0]:
			for i in 14:
				var y0 := i * 0.04
				var y1 := y0 + 0.04
				for k in 6:
					var at := []
					for q: Vector2 in [Vector2(k, y0), Vector2(k + 1, y0), Vector2(k + 1, y1), Vector2(k, y1)]:
						at.append(out.call(e, h * lerpf(neck.call(q.y), wide.call(q.y), q.x / 6.0), q.y))
					s.use(LIME)
					var up: Vector3 = ((at[1] as Vector3) - at[0]).cross((at[3] as Vector3) - at[0]).normalized()
					if up.x * e < 0.0:
						up = -up
					s.quad(at[0], at[1], at[2], at[3], up)
	for q: Array in [[0.10, 0.026], [0.20, 0.026]]:
		for e: float in [-1.0, 1.0]:
			for k in 12:
				var z0 := lerpf(-0.172, 0.172, k / 12.0)
				var z1 := lerpf(-0.172, 0.172, (k + 1) / 12.0)
				var o := Vector3(e * 0.0015, 0, 0)
				s.use(TAPE)
				s.quad(out.call(e, z0, q[0]) + o, out.call(e, z1, q[0]) + o, out.call(e, z1, q[0] + q[1] * 2.0) + o, out.call(e, z0, q[0] + q[1] * 2.0) + o, Vector3(e, 0, 0))
	for e: float in [-1.0, 1.0]:
		for h: float in [-1.0, 1.0]:
			for i in 7:
				var y0 := 0.26 + i * 0.042
				var o := Vector3(e * 0.0015, 0, 0)
				s.use(TAPE)
				s.quad(out.call(e, h * 0.070, y0) + o, out.call(e, h * 0.116, y0) + o, out.call(e, h * 0.116, y0 + 0.042) + o, out.call(e, h * 0.070, y0 + 0.042) + o, Vector3(e, 0, 0))
	s.rod(Vector3(0.035, 0.02, 0), Vector3(0.022, 0.33, 0), 0.003, "black", 5)
	s.level = FineSolid.NEAR
	s.box(Vector3(0.034, 0.315, 0.090), Vector3(0.003, 0.032, 0.020), "black", 0.002)
	s.level = FineSolid.ALL
	s.tube([Vector3(0, 0.53, 0.0), Vector3(0, 0.585, 0), Vector3(-0.03, 0.595, 0)], 0.005, STEEL, 7)
