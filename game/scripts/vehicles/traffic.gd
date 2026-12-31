class_name Traffic
extends Node3D
## The cars around the player. Each follows its lane with the intelligent driver model, picks a way
## at every junction, changes lanes for it, and does what the signal it can see tells it to:
## a dark signal or a flashing red is an all-way stop, a flashing yellow arrow is a gap to look for.

const RADIUS := 380.0
const DROP := 470.0
const STEP := 1.0 / 15.0
const GAP := 2.2
const SEES := 7.0             # seconds ahead that whoever crosses a street has looked down it
const LAWFUL := 60
const MOST := 240                           # cars round the player here
const OTHERS := 240                         # and round all the others together, where theirs are not the same streets
const OTHER := 140                          # but no more than this for one of them

class Car:
	static var made := 0
	var uid := 0
	var lane := 0
	var link: Dictionary = {}       # the way across a junction it is on, or empty
	var s := 0.0
	var v := 0.0
	var kind := "sedan"
	var length := 4.7
	var paint := Color.WHITE
	var lat := 0.0
	var want := 0                   # which of the lane's ways it means to take
	var a_max := 1.8
	var pace := 1.0
	var acc := 0.0
	var stopped := 0.0
	var placed := -1.0              # where along its way it was last worked out how it stands
	var waited := 0.0               # at a stop line, since it stopped there
	var behind := {}                # the way across a junction its tail is still on
	var goes := false               # it has stopped, looked, and is on its way over the line
	var owed := 0.0                 # seconds left in which a left turn that has waited may still finish
	var polite := 0.0     # seconds it has let a player go first who stands at a green light
	var pos := Vector3.ZERO
	var dir := Vector3.FORWARD
	var steer := Vector3.ZERO       # the front axle, which follows the lane
	var rear := Vector3.ZERO        # the rear axle, which is drawn along behind it
	var held := false               # what stops it is something it means to go round
	var old_pos := Vector3.ZERO
	var old_dir := Vector3.FORWARD
	var trouble := 0.0              # a crash, or a breakdown: it stays put
	var run := -1.0                 # a driver who sees nothing: holds this speed, whatever is ahead
	var dodge := 0.0                # how far to the right of its lane it means to be, to get round something
	var lat_v := 0.0
	var course := Vector3.FORWARD    # the way its road goes, whichever way it is steering
	var beacon := false             # on its way to a crash: everyone makes room
	var ends := -1                  # the lane where it is to stop, or -1 for any that comes near enough to its goal
	var goal := Vector3.ZERO
	var route := {}                 # lane -> which of its ways, for one that has been told how to go
	var calls: Array = []           # stops of a bus on a route: [lane, metres along], the next one first
	var grip := 1.0                 # of its tyres: less on snow and ice
	var lit := -1                  # the step in which its lamps were last seen to
	var lamps := Color(0, 0, 0, 0)  # headlights, brake lights, left and right blinker
	var back := 0.0                 # how far it still means to back up, from nose to nose with somebody
	var parks := 0.0                # one that is to pull over: this far to the right, until it is 0 again
	var wheels := Rolling.new()     # how far round they have come, as it is drawn
	var halted := 0                 # the round of a hybrid beacon in which it has made its stop: see HybridDrivers
	var looked := false            # a bus that has stopped, looked and listened
	var gone_by := -1              # the crossing in the middle of a block at which it has waited long enough

	func _init() -> void:
		made += 1
		uid = made

class Lane:
	var id := 0
	var edge := 0
	var pts := PackedVector3Array()
	var cum := PackedFloat32Array()
	var length := 0.0
	var speed := 13.0
	var to := 0
	var mv := ""
	var next: Array = []
	var cars: Array = []            # nearest its end first
	var left := -1
	var right := -1
	var starts := 0.0
	var stops := false              # a stop sign at its end
	var site: SignalSite = null
	var ap: Dictionary = {}
	var is_left := false
	var dets: Array = []
	var rail: Dictionary = {}      # {x: the level crossing on it, at: where along it the track is}
	var walks: Array = []          # crossings in the middle of the block: [where one stops, where the crosswalk begins, where it ends, Crossings.Walk, how far the lane is to the right of the street's middle]
	var slow: Array = []           # stretches with a lower limit at some hours: [from, to, SchoolZones.Way]

## A stretch where one way has the lane of the other, to get round what stands in its own. Those who come wait before it.
class Pass:
	const ASK := 8.0                 # after so long somebody lets them go
	const GIVE_UP := 22.0            # when the others have let them go for so long and they still have not gone, the others drive on
	const TURN := 22.0               # and after so long it is the others' turn
	var lane := 0                    # of those who go round
	var a := 0.0                     # from here to there, along it
	var b := 0.0
	var over: Array = []             # the lanes they use: [lane, where those who come in it stop, where they are past]
	var cars: Array = []             # who is over there, or on the way
	var asked := 0.0                 # how long somebody has wanted to
	var free := 0.0                  # how long they could have gone, for all that those who come do
	var seen := 0.0                  # since they last did
	var had := 0.0                   # how long it has been theirs
	var others := false              # somebody waits to come through
	var rest := 0.0                  # left of the time in which it is theirs
	var out := false                 # they come out of a junction, round something in it


## How far over a car can go by the kind of street, with its wheels still on it. Elsewhere 1.7 m is all there is.
const ASIDE := {"main": 2.4, "core": 2.4, "side": 2.3, "ramp": 2.4, "minor": 2.1, "collector": 1.8}

var net: Dictionary
var signals: Signals
var focus := Vector3.ZERO
var foci := Foci.new()                      # the others whose streets are run from here
var facing := Vector3.FORWARD
var cars: Array[Car] = []
var hour := 10.0
var obstacles: Array = []                   # [place, radius, stays there]: people and the truck, which cars stop for or go round
var slick := Callable()                     # in winter: how fast people drive here and how they hold the road
var after_step := Callable()                # told after each step
var beacons: Array[Car] = []
var riders := Cyclists.new()
var rails := {}                             # edge -> the level crossing on it
var bus_lanes := {}                         # lanes for buses, and for whoever turns right out of them
var closed := {}                            # lane id -> s from which it is closed (cones)
var laid := {}                              # past a truck with its cones out, see `lay_way`: lane id or name of a way across -> how it runs now
var officers := {}                          # node -> the Officer who directs traffic there by hand
var walks := {}                             # street -> [from, to, half its width] of a sidewalk that is closed there, and with the crosswalk after them, that
var paddles := {}                           # lane id -> s where somebody holds a STOP paddle or a hand up
var flags := {}                             # name -> FlagZone: where people share a lane, or move over, past some work
var passes: Array[Pass] = []                # where somebody is on the wrong side of the street, to get by something
var rules := {}                             # lane id -> the FlagZone.Rule for it
var _lanes := {}
var _near: Array = []                       # [lane id, weight]
var _near_sum := 0.0
var _theirs := {}                           # lane id -> which of the others it is run for; null for the player here
var _into := {}                             # node -> lanes that end there
var _edges_at := {}                         # map square -> edges
var _tails: Array[Car] = []                  # long ones that are out of a junction but for their tail
var _on_node := {}                          # node -> cars on a way across it
var _stood := {}                            # who drives -> [seconds at a red light, seconds with nothing to wait for, their lane or null, how far to its line, where that is]
var _pushes := {}                           # who drives -> [where they have been stuck, seconds of pushing on there]
var wheels: Array[Vector3] = []             # and all they sit in, moving or not, two for each: middle, and way, half its length ahead
var zoned := {}                              # streets with a school zone: see SchoolZones.stretches
var schools: SchoolZones
var crossed := {}                            # streets with a crossing in the middle of a block: see Crossings.lines
var driven: Array[Vector3] = []             # what players drive that moves, three for each: middle, speed and way, half its length ahead
var led := false                            # another player's computer runs these cars, and this one shows them
var _acc := 0.0
var _beat := 0
var _standing := {}                         # square of CELL metres -> those of the obstacles that can be near a car in it
var _part := 1.0                            # how far the picture is from one step to the next
var _planned := false                       # the drivers have begun to think of the next step
var _steps := 0                             # how many there have been, or pictures from another player's computer
var _next := 0                              # and this one has the next turn
var _ways := 0
var _seen := 0.0
var _look := 0.0
var _rng := RandomNumberGenerator.new()
var _view := CarView.new()
var _conflicts := {}
var _boxes: Array[AnimatableBody3D] = []
var _box_to: Array[Transform3D] = []            # where each of them is on its way to
var _box_held := PackedFloat32Array()           # seconds each has been kept from there while its car stands
var _shapes: Array[BoxShape3D] = []
var _beams: Array[SpotLight3D] = []

const MIX := [["sedan", 0.36], ["suv", 0.30], ["pickup", 0.15], ["van", 0.09], ["truck", 0.05], ["bus", 0.015], ["police", 0.01], ["bucket", 0.015], ["crew", 0.01], ["engine", 0.0], ["tow", 0.0], ["ladder", 0.0], ["ambulance", 0.0]]
const DEMAND := [0.10, 0.06, 0.05, 0.05, 0.08, 0.22, 0.55, 0.95, 1.0, 0.75, 0.68, 0.72, 0.80, 0.78, 0.84, 0.98, 1.08, 1.10, 0.85, 0.62, 0.48, 0.38, 0.27, 0.17]


func setup(n: Dictionary, s: Signals) -> void:
	net = n
	signals = s
	_rng.seed = 99
	for i in net.lanes.size():
		var l: Dictionary = net.lanes[i]
		var to := int(l.to)
		if not _into.has(to):
			_into[to] = []
		_into[to].append(i)
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		var seen := {}
		for k in e.pts.size() / 2:
			var key := Vector2i(floori(e.pts[k * 2] / 200.0), floori(e.pts[k * 2 + 1] / 200.0))
			if not seen.has(key):
				seen[key] = true
				if not _edges_at.has(key):
					_edges_at[key] = []
				_edges_at[key].append(i)
	_edge_lanes()
	add_child(riders)
	riders.setup(self)
	add_child(_view)
	var room := {}
	for kind: Array in MIX:
		room[kind[0]] = CarView.MOST if kind[0] in World.PARKED else 60
	_view.setup(room)
	for i in 14:
		var b := AnimatableBody3D.new()
		b.sync_to_physics = false
		b.collision_layer = 2
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		_shapes.append(cs.shape)
		b.add_child(cs)
		b.position.y = -500.0 - i * 5.0
		add_child(b)
		_boxes.append(b)
		_box_to.append(b.transform)
		_box_held.append(0.0)
	for i in 10:
		var l := SpotLight3D.new()
		l.spot_range = 45.0
		l.spot_angle = 34.0
		l.spot_angle_attenuation = 1.6
		Headlamps.lit(l, false)
		l.light_color = Color(1.0, 0.95, 0.86)
		l.visible = false
		add_child(l)
		_beams.append(l)


var _of_edge := {}

func _edge_lanes() -> void:
	for i in net.lanes.size():
		var l: Dictionary = net.lanes[i]
		var key := int(l.e) * 2 + (1 if float(l.dir) > 0 else 0)
		if not _of_edge.has(key):
			_of_edge[key] = []
		_of_edge[key].append(i)


## A lane, unpacked the first time something needs it.
func lane(id: int) -> Lane:
	var l: Lane = _lanes.get(id)
	if l != null:
		return l
	var d: Dictionary = net.lanes[id]
	l = Lane.new()
	l.id = id
	l.edge = int(d.e)
	l.pts = Streets.lane(net, id)
	var n := l.pts.size()
	l.cum.resize(n)
	for i in n:
		if i > 0:
			l.length += l.pts[i].distance_to(l.pts[i - 1])
		l.cum[i] = l.length
	l.speed = float(net.edges[l.edge].mph) * 0.44704
	for q: Array in zoned.get(l.edge * 2 + int(d.dir), []):
		l.slow.append(_stretch(l, int(d.dir), q))
	for q: Array in crossed.get(l.edge * 2 + int(d.dir), []):
		var at := _along(l, _street(net.edges[l.edge], q[1]))
		var x: Vector3 = along(l.pts, l.cum, at)[0] - q[3].at
		l.walks.append([_along(l, _street(net.edges[l.edge], q[0])), at, _along(l, _street(net.edges[l.edge], q[2])), q[3], x.dot(q[3].right)])
	l.to = int(d.to)
	l.mv = d.mv
	l.is_left = l.mv == "L"
	l.starts = float(d.split) if d.turn else 0.0
	for k: int in d.next.size():
		var w: Dictionary = d.next[k]
		# Into the through lane: a turn bay beyond opens from it later on.
		var into := int(w.to[0])
		for t in w.to:
			if not net.lanes[int(t)].turn:
				into = int(t)
		var way := {"mv": w.mv, "to": into, "from": id, "node": l.to, "pts": Streets.way(net, id, k), "cum": PackedFloat32Array(), "length": 0.0, "id": "%d>%d" % [id, into], "n": _ways, "cars": []}
		_ways += 1
		for i: int in way.pts.size():
			if i > 0:
				way.length += way.pts[i].distance_to(way.pts[i - 1])
			way.cum.append(way.length)
		l.next.append(way)
	_lanes[id] = l
	# Its neighbours on the same side of the street.
	var here := _side(l)
	var best_l := 1.0e9
	var best_r := 1.0e9
	for q: int in _of_edge[int(d.e) * 2 + (1 if float(d.dir) > 0 else 0)]:
		if q == id:
			continue
		var o := Streets.lane(net, q)[-1]
		var at := l.pts[-1]
		var v := Vector3(o.x, at.y, o.z) - at
		var across := v.dot(here)
		if across > 0.5 and across < best_r:
			best_r = across
			l.right = q
		elif across < -0.5 and -across < best_l:
			best_l = -across
			l.left = q
	if best_r > 5.0:
		l.right = -1
	if best_l > 5.0:
		l.left = -1
	if rails.has(l.edge):
		var x: Dictionary = rails[l.edge]
		var near := 1e9
		for i in n - 1:
			var q := Geometry3D.get_closest_point_to_segment(x.at, l.pts[i], l.pts[i + 1])
			var far := Vector2(q.x - x.at.x, q.z - x.at.z).length()
			if far < near:
				near = far
				l.rail = {"x": x, "at": l.cum[i] + q.distance_to(l.pts[i])}
	var node: Dictionary = net.nodes[l.to]
	if signals.by_node.has(l.to):
		l.site = signals.by_node[l.to]
		for ap: Dictionary in l.site.approaches:
			for x: Dictionary in ap.lanes:
				if int(x.id) == id:
					l.ap = ap
		for q in l.site.ctl.detectors:
			if q.lane == id:
				l.dets.append(q)
	else:
		for leg: Dictionary in node.legs:
			if int(leg.e) == l.edge and bool(leg.stops):
				l.stops = true
	return l


## A stretch of a street, in meters along one of its lanes. One that begins or ends with the street goes on past its end.
func _stretch(l: Lane, dir: int, q: Array) -> Array:
	var e: Dictionary = net.edges[l.edge]
	var out := []
	for i in 2:
		# `q` counts along the street, and a lane may run against it.
		var s: float = q[i] if dir == 0 else q[1 - i]
		var past: bool = s < 0.6 if dir == 0 else s > float(e.len) - 0.6
		var end: bool = s > float(e.len) - 0.6 if dir == 0 else s < 0.6
		out.append(-30.0 if i == 0 and past else (INF if i == 1 and end else _along(l, _street(e, s))))
	return out + [q[2]]


## A place so many meters along the middle of a street.
static func _street(e: Dictionary, s: float) -> Vector2:
	var p: Array = e.pts
	for k in range(2, p.size(), 2):
		var a := Vector2(p[k - 2], p[k - 1])
		var b := Vector2(p[k], p[k + 1])
		var n := a.distance_to(b)
		if s <= n or k == p.size() - 2:
			return a.lerp(b, s / maxf(n, 0.01))
		s -= n
	return Vector2.ZERO


## How far along a lane is beside this place.
static func _along(l: Lane, at: Vector2) -> float:
	var best := 0.0
	var least := INF
	for k in range(1, l.pts.size()):
		var a := Vector2(l.pts[k - 1].x, l.pts[k - 1].z)
		var c := Geometry2D.get_closest_point_to_segment(at, a, Vector2(l.pts[k].x, l.pts[k].z))
		if c.distance_squared_to(at) < least:
			least = c.distance_squared_to(at)
			best = l.cum[k - 1] + a.distance_to(c)
	return best


## The limit at a place in a lane now, in meters a second.
func limit(l: Lane, s: float) -> float:
	var out := l.speed
	for q: Array in l.slow:
		if q[2].on and s >= q[0] and s <= q[1]:
			out = minf(out, q[2].speed)
	return out


## How fast a car may be that is put down here: one just before a school zone has slowed down for it already.
func _sets_in(l: Lane, s: float) -> float:
	var out := l.speed
	for q: Array in l.slow:
		if q[2].on and s <= q[1]:
			out = minf(out, sqrt(q[2].speed * q[2].speed + EASE * maxf(0.0, q[0] - s)))
	return out


const EASE := 1.1                    # how hard drivers brake for a limit they see coming: they lift their foot early, and in a truck earlier

## How fast a driver goes for the beacons of a school: slow where they flash, and slowing down on the way there.
func _school(c: Car, l: Lane) -> float:
	if not c.link.is_empty():
		return _slow_from(c, lane(c.link.to), c.s - c.link.length)
	var out := _slow_from(c, l, c.s)
	if c.want >= 0 and c.want < l.next.size() and l.length - c.s < 110.0:
		var w: Dictionary = l.next[c.want]
		if zoned.has(lane(w.to).edge * 2 + int(net.lanes[w.to].dir)):
			out = minf(out, _slow_from(c, lane(w.to), c.s - l.length - w.length))
	return out


func _slow_from(c: Car, l: Lane, s: float) -> float:
	var out := INF
	for q: Array in l.slow:
		if q[2].on and s <= q[1]:
			var v: float = q[2].speed * minf(c.pace, 1.08)
			# A second ahead, for it takes a moment until it slows down.
			out = minf(out, sqrt(v * v + 2.0 * minf(EASE, c.a_max * 0.75) * maxf(0.0, q[0] - s - c.v)))
	return out


func _side(l: Lane) -> Vector3:
	var d := (l.pts[-1] - l.pts[-2]).normalized()
	return Vector3(-d.z, 0, d.x)


static func along(pts: PackedVector3Array, cum: PackedFloat32Array, s: float) -> Array:
	var n := pts.size()
	if s <= 0.0:
		return [pts[0], (pts[1] - pts[0]).normalized()]
	if s >= cum[n - 1]:
		return [pts[n - 1], (pts[n - 1] - pts[n - 2]).normalized()]
	var i := cum.bsearch(s)
	i = clampi(i, 1, n - 1)
	var a := pts[i - 1]
	var b := pts[i]
	var span := cum[i] - cum[i - 1]
	return [a.lerp(b, (s - cum[i - 1]) / maxf(span, 0.001)), (b - a).normalized()]


