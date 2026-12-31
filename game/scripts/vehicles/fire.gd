class_name FireRuns
extends Node3D
## Fire engines on a call. Each carries an emitter that flashes ahead of it, and a signal with a detector on
## its mast arm gives it the green from a quarter of a mile away: if the detector and its card work.

const STUCK := 25.0                 # seconds a siren goes on when what it is on stands still
const RANGE := 460.0                # how far off a detector picks the emitter up, metres

var traffic: Traffic
var signals: Signals
var game: Game
var kind := "engine"                # the sort of vehicle: EmsRuns sends another
var strict := false                  # it starts out of sight of every player, or not at all
var least := 10.0                    # metres of its last street before the door: with more it does not stop in the junction
var engine: Traffic.Car
var passed: Array = []              # signals the engine has come by: [site, had the green, its speed]
var _node: Node3D
var _lights: Array = []
var _siren: AudioStreamPlayer3D
var _due := 150.0
var _next: SignalSite
var goal: SignalSite                # the signal a passing engine is sent through
var _door := Vector3.INF           # where the engine is going, when it has an address
var _called := Vector3.INF         # and the address as it was given
var turnout: Turnout                # what plays an engine leaving its station
var rolling: Node3D                 # an engine that is not in the traffic yet: it has the lights
var wail := false                   # and whether its siren is on
var _rng := RandomNumberGenerator.new()


func setup(t: Traffic, s: Signals) -> void:
	traffic = t
	signals = s
	Dice.shake(_rng, "fire engines")
	_node = Node3D.new()
	_node.visible = false
	add_child(_node)
	_dress()
	_siren = AudioStreamPlayer3D.new()
	_siren.stream = Sounds.siren()
	Sounds.out_loud(_siren)
	_siren.pitch_scale = 0.82
	_node.add_child(_siren)


func _dress() -> void:
	var l: float = Vehicles.LENGTH.engine * 0.5
	for q: Array in [[Vector3(-0.72, 3.22, -l + 1.2), 0], [Vector3(0.72, 3.22, -l + 1.2), 1], [Vector3(0, 3.22, -l + 1.2), 2], [Vector3(-0.8, 1.35, -l - 0.05), 1], [Vector3(0.8, 1.35, -l - 0.05), 0], [Vector3(-0.95, 3.0, l + 0.02), 0], [Vector3(0.95, 3.0, l + 0.02), 1]]:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.62, 0.17, 0.34) if q[0].y > 3.1 else Vector3(0.24, 0.12, 0.05)
		var m := StandardMaterial3D.new()
		var col := Color(1.0, 0.03, 0.02) if q[1] < 2 else Color(0.9, 0.95, 1.0)
		m.albedo_color = col * 0.35
		m.emission_enabled = true
		m.emission = col
		b.material = m
		mi.mesh = b
		mi.position = q[0]
		_node.add_child(mi)
		var o: OmniLight3D = null
		if q[0].y > 3.1 and q[1] < 2:
			o = OmniLight3D.new()
			o.position = q[0] + Vector3(0, 0.3, 0)
			o.omni_range = 18.0
			o.light_color = col
			_node.add_child(o)
		_lights.append([m, q[1], o])


## An engine that will come through a signal on one of its approaches, from as far back as the streets allow.
func send(s: SignalSite, phase: int, far := 385.0) -> bool:
	if Party.works.ask_engine(["pass", s.id, phase]):
		return true
	if engine != null or rolling != null:
		return false
	for a: Dictionary in s.approaches:
		if int(a.phase) != phase:
			continue
		for x: Dictionary in a.lanes:
			var l := traffic.lane(int(x.id))
			if not l.next.any(func(w: Dictionary) -> bool: return w.mv == "T"):
				continue
			var from := far
			for k in 4:
				if l.length > from + 6.0:
					break
				var up := _before(l)
				if up == null:
					break
				from -= l.length
				l = up
			for more: float in [0.0, 14.0, -14.0, 28.0, -28.0, 45.0, 65.0, 90.0, 120.0, 150.0]:
				var there: Vector3 = Traffic.along(l.pts, l.cum, maxf(6.0, l.length - from + more))[0]
				if traffic.foci.gap(there, traffic.focus) > Traffic.DROP - 25.0:
					continue
				var c := traffic.beacon_car(l.id, Vector3(0, -9999, 0), maxf(6.0, l.length - from + more), kind)
				if c != null:
					engine = c
					goal = s
					passed.clear()
					_next = null
					return true
	return false


