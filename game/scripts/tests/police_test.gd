extends Node3D
## Tests of the traffic detail, without a window:
##   godot --headless --path game res://scenes/police_test.tscn -- --test
## Drivers and walkers go by an officer's hand before the signal, two streets told to go together meet, and a junction
## that is run well costs drivers less than the same one left alone. --sweep prints the waits at many junctions.

const DT := Traffic.STEP

var fails := 0
var checks := 0
var net: Dictionary
var signals: Signals
var traffic: Traffic


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var map: Dictionary = Maps.find(GameState.map_id)
	net = Streets.read(map.dir)
	signals = Signals.new()
	add_child(signals)
	signals.setup(net, 36000.0)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(net, signals)
	signals.set_process(false)
	traffic.set_process(false)
	if GameState.args.has("sweep"):
		_sweep()
	elif GameState.args.has("beside"):
		_beside()
	elif GameState.args.has("siren"):
		_siren()
	elif GameState.args.has("trains"):
		_trains(int(GameState.args.trains))
	elif GameState.args.has("track"):
		_off_the_track(float(GameState.args.track))
	else:
		_words()
		_obey()
		_clash()
		_better()
		_paddle()
		_causes()
		_marks()
		_keys()
		_radar()
		_together()
		_beside()
		_siren()
		_names()
		_arrived()
		_speed()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Cars an hour through a junction at ten in the morning, reckoned as Storms does.
func volume(s: SignalSite) -> float:
	var v := 0.0
	for a: Dictionary in s.approaches:
		v += net.edges[int(net.nodes[int(s.d.node)].legs[int(a.leg)].e)].vol * 0.5
	return v * 0.075


func crossroads() -> Array:
	return signals.sites.filter(func(s: SignalSite) -> bool: return s.approaches.size() == 4 and s.rail.is_empty() and s.d.district in ["urban", "downtown"] and not s.d.crosswalks.is_empty())


## Fills the streets round a junction and puts out its lights.
func dark(s: SignalSite) -> Officer:
	traffic.officers.clear()
	traffic.focus = s.at
	traffic.hour = 10.0
	traffic._rng.seed = 7
	signals.awake.clear()
	for q in signals.corners:
		if q.at.distance_to(s.at) < 450.0:
			signals.awake.append(q)
	PoliceTrade.darken(s)
	traffic.populate()
	run(3.0)
	var o := Officer.at(traffic, s)
	o.start()
	return o


func run(seconds: float) -> void:
	for i in int(seconds / DT):
		if i % 2 == 0:
			signals.step()
		traffic._step()


func _words() -> void:
	var s: SignalSite = crossroads()[0]
	var o := Officer.at(traffic, s)
	check(o.groups().size() == 2, "a crossroads has two streets: %s" % [o.groups()])
	check(o.name_of(0).contains("bound"), "an approach has a name: %s" % o.name_of(0))
	for i in 4:
		var h: Array = s.approaches[i].heading
		check(o.facing(s.at, -Vector3(h[0], 0, h[1])) == i, "looking down approach %d picks it" % i)
	o.tell(0, Officer.GO)
	check(o.moving(0) and not o.crossed(0) or s.aspect(s.approaches[0]) != "", "one street alone does not cross anybody")
	o.all_stop()
	check(o.says.all(func(w: String) -> bool: return w == Officer.STOP), "everybody is stopped")
	o.night = true
	o.wand = false
	var l := traffic.lane(int(s.approaches[0].lanes[0].id))
	check(o.word(l, 40.0) == "" and o.word(l, 5.0) == Officer.STOP, "at night, with no light, drivers see the officer late")
	o.wand = true
	check(o.word(l, 40.0) == Officer.STOP, "and with the wand in good time")
	var n := o.wave(0)
	check(n == 0 or o.lets(s.d.crosswalks[o._legs.find(0)]), "people waved over may go")


