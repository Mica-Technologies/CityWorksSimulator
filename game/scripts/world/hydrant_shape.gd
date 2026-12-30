class_name HydrantShape
extends RefCounted
## The shapes of the fire hydrants, about their foot, the large outlet toward -Z. A city buys from three makers, all invented.
## Their hydrants are one mesh: each corner has its place in all three, and the shader (hydrant.gdshader) takes the one its
## instance asks for, so a square full of different hydrants is still one draw.
##
## The outlets are at the same height and depth in all of them: hoses, water and gauges find them there.

enum {BARREL, TOP, BOLT, CHAIN, BAND, ROD, SHINE, BRASS, RING, DARK, BLUE, IRON, LID}
enum {FIXED, FRONT, LEFT, RIGHT, POLE, OUT, ROAD}
enum {FAR, PLAIN, CLOSE}

const PUMPER := 0.43                 # how high the large outlet is
const HOSE := 0.47                   # the two small ones of the dry kind
const UPPER := 0.62                  # the small one of the wet kind, over the large one
const OUTLET := 0.185                # how far out they end, without their caps
const NUT: Array[float] = [0.785, 0.82, 0.745]                # where the nut on top begins, by make
const STEM := 0.18                   # how far back the nuts of the wet kind are

static var _made := {}
static var _mat: ShaderMaterial

var _p: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _n: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _ix := PackedInt32Array()
var _piece := FIXED
var _shift := 0.0                    # see UV in the shader


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/hydrant.gdshader")
	return _mat


## The paint of a city: its barrels, and whether the sun is the worst of its weather.
static func dress(wet: bool) -> void:
	material().set_shader_parameter("barrel", Vector3(0.80, 0.47, 0.018) if wet else Vector3(0.47, 0.022, 0.016))
	material().set_shader_parameter("sun", 1.0 if wet else 0.0)
	material().set_shader_parameter("cut", 0.0 if wet else 1.0)


static func of(wet: bool, level: int) -> ArrayMesh:
	var key := [wet, level]
	if not _made.has(key):
		var s := HydrantShape.new()
		if wet:
			s._wet(level)
		else:
			s._dry(level)
		_made[key] = s._mesh(AABB(Vector3(-0.3, -0.15, -17.0), Vector3(0.6, 1.7, 17.5)) if wet else AABB(Vector3(-0.32, -0.15, -0.32), Vector3(0.64, 1.75, 0.64)))
	return _made[key]


## The lid over a valve in the street: a cast frame, and the lid with its two slots and raised bars.
static func lid() -> ArrayMesh:
	if not _made.has("lid"):
		var s := HydrantShape.new()
		s._turn(_up(), [[0.0, 0.117, 0.3], [0.013, 0.112, 1.0], [0.013, 0.084, 0.7]], 10, IRON)
		s._turn(_up(), [[0.004, 0.081, 0.3], [0.012, 0.077, 0.9], [0.012, 0.0, 0.1]], 10, LID)
		for q: Array in [[0.0, -0.038, 0.050, 0.006], [0.0, 0.038, 0.050, 0.006]]:
			s._block(Vector3(q[0], 0.0145, q[1]), Vector3(q[2], 0.0035, q[3]), LID, 1.0)
		for x: float in [-0.060, 0.060]:
			s._block(Vector3(x, 0.0125, 0), Vector3(0.006, 0.0012, 0.017), DARK, 0.0)
		_made["lid"] = s._mesh(AABB(Vector3(-0.12, -0.03, -0.12), Vector3(0.24, 0.06, 0.24)))
	return _made["lid"]


# ---------------------------------------------------------------- the two kinds

