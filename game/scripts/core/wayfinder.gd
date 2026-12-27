class_name Wayfinder
extends RefCounted
## The way to a place in the city for somebody at the wheel: which streets, where the turns are and what to say about the
## next one. The search is `TransitNet.way`, the one the buses are sent around closed streets with, without what only a
## long bus has to think of. It reads nothing but the map's own tables, so it runs on a thread of its own.

## What a street of each kind counts for a truck, by its length. Buses keep off the small ones much more.
const SLOW := {"main": 1.0, "major": 1.0, "minor": 1.05, "collector": 1.15, "core": 1.5, "side": 1.5, "industrial": 1.4, "local": 1.6}
const NEAR_ROAD := 14.0              # metres: this close to the middle of a street they are on it, and go the way they face
const AROUND := 400.0                # metres farther that they go rather than turn around in the street
const NOW := 45.0                   # metres before a turn at which it is simply to be made


## A way that has been found.
class Way:
	var legs: Array = []                 # [edge, direction], as TransitNet has them
	var pts := PackedVector2Array()       # down the middle of the streets, from where the first one begins
	var cum := PackedFloat32Array()
	var turns: Array = []                # [metres along, "L", "R" or "T", the street it goes into]
	var behind := false                  # it begins behind them
	var from := 0.0                      # where on it they set out,
	var to := 0.0                        # and where it is to leave
	var off := 0.0                       # how far from the street they were then
	var street := ""                     # the first one
	var last := ""                       # and the one the place is on


static func table(world: Dictionary) -> TransitNet:
	var t := TransitNet.streets(world)
	t.slow = SLOW
	return t


## The nearest street to a place: [edge, metres along it, how far off, the way it runs], or [] without any.
static func beside(net: Dictionary, at: Vector2) -> Array:
	var best := []
	var least := INF
	for i: int in net.edges.size():
		var e: Dictionary = net.edges[i]
		if e.cls == "ramp":
			continue
		var pts: Array = e.pts
		# No point of a street is farther from its first than it is long.
		if at.distance_to(Vector2(pts[0], pts[1])) - float(e.len) - 5.0 > least:
			continue
		var s := 0.0
		for n in range(0, pts.size() - 3, 2):
			var a := Vector2(pts[n], pts[n + 1])
			var b := Vector2(pts[n + 2], pts[n + 3])
			var q := Geometry2D.get_closest_point_to_segment(at, a, b)
			var d := q.distance_to(at)
			if d < least:
				least = d
				best = [i, s + a.distance_to(q), d, (b - a).normalized()]
			s += a.distance_to(b)
	return best


## The way from one place to another for somebody who faces `facing`, or null when there is none. `shut` is as `way` has it.
static func find(net: TransitNet, at: Vector2, facing: Vector2, goal: Vector2, shut := {}) -> Way:
	var a := beside(net.net, at)
	var b := beside(net.net, goal)
	if a.is_empty() or b.is_empty():
		return null
	var ahead := 1 if (a[3] as Vector2).dot(facing) < 0.0 else 0
	var best := []
	var least := INF
	# On a street they go on the way they face, unless that takes them far around. From beside it they can turn out of the
	# drive either way.
	for dir: int in [ahead, 1 - ahead]:
		if net.lanes([a[0], dir]).is_empty():
			continue
		var long := net.edge_length(a[0])
		var legs := [[a[0], dir]]
		var on: float = b[1] - a[1] if dir == 0 else a[1] - b[1]
		if a[0] != b[0] or on < -5.0:
			legs = net.way([a[0], dir], [b[0], 0], shut, true)
			on = long - a[1] if dir == 0 else a[1]
			for g: Array in legs.slice(1, -1):
				on += net.edge_length(g[0])
			if legs.size() > 1:
				on += b[1] if legs[-1][1] == 0 else net.edge_length(b[0]) - b[1]
		if dir != ahead and a[2] < NEAR_ROAD:
			on += AROUND
		if not legs.is_empty() and on < least:
			least = on
			best = legs
	if best.is_empty():
		return null
	var w := along(net, best)
	w.from = _on(w, at, 0)[0]
	w.off = a[2]
	w.behind = int(best[0][1]) != ahead and a[2] < NEAR_ROAD
	w.to = _on(w, goal, 0 if best.size() == 1 else w.pts.size() - net.net.edges[best[-1][0]].pts.size() / 2 - 1)[0]
	return w


## A list of legs as a line with its turns.
static func along(net: TransitNet, legs: Array) -> Way:
	var w := Way.new()
	w.legs = legs
	for i in legs.size():
		var e: Dictionary = net.net.edges[int(legs[i][0])]
		if i > 0:
			# In the middle of the junction.
			var p: Array = net.net.nodes[net.node_from(legs[i])].p
			_add(w, Vector2(p[0], p[2]))
			var mv := net.turn(legs[i - 1], legs[i])
			if mv in ["L", "R"] or str(e.name) != w.last:
				w.turns.append([w.cum[-1], mv if mv in ["L", "R"] else "T", str(e.name)])
		else:
			w.street = str(e.name)
		w.last = str(e.name)
		var n: int = e.pts.size() / 2
		for k in n:
			var j := (n - 1 - k if int(legs[i][1]) == 1 else k) * 2
			_add(w, Vector2(e.pts[j], e.pts[j + 1]))
	w.to = w.cum[-1] if not w.cum.is_empty() else 0.0
	return w


static func _add(w: Way, p: Vector2) -> void:
	w.cum.append(0.0 if w.pts.is_empty() else w.cum[-1] + w.pts[-1].distance_to(p))
	w.pts.append(p)


## Where somebody is on a way: [metres along, how far off it, which piece]. It looks from piece `first` on, `many` of them.
static func _on(w: Way, at: Vector2, first: int, many := 1 << 20) -> Array:
	var best := [0.0, INF, 0]
	for i in range(maxi(0, first), mini(w.pts.size() - 1, first + many)):
		var q := Geometry2D.get_closest_point_to_segment(at, w.pts[i], w.pts[i + 1])
		var d := q.distance_to(at)
		if d < best[1]:
			best = [w.cum[i] + w.pts[i].distance_to(q), d, i]
	return best


## The turn that comes next after `s`: [metres to it, "L", "R" or "T", the street], or [] when there is none.
static func next(w: Way, s: float) -> Array:
	for q: Array in w.turns:
		if q[0] > s - 3.0 and q[0] < w.to:
			return [maxf(0.0, q[0] - s), q[1], q[2]]
	return []


## What to do next, as somebody in the other seat would say it.
static func say(turn: Array, left: float, street: String) -> String:
	if turn.is_empty():
		if left < NOW:
			return "You're almost there"
		return "%s to go%s" % [Hud.distance(left), " on " + street if street != "" else ""]
	var what: String = {"L": "turn left", "R": "turn right"}.get(turn[1], "go straight")
	if turn[2] != "":
		what += (" onto " if turn[1] == "T" else " on ") + str(turn[2])
	if turn[0] < NOW:
		return what.left(1).to_upper() + what.substr(1)
	return "In %s, %s" % [Hud.distance(turn[0]), what]
