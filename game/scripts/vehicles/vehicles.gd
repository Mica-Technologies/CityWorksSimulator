class_name Vehicles
extends RefCounted
## Cars, vans and trucks shaped in code: a body lofted along its length from a side profile, with
## wheel arches cut into it and a glasshouse on top. Nose along -Z, wheels on y = 0. The paint takes
## the colour of the instance it is drawn as; everything else has its own.

const LENGTH := {"sedan": 4.75, "suv": 4.7, "pickup": 5.6, "van": 5.6, "bucket": 7.6, "service": 5.95, "bus": 11.8, "truck": 8.4, "police": 4.85, "engine": 9.8, "ladder": 12.2}
## Whites, blacks and greys are most of what is on the road.
const PAINT := [Color(0.72, 0.72, 0.7), Color(0.78, 0.78, 0.76), Color(0.7, 0.7, 0.69), Color(0.018, 0.018, 0.021), Color(0.022, 0.023, 0.026), Color(0.014, 0.014, 0.016), Color(0.12, 0.125, 0.13), Color(0.07, 0.075, 0.08), Color(0.17, 0.175, 0.18), Color(0.4, 0.41, 0.42), Color(0.46, 0.47, 0.48), Color(0.2, 0.012, 0.014), Color(0.13, 0.01, 0.012), Color(0.018, 0.04, 0.115), Color(0.03, 0.075, 0.17), Color(0.014, 0.034, 0.024), Color(0.25, 0.21, 0.155), Color(0.1, 0.045, 0.022)]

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
		"engine_red": m.albedo_color = Color(0.50, 0.018, 0.022); m.roughness = 0.24; m.clearcoat_enabled = true; m.clearcoat_roughness = 0.1
		"hose_white": m.albedo_color = Color(0.74, 0.71, 0.60); m.roughness = 0.95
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
			"engine": Rigs.engine(kit)
			"ladder": Rigs.ladder(kit)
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
		finish(st, m)
		m.surface_set_material(m.get_surface_count() - 1, mat(key))
	return m


static var _plain := {}
static var _whole := {}

## All of a vehicle as one piece, for its shadow.
static func whole(kind: String) -> ArrayMesh:
	if not _whole.has(kind):
		var v := PackedVector3Array()
		for q: Array in surfaces(kind):
			var at: PackedVector3Array = q[1][Mesh.ARRAY_VERTEX]
			if q[1][Mesh.ARRAY_INDEX] == null:
				v.append_array(at)
			else:
				for i: int in q[1][Mesh.ARRAY_INDEX]:
					v.append(at[i])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, mat("trim"))
		_whole[kind] = m
	return _whole[kind]


