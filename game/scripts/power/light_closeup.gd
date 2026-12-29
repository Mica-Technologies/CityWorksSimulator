class_name LightCloseup
extends Node3D
## Street lights near the eye, with everything a person in the bucket sees: the prisms of the glass, its door and
## latch, the fins, the photocell and the clamps of the arm. The plain head of the map steps aside while one of
## these stands in its place, so that thousands of lights cost no more than they did.

const NEAR := 20.0
const LEAVE := 23.0
## [red, green, blue, roughness], as flat.gdshader takes them (8 more is galvanized steel); the same tones as in
## tools/world/line_prefabs.mjs.
const TONES := {
	"pale": [0.58, 0.60, 0.61, 0.45], "grey": [0.46, 0.48, 0.49, 0.42], "slate": [0.16, 0.165, 0.17, 0.4], "black": [0.022, 0.022, 0.024, 0.45],
	"galv": [0.56, 0.58, 0.59, 8.45], "bolt": [0.40, 0.41, 0.42, 8.40], "seam": [0.05, 0.052, 0.055, 0.7], "cell": [0.30, 0.33, 0.36, 0.5],
	"amber": [0.85, 0.62, 0.05, 0.5], "white": [0.80, 0.80, 0.78, 0.45]}

static var _heads := {}
static var _clamps := {}

var grid: PowerGrid
var _on := {}                       # light: [its head, its node, the plain ones it stands in for, its glow]
var _due := 0.0


## All of them are made while the map loads: one at a time beside the player would each miss a picture.
func _ready() -> void:
	for h in 7:
		head(h)
	for m in 2:
		clamps(m)


func _process(delta: float) -> void:
	_due -= delta
	if _due > 0.0:
		return
	_due = 0.2
	var cam := get_viewport().get_camera_3d()
	if cam:
		look(cam.global_position)


## Puts the lights around a place in detail, and takes away those left behind.
func look(from: Vector3) -> void:
	for i: int in _on.keys():
		if grid.light_at(i).distance_to(from) > LEAVE:
			_drop(i)
	for i: int in grid.lights_near(from, NEAR):
		var plain := grid.head_node(i)
		if plain == null:
			_drop(i)
			continue
		var had: Array = _on.get(i, [])
		if had and had[0] == grid.head(i) and had[3] == grid.glow(i) and is_same(had[2], plain):
			continue
		_drop(i)
		grid.show_head(plain, i, false)
		_on[i] = [grid.head(i), _stand(i), plain, grid.glow(i)]


func _drop(i: int) -> void:
	if not _on.has(i):
		return
	_on[i][1].queue_free()
	if is_instance_valid(_on[i][2]):
		grid.show_head(_on[i][2], i, true)
	_on.erase(i)


func _stand(i: int) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.global_transform = Transform3D(Basis.looking_at(grid.light_front(i), Vector3.UP), grid.light_at(i))
	var parts: Array[Mesh] = [head(grid.head(i))]
	if grid.mount(i) < 2:
		parts.append(clamps(grid.mount(i)))
	for m in parts:
		# One of its kind, but the glass takes the color of its light from its instance.
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = m
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_color(0, grid.glow(i))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.layers = World.LAMP_LAYER
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return root


# ---------------------------------------------------------------- shapes, about the end of the arm, front to -Z

static func head(h: int) -> ArrayMesh:
	if not _heads.has(h):
		var kit := {}
		var tipped := {}
		match h:
			0: _cobra(kit)
			1: _flat_glass(kit)
			2: _led(kit)
			3: _led_wide(kit)
			4: _globe(kit)
			5: _globe_led(kit)
			6: _flood(kit, tipped)
		_heads[h] = _commit([[kit, Transform3D.IDENTITY], [tipped, Transform3D(Basis(Vector3.RIGHT, -0.7), Vector3(0, -0.02, -0.22))]])
	return _heads[h]


