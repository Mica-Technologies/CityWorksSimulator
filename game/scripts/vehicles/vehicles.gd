class_name Vehicles
extends RefCounted
## Cars, vans and trucks shaped in code: a body lofted along its length from a side profile, with
## wheel arches cut into it and a glasshouse on top. Nose along -Z, wheels on y = 0. The paint takes
## the colour of the instance it is drawn as; everything else has its own.

const LENGTH := {"sedan": 4.75, "suv": 4.7, "pickup": 5.6, "van": 5.6, "bucket": 7.6, "service": 5.95, "bus": 11.8, "truck": 8.4, "police": 4.85, "engine": 9.8}
const PAINT := [Color(0.62, 0.64, 0.66), Color(0.05, 0.05, 0.06), Color(0.80, 0.80, 0.78), Color(0.34, 0.03, 0.03), Color(0.05, 0.11, 0.27), Color(0.24, 0.26, 0.28), Color(0.09, 0.16, 0.12), Color(0.40, 0.33, 0.24), Color(0.12, 0.22, 0.34), Color(0.7, 0.7, 0.72)]

static var _meshes := {}
static var _mats := {}
static var _surfaces := {}


static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	if key.begins_with("col:"):
		m.albedo_color = Color.html(key.substr(4))
		m.roughness = 0.45
	match key:
		"paint":
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = false
			m.roughness = 0.28
			m.metallic = 0.25
			m.clearcoat_enabled = true
			m.clearcoat_roughness = 0.08
		"glass": m.albedo_color = Color(0.022, 0.028, 0.032); m.roughness = 0.04; m.metallic = 0.3
		"rubber": m.albedo_color = Color(0.022, 0.022, 0.023); m.roughness = 0.92
		"rim": m.albedo_color = Color(0.55, 0.56, 0.58); m.roughness = 0.32; m.metallic = 0.75
		"steel": m.albedo_color = Color(0.52, 0.54, 0.55); m.roughness = 0.45; m.metallic = 0.5
		"trim": m.albedo_color = Color(0.028, 0.028, 0.031); m.roughness = 0.62
		"head", "tail":
			var s := ShaderMaterial.new()
			s.shader = load("res://shaders/car_lamp.gdshader")
			s.set_shader_parameter("kind", 0 if key == "head" else 1)
			_mats[key] = s
			return s
		"amber": m.albedo_color = Color(0.85, 0.33, 0.02); m.roughness = 0.3
		"white": m.albedo_color = Color(0.84, 0.84, 0.82); m.roughness = 0.32
		"stripe": m.albedo_color = Color(0.93, 0.42, 0.03); m.roughness = 0.4
		"yellow": m.albedo_color = Color(0.92, 0.60, 0.05); m.roughness = 0.4
		"cloth": m.albedo_color = Color(0.09, 0.095, 0.10); m.roughness = 0.95
	_mats[key] = m
	return m


static func mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		var kit := {}
		match kind:
			"bucket": _bucket(kit)
			"service": _service(kit)
			"bus": _bus(kit)
			"truck": _truck(kit)
			"engine": _engine(kit)
			_: _car(kit, kind)
		_meshes[kind] = commit(kit)
	return _meshes[kind]


static func commit(kit: Dictionary) -> ArrayMesh:
	var m := ArrayMesh.new()
	var keys := kit.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return a == "paint" and b != "paint")
	for key: String in keys:
		var st: SurfaceTool = kit[key]
		st.generate_normals()
		st.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, mat(key))
	return m


