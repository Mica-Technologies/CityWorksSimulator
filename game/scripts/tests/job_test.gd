extends Node
## Every kind of call, on several signals: the fault must show, must not go away by itself, and must
## be mended by the right repair, done through the same calls the player's hands make.

var bad := 0
var n := 0


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var part := int(GameState.args.get("part", "0"))
	var parts := int(GameState.args.get("parts", "1"))
	var map := Maps.find(GameState.map_id)
	var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map.dir.path_join("world.json")))
	var signals := Signals.new()
	for i in net.rail.crossings.size() if net.get("rail") else 0:
		Signals._tie(net, i)
	for d: Dictionary in net.signals:
		signals.sites.append(SignalSite.new(d, 36000.0))
	var jobs := Jobs.new()
	jobs.setup(signals)
	# The same cars and the same faults every time. Another --seed gives others.
	var dice := int(GameState.args.get("seed", 7 + part))
	Dice.again(dice)
	jobs._rng.seed = dice
	var kinds := Jobs.KINDS.keys()
	for ki in kinds.size():
		if ki % parts != part:
			continue
		var kind: String = kinds[ki]
		var list := signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s))
		ok(list.size() > (3 if kind.begins_with("rail") else 5), "%s suits %d signals" % [kind, list.size()])
		for i in 5:
			var from := list if i < 3 else list.filter(func(q: SignalSite) -> bool: return q.cab.unit_kind == "rack")
			if from.is_empty():
				continue
			var s: SignalSite = from[(i * 37 + ki * 11) % from.size()]
			_run(s, 900)
			ok(s.cab.healthy(), "%s: %s healthy before" % [kind, s.d.name])
			Kit.reset()
			jobs.active = {}
			jobs.take(jobs.make(kind, s))
			_run(s, 2400)
			var j := jobs.active
			ok(_shows(kind, s), "%s shows at %s (%s %s on %s)" % [kind, s.d.name, s.cab.fault, s.cab.mode, s.cab.fault_ch])
			ok(not (jobs.mended(j) and s.dead_lamps().is_empty()), "%s is not done before it is mended" % kind)
			_mend(kind, s, j)
			if s.cab.m_state == Cabinet.M_FAULT:
				s.cab.reset()
			_run(s, 1500)
			ok(jobs.mended(j) and s.cab.healthy() and s.dead_lamps().is_empty() and _switches(s), "%s mended at %s: %s %s" % [kind, s.d.name, s.cab.fault, s.ctl.audit()])
			jobs.heal(s)
			_run(s, 900)
			ok(s.cab.healthy() and Jobs.left_wrong(s).is_empty(), "%s healed at %s: %s" % [kind, s.d.name, Jobs.left_wrong(s)])
	if part == 0:
		_pages(signals)
		_two_faults(signals)
		_next_loop(jobs, signals)
		_near_by(jobs, signals)
		_pockets()
		_every_signal(jobs, signals)
		_ground(signals)
		_relay_out(signals)
		_rail_tested(jobs, signals)
		_relay_burns(jobs, signals)
		_reports(jobs, signals)
		_orders(jobs, signals)
		_swaps(jobs, signals)
		_strips(signals, jobs)
		_renewal(signals, jobs)
		_masts(signals, jobs)
		_left(jobs, signals)
		_button_wires(jobs, signals)
		_two_things(jobs, signals)
	print("jobs %d/%d: %d checks, %d failed" % [part + 1, parts, n, bad])
	get_tree().quit(1 if bad else 0)


## Every page of both controllers draws whole lines, and every field on it can be reached and shown.
func _pages(signals: Signals) -> void:
	for kind: String in ["shelf", "rack"]:
		var s: SignalSite = signals.sites.filter(func(q: SignalSite) -> bool: return q.cab.unit_kind == kind and q.d.coordinated and q.ctl.detectors.size() > 12)[0]
		_run(s, 600)
		var p := FrontPanel.make(s)
		var m := p.menus()
		for a: String in m:
			if a == "":
				continue
			for i in m[a][1].size():
				p.key("MAIN")
				p.key(a)
				p.key(str(i + 1))
				var at := p.path
				ok(at == a + str(i + 1) or at == p.clears[1], "%s: %s%d opens" % [kind, a, i + 1])
				for k in maxi(1, p._f.size()):
					p.cursor = k
					var l := p.lines()
					var c := p.cursor_at()
					ok(l.size() == p.rows and l.all(func(x: String) -> bool: return x.length() == p.w), "%s page %s keeps its shape" % [kind, at])
					ok(c.y >= 0 and c.y < p.rows and (p._f.is_empty() or c.z > 0), "%s page %s shows field %d" % [kind, at, k])
				if kind == "rack" and at in [p.places().timing, "51", "52"] and (p as RackPanel)._used > p.rows:
					# NEXT goes on down a page that is longer than the screen.
					p._go(at)
					var first := p.lines()
					p.key("PAGE")
					ok(p.lines() != first and p.path == at, "NEXT turns page %s" % at)


## A pole down at a signal that has a bad splice as well: mending one leaves the other.
func _two_faults(signals: Signals) -> void:
	var s: SignalSite = signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("splice", q) and Jobs.suits("pole", q))[0]
	var c := s.cab
	var mast: int = range(s.d.poles.size()).filter(func(i: int) -> bool: return s.d.poles[i].kind == "mast")[0]
	for first: String in ["pole", "splice"]:
		s.bad_splice = mast
		c.grounded[6] = true
		c.shorts.append([12, 14])
		s.knock_down(mast, 0.0)
		ok(c.shorts.size() == 2, "the torn wires of a pole touch")
		if first == "pole":
			s.stand_up(mast)
			ok(s.bad_splice == mast and c.grounded.has(6) and c.shorts == [[12, 14]], "a new pole does not mend a splice elsewhere")
			s.splice()
		else:
			s.splice()
			ok(c.shorts.size() == 1 and c.grounded.is_empty(), "a new splice does not mend a pole that is down")
			s.cut_loose(mast)
			ok(c.shorts.is_empty(), "nor is anything left when it is cleared away")
			s.stand_up(mast)
		ok(c.shorts.is_empty() and s.fallen.is_empty() and s.dead_lamps().is_empty(), "and then both are mended")


## A call at a signal that is running in sight does not move its clock.
func _near_by(jobs: Jobs, signals: Signals) -> void:
	var s := signals.sites[0]
	s.awake = true
	_run(s, 600)
	var was := s.ctl.clock
	jobs.inject(jobs.make("ls_open", s))
	ok(absf(s.ctl.clock - was) < 0.2, "a fault leaves the clock alone: %.1f s off" % (s.ctl.clock - was))
	s.awake = false
	jobs.heal(s)


## New parts carried when the game is left are back on the truck the next time.
func _pockets() -> void:
	Kit.reset()
	var was := Kit.stock.duplicate()
	Kit.load_up("relay")
	Kit.load_up("splice")
	Kit.take_out("relay", {"weld": true})
	ok(Kit.stock != was and Kit.all_told() == was, "parts in the hand are kept with the rest")
	Kit.reset()


## Every fault at every signal it is said to suit: there is something there to break, and to look for.
func _every_signal(jobs: Jobs, signals: Signals) -> void:
	var wrong := {}
	for kind: String in Jobs.KINDS:
		for s in signals.sites:
			if not Jobs.suits(kind, s):
				continue
			var j := jobs.make(kind, s)
			jobs.inject(j)
			if {"det_card": "card", "loop": "det", "puck_flat": "det", "pole": "pole"}.has(kind) and not j.info.has({"det_card": "card", "loop": "det", "puck_flat": "det", "pole": "pole"}[kind]):
				wrong["%s at %s" % [kind, s.d.name]] = true
			elif jobs.mended(j) and s.dead_lamps().is_empty():
				wrong["%s at %s is no fault" % [kind, s.d.name]] = true
			jobs.heal(s)
	ok(wrong.is_empty(), "%d faults that are none: %s" % [wrong.size(), wrong.keys().slice(0, 12)])


## A wire on ground lets the signal flash. The breaker goes when the street it feeds has its turn, with or without cars.
func _ground(signals: Signals) -> void:
	var jobs := Jobs.new()
	jobs.setup(signals)
	var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("ground", q))
	for i in 12:
		var s: SignalSite = list[i * 17 % list.size()]
		_run(s, 900)
		jobs.inject(jobs.make("ground", s))
		var c := s.cab
		c.sw.flash = true
		c.breaker.signal = true
		for k in 600:
			s.tick()
		ok(c.breaker.signal and c.mode == Cabinet.FLASH, "%s: the breaker holds in flash" % s.d.name)
		c.sw.flash = false
		var green := -1
		for k in 1500:
			for ch in range(1, 9):
				if c.volts[ch * 3 + 2] > 60.0 and c.grounded.has(ch * 3 + 2):
					green = ch
			if not c.breaker.signal:
				break
			for q in s.ctl.detectors:
				q.on = false
			s.tick()
		ok(not c.breaker.signal and green > 0, "%s: it trips on the green of the street with the bad wire, on an empty road" % s.d.name)
		ok(green > 0 and "\u03a9" in c.reading("field:%d:2" % green), "%s: and the meter finds it there" % s.d.name)
		jobs.heal(s)
	jobs.free()


