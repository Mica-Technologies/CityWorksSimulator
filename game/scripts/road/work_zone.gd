class_name WorkZone
extends Node3D
## The signs and cones round a piece of work in the street, as the manual lays them out for a short job on a quiet
## street: ROAD WORK AHEAD for both ways, a taper of cones that takes the lane away, cones along the work, and one where
## the lane opens again. On a street with two lanes each way the near lane closes with a longer taper and a sign that
## says so. Each thing has its mark; what stands on its mark counts. Cones that stand close the lane to cars.

signal placed(kind: String, left: int)
signal reached(node: Node3D)         # somebody takes one up

const FACES := {"ahead": ["ROAD", "WORK", "AHEAD"], "right": ["RIGHT LANE", "CLOSED", "AHEAD"], "end": ["END", "ROAD WORK"]}
const SNAP := 1.6
const APART := 30.5                  # between signs, and from the last to the taper: 100 ft on a slow city street
const TWO_WAY := 16.5                # the taper where both ways share what is left: 50 to 100 ft
const ENDS := 7.0                    # no sign nearer than this to where the street ends

var world: Node3D
var traffic: Traffic
var edge := {}
var side := 1.0                      # +1: the lane that runs a to b, on the right of the path
var from := 0.0                      # the work, along the street, in the order traffic meets it
var to := 0.0
var middle := 0.0                    # across the street to the line the cones stand on
var kerb := 4.2
var many := false                    # two lanes each way
var marks: Array[Dictionary] = []    # {kind, at, face, node}
var loose: Array[Node3D] = []        # put down somewhere else
var lane := -1
var _ghosts := {}
var _t := 0.0
static var _meshes := {}
var _from := 0.0
var _fill := []


static func make(parent: Node3D, world_: Node3D, traffic_: Traffic, e: Dictionary, side_: float, a: float, b: float, wide := false, across := NAN) -> WorkZone:
	var z := WorkZone.new()
	z.world = world_
	z.traffic = traffic_
	z.edge = e
	z.side = side_
	z.many = wide
	z.middle = across
	# `from` is met first by whoever drives in the closed lane.
	z.from = minf(a, b) if side_ > 0.0 else maxf(a, b)
	z.to = maxf(a, b) if side_ > 0.0 else minf(a, b)
	parent.add_child(z)
	z._plan()
	return z


## A place on the street: `s` along it, `x` across, to the right of the way it runs.
static func spot(world_: Node3D, e: Dictionary, s: float, x: float) -> Vector3:
	var p: Array = TrashRoute.on(e, clampf(s, 0.0, float(e.len)))
	var q: Vector2 = p[0] + Vector2(-(p[1] as Vector2).y, (p[1] as Vector2).x) * x
	return Vector3(q.x, world_.ground(Vector3(q.x, 0, q.y)), q.y)


static func heading(e: Dictionary, s: float) -> Vector3:
	var p: Array = TrashRoute.on(e, clampf(s, 0.5, float(e.len) - 0.5))
	return Vector3(p[1].x, 0, p[1].y)


## How far the kerb stands from the middle of the street, felt for with the ground.
static func find_kerb(world_: Node3D, e: Dictionary, s: float, side_: float) -> float:
	# By the kind of street; where the ground says otherwise, by a little, that counts.
	var about: float = {"major": 9.4, "minor": 4.9, "collector": 4.5}.get(e.cls, 4.2)
	var was := spot(world_, e, s, side_ * (about - 0.9)).y
	for i in 40:
		var x := about - 0.85 + i * 0.05
		var y := spot(world_, e, s, side_ * x).y
		if y - was > 0.06:
			return x
		was = y
	return about


## How long the cones slant. Where a lane must merge it is the lane's width times the square of the speed over 60,
## in feet.
static func taper(e: Dictionary, wide: bool) -> float:
	var v := float(e.get("mph", 35))
	return 12.0 * v * v / 60.0 * 0.3048 if wide else TWO_WAY


