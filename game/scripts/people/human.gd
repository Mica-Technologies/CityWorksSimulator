class_name Human
extends Node3D
## A person, whole: one skinned mesh made from a Look, on a small skeleton that is posed in code. They face -Z with
## their feet on the ground. The mesh is made on a worker thread; until it is ready there is nobody to see.

enum { HIPS, SPINE, CHEST, HEAD, ARM_L, FORE_L, ARM_R, FORE_R, THIGH_L, SHIN_L, FOOT_L, THIGH_R, SHIN_R, FOOT_R }
const PARENT := [-1, HIPS, SPINE, CHEST, CHEST, ARM_L, CHEST, ARM_R, HIPS, THIGH_L, SHIN_L, HIPS, THIGH_R, SHIN_R]
const FACE := 1.612        # the height between the eyes

static var _mat: ShaderMaterial

var look: Look
var seed_ := 0                       # what the look was made from
var role := ""
var skel := Skeleton3D.new()
var ready_ := false
var shade := true:                   # whether they throw a shadow
	set(on):
		shade = on
		if _body:
			_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
var _body: MeshInstance3D
var _order: Order
var _mesh: ArrayMesh
var _at: Array[Vector3] = []
var _phase := 0.0
var _pose := {}
var _t := 0.0
## A telephone held up to look at, or an umbrella over them.
var phone := false
var umbrella := false
var _umbrella: Node3D
var _phone: MeshInstance3D


static func make(seed_: int, role := "") -> Human:
	var h := Human.new()
	h.seed_ = seed_
	h.role = role
	h.look = Look.of(seed_, role)
	return h


func _ready() -> void:
	_at = joints(look)
	for i in PARENT.size():
		skel.add_bone(str(i))
		skel.set_bone_parent(i, PARENT[i])
		var from: Vector3 = _at[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO
		skel.set_bone_rest(i, Transform3D(Basis.IDENTITY, _at[i] - from))
	skel.reset_bone_poses()
	skel.scale = Vector3.ONE * look.tall
	add_child(skel)
	_t = Dice.looks.randf() * 100.0
	_phase = Dice.looks.randf() * TAU
	if GameState.automated and GameState.args.has("gear"):
		_mesh = _build(look, _at)
		_show()
	else:
		_ask()


func _enter_tree() -> void:
	if is_node_ready() and not ready_ and _order == null:
		_ask()                       # they were taken away before they were made


func _exit_tree() -> void:
	if _order:
		_lock.lock()
		_orders.erase(_order)
		_lock.unlock()
		_order = null


# ---------------------------------------------------------------- made beside the game

## One of them to make. It knows nothing of the node, which may be gone before it is done.
class Order:
	var look: Look
	var at: Array[Vector3]
	var mesh: ArrayMesh
	var done := false                # read and written with the lock

static var _lock := Mutex.new()
static var _orders: Array[Order] = []
static var _making := false          # a thread is at it
static var _thread := -1
static var alone := true             # there were never two at once: for the test
static var _in := 0


## One thread makes them all, one after the other: two that work out the same line for the first time at the same moment
## can bring the engine down (see First). One takes some 20 ms, so forty who come at once are all there within a second.
func _ask() -> void:
	_order = Order.new()
	_order.look = look
	_order.at = _at
	_lock.lock()
	_orders.append(_order)
	var start := not _making
	_making = true
	_lock.unlock()
	if start:
		if _thread >= 0:
			WorkerThreadPool.wait_for_task_completion(_thread)      # it has nothing left to do
		_thread = Dice.task(_make_all)


static func _make_all() -> void:
	while true:
		_lock.lock()
		if _orders.is_empty():
			_making = false
			_lock.unlock()
			return
		var o: Order = _orders.pop_front()
		_in += 1
		if _in > 1:
			alone = false
		_lock.unlock()
		var m := _build(o.look, o.at)
		_lock.lock()
		_in -= 1
		o.mesh = m
		o.done = true
		_lock.unlock()


## The skin that goes with the settings, for everybody.
static func dress() -> void:
	if _mat:
		_mat.shader = load("res://shaders/person_skin.gdshader" if GameState.g_detail > 1 else "res://shaders/person.gdshader")


## Before the game goes: nobody else is made.
static func settle() -> void:
	_lock.lock()
	_orders.clear()
	_lock.unlock()
	if _thread >= 0:
		WorkerThreadPool.wait_for_task_completion(_thread)
		_thread = -1


func _show() -> void:
	ready_ = true
	if _mat == null:
		_mat = ShaderMaterial.new()
		dress()
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.material_override = _mat
	mi.visibility_range_end = 220.0
	var c := func(k: Color, a: float) -> Color:
		var o := k.srgb_to_linear()
		return Color(o.r, o.g, o.b, a)
	mi.set_instance_shader_parameter("eyes", c.call(look.eyes, look.brows))
	mi.set_instance_shader_parameter("lips", c.call(look.skin.lerp(Color(0.62, 0.22, 0.22), 0.45 if look.woman else 0.30), look.beard if look.beard < 0.5 else 0.6))
	mi.set_instance_shader_parameter("hair", c.call(look.hair, clampf((look.age - 0.4) * 1.7, 0.0, 1.0)))
	mi.set_instance_shader_parameter("under", c.call(look.under, look.cut))
	mi.set_instance_shader_parameter("tie", c.call(look.tie, 1.0 if look.has_tie else 0.0))
	mi.set_instance_shader_parameter("odd", fmod(look.tall * 97.3 + look.age * 13.1, 1.0))
	mi.custom_aabb = AABB(Vector3(-1, -0.2, -1), Vector3(2, 2.6, 2))
	skel.add_child(mi)
	_body = mi
	shade = shade
	mi.skeleton = NodePath("..")
	mi.skin = skel.create_skin_from_rest_transforms()


## Where the joints are, before the whole is scaled to their height.
static func joints(k: Look) -> Array[Vector3]:
	var sh := (0.153 if k.woman else 0.174) + 0.008 * maxf(k.heavy, 0.0)
	var hip := 0.088 if k.woman else 0.085
	var out: Array[Vector3] = [Vector3(0, 0.93, 0), Vector3(0, 1.06, 0.012), Vector3(0, 1.24, 0.012), Vector3(0, 1.50, 0.010)]
	for s: float in [-1.0, 1.0]:
		out.append_array([Vector3(s * sh, 1.395, 0.012), Vector3(s * (sh + 0.022), 1.115, 0.016)])
	for s: float in [-1.0, 1.0]:
		out.append_array([Vector3(s * hip, 0.90, 0), Vector3(s * hip * 1.02, 0.485, 0.0), Vector3(s * hip * 1.02, 0.085, 0.012)])
	return out


# ---------------------------------------------------------------- the mesh

class Skin_:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var i := PackedInt32Array()

	func put(at: Vector3, col: Color, t: Vector2, what: float, more: float, b0: int, b1: int, w1: float) -> void:
		v.append(at)
		n.append(Vector3.ZERO)
		c.append(col)
		uv.append(t)
		uv2.append(Vector2(what, more))
		b.append_array([b0, b1, 0, 0])
		w.append_array([1.0 - w1, w1, 0.0, 0.0])

	## Joins a grid of points put in rows, `cols` to a row; the last point of a row is the first again when `round_`.
	func grid(first: int, rows: int, cols: int, inside: Vector3, round_ := true) -> void:
		# Which way out is, by the middle row's first face.
		var out := 0.0
		for r in rows - 1:
			for k in range(0, cols - 1, 2):
				var a := first + r * cols + k
				var m := (v[a] + v[a + 1] + v[a + cols]) / 3.0
				out += (v[a + 1] - v[a]).cross(v[a + cols] - v[a]).dot(m - Vector3(inside.x, m.y if inside.y < -50.0 else inside.y, inside.z))
		for r in rows - 1:
			for k in cols - 1:
				var a := first + r * cols + k
				var q := [a, a + 1, a + cols, a + 1, a + cols + 1, a + cols]
				if out > 0.0:
					q = [a, a + cols, a + 1, a + 1, a + cols, a + cols + 1]
				i.append_array(q)
				for t: int in [0, 3]:
					var fn := (v[q[t + 2]] - v[q[t]]).cross(v[q[t + 1]] - v[q[t]])
					for e in 3:
						n[q[t + e]] += fn
		if round_:
			for r in rows:
				var a := first + r * cols
				var s := n[a] + n[a + cols - 1]
				n[a] = s
				n[a + cols - 1] = s

	func mesh() -> ArrayMesh:
		for k in n.size():
			n[k] = n[k].normalized() if n[k].length_squared() > 0.0 else Vector3.UP
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_BONES] = b
		a[Mesh.ARRAY_WEIGHTS] = w
		a[Mesh.ARRAY_INDEX] = i
		# With simpler versions of itself, which the engine takes when somebody is small on the screen.
		var m := ImporterMesh.new()
		m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		return Plain.with_lods(m)


