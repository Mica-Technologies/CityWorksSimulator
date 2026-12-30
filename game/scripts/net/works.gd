class_name Works
extends Node
## What the trades do to the city, shared with everybody in the company. Party carries it; three things go over it:
##
## facts     what differs from the map: valves, lamps, faults, closed lanes. Each trade lists its own in `shared`,
##           and Ledger works out what has changed. They go through the host, whose order counts.
## scenes    what stands in the street because of a job, and the vehicle it came in, to those near it. See Show.
## stations  an engine leaving its house, from whoever runs the streets there.

const SEE := 260.0                   # how near another player has to be to be shown a scene
const LOSE := 320.0
const PIECE := 60                    # moves to a packet

var facts := Ledger.new()
var _for: Game
var _show := Show.new()
var _viewers: Array = []
var _seen := {}                      # peer -> Shown
var _ways := {}                      # peer -> what cars keep clear of at their work
var _way := 0
var _ask := []                       # [peer, key] still to be sent
var _t := {}
var _station := []
var _wanted := {}                    # peer -> [the address they need an engine at, until when, when to try next]
var _fault0 := PackedByteArray()
var _faults := [0, {}, {}]           # the lamps as they were, those broken since and those mended


func _every(what: String, secs: float) -> bool:
	if Party.now() < _t.get(what, 0.0):
		return false
	_t[what] = Party.now() + secs
	return true


# ---------------------------------------------------------------- the tables

func _tables() -> void:
	if _for == Party.game:
		return
	_for = Party.game
	facts = Ledger.new()
	_t.clear()
	_station = []
	fill(facts, _for)


func fill(l: Ledger, g: Game) -> void:
	for q: Array in _streets(g.main.traffic, g.main.world, g.crews.get("power")):
		l.table.callv(q)
	for q: Variant in Roadside.sorts():
		l.table.callv(q.places().table())
	for c: Crew in g.crews.values():
		for q: Array in c.shared():
			l.table.callv(q)


## Whether a lane or a way across may run like that: it is one there is, and it begins and ends about where that does.
static func _may_lay(k: Variant, v: Variant, traffic: Traffic) -> bool:
	var streets := traffic.net.has("lanes")
	if k is String:
		if k.length() > 24 or k.count(">") != 1 or not k.get_slice(">", 0).is_valid_int() or not k.get_slice(">", 1).is_valid_int() or streets and traffic._link(k).is_empty():
			return false
	elif not k is int or k < 0 or k >= (traffic.net.lanes.size() if streets else 1 << 20):
		return false
	if v == null or v is bool and v or v is PackedVector3Array and v.is_empty() and k is String:
		return true
	if not v is PackedVector3Array or v.size() < 2 or v.size() > 2000 or not Array(v).all(func(p: Vector3) -> bool: return Fit.spot(p)):
		return false
	var now: PackedVector3Array = traffic._points_of(k) if streets else v
	var long := func(l: PackedVector3Array) -> float:
		var out := 0.0
		for i in range(1, l.size()):
			out += l[i].distance_to(l[i - 1])
		return out
	var was: float = long.call(now)
	return now.size() > 1 and v[0].distance_to(now[0]) < 8.0 and v[-1].distance_to(now[-1]) < 8.0 and long.call(v) > was * 0.7 and long.call(v) < was * 1.4 + 6.0


