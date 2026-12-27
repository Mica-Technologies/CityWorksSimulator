extends Node3D
## Tests of the metro, without a window:
##   godot --headless --path game res://scenes/metro_test.tscn -- --test
## The tracks join up and are not too steep or too sharp, platforms are straight and level, ways in are off the road, two hours of
## trains keep their distance and the timetable, a red signal stops whoever passes it, and brakes stop a train where they should.

var fails := 0
var checks := 0
var net: MetroNet
var map := {}


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	map = Maps.find(GameState.map_id)
	net = MetroNet.open(map.dir) if not map.is_empty() else null
	check(net != null, "the map has a metro")
	if net:
		_tracks()
		_stations()
		_physics()
		_by_hand()
		_service()
		_signals()
	_together()
	_other_shapes()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Lines that are not like this map's: the runs and the words for them have to be found on any.
func _other_shapes() -> void:
	var made := func(shape: Dictionary, meet: Array) -> MetroNet:
		var m := MetroNet.new()
		for id: String in shape:
			var l: Array = []
			for i: int in shape[id][0]:
				var s := MetroNet.Station.new()
				s.id = id + str(i)
				s.name = "%s Street %d" % [id.capitalize(), i]
				s.line = id
				s.c = shape[id][1] * 600.0 * i
				m.stations[s.id] = s
				l.append(s.id)
			m.lines[id] = {"id": id, "name": id.capitalize() + " Line", "stations": l}
		if not meet.is_empty():
			m.stations[meet[0]].below = meet[1]
			m._changes = {meet[0]: true, meet[1]: true}
		m.main = shape.keys()[0]
		return m
	for count in range(3, 13):
		var o: Dictionary = made.call({"red": [count, Vector3.RIGHT]}, []).runs()
		var l: Array = range(count).map(func(i: int) -> String: return "red%d" % i)
		check(o.yard == l[-1] and o.out == l[0] and not o.has("other"), "%d stations: from the yard to the far end, and no other line" % count)
		check(l.find(o.first) < l.find(o.yard) and l.find(o.work) < count - 1 and l.find(o.meet) in range(1, count - 1) and l.find(o.past) in range(1, count - 1), "%d stations: every run goes somewhere: %s" % [count, o])
		check(o.words.to == "east" and o.words.from == "west" and o.words.meet.begins_with("Red Street"), "%d stations: with the line's own names" % count)
		for k: String in MetroTrade.KINDS:
			if k != "weft":
				for t: String in [MetroTrade.KINDS[k][0]] + MetroTrade.KINDS[k][1]:
					check(not "{" in t.format(o.words), "%s: %s" % [k, t.format(o.words)])
	var two: Dictionary = made.call({"red": [6, Vector3.FORWARD], "blue": [3, Vector3.LEFT]}, ["blue1", "red2"]).runs({"power": "in the old town"})
	check(two.meet == "red2" and two.other == "blue" and two.other_meet == "blue1" and two.other_end == "blue2", "two lines: the relief is where they meet: %s" % two)
	check(two.words.to == "north" and two.words.other_to == "west" and two.words.power == "in the old town", "two lines: each with its own direction, and the map's words")


