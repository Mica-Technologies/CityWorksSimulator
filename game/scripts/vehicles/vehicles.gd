class_name Vehicles
extends RefCounted
## Cars, vans and trucks shaped in code: a body lofted along its length from a side profile, with
## wheel arches cut into it and a glasshouse on top. Nose along -Z, wheels on y = 0. The paint takes
## the colour of the instance it is drawn as; everything else has its own.

const LENGTH := {"sedan": 4.75, "suv": 4.7, "pickup": 5.6, "van": 5.6, "bucket": 7.6, "crew": 5.9, "parking": 3.95, "service": 5.95, "bus": 11.8, "truck": 8.4, "police": 4.85, "engine": 9.8, "ladder": 12.2, "ambulance": 7.2, "tow": 9.4}
## Whites, blacks and greys are most of what is on the road.
const PAINT := [Color(0.72, 0.72, 0.7), Color(0.78, 0.78, 0.76), Color(0.7, 0.7, 0.69), Color(0.018, 0.018, 0.021), Color(0.022, 0.023, 0.026), Color(0.014, 0.014, 0.016), Color(0.12, 0.125, 0.13), Color(0.07, 0.075, 0.08), Color(0.17, 0.175, 0.18), Color(0.4, 0.41, 0.42), Color(0.46, 0.47, 0.48), Color(0.2, 0.012, 0.014), Color(0.13, 0.01, 0.012), Color(0.018, 0.04, 0.115), Color(0.03, 0.075, 0.17), Color(0.014, 0.034, 0.024), Color(0.25, 0.21, 0.155), Color(0.1, 0.045, 0.022)]

## While a kit has this, the faces that `quad` adds to it stand moved by so much.
const SHIFT := "_shift"
## While it has this, [where the hub is, the radius], what `quad` adds under "wheel:" and a number is part of that wheel. The
## numbers are those of car_wheel.gdshader. All the wheels of a vehicle are one surface.
const HUB := "_hub"
## And this is the room behind its panes, as car_glass.gdshader has it: Vector4(back of the first seats, back of the last,
## how high the eyes are, half how wide). Glass that is added without it is a mirror.
const ROOM := "_room"
## The middle of a round lamp and its size, while `Coachwork.lathe` makes one: car_lamp.gdshader draws rings in it.
const LENS := "_lens"
const STEERS := 32.0
const STYLES := {"sedan": 0, "suv": 1, "pickup": 2, "van": 3, "service": 3, "parking": 4}      # of the wheels' faces
## What those numbers look like where that shader is not used: [color, how rough, how much of a metal].
const WHEEL := [[Color(0.035, 0.035, 0.036), 0.92, 0.0], [Color(0.55, 0.56, 0.58), 0.36, 0.7], [Color(0.52, 0.54, 0.55), 0.45, 0.5], [Color(0.028, 0.028, 0.031), 0.7, 0.0], [Color(0.164, 0.173, 0.188), 0.5, 0.0], [Color(0.02, 0.02, 0.02), 0.7, 0.0], [Color(0.02, 0.02, 0.024), 0.7, 0.0], [Color.BLACK, 0.7, 0.0], [Color(0.40, 0.41, 0.42), 0.45, 0.5]]
const PANE := [Color(0.25, 0.265, 0.273), 0.08, 0.0]

static var _meshes := {}
static var _mats := {}
static var _surfaces := {}


static var _others: Array[Dictionary] = []
static var _worn := {}               # the liveries they are painted in

## A map with other liveries than the last one's gets its vehicles built afresh. Whether it was so.
static func repaint() -> bool:
	var now: Dictionary = Maps.here().get("livery", {})
	if now == _worn:
		return false
	_worn = now
	for d: Dictionary in [_meshes, _mats, _surfaces, _plain, _whole] + _others:
		d.clear()
	return true


## Whoever keeps parts of painted vehicles somewhere else gives that in here, to be built afresh as well. They come to this
## script and it does not name them: the signal engine loads it in tests where nothing of the game is running.
static func also(kept: Dictionary) -> Dictionary:
	_others.append(kept)
	return kept