## What holds the arm to its pole: 0 a wooden one, 1 a steel one.
static func clamps(mount: int) -> ArrayMesh:
	if not _clamps.has(mount):
		var kit := {}
		var at := Vector3(0, -0.62, [2.4, 2.5][mount])
		var r: float = [0.131, 0.061][mount]
		for y: float in [-0.17, 0.17]:
			Coachwork.lathe(kit, "galv", at + Vector3(0, y - 0.02, 0), Vector3.UP, [[r, 0.0], [r + 0.007, 0.0], [r + 0.007, 0.04], [r, 0.04]], 24)
			for s: float in [-1.0, 1.0]:
				# The ears of the band, drawn together by a bolt.
				Coachwork.pillow(kit, "galv", at + Vector3(s * 0.034 - 0.006, y - 0.02, -r - 0.045), at + Vector3(s * 0.034 + 0.006, y + 0.02, -r + 0.01), 0.005, 0.003, 2)
			_bolt(kit, at + Vector3(-0.055, y, -r - 0.026), Vector3.RIGHT, 0.11)
		Coachwork.pillow(kit, "galv", at + Vector3(-0.055, -0.135, -r - 0.045), at + Vector3(0.055, 0.135, -r + 0.005), 0.012, 0.006)
		Coachwork.lathe(kit, "galv", at + Vector3(0, -0.02, -r - 0.10), Vector3(0, 0.6, -1).normalized(), [[0.052, 0.0], [0.052, 0.02], [0.044, 0.05], [0.036, 0.07]], 18)
		# The wire goes in through a rubber ring.
		Coachwork.lathe(kit, "black", at + Vector3(0, -0.10, -r - 0.045), Vector3(0, 0, -1), [[0.016, 0.0], [0.016, 0.008], [0.010, 0.012], [0.0, 0.006]], 12)
		_clamps[mount] = _commit([[kit, Transform3D.IDENTITY]])
	return _clamps[mount]


static func _bolt(kit: Dictionary, at: Vector3, way: Vector3, l: float) -> void:
	Coachwork.lathe(kit, "bolt", at, way, [[0.0, -0.008], [0.011, -0.008], [0.011, 0.0], [0.005, 0.0], [0.005, l], [0.011, l], [0.011, l + 0.009], [0.0, l + 0.009]], 6)


## The photocell in its socket: it twists and lifts off.
static func _cell(kit: Dictionary, y: float, z: float) -> void:
	var at := Vector3(0, y - 0.006, z)
	Coachwork.lathe(kit, "seam", at, Vector3.UP, [[0.049, -0.01], [0.049, 0.010], [0.0425, 0.012]], 20)
	Coachwork.lathe(kit, "cell", at, Vector3.UP, [[0.0425, 0.010], [0.0425, 0.072], [0.039, 0.084], [0.028, 0.0915], [0.0, 0.0925]], 20)
	Coachwork.pillow(kit, "seam", at + Vector3(-0.015, 0.038, -0.0428), at + Vector3(0.015, 0.060, -0.030), 0.004, 0.003, 2)


## Where the arm goes in: a collar with two clamps drawn up from below.
static func _collar(kit: Dictionary, tone: String, y: float, r := 0.05) -> void:
	Coachwork.lathe(kit, tone, Vector3(0, y, 0.12), Vector3(0, 0, -1), [[0.030, 0.0], [r * 0.9, 0.0], [r, 0.012], [r, 0.20]], 20)
	for z: float in [0.045, 0.09]:
		Coachwork.pillow(kit, "galv", Vector3(-0.042, y - r - 0.012, z - 0.011), Vector3(0.042, y - r + 0.012, z + 0.011), 0.008, 0.004, 2)
		for s: float in [-1.0, 1.0]:
			_bolt(kit, Vector3(s * 0.030, y - r - 0.012, z), Vector3.UP, 0.018)


## A lip that swings: the hinge at its back, the latch at its front.
static func _door(kit: Dictionary, y: float, back: float, front: float) -> void:
	for s: float in [-1.0, 1.0]:
		Coachwork.lathe(kit, "bolt", Vector3(s * 0.075 - 0.02, y, back), Vector3.RIGHT, [[0.0, 0.0], [0.008, 0.0], [0.008, 0.04], [0.0, 0.04]], 10)
	Coachwork.pillow(kit, "bolt", Vector3(-0.022, y - 0.010, front - 0.012), Vector3(0.022, y + 0.004, front + 0.020), 0.006, 0.004, 2)
	Coachwork.pillow(kit, "galv", Vector3(-0.008, y - 0.022, front - 0.022), Vector3(0.008, y - 0.008, front + 0.004), 0.004, 0.003, 2)


