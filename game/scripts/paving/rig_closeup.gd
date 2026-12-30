class_name RigCloseup
extends RefCounted
## What somebody sees who walks up to a machine of the paving train: the tack truck's tank and spray bar, the plate
## compactor, and on the others the lettering, the bolts, the hoses and the stickers.

const INK := TrashCloseup.INK
const PAPER := TrashCloseup.PAPER
const AMBER := "#e2a512:0.5:0.0:0.6"
const FACE_X := TrashCloseup.FACE_X
const FACE_BACK := TrashCloseup.FACE_BACK
const TANK := "#a7abac:0.34:0.55:0.9"
const TAR := "#0b0a09:0.35:0.0:0.2"


static func _side(e: float) -> Basis:
	return FACE_X if e > 0.0 else FACE_X.transposed()


## Danger in red over black words on white, or in black on yellow: half its size, and up to three rows under the head.
static func danger(s: FineSolid, p: Vector3, face: Basis, half: Vector2, rows: Array, head := "DANGER") -> void:
	var red := head == "DANGER"
	var cap := half.y * 0.36
	var l := [[head, cap, half.y * 0.60, "#b3170f:0.5" if red else INK]]
	for i in rows.size():
		l.append([rows[i], half.y * 0.22, half.y * (0.10 - 0.36 * i), INK])
	TrashCloseup.sign_(s, p, face, half, PAPER if red else AMBER, l)


## A sheet bent along `line` in (z, y) that shades as one smooth curve, seen from both sides.
static func curved(s: Solid, line: Array, x0: float, x1: float, what: String) -> void:
	s.use(what)
	var ns := []
	for i in line.size():
		var d := ((line[mini(i + 1, line.size() - 1)] as Vector2) - (line[maxi(i - 1, 0)] as Vector2)).normalized()
		ns.append(Vector3(0, d.x, -d.y))
	for f: float in [1.0, -1.0]:
		for i in line.size() - 1:
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var o0: Vector3 = ns[i] * f
			var o1: Vector3 = ns[i + 1] * f
			var u := o0 * 0.006
			var w := o1 * 0.006
			s.quad4([Vector3(x0, a.y, a.x) + u, Vector3(x0, b.y, b.x) + w, Vector3(x1, b.y, b.x) + w, Vector3(x1, a.y, a.x) + u], [o0, o1, o1, o0])


# ---------------------------------------------------------------- the plate compactor

