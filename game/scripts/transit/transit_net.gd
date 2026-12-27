class_name TransitNet
extends RefCounted
## The agency's network on this map: its routes, stops and running times, from transit.json beside world.json.
## It knows streets and lanes but nothing of buses, so whatever runs to a timetable can use it.
##
## A leg is [edge, direction]. A way is a list of legs; `hops` turns it into lanes and the turns between them.

const FILE := "transit.json"

var agency := ""
var short := ""
var garage := ""
var stops: Array = []               # {id, name, e, dir, s, p, h, zone, kerb, wait, sign, shade, shelter, bench, timepoint, routes}
var routes: Array = []              # {number, name, color, bus, dirs: [{to, length, legs, turn, stops: [{stop, d, t, timepoint}]}]}
var lane_edges := {}                # edges whose curb lane is for buses
var narrow := {}                    # keys of legs on streets where a long bus cannot get round the corners
var tight := {}                     # (leg, next leg) as keys: corners a long bus cannot get round in its own lane
var net: Dictionary
## What a street of each kind counts in a search, by its length, and one of any other kind: a long bus keeps to the wide ones.
var slow := {"main": 1.0, "major": 1.0, "minor": 1.05, "collector": 1.15, "core": 1.9, "side": 2.6, "industrial": 2.4}
var slowest := 9.0
var _lanes_of := {}                 # edge * 2 + direction -> lane ids, from the middle out


static func at(dir: String, world: Dictionary) -> TransitNet:
	var path := dir.path_join(FILE)
	if not FileAccess.file_exists(path):
		return null
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or int(d.get("format", 0)) != 1:
		return null
	var t := TransitNet.new()
	t._read(d, world)
	return t


## The streets alone, without an agency: for whoever only wants to know the way.
static func streets(world: Dictionary) -> TransitNet:
	var t := TransitNet.new()
	t.net = world
	t._index()
	return t


func _read(d: Dictionary, world: Dictionary) -> void:
	net = world
	agency = d.agency
	short = d.short
	garage = d.garage
	for e: float in d.lane.edges:
		lane_edges[int(e)] = true
	for s: Dictionary in d.stops:
		s.id = int(s.id)
		s.e = int(s.e)
		s.dir = int(s.dir)
		for k: String in ["p", "wait", "sign"] + (["shade"] if s.has("shade") else []):
			s[k] = Vector3(s[k][0], s[k][1], s[k][2])
		s.h = Vector3(s.h[0], 0, s.h[1])
		stops.append(s)
	for r: Dictionary in d.routes:
		for q: Dictionary in r.dirs:
			for k: String in ["legs", "turn"]:
				q[k] = q[k].map(func(x: Array) -> Array: return [int(x[0]), int(x[1])])
			for x: Dictionary in q.stops:
				x.stop = int(x.stop)
		routes.append(r)
	for x: Array in d.get("tight", []):
		tight[Vector2i(int(x[0]), int(x[1]))] = true
	for i in net.edges.size():
		if net.edges[i].cls == "local":
			narrow[i * 2] = true
			narrow[i * 2 + 1] = true
	_index()


func _index() -> void:
	for i in net.lanes.size():
		var l: Dictionary = net.lanes[i]
		var k := int(l.e) * 2 + int(l.dir)
		if not _lanes_of.has(k):
			_lanes_of[k] = []
		_lanes_of[k].append(i)


func route(number: String) -> Dictionary:
	for r: Dictionary in routes:
		if r.number == number:
			return r
	return {}


## The route for small buses, where a new driver starts: the first of them, as a map may have more.
func small() -> Dictionary:
	for r: Dictionary in routes:
		if r.bus == "thirty":
			return r
	return {}


static func key(leg: Array) -> int:
	return int(leg[0]) * 2 + int(leg[1])


func lane_key(id: int) -> int:
	return int(net.lanes[id].e) * 2 + int(net.lanes[id].dir)


## The lane that a way across a junction comes out in, as the cars take it: not a turn bay.
func into(w: Dictionary) -> int:
	var out := int(w.to[0])
	for t: float in w.to:
		if not net.lanes[int(t)].turn:
			out = int(t)
	return out


## The turn at the end of one leg of a way on to the next: "T", "L", "R", or "" when it cannot be made.
func turn(a: Array, b: Array) -> String:
	for id: int in lanes(a):
		for x: Dictionary in net.lanes[id].next:
			if lane_key(into(x)) == key(b):
				return x.mv
	return ""


## How a car keeps to a way: for every lane along it, which of the lane's turns goes on along the way.
func steps(way_: Array) -> Dictionary:
	var out := {}
	for i in way_.size() - 1:
		for id: int in lanes(way_[i]):
			var next: Array = net.lanes[id].next
			for k in next.size():
				if lane_key(into(next[k])) == key(way_[i + 1]):
					out[id] = k
	return out


## A place in a lane: [the lane's point nearest to it, metres along, the way it goes there].
func along(id: int, at: Vector3) -> Array:
	var pts := Streets.lane(net, id)
	var best := []
	var near := INF
	var s := 0.0
	for i in pts.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z))
		var d := q.distance_to(Vector2(at.x, at.z))
		var long := pts[i].distance_to(pts[i + 1])
		if d < near:
			near = d
			var f := q.distance_to(Vector2(pts[i].x, pts[i].z)) / maxf(0.01, Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z).length())
			best = [pts[i].lerp(pts[i + 1], f), s + long * f, (pts[i + 1] - pts[i]).normalized()]
		s += long
	return best


func edge_length(e: int) -> float:
	return float(net.edges[e].len)


