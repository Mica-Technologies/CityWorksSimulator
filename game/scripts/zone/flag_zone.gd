class_name FlagZone
extends RefCounted
## Two directions that share one lane past some work, or move over beside it. For each way it holds where cars stop, where
## they swing out and where they are through; the traffic asks it about every car in those two lanes. The paddles are
## turned by people: one of them may be the player, and whoever else flags is run from here, with a radio between them.
## `tell` and `hear` carry it to whoever drives the cars, when that is another computer.

signal said(text: String)

const CLEAR := 1.5                   # from the middle of a car to a cone
const CRAWL := 9.0                   # 20 mph past the work
const LONGEST := 90.0                # more than this in a line is too long to wait
const COLOURS := {"white": Color(0.9, 0.9, 0.9), "black": Color(0.05, 0.05, 0.06), "gray": Color(0.40, 0.41, 0.43), "silver": Color(0.65, 0.66, 0.68), "red": Color(0.55, 0.06, 0.05), "blue": Color(0.08, 0.17, 0.42), "green": Color(0.10, 0.28, 0.16), "tan": Color(0.60, 0.50, 0.36)}

class Rule:
	var lane := -1
	var hold := 0.0                  # the nose of the first car stops here
	var out := 0.0                   # its tail is clear of the others here
	var a := 0.0                     # between these it keeps `lat` to the right of its lane
	var b := 0.0
	var lat := 0.0
	var most := INF                  # nobody may still be over beyond this
	var flagged := false
	var stop := true                 # what the paddle shows
	var turns := false               # nobody flags: drivers take turns by themselves
	var own := false                 # this way has the shared lane. Never both, whatever the paddles say.
	var let := {}                    # who has been let into it (by uid) and is not out yet. A car gets past `hold` only by `enter`.
	var early := {}                  # who was in there already when it was closed to the others, and stands until they are out
	var held_ := 0.0                 # for how long
	var gave := 0.0                  # it has just let go of it, and leaves it to the others for so long
	var rate := 0.0                  # extra cars a minute
	var other: Rule
	var pocket := -1                 # a turn lane in the middle beside this one, which the others drive over as well
	var shift := 0.0                 # what a place in it is short of the same place in this lane
	# What is seen of the cars.
	var queue := 0
	var near := 0                    # rolling up to it
	var inside := 0
	var past := 0                    # through, and waiting at the next corner: no more are sent than get away there
	var asks := 0.0                  # somebody waits before the corner behind it
	var full := false                # no room past it for one more: it would have to stop in the shared lane
	var wait := 0.0                  # of the one in front
	var worst := 0.0
	var through := 0
	var last := 0
	var last_name := ""
	var t := 0.0                     # since the paddle was turned
	var waved := false
	var next := 0.0
	var siren := false               # one with its siren on is held up here

	## Where somebody begins to come back to its lane. `b` is for a car: a long one is farther on before its tail is by, as far
	## as there is room for that before whoever waits to come the other way.
	func till(c: Traffic.Car) -> float:
		return b if not flagged or c.length < 6.0 else maxf(b, minf(b + c.length - 5.0, most))

	## Whether a car is over to the side here, or on its way there. Before the line only when the lane is theirs, and one who
	## has been let in and is over already stays there.
	func swings(c: Traffic.Car) -> bool:
		return c.s < till(c) and let.has(c.uid) and flagged and c.lat < -0.3 or c.s > a and c.s < till(c) and (c.s > hold or let.has(c.uid) or own and not other.own and other.let.is_empty())

	func at(c: Traffic.Car) -> float:
		return c.s if pocket < 0 or c.lane != pocket else c.s + shift

	## Just before it swings out, and just after: straight in its lane, whatever stands there.
	func beside(s: float) -> bool:
		if a == b:
			return flagged and s > hold - 20.0 and s < out
		return s > a - 30.0 and s <= (a if a > 0.0 else hold + 0.6) or s >= b and s < b + 25.0

	## Whether a car may go past `hold`, asked in the step that takes it there. The lane goes to one way at a time, and it
	## is the other's only once every one of these is out: that does not depend on how long a step is.
	func enter(c: Traffic.Car) -> bool:
		if let.has(c.uid):
			return true
		if other.own or not other.let.is_empty() or stop and c.v < 4.0:
			return false
		_take()
		let[c.uid] = true
		return true

	## After a car has moved: back to the line with one that may not be past it.
	func keep(c: Traffic.Car) -> void:
		var s := at(c)
		if not flagged or s <= hold + 0.4 or s - c.length >= out or enter(c):
			return
		if s - hold < 0.4 + maxf(1.0, c.v * Traffic.STEP * 2.0) and s - c.s < hold:
			c.s = hold + 0.4 - s + c.s
			c.v = 0.0
		else:
			let[c.uid] = true        # it was there before, or came from another lane
			if not other.let.is_empty():
				early[c.uid] = true

	## One that has to stand where it is until those who come the other way are out.
	func stands(c: Traffic.Car) -> bool:
		return early.has(c.uid) and not other.let.is_empty()

	func _take() -> void:
		if not own:
			held_ = 0.0
		own = true

	## Whether nobody may come in this way just now. One who asks from beyond the corner is waited for like those in line.
	## When they have had it for a while and others wait, no more come out of the corner either.
	func shut() -> bool:
		if not flagged or not (stop or other.own or other.inside > 0 or not other.let.is_empty() or own and turns and other.queue > 0 and held_ > 25.0):
			return false
		asks = 1.0
		return true

	## How far ahead a driver has to stop, or a great many. `s` is where it is, below zero for one still in the junction.
	func gap(c: Traffic.Car, s: float) -> float:
		if not flagged:
			return 999.0
		if stands(c):
			return 0.0
		var left := hold - s
		if left < -0.5 or left > 120.0 or over_first(c):
			return 999.0
		if stop:
			# Too late for them: the one behind stops.
			if late(c, s) and not other.own and other.inside == 0 and other.let.is_empty():
				own = true
				return 999.0
			return maxf(left, 0.0)
		# One lane, one way at a time. Who comes to it when it is empty takes it, and the others wait for the last of them.
		if own and (other.queue > 0 and held_ > 25.0 or other.siren and not siren) and (turns or not other.stop) and not late(c, s):
			return maxf(left, 0.0)
		if other.own or other.inside > 0 or not other.let.is_empty() or full and not late(c, s) and not c.beacon:
			return maxf(left, 0.0)
		if not own and gave > 0.0 and other.queue > 0 and not late(c, s):
			return maxf(left, 0.0)
		if not own and left < 45.0:
			_take()
		if c.v < 0.5 and not turns and t < (0.5 if waved else 2.0):
			return maxf(left, 0.0)
		return 999.0

	## Out of a corner right before all this, and over to the side already: it stands in the way of the others there, so it
	## goes on, and they wait.
	func over_first(c: Traffic.Car) -> bool:
		return a < 0.0 and own and not other.own and other.let.is_empty() and c.lat < -0.5

	## Too close and too fast to stop any more: as good as inside.
	func late(c: Traffic.Car, s: float) -> bool:
		var left := hold - s
		return c.v > 4.0 and left > -0.6 and left < c.v * c.v / (8.0 * maxf(c.grip, 0.3)) - 1.0

	func look(l: Traffic.Lane, dt: float, beside_: Array = [], coming := 0) -> void:
		t += dt
		held_ += dt
		gave = maxf(0.0, gave - dt)
		queue = 0
		near = 0
		inside = 0
		past = 0
		siren = false
		most = l.length - other.hold - 4.0 if other.queue + other.near > 0 else INF
		var room := l.length - out
		var sent := 0
		var newest: Traffic.Car = null
		var in_ := {}
		for c: Traffic.Car in l.cars if beside_.is_empty() else l.cars + beside_:
			var s := at(c)
			if s > hold - 0.4 and (s > hold + 0.6 or not stop and c.v > 0.5):
				sent += 1
				room -= c.length + 2.6
			if s > hold + 0.6 or let.has(c.uid):
				if s - c.length < out:
					in_[c.uid] = true
					inside += 1
					newest = c
				elif c.v < 3.0:
					past += 1
			elif late(c, s) and (own or stop and not other.own) or over_first(c):
				inside += 1
			elif c.v < 1.2 and hold - s < 8.0 + queue * 9.5:
				queue += 1
			elif hold - s < 90.0:
				near += 1
			if c.beacon and s < hold + 0.6 and hold - s < 70.0:
				siren = true
		inside += coming             # out of the junction there is no line left for them to wait at
		if asks > 0.0:
			asks -= dt
			queue = maxi(queue, 1)
		full = room < 8.0 and sent >= 2
		let = in_
		if other.let.is_empty() or let.is_empty():
			early.clear()
		if inside > 0 and not other.own:
			_take()
		elif own and inside == 0 and (stop or queue + near == 0 or full and other.queue > 0 or held_ > 30.0 and other.queue > 0 or other.siren and not siren):       # those on their way have had time to brake
			own = false
			if turns and other.queue > 0:
				gave = 6.0
		if newest and newest.uid != last and newest.s - hold < 30.0:
			last = newest.uid
			last_name = FlagZone.describe(newest)
			through += 1
			wait = 0.0
		if queue == 0:
			wait = 0.0
		elif not other.siren:            # nobody minds waiting for an ambulance
			wait += dt
			worst = maxf(worst, wait)