## An engine to a building, from as far off as there are streets in use. Of the ways there it takes the one
## with the most signals that can see its emitter, and it stops at the drive.
func to_address(door: Vector3) -> bool:
	_called = door
	if Party.works.ask_engine(["to", door]):
		_door = door
		return true
	if rolling != null:
		return false
	var station: Stage = turnout.house(door) if turnout else null
	if engine != null:
		if engine in traffic.cars:
			traffic.pull(engine)
		clear()
	var ways := []
	for q: Array in traffic.about():
		var l := traffic.lane(q[0])
		var near := 30.0
		var from := -1.0
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(door, l.pts[i], l.pts[i + 1])
			var d := Vector2(p.x - door.x, p.z - door.z).length()
			if d < near:
				near = d
				from = l.cum[i] + l.pts[i].distance_to(p)
		if from > least:
			ways.append([near, l, from])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if ways.is_empty():
		return false
	var into := {}                     # lane -> what leads into it: [lane, which of its ways]
	for q: Array in traffic.about():
		var o := traffic.lane(q[0])
		for i in o.next.size():
			into.get_or_add(o.next[i].to, []).append([o, i])
	if station != null and _from_station(station, ways, into):
		return true
	for way: Array in ways.slice(0, 3):
		var goal: Vector3 = Traffic.along(way[1].pts, way[1].cum, way[2])[0]
		# Every way back from the door: [lane, metres from its start to the door, the route, signals that see it].
		var open := [[way[1], way[2], {}, 0]]
		var starts := []
		var n := 0
		while n < open.size() and n < 1500:
			var q: Array = open[n]
			n += 1
			# On a long road without a junction it starts out from the middle of it.
			for back: float in [6.0, 60.0, 120.0] + ([q[1] - 420.0, q[1] - 260.0] if q[1] > 560.0 else []):
				var there: Vector3 = Traffic.along(q[0].pts, q[0].cum, back)[0]
				if back < q[0].length - 20.0 and q[1] - back > 70.0 and traffic.foci.gap(there, traffic.focus) < Traffic.DROP - 25.0:
					# Rather from where no player sees it appear, and for some only from there.
					var seen := not traffic.foci.unseen(there, traffic.focus, traffic.facing, 120.0, 260.0)
					if not (seen and strict):
						starts.append([_worth(q[3], q[1] - back) - (1e6 if seen else 0.0), q, back])
			if q[1] > 700.0:
				continue
			for w: Array in into.get(q[0].id, []):
				var o: Traffic.Lane = w[0]
				if q[2].has(o.id) or o.id == way[1].id:
					continue
				var route: Dictionary = q[2].duplicate()
				route[o.id] = w[1]
				var sees: bool = o.site != null and o.site.evp.has(int(o.ap.get("phase", 0)))
				open.append([o, q[1] + o.length, route, q[3] + int(sees)])
		starts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		for s: Array in starts.slice(0, 12):
			var c := traffic.beacon_car(s[1][0].id, goal, s[2], kind)
			if c != null:
				c.route = s[1][2]
				c.want = int(c.route.get(c.lane, c.want))
				engine = c
				_door = goal
				passed.clear()
				_next = null
				return true
	return false


## How good a place to start from is, by the signals on the way that see it and how far it is.
func _worth(seen: int, metres: float) -> float:
	return seen * 1000.0 - absf(metres - 420.0)


## Places to join the streets in front of a station: [lane, how far along it], the nearest first.
func _gates(station: Stage) -> Array:
	var p := station.place
	var front := p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1])
	var out := []
	for q: Array in traffic.about():
		var l := traffic.lane(q[0])
		for i in l.pts.size() - 1:
			var c := Geometry3D.get_closest_point_to_segment(front, l.pts[i], l.pts[i + 1])
			var d := Vector2(c.x - front.x, c.z - front.z).length()
			# Far enough down its lane to have turned into it by then.
			if d < 22.0 and c.distance_to(l.pts[i]) > 0.01 and l.cum[i] + l.pts[i].distance_to(c) + 40.0 < l.length:
				out.append([l, l.cum[i] + l.pts[i].distance_to(c) + 12.0, d])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	return out


## An engine from a station the player is near, by the shortest way.
func _from_station(station: Stage, ways: Array, into: Dictionary) -> bool:
	var gates := {}
	for g: Array in _gates(station):
		if not gates.has(g[0].id):
			gates[g[0].id] = g[1]
	for way: Array in ways.slice(0, 3):
		var to: Vector3 = Traffic.along(way[1].pts, way[1].cum, way[2])[0]
		var open := [[way[1], way[2], {}]]
		var seen := {}
		while not open.is_empty() and seen.size() < 1500:
			var best := 0
			for i in open.size():
				if open[i][1] < open[best][1]:
					best = i
			var q: Array = open.pop_at(best)
			var id: int = q[0].id
			if seen.has(id):
				continue
			seen[id] = true
			if gates.has(id) and q[1] - gates[id] > 40.0:
				return turnout.go(station, [id, gates[id], q[2], to])
			if q[1] > 1500.0:
				break
			for w: Array in into.get(id, []):
				if not seen.has(w[0].id):
					var route: Dictionary = q[2].duplicate()
					route[w[0].id] = w[1]
					open.append([w[0], q[1] + w[0].length, route])
	return false


## A call too far away to be followed: an engine leaves all the same, and is lost sight of.
func answer(door: Vector3) -> void:
	if Party.on and Party.led != 0:
		return
	if engine != null or rolling != null or turnout == null:
		return
	var station := turnout.house(door)
	if station == null:
		return
	var gates := _gates(station)
	if not gates.is_empty():
		turnout.go(station, [gates[0][0].id, gates[0][1], {}, Vector3.INF])


