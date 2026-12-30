class_name MetroLife
extends Node3D
## The people of the metro near the player: some wait on the platform, get on when a train opens its doors, get off and leave by the
## stairs, and some ride along. How many depends on the hour. The gates at the ways in open for whoever comes up to them.

const MOST := 12
const ABOARD := 7

var metro: Metro
var station: MetroNet.Station
var people: Array[Dictionary] = []  # {who, state, way: places to go, side}
var riders: Array[Dictionary] = []  # {who, cars, c, x, z}
var _gates: Array = []              # [node of the two leaves, open]
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _process(delta: float) -> void:
	if metro == null or metro.game == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_fill()
	for i in range(people.size() - 1, -1, -1):
		if not _go(people[i], delta):
			people[i].who.queue_free()
			people.remove_at(i)
	for i in range(riders.size() - 1, -1, -1):
		var r: Dictionary = riders[i]
		if not is_instance_valid(r.cars) or not is_instance_valid(r.who):
			riders.remove_at(i)
			continue
		if r.sits:
			(r.who as Human).sit(delta, 0.45)
		else:
			(r.who as Human).stand(delta)
	_open(delta)


func _fill() -> void:
	var at := metro.squares.focus
	var s: MetroNet.Station = null
	if metro.squares.under or metro.squares.near_way:
		s = metro.net.near_station(at, 70.0)
	else:
		s = metro.net.near_station(at, 110.0)
		if s and not s.open:
			s = null
	if s != station:
		for q in people:
			q.who.queue_free()
		people.clear()
		for g: Array in _gates:
			g[0].queue_free()
		_gates.clear()
		station = s
		if s:
			_make_gates(s)
			for i in _wanted():
				_wait(_place(_side()))
	elif s and people.size() < _wanted() and _rng.randf() < 0.12:
		# Somebody comes down the stairs.
		if not s.steps.is_empty():
			var st: Array = s.steps[_rng.randi() % s.steps.size()]
			var q := _wait(_place(_side()))
			q.who.global_position = st[1]
			q.way = _round([st[0], q.spot])
			q.state = "walk"
	_ride_along()


func _wanted() -> int:
	return clampi(roundi(lerpf(1.0, float(MOST), metro.sim.busy())), 1, MOST)


func _side() -> int:
	return 1 if _rng.randf() < 0.5 else -1


## A place to wait: well behind the yellow strip along the edge, clear of the stairs.
func _place(side: int) -> Vector3:
	for i in 12:
		var along := _rng.randf_range(-42.0, 42.0)
		var out := _rng.randf_range(3.05, 3.3) if station.kind == "island" else _rng.randf_range(4.95, 6.1)
		var p := station.place(along, 1.05, side * out)
		if not station.steps.any(func(q: Array) -> bool: return Geometry3D.get_closest_point_to_segment(p, q[0], q[1]).distance_to(p) < 1.7) and not _by_lift(p) and not people.any(func(q: Dictionary) -> bool: return q.spot.distance_to(p) < 0.9):
			return p
	return station.place(30.0 * _side(), 1.05, side * (3.2 if station.kind == "island" else 5.1))


## Whether a place is in an elevator of the platform, or in front of its door.
func _by_lift(p: Vector3) -> bool:
	return station.lifts.any(func(l: Dictionary) -> bool:
		var v := p - Vector3(l.p[0], p.y, l.p[2])
		var out: float = v.x * l.f[0] + v.z * l.f[1]
		return not l.street and out > -2.9 and out < 1.9 and absf(v.x * l.f[1] - v.z * l.f[0]) < 1.35)


## The same places to go, by way of the side of an elevator that stands between two of them.
func _round(way: Array) -> Array:
	var out := [way[0]]
	for i in range(1, way.size()):
		var a := station.to_local(way[i - 1])
		var b := station.to_local(way[i])
		for l: Dictionary in station.lifts:
			var m := station.to_local(Vector3(l.p[0], 0, l.p[2]) - Vector3(l.f[0], 0, l.f[1]) * MetroLift.DEEP / 2.0)
			if l.street or absf(a.y - 1.05) > 0.5 or absf(b.y - 1.05) > 0.5 or (a.x - m.x) * (b.x - m.x) >= 0.0:
				continue
			var z := lerpf(a.z, b.z, (m.x - a.x) / (b.x - a.x))
			if absf(z - m.z) < 1.5:
				# On the island by the side they are bound for; by the wall there is only one.
				var side := (signf(b.z) if b.z != 0.0 else 1.0) if station.kind == "island" else -signf(m.z)
				var s := signf(b.x - a.x)
				for x: float in [m.x - s * 1.6, m.x + s * 1.6]:
					if (x - a.x) * s > 0.1 and (b.x - x) * s > 0.1:
						out.append(station.place(x, 1.05, m.z + side * 1.55))
		out.append(way[i])
	return out


