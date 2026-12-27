class_name Streets
extends RefCounted
## The street network as the map builder wrote it (tools/world/regions.mjs). world.json is read whole: junctions,
## streets, signals, and what each lane leads to. How a lane runs, point by point, is most of the data and is only
## needed near somebody: that comes from regions.bin, a square kilometer at a time, on a worker thread as somebody
## comes near. Whoever asks for a line that is not here yet gets it at once, and waits for it.
##
## The network itself stays a plain Dictionary; its "lines" entry is this. A small one made for a test may carry the
## points of its lanes in `p` instead, as every map did before.

const AHEAD := 900.0                # metres round a place in which the lines are fetched

var net: Dictionary
var waited := 0                     # regions somebody had to wait for
var _path := ""
var _size := 1000.0
var _half := 5000.0
var _lines := {}                    # lane -> how it runs
var _ways := {}                     # lane -> how each way on from it runs
var _roads := {}                    # junction -> the middle of its pavement and then its edge, all the way round
var _has := {}                      # region -> true, or the number of its task
var _got := {}                      # region -> what a thread has read of it
var _lock := Mutex.new()


static func read(dir: String) -> Dictionary:
	var n: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("world.json")))
	if n.has("regions"):
		var s := Streets.new()
		s._path = dir.path_join("regions.bin")
		s._size = n.regions.size
		s._half = n.half
		# Not a counted link, or the two would keep each other alive.
		s.net = {"at": n.regions.at, "nodes": n.nodes, "edges": n.edges, "signals": n.signals, "lanes": n.lanes}
		n.lines = s
	return n


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for r: String in _has:
			if _has[r] is int:
				WorkerThreadPool.wait_for_task_completion(_has[r])


# ---------------------------------------------------------------- what others ask

## How a lane runs. A copy, as everything here is, or whoever takes a point out of it would take it from everybody's. It costs
## nothing until somebody does.
static func lane(n: Dictionary, id: int) -> PackedVector3Array:
	var d: Dictionary = n.lanes[id]
	if d.has("p"):
		return _points(d.p)
	var s: Streets = n.lines
	if not s._lines.has(id):
		s._need(s._of_edge(int(d.e)))
	return s._lines[id].duplicate()


## How its way on across the junction runs, by its place in the lane's `next`.
static func way(n: Dictionary, id: int, k: int) -> PackedVector3Array:
	var d: Dictionary = n.lanes[id]
	if d.next[k].has("p"):
		return _points(d.next[k].p)
	var s: Streets = n.lines
	if not s._ways.has(id):
		s._need(s._of_edge(int(d.e)))
	return s._ways[id][k].duplicate()


## The line a rider follows along a street that has something for bicycles, each way.
static func bike(n: Dictionary, e: int, back: int) -> PackedVector3Array:
	var b: Dictionary = n.edges[e].bike
	if not b.has("t"):
		(n.lines as Streets)._need((n.lines as Streets)._of_edge(e))
	return _points(b.t[back]) if b.t[back] is Array else b.t[back].duplicate()


## The height of a junction at a place, as it is drawn: its pavement, and the sidewalk at its corners. NAN out in a street that
## comes to it, and on a map built before it was written down.
const WALK := 0.18                   # how far a sidewalk is over the edge of the pavement

static func road(n: Dictionary, node: int, at: Vector3) -> float:
	var s: Streets = n.get("lines")
	if s == null:
		return NAN
	if not s._roads.has(node):
		var key := s._key(n.nodes[node].p[0], n.nodes[node].p[2])
		if s.net.at.has(key) and not (s._has.get(key) is bool):
			s._need(key)
		if not s._roads.has(node):
			s._roads[node] = PackedVector3Array()
	var r: PackedVector3Array = s._roads[node]
	var to := Vector2(at.x, at.z)
	for i in range(1, r.size()):
		var a := r[0]
		var b := r[i]
		var c := r[i + 1] if i + 1 < r.size() else r[1]
		var u := Vector2(b.x - a.x, b.z - a.z)
		var v := Vector2(c.x - a.x, c.z - a.z)
		var d := u.cross(v)
		if absf(d) < 0.000001:
			continue
		var q := to - Vector2(a.x, a.z)
		var f := q.cross(v) / d
		var g := u.cross(q) / d
		if f > -0.001 and g > -0.001 and f + g < 1.001:
			return a.y + (b.y - a.y) * f + (c.y - a.y) * g
	# Beside it: over the kerb, unless the nearest edge is where a street begins.
	var e := _edge(n, node, r, to)
	return e[0].y + WALK * smoothstep(0.0, 0.5, e[1]) if not e.is_empty() else NAN


## The nearest place on the kerb round a junction and how far off it is; empty far off, and by the way into a street.
static func _edge(n: Dictionary, node: int, r: PackedVector3Array, to: Vector2) -> Array:
	var near := 12.0
	var edge := Vector3.INF
	for i in range(1, r.size()):
		var a := r[i]
		var b := r[i % (r.size() - 1) + 1]
		var q := Geometry2D.get_closest_point_to_segment(to, Vector2(a.x, a.z), Vector2(b.x, b.z))
		var d := q.distance_to(to)
		if d < near:
			near = d
			edge = a.lerp(b, Vector2(a.x, a.z).distance_to(q) / maxf(Vector2(b.x - a.x, b.z - a.z).length(), 0.001))
	if edge == Vector3.INF:
		return []
	var from := Vector2(edge.x - r[0].x, edge.z - r[0].z)
	for l: Dictionary in n.nodes[node].legs:
		if from.dot(Vector2(l.d[0], l.d[1])) > float(l.cut) - 0.7:
			return []
	return [edge, near]


