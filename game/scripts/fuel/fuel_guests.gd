class_name FuelGuests
extends Node
## The city's own drivers at a fuel station: now and then one slows down, turns in, stands at a pump for a while, waits
## for a gap and drives on. One of these stands in each station that has been built, so it is only there while a
## player is near, and it looks round four times a second.
##
## A car stays one of the Traffic's own all the while, on a way across the lot made like a way across a junction. So
## it brakes for people, trucks and other cars as it does anywhere, and other players see it too.

const LOOK := 0.25
const MOST := 3                     # at once: there are eight places, and the player needs one
const EVERY := [14.0, 40.0]         # seconds between two of them at a busy hour
const STAY := [35.0, 85.0]          # seconds at the pump
const IN := 39.0                    # x of the driveway they come in by, and of the one they leave by
const OUT := 7.0
const EDGE := 42.6                  # z where they wait for a gap, clear of the sidewalk
const TURN := 5.2                   # how tight they turn
const KINDS := ["sedan", "suv", "pickup", "van"]

static var all: Array[FuelGuests] = []

var place: Premises.Place
var traffic: Traffic
var list: Array = []                # {car, way, stop, edge, until, stage, z, x}
var lane := -1                      # the one that goes by, and where they leave it and come back to it
var leave := 0.0
var back := 0.0
var coming: Traffic.Car             # has been told to slow down
var _told := 0.0
var _t := 1.5
var _next := 6.0
var _seeded := false
var _node := 0
var _ways := {}                     # z: [points, how far along each is]
var _rng := RandomNumberGenerator.new()


static func fit(p: Premises.Place, t: Traffic) -> FuelGuests:
	var g := FuelGuests.new()
	g.name = "Guests"
	g.place = p
	g.traffic = t
	g._node = -1000 - absi(hash(p.id)) % 100000
	Dice.shake(g._rng, "guests " + p.id)
	p.root.add_child(g)
	return g


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)
	if coming and is_instance_valid(traffic):
		coming.calls.clear()
	for q: Dictionary in list:
		var i := traffic.cars.find(q.car) if is_instance_valid(traffic) else -1
		if i >= 0 and q.car.link == q.way:
			traffic._remove(i)
	list.clear()


## What the cars in the street have to see of one that is turning in or out: it is in no lane then.
static func obstacles() -> Array:
	var out := []
	for g in all:
		for q: Dictionary in g.list:
			var c: Traffic.Car = q.car
			if c.s < TURN * 2.0 + c.length or c.s > q.edge + 0.5:
				for x: float in [-0.36, 0.0, 0.36]:
					out.append([c.pos + c.dir * c.length * x, 0.9, false, c])
	return out


## Whether one of them stands, or is about to, where a truck would be: `near` metres round a place in the world. In a
## shared company the cars may be another player's, so those that stand there count too.
static func taken(at: Vector3, near: float) -> bool:
	return all.any(func(g: FuelGuests) -> bool:
		return g.list.any(func(q: Dictionary) -> bool: return q.stage != "out" and (q.at as Vector3).distance_squared_to(at) < near * near) or g.traffic.led and g.traffic.cars.any(func(c: Traffic.Car) -> bool: return c.pos.distance_squared_to(at) < near * near))


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t += LOOK
	if traffic.led:
		list.clear()                 # whoever leads the traffic has their own
		coming = null
		return
	if lane == -1:
		_street()
	if lane < 0:
		set_process(false)           # no car comes by that could turn in
		return
	_next -= LOOK
	for i in range(list.size() - 1, -1, -1):
		if list[i].car.link != list[i].way or not traffic.cars.has(list[i].car):
			list.remove_at(i)
		else:
			_run(list[i])
	if not _seeded:
		_seeded = true
		for i in _rng.randi_range(0, 2) if traffic.demand() > 0.2 else 0:
			_seed()
	if coming:
		_turn_in()
	elif _next <= 0.0 and list.size() < MOST:
		_next = 1.0
		_ask()


# ---------------------------------------------------------------- the street and the ways across the lot

## The lane beside the lot, with both driveways well inside it.
func _street() -> void:
	lane = -2
	var a := place.at(IN, 0.0, 44.0)
	var b := place.at(OUT, 0.0, 44.0)
	var h := (b - a).normalized()
	var best := 16.0
	for q: Array in traffic._near:
		var l := traffic.lane(q[0])
		var s := _along(l.pts, l.cum, a)
		var at := Traffic.along(l.pts, l.cum, s)
		var far := Vector2(at[0].x - a.x, at[0].z - a.z).length()
		var s2 := _along(l.pts, l.cum, b)
		# A lane that begins further on, for turns, is not in the way.
		if l.right >= 0 and traffic.lane(l.right).starts < s2 + TURN + 8.0 or not l.rail.is_empty() or at[1].dot(h) < 0.95 or far > best or s < 24.0 or s2 > l.length - 13.0:
			continue
		best = far
		lane = q[0]
		leave = s - TURN - 0.6
		back = s2 + TURN + 0.6