## One plate with its lips turned up, weights in a housing on it, and an engine over them on rubber feet; it is pushed by
## a bar at (0.94 up, 0.78 back).
static func compactor(s: FineSolid, paint: String) -> void:
	const BLACK := "#17181a:0.55:0:0.6"
	RigBodies.hull(s, [Vector2(-0.345, 0.105), Vector2(-0.285, 0.028), Vector2(-0.260, 0.012), Vector2(0.185, 0.012), Vector2(0.210, 0.028), Vector2(0.275, 0.095), Vector2(0.265, 0.103), Vector2(0.200, 0.046), Vector2(0.180, 0.038), Vector2(-0.255, 0.038), Vector2(-0.278, 0.046), Vector2(-0.335, 0.112)], -0.25, 0.25, "worn", 0.012, 0.004)
	# Ribs, and the housing with the weights that shake it.
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * 0.228, 0.055, -0.03), Vector3(0.006, 0.022, 0.19), "worn", 0.002)
	RigBodies.hull(s, [Vector2(-0.18, 0.038), Vector2(-0.18, 0.12), Vector2(-0.13, 0.165), Vector2(0.01, 0.165), Vector2(0.06, 0.12), Vector2(0.06, 0.038)], -0.115, 0.115, paint, 0.03, 0.008)
	s.turned(Vector3(0.115, 0.095, -0.06), Vector3.RIGHT, [Vector2(0.050, 0.0), Vector2(0.050, 0.012), Vector2(0.042, 0.016), Vector2(0.0, 0.016)], "steel", 20)
	for e: float in [-1.0, 1.0]:
		for z: float in [-0.19, 0.13]:
			s.turned(Vector3(e * 0.175, 0.038, z), Vector3.UP, [Vector2(0.034, 0.0), Vector2(0.034, 0.008), Vector2(0.022, 0.018), Vector2(0.022, 0.085), Vector2(0.032, 0.095), Vector2(0.032, 0.108)], "rubber", 14)
			s.bolt(Vector3(e * 0.175, 0.168, z), Vector3.UP, 0.008)
	# The deck, its edges turned down, and the engine.
	s.box(Vector3(0, 0.155, -0.02), Vector3(0.215, 0.010, 0.225), paint, 0.007)
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * 0.211, 0.140, -0.02), Vector3(0.005, 0.020, 0.22), paint, 0.003)
	s.box(Vector3(0, 0.200, -0.02), Vector3(0.085, 0.035, 0.10), "#5c6063:0.5:0.5", 0.015, 2)       # crankcase
	s.box(Vector3(0.02, 0.290, -0.095), Vector3(0.062, 0.058, 0.058), "#4a4d50:0.55:0.5", 0.008)      # cylinder
	s.level = FineSolid.NEAR
	for i in 7:
		s.box(Vector3(0.02, 0.243 + i * 0.016, -0.100), Vector3(0.074, 0.0028, 0.070), "#777b7e:0.45:0.6", 0.0)
	s.level = FineSolid.ALL
	# The fan's shroud with the pull cord in it, on the left.
	s.turned(Vector3(-0.080, 0.275, -0.01), Vector3.LEFT, [Vector2(0.118, 0.0), Vector2(0.122, 0.01), Vector2(0.122, 0.045), Vector2(0.105, 0.062), Vector2(0.070, 0.066), Vector2(0.068, 0.080), Vector2(0.0, 0.084)], paint, 28)
	s.level = FineSolid.NEAR
	for i in 14:
		var a := TAU * i / 14.0
		s.box(Transform3D(Basis(Vector3.RIGHT, a), Vector3(-0.1455, 0.275 + cos(a) * 0.088, -0.01 + sin(a) * 0.088)), Vector3(0.001, 0.013, 0.0045), "#070707:0.9", 0.0)
	s.box(Vector3(-0.158, 0.330, 0.050), Vector3(0.010, 0.008, 0.026), BLACK, 0.007, 2)
	s.tube([Vector3(-0.158, 0.330, 0.03), Vector3(-0.158, 0.305, 0.012)], 0.0025, PAPER, 5)
	s.level = FineSolid.ALL
	# The tank over it with its cap, the air filter behind and the muffler ahead, in a guard that is scorched.
	s.box(Vector3(0.0, 0.405, 0.005), Vector3(0.105, 0.048, 0.092), BLACK, 0.030, 3)
	s.turned(Vector3(-0.045, 0.450, 0.0), Vector3.UP, [Vector2(0.030, 0.0), Vector2(0.030, 0.020), Vector2(0.026, 0.024), Vector2(0.0, 0.024)], "#26282b:0.4", 14)
	s.box(Vector3(0.050, 0.300, 0.105), Vector3(0.050, 0.058, 0.036), BLACK, 0.014, 2)
	s.turned(Vector3(0.050, 0.300, 0.141), Vector3.BACK, [Vector2(0.014, 0.0), Vector2(0.012, 0.012), Vector2(0.0, 0.012)], "#26282b:0.5", 8)
	s.box(Vector3(0.105, 0.310, -0.165), Vector3(0.036, 0.046, 0.052), "#6b5f52:0.6:0.5", 0.018, 2)
	s.level = FineSolid.NEAR
	for i in 5:
		s.box(Vector3(0.1415, 0.280 + i * 0.015, -0.165), Vector3(0.0008, 0.0035, 0.036), "#0a0a0a:0.9", 0.0)
	s.tube([Vector3(-0.02, 0.36, 0.02), Vector3(-0.01, 0.335, 0.075), Vector3(0.03, 0.27, 0.085)], 0.005, "hose", 6)
	s.box(Vector3(-0.055, 0.225, 0.090), Vector3(0.022, 0.018, 0.010), "red", 0.004)
	s.label(Vector3(0.0, 0.405, -0.0875), Vector2(0.066, 0.020), "red", [["HOLD ON TIGHT", 0.013, 0.0, PAPER]])
	s.level = FineSolid.ALL
	# The belt to the weights, behind its guard.
	RigBodies.hull(s, [Vector2(-0.115, 0.055), Vector2(-0.115, 0.13), Vector2(-0.045, 0.265), Vector2(0.035, 0.265), Vector2(0.045, 0.20), Vector2(0.0, 0.055)], 0.142, 0.176, paint, 0.03, 0.008)
	danger(s, Vector3(0.1765, 0.175, -0.032), FACE_X, Vector2(0.034, 0.026), ["KEEP HANDS", "AWAY"], "WARNING")
	# The hoop it is lifted by, and the bar it is pushed by, on two more rubber feet and with a grip.
	s.tube([Vector3(-0.205, 0.16, -0.20), Vector3(-0.205, 0.50, -0.19), Vector3(-0.17, 0.545, -0.185), Vector3(0.17, 0.545, -0.185), Vector3(0.205, 0.50, -0.19), Vector3(0.205, 0.16, -0.20)], 0.0135, paint, 10)
	s.tube([Vector3(-0.185, 0.505, -0.19), Vector3(-0.150, 0.505, 0.12), Vector3(-0.150, 0.47, 0.17), Vector3(-0.19, 0.22, 0.185)], 0.009, paint, 8)
	s.tube([Vector3(0.185, 0.505, -0.19), Vector3(0.150, 0.505, 0.12), Vector3(0.150, 0.47, 0.17), Vector3(0.19, 0.22, 0.185)], 0.009, paint, 8)
	s.tube([Vector3(-0.200, 0.185, 0.18), Vector3(-0.205, 0.30, 0.27), Vector3(-0.210, 0.60, 0.50), Vector3(-0.210, 0.86, 0.71), Vector3(-0.200, 0.925, 0.765), Vector3(-0.170, 0.94, 0.78), Vector3(0.170, 0.94, 0.78), Vector3(0.200, 0.925, 0.765), Vector3(0.210, 0.86, 0.71), Vector3(0.210, 0.60, 0.50), Vector3(0.205, 0.30, 0.27), Vector3(0.200, 0.185, 0.18)], 0.0145, BLACK, 12)
	s.tube([Vector3(-0.150, 0.94, 0.78), Vector3(0.150, 0.94, 0.78)], 0.0185, "rubber", 14)
	for e: float in [-1.0, 1.0]:
		s.rod(Vector3(e * 0.170, 0.185, 0.18), Vector3(e * 0.224, 0.185, 0.18), 0.024, "rubber", 14)
		s.bolt(Vector3(e * 0.224, 0.185, 0.18), Vector3.RIGHT * e, 0.009)
	s.level = FineSolid.NEAR
	for i in 11:
		s.turned(Vector3(-0.13 + i * 0.026, 0.94, 0.78), Vector3.RIGHT, [Vector2(0.0185, -0.004), Vector2(0.0203, 0.0), Vector2(0.0185, 0.004)], "rubber", 14)
	# The throttle on the bar, and its cable down to the engine.
	s.box(Vector3(0.206, 0.74, 0.612), Vector3(0.012, 0.026, 0.020), BLACK, 0.006)
	s.rod(Vector3(0.196, 0.75, 0.60), Vector3(0.165, 0.775, 0.585), 0.004, "steel", 6)
	s.tube([Vector3(0.165, 0.775, 0.585), Vector3(0.156, 0.782, 0.580)], 0.009, "red", 8)
	s.tube([Vector3(0.204, 0.72, 0.60), Vector3(0.196, 0.52, 0.42), Vector3(0.17, 0.34, 0.25), Vector3(0.08, 0.30, 0.15)], 0.0035, "hose", 6)
	s.afar()
	s.box(Vector3(0, 0.04, -0.03), Vector3(0.25, 0.030, 0.29), "worn", 0.0)
	s.box(Vector3(0, 0.155, -0.02), Vector3(0.215, 0.030, 0.225), paint, 0.0)
	s.box(Vector3(-0.03, 0.29, -0.03), Vector3(0.12, 0.11, 0.13), "#3c3e40:0.55:0.3", 0.0)
	s.box(Vector3(-0.115, 0.275, -0.01), Vector3(0.03, 0.10, 0.10), paint, 0.0)
	s.box(Vector3(0.0, 0.42, 0.005), Vector3(0.105, 0.042, 0.092), BLACK, 0.0)
	s.tube([Vector3(-0.205, 0.16, -0.20), Vector3(-0.205, 0.545, -0.19), Vector3(0.205, 0.545, -0.19), Vector3(0.205, 0.16, -0.20)], 0.0135, paint, 5, false)
	s.tube([Vector3(-0.20, 0.185, 0.18), Vector3(-0.21, 0.60, 0.50), Vector3(-0.19, 0.94, 0.78), Vector3(0.19, 0.94, 0.78), Vector3(0.21, 0.60, 0.50), Vector3(0.20, 0.185, 0.18)], 0.016, BLACK, 5, false)
	s.level = FineSolid.ALL


