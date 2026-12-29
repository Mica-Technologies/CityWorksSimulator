class_name Solid
extends RefCounted
## Builds one mesh out of rounded boxes, tubes, turned shapes and cut plates. Every corner carries its own colour,
## roughness and metal, so a whole truck part is one surface with one material (shaders/dpw.gdshader).

## Colour, roughness, metal, how much dirt it takes.
const STUFF := {
	"white": ["d9d9d4", 0.34, 0.0, 0.8], "green": ["1e5a34", 0.36, 0.0, 0.9], "blue": ["1c4a7c", 0.36, 0.0, 0.9], "tan": ["c98a1e", 0.40, 0.0, 0.9],
	"cream": ["b9a980", 0.55, 0.0, 1.0], "black": ["17171a", 0.60, 0.0, 0.7], "rubber": ["19191a", 0.93, 0.0, 0.9], "trim": ["26272a", 0.70, 0.0, 0.6],
	"frame": ["202226", 0.62, 0.1, 1.0], "steel": ["8d9194", 0.42, 0.75, 0.8], "worn": ["77736b", 0.46, 0.65, 1.0], "chrome": ["d6d9dc", 0.14, 0.95, 0.4],
	"mirror": ["8fa0ad", 0.10, 2.0, 0.0],     # more than all metal: a looking glass, see the shader
	"rod": ["e2e4e6", 0.10, 0.95, 0.1], "rim": ["b9bcbf", 0.34, 0.6, 0.9], "yellow": ["e3a90f", 0.45, 0.0, 0.7], "red": ["b01714", 0.40, 0.0, 0.5],
	"orange": ["e0560c", 0.45, 0.0, 0.6], "seat": ["44464b", 0.90, 0.0, 0.3], "dash": ["56585c", 0.80, 0.0, 0.3], "liner": ["85878a", 0.90, 0.0, 0.3],
	"lens": ["e8eaea", 0.10, 0.2, 0.2], "hose": ["101012", 0.55, 0.0, 0.5], "decal": ["ececea", 0.40, 0.0, 0.6], "screen": ["07090c", 0.12, 0.0, 0.0],
	"concrete": ["8b8984", 0.94, 0.0, 1.0], "slab": ["6d6b66", 0.92, 0.0, 1.0], "siding": ["97a19f", 0.50, 0.25, 0.7], "roof": ["5b6163", 0.55, 0.3, 0.7],
	"grey": ["6c7074", 0.55, 0.1, 0.7], "copper": ["a4642f", 0.35, 0.8, 0.3],
}

static var _mat: ShaderMaterial
static var _glass: ShaderMaterial
var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var at := Transform3D.IDENTITY
var _c := Color.WHITE
var _u := Vector2.ZERO
var _last := ""


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/dpw.gdshader")
	return _mat


static func glass() -> ShaderMaterial:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = load("res://shaders/dpw_glass.gdshader")
	return _glass


## A name from STUFF, or "#rrggbb" with ":roughness:metal:dirt" after it as wanted.
func use(what: String) -> void:
	if what == _last:
		return
	_last = what
	var s: Array
	if what.begins_with("#"):
		var q := what.substr(1).split(":")
		s = [q[0], float(q[1]) if q.size() > 1 else 0.6, float(q[2]) if q.size() > 2 else 0.0, float(q[3]) if q.size() > 3 else 0.6]
	else:
		s = STUFF[what]
	_c = Color.html(s[0]).srgb_to_linear()
	# White paint in the sun is bright enough without being pure white.
	_c = Color(_c.r * (1.0 - 0.34 * _c.r), _c.g * (1.0 - 0.34 * _c.g), _c.b * (1.0 - 0.34 * _c.b), s[1])
	_u = Vector2(s[2], s[3])


func tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3) -> void:
	a = at * a
	b = at * b
	d = at * d
	na = (at.basis * na).normalized()
	nb = (at.basis * nb).normalized()
	nd = (at.basis * nd).normalized()
	var x := (b - a).cross(d - a)
	if x.length_squared() < 1e-14:
		return
	var flip := x.dot(na + nb + nd) > 0.0
	v.append(a)
	v.append(d if flip else b)
	v.append(b if flip else d)
	n.append(na)
	n.append(nd if flip else nb)
	n.append(nb if flip else nd)
	for i in 3:
		c.append(_c)
		u.append(_u)


