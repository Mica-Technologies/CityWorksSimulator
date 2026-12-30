class_name FineSolid
extends Solid
## A Solid for what is looked at from an arm's length: with lettering, bolts and rust, and with a simpler version in the
## same mesh, which the renderer takes from farther off. Still one surface, so one draw.

enum {ALL, NEAR, FAR}

const RUST := Color(0.115, 0.036, 0.014)

static var _type := {}
static var _face: Font

var level := ALL                     # what comes next is for both versions, or for one of them
var rust := Vector2.ZERO             # up to which height it rusts, and over how many metres that fades out
var thrifty := false                 # the simpler version is made simpler by itself, see box()
var letters_later := false           # beside the game: letters wait until it is made into a mesh
var _letters := []
var _near := PackedInt32Array()
var _far := PackedInt32Array()


func tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3) -> void:
	var i := v.size()
	super.tri(a, b, d, na, nb, nd)
	if v.size() == i:
		return
	var three := PackedInt32Array([i, i + 1, i + 2])
	if level != FAR:
		_near.append_array(three)
	if level != NEAR:
		_far.append_array(three)
	if rust.y > 0.0:
		for k in 3:
			var p := v[i + k]
			var much := (rust.x - p.y) / rust.y + sin(p.x * 23.0 + p.z * 17.0) * 0.35 + sin(p.x * 61.0 - p.z * 47.0) * 0.25
			if much > 0.0:
				var q := c[i + k]
				var l := q.lerp(RUST, minf(much, 0.85))
				l.a = lerpf(q.a, 0.92, minf(much, 1.0))
				c[i + k] = l


## With `thrifty` the simpler version gets square corners and half as many sides by itself, and nothing smaller than a fist.
func box(mid: Variant, half: Vector3, what: String, r := 0.012, div := 1, warp := Callable()) -> void:
	if not thrifty or level != ALL:
		super(mid, half, what, r, div, warp)
		return
	level = NEAR
	super(mid, half, what, r, div, warp)
	if maxf(half.x, maxf(half.y, half.z)) > 0.04:
		level = FAR
		super(mid, half, what, 0.0, 1, warp)
	level = ALL


func turned(mid: Vector3, axis: Vector3, line: Array, what: String, sides := 24, sharp := false) -> void:
	if not thrifty or level != ALL:
		super(mid, axis, line, what, sides, sharp)
		return
	level = NEAR
	super(mid, axis, line, what, sides, sharp)
	var most := 0.0
	for q: Vector2 in line:
		most = maxf(most, maxf(q.x, absf(q.y)))
	if most > 0.04:
		level = FAR
		super(mid, axis, line, what, maxi(6, sides / 2), sharp)
	level = ALL


func tube(pts: Array, r: Variant, what: String, sides := 12, caps := true) -> void:
	if not thrifty or level != ALL:
		super(pts, r, what, sides, caps)
		return
	level = NEAR
	super(pts, r, what, sides, caps)
	if (pts[0] as Vector3).distance_to(pts[-1]) > 0.08:
		level = FAR
		super(pts, r, what, maxi(4, sides / 2), caps)
	level = ALL


