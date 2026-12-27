extends Node
## Tests of the timing studies with no scene: every street that can be retimed, its plans and its simulation.
##   godot --headless --path game res://scenes/timing_test.tscn -- --test --part=<0 to 3>

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


## A drive with the new plan is told beside the one with the old, the same way down the street.
func _runs() -> void:
	var one := func(up: bool, secs: float, stops: int, good: bool, was: bool) -> Dictionary: return {"up": up, "secs": secs, "stops": stops, "good": good, "was": was}
	check(Projects.run_says(one.call(true, 125.0, 1, true, false)) == "2:05 with 1 stop", "a run is told in minutes and stops")
	var runs := [one.call(true, 185.0, 4, false, true), one.call(false, 99.0, 0, false, true)]
	check("compare" in Projects.against(runs), "the first run is there to compare with")
	runs.append(one.call(true, 125.0, 1, true, false))
	check(Projects.against(runs) == "With the old plan it took 3:05 with 4 stops.", "the same way, before and after: %s" % Projects.against(runs))
	check(Projects.against([runs[2]]) == "", "nothing to compare with, nothing said")


func _ready() -> void:
	var part := int(GameState.args.get("part", "0"))
	var map: Dictionary = Maps.all()[0]
	var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(map.dir.path_join("world.json")))
	var signals := Signals.new()
	signals.setup(net, 36000.0)
	var all := Corridor.find(net, signals)
	if part == 0:
		_clocks(signals)
		_given_up(all[0])
		_runs()
	if part == 0:
		print(all.size(), " streets: ", ", ".join(all.map(func(c: Corridor) -> String: return "%s (%d)" % [c.title(), c.sites.size()])))
	if part == 0:
		var arms := 0
		var damped: Array[int] = []
		for i in signals.sites.size():
			for p: Dictionary in signals.sites[i].d.poles:
				for a: Dictionary in p.arms:
					arms += 1
					if SignalSite.damped(signals.sites[i].id, signals.sites[i].d, a):
						damped.append(i)
		print("%d of %d arms have dampers: signals %s" % [damped.size(), arms, damped])
		check(damped.size() > arms * 0.05 and damped.size() < arms * 0.10, "five to ten arms in a hundred have dampers")
	check(all.size() >= 12, "there are streets to time (%d)" % all.size())
	var better := 0
	var tried := 0
	for n in all.size():
		if n % 4 != part:
			continue
		var c := all[n]
		check(c.up.size() == c.sites.size() and c.down.size() == c.sites.size(), "%s: a phase each way" % c.title())
		var period := n % 3
		var vols := range(c.sites.size()).map(func(i: int) -> Dictionary: return c.demand(i, period))
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		var was := c.current(period)
		c.spoil(was, vols, rng)
		var t0 := Time.get_ticks_msec()
		var least := c.least_cycle()
		var plans := c.cycles(maxf(least, was[0].cycle)).map(func(x: float) -> Array: return c.suggest(x, vols))
		var t1 := Time.get_ticks_msec()
		for now: Array in plans:
			for i in now.size():
				var k := Controller.new()
				k.prog = c.sites[i].ctl.prog.duplicate(true)
				k.prog.patterns = [now[i]]
				check(k.check_plan(1) == "", "%s: the plan for %s runs: %s" % [c.title(), c.sites[i].d.name, k.check_plan(1)])
		var bad := CorridorSim.new(c, period, was, vols)
		var sims := plans.map(func(p: Array) -> CorridorSim: return CorridorSim.new(c, period, p, vols))
		var work := (sims + [bad]).map(func(s: CorridorSim) -> int: return WorkerThreadPool.add_task(First.of("study", s.run)))
		for id: int in work:
			WorkerThreadPool.wait_for_task_completion(id)
		var pick := 0
		for i in sims.size():
			if sims[i].result.index < sims[pick].result.index:
				pick = i
		var good: CorridorSim = sims[pick]
		var now: Array = plans[pick]
		var t2 := Time.get_ticks_msec()
		tried += 1
		if good.result.index < bad.result.index:
			better += 1
		var line := func(r: Dictionary) -> String: return "index %.1f delay %.0f street %.0f side %.0f stops %.1f (%d + %d + %d cars)" % [r.index, r.delay, r.street, r.side.delay, r.stops, r.up.n, r.down.n, r.side.n]
		print("%s, %s: least cycle %d, bands %s, %s -> %s, %d + %d ms" % [c.title(), Corridor.PERIODS[period][0], least, c.bands(now), line.call(bad.result), line.call(good.result), t1 - t0, t2 - t1])
		for i in c.sites.size():
			for q: int in good.result.phases[i]:
				var b: Dictionary = good.result.phases[i][q]
				if b.n > 5 and b.delay / b.n > 65.0:
					var p: Dictionary = c.sites[i].ctl.prog
					var g: float = now[i].splits[q] - p.yellow[q] - p.red[q]
					print("    slow: %s ph %d%s, %d/h in %d lanes, split %d of %s, full %.2f, waits %d, longest queue %d" % [c._cross(i), q, " fya" if p.fya[q] else "", vols[i][q], c.lanes(i, q), now[i].splits[q], now[i].splits.slice(1), vols[i][q] / (1750.0 * c.lanes(i, q) * g / now[i].cycle), b.delay / b.n, b.most])
		check(good.result.up.n > 40 and good.result.down.n > 40, "%s: traffic flows" % c.title())
	check(better >= tried * 0.8, "a good plan beats a poor one (%d of %d)" % [better, tried])
	print("timing %d: %d checks, %d failed" % [part, checks, fails])
	signals.free()
	get_tree().quit(1 if fails else 0)


