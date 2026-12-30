class_name MetroCab
extends Node3D
## The operator's desk at one end of a train: a panel to read behind the handle, switches on both sides of it and the picture of the
## platform cameras. The desk itself is part of every cab (`desk`); what moves, lights up or can be worked is only made for the
## train that is driven. Places are in the cab's own space: -Z is out through the windshield.

const FLOOR := MetroCars.FLOOR
const FRONT := -MetroCars.HALF
const EYE := Vector3(-0.46, FLOOR + 1.25, -7.62)
const TOP := 60.0                   # the last number on the speedometer, mph
const HZ := 5.0                     # pictures a second from the platform cameras
const WHITE := Color(0.90, 0.93, 0.96)
const DIM := Color(0.52, 0.56, 0.60)
const GREEN := Color(0.35, 1.0, 0.5)
const AMBER := Color(1.0, 0.62, 0.12)
const RED := Color(1.0, 0.25, 0.2)

static var _desk: ArrayMesh
static var _looks := {}
static var _parts := {}

var cars: MetroCars
var end := 0
var use := {}                       # what can be worked, by name
var _needle: MeshInstance3D
var _mark: MeshInstance3D
var _lever: MeshInstance3D
var _key: MeshInstance3D
var _knob: MeshInstance3D
var _lamp: MeshInstance3D
var _buttons: Array[MeshInstance3D] = []
var _speed: Label3D
var _limit: Label3D
var _rows: Label3D
var _next: Label3D
var _far: Label3D
var _doors: Label3D
var _seen: Label3D
var _sheet: Label3D
var _picture: MeshInstance3D
var _port: SubViewport
var _cam: Camera3D
var _mph := -1
var _t := 0.0


## Where each part of the desk is, and how it is turned: across, up along its face, and out of it.
static func panel() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -PI / 6.0), Vector3(-0.46, FLOOR + 0.74, -8.30))


static func left() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, 0.45) * Basis(Vector3.RIGHT, -0.55), Vector3(-1.00, FLOOR + 0.87, -8.57))


static func right() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -0.35) * Basis(Vector3.RIGHT, -0.55), Vector3(0.27, FLOOR + 0.74, -8.46))


static func handle() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -1.05), Vector3(-1.05, FLOOR + 0.755, -8.21))


static func screen() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -0.62) * Basis(Vector3.RIGHT, -0.04), Vector3(0.62, FLOOR + 1.15, -8.60))


static func paper() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -0.5) * Basis(Vector3.RIGHT, -0.95), Vector3(1.09, FLOOR + 0.79, -8.38))


# ---------------------------------------------------------------- the desk

