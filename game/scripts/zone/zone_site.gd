class_name ZoneSite
extends WorkZone
## A work zone the traffic control crew sets out by the job sheet. The marks are where the manual has things, but nothing
## snaps to them unless the walk-through is on: each sign and cone stands where it is put, and is measured there. Cones
## that stand change what the cars do: they close the lane, share it or move over.

const KEY := "zone"                  # begins the name of its rule in the traffic

var g := {}                          # the closure, as ZonePlan.shape gives it
var ends := []                       # for a sidewalk: where the corners are, as `u`
var exact := true                    # things go to their marks
var index := -1                      # of the street
var flags: FlagZone                  # what the cars do about it
var ordered := []                    # what went out or came in at the wrong time: [text]
var _said := {}
var _stale := true:
	set(v):
		_stale = v
		if v:
			_ways = []
var _ways := []                      # what cars keep clear of, until something is moved
var _judged := {}
var _things := []


static func lay(parent: Node3D, world_: Node3D, traffic_: Traffic, i: int, side_: float, s0: float, shape: Dictionary, ends_ := []) -> ZoneSite:
	var z := ZoneSite.new()
	z.world = world_
	z.traffic = traffic_
	z.index = i
	z.edge = world_.net.edges[i]
	z.side = side_
	z.many = shape.many
	z.g = shape
	z.ends = ends_
	z.from = s0
	z.to = s0 + side_ * float(shape.long)
	z.kerb = shape.kerb
	z.middle = shape.line
	parent.add_child(z)
	z._plan()
	return z


## A place by the plan's own numbers.
func at_(u: float, x: float) -> Vector3:
	return WorkZone.spot(world, edge, from + side * u, side * x)


func ahead_(u := 0.0) -> Vector3:
	return WorkZone.heading(edge, from + side * u) * side


## [u, x] of a place.
func measure(p: Vector3) -> Array:
	var q := TrashRoute.beside(edge, Vector2(p.x, p.z))
	return [(float(q[0]) - from) * side, float(q[1]) * side]


func _plan() -> void:
	for q: Dictionary in ZonePlan.lay(g, ends):
		marks.append({"kind": q.kind, "u": q.u, "x": q.x, "way": q.way, "at": at_(q.u, q.x), "face": -ahead_(q.u) * float(q.way), "node": null})


## Puts everything out at once, as another crew has left it.
func fill() -> void:
	for m in marks:
		if m.node == null:
			_stand(m.kind, m.at, m.face, m)
	_shut()


func _stand(kind: String, at: Vector3, face: Vector3, m := {}) -> Node3D:
	var n := ZoneModels.thing(kind)
	add_child(n)
	at.y = world.ground(at, at.y)
	n.global_transform = Transform3D(Basis.looking_at(face, Vector3.UP), at)
	n.set_meta("kind", kind)
	if m.is_empty():
		loose.append(n)
	else:
		m.node = n
	var tall := not kind in ["cone", "drum"]
	var u := Usable.make(n, Vector3(0, 0.62 if kind == "walk" else (1.0 if tall else 0.42), 0), Vector3(1.7 if kind == "walk" else 1.0, 1.9 if kind != "walk" else 1.25, 0.3) if tall else (Vector3(0.40, 0.78, 0.40) if kind == "cone" else Vector3(0.62, 1.1, 0.62)), ZoneModels.word(kind), _pointed.bind(n), func() -> String: return "Stand it up" if n.has_meta("down") else "Pick it up")
	u.reach = 3.0
	if tall:
		u.second = func() -> void: turn(n)
		u.second_hint = "Turn it to face you"
		u.hold = 0.5
	_stale = true
	return n


func _pointed(n: Node3D) -> void:
	if n.has_meta("down"):
		n.remove_meta("down")
		n.global_transform = Transform3D(Basis.IDENTITY, n.global_position)
		_stale = true
		_shut()
		return
	reached.emit(n)


## Turns a sign so that it faces whoever turns it.
func turn(n: Node3D) -> void:
	var p := GameState.player.global_position - n.global_position
	p.y = 0.0
	if p.length() > 0.2:
		n.global_basis = Basis.looking_at(p.normalized(), Vector3.UP)
		_stale = true


## A cone that a car has clipped.
func knock(n: Node3D) -> void:
	n.set_meta("down", true)
	n.global_transform = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, PI / 2.0 - 0.17), n.global_position + Vector3(0, 0.17, 0))
	_stale = true
	_shut()


func put(kind: String, at: Vector3, face: Vector3) -> Node3D:
	var sign__ := not kind in ["cone", "drum"]
	var m := nearest(kind, at, SNAP if exact else (ZonePlan.apart(g.mph, g.rural) * 0.6 if sign__ else 9.0))
	if not sign__ and not missing("sign").is_empty():
		_wrong("%ss before signs: nobody was warned yet" % ZoneModels.short(kind))
	var n: Node3D
	if exact and not m.is_empty():
		n = _stand(kind, m.at, m.face, m)
	else:
		n = _stand(kind, at, face, m)
	_shut()
	placed.emit(kind, missing().size())
	return n


