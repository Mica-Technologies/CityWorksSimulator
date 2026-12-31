class_name BucketZone
extends TowZone
## The cones round a truck that somebody works from, laid out by the street it stands in. It asks which lanes, and which
## ways across a junction, the truck and the work take, closes only those, and leads the others past: a lane moves over
## where there is room, drivers merge where there is a second lane, and where one lane is all that is left the two
## directions take turns. Every cone keeps half a ten-foot lane from the middle of each way that stays open.
##
## Nobody drives under the bucket either. Where it goes up over a lane that is open, or the boom reaches across one, all of it
## is laid out anew with that in mind: see `Truck._goes_over`. What it is not sent out over stays open.
##
## What cars do about it is in the traffic: `closed` for a lane, `laid` for a way that is shut or bent, and a FlagZone where
## two directions share a lane. Once it is laid nothing runs, but for the flaggers where there are any.

const HALF := 5.0 * ZonePlan.FT      # half a lane of ten feet, the least that may stay open
const LINE := HALF + 0.2             # from the middle of an open way to the middle of a cone beside it
const FREE := HALF + 0.08            # nothing is put down nearer to one than this
const TURNS := FREE + 0.2             # and to somebody who turns
const BODY := 1.4                    # and to the side of a bus on its way round a corner, from its middle
const LONG := 12.0                   # and how long it is
const WIDE := 3.3                    # and to a bus that swings out before it turns left
const NEED := LINE + 0.18            # and to the truck behind the cones
const APART := 3.0                   # between two ways side by side
const MOST := 4.7                    # nobody is led farther aside
const ASIDE := 0.45                  # from the truck to the cones round it, where nobody drives
const WORK := 1.9                    # round a hole that is part of the work
const BACK := 75.0                   # how much of a lane before the truck is looked at, and after it
const ON := 32.0
const ARM := 0.35                    # half the width of the boom, from above
const BUCKET := 0.75                 # and of the bucket, with somebody's arms and tools over the edge
const STEP := 1.0
const SLOW := 9.0                    # past the work, m/s
const ACROSS := 6.0                  # and round it in a junction
const PATIENCE := 25.0               # seconds until somebody who cannot get out from behind the cones is let go, unseen

## A lane, or a way across a junction, as a row of places a meter apart.
class Way:
	var key: Variant                 # the number of the lane, or the name of the link
	var link := {}
	var id := -1                     # of the lane
	var mv := ""
	var dir := 0                     # of a lane: which side of its street it is on
	var turn := false
	var length := 0.0
	var pts: PackedVector3Array      # all of it, before it is bent
	var cum: PackedFloat32Array
	var s := PackedFloat32Array()    # the part that is looked at
	var at := PackedVector2Array()
	var n := PackedVector2Array()    # to its right
	var y := PackedFloat32Array()
	var dx := PackedFloat32Array():  # how far to the right it is led
		set(v):
			dx = v
			_now.clear()
	var gap := 1e9                   # from the truck, as it runs without
	var where := 0                   # and there
	var open := true
	var swings := false              # into a lane that is shared: the FlagZone brings them over at its end, as `dx` has it

	var _now := PackedVector2Array() # as it is led
	var _box := Rect2()

	func spot(i: int) -> Vector2:
		return at[i] + n[i] * dx[i]

	func straight() -> void:
		var v := dx.duplicate()
		v.fill(0.0)
		dx = v

	## How far a place is from it as it is led now, or a great many where that is more than anybody asks for.
	func off(p: Vector2) -> float:
		if _now.is_empty():
			_box = Rect2(spot(0), Vector2.ZERO)
			for i in at.size():
				_now.append(spot(i))
				_box = _box.expand(_now[i])
			_box = _box.grow(6.0)
		if not _box.has_point(p):
			return 1e9
		var best := 1e18
		var k := 0
		for i in _now.size():
			var d := _now[i].distance_squared_to(p)
			if d < best:
				best = d
				k = i
		best = sqrt(best)
		if k > 0:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, _now[k - 1], _now[k]).distance_to(p))
		if k < _now.size() - 1:
			best = minf(best, Geometry2D.get_closest_point_to_segment(p, _now[k], _now[k + 1]).distance_to(p))
		return best

	## The same for the rest of it, before and after the part that is looked at.
	func beyond(p: Vector2) -> float:
		var best := 1e9
		for i in pts.size() - 1:
			if cum[i] < s[0] or cum[i + 1] > s[-1]:
				best = minf(best, Geometry2D.get_closest_point_to_segment(p, Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z)).distance_to(p))
		return best

	func bent() -> bool:
		for x in dx:
			if absf(x) > 0.03:
				return true
		return false


var truck: Truck
var ways := {}                       # key -> Way
var how := {}                        # what it came to: "shoulder", "shift", "lane", "turns", "flag", "middle", "tight", "left", "right", "ahead"
var cones: Array[Vector3] = []       # those that stand
var men: Array[ZoneFlagger] = []
var _waiting: Array[Vector3] = []    # for somebody to drive out of the way
var _boxes := []                     # what the work takes: [middle, way ahead, half its width, half its length]. The truck first, then what is up in the air
var _high: Array = []                # where the bucket is, or goes
var _below := false                  # and there is no way to keep everybody from under it
var _mouth := []                     # cones across where a lane begins: [place, height]
var _far := {}                       # lanes the other way that are given up for one that is led over the middle
var _round := []                     # and round: [middle, radius]
var _shuts := {}                     # lane -> from where
var _shares := false                 # two directions take turns
var _quiet := true                   # by themselves
var _node := -1                      # the junction it stands in
var _timer: Timer
var _secs := 0.0
var _tick := 0.0
var _stands := []


## `high` is where the bucket is or goes, and `had` where it was before and may go back to.
static func set_out(t: Truck, high := [], had := []) -> BucketZone:
	var z: BucketZone
	var tries := [had + high] if not had.is_empty() else []
	if not high.is_empty():
		tries.append(high)
	tries.append([])
	for places: Array in tries:
		z = BucketZone.new()
		z.truck = t
		z.world = t.world
		z.traffic = t.traffic
		z.top_level = true
		z._high = places
		t.add_child(z)
		z.global_transform = Transform3D(Basis.IDENTITY, t.global_position)
		z.set_process(false)
		z._plan_it()
		if not z.how.has("tight") or places.is_empty():
			break
		t.remove_child(z)
		z.free()
	z._below = z._high.is_empty() and not high.is_empty()
	z._high = had + high
	z._put_up()
	return z


## What it would come to if the truck stood there with the bucket at `high`: the worst of "", "turns", "flag", "ahead" and "tight".
static func trial(t: Truck, at: Vector3, ahead: Vector3, high: Vector3) -> String:
	var was := t.global_transform
	t.global_transform = Transform3D(Basis.looking_at(ahead, Vector3.UP), at)
	var z := BucketZone.new()
	z.truck = t
	z.world = t.world
	z.traffic = t.traffic
	z._high = [high]
	var mate := t.mate
	if t.mate_room.is_valid():
		t.mate = t.mate_room.call()
	z._plan_it()
	t.mate = mate
	t.global_transform = was
	var out := ""
	for k: String in ["tight", "ahead", "flag", "turns"]:
		if z.how.has(k):
			out = k
			break
	z.free()
	return out


# ---------------------------------------------------------------- what the work takes

