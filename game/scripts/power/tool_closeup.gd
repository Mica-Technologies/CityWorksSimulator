class_name ToolCloseup
## What a power crew sets down in the street for a while: the thumper that finds a break in a cable, the blower for a vault,
## and the little boxes in the sidewalk and in the foot of a light pole. Front to -Z, about the foot.

const ORANGE := "#a83f0b:0.60:0.0:1.0"
const YELLOW := "#d9a312:0.48:0.0:0.8"
const BLACK := "#1b1c1e:0.6:0.0:0.6"
const STEEL := GearCloseup.STEEL
const INK := GearCloseup.INK
const PAPER := GearCloseup.PAPER


static func thumper() -> ArrayMesh:
	return GearCloseup._of("thumper", func(s: FineSolid) -> void:
		s.box(Vector3(0, 0.54, 0), Vector3(0.335, 0.335, 0.275), ORANGE, 0.022)
		s.box(Vector3(0, 0.200, 0), Vector3(0.345, 0.018, 0.285), BLACK, 0.006)
		s.rusty(Vector3(-0.31, 0.225, -0.2762), Vector3(0.31, 0.225, -0.2762), 0.07, Vector3.FORWARD, ORANGE)
		s.level = FineSolid.NEAR
		for e: float in [-1.0, 1.0]:
			for i in 7:
				s.box(Transform3D(Basis(Vector3.BACK, e * 0.5), Vector3(e * 0.337, 0.42 - i * 0.022, 0.02)), Vector3(0.0018, 0.009, 0.14), BLACK, 0.0008)
		# The panel in its frame, a little sunk.
		s.box(Vector3(0, 0.745, -0.277), Vector3(0.285, 0.118, 0.006), BLACK, 0.004)
		s.box(Vector3(0, 0.745, -0.2825), Vector3(0.272, 0.106, 0.002), "#a7aba9:0.5:0.2:0.4", 0.001)
		s.level = FineSolid.ALL
		GearCloseup.face(s, Vector3(0.165, 0.750, -0.284), 0.074, ["0", "4", "8", "12", "16"], "KV", 0.0 + 1.125, 1.2)
		s.level = FineSolid.NEAR
		var z := -0.2848
		s.turned(Vector3(0.028, 0.735, z), Vector3.FORWARD, [Vector2(0.030, 0.0), Vector2(0.027, 0.018), Vector2(0.024, 0.021), Vector2(0.0, 0.021)], BLACK, 20)
		s.box(Transform3D(Basis(Vector3.BACK, 0.7), Vector3(0.028, 0.735, z) + Basis(Vector3.BACK, 0.7) * Vector3(0, 0.014, -0.0215)), Vector3(0.0018, 0.010, 0.0006), "white", 0.0)
		for k in 11:
			var a := 2.2 - 4.4 * k / 10.0
			s.box(Transform3D(Basis(Vector3.BACK, -a), Vector3(0.028 + sin(a) * 0.037, 0.735 + cos(a) * 0.037, z - 0.0002)), Vector3(0.0009, 0.0035, 0.0002), INK, 0.0)
		s.text(INK, "RAISE", 0.009, Vector3(0.028, 0.788, z - 0.0002))
		# The button that stops it, the lamp that says it is charged, the key.
		s.turned(Vector3(-0.090, 0.735, z), Vector3.FORWARD, [Vector2(0.034, 0.0), Vector2(0.034, 0.003), Vector2(0.0, 0.003)], "#dcb01a:0.5:0.0:0.3", 22)
		s.turned(Vector3(-0.090, 0.735, z), Vector3.FORWARD, [Vector2(0.012, 0.003), Vector2(0.012, 0.018), Vector2(0.025, 0.020), Vector2(0.025, 0.026), Vector2(0.020, 0.033), Vector2(0.0, 0.035)], "#b8140e:0.35:0.0:0.3", 20)
		s.text(INK, "STOP", 0.011, Vector3(-0.090, 0.788, z - 0.0002))
		s.turned(Vector3(-0.185, 0.765, z), Vector3.FORWARD, [Vector2(0.015, 0.0), Vector2(0.015, 0.005), Vector2(0.012, 0.007), Vector2(0.011, 0.013), Vector2(0.0, 0.017)], "#d2200f:0.15:0.0:0.0", 16)
		s.text(INK, "HIGH VOLTAGE ON", 0.008, Vector3(-0.185, 0.795, z - 0.0002), 0.12)
		s.turned(Vector3(-0.185, 0.700, z), Vector3.FORWARD, [Vector2(0.011, 0.0), Vector2(0.011, 0.005), Vector2(0.0, 0.005)], STEEL, 16)
		s.box(Vector3(-0.185, 0.700, z - 0.014), Vector3(0.0015, 0.009, 0.010), STEEL, 0.001)
		s.text(INK, "KEY", 0.008, Vector3(-0.185, 0.677, z - 0.0002))
		s.warning(Vector3(0.190, 0.46, -0.2756), Vector2(0.085, 0.085), "12000 VOLTS")
		s.text(PAPER, "CABLE THUMPER", 0.026, Vector3(-0.095, 0.53, -0.2756), 0.30)
		s.text(PAPER, "GROUND IT BEFORE YOU TOUCH THE CABLE", 0.012, Vector3(-0.095, 0.490, -0.2756), 0.30)
		s.level = FineSolid.ALL
		# Its lead on two hooks: thick and red, with a clamp, and the green one for ground.
		for q: Array in [["#8f1a14:0.55:0.0:0.5", 0.0120, 0.105, 0.0], ["#1f5c33:0.6:0.0:0.5", 0.0085, 0.075, 0.030]]:
			var line := []
			for k in 49:
				var a := TAU * k / 16.0
				line.append(Vector3(-0.095 + sin(a) * float(q[2]) * 1.2, 0.345 + cos(a) * float(q[2]) * 0.62, -0.294 - float(q[3]) - (k / 16) * float(q[1]) * 1.5))
			line.append(Vector3(-0.20, 0.27, -0.315 - float(q[3])))
			line.append(Vector3(-0.23, 0.20, -0.330 - float(q[3])))
			s.tube(line, q[1], q[0], 7)
			s.box(Vector3(-0.235, 0.165, -0.332 - float(q[3])), Vector3(0.013, 0.036, 0.008), STEEL, 0.004)
		for x: float in [-0.165, -0.025]:
			s.tube([Vector3(x, 0.375, -0.274), Vector3(x, 0.372, -0.352), Vector3(x, 0.392, -0.366)], 0.006, STEEL, 7)
		# Two wheels, two feet, and the handle to tip it by.
		s.rod(Vector3(-0.38, 0.17, 0.12), Vector3(0.38, 0.17, 0.12), 0.012, STEEL, 10)
		for e: float in [-1.0, 1.0]:
			var way := Vector3(e, 0, 0)
			s.turned(Vector3(e * 0.352, 0.17, 0.12), way, [Vector2(0.125, 0.002), Vector2(0.155, 0.0), Vector2(0.168, 0.010), Vector2(0.170, 0.028), Vector2(0.168, 0.046), Vector2(0.155, 0.056), Vector2(0.125, 0.054), Vector2(0.112, 0.046)], "rubber", 26)
			s.turned(Vector3(e * 0.352, 0.17, 0.12), way, [Vector2(0.112, 0.046), Vector2(0.095, 0.034), Vector2(0.045, 0.036), Vector2(0.036, 0.052), Vector2(0.018, 0.058), Vector2(0.0, 0.058)], "#c5c7c4:0.45:0.3:0.8", 18)
			s.box(Vector3(e * 0.27, 0.09, -0.20), Vector3(0.024, 0.09, 0.024), BLACK, 0.005)
			s.tube([Vector3(e * 0.25, 0.62, 0.282), Vector3(e * 0.25, 0.92, 0.29), Vector3(e * 0.25, 1.02, 0.40), Vector3(e * 0.245, 1.05, 0.48), Vector3(e * 0.215, 1.055, 0.50), Vector3(0, 1.055, 0.50)], 0.0135, STEEL, 9)
		s.rod(Vector3(-0.16, 1.055, 0.50), Vector3(0.16, 1.055, 0.50), 0.0185, "rubber", 12))