## A dry barrel: two hose outlets and a larger one, and the nut on top that works a valve deep under the frost.
func _dry(level: int) -> void:
	if level == FAR:
		_turn(_up(), [[-0.05, 0.13, 0.0], [0.60, 0.125, 0.0]], 6, BARREL)
		_turn(_up(), [[0.60, [0.15, 0.155, 0.155], 0.0], [0.65, [0.15, 0.155, 0.155], 0.0], [[0.80, 0.835, 0.76], 0.02, 0.0]], 6, TOP)
		_turn(_way(Vector3.FORWARD, PUMPER), [[0.08, 0.085, 0.0], [0.21, 0.080, 0.0], [0.215, 0.0, 0.0]], 4, TOP)
		_turn(_way(Vector3.RIGHT, HOSE), [[-0.20, 0.0, 0.0], [-0.19, 0.055, 0.0], [0.19, 0.055, 0.0], [0.20, 0.0, 0.0]], 4, TOP)
		_pole(3, false)
		return
	var fine := level == CLOSE
	var n := 26 if fine else 8
	# In two halves at the ground: the bolts between them are made to break when a car comes.
	if fine:
		_turn(_up(), [[-0.12, 0.118, 0.0], [0.034, 0.118, 0.0]], n, BARREL)
		_turn(_up(), [[0.034, 0.120, 0.0], [0.034, 0.163, 0.8], [0.037, 0.168, 1.0], [0.058, 0.168, 1.0], [0.061, 0.165, 0.8], [0.061, 0.140, 0.0], [0.066, 0.140, 0.0], [0.066, 0.165, 0.8], [0.069, 0.168, 1.0], [0.090, 0.168, 1.0], [0.093, 0.163, 0.9], [0.095, [0.137, 0.130, 0.127], 0.0, 0.7]], n, BARREL)
		_bolts(8, 0.150, 0.093, 0.013, 0.013, BOLT)
		_bolts(8, 0.150, 0.021, 0.013, 0.013, BOLT)
	else:
		_turn(_up(), [[0.02, 0.166, 0.3], [0.092, 0.166, 0.9], [0.094, 0.125, 0.0, 0.6]], n, BARREL)
	var foot := [[0.095, [0.137, 0.130, 0.127], 0.0, 0.5], [0.108, [0.124, 0.120, 0.114], 0.0, 0.4], [0.130, [0.118, 0.116, 0.108], 0.0, 0.2]] if fine else [[0.094, 0.120, 0.0, 0.3]]
	if fine:
		_turn(_up(), foot + [[0.34, [0.107, 0.112, 0.108], 0.0, 0.1]], 48, BARREL, [0.0, 0.055, 0.0])
		_turn(_up(), [[0.33, [0.106, 0.111, 0.107], 0.0, 0.1], [0.375, [0.112, 0.128, 0.110], 0.3], [0.525, [0.111, 0.128, 0.110], 0.3, 0.4], [0.553, [0.108, 0.115, 0.108], 0.0, 0.7]], n, BARREL)
	else:
		_turn(_up(), foot + [[0.553, [0.108, 0.118, 0.108], 0.0, 0.5]], n, BARREL)
	_turn(_up(), [[0.553, [0.110, 0.117, 0.110], 0.2, 0.6], [0.587, [0.110, 0.117, 0.110], 0.2, 0.9]], n, BAND)
	if fine:
		_turn(_up(), [[0.587, [0.112, 0.118, 0.112], 0.0, 0.9], [0.592, [0.146, 0.151, 0.154], 0.7, 1.0], [0.595, [0.150, 0.155, 0.158], 1.0, 0.8], [0.611, [0.150, 0.155, 0.158], 1.0, 0.3], [0.613, [0.146, 0.151, 0.154], 0.7]], n, BARREL)
		_turn(_up(), [[0.614, [0.146, 0.151, 0.154], 0.7], [0.617, [0.150, 0.155, 0.158], 1.0], [0.632, [0.150, 0.155, 0.158], 1.0], [0.635, [0.146, 0.151, 0.154], 0.7], [0.637, [0.122, 0.124, 0.135], 0.0, 0.5]], n, TOP)
		_turn(_up(), [[0.637, [0.122, 0.124, 0.135], 0.0, 0.5], [0.650, [0.117, 0.114, 0.133], 0.1, 0.1], [[0.690, 0.700, 0.668], [0.108, 0.097, 0.127], 0.1], [[0.725, 0.745, 0.684], [0.087, 0.075, 0.106], 0.2], [[0.748, 0.780, 0.700], [0.058, 0.054, 0.066], 0.1], [[0.757, 0.791, 0.714], [0.040, 0.042, 0.046], 0.0]], n, TOP)
		# The weather shield turns with the nut and keeps rain out of the threads below.
		_turn(_up(), [[[0.757, 0.791, 0.714], [0.040, 0.042, 0.044], 0.0], [[0.755, 0.789, 0.712], [0.062, 0.064, 0.072], 0.9], [[0.771, 0.805, 0.728], [0.061, 0.062, 0.071], 1.0], [[0.783, 0.817, 0.743], [0.042, 0.040, 0.050], 0.4], [[0.787, 0.822, 0.747], 0.020, 0.0]], 20, TOP)
		_bolts(8, [0.135, 0.140, 0.143], 0.635, 0.012, 0.012, BOLT)
		_bolts(8, [0.135, 0.140, 0.143], 0.580, 0.012, 0.011, BOLT)
		_stub(_up(NUT), 5, 0.0245, 0.0215, 0.0, 0.044, BOLT)
	else:
		_turn(_up(), [[0.590, 0.115, 0.0, 0.9], [0.592, [0.150, 0.155, 0.158], 0.8, 0.6], [0.612, [0.150, 0.155, 0.158], 0.8]], n, BARREL)
		_turn(_up(), [[0.612, [0.150, 0.155, 0.158], 0.6], [0.635, [0.150, 0.155, 0.158], 0.9], [0.637, [0.122, 0.122, 0.135], 0.0, 0.3], [[0.705, 0.722, 0.675], [0.098, 0.088, 0.120], 0.2], [[0.785, 0.820, 0.745], 0.045, 0.4]], n, TOP)
		_stub(_up(NUT), 5, 0.0245, 0.0215, 0.0, 0.044, BOLT)
	_outlet(_way(Vector3.FORWARD, PUMPER), 1.0, FRONT, level)
	_outlet(_way(Vector3.LEFT, HOSE), 0.68, LEFT, level)
	_outlet(_way(Vector3.RIGHT, HOSE), 0.68, RIGHT, level)
	_pole(6 if fine else 3, true)
	_out(level)


