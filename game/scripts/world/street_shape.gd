class_name StreetShape
## Small things that the map puts along every street, as they look close up: parking meters and pay stations, and the iron in
## the road over a sewer. The map says where they stand. Each has its simpler version in the same mesh.

const KINDS: Array[String] = ["park_meter", "park_station", "manhole", "basin"]

const CASE := "#4b5155:0.48:0.25:0.9"
const DARK := "#17191b:0.5:0.0:0.5"
const STEEL := "#9a9ea0:0.38:0.75:0.7"
const INK := "#111111:0.6:0.0:0.3"
const PAPER := "#dcdcd4:0.45:0.0:0.6"
const IRON := "#383532:0.62:0.35:1.0"
const POLISHED := "#5b5751:0.42:0.55:0.8"      # where tires keep it bright

static var _made := {}


static func of(kind: String, far := false) -> ArrayMesh:
	if not _made.has([kind, far]):
		var s := FineSolid.new()
		Callable(StreetShape, "_" + kind).call(s)
		_made[[kind, false]] = s.whole()
		_made[[kind, true]] = s.plain()
	return _made[[kind, far]]


## A meter for one stall: a pipe in the sidewalk and a cast head on it, its face to the street.
static func _park_meter(s: FineSolid) -> void:
	s.level = FineSolid.FAR
	s.tube([Vector3(0, -0.1, 0), Vector3(0, 1.07, 0)], 0.030, STEEL, 5, false)
	s.span(Vector3(-0.082, 1.07, -0.056), Vector3(0.082, 1.42, 0.056), CASE, 0.0)
	s.level = FineSolid.NEAR
	s.turned(Vector3(0, -0.02, 0), Vector3.UP, [Vector2(0.055, 0.0), Vector2(0.055, 0.026), Vector2(0.036, 0.034), Vector2(0.030, 0.036), Vector2(0.030, 1.07)], "#8b9092:0.5:0.5:1.0", 14)
	s.turned(Vector3(0, 1.045, 0), Vector3.UP, [Vector2(0.030, 0.0), Vector2(0.040, 0.002), Vector2(0.040, 0.026), Vector2(0.052, 0.040)], CASE, 16)
	# The vault for the coins below, with its lock, and the works above it under a round top.
	s.box(Vector3(0, 1.140, 0), Vector3(0.074, 0.060, 0.056), CASE, 0.018)
	s.box(Vector3(0, 1.305, 0), Vector3(0.084, 0.118, 0.060), CASE, 0.044)
	s.box(Vector3(0, 1.192, 0), Vector3(0.079, 0.006, 0.058), DARK, 0.004)
	s.turned(Vector3(0, 1.140, -0.054), Vector3.FORWARD, [Vector2(0.019, 0.0), Vector2(0.019, 0.005), Vector2(0.015, 0.007), Vector2(0.0, 0.007)], STEEL, 16)
	s.box(Vector3(0, 1.140, -0.0615), Vector3(0.0018, 0.006, 0.0006), DARK, 0.0)
	# The face: a screen, the slots, two keys and what it costs.
	s.box(Vector3(0, 1.318, -0.0595), Vector3(0.060, 0.082, 0.004), DARK, 0.012)
	s.box(Vector3(0, 1.362, -0.0640), Vector3(0.044, 0.022, 0.0008), "#8d9c84:0.15:0.0:0.1", 0.0)
	s.text(INK, "PAY HERE", 0.0135, Vector3(0, 1.362, -0.0652), 0.078)
	s.box(Vector3(0.018, 1.322, -0.0645), Vector3(0.026, 0.0042, 0.003), STEEL, 0.001)
	s.box(Vector3(0.018, 1.322, -0.0678), Vector3(0.021, 0.0011, 0.0003), INK, 0.0)
	s.box(Vector3(-0.036, 1.322, -0.0645), Vector3(0.010, 0.015, 0.003), STEEL, 0.001)
	s.box(Vector3(-0.036, 1.322, -0.0678), Vector3(0.0012, 0.011, 0.0003), INK, 0.0)
	for q: Array in [[0.032, "#1f8a3e:0.45:0.0:0.3", "OK"], [0.010, "#b8140e:0.45:0.0:0.3", "X"]]:
		s.turned(Vector3(q[0], 1.298, -0.0635), Vector3.FORWARD, [Vector2(0.0085, 0.0), Vector2(0.0085, 0.002), Vector2(0.0, 0.0035)], q[1], 12)
	s.label(Vector3(0, 1.262, -0.0640), Vector2(0.050, 0.0165), PAPER, [["COINS OR CARD", 0.0085, 0.0065, "#0f5a2d:0.5:0.0:0.2"], ["READ THE SIGN FOR THE HOURS", 0.0058, -0.0065, INK]])
	# A cell for the sun on top, and a mark on the back so that it can be told from there too.
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.20), Vector3(0, 1.4215, -0.004)), Vector3(0.050, 0.003, 0.034), "#10182a:0.12:0.1:0.3", 0.001)
	s.level = FineSolid.ALL
	s.label(Vector3(0, 1.36, -0.0647), Vector2(0.001, 0.001), DARK, [])
	s.at = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	s.level = FineSolid.NEAR
	s.box(Vector3(0, 1.318, -0.0595), Vector3(0.046, 0.060, 0.003), "#17407e:0.45:0.0:0.6", 0.010)
	s.text(PAPER, "P", 0.070, Vector3(0, 1.318, -0.0630))
	s.at = Transform3D.IDENTITY
	s.level = FineSolid.ALL