## The same vehicle for a distance, and for its shadow: one piece with a few hundred faces, where the real one
## has nine and some thousands. Corners that share a cube a hand wide become one.
static func plain(kind: String) -> ArrayMesh:
	if _plain.has(kind):
		return _plain[kind]
	const CELL := Vector3(0.24, 0.17, 0.30)
	var sum := {}               # cube -> [middle of the corners in it, how many]
	for q: Array in surfaces(kind):
		for v: Vector3 in q[1][Mesh.ARRAY_VERTEX]:
			var c := Vector3i((v / CELL).round())
			var had: Array = sum.get(c, [Vector3.ZERO, 0])
			sum[c] = [had[0] + v, had[1] + 1]
	var at := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for q: Array in surfaces(kind):
		var v: PackedVector3Array = q[1][Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = q[1][Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = q[1][Mesh.ARRAY_INDEX] if q[1][Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var m := mat(q[0]) as StandardMaterial3D
		var c := m.albedo_color.srgb_to_linear() if m else Color(0.72, 0.73, 0.72) if q[0] == "head" else Color(0.26, 0.01, 0.01)
		var what: float = {"paint": 2.0, "head": 3.0, "tail": 4.0}.get(q[0], m.roughness if m else 0.5)
		var mine := {}           # cube and side it faces -> its corner here
		var seen := {}
		for i in range(0, ix.size(), 3):
			var a := Vector3i((v[ix[i]] / CELL).round())
			var b := Vector3i((v[ix[i + 1]] / CELL).round())
			var d := Vector3i((v[ix[i + 2]] / CELL).round())
			if a == b or b == d or a == d:
				continue
			var turn: Array = [a, b, d] if a < b and a < d else ([b, d, a] if b < d else [d, a, b])
			if seen.has(turn):
				continue
			seen[turn] = true
			for k in 3:
				var cube: Vector3i = [a, b, d][k]
				var face := n[ix[i + k]]
				var key := [cube, Vector3i((face * 1.2).round())]
				if not mine.has(key):
					mine[key] = at.size()
					at.append(sum[cube][0] / float(sum[cube][1]))
					normals.append(face)
					uv.append(Vector2(c.r, c.g))
					uv2.append(Vector2(c.b, what))
				index.append(mine[key])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = at
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if not _mats.has("plain"):
		var s := ShaderMaterial.new()
		s.shader = load("res://shaders/car_far.gdshader")
		_mats.plain = s
	out.surface_set_material(0, _mats.plain)
	_plain[kind] = out
	return out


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


## Adds what a tool has made to a mesh. Two faces back to back leave a point with no normal, which the renderer turns
## into a blot of light; such a point looks up.
static func finish(st: SurfaceTool, m: ArrayMesh) -> void:
	var a := st.commit_to_arrays()
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bad := false
	for i in normals.size():
		if not normals[i].is_finite() or normals[i].length_squared() < 0.25:
			normals[i] = Vector3.UP
			bad = true
	if not bad:
		st.commit(m)
		return
	a[Mesh.ARRAY_NORMAL] = normals
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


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
	# A dark hollow, the rim round it and five forked spokes across it.
	drum(kit, "trim", at + Vector3(s * 0.003, 0, 0), r * 0.70, w)
	var x := at.x + s * (w / 2.0 + 0.010)
	var on := func(a: float, q: float, out: float) -> Vector3: return Vector3(x + s * out, at.y + sin(a) * q * r, at.z + cos(a) * q * r)
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		var c := [on.call(a, 0.70, -0.004), on.call(b, 0.70, -0.004), on.call(b, 0.61, 0.003), on.call(a, 0.61, 0.003)]
		if s > 0.0:
			c.reverse()
		quad(kit, "rim", c[0], c[1], c[2], c[3])
	for i in 10:
		var a := TAU * (i / 2) / 5.0 + (0.17 if i % 2 else -0.17)
		var b := TAU * (i / 2) / 5.0 + (0.05 if i % 2 else -0.05)
		var c := [on.call(b - 0.16, 0.16, 0.006), on.call(b + 0.16, 0.16, 0.006), on.call(a + 0.055, 0.63, 0.0), on.call(a - 0.055, 0.63, 0.0)]
		if s > 0.0:
			c.reverse()
		quad(kit, "rim", c[0], c[1], c[2], c[3])
	drum(kit, "rim", at + Vector3(s * 0.008, 0, 0), r * 0.17, w, false, -1.0, 10)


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


## A smooth line through [z, value] points that never overshoots them.
static func _curve(pts: Array, z: float) -> float:
	var n := pts.size()
	if z <= pts[0][0]:
		return pts[0][1]
	for i in n - 1:
		if z > pts[i + 1][0]:
			continue
		var h: float = pts[i + 1][0] - pts[i][0]
		var d: float = (pts[i + 1][1] - pts[i][1]) / h
		var m := [d, d]
		for e in 2:
			var j := i - 1 if e == 0 else i + 1
			if j < 0 or j >= n - 1:
				continue
			var o: float = (pts[j + 1][1] - pts[j][1]) / (pts[j + 1][0] - pts[j][0])
			m[e] = 0.0 if o * d <= 0.0 else 2.0 * o * d / (o + d)
		var t: float = (z - pts[i][0]) / h
		return (2 * t * t * t - 3 * t * t + 1) * pts[i][1] + (t * t * t - 2 * t * t + t) * h * m[0] + (3 * t * t - 2 * t * t * t) * pts[i + 1][1] + (t * t * t - t * t) * h * m[1]
	return pts[-1][1]


## A whole car body in one skin: at each place along it a ring runs from the sill up the door, over the belt line,
## up the side glass and across the roof. `p`: l, w (halves), sill, r, axles; belt and roof [z, height] lines, the roof
## only between the foot of the windscreen and that of the back glass; screen [z0, z1], back [z2, z3]; side glass
## [from, to]; posts and seams (places along it); lean, lamps [front height, rear height], solid (no back glass).
static func body(kit: Dictionary, p: Dictionary) -> void:
	var l: float = p.l
	var w: float = p.w
	var r: float = p.r
	var zs: Array[float] = []
	for i in 37:
		zs.append(-l + 2.0 * l * i / 36.0)
	for a: float in p.axles:
		for k in 11:
			zs.append(a + (r + 0.05) * cos(PI * k / 10.0))
	zs.append_array([-l + 0.015, -l + 0.05, -l + 0.11, -l + 0.30, l - 0.015, l - 0.05, l - 0.11, l - 0.26])
	for q: float in p.screen + p.back + p.glass:
		zs.append(q)
	for q: float in p.posts:
		zs.append_array([q - 0.035, q + 0.035])
	zs.sort()
	for i in range(zs.size() - 1, 0, -1):
		if zs[i] - zs[i - 1] < 0.006:
			zs.remove_at(i)
	var top_w: float = p.lean
	var tallest := 0.0
	for q: Array in p.roof:
		tallest = maxf(tallest, q[1])
	var rings: Array = []
	for z in zs:
		var e := maxf(0.0, absf(z) - (l - 0.75)) / 0.75
		var end := maxf(0.0, absf(z) - (l - 0.11)) / 0.11
		var hw := w - float(p.get("taper", 0.15)) * pow(e, 2.3) - 0.045 * end * end
		var belt := _curve(p.belt, z) - 0.05 * end * end
		var y0: float = float(p.sill) + 0.09 * e * e
		for a: float in p.axles:
			var d := absf(z - a)
			if d < r + 0.05:
				y0 = maxf(y0, r + sqrt(maxf(0.0, (r + 0.05) * (r + 0.05) - d * d)))
		var roof := belt
		if z > p.screen[0] and z < p.back[1]:
			roof = maxf(belt, _curve(p.roof, z))
		var k := clampf((roof - belt) / maxf(tallest - belt, 0.01), 0.0, 1.0)
		var side := hw - 0.055
		var lift := 0.035 * (1.0 - k)
		var y1 := maxf(y0 + 0.01, 0.44 + 0.02 * e)
		var y2 := maxf(y1 + 0.01, lerpf(0.44, belt, 0.62))
		var in_ := side - top_w * k
		rings.append([
			Vector3(hw - 0.035, y0, z), Vector3(hw, minf(y1, belt - 0.03), z), Vector3(hw - 0.004, minf(y2, belt - 0.02), z), Vector3(hw - 0.022, belt - 0.035, z), Vector3(side, belt, z),
			Vector3(in_ - 0.01 * k, roof - 0.085 * k + lift * 0.3, z), Vector3(in_ - 0.075, roof - 0.018 * k + lift * 0.6, z), Vector3(in_ * 0.55, roof + 0.022 * k + lift, z), Vector3(0, roof + 0.032 * k + lift * 1.15, z)])
	var posts: Array = p.posts
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var z := (zs[i] + zs[i + 1]) / 2.0
		for k in 8:
			var key := "paint"
			var g := 1 if k < 3 else (2 if k < 5 else 3)
			if k == 2 and (z < -l + 0.30 or z > l - 0.26):
				key = "head" if z < 0.0 else "tail"
				g = 5
				if z < 0.0 and z < -l + 0.015:
					key = "paint"
			elif k == 4 and z > p.glass[0] and z < p.glass[1]:
				key = "glass"
				g = 6
				for q: float in posts:
					if absf(z - q) < 0.034:
						key = "trim"
			elif k >= 6 and z > p.screen[0] and z < p.screen[1]:
				key = "glass"
				g = 7
			elif k >= 6 and z > p.back[0] and z < p.back[1] and not p.get("solid", false):
				key = "glass"
				g = 8
			quad(kit, key, a[k], b[k], b[k + 1], a[k + 1], g)
			quad(kit, key, _mirror(a[k + 1]), _mirror(b[k + 1]), _mirror(b[k]), _mirror(a[k]), g)
	# The two ends, their outer corners lamps.
	for e: int in [0, rings.size() - 1]:
		var q: Array = rings[e]
		for k in 8:
			var a: Vector3 = q[k]
			var b: Vector3 = q[k + 1]
			var cuts := [1.0, 0.60, 0.0] if k == 2 else [1.0, 0.0]
			for j in cuts.size() - 1:
				var key: String = ("head" if e == 0 else "tail") if k == 2 and j == 0 else "paint"
				for s: float in [1.0, -1.0]:
					var c := [Vector3(a.x * cuts[j] * s, a.y, a.z), Vector3(a.x * cuts[j + 1] * s, a.y, a.z), Vector3(b.x * cuts[j + 1] * s, b.y, b.z), Vector3(b.x * cuts[j] * s, b.y, b.z)]
					if (e == 0) == (s > 0.0):
						c.reverse()
					quad(kit, key, c[0], c[1], c[2], c[3], 4)
	# Door gaps and handles, on the skin.
	for q: Array in p.seams:
		for s: float in [1.0, -1.0]:
			var a := _ring_at(rings, zs, q[0])
			var b := _ring_at(rings, zs, q[0] + 0.009)
			for k in 4:
				var c := [a[k], b[k], b[k + 1], a[k + 1]]
				for j in 4:
					c[j] = Vector3((c[j].x + 0.0025) * s, c[j].y, c[j].z)
				if s < 0.0:
					c.reverse()
				quad(kit, "trim", c[0], c[1], c[2], c[3])
			if q[1] != 0.0:
				var h := _ring_at(rings, zs, q[0] + q[1])
				var at: Vector3 = h[3] + Vector3(-0.004, -0.055, 0)
				block(kit, "paint", Vector3(at.x * s - 0.016, at.y - 0.014, at.z - 0.085), Vector3(at.x * s + 0.016, at.y + 0.012, at.z + 0.085), 0.02, 0.02, 0.004)
	# The dark underside and the wells behind the wheels.
	block(kit, "trim", Vector3(-w + 0.24, p.sill - 0.03, -l + 0.14), Vector3(w - 0.24, minf(0.66, r * 2.0 + 0.04), l - 0.14))
	for s: float in [1.0, -1.0]:
		block(kit, "trim", Vector3(s * (w - 0.10) - 0.05, p.sill - 0.015, p.axles[0] + r + 0.05), Vector3(s * (w - 0.10) + 0.05, p.sill + 0.05, p.axles[1] - r - 0.05))
	_face(kit, p, rings)


static func _mirror(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)


static func _ring_at(rings: Array, zs: Array[float], z: float) -> Array:
	for i in zs.size() - 1:
		if z <= zs[i + 1]:
			var t := clampf((z - zs[i]) / (zs[i + 1] - zs[i]), 0.0, 1.0)
			var out := []
			for k in rings[i].size():
				out.append((rings[i][k] as Vector3).lerp(rings[i + 1][k], t))
			return out
	return rings[-1]


## Grille, air dam, plates, mirrors and wipers.
static func _face(kit: Dictionary, p: Dictionary, rings: Array) -> void:
	var l: float = p.l
	var q: Array = rings[0]
	var lo: float = q[2].y
	var hi: float = q[3].y
	var x: float = q[2].x * 0.60
	# Tall cars have tall grilles.
	var deep := maxf(0.0, (lo - 0.55) * 0.75)
	lo -= deep
	block(kit, "trim", Vector3(-x + 0.02, lo - 0.02, -l - 0.010), Vector3(x - 0.02, hi - 0.012, -l + 0.05), 0.012, 0.0, 0.02)
	var bars := 3 + int(deep / 0.05)
	for i in bars:
		var y := lerpf(lo, hi - 0.02, (i + 0.5) / bars)
		block(kit, "steel", Vector3(-x + 0.05, y - 0.006, -l - 0.016), Vector3(x - 0.05, y + 0.006, -l))
	block(kit, "trim", Vector3(-0.60, float(p.sill) + 0.05, -l - 0.008), Vector3(0.60, float(p.sill) + 0.17, -l + 0.06), 0.02, 0.0, 0.06)
	q = rings[-1]
	var mid: float = (q[1].y + q[2].y) / 2.0
	block(kit, "white", Vector3(-0.152, mid - 0.075, l - 0.002), Vector3(0.152, mid + 0.077, l + 0.010))
	block(kit, "trim", Vector3(-0.70, float(p.sill) + 0.05, l - 0.06), Vector3(0.70, float(p.sill) + 0.17, l + 0.008), 0.0, 0.02, 0.05)
	var belt := _curve(p.belt, float(p.screen[0]) + 0.40)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * (float(p.w) + 0.065), belt + 0.07, float(p.screen[0]) + 0.42)
		block(kit, "paint", at - Vector3(0.085, 0.065, 0.055), at + Vector3(0.085, 0.065, 0.04), 0.03, 0.0, 0.02)
		block(kit, "glass", at + Vector3(-0.07, -0.05, 0.04), at + Vector3(0.07, 0.05, 0.046))
		block(kit, "trim", at + Vector3(-s * 0.13 - 0.05, -0.075, -0.03), at + Vector3(-s * 0.13 + 0.05, -0.045, 0.03))
		# Wipers, asleep at the foot of the windscreen.
		var z: float = float(p.screen[0]) + 0.05
		block(kit, "trim", Vector3(s * 0.34 - 0.27, belt + 0.035, z), Vector3(s * 0.34 + 0.27, belt + 0.052, z + 0.025))


static func _car(kit: Dictionary, kind: String) -> void:
	var l: float = LENGTH[kind] / 2.0
	var p := {}
	match kind:
		"sedan", "police":
			p = {"l": l, "w": 0.915, "sill": 0.20, "r": 0.335, "axles": [-l + 0.90, l - 1.04], "lean": 0.235,
				"belt": [[-l, 0.66], [-l + 0.25, 0.755], [-l + 1.25, 0.905], [l - 1.2, 0.985], [l - 0.10, 1.00], [l, 0.96]],
				"roof": [[-l + 1.12, 0.88], [-l + 1.62, 1.20], [-l + 2.15, 1.415], [-l + 2.75, 1.455], [l - 1.60, 1.425], [l - 1.05, 1.23], [l - 0.52, 0.99]],
				"screen": [-l + 1.12, -l + 2.05], "back": [l - 1.52, l - 0.52], "glass": [-l + 1.60, l - 1.02], "posts": [-l + 2.62, l - 1.42], "seams": [[-l + 1.50, 0.0], [-l + 2.60, -0.14], [l - 1.42, -0.14]]}
		"suv":
			p = {"l": l, "w": 0.935, "sill": 0.27, "r": 0.37, "axles": [-l + 0.88, l - 0.96], "lean": 0.18, "taper": 0.12,
				"belt": [[-l, 0.84], [-l + 0.2, 0.94], [-l + 1.05, 1.05], [l - 0.9, 1.10], [l, 1.08]],
				"roof": [[-l + 0.98, 1.03], [-l + 1.42, 1.38], [-l + 1.90, 1.66], [-l + 2.5, 1.715], [l - 0.55, 1.69], [l - 0.22, 1.42], [l - 0.03, 1.07]],
				"screen": [-l + 0.98, -l + 1.82], "back": [l - 0.42, l - 0.03], "glass": [-l + 1.42, l - 0.36], "posts": [-l + 2.42, l - 1.32], "seams": [[-l + 1.34, 0.0], [-l + 2.40, -0.14], [l - 1.34, -0.14]]}
		"pickup":
			p = {"l": l, "w": 0.965, "sill": 0.34, "r": 0.40, "axles": [-l + 0.96, l - 1.24], "lean": 0.17, "taper": 0.09,
				"belt": [[-l, 0.96], [-l + 0.2, 1.05], [-l + 1.3, 1.14], [l, 1.16]],
				"roof": [[-l + 1.18, 1.12], [-l + 1.62, 1.50], [-l + 2.05, 1.79], [-l + 2.5, 1.845], [0.50, 1.83], [0.68, 1.62], [0.84, 1.14]],
				"screen": [-l + 1.18, -l + 2.0], "back": [0.56, 0.84], "glass": [-l + 1.62, 0.60], "posts": [-l + 2.55], "seams": [[-l + 1.50, 0.0], [-l + 2.53, -0.14], [0.70, -0.14], [0.92, 0.0]]}
		"van":
			p = {"l": l, "w": 0.975, "sill": 0.28, "r": 0.36, "axles": [-l + 0.93, l - 1.12], "lean": 0.12, "taper": 0.09, "solid": true,
				"belt": [[-l, 0.90], [-l + 0.14, 1.00], [-l + 0.80, 1.16], [l, 1.20]],
				"roof": [[-l + 0.62, 1.13], [-l + 1.05, 1.56], [-l + 1.58, 2.02], [-l + 2.1, 2.125], [l - 0.3, 2.12], [l - 0.08, 2.05], [l, 1.98]],
				"screen": [-l + 0.62, -l + 1.50], "back": [l - 0.05, l], "glass": [-l + 1.05, -l + 2.22], "posts": [], "seams": [[-l + 1.02, 0.0], [-l + 2.20, -0.14], [-l + 3.35, 0.14]]}
	body(kit, p)
	_wheels(kit, p.w - 0.135, p.r, p.axles)
	match kind:
		"suv":
			for s: float in [-1.0, 1.0]:
				block(kit, "trim", Vector3(s * 0.66 - 0.018, 1.70, -0.45), Vector3(s * 0.66 + 0.018, 1.765, l - 0.70), 0.05, 0.05)
		"pickup":
			block(kit, "trim", Vector3(-0.80, 1.185, 0.98), Vector3(0.80, 1.212, l - 0.09))
		"police":
			block(kit, "trim", Vector3(-0.55, 1.475, -0.30), Vector3(0.55, 1.59, 0.0), 0.02, 0.02, 0.02)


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
	body(kit, {"l": l, "w": 1.0, "sill": 0.30, "r": 0.36, "axles": ax, "lean": 0.11, "taper": 0.09, "solid": true,
		"belt": [[-l, 0.92], [-l + 0.14, 1.06], [-l + 0.74, 1.23], [l, 1.26]],
		"roof": [[-l + 0.58, 1.20], [-l + 1.05, 1.72], [-l + 1.60, 2.30], [-l + 2.1, 2.42], [l - 0.3, 2.42], [l - 0.08, 2.36], [l, 2.28]],
		"screen": [-l + 0.58, -l + 1.52], "back": [l - 0.05, l], "glass": [-l + 1.05, -l + 2.32], "posts": [], "seams": [[-l + 1.02, 0.0], [-l + 2.32, -0.14], [-l + 3.5, 0.14]]})
	_wheels(kit, 0.875, 0.36, ax, 0.235)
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
