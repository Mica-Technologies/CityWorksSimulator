class_name MetroKit
extends RefCounted
## Shapes for the metro's trains and gear, in the same paint as its stations (shaders/metro.gdshader): each face has a colour, what it
## is made of, and the light of the lamps on it.

enum { PAINT, TILE, CONCRETE, LAMP, METAL, STONES, DOMES, FLOOR, TERRAZZO, PANEL, MOSAIC }
enum { ALL, NEAR, FAR }

const LESS := 0.014               # how fine the closer version is, in metres: it goes about 12 m away

static var _type := {}
static var _face: SystemFont

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var less := PackedInt32Array()      # the simpler version, which the renderer takes from farther off: see `level`
var level := ALL                    # what comes next is for both versions, or for one of them
var at := Transform3D.IDENTITY
var type := {}                       # letters made beforehand, for a kit that is filled on a worker thread: see `letters`


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, what := PAINT, lit := 0.0, out := Vector3.ZERO) -> void:
	var p := [at * a, at * b, at * c, at * d]
	var face: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
	if face.length() < 1e-9:
		face = (p[3] - p[0]).cross(p[2] - p[0])
	face = face.normalized()
	if out != Vector3.ZERO and face.dot(at.basis * out) < 0.0:
		p.reverse()
		face = -face
	var k := v.size()
	for q: Vector3 in p:
		v.append(q)
		n.append(face)
		uv.append(Vector2(col.r, col.g))
		uv2.append(Vector2(col.b, what + clampf(lit, 0.0, 1.0) * 0.98))
	_add(k)


func _add(k: int) -> void:
	var six := PackedInt32Array([k, k + 1, k + 2, k, k + 2, k + 3])
	if level != FAR:
		idx.append_array(six)
	if level != NEAR:
		less.append_array(six)


## Four corners with the way each of them faces and the light on each, for what is round or lies half in the dark.
func bent(p: Array, ways: Array, col: Color, what: int, lit: Variant) -> void:
	var a: Vector3 = p[2] - p[0]
	var face: Vector3 = a.cross(p[1] - p[0])
	if face.length() < 1e-9:
		face = (p[3] - p[0]).cross(a)
	var back: bool = face.dot(ways[0] + ways[1] + ways[2] + ways[3]) < 0.0
	var k := v.size()
	for j in 4:
		var i := 3 - j if back else j
		v.append(at * (p[i] as Vector3))
		n.append((at.basis * (ways[i] as Vector3)).normalized())
		uv.append(Vector2(col.r, col.g))
		uv2.append(Vector2(col.b, what + clampf(lit[i] if lit is Array else lit, 0.0, 1.0) * 0.98))
	_add(k)


## A box with its edges rounded off by `r`. From farther off it is a plain one, or nothing when it is smaller than a fist.
func soft(lo: Vector3, hi: Vector3, col: Color, what := PAINT, lit := 0.0, r := 0.01, skip := "") -> void:
	var was := level
	var size := hi - lo
	if was != NEAR and maxf(size.x, maxf(size.y, size.z)) > 0.09:
		level = FAR
		box(lo, hi, col, what, lit, skip)
	if was == FAR:
		level = was
		return
	level = NEAR
	r = minf(r, minf(size.x, minf(size.y, size.z)) * 0.499)
	var names := [["l", "r"], ["d", "u"], ["f", "b"]]
	# Where a side is left out the others go on to the end: something else begins there.
	var in_lo := Vector3.ONE * r
	var in_hi := Vector3.ONE * r
	for i in 3:
		if names[i][0] in skip:
			in_lo[i] = 0.0
		if names[i][1] in skip:
			in_hi[i] = 0.0
	# The corner of the face across `a`.
	var p := func(a: int, s: Vector3) -> Vector3:
		var q := Vector3.ZERO
		for i in 3:
			q[i] = (hi[i] - (0.0 if i == a else in_hi[i])) if s[i] > 0.0 else (lo[i] + (0.0 if i == a else in_lo[i]))
		return q
	for a in 3:
		var b := (a + 1) % 3
		var c := (a + 2) % 3
		for e: float in [-1.0, 1.0]:
			var way := Vector3.ZERO
			way[a] = e
			if not names[a][1 if e > 0.0 else 0] in skip:
				var four := []
				for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var s := way
					s[b] = q.x
					s[c] = q.y
					four.append(p.call(a, s))
				bent(four, [way, way, way, way], col, what, lit)
			# The edge between this face and the next one round.
			for g: float in [-1.0, 1.0]:
				var on := Vector3.ZERO
				on[b] = g
				if names[a][1 if e > 0.0 else 0] in skip or names[b][1 if g > 0.0 else 0] in skip:
					continue
				var s0 := way + on
				var s1 := way + on
				s0[c] = -1.0
				s1[c] = 1.0
				bent([p.call(a, s0), p.call(a, s1), p.call(b, s1), p.call(b, s0)], [way, way, on, on], col, what, lit)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				var s := Vector3(x, y, z)
				var c := p.call(2, s) as Vector3
				bent([p.call(0, s), p.call(1, s), c, c], [Vector3(x, 0, 0), Vector3(0, y, 0), Vector3(0, 0, z), Vector3(0, 0, z)], col, what, lit)
	level = was


