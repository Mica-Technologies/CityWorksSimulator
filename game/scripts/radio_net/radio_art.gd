class_name RadioArt
extends RefCounted
## Radios as things to hold: three handhelds, the one in a truck's dash and a dispatcher's desk, made in
## code at their real sizes. Metres, y up, fronts toward -Z. Each comes back as a Handset or a Node3D whose
## screen is live: give it `show_data` with what RadioNet.shows says.

const MM := 0.001
## Body in mm, and where its live screen is on the face.
const MODELS := {
	"TB-41": {"name": "Tarnbrook TB-41", "size": Vector3(60, 135, 35), "screen": Rect2(9.5, 38, 41, 35), "for": "police, fire and the radio works", "watts": 3.0},
	"TB-38": {"name": "Tarnbrook TB-38", "size": Vector3(70, 140, 45), "screen": Rect2(12, 22, 46, 35), "for": "fire ground and works crews", "watts": 3.0},
	"QT-5": {"name": "Quillmere QT-5", "size": Vector3(65, 115, 35), "screen": Rect2(12, 17, 41, 21), "for": "plain repeaters", "watts": 4.0},
}

static var _mats := {}


## A handheld with its live face.
class Handset extends Node3D:
	var model := "TB-41"
	var face: RadioFace
	var lamp: MeshInstance3D
	var knob: Node3D
	var top := 0.0                  # of the aerial, over the foot

	func show_data(d: Dictionary) -> void:
		face.show_data(d)
		lamp.material_override = RadioArt.glow(Color(1.0, 0.12, 0.06) if d.get("tx", false) else Color(0.15, 1.0, 0.25) if d.get("rx", false) else Color(0.05, 0.05, 0.05), 3.0 if d.get("tx", false) or d.get("rx", false) else 0.0)
		knob.rotation.y = -float(d.get("place", 1)) * TAU / 16.0


static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.roughness = 0.62
	match key:
		"shell": m.albedo_color = Color(0.030, 0.031, 0.034); m.roughness = 0.55
		"rubber": m.albedo_color = Color(0.016, 0.016, 0.017); m.roughness = 0.88
		"key": m.albedo_color = Color(0.075, 0.078, 0.084); m.roughness = 0.6
		"rail": m.albedo_color = Color(0.26, 0.275, 0.295); m.metallic = 0.4; m.roughness = 0.42
		"hivis": m.albedo_color = Color(0.52, 0.72, 0.03); m.roughness = 0.5
		"orange": m.albedo_color = Color(0.83, 0.17, 0.015); m.roughness = 0.5
		"glass": m.albedo_color = Color(0.012, 0.013, 0.016); m.roughness = 0.12
		"hole": m.albedo_color = Color(0.004, 0.004, 0.004); m.roughness = 1.0; m.metallic_specular = 0.1
		"brass": m.albedo_color = Color(0.74, 0.62, 0.36); m.metallic = 0.7; m.roughness = 0.34
		"silver": m.albedo_color = Color(0.70, 0.71, 0.72); m.metallic = 0.75; m.roughness = 0.30
		"stone":
			m.albedo_texture = _stone()
			m.roughness = 0.97
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(1.6, 1.6, 1.6)
		"panel": m.albedo_color = Color(0.70, 0.71, 0.69); m.roughness = 0.6
		"tile": m.albedo_color = Color(0.33, 0.34, 0.34); m.roughness = 0.45
		"gravel":
			m.albedo_texture = _gravel()
			m.roughness = 1.0
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(0.45, 0.45, 0.45)
		"rust": m.albedo_color = Color(0.32, 0.11, 0.03); m.roughness = 0.95
		"rack": m.albedo_color = Color(0.045, 0.046, 0.05); m.roughness = 0.5; m.metallic = 0.2
		"unit": m.albedo_color = Color(0.085, 0.09, 0.10); m.roughness = 0.45
		"putty": m.albedo_color = Color(0.50, 0.50, 0.46); m.roughness = 0.55
		"desk": m.albedo_color = Color(0.30, 0.215, 0.135); m.roughness = 0.45
		"beige": m.albedo_color = Color(0.60, 0.58, 0.50); m.roughness = 0.5
		"mesh":
			m.albedo_texture = _links()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.metallic = 0.4
			m.roughness = 0.5
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_: return Hardware.mat(key)
	_mats[key] = m
	return m