## A sleeve of rings standing one on another. Each row: [middle, half width, half depth, bone, next bone, share of the next].
static func _rings(s: Skin_, rows: Array, cols: int, col: Color, what: float, more := 0.0, square := 2.0, shape := Callable()) -> void:
	var first := s.v.size()
	for q: Array in rows:
		var mid: Vector3 = q[0]
		for k in cols + 1:
			var a := TAU * k / cols - PI
			var x := sin(a)
			var z := -cos(a)
			if square != 2.0:
				var m := pow(pow(absf(x), square) + pow(absf(z), square), -1.0 / square)
				x *= m
				z *= m
			var p := mid + Vector3(x * float(q[1]), 0, z * float(q[2]))
			if shape.is_valid():
				p = shape.call(p, a)
			s.put(p, col, Vector2(a * (float(q[1]) + float(q[2])) * 0.5, p.y), what, more, q[3], q[4], q[5])
	s.grid(first, rows.size(), cols + 1, Vector3((rows[0][0] as Vector3).x, -99.0, (rows[0][0] as Vector3).z))


static func _ball(s: Skin_, at: Vector3, r: Vector3, col: Color, what: float, bone: int, cols := 12, rows := 8) -> void:
	var first := s.v.size()
	for j in rows + 1:
		var t := PI * j / rows
		for k in cols + 1:
			var a := TAU * k / cols
			var d := Vector3(sin(t) * sin(a), cos(t), -sin(t) * cos(a))
			s.put(at + d * r, col, Vector2(d.x * r.x, d.y * r.y), what, 0.0, bone, bone, 0.0)
	s.grid(first, rows + 1, cols + 1, at)


static func _bump(x: float, y: float, cx: float, cy: float, rx: float, ry: float) -> float:
	var a := (x - cx) / rx
	var b := (y - cy) / ry
	return exp(-(a * a + b * b))


static func _build(k: Look, at: Array[Vector3]) -> ArrayMesh:
	var s := Skin_.new()
	var skin := k.skin.srgb_to_linear()
	_torso(s, k, at)
	_legs(s, k, at)
	_arms(s, k, at, skin)
	_head(s, k, skin)
	_hair(s, k)
	_things(s, k, at)
	return s.mesh()


static func _torso(s: Skin_, k: Look, at: Array[Vector3]) -> void:
	var h := k.heavy
	var fat := maxf(h, 0.0)
	var thin := minf(h, 0.0)
	var top := k.top.srgb_to_linear()
	var loose: float = {Look.JACKET: 0.013, Look.ZIP: 0.014, Look.VEST: 0.016, Look.UNIFORM: 0.007}.get(k.cut, 0.004)
	var sh := absf(at[ARM_L].x)
	var hip := (0.170 if k.woman else 0.160) + 0.030 * fat + 0.012 * thin
	var waist := (0.122 if k.woman else 0.140) + 0.052 * fat + 0.012 * thin
	var chest := (0.140 if k.woman else 0.158) + 0.028 * fat + 0.010 * thin
	var deep := 0.100 + 0.030 * fat + 0.008 * thin
	# From the hem to the collar.
	var pts := [[0.86, hip - 0.004, deep + 0.012], [0.93, hip, deep + 0.014], [1.00, lerpf(hip, waist, 0.55), deep + 0.006 + 0.012 * fat], [1.07, waist, deep + 0.022 * fat], [1.14, lerpf(waist, chest, 0.4), deep + 0.003 + 0.014 * fat], [1.21, chest - 0.004, deep + 0.010], [1.28, chest + 0.006, deep + 0.014], [1.345, sh - 0.004, deep + 0.006], [1.395, sh + 0.002, deep - 0.012], [1.426, sh - 0.022, deep - 0.030], [1.450, 0.104, 0.070], [1.470, 0.060, 0.061]]
	var rows := []
	var hem := k.hem
	if hem < 0.86:
		# A coat hangs from the hips and stands off them a little.
		var n := maxi(1, int((0.86 - hem) / 0.08))
		for i in n:
			var y := lerpf(hem, 0.86, float(i) / n)
			var out := (0.86 - y) * 0.10
			rows.append([Vector3(0, y, 0.006), hip + loose + out + 0.013, deep + 0.028 + loose + out, HIPS, THIGH_L, 0.0])
	for q: Array in pts:
		var y: float = q[0]
		if y < hem - 0.001:
			continue
		var b := [HIPS, SPINE, clampf((y - 0.95) / 0.10, 0.0, 1.0)]
		if y > 1.06:
			b = [SPINE, CHEST, clampf((y - 1.08) / 0.14, 0.0, 1.0)]
		var off := loose + 0.013 * smoothstep(1.06, 0.98, y)
		rows.append([Vector3(0, y, 0.008), float(q[1]) + off, float(q[2]) + off, b[0], b[1], b[2]])
	if hem > 0.86:
		rows.push_front([Vector3(0, hem, 0.008), hip + loose + 0.013, deep + 0.027 + loose, HIPS, SPINE, 0.0])
	# It hangs outside whatever the legs are in: see _legs for how far out that is.
	var legs := absf(at[THIGH_L].x) + 0.085 * (1.0 + 0.24 * fat + 0.10 * thin) + 0.004 + 0.012
	for q: Array in rows:
		q[1] = maxf(q[1], legs - 0.10 * maxf(0.0, (q[0] as Vector3).y - 0.90))
	# The bottom edge turns under.
	var f: Array = rows[0].duplicate()
	f[0] = f[0] + Vector3(0, 0.012, 0)
	f[1] -= 0.02
	f[2] -= 0.02
	rows.push_front(f)
	var bust := (0.030 + 0.012 * fat) if k.woman else 0.007 + 0.012 * fat
	var belly := 0.050 * fat * (0.8 if k.woman else 1.25) + 0.006
	var seat := 0.018 if k.woman else 0.012
	var shape := func(p: Vector3, a: float) -> Vector3:
		if absf(a) < PI / 2.0:
			p.z -= bust * (_bump(p.x, p.y, 0.074, 1.262, 0.052, 0.055) + _bump(p.x, p.y, -0.074, 1.262, 0.052, 0.055))
			p.z -= belly * _bump(p.x, p.y, 0.0, 1.045, 0.13, 0.10)
		else:
			p.z += seat * (_bump(p.x, p.y, 0.075, 0.885, 0.07, 0.07) + _bump(p.x, p.y, -0.075, 0.885, 0.07, 0.07))
			p.z -= 0.012 * _bump(p.x, p.y, 0.0, 1.09, 0.12, 0.09)      # the small of the back
		# Shoulders slope to the arms.
		if p.y > 1.36:
			p.y -= 0.10 * maxf(0.0, absf(p.x) - 0.08) * smoothstep(1.36, 1.43, p.y)
		return p
	var first := s.v.size()
	_rings(s, rows, 26, top, 2.0, 0.0, 2.35, shape)
	if hem < 0.80:
		_follow(s, first, 0.86)
	# A collar, or the hood that lies behind one.
	if k.cut in [Look.SHIRT, Look.JACKET, Look.UNIFORM, Look.PLAID]:
		var col := top if k.cut != Look.JACKET else k.under.srgb_to_linear()
		# Whoever has a thick neck has a wider one: it never comes through.
		var w := _neck(k)
		_rings(s, [[Vector3(0, 1.440, 0.010), maxf(0.076, w + 0.022), maxf(0.066, w + 0.011), CHEST, HEAD, 0.0], [Vector3(0, 1.468, 0.014), maxf(0.071, w + 0.017), maxf(0.068, w + 0.0145), CHEST, HEAD, 0.15], [Vector3(0, 1.492, 0.015), maxf(0.066, w + 0.013), maxf(0.064, w + 0.014), CHEST, HEAD, 0.35], [Vector3(0, 1.494, 0.015), maxf(0.060, w + 0.007), maxf(0.058, w + 0.008), CHEST, HEAD, 0.35], [Vector3(0, 1.462, 0.012), 0.058, 0.056, CHEST, HEAD, 0.0]], 16, col, 6.0)
	elif k.cut == Look.ZIP:
		_ball(s, Vector3(0, 1.425, 0.085), Vector3(0.115, 0.060, 0.050), top, 2.0, CHEST, 14, 7)


## Half as wide as the neck is.
static func _neck(k: Look) -> float:
	return (0.047 if k.woman else 0.056) + 0.003 * float(k.f.neck) + 0.006 * maxf(k.heavy, 0.0)


