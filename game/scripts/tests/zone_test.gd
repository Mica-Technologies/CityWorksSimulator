extends Node3D
## Tests of the work zone crew's measuring and flagging, without a window or a city:
##   godot --headless --path game res://scenes/zone_test.tscn -- --test
## Every closure on every street it is used on is laid out by the manual's numbers and passes; each thing that can be
## wrong with one is found; and on a street of two lanes the paddles let cars by one way at a time.

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	_numbers()
	_plans()
	_faults()
	_walks()
	_posts()
	_street()
	_shared()
	_blocks()
	_shifted()
	_told()
	_tables()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _near(a: float, b: float, by := 1.0) -> bool:
	return absf(a - b) <= by


func _numbers() -> void:
	var ft := ZonePlan.FT
	for q: Array in [[25, false, 100], [30, false, 100], [35, false, 350], [40, false, 350], [45, false, 350], [30, true, 500], [45, true, 500]]:
		check(_near(ZonePlan.apart(q[0], q[1]) / ft, q[2]), "signs at %d mph" % q[0])
	for q: Array in [[25, 125], [30, 180], [35, 245], [40, 320], [45, 540], [55, 660]]:
		check(_near(ZonePlan.taper(12.0 * ft, q[0]) / ft, q[1]), "a taper for twelve feet at %d mph: %.0f" % [q[0], ZonePlan.taper(12.0 * ft, q[0]) / ft])
	for q: Array in [[25, 155], [30, 200], [35, 250], [40, 305], [45, 360]]:
		check(_near(ZonePlan.sight(q[0]) / ft, q[1]), "stopping at %d mph" % q[0])


## Every kind of street each closure is used on: [closure, class, speed, rural].
func _all() -> Array:
	var out := []
	for app: String in ZoneCrew.STREETS:
		if app in ["mobile", "walk"]:
			continue
		for cls: String in ZoneCrew.STREETS[app]:
			var mph: int = {"collector": 30, "industrial": 30, "minor": 35, "major": 40, "local": 25}[cls]
			out.append([app, cls, 45 if app == "shoulder" else mph, app == "shoulder"])
	out.append(["lane", "major", 35, false])
	return out


func _things(g: Dictionary, ends := []) -> Array:
	return ZonePlan.lay(g, ends).map(func(q: Dictionary) -> Dictionary: return q.merged({"off": 0.0, "down": false}))


func _plans() -> void:
	for q: Array in _all():
		var g := ZonePlan.shape(q[0], q[1], q[2], q[3], ZoneCrew.LONG[q[0]])
		var name_ := "%s on %s at %d" % [q[0], q[1], q[2]]
		var all := _things(g)
		var r := ZonePlan.judge(g, all)
		check(r.ok, "%s, as the manual has it: %s" % [name_, r.notes])
		check(r.rows.all(func(x: Array) -> bool: return x[3]), "%s: every row is right %s" % [name_, r.rows])
		var n := {}
		for t: Dictionary in all:
			n[t.kind] = int(n.get(t.kind, 0)) + 1
		for k: String in n:
			check(int(n[k]) <= int(ZoneTruck.CARRIES.get(k, 0)), "%s: the truck carries %d %s" % [name_, n[k], k])
		# Two lanes of ten feet are left where both ways go by.
		if q[0] == "shift":
			check(float(g.line) - float(g.mid) > 3.2 and float(g.mid) + float(g.far) > 3.2, "%s: room for two lanes, %.1f and %.1f m" % [name_, float(g.line) - float(g.mid), float(g.mid) + float(g.far)])
		check(ZonePlan.before(g) + ZonePlan.after(g) < 420.0, "%s fits a street: %.0f m" % [name_, ZonePlan.before(g) + ZonePlan.after(g)])


func _finds(g: Dictionary, things: Array, part: String, what: String, ends := []) -> void:
	var r := ZonePlan.judge(g, things, ends)
	check(r.notes.any(func(q: Array) -> bool: return part in q[1]), "%s: found among %s" % [what, r.notes])