## The engine has pulled out into its lane: from here on it is one of the cars. False while there is no room.
func take(start: Array, v: float) -> bool:
	var there: bool = start[3] != Vector3.INF
	var c := traffic.beacon_car(start[0], start[3] if there else Vector3(0, -9999, 0), start[1], kind)
	if c == null:
		return false
	c.v = v
	c.route = start[2]
	c.want = int(c.route.get(c.lane, c.want))
	engine = c
	_door = start[3]
	passed.clear()
	_next = null
	return true


## The engine sent to an address stands in front of it.
func at_door() -> bool:
	return engine != null and _door != Vector3.INF and engine.v < 0.4 and engine.pos.distance_to(_door) < (34.0 if traffic.led else 24.0)


## Where an engine is wanted just now, or INF.
func address() -> Vector3:
	if turnout and turnout.state in ["muster", "out"] and not turnout._shown:
		return _called if turnout._start[3] != Vector3.INF else Vector3.INF
	return _called if engine != null and _door != Vector3.INF else Vector3.INF


## It goes home, with its lights off, as any other vehicle.
func leave() -> void:
	if Party.works.ask_engine(["leave", _called]):
		_door = Vector3.INF
		return
	if engine != null and engine in traffic.cars:
		engine.beacon = false
		traffic.beacons.erase(engine)
	clear()


## The lane that leads straight into this one.
func _before(l: Traffic.Lane) -> Traffic.Lane:
	for q: Array in traffic.about():
		var o := traffic.lane(q[0])
		for w: Dictionary in o.next:
			if w.to == l.id and w.mv == "T":
				return o
	return null


func clear() -> void:
	engine = null
	goal = null
	_door = Vector3.INF
	_node.visible = false
	_siren.stop()
	if turnout and turnout.state in ["muster", "out"]:
		turnout.drop()


func _process(delta: float) -> void:
	_due -= delta
	if rolling != null:
		_node.visible = true
		_node.global_transform = rolling.global_transform
		if wail != _siren.playing:
			_siren.playing = wail
		_blink()
		return
	if engine == null:
		if _node.visible:
			# What was rolling is gone: its station was taken down, or whoever sent it has left.
			_node.visible = false
			_siren.stop()
		if _due < 0.0 and not traffic.led and game != null and game.started and not GameState.automated:
			var for_job := str(game.jobs.active.get("kind", "")).begins_with("evp")
			_due = _rng.randf_range(50.0, 90.0) if for_job else _rng.randf_range(300.0, 700.0)
			# Mostly it is wanted near here, and stops. Now and then it only comes past on its way to somewhere else.
			if not for_job and _rng.randf() < 0.7 and game.seen.run():
				return
			var near: Array = signals.awake.filter(func(s: SignalSite) -> bool: return not s.evp.is_empty() and traffic.foci.gap(s.at, traffic.focus) < 260.0)
			if not near.is_empty():
				near.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return traffic.foci.gap(a.at, traffic.focus) < traffic.foci.gap(b.at, traffic.focus))
				var s: SignalSite = near[0]
				send(s, s.evp.keys()[_rng.randi() % s.evp.size()])
		return
	if engine not in traffic.cars:
		clear()
		return
	_node.visible = true
	_node.global_transform = traffic.shown_at(engine)
	# One that is stuck stops wailing until it gets on.
	var on := not at_door() and engine.stopped < STUCK
	if on != _siren.playing:
		_siren.playing = on
	_blink()
	_flash()


func _blink() -> void:
	var t := Dice.msec() / 1000.0
	for q: Array in _lights:
		var on: bool = fmod(t * 1.8 + q[1] * 0.5, 1.0) < 0.5 and (GameState.reduce_flashing or fmod(t * 8.0, 1.0) < 0.6)
		q[0].emission_energy_multiplier = 8.0 if on else 0.05
		if q[2] != null:
			q[2].light_energy = (7.0 if on else 0.0) * (1.0 if GameState.night > 0.2 else 0.3)


## The emitter, seen by every detector ahead that it points at.
func _flash() -> void:
	for q: Array in shine(engine.pos, engine.dir):
		if q[0] != _next:
			_next = q[0]
			passed.append([q[0], q[1], engine.v])


## An emitter at a place, pointing one way: lights every detector that sees it. Gives the signals it stands at now
## and whether each shows it a green: the player's ambulance has one too.
func shine(pos: Vector3, dir: Vector3) -> Array:
	var at := []
	for s in signals.awake:
		for a: Dictionary in s.approaches:
			var q := int(a.phase)
			var h := Vector3(a.heading[0], 0, a.heading[1])
			var to := Vector3(a.stop[0] - pos.x, 0, a.stop[2] - pos.z)
			var ahead := to.dot(h)
			if dir.dot(h) < 0.9 or ahead > RANGE or ahead < -6.0 or absf(to.dot(Vector3(-h.z, 0, h.x))) > 16.0 + ahead * 0.06:
				continue
			if s.evp.has(q):
				s.evp_seen[q] = 1.5
			if ahead < 1.0 and not Hybrid.is_one(s.d):
				at.append([s, s.aspect(a) in ["G", "GA"]])
	return at