## A line of [across, up] drawn out along Z from `z0` to `z1`, smooth, facing to the left of the way it goes when `side` is 1.
## `lit` is one number, or one for each point.
func run(line: Array, z0: float, z1: float, col: Color, what := PAINT, lit: Variant = 0.0, side := 1.0) -> void:
	var ways := []
	for i in line.size():
		var d := ((line[mini(i + 1, line.size() - 1)] as Vector2) - (line[maxi(i - 1, 0)] as Vector2)).normalized()
		ways.append(Vector3(-d.y, d.x, 0) * side)
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var l0: float = lit[i] if lit is Array else lit
		var l1: float = lit[i + 1] if lit is Array else lit
		bent([Vector3(a.x, a.y, z0), Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(b.x, b.y, z0)], [ways[i], ways[i], ways[i + 1], ways[i + 1]], col, what, [l0, l0, l1, l1])


## The end of such a shape: `line` closed to `mid`.
func cap(line: Array, mid: Vector2, z: float, way: float, col: Color, what := PAINT, lit := 0.0) -> void:
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var m := Vector3(mid.x, mid.y, z)
		quad(m, Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), m, col, what, lit, Vector3(0, 0, way))


## Something round about `axis`: [radius, how far along], each step with its own face.
func turned(mid: Vector3, axis: Vector3, line: Array, col: Color, what := METAL, lit := 0.0, sides := 16) -> void:
	axis = axis.normalized()
	var x := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := axis.cross(x)
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var d := (b - a).normalized()
		for j in sides:
			var p := x * cos(TAU * j / sides) + y * sin(TAU * j / sides)
			var q := x * cos(TAU * (j + 1) / sides) + y * sin(TAU * (j + 1) / sides)
			var np := p * d.y - axis * d.x
			var nq := q * d.y - axis * d.x
			bent([mid + p * a.x + axis * a.y, mid + q * a.x + axis * a.y, mid + q * b.x + axis * b.y, mid + p * b.x + axis * b.y], [np, nq, nq, np], col, what, lit)


## A bent pipe.
func pipe(pts: Array, r: float, col: Color, what := METAL, lit := 0.0, sides := 8) -> void:
	for i in pts.size() - 1:
		bar(pts[i], pts[i + 1], r, col, what, lit, sides)


## The shapes of some letters, made once. Only on the main thread.
static func letters(what: String) -> Array:
	if not _type.has(what):
		var tm := TextMesh.new()
		if _face == null:
			_face = SystemFont.new()
			_face.font_names = PackedStringArray(["Arial", "Helvetica", "Liberation Sans", "DejaVu Sans"])
			_face.font_weight = 700
		tm.font = _face
		tm.font_size = 32
		tm.pixel_size = 1.0 / (0.70 * 32.0)
		tm.depth = 0.0
		tm.curve_step = 8.0
		tm.text = what
		_type[what] = tm.get_mesh_arrays()
	return _type[what]


## Letters flat on something, for whoever is close: `on` has their middle, +X to the right and +Z to the reader.
func text(on: Transform3D, what: String, high: float, col: Color, lit := 0.0, most := 0.0) -> void:
	var a: Array = type[what] if type.has(what) else letters(what)
	if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
		return
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pts.size()))
	var w := 0.0
	for q in pts:
		w = maxf(w, absf(q.x) * 2.0)
	var x := minf(high, most / w) if most > 0.0 and w > 0.0 else high
	var to := at * on
	var k := v.size()
	for q in pts:
		v.append(to * Vector3(q.x * x, q.y * high, 0.0))
		n.append(to.basis.z.normalized())
		uv.append(Vector2(col.r, col.g))
		uv2.append(Vector2(col.b, PAINT + clampf(lit, 0.0, 1.0) * 0.98))
	for i in ix:
		idx.append(k + i)


