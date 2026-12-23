class_name MetroKit
extends RefCounted
## Shapes for the metro's trains and gear, in the same paint as its stations (shaders/metro.gdshader): each face has a colour, what it
## is made of, and the light of the lamps on it.

enum { PAINT, TILE, CONCRETE, LAMP, METAL, STONES, DOMES, FLOOR }

var v := PackedVector3Array()
var n := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()
var at := Transform3D.IDENTITY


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
	for i: int in [0, 1, 2, 0, 2, 3]:
		idx.append(k + i)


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
		quad(a + p, b + p, b + q, a + q, col, what, lit, p + q)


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
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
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
