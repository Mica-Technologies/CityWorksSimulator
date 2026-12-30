class_name StopShape
extends RefCounted
## What stands at a bus stop, as it looks from the bench: the shelter with its map of the lines, the bench, the litter bin and
## the post of the flag. The map says where they stand; here is what they look like, in the colors of the city's own bus
## company. A shelter of the Northeast keeps wind and rain out with glass, one of the Southwest is a deep roof and a screen of
## slats. Each has its front to -Z and its foot at 0, and +X is the way the bus goes.
##
## A shelter leaves the end by the bus's front door free, 0.9 m wide and all of its depth, for somebody in a wheelchair. Its
## bench is short for that. Its lamp is worked out in the shader (stop.gdshader): no light of the game's is spent on it.

const KINDS: Array[String] = ["shelter", "bench", "bin"]

const FRAME := "#24292c:0.46:0.25:0.75"
const DARK := "#17191b:0.55:0.0:0.5"
const STEEL := "#9a9ea0:0.38:0.75:0.6"
const PAN := "#c3c6c4:0.60:0.1:0.45"
const SLAT := "#7a5a3c:0.78:0.0:0.7"            # planks of old bottles, colored like wood
const PAPER := "#eef0ea:0.45:-1.0:0.0"          # below zero for metal: it shines at night, see the shader
const INK := "#15191b:0.6:-1.0:0.0"
const LENS := "#f2f6ff:0.30:-2.0:0.0"
const RUST := "#61351f:0.80:0.15:0.8"           # steel that is meant to rust, once
const SAND := "#a59478:0.92:0.0:0.8"
const POWDER := "#2f6d70:0.50:0.1:0.7"

static var _made := {}
static var _mats := {}
static var _nets := {}


static func south(map: Dictionary) -> bool:
	return map.get("style", "") == "southwest"


static func of(kind: String, far := false, map := {}) -> ArrayMesh:
	if map.is_empty():
		map = Maps.here()
	var k := [kind, far, map.get("id", ""), map.get("dir", "")]
	if not _made.has(k):
		var s := FineSolid.new()
		var glass := Solid.new()
		if kind == "shelter":
			if south(map):
				_shade(s, map, far)
			else:
				_glazed(s, glass, map, far)
		else:
			Callable(StopShape, ("_%s_south" if south(map) else "_%s") % kind).call(s)
		var m := s.plain() if far else s.whole()
		if kind == "shelter":
			m.surface_set_material(0, material(south(map)))
			if not glass.v.is_empty():
				var a := []
				a.resize(Mesh.ARRAY_MAX)
				a[Mesh.ARRAY_VERTEX] = glass.v
				a[Mesh.ARRAY_NORMAL] = glass.n
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
				m.surface_set_material(1, pane())
		_made[k] = m
	return _made[k]


## What of a shelter is solid: [middle, size] of each box, in its own space.
static func walls(south_: bool) -> Array:
	if south_:
		return [[Vector3(0, 1.4, 0.48), Vector3(3.12, 2.8, 0.14)], [Vector3(-0.55, 0.45, 0.18), Vector3(1.6, 0.9, 0.42)]]
	return [[Vector3(0, 1.2, 0.60), Vector3(3.68, 2.4, 0.10)], [Vector3(-1.80, 1.2, 0.0), Vector3(0.10, 2.4, 1.28)], [Vector3(1.80, 1.2, -0.60), Vector3(0.10, 2.4, 0.10)], [Vector3(-0.72, 0.45, 0.37), Vector3(1.7, 0.9, 0.38)]]


## Steel and paint that a tube under the roof lights after dark: where it hangs is the shader's to know.
static func material(south_: bool) -> ShaderMaterial:
	if not _mats.has(south_):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/stop.gdshader")
		m.set_shader_parameter("lamp", Vector4(2.50, 0.0, 1.35, 2.2) if south_ else Vector4(2.38, -0.08, 1.35, 2.2))
		m.set_shader_parameter("warmth", Color(1.0, 0.86, 0.66) if south_ else Color(0.90, 0.96, 1.0))
		_mats[south_] = m
	return _mats[south_]


