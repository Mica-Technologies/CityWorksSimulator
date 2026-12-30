class_name MetroNet
extends RefCounted
## The metro lines of a map as plain data: tracks, blocks, signals and stations, read from metro.json (tools/world/metro.mjs),
## and the ways trains can take over them.

const MPH := 0.44704
const TRAIN := 90.0        # five cars
const STOP := 3.0          # from the stop mark to the end of the platform


class Track:
	var id := ""
	var line := ""
	var kind := ""                  # main, link or yard
	var k := 0
	var zone := ""
	var a: Array = []               # what it joins: [track, where on it]
	var b: Array = []
	var length := 0.0
	var pts := PackedVector3Array()
	var s := PackedFloat32Array()
	var limits: Array = []          # [from, to, mph]
	var box: Array = []             # [from, to] under a roof

	func seg(u: float) -> int:
		return clampi(s.bsearch(u) - 1, 0, pts.size() - 2)

	func at(u: float) -> Vector3:
		var i := seg(u)
		return pts[i].lerp(pts[i + 1], (u - s[i]) / maxf(0.001, s[i + 1] - s[i]))

	func dir(u: float) -> Vector3:
		var i := seg(u)
		return (pts[i + 1] - pts[i]).normalized()

	func roofed(u: float) -> bool:
		for q: Array in box:
			if u >= q[0] and u <= q[1]:
				return true
		return false


class Station:
	var id := ""
	var name := ""
	var line := ""
	var kind := ""
	var open := false
	var end := ""
	var below := ""
	var street := ""
	var c := Vector3.ZERO           # the middle, at the top of the rail
	var d := Vector3.FORWARD
	var r := Vector3.RIGHT
	var at: Array = []              # by track: [from, to, side of the track the platform is on]
	var ways: Array = []            # ways in: {street, p, stair, foot, hall}
	var steps: Array = []           # stairs: [low, high]
	var gates: Array = []
	var lifts: Array = []           # elevators: {p, f, low, high, street}; maps from before them have none

	func to_local(p: Vector3) -> Vector3:   # along, above the rail, to the right
		var v := p - c
		return Vector3(v.dot(d), v.y, v.dot(r))

	func place(along: float, up: float, side: float) -> Vector3:
		return c + d * along + r * side + Vector3(0, up, 0)


var data := {}
var name := ""
var tracks := {}
var lines := {}                     # id: {name, letter, color, stations, zones}
var stations := {}
var main := ""                       # the line with the yard
var blocks: Array = []              # {t, a, b, what}
var signals: Array = []             # {t, s, way, home, guards, next}
var _by_track := {}
var _changes := {}


static func open(dir: String) -> MetroNet:
	var f := dir.path_join("metro.json")
	if not FileAccess.file_exists(f):
		return null
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not d is Dictionary:
		return null
	var n := MetroNet.new()
	n._read(d)
	return n


static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _read(d: Dictionary) -> void:
	data = d
	name = d.name
	for l: Dictionary in d.lines:
		lines[l.id] = l
	for q: Dictionary in d.tracks:
		var t := Track.new()
		t.id = q.id
		t.line = q.line
		t.kind = q.kind
		t.k = int(q.k) if q.get("k") != null else 0
		t.zone = str(q.get("zone", ""))
		t.a = q.get("a", []) if q.get("a") != null else []
		t.b = q.get("b", []) if q.get("b") != null else []
		t.limits = q.limits
		t.box = q.box
		var u := 0.0
		for i in q.pts.size() / 3:
			var p := Vector3(q.pts[i * 3], q.pts[i * 3 + 1], q.pts[i * 3 + 2])
			if i > 0:
				u += p.distance_to(t.pts[i - 1])
			t.pts.append(p)
			t.s.append(u)
		t.length = u
		tracks[t.id] = t
	for q: Dictionary in d.stations:
		var s := Station.new()
		for k: String in ["id", "name", "line", "kind", "open", "end", "below", "street", "at", "ways"]:
			s.set(k, q[k])
		s.c = v3(q.c)
		s.d = Vector3(q.d[0], 0, q.d[1])
		s.r = Vector3(-s.d.z, 0, s.d.x)
		for w: Array in q.steps:
			s.steps.append([v3(w[0]), v3(w[1])])
		for g: Array in q.get("gates", []):
			s.gates.append(v3(g))
		s.lifts = q.get("lifts", [])
		stations[s.id] = s
		if s.below != "":
			_changes[s.id] = true
			_changes[s.below] = true
	main = stations[d.depot.station].line if d.get("depot") else d.lines[0].id
	blocks = d.blocks
	for i in blocks.size():
		var b: Dictionary = blocks[i]
		b.res = b.what if b.what.begins_with("x:") else ("" if b.what in ["yard", "tail"] else "b%d" % i)
		if not _by_track.has(b.t):
			_by_track[b.t] = []
		_by_track[b.t].append(b)
	for s: Dictionary in d.signals:
		signals.append({"t": s.t, "s": float(s.s), "way": int(s.way), "home": s.get("home", false) == true, "guards": res_at(s.t, s.s + 2.0 * s.way), "next": _next(s.t, s.s + 2.0 * s.way, int(s.way))})


func res_at(t: String, s: float) -> String:
	for b: Dictionary in _by_track.get(t, []):
		if s >= b.a and s < b.b:
			return b.res
	return ""