# ---------------------------------------------------------------- the tack truck

## The tank with its bands, lid and heater, the bar with its nozzles, the pump that feeds it and the wand for the edges.
static func tack(s: FineSolid) -> void:
	const Y := 1.72
	const Z0 := -0.15
	const Z1 := 2.75
	const R := 0.72
	var dome := [Vector2(0.0, -0.185), Vector2(R * 0.30, -0.176), Vector2(R * 0.58, -0.145), Vector2(R * 0.80, -0.090), Vector2(R * 0.94, -0.035), Vector2(R, 0.03)]
	var line := dome.map(func(q: Vector2) -> Vector2: return Vector2(q.x, Z0 + q.y))
	var back := dome.map(func(q: Vector2) -> Vector2: return Vector2(q.x, Z1 - q.y))
	back.reverse()
	s.level = FineSolid.NEAR
	s.turned(Vector3(0, Y, 0), Vector3.BACK, line + back, TANK, 48)
	s.level = FineSolid.FAR
	s.turned(Vector3(0, Y, 0), Vector3.BACK, [line[0], line[2], line[4], line[5], back[0], back[1], back[3], back[5]], TANK, 20)
	s.level = FineSolid.ALL
	# Bands round the jacket, each with its buckle, over saddles on the frame.
	for z: float in [0.08, 0.72, 1.36, 2.0, 2.56]:
		s.level = FineSolid.NEAR
		s.turned(Vector3(0, Y, z), Vector3.BACK, [Vector2(R + 0.001, -0.026), Vector2(R + 0.006, -0.024), Vector2(R + 0.006, 0.024), Vector2(R + 0.001, 0.026)], "steel", 48)
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(e * (R + 0.012), Y - 0.10, z), Vector3(0.012, 0.045, 0.018), "steel", 0.004)
			s.rod(Vector3(e * (R + 0.020), Y - 0.17, z), Vector3(e * (R + 0.020), Y - 0.03, z), 0.006, "worn", 6)
		s.level = FineSolid.ALL
	for z: float in [0.14, 1.34, 2.64]:
		RigBodies.hull(s, [Vector2(z - 0.05, 1.10), Vector2(z - 0.05, 1.26), Vector2(z + 0.05, 1.26), Vector2(z + 0.05, 1.10)], -0.56, 0.56, "frame", 0.01, 0.006)
	# Tar has run down from the lid and baked on.
	s.level = FineSolid.NEAR
	for q: Array in [[1.05, 0.62, 0.030], [1.16, 1.02, 0.018], [1.32, 0.44, 0.024], [1.25, 0.80, 0.012]]:
		var run := []
		for i in 9:
			var a := lerpf(0.10, float(q[1]), i / 8.0)
			run.append(Vector3(sin(a) * (R + 0.003), Y + cos(a) * (R + 0.003), float(q[0]) + 0.012 * sin(i * 1.3)))
		s.tube(run, float(q[2]) * 0.28, TAR, 6)
	s.level = FineSolid.ALL
	# The walkway on top, the lid with its clamps, a vent.
	s.box(Vector3(0, Y + R + 0.035, 1.35), Vector3(0.24, 0.012, 1.02), "#3c3f42:0.7:0.3", 0.004)
	s.turned(Vector3(0, Y + R + 0.02, 1.20), Vector3.UP, [Vector2(0.235, 0.0), Vector2(0.235, 0.10), Vector2(0.255, 0.10), Vector2(0.255, 0.125), Vector2(0.20, 0.145), Vector2(0.0, 0.155)], "worn", 28)
	s.level = FineSolid.NEAR
	for i in 6:
		var a := TAU * i / 6.0
		s.box(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.262, Y + R + 0.125, 1.20 + sin(a) * 0.262)), Vector3(0.022, 0.030, 0.012), "steel", 0.004)
	for i in 16:
		s.box(Vector3(0, Y + R + 0.049, 0.40 + i * 0.125), Vector3(0.23, 0.003, 0.006), "steel", 0.0)
	s.level = FineSolid.ALL
	s.turned(Vector3(0, Y + R, 2.18), Vector3.UP, [Vector2(0.045, 0.0), Vector2(0.045, 0.16), Vector2(0.075, 0.17), Vector2(0.075, 0.20), Vector2(0.0, 0.22)], "worn", 14)
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(e * 0.25, Y + R + 0.03, 0.38), Vector3(e * 0.25, Y + R + 0.20, 0.42), Vector3(e * 0.25, Y + R + 0.20, 2.28), Vector3(e * 0.25, Y + R + 0.03, 2.32)], 0.012, "yellow", 8)
	# Behind: the tube of the heater and its flue, a dial for how warm it is, a glass for how full.
	var tail := Z1 + 0.155
	s.turned(Vector3(-0.30, Y - 0.30, tail - 0.05), Vector3.BACK, [Vector2(0.135, 0.0), Vector2(0.135, 0.09), Vector2(0.115, 0.10), Vector2(0.110, 0.05), Vector2(0.0, 0.05)], "worn", 24)
	s.tube([Vector3(0.30, Y - 0.30, tail - 0.06), Vector3(0.30, Y - 0.30, tail + 0.06), Vector3(0.30, Y - 0.16, tail + 0.11), Vector3(0.30, Y + 0.86, tail + 0.11)], 0.055, "#6a5a4a:0.6:0.5", 14)
	s.turned(Vector3(0.0, Y + 0.10, tail + 0.02), Vector3.BACK, [Vector2(0.075, 0.0), Vector2(0.075, 0.03), Vector2(0.066, 0.034), Vector2(0.064, 0.026), Vector2(0.0, 0.026)], "chrome", 24)
	s.level = FineSolid.NEAR
	s.turned(Vector3(0.0, Y + 0.10, tail + 0.0465), Vector3.BACK, [Vector2(0.063, 0.0), Vector2(0.0, 0.0005)], PAPER, 24, true)
	for i in 11:
		var a := lerpf(-2.2, 2.2, i / 10.0)
		s.box(Transform3D(Basis(Vector3.BACK, -a), Vector3(sin(a) * 0.050, Y + 0.10 + cos(a) * 0.050, tail + 0.0475)), Vector3(0.0012, 0.007, 0.0006), INK if i < 8 else "red", 0.0)
	s.box(Transform3D(Basis(Vector3.BACK, 0.7), Vector3(-0.012, Y + 0.114, tail + 0.0485)), Vector3(0.0016, 0.024, 0.0006), "red", 0.0)
	TrashCloseup.say(s, Vector3(0.0, Y + 0.072, tail + 0.0482), FACE_BACK, INK, "F", 0.014)
	s.rod(Vector3(-0.46, Y - 0.08, tail - 0.04), Vector3(-0.46, Y + 0.40, tail - 0.04), 0.012, "#c9b892:0.1:0:0.2", 8)
	for y: float in [-0.08, 0.40]:
		s.rod(Vector3(-0.46, Y + y, tail - 0.12), Vector3(-0.46, Y + y, tail - 0.02), 0.016, "steel", 8)
	danger(s, Vector3(0.0, Y - 0.10, tail + 0.034), FACE_BACK, Vector2(0.13, 0.075), ["HOT TACK COAT", "160 F OR MORE", "IT BURNS"])
	s.level = FineSolid.ALL
	for e: float in [-1.0, 1.0]:
		var was := s.level
		s.level = FineSolid.NEAR
		TrashCloseup.say(s, Vector3(e * (R + 0.0085), Y + 0.06, 1.36 + e * 0.32), _side(e), INK, "TACK", 0.17, 0.55)
		TrashCloseup.say(s, Vector3(e * (R + 0.0085), Y + 0.06, 1.36 - e * 0.32), _side(e), INK, "COAT", 0.17, 0.55)
		s.level = was
	# The pump under the tail, and hoses from it to both halves of the bar.
	s.box(Vector3(0, 0.80, 3.27), Vector3(0.20, 0.13, 0.12), "black", 0.02, 2)
	s.turned(Vector3(0, 0.80, 3.39), Vector3.BACK, [Vector2(0.095, 0.0), Vector2(0.095, 0.03), Vector2(0.05, 0.045), Vector2(0.05, 0.07), Vector2(0.0, 0.07)], "steel", 20)
	s.level = FineSolid.NEAR
	TrashCloseup.say(s, Vector3(0.0, 0.90, 3.391), FACE_BACK, PAPER, "PUMP", 0.030)
	s.level = FineSolid.ALL
	for e: float in [-1.0, 1.0]:
		s.tube([Vector3(e * 0.20, 0.78, 3.29), Vector3(e * 0.36, 0.76, 3.32), Vector3(e * 0.56, 0.62, 3.38), Vector3(e * 0.62, 0.42, 3.40)], 0.026, "hose", 10)
		# The links that lift the bar.
		s.rod(Vector3(e * 0.40, 0.74, 3.18), Vector3(e * 0.44, 0.40, 3.37), 0.020, "yellow", 10)
		s.rod(Vector3(e * 0.86, 0.74, 3.18), Vector3(e * 0.88, 0.42, 3.36), 0.013, "rod", 10)
	# The bar: a pipe in a tray, in three parts that fold, and a valve and a fan of a nozzle every so often.
	s.rod(Vector3(-1.70, 0.38, 3.40), Vector3(1.70, 0.38, 3.40), 0.036, "steel", 14)
	s.box(Vector3(0, 0.425, 3.40), Vector3(1.70, 0.008, 0.055), "yellow", 0.004)
	s.box(Vector3(0, 0.395, 3.455), Vector3(1.70, 0.034, 0.005), "yellow", 0.003)
	for x: float in [-1.70, -0.92, 0.92, 1.70]:
		s.turned(Vector3(x, 0.38, 3.40), Vector3.RIGHT, [Vector2(0.0, -0.016), Vector2(0.056, -0.016), Vector2(0.056, 0.016), Vector2(0.0, 0.016)], "worn", 16, true)
	for i in 14:
		var x := -1.6 + i * 0.246
		s.box(Vector3(x, 0.325, 3.40), Vector3(0.018, 0.022, 0.018), "#8a6a2e:0.4:0.7", 0.004)
		s.level = FineSolid.NEAR
		s.turned(Vector3(x, 0.305, 3.40), Vector3.DOWN, [Vector2(0.016, 0.0), Vector2(0.016, 0.022), Vector2(0.010, 0.040), Vector2(0.006, 0.050), Vector2(0.0, 0.050)], "#8a6a2e:0.4:0.7", 10)
		s.rod(Vector3(x, 0.328, 3.418), Vector3(x, 0.340, 3.475), 0.005, "red", 6)
		s.box(Vector3(x, 0.300 - 0.075, 3.40), Vector3(0.005, 0.020 * (0.6 + 0.4 * sin(i * 2.7)), 0.005), TAR, 0.003)
		s.level = FineSolid.ALL
	RigBodies.tape(s, -1.68, -0.98, 0.395, 3.4605, 1.0, 6)
	RigBodies.tape(s, 0.98, 1.68, 0.395, 3.4605, 1.0, 6)
	# A coil of hose and the wand for the edges, hung on the left.
	s.level = FineSolid.NEAR
	for i in 5:
		var coil := []
		for k in 29:
			var a := TAU * k / 28.0
			coil.append(Vector3(-0.90 - 0.012 * (i % 2), 1.02 + sin(a) * (0.17 + i * 0.006), 2.74 + cos(a) * (0.17 + i * 0.006) + i * 0.004))
		s.tube(coil, 0.011, "hose", 6, false)
	s.level = FineSolid.ALL
	s.box(Vector3(-0.88, 1.02, 2.74), Vector3(0.015, 0.03, 0.12), "steel", 0.006)
	s.tube([Vector3(-0.99, 1.24, 0.70), Vector3(-0.99, 1.24, 2.30), Vector3(-0.99, 1.20, 2.40)], 0.012, "steel", 8)
	s.tube([Vector3(-0.99, 1.24, 0.72), Vector3(-0.99, 1.24, 1.02)], 0.019, "rubber", 10)
	for z: float in [0.95, 2.10]:
		s.rod(Vector3(-0.62, 1.18, z), Vector3(-1.0, 1.225, z), 0.012, "frame", 8)