static func pane() -> ShaderMaterial:
	if not _mats.has("pane"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/stop_glass.gdshader")
		_mats["pane"] = m
	return _mats["pane"]


## What the bus company wrote down about its lines, read once for each map.
static func lines(map: Dictionary) -> Dictionary:
	var dir := str(map.get("dir", ""))
	if not _nets.has(dir):
		var path := dir.path_join(TransitNet.FILE)
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if dir != "" and FileAccess.file_exists(path) else null
		_nets[dir] = d if d is Dictionary else {}
	return _nets[dir]


static func paint(map: Dictionary, i: int) -> String:
	return str(map.get("livery", {}).get("bus", BusRig.COLORS)[i]).trim_prefix("#")


# ---------------------------------------------------------------- the Northeast

static func _glazed(s: FineSolid, glass: Solid, map: Dictionary, far: bool) -> void:
	var teal := "#%s:0.42:0.0:0.6" % paint(map, 1)
	if far:
		s.level = FineSolid.ALL
		for x: float in [-1.8, 1.8]:
			for z: float in [-0.6, 0.6]:
				s.box(Vector3(x, 1.2, z), Vector3(0.038, 1.25, 0.038), FRAME, 0.0)
		s.span(Vector3(-2.0, 2.41, -0.85), Vector3(2.0, 2.58, 0.75), teal, 0.0)
		s.span(Vector3(-1.76, 0.22, 0.585), Vector3(0.58, 2.2, 0.600), "#8b9ea1:0.10:0.0:0.2", 0.0)
		s.span(Vector3(-1.807, 0.22, -0.56), Vector3(-1.793, 2.2, 0.56), "#8b9ea1:0.10:0.0:0.2", 0.0)
		s.span(Vector3(0.64, 0.62, 0.52), Vector3(1.74, 2.16, 0.605), FRAME, 0.0)
		s.label(Vector3(1.19, 1.39, 0.515), Vector2(0.48, 0.70), PAPER, [])
		s.span(Vector3(-1.6, 0.42, 0.2), Vector3(0.1, 0.47, 0.55), SLAT, 0.0)
		return
	s.thrifty = true
	# Four posts on shoes that are bolted down. They go on into the ground, which is not quite level.
	for x: float in [-1.8, 1.8]:
		for z: float in [-0.6, 0.6]:
			s.span(Vector3(x - 0.038, -0.15, z - 0.038), Vector3(x + 0.038, 2.43, z + 0.038), FRAME, 0.010)
			s.box(Vector3(x, 0.036, z), Vector3(0.085, 0.009, 0.085), FRAME, 0.004)
			for q: Array in [[-1, -1], [-1, 1], [1, -1], [1, 1]]:
				s.bolt(Vector3(x + q[0] * 0.062, 0.045, z + q[1] * 0.062), Vector3.UP, 0.009)
	# Rails between them: along the back, and across the end where the wind comes from.
	for y: float in [0.18, 2.24]:
		s.span(Vector3(-1.765, y - 0.024, 0.576), Vector3(1.765, y + 0.024, 0.624), FRAME, 0.008)
		s.span(Vector3(-1.824, y - 0.024, -0.565), Vector3(-1.776, y + 0.024, 0.565), FRAME, 0.008)
	for x: float in [-0.60, 0.60]:
		s.span(Vector3(x - 0.020, 0.2, 0.578), Vector3(x + 0.020, 2.22, 0.622), FRAME, 0.008)
	# The panes stand a finger's width off the rails, in black gaskets, held by clips.
	var panes := [[Vector3(-1.755, 0.212, 0.594), Vector3(-0.626, 2.208, 0.606)], [Vector3(-0.574, 0.212, 0.594), Vector3(0.574, 2.208, 0.606)], [Vector3(-1.806, 0.212, -0.555), Vector3(-1.794, 2.208, 0.555)]]
	for q: Array in panes:
		var lo: Vector3 = q[0]
		var hi: Vector3 = q[1]
		glass.span(lo, hi, "screen", 0.0)
		s.level = FineSolid.NEAR
		var along := Vector3.RIGHT if hi.x - lo.x > 0.1 else Vector3.BACK
		var thick := Vector3(0.0, 0.0, 0.003) if along == Vector3.RIGHT else Vector3(0.003, 0.0, 0.0)
		for y: float in [lo.y, hi.y]:
			s.span(Vector3(lo.x, y - 0.006, lo.z) - thick, Vector3(hi.x, y + 0.006, hi.z) + thick, DARK, 0.0)
		for e: Vector3 in [lo, lo + along * (hi - lo).dot(along)]:
			var c := Vector3(e.x if along == Vector3.RIGHT else (lo.x + hi.x) / 2.0, 1.21, e.z if along != Vector3.RIGHT else (lo.z + hi.z) / 2.0)
			s.box(c, thick * 1.0 + Vector3(0.006, 0.0, 0.006) + Vector3(0, 0.998, 0), DARK, 0.0)
			for y: float in [0.55, 1.85]:
				s.box(Vector3(c.x, y, c.z), Vector3(0.026, 0.030, 0.014) if along == Vector3.RIGHT else Vector3(0.014, 0.030, 0.026), STEEL, 0.004)
		s.level = FineSolid.ALL
	_roof(s, map, teal)
	_seat(s, Vector3(-0.72, 0.0, 0.36), 1.70, SLAT, FRAME, [-0.28, 0.28])
	_case(s, map, Vector3(1.19, 1.39, 0.535), Vector2(0.52, 0.76), FRAME, teal, 0.60)
	_keep_clear(s, Vector3(1.19, 0.44, 0.560), teal)
	s.span(Vector3(0.62, 0.36, 0.566), Vector3(1.765, 0.52, 0.612), FRAME, 0.006)


## A pan of folded steel that falls a little to the back, where a gutter takes the water to a pipe down one post.
static func _roof(s: FineSolid, map: Dictionary, teal: String) -> void:
	s.span(Vector3(-2.0, 2.41, -0.85), Vector3(2.0, 2.58, -0.80), teal, 0.012)
	for x: float in [-1.975, 1.975]:
		s.span(Vector3(x - 0.025, 2.41, -0.81), Vector3(x + 0.025, 2.58, 0.75), teal, 0.012)
	s.span(Vector3(-1.96, 2.41, 0.735), Vector3(1.96, 2.525, 0.75), FRAME, 0.004)
	s.span(Vector3(-1.95, 2.425, -0.80), Vector3(1.95, 2.445, 0.735), PAN, 0.0)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.022), Vector3(0, 2.545, -0.075)), Vector3(1.95, 0.006, 0.725), "#7d8587:0.48:0.45:1.0", 0.0)
	s.level = FineSolid.NEAR
	for i in 9:
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.022), Vector3(-1.76 + i * 0.44, 2.560, -0.075)), Vector3(0.008, 0.012, 0.725), "#7d8587:0.48:0.45:1.0", 0.003)
		if i % 2 == 0:
			# Seams of the ceiling.
			s.span(Vector3(-1.764 + i * 0.44, 2.4225, -0.80), Vector3(-1.756 + i * 0.44, 2.4255, 0.73), "#6d7172:0.7:0.0:0.6", 0.0)
	s.span(Vector3(-1.95, 2.447, 0.655), Vector3(1.95, 2.450, 0.734), DARK, 0.0)
	# The pipe, with its straps.
	s.tube([Vector3(1.90, 2.43, 0.695), Vector3(1.90, 2.36, 0.690), Vector3(1.880, 2.28, 0.655), Vector3(1.878, 2.18, 0.640), Vector3(1.878, 0.30, 0.640), Vector3(1.885, 0.19, 0.655), Vector3(1.90, 0.12, 0.72)], 0.024, FRAME, 10)
	for y: float in [0.55, 1.95]:
		s.span(Vector3(1.835, y - 0.012, 0.612), Vector3(1.905, y + 0.012, 0.668), STEEL, 0.003)
	s.level = FineSolid.ALL
	# The lamp: a long lens in a frame.
	s.span(Vector3(-1.42, 2.400, -0.145), Vector3(1.42, 2.427, -0.015), FRAME, 0.006)
	s.span(Vector3(-1.39, 2.388, -0.125), Vector3(1.39, 2.401, -0.035), LENS, 0.004)
	var name_ := _agency(map)
	s.text("#f4f5f0:0.45:-1.0:0.1", name_, 0.080, Vector3(-0.0, 2.495, -0.8515), 2.6)
	for e: float in [-PI / 2.0, PI / 2.0]:
		s.at = Transform3D(Basis(Vector3.UP, e), Vector3.ZERO)
		s.text("#f4f5f0:0.45:-1.0:0.1", "BUS STOP", 0.074, Vector3(0.05 * signf(e), 2.495, -2.0015), 1.2)
	s.at = Transform3D.IDENTITY


