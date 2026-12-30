class_name TowService
extends Node
## The city's own tow truck. When a crash has happened and the police are there, one drives up some time later, takes
## the wrecks away one at a time and leaves, and the lanes open again. `request_tow` sends it at once, also
## to a crash that an officer has in hand; what the player clears with a tow truck of their own is left to them.
##
## Any trade can have a single car towed with `request_car`. A player who drives a tow truck gets it on their job list;
## when nobody takes it, or nobody drives one, this truck comes.

const LATE := [60.0, 120.0]          # seconds after the police have come
const EACH := 25.0                   # and to load one car
const EACH_ASKED := 15.0             # while somebody who sent for it stands and waits
const ANSWER := 100.0                # how long a player with a tow truck has to take a call before this one goes
const LOST := 400.0                  # and how long this one may take to set out, in somebody else's streets, before it is asked for again
const AGAIN := 30.0                  # it cannot come now: how long until it is asked for once more
const HELD_UP := 20                  # and how often, before the car is gone the way cars used to go
const MOST := 12                     # cars it has on its list for other players at a time
const TRIES := 12                    # to find room for the truck in the street, one every few seconds
const PATIENCE := 480.0              # after that the wrecks go the way they used to

var game: Game
var _runs := {}                      # crash -> {t, truck, tries, work, cargo, done}
var _rng := RandomNumberGenerator.new()
var calls := {}                      # number -> a car this player has sent for, see request_car
var _nr := 0
var said := Callable()               # a test that listens to what other players are told


func setup(g: Game) -> void:
	game = g
	Dice.shake(_rng, "tow service")
	_nr = _rng.randi() % 1000000 * 1000      # what a player still has from another evening is not taken for one of these
	g.crashes.towing = busy


## Sends a tow truck to the crash nearest to a place, now. False when nothing lies there to take away.
func request_tow(at: Vector3) -> bool:
	var best := {}
	var near := 80.0
	for e in game.crashes.events:
		var d: float = game.crashes.nearest(e, at).distance_to(at)
		if d < near and not e.wrecks.is_empty() and not is_same(e, game.tow.event):
			near = d
			best = e
	if best.is_empty():
		return false
	var r := _run(best)
	r.t = minf(r.t, 4.0)
	r.asked = true
	return true


# ---------------------------------------------------------------- a car for another trade

## Has one car taken away. `at` is its middle on the ground and `way` where its nose points. `what` may hold
##   kind    "sedan", "suv", "pickup" or "van"
##   paint   its Color
##   plate   as it reads on the car
##   why     a few words for the job page and the impound lot: "Blocking the street sweeper"
##   gone    a Callable, called once: the car is on a hook now, take yours off the street
## Returns the call. Its `state` is "called", "coming" (somebody is on the way), "hooked" (your car is gone from the
## street) or "done" (it has been taken away). A call can be asked for again after a save: it is not kept.
func request_car(at: Vector3, way: Vector3, what := {}) -> Dictionary:
	_nr += 1
	var c := {"nr": _nr, "at": at, "way": (way * Vector3(1, 0, 1)).normalized(), "kind": what.get("kind", "sedan"), "paint": what.get("paint", Color(0.7, 0.71, 0.73)), "plate": str(what.get("plate", "")).left(12), "why": str(what.get("why", "Parked where it can't stay")).left(60), "gone": what.get("gone", Callable()), "state": "called", "to": 0, "t": 0.0}
	if not Casualty.SORTS.has(c.kind):
		c.kind = "sedan"
	calls[c.nr] = c
	c.to = Party.first("tow", true) if Party.ready_() else 0
	if c.to in [0, Party.me()]:
		c.to = 0
		_send_ours(c)
	else:
		Party._tell(c.to, "tow", ["call", c.nr, _told(c)])
	return c


## Calls it off, as long as nobody has the car on a hook.
func cancel_car(c: Dictionary) -> void:
	if c.state in ["hooked", "done"]:
		return
	calls.erase(c.nr)
	c.state = "off"
	if c.to:
		Party._tell(c.to, "tow", ["off", c.nr])
	for r: Dictionary in _runs.values():
		if r.get("car", {}).get("nr", 0) == c.nr and r.from == 0:
			_leave(r)


static func _told(c: Dictionary) -> Dictionary:
	return {"at": c.at, "way": c.way, "kind": c.kind, "paint": c.paint, "plate": c.plate, "why": c.why}


## The truck that comes by itself: from here, or from the player who runs the streets where I am.
func _send_ours(c: Dictionary) -> void:
	if Party.ready_() and Party.led and Party.led != Party.me():
		c.to = Party.led
		c.t = 0.0
		c.ours = true
		Party._tell(c.to, "tow", ["truck", c.nr, _told(c)])
		return
	c.to = 0
	_run_for(_told(c).merged({"nr": c.nr}), 0)


