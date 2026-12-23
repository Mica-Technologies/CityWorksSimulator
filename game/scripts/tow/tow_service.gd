class_name TowService
extends Node
## The city's own tow truck. When a crash has happened and the police are there, one drives up some time later, takes
## the wrecks away one at a time and leaves, and the lanes open again. `request_tow` sends it at once, also
## to a crash that an officer has in hand; what the player clears with a tow truck of their own is left to them.

const LATE := [60.0, 120.0]          # seconds after the police have come
const EACH := 25.0                   # and to load one car
const EACH_ASKED := 15.0             # while somebody who sent for it stands and waits
const PATIENCE := 480.0              # after that the wrecks go the way they used to

var game: Game
var _runs := {}                      # crash -> {t, truck, tries, work, cargo, done}
var _rng := RandomNumberGenerator.new()


func setup(g: Game) -> void:
	game = g
	_rng.randomize()
	g.crashes.towing = busy


## Sends a tow truck to the crash nearest to a place, now. False when nothing lies there to take away.
func request_tow(at: Vector3) -> bool:
	var best := {}
	var near := 80.0
	for e in game.crashes.events:
		var d: float = game.crashes.middle(e).distance_to(at)
		if d < near and not e.wrecks.is_empty() and not is_same(e, game.tow.event):
			near = d
			best = e
	if best.is_empty():
		return false
	var r := _run(best)
	r.t = minf(r.t, 4.0)
	r.asked = true
	return true


## Whether the wrecks of a crash will be fetched, so that nobody else clears them.
func busy(e: Dictionary) -> bool:
	var r := _of(e)
	return not r.is_empty() and not r.done and e.t < PATIENCE


## Whether a truck is on its way to a crash, or at work there, however long ago it happened.
func coming(e: Dictionary) -> bool:
	var r := _of(e)
	return not r.is_empty() and not r.done


func _of(e: Dictionary) -> Dictionary:
	return _runs.get(e.nr, {})


func _run(e: Dictionary) -> Dictionary:
	if not _runs.has(e.nr):
		_runs[e.nr] = {"event": e, "t": _rng.randf_range(LATE[0], LATE[1]), "truck": null, "tries": 0, "work": 0.0, "cargo": [], "done": false, "asked": false, "lamp": null, "after": 0.0}
	return _runs[e.nr]


func _process(delta: float) -> void:
	if game == null or not game.started or game.main.traffic.led:
		return
	for e in game.crashes.events:
		if not e.kept and e.settled and (e.came > 0.0 or _runs.has(e.nr)) and not e.wrecks.is_empty():
			_run(e)
	for k: Variant in _runs.keys():
		var r: Dictionary = _runs[k]
		_go(r, delta)
		if r.done and (r.truck == null or r.truck not in game.main.traffic.cars):
			_drop(r)
			_runs.erase(k)


func _go(r: Dictionary, delta: float) -> void:
	var t: Traffic = game.main.traffic
	var e: Dictionary = r.event
	if r.truck != null and r.truck not in t.cars:
		r.truck = null
		if not r.done:
			r.t = 20.0
	if e not in game.crashes.events and not r.done:
		_leave(r)
		return
	if r.truck == null:
		if r.done:
			return
		r.t -= delta
		if r.t <= 0.0:
			r.tries += 1
			r.t = 6.0
			r.truck = _send(game.crashes.middle(e))
			if r.truck == null and r.tries > 12:
				r.done = true
		return
	_follow(r, delta)
	if r.done:
		return
	var c: Traffic.Car = r.truck
	# Nobody hooks up a car while the medics are still at it.
	var kept: bool = game.crashes.kept.is_valid() and game.crashes.kept.call(e)
	if not kept and c.stopped > 2.0 and c.pos.distance_to(game.crashes.middle(e)) < (60.0 if c.stopped < 15.0 else 160.0):
		c.trouble = 1.0
		r.work += delta
		if r.work > (EACH_ASKED if r.asked else EACH):
			r.work = 0.0
			_load(r)


## Takes the nearest wreck. The first rides on the bed, the next behind on the wheel-lift.
func _load(r: Dictionary) -> void:
	var e: Dictionary = r.event
	var best: Wreck = null
	for w: Wreck in e.wrecks:
		if best == null or w.global_position.distance_to(r.truck.pos) < best.global_position.distance_to(r.truck.pos):
			best = w
	if best:
		if r.cargo.size() < 2:
			var v := MultiMeshInstance3D.new()
			v.multimesh = best.view
			add_child(v)
			r.cargo.append([v, best.length])
		game.crashes.haul(e, best)
		best.queue_free()
	if e.wrecks.is_empty():
		_leave(r)


func _leave(r: Dictionary) -> void:
	r.done = true
	if r.truck != null:
		r.truck.trouble = 0.0
		r.truck.beacon = false
		game.main.traffic.beacons.erase(r.truck)


func _drop(r: Dictionary) -> void:
	for q: Array in r.cargo:
		if is_instance_valid(q[0]):
			q[0].queue_free()
	if is_instance_valid(r.lamp):
		r.lamp.queue_free()


## The load and the amber light go where the truck goes.
func _follow(r: Dictionary, _delta: float) -> void:
	var c: Traffic.Car = r.truck
	var at: Transform3D = game.main.traffic.shown_at(c)
	var b := at.basis
	if not is_instance_valid(r.lamp):
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.05)
		l.omni_range = 14.0
		add_child(l)
		r.lamp = l
	r.lamp.global_position = at.origin + Vector3(0, 2.7, 0) - b.z * 3.4
	r.lamp.light_energy = 2.4 if not r.done and fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.3 else 0.0
	for i in r.cargo.size():
		var v: Node3D = r.cargo[i][0]
		var l: float = r.cargo[i][1]
		if i == 0:
			v.global_transform = Transform3D(b, at.origin + b.y * 1.07 + b.z * (-Vehicles.LENGTH.tow / 2.0 + 2.6 + l / 2.0))
		else:
			v.global_transform = Transform3D(b * Basis(Vector3.RIGHT, 0.10), at.origin + b.y * 0.22 + b.z * (Vehicles.LENGTH.tow / 2.0 + 0.6 + l / 2.0))


func _send(to: Vector3) -> Traffic.Car:
	var t: Traffic = game.main.traffic
	var ways := []
	for q: Array in t._near:
		var l := t.lane(q[0])
		var near := 30.0
		var from := -1.0
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(to, l.pts[i], l.pts[i + 1])
			var d := Vector2(p.x - to.x, p.z - to.z).length()
			var s: float = l.cum[i] + l.pts[i].distance_to(p)
			if d < near and s > 45.0:
				near = d
				from = s
		if from > 0.0:
			ways.append([near, l.id, from])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for way: Array in ways:
		for back: float in [150.0, 120.0, 170.0, 100.0, 70.0]:
			if way[2] - back < 6.0 and back > 70.0:
				continue
			var c := t.beacon_car(way[1], to, way[2] - back, "tow")
			if c:
				return c
	return null
