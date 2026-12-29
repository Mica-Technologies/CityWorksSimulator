class_name BagCloseup
## What a medic carries to somebody and puts down beside them. As large as the plain ones were, front to -Z.

const BLUE := "#1a4680:0.86:0.0:0.5"
const RED := "#8f2416:0.86:0.0:0.5"
const WEB := "#17181a:0.90:0.0:0.4"
const TAPE := "#c9cdca:0.35:0.2:0.4"
const PAPER := GearCloseup.PAPER
const INK := GearCloseup.INK
const STEEL := GearCloseup.STEEL


static func of(what: String) -> ArrayMesh:
	return GearCloseup._of("bag " + what, Callable(BagCloseup, "_" + what))


## A bag of heavy cloth: soft edges, piping, a zipper round the top, two straps to carry it by and a pocket at each end.
static func _soft(s: FineSolid, half: Vector3, cloth: String) -> void:
	s.box(Vector3(0, half.y, 0), half, cloth, 0.050, 3, func(p: Vector3) -> Vector3:
		var sag := 1.0 - 0.05 * sin(clampf(p.y / (half.y * 2.0), 0.0, 1.0) * PI) * -1.0
		return Vector3(p.x, p.y - 0.010 * cos(p.x / half.x * PI * 0.5) * float(p.y > half.y), p.z * sag))
	s.level = FineSolid.NEAR
	var y := half.y * 1.66
	var ring := []
	for q: Vector2 in FineSolid.rounded(half.x + 0.002, -half.z - 0.003, half.z + 0.003, 0.050):
		ring.append(Vector3(q.x, y, q.y))
	ring.append(ring[0])
	s.tube(ring, 0.0050, WEB, 5, false)
	s.box(Vector3(half.x * 0.55, y - 0.018, -half.z - 0.010), Vector3(0.005, 0.016, 0.0025), STEEL, 0.001)
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * (half.x + 0.012), half.y * 0.85, 0), Vector3(0.018, half.y * 0.55, half.z * 0.70), cloth, 0.016)
		# The strap goes under the bag, up both sides and over as a handle.
		var x := e * half.x * 0.48
		for z: float in [-1.0, 1.0]:
			s.box(Vector3(x, half.y * 0.98, z * (half.z + 0.005)), Vector3(0.019, half.y * 0.95, 0.0025), WEB, 0.001)
	for z: float in [-1.0, 1.0]:
		var line := []
		for k in 11:
			var a := PI * k / 10.0
			line.append(Vector3(cos(a) * half.x * 0.48, half.y * 1.9 + sin(a) * 0.055, z * (half.z + 0.004 - sin(a) * 0.045)))
		s.tube(line, 0.0085, WEB, 6)
	s.box(Vector3(0, half.y * 0.56, -half.z - 0.006), Vector3(half.x * 0.93, 0.017, 0.0015), TAPE, 0.0)
	s.level = FineSolid.ALL


## The star of life, with six arms.
static func _star(s: FineSolid, p: Vector3, r: float) -> void:
	s.level = FineSolid.NEAR
	for k in 3:
		s.box(Transform3D(Basis(Vector3.BACK, k * PI / 3.0), p), Vector3(r * 0.30, r, 0.0008), "#e8eaea:0.45:0.0:0.2", 0.0)
		s.box(Transform3D(Basis(Vector3.BACK, k * PI / 3.0), p + Vector3(0, 0, -0.0006)), Vector3(r * 0.22, r * 0.92, 0.0008), "#164a9c:0.45:0.0:0.2", 0.0)
	s.box(p + Vector3(0, 0, -0.0018), Vector3(r * 0.035, r * 0.62, 0.0004), "#e8eaea:0.45:0.0:0.2", 0.0)
	s.level = FineSolid.ALL