## A copy of a car bent in at `at`, pushed the way `d` by up to `deep` metres.
## Works on lists of surfaces, not meshes, so that it can run beside the game.
static func crumpled(from: Array, at: Vector3, d: Vector3, deep: float, seed_: int) -> Array:
	var out := []
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 2.4
	var reach := 0.75 + deep * 1.5
	for q: Array in from:
		var arr: Array = q[1].duplicate()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		# Tyres and wheels are pushed, not bent.
		var soft: bool = q[0] not in ["rubber", "rim"]
		for k in v.size():
			var p := v[k]
			var far := Vector3(p.x - at.x, (p.y - at.y) * 0.75, p.z - at.z).length()
			if far > reach:
				continue
			var w := 1.0 - far / reach
			w = w * w * (3.0 - 2.0 * w)
			if not soft:
				v[k] = p + d * deep * w * 0.35
				continue
			var a := noise.get_noise_3d(p.x * 1.3, p.y * 1.3, p.z * 1.3)
			var b := noise.get_noise_3d(p.z * 1.7 + 9.0, p.x * 1.7, p.y * 1.7)
			v[k] = p + d * deep * w * (1.0 + a * 0.5) + Vector3(b * 0.4, a * 0.55, b * 0.3) * deep * w
			n[k] = (n[k] + Vector3(b, a * 0.6, -b) * w * 2.2).normalized()
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		out.append([q[0], arr])
	return out


## The surfaces of a kind of car: [material, arrays].
static func surfaces(kind: String) -> Array:
	if not _surfaces.has(kind):
		var m := mesh(kind)
		var out := []
		for i in m.get_surface_count():
			out.append([_mats.find_key(m.surface_get_material(i)), m.surface_get_arrays(i)])
		_surfaces[kind] = out
	return _surfaces[kind]


static func from_surfaces(list: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for q: Array in list:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[1])
		m.surface_set_material(m.get_surface_count() - 1, mat(q[0]))
	return m


static func _st(kit: Dictionary, key: String) -> SurfaceTool:
	if not kit.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		kit[key] = st
	return kit[key]


static func quad(kit: Dictionary, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, smooth := -1) -> void:
	var st := _st(kit, key)
	for v: Vector3 in [a, b, c, a, c, d]:
		st.set_smooth_group(smooth)
		st.set_color(Color.WHITE)
		st.add_vertex(v)


## A box from lo to hi whose top is drawn in: `front`, `back` and `side` metres at the top.
static func block(kit: Dictionary, key: String, lo: Vector3, hi: Vector3, front := 0.0, back := 0.0, side := 0.0) -> void:
	var b := [Vector3(lo.x, lo.y, lo.z), Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, lo.y, hi.z), Vector3(lo.x, lo.y, hi.z)]
	var t := [Vector3(lo.x + side, hi.y, lo.z + front), Vector3(hi.x - side, hi.y, lo.z + front), Vector3(hi.x - side, hi.y, hi.z - back), Vector3(lo.x + side, hi.y, hi.z - back)]
	for i in 4:
		var j := (i + 1) % 4
		quad(kit, key, b[i], b[j], t[j], t[i])
	quad(kit, key, t[0], t[1], t[2], t[3])
	quad(kit, key, b[3], b[2], b[1], b[0])


## A cylinder along X, or along Y with `up`.
static func drum(kit: Dictionary, key: String, at: Vector3, r: float, w: float, up := false, r2 := -1.0, sides := 20) -> void:
	if r2 < 0.0:
		r2 = r
	var st := _st(kit, key)
	for i in sides:
		var pts: Array[Vector3] = []
		for q: Array in [[i, -1.0], [i + 1, -1.0], [i + 1, 1.0], [i, 1.0]]:
			var a: float = TAU * q[0] / sides
			var s: float = r if q[1] < 0.0 else r2
			pts.append(at + (Vector3(cos(a) * s, q[1] * w / 2.0, sin(a) * s) if up else Vector3(q[1] * w / 2.0, sin(a) * s, cos(a) * s)))
		quad(kit, key, pts[0], pts[1], pts[2], pts[3], 1)
		var cap := Vector3(0, w / 2.0, 0) if up else Vector3(w / 2.0, 0, 0)
		for v: Vector3 in [at + cap, pts[3], pts[2], at - cap, pts[1], pts[0]]:
			st.set_smooth_group(-1)
			st.set_color(Color.WHITE)
			st.add_vertex(v)