## The place alone, for those who do not ask the way: it is wanted several times for every car in every step.
static func point(pts: PackedVector3Array, cum: PackedFloat32Array, s: float) -> Vector3:
	if s <= 0.0:
		return pts[0]
	var n := pts.size()
	if s >= cum[n - 1]:
		return pts[n - 1]
	var i := clampi(cum.bsearch(s), 1, n - 1)
	return pts[i - 1].lerp(pts[i], (s - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 0.001))


# ---------------------------------------------------------------- who is about

func demand() -> float:
	var h := int(hour) % 24
	return lerpf(DEMAND[h], DEMAND[(h + 1) % 24], hour - floorf(hour)) * GameState.traffic_density


func _find_near() -> void:
	var seen := {}
	_near_sum = _lanes_about(focus, _near, seen)
	_theirs.clear()
	if foci.list.is_empty():
		return
	for q: Array in _near:
		_theirs[q[0]] = null
	for o in foci.list:
		# Where two are near each other the streets they share count once.
		o.sum = _lanes_about(o.at, o.near, seen)
		for q: Array in o.near:
			_theirs[q[0]] = o


## The lanes in use, near anybody: [lane id, weight].
func about() -> Array:
	if foci.list.is_empty():
		return _near
	var out := _near.duplicate()
	for o in foci.list:
		out.append_array(o.near)
	return out


## Puts the lanes round a place in `out`, but for streets that are in `had` already, and says how much they carry.
func _lanes_about(at: Vector3, out: Array, had: Dictionary) -> float:
	out.clear()
	var sum := 0.0
	var k := Vector2i(floori(at.x / 200.0), floori(at.z / 200.0))
	var seen := {}
	for j in range(-2, 3):
		for i in range(-2, 3):
			for e: int in _edges_at.get(k + Vector2i(i, j), []):
				if not had.has(e):
					seen[e] = true
					had[e] = true
	for e: int in seen:
		var ed: Dictionary = net.edges[e]
		for side in 2:
			var list: Array = _of_edge.get(e * 2 + side, [])
			for id: int in list:
				var d: Dictionary = net.lanes[id]
				if d.turn:
					continue
				# Cars on this lane at once: flow over speed.
				var w: float = float(ed.vol) * 0.085 * 0.5 / maxf(1.0, list.size()) / (float(ed.mph) * 1609.0) * float(ed.len)
				w = minf(w, float(ed.len) / 14.0) * (0.12 if bus_lanes.has(id) else 1.0)
				out.append([id, w])
				sum += w
	return sum


func wanted() -> int:
	return mini(roundi(_near_sum * demand() * 1.9), MOST)


## For one of the others.
func wanted_by(o: Foci.Other) -> int:
	return mini(roundi(o.sum * demand() * 1.9), mini(OTHER, OTHERS / foci.list.size()))


## Counts the cars of each of the others, and gives back how many are left for the player here.
func _count() -> int:
	if foci.list.is_empty():
		return cars.size()
	for o in foci.list:
		o.count = 0
	var n := 0
	for c in cars:
		var o: Foci.Other = _theirs[c.lane] if _theirs.has(c.lane) else foci.whose(c.pos, focus)
		if o == null:
			n += 1
		else:
			o.count += 1
	return n


## Fills the streets at once, for a start or a jump across the map.
func populate() -> void:
	if led:
		# Theirs come by themselves, and those of the place the player left are no use.
		cars.clear()
		empty_lanes()
		_find_near()
		return
	if not foci.list.is_empty():
		_move_on()
		return
	clear()
	_find_near()
	for i in wanted() * 5:
		if cars.size() >= wanted():
			break
		_spawn(0.0)
		Boot.breathe()
	riders.populate()
	for i in 90:
		_step()
		Boot.breathe()
	_draw(1.0)


## The same when others are about: what they see stays as it is.
func _move_on() -> void:
	_find_near()
	_leave()
	var n := _count()
	for i in wanted() * 5:
		if n >= wanted():
			break
		if _spawn(0.0):
			n += 1
	riders.populate()
	_draw(1.0)


func clear() -> void:
	cars.clear()
	passes.clear()
	_tails.clear()
	_planned = false
	beacons.clear()
	riders.clear()
	for l: Lane in _lanes.values():
		l.cars.clear()
		for w: Dictionary in l.next:
			w.cars.clear()
	_on_node.clear()


## A car somewhere round the player, or round one of the others.
func _spawn(nearest_allowed: float, o: Foci.Other = null) -> bool:
	var near := o.near if o else _near
	if near.is_empty():
		return false
	var x := _rng.randf() * (o.sum if o else _near_sum)
	var id: int = near[-1][0]
	for q: Array in near:
		x -= q[1]
		if x <= 0.0:
			id = q[0]
			break
	var l := lane(id)
	var s := _rng.randf_range(6.0, maxf(7.0, l.length - 12.0))
	var at: Vector3 = along(l.pts, l.cum, s)[0]
	var here := o.at if o else focus
	if Vector2(at.x - here.x, at.z - here.z).length() > RADIUS:
		return false
	if nearest_allowed > 0.0:
		if not foci.unseen(at, focus, facing, nearest_allowed, 260.0):
			return false
	elif not foci.list.is_empty():
		# The streets fill up at once for one of them, not before the eyes of the rest.
		if o and not Foci._unseen(at, focus, facing, 150.0, 260.0, 0.35):
			return false
		for q in foci.list:
			if q != o and not Foci._unseen(at, q.at, q.facing, 150.0, 260.0, 0.35):
				return false
	# No faster than it could stop behind whoever is next, or at the line.
	var v := minf(_sets_in(l, s) * 0.8, sqrt(6.0 * maxf(l.length - s, 1.0)))
	for c in cars:
		if c.pos.distance_squared_to(at) < 144.0:
			return false             # in the lane beside, still half in this one, or just coming into it
	for q: Array in obstacles:
		if at.distance_squared_to(q[0]) < 100.0:
			return false             # the player's truck, a wreck, or somebody on foot
	for c: Car in _on_node.get(_begins(l), []):
		if c.link.to == id and c.link.length - c.s + s < 14.0 + c.v:
			return false
	for c: Car in l.cars:
		if absf(c.s - s) < 14.0 or c.s > s and c.s - c.length - s < 5.0 + c.v or c.s < s and s - c.s < 14.0 + c.v:
			return false
		if c.s > s:
			v = minf(v, sqrt(c.v * c.v + 6.0 * (c.s - c.length - s - 3.0)))
	if closed.has(id) and s > closed[id] - 30.0 or riders.at(at, 12.0):
		return false
	if rules.has(id) and s > rules[id].hold - 25.0 and s < rules[id].out + 12.0:
		return false
	for p in passes:
		if p.over.any(func(q: Array) -> bool: return q[0] == id and s > float(q[1]) - 40.0 and s < float(q[2]) + 10.0):
			return false
	if _seen_too_late(l, s):
		return false
	for q: Array in l.walks:
		if s < q[2] and q[1] - s < 80.0 and q[3].waits + q[3].over.size() > 0:
			return false             # who crosses there has looked this way already
	add_car(id, s, -1, v)
	return true


## Whether somebody at the junction ahead has already looked this way and is about to cross, and could not have reckoned with
## a car that is suddenly on its way there.
func _seen_too_late(l: Lane, s: float) -> bool:
	if l.length - s > l.speed * SEES or l.site != null and _shown(l) == "R":
		return false
	for a: Car in _on_node.get(l.to, []):
		if a.s < a.link.length * 0.8 and l.next.any(func(w: Dictionary) -> bool: return _cross(w, a.link)):
			return true
	for id: int in _into.get(l.to, []):
		var o: Lane = _lanes.get(id)
		if o == null or id == l.id or o.cars.is_empty() or o.site != null and _shown(o) == "R":
			continue
		var a: Car = o.cars[0]
		if a.want >= 0 and a.want < o.next.size() and o.length - a.s < 6.0 + a.v * 3.0 and l.next.any(func(w: Dictionary) -> bool: return _cross(w, o.next[a.want])):
			return true
	return false


## One more car in a lane, `s` along it. `want` is which of the lane's ways it takes; below zero it chooses.
func add_car(id: int, s: float, want := -1, v := -1.0) -> Car:
	var l := lane(id)
	if v < 0.0:
		v = minf(_sets_in(l, s) * 0.8, sqrt(6.0 * maxf(l.length - s, 1.0)))
	var c := Car.new()
	c.lane = id
	c.s = s
	c.v = v
	var r := _rng.randf()
	for m: Array in MIX:
		r -= m[1]
		if r <= 0.0:
			c.kind = m[0]
			break
	c.length = Vehicles.LENGTH[c.kind]
	c.paint = Vehicles.PAINT[_rng.randi() % Vehicles.PAINT.size()]
	if c.kind in ["bus", "bucket", "crew", "police"]:
		c.paint = Color(0.82, 0.82, 0.80)
	c.a_max = _rng.randf_range(1.5, 2.3) * (0.6 if c.length > 7.0 else 1.0)
	c.pace = _rng.randf_range(0.94, 1.14)
	c.want = _choose(l) if want < 0 else want
	_place(c)
	c.old_pos = c.pos
	c.old_dir = c.dir
	cars.append(c)
	_enter(l, c)
	return c


func _enter(l: Lane, c: Car) -> void:
	var i := 0
	while i < l.cars.size() and l.cars[i].s > c.s:
		i += 1
	l.cars.insert(i, c)


func _choose(l: Lane) -> int:
	if l.next.is_empty():
		return -1
	var sum := 0.0
	var w: Array[float] = []
	for q: Dictionary in l.next:
		var x: float = {"T": 1.0, "L": 0.22, "R": 0.26}.get(q.mv, 0.02)
		if closed.has(q.to):
			x *= 0.02
		if not laid.is_empty() and shut(q):
			x *= 0.0001
		w.append(x)
		sum += x
	var r := _rng.randf() * sum
	for i in w.size():
		r -= w[i]
		if r <= 0.0:
			return i
	return 0


# ---------------------------------------------------------------- time

func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 1.0
		_find_near()
		if not led:
			riders.look()
	if led:
		_follow(delta)
		riders.follow(delta)
		return
	_acc = minf(_acc + delta, 0.25)
	while _acc >= STEP:
		_acc -= STEP
		_step()
	# Between two steps the drivers think, some in each frame, so that no frame has all the work of a step in it.
	if _acc > 0.0:
		_think_on(minf(1.0, _acc / maxf(STEP - delta, 0.001)))
	_draw(_acc / STEP)
	riders.draw(_acc / STEP, delta)


## Somebody else's cars: they glide from where they last were to where they are, and are seen by the detectors.
func _follow(delta: float) -> void:
	_acc += delta
	_seen += delta
	if _seen >= STEP:
		_seen = 0.0
		for s in signals.awake:
			if s.catch_up <= 0:
				_sense(s)
	_draw(clampf(_acc / 0.1, 0.0, 1.4))


## New places for them have come.
func shown() -> void:
	_steps += 1
	_acc = 0.0


func empty_lanes() -> void:
	for l: Lane in _lanes.values():
		if not l.cars.is_empty():
			l.cars.clear()


## The cars are ours to drive again: those in a lane drive on, those half way across a junction are let go.
func settle_in() -> void:
	# Theirs follow no way of ours.
	riders.hear([])
	riders.clear()
	_acc = 0.0
	_planned = false
	_on_node.clear()
	for c: Car in cars.duplicate():
		if not c.link.is_empty() or c.trouble > 0.0 or c.beacon or c.lane < 0:
			if c.lane >= 0:
				lane(c.lane).cars.erase(c)
			cars.erase(c)
			continue
		c.steer = c.pos + c.dir * c.length * 0.32
		c.rear = c.pos - c.dir * c.length * 0.26
		if c.want < 0 or c.want >= lane(c.lane).next.size():
			c.want = _choose(lane(c.lane))
	beacons.clear()


func _step() -> void:
	_plan()
	_go()


const CELL := 40.0                           # metres, as far as a driver looks for what stands in the street
const NOTHING: Array = []

## Every obstacle in its square and in those round it, so that a driver need not look at all there are.
func _sort_out() -> void:
	_standing.clear()
	for o: Array in obstacles:
		var at: Vector3 = o[0]
		var k := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
		for x in range(k.x - 1, k.x + 2):
			for z in range(k.y - 1, k.y + 2):
				var q := Vector2i(x, z)
				if _standing.has(q):
					_standing[q].append(o)
				else:
					_standing[q] = [o]


## The first half of a step: who comes and goes, and what each driver wants.
func _plan() -> void:
	_think_on(1.0)


## So much of it, from 0 to 1.
func _think_on(part: float) -> void:
	if not _planned:
		_begin()
	var upto := ceili(cars.size() * part)
	while _next < upto:
		var c := cars[_next]
		_next += 1
		_think(c)


func _begin() -> void:
	_planned = true
	_next = 0
	_leave()
	if _count() < wanted():
		for i in 2:
			_spawn(150.0)
	for o in foci.list:
		if o.count < wanted_by(o):
			for i in 8 if o.fresh > 0.0 else 2:
				_spawn(0.0 if o.fresh > 0.0 else 150.0, o)
		o.fresh -= STEP
	_sort_out()


## Those that are far from everybody go. Three times a second is soon enough to see it.
func _leave() -> void:
	_beat = (_beat + 1) % 5
	if _beat != 0:
		return
	for i in range(cars.size() - 1, -1, -1):
		if foci.gap(cars[i].pos, focus) > DROP:
			_remove(i)


## The second half: everybody moves.
func _go() -> void:
	_planned = false
	_steps += 1
	if not passes.is_empty():
		_passes()
	if not _tails.is_empty():
		_tails = _tails.filter(func(c: Car) -> bool: return c.link.is_empty() and c.s < c.length + 1.0 and c in cars)
	for i in range(cars.size() - 1, -1, -1):
		_move(cars[i], i)
	riders.step()
	for o: Officer in officers.values():
		o.step(STEP)
	for s in signals.awake:
		if s.catch_up <= 0:
			_sense(s)
	for f: FlagZone in flags.values():
		f.step(self, STEP)
	if after_step.is_valid():
		after_step.call()


func _remove(i: int) -> void:
	var c := cars[i]
	if c.link.is_empty():
		lane(c.lane).cars.erase(c)
	else:
		c.link.cars.erase(c)
		_on_node[c.link.node].erase(c)
	cars.remove_at(i)
	beacons.erase(c)
	_unbox(c)
	for p in passes:
		p.cars.erase(c)


## Takes a car out of the traffic, to become something else.
func pull(c: Car) -> void:
	_remove(cars.find(c))


## Its box is off at once: a box moved away is swept there, and would take whatever stands there now with it.
func _unbox(c: Car) -> void:
	for b in _boxes:
		if b.has_meta("car") and b.get_meta("car") == c:
			b.collision_layer = 0
			b.set_meta("car", null)


## Nobody who drives by pushes this body.
func let_be(body: PhysicsBody3D) -> void:
	for b in _boxes:
		body.add_collision_exception_with(b)


## A truck is about to stand at `at`: cars that are just there are gone, or the two would push each other away. So are
## those that could not stop before it any more, whichever way they come, along the street or over a junction. One that
## somebody could see go, and that is not there yet, stays and has slowed down in time.
func make_room(at: Vector3, heading: Vector3, half := 5.5) -> void:
	if led:
		return                      # another player's computer drives them, and looks after them
	for c: Car in cars.duplicate():
		if c.pos.distance_squared_to(at) > 14400.0 or absf(c.pos.y - at.y) > 6.0:
			continue
		if _would_be_in(c.pos, c.dir, at, heading, half + c.length / 2.0 * absf(c.dir.dot(heading)), c.length / 2.0):
			pull(c)
			continue
		var stop := _pulls_up_in(c, c.v)
		var free := _free_before(c, at, heading, half, stop)
		if free >= stop:
			continue
		if free < 2.0 or foci.unseen(c.pos, focus, facing, 25.0, 260.0):
			pull(c)
			continue
		while c.v > 0.5 and _pulls_up_in(c, c.v) > free:
			c.v = maxf(0.0, c.v - 0.5)


## How far a car goes before it stands, for a driver who sees something new and brakes as one does in a street.
func _pulls_up_in(c: Car, v: float) -> float:
	return 3.0 + v * 0.6 + v * v / (5.0 * clampf(c.grip, 0.3, 1.0))


## How far the nose of a car can go on its way before the car is in what stands at `at`, looked at as far as `upto`.
func _free_before(c: Car, at: Vector3, heading: Vector3, half: float, upto: float) -> float:
	var l := lane(c.lane)
	var ways := []                  # [its points, how far along each of them is, where on it the nose is when this begins]
	var next: Dictionary = c.link
	if next.is_empty():
		ways.append([l.pts, l.cum, c.s])
		if c.want >= 0 and c.want < l.next.size():
			next = l.next[c.want]
	if not next.is_empty():
		ways.append([next.pts, next.cum, c.s if not c.link.is_empty() else 0.0])
		var after := lane(next.to)
		ways.append([after.pts, after.cum, 0.0])
	var gone := 0.0
	for w: Array in ways:
		var end: float = (w[1] as PackedFloat32Array)[-1]
		var s: float = w[2]
		while s < end:
			var p := along(w[0], w[1], s)
			if _would_be_in(p[0], p[1], at, heading, half, 0.0):
				return gone
			if gone >= upto:
				return gone
			s += 1.0
			gone += 1.0
	return INF


## Whether a car whose middle or nose is at `p` is in what stands at `at` and reaches `half` before and behind it.
func _would_be_in(p: Vector3, dir: Vector3, at: Vector3, heading: Vector3, half: float, own: float) -> bool:
	var d := p - at
	var side := heading.cross(Vector3.UP)
	var across := absf(dir.dot(side))
	return absf(d.y) < 4.0 and absf(d.dot(heading)) < half + 0.5 + across and absf(d.dot(side)) < 1.7 + absf(dir.dot(heading)) + own * across


## Whether one more can be put into a lane, with its nose at `s`: not on top of anybody, nor before somebody who could not
## stop any more, in the lane or on the way over the junction into it.
func room_for(l: Lane, s: float, length: float) -> bool:
	var tail := s - length
	for c: Car in l.cars:
		if c.s - c.length < s + 2.0 and c.s + 2.0 + _stops_in(c, false) > tail:
			return false
	for c: Car in _on_node.get(_begins(l), []):
		if c.link.to == l.id and c.link.length - c.s + tail < 2.0 + _stops_in(c, false):
			return false
	return true


## A police car on its way along a lane to `to`, or null when there is no room to put one in yet.
func beacon_car(id: int, to: Vector3, from: float, kind := "police") -> Car:
	var l := lane(id)
	var best := maxf(6.0, from)
	if not room_for(l, best, Vehicles.LENGTH[kind]):
		return null
	var c := Car.new()
	c.lane = id
	c.s = best
	c.v = l.speed * 0.7
	c.kind = kind
	c.length = Vehicles.LENGTH[kind]
	c.paint = Color(0.82, 0.82, 0.80)
	c.a_max = 2.6 if kind == "police" else 1.9
	c.beacon = true
	c.goal = to
	c.want = _straight(l)
	_place(c)
	c.old_pos = c.pos
	c.old_dir = c.dir
	cars.append(c)
	beacons.append(c)
	_enter(l, c)
	return c


