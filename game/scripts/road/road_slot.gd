class_name RoadSlot
extends Node3D
## A line in the road worked from end to end with one tool after another: a chalk line that is sawn, blown out, wired
## and sealed, or a crack that is blown out and sealed. Each stretch of it knows how far it has got.

const CELL := 0.10
const LOOP := ["saw", "blower", "wire", "sealer"]
const CRACK := ["blower", "sealer"]
const SPEED := {"saw": 0.42, "blower": 2.4, "wire": 2.0, "sealer": 1.1}   # metres a second for one pass

var stages: Array = LOOP
var paths: Array = []                # each a PackedVector3Array of cells
var cells: Array = []                # each [place, along, path]
var stage := PackedInt32Array()
var part := PackedFloat32Array()     # how much of the next tool's work is done
var bead := PackedFloat32Array()     # sealant: 1 fills it
var stray := 0.0                     # metres sawn away from the line
var wide := 0.009
var _mesh := ArrayMesh.new()
var _stale := true
var _t := 0.0


## `lines`: paths of places on the road. Each is cut into short cells.
static func make(parent: Node3D, lines: Array, stages_: Array) -> RoadSlot:
	var r := RoadSlot.new()
	r.stages = stages_
	r.wide = 0.009 if stages_ == LOOP else 0.014
	for l: PackedVector3Array in lines:
		var n := r.paths.size()
		r.paths.append(l)
		for i in l.size() - 1:
			var d := l[i].distance_to(l[i + 1])
			var k := maxi(1, roundi(d / CELL))
			for j in k:
				r.cells.append([l[i].lerp(l[i + 1], (j + 0.5) / k), (l[i + 1] - l[i]).normalized(), n, d / k])
	r.stage.resize(r.cells.size())
	r.part.resize(r.cells.size())
	r.bead.resize(r.cells.size())
	parent.add_child(r)
	return r


func _ready() -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/road_slot.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## A tool at `at` for a moment. Returns whether it had anything to do there.
func work(tool: String, at: Vector3, delta: float) -> bool:
	var i := stages.find(tool)
	if i < 0:
		return false
	var r: float = {"saw": 0.16, "blower": 0.34, "wire": 0.40, "sealer": 0.16}[tool]
	var any := false
	var close := 9.0
	for c in cells.size():
		var d := Vector2(cells[c][0].x - at.x, cells[c][0].z - at.z).length()
		close = minf(close, d)
		if d > r:
			continue
		if stage[c] == i:
			any = true
			part[c] += delta * float(SPEED[tool]) / (r * 2.0) * 1.35
			if tool == "sealer":
				bead[c] = part[c]
			if part[c] >= 1.0:
				stage[c] = i + 1
				part[c] = 0.0
			_stale = true
		elif stage[c] == i + 1 and tool == "sealer":
			bead[c] = minf(3.0, bead[c] + delta * 1.1)
			_stale = true
	if tool == "saw" and close > 0.17:
		stray += delta * float(SPEED.saw)
	return any


func _process(delta: float) -> void:
	_t -= delta
	if _stale and _t <= 0.0:
		_t = 0.06
		_stale = false
		_draw()


func _draw() -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var strip := func(k: int, w: float, up: float, col: Color, rough: float, shape: float) -> void:
		var p: Vector3 = cells[k][0] + Vector3(0, up, 0)
		var t: Vector3 = cells[k][1] * (float(cells[k][3]) * 0.52)
		var s := Vector3(-t.z, 0, t.x).normalized()
		var q := [p - t - s * w, p - t + s * w, p + t + s * w, p + t - s * w]
		for i: int in [0, 1, 2, 0, 2, 3]:
			v.append(q[i])
			n.append(s)
			c.append(Color(col.r, col.g, col.b, col.a))
			u.append(Vector2(0, 1.0 if i in [1, 2] else 0.0))
			u2.append(Vector2(rough, shape))
	for k in cells.size():
		var g := stage[k]
		var what: String = stages[g - 1] if g > 0 else ""
		if stages == LOOP:
			if g == 0:
				strip.call(k, 0.014, 0.014, Color(0.80, 0.24, 0.42, 0.85), 0.9, 0.0)
			if what == "saw":
				strip.call(k, 0.075, 0.013, Color(0.30, 0.29, 0.27, 0.55), 0.35, 0.0)
			if g >= 1 and what != "sealer":
				strip.call(k, wide, 0.015, Color(0.004, 0.004, 0.004, 1.0), 0.95, -0.9)
			if what == "wire":
				strip.call(k, 0.0045, 0.017, Color(0.55, 0.045, 0.02, 1.0), 0.4, 0.7)
		elif what != "sealer":
			var j := 0.006 + 0.007 * absf(sin(k * 1.7) + 0.4 * sin(k * 4.1))
			if g == 0:
				strip.call(k, j * 2.3, 0.013, Color(0.10, 0.085, 0.055, 0.7), 0.95, 0.2)
			strip.call(k, j, 0.015, Color(0.006, 0.006, 0.006, 1.0), 0.95, -0.9)
		if what == "sealer":
			strip.call(k, (0.016 if stages == LOOP else 0.030) * clampf(0.75 + bead[k] * 0.35, 0.9, 2.2), 0.018, Color(0.010, 0.010, 0.011, 1.0), 0.13, 0.55)
	_mesh.clear_surfaces()
	if v.is_empty():
		return
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	a[Mesh.ARRAY_TEX_UV2] = u2
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


# ---------------------------------------------------------------- how it stands

## Share of it that has been through a tool.
func through(tool: String) -> float:
	var i := stages.find(tool) + 1
	var n := 0
	for g in stage:
		if g >= i:
			n += 1
	return float(n) / maxi(1, stage.size())


## The nearest place still to be worked by the earliest tool, and that tool: [tool, place] or [].
func next(from: Vector3) -> Array:
	var low := 99
	for g in stage:
		low = mini(low, g)
	if low >= stages.size():
		return []
	var best := 1e9
	var at := Vector3.ZERO
	for k in cells.size():
		if stage[k] == low:
			var d: float = from.distance_to(cells[k][0])
			if d < best:
				best = d
				at = cells[k][0]
	return [stages[low], at]


## Share where the sealant stands proud of the road.
func heaped() -> float:
	var n := 0
	for b in bead:
		if b > 2.1:
			n += 1
	return float(n) / maxi(1, bead.size())


func done() -> bool:
	return through(stages[-1]) > 0.97
