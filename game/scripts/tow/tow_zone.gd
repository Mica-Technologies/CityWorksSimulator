class_name TowZone
extends WorkZone
## The warning a tow truck sets out behind itself: three triangles up the road and four cones that slant across the lane.
## Where there is one lane each way, those who come up behind it have to use the other one: drivers take turns past it.

const KEY := "tow"
const CLEAR := 1.6                   # from the edge of what is closed to the middle of a car that goes by

var index := -1                      # of the street
var inner := false                   # it is the lane beside the median that is closed
var turns: FlagZone
var _next: FlagZone                  # the same, until whoever is in there has come through

static func lay(parent: Node3D, world_: Node3D, traffic_: Traffic, e: Dictionary, side_: float, a: float, b: float, wide := false, across := NAN, inner_ := false) -> TowZone:
	var z := TowZone.new()
	z.world = world_
	z.traffic = traffic_
	z.edge = e
	z.side = side_
	z.many = wide
	z.inner = inner_
	z.middle = across
	z.from = minf(a, b) if side_ > 0.0 else maxf(a, b)
	z.to = maxf(a, b) if side_ > 0.0 else minf(a, b)
	parent.add_child(z)
	z._plan()
	return z


func _plan() -> void:
	var d := side
	kerb = WorkZone.find_kerb(world, edge, clampf((from + to) / 2.0, 3.0, float(edge.len) - 3.0), side)
	# Where cars park along the curb, the lane begins farther out.
	var lane_ := kerb - (2.3 if edge.cls in ["main", "core", "side"] else 0.0)
	var in_ := -1.0                      # from the lane's edge, the way that is off the road
	if inner:
		lane_ = float(edge.median) / 2.0
		middle = lane_ + float(edge.w) + 0.2
		in_ = 1.0
	if is_nan(middle):
		middle = maxf(0.4, lane_ - 2.6) if not many else lane_ - 3.9
	var x := side * lerpf(middle, lane_, 0.5)
	var room := (from if d > 0.0 else float(edge.len) - from) - 1.0
	if room < 8.0:
		# Right behind it is the crossing: one row across the lane is all there is room for.
		_mark("triangle", from, x, d)
		_mark("cone", from, side * (lane_ + in_ * 0.45), d)
		_mark("cone", from, side * middle, d)
		return
	# All three beyond the slant of the cones. The first is as far off as it takes to stop at the speed of the street, or
	# where the street begins.
	var slant := minf(9.0, room - 5.0)
	# Toward the curb, where drivers see them and can still go by: only the cones move them over.
	x = side * (lane_ + in_ * 0.5)
	for k: float in [0.0, 0.45, 1.0]:
		_mark("triangle", from - d * lerpf(minf(13.0, slant + 1.5), minf(room, maxf(42.0, ZonePlan.sight(int(edge.get("mph", 25))))), k), x, d)
	for i in 4:
		var k := i / 3.0
		_mark("cone", from - d * lerpf(slant, 0.5, k), side * lerpf(lane_ + in_ * 0.45, middle, k), d)


func _closes() -> float:
	return (float(edge.median) + float(edge.w)) / 2.0 if inner else super()


func _between() -> Array:
	return [float(edge.median) / 2.0, middle] if inner else super()


## Whether drivers have to go round it. Nobody drives into the other lane while somebody comes the other way.
func share(yes: bool) -> void:
	if _next and traffic.closed.has(_next.rules[0].lane):
		# Closed since: the lane beside it is the one they are left with.
		_part()
	if not yes:
		if _next:
			_part()
		return
	if turns:
		_fit()
	if turns or many or index < 0:
		return
	if _next == null:
		_next = _rule()
	if _next == null:
		index = -1                       # this street has no such lanes
		return
	var within := _next.rules.map(func(r: FlagZone.Rule) -> Array: return (traffic.lane(r.lane).cars + (traffic.lane(r.pocket).cars if r.pocket >= 0 else [])).filter(func(c: Traffic.Car) -> bool: return (r.at(c) > r.hold + 0.6 or r.late(c, r.at(c)) or FlagZone.goes_round(traffic, r, c)) and r.at(c) - c.length < r.out))
	var b := _next.rules[1]
	if not within[0].is_empty() and not within[1].is_empty():
		if within[0].any(func(c: Traffic.Car) -> bool: return c.pos.distance_to(traffic.focus) < 90.0):
			# Those who come the other way wait at once, until the road between is empty.
			b.stop = true
			traffic.rules[b.lane] = b
			return
		for c: Traffic.Car in within[0]:
			traffic._remove(traffic.cars.find(c))        # nobody is near enough to see them go
	b.stop = false
	# Whoever cannot stop any more has the road.
	b.own = not within[1].is_empty()
	_next.rules[0].own = not b.own and not within[0].is_empty()
	turns = _next
	FlagZone.join(traffic, "%s%d" % [KEY, index], turns)