static func _airway(s: FineSolid) -> void:
	_soft(s, Vector3(0.30, 0.14, 0.15), BLUE)
	s.box(Vector3(0, 0.105, -0.158), Vector3(0.125, 0.075, 0.012), BLUE, 0.012)
	s.text(PAPER, "AIRWAY", 0.030, Vector3(0.0, 0.207, -0.1600), 0.22)
	_star(s, Vector3(0, 0.125, -0.1712), 0.036)
	# The bottle of oxygen under two straps on top, with its regulator, dial and hose.
	var y := 0.335
	s.turned(Vector3(-0.265, y, 0), Vector3.RIGHT, [Vector2(0.0, 0.0), Vector2(0.045, 0.004), Vector2(0.057, 0.022), Vector2(0.057, 0.40), Vector2(0.046, 0.435), Vector2(0.022, 0.452), Vector2(0.018, 0.47)], "#2e7a45:0.35:0.2:0.6", 20)
	s.turned(Vector3(0.10, y, 0), Vector3.RIGHT, [Vector2(0.0575, 0.0), Vector2(0.0575, 0.035)], "#d9dcd8:0.35:0.3:0.4", 20)
	s.level = FineSolid.NEAR
	s.text(PAPER, "OXYGEN", 0.024, Vector3(-0.07, y, -0.0580), 0.20)
	for x: float in [-0.16, 0.03]:
		s.turned(Vector3(x, y, 0), Vector3.RIGHT, [Vector2(0.0595, 0.0), Vector2(0.0605, 0.001), Vector2(0.0605, 0.029), Vector2(0.0595, 0.030)], WEB, 18)
	s.level = FineSolid.ALL
	s.box(Vector3(0.232, y, 0), Vector3(0.030, 0.022, 0.022), STEEL, 0.005)
	s.turned(Vector3(0.262, y, 0), Vector3.RIGHT, [Vector2(0.020, 0.0), Vector2(0.020, 0.020), Vector2(0.0, 0.022)], "#2e7a45:0.4:0.0:0.4", 12)
	GearCloseup.face(s, Vector3(0.232, y, -0.024), 0.024, ["0", "1", "2"], "PSI", 1.4, 2.0)
	s.tube([Vector3(0.232, y - 0.020, 0.01), Vector3(0.24, y - 0.055, 0.05), Vector3(0.15, 0.290, 0.09), Vector3(-0.10, 0.286, 0.10), Vector3(-0.22, 0.288, 0.05)], 0.0055, "#9fc7b0:0.2:0.0:0.1", 7)


## The heart monitor: a screen that the game puts in front of it, buttons under it, the leads in a pouch at its side.
static func _monitor(s: FineSolid) -> void:
	const CASE := "#8b9290:0.62:0.0:0.6"
	s.box(Vector3(0, 0.155, 0), Vector3(0.185, 0.150, 0.100), CASE, 0.022)
	for x: float in [-1.0, 1.0]:
		for y: float in [0.022, 0.288]:
			s.box(Vector3(x * 0.168, y, 0), Vector3(0.024, 0.024, 0.112), "#2b2e31:0.75:0.0:0.5", 0.012)
	s.box(Vector3(0, 0.19, -0.108), Vector3(0.170, 0.102, 0.010), "#15171a:0.5:0.0:0.3", 0.006)
	s.tube([Vector3(-0.125, 0.300, 0), Vector3(-0.115, 0.340, 0), Vector3(-0.09, 0.352, 0), Vector3(0.09, 0.352, 0), Vector3(0.115, 0.340, 0), Vector3(0.125, 0.300, 0)], 0.0125, "#2b2e31:0.75:0.0:0.5", 9)
	s.level = FineSolid.NEAR
	for q: Array in [[0.125, "#1f8a3e:0.4:0.0:0.2", "ON"], [0.075, "#c79a12:0.4:0.0:0.2", "CHARGE"], [0.025, "#b8140e:0.4:0.0:0.2", "SHOCK"]]:
		s.box(Vector3(q[0], 0.060, -0.103), Vector3(0.017, 0.011, 0.005), q[1], 0.003)
		s.text(INK, q[2], 0.0070, Vector3(q[0], 0.041, -0.1006), 0.045)
	s.turned(Vector3(-0.045, 0.055, -0.100), Vector3.FORWARD, [Vector2(0.019, 0.0), Vector2(0.018, 0.012), Vector2(0.0, 0.013)], "#2b2e31:0.6:0.0:0.3", 18)
	s.box(Vector3(-0.045, 0.067, -0.1135), Vector3(0.0014, 0.007, 0.0006), PAPER, 0.0)
	s.box(Vector3(-0.120, 0.055, -0.102), Vector3(0.036, 0.018, 0.004), "#2b2e31:0.6:0.0:0.3", 0.003)
	s.box(Vector3(-0.120, 0.040, -0.112), Vector3(0.027, 0.0006, 0.010), "#efc9c4:0.8:0.0:0.1", 0.0)
	s.level = FineSolid.ALL
	# The pouch, and the four leads coiled on it in their colors.
	s.box(Vector3(-0.208, 0.140, 0.0), Vector3(0.026, 0.110, 0.080), WEB, 0.018)
	s.level = FineSolid.NEAR
	for i in 4:
		var ring := []
		for k in 17:
			var a := TAU * k / 16.0
			ring.append(Vector3(-0.238 - i * 0.004, 0.150 + cos(a) * (0.062 - i * 0.004), sin(a) * (0.050 - i * 0.003)))
		ring.append(Vector3(-0.246, 0.075 - i * 0.008, -0.05 + i * 0.03))
		s.tube(ring, 0.0026, ["#d7d7d2:0.5", "#151515:0.5", "#a81410:0.5", "#1d6e38:0.5"][i], 5)
	s.level = FineSolid.ALL