func _run_for(car: Dictionary, from: int) -> void:
	_runs["%d car %d" % [from, car.nr]] = {"event": {}, "car": car, "from": from, "t": _rng.randf_range(12.0, 25.0), "truck": null, "tries": 0, "work": 0.0, "cargo": [], "done": false, "asked": true, "lamp": null, "after": 0.0}


## How a call is getting on, from whoever has it.
func news(nr: int, state: String) -> void:
	if not calls.has(nr):
		return
	var c: Dictionary = calls[nr]
	match state:
		"coming":
			if c.state != "hooked":
				c.state = state
				c.t = 0.0
				c.again = 0.0
		"wait":
			# The city's truck cannot come now. It stays a call that nobody has taken, and is made again in a while.
			if c.state == "hooked" or not c.get("ours", false):
				return
			c.state = "called"
			c.t = 0.0
			c.held = int(c.get("held", 0)) + 1
			c.again = AGAIN
			if c.held == 1:
				GameState.toast.emit("The tow truck is held up. It will come for the %s as soon as it can." % {"suv": "SUV"}.get(c.kind, c.kind), "info")
			elif c.held > HELD_UP:
				news(nr, "done")
		"no":
			# They gave it back. What has already been hooked up is taken care of, and nothing of it is left here.
			if c.state == "hooked":
				news(nr, "done")
			else:
				c.state = "called"
				_send_ours(c)
		"hooked", "done":
			if c.state != "hooked" and (c.gone as Callable).is_valid():
				(c.gone as Callable).call()
			c.state = state
			if state == "done":
				calls.erase(nr)


func _say(from: int, nr: int, state: String) -> void:
	if from == 0:
		news(nr, state)
	elif said.is_valid():
		said.call(from, nr, state)
	else:
		Party._tell(from, "tow", ["say", nr, state])


## What other players say about cars to be towed.
func heard(from: int, d: Array) -> void:
	match str(d[0]):
		"call":
			if game.trade != "tow" or game.tow.practice:
				_say(from, d[1], "no")
			else:
				game.tow.called(d[2], [from, d[1]])
		"off":
			if game.tow.mine():
				game.tow.called_off([from, d[1]])
			var r: Dictionary = _runs.get("%d car %d" % [from, d[1]], {})
			if not r.is_empty() and not r.done:
				_leave(r)
		"truck":
			if game.main.traffic.led:
				_say(from, d[1], "wait")          # somebody else runs those streets now, and they will know in a moment who
				return
			# One that was called off and has not left the list yet does not stand in the way of a new one.
			var key := "%d car %d" % [from, d[1]]
			if _runs.has(key) and _runs[key].done and _runs[key].truck == null:
				_drop(_runs[key])
				_runs.erase(key)
			if _runs.has(key):
				return
			if _runs.values().filter(func(q: Dictionary) -> bool: return q.has("car") and not q.done).size() >= MOST:
				_say(from, d[1], "wait")
			else:
				_run_for((d[2] as Dictionary).merged({"nr": d[1]}), from)
		"say":
			if calls.has(d[1]):
				news(d[1], d[2])


## A player who does not answer, or who has gone, does not keep anybody waiting.
func _wait(delta: float) -> void:
	for c: Dictionary in calls.values():
		if c.get("again", 0.0) > 0.0:
			c.again -= delta
			if c.again <= 0.0:
				_send_ours(c)
			continue
		if c.to == 0:
			continue
		var here: bool = Party.ready_() and Party.who.has(c.to)
		c.t += delta
		if not here:
			news(c.nr, "no")
		elif c.get("ours", false) and c.state in ["called", "coming"] and c.t > LOST or not c.get("ours", false) and c.state == "called" and c.t > ANSWER:
			# A player who has taken it may be as long about it as they like. The city's truck has been lost on its way.
			Party._tell(c.to, "tow", ["off", c.nr])
			c.t = 0.0
			c.state = "called"
			_send_ours(c)


# ---------------------------------------------------------------- the runs

## Where the truck is wanted.
func _mid(r: Dictionary) -> Vector3:
	return r.car.at if r.has("car") else game.crashes.middle(r.event)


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
	if game == null or not game.started:
		return
	_wait(delta)
	if game.main.traffic.led:
		_hand_over()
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


