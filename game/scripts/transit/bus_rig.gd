class_name BusRig
extends Node3D
## How a transit bus looks, inside and out: body, doors, ramp, seats, lamps and signs, all made in code. Nose to -Z,
## wheels on y = 0, doors on +X. `pose` moves the parts to where a BusSystems has them.

## Half length, axles, rear door, where the raised floor starts, rows of seats. Metres.
const SPEC := {
	"forty": {"name": "40-ft bus", "l": 6.1, "front": -3.35, "rear": 3.72, "door2": [0.75, 1.95], "step": 2.55, "left": [-0.75, 0.02, 0.79, 1.56], "right": [-0.75, 0.0], "back": [3.05, 3.82, 4.55], "kg": 12800.0},
	"thirty": {"name": "30-ft bus", "l": 4.7, "front": -1.95, "rear": 2.42, "door2": [-0.35, 0.85], "step": 1.3, "left": [-0.35, 0.42], "right": [], "back": [1.85, 2.62, 3.25], "kg": 9600.0},
}
const W := 1.28
const FLOOR := 0.40
const HIGH := 0.84
const BELT := 1.15
const TOP := 2.40
const COLORS := ["#e4e2da", "#0d5560", "#d99a2b"]    # body, skirt and stripe, unless the map says otherwise

var kind := "forty"
var q: Dictionary
var wheels: Array[Node3D] = []
var seats: Array[Dictionary] = []    # {at, yaw, seat, who}
var stands: Array[Dictionary] = []   # {at, yaw, who}
var bay := {}                        # where a wheelchair rides: {at, yaw, who}
var ramp: Node3D
var rack := Node3D.new()
var rack_out := 0.0                  # 1 when the bicycle rack is folded down
var lamps := {}
var entry := OmniLight3D.new()
var _leaves := []                    # [node, which door, which way it swings]
var _signs: Array[Label3D] = []
var _next: Label3D
var _bell: Label3D
var _wipers: Array[Node3D] = []
var _wet: MeshInstance3D              # rain on the windshield, there only while it falls
var _swept := 0.0                    # where the wipers are in their round, radians
var _inside: Array[OmniLight3D] = []


static func make(kind_: String) -> BusRig:
	var r := BusRig.new()
	r.kind = kind_
	r.q = SPEC[kind_]
	r._build()
	return r


func nose() -> float:
	return -float(q.l)


func front_door() -> Vector3:
	return Vector3(W, FLOOR, nose() + 0.97)


func rear_door() -> Vector3:
	return Vector3(W, FLOOR, (float(q.door2[0]) + float(q.door2[1])) / 2.0)


func farebox() -> Vector3:
	return Vector3(-0.12, FLOOR, nose() + 1.05)


func eye() -> Vector3:
	return Vector3(-0.74, 1.90, nose() + 1.41)


func floor_at(z: float) -> float:
	var s: float = q.step
	return FLOOR if z < s - 0.30 else ((FLOOR + HIGH) / 2.0 if z < s else HIGH)


# ---------------------------------------------------------------- building

func _side(s: Solid, k: float, z0: float, z1: float, axles: Array, what: String, y0: float, y1: float) -> void:
	# A side panel with the wheels cut out of it. A wheel that is taller than the panel cuts it in two.
	var r := 0.62
	var low := asin(clampf((y0 - 0.52) / r, -1.0, 1.0))
	var high := asin(clampf((y1 - 0.52) / r, -1.0, 1.0))
	var line := PackedVector2Array([Vector2(z0, y0)])
	for a: float in axles:
		if a < z0 or a > z1:
			continue
		for i in 13:
			line.append(_rim(a, r, lerpf(PI - low, PI - high, i / 12.0)))
		if y1 < 0.52 + r:
			line.append(Vector2(line[0].x, y1))
			_panel(s, k, line, what)
			line = PackedVector2Array()
		for i in 13:
			line.append(_rim(a, r, lerpf(high, low, i / 12.0)))
	line.append_array([Vector2(z1, y0), Vector2(z1, y1)])
	if line[0].y < y1 - 0.001:
		line.append(Vector2(line[0].x, y1))
	_panel(s, k, line, what)


