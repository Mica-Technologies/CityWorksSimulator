class_name MetroSim
extends RefCounted
## The metro as it runs: trains to a timetable, blocks that hold one train each, signals, and a control center that sets the ways
## over the crossovers. Plain data stepped by whoever owns it; see MetroNet for the tracks and MetroTrain for the trains.

signal happened(train: MetroTrain, what: String, info: Variant)

const DWELL := 26.0
const LONG_DWELL := 40.0
const REST := 150.0                 # the least a train stands at the end of the line

var net: MetroNet
var time := 0.0                     # seconds since midnight, and on past it
var trains: Array[MetroTrain] = []
var occupied := {}                  # block: the train in it
var held := {}                      # block or crossover: the train it is kept for
var stop_here := {}                 # block: why control keeps its signal red
var slow: Array = []                # [track, from, to, mph]
var dead: Array = []                # [track, from, to]: no power
var wet := false
var plans := {}                     # line: {-1: plan, 1: plan, headway, cycle, rest}
var skip := {}                      # line + chain: a run the player has taken
var _ids := 0


static func make(n: MetroNet) -> MetroSim:
	var s := MetroSim.new()
	s.net = n
	for l: String in n.lines:
		s.plans[l] = s._plan(l)
	return s


# ---------------------------------------------------------------- the timetable

## Runs one train alone over the line each way to see how long it takes, and spreads the trains over that.
func _plan(line: String) -> Dictionary:
	var p := {"headway": float(net.data.headway)}
	for way: int in [-1, 1]:
		p[way] = _run(line, way)
	var least: float = p[-1].time + p[1].time + 2.0 * REST
	p.cycle = ceilf(least / p.headway) * p.headway
	p.rest = (p.cycle - p[-1].time - p[1].time) / 2.0
	return p


func _run(line: String, way: int) -> Dictionary:
	var k := 0 if way > 0 else 1
	var t := MetroTrain.new()
	t.path = net.route(line, way, k, k)
	t.way = way
	t.x = t.path.stops[0].x
	t.path.stops[0].done = true
	var out := {"arrive": [0.0], "leave": [0.0], "track": PackedFloat32Array(), "time": 0.0}
	const DT := 0.25
	var now := 0.0
	var i := 1
	var n := 0
	while i < t.path.stops.size() and now < 4000.0:
		if n % 4 == 0:
			out.track.append(t.x)
		n += 1
		t.drive()
		t.step(DT)
		now += DT
		var s: Dictionary = t.path.stops[i]
		if t.v == 0.0 and absf(s.x - t.x) < 1.5:
			s.done = true
			out.arrive.append(now)
			# A little in hand, so that a train that was held up can catch up.
			var go := ceilf((now + dwell(s.id) + 3.0) / 5.0) * 5.0 if i < t.path.stops.size() - 1 else now
			out.leave.append(go)
			while now < go:
				if n % 4 == 0:
					out.track.append(t.x)
				n += 1
				now += DT
			i += 1
	out.time = now
	return out


func dwell(id: String) -> float:
	return LONG_DWELL if id.begins_with("crossing") else DWELL


## When a train that left the end of the line at `start` leaves (or reaches) its stop number i.
func due(t: MetroTrain, i: int, leave := true) -> float:
	var p: Dictionary = plans[t.line][t.way]
	return float(t.trip.start) + float((p.leave if leave else p.arrive)[mini(i, p.leave.size() - 1)])


## When trains leave the first station going `way`: the first at or after `from`.
func departure(line: String, way: int, from: float) -> float:
	var p: Dictionary = plans[line]
	var off: float = 0.0 if way < 0 else fposmod(p[-1].time + p.rest, p.headway)
	return ceilf((from - off) / p.headway) * p.headway + off


## Trains go round: the one that leaves this end at `start` is known by when it began the round.
func chain(line: String, way: int, start: float) -> float:
	var p: Dictionary = plans[line]
	return roundf(fposmod(start if way < 0 else start - p[-1].time - p.rest, p.cycle))


## Puts every train where the timetable has it at this time. Trains with a person at the handle stay.
func populate(clock: float) -> void:
	time = clock
	var keep := trains.filter(func(t: MetroTrain) -> bool: return not t.ai)
	trains.assign(keep)
	held.clear()
	for line: String in net.lines:
		var p: Dictionary = plans[line]
		for way: int in [-1, 1]:
			var q: Dictionary = p[way]
			var start := departure(line, way, clock - q.time - p.rest)
			while start <= clock:
				var c := chain(line, way, start)
				var gone := clock - start
				if not skip.has(line + str(c)) and gone < q.time + p.rest:
					_put(line, way, start, gone, c)
				start += p.headway
	_occupy()