static func _along(pts: PackedVector3Array, cum: PackedFloat32Array, p: Vector3) -> float:
	var best := 0.0
	var near := INF
	for i in pts.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z))
		var d := q.distance_squared_to(Vector2(p.x, p.z))
		if d < near:
			near = d
			best = cum[i] + Vector2(pts[i].x, pts[i].z).distance_to(q)
	return best


## From `leave` in the lane, in, along between the pumps at `z`, out, and into the lane again at `back`.
func _way(z: float) -> Dictionary:
	if not _ways.has(z):
		_ways[z] = _draw_way(z)
	return {"pts": _ways[z][0], "cum": _ways[z][1], "length": _ways[z][1][-1], "cars": [], "node": _node, "to": lane, "from": lane, "n": _node, "id": "fuel %d" % _node, "mv": "R", "enter": back, "hold": 999.0}


func _draw_way(z: float) -> Array:
	var l := traffic.lane(lane)
	var y: float = place.d.origin[1]
	var from := Traffic.point(l.pts, l.cum, leave)
	var to := Traffic.point(l.pts, l.cum, back)
	var turn_in := Traffic.point(l.pts, l.cum, leave + TURN + 0.6)
	var turn_out := Traffic.point(l.pts, l.cum, back - TURN - 0.6)
	var corners: Array[Vector3] = [from, turn_in, place.at(IN, 0.0, z), place.at(OUT, 0.0, z), turn_out, to]
	var pts := PackedVector3Array([from])
	for i in range(1, corners.size() - 1):
		var a := corners[i] - corners[i - 1]
		var b := corners[i + 1] - corners[i]
		a.y = 0.0
		b.y = 0.0
		var r := minf(TURN, minf(a.length(), b.length()) * 0.48)
		for k in 7:
			var t := k / 6.0
			var p0 := corners[i] - a.normalized() * r
			var p1 := corners[i] + b.normalized() * r
			pts.append(p0.lerp(corners[i], t).lerp(corners[i].lerp(p1, t), t))
	pts.append(to)
	# A point every metre or so, to follow the ramp up from the street.
	var fine := PackedVector3Array()
	var world: Node = traffic.get_parent().get("world")
	for i in pts.size() - 1:
		var n := maxi(1, roundi(pts[i].distance_to(pts[i + 1]) / 1.6))
		for k in n:
			var p := pts[i].lerp(pts[i + 1], k / float(n))
			p.y = world.ground(p, lerpf(from.y, y, 0.5), y + 3.0) if world else y
			fine.append(p)
	fine.append(to)
	var cum := PackedFloat32Array([0.0])
	for i in range(1, fine.size()):
		cum.append(cum[-1] + fine[i - 1].distance_to(fine[i]))
	return [fine, cum]


## A free pump with nobody and nothing in the way of it: {z, x}, or nothing.
func _free() -> Dictionary:
	if place.root == null:
		return {}                    # it has just been taken down
	var spots := []
	for z: float in FuelStation.ISLANDS:
		for e: float in [-2.1, 2.1]:
			if not list.any(func(q: Dictionary) -> bool: return q.stage != "out" and is_equal_approx(q.z, z + e)):
				spots.append(z + e)
	if spots.is_empty():
		return {}
	var z: float = spots[_rng.randi() % spots.size()]
	var b := BoxShape3D.new()
	b.size = Vector3(35.0, 1.2, 2.3)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3 | 4
	q.transform = Transform3D(place.root.global_basis, place.at((IN + OUT) / 2.0, 0.0, z) + Vector3(0, 1.25, 0))
	if not place.root.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return {}
	return {"z": z, "x": FuelStation.PUMPS[_rng.randi() % 2] + _rng.randf_range(-0.5, 0.5)}


func _start(c: Traffic.Car, spot: Dictionary) -> Dictionary:
	var w := _way(spot.z)
	var at := place.at(spot.x, 0.0, spot.z)
	var q := {"car": c, "way": w, "z": spot.z, "at": at, "stop": _along(w.pts, w.cum, at) + c.length * 0.5, "edge": _along(w.pts, w.cum, place.at(OUT, 0.0, EDGE)), "until": _rng.randf_range(STAY[0], STAY[1]), "stage": "in"}
	w.hold = q.stop
	w.cars.append(c)
	if not traffic._on_node.has(_node):
		traffic._on_node[_node] = []
	traffic._on_node[_node].append(c)
	list.append(q)
	return q


# ---------------------------------------------------------------- in, a while at the pump, and out

