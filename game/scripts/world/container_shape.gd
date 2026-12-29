class_name ContainerShape
extends RefCounted
## The shapes of a shipping container, about the middle of its foot, its doors toward -Z. One mesh serves every size: it is made
## 40 ft long and 8 ft 6 in high, and the shader (container.gdshader) moves its ends in and its top up for the others, so that a
## yard full of different ones is still one draw. What is painted on it, from the folds of its walls when far off to the numbers
## on its doors, is the shader's as well.
##
## CLOSE has real folds, castings, lock rods and hinges, for the few within reach. PLAIN has the frame and the rods. FAR is a box.

enum {FRAME, SIDE, FRONT, DOOR, ROOF, ROD, RUBBER, DARK}
enum {FAR, PLAIN, CLOSE}

const HALF := 6.096                  # half of 40 ft
const WIDE := 1.219
const HIGH := 2.591
const FOLD := 0.278                  # from one fold of the side to the next
const DEEP := 0.036
const POST := 0.17                   # how wide the corner posts are, seen from the side
const SILL := 0.16
const HEAD := 0.075
const DOORS := 0.44                  # from one fold of the doors to the next
const DOOR_FOOT := 0.17              # where the leaves begin, and how far under the top they end
const DOOR_TOP := 0.13

static var _made := {}
static var _mat: ShaderMaterial

var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()      # what it is; whether the shader has to draw the frame and the folds (0.75), and the rods too (1)
var _uv2 := PackedVector2Array()     # which end it goes with (-1, 1, or 2 for a fold that a short one has no room for), and how much of the height
var _ix := PackedInt32Array()
var _drawn := 0.0
var _end := 9.0                      # 9: each corner goes with the end it is near


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/container.gdshader")
		_mat.set_shader_parameter("letters", load("res://textures/containers.png"))
	return _mat


static func of(level: int) -> ArrayMesh:
	if not _made.has(level):
		var s := ContainerShape.new()
		match level:
			FAR:
				s._drawn = 1.0
				s._box(Vector3(-WIDE, 0, -HALF), Vector3(WIDE, HIGH, HALF), SIDE, "u", [DOOR, FRONT, ROOF])
			PLAIN:
				s._plain()
			CLOSE:
				s._close()
		_made[level] = s._mesh()
	return _made[level]


## The posts at the corners and the rails between them, with the walls set back behind.
func _frame(back: float) -> void:
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var a := Vector3(x * WIDE, 0, z * HALF)
			var b := Vector3(x * (WIDE - 0.11), HIGH, z * (HALF - POST))
			# Outside, and the two faces that look at the walls.
			_face([Vector3(a.x, 0, a.z), Vector3(a.x, 0, b.z), Vector3(a.x, HIGH, b.z), Vector3(a.x, HIGH, a.z)], Vector3(x, 0, 0), FRAME)
			_face([Vector3(a.x, 0, a.z), Vector3(b.x, 0, a.z), Vector3(b.x, HIGH, a.z), Vector3(a.x, HIGH, a.z)], Vector3(0, 0, z), FRAME)
			_face([Vector3(a.x, 0, b.z), Vector3(a.x - x * back, 0, b.z), Vector3(a.x - x * back, HIGH, b.z), Vector3(a.x, HIGH, b.z)], Vector3(0, 0, -z), FRAME)
			_face([Vector3(b.x, 0, a.z), Vector3(b.x, 0, a.z - z * 0.05), Vector3(b.x, HIGH, a.z - z * 0.05), Vector3(b.x, HIGH, a.z)], Vector3(-x, 0, 0), FRAME)
		# Rails along the side.
		var o := x * WIDE
		var i := x * (WIDE - back)
		var e := HALF - POST
		_face([Vector3(o, 0.02, -e), Vector3(o, 0.02, e), Vector3(o, SILL, e), Vector3(o, SILL, -e)], Vector3(x, 0, 0), FRAME)
		_face([Vector3(o, SILL, -e), Vector3(o, SILL, e), Vector3(i, SILL, e), Vector3(i, SILL, -e)], Vector3.UP, FRAME)
		_face([Vector3(o, HIGH - HEAD, -e), Vector3(o, HIGH - HEAD, e), Vector3(o, HIGH - 0.012, e), Vector3(o, HIGH - 0.012, -e)], Vector3(x, 0, 0), FRAME)
		_face([Vector3(o, HIGH - HEAD, -e), Vector3(o, HIGH - HEAD, e), Vector3(i, HIGH - HEAD, e), Vector3(i, HIGH - HEAD, -e)], Vector3.DOWN, FRAME)
	for z: float in [-1.0, 1.0]:
		var o := z * HALF
		var i := z * (HALF - 0.05)
		var e := WIDE - 0.11
		var lo := DOOR_FOOT if z < 0.0 else SILL
		var hi := HIGH - (DOOR_TOP if z < 0.0 else HEAD)
		_face([Vector3(-e, 0.02, o), Vector3(e, 0.02, o), Vector3(e, lo, o), Vector3(-e, lo, o)], Vector3(0, 0, z), FRAME)
		_face([Vector3(-e, lo, o), Vector3(e, lo, o), Vector3(e, lo, i), Vector3(-e, lo, i)], Vector3.UP, FRAME)
		_face([Vector3(-e, hi, o), Vector3(e, hi, o), Vector3(e, HIGH, o), Vector3(-e, HIGH, o)], Vector3(0, 0, z), FRAME)
		_face([Vector3(-e, hi, o), Vector3(e, hi, o), Vector3(e, hi, i), Vector3(-e, hi, i)], Vector3.DOWN, FRAME)