## What belongs to no one trade: lanes that are closed, and things that are gone from the street.
func _streets(traffic: Traffic, w: World, power: PowerTrade) -> Array:
	var out := [["streets.closed", func() -> Dictionary: return traffic.closed, Ledger.into(traffic.closed), false, Ledger.steps(2.0), func(k: Variant, v: Variant) -> bool:
		return k is int and k >= 0 and k < (traffic.net.lanes.size() if traffic.net.has("lanes") else 1 << 20) and (v == null or Fit.num(v, -1000.0, 20000.0))]]
	# The lanes and the ways across junctions that lead past somebody's truck: how each runs, or that it is shut.
	out.append(["streets.laid", func() -> Dictionary: return traffic.laid, func(k: Variant, v: Variant) -> void:
		if v == null:
			traffic.unlay_way(k)
		else:
			traffic.lay_way(k, v, BucketZone.SLOW if k is int else BucketZone.ACROSS, true), false, Callable(), _may_lay.bind(traffic)])
	if w.grid == null:
		return out
	out.append(["streets.gone", func() -> Dictionary: return _hidden(w.grid), func(k: String, v: Variant) -> void:
		var q: Variant = w.grid.hidden.get(k) if v == null else v
		if q is Array and q.size() == 2 and q[0] is String and q[1] is Vector3:
			w.set_shown(q[0], q[1], v == null), false, Callable(), func(k: Variant, v: Variant) -> bool:
		return k is String and (v == null or v is Array and v.size() == 2 and v[0] is String and v[0].is_valid_ascii_identifier() and Fit.spot(v[1]) and k == World.gone_key(v[0], v[1]))])
	if power:
		out.append_array(power_tables(w.grid, power))
	return out


## An arm that a lamp has been moved from is told as the lamp's move.
static func _hidden(g: PowerGrid) -> Dictionary:
	var out := {}
	for k: String in g.hidden:
		if g.hidden[k][0] != "line_arm":
			out[k] = g.hidden[k]
	return out


func power_tables(g: PowerGrid, t: PowerTrade) -> Array:
	_fault0 = g.fault.duplicate()
	_faults = [hash(g.fault), {}, {}]
	# Which lamps, poles and transformers there are is the same everywhere: a number that is none of them is refused.
	var lamps := func() -> int: return g.n_lights
	var part := func(l: Variant, most: int, long: int) -> bool: return l is Array and l.size() <= long and l.all(func(i: Variant) -> bool: return Fit.whole(i, 0, most - 1))
	return [
		["power.out", func() -> Dictionary:
			var out := {}
			for k: String in g._out:
				if k != "storm":
					out["job@%d" % facts.me if k == "job" else k] = g._out[k]
			return out, func(k: String, v: Variant) -> void:
			g.set_out("job" if k == "job@%d" % facts.me else k, v.secs if v else [], v.tx if v else []), false, Callable(), func(k: Variant, v: Variant) -> bool:
			return k is String and k != "storm" and (v == null or v is Dictionary and part.call(v.get("secs"), g.secs.size(), 60) and part.call(v.get("tx"), g.n_tx, 5000))],
		["power.broken", func() -> Dictionary: return _lamps(g)[1], func(i: int, v: Variant) -> void:
			if v != null:
				g.set_fault(i, v)
			elif g.fault[i] != PowerGrid.OK:
				g.set_fault(i, _fault0[i]), false, Callable(), Fit.at_most(lamps, func(v: Variant) -> bool: return Fit.whole(v, PowerGrid.OK, PowerGrid.GONE))],
		["power.mended", func() -> Dictionary: return _lamps(g)[2], func(i: int, v: Variant) -> void:
			if v != null:
				g.set_fault(i, PowerGrid.OK)
			elif g.fault[i] == PowerGrid.OK:
				g.set_fault(i, _fault0[i]), true, Callable(), Fit.at_most(lamps, func(v: Variant) -> bool: return Fit.whole(v, PowerGrid.OK, PowerGrid.GONE))],
		["power.heads", func() -> Dictionary: return t.swapped, func(i: int, v: Variant) -> void:
			if v != null:
				t.swapped[i] = v
				g.set_head(i, v), true, Callable(), Fit.at_most(lamps, func(v: Variant) -> bool: return Fit.whole(v, 0, PowerGrid.HEADS.size() - 1))],
		["power.moved", func() -> Dictionary: return t.moved, func(i: int, v: Variant) -> void:
			if v != null:
				t.moved[i] = v
				t.move_light(i, v), true, Callable(), Fit.at_most(lamps, func(v: Variant) -> bool: return Fit.whole(v, 0, g.n_poles - 1))],
		["power.cut", func() -> Dictionary: return g.cut, func(k: String, v: Variant) -> void:
			g.set_cut(k, "" if v == null else str(v))
			var p := int(g.drops[int(k.trim_prefix("drop")) * 4]) if k.begins_with("drop") else int(k.get_slice("-", 0))
			var ends := [p] if k.begins_with("drop") else [p, int(k.get_slice("-", 1))]
			var squares := {}
			for e: int in ends:
				if e >= 0 and e < g.n_poles:
					squares[g.key(g.pole_at(e))] = true
			for q: Vector2i in squares:
				g.world.relight(q, true), false, Callable(), func(k: Variant, v: Variant) -> bool:
			return _is_wire(g, k) and (v == null or Fit.word(v, 20))],
	]