## Puts a bus on a route: which way it takes out of each lane, and where it stops for people.
func put_bus(id: int, s: float, route: Dictionary, calls: Array) -> Car:
	var l := lane(id)
	for c: Car in l.cars:
		if absf(c.s - s) < 18.0:
			return null
	var c := Car.new()
	c.lane = id
	c.s = s
	c.v = l.speed * 0.6
	c.kind = "bus"
	c.length = Vehicles.LENGTH.bus
	c.paint = Color(0.82, 0.82, 0.80)
	c.a_max = 1.1
	c.pace = 0.95
	c.route = route
	c.calls = calls
	c.want = _way(c, l)
	_place(c)
	c.old_pos = c.pos
	c.old_dir = c.dir
	cars.append(c)
	_enter(l, c)
	return c


## One more car at the start of a lane, for a crowd that all leaves at once. False when there is no room yet.
## `there` puts it in a gap the caller has made, with others behind it.
func pour(id: int, from := 6.0, there := false) -> Car:
	var l := lane(id)
	if not there and not l.cars.is_empty() and l.cars[-1].s - l.cars[-1].length < from + 9.0:
		return null
	var c := Car.new()
	c.lane = id
	c.s = from
	c.v = minf(l.speed * 0.6, 7.0)
	c.kind = ["sedan", "suv", "sedan", "van"][_rng.randi() % 4]
	c.length = Vehicles.LENGTH[c.kind]
	c.paint = Crashes.COLORS.values()[_rng.randi() % Crashes.COLORS.size()]
	c.pace = _rng.randf_range(0.88, 1.08)
	c.want = _choose(l)
	_place(c)
	c.old_pos = c.pos
	c.old_dir = c.dir
	cars.append(c)
	_enter(l, c)
	return c


## Which way somebody takes out of a lane: their route's, where they have one.
func _way(c: Car, l: Lane) -> int:
	return int(c.route[l.id]) if c.route.has(l.id) else _choose(l)


## The stop ahead of a bus, or a great many metres. It stands there a while and goes on.
func _call(c: Car, l: Lane) -> float:
	while not c.calls.is_empty() and c.calls[0][0] == l.id and c.s > float(c.calls[0][1]) + 4.0:
		c.calls.pop_front()
	if c.calls.is_empty() or c.calls[0][0] != l.id:
		return 999.0
	var to := float(c.calls[0][1]) - c.s
	if to < 2.5 and c.stopped > 9.0 + fmod(c.calls[0][1], 7.0):
		c.calls.pop_front()
		return 999.0
	return to


func _straight(l: Lane) -> int:
	for i in l.next.size():
		if l.next[i].mv == "T":
			return i
	return _choose(l)


## Where a car has to stop for the railroad: metres ahead, or a great many. Everybody stops for the lights;
## most do not drive on to the track unless there is room for them past it, and the rest do. With dead gates and an
## officer there nobody does.
func _track(c: Car, l: Lane, ahead: Car) -> float:
	var x: Dictionary = l.rail.x
	var left: float = l.rail.at - Railway.STOP - c.s
	if left < -1.5 or left > 90.0:
		return 999.0
	if x.closed:
		return 999.0 if left < c.v * c.v / 9.0 - 1.0 else maxf(left, 0.0)
	if left < 0.0:
		return 999.0
	if c.kind == "bus" and not c.looked:
		if c.stopped > 2.0 and left < 3.0:
			c.looked = true
		return left
	if ahead != null and left < 30.0 and (x.has("failed") or fmod(c.pace * 1000.0, 1.0) < 0.85):
		var room: float = ahead.s - ahead.length - (l.rail.at + Railway.CLEAR)
		if room > -Railway.STOP * 2.0 and room < c.length + GAP + 0.5 and ahead.v < 3.5:
			return left
		if x.has("failed"):
			# Those ahead may be moving now and stand at a red light in a moment: there has to be room for all of them to stop.
			room = l.length - l.rail.at - Railway.CLEAR
			for q in l.cars:
				if q == c:
					break
				if q.trouble == 0.0:
					room -= q.length + GAP
			if room < c.length + 0.5:
				return left
	return 999.0


## What a driver wants to do with the pedals.
func _think(c: Car) -> void:
	if c.trouble > 0.0:
		c.acc = -8.0
		return
	if c.run >= 0.0:
		c.acc = clampf((c.run - c.v) * 3.0, -5.0, 5.0)
		return
	var l := lane(c.lane)
	var street := c.link.is_empty()      # and not in a junction
	var first := false                   # in line, with nobody between it and the junction
	var gap := 999.0
	var lead_v := 99.0
	var line := 999.0                    # and to where it stops for a crossing, even if somebody ahead of it goes on over that
	var after: FlagZone.Rule = null      # of the lane it is going into
	var rule: FlagZone.Rule = null if rules.is_empty() or not street else rules.get(c.lane)
	var aim := 0.0                       # what lies ahead is seen from where it is going to be
	if rule and rule.swings(c) and not rule.stands(c):
		# A long one is still on its way over when its nose is there.
		aim = rule.lat - c.lat - (c.pos - c.steer - c.dir * c.length * 0.18).dot(Vector3(-c.course.z, 0, c.course.x))
	var ease_ := INF                     # what is enough to let somebody get out of the way
	var top := l.speed * c.pace
	if c.beacon:
		top = maxf(l.speed * 1.25, 16.0)
	elif schools != null and schools.on > 0:
		top = minf(top, _school(c, l))
	if slick.is_valid():
		var feel: Vector2 = slick.call(c)
		top *= feel.x
		c.grip = feel.y
	elif c.grip < 1.0:
		c.grip = 1.0
	if street:
		var i := l.cars.find(c)
		if c.beacon:
			# Past those that have pulled over.
			while i > 0 and _clear_of(c, l.cars[i - 1]):
				i -= 1
		while i > 0 and l.cars[i - 1].trouble > 0.0:
			i -= 1    # not a queue, but something to go round
		first = i <= 0
		if not l.rail.is_empty():
			var g := _track(c, l, l.cars[i - 1] if i > 0 else null)
			if g < 900.0:
				gap = g + GAP - 0.4
				lead_v = 0.0
		if i > 0:
			var a: Car = l.cars[i - 1]
			var g := a.s - a.length - c.s
			if g < gap:
				gap = g
				lead_v = a.v
		else:
			# First in line: what the junction says, and whoever is just past it.
			var left := l.length - c.s
			if left < 90.0:
				var stop := _must_stop(c, l, left) or riders.in_way(c, l, left) if not c.beacon else _heeds(c, l, left)
				if stop:
					if left - 0.4 + GAP < gap:
						gap = left - 0.4 + GAP
						lead_v = 0.0
				elif c.want >= 0:
					var w: Dictionary = l.next[c.want]
					var g := left + _tail(w)
					if g < gap:
						gap = g
						lead_v = _tail_v
					if not laid.is_empty() and _easy.has(w.id):
						top = minf(top, sqrt(pow(_easy[w.id].z, 2.0) + 2.0 * 1.6 * left))
					if l.site != null and w.mv != "L" and left < 60.0 and c.v > 4.0 and _on_node.has(w.node):
						var secs := _clears(c, w)
						if secs > 0.0:
							# To be there just after them, and no harder on the brakes than is comfortable.
							secs += 0.4
							ease_ = clampf(2.0 * (left / secs - c.v) / secs, -3.0, c.a_max)
					if w.mv in ["L", "R"]:
						top = minf(top, sqrt(pow(5.4 if w.mv == "L" else 4.2, 2.0) + 2.0 * 1.6 * left))
				elif left + 2.0 < gap:
					gap = left + 2.0
					lead_v = 0.0
		if c.beacon and l.site != null and l.length - c.s < 60.0 and l.site.aspect(l.ap) not in ["G", "GA"]:
			# Through a red with care: slow enough to stop for whoever has not heard.
			top = minf(top, sqrt(16.0 + 2.0 * 1.6 * (l.length - c.s)))
		if not c.calls.is_empty():
			var g := _call(c, l)
			if rule and c.s + g > rule.hold - 12.0 and c.s + g < rule.out + c.length:
				g = 999.0        # the stop is closed while they work there
			if g + GAP - 0.4 < gap:
				gap = maxf(0.3, g + GAP - 0.4)
				lead_v = 0.0
		if paddles.has(c.lane) and not c.beacon:
			var g: float = paddles[c.lane] - c.s
			if g > maxf(-1.0, c.v * c.v / 9.0 - 1.0) and g + GAP - 0.4 < gap:
				gap = maxf(g, 0.0) + GAP - 0.4
				lead_v = 0.0
		if c.want >= 0 and not (closed.is_empty() and laid.is_empty()) and not c.beacon and (barred(l.next[c.want].to) or shut(l.next[c.want])):
			_turn_off(c, l)
		elif first and c.stopped > TIRED and c.want >= 0 and l.next.size() > 1 and not c.beacon and c.route.is_empty() and l.length - c.s < 3.0:
			_another_way(c, l)
		if not laid.is_empty() and _easy.has(c.lane):
			var by_: Vector3 = _easy[c.lane]
			if c.s < by_.y + c.length:
				top = minf(top, sqrt(by_.z * by_.z + 2.0 * 1.6 * maxf(0.0, by_.x - c.s)))
		if closed.has(c.lane) and not c.beacon:
			var g: float = closed[c.lane] - c.s
			if g > 0.0 and g < gap:
				gap = g
				lead_v = 0.0
			if g < 90.0:
				# Until it opens a turn lane runs along the lane beside it, and whoever went over to it would drive on into what
				# closes that one. So only when there is no other.
				var over := l.left
				if over < 0 or closed.has(over) or l.right >= 0 and c.s < lane(over).starts:
					over = l.right
				_change(c, l, over)
		if rule:
			var g := rule.gap(c, rule.at(c))
			if g < 900.0 and g + GAP - 0.4 < gap:
				gap = g + GAP - 0.4
				lead_v = 0.0
	else:
		var i: int = c.link.cars.find(c)
		while i > 0 and c.link.cars[i - 1].trouble > 0.0:
			i -= 1
		if i > 0:
			var a: Car = c.link.cars[i - 1]
			gap = a.s - a.length - c.s
			lead_v = a.v
		elif c.link.has("hold"):
			# In at a fuel station, see FuelGuests: to the pump, and then to the edge of the street.
			if c.link.hold < 900.0:
				gap = maxf(0.3, c.link.hold - c.s + GAP - 0.4)
				lead_v = 0.0
		else:
			var q := lane(c.link.to)
			if not q.cars.is_empty():
				var a: Car = q.cars[-1]
				gap = c.link.length - c.s + a.s - a.length
				lead_v = a.v
		if closed.has(c.link.to) and not c.beacon:
			# Closed not far past the junction: it slows down for that while it is still on its way across.
			var g: float = c.link.length - c.s + closed[c.link.to] - float(c.link.get("enter", 0.0))
			if g > 0.0 and g < gap:
				gap = g
				lead_v = 0.0
		if not rules.is_empty() and rules.has(c.link.to):
			after = rules[c.link.to]
			var g := after.gap(c, c.s - c.link.length)
			if g < 900.0 and g + GAP - 0.4 < gap:
				gap = g + GAP - 0.4
				lead_v = 0.0
		if not laid.is_empty() and _easy.has(c.link.id):
			top = minf(top, _easy[c.link.id].z)
		if c.link.mv in ["L", "R"]:
			top = 6.2 if c.link.mv == "L" else 4.8
	if not crossed.is_empty():
		var g := _for_walkers(c, l, street)
		line = maxf(g, 0.0) + GAP - 0.4
		if g + GAP - 0.4 < gap:
			gap = maxf(g, 0.0) + GAP - 0.4
			lead_v = 0.0
	if not passes.is_empty():
		var g := _let_by(c)
		if g < 900.0 and street:
			# Nor on a crosswalk, to wait for those who come round something: then before it.
			for q: Array in l.walks:
				var to: float = q[0] - c.s
				if to > -0.3 and g > to and c.s + g - c.length < q[2] and c.v * c.v < 6.0 * maxf(to, 0.05):
					g = maxf(to, 0.0)
		if g + GAP - 0.4 < gap:
			gap = maxf(g, 0.0) + GAP - 0.4
			lead_v = 0.0
	# The tail of one from the same lane that goes another way, and is not out of this one's yet.
	if not street or first and l.length - c.s < 25.0 and c.want >= 0 and c.want < l.next.size():
		var on: Dictionary = c.link if not street else l.next[c.want]
		for a: Car in _on_node.get(on.node, []):
			if a.link.from == on.from and a.link.to != on.to and a.trouble == 0.0 and (street or a.s > c.s):
				# All of it, and not only its end: one that has backed up may stand across the way with its side.
				var half := a.dir * a.length * 0.5
				for k in range(1, on.pts.size()):
					var two := Geometry3D.get_closest_points_between_segments(a.pos - half, a.pos + half, on.pts[k - 1], on.pts[k])
					var end := two[0]
					var q := two[1]
					if Vector2(q.x - end.x, q.z - end.z).length() < 1.95 + (0.25 if a.length > 7.0 or c.length > 7.0 else 0.0):
						var g: float = on.cum[k - 1] + q.distance_to(on.pts[k - 1]) - (c.s if not street else c.s - l.length)
						if g > -1.0 and g < gap:
							gap = maxf(g, 0.3)
							lead_v = a.v
						break
	# Whoever leans into its path from beside: round something, or with its tail not yet in the turn lane.
	var beside: Array = []
	if street:
		if l.left >= 0:
			beside.append(lane(l.left).cars)
		if l.right >= 0:
			beside.append(lane(l.right).cars)
		if first and c.want >= 0 and l.length - c.s < 25.0 and c.want < l.next.size() and _on_node.has(l.to):
			beside.append(_on_node[l.to])
	else:
		beside.append(_on_node.get(c.link.node, []))
		beside.append(lane(c.link.to).cars)
	var see := 12.0 + c.v * 2.5
	for list: Array in beside:
		for a: Car in list:
			if a == c or a.trouble > 0.0:
				continue
			if a.s < c.s - 45.0 and street and a.link.is_empty():
				break                # they stand in order: from here on all are behind it
			if not street and not a.link.is_empty() and a.link.to == c.link.to and a.link.from != c.link.from:
				# Two ways into one lane: whoever is nearer to it goes first, and the other falls in behind.
				var mine: float = c.link.length - c.s
				var its: float = a.link.length - a.s
				if its < mine or its == mine and a.uid < c.uid:
					var g := maxf(0.3, mine - its - a.length)
					if g < gap:
						gap = g
						lead_v = a.v
				continue
			var to := a.pos - c.pos
			var ahead := to.dot(c.course)
			var near_ := maxf(0.3, ahead - (a.length + c.length) * 0.5)
			if ahead <= 0.5 or near_ >= gap:
				continue             # whatever it is, it is not what this one stops for
			if to.length_squared() > see * see or absf(to.y) > 3.0 or a.dir.dot(c.course) < 0.6:
				continue
			var way_ := Vector3(-c.course.z, 0, c.course.x)
			# By its middle or by its tail, whichever is nearer.
			var off_ := minf(absf(to.dot(way_)), absf((a.rear - c.pos).dot(way_)))
			if c.dodge != 0.0 and street and ahead > a.length * 0.5:
				off_ = minf(off_, absf(to.dot(way_) - c.dodge + _mid(c)))     # where it is going to be
			if a.dodge != 0.0 and street and a.link.is_empty():
				off_ = minf(off_, absf(to.dot(way_) + a.dodge - _mid(a)))      # and the other one
			if off_ >= 2.05 and off_ < 4.0 and street and maxf(a.length, c.length) > 7.0:
				# A long one still stands aslant, and the lane bends: by the lane itself, at the end of it.
				var q: Array = along(l.pts, l.cum, c.s + ahead - (a.length + c.length) * 0.5)
				off_ = minf(off_, absf((a.pos - a.dir * a.length * 0.5 - q[0]).dot(Vector3(-q[1].z, 0, q[1].x))))
			if off_ < (2.05 if a.length < 7.0 and c.length < 7.0 else 2.3):
				gap = near_
				lead_v = a.v
	# The end of a long one that has turned in close before the line.
	if first and not _tails.is_empty() and l.length - c.s < 14.0:
		for a in _tails:
			if a.behind.node != l.to or a.lane == c.lane:
				continue
			for back: float in [0.5, 0.25]:
				var to := a.pos - a.dir * a.length * back - c.pos
				var ahead := to.dot(c.course) - c.length * 0.5
				if ahead > -1.0 and absf(to.dot(Vector3(-c.course.z, 0, c.course.x))) < 2.3 and maxf(0.3, ahead - 1.3) < gap:
					gap = maxf(0.3, ahead - 1.3)
					lead_v = 0.0
	# People on bicycles: room behind them, and room beside them when there is a chance to go by.
	var by := riders.room(c, l)
	if by.x < gap:
		gap = by.x
		lead_v = by.y
	# The player, on foot or in the van; and wrecks, which drivers find a way round.
	c.held = false
	var bump := 99.0                     # to what it would drive into if it rolled on straight
	var stays := PackedVector3Array()    # how far to the side each is, its radius, and how far ahead
	_rows.clear()
	for o: Array in _standing.get(Vector2i(floori(c.pos.x / CELL), floori(c.pos.z / CELL)), NOTHING):
		var to: Vector3 = o[0] - c.pos
		var obstacle_r: float = o[1]
		if o.size() > 3 and o[3] == c:
			continue
		if absf(to.y) < 3.0 and to.length_squared() < 1600.0:
			var ahead := to.dot(c.course)
			var across := to.dot(Vector3(-c.course.z, 0, c.course.x))
			var off := absf(across - aim)
			var still: bool = o.size() > 2 and o[2]
			if still and not laid.is_empty() and _leads_past(c, l, o):
				if absf(ahead) < c.length * 0.5 + 8.0:
					_rows.append(Vector3(across, obstacle_r, ahead))
				continue
			if still and rule and c.s <= rule.a and ahead > rule.a - c.s:
				continue    # cones past where it swings out
			# From within a junction nobody goes round what stands in the street beyond, but in that street, when it is free.
			var beyond: bool = not street and still and ahead - obstacle_r > c.link.length - c.s + c.length * 0.5
			if beyond and after and after.flagged:
				continue
			if still and rule and ahead > 0.0 and ahead < 12.0 and absf(c.lat - rule.lat) > 0.5 and absf(across) < 1.1 + obstacle_r and rule.swings(c):
				top = minf(top, 2.2)         # it has to be over first
			if still and not (beyond and c.stopped < 4.0) and ahead > (-c.length if street else -c.length * 0.5 - obstacle_r - 1.0) and ahead < (22.0 if street else 15.0) and off < 12.0:
				stays.append(Vector3(across, obstacle_r, ahead))
			if still and rule and ahead > 0.0 and off < 1.1 + obstacle_r and obstacle_r < 0.5 and rule.swings(c):
				# Along a street that bends, a cone ahead of it is not a cone in its way.
				var by_: Array = along(l.pts, l.cum, FlagZone.along(l, o[0]))
				if absf((o[0] - by_[0]).dot(Vector3(-by_[1].z, 0, by_[1].x)) - rule.lat) > 0.95 + obstacle_r:
					continue
			if still and not street and ahead > 0.0 and absf(across) < 0.95 + obstacle_r:
				bump = minf(bump, ahead - obstacle_r - c.length * 0.5)
			if ahead > 0.0 and off < 1.1 + obstacle_r:
				# In a junction it stops well short of a truck, a player's too, or it could not steer round it any more.
				var short := (3.0 if street else 4.5) if still else (GAP if street or obstacle_r < 1.0 else 4.5)
				var g := maxf(0.4, ahead - obstacle_r - c.length * 0.5) + GAP - short
				if g < gap:
					c.held = still
					gap = g
					lead_v = 0.0
	if c.beacon and (c.ends < 0 or c.ends == c.lane and street) and c.pos.distance_to(c.goal) < 45.0:
		var g := (c.goal - c.pos).dot(c.dir) - 9.0
		if g > -25.0 and g < gap:
			gap = maxf(g, 0.4)
			lead_v = 0.0
	if rule and rule.stands(c):
		c.dodge = 0.0
	elif rule and rule.swings(c):
		c.dodge = rule.lat
		top = minf(top, FlagZone.CRAWL)
		if rule.turns and rule.lat < -1.0 and rule.till(c) - c.s < 12.0:
			top = minf(top, 4.0)         # it has to come back in soon
	elif rule and rule.beside(c.s) and not c.beacon:
		c.dodge = 1.7 if c.lat > 0.6 and _passed_by(c) < 30.0 else 0.0
	elif c.beacon:
		# Over to the left while there is somebody on the right who has made room.
		c.dodge = 0.0
		if street:
			for a in l.cars:
				if a != c and a.lat > 0.6 and a.s > c.s - c.length - 3.0 and a.s - a.length < c.s + 25.0:
					c.dodge = -0.7
					break
		if c.dodge == 0.0 and c.ends >= 0 and not stays.is_empty():
			# And round what stands in its way, as anybody else: a player's truck by the cabinet.
			_make_way(c, stays)
			if c.dodge != 0.0:
				top = minf(top, 3.6)
	elif after and after.a < 0.0 and after.flagged and not _easy.has(c.link.id) and c.link.length - c.s < maxf(9.0, c.length + 4.0) and after.own and not after.other.own and after.other.let.is_empty():
		c.dodge = after.lat
		top = minf(top, 3.6)
	elif c.link.has("hold"):
		c.dodge = 0.0       # no way round anything between the pumps
	else:
		if stays.is_empty() and beacons.is_empty():
			c.dodge = 0.0
		else:
			_make_way(c, stays)
		if c.dodge != 0.0:
			top = minf(top, 5.0 if c.dodge >= 1.7 and _passed_by(c) < 60.0 else 3.6)
		elif by.z != 0.0:
			c.dodge = by.z
			# From a stop close behind them it creeps out first.
			top = minf(top, 1.2 if c.v < 3.0 and absf(c.lat - by.z) > 0.5 else 11.0)
		elif c.length > 9.0 and not street and c.link.mv == "L" and c.s < c.link.length * 0.6 and not _slim.has(c.link.id):
			c.dodge = 1.8 if lane(c.link.from).right < 0 else 0.6        # wide, so that its tail does not cut the corner over whoever waits there
		elif not c.calls.is_empty() and street and rule == null and c.calls[0][0] == c.lane and float(c.calls[0][1]) - c.s < 22.0:
			c.dodge = 0.7       # in to the kerb
	if c.parks > 0.0 and street:
		c.dodge = c.parks
	if c.dodge >= 1.7 and _passed_by(c) < 30.0:
		# Over to the side, tail and all, and all but standing until it is by. A tail only comes over while the car rolls.
		var across := Vector3(-c.course.z, 0, c.course.x)
		var over := c.lat > c.dodge - 0.2 and (c.steer - c.rear).dot(across) < 0.2
		top = minf(top, 1.5 if over else 5.0)
	if c.lat < -1.0 and c.dodge == 0.0 and not c.beacon and (not street or c.s < 15.0 or rule and rule.beside(c.s)):
		top = minf(top, 3.0)
	var full := c.v / maxf(top, 0.1)
	var free := 1.0 - full * full * full * full
	var want := GAP + maxf(0.0, c.v * 1.35 + c.v * (c.v - lead_v) / (2.0 * sqrt(c.a_max * 2.2 * c.grip)))
	var hold := want / maxf(gap, 0.3) if gap < 200.0 else 0.0
	if line < 200.0:
		# Whoever is ahead may be too close to the crosswalk to stop, and goes on: that is no reason to go by as well.
		hold = maxf(hold, (GAP + c.v * 1.35 + c.v * c.v / (2.0 * sqrt(c.a_max * 2.2 * c.grip))) / maxf(line, 0.3))
	hold *= hold
	c.acc = minf(clampf(c.a_max * (free - hold), -7.5 * maxf(c.grip, 0.3), c.a_max * maxf(c.grip, 0.4)), ease_)
	# Room was left to swing out. It takes a slow roll forward to do it.
	if c.held and not street and c.stopped > 3.0 and bump < 3.0 and c.back <= 0.0:
		_back_up(c, ROOM - bump)
	if c.held and bump > 0.3 and by.x > gap + 1.0 and c.v < 1.2 and (absf(c.lat - c.dodge) > 0.1 or absf((_nose(c) - c.pos).dot(Vector3(-c.course.z, 0, c.course.x))) > 0.3) and (c.dodge != 0.0 or street and _in_the_way(c, stays, _mid(c)).is_empty()):
		c.acc = maxf(c.acc, 0.8)