func _obey() -> void:
	var s: SignalSite = crossroads()[0]
	var o := dark(s)
	o.all_stop()
	run(6.0)
	o.passed = 0
	run(30.0)
	check(o.passed == 0, "with a hand up to everybody nobody comes through (%d did)" % o.passed)
	check(o.queue.max() >= 1, "and the lines grow: %s" % [o.queue])
	var g: Array = o.groups()[0]
	for i: int in g:
		o.tell(i, Officer.GO)
	var from := {}
	for i in int(25.0 / DT):
		run(DT)
		for c: Traffic.Car in traffic._on_node.get(int(s.d.node), []):
			from[o.index(traffic.lane(c.link.from))] = true
	check(not from.is_empty() and from.keys().all(func(i: int) -> bool: return i in g), "only those waved on go: %s of %s" % [from.keys(), g])
	# The same with the signal running, and against it.
	s.cab.utility = true
	run(5.0)
	o.all_stop()
	run(8.0)
	o.passed = 0
	run(90.0)
	check(o.passed == 0, "a hand up goes before a green light (%d went)" % o.passed)
	# Left turns held back.
	for i: int in g:
		o.tell(i, Officer.HOLD)
	var lefts := 0
	for i in int(40.0 / DT):
		run(DT)
		for c: Traffic.Car in traffic._on_node.get(int(s.d.node), []):
			lefts += int(c.link.mv == "L" and c.s < 1.0)
	check(lefts == 0, "the left turns wait when they are held (%d)" % lefts)
	o.stop()
	check(traffic.officers.is_empty(), "the officer has gone")


func _clash() -> void:
	var worst := 0
	var hits := 0
	var good := 0
	for s: SignalSite in crossroads().slice(0, 3):
		var o := dark(s)
		o.all_stop()
		run(20.0)
		for i in 4:
			o.tell(i, Officer.GO)
		run(40.0)
		worst += o.scares
		hits += o.hits
		check(o.clash > 35.0, "two streets told to go together is noticed (%.0f s)" % o.clash)
		o = dark(s)
		o.brain = true
		run(120.0)
		good += o.near
		check(o.scares + o.hits == 0, "and nobody has a scare for it")
		check(o.clash == 0.0, "an officer who knows the work never does it")
	print("  told to go together: %d near misses, %d crashes. Run well: %d of either" % [worst, hits, good])
	check(worst + hits > 0, "and it brings near misses and crashes")
	check(good * 4 <= worst + hits, "far more than a junction run well (%d to %d)" % [worst + hits, good])


func _better() -> void:
	var with := 0.0
	var without := 0.0
	var list := crossroads()
	list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return volume(a) > volume(b))
	for s: SignalSite in list.slice(0, 2):
		var o := dark(s)
		run(240.0)
		without += o.average()
		var a := o.average()
		o = dark(s)
		o.brain = true
		run(240.0)
		with += o.average()
		print("  %s: %.0f cars an hour, %.1f s each alone, %.1f s with an officer" % [s.d.name, volume(s), a, o.average()])
	check(with < without, "an officer saves drivers time at a busy junction (%.1f s to %.1f s)" % [with / 2.0, without / 2.0])


## A paddle in the street holds one direction and lets the other by.
func _paddle() -> void:
	var best := -1
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if e.d == "urban" and int(e.n) == 1 and float(e.len) > 240.0 and not e.get("oneway", false) and not traffic.rails.has(i) and (best < 0 or e.vol > net.edges[best].vol):
			best = i
	check(best >= 0, "there is a street for a paddle")
	var mid := float(net.edges[best].len) / 2.0
	traffic.officers.clear()
	traffic.focus = HandPost.spot_(net.edges[best], mid)
	traffic.populate()
	var o := HandPost.make(traffic, best, mid - 20.0, mid + 20.0, 7.0)
	check(o.ways.size() == 2, "it has two directions")
	o.start()
	o.tell(0, Officer.STOP)
	o.tell(1, Officer.GO)
	run(25.0)
	var through := 0
	for i in 600:
		traffic._step()
		o.step(DT)
		through = maxi(through, o.inside(0)) if i > 60 else 0
	check(through == 0, "nobody goes by the one that says STOP (%d)" % through)
	check(o.queue[1] == 0, "and nobody waits at the one that says SLOW")
	o.tell(0, Officer.GO)
	run(20.0)
	check(not traffic.paddles.has(o.ways[0].lanes.keys()[0]), "turned round, it lets them go")
	o.stop()
	check(traffic.paddles.is_empty(), "and put away it holds nobody")