## A wet barrel: water stands in it up to the caps, and each outlet has a valve of its own, with its nut at the back.
func _wet(level: int) -> void:
	if level == FAR:
		_turn(_up(), [[-0.05, 0.14, 0.0], [0.68, 0.127, 0.0]], 6, BARREL)
		_turn(_up(), [[0.68, 0.127, 0.0], [[0.76, 0.75, 0.77], [0.105, 0.115, 0.085], 0.0], [[0.80, 0.775, 0.805], 0.0, 0.0]], 6, TOP)
		_turn(_way(Vector3.FORWARD, PUMPER), [[0.08, 0.085, 0.0], [0.21, 0.080, 0.0], [0.215, 0.0, 0.0]], 4, TOP)
		_turn(_way(Vector3.FORWARD, UPPER), [[0.08, 0.055, 0.0], [0.20, 0.055, 0.0], [0.205, 0.0, 0.0]], 4, TOP)
		_marker()
		return
	var fine := level == CLOSE
	var n := 26 if fine else 10
	if fine:
		_turn(_up(), [[-0.12, 0.125, 0.0], [0.030, 0.125, 0.0], [0.030, 0.178, 0.8], [0.033, 0.183, 1.0], [0.054, 0.183, 1.0], [0.057, 0.179, 0.8], [0.057, 0.152, 0.0], [0.062, 0.152, 0.0], [0.062, 0.179, 0.8], [0.065, 0.183, 1.0], [0.086, 0.183, 1.0], [0.089, 0.179, 0.9], [0.091, 0.152, 0.0, 0.7]], n, BARREL)
		_bolts(8, 0.166, 0.089, 0.013, 0.013, BOLT)
		_bolts(8, 0.166, 0.017, 0.013, 0.013, BOLT)
	else:
		_turn(_up(), [[0.02, 0.182, 0.3], [0.088, 0.182, 0.9], [0.091, 0.145, 0.0, 0.6]], n, BARREL)
	_turn(_up(), ([[0.091, 0.152, 0.0, 0.5], [0.108, [0.135, 0.140, 0.145], 0.0, 0.4], [0.135, [0.125, 0.131, 0.138], 0.0, 0.1], [0.40, [0.125, 0.131, 0.130], 0.0], [0.675, [0.125, 0.131, 0.120], 0.0]] if fine else [[0.091, 0.142, 0.0, 0.4], [0.14, [0.126, 0.131, 0.138], 0.0], [0.675, [0.125, 0.131, 0.120], 0.0]]), 32 if fine else n, BARREL)
	if fine:
		_turn(_up(), [[0.675, [0.125, 0.131, 0.120], 0.0], [0.682, [0.132, 0.143, 0.127], 0.8], [0.695, [0.133, 0.145, 0.128], 1.0], [0.703, [0.126, 0.144, 0.120], 0.6], [[0.728, 0.724, 0.722], [0.119, 0.142, 0.110], 0.2], [[0.755, 0.742, 0.745], [0.103, 0.126, 0.098], 0.3], [[0.778, 0.757, 0.774], [0.075, 0.095, 0.080], 0.2], [[0.792, 0.765, 0.795], [0.040, 0.055, 0.050], 0.1], [[0.797, 0.767, 0.802], 0.0, 0.0]], n, TOP)
	else:
		_turn(_up(), [[0.675, [0.125, 0.131, 0.120], 0.0], [0.69, [0.133, 0.145, 0.128], 0.9], [[0.735, 0.730, 0.728], [0.116, 0.138, 0.108], 0.2], [[0.778, 0.757, 0.774], [0.075, 0.095, 0.080], 0.2], [[0.797, 0.767, 0.802], 0.0, 0.0]], n, TOP)
	_outlet(_way(Vector3.FORWARD, PUMPER), 1.0, FRONT, level)
	_shift = -2.0
	_outlet(_way(Vector3.FORWARD, UPPER), 0.68, LEFT, level)
	_shift = 0.0
	for q: Array in [[PUMPER, 1.0], [UPPER, 0.8]]:
		var back := _way(Vector3.BACK, q[0])
		var r: float = q[1]
		if fine:
			_turn(back, [[0.09, 0.066 * r, 0.0], [0.135, 0.058 * r, 0.0], [0.138, 0.066 * r, 0.8], [0.154, 0.066 * r, 1.0], [0.157, 0.060 * r, 0.7], [0.159, 0.034, 0.0], [0.172, 0.030, 0.5], [0.174, 0.015, 0.0]], 18, BARREL)
			_stub(back, 5, 0.0165, 0.0145, STEM - 0.008, STEM + 0.032, BRASS)
		else:
			_turn(back, [[0.09, 0.062 * r, 0.0], [0.158, 0.062 * r, 0.8], [0.160, 0.0, 0.0]], 6, BARREL)
			_stub(back, 4, 0.0165, 0.0145, 0.158, STEM + 0.032, BRASS)
	_marker()
	_out(level)