## The lanes of a leg, from the middle of the street out to the kerb.
func lanes(leg: Array) -> Array:
	return _lanes_of.get(key(leg), [])


func node_to(leg: Array) -> int:
	return int(net.edges[leg[0]].a if int(leg[1]) == 1 else net.edges[leg[0]].b)


func node_from(leg: Array) -> int:
	return int(net.edges[leg[0]].b if int(leg[1]) == 1 else net.edges[leg[0]].a)


## Lanes along a way: [lane id, which of its ways it takes at the end], the last with -1. Keeps to the kerb where
## it can. Empty when the way cannot be driven.
func hops(way: Array) -> Array:
	var out := []
	for i in way.size():
		var list := lanes(way[i])
		if list.is_empty():
			return []
		if i == way.size() - 1:
			out.append([list[-1], -1])
			break
		var found := []
		for n in range(list.size() - 1, -1, -1):
			var next: Array = net.lanes[list[n]].next
			for k in next.size():
				if found.is_empty() and lane_key(into(next[k])) == key(way[i + 1]):
					found = [list[n], k]
		if found.is_empty():
			return []
		out.append(found)
	return out


## The line a way follows down the road.
func line(way: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for h: Array in hops(way):
		var pts := Streets.lane(net, h[0])
		# Where the way goes on in another lane it moves over along the street, not all at once.
		if not out.is_empty() and out[-1].distance_to(pts[0]) > 1.5:
			var from := out[-1]
			# The points themselves are the ones everybody drives by, so it takes a copy from there on.
			var k := 0
			while pts.size() - k > 2 and from.distance_to(pts[k]) < 15.0:
				k += 1
			pts = pts.slice(k)
		out.append_array(pts)
		if h[1] >= 0:
			out.append_array(Streets.way(net, h[0], h[1]))
	return out


## The quickest way from one leg to another over whole streets, both included. `shut` holds keys of legs that are
## closed, and so are pairs of them, as in `tight`. With `either` the last street may be come into from either end. Empty when
## there is none.
func way(from: Array, to: Array, shut := {}, either := false) -> Array:
	var goal := key(to)
	var cost := {key(from): 0.0}
	var back := {}
	var open := [[0.0, key(from)]]
	while not open.is_empty():
		var m := 0
		for i in range(1, open.size()):
			if open[i][0] < open[m][0]:
				m = i
		var q: Array = open.pop_at(m)
		if (q[1] == goal or either and q[1] == (goal ^ 1)) and (back.has(q[1]) or key(from) != q[1]):
			goal = q[1]
			break
		if q[0] > cost[q[1]]:
			continue
		for id: int in _lanes_of.get(q[1], []):
			for x: Dictionary in net.lanes[id].next:
				var l: Dictionary = net.lanes[into(x)]
				var k := int(l.e) * 2 + int(l.dir)
				if k == (q[1] ^ 1) or shut.has(k) or shut.has(Vector2i(q[1], k)):
					continue
				var e: Dictionary = net.edges[int(l.e)]
				if e.cls == "ramp":
					continue
				var c: float = q[0] + float(e.len) * slow.get(e.cls, slowest) + {"L": 90.0, "R": 60.0}.get(x.mv, 0.0) + (500.0 if tight.has(Vector2i(q[1], k)) else 0.0)
				if c < cost.get(k, INF):
					cost[k] = c
					back[k] = q[1]
					open.append([c, k])
	if not back.has(goal):
		return [] if key(from) != goal else [from]
	var out := []
	var k := goal
	while true:
		out.push_front([k >> 1, k & 1])
		if k == key(from) and out.size() > 1:
			break
		k = back[k]
	return out


## Whether a long bus gets round every corner of a way.
func roomy(way_: Array) -> bool:
	for i in range(1, way_.size()):
		if tight.has(Vector2i(key(way_[i - 1]), key(way_[i]))):
			return false
	return true


## The leg somebody at a place is on, going the way they face.
func leg_at(pos: Vector3, facing := Vector3.ZERO, reach := 30.0) -> Array:
	var best := []
	var near := reach
	for i in net.edges.size():
		var pts: Array = net.edges[i].pts
		for n in range(0, pts.size() - 3, 2):
			var a := Vector2(pts[n], pts[n + 1])
			var b := Vector2(pts[n + 2], pts[n + 3])
			if absf(a.x - pos.x) > 80.0 or absf(a.y - pos.z) > 80.0:
				continue
			var d := Geometry2D.get_closest_point_to_segment(Vector2(pos.x, pos.z), a, b).distance_to(Vector2(pos.x, pos.z))
			if d < near:
				near = d
				var along := (b - a).normalized()
				best = [i, 1 if along.dot(Vector2(facing.x, facing.z)) < 0.0 else 0]
	return best


## The street a leg is on, and how the way goes in words: [[words, street]], one for every turn.
func directions(way_: Array) -> Array:
	var out := []
	for i in way_.size():
		var name_: String = net.edges[way_[i][0]].name
		if i == 0:
			out.append(["Start on", name_])
			continue
		var mv := turn(way_[i - 1], way_[i])
		if mv == "L":
			out.append(["Left on", name_])
		elif mv == "R":
			out.append(["Right on", name_])
		elif name_ != out[-1][1]:
			out.append(["Straight onto", name_])
	return out


## The signals a way passes: [[signal id, node, approach leg]].
func signals_on(way_: Array) -> Array:
	var out := []
	for i in way_.size() - 1:
		var n := node_to(way_[i])
		if int(net.nodes[n].sig) >= 0:
			out.append([int(net.nodes[n].sig), n, way_[i]])
	return out
