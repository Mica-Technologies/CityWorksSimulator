class_name PanelCloseup
## The boxes a power crew opens on a wall, a pole or a steel tank, as they look from an arm's length: the meter of a house, the
## cabinet that feeds a row of street lights, the control of a recloser, and the gauges and fans of a large transformer. Each
## stands where PowerModels puts it, front to -Z.

const GREY := "#8b9092:0.55:0.1:0.9"
const GREY_IN := "#c3c5c0:0.55:0.0:0.5"
const STEEL := GearCloseup.STEEL
const TIN := GearCloseup.TIN
const COPPER := GearCloseup.COPPER
const INK := GearCloseup.INK
const PAPER := GearCloseup.PAPER
const SEAM := GearCloseup.SEAM
const PHENOLIC := "#1d1c1d:0.45:0.0:0.5"


# ---------------------------------------------------------------- a house

## The meter on the wall of a house, or its empty socket.
static func house_meter(in_: bool) -> ArrayMesh:
	return GearCloseup._of(["house", in_], func(s: FineSolid) -> void:
		var m := Vector3(0, 1.48, -0.06)
		if in_:
			s.box(Vector3(0, 1.45, 0), Vector3(0.13, 0.20, 0.06), GREY, 0.007)
		else:
			# With the meter out one looks into the box.
			for q: Array in [[Vector3(0, 1.45, 0.056), Vector3(0.13, 0.20, 0.004)], [Vector3(0.126, 1.45, 0), Vector3(0.004, 0.20, 0.06)], [Vector3(-0.126, 1.45, 0), Vector3(0.004, 0.20, 0.06)], [Vector3(0, 1.646, 0), Vector3(0.13, 0.004, 0.06)], [Vector3(0, 1.254, 0), Vector3(0.13, 0.004, 0.06)]]:
				s.box(q[0], q[1], GREY, 0.003)
			var hole := PackedVector2Array()
			# The front with its round hole, in two halves that meet above and below it.
			for e: float in [-1.0, 1.0]:
				hole = PackedVector2Array([Vector2(0, 1.65), Vector2(e * 0.13, 1.65), Vector2(e * 0.13, 1.25), Vector2(0, 1.25)])
				for k in 13:
					var a := PI * k / 12.0
					hole.append(Vector2(e * sin(a) * 0.083, 1.48 - cos(a) * 0.083))
				s.wall(hole, -0.056, -0.060, GREY)
		s.rusty(Vector3(-0.129, 1.251, -0.0608), Vector3(0.129, 1.251, -0.0608), 0.05, Vector3.FORWARD, GREY)
		# The rim of the cover, its lip at the foot with the seal, and the screws to the wall.
		s.level = FineSolid.NEAR
		s.box(Vector3(0, 1.262, -0.066), Vector3(0.030, 0.010, 0.006), GREY, 0.003)
		s.tube([Vector3(0.006, 1.258, -0.072), Vector3(0.012, 1.238, -0.074), Vector3(0.004, 1.226, -0.074), Vector3(-0.004, 1.240, -0.074), Vector3(0.0, 1.258, -0.072)], 0.0011, STEEL, 5)
		s.box(Vector3(0.004, 1.222, -0.074), Vector3(0.008, 0.006, 0.002), "#a81410:0.4:0.0:0.2", 0.001)
		s.label(Vector3(0.0, 1.325, -0.0606), Vector2(0.095, 0.026), "#e2a512:0.5:0.0:0.6", [["DO NOT BREAK THE SEAL", 0.0105, 0.010, INK], ["POWER COMPANY PROPERTY", 0.0085, -0.010, INK]])
		# Up the wall goes the pipe to the wires from the street.
		s.level = FineSolid.ALL
		s.turned(Vector3(0, 1.648, 0.004), Vector3.UP, [Vector2(0.050, 0.0), Vector2(0.050, 0.012), Vector2(0.040, 0.016), Vector2(0.040, 0.050), Vector2(0.034, 0.054)], "#6f7375:0.6:0.3:0.8", 16)
		s.rod(Vector3(0, 1.69, 0.004), Vector3(0, 2.93, 0.004), 0.030, "#8d9193:0.5:0.45:0.8", 14)
		s.level = FineSolid.NEAR
		for y: float in [1.86, 2.75]:
			s.turned(Vector3(0, y - 0.012, 0.004), Vector3.UP, [Vector2(0.030, 0.0), Vector2(0.0335, 0.001), Vector2(0.0335, 0.023), Vector2(0.030, 0.024)], STEEL, 14)
			for e: float in [-1.0, 1.0]:
				s.box(Vector3(e * 0.045, y, 0.050), Vector3(0.018, 0.012, 0.004), STEEL, 0.001)
				s.bolt(Vector3(e * 0.050, y, 0.046), Vector3.FORWARD, 0.005)
		s.level = FineSolid.ALL
		# The hood on top, and the three wires that loop down out of it before they go up, so the rain drips off.
		s.turned(Vector3(0, 2.92, 0.004), Vector3.UP, [Vector2(0.036, 0.0), Vector2(0.040, 0.02), Vector2(0.050, 0.06), Vector2(0.046, 0.10), Vector2(0.026, 0.125), Vector2(0.0, 0.13)], "#7d8183:0.55:0.35:0.9", 16)
		s.box(Vector3(0, 2.965, -0.045), Vector3(0.036, 0.020, 0.022), PHENOLIC, 0.008)
		for i in 3:
			var x := (i - 1) * 0.022
			s.tube([Vector3(x, 2.965, -0.060), Vector3(x * 1.4, 2.93, -0.115), Vector3(x * 1.8, 2.90, -0.150), Vector3(x * 2.0, 2.94, -0.185), Vector3(x * 2.2, 3.05, -0.20)], 0.0065, GearCloseup.JACKET if i != 1 else TIN, 7)
		if in_:
			_meter(s, m)
			return
		# Four jaws on two blocks, the thick wires on them: the street's above, the house's below, the neutral in the middle.
		for y: float in [1.44, 1.52]:
			s.box(Vector3(0, y, 0.030), Vector3(0.058, 0.014, 0.014), PHENOLIC, 0.003)
			for e: float in [-1.0, 1.0]:
				for k: float in [-1.0, 1.0]:
					s.box(Transform3D(Basis(Vector3.UP, k * 0.14), Vector3(e * 0.035 + k * 0.0045, y, -0.012)), Vector3(0.0016, 0.014, 0.030), TIN, 0.001)
				var up := 1.0 if y > 1.5 else -1.0
				s.box(Vector3(e * 0.035, y + up * 0.028, 0.020), Vector3(0.011, 0.014, 0.012), TIN, 0.002)
				s.bolt(Vector3(e * 0.035, y + up * 0.028, 0.008), Vector3.FORWARD, 0.006)
				s.tube([Vector3(e * 0.035, y + up * 0.040, 0.020), Vector3(e * 0.055, y + up * 0.075, 0.022), Vector3(e * (0.030 if up > 0.0 else 0.075), 1.48 + up * 0.165, 0.020)], 0.0078, GearCloseup.JACKET, 9)
		s.box(Vector3(0, 1.48, 0.044), Vector3(0.020, 0.018, 0.006), TIN, 0.001)
		s.tube([Vector3(0, 1.49, 0.036), Vector3(0.010, 1.56, 0.040), Vector3(0, 1.645, 0.030)], 0.0065, TIN, 7)
		s.turned(Vector3(0, 1.48, -0.060), Vector3.FORWARD, [Vector2(0.083, -0.010), Vector2(0.083, 0.006), Vector2(0.090, 0.006), Vector2(0.092, 0.0)], TIN, 30))