static func desk() -> ArrayMesh:
	if _desk:
		return _desk
	var k := MetroKit.new()
	var z := FRONT
	var body := Color(0.075, 0.082, 0.088)
	var top := Color(0.13, 0.14, 0.145)
	var black := Color(0.018, 0.019, 0.021)
	var rim := Color(0.24, 0.25, 0.26)
	var l := 0.16
	# Two pedestals with room for the knees between, and the top over them.
	k.soft(Vector3(-1.32, FLOOR, z + 0.1), Vector3(-0.84, FLOOR + 0.70, -8.16), body, MetroKit.PAINT, l)
	k.soft(Vector3(-0.84, FLOOR, z + 0.1), Vector3(-0.08, FLOOR + 0.70, -8.48), body * 0.6, MetroKit.PAINT, l * 0.5)
	k.soft(Vector3(-0.08, FLOOR, z + 0.1), Vector3(1.32, FLOOR + 0.70, -8.22), body, MetroKit.PAINT, l)
	k.soft(Vector3(-1.32, FLOOR + 0.70, z + 0.1), Vector3(1.32, FLOOR + 0.74, -8.10), top, MetroKit.PAINT, l * 1.2)
	# Its edge toward the driver is padded and round.
	k.at = Transform3D(Basis(Vector3(0, 0, -1), Vector3.UP, Vector3.RIGHT), Vector3.ZERO)
	k.run([Vector2(8.14, FLOOR + 0.744), Vector2(8.095, FLOOR + 0.746), Vector2(8.072, FLOOR + 0.736), Vector2(8.062, FLOOR + 0.715), Vector2(8.070, FLOOR + 0.692), Vector2(8.10, FLOOR + 0.683)], -1.32, 1.32, black * 2.2, MetroKit.PAINT, [l * 1.2, l * 1.2, l, l * 0.7, l * 0.3, 0.02], -1.0)
	k.at = Transform3D.IDENTITY
	k.soft(Vector3(-1.32, FLOOR + 0.74, z + 0.1), Vector3(1.32, FLOOR + 0.83, z + 0.24), body, MetroKit.PAINT, l)
	# The panel behind its hood.
	k.at = panel()
	k.soft(Vector3(-0.41, -0.03, -0.12), Vector3(0.41, 0.345, 0.0), body, MetroKit.PAINT, l)
	k.quad(Vector3(-0.385, 0.012, 0.001), Vector3(0.385, 0.012, 0.001), Vector3(0.385, 0.325, 0.001), Vector3(-0.385, 0.325, 0.001), Color(0.010, 0.012, 0.015), MetroKit.PAINT, 0.05, Vector3.BACK)
	for q: Array in [[-0.41, -0.385, -0.01, 0.345], [0.385, 0.41, -0.01, 0.345], [-0.41, 0.41, -0.01, 0.012]]:
		k.soft(Vector3(q[0], q[2], 0.0), Vector3(q[1], q[3], 0.012), rim, MetroKit.METAL, l)
	k.soft(Vector3(-0.42, 0.325, -0.12), Vector3(0.42, 0.345, 0.075), black * 1.6, MetroKit.PAINT, l * 0.7)
	# The face of the speedometer.
	k.disc(Vector3(-0.225, 0.168, 0.002), Vector3.BACK, 0.136, Color(0.035, 0.038, 0.042), MetroKit.PAINT, 0.12, 28)
	var here := k.at
	for i in range(0, int(TOP) + 1, 5):
		var big := i % 10 == 0
		k.at = here * Transform3D(Basis(Vector3.BACK, _angle(i)), Vector3(-0.225, 0.168, 0.0))
		k.quad(Vector3(0.108 if big else 0.117, -0.0016, 0.004), Vector3(0.129, -0.0016, 0.004), Vector3(0.129, 0.0016, 0.004), Vector3(0.108 if big else 0.117, 0.0016, 0.004), WHITE, MetroKit.PAINT, 0.9, Vector3.BACK)
	# The plates with the switches.
	for q: Array in [[left(), 0.13, 0.195], [right(), 0.27, 0.215]]:
		k.at = q[0]
		k.soft(Vector3(-q[1], -0.05, -0.12), Vector3(q[1], q[2], 0.0), Color(0.10, 0.105, 0.11), MetroKit.METAL, l)
		for x: float in [-1.0, 1.0]:
			for y: float in [0.015, q[2] - 0.015]:
				k.disc(Vector3(x * (q[1] - 0.015), y, 0.001), Vector3.BACK, 0.005, rim, MetroKit.METAL, l, 8)
	for x: float in [-0.195, -0.07, 0.06]:
		_ring(k, Vector3(x, 0.085, 0.0), 0.032, rim, l)
	k.soft(Vector3(0.155, 0.045, 0.0), Vector3(0.235, 0.125, 0.008), rim, MetroKit.METAL, l)
	k.at = Transform3D.IDENTITY
	k.soft(Vector3(-1.13, FLOOR + 0.74, z + 0.12), Vector3(-0.87, FLOOR + 0.90, -8.60), body, MetroKit.PAINT, l)
	k.at = left()
	k.soft(Vector3(-0.045, 0.045, 0.0), Vector3(0.035, 0.125, 0.008), rim, MetroKit.METAL, l)
	# The slot the handle moves in.
	k.at = handle()
	k.soft(Vector3(-0.075, -0.03, -0.10), Vector3(0.10, 0.225, 0.0), Color(0.10, 0.105, 0.11), MetroKit.METAL, l)
	k.quad(Vector3(-0.042, 0.010, 0.001), Vector3(-0.018, 0.010, 0.001), Vector3(-0.018, 0.205, 0.001), Vector3(-0.042, 0.205, 0.001), Color(0.004, 0.004, 0.004), MetroKit.PAINT, 0.0, Vector3.BACK)
	for i in range(-4, 5):
		k.quad(Vector3(-0.010, 0.1065 + i * 0.0205, 0.001), Vector3(0.004 if i else 0.012, 0.1065 + i * 0.0205, 0.001), Vector3(0.004 if i else 0.012, 0.1095 + i * 0.0205, 0.001), Vector3(-0.010, 0.1095 + i * 0.0205, 0.001), GREEN if i > 0 else (WHITE if i == 0 else AMBER), MetroKit.PAINT, 0.7, Vector3.BACK)
	# The screen of the cameras on its arm.
	k.at = Transform3D.IDENTITY
	k.bar(Vector3(0.66, FLOOR + 0.80, z + 0.17), Vector3(0.66, FLOOR + 1.06, z + 0.17), 0.022, rim, MetroKit.METAL, l)
	k.at = screen()
	k.soft(Vector3(-0.255, -0.185, -0.045), Vector3(0.255, 0.185, 0.0), black * 1.5, MetroKit.PAINT, l)
	for q: Array in [[-0.255, -0.235, -0.185, 0.185], [0.235, 0.255, -0.185, 0.185], [-0.235, 0.235, 0.165, 0.185], [-0.235, 0.235, -0.185, -0.165]]:
		k.soft(Vector3(q[0], q[2], 0.0), Vector3(q[1], q[3], 0.012), black * 3.0, MetroKit.PAINT, l)
	# A radio handset in its cradle, with its cord.
	k.at = Transform3D(Basis(Vector3.UP, -0.4), Vector3(0.77, FLOOR + 0.74, -8.46))
	k.soft(Vector3(-0.05, 0.0, -0.05), Vector3(0.05, 0.05, 0.05), black * 2.0, MetroKit.PAINT, l)
	k.bar(Vector3(0, 0.05, -0.012), Vector3(0, 0.20, -0.012), 0.017, black * 1.4, MetroKit.PAINT, l)
	for y: float in [0.055, 0.195]:
		k.bar(Vector3(0, y, -0.015), Vector3(0, y, 0.035), 0.027, black * 1.8, MetroKit.PAINT, l, 12)
		k.disc(Vector3(0, y, 0.035), Vector3.BACK, 0.027, black, MetroKit.PAINT, l, 12)
	var was := Vector3(0.0, 0.055, 0.0)
	for i in 26:
		var a := i * TAU / 5.0
		var to := Vector3(0.05 + i * 0.004 + 0.008 * cos(a), 0.012 + 0.008 * sin(a) + 0.02 * maxf(0.0, 1.0 - i / 5.0), 0.01)
		k.bar(was, to, 0.003, black, MetroKit.PAINT, l, 4)
		was = to
	# The microphone for announcements, on a bent neck.
	k.at = Transform3D(Basis.IDENTITY, Vector3(-1.21, FLOOR + 0.83, -8.66))
	k.bar(Vector3.ZERO, Vector3(0, 0.02, 0), 0.03, black * 1.6, MetroKit.PAINT, l, 12)
	k.disc(Vector3(0, 0.02, 0), Vector3.UP, 0.03, black * 1.6, MetroKit.PAINT, l, 12)
	k.bar(Vector3(0, 0.02, 0), Vector3(0, 0.17, 0.0), 0.006, rim, MetroKit.METAL, l)
	k.bar(Vector3(0, 0.17, 0), Vector3(0.03, 0.22, 0.05), 0.006, rim, MetroKit.METAL, l)
	k.bar(Vector3(0.028, 0.217, 0.047), Vector3(0.052, 0.237, 0.087), 0.015, black, MetroKit.PAINT, l, 12)
	k.disc(Vector3(0.052, 0.237, 0.087), Vector3(0.024, 0.02, 0.04).normalized(), 0.015, rim, MetroKit.METAL, l, 12)
	# The run sheet on its clip.
	k.at = paper()
	k.soft(Vector3(-0.095, -0.01, -0.012), Vector3(0.095, 0.245, 0.0), Color(0.20, 0.11, 0.045), MetroKit.PAINT, l)
	k.quad(Vector3(-0.085, 0.0, 0.001), Vector3(0.085, 0.0, 0.001), Vector3(0.085, 0.225, 0.001), Vector3(-0.085, 0.225, 0.001), Color(0.78, 0.78, 0.73), MetroKit.PAINT, 0.35, Vector3.BACK)
	k.soft(Vector3(-0.035, 0.215, 0.0), Vector3(0.035, 0.24, 0.012), rim, MetroKit.METAL, l)
	k.at = Transform3D.IDENTITY
	MetroFit.seat(k, -0.46, -7.60, l)
	_trim(k, l)
	_desk = k.mesh()
	return _desk