## How far a car has to where it stops for those who cross in the middle of a block, or a great many. In a queue nobody stops on the crosswalk.
func _for_walkers(c: Car, l: Lane, street: bool) -> float:
	var out := 999.0
	if not street:
		var on := lane(c.link.to)
		return out if on.walks.is_empty() else _for_walkers_in(c, on, c.s - c.link.length)
	if not l.walks.is_empty():
		out = _for_walkers_in(c, l, c.s)
	if l.length - c.s < 80.0 and c.want >= 0 and c.want < l.next.size():
		var w: Dictionary = l.next[c.want]
		var on := lane(w.to)
		if not on.walks.is_empty():
			out = minf(out, _for_walkers_in(c, on, c.s - l.length - w.length))
	return out


func _for_walkers_in(c: Car, l: Lane, s: float) -> float:
	var out := 999.0
	for q: Array in l.walks:
		var g: float = q[0] - s
		if s > q[1] or g > 160.0:
			continue
		var w: Crossings.Walk = q[3]
		var held := w.site != null and not c.beacon and HybridDrivers.holds(c, w.site, g, _hard(c), c.v * c.v / (6.0 * maxf(c.grip, 0.3)) + c.v * 0.2)
		if held:
			out = minf(out, maxf(0.0, g))
		if g < -0.6:
			g = q[1] - s - 0.8           # past the line, but there is still the crosswalk
		var must := w.wants(c.uid, q[4])
		if must == 1:
			if c.beacon:
				must = 0                 # people at the curb let a siren by
			elif c.stopped > Crossings.STAYS and g < 30.0 and w.over.is_empty():     # not at a red light farther back
				c.gone_by = w.id         # nobody sets out: on they go
			if c.gone_by == w.id and w.over.is_empty():
				must = 0
		if must > 0 and c.v > 4.0 and not w.over.is_empty() and (q[2] - s + c.length) / c.v + 0.8 < w.soonest(q[4]):
			must = 0                     # through long before they are there
		# As hard as one brakes for somebody who stands there. For somebody in the road they do what they can.
		if must == 1 and c.v * c.v > 2.0 * maxf(g, 0.05) * 2.6 * c.grip:
			must = 0
		if must > 0:
			out = minf(out, maxf(0.0, g))
		elif q[0] - s > -0.3:
			# No room beyond it for them once whoever is ahead has stopped: then before it. From the line on one goes on.
			var i := l.cars.find(c) - 1 if c.link.is_empty() and c.lane == l.id else l.cars.size() - 1
			while i >= 0 and l.cars[i].s <= q[0]:
				i -= 1
			if i >= 0 and l.cars[i].v < 8.0 and l.cars[i].s - l.cars[i].length + l.cars[i].v * l.cars[i].v / 5.0 < q[2] + c.length + GAP + 0.8:
				out = minf(out, maxf(0.0, g))
			# So does one that changes lanes there and still stands half in this one.
			for id: int in [l.left, l.right]:
				if id < 0 or q[0] - s > 60.0:
					continue
				for a in lane(id).cars:
					if a.v < 3.0 and (a.lat < -0.8 if id == l.right else a.lat > 0.8) and (a.pos - c.pos).dot(c.dir) > 0.0:
						var tail: float = s + (a.pos - c.pos).dot(c.dir) - (a.length + c.length) * 0.5
						if tail + a.length > q[0] and tail < q[2] + c.length + GAP + 0.8:
							out = minf(out, maxf(0.0, g))
	return out


const OUT := 0.6                     # how far back to its side a car comes for each meter, out of a junction
const ABREAST := 3.4                 # so near to the side of another from its own lane it cannot steer across in front of that one
const ROOM := 7.5                    # what a car needs in front of it to steer round something: its middle comes over long after its nose

## Stopped with its nose right against something in a junction, a car cannot get round it, and whoever drives that may not get
## by the car. It backs up a little, and so do those close behind it.
func _back_up(c: Car, far: float) -> void:
	var row: Array[Car] = [c]
	var need: Array[float] = [far]
	while row.size() < 12:       # with the usual room between them seven are enough
		var last: Car = row[-1]
		var tail := last.pos - last.dir * last.length * 0.5
		var next: Car = null
		var room := 99.0
		for a: Car in cars:
			if a in row or a.trouble > 0.0 or a.pos.distance_squared_to(tail) > 200.0 or a.dir.dot(last.dir) < (0.3 if a.lane == last.lane else 0.8):
				continue
			var to := a.pos + a.dir * a.length * 0.5 - tail
			# Whoever came by the same lane and has begun to steer round it too comes along, or the two would end up side by side.
			var same := a.lane == last.lane
			if absf(to.dot(Vector3(-last.dir.z, 0, last.dir.x))) < (ABREAST if same else 1.9) and to.dot(last.dir) < (last.length * 0.5 if same else 0.5) and -to.dot(last.dir) < room:
				next = a
				room = -to.dot(last.dir)
		if next == null or room - 1.0 > need[-1]:
			break
		if next.v > 0.3:
			return
		row.append(next)
		need.append(need[-1] - maxf(0.0, room - 1.0))
	# The last one first: when that one cannot, nobody does.
	for i in range(row.size() - 1, -1, -1):
		if not _free_behind(row[i], row, need[i]):
			return
	for i in row.size():
		row[i].back = need[i]


## Whether a car can go back so far, for all but those that back up with it.
func _free_behind(c: Car, row: Array[Car], far: float) -> bool:
	var at := c.pos - c.dir * (c.length * 0.5 + 0.9)
	for a: Car in cars:
		if a not in row and a.pos.distance_squared_to(at) < 100.0:
			if a.dir.dot(c.dir) > (0.3 if a.lane == c.lane else 0.8):
				# In the line behind it, or beside that: nowhere along the way it backs up.
				if (at - a.pos - a.dir * a.length * 0.5).dot(c.dir) > far:
					continue
				var p := Geometry3D.get_closest_points_between_segments(at, at - c.dir * far, a.pos - a.dir * a.length * 0.5, a.pos + a.dir * a.length * 0.5)
				# One from the same lane would be in the way when this one steers across again.
				if p[0].distance_squared_to(p[1]) < (ABREAST * ABREAST if a.lane == c.lane else 4.4):
					return false
				continue
			var on := Geometry3D.get_closest_point_to_segment(at, a.pos - a.dir * a.length * 0.4, a.pos + a.dir * a.length * 0.4)
			if on.distance_squared_to(at) < 3.6:
				return false
	for o: Array in obstacles:
		if not (o.size() > 3 and o[3] == c) and (o[0] as Vector3).distance_to(at) < 1.1 + float(o[1]):
			return false
	return not riders.at(at, 2.2)


## A step backwards, straight, as it stands. False when it is done or somebody has come up behind it.
func _reverse(c: Car) -> bool:
	var row: Array[Car] = []
	for a: Car in cars:
		if a.back > 0.0:
			row.append(a)
	if c.link.is_empty() and c.s < c.length or not _free_behind(c, row, c.back):
		return false
	var far := minf(STEP * 0.9, c.back)
	var nose := _nose(c) - c.dir * far
	c.back -= far
	c.s -= far
	for p: StringName in [&"pos", &"steer", &"rear"]:
		c.set(p, c.get(p) - c.dir * far)
	if c.s < 0.0:
		# Back over the line, into the lane it came by.
		var l := lane(c.lane)
		c.link.cars.erase(c)
		_on_node[c.link.node].erase(c)
		c.link = {}
		c.goes = false
		c.s += l.length
		l.cars.push_front(c)
	_hold(c, nose)
	c.v = 0.0
	c.stopped = 0.0
	c.placed = c.s
	return true


## Whether the whole of a car stands far enough to the right to be passed: its tail comes over after its nose.
func _clear_of(c: Car, a: Car) -> bool:
	if a.lat < 0.6:
		return false
	var side := Vector3(-c.course.z, 0, c.course.x)
	var need := (1.15 if a.length > 7.0 else 0.95) + (1.15 if c.length > 7.0 else 0.95) + 0.15
	return minf((a.steer - c.pos).dot(side), (a.rear - c.pos).dot(side)) > need


## How far behind somebody with a siren is, in the same lane. Less than nothing while it goes by, until all of it has.
func _passed_by(c: Car) -> float:
	var out := 999.0
	if beacons.is_empty() or not c.link.is_empty():
		return out
	for b in beacons:
		# One that has stood for so long does not get by. Then they go on, or nobody would: a truck may stand at the curb ahead.
		if b.ends >= 0 and b.stopped > 10.0:
			continue
		if b.trouble == 0.0 and b != c and b.lane == c.lane and b.link.is_empty() and b.s - b.length < c.s + 2.0:
			out = minf(out, c.s - b.s)
	return out


static func aside(cls: String) -> float:
	return ASIDE.get(cls, 1.7)


## How far over somebody goes for a siren: so far that the vehicle with it gets by where it drives in the lane, if there
## is that much room before the curb.
func _aside(c: Car) -> float:
	var need := 1.7
	for b in beacons:
		if b != c and b.lane == c.lane and b.link.is_empty():
			need = maxf(need, b.lat + (1.15 if b.length > 7.0 else 0.95) + (1.15 if c.length > 7.0 else 0.95) + 0.3)
	# Near a junction the parking stops and the curb comes in.
	var room := aside(net.edges[net.lanes[c.lane].e].cls) if c.s < float(net.lanes[c.lane].split) - 10.0 and c.s > 15.0 else 1.7
	return minf(need, room)


## Moves over within the road: round a wreck, or out of the way of a siren.
func _make_way(c: Car, stays: PackedVector3Array) -> void:
	if _passed_by(c) < 60.0:
		c.dodge = _aside(c)
		return
	if stays.is_empty():
		c.dodge = 0.0
		return
	var mid := _mid(c)
	if not c.link.is_empty():
		# Past it, it comes back to its way before it is out of the junction.
		var left := PackedVector3Array()
		for q in stays:
			if q.z + q.y > -c.length * 0.5 - 0.3:
				left.append(q)
		stays = left
		if stays.is_empty():
			c.dodge = 0.0
			return
	else:
		stays = _in_the_way(c, stays, mid)
		if stays.is_empty():
			c.dodge = 0.0        # past it, and back before whatever stands on the other side
			return
	if c.dodge == 0.0 and c.v > 5.0:
		return
	# A bus or a truck is wider, and stands aslant while it moves over.
	var wide := 1.55 if c.length > 7.0 and c.link.is_empty() else 1.25
	if c.dodge < -0.3 and c.link.is_empty() and _fits(stays, c.dodge - mid, wide) and _fits(_rows, c.dodge - mid, 1.1) and _longer(c):
		return
	if c.dodge != 0.0 and c.stopped < 3.0 and (not c.link.is_empty() or _fits(stays, c.dodge - mid, wide)) and _fits(_rows, c.dodge - mid, 1.1):
		return
	# The nearest clear path, if it stays on the road and nobody is coming.
	# Not over the kerb; in the middle of a junction there is more room.
	var most := 9.0 if not c.link.is_empty() else (4.3 if lane(c.lane).right >= 0 else 1.1)
	var least := -9.0 if not c.link.is_empty() else -4.6
	var go := 99.0
	for k in 91:
		var x := (k + 1) / 2 * (0.4 if k % 2 == 0 else -0.4)
		if k > 0 and (mid + x < least or mid + x > most):
			continue
		if _fits(stays, x, wide) and (absf(mid + x) < 0.2 or _fits(_rows, x, 1.1)):
			go = x
			break
	if go > 90.0:
		c.dodge = 0.0
		return
	if go == 0.0 and c.lat == c.dodge:
		return
	# A lane on that side is the better way, when there is room in it.
	var l := lane(c.lane)
	var beside := l.right if go > 0.0 else l.left
	if c.link.is_empty() and beside >= 0 and not net.lanes[beside].turn and _change(c, l, beside):
		c.dodge = 0.0
		return
	var side := Vector3(-c.course.z, 0, c.course.x)
	if riders.beside(c, side, go):
		return
	for a in cars:
		var to := a.pos - c.pos
		var ahead := to.dot(c.course)
		if a != c and a.dir.dot(c.dir) > 0.5 and ahead > -7.0 - a.v * 1.5 and ahead < 5.0 and absf(to.dot(side) - go) < 1.9 and absf(to.dot(side)) > 1.5:
			return
		if a != c and not c.link.is_empty() and ahead > 0.0 and ahead < 30.0 and a.v > 0.5 and a.dir.dot(c.dir) < -0.5 and absf(to.dot(side) - go) < 2.3:
			return
	if c.link.is_empty() and mid + go < 0.0 and not take(c, l, mid + go, _reach(c, l)):
		return
	if not c.link.is_empty() and mid + go < -1.0 and not _way_out(c, stays, mid + go):
		return
	c.dodge = mid + go


