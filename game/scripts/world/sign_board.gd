class_name SignBoard
extends RefCounted
## Puts a road sign together as one mesh with one material, however much is on it. What has a drawing in the manual comes
## out of one picture, res://textures/signs.png, which tools/signs/faces.py makes from the drawings of the Federal Highway
## Administration; names, routes and numbers are set in the letters of the same roads, which are in that picture too.
## In a board's own space its middle is at 0, +Z is the way it faces and all is in metres.

const PICTURE := "res://textures/signs.png"
const NEAR := "res://textures/buttons.png"
const TABLE := "res://data/signs.json"
const INCH := 0.0254
const THICK := 0.002             # half of a plate of aluminum 0.16 in thick with its sheeting
const LIFT := 0.0012             # from one layer to the next
const REACH := 260.0
const BARE := Color(0.60, 0.62, 0.63, 0.5)

## The sheeting as it looks on a screen, the same as in the picture.
const INK := Color8(20, 20, 20)
const WHITE := Color8(238, 238, 234)
const GREEN := Color8(0, 98, 66)
const BLUE := Color8(0, 66, 142)
const ORANGE := Color8(238, 106, 16)

static var _table := {}
static var _made := {}
static var _mats := {}
static var _picture: Texture2D
static var _others: Array[Array] = []       # [WeakRef to a material that reads the picture too, by what name]

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _u := PackedVector2Array()
var _c := PackedColorArray()
var _k := PackedByteArray()
var at := Transform3D.IDENTITY   # where the next piece goes
var dirt := 0.0


# ---------------------------------------------------------------- the picture

static var _sheeting: ShaderMaterial
static var _near: Texture2D
static var _near_for := []


static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(TABLE))
	return _table


static func has(code: String) -> bool:
	return table().faces.has(code)


## How large a sign is, in metres.
static func size_of(code: String) -> Vector2:
	var s: Array = table().faces[code].inches
	return Vector2(s[0], s[1]) * INCH


## Where a face is in the picture, as a part of it: the upper left corner and the size.
static func cell(code: String) -> Rect2:
	var t := table()
	var a: Array = t.faces[code].at
	return Rect2(a[0] / t.size[0], a[1] / t.size[1], a[2] / t.size[0], a[3] / t.size[1])


static func material(lit := false) -> ShaderMaterial:
	if not _mats.has(lit):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/sign.gdshader")
		m.set_shader_parameter("plain", false)
		m.set_shader_parameter("lamp", 1.0 if lit else 0.0)
		_mats[lit] = m
		if _mats.size() == 1:
			_mats[not lit] = material(not lit)
			dress()
	return _mats[lit]


static var _hanging: ShaderMaterial

## The same for a sign that hangs from a wire and swings: see Wind.swing.
static func hanging() -> ShaderMaterial:
	if _hanging == null:
		_hanging = material().duplicate()
		_hanging.shader = load("res://shaders/sign_hung.gdshader")
		share(_hanging, "face")
	return _hanging


## Sheeting in the colors of a mesh, with no picture: the bands of a cone or a drum.
static func sheeting() -> ShaderMaterial:
	if _sheeting == null:
		_sheeting = ShaderMaterial.new()
		_sheeting.shader = load("res://shaders/sign.gdshader")
	return _sheeting


## Gives them all the picture: whole, or for the lowest graphics half as large, which is its own first mipmap.
static func dress() -> void:
	var small := GameState.quality == 0 and DisplayServer.get_name() != "headless"
	_picture = _sized(_picture, PICTURE, small)
	for m: Material in [material(), material(true), Mats._m.get("sign")]:
		if m:
			(m as ShaderMaterial).set_shader_parameter("face", _picture)
	if _near_for:
		_near = _sized(_near, NEAR, small)
		(_near_for[0] as ShaderMaterial).set_shader_parameter(_near_for[1], _near)
	_others = _others.filter(func(q: Array) -> bool: return q[0].get_ref() != null)
	for q in _others:
		(q[0].get_ref() as ShaderMaterial).set_shader_parameter(q[1], _picture)