# ---------------------------------------------------------------- what is stuck, bolted and hung on the others

static func dress(s: FineSolid, kind: String) -> void:
	s.level = FineSolid.NEAR
	match kind:
		"mill":
			for e: float in [-1.0, 1.0]:
				TrashCloseup.say(s, Vector3(e * 1.1515, 1.19, -1.75), _side(e), PAPER, "COLD MILL", 0.17, 1.5)
				danger(s, Vector3(e * 1.6825, 0.46, 0.30), _side(e), Vector2(0.16, 0.10), ["CUTTER DRUM", "STAY WELL BACK", "WHILE IT TURNS"])
				danger(s, Vector3(e * 1.1415, 2.10, -0.80), _side(e), Vector2(0.085, 0.045), ["CRUSHES FEET"], "WARNING")
				for z: float in [-0.60, 0.05, 0.60, 1.14]:
					s.bolt(Vector3(e * 1.681, 0.55, z), Vector3.RIGHT * e, 0.013)
				_lifting(s, Vector3(e * 0.96, 2.10, -1.60))
			danger(s, Vector3(0.0, 2.10, 3.452), FACE_BACK, Vector2(0.15, 0.075), ["STAY BACK", "IT STOPS AND TURNS"], "WARNING")
		"heap":
			# Stones and clods on top of it, in the shape that RigBodies gives the heap.
			for i in 90:
				var x := -1.16 + 2.32 * fmod(i * 0.618, 1.0)
				var z := -0.80 + 1.60 * fmod(i * 0.414, 1.0)
				var u := x / 1.34
				var v := z / 0.90
				var y := 0.34 * (1.0 - u * u) * (1.0 - 0.55 * v * v) + 0.20 * u * u
				var r := 0.018 + 0.026 * fmod(i * 0.271, 1.0)
				s.box(Transform3D(Basis.from_euler(Vector3(i * 1.7, i * 2.3, i * 0.9)), Vector3(x, y, z)), Vector3(r, r * 0.7, r * 0.85), "#191817:0.85" if i % 4 else "#24211e:0.8", r * 0.3)
		"broom":
			TrashCloseup.say(s, Vector3(0.0, 0.88, -0.790), Basis(Vector3.RIGHT, 0.0), INK, "SWEEPER", 0.10, 0.9)
			for e: float in [-1.0, 1.0]:
				danger(s, Vector3(e * 1.7565, 0.68, -2.24), _side(e), Vector2(0.10, 0.045), ["THE BRUSH THROWS STONES"], "WARNING")
				for z: float in [-2.55, -1.90]:
					s.bolt(Vector3(e * 1.756, 0.46, z), Vector3.RIGHT * e, 0.011)
			for i in 9:
				# Bolts along the seam of the hood.
				s.bolt(Vector3(-1.60 + i * 0.40, 0.42 + sin(2.45) * 0.476, -2.2 + cos(2.45) * 0.476), Vector3(0, sin(2.45), cos(2.45)), 0.010)
		"roller":
			for e: float in [-1.0, 1.0]:
				TrashCloseup.say(s, Vector3(e * 0.8025, 1.165, 0.12), _side(e), INK, "10 TONS", 0.060, 0.5)
				for q: float in [-1.0, 1.0]:
					danger(s, Vector3(e * 0.9665, 1.15, q * 1.62), _side(e), Vector2(0.085, 0.055), ["CRUSHES", "STAY CLEAR"])
					_lifting(s, Vector3(e * 0.80, 1.505, q * 1.12))
				danger(s, Vector3(e * 0.6665, 0.98, -0.62), _side(e), Vector2(0.055, 0.075), ["NOBODY HERE", "WHILE IT", "BENDS"], "WARNING")
			for q: float in [-1.0, 1.0]:
				TrashCloseup.say(s, Vector3(-0.42, 1.562, q * 1.45), Basis(Vector3.RIGHT, PI / 2.0), PAPER, "WATER", 0.024)
				# The hose that feeds the bar over the drum.
				s.tube([Vector3(0.90, 1.12, q * 2.18), Vector3(0.93, 1.16, q * 2.10), Vector3(0.93, 1.27, q * 2.02)], 0.012, "hose", 8)
		"paver":
			for e: float in [-1.0, 1.0]:
				TrashCloseup.say(s, Vector3(e * 1.3315, 0.845, 0.62), _side(e), INK, "PAVER", 0.10, 0.7)
				danger(s, Vector3(e * 1.1615, 1.56, 0.17), _side(e), Vector2(0.085, 0.055), ["HOT INSIDE", "LET IT COOL"], "WARNING")
				danger(s, Vector3(e * 1.7115, 0.23, 2.46), _side(e), Vector2(0.15, 0.085), ["AUGERS TURN", "KEEP FEET OUT"])
				for z: float in [1.98, 2.96]:
					for y: float in [0.08, 0.38]:
						s.bolt(Vector3(e * 1.711, y, z), Vector3.RIGHT * e, 0.011)
				# Rubber that keeps the mix off the hinge, and what it leaves on the steel.
				s.tube([Vector3(e * 1.02, 0.66, -2.96), Vector3(e * 1.02, 0.66, -1.16)], 0.030, "rubber", 10)
				# Hoses to the cylinders of the screed.
				for d: float in [0.0, 0.05]:
					s.tube([Vector3(e * (1.04 + d), 1.40, 1.84), Vector3(e * (1.06 + d), 1.24, 1.98), Vector3(e * (1.10 + d), 1.14, 2.05), Vector3(e * 1.09, 1.12, 2.10)], 0.011, "hose", 8)
			TrashCloseup.say(s, Vector3(0.32, 1.20, 1.79), FACE_BACK, INK, "KEEP OFF THE MAT", 0.060, 0.9)
			danger(s, Vector3(0.62, 1.50, 1.788), FACE_BACK, Vector2(0.15, 0.075), ["THE SCREED IS HOT", "300 F"])
			for i in 9:
				s.bolt(Vector3(-1.52 + i * 0.38, 0.452, 2.52), Vector3.UP, 0.011)
			_propane(s, Vector3(-0.60, 0.44, 2.72))
	s.level = FineSolid.ALL