var rules: Array[Rule] = [Rule.new(), Rule.new()]      # [the way whose lane is closed, the other]
var sirens := 0                      # how many ambulances are to come, and by which way
var siren_way := 0
var turn := 0
var clearing := true
var granted := false                 # the far flagger has been given the road
var asked := false                   # and has been asked to stop
var _sent := 0
var _amb: Traffic.Car
var _nagged := 0.0
var _rng := RandomNumberGenerator.new()


static var dice := 0                 # for the tests: what the cars that turn up are drawn from

func _init() -> void:
	if dice != 0:
		_rng.seed = dice
	rules[0].other = rules[1]
	rules[1].other = rules[0]


## The through lane of a street nearest a place, for those who drive the way of `side`.
static func lane_on(traffic: Traffic, edge: int, side: float, at: Vector3) -> int:
	var best := 9.0
	var out := -1
	for id: int in traffic._of_edge.get(edge * 2 + (0 if side > 0.0 else 1), []):
		if traffic.net.lanes[id].turn:
			continue
		var l := traffic.lane(id)
		var p: Vector3 = Traffic.along(l.pts, l.cum, along(l, at))[0]
		var d := Vector2(p.x - at.x, p.z - at.z).length()
		if d < best:
			best = d
			out = id
	return out


## How far along a lane a place is.
static func along(l: Traffic.Lane, p: Vector3) -> float:
	var best := INF
	var out := 0.0
	for i in l.pts.size() - 1:
		var a := Vector2(l.pts[i].x, l.pts[i].z)
		var b := Vector2(l.pts[i + 1].x, l.pts[i + 1].z)
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, b)
		var d := q.distance_to(Vector2(p.x, p.z))
		if d < best:
			best = d
			out = lerpf(l.cum[i], l.cum[i + 1], q.distance_to(a) / maxf(a.distance_to(b), 0.001))
	return out


