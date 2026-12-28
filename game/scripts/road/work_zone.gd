class_name WorkZone
extends Node3D
## The things a work zone in the street is made of, and what has been put where: orange signs on folding stands and cones,
## each with a mark it belongs on. ZoneSite lays the marks out by the manual, for every crew that works in the street.

signal placed(kind: String, left: int)
signal reached(node: Node3D)         # somebody takes one up

const FACES := {"ahead": ["ROAD", "WORK", "AHEAD"], "right": ["RIGHT LANE", "CLOSED", "AHEAD"], "end": ["END", "ROAD WORK"], "shoulder": ["SHOULDER", "WORK"], "onelane": ["ONE LANE", "ROAD", "AHEAD"], "closed": ["ROAD", "CLOSED", "AHEAD"]}
const SNAP := 1.6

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
var guide := false                   # the walk-through is on: what belongs where stands there, see-through
var work_word := "the work"          # what the cones are out for, in a message
var _ghosts := {}                    # by the mark: [node, how it looks]
var _guided := false
var _t := 0.0
static var _meshes := {}
var _from := 0.0
var _fill := []


## A place on the street: `s` along it, `x` across, to the right of the way it runs.
static func spot(world_: Node3D, e: Dictionary, s: float, x: float) -> Vector3:
	var p: Array = TrashRoute.on(e, clampf(s, 0.0, float(e.len)))
	var q: Vector2 = p[0] + Vector2(-(p[1] as Vector2).y, (p[1] as Vector2).x) * x
	return Vector3(q.x, world_.ground(Vector3(q.x, 0, q.y)), q.y)


static func heading(e: Dictionary, s: float) -> Vector3:
	var p: Array = TrashRoute.on(e, clampf(s, 0.5, float(e.len) - 0.5))
	return Vector3(p[1].x, 0, p[1].y)


## By the kind of street, as the map is built: [half the turn lane in the middle, the width of a lane, what is beyond the
## lanes, lanes each way].
const SECTION := {"main": [1.65, 3.3, 2.4, 2], "major": [1.8, 3.5, 0.6, 2], "minor": [0.0, 3.4, 1.5, 1], "collector": [0.0, 3.3, 1.2, 1], "core": [0.0, 3.3, 2.4, 1], "side": [0.0, 3.1, 2.2, 1], "industrial": [0.0, 3.7, 1.0, 1], "ramp": [-2.1, 4.2, 2.0, 1], "alley": [0.0, 2.7, 0.3, 1]}

## Where the curb of a street should be, with as many lanes and as wide a median as this one has.
static func about_(e: Dictionary) -> float:
	var q: Array = SECTION.get(e.cls, [0.0, 3.0, 1.2, 1])
	return (float(e.median) / 2.0 if e.has("median") else float(q[0])) + int(e.get("n", q[3])) * float(e.get("w", q[1])) + float(q[2])


## How far the kerb stands from the middle of the street, felt for with the ground.
static func find_kerb(world_: Node3D, e: Dictionary, s: float, side_: float) -> float:
	# By the kind of street; where the ground says otherwise, by a little, that counts.
	var about := about_(e)
	var was := spot(world_, e, s, side_ * (about - 0.9)).y
	for i in 40:
		var x := about - 0.85 + i * 0.05
		var y := spot(world_, e, s, side_ * x).y
		if y - was > 0.06:
			return x
		was = y
	return about


## How long the cones slant.
static func taper(e: Dictionary, wide: bool) -> float:
	return ZonePlan.taper(12.0 * ZonePlan.FT, int(e.get("mph", 35))) if wide else ZonePlan.TWO_WAY


func _mark(kind: String, s: float, x: float, d: float) -> void:
	s = clampf(s, 1.0, float(edge.len) - 1.0)
	var at := spot(world, edge, s, x)
	marks.append({"kind": kind, "u": (s - from) * side, "x": x * side, "at": at, "face": -heading(edge, s) * d, "node": null})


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


