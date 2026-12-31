class_name SnowRoute
extends RefCounted
## Which streets are plowed, and in what order. Emergency routes come first, then arterials, hills, school streets and
## the wider streets that carry people through, then the rest. A sheet is a list of lanes: each is plowed once in the
## way its traffic runs.

const WORD := ["", "Emergency route", "Main street or hill", "Side street"]
const HILL := 0.035                  # steeper than this is a hill

var field: SnowField
var net: Dictionary
var streets: Array = []              # {e, name, pri, why, miles}, in the order of the sheet
var hard := false                    # the snow is packed: a lane is not plowed until it is scraped
var jobs: Array = []                 # {e, side, k, pri, lane, name}: one lane of one street
var _runs := {}                      # lane -> how it runs
var _long := {}                      # lane -> how long it is


func _init(f: SnowField) -> void:
	field = f
	net = f.net


## Whether a building's street has to be open at all hours.
static func needs(p: Dictionary) -> bool:
	return p.plan == "fire_station" or p.id in [Maps.at("hospital"), Maps.at("headquarters")]


## How soon a street is plowed: [1 to 3, why].
static func priority(n: Dictionary, e: int, steep := 0.0) -> Array:
	var d: Dictionary = n.edges[e]
	for p: Dictionary in n.get("premises", []):
		if int(p.e) == e:
			if needs(p):
				return [1, "%s is on it" % p.name]
			if p.plan in ["school", "city_school"]:
				return [2, "school zone"]
	if d.cls in ["major", "main"]:
		return [1, "arterial"]
	if steep >= HILL and d.cls != "ramp":
		return [2, "hill, %d%%" % roundi(steep * 100.0)]
	if d.cls in ["minor", "collector", "ramp", "core"]:
		return [2, "through street"]
	return [3, "residential" if d.cls == "local" else "side street"]


func add(e: int, pri := 0, why := "") -> void:
	if streets.any(func(s: Dictionary) -> bool: return s.e == e):
		return
	var q := priority(net, e, field.hill(e))
	var d: Dictionary = net.edges[e]
	var lanes := int(SnowField.SECTION.get(d.cls, SnowField.SECTION.local)[0])
	streets.append({"e": e, "name": d.name, "pri": pri if pri > 0 else q[0], "why": why if why != "" else q[1], "miles": float(d.len) / 1609.0 * lanes * 2.0})
	for side in 2:
		# From the middle out: what one pass leaves is in the way of the next.
		for k in lanes:
			var l := field.lane_of(e, side, k)
			if l >= 0:
				jobs.append({"e": e, "side": side, "k": k, "pri": pri if pri > 0 else q[0], "lane": l, "name": d.name})


func sort() -> void:
	streets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.pri < b.pri)


func miles() -> float:
	return streets.reduce(func(a: float, s: Dictionary) -> float: return a + s.miles, 0.0)


func _legs(node: int) -> Array:
	return net.nodes[node].legs.map(func(l: Dictionary) -> int: return int(l.e))


static func _mid(e: Dictionary) -> Vector2:
	return TrashRoute.on(e, float(e.len) / 2.0)[0]


## The streets from one to another, the shortest way: a list of edges.
func way(from: int, to: int) -> Array:
	var cost := {from: 0.0}
	var back := {from: -1}
	var open := [from]
	var shut := {}
	var goal := _mid(net.edges[to])
	while not open.is_empty():
		var best := 0
		var least := 1e12
		for i in open.size():
			var c: float = cost[open[i]] + _mid(net.edges[open[i]]).distance_to(goal) * 0.8
			if c < least:
				least = c
				best = i
		var e: int = open[best]
		open.remove_at(best)
		if e == to:
			var out := []
			while e >= 0:
				out.push_front(e)
				e = back[e]
			return out
		shut[e] = true
		for n: int in [int(net.edges[e].a), int(net.edges[e].b)]:
			for q: int in _legs(n):
				if shut.has(q):
					continue
				# Fire engines keep to the wide streets where they can.
				var slow: float = 1.0 if net.edges[q].cls in ["major", "main", "minor", "collector"] else 1.7
				var c: float = cost[e] + float(net.edges[q].len) * slow
				if not cost.has(q) or c < cost[q]:
					cost[q] = c
					back[q] = e
					if q not in open:
						open.append(q)
	return []


