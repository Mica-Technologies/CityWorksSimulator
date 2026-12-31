class_name SeenCalls
extends Node3D
## Who comes when the radio sends somebody to a place near a player. A patrol car stops at a signal that is dark or
## flashing and its officer directs traffic there; the officer at a crash gets out and talks to the drivers; an engine
## comes to wires on the ground, to a car hit by a train and to people who called for one; a ladder truck comes along to
## a fire alarm. They come by road from out of sight, do their part, walk back and drive off.
##
## Whoever runs the streets there sends them. The others see the same vehicles in the traffic and the same people, see
## Works.roots, and hear the same words, see Air.tell. Nothing comes where a player has a job in hand.

const REACH := 300.0                 # metres from a player within which a call is seen
const LOST := 430.0                  # and beyond which nobody sees it any more
const MOST := 2                      # places at a time that somebody is sent to
const NOTICE := [15.0, 35.0]         # seconds until somebody has telephoned about a signal
const LONG := 90.0                   # one that has been out for so long has an officer already
const FLASHING := 200.0              # an officer stays so long at one that flashes; at a dark one until it runs again
const REST := 900.0                  # and nobody is sent to the same one again for so long
const TALK := 16.0                   # with each driver
const ROOM := 65.0                   # around somebody's job

var game: Game
var by_chance := not GameState.automated
var scenes: Array[Dictionary] = []   # {kind, at, site, nr, say, units, crew, stage, t, ...}
var last := {}                       # what came of the one before, for the test
var _since := {}                     # site id -> when it was first seen not to run
var _due := {}                       # site id -> when somebody will have called about it
var _had := {}                       # site id -> until when nobody goes there again
var _left: Array[Node3D] = []        # people who stay when the others go, until nobody looks
var _clock := 0.0
var _t := 1.0
var _all := 0.0
var _rng := RandomNumberGenerator.new()


func setup(g: Game) -> void:
	game = g
	Dice.shake(_rng, "seen calls")
	game.crashes.sender = car_to
	game.crashes.leaves = _takes_over
	var before := game.crashes.kept
	game.crashes.kept = func(e: Dictionary) -> bool: return before.is_valid() and before.call(e) or _walks_back(e)
	game.watch.sent.connect(_ladder)


func _traffic() -> Traffic:
	return game.main.traffic


## Whether scenes may be made here at all: somebody else does it where they run the streets.
func _may() -> bool:
	return game.started and not game._moving and Party.led == 0 and not game.work.practice


func _process(delta: float) -> void:
	_clock += delta
	_t -= delta
	if _t > 0.0 or game == null:
		return
	var dt := 0.25 if not scenes.is_empty() else 1.0
	_t = dt
	if not _may():
		if not scenes.is_empty() or not _left.is_empty():
			clear()
		return
	for r: Dictionary in scenes.duplicate():
		_live(r, dt)
	for n: Node3D in _left.duplicate():
		if _unseen(n.global_position, 40.0, 160.0):
			_left.erase(n)
			n.queue_free()
	_all -= dt
	if _all <= 0.0:
		_all = 2.0
		_crashes()
		if by_chance and not game.air.manned:
			_signals()


## The player goes somewhere else, or somebody else runs the streets now.
func clear() -> void:
	for r: Dictionary in scenes.duplicate():
		_end(r, true)
	for n in _left:
		if is_instance_valid(n):
			n.queue_free()
	_left.clear()


# ---------------------------------------------------------------- where

func _unseen(at: Vector3, least: float, far: float) -> bool:
	var t := _traffic()
	return t.foci.unseen(at, t.focus, t.facing, least, far)


func _gap(at: Vector3) -> float:
	return _traffic().foci.gap(at, _traffic().focus)