func _rim(a: float, r: float, t: float) -> Vector2:
	return Vector2(a + cos(t) * r, 0.52 + sin(t) * r)


func _panel(s: Solid, k: float, line: PackedVector2Array, what: String) -> void:
	s.plate(line, k * (W - 0.045), k * W, what)


func _build() -> void:
	var l: float = q.l
	var n := -l
	var d1 := [n + 0.42, n + 1.52]
	var d2: Array = q.door2
	var ax := [float(q.front), float(q.rear)]
	var step: float = q.step
	var col: Array = Maps.livery("bus", COLORS)
	var body: String = col[0] + ":0.34:0.0:0.8"
	var skirt: String = col[1] + ":0.34:0.0:0.9"
	var stripe: String = col[2] + ":0.4:0.0:0.7"
	var s := Solid.new()
	var g := Solid.new()
	# Sides: the skirt, the panel under the windows, the posts, the header.
	for k: float in [-1.0, 1.0]:
		var gaps: Array = [[n + 0.06, l - 0.04]] if k < 0.0 else [[n + 0.06, d1[0]], [d1[1], d2[0]], [d2[1], l - 0.04]]
		for z: Array in gaps:
			_side(s, k, z[0], z[1], ax, skirt, 0.30, 0.86)
			_side(s, k, z[0], z[1], ax, body, 0.86, BELT)
			s.span(Vector3(k * (W + 0.001), 0.80, z[0]), Vector3(k * (W + 0.008), 0.87, z[1]), stripe, 0.0)
			var a: float = maxf(z[0], n + 0.30)
			var b: float = minf(z[1], l - 1.25)
			if b - a > 0.3:
				g.span(Vector3(k * (W - 0.030), BELT, a), Vector3(k * (W - 0.018), TOP, b), "screen", 0.0)
				var m := maxi(1, roundi((b - a) / 1.45))
				for i in m + 1:
					var x := lerpf(a, b, float(i) / m)
					s.span(Vector3(k * (W - 0.06), BELT, x - 0.035), Vector3(k * (W - 0.005), TOP, x + 0.035), "trim", 0.008)
				s.span(Vector3(k * (W - 0.05), 2.02, a), Vector3(k * (W - 0.008), 2.05, b), "trim", 0.0)
			if z[1] > l - 1.0:
				s.span(Vector3(k * (W - 0.045), BELT, maxf(b, z[0])), Vector3(k * W, TOP, z[1]), body, 0.0)
		s.span(Vector3(k * (W - 0.05), TOP - 0.03, n + 0.10), Vector3(k * W, TOP + 0.10, l - 0.05), body, 0.0)
	# Roof, with the air conditioning on it.
	s.box(Vector3(0, 2.72, 0), Vector3(W, 0.31, l - 0.03), body, 0.13, 1)
	s.box(Vector3(0, 3.10, 0.6), Vector3(0.82, 0.13, 1.35), "#cfcfca:0.5", 0.08)
	s.box(Vector3(0, 3.06, -l * 0.55), Vector3(0.30, 0.05, 0.30), "trim", 0.03)
	# The front: bumper, panel, windshield posts, the box for the sign.
	s.box(Vector3(0, 0.50, n + 0.02), Vector3(W, 0.17, 0.10), "trim", 0.07)
	s.box(Vector3(0, 0.90, n + 0.06), Vector3(W - 0.01, 0.27, 0.06), body, 0.05)
	s.span(Vector3(-W + 0.05, 1.10, n + 0.02), Vector3(W - 0.05, 1.17, n + 0.10), "trim", 0.02)
	s.box(Vector3(0, 2.62, n + 0.10), Vector3(W - 0.02, 0.24, 0.10), "trim", 0.06)
	for x: float in [-W + 0.06, 0.0, W - 0.06]:
		s.span(Vector3(x - (0.05 if x != 0.0 else 0.018), 1.15, n + 0.02), Vector3(x + (0.05 if x != 0.0 else 0.018), TOP, n + 0.10), "trim", 0.015)
	g.span(Vector3(-W + 0.09, 1.16, n + 0.05), Vector3(W - 0.09, TOP, n + 0.062), "screen", 0.0)
	# The lamps sit in dark frames. A plate at each end.
	for k: float in [-1.0, 1.0]:
		s.box(Vector3(k * 0.975, 0.835, n - 0.001), Vector3(0.175, 0.090, 0.006), "black", 0.005)
		s.box(Vector3(k * 1.12, 1.44, l + 0.002), Vector3(0.085, 0.275, 0.005), "black", 0.004)
	s.box(Vector3(0, 0.50, n - 0.083), Vector3(0.152, 0.076, 0.004), "white", 0.002)
	s.box(Vector3(-0.60, 1.42, l + 0.004), Vector3(0.170, 0.094, 0.006), "black", 0.002)
	s.box(Vector3(-0.60, 1.42, l + 0.010), Vector3(0.152, 0.076, 0.004), "white", 0.002)
	# A rack for bicycles, folded up against the front until somebody brings one.
	rack.position = Vector3(0, 0.55, n - 0.10)
	add_child(rack)
	var t := Solid.new()
	for x: float in [-0.7, 0.7]:
		t.rod(Vector3(x, 0.0, 0.0), Vector3(x, 0.47, -0.06), 0.018, "steel", 8)
	for y: float in [0.07, 0.25, 0.43]:
		t.rod(Vector3(-0.72, y, -0.01 - y * 0.12), Vector3(0.72, y, -0.01 - y * 0.12), 0.012, "steel", 8)
	t.node(rack, 0.1)
	# The back: engine doors and grille.
	s.box(Vector3(0, 1.45, l - 0.05), Vector3(W - 0.01, 1.15, 0.05), body, 0.04)
	s.box(Vector3(0, 0.45, l + 0.01), Vector3(W, 0.15, 0.09), "trim", 0.06)
	s.span(Vector3(-0.95, 0.72, l - 0.01), Vector3(0.95, 1.30, l + 0.008), "trim", 0.0)
	for i in 8:
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 0.78 + i * 0.065, l + 0.012)), Vector3(0.90, 0.020, 0.005), "grey", 0.0)
	s.span(Vector3(-0.62, 1.98, l + 0.002), Vector3(0.62, 2.30, l + 0.012), "screen", 0.0)
	# The floor: low to the back door and beyond, then up two steps over the axle and the engine.
	var deck := "#4a4e53:0.85:0.0:0.4"
	s.span(Vector3(-W + 0.05, 0.31, n + 0.10), Vector3(W - 0.05, FLOOR, step - 0.30), deck, 0.0)
	s.span(Vector3(-W + 0.05, 0.31, step - 0.30), Vector3(W - 0.05, (FLOOR + HIGH) / 2.0, step), deck, 0.0)
	s.span(Vector3(-W + 0.05, 0.60, step), Vector3(W - 0.05, HIGH, l - 0.10), deck, 0.0)
	for y: float in [(FLOOR + HIGH) / 2.0, HIGH]:
		s.span(Vector3(-0.45, y - 0.03, step - (0.31 if y < HIGH - 0.01 else 0.01)), Vector3(0.45, y + 0.003, step - (0.27 if y < HIGH - 0.01 else -0.03)), "yellow", 0.0)
	for z: Array in [d1, d2]:
		s.span(Vector3(W - 0.10, FLOOR - 0.01, z[0]), Vector3(W - 0.045, FLOOR + 0.003, z[1]), "yellow", 0.0)
	for k: float in [-1.0, 1.0]:
		s.span(Vector3(k * (W - 0.05), FLOOR, ax[0] - 0.64), Vector3(k * 0.78, 1.10, ax[0] + 0.64), "liner", 0.05)
		s.span(Vector3(k * (W - 0.05), HIGH, ax[1] - 0.66), Vector3(k * 0.78, 1.14, ax[1] + 0.66), "liner", 0.05)
	s.span(Vector3(-W + 0.05, HIGH, l - 0.62), Vector3(W - 0.05, HIGH + 0.42, l - 0.10), "liner", 0.03)
	# Frame and axles under it.
	s.box(Vector3(0, 0.36, 0), Vector3(0.45, 0.06, l - 0.6), "frame", 0.02)
	for a: float in ax:
		s.rod(Vector3(-1.0, 0.52, a), Vector3(1.0, 0.52, a), 0.07, "frame", 10)
	_cab(s, n)
	_fit_seats(s)
	# Poles and rails.
	for k: float in [-1.0, 1.0]:
		s.rod(Vector3(k * 0.42, 2.18, n + 1.9), Vector3(k * 0.42, 2.18, l - 0.8), 0.016, "yellow", 8)
	for z: float in [d1[1] + 0.05, d2[0] - 0.05, d2[1] + 0.05]:
		s.rod(Vector3(0.78, floor_at(z), z), Vector3(0.78, 2.42, z), 0.017, "yellow", 8)
	s.rod(Vector3(-0.38, FLOOR, n + 2.05), Vector3(-0.38, 2.42, n + 2.05), 0.017, "yellow", 8)
	s.node(self, 0.30)
	g.node(self, 0.1, Solid.glass())
	_doors(d1, d2)
	_wheels(ax)
	_mirrors(n)
	_glass(n)
	_lamps(n, l)
	_letters(n, l)


