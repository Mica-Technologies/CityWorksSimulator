class_name ZoneStreet
extends RefCounted
## A street and what goes straight on past its corners, as one line to measure along. A work zone is kept within one
## block, but on a short one its warning signs belong on the block before. `s` is meters along the first street, below
## zero or past its end on the others; `x` is across it, to the right of the way it runs.

const MORE := 420.0                  # how far it is followed past each corner
const PAST := 4.0                    # no sign nearer than this to a corner's stop line

var pieces: Array = []               # [edge, from, to, 1 when it runs the same way or -1, how much wider it is, its number]
var gaps: Array = []                 # [from, to]: the corners
static var _stops := {}


static func of(net: Dictionary, index: int) -> ZoneStreet:
	var z := ZoneStreet.new()
	var e: Dictionary = net.edges[index]
	z.pieces.append([e, 0.0, float(e.len), 1, 0.0, index])
	z._follow(net, index, 1)
	z._follow(net, index, -1)
	return z


static func half(e: Dictionary) -> float:
	return ZonePlan.kerb_of(e.cls, e.get("d", "") == "rural")


## Goes on from the end of the street (`dir` 1) or from its beginning, for as long as something leads straight on.
func _follow(net: Dictionary, index: int, dir: int) -> void:
	var at := index
	var end := 1 if dir > 0 else 0           # by which of its ends we leave it
	var s := float(net.edges[index].len) if dir > 0 else 0.0
	var gone := 0.0
	while true:
		var legs: Array = net.nodes[int(net.edges[at].b if end == 1 else net.edges[at].a)].legs
		var here := {}
		for l: Dictionary in legs:
			if int(l.e) == at and int(l.end) == end:
				here = l
		var before := float(here.get("cut", 0.0)) + PAST if legs.size() > 2 else 0.0
		var on := {}
		for l: Dictionary in legs:
			if l != here and not here.is_empty() and float(l.d[0]) * float(here.d[0]) + float(l.d[1]) * float(here.d[1]) < -0.94 and net.edges[l.e].cls != "ramp":
				on = l
		var after := float(on.get("cut", 0.0)) + PAST if legs.size() > 2 else 0.0
		gaps.append([s - before, s + after] if dir > 0 else [s - after, s + before])
		if on.is_empty() or gone > MORE or pieces.any(func(p: Array) -> bool: return is_same(p[0], net.edges[on.e])):
			return
		at = int(on.e)
		var e: Dictionary = net.edges[at]
		var same := (int(on.end) == 0) == (dir > 0)
		var to := s + float(e.len) * dir
		pieces.append([e, minf(s, to), maxf(s, to), 1 if same else -1, half(e) - half(pieces[0][0]), at])
		end = 1 - int(on.end)
		s = to
		gone += float(e.len)


func from() -> float:
	return pieces.map(func(p: Array) -> float: return p[1]).min()


func to() -> float:
	return pieces.map(func(p: Array) -> float: return p[2]).max()


## [where, which way it runs there], as the first street runs.
func place(s: float, x: float) -> Array:
	var p: Array = pieces[0]
	for q: Array in pieces:
		if s >= float(q[1]) and s <= float(q[2]):
			p = q
			break
	s = clampf(s, p[1], p[2])
	var at: Array = TrashRoute.on(p[0], s - float(p[1]) if p[3] > 0 else float(p[2]) - s)
	var d: Vector2 = at[1] * float(p[3])
	return [at[0] + Vector2(-d.y, d.x) * (x + signf(x) * float(p[4])), d]


## How high the street lies there, by its lanes: the ground itself is only there near the player.
func height(traffic: Traffic, s: float) -> float:
	var p: Array = pieces[0]
	for q: Array in pieces:
		if s >= float(q[1]) and s <= float(q[2]):
			p = q
			break
	for side in 2:
		for id: int in traffic._of_edge.get(int(p[5]) * 2 + side, []):
			var l := traffic.lane(id)
			var at: Vector2 = place(s, 0.0)[0]
			return Traffic.along(l.pts, l.cum, FlagZone.along(l, Vector3(at.x, 0, at.y)))[0].y
	return 0.0


