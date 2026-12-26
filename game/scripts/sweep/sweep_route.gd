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
		if d.cls in sort and int(d.n) == 1 and float(d.len) > 90.0 and r._plain(e) and index.hill(e) < SnowRoute.HILL and SnowRoute._mid(d).distance_to(home) < 2600.0:
			list.append(e)
	if list.is_empty():
		return []
	return r.stretch(list[rng.randi() % list.size()], most).filter(func(e: int) -> bool: return int(index.net.edges[e].n) == 1)


func add(e: int) -> void:
	for side in 2:
		if field.index.lane_of(e, side, 0) >= 0:
			jobs.append({"e": e, "side": side, "name": net.edges[e].name})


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
	var p := Streets.lane(net, field.index.lane_of(int(j.e), int(j.side), 0))
	var x := clampf(u, 0.0, 1.0) * (p.size() - 1)
	return lerpf(p[int(x)].y, p[mini(int(x) + 1, p.size() - 1)].y, x - floorf(x))


## A place as this side counts it: [how far along, how far off the line, the way it runs there].
func nearest(j: Dictionary, at: Vector3) -> Array:
	var c := curb(j)
	var q := TrashRoute.beside(net.edges[c.e], Vector2(at.x, at.z))
	var s: float = clampf(q[0], c.s0, c.s1)
	s = s - c.s0 if c.side == 0 else c.s1 - s
	var p := along(j, s)
	return [s, Vector2(at.x - p[0].x, at.z - p[0].z).length(), p[1]]


## Where to begin a side: far enough back that the brooms are down when it gets there, unless the street ends there.
func run_up(j: Dictionary) -> Array:
	var e: Dictionary = net.edges[int(j.e)]
	var c := curb(j)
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