func _roof() -> void:
	# The floor from below, or one could look into one that stands on another, or on a trailer.
	_face([Vector3(-WIDE + 0.01, 0.05, -HALF + 0.03), Vector3(WIDE - 0.01, 0.05, -HALF + 0.03), Vector3(WIDE - 0.01, 0.05, HALF - 0.03), Vector3(-WIDE + 0.01, 0.05, HALF - 0.03)], Vector3.DOWN, DARK)
	_face([Vector3(-WIDE, HIGH - 0.012, -HALF), Vector3(WIDE, HIGH - 0.012, -HALF), Vector3(WIDE, HIGH - 0.012, HALF), Vector3(-WIDE, HIGH - 0.012, HALF)], Vector3.UP, ROOF)


func _plain() -> void:
	_frame(0.03)
	_drawn = 0.75
	var e := HALF - POST
	for x: float in [-1.0, 1.0]:
		var o := x * (WIDE - 0.03)
		_face([Vector3(o, SILL, -e), Vector3(o, SILL, e), Vector3(o, HIGH - HEAD, e), Vector3(o, HIGH - HEAD, -e)], Vector3(x, 0, 0), SIDE)
	var w := WIDE - 0.11
	_face([Vector3(-w, DOOR_FOOT, -HALF + 0.03), Vector3(w, DOOR_FOOT, -HALF + 0.03), Vector3(w, HIGH - DOOR_TOP, -HALF + 0.03), Vector3(-w, HIGH - DOOR_TOP, -HALF + 0.03)], Vector3.FORWARD, DOOR)
	_face([Vector3(-w, SILL, HALF - 0.035), Vector3(w, SILL, HALF - 0.035), Vector3(w, HIGH - HEAD, HALF - 0.035), Vector3(-w, HIGH - HEAD, HALF - 0.035)], Vector3.BACK, FRONT)
	_roof()
	_drawn = 0.0
	for x: float in RODS:
		_rod(x, 3)


## Where the rods are. What is written on the doors has its place between them: the shader keeps to these too.
const RODS: Array[float] = [-0.88, -0.20, 0.20, 0.88]

## A bar from top to bottom that locks a door. Of a thin one only three sides are ever seen.
func _rod(x: float, sides: int) -> void:
	var at := Vector2(x, -HALF - 0.012)
	for i in sides:
		var a0 := PI * (1.0 + float(i) / sides) if sides == 3 else TAU * i / sides
		var a1 := PI * (1.0 + float(i + 1) / sides) if sides == 3 else TAU * (i + 1) / sides
		var r := 0.017
		var q := [Vector2(cos(a0), sin(a0)), Vector2(cos(a1), sin(a1))]
		var from := _p.size()
		for v: Array in [[q[0], 0.06], [q[1], 0.06], [q[1], HIGH - 0.05], [q[0], HIGH - 0.05]]:
			_corner(Vector3(at.x + v[0].x * r, v[1], at.y + v[0].y * r), Vector3(v[0].x, 0, v[0].y), ROD)
		_four(from)