static func wheel(kit: Dictionary, at: Vector3, r: float, w: float) -> void:
	var s := signf(at.x)
	drum(kit, "rubber", at, r, w)
	drum(kit, "rim", at + Vector3(s * 0.006, 0, 0), r * 0.66, w)
	for i in 5:
		var a := TAU * i / 5.0
		var c := at + Vector3(s * (w / 2.0 + 0.004), sin(a) * r * 0.40, cos(a) * r * 0.40)
		drum(kit, "trim", c, r * 0.115, 0.012, false, -1.0, 8)
	drum(kit, "trim", at + Vector3(s * (w / 2.0 + 0.006), 0, 0), r * 0.13, 0.012, false, -1.0, 10)


## Straight lines through [z, value] points.
static func _along(pts: Array, z: float) -> float:
	for i in pts.size() - 1:
		if z <= pts[i + 1][0]:
			var t: float = clampf((z - pts[i][0]) / maxf(pts[i + 1][0] - pts[i][0], 0.001), 0.0, 1.0)
			return lerpf(pts[i][1], pts[i + 1][1], t * t * (3.0 - 2.0 * t))
	return pts[-1][1]


## The body shell: at each place along it, a ring from the sill round the side and over the top.
static func shell(kit: Dictionary, l: float, w: float, top: Array, sill: float, axles: Array, r: float, taper := 0.12) -> void:
	var zs: Array[float] = []
	var n := 30
	for i in n + 1:
		zs.append(-l + 2.0 * l * i / n)
	for a: float in axles:
		for k in 9:
			zs.append(a + (r + 0.06) * cos(PI * k / 8.0))
	zs.append_array([-l + 0.05, -l + 0.12, l - 0.05, l - 0.12])
	zs.sort()
	var rings: Array = []
	for z in zs:
		var e := maxf(0.0, absf(z) - (l - 0.55)) / 0.55
		var hw := w - taper * e * e
		var tuck := 0.0 if absf(z) < l - 0.02 else 0.05
		var y0 := sill + 0.10 * e
		for a: float in axles:
			var d := absf(z - a)
			if d < r + 0.06:
				y0 = maxf(y0, r + sqrt(maxf(0.0, (r + 0.06) * (r + 0.06) - d * d)))
		var h := _along(top, z) - tuck
		var mid := maxf(y0 + 0.01, minf(0.58, h - 0.12))
		var ring := [Vector3(hw - 0.05, y0, z), Vector3(hw, mid, z), Vector3(hw - 0.015, maxf(h - 0.09, mid + 0.01), z), Vector3(hw - 0.09, h - 0.015, z), Vector3(hw * 0.5, h + 0.012, z), Vector3(0, h + 0.02, z)]
		rings.append(ring)
	for i in rings.size() - 1:
		var p: Array = rings[i]
		var q: Array = rings[i + 1]
		for k in 5:
			var g := 1 if k < 2 else 2
			quad(kit, "paint", p[k], q[k], q[k + 1], p[k + 1], g)
			var m := func(v: Vector3) -> Vector3: return Vector3(-v.x, v.y, v.z)
			quad(kit, "paint", m.call(p[k + 1]), m.call(q[k + 1]), m.call(q[k]), m.call(p[k]), g)
	for e: int in [0, rings.size() - 1]:
		var p: Array = rings[e]
		for k in 5:
			var a: Vector3 = p[k]
			var b: Vector3 = p[k + 1]
			var ma := Vector3(-a.x, a.y, a.z)
			var mb := Vector3(-b.x, b.y, b.z)
			if e == 0:
				quad(kit, "paint", ma, a, b, mb, 3)
			else:
				quad(kit, "paint", a, ma, mb, b, 3)
	# The dark underside and the wells behind the wheels.
	block(kit, "trim", Vector3(-w + 0.12, sill - 0.04, -l + 0.12), Vector3(w - 0.12, minf(0.62, r * 2.0 + 0.02), l - 0.12))