## Who is over already asks for more when what stands there has grown, as when a truck pulls up beyond a wreck. Until it is
## theirs they go no farther than what they have, and whoever waits right there backs up for them. True while they wait for it.
func _longer(c: Car) -> bool:
	for p in passes:
		if p.out or c not in p.cars:
			continue
		var l := lane(c.lane)
		# Once they stand nose to nose, only as much as it takes to get back over.
		var far := _reach(c, l) - (9.0 if c.v < 0.3 and p.b - c.s < 4.0 else 0.0)
		var more := c.s + far + c.length * 1.5 + 15.0 - p.b
		if more < 2.0 or take(c, l, c.dodge, far) and p.b > c.s + far:
			return false
		for q: Array in p.over:
			for e: Car in lane(q[0]).cars:
				var line := maxf(float(q[1]) - more, 1.0)
				if e.trouble == 0.0 and e.back <= 0.0 and e.stopped > 2.0 and e.s > line + 0.5 and e.s < float(q[1]) + 2.5:
					_back_up(e, e.s - line)
		return true
	return false


## Whether a car that goes round something in a junction by the left gets back to its own side in time. Where that is only in
## the street beyond, those who come there wait short of it, and whoever stands there already is asked to back up.
func _way_out(c: Car, stays: PackedVector3Array, x: float) -> bool:
	var end := 0.0
	for q in stays:
		if absf(q.x) < q.y + 1.25 - x:
			end = maxf(end, q.z + q.y)
	# Where its nose is, in that street, once its tail is by and it has come back over.
	var far: float = c.s - c.link.length + end + c.length * 0.5 + (-x - 1.0) / OUT
	if far <= 0.0:
		return true
	var l := lane(c.link.to)
	var mine: Pass = null
	for p in passes:
		if p.out and p.lane == l.id:
			mine = p
	if mine and c not in mine.cars and (mine.rest > 0.0 or mine.had > Pass.TURN and mine.others):
		return false
	var over := []
	for k in 2:
		for id: int in _of_edge.get(l.edge * 2 + k, []):
			var o := lane(id)
			if float(net.lanes[id].dir) == float(net.lanes[l.id].dir) or o.pts[-1].distance_to(l.pts[0]) > 25.0:
				continue
			var line := maxf(o.length - far - 1.0, 1.0)
			for e: Car in o.cars:
				if e.trouble > 0.0:
					continue
				if e.s > line + 0.5 and e.stopped > 3.0:
					if e.back <= 0.0:
						_back_up(e, e.s - line)
					return false
				if e.s + (_stops_in(e, false) if e.v > 0.5 else 0.0) > line + 0.5:
					return false
			if _player_on(o, line, o.length, true):
				return false
			over.append([id, line, o.length])
	if over.is_empty():
		return true
	if mine == null:
		mine = Pass.new()
		mine.out = true
		mine.lane = l.id
		passes.append(mine)
	mine.b = maxf(mine.b, far)
	mine.over = over
	mine.seen = 0.0
	if c not in mine.cars:
		mine.cars.append(c)
	return true


func _fits(stays: PackedVector3Array, x: float, wide := 1.25) -> bool:
	for q in stays:
		if absf(q.x - x) < q.y + wide:
			return false
	return true


## What a driver has to go round at one go: whatever stands in the lane itself, from the nearest on for as long as there is
## no room to come back between, and what stands beside that. Nothing once the tail is by.
func _in_the_way(c: Car, stays: PackedVector3Array, mid: float) -> PackedVector3Array:
	var here := []
	for q in stays:
		if absf(q.x + mid) < q.y + 1.1 and q.z > -c.length * 0.5 - q.y - 0.5:
			here.append(q)
	if here.is_empty():
		return PackedVector3Array()
	here.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.z - p.y < q.z - q.y)
	var a: float = here[0].z - here[0].y
	var b := a
	for q: Vector3 in here:
		if q.z - q.y > b + 16.0 and b > a:
			break
		b = maxf(b, q.z + q.y)
	var out := PackedVector3Array()
	for q in stays:
		if q.z + q.y > maxf(a - 5.0, -c.length * 0.5 - 0.5) and q.z - q.y < b + 5.0:
			out.append(q)
	return out


# ---------------------------------------------------------------- over the middle, one way at a time

## How far ahead what stands in the lane goes on: a wreck, the truck that has come for it, and the cones round both.
func _reach(c: Car, l: Lane) -> float:
	var at := []
	for o: Array in obstacles:
		if o.size() < 3 or not o[2] or (o[0] as Vector3).distance_squared_to(c.pos) > 22500.0:
			continue
		var s := FlagZone.along(l, o[0])
		var p: Vector3 = along(l.pts, l.cum, s)[0]
		if s > c.s - c.length and Vector2(p.x - o[0].x, p.z - o[0].z).length() < 1.3 + float(o[1]):
			at.append([s - float(o[1]), s + float(o[1])])
	at.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var far := c.s + 4.0
	for q: Array in at:
		if q[0] < far + 16.0:
			far = maxf(far, q[1])
	return far - c.s


## A driver means to be `x` to the right of the lane, less than nothing being to the left, until `far` meters on. True when
## that keeps to its own side, or when the other side is free and is now held for it.
func take(c: Car, l: Lane, x: float, far: float, stands := true) -> bool:
	var here: Array = along(l.pts, l.cum, c.s)
	var a := c.s - c.length - 2.0
	var b := c.s + far + c.length * 1.5 + 15.0       # its tail has to be by before it comes back, and that takes a while
	var rule: FlagZone.Rule = rules.get(l.id)
	if rule and rule.flagged and a < rule.out and b > rule.hold:
		# The paddles say whose the street is there. Whoever is in it has all of it, but goes round nobody who rides along.
		if c.s > rule.hold + 0.5:
			return stands
		b = maxf(rule.hold, c.s + 1.0)
	var from: Vector3 = along(l.pts, l.cum, maxf(a, 0.0))[0]
	var to: Vector3 = along(l.pts, l.cum, minf(b, l.length))[0]
	var over := []
	var there := [here]
	# As far as it may go before it has to be back: where a turn lane of theirs begins, the lane beside it swings in close.
	var last := minf(b, l.length)
	var parts := maxi(2, ceili((last - c.s) / 5.0))
	for k in parts:
		there.append(along(l.pts, l.cum, lerpf(c.s, last, float(k + 1) / parts)))
	for k in 2:
		for id: int in _of_edge.get(l.edge * 2 + k, []):
			var o := lane(id)
			if float(net.lanes[id].dir) == float(net.lanes[l.id].dir):
				continue
			# All along: beside a turn lane the next one is farther off than where that turn lane has not opened yet.
			for q: Array in there:
				var p: Vector3 = along(o.pts, o.cum, FlagZone.along(o, q[0]))[0]
				if x - 1.15 < (p - q[0]).dot(Vector3(-q[1].z, 0, q[1].x)) + 1.3:
					over.append([id, FlagZone.along(o, to), FlagZone.along(o, from)])
					break
	if over.is_empty():
		return true
	var mine: Pass = null
	var theirs: Pass = null
	for p in passes:
		if p.lane == l.id and not p.out and p.a < b and p.b > a:
			mine = p
		elif (not p.cars.is_empty() or p.asked > Pass.ASK) and p.over.any(func(q: Array) -> bool: return q[0] == l.id and q[1] < b and q[2] > a):
			theirs = p
	if mine == null:
		mine = Pass.new()
		mine.lane = l.id
		mine.a = a
		mine.b = b
		mine.over = over
		passes.append(mine)
	mine.seen = 0.0
	# A lane that nobody asked for yet, as where whoever went first kept closer.
	var more := over.filter(func(q: Array) -> bool: return not mine.over.any(func(r: Array) -> bool: return r[0] == q[0]))
	if c in mine.cars and b < mine.b + 2.0 and more.is_empty():
		return true
	if mine.rest > 0.0:
		return false
	if c not in mine.cars and theirs and (not theirs.cars.is_empty() or theirs.asked > mine.asked):
		theirs.others = true
		return false             # those who come have it, or have waited longer
	var i := l.cars.find(c)
	# One who is out there already asks for more when it takes longer than it looked, and has until near the end without.
	var no: bool = c in mine.cars and c.s + c.length + 6.0 < mine.b and more.is_empty()
	if c in mine.cars:
		pass
	elif i > 0 and l.cars[i - 1] not in mine.cars and l.cars[i - 1].s < c.s + far and (stands or l.cars[i - 1].v < 2.0):
		return false             # not before the one in front
	if c not in mine.cars:
		# Nor with nowhere to come back in, as past somebody who waits in a line themselves.
		var room := INF
		for e: Car in l.cars:
			if e in mine.cars:
				room -= e.length + GAP
			elif e.s > c.s + far and e.v < 1.5:
				room = minf(room, e.s - e.length - c.s - far)
		if room < c.length + GAP + 1.0:
			return false
		# Nor to stand, in the line before a light, just where those who come have waited long enough to swing out.
		for p in passes:
			if p.cars.is_empty() and p.asked > Pass.TURN:
				for q: Array in p.over:
					if q[0] == l.id and q[2] > c.s + far and c.s + far + room - c.length - GAP < float(q[2]):
						return false
	if mine.cars.is_empty():
		mine.a = a
		mine.b = b
		mine.over = over
	elif c not in mine.cars and mine.had > Pass.TURN and mine.others and (i + 1 >= l.cars.size() or l.cars[i + 1] not in mine.cars):
		return false
	for q: Array in over:
		var o := lane(q[0])
		# When it takes the street from the corner on, nobody can wait before it but at their own line across: whoever is in the
		# junction, or too near to stop, comes first, and so does one who stands where that street begins.
		var corner: bool = float(q[1]) < CORNER
		if corner and c not in mine.cars:
			for e: Car in _on_node.get(_begins(o), []):
				if e.link.to == o.id:
					return false
			for id: int in _into[_begins(o)]:
				var f := lane(id)
				if not f.cars.is_empty() and f.cars[0].v > 1.0 and f.cars[0].want >= 0 and f.cars[0].want < f.next.size() and f.next[f.cars[0].want].to == o.id and f.length - f.cars[0].s < _stops_in(f.cars[0], false):
					return false
		for e: Car in o.cars:
			if not corner and e.v < 0.5 and e.s < float(q[1]) + 1.5:
				continue         # it waits already
			# At a corner that is from where the street begins: a crosswalk there puts the line across some meters farther out.
			if e.s - e.length < float(q[2]) and e.s > (0.0 if corner else float(q[1])) - 0.3 - _stops_in(e, mine.asked < Pass.ASK):
				return no
		for e: Car in _on_node.get(_begins(o), []):
			if e.link.to == o.id and e.link.length - e.s + float(q[1]) < _stops_in(e, mine.asked < Pass.ASK):
				return no
		if _player_on(o, float(q[1]), float(q[2])):
			return no
	mine.a = minf(mine.a, a)
	mine.b = maxf(mine.b, b)
	for q: Array in over:
		for r: Array in mine.over:
			if r[0] == q[0]:
				r[1] = minf(r[1], q[1])
				r[2] = maxf(r[2], q[2])
	if not mine.cars.is_empty():
		mine.over.append_array(more)
	if c not in mine.cars:
		mine.cars.append(c)
	return true


## Whether a player drives in this part of a lane, or comes up to it too fast to stop with ease.
func _player_on(o: Lane, a: float, b: float, moves := false) -> bool:
	for i in range(0, driven.size(), 3):
		var at := driven[i]
		var v := driven[i + 1].length()
		var half := driven[i + 2].length()
		if moves and v < 0.5:
			continue
		var here: Array = along(o.pts, o.cum, FlagZone.along(o, at))
		var to: Vector3 = at - here[0]
		if driven[i + 2].dot(here[1]) < half * 0.7 or absf(to.y) > 4.0 or absf(to.dot(Vector3(-here[1].z, 0, here[1].x))) > 2.5:
			continue
		var s := FlagZone.along(o, at) + to.dot(here[1])
		if s - half < b and s + half + v * v / 5.0 + v * 3.0 + 3.0 > a:
			return true
	return false


## The junction a lane comes out of.
func _begins(o: Lane) -> int:
	var d: Dictionary = net.lanes[o.id]
	return int(net.edges[o.edge].a if float(d.dir) <= 0.0 else net.edges[o.edge].b)


func _stops_in(e: Car, polite: bool) -> float:
	return e.v * e.v / (5.0 * maxf(e.grip, 0.3)) + e.v * (3.0 if polite else 0.4) + (3.0 if e.v > 0.5 else 0.0)


## How far a driver has to where somebody is coming round something on this side, or a great many.
func _let_by(c: Car) -> float:
	var out := 999.0
	var id: int = c.lane if c.link.is_empty() else int(c.link.to)
	if c.dodge < -0.3 or c.lat < -0.3:
		for p in passes:
			if c in p.cars:
				# It has the street, and must get back to its own side first, but has no more of it than it was given.
				var paddles: FlagZone.Rule = rules.get(p.lane)
				if p.out or c.dodge > -0.3 or not c.link.is_empty() or paddles and paddles.flagged:
					return out
				return maxf(p.b - 2.0 - c.s, 0.0)
	var rule: FlagZone.Rule = rules.get(id)
	for p in passes:
		if p.cars.is_empty() and p.asked < Pass.ASK:
			continue
		# Only when the paddles tell both ways, and have let in everybody who is over there.
		var theirs: FlagZone.Rule = rules.get(p.lane)
		var told: bool = theirs != null and p.cars.all(func(a: Car) -> bool: return theirs.let.has(a.uid))
		for q: Array in p.over:
			if q[0] != id or told and rule and rule.flagged and q[1] > rule.hold and q[1] < rule.out - 2.0:
				continue         # or it is the paddles that say so there, as for one from before they came
			var g: float = float(q[1]) - c.s if c.link.is_empty() else c.link.length - c.s + float(q[1])
			if g > (-2.5 if c.v < 2.0 else -0.5) and (not p.cars.is_empty() or g > c.v * c.v / 5.0 and (p.had < Pass.TURN or not p.others)):
				out = minf(out, g)
				p.others = p.others or c.v < 0.5 and g < 5.0
	return out


## Who is back on their own side, and which stretches nobody wants any more.
func _passes() -> void:
	for i in range(passes.size() - 1, -1, -1):
		var p := passes[i]
		p.seen += STEP
		p.asked += STEP
		# Only once it is theirs to take: whoever waits while the others are out there has not had a chance yet.
		p.free = p.free + STEP if p.cars.is_empty() and p.asked > Pass.ASK and _open_to(p) else 0.0
		p.cars = p.cars.filter(func(c: Car) -> bool: return (c.lane == p.lane if c.link.is_empty() else p.out and c.link.to == p.lane) and (c.lat < -0.3 or c.dodge < -0.3))
		if p.cars.is_empty():
			if p.rest > 0.0:
				p.rest -= STEP
				p.asked = 0.0
			elif p.had > 0.0:
				# It goes to those who waited, before anybody asks again.
				p.rest = 6.0 if p.others else 0.1
				p.had = 0.0
				p.others = false
			elif p.free > Pass.GIVE_UP:
				# They were let go and could not, for want of room to swing out or to come back: the street is not kept for them.
				p.asked = 0.0
				p.free = 0.0
				p.rest = 6.0
			if p.seen > 1.0 and p.rest <= 0.0:
				passes.remove_at(i)
		else:
			p.had += STEP


## Whether nobody drives or stands where they want to go round.
func _open_to(p: Pass) -> bool:
	for o in passes:
		if not o.cars.is_empty() and o.over.any(func(q: Array) -> bool: return q[0] == p.lane):
			return false
	for q: Array in p.over:
		for e: Car in lane(q[0]).cars:
			if e.s > float(q[1]) + 1.5 and e.s - e.length < float(q[2]):
				return false
	return true


var _tail_v := 0.0
const CORNER := 6.0                  # so near the corner a stretch leaves no room for anybody to wait before it

## Room from the start of a way across to whatever is last on it, or just beyond.
func _tail(w: Dictionary) -> float:
	_tail_v = 99.0
	if not w.cars.is_empty() and w.cars[-1].trouble == 0.0:
		var a: Car = w.cars[-1]
		_tail_v = a.v
		return a.s - a.length
	var q := lane(w.to)
	if not q.cars.is_empty():
		var a: Car = q.cars[-1]
		_tail_v = a.v
		return w.length + a.s - a.length
	return 999.0


var _off := false                # the one that is asked about just now has set off already

func _must_stop(c: Car, l: Lane, left: float) -> bool:
	_off = c.goes and c.v > 0.0 and left < 1.5
	c.goes = false
	if c.want < 0:
		return true
	var stay := _told(c, l, left)
	if stay:
		return true
	var brake := c.v * c.v / (6.0 * maxf(c.grip, 0.3)) + c.v * 0.2
	if left > maxf(25.0, brake):
		return false
	if not beacons.is_empty() and left > brake and _for_siren(l):
		return true
	var w: Dictionary = l.next[c.want]
	# One who can still stop lets whoever has started go first.
	var trusts: bool = officers.has(l.to) and officers[l.to].crossed(officers[l.to].index(l))
	if not stay and not trusts and left < 25.0 and (c.v < 3.0 or left > brake) and _started(c, l, w):
		stay = true
	# Where a lane that is shared begins right behind the corner, they wait before the corner for their turn.
	if not stay and not rules.is_empty() and rules.has(w.to) and left < 25.0 and (c.v < 3.0 or left > brake):
		var r: FlagZone.Rule = rules[w.to]
		stay = r.hold < c.length + GAP and r.shut()
	c.goes = left < maxf(3.0 if w.mv == "L" or l.stops else 6.0, brake) and not stay
	return stay


## Whether somebody with a siren has been waiting at another line of this junction for a gap: whoever can still stop gives
## them one, green light or not. After a while it is something else that holds them, and traffic goes on.
func _for_siren(l: Lane) -> bool:
	for b in beacons:
		if b.trouble == 0.0 and b.lane != l.id and b.stopped > 1.5 and b.stopped < 25.0 and b.link.is_empty() and lane(b.lane).to == l.to and lane(b.lane).length - b.s < 12.0:
			return true
	return false


## One with a siren waits for no signal, but for whoever is in its way or has started and could not stop any more.
func _heeds(c: Car, l: Lane, left: float) -> bool:
	c.goes = false
	if c.want < 0:
		return true
	var w: Dictionary = l.next[c.want]
	var brake := c.v * c.v / (6.0 * maxf(c.grip, 0.3)) + c.v * 0.2
	if left < 25.0 and (c.v < 3.0 or left > brake) and _started(c, l, w) or left < maxf(12.0, brake + 2.0) and _blocked(c, w, false):
		return true
	c.goes = left < maxf(6.0, brake)
	return false