func _plan_it() -> void:
	var f := -truck.global_basis.z
	var ahead := Vector2(f.x, f.z).normalized()
	var mid := _flat(truck.global_position)
	_boxes = [[mid + ahead * truck.mate / 2.0, ahead, truck.half_wide(), truck.half_long() + 0.35 + absf(truck.mate) / 2.0]]
	if truck.hole.is_finite() and mid.distance_to(_flat(truck.hole)) < 22.0:
		_round = [[_flat(truck.hole), WORK]]
	for p: Vector3 in _high:
		_boxes.append_array(_up(p))
	_find()
	var streets := {}
	for w: Way in ways.values():
		if w.link.is_empty() and w.gap < NEED:
			streets[traffic.lane(w.id).edge] = true
	for e: int in streets:
		_street(e)
	_junctions()
	_one_way()
	if how.is_empty():
		_beside()


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## What the boom and the bucket hang over while it is up there.
func _up(p: Vector3) -> Array:
	var a := _flat(truck.global_transform * Fleet.FOOT)
	var b := _flat(p)
	var on := (b - a).normalized() if a.distance_to(b) > 0.3 else Vector2(0, 1)
	return [[(a + b) / 2.0, on, ARM, a.distance_to(b) / 2.0], [b, on, BUCKET, BUCKET]]


## Whether nobody drives under the bucket there, as things are laid out now, or it is known that it cannot be helped.
func keeps_clear(p: Vector3) -> bool:
	if how.has("tight") or _high.any(func(q: Vector3) -> bool: return _flat(q).distance_to(_flat(p)) < 1.0):
		return true
	var up := _up(p)
	var mid := _flat(truck.global_position)
	for w: Way in ways.values():
		if not w.open:
			continue
		for i in w.at.size():
			var q := w.spot(i)
			if absf(q.x - mid.x) < 18.0 and absf(q.y - mid.y) < 18.0 and _off_from(q, up) < HALF and not (w.turn and w.s[i] < traffic.lane(w.id).starts):
				return false
	return true


## How far a place is from the truck and the work.
func gap(p: Vector2) -> float:
	var out := _off_from(p, _boxes)
	for b: Array in _round:
		out = minf(out, p.distance_to(b[0]) - float(b[1]))
	return out


## The same for what stands on the street: a cone may well stand under the boom.
func _low(p: Vector2) -> float:
	var out := _off_from(p, _boxes.slice(0, 1))
	for b: Array in _round:
		out = minf(out, p.distance_to(b[0]) - float(b[1]))
	return out


static func _off_from(p: Vector2, boxes: Array) -> float:
	var out := 1e9
	for b: Array in boxes:
		var to: Vector2 = p - b[0]
		var x: float = absf(to.cross(b[1])) - float(b[2])
		var z: float = absf(to.dot(b[1])) - float(b[3])
		out = minf(out, Vector2(maxf(x, 0.0), maxf(z, 0.0)).length() if x > 0.0 or z > 0.0 else maxf(x, z))
	return out


## The lanes and the ways across junctions that run near.
func _find() -> void:
	var here := truck.global_position
	var mid := _flat(here)
	var k := Vector2i(floori(here.x / 200.0), floori(here.z / 200.0))
	var edges := {}
	for x in range(-1, 2):
		for z in range(-1, 2):
			for e: int in traffic._edges_at.get(k + Vector2i(x, z), []):
				edges[e] = true
	var nodes := {}
	for e: int in edges:
		var d: Dictionary = traffic.net.edges[e]
		if absf(TrashRoute.beside(d, mid)[1]) > 45.0:
			continue
		for side_ in 2:
			for id: int in traffic._of_edge.get(e * 2 + side_, []):
				var l := traffic.lane(id)
				var s := FlagZone.along(l, here)
				var p: Vector3 = Traffic.along(l.pts, l.cum, s)[0]
				if absf(p.y - here.y) > 3.5 or _flat(p).distance_to(mid) > 45.0:
					continue
				var w := Way.new()
				w.key = id
				w.id = id
				w.dir = 1 if side_ == 0 else -1
				w.turn = traffic.net.lanes[id].turn
				w.pts = l.pts
				w.cum = l.cum
				w.length = l.length
				_sample(w, maxf(0.0, s - BACK), minf(l.length, s + ON))
				# A turn lane is only one from where it leaves the lane beside it.
				if w.turn and l.starts > s + ON:
					continue
				ways[id] = w
				nodes[l.to] = true
				nodes[traffic._begins(l)] = true
	for n: int in nodes:
		var p: Array = traffic.net.nodes[n].p
		if Vector2(p[0], p[2]).distance_to(mid) > 70.0 or absf(float(p[1]) - here.y) > 4.0:
			continue
		for id: int in traffic._into.get(n, []):
			for q: Dictionary in traffic.lane(id).next:
				var w := Way.new()
				w.key = q.id
				w.link = q
				w.mv = q.mv
				w.pts = q.pts
				w.cum = q.cum
				w.length = q.length
				if w.length < 1.0:
					continue
				_sample(w, 0.0, w.length)
				ways[w.key] = w


func _sample(w: Way, a: float, b: float) -> void:
	var n := maxi(2, ceili((b - a) / STEP) + 1)
	for i in n:
		var s := lerpf(a, b, i / float(n - 1))
		var q: Array = Traffic.along(w.pts, w.cum, s)
		var d := _flat(q[1]).normalized()
		w.s.append(s)
		w.at.append(_flat(q[0]))
		w.n.append(Vector2(-d.y, d.x))
		w.y.append(q[0].y)
		var g := gap(w.at[i])
		if g < w.gap and not (w.turn and s < traffic.lane(w.id).starts):
			w.gap = g
			w.where = i
	var none := PackedFloat32Array()
	none.resize(n)
	w.dx = none
	# Where a line bends at a point, its two sides turn there at once: a little rounder, or what is led along it folds.
	for k in 2:
		var was := w.n.duplicate()
		for i in range(1, n - 1):
			w.n[i] = (was[i - 1] + was[i] * 2.0 + was[i + 1]).normalized()


# ---------------------------------------------------------------- leading a way aside

## How far aside each place of a way has to go so that `far.call(place)` is at least `need`, with a slant before and after.
## `d` is 1 for its right. Empty when it cannot be.
func _aside(w: Way, d: int, far: Callable, need: float, into: float, out: float) -> PackedFloat32Array:
	var n := w.s.size()
	var f := PackedFloat32Array()
	f.resize(n)
	var most := 0.0
	for i in n:
		var x := w.dx[i] * d
		var from := x
		if w.turn and w.s[i] < traffic.lane(w.id).starts:
			f[i] = x
			continue
		while true:
			var short: float = need - far.call(w.at[i] + w.n[i] * d * x)
			if short <= 0.0:
				break
			x += maxf(0.1, short)
			if x > MOST:
				return PackedFloat32Array()
		f[i] = x if x > from else from
		most = maxf(most, x)
	if most < 0.03:
		return w.dx.duplicate()
	# As far over as that a little before it, too, and then back.
	var wide := f.duplicate()
	for i in n:
		for k in range(maxi(0, i - 2), mini(n, i + 3)):
			wide[i] = maxf(wide[i], f[k])
	var step := w.s[1] - w.s[0]
	for i in range(n - 2, -1, -1):
		wide[i] = maxf(wide[i], wide[i + 1] - most / into * step)
	for i in range(1, n):
		wide[i] = maxf(wide[i], wide[i - 1] - most / out * step)
	# Rounded off where it begins and ends.
	for turn in 2:
		var was := wide.duplicate()
		for i in range(1, n - 1):
			wide[i] = maxf(f[i], (was[maxi(0, i - 2)] + was[i - 1] + was[i] + was[i + 1] + was[mini(n - 1, i + 2)]) / 5.0)
	for i in n:
		wide[i] *= d
	return wide


## Half the width of the street that cars may use, on each side of its middle.
func _edge_of(e: Dictionary, side_: float) -> float:
	var out := WorkZone.about_(e) - (2.4 if e.cls in ["main", "core", "side"] else 0.0)
	for w: Way in ways.values():
		if w.link.is_empty() and w.dir == int(side_) and is_same(traffic.net.edges[traffic.lane(w.id).edge], e):
			out = maxf(out, absf(TrashRoute.beside(e, w.at[w.where])[1]) + HALF + 0.1)
	return out