func _cab(s: Solid, n: float) -> void:
	# The driver's place: a platform, the dash, the seat, the barrier behind.
	s.span(Vector3(-W + 0.05, FLOOR, n + 0.12), Vector3(-0.38, FLOOR + 0.14, n + 1.95), "trim", 0.02)
	s.box(Vector3(-0.62, 0.98, n + 0.36), Vector3(0.62, 0.17, 0.24), "dash", 0.05)
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.55), Vector3(-0.74, 1.17, n + 0.47)), Vector3(0.34, 0.09, 0.05), "trim", 0.03)
	s.tube([Vector3(-0.74, 0.60, n + 0.45), Vector3(-0.74, 1.10, n + 0.80)], 0.04, "trim", 10)
	TrashModels._seat(s, -0.74, FLOOR + 0.60, n + 1.42)
	s.span(Vector3(-W + 0.06, FLOOR + 0.1, n + 1.97), Vector3(-0.40, 1.75, n + 2.00), "liner", 0.01)
	# The side console and the box beside the wheel.
	s.box(Vector3(-W + 0.14, 1.02, n + 1.10), Vector3(0.08, 0.05, 0.42), "dash", 0.02)
	s.span(Vector3(-W + 0.05, FLOOR, n + 0.6), Vector3(-W + 0.10, BELT, n + 1.95), "dash", 0.0)
	# The farebox: a steel post with a slot, a screen and a pad for cards.
	var f := farebox()
	s.box(f + Vector3(0, 0.50, -0.28), Vector3(0.10, 0.50, 0.11), "steel", 0.02)
	s.box(f + Vector3(0, 1.05, -0.28), Vector3(0.13, 0.09, 0.14), "trim", 0.03)
	s.box(Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.BACK, -0.35), f + Vector3(0.10, 1.17, -0.28)), Vector3(0.07, 0.008, 0.09), "#2f6db5:0.3", 0.004)
	# A fire extinguisher behind the seat.
	s.turned(Vector3(-0.55, FLOOR + 0.14, n + 2.12), Vector3.UP, [Vector2(0.0, 0.0), Vector2(0.065, 0.0), Vector2(0.065, 0.36), Vector2(0.03, 0.42), Vector2(0.0, 0.44)], "red", 14)


