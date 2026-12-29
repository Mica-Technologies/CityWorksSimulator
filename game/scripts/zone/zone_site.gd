class_name ZoneSite
extends WorkZone
## A work zone the traffic control crew sets out by the job sheet. The marks are where the manual has things, but nothing
## snaps to them unless the walk-through is on: each sign and cone stands where it is put, and is measured there. Cones
## that stand change what the cars do: they close the lane, share it or move over.

const NOWHERE := -99.0               # the ground is not there: too far from the player
const KEY := "zone"                  # begins the name of its rule in the traffic

var g := {}                          # the closure, as ZonePlan.shape gives it
var ends := []                       # for a sidewalk: where the corners are, as `u`
var exact := true                    # things go to their marks
var index := -1                      # of the street
var street: ZoneStreet               # it, and the blocks its signs may stand on
var staffed := false                 # two flaggers come along by themselves
var men: Array[ZoneFlagger] = []
var _mind := 0.0
var reach := Vector2.ZERO            # the first and the last of its marks, as `u`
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
var near := SNAP                     # what is set down this close to its mark goes there, while `exact`
var _hangs := []                     # things still to be set down on the ground
var _settle: Timer


static func lay(parent: Node3D, world_: Node3D, traffic_: Traffic, i: int, side_: float, s0: float, shape: Dictionary, ends_ := []) -> ZoneSite:
	var z := ZoneSite.new()
	z.world = world_
	z.traffic = traffic_
	z.index = i
	z.edge = world_.net.edges[i]
	z.street = ZoneStreet.of(world_.net, i)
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
	var p: Vector2 = street.place(from + side * u, side * x)[0]
	var y: float = world.ground(Vector3(p.x, 0, p.y), NOWHERE)
	return Vector3(p.x, y if y > NOWHERE else street.height(traffic, from + side * u), p.y)


func ahead_(u := 0.0) -> Vector3:
	var d: Vector2 = street.place(from + side * u, 0.0)[1]
	return Vector3(d.x, 0, d.y) * side


## [u, x] of a place.
func measure(p: Vector3) -> Array:
	var q := street.measure(p)
	return [(float(q[0]) - from) * side, float(q[1]) * side]


func _plan() -> void:
	for q: Dictionary in ZonePlan.lay(g, ends, func(u: float, way: int) -> float: return (street.clear(from + side * u, -way * side) - from) * side):
		var s := from + side * float(q.u)
		if q.kind == "end" and (s < street.from() + 3.0 or s > street.to() - 3.0):
			g.past_end = g.get("past_end", []) + [q.way]             # they are around the next bend by then
			continue
		marks.append({"kind": q.kind, "u": q.u, "x": q.x, "way": q.way, "at": at_(q.u, q.x), "face": -ahead_(q.u) * float(q.way), "node": null})
		reach = Vector2(minf(reach.x, q.u), maxf(reach.y, q.u))


## Puts everything out at once, as another crew has left it.
func fill() -> void:
	for m in marks:
		if m.node == null:
			_stand(m.kind, m.at, m.face, m)
	_shut()


func _stand(kind: String, at: Vector3, face: Vector3, m := {}) -> Node3D:
	var n := ZoneModels.thing(kind)
	add_child(n)
	var y: float = world.ground(at, NOWHERE)
	if y > NOWHERE:
		at.y = y
	else:
		_hangs.append(n)
		if _settle == null:
			_settle = Timer.new()
			_settle.wait_time = 0.4
			_settle.autostart = true
			_settle.timeout.connect(_land)
			add_child(_settle)
	n.global_transform = Transform3D(Basis.looking_at(face, Vector3.UP), at)
	n.set_meta("kind", kind)
	_point(n)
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


