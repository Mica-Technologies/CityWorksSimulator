extends Node
## The pedestrian hybrid beacon by the book (MUTCD, 11th Edition, Chapter 4J): what drivers and walkers see from the button on,
## what the monitor catches, and what is left when it flashes or the power is out.
##   godot --headless --path game res://scenes/hybrid_test.tscn -- --test

var checks := 0
var fails := 0
var seen := 0                        # beacons watched in traffic, to the end


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	_round()
	_monitor()
	_outages()
	_in_step()
	_jobs()
	_maps()
	await _streets()
	check(seen > 0, "it was seen in traffic")
	print("hybrid: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## One across a street with two lanes each way, 16.8 m from curb to curb.
static func made() -> Dictionary:
	var d := {"id": 6001, "node": -6001, "bikes": [], "stages": [], "p": [0, 0, 0], "name": "Test", "district": "suburb", "style": "galvanized", "era": 0.8, "coordinated": false,
		"hybrid": {"flash": 5.0, "dark": 10.0, "buffer": 2.0, "lead": 0.0},
		"phases": {"2": {"kind": "thru", "leg": 0, "mph": 35, "v85": 42, "width": 0, "yellow": 4.1, "red": 1.0, "minGreen": 7, "passage": 2, "max1": 30, "recall": "none"},
			"4": {"kind": "walk", "leg": 1, "mph": 0, "v85": 0, "width": 0, "yellow": 3.0, "red": 1.0, "minGreen": 7, "passage": 2, "max1": 30, "recall": "none", "walk": 7, "fdw": 16}},
		"approaches": [], "crosswalks": [{"leg": 0, "phase": 4, "a": [8.4, 0, 0], "b": [-8.4, 0, 0], "w": 3, "wide": 3, "len": 16.8, "walk": 7, "fdw": 16}],
		"poles": [], "heads": [], "peds": [], "spans": [], "cabinet": {"p": [11, 0, 4], "face": [1, 0], "corner": 0, "kind": "nema_m", "bbs": false}, "detection": {"kind": "loop", "shape": "round", "make": 0, "scars": false}}
	for i in 2:
		var g := 1.0 if i == 0 else -1.0
		d.approaches.append({"leg": i, "phase": 2, "leftPhase": 0, "left": "none", "heading": [0, -g], "stop": [0, 0, g * 14.0], "mph": 35, "street": "Test Street", "bound": "northbound", "lanes": [], "detectors": [], "moves": "T", "thru": true, "stem": ""})
		d.poles.append({"p": [-g * 10.0, 0, -g * 2.4], "kind": "mast", "corner": null, "arms": [{"dir": [g, 0], "len": 9.0, "y": 6.0, "phase": 2, "street": "Test Street", "sign": null}], "extras": [], "h": 7.4})
		for o: float in [1.7, 5.0]:
			d.heads.append({"o": o, "type": "hybrid", "phase": 2, "thru": 2, "leg": i, "h": [0, -g], "mount": "arm", "pole": i, "arm": 0, "u": 10.0 - o})
		d.peds.append({"phase": 4, "pole": i, "face": [g, 0], "leg": 0, "button": true})
	return d


func _new(d := {}) -> SignalSite:
	var s := SignalSite.new(made() if d.is_empty() else d, 36000.0)
	s.cab.battery = {}
	s.ctl.power_up()
	_run(s, 60.0)
	return s


func _run(s: SignalSite, secs: float) -> void:
	for i in roundi(secs * 10.0):
		s.tick()


## What is lit out there now, for a driver's two faces and the people: "RR", "R.", ".R", "Y", "" and "hand", "walk", "".
func _lit(s: SignalSite) -> Array:
	var f: Array = s.head_lamps[0].map(func(i: int) -> bool: return s.lit(i))
	for l: Array in s.head_lamps:
		check(l.map(func(i: int) -> bool: return s.lit(i)) == f, "all faces show the same")
	var p: Array = s.ped_lamps[0].map(func(i: int) -> bool: return s.lit(i))
	return [("R" if f[0] else ".") + ("R" if f[1] else ".") + ("Y" if f[2] else "."), "walk" if p[1] else ("hand" if p[0] else "")]


func _round() -> void:
	var s := _new()
	check(s.cab.mode == Cabinet.NORMAL and s.ctl.state == Controller.RUN and s.cab.fault == "", "it runs: %s %s" % [s.cab.mode, s.cab.fault])
	check(s.ctl.audit().is_empty(), "its timing is by the book: %s" % [s.ctl.audit()])
	for i in 3000:
		s.tick()
		if _lit(s) != ["...", "hand"] or s.aspect(s.approaches[0]) != "":
			check(false, "it is dark as long as nobody presses, and people see the hand: %s" % [_lit(s)])
			break
	s.press_button(0)
	var list := []                       # [what drivers see, what the lamps are, what people see, seconds]
	for i in 900:
		s.tick()
		var now := [s.aspect(s.approaches[0]), _lit(s)]
		if list.is_empty() or list[-1][0] != now[0]:
			list.append([now[0], 0, {}, {}])
		list[-1][1] += 1
		list[-1][2][now[1][0]] = list[-1][2].get(now[1][0], 0) + 1
		list[-1][3][now[1][1]] = list[-1][3].get(now[1][1], 0) + 1
		if s.ctl.hy == Hybrid.WALK:
			check(s.may_walk(4) and now[1] == ["RR.", "walk"], "beside the walk both reds are steady: %s" % [now])
		else:
			check(not s.may_walk(4), "and there is no walk without them")
	if list[0][0] == "":
		list.pop_front()
	print("a round: ", list)
	check(list.map(func(q: Array) -> String: return q[0]) == ["FYB", "Y", "R", "FR", ""], "flashing yellow, yellow, red, red in turn, dark")
	if list.size() != 5:
		return
	check(absi(list[0][1] - 50) < 9 and list[0][2].has("..Y") and list[0][2].has("..."), "the yellow flashes for five seconds")
	check(absi(list[1][1] - 41) < 9 and list[1][2].size() == 1, "then it is steady as long as for a green light on such a street")
	check(absi(list[2][1] - 80) < 3 and list[2][2].keys() == ["RR."] and list[2][3].keys() == ["hand", "walk"], "both reds: a second before the walk, and as long as it")
	check(absi(list[3][1] - 180) < 9 and list[3][2].keys().all(func(k: String) -> bool: return k in ["R..", ".R."]) and list[3][2].size() == 2, "the reds take turns, and one of them is always lit")
	check(absi(int(list[3][2].get("R..", 0)) - int(list[3][2].get(".R.", 0))) < 8, "each for half of the time")
	check(list[3][3].has("hand") and list[3][3].has(""), "meanwhile the hand flashes, and holds steady at the end")
	check(list[4][2].keys() == ["..."] and list[4][3].keys() == ["hand"], "and it is dark again")
	# Pressed again at once: first it is dark for as long as it has to be.
	s = _new()
	s.press_button(0)
	while s.ctl.hy != Hybrid.CLEAR:
		s.tick()
	s.press_button(1)
	while s.ctl.hy != Hybrid.DARK:
		s.tick()
	var dark := 0
	while s.ctl.hy == Hybrid.DARK and dark < 500:
		s.tick()
		dark += 1
	check(absi(dark - 100) < 3, "who comes too late gets a round of their own after ten seconds of dark: %d" % dark)
	var n := s.ctl.countdown(4)
	while s.ctl.hy != Hybrid.CLEAR:
		s.tick()
	check(n == -1 and s.ctl.countdown(4) == 16 and s.count_shown(0) == 16, "the countdown begins with the hand's first flash: %d, %d" % [s.ctl.countdown(4), s.count_shown(0)])


func _until(s: SignalSite, at: int) -> void:
	s.press_button(0)
	for i in 1200:
		if s.ctl.hy == at:
			return
		s.tick()
	check(false, "it gets as far as %s" % Hybrid.NAMES[at])


func _monitor() -> void:
	# [what is wrong, what it says]
	for q: Array in [
			[func(c: Cabinet) -> void: c.ls[2].bad = {"R": "open"}, "RED FAIL"],
			[func(c: Cabinet) -> void: c.ls[6].bad = {"R": "open"}, "RED FAIL"],
			[func(c: Cabinet) -> void: c.ls[6].in = false, "RED FAIL"],
			[func(c: Cabinet) -> void: c.ls[2].bad = {"Y": "short"}, "DUAL IND"],
			[func(c: Cabinet) -> void: c.ls[10].bad = {"R": "short"}, "DUAL IND"],
			[func(c: Cabinet) -> void: c.ctl.prog.yellow[2] = 2.0, "SHORT YELLOW"]]:
		var s := _new()
		q[0].call(s.cab)
		s.press_button(0)
		_run(s, 30.0)
		check(s.cab.m_state == Cabinet.M_FAULT and s.cab.fault in [q[1], "CONFLICT"], "the monitor catches it: %s, and says %s" % [q[1], s.cab.fault])
		check(s.cab.mode == Cabinet.FLASH and s.aspect(s.approaches[0]) == "FYB" and not s.may_walk(4), "and it flashes yellow, with no walk: %s" % s.aspect(s.approaches[0]))
	var s := _new()
	for i in 5:
		s.press_button(0)
		_run(s, 70.0)
	check(s.cab.m_log.is_empty() and s.cab.mode == Cabinet.NORMAL, "a good one never trips: %s" % [s.cab.m_log])


func _outages() -> void:
	var s := _new()
	_until(s, Hybrid.WALK)
	s.cab.sw.flash = true
	var seen := {}
	for i in 100:
		s.tick()
		seen[_lit(s)] = true
	check(seen.size() == 2 and seen.has(["..Y", ""]) and seen.has(["...", ""]), "by the switch it flashes yellow, and the walk signals are dark: %s" % [seen.keys()])
	s.cab.sw.flash = false
	_run(s, 20.0)
	check(_lit(s) == ["...", "hand"] and s.cab.mode == Cabinet.NORMAL, "and goes back to dark")
	s.cab.utility = false
	_run(s, 5.0)
	check(_lit(s) == ["...", ""] and s.aspect(s.approaches[0]) == "", "without power all of it is dark, which drivers can't tell from any other time")
	s.press_button(0)
	_run(s, 30.0)
	check(not s.may_walk(4), "nobody gets a walk")
	s.cab.utility = true
	_run(s, 60.0)
	check(_lit(s) == ["...", "hand"], "it comes back by itself: %s" % [_lit(s)])
	s.press_button(0)
	_run(s, 14.0)
	check(s.may_walk(4), "and does its work")


## Every call there can be about one: it shows, a round proves the repair, and another computer or a save has the same.
func _jobs() -> void:
	var signals := Signals.new()
	var jobs := Jobs.new()
	jobs.setup(signals)
	for kind: String in Jobs.kinds():
		var s := _new()
		if not Jobs.suits(kind, s):
			# Bulbs don't go dark in part, and this one may have them.
			check(not HybridJobs.KINDS.has(kind) or kind == "led_part" and not LampKind.can_fade(s), "%s can be had" % kind)
			continue
		check(HybridJobs.KINDS.has(kind), "%s has words of its own" % kind)
		s.awake = true
		var j := jobs.make(kind, s)
		check(j.title == HybridJobs.KINDS[kind][0] and j.text in HybridJobs.KINDS[kind][1], "%s: they are used" % kind)
		jobs.active = j
		jobs.inject(j)
		_run(s, 30.0)
		check(not (jobs.mended(j) and s.dead_lamps().is_empty()), "%s is something wrong" % kind)
		var see := s.aspect(s.approaches[0])
		check(see == ("FYB" if kind in ["ls_open", "police_flash", "controller_dead"] else see), "%s: it flashes: %s" % [kind, see])
		if kind == "ls_open":
			check(s.cab.fault == "RED FAIL" and s.cab.fault_ch == [j.info.phase], "one red out is told by its channel: %s %s" % [s.cab.fault, s.cab.fault_ch])
		if kind == "police_off":
			check(_lit(s) == ["...", ""], "drivers can't tell, but the hand is dark as well")
		if kind == "button_stuck":
			var n := s.ctl.hy_n
			_run(s, 150.0)
			check(s.ctl.hy_n >= n + 2, "it stops the cars for nobody")
		if kind == "button_dead":
			var n := s.ctl.hy_n
			s.press_button(s.stuck_button.keys()[0])
			_run(s, 40.0)
			check(s.ctl.hy_n == n, "a press brings nothing")
		var other := SignalSite.new(s.d, 36000.0)
		Share.into_site(other, bytes_to_var(var_to_bytes(Share.site(s))))
		var apart := 0
		for i in 900:
			s.tick()
			other.tick()
			apart += int(s.cab.mode != other.cab.mode or s.cab.lamp != other.cab.lamp or s.ctl.hy != other.ctl.hy)
		check(apart == 0, "%s: the same on another computer: %d" % [kind, apart])
		jobs.heal(s)
		_run(s, 30.0)
		check(jobs.mended(j) and s.cab.healthy(), "%s: put right" % kind)
		check(not j.info.has("proved"), "%s: at rest nobody has seen it work" % kind)
		s.press_button(0)
		for i in 900:
			s.tick()
			HybridJobs.watch(j)
		check(j.info.has("proved"), "%s: a round shows that it does" % kind)
		jobs.active = {}
	jobs.free()
	signals.free()


## What looks for the junction of a signal finds the street of a beacon, which has none.
func _where(signals: Signals, traffic: Traffic, what: String) -> void:
	var net: Dictionary = traffic.net
	var storms := Storms.new()
	for s in signals.sites:
		if not Hybrid.is_one(s.d):
			continue
		var on: Dictionary = net.edges[int(net.midblock.filter(func(q: Dictionary) -> bool: return int(q.id) == int(s.d.crossing))[0].e)]
		for a: Dictionary in s.approaches:
			check(s.street(net, a) == on, "%s, %s: the street it stands on" % [what, s.d.name])
		check(storms.cars_a_day(net, s) > 0.0, "%s, %s: cars go by" % [what, s.d.name])
		var o := Officer.at(traffic, s)
		for i in s.approaches.size():
			check(o.name_of(i).begins_with(str(on.name)), "%s, %s: an officer has a name for each way" % [what, s.d.name])
	storms.free()


func _in_step() -> void:
	var s := _new()
	s.ctl.prog.patterns = [{"cycle": 100.0, "splits": [], "offset": 30.0}]
	s.ctl.prog.mode = "MANUAL"
	s.ctl.prog.manual_pattern = 1
	s.ctl.prog.hybrid.lead = 12.0
	_run(s, 6.0)
	for wait: float in [3.0, 47.0, 71.0]:
		_run(s, wait)
		s.press_button(0)
		while s.ctl.hy != Hybrid.YELLOW:
			s.tick()
		var at := fposmod(s.ctl.now() - 30.0, 100.0)
		check(at > 11.5 and at < 16.5, "in step with its neighbors its yellow comes after their cars: %.1f" % at)
	# And beside one that does so itself, and is only looked at.
	var other := s
	s = _new()
	s.ctl.mate = other.ctl
	s.ctl.prog.hybrid.lead = 25.0
	for wait: float in [3.0, 41.0, 77.0]:
		for i in roundi(wait * 10.0):
			s.tick()
			other.tick()
		s.press_button(0)
		while s.ctl.hy != Hybrid.YELLOW:
			s.tick()
			other.tick()
		var at := fposmod(other.ctl.now() - 30.0, 100.0)
		check(at > 24.5 and at < 40.5, "it waits until the cars of the signal next door are by: %.1f" % at)


## Every one in the maps that are here.
## The ones of this map in the traffic of the afternoon, two of them or `--all`: nobody drives over the line at steady reds, or at the reds
## in turn without a stop, nobody is hit, and everybody gets over.
func _streets() -> void:
	var world := World.new()
	var signals := Signals.new()
	var traffic := Traffic.new()
	var crossings := Crossings.new()
	var peds := Pedestrians.new()
	add_child(world)
	world.setup(Maps.find(GameState.map_id))
	add_child(signals)
	signals.setup(world.net, 16.5 * 3600.0)
	add_child(crossings)
	crossings.setup(world.net, signals)
	add_child(traffic)
	traffic.crossed = crossings.lines()
	traffic.setup(world.net, signals)
	add_child(peds)
	peds.signals = signals
	peds.world = world
	peds.traffic = traffic
	peds.crossings = crossings
	crossings.peds = peds
	for n: Node in [world, signals, crossings, traffic, peds]:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var of := crossings.list.filter(func(w: Crossings.Walk) -> bool: return w.site != null)
	check(not of.is_empty(), "this map has hybrid beacons")
	_where(signals, traffic, GameState.map_id)
	for w: Crossings.Walk in of if GameState.args.has("all") else of.slice(0, 2):
		await _street(w, signals, traffic, crossings, peds)


func _street(w: Crossings.Walk, signals: Signals, traffic: Traffic, crossings: Crossings, peds: Pedestrians) -> void:
	var s := w.site
	var what := "%s, %d" % [w.d.street, w.id]
	peds.clear()
	signals.focus = w.at
	traffic.focus = w.at
	signals.refresh()
	check(s.awake, "%s: it runs when a player is near" % what)
	for q in signals.awake:
		q.catch_up = 0
	crossings.refresh()
	traffic.clear()
	traffic._find_near()
	traffic.populate()
	peds.hour = 16.5
	traffic.hour = 16.5
	peds._rng.seed = int(GameState.args.get("dice", 5))
	traffic._rng.seed = int(GameState.args.get("dice", 5))
	var last := {}                   # car -> where its nose was
	var stops := {}                  # car -> the round in which it last stood at the line
	var ran := []
	var rolled := []
	var after := 0
	var flowed := 0
	var crossed := {}
	var hit := []
	var hard := {}
	var blocked := false
	var waited := 0.0
	var line := 0
	for i in 300 * 15:
		if i % 3 < 2:
			signals.step()
		if i % 375 == 0:
			peds._between(w.at)
		traffic.obstacles = peds.in_road()
		traffic._step()
		peds._process(1.0 / 15.0)
		crossings._process(1.0 / 15.0)
		for p in peds.list:
			if p.post != w:
				continue
			if p.stage == 1:
				waited = maxf(waited, p.t)
			elif p.stage == 2:
				crossed[p.node] = true
				for c in traffic.cars:
					var d := p.node.position - c.pos
					if absf(d.dot(c.dir)) < c.length * 0.5 and absf(d.dot(c.dir.cross(Vector3.UP))) < 0.85 and absf(d.y) < 2.0:
						hit.append(c.v)
		var see := s.aspect({})
		var queue := 0
		for c in traffic.cars:
			if not c.link.is_empty():
				last.erase(c)
				continue
			for q: Array in traffic.lane(c.lane).walks:
				if q[3] != w:
					continue
				if c.v < 0.3 and c.s > q[0] - 4.0 and c.s <= q[0] + 0.6:
					stops[c] = s.ctl.hy_n
				blocked = blocked or c.v < 0.3 and s.may_walk(Hybrid.PEOPLE) and c.s > q[1] and c.s - c.length < q[2]
				if c.v < 0.5 and c.s <= q[1] and c.s > q[0] - 90.0:
					queue += 1
				var over: float = q[0] + 0.6
				if last.has(c) and last[c][0] == c.lane and last[c][1] <= over and c.s > over and not c.beacon:
					if see == "R" and s.ctl.hy == Hybrid.WALK:
						ran.append("%s at %.1f m/s" % [c.kind, c.v])
					elif see == "FR":
						if stops.get(c, -1) == s.ctl.hy_n:
							after += 1
						else:
							rolled.append("%s at %.1f m/s" % [c.kind, c.v])
					else:
						flowed += 1
				last[c] = [c.lane, c.s]
				# Whoever stops for a yellow needs 3 m/s2 at most, as at any signal.
				if c.acc < -6.0 and c.v > 4.0 and c.s < q[0] and c.v * c.v / (2.0 * (q[0] - c.s)) > 3.8 and see != "":
					if not hard.has(c):
						hard[c] = "%s, %.1f m/s, %.1f m from the line, %s for %.1f s, %d in the road" % [c.kind, c.v, q[0] - c.s, see, s.ctl.hy_t, w.over.size()]
		line = maxi(line, queue)
		if i % 600 == 0:
			await get_tree().process_frame
	print("  %s: %d rounds; %d people over, longest wait %.0f s; %d cars at the reds in turn, %d otherwise; at most %d waiting%s" % [what, s.ctl.hy_n, crossed.size(), waited, after, flowed, line, "; a car stood in their way" if blocked else ""])
	check(ran.is_empty(), "%s: nobody drives at the steady reds: %s" % [what, ran])
	check(rolled.is_empty(), "%s: nobody drives at the reds in turn without a stop: %s" % [what, rolled])
	check(hit.is_empty(), "%s: nobody is hit: %s" % [what, hit])
	check(hard.size() <= 2, "%s: next to nobody brakes hard: %s" % [what, hard.values()])
	check(s.ctl.hy_n >= 2 and crossed.size() >= 4, "%s: people press, and cross: %d" % [what, crossed.size()])
	# When the traffic is backed up from the next corner and a car stands on the crosswalk, they miss a walk and take the next.
	check(waited < (75.0 if not blocked else 130.0) + (s.ctl.mate.cycle * 0.8 if s.ctl.mate != null and s.ctl.mate.coordinated() else 0.0), "%s: nobody waits for long: %.0f s%s" % [what, waited, ", a car stood in their way" if blocked else ""])
	seen += 1
	check(flowed > 10, "%s: the traffic goes on" % what)
	check(s.cab.mode == Cabinet.NORMAL, "%s: its monitor is content" % what)
	peds.clear()


func _maps() -> void:
	for m in DirAccess.get_directories_at("res://maps"):
		var f := FileAccess.get_file_as_string("res://maps/%s/world.json" % m)
		var w: Variant = JSON.parse_string(f) if f != "" else null
		if not w is Dictionary:
			continue
		var n := 0
		for d: Dictionary in w.signals:
			if not Hybrid.is_one(d):
				continue
			check(int(d.id) < Beacon.FIRST, "%s: its number is one of a signal" % d.name)
			n += 1
			var s := _new(d)
			check(s.cab.mode == Cabinet.NORMAL and s.ctl.audit().is_empty(), "%s: runs, with good timing: %s" % [d.name, s.ctl.audit()])
			check(d.approaches.all(func(a: Dictionary) -> bool: return d.heads.filter(func(h: Dictionary) -> bool: return h.leg == a.leg).size() >= 2), "%s: two faces for each approach" % d.name)
			check(d.peds.size() >= 2 and d.peds.all(func(p: Dictionary) -> bool: return p.button), "%s: a walk signal and a button at each end" % d.name)
			_until(s, Hybrid.WALK)
			_run(s, 0.1)
			check(s.may_walk(4) and _lit(s) == ["RR.", "walk"], "%s: the walk comes" % d.name)
		print(m, ": ", n, " hybrid beacons")