func _seat(s: Solid, at: Vector3, yaw: float) -> void:
	var was := s.at
	s.at = Transform3D(Basis(Vector3.UP, yaw), at)
	s.box(Vector3(0, 0.43, 0.0), Vector3(0.215, 0.035, 0.215), "#23565f:0.85", 0.03)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.78, 0.225)), Vector3(0.215, 0.36, 0.030), "#23565f:0.85", 0.03)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 0.78, 0.262)), Vector3(0.222, 0.37, 0.012), "liner", 0.01)
	s.rod(Vector3(0.0, 0.02, 0.08), Vector3(0.0, 0.41, 0.02), 0.022, "steel", 8)
	s.tube([Vector3(-0.20, 1.12, 0.27), Vector3(-0.10, 1.19, 0.28), Vector3(0.10, 1.19, 0.28), Vector3(0.20, 1.12, 0.27)], 0.012, "yellow", 6)
	s.at = was
	seats.append({"at": at, "yaw": yaw, "who": null})


func _fit_seats(s: Solid) -> void:
	for z: float in q.left:
		for x: float in [-1.0, -0.55]:
			_seat(s, Vector3(x, FLOOR, z), 0.0)
	for z: float in q.right:
		for x: float in [1.0, 0.55]:
			_seat(s, Vector3(x, FLOOR, z), 0.0)
	for z: float in q.back:
		for x: float in [-1.0, -0.55, 0.55, 1.0]:
			_seat(s, Vector3(x, HIGH, z), 0.0)
	# Seats that fold up, facing the aisle, with the wheelchair's place across from them.
	var a: float = float(q.front) + 0.95
	for i in 2:
		_seat(s, Vector3(0.98, FLOOR, a + i * 0.48), PI / 2.0)
	bay = {"at": Vector3(-0.86, FLOOR, a + 0.35), "yaw": 0.0, "who": null}
	s.span(Vector3(-W + 0.06, FLOOR + 0.75, a - 0.25), Vector3(-W + 0.09, FLOOR + 0.80, a + 0.9), "yellow", 0.0)
	s.span(Vector3(-1.18, FLOOR + 0.2, a + 0.86), Vector3(-0.55, 1.45, a + 0.90), "liner", 0.01)
	var z := a - 0.2
	while z < float(q.step) - 0.45:
		stands.append({"at": Vector3(0.14 if stands.size() % 2 == 0 else -0.14, FLOOR, z), "yaw": PI / 2.0 if stands.size() % 2 == 0 else -PI / 2.0, "who": null})
		z += 0.52