## The name of a wire that may be cut: "12-13" between two poles, or "drop40" to a house.
static func _is_wire(g: PowerGrid, k: Variant) -> bool:
	if not k is String:
		return false
	if k.begins_with("drop"):
		var n: String = k.trim_prefix("drop")
		return n.is_valid_int() and int(n) >= 0 and int(n) * 4 < g.drops.size()
	var ends: PackedStringArray = k.split("-")
	return ends.size() == 2 and ends[0].is_valid_int() and ends[1].is_valid_int() and int(ends[0]) < g.n_poles and int(ends[1]) < g.n_poles


## Thousands of lamps, of which hardly one ever changes: they are gone through only when one has.
func _lamps(g: PowerGrid) -> Array:
	var h := hash(g.fault)
	if h != _faults[0]:
		_faults = [h, {}, {}]
		for i in g.fault.size():
			if g.fault[i] != _fault0[i]:
				_faults[2 if g.fault[i] == PowerGrid.OK else 1][i] = g.fault[i]
	return _faults


## A trade has put everything back as it was, after a job. What others have done stays done.
func put_back(start: String) -> void:
	if Party.on:
		facts.put_back(start)


# ---------------------------------------------------------------- coming and going

## For somebody who joins, with the welcome.
func snapshot() -> PackedByteArray:
	_tables()
	facts.me = 1
	_send_facts()
	return Party._pack(facts.snapshot())


func welcome(b: Variant) -> void:
	_tables()
	facts.me = Party.me()
	var l: Variant = Party._unpack(b, 1 << 25) if Wire.packed(b) else null
	if l is Dictionary:
		facts.load_(l)


## Somebody's city begins anew: they are shown everything again.
func again(id: int) -> void:
	_viewers.erase(id)


func went(id: int) -> void:
	_viewers.erase(id)
	_ways.erase(id)
	_wanted.erase(id)
	_ask = _ask.filter(func(q: Array) -> bool: return q[0] != id)
	if _seen.has(id):
		if is_instance_valid(_seen[id]):
			_seen[id].queue_free()
		_seen.erase(id)
	if Party.host and _for != null and is_instance_valid(_for):
		var l := facts.gone(id)
		if not l.is_empty():
			Party._tell(0, "facts", Party._pack(l))


## The company is closed, or we have left it.
func left(was_guest: bool) -> void:
	for id: int in _seen.keys() + _ways.keys():
		went(id)
	if was_guest:
		GameState.outages = []
		if is_instance_valid(_for) and _for.winter.heard:
			_for.winter.end()
	elif is_instance_valid(_for):
		var others := {}
		for t: Dictionary in facts.known.values():
			for q: Array in t.values():
				others[q[1]] = true
		for id: int in others:
			if id != facts.me:
				facts.gone(id)
	facts.forget()
	facts.me = 1
	_show = Show.new()
	_viewers.clear()
	_wanted.clear()
	_ask.clear()
	_way = 0


# ---------------------------------------------------------------- every frame

