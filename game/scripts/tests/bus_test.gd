extends Node
## Tests of the buses without a window:
##   godot --headless --path game res://scenes/bus_test.tscn -- --test [--map=merrimack]
## The routes are real ways down real lanes, stops are where the rules put them, the doors, ramp and brakes hold each
## other as they should, the marks come out right, people get on and off, and a bus can be driven to every kerb.

const STEP := 1.0 / 60.0

var fails := 0
var checks := 0
var map_id := GameState.map_id
var world := {}
var net: TransitNet


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 40:
			print("FAIL  ", what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_id = a.trim_prefix("--map=")
	var dir: String = Maps.find(map_id).dir
	world = Streets.read(dir)
	net = TransitNet.at(dir, world)
	check(net != null, "the map has a bus network")
	if net:
		_stops()
		_room_ahead(dir)
		_routes()
		_plans()
	_systems()
	_marks()
	_at_the_line()
	_at_the_tracks()
	_whose_doing()
	_where_it_stands()
	_stuck()
	await _shoved()
	if net:
		_ride()
		_stops_look()
		_signs()
		_runs()
		_wants_out()
		_asks_twice()
		_brings()
		_rings_late()
		_no_room()
		_mixed()
		_how_far()
		# A body moves by the length of a physics step only inside one.
		await get_tree().physics_frame
		_drive()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Nobody is parked in a stop, nor so close ahead of it that a bus cannot swing out.
func _room_ahead(dir: String) -> void:
	var grid: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("map.json")))
	var chunk := float(grid.chunk)
	var half := float(grid.half)
	var cars := {}
	var found := 0
	for s: Dictionary in net.stops:
		var h: Vector3 = s.h
		var least := INF
		for x in range(floori((s.p.x - 40.0 + half) / chunk), floori((s.p.x + 40.0 + half) / chunk) + 1):
			for z in range(floori((s.p.z - 40.0 + half) / chunk), floori((s.p.z + 40.0 + half) / chunk) + 1):
				var path := dir.path_join("chunks/%d_%d.bin" % [x, z])
				if not cars.has(path):
					var at := PackedVector3Array()
					var inst := PackFile.open(FileAccess.get_file_as_bytes(path)).instances() if FileAccess.file_exists(path) else {}
					for n: String in inst:
						if n.begins_with("car_"):
							var d: PackedFloat32Array = inst[n]
							for i in d.size() / 16:
								at.append(Vector3(d[i * 16 + 3], d[i * 16 + 7], d[i * 16 + 11]))
					cars[path] = at
				for c: Vector3 in cars[path]:
					var to: Vector3 = c - s.p
					var side := to.dot(Vector3(h.x, 0, h.z).cross(Vector3.UP))
					if side > -3.2 and side < 0.5 and to.dot(h) > -24.0 and to.dot(h) < 40.0:
						found += 1
						least = minf(least, to.dot(h) - 2.6)
		check(least > 8.0, "stop %d, %s: the next parked car is %.1f m past the sign" % [s.id, s.name, least])
	check(found > 0, "there are parked cars near the stops")


func _stops() -> void:
	var far := 0
	for s: Dictionary in net.stops:
		var name_ := "stop %d, %s" % [s.id, s.name]
		check(s.routes.size() > 0, name_ + " has a route")
		var h: Vector3 = s.h
		check(absf(h.length() - 1.0) < 0.01, name_ + " has a heading")
		var ids := net.lanes([s.e, s.dir])
		check(not ids.is_empty(), name_ + " is on a street with lanes its way")
		if ids.is_empty():
			continue
		var q := net.along(ids[-1], s.p)
		var to: Vector3 = s.p - q[0]
		var r := Vector3(q[2].x, 0, q[2].z).normalized().cross(Vector3.UP)
		check(q[2].dot(h) > 0.95, name_ + " faces the way its lane goes")
		check(to.dot(r) > 1.2 and to.dot(r) < 7.5, "%s is at the right-hand kerb: %.1f m" % [name_, to.dot(r)])
		check((s.wait - s.p).dot(r) > 0.3, name_ + ": people wait on the sidewalk")
		var l: Dictionary = world.lanes[ids[-1]]
		var long := 0.0
		var pts := Streets.lane(world, ids[-1])
		for i in pts.size() - 1:
			long += pts[i].distance_to(pts[i + 1])
		# Out of the junction on either side, with the whole bus.
		check(q[1] > 14.0 and long - q[1] > 5.0, "%s is clear of the junctions: %.0f of %.0f m" % [name_, q[1], long])
		far += 1 if q[1] < 75.0 or long - q[1] > 60.0 else 0
		for x: Dictionary in world.get("rail", {}).get("crossings", []) if world.get("rail") is Dictionary else []:
			var at: Array = x.at if x.has("at") else [1e6, 0, 1e6]
			check(Vector2(at[0] - s.p.x, at[-1] - s.p.z).length() > 25.0, name_ + " is clear of the railroad")
	print("%d stops, %d with a shelter" % [net.stops.size(), net.stops.filter(func(s: Dictionary) -> bool: return s.shelter).size()])
	check(far > net.stops.size() * 0.9, "stops are on the far side of the junction: %d of %d" % [far, net.stops.size()])


func _routes() -> void:
	# Everybody drives by the same points: working out a bus's line takes nothing away from them.
	var ends := {}
	for r: Dictionary in net.routes:
		for q: Dictionary in r.dirs:
			for h: Array in net.hops(q.legs):
				var pts := Streets.lane(net.net, h[0])
				if not ends.has(h[0]):
					ends[h[0]] = [pts.size(), pts[0]]
			net.line(q.legs)
	var bent := 0
	for id: int in ends:
		var pts := Streets.lane(net.net, id)
		bent += int(pts.size() != ends[id][0] or pts[0] != ends[id][1])
	check(bent == 0, "the lanes of the city are as they were after a bus's line is worked out: %d of %d are not" % [bent, ends.size()])
	check(net.routes.size() >= 4 and net.routes.size() <= 6, "four to six routes: %d" % net.routes.size())
	var used := {}
	for r: Dictionary in net.routes:
		for d in 2:
			var q: Dictionary = r.dirs[d]
			var name_ := "route %s to %s" % [r.number, q.to]
			check(net.hops(q.legs).size() == q.legs.size(), name_ + " can be driven lane by lane")
			var line := net.line(q.legs)
			var worst := 0.0
			for i in line.size() - 1:
				worst = maxf(worst, line[i].distance_to(line[i + 1]))
			check(worst < 60.0, "%s has no gap in it: %.0f m" % [name_, worst])
			check(net.way(q.legs[-1], r.dirs[1 - d].legs[0]).size() > 0 or q.turn.size() > 0, name_ + " can get back to its start")
			var keys: Array = q.legs.map(func(g: Array) -> int: return TransitNet.key(g))
			var was: Dictionary = {}
			for x: Dictionary in q.stops:
				var s: Dictionary = net.stops[x.stop]
				used[s.id] = true
				check(TransitNet.key([s.e, s.dir]) in keys, "%s passes its stop %s" % [name_, s.name])
				check(r.number in s.routes, "%s is on the sign at %s" % [name_, s.name])
				if not was.is_empty():
					var gap := float(x.d) - float(was.d)
					check(gap > 200.0, "%s: %s and the stop before are %.0f m apart" % [name_, s.name, gap])
					var v := gap / (float(x.t) - float(was.t))
					check(v > 2.5 and v < 14.0, "%s: %.1f m/s to %s" % [name_, v, s.name])
				was = x
			check(q.stops[0].timepoint and q.stops[-1].timepoint, name_ + " begins and ends at a timepoint")
			print("  %s: %.1f km, %d stops, %d min" % [name_, float(q.length) / 1000.0, q.stops.size(), roundi(q.stops[-1].t / 60.0)])
	check(used.size() == net.stops.size(), "every stop is used")
	check(net.lane_edges.size() > 0, "there is a bus lane")