## A warning sign on its folding stand: orange, on its point, black words, 36 in on a side.
static func sign_(kind: String) -> Node3D:
	var root := Node3D.new()
	if not _meshes.has("stand"):
		var s := Solid.new()
		for a: float in [0.6, PI - 0.6, PI + 0.6, -0.6]:
			s.rod(Vector3(0, 0.30, 0), Vector3(cos(a) * 0.62, 0.02, sin(a) * 0.62), 0.014, "steel", 8)
			s.box(Vector3(cos(a) * 0.62, 0.015, sin(a) * 0.62), Vector3(0.03, 0.015, 0.03), "rubber", 0.006)
		s.rod(Vector3(0, 0.26, 0), Vector3(0, 0.95, 0), 0.019, "steel", 10)
		s.box(Vector3(0, 0.30, 0), Vector3(0.05, 0.05, 0.05), "orange", 0.01)
		s.rod(Vector3(0, 0.40, 0), Vector3(0, 1.90, 0), 0.010, "steel", 6)
		_meshes.stand = s.mesh()
		s = Solid.new()
		var h := 0.646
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
	var words: Array = FACES.get(kind, [])     # the rest of them have a picture
	for i in words.size():
		var l := Label3D.new()
		l.text = words[i]
		l.font = UI.road_font()
		l.font_size = 128
		l.pixel_size = (0.135 if words[i].length() < 8 else 0.098) / 92.0
		l.modulate = Color(0.02, 0.02, 0.02)
		l.outline_size = 0
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(0, 1.30 + ((words.size() - 1) / 2.0 - i) * 0.17, -0.030)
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


## How near its mark a thing has to be set down to go there.
func settles() -> float:
	return SNAP


## What to say about a thing that was just set down: "" when it stands where it belongs, else which way to move it.
func advice(n: Node3D) -> String:
	if not n in loose:
		return ""
	var kind: String = n.get_meta("kind")
	var m := nearest(kind, n.global_position, INF)
	if m.is_empty():
		return "There's no more room for a %s here. Put it back on the truck" % _called(kind).to_lower()
	var way := toward(m, n.global_position)
	return "Move it %s" % way if way != "" else ""


## Which way a mark is from a place and how far, as somebody standing there would say it: "5 ft toward the work and 2 ft
## toward the curb". Less than a foot is not worth a word.
func toward(m: Dictionary, at: Vector3) -> String:
	var d := Vector3(m.at.x - at.x, 0, m.at.z - at.z)
	var ahead: Vector3 = -m.face * float(m.get("way", 1))
	var out: Vector3 = ahead.cross(Vector3.UP) * (1.0 if float(m.x) >= 0.0 else -1.0)
	var words := PackedStringArray()
	var a := d.dot(ahead)
	if absf(a) > 0.3:
		var mid := absf(to - from) / 2.0
		if absf(mid - float(m.u)) > 2.0:
			words.append("%s %s %s" % [ZonePlan.feet(absf(a)), "toward" if a * (mid - float(m.u)) > 0.0 else "away from", work_word])
		else:
			words.append("%s %s" % [ZonePlan.feet(absf(a)), "the way traffic goes" if a > 0.0 else "back toward the traffic"])
	var o := d.dot(out)
	if absf(o) > 0.3:
		if absf(float(m.x)) > kerb - 0.1:
			words.append("%s %s the street" % [ZonePlan.feet(absf(o)), "away from" if o > 0.0 else "toward"])
		else:
			words.append("%s toward the %s" % [ZonePlan.feet(absf(o)), "curb" if o > 0.0 else "middle of the street"])
	return " and ".join(words)


## Nothing in it is to be picked up one by one.
func leave_be() -> void:
	for n: Node3D in _all():
		for c in n.get_children():
			if c is Usable:
				c.queue_free()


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
		# Where it begins; right behind a corner, where the lane itself begins.
		var far := absf(to - from)
		var gone := 0.0
		while lane < 0 and gone <= far:
			_find_lane(from + side * gone)
			gone += 3.0
		# With one lane each way nobody is held: they go round when nothing comes.
		if lane >= 0 and many:
			traffic.closed[lane] = _from
	elif not closed() and lane >= 0:
		traffic.closed.erase(lane)
		lane = -1