## Cloth that hangs below the hips goes with the thigh on its side.
static func _follow(s: Skin_, first: int, from: float) -> void:
	for i in range(first, s.v.size()):
		var p := s.v[i]
		if p.y < from:
			s.b[i * 4] = HIPS
			s.b[i * 4 + 1] = THIGH_L
			s.b[i * 4 + 2] = THIGH_R
			var k := 0.92 * smoothstep(from, from - 0.16, p.y)
			var right := smoothstep(-0.09, 0.09, p.x)
			s.w[i * 4] = 1.0 - k
			s.w[i * 4 + 1] = k * (1.0 - right)
			s.w[i * 4 + 2] = k * right


static func _legs(s: Skin_, k: Look, at: Array[Vector3]) -> void:
	var fat := maxf(k.heavy, 0.0)
	var m := 1.0 + 0.24 * fat + 0.10 * minf(k.heavy, 0.0)
	var col := k.bottom.srgb_to_linear()
	var bare := k.skin.srgb_to_linear()
	var skirt := k.leg in ["skirt", "dress"]
	var hip := (0.170 if k.woman else 0.160) + 0.030 * fat + 0.012 * minf(k.heavy, 0.0)
	var deep := 0.114 + 0.030 * fat
	if skirt:
		var long: float = 0.46 + 0.10 * float(k.f.nose)
		var rows := []
		for i in 7:
			var y := lerpf(long, 0.99, i / 6.0)
			var out := (0.90 - minf(y, 0.90)) * 0.16
			var nip := 0.022 * smoothstep(0.90, 0.99, y)
			rows.append([Vector3(0, y, 0.006), hip + 0.006 + out - nip, deep + 0.008 + out - nip, HIPS, SPINE, 0.0])
		var first := s.v.size()
		_rings(s, rows, 24, col, 3.0, 0.0, 2.2)
		_follow(s, first, 0.90)
	else:
		# The seat, which the legs come out of.
		_rings(s, [[Vector3(0, 0.80, 0.004), 0.02, 0.05, HIPS, SPINE, 0.0], [Vector3(0, 0.835, 0.006), hip * 0.86, deep * 0.92, HIPS, SPINE, 0.0], [Vector3(0, 0.89, 0.008), hip - 0.002, deep, HIPS, SPINE, 0.0], [Vector3(0, 0.96, 0.008), hip - 0.010, deep - 0.010, HIPS, SPINE, 0.0], [Vector3(0, 1.02, 0.006), hip - 0.022, deep - 0.018, HIPS, SPINE, 0.5]], 22, col, 3.0, 1.0 if k.leg == "jeans" else 0.0, 2.3)
	for side in 2:
		var th: int = [THIGH_L, THIGH_R][side]
		var hp := at[th]
		var kn := at[th + 1]
		var an := at[th + 2]
		var covered := not skirt and k.leg != "shorts"
		var wide := 0.012 if k.leg == "trousers" else 0.004
		var rows := []
		for q: Array in [[0.895, 0.083, 0.094], [0.83, 0.084, 0.096], [0.74, 0.077, 0.086], [0.63, 0.068, 0.076], [0.54, 0.060, 0.066], [0.485, 0.056, 0.061], [0.43, 0.053, 0.058], [0.35, 0.052, 0.060], [0.24, 0.043, 0.050], [0.14, 0.034, 0.040], [0.095, 0.032, 0.040]]:
			var y: float = q[0]
			var p: Vector3 = hp.lerp(kn, clampf((hp.y - y) / (hp.y - kn.y), 0.0, 1.0)) if y > kn.y else kn.lerp(an, (kn.y - y) / (kn.y - an.y))
			p.y = y
			p.z += 0.010 * smoothstep(0.50, 0.33, y) * smoothstep(0.10, 0.33, y)     # the calf
			var b := [HIPS, th, clampf((0.93 - y) / 0.11, 0.0, 1.0)]
			if y < 0.62:
				b = [th, th + 1, clampf((0.545 - y) / 0.12, 0.0, 1.0)]
			var g := m if y > 0.3 else lerpf(1.0, m, 0.5)
			rows.append([p, float(q[1]) * g, float(q[2]) * g, b[0], b[1], b[2]])
		if covered:
			var cloth := []
			for q: Array in rows:
				var c: Array = q.duplicate()
				var y: float = (c[0] as Vector3).y
				c[1] = maxf(float(c[1]) + 0.004, 0.0) + wide * smoothstep(0.8, 0.2, y)
				c[2] = float(c[2]) + 0.004 + wide * smoothstep(0.8, 0.2, y)
				if y < 0.2:
					c[1] = maxf(c[1], 0.046 + wide)
					c[2] = maxf(c[2], 0.056 + wide)
				cloth.append(c)
			var e: Array = cloth[-1].duplicate()
			e[0] = Vector3((e[0] as Vector3).x, 0.052, (e[0] as Vector3).z)
			e[1] = float(e[1]) + 0.004
			e[2] = float(e[2]) + 0.006
			cloth.append(e)
			_rings(s, cloth, 14, col, 3.0, 1.0 if k.leg == "jeans" else 0.0)
		else:
			if k.leg == "shorts":
				var cloth := []
				for q: Array in rows.slice(0, 5):
					var c: Array = q.duplicate()
					c[1] = float(c[1]) + 0.010
					c[2] = float(c[2]) + 0.012
					cloth.append(c)
				_rings(s, cloth, 14, col, 3.0)
			# Under a skirt the leg starts at the thigh, so that it stays covered when they sit.
			_rings(s, rows.slice(3 if skirt else 0), 14, bare, 0.0)
		# The shoe: rings along the foot, laid on their side.
		var sh := k.shoes.srgb_to_linear()
		var first := s.v.size()
		var x := an.x
		var foot: int = th + 2
		var heel := 0.018 if skirt else 0.0
		var plan := [[0.077, 0.001, 0.045, 0.040], [0.075, 0.014, 0.020, 0.060], [0.072, 0.030, 0.012, 0.085], [0.030, 0.034, 0.010, 0.108], [-0.030, 0.036, 0.010, 0.094], [-0.090, 0.043, 0.010, 0.070], [-0.140, 0.043, 0.012, 0.055], [-0.178, 0.032, 0.016, 0.045], [-0.190, 0.014, 0.022, 0.036], [-0.194, 0.001, 0.036, 0.028]]
		for q: Array in plan:
			for j in 13:
				var a := TAU * j / 12.0 - PI
				var lo: float = float(q[2]) - 0.010
				var hi: float = q[3]
				var cy := (lo + hi) / 2.0
				var up := cos(a)
				var px := sin(a) * float(q[1]) * (1.0 if up < 0.2 else 1.0 - 0.35 * up * up)
				var py := cy + (hi - cy) * signf(up) * pow(absf(up), 0.6)
				var sole := py < 0.022
				s.put(Vector3(x + px, py + heel * smoothstep(-0.08, 0.06, float(q[0])), an.z + float(q[0]) - 0.004), Color(0.02, 0.02, 0.02) if sole and k.shoes.v < 0.5 else (sh if not sole else Color(0.5, 0.49, 0.46)), Vector2(px, py), 5.0, 0.0, foot, foot, 0.0)
		s.grid(first, plan.size(), 13, Vector3(x, 0.045, an.z - 0.05))