## The blower for a vault, with its hose of ribbed cloth down the hole.
static func blower() -> ArrayMesh:
	return GearCloseup._of("blower", func(s: FineSolid) -> void:
		var mid := Vector3(-0.22, 0.28, 0)
		s.turned(mid, Vector3.RIGHT, [Vector2(0.13, -0.075), Vector2(0.140, -0.070), Vector2(0.150, -0.030), Vector2(0.235, 0.0), Vector2(0.255, 0.018), Vector2(0.262, 0.05), Vector2(0.262, 0.39), Vector2(0.255, 0.422), Vector2(0.240, 0.440), Vector2(0.222, 0.440), Vector2(0.218, 0.405)], YELLOW, 32)
		for x: float in [0.10, 0.33]:
			s.turned(mid, Vector3.RIGHT, [Vector2(0.262, x), Vector2(0.268, x + 0.006), Vector2(0.268, x + 0.020), Vector2(0.262, x + 0.026)], YELLOW, 32)
		s.turned(mid, Vector3.RIGHT, [Vector2(0.218, 0.330), Vector2(0.0, 0.331)], "#0b0b0c:0.9:0.0:0.2", 24)
		s.turned(mid, Vector3.RIGHT, [Vector2(0.070, 0.33), Vector2(0.070, 0.390), Vector2(0.055, 0.404), Vector2(0.0, 0.406)], BLACK, 18)
		s.level = FineSolid.NEAR
		for i in 6:
			var a := TAU * i / 6.0
			s.box(Transform3D(Basis(Vector3.RIGHT, a) * Basis(Vector3.UP, 0.5), mid + Vector3(0.365, 0, 0) + Basis(Vector3.RIGHT, a) * Vector3(0, 0.135, 0)), Vector3(0.0015, 0.075, 0.034), "#44464a:0.5:0.1:0.4", 0.0)
		for r: float in [0.060, 0.095, 0.130, 0.165, 0.200]:
			var ring := []
			for k in 25:
				ring.append(mid + Vector3(0.432, cos(TAU * k / 24.0) * r, sin(TAU * k / 24.0) * r))
			s.tube(ring, 0.0024, STEEL, 4, false)
		for k in 3:
			var w := Vector3(0, cos(PI * k / 3.0), sin(PI * k / 3.0)) * 0.222
			s.rod(mid + Vector3(0.435, 0, 0) - w, mid + Vector3(0.435, 0, 0) + w, 0.0032, STEEL, 5)
		s.level = FineSolid.ALL
		# The frame it stands in, its handle, the box with the switch and the cord.
		for z: float in [-0.19, 0.19]:
			s.tube([Vector3(-0.24, 0.018, z), Vector3(0.24, 0.018, z)], 0.017, BLACK, 9)
			for x: float in [-0.15, 0.15]:
				s.tube([Vector3(x, 0.02, z), Vector3(x, 0.115, z * 0.90)], 0.013, BLACK, 8)
		s.tube([Vector3(-0.14, 0.53, 0), Vector3(-0.13, 0.60, 0), Vector3(-0.09, 0.615, 0), Vector3(0.09, 0.615, 0), Vector3(0.13, 0.60, 0), Vector3(0.14, 0.53, 0)], 0.013, BLACK, 9)
		s.box(Vector3(0.02, 0.42, -0.232), Vector3(0.060, 0.045, 0.030), BLACK, 0.006)
		s.box(Vector3(0.02, 0.425, -0.263), Vector3(0.014, 0.020, 0.003), "#b8140e:0.4:0.0:0.3", 0.002)
		s.tube([Vector3(0.08, 0.41, -0.235), Vector3(0.15, 0.34, -0.28), Vector3(0.19, 0.12, -0.30), Vector3(0.26, 0.010, -0.33), Vector3(0.42, 0.008, -0.38), Vector3(0.50, 0.008, -0.30)], 0.0055, BLACK, 7)
		s.text(INK, "FRESH AIR 1500 CFM", 0.020, Vector3(0.008, 0.275, -0.2630), 0.175)
		# The hose, ribbed by the wire in it, bending as it goes down.
		var way := [Vector3(-0.27, 0.28, 0), Vector3(-0.60, 0.30, 0.10), Vector3(-1.0, 0.22, 0.35), Vector3(-1.2, -0.05, 0.60)]
		var line := []
		var wide := []
		for k in 57:
			line.append(PowerModels._on_line(way, k / 56.0))
			wide.append(0.131 if k % 2 == 0 else 0.117)
		s.tube(line, wide, "#c99a1a:0.78:0.0:0.9", 14)
		s.turned(Vector3(-0.285, 0.28, 0), Vector3.LEFT, [Vector2(0.131, -0.012), Vector2(0.136, -0.010), Vector2(0.136, 0.010), Vector2(0.131, 0.012)], STEEL, 22))