func _find_lane(s: float) -> void:
	var mid := spot(world, edge, s, side * _closes())
	var way := heading(edge, s) * side
	var best := 2.6
	for q: Array in traffic._near:
		var l := traffic.lane(q[0])
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(mid, l.pts[i], l.pts[i + 1])
			var d := Vector2(p.x - mid.x, p.z - mid.z).length()
			if d < best and (l.pts[i + 1] - l.pts[i]).dot(way) > 0.0:
				best = d
				lane = l.id
				_from = maxf(4.0, l.cum[i] + l.pts[i].distance_to(p) - taper(edge, many) - 5.0)


## How far from the middle of the street the lane is that the cones close.
func _closes() -> float:
	return kerb - 2.0


## And what lies behind them, from here to there.
func _between() -> Array:
	return [minf(middle, kerb - 1.0), kerb]


## What cars must keep clear of: the cones, and between them the lane they close.
func obstacles() -> Array:
	var out := _all().map(func(n: Node3D) -> Array: return [n.global_position, 0.35, true])
	if lane >= 0:
		if _fill.is_empty():
			var w := _between()
			var r: float = (w[1] - w[0]) / 2.0 - 0.15
			for i in int(absf(to - from) / 3.0) + 4:
				_fill.append([spot(world, edge, from + side * (i * 3.0 - 2.0), side * (w[0] + w[1]) / 2.0), r, true])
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

## Where things of this kind still belong, each with a ring on the ground. With `guide` the thing itself stands there too,
## see-through and at its full size: the next one brighter than the rest, and green once what is held would go to it from
## `at`, the place that is pointed at.
func show_marks(what: String, at := Vector3.INF) -> void:
	if guide != _guided:
		_guided = guide
		for i: int in _ghosts:
			_ghosts[i][0].queue_free()
		_ghosts.clear()
	var next := -1
	var ready := nearest(what, at, settles()) if what != "" and at != Vector3.INF else {}
	for i in marks.size():
		var on: bool = marks[i].node == null and what != "" and what == marks[i].kind
		if not on:
			if _ghosts.has(i):
				_ghosts[i][0].queue_free()
				_ghosts.erase(i)
			continue
		if next < 0:
			next = i
		if not _ghosts.has(i):
			_ghosts[i] = [_ghost(marks[i]), -1]
		var look := 2 if is_same(marks[i], ready) else (1 if i == next else 0)
		if _ghosts[i][1] != look:
			_ghosts[i][1] = look
			for n: GeometryInstance3D in _ghosts[i][0].get_meta("parts"):
				if n is Label3D:
					(n as Label3D).modulate = Color(0.02, 0.02, 0.02, [0.35, 0.8, 0.8][look])
				else:
					n.material_override = _glass(look)


## [colour] of a mark: the others, the next one, and the one it would go to now.
const GLASS := [Color(0.35, 0.80, 1.0, 0.22), Color(0.35, 0.80, 1.0, 0.55), Color(0.25, 0.95, 0.40, 0.65)]
static var _glasses: Array[StandardMaterial3D] = []


static func _glass(look: int) -> StandardMaterial3D:
	if _glasses.is_empty():
		for c: Color in GLASS:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			m.albedo_color = c
			_glasses.append(m)
	return _glasses[look]


func _ghost(m: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.set_meta("unseen", true)
	add_child(root)
	m.at.y = world.ground(m.at, m.at.y)
	root.global_transform = Transform3D(Basis.looking_at(m.face, Vector3.UP), m.at)
	var ring := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.24
	t.outer_radius = 0.29
	t.rings = 28
	t.ring_segments = 6
	ring.mesh = t
	ring.position.y = 0.03
	ring.scale = Vector3(1, 0.3, 1)
	root.add_child(ring)
	if guide:
		root.add_child(_thing(m.kind))
	var parts := root.find_children("*", "GeometryInstance3D", true, false)
	for n: GeometryInstance3D in parts:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.set_meta("parts", parts)
	return root