## The lamps get their power through the flash transfer relay: pulled out of a running cabinet, it takes a red with it.
## Drivers see a street that has no light in flash as dark.
func _relay_out(signals: Signals) -> void:
	var s: SignalSite = signals.sites.filter(func(q: SignalSite) -> bool: return not q.cab.red_pairs().is_empty() and q.approaches.any(func(ap: Dictionary) -> bool: return int(ap.phase) in [4, 8]))[0]
	var c := s.cab
	var n: int = c.red_pairs()[0]
	_run(s, 900)
	ok(c.healthy(), "it runs")
	var told := range(1, 9).filter(func(ch: int) -> bool: return c.used[ch]).all(func(ch: int) -> bool:
		return range(3).all(func(k: int) -> bool: return (c.read("in:%d:%d" % [ch, k]) < 2.0) == (s.ctl.out[ch] & (1 << k) != 0)))
	ok(told, "the meter on a load switch's inputs reads what the controller asks for")
	# Under 20 volts it trips, and it lets go by itself over 22.
	for q: Array in [[19.0, true], [21.0, true], [24.0, false]]:
		c.supply.bad = {"low": q[0]}
		_run(s, 150)
		ok((c.fault == "24V-1") == q[1], "at %d volts it is %s" % [q[0], c.fault])
	c.supply.bad = {}
	_run(s, 200)
	c.ftr[n].in = false
	_run(s, 900)
	ok(c.fault == "RED FAIL" and c.mode == Cabinet.FLASH, "with relay K%d out it trips: %s" % [n, c.fault])
	c.ftr[n].in = true
	c.reset()
	_run(s, 300)
	ok(c.healthy(), "and runs again with it in")
	c.sw.flash = true
	_run(s, 20)
	var ap: Dictionary = s.approaches.filter(func(q: Dictionary) -> bool: return int(q.phase) in [4, 8])[0]
	ok(s.aspect(ap) in ["FR", "FYB"], "that street flashes")
	c.ftr[Cabinet.relay_of(int(ap.phase))].bad = {"flash": true}
	ok(s.aspect(ap) == "", "and is dark to its drivers when its relay makes no contact")
	c.ftr[Cabinet.relay_of(int(ap.phase))].bad = {}
	c.sw.flash = false
	_run(s, 200)


## A relay that burns always shows itself on both its channels, also when one of them has green while the other is at red.
func _relay_burns(jobs: Jobs, signals: Signals) -> void:
	Dice.again(11)
	var one := []
	var n := 0
	for s: SignalSite in signals.sites:
		var pairs := s.cab.red_pairs()
		if n >= 8:
			break
		# Only where a left arrow can hold one side of the street back.
		if pairs.is_empty() or not (s.ctl.prog.in_use[1] or s.ctl.prog.in_use[5]):
			continue
		if not s.cab.healthy():
			_run(s, 900)
		# Somebody waits at every phase, so that the turns of the left arrows come up too.
		for q in range(1, 9):
			s.ctl.prog.recall[q] = s.ctl.prog.in_use[q]
			s.ctl.prog.max_recall[q] = q in [1, 6] and s.ctl.prog.in_use[q]
		var split := false
		for i in 2400:
			_run(s, 1)
			split = pairs.any(func(r: int) -> bool:
				var o: Array = s.cab.on_relay(r).map(func(ch: int) -> int: return s.ctl.out[ch] & 5)
				return 1 in o and 4 in o)
			if split:
				break
		if not split:
			continue
		n += 1
		# Most signals sleep when the call comes in, and run on when somebody gets near.
		s.awake = n % 2 == 0
		jobs.inject(jobs.make("relay_open", s))
		_run(s, 900)
		if s.cab.fault != "RED FAIL" or s.cab.fault_ch.size() != 2:
			one.append("%s %s %s" % [s.d.name, s.cab.fault, s.cab.fault_ch])
		for q: Dictionary in s.cab.ftr:
			q.bad = {}
		s.awake = false
	ok(n >= 6 and one.is_empty(), "a burned relay is told by both its channels at %d signals: %s" % [n, one])


## What the meter says about a push button: at its own wire and at the terminal in the cabinet, at rest and pressed. The
## three faults differ in these four readings, and only in them.
func _button_wires(jobs: Jobs, signals: Signals) -> void:
	for kind: String in ["nema_p", "nema_m", "rack_332"]:
		var s: SignalSite = signals.sites.filter(func(q: SignalSite) -> bool: return q.d.cabinet.kind == kind and Jobs.suits("button_dead", q))[0]
		# Whatever another check has left at this signal is not what is asked here.
		jobs.heal(s)
		_run(s, 300)
		ok(s.cab.healthy(), "%s is healthy to begin with" % s.d.name)
		var pj: int = range(s.d.peds.size()).filter(func(i: int) -> bool: return s.d.peds[i].get("button", false))[0]
		var p := int(s.d.peds[pj].phase)
		var others := range(s.d.peds.size()).filter(func(i: int) -> bool: return i != pj and s.d.peds[i].get("button", false) and int(s.d.peds[i].phase) == p)
		var up := 20.0 if kind == "rack_332" else 24.0
		for q: Array in [["", [up, up, 0.0, 0.0]], ["dead", [up, up, up, up]], ["wire", [0.0, up, 0.0, up]], ["stuck", [0.0, 0.0, 0.0, 0.0]]]:
			s.stuck_button.clear()
			s.pressed.clear()
			if q[0] != "":
				s.stuck_button[pj] = q[0]
			var got := [s.button_volts(pj), s.call_volts(p)]
			s.press_button(pj)
			got.append_array([s.button_volts(pj), s.call_volts(p)])
			ok(range(4).all(func(i: int) -> bool: return absf(got[i] - q[1][i]) < 1.0), "%s, a button that is %s reads %s" % [kind, q[0] if q[0] != "" else "good", got])
			_run(s, 20)
			ok(s.pressed.is_empty(), "and nobody holds it down for good")
		# All on one circuit: taken off one at a time, the stuck one is the one that lets the voltage back.
		if not others.is_empty():
			ok(s.button_volts(others[0]) < 1.0, "a stuck button holds the others down as well")
			s.unhooked[others[0]] = true
			ok(s.call_volts(p) < 1.0, "with another one off it stays down")
			s.unhooked.clear()
		s.unhooked[pj] = true
		ok(s.button_volts(pj) > 15.0, "with its own wire off the voltage is back")
		s.ctl.ped_button[p] = 0
		s.tick()
		s.press_button(pj)
		ok(s.ctl.ped_button[p] == 0, "a button whose wire is off calls nobody")
		jobs.active = jobs.make("police_off", s)
		s.stuck_button.clear()
		var off_ := s.faulty()
		s.unhooked.clear()
		ok(off_ and not s.faulty(), "a good button with its wire off is a fault, and hooked up it is none")
		s.unhooked[pj] = true
		ok(jobs.checks().any(func(l: Array) -> bool: return "push button" in l[0] and not l[1]), "and the call isn't done until it is hooked up: %s" % [Jobs.left_wrong(s)])
		jobs.heal(s)
		ok(s.unhooked.is_empty() and Jobs.left_wrong(s).is_empty(), "given up, it is as it was")
		s.cab.supply.bad = {"dead": true}
		ok(s.call_volts(p) < 1.0, "no volts for the buttons without the cabinet's supply")
		s.cab.supply.bad = {}
		jobs.active = {}


## A broken loop stays in the road, marked FAILED, until the road is cut. The next call there is about another one, and
## with none left there is no such call.
func _next_loop(jobs: Jobs, signals: Signals) -> void:
	var s: SignalSite = signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("loop", q))[0]
	var before: Array = s.ctl.detectors.duplicate(true)
	var recall: Variant = s.ctl.prog.recall.duplicate()
	var dice := jobs._rng.state
	var calls := 0
	while Jobs.suits("loop", s) and calls < 20:
		calls += 1
		jobs.active = {}
		jobs.take(jobs.make("loop", s))
		var j := jobs.active
		ok(not jobs.mended(j), "broken loop %d at %s is not fixed before it is looked at" % [calls, s.d.name])
		s.ctl.detectors[j.info.det].failed = true
		s.ctl.prog.recall[s.ctl.detectors[j.info.det].phase] = true
	ok(calls > 0 and calls < 20, "%d loops can break there" % calls)
	jobs.active = {}
	jobs.heal(s)
	ok(not s.ctl.detectors.any(func(q: Dictionary) -> bool: return q.failed), "with the loops whole again, no detector is passed over")
	s.ctl.detectors.assign(before)
	jobs._rng.state = dice
	s.ctl.prog.recall = recall