static func _agency(map: Dictionary) -> String:
	return str(lines(map).get("agency", map.get("agency", {}).get("bus", "City Transit"))).to_upper()


## A seat of planks `wide` metres long, its middle at `p`, with bars so that nobody takes three places at once.
static func _seat(s: FineSolid, p: Vector3, wide: float, plank: String, iron: String, bars: Array) -> void:
	var was := s.at
	s.at = was * Transform3D(Basis.IDENTITY, p)
	for x: float in [-wide / 2.0 + 0.16, wide / 2.0 - 0.16]:
		s.span(Vector3(x - 0.024, -0.05, -0.10), Vector3(x + 0.024, 0.42, -0.05), iron, 0.008)
		s.span(Vector3(x - 0.024, -0.05, 0.13), Vector3(x + 0.024, 0.90, 0.18), iron, 0.008)
		s.span(Vector3(x - 0.024, 0.385, -0.17), Vector3(x + 0.024, 0.425, 0.16), iron, 0.008)
		s.level = FineSolid.NEAR
		s.box(Vector3(x, 0.036, 0.04), Vector3(0.050, 0.008, 0.185), iron, 0.003)
		for z: float in [-0.13, 0.05]:
			s.bolt(Vector3(x + 0.034, 0.044, z), Vector3.UP, 0.008)
		s.level = FineSolid.ALL
	for i in 4:
		s.box(Vector3(0, 0.443, -0.155 + i * 0.085), Vector3(wide / 2.0, 0.018, 0.038), plank, 0.007)
	for i in 2:
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.10), Vector3(0, 0.68 + i * 0.125, 0.112 + i * 0.012)), Vector3(wide / 2.0, 0.052, 0.015), plank, 0.007)
	s.level = FineSolid.NEAR
	for x: float in [-wide / 2.0 + 0.16, wide / 2.0 - 0.16]:
		for i in 4:
			s.bolt(Vector3(x, 0.461, -0.155 + i * 0.085), Vector3.UP, 0.006)
	for x: float in bars:
		s.tube([Vector3(x, 0.45, -0.150), Vector3(x, 0.60, -0.150), Vector3(x, 0.640, -0.125), Vector3(x, 0.650, -0.085), Vector3(x, 0.650, 0.050), Vector3(x, 0.640, 0.090)], 0.013, iron, 8)
	s.level = FineSolid.ALL
	s.at = was