## An old cobra head: a cast back like a hood, flat below, a deep bowl of prisms in a door that swings down.
static func _cobra(kit: Dictionary) -> void:
	const WIDE := [[-0.69, 0.012], [-0.66, 0.060], [-0.60, 0.106], [-0.50, 0.146], [-0.38, 0.160], [-0.24, 0.142], [-0.12, 0.095], [-0.02, 0.066], [0.06, 0.058]]
	const HIGH := [[-0.69, 0.008], [-0.66, 0.045], [-0.60, 0.092], [-0.50, 0.142], [-0.38, 0.172], [-0.24, 0.166], [-0.12, 0.120], [-0.02, 0.080], [0.06, 0.066]]
	const LOW := [[-0.69, 0.006], [-0.66, 0.026], [-0.60, 0.040], [-0.20, 0.046], [0.06, 0.048]]
	var rings := []
	for i in 23:
		var z := lerpf(-0.69, 0.06, i / 22.0)
		var ring := []
		for k in 28:
			var a := TAU * k / 28.0
			var c := cos(a)
			var s := sin(a)
			ring.append(Vector3(signf(c) * pow(absf(c), 0.82) * Vehicles._curve(WIDE, z), signf(s) * pow(absf(s), 0.82 if s > 0.0 else 0.45) * (Vehicles._curve(HIGH, z) if s > 0.0 else Vehicles._curve(LOW, z)), z))
		rings.append(ring)
	Coachwork.skin(kit, "pale", rings)
	Coachwork.lid(kit, "pale", rings[0], Vector3(0, 0, -0.4))
	Coachwork.lid(kit, "pale", rings[-1], Vector3(0, 0, -0.4))
	_collar(kit, "pale", 0.008, 0.055)
	# The door's frame, the seal in it and the bowl.
	var at := Vector3(0, -0.040, -0.38)
	Coachwork.lathe(kit, "pale", at, Vector3.DOWN, [[0.163, -0.012], [0.165, 0.0], [0.165, 0.014], [0.156, 0.019], [0.150, 0.016]], 32)
	Coachwork.lathe(kit, "seam", at, Vector3.DOWN, [[0.151, 0.016], [0.147, 0.017], [0.145, 0.010]], 32)
	Coachwork.lathe(kit, "lens", at, Vector3.DOWN, [[0.146, 0.012], [0.147, 0.034], [0.138, 0.062], [0.120, 0.088], [0.092, 0.110], [0.058, 0.124], [0.024, 0.130], [0.0, 0.131]], 44, 0.035)
	for y: float in [0.034, 0.062, 0.088]:
		var r: float = {0.034: 0.1475, 0.062: 0.1385, 0.088: 0.1205}[y]
		Coachwork.lathe(kit, "lens", at + Vector3.DOWN * y, Vector3.DOWN, [[r - 0.004, -0.003], [r + 0.002, 0.0], [r - 0.005, 0.003]], 32)
	_door(kit, -0.052, -0.205, -0.555)
	# How strong its lamp is, to be read from the ground.
	Coachwork.pillow(kit, "amber", Vector3(-0.034, -0.0505, -0.175), Vector3(0.034, -0.044, -0.105), 0.004, 0.001, 2)
	Coachwork.pillow(kit, "seam", Vector3(-0.018, -0.0515, -0.150), Vector3(0.018, -0.0495, -0.130), 0.003, 0.0005, 2)
	_cell(kit, 0.166, -0.2)


## The model after it: flatter, its glass a shallow dish.
static func _flat_glass(kit: Dictionary) -> void:
	Coachwork.pillow(kit, "grey", Vector3(-0.142, -0.016, -0.665), Vector3(0.142, 0.102, -0.135), 0.075, 0.034, 6)
	Coachwork.pillow(kit, "grey", Vector3(-0.072, -0.010, -0.20), Vector3(0.072, 0.082, 0.02), 0.03, 0.022, 4)
	_collar(kit, "grey", 0.02)
	Coachwork.pillow(kit, "seam", Vector3(-0.139, -0.021, -0.655), Vector3(0.139, -0.014, -0.185), 0.07, 0.002, 6)
	Coachwork.pillow(kit, "grey", Vector3(-0.142, -0.038, -0.660), Vector3(0.142, -0.020, -0.180), 0.072, 0.007, 6)
	var at := Vector3(0, -0.036, -0.42)
	Coachwork.lathe(kit, "seam", at, Vector3.DOWN, [[0.132, 0.0], [0.132, 0.006], [0.126, 0.006]], 32)
	Coachwork.lathe(kit, "lens", at, Vector3.DOWN, [[0.127, 0.002], [0.124, 0.016], [0.106, 0.030], [0.074, 0.040], [0.036, 0.045], [0.0, 0.046]], 40, 0.03)
	_door(kit, -0.034, -0.176, -0.645)
	# Two ribs down its back, and its plate.
	for x: float in [-0.07, 0.07]:
		Coachwork.pillow(kit, "grey", Vector3(x - 0.006, 0.096, -0.60), Vector3(x + 0.006, 0.110, -0.36), 0.005, 0.005, 2)
	Coachwork.pillow(kit, "amber", Vector3(-0.030, -0.0135, -0.125), Vector3(0.030, -0.008, -0.065), 0.004, 0.001, 2)
	_cell(kit, 0.1, -0.3)