## What was put up where the ground had not been laid yet is set down on it once it has. Nothing runs after the last one.
func _land() -> void:
	for i in range(_hangs.size() - 1, -1, -1):
		if not is_instance_valid(_hangs[i]) or _hangs[i].is_queued_for_deletion():
			_hangs.remove_at(i)
			continue
		var n: Node3D = _hangs[i]
		var y: float = world.ground(n.global_position, NOWHERE)
		if y > NOWHERE:
			n.global_position.y = y + (0.17 if n.has_meta("down") else 0.0)
			_hangs.remove_at(i)
	if _hangs.is_empty():
		_settle.queue_free()
		_settle = null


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
		_point(n)
		_stale = true


## CROSS HERE has its arrow towards the street, on whichever side that is for those who read it.
func _point(n: Node3D) -> void:
	if n.get_meta("kind", "") == "cross":
		var p := measure(n.global_position)
		ZoneModels.across(n, n.global_basis.x.dot(at_(p[0], 0.0) - n.global_position) < 0.0)


## A cone that a car has clipped.
func knock(n: Node3D) -> void:
	n.set_meta("down", true)
	n.global_transform = Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, PI / 2.0 - 0.17), n.global_position + Vector3(0, 0.17, 0))
	_stale = true
	_shut()


func put(kind: String, at: Vector3, face: Vector3) -> Node3D:
	var sign__ := not kind in ["cone", "drum"]
	var m := nearest(kind, at, near if exact else (ZonePlan.apart(g.mph, g.rural) * 0.6 if sign__ else 9.0))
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


func settles() -> float:
	return near


func _thing(kind: String) -> Node3D:
	return ZoneModels.thing(kind)


func _called(kind: String) -> String:
	return ZoneModels.short(kind)


## By hand it stays where it was put, and a little off is good work: only what the measuring would not pass is spoken of.
func advice(n: Node3D) -> String:
	if exact or n in loose:
		return super(n)
	var kind: String = n.get_meta("kind")
	var m: Dictionary = marks.filter(func(q: Dictionary) -> bool: return is_same(q.node, n))[0]
	var out := PackedStringArray()
	var off := by_hand(kind)
	var d := measure(n.global_position)
	if absf(float(d[0]) - float(m.u)) > off.x or absf(float(d[1]) - float(m.x)) > off.y:
		var way := toward(m, n.global_position)
		if way != "":
			out.append("The sheet has it %s" % way)
	if not kind in ["cone", "drum"] and turned(n, m) > ZonePlan.TURNED:
		out.append("Turn it to face %s: stand where they come from and hold {work}" % ("the people walking up to it" if kind in ["walk", "cross"] else "the drivers"))
	return ". ".join(out)


## How far it is turned from those it is for, in radians.
static func turned(n: Node3D, m: Dictionary) -> float:
	var f := -n.global_basis.z
	return absf(Vector2(f.x, f.z).angle_to(Vector2(m.face.x, m.face.z)))


## How far off its place a thing may stand and still pass, along the street and across it. What `ZonePlan.judge` allows.
func by_hand(kind: String) -> Vector2:
	match kind:
		"walk": return Vector2(ZonePlan.GATE_NEAR, maxf(0.15, ZonePlan.OPEN - float(g.wide) / 2.0 + ZonePlan.GATE / 2.0) if ZonePlan.gates(g) == 1 else 0.35)
		"cross": return Vector2(0.45, 0.2)
		"cone", "drum": return Vector2(maxf(0.6, float(ZonePlan.gaps(g)[0]) * 0.12), 0.4)
	return Vector2(ZonePlan.apart(g.mph, g.rural) * (1.0 - ZonePlan.NEAR), 1.0)


## Everything that is out, for the save: [kind, where, whether it lies on its side, the mark it stands for].
func kept() -> Dictionary:
	return {"beside": true, "all": _all().map(func(n: Node3D) -> Array:
		var k := -1
		for i in marks.size():
			if marks[i].node == n:
				k = i
		return [n.get_meta("kind"), n.global_transform, n.has_meta("down"), k])}