func _doors(d1: Array, d2: Array) -> void:
	for i in 2:
		var z: Array = [d1, d2][i]
		var half: float = (z[1] - z[0]) / 2.0
		for e: float in [-1.0, 1.0]:
			var s := Solid.new()
			var g := Solid.new()
			var x := -e * half                           # the leaf runs from its hinge to the middle
			for y: Array in [[FLOOR + 0.02, FLOOR + 0.12], [1.18, 1.24], [2.24, 2.34]]:
				s.span(Vector3(-0.02, y[0], 0.0), Vector3(0.02, y[1], x), "trim", 0.0)
			for w: float in [0.02, 0.97]:
				s.span(Vector3(-0.022, FLOOR + 0.02, x * w - 0.03), Vector3(0.022, 2.34, x * w + 0.03), "trim" if w < 0.5 else "rubber", 0.006)
			s.rod(Vector3(-0.05, 0.95, x * 0.75), Vector3(-0.05, 1.45, x * 0.75), 0.012, "yellow", 8)
			g.span(Vector3(-0.006, FLOOR + 0.10, x * 0.05), Vector3(0.006, 2.26, x * 0.95), "screen", 0.0)
			var leaf := Node3D.new()
			leaf.position = Vector3(W - 0.03, 0, z[0] if e < 0.0 else z[1])
			add_child(leaf)
			s.node(leaf, 0.2)
			g.node(leaf, 0.1, Solid.glass())
			_leaves.append([leaf, i, e])
	# The ramp folds out of the floor inside the front door.
	ramp = Node3D.new()
	ramp.position = Vector3(W - 0.05, FLOOR + 0.004, (d1[0] + d1[1]) / 2.0)
	add_child(ramp)
	var s := Solid.new()
	s.span(Vector3(0.0, 0.0, -0.42), Vector3(1.15, 0.022, 0.42), "#6c7074:0.8:0.2", 0.004)
	for e: float in [-1.0, 1.0]:
		s.span(Vector3(0.02, -0.004, e * 0.42), Vector3(1.13, 0.045, e * 0.40), "yellow", 0.0)
	s.span(Vector3(1.10, -0.004, -0.42), Vector3(1.16, 0.026, 0.42), "yellow", 0.0)
	s.node(ramp, 0.4)