## The glasshouse: windscreen, side glass, back glass and roof between four heights along the car.
static func cabin(kit: Dictionary, w: float, belt: float, roof: float, z: Array, lean := 0.20, solid_from := 99.0) -> void:
	# z: foot of the windscreen, front of the roof, back of the roof, foot of the back glass.
	var b := func(s: float, zz: float) -> Vector3: return Vector3(s * (w - 0.05), belt, zz)
	var t := func(s: float, zz: float) -> Vector3: return Vector3(s * (w - 0.05 - lean), roof - 0.045, zz)
	quad(kit, "glass", b.call(-1, z[0]), b.call(1, z[0]), t.call(1, z[1]), t.call(-1, z[1]))
	quad(kit, "glass" if solid_from > 50.0 else "paint", b.call(1, z[3]), b.call(-1, z[3]), t.call(-1, z[2]), t.call(1, z[2]))
	for s: float in [1.0, -1.0]:
		var p := [b.call(s, z[0]), b.call(s, z[3]), t.call(s, z[2]), t.call(s, z[1])]
		if s < 0.0:
			p.reverse()
		quad(kit, "glass", p[0], p[1], p[2], p[3])
		var out := Vector3(s * 0.012, 0, 0)
		# Pillars: at each end and between the doors.
		var m0 := lerpf(z[1], z[2], 0.42)
		for bar: Array in [[z[0], z[1], 0.07], [m0 - 0.02, m0, 0.05], [z[3], z[2], 0.10], [lerpf(z[1], z[2], 0.86) + 0.05, lerpf(z[1], z[2], 0.86), 0.05]]:
			var a0: Vector3 = b.call(s, bar[0] - bar[2]) + out
			var a1: Vector3 = b.call(s, bar[0] + bar[2]) + out
			var c0: Vector3 = t.call(s, bar[1] - bar[2] * 0.8) + out
			var c1: Vector3 = t.call(s, bar[1] + bar[2] * 0.8) + out
			var q := [a0, a1, c1, c0]
			if s < 0.0:
				q.reverse()
			quad(kit, "paint" if bar[2] > 0.06 else "trim", q[0], q[1], q[2], q[3])
		if solid_from < 50.0:
			var q := [b.call(s, solid_from) + out, b.call(s, z[3]) + out, t.call(s, z[2]) + out, t.call(s, solid_from) + out]
			if s < 0.0:
				q.reverse()
			quad(kit, "paint", q[0], q[1], q[2], q[3])
	# The roof, crowned.
	var rw := w - 0.05 - lean
	var zs := [z[1] - 0.03, lerpf(z[1], z[2], 0.12), lerpf(z[1], z[2], 0.88), z[2] + 0.03]
	var hs := [roof - 0.045, roof - 0.004, roof - 0.004, roof - 0.045]
	for i in 3:
		for k: Array in [[-1.0, -0.8], [-0.8, 0.8], [0.8, 1.0]]:
			var y := func(x: float, h: float) -> float: return h if absf(x) < 0.9 else roof - 0.055
			quad(kit, "paint", Vector3(k[0] * rw, y.call(k[0], hs[i]), zs[i]), Vector3(k[1] * rw, y.call(k[1], hs[i]), zs[i]), Vector3(k[1] * rw, y.call(k[1], hs[i + 1]), zs[i + 1]), Vector3(k[0] * rw, y.call(k[0], hs[i + 1]), zs[i + 1]), 2)