## What the sign, the signal or whoever stands there tells it, and whoever else is about.
func _told(c: Car, l: Lane, left: float) -> bool:
	var w: Dictionary = l.next[c.want]
	if not c.beacon and (not closed.is_empty() and barred(w.to) or not laid.is_empty() and shut(w)):
		return true
	var brake := c.v * c.v / (2.0 * 3.0 * maxf(c.grip, 0.3)) + c.v * 0.2
	if officers.has(l.to):
		var off: Officer = officers[l.to]
		var said := off.word(l, left)
		if said != "":
			return _directed(c, l, w, left, brake, off, said)
	if l.site != null and not l.ap.is_empty():
		var see := l.site.aspect(l.ap, w.mv == "L" and l.is_left)
		if see in ["G", "FY", "Y"] and w.mv == "L" and left < 3.0 and c.stopped > 2.0:
			c.owed = 2.0
		match see:
			"G":
				# Do not block the box; a left on a plain green waits for a gap.
				if _full(w, c):
					return true
				if w.mv == "L":
					return _yield(c, l, w, left)
				return _crossed(c, w, left)
			"GA":
				return _full(w, c) or (left < 25.0 and _blocked(c, w, true))
			"FY":
				return _full(w, c) or _yield(c, l, w, left)
			"Y":
				# Too late to stop, or already waiting to finish a turn. One who would come to the line after the red brakes harder.
				if c.v > 0.5 and left < _hard(c) + 0.3 or c.v > 3.0 and left < brake and left < c.v * (_yellow_left(l, w) + 0.2):
					# But a left turn that is slowing down for somebody goes on doing that.
					return w.mv == "L" and left > c.v * c.v / 13.0 + c.v * 0.1 and _too_late(c, l, w)
				# One who has set off stands no longer, and is still owed the turn.
				return not (w.mv == "L" and left < 3.0 and (c.stopped > 2.0 or c.owed > 0.0)) or _coming(c, l, w)
			"R":
				# Caught ahead of the cones, with the lane closed behind: waved on when there is a gap.
				if closed.has(l.id) and c.s > closed[l.id] + 20.0 and left < 40.0:
					if c.v < 0.3:
						c.waited += STEP
					return c.waited < 2.0 or _anyone(l, w) or _blocked(c, w, false)
				if c.owed > 0.0:
					c.owed -= STEP
					# Not when the others get green before they are over the line, nor before one who rolls up to that. A bus not from a stop.
					return c.v < 0.5 and c.length > 7.0 or _coming(c, l, w) or _rolls_up(l, w) or left > _hard(c) and not _over_in_time(c, l, w, left)
				# It has only just turned, and nobody stops in that.
				if c.v > 3.0 and left < _hard(c) and _just_red(l, w):
					return false
				# Right on red after a stop, through a gap.
				if w.mv == "R" and left < 2.5 and not l.ap.get("ntor", false) and l.site.ctl.prog.in_use[int(l.ap.phase)]:
					if c.v < 0.3:
						c.waited += STEP
					return c.waited < 1.5 or _yield(c, l, w, left)
				return true
			"FYB":
				if left < 25.0 and _full(w, c):
					return true
				if w.mv == "L":
					return _yield(c, l, w, left)
				return left < 25.0 and _blocked(c, w, true)
		# With nothing lit and no stop sign, three drivers in ten do not know to stop. They roll through a gap.
		# Once one of them has had to stop it takes its turn like the rest: who waits for whoever stands there waits for good.
		if see == "" and c.waited == 0.0 and c.stopped < 1.0 and fmod(c.pace * 1000.0, 1.0) < 0.3 and not l.ap.get("signed", false):
			return left < 25.0 and (_full(w, c) or _blocked(c, w, false) or _anyone(l, w))
		return _all_way(c, l, w, left)
	if l.stops:
		if left > 3.0 and c.waited == 0.0:
			return true
		if c.v < 0.3:
			c.waited += STEP
		return c.waited < 1.0 or _full(w, c) or _yield(c, l, w, left)
	# Nobody stops across a corner that others want to turn at.
	if left < 25.0 and net.nodes[l.to].legs.size() > 2 and _full(w, c):
		return true
	if w.mv == "L" and (l.next.size() > 1 or net.lanes[l.id].turn):
		return _yield(c, l, w, left)
	return left < 20.0 and _blocked(c, w, false)


## Whether somebody turns across in front of one who has a green light, and it is time to stop for that. From farther off they
## only ease up: see _clears.
func _crossed(c: Car, w: Dictionary, left: float) -> bool:
	if left >= 25.0:
		return false
	if _tails.is_empty() and driven.is_empty() and _on_node.get(w.node, []).all(func(a: Car) -> bool: return a.v > 1.0 or a.link.from == c.lane):
		if left > maxf(8.0, c.v * c.v / 12.0 + 3.0):
			return false
		var secs := _clears(c, w)
		if secs < 1.0 and secs + 0.2 < left / maxf(c.v, 1.0):
			return false             # as good as gone
	return _blocked(c, w, true)


const TURNS := 6.0                   # how fast a car goes through a left turn

## Seconds until everybody who turns across this way is off it, as they drive now.
func _clears(c: Car, w: Dictionary) -> float:
	var out := 0.0
	for a: Car in _on_node.get(w.node, []):
		if a.link.from == c.lane or a.trouble > 0.0 or a.v < 1.0:
			continue
		var far: float = a.link.length * (0.8 if a.length < 7.0 else 1.0) + a.length - a.s
		if far > 0.0 and _cross(w, a.link, c.length > 7.0 or a.length > 7.0):
			# They get up to the pace of a turn on the way.
			var v := minf(a.v, TURNS)
			var up := (TURNS * TURNS - v * v) / 3.2
			out = maxf(out, (sqrt(v * v + 3.2 * far) - v) / 1.6 if far < up else (TURNS - v) / 1.6 + (far - up) / TURNS)
	return out


## In how many metres somebody stops who brakes hard.
func _hard(c: Car) -> float:
	return c.v * c.v / (11.0 * maxf(c.grip, 0.3)) + c.v * 0.1


## The phase that goes for this way just now. A left turn through gaps goes until those opposite have red: theirs is the next
## phase in the same ring.
func _phase(l: Lane, w: Dictionary) -> int:
	if w.mv != "L" or not l.is_left or int(l.ap.leftPhase) == 0:
		return int(l.ap.phase)
	var ctl := l.site.ctl
	var p := int(l.ap.leftPhase)
	return p + 1 if l.ap.left != "protected" and ctl.phase[ctl.RING[p]] == p + 1 else p


## Seconds until the yellow over this lane is red.
func _yellow_left(l: Lane, w: Dictionary) -> float:
	var ctl := l.site.ctl
	var p := _phase(l, w)
	return ctl.left_of(ctl.RING[p]) if ctl._is_yellow(p) else 9.0


## Whether the yellow over this lane has only just ended: everybody has red then.
func _just_red(l: Lane, w: Dictionary) -> bool:
	var ctl := l.site.ctl
	var p := _phase(l, w)
	var r: int = ctl.RING[p]
	return ctl.phase[r] == p and ctl.iv[r] == Controller.RED_CLR


## Whether one who may still finish a left turn is over the line before the others get green. Whoever is not stays behind it.
func _over_in_time(c: Car, l: Lane, w: Dictionary, left: float) -> bool:
	return _just_red(l, w) and (sqrt(c.v * c.v + 2.0 * c.a_max * left) - c.v) / c.a_max < l.site.ctl.left_of(l.site.ctl.RING[_phase(l, w)])


## Somebody first in another line who is on the way over already, though not yet past it.
func _started(c: Car, l: Lane, w: Dictionary) -> bool:
	for id: int in _into[l.to]:
		if id == c.lane or not _lanes.has(id):
			continue
		var o: Lane = _lanes[id]
		# One who has come to a stand again, for whatever it is, has not.
		if not o.cars.is_empty() and o.cars[0].goes and o.cars[0].stopped < 2.0 and o.cars[0].want >= 0 and o.cars[0].want < o.next.size() and _cross(w, o.next[o.cars[0].want], c.length > 7.0 or o.cars[0].length > 7.0):
			return true
	return false


## Told by hand. It goes before whatever the signal or the sign says, and a driver who is waved on trusts it: with a
## street that crosses waved on too, nobody looks.
func _directed(c: Car, l: Lane, w: Dictionary, left: float, brake: float, off: Officer, said: String) -> bool:
	if said == Officer.STOP or said == Officer.HOLD and w.mv == "L":
		if c.owed > 0.0:
			c.owed -= STEP
			return _coming(c, l, w)
		return left >= brake or c.v <= 3.0
	if w.mv == "L" and left < 3.0 and c.stopped > 2.0:
		c.owed = 2.0
	if _full(w, c):
		return true
	if off.crossed(off.index(l)):
		return false
	if w.mv == "L":
		return _yield(c, l, w, left)
	return left < 25.0 and _blocked(c, w, true)


## What an approach shows to the others who look: the officer's hand before the signal.
func _shown(o: Lane) -> String:
	if officers.has(o.to):
		var said: String = officers[o.to].word(o)
		if said != "":
			return "R" if said == Officer.STOP or said == Officer.HOLD and o.is_left else "G"
	return o.site.aspect(o.ap, o.is_left)


## On the yellow, for the left turn that has waited at the line all through the green: anybody still in its
## way, or too close to stop. Those who can stop will.
func _coming(c: Car, l: Lane, w: Dictionary) -> bool:
	if _full(w, c) or _blocked(c, w, false) or _player_comes(c, l, w):
		return true
	for id: int in _into[l.to]:
		var o := lane(id)
		if o.edge == l.edge or o.cars.is_empty():
			continue
		var a: Car = o.cars[0]
		if a.want >= 0 and a.want < o.next.size() and o.site != null and o.length - a.s < 8.0 + a.v * 4.0 and _shown(o) in ["G", "GA"] and _cross(w, o.next[a.want]):
			return true              # theirs has just turned green
		if a.want >= 0 and a.v > 3.0 and (a.run >= 0.0 or o.length - a.s < a.v * a.v / 6.0 + a.v * 0.5 + 3.0 and not _pulls_up(a, o)) and _cross(w, o.next[a.want]):
			return true
	return false


## Whether somebody brakes for a yellow or red light as hard as it takes to stop at the line, so that all can see it, and is too
## far from it to think again and go through.
func _pulls_up(a: Car, o: Lane) -> bool:
	var left := o.length - a.s
	if a.acc > -1.2 or a.run >= 0.0 or o.site == null or a.v * a.v / (-2.0 * a.acc) > left + 0.5:
		return false
	match _shown(o):
		"Y":
			return left > a.v * (_yellow_left(o, o.next[a.want]) + 0.4)
		"R":
			return left > _hard(a) + 1.0
	return false


## Whether somebody who still has red rolls up to it fast enough to be there as it turns green.
func _rolls_up(l: Lane, w: Dictionary) -> bool:
	for id: int in _into[l.to]:
		var o := lane(id)
		if o.edge == l.edge or o.cars.is_empty():
			continue
		var a: Car = o.cars[0]
		if a.want >= 0 and a.want < o.next.size() and a.v > 3.0 and o.length - a.s < 8.0 + a.v * 4.0 and _cross(w, o.next[a.want]):
			return true
	return false


## Whether somebody comes the other way at a yellow light who cannot stop any more, or a player.
func _too_late(c: Car, l: Lane, w: Dictionary) -> bool:
	if _player_comes(c, l, w):
		return true
	for id: int in _into[l.to]:
		var o := lane(id)
		if o.edge == l.edge or o.site == null or _shown(o) not in ["G", "Y", "GA"]:
			continue
		for i in mini(o.cars.size(), 2):
			var a: Car = o.cars[i]
			if a.want >= 0 and a.want < o.next.size() and a.v > 3.0 and o.length - a.s < a.v * a.v / 6.0 + a.v * 0.5 + 3.0 and _cross(w, o.next[a.want], c.length > 7.0 or a.length > 7.0):
				return true
	for a: Car in _on_node.get(w.node, []):
		if a != c and a.v > 3.0 and a.s < a.link.length * 0.6 and _cross(w, a.link, c.length > 7.0 or a.length > 7.0):
			return true
	return false


## Anybody at or close to the line on a way that crosses this one.
func _anyone(l: Lane, w: Dictionary) -> bool:
	for id: int in _into[l.to]:
		var o := lane(id)
		if o.edge == l.edge or o.cars.is_empty():
			continue
		var a: Car = o.cars[0]
		if a.want >= 0 and a.want < o.next.size() and o.length - a.s < 12.0 + a.v * 4.5 and _cross(w, o.next[a.want]):
			return true
	return false


## How many cars are on their way across a junction into this lane.
func turning_into(id: int) -> int:
	var n := 0
	for a: Car in _on_node.get(_begins(lane(id)), []):
		if a.link.to == id:
			n += 1
	# And those on their way over the line.
	for from: int in _into[_begins(lane(id))]:
		var o: Lane = _lanes.get(from)
		if o != null and not o.cars.is_empty() and o.cars[0].goes and o.cars[0].want >= 0 and o.cars[0].want < o.next.size() and o.next[o.cars[0].want].to == id:
			n += 1
	return n


func _full(w: Dictionary, c: Car) -> bool:
	# Somebody has all of that street from the corner on, on the wrong side of it.
	for p in passes:
		if not p.cars.is_empty() and p.over.any(func(o: Array) -> bool: return o[0] == w.to and float(o[1]) < CORNER):
			return true
	var q := lane(w.to)
	# The last one that stands, and those behind it who are rolling up to it.
	var room := 0.0
	var i := q.cars.size() - 1
	while i >= 0 and q.cars[i].v > 2.0:
		room -= q.cars[i].length + GAP
		i -= 1
	if i < 0:
		return false
	room += q.cars[i].s - q.cars[i].length
	if room > 60.0:
		return false
	for a: Car in _on_node.get(w.node, []):
		if a != c and a.link.to == w.to:
			room -= a.length + GAP       # it is on its way there already
	return room < c.length + GAP + 1.0


## Whether a street is closed from one side to the other near its beginning, the way this lane goes. Where one direction
## goes at a time past a work zone it is not.
func barred(id: int) -> bool:
	if closed.get(id, INF) > 40.0 or rules.has(id):
		return false
	for way: int in 2:
		var o := lane(id)
		while (o.left if way == 0 else o.right) >= 0:
			o = lane(o.left if way == 0 else o.right)
			if closed.get(o.id, INF) > 40.0:
				return false
	return true


## The street ahead is closed: another way from this lane, or over to a lane that has one. Who gets to the line without
## turns off from there, across whoever waits beside it.
func _turn_off(c: Car, l: Lane) -> void:
	for i in l.next.size():
		if not barred(l.next[i].to) and not shut(l.next[i]):
			c.want = i
			c.route.erase(l.id)
			return
	var left := l.length - c.s
	for side: int in [l.right, l.left]:
		if side < 0 or lane(side).next.all(func(w: Dictionary) -> bool: return barred(w.to) or shut(w)):
			continue
		if left > 10.0 and _change(c, l, side):
			c.want = maxi(c.want, 0)
			return
		var o := lane(side)
		if left < 4.0 and c.stopped > 3.0 and (o.cars.is_empty() or o.cars[0].v < 0.3 or o.length - o.cars[0].s > 25.0):
			var nose := _nose(c)
			l.cars.erase(c)
			c.lane = side
			c.s = o.length - 0.1
			_hold(c, nose)
			c.want = _way(c, o)
			_enter(o, c)
			return


const TIRED := 40.0                  # so long at the line, and who finds the street they want full takes another

## First at the line for a long time, with the street it wants full from end to end: another way that has room, if its lane
## has one. When the streets around a block all wait for each other, that is what gets them moving.
func _another_way(c: Car, l: Lane) -> void:
	if not _full(l.next[c.want], c):
		return
	for i in l.next.size():
		if i != c.want and not _full(l.next[i], c) and not barred(l.next[i].to) and not shut(l.next[i]):
			c.want = i
			return


## Dark or flashing red: stop, then take turns in the order of arrival.
func _all_way(c: Car, l: Lane, w: Dictionary, left: float) -> bool:
	if left > 3.0 and c.waited == 0.0:
		return true
	if c.v < 0.3:
		c.waited += STEP
	if c.waited < 1.2 or _full(w, c) or _blocked(c, w, false):
		return true
	for id: int in _into[l.to]:
		if not _lanes.has(id) or id == c.lane:
			continue
		var o: Lane = _lanes[id]
		if o.cars.is_empty():
			continue
		var a: Car = o.cars[0]
		if officers.has(l.to) and o.site != null:
			# An officer is there, and has told this driver nothing: whoever was waved on goes first.
			var see := _shown(o)
			if see == "R":
				continue
			if see == "G" and a.want >= 0 and o.length - a.s < a.v * 5.0 + 8.0 and _cross(w, o.next[a.want]):
				return true
		# The turn passes on when the one whose turn it is cannot use it, for a wreck or a full street.
		if a.waited > c.waited and c.waited < 12.0 and a.want >= 0 and _cross(w, o.next[a.want]) and not _full(o.next[a.want], a):
			return true
		# One street may be flashing yellow and need not stop.
		if o.site and o.site.aspect(o.ap, false) == "FYB" and a.stopped < 8.0 and o.length - a.s < a.v * 5.0 + 6.0 and a.want >= 0 and _cross(w, o.next[a.want]):
			return true
	return false


## Waits for a gap in everything that has the right of way over this movement.
func _yield(c: Car, l: Lane, w: Dictionary, left: float) -> bool:
	# The wider the junction, the longer it takes to get across. And whoever has set off in an opening uses it: to stop at the
	# line again and then roll on after all costs the second or two that there were.
	var need := 5.0 + clampf((float(w.length) - 24.0) * 0.06, 0.0, 1.0) if w.mv == "L" else 4.2
	# A bus or a truck has to have its tail out of the way as well.
	need += clampf((c.length - 5.5) * 0.45, 0.0, 3.2) if w.mv == "L" else 0.0
	if _off:
		need -= 1.6
	if left > 22.0:
		return left < c.v * c.v / 5.0 + 6.0
	if _blocked(c, w, false) or _player_comes(c, l, w):
		return true
	if w.mv == "L" and not wheels.is_empty():
		if not _player_sets_off(l, w):
			c.polite = 0.0
		elif c.polite < 5.0:
			c.polite += STEP
			return true
	for id: int in _into[l.to]:
		if id == c.lane:
			continue
		var d: Dictionary = net.lanes[id]
		var o := lane(id)
		if int(d.e) == l.edge:
			continue
		if o.cars.is_empty() and (o.stops or o.length > 75.0):
			continue
		if o.site != null:
			var see := _shown(o)
			if see in ["R", "", "FR"]:
				continue
		elif o.stops and l.stops:
			if o.cars[0].waited <= c.waited:
				continue
		elif o.stops:
			continue
		for k in mini(o.cars.size(), 3):
			var a: Car = o.cars[k]
			if a.want < 0 or a.want >= o.next.size():
				continue
			var way: Dictionary = o.next[a.want]
			if way.mv == "L" and w.mv == "L" and a.v < 0.8:
				break       # each waits for the other for ever, and who stands behind that one cannot come either
			var t := (o.length - a.s) / maxf(a.v, 1.5)
			if t < need and (a.v > 0.8 or o.site != null) and _cross(w, way, c.length > 7.0 or a.length > 7.0):
				return true
		if o.length < 75.0 and not o.stops and not o.next.is_empty():
			# A short block: whoever comes into it from the junction before is close as well.
			for a: Car in _on_node.get(_begins(o), []):
				if a.link.to == o.id and (a.link.length - a.s + o.length) / maxf(a.v, 1.5) < maxf(5.0, need) and a.v > 0.8 and o.next.any(func(q: Dictionary) -> bool: return q.mv == "T" and _cross(w, q, c.length > 7.0 or a.length > 7.0)):
					return true
	return false


