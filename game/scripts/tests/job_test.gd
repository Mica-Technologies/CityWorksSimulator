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
	jobs._rng.seed = 7 + part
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
			ok(_shows(kind, s), "%s shows at %s (%s %s)" % [kind, s.d.name, s.cab.fault, s.cab.mode])
			ok(not (jobs.mended(j) and s.dead_lamps().is_empty()), "%s is not done before it is mended" % kind)
			_mend(kind, s, j)
			if s.cab.m_state == Cabinet.M_FAULT:
				s.cab.reset()
			_run(s, 1500)
			ok(jobs.mended(j) and s.cab.healthy() and s.dead_lamps().is_empty() and _switches(s), "%s mended at %s: %s %s" % [kind, s.d.name, s.cab.fault, s.ctl.audit()])
			jobs.heal(s)
			_run(s, 900)
			ok(s.cab.healthy(), "%s healed at %s" % [kind, s.d.name])
	if part == 0:
		_pages(signals)
		_two_faults(signals)
		_near_by(jobs, signals)
		_pockets()
		_kept()
		_every_signal(jobs, signals)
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


func _kept() -> void:
	var path := "user://test_%d.json" % OS.get_process_id()
	for text: String in ["one, and rather longer", "two"]:
		Saves.write(path, text)
		ok(Saves.read(path) == text, "a save replaces the one before")
	ok(not FileAccess.file_exists(path + ".new"), "and leaves nothing beside it")
	DirAccess.remove_absolute(path)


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


func _run(s: SignalSite, ticks: int) -> void:
	for i in ticks:
		if i % 9 == 0:
			for q in s.ctl.detectors:
				q.on = randf() < 0.3
		s.tick()


func _switches(s: SignalSite) -> bool:
	var w := s.cab.sw
	return w.controller and w.stop_time == "AUTO" and not w.flash and not w.police_flash and w.police_signals


## What the caller complains of must be there to see.
func _shows(kind: String, s: SignalSite) -> bool:
	match kind:
		"stop_time": return s.ctl.stop_time
		"police_flash", "controller_off", "card", "ls_open", "ls_short", "controller_dead", "supply", "monitor", "splice": return s.cab.mode == Cabinet.FLASH
		"contactor": return s.cab.mode == Cabinet.FLASH or s.cab.fault == "RED FAIL"
		"police_off", "ground", "surge": return s.cab.mode == Cabinet.DARK
		"led": return s.dead_lamps().size() == 1
		"turned": return not s.turned.is_empty()
		"button_dead", "button_stuck": return not s.stuck_button.is_empty()
		"clock": return absf(s.ctl.clock_error) > 3600.0
		"evp_stuck": return s.ctl.pre > 0 or s.ctl.log.any(func(e: Variant) -> bool: return "PREEMPT" in str(e))
		"rail_stuck": return s.ctl.rail_st == Controller.TRAIN_DWELL
		"yellow", "ped", "rail_short", "bike_min": return not s.ctl.audit().is_empty()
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
		"controller_off": c.sw.controller = true
		"card": c.mmu.card = true
		"ls_open", "ls_short": c.ls[j.info.phase].bad = {}
		"controller_dead":
			c.unit.bad = {}
			s.ctl.prog = Controller.blank()
			_run(s, 60)
			_page(p, "load")
			_type(p, "LOAD NOW", "")
			s.ctl.power_up()
		"supply": c.supply.bad = {}
		"contactor": c.contactor.bad = {}
		"monitor": c.mmu.bad = {}
		"surge":
			c.breaker.main = true
			_run(s, 3)
			ok(not c.breaker.main, "MAIN will not hold on a burnt surge protector")
			c.surge.bad = {}
			c.breaker.main = true
		"led": s.lamps[s.dead_lamps()[0]].bad = ""
		"turned": s.turned.clear()
		"button_dead", "button_stuck": s.stuck_button.clear()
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