## Somebody who comes along with room behind them, and has nothing else in mind.
func _ask() -> void:
	if traffic.closed.has(lane) or traffic.rules.has(lane) or traffic.paddles.has(lane) or _rng.randf() > traffic.demand():
		return
	for c: Traffic.Car in traffic.lane(lane).cars:
		var to := leave - c.s
		if to > 4.0 + c.v * c.v / 5.0 and to < 80.0 and c.kind in KINDS and c.trouble == 0.0 and c.run < 0.0 and not c.beacon and c.route.is_empty() and c.calls.is_empty() and absf(c.lat) < 0.2:
			coming = c
			_told = 0.0
			# It slows down as a bus does for its stop, a little past where it turns.
			c.calls = [[lane, leave + 3.5]]
			return


func _turn_in() -> void:
	var c := coming
	_told += LOOK
	if not traffic.cars.has(c) or c.lane != lane or not c.link.is_empty() or c.trouble > 0.0 or c.s > leave + 2.5 or _told > 30.0:
		c.calls.clear()
		coming = null
		return
	if c.s < leave or c.v > 6.0:
		return
	c.calls.clear()
	coming = null
	_next = _rng.randf_range(EVERY[0], EVERY[1]) / clampf(traffic.demand(), 0.15, 1.0)
	var mouth := place.at(IN, 0.0, 46.0)
	var spot := _free()
	if spot.is_empty() or traffic.riders.at(mouth, 9.0) or _somebody(mouth, 3.5):
		return                       # not today, then
	var nose := traffic._nose(c)
	traffic.lane(lane).cars.erase(c)
	var q := _start(c, spot)
	c.link = q.way
	c.s = maxf(0.0, c.s - leave)
	c.dodge = 0.0
	traffic._hold(c, nose)


## One that stood here before anybody came to see.
func _seed(near := 14.0) -> void:
	var spot := _free()
	if spot.is_empty() or _somebody(place.at(spot.x, 0.0, spot.z), near) or list.size() >= MOST:
		return
	var c := traffic.add_car(lane, 1.0, 0, 0.0)
	traffic.lane(lane).cars.erase(c)
	if c.kind not in KINDS:
		c.kind = "sedan"
		c.length = Vehicles.LENGTH.sedan
		c.paint = Vehicles.PAINT[_rng.randi() % Vehicles.PAINT.size()]
	var q := _start(c, spot)
	q.until = _rng.randf_range(5.0, STAY[1])
	c.link = q.way
	c.s = q.stop
	c.pos = Vector3.ZERO
	traffic._place(c)
	c.old_pos = c.pos
	c.old_dir = c.dir


func _run(q: Dictionary) -> void:
	var c: Traffic.Car = q.car
	match q.stage:
		"in":
			if c.v == 0.0 and c.s > q.stop - 1.0:
				q.stage = "pump"
				q.way["off"] = true     # the engine, and with it the lights at the back
		"pump":
			q.until -= LOOK
			# One at a time to the street: their ways come together there.
			if q.until <= 0.0 and not list.any(func(o: Dictionary) -> bool: return o.stage in ["edge", "out"]):
				q.stage = "edge"
				q.way.erase("off")
				q.way.hold = q.edge
		"edge":
			if c.s > q.edge - 1.5 and _gap(c):
				q.stage = "out"
				q.way.hold = 999.0


## Whether there is time to pull out: nobody in the lane, about to turn into it, on a bicycle, or at a player's wheel.
func _gap(c: Traffic.Car) -> bool:
	if traffic.closed.has(lane) or traffic.rules.has(lane):
		return false
	var from := back - TURN * 2.0
	for a: Traffic.Car in traffic.lane(lane).cars:
		if a.s > from - 8.0 - a.v * 5.0 and a.s - a.length < back + c.length + 5.0:
			return false
	var mouth := place.at(OUT, 0.0, 47.0)
	if traffic.riders.at(mouth, 14.0) or _somebody(mouth, 3.0):
		return false
	for i in range(0, traffic.driven.size(), 3):
		var to := mouth - traffic.driven[i]
		if to.length() < 12.0 + traffic.driven[i + 1].length() * 5.0 and to.dot(traffic.driven[i + 1]) > 0.0:
			return false
	for x: Traffic.Car in traffic.cars:
		# From the junction before, on its way here.
		if not x.link.is_empty() and x.link != c.link and int(x.link.get("to", -1)) == lane and x.link.length - x.s + from < 10.0 + x.v * 5.0:
			return false
	return true


func _somebody(at: Vector3, near: float) -> bool:
	return traffic.obstacles.any(func(o: Array) -> bool: return (o[0] as Vector3).distance_to(at) < near + float(o[1]) and absf(o[0].y - at.y) < 3.0)