func _tracks() -> void:
	for t: MetroNet.Track in net.tracks.values():
		var steep := 0.0
		var gap := 0.0
		var sharp := 1e9
		for i in range(1, t.pts.size()):
			var d := t.pts[i] - t.pts[i - 1]
			steep = maxf(steep, absf(d.y) / Vector2(d.x, d.z).length())
			gap = maxf(gap, d.length())
			if i > 2 and i < t.pts.size() - 2:
				var a := Vector2(t.pts[i].x - t.pts[i - 2].x, t.pts[i].z - t.pts[i - 2].z)
				var b := Vector2(t.pts[i + 2].x - t.pts[i].x, t.pts[i + 2].z - t.pts[i].z)
				sharp = minf(sharp, (a.length() + b.length()) / 2.0 / maxf(1e-6, absf(a.angle_to(b))))
		check(steep < 0.045, "%s: %.1f%% at the steepest" % [t.id, steep * 100.0])
		check(gap < 6.0, "%s: no gaps, %.1f m" % [t.id, gap])
		check(sharp > (240.0 if t.kind == "main" else 100.0), "%s: curves of %.0f m and more" % [t.id, sharp])
		for j: Array in [t.a, t.b]:
			if not j.is_empty():
				var o: MetroNet.Track = net.tracks[j[0]]
				var end := t.pts[0] if j == t.a else t.pts[-1]
				check(o.at(j[1]).distance_to(end) < 0.12, "%s joins %s, %.2f m off" % [t.id, j[0], o.at(j[1]).distance_to(end)])
	for l: String in net.lines:
		var n: int = net.lines[l].stations.size()
		check(net.lines[l].length > 9000.0 and net.lines[l].length < 12000.0 and n >= 10 and n <= 14, "%s: %.0f m, %d stations" % [l, net.lines[l].length, n])


func _stations() -> void:
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map.dir.path_join("world.json")))
	# Half the narrowest road of each kind, and more for more lanes.
	var wide := {"main": 9.0, "major": 8.0, "minor": 6.0, "collector": 5.0, "local": 4.0, "freeway": 14.0, "ramp": 4.0}
	for s: MetroNet.Station in net.stations.values():
		for k in 2:
			var t: MetroNet.Track = net.tracks[s.line + str(k)]
			var a := t.at(s.at[k][0])
			var b := t.at(s.at[k][1])
			check(absf(a.y - b.y) < 0.12, "%s: level, %.2f m" % [s.name, absf(a.y - b.y)])
			var off := 0.0
			for i in 9:
				var p := t.at(lerpf(s.at[k][0], s.at[k][1], i / 8.0))
				off = maxf(off, Geometry3D.get_closest_point_to_segment(p, a, b).distance_to(p))
			check(off < 0.06, "%s: straight, %.2f m" % [s.name, off])
		check(s.below != "" or not s.ways.is_empty(), "%s has a way in" % s.name)
		for w: Dictionary in s.ways:
			var p := MetroNet.v3(w.p)
			var least := 1e9
			for e: Dictionary in world.edges:
				var pts: Array = e.pts
				for i in range(0, pts.size() - 3, 2):
					var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(pts[i], pts[i + 1]), Vector2(pts[i + 2], pts[i + 3]))
					least = minf(least, q.distance_to(Vector2(p.x, p.z)) - wide.get(e.cls, 5.0) - 1.8 * float(e.get("n", 1)) + 1.8)
			check(least > 2.0, "%s, %s: the way in is off the road, %.1f m" % [s.name, w.street, least])


func _physics() -> void:
	var t := MetroTrain.new()
	t.ai = false
	t.path = net.route("warp", -1, 1, 1)
	t.x = 4300.0
	t.room = 1e9
	t.notch = 4
	t.v = 22.35
	t.notch = -4
	var from := t.x
	var n := 0
	while t.v > 0.0 and n < 4000:
		t.step(1.0 / 60.0)
		n += 1
	check(t.x - from > 200.0 and t.x - from < 270.0, "full service from 50 mph: %.0f m in %.1f s" % [t.x - from, n / 60.0])
	from = t.x
	t.v = 22.35
	t.push = 0.0
	t.emergency = true
	n = 0
	while t.v > 0.0 and n < 4000:
		t.step(1.0 / 60.0)
		n += 1
	check(t.x - from > 150.0 and t.x - from < 200.0, "emergency from 50 mph: %.0f m" % (t.x - from))
	t.emergency = false
	t.notch = 4
	n = 0
	while t.v < 20.0 and n < 6000:
		t.step(1.0 / 60.0)
		n += 1
	check(n / 60.0 > 20.0 and n / 60.0 < 60.0, "45 mph in %.0f s" % (n / 60.0))
	t.notch = 0
	t.v = 0.0
	t.push = 0.0
	from = t.x
	for i in 300:
		t.step(1.0 / 60.0)
	check(t.x == from, "it stands on a hill")