## Whose place it is, on the wall behind it.
static func _keep_clear(s: FineSolid, p: Vector3, color: String) -> void:
	s.label(p, Vector2(0.46, 0.052), color.get_slice(":", 0) + ":0.45:-1.0:0.1", [["PLEASE KEEP THIS SPACE CLEAR", 0.026, 0.017, PAPER], ["FOR RIDERS WITH WHEELCHAIRS", 0.022, -0.021, PAPER]])


# ---------------------------------------------------------------- the map of the lines

## A case with a lamp in it and the map behind its window; `p` is the middle of its face, `half` half its size, `back` where it ends.
static func _case(s: FineSolid, map: Dictionary, p: Vector3, half: Vector2, iron: String, color: String, back: float) -> void:
	s.span(Vector3(p.x - half.x, p.y - half.y, p.z), Vector3(p.x + half.x, p.y + half.y, back), iron, 0.010)
	for q: Array in [[Vector3(0, half.y - 0.02, 0), Vector3(half.x, 0.02, 0.012)], [Vector3(0, -half.y + 0.02, 0), Vector3(half.x, 0.02, 0.012)], [Vector3(half.x - 0.02, 0, 0), Vector3(0.02, half.y - 0.04, 0.012)], [Vector3(-half.x + 0.02, 0, 0), Vector3(0.02, half.y - 0.04, 0.012)]]:
		s.box(p + q[0], q[1], iron, 0.005)
	s.level = FineSolid.NEAR
	for y: float in [-0.5, 0.5]:
		s.box(p + Vector3(half.x + 0.004, half.y * y, 0.02), Vector3(0.010, 0.040, 0.014), STEEL, 0.004)
	s.turned(p + Vector3(-half.x + 0.02, 0, -0.012), Vector3.FORWARD, [Vector2(0.009, 0.0), Vector2(0.009, 0.003), Vector2(0.0, 0.004)], STEEL, 12)
	s.level = FineSolid.ALL
	_map(s, map, p + Vector3(0, 0, -0.002), half - Vector2(0.042, 0.042), color)