static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	if key.begins_with("col:"):
		m.albedo_color = Color.html(key.substr(4))
		m.roughness = 0.45
	elif key.begins_with("tone:"):
		# A second color of the same paint, for bodies that have two.
		m.albedo_color = Color.html(key.substr(5))
		m.roughness = 0.42
		m.clearcoat_enabled = true
		m.clearcoat = 0.8
		m.clearcoat_roughness = 0.10
	match key:
		"paint":
			m.vertex_color_use_as_albedo = true
			m.vertex_color_is_srgb = false
			# The color itself is satin, and the clear coat over it is what shines.
			m.roughness = 0.46
			m.metallic = 0.12
			m.clearcoat_enabled = true
			m.clearcoat = 0.8
			m.clearcoat_roughness = 0.10
		"glass", "wheel":
			var s := ShaderMaterial.new()
			s.shader = load("res://shaders/car_glass.gdshader" if key == "glass" else "res://shaders/car_wheel.gdshader")
			_mats[key] = s
			return s
		"rubber": m.albedo_color = Color(0.022, 0.022, 0.023); m.roughness = 0.92
		"rim": m.albedo_color = Color(0.55, 0.56, 0.58); m.roughness = 0.32; m.metallic = 0.75
		"steel": m.albedo_color = Color(0.52, 0.54, 0.55); m.roughness = 0.45; m.metallic = 0.5
		"trim": m.albedo_color = Color(0.028, 0.028, 0.031); m.roughness = 0.68; m.metallic_specular = 0.4
		"livery":
			var s := ShaderMaterial.new()
			s.shader = load("res://shaders/livery.gdshader")
			_mats[key] = s
			return s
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
		"engine_red", "engine_paint": m.albedo_color = Color.html(Maps.livery("engine", "")) if key == "engine_paint" and Maps.livery("engine", "") else Color(0.50, 0.018, 0.022); m.roughness = 0.24; m.clearcoat_enabled = true; m.clearcoat_roughness = 0.1
		"hose_white": m.albedo_color = Color(0.74, 0.71, 0.60); m.roughness = 0.95
		"cloth": m.albedo_color = Color(0.09, 0.095, 0.10); m.roughness = 0.95
	_mats[key] = m
	return m


static func mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		if Fleet.has(kind):
			_meshes[kind] = Fleet.mesh(kind)
			return _meshes[kind]
		if kind == "police":
			_meshes[kind] = Cruiser.mesh()
			return _meshes[kind]
		var kit := {}
		match kind:
			"service": _service(kit)
			"bus": Coachwork.bus(kit)
			"truck": Coachwork.box_truck(kit)
			"tow": _tow(kit)
			"engine": Rigs.engine(kit)
			"ladder": Rigs.ladder(kit)
			"ambulance":
				load("res://scripts/medic/ambulance.gd").build(kit)       # by its path: a test without the game running has no GameState
				_meshes[kind] = Fleet._commit(kit)
				return _meshes[kind]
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
			if q[0] == "livery":
				continue             # flat on the rest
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
## has nine and some thousands. Corners that share a cube a hand wide become one; `far` takes larger ones, for a
## car a few streets off.
static func plain(kind: String, far := false) -> ArrayMesh:
	var as_ := kind + ("~far" if far else "")
	if not _plain.has(as_):
		# Those with many small parts need larger cubes to stay below what one from afar may cost.
		var cell := Vector3(0.24, 0.17, 0.30) if not Fleet.has(kind) or kind.begins_with("parking") else Vector3(0.38, 0.28, 0.48)
		if far:
			cell = Vector3(0.62, 0.36, 0.72)
		var m := _coarse(kind, cell)
		while m.surface_get_array_index_len(0) >= FAR * 3 and cell.x < 0.8:
			cell *= 1.18
			m = _coarse(kind, cell)
		_plain[as_] = m
	return _plain[as_]


const FAR := 1000                    # faces