static func glow(c: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "%s%.1f" % [c.to_html(), energy]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.3
		if energy > 0.0:
			m.emission_enabled = true
			m.emission = c
			m.emission_energy_multiplier = energy
		_mats[key] = m
	return _mats[key]


## Chain link: a diamond of wires, see-through between.
static func _links() -> ImageTexture:
	var n := 64
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var a := absf(fposmod(x + y, n) - n / 2.0)
			var b := absf(fposmod(x - y, n) - n / 2.0)
			var d := minf(a, b)
			var v := clampf((4.4 - d) / 1.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(0.56, 0.58, 0.59, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _gravel() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	var c := FastNoiseLite.new()
	c.noise_type = FastNoiseLite.TYPE_CELLULAR
	c.frequency = 0.11
	c.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var e := FastNoiseLite.new()
	e.noise_type = FastNoiseLite.TYPE_CELLULAR
	e.frequency = 0.11
	e.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var tone := c.get_seamless_image(n, n)
	var gap := e.get_seamless_image(n, n)
	for y in n:
		for x in n:
			var v := 0.20 + 0.20 * tone.get_pixel(x, y).r
			v *= 0.45 + 0.55 * smoothstep(0.0, 0.35, gap.get_pixel(x, y).r)
			img.set_pixel(x, y, Color(v * 1.02, v, v * 0.95))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Small stones showing in the face of a casting.
static func _stone() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, true, Image.FORMAT_RGB8)
	var c := FastNoiseLite.new()
	c.noise_type = FastNoiseLite.TYPE_CELLULAR
	c.frequency = 0.16
	c.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	var w := FastNoiseLite.new()
	w.frequency = 0.012
	var a := c.get_seamless_image(n, n)
	var b := w.get_seamless_image(n, n)
	for y in n:
		for x in n:
			var g := a.get_pixel(x, y).r
			var v := 0.88 + 0.16 * b.get_pixel(x, y).r + (0.20 * (g - 0.5))
			img.set_pixel(x, y, Color(0.66 * v, 0.61 * v, (0.52 + 0.05 * g) * v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A line of points made into a smooth bend: six short pieces for each length.
static func bend(pts: Array) -> Array:
	var out: Array = []
	for i in pts.size() - 1:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var d: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in 6:
			out.append(b.cubic_interpolate(c, a, d, k / 6.0))
	out.append(pts[-1])
	return out


static func even(r: float, n: int) -> Array:
	var out: Array = []
	out.resize(n)
	out.fill(r)
	return out


static var _made := {}

## The sites are built alike: a piece that has been made before, at any of them, is the same mesh again.
static func commit(kit: Dictionary) -> ArrayMesh:
	var form := []
	var id := []
	for key: String in kit:
		var st: SurfaceTool = kit[key]
		st.generate_normals()
		var a := Vehicles.arrays(st)
		form.append([key, a])
		id.append_array([key, a[Mesh.ARRAY_VERTEX].size(), hash(a[Mesh.ARRAY_VERTEX]), hash(a[Mesh.ARRAY_INDEX])])
	if not _made.has(id):
		var m := ArrayMesh.new()
		for q: Array in form:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q[1])
			m.surface_set_material(m.get_surface_count() - 1, mat(q[0]))
		_made[id] = m
	return _made[id]


static func put(parent: Node3D, kit: Dictionary, far := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = commit(kit)
	mi.visibility_range_end = far
	parent.add_child(mi)
	return mi


## The same for a mesh that is made already.
static func show(parent: Node3D, m: Mesh, far := 0.0, where := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = where
	mi.visibility_range_end = far
	parent.add_child(mi)
	return mi


static func at(x: float, y: float, z: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


## A block with round corners seen from the front and a soft edge front and back. Centre, half size, metres.
static func slab(kit: Dictionary, key: String, where: Transform3D, half: Vector3, r: float, soft := 0.002, sides := 5) -> void:
	r = minf(r, minf(half.x, half.y))
	var rings: Array = []
	for e: Array in [[-half.z, soft], [-half.z + soft, 0.0], [half.z - soft, 0.0], [half.z, soft]]:
		var ring: Array[Vector3] = []
		var hx := half.x - float(e[1])
		var hy := half.y - float(e[1])
		var q := maxf(r - float(e[1]), 0.0001)
		for c in 4:
			var mid := Vector2((hx - q) * (1 if c in [0, 3] else -1), (hy - q) * (1 if c < 2 else -1))
			for i in sides + 1:
				var a := PI / 2.0 * (c + float(i) / sides)
				ring.append(where * Vector3(mid.x + cos(a) * q, mid.y + sin(a) * q, e[0]))
		rings.append(ring)
	var n: int = rings[0].size()
	for i in 3:
		for j in n:
			var m := (j + 1) % n
			Vehicles.quad(kit, key, rings[i][j], rings[i + 1][j], rings[i + 1][m], rings[i][m], 1 if i == 1 else 2 + i)
	for e: Array in [[0, false], [3, true]]:
		var st := Vehicles._st(kit, key)
		var mid := where * Vector3(0, 0, -half.z if e[0] == 0 else half.z)
		for j in n:
			var a: Vector3 = rings[e[0]][j]
			var b: Vector3 = rings[e[0]][(j + 1) % n]
			for v: Vector3 in ([mid, b, a] if e[1] else [mid, a, b]):
				st.set_smooth_group(-1)
				st.set_color(Color.WHITE)
				st.add_vertex(v)


# ---------------------------------------------------------------- handhelds

## One of MODELS, standing on its foot at the origin. `look` is {color: shell, hivis or orange, mic: false}.
static func handheld(model: String, look := {}) -> Handset:
	var d: Dictionary = MODELS[model]
	var h := Handset.new()
	h.model = model
	h.name = model.replace("-", "")
	var s: Vector3 = d.size * MM
	var body: String = look.get("color", "shell")
	var kit := {}
	h.face = RadioFace.on(h, model, Vector2(d.size.x, d.size.y), 7.0, true)
	var z := -s.z / 2.0
	# Where a millimetre of the face, from its top left as you look at it, is on the model.
	var on := func(x: float, y: float, out := 0.0) -> Vector3: return Vector3(s.x / 2.0 - x * MM, s.y - y * MM, z - out * MM)
	match model:
		"TB-41": _tb41(kit, s, body, on)
		"TB-38": _tb38(kit, s, body, on)
		_: _qt5(kit, s, body, on)
	# The battery is the back half of the radio, with a line round it, and the clip is on that.
	slab(kit, "rubber", at(0, s.y * 0.44, s.z * 0.5 - 0.001), Vector3(s.x * 0.47, s.y * 0.40, 0.004), 0.006)
	slab(kit, "shell", at(0, s.y * 0.62, s.z * 0.5 + 0.010), Vector3(s.x * 0.20, s.y * 0.26, 0.0018), 0.006, 0.0008)
	Hardware.box(kit, "shell", at(0, s.y * 0.83, s.z * 0.5 + 0.005), Vector3(s.x * 0.17, 0.007, 0.006))
	put(h, kit)
	var scr: Rect2 = d.screen
	var mid: Vector3 = on.call(scr.position.x + scr.size.x / 2.0, scr.position.y + scr.size.y / 2.0, 1.25)
	h.face.piece(h, scr, mid, true, 0.95)
	h.face.piece(h, Rect2(0, 0, d.size.x, d.size.y), on.call(d.size.x / 2.0, d.size.y / 2.0, 2.72), false)
	# The lamp, and the knob that turns, by themselves.
	h.lamp = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.0021
	ball.height = 0.0042
	ball.radial_segments = 10
	ball.rings = 5
	h.lamp.mesh = ball
	h.lamp.position = {"TB-41": Vector3(0.004, s.y + 0.0012, -0.007), "TB-38": Vector3(-0.004, s.y + 0.0012, -0.012), "QT-5": Vector3(0.000, s.y + 0.0012, -0.008)}[model]
	h.add_child(h.lamp)
	h.knob = Node3D.new()
	h.knob.position = Vector3({"TB-41": 0.0165, "TB-38": -0.020, "QT-5": -0.0175}[model], s.y, 0.0)
	h.add_child(h.knob)
	var kk := {}
	_knob(kk, 0.0088 if model != "TB-38" else 0.0105, 0.016)
	put(h.knob, kk)
	h.top = s.y + 0.15
	h.show_data({})
	return h


## A ribbed knob with a white mark, on the origin.
static func _knob(kit: Dictionary, r: float, tall: float) -> void:
	Hardware.tube(kit, "rubber", [Vector3.ZERO, Vector3(0, tall * 0.9, 0), Vector3(0, tall, 0)], [r, r * 0.94, r * 0.8], 18)
	for i in 12:
		var a := TAU * i / 12
		Hardware.box(kit, "shell", Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * r, tall * 0.45, sin(a) * r)), Vector3(0.0007, tall * 0.40, 0.0011))
	Hardware.box(kit, "white", at(0, tall + 0.0001, -r * 0.45), Vector3(0.0006, 0.0002, r * 0.33))


## A whip aerial with a thick foot.
static func _aerial(kit: Dictionary, x: float, y: float, zz: float, tall: float, r := 0.0058) -> void:
	Hardware.tube(kit, "rubber", [Vector3(x, y - 0.002, zz), Vector3(x, y + 0.012, zz), Vector3(x, y + 0.016, zz), Vector3(x, y + tall * 0.55, zz), Vector3(x, y + tall - 0.004, zz), Vector3(x, y + tall, zz)], [r * 1.45, r * 1.4, r, r * 0.86, r * 0.68, r * 0.4], 14)
	Hardware.tube(kit, "rail", [Vector3(x, y - 0.001, zz), Vector3(x, y + 0.0025, zz)], [r * 1.6, r * 1.6], 16)


static func _grille(kit: Dictionary, on: Callable, x0: float, y0: float, w: float, h: float, step := 3.0, out := 0.75) -> void:
	var y := y0
	while y <= y0 + h:
		slab(kit, "hole", Transform3D(Basis.IDENTITY, on.call(x0 + w / 2.0, y, out)), Vector3(w / 2.0 * MM, 0.55 * MM, 0.35 * MM), 0.0005, 0.0001, 3)
		y += step


static func _tb41(kit: Dictionary, s: Vector3, body: String, on: Callable) -> void:
	slab(kit, body, at(0, s.y / 2.0, 0.001), Vector3(s.x / 2.0, s.y / 2.0, s.z / 2.0 - 0.001), 0.007, 0.004)
	# A head that stands a little proud, with a grey rail round it.
	slab(kit, "rail" if body == "shell" else "shell", at(0, s.y - 0.0385, 0.0), Vector3(s.x / 2.0 + 0.0008, 0.0385, s.z / 2.0 - 0.002), 0.008, 0.003)
	slab(kit, body, Transform3D(Basis.IDENTITY, on.call(30, 41, 0.3)), Vector3(0.0275, 0.0365, 0.0012), 0.006, 0.0008)
	_grille(kit, on, 12, 14, 36, 18, 3.0, 1.3)
	slab(kit, "glass", Transform3D(Basis.IDENTITY, on.call(30, 55.5, 0.9)), Vector3(0.0228, 0.0198, 0.0003), 0.002, 0.0001)
	# Round pad, two keys beside it, and twelve below.
	Hardware.tube(kit, "key", [on.call(30, 83.6, -0.4), on.call(30, 83.6, 1.6), on.call(30, 83.6, 2.0)], [0.0088, 0.0088, 0.0078], 24)
	Hardware.tube(kit, "rubber", [on.call(30, 83.6, 1.6), on.call(30, 83.6, 2.4)], [0.0034, 0.0032], 18)
	for x: float in [12.5, 47.5]:
		slab(kit, "key", Transform3D(Basis.IDENTITY, on.call(x, 83.6, 1.0)), Vector3(0.0055, 0.0032, 0.0011), 0.002, 0.0006)
	for i in 12:
		slab(kit, "key", Transform3D(Basis.IDENTITY, on.call(14.5 + (i % 3) * 15.5, 99.6 + (i / 3) * 8.1, 1.2)), Vector3(0.0066, 0.0031, 0.0013), 0.0024, 0.0007)
	# Top: aerial to the right as you look at it, two knobs, the orange button.
	_aerial(kit, -0.019, s.y, 0.002, 0.150)
	Hardware.tube(kit, "orange", [Vector3(-0.0045, s.y - 0.001, 0.006), Vector3(-0.0045, s.y + 0.006, 0.006), Vector3(-0.0045, s.y + 0.007, 0.006)], [0.0045, 0.0045, 0.0036], 16)
	# The talk key on the left as you look at it, with an orange one over it.
	slab(kit, "rubber", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(s.x / 2.0 + 0.0014, s.y * 0.56, -0.001)), Vector3(0.0085, 0.0215, 0.0022), 0.004, 0.0009)
	slab(kit, "orange", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(s.x / 2.0 + 0.0012, s.y * 0.76, -0.001)), Vector3(0.0065, 0.0052, 0.0018), 0.003, 0.0007)
	slab(kit, "key", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(s.x / 2.0 + 0.0010, s.y * 0.355, -0.001)), Vector3(0.0065, 0.0048, 0.0016), 0.003, 0.0007)
	_socket(kit, s)


static func _tb38(kit: Dictionary, s: Vector3, body: String, on: Callable) -> void:
	slab(kit, body, at(0, s.y / 2.0, 0.001), Vector3(s.x / 2.0, s.y / 2.0, s.z / 2.0 - 0.001), 0.011, 0.006)
	# Thick black guards at the corners and round the face: made to be dropped.
	for x: float in [-1.0, 1.0]:
		slab(kit, "rubber", at(x * (s.x / 2.0 - 0.0045), s.y / 2.0, 0.0), Vector3(0.0058, s.y / 2.0 + 0.001, s.z / 2.0 - 0.004), 0.005, 0.003)
	slab(kit, "shell", Transform3D(Basis.IDENTITY, on.call(35, 37, 0.3)), Vector3(0.0270, 0.0250, 0.0013), 0.005, 0.0008)
	slab(kit, "glass", Transform3D(Basis.IDENTITY, on.call(35, 39.5, 0.9)), Vector3(0.0245, 0.0190, 0.0004), 0.002, 0.0001)
	for i in 3:
		slab(kit, "key", Transform3D(Basis.IDENTITY, on.call(19 + i * 16, 66.0, 1.0)), Vector3(0.0062, 0.0030, 0.0014), 0.002, 0.0007)
	Hardware.tube(kit, "key", [on.call(35, 80, -0.4), on.call(35, 80, 1.7), on.call(35, 80, 2.1)], [0.0080, 0.0080, 0.0070], 24)
	Hardware.tube(kit, "orange" if body != "orange" else "shell", [on.call(35, 80, 1.7), on.call(35, 80, 2.5)], [0.0030, 0.0028], 18)
	# A wide round speaker below.
	for i in 7:
		var y := 96.0 + i * 5.0
		var w := 2.0 * sqrt(maxf(0.0, 19.5 * 19.5 - (y - 111.0) * (y - 111.0)))
		if w > 4.0:
			slab(kit, "hole", Transform3D(Basis.IDENTITY, on.call(35, y, 0.6)), Vector3(w / 2.0 * MM, 1.0 * MM, 0.4 * MM), 0.0009, 0.0001, 3)
	_aerial(kit, 0.022, s.y, 0.003, 0.155, 0.0068)
	Hardware.tube(kit, "rubber", [Vector3(0.002, s.y - 0.001, 0.004), Vector3(0.002, s.y + 0.009, 0.004)], [0.0062, 0.0058], 16)
	Hardware.tube(kit, "orange", [Vector3(0.002, s.y + 0.008, 0.004), Vector3(0.002, s.y + 0.0125, 0.004), Vector3(0.002, s.y + 0.0135, 0.004)], [0.0050, 0.0050, 0.0040], 16)
	slab(kit, "rubber", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(s.x / 2.0 + 0.0024, s.y * 0.60, -0.002)), Vector3(0.0105, 0.0235, 0.0028), 0.005, 0.0012)
	for i in 4:
		Hardware.box(kit, "shell", at(s.x / 2.0 + 0.0053, s.y * 0.60 - 0.012 + i * 0.008, -0.002), Vector3(0.0004, 0.0009, 0.0075))
	_socket(kit, s)