## A crash says who should have stopped, from what each of them was shown.
func _causes() -> void:
	var c := Crashes.new()
	c.traffic = traffic
	# One that no other test has put out.
	var s: SignalSite = crossroads().filter(func(q: SignalSite) -> bool: return q.cab.mode == Cabinet.NORMAL and q.cab.utility)[-1]
	traffic.officers.clear()
	traffic.focus = s.at
	traffic.populate()
	for i in 20:
		signals.step()
	var pair := []
	for i in [0, 1]:
		var q := Traffic.Car.new()
		q.lane = int(s.approaches[i].lanes[0].id)
		q.kind = ["sedan", "van"][i]
		q.paint = [Crashes.COLORS.red, Crashes.COLORS.white][i]
		pair.append(q)
	var w := c.why(s, pair[0], pair[1])
	check(w.cause == "ran_red", "with the signal running, one of them ran a red (%s)" % w.cause)
	check(w.a.color == "red" and w.b.color == "white" and w.a.street != "" and w.a.way != w.b.way, "and it is known which, on what street and which way: %s" % w)
	PoliceTrade.darken(s)
	for i in 30:
		s.tick()
	check(c.why(s, pair[0], pair[1]).cause == "dark", "with no power it was the dark signal")
	check(c.why(s, pair[0], pair[1], "waved_on").cause == "waved_on", "and an officer who waved both on is not forgotten")
	c.free()


## The waits are marked against the junction left alone.
func _marks() -> void:
	check(Officer.alone(1800.0) > Officer.alone(700.0), "a busier junction costs more when nobody is there")
	check(Officer.marks(10.0, 40.0, 15) == 15, "short waits get every mark")
	check(Officer.marks(60.0, 40.0, 15) == 0, "and more than nobody at all would have cost gets none")
	check(Officer.marks(40.0, 40.0, 15) in range(5, 11), "as bad as nobody is about half")
	for k: String in PoliceTrade.KINDS:
		var q: Array = PoliceTrade.KINDS[k]
		check(q.size() == 6 and not q[1].is_empty() and q[2] > 0 and q[3] > 0 and int(q[4]) < 5, "%s: the call is whole" % k)
		check(k in Incidents.NEVER.police, "%s: the dispatcher knows of it" % k)
	for l: String in PoliceCoach.LESSONS:
		check(PoliceTrade.KINDS.has(PoliceCoach.LESSONS[l][2]), "%s: teaches a job there is" % l)


## The words have keys of their own that may be those of the tools, and of nothing else on foot.
func _keys() -> void:
	Keys.set_up({})
	for a: String in PoliceHands.WORDS.keys() + ["police_whistle", "police_lights", "police_siren", "police_board"]:
		check(Keys.of(a) != 0 and Keys.taken(Keys.of(a), a) == "", "%s has a key, in nobody's way (%s)" % [a, Keys.taken(Keys.of(a), a)])
	check(Keys.taken(KEY_1, "hands") == "" and Keys.taken(KEY_1, "police_go") == "police_stop", "a tool may share with a word, two words may not")
	check(Keys.taken(KEY_E, "police_stop") == "use" and Keys.taken(KEY_TAB, "police_siren") == "tablet", "nor with what is wanted at the same time")


## The speed count brings its own cars, past the place and from out of sight.
func _radar() -> void:
	var tried := 0
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if e.d == "rural" or float(e.len) < 190.0 or int(e.n) > 1 or e.cls != "collector" or e.get("oneway", false) or traffic.rails.has(i):
			continue
		tried += 1
		if tried > 3:
			break
		var at := HandPost.spot_(e, float(e.len) / 2.0)
		traffic.officers.clear()
		traffic.focus = at
		traffic.populate()
		var from := PoliceTrade._far_off(traffic, i, at)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var by := {}
		var secs := 0.0
		while by.size() < PoliceTrade.SPEEDS and secs < 240.0:
			if fmod(secs, 4.5) < DT:
				PoliceShare.pour(traffic, from, rng)
			run(DT)
			secs += DT
			for c in traffic.cars:
				if c.v > 2.0 and Vector2(c.pos.x - at.x, c.pos.z - at.z).length() < 60.0 and traffic.lane(c.lane).edge == i:
					by[c.uid] = true
		check(from.size() >= 2 and by.size() >= PoliceTrade.SPEEDS, "%s: twelve cars go by in %d s (%d), %.0f m up" % [e.name, int(secs), by.size(), traffic.lane(from[0][0]).pts[0].y])
		print("  %s: %d cars in %d s" % [e.name, by.size(), int(secs)])