## A row of small lenses, each over its own diode. They look down.
static func _dots(kit: Dictionary, lo: Vector2, hi: Vector2, y: float, nx: int, nz: int) -> void:
	Coachwork.pillow(kit, "white", Vector3(lo.x, y - 0.002, lo.y), Vector3(hi.x, y + 0.008, hi.y), 0.008, 0.002, 2)
	for i in nx:
		for j in nz:
			var at := Vector3(lerpf(lo.x, hi.x, (i + 0.5) / nx), y - 0.001, lerpf(lo.y, hi.y, (j + 0.5) / nz))
			Coachwork.lathe(kit, "lens", at, Vector3.DOWN, [[0.0135, 0.0], [0.0125, 0.006], [0.007, 0.0105], [0.0, 0.012]], 10)


static func _led(kit: Dictionary) -> void:
	Coachwork.pillow(kit, "grey", Vector3(-0.152, 0.002, -0.625), Vector3(0.152, 0.057, -0.10), 0.05, 0.016, 5)
	Coachwork.pillow(kit, "grey", Vector3(-0.055, -0.006, -0.16), Vector3(0.055, 0.062, 0.02), 0.025, 0.016, 4)
	_collar(kit, "grey", 0.02, 0.046)
	for i in 11:
		var x := lerpf(-0.13, 0.13, i / 10.0)
		Vehicles.block(kit, "grey", Vector3(x - 0.0035, 0.050, -0.60), Vector3(x + 0.0035, 0.088, -0.26), 0.05, 0.05, 0.001)
	Coachwork.pillow(kit, "seam", Vector3(-0.135, -0.003, -0.600), Vector3(0.135, 0.004, -0.222), 0.02, 0.002, 3)
	for x: float in [-0.066, 0.066]:
		_dots(kit, Vector2(x - 0.055, -0.588), Vector2(x + 0.055, -0.234), -0.004, 3, 8)
	_door(kit, 0.000, -0.108, -0.205)
	Coachwork.pillow(kit, "white", Vector3(-0.030, -0.0015, -0.186), Vector3(0.030, 0.004, -0.126), 0.004, 0.001, 2)
	_cell(kit, 0.055, -0.17)


static func _led_wide(kit: Dictionary) -> void:
	_collar(kit, "black", 0.02, 0.045)
	Coachwork.pillow(kit, "slate", Vector3(-0.05, -0.004, -0.16), Vector3(0.05, 0.052, 0.0), 0.02, 0.014, 4)
	Coachwork.pillow(kit, "slate", Vector3(-0.192, 0.0, -0.505), Vector3(0.192, 0.047, -0.10), 0.045, 0.014, 5)
	for i in 9:
		var x := lerpf(-0.16, 0.16, i / 8.0)
		if absf(x) > 0.055:
			Vehicles.block(kit, "slate", Vector3(x - 0.004, 0.040, -0.485), Vector3(x + 0.004, 0.092, -0.125), 0.04, 0.04, 0.001)
	Coachwork.pillow(kit, "slate", Vector3(-0.055, 0.040, -0.36), Vector3(0.055, 0.078, -0.12), 0.02, 0.012, 3)
	for z: float in [-0.42, -0.30, -0.18]:
		_dots(kit, Vector2(-0.155, z - 0.048), Vector2(0.155, z + 0.048), -0.004, 8, 2)
	_cell(kit, 0.045, -0.44)