## The box for the wires of a light in the sidewalk, shut or with its lid beside it. A hole can't be dug into the street, so
## its walls are drawn darker toward the middle.
static func hand_box(open: bool) -> ArrayMesh:
	return GearCloseup._of(["hand box", open], func(s: FineSolid) -> void:
		const STONE := "#87847c:0.93:0.0:0.9"
		for q: Array in [[Vector3(0, 0.006, 0.222), Vector3(0.36, 0.020, 0.038)], [Vector3(0, 0.006, -0.222), Vector3(0.36, 0.020, 0.038)], [Vector3(0.325, 0.006, 0), Vector3(0.035, 0.020, 0.186)], [Vector3(-0.325, 0.006, 0), Vector3(0.035, 0.020, 0.186)]]:
			s.box(q[0], q[1], STONE, 0.006)
		var lid := func(at: Transform3D) -> void:
			s.at = at
			s.box(Vector3.ZERO, Vector3(0.286, 0.011, 0.180), "#9a978d:0.9:0.0:1.0", 0.005)
			s.level = FineSolid.NEAR
			# A grain so that nobody slips, cast letters, two bolts and the slot for the hook.
			for i in 13:
				for j in 7:
					if absi(j - 3) > 1 or absi(i - 6) > 4:
						s.box(Vector3((i - 6) * 0.040, 0.0115, (j - 3) * 0.046), Vector3(0.011, 0.0012, 0.0030) if (i + j) % 2 else Vector3(0.0030, 0.0012, 0.011), "#a5a298:0.88:0.0:0.9", 0.0)
			var was := s.at
			s.at = was * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.0118, 0))
			s.text("#57544d:0.9:0.0:0.6", "STREET LIGHTING", 0.036, Vector3.ZERO, 0.32)
			s.at = was
			for e: float in [-1.0, 1.0]:
				s.turned(Vector3(e * 0.255, 0.0112, e * 0.145), Vector3.UP, [Vector2(0.015, 0.0), Vector2(0.0, 0.0002)], "#0c0c0c:0.9:0.0:0.3", 14)
				s.bolt(Vector3(e * 0.255, 0.0100, e * 0.145), Vector3.UP, 0.0072)
			s.box(Vector3(-0.255, 0.0113, 0), Vector3(0.007, 0.0004, 0.024), "#0c0c0c:0.9:0.0:0.3", 0.0)
			s.level = FineSolid.ALL
			s.at = Transform3D.IDENTITY
		if not open:
			s.box(Vector3(0, 0.010, 0), Vector3(0.292, 0.004, 0.186), "#0d0d0c:0.95:0.0:0.4", 0.0)
			lid.call(Transform3D(Basis.IDENTITY, Vector3(0, 0.017, 0)))
			return
		# Leaning on its frame, off the hole.
		lid.call(Transform3D(Basis(Vector3.UP, 0.10) * Basis(Vector3.RIGHT, -0.055), Vector3(0.02, 0.040, 0.462)))
		var shades := ["#5d5a53:0.95:0.0:0.8", "#3a3833:0.95:0.0:0.8", "#1f1e1b:0.95:0.0:0.6", "#0e0d0c:0.95:0.0:0.4"]
		var a := Vector2(0.291, 0.185)
		for i in 4:
			var b := a - Vector2(0.018, 0.018) * (1.0 + i * 0.4)
			s.use(shades[i])
			var y := 0.0235 - i * 0.0006
			for k in 4:
				var f := func(v: Vector2, n: int) -> Vector3: return Vector3(v.x * [1, -1, -1, 1][n % 4], y, v.y * [1, 1, -1, -1][n % 4])
				s.quad(f.call(a, k), f.call(a, k + 1), f.call(b, k + 1), f.call(b, k), Vector3.UP)
			a = b
		s.use(shades[3])
		s.quad(Vector3(a.x, 0.021, a.y), Vector3(-a.x, 0.021, a.y), Vector3(-a.x, 0.021, -a.y), Vector3(a.x, 0.021, -a.y), Vector3.UP)
		# The wires that come up out of two pipes, in a coil, and the splice between them.
		for q: Array in [[Vector3(-0.19, 0.022, 0.09)], [Vector3(0.19, 0.022, 0.09)]]:
			s.turned(q[0], Vector3.UP, [Vector2(0.030, 0.0), Vector2(0.030, 0.010), Vector2(0.025, 0.010), Vector2(0.025, 0.001)], "#6b6f72:0.6:0.0:0.6", 16)
		for i in 3:
			var y := 0.030 + i * 0.006
			var z := -0.030 - i * 0.030
			var what: String = PanelCloseup.WIRES[[0, 1, 3][i]]
			s.tube([Vector3(-0.19 + i * 0.012, 0.020, 0.09), Vector3(-0.20 + i * 0.010, y + 0.012, 0.04), Vector3(-0.17, y + 0.010, z), Vector3(-0.09, y + 0.004, z - 0.010), Vector3(-0.045, y + 0.004, z)], 0.0052, what, 7)
			s.tube([Vector3(0.19 - i * 0.012, 0.020, 0.09), Vector3(0.20 - i * 0.010, y + 0.012, 0.03), Vector3(0.17, y + 0.012, z - 0.020), Vector3(0.09, y + 0.004, z - 0.006), Vector3(0.045, y + 0.004, z)], 0.0052, what, 7)
			s.turned(Vector3(-0.055, y + 0.004, z), Vector3.RIGHT, [Vector2(0.006, 0.0), Vector2(0.0105, 0.010), Vector2(0.0110, 0.055), Vector2(0.0105, 0.100), Vector2(0.006, 0.110)], "#101011:0.5:0.0:0.6", 12))


