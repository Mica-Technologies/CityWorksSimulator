extends Node3D
## The signal shop's bench, what is kept of a changed light, and the guide's pages on detectors, without a window:
##   godot --headless --path game res://scenes/shop_test.tscn -- --test

var bad := 0
var n := 0
var signals: Signals


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var map := Maps.find(GameState.map_id)
	var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map.dir.path_join("world.json")))
	signals = Signals.new()
	for i in net.rail.crossings.size() if net.get("rail") else 0:
		Signals._tie(net, i)
	for d: Dictionary in net.signals:
		signals.sites.append(SignalSite.new(d, 36000.0))
		if not Hybrid.is_one(d):
			signals.corners.append(signals.sites[-1])
	_bench()
	_lights()
	_shelf()
	_guide()
	await _building(net)
	print("shop: %d checks, %d failed" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _run(b: TestBench, seconds: float) -> void:
	for i in int(seconds * 10.0):
		b._step()


## Every way a part can fail, on test in its socket: it does there what it does in the street, the bench says so, and
## the technician gets the same part back.
func _bench() -> void:
	var b := TestBench.make(self, signals, Vector3(0, 0, 0))
	b.console(Vector3(-1.4, 1.0, 0.2))
	Kit.reset()
	var tests := [
		["ls2", {"G": "open"}, "RED FAIL"], ["ls2", {"G": "short"}, "DUAL IND"], ["ls4", {"R": "open"}, "RED FAIL"], ["ls4", {"R": "weak", "Y": "weak", "G": "weak"}, ""],
		["ctl", {"dead": true}, "CVM"], ["mmu", {"dead": true}, "off"], ["supply", {"dead": true}, "24V-1"], ["contactor", {"open": true}, "RED FAIL"], ["surge", {"short": true}, "dark"], ["det1", {"dead": true}, ""],
	]
	for i in TestBench.SETUPS.size():
		ok(b.wire(i), "the bench can be wired for: %s" % TestBench.SETUPS[i][0])
		ok(b.site.cab.unit_kind == TestBench.SETUPS[i][1] and b.site.sees in TestBench.SETUPS[i][2], "with the controller and the cards it says")
		ok(b.site.cab.healthy(), "%s: it runs by itself: %s" % [TestBench.SETUPS[i][0], b.site.cab.fault])
		ok(b.cab.open and b.cab.uses.has("ctl") and not b.cab.uses.has("inlet") and not b.cab.uses.has("papers"), "it stands open, with nothing of the street about it")
		for q: Array in tests:
			var k: String = q[0]
			if not b.cab.uses.has(k):
				ok(k == "surge" or k == "contactor", "%s: there is a socket for %s" % [TestBench.SETUPS[i][0], k])
				continue
			var item := {"type": b.cab.uses[k].part, "new": false, "bad": q[1].duplicate()}
			Kit.carried.assign([item])
			b.cab.uses[k].second.call()
			ok(Kit.carried.is_empty() and b.yours.has(k), "%s goes on test" % k)
			_run(b, 100.0)
			var c := b.site.cab
			match q[2]:
				"": pass
				"off": ok(c.m_state == Cabinet.M_OFF, "a dead monitor stays off")
				"dark": ok(c.mode == Cabinet.DARK, "a burnt surge protector trips the breaker")
				_: ok(c.fault in ([q[2], "CONFLICT"] if k == "ls2" else [q[2]]), "%s %s shows as %s: %s" % [k, q[1], q[2], c.fault])
			ok(item.has("tested") and not item.tested and TestBench.verdict(item) != "faulty", "%s fails, and the bench can say why: %s" % [k, TestBench.verdict(item)])
			b.cab.uses[k].second.call()
			ok(Kit.carried.size() == 1 and is_same(Kit.carried[0], item) and item.bad == q[1], "%s comes back as it was" % k)
			_run(b, 15.0)
			ok(c.healthy(), "and the bench is well again after %s %s: %s" % [k, q[1], c.fault])
		# One that was good all along.
		var good := {"type": "load_switch", "new": false, "bad": {}}
		Kit.carried.assign([good])
		b.put_on("ls2")
		b.rewire()
		ok(b.setup_n == i, "the wiring stays while a part is on test")
		_run(b, 31.0)
		ok(good.get("tested", false), "a good part passes")
		b.take_back("ls2")
	# A dead card and one stuck on, against the cars that are made up.
	b.wire(0)
	var d: Dictionary = b.site.ctl.detectors[0]
	for q: Array in [[{}, 0, false], [{}, 2, true], [{"dead": true}, 2, false], [{"stuck": true}, 0, true]]:
		b.site.cab.cards[1].bad = q[0]
		b.traffic = q[1]
		_run(b, 0.3)
		ok(d.on == q[2], "card %s with %s: %s" % [q[0], TestBench.TRAFFIC[q[1]], "calls" if q[2] else "is quiet"])
	Kit.carried.assign([{"type": "led_red_ball", "new": false, "bad": {"lamp": "dead"}}, {"type": "led_green_ball", "new": false, "bad": {}}])
	b.lamps()
	ok(not Kit.carried[0].tested and Kit.carried[1].tested, "the leads tell a dead LED module from a good one")
	ok(Kit.title(Kit.carried[0]).ends_with("(tested, bad)") and Kit.title(Kit.carried[1]).ends_with("(tested, good)"), "and it is marked")
	Kit.carried.assign([{"type": "load_switch", "new": false, "bad": {}}])
	b.put_on("ls2")
	b.free()
	ok(Kit.carried.size() == 1 and Kit.carried[0].type == "load_switch", "a part left on the bench is not lost when the shop is put away")
	Kit.reset()


func _game() -> Game:
	var g := Game.new()
	g.signals = signals
	g.career.game = g
	g.jobs.signals = signals
	g.shop_day.game = g
	return g


## An order that was begun is still about the same head after a save, also with its last bulb changed.
func _order_kept(c: Career) -> void:
	var k := Keeper.new()
	k.game = c.game
	var s: SignalSite = null
	for q: SignalSite in c.game.signals.sites:
		if Jobs.suits("relamp", q):
			s = q
			break
	var j := c.game.jobs.make("relamp", s)
	var list := Jobs.to_change("relamp", s, j.head)
	for n: int in [1, list.size()]:
		for i: int in n:
			s.leds[list[i]] = true
		var back := k.unpack_job(c.game.jobs, JSON.parse_string(JSON.stringify(Keeper.pack_job(j, true))), true)
		ok(back.get("head") == j.head and back.pay == j.pay and Jobs.to_change("relamp", s, back.head).size() == list.size() - n, "%d of %d are changed, and the order goes on with the rest" % [n, list.size()])
	s.leds.clear()
	k.free()


## A head that was changed is new the next time as well, and a call about a broken one waits with the same damage.
func _heads_kept(c: Career) -> void:
	var k := Keeper.new()
	k.game = c.game
	for kind: String in HeadSwap.KINDS:
		var s: SignalSite = null
		for q: SignalSite in c.district:
			if Jobs.suits(kind, q):
				s = q
				break
		ok(s != null, "the shop has a signal for %s" % kind)
		if s == null:
			continue
		var j := c.game.jobs.make(kind, s)
		var back := k.unpack_job(c.game.jobs, JSON.parse_string(JSON.stringify(Keeper.pack_job(j, true))), true)
		ok(back.get("info", {}).get("hurt") == j.info.hurt, "%s: the same head is broken the same way: %s, and was %s" % [kind, back.get("info"), j.info.hurt])
		HeadSwap.put_up(s, [j.info.hurt.head])
		var was: Dictionary = s.fresh.duplicate(true)
		var kept: Dictionary = JSON.parse_string(JSON.stringify(c.pack()))
		s.fresh.clear()
		c.unpack(kept)
		ok(was.size() == 1 and s.fresh == was, "%s: the new head comes back from the file: %s" % [kind, s.fresh])
		kept.erase("heads")
		c.unpack(kept)
		ok(s.fresh.is_empty(), "%s: a file without them opens too" % kind)
	k.free()
	# So does a border, and the new head that hangs in one.
	var t: SignalSite = c.district.filter(func(q: SignalSite) -> bool: return Jobs.suits("borders", q)).front()
	ok(t != null, "the shop has a signal with plain backplates")
	if t:
		var h: int = Strips.bare(t)[0]
		t.strips[h] = Strips.SEEN
		HeadSwap.put_up(t, [h])
		var file: Dictionary = JSON.parse_string(JSON.stringify(c.pack()))
		t.strips.clear()
		t.fresh.clear()
		c.unpack(file)
		ok(t.strips == {h: Strips.SEEN} and t.fresh[h].plate == "border", "a border comes back from the file: %s %s" % [t.strips, t.fresh])
		file.erase("strips")
		file.erase("heads")
		c.unpack(file)
		ok(t.strips.is_empty() and t.fresh.is_empty(), "and a file without one opens too")


## A new set of heads goes on after a save, and its next part is there the day after, at the shop.
func _set_kept(c: Career) -> void:
	var s: SignalSite = c.game.signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("housings", q)).front()
	Renewal.order(s, "black", "border")
	var g: Array = Renewal.next(s)[1]
	HeadSwap.put_up(s, g)
	s.renew.wait = true
	ok(not Jobs.suits("housings", s), "nothing more today")
	var file: Dictionary = JSON.parse_string(JSON.stringify(c.pack()))
	s.renew = {}
	s.fresh.clear()
	c.unpack(file)
	ok(s.renew == {"body": "black", "plate": "border", "wait": true} and s.fresh.size() == g.size() and HeadSwap.wrong(s, g[0]).is_empty(), "a set that is half up comes back from the file: %s" % s.renew)
	c.morning()
	ok(Jobs.suits("housings", s) and c.game.jobs.open.any(func(j: Dictionary) -> bool: return j.kind == "housings" and j.site == s), "and goes on the next morning")
	# As a career has it, see Game.
	var weigh: Callable = c.game.jobs.weigh
	c.game.jobs.weigh = c.wear
	c.game.jobs.take(c.game.jobs.make("housings", s))
	var info: Dictionary = c.game.jobs.active.info
	var type: String = info.brought.keys()[0]
	var had: int = Kit.stock[type]
	ok(info.crate, "the heads are still at the yard")
	c.game.jobs.load_crate()
	c.game.jobs.load_crate()
	ok(not info.crate and Kit.stock[type] == had + info.brought[type], "and are loaded once")
	c.game.jobs.give_up()
	ok(Kit.stock[type] == had and s.beside.is_empty(), "given up, they go back")
	c.game.jobs.weigh = weigh
	file.erase("renew")
	file.erase("heads")
	c.unpack(file)
	ok(s.renew.is_empty() and s.fresh.is_empty(), "a file without a set opens too")