## The casting a post-top stands in, and its three screws.
static func _fitter(kit: Dictionary) -> void:
	Coachwork.lathe(kit, "black", Vector3.ZERO, Vector3.UP, [[0.122, -0.085], [0.130, -0.080], [0.130, -0.055], [0.124, -0.048], [0.128, -0.016], [0.142, -0.004], [0.142, 0.012], [0.118, 0.022], [0.09, 0.022]], 28)
	for i in 3:
		var d := Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0))
		Coachwork.lathe(kit, "bolt", d * 0.122 + Vector3(0, -0.032, 0), d, [[0.006, 0.0], [0.006, 0.014], [0.012, 0.014], [0.012, 0.024], [0.0, 0.024]], 8)


## An acorn of ribbed glass under a cap with a finial.
static func _globe(kit: Dictionary) -> void:
	_fitter(kit)
	Coachwork.lathe(kit, "lens", Vector3.ZERO, Vector3.UP, [[0.112, 0.012], [0.128, 0.040], [0.160, 0.085], [0.188, 0.135], [0.205, 0.190], [0.210, 0.245], [0.208, 0.310], [0.201, 0.380], [0.190, 0.445], [0.168, 0.510], [0.136, 0.565], [0.098, 0.612], [0.080, 0.640]], 48, 0.022)
	Coachwork.lathe(kit, "black", Vector3.ZERO, Vector3.UP, [[0.098, 0.612], [0.106, 0.618], [0.106, 0.632], [0.092, 0.646], [0.064, 0.668], [0.050, 0.692], [0.046, 0.72], [0.052, 0.74], [0.052, 0.80]], 28)
	_cell(kit, 0.80, 0.0)


## The same post with a flat lamp under a hood on four ribs.
static func _globe_led(kit: Dictionary) -> void:
	_fitter(kit)
	for i in 4:
		var a := i * PI / 2.0 + 0.78
		var pts := []
		var rs := []
		for q: Array in [[0.118, 0.010], [0.150, 0.060], [0.182, 0.150], [0.198, 0.250], [0.203, 0.350], [0.200, 0.440], [0.194, 0.510]]:
			pts.append(Vector3(cos(a) * q[0], q[1], sin(a) * q[0]))
			rs.append(0.0125)
		Hardware.tube(kit, "black", pts, rs, 10)
	Coachwork.lathe(kit, "black", Vector3.ZERO, Vector3.UP, [[0.0, 0.503], [0.176, 0.503], [0.180, 0.492], [0.206, 0.492], [0.212, 0.500], [0.212, 0.522], [0.200, 0.550], [0.168, 0.585], [0.124, 0.612], [0.082, 0.640], [0.056, 0.680], [0.050, 0.720], [0.052, 0.800]], 32)
	Coachwork.lathe(kit, "white", Vector3(0, 0.503, 0), Vector3.DOWN, [[0.168, 0.0], [0.166, 0.004], [0.0, 0.004]], 28)
	for q: Array in [[0.140, 18], [0.095, 12], [0.050, 6]]:
		for i: int in q[1]:
			var a: float = TAU * i / q[1]
			Coachwork.lathe(kit, "lens", Vector3(cos(a) * q[0], 0.500, sin(a) * q[0]), Vector3.DOWN, [[0.0135, 0.0], [0.0125, 0.006], [0.007, 0.0105], [0.0, 0.012]], 10)
	_cell(kit, 0.80, 0.0)