static func _arms(s: Skin_, k: Look, at: Array[Vector3], skin: Color) -> void:
	var fat := maxf(k.heavy, 0.0)
	var m := (0.90 if k.woman else 1.04) * (1.0 + 0.22 * fat + 0.10 * minf(k.heavy, 0.0))
	var top := k.top.srgb_to_linear()
	if k.cut == Look.VEST:
		top = k.under.srgb_to_linear() if k.sleeve > 0.9 else Color(0.05, 0.07, 0.12)
	var loose: float = 0.012 if k.cut in [Look.JACKET, Look.ZIP, Look.VEST] else 0.006
	for side in 2:
		var up: int = [ARM_L, ARM_R][side]
		var sg := -1.0 if side == 0 else 1.0
		var a := at[up]
		var el := at[up + 1]
		var wr := el + Vector3(sg * 0.008, -0.255, -0.006)
		var rows := []
		for q: Array in [[1.415, 0.012, 0.024], [1.408, 0.030, 0.040], [1.385, 0.045, 0.053], [1.34, 0.049, 0.055], [1.26, 0.044, 0.049], [1.17, 0.040, 0.043], [1.115, 0.037, 0.040], [1.06, 0.037, 0.041], [0.99, 0.033, 0.037], [0.91, 0.026, 0.029], [0.862, 0.023, 0.026]]:
			var y: float = q[0]
			var p := a.lerp(el, (a.y - y) / (a.y - el.y)) if y > el.y else el.lerp(wr, (el.y - y) / (el.y - wr.y))
			p.y = y
			p.x -= sg * 0.024 * smoothstep(1.32, 1.41, y)
			var b := [CHEST, up, clampf((1.450 - y) / 0.08, 0.0, 1.0)]
			if y < 1.25:
				b = [up, up + 1, clampf((1.165 - y) / 0.10, 0.0, 1.0)]
			rows.append([p, float(q[1]) * m, float(q[2]) * m, b[0], b[1], b[2]])
		var last := 0
		if k.sleeve > 0.9:
			last = rows.size()
		elif k.sleeve > 0.2:
			last = 5
		if last > 0:
			var cloth := []
			for q: Array in rows.slice(0, last):
				var c: Array = q.duplicate()
				c[1] = float(c[1]) + loose
				c[2] = float(c[2]) + loose
				cloth.append(c)
			var e: Array = cloth[-1].duplicate()
			e[1] = float(e[1]) - 0.008
			e[2] = float(e[2]) - 0.008
			e[0] = (e[0] as Vector3) + Vector3(0, 0.006, 0)
			cloth.append(e)
			_rings(s, cloth, 12, top, 2.0, 1.0)
		if last < rows.size():
			_rings(s, rows.slice(maxi(0, last - 2)), 12, skin, 0.0)
		# The hand: a palm, four fingers held together and curled a little, and a thumb.
		var h := wr
		_rings(s, [[h + Vector3(0, 0.018, 0), 0.020 * m, 0.024 * m, up + 1, up + 1, 0.0], [h + Vector3(0, -0.015, 0), 0.016, 0.034, up + 1, up + 1, 0.0], [h + Vector3(0, -0.055, -0.002), 0.015, 0.041, up + 1, up + 1, 0.0], [h + Vector3(-sg * 0.003, -0.090, -0.004), 0.013, 0.038, up + 1, up + 1, 0.0]], 12, skin, 0.0, 0.0, 2.4)
		for j in 4:
			var z := -0.030 + j * 0.0175
			var long: float = [0.066, 0.076, 0.070, 0.054][j]
			_rings(s, [[h + Vector3(-sg * 0.003, -0.082, z), 0.0088, 0.0088, up + 1, up + 1, 0.0], [h + Vector3(-sg * 0.007, -0.088 - long * 0.45, z), 0.0082, 0.0080, up + 1, up + 1, 0.0], [h + Vector3(-sg * 0.018, -0.088 - long * 0.85, z), 0.0074, 0.0070, up + 1, up + 1, 0.0], [h + Vector3(-sg * 0.022, -0.088 - long * 0.95, z), 0.003, 0.003, up + 1, up + 1, 0.0]], 6, skin, 0.0)
		_rings(s, [[h + Vector3(-sg * 0.002, -0.018, -0.026), 0.011, 0.012, up + 1, up + 1, 0.0], [h + Vector3(-sg * 0.010, -0.052, -0.050), 0.0095, 0.0105, up + 1, up + 1, 0.0], [h + Vector3(-sg * 0.016, -0.085, -0.056), 0.0078, 0.0085, up + 1, up + 1, 0.0], [h + Vector3(-sg * 0.018, -0.094, -0.056), 0.003, 0.003, up + 1, up + 1, 0.0]], 6, skin, 0.0)


## The surface of the head in a direction from its middle: `x` across, `y` up, `z` back. With `grown`, the skull only,
## for hair to lie on.
static func _skull(k: Look, d: Vector3, face: bool) -> Vector3:
	var f := k.f
	var x := d.x * (0.0735 + 0.0035 * float(f.wide))
	var y := d.y * (0.118 + 0.004 * float(f.long))
	var z := d.z * 0.096
	# Fuller at the back, narrower at the temples than at the cheekbones.
	if d.z > 0.0:
		z *= 1.06
		z += 0.008 * _bump(d.y, 0.0, 0.25, 0.0, 0.5, 1.0) * d.z
	if y < 0.0:
		# The jaw: in toward the chin, and flat below it.
		var t := clampf(-y / 0.118, 0.0, 1.0)
		x *= 1.0 - (0.34 - 0.07 * float(f.jaw)) * t * t
		if d.z > 0.0:
			z *= 1.0 - 0.52 * smoothstep(0.35, 1.0, t)
		y += 0.010 * t * t
	if not face or d.z > 0.15:
		return Vector3(x, y, z)
	var ax := absf(x)
	var out := 0.0
	out -= 0.0085 * _bump(ax, y, 0.031, 0.000, 0.016, 0.011) * (1.0 + 0.25 * float(f.eye))          # the sockets
	out += 0.0042 * _bump(ax, y, 0.0315, -0.0005, 0.0125, 0.0085)                                      # and the eyes in them
	out += (0.0042 + 0.0022 * float(f.brow)) * _bump(ax, y, 0.028, 0.018, 0.024, 0.008)
	out += 0.0050 * (1.0 + 0.6 * float(f.cheek)) * _bump(ax, y, 0.046, -0.022, 0.018, 0.016)
	# The nose: a ridge growing down to the tip, and wings beside it.
	var run := clampf((0.008 - y) / 0.040, 0.0, 1.0) * smoothstep(-0.0445, -0.0355, y)
	out += (0.0060 + 0.0165 * run * (1.0 + 0.24 * float(f.nose))) * exp(-pow(ax / (0.0070 + 0.0035 * run + 0.0014 * float(f.bridge)), 2.0)) * smoothstep(0.022, 0.004, y) * smoothstep(-0.0445, -0.0345, y)
	out += 0.0062 * _bump(ax, y, 0.0105 + 0.0015 * float(f.nostril), -0.0335, 0.0055 + 0.001 * float(f.nostril), 0.0060)
	# Lips over the teeth, the line between them, the dip under them, the chin.
	out += 0.0055 * _bump(ax, y, 0.0, -0.058, 0.026, 0.017)
	out += (0.0026 + 0.0012 * float(f.lip)) * (_bump(ax, y, 0.0, -0.0555, 0.018, 0.0032) + 1.2 * _bump(ax, y, 0.0, -0.0650, 0.015, 0.0036))
	out -= 0.0026 * _bump(ax, y, 0.0, -0.0600, 0.021, 0.0016)
	out -= 0.0036 * _bump(ax, y, 0.0, -0.0755, 0.018, 0.005)
	out += (0.0068 + 0.0032 * float(f.chin)) * _bump(ax, y, 0.0, -0.0925, 0.019, 0.013)
	return Vector3(x, y, z - out)


## Where the grid of the head has its points: close together over the face, wide apart behind.
static func _lon(i: int, n: int) -> float:
	var t := 2.0 * i / n - 1.0
	return PI * (t * 0.42 + t * t * t * 0.58)


static func _lat(j: int, n: int) -> float:
	var t := float(j) / n
	# From the crown to under the chin, closest between the brows and the mouth.
	var u := t - 0.055 * sin(TAU * (t - 0.09)) - 0.055 * sin(TAU * 0.09)
	return clampf(u, 0.0, 1.0) * PI


static func _head(s: Skin_, k: Look, skin: Color) -> void:
	const COLS := 44
	const ROWS := 46
	var mid := Vector3(0, FACE, 0)
	var first := s.v.size()
	for j in ROWS + 1:
		var la := _lat(j, ROWS)
		for i in COLS + 1:
			var lo := _lon(i, COLS)
			var d := Vector3(sin(la) * sin(lo), cos(la), -sin(la) * cos(lo))
			var p := _skull(k, d, true)
			s.put(mid + p, skin, Vector2(p.x, p.y), 1.0, 1.0 if d.z < 0.1 and p.z < 0.0 else 0.0, HEAD, HEAD, 0.0)
	s.grid(first, ROWS + 1, COLS + 1, mid)
	# Neck.
	var w := _neck(k)
	_rings(s, [[Vector3(0, 1.425, 0.016), w + 0.030, w + 0.012, CHEST, HEAD, 0.0], [Vector3(0, 1.462, 0.016), w + 0.012, w + 0.008, CHEST, HEAD, 0.1], [Vector3(0, 1.50, 0.015), w, w + 0.002, CHEST, HEAD, 0.45], [Vector3(0, 1.53, 0.014), w, w + 0.004, CHEST, HEAD, 0.9], [Vector3(0, 1.57, 0.012), w - 0.004, w + 0.004, HEAD, HEAD, 0.0]], 18, skin, 0.0)
	if k.hair_style == "scarf":
		return
	for side: float in [-1.0, 1.0]:
		var e := s.v.size()
		var big := 1.0 + 0.10 * float(k.f.ear)
		for j in 7:
			var r := j / 6.0
			for i in 13:
				var a := TAU * i / 12.0
				var y := cos(a) * 0.031 * r * big * (1.0 if cos(a) > 0.0 else 0.92)
				var z := -sin(a) * (0.018 + 0.004 * cos(a)) * r * big
				# A rim, a hollow inside it, and the back of the ear leaning off the head.
				var rim := 0.0045 * smoothstep(0.55, 0.85, r) * (1.0 - smoothstep(0.93, 1.0, r)) - 0.003 * (1.0 - smoothstep(0.0, 0.5, r))
				s.put(mid + Vector3(side * (0.0745 + 0.0035 * float(k.f.wide) + rim + maxf(z, -0.004) * 0.45 - 0.006 * smoothstep(0.93, 1.0, r)), y - 0.012, z + 0.012), skin * (0.86 if r < 0.5 else 1.0), Vector2(z, y), 0.0, 0.0, HEAD, HEAD, 0.0)
		s.grid(e, 7, 13, mid + Vector3(side * 0.05, -0.012, 0.012))