## An outlet with its threads, its cap, the nut on it, and the chain that keeps the cap from walking off.
func _outlet(t: Array[Transform3D], r: float, cap: int, level: int) -> void:
	if level == CLOSE:
		var n := 22 if r > 0.9 else 18
		_turn(t, [[0.085, 0.099 * r, 0.0], [0.112, 0.090 * r, 0.0], [0.132, 0.088 * r, 0.1], [0.135, 0.095 * r, 0.9], [0.151, 0.095 * r, 1.0], [0.153, 0.091 * r, 0.7], [0.154, 0.072 * r, 0.0]], n, BARREL)
		_turn(t, [[0.153, 0.073 * r, 0.0], [OUTLET - 0.002, 0.071 * r, 0.0], [OUTLET, 0.069 * r, 0.0], [OUTLET, 0.060 * r, 0.0], [0.155, 0.059 * r, 0.0]], n, BRASS)
		_turn(t, [[0.155, 0.059 * r, 0.0], [0.154, 0.0, 0.0]], n, DARK)
		_piece = cap
		_turn(t, [[0.156, 0.075 * r, 0.0], [0.157, 0.087 * r, 0.7], [0.160, 0.089 * r, 1.0], [0.186, 0.089 * r, 1.0], [0.193, [0.084 * r, 0.086 * r, 0.082 * r], 0.8], [[0.203, 0.198, 0.207], 0.060 * r, 0.2], [[0.208, 0.202, 0.211], 0.030, 0.0, 0.4]], n, TOP)
		_turn(t, [[[0.208, 0.202, 0.211], 0.030, 0.0], [0.214, 0.0, 0.0]], n, TOP)
		_stub(t, 5, 0.0215, 0.0185, 0.208, 0.242, TOP)
		# Two ears to hit with a hammer when it sticks.
		for s: float in [-1.0, 1.0]:
			_lug(t, s * 0.093 * r, 0.173, Vector3(0.010, 0.011, 0.007))
		_piece = FIXED
		_chain(t, r)
	else:
		var n := 7 if r > 0.9 else 6
		_turn(t, [[0.09, 0.092 * r, 0.0], [0.153, 0.092 * r, 0.7]], n, BARREL)
		_turn(t, [[0.153, 0.072 * r, 0.0], [OUTLET - 0.02, 0.0, 0.0]], n, DARK)
		_piece = cap
		_turn(t, [[0.153, 0.089 * r, 0.5], [0.196, 0.087 * r, 0.9], [0.214, 0.0, 0.1]], n, TOP)
		if r > 0.9:
			_stub(t, 5, 0.022, 0.019, 0.205, 0.240, TOP)
		_piece = FIXED