static func _qt5(kit: Dictionary, s: Vector3, body: String, on: Callable) -> void:
	slab(kit, body, at(0, s.y / 2.0, 0.001), Vector3(s.x / 2.0 - 0.0015, s.y / 2.0, s.z / 2.0 - 0.001), 0.006, 0.004)
	slab(kit, body, at(0, s.y - 0.025, -0.001), Vector3(s.x / 2.0, 0.025, s.z / 2.0 - 0.001), 0.007, 0.003)
	slab(kit, "glass", Transform3D(Basis.IDENTITY, on.call(32.5, 27.5, 1.0)), Vector3(0.0225, 0.0125, 0.0003), 0.002, 0.0001)
	_grille(kit, on, 16, 43, 33, 24, 4.0)
	slab(kit, "orange", Transform3D(Basis.IDENTITY, on.call(56.5, 55, 0.8)), Vector3(0.0032, 0.0060, 0.0011), 0.002, 0.0006)
	for i in 16:
		slab(kit, "key", Transform3D(Basis.IDENTITY, on.call(14.6 + (i % 4) * 12.0, 76.0 + (i / 4) * 8.6, 1.2)), Vector3(0.0048, 0.0032, 0.0014), 0.0016, 0.0007)
	_aerial(kit, 0.0195, s.y, 0.002, 0.148, 0.0052)
	slab(kit, "rubber", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(s.x / 2.0 + 0.0010, s.y * 0.58, -0.001)), Vector3(0.0075, 0.0170, 0.0022), 0.004, 0.0009)
	for y: float in [0.38, 0.32]:
		slab(kit, "key", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(s.x / 2.0 + 0.0004, s.y * y, -0.001)), Vector3(0.0055, 0.0026, 0.0016), 0.002, 0.0006)
	_socket(kit, s)