## In the drawing of a crash two names never lie on each other, on a car or on a skid.
## Whoever skips the drive to a crash and gets out has arrived, at every signal there is.
func _arrived() -> void:
	var most := 0.0
	var where := ""
	for s: SignalSite in signals.corners:
		for a: Dictionary in s.approaches:
			var far := Vector2(a.stop[0] - a.heading[0] * PoliceTrade.BACK - s.at.x, a.stop[2] - a.heading[1] * PoliceTrade.BACK - s.at.z).length()
			if far > most:
				most = far
				where = s.d.name
	print("  a crash: the police car stands %.0f m from the middle at most, at %s" % [most, where])
	check(most > 40.0 and most < PoliceCoach.NEAR_CRASH - 5.0, "one who is taken to a crash has arrived there, also at the widest junction: %.0f m at %s" % [most, where])


func _names() -> void:
	var bad := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for n in 300:
		var ats := []
		var froms := []
		for k in 2:
			ats.append(Vector2(616, 150) + Vector2(rng.randf_range(-35, 35), rng.randf_range(-35, 35)))
			froms.append(ats[k] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(15, 90))
		var r := PolicePages.Diagram.names(ats, froms, [92.0, 78.0], Vector2(1232, 300))
		if r[0].intersects(r[1]) or not Rect2(0, 0, 1232, 300).encloses(r[0]) or not Rect2(0, 0, 1232, 300).encloses(r[1]) or r.any(func(q: Rect2) -> bool: return ats.any(func(a: Vector2) -> bool: return q.grow(6.0).has_point(a))):
			bad.append(n)
	check(bad.is_empty(), "the names of the two cars can be read in 300 drawings of a crash: %d not" % bad.size())