func _wait(p: Vector3) -> Dictionary:
	var h := Human.make(_rng.randi())
	h.phone = _rng.randf() < 0.45
	add_child(h)
	h.global_position = p
	var side := 1 if station.to_local(p).z > 0.0 else -1
	var to := station.r * side * (1.0 if station.kind == "island" else -1.0)
	h.rotation.y = atan2(-to.x, -to.z) + _rng.randf_range(-0.6, 0.6)
	var q := {"who": h, "state": "wait", "way": [], "spot": p, "side": side, "on": null, "door": 0}
	people.append(q)
	return q


## One person's moment. False when they are gone.
func _go(q: Dictionary, delta: float) -> bool:
	var h: Human = q.who
	if q.way.is_empty():
		if q.state == "leave":
			return false
		if q.state == "board":
			if is_instance_valid(q.on) and riders.size() < ABOARD and metro.ride.get("cars") == q.on:
				_seat(q.on, metro.ride.c)
			return false
		q.state = "wait"
		h.stand(delta)
		return true
	# Nobody goes to a door, or through it, before it stands open; and when it has shut on them they step back and wait.
	if q.state == "board" and not _open_door(q):
		if q.way.size() < 2 or _gone(q):
			q.way = [q.spot]
			q.state = "back"
			q.on = null
		else:
			h.stand(delta)
			return true
	elif q.state == "leave" and q.on != null and q.way[0] == q.first:
		if _gone(q):
			return false
		if not _open_door(q):
			h.stand(delta)
			return true
	var to: Vector3 = q.way[0] - h.global_position
	var flat := Vector2(to.x, to.z)
	if flat.length() < 0.15:
		h.global_position = q.way.pop_front()
		return true
	var v := 1.35
	var step := minf(v * delta, flat.length())
	h.global_position += to * (step / flat.length())
	h.rotation.y = lerp_angle(h.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 8.0))
	h.walk(v, delta)
	return true


func _open_door(q: Dictionary) -> bool:
	return is_instance_valid(q.on) and q.on.train.doors[q.door] > 0.9


## The train they were waiting for has moved off.
func _gone(q: Dictionary) -> bool:
	return not is_instance_valid(q.on) or q.on.train.v > 0.1 or not q.on.train.open[q.door]


## A train has come in or is about to go.
func train_at(t: MetroTrain, what: String) -> void:
	if station == null or not metro.shown.has(t) or t.line != station.line:
		return
	var s := t.at_stop()
	if s.is_empty() or s.id != station.id or what != "arrived":
		return
	doors(t)


## The doors are open: some get off, then those who wait get on.
func doors(t: MetroTrain) -> void:
	if station == null or not metro.shown.has(t):
		return
	var c: MetroCars = metro.shown[t]
	var side := 1 if t.open[1] else -1
	var spots := []
	for i in c.cars.size():
		for d: float in MetroTrain.DOORS:
			var p := c.cars[i].global_transform * Vector3(side * (MetroCars.WIDE + 0.5), 1.05, d)
			var b := c.cars[i].global_transform * Vector3(side * 0.7, MetroCars.FLOOR, d)
			spots.append([p, b])
	var here := 1 if station.to_local(spots[0][0]).z > 0.0 else -1
	for q in people:
		if q.state == "wait" and (q.side == here):
			var best: Array = spots[0]
			for s: Array in spots:
				if s[0].distance_to(q.spot) < best[0].distance_to(q.spot):
					best = s
			q.way = [best[0], best[1]]
			q.state = "board"
			q.on = c
			q.door = 1 if side > 0 else 0
			q.who.phone = false
	var n := mini(5, 1 + int(metro.sim.busy() * 5.0))
	for i in n:
		if people.size() > MOST + 5 or station.steps.is_empty():
			break
		var s: Array = spots[_rng.randi() % spots.size()]
		var h := Human.make(_rng.randi())
		add_child(h)
		h.global_position = s[1]
		var near: Array = station.steps[0]
		for st: Array in station.steps:
			if st[0].distance_to(s[0]) < near[0].distance_to(s[0]):
				near = st
		people.append({"who": h, "state": "leave", "way": [s[0]] + _round([s[0], near[0]]).slice(1) + [near[1]], "spot": s[1], "first": s[0], "side": here, "on": c, "door": 1 if side > 0 else 0})


