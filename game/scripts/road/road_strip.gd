class_name RoadStrip
extends Node3D
## Lines painted by the striper: what they should follow, and what was really put down, wobbles and all. A guide is a
## path with one or two lines beside it, solid or broken. Thickness follows how fast the machine was walked.

const CELL := 0.15
const RATE := 1.05                   # metres a second at which one pass is as thick as it should be
const DRY := 60.0                    # seconds before a tyre may cross it

var pts := PackedVector3Array()
var cum := PackedFloat32Array()
var length := 0.0
var lines: Array = [0.0]             # across, from the path, to the right
var wide := 0.10
var colour := Color(0.73, 0.73, 0.71)
var dash := 0.0                      # painted length of a broken line, 0 for solid
var gap := 0.0
var phase := 0.0                     # where the first of the old dashes begins
var wants := "white"
var thick := PackedFloat32Array()    # by cell along the path
var off_sum := 0.0
var off_n := 0
var stray := 0.0                     # metres of paint where none should be
var wet := 0.0                       # seconds until it is dry
var smeared := false
var _strokes: Array = []             # [[place, right, thickness], …] each unbroken
var _open := []
var _last := NAN
var _since := 0.0                    # since the gun last moved on
var _shown: MeshInstance3D
var _t := 0.0
var _stale := false
static var _mat: ShaderMaterial


static func paint() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/road_paint.gdshader")
	return _mat


static func make(parent: Node3D, path: PackedVector3Array, offs: Array, col: Color, w := 0.10, on := 0.0, off := 0.0) -> RoadStrip:
	var r := RoadStrip.new()
	r.pts = path
	r.lines = offs
	r.colour = col
	r.wide = w
	r.dash = on
	r.gap = off
	r.cum.resize(path.size())
	for i in range(1, path.size()):
		r.cum[i] = r.cum[i - 1] + path[i - 1].distance_to(path[i])
	r.length = r.cum[-1]
	r.thick.resize(ceili(r.length / CELL))
	parent.add_child(r)
	return r


func _ready() -> void:
	_shown = MeshInstance3D.new()
	_shown.mesh = ArrayMesh.new()
	_shown.material_override = paint()
	_shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shown)


func wanted(cell: int) -> bool:
	return dash <= 0.0 or fposmod((cell + 0.5) * CELL - phase, dash + gap) < dash


## Where a point is beside the path: [along, across to the right].
func beside(p: Vector3) -> Array:
	var best := [0.0, 1e9]
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, a.y, p.z), a, Vector3(b.x, a.y, b.z))
		var d := Vector2(p.x - q.x, p.z - q.z)
		if d.length() < absf(best[1]):
			var t := Vector2(b.x - a.x, b.z - a.z).normalized()
			best = [cum[i] + Vector2(q.x - a.x, q.z - a.z).length(), d.length() * (1.0 if Vector2(-t.y, t.x).dot(d) > 0.0 else -1.0)]
	return best


func at(s: float) -> Array:
	for i in pts.size() - 1:
		if s <= cum[i + 1] or i == pts.size() - 2:
			var l := maxf(cum[i + 1] - cum[i], 0.001)
			return [pts[i].lerp(pts[i + 1], clampf((s - cum[i]) / l, 0.0, 1.0)), (pts[i + 1] - pts[i]).normalized()]
	return [pts[0], Vector3.FORWARD]


## The gun is open at `p`, the machine facing along `dir`. Called every step while it sprays; `lift` ends the stroke.
func spray(p: Vector3, dir: Vector3, delta: float) -> void:
	var q := beside(p)
	var s: float = q[0]
	var right := Vector3(-dir.z, 0, dir.x).normalized()
	if _open.is_empty():
		_strokes.append([])
		_open = _strokes[-1]
		_last = s
	var went: float = (_open[-1][0] as Vector3).distance_to(p) if not _open.is_empty() else 0.0
	_since += delta
	if went < 0.03 and not _open.is_empty():
		if _since < 0.12:
			return
		# Standing still with the gun open makes a puddle.
		_open[-1][2] = minf(3.0, float(_open[-1][2]) + delta * 1.4)
		var c0 := clampi(int(s / CELL), 0, thick.size() - 1)
		thick[c0] = minf(4.0, thick[c0] + delta * 1.4)
	else:
		var speed := went / maxf(_since, 0.001)
		var t := clampf(RATE / maxf(speed, 0.05), 0.0, 2.6) if went > 0.0 else 1.0
		_since = 0.0
		_open.append([p, right, t])
		var a := mini(int(minf(_last, s) / CELL), thick.size() - 1)
		var b := mini(int(maxf(_last, s) / CELL), thick.size() - 1)
		for c in range(a, b + 1):
			if absf(q[1]) < 0.16 and wanted(c):
				thick[c] = maxf(thick[c], t)
			elif not (wanted(maxi(0, c - 2)) or wanted(mini(thick.size() - 1, c + 2))) or absf(q[1]) >= 0.16:
				stray += went / float(b - a + 1)
		off_sum += absf(q[1])
		off_n += 1
		_last = s
	wet = DRY
	_stale = true


