extends "res://scripts/tests/job_test.gd"
## The signal trade with the hardware of the Southwest, on a map that asks for it:
##   node tools/world/build.mjs southwest_test
##   godot --headless --path game res://scenes/swsignal_test.tscn -- --test [--map=southwest_test]
## Every kind of call there can be is found and mended as in job_test, the monitor sees what it should, the battery backup
## does what it says, everything in the cabinet and on the street can be pointed at, and nothing goes by its name on the
## other map. With --cost it only counts what a signal costs to draw, on whichever map.

var signals := Signals.new()


func _ready() -> void:
	if not GameState.args.has("map"):
		GameState.map_id = "southwest_test"
	var map := Maps.find(GameState.map_id)
	if map.is_empty() or not FileAccess.file_exists(map.dir.path_join("world.json")):
		print("FAIL  the map is not built: node tools/world/build.mjs southwest_test")
		get_tree().quit(1)
		return
	var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map.dir.path_join("world.json")))
	for i in net.rail.crossings.size() if net.get("rail") else 0:
		Signals._tie(net, i)
	for d: Dictionary in net.signals:
		signals.sites.append(SignalSite.new(d, 36000.0))
	if GameState.args.has("cost"):
		_cost()
		get_tree().quit()
		return
	ok(SignalGear.west(), "the map asks for this set")
	# What the small map has no signal for gets a made-up one.
	var real := signals.sites.duplicate()
	for kind: String in Jobs.kinds():
		if not signals.sites.any(func(s: SignalSite) -> bool: return Jobs.suits(kind, s)):
			var made := MadeUp.site(kind, real, 36000.0)
			ok(made != null and Jobs.suits(kind, made), "a signal can be made up for " + kind)
			if made:
				signals.sites.append(made)
				print("made up for ", kind)
	ok(signals.sites.all(func(s: SignalSite) -> bool: return s.d.style == "west" and s.d.cabinet.kind == "rack_west" and s.cab.unit_kind == "rack"), "every signal has it")
	Kit.PARTS = SignalGear.parts(Kit.PARTS)
	Kit.reset()
	_street_side()
	_words()
	_kinds()
	_monitor()
	_backup()
	_two_players()
	_saved()
	_bench()
	_lessons(real)
	_cards()
	await _pointed()
	print("swsignal: %d checks, %d failed" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _kinds() -> void:
	var jobs := Jobs.new()
	jobs.setup(signals)
	jobs._rng.seed = 5
	var none: Array[String] = []
	for kind: String in Jobs.kinds():
		var list := signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s))
		if list.is_empty():
			none.append(kind)
			continue
		for s: SignalSite in list.slice(0, 4):
			# These few signals have every kind in turn, and the monitor keeps no more than sixty faults.
			s.cab.m_log.clear()
			_run(s, 900)
			ok(s.cab.healthy(), "%s: %s healthy before" % [kind, s.d.name])
			Kit.reset()
			jobs.active = {}
			# In sight, a relay goes when both its channels have red. Elsewhere it may be one of them that is missed.
			s.awake = kind == "relay_open"
			jobs.take(jobs.make(kind, s))
			s.awake = false
			_run(s, 2400)
			var j := jobs.active
			ok(_shows(kind, s) and (kind != "bbs" or not s.cab.bbs_good() and s.cab.healthy()), "%s shows at %s (%s %s)" % [kind, s.d.name, s.cab.fault, s.cab.mode])
			ok(not (jobs.mended(j) and s.dead_lamps().is_empty() and Jobs._parts_good(s.cab)), "%s is not done before it is mended" % kind)
			if kind == "bbs":
				s.cab.bbs.bad = {}
			else:
				_mend(kind, s, j)
			if s.cab.m_state == Cabinet.M_FAULT:
				s.cab.reset()
			_run(s, 1500)
			ok(jobs.mended(j) and s.cab.healthy() and s.dead_lamps().is_empty() and _switches(s) and s.cab.bbs_good(), "%s mended at %s: %s %s" % [kind, s.d.name, s.cab.fault, s.ctl.audit()])
			jobs.heal(s)
			_run(s, 900)
			ok(s.cab.healthy(), "%s healed at %s" % [kind, s.d.name])
	ok(none.is_empty(), "every kind of call can be had here: %s" % [none])