## New mast arms stand after a save, and the concrete takes its days.
func _masts_kept(c: Career) -> void:
	var s: SignalSite = c.game.signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("masts", q)).front()
	s.masts = MastWork.blank("black")
	s.masts.stage = MastWork.POURED
	MastWork.finish(s, MastWork.next(s), 3)
	var file: Dictionary = JSON.parse_string(JSON.stringify(c.pack()))
	var had := s.masts.duplicate(true)
	var pi: int = had.up[0]
	file.masts["999999"] = {"stage": 2}
	c._remast({})
	ok(s.masts.is_empty() and float(s.d.poles[pi].back) == 0.0, "another career has the old arms")
	c.unpack(file)
	ok(s.masts == had and float(s.d.poles[pi].back) == MastWork.BACK, "a corner that is done comes back from the file: %s" % s.masts)
	var days := 0
	while not Jobs.suits("masts", s) and days < 5:
		c.morning()
		days += 1
	ok(days >= 1 and days <= 3 and c.game.jobs.open.any(func(j: Dictionary) -> bool: return j.kind == "masts" and j.site == s), "and the next one is on the list after %d mornings" % days)
	c._remast({})


## A module that has begun to lose its LEDs shows it, more of it every day and after a save as well, until it is changed.
func _fading(c: Career) -> void:
	var s: SignalSite = null
	for q: SignalSite in c.district:
		if Jobs.suits("led_part", q):
			s = q
			break
	ok(s != null, "the shop has a signal whose LEDs can go")
	if s == null:
		return
	var i := LampKind.first_to_go(s)
	c.care[s.id] = {"wear": 1.0, "flaw": "few", "fails": c.day() + 6, "lamp": i}
	c._fade(s)
	var was: int = LampKind.gone(s, i)[1]
	ok(s.losing.has(i) and s.dead_lamps().is_empty(), "it shows, and is nobody's call yet")
	c.care[s.id].fails = c.day() + 1
	c.unpack(JSON.parse_string(JSON.stringify(c.pack())))
	ok(LampKind.gone(s, i)[1] > was and LampKind.gone(s, i)[1] < 8, "it grows: %d, and was %d" % [LampKind.gone(s, i)[1], was])
	var j := c.inspection(s)
	ok(j.info.flaw == "few", "an inspection can find it")
	s.leds[i] = true
	j = c.inspection(s)
	ok(j.info.flaw == "" and s.losing.is_empty() and int(LampKind.code(s, i)) == LampKind.NEW, "and one that was changed on the way is well again")
	s.leds.erase(i)


