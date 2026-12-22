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
		ok(list.size() > 5, "%s suits %d signals" % [kind, list.size()])
		for i in 5:
			var s: SignalSite = list[(i * 37 + ki * 11) % list.size()]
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
	print("jobs %d/%d: %d checks, %d failed" % [part + 1, parts, n, bad])
	get_tree().quit(1 if bad else 0)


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
		"police_off", "ground": return s.cab.mode == Cabinet.DARK
		"led": return s.dead_lamps().size() == 1
		"turned": return not s.turned.is_empty()
		"button_dead", "button_stuck": return not s.stuck_button.is_empty()
		"clock": return absf(s.ctl.clock_error) > 3600.0
		"yellow", "ped": return not s.ctl.audit().is_empty()
		"pole": return not s.fallen.is_empty()
	return true


func _mend(kind: String, s: SignalSite, j: Dictionary) -> void:
	var c := s.cab
	var p := FrontPanel.new(s)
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
			for k in ["MAIN", "9", "3"]:
				p.key(k)
			p.key("ENTER")
			s.ctl.power_up()
		"supply": c.supply.bad = {}
		"contactor": c.contactor.bad = {}
		"monitor": c.mmu.bad = {}
		"led": s.lamps[s.dead_lamps()[0]].bad = ""
		"turned": s.turned.clear()
		"button_dead", "button_stuck": s.stuck_button.clear()
		"clock":
			for k in ["MAIN", "5", "1", "DATA", "ENTER"]:
				p.key(k)
		"yellow":
			# Typed in at the panel, phase by phase.
			p.key("MAIN"); p.key("2"); p.key("1")
			for f: Array in [["YELLOW", "yellow"], ["RED CLR", "red"]]:
				for q in range(1, 9):
					if s.ctl.prog.in_use[q] and s.ctl.prog.speed[q] > 0:
						var v: float = Controller.ite_yellow(s.ctl.prog.speed[q]) if f[1] == "yellow" else (Controller.ite_red(s.ctl.prog.speed[q], s.ctl.prog.width_ft[q]) if s.ctl.prog.width_ft[q] > 0 else s.ctl.prog.red[q])
						_type(p, "%s %d" % [f[0], q], str(roundi(v * 10.0)))
		"ped":
			p.key("MAIN"); p.key("2"); p.key("2")
			for q: int in Controller.PEDS:
				if s.ctl.prog.ped_use[q]:
					_type(p, "PED CLR %d" % q, str(ceili(s.ctl.prog.crossing_ft[q] / 3.5)))
		"split":
			p.key("MAIN"); p.key("2"); p.key("1")
			for q: int in [1, 5]:
				if s.ctl.prog.in_use[q]:
					_type(p, "MAX 1 %d" % q, "18")
		"det_card": c.cards[j.info.card].bad = {}
		"loop":
			var d: Dictionary = s.ctl.detectors[j.info.det]
			d.failed = true
			p.key("MAIN"); p.key("2"); p.key("3")
			_type(p, "MIN RECALL %d" % d.phase, "0")
		"splice", "ground":
			s.bad_splice = -1
			c.shorts.clear()
			c.grounded.clear()
			c.breaker.signal = true
		"pole": s.stand_up(j.info.pole)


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