## Whether a player has something to do there: their own job, that of another, or what stands in the street for it.
func taken(at: Vector3, room := ROOM) -> bool:
	var j: Dictionary = game.work.active
	if not j.is_empty():
		var p: Variant = game.spot(j).get("at")
		if p is Vector3 and _flat(p, at) < room:
			return true
	if game.trade == "police":
		# An officer has these on the list, and goes there alone.
		for o: Dictionary in game.work.open:
			var p: Variant = game.spot(o).get("at")
			if p is Vector3 and _flat(p, at) < room:
				return true
	if Party.on:
		for id: int in Party.mates:
			if Party.doing.get(id, [""])[0] != "" and _flat(Party.mates[id].place(), at) < room:
				return true
		if Party.works.obstacles().any(func(q: Array) -> bool: return _flat(q[0], at) < room):
			return true
	return false


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A place at the curb just past a junction for a vehicle of this length, where it holds nobody up: {lane, s, at, dir,
## parks}, or {} when there is none.
func curb_by(s: SignalSite, long: float) -> Dictionary:
	var t := _traffic()
	var seen := {}
	var best := {}
	for a: Dictionary in s.approaches:
		for x: Dictionary in a.lanes:
			for w: Dictionary in t.lane(int(x.id)).next:
				if seen.has(int(w.to)):
					continue
				seen[int(w.to)] = true
				var l := t.lane(int(w.to))
				if l.right >= 0 or t.closed.has(l.id) or t.rules.has(l.id) or t.bus_lanes.has(l.id) or not l.rail.is_empty() or t.net.edges[l.edge].cls == "ramp":
					continue
				for from: float in [22.0, 32.0, 44.0]:
					var q := _curb_at(l, from + long, long)
					if not q.is_empty() and (best.is_empty() or q.worth > best.worth):
						best = q
	return best


func _curb_at(l: Traffic.Lane, s: float, long: float) -> Dictionary:
	var t := _traffic()
	if s > minf(l.length, float(t.net.lanes[l.id].split)) - 14.0:
		return {}
	if l.walks.any(func(q: Array) -> bool: return s > float(q[0]) - 12.0 and s - long < float(q[2]) + 4.0):
		return {}
	var p := Traffic.along(l.pts, l.cum, s - long * 0.5)
	var at: Vector3 = p[0]
	var right: Vector3 = (p[1] as Vector3).cross(Vector3.UP).normalized()
	for q: Array in _trucks():
		if _flat(q[0], at) < 24.0:
			return {}                # somebody would not get out
	if game.bus.net != null and game.bus.net.stops.any(func(b: Dictionary) -> bool: return _flat(b.p, at) < 18.0 + long):
		return {}
	var parks := Traffic.aside(t.net.edges[l.edge].cls)
	for q: Array in CarView.parked:
		var to: Vector3 = (q[1].origin if q[1] is Transform3D else q[1]) - at - right * parks
		if absf(to.dot(right)) < 2.2 and absf(to.dot(p[1])) < long * 0.5 + 3.5:
			parks = 0.5              # beside a row of parked cars it stands in the lane
			break
	return {"lane": l.id, "s": s, "at": at, "dir": p[1], "right": right, "parks": parks, "worth": (4.0 if parks > 1.0 else 0.0) + (2.0 if l.left >= 0 else 0.0) - s * 0.02 + _rng.randf() * 0.5}


## Everybody's vehicle: [where, whether somebody sits in it and it stands].
func _trucks() -> Array:
	var t := game.truck
	var out := [[t.global_position, game.player.truck != null and absf(t.speed) < 0.5]] if is_instance_valid(t) else []
	for m: Mate in Party.mates.values():
		if is_instance_valid(m):
			out.append([m.truck_at.origin, m.driving and absf(m.speed) < 0.5])
	return out


## A corner of the junction, on the sidewalk, nearest to a place.
func _corner(s: SignalSite, by: Vector3) -> Vector3:
	var out := Vector3.INF
	for c: Dictionary in s.d.crosswalks:
		for q: Array in [[c.a, c.b], [c.b, c.a]]:
			var k := Vector3(q[0][0], q[0][1], q[0][2])
			k += (k - Vector3(q[1][0], q[1][1], q[1][2])).normalized() * 1.9
			if out == Vector3.INF or k.distance_squared_to(by) < out.distance_squared_to(by):
				out = k
	if out != Vector3.INF:
		out.y = game.main.world.ground(out, out.y, out.y + 1.2)
	return out


# ---------------------------------------------------------------- vehicles and people

func _unit(kind: String, to: Vector3, wait := 0.0) -> CrashUnit:
	var u := CrashUnit.of(kind, _traffic(), game.signals)
	u.strict = true
	u.cleared = false
	u._again = wait
	u.place = to
	add_child(u)
	return u


## One that has only to drive somewhere, from out of sight: whoever asks for it has its lights and its siren. Null when no
## street leads there from where nobody looks.
func car_to(at: Vector3, kind := "police") -> Traffic.Car:
	var u := CrashUnit.new()
	u.kind = kind
	u.traffic = _traffic()
	u.strict = true
	u.least = 10.0 if kind == "police" else 45.0
	var c: Traffic.Car = null
	if u.to_address(at):
		c = u.engine
	u.engine = null
	u.free()
	return c


func _walker(r: Dictionary, role: String, seed_: int, by: Traffic.Car, side: float) -> PlayerCrash.Walker:
	var w := PlayerCrash.Walker.new()
	w.who = Human.make(seed_, role)
	w.world = game.main.world
	w.add_child(w.who)
	add_child(w)
	var from := by.pos + by.dir.cross(Vector3.UP).normalized() * side
	from.y = game.main.world.ground(from, from.y, from.y + 2.0)
	w.from = from
	w.global_position = from
	w.look = from + by.dir
	r.crew.append(w)
	return w


func _go(w: PlayerCrash.Walker, to: Vector3, look: Vector3) -> void:
	w.way = [to]
	w.look = look
	w.pace = clampf(w.global_position.distance_to(to) / 12.0, 1.4, 2.6)


## What the others are shown: the figures alone, or they would glide and not walk.
func scenery() -> Array:
	var out := []
	for r: Dictionary in scenes:
		for w: PlayerCrash.Walker in r.crew:
			if is_instance_valid(w) and w.visible:
				out.append(w.who)
	for n in _left:
		out.append(n.get_child(0))
	return out


## Drivers look out for people who walk about in the street.
func obstacles() -> Array:
	var out := []
	for r: Dictionary in scenes:
		for w: PlayerCrash.Walker in r.crew:
			if is_instance_valid(w) and w.visible and not w.there():
				out.append([w.global_position, 0.5])
	return out


# ---------------------------------------------------------------- a scene from its beginning to its end

func _open(kind: String, at: Vector3, more := {}) -> Dictionary:
	var r := {"kind": kind, "at": at, "site": null, "nr": 0, "say": Callable(), "units": [], "crew": [], "stage": "coming", "t": 0.0, "all": 0.0, "spot": {}, "stuck": 0.0, "e": {}, "p": null, "told": false}
	r.merge(more, true)
	scenes.append(r)
	return r


func _live(r: Dictionary, dt: float) -> void:
	r.t += dt
	r.all += dt
	if _gap(r.at) > LOST:
		_end(r, true)
		return
	var u: CrashUnit = r.units[0] if not r.units.is_empty() else null
	match r.stage:
		"coming":
			if u.engine == null:
				if r.t > 35.0 or not _wanted(r):
					_end(r, true)
				return
			if not r.told:
				r.told = true
				if r.say.is_valid():
					r.nr = r.say.call()
			_to_curb(r, u)
			if not _wanted(r) or r.t > 200.0:
				_back(r)
			elif u.there:
				_stage(r, "work")
				if r.nr != 0:
					game.air.tell("scene", [""], r.nr)
				_begin(r, u.engine)
		"work":
			if u != null and (u.engine == null or u.engine not in _traffic().cars):
				_back(r)
			elif not _wanted(r) or _boxed_in(r, dt):
				_back(r)
			else:
				_work(r)
		"back":
			var home := true
			for w: PlayerCrash.Walker in r.crew:
				if w.there():
					w.visible = false
				home = home and w.there()
			# Not out in front of somebody who is just coming by.
			if home and (r.t > 40.0 or u == null or u.engine == null or _free_behind(u.engine)):
				_end(r, false)


func _stage(r: Dictionary, what: String) -> void:
	r.stage = what
	r.t = 0.0


## In to the curb over the last stretch.
func _to_curb(r: Dictionary, u: CrashUnit) -> void:
	if r.spot.is_empty():
		return
	var c := u.engine
	if c.link.is_empty() and c.lane == r.spot.lane and c.s < float(r.spot.s) + 3.0 and c.s > float(r.spot.s) - 26.0:
		c.parks = r.spot.parks


func _free_behind(c: Traffic.Car) -> bool:
	if c.lane < 0 or not c.link.is_empty():
		return true
	return not _traffic().lane(c.lane).cars.any(func(q: Traffic.Car) -> bool: return q != c and q.v > 2.0 and q.s < c.s + 1.0 and q.s > c.s - 40.0)


## A player who sits in a vehicle right beside it and gets nowhere: whoever stands there makes room.
func _boxed_in(r: Dictionary, dt: float) -> bool:
	var near := false
	for u: CrashUnit in r.units:
		if u.engine != null:
			near = near or _trucks().any(func(q: Array) -> bool: return q[1] and _flat(q[0], u.engine.pos) < u.engine.length * 0.5 + 5.5)
	r.stuck = r.stuck + dt if near else 0.0
	return r.stuck > 10.0


## Whether there is still something to do for them.
func _wanted(r: Dictionary) -> bool:
	match r.kind:
		"signal": return r.site.cab.mode != Cabinet.NORMAL and not taken(r.site.at) or r.stage == "work" and game.police.details.list.has(r.site.id) and not taken(r.site.at)
		"run": return not taken(r.at)
		"wires": return r.e in game.crashes.events
		"ladder": return game.watch.state(r.p.id) in ["coming", "there"]
	return true


func _begin(r: Dictionary, c: Traffic.Car) -> void:
	match r.kind:
		"signal":
			var w := _walker(r, "traffic", r.site.id * 31 + 7, c, -1.6)
			_go(w, _middle(r.site), r.site.at + c.dir * 9.0)
		"run":
			var to := _corner(r.site, c.pos)
			if to == Vector3.INF:
				to = c.pos + c.dir.cross(Vector3.UP) * 6.0
			for i in 2:
				var w := _walker(r, "firefighter", r.site.id * 17 + i, c, 1.9)
				w.global_position -= c.dir * 1.4 * i
				w.from = w.global_position
				var beside := (w.from - to).normalized().rotated(Vector3.UP, 0.7 - 1.4 * i) * 1.3
				_go(w, to + Vector3(beside.x, 0, beside.z), to)
			r.stay = _rng.randf_range(50.0, 85.0)
		"wires":
			for i in 2:
				var w := _walker(r, "firefighter", int(r.e.nr) * 17 + i, c, 1.9 if i == 0 else -1.9)
				var to: Vector3 = game.crashes.nearest(r.e, w.from)
				var far := clampf(w.from.distance_to(to) - 3.2 - 1.6 * i, 0.5, 45.0)
				_go(w, w.from + (to - w.from).normalized() * far, to)
			r.stay = _rng.randf_range(80.0, 120.0)


func _middle(s: SignalSite) -> Vector3:
	return Vector3(s.at.x, game.main.world.ground(s.at, s.at.y, s.at.y + 2.0), s.at.z)


func _work(r: Dictionary) -> void:
	match r.kind:
		"signal":
			var d := game.police.details
			var w: PlayerCrash.Walker = r.crew[0]
			if not r.has("posted"):
				if w.there():
					r.posted = d.send(r.site)
					r.t = 0.0
					w.visible = not r.posted
			elif not d.list.has(r.site.id) or r.site.cab.mode == Cabinet.FLASH and r.t > FLASHING:
				_back(r)
		"crash": _with_drivers(r)
		"run", "wires":
			if r.t > r.stay:
				_back(r)


## They have done what they came for: back to the vehicle.
func _back(r: Dictionary) -> void:
	if r.kind == "signal" and r.has("posted"):
		if r.posted:
			game.police.details.recall(r.site)
		r.crew[0].visible = true
	for w: PlayerCrash.Walker in r.crew:
		_go(w, w.from, w.from)
	_stage(r, "back")


func _end(r: Dictionary, at_once: bool) -> void:
	scenes.erase(r)
	if r.kind == "signal":
		_had[r.site.id] = _clock + REST
		if r.get("posted", false) and game.police.details.list.has(r.site.id):
			game.police.details.recall(r.site)
	for w: PlayerCrash.Walker in r.crew:
		if is_instance_valid(w):
			w.queue_free()
	for u: CrashUnit in r.units:
		if is_instance_valid(u):
			u.leave()
	if r.nr != 0:
		game.air.tell("clear", [at_once or r.get("posted") == null and r.kind == "signal"], r.nr)
	last = {"kind": r.kind, "secs": r.all, "at_once": at_once}


# ---------------------------------------------------------------- signals that are dark or flash

func _signals() -> void:
	if _all_sites():
		return
	for s: SignalSite in game.signals.awake:
		if not _since.has(s.id) or scenes.size() >= MOST:
			continue
		if not _due.has(s.id):
			_due[s.id] = _clock + _rng.randf_range(NOTICE[0], NOTICE[1])
		if _clock > float(_due[s.id]) and _clock > float(_had.get(s.id, 0.0)) and _gap(s.at) < REACH:
			if not officer_to(s, _clock - float(_since[s.id]) > LONG):
				_due[s.id] = _clock + 10.0


## Which signals do not run, and since when. True while the city has none.
func _all_sites() -> bool:
	for s: SignalSite in game.signals.corners:
		if s.cab.mode == Cabinet.NORMAL:
			_since.erase(s.id)
			_due.erase(s.id)
		elif not _since.has(s.id):
			_since[s.id] = _clock
	return _since.is_empty()


## For a dispatcher who has sent somebody there, and has said so: false when nobody would see it, or no car can go.
func officer_for(at: Vector3) -> bool:
	if _gap(at) > REACH:
		return false
	for s: SignalSite in game.signals.awake:
		if s.at.distance_squared_to(at) < 900.0 and s.cab.mode != Cabinet.NORMAL:
			return officer_to(s, false, true)
	return false


## A patrol car to a signal that does not run. With `before` they have been there for a while, if nobody sees that they
## have not; `told` when it is on the air already. False when nobody can go.
func officer_to(s: SignalSite, before := false, told := false) -> bool:
	if not _may() or s.cab.mode == Cabinet.NORMAL or Hybrid.is_one(s.d) or s.catch_up > 0 or taken(s.at) or _traffic().officers.has(int(s.d.node)):
		return false
	if game.crashes.events.any(func(e: Dictionary) -> bool: return e.site == s) or scenes.any(func(r: Dictionary) -> bool: return r.at.distance_to(s.at) < 60.0):
		return false
	var q := curb_by(s, Vehicles.LENGTH.police)
	if q.is_empty():
		return false
	var state := "dark" if s.cab.mode == Cabinet.DARK else "flash"
	var name_: String = s.d.name
	var unit := game.air.desk._free("Police")
	var r: Dictionary
	if before and _unseen(q.at, 90.0, 200.0) and _unseen(s.at, 90.0, 200.0):
		var c := _stands(q, "police")
		if c != null:
			r = _open("signal", s.at, {"site": s, "spot": q, "told": true, "stage": "work"})
			var u := CrashUnit.of("police", _traffic(), game.signals)
			u.there = true
			u.engine = c
			add_child(u)
			r.units.append(u)
			_begin(r, c)
			r.crew[0].way.clear()
			r.crew[0].global_position = _middle(s)
			r.nr = game.air.tell("signal", [name_, state, unit, true])
			return true
	r = _open("signal", s.at, {"site": s, "spot": q, "told": told, "say": func() -> int: return game.air.tell("signal", [name_, state, unit, false])})
	r.units.append(_sent_to(q, "police"))
	return true


func _sent_to(q: Dictionary, kind: String) -> CrashUnit:
	var l := _traffic().lane(q.lane)
	# It stops a little before the place it is given.
	var u := _unit(kind, Traffic.along(l.pts, l.cum, minf(l.length, float(q.s) - Vehicles.LENGTH[kind] * 0.5 + 11.0))[0])
	u.near = 18.0
	u.patience = 4.0
	return u


## One that stands at the curb already.
func _stands(q: Dictionary, kind: String) -> Traffic.Car:
	var t := _traffic()
	var c := t.beacon_car(q.lane, q.at, q.s, kind)
	if c == null:
		return null
	c.v = 0.0
	c.trouble = 1.0
	c.lat = q.parks
	c.parks = q.parks
	c.dodge = q.parks
	c.pos = Vector3.ZERO
	t._place(c)
	c.old_pos = c.pos
	c.old_dir = c.dir
	return c


# ---------------------------------------------------------------- engines

## An engine to somebody near a player who has called for one. False when there is no place for it just now.
func run() -> bool:
	if not _may() or not scenes.is_empty() or game.air.manned or game.fire.engine != null:
		return false
	var near: Array = game.signals.awake.filter(func(s: SignalSite) -> bool:
		var far := _gap(s.at)
		return not Hybrid.is_one(s.d) and s.cab.mode == Cabinet.NORMAL and far > 50.0 and far < 220.0 and game.air.desk.talk.knows("Fire", s.d.name) and not taken(s.at) and not game.crashes.events.any(func(e: Dictionary) -> bool: return e.site.at.distance_to(s.at) < 90.0))
	near.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return _gap(a.at) < _gap(b.at))
	for s: SignalSite in near.slice(0, 5):
		if engine_run(s):
			return true
	return false


