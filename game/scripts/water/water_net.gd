class_name WaterNet
extends RefCounted
## The water under the city, as it runs: which mains the tower still reaches through open valves, what the
## pressure is in each, and what it falls to when water is drawn or lost. Built from the map's `water`.

const PSI := 1.422                  # pounds per square inch for each metre of water above
const SQUARE := 64.0                 # metres: how the valves and hydrants are sorted by place
const NOZZLE := 29.83 * 0.9 * 6.25    # gallons a minute from a hydrant, by the root of the pressure behind it
const MIN_PSI := 35.0
const OVER_GAUGE := 3.0               # metres of it that a gauge in the street does not see
const LOST_FEED := 18.0               # metres a zone would lose with every one of its stations but the last shut
const MIN_FLOW := 500.0
const STATIC := 0
const FULL := 1.0
const THROTTLE := 0.22               # a valve open less than this holds the flow back

var pipes: Array = []                # {e, a, b, d: inches, m: what it is made of, yr, o, lo, hi, v: [valve, valve]}
var valves: Array = []               # [x, y, z, pipe, end]
var hydrants: Array = []             # [x, y, z, fx, fz, pipe, valve x, y, z, how far along]
var covers: Array = []               # [x, y, z, pipe, how far along]
var tower := {}
var edges: Array = []
var open := {}                       # valve -> how far open, 0 to 1, where it is not fully open
var hyd_open := {}                   # hydrant -> how far open
var hyd_shut := {}                   # hydrants whose own valve is closed
var losses := {}                     # pipe -> gallons a minute that a break lets go
var broken := {}                     # hydrants knocked over -> gallons a minute, until their own valve is shut
var dirt := {}                       # pipe -> how brown its water is, 0 to 1
var zones: Array = []                # {name, head: how high its water would stand}; none where one tower serves all
var stations: Array = []             # {k: "prv" or "pump", p, f, n: node, a: main it takes from, b: main it feeds, s}
var strips: Array = []               # {p, f, pipe, s}: where reclaimed water comes up beside the drinking water of `pipe`
var valve_set := {}                  # station -> pressure behind it, as a share of what it is set for, where that is not 1
var _at := {}                        # node -> pipes there
var _hyds := {}                      # pipe -> hydrants on it
var _lids := {}                      # pipe -> manholes over it
var _valves_in := {}                 # square -> valves in it
var _hyds_in := {}                   # square -> hydrants in it
var _level := {}                     # pipe -> how many mains from the tower, those it reaches
var _links := {}                     # node -> stations there
var _heads := {}                     # patch of mains -> how high its water stands now
var _stale := true


func setup(net: Dictionary) -> void:
	var w: Dictionary = net.get("water", {})
	pipes = w.get("pipes", [])
	valves = w.get("valves", [])
	hydrants = w.get("hydrants", [])
	covers = w.get("manholes", [])
	tower = w.get("tower", {}) if w.get("tower") else {}
	edges = net.edges
	zones = w.get("zones", [])
	stations = w.get("stations", [])
	strips = w.get("purple", {}).get("strips", [])
	for s in stations.size():
		_links.get_or_add(int(stations[s].n), []).append(s)
	for i in pipes.size():
		for n: float in [pipes[i].a, pipes[i].b]:
			if not _at.has(int(n)):
				_at[int(n)] = []
			_at[int(n)].append(i)
	for v in valves.size():
		_valves_in.get_or_add(_square(valves[v][0], valves[v][2]), []).append(v)
	for h in hydrants.size():
		_hyds.get_or_add(int(hydrants[h][5]), []).append(h)
		_hyds_in.get_or_add(_square(hydrants[h][0], hydrants[h][2]), []).append(h)
	for c in covers.size():
		_lids.get_or_add(int(covers[c][3]), []).append(c)


static func _square(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / SQUARE), floori(z / SQUARE))


