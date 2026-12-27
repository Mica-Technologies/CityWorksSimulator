class_name SweepRoute
extends RefCounted
## The curbs of a sweeping job, and the way a truck goes along them: with the traffic, its broom in the gutter, and round
## the cars that did not move.

var field: DirtField
var net: Dictionary
var jobs: Array = []                 # {e, side, name}: one side of one street


func _init(f: DirtField) -> void:
	field = f
	net = f.net


## Streets for a job near a place: a list of edges, or nothing. `classes` are kinds of street that are as likely as each other.
static func plan(index: SnowField, home: Vector2, rng: RandomNumberGenerator, classes: Array, most: float) -> Array:
	var r := SnowRoute.new(index)
	var list := []
	var sort: Array = classes[rng.randi() % classes.size()]
	for e in index.net.edges.size():
		var d: Dictionary = index.net.edges[e]
		if d.cls in sort and not _posts(d) and int(d.n) == 1 and float(d.len) > 90.0 and float(d.len) < most * 1.5 and r._plain(e) and index.hill(e) < SnowRoute.HILL and SnowRoute._mid(d).distance_to(home) < 2600.0:
			list.append(e)
	if list.is_empty():
		return []
	# Where blocks are short, a street can end long before there is a day's work in it. Then another one is looked at.
	var best := []
	var most_yet := 0.0
	for n in 8:
		var out := []
		var long := 0.0
		for e: int in r.stretch(list[rng.randi() % list.size()], most):
			var d: Dictionary = index.net.edges[e]
			# The next block of the street may be a very long one.
			if int(d.n) == 1 and not _posts(d) and index.hill(e) < SnowRoute.HILL and (out.is_empty() or long + float(d.len) < most * 1.5):
				out.append(e)
				long += float(d.len)
		if long > most_yet:
			best = out
			most_yet = long
		if long > most * 0.75:
			break
	return best


## A lane for bicycles behind posts, along the curb: no place for a truck.
static func _posts(d: Dictionary) -> bool:
	return d.get("bike") and d.bike.k == "protected"


## The same for the small sweeper: streets with a lane for bicycles. One in three jobs is behind posts, if there are any.
static func plan_lanes(index: SnowField, home: Vector2, rng: RandomNumberGenerator, most: float) -> Array:
	var r := SnowRoute.new(index)
	var fits := func(e: int) -> bool:
		var d: Dictionary = index.net.edges[e]
		return d.get("bike") and DirtField.LANES.has(d.bike.k) and int(d.n) == 1 and float(d.len) > 90.0 and r._plain(e) and index.hill(e) < SnowRoute.HILL
	# There are few behind posts, and they are worth a longer drive.
	var some := range(index.net.edges.size()).filter(func(e: int) -> bool: return fits.call(e) and SnowRoute._mid(index.net.edges[e]).distance_to(home) < (4600.0 if _posts(index.net.edges[e]) else 2600.0))
	var behind := some.filter(func(e: int) -> bool: return _posts(index.net.edges[e]))
	var near := some.filter(func(e: int) -> bool: return not _posts(index.net.edges[e]))
	var list: Array = behind if not behind.is_empty() and (near.is_empty() or rng.randf() < 0.34) else near
	return [] if list.is_empty() else r.stretch(list[rng.randi() % list.size()], most).filter(fits)


## The rows of a plaza, of the ones the city has.
static func plan_plaza(net_: Dictionary, rng: RandomNumberGenerator) -> Array:
	var list := range(net_.get("premises", []).size()).filter(func(i: int) -> bool: return DirtField.court(net_.premises[i]).size != Vector2.ZERO)
	return [] if list.is_empty() else DirtField.rows(net_, list[rng.randi() % list.size()]).map(func(q: Dictionary) -> int: return q.id)


## The sides of streets whose signs say so, for a job near a place: [Vector2i(street, side)], or nothing. `sides` gives those
## of a street that may be swept. The two sides have different days as a rule, so a job is one side of a longer way.
static func plan_signs(index: SnowField, home: Vector2, rng: RandomNumberGenerator, most: float, sides: Callable) -> Array:
	var r := SnowRoute.new(index)
	var fits := func(e: int) -> bool:
		var d: Dictionary = index.net.edges[e]
		return int(d.n) == 1 and not _posts(d) and r._plain(e) and index.hill(e) < SnowRoute.HILL and not sides.call(e).is_empty()
	var list := range(index.net.edges.size()).filter(func(e: int) -> bool: return fits.call(e) and float(index.net.edges[e].len) > 90.0 and float(index.net.edges[e].len) < most * 2.0 and SnowRoute._mid(index.net.edges[e]).distance_to(home) < 2600.0)
	if list.is_empty():
		return []
	var out := []
	var long := 0.0
	for e: int in r.stretch(list[rng.randi() % list.size()], most * 2.0).filter(fits):
		for side: int in sides.call(e):
			if out.is_empty() or long + float(index.net.edges[e].len) < most * 2.0:
				out.append(Vector2i(e, side))
				long += float(index.net.edges[e].len)
	return out