static func _coarse(kind: String, cell: Vector3) -> ArrayMesh:
	var sum := {}               # cube -> [middle of the corners in it, how many]
	for q: Array in surfaces(kind):
		if q[0] == "livery":
			continue
		for v: Vector3 in q[1][Mesh.ARRAY_VERTEX]:
			var c := Vector3i((v / cell).round())
			var had: Array = sum.get(c, [Vector3.ZERO, 0])
			sum[c] = [had[0] + v, had[1] + 1]
	var at := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var index := PackedInt32Array()
	for q: Array in surfaces(kind):
		if q[0] == "livery":
			continue
		var v: PackedVector3Array = q[1][Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = q[1][Mesh.ARRAY_NORMAL]
		var code: PackedVector2Array = q[1][Mesh.ARRAY_TEX_UV2] if q[0] == "wheel" else PackedVector2Array()
		var ix: PackedInt32Array = q[1][Mesh.ARRAY_INDEX] if q[1][Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var m := mat(q[0]) as StandardMaterial3D
		var c := m.albedo_color.srgb_to_linear() if m else Color(0.72, 0.73, 0.72) if q[0] == "head" else Color(0.26, 0.01, 0.01)
		if q[0] == "glass":
			c = (PANE[0] as Color).srgb_to_linear()
		var what: float = {"glass": 0.08, "paint": 2.0, "head": 3.0, "tail": 4.0}.get(q[0], m.roughness if m else 0.5)
		var mine := {}           # cube and side it faces -> its corner here
		var seen := {}
		for i in range(0, ix.size(), 3):
			var a := Vector3i((v[ix[i]] / cell).round())
			var b := Vector3i((v[ix[i + 1]] / cell).round())
			var d := Vector3i((v[ix[i + 2]] / cell).round())
			if a == b or b == d or a == d:
				continue
			if not code.is_empty():
				var w: Array = wheel_look(code[ix[i]].y)
				c = (w[0] as Color).srgb_to_linear()
				what = w[1]
			var turn: Array = [a, b, d] if a < b and a < d else ([b, d, a] if b < d else [d, a, b])
			if seen.has(turn):
				continue
			seen[turn] = true
			for k in 3:
				var cube: Vector3i = [a, b, d][k]
				var face := n[ix[i + k]]
				var key := [cube, Vector3i((face * 1.2).round())] if code.is_empty() else [cube, Vector3i((face * 1.2).round()), what]
				if not mine.has(key):
					mine[key] = at.size()
					at.append(sum[cube][0] / float(sum[cube][1]))
					normals.append(face)
					uv.append(Vector2(c.r, c.g))
					uv2.append(Vector2(c.b, what))
				index.append(mine[key])
	if not kind.contains("plain"):
		var col := Fleet.paint(0) if Fleet.has(kind) else Cruiser._col(0)
		for q: Array in Fleet.far_stripe(kind):
			var first := at.size()
			var high: float = q[5] if q.size() > 5 else 0.12
			for c: Vector2 in [Vector2(q[2], q[3]), Vector2(q[2], q[4]), Vector2(float(q[2]) + high, q[4]), Vector2(float(q[2]) + high, q[3])]:
				at.append(Vector3(float(q[0]) * float(q[1]), c.x, c.y))
				normals.append(Vector3(q[0], 0, 0))
				uv.append(Vector2(col.r, col.g))
				uv2.append(Vector2(col.b, 0.4))
			for k: int in ([0, 1, 2, 0, 2, 3] if q[0] > 0.0 else [0, 2, 1, 0, 3, 2]):
				index.append(first + k)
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
		var made_of: String = q[0]
		var soft := made_of not in ["wheel", "rubber", "rim"]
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


## The same of any mesh made here, whatever is on it.
static func parted(m: Mesh) -> Array:
	var out := []
	for i in m.get_surface_count():
		out.append([str(_mats.find_key(m.surface_get_material(i))), m.surface_get_arrays(i)])
	return out


static func from_surfaces(list: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for q: Array in list:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[1])
		m.surface_set_material(m.get_surface_count() - 1, mat(q[0]))
	return m


## Adds what a tool has made to a mesh. Two faces back to back leave a point with no normal, which the renderer turns
## into a blot of light; such a point looks up.
static func finish(st: SurfaceTool, m: ArrayMesh) -> void:
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(st))


## What a tool has made, with corners that are the same kept once: that takes a third of the memory.
static func arrays(st: SurfaceTool) -> Array:
	st.index()
	var a := st.commit_to_arrays()
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bad := false
	for i in normals.size():
		if not normals[i].is_finite() or normals[i].length_squared() < 0.25:
			normals[i] = Vector3.UP
			bad = true
	if bad:
		a[Mesh.ARRAY_NORMAL] = normals
	return a


static func _st(kit: Dictionary, key: String) -> SurfaceTool:
	if not kit.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if key in ["glass", "wheel", "head", "tail"]:
			st.set_uv(Vector2.ZERO)      # every corner of these says something with them
			st.set_uv2(Vector2.ZERO)
		kit[key] = st
	return kit[key]


## What a part of a wheel looks like by its number, with whatever else is in that: see WHEEL.
static func wheel_look(code: float) -> Array:
	return WHEEL[mini(int(fmod(code, STEERS)), 8)]


## Sets the wheel that is built next: see HUB. Those before the middle of a vehicle steer.
static func hub(kit: Dictionary, at: Vector3, r: float) -> void:
	kit[HUB] = [at, r + (STEERS if at.z < 0.0 else 0.0)]


static func quad(kit: Dictionary, key: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, smooth := -1) -> void:
	var on_wheel := key.begins_with("wheel:")
	var st := _st(kit, "wheel" if on_wheel else key)
	var by: Vector3 = kit.get(SHIFT, Vector3.ZERO)
	var from := Vector3.ZERO
	var code := 0.0
	if on_wheel:
		from = kit[HUB][0]
		code = float(key.substr(6)) + float(kit[HUB][1])
	elif key == "glass":
		var room: Vector4 = kit.get(ROOM, Vector4.ZERO)
		st.set_uv(Vector2(room.x, room.y))
		st.set_uv2(Vector2(room.z, room.w))
	var lens: Array = kit.get(LENS, []) if key == "head" or key == "tail" else []
	if key == "head" or key == "tail":
		st.set_uv2(Vector2(0.0 if lens.is_empty() else 1.0, 0.0))
		st.set_uv(Vector2.ZERO)
	# At the tip of a cone or a cap one of the two has no area.
	for k in 2:
		var p := b if k == 0 else c
		var q := c if k == 0 else d
		if (p - a).cross(q - a).length_squared() < 1.0e-17:
			continue
		for v: Vector3 in [a, p, q]:
			st.set_smooth_group(smooth)
			st.set_color(Color.WHITE)
			if on_wheel:
				st.set_uv(Vector2(v.y - from.y, v.z - from.z))
				st.set_uv2(Vector2(v.x - from.x, code))
			elif not lens.is_empty():
				st.set_uv(Vector2(v.x - lens[0].x, v.y - lens[0].y) / float(lens[1]))
			st.add_vertex(v + by)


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


## A car's wheel: a tire, a lip and a face a little hollow, on which the shader draws spokes in one of its styles.
static func wheel(kit: Dictionary, at: Vector3, r: float, w: float, style := 0) -> void:
	var out := Vector3(signf(at.x), 0, 0)
	var h := w / 2.0
	hub(kit, at, r)
	Coachwork.tyre(kit, at, r, w)
	Coachwork.lathe(kit, "wheel:1", at, out, [[r * 0.70, h - 0.014], [r * 0.665, h + 0.003]], 20)
	Coachwork.lathe(kit, "wheel:%d" % (8 + style), at, out, [[r * 0.665, h + 0.003], [r * 0.60, h - 0.014], [r * 0.17, h - 0.002], [0.0, h + 0.008]], 20)
	Coachwork.lathe(kit, "wheel:3", at, -out, [[r * 0.70, h - 0.02], [0.0, h - 0.02]], 8)
	kit.erase(HUB)


## Straight lines through [z, value] points.
static func _along(pts: Array, z: float) -> float:
	for i in pts.size() - 1:
		if z <= pts[i + 1][0]:
			var t: float = clampf((z - pts[i][0]) / maxf(pts[i + 1][0] - pts[i][0], 0.001), 0.0, 1.0)
			return lerpf(pts[i][1], pts[i + 1][1], t * t * (3.0 - 2.0 * t))
	return pts[-1][1]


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
## [from, to]; posts and seams (places along it); lean, lamps [front height, rear height], solid (no back glass);
## cab (a truck's: it ends square, with nothing on its back).
static func body(kit: Dictionary, p: Dictionary) -> void:
	var made := rings_of(p)
	var zs: Array[float] = made[0]
	var rings: Array = made[1]
	var l: float = p.l
	var w: float = p.w
	var r: float = p.r
	var cab: bool = p.get("cab", false)
	kit[ROOM] = _room(p, kit.get(SHIFT, Vector3.ZERO))
	for i in rings.size() - 1:
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var z := (zs[i] + zs[i + 1]) / 2.0
		for k in 8:
			var key := "paint"
			var g := 1 if k < 3 else (2 if k < 5 else 3)
			if k == 2 and (z < -l + 0.30 or (z > l - 0.26 and not cab)):
				key = "head" if z < 0.0 else "tail"
				if z < 0.0 and p.get("masked", false):
					key = "paint"         # it has a front of its own
				g = 5
				if z < 0.0 and z < -l + 0.015:
					key = "paint"
				if key == "paint":
					key = _tone(p, k, z)
			elif k >= 4:
				key = pane(p, k, z)
				if key == "glass":
					g = 6 if k == 4 else (7 if z < p.screen[1] else 8)
				elif key == "paint":
					key = _tone(p, k, z)
			else:
				key = _tone(p, k, z)
			quad(kit, key, a[k], b[k], b[k + 1], a[k + 1], g)
			quad(kit, key, _mirror(a[k + 1]), _mirror(b[k + 1]), _mirror(b[k]), _mirror(a[k]), g)
	kit.erase(ROOM)
	# The two ends, their outer corners lamps.
	for e: int in [0, rings.size() - 1]:
		var q: Array = rings[e]
		for k in 8:
			var a: Vector3 = q[k]
			var b: Vector3 = q[k + 1]
			var cuts := [1.0, 0.60, 0.0] if k == 2 else [1.0, 0.0]
			for j in cuts.size() - 1:
				var key: String = ("head" if e == 0 else "tail") if k == 2 and j == 0 and not (cab and e > 0) and not (e == 0 and p.get("masked", false)) else _tone(p, 0, -l if e == 0 else l)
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
	if not cab and not p.get("masked", false):
		_lids(kit, p, zs, rings)
	# The dark underside and the wells behind the wheels.
	var high := minf(0.66, r * 2.0 + 0.04)
	var parts: Array = [[-l + 0.14, l - 0.14, high]]
	if p.has("under"):           # a low car: it stays under the floor between the wheels, see CabKit
		parts = [[-l + 0.14, p.under[1], high], [p.under[1], p.under[2], p.under[0]], [p.under[2], l - 0.14, high]]
	for q: Array in parts:
		block(kit, "trim", Vector3(-w + 0.24, p.sill - 0.03, q[0]), Vector3(w - 0.24, q[2], q[1]))
	for s: float in [1.0, -1.0]:
		block(kit, "trim", Vector3(s * (w - 0.10) - 0.05, p.sill - 0.015, p.axles[0] + r + 0.05), Vector3(s * (w - 0.10) + 0.05, p.sill + 0.05, l if cab else p.axles[1] - r - 0.05))
	_face(kit, p, rings)


## What one sees behind the panes of a body: see ROOM. `seat` is how far behind the top of the windshield its driver sits.
static func _room(p: Dictionary, by: Vector3) -> Vector4:
	var eye: float = float(p.screen[1]) + float(p.get("seat", 0.38))
	var top := 0.0
	for q: Array in p.roof:
		top = maxf(top, q[1])
	var walled: bool = p.get("cab", false) or p.get("solid", false)
	return Vector4(eye + 0.18 + by.z, eye + 0.18 + by.z + (-1.0 if walled else 0.85), minf(top - 0.35, _curve(p.belt, eye) + 0.47), float(p.w) - 0.11)


## The gaps round the hood, and round the lid or the gate at the back.
static func _lids(kit: Dictionary, p: Dictionary, zs: Array[float], rings: Array) -> void:
	var l: float = p.l
	var ends := [[-l + 0.12, float(p.screen[0]) - 0.02]]
	if float(p.back[1]) < l - 0.3 and not p.get("solid", false):
		ends.append([float(p.back[1]) + 0.02, l - 0.12])
	for q: Array in ends:
		var line := []
		for z in zs:
			if z > q[0] and z < q[1]:
				line.append(_ring_at(rings, zs, z))
		for i in line.size() - 1:
			for s: float in [1.0, -1.0]:
				var a: Vector3 = (line[i][5] as Vector3).lerp(line[i][6], 0.35) + Vector3(0, 0.0025, 0)
				var b: Vector3 = (line[i + 1][5] as Vector3).lerp(line[i + 1][6], 0.35) + Vector3(0, 0.0025, 0)
				var slope := ((line[i][6] as Vector3) - (line[i][5] as Vector3)).normalized() * 0.008
				var c := [a, b, b + slope, a + slope]
				for j in 4:
					c[j] = Vector3(c[j].x * s, c[j].y, c[j].z)
				if s < 0.0:
					c.reverse()
				quad(kit, "trim", c[0], c[1], c[2], c[3])


## Which of its two paints a part of the skin has. `tone`: the second one, up to where it reaches from the front, from
## where it goes on to the back, and whether it is on the sides too or on the hood alone. The roof keeps the first.
static func _tone(p: Dictionary, k: int, z: float) -> String:
	if not p.has("tone"):
		return "paint"
	var q: Array = p.tone
	if k >= 3 and z < p.screen[0] or q[3] and k < 4 and (z < q[1] or z > q[2]):
		return q[0]
	return "paint"


## The outline of a body at each place along it, from the sill to the middle of the roof: [places, outlines]. The
## inside of a cab is made from the same ones, see CabKit.
static func rings_of(p: Dictionary) -> Array:
	var l: float = p.l
	var w: float = p.w
	var r: float = p.r
	var cab: bool = p.get("cab", false)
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
	if p.has("tone"):
		zs.append_array([p.tone[1], p.tone[2]])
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
		if cab and z > 0.0:
			e = 0.0
			end = 0.0
		var hw := w - float(p.get("taper", 0.15)) * pow(e, 2.3) - 0.045 * end * end
		var belt := _curve(p.belt, z) - 0.05 * end * end
		var y0: float = float(p.sill) + 0.09 * e * e
		for a: float in p.axles:
			var d := absf(z - a)
			if d < r + 0.05:
				y0 = maxf(y0, r + sqrt(maxf(0.0, (r + 0.05) * (r + 0.05) - d * d)))
		var roof := belt
		if z > p.screen[0] and (z < p.back[1] or cab):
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
	return [zs, rings]


## What a body has over its belt line at a place along it, on the strip `k` of its outline: paint, glass or a post.
static func pane(p: Dictionary, k: int, z: float) -> String:
	if k == 4 and z > p.glass[0] and z < p.glass[1]:
		for q: float in p.posts:
			if absf(z - q) < 0.034:
				return "trim"
		return "glass"
	if k >= 6 and (z > p.screen[0] and z < p.screen[1] or z > p.back[0] and z < p.back[1] and not p.get("solid", false)):
		return "glass"
	return "paint"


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
	if p.get("cab", false):
		for s: float in [-1.0, 1.0]:
			var at: float = float(p.screen[0]) + 0.05
			var foot := _curve(p.belt, float(p.screen[0]) + 0.40)
			block(kit, "trim", Vector3(s * 0.36 - 0.29, foot + 0.035, at), Vector3(s * 0.36 + 0.29, foot + 0.052, at + 0.025))
		return
	q = rings[-1]
	var mid: float = (q[1].y + q[2].y) / 2.0
	block(kit, "white", Vector3(-0.152, mid - 0.075, l - 0.002), Vector3(0.152, mid + 0.077, l + 0.010))
	block(kit, "trim", Vector3(-0.70, float(p.sill) + 0.05, l - 0.06), Vector3(0.70, float(p.sill) + 0.17, l + 0.008), 0.0, 0.02, 0.05)
	var belt := _curve(p.belt, float(p.screen[0]) + 0.40)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * (float(p.w) + 0.065), belt + 0.07, float(p.screen[0]) + 0.42)
		block(kit, p.get("mirrors", "paint"), at - Vector3(0.085, 0.065, 0.055), at + Vector3(0.085, 0.065, 0.04), 0.03, 0.0, 0.02)
		block(kit, "glass", at + Vector3(-0.07, -0.05, 0.04), at + Vector3(0.07, 0.05, 0.046))
		block(kit, "trim", at + Vector3(-s * 0.13 - 0.05, -0.075, -0.03), at + Vector3(-s * 0.13 + 0.05, -0.045, 0.03))
		# Wipers, asleep at the foot of the windscreen.
		var z: float = float(p.screen[0]) + 0.05
		block(kit, "trim", Vector3(s * 0.34 - 0.27, belt + 0.035, z), Vector3(s * 0.34 + 0.27, belt + 0.052, z + 0.025))