## For a zone that stands: which lanes, and where in them things happen. Null when the street has no such lanes.
static func make(traffic: Traffic, z: ZoneSite) -> FlagZone:
	var f := FlagZone.new()
	var g := z.g
	var half := float(g.middle) + float(g.lane) / 2.0
	var from := ZonePlan.start(g)
	var to := ZonePlan.finish(g)
	var flagged: bool = g.app in ["flag", "yield"]
	var shove := maxf(0.0, 0.2 - float(g.line))      # cones past the middle: everybody keeps farther over
	for i in 2:
		var way := 1.0 if i == 0 else -1.0
		var r := f.rules[i]
		r.lane = lane_on(traffic, z.index, z.side * way, z.at_(0.0, half * way))
		if r.lane < 0:
			return null
		var l := traffic.lane(r.lane)
		var here := func(u: float) -> float: return along(l, z.at_(u, half * way))
		r.flagged = flagged
		r.turns = g.app == "yield"
		r.stop = g.app == "flag"
		if flagged:
			r.hold = here.call(from - ZonePlan.LINE if i == 0 else to + ZonePlan.LINE)
			r.out = here.call(to + 4.0 if i == 0 else from - ZonePlan.LINE - 1.0)
			if i == 0:
				r.a = r.hold + 1.0
				r.b = here.call(to - 9.0)
				r.lat = -2.0 * half - shove
			else:
				r.a = r.hold + 1.0
				r.b = here.call(from + 2.0)
				r.lat = shove
			# Where the street bends the cones do not follow the lane to the inch. By all of them, by the lane itself.
			for m: Dictionary in z.marks:
				if m.kind in ["cone", "drum"]:
					var s := along(l, m.at)
					if s > r.a and s < r.b:
						var at: Array = Traffic.along(l.pts, l.cum, s)
						var x: float = (m.at - at[0]).dot(Vector3(-at[1].z, 0, at[1].x))
						r.lat = minf(r.lat, x - CLEAR) if i == 0 else clampf(x + CLEAR, r.lat, 1.3)
		else:
			r.a = here.call(from - 10.0 if i == 0 else to + 10.0)
			r.b = here.call(to - 6.0 if i == 0 else from + 6.0)
			r.hold = r.a
			r.out = r.b
			r.lat = (float(g.line) + float(g.mid)) / 2.0 - half if i == 0 else (float(g.far) - float(g.mid)) / 2.0 - half
	return f