func _faults() -> void:
	for q: Array in _all():
		var g := ZonePlan.shape(q[0], q[1], q[2], q[3], ZoneCrew.LONG[q[0]])
		var name_ := "%s on %s" % [q[0], q[1]]
		var dev := ZonePlan.device(g.mph)
		var row := func(all: Array) -> Array: return all.filter(func(t: Dictionary) -> bool: return t.kind == dev)
		var a := _things(g)
		a.pop_front()
		_finds(g, a, "Missing sign", name_ + ", a sign gone")
		a = _things(g)
		a[0].off = PI
		_finds(g, a, "facing the wrong way", name_ + ", a sign turned")
		a = _things(g)
		a[0].u += ZonePlan.apart(g.mph, g.rural) * 0.5
		_finds(g, a, "too close together", name_ + ", a sign moved in")
		a = _things(g)
		a[0].x = 1.0
		_finds(g, a, "in the road", name_ + ", a sign in the lane")
		if ZonePlan.SIGNS[q[0]].size() > 1:
			a = _things(g)
			var u: float = a[0].u
			a[0].u = a[1].u
			a[1].u = u
			_finds(g, a, "wrong order", name_ + ", two signs swapped")
		a = _things(g)
		row.call(a)[1].down = true
		_finds(g, a, "lying on its side", name_ + ", a cone down")
		a = _things(g)
		for t: Dictionary in row.call(a):
			if float(t.u) < ZonePlan.start(g) + float(g.slant):
				t.u = ZonePlan.start(g) + float(g.slant) - (ZonePlan.start(g) + float(g.slant) - float(t.u)) * 0.5
		_finds(g, a, "Taper too short", name_ + ", half a taper")
		a = _things(g)
		a = a.filter(func(t: Dictionary) -> bool: return t.kind != dev or t.u < ZonePlan.start(g) + float(g.slant) + 0.1 or t.u > float(g.long) + 2.0)
		_finds(g, a, "beside the work", name_ + ", nothing beside the work")
		if float(g.buffer) > 0.0:
			a = _things(g)
			for t: Dictionary in row.call(a):
				if float(t.u) < 0.0:
					t.u += float(g.buffer) * 0.5
			_finds(g, a, "Buffer too short", name_ + ", half a buffer")
		_finds(g, a.filter(func(t: Dictionary) -> bool: return t.kind != dev), "No row", name_ + ", no cones")
	var s := ZonePlan.shape("shift", "minor", 35, false, 22.0)
	_finds(s, _things(s).filter(func(t: Dictionary) -> bool: return t.x > 0.0 or t.kind != "cone"), "two directions apart", "no row in the middle")


func _walks() -> void:
	for cls: String in ZoneCrew.STREETS.walk:
		var g := ZonePlan.shape("walk", cls, 25, false, 16.0)
		var ends := [-60.0, 70.0]
		var r := ZonePlan.judge(g, _things(g, ends), ends)
		check(r.ok, "a sidewalk on %s: %s" % [cls, r.notes])
		# From edge to edge: with one barricade fewer than it takes, people go round it.
		var n := ZonePlan.gates(g)
		check(ZonePlan.way_past(g, _things(g, ends).filter(func(t: Dictionary) -> bool: return t.kind == "walk" and float(t.u) < 8.0).map(func(t: Dictionary) -> float: return t.x)) < 0.01, "%d close a walk %.1f m wide" % [n, g.wide])
		if n > 1:
			var less := _things(g, ends)
			less.erase(less.filter(func(t: Dictionary) -> bool: return t.kind == "walk")[-1])
			_finds(g, less, "walk around", "one barricade on a wide walk", ends)
			var lone := _things(g, ends).filter(func(t: Dictionary) -> bool: return t.kind != "walk")
			for u: float in [0.0, 16.0]:
				lone.append({"kind": "walk", "u": u, "x": g.walk, "way": 1 if u == 0.0 else -1, "off": 0.0})
			_finds(g, lone, "walk around", "one in the middle of a wide walk", ends)
		# The feet of the sign have to stay off the road, the walk and the ramp, not only its middle.
		for q: Array in [["over the road", 0.0, ZonePlan.kerb_of(cls, false)], ["way of the crosswalk", -2.5, 0.0], ["way of walkers", 0.0, float(g.walk)]]:
			var b := _things(g, ends)
			for t: Dictionary in b:
				if t.kind == "cross":
					t.u += float(q[1]) * int(t.way)
					t.x = q[2] if q[2] > 0.0 else t.x
			_finds(g, b, q[0], "a sign %s" % q[0], ends)
		var a := _things(g, ends)
		a[0].u += 30.0
		_finds(g, a, "too far from the corner", "a notice up the block", ends)
		_finds(g, _things(g, ends).filter(func(t: Dictionary) -> bool: return t.kind != "walk"), "sidewalk is open", "no barricade", ends)
		_finds(g, _things(g, ends).filter(func(t: Dictionary) -> bool: return t.kind != "cross"), "No sign at the corner", "no notice", ends)