## Signals that come awake together are run forward one after another, and all come out on the same second.
func _clocks(signals: Signals) -> void:
	signals.awake.clear()
	for s in signals.sites.slice(0, 6):
		s.awake = true
		s.catch_up = 300
		s.ctl.clock = fposmod(signals.clock - 30.0, 86400.0)
		signals.awake.append(s)
	for s in signals.awake.duplicate():
		while s.catch_up > 0:
			signals.run_ahead(s, 60)
			signals.step()
	var off := signals.awake.map(func(s: SignalSite) -> float: return absf(s.ctl.clock - signals.clock))
	check(off.max() < 0.15, "every signal keeps the city's time after catching up: %s" % [off])
	signals.awake[0].catch_up = 100
	signals.set_clock(50000.0)
	check(absf(signals.awake[0].ctl.clock - 49990.0) < 0.1 and absf(signals.awake[1].ctl.clock - 50000.0) < 0.1, "and after the clock is moved")
	for s in signals.awake:
		s.awake = false
		s.catch_up = 0
	signals.awake.clear()


## A study that is given up leaves the street as it was: an earlier study's plans, and a fault in a unit.
func _given_up(c: Corridor) -> void:
	var p := Projects.new()
	p.streets = [c]
	var s := c.sites[0]
	var n: int = Corridor.PERIODS[0][1]
	s.filed[n] = s.ctl.prog.patterns[n - 1].duplicate(true)
	s.filed[n].offset = 33.0
	s.reload_program()
	var yellow: float = s.ctl.prog.yellow[2]
	s.ctl.prog.yellow[2] = 3.0
	var was := c.sites.map(func(q: SignalSite) -> Dictionary: return q.ctl.prog.patterns[n - 1].duplicate(true))
	p.take(p.make(c, 0))
	# With every signal still on what it had.
	check(p.all_in() and p.as_it_was() and not p.at_work(), "a drive before anything is changed is not the check of the new plan")
	p.active.plans[0].offset = fposmod(p.active.plans[0].offset + 9.0, p.active.plans[0].cycle)
	check(not p.at_work() and p.as_it_was(), "nor is one while the plan is only on paper")
	p.load_here(0)
	check(p.at_work() and not p.as_it_was(), "it is once the signals have it")
	p.active.plans = p.active.was.duplicate(true)
	p.load_here(0)
	p.try_out()
	check(p._sims.all(p._wanted), "what is run for a study is wanted")
	p.active.plans[0].offset += 7.0
	check(p._wanted(p._sims[0]) and not p._wanted(p._sims[1]), "but not the result for a plan that has been changed since")
	p.give_up()
	p.take(p.make(c, 0))
	check(not p._wanted(p._sims[0]), "nor what was run for the study before")
	p.give_up()
	check(s.filed.get(n, {}).get("offset", -1.0) == 33.0 and c.sites[1].filed.is_empty(), "giving up a study keeps the plan of an earlier one on file")
	check(c.sites.map(func(q: SignalSite) -> Dictionary: return q.ctl.prog.patterns[n - 1]) == was, "and every signal runs what it ran")
	check(s.ctl.prog.yellow[2] == 3.0, "and it does not mend a unit")
	for q: Array in p._sims:
		WorkerThreadPool.wait_for_task_completion(q[2])
	p._sims.clear()
	p.free()
	s.filed.clear()
	s.reload_program()
	check(s.ctl.prog.yellow[2] == yellow, "loading the sheet does")