## Links that hang from beside the outlet to the cap, in a loop.
func _chain(t: Array[Transform3D], r: float) -> void:
	const LINKS := 13
	var pts := []
	for k in 3:
		var b := t[k].basis
		var over: Vector3 = b.y.cross(Vector3.UP)
		var l := PackedVector3Array()
		for i in LINKS + 1:
			var u := float(i) / LINKS
			var p: Vector3 = t[k].origin + b.y * lerpf(0.125, 0.172, u) + over * (0.080 * r + 0.012 - 0.018 * u) - Vector3.UP * (0.045 * r + 0.034 * u + 0.082 * sin(PI * pow(u, 0.85)))
			l.append(p)
		pts.append(l)
	for i in LINKS:
		var a: Array[Vector3] = []
		var c: Array[Vector3] = []
		for k in 3:
			a.append(pts[k][i])
			c.append(pts[k][i + 1])
		_link(a, c, i % 2 == 0)


func _link(a: Array[Vector3], c: Array[Vector3], flat: bool) -> void:
	var at := _p[0].size()
	var ring := [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]
	var wide := Vector2(0.0062, 0.0020) if flat else Vector2(0.0020, 0.0062)
	for e in 2:
		for q: Vector2 in ring:
			for k in 3:
				var d := (c[k] - a[k]).normalized()
				var x := d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
				var y := d.cross(x)
				var mid := (a[k] + c[k]) * 0.5
				var half_ := a[k].distance_to(c[k]) * 0.62
				_p[k].append(mid + d * half_ * (1.0 if e else -1.0) + x * q.x * wide.x + y * q.y * wide.y)
				_n[k].append((x * q.x + y * q.y).normalized())
			_uv.append(Vector2(CHAIN, 0.0))
			_uv2.append(Vector2(0.0, _piece))
	for j in 4:
		_four(at + j, at + (j + 1) % 4, at + 4 + (j + 1) % 4, at + 4 + j)


## The rod that finds a hydrant under a snowbank: glass fiber on a spring, two bands that shine and a little flag.
func _pole(sides: int, whole: bool) -> void:
	_piece = POLE
	var foot := Vector3(-0.095, 0.0, 0.098)
	var t: Array[Transform3D] = []
	for k in 3:
		t.append(Transform3D(Basis.IDENTITY, foot))
	if sides > 3:
		_turn(t, [[0.628, 0.017, 0.5], [0.640, 0.017, 0.5], [0.641, 0.011, 0.0], [0.72, 0.010, 0.0], [0.721, 0.0055, 0.0]], 8, BOLT)
		for q: Array in [[0.72, 1.16, ROD], [1.16, 1.24, SHINE], [1.24, 1.34, ROD], [1.34, 1.42, SHINE], [1.42, 1.50, ROD]]:
			_turn(t, [[q[0], 0.0055, 0.0], [q[1], 0.0055, 0.0]], sides, q[2])
	else:
		_turn(t, [[0.63, 0.008, 0.0], [1.50, 0.008, 0.0]], 3, ROD)
	if whole:
		for s: float in [1.0, -1.0]:
			var q: Array[Vector3] = []
			for c: Vector2 in [Vector2(0.004, 1.40), Vector2(0.115, 1.415), Vector2(0.115, 1.485), Vector2(0.004, 1.495)]:
				q.append(foot + Vector3(c.x, c.y, 0.0015 * s))
			_face(q, Vector3(0, 0, s), SHINE, 0.0)
	_piece = FIXED


## A flat ring over the large outlet: this one gives no water.
func _out(level: int) -> void:
	_piece = OUT
	_turn(_way(Vector3.FORWARD, PUMPER), [[0.143, 0.097, 0.0], [0.143, 0.158, 0.0], [0.147, 0.158, 0.0], [0.147, 0.097, 0.0]] if level == CLOSE else [[0.147, 0.158, 0.0], [0.1475, 0.090, 0.0]], 28 if level == CLOSE else 8, RING)
	_piece = FIXED