## What the report offers could have happened at that signal, and its notes read as sentences.
func _reports(jobs: Jobs, signals: Signals) -> void:
	var odd := {}
	for kind: String in Jobs.KINDS:
		var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits(kind, q))
		for i in 6:
			var s: SignalSite = list[i * 29 % list.size()]
			jobs.active = jobs.make(kind, s)
			var c := jobs.choices()
			if c.size() != 4 or kind not in c or c.any(func(k: String) -> bool: return not Jobs.suits(k, s)):
				odd["%s at %s: %s" % [kind, s.d.name, c]] = true
	jobs.active = {}
	ok(odd.is_empty(), "%d reports offer what can't be: %s" % [odd.size(), odd.keys().slice(0, 4)])
	for q: Array in [["An LED module had failed", "an LED module had failed"], ["STOP TIME had been left on", "STOP TIME had been left on"], ["The controller had failed", "the controller had failed"], ["Lit output", "lit output"]]:
		ok(Jobs.within(q[0]) == q[1], "\"%s\" inside a sentence: %s" % [q[0], Jobs.within(q[0])])


## A mended signal with something else left wrong in its controller is not a finished call.
func _left(jobs: Jobs, signals: Signals) -> void:
	var sound := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.left_wrong(q).is_empty()).size()
	ok(sound == signals.sites.size(), "%d of %d signals are sound as they stand" % [sound, signals.sites.size()])
	var s := signals.sites[0]
	jobs.active = jobs.make("police_off", s)
	var n := jobs.checks().size()
	for q: Callable in [func(p: Dictionary) -> void: p.omit[2] = true, func(p: Dictionary) -> void: p.mode = "FREE", func(p: Dictionary) -> void: p.yellow[2] = 3.0]:
		q.call(s.ctl.prog)
		ok(jobs.checks().size() == n + 1 and not jobs.ready_to_close(), "it isn't done with that left: %s" % [Jobs.left_wrong(s)])
		s.reload_program()
	ok(jobs.checks().size() == n, "and is once it's put right")
	# A detector the controller is told not to hear, with nothing to give its street a green: the next call.
	s = signals.sites.filter(func(q: SignalSite) -> bool: return q.ctl.detectors.any(func(d: Dictionary) -> bool: return d.phase in [4, 8] and not q.ctl.prog.recall[d.phase] and not q.ctl.prog.soft_recall[d.phase] and not q.ctl.prog.max_recall[d.phase]))[0]
	jobs.active = jobs.make("police_off", s)
	n = jobs.checks().size()
	var det: Dictionary = s.ctl.detectors.filter(func(d: Dictionary) -> bool: return d.phase in [4, 8] and not s.ctl.prog.recall[d.phase])[0]
	det.failed = true
	ok(jobs.checks().size() == n + 1 and not jobs.ready_to_close(), "a detector left marked FAILED without recall isn't done: %s" % [Jobs.left_wrong(s)])
	s.ctl.prog.recall[det.phase] = true
	ok(Jobs.left_wrong(s).is_empty(), "with recall it may stay: %s" % [Jobs.left_wrong(s)])
	s.ctl.prog.recall[det.phase] = false
	det.failed = false
	ok(jobs.checks().size() == n, "and heard again it is done")
	jobs.active = {}


## A repair at a crossing is tested by a call that begins after it, whatever else is or was going on at the signal: a test
## call for a fire engine left on, a rail test begun too early, the controller taken out and put back, a train.
func _rail_tested(jobs: Jobs, signals: Signals) -> void:
	var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("rail_stuck", q))
	for how: String in ["plain", "engine", "early", "unit", "train"] if not list.is_empty() else []:
		var s: SignalSite = list[1 % list.size()]
		var c := s.cab
		jobs.heal(s)
		_run(s, 600)
		jobs.active = {}
		jobs.take(jobs.make("rail_stuck", s))
		_watched(jobs, s, 300)
		match how:
			"engine": s.ctl.preempt = 2
			"early": s.ctl.rail_test = 45.0
			"unit":
				c.unit.in = false
				_watched(jobs, s, 50)
				c.unit.in = true
		_watched(jobs, s, 20)
		ok(not jobs.active.info.has("tested"), "%s: the old fault proves nothing" % how)
		if how == "train":
			s.rail.call = true
		c.link.bad = {}
		_watched(jobs, s, 100)
		ok(not jobs.active.info.has("tested"), "%s: nor does what began before the repair" % how)
		s.rail.call = false
		s.ctl.rail_test = 0.0
		_watched(jobs, s, 200)
		ok(not jobs.active.info.has("tested"), "%s: nothing has been tested yet" % how)
		s.ctl.rail_test = 45.0
		_watched(jobs, s, 30)
		ok(jobs.active.info.has("tested"), "%s: the first test after the repair counts" % how)
		s.ctl.preempt = 0
		jobs.heal(s)
		jobs.active = {}
	# A signal without a crossing: a train is not a fire engine, and the call of an engine counts as ever.
	var e: SignalSite = signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("evp_dead", q))[0]
	jobs.take(jobs.make("evp_dead", e))
	for q: Dictionary in [e.cab.evp]:
		q.bad = {}
	_watched(jobs, e, 300)
	ok(not jobs.active.info.has("tested"), "engine call: not tested yet")
	e.ctl.preempt = 2 if e.ctl.prog.in_use[2] else 4
	_watched(jobs, e, 20)
	ok(jobs.active.info.has("tested"), "engine call: tested")
	e.ctl.preempt = 0
	jobs.heal(e)
	jobs.active = {}


## The signal runs, and the job looks on as it does in the game.
func _watched(jobs: Jobs, s: SignalSite, ticks: int) -> void:
	for i in ticks:
		s.tick()
		jobs._process(0.1)


func _run(s: SignalSite, ticks: int) -> void:
	for i in ticks:
		_drive(s, i)
		s.tick()


## Cars come and go at every detector.
func _drive(s: SignalSite, i: int) -> void:
	if i % 9 == 0:
		for q in s.ctl.detectors:
			q.on = Dice.city.randf() < 0.3


func _switches(s: SignalSite) -> bool:
	var w := s.cab.sw
	return w.controller and w.stop_time == "AUTO" and not w.flash and not w.police_flash and w.police_signals


## Watches a whole time to cross at the bad head: no numbers at all, or numbers at zero with seconds left and the hand still
## flashing. The hand itself is lit now and then either way. Traffic goes on meanwhile: with nobody waiting on the other
## street the main one rests on WALK, and its hand never begins to flash.
func _counts(kind: String, s: SignalSite) -> bool:
	var pj: int = -1 - s.lamps[s.dead_lamps()[0]].head
	var p := int(s.d.peds[pj].phase)
	var hand := 0
	var numbers := 0
	var early := 0
	for k in 6000:
		_drive(s, k)
		if s.d.peds[pj].get("button", false) and k % 50 == 0:
			s.press_button(pj)
		s.tick()
		if s.ctl.ped[p] == Controller.CLEAR:
			hand += int(s.lit(s.ped_lamps[pj][0]))
			numbers += int(s.count_shown(pj) >= 0)
			early += int(s.count_shown(pj) == 0 and s.ctl.countdown(p) >= 2)
	return s.dead_lamps().size() == 1 and hand > 0 and (numbers == 0 if kind == "count_dark" else early > 5)


## One lamp with a good part of it dark. It still lights in its turn, and the monitor has nothing to say about it.
func _part_dark(s: SignalSite) -> bool:
	var bad_ := s.dead_lamps()
	if bad_.size() != 1 or s.lamps[bad_[0]].bad != "part" or not LampKind.dotted(LampKind.of(s, bad_[0])):
		return false
	var lit := 0
	for k in 6000:
		_drive(s, k)
		s.tick()
		lit += int(s.lit(bad_[0]))
	return lit > 0 and s.cab.healthy() and LampKind.gone(s, bad_[0])[1] >= 11