func keep(d: Dictionary) -> void:
	for n: Node3D in _all():
		n.queue_free()
	loose.clear()
	for m in marks:
		m.node = null
	for q: Array in d.all:
		var n := _stand(q[0], q[1].origin, Vector3.FORWARD, {} if int(q[3]) < 0 else marks[int(q[3])])
		n.global_transform = q[1]
		# From before the signs kept clear of the curb and the ramp: one that stood on its mark goes to where that is now.
		if g.app == "walk" and int(q[3]) >= 0 and not d.has("beside"):
			var m: Dictionary = marks[int(q[3])]
			n.global_position = Vector3(m.at.x, q[1].origin.y, m.at.z)
		if q[2]:
			n.set_meta("down", true)
	_shut()
	stay()
	# The city has filled again meanwhile, with cars on both sides of cones that were not there yet.
	empty_lane(true)


## Whoever put the city's own tables back from a save has taken its rules off the street.
func stay() -> void:
	if flags:
		FlagZone.join(traffic, "%s%d" % [KEY, index], flags)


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
	if g.app == "walk":
		# Those on foot cross at the corner once both barricades stand.
		if closed():
			traffic.walks[index] = [at_(0.0, ZonePlan.walk_x(g, 1)), at_(g.long, ZonePlan.walk_x(g, -1)), float(g.wide) / 2.0]
		else:
			traffic.walks.erase(index)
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
			"flag", "yield", "shift":
				flags = FlagZone.make(traffic, self)
				if flags:
					FlagZone.join(traffic, "%s%d" % [KEY, index], flags)
					if staffed:
						empty_lane()
		# Nobody crosses in the middle of the block between the cones.
		for w in traffic.crosswalks(index):
			var u := (float(w.d.s) - from) * side
			if u > ZonePlan.start(g) - 4.0 and u < ZonePlan.finish(g) + 4.0:
				traffic.walks["%d block %d" % [index, w.id]] = [Vector3(w.d.walk.a[0], w.d.walk.a[1], w.d.walk.a[2]), Vector3(w.d.walk.b[0], w.d.walk.b[1], w.d.walk.b[2]), 0.3, w.d.walk]
	elif not is_closed and lane >= 0:
		_open()


## Nobody is among the cones of a lane that has just been closed.
func empty_lane(both := false) -> void:
	if flags == null or traffic.led:
		return
	for r in flags.rules if both else [flags.rules[0]]:
		for c: Traffic.Car in traffic.lane(r.lane).cars.duplicate():
			if c.s > r.hold - (30.0 if both else 0.0) and c.s - c.length < r.out:
				traffic._remove(traffic.cars.find(c))


## Runs the flaggers, ten times a second, where nobody plays one of them.
func mind(dt: float) -> void:
	_mind += dt
	if flags == null or _mind < 0.1:
		return
	if staffed and men.is_empty() and g.app == "flag":
		for i in 2:
			var p := ZonePlan.station(g, i)
			var at := at_(p.x, p.y)
			men.append(ZoneFlagger.make(self, at, -ahead_(p.x) * (1.0 if i == 0 else -1.0), index + 31 + i, flags.rules[i]))
	if traffic.led:
		for r in flags.rules:
			r.look(traffic.lane(r.lane), _mind)
	flags.think(_mind)
	_mind = 0.0


func _open() -> void:
	for m in men:
		m.queue_free()
	men.clear()
	if lane >= 0 and g.app == "lane":
		traffic.closed.erase(lane)
	lane = -1
	if g.app == "walk":
		traffic.walks.erase(index)
	for w in traffic.crosswalks(index):
		traffic.walks.erase("%d block %d" % [index, w.id])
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
			if n.get_meta("kind") == "end":
				way = -way           # it is for those who have come past
		var f := -n.global_basis.z
		out.append({"kind": n.get_meta("kind"), "u": q[0], "x": q[1], "way": way, "off": 0.0 if n.get_meta("kind") in ["cone", "drum"] else absf(Vector2(f.x, f.z).angle_to(Vector2(-ahead_(q[0]).x, -ahead_(q[0]).z) * way)), "down": n.has_meta("down"), "node": n})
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