## Moves a line through a junction off its corners, but for the first and the last point: `by` meters stay clear of the kerb.
static func off_kerb(n: Dictionary, node: int, pts: PackedVector3Array, by: float) -> void:
	road(n, node, pts[0])                  # it is read by now, if there is one
	var s: Streets = n.get("lines")
	if s == null or s._roads[node].is_empty():
		return
	var r: PackedVector3Array = s._roads[node]
	var ring := PackedVector2Array()
	for i in range(1, r.size()):
		ring.append(Vector2(r[i].x, r[i].z))
	for i in range(1, pts.size() - 1):
		var at := Vector2(pts[i].x, pts[i].z)
		var e := _edge(n, node, r, at)
		if e.is_empty():
			continue
		var inside := Geometry2D.is_point_in_polygon(at, ring)
		if (inside and e[1] >= by) or e[1] < 0.001:
			continue
		var to_edge := (Vector2(e[0].x, e[0].z) - at) / float(e[1])
		at += to_edge * (float(e[1]) - by if inside else float(e[1]) + by)
		pts[i] = Vector3(at.x, pts[i].y, at.y)


## The ways people come along to each end of a signal's crosswalks are there.
static func walks(n: Dictionary, signal_: Dictionary) -> void:
	if not signal_.crosswalks.is_empty() and not signal_.crosswalks[0].has("on"):
		(n.lines as Streets)._need((n.lines as Streets)._key(signal_.p[0], signal_.p[2]))


static func _points(flat: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(flat.size() / 3)
	for i in out.size():
		out[i] = Vector3(flat[i * 3], flat[i * 3 + 1], flat[i * 3 + 2])
	return out


## Fetches what is near a place, before anybody asks.
func near(at: Vector3) -> void:
	_take()
	var a := _square(at.x - AHEAD, at.z - AHEAD)
	var b := _square(at.x + AHEAD, at.z + AHEAD)
	for z in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var r := "%d_%d" % [x, z]
			if not _has.has(r) and net.at.has(r):
				_has[r] = WorkerThreadPool.add_task(First.of("streets", _read.bind(r)))


# ---------------------------------------------------------------- the regions

func _square(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x + _half) / _size), floori((z + _half) / _size))


func _key(x: float, z: float) -> String:
	var q := _square(x, z)
	return "%d_%d" % [q.x, q.y]


func _of_edge(e: int) -> String:
	var p: Array = net.nodes[int(net.edges[e].a)].p
	return _key(p[0], p[2])


func _need(r: String) -> void:
	if _has.get(r) is int:
		WorkerThreadPool.wait_for_task_completion(_has[r])
	elif not _has.has(r):
		_read(r)
	waited += 1
	_has[r] = true
	_lock.lock()
	var got: Array = _got[r]
	_got.erase(r)
	_lock.unlock()
	_put(got)


## Whatever the threads have finished.
func _take() -> void:
	_lock.lock()
	var some := _got
	_got = {}
	_lock.unlock()
	for r: String in some:
		WorkerThreadPool.wait_for_task_completion(_has[r])
		_has[r] = true
		_put(some[r])


func _put(got: Array) -> void:
	_lines.merge(got[0])
	_ways.merge(got[1])
	_roads.merge(got[4])
	for b: Array in got[2]:
		net.edges[b[0]].bike.t = [b[1], b[2]]
	for q: Array in got[3]:
		var list: Array = net.signals[int(q[0])].crosswalks
		for i in list.size():
			list[i].on = q[1][i]


## On a worker thread, or on the main one when somebody waits.
func _read(r: String) -> void:
	var file := FileAccess.open(_path, FileAccess.READ)
	file.seek(int(net.at[r][0]))
	var f := PackFile.open(file.get_buffer(int(net.at[r][1])))
	var lines := {}
	var ways := {}
	var bikes := []
	var at := 0
	for l: Array in f.head.lanes:
		var on: Array[PackedVector3Array] = []
		for i in range(1, l.size()):
			var n := int(l[i]) * 12
			on.append(f._part(at, n).to_vector3_array())
			at += n
		lines[int(l[0])] = on.pop_front()
		ways[int(l[0])] = on
	for b: Array in f.head.bikes:
		var both := [int(b[0])]
		for i in 2:
			var n := int(b[i + 1]) * 12
			both.append(f._part(at, n).to_vector3_array())
			at += n
		bikes.append(both)
	var roads := {}
	for q: Array in f.head.get("roads", []):
		var n := int(q[1]) * 12
		roads[int(q[0])] = f._part(at, n).to_vector3_array()
		at += n
	_lock.lock()
	_got[r] = [lines, ways, bikes, f.head.on, roads]
	_lock.unlock()