func _posts() -> void:
	var g := ZonePlan.shape("flag", "collector", 30, false, 24.0)
	for end in 2:
		var p := ZonePlan.station(g, end)
		var way := 1.0 if end == 0 else -1.0
		check(ZonePlan.post(g, end, p.x, p.y) == "", "the station of end %d is a good place" % end)
		check(ZonePlan.post(g, end, p.x, 1.6 * way) == "lane", "the lane is not")
		check(ZonePlan.post(g, end, p.x, -3.0 * way) == "across", "nor the other side")
		check(ZonePlan.post(g, end, p.x - 60.0 * way, p.y) == "away", "nor up the street")
	check(ZonePlan.post(g, 0, ZonePlan.start(g) + 4.0, 2.5) == "", "behind the first cones is")


# ---------------------------------------------------------------- a street

const LONG := 420.0

## One straight street of two lanes, with nobody on it. Lane 0 runs along +X on the side of +Z.
func _city() -> Traffic:
	var net := {"nodes": [{"p": [0, 0, 0], "legs": [], "ctl": "", "sig": -1}, {"p": [LONG, 0, 0], "legs": [], "ctl": "", "sig": -1}],
		"edges": [{"a": 0, "b": 1, "cls": "collector", "name": "Test Street", "mph": 30, "vol": 0.0, "len": LONG, "n": 1, "d": "suburb", "pts": [0.0, 0.0, LONG, 0.0]}],
		"lanes": [{"e": 0, "dir": 0, "k": 0, "mv": "T", "to": 1, "split": 0, "turn": false, "p": [0.0, 0.0, 1.65, LONG, 0.0, 1.65], "next": []},
			{"e": 0, "dir": 1, "k": 0, "mv": "T", "to": 0, "split": 0, "turn": false, "p": [LONG, 0.0, -1.65, 0.0, 0.0, -1.65], "next": []}]}
	var t := Traffic.new()
	add_child(t)
	t.set_process(false)
	t.riders.set_process(false)
	t.net = net
	t.signals = Signals.new()
	t.riders.traffic = t
	t._into = {1: [0], 0: [1]}
	t._edge_lanes()
	t.focus = Vector3(LONG / 2.0, 0, 0)
	return t


class Ground:
	extends Node3D
	var net := {}
	func ground(p: Vector3, _low := 0.0, _high := 0.0) -> float:
		return 0.0 if p.x < 1e9 else 1.0


func _site(t: Traffic, app: String, cls := "collector", s0 := 180.0) -> ZoneSite:
	var w := Ground.new()
	w.net = t.net
	add_child(w)
	var g := ZonePlan.shape(app, cls, int(t.net.edges[0].mph), false, ZoneCrew.LONG.get(app, 24.0))
	var z := ZoneSite.lay(self, w, t, 0, 1.0, s0, g)
	z.fill()
	return z