## The orders to change bulbs for LEDs: what goes on the truck, what counts as done, what the report says, and what is
## left of it when somebody gives up halfway.
func _orders(jobs: Jobs, signals: Signals) -> void:
	for kind: String in ["relamp", "relamp_all"]:
		var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits(kind, q))
		ok(list.size() > 5, "%s suits %d signals" % [kind, list.size()])
		var rows := list.map(func(q: SignalSite) -> Array:
			var o := jobs.make(kind, q)
			return [Jobs.count(Jobs.modules(q, Jobs.to_change(kind, q))), o.limit, roundi(o.pay)])
		rows.sort()
		print("%s, [modules, minutes, dollars]: %s to %s, mostly like %s" % [kind, rows[0], rows[-1], rows[rows.size() / 2]])
		for i in 4:
			var s: SignalSite = list[i * 7 % list.size()]
			s.leds.clear()
			# What the tests before this one broke here is mended first.
			jobs.heal(s)
			_run(s, 600)
			Kit.reset()
			var was := Kit.stock.duplicate()
			jobs.active = {}
			var j := jobs.make(kind, s)
			jobs.take(j)
			var lamps: Array = j.info.lamps
			ok(_shows(kind, s) and not lamps.is_empty() and not jobs.mended(j) and jobs.choices() == [kind], "%s: %d bulbs to change at %s (healthy %s, wrong %s)" % [kind, lamps.size(), s.d.name, s.cab.healthy(), s.dead_lamps()])
			ok(kind != "relamp" or lamps.all(func(k: int) -> bool: return s.lamps[k].head == s.lamps[lamps[0]].head), "%s is about one head" % kind)
			var need := Jobs.modules(s, lamps)
			for t: String in need:
				ok(Kit.stock[t] >= need[t], "%s: %d of %s are on the truck, and it takes %d" % [kind, Kit.stock[t], t, need[t]])
			var some := lamps.slice(0, lamps.size() / 2) if i == 0 else lamps
			for k: int in some:
				s.leds[k] = true
				if s.lamps[k].head >= 0 or s.lamps[k].section == 0:
					var t := s.part_of(k)
					Kit.stock[t] -= 1
					Kit.spent += Kit.PARTS[t][1]
					jobs.active.deeds.append(["pulled", [t, "", {"bulb": true}]])
					jobs.active.deeds.append(["fitted", [t, "", {"type": t, "new": true, "bad": {}}]])
			if i == 0:
				ok(not jobs.mended(j), "%s isn't done halfway" % kind)
				jobs.give_up()
				ok(some.all(func(k: int) -> bool: return s.leds.has(k)) and LampKind.bulbs(s).size() >= lamps.size() - some.size(), "%s: what was changed stays changed" % kind)
			else:
				s.awake = true
				# With somebody waiting everywhere every light gets its turn.
				for k in 6000:
					if k % 50 == 0:
						for q in s.ctl.detectors:
							q.on = true
						for pj in s.d.peds.size():
							s.press_button(pj)
					s.tick()
					jobs._process(0.1)
				ok(jobs.mended(j) and j.info.seen.size() == lamps.size(), "%s: %d of %d new lights were seen lit at %s: %s" % [kind, j.info.seen.size(), lamps.size(), s.d.name, lamps.map(func(k: int) -> String: return "%s %s %d" % [s.part_of(k), s.d.heads[s.lamps[k].head].type if s.lamps[k].head >= 0 else "walk", s.lamps[k].circuit])])
				ok(not jobs.checks()[3][1], "the monitor has not been read yet")
				jobs.active.deeds.append(["looked", "monitor"])
				ok(jobs.checks()[3][1] and jobs.ready_to_close(), "%s can be closed: %s" % [kind, jobs.checks()])
				jobs.practice = true
				var r := jobs.close(kind)
				jobs.practice = false
				ok(is_zero_approx(r.parts), "%s: the shop pays for its modules, not you: %.0f" % [kind, r.parts])
				ok(r.total >= 90 and not r.notes.any(func(q: Array) -> bool: return "for no reason" in q[1]), "%s: %d points, %s" % [kind, r.total, r.notes])
			for t: String in need:
				ok(int(Kit.stock[t]) == int(was[t]), "%s: %d of %s are left on the truck, and there were %d of your own" % [kind, Kit.stock[t], t, was[t]])
			s.awake = false
			s.leds.clear()
	jobs.active = {}


## The old head down and another one up, with no wire on it yet.
func _swap(s: SignalSite, h: int, q: Dictionary) -> void:
	HeadSwap.unwire(s, h)
	HeadSwap.lower(s, h)
	HeadSwap.hang(s, h, q)


## A broken head of every sort and mount: what does not fit is refused, what is wrong is told, and the right one stays.
## A border goes on in steps, stays for good, and never makes a signal anything but what the Manual lets it be.
func _strips(signals: Signals, jobs: Jobs) -> void:
	ok(Hardware.STRIP >= 1.0 and Hardware.STRIP <= 3.0, "a border is one to three inches wide")
	var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("borders", q))
	ok(list.any(func(q: SignalSite) -> bool: return q.d.style == "span") and list.any(func(q: SignalSite) -> bool: return q.d.style != "span"), "%d signals can get borders, on wires and on arms" % list.size())
	for span: bool in [false, true]:
		var s: SignalSite = list.filter(func(q: SignalSite) -> bool: return (q.d.style == "span") == span)[0]
		var name_ := "borders at %s" % s.d.name
		jobs.active = {}
		jobs.take(jobs.make("borders", s))
		var j := jobs.active
		var l: Array = j.info.plates
		var h: int = l[0]
		ok(l == Strips.bare(s) and not l.is_empty() and Strips.plate(s, h, "plain") == "plain", "%s: %d plates to do" % [name_, l.size()])
		Strips.lay(s, h)
		ok(Strips.at(s, h) == Strips.LOOSE and Strips.plate(s, h, "plain") == "loose", "%s: on a dirty plate they come off" % name_)
		Strips.work(s, h)
		Strips.work(s, h)
		Strips.lay(s, h)
		ok(Strips.plate(s, h, "plain") == "laid" and not Strips.done(s, h) and HeadSwap.right(s, h).plate == "plain", "%s: on, and not pressed down" % name_)
		var st: Dictionary = bytes_to_var(var_to_bytes(Share.site(s)))
		var twin := SignalSite.new(s.d, 36000.0)
		Fit.why = ""
		ok(Fit.site(twin, st) and Share.into_site(twin, st) and twin.strips == s.strips, "%s: others see it half done: %s" % [name_, Fit.why])
		st.site.strips = {150: 1, h: 9, l[1]: 2}
		Share.into_site(twin, st)
		ok(twin.strips == {l[1]: 2}, "%s: what cannot be is passed over: %s" % [name_, twin.strips])
		Strips.work(s, h)
		ok(Strips.plate(s, h, "plain") == "border" and HeadSwap.right(s, h).plate == "border" and not jobs.mended(j), "%s: one is done" % name_)
		ok(s.cab.healthy() and s.dead_lamps().is_empty(), "%s: the signal has been running all the while" % name_)
		# Given up halfway: what is done stays, and the order comes back for the rest.
		Strips.work(s, l[1])
		jobs.give_up()
		ok(s.strips == {h: Strips.SEEN} and Strips.bare(s).size() == l.size() - 1, "%s: what was done stays: %s" % [name_, s.strips])
		var back := SignalSite.new(s.d, 36000.0)
		Strips.put_up(back, JSON.parse_string(JSON.stringify(Strips.kept(s))) + [999, -1, "x", null])
		ok(back.strips == s.strips, "%s: also after a save" % name_)
		# A new head has to have the border that the old one got.
		HeadSwap.put_up(s, [h, l[1]])
		ok(s.fresh[h].plate == "border" and s.fresh[l[1]].plate == "plain", "%s: a new head has the plate that was there" % name_)
		for k: int in l:
			s.strips[k] = Strips.LAID if not Strips.done(s, k) else Strips.SEEN
			Strips.work(s, k)
		ok(not Jobs.suits("borders", s) and HeadSwap.wrong(s, l[1]).is_empty() and s.fresh[l[1]].plate == "border", "%s: never the same signal twice" % name_)
		s.strips.clear()
		s.fresh.clear()
		s.leds.clear()
		# The whole order, with one set of strips spoiled: the shop pays for its own, and you for that one.
		jobs.heal(s)
		_run(s, 600)
		Kit.reset()
		var had: int = Kit.stock[Strips.PART]
		jobs.take(jobs.make("borders", s))
		for n in l.size() + 1:
			Kit.load_up(Strips.PART)
			jobs.active.deeds.append(["fitted", [Strips.PART, "", Kit.draw(Strips.PART)]])
		for k: int in l:
			s.strips[k] = Strips.ON
		s.awake = true
		for k in 600:
			s.tick()
			jobs._process(0.1)
		ok(jobs.ready_to_close() and jobs.checks().any(func(q: Array) -> bool: return "shine back, 0" in q[0] and not q[1]), "%s: done, but nobody has looked at it with a light: %s" % [name_, jobs.checks()])
		for k: int in l:
			Strips.shine(s, k)
		jobs.practice = true
		var r := jobs.close("borders")
		jobs.practice = false
		ok(r.total >= 95 and is_equal_approx(r.parts, Kit.PARTS[Strips.PART][1]) and int(Kit.stock[Strips.PART]) == had - 1, "%s: %d points, %.0f dollars of parts, %d sets left of %d" % [name_, r.total, r.parts, Kit.stock[Strips.PART], had])
		s.awake = false
		s.strips.clear()
	jobs.active = {}