static func _car(kit: Dictionary, kind: String) -> void:
	var l: float = LENGTH[kind] / 2.0
	var w := 0.92
	var r := 0.335
	match kind:
		"sedan", "police":
			var ax := [-l + 0.92, l - 1.02]
			shell(kit, l, w, [[-l, 0.60], [-l + 0.25, 0.74], [-l + 1.3, 0.92], [l - 1.0, 0.98], [l - 0.12, 0.96], [l, 0.80]], 0.21, ax, r)
			cabin(kit, w, 0.92, 1.45, [-l + 1.22, -l + 2.05, l - 1.50, l - 0.72], 0.22)
			_ends(kit, l, w, 0.60, 0.72, 0.40)
			_wheels(kit, w - 0.10, r, ax)
		"suv":
			r = 0.37
			var ax := [-l + 0.90, l - 0.95]
			shell(kit, l, w + 0.02, [[-l, 0.74], [-l + 0.2, 0.90], [-l + 1.15, 1.04], [l - 0.2, 1.06], [l, 0.98]], 0.26, ax, r)
			cabin(kit, w + 0.02, 1.03, 1.72, [-l + 1.05, -l + 1.75, l - 0.42, l - 0.08], 0.17)
			_ends(kit, l, w, 0.74, 0.92, 0.46)
			_wheels(kit, w - 0.08, r, ax)
			for s: float in [-1.0, 1.0]:
				block(kit, "trim", Vector3(s * 0.62 - 0.02, 1.71, -0.55), Vector3(s * 0.62 + 0.02, 1.76, l - 0.65))
		"pickup":
			r = 0.40
			var ax := [-l + 0.98, l - 1.22]
			shell(kit, l, w + 0.05, [[-l, 0.84], [-l + 0.18, 1.02], [-l + 1.4, 1.12], [l, 1.12]], 0.33, ax, r, 0.06)
			cabin(kit, w + 0.04, 1.10, 1.84, [-l + 1.25, -l + 1.90, 0.62, 0.80], 0.17)
			block(kit, "trim", Vector3(-w + 0.10, 1.128, 0.95), Vector3(w - 0.10, 1.143, l - 0.08))
			_ends(kit, l, w, 0.80, 0.92, 0.52)
			_wheels(kit, w - 0.06, r, ax)
		"van":
			r = 0.36
			var ax := [-l + 0.95, l - 1.1]
			shell(kit, l, w + 0.06, [[-l, 0.80], [-l + 0.12, 0.98], [-l + 0.85, 1.16], [l, 1.16]], 0.27, ax, r, 0.06)
			cabin(kit, w + 0.06, 1.15, 2.12, [-l + 0.72, -l + 1.45, l - 0.12, l - 0.03], 0.11, -l + 2.35)
			_ends(kit, l, w, 0.80, 1.05, 0.48)
			_wheels(kit, w - 0.05, r, ax)
	if kind == "police":
		block(kit, "trim", Vector3(-0.55, 1.46, -0.30), Vector3(0.55, 1.58, 0.0), 0.02, 0.02, 0.02)


## Bumpers, grille, lamps, mirrors, plates and handles.
static func _ends(kit: Dictionary, l: float, w: float, lamp_y: float, tail_y: float, bumper: float) -> void:
	for s: float in [-1.0, 1.0]:
		block(kit, "head", Vector3(s * (w - 0.27) - 0.19, lamp_y - 0.085, -l - 0.004), Vector3(s * (w - 0.27) + 0.17, lamp_y + 0.035, -l + 0.30), 0.10, 0.0, 0.02)
		block(kit, "tail", Vector3(s * (w - 0.19) - 0.15, tail_y - 0.10, l - 0.22), Vector3(s * (w - 0.19) + 0.13, tail_y + 0.06, l + 0.006), 0.0, 0.02, 0.01)
		block(kit, "trim", Vector3(s * (w + 0.055) - 0.075, 0.98, -l + 1.52), Vector3(s * (w + 0.055) + 0.075, 1.11, -l + 1.62), 0.0, 0.02, 0.01)
		for z: float in [-l + 2.45, -l + 3.35]:
			block(kit, "trim", Vector3(s * (w + 0.004) - 0.012, 0.80, z), Vector3(s * (w + 0.004) + 0.012, 0.825, z + 0.17))
	block(kit, "trim", Vector3(-0.50, bumper - 0.14, -l - 0.012), Vector3(0.50, bumper + 0.02, -l + 0.1))
	block(kit, "trim", Vector3(-w + 0.30, lamp_y - 0.10, -l - 0.006), Vector3(w - 0.30, lamp_y + 0.01, -l + 0.12), 0.05)
	block(kit, "white", Vector3(-0.152, bumper + 0.10, l + 0.0), Vector3(0.152, bumper + 0.252, l + 0.012))
	block(kit, "trim", Vector3(-w + 0.12, bumper - 0.20, l - 0.1), Vector3(w - 0.12, bumper - 0.02, l + 0.02))