func _wheels(ax: Array) -> void:
	for i in 2:
		for e: float in [1.0, -1.0]:
			var w := Node3D.new()
			w.position = Vector3(e * (W - 0.17), TrashModels.TYRE, ax[i])
			add_child(w)
			var spin := Node3D.new()
			spin.name = "Spin"
			w.add_child(spin)
			var m := MeshInstance3D.new()
			m.mesh = TrashModels.wheel(i == 1)
			m.set_instance_shader_parameter("dirt", 0.4)
			if e < 0.0:
				m.rotation.y = PI
			spin.add_child(m)
			w.set_meta("front", i == 0)
			wheels.append(w)


func _mirrors(n: float) -> void:
	var s := Solid.new()
	for m: Array in [[Vector3(1.42, 1.98, n - 0.16), 1.0], [Vector3(-1.50, 1.78, n + 0.34), -1.0]]:
		var at: Vector3 = m[0]
		var k: float = m[1]
		s.tube([Vector3(k * (W - 0.05), 2.45, n + (0.05 if k > 0.0 else 0.30)), Vector3(at.x, 2.42, at.z), at + Vector3(0, 0.18, 0)], 0.018, "trim", 8)
		s.box(at, Vector3(0.115, 0.20, 0.035), "trim", 0.03)
		s.box(at + Vector3(0, -0.29, 0), Vector3(0.105, 0.075, 0.035), "trim", 0.03)
		s.box(at + Vector3(0, -0.29, 0.034), Vector3(0.09, 0.06, 0.003), "mirror", 0.002)
	s.node(self, 0.2)


const HUBS := [-1.02, 0.12]          # of the wipers, across
const PARKED := 0.06
const SWEEP := 1.5

## The wipers, and the pane on which the rain shows.
func _glass(n: float) -> void:
	for x: float in HUBS:
		var arm := Node3D.new()
		arm.position = Vector3(x, 1.18, n + 0.030)
		arm.rotation.z = PARKED
		add_child(arm)
		var s := Solid.new()
		s.rod(Vector3.ZERO, Vector3(0.52, 0.012, -0.012), 0.008, "trim", 6)
		s.box(Vector3(0.52, 0.0, 0.002), Vector3(0.40, 0.011, 0.005), "black", 0.003)
		s.turned(Vector3(0, 0, -0.012), Vector3.BACK, [Vector2(0.0, 0.0), Vector2(0.02, 0.0), Vector2(0.02, 0.022), Vector2(0.0, 0.022)], "trim", 10)
		s.node(arm, 0.05)
		_wipers.append(arm)
	_wet = MeshInstance3D.new()
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector2(-1.12, 1.16)
	var b := Vector2(1.12, 2.38)
	for p: Vector2 in [a, Vector2(b.x, a.y), b, a, b, Vector2(a.x, b.y)]:
		t.set_uv(p - a)
		t.add_vertex(Vector3(p.x, p.y, n + 0.042))
	_wet.mesh = t.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/rain_glass.gdshader")
	m.set_shader_parameter("left", Vector2(HUBS[0] - a.x, 0.02))
	m.set_shader_parameter("right", Vector2(HUBS[1] - a.x, 0.02))
	m.set_shader_parameter("from", PARKED)
	m.set_shader_parameter("sweep", SWEEP)
	_wet.material_override = m
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wet.set_meta("unseen", true)
	_wet.visible = false
	add_child(_wet)