## A bulb changed for an LED is an LED the next time the career is opened.
func _lights() -> void:
	var g := _game()
	var c := g.career
	c.begin(true)
	var s: SignalSite = signals.sites[3]
	s.leds[2] = true
	s.leds[4] = true
	var kept: Dictionary = JSON.parse_string(JSON.stringify(c.pack()))
	s.leds.clear()
	signals.sites[5].leds[1] = true
	c.unpack(kept)
	ok(s.leds.size() == 2 and s.leds.has(2) and s.leds.has(4), "changed lights come back from the file: %s" % s.leds)
	ok(signals.sites[5].leds.is_empty(), "and those of another career do not stay")
	_fading(c)
	_order_kept(c)
	_heads_kept(c)
	_set_kept(c)
	_masts_kept(c)
	c.unpack({"now": 430.0})
	ok(s.leds.is_empty() and c.now == 430.0, "an older file without them opens too")
	c.begin(true)
	ok(c.lit().is_empty(), "a new career starts with the city as it was")
	_free(g)


## All of them are found first: some of what a game has is only another name for a part of the rest.
func _free(g: Game) -> void:
	var all := {}
	for p: Dictionary in g.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and p.name not in ["signals", "main"]:
			var v: Variant = g.get(p.name)
			if v is Node and (v as Node).get_parent() == null:
				all[v] = true
	for v: Node in all:
		v.free()
	g.free()