## The shapes of the bodies, by kind. "truck_cab" is the ambulance's, "fleet_cab" the bucket truck's.
static func shape(kind: String) -> Dictionary:
	var l: float = LENGTH.get(kind, 0.0) / 2.0
	var p := {}
	match kind:
		"fleet_cab": return Fleet.shape(false)
		"crew": return Fleet.shape(true)
		"parking": return Fleet.small()
		"truck_cab":
			p = {"l": 1.45, "w": 1.04, "sill": 0.44, "r": 0.42, "axles": [-0.35], "lean": 0.12, "taper": 0.07, "solid": true, "cab": true, "masked": true, "seat": 0.57,
				"belt": [[-1.45, 1.07], [-1.35, 1.18], [-0.50, 1.32], [1.45, 1.36]],
				"roof": [[-0.52, 1.31], [-0.22, 1.70], [0.10, 2.04], [0.42, 2.115], [1.20, 2.11], [1.45, 2.05]],
				"screen": [-0.52, 0.06], "back": [1.41, 1.45], "glass": [-0.18, 1.22], "posts": [0.12], "seams": [[0.13, 0.0], [1.27, -0.14]]}
		"service":
			p = {"l": l, "w": 1.0, "sill": 0.30, "r": 0.36, "axles": [-l + 1.0, l - 1.2], "lean": 0.11, "taper": 0.09, "solid": true,
				"belt": [[-l, 0.92], [-l + 0.14, 1.06], [-l + 0.74, 1.23], [l, 1.26]],
				"roof": [[-l + 0.58, 1.20], [-l + 1.05, 1.72], [-l + 1.60, 2.30], [-l + 2.1, 2.42], [l - 0.3, 2.42], [l - 0.08, 2.36], [l, 2.28]],
				"screen": [-l + 0.58, -l + 1.52], "back": [l - 0.05, l], "glass": [-l + 1.05, -l + 2.32], "posts": [], "seams": [[-l + 1.02, 0.0], [-l + 2.32, -0.14], [-l + 3.5, 0.14]]}
		"police": return Cruiser.shape()
		"sedan":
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
	return p