func _plain(e: int) -> bool:
	var d: Dictionary = net.edges[e]
	return field.lane_of(e, 0, 0) >= 0 and field.lane_of(e, 1, 0) >= 0 and d.d != "rural" and float(d.len) > 60.0 and d.cls != "ramp"


## Streets of one name in a row, from an edge on, up to so many metres.
func stretch(e: int, most: float) -> Array:
	var out := [e]
	var long := float(net.edges[e].len)
	var name_: String = net.edges[e].name
	for end: String in ["b", "a"]:
		var at := e
		var node := int(net.edges[e][end])
		while long < most:
			var next := -1
			for q: int in _legs(node):
				if q != at and q not in out and net.edges[q].name == name_ and _plain(q):
					next = q
			if next < 0:
				break
			out.append(next)
			long += float(net.edges[next].len)
			node = int(net.edges[next].b) if int(net.edges[next].a) == node else int(net.edges[next].a)
			at = next
	return out


## One street of two lanes near the yard. `steep`: a hill.
func plan_street(home: Vector2, rng: RandomNumberGenerator, steep: bool, most := 450.0) -> bool:
	var list := []
	for e in net.edges.size():
		var d: Dictionary = net.edges[e]
		if not _plain(e) or int(d.n) > 1 or float(d.len) < 110.0 or _mid(d).distance_to(home) > 2600.0:
			continue
		if steep and field.hill(e) >= HILL or not steep and d.cls in ["collector", "minor"] and field.hill(e) < HILL:
			list.append(e)
	if list.is_empty():
		return false
	var from: int = list[rng.randi() % list.size()]
	for e: int in ([from] if steep else stretch(from, most)):
		add(e)
	return not jobs.is_empty()


## A district for a storm: the way from the yard toward the nearest station or hospital, then the main streets and
## hills that meet it, then side streets, each up to its share of the metres.
func plan_storm(yard: int, home: Vector2, rng: RandomNumberGenerator, long := 1900.0) -> bool:
	var near := []
	for p: Dictionary in net.get("premises", []):
		if needs(p):
			near.append([Vector2(p.origin[0], p.origin[2]).distance_to(home), int(p.e), p.name])
	near.sort()
	if near.is_empty():
		return false
	var road := way(yard, near[0][1])
	var sum := 0.0
	for e: int in road:
		if sum > long * 0.40:
			break
		if _plain(e):
			add(e, 1, "way to %s" % near[0][2])
			sum += float(net.edges[e].len)
	for pri: int in [2, 3]:
		var share := long * (0.30 if pri == 2 else 0.30)
		sum = 0.0
		var edge := streets.map(func(s: Dictionary) -> int: return s.e)
		var seen := {}
		for turn in 4:
			var next := []
			for e: int in edge:
				for n: int in [int(net.edges[e].a), int(net.edges[e].b)]:
					for q: int in _legs(n):
						if not seen.has(q) and not streets.any(func(s: Dictionary) -> bool: return s.e == q):
							seen[q] = true
							next.append(q)
			for i in range(next.size() - 1, 0, -1):
				var j := rng.randi() % (i + 1)
				var x: int = next[i]
				next[i] = next[j]
				next[j] = x
			for e: int in next:
				var d: Dictionary = net.edges[e]
				if sum < share and _plain(e) and int(d.n) == 1 and int(priority(net, e, field.hill(e))[0]) == pri and float(d.len) < share * 0.8:
					add(e)
					sum += float(d.len)
			edge = next
			if sum >= share:
				break
	sort()
	return not jobs.is_empty()


# ---------------------------------------------------------------- what is left

## Whether a lane still needs a blade, or salt. `what`: "plow", "treat" or "brine".
func left(j: Dictionary, what: String) -> bool:
	# One cell missed at the end of a short street is forgiven.
	return share(j, what) < minf(0.90 if what == "plow" else 0.85, 1.0 - 1.05 / field.street(j.e).n)