## Both sides of a street, or one of them.
func add(e: int, one := -1) -> void:
	for side in 2:
		if one >= 0 and side != one:
			continue
		if e >= net.edges.size() or field.index.lane_of(e, side, 0) >= 0:
			jobs.append({"e": e, "side": side, "name": field.called(e)})


func curb(j: Dictionary) -> DirtField.Curb:
	return field.curbs.get(Vector2i(int(j.e), int(j.side)))


func length(j: Dictionary) -> float:
	var c := curb(j)
	return c.s1 - c.s0


func miles() -> float:
	return jobs.reduce(func(a: float, j: Dictionary) -> float: return a + length(j) / 1609.0, 0.0)


## So far along a side, the way traffic goes there: [where, the way the truck runs]. Before its start and past its end the
## line goes straight on.
func along(j: Dictionary, s: float) -> Array:
	var c := curb(j)
	var l := c.s1 - c.s0
	var u := clampf(s, 0.5 - (c.run.x if c.side == 0 else c.run.y), l - 0.5 + (c.run.y if c.side == 0 else c.run.x))
	var a := _spot(c, u - 0.5)
	var b := _spot(c, u + 0.5)
	var d := (b - a).normalized()
	var p := _spot(c, u) + d * (s - u)
	return [Vector3(p.x, _height(j, u / l), p.y), Vector3(d.x, 0, d.y)]


func _spot(c: DirtField.Curb, s: float) -> Vector2:
	var q := c.s0 + s if c.side == 0 else c.s1 - s
	return field.place(c, q, DirtField.off(c, q))


func _height(j: Dictionary, u: float) -> float:
	return field.height(int(j.e), int(j.side), u)


## A place as this side counts it: [how far along, how far off the line, the way it runs there].
func nearest(j: Dictionary, at: Vector3) -> Array:
	var c := curb(j)
	var q := TrashRoute.beside(field.edge(c.e), Vector2(at.x, at.z))
	var s: float = clampf(q[0], c.s0, c.s1)
	s = s - c.s0 if c.side == 0 else c.s1 - s
	var p := along(j, s)
	return [s, Vector2(at.x - p[0].x, at.z - p[0].z).length(), p[1]]


## Where to begin a side: far enough back that the brooms are down when it gets there, unless the street ends there.
func run_up(j: Dictionary) -> Array:
	var e := field.edge(int(j.e))
	var c := curb(j)
	if int(e.a) < 0:
		return along(j, 0.5)
	return along(j, -8.0 if (c.run.x if c.side == 0 else c.run.y) > 8.0 or net.nodes[int(e.a if int(j.side) == 0 else e.b)].legs.size() > 1 else 1.0)


func share(j: Dictionary) -> float:
	return field.share(curb(j))


func left(j: Dictionary) -> bool:
	return share(j) < 0.90


func progress() -> float:
	var sum := 0.0
	var got := 0.0
	for j: Dictionary in jobs:
		sum += length(j)
		got += share(j) * length(j)
	return got / sum if sum > 0.0 else 1.0


## Cubic metres still to pick up.
func waiting() -> float:
	return jobs.reduce(func(a: float, j: Dictionary) -> float: return a + field.left_on(curb(j)), 0.0)


## The next side to do: the one the truck is on, or the one that begins nearest ahead of it.
func next(at: Vector3, facing: Vector3) -> Dictionary:
	var best := {}
	var least := 1e12
	for j: Dictionary in jobs:
		var on := nearest(j, at)
		var here: bool = on[1] < 3.0 and facing.dot(on[2]) > 0.6 and on[0] > 0.5
		var got := share(j)
		# A side that is begun is driven to its end.
		if got >= 0.90 and not (here and got < 0.995 and length(j) - on[0] > 2.5 and _more(j, on[0])):
			continue
		var to: Vector3 = along(j, 0.0)[0] - at
		var c := to.length() + (60.0 if to.dot(facing) < 0.0 else 0.0)
		if here and _more(j, on[0]):
			c = 1.0
		if c < least:
			least = c
			best = j
	return best


## Whether anything lies ahead of a place on a side.
func _more(j: Dictionary, s: float) -> bool:
	var c := curb(j)
	var from := c.cell(c.s0 + s if c.side == 0 else c.s1 - s)
	for i in (range(from + 1, c.n) if c.side == 0 else range(from - 1, -1, -1)):
		if not c.free[i] and c.cells[i * DirtField.M * 2] > 40:
			return true
	return false