## Drives the whole line by what the walk-through says, with a person's slowness.
func _by_hand() -> void:
	for line: String in net.lines:
		var t := MetroTrain.new()
		t.ai = false
		t.path = net.route(line, -1, 1, 1)
		t.x = t.path.stops[0].x
		t.path.stops[0].done = true
		var i := 1
		var now := 0.0
		var wait := 0.0
		var worst := 0.0
		var fast := 0.0
		var where := 0.0
		while i < t.path.stops.size() and now < 3000.0:
			now += 1.0 / 30.0
			wait -= 1.0 / 30.0
			if wait <= 0.0:
				var to := t.advice()
				if to != t.notch:
					t.notch += signi(to - t.notch)
					wait = 0.12
			t.step(1.0 / 30.0)
			if t.v - t.path.cap(t.x) > fast:
				fast = t.v - t.path.cap(t.x)
				where = t.x
			var s: Dictionary = t.path.stops[i]
			if t.v == 0.0 and absf(t.x - s.x) < 8.0:
				worst = maxf(worst, absf(t.x - s.x))
				check(absf(t.x - s.x) < 1.0, "%s: by hand at %s, %.2f m off" % [line, s.id, t.x - s.x])
				s.done = true
				i += 1
		check(i == t.path.stops.size(), "%s: by hand to stop %d of %d in %.0f s, never more than %.2f m off" % [line, i, t.path.stops.size(), now, worst])
		check(fast < 0.9, "%s: within the limits, %.1f m/s over at %.0f" % [line, fast, where])
		print("  %s by hand: %.1f min without standing, %.2f m off at most" % [line, now / 60.0, worst])


func _service() -> void:
	var from := Time.get_ticks_msec()
	var sim := MetroSim.make(net)
	print("  timetable made in %d ms" % (Time.get_ticks_msec() - from))
	for l: String in net.lines:
		var p: Dictionary = sim.plans[l]
		print("  %s: %.1f min one way, %.1f the other, standing %.1f, round %.1f min, %d trains" % [l, p[-1].time / 60.0, p[1].time / 60.0, p.rest / 60.0, p.cycle / 60.0, int(p.cycle / p.headway)])
		for w: int in [-1, 1]:
			check(p[w].time > 960.0 and p[w].time < 1500.0, "%s: %.1f min" % [l, p[w].time / 60.0])
			check(p[w].arrive.size() == net.lines[l].stations.size(), "%s: every stop in the timetable" % l)
			for i in range(1, p[w].arrive.size()):
				check(p[w].arrive[i] > p[w].leave[i - 1] and p[w].leave[i] >= p[w].arrive[i], "%s: times in order at stop %d" % [l, i])
			check(absf(p[-1].time + p[1].time + 2.0 * p.rest - p.cycle) < 1.0, "%s: the round adds up" % l)
	sim.populate(8.0 * 3600.0)
	var n := sim.trains.size()
	var wanted := 0
	for l: String in net.lines:
		wanted += int(sim.plans[l].cycle / sim.plans[l].headway)
	check(n == wanted, "%d trains of %d" % [n, wanted])
	var late := {"most": 0.0, "stops": 0, "trips": 0, "early": 0}
	sim.happened.connect(func(t: MetroTrain, what: String, _i: Variant) -> void:
		if what == "arrived":
			late.stops += 1
			late.most = maxf(late.most, sim.time - sim.due(t, t.trip.i, false))
		elif what == "left" and sim.time < sim.due(t, t.trip.i - 1) - 0.2:
			late.early += 1
		elif what == "tripped":
			late.trips += 1)
	from = Time.get_ticks_msec()
	var both := 0
	var fast := 0.0
	for i in 7200 * 5:
		sim.step(0.2)
		var seen := {}
		for t in sim.trains:
			fast = maxf(fast, t.v - t.path.cap(t.x))
			for r: String in sim._inside(t):
				if r != "" and seen.has(r):
					both += 1
				seen[r] = true
	print("  two hours of trains in %d ms: %d stops, %.0f s late at most" % [Time.get_ticks_msec() - from, late.stops, late.most])
	check(both == 0, "never two trains in a block: %d" % both)
	check(late.trips == 0, "no computer driver passes a red signal")
	check(late.early == 0, "nobody leaves early: %d" % late.early)
	check(late.most < 60.0, "on time within a minute: %.0f s" % late.most)
	check(late.stops > n * 40, "%d stops made" % late.stops)
	check(fast < 1.0, "nobody is over the limit, %.1f m/s" % fast)