## A whole set, visit by visit: no approach ever has fewer faces than the map gave it, and every new one matches.
func _renewal(signals: Signals, jobs: Jobs) -> void:
	var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("housings", q))
	ok(list.any(func(q: SignalSite) -> bool: return q.d.style == "span") and list.any(func(q: SignalSite) -> bool: return q.d.style != "span"), "%d signals can get a new set, on wires and on arms" % list.size())
	for span: bool in [false, true]:
		var s: SignalSite = list.filter(func(q: SignalSite) -> bool: return (q.d.style == "span") == span)[0]
		var name_ := "new set at %s" % s.d.name
		var groups := Renewal.groups(s)
		var total: int = HeadSwap.all("head", s).size() + HeadSwap.all("walk_head", s).size()
		ok(groups.reduce(func(n: int, g: Array) -> int: return n + g[1].size(), 0) == total, "%s: every head has its visit" % name_)
		jobs.heal(s)
		_run(s, 600)
		jobs.active = {}
		Kit.reset()
		jobs.take(jobs.make("housings", s))
		ok("visit 1 of %d" % (groups.size() + 1) in jobs.active.title and not jobs.mended(jobs.active), "%s: %s" % [name_, jobs.active.title])
		var need := Renewal.needs(s)
		ok(Renewal.mistake(s, "border", need) == "" and Renewal.mistake(s, "border", {}) != "", "%s: a wrong count comes back" % name_)
		var old: String = HeadSwap.right(s, 0).body
		Renewal.order(s, "gray" if old != "gray" else "black", "border")
		for g: Array in groups:
			jobs.active.deeds.append(["listed", g[0]])
		ok(jobs.mended(jobs.active) and jobs.checks()[0][1], "%s: written down and ordered" % name_)
		jobs.active = {}
		for g: Array in groups:
			var least := Renewal.faces(s, g[0])
			var had := Kit.stock.duplicate()
			jobs.practice = true
			jobs.take(jobs.make("housings", s))
			var j := jobs.active
			ok(j.info.heads == g[1] and "visit %d of" % (groups.find(g) + 2) in j.title, "%s: %s" % [name_, j.title])
			for h: int in g[1]:
				var r := HeadSwap.right(s, h)
				Kit.carried.clear()
				ok(Kit.load_up(HeadSwap.PARTS[r.type], r), "%s: a %s is on the truck" % [name_, r.type])
				var got := Kit.draw(HeadSwap.PARTS[r.type])
				Renewal.hang(s, h, r.merged({"body": old}, true))
				ok(Renewal.misfit(s, h), "%s: the old color stands out" % name_)
				Renewal.hang(s, h, r)
				ok(not Renewal.misfit(s, h) and Renewal.faces(s, g[0]) >= least, "%s: up beside the old one" % name_)
				jobs.active.deeds.append(["fitted", [got.type, "", got]])
				if h == g[1][0]:
					var st: Dictionary = bytes_to_var(var_to_bytes(Share.site(s)))
					var twin := SignalSite.new(s.d, 36000.0)
					Fit.why = ""
					ok(Fit.site(twin, st) and Share.into_site(twin, st) and twin.beside == s.beside and twin.renew == s.renew, "%s: others see it too: %s" % [name_, Fit.why])
					st.site.beside = {h: {"type": "x", "body": "black", "plate": "none", "stage": 2}, 150: Renewal.blank()}
					st.site.renew = {"body": 5}
					Share.into_site(twin, st)
					ok(twin.beside.is_empty() and twin.renew.is_empty(), "%s: what cannot be is passed over: %s %s" % [name_, twin.beside, twin.renew])
				s.beside[h].stage = Renewal.OPEN
				ok(Renewal.faces(s, g[0]) == least + int(h >= 0), "%s: both show" % name_)
				Renewal.swap(s, h)
				ok(Renewal.faces(s, g[0]) == least and s.dead_lamps().is_empty() and s.cab.healthy(), "%s: never a face too few" % name_)
				ok(Renewal.todo(s, h), "%s: not aimed yet" % name_)
				HeadSwap.aim(s, h)
			ok(jobs.mended(j), "%s: this approach is done" % name_)
			s.awake = true
			for k in 4000:
				if k % 50 == 0:
					for q in s.ctl.detectors:
						q.on = true
					for pj in s.d.peds.size():
						s.press_button(pj)
				s.tick()
				jobs._process(0.1)
			jobs.active.deeds.append(["looked", "monitor"])
			ok(jobs.ready_to_close() and j.info.seen.size() == j.info.lamps.size(), "%s: %s" % [name_, jobs.checks()])
			var done := jobs.close("housings")
			ok(done.total >= 95 and is_zero_approx(done.parts) and Kit.stock.keys().all(func(k: String) -> bool: return Kit.stock[k] == had[k]), "%s: %d points, %.0f dollars of parts, %s" % [name_, done.total, done.parts, done.notes])
			s.awake = false
			# As the career has it the next day.
			var back := SignalSite.new(s.d, 36000.0)
			back.renew = Renewal.sane(JSON.parse_string(JSON.stringify(s.renew)))
			HeadSwap.put_up(back, JSON.parse_string(JSON.stringify(HeadSwap.done(s))))
			ok(back.fresh == s.fresh and Renewal.visit(back) == Renewal.visit(s), "%s: it goes on from there after a save" % name_)
		jobs.practice = false
		ok(s.fresh.size() == total and not Jobs.suits("housings", s) and not Jobs.suits("borders", s), "%s: all new, and never again" % name_)
		s.fresh.clear()
		s.renew = {}
		s.leds.clear()
	jobs.active = {}


## New mast arms, visit by visit: everything stays over its lane, an approach without its heads has STOP signs, and what is
## left half done goes back to what it was.
func _masts(signals: Signals, jobs: Jobs) -> void:
	var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("masts", q))
	ok(list.size() >= 20, "%d signals can get new mast arms" % list.size())
	var watched := list.filter(func(q: SignalSite) -> bool: return not q.sensors.is_empty())
	for s: SignalSite in [list[0], watched[0] if not watched.is_empty() else list[1]]:
		var name_ := "new mast arms at %s" % s.d.name
		var all := MastWork.masts(s)
		var plan := JSON.stringify(s.d)
		var over := func() -> Array:
			return range(s.d.heads.size()).filter(func(h: int) -> bool: return s.d.heads[h].mount == "arm").map(func(h: int) -> Vector3:
				var p: Dictionary = s.d.poles[int(s.d.heads[h].pole)]
				return Vector3(p.p[0], p.p[1], p.p[2]) + MastWork.dir(p) * float(s.d.heads[h].u))
		var same := func(a: Array, b: Array) -> bool:
			return range(a.size()).all(func(i: int) -> bool: return a[i].distance_to(b[i]) < 0.002)
		var were: Array = over.call()
		var saw := s.sensors.duplicate(true)
		jobs.heal(s)
		_run(s, 600)
		jobs.active = {}
		Kit.reset()
		jobs.practice = true
		jobs.take(jobs.make("masts", s))
		ok("visit 1 of %d" % (all.size() + 2) in jobs.active.title and not jobs.mended(jobs.active), "%s: %s" % [name_, jobs.active.title])
		var need := {}
		for pi: int in all:
			need[pi] = MastWork.size(s.d.poles[pi])
			jobs.active.deeds.append(["surveyed", pi])
			jobs.active.deeds.append(["marked", pi])
		ok(MastWork.mistake(s, need) == "" and MastWork.mistake(s, {}) != "" and MastWork.mistake(s, need.merged({all[0]: need[all[0]] + 5}, true)) != "", "%s: an arm too short or too long comes back" % name_)
		s.masts = MastWork.blank("black")
		ok(jobs.mended(jobs.active), "%s: ordered" % name_)
		jobs.close("masts")
		jobs.take(jobs.make("masts", s))
		ok("visit 2 of" in jobs.active.title and MastWork.depth(s, MastWork.short(s)) < 12.0, "%s: %s" % [name_, jobs.active.title])
		for pi: int in all:
			ok(not jobs.mended(jobs.active), "%s: not all of them are poured yet" % name_)
			s.raising[pi] = MastWork.FULL
		ok(jobs.mended(jobs.active), "%s: all of them are poured" % name_)
		jobs.close("masts")
		ok(s.masts.stage == MastWork.POURED and s.raising.is_empty() and same.call(over.call(), were), "%s: the old arms are still up" % name_)
		for pi: int in all:
			jobs.take(jobs.make("masts", s))
			var j := jobs.active
			var ap: Dictionary = s.approaches.filter(func(a: Dictionary) -> bool: return int(a.phase) == int(s.d.poles[pi].arms[0].phase))[0]
			ok(j.info.corner == pi and "visit %d of" % (all.find(pi) + 3) in j.title, "%s: %s" % [name_, j.title])
			for half: bool in [true, false]:
				s.cab.sw.flash = true
				_run(s, 30)
				if s.raising.is_empty():
					s.raising[pi] = MastWork.OLD
				MastWork.step(s, pi)
				MastWork.unplug(s, pi)
				ok(s.aspect(ap) == "FR" and s.aspect(ap, true) == "FR", "%s: STOP signs stand in for the heads" % name_)
				while MastWork.at(s, pi) < MastWork.WIRED:
					MastWork.step(s, pi)
					ok(same.call(over.call(), were), "%s: all heads belong over the same lanes at step %d" % [name_, MastWork.at(s, pi)])
					if half and MastWork.at(s, pi) == MastWork.STOOD:
						var st: Dictionary = bytes_to_var(var_to_bytes(Share.site(s)))
						var twin := SignalSite.new(JSON.parse_string(plan), 36000.0)
						Fit.why = ""
						ok(Fit.site(twin, st) and Share.into_site(twin, st) and twin.raising == s.raising and twin.masts == s.masts and twin.d.poles[pi].p == s.d.poles[pi].p, "%s: others see it too: %s" % [name_, Fit.why])
						st.site.raising = {pi: 7, 150: 12}
						st.site.masts = {"stage": 9, "finish": "gold"}
						Share.into_site(twin, st)
						ok(twin.raising.is_empty() and twin.masts.is_empty() and twin.d.poles[pi].p == JSON.parse_string(plan).poles[pi].p, "%s: what cannot be is passed over" % name_)
						break
				if half:
					jobs.heal(s)
					ok(s.raising.is_empty() and s.dead_lamps().is_empty() and same.call(over.call(), were) and s.fresh.size() == all.slice(0, all.find(pi)).reduce(func(n: int, q: int) -> int: return n + MastWork.heads(s, q).size(), 0), "%s: left half done, the old arm is what stands there" % name_)
					ok(is_zero_approx(float(s.d.poles[pi].get("back", 0.0))) and s.d.poles[pi].arms[0].len == JSON.parse_string(plan).poles[pi].arms[0].len, "%s: and in its place" % name_)
			ok(not jobs.mended(j), "%s: not aimed yet" % name_)
			for h: int in MastWork.heads(s, pi):
				HeadSwap.aim(s, h)
			ok(jobs.mended(j) and s.dead_lamps().is_empty(), "%s: this corner is done" % name_)
			ok(range(saw.size()).all(func(i: int) -> bool: return saw[i].pole == s.sensors[i].pole and (saw[i].arm < 0 or saw[i].at.distance_to(s.sensors[i].at) < 0.002)), "%s: what watches the traffic looks at the same place" % name_)
			s.cab.sw.flash = false
			s.awake = true
			for k in 4000:
				if k % 50 == 0:
					for q in s.ctl.detectors:
						q.on = true
				s.tick()
				jobs._process(0.1)
			jobs.active.deeds.append(["looked", "monitor"])
			ok(jobs.ready_to_close() and j.info.seen.size() == j.info.lamps.size(), "%s: %s" % [name_, jobs.checks()])
			if pi == all[0]:
				jobs.active.deeds.append(["shallow", pi])
				var r := jobs.close("masts")
				ok(r.total < 95 and r.notes.any(func(n: Array) -> bool: return "deep enough" in n[1]), "%s: a mistake costs points: %d" % [name_, r.total])
			else:
				var r := jobs.close("masts")
				ok(r.total >= 95 and is_zero_approx(r.parts), "%s: %d points, %.0f dollars of parts, %s" % [name_, r.total, r.parts, r.notes])
			s.awake = false
			var back := SignalSite.new(JSON.parse_string(plan), 36000.0)
			MastWork.put_up(back, JSON.parse_string(JSON.stringify(s.masts)))
			ok(back.masts == s.masts and back.d.poles[pi].p == s.d.poles[pi].p, "%s: it stands there after a save" % name_)
		ok(MastWork.next(s) < 0 and not Jobs.suits("masts", s), "%s: all new, and never again" % name_)
		jobs.practice = false
		MastWork.put_up(s, {})
		ok(same.call(over.call(), were) and s.masts.is_empty(), "%s: another career finds the old ones" % name_)
		s.fresh.clear()
		s.leds.clear()
	jobs.active = {}