## Somebody else runs these streets from now on. The cars that were to be fetched here are fetched by the truck there.
func _hand_over() -> void:
	for k: Variant in _runs.keys():
		var r: Dictionary = _runs[k]
		if not r.has("car") or r.from == 0 and Party.led in [0, Party.me()]:
			continue
		var over: bool = r.done
		_leave(r)
		_drop(r)
		_runs.erase(k)
		if over:
			continue
		if r.from:
			_say(r.from, r.car.nr, "wait")
		elif calls.has(r.car.nr):
			calls[r.car.nr].state = "called"
			_send_ours(calls[r.car.nr])


func _go(r: Dictionary, delta: float) -> void:
	var t: Traffic = game.main.traffic
	var e: Dictionary = r.event
	if r.truck != null and r.truck not in t.cars:
		r.truck = null
		if not r.done:
			r.t = 20.0
	if not r.has("car") and e not in game.crashes.events and not r.done:
		_leave(r)
		return
	if r.truck == null:
		if r.done:
			return
		r.t -= delta
		if r.t <= 0.0:
			r.tries += 1
			r.t = 6.0
			r.truck = _send(_mid(r))
			if r.truck and r.has("car"):
				_say(r.from, r.car.nr, "coming")
			# Somebody who asked for it stands there and waits, so it looks longer for a gap in the traffic.
			if r.truck == null and r.tries > (TRIES * 2 if r.asked and not r.has("car") else TRIES):
				r.done = true
				# No street leads there. What was asked for is gone the way cars used to go, or they would wait for ever.
				if r.has("car"):
					_say(r.from, r.car.nr, "done")
				elif r.asked:
					for w: Wreck in e.wrecks.duplicate():
						game.crashes.haul(e, w)
						w.queue_free()
		return
	_follow(r, delta)
	if r.done:
		return
	var c: Traffic.Car = r.truck
	# Nobody hooks up a car while the medics are still at it.
	var kept: bool = not r.has("car") and game.crashes.kept.is_valid() and game.crashes.kept.call(e)
	# Once it has taken one it is there, and the rest is fetched too, even a car that was thrown a long way.
	if not kept and c.stopped > 2.0 and (not r.cargo.is_empty() or c.pos.distance_to(_mid(r)) < (60.0 if c.stopped < 15.0 else 160.0)):
		c.trouble = 1.0
		r.work += delta
		if r.work > (EACH_ASKED if r.asked else EACH):
			r.work = 0.0
			_load(r)


## Takes the nearest wreck. The first rides on the bed, the next behind on the wheel-lift.
func _load(r: Dictionary) -> void:
	if r.has("car"):
		var one := MultiMesh.new()
		one.transform_format = MultiMesh.TRANSFORM_3D
		one.use_colors = true
		one.use_custom_data = true
		one.mesh = Vehicles.mesh(r.car.kind)
		one.instance_count = 1
		one.set_instance_color(0, r.car.paint)
		one.set_instance_transform(0, Transform3D.IDENTITY)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = one
		add_child(mi)
		r.cargo.append([mi, float(Vehicles.LENGTH[r.car.kind]), r.car.kind, Rolling.new(), r.car.paint, Color(0, 0, 0, 0)])
		_leave(r)
		_say(r.from, r.car.nr, "done")
		return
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
			r.cargo.append([v, best.length, best.kind, Rolling.new(), best.paint, best.lit])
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
func _follow(r: Dictionary, delta: float) -> void:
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
	r.lamp.light_energy = 2.4 if not r.done and fmod(Dice.msec() / 1000.0, 0.8) < 0.3 else 0.0
	for i in r.cargo.size():
		var v: Node3D = r.cargo[i][0]
		var l: float = r.cargo[i][1]
		if i == 0:
			v.global_transform = Transform3D(b, at.origin + b.y * 1.07 + b.z * (-Vehicles.LENGTH.tow / 2.0 + 2.6 + l / 2.0))
		else:
			v.global_transform = Transform3D(b * Basis(Vector3.RIGHT, 0.10), at.origin + b.y * 0.22 + b.z * (Vehicles.LENGTH.tow / 2.0 + 0.6 + l / 2.0))
			# Its front end hangs, and the back wheels roll along.
			var g: Rolling = r.cargo[i][3]
			var mm := (v as MultiMeshInstance3D).multimesh
			g.go(r.cargo[i][2], v.global_transform, delta, true)
			g.steer = 0.0
			mm.set_instance_color(0, g.coat(r.cargo[i][4], false))
			mm.set_instance_custom_data(0, g.lamps(r.cargo[i][5]))


func _send(to: Vector3) -> Traffic.Car:
	var t: Traffic = game.main.traffic
	# From out of sight, if there is a way.
	var far := game.seen.car_to(to, "tow")
	if far:
		return far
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
