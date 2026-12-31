extends Node3D
## How long the queues get at signals, by themselves and without a window:
##   godot --headless --path game res://scenes/queue_bench.tscn -- --test --hour=17.25 [--map=merrimack] [--maps=<folder>]
##         [--signals=3,14,15] [--minutes=7] [--density=1.0] [--moves] [--seed=5]
## The same drivers come every time, so two builds of a map can be laid side by side. For each signal it prints the lanes
## for lefts and the others by themselves: cars that went through, the longest queue, how much of the time the queue
## reached back to the start of its lane, and the seconds a car stood, in the mean and at most. --moves has a line for each
## lane as well: which way it goes, its phase and its turns, and how long the five who stood longest did.

const WARM := 150.0          # seconds before anything is counted
const CLOSE := 230.0         # metres from the middle of a run

var world := World.new()
var signals := Signals.new()
var traffic := Traffic.new()


func _ready() -> void:
	var hour := float(GameState.args.get("hour", 17.25))
	var minutes := float(GameState.args.get("minutes", 7.0))
	GameState.traffic_density = float(GameState.args.get("density", 1.0))
	add_child(world)
	world.setup(Maps.find(GameState.map_id))
	world.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(signals)
	signals.setup(world.net, hour * 3600.0)
	signals.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(traffic)
	traffic.setup(world.net, signals)
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	traffic.hour = hour
	var only := str(GameState.args.get("signals", "")).split(",", false)
	var left: Array = signals.corners.filter(func(s: SignalSite) -> bool: return only.is_empty() or str(s.id) in only)
	while not left.is_empty():
		# Those close to the first of them are looked at in the same run.
		var s: SignalSite = left[0]
		var some := left.filter(func(o: SignalSite) -> bool: return o.at.distance_to(s.at) < CLOSE)
		_measure(s.at, some, minutes)
		left = left.filter(func(o: SignalSite) -> bool: return o not in some)
	get_tree().quit()


func _measure(at: Vector3, sites: Array, minutes: float) -> void:
	var first := int(GameState.args.get("seed", 5))
	Dice.again(first)
	traffic._rng.seed = 94 + first
	traffic.riders._rng.seed = 94 + first
	traffic.clear()
	traffic.focus = at
	signals.focus = at
	signals.refresh()
	for o in signals.awake:
		o.catch_up = 0
	traffic._find_near()
	traffic.populate()
	var lanes := []
	var sums := {}
	for s: SignalSite in sites:
		sums[s.id] = [_none(), _none()]
		for a: Dictionary in s.approaches:
			for q: Dictionary in a.lanes:
				var t: Dictionary = sums[s.id][int(q.mv == "L" and a.leftPhase > 0)]
				t.lanes += 1
				lanes.append([traffic.lane(int(q.id)), t, {}, _none(), "%d %s phase %d %s" % [s.id, a.bound, a.leftPhase if q.mv == "L" and a.leftPhase > 0 else a.phase, q.mv], {}])
	for i in int((WARM + minutes * 60.0) * 15.0):
		if i % 15 == 0:
			traffic._find_near()
			traffic.riders.look()
			signals.refresh()
		if i % 3 != 2:
			signals.step()
		traffic._plan()
		traffic._go()
		if i % 15 == 0:
			for q: Array in lanes:
				_look(q, i >= WARM * 15.0)
	for id: int in sums:
		var said := ""
		for k: int in [1, 0]:
			var t: Dictionary = sums[id][k]
			said += "  %s n %d most %d back %.3f mean %.0f wait %d" % [["others", "lefts"][k], t.n, t.most, t.back / maxf(1.0, minutes * 60.0 * t.lanes), float(t.stood) / maxf(1.0, t.n), t.wait]
		print("QUEUE %d%s" % [id, said])
	if GameState.args.has("moves"):
		for q: Array in lanes:
			var long: Array = q[5].values()
			long.sort()
			long.reverse()
			print("MOVE %s: n %d most %d mean %.0f longest %s" % [q[4], q[3].n, q[3].most, float(q[3].stood) / maxf(1.0, q[3].n), long.slice(0, 5)])


func _none() -> Dictionary:
	return {"n": 0, "most": 0, "back": 0, "stood": 0, "wait": 0, "lanes": 0}


## Once a second: who stands in this lane, and for how long they have in all.
func _look(q: Array, counts: bool) -> void:
	var l: Traffic.Lane = q[0]
	var now := {}
	var stood := 0
	var last := INF
	for c: Traffic.Car in l.cars:
		var still := int(c.v < 1.0)
		now[c.uid] = q[2].get(c.uid, 0) + still
		if still:
			stood += 1
			last = minf(last, c.s - c.length)
	for t: Dictionary in [q[1], q[3]] if counts else []:
		for uid: int in now:
			t.stood += int(now[uid] > q[2].get(uid, 0))
			t.wait = maxi(t.wait, now[uid])
		for uid: int in q[2]:
			t.n += int(not now.has(uid))
		t.most = maxi(t.most, stood)
		t.back += int(stood > 1 and last < 9.0)
	if counts:
		q[5].merge(now, true)
	q[2] = now