func _swaps(jobs: Jobs, signals: Signals) -> void:
	var sorts := {}
	for s in signals.sites:
		if Hybrid.is_one(s.d):
			# There are no such calls to a beacon: its head is none of the sorts among the parts.
			ok(not HeadSwap.KINDS.any(func(k: String) -> bool: return Jobs.suits(k, s)), "%s: nobody is sent to change a head there" % s.d.name)
			continue
		for h: int in HeadSwap.all("head", s) + HeadSwap.all("walk_head", s):
			var r := HeadSwap.right(s, h)
			sorts.get_or_add("%s %s" % [r.type, r.mount], [s, h])
	ok(sorts.size() >= 8, "there are heads of %d sorts to change" % sorts.size())
	for name_: String in sorts:
		var s: SignalSite = sorts[name_][0]
		var h: int = sorts[name_][1]
		var kind := "head" if h >= 0 else "walk_head"
		var on := HeadSwap.lamps(s, h)
		var want := HeadSwap.right(s, h)
		jobs.heal(s)
		_run(s, 900)
		ok(s.cab.healthy(), "%s: %s is healthy before: %s" % [name_, s.d.name, s.cab.fault])
		Kit.reset()
		var j := jobs.make(kind, s)
		j.info.hurt = {"head": h, "what": "tilt", "part": 0}
		jobs.active = {}
		jobs.take(j)
		ok(s.broken.has(h) and not jobs.mended(j), "%s: it is broken" % name_)
		ok(HeadSwap.live(s, h), "%s: its wires are live" % name_)
		for ch in HeadSwap.channels(s, h):
			s.cab.lifted[ch] = true
		ok(not HeadSwap.live(s, h), "%s: and dead once they are lifted in the cabinet" % name_)
		s.cab.lifted.clear()
		HeadSwap.unwire(s, h)
		HeadSwap.lower(s, h)
		ok(HeadSwap.gone(s, h) and on.all(func(i: int) -> bool: return not s.lit(i)), "%s: with the old one down nothing is lit" % name_)
		for t: String in HeadSwap.LENSES:
			var q := want.merged({"type": t}, true)
			var same: bool = (t == "ped") == (h < 0) and (h < 0 or SignalSite.sections(t).size() == SignalSite.sections(want.type).size())
			ok((HeadSwap.refuses(s, h, q) == "") == same, "%s: %s %s" % [name_, t, "goes on" if same else "is refused"])
		if h >= 0:
			for m: String in HeadSwap.MOUNTS:
				ok((HeadSwap.refuses(s, h, want.merged({"mount": m}, true)) == "") == (m == want.mount), "%s: a bracket for %s" % [name_, m])
		# The wrong paint, with two of its wires crossed.
		HeadSwap.hang(s, h, want.merged({"body": "gray" if want.body != "gray" else "black"}, true))
		ok(HeadSwap.misfit(s, h) and not jobs.mended(j), "%s: another paint is not the right one" % name_)
		_swap(s, h, want)
		ok(not HeadSwap.misfit(s, h) and on.all(func(i: int) -> bool: return not s.lit(i) and s.leds.has(i)), "%s: the right one is dark until it has wires" % name_)
		HeadSwap.next_wire(s, h)
		for k in on.size():
			HeadSwap.join(s, h, k)
		HeadSwap.aim(s, h)
		ok(s.fresh[h].wires.size() == on.size() and s.dead_lamps().is_empty() and not jobs.mended(j), "%s: with crossed wires it isn't done" % name_)
		var wrong := 0
		var over := 0
		for i in 3000:
			_drive(s, i)
			s.tick()
			over += int(s.lit(on[0]) != (s.cab.lamp[s.lamps[on[0]].circuit] == 1))
			wrong += int(s.lit(on[0]) != (s.cab.lamp[s.lamps[on[1]].circuit] == 1))
		ok(over > 0 and wrong == 0 and s.cab.healthy(), "%s: the first light shows what the second should, and the cabinet notices nothing: %d %d %s %s at %s" % [name_, over, wrong, s.cab.fault, s.cab.fault_ch, s.d.name])
		ok(jobs.checks().any(func(q: Array) -> bool: return "wire" in q[0] and not q[1]), "%s: the list says so" % name_)
		# As another player gets it.
		var st: Dictionary = bytes_to_var(var_to_bytes(Share.site(s)))
		var twin := SignalSite.new(s.d, 36000.0)
		Fit.why = ""
		ok(Fit.site(twin, st), "%s: it is let in: %s" % [name_, Fit.why])
		ok(Share.into_site(twin, st) and twin.fresh == s.fresh and twin.lit(on[0]) == s.lit(on[0]), "%s: and is the same there" % name_)
		# What is made like it and cannot be is let in by nobody.
		for bad: Array in [["fresh", 150, {}], ["fresh", -150, {}], ["fresh", h, {"type": "x"}], ["fresh", h, {"type": "ped" if h >= 0 else "ball3"}], ["fresh", h, {"body": "x"}], ["fresh", h, {"plate": "x"}], ["fresh", h, {"off": 9.0}],
				["fresh", h, {"wires": [0]}], ["fresh", h, {"wires": range(on.size()).map(func(_k: int) -> int: return 4 if on.size() < 5 else -2)}],
				["broken", 150, {}], ["broken", h, {"what": "x"}], ["broken", h, {"part": 4 if on.size() < 5 else -1}], ["broken", h, {"stage": 5}]]:
			var odd: Dictionary = bytes_to_var(var_to_bytes(st))
			var whole: Dictionary = s.fresh[h] if bad[0] == "fresh" else {"what": "tilt", "part": 0, "stage": 0}
			odd.site.fresh = {}
			odd.site.broken = {}
			odd.site[bad[0]] = {bad[1]: whole.merged(bad[2], true)}
			var other := SignalSite.new(s.d, 36000.0)
			Share.into_site(other, odd)
			ok(other.fresh.is_empty() and other.broken.is_empty(), "%s: %s is passed over: %s %s" % [name_, bad, other.fresh, other.broken])
		for k in on.size():
			HeadSwap.take_off(s, h, k)
		HeadSwap.pick = 0
		for k in on.size():
			HeadSwap.join(s, h, k)
		ok(s.fresh[h].wires.is_empty() and jobs.mended(j) and on.all(func(i: int) -> bool: return HeadSwap.circuit(s, i) == s.lamps[i].circuit), "%s: every wire on its own light" % name_)
		jobs.active.deeds.append(["pulled", ["head_ball", "", {"broken": true}]])
		jobs.active.deeds.append(["fitted", ["head_ball", "", {"type": "head_ball", "new": true, "bad": {}}]])
		s.awake = true
		for k in 6000:
			if k % 50 == 0:
				for q in s.ctl.detectors:
					q.on = true
				for pj in s.d.peds.size():
					s.press_button(pj)
			s.tick()
			jobs._process(0.1)
		ok(j.info.seen.size() == on.size(), "%s: %d of %d lights were seen lit" % [name_, j.info.seen.size(), on.size()])
		jobs.active.deeds.append(["looked", "monitor"])
		ok(jobs.ready_to_close(), "%s can be closed: %s" % [name_, jobs.checks()])
		ok(kind in jobs.choices(), "%s: the report has it" % name_)
		jobs.practice = true
		var done := jobs.close(kind)
		jobs.practice = false
		ok(done.total >= 90, "%s: %d points, %s" % [name_, done.total, done.notes])
		s.awake = false
		# It stays, in a career as well.
		jobs.heal(s)
		ok(HeadSwap.done(s) == [h] and s.broken.is_empty(), "%s: the new one stays" % name_)
		var back := SignalSite.new(s.d, 36000.0)
		HeadSwap.put_up(back, JSON.parse_string(JSON.stringify(HeadSwap.done(s))))
		ok(back.fresh == s.fresh, "%s: also after a save" % name_)
		HeadSwap.put_up(back, [999, -999, "x", null])
		ok(back.fresh.is_empty(), "and a save with nonsense in it puts up nothing")
		# Given up halfway, somebody else sees to it.
		jobs.take(jobs.make(kind, s))
		_swap(s, h, want.merged({"body": "gray"}, true))
		jobs.give_up()
		ok(s.broken.is_empty() and HeadSwap.wrong(s, h).is_empty() and s.dead_lamps().is_empty(), "%s: given up, and all is well again" % name_)
		s.fresh.clear()
		s.leds.clear()
	for junk: Variant in [null, 5, {}, {"head": 900, "what": "tilt", "part": 0}, {"head": -900, "what": "tilt", "part": 0}, {"head": 0, "what": "nothing", "part": 0}, {"head": 0, "what": "visor", "part": 99}]:
		for kind: String in HeadSwap.KINDS:
			var s: SignalSite = sorts.values()[0][0]
			var v := HeadSwap.sane(kind, s, junk, jobs._rng)
			ok(HeadSwap.there(s, v.head) and v.part < HeadSwap.lamps(s, v.head).size() and (v.head >= 0) == (kind == "head"), "%s: %s comes out as something that can be" % [kind, junk])
	jobs.active = {}