static func _wheels(kit: Dictionary, x: float, r: float, zs: Array, w := 0.225) -> void:
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			wheel(kit, Vector3(s * x, r, z), r, w)


## The player's service van: tall, white, with shelves of parts, a ladder rack and an amber beacon.
static func _service(kit: Dictionary) -> void:
	var l: float = LENGTH.service / 2.0
	var ax := [-l + 1.0, l - 1.2]
	shell(kit, l, 1.0, [[-l, 0.86], [-l + 0.1, 1.04], [-l + 0.8, 1.24], [l, 1.24]], 0.29, ax, 0.36, 0.05)
	cabin(kit, 1.0, 1.23, 2.45, [-l + 0.66, -l + 1.50, l - 0.09, l - 0.02], 0.12, -l + 2.45)
	_ends(kit, l, 0.95, 0.86, 1.2, 0.50)
	_wheels(kit, 0.90, 0.36, ax, 0.235)
	for s: float in [-1.0, 1.0]:
		block(kit, "stripe", Vector3(s * 1.0 - 0.006, 0.93, -l + 1.55), Vector3(s * 1.0 + 0.006, 1.03, l - 0.10))
		block(kit, "steel", Vector3(s * 0.78 - 0.02, 2.44, -l + 1.8), Vector3(s * 0.78 + 0.02, 2.62, -l + 1.84))
		block(kit, "steel", Vector3(s * 0.78 - 0.02, 2.44, l - 0.6), Vector3(s * 0.78 + 0.02, 2.62, l - 0.56))
		block(kit, "yellow", Vector3(0.35 + s * 0.21 - 0.02, 2.66, -l + 1.3), Vector3(0.35 + s * 0.21 + 0.02, 2.74, l + 0.15))
	for z: float in [-l + 1.82, l - 0.58]:
		block(kit, "steel", Vector3(-0.8, 2.60, z - 0.02), Vector3(0.8, 2.64, z + 0.02))
	for i in 13:
		block(kit, "yellow", Vector3(0.14, 2.685, -l + 1.5 + 0.34 * i), Vector3(0.56, 2.715, -l + 1.53 + 0.34 * i))
	block(kit, "trim", Vector3(-0.16, 2.44, -l + 1.62), Vector3(0.10, 2.50, -l + 1.80))
	drum(kit, "amber", Vector3(-0.03, 2.56, -l + 1.71), 0.075, 0.12, true, 0.06)