## Leads the lane `w` past the truck, and those beside it out of its way. Gives {way: dx} or {} when there is no room.
func _lead(w: Way, among: Array, far: Callable, need: float, deep := 0) -> Dictionary:
	if deep > 3:
		return {}
	var to: Vector2 = _boxes[0][0] - w.at[w.where]
	if not _round.is_empty() and gap(w.at[w.where]) > _round_gap(w.at[w.where]) - 0.01:
		to = _round[0][0] - w.at[w.where]
	var right := to.dot(w.n[w.where])
	for d: int in ([-1] if right > 0.7 else ([1] if right < -0.7 else [-1, 1])) if deep == 0 else ([-1, 1]):
		for slant: float in [1.0, 0.6, 0.35]:
			var e: Dictionary = traffic.net.edges[traffic.lane(w.id).edge]
			var mph := int(e.mph)
			var full := maxf(8.0, ZonePlan.taper(2.0, mph) * 0.5 * slant)
			var dx := _aside(w, d, far, need, full, maxf(7.0, full * 0.5))
			if dx.is_empty():
				break
			var had := w.dx
			w.dx = dx
			var out := _clear(w, d, e, among, far, deep)
			w.dx = had
			if not out.is_empty():
				out[w] = dx
				return out
	return {}


func _round_gap(p: Vector2) -> float:
	return p.distance_to(_round[0][0]) - float(_round[0][1])


## Whether a lane that has been led aside keeps to the pavement and off the others, who move over in their turn.
func _clear(w: Way, d: int, e: Dictionary, among: Array, _far: Callable, deep: int) -> Dictionary:
	var out := {}
	var l := traffic.lane(w.id)
	# It begins and ends where it did, unless it is at a junction there.
	if absf(w.dx[0]) > 0.05 and w.s[0] > 0.5 or absf(w.dx[-1]) > 0.05 and w.s[-1] < l.length - 0.5:
		return {}
	var mine := float(w.dir)
	var edge_ := {1.0: _edge_of(e, 1.0), -1.0: _edge_of(e, -1.0)}
	for i in w.s.size():
		if absf(w.dx[i]) < 0.03:
			continue
		var x: float = TrashRoute.beside(e, w.spot(i))[1]
		if absf(x) > float(edge_[1.0 if x > 0.0 else -1.0]) - HALF + 0.12 and w.dx[i] * d > 0.05 and absf(x) > absf(float(TrashRoute.beside(e, w.at[i])[1])):
			return {}
		if e.has("median") and x * mine < float(e.median) / 2.0 + HALF - 0.1:
			return {}
	for o: Way in among:
		if o == w or not o.open:
			continue
		# Where they ran closer than that before, as where a turn lane begins, they may again.
		var hit := false
		for i in range(0, w.s.size(), 2):
			if absf(w.dx[i]) < 0.03 or o.turn and o.off(w.at[i]) < 1.5:
				continue
			var now := o.off(w.spot(i))
			if now < APART - 0.05 and now < o.off(w.at[i]) - 0.05:
				hit = true
				break
		if hit:
			if o.gap < NEED:
				return {}
			var more := _lead(o, among, func(p: Vector2) -> float: return w.off(p), APART, deep + 1)
			if more.is_empty():
				return {}
			out.merge(more)
	out[w] = w.dx
	return out


# ---------------------------------------------------------------- a street

func _street(index_: int) -> void:
	var e: Dictionary = traffic.net.edges[index_]
	var all: Array = ways.values().filter(func(w: Way) -> bool: return w.link.is_empty() and traffic.lane(w.id).edge == index_)
	var shut: Array[Way] = []
	for turn in 8:
		# Those in its way move over, if they can.
		var room := true
		for w: Way in all:
			w.straight()
		for w: Way in all:
			if not w.open or w.gap >= NEED:
				continue
			var led := _lead(w, all, gap, NEED)
			if led.is_empty():
				room = false
				break
			for q: Way in led:
				q.dx = led[q]
		if room:
			break
		for w: Way in all:
			w.straight()
		var next := _give_up(all)
		if next == null:
			if _by_turns(index_, e, all):
				for w in shut:
					_shuts[w.id] = 4.0
				_mark_far(all)
				return
			for w in shut:
				w.open = true
				_far.erase(w.id)
			how.tight = true
			return
		next.open = false
		shut.append(next)
	for w in shut:
		var l := traffic.lane(w.id)
		if w.turn:
			how.left = how.get("left", false) or l.is_left
		else:
			how.lane = true
		# Beside a lane that has moved over into it there is nothing left to close with cones.
		_shuts[w.id] = 4.0
	_mark_far(all)
	if all.any(func(w: Way) -> bool: return w.open and w.bent()):
		how.shift = true


## From where to where the lanes the other way are driven in by those who are led over the middle.
func _mark_far(all: Array) -> void:
	for w: Way in all:
		if not _far.has(w.id):
			continue
		var out := Vector2(1e9, -1e9)
		for i in w.s.size():
			if all.any(func(o: Way) -> bool: return o.open and o.dir != w.dir and o.bent() and o.off(w.at[i]) < APART):
				out = Vector2(minf(out.x, w.s[i]), maxf(out.y, w.s[i]))
		_far[w.id] = out if out.x < 1e8 else _reach_of(w)


## The next lane to do without: one that the truck stands in where there is another that way, or a turn lane.
func _give_up(all: Array) -> Way:
	var out: Way = null
	for pass_ in 3:
		for w: Way in all:
			if not w.open or pass_ < 2 and w.gap >= NEED or pass_ == 0 and not w.turn or pass_ == 2 and not w.turn:
				continue
			if pass_ == 1 and not all.any(func(o: Way) -> bool: return o != w and o.open and not o.turn and o.dir == w.dir and not traffic.bus_lanes.has(o.id)):
				continue
			if pass_ == 2 and not all.any(func(o: Way) -> bool: return o.open and not o.turn and o.dir == w.dir and o.gap < NEED):
				continue
			if out == null or w.gap < out.gap:
				out = w
		if out:
			return out
	# The last lane this way is led over the middle, where those who come the other way have a lane to spare.
	var last: Array = all.filter(func(w: Way) -> bool: return w.open and not w.turn and w.gap < NEED)
	if last.is_empty() or traffic.net.edges[traffic.lane(last[0].id).edge].has("median"):
		return null
	for w: Way in all:
		if w.open and not w.turn and w.dir != last[0].dir and not traffic.bus_lanes.has(w.id) and all.any(func(o: Way) -> bool: return o != w and o.open and not o.turn and o.dir == w.dir) and (out == null or w.at[w.where].distance_to(last[0].at[last[0].where]) < out.at[out.where].distance_to(last[0].at[last[0].where])):
			out = w
	if out:
		_far[out.id] = Vector2.ZERO
	return out