## The meter itself: a glass cover over a face with a small screen, held by a ring.
static func _meter(s: FineSolid, m: Vector3) -> void:
	s.turned(m, Vector3.FORWARD, [Vector2(0.092, 0.0), Vector2(0.094, 0.004), Vector2(0.094, 0.018), Vector2(0.088, 0.024), Vector2(0.084, 0.024)], TIN, 30)
	s.box(m + Vector3(0, -0.097, -0.012), Vector3(0.012, 0.008, 0.007), TIN, 0.002)
	s.turned(m, Vector3.FORWARD, [Vector2(0.083, 0.020), Vector2(0.083, 0.055), Vector2(0.081, 0.092), Vector2(0.074, 0.104), Vector2(0.066, 0.1065)], "#b9bdbd:0.16:0.0:0.5", 30)
	var z := -0.1065
	s.turned(m, Vector3.FORWARD, [Vector2(0.066, -z), Vector2(0.0, -z + 0.0001)], "#dfe0da:0.14:0.0:0.2", 30)
	s.level = FineSolid.NEAR
	s.box(m + Vector3(0, 0.022, z - 0.0004), Vector3(0.036, 0.0145, 0.0006), "#2a2c2b:0.3:0.0:0.1", 0.0)
	s.box(m + Vector3(0, 0.022, z - 0.0010), Vector3(0.032, 0.0110, 0.0004), "#9aa890:0.2:0.0:0.0", 0.0)
	s.text(INK, "048217", 0.0135, m + Vector3(0.004, 0.022, z - 0.0018), 0.050)
	s.text(INK, "kWh", 0.005, m + Vector3(-0.026, 0.016, z - 0.0018))
	s.text(INK, "240 V  3 W  60 HZ", 0.0055, m + Vector3(0, 0.047, z - 0.0006), 0.070)
	s.text(INK, "CL200", 0.0065, m + Vector3(0, -0.002, z - 0.0006))
	# The bars that a reader scans, and the number under them.
	var x := 0.030
	for i in 22:
		var wide: float = [0.0007, 0.0014, 0.0007, 0.0019, 0.0010][(i * 7) % 5]
		s.box(m + Vector3(x, -0.022, z - 0.0005), Vector3(wide / 2.0, 0.0075, 0.0002), INK, 0.0)
		x -= wide + 0.0015
	s.text(INK, "WM 7 304 118", 0.0062, m + Vector3(0, -0.036, z - 0.0006), 0.060)
	s.text(INK, "BRANNOCK METER", 0.0045, m + Vector3(0, -0.047, z - 0.0006), 0.050)
	s.level = FineSolid.ALL