## The wrong color has been ground off: the line begins again in this one.
func over(col: Color) -> void:
	thick.fill(0.0)
	_strokes.clear()
	_open = []
	off_sum = 0.0
	off_n = 0
	stray = 0.0
	colour = col
	_stale = true


func lift() -> void:
	_open = []


func _process(delta: float) -> void:
	var was := wet
	wet = maxf(0.0, wet - delta)
	_t -= delta
	if _t <= 0.0 and (_stale or (was > 0.0 and int(was / 4.0) != int(wet / 4.0)) or was > 0.0 and wet == 0.0):
		_t = 0.05
		_stale = false
		_draw()


func _draw() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var shine := clampf(wet / DRY * 1.6, 0.0, 1.0)
	for st: Array in _strokes:
		for o: float in lines:
			for i in st.size() - 1:
				var a: Array = st[i]
				var b: Array = st[i + 1]
				var ra: Vector3 = a[1]
				var rb: Vector3 = b[1]
				var pa: Vector3 = a[0] + ra * o + Vector3(0, 0.016, 0)
				var pb: Vector3 = b[0] + rb * o + Vector3(0, 0.016, 0)
				var h := wide / 2.0
				var q := [pa - ra * h, pa + ra * h, pb + rb * h, pb - rb * h]
				for k: int in [0, 1, 2, 0, 2, 3]:
					v.append(q[k])
					n.append(Vector3.UP)
					c.append(colour.srgb_to_linear())
					u.append(Vector2(0, 1.0 if k in [1, 2] else 0.0))
					u2.append(Vector2(minf(1.3, float(a[2] if k < 2 else b[2])), shine))
	var m := _shown.mesh as ArrayMesh
	m.clear_surfaces()
	if v.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = u
	arr[Mesh.ARRAY_TEX_UV2] = u2
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)


# ---------------------------------------------------------------- for the save

func kept() -> Dictionary:
	var all := PackedFloat32Array()
	for st: Array in _strokes:
		all.append(st.size())
		for q: Array in st:
			all.append_array([q[0].x, q[0].y, q[0].z, q[1].x, q[1].z, q[2]])
	var d := Unfinished.props(self, ["thick", "off_sum", "off_n", "stray", "wet", "smeared", "colour", "phase"])
	d.strokes = Unfinished.squeeze(all)
	return d


func keep(d: Dictionary) -> void:
	var all := Unfinished.spread(d.strokes)
	d = d.duplicate()
	d.erase("strokes")
	Unfinished.set_props(self, d)
	_strokes.clear()
	_open = []
	var i := 0
	while i < all.size():
		var st := []
		for k in int(all[i]):
			var o := i + 1 + k * 6
			st.append([Vector3(all[o], all[o + 1], all[o + 2]), Vector3(all[o + 3], 0, all[o + 4]), all[o + 5]])
		_strokes.append(st)
		i += 1 + st.size() * 6
	_stale = true


# ---------------------------------------------------------------- how it stands

func covered() -> float:
	var n := 0
	var got := 0
	for c in thick.size():
		if wanted(c):
			n += 1
			if thick[c] > 0.55:
				got += 1
	return float(got) / maxi(1, n)


## The mean distance off the line, in millimetres.
func wander() -> float:
	return off_sum / maxi(1, off_n) * 1000.0


## The first cell still bare, as metres along; -1 when there is none.
func next_bare() -> float:
	for c in thick.size():
		if wanted(c) and thick[c] <= 0.55:
			return c * CELL
	return -1.0


## Share of the line that is thin or lies in puddles.
func uneven() -> float:
	var n := 0
	var bad := 0
	for c in thick.size():
		if wanted(c) and thick[c] > 0.0:
			n += 1
			if thick[c] < 0.75 or thick[c] > 2.2:
				bad += 1
	return float(bad) / maxi(1, n)


func done() -> bool:
	return covered() > 0.95
