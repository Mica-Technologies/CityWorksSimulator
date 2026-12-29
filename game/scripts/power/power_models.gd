class_name PowerModels
extends RefCounted
## The things a power job puts into the street: what has broken, what the crew hangs, and what is inside a
## cabinet or a vault once it is open. Each builds into a kit about its own place, front to -Z.


static func _box(k: Dictionary, m: String, at: Vector3, half: Vector3, turn := Basis.IDENTITY) -> void:
	Hardware.box(k, m, Transform3D(turn, at), half)


static func _rod(k: Dictionary, m: String, a: Vector3, b: Vector3, r: float, n := 10) -> void:
	Hardware.tube(k, m, [a, b], [r, r], n)


## A cutout: shut, with its tube hanging down, or with no tube.
static func cutout(k: Dictionary, shut: bool, bare := false) -> void:
	_box(k, "galv", Vector3(0, 0, 0.12), Vector3(0.02, 0.02, 0.12))
	Hardware.tube(k, "w_brown", [Vector3(0, -0.17, 0.05), Vector3(0, 0.17, -0.03)], [0.045, 0.045], 12)
	for t: float in [-0.1, 0.0, 0.1]:
		Hardware.tube(k, "w_brown", [Vector3(0, t - 0.012, 0.01 - t * 0.24), Vector3(0, t + 0.012, 0.01 - t * 0.24)], [0.066, 0.066], 12)
	_box(k, "copper", Vector3(0, 0.17, -0.085), Vector3(0.02, 0.02, 0.085))
	_box(k, "copper", Vector3(0, -0.19, -0.005), Vector3(0.02, 0.02, 0.075))
	if bare:
		return
	if shut:
		_rod(k, "ivory", Vector3(0, -0.19, -0.06), Vector3(0, 0.17, -0.15), 0.015)
		Hardware.tube(k, "copper", [Vector3(0, 0.13, -0.17), Vector3(0, 0.16, -0.20), Vector3(0, 0.19, -0.17)], [0.006, 0.006, 0.006], 6)
	else:
		_rod(k, "ivory", Vector3(0, -0.20, -0.07), Vector3(0, -0.57, -0.11), 0.015)
		_rod(k, "dull", Vector3(0, -0.56, -0.11), Vector3(0, -0.59, -0.112), 0.017)


## A pole's transformer. `swollen` has let its oil out.
static func can(k: Dictionary, r: float, h: float, swollen := false) -> void:
	var w := r * (1.12 if swollen else 1.0)
	Hardware.tube(k, "conduit", [Vector3(0, 0, 0), Vector3(0, h * 0.5, 0), Vector3(0, h, 0), Vector3(0, h + 0.05, 0)], [r, w, r, r * 0.86], 18)
	Hardware.tube(k, "w_brown", [Vector3(0, h + 0.04, 0), Vector3(0, h + 0.3, 0)], [0.05, 0.03], 10)
	for y: float in [0.10, 0.16, 0.22]:
		Hardware.tube(k, "w_brown", [Vector3(0, h + y, 0), Vector3(0, h + y + 0.02, 0)], [0.062, 0.05], 10)
	for z: float in [-0.09, 0.0, 0.09]:
		_rod(k, "w_brown", Vector3(r - 0.02, h - 0.16, z), Vector3(r + 0.09, h - 0.16, z), 0.022, 8)
	_box(k, "white", Vector3(0, h * 0.55, -w - 0.001), Vector3(0.05, 0.035, 0.004))
	if swollen:
		for q: Array in [[-0.08, 0.7], [0.03, 0.95], [0.11, 0.5]]:
			_box(k, "dull", Vector3(q[0], h * 0.62 - q[1] * 0.4, -w * 0.995 - 0.002), Vector3(0.018, q[1] * 0.4, 0.003))


static func guard(k: Dictionary) -> void:
	Hardware.tube(k, "charcoal", [Vector3(0, 0, 0), Vector3(0, 0.05, 0), Vector3(0, 0.17, 0)], [0.12, 0.13, 0.05], 14)


