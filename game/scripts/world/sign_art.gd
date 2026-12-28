class_name SignArt
extends RefCounted
## Road signs: flat aluminium plates with their legends, sized in inches as the manual gives them.

const INCH := 0.0254
const BEFORE := 0.024          # from the middle of a post to the plate on the front of it, which is placed to the centimeter
const GREEN := Color(0.0, 0.29, 0.16)
const BARE := Color(0.60, 0.62, 0.63)       # the aluminium of the back
static var _mats := {}
static var _plates := {}
static var _sheet: ShaderMaterial


static func paint(c: Color) -> StandardMaterial3D:
	if not _mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.42
		# Sheeting throws headlights and street light back.
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.06
		_mats[c] = m
	return _mats[c]


## A plate w x h metres in the XY plane, facing +Z, with a border. It is one mesh: the border, the face inside it, and
## the bare aluminium of the edges and the back, unless both sides are lettered.
static func plate(root: Node3D, w: float, h: float, face: Color, border := Color.TRANSPARENT, z := 0.0, both := false) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _plate(w, h, face, border, both)
	mi.position.z = z
	mi.material_override = _sheeting()
	mi.visibility_range_end = 260.0
	root.add_child(mi)


static func _sheeting() -> ShaderMaterial:
	if _sheet == null:
		_sheet = ShaderMaterial.new()
		_sheet.shader = load("res://shaders/sign.gdshader")
	return _sheet


static func _plate(w: float, h: float, face: Color, border: Color, both: bool) -> ArrayMesh:
	var key := [w, h, face, border, both]
	if _plates.has(key):
		return _plates[key]
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rect := func(c: Color, n: Vector3, a: Vector3, b: Vector3, d: Vector3, e: Vector3) -> void:
		t.set_color(c)
		t.set_normal(n)
		for p: Vector3 in [a, b, d, a, d, e]:
			t.add_vertex(p)
	var x := w / 2.0
	var y := h / 2.0
	var k := 0.002
	for s: float in [1.0, -1.0]:
		var bare := s < 0.0 and not both
		var n := Vector3(0, 0, s)
		if bare or border.a <= 0.0:
			rect.call(BARE if bare else face, n, Vector3(-x * s, y, k * s), Vector3(x * s, y, k * s), Vector3(x * s, -y, k * s), Vector3(-x * s, -y, k * s))
			continue
		var u := x - 0.011
		var v := y - 0.011
		rect.call(face, n, Vector3(-u * s, v, k * s), Vector3(u * s, v, k * s), Vector3(u * s, -v, k * s), Vector3(-u * s, -v, k * s))
		for q: Array in [[-x, x, v, y], [-x, x, -y, -v], [-x, -u, -v, v], [u, x, -v, v]]:
			rect.call(border, n, Vector3((q[0] if s > 0.0 else q[1]), q[3], k * s), Vector3((q[1] if s > 0.0 else q[0]), q[3], k * s), Vector3((q[1] if s > 0.0 else q[0]), q[2], k * s), Vector3((q[0] if s > 0.0 else q[1]), q[2], k * s))
	for s: float in [1.0, -1.0]:
		rect.call(BARE, Vector3(s, 0, 0), Vector3(x * s, y, k * s), Vector3(x * s, y, -k * s), Vector3(x * s, -y, -k * s), Vector3(x * s, -y, k * s))
		rect.call(BARE, Vector3(0, s, 0), Vector3(-x * s, y * s, -k), Vector3(x * s, y * s, -k), Vector3(x * s, y * s, k), Vector3(-x * s, y * s, k))
	_plates[key] = t.commit()
	return _plates[key]


static func text(root: Node3D, t: String, height: float, color: Color, at: Vector3, max_w := 0.0, back := false) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = UI.road_font()
	l.font_size = 72
	l.pixel_size = height / 51.0
	if max_w > 0.0:
		var w := UI.road_font().get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x * l.pixel_size
		if w > max_w:
			l.scale.x = max_w / w
	l.modulate = color
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.position = at
	if back:
		l.rotation.y = PI
	l.visibility_range_end = 140.0
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	root.add_child(l)
	return l