## Lettering that faces -Z, its middle at `p`, `cap` metres high and never wider than `most`.
func text(what: String, t: String, cap: float, p: Vector3, most := 0.0) -> void:
	if letters_later:
		use(what)
		_letters.append([at, what, t, cap, p, most])
		return
	if not _type.has(t):
		if _face == null:
			var f := SystemFont.new()
			f.font_names = PackedStringArray(["Arial", "Helvetica", "Liberation Sans", "DejaVu Sans"])
			f.font_weight = 700
			_face = f
		var tm := TextMesh.new()
		tm.font = _face
		tm.font_size = 32
		tm.pixel_size = 1.0 / (0.70 * 32.0)
		tm.depth = 0.0
		tm.curve_step = 4.0
		tm.text = t
		_type[t] = tm.get_mesh_arrays()
	var a: Array = _type[t]
	if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
		return
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pts.size()))
	var w := 0.0
	for q in pts:
		w = maxf(w, absf(q.x) * 2.0)
	var x := minf(cap, most / w) if most > 0.0 and w > 0.0 else cap
	var was := level
	level = NEAR
	use(what)
	for i in range(0, ix.size(), 3):
		var e: Array[Vector3] = []
		for k in 3:
			var q := pts[ix[i + k]]
			e.append(p + Vector3(-q.x * x, q.y * cap, 0.0))
		tri(e[0], e[1], e[2], Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
	level = was


## A strip along the foot of a wall from `a` to `b`, `h` high, on which the rust climbs up from below into its paint.
func rusty(a: Vector3, b: Vector3, h: float, out: Vector3, what: String) -> void:
	var was := [level, rust]
	level = NEAR
	rust = Vector2(a.y + h * 0.22, h * 0.45)
	use(what)
	var many := maxi(4, ceili(a.distance_to(b) / 0.085))
	for i in many:
		for k in 3:
			var p := a.lerp(b, float(i) / many) + Vector3(0, h * k / 3.0, 0)
			var q := a.lerp(b, float(i + 1) / many) + Vector3(0, h * k / 3.0, 0)
			quad(p, q, q + Vector3(0, h / 3.0, 0), p + Vector3(0, h / 3.0, 0), out)
	level = was[0]
	rust = was[1]


## A sticker or a plate that faces -Z: its middle, half its size, its colour, and rows of [text, height, place up, colour].
func label(p: Vector3, half: Vector2, what: String, rows: Array) -> void:
	use(what)
	quad(p + Vector3(half.x, -half.y, 0), p + Vector3(half.x, half.y, 0), p + Vector3(-half.x, half.y, 0), p + Vector3(-half.x, -half.y, 0), Vector3.FORWARD)
	for r: Array in rows:
		text(r[3], r[0], r[1], p + Vector3(0, r[2], -0.0008), half.x * 1.84)


## The yellow and black one on whatever would kill you.
func warning(p: Vector3, half: Vector2, below := "HIGH VOLTAGE") -> void:
	const INK := "#0d0d0d:0.6:0.0:0.3"
	label(p, half, "#e2a512:0.5:0.0:0.6", [])
	label(p + Vector3(0, half.y * 0.62, -0.0006), Vector2(half.x * 0.94, half.y * 0.30), INK, [["WARNING", half.y * 0.32, 0.0, "#e2a512:0.5:0.0:0.4"]])
	text(INK, below, half.y * 0.20, p + Vector3(0, half.y * 0.08, -0.0008), half.x * 1.8)
	text(INK, "KEEP AWAY", half.y * 0.17, p + Vector3(0, -half.y * 0.28, -0.0008), half.x * 1.8)
	text(INK, "CALL US IF IT IS OPEN", half.y * 0.12, p + Vector3(0, -half.y * 0.66, -0.0008), half.x * 1.8)


## What was built so far is only for close by, and what comes next only for farther off.
func afar() -> void:
	_far.clear()
	level = FAR


## A bolt head on a washer.
func bolt(p: Vector3, way: Vector3, r := 0.008, what := "#8f9396:0.45:0.7:0.8", sides := 6) -> void:
	var was := level
	level = NEAR
	tube([p, p + way * r * 0.35], r * 1.5, what, 8)
	tube([p + way * r * 0.35, p + way * r * 1.1], r, what, sides)
	level = was


## The mesh, with the simpler version for the renderer.
func whole() -> ArrayMesh:
	letters_later = false
	for q: Array in _letters:
		at = q[0]
		text(q[1], q[2], q[3], q[4], q[5])
	_letters.clear()
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_INDEX] = _near
	var less := {} if _far.is_empty() or _far.size() == _near.size() else {Hardware.FINE: _far}
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], less)
	m.surface_set_material(0, material())
	return m


## The same for whoever builds with it as with any other Solid.
func mesh(mat: Material = null) -> ArrayMesh:
	var m := whole()
	if mat and m.get_surface_count() > 0:
		m.surface_set_material(0, mat)
	return m


## Only the simpler version: for what stands far away by the dozen.
func plain() -> ArrayMesh:
	var s := Solid.new()
	for i in _far:
		s.v.append(v[i])
		s.n.append(n[i])
		s.c.append(c[i])
		s.u.append(u[i])
	return s.mesh()
