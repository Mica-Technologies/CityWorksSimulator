class_name WaterNet
extends RefCounted
## The water under the city, as it runs: which mains the tower still reaches through open valves, what the
## pressure is in each, and what it falls to when water is drawn or lost. Built from the map's `water`.

const PSI := 1.422                  # pounds per square inch for each metre of water above
const SQUARE := 64.0                 # metres: how the valves and hydrants are sorted by place
const NOZZLE := 29.83 * 0.9 * 6.25    # gallons a minute from a hydrant, by the root of the pressure behind it
const MIN_PSI := 35.0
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
var _at := {}                        # node -> pipes there
var _hyds := {}                      # pipe -> hydrants on it
var _lids := {}                      # pipe -> manholes over it
var _valves_in := {}                 # square -> valves in it
var _hyds_in := {}                   # square -> hydrants in it
var _level := {}                     # pipe -> how many mains from the tower, those it reaches
var _stale := true


func setup(net: Dictionary) -> void:
	var w: Dictionary = net.get("water", {})
	pipes = w.get("pipes", [])
	valves = w.get("valves", [])
	hydrants = w.get("hydrants", [])
	covers = w.get("manholes", [])
	tower = w.get("tower", {}) if w.get("tower") else {}
	edges = net.edges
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
			for o: int in _at[n]:
				if _level.has(o):
					continue
				var end := 0 if int(pipes[o].a) == n else 1
				if opening(int(pipes[o].v[end])) > 0.0:
					_level[o] = _level[p] + 1
					q.append(o)


func fed(p: int) -> bool:
	if _stale:
		_reach()
	return _level.has(p)


## Whether water can get in by one end: the neighbours there are fed without passing through this main.
func static_psi(p: int, y: float) -> float:
	if not fed(p):
		return 0.0
	return maxf(20.0, (float(tower.get("top", 120.0)) - 3.0 - y) * PSI)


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
		if x <= 0.0 or not _at[n].any(func(o: int) -> bool: return o != p and fed(o)):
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
		for o: int in _at[int(n)]:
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
			for o: int in _at[n]:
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
			for o: int in _at[int(n)]:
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
	_stale = true
