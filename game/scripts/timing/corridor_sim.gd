class_name CorridorSim
extends RefCounted
## A street run on paper, much faster than life. The signals are real `Controller`s with real programs;
## cars on the street follow each other lane by lane, and everyone else waits in a queue at the stop line.
## It touches nothing in the scene, so it may run on a worker thread.

const DT := 1.5                 # a car's step; a queue moves off at about 1,850 an hour a lane
const JAM := 7.2
const WARM := 300.0
const SPAN := 900.0

class Car:
	var x := 0.0
	var v := 0.0
	var born := 0.0
	var free := 0.0             # seconds the way would take with nothing in it
	var from := 0.0
	var stops := 0
	var still := false
	var out := 1.0e9            # where it leaves the street
	var trace := PackedVector2Array()

var c: Corridor
var plans: Array
var vols: Array
var hour := 0.0                 # seconds of the day it starts at
var ctls: Array[Controller] = []
var done := false
var result := {}
var _rng := RandomNumberGenerator.new()
var _dice: Array[RandomNumberGenerator] = []
var _queue: Array = []          # by signal: phase -> cars waiting
var _side_delay := 0.0
var _side_n := 0.0
var _by_phase: Array = []


func _init(corridor: Corridor, period: int, with: Array, volumes: Array, seed_ := 5) -> void:
	c = corridor
	plans = with
	vols = volumes
	hour = float(Corridor.PERIODS[period][2]) * 60.0
	_rng.seed = seed_
	# Each source of cars has its own dice, so that two plans meet the same traffic.
	for i in c.sites.size() + 2:
		var d := RandomNumberGenerator.new()
		d.seed = seed_ * 1000 + i
		_dice.append(d)
	for i in c.sites.size():
		var s := c.sites[i]
		var k := Controller.new()
		k.prog = s.ctl.prog.duplicate(true)
		k.prog.patterns = [plans[i].duplicate(true)]
		k.prog.day_plan = [[0, 1]]
		k.prog.mode = "TOD"
		for d in s.ctl.detectors:
			var mode: String = d.mode
			if mode == "presence":
				k.detectors.append({"phase": d.phase, "delay": 0.0, "extend": 0.0, "mode": "presence", "on": false, "failed": false, "t_on": 0.0, "t_off": 9.0, "holding": false})
		ctls.append(k)
		_queue.append({})
		_by_phase.append({})


## Runs it all. Call from anywhere; the answer is in `result` when `done`.
func run() -> void:
	for i in ctls.size():
		ctls[i].warm_start(hour - WARM - 120.0)
	var ways := [[], []]
	for way in 2:
		var first := 0 if way == 0 else c.sites.size() - 1
		for l in c.lanes(first, c.up[first] if way == 0 else c.down[first]):
			ways[way].append([] as Array[Car])
	var finished := [[], []]
	var traces := []
	var t := -WARM
	while t < SPAN:
		for i in ctls.size():
			_sense(i)
			for k in int(DT / 0.1):
				ctls[i].tick()
		for way in 2:
			_arrive(way, ways[way], t)
			for lane: Array in ways[way]:
				_drive(way, lane, t, finished[way], traces)
		for i in ctls.size():
			_serve(i, t, ways)
		t += DT
	var r := {}
	# By way: cars, seconds lost by each and stops of each.
	var cars := PackedFloat64Array()
	var lost := PackedFloat64Array()
	var halts := PackedFloat64Array()
	for way in 2:
		var time := 0.0
		var free := 0.0
		var stops := 0.0
		var n: float = maxf(1.0, finished[way].size())
		for q: Car in finished[way]:
			time += q.born
			free += q.free
			stops += q.stops
		cars.append(finished[way].size())
		lost.append(maxf(0.0, time - free) / n)
		halts.append(stops / n)
		r["up" if way == 0 else "down"] = {"n": finished[way].size(), "time": time / n, "delay": lost[way], "stops": halts[way]}
	var side := _side_delay / maxf(1.0, _side_n)
	r.side = {"n": _side_n, "delay": side}
	var on_street := cars[0] + cars[1]
	var all := lost[0] * cars[0] + lost[1] * cars[1]
	var street := all / maxf(on_street, 1.0)
	var halted := (halts[0] * cars[0] + halts[1] * cars[1]) / maxf(on_street, 1.0)
	r.delay = (all + _side_delay) / maxf(on_street + _side_n, 1.0)
	r.street = street
	r.stops = halted
	# What a plan is judged by: seconds lost by everyone, and a stop on the street counts for eight more.
	r.index = street * 0.6 + side * 0.4 + halted * 8.0
	r.phases = _by_phase
	r.traces = traces
	r.start = hour
	result = r
	done = true


func _green(i: int, phase: int) -> bool:
	var k := ctls[i]
	var r: int = Controller.RING[phase]
	return k.phase[r] == phase and k.iv[r] == Controller.GREEN and k.lead_t[r] <= 0.0


func _sense(i: int) -> void:
	for d in ctls[i].detectors:
		var phase: int = d.phase
		var waits: float = _queue[i].get(phase, 0.0)
		d.on = waits >= 1.0 or phase == c.up[i] or phase == c.down[i]
	if _rng.randf() < 0.012:
		for q: int in Controller.PEDS:
			if ctls[i].prog.ped_use[q] and _rng.randf() < 0.4:
				ctls[i].ped_button[q] = 1


func _limit(way: int, x: float) -> float:
	var y := x if way == 0 else c.length() - x
	for i in c.at.size() - 1:
		if y < c.at[i + 1]:
			return c.speed[i]
	return c.speed[-1]


