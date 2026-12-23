class_name Gear
extends Remodel
## The larger fire protection gear, made here like the devices in Remodel: panels, extinguishers and
## their cabinets, the sprinkler riser and its valves, signs. The same frame: metres, the wall side at
## z = 0, facing -Z, +x on the viewer's left. What stands on the floor is built y up from 0.

const RED_PAINT := Color(0.60, 0.045, 0.04)
const STEEL := Color(0.72, 0.73, 0.75)
const BRASS := Color(0.78, 0.58, 0.25)
const DARK := Color(0.07, 0.07, 0.075)

## Where a panel's screen text goes: centre, width and the height of a line (metres).
const SCREENS := {
	"panel_vx": [Vector3(0.0, 0.142, -0.1042), 0.232, 0.0135],
	"remote_annunciator": [Vector3(0.018, 0.032, -0.0372), 0.142, 0.0088],
}


## A lathe about the upright through `at`: rings of [radius, height].
static func _turned(mesh: ArrayMesh, rings: Array, at: Vector3, m: Material, segs := 32, basis := Basis.IDENTITY) -> void:
	var st := _begin()
	for i in rings.size() - 1:
		_band(st, rings[i][0], -rings[i][1], rings[i + 1][0], -rings[i + 1][1], segs)
	# Remodel's lathe runs along -Z; stand it up.
	_commit_xf(st, m, mesh, Transform3D(basis * Basis(Vector3.RIGHT, PI / 2.0), at))


static func _pipe(mesh: ArrayMesh, a: Vector3, b: Vector3, r: float, m: Material, segs := 20) -> void:
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.UP).normalized()
	var st := _begin()
	_band(st, r, 0.0, r, -a.distance_to(b), segs)
	_disk(st, r, -a.distance_to(b), segs)
	_commit_xf(st, m, mesh, Transform3D(Basis(side, up.cross(side), -up).orthonormalized(), a))


## A bent run: straight pieces with a ball at each corner.
static func _run(mesh: ArrayMesh, points: Array, r: float, m: Material) -> void:
	for i in points.size() - 1:
		_pipe(mesh, points[i], points[i + 1], r, m, 12)
	for i in range(1, points.size() - 1):
		_ball(mesh, points[i], r * 1.02, m)


static func _ball(mesh: ArrayMesh, at: Vector3, r: float, m: Material) -> void:
	var rings := []
	for i in 9:
		var a := -PI / 2.0 + PI * i / 8.0
		rings.append([cos(a) * r, sin(a) * r])
	_turned(mesh, rings, at, m, 14)


static func _block(mesh: ArrayMesh, lo: Vector3, hi: Vector3, m: Material) -> void:
	var st := _begin()
	_box(st, lo, hi)
	_commit(st, m, mesh)


## A pipe flange with its bolts.
static func _flange(mesh: ArrayMesh, y: float, r: float, at: Vector3, m: Material) -> void:
	_turned(mesh, [[0.0, y - 0.011], [r, y - 0.011], [r, y + 0.011], [0.0, y + 0.011]], at, m)
	var bolt := _metal(Color(0.45, 0.45, 0.47), 0.5)
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		var p := at + Vector3(cos(a), 0, sin(a)) * r * 0.82
		_turned(mesh, [[0.0, y - 0.02], [0.009, y - 0.02], [0.009, y + 0.02], [0.0, y + 0.02]], p, bolt, 6)


## A pressure gauge facing -Z (or turned): brass case, white dial, needle.
static func _gauge(mesh: ArrayMesh, at: Vector3, r: float, share := 0.62) -> void:
	var st := _begin()
	_band(st, r, 0.0, r, -r * 0.45, 28)
	_band(st, r, -r * 0.45, r * 0.88, -r * 0.5, 28)
	_commit_xf(st, _metal(BRASS, 0.3), mesh, Transform3D(Basis.IDENTITY, at))
	st = _begin()
	_disk(st, r * 0.88, -r * 0.42, 28)
	_commit_xf(st, _plastic(Color(0.95, 0.95, 0.92), 0.5), mesh, Transform3D(Basis.IDENTITY, at))
	var ink := _plastic(Color(0.08, 0.08, 0.08), 0.6)
	st = _begin()
	for i in 11:
		var a := lerpf(-2.3, 2.3, i / 10.0)
		var d := Vector3(-sin(a), cos(a), 0)
		_obox(st, d * r * 0.72 + Vector3(0, 0, -r * 0.43), Vector3(r * 0.04, r * 0.16, 0.0004), Basis(Vector3.BACK, a))
	var n := lerpf(-2.3, 2.3, share)
	_obox(st, Vector3(-sin(n), cos(n), 0) * r * 0.26 + Vector3(0, 0, -r * 0.46), Vector3(r * 0.055, r * 0.8, 0.0006), Basis(Vector3.BACK, n))
	_commit_xf(st, ink, mesh, Transform3D(Basis.IDENTITY, at))
	st = _begin()
	_disk(st, r * 0.86, -r * 0.49, 28)
	_commit_xf(st, _clear(Color(0.95, 0.97, 1.0), 0.12), mesh, Transform3D(Basis.IDENTITY, at))


