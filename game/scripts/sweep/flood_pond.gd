class_name FloodPond
extends MeshInstance3D
## Water that stands in the street, or a spill that lies on it: one flat piece, made once from the road as it is there. One
## draw, and nothing to do for it from one frame to the next. Water goes down by lowering the node, so that the others in
## the company see it fall as well.

static var _mats := {}


static func _look(what: String) -> ShaderMaterial:
	if not _mats.has(what):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % what)
		_mats[what] = m
	return _mats[what]


## Water up to a height, over a grid of places: rows of as many each. Nothing where the ground is not there yet.
static func water(world: World, at: Array[PackedVector2Array], level: float) -> FloodPond:
	return _make(world, at, "flood", func(y: float, u: float, v: float) -> Array:
		# No straight line where the piece ends and the road is still as low.
		return [Vector2(level - y, level), level, Vector2(minf(minf(u, 1.0 - u) * 5.0, (1.0 - v) * 3.0), 0.0)])


## Oil or the like: thick in the middle of the grid, and none at its edge.
static func spill(world: World, at: Array[PackedVector2Array], top: float) -> FloodPond:
	return _make(world, at, "spill", func(y: float, u: float, v: float) -> Array:
		return [Vector2(clampf(1.0 - Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0).length(), 0.0, 1.0), 0.0), y + 0.012], top)


static func _make(world: World, at: Array[PackedVector2Array], what: String, vertex: Callable, top := 0.0) -> FloodPond:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := at[0].size()
	for i in at.size():
		for k in w:
			var p := at[i][k]
			var y := world.ground(Vector3(p.x, 0, p.y), -99.0, top + 3.0 if top > 0.0 else 300.0)
			if y < -90.0:
				return null
			var q: Array = vertex.call(y, float(i) / (at.size() - 1), float(k) / (w - 1))
			st.set_uv2(q[0])
			st.set_uv(q[2] if q.size() > 2 else Vector2.ONE)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, q[1], p.y))
	for i in at.size() - 1:
		for k in w - 1:
			var o := i * w + k
			for x: int in [o, o + w, o + 1, o + 1, o + w, o + w + 1]:
				st.add_index(x)
	var n := FloodPond.new()
	n.mesh = st.commit()
	n.material_override = _look(what)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.visibility_range_end = 260.0
	return n