## Cars onto the street at its two ends. Half come in bunches, let go by a signal farther out.
func _arrive(way: int, ways: Array, t: float) -> void:
	var first := 0 if way == 0 else c.sites.size() - 1
	var v: float = vols[first].get(c.up[first] if way == 0 else c.down[first], 300.0)
	var each: float = v / ways.size() / 3600.0 * DT
	var bunch := 1.6 if fposmod(t + way * 37.0, 90.0) < 40.0 else 0.52
	for lane: Array in ways:
		if _dice[way].randf() < each * bunch and (lane.is_empty() or (lane[-1] as Car).x > -130.0):
			lane.append(_car(way, -150.0, t))


func _car(way: int, x: float, t: float) -> Car:
	var q := Car.new()
	q.x = x
	q.from = x
	q.born = t
	q.v = _limit(way, x) * 0.8
	# One in eight turns off at each signal on the way.
	for k in range(1, c.sites.size()):
		var s := _stop(way, k)
		if s > x + 20.0 and _rng.randf() < 0.13:
			q.out = s + 12.0
			break
	return q


## Where the k-th stop line on a way is, from that way's own start.
func _stop(way: int, k: int) -> float:
	return c.at[k] if way == 0 else c.length() - c.at[c.sites.size() - 1 - k]


func _drive(way: int, lane: Array, t: float, finished: Array, traces: Array) -> void:
	var end := c.length() + 40.0
	var lead: Car = null
	var i := 0
	while i < lane.size():
		var q: Car = lane[i]
		var v := minf(_limit(way, q.x), q.v + 1.7 * DT)
		var x := q.x + v * DT
		if lead:
			x = minf(x, lead.trace[-1].y - JAM)
		for k in c.sites.size():
			var s := _stop(way, k)
			if q.x <= s and x > s:
				var j := k if way == 0 else c.sites.size() - 1 - k
				if not _go(j, c.up[j] if way == 0 else c.down[j], s - q.x, q.v):
					x = maxf(q.x, s - 0.5)
				break
		x = maxf(x, q.x)
		q.trace.append(Vector2(t, q.x))
		q.v = (x - q.x) / DT
		q.x = x
		if q.v < 1.0 and not q.still:
			q.still = true
			q.stops += 1
		elif q.v > 4.0:
			q.still = false
		if x > end or x > q.out:
			if q.born > 0.0:
				var way_x := x - q.from
				q.free = way_x / _mean(way, q.from, x)
				q.born = t + DT - q.born
				finished.append(q)
			if t > SPAN - 420.0 and way_long(q) and traces.size() < 240:
				q.trace.append(Vector2(t + DT, x))
				traces.append([way, q.trace])
			lane.remove_at(i)
			lead = null if i == 0 else lead
			continue
		lead = q
		i += 1


func way_long(q: Car) -> bool:
	return q.trace.size() > 6


func _mean(way: int, a: float, b: float) -> float:
	var secs := 0.0
	var n := 12
	for k in n:
		secs += (b - a) / n / _limit(way, lerpf(a, b, (k + 0.5) / n))
	return (b - a) / maxf(secs, 0.1)


## Green, or a yellow too late to stop for.
func _go(i: int, phase: int, left: float, v: float) -> bool:
	if _green(i, phase):
		return true
	var k := ctls[i]
	for r in 2:
		if k.phase[r] == phase and k.iv[r] == Controller.YELLOW:
			return k.t[r] < v / 6.0 and left < v * DT
	return false


## Everyone who is not on the street: side streets and left turns, as queues.
func _serve(i: int, t: float, ways: Array) -> void:
	var p := ctls[i].prog
	for phase: int in vols[i]:
		if phase == c.up[i] or phase == c.down[i] or not bool(p.in_use[phase]):
			continue
		var n := c.lanes(i, phase)
		var q: float = _queue[i].get(phase, 0.0)
		var come := 0
		var rate := float(vols[i][phase]) / 3600.0 * DT
		while _dice[i + 2].randf() < rate:
			come += 1
			rate -= 1.0
		q += come
		var go := 0.0
		if _green(i, phase):
			go = n * DT / 2.0
		elif p.fya[phase] and _green(i, phase + 1 if phase % 2 == 1 else phase):
			# Through gaps in the traffic coming the other way.
			var facing: float = vols[i].get(phase + 1, 0.0)
			go = DT / 2.0 * maxf(0.05, 0.75 - facing / (1800.0 * c.lanes(i, phase + 1)))
		var left := minf(q, go)
		q -= left
		_queue[i][phase] = q
		if t >= 0.0:
			_side_n += come
			_side_delay += q * DT
			var b: Dictionary = _by_phase[i].get(phase, {"n": 0.0, "delay": 0.0, "most": 0.0})
			b.n = float(b.n) + come
			b.delay = float(b.delay) + q * DT
			b.most = maxf(b.most, q)
			_by_phase[i][phase] = b
		# Some of a side street's cars turn on to the street.
		if phase % 2 == 0 and left > 0.0 and _rng.randf() < left * 0.3:
			var way := _rng.randi() % 2
			var k := i if way == 0 else c.sites.size() - 1 - i
			var x := _stop(way, k) + 14.0
			if k < c.sites.size() - 1:
				_join(ways[way], way, x, t)


func _join(ways: Array, way: int, x: float, t: float) -> void:
	for lane: Array in ways:
		var at_ := 0
		while at_ < lane.size() and (lane[at_] as Car).x > x:
			at_ += 1
		if (at_ == 0 or (lane[at_ - 1] as Car).x > x + 9.0) and (at_ == lane.size() or (lane[at_] as Car).x < x - 12.0):
			var q := _car(way, x, t)
			q.v = 5.0
			q.trace.append(Vector2(t - DT, x - 5.0))
			lane.insert(at_, q)
			return