## A pay station for a row of stalls.
static func _park_station(s: FineSolid) -> void:
	const BODY := "#26384a:0.42:0.1:0.9"
	s.box(Vector3(0, 0.03, 0), Vector3(0.20, 0.03, 0.16), "concrete", 0.0)
	s.level = FineSolid.FAR
	s.span(Vector3(-0.16, 0.06, -0.12), Vector3(0.16, 1.47, 0.12), BODY, 0.0)
	s.label(Vector3(0, 1.25, -0.1205), Vector2(0.11, 0.09), "#0c1013:0.2:0.0:0.2", [])
	s.level = FineSolid.NEAR
	s.box(Vector3(0, 0.085, 0), Vector3(0.166, 0.026, 0.126), DARK, 0.006)
	s.box(Vector3(0, 0.76, 0), Vector3(0.160, 0.690, 0.120), BODY, 0.020)
	s.rusty(Vector3(-0.142, 0.112, -0.1206), Vector3(0.142, 0.112, -0.1206), 0.06, Vector3.FORWARD, BODY)
	# A small roof over the face, with the cell for the sun on it.
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0, 1.468, -0.014)), Vector3(0.180, 0.016, 0.152), DARK, 0.012)
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(0, 1.484, -0.014)), Vector3(0.150, 0.003, 0.118), "#10182a:0.12:0.1:0.3", 0.001)
	# The face in its brushed frame, the screen, the keys, the slots.
	s.box(Vector3(0, 1.110, -0.1205), Vector3(0.136, 0.312, 0.004), "#a9adac:0.45:0.5:0.6", 0.004)
	s.box(Vector3(0, 1.330, -0.1255), Vector3(0.112, 0.072, 0.003), DARK, 0.004)
	s.box(Vector3(0, 1.330, -0.1287), Vector3(0.100, 0.060, 0.0004), "#1b3a4d:0.12:0.0:0.1", 0.0)
	s.text("#d7e6ea:0.4:0.0:0.0", "PAY BY PLATE", 0.017, Vector3(0, 1.362, -0.1296), 0.18)
	s.text("#d7e6ea:0.4:0.0:0.0", "COINS OR CARD", 0.012, Vector3(0, 1.332, -0.1296), 0.18)
	s.text("#8fd49a:0.4:0.0:0.0", "PRESS ANY KEY TO START", 0.009, Vector3(0, 1.302, -0.1296), 0.18)
	for i in 30:
		var p := Vector3(0.098 - (i % 10) * 0.0218, 1.232 - (i / 10) * 0.024, -0.1255)
		s.box(p, Vector3(0.0092, 0.0095, 0.0030), "#c9ccca:0.45:0.0:0.5", 0.002)
		s.text(INK, "1234567890QWERTYUIOPASDFGHJKL"[i] if i < 29 else "Z", 0.0085, p + Vector3(0, 0, -0.0034))
	for q: Array in [[0.080, "#1f8a3e:0.4:0.0:0.3", "OK"], [0.030, "#c79a12:0.4:0.0:0.3", "BACK"], [-0.020, "#b8140e:0.4:0.0:0.3", "STOP"]]:
		s.box(Vector3(q[0], 1.142, -0.1260), Vector3(0.020, 0.012, 0.004), q[1], 0.003)
		s.text(PAPER, q[2], 0.0085, Vector3(q[0], 1.142, -0.1304), 0.034)
	s.box(Vector3(-0.088, 1.142, -0.1265), Vector3(0.020, 0.020, 0.005), STEEL, 0.002)
	s.box(Vector3(-0.088, 1.142, -0.1318), Vector3(0.0018, 0.014, 0.0004), INK, 0.0)
	s.box(Vector3(0.045, 1.070, -0.1275), Vector3(0.056, 0.020, 0.007), DARK, 0.004)
	s.box(Vector3(0.045, 1.070, -0.1348), Vector3(0.044, 0.0018, 0.0004), "#3fbf5a:0.3:0.0:0.0", 0.0)
	s.text(INK, "CARD", 0.010, Vector3(0.045, 1.040, -0.1250))
	s.text(INK, "COINS", 0.010, Vector3(-0.088, 1.108, -0.1250))
	s.label(Vector3(0, 0.955, -0.1250), Vector2(0.112, 0.056), PAPER, [["PARK, THEN PAY HERE", 0.0125, 0.034, "#17407e:0.5:0.0:0.2"], ["1  TYPE YOUR PLATE", 0.0095, 0.010, INK], ["2  CHOOSE HOW LONG", 0.0095, -0.010, INK], ["3  PAY, TAKE THE RECEIPT", 0.0095, -0.030, INK]])
	# The tray that the receipt drops into, and the locked door for whoever collects the coins.
	s.box(Vector3(0, 0.845, -0.1250), Vector3(0.075, 0.032, 0.004), DARK, 0.003)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 0.848, -0.1310)), Vector3(0.066, 0.024, 0.002), "#5b6468:0.12:0.1:0.4", 0.001)
	s.box(Vector3(0, 0.46, -0.1200), Vector3(0.126, 0.285, 0.0035), BODY, 0.003)
	for y: float in [0.62, 0.30]:
		s.turned(Vector3(-0.100, y, -0.1230), Vector3.FORWARD, [Vector2(0.013, 0.0), Vector2(0.013, 0.004), Vector2(0.0, 0.0045)], STEEL, 14)
	s.level = FineSolid.ALL
	for e: float in [0.0, PI / 2.0, -PI / 2.0]:
		s.at = Transform3D(Basis(Vector3.UP, e), Vector3.ZERO)
		var z := -0.1240 if e == 0.0 else -0.1606
		s.label(Vector3(0, 0.56 if e == 0.0 else 1.24, z), Vector2(0.070, 0.070), "#17407e:0.42:0.0:0.6", [["P", 0.095, 0.0, PAPER]])
	s.at = Transform3D.IDENTITY