## Hair lies on the skull in a shell: how thick it is at a place, from the style. Under nothing, no hair.
static func _thick(k: Look, d: Vector3, p: Vector3, r: float) -> float:
	var ax := absf(p.x)
	# The hairline: high over the brow, down before the ears, round them and low on the neck.
	var front := 0.060 - 0.14 * maxf(0.0, ax - 0.034) + (0.012 * k.age * _bump(ax, 0.0, 0.040, 0.0, 0.014, 1.0) if not k.woman else 0.0)
	front += 0.004 * r
	var line := front if d.z < -0.05 else lerpf(-0.004 if d.z < 0.32 else -0.060, -0.066, smoothstep(0.2, 0.75, d.z))
	if d.z < 0.10 and d.z > -0.42 and ax > 0.056:
		line = minf(line, -0.004 if not k.woman else 0.010)       # sideburns
	var in_ := smoothstep(0.0, 0.013, p.y - line)
	match k.hair_style:
		"none", "scarf": return -0.01
		"ring": return -0.006 + in_ * 0.012 * smoothstep(0.058, 0.040, p.y) * smoothstep(-0.35, -0.10, d.z)
		"buzz": return -0.004 + in_ * 0.0065
		"short": return -0.005 + in_ * (0.012 + 0.012 * smoothstep(0.02, 0.10, p.y) + 0.004 * r)
		"side": return -0.005 + in_ * (0.010 + 0.022 * smoothstep(0.02, 0.10, p.y) * (0.65 + 0.5 * smoothstep(0.03, -0.05, p.x)) + 0.003 * r)
		"curly": return -0.005 + in_ * (0.022 + 0.014 * smoothstep(0.0, 0.10, p.y) + 0.014 * r)
		"afro": return -0.005 + in_ * (0.055 + 0.018 * smoothstep(-0.02, 0.10, p.y) + 0.007 * r)
		"tail", "bun": return -0.005 + in_ * (0.010 + 0.002 * r)
	return -0.005 + in_ * (0.016 + 0.006 * smoothstep(0.03, 0.10, p.y) + 0.002 * r)      # bob, long


static func _hair(s: Skin_, k: Look) -> void:
	var col := k.hair.srgb_to_linear()
	var mid := Vector3(0, FACE, 0)
	var noise := FastNoiseLite.new()
	noise.seed = int(k.tall * 1e5)
	noise.frequency = 34.0 if k.hair_style in ["curly", "afro"] else 18.0
	const COLS := 40
	const ROWS := 26
	if k.hair_style not in ["none", "scarf"] and k.hat not in ["helmet", "beanie", "fire"]:
		var first := s.v.size()
		for j in ROWS + 1:
			var la := PI * 0.80 * j / ROWS
			for i in COLS + 1:
				var lo := TAU * i / COLS - PI
				var d := Vector3(sin(la) * sin(lo), cos(la), -sin(la) * cos(lo))
				var p := _skull(k, d, false)
				var t := _thick(k, d, p, noise.get_noise_3dv(d * (1.0 if i < COLS else 1.0)))
				if k.hat != "":
					t = minf(t, 0.007)
				s.put(mid + p + d * t, col, Vector2(atan2(p.x, -p.z) * 0.08, p.y), 4.0, 0.0, HEAD, HEAD, 0.0)
		s.grid(first, ROWS + 1, COLS + 1, mid)
	if k.hair_style in ["bob", "long"]:
		# What hangs: a curtain from the temples round the back, over the shoulders if it is long.
		var low := 1.505 if k.hair_style == "bob" else 1.36 + 0.05 * float(k.f.long)
		var first := s.v.size()
		for layer in 2:
			for j in 10:
				var y := lerpf(FACE + 0.035, low, j / 9.0)
				for i in 25:
					var a := lerpf(-2.0, 2.0, i / 24.0)
					var r := 0.074 + 0.016 * smoothstep(0.0, 4.0, j) + 0.005 * sin(a * 9.0 + y * 20.0) * (j / 9.0) + 0.004 * j / 9.0
					var under := clampf((1.52 - y) / 0.10, 0.0, 1.0)
					var p := Vector3(sin(a) * (r - 0.004), 0, cos(a) * (r + 0.018 + 0.022 * under))
					p.y = y + 0.02 * absf(sin(a)) * j / 9.0
					if layer == 1:
						p.x *= 0.86
						p.z *= 0.84
					s.put(p, col * (1.0 if layer == 0 else 0.6), Vector2(a * 0.09, y), 4.0, 0.0, HEAD, CHEST, 0.75 * under)
			s.grid(first + layer * 250, 10, 25, Vector3(0, -99, 0) if layer == 0 else Vector3(0, -99, 0.4), false)
	elif k.hair_style == "tail":
		_ball(s, mid + Vector3(0, 0.030, 0.108), Vector3(0.020, 0.020, 0.018), Color(0.03, 0.03, 0.04), 5.0, HEAD, 10, 6)
		_rings(s, [[mid + Vector3(0, 0.030, 0.118), 0.016, 0.014, HEAD, HEAD, 0.0], [mid + Vector3(0, 0.000, 0.142), 0.026, 0.022, HEAD, HEAD, 0.0], [mid + Vector3(0, -0.06, 0.146), 0.027, 0.022, HEAD, HEAD, 0.0], [mid + Vector3(0, -0.13, 0.135), 0.020, 0.017, HEAD, CHEST, 0.4], [mid + Vector3(0, -0.19, 0.128), 0.006, 0.006, HEAD, CHEST, 0.6]], 12, col, 4.0)
	elif k.hair_style == "bun" and k.hat == "":
		_ball(s, mid + Vector3(0, 0.055, 0.105), Vector3(0.036, 0.034, 0.030), col, 4.0, HEAD, 14, 9)
	if k.hair_style == "scarf":
		var c := k.under.srgb_to_linear()
		var first := s.v.size()
		for j in ROWS + 1:
			var la := PI * 0.86 * j / ROWS
			for i in COLS + 1:
				var lo := TAU * i / COLS - PI
				var d := Vector3(sin(la) * sin(lo), cos(la), -sin(la) * cos(lo))
				var p := _skull(k, d, false)
				var open := (Vector2(p.x / 0.056, (p.y + 0.018) / 0.082)).length()
				var t := 0.013 if d.z > 0.0 else lerpf(-0.012, 0.013, smoothstep(0.94, 1.10, open))
				s.put(mid + p + d * t, c, Vector2(p.x, p.y + 1.0), 6.0, 0.0, HEAD, HEAD, 0.0)
		s.grid(first, ROWS + 1, COLS + 1, mid)
		_rings(s, [[Vector3(0, 1.53, 0.012), 0.066, 0.078, HEAD, CHEST, 0.2], [Vector3(0, 1.50, 0.010), 0.070, 0.078, HEAD, CHEST, 0.6], [Vector3(0, 1.45, 0.008), 0.110, 0.090, CHEST, HEAD, 0.0], [Vector3(0, 1.40, 0.004), 0.150, 0.122, CHEST, HEAD, 0.0], [Vector3(0, 1.36, 0.004), 0.155, 0.128, CHEST, HEAD, 0.0]], 24, c, 6.0)
	if k.beard > 0.5:
		var long := 0.004 + 0.022 * (k.beard - 0.5) * 2.0
		var first := s.v.size()
		for j in 19:
			var la := lerpf(PI * 0.50, PI * 0.93, j / 18.0)
			for i in 33:
				var lo := lerpf(-1.85, 1.85, i / 32.0)
				var d := Vector3(sin(la) * sin(lo), cos(la), -sin(la) * cos(lo))
				var p := _skull(k, d, true)
				var ax := absf(p.x)
				var edge := -0.047 - 0.10 * maxf(0.0, 0.040 - ax) * 0.4 + 0.9 * maxf(0.0, ax - 0.046)
				var on := smoothstep(0.0, 0.010, edge - p.y)
				var lip := _bump(ax, p.y, 0.0, -0.060, 0.026, 0.0085)
				# A moustache too.
				on = maxf(on, _bump(ax, p.y, 0.012, -0.0475, 0.016, 0.0042) * 1.1)
				on *= 1.0 - smoothstep(0.35, 0.75, lip)
				var t := -0.004 + clampf(on, 0.0, 1.0) * (0.004 + long * smoothstep(-0.05, -0.10, p.y) + 0.0035)
				s.put(mid + p + (d * Vector3(1, 1, 1)).normalized() * t, col, Vector2(p.x, p.y), 4.0, 0.0, HEAD, HEAD, 0.0)
		s.grid(first, 19, 33, mid, false)
	_hat(s, k, mid)