## Drivers pull over for the patrol car's siren, for the light bar alone they do not, and for the siren of another player
## whose streets are run from here they do as well.
func _siren() -> void:
	for o: Officer in traffic.officers.values():
		o.stop()
	var l: Traffic.Lane = null
	for i in net.lanes.size():
		if l == null and traffic.lane(i).length > 150.0 and not net.lanes[i].turn and traffic.lane(i).right < 0:
			l = traffic.lane(i)
	traffic.focus = l.pts[0]
	traffic.populate()
	var ahead := func() -> Traffic.Car:
		for i in range(traffic.cars.size() - 1, -1, -1):
			traffic._remove(i)
		return traffic.pour(l.id, 60.0, true)
	var behind := func(c: Traffic.Car) -> Transform3D:
		var q := Traffic.along(l.pts, l.cum, maxf(1.0, c.s - 22.0))
		return Transform3D(Basis.looking_at(q[1], Vector3.UP), q[0])
	var car := PoliceCar.make()
	add_child(car)
	car.set_process(false)
	car.set_physics_process(false)
	car.traffic = traffic
	car.driver = Player.new()
	var over := {}
	for how: String in ["scene", "run"]:
		var c: Traffic.Car = ahead.call()
		car.set_lights(how)
		var most := 0.0
		for i in int(5.0 / DT):
			car.global_transform = behind.call(c)
			car._process(DT)
			traffic._step()
			most = maxf(most, c.lat)
		over[how] = most
	check(over.scene < 0.5 and over.run > 1.2, "a driver pulls over for the siren behind them, not for the lights alone: %.1f and %.1f m" % [over.run, over.scene])
	# And there is room to go by: the car drives on in the middle of its lane, past one that has pulled over.
	var first := l
	for cls: String in ["core", "side", "minor"]:
		l = null
		for i in net.lanes.size():
			if l == null and net.edges[net.lanes[i].e].cls == cls and traffic.lane(i).length > 120.0 and not net.lanes[i].turn and traffic.lane(i).right < 0 and float(net.lanes[i].split) > 105.0:
				l = traffic.lane(i)
		check(l != null, "%s: there is a street of that kind to try" % cls)
		if l == null:
			continue
		traffic.focus = l.pts[0]
		traffic.populate()
		for i in range(traffic.cars.size() - 1, -1, -1):
			traffic._remove(i)
		var c := traffic.pour(l.id, 40.0, true)
		car.set_lights("run")
		var s_ := 20.0
		var gap := INF
		for i in int(14.0 / DT):
			s_ = minf(s_ + 6.0 * DT, l.length - 1.0)
			var q := Traffic.along(l.pts, l.cum, s_)
			car.global_transform = Transform3D(Basis.looking_at(q[1], Vector3.UP), q[0])
			car._process(DT)
			traffic._step()
			if c.lane == l.id and c.link.is_empty() and s_ > c.s - c.length and s_ < c.s + 4.7:
				var side := Vector3(-q[1].z, 0, q[1].x)
				gap = minf(gap, minf((c.steer - q[0]).dot(side), (c.rear - q[0]).dot(side)) - 1.9)
		print("  %s: %.2f m between the patrol car and a car that has pulled over" % [cls, gap])
		check(gap > 0.15 and gap < 5.0, "%s: there is room between the patrol car and a car that has pulled over: %.2f m" % [cls, gap])
	traffic.focus = first.pts[0]
	traffic.populate()
	car.set_lights("off")
	car._process(DT)
	check(traffic.beacons.is_empty() and RightOfWay.sounding == "", "and nobody does once it is off")
	car.driver.free()
	car.driver = null
	car.queue_free()
	# The same with the siren on another player's computer.
	var host := PoliceShare.new()
	host.traffic = traffic
	host.sites = signals.corners
	host.details = PoliceDetails.new()
	host.me = func() -> int: return 1
	host.leads = func(id: int) -> bool: return id == 2
	var c: Traffic.Car = ahead.call()
	host.where = func(_id: int) -> Variant: return behind.call(c)
	host._hear_siren("2", "ambulance")
	var far := 0.0
	for i in int(5.0 / DT):
		host._process(DT)
		traffic._step()
		far = maxf(far, c.lat)
	check(far > 1.2, "a driver pulls over for another player's siren: %.1f m" % far)
	host._hear_siren("2", null)
	check(traffic.beacons.is_empty(), "until it stops")
	check(not PoliceShare.siren("tank") and not PoliceShare.siren(3), "and only a siren that there is counts")
	host.details.free()
	host.free()


## The least speed of a car from its skid.
func _speed() -> void:
	check(PoliceTrade.skid_speed(60.0 * 0.3048, "dry") == 33, "sixty feet of skid on a dry road is 33 mph or more: %d" % PoliceTrade.skid_speed(60.0 * 0.3048, "dry"))
	check(PoliceTrade.skid_speed(20.0, "wet") < PoliceTrade.skid_speed(20.0, "dry"), "and the same skid on a wet one takes less")
	check(PoliceTrade.skid_speed(0.0, "snowy") == 0, "no skid says nothing")