static func join(traffic: Traffic, key: String, f: FlagZone) -> void:
	part(traffic, key)
	traffic.flags[key] = f
	for r in f.rules:
		traffic.rules[r.lane] = r
		if r.pocket >= 0:
			traffic.rules[r.pocket] = r
	# Whoever is in there already. Those whose own lane it is go first, and the others stand until they are by.
	for i in [1, 0]:
		var r := f.rules[i]
		if r.flagged:
			for c: Traffic.Car in traffic.lane(r.lane).cars + (traffic.lane(r.pocket).cars if r.pocket >= 0 else []):
				if (r.at(c) > r.hold + 0.4 or goes_round(traffic, r, c)) and r.at(c) - c.length < r.out:
					r.let[c.uid] = true
					if i == 0 and not r.other.let.is_empty():
						r.early[c.uid] = true
			r.own = not r.let.is_empty() and not r.other.own


## Whether somebody just before the line is over on the other side already, round what stands there. They cannot wait where
## they are, and count as in there.
static func goes_round(traffic: Traffic, r: Rule, c: Traffic.Car) -> bool:
	return r.flagged and r.at(c) <= r.hold + 0.4 and r.hold - r.at(c) < 20.0 and (c.lat < -0.3 or c.dodge < -0.3) and traffic.passes.any(func(p: Traffic.Pass) -> bool: return c in p.cars)


static func part(traffic: Traffic, key: String) -> void:
	var f: FlagZone = traffic.flags.get(key)
	if f == null:
		return
	traffic.flags.erase(key)
	for r in f.rules:
		_let_out(traffic, r)
	for r in f.rules:
		if traffic.rules.get(r.lane) == r:
			traffic.rules.erase(r.lane)
		if r.pocket >= 0 and traffic.rules.get(r.pocket) == r:
			traffic.rules.erase(r.pocket)


## Whoever is still over on the other side when all this is taken away has that stretch until it is back, as one who goes
## round something by itself has. Those at the line would drive into it otherwise.
static func _let_out(traffic: Traffic, r: Rule) -> void:
	if not r.flagged or traffic.led:
		return
	var o := r.other
	for id: int in [r.lane, r.pocket]:
		if id < 0:
			continue
		var over := traffic.lane(id).cars.filter(func(c: Traffic.Car) -> bool: return r.let.has(c.uid) and (c.lat < -0.3 or c.dodge < -0.3))
		if over.is_empty():
			continue
		var p := Traffic.Pass.new()
		p.lane = id
		p.a = r.hold - (r.shift if id == r.pocket else 0.0)
		p.b = r.out - (r.shift if id == r.pocket else 0.0)
		p.over = [[o.lane, o.hold, o.out]]
		if o.pocket >= 0:
			p.over.append([o.pocket, o.hold - o.shift, o.out - o.shift])
		p.cars = over
		traffic.passes.append(p)


static func describe(c: Traffic.Car) -> String:
	var best := 9.0
	var name_ := "white"
	for k: String in COLOURS:
		var q: Color = COLOURS[k]
		var d := absf(q.r - c.paint.r) + absf(q.g - c.paint.g) + absf(q.b - c.paint.b)
		if d < best:
			best = d
			name_ = k
	var what: String = {"suv": "SUV", "police": "police car", "bucket": "bucket truck"}.get(c.kind, c.kind)
	return what if c.kind in ["bus", "police", "ambulance", "engine"] else "%s %s" % [name_, what]