## The drug box: hard orange plastic, two latches, a seal with a number on it.
static func _drugs(s: FineSolid) -> void:
	const HARD := "#b04a12:0.55:0.0:0.7"
	s.box(Vector3(0, 0.074, 0), Vector3(0.212, 0.074, 0.122), HARD, 0.014)
	s.box(Vector3(0, 0.198, 0), Vector3(0.212, 0.040, 0.122), HARD, 0.016)
	s.box(Vector3(0, 0.153, 0), Vector3(0.222, 0.0085, 0.132), HARD, 0.004)
	s.box(Vector3(0, 0.1535, 0), Vector3(0.2225, 0.0012, 0.1325), "#1a1a1a:0.8", 0.0)
	s.tube([Vector3(-0.085, 0.236, 0), Vector3(-0.080, 0.266, 0), Vector3(-0.060, 0.275, 0), Vector3(0.060, 0.275, 0), Vector3(0.080, 0.266, 0), Vector3(0.085, 0.236, 0)], 0.0105, WEB, 9)
	s.level = FineSolid.NEAR
	for i in 6:
		for e: float in [-1.0, 1.0]:
			s.box(Vector3(-0.17 + i * 0.068, 0.070, e * 0.1225), Vector3(0.0045, 0.052, 0.0035), HARD, 0.002)
	for x: float in [-0.135, 0.135]:
		s.box(Vector3(x, 0.158, -0.136), Vector3(0.024, 0.032, 0.005), WEB, 0.004)
		s.box(Vector3(x, 0.134, -0.142), Vector3(0.018, 0.005, 0.004), WEB, 0.002)
	s.label(Vector3(0, 0.200, -0.1226), Vector2(0.082, 0.021), PAPER, [["DRUG BOX 7", 0.021, 0.0, "#a81410:0.5:0.0:0.2"]])
	s.tube([Vector3(0.012, 0.166, -0.133), Vector3(0.014, 0.153, -0.139), Vector3(0.010, 0.138, -0.134)], 0.0018, "#1f8a3e:0.5", 5)
	s.box(Vector3(0.010, 0.120, -0.136), Vector3(0.010, 0.016, 0.0015), "#1f8a3e:0.5:0.0:0.2", 0.001)
	s.text(PAPER, "4471", 0.0055, Vector3(0.010, 0.120, -0.1382))
	s.level = FineSolid.ALL


## Splints: a red bag, and boards of foam that stick out of the straps on top.
static func _splints(s: FineSolid) -> void:
	_soft(s, Vector3(0.34, 0.12, 0.13), RED)
	s.text(PAPER, "SPLINTS", 0.034, Vector3(0, 0.140, -0.1395), 0.26)
	for i in 3:
		var z := -0.060 + i * 0.050
		s.box(Vector3(0, 0.262 + i * 0.022, z), Vector3(0.42 - i * 0.03, 0.0085, 0.042), ["#96700c:0.92:0.0:0.6", "#96700c:0.92:0.0:0.6", "#3b62a0:0.85:0.0:0.5"][i], 0.007)
	s.level = FineSolid.NEAR
	for x: float in [-0.22, 0.22]:
		s.tube([Vector3(x, 0.235, -0.125), Vector3(x, 0.275, -0.112), Vector3(x, 0.322, -0.012), Vector3(x, 0.330, 0.050), Vector3(x, 0.312, 0.094), Vector3(x, 0.235, 0.125)], 0.006, WEB, 6)
	s.level = FineSolid.ALL