## Trips as the trade makes them up, and the detours.
func _plans() -> void:
	var c := BusTrade.new()
	c.net = net
	c._rng.seed = 7
	var none := {}
	var round_ := 0.0
	check(BusTrade.WRONG.keys() == [""] + BusTrade.FORMS.inspect.keys() and BusTrade.WRONG.values().max() <= BusSystems.DEFECTS.size(), "every form of a walk-around says how much is wrong")
	for kind: String in BusTrade.KINDS:
		if kind == "inspect":
			continue
		var made := 0
		for i in 60:
			var j := {"kind": kind, "info": {}}
			if not c._plan(j):
				continue
			made += 1
			var q: Dictionary = net.route(j.route).dirs[j.dir]
			check(net.hops(j.legs).size() == j.legs.size(), "%s: the trip can be driven" % kind)
			var sheet := RunSheet.of(net, net.route(j.route), j.dir, j.a, j.b)
			check(sheet.list.size() >= 5 and sheet.list[0].t == 0.0, "%s: a sheet of %d stops" % [kind, sheet.list.size()])
			var keys: Array = j.legs.map(func(g: Array) -> int: return TransitNet.key(g))
			if j.has("shut"):
				check(TransitNet.key(j.shut) not in keys, "the detour leaves out the closed street")
				check(not keys.any(func(k: int) -> bool: return net.narrow.has(k)) and net.roomy(j.round), "and keeps to streets and corners a bus can turn in")
				round_ = maxf(round_, c._cost(j.round))
				for n: int in j.skips:
					sheet.skip(n, n)
			for s in sheet.list:
				var at: Dictionary = net.stops[s.stop]
				check(s.skip or TransitNet.key([at.e, at.dir]) in keys, "%s: %s is on the way" % [kind, s.name])
		none[kind] = made
	print("  plans that worked, of 60: ", none, ", longest way round %.0f m" % round_)
	for kind: String in none:
		check(none[kind] >= 10, "%s: trips can be found (%d of 60)" % [kind, none[kind]])
	c.helper.free()
	c.free()