func _run(t: Traffic, z: ZoneSite, secs: float, each: Callable) -> void:
	for k in int(secs / Traffic.STEP):
		t.obstacles = z.obstacles()
		each.call(k * Traffic.STEP)
		t._step()


## Whether two cars that go opposite ways are in one place.
func _met(t: Traffic) -> bool:
	for a in t.lane(0).cars:
		for b in t.lane(1).cars:
			if absf(a.pos.x - b.pos.x) < (a.length + b.length) / 2.0 and absf(a.pos.z - b.pos.z) < 1.5:
				return true
	return false


func _street() -> void:
	var t := _city()
	var z := _site(t, "flag")
	check(z.flags != null and t.rules.size() == 2, "the lanes have their rules")
	check(z.judged().ok, "it stands as it should: %s" % [z.judged().notes])
	var cone: Node3D = z.marks.filter(func(m: Dictionary) -> bool: return m.kind == "cone")[2].node
	z.knock(cone)
	z._pointed(cone)
	check(z.things().all(func(q: Dictionary) -> bool: return not q.down and q.off < 0.1), "a cone stood up again faces nobody, and need not")
	var f := z.flags
	check(f.rules[0].hold < f.rules[0].a and f.rules[0].b < f.rules[0].out and f.rules[1].hold > 0.0, "in this order: %.0f %.0f %.0f %.0f" % [f.rules[0].hold, f.rules[0].a, f.rules[0].b, f.rules[0].out])
	for r in f.rules:
		r.rate = 7.0
	var seen := {"met": 0, "cone": 0, "slow": 0, "ran": 0}
	_run(t, z, 420.0, func(_s: float) -> void:
		f.think(Traffic.STEP)
		seen.met += 1 if _met(t) else 0
		seen.slow += 1 if not f.rules[0].stop and not f.rules[1].stop else 0
		for c in t.cars:
			for o: Array in t.obstacles:
				var to: Vector3 = o[0] - c.pos
				if absf(to.x) < c.length / 2.0 and absf(to.z) < 1.1:
					seen.cone += 1)
	check(seen.met == 0, "nobody meets anybody in the one lane: %d" % seen.met)
	check(seen.cone == 0, "nobody drives over a cone: %d" % seen.cone)
	check(seen.slow == 0, "never SLOW both ways")
	for i in 2:
		check(f.rules[i].through > 15, "end %d: %d cars through" % [i, f.rules[i].through])
		check(f.rules[i].worst < 110.0, "end %d: nobody waited more than %.0f s" % [i, f.rules[i].worst])
	# The player at one end, who asks and gives as the coach says.
	var said := [0]
	f.said.connect(func(_t: String) -> void: said[0] += 1)
	for r in f.rules:
		r.worst = 0.0
		r.through = 0
	f.show_(0, true)
	seen.met = 0
	var sent := [0]
	_run(t, z, 300.0, func(s: float) -> void:
		f.think(Traffic.STEP, 0)
		seen.met += 1 if _met(t) else 0
		var me := f.rules[0]
		var far := f.rules[1]
		if me.stop and f.empty(0) and not f.granted:
			if me.queue + me.near > 0:
				f.show_(0, false, true)
				sent[0] += 1
			else:
				f.radio(0)
		elif me.stop and not far.stop and me.wait > 35.0 and not f.asked:
			f.radio(0)
		elif not me.stop and far.queue > 0 and (me.queue + me.near == 0 or me.t > 35.0):
			f.show_(0, true)
			f.radio(0))
	check(seen.met == 0 and sent[0] > 2 and said[0] > 3, "with a radio between them: %d met, %d turns, %d said" % [seen.met, sent[0], said[0]])
	check(f.rules[0].through > 10 and f.rules[1].through > 10, "both ways move: %d and %d" % [f.rules[0].through, f.rules[1].through])
	# Somebody who sends theirs too early: drivers see who is coming and wait.
	f.show_(1, false)
	f.show_(0, false)
	check(not f.empty(0), "it is known for what it is")
	# An ambulance gets by, and is an ordinary car after.
	f.show_(1, true)
	f.show_(0, false)
	f.sirens = 1
	f.rules[0].rate = 0.0
	f.rules[1].rate = 0.0
	var amb := [false]
	_run(t, z, 90.0, func(_s: float) -> void: amb[0] = amb[0] or t.cars.any(func(c: Traffic.Car) -> bool: return c.beacon))
	check(amb[0] and t.beacons.is_empty(), "an ambulance came and went")
	z.clear()
	check(t.rules.is_empty() and t.flags.is_empty(), "nothing is left in the traffic")
	t.queue_free()


