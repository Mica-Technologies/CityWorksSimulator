class_name SnowSheet
extends MeshInstance3D
## The snow on a piece of street or a junction, drawn. The shape is made once: rows across the street every few metres, on the
## ground as it is. How deep it lies, where it is packed and where a blade has been comes from a small picture of the
## street's cells, which the shader reads. Along each kerb there is room for the bank a plow leaves.

const ROW := 5.0
const LIFT := 0.012
static var _shader: Shader

var t: SnowField.Street


## Builds it. False when the ground is not there yet.
func lay(street: SnowField.Street, field: SnowField, world: World, piece := 0) -> bool:
	t = street
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 1.5
	var done := _street(field, world, piece) if t.e >= 0 else _corner(field, world)
	if done:
		paint(t)
		material_override = t.look
	return done


func _street(field: SnowField, world: World, piece: int) -> bool:
	var e: Dictionary = field.net.edges[t.e]
	var id := field.lane_of(t.e, 0, 0)
	if id < 0:
		return false
	var lp: Array = field.net.lanes[id].p
	var parts := field.parts(t.e)
	var rows := maxi(1, ceili((t.s1 - t.s0) / parts / ROW))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := 0
	for i in rows + 1:
		var u := (piece + float(i) / rows) / parts
		var p: Array = TrashRoute.on(e, clampf(lerpf(t.s0, t.s1, u), 0.01, float(e.len) - 0.01))
		var mid := Vector3(p[0].x, 0, p[0].y)
		var right := Vector3(-p[1].y, 0, p[1].x)
		var j := clampi(int(u * (lp.size() / 3 - 1)), 0, lp.size() / 3 - 1)
		var y: float = lp[j * 3 + 1]
		var kerb := [_kerb(world, mid, right, -1.0, y), _kerb(world, mid, right, 1.0, y)]
		var cols := _columns(kerb, clampi(int(u * t.n), 0, t.n - 1))
		across = cols.size()
		for q: Array in cols:
			var v := mid + right * float(q[0])
			var h := world.ground(v, -99.0, y + 1.2)
			if h < -90.0:
				return false
			v.y = h + LIFT
			st.set_normal(Vector3.UP)
			# Where in the picture; then how much of a bank there is here, and whether cars drive here.
			st.set_uv(Vector2(q[1], u * t.n))
			st.set_uv2(Vector2(q[2], q[3]))
			st.set_color(Color(q[4], 0, 0))
			st.add_vertex(v)
	for i in rows:
		for k in across - 1:
			var o := i * across + k
			for x: int in [o, o + across, o + 1, o + 1, o + across, o + across + 1]:
				st.add_index(x)
	mesh = st.commit()
	return true


## Where the road ends on one side: the step up of the kerb.
func _kerb(world: World, mid: Vector3, right: Vector3, side: float, y: float) -> float:
	var x := t.wide - 1.0
	var was := world.ground(mid + right * side * x, y, y + 1.2)
	for i in 12:
		x += 0.25
		var h := world.ground(mid + right * side * x, was, y + 1.2)
		if h - was > 0.06:
			return x - 0.1
		was = h
	return t.wide


## The points across: [metres from the middle, place in the picture, bank, driven on, side of the bank].
func _columns(kerb: Array, row: int) -> Array:
	var out := []
	var l: float = -kerb[0]
	var r: float = kerb[1]
	for q: Array in [[-0.55, 0.0], [-0.05, 0.75], [0.35, 1.0], [0.75, 0.55]]:
		out.append([l + float(q[0]), 2.02, q[1], 0.0, 0.0])
	for k in t.m:
		var s: Array = t.strips[k]
		var a: float = s[0]
		var b: float = s[1]
		var lane := 1.0 if s[2] == "lane" else 0.0
		for f: float in [0.0, 0.25, 0.5, 0.75]:
			# The banks take the last metre on either side.
			out.append([clampf(t.real(row, lerpf(a, b, f)), l + 1.1, r - 1.1), 2.0 + k + f, 0.0, lane, 0.5])
		if k == t.m - 1:
			out.append([r - 1.1, 2.0 + k + 0.98, 0.0, lane, 0.5])
	for q: Array in [[-0.75, 0.55], [-0.35, 1.0], [0.05, 0.75], [0.55, 0.0]]:
		out.append([r + float(q[0]), 2.0 + t.m - 0.02, q[1], 0.0, 1.0])
	return out