static func _car(kit: Dictionary, kind: String) -> void:
	var l: float = LENGTH[kind] / 2.0
	var p := shape(kind)
	body(kit, p)
	_wheels(kit, p.w - 0.135, p.r, p.axles, 0.225, STYLES[kind])
	match kind:
		"suv":
			for s: float in [-1.0, 1.0]:
				block(kit, "trim", Vector3(s * 0.66 - 0.018, 1.70, -0.45), Vector3(s * 0.66 + 0.018, 1.765, l - 0.70), 0.05, 0.05)
		"pickup":
			block(kit, "trim", Vector3(-0.80, 1.185, 0.98), Vector3(0.80, 1.212, l - 0.09))


static func _wheels(kit: Dictionary, x: float, r: float, zs: Array, w := 0.225, style := 0) -> void:
	for z: float in zs:
		for s: float in [-1.0, 1.0]:
			wheel(kit, Vector3(s * x, r, z), r, w, style)


## The player's service van: tall, white, with shelves of parts, a ladder rack and an amber beacon.
static func _service(kit: Dictionary) -> void:
	var l: float = LENGTH.service / 2.0
	var ax := [-l + 1.0, l - 1.2]
	body(kit, shape("service"))
	_wheels(kit, 0.875, 0.36, ax, 0.235, STYLES.service)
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