## What the caller complains of must be there to see.
func _shows(kind: String, s: SignalSite) -> bool:
	match kind:
		"stop_time": return s.ctl.stop_time
		"police_flash", "door_flash", "controller_off", "card", "ls_open", "ls_short", "controller_dead", "supply", "monitor", "splice": return s.cab.mode == Cabinet.FLASH
		"card_dirty": return s.cab.mode == Cabinet.FLASH and s.cab.fault == "PROGRAM CARD" and s.cab.mmu.card
		"card_wrong":
			# It trips on the pair that belongs together, and a reset does not help.
			var pair: Array = s.cab.fault_ch.duplicate()
			pair.sort()
			s.cab.reset()
			_run(s, 1500)
			return pair == s.cab.pair_of_greens() and s.cab.fault == "CONFLICT" and s.cab.mode == Cabinet.FLASH
		"police_manual": return s.ctl.manual and s.cab.healthy()
		"power_dip": return s.cab.healthy() and s.ctl.log.any(func(e: Array) -> bool: return e[1] == "POWER UP") and s.cab.m_log.any(func(e: Array) -> bool: return e[1] == "LOW LINE")
		"free_run": return s.ctl.pattern == 0 and s.cab.healthy()
		"ped_recall":
			# A walk with nobody at the button.
			var q := int(s.ctl.prog.ped_recall.find(true))
			var walks := 0
			for k in 3000:
				_drive(s, k)
				s.tick()
				walks += int(s.ctl.ped[q] == Controller.WALK)
			return q > 0 and walks > 30
		"max_recall", "omit":
			var q := int((s.ctl.prog.max_recall if kind == "max_recall" else s.ctl.prog.omit).find(true))
			var green := 0
			for k in 4000:
				if kind == "omit":
					_drive(s, k)
				s.tick()
				green += int(s.ctl.out[q] & 4 != 0)
			return q > 0 and (green > 0) == (kind == "max_recall")
		"passage":
			var q := 4 if s.ctl.prog.passage[4] < 1.0 else 8
			return s.ctl.prog.in_use[q] and s.ctl.prog.passage[q] < 1.0 and s.cab.healthy()
		"contactor": return s.cab.mode == Cabinet.FLASH or s.cab.fault == "RED FAIL"
		"police_off", "ground", "surge", "breaker", "transfer": return s.cab.mode == Cabinet.DARK
		"led": return s.dead_lamps().size() == 1
		"housings": return s.cab.healthy() and s.renew.is_empty()
		"masts": return s.cab.healthy() and s.masts.is_empty()
		"borders": return s.cab.healthy() and s.strips.values().has(Strips.TODO)
		"relamp", "relamp_all": return s.cab.healthy() and s.dead_lamps().is_empty() and not LampKind.bulbs(s).is_empty()
		"led_part": return _part_dark(s)
		"walk_half":
			# One half of it dark, and the other half has to light still.
			var i := s.dead_lamps()[0]
			var pair: Array = s.ped_lamps[-1 - s.lamps[i].head]
			var lit := [0, 0]
			for k in 6000:
				_drive(s, k)
				if k % 50 == 0:
					s.press_button(-1 - s.lamps[i].head)
				s.tick()
				for n_ in 2:
					lit[n_] += int(s.lit(pair[n_]))
			return s.dead_lamps().size() == 1 and lit[pair.find(i)] == 0 and lit[1 - pair.find(i)] > 0
		"count_dark", "count_wrong": return _counts(kind, s)
		"walk_led": return s.dead_lamps().size() == 2 and s.dead_lamps().all(func(i: int) -> bool: return s.lamps[i].head < 0)
		"relay_open": return s.cab.fault == "RED FAIL" and s.cab.fault_ch == s.cab.on_relay(s.cab.ftr.find_custom(func(q: Dictionary) -> bool: return not q.bad.is_empty()))
		"supply_weak":
			# It goes out and comes back with nobody touching it.
			var was := s.cab.m_log.size()
			var modes := {}
			for i in 1800:
				s.tick()
				modes[s.cab.mode] = true
			return s.cab.m_log.size() >= was + 2 and s.cab.m_log.slice(was).all(func(e: Array) -> bool: return e[1] == "24V-1") and modes.has(Cabinet.NORMAL) and modes.has(Cabinet.FLASH)
		"flasher", "relay_flash":
			# It runs, and in flash some street has no light at all.
			var ran := s.cab.healthy()
			s.cab.sw.flash = true
			_run(s, 30)
			var dark := range(1, 17).filter(func(ch: int) -> bool: return s.cab.used[ch] and s.cab.flash_prog[ch] > 0 and s.cab.t - s.cab.last_lit[ch * 3 + s.cab.flash_prog[ch] - 1] > 2.0)
			var told := dark.all(func(ch: int) -> bool: return not s.cab.flashes(ch))
			s.cab.sw.flash = false
			return ran and told and not dark.is_empty() and (kind == "flasher" or dark.size() <= 2)
		"turned": return not s.turned.is_empty()
		"head", "walk_head": return s.broken.size() == 1 and s.cab.healthy()
		"button_dead", "button_stuck", "button_wire": return not s.stuck_button.is_empty()
		"clock": return absf(s.ctl.clock_error) > 3600.0
		"evp_stuck": return s.ctl.pre > 0 or s.ctl.log.any(func(e: Variant) -> bool: return "PREEMPT" in str(e))
		"rail_stuck": return s.ctl.rail_st == Controller.TRAIN_DWELL
		"yellow", "ped", "walk_short", "rail_short", "bike_min": return not s.ctl.audit().is_empty()
		"cam_dead", "cam_dirty", "radar_dead", "fish_dead", "puck_hub", "cam_aim", "radar_aim", "zones", "puck_flat":
			# A device that has failed calls all the time. One that looks at the wrong place never does.
			var held: bool = kind in ["cam_dead", "cam_dirty", "radar_dead", "fish_dead", "puck_hub"]
			var mine := s.ctl.detectors.filter(func(q: Dictionary) -> bool: return q.get("flat", false) if kind == "puck_flat" else s.sensors[q.sensor].bad != "")
			for q in s.ctl.detectors:
				q.on = not held
			s.tick()
			return s.blind() and not mine.is_empty() and mine.all(func(q: Dictionary) -> bool: return q.on == held)
		"pole": return not s.fallen.is_empty()
	return true


