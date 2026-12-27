class_name Bicycle
extends Node3D
## A bicycle with somebody on it. The frame faces -Z with the wheels on the ground, half way between them at the origin.
## The rider is a Human whose hands and feet are put on the bars and the pedals, wherever those are.

const R := 0.342
const CRANK := 0.168
## bars: [height, reach ahead of the origin, half width]; back: how far the rider leans; base: half the wheelbase;
## gear: metres rolled for one turn of the cranks.
const KINDS := {
	"city": {"bars": [1.07, 0.24, 0.29], "back": 0.24, "base": 0.545, "gear": 4.4, "fast": 4.7},
	"road": {"bars": [0.93, 0.45, 0.20], "back": 0.86, "base": 0.50, "gear": 5.9, "fast": 7.3},
	"hybrid": {"bars": [1.00, 0.37, 0.29], "back": 0.55, "base": 0.53, "gear": 5.0, "fast": 5.7},
	"electric": {"bars": [1.07, 0.29, 0.30], "back": 0.30, "base": 0.56, "gear": 5.4, "fast": 6.9},
	"cargo": {"bars": [1.10, 0.27, 0.31], "back": 0.18, "base": 0.68, "gear": 4.6, "fast": 5.0},
	"family": {"bars": [1.07, 0.24, 0.29], "back": 0.22, "base": 0.55, "gear": 4.2, "fast": 4.4},
	# The crews' own, with a supply bag on the bars and two over the back wheel.
	"work": {"bars": [1.05, 0.31, 0.30], "back": 0.36, "base": 0.53, "gear": 5.0, "fast": 6.0},
}
const BB := Vector3(0, 0.285, 0.075)
const PAINT := ["8c1c1f", "17305c", "20222a", "cfcfc8", "2b5a43", "b5651d", "3f7f95", "6d6f73", "c9a227"]

static var _meshes := {}
static var _paints := {}

var kind := "city"
var who: Human
var child: Human
var turned := 0.0           # how far the wheels and the cranks have come round
var cranked := 0.0
var steer := 0.0
var _lean := Node3D.new()
var _front: MeshInstance3D
var _wheels: Array[MeshInstance3D] = []
var _crank: MeshInstance3D
var _lamps: MeshInstance3D
var _rest := Vector3(0, 0.035, 0)      # where a palm is on a grip: how far out, up and back
var _foot := 0.0            # 1 with a foot on the ground
var _seat := 0.9
var _stand: MeshInstance3D


static func make(kind_: String, seed_: int) -> Bicycle:
	var b := Bicycle.new()
	b.kind = kind_
	b.who = _person(seed_)
	if kind_ == "family":
		b.child = _person(seed_ + 7)
		b.child.look.beard = 0.0
		b.child.look.age = 0.0
		b.child.look.tall = 0.60
		b.child.look.hair_style = "short"
		b.child.look.hat = "cycle"
		b.child.look.glasses = false
	b._build(Color.html(PAINT[hash(seed_ * 3) % PAINT.size()]))
	return b


## One that stands about or is pushed, with nobody on it.
static func alone(kind_: String, seed_: int) -> Bicycle:
	var b := Bicycle.new()
	b.kind = kind_
	b._build(Color.html(PAINT[hash(seed_ * 3) % PAINT.size()]))
	return b


## A work bicycle, with this person on it or with nobody.
static func of_work(rider: Human = null) -> Bicycle:
	var b := Bicycle.new()
	b.kind = "work"
	b.who = rider
	b._build(Color(0.92, 0.33, 0.03))
	return b


## Dressed for it: no long skirts, a helmet on most, a pack on some.
static func _person(seed_: int) -> Human:
	var h := Human.make(seed_)
	var k := h.look
	var x := absi(hash("rides %d" % seed_))
	if k.leg in ["skirt", "dress"]:
		k.leg = "trousers"
	if k.leg == "trousers" and x % 5 == 0:
		k.leg = "shorts"
	k.age = minf(k.age, 0.78)
	if k.hair_style == "scarf":
		k.hat = ""
	else:
		k.hat = "cycle" if x % 10 < 7 else ""
	if k.hat == "cycle" and k.hair_style in ["afro", "bun", "curly"]:
		k.hair_style = "short"
	k.cap = Color.html(["d8d8d2", "1b1c1f", "b32025", "1f4f86", "d9c21a", "3c6b4a"][x / 10 % 6])
	k.carry = "pack" if x / 60 % 10 < 3 else ""
	return h