## An officer on one computer and the streets on another, with only what goes over the network between them.
func _together() -> void:
	var s: SignalSite = crossroads()[0]
	s.cab.utility = true
	dark(s).stop()
	s.cab.utility = true
	run(4.0)
	var host := PoliceShare.new()
	var guest := PoliceShare.new()
	var lists := []
	for q: Array in [[host, 1], [guest, 2]]:
		var p: PoliceShare = q[0]
		var n: int = q[1]
		p.traffic = traffic
		p.sites = signals.corners
		p.me = func() -> int: return n
		p.leads = func(id: int) -> bool: return n == 1 and id == 2
		p.details = PoliceDetails.new()
		var l := Ledger.new()
		l.me = n
		for t: Array in p.tables():
			l.table.callv(t)
		lists.append(l)
	var theirs := Officer.at(traffic, s)
	var row := {"by": 2, "post": ["node", int(s.d.node)], "on": true, "counts": false, "says": [], "sees": [true, true, false], "at": s.at, "waves": {}, "pour": [], "kids": [], "train": [], "car": [], "scene": [], "gates": -1, "dark": -1}
	var told := [{}]
	guest.mine = func() -> Dictionary: return told[0]
	guest.counted = theirs.credit
	var tell := func() -> void:
		row.says = Array(theirs.says)
		told[0] = row.duplicate(true)
	var pass_on := func() -> void:
		var a: Ledger = lists[0]
		var b: Ledger = lists[1]
		b.hear(Party._unpack(Party._pack(a.host_takes(2, Party._unpack(Party._pack(b.changes(true)))))))
	var had := []            # what the one who runs the streets has counted, step by step
	var go := func(secs: float) -> void:
		for i in int(secs / DT):
			var there: Officer = traffic.officers.get(int(s.d.node))
			if there:
				had.append([there.passed, there.delay])
			if i % 4 == 0:
				pass_on.call()
			host._process(DT)
			run(DT)
	theirs.all_stop()
	tell.call()
	go.call(10.0)
	var o: Officer = traffic.officers.get(int(s.d.node))
	check(o != null and o != theirs and o.says == theirs.says, "whoever runs the streets has the same officer there")
	var was := theirs.passed
	go.call(30.0)
	check(theirs.passed == was and theirs.queue.max() > 0, "their cars stop for the guest's hand, and the guest is told of the lines: %s" % [theirs.queue])
	for i: int in theirs.groups()[0]:
		theirs.tell(i, Officer.GO)
	tell.call()
	go.call(25.0)
	# The count comes a few times a second, and cars go on crossing while it is on its way: what has just come is what the
	# others had counted at some step of the last half second.
	var told_of := theirs.delay
	for i in 60:
		go.call(DT)
		if theirs.delay != told_of:
			break
	var sent := had.slice(-8).filter(func(q: Array) -> bool: return q[0] == theirs.passed and absf(q[1] - theirs.delay) < 0.2)
	check(theirs.delay != told_of and theirs.passed > was and not sent.is_empty(), "waved on they go, and the count comes back (%d and %.1f s, sent as one of %s)" % [theirs.passed, theirs.delay, had.slice(-8)])
	row.waves = {0: 1}
	tell.call()
	go.call(1.0)
	check(o.lets(s.d.crosswalks[0]), "people are waved over")
	row.dark = int(s.d.node)
	row.car = [int(s.approaches[0].lanes[0].id), 20.0, "van", Color.RED]
	tell.call()
	go.call(2.0)
	check(not s.cab.utility and s.cab.source() == "", "a signal without power has none for either")
	check(traffic.cars.any(func(c: Traffic.Car) -> bool: return c.kind == "van" and c.trouble > 0.0 and c.paint == Color.RED), "and the car that quit stands in the street")
	for bad: Array in [["says", ["fly"]], ["post", ["edge", 99999999, 0.0, 1.0, 2.0]], ["pour", [0.0, []]], ["car", [-4, 1.0, "tank", 3]], ["gates", "x"]]:
		var v: Dictionary = row.duplicate(true)
		v[bad[0]] = bad[1]
		check(not host.sound(v), "a row with a bad %s is not taken" % bad[0])
	told[0] = {}
	go.call(1.0)
	check(traffic.officers.is_empty() and host.rows.is_empty() and s.cab.utility and not traffic.cars.any(func(c: Traffic.Car) -> bool: return c.trouble > 0.0), "and when the job is done nothing of it is left")
	# Road work: where cars stop comes with the work zone, and is farther out than the place of the job says.
	var best := -1
	for i in net.edges.size():
		if int(net.edges[i].n) == 1 and float(net.edges[i].len) > 240.0 and not net.edges[i].get("oneway", false) and (best < 0 or net.edges[i].vol > net.edges[best].vol):
			best = i
	var mid := float(net.edges[best].len) / 2.0
	var zone := FlagZone.new()
	var plain_ := HandPost.make(traffic, best, mid - 22.0, mid + 22.0, 7.0)
	for i in 2:
		var id: int = plain_.ways[i].lanes.keys()[0]
		zone.rules[i].lane = id
		zone.rules[i].hold = plain_.ways[i].lanes[id] - 30.0
		zone.rules[i].out = plain_.ways[i].clear[id] + 30.0
		zone.rules[i].flagged = true
	row.merge({"post": ["edge", best, mid - 22.0, mid + 22.0, 7.0], "says": [Officer.STOP, Officer.STOP], "car": [], "dark": -1, "waves": {}}, true)
	told[0] = row.duplicate(true)
	go.call(1.0)
	FlagZone.join(traffic, "work", zone)
	go.call(1.0)
	check(zone.rules.all(func(r: FlagZone.Rule) -> bool: return traffic.paddles.get(r.lane) == r.hold), "a paddle at road work stops the cars at the line of the work zone, wherever the streets are run: %s" % [zone.rules.map(func(r: FlagZone.Rule) -> Array: return [r.hold, traffic.paddles.get(r.lane)])])
	FlagZone.part(traffic, "work")
	told[0] = {}
	go.call(1.0)
	# A crossing with dead gates: a car hit by a train there counts, one hit at another crossing does not.
	var here := {"at": HandPost.spot_(net.edges[best], mid), "hits": 2}
	var rail_was: Variant = traffic.rails.get(best)
	traffic.rails[best] = here
	host.rail = Railway.new()
	host.rail.hits = 5
	told[0] = row.merged({"post": ["edge", best, mid, mid, 7.0], "gates": -1}, true)
	go.call(1.0)
	host.rail.hits += 1
	go.call(1.0)
	var tally: Array = host._tally(host.rows["2"])
	check(tally[8] == 0, "a car hit at the next crossing is not the officer's: %d" % tally[8])
	here.hits += 1
	tally = host._tally(host.rows["2"])
	check(tally[8] == 1, "one that is hit at this crossing is: %d" % tally[8])
	told[0] = {}
	go.call(1.0)
	host.rail.free()
	host.rail = null
	if rail_was == null:
		traffic.rails.erase(best)
	else:
		traffic.rails[best] = rail_was
	# Beside the street, somebody looks at the front of a line of cars from wherever they stand near by.
	for i in 2:
		var to := plain_.line(i)
		var way: Vector3 = plain_.ways[i].heading
		for on: float in [-3.0, 0.0, 3.0, 12.0]:
			var from: Vector3 = to + way * on + way.cross(Vector3.UP) * 5.0
			var look := (to - from).normalized()
			check(plain_.facing(from, look) == i, "looking at %s from %.0f m past its line means that one: %d" % [plain_.name_of(i), on, plain_.facing(from, look)])
	for p: PoliceShare in [host, guest]:
		p.details.free()
		p.free()