static func _sized(have: Texture2D, path: String, small: bool) -> Texture2D:
	if have != null and small == (have is ImageTexture):
		return have
	have = load(path)
	if small:
		var im := have.get_image()
		have = ImageTexture.create_from_image(Image.create_from_data(im.get_width() / 2, im.get_height() / 2, true, im.get_format(), im.get_data().slice(im.get_mipmap_offset(1))))
	return have


## The same with the picture of the signs that are read from near by, at push buttons.
static func share_near(m: ShaderMaterial, name: String) -> void:
	_near_for = [m, name]
	dress()


## Gives the picture to a material of somebody else's, now and whenever it changes.
static func share(m: ShaderMaterial, name: String) -> void:
	_others.append([weakref(m), name])
	dress()


# ---------------------------------------------------------------- ready made

## A sign out of the manual as a node. `size` in metres where it is not the usual one; `back` for one that is read from both sides.
static func sign_(code: String, size := Vector2.ZERO, dirt_ := 0.0) -> MeshInstance3D:
	return node("%s %s %s" % [code, size, dirt_], func(b: SignBoard) -> void:
		b.dirt = dirt_
		b.face(code, size))


static func sign_mesh(code: String, size := Vector2.ZERO, dirt_ := 0.0) -> ArrayMesh:
	var n := sign_(code, size, dirt_)
	var m: ArrayMesh = n.mesh
	n.free()
	return m


## What `draw` puts on a board, made once for each key.
static func node(key: String, draw: Callable, lit := false) -> MeshInstance3D:
	if not _made.has(key):
		var b := SignBoard.new()
		draw.call(b)
		_made[key] = b.mesh()
	var mi := MeshInstance3D.new()
	mi.mesh = _made[key]
	mi.material_override = material(lit)
	mi.visibility_range_end = REACH
	return mi


## A bare post, or a strap, as a part of a board.
func bar(middle: Vector3, size: Vector3) -> void:
	var h := size / 2.0
	for a in 3:
		for s: float in [1.0, -1.0]:
			var n := Vector3.ZERO
			n[a] = s
			var x := Vector3.ZERO
			x[(a + 1) % 3] = h[(a + 1) % 3]
			var y := Vector3.ZERO
			y[(a + 2) % 3] = h[(a + 2) % 3] * s
			var o := middle + n * h[a]
			_quad(o - x + y, o + x + y, o + x - y, o - x - y, n, BARE)


# ---------------------------------------------------------------- pieces

## The plate of a sign with its face on it. `plate` false leaves out the edges and the bare back.
func face(code: String, size := Vector2.ZERO, plate := true, bolts := true) -> void:
	var f: Dictionary = table().faces[code]
	var s := size if size != Vector2.ZERO else size_of(code)
	var r := cell(code)
	var turn := Transform2D(deg_to_rad(f.get("turn", 0)), Vector2.ZERO)
	var line := PackedVector2Array()
	var uv := PackedVector2Array()
	var e: Array = f.edge
	for i in range(0, e.size(), 2):
		line.append(turn * Vector2((e[i] - 0.5) * s.x, (0.5 - e[i + 1]) * s.y))
		uv.append(r.position + Vector2(e[i], e[i + 1]) * r.size)
	_plate(line, uv, Color.BLACK, Color.WHITE, plate, false)
	if bolts and plate:
		var tall := 0.0
		for p in line:
			tall = maxf(tall, p.y)
		_bolts(tall - minf(0.045 if not f.has("turn") else 0.09, tall * 0.25))


## A flagger's paddle `wide` across: STOP along -Z, SLOW along +Z.
func paddle(wide: float, dirt_ := 0.0) -> void:
	dirt = dirt_
	face("W20-8", Vector2(wide, wide), true, false)
	at = at * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -LIFT - THICK))
	face("R1-1", Vector2(wide, wide), false)


## Two bolt heads on the middle line, where the post is.
func _bolts(up: float) -> void:
	for y: float in [up, -up]:
		var q := []
		for i in 4:
			q.append(Vector3(0, y, THICK + 0.004) + Vector3(cos(i * PI / 2.0 + 0.4), sin(i * PI / 2.0 + 0.4), 0) * 0.0085)
		_quad(q[1], q[0], q[3], q[2], Vector3(0, 0, 1), Color(0.70, 0.71, 0.72, 0.5))