## One lane both ways, minutes on end: by paddles, by turns on a quiet street, and with both ends showing SLOW by mistake.
## No two cars are ever in one place, nobody drives in against the others, and both ways get through.
func _shared() -> void:
	# The watcher itself: two cars nose to nose, side by side, and through each other.
	var a := Traffic.Car.new()
	var b := Traffic.Car.new()
	a.dir = Vector3.RIGHT
	b.dir = Vector3.LEFT
	b.pos = Vector3(5.0, 0, 0)
	check(not LaneWatch.touch(a, b), "nose to nose is not touching")
	b.pos = Vector3(1.0, 0, 3.3)
	check(not LaneWatch.touch(a, b), "nor is side by side")
	b.pos = Vector3(3.0, 0, 0.8)
	check(LaneWatch.touch(a, b), "but through each other is")
	# One who drives in while somebody comes the other way, and one who was in there when the zone went up again.
	for again: bool in [false, true]:
		var street := _city()
		var zone := _site(street, "flag")
		var watch := LaneWatch.on(street)
		var r := zone.flags.rules[0]
		var c := Traffic.Car.new()
		var facing := Traffic.Car.new()
		c.uid = 7
		facing.uid = 8
		c.length = 4.7
		facing.length = 4.7
		facing.pos = Vector3(500.0, 0, 0)
		street.lane(r.lane).cars.assign([c])
		street.lane(r.other.lane).cars.assign([facing])
		c.s = r.hold - 5.0
		facing.s = r.other.hold + 5.0
		watch.look()
		if again:
			var flags := street.flags.duplicate()
			street.flags.clear()
			watch.look()
			street.flags.merge(flags)
		c.s = r.hold + 5.0
		watch.look()
		check(watch.bad.size() == (0 if again else 1), "%s: %s" % ["who was in there already did nothing wrong" if again else "who drives in against somebody is seen", watch.bad])
		street.lane(r.lane).cars.clear()
		street.lane(r.other.lane).cars.clear()
		zone.clear()
		street.queue_free()
	for how: String in ["paddles", "turns", "both slow", "nobody there"]:
		for seed_ in [1, 2, 3, 4]:
			var t := _city()
			t._rng.seed = seed_
			Dice.again(seed_)
			var z := _site(t, "yield" if how == "turns" else "flag")
			if z.flags == null:
				check(false, "%s: the lane is shared" % how)
				return
			z.flags._rng.seed = seed_
			var w := LaneWatch.on(t)
			var gone := [0, 0]
			for r in z.flags.rules:
				r.rate = 9.0
			_run(t, z, 420.0, func(at: float) -> void:
				if how == "paddles":
					z.flags.think(Traffic.STEP)
				elif how == "both slow":
					z.flags.show_(0, false)
					z.flags.show_(1, fmod(at, 50.0) < 8.0)
				elif how == "nobody there":
					z.flags.show_(0, false)
					z.flags.show_(1, false)
				w.look())
			for i in 2:
				gone[i] = z.flags.rules[i].through
			check(w.bad.is_empty(), "%s, seed %d: %d times: %s" % [how, seed_, w.bad.size(), w.bad.slice(0, 3)])
			check(gone[0] > 12 and gone[1] > 12, "%s, seed %d: both ways get through: %s" % [how, seed_, gone])
			z.clear()
			t.queue_free()