func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, out: Vector3) -> void:
	tri(a, b, d, out, out, out)
	tri(a, d, e, out, out, out)


func quad4(p: Array, q: Array) -> void:
	tri(p[0], p[1], p[2], q[0], q[1], q[2])
	tri(p[0], p[2], p[3], q[0], q[2], q[3])


## A box with its edges rounded by `r`, cut into `div` along each side so that it can bend; `warp` moves its corners.
func box(mid: Variant, half: Vector3, what: String, r := 0.012, div := 1, warp := Callable()) -> void:
	use(what)
	var was := at
	if mid is Transform3D:
		at = at * (mid as Transform3D)
	else:
		at = at * Transform3D(Basis.IDENTITY, mid as Vector3)
	r = minf(r, minf(half.x, minf(half.y, half.z)) * 0.98)
	var lines := []
	for k in 3:
		var h := half[k]
		var l := PackedFloat32Array()
		if r > 0.0:
			l.append_array([-h, -h + r * 0.42, -h + r] if div > 1 or r > 0.045 else [-h, -h + r])
			for i in range(1, div):
				l.append(lerpf(-h + r, h - r, float(i) / div))
			l.append_array([h - r, h - r * 0.42, h] if div > 1 or r > 0.045 else [h - r, h])
		else:
			for i in div + 1:
				l.append(lerpf(-h, h, float(i) / div))
		lines.append(l)
	var core := half - Vector3(r, r, r)
	for k in 3:
		var a := (k + 1) % 3
		var b := (k + 2) % 3
		for s: float in [-1.0, 1.0]:
			var la: PackedFloat32Array = lines[a]
			var lb: PackedFloat32Array = lines[b]
			var across := lb.size()
			var ps := PackedVector3Array()
			var ms := PackedVector3Array()
			for i in la.size():
				for j in across:
					var p := Vector3.ZERO
					p[k] = s * half[k]
					p[a] = la[i]
					p[b] = lb[j]
					var m := Vector3.ZERO
					m[k] = s
					if r > 0.0:
						var inner := p.clamp(-core, core)
						m = (p - inner).normalized()
						p = inner + m * r
					if warp.is_valid():
						var t := m.cross(Vector3.UP if absf(m.y) < 0.9 else Vector3.RIGHT).normalized()
						var o := m.cross(t)
						var w: Vector3 = warp.call(p)
						var wt: Vector3 = (warp.call(p + t * 0.004) as Vector3) - w
						var wo: Vector3 = (warp.call(p + o * 0.004) as Vector3) - w
						var nn := wt.cross(wo)
						m = (nn if nn.dot(m) > 0.0 else -nn).normalized() if nn.length_squared() > 1e-16 else m
						p = w
					ps.append(p)
					ms.append(m)
			for i in la.size() - 1:
				for j in across - 1:
					var e := i * across + j
					var f := e + across
					tri(ps[e], ps[f], ps[f + 1], ms[e], ms[f], ms[f + 1])
					tri(ps[e], ps[f + 1], ps[e + 1], ms[e], ms[f + 1], ms[e + 1])
	at = was


## From one corner to the opposite one.
func span(lo: Vector3, hi: Vector3, what: String, r := 0.012, div := 1) -> void:
	box((lo + hi) / 2.0, (hi - lo).abs() / 2.0, what, r, div)