## At every railroad crossing the walk-through has the officer look from its own spot at the front of each line. The keys
## have to mean that line, whatever the street is like: how wide it is, and a step to one side or another.
func _beside() -> void:
	var rail := _railway()
	var bad := []
	for edge: int in traffic.rails:
		var e: Dictionary = net.edges[edge]
		var s := PoliceTrade._along_edge(e, traffic.rails[edge].at)
		var o := HandPost.make(traffic, edge, s, s, Railway.STOP + 1.0)
		for on: float in [-1.5, 0.0, 1.5]:
			for out: float in [-1.0, 0.0, 1.0]:
				var h := WorkZone.heading(e, s)
				var from := HandPost.spot_(e, s - Railway.STOP + 1.0 + on) + Vector3(-h.z, 0, h.x) * (WorkZone.about_(e) - 0.4 + out)
				from.y = o.line(0).y
				for i in o.ways.size():
					var look := (o.line(i) + Vector3(0, 1.2, 0) - from - Vector3(0, 1.62, 0)).normalized()
					if o.facing(from, look) != i:
						bad.append([traffic.rails[edge].street, i, on, out, o.facing(from, look)])
	check(traffic.rails.size() > 2, "there are crossings to look at: %d" % traffic.rails.size())
	check(bad.is_empty(), "looking at a line from beside the crossing means that line; %d times it did not: %s" % [bad.size(), bad.slice(0, 12)])
	_away(rail)


func _railway() -> Railway:
	var r := Railway.new()
	add_child(r)
	r.set_process(false)
	r.setup(net, traffic, signals)
	return r