## How much of a lane is done, from 0 to 1.
func share(j: Dictionary, what: String) -> float:
	return field.lane_state(j.e, j.side, j.k)[{"plow": "scraped" if hard else "plowed", "brine": "brined"}.get(what, "treated")]


## The next lane to do: by priority, then the one that begins nearest ahead of the truck.
func next(at: Vector3, facing: Vector3, what: String) -> Dictionary:
	var best := {}
	var least := 1e12
	for j: Dictionary in jobs:
		var on_ := nearest(j, at)
		var on_it: bool = on_[1] < 3.0 and facing.dot(on_[2]) > 0.6
		# A lane begun is driven to its end.
		if not left(j, what) and not (on_it and share(j, what) < 0.999 and share(j, what) > 0.3 and length(j) - on_[0] > 7.0):
			continue
		var p := start(j)
		var to: Vector3 = p[0] - at
		var c := to.length() + float(j.pri) * 100000.0
		# A lane we are already in the middle of, or one that would take a turn round.
		if on_it:
			c = float(j.pri) * 100000.0 + 5.0
		elif to.dot(facing) < 0.0:
			c += 60.0
		c += float(j.k) * 30.0
		if c < least:
			least = c
			best = j
	return best


## How a lane runs. The walk-through and the miles ask for all of the sheet in every frame, so it is looked up once.
func _run(j: Dictionary) -> PackedVector3Array:
	if not _runs.has(j.lane):
		_runs[j.lane] = Streets.lane(net, j.lane)
	return _runs[j.lane]


## Where a lane begins and the way it runs.
func start(j: Dictionary) -> Array:
	var p := _run(j)
	return [p[0], (p[1] - p[0]).normalized()]


## The place on a lane nearest to a point: [how far along, how far off, the way it runs there].
func nearest(j: Dictionary, at: Vector3) -> Array:
	var p := _run(j)
	var best := [0.0, 1e9, Vector3.FORWARD]
	var s := 0.0
	for i in p.size() - 1:
		var a := Vector2(p[i].x, p[i].z)
		var b := Vector2(p[i + 1].x, p[i + 1].z)
		var q := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), a, b)
		var d := q.distance_to(Vector2(at.x, at.z))
		if d < best[1]:
			best = [s + a.distance_to(q), d, Vector3(b.x - a.x, 0, b.y - a.y).normalized()]
		s += a.distance_to(b)
	return best


## Where to begin a lane: far enough back that the blade is down when it gets there, unless the street ends there.
func run_up(j: Dictionary) -> Array:
	var p := start(j)
	var e: Dictionary = net.edges[j.e]
	var back := 9.0 if net.nodes[int(e.a if j.side == 0 else e.b)].legs.size() > 1 else -5.0
	return [p[0] - p[1] * back, p[1]]


## A place so far along a lane: [where, the way it runs].
func along(j: Dictionary, s: float) -> Array:
	var p := _run(j)
	for i in p.size() - 1:
		var a := p[i]
		var b := p[i + 1]
		var l := Vector2(a.x - b.x, a.z - b.z).length()
		if s <= l or i == p.size() - 2:
			return [a.lerp(b, clampf(s / maxf(l, 0.01), 0.0, 1.0)), (b - a).normalized()]
		s -= l
	return start(j)


func length(j: Dictionary) -> float:
	if not _long.has(j.lane):
		var p := _run(j)
		var s := 0.0
		for i in p.size() - 1:
			s += Vector2(p[i].x - p[i + 1].x, p[i].z - p[i + 1].z).length()
		_long[j.lane] = s
	return _long[j.lane]


## How far the sheet has come, for one priority or for all: {plowed, treated, bare, brined}, by length.
func progress(pri := 0) -> Dictionary:
	var out := {"plowed": 0.0, "treated": 0.0, "bare": 0.0, "brined": 0.0, "dose": 0.0, "scraped": 0.0}
	var sum := 0.0
	for j: Dictionary in jobs:
		if pri > 0 and j.pri != pri:
			continue
		var l := float(net.edges[j.e].len)
		var s := field.lane_state(j.e, j.side, j.k)
		sum += l
		for q: String in out:
			out[q] += s[q] * l
	for q: String in out:
		out[q] = out[q] / sum if sum > 0.0 else 1.0
	return out