func _signals() -> void:
	var sim := MetroSim.make(net)
	sim.populate(10.0 * 3600.0)
	var start := sim.departure("warp", -1, sim.time + 600.0)
	var t := sim.in_yard("yard3", "warp")
	sim.book(t, start)
	check(not sim.trains.any(func(o: MetroTrain) -> bool: return o.ai and o.line == "warp" and o.chain == t.chain), "the player's run is nobody else's")
	var drove := func(seconds: float, by: Callable) -> void:
		for i in int(seconds * 10.0):
			by.call()
			sim.step(0.1)
	var going := [false]
	var follow := func() -> void:
		for s: Dictionary in t.path.stops:
			if going[0] and t.v == 0.0 and absf(s.x - t.x) < 1.0:
				s.done = true
		var to := t.advice()
		t.notch += signi(to - t.notch)
	drove.call(240.0, follow)
	check(t.v == 0.0 and absf(t.x - t.path.stops[0].x) < 1.0, "out of the yard to the platform: %.1f m off, %s" % [t.x - t.path.stops[0].x, t.why])
	going[0] = true
	# A signal held at red some way ahead. Whoever drives at it is stopped just past it.
	var red := ""
	var at := 0.0
	for b: Dictionary in t.path.parts:
		if b.a > t.x + 700.0 and b.what == "line":
			red = b.res
			at = b.a
			break
	sim.stop_here[red] = "test"
	var told := []
	sim.happened.connect(func(o: MetroTrain, what: String, info: Variant) -> void:
		if o == t:
			told.append([what, info]))
	drove.call(200.0, follow)
	check(t.v == 0.0 and t.x < at and t.x > at - 40.0, "a good driver waits at the red: %.0f m before it" % (at - t.x))
	check(not told.any(func(q: Array) -> bool: return q[0] in ["tripped", "penalty"]), "and nothing has gone off: %s" % [told.filter(func(q: Array) -> bool: return q[0] != "code")])
	drove.call(60.0, func() -> void: t.notch = 2)
	check(told.any(func(q: Array) -> bool: return q[0] == "tripped") and t.v == 0.0, "passing it trips the train")
	check(t.x > at and t.x < at + 60.0, "within %.0f m" % (t.x - at))
	# Too fast for too long: the train brakes by itself.
	sim.stop_here.clear()
	t.tripped = ""
	t.x = 3000.0
	t.v = 21.0
	sim.slow = [[t.path.where(3300.0)[0].id, t.path.where(3300.0)[1] - 200.0, t.path.where(3300.0)[1] + 200.0, 15]]
	sim.set_slow(sim.slow)
	told.clear()
	drove.call(60.0, func() -> void: t.notch = 1)
	check(told.any(func(q: Array) -> bool: return q[0] == "penalty") and t.v == 0.0, "speeding brings the brakes on: %s, %.1f m/s" % [told, t.v])
	# No power, no pull; open doors, no pull.
	t.penalty = false
	t.open[0] = true
	drove.call(5.0, func() -> void: t.notch = 4)
	check(t.v == 0.0, "it does not go with a door open")
	t.open[0] = false
	drove.call(3.0, func() -> void: t.notch = 0)
	sim.dead = [[t.path.where(t.x)[0].id, -1e9, 1e9]]
	drove.call(5.0, func() -> void: t.notch = 4)
	check(t.v == 0.0, "nor with the power off")