## Every line in its own color, from the places of its stops, with the names of its ends and what crosses it in between.
static func _map(s: FineSolid, map: Dictionary, p: Vector3, half: Vector2, color: String) -> void:
	var d := lines(map)
	var band := color.get_slice(":", 0) + ":0.45:-1.0:0.0"
	s.label(p, half, PAPER, [])
	var top := p + Vector3(0, half.y - 0.055, -0.0006)
	s.label(top, Vector2(half.x, 0.055), band, [])
	s.text(PAPER, _agency(map), 0.036, top + Vector3(0, 0.014, -0.0006), half.x * 1.8)
	s.text(PAPER, "ALL LINES", 0.019, top + Vector3(0, -0.030, -0.0006), half.x)
	var list: Array = d.get("routes", [])
	if list.is_empty():
		return
	var rows := list.size()
	var low := p.y - half.y + 0.020 + rows * 0.050
	var room := Rect2(-half.x + 0.05, low + 0.035, half.x * 2.0 - 0.10, top.y - 0.055 - 0.035 - low - 0.035)
	var at := func(i: int) -> Vector2:
		var q: Array = d.stops[i].p
		return Vector2(float(q[0]), -float(q[2]))
	var box := Rect2(at.call(int(list[0].dirs[0].stops[0].stop)), Vector2.ZERO)
	for r: Dictionary in list:
		for x: Dictionary in r.dirs[0].stops:
			box = box.expand(at.call(int(x.stop)))
	# East is to the right of whoever reads it, which is -X here. Like most such maps it is pulled about to fill the paper.
	var k := Vector2(room.size.x * 0.86 / box.size.x, room.size.y * 0.94 / box.size.y)
	k = k.min(Vector2(k.y, k.x) * 2.4)
	var put := func(q: Vector2) -> Vector3:
		var c := (q - box.get_center()) * k
		return Vector3(p.x - c.x, room.get_center().y + c.y, p.z)
	s.level = FineSolid.ALL
	var taken: Array[Rect2] = []
	var names := []
	for i in rows:
		var r: Dictionary = list[i]
		var ink := str(r.color) + ":0.5:-1.0:0.0"
		var pts: Array[Vector3] = []
		var off := Vector3(1.0, 1.0, 0.0) * (i - rows / 2.0) * 0.0045
		for x: Dictionary in r.dirs[0].stops:
			pts.append((put.call(at.call(int(x.stop))) as Vector3) + off + Vector3(0, 0, -0.0010 - i * 0.0003))
		s.use(ink)
		for j in pts.size() - 1:
			var way := (pts[j + 1] - pts[j]).normalized() * 0.0055
			var side := Vector3(-way.y, way.x, 0)
			var many := ceili(pts[j].distance_to(pts[j + 1]) / 0.012)
			for n in many + 1:
				var on := pts[j].lerp(pts[j + 1], float(n) / maxi(1, many))
				taken.append(Rect2(on.x, on.y, 0, 0).grow(0.005))
			s.quad(pts[j] - way + side, pts[j + 1] + way + side, pts[j + 1] + way - side, pts[j] - way - side, Vector3.FORWARD)
		s.level = FineSolid.NEAR
		for j in pts.size():
			var end := j == 0 or j == pts.size() - 1
			for e: Array in [[0.0120 if end else 0.0050, INK if end else ink, 0.0012], [0.0078 if end else 0.0028, PAPER, 0.0015]]:
				_dot(s, pts[j] + Vector3(0, 0, -float(e[2]) - 0.001), e[0], e[1])
			var stop: Dictionary = d.stops[int(r.dirs[0].stops[j].stop)]
			if end:
				names.push_front([str(r.dirs[1 if j == 0 else 0].to), pts[j], 0.0185])
			elif r.dirs[0].stops[j].get("timepoint", false):
				names.append([str(stop.name).get_slice(" at ", 1).replace("the ", "The "), pts[j], 0.0125])
		s.level = FineSolid.ALL
		# Its row at the foot: number, name and where it goes.
		var y := p.y - half.y + 0.045 + (rows - 1 - i) * 0.050
		s.label(Vector3(p.x + half.x - 0.055, y, p.z - 0.0010), Vector2(0.033, 0.019), ink, [[str(r.number), 0.026, 0.0, PAPER]])
		_line(s, INK, str(r.name), 0.019, Vector3(p.x + half.x - 0.105, y + 0.009, p.z - 0.0010), half.x * 1.6)
		_line(s, "#4a5256:0.6:-1.0:0.0", "%s to %s" % [r.dirs[1].to, r.dirs[0].to], 0.0135, Vector3(p.x + half.x - 0.105, y - 0.013, p.z - 0.0010), half.x * 1.6)
	s.level = FineSolid.NEAR
	for q: Array in names:
		var wide: float = _wide(q[0]) * float(q[2])
		for w: Vector2 in [Vector2(-0.016 - wide / 2.0, 0), Vector2(0.016 + wide / 2.0, 0), Vector2(0, 0.030), Vector2(0, -0.030), Vector2(-0.016 - wide / 2.0, 0.026), Vector2(0.016 + wide / 2.0, 0.026), Vector2(-0.016 - wide / 2.0, -0.026), Vector2(0.016 + wide / 2.0, -0.026)]:
			var c := Vector2(q[1].x, q[1].y) + w
			var r := Rect2(c, Vector2.ZERO).grow_individual(wide / 2.0, float(q[2]) * 0.75, wide / 2.0, float(q[2]) * 0.75)
			if r.position.x < p.x - half.x + 0.01 or r.end.x > p.x + half.x - 0.01 or taken.any(func(t: Rect2) -> bool: return t.intersects(r)):
				continue
			taken.append(r)
			s.label(Vector3(c.x, c.y, p.z - 0.0042), r.size / 2.0, PAPER, [])
			s.text(INK, q[0], q[2], Vector3(c.x, c.y, p.z - 0.0050), wide)
			break
	s.level = FineSolid.ALL


## How wide a line comes out, for capitals one high.
static func _wide(t: String) -> float:
	return t.length() * 0.80


## A line of words that begins at `p`, on the reader's left.
static func _line(s: FineSolid, what: String, t: String, cap: float, p: Vector3, most: float) -> void:
	var from := s.v.size()
	s.text(what, t, cap, p, most)
	var edge := -INF
	for i in range(from, s.v.size()):
		edge = maxf(edge, (s.at.affine_inverse() * s.v[i]).x)
	for i in range(from, s.v.size()):
		s.v[i] += s.at.basis * Vector3(p.x - edge, 0, 0)


static func _dot(s: FineSolid, p: Vector3, r: float, what: String) -> void:
	s.use(what)
	for i in 8:
		var a := Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0) * r
		var b := Vector3(cos(TAU * (i + 1) / 8.0), sin(TAU * (i + 1) / 8.0), 0) * r
		s.tri(p, p + a, p + b, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)


# ---------------------------------------------------------------- the Southwest