## A round tube through points, with a radius at each (or one for all).
func tube(pts: Array, rs: Variant, what: String, sides := 12, caps := true) -> void:
	use(what)
	var rings: Array[PackedVector3Array] = []
	var norms: Array[PackedVector3Array] = []
	var before := Vector3.ZERO
	for i in pts.size():
		var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
		if before != Vector3.ZERO:
			var s2 := (before - d * before.dot(d))
			if s2.length() > 0.1:
				side = s2.normalized()
		before = side
		var up := side.cross(d)
		var r: float = rs[i] if rs is Array else rs
		var ring := PackedVector3Array()
		var nn := PackedVector3Array()
		var mid: Vector3 = pts[i]
		for k in sides:
			var a := TAU * k / sides
			var o := side * cos(a) + up * sin(a)
			ring.append(mid + o * r)
			nn.append(o)
		rings.append(ring)
		norms.append(nn)
		if caps and (i == 0 or i == pts.size() - 1) and r > 0.0:
			var e := -d if i == 0 else d
			for k in range(1, sides - 1):
				tri(ring[0], ring[k], ring[k + 1], e, e, e)
	for i in rings.size() - 1:
		var p := rings[i]
		var q := rings[i + 1]
		var np := norms[i]
		var nq := norms[i + 1]
		for k in sides:
			var m := (k + 1) % sides
			tri(p[k], p[m], q[m], np[k], np[m], nq[m])
			tri(p[k], q[m], q[k], np[k], nq[m], nq[k])


func rod(a: Vector3, b: Vector3, r: float, what: String, sides := 12) -> void:
	tube([a, b], r, what, sides)


## A shape turned round an axis through `mid`: points of [distance out, place along].
func turned(mid: Vector3, axis: Vector3, line: Array, what: String, sides := 24, sharp := false) -> void:
	use(what)
	var s := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var o := axis.cross(s).normalized()
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var along := (b - a).normalized()
		var na := Vector2(along.y, -along.x)
		var pa := na
		var pb := na
		if not sharp:
			if i > 0 and ((a - (line[i - 1] as Vector2)).normalized()).dot(along) > 0.7:
				var l2 := (a - (line[i - 1] as Vector2)).normalized()
				pa = (na + Vector2(l2.y, -l2.x)).normalized()
			if i < line.size() - 2 and (((line[i + 2] as Vector2) - b).normalized()).dot(along) > 0.7:
				var l3 := ((line[i + 2] as Vector2) - b).normalized()
				pb = (na + Vector2(l3.y, -l3.x)).normalized()
		for k in sides:
			var d0 := s * cos(TAU * k / sides) + o * sin(TAU * k / sides)
			var d1 := s * cos(TAU * (k + 1) / sides) + o * sin(TAU * (k + 1) / sides)
			var p := mid + d0 * a.x + axis * a.y
			var q := mid + d1 * b.x + axis * b.y
			var np := d0 * pa.x + axis * pa.y
			var nq := d1 * pb.x + axis * pb.y
			tri(p, mid + d1 * a.x + axis * a.y, q, np, d1 * pa.x + axis * pa.y, nq)
			tri(p, q, mid + d0 * b.x + axis * b.y, np, nq, d0 * pb.x + axis * pb.y)


## A plate cut to an outline in the (z, y) plane, from x0 to x1.
func plate(line: PackedVector2Array, x0: float, x1: float, what: String) -> void:
	_cut(line, func(p: Vector2, k: float) -> Vector3: return Vector3(lerpf(x0, x1, k), p.y, p.x), Vector3.RIGHT * signf(x1 - x0), what)


## A plate cut to an outline in the (x, y) plane, from z0 to z1.
func wall(line: PackedVector2Array, z0: float, z1: float, what: String) -> void:
	_cut(line, func(p: Vector2, k: float) -> Vector3: return Vector3(p.x, p.y, lerpf(z0, z1, k)), Vector3.BACK * signf(z1 - z0), what)


func _cut(line: PackedVector2Array, put: Callable, out: Vector3, what: String) -> void:
	use(what)
	var t := Geometry2D.triangulate_polygon(line)
	for i in range(0, t.size(), 3):
		for k: float in [0.0, 1.0]:
			var e := out if k > 0.5 else -out
			tri(put.call(line[t[i]], k), put.call(line[t[i + 1]], k), put.call(line[t[i + 2]], k), e, e, e)
	var turn := -1.0 if ccw(line) else 1.0
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var d := (b - a).normalized()
		var m := Vector2(-d.y, d.x) * turn
		var z: Vector3 = put.call(Vector2.ZERO, 0.0)
		var e: Vector3 = (put.call(m, 0.0) as Vector3) - z
		quad(put.call(a, 0.0), put.call(b, 0.0), put.call(b, 1.0), put.call(a, 1.0), e)