## The street a zone needs before the work, and after the last of its cones.
static func before(e: Dictionary, wide: bool) -> float:
	return taper(e, wide) + 3.0 + APART * (2.0 if wide else 1.0) + ENDS


static func after(wide: bool) -> float:
	return 4.0 if wide else APART + ENDS


func _plan() -> void:
	var d := side
	kerb = find_kerb(world, edge, (from + to) / 2.0, side)
	if is_nan(middle):
		middle = 0.2 if not many else kerb - 3.9
	var long_ := taper(edge, many)
	# Cones in a taper stand no farther apart in feet than the speed in miles an hour; half that where both ways share.
	var n := ceili(long_ / (float(edge.get("mph", 35)) * 0.3048)) + 1 if many else 5
	var start := long_ + 3.0
	var room := func(s: float) -> float: return clampf(s, ENDS, float(edge.len) - ENDS)
	_mark("ahead", room.call(from - d * (start + APART * (2.0 if many else 1.0))), side * (kerb + 0.75), d)
	if many:
		_mark("right", room.call(from - d * (start + APART)), side * (kerb + 0.75), d)
	else:
		_mark("ahead", room.call(to + d * APART), -side * (find_kerb(world, edge, to, -side) + 0.75), -d)
	for i in n:
		var k := i / float(n - 1)
		_mark("cone", from - d * lerpf(start, 3.0, k), side * lerpf(kerb - 0.45, middle, k), d)
	var long := absf(to - from)
	var m := maxi(1, ceili(long / 7.0))
	for i in m + 1:
		_mark("cone", lerpf(from, to, i / float(m)), side * middle, d)
	_mark("cone", to + d * 3.0, side * lerpf(middle, kerb, 0.5), d)


func _mark(kind: String, s: float, x: float, d: float) -> void:
	s = clampf(s, 1.0, float(edge.len) - 1.0)
	var at := spot(world, edge, s, x)
	marks.append({"kind": kind, "at": at, "face": -heading(edge, s) * d, "node": null})


# ---------------------------------------------------------------- the things

static func cone_mesh() -> ArrayMesh:
	if not _meshes.has("cone"):
		var s := Solid.new()
		s.box(Vector3(0, 0.02, 0), Vector3(0.185, 0.020, 0.185), "black", 0.015, 1)
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.150, 0.03), Vector2(0.135, 0.05), Vector2(0.096, 0.30)], "#e8500a:0.5:0:0.7", 24)
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.098, 0.30), Vector2(0.077, 0.45)], "#e9e9e6:0.35:0:0.5", 24)
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.076, 0.45), Vector2(0.067, 0.51)], "#e8500a:0.5:0:0.7", 24)
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.068, 0.51), Vector2(0.054, 0.61)], "#e9e9e6:0.35:0:0.5", 24)
		s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.053, 0.61), Vector2(0.036, 0.72), Vector2(0.030, 0.73), Vector2(0.022, 0.73), Vector2(0.018, 0.60)], "#e8500a:0.5:0:0.7", 24)
		_meshes.cone = s.mesh()
	return _meshes.cone


static func cone() -> Node3D:
	var n := MeshInstance3D.new()
	n.mesh = cone_mesh()
	n.set_instance_shader_parameter("dirt", 0.4)
	return n