# ---------------------------------------------------------------- the substation

## The open control cabinet on the end of a large transformer, out toward +X: two thermometers and the breakers of its fans.
static func gauges() -> ArrayMesh:
	return GearCloseup._of("gauges", func(s: FineSolid) -> void:
		s.at = Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO)
		s.box(Vector3(0, 0, 0.0), Vector3(0.47, 0.62, 0.010), GREY_IN, 0.003)
		for q: Array in [[Vector3(0, 0.612, -0.030), Vector3(0.48, 0.012, 0.045)], [Vector3(0, -0.612, -0.020), Vector3(0.48, 0.012, 0.035)], [Vector3(0.470, 0, -0.022), Vector3(0.012, 0.62, 0.036)], [Vector3(-0.470, 0, -0.022), Vector3(0.012, 0.62, 0.036)]]:
			s.box(q[0], q[1], GREY, 0.004)
		var numbers := ["0", "50", "100", "150", "200", "250", "300"]
		for q: Array in [[0.25, "WINDING", 1.14, 1.42], [-0.12, "OIL", 0.69, 0.84]]:
			GearCloseup.face(s, Vector3(-0.2, q[0], -0.012), 0.112, numbers, "°F", q[2], q[3])
			s.label(Vector3(-0.2, float(q[0]) - 0.140, -0.0108), Vector2(0.075, 0.016), INK, [[q[1], 0.017, 0.0, PAPER]])
			# The thin tube from its bulb in the oil.
			s.tube([Vector3(-0.2, float(q[0]) + 0.108, -0.030), Vector3(-0.19, float(q[0]) + 0.150, -0.022), Vector3(-0.34, float(q[0]) + 0.160, -0.016), Vector3(-0.42, float(q[0]) + 0.10, -0.016), Vector3(-0.42, -0.60, -0.016)], 0.0035, COPPER, 6)
		# The breakers in a row, one for each circuit, off to the side the handle of a dead one.
		s.box(Vector3(0.2, 0.06, -0.014), Vector3(0.115, 0.375, 0.006), "#a5a8a5:0.5:0.1:0.5", 0.003)
		for i in 6:
			var p := Vector3(0.2, 0.35 - i * 0.12, -0.030)
			s.box(p, Vector3(0.050, 0.041, 0.016), PHENOLIC, 0.003)
			s.box(p + Vector3(0, 0, -0.017), Vector3(0.012, 0.022, 0.003), "#0a0a0a:0.5:0.0:0.2", 0.001)
			s.box(Transform3D(Basis(Vector3.RIGHT, -0.35), p + Vector3(0, 0.006, -0.024)), Vector3(0.0075, 0.010, 0.009), "#c9c9c4:0.5:0.0:0.6", 0.002)
			s.text("#d8d8d0:0.5:0.0:0.2", "20", 0.008, p + Vector3(-0.032, 0.018, -0.0166))
			s.label(p + Vector3(0.085, 0, 0.009), Vector2(0.026, 0.014), PAPER, [[["FAN 1", "FAN 2", "FAN 3", "HEATER", "LIGHT", "SPARE"][i], 0.011, 0.0, INK]])
			s.tube([p + Vector3(-0.050, 0.0, 0.006), p + Vector3(-0.085, 0.0, 0.004), p + Vector3(-0.100, -0.020, 0.006)], 0.0032, "#7c1512:0.6:0.0:0.3", 6)
		# Below them the strip that all the thin wires come to, and the duct they run in.
		s.box(Vector3(0.095, 0.02, -0.022), Vector3(0.014, 0.42, 0.012), "#b9bcb8:0.6:0.0:0.4", 0.002)
		s.box(Vector3(0.10, -0.46, -0.020), Vector3(0.24, 0.022, 0.010), PHENOLIC, 0.003)
		for i in 14:
			s.bolt(Vector3(-0.12 + i * 0.034, -0.46, -0.030), Vector3.FORWARD, 0.0050, TIN)
			s.tube([Vector3(-0.12 + i * 0.034, -0.478, -0.026), Vector3(-0.12 + i * 0.034, -0.53, -0.022), Vector3(-0.10 + i * 0.030, -0.60, -0.014)], 0.0024, ["#7c1512:0.6:0.0:0.3", "#17407e:0.6:0.0:0.3", "#d0d0c8:0.6:0.0:0.3", "#151515:0.6:0.0:0.3"][i % 4], 5)
		s.label(Vector3(0, 0.535, -0.0108), Vector2(0.33, 0.030), INK, [["TRANSFORMER 2   COOLING", 0.026, 0.0, PAPER]])
		s.label(Vector3(-0.2, -0.335, -0.0108), Vector2(0.115, 0.045), PAPER, [["FANS ON   175 °F", 0.013, 0.018, INK], ["ALARM   220 °F", 0.013, -0.004, INK], ["TRIP   240 °F", 0.013, -0.026, "#a81410:0.5:0.0:0.3"]]))