func tick(delta: float) -> void:
	_tables()
	facts.me = Party.me()
	if _every("facts", 0.25):
		_send_facts()
	if not Party.mates.is_empty():
		if _every("scenes", 0.1):
			_scenes()
		if not _ask.is_empty() and _every("ask", 0.05):
			var q: Array = _ask.pop_front()
			Party._tell(q[0], "shape", Party._pack([q[1], _show.pack(q[1])]))
		if Party.led == 0 and not Party.followers.is_empty():
			_say_station()
	if not _wanted.is_empty():
		_send_engines()
	for c: Crew in _for.crews.values():
		if not c.mine():
			c.look_on(delta)


func _send_facts() -> void:
	if Party.host:
		var l := facts.host_takes(1, [])
		if not l.is_empty():
			Party._tell(0, "facts", Party._pack(l))
	elif Party.joined:
		var l := facts.changes(true)
		if not l.is_empty():
			Party._tell(1, "facts", Party._pack(l))


## True when it was one of ours.
func take(from: int, kind: String, data: Variant) -> bool:
	match kind:
		"facts":
			var l: Variant = Party._unpack(data, 1 << 22)
			if not l is Array or Party.host and l.is_empty():
				return true
			_tables()
			if Party.host:
				Party._tell(0, "facts", Party._pack(facts.host_takes(from, l)))
			elif from == 1:
				facts.hear(l)
		"scene": _see(from, Party._unpack(data, 1 << 23))
		"moves":
			if _seen.has(from) and is_instance_valid(_seen[from]):
				var l: Variant = Party._unpack(data, 1 << 18)
				if l is Array:
					_seen[from].move(l)
		"way": _ways[from] = data
		"want":
			for k: Variant in data:
				if k is String and _ask.size() < 4000:
					_ask.append([from, k])
		"shape":
			if _seen.has(from) and is_instance_valid(_seen[from]):
				var q: Variant = Party._unpack(data, 1 << 24)
				if q is Array and q.size() == 2 and q[0] is String:
					_seen[from].got(q[0], q[1], data.size())
					_want(from)
		"station":
			if from == Party.led:
				Party.game.main.dress.turnout.follow(data)
		"engine":
			_engine(from, data)
		_: return false
	return true


# ---------------------------------------------------------------- scenes

func roots() -> Array:
	var out := []
	if not is_instance_valid(_for):
		return out               # nobody is in the company yet, or there is none
	var t := _for.truck
	if is_instance_valid(t):    # there is none before the first trade is taken up
		if t.whole or not Vehicles.LENGTH.has(t.kind):
			out.append(t)
		for k: String in ["_cones", "_boom"]:
			if is_instance_valid(t.get(k)):
				out.append(t.get(k))
	out.append_array(_for.fueling.scenery())
	out.append_array(_for.seen.scenery())
	var c: Crew = _for.crews.get(_for.trade)
	if c:
		out.append_array(c.scenery())
	return out


func _scenes() -> void:
	var l := roots()
	var at := [_for.where()]
	for n: Node3D in l:
		if is_instance_valid(n) and n.is_inside_tree() and not n.has_meta("hose"):
			at.append(n.global_position)
	var near := []
	for id: int in Party.mates:
		var p: Vector3 = Party.mates[id].place()
		if at.any(func(q: Vector3) -> bool: return q.distance_to(p) < (LOSE if id in _viewers else SEE)):
			near.append(id)
	for id: int in _viewers:
		if id not in near:
			Party._tell(id, "scene", Party._pack({"all": []}))
	if near.is_empty():
		if not _viewers.is_empty():
			_viewers = []
			_show = Show.new()
		return
	var had := _viewers
	_viewers = near
	var d := _show.changes(l)
	var news: bool = not d.new.is_empty() or not d.gone.is_empty() or not d.rest.is_empty()
	var full: Variant = null
	for id: int in near:
		if id not in had:
			if full == null:
				full = Party._pack({"all": _show.all()})
			Party._tell(id, "scene", full)
		elif news:
			Party._tell(id, "scene", Party._pack({"new": d.new, "gone": d.gone, "rest": d.rest}))
	for i in range(0, d.going.size(), PIECE):
		var b := Party._pack(d.going.slice(i, i + PIECE))
		for id: int in near:
			Party._toss(id, "moves", b)
	var c: Crew = _for.crews.get(_for.trade)
	var way: Array = c.in_the_way() if c else []
	if is_instance_valid(_for.truck):
		way = way + _for.truck.cones_out()
	if _way != hash(way) or near != had:
		_way = hash(way)
		for id: int in near:
			Party._tell(id, "way", way)