func _build(paint: Color) -> void:
	var p: Dictionary = KINDS[kind]
	add_child(_lean)
	# The hip stands where the leg just reaches the pedal at its lowest.
	_seat = BB.y - CRANK + 0.085 + 0.775 * (who.look.tall if who else 1.0)
	_part("frame_" + kind, _lean, paint)
	var post := _part("saddle_" + kind, _lean, paint)
	post.position = _saddle() - Vector3(0, 0.075, 0)
	_front = _part("fork_" + kind, _lean, paint)
	_front.position = Vector3(0, R, -p.base)
	for i in 2:
		var w := _part("wheel_road" if kind == "road" else "wheel", _front if i == 0 else _lean, paint)
		w.position = Vector3.ZERO if i == 0 else Vector3(0, R, p.base)
		_wheels.append(w)
	_crank = _part("crank", _lean, paint)
	_crank.position = BB
	_lamps = _part("lamps", _lean, paint)
	_lamps.position = Vector3(0, 0, 0)
	if kind == "work":
		_stand = _part("stand", _lean, paint)
		_stand.visible = who == null
	if who:
		_lean.add_child(who)
	if child:
		_lean.add_child(child)
		child.position = Vector3(0, 0.82, p.base - 0.02)


func _saddle() -> Vector3:
	return Vector3(0, _seat, 0.075 + (_seat - BB.y) * 0.30)


