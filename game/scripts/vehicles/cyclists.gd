class_name Cyclists
extends Node3D
## People on bicycles near the player. They ride in the lanes and on the path the map gives them, and on small streets
## to the right of the cars. They keep the bicycle signal where there is one, the walk sign where the path has to go
## over at a crosswalk, and the cars' signal everywhere else. A left turn at a signal is made in two stages, by way of
## the box. Traffic runs them, and asks them where a car has to wait.

const RANGE := 300.0
const DROP := 380.0
const SHOWN := 420.0         # farther off than this they are near somebody else, not the player here
const NEAR := 85.0          # within this they are people; beyond it, small shapes
const WIDE := 0.32
const LONG := 0.9           # from the middle to either end
const MIX := [["city", 0.26], ["road", 0.17], ["hybrid", 0.27], ["electric", 0.14], ["cargo", 0.07], ["family", 0.09]]
## How much each kind of place is ridden, for its length.
const DRAW := {"path": 1.7, "protected": 1.6, "buffered": 1.0, "lane": 0.9, "shared": 0.7}
const PLAIN := {"core": 0.25, "side": 0.16, "local": 0.05, "main": 0.15}

class Track:
	var id := 0
	var edge := 0
	var kind := ""                  # the facility, or empty
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()
	var length := 0.0
	var node := 0
	var leg := -1
	var site: SignalSite
	var ap: Dictionary = {}
	var cross := -1                 # it ends on the sidewalk at this crosswalk
	var stops := false
	var next: Array = []            # ways on: {id, to, mv, pts, cum, length, w, hold, wait, node}
	var known := false
	var walks: Array = []           # crossings in the middle of the block: [where to stop before it, where it ends, Crossings.Walk, how far to the right of the middle]
	var rail := -1.0                # where along it the track of the railroad is

class Rider:
	static var made := 0
	var uid := 0
	var track: Track
	var link: Dictionary = {}
	var want: Dictionary = {}
	var s := 0.0
	var v := 0.0
	var acc := 0.0
	var lat := 0.0
	var aside := 0.0                # how far to the right of its line it means to be
	var around := false             # on its way round something that stays put
	var walks := false              # by way of the sidewalk, since the cars left no room
	var cruise := 5.0
	var kind := "city"
	var seed_ := 0
	var go := true                  # may go on past the next line
	var halted := 0                 # as a car's: see HybridDrivers
	var gone_by := -1              # the crossing in the middle of a block at which it has waited long enough
	var line := 999.0               # how far off the line is that it has to stop at
	var waited := 0.0
	var claims := false             # first at a signal that says nothing, and it is their turn: cars let them over
	var stopped := 0.0
	var pos := Vector3.ZERO
	var dir := Vector3.FORWARD
	var front := Vector3.ZERO
	var course := Vector3.FORWARD   # the way its line goes, whichever way the wheels point
	var rear := Vector3.ZERO
	var old_pos := Vector3.ZERO
	var old_dir := Vector3.FORWARD
	var lean := 0.0
	var bars := 0.0
	var bike: Bicycle
	var top := Color.WHITE
	var cars: Array[Traffic.Car] = []    # those near it, as of when they were last looked up
	var beat := 0                        # steps until that is due again
	var of := -1                         # how many there were in all
	var why := ""                        # what it goes slower for, as of the last step

const NOBODY := []
## How hard each kind is ridden off from a stop, m/s². Less and less of it is left toward the pace they ride at, so that a
## plain bicycle makes about 0.76 on the way up to it and an electric one 0.95, as they have been measured.
const PUSH := {"city": 1.30, "road": 1.45, "hybrid": 1.35, "electric": 1.65, "cargo": 1.20, "family": 1.20}
const FADES := 0.7
const LEANS := 2.6           # how hard they take a bend, m/s²: a lean of 15 degrees
const EASES := 1.2           # and slow down for one
const SEEN := 45.0           # how far from the junction those who turn look out for them
const TAIL := 1.45           # from the front wheel, by which its place is counted, to the very back
const WIDTHS := {"car": 1.52, "long": 1.75}      # half a car, half a rider and a foot between them
const TURN := 3.0            # seconds at a dark or flashing signal until cars let somebody over the crosswalk
const EASY := 5.0            # twice how hard a driver brakes for them who saw them in good time
const GIVES_UP := 150.0      # and until somebody no longer believes in a signal that never changes, as on foot

var traffic: Traffic
var walkers: Pedestrians
var list: Array[Rider] = []
var guests: Array[Rider] = []        # players on bicycles: they ride as they like, on no track of ours
var raining := false
var _tracks := {}
var _near: Array = []
var _sum := 0.0
var _on_edge := {}
var _on_node := {}
var _to_node := {}
var _cross := {}
var _sweeps := {}                    # for a car's way and its length: where it is all along, see `_sweep`
var _spans := {}                     # where a car's way and a rider's meet, see `_where`
var _rng := RandomNumberGenerator.new()
var _far: MultiMesh
var _shows: MultiMeshInstance3D
var _told := {}                      # those another player's computer runs: its number for each -> Rider
var _since := 0.0


func setup(t: Traffic) -> void:
	traffic = t
	_rng.seed = 41
	_far = MultiMesh.new()
	_far.transform_format = MultiMesh.TRANSFORM_3D
	_far.use_colors = true
	_far.mesh = _shape()
	_far.instance_count = 40
	_far.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _far
	_shows = mi
	add_child(mi)


## A bicycle and rider in few pieces, to be seen from far off. White takes the colour of their clothes.
static func _shape() -> ArrayMesh:
	var kit := {}
	for z: float in [-0.53, 0.53]:
		var pts := []
		var rs := []
		for i in 13:
			var a := TAU * i / 12.0
			pts.append(Vector3(0, 0.342 + sin(a) * 0.32, z + cos(a) * 0.32))
			rs.append(0.018)
		Hardware.tube(kit, "dull", pts, rs, 4)
	for q: Array in [[Vector3(0, 0.29, 0.07), Vector3(0, 0.80, -0.36)], [Vector3(0, 0.29, 0.07), Vector3(0, 0.80, 0.22)], [Vector3(0, 0.80, -0.36), Vector3(0, 0.34, -0.53)], [Vector3(0, 0.80, 0.22), Vector3(0, 0.34, 0.53)], [Vector3(-0.28, 1.03, -0.30), Vector3(0.28, 1.03, -0.30)]]:
		Hardware.tube(kit, "dark", q, [0.02, 0.02], 4)
	for s: float in [-1.0, 1.0]:
		Hardware.tube(kit, "far_leg", [Vector3(s * 0.08, 0.93, 0.18), Vector3(s * 0.10, 0.80 if s > 0 else 0.62, -0.18), Vector3(s * 0.10, 0.44 if s > 0 else 0.20, 0.03)], [0.085, 0.065, 0.045], 6)
		Hardware.tube(kit, "far_top", [Vector3(s * 0.17, 1.38, -0.02), Vector3(s * 0.25, 1.16, -0.12), Vector3(s * 0.26, 1.05, -0.32)], [0.05, 0.042, 0.035], 5)
	Hardware.tube(kit, "far_top", [Vector3(0, 0.90, 0.20), Vector3(0, 1.15, 0.12), Vector3(0, 1.38, 0.0), Vector3(0, 1.45, -0.02)], [0.13, 0.15, 0.17, 0.06], 8)
	Hardware.tube(kit, "far_skin", [Vector3(0, 1.45, -0.02), Vector3(0, 1.52, -0.05), Vector3(0, 1.62, -0.06), Vector3(0, 1.68, -0.06)], [0.05, 0.085, 0.09, 0.06], 8)
	return Hardware.commit(kit)


# ---------------------------------------------------------------- where they can ride