## Each channel that is in use, with its red gone and then with a green that stays on.
func _monitor() -> void:
	var s: SignalSite = signals.sites[0]
	for q in signals.sites:
		if q.d.heads.size() > s.d.heads.size():
			s = q
	var c := s.cab
	for ph in range(1, 9):
		if not s.ctl.prog.in_use[ph]:
			continue
		c.ls[ph].bad = {"R": "open"}
		_run(s, 2400)
		ok(c.mode == Cabinet.FLASH and c.fault == "RED FAIL" and ph in c.fault_ch, "no red on channel %d: %s %s" % [ph, c.fault, c.fault_ch])
		c.ls[ph].bad = {}
		c.reset()
		_run(s, 900)
		ok(c.healthy(), "and it runs again after RESET")
		c.ls[ph].bad = {"G": "short"}
		_run(s, 2400)
		ok(c.mode == Cabinet.FLASH and c.fault != "" and ph in c.fault_ch, "a green that stays on at channel %d: %s %s" % [ph, c.fault, c.fault_ch])
		c.reset()
		_run(s, 900)
		ok(c.mode == Cabinet.FLASH, "RESET does not hold while the switch pack is bad")
		c.ls[ph].bad = {}
		c.reset()
		_run(s, 900)
		ok(c.healthy(), "a new switch pack at channel %d" % ph)
	c.mmu.card = false
	_run(s, 100)
	ok(c.mode == Cabinet.FLASH, "without its program card it flashes")
	c.mmu.card = true
	c.reset()
	_run(s, 900)
	ok(c.healthy(), "and with it it runs")


func _backup() -> void:
	var with := signals.sites.filter(func(q: SignalSite) -> bool: return q.d.cabinet.bbs)
	ok(not with.is_empty() and with.size() < signals.sites.size(), "%d of %d signals have batteries" % [with.size(), signals.sites.size()])
	for s: SignalSite in signals.sites:
		var c := s.cab
		ok(c.battery.is_empty() != s.d.cabinet.bbs, "%s: batteries where there is a cabinet for them" % s.d.name)
		c.utility = false
		_run(s, 300)
		ok(c.source() == ("battery" if s.d.cabinet.bbs else "") and (c.mode != Cabinet.DARK) == s.d.cabinet.bbs, "%s with the power out: %s" % [s.d.name, c.source()])
		if s.d.cabinet.bbs:
			ok(c.battery.cap >= 7200.0, "good for two hours")
			for how: String in ["dead", "out", "bypass"]:
				c.bbs = {"in": how != "out", "bad": {"dead": true} if how == "dead" else {}}
				c.bypass = how == "bypass"
				_run(s, 300)
				ok(c.mode == Cabinet.DARK and c.source() == "", "%s: dark when the batteries are %s" % [s.d.name, how])
			c.bbs = {"in": true, "bad": {}}
			c.bypass = false
			ok(absf(c.read("string") - 48.0) < 9.0, "%.1f V on the string" % c.read("string"))
			c.bbs.bad = {"dead": true}
			ok(c.read("string") < 36.0, "and %.1f V when one is dead" % c.read("string"))
			c.bbs.bad = {}
			ok(absf(c.read("service")) < 2.0, "nothing at the meter")
		c.utility = true
		_run(s, 300)
		if c.m_state == Cabinet.M_FAULT:
			c.reset()
		_run(s, 1500)
		ok(c.healthy() and c.read("service") > 100.0, "%s runs again: %s" % [s.d.name, c.fault])