## Where a speaker microphone plugs in, on the right side.
static func _socket(kit: Dictionary, s: Vector3) -> void:
	slab(kit, "rubber", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-s.x / 2.0 - 0.0012, s.y * 0.66, 0.0)), Vector3(0.0075, 0.0150, 0.0018), 0.003, 0.0007)
	Hardware.tube(kit, "rail", [Vector3(-s.x / 2.0 - 0.002, s.y * 0.66, 0.0), Vector3(-s.x / 2.0 - 0.0042, s.y * 0.66, 0.0)], [0.0032, 0.0032], 12)


## A speaker microphone on its curly cord, clipped where `clip` is, plugged in at `plug`.
static func speaker_mic(clip: Vector3, plug: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "SpeakerMic"
	var kit := {}
	slab(kit, "shell", at(clip.x, clip.y, clip.z), Vector3(0.027, 0.036, 0.012), 0.008, 0.003)
	for i in 5:
		slab(kit, "hole", at(clip.x, clip.y + 0.004 + i * 0.0048, clip.z - 0.0119), Vector3(0.017, 0.0011, 0.0004), 0.001, 0.0001, 3)
	slab(kit, "rubber", Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(clip.x + 0.0278, clip.y + 0.006, clip.z)), Vector3(0.007, 0.017, 0.002), 0.003, 0.0008)
	slab(kit, "orange", at(clip.x - 0.014, clip.y + 0.0375, clip.z), Vector3(0.006, 0.0025, 0.005), 0.002, 0.0006)
	# The cord hangs in a curve and curls round itself.
	var from := clip + Vector3(0, -0.036, 0)
	var pts: Array = []
	var rs: Array = []
	var turns := 26
	for i in turns * 8 + 1:
		var f := float(i) / (turns * 8)
		var mid := from.lerp(plug, f) + Vector3(0, -sin(f * PI) * 0.07, -sin(f * PI) * 0.02)
		var a := f * turns * TAU
		var r := 0.0048 * smoothstep(0.0, 0.10, f) * smoothstep(1.0, 0.90, f)
		pts.append(mid + Vector3(cos(a) * r, 0.0, sin(a) * r))
		rs.append(0.0016)
	Hardware.tube(kit, "rubber", pts, rs, 6)
	put(n, kit)
	return n