static func _near(squares: Dictionary, at: Vector3, reach: float) -> Array:
	var out := []
	var a := _square(at.x - reach, at.z - reach)
	var b := _square(at.x + reach, at.z + reach)
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			out.append_array(squares.get(Vector2i(i, j), []))
	return out


## Those in the squares about a place: all that are within reach, and some that are a little farther.
func valves_near(at: Vector3, reach: float) -> Array:
	return _near(_valves_in, at, reach)


func hydrants_near(at: Vector3, reach: float) -> Array:
	return _near(_hyds_in, at, reach)


func covers_of(p: int) -> Array:
	return _lids.get(p, []).map(func(c: int) -> Array: return covers[c])


func street(p: int) -> String:
	return edges[int(pipes[p].e)].name


func turns(v: int) -> int:
	# Three turns for each inch, and two or three more.
	return int(pipes[int(valves[v][3])].d) * 3 + 3


func valve_at(v: int) -> Vector3:
	return Vector3(valves[v][0], valves[v][1], valves[v][2])


func hydrant_at(h: int) -> Vector3:
	return Vector3(hydrants[h][0], hydrants[h][1], hydrants[h][2])


func hyd_valve_at(h: int) -> Vector3:
	return Vector3(hydrants[h][6], hydrants[h][7], hydrants[h][8])


## A place on a main, `s` along its street: where it is, and which way the street runs there.
func along(p: int, s: float, off := INF) -> Array:
	var pts: Array = edges[int(pipes[p].e)].pts
	var left := s
	for i in pts.size() / 2 - 1:
		var a := Vector2(pts[i * 2], pts[i * 2 + 1])
		var b := Vector2(pts[i * 2 + 2], pts[i * 2 + 3])
		var l := a.distance_to(b)
		if left <= l or i == pts.size() / 2 - 2:
			var d := (b - a).normalized()
			var q := a + d * left + Vector2(-d.y, d.x) * (float(pipes[p].o) if off == INF else off)
			return [Vector3(q.x, 0, q.y), Vector3(d.x, 0, d.y)]
		left -= l
	return [Vector3.ZERO, Vector3.FORWARD]


func opening(v: int) -> float:
	return FULL if v < 0 else float(open.get(v, FULL))


func turn(v: int, to: float) -> void:
	var was := opening(v)
	to = clampf(to, 0.0, 1.0)
	if to >= FULL:
		open.erase(v)
	else:
		open[v] = to
	if (was <= 0.0) != (to <= 0.0):
		_stale = true


func _reach() -> void:
	_stale = false
	_level.clear()
	if pipes.is_empty():
		return
	var q := [int(tower.get("pipe", 0))]
	_level[q[0]] = 0
	var i := 0
	while i < q.size():
		var p: int = q[i]
		i += 1
		for k in 2:
			if opening(int(pipes[p].v[k])) <= 0.0:
				continue
			var n := int(pipes[p].a if k == 0 else pipes[p].b)
			for o: int in _reached(p, n):
				if _level.has(o):
					continue
				var end := 0 if int(pipes[o].a) == n else 1
				if opening(int(pipes[o].v[end])) > 0.0:
					_level[o] = _level[p] + 1
					q.append(o)
	_stand_heads()


## The mains a main is joined to at one of its ends. Where two pressure zones meet, those of the other are not.
func _by(p: int, n: int) -> Array:
	return _at[n] if zones.is_empty() else _at[n].filter(func(o: int) -> bool: return pipes[o].c == pipes[p].c)


## Those, and the ones that a station lets water through to.
func _reached(p: int, n: int) -> Array:
	var l := _by(p, n)
	for s: int in _links.get(n, []):
		if int(stations[s].a) == p and passes(s):
			l = l + [int(stations[s].b)]
	return l


func passes(s: int) -> bool:
	return float(valve_set.get(s, 1.0)) > 0.0


func set_station(s: int, to: float) -> void:
	if absf(to - 1.0) < 0.005:
		valve_set.erase(s)
	else:
		valve_set[s] = to
	_stale = true