func _run(b: BusSystems, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		b.tick(STEP)


func _systems() -> void:
	var b := BusSystems.new()
	check(b.held() != "", "the parking brake holds it")
	check(b.press("park") == "" and b.held() == "", "and lets it go")
	check(b.press("ramp") != "", "no ramp with the door shut")
	b.speed = 5.0
	check(b.press("front") != "" and b.press("rear") != "" and b.press("kneel") != "" and b.press("park") != "", "nothing opens while it rolls")
	b.speed = 0.0
	b.press("front")
	_run(b, 0.2)
	check(b.held() != "", "an open door holds the brakes")
	_run(b, 2.0)
	check(b.front == 1.0 and b.press("ramp") == "", "the door opens and the ramp may come out")
	_run(b, 4.0)
	check(b.ramp == 1.0 and b.press("front") != "", "the door cannot shut on the ramp")
	b.in_front = true
	check(b.press("ramp") != "", "the ramp stays out under somebody")
	b.in_front = false
	b.press("ramp")
	_run(b, 4.0)
	b.press("kneel")
	_run(b, 2.0)
	check(b.press("front") == "", "the door shuts")
	_run(b, 2.0)
	check(b.shut() and b.held() != "", "it does not go with its front down")
	b.press("kneel")
	_run(b, 2.0)
	check(b.held() == "", "it goes with everything put away")
	b.faults.door = true
	b.press("front")
	_run(b, 2.0)
	b.press("front")
	_run(b, 2.0)
	check(not b.shut() and b.held() != "" and not b.warnings().is_empty(), "a door that does not shut keeps it there, and says so")
	b.mend()
	_run(b, 2.0)
	check(b.shut() and b.warnings().is_empty(), "the shop cures that")
	b.faults.air = true
	var t := 0.0
	while b.air > BusSystems.LOW_AIR and t < 200.0:
		b.tick(STEP)
		t += STEP
	check(t > 20.0 and t < 120.0, "a leak shows after %.0f s" % t)
	_run(b, 60.0)
	check(b.held() != "", "and the spring brakes come on")
	b.mend()
	b.faults.hot = true
	_run(b, 80.0)
	check(b.warnings().has("HOT ENGINE") and b.top() < 24.0, "a hot engine says so and goes slowly")
	for k: String in BusSystems.DEFECTS:
		var d := BusSystems.new()
		d.defects[k] = true
		var hits := BusSystems.POINTS.filter(func(p: Array) -> bool: return d.look(p[0])[1] == k)
		check(hits.size() == 1, "%s is seen at one place on the walk-around" % k)


func _sheet() -> RunSheet:
	return RunSheet.of(net, net.routes[0], 0) if net else RunSheet.new()


func _marks() -> void:
	if net == null:
		return
	var drive := func(s: RunSheet, off: float, gap: float) -> void:
		while not s.finished():
			var t: float = s.current().t
			s.arrive(t + off - 15.0, gap)
			s.depart(t + off)
	var s := _sheet()
	drive.call(s, 20.0, 0.2)
	check(s.mark([]) == 40, "a good trip has all its marks: %d" % s.mark([]))
	s = _sheet()
	drive.call(s, -60.0, 0.2)
	# Six for each timepoint left early, twelve at most; how many a trip has depends on the map.
	var points := s.list.filter(func(x: Dictionary) -> bool: return x.timepoint and not is_same(x, s.list[-1])).size()
	check(points > 0 and s.mark([]) == 40 - mini(points * 6, 12), "running early costs: %d with %d timepoints" % [s.mark([]), points])
	s = _sheet()
	drive.call(s, 400.0, 0.2)
	var late := s.mark([])
	s.excused = 480.0
	var said := []
	s.mark(said)
	check(said.any(func(x: Array) -> bool: return "wasn't your doing" in str(x[1])) and not said.any(func(x: Array) -> bool: return str(x[1]).begins_with("On time")), "and the report says whose doing it was: %s" % [said])
	check(late < 40 and s.mark([]) == 40, "so does running late, unless it was not the driver's doing: %d" % late)
	s = _sheet()
	drive.call(s, 20.0, 1.2)
	check(s.mark([]) == 32, "stopping out in the road costs: %d" % s.mark([]))
	s = _sheet()
	s.arrive(0.0, 0.2)
	s.depart(10.0)
	s.passed(90.0, 2, 1)
	drive.call(s, 20.0, 0.2)
	check(s.mark([]) == 40 - 14, "people left behind cost most: %d" % s.mark([]))
	check(s.mark([], {"missed": 1, "wrong": 1}) == 40 - 20, "and what was missed on the walk-around")
	s = _sheet()
	s.skip(1, 2)
	s.arrive(0.0, 0.2)
	s.depart(10.0)
	check(s.next == 3 and s.list[1].state == "skipped", "a detour leaves stops out")
	# Early at the first stop, while the clock still counts down to it.
	s = RunSheet.of(net, net.routes[0], 0) if net else s
	s.arrive(-120.0, 0.1)
	check(s.here() and s.hold(-120.0) == 120.0, "early at the first stop, the bus is there and waits")
	s.depart(-90.0)
	var early := []
	s.mark(early)
	check(s.list[0].state == "served" and early.any(func(q: Array) -> bool: return str(q[1]).contains("early")), "and leaving it early costs marks: %s" % [early])
	check(absf(s.late(s.list[4].t + 90.0, s.list[4].d) - 90.0) < 0.1 and RunSheet.words(90.0) == "1 min late" and RunSheet.words(0.0) == "on time", "it knows how late it is")


func _bus(size: String) -> CityBus:
	var b := CityBus.make(size, 1)
	add_child(b)
	b.set_process(false)
	b.set_physics_process(false)
	b.driver = Player.new()
	b.sys.parked = false
	b.at_wheel = 9.0
	return b


## A whole trip with people, the bus put at each stop: on, off, the ramp, the step and a question.
## A bus before a light that shows what the test says.
class Watch extends BusWatch:
	var shows := "R"

	func light() -> String:
		return shows

	func told() -> String:
		return ""


## The mark for a red light is for whoever drives off on red, not for whoever stopped a little over the line.
func _at_the_line() -> void:
	var b := _bus("forty")
	# How far the nose is from the line, how fast it goes, and what the light shows.
	for q: Array in [
		["stops short, goes on green", [[3.0, 2.0, "R"], [0.7, 0.0, "R"], [0.7, 0.0, "G"], [0.2, 1.0, "G"], [-1.0, 2.0, "G"]], 0],
		["stops just over the line, goes on green", [[3.0, 2.0, "R"], [-0.4, 0.0, "R"], [-0.4, 0.0, "G"], [-0.6, 0.8, "G"], [-1.0, 1.2, "G"]], 0],
		["stops just over the line, goes on red", [[3.0, 2.0, "Y"], [-0.4, 0.0, "Y"], [-0.4, 0.0, "R"], [-0.6, 0.8, "R"], [-1.0, 1.2, "R"]], 1],
		["over the line on yellow, and it turns red behind it", [[3.0, 9.0, "Y"], [0.3, 9.0, "Y"], [-0.5, 9.0, "R"], [-1.5, 9.0, "R"]], 0],
		["through on red", [[3.0, 9.0, "R"], [0.3, 9.0, "R"], [-1.5, 9.0, "R"]], 1]]:
		var w := Watch.new()
		w.bus = b
		w.lane = Traffic.Lane.new()
		var got := [0]
		w.wrong.connect(func(n: int, _what: String) -> void: got[0] += 1 if n == 20 else 0)
		for x: Array in q[1]:
			w.left = x[0]
			b.speed = x[1]
			w.shows = x[2]
			w._line()
		check(got[0] == q[2], "%s: marked %d times for a red light, not %d" % [q[0], got[0], q[2]])
	b.speed = 0.0
	b.queue_free()


## How far along its lane the bus is, and the stop before railroad tracks that is judged by it.
func _at_the_tracks() -> void:
	var b := _bus("forty")
	var w := Watch.new()
	w.bus = b
	w.lane = Traffic.Lane.new()
	for i in 41:
		w.lane.pts.append(Vector3(0, 0, -6.0 * i))
		w.lane.cum.append(6.0 * i)
	w.lane.length = 240.0
	w.lane.rail = {"at": 100.0, "x": {"closed": false}}
	var off := 0.0
	for i in 100:
		b.put(Vector3(0, 0, -20.0 - i * 1.3), Vector3.FORWARD)
		w._measure()
		off = maxf(off, absf(w.s + w.nose().z))
	check(off < 0.1, "how far along its lane the bus is, is right to %.2f m" % off)
	var got := [0]
	w.wrong.connect(func(_n: int, _what: String) -> void: got[0] += 1)
	for q: Array in [["stops 1.5 m before the tracks", 1.5, 0], ["stops 10 m before them", 10.0, 0], ["does not stop", -1.0, 1]]:
		got[0] = 0
		w.halted_rail = false
		for i in 400:
			b.put(Vector3(0, 0, -70.0 - i * 0.1), Vector3.FORWARD)
			b.speed = 3.0
			w._measure()
			if q[1] > 0.0 and absf(100.0 + w.nose().z - q[1]) < 0.06:
				b.speed = 0.0
			w._rail()
		check(int(got[0] > 0) == q[2], "%s: marked %d times" % [q[0], got[0]])
	b.speed = 0.0
	b.queue_free()


## A hard stop with people standing is marked when the driver was late with it, and not when somebody else left no room.
func _whose_doing() -> void:
	var peds := Pedestrians.new()
	# Where the car is at first, meters ahead and to the side, how fast it goes ahead and across, when it brakes, how hard,
	# and when the driver of the bus does.
	for q: Array in [
		["a car cuts in close and slows", 9.0, 3.4, 8.0, -3.0, 0.6, 2.0, 1.0, false],
		["a car pulls out of a side street", 20.0, 9.0, 0.5, -5.0, 9.0, 0.0, 1.6, false],
		["the one ahead stands on its brakes", 27.0, 0.0, 12.0, 0.0, 0.5, 6.5, 1.5, false],
		["a stopped car, seen from far off", 40.0, 0.0, 0.0, 0.0, 9.0, 0.0, 2.0, true],
		["too close behind the one ahead", 9.0, 0.0, 12.0, 0.0, 1.0, 6.5, 1.9, true],
		["nobody there", 400.0, 0.0, 0.0, 0.0, 9.0, 0.0, 1.0, true],
		["a car in the next lane", 9.0, 3.4, 8.0, 0.0, 9.0, 0.0, 1.0, true]]:
		var b := _bus("forty")
		b.put(Vector3(0, 0, 900.0), Vector3.FORWARD)
		b.speed = 12.0
		var tr := Traffic.new()
		var a := Traffic.Car.new()
		a.dir = Vector3.FORWARD
		var nose := b.global_transform * Vector3(0, 0, b.rig.nose())
		a.pos = nose + Vector3(q[2], 0, -float(q[1]) - a.length * 0.5)
		a.v = q[3]
		tr.cars.append(a)
		var c := BusTrade.new()
		c.bus = b
		c.panel = BusHelp.new()
		c.riders = BusRiders.new()
		var r := Passenger.new()
		r.state = Passenger.FINDING
		c.riders.people.append(r)
		c.lookout = BusLookout.new()
		c.lookout.bus = b
		c.lookout.traffic = tr
		c.lookout.peds = peds
		c.active = {"kind": "late", "deeds": [], "info": {"began": true, "hits": 0}}
		b.jolted.connect(c._jolted)
		var across: float = q[4]
		for i in 240:
			var t := i * STEP
			if t > q[5]:
				a.v = maxf(0.0, a.v - float(q[6]) * STEP)
			# It ends up in the lane of the bus.
			if a.pos.x <= 0.0:
				across = 0.0
			a.pos += Vector3(across, 0, -a.v) * STEP
			a.dir = Vector3(across, 0, -maxf(a.v, 0.1)).normalized()
			var real := a.v
			a.v = Vector2(across, a.v).length()
			c.lookout.tick(STEP)
			a.v = real
			b.speed = maxf(0.0, b.speed - (6.0 * STEP if t > q[7] else 0.0))
			b.global_position.z -= b.speed * STEP
			b._feel(STEP, -6.0 if t > q[7] and b.speed > 0.0 else 0.0, 0.0)
		check((c.did("blame") > 0) == q[8], "%s: a hard stop is %s" % [q[0], "the driver's own doing" if q[8] else "not the driver's doing"])
		b.jolted.disconnect(c._jolted)
		c.riders.people.clear()
		c.riders.bus = null
		for n: Node in [r, c.riders, c.panel, c, tr, b.driver]:
			n.free()
		b.driver = null
		b.queue_free()
	peds.free()


## Ten minutes behind a line of cars are not the driver's, but standing on an open road is.
func _stuck() -> void:
	if net == null:
		return
	for jam: bool in [true, false]:
		var b := _bus("forty")
		var c := BusTrade.new()
		c.bus = b
		c.sheet = _sheet()
		c.sheet.arrive(0.0, 0.1)
		c.sheet.depart(0.0)
		c.watch = BusWatch.new()
		c.watch.bus = b
		c.lookout = BusLookout.new()
		c.lookout.bus = b
		c.lookout.traffic = Traffic.new()
		var a := Traffic.Car.new()
		a.pos = b.global_transform * Vector3(0, 0, b.rig.nose() - (6.0 if jam else 60.0))
		c.lookout.traffic.cars.append(a)
		c.active = {"kind": "late", "limit": 20, "deeds": [], "info": {"began": true, "hits": 0}}
		for i in 2400:
			c.wait_in_line(0.25)
		while not c.sheet.finished():
			c.sheet.arrive(float(c.sheet.current().t) + 590.0, 0.1)
			c.sheet.depart(float(c.sheet.current().t) + 600.0)
		var notes := []
		c.sheet.mark(notes)
		var late := notes.any(func(q: Array) -> bool: return int(q[0]) < 0 and "late at" in str(q[1]))
		check(late != jam and (int(c.active.limit) > 27) == jam, "%s: %s, %d minutes allowed" % ["in a jam" if jam else "standing on an open road", notes, c.active.limit])
		c.lookout.traffic.free()
		c.free()
		b.driver.free()
		b.driver = null
		b.queue_free()


## With the doors open where nobody can use them, the driver hears what is wrong.
func _where_it_stands() -> void:
	for q: Array in [[Vector2(0.2, 0.0), ""], [Vector2(0.4, -10.0), ""], [Vector2(3.4, 0.0), "too far from the curb"], [Vector2(0.3, 9.0), "past the sign"], [Vector2(0.3, -25.0), "farther on"], [Vector2(3.0, -80.0), ""]]:
		var say := BusTrade.where(q[0])
		check(say == "" if q[1] == "" else say.contains(q[1]), "standing at %s: \"%s\"" % [q[0], say])
	check(RunSheet.words(59.5) == "on time" and RunSheet.words(61.0) == "1 min late", "never \"0 min late\": %s" % RunSheet.words(59.5))


## Another vehicle that touches one a player has stopped does not push it along.
func _shoved() -> void:
	var makes := {"a bus": func() -> Truck: return CityBus.make("forty", 1), "a truck": func() -> Truck: return Truck.new(), "a tow truck": func() -> Truck: return TowTruck.make(), "a garbage truck": func() -> Truck: return TrashTruck.make("rearhog", 1), "a road truck": func() -> Truck: return RoadTruck.make(), "a snow plow": func() -> Truck: return PlowTruck.make()}
	var who := Player.new()
	var flat := World.new()
	flat.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(flat)
	var car := AnimatableBody3D.new()
	car.sync_to_physics = false
	car.collision_layer = 2
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(1.9, 1.5, 4.6)
	car.add_child(shape)
	add_child(car)
	for name_: String in makes:
		var b: Truck = makes[name_].call()
		add_child(b)
		b.set_process(false)
		b.set_physics_process(false)
		b.collision_mask |= 2
		b.driver = who
		if "world" in b:
			b.set("world", flat)
		b.global_position = Vector3(0, 0.0, 400.0)
		for i in 3:
			await get_tree().physics_frame
		var was := b.global_position
		var box: AABB = AABB()
		for c in b.find_children("*", "CollisionShape3D", false, false):
			box = box.merge(c.transform * (c.shape as Shape3D).get_debug_mesh().get_aabb())
		# With its nose half a meter into the back of it.
		car.global_position = was + Vector3(0.6, 0.95, box.end.z + 2.3 - 0.5)
		for i in 20:
			await get_tree().physics_frame
			b.drive(STEP, 0.0, 0.0, false)
		var went := Vector2(b.global_position.x - was.x, b.global_position.z - was.z).length()
		check(went < 0.01, "%s that stands is not pushed along by a car: %.2f m" % [name_, went])
		b.driver = null
		b.queue_free()
		await get_tree().physics_frame
	who.free()
	flat.queue_free()
	car.queue_free()


func _ride() -> void:
	var r := net.route("1")
	var b := _bus("forty")
	var s := RunSheet.of(net, r, 0, 0, 6)
	var p := BusRiders.new()
	p.bus = b
	p.net = net
	p.sheet = s
	p.plan_trip(11, 1.4, true)
	add_child(p)
	p.set_process(false)
	var got := {"on": 0, "off": 0, "asked": 0, "unhelped": 0, "stood": 0}
	p.boarded.connect(func(_x: Passenger) -> void: got.on += 1)
	p.alighted.connect(func(_x: Passenger) -> void: got.off += 1)
	p.asked.connect(func(_x: Passenger) -> void: got.asked += 1)
	p.unhelped.connect(func(_x: String) -> void: got.unhelped += 1)
	var wanted := 0
	for list: Array in p.plan:
		wanted += list.size()
	var ramp := 0
	for i in s.list.size():
		var stop: Dictionary = net.stops[s.list[i].stop]
		var h: Vector3 = stop.h
		var right := h.cross(Vector3.UP)
		# Drives up: the bell, then the kerb.
		b.speed = 8.0
		b.put(stop.p - h * 120.0 - right * 1.5, h)
		for k in 30:
			p.tick(STEP)
		var due := p.due_off(i).size()
		check(b.sys.bell == (due > 0 or i == s.list.size() - 1 and not p.aboard().is_empty()), "stop %d: the bell goes for %d" % [i, due])
		var d := b.rig.front_door()
		b.put(stop.p - right * (BusRig.W + 0.2) + h * (d.z - 0.5), h)
		b.speed = 0.0
		var at := b.beside(stop)
		check(absf(at.x - 0.2) < 0.12 and p.at_stop(i), "stop %d: the doors are %.2f m from the kerb" % [i, at.x])
		b.sys.press("front")
		b.sys.press("rear")
		var t := 0.0
		while t < 240.0:
			b.sys.tick(STEP)
			p.tick(STEP)
			t += STEP
			if p.asking:
				check(p.answer(int(p.asking.question.right)), "the right answer is right")
			if b.sys.front < 0.98:
				continue
			var need := (p.waiting(i) + p.due_off(i)).map(func(x: Passenger) -> String: return x.need if x.told else "")
			if "ramp" in need and not b.sys.ramp_want:
				b.sys.press("ramp")
				ramp += 1
			if "kneel" in need and not b.sys.kneel_want:
				b.sys.press("kneel")
			if t > 2.0 and p.settled(i):
				break
		got.stood = maxi(got.stood, p.standing())
		check(p.settled(i), "stop %d: everybody is on or off within %.0f s (%d wait, %d to get off)" % [i, t, p.waiting(i).size(), p.due_off(i).size()])
		s.arrive(t, at.x)
		for what: Array in [["ramp", b.sys.ramp_want], ["kneel", b.sys.kneel_want], ["front", true], ["rear", true]]:
			if what[1]:
				var no := "x"
				for k in 900:
					no = b.sys.press(what[0])
					if no == "":
						break
					b.sys.tick(STEP)
					p.tick(STEP)
				check(no == "", "stop %d: %s can be put away: %s" % [i, what[0], no])
			for k in 240:
				b.sys.tick(STEP)
				p.tick(STEP)
		check(b.sys.held() == "", "stop %d: ready to go: %s" % [i, b.sys.held()])
		var left := p.leave_stop(i)
		check(left == [0, 0], "stop %d: nobody is left behind: %s" % [i, left])
		s.depart(t)
	print("  a trip with people: ", got, ", planned ", wanted, ", ramp out ", ramp)
	check(got.on == wanted and got.off == wanted, "everybody who got on got off again")
	check(ramp > 0 and got.unhelped == 0 and got.asked == 1, "somebody used the ramp, and somebody asked")
	# Driving past people.
	s = RunSheet.of(net, r, 0, 0, 6)
	p.clear()
	p.sheet = s
	p._shown.clear()
	p.plan_trip(11, 1.4, true)
	var stop0: Dictionary = net.stops[s.list[0].stop]
	b.put(stop0.p - stop0.h * 100.0, stop0.h)
	p.tick(STEP)
	check(p.leave_stop(0)[0] == p.plan[0].size(), "those driven past are counted")
	p.queue_free()
	b.driver.free()
	b.driver = null
	b.queue_free()


## Drivers let a bus out that signals to leave its stop. When it asks for that, and when it does not.
func _wants_out() -> void:
	var q := _crew("forty")
	var b: CityBus = q[0]
	var p: BusRiders = q[2]
	p.plan = q[1].list.map(func(_x: Dictionary) -> Array: return [])
	var stop: Dictionary = net.stops[q[1].list[0].stop]
	var set_ := func(what: String) -> void:
		_stand_at(b, stop, 60.0 if what == "it waits farther back on the street" else 0.0)
		b.sys.turn = -1
		b.sys.front = 0.0
		b.sys.front_want = false
		b.sys.parked = false
		match what:
			"the signal is off": b.sys.turn = 0
			"the right signal is on": b.sys.turn = 1
			"a door is open": b.sys.front = 1.0
			"a door is about to open": b.sys.front_want = true
			"the parking brake is on": b.sys.parked = true
			"it is on its way": b.speed = 1.0
	for what: String in ["the signal is off", "the right signal is on", "a door is open", "a door is about to open", "the parking brake is on", "it is on its way", "it waits farther back on the street"]:
		set_.call("")
		p.tick(STEP)
		check(b.wants_out, "shut and with its left signal on, a bus at a stop wants out")
		set_.call(what)
		p.tick(STEP)
		check(not b.wants_out, "and not when " + what)
	set_.call("")
	p.tick(STEP)
	p.get_parent().remove_child(p)
	check(not b.wants_out, "nor when its trip is over")
	_done_with(q)


## Somebody in a wheelchair asks for the ramp to get on, and asks again to get off. The key for it is pointed out meanwhile.
func _asks_twice() -> void:
	var b := _bus("forty")
	var s := RunSheet.of(net, net.route("1"), 0, 0, 6)
	var p := BusRiders.new()
	p.bus = b
	p.net = net
	p.sheet = s
	p.plan = s.list.map(func(_x: Dictionary) -> Array: return [])
	add_child(p)
	p.set_process(false)
	var said := []
	p.spoke.connect(func(text: String) -> void: said.append(text))
	var r := p._come(4711, "ramp", 0, 0)
	r.dest = 1
	for i in 2:
		var stop: Dictionary = net.stops[s.list[i].stop]
		b.put(stop.p - stop.h.cross(Vector3.UP) * (BusRig.W + 0.2) + stop.h * (b.rig.front_door().z - 0.5), stop.h)
		b.speed = 0.0
		b.sys.press("front")
		var lit := ""
		for k in 3600:
			b.sys.tick(STEP)
			p.tick(STEP)
			if k == 300:
				lit = p.wanted()
				b.sys.press("ramp")
			if k > 700 and p.settled(i):
				break
		check(lit == "ramp" and said.size() == i + 1, "%s: the ramp is asked for: %s, \"%s\"" % [["getting on", "getting off"][i], said, lit])
		check(p.settled(i) and p.wanted() == "", "and then used")
		for what: String in ["ramp", "front"]:
			b.sys.press(what)
			for k in 300:
				b.sys.tick(STEP)
				p.tick(STEP)
		p.leave_stop(i)
		s.arrive(0.0, 0.1)
		s.depart(0.0)
	# The wipers go in the rain, sweep the whole way and lie down again after it.
	var most := 0.0
	for k in 240:
		b.rig.wipe(STEP, 0.6, true)
		most = maxf(most, b.rig._wipers[0].rotation.z)
	check(most > 1.4 and b.rig._wet.visible, "the wipers sweep the windshield")
	for k in 240:
		b.rig.wipe(STEP, 0.0, true)
	check(is_equal_approx(b.rig._wipers[0].rotation.z, BusRig.PARKED) and not b.rig._wet.visible, "and lie down when it stops")
	p.queue_free()
	b.driver.free()
	b.driver = null
	b.queue_free()


## Riders of a trip in a bus of their own, and what they say.
func _crew(size: String) -> Array:
	var b := _bus(size)
	var s := RunSheet.of(net, net.route("1"), 0, 0, 6)
	var p := BusRiders.new()
	p.bus = b
	p.net = net
	p.sheet = s
	p.plan = s.list.map(func(_x: Dictionary) -> Array: return [])
	add_child(p)
	p.set_process(false)
	var said := []
	p.spoke.connect(func(text: String) -> void: said.append(text))
	return [b, s, p, said]


func _stand_at(b: CityBus, stop: Dictionary, back := 0.0) -> void:
	b.put(stop.p - stop.h.cross(Vector3.UP) * (BusRig.W + 0.2) + stop.h * (b.rig.front_door().z - 0.5 - back), stop.h)
	b.speed = 0.0


func _done_with(q: Array) -> void:
	q[2].queue_free()
	q[0].driver.free()
	q[0].driver = null
	q[0].queue_free()


## Somebody puts a bicycle on the rack, rides, and takes it off again. The brakes hold while they are before the bus, also
## with the doors shut. It is on the rack after a save. A stroller goes where a wheelchair would.
func _brings() -> void:
	for what: String in ["bike", "stroller"]:
		var q := _crew("forty")
		var b: CityBus = q[0]
		var s: RunSheet = q[1]
		var p: BusRiders = q[2]
		var r := p._come(4242, "kneel" if what == "stroller" else "", 0, 0, what)
		r.dest = 1
		for i in 2:
			_stand_at(b, net.stops[s.list[i].stop])
			b.sys.press("front")
			b.sys.press("kneel")
			var ahead := false
			var held := true
			var fold := 0.0
			for k in 4800:
				b.sys.tick(STEP)
				p.tick(STEP)
				fold = maxf(fold, b.rig.rack_out)
				if r.state in [Passenger.LOADING, Passenger.UNLOADING]:
					var at := b.rig.to_local(r.global_position)
					ahead = ahead or at.z < b.rig.nose() - 0.5 and absf(at.x) < BusRig.W
					var door := [b.sys.front, b.sys.front_want]
					b.sys.front = 0.0
					b.sys.front_want = false
					held = held and b.sys.at_rack
					b.sys.front = door[0]
					b.sys.front_want = door[1]
				if k > 400 and p.settled(i):
					break
			var name_ := "%s, %s" % [what, ["getting on", "getting off"][i]]
			check(p.settled(i), name_ + ": done")
			if what == "bike":
				check(ahead and held and fold == 1.0, name_ + ": at the rack in front, and the brakes hold meanwhile")
			if i == 0:
				for k in 900:
					p.tick(STEP)
				check(r.state == Passenger.RIDING, name_ + ": rides along")
				if what == "bike":
					check(r.racked and r.load_.get_parent() == b.rig and r.load_.position.z < b.rig.nose(), "the bicycle is on the rack")
				else:
					check(is_same(r.seat, b.rig.bay), "the stroller is where a wheelchair would be")
				p.keep(p.kept())
				r = p.people[0]
				check(p.people.size() == 1 and r.brings == what and r.state == Passenger.RIDING and (r.racked if what == "bike" else is_same(r.seat, b.rig.bay)), name_ + ": the same after a save")
			else:
				check(not r.racked and p.aboard().is_empty(), name_ + ": they have it with them again")
				for k in 200:
					p.tick(STEP)
				check(what == "stroller" or b.rig.rack_out == 0.0, "and the rack is folded up")
			for w: String in ["kneel", "front"]:
				b.sys.press(w)
			for k in 300:
				b.sys.tick(STEP)
				p.tick(STEP)
			check(b.sys.held() == "", name_ + ": the bus can go: " + b.sys.held())
			p.leave_stop(i)
			s.arrive(0.0, 0.1)
			s.depart(0.0)
		_done_with(q)


## Who rings late can only blame the driver when there was room to stop.
func _rings_late() -> void:
	for v: float in [13.0, 6.0]:
		var q := _crew("forty")
		var b: CityBus = q[0]
		var s: RunSheet = q[1]
		var p: BusRiders = q[2]
		s.next = 2
		var r := p._come(77, "", 0, 0)
		r.dest = 2
		r.late = true
		r.seat = b.rig.free_seat(false, p._rng)
		r.seat.who = r
		p._into(r, b.rig)
		r.state = Passenger.RIDING
		var stop: Dictionary = net.stops[s.list[2].stop]
		_stand_at(b, stop, 120.0)
		b.speed = v
		p.tick(STEP)
		check(not b.sys.bell and p.rung(2).is_empty(), "nobody has rung 120 m before the stop")
		_stand_at(b, stop, 50.0)
		b.speed = v
		p.tick(STEP)
		check(b.sys.bell and p.rung(2).size() == 1, "they ring close to it")
		var out := p.leave_stop(2)
		check(out[1] == (0 if v > 10.0 else 1) and r.dest == 3, "at %.0f m/s, past the stop: %d counted against the driver" % [v, out[1]])
		check(not q[3].is_empty() == (v > 10.0), "and they say so: %s" % [q[3]])
		_done_with(q)


## A bus with no room left: whoever waits steps back, and the bus can go on without a mark for it.
func _no_room() -> void:
	var q := _crew("thirty")
	var b: CityBus = q[0]
	var p: BusRiders = q[2]
	for x: Dictionary in b.rig.seats + b.rig.stands:
		x.who = b
	var told := [0]
	p.full.connect(func() -> void: told[0] += 1)
	p._come(5, "", 0, 0)
	p._come(6, "", 0, 1)
	_stand_at(b, net.stops[q[1].list[0].stop])
	b.sys.press("front")
	var secs := 0.0
	while secs < 20.0 and not (secs > 3.0 and p.settled(0)):
		secs += STEP
		b.sys.tick(STEP)
		p.tick(STEP)
	check(p.settled(0) and told[0] == 2, "a full bus is not kept waiting (%.0f s, %d turned away)" % [secs, told[0]])
	p.people[0].excused = true
	p.keep(JSON.to_native(JSON.from_native(p.kept())))
	check(p.people.size() == 2 and p.people[0].excused and not p.people[1].excused, "a save knows who rang too late")
	check(p.waiting(0).is_empty(), "and whom there was no room for")
	check(p.leave_stop(0) == [0, 0], "and whoever does not fit is not left behind by the driver")
	_done_with(q)


## Trips with everything in them, and a class on its way home.
func _mixed() -> void:
	var q := _crew("forty")
	var p: BusRiders = q[2]
	var bad := 0
	for i in 200:
		p.plan_trip(i, 1.0, true, [], true)
		var got := {}
		var chairs := 0
		for list: Array in p.plan:
			for x: Dictionary in list:
				if x.has("brings"):
					got[x.brings] = int(got.get(x.brings, 0)) + 1
				chairs += int(x.need == "ramp" or x.get("brings", "") == "stroller")
				if x.get("late", false):
					got.late = 1
					bad += int(q[1].list[x.dest].timepoint)
		bad += int(got.get("bike", 0) != 1 or chairs != 1 or not got.has("late"))
	check(bad == 0, "one bicycle, one on wheels and one late ring to a trip (%d are not)" % bad)
	p.plan_trip(3, 1.0, false, [2, 4])
	var class_: Array = p.plan[2].filter(func(x: Dictionary) -> bool: return x.get("brings", "") == "school")
	check(class_.size() == BusRiders.RUSH and class_.all(func(x: Dictionary) -> bool: return x.dest == 4), "a class gets on together and off together")
	p.plan = q[1].list.map(func(_x: Dictionary) -> Array: return [])
	p.plan[0] = class_
	_stand_at(q[0], net.stops[q[1].list[0].stop])
	p.tick(STEP)
	var near := INF
	for a in p.people:
		check(a.human.look.tall < 0.97 and a.pays() == "pass", "they are young and have passes")
		for c in p.people:
			if a != c:
				near = minf(near, a.position.distance_to(c.position))
	check(near > 0.35, "and stand beside each other, not in each other: %.2f m" % near)
	# The bus does not stand there for minutes.
	q[0].sys.front_want = true
	var secs := 0.0
	near = INF
	while secs < 90.0 and not (secs > 3.0 and p.settled(0)):
		secs += STEP
		q[0].sys.tick(STEP)
		p.tick(STEP)
		var in_ := p.people.filter(func(a: Passenger) -> bool: return a.state in [Passenger.BOARDING, Passenger.PAYING])
		for a: Passenger in in_:
			for c: Passenger in in_:
				if a != c:
					near = minf(near, a.position.distance_to(c.position))
	check(p.settled(0) and secs < 45.0 and near > 0.35, "a class is aboard in %.0f s, and nobody walks into anybody: %.2f m" % [secs, near])
	_done_with(q)
	# A signal stays on while the bus waits for a gap, whatever the wheel does, and goes out after a turn.
	for v: float in [0.0, 5.0]:
		var b := _bus("forty")
		b.speed = v
		b.sys.turn = -1
		for turn: float in [1.0, 0.0]:
			for i in 180:
				b.speed = v
				b.drive(STEP, 0.0, turn, false)
		check(b.sys.turn == (-1 if v == 0.0 else 0), "the left signal at %.0f m/s after the wheel came back: %d" % [v, b.sys.turn])
		b.driver.free()
		b.driver = null
		b.queue_free()
	# The key for what somebody asks for.
	var h := BusHelp.new()
	add_child(h)
	h.set_process(false)
	h._build()
	var sys := BusSystems.new()
	h._show(sys, "ramp")
	var i := range(CityBus.KEYS.size()).filter(func(k: int) -> bool: return CityBus.KEYS[k][1] == "ramp")[0] as int
	check(h._caps[i].modulate == UI.DARK.AMBER, "the key for what a rider asks for is amber")
	h._show(sys, "")
	check(h._caps[i].modulate == Color.WHITE, "and plain when it is done")
	h.queue_free()


## Somebody runs for the bus: aboard when it waits, and nobody's fault when it does not.
func _runs() -> void:
	for waits: bool in [true, false]:
		var b := _bus("forty")
		var s := RunSheet.of(net, net.route("1"), 0, 0, 6)
		var p := BusRiders.new()
		p.bus = b
		p.net = net
		p.sheet = s
		p.plan = s.list.map(func(_x: Dictionary) -> Array: return [])
		p._runner = 1
		add_child(p)
		p.set_process(false)
		var got := {"caught": 0, "said": ""}
		p.caught.connect(func(_x: Passenger) -> void: got.caught += 1)
		p.spoke.connect(func(text: String) -> void: got.said += text)
		s.arrive(0.0, 0.2)
		s.depart(10.0)
		var stop: Dictionary = net.stops[s.list[1].stop]
		var d := b.rig.front_door()
		b.put(stop.p - stop.h.cross(Vector3.UP) * (BusRig.W + 0.2) + stop.h * (d.z - 0.5), stop.h)
		b.speed = 0.0
		b.sys.press("front")
		var t := 0.0
		while t < 40.0 and not (waits and t > 6.0 and p.settled(1)) and not (not waits and t > 6.0):
			b.sys.tick(STEP)
			p.tick(STEP)
			t += STEP
			if t > 4.0 and t < 4.3:
				p.settled(1)
		check(got.said.contains("Hold the bus"), "somebody comes running, and calls out")
		if waits:
			check(got.caught == 1 and t < 25.0, "and is aboard after %.0f s" % t)
		else:
			check(not p.settled(1) and p.leave_stop(1) == [0, 0], "a bus that does not wait has left nobody who stood there")
		p.queue_free()
		b.driver.free()
		b.driver = null
		b.queue_free()


## How late the bus is goes by the way it drives, not by how the crow flies.
func _how_far() -> void:
	var worst := 0.0
	var corners := 0
	for r: Dictionary in net.routes:
		var q: Dictionary = r.dirs[0]
		var c := BusTrade.new()
		c.net = net
		c.bus = _bus("forty")
		c.sheet = RunSheet.of(net, r, 0)
		c.watch = BusWatch.new()
		c.watch.bus = c.bus
		for i in range(1, c.sheet.list.size()):
			var from: Dictionary = net.stops[int(c.sheet.list[i - 1].stop)]
			c.path = c.trip_legs(q, i - 1, i)
			if c.path.size() < 2:
				continue
			c.sheet.next = i
			c.bus.put(from.p, from.h)
			c.watch.lane = Traffic.Lane.new()
			c.watch.left = net.edge_length(from.e) - float(from.s) if from.dir == 0 else float(from.s)
			var off := absf(c.progress() - float(c.sheet.list[i - 1].d))
			corners += 1
			worst = maxf(worst, off)
		c.bus.driver.free()
		c.bus.driver = null
		c.bus.queue_free()
		c.free()
	print("  from stop to stop over %d stretches the way is known within %.0f m" % [corners, worst])
	check(corners > 20 and worst < 40.0, "the bus knows how far it has come, also round corners: %.0f m out at worst" % worst)


## What stands at a stop, in either city: no larger than the map keeps free for it, light from far off, with the free end free; and the
## times on the post are those of the lines that stop there.
func _stops_look() -> void:
	for m in Maps.all():
		for kind in StopShape.KINDS:
			var near := StopShape.of(kind, false, m)
			var box := near.get_aabb()
			var most: Vector3 = {"shelter": Vector3(4.65, 3.35, 2.4), "bench": Vector3(1.95, 1.0, 0.6), "bin": Vector3(0.66, 1.2, 0.66)}[kind]
			check(box.size.x < most.x and box.size.y < most.y and box.size.z < most.z, "the %s of %s keeps to its place: %s" % [kind, m.id, box.size])
			check(near.surface_get_array_index_len(0) / 3 < (24000 if kind == "shelter" else 2400), "and to what it may cost")
		var far := StopShape.of("shelter", true, m)
		check(far.get_surface_count() == 1 and far.surface_get_array_len(0) / 3 < 200, "one of %s far off is next to nothing" % m.id)
		for w: Array in StopShape.walls(StopShape.south(m)):
			var b := AABB(w[0] - w[1] / 2.0, w[1])
			check(not b.intersects(AABB(Vector3(0.45, 0.1, -0.5), Vector3(0.85, 1.5, 0.9))), "nothing solid where a wheelchair waits")
		var lines := StopShape.lines(m)
		var wrong: Array = lines.stops.filter(func(s: Dictionary) -> bool:
			var calls := StopArt._calls({"t": s.name, "r": s.routes, "p": s.sign}, lines)
			return calls.is_empty() or calls.any(func(q: Dictionary) -> bool: return not q.number in s.routes or q.past < 0 or q.past > 14))
		check(wrong.is_empty(), "every stop of %s has the times of its own lines: %d do not" % [m.id, wrong.size()])


## Rain at the stops, how people pay, what is called out, and the signs of a detour.
func _signs() -> void:
	var ways := {}
	for i in 200:
		var r := Passenger.new()
		r.who = i
		ways[r.pays()] = int(ways.get(r.pays(), 0)) + 1
		check(r.fare() > 0.5 and r.fare() < 4.0, "paying takes a moment")
		r.free()
	check(ways.size() == 4 and ways.card > ways["pass"], "people pay in different ways: %s" % ways)
	var b := _bus("forty")
	var s := RunSheet.of(net, net.route("1"), 0, 0, 6)
	var p := BusRiders.new()
	p.bus = b
	p.net = net
	p.sheet = s
	p.raining = true
	add_child(p)
	p.set_process(false)
	var stop: Dictionary = net.stops[s.list[0].stop]
	var had: Variant = stop.get("shade")
	stop.shade = stop.wait + Vector3(3, 0, 3)
	b.put(stop.p - stop.h * 90.0, stop.h)
	for k in 5:
		p._come(3, "", 0, k)
	p.tick(STEP)
	check(p.people.slice(0, 3).all(func(r: Passenger) -> bool: return r.dry and not r.human.umbrella and r.home.distance_to(stop.shade) < 1.3), "the first three stand under the roof, without umbrellas")
	check(p.people.slice(3).all(func(r: Passenger) -> bool: return r.human.umbrella), "the others put theirs up")
	# With a wheelchair among them, that one has the free end by the front door, and nobody stands on anybody.
	for q: Passenger in p.people:
		q.free()
	p.people.clear()
	for k in 3:
		p._come(3 + k, "ramp" if k == 1 else "", 0, k)
	var ends := p.people.map(func(r: Passenger) -> float: return (r.home - stop.shade).dot(stop.h))
	check(ends[1] > 1.0 and ends.min() > -1.6 and absf(ends[0] - ends[2]) > 0.6 and ends[1] - maxf(ends[0], ends[2]) > 0.8, "a wheelchair waits at the free end of the shelter: %s" % [ends])
	for k in range(3, 5):
		p._come(3, "", 0, k)
	var was := GameState.night
	GameState.night = 1.0
	p.tick(STEP)
	check(p._roof != null and p._roof.visible and p._roof.position.distance_to(stop.shade) < 3.0, "the shelter ahead is lit at night")
	GameState.night = 0.0
	p.tick(STEP)
	check(not p._roof.visible, "and not by day")
	GameState.night = was
	b.rig.night(true, true, 0.0)
	var low: float = b.rig._inside[0].light_energy
	b.rig.night(true, true, 1.0)
	check(low < 0.5 and b.rig._inside[0].light_energy > 1.0, "the lamp by the driver is low on the road, and up with the door open")
	p.raining = false
	p.tick(STEP)
	check(not p.people.any(func(r: Passenger) -> bool: return r.human.umbrella), "and shut them when it stops")
	# Somebody who got off walks on, and does not vanish in front of the driver.
	b.put(stop.p, stop.h)
	var off := p.people[0]
	off.state = Passenger.LEAVING
	off.path = [off.position + Vector3(1.0, 0, 0)]
	for k in 600:
		p.tick(STEP)
	check(off in p.people, "somebody who got off is still there while the bus is")
	b.put(stop.p + stop.h * 120.0, stop.h)
	for k in 5:
		p.tick(STEP)
	check(off not in p.people, "and gone once it has left")
	stop.erase("shade")
	if had != null:
		stop.shade = had
	p.queue_free()
	b.driver.free()
	b.driver = null
	b.queue_free()
	# What is called out is said in full, after the chime.
	var v := BusVoice.new()
	check(v.parts("Elm St at Bridge St").is_empty() and v.call_out("Elm St at Bridge St") == "Next stop: Elm St at Bridge St.", "without speech the words are still there")
	v.bank = PhraseBank.new()
	if v.bank.open():
		var dumb := net.stops.filter(func(x: Dictionary) -> bool: return v.parts(x.name).is_empty()).map(func(x: Dictionary) -> String: return x.name)
		check(dumb.is_empty(), "every stop can be said: %s" % [dumb])
		var said := v.parts("Elm St at Bridge St", true)
		check(said.size() == 3 and said[0] == "Next stop," and said[1] == "Elm Street at Bridge Street." and said[2].begins_with("This is the last stop"), "and the last one with its goodbye: %s" % [said])
		v.call_out("Elm St at Bridge St")
		var chime := v.stream
		v._process(0.1)
		check(v.stream == chime, "the chime comes first")
		v._process(10.0)
		check(v._after.is_empty(), "and a bus without speech does not wait for it")
	v.free()
	# Each turn of a detour has its sign.
	for r: Dictionary in net.routes:
		var legs: Array = r.dirs[0].legs
		var list := BusTrade.detour_signs(net, legs)
		var turns := 0
		for i in legs.size() - 1:
			turns += 1 if net.turn(legs[i], legs[i + 1]) in ["L", "R"] else 0
		check(list.size() == turns + 1 and list[-1][1] == "", "route %s: a sign for each of %d turns, and one at the end" % [r.number, turns])


## Drives every route each way, alone on the road, and pulls in at every stop.
func _drive() -> void:
	for r: Dictionary in net.routes:
		var b := _bus(r.bus)
		for d in 2:
			var q: Dictionary = r.dirs[d]
			var name_ := "route %s to %s" % [r.number, q.to]
			var pilot := BusPilot.new(b, net.line(q.legs))
			var jolts := []
			var feel := func(what: String, how: float) -> void: jolts.append("%s %.1f at %.0f m" % [what, how, pilot.at])
			b.jolted.connect(feel)
			b.speed = 0.0
			b.steer = 0.0
			b.felt = 0.0
			b.swing = 0.0
			b.put(pilot.place(8.0)[0], pilot.place(8.0)[1])
			var worst := 0.0
			var wide := 0.0
			var t := 0.0
			var early := 0.0
			var first := 0.0
			for x: Dictionary in q.stops:
				var s: Dictionary = net.stops[x.stop]
				var near := pilot.find(s.p)
				var here := pilot.place(near)
				var over: float = (s.p - here[0]).dot(here[1].cross(Vector3.UP)) - BusRig.W - 0.18
				pilot.stop_at = near + 0.4 + absf(b.rig.nose() - b.rig.front_door().z)
				pilot.pull = [near - 30.0, near - 13.0, over, near + 1.0]
				var most := t + 400.0
				while t < most:
					var c := pilot.steer()
					b.drive(STEP, c[0], c[1], false)
					b.sys.air = 120.0
					t += STEP
					if pilot.at < near - 30.0:
						worst = maxf(worst, pilot.off)
					if b.speed == 0.0 and pilot.stop_at - pilot.at < 6.0:
						break
				var at := b.beside(s)
				wide = maxf(wide, at.x)
				check(t < most, "%s: gets to %s" % [name_, s.name])
				check(at.x > -0.05 and at.x < RunSheet.CLOSE and absf(at.y) < 4.0, "%s: pulls in at %s: %.2f m off, %.1f m past the sign" % [name_, s.name, at.x, at.y])
				if x == q.stops[0]:
					first = t
				early = t - first
				t += 14.0
			b.jolted.disconnect(feel)
			# Its line steps across from lane to lane where the way does, by a lane and a bit.
			check(worst < 5.0, "%s: keeps to its way within %.1f m" % [name_, worst])
			check(jolts.size() == 0, "%s: a smooth ride: %s" % [name_, jolts])
			check(early < float(q.stops[-1].t) + 60.0, "%s: the timetable can be kept, %.0f s of %.0f with clear roads" % [name_, early, q.stops[-1].t])
			print("  drove %s: %.0f s of %.0f allowed, off its line by %.1f m, kerb %.2f m at worst" % [name_, early, q.stops[-1].t, worst, wide])
		b.driver.free()
		b.driver = null
		b.queue_free()