# ---------------------------------------------------------------- carried

## The radio as the player sees it held up in the left hand: put it under the camera. `talk` brings it nearer.
static func in_view(set_: Node3D, talk := false) -> void:
	set_.position = Vector3(-0.115, -0.205, -0.34) if not talk else Vector3(-0.055, -0.150, -0.235)
	# The camera looks along -Z and the radio's face is on its own -Z, so it turns right round.
	set_.rotation = Vector3(deg_to_rad(-6.0), PI + deg_to_rad(-9.0 if not talk else -4.0), deg_to_rad(5.0 if not talk else 13.0))


## On somebody's belt, in front of the right hip where the arm does not hide it. The clip goes over the belt.
static func on_belt(who: Human, set_: Node3D) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.bone_idx = Human.HIPS
	who.skel.add_child(b)
	var k := who.look
	var fat := maxf(k.heavy, 0.0)
	var loose: float = {Look.JACKET: 0.013, Look.ZIP: 0.014, Look.VEST: 0.016, Look.UNIFORM: 0.007}.get(k.cut, 0.004) + 0.013
	var wide := (0.170 if k.woman else 0.160) + 0.030 * fat + loose
	var deep := 0.114 + 0.030 * fat + loose
	var s: Vector3 = MODELS[set_.model].size * MM if set_ is Handset else Vector3(0.06, 0.13, 0.035)
	# Round the body from the side toward the front.
	var a := deg_to_rad(38.0)
	var out := Vector3(cos(a) / wide, 0, -sin(a) / deep).normalized()
	set_.basis = Basis.looking_at(out, Vector3.UP)
	set_.position = Vector3(cos(a) * wide, -s.y * 0.42, 0.008 - sin(a) * deep) + out * (s.z * 0.5 + 0.012)
	b.add_child(set_)
	return b


## In somebody's right hand, held up to talk into. Call it each frame while they talk.
static func in_hand(who: Human, set_: Node3D) -> void:
	var g := who.global_basis
	set_.global_transform = Transform3D(g * Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.25), who.hand() + g * Vector3(-0.01, -0.045, -0.02))


# ---------------------------------------------------------------- in a truck