## One player drives; for another, whose own timetable runs that train, it is where the first has it.
func _together() -> void:
	var a := MetroSim.make(net)
	var b := MetroSim.make(net)
	a.populate(36000.0)
	b.populate(36000.7)
	var t: MetroTrain = null
	for q in a.trains:
		if q.line == "warp" and q.way == 1 and q.state == "stop" and q.trip.i > 0 and q.trip.i < q.path.stops.size() - 3:
			t = q
	check(t != null, "a train stands at a station")
	if t == null:
		return
	t.ai = false
	a.skip[t.line + str(t.chain)] = true
	var before := b.trains.size()
	var there := b.hear(null, a.wire(t, true))
	check(there != null and there.away and not there.ai and b.trains.size() == before, "the train of the timetable is the one that is taken over, and no other comes or goes")
	b.populate(36000.7)
	check(there in b.trains and b.trains.filter(func(q: MetroTrain) -> bool: return q.line == t.line and is_equal_approx(q.chain, t.chain)).size() == 1, "nor when the clock jumps")
	t.open = [false, false]
	var worst := 0.0
	var said: Variant = null
	var times := 0
	for i in 1500:
		t.notch = 0 if t.v > 14.0 else (4 if i < 900 else -2)
		if i >= 900:
			t.notch = -2
		t.state = "run" if t.shut() else "stop"
		a.step(0.1)
		b.step(0.1)
		if i % 5 == 0:
			var v := a.wire(t, true)
			times += 1
			said = v
			there = b.hear(there, v)
		worst = maxf(worst, absf(there.x - t.x))
	check(t.v == 0.0 and t.x > 400.0 and times > 0 and said != null, "it runs and stops again")
	check(worst < 3.0, "it is never more than %.2f m from where it is for its driver" % worst)
	check(absf(there.x - t.x) < 0.1 and there.v == 0.0, "and stands where it stands")
	t.open = [false, true]
	there = b.hear(there, a.wire(t, true))
	for i in 40:
		b.step(0.1)
	check(there.doors[1] == 1.0 and there.doors[0] == 0.0, "its doors open")
	check(MetroSim.gist(1, a.wire(t, true)) == MetroSim.gist(1, a.wire(t, true)), "while it stands there is nothing new to tell")
	for bad: Variant in [[], "x", [t.line, 5, "", 0, 0, "warp0", 1.0, 0.0, 0.0, "run", 0.0, 0, 0, 0, true, [], [], 0], [t.line, 1, "", 0, 0, "warp0", NAN, 0.0, 0.0, "run", 0.0, 0, 0, 0, true, [], [], 0]]:
		check(b.hear(there, bad) == there and there.v == 0.0, "nonsense from the network changes nothing")
	b.give_back(there)
	check(there.ai and not there.away and not b.skip.has(there.line + str(there.chain)), "when they give it up the computer goes on with it")
	# And one that is still in the yard.
	var y := a.in_yard("yard2", "warp")
	var z := b.hear(null, a.wire(y, false))
	check(z != null and z.state == "yard" and absf(z.x - y.x) < 0.1 and z.car(0).origin.distance_to(y.car(0).origin) < 0.1, "a train in the yard is there for the other too")
	a.book(y, a.departure("warp", -1, a.time + 125.0))
	z = b.hear(z, a.wire(y, true))
	check(is_equal_approx(z.chain, y.chain) and b.skip.has("warp" + str(y.chain)), "and has the same run when it goes out")