func engine_run(s: SignalSite) -> bool:
	var q := curb_by(s, Vehicles.LENGTH.engine)
	if q.is_empty() or taken(q.at):
		return false
	var name_: String = s.d.name
	var unit := game.air.desk._free("Fire", "Engine")
	var r := _open("run", s.at, {"site": s, "spot": q, "say": func() -> int: return game.air.tell("run", [name_, "run", unit])})
	r.units.append(_sent_to(q, "engine"))
	# Whoever called waits at the corner, if nobody sees them come from nowhere.
	var at := _corner(s, q.at)
	if at != Vector3.INF and _unseen(at, 45.0, 170.0):
		var n: Node3D = game.peds.stander(at, q.at - at)
		add_child(n)
		_left.append(n)
	return true


## An engine to a crash with wires on the ground, or with a train. `say` puts it on the air once it is on its way.
func engine_to(e: Dictionary, say: Callable) -> void:
	if not _may():
		return
	var at := game.crashes.middle(e)
	var r := _open("wires", at, {"site": e.site, "e": e, "say": say})
	var u := _unit("engine", at)
	r.units.append(u)


## The ladder truck of the company that is sent to a fire alarm. The engine is AlarmWatch's.
func _ladder(p: Premises.Place) -> void:
	if not _may() or game.air.manned or game.trade == "engine" or not "Ladder" in game.air.company(p) or _gap(p.gate(-3.0)) > 220.0:
		return
	var r := _open("ladder", p.gate(-3.0), {"p": p})
	r.units.append(_unit("ladder", p.gate(-3.0), 9.0))