func _mend(kind: String, s: SignalSite, j: Dictionary) -> void:
	var c := s.cab
	var p := FrontPanel.make(s)
	match kind:
		"stop_time": c.sw.stop_time = "AUTO"
		"police_flash": c.sw.police_flash = false
		"police_off": c.sw.police_signals = true
		"controller_off":
			c.sw.controller = true
			if j.info.has("clock"):
				_run(s, 200)
				_page(p, "clock")
				_type(p, "SYNC NOW", "")
		"card": c.mmu.card = true
		"card_dirty", "card_wrong":
			c.reset()
			c.program_card()
		"door_flash": c.sw.flash = false
		"police_manual": c.sw.police_manual = false
		"breaker": c.breaker.signal = true
		"transfer": c.inlet = "LINE"
		"power_dip":
			j.info.monitor = true
			j.info.log = true
		"free_run":
			_page(p, "coord")
			for k in 2:
				if s.ctl.prog.mode != "TOD":
					_type(p, "MODE", "")
		"walk_short":
			_page(p, "peds")
			for q: int in Controller.PEDS:
				if s.ctl.prog.ped_use[q]:
					_type(p, "WALK %d" % q, "7")
		"ped_recall":
			_page(p, "peds")
			_type(p, "RECALL %d" % j.info.phase, "1")
		"max_recall", "omit":
			_page(p, "options")
			_type(p, "%s %d" % ["MAX RECALL" if kind == "max_recall" else "OMIT", j.info.phase], "1")
		"passage":
			_page(p, "timing")
			_type(p, "%s %d" % ["GAP,EXT" if p is RackPanel else "PASSAGE", j.info.phase], str(roundi(j.info.was * 10.0)))
		"ls_open", "ls_short": c.ls[j.info.phase].bad = {}
		"controller_dead":
			c.unit.bad = {}
			s.ctl.prog = Controller.blank()
			_run(s, 60)
			_page(p, "load")
			_type(p, "LOAD NOW", "")
			s.ctl.power_up()
		"supply", "supply_weak": c.supply.bad = {}
		"relay_open", "relay_flash": c.ftr[j.info.relay].bad = {}
		"contactor": c.contactor.bad = {}
		"monitor": c.mmu.bad = {}
		"surge":
			c.breaker.main = true
			_run(s, 3)
			ok(not c.breaker.main, "MAIN will not hold on a burnt surge protector")
			c.surge.in = false
			ok(not Jobs._parts_in(c), "a new one has to go in where the burnt one came out")
			c.surge.in = true
			c.surge.bad = {}
			c.breaker.main = true
		"led", "led_part", "walk_led", "walk_half", "count_dark", "count_wrong":
			for i in s.dead_lamps():
				s.lamps[i].bad = ""
		"relamp", "relamp_all":
			for i: int in j.info.lamps:
				s.leds[i] = true
		"housings": Renewal.order(s, "black", "border")
		"masts": s.masts = MastWork.blank()
		"borders":
			for h: int in j.info.plates:
				s.strips[h] = Strips.ON
		"flasher": c.flasher.bad = {}
		"turned": s.turned.clear()
		"head", "walk_head":
			var h: int = j.info.hurt.head
			_swap(s, h, HeadSwap.right(s, h))
			for k in HeadSwap.lamps(s, h).size():
				HeadSwap.join(s, h, k)
			HeadSwap.aim(s, h)
		"button_dead", "button_stuck", "button_wire": s.stuck_button.clear()
		"clock":
			_page(p, "clock")
			_type(p, "SYNC NOW", "")
		"yellow":
			# Typed in at the panel, phase by phase.
			_page(p, "timing")
			for f: Array in [["YELLOW", "yellow"], ["RED CLR", "red"]]:
				for q in range(1, 9):
					if s.ctl.prog.in_use[q] and s.ctl.prog.speed[q] > 0:
						var v: float = Controller.ite_yellow(s.ctl.prog.speed[q]) if f[1] == "yellow" else (Controller.ite_red(s.ctl.prog.speed[q], s.ctl.prog.width_ft[q]) if s.ctl.prog.width_ft[q] > 0 else s.ctl.prog.red[q])
						_type(p, "%s %d" % [f[0], q], str(roundi(v * 10.0)))
		"ped":
			_page(p, "peds")
			for q: int in Controller.PEDS:
				if s.ctl.prog.ped_use[q]:
					_type(p, "PED CLR %d" % q, str(ceili(s.ctl.prog.crossing_ft[q] / 3.5)))
		"bike_min":
			_page(p, "timing")
			for q in range(1, 9):
				if s.ctl.prog.bike_need[q] > 0.0:
					_type(p, "BIKE MN %d" % q, str(ceili(s.ctl.prog.bike_need[q])))
		"split":
			_page(p, "timing")
			for q: int in [1, 5]:
				if s.ctl.prog.in_use[q]:
					_type(p, "MAX 1 %d" % q, "18")
		"evp_dead": c.evp.bad = {}
		"evp_stuck": s.evp_bad.clear()
		"rail_stuck": c.link.bad = {}
		"rail_short":
			_page(p, "preempt")
			_type(p, "TRACK GRN", str(roundi(s.ctl.prog.rail_need)))
		"cam_dead", "cam_dirty", "cam_aim", "radar_aim", "radar_dead", "fish_dead", "puck_hub": s.sensors[j.info.sensor].bad = ""
		"zones":
			ok(not Sensors.save_zones(s, j.info.sensor), "zones off the lanes are not good")
			s.sensors[j.info.sensor].shift = Vector2(0.5, -0.5)
			ok(Sensors.save_zones(s, j.info.sensor), "zones on the lanes are good")
		"puck_flat": s.ctl.detectors[j.info.det].flat = false
		"det_card": c.cards[j.info.card].bad = {}
		"loop":
			var d: Dictionary = s.ctl.detectors[j.info.det]
			d.failed = true
			_page(p, "options")
			_type(p, "MIN RECALL %d" % d.phase, "1")
		"splice", "ground":
			s.splice()
			c.breaker.signal = true
		"pole": s.stand_up(j.info.pole)


## One call is not always the same: what is behind it, and what else was wrong all along.
func _two_things(jobs: Jobs, signals: Signals) -> void:
	var seen := {}
	for kind: String in ["controller_off", "supply", "yellow"]:
		var list := signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits(kind, q) and q.d.coordinated)
		for i in 30:
			var s: SignalSite = list[i * 13 % list.size()]
			jobs.active = jobs.make(kind, s)
			var was := s.ctl.prog.duplicate(true)
			jobs.inject(jobs.active)
			match kind:
				"controller_off":
					seen["clock" if jobs.active.info.has("clock") else "no clock"] = true
					if jobs.active.info.has("clock"):
						ok(jobs.checks().all(func(q: Array) -> bool: return not "clock" in q[0]), "the clock isn't named before the switch is found")
						s.cab.sw.controller = true
						ok(jobs.mended(jobs.active) and jobs.checks().any(func(q: Array) -> bool: return "clock" in q[0] and not q[1]) and not jobs.ready_to_close(), "%s: with the switch on, its clock is still wrong" % s.d.name)
						s.ctl.clock_error = 0.0
						ok(jobs.checks().any(func(q: Array) -> bool: return "clock" in q[0] and q[1]), "and right again")
				"supply": seen["%d V" % int(s.cab.supply.bad.get("low", 0))] = true
				"yellow":
					var off := {}
					for e: Array in s.ctl.audit():
						off[e[1]] = true
					ok(not off.is_empty() and was.yellow != null, "%s: something is too short" % s.d.name)
					seen["+".join(off.keys())] = true
			jobs.active = {}
			jobs.heal(s)
	ok(seen.size() >= 8, "one kind of call has more than one thing behind it: %s" % [seen.keys()])
	# A card that was made for another signal goes, and the pairs are right again.
	var s: SignalSite = signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("card_wrong", q))[0]
	var pairs := s.cab.permit.duplicate()
	jobs.active = jobs.make("card_wrong", s)
	jobs.inject(jobs.active)
	ok(s.cab.permit.size() == pairs.size() - 1 and s.cab.permit.keys().all(func(k: String) -> bool: return pairs.has(k)), "a wrong card never allows more than the right one")
	ok(not jobs.mended(jobs.active) and not Jobs._parts_good(s.cab), "a card that is in and wrong is a fault")
	jobs.give_up()
	ok(s.cab.permit == pairs and s.cab.card_bad == "", "and given up, the signal has its own card again")


## Gets to a page by the keys, from wherever it is.
func _page(p: FrontPanel, name_: String) -> void:
	p.key("MAIN")
	for k in p.places()[name_]:
		p.key(k)
	ok(p.path == p.places()[name_], "the keys reach the %s page" % name_)


func _type(p: FrontPanel, field: String, digits: String) -> void:
	p.lines()
	for i in p._f.size():
		if p._f[i].name == field:
			p.cursor = i
			for k in digits:
				p.key(k)
			if p._f[i].kind != "flag":
				p.key("ENTER")
			return
	ok(false, "no field " + field)