## A plate of one color with round corners and a border along its edge, w x h. `both` for one lettered on both sides.
func panel(w: float, h: float, color: Color, border := Color.TRANSPARENT, wide := 0.0095, radius := 0.038, both := false) -> void:
	var out := _rounded(w, h, radius)
	_plate(out, PackedVector2Array(), border if border.a > 0.0 else color, border if border.a > 0.0 else color, true, both)
	if border.a > 0.0:
		var inner := _rounded(w - 2.0 * wide, h - 2.0 * wide, maxf(radius - wide, 0.002))
		for back: bool in ([false, true] if both else [false]):
			_flat(inner, PackedVector2Array(), color, color, THICK + LIFT, back)


## A patch of one color on a board, its middle at `p`; `layer` counts from the plate up.
func patch(p: Vector2, size: Vector2, color: Color, layer := 2, back := false, radius := 0.0) -> void:
	var l := _rounded(size.x, size.y, radius) if radius > 0.0 else PackedVector2Array([Vector2(size.x, size.y) / 2.0, Vector2(-size.x, size.y) / 2.0, Vector2(-size.x, -size.y) / 2.0, Vector2(size.x, -size.y) / 2.0])
	_flat(Transform2D(0.0, p) * l, PackedVector2Array(), color, color, THICK + LIFT * layer, back)


## How wide a line is, for capitals one high.
static func width(t: String, series := "D") -> float:
	var l: Dictionary = table().letters[series]
	var w := 0.0
	for ch in t:
		w += l[ch][2] if l.has(ch) else 0.6
	return w


## The widest letters in which a line fits: D, then C, then B, as a sign shop would. Never squeezed until B is too wide too.
static func fitting(t: String, cap: float, most: float) -> String:
	for s: String in ["D", "C"]:
		if width(t, s) * cap <= most:
			return s
	return "B"


## A line of words on `ground`, with capitals `cap` tall and their middle at `p`. With `most`, narrower letters where it is too long.
func words(t: String, cap: float, p: Vector2, ink: Color, ground: Color, most := 0.0, series := "D", back := false, layer := 2) -> void:
	if most > 0.0 and width(t, series) * cap > most:
		series = fitting(t, cap, most) if series == "D" else "B"
	var w := width(t, series) * cap
	var k := minf(1.0, most / w) if most > 0.0 else 1.0
	run(t, cap, Vector2(p.x - w * k / 2.0, p.y - cap / 2.0), ink, ground, series, back, layer, k)


## The same from the left end of its foot. Returns where it ends.
func run(t: String, cap: float, from: Vector2, ink: Color, ground: Color, series := "D", back := false, layer := 2, squeeze := 1.0) -> float:
	var g := table()
	var l: Dictionary = g.letters[series]
	var x := from.x
	var tall: float = g.tall
	var over: float = g.line[0]
	var under: float = g.line[1]
	var size := Vector2(g.size[0], g.size[1])
	for ch in t:
		if not l.has(ch):
			x += 0.6 * cap * squeeze
			continue
		var q: Array = l[ch]
		var wide: float = q[2] * cap * squeeze
		if ch != " ":
			var a := Vector2(q[0], q[1]) / size
			var b := a + Vector2(q[2] * tall, (1.0 + over + under) * tall) / size
			_stamp(Vector2(x, from.y + cap * (1.0 + over)), Vector2(x + wide, from.y - cap * under), a, b, ink, ground, THICK + LIFT * layer, back)
		x += wide
	return x


## The bus of the manual, `w` wide about `p`.
func bus(p: Vector2, w: float, ink: Color, ground: Color, back := false, layer := 2) -> void:
	var g := table()
	var q: Array = g.bus
	var size := Vector2(g.size[0], g.size[1])
	var h := Vector2(w, w * q[3] / q[2]) / 2.0
	_stamp(p + Vector2(-h.x, h.y), p + Vector2(h.x, -h.y), Vector2(q[0], q[1]) / size, Vector2(q[0] + q[2], q[1] + q[3]) / size, ink, ground, THICK + LIFT * layer, back)