## [s, x] of a place.
func measure(p: Vector3) -> Array:
	var out := [0.0, INF]
	for q: Array in pieces:
		var b := TrashRoute.beside(q[0], Vector2(p.x, p.z))
		if absf(b[1]) < absf(out[1]) - 0.001:
			var x := float(b[1]) * float(q[3])
			out = [float(q[1]) + float(b[0]) if q[3] > 0 else float(q[2]) - float(b[0]), x - signf(x) * float(q[4])]
	return out


## The nearest place from `s` on, the way of `dir`, that is not in a crossing.
func clear(s: float, dir: float) -> float:
	for i in 4:
		for g: Array in gaps:
			if s > float(g[0]) and s < float(g[1]):
				s = float(g[1]) + 0.01 if dir > 0.0 else float(g[0]) - 0.01
	return s


## Where buses stop on this map, once read: [place].
static func stops(dir: String) -> Array:
	if not _stops.has(dir):
		var path := dir.path_join("transit.json")
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
		_stops[dir] = (d.get("stops", []) as Array).map(func(q: Dictionary) -> Vector3: return Vector3(q.p[0], q.p[1], q.p[2])) if d is Dictionary else []
	return _stops[dir]


## What a shorter closure, or another place on the street, can put right.
const TIGHT := ["no room for the signs", "too short"]


## With as much of a buffer as there is room for, counting the signs that have to stand before it.
func buffered(g: Dictionary, s: float, side: float) -> Dictionary:
	ZonePlan.buffered(g, s if side > 0.0 else float(pieces[0][0].len) - s)
	while float(g.buffer) > 0.0 and refuses(g, s, side, []) in TIGHT:
		g.buffer = maxf(0.0, float(g.buffer) - 3.0)
	return g


## Why a closure cannot begin at `s` for whoever drives the way of `side`, or "". It has to lie within the block, its signs
## within what leads straight up to it, and it may close neither a bus stop nor a bike lane.
func refuses(g: Dictionary, s: float, side: float, stops_: Array) -> String:
	var e: Dictionary = pieces[0][0]
	if e.get("bike", {}).get("kind", "") in ["lane", "buffered", "protected"]:
		return "bike lane"
	var room := ZonePlan.span(g)
	var ends := [s + side * float(room[0]), s + side * float(room[1])]
	if minf(ends[0], ends[1]) < float(gaps.filter(func(q: Array) -> bool: return q[0] <= 0.0 and q[1] >= 0.0)[0][1]) or maxf(ends[0], ends[1]) > float(gaps.filter(func(q: Array) -> bool: return q[0] <= float(e.len) and q[1] >= float(e.len))[0][0]):
		return "too short"
	var a := from() + 5.0
	var b := to() - 5.0
	var marks := ZonePlan.lay(g, [], func(u: float, way: int) -> float: return (clear(s + side * u, -way * side) - s) * side)
	var most := ZonePlan.apart(g.mph, g.rural) * ZonePlan.FAR
	for way: int in [1, -1] if ZonePlan.both(g) else [1]:
		var last := INF
		for m: Dictionary in marks:
			if m.way != way or m.kind == "end" or m.kind not in ZonePlan.FACED:
				continue
			var at := s + side * float(m.u)
			if at < a or at > b:
				return "no room for the signs"
			# Where one corner follows on another there may be no place for a sign that is near enough.
			if last != INF and absf(float(m.u) - last) > most - 0.5:
				return "no room for the signs"
			last = m.u
		if last != INF and absf(ZonePlan.first(g, way) - last) > most - 0.5:
			return "no room for the signs"
	for m: Dictionary in marks:
		var at := s + side * float(m.u)
		if (at < a or at > b) and m.kind not in ZonePlan.FACED:
			return "no room for the signs"
	for p: Vector3 in stops_:
		var q := measure(p)
		var u := (float(q[0]) - s) * side
		var mine := float(q[1]) * side > 0.0
		if absf(q[1]) < half(e) + 6.0 and (mine or g.app in ["flag", "yield", "shift"]) and u > ZonePlan.start(g) - 14.0 and u < ZonePlan.finish(g) + 14.0:
			return "bus stop"
	return ""