## Far enough over for what really stands there: the truck backs up, and what it hauls comes round.
func _fit() -> void:
	var r := turns.rules[0]
	if not r.flagged:
		return
	var o_ := turns.rules[1]
	var l := traffic.lane(r.lane)
	for o: Array in traffic.obstacles:
		if o.size() < 3 or not o[2] or (o[0] as Vector3).distance_squared_to(l.pts[0]) > 90000.0:
			continue
		var s := FlagZone.along(l, o[0])
		if s < r.a or s > r.out + 12.0:
			continue
		var at: Array = Traffic.along(l.pts, l.cum, s)
		var x: float = (o[0] - at[0]).dot(Vector3(-at[1].z, 0, at[1].x))
		if absf(x) < 3.0:
			r.lat = clampf(x - float(o[1]) - 1.2, -4.6, r.lat)
			var end := s + float(o[1])
			if end + 14.0 > r.out:
				# It stands farther on than the cones say: the others wait farther back as well.
				o_.hold = maxf(3.0, o_.hold - (end + 14.0 - r.out))
				r.out = end + 14.0
			r.b = maxf(r.b, minf(end + 6.0, l.length - o_.hold - 7.0))


func _part() -> void:
	FlagZone.part(traffic, "%s%d" % [KEY, index])
	if _next and traffic.rules.get(_next.rules[1].lane) == _next.rules[1]:
		traffic.rules.erase(_next.rules[1].lane)
	turns = null
	_next = null


func _rule() -> FlagZone:
	var f := FlagZone.new()
	var mid := (from + to) / 2.0
	for i in 2:
		var way := side if i == 0 else -side
		var r := f.rules[i]
		r.lane = _open_lane(way, spot(world, edge, mid, way * 2.0))
		if r.lane < 0 or traffic.rules.has(r.lane):
			return null
	var first := from                    # what is met first, coming up behind it
	for m: Dictionary in marks.filter(func(q: Dictionary) -> bool: return q.kind == "cone"):
		var p: float = TowTrade.along(edge, m.at).x
		first = minf(first, p) if side > 0.0 else maxf(first, p)
	var a := f.rules[0]
	var b := f.rules[1]
	var la := traffic.lane(a.lane)
	var lb := traffic.lane(b.lane)
	var here := func(l: Traffic.Lane, s: float) -> float: return FlagZone.along(l, spot(world, edge, s, 0.0))
	var half := absf(TowTrade.along(edge, Traffic.along(la.pts, la.cum, here.call(la, mid))[0]).y)
	a.lat = minf(0.0, middle - CLEAR - half)
	# Those who wait to turn left stand in the middle, right where the others go by. So does a second lane that begins there.
	var near := -2.0                     # the middle of the nearest lane of those who come the other way
	var mid_lane := -1
	for id: int in traffic._of_edge.get(index * 2 + (0 if -side > 0.0 else 1), []):
		var x := TowTrade.along(edge, traffic.lane(id).pts[-1]).y * side
		if id != b.lane and x > near and not traffic.rules.has(id):
			near = x
			mid_lane = id
	a.flagged = half + a.lat < maxf(1.2, near + 2.2)       # else there is room on this side of the line
	if a.flagged and mid_lane >= 0:
		b.pocket = mid_lane
		b.shift = lb.length - traffic.lane(mid_lane).length
	b.flagged = a.flagged
	a.hold = maxf(3.0, here.call(la, first - side * 9.0))
	a.a = a.hold + 0.5 if a.hold > 6.0 else -1.0        # right behind a corner they come out of it already over
	a.b = here.call(la, to + side * 6.0)            # by with its tail before it comes back
	a.out = here.call(la, to + side * 14.0)
	b.hold = maxf(3.0, here.call(lb, to + side * 17.0))
	b.out = here.call(lb, first - side * 9.0)
	# Back in its lane before the line where the others wait.
	a.b = minf(a.b, maxf(here.call(la, to + side * 1.0), la.length - b.hold - 7.0))
	for r in f.rules:
		r.turns = true
		r.stop = false
	return f


## The lane that those who go this way are left with.
func _open_lane(way: float, at: Vector3) -> int:
	var l := FlagZone.lane_on(traffic, index, way, at)
	if not traffic.closed.has(l):
		return l
	for id: int in traffic._of_edge.get(index * 2 + (0 if way > 0.0 else 1), []):
		if id != l and not traffic.closed.has(id):
			return id
	return -1


func clear() -> void:
	share(false)
	super()


func _thing(kind: String) -> Node3D:
	if kind != "triangle":
		return super(kind)
	var n := MeshInstance3D.new()
	n.mesh = TowModels.tool("triangle")
	n.set_instance_shader_parameter("dirt", 0.1)
	return n


func _called(kind: String) -> String:
	return "warning triangle" if kind == "triangle" else super(kind)