static func _dome(s: Skin_, k: Look, mid: Vector3, low: float, t: float, col: Color, what: float, tall := 1.0) -> void:
	var first := s.v.size()
	for j in 13:
		for i in 33:
			var lo := TAU * i / 32.0 - PI
			var la := acos(clampf(lerpf(1.0, low / 0.118, pow(j / 12.0, 1.6)), -1.0, 1.0))
			var d := Vector3(sin(la) * sin(lo), cos(la), -sin(la) * cos(lo))
			var p := _skull(k, d, false)
			p.y *= tall
			s.put(mid + p + d * t, col, Vector2(p.x, p.y), what, 0.0, HEAD, HEAD, 0.0)
	s.grid(first, 13, 33, mid)


## A flat brim: from the front round to `span` either side.
static func _brim(s: Skin_, mid: Vector3, y: float, span: float, out: float, drop: float, col: Color, what: float) -> void:
	for side: float in [1.0, -1.0]:
		var first := s.v.size()
		for j in 5:
			for i in 21:
				var a := lerpf(-span, span, i / 20.0)
				var e := cos(a / span * PI / 2.0) if span < 3.0 else 1.0
				var r := out * j / 4.0 * pow(maxf(e, 0.0), 0.6)
				var p := Vector3(sin(a) * (0.082 + r * 0.45), y - drop * (j / 4.0) - 0.010 * sin(a) * sin(a) * j / 4.0 + side * 0.0016, -cos(a) * (0.102 + r))
				s.put(mid + p, col, Vector2(p.x, p.z), what, 0.0, HEAD, HEAD, 0.0)
		s.grid(first, 5, 21, mid + Vector3(0, y - side * 5.0, 0), false)


static func _hat(s: Skin_, k: Look, mid: Vector3) -> void:
	match k.hat:
		"cap":
			var c := k.cap.srgb_to_linear()
			_dome(s, k, mid, 0.042, 0.012, c, 6.0, 1.04)
			_brim(s, mid, 0.046, 1.15, 0.070, 0.016, c * 0.8, 6.0)
		"beanie":
			_dome(s, k, mid, 0.036, 0.016, k.cap.srgb_to_linear(), 6.0, 1.10)
			var c := k.cap.srgb_to_linear() * 0.85
			_rings(s, [[mid + Vector3(0, 0.026, 0.002), 0.086, 0.110, HEAD, HEAD, 0.0], [mid + Vector3(0, 0.030, 0.002), 0.092, 0.117, HEAD, HEAD, 0.0], [mid + Vector3(0, 0.060, 0.002), 0.086, 0.110, HEAD, HEAD, 0.0]], 26, c, 6.0)
		"helmet":
			var c := Color(0.80, 0.80, 0.78) if k.age < 0.6 else Color(0.85, 0.52, 0.02)
			_dome(s, k, mid, 0.040, 0.026, c, 5.0, 1.12)
			_brim(s, mid, 0.044, 1.9, 0.050, 0.010, c, 5.0)
		"cycle":
			# A bicycle helmet: a shell that stands off the head, with a darker rim and dark slots along it.
			var c := k.cap.srgb_to_linear()
			_dome(s, k, mid, 0.050, 0.030, c, 5.0, 1.10)
			_dome(s, k, mid, 0.040, 0.024, Color(0.012, 0.012, 0.014), 6.0, 1.0)
			for x: float in [-0.045, 0.0, 0.045]:
				for z: float in [-0.055, 0.035]:
					var up := sqrt(maxf(0.0, 1.0 - pow(x / 0.112, 2.0) - pow(z / 0.135, 2.0)))
					_ball(s, mid + Vector3(x, 0.030 + 0.112 * up, z), Vector3(0.010, 0.012, 0.030), Color(0.012, 0.012, 0.014), 6.0, HEAD, 8, 6)
		"fire":
			var c := k.cap.srgb_to_linear()
			_dome(s, k, mid, 0.038, 0.030, c, 5.0, 1.22)
			_brim(s, mid, 0.042, 3.1, 0.058, 0.012, c, 5.0)
			_ball(s, mid + Vector3(0, 0.100, -0.138), Vector3(0.030, 0.038, 0.006), Color(0.45, 0.04, 0.03), 5.0, HEAD, 8, 6)
		"officer":
			var c := Color.html("141a2b").srgb_to_linear()
			_dome(s, k, mid, 0.044, 0.010, c, 6.0, 0.98)
			_rings(s, [[mid + Vector3(0, 0.066, 0.0), 0.086, 0.108, HEAD, HEAD, 0.0], [mid + Vector3(0, 0.100, -0.004), 0.118, 0.142, HEAD, HEAD, 0.0], [mid + Vector3(0, 0.112, -0.004), 0.112, 0.136, HEAD, HEAD, 0.0], [mid + Vector3(0, 0.122, 0.0), 0.010, 0.010, HEAD, HEAD, 0.0]], 26, c, 6.0)
			_brim(s, mid, 0.050, 1.1, 0.048, 0.024, Color(0.012, 0.012, 0.014), 5.0)
			_ball(s, mid + Vector3(0, 0.088, -0.132), Vector3(0.014, 0.018, 0.005), Color(0.55, 0.42, 0.12), 5.0, HEAD, 8, 6)