## Orders and the shop's shelf.
func _shelf() -> void:
	var g := _game()
	Game.signal_parts = Kit.PARTS
	Kit.reset()
	g.career.begin(true)
	g.started = true
	var day := g.shop_day
	ok(day.shelf.size() == Kit.PARTS.size() and day.have("relay") == 0, "the shelf is full, and no business of a run that starts in the street")
	Kit.stock.relay = 0
	g.career.order("relay", false)
	g.career.order("supply", true)
	g.career.pass_(1440.0 * 2)
	ok(Kit.stock.relay == Kit.PARTS.relay[2], "there an order goes on the truck")
	day.from_shop = true
	Kit.stock.relay = 0
	var had := day.have("relay")
	var kept: Dictionary = JSON.parse_string(JSON.stringify(g.career.pack()))
	g.career.unpack(kept)
	ok(day.have("relay") == had and had == Kit.PARTS.relay[2], "the shelf is kept with the career")
	g.career.order("relay", false)
	g.career.order("relay", true)
	g.career.pass_(1440.0 * 2)
	ok(day.have("relay") == had + Kit.PARTS.relay[2] and Kit.stock.relay == Kit.PARTS.relay[2], "the morning delivery goes on the shelf, the courier's to the truck")
	ok(day.short("relay") == 0, "the truck is not short of them")
	var money := g.jobs.money
	Kit.carried.assign([{"type": "monitor", "new": false, "bad": {"dead": true}, "tested": false}, {"type": "relay", "new": false, "bad": {}}, {"type": "relay", "new": false, "bad": {}, "tested": true}])
	day.hand_in(1)
	ok(Kit.carried.size() == 3, "a part nobody has tested is not taken back")
	had = day.have("relay")
	day.hand_in(2)
	day.hand_in(0)
	ok(day.have("relay") == had + 1 and g.jobs.money > money and Kit.carried.size() == 1, "a good one goes on the shelf, a bad one is paid for")
	Kit.reset()
	_free(g)


## What the shop is asked for: the building's owner in the game.
class City extends Node3D:
	var signals: Signals


func _ray(from: Vector3, to: Vector3) -> Object:
	var q := PhysicsRayQueryParameters3D.create(from, from + (to - from).normalized() * 2.4, 3 | Usable.LAYER)
	return get_world_3d().direct_space_state.intersect_ray(q).get("collider")