# ---------------------------------------------------------------- with the cars

## After each step of the traffic, on the computer that drives it.
func step(traffic: Traffic, dt: float) -> void:
	for i in 2:
		var r := rules[i]
		r.look(traffic.lane(r.lane), dt, traffic.lane(r.pocket).cars if r.pocket >= 0 else [], traffic.turning_into(r.lane) if r.flagged and r.turns and r.hold < 8.0 else 0)
		if r.rate > 0.0:
			r.next -= dt
			if r.next <= 0.0:
				r.next = 60.0 / r.rate * _rng.randf_range(0.35, 1.65)
				# Never so many that the line reaches back into the corner: then nobody gets away at either end.
				if r.queue + r.near < clampi(int((r.hold - 14.0) / 8.5), 2, 10) and r.past < 5:
					_send(traffic, i)
	if sirens > _sent and _amb == null:
		var r := rules[siren_way]
		if traffic.lane(r.lane).cars.any(func(c: Traffic.Car) -> bool: return c.s - c.length < 20.0):
			return               # not on top of somebody
		_amb = traffic.beacon_car(r.lane, Vector3(1e6, 0, 1e6), 6.0, "ambulance")
		if _amb:
			_sent += 1
	elif _amb:
		var r := rules[siren_way]
		var amb := _amb
		var by := traffic.lane(r.lane).cars.any(func(c: Traffic.Car) -> bool: return c != amb and c.lat > 0.3 and c.s > amb.s - amb.length - 3.0 and c.s - c.length < amb.s + 3.0)
		if _amb.lane != r.lane or _amb.s > r.out + 12.0 and not by or _amb not in traffic.cars:
			_amb.beacon = false
			traffic.beacons.erase(_amb)
			_amb = null


## Whether an ambulance is still on its way through.
func called() -> bool:
	return sirens > _sent or _amb != null


## One more car, from around the corner where that can be.
func _send(traffic: Traffic, i: int) -> void:
	var r := rules[i]
	var d: Dictionary = traffic.net.lanes[r.lane]
	var e: Dictionary = traffic.net.edges[int(d.e)]
	var from: int = int(e.a) if float(d.dir) <= 0.0 else int(e.b)
	var ways := []
	for id: int in traffic._into.get(from, []):
		var l := traffic.lane(id)
		for k in l.next.size():
			if int(l.next[k].to) == r.lane and l.length > 40.0:
				ways.append([id, k, l.length - 34.0])
	ways.shuffle()
	ways.append([r.lane, -1, 6.0])
	for q: Array in ways:
		if float(q[2]) > r.hold and q[1] < 0:
			continue
		var l := traffic.lane(q[0])
		var at: Vector3 = Traffic.along(l.pts, l.cum, q[2])[0]
		if at.distance_to(traffic.focus) < 95.0 or l.cars.any(func(c: Traffic.Car) -> bool: return c.s > float(q[2]) - 14.0 and c.s - c.length < float(q[2]) + 14.0) or not traffic.room_for(l, q[2], 12.0):
			continue
		traffic.add_car(q[0], q[2], q[1])
		return


# ---------------------------------------------------------------- the paddles

func show_(i: int, stop: bool, waved := false) -> void:
	var r := rules[i]
	if r.stop != stop:
		r.stop = stop
		r.t = 0.0
		r.waved = false
	r.waved = r.waved or waved


## Whether that way can be sent without meeting anybody.
func empty(i: int) -> bool:
	var o := rules[1 - i]
	return o.stop and o.inside == 0