## What another kit holds, put down once more at `to`: something that is there many times is only worked out once.
func stamp(o: MetroKit, to: Transform3D) -> void:
	var k := v.size()
	var all := at * to
	v.append_array(all * o.v)
	n.append_array(Transform3D(all.basis, Vector3.ZERO) * o.n)
	uv.append_array(o.uv)
	uv2.append_array(o.uv2)
	if level != FAR:
		idx.append_array(_past(o.idx, k))
	if level != NEAR:
		less.append_array(_past(o.less, k))


static func _past(from: PackedInt32Array, k: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(from.size())
	for i in from.size():
		out[i] = from[i] + k
	return out


func box(lo: Vector3, hi: Vector3, col: Color, what := PAINT, lit := 0.0, skip := "") -> void:
	var c := func(x: int, y: int, z: int) -> Vector3: return Vector3(hi.x if x else lo.x, hi.y if y else lo.y, hi.z if z else lo.z)
	for q: Array in [["l", [0, 0, 0], [0, 1, 0], [0, 1, 1], [0, 0, 1], Vector3.LEFT], ["r", [1, 0, 0], [1, 1, 0], [1, 1, 1], [1, 0, 1], Vector3.RIGHT],
			["d", [0, 0, 0], [1, 0, 0], [1, 0, 1], [0, 0, 1], Vector3.DOWN], ["u", [0, 1, 0], [1, 1, 0], [1, 1, 1], [0, 1, 1], Vector3.UP],
			["f", [0, 0, 0], [1, 0, 0], [1, 1, 0], [0, 1, 0], Vector3.FORWARD], ["b", [0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1], Vector3.BACK]]:
		if not q[0] in skip:
			quad(c.callv(q[1]), c.callv(q[2]), c.callv(q[3]), c.callv(q[4]), col, what, lit, q[5])


## A round bar between two places.
func bar(a: Vector3, b: Vector3, r: float, col: Color, what := METAL, lit := 0.0, sides := 8) -> void:
	var d := (b - a).normalized()
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := d.cross(x)
	for i in sides:
		var p := (x * cos(TAU * i / sides) + y * sin(TAU * i / sides)) * r
		var q := (x * cos(TAU * (i + 1) / sides) + y * sin(TAU * (i + 1) / sides)) * r
		bent([a + p, b + p, b + q, a + q], [p, p, q, q], col, what, lit)


## A flat round face.
func disc(c: Vector3, out: Vector3, r: float, col: Color, what := PAINT, lit := 0.0, sides := 12) -> void:
	var x := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
	var y := out.cross(x).normalized()
	var p := func(i: int) -> Vector3: return c + (x * cos(TAU * i / sides) + y * sin(TAU * i / sides)) * r
	for i in range(0, sides, 2):
		quad(c, p.call(i), p.call(i + 1), p.call(i + 2), col, what, lit, out)


func mesh(glass := false) -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {} if less.is_empty() or less.size() == idx.size() else {LESS: less})
	m.surface_set_material(0, _glass() if glass else Mats.of("metro"))
	return m


static var _clear: StandardMaterial3D


static func _glass() -> Material:
	if _clear == null:
		_clear = StandardMaterial3D.new()
		_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_clear.albedo_color = Color(0.10, 0.13, 0.14, 0.22)
		_clear.roughness = 0.05
		_clear.metallic_specular = 0.6
		_clear.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _clear


## A lamp that can be told what to show: red, yellow, green, white or dark.
static func glow(col: Color, power := 2.4) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col.darkened(0.6)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = power
	return m


static func node(parent: Node3D, m: Mesh, where := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = where
	mi.material_override = mat
	parent.add_child(mi)
	return mi


static func words(parent: Node3D, text: String, where: Vector3, height: float, col := Color.WHITE, turned := 0.0) -> Label3D:
	var t := Label3D.new()
	t.font = UI.display_font()
	t.text = text
	t.font_size = 64
	t.pixel_size = height / 46.0
	t.outline_size = 0
	t.shaded = false
	t.double_sided = false
	t.modulate = col
	t.position = where
	t.rotation.y = turned
	t.visibility_range_end = 30.0 + height * 200.0
	parent.add_child(t)
	return t