func _next(t: String, s: float, way: int) -> String:
	for b: Dictionary in _by_track.get(t, []):
		if s >= b.a and s < b.b:
			return res_at(t, b.b + 2.0 if way > 0 else b.a - 2.0)
	return ""


## The stations of a line, in the order a train going `way` meets them.
func stops(line: String, way: int) -> Array:
	var l: Array = lines[line].stations.duplicate()
	if way < 0:
		l.reverse()
	return l


func last(line: String, way: int) -> Station:
	return stations[stops(line, way)[-1]]


## Where one can change lines: the station itself, or the one it lies below or above.
func meets(id: String) -> bool:
	return _changes.has(id)


## Which way a line runs on the whole, from its first station to its last: "south".
func heading(line: String) -> String:
	var l: Array = lines[line].stations
	var v: Vector3 = stations[l[-1]].c - stations[l[0]].c
	return ("east" if v.x > 0.0 else "west") if absf(v.x) > absf(v.z) else ("south" if v.z > 0.0 else "north")


## The stations the operator's runs go between, and the words for them. The trains leave the yard at the last station of
## the main line, and are taken over where the lines meet, or halfway where they do not. A map may choose for itself: `texts`.
func runs(own := {}) -> Dictionary:
	var l: Array = lines[main].stations
	var n := l.size()
	var i := n / 2
	for k in range(1, n - 1):
		if meets(l[k]):
			i = k
			break
	var o := {"line": main, "yard": l[-1], "out": l[0], "first": l[maxi(0, n - 4)], "meet": l[i], "past": l[mini(i + 1, n - 2)], "work": l[clampi(n - 4, i, n - 2)]}
	o.merge(own, true)
	var to := heading(main)
	var w := {"line": lines[main].name, "to": to, "from": {"east": "west", "west": "east", "north": "south", "south": "north"}[to]}
	for k: String in ["yard", "out", "first", "meet", "past", "work"]:
		w[k] = stations[o[k]].name
	w.count = ["two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"][clampi(n - l.find(o.first) - 2, 0, 8)]
	w.power = str(own.get("power", "%s of %s" % [to, w.meet]))
	# The other line: the one that is met there, or any there is.
	var also: Array = stations.values().filter(func(s: Station) -> bool: return s.line != main and (s.below == o.meet or s.id == stations[o.meet].below))
	var other: String = also[0].line if not also.is_empty() else str(lines.keys().filter(func(k: String) -> bool: return k != main).pop_front())
	if lines.has(other):
		var m: Array = lines[other].stations
		o.merge({"other": other, "other_meet": also[0].id if not also.is_empty() and also[0].id != m[-1] else m[m.size() / 2], "other_end": m[-1]})
		w.merge({"other": lines[other].name, "other_to": heading(other), "other_meet": stations[o.other_meet].name, "other_end": stations[o.other_end].name})
	o.words = w
	return o


## The way for a train: from the platform track `from` at one end of a line to platform track `to` at the other; "yard3" ends in the yard.
func route(line: String, way: int, from: int, to: int, yard := "") -> MetroPath:
	var p := MetroPath.new()
	p.net = self
	var run := 0 if way > 0 else 1                   # trains keep to the right
	var m: Array[Track] = [tracks[line + "0"], tracks[line + "1"]]
	var first: String = lines[line].zones[0 if way > 0 else 1]
	var other: String = lines[line].zones[1 if way > 0 else 0]
	var e := last(line, way)
	var stop: Array = e.at[to]
	var end: float = (float(stop[1]) + 5.0) if way > 0 else (float(stop[0]) - 5.0)
	var begin := 0.0 if way > 0 else m[from].length
	if from != run:
		var q := tracks[first + "q"] as Track
		if way > 0:
			p.add(m[1], begin, q.a[1])
			p.add(q, 0.0, q.length)
			begin = q.b[1]
		else:
			p.add(m[0], begin, q.b[1])
			p.add(q, q.length, 0.0)
			begin = q.a[1]
	if to != run:
		var q := tracks[other + "p"] as Track
		if way > 0:
			p.add(m[0], begin, q.a[1])
			p.add(q, 0.0, q.length)
			begin = q.b[1]
		else:
			p.add(m[1], begin, q.b[1])
			p.add(q, q.length, 0.0)
			begin = q.a[1]
	if yard != "":
		p.add(m[to], begin, m[to].length)
		p.add(tracks[yard], 0.0, tracks[yard].length - 12.0)
	else:
		p.add(m[to], begin, end)
	p.finish()
	return p


## Out of the yard, through the platform at the end of the line and all the way to the other end.
func from_yard(yard: String, line: String) -> MetroPath:
	var r := route(line, -1, 1, 1)
	var p := MetroPath.new()
	p.net = self
	p.add(tracks[yard], tracks[yard].length, 0.0)
	for l: Array in r.legs:
		p.add(l[0], l[1], l[2])
	p.finish()
	return p


## The station a place is in or right above, or null.
func near_station(p: Vector3, far := 60.0) -> Station:
	var best: Station = null
	var least := far
	for s: Station in stations.values():
		var q := s.to_local(p)
		var d := maxf(maxf(absf(q.x) - 48.0, 0.0), maxf(absf(q.z) - 8.0, 0.0))
		# Where two cross, the one whose floor is nearer.
		d += absf(clampf(q.y, 0.0, 12.0) - q.y) * 0.5 + (0.5 if s.below != "" and q.y > 5.0 else 0.0)
		if d < least:
			least = d
			best = s
	return best