## A junction: rings from its middle to a line round the ends of its streets.
func _corner(field: SnowField, world: World) -> bool:
	var node: Dictionary = field.net.nodes[t.node]
	var ends := PackedVector2Array()
	var o := Vector2(node.p[0], node.p[2])
	for l: Dictionary in node.legs:
		var d := Vector2(l.d[0], l.d[1]).normalized()
		var w := SnowField.half(field.net.edges[int(l.e)].cls)
		var e: Dictionary = field.net.edges[int(l.e)]
		var at: Array = TrashRoute.on(e, float(l.cut) if int(l.end) == 0 else float(e.len) - float(l.cut))
		for s: float in [-1.0, 1.0]:
			ends.append(at[0] + Vector2(-d.y, d.x) * w * s)
	var hull := Geometry2D.convex_hull(ends)
	if hull.size() < 4:
		return false
	hull.remove_at(hull.size() - 1)
	var ring := PackedVector2Array()
	for i in hull.size():
		var a := hull[i]
		var b := hull[(i + 1) % hull.size()]
		var n := maxi(1, ceili(a.distance_to(b) / 3.0))
		for k in n:
			ring.append(a.lerp(b, float(k) / n))
	const RINGS := 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS + 1:
		for p in ring:
			var q := o.lerp(p, float(r) / RINGS)
			var v := Vector3(q.x, 0, q.y)
			var h := world.ground(v, -99.0, float(node.p[1]) + 1.4)
			if h < -90.0:
				return false
			v.y = h + LIFT
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(2.5, 0.5))
			st.set_uv2(Vector2(0.0, 0.0))
			st.set_color(Color(0.5, 0, 0))
			st.add_vertex(v)
	var n := ring.size()
	for r in RINGS:
		for i in n:
			var a := r * n + i
			var b := r * n + (i + 1) % n
			for x: int in [a, a + n, b, b, a + n, b + n]:
				st.add_index(x)
	mesh = st.commit()
	return true


## Copies the cells into the picture, if anything has changed.
static func paint(t: SnowField.Street) -> void:
	if not t.dirty and t.look:
		return
	t.dirty = false
	# The left bank, the first strip twice, the strips, the last strip twice, the right bank.
	var wide := t.m + 4
	if t.look == null:
		if _shader == null:
			_shader = load("res://shaders/snow.gdshader")
		t.look = ShaderMaterial.new()
		t.look.shader = _shader
		t.look.set_shader_parameter("cells", Vector2(wide, t.n))
		t.bytes.resize(wide * t.n * 4)
	for i in t.n:
		var o := i * wide * 4
		for side in 2:
			var b := o + (0 if side == 0 else (wide - 1) * 4)
			t.bytes[b] = int(clampf(t.high(side, i) / 1.2, 0.0, 1.0) * 255.0)
		for x in range(1, wide - 1):
			var c := i * t.m + clampi(x - 2, 0, t.m - 1)
			var b := o + x * 4
			t.bytes[b] = int(clampf(t.loose[c] / 12.0, 0.0, 1.0) * 255.0)
			t.bytes[b + 1] = int(clampf(t.pack[c] / 2.0, 0.0, 1.0) * 255.0)
			t.bytes[b + 2] = int(clampf(t.ice[c], 0.0, 1.0) * 255.0)
			t.bytes[b + 3] = int(clampf(maxf(t.grit[c], t.salt[c] / 500.0), 0.0, 1.0) * 255.0)
	var im := Image.create_from_data(wide, t.n, false, Image.FORMAT_RGBA8, t.bytes)
	if t.tex == null:
		t.tex = ImageTexture.create_from_image(im)
		t.look.set_shader_parameter("state", t.tex)
	else:
		t.tex.update(im)