## An eye that the machine is lifted and tied down by.
static func _lifting(s: FineSolid, p: Vector3) -> void:
	var eye := []
	for i in 13:
		var a := PI * i / 12.0
		eye.append(p + Vector3(0, sin(a) * 0.05, cos(a) * 0.04))
	s.tube(eye, 0.012, "steel", 8)
	s.box(p, Vector3(0.024, 0.008, 0.060), "steel", 0.004)


## The bottle for the burners under the screed: a foot, a collar round the valve, a strap and a hose.
static func _propane(s: FineSolid, p: Vector3) -> void:
	const WHITE := "#c9c9c2:0.42:0:1.0"
	s.turned(p, Vector3.UP, [Vector2(0.105, 0.0), Vector2(0.110, 0.02), Vector2(0.105, 0.05)], WHITE, 24)
	s.turned(p + Vector3(0, 0.03, 0), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.10, 0.004), Vector2(0.132, 0.04), Vector2(0.138, 0.07), Vector2(0.138, 0.30), Vector2(0.130, 0.335), Vector2(0.095, 0.375), Vector2(0.035, 0.392), Vector2(0.0, 0.392)], WHITE, 28)
	s.turned(p + Vector3(0, 0.215, 0), Vector3.UP, [Vector2(0.1382, -0.012), Vector2(0.1400, -0.010), Vector2(0.1400, 0.010), Vector2(0.1382, 0.012)], "worn", 28)
	# The collar, open toward whoever turns the valve.
	var arc := []
	for i in 21:
		arc.append(PI * 0.5 + 0.75 + (TAU - 1.5) * i / 20.0)
	for y: float in [0.39, 0.485]:
		s.tube(arc.map(func(a: float) -> Vector3: return p + Vector3(cos(a) * 0.092, y, sin(a) * 0.092)), 0.007, WHITE, 6)
	for i in range(0, 21, 5):
		s.box(Transform3D(Basis(Vector3.UP, -float(arc[i])), p + Vector3(cos(arc[i]) * 0.092, 0.437, sin(arc[i]) * 0.092)), Vector3(0.003, 0.048, 0.018), WHITE, 0.002)
	s.rod(p + Vector3(0, 0.42, 0), p + Vector3(0, 0.465, 0), 0.016, "#a8843a:0.35:0.8", 10)
	s.turned(p + Vector3(0, 0.468, 0), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.028, 0.0), Vector2(0.030, 0.008), Vector2(0.026, 0.016), Vector2(0.0, 0.016)], "red", 12)
	s.tube([p + Vector3(0, 0.44, 0.012), p + Vector3(0.0, 0.445, 0.075), p + Vector3(0.09, 0.40, 0.13), p + Vector3(0.20, 0.12, 0.09), p + Vector3(0.27, 0.018, 0.02)], 0.0075, "#8a1a14:0.6", 7)
	TrashCloseup.say(s, p + Vector3(0, 0.285, 0.1392), FACE_BACK, "#b3170f:0.5", "PROPANE", 0.030, 0.15)