## How high the water of each patch of mains stands. A valve that is stuck open lets the zone above press on the one
## below, and one that gives nothing leaves the others to feed it alone, which costs pressure.
func _stand_heads() -> void:
	_heads.clear()
	for s in stations.size():
		var q: Dictionary = stations[s]
		var c := int(pipes[int(q.b)].c)
		if _heads.has(c):
			continue
		var all := stations.filter(func(o: Dictionary) -> bool: return int(pipes[int(o.b)].c) == c)
		var most := 0.0
		var lost := 0.0
		for o: Dictionary in all:
			var x := float(valve_set.get(stations.find(o), 1.0)) if fed(int(o.a)) else 0.0
			most = maxf(most, _behind(o, x))
			lost += clampf(1.0 - x, 0.0, 1.0) / all.size()
		_heads[c] = most - LOST_FEED * lost


## How high the water stands behind a station that gives this share of what it is set for.
func _behind(q: Dictionary, x: float) -> float:
	var y: float = q.p[1] + OVER_GAUGE
	var set_: float = zones[int(pipes[int(q.b)].z)].head
	return minf(y + (set_ - y) * x, maxf(set_, _head(int(q.a))) if q.k == "prv" else set_)


func _head(p: int) -> float:
	if zones.is_empty():
		return float(tower.get("top", 120.0))
	return _heads.get(int(pipes[p].c), float(zones[int(pipes[p].z)].head))


## What the two gauges in a station read, with its valves open.
func ahead_of(s: int) -> float:
	return static_psi(int(stations[s].a), stations[s].p[1])


func behind(s: int, x := 1.0) -> float:
	return maxf(0.0, (_behind(stations[s], x) - OVER_GAUGE - float(stations[s].p[1])) * PSI)


func fed(p: int) -> bool:
	if _stale:
		_reach()
	return _level.has(p)


## Whether water can get in by one end: the neighbours there are fed without passing through this main.
func static_psi(p: int, y: float) -> float:
	if not fed(p):
		return 0.0
	return maxf(20.0, (_head(p) - OVER_GAUGE - y) * PSI)


## What is drawn from a main, in gallons a minute.
func drawn(p: int) -> float:
	var sum: float = losses.get(p, 0.0)
	for h: int in hyd_open:
		if int(hydrants[h][5]) == p and not hyd_shut.has(h):
			sum += 1100.0 * float(hyd_open[h])
	for h: int in broken:
		if int(hydrants[h][5]) == p and not hyd_shut.has(h):
			sum += float(broken[h])
	return sum


## How well a main is fed: by one end or two, through valves that are wide open or nearly shut, and its size.
func supply(p: int) -> float:
	var best := 0.0
	for k in 2:
		var x := opening(int(pipes[p].v[k]))
		var n := int(pipes[p].a if k == 0 else pipes[p].b)
		if x <= 0.0 or not _by(p, n).any(func(o: int) -> bool: return o != p and fed(o)) and not _links.get(n, []).any(func(s: int) -> bool: return int(stations[s].b) == p and passes(s) and fed(int(stations[s].a))):
			continue
		best += 1.0 if x > THROTTLE else pow(x / THROTTLE, 1.5) * 0.09 + 0.01
	return best * pow(float(pipes[p].d) / 8.0, 1.6) * 1000.0


func psi(p: int, y: float) -> float:
	var st := static_psi(p, y)
	if st <= 0.0:
		return 0.0
	# Every gallon drawn here costs pressure here, and a little of it next door.
	var q := drawn(p)
	var s := maxf(supply(p), 25.0)
	var fall := st * minf(0.96, pow(q / s, 1.85) * 0.5)
	for n: float in [pipes[p].a, pipes[p].b]:
		for o: int in _by(p, int(n)):
			if o != p:
				fall += st * minf(0.5, pow(drawn(o) / maxf(supply(o), 25.0), 1.85) * 0.12)
	return maxf(st - fall, 2.0 if q > 0.0 else 0.0)