## A way along one side of a street, by twice its edge and one more when it goes against it; null where nobody rides.
func track(id: int) -> Track:
	if _tracks.has(id):
		return _tracks[id]
	var e: Dictionary = traffic.net.edges[id / 2]
	var back := id % 2
	var t := Track.new()
	t.id = id
	t.edge = id / 2
	t.node = int(e.a if back else e.b)
	if e.get("bike") != null:
		t.kind = e.bike.k
		t.pts = Streets.bike(traffic.net, t.edge, back).duplicate()
		t.cross = int(e.bike.cross[back])
	elif _plain(e) > 0.0:
		# To the right in the last lane.
		var best: Traffic.Lane = null
		for q: int in traffic._of_edge.get(t.edge * 2 + back, []):
			var l := traffic.lane(q)
			if not traffic.net.lanes[q].turn and (best == null or (l.pts[-1] - best.pts[-1]).dot(traffic._side(best)) > 0.0):
				best = l
		if best:
			for i in best.pts.size():
				var f := (best.pts[mini(i + 1, best.pts.size() - 1)] - best.pts[maxi(i - 1, 0)]).normalized()
				t.pts.append(best.pts[i] + Vector3(-f.z, 0, f.x) * 0.9)
	if t.pts.size() < 2:
		_tracks[id] = null
		return null
	for n: int in [int(e.a), int(e.b)]:
		if traffic.signals.by_node.has(n):
			_past(t.pts, traffic.signals.by_node[n], 0)
	t.cum.resize(t.pts.size())
	for i in range(1, t.pts.size()):
		t.length += t.pts[i].distance_to(t.pts[i - 1])
		t.cum[i] = t.length
	for q: Array in traffic.crossed.get(id, []):
		var w: Crossings.Walk = q[3]
		var best := INF
		var s := 0.0
		var o := 0.0
		for i in range(1, t.pts.size()):
			var p := Geometry3D.get_closest_point_to_segment(w.at, t.pts[i - 1], t.pts[i])
			if p.distance_squared_to(w.at) < best:
				best = p.distance_squared_to(w.at)
				s = t.cum[i - 1] + p.distance_to(t.pts[i - 1])
				o = (p - w.at).dot(w.right)
		t.walks.append([s - w.half - 0.8, s + w.half, w, o])
	if traffic.rails.has(t.edge):
		var x: Vector3 = traffic.rails[t.edge].at
		var near := 1e9
		for i in t.pts.size() - 1:
			var q := Geometry3D.get_closest_point_to_segment(x, t.pts[i], t.pts[i + 1])
			if q.distance_to(x) < near:
				near = q.distance_to(x)
				t.rail = t.cum[i] + q.distance_to(t.pts[i])
	var n: Dictionary = traffic.net.nodes[t.node]
	for i in n.legs.size():
		if int(n.legs[i].e) == t.edge and int(n.legs[i].end) == 1 - back:
			t.leg = i
			t.stops = bool(n.legs[i].stops)
	if traffic.signals.by_node.has(t.node):
		t.site = traffic.signals.by_node[t.node]
		for ap: Dictionary in t.site.approaches:
			if int(ap.leg) == t.leg:
				t.ap = ap
	_tracks[id] = t
	return t


## Moves a line clear of the signal's own poles, all but its first and last `keep` points.
static func _past(pts: PackedVector3Array, s: SignalSite, keep: int) -> void:
	for q: Dictionary in s.d.poles:
		var at := Vector2(q.p[0], q.p[2])
		for k in pts.size() - 1:
			var a := Vector2(pts[k].x, pts[k].z)
			var b := Vector2(pts[k + 1].x, pts[k + 1].z)
			var c := Geometry2D.get_closest_point_to_segment(at, a, b)
			var d := c.distance_to(at)
			if d > 0.68 or d < 0.01:
				continue
			var by := (c - at) / d * (0.70 - d)
			for i: int in [k, k + 1]:
				if i >= keep and i < pts.size() - keep:
					pts[i] += Vector3(by.x, 0, by.y)


func _plain(e: Dictionary) -> float:
	return PLAIN.get(e.cls, 0.0)


## The ways on from the end of a track.
func _ways(t: Track) -> Array:
	if t.known:
		return t.next
	t.known = true
	var from: Vector3 = t.pts[-1]
	var f := (t.pts[-1] - t.pts[-2]).normalized()
	var legs: Array = traffic.net.nodes[t.node].legs
	var least: Array = []
	for i in legs.size():
		if i == t.leg:
			continue
		var id := int(legs[i].e) * 2 + int(legs[i].end)
		var o := track(id)
		if o == null or o.length < 12.0 or (t.kind == "path") != (o.kind == "path"):
			continue
		var g := (o.pts[1] - o.pts[0]).normalized()
		var turn := Vector2(f.x, f.z).angle_to(Vector2(g.x, g.z))
		if absf(turn) > 2.5:
			continue
		var mv := "T" if absf(turn) < 0.65 else ("R" if turn > 0.0 else "L")
		var w: float = (1.0 if o.kind != "" else _plain(traffic.net.edges[o.edge])) * {"T": 1.0, "R": 0.45, "L": 0.40}[mv]
		var way := {"id": "%d>%d" % [t.id, id], "to": id, "mv": mv, "w": w, "node": t.node, "edge": t.edge, "hold": -1.0, "wait": {}}
		if mv == "L" and t.site != null:
			# By way of the box, or not at all.
			var box: Array = t.site.d.get("stages", []).filter(func(q: Dictionary) -> bool: return int(q.from) == t.leg and int(q.to) == i)
			if box.is_empty():
				continue
			var b: Dictionary = box[0]
			var at := Vector3(b.p[0], b.p[1], b.p[2])
			way.pts = _curve(from, f, at, (Vector3(b.h[0], 0, b.h[1]) + f).normalized())
			way.hold = _long(way.pts)
			for ap: Dictionary in t.site.approaches:
				if int(ap.leg) == int(b.leg):
					way.wait = ap
			var on := _curve(at, Vector3(b.h[0], 0, b.h[1]), o.pts[0], g)
			way.then = {"id": way.id + "+", "pts": on, "edge": int(legs[int(b.leg)].e), "mv": "T"}
			way.first = {"id": way.id + "-", "pts": way.pts.duplicate(), "edge": t.edge, "mv": "T"}
			way.pts.append_array(on.slice(1))
		elif t.cross >= 0 or (t.kind == "path" and f.dot((o.pts[0] - from).normalized()) > 0.97):
			way.pts = PackedVector3Array()
			for k in 13:
				way.pts.append(from.lerp(o.pts[0], k / 12.0))
		else:
			way.pts = _curve(from, f, o.pts[0], g)
		if t.kind != "path" and t.cross < 0:
			Streets.off_kerb(traffic.net, t.node, way.pts, 0.35)
		_finish(way, t.node)
		if w > 0.0:
			t.next.append(way)
		else:
			least.append(way)
	if t.next.is_empty():
		t.next = least
	if t.next.is_empty() and t.kind == "path":
		# The end of the path: round, and back the other way.
		var o := track(t.id ^ 1)
		var way := {"id": "%d>%d" % [t.id, o.id], "to": o.id, "mv": "U", "w": 1.0, "node": t.node, "edge": t.edge, "hold": -1.0, "wait": {}}
		way.pts = _curve(from, f, o.pts[0], (o.pts[1] - o.pts[0]).normalized())
		_finish(way, t.node)
		t.next.append(way)
	return t.next


static func _long(p: PackedVector3Array) -> float:
	var d := 0.0
	for i in range(1, p.size()):
		d += p[i].distance_to(p[i - 1])
	return d