static func _things(s: Skin_, k: Look, at: Array[Vector3]) -> void:
	var mid := Vector3(0, FACE, 0)
	if k.glasses:
		var c := Color(0.015, 0.013, 0.012) if k.beard < 0.7 else Color(0.18, 0.12, 0.05)
		for side: float in [-1.0, 1.0]:
			var first := s.v.size()
			for i in 19:
				var a := TAU * i / 18.0
				for j in 5:
					var b := TAU * j / 4.0
					var r := 1.0 + 0.075 * cos(b)
					s.put(mid + Vector3(side * 0.0325 + cos(a) * 0.0225 * r, -0.004 + sin(a) * 0.0165 * r, -0.1035 + 0.0016 * sin(b) + 0.35 * pow(absf(cos(a) * 0.0225 * side + 0.0325) - 0.02, 2.0) * 6.0), c, Vector2.ZERO, 5.0, 0.0, HEAD, HEAD, 0.0)
			s.grid(first, 19, 5, mid + Vector3(side * 0.0325, -0.004, -0.10))
			for q: Array in [[Vector3(side * 0.055, 0.0, -0.098), Vector3(side * 0.077, -0.002, 0.004)], [Vector3(side * 0.0, 0.001, -0.108), Vector3(side * 0.011, -0.001, -0.106)]]:
				var a: Vector3 = mid + q[0]
				var b: Vector3 = mid + q[1]
				var u := (b - a).normalized().cross(Vector3.UP).normalized() * 0.0014
				var f := s.v.size()
				for p: Vector3 in [a, b]:
					for e: Vector3 in [u, Vector3(0, 0.0018, 0), -u, Vector3(0, -0.0018, 0), u]:
						s.put(p + e, c, Vector2.ZERO, 5.0, 0.0, HEAD, HEAD, 0.0)
				s.grid(f, 2, 5, (a + b) / 2.0)
	if k.carry == "pack":
		var c := k.under.srgb_to_linear() * 0.6
		var z := 0.150 + 0.03 * maxf(k.heavy, 0.0)
		_rings(s, [[Vector3(0, 1.03, z + 0.03), 0.02, 0.02, CHEST, CHEST, 0.0], [Vector3(0, 1.035, z + 0.03), 0.135, 0.070, SPINE, CHEST, 0.7], [Vector3(0, 1.16, z + 0.036), 0.148, 0.082, CHEST, CHEST, 0.0], [Vector3(0, 1.32, z + 0.022), 0.138, 0.066, CHEST, CHEST, 0.0], [Vector3(0, 1.415, z + 0.004), 0.110, 0.040, CHEST, CHEST, 0.0], [Vector3(0, 1.43, z + 0.004), 0.02, 0.01, CHEST, CHEST, 0.0]], 20, c, 6.0, 0.0, 3.6)
		for side: float in [-1.0, 1.0]:
			_strap(s, k, [Vector3(side * 0.095, 1.09, 0.09), Vector3(side * 0.128, 1.16, -0.02), Vector3(side * 0.105, 1.27, -0.176 - 0.03 * maxf(k.heavy, 0.0) - (0.022 if k.woman else 0.0)), Vector3(side * 0.095, 1.40, -0.130), Vector3(side * 0.092, 1.462, 0.01), Vector3(side * 0.085, 1.40, 0.115)], c * 0.7)
	elif k.carry == "bag":
		var c := Color.html(["4a2c1a", "1a1a1c", "6b2b27", "7a6a50"][int(k.tall * 1000.0) % 4]).srgb_to_linear()
		var hip := absf(at[ARM_R].x) + 0.045 + 0.03 * maxf(k.heavy, 0.0)
		_rings(s, [[Vector3(hip, 0.84, 0.03), 0.01, 0.01, HIPS, HIPS, 0.0], [Vector3(hip, 0.845, 0.03), 0.038, 0.125, HIPS, HIPS, 0.0], [Vector3(hip, 0.95, 0.03), 0.042, 0.135, HIPS, HIPS, 0.0], [Vector3(hip, 1.035, 0.03), 0.024, 0.118, HIPS, HIPS, 0.0], [Vector3(hip, 1.04, 0.03), 0.004, 0.05, HIPS, HIPS, 0.0]], 16, c, 5.0, 0.0, 3.5)
		_strap(s, k, [Vector3(hip, 1.03, -0.08), Vector3(0.10, 1.20, -0.178 - 0.03 * maxf(k.heavy, 0.0)), Vector3(-0.02, 1.33, -0.174 - 0.02 * maxf(k.heavy, 0.0)), Vector3(-0.070, 1.43, -0.118), Vector3(-0.100, 1.480, 0.0), Vector3(-0.02, 1.34, 0.142), Vector3(0.10, 1.18, 0.125), Vector3(hip, 1.03, 0.14)], c)


## A band of webbing through points, on the body.
static func _strap(s: Skin_, _k: Look, pts: Array, col: Color) -> void:
	var first := s.v.size()
	var curve := Curve3D.new()
	for i in pts.size():
		var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)) / 6.0
		curve.add_point(pts[i], -t, t)
	const N := 18
	for i in N + 1:
		var p := curve.sample_baked(curve.get_baked_length() * i / N)
		var side := Vector3(signf(p.x) if absf(p.x) > 0.02 else 1.0, 0, 0)
		var out := Vector3(p.x, 0, p.z).normalized()
		var over := smoothstep(1.40, 1.45, p.y)
		out = out.lerp(Vector3.UP, over).normalized()
		var wide := side.slide(out).normalized() * 0.017
		var b := [HIPS, SPINE, clampf((p.y - 0.95) / 0.10, 0.0, 1.0)] if p.y < 1.06 else [SPINE, CHEST, clampf((p.y - 1.08) / 0.14, 0.0, 1.0)]
		for q: Vector3 in [p - wide, p + out * 0.005 - wide * 0.8, p + out * 0.005 + wide * 0.8, p + wide]:
			s.put(q, col, Vector2(q.x, q.y), 6.0, 0.0, b[0], b[1], b[2])
	s.grid(first, N + 1, 4, Vector3(0, -99, 0.0), false)


# ---------------------------------------------------------------- moving

func _process(delta: float) -> void:
	_t += delta
	if _order:
		_lock.lock()
		var done := _order.done
		_lock.unlock()
		if done:
			_mesh = _order.mesh
			_order = null
			_show()


## Turns a joint toward a pose: x forward and back, y round, z out to the side.
func _to(bone: int, x: float, y := 0.0, z := 0.0, k := 1.0) -> void:
	var q: Vector3 = _pose.get(bone, Vector3.ZERO)
	q = q.lerp(Vector3(x, y, z), k)
	_pose[bone] = q
	skel.set_bone_pose_rotation(bone, Quaternion.from_euler(q))


func _hips(at: Vector3, k: float) -> void:
	skel.set_bone_pose_position(HIPS, skel.get_bone_pose_position(HIPS).lerp(at, k))


## A step on, at `v` metres a second. Standing still when it is nothing.
func walk(v: float, delta: float) -> void:
	if v < 0.08:
		stand(delta)
		return
	var g: Dictionary = look.gait
	var k := 1.0 - exp(-delta * 12.0)
	# Longer steps and quicker ones as they hurry; a stride is two steps.
	var stride: float = clampf(0.62 + 0.52 * v, 0.55, 2.1) * float(g.step) * look.tall
	_phase = fposmod(_phase + TAU * v * delta / stride, TAU)
	var run := smoothstep(2.0, 3.2, v)
	var a := clampf(stride / 1.42, 0.35, 1.25) * lerpf(0.43, 0.70, run)
	_hips(_at[HIPS] + Vector3(0.012 * float(g.sway) * sin(_phase), -0.012 - 0.030 * a + 0.018 * cos(2.0 * _phase) * a * 2.0, 0), k)
	_to(HIPS, 0.0, 0.10 * a * sin(_phase) * float(g.sway), 0.035 * float(g.sway) * sin(_phase), k)
	_to(SPINE, -float(g.stoop) - 0.03 - 0.12 * run, -0.06 * a * sin(_phase), -0.025 * float(g.sway) * sin(_phase), k)
	_to(CHEST, -float(g.stoop) * 0.6, -0.14 * a * sin(_phase) * float(g.swing), 0.0, k)
	_to(HEAD, float(g.stoop) * 1.3 + 0.02 + 0.10 * run, 0.06 * a * sin(_phase), 0.0, k)
	for side in 2:
		var p := _phase + (PI if side == 1 else 0.0)
		var sg := -1.0 if side == 0 else 1.0
		var th: int = [THIGH_L, THIGH_R][side]
		# The leg swings through bent and lands almost straight.
		var fwd := a * (sin(p) + 0.10)
		var bend := 0.09 + (0.95 + 0.7 * run) * a * maxf(0.0, cos(p + 0.35)) * smoothstep(-0.25, 0.35, cos(p + 0.35)) + 0.10 * maxf(0.0, sin(p + 0.9)) * a
		_to(th, fwd, -sg * float(g.toes) * 0.5, sg * 0.012, k)
		_to(th + 1, -bend, 0.0, 0.0, k)
		_to(th + 2, clampf(bend - fwd, -0.32, 0.30) + 0.16 * maxf(0.0, sin(p)) - 0.28 * maxf(0.0, -sin(p + 0.5)) * a, -sg * float(g.toes), 0.0, k)
		var arm: int = [ARM_L, ARM_R][side]
		var held := (phone and side == 1) or (umbrella and side == 1)
		if held:
			_hold(side, k)
		else:
			var sw := -sin(p) * a * 0.95 * float(g.swing)
			_to(arm, sw + 0.05, 0.0, sg * (0.075 + 0.05 * maxf(look.heavy, 0.0)), k)
			_to(arm + 1, float(g.elbow) + 0.30 * maxf(0.0, sw) + 1.1 * run, sg * 0.16, 0.0, k)
	_extras()


func _hold(side: int, k: float) -> void:
	var arm: int = [ARM_L, ARM_R][side]
	var sg := -1.0 if side == 0 else 1.0
	if umbrella:
		_to(arm, 0.55, 0.0, sg * 0.10, k)
		_to(arm + 1, 1.75, sg * 0.30, 0.0, k)
	else:
		_to(arm, 0.62 + 0.02 * sin(_t * 0.9), 0.0, sg * 0.06, k)
		_to(arm + 1, 1.45, sg * 0.55, 0.0, k)