## One lane is left for both directions: they take turns, by themselves on a quiet street and with flaggers on others.
func _by_turns(index_: int, e: Dictionary, all: Array) -> bool:
	var mine: Array = all.filter(func(w: Way) -> bool: return w.open and not w.turn)
	if mine.size() != 2 or mine[0].dir == mine[1].dir or e.has("median"):
		return false
	var w: Way = mine[0] if mine[0].gap < mine[1].gap else mine[1]
	var lo := 1e9
	var a := 1e9
	var b := -1e9
	for q: Vector2 in _corners():
		var at := TrashRoute.beside(e, q)
		lo = minf(lo, float(at[1]) * w.dir)
		a = minf(a, at[0])
		b = maxf(b, at[0])
	side = float(w.dir)
	kerb = _edge_of(e, side)
	var line := lo - NEED + LINE
	if line - LINE < -_edge_of(e, -side) + HALF - 0.12:
		return false
	index = index_
	edge = e
	many = false
	middle = line + CLEAR - LINE                 # `_rule` leads them CLEAR from it
	from = a if side > 0.0 else b
	to = b if side > 0.0 else a
	var room := (from if side > 0.0 else float(e.len) - from) - 1.0
	var slant := clampf(room - 8.0, 3.0, ZonePlan.TWO_WAY)
	marks = [{"kind": "cone", "at": WorkZone.spot(world, e, from - side * slant, 0.0), "node": null}]
	_quiet = ZonePlan.two_way(e, absf(to - from)) == "yield"
	# It asks the traffic which lanes are open, and none is closed yet.
	var only: Array[int] = []
	for id: int in traffic._of_edge.get(index_ * 2, []) + traffic._of_edge.get(index_ * 2 + 1, []):
		if id != mine[0].id and id != mine[1].id and not traffic.closed.has(id):
			traffic.closed[id] = 4.0
			only.append(id)
	_next = _rule()
	for id in only:
		traffic.closed.erase(id)
	if _next == null:
		index = -1
		marks = []
		return false
	marks = []
	for o: Way in all:
		if o.turn and (o.dir == w.dir or o.gap < NEED):
			o.open = false
			_shuts[o.id] = 4.0
			if _next.rules[1].pocket == o.id:
				_next.rules[1].pocket = -1
	# Here they drive as the rule says: for the cones it is a way like any other.
	for i in 2:
		var r := _next.rules[i]
		var q: Way = ways[r.lane]
		var dx := PackedFloat32Array()
		for k in q.s.size():
			dx.append(r.lat * smoothstep(r.a, r.a + 8.0, q.s[k]) * (1.0 - smoothstep(r.b, r.b + 8.0, q.s[k])) if r.a > 0.0 else r.lat * (1.0 - smoothstep(r.b, r.b + 8.0, q.s[k])))
		q.dx = dx
	_shares = true
	how["turns" if _quiet else "flag"] = true
	return true


## A lane in which the two directions take turns: how cars drive there is up to the FlagZone.
func _by_rule(w: Way) -> bool:
	return _shares and w.id >= 0 and traffic.lane(w.id).edge == index


func _rule() -> FlagZone:
	var f := super()
	if f and not _quiet and f.rules[0].flagged:
		for r in f.rules:
			r.turns = false
			r.stop = true
	return f


## The outline of what the work takes.
func _corners() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for b: Array in _boxes:
		var side_: Vector2 = Vector2(-b[1].y, b[1].x)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				out.append(b[0] + side_ * x * float(b[2]) + b[1] * z * float(b[3]))
	for b: Array in _round:
		for i in 8:
			out.append(b[0] + Vector2.from_angle(TAU * i / 8.0) * float(b[1]))
	return out


## A lane past the junction that nobody can turn or drive into any more is closed at its mouth. Where it was to be shared there
## is nothing to share then.
func _one_way() -> void:
	for w: Way in ways.values():
		if not w.open or w.turn or not w.link.is_empty() or w.s[0] > 0.5 or w.gap >= NEED or w.s[w.where] > 25.0:
			continue
		var into: Array = ways.values().filter(func(q: Way) -> bool: return not q.link.is_empty() and int(q.link.to) == w.id)
		if into.is_empty() or into.any(func(q: Way) -> bool: return q.open):
			continue
		if _by_rule(w):
			if w.id != _next.rules[0].lane:
				continue
			for r in _next.rules:
				ways[r.lane].straight()
			_next = null
			_shares = false
			how.erase("flag")
			how.erase("turns")
		w.straight()
		w.open = false
		_shuts[w.id] = 4.0
		how.lane = true
		for x: float in [-1.2, 0.0, 1.2]:
			_mouth.append([w.at[mini(1, w.at.size() - 1)] + w.n[0] * x, w.y[0]])


# ---------------------------------------------------------------- a junction

func _junctions() -> void:
	var nodes := {}
	for w: Way in ways.values():
		if not w.link.is_empty():
			if not nodes.has(w.link.node):
				nodes[w.link.node] = []
			nodes[w.link.node].append(w)
	for n: int in nodes:
		_junction(n, nodes[n])


func _junction(n: int, all: Array) -> void:
	var hit := all.any(func(w: Way) -> bool: return w.gap < NEED)
	var ends := {}
	for w: Way in all:
		var a: Way = ways.get(int(w.link.from))
		var b: Way = ways.get(int(w.link.to))
		if a and not a.open and w.gap < NEED or b and not b.open and _starts_shut(b):
			w.open = false
			hit = true
		# It takes up where the lane before it was led to, and leaves where the next one is.
		# Into a lane that is shared they swing out by the rule, at the end of the way across.
		ends[w] = Vector2(a.dx[-1] if a and a.open and not _by_rule(a) else 0.0, b.dx[0] if b and b.open and not _by_rule(b) else 0.0)
		if ends[w] != Vector2.ZERO:
			hit = true
		if w.open and w.gap < NEED and b and b.open and _by_rule(b) and absf(b.dx[0]) > 0.3:
			w.swings = true
			var dx := PackedFloat32Array()
			for s in w.s:
				dx.append(b.dx[0] * (1.0 - smoothstep(1.0, 9.0, w.length - s)))
			w.dx = dx
	if not hit:
		return
	Streets.road(traffic.net, n, Vector3(traffic.net.nodes[n].p[0], 0, traffic.net.nodes[n].p[2]))
	var asked := all.filter(func(w: Way) -> bool: return w.open)
	# Straight on comes first. Turns that the truck is in the way of are given up, unless they are all there is.
	var order := {"T": 0, "R": 1, "L": 2}
	asked.sort_custom(func(p: Way, q: Way) -> bool: return order.get(p.mv, 3) < order.get(q.mv, 3))
	var late: Array[Way] = []
	for w: Way in asked:
		if ends[w] != Vector2.ZERO:
			_join(w, ends[w])
		if _tightest(w) >= NEED:
			continue
		if w.swings or w.mv != "T" or not _round_it(w, all):
			w.open = false
			w.straight()
			if not w.swings:
				late.append(w)
	for w in late:
		# Now that some are out of the way there may be room after all: for one straight on from each street, and for a turn out
		# of a lane that has nothing else.
		var e := traffic.lane(w.link.from).edge
		if not all.any(func(o: Way) -> bool: return o.open and (o.link.from == w.link.from if w.mv != "T" else o.mv == "T" and traffic.lane(o.link.from).edge == e)):
			w.open = true
			if ends[w] != Vector2.ZERO:
				_join(w, ends[w])
			if not _round_it(w, all) and not _makes_room(w, all):
				w.open = false
				w.straight()
	# A lane that leads nowhere any more is closed, and whoever is in it goes over to the one beside it.
	var by := {}
	for w: Way in all:
		var id := int(w.link.from)
		if not by.has(id):
			by[id] = []
		by[id].append(w)
	var streets := {}
	for id: int in by:
		var way: Way = ways.get(id)
		if way == null:
			continue
		var e := traffic.lane(id).edge
		var on: bool = way.open and by[id].any(func(w: Way) -> bool: return w.open)
		streets[e] = streets.get(e, false) or on
		if way.open and not on:
			way.open = false
			_shuts[id] = maxf(4.0, traffic.lane(id).length - 45.0)
	if streets.values().any(func(on: bool) -> bool: return not on):
		# One of the streets has no way on at all. Then nothing is closed, and drivers find their own way round the truck.
		for w: Way in all:
			w.open = true
			w.swings = false
			w.straight()
			if by.has(int(w.link.from)) and _shuts.get(int(w.link.from), 0.0) > 4.0:
				_shuts.erase(int(w.link.from))
				ways[int(w.link.from)].open = true
		for w: Way in all:
			if ends[w] != Vector2.ZERO:
				_join(w, ends[w])
		how.tight = true
		return
	if all.any(func(w: Way) -> bool: return w.gap < NEED):
		_node = n
		how.middle = true
	if all.any(func(w: Way) -> bool: return not w.open and w.mv == "L"):
		how.left = true
	if all.any(func(w: Way) -> bool: return not w.open and w.mv == "R"):
		how.right = true
	# Whoever wanted to go straight on from there has to turn.
	for w: Way in all:
		if w.mv == "T" and not w.open:
			var e := traffic.lane(w.link.from).edge
			if not all.any(func(o: Way) -> bool: return o.mv == "T" and o.open and traffic.lane(o.link.from).edge == e):
				how.ahead = true