func _part(key: String, on: Node3D, paint: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(key)
	mi.visibility_range_end = 160.0
	for i in mi.mesh.get_surface_count():
		if mi.mesh.surface_get_material(i) == Hardware.mat("blue"):
			mi.set_surface_override_material(i, _paint(paint))
	on.add_child(mi)
	return mi


static func _paint(c: Color) -> Material:
	if not _paints.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.28
		m.metallic = 0.15
		_paints[c] = m
	return _paints[c]


static func mesh(key: String) -> ArrayMesh:
	if not _meshes.has(key):
		var kit := {}
		var part := key.get_slice("_", 0)
		var of := key.get_slice("_", 1)
		match part:
			"frame": _frame(kit, of)
			"saddle": _seat_part(kit)
			"fork": _fork(kit, of)
			"wheel": _wheel(kit, 0.013 if of == "road" else 0.022)
			"crank": _cranks(kit)
			"lamps": _lights(kit)
			"stand": _t(kit, "bare", Vector3(-0.03, 0.27, 0.16), Vector3(-0.17, 0.015, 0.20), 0.009)
		_meshes[key] = Hardware.commit(kit)
	return _meshes[key]


static func _t(kit: Dictionary, key: String, a: Vector3, b: Vector3, r: float, r2 := -1.0, sides := 8) -> void:
	Hardware.tube(kit, key, [a, b], [r, r if r2 < 0.0 else r2], sides)


static func _hoop(kit: Dictionary, key: String, r: float, thick: float, n := 28, from := 0.0, to := TAU, at := Vector3.ZERO) -> void:
	var pts := []
	var rs := []
	for i in n + 1:
		var a := lerpf(from, to, float(i) / n)
		pts.append(at + Vector3(0, sin(a) * r, cos(a) * r))
		rs.append(thick)
	Hardware.tube(kit, key, pts, rs, 6)


static func _wheel(kit: Dictionary, thick: float) -> void:
	_hoop(kit, "dull", R - thick, thick)
	_hoop(kit, "alu", R - thick * 2.0 - 0.004, 0.009)
	_t(kit, "bare", Vector3(-0.045, 0, 0), Vector3(0.045, 0, 0), 0.018)
	for i in 18:
		var a := TAU * i / 18.0
		var x := 0.03 if i % 2 else -0.03
		var b := a + (0.35 if i % 4 < 2 else -0.35)
		_t(kit, "bare", Vector3(x, sin(b) * 0.02, cos(b) * 0.02), Vector3(0, sin(a) * (R - 0.05), cos(a) * (R - 0.05)), 0.0016, -1.0, 3)


static func _cranks(kit: Dictionary) -> void:
	_t(kit, "black", Vector3(-0.055, 0, 0), Vector3(0.055, 0, 0), 0.02)
	Hardware.tube(kit, "bare", [Vector3(0.050, 0, 0), Vector3(0.054, 0, 0)], [0.088, 0.088], 20)
	for s: float in [-1.0, 1.0]:
		_t(kit, "bare", Vector3(s * 0.066, 0, 0), Vector3(s * 0.072, -s * CRANK, 0), 0.012, 0.009)
		_t(kit, "black", Vector3(s * 0.078, -s * CRANK, 0), Vector3(s * 0.165, -s * CRANK, 0), 0.015, -1.0, 6)


static func _seat_part(kit: Dictionary) -> void:
	# Its top at the origin.
	_t(kit, "bare", Vector3(0, -0.04, 0.0), Vector3(0, -0.30, -0.085), 0.0135)
	Hardware.tube(kit, "black", [Vector3(0, -0.028, -0.17), Vector3(0, -0.024, -0.08), Vector3(0, -0.026, 0.03), Vector3(0, -0.022, 0.10), Vector3(0, -0.026, 0.125)], [0.016, 0.024, 0.055, 0.074, 0.04], 10)


static func _frame(kit: Dictionary, k: String) -> void:
	var p: Dictionary = KINDS[k]
	var base: float = p.base
	var axle := Vector3(0, R, base)
	var low := k in ["city", "family", "cargo", "electric"]
	var head := Vector3(0, 0.80, -base + 0.175)
	var foot := Vector3(0, 0.66, -base + 0.125)
	var seat := BB + Vector3(0, 0.47, 0.141)
	var fat := 0.030 if k == "electric" else 0.019
	_t(kit, "blue", foot, head, 0.022)
	_t(kit, "blue", BB, seat, 0.017)
	_t(kit, "blue", foot + Vector3(0, 0.02, 0.005), BB, fat)
	if low:
		Hardware.tube(kit, "blue", [head - Vector3(0, 0.05, 0), Vector3(0, 0.56, -0.10), BB + Vector3(0, 0.23, 0.069)], [0.016, 0.016, 0.016], 8)
	else:
		_t(kit, "blue", head - Vector3(0, 0.02, 0), seat - Vector3(0, 0.02, 0), 0.016)
	for s: float in [-0.055, 0.055]:
		_t(kit, "blue", BB + Vector3(s * 0.4, 0, 0), axle + Vector3(s, 0, 0), 0.010)
		_t(kit, "blue", seat + Vector3(s * 0.3, -0.03, 0), axle + Vector3(s, 0, 0), 0.008)
	# The chain, above and below.
	for y: float in [0.085, -0.085]:
		_t(kit, "dull", BB + Vector3(0.052, y, 0), axle + Vector3(0.052, y * 0.4, 0), 0.004, -1.0, 4)
	Hardware.tube(kit, "bare", [axle + Vector3(0.049, 0, 0), axle + Vector3(0.056, 0, 0)], [0.04, 0.035], 14)
	if k == "electric":
		Hardware.box(kit, "black", Transform3D(Basis.looking_at((BB - foot).normalized(), Vector3.UP), foot.lerp(BB, 0.5) + Vector3(0, 0.035, 0.02)), Vector3(0.036, 0.045, 0.17))
		_t(kit, "black", axle - Vector3(0.05, 0, 0), axle + Vector3(0.05, 0, 0), 0.085, -1.0, 16)
	if k != "road" and k != "hybrid":
		_hoop(kit, "black", R + 0.022, 0.012, 12, -0.35, 2.3, axle)
		_rack(kit, base, 0.30 if k != "cargo" else 0.52)
	match k:
		"work":
			for s: float in [-1.0, 1.0]:
				Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, Vector3(s * 0.13, 0.60, base + 0.04)), Vector3(0.055, 0.14, 0.17))
				Hardware.box(kit, "white", Transform3D(Basis.IDENTITY, Vector3(s * 0.186, 0.64, base + 0.04)), Vector3(0.002, 0.014, 0.16))
		"city":
			for s: float in [-1.0, 1.0]:
				Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, Vector3(s * 0.115, 0.60, base + 0.06)), Vector3(0.045, 0.13, 0.15))
		"cargo":
			Hardware.box(kit, "wood", Transform3D(Basis.IDENTITY, Vector3(0, 0.93, base - 0.02)), Vector3(0.20, 0.15, 0.27))
			Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, Vector3(0, 1.075, base - 0.02)), Vector3(0.185, 0.01, 0.255))
			for s: float in [-1.0, 1.0]:
				_t(kit, "blue", Vector3(s * 0.12, 0.30, base - 0.34), Vector3(s * 0.12, 0.30, base + 0.24), 0.011)
				_t(kit, "blue", Vector3(s * 0.12, 0.30, base), Vector3(s * 0.09, 0.76, base), 0.009)
		"family":
			# A seat with a high back and sides that keep feet out of the spokes.
			Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, Vector3(0, 0.83, base)), Vector3(0.14, 0.025, 0.15))
			Hardware.box(kit, "charcoal", Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(0, 1.08, base + 0.17)), Vector3(0.15, 0.27, 0.02))
			for s: float in [-1.0, 1.0]:
				Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, Vector3(s * 0.15, 0.92, base + 0.03)), Vector3(0.012, 0.08, 0.13))
				Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, Vector3(s * 0.13, 0.60, base - 0.17)), Vector3(0.035, 0.22, 0.05))


