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
	s.text(INK, "PELLOWAY METER", 0.0045, m + Vector3(0, -0.047, z - 0.0006), 0.050)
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


# ---------------------------------------------------------------- a row of street lights

const ALU := "#a2a6a7:0.52:0.45:0.9"
const WIRES := ["#151515:0.6:0.0:0.3", "#7c1512:0.6:0.0:0.3", "#d0d0c8:0.6:0.0:0.3", "#1d5a34:0.6:0.0:0.3"]


## A door swung open about the edge on the viewer's right. Its inside faces whoever stands in front; what `fill` adds
## to it is drawn with the hinge at the origin and the door toward -X.
static func _door(s: FineSolid, hinge: Vector3, w: float, h: float, what: String, fill: Callable) -> void:
	var was := s.at
	s.at = was * Transform3D(Basis(Vector3.UP, -0.88), hinge)
	s.box(Vector3(-w / 2.0, 0, 0.004), Vector3(w / 2.0, h / 2.0, 0.003), what, 0.0015)
	for q: Array in [[Vector3(-w / 2.0, h / 2.0 - 0.005, -0.006), Vector3(w / 2.0, 0.005, 0.009)], [Vector3(-w / 2.0, -h / 2.0 + 0.005, -0.006), Vector3(w / 2.0, 0.005, 0.009)], [Vector3(-0.005, 0, -0.006), Vector3(0.005, h / 2.0, 0.009)], [Vector3(-w + 0.005, 0, -0.006), Vector3(0.005, h / 2.0, 0.009)]]:
		s.box(q[0], q[1], what, 0.001)
	s.level = FineSolid.NEAR
	for y: float in [-0.36, 0.36]:
		s.rod(Vector3(0.004, y * h - 0.035, 0.0), Vector3(0.004, y * h + 0.035, 0.0), 0.007, STEEL, 8)
	# The latch: a bar with a hook at both ends.
	s.box(Vector3(-w + 0.040, 0.0, -0.006), Vector3(0.010, 0.050, 0.004), STEEL, 0.002)
	fill.call()
	s.level = FineSolid.ALL
	s.at = was