## In the rain the wipers go, and faster in a storm. Out of it they finish their round and lie down.
func wipe(delta: float, rain: float, seen: bool) -> void:
	if rain <= 0.0 and _swept == 0.0 and not _wet.visible:
		return
	_swept += delta * TAU / (1.1 if rain > 0.7 else 1.7)
	if _swept >= TAU:
		_swept = fmod(_swept, TAU) if rain > 0.0 else 0.0
	for w in _wipers:
		w.rotation.z = PARKED + SWEEP * (0.5 - 0.5 * cos(_swept))
	_wet.visible = seen and rain > 0.0
	if _wet.visible:
		var m := _wet.material_override as ShaderMaterial
		m.set_shader_parameter("phase", _swept)
		m.set_shader_parameter("amount", rain)


static var _lens: SphereMesh          # one for every round lamp

func _lamp(name_: String, at: Vector3, half: Vector3, col: Color, round_ := false) -> void:
	var mi := MeshInstance3D.new()
	if round_:
		if _lens == null:
			_lens = SphereMesh.new()
			_lens.radial_segments = 18
			_lens.rings = 6
			_lens.radius = 1.0
			_lens.height = 2.0
		mi.mesh = _lens
		mi.scale = half
	else:
		var b := BoxMesh.new()
		b.size = half * 2.0
		mi.mesh = b
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not lamps.has(name_):
		var m := StandardMaterial3D.new()
		m.albedo_color = col.darkened(0.55)
		m.roughness = 0.2
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = 0.0
		lamps[name_] = m
	mi.material_override = lamps[name_]
	add_child(mi)


func _lamps(n: float, l: float) -> void:
	var amber := Color(1.0, 0.50, 0.05)
	var red := Color(1.0, 0.06, 0.03)
	for k: float in [-1.0, 1.0]:
		var side := "left" if k < 0.0 else "right"
		for x: float in [0.89, 1.06]:
			_lamp("head", Vector3(k * x, 0.835, n - 0.012), Vector3(0.070, 0.070, 0.022), Color(1.0, 0.96, 0.88), true)
		_lamp(side, Vector3(k * 1.16, 0.98, n - 0.002), Vector3(0.07, 0.04, 0.012), amber)
		_lamp(side, Vector3(k * (W + 0.006), 0.95, float(q.front) + 0.85), Vector3(0.008, 0.03, 0.06), amber)
		_lamp(side, Vector3(k * 1.12, 1.44, l + 0.010), Vector3(0.068, 0.068, 0.020), amber, true)
		_lamp("brake_" + side, Vector3(k * 1.12, 1.62, l + 0.010), Vector3(0.068, 0.068, 0.020), red, true)
		_lamp("back", Vector3(k * 1.12, 1.26, l + 0.010), Vector3(0.068, 0.068, 0.020), Color.WHITE, true)
		_lamp("marker", Vector3(k * 1.10, 2.94, n + 0.02), Vector3(0.05, 0.02, 0.012), amber)
		_lamp("tail", Vector3(k * 1.10, 2.90, l + 0.0), Vector3(0.05, 0.02, 0.012), red)
	entry.position = Vector3(W + 0.1, 2.2, front_door().z)
	entry.omni_range = 3.2
	entry.light_color = Color(1.0, 0.95, 0.85)
	entry.light_energy = 1.2
	entry.visible = false
	add_child(entry)
	for z: float in [n + 2.6, 0.6, l - 1.8]:
		var o := OmniLight3D.new()
		o.position = Vector3(0, 2.2, z)
		o.omni_range = 3.6
		o.light_color = Color(0.93, 0.97, 1.0)
		o.light_specular = 0.1
		o.visible = false
		add_child(o)
		_inside.append(o)


func _text(at: Vector3, yaw: float, size: float, col: Color, font: Font) -> Label3D:
	var t := Label3D.new()
	t.font = font
	t.font_size = 64
	t.pixel_size = size / 46.0
	t.modulate = col
	t.outline_size = 0
	t.position = at
	t.rotation.y = yaw
	t.visibility_range_end = 220.0
	add_child(t)
	return t