static func _curve(a: Vector3, f: Vector3, b: Vector3, g: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var d := a.distance_to(b)
	var turn := absf(Vector2(f.x, f.z).angle_to(Vector2(g.x, g.z)))
	var k := d * (0.36 if turn < 1.0 else 0.40) if turn < 2.2 else maxf(d, 1.2) * 0.75
	var n := maxi(6, ceili(d / 1.0))
	for i in n + 1:
		out.append(a.bezier_interpolate(a + f * k, b - g * k, b, float(i) / n))
	return out


## Lengths, how fast it can be ridden, and the height of the road under it.
func _finish(way: Dictionary, node: int) -> void:
	var p: PackedVector3Array = way.pts
	if traffic.signals.by_node.has(node):
		_past(p, traffic.signals.by_node[node], 1)
	var road: Array = []
	for id: int in traffic._into.get(node, []):
		for w: Dictionary in traffic.lane(id).next:
			road.append(w.pts)
	# Before and after the junction a rider is on the street, where the lanes are.
	for id: int in traffic._into.get(node, []):
		road.append(traffic.lane(id).pts.slice(-4))
	var ends := [p[0], p[-1]]
	var up := [0.0, 0.0]
	var ys := PackedFloat32Array()
	var first := p.size()               # the points from the first to the last that are in the junction itself
	var last := -1
	for q in p:
		var drawn := Streets.road(traffic.net, node, q)
		if not is_nan(drawn):
			first = mini(first, ys.size())
			last = ys.size()
			ys.append(drawn)
			continue
		var near := 1e9
		var y := q.y
		for r: PackedVector3Array in road:
			for i in r.size() - 1:
				var a := Geometry3D.get_closest_point_to_segment(q, r[i], r[i + 1])
				var d := Vector2(a.x - q.x, a.z - q.z).length()
				if d < near:
					near = d
					y = a.y
		ys.append(y)
	for e in 2:
		up[e] = ends[e].y - ys[0 if e == 0 else -1]
	for i in p.size():
		# Out in the street the rider is beside the cars all the way, and the edge of a street is lower than its middle.
		var a := 1.0 if last >= 0 and i < first else 1.0 - smoothstep(0.4, 2.4, p[i].distance_to(ends[0]))
		var b := 1.0 if last >= 0 and i > last else 1.0 - smoothstep(0.4, 2.4, p[i].distance_to(ends[1]))
		p[i].y = ys[i] + up[0] * a + up[1] * b
	var cum := PackedFloat32Array([0.0])
	for i in range(1, p.size()):
		cum.append(cum[-1] + p[i].distance_to(p[i - 1]))
	way.pts = p
	way.cum = cum
	way.length = cum[-1]
	way.vs = _paces(way)
	way.v = way.vs[0]


## How fast a way can be ridden at each of its points. A bend slows them only where it is, and a little before it. It is
## measured over three metres, so that a line that jogs aside by a hand's width is no bend.
static func _paces(way: Dictionary) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var p: PackedVector3Array = way.pts
	var cum: PackedFloat32Array = way.cum
	var n := p.size()
	for i in n:
		var a := maxf(cum[i] - 1.5, 0.0)
		var b := minf(cum[i] + 1.5, cum[-1])
		var v := 9.0
		# They stand at the box, and turn there on foot.
		if b - a > 1.0 and (way.hold < 0.0 or absf(cum[i] - way.hold) > 1.6):
			var f: Vector3 = Traffic.along(p, cum, maxf(a, 0.01))[1]
			var g: Vector3 = Traffic.along(p, cum, b)[1]
			var bend := absf(Vector2(f.x, f.z).angle_to(Vector2(g.x, g.z)))
			if bend > 0.01:
				v = clampf(sqrt((b - a) / bend * LEANS), 1.8, 9.0)
		out.append(v)
	for i in range(n - 2, -1, -1):
		out[i] = minf(out[i], sqrt(out[i + 1] * out[i + 1] + 2.0 * EASES * (cum[i + 1] - cum[i])))
	return out


static func _pace(way: Dictionary, s: float) -> float:
	var cum: PackedFloat32Array = way.cum
	var i := clampi(cum.bsearch(s), 1, cum.size() - 1)
	return lerpf(way.vs[i - 1], way.vs[i], clampf((s - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 0.001), 0.0, 1.0))


# ---------------------------------------------------------------- who is about

## Looks up the streets near the player, and near the others whose streets are run from here.
func look() -> void:
	_near.clear()
	_sum = 0.0
	var seen := {}
	_streets(traffic.focus, seen)
	for o in traffic.foci.list:
		_streets(o.at, seen)
	for e: int in seen:
		var ed: Dictionary = traffic.net.edges[e]
		var w: float = float(ed.len) * (float(DRAW[ed.bike.k]) if ed.get("bike") != null else _plain(ed))
		if w > 0.0:
			_near.append([e, w])
			_sum += w


func _streets(at: Vector3, seen: Dictionary) -> void:
	var k := Vector2i(floori(at.x / 200.0), floori(at.z / 200.0))
	for j in range(-1, 2):
		for i in range(-1, 2):
			for e: int in traffic._edges_at.get(k + Vector2i(i, j), []):
				seen[e] = true


## Fewer in the rain and at night than cars are.
func wanted() -> int:
	var h := traffic.hour
	return mini(roundi(_sum / 130.0 * traffic.demand() * (0.3 if raining else 1.0) * (1.0 if h > 6.0 and h < 21.0 else 0.6)), 26 + 12 * mini(traffic.foci.list.size(), 3))


func populate() -> void:
	if traffic.led:
		return
	look()
	for i in wanted() * 3:
		if list.size() >= wanted():
			break
		_spawn(0.0)


func clear() -> void:
	for r in list:
		if r.bike:
			r.bike.queue_free()
	list.clear()
	_index()
	_far.visible_instance_count = 0


func _spawn(least: float) -> void:
	if _near.is_empty():
		return
	var x := _rng.randf() * _sum
	var e: int = _near[-1][0]
	for q: Array in _near:
		x -= q[1]
		if x <= 0.0:
			e = q[0]
			break
	var t := track(e * 2 + _rng.randi() % 2)
	if t != null and t.length > 20.0:
		add(t, _rng.randf_range(4.0, t.length - 10.0), least)


## Puts a rider on a track, unless it is too near to appear or somebody is there.
func add(t: Track, s: float, least := 0.0) -> Rider:
	var at: Vector3 = Traffic.along(t.pts, t.cum, s)[0]
	if least > 0.0 and (traffic.foci.gap(at, traffic.focus) > RANGE or not traffic.foci.unseen(at, traffic.focus, traffic.facing, least, 220.0)):
		return null
	for r in list:
		if r.pos.distance_squared_to(at) < 25.0:
			return null
	for c in traffic.cars:
		if c.pos.distance_to(at) < 5.0 + c.length * 0.6 and c.dir.dot(t.pts[-1] - t.pts[0]) > 0.0:
			return null
	var r := Rider.new()
	r.track = t
	r.s = s
	r.seed_ = _rng.randi() % 100000
	var x := _rng.randf()
	for m: Array in MIX:
		x -= m[1]
		if x <= 0.0:
			r.kind = m[0]
			break
	r.cruise = Bicycle.KINDS[r.kind].fast * _rng.randf_range(0.86, 1.12)
	r.v = r.cruise * 0.8
	r.top = Look.of(r.seed_).top
	r.want = _choose(t)
	_place(r)
	r.old_pos = r.pos
	r.old_dir = r.dir
	list.append(r)
	return r


func _choose(t: Track) -> Dictionary:
	var ways := _ways(t)
	var sum := 0.0
	for w: Dictionary in ways:
		sum += w.w + 0.001
	var x := _rng.randf() * sum
	for w: Dictionary in ways:
		x -= w.w + 0.001
		if x <= 0.0:
			return w
	return {}


# ---------------------------------------------------------------- time

func _index() -> void:
	_on_edge.clear()
	_on_node.clear()
	_to_node.clear()
	for r in list:
		if not r.link.is_empty():
			_put(_on_node, r.link.node, r)
		else:
			_put(_on_edge, r.track.edge, r)
			if r.track.length - r.s < SEEN:
				_put(_to_node, r.track.node, r)


static func _put(d: Dictionary, k: int, r: Rider) -> void:
	if not d.has(k):
		d[k] = []
	d[k].append(r)


func step() -> void:
	for i in range(list.size() - 1, -1, -1):
		var r := list[i]
		var d := traffic.foci.gap(r.pos, traffic.focus)
		if d > DROP or r.want.is_empty() and r.link.is_empty() and r.v < 0.2 and (d > 120.0 or r.stopped > 12.0):
			if r.bike:
				r.bike.queue_free()
			list.remove_at(i)
	if list.size() < wanted():
		_spawn(130.0)
	for r in list:
		_think(r)
	for r in list:
		_move(r)
	_index()


func _think(r: Rider) -> void:
	var top := r.cruise
	var free := 999.0          # how far the front wheel may go
	r.go = true
	r.claims = false
	r.line = 999.0
	r.why = ""
	if r.link.is_empty():
		var left := r.track.length - r.s
		if r.want.is_empty():
			free = left
		elif left < 30.0:
			r.go = _may(r, left)
			if not r.go:
				free = left
				r.line = left
				r.why = "line"
			else:
				top = minf(top, sqrt(float(r.want.v) * float(r.want.v) + 2.0 * 1.1 * left))
				if top < r.cruise:
					r.why = "bend"
		if r.track.rail > 0.0 and traffic.rails[r.track.edge].closed:
			var g := r.track.rail - Railway.STOP - r.s
			if g > r.v * r.v / 8.0 - 1.0 and g < free:
				free = maxf(g, 0.0)
				r.line = free
		for q: Array in r.track.walks:
			var g: float = q[0] - r.s
			if g < -0.3 or g > 40.0:
				continue
			if q[2].site != null and HybridDrivers.holds(r, q[2].site, g, r.v * r.v / 7.0, r.v * r.v / 4.0 + r.v * 0.2) and g < free:
				free = maxf(g, 0.0)
				r.line = free
				r.why = "line"
			var must: int = q[2].wants(r.uid + 500000, q[3])
			if must == 1 and r.stopped > Crossings.STAYS and q[2].over.is_empty():
				r.gone_by = q[2].id
			if must == 0 or must == 1 and r.gone_by == q[2].id and q[2].over.is_empty() or r.v * r.v > 2.0 * maxf(g, 0.05) * (2.0 if must == 1 else 3.5) and g > 0.6:
				continue
			if g < free:
				free = maxf(g, 0.0)
				r.line = free
				r.why = "line"
	else:
		top = minf(top, _pace(r.link, r.s))
		if top < r.cruise:
			r.why = "bend"
		if r.link.hold > 0.0 and r.s < r.link.hold + 0.1:
			r.go = r.track.site.aspect(r.link.wait, false) == "G" and r.waited > 0.6 and _clear(r, r.link.then) if not r.link.wait.is_empty() else r.waited > 2.0
			if not r.go:
				free = r.link.hold - r.s
				r.why = "line"
				_ask(r.track.site, r.link.wait, r.v < 0.3)
		if r.v < 0.1:
			r.waited += Traffic.STEP
	var f := r.course
	var side := Vector3(-f.z, 0, f.x)
	# Whoever is in front, on wheels or on foot.
	var lead := 0.0
	var mate: Rider = _beside(r) if not r.link.is_empty() and r.link.hold > 0.0 else null
	var others: Array = (_on_edge.get(r.track.edge, []) if r.link.is_empty() else []) + _on_node.get(r.track.node if r.link.is_empty() else int(r.link.node), [])
	if not r.link.is_empty():
		others += _on_edge.get(int(r.link.to) / 2, [])
	others = others + guests
	# As far as it takes them to stop without a jerk.
	var sees := maxf(12.0, r.v * r.v / 3.0 + 3.0)
	# Where their way bends, what is straight ahead now is not always where they are going, and the other way round.
	var bends: bool = not r.link.is_empty() or Traffic.along(r.track.pts, r.track.cum, r.s + sees * 0.7)[1].dot(f) < 0.998
	for o: Rider in others:
		var to := o.pos - r.pos
		var ahead := to.dot(f)
		if o != r and (o != mate or r.lat < 0.5 and ahead < 3.0) and ahead > 0.0 and ahead < sees + 2.0 and absf(to.dot(side)) < 0.75 and (o.dir.dot(f) > 0.3 or ahead < 4.0 and (o.v > r.v or o.track == null)):
			var g := ahead - LONG * 2.0 - 0.7
			if g < free and (r.link.is_empty() or _comes_by(r, o.pos, o.dir, LONG, WIDE, ahead) < INF):
				free = g
				lead = maxf(0.0, o.v * o.dir.dot(f))
				r.why = "rider"
	var in_line := false
	var blocks: Array[Vector2] = []     # how far to the side of its line each thing is, and the room it needs
	# Who could be near it soon is looked up three times a second, or when there is one car more or less.
	r.beat -= 1
	if r.beat < 0 or r.of != traffic.cars.size():
		r.beat = 2 + r.uid % 3       # not all of them in one step
		r.of = traffic.cars.size()
		r.cars.clear()
		for c in traffic.cars:
			if c.pos.distance_squared_to(r.pos) < 1225.0:
				r.cars.append(c)
	for c: Traffic.Car in r.cars:
		var to := c.pos - r.pos
		if to.length_squared() > 900.0 or absf(to.y) > 3.0:
			continue
		var ahead := to.dot(f)
		var turned := c.dir.dot(f)
		var half := (absf(turned) * c.length + absf(c.dir.dot(side)) * 1.9) * 0.5
		var wide := (absf(c.dir.dot(side)) * c.length + absf(turned) * 1.9) * 0.5
		if (c.stopped > 6.0 or r.stopped > 12.0 and c.v < 0.5) and (not r.link.is_empty() or turned < -0.3) and ahead > -half - LONG and ahead - half < 5.0:
			# Stuck in the middle of the junction, or face to face, as like as not for this very rider.
			var off := to.dot(side) + r.lat
			blocks.append(Vector2(off, wide + WIDE + 0.25))
			in_line = in_line or absf(off) < wide + WIDE + 0.15
		var off_ := absf(to.dot(side)) - wide - WIDE - 0.12
		if ahead > 0.0 and ahead - half < sees and off_ < (4.0 if bends else 0.0):
			var g := maxf(0.0, ahead - half - LONG - 0.8)
			if g < free and bends:
				var on := _comes_by(r, c.pos, c.dir, c.length * 0.5, 0.95, ahead + half)
				g = g if off_ < 0.0 and on < INF else maxf(0.0, on - 0.9)
			if g < free:
				free = g
				lead = maxf(0.0, c.v * turned)
				r.why = "car"
	r.aside = 0.0
	for o: Array in traffic.obstacles:
		var to: Vector3 = o[0] - r.pos
		if to.length_squared() > 225.0 or absf(to.y) > 3.0:
			continue
		var ahead := to.dot(f)
		var across := to.dot(side)
		var size: float = o[1]
		if ahead > 0.2 and absf(across) < size + WIDE + 0.25:
			free = minf(free, maxf(0.0, ahead - size - LONG - 0.6))
			r.why = "thing"
		if ahead > -size - LONG * 2.0 and ahead < 9.0:
			blocks.append(Vector2(across + r.lat, size + WIDE + 0.35))
			in_line = in_line or absf(across + r.lat) < size + WIDE + 0.3
	r.around = in_line and (r.around or r.stopped > 3.0)
	r.walks = r.around and r.link.is_empty() and (r.walks or r.stopped > 30.0)
	if r.around:
		# The nearest line that is clear of them all.
		for k in (64 if r.walks else 41):
			var x := (k + 1) / 2 * (0.2 if k % 2 else -0.2) if not r.walks else k * 0.1
			if not blocks.any(func(b: Vector2) -> bool: return absf(b.x - x) < b.y):
				r.aside = x
				break
		top = minf(top, 2.2)
		if absf(r.lat - r.aside) > 0.1:
			for c in traffic.cars:
				var to := c.pos - r.pos
				if absf(to.dot(f)) < c.length * 0.5 + 1.5 + absf(c.v) * 2.0 and to.dot(side) * signf(r.aside - r.lat) > 0.0 and absf(to.dot(side)) < absf(r.aside - r.lat) + 1.6:
					r.aside = r.lat
					break
	if walkers and r.track.kind == "path":
		for w in walkers.list:
			var to := w.node.position - r.pos
			var ahead := to.dot(f)
			if ahead > 0.0 and ahead < 9.0 and absf(to.dot(side)) < 0.8 and absf(to.y) < 2.0:
				top = minf(top, 1.6)
				r.why = "walker"
				# Seen from the middle of the path, or they would change their mind as they move over.
				r.aside = 0.55 if to.dot(side) + r.lat < 0.1 else -0.55
				free = minf(free, maxf(0.0, ahead - LONG - 0.5))
	if mate != null and not r.around:
		r.aside = 0.8
		if not r.go:
			free = minf(free, maxf(r.link.hold - 0.25 - r.s, 0.0))      # a little behind, to know who goes first
	# Whoever waits stands still, whoever else comes and goes.
	if r.v < 0.3 and not r.around and (not r.go or free < 0.3):
		r.aside = r.lat
	var soon := sqrt(lead * lead + 2.0 * 1.5 * maxf(free - 0.08, 0.0))
	r.acc = clampf((top - r.v) * 2.5 if top < soon else (soon - r.v) * 5.0 - (1.5 if lead < 0.1 and soon > 0.2 else 0.0), -4.5, PUSH.get(r.kind, 1.3) * (1.0 - FADES * minf(r.v / maxf(r.cruise, 1.0), 1.0)))
	if free < 0.12:
		r.acc = -6.0


## Who a rider pulls up beside, where they wait halfway through a left turn. Behind that one is where cars turn.
func _beside(r: Rider) -> Rider:
	var first: Rider = null
	for o: Rider in _on_node.get(r.link.node, NOBODY):
		if o == r or not is_same(o.link, r.link):
			continue
		if o.lat > 0.4:
			if r.lat < 0.4:
				return null          # there are two already
		elif r.lat > 0.4 and absf(o.s - r.s) < 2.5 or r.s < r.link.hold - 0.3 and o.v < 0.1 and o.s > r.link.hold - 0.4:
			first = o
	return first


## Whether the way on is theirs, at the end of the street.
func _may(r: Rider, left: float) -> bool:
	var t := r.track
	var w := r.want
	if r.v < 0.1 and left < 3.0:
		r.waited += Traffic.STEP
	var here := left < 3.0 and r.v < 0.3
	if t.site != null:
		var see := ""
		if t.cross >= 0:
			# Over with the people on foot, by their sign.
			var p := int(t.site.d.crosswalks[t.cross].phase)
			var c := t.site.ctl
			if t.site.cab.mode == Cabinet.NORMAL and c.state == Controller.RUN:
				if not c.prog.ped_use[p]:
					see = "G" if c.out[p] == Controller.G else "R"
				else:
					see = "G" if c.ped[p] == Controller.WALK else "R"
					if here and see == "R":
						c.ped_button[p] = 1
		elif t.kind == "path" and t.site.cab.bike_ch > 0:
			see = t.site.bike_aspect()
		elif not t.ap.is_empty():
			see = t.site.aspect(t.ap, false)
		var off: Officer = traffic.officers.get(int(t.site.d.node))
		if off != null:
			# By the officer's hand, as everybody else.
			if t.cross >= 0:
				see = "G" if off.lets(t.site.d.crosswalks[t.cross]) else "R"
			elif not t.ap.is_empty():
				var said := off.says[t.site.approaches.find(t.ap)]
				if said != "":
					see = "R" if said == Officer.STOP or said == Officer.HOLD and w.mv == "L" else "G"
		match see:
			"G", "GA":
				return left > 12.0 or _clear(r, _part(r))
			"Y":
				return left < r.v * r.v / 4.0 and r.v > 2.0
			"R":
				_ask(t.site, t.ap, here)
				if off != null or r.waited < GIVES_UP:
					return false
		# Dark, or flashing: stop and take a gap, unless the flash is yellow.
		if see == "FYB" and w.mv != "L":
			return left > 12.0 or _clear(r, _part(r))
		r.claims = here and off == null and r.waited > (TURN if t.cross >= 0 else 20.0)
	elif not t.stops and w.mv in ["T", "R", "U"] and not (t.kind == "path" and w.mv == "T"):
		return left > 10.0 or _clear(r, _part(r))
	elif not t.stops:
		# Across the others without a stop, when there is nobody.
		return left > 10.0 or _gap(r, w)
	return here and r.waited > 1.0 and _gap(r, w)


## A rider at the line is seen by whatever looks at that lane.
func _ask(site: SignalSite, ap: Dictionary, here: bool) -> void:
	if not here or ap.is_empty() or site.cab.mode != Cabinet.NORMAL:
		return
	var p := int(ap.phase)
	site.ctl.call[p] = 1
	if ap.get("detectSymbol", false):
		site.ctl.bike_call[p] = 1


## How far on what lies there is on the way a rider takes, within so many metres; INF when they go by it.
func _comes_by(r: Rider, at: Vector3, dir: Vector3, long: float, wide: float, far: float) -> float:
	var to := Vector2(at.x, at.z)
	var d := Vector2(dir.x, dir.z).normalized()
	var aside := Vector3(-r.course.z, 0, r.course.x) * r.lat
	var room_ := wide + WIDE + 0.12
	var link := r.link if not r.link.is_empty() else r.want
	var before := 0.0 if not r.link.is_empty() else r.track.length     # where the way across begins
	var s := 0.0
	while s < far + 1.0:
		var q := Vector3.ZERO
		var on := r.s + s - before
		if on < 0.0 or link.is_empty():
			q = Traffic.point(r.track.pts, r.track.cum, r.s + s)
		elif on <= link.length:
			q = Traffic.point(link.pts, link.cum, on)
		else:
			var t := track(int(link.to))
			q = Traffic.point(t.pts, t.cum, on - link.length)
		var by := Vector2(q.x + aside.x, q.z + aside.z) - to
		if absf(by.dot(d)) < long + WIDE and absf(by.cross(d)) < room_:
			return s
		s += 0.6
	return INF


## Nobody is on a way that crosses this one, and not past it yet.
func _clear(r: Rider, w: Dictionary) -> bool:
	for c: Traffic.Car in traffic._on_node.get(r.track.node, []):
		if c.trouble > 0.0 or c.stopped > 4.0:
			continue
		# Whoever has come up behind a rider in the turn box waits for the rider.
		if c.v < 1.0 and not r.link.is_empty() and traffic.lane(c.link.from).edge == int(w.edge):
			continue
		if crosses(c.link, w) and c.s < _where(c.link, w, c.length)[3] + 0.3:
			return false
	return true


## The part of a way across that a rider still has before them.
static func _part(r: Rider) -> Dictionary:
	var w := r.want if r.link.is_empty() else r.link
	if not w.has("then"):
		return w
	return w.then if not r.link.is_empty() and r.s > r.link.hold - 0.3 else w.first


## And nobody with the right of way is about to be.
func _gap(r: Rider, w: Dictionary) -> bool:
	if not _clear(r, w):
		return false
	if r.waited > 45.0:
		return true
	for id: int in traffic._into[w.node]:
		var o := traffic.lane(id)
		if o.edge == r.track.edge or o.cars.is_empty() or o.stops and (r.track.stops or w.mv != "L"):
			continue
		if o.site != null and traffic._shown(o) in ["R", "FR", ""] and o.cars[0].v < 2.0:
			continue
		for k in mini(3, o.cars.size()):
			var c: Traffic.Car = o.cars[k]
			if r.claims and k == 0 and o.length - c.s > c.v * c.v / EASY + 3.0:
				break                    # it stops, and so does whoever is behind it
			# Or is just setting off, as they are.
			if c.want >= 0 and c.want < o.next.size() and (c.v > 0.8 and (o.length - c.s) / c.v < 5.0 or c.goes and k == 0 and o.length - c.s < 3.0 and c.v > 0.05) and crosses(o.next[c.want], w):
				return false
	return true


## Whether a car's way across a junction and a rider's meet.
func crosses(car: Dictionary, w: Dictionary) -> bool:
	var key: String = car.id + "|" + w.id
	if _cross.has(key):
		return _cross[key]
	var hit := false
	var a: PackedVector3Array = car.pts
	var b: PackedVector3Array = w.pts
	# Side by side along the same street is not crossing, unless their lines come very near.
	var near := 1.4 if int(traffic.net.lanes[int(car.from)].e) == int(w.edge) and car.mv == w.mv else 2.1
	for i in a.size() - 1:
		for j in b.size() - 1:
			var p := Geometry2D.get_closest_points_between_segments(Vector2(a[i].x, a[i].z), Vector2(a[i + 1].x, a[i + 1].z), Vector2(b[j].x, b[j].z), Vector2(b[j + 1].x, b[j + 1].z))
			if p[0].distance_squared_to(p[1]) < near:
				hit = true
				break
		if hit:
			break
	_cross[key] = hit
	return hit


## Where a car's way and a rider's meet: [from, to] along the rider's, for any part of the car, and [from, to] of the nose of
## the car along its own, for any part of it to be there. A long one swings its tail in over the corner, which counts.
func _where(car: Dictionary, w: Dictionary, length: float) -> PackedFloat32Array:
	var size := ceilf(length)
	var key := "%s|%s|%d" % [car.id, w.id, size]
	if _spans.has(key):
		return _spans[key]
	var out := PackedFloat32Array([INF, -INF, INF, -INF])
	var p := PackedVector2Array()
	var at := PackedFloat32Array()
	var cum := PackedFloat32Array([0.0])
	for i in range(1, w.pts.size()):
		cum.append(cum[-1] + w.pts[i].distance_to(w.pts[i - 1]))
	for i in ceili(cum[-1] / 0.5) + 1:
		var s := minf(i * 0.5, cum[-1])
		var q := Traffic.point(w.pts, cum, s)
		p.append(Vector2(q.x, q.z))
		at.append(s)
	var half := size * 0.5
	var wide: float = WIDTHS.car if size < 7.0 else WIDTHS.long
	var far := pow(half + wide + 0.6, 2.0)
	var q := _sweep(car, size)
	for k in q.size() / 2:
		var mid := q[k * 2]
		var d := q[k * 2 + 1]
		for i in p.size():
			var by := p[i] - mid
			if by.length_squared() < far and absf(by.dot(d)) < half + 0.57 and absf(by.cross(d)) < wide:
				out[0] = minf(out[0], at[i])
				out[1] = maxf(out[1], at[i])
				out[2] = minf(out[2], k * 0.75)
				out[3] = maxf(out[3], k * 0.75)
	if out[1] < 0.0:
		# Their lines come near, but not the car: as if it were all of the way.
		out = PackedFloat32Array([0.0, cum[-1], 0.0, float(car.length) + length])
	_spans[key] = out
	return out


## Where a car of this length is on its way across, for every 0.75 m its nose goes: its middle and the way it points, by
## turns. The nose follows the way, and the axles are drawn along behind it, as `Traffic._place` has it.
func _sweep(car: Dictionary, size: float) -> PackedVector2Array:
	var pts: PackedVector3Array = car.pts
	var a := Vector2(pts[0].x, pts[0].z)
	var f := (Vector2(pts[1].x, pts[1].z) - a).normalized()
	var over := size * 0.18
	var base := size * 0.58
	var steer := a - f * over
	var rear := steer - f * base
	var last := Vector2(pts[-1].x, pts[-1].z)
	var on := (last - Vector2(pts[-2].x, pts[-2].z)).normalized()
	var out := PackedVector2Array()
	var long: float = car.length
	for k in ceili((long + size) / 0.75) + 1:
		var s := k * 0.75
		var nose := last + on * (s - long)
		if s < long:
			var q := Traffic.point(pts, car.cum, s)
			nose = Vector2(q.x, q.z)
		if k > 0:
			steer = nose + (steer - nose).normalized() * over
			rear = steer + (rear - steer).normalized() * base
		var d := (steer - rear).normalized()
		out.append(steer + d * (over - size * 0.5))
		out.append(d)
	return out


func _move(r: Rider) -> void:
	r.old_pos = r.pos
	r.old_dir = r.dir
	r.v = maxf(0.0, r.v + r.acc * Traffic.STEP)
	if r.v < 0.06 and r.acc <= 0.0:
		r.v = 0.0
		r.stopped += Traffic.STEP
	elif r.v > 0.3:
		r.stopped = 0.0
	r.s += minf(r.v * Traffic.STEP, maxf(r.line - 0.04, 0.0))
	var was := r.lat
	r.lat = move_toward(r.lat, r.aside, Traffic.STEP * clampf(r.v * 0.6, 0.45, 0.9))
	if r.link.is_empty() and r.s >= r.track.length and not r.want.is_empty():
		r.s -= r.track.length
		r.link = r.want
		r.waited = 0.0
	elif not r.link.is_empty() and r.s >= r.link.length:
		r.s -= r.link.length
		r.track = track(r.link.to)
		r.link = {}
		r.waited = 0.0
		r.want = _choose(r.track)
	if r.v < 1.0:
		# On foot, the whole of it goes sideways.
		r.rear += Vector3(-r.course.z, 0, r.course.x) * (r.lat - was)
	_place(r)


func _place(r: Rider) -> void:
	var w: Array = Traffic.along(r.track.pts, r.track.cum, r.s) if r.link.is_empty() else Traffic.along(r.link.pts, r.link.cum, r.s)
	var f: Vector3 = w[1]
	r.course = Vector3(f.x, 0, f.z).normalized()
	r.front = w[0] + Vector3(-f.z, 0, f.x).normalized() * r.lat
	if r.pos == Vector3.ZERO:
		r.rear = r.front - f * 1.06
	var was := r.dir
	r.rear = r.front + (r.rear - r.front).normalized() * 1.06
	r.dir = (r.front - r.rear).normalized()
	r.pos = (r.front + r.rear) * 0.5
	var turn := Vector2(was.x, was.z).angle_to(Vector2(r.dir.x, r.dir.z)) / Traffic.STEP
	r.lean = lerpf(r.lean, clampf(atan(r.v * turn / 9.8), -0.42, 0.42), 0.3)
	r.bars = lerpf(r.bars, clampf(-Vector2(r.dir.x, r.dir.z).angle_to(Vector2(f.x, f.z)), -0.7, 0.7), 0.35)


# ---------------------------------------------------------------- what cars do about them

## For a car on its way: [room to a rider in its path, that rider's pace, how far to move over to go by].
func room(c: Traffic.Car, l: Traffic.Lane) -> Vector3:
	var out := Vector3(999.0, 0.0, 0.0)
	var street := c.link.is_empty()
	if list.is_empty() and guests.is_empty():
		return out
	var about: Array = _on_edge.get(l.edge if street else traffic.lane(c.link.to).edge, NOBODY)
	var corner: Array = NOBODY
	if not street:
		corner = _on_node.get(c.link.node, NOBODY)
	elif l.length - c.s < 25.0:
		corner = _on_node.get(l.to, NOBODY)
	# Put together only when there is somebody: this is asked for every car in every step.
	if not corner.is_empty():
		about = about + corner
	if not guests.is_empty():
		about = about + guests
	if about.is_empty():
		return out
	var side := Vector3(-c.course.z, 0, c.course.x)
	var pass_ := 0.0
	var first := 999.0
	var long := 0.0            # how far on one is by
	var near := 0.0
	var level := false          # beside one of them already: no way back in yet
	for r: Rider in about:
		var to := r.pos - c.pos
		if to.length_squared() > 1600.0 or absf(to.y) > 3.0:
			continue
		var ahead := to.dot(c.course)
		if ahead < -c.length * 0.5 - 2.0:
			continue
		var across := to.dot(side)
		if absf(across) > 8.0 + absf(c.lat) and street:
			continue
		if not street:
			# In a turn the nose is not where the middle is heading.
			across = minf(absf(across), absf(to.dot(Vector3(-c.dir.z, 0, c.dir.x))))
		var along := r.dir.dot(c.course)
		var half := absf(along) * LONG + (1.0 - absf(along)) * WIDE
		var wide := absf(along) * WIDE + (1.0 - absf(along)) * LONG
		if ahead > c.length * 0.4 and absf(across) < 0.95 + wide + (1.7 if r.around else (0.45 if along > 0.6 else 0.2)):
			var g := maxf(0.2, ahead - half - c.length * 0.5)
			if g < out.x:
				out.x = g
				out.y = maxf(0.0, r.v * along)
		# In the lane with it: there have to be four feet between them to go by.
		if along > 0.6 and street and ahead > -c.length * 0.5 - 2.0 and ahead < 26.0:
			var off := across + c.lat
			var over := off - (WIDE + 1.22 + 0.95)
			level = level or off > 0.2 and over < 0.0 and ahead < c.length * 0.5 + LONG + 2.0
			if off > 0.2 and over < -0.12 and ahead < first:
				first = ahead
				# It rides on meanwhile.
				var top := minf(11.0, l.speed * c.pace)
				# One who has just set off is soon faster than now.
				var pace := maxf(r.v, r.cruise) if r.stopped == 0.0 and r.go else r.v
				long = (first + c.length + 10.0 + pow(maxf(top - c.v, 0.0), 2.0) / 4.0) * top / maxf(top - pace, 2.5)
				pass_ = maxf(over, -2.0)
				# From here on it is as well to go on by as to fall in behind.
				near = c.length * 0.5 + LONG + 2.0 + pow(maxf(c.v - r.v, 0.0), 2.0) / 5.0 + maxf(c.v - r.v, 0.0) * 0.7
	if pass_ != 0.0 and (c.dodge == pass_ or l.length - c.s > 45.0 or first < c.length * 0.6) and (absf(c.lat - pass_) < 0.5 or _open(c, l, side) and _beyond(c, l, long)) and traffic.take(c, l, pass_, long, false) and (absf(c.lat - pass_) > 0.5 or first < near or _given(c, l, long)):
		out.z = pass_
	elif level and c.lat < -0.2:
		out.z = c.lat
	return out


## Whether one who is out there has the street for the next rider as well. Without it, it goes in behind that one: what
## it was given for the last is not enough.
func _given(c: Traffic.Car, l: Traffic.Lane, long: float) -> bool:
	for p: Traffic.Pass in traffic.passes:
		if p.lane == l.id and c in p.cars:
			return c.s + long + c.length < p.b
	return true


## Whether there is a place to go back into past somebody on a bicycle, and not a line that stands there.
func _beyond(c: Traffic.Car, l: Traffic.Lane, long: float) -> bool:
	var need := long + c.length + 6.0
	if l.length - c.s < need + c.length * 0.5 + 15.0:
		return false
	var i := l.cars.find(c)
	if i < 1:
		return true
	var a: Traffic.Car = l.cars[i - 1]
	return a.s - a.length - c.s > need or a.v > maxf(c.v, 5.0)


## Nobody coming the other way, or beside.
func _open(c: Traffic.Car, l: Traffic.Lane, side: Vector3) -> bool:
	for k in 2:
		for id: int in traffic._of_edge.get(l.edge * 2 + k, []):
			if id == c.lane:
				continue
			for a: Traffic.Car in traffic.lane(id).cars:
				var to := a.pos - c.pos
				var ahead := to.dot(c.course)
				if absf(to.dot(side)) > 6.0:
					continue
				if a.dir.dot(c.course) < 0.0 and ahead > -6.0 and ahead < 75.0 or a.dir.dot(c.course) > 0.0 and absf(ahead) < 9.0 + a.v:
					return false
	return true


## For the first car at a junction: somebody on a bicycle is on a way that crosses its own, or is about to be and has
## the right to it. This is the right hook, and the left turn across the lane.
func in_way(c: Traffic.Car, l: Traffic.Lane, left: float) -> bool:
	if left > 80.0 or c.want < 0 or left < c.v * c.v / 13.0 - 0.5:
		return false
	var w: Dictionary = l.next[c.want]
	# At a signal that is dark or flashing whoever waits at the crosswalk gets a turn, from everybody who can stop easily.
	if l.site != null and c.stopped < 15.0 and left > c.v * c.v / EASY:
		for r: Rider in _to_node.get(l.to, []):
			if r.claims and crosses(w, _part(r)):
				return true
	if left > 45.0:
		return false
	for r: Rider in _on_node.get(l.to, []):
		if r.stopped < 6.0 and not (r.link.hold > 0.0 and absf(r.s - r.link.hold) < 0.3 and not r.go) and crosses(w, _part(r)) and _due(r, c, w, left):
			return true
	if _guest_in(c, w, 0.6):
		return true
	if w.mv == "T" and l.site != null or left > 24.0 or left < c.v * c.v / 8.0 - 0.5:
		return false
	# A player is waited for however long the car has stood at a red. The others stop for it themselves.
	if not guests.is_empty() and _guest_in(c, w, maxf(3.0, _over(c, w, left + w.length + c.length) + 0.5), left):
		return true
	if c.stopped > 14.0:
		return false
	for r: Rider in _to_node.get(l.to, []):
		if not r.go or r.want.is_empty() or not crosses(w, _part(r)):
			continue
		var on := r.track.length - r.s
		# One who stands in line behind a car does not come before that car does.
		if r.stopped > 2.0 and on > 2.5:
			continue
		var q := _where(w, _part(r), c.length)
		if _until(r, on + q[0]) < maxf(3.4, _over(c, w, left + q[3])) and (on < 30.0 or _may(r, on)):
			return true
	return false


## Whether a rider who is in the junction still has a car's way before them, and gets there before the car has gone by.
## Once the back wheel is past it, the car can go, however far it still is to the other side.
func _due(r: Rider, c: Traffic.Car, w: Dictionary, left: float) -> bool:
	var q := _where(w, _part(r), c.length)
	var s := r.s
	if r.link.has("then") and s > r.link.hold - 0.3:
		s -= r.link.hold
	if s > q[1] + TAIL + 0.2:
		return false
	# Far enough off to stop yet: it need not slow down for those who are over by then.
	if left > c.v * c.v / 5.0 + 4.0 and (q[1] + TAIL + 0.2 - s) / maxf(r.v, 0.5) + 1.0 < (left + q[2]) / maxf(c.v, 5.0):
		return false
	return _until(r, q[0] - s) < maxf(3.4, _over(c, w, left + q[3]) + 1.3)


## The soonest a rider can be so much farther on, in seconds.
static func _until(r: Rider, far: float) -> float:
	if far <= 0.0:
		return 0.0
	var a := 1.5
	var top := maxf(r.v, r.cruise)
	var up := (top * top - r.v * r.v) / (2.0 * a)
	return (sqrt(r.v * r.v + 2.0 * a * far) - r.v) / a if far < up else (top - r.v) / a + (far - up) / top


## How long a car takes until its nose is so much farther on, with a little to spare.
static func _over(c: Traffic.Car, w: Dictionary, far: float) -> float:
	var top := 4.8 if w.mv == "R" else (6.2 if w.mv == "L" else 9.0)
	var v := minf(c.v, top)
	var a := minf(c.a_max, 1.6)
	var up := (top * top - v * v) / (2.0 * a)
	return 0.3 + ((sqrt(v * v + 2.0 * a * far) - v) / a if far < up else (top - v) / a + (far - up) / top)


## A player on a bicycle is on a car's way across, or will be within so many seconds if they go on as they do. With `left`,
## how far the car has to its line, one who only gets there when the car is past that place does not count.
func _guest_in(c: Traffic.Car, w: Dictionary, secs: float, left := -1.0) -> bool:
	for r in guests:
		if absf(r.pos.y - c.pos.y) > 3.0 or r.pos.distance_squared_to(c.pos) > pow(60.0 + r.v * secs, 2.0) or r.stopped > 6.0:
			continue
		# In front of it and going the same way, it is followed, not waited for.
		if w.mv == "T" and r.dir.dot(c.course) > 0.8:
			continue
		var a := Vector2(r.pos.x, r.pos.z)
		var b := a + Vector2(r.dir.x, r.dir.z) * maxf(r.v * secs, 0.1)
		var p: PackedVector3Array = w.pts
		# The back wheel has to be out of the way too.
		var back := a - Vector2(r.dir.x, r.dir.z) * LONG
		for i in p.size() - 1:
			var from := Vector2(p[i].x, p[i].z)
			var to := Vector2(p[i + 1].x, p[i + 1].z)
			var q := Geometry2D.get_closest_points_between_segments(a, b, from, to)
			var meets: bool = q[0].distance_squared_to(q[1]) < 2.4
			if meets and left >= 0.0 and q[0].distance_to(a) > r.v * 3.0:
				meets = q[0].distance_to(a) < r.v * (_over(c, w, left + w.cum[i + 1] + c.length) + 0.5)
			if meets or r.v > 0.0 and Geometry2D.get_closest_point_to_segment(back, from, to).distance_squared_to(back) < 2.2:
				return true
		if c.length > 7.0 and _swept(w, c.length, back, b):
			return true
	return false


## Whether a long one passes over any of this line, with its tail that cuts the corner.
func _swept(w: Dictionary, length: float, from: Vector2, to: Vector2) -> bool:
	var size := ceilf(length)
	var key := "%s|%d" % [w.id, size]
	if not _sweeps.has(key):
		_sweeps[key] = _sweep(w, size)
	var q: PackedVector2Array = _sweeps[key]
	for k in q.size() / 2:
		var d := q[k * 2 + 1] * (size * 0.5)
		var p := Geometry2D.get_closest_points_between_segments(from, to, q[k * 2] - d, q[k * 2] + d)
		if p[0].distance_squared_to(p[1]) < WIDTHS.long * WIDTHS.long:
			return true
	return false


## A player's bicycle over a stretch of lane that something watches, `from` metres along it.
func over(l: Traffic.Lane, from: float, long: float) -> bool:
	for r in guests:
		var end := l.pts[-1]
		var f := (end - l.pts[-2]).normalized()
		var to := end - r.pos
		var s := l.length - to.dot(f)
		if absf(to.y) < 2.0 and absf(to.dot(Vector3(-f.z, 0, f.x))) < 1.3 and s > from - LONG and s < from + long + LONG:
			return true
	return false


# ---------------------------------------------------------------- what is seen

func draw(f: float, delta: float) -> void:
	var n := 0
	var low := Vector3.INF
	var high := -Vector3.INF
	var night := GameState.night > 0.05
	for r in list:
		var p := r.old_pos.lerp(r.pos, f)
		var d := r.old_dir.lerp(r.dir, f).normalized()
		var at := Transform3D(Basis.looking_at(d, Vector3.UP), p)
		var far := p.distance_to(traffic.focus)
		if far > SHOWN:
			if r.bike:
				r.bike.queue_free()
				r.bike = null
			continue
		if far < NEAR and r.bike == null:
			r.bike = Bicycle.make(r.kind, r.seed_)
			add_child(r.bike)
		elif far > NEAR + 25.0 and r.bike != null:
			r.bike.queue_free()
			r.bike = null
		if r.bike:
			r.bike.transform = at
			r.bike.visible = r.bike.who.ready_
			r.bike.ride(delta, r.v, r.acc > -0.2, r.lean, r.bars, night, r.v < 0.15)
		if (r.bike == null or not r.bike.who.ready_) and n < _far.instance_count:
			_far.set_instance_transform(n, at)
			_far.set_instance_color(n, r.top)
			n += 1
			low = low.min(p)
			high = high.max(p)
	_far.visible_instance_count = n
	if n > 0:
		_shows.custom_aabb = AABB(low, high - low).grow(3.0)


# ---------------------------------------------------------------- another player's

const PARTS := 8
const TELL := 40
const TOLD := 0.2                   # seconds between two words of them

## Those near a place, as the other computer is told of them: PARTS numbers each, so that all fit in one packet.
func say(at: Vector3, near: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for r in list:
		if r.pos.distance_squared_to(at) < near * near and out.size() < PARTS * TELL:
			if r.uid == 0:
				Rider.made = Rider.made % 1000000 + 1
				r.uid = Rider.made
			out.append_array([r.uid, r.seed_, Bicycle.KINDS.keys().find(r.kind), r.pos.x, r.pos.y, r.pos.z, atan2(r.dir.x, r.dir.z), r.v])
	return out


func hear(l: PackedFloat32Array) -> void:
	_since = 0.0
	var now := {}
	for i in range(0, l.size(), PARTS):
		var r: Rider = _told.get(int(l[i]))
		var at := Vector3(l[i + 3], l[i + 4], l[i + 5])
		var dir := Vector3(sin(l[i + 6]), 0, cos(l[i + 6]))
		if r == null:
			r = Rider.new()
			r.seed_ = int(l[i + 1])
			r.kind = Bicycle.KINDS.keys()[int(l[i + 2])]
			r.top = Look.of(r.seed_).top
			r.pos = at
			r.dir = dir
		r.old_pos = r.pos
		r.old_dir = r.dir
		r.acc = l[i + 7] - r.v
		r.v = l[i + 7]
		r.pos = at
		r.dir = dir
		now[int(l[i])] = r
	_told = now


## They glide from where they last were to where they are.
func follow(delta: float) -> void:
	if list.is_empty() and _told.is_empty():
		return
	_since += delta
	if _since > 3.0:
		_told.clear()
	for r in list:
		if r.bike and not r in _told.values():
			r.bike.queue_free()
			r.bike = null
	list.assign(_told.values())
	draw(minf(_since / TOLD, 1.2), delta)


## Whether anybody is where a car would swing out to, so far to the right.
func beside(c: Traffic.Car, side: Vector3, go: float) -> bool:
	return (list + guests).any(func(r: Rider) -> bool:
		var to := r.pos - c.pos
		var ahead := to.dot(c.course)
		var off := to.dot(side)
		return absf(to.y) < 3.0 and ahead > -c.length * 0.5 - 2.0 and ahead < c.length * 0.5 + 12.0 and off > minf(go, 0.0) - 1.6 and off < maxf(go, 0.0) + 1.6)


## Whether anybody is within so many metres of a place.
func at(p: Vector3, near: float) -> bool:
	return (list + guests).any(func(r: Rider) -> bool: return r.pos.distance_squared_to(p) < near * near)