## The head of a mobile radio on its bracket, with its microphone on a hook: its middle at the origin, facing
## +Z when `back` is false... the driver looks along -Z, so the face is turned to +Z.
static func mobile() -> Node3D:
	var n := Node3D.new()
	n.name = "MobileRadio"
	var head := Node3D.new()
	head.rotation.y = PI
	n.add_child(head)
	var f := RadioFace.on(head, "mobile", Vector2(178, 60), 5.0, true)
	n.set_meta("face", f)
	var kit := {}
	slab(kit, "shell", at(0, 0, 0.0), Vector3(0.089, 0.030, 0.0225), 0.006, 0.004)
	slab(kit, "glass", at(0.016, 0.0085, -0.0226), Vector3(0.041, 0.0150, 0.0004), 0.002, 0.0002)
	var on := func(x: float, y: float, out := 0.0) -> Vector3: return Vector3(0.089 - x * MM, 0.030 - y * MM, -0.0225 - out * MM)
	for i in 5:
		slab(kit, "key", Transform3D(Basis.IDENTITY, on.call(41.5 + i * 15.8, 42.5, 0.8)), Vector3(0.0062, 0.0030, 0.0014), 0.002, 0.0006)
	for i in 8:
		slab(kit, "key", Transform3D(Basis.IDENTITY, on.call(39.5 + i * 9.6, 51.5, 0.8)), Vector3(0.0040, 0.0028, 0.0014), 0.0015, 0.0006)
	slab(kit, "orange", Transform3D(Basis.IDENTITY, on.call(17, 13.5, 0.8)), Vector3(0.0065, 0.0040, 0.0016), 0.002, 0.0006)
	for c: Array in [[17.0, 37.0, 11.0], [160.0, 37.0, 11.0]]:
		Hardware.tube(kit, "rubber", [on.call(c[0], c[1], -0.5), on.call(c[0], c[1], 11.0), on.call(c[0], c[1], 13.0)], [c[2] * MM, c[2] * 0.92 * MM, c[2] * 0.75 * MM], 24)
		Hardware.box(kit, "white", Transform3D(Basis.IDENTITY, on.call(c[0], c[1] - 5.5, 13.0)), Vector3(0.0006, 0.0028, 0.0003))
	for i in 7:
		slab(kit, "hole", Transform3D(Basis.IDENTITY, on.call(145.0 - 21.0, 14.0 + i * 3.2, 0.2)), Vector3(0.0070, 0.0007, 0.0003), 0.0006, 0.0001, 3)
	# The bracket it hangs in.
	for x: float in [-0.093, 0.093]:
		Hardware.box(kit, "rack", at(x, -0.012, 0.004), Vector3(0.0015, 0.026, 0.014))
		Hardware.tube(kit, "rubber", [Vector3(x * 1.01, 0, 0.004), Vector3(x * 1.10, 0, 0.004)], [0.0085, 0.0080], 14)
	Hardware.box(kit, "rack", at(0, -0.038, 0.004), Vector3(0.0945, 0.0015, 0.014))
	put(head, kit)
	f.piece(head, Rect2(34, 8, 78, 27), on.call(73, 21.5, 0.55), true, 0.95)
	f.piece(head, Rect2(0, 0, 178, 60), on.call(89, 30, 2.4), false)
	var mic := {}
	var m := Vector3(0.150, -0.020, 0.020)
	slab(mic, "shell", Transform3D(Basis(Vector3.UP, PI), m), Vector3(0.027, 0.041, 0.015), 0.011, 0.004)
	for i in 5:
		slab(mic, "hole", at(m.x, m.y + 0.004 + i * 0.0055, m.z + 0.0148), Vector3(0.015, 0.0012, 0.0005), 0.001, 0.0001, 3)
	slab(mic, "rubber", Transform3D(Basis(Vector3.UP, PI / 2.0), m + Vector3(-0.0275, 0.008, 0)), Vector3(0.008, 0.018, 0.002), 0.003, 0.0008)
	var pts: Array = []
	var rs: Array = []
	for i in 161:
		var t := i / 160.0
		var a := t * 20.0 * TAU
		var r := 0.0058 * smoothstep(0.0, 0.1, t) * smoothstep(1.0, 0.9, t)
		pts.append((m + Vector3(0, -0.041, 0)).lerp(Vector3(0.075, -0.030, 0.010), t) + Vector3(cos(a) * r, -sin(t * PI) * 0.085, sin(a) * r))
		rs.append(0.0018)
	Hardware.tube(mic, "rubber", pts, rs, 6)
	put(n, mic)
	f.show_data({})
	return n


## The black whip that goes on the roof for it, on the origin.
static func whip() -> Node3D:
	var n := Node3D.new()
	var kit := {}
	Hardware.tube(kit, "rubber", [Vector3.ZERO, Vector3(0, 0.012, 0), Vector3(0, 0.02, 0)], [0.020, 0.018, 0.010], 20)
	Hardware.tube(kit, "rubber", [Vector3(0, 0.02, 0), Vector3(0, 0.085, 0), Vector3(0, 0.09, 0)], [0.0052, 0.0040, 0.0025], 12)
	put(n, kit)
	return n


# ---------------------------------------------------------------- a dispatcher's desk

