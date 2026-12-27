class_name HandPost
extends RefCounted
## Traffic stopped by hand between junctions: past road work, or at a railroad crossing whose gates are out. One side of
## the street is told to stop or to go at a time. It answers to the same names as an Officer does.

var traffic: Traffic
var at := Vector3.ZERO
var edge := -1
var says: Array[String] = []
var since: Array[float] = []
var queue: Array[int] = []
var ways: Array[Dictionary] = []     # each direction: {lanes: {id: s of the stop}, clear: {id: s past which they are through}, heading, name}
var vest := true
var wand := true
var night := false
var delay := 0.0
var passed := 0
var longest := 0
var orders := 0
var _on := false
var _was := {}


## On a street, `before` metres short of `from` for one direction and of `to` for the other, both measured along it.
static func make(t: Traffic, edge: int, from: float, to: float, before: float) -> HandPost:
	var o := HandPost.new()
	o.traffic = t
	o.edge = edge
	var e: Dictionary = t.net.edges[edge]
	for side in [0, 1]:         # those who drive from a to b first: `from` is their end
		var ids: Array = t._of_edge.get(edge * 2 + side, [])
		if ids.is_empty():
			continue
		var w := {"lanes": {}, "clear": {}, "heading": Vector3.ZERO, "name": ""}
		var a := spot_(e, from if side == 0 else to)
		var b := spot_(e, to if side == 0 else from)
		for id: int in ids:
			var l := t.lane(id)
			w.lanes[id] = maxf(5.0, along(l, a) - before)
			w.clear[id] = along(l, b) + 6.0
			w.heading = (l.pts[-1] - l.pts[0]).normalized()
		w.name = "%s, %s" % [e.name, Officer.compass(w.heading)]
		o.ways.append(w)
		o.says.append("")
		o.since.append(0.0)
		o.queue.append(0)
	return o


## Past road work the lines where they stop are those of the work zone. False when it is another street.
func line_up(f: FlagZone) -> bool:
	if ways.size() != 2 or not range(2).all(func(i: int) -> bool: return ways[i].lanes.has(f.rules[i].lane)):
		return false
	for w in ways:
		for id: int in w.lanes:
			if _on:
				traffic.paddles.erase(id)
	for i in 2:
		var r := f.rules[i]
		ways[i].lanes = {r.lane: r.hold}
		ways[i].clear = {r.lane: r.out}
	_apply()
	return true


static func spot_(e: Dictionary, s: float) -> Vector3:
	var p: Array = TrashRoute.on(e, clampf(s, 0.0, float(e.len)))
	return Vector3(p[0].x, 0, p[0].y)


## How far along a lane a place is.
static func along(l: Traffic.Lane, p: Vector3) -> float:
	var best := 1e9
	var out := 0.0
	for i in l.pts.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, l.pts[i].y, p.z), l.pts[i], l.pts[i + 1])
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < best:
			best = d
			out = l.cum[i] + l.pts[i].distance_to(q)
	return out


## Where the first of a line stops.
func line(i: int) -> Vector3:
	var id: int = ways[i].lanes.keys()[0]
	var l := traffic.lane(id)
	return Traffic.along(l.pts, l.cum, ways[i].lanes[id])[0]


func start() -> void:
	_on = true
	_apply()


func stop() -> void:
	_on = false
	for w in ways:
		for id: int in w.lanes:
			traffic.paddles.erase(id)


func tell(i: int, word: String) -> void:
	if i < 0 or i >= says.size():
		return
	if says[i] != word:
		since[i] = 0.0
		orders += 1
	says[i] = word
	_apply()


func all_stop() -> void:
	for i in says.size():
		tell(i, Officer.STOP)


func wave(_i: int) -> int:
	return 0


func moving(i: int) -> bool:
	return says[i] != Officer.STOP


func name_of(i: int) -> String:
	return ways[i].name


## Which direction's traffic somebody looks at: it comes towards them.
func facing(from: Vector3, look: Vector3) -> int:
	# From beside a line of cars the way to its front is across the street and not along it. Looking right at it counts.
	var flat := Vector2(look.x, look.z).normalized()
	var best := -1
	var most := 0.9
	for i in ways.size():
		var to := line(i) - from
		var d := flat.dot(Vector2(to.x, to.z).normalized())
		if d > most and to.length() < 30.0:
			most = d
			best = i
	if best >= 0:
		return best
	for i in ways.size():
		if look.dot(-(ways[i].heading as Vector3)) > 0.3:
			return i
	return -1


## Cars a train has hit at this crossing, not at the next one down the track.
func struck() -> int:
	return int(traffic.rails.get(edge, {}).get("hits", 0))


func _apply() -> void:
	if not _on:
		return
	for i in ways.size():
		for id: int in ways[i].lanes:
			if says[i] == Officer.STOP and (not night or wand):
				traffic.paddles[id] = ways[i].lanes[id]
			else:
				traffic.paddles.erase(id)


## How many of a direction are between their stop and the far end.
func inside(i: int) -> int:
	var n := 0
	for id: int in ways[i].lanes:
		for c: Traffic.Car in traffic.lane(id).cars:
			if c.s > float(ways[i].lanes[id]) + 1.0 and c.s - c.length < float(ways[i].clear[id]) and c.trouble == 0.0:
				n += 1
	return n


func step(dt: float) -> void:
	_apply()
	for i in ways.size():
		since[i] += dt
		queue[i] = 0
		for id: int in ways[i].lanes:
			var l := traffic.lane(id)
			for c: Traffic.Car in l.cars:
				var left: float = float(ways[i].lanes[id]) - c.s
				if left > -1.0 and left < Officer.QUEUE:
					delay += dt * clampf(1.0 - c.v / maxf(l.speed * 0.85, 1.0), 0.0, 1.0)
					queue[i] += int(c.v < 1.0)
					_was[c.uid] = true
				elif left <= -1.0 and _was.has(c.uid):
					_was.erase(c.uid)
					passed += 1
		longest = maxi(longest, queue[i])


func average() -> float:
	return delay / maxf(1.0, passed)