func _close() -> void:
	_frame(DEEP + 0.004)
	_roof()
	_sides()
	_doors()
	# Castings at the corners, a little proud of the posts: cranes and locks take hold of them.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			for y: float in [0.0, HIGH - 0.118]:
				var a := Vector3(x * (WIDE + 0.003), y - (0.004 if y == 0.0 else -0.004), z * (HALF + 0.003))
				var b := Vector3(x * (WIDE - 0.162), y + 0.118 + (0.0 if y == 0.0 else 0.004), z * (HALF - 0.178))
				_box(a.min(b), a.max(b), FRAME, "")


func _sides() -> void:
	# The folds of a side: flat outside, slope, flat inside, slope. A short container has room for the middle ones only.
	const LINE: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.26, 0.0), Vector2(0.5, 1.0), Vector2(0.76, 1.0), Vector2(1.0, 0.0)]
	var n := ceili((HALF - POST) / FOLD)
	_end = 2.0
	for x: float in [-1.0, 1.0]:
		for i in range(-n, n):
			for k in 4:
				_fold(LINE[k], LINE[k + 1], func(v: Vector2, y: float) -> Vector3:
					return Vector3(x * (WIDE - 0.002 - DEEP * v.y), y, (i + v.x) * FOLD), Vector3(x, 0, 0), Vector3(0, 0, 1), FOLD, SIDE, SILL, HIGH - HEAD)
	# The far end is folded more deeply.
	_end = 1.0
	const WAY := 0.2218
	for i in range(-5, 5):
		for k in 4:
			_fold(LINE[k], LINE[k + 1], func(v: Vector2, y: float) -> Vector3:
				return Vector3(clampf((i + v.x) * WAY, -WIDE + 0.11, WIDE - 0.11), y, HALF - 0.004 - 0.045 * v.y), Vector3(0, 0, 1), Vector3(1, 0, 0), WAY * 36.0 / 45.0, FRONT, SILL, HIGH - HEAD)
	_end = 9.0


func _fold(a: Vector2, b: Vector2, at: Callable, out: Vector3, along: Vector3, pitch: float, kind: int, lo: float, hi: float) -> void:
	var tilt := (b.y - a.y) * DEEP / ((b.x - a.x) * pitch)
	var from := _p.size()
	var nn := (out + along * tilt).normalized()
	for q: Array in [[a, lo], [b, lo], [b, hi], [a, hi]]:
		_corner(at.call(q[0], q[1]), nn, kind)
	_four(from)


func _doors() -> void:
	var lo := DOOR_FOOT + 0.012
	var hi := HIGH - DOOR_TOP - 0.012
	var z := -HALF + 0.018
	_end = -1.0
	# What is behind the gap round the leaves: rubber.
	_face([Vector3(-WIDE + 0.11, DOOR_FOOT, z + 0.034), Vector3(WIDE - 0.11, DOOR_FOOT, z + 0.034), Vector3(WIDE - 0.11, HIGH - DOOR_TOP, z + 0.034), Vector3(-WIDE + 0.11, HIGH - DOOR_TOP, z + 0.034)], Vector3.FORWARD, RUBBER)
	for s: float in [-1.0, 1.0]:
		var x0 := s * 0.014
		var x1 := s * (WIDE - 0.126)
		# A frame round the leaf, and between its bars the plate with four deep folds across.
		for q: Array in [[x0, x0 + s * 0.06, lo, hi], [x1 - s * 0.06, x1, lo, hi]]:
			_box(Vector3(minf(q[0], q[1]), q[2], z - 0.006), Vector3(maxf(q[0], q[1]), q[3], z + 0.03), DOOR, "bu")
		var a := x0 + s * 0.06
		var b := x1 - s * 0.06
		var line := [Vector2(lo, 0.0)]
		for i in 5:
			# The leaf with the lettering stays flat where the table of weights is.
			if i == 2 and s < 0.0:
				continue
			var y := middle(i)
			line.append_array([Vector2(y - 0.075, 0.0), Vector2(y - 0.035, 1.0), Vector2(y + 0.035, 1.0), Vector2(y + 0.075, 0.0)])
		line.append(Vector2(hi, 0.0))
		for i in line.size() - 1:
			var u: Vector2 = line[i]
			var v: Vector2 = line[i + 1]
			var nn := Vector3(0, (v.y - u.y) * 0.03 / (v.x - u.x), -1.0).normalized()
			_face([Vector3(a, u.x, z + u.y * 0.03), Vector3(b, u.x, z + u.y * 0.03), Vector3(b, v.x, z + v.y * 0.03), Vector3(a, v.x, z + v.y * 0.03)], nn, DOOR)
		# Four hinges on the post.
		for y: float in [0.34, 0.95, 1.60, 2.24]:
			var x := s * (WIDE - 0.118)
			_box(Vector3(x - 0.028, y - 0.055, -HALF - 0.022), Vector3(x + 0.028, y + 0.055, -HALF + 0.006), FRAME, "bu")
			_box(Vector3(minf(x, x - s * 0.13), y - 0.03, -HALF - 0.008), Vector3(maxf(x, x - s * 0.13), y + 0.03, -HALF + 0.012), FRAME, "bu")
	for x: float in RODS:
		_rod(x, 7)
		# Held to the leaf in three places, and at each end a hook in a keeper on the frame.
		for y: float in [0.42, 1.02, 1.72, 2.20]:
			_box(Vector3(x - 0.045, y - 0.022, -HALF - 0.032), Vector3(x + 0.045, y + 0.022, -HALF + 0.012), ROD, "bu")
		for y: float in [0.095, HIGH - 0.075]:
			_box(Vector3(x - 0.05, y - 0.038, -HALF - 0.026), Vector3(x + 0.05, y + 0.038, -HALF), ROD, "b")
			_box(Vector3(x - 0.026, y - 0.055, -HALF - 0.044), Vector3(x + 0.030, y + 0.055, -HALF - 0.02), ROD, "b")
		# The handle, in its catch.
		var way := signf(x) if absf(x) < 0.5 else -signf(x)
		_box(Vector3(minf(x, x + way * 0.36), 1.105, -HALF - 0.052), Vector3(maxf(x, x + way * 0.36), 1.135, -HALF - 0.038), ROD, "")
		_box(Vector3(x - 0.03, 1.085, -HALF - 0.05), Vector3(x + 0.03, 1.155, -HALF - 0.02), ROD, "b")
		var c := x + way * 0.24
		_box(Vector3(c - 0.035, 1.075, -HALF - 0.060), Vector3(c + 0.035, 1.165, -HALF + 0.012), ROD, "b")
	# The box over the lock.
	_box(Vector3(-0.10, 1.26, -HALF - 0.055), Vector3(0.10, 1.40, -HALF + 0.012), DOOR, "b")
	_end = 9.0