## What comes out of a hydrant's nozzle: gallons a minute, from the pressure behind it.
func flow(h: int) -> float:
	var p := int(hydrants[h][5])
	var x: float = hyd_open.get(h, 0.0)
	if x <= 0.0 or hyd_shut.has(h):
		return 0.0
	return NOZZLE * sqrt(maxf(psi(p, hydrants[h][1]) * 0.6, 0.0)) * x


## The hydrant that is opened when this one is tested: the next one on the same main, or itself where it is the only one.
func partner(h: int) -> int:
	var best := h
	var least := INF
	for o: int in _hyds.get(int(hydrants[h][5]), []):
		var d := hydrant_at(o).distance_squared_to(hydrant_at(h))
		if o != h and d < least:
			least = d
			best = o
	return best


## Gallons a minute with 20 psi left in the main, from the pressure at rest, the pressure while the next one runs, and what
## that one gives: none where there is no more than 20 psi to begin with.
static func at_twenty(rest: float, running: float, gpm: float) -> float:
	return gpm * pow(maxf(0.0, rest - 20.0) / maxf(0.5, rest - running), 0.54)


## The same without a test, for a net where every valve is open and nothing runs.
func rated(h: int) -> float:
	var p := int(hydrants[h][5])
	var y: float = hydrants[h][1]
	var next := partner(h)
	var rest := psi(p, y)
	hyd_open[next] = 1.0
	var out := at_twenty(rest, psi(p, y), flow(next))
	hyd_open.erase(next)
	return out


## The class of a hydrant by that, as NFPA 291 has them: 0 light blue, 1 green, 2 orange, 3 red.
static func class_of(gpm: float) -> int:
	return 0 if gpm >= 1500.0 else (1 if gpm >= 1000.0 else (2 if gpm >= 500.0 else 3))


## Whether a job can be worked there: enough pressure at rest, and enough water from an open hydrant to test or flush.
func serves(p: int, y: float) -> bool:
	var st := static_psi(p, y)
	if st < MIN_PSI:
		return false
	var left := st * (1.0 - minf(0.96, pow(1100.0 / maxf(supply(p), 25.0), 1.85) * 0.5))
	return NOZZLE * sqrt(left * 0.6) >= MIN_FLOW


## Every valve that has to close to cut a main off: those at its own two ends, and where it has none, the
## next ones on.
func cut_off(p: int) -> Array:
	var out := []
	var seen := {p: true}
	var q := [p]
	while not q.is_empty() and seen.size() < 12:
		var x: int = q.pop_back()
		for k in 2:
			var v := int(pipes[x].v[k])
			if v >= 0:
				if v not in out:
					out.append(v)
				continue
			var n := int(pipes[x].a if k == 0 else pipes[x].b)
			for o: int in _by(x, n):
				if seen.has(o):
					continue
				var end := 0 if int(pipes[o].a) == n else 1
				if int(pipes[o].v[end]) >= 0:
					if int(pipes[o].v[end]) not in out:
						out.append(int(pipes[o].v[end]))
				else:
					seen[o] = true
					q.append(o)
	return out


func nearest_hydrants(p: int, at: Vector3, count := 2) -> Array:
	var l: Array = _hyds.get(p, []).duplicate()
	if l.size() < count:
		for n: float in [pipes[p].a, pipes[p].b]:
			for o: int in _by(p, int(n)):
				if o != p:
					for h: int in _hyds.get(o, []):
						if h not in l:
							l.append(h)
	l.sort_custom(func(a: int, b: int) -> bool: return hydrant_at(a).distance_squared_to(at) < hydrant_at(b).distance_squared_to(at))
	return l.slice(0, count)


func reset() -> void:
	open.clear()
	hyd_open.clear()
	hyd_shut.clear()
	losses.clear()
	broken.clear()
	dirt.clear()
	valve_set.clear()
	_stale = true