## Three short blocks in a row, the middle one drawn the other way: signs go on the next block, and never in a crossing.
func _blocks() -> void:
	var e := func(a: int, b: int, x0: float, x1: float) -> Dictionary:
		return {"a": a, "b": b, "cls": "collector", "name": "Test Street", "mph": 30, "vol": 5000, "len": absf(x1 - x0), "n": 1, "d": "suburb", "pts": [x0, 0.0, x1, 0.0]}
	var side := {"a": 1, "b": 4, "cls": "local", "name": "Side Street", "mph": 25, "len": 90.0, "n": 1, "d": "suburb", "pts": [100.0, 0.0, 100.0, 90.0]}
	var leg := func(q: int, end: int, x: float, z := 0.0) -> Dictionary: return {"e": q, "end": end, "d": [x, z], "cut": 8.0}
	var net := {"edges": [e.call(0, 1, 0.0, 100.0), e.call(2, 1, 300.0, 100.0), e.call(2, 3, 300.0, 440.0), side], "nodes": [
		{"legs": [leg.call(0, 0, 1.0)]}, {"legs": [leg.call(0, 1, -1.0), leg.call(1, 1, 1.0), leg.call(3, 0, 0.0, 1.0)]},
		{"legs": [leg.call(1, 0, -1.0), leg.call(2, 0, 1.0)]}, {"legs": [leg.call(2, 1, -1.0)]}, {"legs": [leg.call(3, 1, 0.0, -1.0)]}]}
	var z := ZoneStreet.of(net, 1)
	check(_near(z.from(), -140.0) and _near(z.to(), 300.0), "a street goes on past its corners: %.0f to %.0f" % [z.from(), z.to()])
	for s: float in [-100.0, 40.0, 250.0]:
		var p: Array = z.place(s, 3.0)
		check(_near(p[0].x, 300.0 - s) and _near(p[0].y, -3.0) and p[1].x < -0.99, "a place at %.0f: %s" % [s, p])
		var q := z.measure(Vector3(p[0].x, 0, p[0].y))
		check(_near(q[0], s) and _near(q[1], 3.0), "and back again: %s" % [q])
	check(_near(z.clear(200.0, 1.0), 212.01) and _near(z.clear(200.0, -1.0), 187.99), "no sign in a crossing: %.1f, %.1f" % [z.clear(200.0, 1.0), z.clear(200.0, -1.0)])
	var g := ZonePlan.shape("flag", "collector", 30, false, 20.0, 0.0)
	check(z.refuses(g, 90.0, 1.0, []) == "", "a short block will do, with its signs on the next: %s" % z.refuses(g, 90.0, 1.0, []))
	check(z.refuses(g, 20.0, 1.0, []) == "too short", "not so near the corner: %s" % z.refuses(g, 20.0, 1.0, []))
	check(z.refuses(g, 90.0, 1.0, [Vector3(190, 0, -6)]) == "bus stop", "not over a bus stop")
	net.edges[1].bike = {"kind": "lane"}
	check(z.refuses(g, 90.0, 1.0, []) == "bike lane", "nor over a bike lane")
	net.edges[1].erase("bike")
	net.edges[1].mph = 40
	net.edges[2].len = 60.0
	check(ZoneStreet.of(net, 1).refuses(ZonePlan.shape("flag", "collector", 40, false, 20.0, 0.0), 90.0, 1.0, []) == "no room for the signs", "nor where its signs have nowhere to go")