func _see(from: int, d: Variant) -> void:
	if not d is Dictionary or not Party.who.has(from):
		return
	if not _seen.has(from) or not is_instance_valid(_seen[from]):
		var s := Shown.new()
		s.world = Party.game.main.world
		Party.game.add_child(s)
		_seen[from] = s
	var to: Shown = _seen[from]
	for k: String in ["all", "gone", "new", "rest"]:
		if not d.get(k, []) is Array:
			return
	if d.has("all"):
		to.clear()
		to.put(d.all)
	else:
		to.drop(d.get("gone", []))
		to.put(d.get("new", []))
		to.move(d.get("rest", []))
	_want(from)


## Asks for the shapes and materials that are missing. One that has come may be made of others.
func _want(from: int) -> void:
	var ask: Array = _seen[from].ask()
	if not ask.is_empty():
		Party._tell(from, "want", ask)


func obstacles() -> Array:
	var out := []
	for id: int in _ways:
		for q: Variant in _ways[id]:
			out.append(q)
	return out


# ---------------------------------------------------------------- stations

func _say_station() -> void:
	var now: Array = Party.game.main.dress.turnout.seen()
	var turned: bool = now.slice(0, 3) != _station.slice(0, 3) or now.slice(4) != _station.slice(4)
	if turned or _every("station", 2.0):
		_station = now
		for id: int in Party.followers:
			Party._tell(id, "station", now)
	elif not now.is_empty() and now[3] != _station[3] and _every("rolling", 0.1):
		_station = now
		for id: int in Party.followers:
			Party._toss(id, "station", now)


## Somebody needs an engine, or has done with it. They know that their streets are run from here before this computer
## does, so what they ask for is kept until it does.
func _engine(from: int, d: Array) -> void:
	var f: FireRuns = Party.game.fire
	match str(d[0]):
		"to":
			_wanted[from] = [d[1], Party.now() + 10.0, 0.0]
		"leave":
			_wanted.erase(from)
			if from in Party.followers and f._called.distance_to(d[1]) < 60.0:
				f.leave()
		"pass":
			var s := Party._site(d[1])
			if s and from in Party.followers:
				f.send(s, int(d[2]))


func _send_engines() -> void:
	for id: int in _wanted.keys():
		var q: Array = _wanted[id]
		if Party.now() > q[1]:
			_wanted.erase(id)
		elif Party.led == 0 and id in Party.followers and Party.now() >= q[2]:
			q[2] = Party.now() + 1.0
			if _send_engine(q[0]):
				_wanted.erase(id)


## False when none could go: the station may not stand yet, or another one is just pulling out.
func _send_engine(door: Vector3) -> bool:
	var f: FireRuns = Party.game.fire
	var busy: bool = f.rolling != null or f.engine != null and f.engine in f.traffic.cars
	if busy and f._called.distance_to(door) < 60.0:
		return true
	if f.to_address(door):
		return true
	f.answer(door)
	return Party.game.main.dress.turnout.state == "muster" and f.rolling == null


## Asks whoever runs the streets here. False when that is this computer.
func ask_engine(what: Array) -> bool:
	if not Party.on or Party.led == 0:
		return false
	Party._tell(Party.led, "engine", what)
	return true