# ---------------------------------------------------------------- the officer at a crash

func _crashes() -> void:
	for e: Dictionary in game.crashes.events:
		if e.came > 0.0 and e.police != null and not e.kept and not e.has("now") and not e.has("officer") and e.settled and e.t > 10.0:
			e.officer = true
			var r := _open("crash", game.crashes.middle(e), {"site": e.site, "e": e, "stage": "work", "told": true, "talked": 0, "until": 0.0})
			_walker(r, "police", int(e.nr) * 31 + 5, e.police, -1.6)


func _with_drivers(r: Dictionary) -> void:
	var e: Dictionary = r.e
	var w: PlayerCrash.Walker = r.crew[0]
	if e not in game.crashes.events or e.kept or e.police == null or e.t > e.came + e.stay - 14.0:
		_back(r)
		return
	if not w.there() or r.t < r.until:
		return
	var drivers: Array = e.people.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n.visible)
	if r.talked < drivers.size():
		var n: Node3D = drivers[r.talked]
		_go(w, n.global_position + (w.global_position - n.global_position).normalized() * 1.3, n.global_position)
	elif r.talked == drivers.size():
		# And a look at the cars.
		var at: Vector3 = game.crashes.nearest(e, w.global_position)
		var off := (w.global_position - at) * Vector3(1, 0, 1)
		_go(w, at + off.normalized() * minf(off.length(), 3.4), at)
	else:
		return
	r.talked += 1
	r.until = r.t + TALK + w.global_position.distance_to(w.way[0]) / w.pace


func _of(e: Dictionary) -> Dictionary:
	for r: Dictionary in scenes:
		if r.kind == "crash" and is_same(r.e, e):
			return r
	return {}


## The crash would be over, but its officer is still on the way back.
func _walks_back(e: Dictionary) -> bool:
	return e.came > 0.0 and e.t > e.came + e.stay and e.t < e.came + e.stay + 30.0 and not _of(e).is_empty()


## The street is clear while the officer is still out: from here on the car is theirs. False when it may go.
func _takes_over(e: Dictionary) -> bool:
	var r := _of(e)
	if r.is_empty() or e.police not in _traffic().cars or _gap(e.police.pos) > 300.0:
		return false
	var u := CrashUnit.of("police", _traffic(), game.signals)
	u.bar = true
	u.there = true
	u.engine = e.police
	add_child(u)
	r.units.append(u)
	return true