## What makes a workplace of it: drawers with their locks, a rest for the feet with a pedal, vents under the glass, a cup, a reading
## lamp, and labels nobody reads any more.
static func _trim(k: MetroKit, l: float) -> void:
	k.level = MetroKit.NEAR
	var steel := MetroFit.STEEL
	var black := MetroFit.RUBBER
	var face := Color(0.105, 0.113, 0.120)
	for q: Array in [[-1.29, -0.87, -8.16, 2], [0.0, 0.62, -8.22, 3], [0.66, 1.29, -8.22, 1]]:
		var y0 := FLOOR + 0.10
		var step := (0.565) / float(q[3])
		for i in q[3]:
			var lo: float = y0 + i * step
			k.soft(Vector3(q[0], lo + 0.006, q[2]), Vector3(q[1], lo + step - 0.006, q[2] + 0.014), face, MetroKit.PAINT, l, 0.005, "f")
			var x := (float(q[0]) + float(q[1])) / 2.0
			k.soft(Vector3(x - 0.055, lo + step - 0.055, q[2] + 0.012), Vector3(x + 0.055, lo + step - 0.040, q[2] + 0.030), steel * 0.6, MetroKit.METAL, l, 0.005)
			k.turned(Vector3(float(q[1]) - 0.05, lo + step - 0.045, q[2] + 0.013), Vector3.BACK, [Vector2(0.012, 0.0), Vector2(0.011, 0.005), Vector2(0.0, 0.005)], steel, MetroKit.METAL, l, 10)
	for q: Array in [[-1.32, -0.84, -8.16], [-0.08, 1.32, -8.22]]:
		k.box(Vector3(q[0], FLOOR, q[2]), Vector3(q[1], FLOOR + 0.08, q[2] + 0.006), black, MetroKit.PAINT, 0.03)
	# The rest for the feet and the pedal on it.
	k.at = Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(-0.46, FLOOR + 0.03, -8.30))
	k.soft(Vector3(-0.34, 0.0, -0.17), Vector3(0.34, 0.022, 0.17), steel * 0.55, MetroKit.METAL, l * 0.6, 0.006)
	for i in 6:
		k.box(Vector3(-0.31, 0.022, -0.13 + 0.05 * i), Vector3(0.05, 0.028, -0.115 + 0.05 * i), black, MetroKit.PAINT, 0.02)
	k.soft(Vector3(0.12, 0.022, -0.12), Vector3(0.27, 0.050, 0.12), black * 1.5, MetroKit.PAINT, l * 0.5, 0.008)
	for i in 5:
		k.box(Vector3(0.13, 0.050, -0.10 + 0.045 * i), Vector3(0.26, 0.054, -0.085 + 0.045 * i), steel * 0.7, MetroKit.METAL, l * 0.5)
	k.at = Transform3D.IDENTITY
	# Vents that keep the windshield clear.
	var z := FRONT + 0.10
	for i in 40:
		var x := -1.24 + i * 0.0636
		k.quad(Vector3(x, FLOOR + 0.8305, z + 0.035), Vector3(x + 0.048, FLOOR + 0.8305, z + 0.035), Vector3(x + 0.048, FLOOR + 0.8305, z + 0.095), Vector3(x, FLOOR + 0.8305, z + 0.095), black, MetroKit.PAINT, 0.0, Vector3.UP)
	# A rubber mat on the desk, and a paper cup that has gone cold on it.
	k.soft(Vector3(0.40, FLOOR + 0.740, -8.36), Vector3(0.70, FLOOR + 0.744, -8.13), black * 1.8, MetroKit.PAINT, l * 0.8, 0.002)
	k.turned(Vector3(0.50, FLOOR + 0.744, -8.24), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.028, 0.0), Vector2(0.038, 0.092), Vector2(0.041, 0.094), Vector2(0.041, 0.100), Vector2(0.034, 0.104), Vector2(0.0, 0.104)], MetroFit.PAPER, MetroKit.PAINT, l * 1.3, 18)
	k.turned(Vector3(0.50, FLOOR + 0.770, -8.24), Vector3.UP, [Vector2(0.0315, 0.0), Vector2(0.0365, 0.042)], Color(0.20, 0.10, 0.045), MetroKit.PAINT, l * 1.2, 18)
	# The lamp over the run sheet.
	var foot := Vector3(1.24, FLOOR + 0.74, -8.58)
	k.turned(foot, Vector3.UP, [Vector2(0.030, 0.0), Vector2(0.028, 0.012), Vector2(0.010, 0.020)], black * 2.0, MetroKit.PAINT, l, 12)
	k.pipe([foot + Vector3(0, 0.015, 0), foot + Vector3(0, 0.22, 0.0), foot + Vector3(-0.03, 0.30, 0.05), foot + Vector3(-0.08, 0.33, 0.11)], 0.006, steel, MetroKit.METAL, l, 8)
	k.turned(foot + Vector3(-0.08, 0.335, 0.11), Vector3(-0.25, -1.0, 0.25), [Vector2(0.0, -0.01), Vector2(0.018, -0.005), Vector2(0.036, 0.045), Vector2(0.032, 0.045), Vector2(0.0, 0.020)], black * 2.0, MetroKit.PAINT, l, 14)
	# Screws in the frame of the panel, a maker's plate and a strip with a name.
	k.at = panel()
	for x: float in [-0.3975, 0.3975]:
		for y: float in [0.03, 0.17, 0.31]:
			k.disc(Vector3(x, y, 0.0125), Vector3.BACK, 0.0055, steel * 1.2, MetroKit.METAL, l * 1.3, 8)
	k.text(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.001, 0.0125)), "TRAIN CONTROL", 0.0085, Color(0.7, 0.72, 0.74), 0.3)
	k.at = screen()
	k.text(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.175, 0.0125)), "PLATFORM", 0.0095, Color(0.6, 0.62, 0.64), 0.25)
	k.at = handle()
	for x: float in [-0.063, 0.088]:
		for y: float in [-0.018, 0.213]:
			k.disc(Vector3(x, y, 0.001), Vector3.BACK, 0.005, steel, MetroKit.METAL, l * 1.3, 8)
	k.at = Transform3D.IDENTITY
	k.level = MetroKit.ALL