## All shade: a deep roof on two posts that lean back under it, and a screen of slats turned against the low sun.
static func _shade(s: FineSolid, map: Dictionary, far: bool) -> void:
	var teal := "#%s:0.48:0.0:0.6" % paint(map, 1)
	if far:
		for x: float in [-1.5, 1.5]:
			s.span(Vector3(x - 0.06, -0.15, 0.42), Vector3(x + 0.06, 2.70, 0.54), RUST, 0.0)
		s.box(Transform3D(Basis(Vector3.RIGHT, -0.095), Vector3(0, 2.72, -0.075)), Vector3(2.3, 0.05, 1.08), RUST, 0.0)
		for i in 5:
			s.span(Vector3(-1.44, 0.55 + i * 0.40, 0.46), Vector3(0.42, 0.75 + i * 0.40, 0.50), SAND, 0.0)
		s.span(Vector3(0.50, 0.62, 0.42), Vector3(1.44, 2.14, 0.52), RUST, 0.0)
		s.label(Vector3(0.97, 1.39, 0.415), Vector2(0.43, 0.70), PAPER, [])
		s.span(Vector3(-1.35, 0.42, 0.0), Vector3(0.25, 0.47, 0.36), POWDER, 0.0)
		return
	s.thrifty = true
	for x: float in [-1.5, 1.5]:
		# A post cut from plate, wide at the foot, and the arm that carries the roof out over the seat.
		s.plate(PackedVector2Array([Vector2(0.56, -0.15), Vector2(0.54, 2.86), Vector2(0.42, 2.84), Vector2(0.40, -0.15)]), x - 0.045, x + 0.045, RUST)
		s.plate(PackedVector2Array([Vector2(1.00, 2.76), Vector2(-1.12, 2.555), Vector2(-1.12, 2.505), Vector2(0.10, 2.52), Vector2(0.42, 2.30), Vector2(0.54, 2.30), Vector2(0.66, 2.60), Vector2(1.00, 2.70)]), x - 0.030, x + 0.030, RUST)
		s.box(Vector3(x, 0.038, 0.48), Vector3(0.115, 0.010, 0.135), RUST, 0.004)
		for q: Array in [[-1, -1], [-1, 1], [1, -1], [1, 1]]:
			s.bolt(Vector3(x + q[0] * 0.085, 0.048, 0.48 + q[1] * 0.105), Vector3.UP, 0.010)
	# The roof: ribbed steel on purlins, pale on top to throw the heat back, planks underneath.
	var lie := Transform3D(Basis(Vector3.RIGHT, -0.095), Vector3(0, 2.735, -0.075))
	var was := s.at
	s.at = lie
	s.box(Vector3(0, 0.040, 0), Vector3(2.28, 0.004, 1.07), "#d6d0c2:0.55:0.1:0.9", 0.0)
	s.box(Vector3(0, 0.006, 0), Vector3(2.27, 0.007, 1.06), "#9a7650:0.80:0.0:0.4", 0.0)
	for z: float in [-1.075, 1.075]:
		s.box(Vector3(0, 0.012, z), Vector3(2.30, 0.050, 0.014), RUST, 0.004)
	for x: float in [-2.29, 2.29]:
		s.box(Vector3(x, 0.012, 0), Vector3(0.012, 0.050, 1.07), RUST, 0.004)
	s.level = FineSolid.NEAR
	for i in 22:
		s.box(Vector3(-2.20 + i * 0.2095, 0.052, 0), Vector3(0.026, 0.010, 1.06), "#d6d0c2:0.55:0.1:0.9", 0.006)
	for i in 13:
		s.box(Vector3(0, -0.0018, -0.98 + i * 0.163), Vector3(2.27, 0.0012, 0.004), "#33261a:0.95:0.0:0.2", 0.0)
	s.level = FineSolid.ALL
	# A cell on the roof for the lamp, tilted to the sun and seen from across the street.
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.24), Vector3(-1.2, 0.145, 0.35)), Vector3(0.52, 0.016, 0.32), "#10182a:0.12:0.1:0.3", 0.003)
	s.level = FineSolid.NEAR
	for x: float in [-1.6, -0.8]:
		s.rod(Vector3(x, 0.05, 0.60), Vector3(x, 0.085, 0.60), 0.012, STEEL, 6)
		s.rod(Vector3(x, 0.05, 0.10), Vector3(x, 0.20, 0.10), 0.012, STEEL, 6)
	s.level = FineSolid.ALL
	s.box(Vector3(0, -0.012, 0.03), Vector3(1.40, 0.012, 0.055), RUST, 0.004)
	s.box(Vector3(0, -0.028, 0.03), Vector3(1.37, 0.006, 0.040), LENS, 0.003)
	s.text("#f7ecd6:0.5:-1.0:0.1", _agency(map), 0.066, Vector3(0, 0.014, -1.0905), 3.0)
	s.at = was
	# Slats, each turned so that a high sun stops at it and a breeze does not.
	for i in 10:
		s.box(Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(-0.53, 0.42 + i * 0.196, 0.48)), Vector3(0.955, 0.066, 0.009), SAND, 0.004)
	s.span(Vector3(0.425, 0.20, 0.455), Vector3(0.475, 2.36, 0.505), RUST, 0.006)
	s.span(Vector3(-1.46, 2.33, 0.455), Vector3(1.46, 2.375, 0.505), RUST, 0.006)
	s.level = FineSolid.NEAR
	for i in 10:
		for x: float in [-1.40, 0.36]:
			s.bolt(Vector3(x, 0.42 + i * 0.196, 0.466), Vector3.FORWARD, 0.007)
	s.level = FineSolid.ALL
	_steel_seat(s, Vector3(-0.55, 0.0, 0.17), 1.60, [-0.27, 0.27])
	_case(s, map, Vector3(0.97, 1.39, 0.430), Vector2(0.47, 0.76), RUST, teal, 0.52)
	s.span(Vector3(0.50, 0.36, 0.455), Vector3(1.455, 0.52, 0.500), RUST, 0.006)
	_keep_clear(s, Vector3(0.97, 0.44, 0.450), teal)