## One of the fans under the fins, facing -Z behind its guard. One that has burned out is brown and still.
static func fan(good: bool) -> ArrayMesh:
	return GearCloseup._of(["fan", good], func(s: FineSolid) -> void:
		var ring := GREY if good else "#6c5a4a:0.75:0.1:1.0"
		var blade := "#a9adae:0.42:0.6:0.7" if good else "#4a2f1e:0.85:0.1:1.0"
		s.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0.352, 0.0), Vector2(0.352, 0.050), Vector2(0.362, 0.066), Vector2(0.380, 0.070), Vector2(0.380, 0.060), Vector2(0.368, 0.052), Vector2(0.368, 0.0)], ring, 40)
		s.turned(Vector3(0, 0, -0.002), Vector3.FORWARD, [Vector2(0.352, 0.0), Vector2(0.0, 0.0001)], "#0c0d0d:0.9:0.0:0.3", 30)
		# Five blades, each a bent sheet, on a hub with the motor behind.
		s.use(blade)
		for i in 5:
			s.at = Transform3D(Basis(Vector3.BACK, i * TAU / 5.0), Vector3(0, 0, -0.034))
			for k in 5:
				var a0 := -0.36 + k * 0.17
				var a1 := a0 + 0.17
				for r: Array in [[0.055, 0.19], [0.19, 0.335]]:
					var p := []
					var out := []
					for q: Array in [[a0, r[0]], [a0, r[1]], [a1, r[1]], [a1, r[0]]]:
						var a: float = float(q[0]) * (0.75 + 0.25 * float(q[1]) / 0.335)
						p.append(Vector3(sin(a), cos(a), 0) * float(q[1]) + Vector3(0, 0, float(q[0]) * 0.065))
						out.append(Vector3(cos(a) * 0.32, -sin(a) * 0.32, -1.0).normalized())
					s.quad4(p, out)
		s.at = Transform3D.IDENTITY
		s.turned(Vector3(0, 0, -0.006), Vector3.FORWARD, [Vector2(0.066, 0.0), Vector2(0.066, 0.034), Vector2(0.056, 0.042), Vector2(0.0, 0.043)], blade, 18)
		s.bolt(Vector3(0, 0, -0.048), Vector3.FORWARD, 0.010)
		# The guard: rings of wire on four bars.
		s.level = FineSolid.NEAR
		for r: float in [0.10, 0.165, 0.23, 0.295]:
			var line := []
			for k in 25:
				var a := TAU * k / 24.0
				line.append(Vector3(cos(a) * r, sin(a) * r, -0.074))
			s.tube(line, 0.0022, STEEL if good else ring, 4, false)
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0
			var way := Vector3(cos(a), sin(a), 0)
			s.tube([way * 0.07 + Vector3(0, 0, -0.078), way * 0.30 + Vector3(0, 0, -0.078), way * 0.372 + Vector3(0, 0, -0.068)], 0.0035, STEEL if good else ring, 5)
			s.bolt(way * 0.372 + Vector3(0, 0, -0.070), Vector3.FORWARD, 0.006)
		s.label(Vector3(0, -0.0, -0.080), Vector2(0.040, 0.016), PAPER if good else "#8d7f6a:0.8:0.0:0.6", [["26 IN  1/3 HP", 0.009, 0.0, INK]]))