## Standing: weight on one leg and then the other, breath, a look about.
func stand(delta: float) -> void:
	var k := 1.0 - exp(-delta * 6.0)
	var g: Dictionary = look.gait
	var w := clampf(1.6 * sin(_t * 0.17 + look.tall * 60.0), -1.0, 1.0)
	var breath := 0.010 * sin(_t * 1.5)
	_hips(_at[HIPS] + Vector3(0.022 * w, -0.008 - 0.004 * absf(w), 0.0), k)
	_to(HIPS, 0.0, 0.04 * w, -0.05 * w, k)
	_to(SPINE, -float(g.stoop) - 0.01, 0.0, 0.035 * w, k)
	_to(CHEST, -float(g.stoop) * 0.5 + breath, 0.0, 0.02 * w, k)
	var gaze := sin(_t * 0.23 + look.age * 40.0) + 0.6 * sin(_t * 0.61)
	_to(HEAD, float(g.stoop) + (-0.42 if phone else 0.03 * sin(_t * 0.4)), 0.0 if phone else 0.38 * clampf(gaze, -1.0, 1.0), 0.03 * sin(_t * 0.31), k * 0.5)
	for side in 2:
		var sg := -1.0 if side == 0 else 1.0
		var th: int = [THIGH_L, THIGH_R][side]
		var rest := maxf(0.0, -w * sg)      # the leg with no weight on it
		_to(th, 0.10 * rest, -sg * float(g.toes), sg * 0.04 + 0.05 * w, k)
		_to(th + 1, -0.24 * rest - 0.02, 0.0, 0.0, k)
		_to(th + 2, 0.13 * rest, -sg * 0.05, -0.02 * w, k)
		if side == 1 and (phone or umbrella):
			_hold(side, k)
		else:
			_to([ARM_L, ARM_R][side], 0.03 + 0.015 * sin(_t * 0.8 + side), 0.0, sg * (0.085 + 0.06 * maxf(look.heavy, 0.0)), k)
			_to([FORE_L, FORE_R][side], float(g.elbow) * 0.75, sg * 0.16, 0.0, k)
	_extras()


## On a chair, hands on the desk before them.
func sit(delta: float, seat := 0.47) -> void:
	var k := 1.0 - exp(-delta * 6.0)
	_hips(Vector3(0, seat / look.tall + 0.075, 0.02), k)
	_to(HIPS, 0.06, 0.0, 0.0, k)
	_to(SPINE, -0.10 - look.gait.stoop, 0.0, 0.0, k)
	_to(CHEST, -0.08 + 0.010 * sin(_t * 1.5), 0.0, 0.0, k)
	_to(HEAD, 0.02, 0.22 * sin(_t * 0.27 + look.age * 30.0) * sin(_t * 0.11), 0.0, k * 0.5)
	for side in 2:
		var sg := -1.0 if side == 0 else 1.0
		var th: int = [THIGH_L, THIGH_R][side]
		_to(th, 1.50, -sg * 0.08, 0.0, k)
		_to(th + 1, -1.46, 0.0, 0.0, k)
		_to(th + 2, 0.0, -sg * 0.08, 0.0, k)
		_to([ARM_L, ARM_R][side], 0.62 + 0.02 * sin(_t * 2.2 + side * 2.0), 0.0, sg * 0.10, k)
		_to([FORE_L, FORE_R][side], 1.05 + 0.04 * sin(_t * 3.1 + side), sg * 0.30, 0.0, k)


## On a bicycle: the hips, both hands and both feet at places given beside the machine; `back` is how far they lean.
func ride(delta: float, hip: Vector3, back: float, grips: Array[Vector3], feet: Array[Vector3], down: float) -> void:
	var k := 1.0 - exp(-delta * 10.0)
	var s := look.tall
	_hips(hip / s, 1.0)
	var pel := back * 0.45
	_to(HIPS, -pel, 0.0, 0.0, k)
	_to(SPINE, -back * 0.33, 0.0, 0.0, k)
	_to(CHEST, -back * 0.22 + 0.008 * sin(_t * 2.0), 0.0, 0.0, k)
	_to(HEAD, back * 0.80, 0.30 * sin(_t * 0.5 + s * 40.0) * (0.25 + 0.75 * down), 0.0, k * 0.5)
	for side in 2:
		var th: int = [THIGH_L, THIGH_R][side]
		var out := -1.0 if side == 0 else 1.0
		var leg := _bend(th, 0.415, 0.40, feet[side] / s, Vector3(out * 0.10, 0.0, -1.0))
		skel.set_bone_pose_rotation(th + 2, (leg.inverse() * Basis.from_euler(Vector3(-0.22 * (1.0 - down), -out * 0.10, 0.0))).get_rotation_quaternion())
		_bend([ARM_L, ARM_R][side], 0.281, 0.335, grips[side] / s, Vector3(out * 0.8, -1.0, 0.25))


## Both hands at places in the world, left and right: round the handles of a tool.
func grip(at: Array[Vector3]) -> void:
	var here := skel.global_transform.affine_inverse()
	for side in 2:
		_bend([ARM_L, ARM_R][side], 0.281, 0.335, here * at[side], Vector3(-0.8 if side == 0 else 0.8, -1.0, 0.25))


## Bends a limb of two bones so that its end is at a place (in the skeleton's space), its joint toward `pole`.
func _bend(bone: int, a: float, b: float, to: Vector3, pole: Vector3) -> Basis:
	var on := skel.get_bone_global_pose(PARENT[bone])
	var from := on * skel.get_bone_pose_position(bone)
	var way := to - from
	var d := clampf(way.length(), 0.12, a + b - 0.004)
	var n := way.normalized()
	var axis := n.cross(pole).normalized()
	var up := n.rotated(axis, acos(clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)))
	var low := (n * d - up * a).normalized()
	var x := axis if axis.x > 0.0 else -axis
	var u := Basis(x, -up, x.cross(-up))
	var l := Basis(x, -low, x.cross(-low))
	skel.set_bone_pose_rotation(bone, (on.basis.inverse() * u).get_rotation_quaternion())
	skel.set_bone_pose_rotation(bone + 1, (u.inverse() * l).get_rotation_quaternion())
	return l


## Both arms out in front, aiming low: with an extinguisher.
func aim(delta: float) -> void:
	stand(delta)
	var k := 1.0 - exp(-delta * 8.0)
	_to(ARM_R, 0.95, 0.0, 0.05, k)
	_to(FORE_R, 0.50, 0.2, 0.0, k)
	_to(ARM_L, 1.05, 0.0, 0.10, k)
	_to(FORE_L, 0.55, -0.5, 0.0, k)


## Limp, for somebody lying where they fell.
func lie(delta: float) -> void:
	var k := 1.0 - exp(-delta * 4.0)
	_hips(_at[HIPS], k)
	for b in PARENT.size():
		_to(b, 0.0, 0.0, 0.0, k)
	_to(ARM_L, 0.1, 0.0, -0.5, k)
	_to(ARM_R, 0.0, 0.0, 0.8, k)
	_to(FORE_R, 0.9, 0.0, 0.0, k)
	_to(THIGH_L, 0.25, 0.0, -0.1, k)
	_to(SHIN_L, -0.5, 0.0, 0.0, k)


## Where the right hand is, in the world.
func hand() -> Vector3:
	return skel.global_transform * (skel.get_bone_global_pose(FORE_R) * Vector3(0.008, -0.33, -0.01))


func _extras() -> void:
	if umbrella and _umbrella == null:
		_umbrella = _make_umbrella()
		add_child(_umbrella)
	if _umbrella:
		_umbrella.visible = umbrella and ready_
		_umbrella.global_position = hand()
		_umbrella.rotation = Vector3(-0.10, 0.0, 0.06)
	if phone and _phone == null:
		_phone = MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.072, 0.150, 0.009)
		_phone.mesh = b
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.02, 0.02, 0.025)
		m.roughness = 0.15
		_phone.material_override = m
		add_child(_phone)
	if _phone:
		_phone.visible = phone and ready_
		_phone.global_transform = Transform3D(global_basis * Basis(Vector3.RIGHT, 0.75), hand() + global_basis * Vector3(-0.02, 0.05, -0.01))


func _make_umbrella() -> Node3D:
	var root := Node3D.new()
	var kit := {}
	Hardware.tube(kit, "dark", [Vector3(0, -0.10, 0), Vector3(0, 0.82, 0)], [0.006, 0.005], 6)
	var stick := MeshInstance3D.new()
	stick.mesh = Hardware.commit(kit)
	root.add_child(stick)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 8
	for i in N:
		for j in 5:
			var p := []
			for q: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = TAU * q[0] / N
				var r: float = q[1] / 5.0
				p.append(Vector3(sin(a) * r * 0.52, 0.82 - 0.20 * r * r, cos(a) * r * 0.52))
			for v: int in [0, 1, 2, 0, 2, 3]:
				st.set_smooth_group(-1)
				st.add_vertex(p[v])
	st.generate_normals()
	var top := MeshInstance3D.new()
	top.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.03, 0.035) if look.age * 100.0 - floorf(look.age * 100.0) < 0.5 else look.under
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.5
	top.material_override = m
	root.add_child(top)
	return root