static func blade(root: Node3D, name: String, height := 0.2, letter := 0.105) -> float:
	var w := clampf(UI.road_font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x * letter / 51.0 + height * 0.8, 0.55, 2.6)
	plate(root, w, height, GREEN, Color(0.86, 0.88, 0.86), 0.0, true)
	text(root, name, letter, Color(0.95, 0.96, 0.95), Vector3(0, 0, 0.004), w - 0.1)
	text(root, name, letter, Color(0.95, 0.96, 0.95), Vector3(0, 0, -0.004), w - 0.1, true)
	return w


static var _boxes := {}

## A street name in a box with a lamp in it, six feet long or as long as the name needs, that hangs under a mast arm.
static func lit_blade(root: Node3D, name: String) -> float:
	var w := clampf(UI.road_font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x * 0.26 / 51.0 + 0.30, 1.83, 2.75)
	w = ceilf(w * 5.0) / 5.0
	if not _boxes.has(w):
		var kit := {}
		Hardware.box(kit, "lit_green", Transform3D.IDENTITY, Vector3(w / 2.0 - 0.02, 0.26, 0.060))
		for y: float in [-0.27, 0.27]:
			Hardware.box(kit, "bare", Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Vector3(w / 2.0, 0.012, 0.068))
		for x: float in [-1.0, 1.0]:
			Hardware.box(kit, "bare", Transform3D(Basis.IDENTITY, Vector3(x * (w / 2.0 - 0.012), 0, 0)), Vector3(0.012, 0.27, 0.068))
			Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(x * w * 0.32, 0.33, 0)), Vector3(0.02, 0.06, 0.02))
		_boxes[w] = Hardware.commit(kit)
	var mi := MeshInstance3D.new()
	mi.mesh = _boxes[w]
	mi.visibility_range_end = 260.0
	root.add_child(mi)
	for back: bool in [false, true]:
		var l := text(root, name, 0.26, Color(0.95, 0.96, 0.95), Vector3(0, 0, -0.062 if back else 0.062), w - 0.16, back)
		l.shaded = false
	return w


static func speed(root: Node3D, mph: String) -> void:
	plate(root, 0.61, 0.76, Color(0.93, 0.93, 0.91), Color(0.03, 0.03, 0.03))
	text(root, "SPEED", 0.095, Color(0.03, 0.03, 0.03), Vector3(0, 0.27, 0.005))
	text(root, "LIMIT", 0.095, Color(0.03, 0.03, 0.03), Vector3(0, 0.14, 0.005))
	text(root, mph, 0.27, Color(0.03, 0.03, 0.03), Vector3(0, -0.12, 0.005))


## Under the STOP sign where every street stops.
static func all_way(root: Node3D) -> void:
	plate(root, 0.457, 0.152, Color(0.62, 0.03, 0.06), Color(0.93, 0.93, 0.91))
	text(root, "ALL WAY", 0.075, Color(0.94, 0.94, 0.93), Vector3(0, 0, 0.005), 0.40)


# ---------------------------------------------------------------- bicycles

const INK := Color(0.03, 0.03, 0.03)
const WHITE := Color(0.93, 0.93, 0.91)
static var _cycle: ArrayMesh