## A few people in the player's car.
func _ride_along() -> void:
	var c: MetroCars = metro.ride.get("cars")
	for i in range(riders.size() - 1, -1, -1):
		var r: Dictionary = riders[i]
		if r.cars != c or absi(r.c - int(metro.ride.get("c", 0))) > 1:
			if is_instance_valid(r.who):
				r.who.queue_free()
			riders.remove_at(i)
	if c == null or c.train.state == "yard" or c.train.load < 5:
		return
	var want := mini(ABOARD, 1 + c.train.load / 18)
	if riders.size() < want:
		_seat(c, clampi(int(metro.ride.c) + _rng.randi_range(-1, 1), 0, MetroTrain.CARS - 1))


func _seat(c: MetroCars, i: int) -> void:
	var side := _side()
	var z: float = [_rng.randf_range(-4.3, -1.3), _rng.randf_range(1.3, 4.3)][_rng.randi() % 2]
	if riders.any(func(r: Dictionary) -> bool: return r.c == i and signi(int(signf(r.x))) == side and absf(r.z - z) < 0.65):
		return
	var h := Human.make(_rng.randi())
	h.phone = _rng.randf() < 0.4
	c.cars[i].add_child(h)
	c.below(h, i)
	h.position = Vector3(side * 0.95, MetroCars.FLOOR, z)
	h.rotation.y = side * PI / 2.0
	riders.append({"who": h, "cars": c, "c": i, "x": side * 0.95, "z": z, "sits": true})


## The train goes the other way now: the same people sit in what is another car by number.
func turned(c: MetroCars) -> void:
	for r in riders:
		if r.cars == c and is_instance_valid(r.who):
			r.c = MetroTrain.CARS - 1 - r.c
			r.x = -r.x
			r.z = -r.z
			(r.who as Node3D).reparent(c.cars[r.c], false)
			r.who.position = Vector3(r.x, MetroCars.FLOOR, r.z)
			r.who.rotation.y += PI


## Everybody off, at the end of the line.
func empty(c: MetroCars) -> void:
	for r in riders:
		if r.cars == c and is_instance_valid(r.who):
			r.who.queue_free()
	riders = riders.filter(func(r: Dictionary) -> bool: return r.cars != c)


# ---------------------------------------------------------------- fare gates

func _make_gates(s: MetroNet.Station) -> void:
	var k := MetroKit.new()
	k.box(Vector3(0.0, 0.25, -0.02), Vector3(0.36, 0.95, 0.02), Color(0.75, 0.12, 0.10), MetroKit.PAINT, 0.5)
	var m := k.mesh()
	for p: Vector3 in s.gates:
		var n := Node3D.new()
		add_child(n)
		n.global_transform = Transform3D(Basis(s.d, Vector3.UP, s.d.cross(Vector3.UP)), p)
		var a := MetroKit.node(n, m, Vector3(-0.38, 0, 0))
		var b := MetroKit.node(n, m, Vector3(0.38, 0, 0))
		b.rotation.y = PI
		_gates.append([n, 0.0, a, b])


func _open(delta: float) -> void:
	var p := metro.game.player.global_position
	for g: Array in _gates:
		var near: bool = g[0].global_position.distance_to(p) < 1.6
		if near and g[1] == 0.0:
			var s := AudioStreamPlayer3D.new()
			s.stream = Sounds.small("beep")
			g[0].add_child(s)
			s.play()
			s.finished.connect(s.queue_free)
		g[1] = move_toward(g[1], 1.0 if near else 0.0, delta * 4.0)
		g[2].rotation.y = g[1] * PI / 2.0
		g[3].rotation.y = PI - g[1] * PI / 2.0