static func squirrel(k: Dictionary) -> void:
	Hardware.tube(k, "w_brown", [Vector3(-0.10, 0.03, 0), Vector3(-0.04, 0.045, 0), Vector3(0.05, 0.04, 0), Vector3(0.10, 0.03, 0)], [0.02, 0.04, 0.035, 0.02], 10)
	Hardware.tube(k, "w_brown", [Vector3(0.10, 0.035, 0), Vector3(0.15, 0.035, 0.01), Vector3(0.18, 0.03, 0.015)], [0.025, 0.024, 0.008], 8)
	Hardware.tube(k, "charcoal", [Vector3(-0.10, 0.03, 0), Vector3(-0.17, 0.05, 0.05), Vector3(-0.25, 0.04, 0.04)], [0.02, 0.045, 0.02], 8)


## A limb caught in the wires: torn off at its thick end, forked, and still in leaf.
static func limb(k: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var line := [Vector3(-2.2, 0.5, 0.3), Vector3(-0.8, 0.12, 0.1), Vector3(0.6, 0.08, -0.1), Vector3(2.1, -0.5, -0.4)]
	_bough(k, line, 0.09, 0.02, 16, 14, r)
	# Where it tore: pale wood in splinters round a hollow.
	var way: Vector3 = (line[1] - line[0]).normalized()
	var side := way.cross(Vector3.UP).normalized()
	var up := side.cross(way)
	Coachwork.lathe(k, "ivory", line[0], -way, [[0.084, 0.002], [0.05, 0.012], [0.0, 0.004]], 14)
	for i in 13:
		var a := TAU * i / 13.0 + r.randf() * 0.3
		var foot: Vector3 = line[0] + (side * cos(a) + up * sin(a)) * r.randf_range(0.035, 0.078) + way * 0.03
		Hardware.tube(k, "ivory", [foot, foot - way * r.randf_range(0.06, 0.20)], [0.015, 0.001], 5)
	for q: Array in [[0.30, 1.9, 0.85, 0.030], [0.44, -1.2, 1.00, 0.040], [0.58, 0.5, 1.15, 0.036], [0.68, 2.7, 0.95, 0.030], [0.78, -0.6, 0.85, 0.024], [0.88, 1.6, 0.65, 0.018]]:
		var from := _on_line(line, q[0])
		var ahead := (_on_line(line, float(q[0]) + 0.02) - from).normalized()
		var out := ahead.rotated(ahead.cross(Vector3.UP).normalized(), 0.85).rotated(ahead, q[1])
		_twigs(k, from, out, q[2], q[3], true, r)
	_twigs(k, line[3], (line[3] - line[2]).normalized(), 0.55, 0.018, true, r)


## A place along a smooth line through points, from 0 at its start to 1 at its end.
static func _on_line(p: Array, t: float) -> Vector3:
	var n := p.size() - 1
	var u := clampf(t, 0.0, 1.0) * n
	var i := mini(int(u), n - 1)
	var a: Vector3 = p[i]
	var b: Vector3 = p[i + 1]
	return a.cubic_interpolate(b, p[maxi(i - 1, 0)], p[mini(i + 2, n)], u - i)


## Wood that thins along a line, with the swellings it has where it once forked.
static func _bough(k: Dictionary, line: Array, r0: float, r1: float, n: int, sides: int, r: RandomNumberGenerator) -> void:
	var pts := []
	var rs := []
	for i in n + 1:
		var t := float(i) / n
		pts.append(_on_line(line, t))
		rs.append(lerpf(r0, r1, pow(t, 0.9)) * (1.0 + r.randf_range(-0.07, 0.09)))
	Hardware.tube(k, "bark", pts, rs, sides)


## A branch from `from`, the smaller ones on it, and leaves on the last of them.
static func _twigs(k: Dictionary, from: Vector3, way: Vector3, l: float, thick: float, forks: bool, r: RandomNumberGenerator) -> void:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
	var bend := (side * r.randf_range(-0.22, 0.22) + Vector3.DOWN * r.randf_range(0.05, 0.25)) * l
	var line := [from, from + way * l * 0.5 + bend * 0.25, from + way * l + bend]
	# It is widest in the crook.
	Hardware.tube(k, "bark", [from - way * thick, from + way * thick * 1.5], [thick * 1.5, thick], 8)
	_bough(k, line, thick, 0.004, 7, 8 if forks else 6, r)
	for i in (5 if forks else 0):
		var t := 0.32 + 0.15 * i
		var out := way.rotated(side, (0.75 if i % 2 else -0.75) + r.randf_range(-0.2, 0.2)).rotated(way, r.randf() * TAU)
		_twigs(k, _on_line(line, t), out.normalized(), l * r.randf_range(0.34, 0.46), thick * 0.36, false, r)
	for i in (3 if forks else 7):
		var t := 1.0 - i * (0.05 if forks else 0.12)
		var at := _on_line(line, t)
		var out := way.rotated(side, 0.0 if i == 0 else (0.9 if i % 2 else -0.9)).rotated(way, r.randf() * TAU)
		_leaf(k, at, (out + Vector3.DOWN * 0.45).normalized(), r.randf_range(0.075, 0.115), r.randf() * TAU)


## One leaf on its stalk: folded along its rib, and seen from both sides.
static func _leaf(k: Dictionary, at: Vector3, way: Vector3, l: float, roll: float) -> void:
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized().rotated(way, roll)
	var up := side.cross(way)
	var foot := at + way * l * 0.28
	var tip := foot + way * l - up * l * 0.16
	Vehicles.quad(k, "leaf", at - side * 0.0012, at + side * 0.0012, foot + side * 0.0012, foot - side * 0.0012)
	Vehicles.quad(k, "leaf", at + side * 0.0012, at - side * 0.0012, foot - side * 0.0012, foot + side * 0.0012)
	for s: float in [-1.0, 1.0]:
		var a := foot + way * l * 0.28 + side * s * l * 0.30 + up * l * 0.10
		var b := foot + way * l * 0.66 + side * s * l * 0.22 + up * l * 0.05
		Vehicles.quad(k, "leaf", foot, a, b, tip)
		Vehicles.quad(k, "leaf", tip, b, a, foot)


## A chalk ring or a painted mark on the ground.
static func paint(k: Dictionary) -> void:
	for t: float in [0.6, -0.6]:
		_box(k, "red", Vector3(0, 0.012, 0), Vector3(0.45, 0.004, 0.05), Basis(Vector3.UP, t))


## The red tag that says whose it is.
static func tag(k: Dictionary) -> void:
	_box(k, "red", Vector3(0, -0.08, 0), Vector3(0.045, 0.075, 0.002))
	_box(k, "white", Vector3(0, -0.10, -0.002), Vector3(0.036, 0.035, 0.002))
	_rod(k, "white", Vector3(0, 0, 0), Vector3(0, 0.05, 0.01), 0.003, 5)


static func padlock(k: Dictionary) -> void:
	_box(k, "red", Vector3(0, -0.03, 0), Vector3(0.022, 0.025, 0.011))
	Hardware.tube(k, "bare", [Vector3(-0.013, -0.005, 0), Vector3(-0.013, 0.02, 0), Vector3(0, 0.032, 0), Vector3(0.013, 0.02, 0), Vector3(0.013, -0.005, 0)], [0.004, 0.004, 0.004, 0.004, 0.004], 6)


## A ground clamp, and the cable down from it.
static func clamp_(k: Dictionary, drop: Vector3) -> void:
	_box(k, "bare", Vector3(0, 0, 0), Vector3(0.03, 0.06, 0.025))
	_rod(k, "bare", Vector3(0, -0.05, 0), Vector3(0, -0.16, 0), 0.012, 8)
	Hardware.tube(k, "yellow", [Vector3(0, -0.04, 0), Vector3(0.12, minf(-0.5, drop.y * 0.4), 0) + Vector3(drop.x, 0, drop.z) * 0.3, drop], [0.013, 0.013, 0.013], 8)


## A light's door hanging open under it, with what is inside.
static func open_head(k: Dictionary, amber: bool) -> void:
	_box(k, "conduit", Vector3(0, -0.20, -0.08), Vector3(0.12, 0.16, 0.012))
	if amber:
		_box(k, "charcoal", Vector3(0.09, -0.05, -0.30), Vector3(0.05, 0.04, 0.07))
		_rod(k, "white", Vector3(0.05, -0.075, -0.38), Vector3(0.05, -0.075, -0.54), 0.024, 10)
	else:
		_box(k, "white", Vector3(0.07, -0.045, -0.34), Vector3(0.06, 0.03, 0.13))
	for q: Array in [["black", -0.05], ["white", -0.02], ["green", 0.01]]:
		Hardware.tube(k, q[0], [Vector3(q[1] - 0.06, -0.02, -0.10), Vector3(q[1] * 1.6 - 0.07, -0.09, -0.24), Vector3(q[1], -0.05, -0.36)], [0.005, 0.005, 0.005], 6)


static func eye(k: Dictionary) -> void:
	Hardware.tube(k, "blue", [Vector3(0, 0, 0), Vector3(0, 0.075, 0), Vector3(0, 0.088, 0)], [0.044, 0.044, 0.03], 14)
	_box(k, "clear", Vector3(0, 0.045, -0.043), Vector3(0.018, 0.014, 0.004))


static func glove(k: Dictionary) -> void:
	Hardware.tube(k, "w_orange", [Vector3(0, -0.02, 0), Vector3(0, 0.06, 0), Vector3(0, 0.11, 0)], [0.062, 0.066, 0.03], 12)


## The open handhole of a steel pole: the wires, the fuse holder, and what the mice left.
static func handhole(k: Dictionary, nest: bool) -> void:
	_box(k, "dull", Vector3(0, 0.87, -0.088), Vector3(0.05, 0.125, 0.006))
	_rod(k, "charcoal", Vector3(-0.015, 0.80, -0.105), Vector3(-0.015, 0.94, -0.105), 0.014, 10)
	Hardware.tube(k, "black", [Vector3(-0.015, 0.94, -0.105), Vector3(0.0, 1.0, -0.10), Vector3(0.02, 0.98, -0.085)], [0.005, 0.005, 0.005], 6)
	Hardware.tube(k, "white", [Vector3(0.025, 0.75, -0.095), Vector3(0.03, 0.88, -0.115), Vector3(0.02, 1.0, -0.09)], [0.005, 0.005, 0.005], 6)
	if nest:
		_rod(k, "copper", Vector3(0.028, 0.83, -0.114), Vector3(0.03, 0.88, -0.116), 0.003, 5)
		for i in 26:
			var a := float(hash(i * 13) % 628) / 100.0
			_rod(k, "ivory", Vector3(cos(a) * 0.035, 0.765 + sin(a * 3.0) * 0.012, -0.105), Vector3(-sin(a) * 0.035, 0.77 + cos(a * 2.0) * 0.012, -0.10), 0.0022, 4)


static func splice(k: Dictionary) -> void:
	_rod(k, "blue", Vector3(0.029, 0.82, -0.115), Vector3(0.03, 0.90, -0.117), 0.010, 8)


## A steel light pole lying where it fell, along +X.
static func fallen_light(k: Dictionary, globe: bool) -> void:
	if globe:
		Hardware.tube(k, "black", [Vector3(0.3, 0.14, 0), Vector3(0.7, 0.13, 0), Vector3(1.1, 0.10, 0), Vector3(3.6, 0.10, 0.1), Vector3(3.75, 0.13, 0.1)], [0.22, 0.14, 0.085, 0.055, 0.12], 12)
		for i in 14:
			_box(k, "clear", Vector3(4.0 + float(hash(i) % 100) / 120.0, 0.02, float(hash(i * 7) % 100) / 100.0 - 0.4), Vector3(0.05, 0.004, 0.035), Basis(Vector3.UP, i * 1.3))
	else:
		Hardware.tube(k, "galv", [Vector3(0.3, 0.12, 0), Vector3(5, 0.10, 0.1), Vector3(9.1, 0.07, 0.15)], [0.10, 0.08, 0.055], 12)
		Hardware.tube(k, "galv", [Vector3(8.7, 0.08, 0.15), Vector3(9.2, 0.5, 0.9), Vector3(9.35, 0.35, 2.2)], [0.035, 0.03, 0.03], 8)
		_box(k, "conduit", Vector3(9.36, 0.25, 2.5), Vector3(0.14, 0.05, 0.3))


static func bare_wires(k: Dictionary) -> void:
	for q: Array in [["black", -0.03, 0.30], ["white", 0.01, 0.36], ["green", 0.05, 0.26]]:
		Hardware.tube(k, q[0], [Vector3(q[1], 0, 0), Vector3(q[1] * 1.5, q[2] * 0.7, 0.02), Vector3(q[1] * 3.0, q[2], 0.05)], [0.006, 0.006, 0.006], 6)
		_rod(k, "copper", Vector3(q[1] * 3.0, q[2], 0.05), Vector3(q[1] * 3.4, q[2] + 0.03, 0.055), 0.004, 5)
	for i in 4:
		_rod(k, "bare", Vector3(0.12 * (1 if i % 2 else -1), 0, 0.12 * (1 if i < 2 else -1)), Vector3(0.12 * (1 if i % 2 else -1), 0.07, 0.12 * (1 if i < 2 else -1)), 0.012, 8)


## A small steel box: the hand box in the sidewalk, or a lighting cabinet standing up.
static func hand_box(k: Dictionary, open: bool) -> void:
	_box(k, "concrete", Vector3(0, 0.0, 0), Vector3(0.36, 0.02, 0.26))
	if open:
		_box(k, "dull", Vector3(0, 0.022, 0), Vector3(0.28, 0.002, 0.18))
		_box(k, "charcoal", Vector3(0.0, 0.04, 0.46), Vector3(0.30, 0.02, 0.20))
		_rod(k, "charcoal", Vector3(-0.10, 0.035, -0.05), Vector3(0.05, 0.035, -0.05), 0.016, 10)
		Hardware.tube(k, "black", [Vector3(-0.25, 0.01, 0.05), Vector3(-0.16, 0.05, -0.03), Vector3(-0.10, 0.035, -0.05)], [0.008, 0.008, 0.008], 6)
		Hardware.tube(k, "black", [Vector3(0.05, 0.035, -0.05), Vector3(0.16, 0.05, 0.0), Vector3(0.25, 0.01, 0.07)], [0.008, 0.008, 0.008], 6)
	else:
		_box(k, "charcoal", Vector3(0, 0.026, 0), Vector3(0.29, 0.008, 0.19))


static func light_cabinet(k: Dictionary, open: bool) -> void:
	_box(k, "concrete", Vector3(0, 0.05, 0), Vector3(0.36, 0.05, 0.26))
	_box(k, "galv", Vector3(0, 0.70, 0.17), Vector3(0.30, 0.60, 0.012))
	for x: float in [-0.29, 0.29]:
		_box(k, "galv", Vector3(x, 0.70, 0.0), Vector3(0.012, 0.60, 0.18))
	_box(k, "galv", Vector3(0, 1.30, 0), Vector3(0.33, 0.015, 0.21))
	_box(k, "galv", Vector3(0, 0.11, 0), Vector3(0.30, 0.012, 0.18))
	if open:
		_box(k, "galv", Vector3(-0.56, 0.70, -0.27), Vector3(0.29, 0.59, 0.01), Basis(Vector3.UP, 0.75))
		_box(k, "white", Vector3(0, 0.72, 0.145), Vector3(0.26, 0.54, 0.006))
		_box(k, "charcoal", Vector3(-0.12, 0.95, 0.10), Vector3(0.07, 0.09, 0.04))
		_box(k, "dull", Vector3(0.12, 0.95, 0.11), Vector3(0.05, 0.10, 0.03))
		for x: float in [-0.16, -0.12, -0.08]:
			Hardware.tube(k, "black", [Vector3(x, 1.04, 0.09), Vector3(x, 1.16, 0.11), Vector3(0.12, 1.18, 0.12), Vector3(0.12, 1.05, 0.10)], [0.006, 0.006, 0.006, 0.006], 6)
			Hardware.tube(k, "red", [Vector3(x, 0.86, 0.09), Vector3(x, 0.45, 0.11), Vector3(x * 0.6, 0.14, 0.11)], [0.006, 0.006, 0.006], 6)
		_box(k, "charcoal", Vector3(0.12, 0.66, 0.12), Vector3(0.05, 0.05, 0.02))
		_rod(k, "red", Vector3(0.12, 0.66, 0.10), Vector3(0.12, 0.69, 0.085), 0.008, 8)
	else:
		_box(k, "galv", Vector3(0, 0.70, -0.185), Vector3(0.295, 0.59, 0.01))
		_box(k, "bare", Vector3(0.20, 0.70, -0.20), Vector3(0.015, 0.05, 0.01))


## The doors of a green cabinet, open, with the elbows on their bushings. `off` elbows stand parked beside.
## `lines_left`: the high side is on the left as one stands before it, and the house side on the right.
static func pad_open(k: Dictionary, three: bool, lines_left := false) -> void:
	var w := 0.88 if three else 0.44
	var sg := -1.0 if lines_left else 1.0
	var h := 1.2 if three else 0.72
	var z := -0.80 if three else -0.40
	for s: float in [-1.0, 1.0]:
		_box(k, "green", Vector3(s * (w + w * 0.42), 0.1 + h / 2.0, z - w * 0.24), Vector3(w * 0.48, h / 2.0, 0.012), Basis(Vector3.UP, s * 0.55))
	_box(k, "inner", Vector3(0, 0.1 + h / 2.0, z - 0.004), Vector3(w * 0.98, h / 2.0 - 0.01, 0.003))
	_box(k, "charcoal", Vector3(0, 0.1 + h / 2.0, z - 0.008), Vector3(0.006, h / 2.0 - 0.01, 0.003))
	for i in 3:
		_box(k, "copper", Vector3(sg * w * (0.25 + 0.25 * i), 0.1 + h * 0.62, z - 0.03), Vector3(0.035, 0.05, 0.03))
		Hardware.tube(k, "black", [Vector3(sg * w * (0.25 + 0.25 * i), 0.1 + h * 0.55, z - 0.05), Vector3(sg * w * (0.25 + 0.25 * i), 0.12, z - 0.04)], [0.018, 0.018], 8)


static func elbow(k: Dictionary, on: bool, down: float) -> void:
	var z := 0.0 if on else -0.05
	_rod(k, "red", Vector3(0, 0, 0), Vector3(0, 0, -0.05), 0.030, 12)
	Hardware.tube(k, "charcoal", [Vector3(0, 0, -0.02 + z), Vector3(0, 0, -0.13 + z), Vector3(0, -0.05, -0.16 + z), Vector3(0, -down, -0.06)], [0.034, 0.034, 0.030, 0.018], 10)
	Hardware.tube(k, "bare", [Vector3(-0.015, 0.02, -0.15 + z), Vector3(0, 0.02, -0.19 + z), Vector3(0.015, 0.02, -0.15 + z)], [0.004, 0.004, 0.004], 6)


static func flag(k: Dictionary, tripped: bool) -> void:
	_rod(k, "clear", Vector3(0, 0, 0), Vector3(0, 0, -0.05), 0.022, 12)
	_rod(k, "red" if tripped else "white", Vector3(0, 0, 0.0), Vector3(0, 0, -0.035), 0.016, 12)


static func thumper(k: Dictionary) -> void:
	_box(k, "w_orange", Vector3(0, 0.55, 0), Vector3(0.34, 0.35, 0.28))
	_box(k, "charcoal", Vector3(0, 0.75, -0.285), Vector3(0.26, 0.11, 0.008))
	Hardware.tube(k, "white", [Vector3(-0.1, 0.77, -0.295), Vector3(-0.1, 0.77, -0.30)], [0.07, 0.07], 18)
	_rod(k, "red", Vector3(0.13, 0.77, -0.29), Vector3(0.13, 0.77, -0.32), 0.025, 12)
	for x: float in [-0.36, 0.36]:
		Hardware.tube(k, "dull", [Vector3(x, 0.17, 0.12), Vector3(x + 0.05 * signf(x), 0.17, 0.12)], [0.17, 0.17], 16)
	Hardware.tube(k, "bare", [Vector3(-0.25, 0.9, 0.26), Vector3(-0.25, 1.05, 0.5), Vector3(0.25, 1.05, 0.5), Vector3(0.25, 0.9, 0.26)], [0.014, 0.014, 0.014, 0.014], 8)


static func blower(k: Dictionary) -> void:
	Hardware.tube(k, "yellow", [Vector3(-0.22, 0.28, 0), Vector3(0.22, 0.28, 0)], [0.26, 0.26], 20)
	Hardware.tube(k, "dull", [Vector3(0.23, 0.28, 0), Vector3(0.225, 0.28, 0)], [0.22, 0.22], 20)
	_box(k, "charcoal", Vector3(0, 0.03, 0), Vector3(0.24, 0.02, 0.2))
	Hardware.tube(k, "yellow", [Vector3(-0.2, 0.28, 0), Vector3(-0.6, 0.30, 0.1), Vector3(-1.0, 0.22, 0.35), Vector3(-1.2, -0.05, 0.6)], [0.12, 0.12, 0.12, 0.12], 14)


static func barrier(k: Dictionary) -> void:
	for x: float in [-1.6, 1.6]:
		for z: float in [-0.9, 0.9]:
			_rod(k, "yellow", Vector3(x, 0, z), Vector3(x, 1.05, z), 0.02, 8)
	for y: float in [0.5, 1.0]:
		for z: float in [-0.9, 0.9]:
			_rod(k, "yellow", Vector3(-1.6, y, z), Vector3(1.6, y, z), 0.015, 8)
		_rod(k, "yellow", Vector3(1.6, y, -0.9), Vector3(1.6, y, 0.9), 0.015, 8)


## The panel of a recloser with its door open.
static func recloser_panel(k: Dictionary) -> void:
	_box(k, "inner", Vector3(0, 0, -0.004), Vector3(0.23, 0.39, 0.004))
	_box(k, "conduit", Vector3(-0.42, 0, -0.16), Vector3(0.20, 0.39, 0.01), Basis(Vector3.UP, 0.8))
	_box(k, "dark", Vector3(0, 0.19, -0.012), Vector3(0.17, 0.10, 0.006))
	for i in 3:
		_box(k, ["red", "green", "yellow"][i], Vector3(-0.12 + i * 0.12, 0.02, -0.014), Vector3(0.03, 0.02, 0.008))
	_box(k, "charcoal", Vector3(0, -0.24, -0.05), Vector3(0.15, 0.09, 0.045))
	_rod(k, "red", Vector3(-0.09, -0.14, -0.05), Vector3(-0.09, -0.12, -0.05), 0.012, 8)
	_rod(k, "dull", Vector3(0.09, -0.14, -0.05), Vector3(0.09, -0.12, -0.05), 0.012, 8)


## A meter on the wall of a house, or its empty socket.
static func house_meter(k: Dictionary, in_: bool) -> void:
	_box(k, "conduit", Vector3(0, 1.45, 0), Vector3(0.13, 0.20, 0.06))
	_rod(k, "conduit", Vector3(0, 1.65, 0), Vector3(0, 3.0, 0.02), 0.03, 10)
	if in_:
		_rod(k, "white", Vector3(0, 1.48, -0.06), Vector3(0, 1.48, -0.10), 0.085, 20)
		_rod(k, "clear", Vector3(0, 1.48, -0.10), Vector3(0, 1.48, -0.17), 0.088, 20)
		_box(k, "dark", Vector3(0, 1.50, -0.102), Vector3(0.04, 0.015, 0.002))
	else:
		_rod(k, "dull", Vector3(0, 1.48, -0.06), Vector3(0, 1.48, -0.064), 0.085, 20)
		for x: float in [-0.035, 0.035]:
			for y: float in [1.44, 1.52]:
				_box(k, "copper", Vector3(x, y, -0.075), Vector3(0.006, 0.016, 0.012))


## A splice hanging from the house wires: burned, or new.
static func connector(k: Dictionary, good: bool) -> void:
	for i in 3:
		_rod(k, "dull" if good or i == 1 else "charcoal", Vector3(-0.05 + i * 0.05, -0.03 * i, -0.02), Vector3(0.05 + i * 0.05, -0.03 * i, -0.02), 0.016, 10)
	if not good:
		_rod(k, "w_brown", Vector3(-0.02, -0.03, -0.045), Vector3(0.06, -0.035, -0.045), 0.012, 8)
		Hardware.tube(k, "bare", [Vector3(0.05, -0.05, -0.04), Vector3(0.12, -0.12, -0.08), Vector3(0.13, -0.22, -0.07)], [0.007, 0.006, 0.004], 6)


## A wooden pole snapped by a car: the stump, and the top hung up in its wires and leaning on them.
static func broken_pole(k: Dictionary) -> void:
	var wood := "pole_dark" if SignalGear.west() else "pole"
	Hardware.tube(k, wood, [Vector3(0, -0.5, 0), Vector3(0, 0.75, 0), Vector3(0.03, 1.0, 0.02)], [0.165, 0.162, 0.06], 12)
	var lean := Basis(Vector3(0, 0, 1), -0.42) * Basis(Vector3(1, 0, 0), -0.12)
	var foot := Vector3(0.45, 0.55, -0.1)
	Hardware.tube(k, wood, [foot, foot + lean * Vector3(0, 0.5, 0), foot + lean * Vector3(0, 10.6, 0)], [0.05, 0.16, 0.11], 12)
	Hardware.box(k, wood, Transform3D(lean, foot + lean * Vector3(-0.17, 9.8, 0)), Vector3(0.055, 0.06, 1.2))
	for z: float in [-1.1, -0.45, 1.1]:
		Hardware.tube(k, "w_brown", [foot + lean * Vector3(-0.17, 9.86, z), foot + lean * Vector3(-0.17, 10.03, z)], [0.05, 0.035], 8)


## The vault: walls, a ladder up to the light, the transformer, the protector, cables on racks.
static func vault(k: Dictionary) -> void:
	for q: Array in [[Vector3(0, -0.1, 0), Vector3(3.1, 0.1, 1.6)], [Vector3(0, 3.1, 0), Vector3(3.1, 0.1, 1.6)], [Vector3(0, 1.5, 1.6), Vector3(3.1, 1.6, 0.1)], [Vector3(0, 1.5, -1.6), Vector3(3.1, 1.6, 0.1)], [Vector3(3.1, 1.5, 0), Vector3(0.1, 1.6, 1.6)], [Vector3(-3.1, 1.5, 0), Vector3(0.1, 1.6, 1.6)]]:
		_box(k, "concrete", q[0], q[1])
	# The network transformer.
	_box(k, "conduit", Vector3(1.5, 0.95, 0.85), Vector3(1.1, 0.75, 0.5))
	for i in 12:
		_box(k, "conduit", Vector3(0.55 + i * 0.17, 0.95, 0.27), Vector3(0.012, 0.6, 0.09))
	# The protector, bolted to its end.
	_box(k, "green", Vector3(-0.15, 1.15, 0.95), Vector3(0.48, 0.75, 0.40))
	_box(k, "charcoal", Vector3(-0.15, 1.15, 0.545), Vector3(0.40, 0.66, 0.008))
	_box(k, "clear", Vector3(-0.15, 1.40, 0.535), Vector3(0.18, 0.13, 0.006))
	for i in 4:
		Hardware.tube(k, "copper", [Vector3(-0.45 + i * 0.2, 1.9, 0.95), Vector3(-0.45 + i * 0.2, 2.5, 0.95), Vector3(-0.45 + i * 0.2, 2.62, 1.4)], [0.022, 0.022, 0.022], 8)
	for i in 3:
		Hardware.tube(k, "charcoal", [Vector3(-3.0, 1.2 + i * 0.5, 1.38), Vector3(-1.2, 1.15 + i * 0.5, 1.38), Vector3(-0.7, 2.62, 1.38), Vector3(3.0, 2.6, 1.38 - i * 0.1)], [0.04, 0.04, 0.04, 0.04], 10)
		for x: float in [-2.4, -1.5]:
			_box(k, "galv", Vector3(x, 1.12 + i * 0.5, 1.42), Vector3(0.03, 0.02, 0.1))
	for x: float in [-2.75, -2.35]:
		_rod(k, "yellow", Vector3(x, 0, -1.40), Vector3(x, 3.0, -1.40), 0.022, 8)
	for i in 9:
		_rod(k, "yellow", Vector3(-2.75, 0.3 + i * 0.3, -1.40), Vector3(-2.35, 0.3 + i * 0.3, -1.40), 0.014, 8)
	_box(k, "dark", Vector3(1.6, 0.008, -0.6), Vector3(0.9, 0.004, 0.45))
	_box(k, "charcoal", Vector3(2.4, 0.12, -1.1), Vector3(0.14, 0.12, 0.14))


static func gauge_panel(k: Dictionary) -> void:
	_box(k, "inner", Vector3(0.01, 0, 0), Vector3(0.004, 0.62, 0.47))
	for y: float in [0.25, -0.12]:
		_rod(k, "white", Vector3(0.015, y, -0.2), Vector3(0.04, y, -0.2), 0.11, 20)
		_box(k, "red", Vector3(0.043, y + 0.03, -0.17), Vector3(0.002, 0.045, 0.006), Basis(Vector3.RIGHT, 0.7))
	for i in 6:
		_box(k, "charcoal", Vector3(0.03, 0.35 - i * 0.12, 0.2), Vector3(0.02, 0.04, 0.05))


static func fan(k: Dictionary, good: bool) -> void:
	Hardware.tube(k, "bare" if good else "charcoal", [Vector3(0, 0, 0.0), Vector3(0, 0, -0.06)], [0.38, 0.38], 22)
	Hardware.tube(k, "dull", [Vector3(0, 0, -0.061), Vector3(0, 0, -0.064)], [0.34, 0.34], 22)
	for i in 5:
		_box(k, "conduit" if good else "w_brown", Basis(Vector3.BACK, i * TAU / 5.0) * Vector3(0, 0.18, 0) + Vector3(0, 0, -0.07), Vector3(0.07, 0.15, 0.004), Basis(Vector3.BACK, i * TAU / 5.0) * Basis(Vector3.UP, 0.4))
	_rod(k, "dull", Vector3(0, 0, -0.06), Vector3(0, 0, -0.09), 0.07, 12)