static func _ring(k: MetroKit, at: Vector3, r: float, col: Color, l: float) -> void:
	k.bar(at, at + Vector3(0, 0, 0.008), r, col, MetroKit.METAL, l, 16)
	k.disc(at + Vector3(0, 0, 0.008), Vector3.BACK, r, col, MetroKit.METAL, l, 16)


## Where the needle points at a speed: from the lower left round to the lower right.
static func _angle(mph: float) -> float:
	return deg_to_rad(225.0 - 270.0 * clampf(mph / TOP, 0.0, 1.05))


# ---------------------------------------------------------------- what moves, shows and can be worked

static func make(c: MetroCars, e: int, root: Node3D) -> MetroCab:
	var n := MetroCab.new()
	n.cars = c
	n.end = e
	root.add_child(n)
	n._build()
	return n


static func _part(id: String, how: Callable) -> ArrayMesh:
	if not _parts.has(id):
		var k := MetroKit.new()
		how.call(k)
		_parts[id] = k.mesh()
	return _parts[id]


static func _look(col: Color, power: float) -> StandardMaterial3D:
	var id := "%s %.1f" % [col.to_html(), power]
	if not _looks.has(id):
		_looks[id] = MetroKit.glow(col, power)
	return _looks[id]


func _frame(at: Transform3D) -> Node3D:
	var n := Node3D.new()
	n.transform = at
	add_child(n)
	return n