func _put(line: String, way: int, start: float, gone: float, c: float) -> void:
	var p: Dictionary = plans[line]
	var q: Dictionary = p[way]
	var k := 0 if way > 0 else 1
	var t := MetroTrain.new()
	_ids += 1
	t.id = _ids
	t.line = line
	t.way = way
	t.chain = c
	t.path = _way(line, way, k, k)
	t.trip = {"start": start, "i": 0}
	t.load = crowd(line)
	if gone >= q.time:
		# It has arrived. If its platform is taken already, it is at the other.
		for o: MetroTrain in trains:
			if o.line == line and o.state == "end" and o.way == way and o.path.legs[-1][0].k == k:
				t.path = _way(line, way, k, 1 - k)
		t.x = t.path.stops[-1].x
		t.trip.i = t.path.stops.size() - 1
		t.state = "end"
		t.rest = start + q.time + p.rest
		for s: Dictionary in t.path.stops:
			s.done = true
	else:
		var i := int(gone)
		t.x = q.track[mini(i, q.track.size() - 1)]
		var then: float = q.track[mini(i + 1, q.track.size() - 1)]
		t.v = maxf(0.0, then - t.x)
		t.x += t.v * (gone - i)
		var stops: Array = t.path.stops
		while t.trip.i < stops.size() - 1 and gone > q.leave[t.trip.i]:
			stops[t.trip.i].done = true
			t.trip.i += 1
		if t.v < 0.05 and absf(stops[t.trip.i].x - t.x) < 2.0:
			t.v = 0.0
			t.state = "stop"
			stops[t.trip.i].done = true
			t.open[1 if stops[t.trip.i].side > 0 else 0] = true
	if trains.any(func(o: MetroTrain) -> bool: return _touch(o, t)):
		return
	trains.append(t)
	for b: Dictionary in t.path.parts:
		if b.res.begins_with("x:") and b.a < t.x and b.b > t.tail():
			held[b.res] = t.id


func _touch(a: MetroTrain, b: MetroTrain) -> bool:
	for r: String in _inside(a):
		if r != "" and r in _inside(b):
			return true
	return false


func _way(line: String, way: int, from: int, to: int, yard := "") -> MetroPath:
	var p := net.route(line, way, from, to, yard)
	if not slow.is_empty():
		p.slow = slow
		p.limits()
	return p


## People on a train at this hour.
func crowd(line: String) -> int:
	return int(lerpf(12.0, 190.0, busy()) * (1.0 if line == "warp" else 0.75))


## 0 in the small hours, 1 at the height of the rush.
func busy() -> float:
	var h := fposmod(time / 3600.0, 24.0)
	return clampf(0.10 + 0.32 * smoothstep(5.0, 7.5, h) * (1.0 - smoothstep(20.0, 24.0, h)) + 0.62 * exp(-pow((h - 8.1) / 0.9, 2.0)) + 0.62 * exp(-pow((h - 17.2) / 1.1, 2.0)), 0.0, 1.0)


# ---------------------------------------------------------------- blocks and signals

func _inside(t: MetroTrain) -> Array:
	var out := []
	var tail := t.tail()
	for i in range(t.path.first(tail), t.path.parts.size()):
		var b: Dictionary = t.path.parts[i]
		if b.a < t.x and b.b > tail:
			out.append(b.res)
		elif b.a >= t.x:
			break
	return out


func _occupy() -> void:
	occupied.clear()
	for t in trains:
		for r: String in _inside(t):
			if r != "":
				occupied[r] = t.id


## Whether a train may go into this block.
func clear_for(t: MetroTrain, b: Dictionary) -> bool:
	if b.res == "":
		return true
	if stop_here.has(b.res) or occupied.get(b.res, t.id) != t.id:
		return false
	if _kept(b):
		return held.get(b.res, -1) == t.id
	return true


## Crossovers and the platforms at the ends of a line are only entered when control has set the way.
func _kept(b: Dictionary) -> bool:
	if b.res.begins_with("x:"):
		return true
	return b.what.begins_with("p:") and net.stations[b.what.substr(2)].end != ""


## What a signal shows: 0 red, 1 yellow, 2 green.
func aspect(s: Dictionary) -> int:
	if not _open(s.guards, s):
		return 0
	return 2 if _open(s.next, s) else 1


func _open(r: String, s: Dictionary) -> bool:
	if r == "":
		return true
	if stop_here.has(r) or occupied.has(r):
		return false
	if r.begins_with("x:"):
		var t := find(held.get(r, -1))
		return t != null and t.path.find(s.t, s.s) > t.x - 1.0
	return true


func find(id: int) -> MetroTrain:
	for t in trains:
		if t.id == id:
			return t
	return null