## A desk with two screens, a microphone on a stalk, speakers, a keyboard, a foot switch and a headset.
## The top is at 0.74 m; the dispatcher sits at +Z and looks along -Z. Its faces are in the metas `console` and `voter`.
static func desk() -> Node3D:
	var n := Node3D.new()
	n.name = "Console"
	var kit := {}
	slab(kit, "desk", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.725, 0)), Vector3(0.95, 0.42, 0.015), 0.04, 0.004)
	for x: float in [-0.86, 0.86]:
		Hardware.box(kit, "putty", at(x, 0.355, -0.05), Vector3(0.03, 0.355, 0.30))
		Hardware.box(kit, "putty", at(x, 0.015, -0.02), Vector3(0.035, 0.015, 0.37))
	Hardware.box(kit, "putty", at(0, 0.44, -0.33), Vector3(0.84, 0.27, 0.012))
	# A raised shelf at the back with the speakers on it.
	Hardware.box(kit, "desk", at(0, 0.80, -0.33), Vector3(0.94, 0.012, 0.085))
	for x: float in [-0.93, 0.0, 0.93]:
		Hardware.box(kit, "putty", at(x, 0.765, -0.33), Vector3(0.010, 0.026, 0.08))
	for q: Array in [["console", -0.325, 0.16, Vector2(420, 236)], ["voter", 0.325, -0.16, Vector2(420, 236)]]:
		var s := Node3D.new()
		s.position = Vector3(q[1], 1.055, -0.24)
		s.rotation = Vector3(0, PI + float(q[2]), 0)
		n.add_child(s)
		var k2 := {}
		slab(k2, "shell", at(0, 0, 0.012), Vector3(0.302, 0.176, 0.011), 0.006, 0.003)
		slab(k2, "shell", at(0, 0, 0.032), Vector3(0.16, 0.10, 0.012), 0.02, 0.006)
		Hardware.box(k2, "shell", at(0, -0.15, 0.05), Vector3(0.028, 0.115, 0.008))
		slab(k2, "shell", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, -0.237, 0.05)), Vector3(0.11, 0.075, 0.005), 0.02, 0.002)
		put(s, k2)
		var f := RadioFace.on(s, q[0], q[3], 3.6)
		var p := f.piece(s, Rect2(Vector2.ZERO, q[3]), Vector3(0, 0.003, 0.0005), true, 0.9)
		(p.mesh as QuadMesh).size = Vector2(0.590, 0.3315)
		n.set_meta(q[0], f)
	for x: float in [-0.78, 0.78]:
		slab(kit, "shell", at(x, 0.905, -0.33), Vector3(0.062, 0.092, 0.055), 0.008, 0.004)
		var z := -0.274
		Hardware.tube(kit, "rubber", [Vector3(x, 0.885, z - 0.002), Vector3(x, 0.885, z + 0.002)], [0.046, 0.046], 28)
		Hardware.tube(kit, "hole", [Vector3(x, 0.885, z + 0.001), Vector3(x, 0.885, z + 0.003)], [0.038, 0.036], 28)
		Hardware.tube(kit, "key", [Vector3(x, 0.885, z + 0.002), Vector3(x, 0.885, z + 0.006)], [0.014, 0.008], 20)
		Hardware.tube(kit, "key", [Vector3(x, 0.965, z - 0.001), Vector3(x, 0.965, z + 0.009)], [0.009, 0.008], 16)
	# The microphone.
	var m := Vector3(-0.02, 0.74, 0.05)
	slab(kit, "shell", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), m + Vector3(0, 0.017, 0)), Vector3(0.052, 0.075, 0.017), 0.012, 0.005)
	slab(kit, "key", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), m + Vector3(0, 0.036, 0.038)), Vector3(0.040, 0.022, 0.003), 0.005, 0.001)
	slab(kit, "orange", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), m + Vector3(0.030, 0.036, -0.004)), Vector3(0.009, 0.007, 0.0025), 0.003, 0.001)
	var pts: Array = []
	var rs: Array = []
	for i in 25:
		var t := i / 24.0
		pts.append(m + Vector3(0, 0.03 + 0.29 * sin(t * 1.35), -0.045 + 0.13 * t * t))
		rs.append(0.0048 + 0.0006 * (i % 2))
	Hardware.tube(kit, "rail", pts, rs, 12)
	var tip: Vector3 = pts[-1]
	Hardware.tube(kit, "rubber", [tip, tip + Vector3(0, 0.008, 0.012), tip + Vector3(0, 0.022, 0.036), tip + Vector3(0, 0.027, 0.045)], [0.009, 0.015, 0.014, 0.006], 16)
	# Keyboard and mouse.
	slab(kit, "shell", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(-0.30, 0.748, 0.24)), Vector3(0.215, 0.066, 0.008), 0.008, 0.003)
	for r in 5:
		for c in 14:
			if r == 4 and c in [4, 5, 6, 7, 8]:
				continue
			Hardware.box(kit, "key", at(-0.30 - 0.192 + c * 0.0295, 0.758, 0.192 + r * 0.0235), Vector3(0.0128, 0.003, 0.0098))
	Hardware.box(kit, "key", at(-0.30 - 0.192 + 6 * 0.0295, 0.758, 0.192 + 4 * 0.0235), Vector3(0.072, 0.003, 0.0098))
	slab(kit, "shell", Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.04, 0.753, 0.26)), Vector3(0.031, 0.054, 0.013), 0.028, 0.008)
	# A box to plug the headset into, and the headset on its hook.
	slab(kit, "putty", at(0.70, 0.695, 0.33), Vector3(0.05, 0.018, 0.045), 0.004, 0.002)
	for x: float in [0.68, 0.72]:
		Hardware.tube(kit, "hole", [Vector3(x, 0.695, 0.374), Vector3(x, 0.695, 0.377)], [0.006, 0.006], 12)
	var band: Array = []
	var br: Array = []
	for i in 21:
		var a := PI * i / 20.0
		band.append(Vector3(0.56 + cos(a) * 0.078, 0.765 + 0.0, 0.10 + sin(a) * -0.095))
		br.append(0.006)
	Hardware.tube(kit, "shell", band, br, 10)
	for s: float in [-1.0, 1.0]:
		Hardware.tube(kit, "rubber", [Vector3(0.56 + s * 0.058, 0.775, 0.105), Vector3(0.56 + s * 0.088, 0.775, 0.105)], [0.033, 0.030], 22)
	Hardware.tube(kit, "shell", [Vector3(0.64, 0.765, 0.115), Vector3(0.625, 0.757, 0.18), Vector3(0.585, 0.757, 0.215)], [0.0032, 0.0028, 0.0055], 8)
	# The foot switch.
	slab(kit, "rack", Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.12), Vector3(0.0, 0.028, -0.02)), Vector3(0.065, 0.095, 0.014), 0.01, 0.004)
	put(n, kit)
	return n


## What a console's two screens show, from the state of the system. Call it a few times a second.
static func show_desk(d: Node3D, net: RadioNet, time := "10:42:07") -> void:
	var tiles := []
	for g: int in [1001, 1011, 1012, 2001, 2011, 3001, 4001, 9001]:
		var t := {"name": RadioNet.group_name(g), "state": "", "who": ""}
		for c in net.calls:
			if c.group == g and c.talking:
				t.state = "urgent" if c.urgent else "talk"
				t.who = c.alias
		if t.state == "" and net.queue.any(func(q: Dictionary) -> bool: return q.group == g):
			t.state = "wait"
		tiles.append(t)
	var last := []
	for i in range(net.log_.size() - 1, maxi(-1, net.log_.size() - 14), -1):
		var l: Dictionary = net.log_[i]
		last.append(["%d:%02d" % [int(l.at) / 60, int(l.at) % 60], l.alias, RadioNet.group_name(l.group)])
	var where := []
	for s in net.sites:
		var a := s.alarms()
		where.append({"name": s.title, "mode": net.mode_of(s), "alarm": "No alarms" if a.is_empty() else RadioSite.POINTS[a[0]][0].capitalize() + ("" if a.size() == 1 else " +%d" % (a.size() - 1))})
	d.get_meta("console").show_data({"tiles": tiles, "calls": last, "sites": where, "clock": time, "mode": {"wide": "WIDE AREA", "site": "SITE TRUNKING", "failsoft": "FAILSOFT"}[net.mode]})
	var rows := []
	var ids := net.sites.map(func(s: RadioSite) -> String: return s.id)
	for i in range(net.log_.size() - 1, -1, -1):
		var l: Dictionary = net.log_[i]
		if rows.any(func(r: Dictionary) -> bool: return r.who == l.alias) or not net.radios.has(l.radio):
			continue
		var v := net.voter(l.radio)
		rows.append({"who": l.alias, "group": RadioNet.group_name(l.group), "levels": ids.map(func(k: String) -> float: return v.table.get(k, -200.0)), "pick": ids.find(v.picked)})
		if rows.size() == 9:
			break
	d.get_meta("voter").show_data({"rows": rows, "names": net.sites.map(func(s: RadioSite) -> String: return s.title)})