## The blue marker in the road, by which a crew finds the hydrant from far down the street at night.
func _marker() -> void:
	_piece = ROAD
	var lo: Array[Vector3] = [Vector3(-0.05, 0, -0.05), Vector3(0.05, 0, -0.05), Vector3(0.05, 0, 0.05), Vector3(-0.05, 0, 0.05)]
	var hi: Array[Vector3] = []
	for p in lo:
		hi.append(Vector3(p.x * 0.62, 0.019, p.z * 0.86))
	for j in 4:
		var out := Vector3(lo[j].x + lo[(j + 1) % 4].x, 0, lo[j].z + lo[(j + 1) % 4].z).normalized()
		_face([lo[j], lo[(j + 1) % 4], hi[(j + 1) % 4], hi[j]], (out + Vector3.UP * (0.9 if absf(out.x) > 0.5 else 0.3)).normalized(), BLUE, 0.0)
	_face(hi, Vector3.UP, BLUE, 0.0)
	_piece = FIXED


# ---------------------------------------------------------------- how they are put together

static func _up(heights: Array[float] = [0.0, 0.0, 0.0]) -> Array[Transform3D]:
	return [Transform3D(Basis.IDENTITY, Vector3(0, heights[0], 0)), Transform3D(Basis.IDENTITY, Vector3(0, heights[1], 0)), Transform3D(Basis.IDENTITY, Vector3(0, heights[2], 0))]


## A frame whose own Y goes out sideways, at a height.
static func _way(d: Vector3, y: float) -> Array[Transform3D]:
	var t := Transform3D(Basis(Vector3.UP.cross(d) * -1.0, d, Vector3.UP), Vector3(0, y, 0))
	if t.basis.determinant() < 0.0:
		t.basis.x = -t.basis.x
	return [t, t, t]


static func _by_make(v: Variant, k: int) -> float:
	return v[k] if v is Array else v


## Something turned round the Y of its frame. A row is [how far along, how far out, how much of an edge, rust from there on];
## the first two may be a list, one for each make. `flutes` is how deep twelve hollows are, by make.
func _turn(t: Array[Transform3D], rows: Array, sides: int, kind: int, flutes := []) -> void:
	# The way each stretch faces; two that hardly bend share theirs.
	var face := []
	for k in 3:
		var l := PackedVector2Array()
		for i in rows.size() - 1:
			var d := Vector2(_by_make(rows[i + 1][1], k) - _by_make(rows[i][1], k), _by_make(rows[i + 1][0], k) - _by_make(rows[i][0], k))
			l.append(Vector2(d.y, -d.x).normalized())
		face.append(l)
	for i in rows.size() - 1:
		var at := _p[0].size()
		for e in 2:
			var row: Array = rows[i + e]
			for j in sides:
				var a := TAU * j / sides
				for k in 3:
					var f: Vector2 = face[k][i]
					var next: int = i + (1 if e else -1)
					if next >= 0 and next < face[k].size() and f.dot(face[k][next]) > 0.72:
						f = (f + face[k][next]).normalized()
					var r := _by_make(row[1], k)
					var way := Vector3(cos(a), 0, sin(a))
					var out := way * f.x + Vector3(0, f.y, 0)
					if flutes and flutes[k] > 0.0:
						r *= 1.0 - flutes[k] * (0.5 - 0.5 * cos(a * 12.0))
						out += Vector3(-sin(a), 0, cos(a)) * flutes[k] * 6.0 * sin(a * 12.0)
					_p[k].append(t[k] * (way * r + Vector3(0, _by_make(row[0], k), 0)))
					_n[k].append((t[k].basis * out).normalized())
				_uv.append(Vector2(kind, float(row[2]) + _shift))
				_uv2.append(Vector2(row[3] if row.size() > 3 else 0.0, _piece))
		var tip := range(3).all(func(k: int) -> bool: return _by_make(rows[i + 1][1], k) <= 0.0)
		var root := range(3).all(func(k: int) -> bool: return _by_make(rows[i][1], k) <= 0.0)
		for j in sides:
			var j2 := (j + 1) % sides
			if not root:
				_three(at + j, at + j2, at + sides + (j if tip else j2))
			if not tip:
				_three(at + j, at + sides + j2, at + sides + j)