## How high the folds across a door are. The shader has the same.
static func middle(i: int) -> float:
	return 0.42 + i * DOORS


# ---------------------------------------------------------------- how it is put together

func _box(a: Vector3, b: Vector3, kind: int, without: String, ends := []) -> void:
	for q: Array in [["f", Vector3.FORWARD], ["b", Vector3.BACK], ["l", Vector3.LEFT], ["r", Vector3.RIGHT], ["t", Vector3.UP], ["u", Vector3.DOWN]]:
		if q[0] in without:
			continue
		var f: Vector3 = q[1]
		var mid := (a + b) / 2.0
		var h := (b - a) / 2.0
		var u := Vector3(absf(f.y), absf(f.z), absf(f.x))
		var v := f.cross(u)
		var l := []
		for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			l.append(mid + (f + u * s.x + v * s.y) * h)
		var what := kind
		if not ends.is_empty():
			what = ends[0] if q[0] == "f" else (ends[1] if q[0] == "b" else (ends[2] if q[0] == "t" else kind))
		_face(l, f, what)


func _face(l: Array, n: Vector3, kind: int) -> void:
	var from := _p.size()
	for p: Vector3 in l:
		_corner(p, n, kind)
	_four(from)


func _corner(p: Vector3, n: Vector3, kind: int) -> void:
	_p.append(p)
	_n.append(n)
	_uv.append(Vector2(kind, _drawn))
	_uv2.append(Vector2(_end if _end < 9.0 else signf(p.z), 1.0 if p.y > HIGH - 0.3 else 0.0))


## Clockwise from outside, whichever way they came.
func _four(a: int) -> void:
	var out := (_p[a + 1] - _p[a]).cross(_p[a + 2] - _p[a])
	_ix.append_array([a, a + 2, a + 1, a, a + 3, a + 2] if out.dot(_n[a]) > 0.0 else [a, a + 1, a + 2, a, a + 2, a + 3])


func _mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _p
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_TEX_UV] = _uv
	a[Mesh.ARRAY_TEX_UV2] = _uv2
	a[Mesh.ARRAY_INDEX] = _ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, material())
	m.custom_aabb = AABB(Vector3(-WIDE - 0.02, -0.02, -HALF - 0.08), Vector3(WIDE * 2 + 0.04, HIGH + 0.35, HALF * 2 + 0.1))
	return m