## Another way straight on beside it is given up for it, where a second one goes on from that street too.
func _makes_room(w: Way, all: Array) -> bool:
	if w.mv != "T":
		return false
	for o: Way in all:
		if o == w or not o.open or o.mv != "T" or absf(o.n[0].dot(w.n[0])) < 0.7:
			continue
		var e := traffic.lane(o.link.from).edge
		if not all.any(func(q: Way) -> bool: return q != o and q.open and q.mv == "T" and traffic.lane(q.link.from).edge == e):
			continue
		o.open = false
		if _round_it(w, all):
			return true
		o.open = true
	return false


func _tightest(w: Way) -> float:
	var out := 1e9
	for i in w.s.size():
		out = minf(out, gap(w.spot(i)))
	return out


## Whether nobody can turn or drive into a lane any more, because it is closed right behind the corner.
func _starts_shut(b: Way) -> bool:
	return b.s[0] < 0.5 and (b.s[b.where] - 12.0 < 20.0)


## A way across that begins and ends beside where it did.
func _join(w: Way, ends: Vector2) -> void:
	var dx := PackedFloat32Array()
	for i in w.s.size():
		var a := clampf(1.0 - w.s[i] / maxf(6.0, minf(w.length * 0.8, absf(ends.x) * 6.0)), 0.0, 1.0)
		var b := clampf(1.0 - (w.length - w.s[i]) / maxf(6.0, minf(w.length * 0.8, absf(ends.y) * 6.0)), 0.0, 1.0)
		dx.append(ends.x * a * a * (3.0 - 2.0 * a) + ends.y * b * b * (3.0 - 2.0 * b))
	w.dx = dx


## Leads a way across the junction round the truck, on the pavement and clear of those who drive at the same time.
func _round_it(w: Way, all: Array) -> bool:
	var to: Vector2 = _boxes[0][0] - w.at[w.where]
	var right := to.dot(w.n[w.where])
	var had := w.dx
	var ring: PackedVector3Array = PackedVector3Array()
	var lines: Streets = traffic.net.get("lines")
	if lines:
		ring = lines._roads.get(w.link.node, PackedVector3Array())
	for d: int in [-1, 1] if right > 0.0 else [1, -1]:
		var most := 0.0
		var dx := _aside(w, d, gap, NEED, maxf(6.0, w.s[w.where] * 0.85), maxf(6.0, (w.length - w.s[w.where]) * 0.85))
		if dx.is_empty():
			continue
		# To the line where it was, or where the next lane begins.
		for i in w.s.size():
			var k := minf(1.0, minf(w.s[i], w.length - w.s[i]) / 2.5)
			dx[i] = lerpf(had[i], dx[i], k * k * (3.0 - 2.0 * k))
		w.dx = dx
		var ok := _tightest(w) > NEED - 0.12
		for i in w.s.size():
			most = maxf(most, absf(dx[i] - had[i]))
			if not ok:
				break
			if not ring.is_empty() and absf(dx[i]) > 0.1:
				var e := Streets._edge(traffic.net, w.link.node, ring, w.spot(i))
				ok = e.is_empty() or e[1] > 1.3 and _inside(ring, w.spot(i))
			# No steeper than somebody can steer.
			if i > 0 and absf(dx[i] - dx[i - 1]) > 0.62 * (w.s[i] - w.s[i - 1]):
				ok = false
		for o: Way in all:
			if not ok:
				break
			if o == w or not o.open or o.mv != "T" or w.mv != "T" or absf(o.n[0].dot(w.n[0])) < 0.7:
				continue
			for i in range(0, w.s.size(), 2):
				var now := o.off(w.spot(i))
				if now < APART - 0.15 and now < o.off(w.at[i]) - 0.05:
					ok = false
					break
		if ok:
			return true
		w.dx = had
	return false


static func _inside(ring: PackedVector3Array, p: Vector2) -> bool:
	var l := PackedVector2Array()
	for i in range(1, ring.size()):
		l.append(_flat(ring[i]))
	return Geometry2D.is_point_in_polygon(p, l)


# ---------------------------------------------------------------- the cones

## A crosswalk that the truck or the work stands in is closed as the zone trade closes a sidewalk: a barricade at both ends, and
## people take another one.
func _crossings() -> void:
	var near := []                       # [where, its name, its crosswalks]
	for s: SignalSite in traffic.signals.sites:
		near.append([s.at, s.d.id, s.d.crosswalks])
	for w in traffic.crosswalks():
		near.append([w.at, "block %d" % w.id, [w.d.walk]])
	for s: Array in near:
		if _flat(s[0]).distance_to(_boxes[0][0]) > 60.0 or absf(s[0].y - truck.global_position.y) > 6.0:
			continue
		for c: Dictionary in s[2]:
			var a := Vector3(c.a[0], c.a[1], c.a[2])
			var b := Vector3(c.b[0], c.b[1], c.b[2])
			var n := ceili(a.distance_to(b) * 2.0)
			if not range(n + 1).any(func(i: int) -> bool: return gap(_flat(a.lerp(b, i / float(n)))) < 0.6):
				continue
			var k := "%d %s %d" % [get_instance_id(), s[1], int(c.get("phase", 0))] + str(c.a)
			traffic.walks[k] = [a, b, 0.3, c]
			_walks.append(k)
			for q: Array in [[a, b], [b, a]]:
				var f := Vector3(q[1].x - q[0].x, 0, q[1].z - q[0].z).normalized()
				var at: Vector3 = q[0] - f * 0.35
				if _low(_flat(at)) < 0.5:
					continue
				at.y = world.ground(at, at.y, at.y + 2.0)
				var gate := ZoneModels.thing("walk")
				add_child(gate)
				gate.global_transform = Transform3D(Basis.looking_at(-f, Vector3.UP), at)


var _walks := []
var _put: Array[Vector3] = []
var _swept := []                     # [box round it, from, to, from, to ...]

## Puts one down there, or up to a meter nearer to the truck where that is out of everybody's way.
func _cone(p: Vector2, y: float, near := 1.2) -> void:
	var to: Vector2 = (_boxes[0][0] - p).normalized()
	for k in 4:
		var at := p + to * k * 0.33
		if _low(at) < 0.12 or _round.any(func(b: Array) -> bool: return at.distance_to(b[0]) < 2.0) or _put.any(func(q: Vector3) -> bool: return Vector2(q.x - at.x, q.z - at.y).length() < near):
			return
		if _clear_of_all(at):
			_put.append(Vector3(at.x, y, at.y))
			return


func _clear_of_all(p: Vector2) -> bool:
	for w: Way in ways.values():
		# Whoever turns takes the corner with the back wheels nearer in.
		if w.open and (w.off(p) < (FREE if w.mv in ["", "T"] else TURNS) or w.beyond(p) < FREE):
			return false
	for l: Array in _swept:
		if not l[0].has_point(p):
			continue
		var pts: PackedVector2Array = l[1]
		for i in range(0, pts.size() - 1, 2):
			if absf(pts[i].x - p.x) < LONG + 2.0 and absf(pts[i].y - p.y) < LONG + 2.0 and Geometry2D.get_closest_point_to_segment(p, pts[i], pts[i + 1]).distance_to(p) < BODY:
				return false
	return true