## What a handheld or a mobile shows for one radio on the system.
static func show_radio(set_: Node3D, net: RadioNet, number: int, time := "10:42", battery := 0.8) -> void:
	var r: Dictionary = net.radios[number]
	var s := net.shows(number)
	var d := {"group": "", "zone": String(r.use).to_upper(), "place": 1, "s": s.s, "battery": battery, "text": s.text, "clock": time, "id": r.plug.id, "off": s.mode == "dead", "scan": true}
	for i in r.plug.groups.size():
		if int(r.plug.groups[i].id) == int(r.group):
			d.place = i + 1
			d.group = r.plug.groups[i].name
	if not r.plug.plain.is_empty():
		d.mhz = "%.4f" % r.plug.plain[0].receive
		d.code = ("CT " if not String(r.plug.plain[0].code).begins_with("D") else "") + r.plug.plain[0].code
	d.tx = net.calls.any(func(c: Dictionary) -> bool: return c.talking and c.radio == number)
	for c in net.calls:
		if c.talking and not d.tx:
			var h := net.hears(number, c)
			if not h.is_empty() and h.sound != "none":
				d.rx = true
				d.who = c.alias
				d.group = c.name
	if set_ is Handset:
		set_.show_data(d)
	else:
		set_.get_meta("face").show_data(d)


# ---------------------------------------------------------------- instruments

## A service monitor: an orange-cornered box with a screen, a socket and a handle. Its face is in the meta "face".
static func monitor_set() -> Node3D:
	var n := Node3D.new()
	n.name = "ServiceMonitor"
	var kit := {}
	slab(kit, "putty", at(0, 0.095, 0), Vector3(0.166, 0.086, 0.146), 0.010, 0.004)
	for x: float in [-1.0, 1.0]:
		for y: float in [0.012, 0.178]:
			for z: float in [-1.0, 1.0]:
				slab(kit, "orange", at(x * 0.153, y, z * 0.133), Vector3(0.020, 0.020, 0.020), 0.008, 0.006)
	slab(kit, "shell", at(0, 0.095, -0.1455), Vector3(0.150, 0.074, 0.003), 0.006, 0.001)
	var f := RadioFace.on(n, "monitor", Vector2(190, 122), 4.0)
	n.set_meta("face", f)
	var p := f.piece(n, Rect2(0, 0, 190, 122), Vector3(0.036, 0.098, -0.1490), true, 0.95)
	(p.mesh as QuadMesh).size = Vector2(0.196, 0.126)
	for i in 8:
		slab(kit, "key", at(-0.088 - (i % 2) * 0.026, 0.150 - (i / 2) * 0.018, -0.150), Vector3(0.010, 0.006, 0.003), 0.002, 0.001)
	Hardware.tube(kit, "rubber", [Vector3(-0.101, 0.066, -0.148), Vector3(-0.101, 0.066, -0.166)], [0.017, 0.015], 20)
	for x: float in [-0.084, -0.120]:
		Hardware.tube(kit, "silver", [Vector3(x, 0.034, -0.147), Vector3(x, 0.034, -0.163)], [0.0085, 0.0080], 14)
		Hardware.tube(kit, "brass", [Vector3(x, 0.034, -0.163), Vector3(x, 0.034, -0.164)], [0.003, 0.003], 8)
	Hardware.tube(kit, "rubber", bend([Vector3(-0.12, 0.18, 0), Vector3(-0.115, 0.215, 0), Vector3(-0.08, 0.222, 0), Vector3(0.08, 0.222, 0), Vector3(0.115, 0.215, 0), Vector3(0.12, 0.18, 0)]), even(0.008, 31), 10)
	put(n, kit)
	return n


## The cable analyser, held in both hands: a screen with keys down one side. Its face is in the meta "face".
static func analyser(kind := "distance") -> Node3D:
	var n := Node3D.new()
	n.name = "Analyser"
	var kit := {}
	slab(kit, "orange", at(0, 0.10, 0), Vector3(0.135, 0.100, 0.034), 0.018, 0.010)
	slab(kit, "shell", at(0, 0.10, -0.003), Vector3(0.122, 0.087, 0.0345), 0.012, 0.006)
	var f := RadioFace.on(n, kind, Vector2(190, 122), 4.0)
	n.set_meta("face", f)
	var p := f.piece(n, Rect2(0, 0, 190, 122), Vector3(0.022, 0.112, -0.0382), true, 0.95)
	(p.mesh as QuadMesh).size = Vector2(0.178, 0.1143)
	for i in 6:
		slab(kit, "key", at(-0.096, 0.160 - i * 0.0175, -0.039), Vector3(0.012, 0.0058, 0.003), 0.002, 0.001)
	for i in 9:
		slab(kit, "key", at(0.095 - i * 0.021, 0.034, -0.039), Vector3(0.0080, 0.0070, 0.003), 0.002, 0.001)
	Hardware.tube(kit, "silver", [Vector3(0.06, 0.198, 0), Vector3(0.06, 0.216, 0)], [0.0085, 0.008], 14)
	Hardware.tube(kit, "cable", bend([Vector3(0.06, 0.214, 0), Vector3(0.06, 0.26, 0), Vector3(0.12, 0.29, 0.02), Vector3(0.20, 0.22, 0.05), Vector3(0.21, 0.08, 0.08)]), even(0.0052, 25), 10)
	put(n, kit)
	return n