## A seat bent out of one sheet with holes in it, which lets the heat through.
static func _steel_seat(s: FineSolid, p: Vector3, wide: float, bars: Array) -> void:
	var was := s.at
	s.at = was * Transform3D(Basis.IDENTITY, p)
	var bend := [Vector2(-0.215, 0.405), Vector2(-0.205, 0.440), Vector2(-0.175, 0.455), Vector2(0.060, 0.440), Vector2(0.115, 0.450), Vector2(0.145, 0.490), Vector2(0.205, 0.840), Vector2(0.225, 0.865)]
	s.level = FineSolid.NEAR
	s.sheet(bend, -wide / 2.0, wide / 2.0, 0.008, POWDER)
	s.level = FineSolid.FAR
	s.sheet([bend[0], bend[2], bend[4], bend[7]], -wide / 2.0, wide / 2.0, 0.008, POWDER)
	s.level = FineSolid.NEAR
	for i in roundi(wide / 0.06) - 1:
		var x := -wide / 2.0 + 0.06 + i * 0.06
		if bars.any(func(b: float) -> bool: return absf(b - x) < 0.02):
			continue
		for z: float in [-0.13, -0.07, -0.01]:
			var y := lerpf(0.455, 0.440, (z + 0.175) / 0.235) + 0.0050
			s.use("#122628:0.9:0.0:0.1")
			s.quad(Vector3(x - 0.015, y, z), Vector3(x, y, z - 0.015), Vector3(x + 0.015, y, z), Vector3(x, y, z + 0.015), Vector3.UP)
		for t: float in [0.35, 0.55, 0.75]:
			var c := Vector3(x, lerpf(0.490, 0.840, t), lerpf(0.145, 0.205, t) - 0.0050)
			s.quad(c - Vector3(0.015, 0, 0), c + Vector3(0, 0.015, 0.0026), c + Vector3(0.015, 0, 0), c - Vector3(0, 0.015, 0.0026), Vector3.FORWARD)
	s.level = FineSolid.ALL
	for x: float in [-wide / 2.0 + 0.20, wide / 2.0 - 0.20]:
		s.span(Vector3(x - 0.030, -0.05, -0.03), Vector3(x + 0.030, 0.435, 0.03), DARK, 0.008)
		s.span(Vector3(x - 0.022, 0.405, -0.18), Vector3(x + 0.022, 0.435, 0.12), DARK, 0.006)
		s.level = FineSolid.NEAR
		s.box(Vector3(x, 0.036, 0), Vector3(0.075, 0.008, 0.075), DARK, 0.003)
		for q: Array in [[-1, -1], [-1, 1], [1, -1], [1, 1]]:
			s.bolt(Vector3(x + q[0] * 0.055, 0.044, q[1] * 0.055), Vector3.UP, 0.008)
		s.level = FineSolid.ALL
	s.level = FineSolid.NEAR
	for x: float in bars:
		s.tube([Vector3(x, 0.445, -0.165), Vector3(x, 0.60, -0.165), Vector3(x, 0.640, -0.140), Vector3(x, 0.650, -0.100), Vector3(x, 0.650, 0.100), Vector3(x, 0.640, 0.150)], 0.013, DARK, 8)
	s.level = FineSolid.ALL
	s.at = was


# ---------------------------------------------------------------- benches and bins, at a stop or anywhere else

static func _bench(s: FineSolid) -> void:
	s.thrifty = true
	_seat(s, Vector3(0, 0, 0), 1.80, SLAT, DARK, [0.0])


static func _bench_south(s: FineSolid) -> void:
	s.thrifty = true
	_steel_seat(s, Vector3.ZERO, 1.88, [0.0])