## The real building, fitted out: what is to be used can be pointed at from where a person would stand.
func _building(net: Dictionary) -> void:
	var city := City.new()
	city.signals = signals
	add_child(city)
	Mats.setup()
	var homes := Premises.new()
	homes.sky = SkyDome.new()
	homes.set_process(false)
	homes.dress = BaseDress.new()
	city.add_child(homes)
	homes.setup(net.premises.filter(func(d: Dictionary) -> bool: return d.id == Maps.at("signals")))
	var p := homes.find(Maps.at("signals"))
	ok(p != null, "the map has the signal shop")
	if p == null:
		return
	homes.focus = p.at(20.0, 1.0, 28.0)
	var g := _game()
	g.shop_day.from_shop = true
	homes.opened.connect(g.shop_day._fit)
	await homes._build(p)
	ok(p.ready, "it is built and fitted out")
	var benches := p.root.find_children("TestBench", "", true, false)
	ok(benches.size() == 1, "with one test bench")
	if benches.is_empty():
		return
	var b: TestBench = benches[0]
	b.wire(0)
	for i in 4:
		await get_tree().physics_frame
	var eye := Vector3(0, Player.EYE, 0)
	var points := []
	for k: String in ["ls2", "ctl", "mmu", "det1", "supply"]:
		points.append([k, b.cab.uses[k], Vector3(b.cab.uses[k].global_position.x, 0, 0) + Vector3(0, p.d.origin[1] + 0.05, p.d.origin[2] + 19.75) + eye])
	for u: Node in b.get_children():
		if u is Usable:
			points.append([Usable.say(u.label), u, p.at(24.9, 0.05, 19.9) + eye])
	for u: Node in g.shop_day._rack.get_children():
		var name_ := Usable.say(u.label)
		var stand: Vector3 = p.at(17.1, 0.05, 27.05) if name_ != "Shop shelves" else (p.at(13.8, 0.05, 22.7) if u.position.z < p.at(0, 0, 22.0).z else p.at(13.4, 0.05, 22.7))
		points.append([name_, u, stand + eye])
	ok(points.size() == 11, "eleven things to use: %d" % points.size())
	for q: Array in points:
		var hit := _ray(q[2], (q[1] as Node3D).global_position)
		ok(hit == q[1], "%s can be pointed at, not %s" % [q[0], Usable.say(hit.label) if hit is Usable else hit])
	# Room for a person where the day puts one, and none inside the cabinet.
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 3
	for s: Array in [["the morning", 10.7, 33.3, true], ["the desk", 13.2, 33.55, true], ["the bench", 26.3, 19.75, true], ["the console", 24.9, 19.9, true], ["the keys", 17.1, 27.05, true], ["the shelves", 13.8, 22.7, true], ["beside the truck", 20.9, 28.6, true], ["inside the cabinet", 26.32, 18.58, false]]:
		q.transform.origin = p.at(s[1], 0.95, s[2])
		var hits := get_world_3d().direct_space_state.intersect_shape(q, 4)
		ok(hits.is_empty() == s[3], "%s: %s" % [s[0], hits.map(func(h: Dictionary) -> String: return str(h.collider))])
	var bay := ShopDay.bay(p, get_world_3d().direct_space_state, [])
	ok(not bay.is_empty() and absf(bay[0].x - p.at(18.8, 0, 0).x) < 0.1, "the first bay is free for the truck: %s" % [bay])
	b._process(0.3)
	ok("SHELF CONTROLLER" in b.readout.text, "the readout says what is on the bench")
	homes.dress.free()
	homes.sky.free()
	city.free()
	_free(g)


## Each page says what the signal really does: which faults call all the time, and which never do.
func _guide() -> void:
	var titles := GuideDetectors.PAGES.map(func(p: Array) -> String: return p[0])
	for t: String in GuideDetectors.COVERS:
		ok(t in titles, "there is a page: %s" % t)
	for k: String in ["loop"] + Sensors.TYPES.keys():
		ok(GuideDetectors.COVERS.values().any(func(l: Array) -> bool: return k in l), "a page covers %s" % k)
	var all := GuideDetectors.with(Guide.PAGES)
	ok(all.size() == Guide.PAGES.size() + GuideDetectors.PAGES.size(), "the pages are in the guide")
	for p: Array in GuideDetectors.PAGES:
		ok("{" not in Keys.fill(p[1]), "%s: every key has a name" % p[0])
	for kind: String in Sensors.SEES:
		var s: SignalSite = null
		for q in signals.sites:
			if q.sees == kind and not q.ctl.detectors.is_empty():
				s = q
				break
		ok(s != null, "a signal with: %s" % kind)
		if s == null:
			continue
		var d: Dictionary = s.ctl.detectors[0]
		var says := func(seen: bool) -> bool:
			d.seen = seen
			Sensors.filter(s)
			return d.on
		ok(says.call(true) and not says.call(false), "%s: a good one follows the cars" % kind)
		if d.sensor >= 0:
			for f: Array in [["dead", true], ["dirty", true], ["aim", false], ["zones", false]]:
				s.sensors[d.sensor].bad = f[0]
				ok(says.call(not f[1]) == f[1], "%s, %s: %s" % [kind, f[0], "calls all the time" if f[1] else "never calls"])
			s.sensors[d.sensor].bad = ""
		else:
			d.open_loop = true
			ok(says.call(false), "a broken loop calls all the time")
			d.erase("open_loop")
		if kind == "puck":
			d.flat = true
			ok(not says.call(true), "a flat battery never calls")
			d.erase("flat")
		var card: Dictionary = s.cab.cards[s.card_of(0)]
		card.bad = {"dead": true}
		ok(not says.call(true), "%s: a dead card never calls" % kind)
		card.bad = {}
		d.erase("seen")