static func _rack(kit: Dictionary, base: float, half: float) -> void:
	for s: float in [-0.06, 0.06]:
		_t(kit, "black", Vector3(s, 0.765, base - half * 0.6), Vector3(s, 0.765, base + half * 0.6), 0.006, -1.0, 5)
		_t(kit, "black", Vector3(s, 0.765, base + 0.05), Vector3(s, R, base), 0.005, -1.0, 5)


## Fork, stem and bars, about the front axle.
static func _fork(kit: Dictionary, k: String) -> void:
	var p: Dictionary = KINDS[k]
	var o := Vector3(0, R, -p.base)
	var crown := Vector3(0, 0.66, -p.base + 0.125) - o
	for s: float in [-0.055, 0.055]:
		_t(kit, "blue", crown + Vector3(s * 0.8, 0, 0), Vector3(s, 0, 0), 0.013, 0.009)
	_t(kit, "blue", crown - Vector3(0.05, 0, 0), crown + Vector3(0.05, 0, 0), 0.016)
	var y: float = p.bars[0]
	var z: float = -p.bars[1]
	var w: float = p.bars[2]
	var head := Vector3(0, 0.80, -p.base + 0.175) - o
	var stem := Vector3(0, minf(y - 0.02, 1.0), z - 0.02) - o
	_t(kit, "black", head, Vector3(0, stem.y, lerpf(head.z, stem.z, 0.35)), 0.014)
	_t(kit, "black", Vector3(0, stem.y, lerpf(head.z, stem.z, 0.35)), stem, 0.014)
	for s: float in [-1.0, 1.0]:
		var g := Vector3(s * w, y, z) - o
		if k == "road":
			Hardware.tube(kit, "black", [stem, stem + Vector3(s * w, 0, 0), g + Vector3(0, 0.0, -0.08), g + Vector3(0, -0.06, -0.11), g + Vector3(0, -0.12, -0.06), g + Vector3(0, -0.13, 0.03)], [0.013, 0.015, 0.016, 0.015, 0.015, 0.015], 8)
			_t(kit, "black", g + Vector3(0, 0.0, -0.08), g + Vector3(0, 0.05, -0.10), 0.016, 0.012)
		else:
			Hardware.tube(kit, "bare", [stem, stem.lerp(g + Vector3(-s * 0.09, 0, -0.05), 0.9), g + Vector3(-s * 0.08, 0, -0.03)], [0.011, 0.011, 0.011], 8)
			_t(kit, "dull", g + Vector3(-s * 0.09, 0, -0.035), g + Vector3(s * 0.05, 0, 0.02), 0.016)
			_t(kit, "black", g + Vector3(-s * 0.09, -0.015, -0.07), g + Vector3(s * 0.02, -0.02, -0.06), 0.006, -1.0, 5)
	if k == "work":
		# The supply bag, strapped to the bars.
		var b := Vector3(0, 0.93, -p.base + 0.02) - o
		Hardware.box(kit, "w_orange", Transform3D(Basis.IDENTITY, b), Vector3(0.15, 0.095, 0.085))
		Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, b + Vector3(0, 0.10, 0)), Vector3(0.156, 0.014, 0.092))
		Hardware.box(kit, "white", Transform3D(Basis.IDENTITY, b + Vector3(0, -0.02, -0.087)), Vector3(0.14, 0.013, 0.002))
	if k in ["city", "family"]:
		# A basket.
		var b := Vector3(0, 0.90, -p.base - 0.02) - o
		Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, b - Vector3(0, 0.11, 0)), Vector3(0.16, 0.006, 0.12))
		for i in 4:
			var yy := -0.10 + 0.067 * i
			for q: Array in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]:
				_t(kit, "black", b + Vector3(q[0] * 0.17, yy, q[1] * 0.13), b + Vector3(q[2] * 0.17, yy, q[3] * 0.13), 0.004, -1.0, 4)
		for i in 7:
			for zz: float in [-0.13, 0.13]:
				_t(kit, "black", b + Vector3(-0.17 + 0.0567 * i, -0.11, zz), b + Vector3(-0.17 + 0.0567 * i, 0.10, zz), 0.003, -1.0, 4)
	if k != "road":
		_hoop(kit, "black", R + 0.022, 0.012, 9, 0.7, 2.7)