## A bucket truck: cab and chassis, a line body with lockers, and the folded boom with its bucket.
static func _bucket(kit: Dictionary) -> void:
	var l: float = LENGTH.bucket / 2.0
	var ax := [-l + 1.1, l - 1.7]
	# Cab.
	block(kit, "trim", Vector3(-0.5, 0.45, -l + 0.4), Vector3(0.5, 0.78, l - 0.1))
	var cab := {}
	shell(cab, 1.45, 1.05, [[-1.45, 0.95], [-1.3, 1.18], [-0.35, 1.36], [1.45, 1.40]], 0.42, [-0.35], 0.42, 0.06)
	cabin(cab, 1.05, 1.36, 2.15, [-0.45, 0.10, 1.25, 1.40], 0.13)
	_ends(cab, 1.45, 1.0, 1.0, -5.0, 0.62)
	_move(kit, cab, Vector3(0, 0, -l + 1.45))
	# Line body.
	block(kit, "paint", Vector3(-1.16, 0.80, -l + 3.0), Vector3(-0.68, 1.72, l - 0.35))
	block(kit, "paint", Vector3(0.68, 0.80, -l + 3.0), Vector3(1.16, 1.72, l - 0.35))
	block(kit, "steel", Vector3(-0.68, 0.80, -l + 3.0), Vector3(0.68, 0.98, l - 0.10))
	block(kit, "trim", Vector3(-1.1, 0.48, l - 0.3), Vector3(1.1, 0.66, l + 0.05))
	for s: float in [-1.0, 1.0]:
		block(kit, "stripe", Vector3(s * 1.165 - 0.004, 0.84, -l + 3.02), Vector3(s * 1.165 + 0.004, 0.93, l - 0.37))
		for i in 4:
			var z := -l + 3.05 + i * 1.03
			block(kit, "trim", Vector3(s * 1.163 - 0.004, 0.98, z), Vector3(s * 1.163 + 0.004, 1.68, z + 0.015))
			block(kit, "steel", Vector3(s * 1.17 - 0.012, 1.30, z + 0.45), Vector3(s * 1.17 + 0.012, 1.38, z + 0.56))
		block(kit, "tail", Vector3(s * 0.95 - 0.12, 0.70, l - 0.06), Vector3(s * 0.95 + 0.12, 0.80, l + 0.06))
	_wheels(kit, 0.93, 0.42, ax, 0.28)
	# Pedestal; the boom itself is a moving part on the truck the player drives.
	drum(kit, "white", Vector3(0, 1.45, -l + 3.7), 0.30, 0.95, true, 0.26)
	drum(kit, "amber", Vector3(-0.35, 2.23, -l + 1.9), 0.08, 0.13, true, 0.065)


static func _move(kit: Dictionary, from: Dictionary, by: Vector3) -> void:
	for key: String in from:
		var arr: Array = from[key].commit_to_arrays()
		var st := _st(kit, key)
		for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			st.set_smooth_group(-1)
			st.set_color(Color.WHITE)
			st.add_vertex(v + by)


static func _bus(kit: Dictionary) -> void:
	var l: float = LENGTH.bus / 2.0
	var ax := [-l + 2.5, l - 3.0]
	shell(kit, l, 1.27, [[-l, 1.18], [l, 1.18]], 0.32, ax, 0.48, 0.05)
	block(kit, "glass", Vector3(-1.25, 1.16, -l + 0.02), Vector3(1.25, 2.55, l - 0.04), 0.12, 0.0, 0.03)
	block(kit, "paint", Vector3(-1.24, 2.5, -l + 0.12), Vector3(1.24, 3.02, l - 0.04), 0.06, 0.05, 0.08)
	for s: float in [-1.0, 1.0]:
		for i in 7:
			block(kit, "trim", Vector3(s * 1.245 - 0.01, 1.18, -l + 1.4 + i * 1.5), Vector3(s * 1.245 + 0.01, 2.52, -l + 1.5 + i * 1.5))
		block(kit, "stripe", Vector3(s * 1.272 - 0.004, 0.92, -l + 0.5), Vector3(s * 1.272 + 0.004, 1.06, l - 0.2))
	block(kit, "trim", Vector3(-0.8, 2.56, -l + 0.07), Vector3(0.8, 2.86, -l + 0.2))
	_ends(kit, l, 1.25, 0.72, 1.1, 0.5)
	_wheels(kit, 1.10, 0.48, ax, 0.28)