## A warning sign on its folding stand: orange, on its point, black words.
static func sign_(kind: String) -> Node3D:
	var root := Node3D.new()
	if not _meshes.has("stand"):
		var s := Solid.new()
		for a: float in [0.6, PI - 0.6, PI + 0.6, -0.6]:
			s.rod(Vector3(0, 0.30, 0), Vector3(cos(a) * 0.62, 0.02, sin(a) * 0.62), 0.014, "steel", 8)
			s.box(Vector3(cos(a) * 0.62, 0.015, sin(a) * 0.62), Vector3(0.03, 0.015, 0.03), "rubber", 0.006)
		s.rod(Vector3(0, 0.26, 0), Vector3(0, 0.95, 0), 0.019, "steel", 10)
		s.box(Vector3(0, 0.30, 0), Vector3(0.05, 0.05, 0.05), "orange", 0.01)
		s.rod(Vector3(0, 0.40, 0), Vector3(0, 2.18, 0), 0.010, "steel", 6)
		_meshes.stand = s.mesh()
		s = Solid.new()
		var h := 0.86
		s.at = Transform3D(Basis(Vector3.BACK, PI / 4.0), Vector3(0, 1.30, -0.02))
		var e := h / sqrt(2.0)
		s.box(Vector3.ZERO, Vector3(e, e, 0.004), "#ef6a0c:0.42:0:0.4", 0.004)
		for q: float in [-1.0, 1.0]:
			s.box(Vector3(q * (e - 0.022), 0, -0.006), Vector3(0.009, e - 0.014, 0.001), "black", 0.0)
			s.box(Vector3(0, q * (e - 0.022), -0.006), Vector3(e - 0.014, 0.009, 0.001), "black", 0.0)
		_meshes.face = s.mesh()
	for m: String in ["stand", "face"]:
		var mi := MeshInstance3D.new()
		mi.mesh = _meshes[m]
		mi.set_instance_shader_parameter("dirt", 0.3)
		root.add_child(mi)
	var words: Array = FACES[kind]
	for i in words.size():
		var l := Label3D.new()
		l.text = words[i]
		l.font = UI.road_font()
		l.font_size = 128
		l.pixel_size = (0.18 if words[i].length() < 8 else 0.13) / 92.0
		l.modulate = Color(0.02, 0.02, 0.02)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(0, 1.30 + ((words.size() - 1) / 2.0 - i) * 0.23, -0.030)
		l.rotation.y = PI
		l.visibility_range_end = 120.0
		root.add_child(l)
	return root


static func word(kind: String) -> String:
	return "cone" if kind == "cone" else "%s sign" % " ".join(FACES[kind])


## The thing itself, and its name. A zone of another trade has other things.
func _thing(kind: String) -> Node3D:
	return cone() if kind == "cone" else sign_(kind)


func _called(kind: String) -> String:
	return word(kind)


# ---------------------------------------------------------------- setting it out

func missing(kind := "") -> Array:
	return marks.filter(func(m: Dictionary) -> bool: return m.node == null and (kind == "" or m.kind == kind or kind == "sign" and m.kind != "cone"))


func complete() -> bool:
	return missing().is_empty()


## The lane is safe to work in.
func closed() -> bool:
	return missing("cone").size() <= 1


func out() -> int:
	return marks.filter(func(m: Dictionary) -> bool: return m.node != null).size() + loose.size()


## The mark a thing would go to from here, or {}.
func nearest(kind: String, at: Vector3, far := SNAP) -> Dictionary:
	var best := {}
	for m in missing(kind):
		var d := Vector2(m.at.x - at.x, m.at.z - at.z).length()
		if d < far:
			far = d
			best = m
	return best


## Puts a thing down. On its mark when one is near.
func put(kind: String, at: Vector3, face: Vector3) -> Node3D:
	var n := _thing(kind)
	add_child(n)
	var m := nearest(kind, at)
	if not m.is_empty():
		# The far marks were set out before the ground there was.
		m.at.y = world.ground(m.at, m.at.y)
		at = m.at
		face = m.face
		m.node = n
	else:
		loose.append(n)
	n.global_transform = Transform3D(Basis.looking_at(face, Vector3.UP), at)
	n.set_meta("kind", kind)
	var tall := FACES.has(kind)
	Usable.make(n, Vector3(0, 1.0 if tall else 0.38, 0), Vector3(1.0, 1.9, 0.3) if tall else Vector3(0.40, 0.78, 0.40), _called(kind), func() -> void: reached.emit(n), "Pick it up").reach = 3.0
	_shut()
	placed.emit(kind, missing().size())
	return n