## Words on a panel, seen from the seat and not from outside.
static func _say(on: Node3D, text: String, x: float, y: float, h: float, col := WHITE, side := HORIZONTAL_ALIGNMENT_CENTER) -> Label3D:
	var l := MetroKit.words(on, text, Vector3(x, y, 0.005), h, col)
	l.horizontal_alignment = side
	l.visibility_range_end = 3.6
	return l


## Lines this far from each other.
static func _spread(l: Label3D, pitch: float) -> void:
	l.line_spacing = pitch / l.pixel_size - l.font.get_height(l.font_size)


func _build() -> void:
	var m := cars.metro
	var p := _frame(panel())
	for i in range(0, int(TOP) + 1, 10):
		var a := _angle(i)
		_say(p, str(i), -0.225 + 0.089 * cos(a), 0.168 + 0.089 * sin(a), 0.017)
	_say(p, "mph", -0.225, 0.058, 0.014, DIM)
	_speed = _say(p, "", -0.225, 0.092, 0.034)
	_needle = MetroKit.node(p, _part("needle", func(k: MetroKit) -> void:
		k.quad(Vector3(-0.02, -0.004, 0.0), Vector3(0.106, -0.0012, 0.0), Vector3(0.106, 0.0012, 0.0), Vector3(-0.02, 0.004, 0.0), Color(1.0, 0.30, 0.02), MetroKit.PAINT, 0.95, Vector3.BACK)
		k.disc(Vector3(0, 0, 0.001), Vector3.BACK, 0.013, Color(0.02, 0.02, 0.02), MetroKit.PAINT, 0.2, 14)), Vector3(-0.225, 0.168, 0.008))
	_mark = MetroKit.node(p, _part("mark", func(k: MetroKit) -> void:
		k.quad(Vector3(0.118, 0.0, 0.0), Vector3(0.136, -0.009, 0.0), Vector3(0.136, 0.009, 0.0), Vector3(0.118, 0.0, 0.0), Color.WHITE, MetroKit.PAINT, 0.9, Vector3.BACK)), Vector3(-0.225, 0.168, 0.006))
	_say(p, "NEXT STOP", -0.065, 0.302, 0.013, DIM, HORIZONTAL_ALIGNMENT_LEFT)
	_far = _say(p, "", 0.372, 0.302, 0.017, WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_next = _say(p, "", -0.065, 0.271, 0.024, AMBER, HORIZONTAL_ALIGNMENT_LEFT)
	_say(p, "LIMIT", -0.065, 0.222, 0.017, DIM, HORIZONTAL_ALIGNMENT_LEFT)
	_limit = _say(p, "", 0.372, 0.222, 0.030, GREEN, HORIZONTAL_ALIGNMENT_RIGHT)
	var names := _say(p, "HANDLE\nBRAKE AIR\nTHIRD RAIL", -0.065, 0.146, 0.017, DIM, HORIZONTAL_ALIGNMENT_LEFT)
	_spread(names, 0.033)
	_rows = _say(p, "", 0.372, 0.146, 0.020, WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_spread(_rows, 0.033)
	_lamp = MetroKit.node(p, _part("lamp", func(k: MetroKit) -> void: k.box(Vector3(-0.065, 0.024, 0.001), Vector3(0.372, 0.076, 0.003), Color.WHITE, MetroKit.PAINT, 0.6)))
	_doors = _say(p, "", 0.1535, 0.050, 0.024, Color(0.01, 0.015, 0.01))
	# Switches on both sides of it.
	var q := _frame(right())
	for t: Array in [[-0.195, "KEY"], [-0.07, "LIGHTS"], [0.06, "BRAKE\nTEST"], [0.195, "RIGHT\nDOORS"]]:
		_spread(_say(q, t[1], t[0], 0.168, 0.0175), 0.026)
	_key = MetroKit.node(q, _part("key", func(k: MetroKit) -> void:
		k.box(Vector3(-0.005, -0.012, 0.0), Vector3(0.005, 0.012, 0.03), Color(0.55, 0.56, 0.57), MetroKit.METAL, 0.3)
		k.box(Vector3(-0.007, -0.024, 0.03), Vector3(0.007, 0.024, 0.062), Color(0.85, 0.28, 0.02), MetroKit.PAINT, 0.35)), Vector3(-0.195, 0.085, 0.008))
	_knob = MetroKit.node(q, _part("knob", func(k: MetroKit) -> void:
		k.bar(Vector3.ZERO, Vector3(0, 0, 0.016), 0.022, Color(0.02, 0.02, 0.022), MetroKit.PAINT, 0.2, 16)
		k.disc(Vector3(0, 0, 0.016), Vector3.BACK, 0.022, Color(0.03, 0.03, 0.032), MetroKit.PAINT, 0.2, 16)
		k.box(Vector3(-0.005, -0.021, 0.016), Vector3(0.005, 0.021, 0.026), Color(0.05, 0.05, 0.055), MetroKit.PAINT, 0.2)
		k.box(Vector3(-0.0015, 0.004, 0.026), Vector3(0.0015, 0.020, 0.0265), Color.WHITE, MetroKit.PAINT, 0.8)), Vector3(-0.07, 0.085, 0.008))
	MetroKit.node(q, _part("push", func(k: MetroKit) -> void:
		k.bar(Vector3.ZERO, Vector3(0, 0, 0.012), 0.023, Color(0.03, 0.12, 0.55), MetroKit.PAINT, 0.5, 16)
		k.disc(Vector3(0, 0, 0.012), Vector3.BACK, 0.023, Color(0.04, 0.17, 0.75), MetroKit.PAINT, 0.6, 16)), Vector3(0.06, 0.085, 0.008))
	var o := _frame(left())
	_spread(_say(o, "LEFT\nDOORS", -0.005, 0.160, 0.0175), 0.026)
	for t: Array in [[o, -0.005], [q, 0.195]]:
		_buttons.append(MetroKit.node(t[0], _part("button", func(k: MetroKit) -> void: k.box(Vector3(-0.031, -0.031, 0.0), Vector3(0.031, 0.031, 0.014), Color.WHITE, MetroKit.PAINT, 0.5)), Vector3(t[1], 0.085, 0.008)))
	# The handle.
	var h := _frame(handle())
	for t: Array in [["POWER", 0.176], ["COAST", 0.108], ["BRAKE", 0.040]]:
		_say(h, t[0], 0.057, t[1], 0.016)
	_lever = MetroKit.node(h, _part("lever", func(k: MetroKit) -> void:
		k.bar(Vector3(0, 0, -0.01), Vector3(0, 0, 0.12), 0.010, Color(0.6, 0.61, 0.62), MetroKit.METAL, 0.3, 10)
		k.bar(Vector3(-0.052, 0, 0.13), Vector3(0.052, 0, 0.13), 0.021, Color(0.025, 0.025, 0.028), MetroKit.PAINT, 0.2, 14)
		for x: float in [-0.052, 0.052]:
			k.disc(Vector3(x, 0, 0.13), Vector3(signf(x), 0, 0), 0.021, Color(0.5, 0.51, 0.52), MetroKit.METAL, 0.3, 14)), Vector3(-0.03, 0.108 - 0.082, 0.0))
	# The picture of the platform.
	var s := _frame(screen())
	_picture = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.47, 0.27)
	_picture.mesh = quad
	_picture.position = Vector3(0, 0.03, 0.003)
	_picture.visible = false
	s.add_child(_picture)
	_seen = _say(s, "", 0.0, -0.135, 0.028, GREEN)
	var w := _frame(paper())
	_say(w, "RUN SHEET", 0.0, 0.200, 0.012, Color(0.08, 0.08, 0.10))
	_sheet = _say(w, "", -0.076, 0.105, 0.0095, Color(0.08, 0.08, 0.10), HORIZONTAL_ALIGNMENT_LEFT)
	_spread(_sheet, 0.0165)
	for u: Array in [
			["seat", Vector3(-0.46, FLOOR + 0.62, -7.58), Vector3(0.56, 0.5, 0.56)],
			["handle", handle() * Vector3(-0.03, 0.09, 0.09), Vector3(0.14, 0.18, 0.20)],
			["left", left() * Vector3(-0.005, 0.085, 0.01), Vector3(0.12, 0.12, 0.10)],
			["key", right() * Vector3(-0.195, 0.085, 0.02), Vector3(0.10, 0.12, 0.12)],
			["lights", right() * Vector3(-0.07, 0.085, 0.01), Vector3(0.10, 0.12, 0.10)],
			["test", right() * Vector3(0.06, 0.085, 0.01), Vector3(0.10, 0.12, 0.10)],
			["right", right() * Vector3(0.195, 0.085, 0.01), Vector3(0.11, 0.12, 0.10)],
			["monitor", screen().origin, Vector3(0.42, 0.36, 0.22)],
			["radio", Vector3(0.77, FLOOR + 0.85, -8.46), Vector3(0.12, 0.24, 0.12)],
			["speaker", Vector3(-1.20, FLOOR + 0.96, -8.62), Vector3(0.12, 0.28, 0.16)],
			["sheet", paper() * Vector3(0, 0.11, 0.01), Vector3(0.24, 0.16, 0.24)]]:
		var b := Usable.make(self, u[1], u[2], m.says.bind(cars, end, u[0]), m.uses.bind(cars, end, u[0]), m.does.bind(cars, end, u[0]))
		b.reach = 2.2
		use[u[0]] = b


# ---------------------------------------------------------------- what it shows

## Every frame while somebody sits here: what moves.
func live(delta: float) -> void:
	var t := cars.train
	var on := cars.metro.key_in(t) and end == 0
	var k := 1.0 - exp(-delta * 14.0)
	var mph := t.v / MetroNet.MPH if on else 0.0
	_needle.rotation.z = lerp_angle(_needle.rotation.z, _angle(mph), k) if absf(angle_difference(_needle.rotation.z, _angle(mph))) > 0.0005 else _needle.rotation.z
	_lever.position.y = lerpf(_lever.position.y, 0.108 + 0.0205 * ((-4.4 if t.emergency else float(t.notch)) if end == 0 else -4.0), k)
	_lever.rotation.x = (0.108 - _lever.position.y) * 1.6
	if on and roundi(mph) != _mph:
		_mph = roundi(mph)
		_speed.text = str(_mph)
	_film(delta)


## Four times a second: the words and lamps.
func show_() -> void:
	var m := cars.metro
	var t := cars.train
	var on := m.key_in(t) and end == 0
	_key.visible = on
	_knob.rotation.z = -0.8 if on and m.lights_on(t) else 0.8
	_mark.visible = on
	_lamp.visible = on
	for i in 2:
		_buttons[i].material_override = _look(Color(0.12, 0.13, 0.13), 0.0) if not on else (_look(AMBER, 0.8) if t.open[i] else _look(Color(0.1, 0.8, 0.3), 0.4))
	if not on:
		_mph = -1
		for l: Label3D in [_speed, _limit, _rows, _next, _far, _doors, _seen]:
			l.text = ""
		_picture.visible = false
		return
	var bad := t.over > 0.0 or t.penalty or t.tripped != ""
	_mark.rotation.z = _angle(t.code)
	_mark.material_override = _look(RED if bad else GREEN, 1.4)
	_limit.text = "TRIPPED" if t.tripped != "" else "%d mph" % int(t.code)
	_limit.modulate = RED if bad else GREEN
	_speed.modulate = RED if bad else WHITE
	_rows.text = "%s\n%d psi\n%s" % [MetroCars.handle(t).replace("BRAKES ON", "OVERSPEED"), roundi(cars.psi()), "OFF" if t.dead else ("300 V" if t.brown else "600 V")]
	_doors.text = "DOORS CLOSED" if t.shut() else ("%s OPEN" % ("DOOR" if not t.stuck.is_empty() else ("LEFT DOORS" if t.open[0] or t.doors[0] > 0.0 else "RIGHT DOORS")))
	_lamp.material_override = _look(GREEN if t.shut() else AMBER, 0.35)
	var s := t.next_stop()
	# Once it pulls out the platform behind is done with, as on the job card.
	if t.state != "stop" and t.trip.has("i") and not t.path.stops.is_empty():
		s = t.path.stops[mini(t.trip.i, t.path.stops.size() - 1)]
	if s.is_empty() or t.state == "yard":
		_next.text = "Yard" if t.state == "yard" else ""
		_far.text = ""
	else:
		var there: bool = t.at_stop() == s and t.v < 0.1
		_next.text = m.net.stations[s.id].name
		var d: float = s.x - t.x
		_far.text = "at the platform" if there else ("%d ft" % maxi(0, roundi(d * 3.281)) if d < 300.0 else "%.1f mi" % (d / 1609.34))
	var said := m.driver.camera_words(t) if m.driver else ["", false]
	_seen.text = said[0]
	_seen.modulate = AMBER if said[1] else GREEN
	_sheet.text = m.driver.sheet_words(t) if m.driver else ""


## The cameras on the platform draw the station a second time: small, a few times a second, and only while the train stands there.
func _film(delta: float) -> void:
	var m := cars.metro
	var t := cars.train
	var on := end == 0 and t.v == 0.0 and t.state != "yard" and m.key_in(t) and not t.at_stop().is_empty()
	_picture.visible = on and _port != null
	if not on:
		return
	if _port == null:
		_port = SubViewport.new()
		_port.size = Vector2i(376, 216)
		_port.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(_port)
		_cam = Camera3D.new()
		_cam.fov = 58.0
		_cam.far = 130.0
		_port.add_child(_cam)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = _port.get_texture()
		_picture.material_override = mat
	_t -= delta
	if _t > 0.0 or not m.facing(0.35):
		return
	_t = 1.0 / HZ
	var side := 1.0 if t.at_stop().side > 0 else -1.0
	var head := cars.cars[0].global_transform
	var from := head * Vector3(side * (MetroCars.WIDE + 1.05), 3.35, -6.2)
	_cam.look_at_from_position(from, head * Vector3(side * (MetroCars.WIDE + 0.15), 1.5, 14.0), Vector3.UP)
	_port.render_target_update_mode = SubViewport.UPDATE_ONCE