## Control looks at who is coming to a crossover or an end platform and keeps it for the first of them.
func _set_ways() -> void:
	for t in trains:
		if t.state == "end" or t.state == "yard":
			continue
		var close := t.x + (520.0 if t.state != "stop" or _leaving(t) else 0.0)
		for i in range(t.path.first(t.tail()), t.path.parts.size()):
			var b: Dictionary = t.path.parts[i]
			if b.a <= t.x:
				continue
			if b.a > close:
				break
			if not _kept(b) or held.get(b.res, -1) == t.id:
				continue
			if stop_here.has(b.res) or held.has(b.res) or occupied.get(b.res, t.id) != t.id:
				# The other platform may be free.
				if b.what.begins_with("p:"):
					_other(t)
				break
			if b.res.begins_with("x:") and i + 1 < t.path.parts.size():
				var p: Dictionary = t.path.parts[i + 1]
				if p.what.begins_with("p:") and _kept(p):
					if held.get(p.res, t.id) != t.id or occupied.get(p.res, t.id) != t.id:
						if not _other(t):
							break
						p = t.path.parts[i + 1]
					held[p.res] = t.id
			held[b.res] = t.id


func _leaving(t: MetroTrain) -> bool:
	return t.trip.is_empty() or time > due(t, t.trip.i) - 20.0


## Sends a train to the other platform at the end of its line, if that one is free.
func _other(t: MetroTrain) -> bool:
	if t.path.legs[-1][0].kind != "main" or t.trip.get("fixed", false):
		return false
	var k: int = 1 - t.path.legs[-1][0].k
	var e := net.last(t.line, t.way)
	var r := net.res_at(t.line + str(k), (float(e.at[k][0]) + float(e.at[k][1])) / 2.0)
	if occupied.get(r, t.id) != t.id or held.get(r, t.id) != t.id:
		return false
	var from: int = t.path.legs[0][0].k
	var yard: bool = t.path.legs[0][0].kind == "yard"
	var p := _way(t.line, t.way, 1 if yard else from, k)
	var w := t.path.where(t.x)
	var x := p.find(w[0].id, w[1])
	if x < 0.0:
		return false
	_swap(t, p, x)
	return true


func _swap(t: MetroTrain, p: MetroPath, x: float) -> void:
	for s: Dictionary in p.stops:
		s.done = s.x < x - 0.5 or t.path.stops.any(func(q: Dictionary) -> bool: return q.id == s.id and q.get("done", false))
	t.path = p
	t.x = x


func _let_go() -> void:
	for r: String in held.keys():
		var t := find(held[r])
		if t == null:
			held.erase(r)
			continue
		var on := false
		for b: Dictionary in t.path.parts:
			if b.res == r and b.b > t.tail():
				on = true
		if not on:
			held.erase(r)


## How far ahead of a train the line is its own.
func _look(t: MetroTrain) -> void:
	t.room = 1e9
	t.why = ""
	for i in range(t.path.first(t.tail()), t.path.parts.size()):
		var b: Dictionary = t.path.parts[i]
		if b.a <= t.x + 0.01:
			continue
		if b.a > t.x + 1200.0:
			return
		if not clear_for(t, b):
			t.room = b.a - t.x
			t.why = b.res
			return


## The speed the cab is given: what is clear ahead, in steps, and the limit of the place.
func _tell(t: MetroTrain, dt: float) -> void:
	var raw := sqrt(2.0 * 0.65 * maxf(0.0, t.room - 10.0)) / MetroNet.MPH
	var c := 50.0
	for q: float in MetroTrain.CODES:
		if q >= raw:
			c = q
			break
	c = minf(c, ceilf(t.path.ahead(t.x) / MetroNet.MPH - 0.01))
	c = minf(c, ceilf(t.path.cap(t.x) / MetroNet.MPH - 0.01))
	if c != t.code:
		if c < t.code:
			t.over = minf(t.over, 0.0)
		t.code = c
		happened.emit(t, "code", c)
	if t.ai:
		return
	var fast := t.v / MetroNet.MPH - c
	if fast > 1.5:
		t.over += dt
		if (t.over > 4.0 and t.notch > -3 or fast > 15.0 and t.over > 1.5 or t.over > 14.0) and not t.penalty:
			t.penalty = true
			happened.emit(t, "penalty", c)
	else:
		t.over = 0.0
		if t.penalty and t.v < 0.1 and t.notch < 0:
			t.penalty = false
			happened.emit(t, "released", null)


# ---------------------------------------------------------------- everything, a moment on

func step(dt: float) -> void:
	time += dt
	_occupy()
	_let_go()
	_set_ways()
	for t in trains:
		_look(t)
		_tell(t, dt)
		t.dead = _no_power(t)
		if t.ai:
			_duty(t)
		t.step(dt, wet)
		if t.why != "" and _passed(t):
			t.tripped = t.why
			happened.emit(t, "tripped", t.why)
	_occupy()