## A flood on its bracket. What is tipped with it goes into the other kit: that one looks along its own -Z.
static func _flood(kit: Dictionary, tipped: Dictionary) -> void:
	_collar(kit, "galv", 0.0, 0.040)
	Hardware.tube(kit, "galv", [Vector3(0, 0.0, 0.0), Vector3(0, 0.010, -0.05), Vector3(0, 0.012, -0.12)], [0.032, 0.032, 0.030], 14)
	_cell(kit, 0.038, -0.05)
	var lo := Vector3(-0.225, -0.172, -0.115)
	var hi := Vector3(0.225, 0.172, 0.020)
	Vehicles.block(tipped, "grey", lo, hi, 0.0, 0.0, 0.0)
	# Its back narrows, with fins across it.
	var rings := []
	for q: Array in [[0.225, 0.172, 0.020], [0.200, 0.150, 0.062], [0.130, 0.105, 0.095]]:
		rings.append([Vector3(-q[0], -q[1], q[2]), Vector3(q[0], -q[1], q[2]), Vector3(q[0], q[1], q[2]), Vector3(-q[0], q[1], q[2])])
	Coachwork.skin(tipped, "grey", rings, true, -1)
	Coachwork.lid(tipped, "grey", rings[-1], Vector3.ZERO)
	for i in 7:
		var x := lerpf(-0.11, 0.11, i / 6.0)
		Vehicles.block(tipped, "grey", Vector3(x - 0.004, -0.095, 0.085), Vector3(x + 0.004, 0.095, 0.128), 0.0, 0.0, 0.001)
	# The frame round the glass, its clips, and the glass pressed in ribs.
	for s: float in [-1.0, 1.0]:
		Vehicles.block(tipped, "grey", Vector3(-0.252, s * 0.186 - 0.018, -0.145), Vector3(0.252, s * 0.186 + 0.018, -0.110))
		Vehicles.block(tipped, "grey", Vector3(s * 0.236 - 0.018, -0.170, -0.145), Vector3(s * 0.236 + 0.018, 0.170, -0.110))
		for x: float in [-0.14, 0.14]:
			Coachwork.pillow(tipped, "bolt", Vector3(x - 0.015, s * 0.206 - 0.006, -0.150), Vector3(x + 0.015, s * 0.206 + 0.006, -0.085), 0.005, 0.004, 2)
		# The yoke it tips on.
		Coachwork.pillow(tipped, "galv", Vector3(s * 0.262 - 0.008, -0.030, -0.075), Vector3(s * 0.262 + 0.008, 0.030, 0.200), 0.007, 0.006, 2)
		_bolt(tipped, Vector3(s * 0.225, 0, -0.045), Vector3(s, 0, 0), 0.05)
	Coachwork.pillow(tipped, "galv", Vector3(-0.268, -0.030, 0.186), Vector3(0.268, 0.030, 0.202), 0.007, 0.006, 2)
	for i in 14:
		var x := lerpf(-0.218, 0.218, i / 14.0)
		var w := 0.436 / 14.0
		Coachwork.face(tipped, "lens", Vector3(x, -0.168, -0.128), Vector3(x + w / 2.0, -0.168, -0.137), Vector3(x + w / 2.0, 0.168, -0.137), Vector3(x, 0.168, -0.128), Vector3(x + w / 2.0, 0, 0))
		Coachwork.face(tipped, "lens", Vector3(x + w / 2.0, -0.168, -0.137), Vector3(x + w, -0.168, -0.128), Vector3(x + w, 0.168, -0.128), Vector3(x + w / 2.0, 0.168, -0.137), Vector3(x + w / 2.0, 0, 0))


## Kits, each moved its own way, as one mesh in the map's own materials: one surface for all that is painted, one
## for the glass.
static func _commit(kits: Array) -> ArrayMesh:
	var sums := {}
	for q: Array in kits:
		var by: Transform3D = q[1]
		for key: String in q[0]:
			var st: SurfaceTool = q[0][key]
			st.generate_normals()
			var a := Vehicles.arrays(st)
			var to: Array = sums.get_or_add("lamp" if key == "lens" else "flat", [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedInt32Array()])
			var tone: Array = TONES.get(key, [1.0, 1.0, 1.0, 0.4])
			var from: int = to[0].size()
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in ix.size():
				ix[i] += from
			to[4] = (to[4] as PackedInt32Array) + ix
			to[0] = (to[0] as PackedVector3Array) + by * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			to[1] = (to[1] as PackedVector3Array) + Transform3D(by.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
			var uv := PackedVector2Array()
			uv.resize(a[Mesh.ARRAY_VERTEX].size())
			uv.fill(Vector2(tone[0], tone[1]))
			to[2] = (to[2] as PackedVector2Array) + uv
			uv.fill(Vector2(tone[2], tone[3]))
			to[3] = (to[3] as PackedVector2Array) + uv
	var m := ArrayMesh.new()
	for name: String in sums:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = sums[name][0]
		a[Mesh.ARRAY_NORMAL] = sums[name][1]
		a[Mesh.ARRAY_TEX_UV] = sums[name][2]
		a[Mesh.ARRAY_TEX_UV2] = sums[name][3]
		a[Mesh.ARRAY_INDEX] = sums[name][4]
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, Mats.of(name))
	return m