## The cabinet that feeds a row of street lights: a contactor, the main breaker, and the switch for hand or automatic.
static func light_cabinet(open: bool) -> ArrayMesh:
	return GearCloseup._of(["lighting", open], func(s: FineSolid) -> void:
		s.box(Vector3(0, 0.05, 0), Vector3(0.36, 0.05, 0.26), "concrete", 0.014)
		if open:
			for q: Array in [[Vector3(0, 0.70, 0.176), Vector3(0.30, 0.60, 0.004)], [Vector3(0.296, 0.70, 0), Vector3(0.004, 0.60, 0.18)], [Vector3(-0.296, 0.70, 0), Vector3(0.004, 0.60, 0.18)], [Vector3(0, 0.106, 0), Vector3(0.30, 0.006, 0.18)]]:
				s.box(q[0], q[1], ALU, 0.0015)
			for q: Array in [[Vector3(0.286, 0.70, -0.178), Vector3(0.014, 0.60, 0.003)], [Vector3(-0.286, 0.70, -0.178), Vector3(0.014, 0.60, 0.003)], [Vector3(0, 0.116, -0.178), Vector3(0.30, 0.014, 0.003)]]:
				s.box(q[0], q[1], ALU, 0.001)
		else:
			s.box(Vector3(0, 0.70, 0.0), Vector3(0.30, 0.60, 0.18), ALU, 0.004)
		for e: float in [-1.0, 1.0]:
			s.rusty(Vector3(e * 0.3012, 0.101, -0.18), Vector3(e * 0.3012, 0.101, 0.18), 0.08, Vector3(e, 0, 0), ALU)
		# A roof that stands out all round and slopes to the back.
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.045), Vector3(0, 1.312, -0.004)), Vector3(0.325, 0.013, 0.212), ALU, 0.006)
		s.box(Vector3(0, 1.288, -0.196), Vector3(0.325, 0.016, 0.004), ALU, 0.002)
		if not open:
			s.level = FineSolid.NEAR
			s.box(Vector3(0, 0.70, -0.181), Vector3(0.292, 0.590, 0.002), SEAM, 0.0)
			s.box(Vector3(0, 0.70, -0.187), Vector3(0.288, 0.586, 0.007), ALU, 0.004)
			for y: float in [0.26, 0.70, 1.14]:
				s.rod(Vector3(-0.294, y - 0.04, -0.190), Vector3(-0.294, y + 0.04, -0.190), 0.007, STEEL, 8)
			for i in 6:
				s.box(Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(0, 1.20 - i * 0.022, -0.196)), Vector3(0.12, 0.0085, 0.0018), ALU, 0.0008)
				s.box(Vector3(0, 1.192 - i * 0.022, -0.1945), Vector3(0.12, 0.0035, 0.0004), SEAM, 0.0)
			s.box(Vector3(0.235, 0.70, -0.196), Vector3(0.022, 0.050, 0.003), STEEL, 0.002)
			s.tube([Vector3(0.235, 0.715, -0.196), Vector3(0.235, 0.715, -0.215)], 0.010, STEEL, 10)
			s.box(Vector3(0.235, 0.690, -0.216), Vector3(0.008, 0.034, 0.005), STEEL, 0.003)
			s.warning(Vector3(0, 0.86, -0.1946), Vector2(0.075, 0.075), "240 VOLTS")
			s.label(Vector3(0, 0.985, -0.1946), Vector2(0.115, 0.022), PAPER, [["STREET LIGHTING", 0.019, 0.0, INK]])
			s.level = FineSolid.ALL
			return
		_door(s, Vector3(-0.300, 0.70, -0.182), 0.585, 1.17, ALU, func() -> void:
			s.label(Vector3(-0.29, 0.24, -0.0002), Vector2(0.13, 0.17), PAPER, [["ROW OF LIGHTS", 0.016, 0.14, INK]])
			# The plan of what is wired to what.
			for q: Array in [[0.0, 0.10, 0.09, 0.0012], [0.0, 0.02, 0.09, 0.0012], [0.0, -0.06, 0.09, 0.0012], [0.09, 0.02, 0.0012, 0.08], [-0.09, 0.02, 0.0012, 0.08], [0.0, 0.06, 0.0012, 0.04], [0.03, -0.09, 0.0012, 0.03], [-0.03, -0.09, 0.0012, 0.03]]:
				s.box(Vector3(-0.29 + float(q[0]), 0.24 + float(q[1]), -0.0008), Vector3(q[2], q[3], 0.0002), INK, 0.0)
			s.box(Vector3(-0.29, -0.28, -0.012), Vector3(0.15, 0.10, 0.012), ALU, 0.003))
		var z := 0.150
		s.box(Vector3(0, 0.72, z), Vector3(0.262, 0.545, 0.004), GREY_IN, 0.002)
		z -= 0.004
		# The contactor: three poles in a black block, the coil in the middle, a screw above and below each.
		var c := Vector3(-0.12, 0.95, z)
		s.box(c + Vector3(0, 0, -0.022), Vector3(0.078, 0.092, 0.022), PHENOLIC, 0.004)
		s.box(c + Vector3(0, 0, -0.054), Vector3(0.070, 0.048, 0.012), PHENOLIC, 0.004)
		s.box(c + Vector3(0, 0, -0.068), Vector3(0.022, 0.018, 0.004), "#3a3b3d:0.5:0.0:0.3", 0.002)
		s.label(c + Vector3(0, 0.032, -0.0665), Vector2(0.050, 0.011), PAPER, [["60 A   COIL 120 V", 0.0085, 0.0, INK]])
		for i in 3:
			var x := (i - 1) * 0.048
			for e: float in [-1.0, 1.0]:
				var p := c + Vector3(x, e * 0.070, -0.044)
				s.box(p, Vector3(0.015, 0.014, 0.004), TIN, 0.001)
				s.bolt(p + Vector3(0, 0, -0.004), Vector3.FORWARD, 0.0058, TIN)
				if i != 1:
					s.box(p + Vector3(0.024 if i == 0 else -0.024, e * 0.002, 0.004), Vector3(0.0022, 0.022, 0.016), PHENOLIC, 0.0005)
		# HAND, OFF or AUTO.
		var h := Vector3(-0.12, 0.79, z)
		s.box(h + Vector3(0, 0, -0.016), Vector3(0.042, 0.042, 0.016), "#9da19f:0.5:0.1:0.5", 0.004)
		s.label(h + Vector3(0, 0, -0.0325), Vector2(0.038, 0.038), INK, [["OFF", 0.008, 0.029, PAPER], ["HAND      AUTO", 0.0075, 0.012, PAPER]])
		s.turned(h + Vector3(0, -0.008, -0.032), Vector3.FORWARD, [Vector2(0.016, 0.0), Vector2(0.016, 0.006), Vector2(0.013, 0.008), Vector2(0.0, 0.008)], STEEL, 18)
		s.box(Transform3D(Basis(Vector3.BACK, 0.75), h + Vector3(0, -0.008, -0.046)), Vector3(0.0045, 0.0145, 0.008), PHENOLIC, 0.002)
		# The main breaker.
		var b := Vector3(0.13, 0.72, z)
		s.box(b + Vector3(0, 0, -0.030), Vector3(0.052, 0.085, 0.030), PHENOLIC, 0.004)
		s.box(b + Vector3(0, 0.0, -0.062), Vector3(0.036, 0.040, 0.004), "#2c2b2d:0.5:0.0:0.3", 0.002)
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.4), b + Vector3(0, 0.012, -0.074)), Vector3(0.012, 0.012, 0.016), "#0b0b0c:0.4:0.0:0.4", 0.003)
		s.text(PAPER, "ON", 0.009, b + Vector3(0, 0.031, -0.0664))
		s.text(PAPER, "OFF", 0.009, b + Vector3(0, -0.031, -0.0664))
		s.label(b + Vector3(0, -0.062, -0.0604), Vector2(0.034, 0.010), PAPER, [["MAIN 100 A", 0.008, 0.0, INK]])
		# Three fuses above it, one for each leg of the row, and the strip below for the wires that leave.
		s.box(Vector3(0.13, 0.95, z - 0.012), Vector3(0.070, 0.075, 0.012), "#e0dfd6:0.4:0.0:0.4", 0.003)
		for i in 3:
			var x := 0.13 + (i - 1) * 0.042
			s.rod(Vector3(x, 0.915, z - 0.034), Vector3(x, 0.985, z - 0.034), 0.0095, "#b7a779:0.5:0.0:0.4", 10)
			for y: float in [0.912, 0.980]:
				s.rod(Vector3(x, y, z - 0.034), Vector3(x, y + 0.010, z - 0.034), 0.0102, COPPER, 10)
				s.box(Vector3(x, y + 0.005, z - 0.026), Vector3(0.011, 0.006, 0.006), TIN, 0.001)
		s.box(Vector3(0, 0.44, z - 0.012), Vector3(0.21, 0.026, 0.012), PHENOLIC, 0.003)
		for i in 10:
			s.bolt(Vector3(-0.18 + i * 0.04, 0.44, z - 0.024), Vector3.FORWARD, 0.0062, TIN)
		s.box(Vector3(0, 0.27, z - 0.008), Vector3(0.12, 0.009, 0.005), COPPER, 0.001)
		for i in 7:
			s.bolt(Vector3(-0.09 + i * 0.03, 0.27, z - 0.013), Vector3.FORWARD, 0.0048, TIN)
		# The wires go square, as an electrician bends them.
		for i in 3:
			var x := (i - 1) * 0.048
			var w: String = WIRES[i % 2]
			s.tube([c + Vector3(x, 0.082, -0.036), Vector3(-0.12 + x, 1.08 + i * 0.016, z - 0.026), Vector3(-0.10 + x, 1.10 + i * 0.016, z - 0.024), Vector3(0.11 + x * 0.88, 1.10 + i * 0.016, z - 0.024), Vector3(0.13 + x * 0.88, 1.08 + i * 0.016, z - 0.026), Vector3(0.13 + x * 0.88, 0.992, z - 0.028)], 0.0048, w, 7)
			s.tube([c + Vector3(x, -0.082, -0.036), Vector3(-0.12 + x, 0.850, z - 0.018), Vector3(-0.225 + i * 0.014, 0.835 - i * 0.01, z - 0.014), Vector3(-0.240 + i * 0.014, 0.80, z - 0.014), Vector3(-0.240 + i * 0.014, 0.52, z - 0.014), Vector3(-0.18 + i * 0.04, 0.49, z - 0.016), Vector3(-0.18 + i * 0.04, 0.455, z - 0.022)], 0.0048, w, 7)
			s.tube([Vector3(0.13 + x * 0.88, 0.912, z - 0.030), Vector3(0.13 + x * 0.7, 0.86, z - 0.030), Vector3(0.13 + x * 0.6, 0.80, z - 0.030)], 0.0048, w, 7)
		for i in 10:
			s.tube([Vector3(-0.18 + i * 0.04, 0.425, z - 0.022), Vector3(-0.18 + i * 0.04, 0.36, z - 0.016), Vector3(-0.10 + i * 0.022, 0.20, z - 0.030), Vector3(-0.10 + i * 0.022, 0.13, z - 0.040)], 0.0042, WIRES[i % 4], 6)
		s.tube([Vector3(0.13, 0.636, z - 0.030), Vector3(0.14, 0.56, z - 0.030), Vector3(0.235, 0.50, z - 0.030), Vector3(0.235, 0.12, z - 0.05)], 0.010, GearCloseup.JACKET, 9)
		for x: float in [-0.04, 0.06, 0.235]:
			s.turned(Vector3(x, 0.112, z - 0.045), Vector3.UP, [Vector2(0.034, 0.0), Vector2(0.034, 0.022), Vector2(0.026, 0.026), Vector2(0.026, 0.012)], "#8d9193:0.5:0.45:0.6", 14))