# ---------------------------------------------------------------- triangles

func _stamp(a: Vector2, b: Vector2, u0: Vector2, u1: Vector2, ink: Color, ground: Color, z: float, back: bool) -> void:
	var s := -1.0 if back else 1.0
	_quad(Vector3(a.x * s, a.y, z * s), Vector3(b.x * s, a.y, z * s), Vector3(b.x * s, b.y, z * s), Vector3(a.x * s, b.y, z * s), Vector3(0, 0, s), ground, ink, [u0, Vector2(u1.x, u0.y), u1, Vector2(u0.x, u1.y)])


## Four corners clockwise as they are seen.
func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, ground: Color, ink := Color.TRANSPARENT, uv := []) -> void:
	var p := [a, b, c, d]
	for i: int in [0, 1, 2, 0, 2, 3]:
		_corner(p[i], n, uv[i] if uv else Vector2.ZERO, ground, ink if ink.a > 0.0 else ground)


func _corner(p: Vector3, n: Vector3, uv: Vector2, ground: Color, ink: Color) -> void:
	_v.append(at * p)
	_n.append(at.basis * n)
	_u.append(uv)
	_c.append(ground)
	_k.append_array([ink.r8, ink.g8, ink.b8, roundi(dirt * 255.0)])


## A flat shape that bulges nowhere inward, counterclockwise as it is seen from the front.
func _flat(l: PackedVector2Array, uv: PackedVector2Array, ground: Color, ink: Color, z: float, back: bool) -> void:
	var s := -1.0 if back else 1.0
	var n := Vector3(0, 0, s)
	# In a fan from corner to corner by halves, for no long splinters.
	var todo := [[0, l.size() - 1]]
	while todo:
		var q: Array = todo.pop_back()
		if q[1] - q[0] < 2:
			continue
		var m: int = (q[0] + q[1]) / 2
		for i: int in [q[0], q[1], m]:
			_corner(Vector3(l[i].x * s, l[i].y, z * s), n, uv[i] if uv else Vector2.ZERO, ground, ink)
		todo.append([q[0], m])
		todo.append([m, q[1]])


func _plate(l: PackedVector2Array, uv: PackedVector2Array, ground: Color, ink: Color, solid: bool, both: bool) -> void:
	if not _ccw(l):
		l = l.duplicate()
		l.reverse()
		uv = uv.duplicate()
		uv.reverse()
	_flat(l, uv, ground, ink, THICK, false)
	if both:
		_flat(l, uv, ground, ink, THICK, true)
	if not solid:
		return
	if not both:
		var turned := PackedVector2Array()
		for p in l:
			turned.append(Vector2(-p.x, p.y))
		turned.reverse()
		_flat(turned, PackedVector2Array(), BARE, BARE, THICK, true)
	for i in l.size():
		var a := l[i]
		var b := l[(i + 1) % l.size()]
		var o := (b - a).orthogonal().normalized()
		_quad(Vector3(b.x, b.y, -THICK), Vector3(a.x, a.y, -THICK), Vector3(a.x, a.y, THICK), Vector3(b.x, b.y, THICK), Vector3(o.x, o.y, 0) * (1.0 if o.dot(b) > 0.0 else -1.0), BARE)


## Moves what is on it out to both sides, for the faces of a box.
func deepen(by: float) -> void:
	for i in _v.size():
		_v[i] += _n[i] * by


static func _ccw(l: PackedVector2Array) -> bool:
	var a := 0.0
	for i in l.size():
		a += l[i].cross(l[(i + 1) % l.size()])
	return a > 0.0


static func _rounded(w: float, h: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 4:
		var m := Vector2((w / 2.0 - r) * (1.0 if i in [0, 3] else -1.0), (h / 2.0 - r) * (1.0 if i < 2 else -1.0))
		for k in 4:
			out.append(m + Vector2.from_angle((i + k / 3.0) * PI / 2.0) * r)
	return out


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TEX_UV] = _u
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_CUSTOM0] = _k
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