## The flaggers who are not the player: both of them, or the one at the far end from `mine`.
func think(dt: float, mine := -1) -> void:
	if rules[0].turns:
		return
	if mine < 0:
		var r := rules[turn]
		var o := rules[1 - turn]
		if clearing:
			if r.inside == 0 and o.inside == 0 and r.t > 1.5:
				if o.siren or not r.siren and (r.queue + r.near == 0 or o.queue > 0):
					turn = 1 - turn
				show_(turn, false, true)
				clearing = false
		elif o.siren and not r.siren and r.t > 3.0:
			show_(turn, true)        # somebody with a siren goes first
			clearing = true
		elif o.queue > 0 and (not r.siren or r.full) and (r.t > 10.0 and (r.queue + r.near == 0 or r.full) or r.t > 40.0):
			show_(turn, true)
			clearing = true
		return
	var far := rules[1 - mine]
	var me := rules[mine]
	_nagged -= dt
	if not far.stop:
		if asked or me.siren and not far.siren and far.t > 8.0 or far.t > 12.0 and (far.queue + far.near == 0 or far.full and me.queue > 0) or far.t > 50.0 and me.queue > 0:
			show_(1 - mine, true)
			asked = false
			granted = false
			_nagged = 30.0
			said.emit("Mine are stopped. Last one is the %s, then it's yours." % far.last_name if far.inside > 0 else "Mine are stopped. It's yours.")
	elif granted:
		if me.siren and not far.siren:
			granted = false
			said.emit("Hold on, you've got a siren coming. Keep the road, I'll wait.")
		elif me.stop and me.inside == 0:
			show_(1 - mine, false, true)
			_nagged = 30.0
	elif far.siren and _nagged <= 15.0:
		_nagged = 35.0
		said.emit("There's one with a siren on at my end. Can I have the road?")
	elif far.queue > 0 and far.wait > 40.0 and _nagged <= 0.0:
		_nagged = 35.0
		said.emit("I've got %d waiting down here. Can I have the road?" % far.queue)


## The player keys the radio: gives the far end the road, or asks for it back.
func radio(mine: int) -> void:
	var far := rules[1 - mine]
	var me := rules[mine]
	if not far.stop:
		asked = true
	elif not me.stop:
		said.emit("You're still showing SLOW. Stop yours first.")
	elif granted:
		said.emit("Copy, just waiting on your last car.")
	else:
		granted = true
		said.emit("Copy. Your last one is the %s, then I'll send mine." % me.last_name if me.inside > 0 else "Copy, sending mine.")


# ---------------------------------------------------------------- to another computer

func tell() -> Array:
	var out := [sirens, siren_way]
	for r in rules:
		out.append([r.lane, r.hold, r.out, r.a, r.b, r.lat, r.flagged, r.stop, r.waved, r.rate, r.turns])
	return out


## False when what came makes no sense here.
func hear(d: Variant, lanes: int) -> bool:
	if not d is Array or d.size() != 4:
		return false
	for i in 2:
		var q: Variant = d[i + 2]
		if not q is Array or q.size() != 11 or int(q[0]) < 0 or int(q[0]) >= lanes:
			return false
		var r := rules[i]
		if r.stop != q[7]:
			r.t = 0.0
		r.lane = q[0]
		r.hold = q[1]
		r.out = q[2]
		r.a = q[3]
		r.b = q[4]
		r.lat = q[5]
		r.flagged = q[6]
		r.stop = q[7]
		r.waved = q[8]
		r.rate = clampf(q[9], 0.0, 30.0)
		r.turns = q[10]
	sirens = int(d[0])
	siren_way = clampi(int(d[1]), 0, 1)
	return true


## The table of them, for `Crew.shared`.
static func table(traffic: Traffic) -> Array:
	return ["zone.flags", func() -> Dictionary:
		var out := {}
		for k: String in traffic.flags:
			out[k] = traffic.flags[k].tell()
		return out,
		func(k: String, v: Variant) -> void:
			if v == null:
				part(traffic, k)
			elif traffic.flags.has(k):
				traffic.flags[k].hear(v, traffic.net.lanes.size())
			else:
				var f := FlagZone.new()
				if f.hear(v, traffic.net.lanes.size()):
					join(traffic, k, f), false, Callable(), func(k: Variant, v: Variant) -> bool:
			return Fit.word(k, 60) and (v == null or fits(v, traffic.net.lanes.size()))]


## Whether what another computer says is made as `tell` makes it.
static func fits(d: Variant, lanes: int) -> bool:
	if not (d is Array and d.size() == 4 and Fit.num(d[0], 0, 1000) and Fit.num(d[1], 0, 1)):
		return false
	for q: Variant in d.slice(2):
		if not (q is Array and q.size() == 11 and Fit.whole(q[0], 0, lanes - 1)):
			return false
		for i in range(1, 11):
			if not (q[i] is bool if i in [6, 7, 8, 10] else Fit.num(q[i], -20000.0, 20000.0)):
				return false
	return true