## Whether a player stands at a line across from here, or creeps up to it, with a green light.
func _player_sets_off(l: Lane, w: Dictionary) -> bool:
	for id: int in _into[l.to]:
		var o := lane(id)
		if o.edge == l.edge or o.site == null or o.is_left:
			continue
		var end := o.pts[-1]
		var h := (end - o.pts[-2]).normalized()
		for i in range(0, wheels.size(), 2):
			var to := end - wheels[i] - wheels[i + 1]
			var ahead := to.dot(h)
			if ahead < -4.0 or ahead > 12.0 or absf(to.y) > 4.0 or (to - h * ahead).length_squared() > 4.0 or wheels[i + 1].normalized().dot(h) < 0.8:
				continue
			if _shown(o) in ["G", "GA"] and o.next.any(func(x: Dictionary) -> bool: return x.mv != "L" and _cross(w, x)):
				return true
	return false


## Whether somebody a player drives comes through where this way goes, and need not wait for this car: from ahead, for
## a left turn, and from everywhere for a car with a stop sign or one that turns on red. One that slows down to stop does not count for long.
func _player_comes(c: Car, l: Lane, w: Dictionary) -> bool:
	for i in range(0, driven.size(), 3):
		var at := driven[i]
		var v := driven[i + 1]
		if absf(at.y - c.pos.y) > 4.0 or at.distance_squared_to(c.pos) > 10000.0:
			continue
		var same := v.normalized().dot(c.dir)
		if same > 0.7 or same > -0.5 and w.mv != "R" and not (l.stops and l.site == null):
			continue
		var a := Vector2(at.x, at.z) - Vector2(driven[i + 2].x, driven[i + 2].z)
		var b := Vector2(at.x, at.z) + Vector2(driven[i + 2].x, driven[i + 2].z) + Vector2(v.x, v.z) * ((5.5 + maxf(0.0, c.length - 5.0) * 0.25) if w.mv == "L" else 4.2)
		var pts: PackedVector3Array = w.pts
		for k in pts.size() - 1:
			var p := Geometry2D.get_closest_points_between_segments(a, b, Vector2(pts[k].x, pts[k].z), Vector2(pts[k + 1].x, pts[k + 1].z))
			if p[0].distance_squared_to(p[1]) < 5.8:
				return true
	return false


## Somebody still on a way that crosses this one.
func _blocked(c: Car, w: Dictionary, moving_only: bool) -> bool:
	for a: Car in _on_node.get(w.node, []):
		if a == c or a.link.from == c.lane or a.trouble > 0.0:
			continue
		if a.stopped > 15.0:
			# Stuck there: past it, where it leaves room.
			if _on(w, a):
				return true
			continue
		# One who stands there and waits for a gap. Whoever sets off or rolls is let out.
		if moving_only and a.link.mv == "L" and w.mv == "T" and a.s < a.link.length * 0.35 and a.stopped > 1.0:
			continue
		if a.s - a.length < a.link.length * (0.8 if a.length < 7.0 else 1.0) and _cross(w, a.link, c.length > 7.0 or a.length > 7.0):
			return true
	for a in _tails:
		if a.behind.node == w.node and a.lane != c.lane and _on(w, a):
			return true
	return not driven.is_empty() and _player_inside(c, w)


## Whether what a player drives is still on its way out of the junction, across where this way goes.
func _player_inside(c: Car, w: Dictionary) -> bool:
	var n: Array = net.nodes[w.node].p
	var mid := Vector2(n[0], n[2])
	for i in range(0, driven.size(), 3):
		var at := driven[i]
		var v := driven[i + 1]
		if absf(at.y - c.pos.y) > 4.0 or v.normalized().dot(c.dir) > 0.7:
			continue
		var a := Vector2(at.x - driven[i + 2].x, at.z - driven[i + 2].z)
		var b := Vector2(at.x + driven[i + 2].x, at.z + driven[i + 2].z)
		if Geometry2D.get_closest_point_to_segment(mid, a, b).distance_squared_to(mid) > 100.0:
			continue
		b += Vector2(v.x, v.z) * 2.0
		var pts: PackedVector3Array = w.pts
		for k in pts.size() - 1:
			var p := Geometry2D.get_closest_points_between_segments(a, b, Vector2(pts[k].x, pts[k].z), Vector2(pts[k + 1].x, pts[k + 1].z))
			if p[0].distance_squared_to(p[1]) < 5.8:
				return true
	return false


## Whether a car stands on a way.
func _on(w: Dictionary, a: Car) -> bool:
	for p: Vector3 in [a.steer + a.dir * a.length * 0.18, a.pos, a.pos - a.dir * a.length * 0.5]:
		for k in range(1, w.pts.size()):
			var q := Geometry3D.get_closest_point_to_segment(p, w.pts[k - 1], w.pts[k])
			if Vector2(q.x - p.x, q.z - p.z).length() < (2.0 if a.length < 7.0 else 2.3):
				return true
	return false


## Whether two ways across a junction come within a car's width of each other, or a bus's, which swings out to turn left.
func _cross(a: Dictionary, b: Dictionary, wide := false) -> bool:
	if a.to == b.to:
		return true
	var key: int = int(a.n) << 32 | int(b.n) << 1 | int(wide)
	if _conflicts.has(key):
		return _conflicts[key]
	var hit := false
	for i in a.pts.size() - 1:
		for j in b.pts.size() - 1:
			var p := Geometry2D.get_closest_points_between_segments(Vector2(a.pts[i].x, a.pts[i].z), Vector2(a.pts[i + 1].x, a.pts[i + 1].z), Vector2(b.pts[j].x, b.pts[j].z), Vector2(b.pts[j + 1].x, b.pts[j + 1].z))
			if p[0].distance_to(p[1]) < (1.9 if not wide else (4.2 if a.mv == "L" and b.mv == "L" else 3.15)):
				hit = true
				break
		if hit:
			break
	_conflicts[key] = hit
	_conflicts[int(b.n) << 32 | int(a.n) << 1 | int(wide)] = hit
	return hit


func _move(c: Car, index: int) -> void:
	c.old_pos = c.pos
	c.old_dir = c.dir
	if c.back > 0.0:
		if _reverse(c):
			return
		c.back = 0.0
	c.v = maxf(0.0, c.v + c.acc * STEP)
	# A police car easing up to a wreck gets ever slower and never quite stops: a crawl counts.
	# So does one in a queue that closes the last inch: it stands, and how long it has is what lets it go at last.
	if c.v < 0.05 and c.acc <= 0.05:
		c.v = 0.0
		c.stopped += STEP
	else:
		c.stopped = 0.0
	c.s += c.v * STEP
	if c.link.is_empty() and rules.has(c.lane):
		rules[c.lane].keep(c)
	var was := c.lat
	# Sideways only as it rolls. Whoever comes out of a junction beside its lane is back in it soon.
	var back := 0.22 if not c.held and (c.lat > -1.0 or c.s > 15.0 and c.link.is_empty() and not rules.has(c.lane)) else OUT
	c.lat = move_toward(c.lat, c.dodge, STEP * (minf(c.v * back, 1.3 if back < 0.3 else 1.6) if c.dodge == 0.0 else minf(c.v * 0.7, 1.6)))
	c.lat_v = (c.lat - was) / STEP
	if c.link.is_empty():
		var l := lane(c.lane)
		if c.s >= l.length:
			if c.want < 0 or c.want >= l.next.size():
				_remove(index)
				return
			var w: Dictionary = l.next[c.want]
			var nose := _nose(c)
			l.cars.erase(c)
			c.link = w
			c.s -= l.length
			_hold(c, nose)
			c.waited = 0.0
			c.goes = false
			c.owed = 0.0             # for this signal, and not to run the next one's red with
			w.cars.append(c)
			if not _on_node.has(w.node):
				_on_node[w.node] = []
			_on_node[w.node].append(c)
		elif l.next.is_empty() and c.s > l.length - 4.0 and _gone_home(c):
			_remove(index)
			return
		elif c.beacon:
			var i := l.cars.find(c)
			while i > 0 and l.cars[i - 1].s < c.s:
				l.cars[i] = l.cars[i - 1]
				l.cars[i - 1] = c
				i -= 1
			if c.ends >= 0 and c.lane != c.ends and not c.route.has(l.id):
				# It has gone round something by the lane next to its own.
				for side: int in [l.right, l.left]:
					if side >= 0 and (side == c.ends or c.route.has(side)) and _change(c, l, side):
						c.want = int(c.route.get(side, _straight(lane(side))))
						break
		elif l.next.size() > 0 or l.left >= 0 or l.right >= 0:
			_drift(c, l)
	elif c.s >= c.link.length:
		var w: Dictionary = c.link
		var nose := _nose(c)
		w.cars.erase(c)
		_on_node[w.node].erase(c)
		c.link = {}
		if not c.beacon:
			c.dodge = 0.0        # what it went round is in the junction: here it looks again whether the street is free
		if c.length > 7.0:
			c.behind = w
			_tails.append(c)
		c.s += float(w.get("enter", 0.0)) - w.length
		c.lane = w.to
		_hold(c, nose)
		var l := lane(c.lane)
		c.want = _way(c, l) if not c.beacon else int(c.route.get(l.id, _straight(l)))
		c.looked = false
		_enter(l, c)
	# One that has stood for a while is where it was, unless somebody has moved it.
	if c.stopped > 1.5 and c.lat == was and c.s == c.placed and not c.beacon:
		return
	c.placed = c.s
	_place(c)


## At the end of a dead-end street, or of the map: the car is home, once nobody is looking or it has stood
## a while. If it stayed, the street behind it would fill up for good.
func _gone_home(c: Car) -> bool:
	return foci.unseen(c.pos, focus, facing, 0.0, 160.0, 0.3) or c.v < 0.3 and _rng.randf() < STEP / 12.0


## Moves over for a turn lane, or round a slow car.
func _drift(c: Car, l: Lane) -> void:
	if absf(c.lat) > 0.1 or c.v < 1.0 or int(c.s * 3.0) % 7 != 0:
		return
	var left := l.length - c.s
	if not c.route.is_empty():
		# A bus on a route moves over only when its lane does not go its way.
		if not c.route.has(l.id):
			for side: int in [l.right, l.left]:
				if side >= 0 and c.route.has(side) and c.s > lane(side).starts and _change(c, l, side):
					return
		return
	if bus_lanes.has(l.id) and left > 60.0 and l.left >= 0 and _change(c, l, l.left):
		return
	var mind := fposmod(c.pace * 1000.0 + c.length * 77.0 + c.lane * 0.37, 1.0)
	for side: int in [l.left, l.right]:
		if side < 0:
			continue
		var d: Dictionary = net.lanes[side]
		if d.turn:
			var starts: float = float(d.split)
			# With room left to slow down for the turn, and for whoever comes the other way.
			if c.s > starts and c.s < starts + 60.0 and left > maxf(14.0, (c.v * c.v - 25.0) / 5.0) and (mind < 0.24 if side == l.left else mind > 0.78):
				if _change(c, l, side):
					return
		elif left > 70.0 and c.v > 5.0 and not bus_lanes.has(side) and _rng.randf() < 0.004:
			if _change(c, l, side):
				return


func _change(c: Car, l: Lane, side: int) -> bool:
	if side < 0 or closed.has(side) and c.s > closed[side] - 40.0:
		return false
	# Whoever is over on the wrong side comes back first: the others wait only for those in the lane it was given to.
	if (c.lat < -0.3 or c.dodge < -0.3) and passes.any(func(p: Pass) -> bool: return c in p.cars):
		return false
	var o := lane(side)
	# Beside where it is now: the two lanes need not be equally long, nor begin side by side.
	var s := clampf(c.s * o.length / maxf(l.length, 1.0), 0.0, o.length - 1.0)
	var nose := _nose(c)
	for i in 3:
		var there: Array = along(o.pts, o.cum, s)
		s = clampf(s + (nose - there[0]).dot(there[1]), 0.0, o.length - 0.5)
	# Nobody changes over beside the cones, but for those who have to get out from behind them.
	if not laid.is_empty() and _easy.has(side) and s > _easy[side].x and s - c.length < _easy[side].y and not closed.has(l.id):
		return false
	# Not into a stretch that somebody from the other side has been given.
	for p in passes:
		if not p.cars.is_empty() and p.over.any(func(q: Array) -> bool: return q[0] == side and s > float(q[1]) - 4.0 - _stops_in(c, false) and s - c.length < float(q[2])):
			return false
	# Those in it, those not yet all the way out of it, and those about to turn into it.
	var there_: Array = o.cars
	for id: int in [o.left, o.right]:
		if id >= 0 and id != l.id:
			there_ = there_ + lane(id).cars.filter(func(a: Car) -> bool: return a.lat < -0.8 if id == o.right else a.lat > 0.8)
	there_ = there_ + l.cars.filter(func(a: Car) -> bool: return a != c and (a.lat < -0.8 if side == l.left else a.lat > 0.8))
	if s < 25.0:
		for a: Car in _on_node.get(_begins(o), []):
			if a.link.to == o.id and s - c.length - (a.s - a.link.length) < 4.0 + a.v:
				return false
	for a: Car in there_:
		# Room to brake in as well, for whichever comes up on the other.
		if a.s - a.length - s < 3.0 + c.v * 0.3 + maxf(0.0, c.v * c.v - a.v * a.v) / 14.0 and s - c.length - a.s < 3.0 + a.v * 0.5 + maxf(0.0, a.v * a.v - c.v * c.v) / 14.0:
			return false
	# Nor into what a player drives, or anybody who stands there.
	var fast := 0.0 if driven.is_empty() else driven[1].length()
	var here: Array = along(o.pts, o.cum, s)
	for x: Array in obstacles:
		var to: Vector3 = x[0] - here[0]
		if absf(to.y) > 4.0 or to.length_squared() > 1600.0 or x.size() > 3 and x[3] == c:
			continue
		var ahead: float = to.dot(here[1])
		# A bus reaches further each way from its middle than a van.
		var more := maxf(0.0, wheels[1].length() - 3.6) if wheels.size() > 1 and wheels[0].distance_squared_to(x[0]) < 1.0 else 0.0
		if absf(to.dot(Vector3(-here[1].z, 0, here[1].x))) < 1.2 + float(x[1]) and ahead > -c.length - 4.0 - fast * 0.6 - more and ahead < 5.0 + c.v * 0.5 + more:
			return false
	if riders.at(along(o.pts, o.cum, s)[0] - c.dir * c.length * 0.3, 5.0 + c.length * 0.5):
		return false
	if absf((nose - along(o.pts, o.cum, s)[0]).dot(along(o.pts, o.cum, s)[1])) > 0.3:
		return false
	l.cars.erase(c)
	c.lane = side
	c.s = s
	_hold(c, nose)
	c.want = _way(c, o)
	_enter(o, c)
	return true


## Where the nose means to be: on its way, or as far beside it as it has moved over.
## How far to the side of its way the middle of a car is. While it swings out that is less than its nose is, and what
## stands around it is measured from there.
func _mid(c: Car) -> float:
	return c.lat - (_nose(c) - c.pos).dot(Vector3(-c.course.z, 0, c.course.x)) if absf(c.lat) + absf(c.dodge) > 0.05 else 0.0


func _nose(c: Car) -> Vector3:
	var at := along(c.link.pts, c.link.cum, c.s) if not c.link.is_empty() else along(lane(c.lane).pts, lane(c.lane).cum, c.s)
	return at[0] + Vector3(-at[1].z, 0, at[1].x).normalized() * c.lat


## On to another way without a jump: whatever is left between the two is distance to the side, to be made up.
func _hold(c: Car, nose: Vector3) -> void:
	c.lat = 0.0
	var at := along(c.link.pts, c.link.cum, c.s) if not c.link.is_empty() else along(lane(c.lane).pts, lane(c.lane).cum, c.s)
	c.lat = (nose - at[0]).dot(Vector3(-at[1].z, 0, at[1].x).normalized())


## A car goes where its wheels let it. The nose follows the lane, the front axle follows the nose and the rear
## axle is drawn along behind, so it turns only as it rolls, and a bus cuts the corner more than a car does.
func _place(c: Car) -> void:
	var pts: PackedVector3Array
	var cum: PackedFloat32Array
	if c.link.is_empty():
		var l := lane(c.lane)
		pts = l.pts
		cum = l.cum
	else:
		pts = c.link.pts
		cum = c.link.cum
	var over := c.length * 0.18
	var base := c.length * 0.58
	var ahead: Vector3
	var tip: Vector3
	# Mostly all of it is on one straight piece of the way, and then one look is enough for every part of it.
	var even := false
	if c.s > 0.0 and c.s < cum[-1]:
		var i := clampi(cum.bsearch(c.s), 1, pts.size() - 1)
		ahead = (pts[i] - pts[i - 1]).normalized()
		tip = pts[i - 1] + ahead * (c.s - cum[i - 1])
		even = c.s - over - base > cum[i - 1]
	else:
		var front := along(pts, cum, c.s)
		ahead = front[1]
		tip = front[0]
	var nose := tip + Vector3(-ahead.z, 0, ahead.x).normalized() * c.lat
	if c.pos == Vector3.ZERO:
		var d := tip - point(pts, cum, c.s - over - base)
		d = d.normalized() if d.length() > 1.0 else ahead
		c.steer = nose - d * over
		c.rear = c.steer - d * base
	else:
		c.steer = nose + (c.steer - nose).normalized() * over
		c.rear = c.steer + (c.rear - c.steer).normalized() * base
	# The road under each axle, where the way reaches back that far.
	if even:
		c.steer.y = lerpf(c.steer.y, tip.y - ahead.y * over, 0.3)
		c.rear.y = lerpf(c.rear.y, tip.y - ahead.y * (over + base), 0.3)
	elif c.s > over:
		c.steer.y = lerpf(c.steer.y, point(pts, cum, c.s - over).y, 0.3)
	if not even and c.s > over + base:
		c.rear.y = lerpf(c.rear.y, point(pts, cum, c.s - over - base).y, 0.3)
	c.dir = (c.steer - c.rear).normalized()
	c.pos = c.steer + c.dir * (over - c.length * 0.5)
	var half := c.length * 0.5
	if even:
		c.course = ahead
	elif c.s > half:
		c.course = (tip - point(pts, cum, c.s - half)).normalized()
	else:
		c.course = c.dir.lerp(ahead, 0.5).normalized()


# ---------------------------------------------------------------- past a truck with its cones out

var _easy := {}                      # a way that is bent -> (from here, to there, how fast)
var _plain := {}                     # and how it ran before: [its points]
var _slim := {}                      # those with something so near that nobody can swing out wide there
var _rows := PackedVector3Array()    # cones beside the way of the car that is thinking, as `stays` in `_think`: not in its way, but nobody swerves over them
var _past := {}                      # way -> {place of something that stands: whether the way leads past it}