## Takes one up.
func take_node(n: Node3D) -> void:
	for m in marks:
		if m.node == n:
			m.node = null
	loose.erase(n)
	n.queue_free()
	_shut()


func find(at: Vector3, far := 1.1) -> Node3D:
	for n in _all():
		if Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length() < far:
			return n
	return null


func _all() -> Array:
	return marks.filter(func(m: Dictionary) -> bool: return m.node != null).map(func(m: Dictionary) -> Node3D: return m.node) + loose


## The lane closes when the cones stand, and opens when they go.
func _shut() -> void:
	if closed() and lane < 0:
		var mid := spot(world, edge, from, side * (kerb - 2.0))
		var best := 2.6
		for q: Array in traffic._near:
			var l := traffic.lane(q[0])
			for i in l.pts.size() - 1:
				var p := Geometry3D.get_closest_point_to_segment(mid, l.pts[i], l.pts[i + 1])
				var d := Vector2(p.x - mid.x, p.z - mid.z).length()
				if d < best and (l.pts[i + 1] - l.pts[i]).dot(heading(edge, from) * side) > 0.0:
					best = d
					lane = l.id
					_from = maxf(4.0, l.cum[i] + l.pts[i].distance_to(p) - taper(edge, many) - 5.0)
		# With one lane each way nobody is held: they go round when nothing comes.
		if lane >= 0 and many:
			traffic.closed[lane] = _from
	elif not closed() and lane >= 0:
		traffic.closed.erase(lane)
		lane = -1


## What cars must keep clear of: the cones, and between them the lane they close.
func obstacles() -> Array:
	var out := _all().map(func(n: Node3D) -> Array: return [n.global_position, 0.35, true])
	if lane >= 0:
		if _fill.is_empty():
			var inner := minf(middle, kerb - 1.0)
			var r := (kerb - inner) / 2.0 - 0.15
			for i in int(absf(to - from) / 3.0) + 4:
				_fill.append([spot(world, edge, from + side * (i * 3.0 - 2.0), side * (kerb + inner) / 2.0), r, true])
		out.append_array(_fill)
	return out


func clear() -> void:
	if lane >= 0:
		traffic.closed.erase(lane)
	queue_free()


## What stands on its mark, and what stands elsewhere, for the save.
func kept() -> Dictionary:
	return {
		"marks": range(marks.size()).filter(func(i: int) -> bool: return marks[i].node != null),
		"loose": loose.map(func(n: Node3D) -> Array: return [n.get_meta("kind"), n.global_position, -n.global_basis.z]),
	}


func keep(d: Dictionary) -> void:
	for i: int in d.marks:
		put(marks[i].kind, marks[i].at, marks[i].face)
	for q: Array in d.loose:
		put(q[0], q[1], q[2])


# ---------------------------------------------------------------- the marks on the ground

func show_marks(what: String) -> void:
	for i in marks.size():
		var on: bool = marks[i].node == null and what != "" and (what == marks[i].kind)
		if on and not _ghosts.has(i):
			var mi := MeshInstance3D.new()
			mi.set_meta("unseen", true)
			var t := TorusMesh.new()
			t.inner_radius = 0.24
			t.outer_radius = 0.29
			t.rings = 28
			t.ring_segments = 6
			mi.mesh = t
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.35, 0.80, 1.0, 0.75)
			mi.material_override = m
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			mi.scale = Vector3(1, 0.3, 1)
			marks[i].at.y = world.ground(marks[i].at, marks[i].at.y)
			mi.global_position = marks[i].at + Vector3(0, 0.03, 0)
			_ghosts[i] = mi
		elif not on and _ghosts.has(i):
			_ghosts[i].queue_free()
			_ghosts.erase(i)