func _shifted() -> void:
	var t := _city()
	t.net.edges[0].cls = "minor"
	t.net.edges[0].mph = 35
	# Its signs need more street than the others.
	t.net.edges[0].len = 800.0
	t.net.edges[0].pts = [0.0, 0.0, 800.0, 0.0]
	t.net.lanes[0].p[3] = 800.0
	t.net.lanes[1].p[0] = 800.0
	t._edge_lanes()
	t.focus = Vector3(400, 0, 0)
	for i in 2:
		t.net.lanes[i].p[2] = 1.7 if i == 0 else -1.7
		t.net.lanes[i].p[5] = t.net.lanes[i].p[2]
	var z := _site(t, "shift", "minor", 380.0)
	check(z.flags != null and z.judged().ok, "both lanes shifted: %s" % [z.judged().notes])
	for r in z.flags.rules:
		r.rate = 9.0
	var seen := {"met": 0, "cone": 0, "least": 99.0, "stopped": 0}
	_run(t, z, 200.0, func(_s: float) -> void:
		seen.met += 1 if _met(t) else 0
		for c in t.cars:
			seen.stopped += 1 if c.stopped > 6.0 and c.s < 380.0 else 0
			for o: Array in t.obstacles:
				var to: Vector3 = o[0] - c.pos
				if absf(to.x) < c.length / 2.0:
					seen.least = minf(seen.least, absf(to.z)))
	check(seen.met == 0, "they pass each other: %d" % seen.met)
	check(seen.least > 1.15, "and the cones, by %.2f m" % seen.least)
	check(seen.stopped == 0, "without stopping: %d" % seen.stopped)
	z.clear()
	t.queue_free()


## What another player's computer is told is what it does.
func _told() -> void:
	var t := _city()
	var z := _site(t, "flag")
	var q := FlagZone.table(t)
	var now: Dictionary = q[1].call()
	check(now.size() == 1, "one zone to tell of")
	var u := _city()
	var p := FlagZone.table(u)
	for k: String in now:
		p[2].call(k, bytes_to_var(var_to_bytes(now[k])))
	check(u.rules.size() == 2 and is_equal_approx(u.rules[0].hold, t.rules[0].hold) and u.rules[0].flagged, "it is there on the other")
	z.flags.show_(0, false)
	for k: String in q[1].call():
		p[2].call(k, q[1].call()[k])
	check(not u.rules[0].stop, "the paddle turns there too")
	p[2].call("zone9", [1, 2])
	p[2].call("zone9", [0, 0, [99], [1]])
	check(u.flags.size() == 1, "nonsense is left alone")
	for k: String in now:
		p[2].call(k, null)
	check(u.rules.is_empty(), "and it goes")
	z.clear()
	t.queue_free()
	u.queue_free()


func _tables() -> void:
	var c := ZoneCrew.new()
	for k: String in ZoneCrew.KINDS:
		var q: Array = ZoneCrew.KINDS[k]
		check(q.size() == 6 and q[1].size() > 1 and int(q[2]) > 5 and int(q[4]) < 5, "%s is filled in" % k)
		check(ZoneCrew.APPS.has(k) and ZoneCrew.APPS[k].all(func(a: String) -> bool: return ZoneCrew.LONG.has(a) and ZoneCrew.STREETS.has(a)), "%s has its closures" % k)
	for k: String in ZoneCrew.FORMS:
		for f: String in ZoneCrew.FORMS[k]:
			check(ZoneCrew.KINDS.has(k) and ZoneCrew.FORMS[k][f].size() == 4 and ZoneCrew.FORMS[k][f][1].size() > 1, "%s, %s is filled in" % [k, f])
	for k: String in ZoneCrew.SIRENS:
		check(ZoneCrew.SIRENS[k] < ZoneCrew.DUTY[k.get_slice(":", 0)] - 40.0, "%s: there is time for a siren" % k)
	for l: String in ZoneCoach.LESSONS:
		check(ZoneCrew.KINDS.has(ZoneCoach.LESSONS[l][2]), "lesson %s is a job there is" % l)
	for k: String in ZoneTruck.BEDS:
		check(ZoneModels.WORDS.has(k) and (k == "paddle" or ZoneTruck.CARRIES.has(k)) and (k == "paddle" or RoadHands.FULL.has(k)), "%s is carried" % k)
	for k: String in ZonePlan.FACED + ["walk", "cone", "drum"]:
		var n := ZoneModels.thing(k)
		check(n != null and ZoneTruck.BEDS.has(k), "%s can be stood up" % k)
		n.free()
	c.helper.free()
	c.free()