static func _move(kit: Dictionary, from: Dictionary, by: Vector3) -> void:
	for key: String in from:
		var arr: Array = from[key].commit_to_arrays()
		var st := _st(kit, key)
		for v: Vector3 in arr[Mesh.ARRAY_VERTEX]:
			st.set_smooth_group(-1)
			st.set_color(Color.WHITE)
			st.add_vertex(v + by)


## A towing company's flatbed, as traffic: the cab of a light truck, a long low bed and an amber bar.
static func _tow(kit: Dictionary) -> void:
	var l: float = LENGTH.tow / 2.0
	var ax := [-l + 1.15, l - 2.6]
	block(kit, "trim", Vector3(-0.5, 0.5, -l + 0.4), Vector3(0.5, 0.95, l - 0.6))
	block(kit, "white", Vector3(-1.1, 0.55, -l), Vector3(1.1, 1.45, -l + 2.1), 0.10, 0.0, 0.03)
	kit[ROOM] = Vector4(-l + 1.45, -l, 1.92, 0.95)
	block(kit, "glass", Vector3(-1.06, 1.45, -l + 0.12), Vector3(1.06, 2.25, -l + 2.05), 0.35, 0.0, 0.10)
	kit.erase(ROOM)
	block(kit, "white", Vector3(-0.98, 2.2, -l + 0.42), Vector3(0.98, 2.38, -l + 2.05), 0.15, 0.0, 0.08)
	block(kit, "amber", Vector3(-0.7, 2.38, -l + 1.0), Vector3(0.7, 2.50, -l + 1.25), 0.03, 0.03, 0.03)
	block(kit, "steel", Vector3(-1.18, 0.96, -l + 2.3), Vector3(1.18, 1.06, l))
	for s: float in [-1.0, 1.0]:
		block(kit, "engine_red", Vector3(s * 1.2 - 0.04, 0.90, -l + 2.3), Vector3(s * 1.2 + 0.04, 1.12, l - 0.1))
		block(kit, "head", Vector3(s * 0.85 - 0.14, 0.75, -l - 0.02), Vector3(s * 0.85 + 0.14, 0.95, -l + 0.05))
		block(kit, "tail", Vector3(s * 0.9 - 0.12, 0.70, l - 0.65), Vector3(s * 0.9 + 0.12, 0.84, l - 0.58))
	block(kit, "engine_red", Vector3(-1.18, 1.06, -l + 2.3), Vector3(1.18, 1.95, -l + 2.36))
	for z: float in ax:
		for s: float in [-1.0, 1.0]:
			Coachwork.truck_wheel(kit, Vector3(s, 0.46, z), 0.46, 0.28, z > 0.0)