# ---------------------------------------------------------------- on a pole

## The control of a recloser with its door open. Its box is the pole's: this is what is in it.
static func recloser() -> ArrayMesh:
	return GearCloseup._of("recloser", func(s: FineSolid) -> void:
		s.box(Vector3(0, 0, -0.003), Vector3(0.230, 0.390, 0.003), GREY_IN, 0.001)
		for q: Array in [[Vector3(0, 0.386, -0.016), Vector3(0.232, 0.006, 0.016)], [Vector3(0, -0.386, -0.016), Vector3(0.232, 0.006, 0.016)], [Vector3(0.228, 0, -0.016), Vector3(0.006, 0.39, 0.016)], [Vector3(-0.228, 0, -0.016), Vector3(0.006, 0.39, 0.016)]]:
			s.box(q[0], q[1], GREY, 0.002)
		_door(s, Vector3(-0.236, 0, -0.030), 0.455, 0.775, GREY, func() -> void:
			s.box(Vector3(-0.23, -0.20, -0.014), Vector3(0.14, 0.10, 0.014), GREY, 0.003)
			s.box(Vector3(-0.22, -0.15, -0.012), Vector3(0.11, 0.09, 0.004), PAPER, 0.001)
			s.label(Vector3(-0.23, 0.18, -0.0002), Vector2(0.14, 0.085), PAPER, [["BEFORE YOU TOUCH THE LINE", 0.013, 0.055, "#a81410:0.5:0.0:0.3"], ["1  CALL OPERATIONS", 0.012, 0.022, INK], ["2  RECLOSE OFF, TAG ON", 0.012, -0.006, INK], ["3  PULL THE YELLOW HANDLE", 0.012, -0.034, INK]]))
		# The control: a screen, the lamps beside it with their names, and the keys.
		s.box(Vector3(0, 0.135, -0.020), Vector3(0.195, 0.205, 0.015), "#3b3f43:0.5:0.1:0.4", 0.006)
		var z := -0.0355
		s.text(PAPER, "RECLOSER CONTROL", 0.013, Vector3(0, 0.318, z))
		s.text("#9aa0a4:0.5:0.0:0.2", "QUENNIVAR 451", 0.008, Vector3(0, 0.300, z))
		s.box(Vector3(0.060, 0.225, z), Vector3(0.112, 0.050, 0.003), PHENOLIC, 0.002)
		s.box(Vector3(0.060, 0.225, z - 0.0034), Vector3(0.100, 0.040, 0.0004), "#7f9468:0.2:0.0:0.0", 0.0)
		for q: Array in [["A 212   B 208   C 215", 0.241], ["12.4 KV   60.0 HZ", 0.223], ["BATTERY 13.1 V", 0.205]]:
			s.text("#1c2415:0.6:0.0:0.0", q[0], 0.010, Vector3(0.060, q[1], z - 0.0044), 0.18)
		for i in 6:
			var y := 0.268 - i * 0.0185
			s.turned(Vector3(-0.080, y, z), Vector3.FORWARD, [Vector2(0.0042, 0.0), Vector2(0.0042, 0.002), Vector2(0.0, 0.004)], ["#c2200f:0.2:0.0:0.0", "#3a1512:0.3:0.0:0.0", "#3a1512:0.3:0.0:0.0", "#3a1512:0.3:0.0:0.0", "#1fae3f:0.2:0.0:0.0", "#1fae3f:0.2:0.0:0.0"][i], 10)
			s.text(PAPER, ["CLOSED", "OPEN", "LOCKOUT", "TARGET", "AC", "BATTERY"][i], 0.0072, Vector3(-0.128, y, z), 0.075)
		for i in 12:
			s.box(Vector3(0.140 - (i % 4) * 0.040, 0.150 - (i / 4) * 0.026, z), Vector3(0.0165, 0.0095, 0.0022), "#c8cbc8:0.5:0.0:0.4", 0.002)
			s.text(INK, ["1", "2", "3", "UP", "4", "5", "6", "DN", "7", "8", "9", "ENT"][i], 0.008, Vector3(0.140 - (i % 4) * 0.040, 0.150 - (i / 4) * 0.026, z - 0.0026), 0.026)
		# The two large buttons under their guards, and the switch that lets it try again.
		for q: Array in [[0.135, "#b3170f:0.35:0.0:0.4", "CLOSE"], [0.050, "#127a34:0.35:0.0:0.4", "TRIP"]]:
			s.turned(Vector3(q[0], 0.020, z), Vector3.FORWARD, [Vector2(0.024, 0.0), Vector2(0.024, 0.008), Vector2(0.020, 0.009), Vector2(0.020, 0.004)], STEEL, 20)
			s.turned(Vector3(q[0], 0.020, z), Vector3.FORWARD, [Vector2(0.0175, 0.002), Vector2(0.0175, 0.011), Vector2(0.015, 0.013), Vector2(0.0, 0.0135)], q[1], 18)
			s.text(PAPER, q[2], 0.0095, Vector3(q[0], -0.016, z))
		for q: Array in [[-0.040, "RECLOSE"], [-0.125, "GROUND"]]:
			s.turned(Vector3(q[0], 0.020, z), Vector3.FORWARD, [Vector2(0.011, 0.0), Vector2(0.011, 0.004), Vector2(0.007, 0.006), Vector2(0.0, 0.006)], STEEL, 6)
			s.tube([Vector3(q[0], 0.020, z - 0.004), Vector3(q[0], 0.034, z - 0.026)], [0.0035, 0.0052], STEEL, 8)
			s.text(PAPER, q[1], 0.0085, Vector3(q[0], -0.016, z), 0.075)
			s.text(PAPER, "ON", 0.007, Vector3(q[0], 0.050, z))
		# The strip where the pole's wires come in, and the battery on its shelf.
		s.box(Vector3(0, -0.115, -0.014), Vector3(0.175, 0.017, 0.010), PHENOLIC, 0.002)
		for i in 12:
			s.bolt(Vector3(-0.154 + i * 0.028, -0.115, -0.024), Vector3.FORWARD, 0.0048, TIN)
			if i % 3 != 2:
				s.tube([Vector3(-0.154 + i * 0.028, -0.100, -0.022), Vector3(-0.150 + i * 0.027, -0.082, -0.022), Vector3(-0.12 + i * 0.022, -0.074, -0.010)], 0.0024, WIRES[i % 4], 5)
		s.box(Vector3(0, -0.340, -0.055), Vector3(0.175, 0.005, 0.052), GREY, 0.002)
		s.box(Vector3(0, -0.244, -0.054), Vector3(0.148, 0.088, 0.044), "#232427:0.55:0.0:0.6", 0.006)
		s.box(Vector3(0, -0.153, -0.054), Vector3(0.150, 0.008, 0.046), "#17181a:0.5:0.0:0.5", 0.004)
		s.label(Vector3(0, -0.250, -0.0985), Vector2(0.105, 0.048), "#d9d9d2:0.5:0.0:0.5", [["12 V   26 AH", 0.022, 0.018, INK], ["SEALED LEAD, KEEP UPRIGHT", 0.0095, -0.008, INK], ["CHANGE EVERY 5 YEARS", 0.0095, -0.028, "#a81410:0.5:0.0:0.3"]])
		s.box(Vector3(0, -0.300, -0.056), Vector3(0.152, 0.006, 0.047), STEEL, 0.001)
		for q: Array in [[-0.095, 1, "+"], [0.095, 0, "-"]]:
			s.box(Vector3(q[0], -0.142, -0.066), Vector3(0.009, 0.006, 0.009), "#8f9292:0.5:0.6:0.4", 0.002)
			s.box(Vector3(q[0], -0.134, -0.066), Vector3(0.012, 0.005, 0.012), "#b01714:0.5:0.0:0.4" if q[1] == 1 else PHENOLIC, 0.003)
			s.tube([Vector3(q[0], -0.134, -0.060), Vector3(float(q[0]) * 1.5, -0.128, -0.045), Vector3(float(q[0]) * 1.95, -0.10, -0.020), Vector3(float(q[0]) * 1.98, -0.05, -0.012)], 0.0040, WIRES[q[1]], 7)
			s.text("#d9d9d2:0.5:0.0:0.3", q[2], 0.018, Vector3(q[0], -0.178, -0.0985)))