# ---------------------------------------------------------------- panels

## The control panel: a red cabinet 420 x 560 mm, its door framed round a window on the operator's
## plate: a screen, status lamps, five wide keys and a keypad.
static func _panel(_v: String, _o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var red := _plastic(RED_PAINT, 0.45)
	var st := _begin()
	var rim := _housing(st, Vector2(0.21, 0.28), 0.006, 0.003, 0.095)
	var hole := _outline(Vector2(0.158, 0.105), 0.006)
	for i in hole.size():
		hole[i].y += 0.105
	_skirt(st, rim, -0.095, _outline(Vector2(0.203, 0.273), 0.006), -0.112)
	# The door's face, as four pieces round the window.
	for q: Array in [[-0.203, 0.21, 0.203, 0.273], [-0.203, -0.273, 0.203, 0.0], [-0.203, 0.0, -0.158, 0.21], [0.158, 0.0, 0.203, 0.21]]:
		_box(st, Vector3(q[0], q[1], -0.112), Vector3(q[2], q[3], -0.104))
	_commit(st, red, mesh)
	# Operator's plate behind the window.
	_block(mesh, Vector3(-0.158, 0.0, -0.1025), Vector3(0.158, 0.21, -0.098), _plastic(Color(0.13, 0.135, 0.15), 0.6))
	_block(mesh, Vector3(-0.122, 0.112, -0.1038), Vector3(0.122, 0.172, -0.1022), _plastic(Color(0.02, 0.05, 0.035), 0.2))
	var white := _plastic(Color(0.88, 0.88, 0.86), 0.5)
	var grey := _plastic(Color(0.42, 0.44, 0.48), 0.6)
	st = _begin()
	for i in 5:
		var x := 0.115 - i * 0.032
		_box(st, Vector3(x - 0.013, 0.072, -0.107), Vector3(x + 0.013, 0.090, -0.102))
	_commit(st, white, mesh)
	st = _begin()
	for r in 4:
		for c in 3:
			_box(st, Vector3(-0.071 - c * 0.024, 0.076 - r * 0.018, -0.106), Vector3(-0.052 - c * 0.024, 0.090 - r * 0.018, -0.102))
	_commit(st, grey, mesh)
	var ink := _plastic(Color(0.9, 0.9, 0.88), 0.6)
	var dark := _plastic(Color(0.06, 0.06, 0.07), 0.6)
	for i in 5:
		_text(mesh, ["ACK", "SIL", "RESET", "DRILL", "MENU"][i], 0.0046, Vector3(0.115 - i * 0.032, 0.081, -0.1072), dark, 0.0003)
	for i in 5:
		_text(mesh, ["AC POWER", "FIRE ALARM", "SUPERVISORY", "TROUBLE", "SILENCED"][i], 0.0044, Vector3(0.062, 0.056 - i * 0.0105, -0.1027), ink, 0.0003)
	_text(mesh, "VARDEN VX", 0.0075, Vector3(0.0, 0.190, -0.1027), ink, 0.0004)
	_text(mesh, "FIRE ALARM CONTROL", 0.014, Vector3(0.0, 0.238, -0.1122), _plastic(Color(0.93, 0.92, 0.9), 0.5), 0.0005)
	st = _begin()
	_box(st, Vector3(-0.158, 0.0, -0.109), Vector3(0.158, 0.21, -0.1085))
	_commit(st, _clear(Color(0.9, 0.95, 1.0), 0.03), mesh)
	# The lock, the hinges and the conduit out of the top.
	st = _begin()
	_band(st, 0.010, -0.112, 0.009, -0.118, 20)
	_disk(st, 0.009, -0.118, 20)
	_commit_xf(st, _metal(STEEL, 0.25), mesh, Transform3D(Basis.IDENTITY, Vector3(-0.18, -0.03, 0)))
	_block(mesh, Vector3(-0.1815, -0.036, -0.1186), Vector3(-0.1785, -0.024, -0.1178), _plastic(DARK))
	for y: float in [-0.2, 0.2]:
		_pipe(mesh, Vector3(0.212, y - 0.03, -0.1), Vector3(0.212, y + 0.03, -0.1), 0.006, red, 10)
	return mesh


## The remote annunciator by the front door: a light grey keypad 200 x 150 mm.
static func _annunciator(_v: String, _o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := _begin()
	var line := _housing(st, Vector2(0.10, 0.075), 0.007, 0.004, 0.036)
	_face(st, line, -0.036)
	_commit(st, _plastic(Color(0.80, 0.80, 0.77), 0.55), mesh)
	_block(mesh, Vector3(-0.056, 0.008, -0.0368), Vector3(0.092, 0.056, -0.0355), _plastic(Color(0.02, 0.05, 0.035), 0.2))
	var dark := _plastic(Color(0.10, 0.10, 0.11), 0.6)
	var cols := [Color(0.9, 0.9, 0.88), Color(0.86, 0.66, 0.16), Color(0.66, 0.08, 0.07), Color(0.9, 0.9, 0.88)]
	for i in 4:
		var x := 0.080 - (i % 2) * 0.038
		var y := -0.016 - (i / 2) * 0.026
		_block(mesh, Vector3(x - 0.016, y - 0.009, -0.0392), Vector3(x + 0.016, y + 0.009, -0.0355), _plastic(cols[i], 0.5))
		_text(mesh, ["ACK", "SIL", "RESET", "DRILL"][i], 0.0048, Vector3(x, y, -0.0393), _plastic(Color(0.95, 0.95, 0.93)) if i == 2 else dark, 0.0003)
	st = _begin()
	for r in 4:
		for c in 3:
			_box(st, Vector3(-0.022 - c * 0.021, -0.022 - r * 0.0125, -0.0388), Vector3(-0.005 - c * 0.021, -0.0125 - r * 0.0125, -0.0355))
	_commit(st, _plastic(Color(0.93, 0.93, 0.91), 0.5), mesh)
	for i in 4:
		_text(mesh, ["PWR", "ALM", "SUP", "TBL"][i], 0.0042, Vector3(-0.080, 0.050 - i * 0.011, -0.0361), dark, 0.0003)
	return mesh


# ---------------------------------------------------------------- appliances

## A flashing lamp under a coloured dome, on a round base.
static func _beacon(_v: String, _o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := _begin()
	_band(st, 0.055, 0.0, 0.055, -0.026, 36)
	_band(st, 0.055, -0.026, 0.050, -0.031, 36)
	_band(st, 0.050, -0.031, 0.0, -0.031, 36)
	_commit(st, _plastic(DARK, 0.5), mesh)
	st = _begin()
	_band(st, 0.044, -0.031, 0.044, -0.058, 36)
	for i in 5:
		var a := PI / 2.0 * i / 5.0
		var b := PI / 2.0 * (i + 1) / 5.0
		_band(st, 0.044 * cos(a), -0.058 - 0.022 * sin(a), 0.044 * cos(b), -0.058 - 0.022 * sin(b), 36)
	_commit(st, _clear(Color(0.85, 0.06, 0.05), 0.82), mesh)
	return mesh


## A water motor gong: a pressed steel bell on a cast bracket, rung by the water itself.
static func _gong(_v: String, _o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var red := _plastic(RED_PAINT, 0.4)
	var st := _begin()
	_band(st, 0.045, 0.0, 0.045, -0.035, 28)
	_band(st, 0.127, -0.030, 0.127, -0.040, 48)
	_band(st, 0.127, -0.040, 0.118, -0.058, 48)
	_band(st, 0.118, -0.058, 0.085, -0.074, 48)
	_band(st, 0.085, -0.074, 0.030, -0.080, 48)
	_disk(st, 0.030, -0.080, 28)
	_band(st, 0.045, -0.032, 0.127, -0.031, 48)
	_commit(st, red, mesh)
	st = _begin()
	_band(st, 0.012, -0.080, 0.010, -0.090, 6)
	_disk(st, 0.010, -0.090, 6)
	_commit(st, _metal(STEEL, 0.3), mesh)
	return mesh


# ---------------------------------------------------------------- extinguishers

## A hand extinguisher. `kind`: abc (red, gauge, hose), co2 (red, no gauge, a horn), water and k
## (stainless; k with a wand).
static func _extinguisher(_v: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	_bottle(mesh, o.kind, Vector3.ZERO)
	return mesh


static func _bottle(mesh: ArrayMesh, kind: String, at: Vector3) -> void:
	var r := 0.0635 if kind == "abc" else (0.066 if kind == "co2" else 0.0885)
	var h := 0.36 if kind == "abc" else (0.42 if kind == "co2" else 0.50)
	var y0 := at.y - h / 2.0 - 0.03
	var c := Vector3(at.x, 0, at.z - r - 0.012)
	var steel := kind in ["water", "k"]
	var body: Material = _metal(Color(0.78, 0.78, 0.79), 0.28) if steel else _plastic(RED_PAINT, 0.25)
	_turned(mesh, [[0.0, y0], [r - 0.012, y0], [r, y0 + 0.012], [r, y0 + h - r * 0.75], [r * 0.93, y0 + h - r * 0.42], [r * 0.7, y0 + h - r * 0.16], [r * 0.3, y0 + h], [r * 0.3, y0 + h + 0.02]], c, body, 40)
	var chrome := _metal(STEEL, 0.22)
	var black := _plastic(DARK, 0.55)
	var top := y0 + h + 0.02
	# Valve body, the carrying handle and the lever above it, the pin and its ring.
	_turned(mesh, [[0.0, top - 0.004], [0.018, top - 0.004], [0.018, top + 0.028], [0.0, top + 0.028]], c, chrome, 16)
	var st := _begin()
	_obox(st, c + Vector3(-0.052, top + 0.014, 0), Vector3(0.10, 0.004, 0.022), Basis(Vector3.BACK, 0.12))
	_obox(st, c + Vector3(-0.050, top + 0.043, 0), Vector3(0.11, 0.004, 0.022), Basis(Vector3.BACK, -0.10))
	_commit(st, black if kind != "co2" else chrome, mesh)
	_pipe(mesh, c + Vector3(0.002, top + 0.034, -0.022), c + Vector3(0.002, top + 0.034, 0.016), 0.0022, chrome, 8)
	st = _begin()
	for i in 16:
		var a := TAU * i / 16.0
		_obox(st, c + Vector3(0.002 + cos(a) * 0.012, top + 0.034 + sin(a) * 0.012, -0.024), Vector3(0.0022, 0.0052, 0.0022), Basis(Vector3.BACK, a))
	_commit(st, chrome, mesh)
	if kind != "co2":
		_gauge(mesh, c + Vector3(0, top + 0.012, -0.018), 0.0135, 0.5)
	# The hose down the side to its clip, or the horn.
	var side := r + 0.014
	var out: Array = [c + Vector3(0.016, top + 0.010, 0), c + Vector3(side * 0.72, top - 0.004, -0.01), c + Vector3(side, y0 + h - 0.06, -0.012), c + Vector3(side, y0 + h * 0.34, -0.012)]
	_run(mesh, out, 0.0085, black)
	if kind == "co2":
		_turned(mesh, [[0.012, 0.0], [0.016, 0.05], [0.036, 0.19], [0.030, 0.19], [0.0, 0.10]], out[3] + Vector3(0.012, 0.03, -0.01), black, 24, Basis(Vector3.RIGHT, PI))
	else:
		_pipe(mesh, out[3], out[3] + Vector3(0, -0.05 if kind != "k" else -0.16, 0), 0.011 if kind != "k" else 0.006, black if kind != "k" else chrome, 12)
	# The label round the front, and the class letters.
	var y1 := y0 + h * 0.24
	var y2 := y0 + h * 0.66
	st = _begin()
	_band(st, r + 0.0006, -y1, r + 0.0006, -y2, 24, PI * 1.18, PI * 1.82)
	_commit_xf(st, _plastic(Color(0.93, 0.92, 0.88), 0.5), mesh, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), c))
	var band_c: Color = {"abc": Color(0.10, 0.22, 0.55), "co2": Color(0.08, 0.08, 0.08), "water": Color(0.07, 0.36, 0.17), "k": Color(0.08, 0.08, 0.08)}[kind]
	st = _begin()
	_band(st, r + 0.0011, -(y2 - 0.034), r + 0.0011, -(y2 - 0.004), 24, PI * 1.18, PI * 1.82)
	_commit_xf(st, _plastic(band_c, 0.5), mesh, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), c))
	var ink := _plastic(Color(0.10, 0.10, 0.10), 0.6)
	var face := c.z - r - 0.0012
	_text(mesh, {"abc": "A  B  C", "co2": "B  C", "water": "A", "k": "K"}[kind], 0.019, Vector3(c.x, y2 - 0.056, face), ink, 0.0008)
	_text(mesh, {"abc": "DRY CHEMICAL", "co2": "CARBON DIOXIDE", "water": "WATER", "k": "WET CHEMICAL"}[kind], 0.0058, Vector3(c.x, y2 - 0.019, face - 0.0003), _plastic(Color.WHITE, 0.6), 0.0006)
	for i in 4:
		_text(mesh, ["PULL PIN", "AIM AT BASE", "SQUEEZE", "SWEEP"][i], 0.0052, Vector3(c.x, y2 - 0.078 - i * 0.0095, face), ink, 0.0005)
	# The hook on the wall.
	_block(mesh, Vector3(c.x - 0.02, y0 + h - 0.05, -0.006), Vector3(c.x + 0.02, y0 + h + 0.03, 0.0), chrome)


## A semi-recessed cabinet: an extinguisher behind a narrow pane, or a rack of hose behind a wide one.
static func _cabinet(_v: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var hose: bool = o.get("hose", false)
	var half := Vector2(0.36, 0.38) if hose else Vector2(0.15, 0.33)
	var deep := 0.17
	var red := _plastic(RED_PAINT, 0.4)
	var inside := _plastic(Color(0.86, 0.86, 0.84), 0.6)
	# Box: back and sides, open at the front.
	for q: Array in [[Vector3(-half.x, -half.y, -0.004), Vector3(half.x, half.y, 0.0)], [Vector3(-half.x, -half.y, -deep), Vector3(-half.x + 0.004, half.y, 0)], [Vector3(half.x - 0.004, -half.y, -deep), Vector3(half.x, half.y, 0)], [Vector3(-half.x, -half.y, -deep), Vector3(half.x, -half.y + 0.004, 0)], [Vector3(-half.x, half.y - 0.004, -deep), Vector3(half.x, half.y, 0)]]:
		_block(mesh, q[0], q[1], inside)
	if hose:
		# Folds of hose hung from pins, the valve at the top, the nozzle clipped at the side.
		var cloth := _plastic(Color(0.86, 0.82, 0.70), 0.95)
		for i in 14:
			var x := lerpf(0.20, -0.20, i / 13.0)
			_block(mesh, Vector3(x - 0.009, -0.26, -0.115), Vector3(x + 0.009, 0.17, -0.055), cloth)
		_pipe(mesh, Vector3(-0.23, 0.19, -0.085), Vector3(0.23, 0.19, -0.085), 0.006, _metal(STEEL, 0.4))
		var brass := _metal(BRASS, 0.28)
		_pipe(mesh, Vector3(0.36, 0.27, -0.085), Vector3(0.22, 0.27, -0.085), 0.03, brass)
		_wheel(mesh, Vector3(0.27, 0.27, -0.135), 0.045, _plastic(RED_PAINT, 0.4), Basis.IDENTITY)
		_turned(mesh, [[0.02, 0.0], [0.024, 0.03], [0.014, 0.16], [0.018, 0.19]], Vector3(-0.29, -0.12, -0.08), brass, 20)
	else:
		_bottle(mesh, "abc", Vector3(0, -0.05, -0.006))
	# The door: a frame round the pane.
	var pane := Vector2(half.x - 0.055, half.y - 0.065) if hose else Vector2(0.045, half.y - 0.085)
	var st := _begin()
	for q: Array in [[-half.x - 0.012, pane.y, half.x + 0.012, half.y + 0.012], [-half.x - 0.012, -half.y - 0.012, half.x + 0.012, -pane.y], [-half.x - 0.012, -pane.y, -pane.x, pane.y], [pane.x, -pane.y, half.x + 0.012, pane.y]]:
		_box(st, Vector3(q[0], q[1], -deep - 0.018), Vector3(q[2], q[3], -deep))
	_commit(st, red, mesh)
	_block(mesh, Vector3(-pane.x, -pane.y, -deep - 0.009), Vector3(pane.x, pane.y, -deep - 0.006), _clear(Color(0.9, 0.95, 0.97), 0.10))
	var ink := _plastic(Color(0.95, 0.95, 0.93), 0.5)
	if hose:
		_text(mesh, "FIRE HOSE", 0.030, Vector3(0, half.y - 0.030, -deep - 0.0182), ink, 0.0008)
	else:
		var words := "EXTINGUISHER"
		for i in words.length():
			_text(mesh, words[i], 0.020, Vector3(0.098, 0.20 - i * 0.034, -deep - 0.0182), ink, 0.0008)
		_text(mesh, "FIRE", 0.026, Vector3(0, half.y - 0.040, -deep - 0.0182), ink, 0.0008)
	_block(mesh, Vector3(-half.x + 0.012, -0.03, -deep - 0.034), Vector3(-half.x + 0.024, 0.05, -deep - 0.018), _metal(STEEL, 0.25))
	return mesh


# ---------------------------------------------------------------- sprinkler riser

static func _wheel(mesh: ArrayMesh, at: Vector3, r: float, m: Material, basis: Basis) -> void:
	var st := _begin()
	for i in 28:
		var a := TAU * i / 28.0
		_obox(st, Vector3(cos(a), sin(a), 0) * r, Vector3(r * 0.13, TAU * r / 27.0, r * 0.13), Basis(Vector3.BACK, a))
	for i in 5:
		var a := TAU * i / 5.0
		_obox(st, Vector3(cos(a), sin(a), 0) * r * 0.5, Vector3(r, r * 0.12, r * 0.07), Basis(Vector3.BACK, a))
	_band(st, r * 0.2, 0.05 * r, r * 0.2, -r * 0.12, 14)
	_disk(st, r * 0.2, -r * 0.12, 14)
	_commit_xf(st, m, mesh, Transform3D(basis, at))


## The riser: the supply comes across from the control valve, up through the alarm check valve
## with its two gauges, trim and retard chamber, past the flow switch, to the ceiling.
static func _riser(_v: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var red := _plastic(RED_PAINT, 0.42)
	var top: float = o.top
	var low := 0.95
	var o0 := Vector3.ZERO
	_ball(mesh, Vector3(0, low, 0), 0.066, red)
	_pipe(mesh, Vector3(0, low, 0), Vector3(0, top, 0), 0.057, red, 28)
	# A stand under the elbow.
	_pipe(mesh, Vector3(0, 0.0, 0), Vector3(0, low - 0.05, 0), 0.022, _metal(Color(0.5, 0.5, 0.52), 0.5))
	_turned(mesh, [[0.0, 0.0], [0.07, 0.0], [0.07, 0.008], [0.0, 0.008]], o0, _metal(Color(0.5, 0.5, 0.52), 0.5), 24)
	# The check valve: a swollen body between flanges, its cover plate bolted on in front.
	for y: float in [1.18, 1.56]:
		_flange(mesh, y - 0.012, 0.112, o0, red)
		_flange(mesh, y + 0.012, 0.112, o0, red)
	_turned(mesh, [[0.06, 1.19], [0.105, 1.26], [0.112, 1.36], [0.105, 1.47], [0.06, 1.55]], o0, red)
	var st := _begin()
	_band(st, 0.078, -0.09, 0.078, -0.128, 28)
	_disk(st, 0.078, -0.128, 28)
	_commit_xf(st, red, mesh, Transform3D(Basis.IDENTITY, Vector3(0, 1.36, 0)))
	var bolt := _metal(Color(0.45, 0.45, 0.47), 0.5)
	for i in 8:
		var a := TAU * i / 8.0
		st = _begin()
		_band(st, 0.007, -0.126, 0.007, -0.136, 6)
		_disk(st, 0.007, -0.136, 6)
		_commit_xf(st, bolt, mesh, Transform3D(Basis.IDENTITY, Vector3(cos(a) * 0.064, 1.36 + sin(a) * 0.064, 0)))
	# Gauges above and below the clapper, on brass nipples.
	var brass := _metal(BRASS, 0.3)
	for q: Array in [[1.24, 0.60], [1.50, 0.66]]:
		_pipe(mesh, Vector3(-0.06, q[0], -0.05), Vector3(-0.175, q[0], -0.085), 0.008, brass, 10)
		_ball(mesh, Vector3(-0.175, q[0], -0.085), 0.013, brass)
		_gauge(mesh, Vector3(-0.175, q[0] + 0.055, -0.085), 0.044, q[1])
		_pipe(mesh, Vector3(-0.175, q[0], -0.085), Vector3(-0.175, q[0] + 0.014, -0.085), 0.007, brass, 10)
	# Trim: the alarm line to the retard chamber and pressure switch, the main drain.
	var steel := _metal(Color(0.60, 0.61, 0.62), 0.45)
	_run(mesh, [Vector3(0.09, 1.38, -0.03), Vector3(0.19, 1.38, -0.05), Vector3(0.19, 1.62, -0.05)], 0.011, steel)
	_turned(mesh, [[0.0, 1.62], [0.042, 1.63], [0.046, 1.66], [0.046, 1.80], [0.03, 1.83], [0.0, 1.835]], Vector3(0.19, 0, -0.05), red)
	_pipe(mesh, Vector3(0.19, 1.83, -0.05), Vector3(0.19, 1.90, -0.05), 0.010, steel, 10)
	_block(mesh, Vector3(0.150, 1.90, -0.092), Vector3(0.230, 1.99, -0.012), _plastic(RED_PAINT, 0.5))
	_run(mesh, [Vector3(0.06, 1.10, -0.02), Vector3(0.16, 1.10, -0.05), Vector3(0.16, 0.12, -0.05)], 0.024, red)
	_wheel(mesh, Vector3(0.16, 1.10, -0.105), 0.040, _plastic(RED_PAINT, 0.4), Basis.IDENTITY)
	# The flow switch: a saddle and a red box with its cover.
	_turned(mesh, [[0.058, 2.10], [0.067, 2.10], [0.067, 2.18], [0.058, 2.18]], o0, steel)
	_block(mesh, Vector3(-0.045, 2.09, -0.150), Vector3(0.045, 2.19, -0.062), _plastic(RED_PAINT, 0.5))
	# A hanging tag: what this is.
	_block(mesh, Vector3(-0.055, 1.96, -0.0645), Vector3(0.055, 2.04, -0.062), _plastic(Color(0.93, 0.92, 0.88), 0.5))
	_text(mesh, "WET PIPE", 0.012, Vector3(0, 2.013, -0.0647), _plastic(RED_PAINT), 0.0004)
	_text(mesh, "SYSTEM 1", 0.010, Vector3(0, 1.985, -0.0647), _plastic(RED_PAINT), 0.0004)
	return _turn_round(mesh)


## An outside screw and yoke gate valve on the supply: the stem stands out through the wheel when it
## is open and is run in when it is shut, so anyone can see which. The pipe goes across to the riser.
static func _gate(v: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var red := _plastic(RED_PAINT, 0.42)
	var low := 0.95
	var o0 := Vector3.ZERO
	_turned(mesh, [[0.0, 0.0], [0.11, 0.0], [0.11, 0.012], [0.057, 0.012]], o0, red)
	_pipe(mesh, Vector3.ZERO, Vector3(0, low, 0), 0.057, red, 28)
	_ball(mesh, Vector3(0, low, 0), 0.066, red)
	_pipe(mesh, Vector3(0, low, 0), Vector3(o.across, low, 0), 0.057, red, 28)
	for y: float in [0.36, 0.64]:
		_flange(mesh, y - 0.012, 0.112, o0, red)
		_flange(mesh, y + 0.012, 0.112, o0, red)
	_turned(mesh, [[0.06, 0.37], [0.085, 0.42], [0.09, 0.50], [0.085, 0.58], [0.06, 0.63]], o0, red)
	# The bonnet, the yoke's two arms, the wheel and the stem, all toward the front.
	var fwd := Basis(Vector3.RIGHT, -PI / 2.0)
	_turned(mesh, [[0.07, 0.05], [0.085, 0.10], [0.085, 0.125], [0.0, 0.125]], Vector3(0, 0.5, 0), red, 28, fwd)
	for x: float in [-0.05, 0.05]:
		_block(mesh, Vector3(x - 0.009, 0.488, -0.29), Vector3(x + 0.009, 0.512, -0.12), red)
	_block(mesh, Vector3(-0.059, 0.482, -0.305), Vector3(0.059, 0.518, -0.285), red)
	_wheel(mesh, Vector3(0, 0.5, -0.315), 0.105, red, Basis.IDENTITY)
	var out := -0.33 if v == "closed" else -0.45
	_pipe(mesh, Vector3(0, 0.5, -0.12), Vector3(0, 0.5, out), 0.0125, _metal(BRASS, 0.3), 14)
	# The tamper switch on the yoke.
	_block(mesh, Vector3(0.062, 0.455, -0.265), Vector3(0.115, 0.545, -0.185), _plastic(RED_PAINT, 0.5))
	_pipe(mesh, Vector3(0.088, 0.545, -0.225), Vector3(0.088, 0.62, -0.05), 0.008, _metal(Color(0.6, 0.6, 0.62), 0.4), 8)
	return _turn_round(mesh)


## What stands on a floor is seen from the south as it is placed: this turns it to face north.
static func _turn_round(mesh: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in mesh.get_surface_count():
		_add_arrays(out, mesh.surface_get_arrays(i), mesh.surface_get_material(i), Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO))
	return out


# ---------------------------------------------------------------- outside

## The fire department connection: two capped inlets through a brass plate.
static func _fdc(_v: String, _o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var brass := _metal(BRASS, 0.26)
	var st := _begin()
	var line := _housing(st, Vector2(0.19, 0.125), 0.02, 0.003, 0.012)
	_face(st, line, -0.012)
	_commit(st, brass, mesh)
	_text(mesh, "AUTO SPKR", 0.022, Vector3(0, 0.088, -0.0122), _plastic(Color(0.16, 0.11, 0.04), 0.6), 0.0008)
	_text(mesh, "FIRE DEPT CONNECTION", 0.0095, Vector3(0, -0.098, -0.0122), _plastic(Color(0.16, 0.11, 0.04), 0.6), 0.0008)
	for s: float in [-1.0, 1.0]:
		var basis := Basis(Vector3.UP, s * 0.30)
		st = _begin()
		_band(st, 0.044, 0.0, 0.044, -0.085, 32)
		_band(st, 0.053, -0.062, 0.053, -0.092, 32)
		_band(st, 0.044, -0.062, 0.053, -0.062, 32)
		_band(st, 0.053, -0.092, 0.047, -0.112, 32)
		_disk(st, 0.047, -0.112, 32)
		_commit_xf(st, brass, mesh, Transform3D(basis, Vector3(-s * 0.085, -0.005, -0.008)))
		st = _begin()
		for i in 3:
			var a := TAU * i / 3.0 + 0.5
			_obox(st, Vector3(cos(a) * 0.056, sin(a) * 0.056, -0.077), Vector3(0.016, 0.014, 0.018), Basis(Vector3.BACK, a))
		_commit_xf(st, brass, mesh, Transform3D(basis, Vector3(-s * 0.085, -0.005, -0.008)))
		_run(mesh, [Vector3(-s * 0.085, -0.06, -0.07), Vector3(-s * 0.075, -0.085, -0.05), Vector3(-s * 0.05, -0.075, -0.014)], 0.0025, brass)
	return mesh


## A flat metal sign: white capitals on red, a thin white line round it. `lines`: [text, capital height].
static func _sign(_v: String, o: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var s: Vector3 = o.size
	var st := _begin()
	var line := _housing(st, Vector2(s.x, s.y) / 2.0, 0.012, 0.0004, 0.002)
	_face(st, line, -0.002)
	_commit(st, _plastic(RED_PAINT, 0.4), mesh)
	var white := _plastic(Color(0.95, 0.95, 0.93), 0.45)
	st = _begin()
	var a := _outline(Vector2(s.x, s.y) / 2.0 - Vector2.ONE * 0.008, 0.008)
	var b := _outline(Vector2(s.x, s.y) / 2.0 - Vector2.ONE * 0.011, 0.006)
	for i in a.size():
		var j := (i + 1) % a.size()
		_quad(st, Vector3(a[i].x, a[i].y, -0.0022), Vector3(a[j].x, a[j].y, -0.0022), Vector3(b[j].x, b[j].y, -0.0022), Vector3(b[i].x, b[i].y, -0.0022), Vector3(0, 0, -1))
	_commit(st, white, mesh)
	var tall := 0.0
	for l: Array in o.lines:
		tall += l[1] * 1.55
	var y := tall / 2.0
	for l: Array in o.lines:
		y -= l[1] * 1.55 / 2.0
		_text(mesh, l[0], l[1], Vector3(0, y, -0.0021), white, 0.0004)
		y -= l[1] * 1.55 / 2.0
	return mesh