func _letters(n: float, l: float) -> void:
	var led := Color(1.0, 0.62, 0.12)
	_signs = [_text(Vector3(0, 2.62, n - 0.006), PI, 0.20, led, UI.mono_font()), _text(Vector3(W + 0.004, 2.45, n + 2.15), PI / 2.0, 0.10, led, UI.mono_font()), _text(Vector3(0, 2.14, l + 0.016), 0.0, 0.20, led, UI.mono_font())]
	for k: float in [-1.0, 1.0]:
		var t := _text(Vector3(k * (W + 0.004), 2.62, 0.4), k * PI / 2.0, 0.17, Color.html(Maps.livery("bus", ["", "0d525c"])[1]), UI.sign_font(0))
		t.text = Maps.short("bus", "City Transit")
		t.shaded = true
	_next = _text(Vector3(0.28, 2.56, n + 0.215), 0.0, 0.055, led, UI.mono_font())
	_bell = _text(Vector3(0.28, 2.46, n + 0.215), 0.0, 0.055, Color(1.0, 0.14, 0.08), UI.mono_font())
	_bell.text = "STOP REQUESTED"
	_bell.visible = false
	for t: Label3D in [_next, _bell]:
		t.visibility_range_end = 14.0
		t.double_sided = false


# ---------------------------------------------------------------- moving it

func sign_(number: String, to: String, next := "") -> void:
	var words := (number + "  " + to.to_upper()).strip_edges()
	_signs[0].text = words
	_signs[0].pixel_size = minf(0.20 / 46.0, 2.2 / maxf(1.0, words.length() * 38.5))
	_signs[1].text = words
	_signs[2].text = number
	_next.text = next
	_next.pixel_size = minf(0.055 / 46.0, 1.5 / maxf(1.0, next.length() * 38.5))


func light(name_: String, k: float) -> void:
	(lamps[name_] as StandardMaterial3D).emission_energy_multiplier = k


func pose(b: BusSystems) -> void:
	for x: Array in _leaves:
		var open: float = b.front if x[1] == 0 else b.rear
		# Each leaf swings in and stands beside the doorway.
		(x[0] as Node3D).rotation.y = float(x[2]) * 1.45 * smoothstep(0.0, 1.0, open)
	var low := b.kneel
	position.y = -0.055 * low
	rotation.z = -0.030 * low
	# It ends on the sidewalk, 15 cm up.
	var drop := FLOOR - 0.095 * low - 0.15
	ramp.rotation.z = lerpf(PI, -asin(clampf(drop / 1.15, 0.0, 0.9)), smoothstep(0.0, 1.0, b.ramp))
	ramp.position.y = FLOOR + 0.004 + 0.022 * (1.0 - b.ramp)
	_bell.visible = b.bell


## The lamps over the seats. The one by the driver is turned down on the road, as drivers do to see out, and up again with
## the front door open.
func night(dark: bool, on: bool, door := 0.0) -> void:
	for i in _inside.size():
		_inside[i].visible = dark and on
		_inside[i].light_energy = lerpf(0.30, 1.1, door) if i == 0 else 1.1


## Folds the bicycle rack down or up.
func fold(delta: float, down: bool) -> void:
	var to := 1.0 if down else 0.0
	if rack_out != to:
		rack_out = move_toward(rack_out, to, delta / 1.2)
		rack.rotation.x = -PI / 2.0 * smoothstep(0.0, 1.0, rack_out)


## Where a bicycle stands on it, crosswise, in the bus's own space.
func on_rack() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0.60, nose() - 0.44))


## A seat for somebody: the front ones for those who need them. {} when it is full.
func free_seat(front_first: bool, rng: RandomNumberGenerator) -> Dictionary:
	var open := seats.filter(func(x: Dictionary) -> bool: return x.who == null)
	if open.is_empty():
		return {}
	if front_first:
		open.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.z < b.at.z)
		return open[0]
	return open[rng.randi() % open.size()]


func free_place() -> Dictionary:
	for x in stands:
		if x.who == null:
			return x
	return {}