func _away(r: Railway) -> void:
	r.clear()
	r.free()
	traffic.rails.clear()


## Dead gates and an officer who stops both ways in time: whom does a train hit, and where? --trains=<how many at each>.
func _trains(many: int) -> void:
	var r := _railway()
	for x: Dictionary in r.crossings:
		var o := _dead_gates(r, x)
		for n in many:
			for i in 2:
				o.tell(i, Officer.GO)
			_roll(r, o, 30.0)
			r.send(x.i, "passenger" if n % 3 else "freight", 42.0, 1 if n % 2 else -1)
			for k in 200:
				if r.due(x) < 20.0:
					o.all_stop()
				_roll(r, o, 1.0)
				if r.due(x) > 900.0:
					break
			r.clear()
		o.stop()
		print("  %s: %d trains, struck at each crossing %s, %d cars through" % [x.street, many, r.crossings.map(func(q: Dictionary) -> int: return q.hits), o.passed])
		check(x.hits == 0, "%s: nobody is struck where the officer stops both ways in time: %d" % [x.street, x.hits])


## Where the gates are dead nobody comes to a stand on the track, or a red light at the next junction could hold them there
## until the train comes, whatever the officer does. --track=<seconds at each>, in a run of its own: a lane that was made
## before the railroad does not know of it.
func _off_the_track(seconds: float) -> void:
	var r := _railway()
	for x: Dictionary in r.crossings:
		var o := _dead_gates(r, x)
		var stood := {}
		for i in 2:
			o.tell(i, Officer.GO)
		for k in int(seconds):
			_roll(r, o, 1.0)
			for w in o.ways:
				for id: int in w.lanes:
					var l := traffic.lane(id)
					for c: Traffic.Car in l.cars:
						if c.v < 0.3 and c.trouble == 0.0 and c.s > l.rail.at - Railway.HALF and c.s - c.length < l.rail.at + Railway.HALF:
							stood[c.uid] = "%s, its tail %.1f m past the middle, light %s" % [c.kind, c.s - c.length - l.rail.at, l.site.aspect(l.ap) if l.site else "none"]
		o.stop()
		print("  %s: %d of %d cars came to a stand on the track" % [x.street, stood.size(), o.passed])
		check(o.passed > 0 and stood.is_empty(), "%s: with dead gates nobody stands on the track: %s" % [x.street, stood.values()])
	_away(r)


## A crossing whose gates are dead, with traffic round it and an officer who has not said anything yet.
func _dead_gates(r: Railway, x: Dictionary) -> HandPost:
	var edge: int = traffic.rails.keys().filter(func(k: int) -> bool: return is_same(traffic.rails[k], x))[0]
	var e: Dictionary = net.edges[edge]
	traffic.officers.clear()
	traffic.focus = x.at
	traffic.hour = float(GameState.args.get("hour", "17"))
	signals.awake.clear()
	for q in signals.corners:
		if q.at.distance_to(x.at) < 600.0:
			signals.awake.append(q)
	for q in r.crossings:
		q.hits = 0
		q.erase("failed")
	x.failed = true
	traffic._rng.seed = 7
	traffic.populate()
	var s := PoliceTrade._along_edge(e, x.at)
	var o := HandPost.make(traffic, edge, s, s, Railway.STOP + 1.0)
	o.start()
	return o


func _roll(r: Railway, o: HandPost, seconds: float) -> void:
	for i in int(seconds / DT):
		if i % 2 == 0:
			signals.step()
		o.step(DT)
		traffic._step()
		r._run(DT)


func _sweep() -> void:
	var list := crossroads()
	list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return volume(a) < volume(b))
	for k in 12:
		var s: SignalSite = list[k * (list.size() - 1) / 11]
		var o := dark(s)
		run(180.0)
		var a := [o.average(), o.passed, o.longest, o.near, o.hits]
		o = dark(s)
		o.brain = true
		run(180.0)
		print("%5.0f/h  alone %5.1f s %3d cars line %2d near %d   officer %5.1f s %3d cars line %2d near %d hits %d  lanes %d" % [volume(s), a[0], a[1], a[2], a[3], o.average(), o.passed, o.longest, o.near, o.hits, o._of_lane.size()])