## Steel staves around a liner, under a round lid with a hole in its middle.
static func _bin(s: FineSolid) -> void:
	const GREEN := "#1d3a2c:0.48:0.15:0.8"
	s.level = FineSolid.FAR
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.25, 0.0), Vector2(0.29, 0.90), Vector2(0.30, 0.93), Vector2(0.16, 1.00), Vector2(0.0, 1.00)], GREEN, 10)
	s.level = FineSolid.NEAR
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.235, 0.05), Vector2(0.262, 0.88)], "#0e1110:0.8:0.0:0.4", 16)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.0, 0.035), Vector2(0.255, 0.035), Vector2(0.262, 0.045), Vector2(0.262, 0.075), Vector2(0.24, 0.085)], GREEN, 20)
	for y: float in [0.46, 0.86]:
		var r := lerpf(0.252, 0.288, y)
		s.turned(Vector3(0, y, 0), Vector3.UP, [Vector2(r, -0.018), Vector2(r + 0.006, -0.014), Vector2(r + 0.006, 0.014), Vector2(r, 0.018)], GREEN, 20)
	for i in 20:
		var a := TAU * i / 20.0
		var out := Vector3(sin(a), 0, cos(a))
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.043)
		s.box(Transform3D(b, out * 0.268 + Vector3(0, 0.475, 0)), Vector3(0.026, 0.415, 0.004), GREEN, 0.0)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.285, 0.880), Vector2(0.308, 0.890), Vector2(0.312, 0.915), Vector2(0.300, 0.935), Vector2(0.225, 0.985), Vector2(0.165, 1.000), Vector2(0.150, 0.995), Vector2(0.145, 0.930)], GREEN, 24)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.147, 0.935), Vector2(0.0, 0.930)], "#050606:0.95:0.0:0.1", 16)
	s.level = FineSolid.ALL


## Washed concrete that nobody can knock over, with a steel hood that keeps birds and sun out.
static func _bin_south(s: FineSolid) -> void:
	const WASHED := "#8d7b62:0.95:0.0:0.8"
	s.level = FineSolid.FAR
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.27, -0.02), Vector2(0.31, 0.06), Vector2(0.31, 0.78), Vector2(0.26, 0.84), Vector2(0.24, 1.0), Vector2(0.12, 1.08), Vector2(0.0, 1.08)], WASHED, 10)
	s.level = FineSolid.NEAR
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.27, -0.05), Vector2(0.27, 0.02), Vector2(0.300, 0.05), Vector2(0.312, 0.08), Vector2(0.312, 0.36), Vector2(0.302, 0.372), Vector2(0.302, 0.392), Vector2(0.312, 0.404), Vector2(0.312, 0.76), Vector2(0.300, 0.79), Vector2(0.27, 0.80)], WASHED, 28)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.275, 0.795), Vector2(0.280, 0.805), Vector2(0.268, 0.815)], STEEL, 28)
	s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.262, 0.81), Vector2(0.262, 0.97), Vector2(0.245, 1.020), Vector2(0.190, 1.062), Vector2(0.105, 1.084), Vector2(0.0, 1.090)], POWDER, 28)
	for e: float in [0.0, PI]:
		s.at = Transform3D(Basis(Vector3.UP, e), Vector3.ZERO)
		s.box(Vector3(0, 0.905, -0.2575), Vector3(0.120, 0.060, 0.010), DARK, 0.008)
		s.box(Vector3(0, 0.905, -0.2690), Vector3(0.106, 0.046, 0.001), "#050606:0.95:0.0:0.0", 0.0)
	s.at = Transform3D.IDENTITY
	s.level = FineSolid.ALL


# ---------------------------------------------------------------- the post of the flag

## What goes over the plain post of a flag: a round pole with a cap and a collar at its foot, and the arms the flag hangs by.
## Its foot is `StopArt.UP` below the middle of the flag.
static func pole(map := {}) -> ArrayMesh:
	if map.is_empty():
		map = Maps.here()
	var k := ["pole", south(map)]
	if not _made.has(k):
		var iron := RUST if south(map) else FRAME
		var s := FineSolid.new()
		s.level = FineSolid.FAR
		s.tube([Vector3(0, -0.1, 0), Vector3(0, 3.02, 0)], 0.038, iron, 6)
		s.level = FineSolid.NEAR
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.038, -0.1), Vector2(0.038, 3.0), Vector2(0.044, 3.004), Vector2(0.044, 3.022), Vector2(0.030, 3.038), Vector2(0.0, 3.044)], iron, 14)
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.105, -0.05), Vector2(0.105, 0.022), Vector2(0.098, 0.034), Vector2(0.062, 0.050), Vector2(0.052, 0.110), Vector2(0.038, 0.118)], iron, 18)
		for i in 4:
			s.bolt(Vector3(0.082, 0.036, 0).rotated(Vector3.UP, PI / 4.0 + i * PI / 2.0), Vector3.UP, 0.009)
		for y: float in [2.27, 2.69]:
			s.turned(Vector3(0, y, 0), Vector3.UP, [Vector2(0.038, -0.022), Vector2(0.044, -0.020), Vector2(0.044, 0.020), Vector2(0.038, 0.022)], STEEL, 14)
			s.span(Vector3(0.040, y - 0.014, -0.012), Vector3(0.095, y + 0.014, -0.006), STEEL, 0.002)
			s.span(Vector3(0.040, y - 0.014, 0.006), Vector3(0.095, y + 0.014, 0.012), STEEL, 0.002)
			for z: float in [-1.0, 1.0]:
				s.bolt(Vector3(0.072, y, z * 0.012), Vector3(0, 0, z), 0.007)
		s.level = FineSolid.ALL
		_made[k] = s.whole()
	return _made[k]