func take_node(n: Node3D) -> void:
	super(n)
	_stale = true


func missing(kind := "") -> Array:
	return marks.filter(func(m: Dictionary) -> bool: return m.node == null and (kind == "" or m.kind == kind or kind == "sign" and not m.kind in ["cone", "drum"]))


## Whether something that belongs elsewhere stands there.
func taken(at: Vector3) -> bool:
	return loose.any(func(n: Node3D) -> bool: return Vector2(n.global_position.x - at.x, n.global_position.z - at.z).length() < SNAP)


func _wrong(text: String) -> void:
	if not _said.has(text):
		_said[text] = true
		ordered.append(text)


## How many cones or drums stand on their bases.
func standing() -> int:
	return _all().filter(func(n: Node3D) -> bool: return n.get_meta("kind") in ["cone", "drum"] and not n.has_meta("down")).size()


func closed() -> bool:
	if g.app == "walk":
		return missing("walk").is_empty()
	var all := marks.filter(func(m: Dictionary) -> bool: return m.kind in ["cone", "drum"]).size()
	return standing() >= all - 2


## What the cars do about it, once the cones stand.
func _shut() -> void:
	_ways = []
	var is_closed: bool = closed() and g.app != "walk"
	if is_closed and lane < 0:
		lane = FlagZone.lane_on(traffic, index, side, at_(0.0, float(g.middle) + float(g.lane) * (1.5 if g.many else 0.5)))
		if lane < 0:
			return
		var l := traffic.lane(lane)
		match g.app:
			"lane":
				_from = maxf(4.0, FlagZone.along(l, at_(ZonePlan.start(g), 0.0)) - 6.0)
				traffic.closed[lane] = _from
			"flag", "shift":
				flags = FlagZone.make(traffic, self)
				if flags:
					FlagZone.join(traffic, "%s%d" % [KEY, index], flags)
	elif not is_closed and lane >= 0:
		_open()


func _open() -> void:
	if lane >= 0 and g.app == "lane":
		traffic.closed.erase(lane)
	lane = -1
	if flags:
		FlagZone.part(traffic, "%s%d" % [KEY, index])
		flags = null


func obstacles() -> Array:
	if _ways.is_empty():
		_ways = _in_the_way()
	return _ways


func _in_the_way() -> Array:
	var out := _all().filter(func(n: Node3D) -> bool: return n.get_meta("kind") in ["cone", "drum"]).map(func(n: Node3D) -> Array: return [n.global_position, 0.32, true])
	# Where the lane is closed outright, between the cones too.
	if lane >= 0 and g.app == "lane":
		if _fill.is_empty():
			var r := (kerb - middle) / 2.0 - 0.15
			for i in int(float(g.long) / 3.0) + 2:
				_fill.append([at_(i * 3.0, (kerb + middle) / 2.0), r, true])
		out.append_array(_fill)
	return out


func clear() -> void:
	_open()
	queue_free()


# ---------------------------------------------------------------- the measuring

## What stands, in the plan's numbers.
func things() -> Array:
	var out := []
	for n: Node3D in _all():
		var q := measure(n.global_position)
		var way := 1
		if n.get_meta("kind") in ZonePlan.FACED or n.get_meta("kind") == "walk":
			way = 1 if float(q[0]) < float(g.long) / 2.0 else -1
		var f := -n.global_basis.z
		out.append({"kind": n.get_meta("kind"), "u": q[0], "x": q[1], "way": way, "off": absf(Vector2(f.x, f.z).angle_to(Vector2(-ahead_(q[0]).x, -ahead_(q[0]).z) * way)), "down": n.has_meta("down"), "node": n})
	return out


## How it measures up just now. Worked out again only after something has moved.
func judged() -> Dictionary:
	if _stale:
		_stale = false
		_things = things()
		_judged = ZonePlan.judge(g, _things, ends)
	return _judged


## The measuring wheel: what somebody standing there would want to know.
func tape(p: Vector3, kind := "") -> String:
	var q := measure(p)
	var u: float = q[0]
	var out := "At the work"
	if u < -0.5:
		out = "%s before the work" % ZonePlan.feet(-u)
	elif u > float(g.long) + 0.5:
		out = "%s past the work" % ZonePlan.feet(u - float(g.long))
	judged()
	var near := INF
	var name_ := ""
	for t: Dictionary in _things:
		var sort: bool = t.kind in ["cone", "drum"]
		if kind != "" and sort != (kind in ["cone", "drum"]) and sort:
			continue
		var d := absf(float(t.u) - u)
		if d > 0.4 and d < near:
			near = d
			name_ = ZoneModels.short(t.kind)
	return out + (", %s from the nearest: %s" % [ZonePlan.feet(near), name_] if near < 400.0 else "")