## One player changes the batteries while another looks on: the other's copy says the same at each step.
func _two_players() -> void:
	for s: SignalSite in signals.sites.filter(func(q: SignalSite) -> bool: return q.d.cabinet.bbs).slice(0, 3):
		var c := s.cab
		var other := SignalSite.new(s.d, 36000.0)
		var o := other.cab
		var seen := Cabinet3D.new(other)
		add_child(seen)
		for step: String in ["dead", "open", "bypass", "out", "new", "normal", "shut", "power out"]:
			match step:
				"dead": c.bbs.bad = {"dead": true}
				"open", "shut": c.bbs_open = step == "open"
				"bypass", "normal": c.bypass = step == "bypass"
				"out": c.bbs = {"in": false, "bad": {}}
				"new": c.bbs = {"in": true, "bad": {}}
				"power out": c.utility = false
			_run(s, 300)
			var st: Dictionary = bytes_to_var(var_to_bytes(Share.site(s)))
			Fit.why = ""
			ok(Fit.site(other, st), "batteries, %s: the other player's game takes it: %s" % [step, Fit.why])
			Share.into_site(other, st)
			ok(o.bbs == c.bbs and o.bypass == c.bypass and o.bbs_open == c.bbs_open and o.bbs_good() == c.bbs_good() and o.source() == c.source() and o.mode == c.mode and absf(o.read("string") - c.read("string")) < 1.0,
				"batteries, %s: both see the same: %s %s, %.1f and %.1f V" % [step, o.source(), c.source(), o.read("string"), c.read("string")])
			seen._process(1.0)
			ok((seen._b_in != null or not o.bbs_open) and seen._b_shown == o.bbs_open and (seen._b_in == null or seen._b_in.get_meta("batteries").visible == o.bbs.in), "batteries, %s: and the other player sees it" % step)
		seen.free()
		c.utility = true
		_run(s, 1500)
		ok(c.healthy(), "%s runs again" % s.d.name)


## The bench in the shop, wired like the signals of this map. It passes over what the map has no signal for.
func _bench() -> void:
	for less: Array in [[], ["bullet", "hybrid", "thermal"], ["bullet", "hybrid", "thermal", "radar", "puck"]]:
		var list := Signals.new()
		list.sites.assign(signals.sites.filter(func(s: SignalSite) -> bool: return s.sees not in less))
		var b := TestBench.make(self, list, Vector3.ZERO)
		b.console(Vector3(-1.4, 1.0, 0.2))
		var can := range(TestBench.SETUPS.size()).filter(func(i: int) -> bool: return TestBench.pattern(list, i) != null)
		ok(0 in can and b.wire(0), "the bench can be wired for loops")
		var seen := {}
		for i in TestBench.SETUPS.size() + 1:
			seen[b.setup_n] = true
			ok(b.site.cab.healthy() and b.site.cab.unit_kind == "rack" and b.site.sees in TestBench.SETUPS[b.setup_n][2], "%s: it runs by itself: %s" % [TestBench.called(b.setup_n), b.site.cab.fault])
			ok(not b.readout.text.contains("SHELF") and b.readout.text.contains(TestBench.called(b.setup_n).to_upper()), "and says what it is: %s" % b.readout.text)
			b.rewire()
		ok(seen.size() == can.size(), "without %s the bench comes round to all it can be wired for: %s of %s" % [less, seen.keys(), can])
		Kit.carried.assign([{"type": "bbs", "new": false, "bad": {"dead": true}}, {"type": "bbs", "new": true, "bad": {}}])
		b.lamps()
		ok(not Kit.carried[0].tested and Kit.carried[1].tested and TestBench.verdict(Kit.carried[0]) != "faulty", "the leads tell a dead battery set from a good one")
		b.free()
		list.free()
	Kit.reset()


## Only lessons that can be had in this city are offered, by the names its hardware has.
func _lessons(real: Array) -> void:
	var l := Coach.here(real)
	ok(l.has("backup") and l.size() > 8, "%d lessons here, one about the batteries" % l.size())
	for id: String in Coach.all():
		var kind: String = Coach.all()[id][2]
		ok(Jobs.all_kinds().has(kind) and l.has(id) == real.any(func(s: SignalSite) -> bool: return Coach.fits(id, kind, s)), "lesson %s is offered where there is a signal for it" % id)
		ok(not (Coach.all()[id][0] + Coach.all()[id][1]).to_lower().contains("load switch"), "lesson %s says switch pack" % id)
	ok(l.has("preempt") == real.any(func(s: SignalSite) -> bool: return s.d.has("rail")), "none about a railroad without one")


## Every detector has a card and a light, however many there are.
func _cards() -> void:
	for s: SignalSite in signals.sites:
		var seen := {}
		for q: Array in s.card_lights:
			for i in q:
				seen[i] = true
		for i in s.ctl.detectors.size():
			ok(seen.has(i), "%s: detector %d has a light" % [s.d.name, i])
			ok(s.card_of(i) >= 1 and s.card_of(i) <= s.cards_n(), "%s: detector %d has a card" % [s.d.name, i])
		if s.sees == "loop":
			for i in s.ctl.detectors.size():
				ok(i in s.card_lights[s.light_of(i) - 1] and (s.light_of(i) - 1) / 2 + 1 == s.card_of(i), "%s: loop %d is on its own card" % [s.d.name, i])