## A bicycle seen from the side, front wheel to the left: 1 wide, 0.6 high, standing on y = 0.
static func cycle() -> ArrayMesh:
	if _cycle:
		return _cycle
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quad := func(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
		for v: Vector2 in ([a, b, c, a, c, d] if (b - a).cross(c - a) < 0.0 else [a, c, b, a, d, c]):
			st.set_normal(Vector3(0, 0, 1))
			st.add_vertex(Vector3(v.x, v.y, 0))
	var bar := func(a: Vector2, b: Vector2, w: float) -> void:
		var n := (b - a).orthogonal().normalized() * w / 2.0
		quad.call(a + n, a - n, b - n, b + n)
	for x: float in [-0.29, 0.29]:
		for i in 20:
			var p := Vector2.from_angle(TAU * i / 20.0)
			var q := Vector2.from_angle(TAU * (i + 1) / 20.0)
			var m := Vector2(x, 0.21)
			quad.call(m + p * 0.21, m + p * 0.165, m + q * 0.165, m + q * 0.21)
	for l: Array in [[0.29, 0.21, 0.02, 0.21], [0.02, 0.21, 0.13, 0.48], [0.29, 0.21, 0.13, 0.48], [0.13, 0.46, -0.2, 0.46], [0.02, 0.21, -0.19, 0.46], [-0.29, 0.21, -0.17, 0.57], [0.05, 0.54, 0.22, 0.54], [0.13, 0.46, 0.14, 0.55], [-0.15, 0.57, -0.3, 0.57], [-0.3, 0.58, -0.33, 0.5]]:
		bar.call(Vector2(l[0], l[1]), Vector2(l[2], l[3]), 0.05)
	_cycle = st.commit()
	return _cycle


static func bicycle(root: Node3D, w: float, color: Color, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = cycle()
	mi.scale = Vector3(w, w, 1)
	mi.position = at
	mi.material_override = paint(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	root.add_child(mi)


static func _bar(root: Node3D, at: Vector3, size: Vector2, color := INK, turn := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(size.x, size.y, 0.001)
	mi.mesh = b
	mi.position = at
	mi.rotation.z = turn
	mi.material_override = paint(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	root.add_child(mi)


static func _arrow(root: Node3D, at: Vector3, length: float, turn := 0.0) -> void:
	var a := Node3D.new()
	a.position = at
	a.rotation.z = turn
	root.add_child(a)
	_bar(a, Vector3(0, -length * 0.1, 0), Vector2(length * 0.15, length * 0.8))
	for s: float in [-1.0, 1.0]:
		_bar(a, Vector3(s * length * 0.15, length * 0.3, 0), Vector2(length * 0.14, length * 0.46), INK, s * 0.72)


## The signs of a street with a median, by their numbers in the manual: `t` which one, `w` and `h` its size in metres, `d`
## which way a one-way arrow points, 1 to the right.
static func divided(root: Node3D, l: Dictionary) -> void:
	var w: float = l.w
	var h: float = l.h
	var z := 0.005
	match l.t:
		"R3-2", "R3-27":
			plate(root, w, h, WHITE, INK)
			if l.t == "R3-2":
				_bar(root, Vector3(w * 0.12, -h * 0.13, z), Vector2(w * 0.1, h * 0.32))
				_bar(root, Vector3(-w * 0.01, h * 0.05, z), Vector2(w * 0.34, h * 0.1))
				for s: float in [-1.0, 1.0]:
					_bar(root, Vector3(-w * 0.17, h * 0.05 + s * h * 0.05, z), Vector2(w * 0.2, h * 0.08), INK, s * 0.75)
			else:
				_arrow(root, Vector3(0, 0, z), h * 0.62)
			_ring(root, w * 0.44, z + 0.002)
			_bar(root, Vector3(0, 0, z + 0.002), Vector2(w * 0.8, h * 0.085), RED, -PI / 4.0)
		"R4-7", "R4-7c":
			plate(root, w, h, WHITE, INK)
			# The end of the median, and the way round it on the right.
			_bar(root, Vector3(-w * 0.2, -h * 0.16, z), Vector2(w * 0.24, h * 0.42))
			_bar(root, Vector3(-w * 0.09, -h * 0.33, z), Vector2(w * 0.1, h * 0.2))
			_bar(root, Vector3(w * 0.06, -h * 0.13, z), Vector2(w * 0.11, h * 0.4), INK, -0.72)
			_bar(root, Vector3(w * 0.26, h * 0.14, z), Vector2(w * 0.11, h * 0.24))
			for s: float in [-1.0, 1.0]:
				_bar(root, Vector3(w * 0.26 + s * w * 0.08, h * 0.27, z), Vector2(w * 0.1, h * 0.19), INK, s * 0.72)
		"R6-1":
			var s := -1.0 if int(l.get("d", 1)) < 0 else 1.0
			plate(root, w, h, INK, WHITE)
			_bar(root, Vector3(-s * w * 0.06, 0, z), Vector2(w * 0.72, h * 0.5), WHITE)
			_wedge(root, Vector3(s * w * 0.3, 0, z), Vector2(s * w * 0.16, h * 0.8), WHITE)
			text(root, "ONE WAY", h * 0.36, INK, Vector3(-s * w * 0.04, 0, z + 0.003), w * 0.62)
		"R1-2":
			# A red triangle on its point, white inside.
			for q: Array in [[1.0, RED, 0.0], [0.94, WHITE, 0.001], [0.9, RED, 0.002], [0.5, WHITE, 0.003]]:
				var k: float = q[0]
				# Every one keeps the same middle, a third of the way down from the flat side.
				_flat(root, _shape(PackedVector2Array([Vector2(-w * 0.5 * k, h / 6.0 + h / 3.0 * k), Vector2(w * 0.5 * k, h / 6.0 + h / 3.0 * k), Vector2(0, h / 6.0 - h * 2.0 / 3.0 * k)])), Vector3(0, 0, q[2] + 0.002), q[1])
			text(root, "YIELD", h * 0.15, WHITE, Vector3(0, h * 0.405, z + 0.002), w * 0.6)
		"R15-1":
			for q: Array in [[-PI / 4.0, 0.0, "RAIL      ROAD"], [PI / 4.0, 0.012, "CROSSING"]]:
				var b := Node3D.new()
				b.position.z = q[1]
				b.rotation.z = q[0]
				root.add_child(b)
				plate(b, w, h, WHITE, INK, 0.0, true)
				text(b, q[2], h * 0.57, INK, Vector3(0, 0, z), w * 0.88)
		"W8-18":
			var b := Node3D.new()
			b.rotation.z = PI / 4.0
			root.add_child(b)
			plate(b, w / sqrt(2.0), h / sqrt(2.0), Color(0.98, 0.74, 0.02), INK)
			for i in 3:
				text(root, ["ROAD", "MAY", "FLOOD"][i], h * 0.125, INK, Vector3(0, h * (0.17 - i * 0.17), z), w * 0.62)
		"OM3-L":
			plate(root, w, h, Color(0.95, 0.68, 0.0))
			# Stripes that fall to the right, the side to pass on.
			for i in range(-1, 6):
				_stripe(root, w, h, h * 0.5 - i * w * 0.5, w * 0.25, z)


const RED := Color(0.75, 0.02, 0.02)


static func _flat(root: Node3D, mesh: Mesh, at: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	mi.material_override = paint(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	root.add_child(mi)


## A flat shape from a row of corners that bulges nowhere inward, facing +Z.
static func _shape(points: PackedVector2Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		for v: Vector2 in ([points[0], a, b] if (a - points[0]).cross(b - points[0]) < 0.0 else [points[0], b, a]):
			st.set_normal(Vector3(0, 0, 1))
			st.add_vertex(Vector3(v.x, v.y, 0))
	return st.commit()


static func _wedge(root: Node3D, at: Vector3, size: Vector2, color: Color) -> void:
	_flat(root, _shape(PackedVector2Array([Vector2(0, size.y / 2.0), Vector2(size.x, 0), Vector2(0, -size.y / 2.0)])), at, color)


static func _ring(root: Node3D, r: float, z: float) -> void:
	var m := TorusMesh.new()
	m.inner_radius = r * 0.82
	m.outer_radius = r
	m.rings = 24
	m.ring_segments = 4
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.rotation.x = PI / 2.0
	mi.scale = Vector3(1, 0.02, 1)
	mi.position.z = z
	mi.material_override = paint(RED)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	root.add_child(mi)


## One black stripe across a marker, cut off at its edges: `top` its upper corner on the left, `deep` how high it is there.
static func _stripe(root: Node3D, w: float, h: float, top: float, deep: float, z: float) -> void:
	var q := PackedVector2Array([Vector2(-w / 2.0, top), Vector2(w / 2.0, top - w), Vector2(w / 2.0, top - w - deep), Vector2(-w / 2.0, top - deep)])
	var plate_ := PackedVector2Array([Vector2(-w / 2.0, h / 2.0), Vector2(w / 2.0, h / 2.0), Vector2(w / 2.0, -h / 2.0), Vector2(-w / 2.0, -h / 2.0)])
	for part in Geometry2D.intersect_polygons(q, plate_):
		_flat(root, _shape(part), Vector3(0, 0, z), INK)


## The signs a street with bicycles has, by their numbers in the manual.
static func bike(root: Node3D, kind: String) -> void:
	var z := 0.005
	match kind:
		"R3-17":
			plate(root, 0.61, 0.46, WHITE, INK)
			_bar(root, Vector3(0, 0.085, 0.0035), Vector2(0.56, 0.25))
			bicycle(root, 0.33, WHITE, Vector3(0, -0.015, z))
			text(root, "BIKE LANE", 0.085, INK, Vector3(0, -0.13, z), 0.54)
		"R10-22":
			plate(root, 0.305, 0.457, WHITE, INK)
			for l: Array in [["TO REQUEST", 0.185], ["GREEN", 0.14], ["WAIT ON", 0.095]]:
				text(root, l[0], 0.036, INK, Vector3(0, l[1], z), 0.26)
			bicycle(root, 0.19, INK, Vector3(0, -0.115, z))
			_bar(root, Vector3(0, 0.043, z), Vector2(0.012, 0.045))
			_bar(root, Vector3(0, -0.165, z), Vector2(0.012, 0.045))
		"R10-6a":
			plate(root, 0.61, 0.76, WHITE, INK)
			for l: Array in [["STOP", 0.27], ["HERE ON", 0.15], ["RED", 0.03]]:
				text(root, l[0], 0.095, INK, Vector3(0, l[1], z), 0.52)
			_arrow(root, Vector3(-0.05, -0.2, z), 0.28, 2.5)
		"XBIKE":
			plate(root, 0.61, 0.3, WHITE, INK)
			text(root, "EXCEPT", 0.085, INK, Vector3(0, 0.065, z), 0.5)
			text(root, "BICYCLES", 0.085, INK, Vector3(0, -0.065, z), 0.54)
		"NTOR":
			plate(root, 0.61, 0.76, WHITE, INK)
			for l: Array in [["NO", 0.27], ["TURN", 0.14], ["ON", -0.15], ["RED", -0.28]]:
				text(root, l[0], 0.095, INK, Vector3(0, l[1], z), 0.52)
			var disc := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.075
			c.bottom_radius = 0.075
			c.height = 0.001
			disc.mesh = c
			disc.rotation.x = PI / 2.0
			disc.position = Vector3(0, 0.0, z)
			disc.material_override = paint(Color(0.75, 0.02, 0.02))
			disc.visibility_range_end = 140.0
			root.add_child(disc)
		"R10-40a":
			plate(root, 0.305, 0.533, WHITE, INK)
			bicycle(root, 0.23, INK, Vector3(0, 0.1, z))
			text(root, "SIGNAL", 0.05, INK, Vector3(0, 0.045, z), 0.26)
			_arrow(root, Vector3(0, -0.075, z), 0.13)
			text(root, "ONLY", 0.05, INK, Vector3(0, -0.195, z), 0.24)
