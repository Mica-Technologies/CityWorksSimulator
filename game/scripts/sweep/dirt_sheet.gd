class_name DirtSheet
extends Node3D
## The dirt along a piece of curb, drawn: a thin strip on the ground as it is, and a few hundred leaves and scraps on it. Both
## are made once. What is left of them they read from a small picture of the cells, so a sweeper that goes by costs one
## picture of some hundred bytes, and a street nobody works in costs two draws a piece.

const ROW := 3.0
const LIFT := 0.010
const COLS := [0.02, 0.24, 0.72, 1.4, 2.3, 2.9]     # metres from the curb
const THICK := 11.0                 # leaves and scraps to a metre of curb
const SEEN := 62.0                  # and how far off they are drawn
static var _film: Shader
static var _bits: Shader
static var _scrap: ArrayMesh

var c: DirtField.Curb


## Builds it. False when the ground is not there yet.
func lay(curb: DirtField.Curb, field: DirtField, world: World, piece: int, pieces: int) -> bool:
	c = curb
	var a := lerpf(c.s0, c.s1, float(piece) / pieces)
	var b := lerpf(c.s0, c.s1, float(piece + 1) / pieces)
	var lp := Streets.lane(field.net, field.index.lane_of(c.e, c.side, 0))
	var whole := field.index.street(c.e)
	var rows := maxi(1, ceili((b - a) / ROW))
	var at := PackedVector3Array()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows + 1:
		var s := lerpf(a, b, float(i) / rows)
		var u := (s - c.s0) / maxf(c.s1 - c.s0, 0.01)
		# The lane runs the whole street, and the dirt perhaps only a part of it.
		var v_ := clampf((s - whole.s0) / maxf(whole.s1 - whole.s0, 0.01), 0.0, 1.0)
		var y: float = lp[clampi(int((v_ if c.side == 0 else 1.0 - v_) * (lp.size() - 1)), 0, lp.size() - 1)].y
		# Well out on the road, which falls toward the gutter: nothing of it lies on top of the curb, should that be nearer than
		# it is said to be, as it is on the inside of a curve.
		var road := field.place(c, s, 2.3)
		var low := world.ground(Vector3(road.x, 0, road.y), -99.0, y + 1.2)
		if low < -90.0:
			return false
		for x: float in COLS:
			var q := field.place(c, s, x)
			var h := world.ground(Vector3(q.x, 0, q.y), low, y + 1.2)
			var v := Vector3(q.x, (minf(h, low + (0.02 if x < 0.5 else 0.05))) + LIFT, q.y)
			at.append(v)
			st.set_uv(Vector2((_strip(x) + 0.5) / DirtField.M, u))
			st.set_uv2(Vector2(x, 0.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var w := COLS.size()
	for i in rows:
		for k in w - 1:
			var o := i * w + k
			for x: int in [o, o + w, o + 1, o + 1, o + w, o + w + 1]:
				st.add_index(x)
	paint(c)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = c.looks[0]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 0.5
	add_child(mi)
	_scatter(field, at, rows, a, b, piece)
	return true


## Where in the picture something so far from the curb is, counted in strips.
static func _strip(x: float) -> float:
	for k in DirtField.M:
		var mid := (float(DirtField.EDGES[k]) + float(DirtField.EDGES[k + 1])) / 2.0
		if x <= mid:
			if k == 0:
				return 0.0
			var was := (float(DirtField.EDGES[k - 1]) + float(DirtField.EDGES[k])) / 2.0
			return k - 1 + (x - was) / (mid - was)
	return DirtField.M - 1


func _scatter(field: DirtField, at: PackedVector3Array, rows: int, a: float, b: float, piece: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(c.e, c.side, piece))
	var sort: Array = []
	for q: Array in DirtField.KINDS[c.kind].bits:
		for i in int(q[1]):
			sort.append(q)
	var n := int((b - a) * float(DirtField.KINDS[c.kind].get("thick", THICK)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = scrap()
	mm.instance_count = n
	var w := COLS.size()
	for i in n:
		var u := r.randf()
		# Most of it lies near the curb.
		var x := 0.05 + 2.6 * pow(r.randf(), 1.9)
		var s := lerpf(a, b, u)
		var row := mini(int(u * rows), rows - 1)
		var k := 0
		while k < w - 2 and x > float(COLS[k + 1]):
			k += 1
		var f := clampf((x - float(COLS[k])) / (float(COLS[k + 1]) - float(COLS[k])), 0.0, 1.0)
		var g := u * rows - row
		var p := at[row * w + k].lerp(at[row * w + k + 1], f).lerp(at[(row + 1) * w + k].lerp(at[(row + 1) * w + k + 1], f), g)
		var q: Array = sort[r.randi() % sort.size()]
		var big := r.randf_range(0.75, 1.3)
		var turn := Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randf_range(-0.35, 0.35))
		mm.set_instance_transform(i, Transform3D(turn.scaled_local(Vector3(float(q[3]) * big, 0.05 * big, float(q[2]) * big)), p + Vector3(0, 0.006, 0)))
		var col := Color.html(q[0]).srgb_to_linear()
		mm.set_instance_color(i, col * r.randf_range(0.7, 1.15))
		mm.set_instance_custom_data(i, Color((_strip(x) + 0.5) / DirtField.M, (s - c.s0) / maxf(c.s1 - c.s0, 0.01), r.randf_range(0.05, 0.75), x))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = c.looks[1]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = SEEN + (b - a) / 2.0
	add_child(mi)


## A leaf, or a scrap of anything: one metre by one, creased along the middle.
static func scrap() -> ArrayMesh:
	if _scrap == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var l := Vector3(-0.5, 0.35, 0.05)
		var r := Vector3(0.5, 0.35, -0.05)
		for q: Array in [[Vector3(0, 0, -0.5), l, Vector3(0, 0.1, 0.5)], [Vector3(0, 0, -0.5), Vector3(0, 0.1, 0.5), r]]:
			var n: Vector3 = ((q[2] - q[0]) as Vector3).cross(q[1] - q[0]).normalized()
			for v: Vector3 in q:
				st.set_normal(n if n.y > 0.0 else -n)
				st.add_vertex(v)
		_scrap = st.commit()
	return _scrap


## Copies the cells into the picture, if anything has changed.
static func paint(t: DirtField.Curb) -> void:
	if not t.dirty and t.tex:
		return
	t.dirty = false
	var im := Image.create_from_data(DirtField.M, t.n, false, Image.FORMAT_RG8, t.cells)
	if t.tex != null:
		t.tex.update(im)
		return
	t.tex = ImageTexture.create_from_image(im)
	if _film == null:
		_film = load("res://shaders/dirt.gdshader")
		_bits = load("res://shaders/litter.gdshader")
	for s: Shader in [_film, _bits]:
		var m := ShaderMaterial.new()
		m.shader = s
		m.set_shader_parameter("state", t.tex)
		m.set_shader_parameter("high", DirtField.KINDS[t.kind].high)
		if s == _film:
			m.set_shader_parameter("stuff", Color.html(DirtField.KINDS[t.kind].color))
		t.looks.append(m)
