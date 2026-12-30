class_name BreakUp
extends MeshInstance3D
## Pavement under a jackhammer: `broken` goes from 0, when nothing of it is to be seen, to 1, when all of it lies in pieces.
## It goes on in one mesh and one draw, whatever has broken: the shader moves the pieces.

const SHADES := {"asphalt": [Color(0.27, 0.27, 0.275), 1.0, 0.05], "concrete": [Color(0.60, 0.59, 0.56), 0.6, 0.075]}

var half := Vector2(0.8, 1.1)
var round_ := false
var stuff := "asphalt"
var from := Vector2(9, 9):           # it breaks from there on: where whoever does it stands
	set(v):
		if v != from:
			from = v
			if is_inside_tree():
				_build()
var broken := 0.0:
	set(v):
		broken = v
		if is_inside_tree():
			set_instance_shader_parameter("broken", v)
var _mids := PackedVector2Array()    # of the pieces, in the order in which they break

static var _mats := {}


static func make(half_: Vector2, what := "asphalt", is_round := false) -> BreakUp:
	var b := BreakUp.new()
	b.half = half_
	b.stuff = what
	b.round_ = is_round
	return b


func _ready() -> void:
	add_to_group("break_up")
	if not _mats.has(stuff):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/break_up.gdshader")
		m.set_shader_parameter("stuff", SHADES[stuff][0])
		m.set_shader_parameter("stones", SHADES[stuff][1])
		_mats[stuff] = m
	material_override = _mats[stuff]
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 60.0
	_build()


## Somebody begins on it from there.
func begin(at: Vector3) -> void:
	if broken <= 0.0:
		var p := to_local(at)
		from = Vector2(snappedf(p.x, 0.1), snappedf(p.z, 0.1))


## Where the chisel stands when that much of it is broken, in the world.
func place(k: float) -> Vector3:
	var p := _mids[clampi(int(k * _mids.size()), 0, _mids.size() - 1)]
	return to_global(Vector3(p.x, 0, p.y))


func _cells(dice: RandomNumberGenerator) -> Array:
	var out := []
	if round_:
		var rings := []
		for q: Array in [[0.40, 6], [0.72, 6], [1.0, 12]]:
			var l := PackedVector2Array()
			for k: int in q[1]:
				var a := TAU * (k + (dice.randf_range(-0.22, 0.22) if q[0] < 1.0 else 0.0)) / float(q[1])
				l.append(Vector2(cos(a), sin(a)) * half * (float(q[0]) * (dice.randf_range(0.86, 1.10) if q[0] < 1.0 else 1.0)))
			rings.append(l)
		for k in 6:
			var j := (k + 1) % 6
			out.append(PackedVector2Array([Vector2.ZERO, rings[0][k], rings[0][j]]))
			out.append(PackedVector2Array([rings[0][k], rings[1][k], rings[1][j], rings[0][j]]))
			var mid: Vector2 = (rings[1][k] as Vector2).lerp(rings[1][j], 0.5)
			out.append(PackedVector2Array([rings[1][k], rings[2][k * 2], rings[2][k * 2 + 1], mid]))
			out.append(PackedVector2Array([mid, rings[2][k * 2 + 1], rings[2][(k * 2 + 2) % 12], rings[1][j]]))
		return out
	var nx := maxi(2, roundi(half.x * 2.0 / 0.25))
	var nz := maxi(2, roundi(half.y * 2.0 / 0.27))
	var p := {}
	for i in nx + 1:
		for j in nz + 1:
			var way := Vector2(0.0 if i in [0, nx] else dice.randf_range(-0.085, 0.085), 0.0 if j in [0, nz] else dice.randf_range(-0.09, 0.09))
			p[Vector2i(i, j)] = Vector2(lerpf(-half.x, half.x, float(i) / nx), lerpf(-half.y, half.y, float(j) / nz)) + way
	for i in nx:
		for j in nz:
			var a: Vector2 = p[Vector2i(i, j)]
			var b: Vector2 = p[Vector2i(i + 1, j)]
			var c: Vector2 = p[Vector2i(i + 1, j + 1)]
			var d: Vector2 = p[Vector2i(i, j + 1)]
			if dice.randf() < 0.3:
				out.append(PackedVector2Array([a, b, c]))
				out.append(PackedVector2Array([a, c, d]))
			else:
				out.append(PackedVector2Array([a, b, c, d]))
	return out


static func _at(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _build() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	var cells := _cells(dice)
	var line := []
	for q: PackedVector2Array in cells:
		var mid := Vector2.ZERO
		for v in q:
			mid += v / q.size()
		line.append([mid.distance_to(from) + dice.randf_range(0.0, 0.32), mid, q, dice.randf()])
	line.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_mids.clear()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deep: float = SHADES[stuff][2]
	for n in line.size():
		var mid: Vector2 = line[n][1]
		var q: PackedVector2Array = line[n][2]
		_mids.append(mid)
		st.set_uv(mid)
		st.set_uv2(Vector2((n + 0.6) / float(line.size()) * 0.985, line[n][3]))
		var tri := func(a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
			st.set_normal(out)
			for v: Vector3 in ([a, b, c] if (b - a).cross(c - a).dot(out) < 0.0 else [a, c, b]):
				st.add_vertex(v)
		st.set_color(Color(1, 1, 1, 0))
		for i in range(1, q.size() - 1):
			tri.call(_at(q[0], 0.003), _at(q[i], 0.003), _at(q[i + 1], 0.003), Vector3.UP)
		st.set_color(Color(1, 1, 1, 1))
		var small := PackedVector2Array()
		for v in q:
			small.append(mid + (v - mid) * 0.90)
		for i in range(1, small.size() - 1):
			tri.call(_at(small[0], 0.004), _at(small[i], 0.004), _at(small[i + 1], 0.004), Vector3.UP)
		for i in small.size():
			var a := small[i]
			var b := small[(i + 1) % small.size()]
			var out := Vector3(b.y - a.y, 0, a.x - b.x).normalized()
			if out.dot(Vector3(a.x - mid.x, 0, a.y - mid.y)) < 0.0:
				out = -out
			tri.call(_at(a, 0.004), _at(b, 0.004), _at(b, -deep), out)
			tri.call(_at(a, 0.004), _at(b, -deep), _at(a, -deep), out)
	mesh = st.commit()
	set_instance_shader_parameter("broken", broken)