## A pumper: a crew cab, the pump panel, hose bed and lockers down the sides.
static func _engine(kit: Dictionary) -> void:
	var l: float = LENGTH.engine / 2.0
	var ax := [-l + 2.1, l - 2.5]
	var red := "col:a80f12"
	block(kit, "trim", Vector3(-0.6, 0.45, -l + 0.3), Vector3(0.6, 0.95, l - 0.1))
	block(kit, red, Vector3(-1.22, 0.62, -l), Vector3(1.22, 1.62, -l + 3.9), 0.04, 0.0, 0.0)
	block(kit, "glass", Vector3(-1.19, 1.62, -l + 0.06), Vector3(1.19, 2.62, -l + 3.86), 0.16, 0.0, 0.05)
	block(kit, "white", Vector3(-1.2, 2.6, -l + 0.16), Vector3(1.2, 3.12, -l + 3.9), 0.12, 0.0, 0.06)
	for s: float in [-1.0, 1.0]:
		for z: float in [1.55, 2.6, 3.75]:
			block(kit, red, Vector3(s * 1.19 - 0.04, 1.6, -l + z), Vector3(s * 1.19 + 0.04, 2.64, -l + z + 0.16))
		block(kit, "white", Vector3(s * 1.225 - 0.006, 1.12, -l + 0.1), Vector3(s * 1.225 + 0.006, 1.30, l - 0.05))
		# The pump panel, then lockers with roller shutters.
		block(kit, "steel", Vector3(s * 1.19 - 0.05, 0.75, -l + 4.0), Vector3(s * 1.19 + 0.05, 2.5, -l + 4.95))
		for i in 6:
			var at := Vector3(s * 1.25, 2.2 - 0.42 * (i / 2), -l + 4.25 + 0.42 * (i % 2))
			drum(kit, "trim" if i > 1 else "white", at, 0.12 if i > 1 else 0.10, 0.05)
		for i in 3:
			if i != 1:
				block(kit, "steel", Vector3(s * 1.215 - 0.012, 0.85, -l + 5.15 + i * 1.5), Vector3(s * 1.215 + 0.012, 2.45, -l + 6.5 + i * 1.5))
			else:
				block(kit, "steel", Vector3(s * 1.215 - 0.012, 1.62, -l + 5.15 + i * 1.5), Vector3(s * 1.215 + 0.012, 2.45, -l + 6.5 + i * 1.5))
		block(kit, "yellow", Vector3(s * 0.75 - 0.35, 0.8, l - 0.005), Vector3(s * 0.75 + 0.35, 2.3, l + 0.01))
	block(kit, red, Vector3(-1.2, 0.72, -l + 3.98), Vector3(1.2, 2.62, l))
	block(kit, "cloth", Vector3(-0.95, 2.6, -l + 5.0), Vector3(0.95, 2.85, l - 0.15))
	block(kit, "steel", Vector3(0.98, 2.62, -l + 4.6), Vector3(1.16, 3.02, l - 0.4))
	block(kit, "steel", Vector3(-1.25, 0.42, -l - 0.32), Vector3(1.25, 0.80, -l + 0.05), 0.06)
	block(kit, "steel", Vector3(-1.2, 0.45, l - 0.05), Vector3(1.2, 0.68, l + 0.32))
	_ends(kit, l, 1.15, 1.02, 0.95, 0.60)
	_wheels(kit, 1.02, 0.52, ax, 0.31)


static func _truck(kit: Dictionary) -> void:
	var l: float = LENGTH.truck / 2.0
	var ax := [-l + 1.15, l - 1.9]
	block(kit, "trim", Vector3(-0.5, 0.5, -l + 0.4), Vector3(0.5, 0.95, l - 0.1))
	block(kit, "paint", Vector3(-1.1, 0.55, -l), Vector3(1.1, 1.45, -l + 2.1), 0.10, 0.0, 0.03)
	block(kit, "glass", Vector3(-1.06, 1.45, -l + 0.12), Vector3(1.06, 2.25, -l + 2.05), 0.35, 0.0, 0.10)
	block(kit, "paint", Vector3(-0.98, 2.2, -l + 0.42), Vector3(0.98, 2.38, -l + 2.05), 0.15, 0.0, 0.08)
	block(kit, "white", Vector3(-1.22, 1.02, -l + 2.25), Vector3(1.22, 3.35, l))
	_ends(kit, l, 1.05, 0.9, 0.86, 0.58)
	_wheels(kit, 0.98, 0.46, ax, 0.28)
