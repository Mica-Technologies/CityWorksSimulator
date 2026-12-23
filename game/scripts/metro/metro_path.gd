class_name MetroPath
extends RefCounted
## The way ahead of one train: pieces of track end to end, measured from the first. What it needs to know about it is worked out
## once: the speed allowed at each place, the stops, and the blocks in the order they come.

const CELL := 5.0
const EASE := 0.55                  # how hard a limit ahead is braked for

var net: MetroNet
var legs: Array = []                # [track, from, to]
var starts := PackedFloat32Array()
var length := 0.0
var stops: Array = []               # {id, x, a, b, side}: where the head stands, the platform, and its side (1 right, -1 left)
var parts: Array = []               # {res, a, b, what}: blocks in order
var slow: Array = []                # [track, from, to, mph]: put up for a time
var _first := 0
var _cap := PackedFloat32Array()    # the limit at each place, metres a second
var _ahead := PackedFloat32Array()  # and with those ahead braked for


func add(t: MetroNet.Track, from: float, to: float) -> void:
	if absf(to - from) < 0.01:
		return
	legs.append([t, from, to])
	starts.append(length)
	length += absf(to - from)


func finish() -> void:
	_blocks()
	_stops()
	limits()


func leg(x: float) -> int:
	for i in range(starts.size() - 1, 0, -1):
		if x >= starts[i]:
			return i
	return 0


## [track, where on it, which way it is run].
func where(x: float) -> Array:
	var i := leg(x)
	var l: Array = legs[i]
	var way := 1.0 if l[2] > l[1] else -1.0
	return [l[0], l[1] + way * (x - starts[i]), way]


func at(x: float) -> Vector3:
	var w := where(x)
	return w[0].at(w[1])


## Where a place on a track is on this way, or -1.
func find(track: String, s: float) -> float:
	for i in legs.size():
		var l: Array = legs[i]
		if l[0].id == track and s >= minf(l[1], l[2]) - 0.5 and s <= maxf(l[1], l[2]) + 0.5:
			return starts[i] + absf(s - l[1])
	return -1.0


func roofed(x: float) -> bool:
	var w := where(x)
	return w[0].roofed(w[1])


## The first block a train with its tail here is in, or has ahead of it.
func first(tail: float) -> int:
	while _first > 0 and parts[_first - 1].b > tail:
		_first -= 1
	while _first < parts.size() - 1 and parts[_first].b <= tail:
		_first += 1
	return _first


func _span(i: int, from: float, to: float) -> Array:
	var l: Array = legs[i]
	var a := maxf(from, minf(l[1], l[2]))
	var b := minf(to, maxf(l[1], l[2]))
	if b - a < 0.05:
		return []
	return [starts[i] + a - l[1], starts[i] + b - l[1]] if l[2] > l[1] else [starts[i] + l[1] - b, starts[i] + l[1] - a]


func _blocks() -> void:
	parts = []
	for i in legs.size():
		var t: MetroNet.Track = legs[i][0]
		var list := []
		if t.kind == "link":
			list.append({"res": "x:" + t.zone, "a": starts[i], "b": starts[i] + absf(legs[i][2] - legs[i][1]), "what": "x:" + t.zone})
		elif t.kind == "yard":
			list.append({"res": "", "a": starts[i], "b": starts[i] + absf(legs[i][2] - legs[i][1]), "what": "yard"})
		else:
			for b: Dictionary in net._by_track[t.id]:
				var q := _span(i, b.a, b.b)
				if not q.is_empty():
					list.append({"res": b.res, "a": q[0], "b": q[1], "what": b.what})
			list.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.a < q.a)
		for b: Dictionary in list:
			if not parts.is_empty() and parts[-1].res == b.res:
				parts[-1].b = b.b
			else:
				parts.append(b)


func _stops() -> void:
	stops = []
	for i in legs.size():
		var t: MetroNet.Track = legs[i][0]
		if t.kind != "main":
			continue
		for s: MetroNet.Station in net.stations.values():
			if s.line != t.line:
				continue
			var p: Array = s.at[t.k]
			var q := _span(i, p[0], p[1])
			if q.is_empty() or q[1] - q[0] < 90.0:
				continue
			stops.append({"id": s.id, "x": q[1] - MetroNet.STOP, "a": q[0], "b": q[1], "side": int(p[2]) * (1 if legs[i][2] > legs[i][1] else -1)})
	stops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.x < b.x)


func limits() -> void:
	var n := int(length / CELL) + 2
	_cap.resize(n)
	_cap.fill(50.0 * MetroNet.MPH)
	for i in legs.size():
		var t: MetroNet.Track = legs[i][0]
		var all := t.limits.duplicate()
		for q: Array in slow:
			if q[0] == t.id:
				all.append([q[1], q[2], q[3]])
		for l: Array in all:
			var q := _span(i, l[0], l[1])
			if q.is_empty():
				continue
			for k in range(maxi(0, floori(q[0] / CELL)), mini(n, ceili(q[1] / CELL) + 1)):
				_cap[k] = minf(_cap[k], float(l[2]) * MetroNet.MPH)
	# The whole train has to be past a limit before it can go faster.
	var tail := _cap.duplicate()
	var w := int(MetroNet.TRAIN / CELL)
	for k in n:
		for j in range(maxi(0, k - w), k):
			tail[k] = minf(tail[k], _cap[j])
	_cap = tail
	_ahead = _cap.duplicate()
	for k in range(n - 2, -1, -1):
		_ahead[k] = minf(_ahead[k], sqrt(_ahead[k + 1] * _ahead[k + 1] + 2.0 * EASE * CELL))


func cap(x: float) -> float:
	return _cap[clampi(int(x / CELL), 0, _cap.size() - 1)]


func ahead(x: float) -> float:
	return _ahead[clampi(ceili(x / CELL), 0, _ahead.size() - 1)]


## The rise from the tail of a train to its head, as a part of its length.
func grade(x: float) -> float:
	return (at(minf(x, length)).y - at(maxf(0.0, x - MetroNet.TRAIN)).y) / MetroNet.TRAIN