## What a bus or a truck takes where it is led past, and as it comes through the junction from one lane into another: it
## lies across the bends, and more so where two lanes do not meet. Each line is its middle, from end to end, for every
## meter of the way.
func _sweep() -> void:
	for w: Way in ways.values():
		if not w.open or w.link.is_empty() and not w.bent():
			continue
		var on := PackedVector2Array()
		var a: Way = ways.get(int(w.link.from)) if not w.link.is_empty() else null
		var b: Way = ways.get(int(w.link.to)) if not w.link.is_empty() else null
		if a:
			for i in a.s.size():
				if a.s[i] > a.length - 2.0 * LONG:
					on.append(a.spot(i))
		for i in w.s.size():
			on.append(w.spot(i))
		if b:
			for i in b.s.size():
				if b.s[i] < 2.0 * LONG:
					on.append(b.spot(i))
		var out := PackedVector2Array()
		var box := Rect2(on[0], Vector2.ZERO)
		var d := (on[1] - on[0]).normalized()
		var front := on[0] - d * LONG * 0.18
		var back := front - d * LONG * 0.58
		for i in range(1, on.size()):
			# The front wheels follow the nose and the back wheels are drawn along, as Traffic has it.
			front = on[i] + (front - on[i]).normalized() * LONG * 0.18
			back = front + (back - front).normalized() * LONG * 0.58
			d = (front - back).normalized()
			var mid := front - d * LONG * 0.32
			out.append(mid - d * LONG * 0.5)
			out.append(mid + d * LONG * 0.5)
			box = box.expand(out[-1]).expand(out[-2])
		_swept.append([box.grow(BODY), out])


## A row beside a way that is led past, on the side of the truck.
func _along(w: Way, d: float, a: float, b: float, apart: float) -> void:
	var last := -1e9
	for i in w.s.size():
		if w.s[i] >= a and w.s[i] <= b and w.s[i] - last >= apart:
			last = w.s[i]
			_cone(w.spot(i) + w.n[i] * d * LINE, w.y[i])


## Which side of a way the truck is on: 1 for the right.
func _side_of(w: Way) -> float:
	var to: Vector2 = _boxes[0][0] - w.spot(w.where)
	return 1.0 if to.dot(w.n[w.where]) > 0.0 else -1.0


## From where to where along a way the work lies.
func _reach_of(w: Way) -> Vector2:
	var out := Vector2(1e9, -1e9)
	for q in _corners():
		var best := 1e9
		var s := 0.0
		for i in w.s.size():
			var d := w.at[i].distance_squared_to(q)
			if d < best:
				best = d
				s = w.s[i]
		out = Vector2(minf(out.x, s), maxf(out.y, s))
	return out


## The truck stands clear of every lane: a short slant from the curb, and a row along the lane beside it.
func _beside() -> void:
	how.shoulder = true
	var w: Way = null
	for q: Way in ways.values():
		if q.link.is_empty() and not q.turn and (w == null or q.gap < w.gap):
			w = q
	if w == null or w.gap > 6.0 or ways.values().any(func(q: Way) -> bool: return not q.link.is_empty() and q.gap < w.gap):
		# In the middle of a wide junction, and yet in nobody's way.
		how.erase("shoulder")
		how.middle = true
		return
	var r := _reach_of(w)
	var d := _side_of(w)
	var long := ZonePlan.taper(2.0, int(traffic.net.edges[traffic.lane(w.id).edge].mph)) / 3.0
	_slant(w, r.x - 3.0 - long, r.x - 3.0, func(_i: int) -> float: return d * (LINE + 2.0), func(_i: int) -> float: return d * LINE, 4.0)
	_along(w, d, r.x - 3.0, r.y + 2.0, 4.0)


## Cones from one side of a lane over to the other. `x0` and `x1` give the sides, from the middle of the lane at each place.
func _slant(w: Way, a: float, b: float, x0: Callable, x1: Callable, apart: float) -> void:
	var n := maxi(2, ceili((b - a) / apart))
	for k in n + 1:
		var s := lerpf(a, b, k / float(n))
		if s < 1.0 or s > w.length - 1.0:
			continue
		var i := clampi(roundi((s - w.s[0]) / (w.s[1] - w.s[0])), 0, w.s.size() - 1)
		var p := w.at[i]
		var y := w.y[i]
		var n_ := w.n[i]
		if absf(w.s[i] - s) > 2.0:
			var q: Array = Traffic.along(w.pts, w.cum, s)          # before the part that is looked at
			var f := _flat(q[1]).normalized()
			p = _flat(q[0])
			y = q[0].y
			n_ = Vector2(-f.y, f.x)
		_cone(p + n_ * lerpf(x0.call(i), x1.call(i), k / float(n)), y)


## The nearest open way beside a lane on one side, as far from it as at that place, or 0.
func _next_to(w: Way, d: float, i: int) -> float:
	var best := 0.0
	for o: Way in ways.values():
		if o == w or not o.open or not o.link.is_empty() or traffic.lane(o.id).edge != traffic.lane(w.id).edge:
			continue
		for k in range(0, o.s.size()):
			var to := o.spot(k) - w.at[i]
			if absf(to.cross(w.n[i])) < 0.6:
				var x := to.dot(w.n[i]) * d
				if x > 0.5 and x < 5.5 and (best == 0.0 or x < best):
					best = x
	return best


func _close_lane(w: Way) -> void:
	var l := traffic.lane(w.id)
	var mph := int(traffic.net.edges[l.edge].mph)
	var at_line: bool = _shuts[w.id] > 4.0 and w.gap >= NEED      # nothing stands in it, but it leads nowhere
	var r: Vector2 = _far[w.id] if _far.has(w.id) else Vector2(w.length - 10.0, w.length - 1.0) if at_line else _reach_of(w)
	var full := r.x - 3.0
	# Whoever comes round the corner into it needs room to get over. The manual lets a taper be shorter that close to a crossing.
	var first := (l.starts if w.turn else 0.0) + 6.0
	if _starts_shut(w):
		first = minf(first, 6.0)
	elif first < 24.0:
		first = maxf(first, minf(24.0, full - 10.0))
	var long := minf(ZonePlan.taper(12.0 * ZonePlan.FT, mph) * (0.5 if w.turn else 1.0), maxf(3.0, full - first))
	_shuts[w.id] = maxf(4.0, full - long - 5.0)
	# Over to the side where there is a lane to go to.
	var i := w.where if not at_line else w.s.size() - 1
	var d := -1.0
	var left := _next_to(w, -1.0, i)
	var right := _next_to(w, 1.0, i)
	var mine := func(id: int) -> bool: return id >= 0 and ways.has(id) and ways[id].open
	if not mine.call(l.left) and mine.call(l.right):
		d = 1.0
	if (left if d < 0.0 else right) == 0.0:
		return
	var inner := func(k: int) -> float:
		var x := _next_to(w, d, k)
		return d * ((x if x > 0.0 else 3.3) - LINE)
	var outer := func(k: int) -> float:
		var x := _next_to(w, -d, k)
		return -d * ((x - LINE) if x > 0.0 else 1.35)
	var gap_ := mph * ZonePlan.FT * 0.98
	_slant(w, full - long, full, outer, inner, gap_)
	_slant(w, full, minf(r.y + 3.0, w.length - 1.0), inner, inner, minf(gap_, 6.0))
	if (right if d < 0.0 else left) > 0.0:
		_slant(w, full, minf(r.y + 3.0, w.length - 1.0), outer, outer, minf(gap_, 6.0))