static func _lights(kit: Dictionary) -> void:
	Hardware.box(kit, "bike_white", Transform3D(Basis.IDENTITY, Vector3(0, 0.79, -0.42)), Vector3(0.022, 0.022, 0.03))
	Hardware.box(kit, "bike_red", Transform3D(Basis.IDENTITY, Vector3(0, 0.70, 0.40)), Vector3(0.020, 0.025, 0.012))


## Puts the player on it. They see themselves from the neck down: their head is where they look out of.
func seat_me(on: bool) -> void:
	if on and who == null:
		who = Human.make(1, "worker")
		who.look.tall = 1.0
		who.look.sleeve = 1.0
		_rest = Vector3(-0.045, -0.005, 0.035)
		_lean.add_child(who)
		who.skel.set_bone_pose_scale(Human.HEAD, Vector3.ONE * 0.001)
	if who:
		who.visible = on
		who.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## Left on its stand, leaning on it a little.
func park() -> void:
	_lean.rotation.z = 0.10
	_front.rotation.y = 0.35
	_lamps.visible = false
	if _stand:
		_stand.visible = true


## Moves it all on: `v` in metres a second, `acc` whether the rider is pushing, `lean` over in radians, right positive.
func ride(delta: float, v: float, push: bool, lean: float, bars: float, night: bool, wait: bool) -> void:
	var p: Dictionary = KINDS[kind]
	turned = fposmod(turned + v * delta / R, TAU)
	if push and v > 0.15:
		cranked = fposmod(cranked + TAU * v * delta / p.gear * lerpf(1.7, 1.0, clampf(v / 4.0, 0.0, 1.0)), TAU)
	elif wait:
		# The pedal comes up to where the first push starts.
		cranked = lerp_angle(cranked, 1.05, minf(1.0, delta * 3.0))
	_foot = move_toward(_foot, 1.0 if wait else 0.0, delta * 2.8)
	var f := smoothstep(0.0, 1.0, _foot)
	_lean.rotation.z = -lean + 0.11 * f
	_front.rotation.y = lerpf(_front.rotation.y, bars + 0.10 * f, minf(1.0, delta * 9.0))
	for w in _wheels:
		w.rotation.x = -turned
	_crank.rotation.x = -cranked
	_lamps.visible = night
	if _stand:
		_stand.visible = false
	if who == null or not who.ready_:
		return
	var s: float = who.look.tall
	var hip := _saddle().lerp(Vector3(-0.05, 0.875 * s, 0.045), f)
	var feet: Array[Vector3] = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var a := cranked + (PI if i == 0 else 0.0)
		feet.append(BB + Vector3(side * 0.115, -cos(a) * CRANK + 0.095, sin(a) * CRANK + 0.055))
	feet[0] = feet[0].lerp(_lean.transform.affine_inverse() * Vector3(-0.27, 0.088, 0.02), f)
	var grips: Array[Vector3] = []
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		grips.append(_front.transform * (Vector3(side * (p.bars[2] + _rest.x), p.bars[0] + _rest.y, _rest.z - p.bars[1] - (0.05 if kind == "road" else 0.0)) - Vector3(0, R, -p.base)))
	who.ride(delta, hip, float(p.back) * lerpf(1.0, 0.55, f), grips, feet, f)
	if child:
		child.sit(delta, 0.03)