## The lid over a sewer: a frame in the road, and a cast lid with a pattern that tires can hold on to.
static func _manhole(s: FineSolid) -> void:
	s.level = FineSolid.FAR
	s.turned(Vector3(0, 0.0, 0), Vector3.UP, [Vector2(0.47, -0.03), Vector2(0.47, 0.012), Vector2(0.0, 0.018)], IRON, 12)
	s.level = FineSolid.NEAR
	# The road was patched around it with something darker.
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.47, -0.03), Vector2(0.47, 0.010), Vector2(0.405, 0.013)], "#1b1a19:0.95:0.0:0.6", 26)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.405, 0.013), Vector2(0.402, 0.017), Vector2(0.356, 0.017), Vector2(0.352, 0.004), Vector2(0.343, 0.004)], POLISHED, 28)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.343, 0.004), Vector2(0.340, 0.0155), Vector2(0.300, 0.0165), Vector2(0.297, 0.0125), Vector2(0.0, 0.0125)], IRON, 28)
	for r: float in [0.235, 0.150]:
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(r, 0.0125), Vector2(r - 0.002, 0.0168), Vector2(r - 0.014, 0.0168), Vector2(r - 0.016, 0.0125)], POLISHED, 24)
	for i in 40:
		var out := 0.267 if i < 20 else (0.193 if i < 34 else 0.095)
		var many := 20 if i < 20 else (14 if i < 34 else 6)
		var a := TAU * (i if i < 20 else (i - 20 if i < 34 else i - 34)) / many
		s.box(Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * out, 0.0148, cos(a) * out)), Vector3(0.016, 0.0020, 0.013), POLISHED, 0.0)
	for e: float in [-1.0, 1.0]:
		s.box(Vector3(e * 0.312, 0.0162, 0), Vector3(0.018, 0.0006, 0.011), "#060606:0.95", 0.0)
	s.level = FineSolid.ALL


## A storm drain at the curb: a heavy frame, bars across the way of the wheels, and the dark under them.
static func _basin(s: FineSolid) -> void:
	s.level = FineSolid.FAR
	s.span(Vector3(-0.55, -0.04, -0.32), Vector3(0.55, 0.016, 0.32), IRON, 0.0)
	s.level = FineSolid.NEAR
	for q: Array in [[Vector3(0, -0.012, 0.293), Vector3(0.55, 0.030, 0.027)], [Vector3(0, -0.012, -0.293), Vector3(0.55, 0.030, 0.027)], [Vector3(0.522, -0.012, 0), Vector3(0.028, 0.030, 0.267)], [Vector3(-0.522, -0.012, 0), Vector3(0.028, 0.030, 0.267)]]:
		s.box(q[0], q[1], POLISHED, 0.004)
	s.use("#060606:0.95:0.0:0.2")
	s.quad(Vector3(0.495, 0.006, 0.267), Vector3(-0.495, 0.006, 0.267), Vector3(-0.495, 0.006, -0.267), Vector3(0.495, 0.006, -0.267), Vector3.UP)
	for i in 14:
		s.box(Vector3(-0.455 + i * 0.070, 0.0125, 0), Vector3(0.0135, 0.0085, 0.267), POLISHED, 0.0)
	for z: float in [-0.10, 0.10]:
		s.box(Vector3(0, 0.0105, z), Vector3(0.495, 0.0055, 0.013), IRON, 0.0)
	s.level = FineSolid.ALL