func _street_side() -> void:
	for s: SignalSite in signals.sites:
		ok(s.lamps.size() + s.d.peds.size() <= SiteView.MAX, "%s has %d lights, more than the shader has room for" % [s.d.name, s.lamps.size() + s.d.peds.size()])
		for pj in s.d.peds.size():
			if s.d.peds[pj].get("button", false):
				var b := s.button(pj)
				ok(b.kind in PushButtons.SPEAKS or PushButtons.crowded(s.d, pj), "%s: button %d speaks" % [s.d.name, pj])
				ok(is_equal_approx(b.up, 1.02), "%s: button %d is 3 ft 4 in up" % [s.d.name, pj])
		for a: Dictionary in s.d.approaches:
			var mine: Array = s.d.heads.filter(func(q: Dictionary) -> bool: return int(q.get("leg", -1)) == int(a.leg))
			if a.get("left", "") == "protected":
				ok(mine.filter(func(q: Dictionary) -> bool: return int(q.phase) == int(a.leftPhase)).size() >= 2, "%s %s: two arrows at least for the left turn" % [s.d.name, a.bound])
			# On the stem of a T the arrows run on the phase of the left turn, so it is the movement that counts.
			ok(mine.filter(func(q: Dictionary) -> bool: return int(q.phase) == int(a.phase) or int(q.get("thru", -1)) == int(a.phase)).size() >= 2, "%s %s: two faces at least" % [s.d.name, a.bound])


## Every kind of call on the list comes back from a save, those that only this hardware has as well.
func _saved() -> void:
	var jobs := Jobs.new()
	jobs.setup(signals)
	var k := Keeper.new()
	k.game = Game.new()
	k.game.signals = signals
	var tried := {}
	for kind: String in Jobs.kinds():
		# A made-up signal has the number of the one it was made from, and a save knows them by that.
		var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits(kind, q) and not q.d.name.ends_with("(made up)"))
		if list.is_empty():
			continue
		tried[kind] = true
		var s: SignalSite = list[0]
		var j := jobs.make(kind, s)
		var back := k.unpack_job(jobs, JSON.parse_string(JSON.stringify(Keeper.pack_job(j, true))))
		ok(back.get("kind") == kind and back.get("site") == s and back.get("text") == j.text and back.get("pay") == float(j.pay), "a call of kind %s is still there after a save" % kind)
	ok(tried.has_all(SignalGear.KINDS.keys()), "those of this hardware alone were among them: %d kinds" % tried.size())
	k.game.signals = null
	k.game.free()
	k.free()
	jobs.free()


## No word of the other map's hardware is left, on a part, in the guide or in what gave a fault away.
func _words() -> void:
	var said: Array[String] = []
	for k: String in Kit.PARTS:
		said.append(str(Kit.PARTS[k][0]))
	for p: Array in SignalGear.pages(GuideDetectors.with(Guide.PAGES)):
		said.append(p[0])
		said.append(p[1])
	for k: String in Jobs.kinds():
		said.append(Jobs.cause(k))
		said.append(SignalGear.tell(k))
		ok(Dispatcher.SIGNAL_CALLS.has(k), "the desk has a line for " + k)
	for t in said:
		for w: String in ["load switch", "malfunction", "handhole", "detector rack", "contactor", "on the door", "2070"]:
			ok(w not in t.to_lower(), "\"%s\" is not what it is called here: %s" % [w, t.left(90)])
	ok(Kit.PARTS.has("bbs") and Kit.stock.has("bbs"), "the truck carries batteries")


## The cabinet and the street hardware as they stand, with a ray from where a person could be to everything there is.
func _pointed() -> void:
	for sees: String in ["loop", "bullet", "radar", "hybrid", "thermal", "fisheye", "puck"]:
		var list := signals.sites.filter(func(q: SignalSite) -> bool: return q.sees == sees)
		list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return int(a.d.cabinet.bbs) * 2 + int(not a.rail.is_empty()) > int(b.d.cabinet.bbs) * 2 + int(not b.rail.is_empty()))
		if not list.is_empty():
			await _point_at(list[0])
	for s in signals.sites:
		if not s.rail.is_empty():
			await _point_at(s)
			break