## BucketZone has laid its cones: a lane (by its number) or a way across a junction (by its name) runs by `to` now, is shut
## when that has no points, or is only known to be clear of them when it is `true`. Whoever is on it already gets over to it.
func lay_way(k: Variant, to: Variant, fast := 9.0, slim := false) -> void:
	unlay_way(k)
	laid[k] = to
	if slim:
		_slim[k] = true
	_past.clear()
	if to is PackedVector3Array and to.size() > 1 and net.has("lanes"):
		var pts := _points_of(k)
		if pts.is_empty():
			return
		_plain[k] = pts
		var span := Vector3(1e9, 0.0, fast)
		_run(k, to)
		var s := 0.0
		for i in to.size():
			if i > 0:
				s += (to[i] as Vector3).distance_to(to[i - 1])
			var off := 1e9
			for j in pts.size() - 1:
				off = minf(off, Geometry3D.get_closest_point_to_segment(to[i], pts[j], pts[j + 1]).distance_to(to[i]))
			if off > 0.2:
				span.x = minf(span.x, s)
				span.y = s
		_easy[k] = span


func unlay_way(k: Variant) -> void:
	if not laid.has(k):
		return
	laid.erase(k)
	_past.clear()
	_easy.erase(k)
	_slim.erase(k)
	if _plain.has(k):
		_run(k, _plain[k])
		_plain.erase(k)


## The crossings in the middle of a block, of one street or of all.
func crosswalks(edge := -1) -> Array[Crossings.Walk]:
	var out: Array[Crossings.Walk] = []
	for k: int in crossed:
		if k % 2 == 0 and (edge < 0 or k / 2 == edge):      # both ways have the same
			for q: Array in crossed[k]:
				out.append(q[3])
	return out


func shut(w: Dictionary) -> bool:
	var to: Variant = laid.get(w.id)
	return to is PackedVector3Array and to.is_empty()


## The way across a junction with this name, or nothing.
func _link(k: String) -> Dictionary:
	var id := int(k.get_slice(">", 0))
	if id >= 0 and id < net.lanes.size():
		for w: Dictionary in lane(id).next:
			if w.id == k:
				return w
	return {}


func _points_of(k: Variant) -> PackedVector3Array:
	return lane(k).pts if k is int else _link(k).get("pts", PackedVector3Array())


func _run(k: Variant, pts: PackedVector3Array) -> void:
	var list: Array = lane(k).cars if k is int else _link(k).cars
	var noses := list.map(func(c: Car) -> Vector3: return _nose(c))
	var cum := PackedFloat32Array()
	var long := 0.0
	for i in pts.size():
		if i > 0:
			long += pts[i].distance_to(pts[i - 1])
		cum.append(long)
	if k is int:
		var l := lane(k)
		l.pts = pts
		l.cum = cum
		l.length = long
	else:
		var w := _link(k)
		w.pts = pts
		w.cum = cum
		w.length = long
		w.n = _ways                      # what it crosses is worked out anew
		_ways += 1
	for i in list.size():
		var c: Car = list[i]
		var at := along(pts, cum, c.s)
		for j in 3:
			c.s = clampf(c.s + (noses[i] - at[0]).dot(at[1]), 0.0, long)
			at = along(pts, cum, c.s)
		c.placed = -1.0
		_hold(c, noses[i])


## Whether something that stands there is beside the way a car follows, and not in it. To a driver whose lane bends it looks
## as if it were straight ahead. Each thing is measured once for each way.
func _leads_past(c: Car, l: Lane, o: Array) -> bool:
	var on: Dictionary = c.link
	if on.is_empty() and c.want >= 0 and c.want < l.next.size():
		on = l.next[c.want]
	if not (laid.has(c.lane) and c.link.is_empty() or not on.is_empty() and laid.has(on.id)):
		return false
	# Whoever stood here before it was laid gets over to it, but not through a truck.
	if absf(c.lat) > 0.6 and o[1] > 0.6:
		var to: Vector3 = o[0] - c.pos
		if to.dot(c.course) < c.length * 0.5 + 4.0 and absf(to.dot(Vector3(-c.course.z, 0, c.course.x))) < float(o[1]) + 1.0:
			return false
	var k: Variant = on.id if not on.is_empty() else c.lane
	if not _past.has(k):
		_past[k] = {}
	var seen: Dictionary = _past[k]
	var at := Vector4i(roundi(o[0].x * 8.0), roundi(o[0].z * 8.0), roundi(o[1] * 20.0), int(c.link.is_empty()))
	if not seen.has(at):
		var near := 1e9
		for pts: PackedVector3Array in [l.pts if c.link.is_empty() else PackedVector3Array(), on.get("pts", PackedVector3Array()), lane(on.to).pts if not on.is_empty() else PackedVector3Array()]:
			for i in pts.size() - 1:
				near = minf(near, Geometry2D.get_closest_point_to_segment(Vector2(o[0].x, o[0].z), Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z)).distance_to(Vector2(o[0].x, o[0].z)))
		if seen.size() > 400:
			seen.clear()
		seen[at] = near > 1.05 + float(o[1])
	return seen[at]


## The lanes that come up to a signal, and those that leave it.
func lanes_near(s: SignalSite) -> Array:
	var out := []
	for a: Dictionary in s.approaches:
		for l: Dictionary in a.lanes:
			out.append(int(l.id))
	return out


## Whether a car is over each place that is watched. What the cabinet makes of it is up to Sensors.
func _sense(s: SignalSite) -> void:
	for q in s.ctl.detectors:
		var l := lane(q.lane)
		var a: float = l.length + q.at
		var on := false
		for c: Car in l.cars:
			if c.s > a and c.s - c.length < a + q.len:
				on = true
				break
			if c.s < a:
				break
		if not on and not riders.guests.is_empty():
			on = riders.over(l, a, q.len)
		if not on and not wheels.is_empty():
			on = _player_over(s, l, a, q.len)
		q.seen = on or q.get("stuck", false)


## Whether a player at the wheel waits in the street as others do: at a red light, behind somebody who stands, or for a
## moment at a green one or a stop sign. Nobody goes round one who does, as they go round a truck that is parked.
func in_line(who: int, at: Vector3, half: Vector3, speed: float, delta: float) -> bool:
	if absf(speed) >= 0.3:
		if not _pushes.has(who) or (_pushes[who][0] as Vector3).distance_squared_to(at) > 1.0:
			_pushes[who] = [at, 0.0]
		_pushes[who][1] += delta
	if absf(speed) >= 0.3 and not pinned(who):
		_stood.erase(who)
		return false
	if not _stood.has(who) or (_stood[who][4] as Vector3).distance_squared_to(at) > 4.0:
		_stood[who] = [0.0, 0.0] + _where(at, half) + [at]
	var q: Array = _stood[who]
	var l: Lane = q[2]
	if l == null:
		return false
	var left: float = q[3]
	if l.site != null and left < 30.0 and _shown(l) in ["R", "Y"]:
		q[0] += delta
		# Whatever is wrong with the detectors, nobody is forgotten for good.
		if q[0] > FORGOTTEN and left > -1.0 and not led and l.site.ctl.prog.in_use[int(l.ap.phase)]:
			l.site.ctl.place_call(int(l.ap.leftPhase) if l.is_left and int(l.ap.leftPhase) > 0 else int(l.ap.phase))
		return true
	q[0] = 0.0
	var mine: float = l.length - left
	for c in l.cars:
		if c.v < 1.0 and c.s - c.length > mine - 1.0 and c.s - c.length < mine + 12.0:
			q[1] = 0.0
			return true
	if left < -half.length() * 0.5 and q[1] >= 15.0:
		return false                 # out in the junction, and those it waits for cannot get by it: they go round
	if left < 30.0 and (l.site != null or l.stops):
		# Whoever waits for a gap, or for a junction to clear, has something to wait for, however long it takes. Those behind
		# go round only one who lets a whole cycle's worth of free road go by: out there beside it they lock the junction.
		if left < -half.length() * 0.5 or not _held_up(l):
			q[1] += delta
		return q[1] < IDLE
	q[1] += delta
	return q[1] < 6.0            # those in front have only just moved off


## Whether a player steps on the gas and gets nowhere, as with the nose against a car: that is standing, whatever the
## engine does, and others may go round.
func pinned(who: int) -> bool:
	return _pushes.has(who) and _pushes[who][1] > 5.0


## Whether somebody at the line of this lane has others to wait for: on a way across, or about to be on one. Going straight
## or right on green, only somebody who stands in the junction counts.
func _held_up(l: Lane) -> bool:
	var gives_way := l.is_left or l.site == null
	for c: Car in _on_node.get(l.to, []):
		if c.stopped < 15.0 and (gives_way or c.v < 1.0):
			return true              # who has stood there longer than that waits for somebody too
	if not gives_way:
		return false
	for id: int in _into.get(l.to, []):
		var o: Lane = _lanes.get(id)
		if o == null or o == l or o.edge == l.edge or o.cars.is_empty():
			continue
		var a: Car = o.cars[0]
		if a.v > 1.0 and o.length - a.s < 20.0 + a.v * 5.0 and (o.site == null or _shown(o) not in ["R", "FR", ""]):
			return true
	return false


## Whoever it was has got out, or gone.
func moved(who: int) -> void:
	_stood.erase(who)
	_pushes.erase(who)


## Where along something this long from its middle to either end others have to mind it, a circle at each.
static func spread(half: float) -> Array[float]:
	return SPREAD if half < 4.0 else (SPREAD_30 if half < 5.5 else SPREAD_40)


## The lane somebody stands in, going its way, and how far their nose is from its line.
func _where(at: Vector3, half: Vector3) -> Array:
	var way := half.normalized()
	var past := [null, 0.0]      # out in a junction, past the line of this lane
	var been := {}
	for q: Array in about():
		# Turn lanes are not in the list, so it goes by the side of the street.
		var d: Dictionary = net.lanes[q[0]]
		var side := int(d.e) * 2 + (1 if float(d.dir) > 0 else 0)
		if been.has(side):
			continue
		been[side] = true
		for id: int in _of_edge[side]:
			var o := lane(id)
			var end := o.pts[-1] - at
			if absf(end.y) > 12.0 or end.length_squared() > 14400.0:
				continue
			var s := FlagZone.along(o, at)
			var here: Array = along(o.pts, o.cum, s)
			if (here[1] as Vector3).dot(way) > 0.85 and Vector2(here[0].x - at.x, here[0].z - at.z).length() < 1.6 and absf(here[0].y - at.y) < 4.0:
				return [o, o.length - s - half.length()]
			if past[0] == null and (o.site != null or o.stops) and end.length_squared() < 900.0:
				var on := (o.pts[-1] - o.pts[-2]).normalized()
				var beyond := -end.dot(on)
				if beyond > 0.0 and beyond < 25.0 and absf(end.x * on.z - end.z * on.x) < 8.0 and way.dot(on) > -0.2:
					past = [o, -beyond - half.length()]
	return past


## Whether what a player drives is over a place in a lane.
func _player_over(s: SignalSite, l: Lane, a: float, long: float) -> bool:
	for i in range(0, wheels.size(), 2):
		var at := wheels[i]
		if absf(at.x - s.at.x) > 130.0 or absf(at.z - s.at.z) > 130.0 or absf(at.y - s.at.y) > 8.0:
			continue
		var half := wheels[i + 1].length()
		var way := wheels[i + 1] / half
		var d := point(l.pts, l.cum, clampf(a + long * 0.5, 0.0, l.length)) - at
		var ahead := d.dot(way) - half - long * 0.5
		if ahead < 0.0:
			if d.dot(way) > -half - long * 0.5 and absf(d.x * way.z - d.z * way.x) < 1.5:
				return true
		elif ahead < SHORT and long > 5.0:
			# Not everybody drives right up to the line: a player who stops well short of it is seen too, by the lane they
			# are in, since a street may bend there.
			var here: Array = along(l.pts, l.cum, FlagZone.along(l, at))
			if (here[1] as Vector3).dot(way) > 0.8 and Vector2(here[0].x - at.x, here[0].z - at.z).length() < 1.5:
				return true
	return false


## Where a car is in this picture, between its last two steps: for whatever is drawn on it or in place of it.
func shown_at(c: Car) -> Transform3D:
	return Transform3D(Basis.looking_at(c.old_dir.lerp(c.dir, _part), Vector3.UP), c.old_pos.lerp(c.pos, _part))


const SPREAD: Array[float] = [-2.4, 0.0, 2.4]
const SPREAD_30: Array[float] = [-3.5, -1.2, 1.2, 3.5]
const SPREAD_40: Array[float] = [-4.9, -2.4, 0.0, 2.4, 4.9]
const SHORT := 8.0          # how much further back than the detectors at a line reach a player is seen
const IDLE := 120.0         # seconds of free road that a player at a line may let go by before others go round
const FORGOTTEN := 120.0    # seconds at a red light after which a player is given a green in any case
const SHOWN := DROP + 60.0

## Its brake lights and blinkers, which change with what its driver does and not from one picture to the next.
func _light(c: Car) -> void:
	var turn := ""
	var off := false
	if not c.link.is_empty():
		off = c.link.has("off")
		turn = c.link.mv if not off else ""
	elif c.want >= 0:
		var l := lane(c.lane)
		if l.length - c.s < 55.0 and c.want < l.next.size():
			turn = l.next[c.want].mv
	c.lamps.g = 1.0 if (c.acc < -0.6 or c.v < 0.2) and not off else 0.0
	c.lamps.b = 1.0 if turn == "L" or c.trouble > 0.0 else 0.0
	c.lamps.a = 1.0 if turn == "R" or c.trouble > 0.0 else 0.0


const SUNK := 0.15                   # metres that a car has to be in a player's vehicle to count as stuck in it
const LET_GO := 3.0                  # and the seconds after which it no longer holds that vehicle

## The solid boxes go along with their cars here, in the steps of the physics, and no faster than a car drives. A slow
## picture has several steps to it. Moved all that way in one of them, a box strikes at many times the car's speed.
func _physics_process(delta: float) -> void:
	for i in _boxes.size():
		var bx := _boxes[i]
		var c: Car = bx.get_meta("car") if bx.has_meta("car") else null
		if c == null or bx.transform == _box_to[i]:
			continue
		if bx.collision_layer == 0:
			bx.transform = _box_to[i]     # it touches nothing yet
			_box_held[i] = 0.0
			continue
		var gap := bx.position.distance_to(_box_to[i].origin)
		var most := (c.v * 1.3 + 2.0) * delta
		var to := _box_to[i] if gap <= most else bx.transform.interpolate_with(_box_to[i], most / gap)
		# It never moves what a player drives: it stops short of that. Two bodies that overlap are put apart at one stroke.
		if not wheels.is_empty():
			var deep := _in_player(to, _shapes[i].size)
			if deep > 0.0 and deep >= _in_player(bx.transform, _shapes[i].size):
				# Its car has come to a stand half in that vehicle, and waits for it. Neither would ever get away from there,
				# so the box gives way until the two are clear of each other. One that only touches it stays solid.
				if c.v < 0.3 and _in_player(_box_to[i], _shapes[i].size) > SUNK:
					_box_held[i] += delta
					if _box_held[i] > LET_GO:
						bx.collision_layer = 0
						bx.transform = _box_to[i]
				continue
		_box_held[i] = 0.0
		bx.transform = to


## How deep a solid box is in what a player drives, seen from above, or nothing.
func _in_player(at: Transform3D, size: Vector3) -> float:
	var most := 0.0
	for i in range(0, wheels.size(), 2):
		var to := wheels[i] - at.origin
		if absf(to.y) > 4.0 or to.length_squared() > 400.0:
			continue
		var long := wheels[i + 1]
		var f := long.normalized()
		var side := Vector3(-f.z, 0, f.x) * (1.32 if long.length() > 4.5 else 1.15)
		var x := at.basis.x * size.x * 0.5
		var z := at.basis.z * size.z * 0.5
		var deep := INF
		for n: Vector3 in [f, side.normalized(), at.basis.x, at.basis.z]:
			deep = minf(deep, absf(long.dot(n)) + absf(side.dot(n)) + absf(x.dot(n)) + absf(z.dot(n)) + 0.03 - absf(to.dot(n)))
		most = maxf(most, deep)
	return most


func _draw(f: float) -> void:
	_part = f
	_view.begin(focus)
	var dark := GameState.night > 0.3 or GameState.mist > 0.2 or (signals and GameState.night > 0.05)
	# Those within 90 metres: how far, so that they can be put in order, and then where each stands.
	var order := PackedVector2Array()
	var near: Array[Car] = []
	var stand: Array[Transform3D] = []
	for c in cars:
		var p := c.old_pos.lerp(c.pos, f)
		var far := p.distance_squared_to(focus)
		# Round somebody else, or where nobody here could see it.
		if far > 8100.0 and (far > SHOWN * SHOWN or not _view.seen(p)):
			continue
		var at := Transform3D(Basis.looking_at(c.old_dir.lerp(c.dir, f), Vector3.UP), p)
		if c.lit != _steps:
			c.lit = _steps
			_light(c)
		c.lamps.r = 1.0 if dark else 0.0
		_view.add(c.kind, at, c.paint, c.lamps, c.wheels)
		if far < 8100.0:
			order.append(Vector2(far, near.size()))
			near.append(c)
			stand.append(at)
	_view.finish()
	order.sort()
	for i in _boxes.size():
		var bx := _boxes[i]
		if i < order.size() and order[i].x < 2500.0:
			var c := near[int(order[i].y)]
			var at := stand[int(order[i].y)]
			# Its size only when that changes: the physics makes the box anew each time.
			var size := Vector3(1.9 if c.length < 6.5 else 2.4, 1.5 if c.length < 6.5 else 2.8, c.length)
			var box: BoxShape3D = _shapes[i]
			if box.size != size:
				box.size = size
			var to := Transform3D(at.basis, at.origin + Vector3(0, 0.95, 0))
			# One that has just come from another car waits a moment, for the same reason.
			# There may be several pictures to one step of the physics: it waits for a step, not for a picture.
			if not bx.has_meta("car") or bx.get_meta("car") != c or bx.position.distance_squared_to(to.origin) > 36.0:
				bx.set_meta("car", c)
				bx.set_meta("since", Engine.get_physics_frames())
				bx.transform = to
			_box_to[i] = to
			var solid := Engine.get_physics_frames() > int(bx.get_meta("since", 0))
			if solid and bx.collision_layer == 0 and not wheels.is_empty() and _in_player(bx.transform, size) > 0.0:
				solid = false            # it would appear inside what a player drives
			bx.collision_layer = 2 if solid else 0
		else:
			if bx.collision_layer != 0 or bx.has_meta("car"):
				bx.collision_layer = 0
				bx.set_meta("car", null)
				bx.position = Vector3(0, -500.0 - i * 5.0, 0)
	for i in _beams.size():
		var l := _beams[i]
		l.visible = dark and i < order.size()
		if l.visible:
			var c := near[int(order[i].y)]
			var at := stand[int(order[i].y)]
			l.transform = Transform3D(at.basis * Basis(Vector3.RIGHT, -0.05), at.origin + Vector3(0, 0.7, 0) + c.dir * (c.length * 0.5 + 0.1))