## A skin over an outline in (x, y) drawn along z; `inside` turns it to face in. The line need not be closed.
func skin(line: PackedVector2Array, z0: float, z1: float, what: String, inside := false, open := false, grow := 0.0) -> void:
	use(what)
	var cw := not ccw(line)
	var m := line.size()
	var nn := PackedVector2Array()
	for i in m - (1 if open else 0):
		var d := (line[(i + 1) % m] - line[i]).normalized()
		nn.append(Vector2(-d.y, d.x) * (1.0 if cw else -1.0))
	for i in nn.size():
		var a := line[i] + nn[i] * grow
		var b := line[(i + 1) % m] + nn[i] * grow
		var na := nn[i]
		var nb := nn[i]
		var p := i - 1 if i > 0 else (nn.size() - 1 if not open else i)
		var q := i + 1 if i < nn.size() - 1 else (0 if not open else i)
		if nn[p].dot(na) > 0.55:
			na = (na + nn[p]).normalized()
		if nn[q].dot(nb) > 0.55:
			nb = (nb + nn[q]).normalized()
		var s := -1.0 if inside else 1.0
		quad4([Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1)],
			[Vector3(na.x, na.y, 0) * s, Vector3(nb.x, nb.y, 0) * s, Vector3(nb.x, nb.y, 0) * s, Vector3(na.x, na.y, 0) * s])


## Whether an outline runs against the clock, with y up.
static func ccw(line: PackedVector2Array) -> bool:
	var a := 0.0
	for i in line.size():
		a += line[i].cross(line[(i + 1) % line.size()])
	return a > 0.0


## A bent sheet: a line in (z, y) with a thickness, across from x0 to x1.
func sheet(line: Array, x0: float, x1: float, thick: float, what: String) -> void:
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for i in line.size():
		var d := ((line[mini(i + 1, line.size() - 1)] as Vector2) - (line[maxi(i - 1, 0)] as Vector2)).normalized()
		var m := Vector2(-d.y, d.x) * thick / 2.0
		a.append((line[i] as Vector2) + m)
		b.append((line[i] as Vector2) - m)
	b.reverse()
	a.append_array(b)
	plate(a, x0, x1, what)


func mesh(mat: Material = null) -> ArrayMesh:
	var m := ArrayMesh.new()
	if v.is_empty():
		return m
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat if mat else material())
	return m


## The same with what `bands` has as a second surface, of reflective sheeting: what stands in a road is seen by it at night.
func banded(bands: Solid) -> ArrayMesh:
	var m := mesh()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = bands.v
	a[Mesh.ARRAY_NORMAL] = bands.n
	a[Mesh.ARRAY_TEX_UV] = bands.u
	var l := PackedColorArray()
	for q in bands.c:
		l.append(Color(q.linear_to_srgb(), 1.0))
	a[Mesh.ARRAY_COLOR] = l
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(m.get_surface_count() - 1, SignBoard.sheeting())
	return m


func node(parent: Node3D, dirt := 0.35, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(mat)
	parent.add_child(mi)
	if mat == null:
		mi.set_instance_shader_parameter("dirt", dirt)
	return mi


## A rounded outline: half width, bottom, top, corner radius, and how far the sides bow out.
static func rounded(w: float, y0: float, y1: float, r: float, bow := 0.0, steps := 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: Array in [[1.0, y1, 0.0], [-1.0, y1, 0.25], [-1.0, y0, 0.5], [1.0, y0, 0.75]]:
		var cx: float = q[0] * (w - r)
		var cy: float = q[1] + (-r if q[1] == y1 else r)
		for i in steps + 1:
			var a := TAU * (float(q[2]) + 0.25 * i / steps)
			out.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
		if bow > 0.0 and (q[2] == 0.25 or q[2] == 0.75):
			var up: bool = q[2] == 0.75
			for i in range(1, 6):
				var t := i / 6.0
				out.append(Vector2(float(q[0]) * (w + bow * sin(PI * t)), lerpf(y0 + r, y1 - r, t) if up else lerpf(y1 - r, y0 + r, t)))
	return out