func _point_at(s: SignalSite) -> void:
	var c := Cabinet3D.new(s)
	add_child(c)
	c.set_open(true, true)
	if s.d.cabinet.bbs:
		c.open_backup(true, true)
	for i in 4:
		await get_tree().physics_frame
	var want := ["supply", "fl0", "breaker:main", "breaker:signal", "breaker:aux", "contactor", "surge", "terms", "det1", "walks", "sw:CONTROLLER", "sw:STOP TIME", "sw:SIGNALS", "service"]
	for i in range(1, 17):
		want.append("ls%d" % i)
	for i in range(1, 7):
		want.append("ftr%d" % i)
	if s.d.cabinet.bbs:
		want.append_array(["bbs", "bbs_unit", "bypass"])
	if not s.evp.is_empty():
		want.append("evp")
	if not s.rail.is_empty():
		want.append("rail")
	for k: String in want:
		ok(c.uses.has(k), "%s has %s" % [s.d.name, k])
	var space := (c as Node3D).get_world_3d().direct_space_state
	for k: String in c.uses:
		var u: Usable = c.uses[k]
		if not is_instance_valid(u) or u.is_queued_for_deletion() or u.collision_layer == 0:
			continue
		# Doors that stand open are out of the way.
		if k in ["door", "police", "bbs_door", "battery"]:
			continue
		var from: Node3D = c if k != "service" else u
		var hit := false
		for q: Vector3 in [Vector3(0, 1.62, 1.1), Vector3(0, 0.95, 1.1), Vector3(0.45, 1.62, 1.1), Vector3(-0.45, 1.62, 1.1), Vector3(0.45, 0.95, 1.0), Vector3(-0.45, 0.95, 1.0), Vector3(-0.8, 1.3, 1.2), Vector3(0.8, 1.3, 1.2)]:
			var eye := from.global_position + from.global_basis.x * q.x - from.global_basis.z * q.z
			eye.y = c.global_position.y - 0.12 + q.y
			var ray := PhysicsRayQueryParameters3D.create(eye, eye + (u.global_position - eye) * 1.05, Usable.LAYER)
			ray.collide_with_areas = true
			var r := space.intersect_ray(ray)
			if not r.is_empty() and r.collider == u:
				hit = true
				break
		ok(hit, "%s: %s (%s) can be pointed at" % [s.d.name, k, Usable.say(u.label)])
	c.queue_free()
	await get_tree().process_frame


## Triangles, surfaces and nodes of a signal: the street side, and its cabinet shut and open.
func _cost() -> void:
	Mats.setup()
	var by := {}
	for s in signals.sites.slice(0, 60) if signals.sites.size() > 60 else signals.sites:
		var v := SiteView.new(s)
		add_child(v)
		v.complete()
		var c := Cabinet3D.new(s)
		add_child(c)
		var row := _count(v) + _count(c)
		c.set_open(true, true)
		if c._b_door:
			c.open_backup(true, true)
		row += _count(c)
		v.free()
		c.free()
		if not by.has(s.d.style):
			by[s.d.style] = []
		by[s.d.style].append([row, s.approaches.size(), s.d.heads.size(), s.d.poles.size()])
	for k: String in by:
		var all: Array = by[k]
		var sum := [0, 0, 0, 0, 0, 0, 0, 0, 0]
		for q: Array in all:
			for i in 6:
				sum[i] += q[0][i]
			for i in 3:
				sum[6 + i] += q[i + 1]
		print("%s, %d signals, on average: street %d triangles in %d surfaces; cabinet shut %d in %d, open %d in %d; %.1f approaches, %.1f heads, %.1f poles; most in the street %d in %d" % ([k, all.size()] + sum.slice(0, 6).map(func(x: int) -> int: return x / all.size()) + sum.slice(6).map(func(x: int) -> float: return float(x) / all.size()) + [all.map(func(q: Array) -> int: return q[0][0]).max(), all.map(func(q: Array) -> int: return q[0][1]).max()]))


func _count(root: Node) -> Array:
	var tris := 0
	var draws := 0
	for m: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if m is MeshInstance3D and m.mesh:
			draws += m.mesh.get_surface_count()
			tris += m.mesh.get_faces().size() / 3
		elif m is Label3D:
			draws += 1
			tris += 2 * (m as Label3D).text.length()
	return [tris, draws]