## A nut: flat sides and a flat end, along the Y of its frame.
func _stub(t: Array[Transform3D], sides: int, r0: float, r1: float, y0: float, y1: float, kind: int, away: Variant = 0.0, turn := 0.0) -> void:
	for j in sides + 1:
		var at := _p[0].size()
		var ends := [TAU * j / sides, TAU * (j + 1) / sides]
		if j < sides:
			for q: Array in [[ends[0], r0, y0], [ends[1], r0, y0], [ends[1], r1, y1], [ends[0], r1, y1]]:
				var mid := (float(ends[0]) + float(ends[1])) * 0.5
				_corner(t, Vector3(cos(q[0]) * q[1], q[2], sin(q[0]) * q[1]), Vector3(cos(mid), 0, sin(mid)), kind, 0.5, away, turn)
			_four(at, at + 1, at + 2, at + 3)
		else:
			for i in sides:
				var a := TAU * i / sides
				_corner(t, Vector3(cos(a) * r1, y1, sin(a) * r1), Vector3.UP, kind, 0.7, away, turn)
			for i in sides - 2:
				_three(at, at + i + 1, at + i + 2)


func _corner(t: Array[Transform3D], p: Vector3, n: Vector3, kind: int, edge: float, away: Variant, turn: float) -> void:
	for k in 3:
		var off := Vector3(cos(turn), 0, sin(turn)) * _by_make(away, k)
		_p[k].append(t[k] * (p + off))
		_n[k].append((t[k].basis * n).normalized())
	_uv.append(Vector2(kind, edge + _shift))
	_uv2.append(Vector2(0.0, _piece))


func _bolts(count: int, r: Variant, y: float, high: float, wide: float, kind: int) -> void:
	for i in count:
		_stub(_up(), 6, wide, wide, y, y + high, kind, r, TAU * (i + 0.5) / count)


func _lug(t: Array[Transform3D], x: float, y: float, h: Vector3) -> void:
	for f: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
		var a := Vector3(f.y, f.z, f.x)
		var b := f.cross(a)
		var at := _p[0].size()
		for q: Vector3 in [f - a - b, f + a - b, f + a + b, f - a + b]:
			_corner(t, Vector3(x, y, 0) + q * h, f, TOP, 0.8, 0.0, 0.0)
		_four(at, at + 1, at + 2, at + 3)


## A low block on the ground, without its underside.
func _block(mid: Vector3, h: Vector3, kind: int, edge: float) -> void:
	for f: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.BACK, Vector3.FORWARD]:
		var a := Vector3(f.y, f.z, f.x)
		var b := f.cross(a)
		var l: Array[Vector3] = []
		for q: Vector3 in [f - a - b, f + a - b, f + a + b, f - a + b]:
			l.append(mid + q * h)
		_face(l, f, kind, edge)


func _face(l: Array[Vector3], n: Vector3, kind: int, edge: float) -> void:
	var at := _p[0].size()
	for p in l:
		_corner(_up(), p, n, kind, edge, 0.0, 0.0)
	_four(at, at + 1, at + 2, at + 3)


func _four(a: int, b: int, c: int, d: int) -> void:
	_three(a, b, c)
	_three(a, c, d)


## Clockwise from outside, whichever way they came.
func _three(a: int, b: int, c: int) -> void:
	var out := (_p[0][b] - _p[0][a]).cross(_p[0][c] - _p[0][a])
	if out.dot(_n[0][a] + _n[0][b] + _n[0][c]) > 0.0:
		_ix.append_array([a, c, b])
	else:
		_ix.append_array([a, b, c])


static func _fold(n: Vector3) -> Vector2:
	n /= absf(n.x) + absf(n.y) + absf(n.z)
	if n.z >= 0.0:
		return Vector2(n.x, n.y)
	return Vector2((1.0 - absf(n.y)) * (1.0 if n.x >= 0.0 else -1.0), (1.0 - absf(n.x)) * (1.0 if n.y >= 0.0 else -1.0))


func _mesh(box: AABB) -> ArrayMesh:
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var c2 := PackedFloat32Array()
	for i in _p[0].size():
		c0.append_array([_p[1][i].x, _p[1][i].y, _p[1][i].z])
		c1.append_array([_p[2][i].x, _p[2][i].y, _p[2][i].z])
		var a := _fold(_n[1][i])
		var b := _fold(_n[2][i])
		c2.append_array([a.x, a.y, b.x, b.y])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _p[0]
	a[Mesh.ARRAY_NORMAL] = _n[0]
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	a[Mesh.ARRAY_CUSTOM2] = c2
	a[Mesh.ARRAY_INDEX] = _ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
	m.surface_set_material(0, material())
	m.custom_aabb = box
	return m