func _put_up() -> void:
	_sweep()
	for q: Array in _mouth:
		_cone(q[0], q[1])
	# Lanes that are closed, those that are led past, and what is left round the truck.
	for id: int in _shuts:
		if _far.has(id) or ways.has(id) and not how.has("shift") and not _shares or ways[id].gap >= NEED and _shuts[id] > 4.0:
			_close_lane(ways[id])
		elif ways.has(id):
			# Another lane is led through it: it is closed from where that comes over.
			_shuts[id] = maxf(4.0, maxf(traffic.lane(id).starts, _reach_of(ways[id]).x - 35.0))
			if _shuts[id] < 20.0 and not _starts_shut(ways[id]) and _reach_of(ways[id]).x > 30.0:
				_shuts[id] = 20.0
	# Two that are closed side by side are closed from the same place, or the cones of one would stand in the other.
	for turn in 3:
		for id: int in _shuts:
			for o: int in [traffic.lane(id).left, traffic.lane(id).right]:
				if _shuts.has(o) and not _far.has(id) and not _far.has(o):
					_shuts[id] = minf(_shuts[id], _shuts[o])
	for w: Way in ways.values():
		if not w.open or not w.bent() or w.gap >= NEED and w.link.is_empty() or _by_rule(w):
			continue
		var r := _reach_of(w)
		var a := r.x - 4.0
		for i in w.s.size():
			if absf(w.dx[i]) > 0.25:
				a = minf(a, w.s[i])
				break
		_along(w, _side_of(w), a, r.y + 2.5, 3.0 if not w.link.is_empty() else 4.0)
	if _shares:
		_share_row()
	elif not how.has("shift") and not how.has("shoulder") and not how.has("lane") or _node >= 0 or how.has("tight") \
			or _shuts.keys().any(func(id: int) -> bool: return ways.has(id) and ways[id].gap < NEED and _starts_shut(ways[id])):
		# Right past a junction there is no room for a taper either: whoever comes across sees cones behind the truck.
		_ring()
	for k: Variant in ways:
		var w: Way = ways[k]
		if not w.open and not w.link.is_empty():
			traffic.lay_way(k, PackedVector3Array())
		elif w.open and (_by_rule(w) or w.swings):
			pass                             # there they drive by the rule
		elif w.open and w.bent():
			traffic.lay_way(k, _line(w), SLOW if w.link.is_empty() else ACROSS, _slim(w))
		elif w.open:
			traffic.lay_way(k, true, SLOW, _slim(w))
	for id: int in _shuts:
		traffic.closed[id] = _shuts[id]
	_signs()
	_crossings()
	_waiting = _put.duplicate()
	_timer = Timer.new()
	_timer.wait_time = 0.25
	_timer.autostart = true
	_timer.timeout.connect(_look)
	add_child(_timer)
	_look()


## Whether there is no room beside a way for a bus to swing out before it turns.
func _slim(w: Way) -> bool:
	return w.mv == "L" and (w.gap < WIDE or _put.any(func(p: Vector3) -> bool: return w.off(_flat(p)) < WIDE))


## A line of cones across, for as long as two directions share what is left: the slant before the truck, and past it.
func _share_row() -> void:
	var w: Way = ways[_next.rules[0].lane]
	var r := _reach_of(w)
	var d := 1.0
	var line := func(i: int) -> float: return w.dx[i] + d * LINE if absf(w.dx[i]) > 0.5 else _next.rules[0].lat + d * LINE
	var out := func(_i: int) -> float: return d * 1.35
	var long := clampf(r.x - 3.0 - 8.0, 3.0, ZonePlan.TWO_WAY)
	_slant(w, r.x - 3.0 - long, r.x - 3.0, out, line, 4.0)
	_slant(w, r.x - 3.0, minf(r.y + 3.0, _next.rules[0].b - 1.0), line, line, 4.0)


## Round what the work takes, where nobody drives.
func _ring() -> void:
	for b: Array in _boxes.slice(0, 1):
		var side_ := Vector2(-b[1].y, b[1].x)
		var x: float = b[2] + ASIDE
		var z: float = b[3] + ASIDE
		for q: Vector2 in [Vector2(-x, z), Vector2(0, z + 0.5), Vector2(x, z), Vector2(x, z / 3.0), Vector2(x, -z / 3.0), Vector2(x, -z), Vector2(0, -z - 0.5), Vector2(-x, -z), Vector2(-x, -z / 3.0), Vector2(-x, z / 3.0)]:
			_cone(b[0] + side_ * q.x + b[1] * q.y, truck.global_position.y)
		# The shadow behind it, toward those who come up to it: a wedge as long as it stays out of everybody's way.
		for k in range(1, 4):
			for q: float in [-1.0, 1.0]:
				_cone(b[0] - b[1] * (z + k * 3.0) + side_ * q * x * (1.0 - k * 0.25), truck.global_position.y)
	# And round the place under the bucket.
	for k in range(2, _boxes.size(), 2):
		for i in 6:
			_cone(_boxes[k][0] + Vector2.from_angle(TAU * i / 6.0) * (BUCKET + ASIDE), truck.global_position.y)
	for b: Array in _round:
		for i in 6:
			_cone(b[0] + Vector2.from_angle(TAU * i / 6.0) * (float(b[1]) + 0.3), truck.global_position.y)


func _line(w: Way) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in w.pts.size():
		if w.cum[i] < w.s[0] - 0.05:
			out.append(w.pts[i])
	for i in w.s.size():
		var p := w.spot(i)
		out.append(Vector3(p.x, w.y[i], p.y))
	for i in w.pts.size():
		if w.cum[i] > w.s[-1] + 0.05:
			out.append(w.pts[i])
	return out


# ---------------------------------------------------------------- the signs

## One before the work for each direction that meets it, as far off as the speed of the street asks for.
func _signs() -> void:
	var met := {}                        # [street, side] -> where along that lane the first cone is met
	for w: Way in ways.values():
		if not w.link.is_empty() or w.turn:
			continue
		var l := traffic.lane(w.id)
		var first := 1e9
		if _shuts.has(w.id):
			first = _shuts[w.id] + 5.0
		elif w.bent() or w.gap < NEED + 1.0:
			first = _reach_of(w).x - 12.0
		elif _node >= 0 and l.to == _node:
			first = l.length
		if first < 1e8:
			var k := [l.edge, w.dir]
			met[k] = minf(met.get(k, 1e9), first)
	for k: Array in met:
		var e: Dictionary = traffic.net.edges[k[0]]
		var d := float(k[1])
		var s: float = met[k] if d > 0.0 else float(e.len) - float(met[k])
		var street := ZoneStreet.of(traffic.net, k[0])
		var kinds := ["ahead"]
		if _shares and k[0] == index:
			kinds = ZonePlan.SIGNS["yield" if _quiet else "flag"]
		var rural: bool = e.get("d", "") == "rural"
		for i in range(kinds.size() - 1, -1, -1):
			s = street.clear(s - d * ZonePlan.apart(int(e.mph), rural), -d)
			if s < street.from() + 2.0 or s > street.to() - 2.0:
				break
			var at: Array = street.place(s, d * (_edge_of(e, d) + (2.4 if e.cls in ["main", "core", "side"] else 0.0) + 0.75))
			var p := Vector3(at[0].x, 0, at[0].y)
			var y: float = world.ground(p, ZoneSite.NOWHERE, truck.global_position.y + 30.0)
			p.y = y if y > ZoneSite.NOWHERE else street.height(traffic, s)
			var n := ZoneModels.thing(kinds[i])
			add_child(n)
			n.global_transform = Transform3D(Basis.looking_at(Vector3(-at[1].x, 0, -at[1].y) * d, Vector3.UP), p)


# ---------------------------------------------------------------- as it is put out, and after

## Each cone is put down as soon as nobody has to drive over the place any more, and the lane is shared once it is empty.
## Nothing runs after the last one.
func _look() -> void:
	_secs += _timer.wait_time
	var new: Array[Vector3] = []
	var caught := _caught()
	var to := _over_to()
	var driven := func(p: Vector3) -> bool:
		for q in to:
			if absf(q.x - p.x) < 2.3 and absf(q.y - p.z) < 2.3:
				return true
		return false
	for p in _waiting:
		if not caught.any(func(c: Traffic.Car) -> bool: return _over(c, p)) and not _touched(p) and not driven.call(p):
			new.append(p)
	for p in new:
		_waiting.erase(p)
	_set_down(new)
	if _next and turns == null:
		super.share(true)
		if turns:
			_flaggers()
	if not caught.is_empty() and _secs > PATIENCE and not traffic.led:
		for c in caught:
			if traffic.foci.unseen(c.pos, traffic.focus, traffic.facing, 0.0, 60.0, 0.4) or _secs > PATIENCE * 3.0:
				traffic._remove(traffic.cars.find(c))
	# Somebody who waits to turn left may be in the way of a lane that is led through there now.
	if _waiting.is_empty() and (_next == null or turns != null) and (caught.is_empty() or _secs > PATIENCE * 3.0 + 1.0):
		_timer.queue_free()
		_timer = null