## Whether the head has just gone into a block that was not its own.
func _passed(t: MetroTrain) -> bool:
	for b: Dictionary in t.path.parts:
		if b.res == t.why:
			return t.x > b.a and t.tripped == ""
	return false


func _no_power(t: MetroTrain) -> bool:
	if dead.is_empty():
		return false
	var w := t.path.where(t.x - 20.0)
	return dead.any(func(q: Array) -> bool: return q[0] == w[0].id and w[1] > q[1] and w[1] < q[2])


## The work of a computer driver: stops, doors, the clock.
func _duty(t: MetroTrain) -> void:
	match t.state:
		"run":
			t.drive()
			if t.v == 0.0:
				for i in t.path.stops.size():
					var s: Dictionary = t.path.stops[i]
					if not s.get("done", false) and absf(s.x - t.x) < 2.0:
						s.done = true
						t.trip.i = i
						t.trip.came = time
						t.open[1 if s.side > 0 else 0] = true
						t.state = "end" if i == t.path.stops.size() - 1 else "stop"
						if t.state == "end":
							t.rest = maxf(time + 90.0, float(t.trip.start) + plans[t.line][t.way].time + plans[t.line].rest)
						happened.emit(t, "arrived", s.id)
		"stop":
			t.want = -0.6
			if t.trip.get("hold", false):
				return
			var go := maxf(due(t, t.trip.i), float(t.trip.get("came", 0.0)) + 14.0)
			if time > go - 4.0:
				t.open = [false, false]
			if time >= go and t.shut() and t.room > 30.0:
				t.state = "run"
				t.trip.i = mini(t.trip.i + 1, t.path.stops.size() - 1)
				t.load = maxi(4, int(lerpf(t.load, crowd(t.line), 0.4)))
				happened.emit(t, "left", null)
		"end":
			t.want = -0.6
			if t.trip.get("hold", false):
				return
			if time > t.rest - 45.0:
				turn(t)
				t.state = "stop"


## Changes ends: the tail is the head now, and the way leads back to the other end of the line.
func turn(t: MetroTrain) -> void:
	var w := t.path.where(t.tail())
	var k: int = w[0].k
	t.way = -t.way
	var p := _way(t.line, t.way, k, 0 if t.way > 0 else 1)
	t.path = p
	t.x = p.find(w[0].id, w[1])
	# The marks for the two ends are not quite a train apart.
	p.stops[0].done = true
	t.v = 0.0
	t.push = 0.0
	t.notch = -4 if not t.ai else 0
	# The first car is the last one now, and what was on the left is on the right.
	for q: Array in t.stuck + t.cut:
		q[0] = MetroTrain.CARS - 1 - q[0]
		q[1] = -q[1]
		q[2] = MetroTrain.DOORS.size() - 1 - q[2]
	if t.weak >= 0:
		t.weak = MetroTrain.CARS - 1 - t.weak
	if t.alarm >= 0:
		t.alarm = MetroTrain.CARS - 1 - t.alarm
	t.doors = [t.doors[1], t.doors[0]]
	t.open = [t.open[1], t.open[0]]
	t.trip = {"start": t.rest if t.rest > time - 1.0 else departure(t.line, t.way, time), "i": 0, "came": time}
	happened.emit(t, "turned", null)


# ---------------------------------------------------------------- a train for the player

## Takes the round that leaves the end of the line at `start` out of the computer's hands.
func claim(line: String, way: int, start: float) -> void:
	var c := chain(line, way, start)
	skip[line + str(c)] = true
	trains.assign(trains.filter(func(t: MetroTrain) -> bool: return not (t.ai and t.line == line and t.chain == c)))


## A train in the yard, cold. It goes nowhere until control has given it a run: see `book`.
func in_yard(yard: String, line: String) -> MetroTrain:
	var t := MetroTrain.new()
	_ids += 1
	t.id = _ids
	t.line = line
	t.way = -1
	t.ai = false
	t.path = net.from_yard(yard, line)
	if not slow.is_empty():
		t.path.slow = slow
		t.path.limits()
	t.x = t.path.legs[0][0].length - 157.0
	t.trip = {"start": INF, "i": 0, "fixed": true}
	t.state = "yard"
	t.notch = -4
	t.load = 0
	trains.append(t)
	_occupy()
	return t


## Gives a train from the yard the run that leaves the end of the line at `start`.
func book(t: MetroTrain, start: float) -> void:
	claim(t.line, t.way, start)
	t.chain = chain(t.line, t.way, start)
	t.trip.start = start
	t.state = "run"


func remove(t: MetroTrain) -> void:
	trains.erase(t)
	for r: String in held.keys():
		if held[r] == t.id:
			held.erase(r)
	_occupy()


## New limits for work on the track, or none.
func set_slow(list: Array) -> void:
	slow = list
	for t in trains:
		t.path.slow = list
		t.path.limits()