## The hole in the foot of a light pole with its cover off: the holder of the fuse, and the wires.
static func handhole() -> ArrayMesh:
	return GearCloseup._of("handhole", func(s: FineSolid) -> void:
		var rim := FineSolid.rounded(0.058, 0.735, 1.005, 0.050)
		var hole := FineSolid.rounded(0.048, 0.745, 0.995, 0.040)
		s.wall(rim, -0.074, -0.0900, "#7f8486:0.6:0.4:0.8")
		s.wall(hole, -0.0905, -0.0912, "#0a0a0a:0.95:0.0:0.4")
		s.skin(hole, -0.0912, -0.099, "#7f8486:0.6:0.4:0.8", true)
		for i in rim.size():
			var j := (i + 1) % rim.size()
			s.use("#878c8e:0.55:0.4:0.8")
			s.quad(Vector3(rim[i].x, rim[i].y, -0.099), Vector3(rim[j].x, rim[j].y, -0.099), Vector3(hole[j].x, hole[j].y, -0.099), Vector3(hole[i].x, hole[i].y, -0.099), Vector3.FORWARD)
		s.skin(rim, -0.074, -0.099, "#7f8486:0.6:0.4:0.8")
		for y: float in [0.728, 1.012]:
			s.box(Vector3(0, y, -0.088), Vector3(0.014, 0.012, 0.004), "#7f8486:0.6:0.4:0.8", 0.002)
			s.turned(Vector3(0, y, -0.0921), Vector3.FORWARD, [Vector2(0.0045, 0.0), Vector2(0.0, 0.0002)], "#050505:0.9", 10)
		# The holder comes apart in the middle, so that a pole that is knocked down pulls it open.
		var x := -0.015
		s.turned(Vector3(x, 0.795, -0.108), Vector3.UP, [Vector2(0.006, -0.012), Vector2(0.009, 0.0), Vector2(0.0135, 0.010), Vector2(0.0140, 0.066), Vector2(0.0165, 0.069), Vector2(0.0165, 0.080), Vector2(0.0140, 0.083), Vector2(0.0135, 0.138), Vector2(0.009, 0.148), Vector2(0.006, 0.160)], "#19191a:0.55:0.0:0.6", 16)
		for k in 6:
			s.rod(Vector3(x + cos(k * TAU / 6.0) * 0.0135, 0.812, -0.108 + sin(k * TAU / 6.0) * 0.0135), Vector3(x + cos(k * TAU / 6.0) * 0.0135, 0.855, -0.108 + sin(k * TAU / 6.0) * 0.0135), 0.0014, "#19191a:0.55:0.0:0.6", 4)
		s.tube([Vector3(x, 0.950, -0.108), Vector3(x + 0.006, 0.975, -0.108), Vector3(0.012, 0.992, -0.100), Vector3(0.020, 0.985, -0.090)], 0.0046, PanelCloseup.WIRES[0], 7)
		s.tube([Vector3(x, 0.786, -0.108), Vector3(x - 0.006, 0.765, -0.108), Vector3(-0.018, 0.750, -0.096), Vector3(-0.016, 0.748, -0.088)], 0.0046, PanelCloseup.WIRES[0], 7)
		s.tube([Vector3(0.025, 0.750, -0.094), Vector3(0.031, 0.80, -0.112), Vector3(0.030, 0.88, -0.115), Vector3(0.026, 0.95, -0.108), Vector3(0.020, 0.99, -0.092)], 0.0046, PanelCloseup.WIRES[2], 7)
		s.tube([Vector3(0.008, 0.748, -0.092), Vector3(0.011, 0.80, -0.102), Vector3(0.008, 0.87, -0.103), Vector3(0.036, 0.90, -0.100)], 0.0035, PanelCloseup.WIRES[3], 6)
		s.bolt(Vector3(0.038, 0.902, -0.098), Vector3.FORWARD, 0.0055))