## Whoever is behind the cones: in a lane past where it closes, or on a way that is shut.
func _caught() -> Array[Traffic.Car]:
	var out: Array[Traffic.Car] = []
	for id: int in _shuts:
		for c: Traffic.Car in traffic.lane(id).cars:
			if (c.s > float(_shuts[id]) + 2.0 or _shuts[id] < 5.0) and c.s - c.length < _far_end(id):
				out.append(c)
	for w: Way in ways.values():
		if not w.link.is_empty():
			for c: Traffic.Car in w.link.cars:
				if not w.open or _aslant(c):
					out.append(c)
			if not w.open:
				# And who can no longer stop before the line.
				for c: Traffic.Car in traffic.lane(w.link.from).cars:
					if c.want >= 0 and c.want < traffic.lane(c.lane).next.size() and traffic.lane(c.lane).next[c.want].id == w.link.id and c.v > 1.0 and traffic.lane(c.lane).length - c.s < c.v * c.v / 5.0 + 2.0:
						out.append(c)
		elif not _by_rule(w):
			for c: Traffic.Car in traffic.lane(w.id).cars:
				# But not a patrol car that stands at the curb there.
				if _aslant(c) and not (c.trouble > 0.0 and c.parks > 0.0) and c.pos.distance_to(truck.global_position) < 45.0:
					out.append(c)
	var once := {}
	for c in out:
		once[c] = true
	out.assign(once.keys())
	return out


## Whether somebody is beside the middle of their way, or about to be: on the way round something, or back from there.
static func _aslant(c: Traffic.Car) -> bool:
	return absf(c.lat) > 0.35 or absf(c.dodge) > 0.35


func _far_end(id: int) -> float:
	return _reach_of(ways[id]).y + 4.0 if ways.has(id) and ways[id].gap < NEED else 1e9


## Whether a cone would stand before somebody who has still to get out.
func _over(c: Traffic.Car, p: Vector3) -> bool:
	var to := p - c.pos
	# In a junction they may have to back up before they can swing out, and whoever is going round something comes over
	# with the whole length of their side.
	if absf(to.y) < 3.0 and to.length() < (30.0 if not c.link.is_empty() else c.length + 12.0 if _aslant(c) else 0.0):
		return true
	return absf(to.y) < 3.0 and to.length() < (22.0 if c.link.is_empty() and c.v < 5.0 else 110.0) and to.dot(c.dir) > -c.length * 0.5 - 0.5


func _touched(p: Vector3) -> bool:
	for c in traffic.cars:
		var to := p - c.pos
		if absf(to.x) < 9.0 and absf(to.z) < 9.0 and absf(to.y) < 3.0 and absf(to.dot(c.dir)) < c.length * 0.5 + 0.6 + c.v * 0.5 and absf(to.dot(Vector3(-c.dir.z, 0, c.dir.x))) < 1.5:
			return true
	return false


## Where those who are not in the middle of their lane yet drive on the way there.
func _over_to() -> PackedVector2Array:
	var out := PackedVector2Array()
	for c in traffic.cars:
		if absf(c.lat) < 0.15 and absf(c.dodge) < 0.15 or _flat(c.pos).distance_to(_flat(truck.global_position)) > BACK + 15.0:
			continue
		var l := traffic.lane(c.lane)
		var pts: PackedVector3Array = l.pts if c.link.is_empty() else c.link.pts
		var cum: PackedFloat32Array = l.cum if c.link.is_empty() else c.link.cum
		var s := c.s
		var long := maxf(16.0, c.v * 3.0)
		for k in ceili(long):
			if s > cum[-1] and c.link.is_empty() and is_same(pts, l.pts) and c.want >= 0 and c.want < l.next.size():
				s -= cum[-1]
				pts = l.next[c.want].pts
				cum = l.next[c.want].cum
			var q: Array = Traffic.along(pts, cum, minf(s, cum[-1]))
			for x: float in [0.0, c.lat * 0.34, c.lat * 0.67, c.lat, c.dodge]:
				out.append(_flat(q[0] + Vector3(-q[1].z, 0, q[1].x).normalized() * x))
			s += 1.0
	return out


func _set_down(new: Array[Vector3]) -> void:
	if new.is_empty():
		return
	var kit := {}
	for p in new:
		p.y = world.ground(p, p.y, p.y + 2.0)
		cones.append(p)
		truck.cone(kit, p - global_position)
		_stands.append([p, 0.2, true])
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	add_child(mi)


## The city has filled again after a save was read, with cars behind cones that were not there yet.
func empty_lane(_both := false) -> void:
	if traffic.led:
		return
	for c in _caught():
		traffic._remove(traffic.cars.find(c))
	if _next:
		for r in _next.rules:
			for c: Traffic.Car in traffic.lane(r.lane).cars.duplicate():
				if c.s > r.hold - 30.0 and c.s - c.length < r.out:
					traffic._remove(traffic.cars.find(c))
	if _timer:
		_look()


func _flaggers() -> void:
	if _quiet or not turns.rules[0].flagged:
		return
	set_process(true)
	for i in 2:
		var r := turns.rules[i]
		var l := traffic.lane(r.lane)
		var q: Array = Traffic.along(l.pts, l.cum, r.hold + 4.0)
		var f: Vector3 = Vector3(q[1].x, 0, q[1].z).normalized()
		var over := _edge_of(edge, side if i == 0 else -side) - absf(TrashRoute.beside(edge, _flat(q[0]))[1]) + 0.6
		var at: Vector3 = q[0] + Vector3(-f.z, 0, f.x) * over
		at.y = world.ground(at, at.y, at.y + 2.0)
		men.append(ZoneFlagger.make(self, at, -f, index + 31 + i, r))


func _process(delta: float) -> void:
	_tick += delta
	if turns == null or _tick < 0.1:
		return
	if traffic.led:
		for r in turns.rules:
			r.look(traffic.lane(r.lane), _tick)
	turns.think(_tick)
	_tick = 0.0


func obstacles() -> Array:
	return _stands


func clear() -> void:
	for k: Variant in ways:
		traffic.unlay_way(k)
	for id: int in _shuts:
		traffic.closed.erase(id)
	for k: String in _walks:
		traffic.walks.erase(k)
	super()


## What the player is told, where it is not what they would expect.
func words() -> Array:
	if _below and not how.has("tight"):
		return ["Cars still drive under the bucket, because there's no other way past. Try to park where the boom doesn't have to reach across every lane.", "warn"]
	if how.has("tight"):
		return ["There's no room left for a lane past the truck. Park closer to the curb if you can.", "warn"]
	if how.has("flag"):
		return ["The street is too narrow for both directions here. Two flaggers are letting cars by one way at a time.", "info"]
	if how.has("turns"):
		return ["The street is too narrow for both directions here. Drivers will take turns getting past.", "info"]
	if how.has("ahead") and _boxes.size() > 1:
		return ["Cars from one side have to turn off here, because there's no lane left to go straight on past the bucket.", "warn"]
	if how.has("ahead"):
		return ["Cars from one side have to turn off here, because there's no lane left to go straight past the truck. Park closer to the curb if you can.", "warn"]
	if how.has("left") or how.has("right"):
		return ["Traffic can still get by, but some %s turns are closed until you pick up the cones." % ("right" if not how.has("left") else "left" if not how.has("right") else "left and right"), "info"]
	return []
