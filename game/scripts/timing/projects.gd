class_name Projects
extends Node
## Timing studies: a street runs badly at one time of day. Count its traffic, make a plan, try it on paper,
## load it into the signals, and drive it. A study runs beside the repair calls and may take days.

signal changed

const FILE := "user://studies.json"
const NEAR := 75.0             # metres from a signal at which it can be counted or loaded
const MARKS := {"delay": 45, "count": 15, "load": 15, "drive": 15, "side": 10}

var game: Game
var streets: Array[Corridor] = []
var offer := {}
var active := {}
var _rng := RandomNumberGenerator.new()
var _run := {}
var _elsewhere := {}               # the plans on other maps, as they were saved
var _sims: Array = []           # [CorridorSim, what it is for, task id, the study]


func setup(g: Game) -> void:
	game = g
	streets = Corridor.find(g.main.world.net, g.signals)
	_rng.randomize()


func find_one() -> void:
	if streets.is_empty() or not offer.is_empty() or not active.is_empty():
		return
	offer = make(streets[_rng.randi() % streets.size()], [0, 2, 1][_rng.randi() % 3])
	changed.emit()


func make(c: Corridor, period: int) -> Dictionary:
	# The busiest signal is the one worth counting by hand; another has lost its radio.
	var busy := 0
	var most := 0.0
	for i in c.sites.size():
		var n := 0.0
		for v: float in c.demand(i, period).values():
			n += v
		if n > most:
			most = n
			busy = i
	var mute := (busy + 1 + _rng.randi() % (c.sites.size() - 1)) % c.sites.size()
	return {"street": c, "period": period, "busy": busy, "mute": mute, "counted": {}, "plans": [], "was": [], "old": [], "sent": {}, "before": {}, "test": {}, "after": {}, "par": {}, "runs": [], "pay": 1200 + 450 * c.sites.size()}


func take(o: Dictionary) -> void:
	offer = {}
	active = o
	var c: Corridor = o.street
	var plans := c.current(o.period)
	c.spoil(plans, truth(), _rng)
	# What was there before, on file and in the unit, in case the study is given up.
	var n: int = Corridor.PERIODS[o.period][1]
	o.old = c.sites.map(func(s: SignalSite) -> Array: return [s.filed.get(n), s.ctl.prog.patterns[n - 1].duplicate(true) if s.ctl.prog.patterns.size() >= n else null])
	for i in plans.size():
		_store(i, plans[i])
	o.was = plans.duplicate(true)
	o.plans = plans.duplicate(true)
	_simulate("before", o.was, truth())
	changed.emit()


func give_up() -> void:
	if active.is_empty():
		return
	# The street goes back to the plans it had. Nothing else in the units is touched.
	var n: int = Corridor.PERIODS[active.period][1]
	for i in active.old.size():
		var s: SignalSite = active.street.sites[i]
		s.filed.erase(n)
		if active.old[i][0] != null:
			s.filed[n] = active.old[i][0]
		if active.old[i][1] != null and s.ctl.prog.patterns.size() >= n:
			s.ctl.prog.patterns[n - 1] = active.old[i][1]
	active = {}
	changed.emit()


## Puts a plan into a signal and on file.
func _store(i: int, pl: Dictionary) -> void:
	var s: SignalSite = active.street.sites[i]
	var n: int = Corridor.PERIODS[active.period][1]
	s.filed[n] = pl.duplicate(true)
	if s.ctl.prog.patterns.size() >= n:
		s.ctl.prog.patterns[n - 1] = pl.duplicate(true)


# ---------------------------------------------------------------- numbers

## Today's traffic, which only a count or a simulation of the real street sees.
func truth() -> Array:
	return range(active.street.sites.size()).map(func(i: int) -> Dictionary: return active.street.demand(i, active.period))


## What is known: today's figures where it has been counted, last year's elsewhere.
func known() -> Array:
	return range(active.street.sites.size()).map(func(i: int) -> Dictionary: return active.street.demand(i, active.period, not active.counted.has(i)))


func here(i: int) -> bool:
	return active.street.sites[i].at.distance_to(game.player.global_position) < NEAR


## An hour at the corner with the counter.
func count(i: int) -> void:
	active.counted[i] = true
	game.pass_time(60.0)
	changed.emit()


## How full each phase would be, 1.0 being all it can take.
func fullness(i: int) -> Dictionary:
	var c: Corridor = active.street
	var p: Dictionary = c.sites[i].ctl.prog
	var pl: Dictionary = active.plans[i]
	var out := {}
	var vol: Dictionary = known()[i]
	for q: int in vol:
		if p.in_use[q]:
			var green: float = pl.splits[q] - p.yellow[q] - p.red[q]
			var most := 1750.0 * c.lanes(i, q) * maxf(green, 0.0) / maxf(pl.cycle, 1.0)
			if p.fya[q]:
				most += 220.0
			out[q] = vol[q] / maxf(most, 1.0)
	return out


func suggest(cycle: float) -> Array:
	var lean: float = [0.5, 0.5, 0.5][active.period]
	return active.street.suggest(cycle, known(), lean)


func best_offsets() -> void:
	active.plans = active.street.best_offsets(active.plans)
	active.test = {}
	changed.emit()


func same_cycle() -> bool:
	return active.plans.all(func(p: Dictionary) -> bool: return absf(p.cycle - active.plans[0].cycle) < 0.1)


# ---------------------------------------------------------------- the simulation, out of the way

func busy() -> bool:
	return not _sims.is_empty()


func try_out() -> void:
	active.test = {}
	_simulate("test", active.plans, known())
	changed.emit()


func _simulate(what: String, plans: Array, vols: Array) -> void:
	var sim := CorridorSim.new(active.street, active.period, plans.duplicate(true), vols)
	_sims.append([sim, what, WorkerThreadPool.add_task(First.of("study", sim.run)), active])


func _exit_tree() -> void:
	for q: Array in _sims:
		WorkerThreadPool.wait_for_task_completion(q[2])


## Whether a result is still about what is on the page: not if the study has been given up meanwhile, nor if
## the plan was changed while it ran.
func _wanted(q: Array) -> bool:
	return not active.is_empty() and is_same(q[3], active) and (q[1] != "test" or q[0].plans == active.plans)


func _process(_d: float) -> void:
	for q: Array in _sims.duplicate():
		if WorkerThreadPool.is_task_completed(q[2]):
			WorkerThreadPool.wait_for_task_completion(q[2])
			_sims.erase(q)
			if _wanted(q):
				# Of several tries at the best that can be done, the best one counts.
				if q[1] != "par" or active.par.is_empty() or q[0].result.index < active.par.index:
					active[q[1]] = q[0].result
				changed.emit()
	if not active.is_empty():
		_follow()


# ---------------------------------------------------------------- into the signals

func current_in(i: int) -> bool:
	var pl: Dictionary = active.street.current(active.period)[i]
	var want: Dictionary = active.plans[i]
	if absf(pl.cycle - want.cycle) > 0.1 or absf(fposmod(pl.offset - want.offset + 5.0, want.cycle) - 5.0) > 1.1:
		return false
	for q in range(1, 9):
		if absf(float(pl.splits[q]) - float(want.splits[q])) > 1.1:
			return false
	return true


func valid() -> String:
	for i in active.plans.size():
		var k := Controller.new()
		k.prog = active.street.sites[i].ctl.prog.duplicate(true)
		k.prog.patterns = [active.plans[i]]
		var why := k.check_plan(1)
		if why != "":
			return "%s: %s" % [active.street._cross(i), why.to_lower()]
	return "" if same_cycle() else "All the signals need the same cycle, or they drift apart."


## Over the city's network, to every signal that answers.
func send() -> void:
	for i in active.plans.size():
		if i != active.mute:
			_store(i, active.plans[i])
	changed.emit()


## From the laptop, at the open cabinet.
func load_here(i: int) -> void:
	_store(i, active.plans[i])
	changed.emit()


func all_in() -> bool:
	return range(active.plans.size()).all(func(i: int) -> bool: return current_in(i))


# ---------------------------------------------------------------- the drive

func in_period() -> bool:
	var m := game.signals.clock / 60.0
	return m >= [360.0, 570.0, 900.0][active.period] and m < [540.0, 870.0, 1110.0][active.period]


func wait_for_period() -> void:
	game.pass_time(fposmod(Corridor.PERIODS[active.period][2] - game.signals.clock / 60.0, 1440.0))
	changed.emit()


## Follows the truck along the street, and keeps a run that goes from one end to the other.
func _follow() -> void:
	var c: Corridor = active.street
	var x := c.along(game.truck.global_position) if game.player.truck else -1.0
	if x < 0.0:
		if not _run.is_empty() and game.signals.clock - _run.last > 25.0:
			_run = {}
		return
	var now := game.signals.clock
	if _run.is_empty():
		_run = {"from": x, "t0": now, "last": now, "stops": 0, "still": false, "trace": PackedVector2Array(), "ready": counts()}
	if now - _run.last < 0.5 and not _run.trace.is_empty():
		return
	_run.last = now
	_run.trace.append(Vector2(now, x))
	var v := absf(game.truck.speed)
	if v < 0.9 and not _run.still and _run.trace.size() > 8:
		_run.still = true
		_run.stops += 1
	elif v > 4.0:
		_run.still = false
	if absf(x - _run.from) > c.length() * 0.86:
		# Timed from where it was up to speed near one end to the other.
		active.runs.append({"up": x > _run.from, "secs": now - _run.t0, "metres": absf(x - _run.from), "stops": _run.stops, "trace": _run.trace, "good": _run.ready and counts(),
			"was": as_it_was() and in_period()})
		var why := "" if active.runs[-1].good or active.runs[-1].was else ("It isn't the %s, so it doesn't count as the check." % Corridor.PERIODS[active.period][0].to_lower() if not in_period() else "Not every signal had the plan, so it doesn't count as the check.")
		GameState.toast.emit("Run recorded: %s. %s" % [run_says(active.runs[-1]), why if why != "" else against(active.runs)], "good" if why == "" else "warn")
		_run = {}
		changed.emit()


## Whether the street runs as it did before the study: nothing has been put into a signal yet.
func as_it_was() -> bool:
	var now: Array = active.street.current(active.period)
	return range(now.size()).all(func(i: int) -> bool: return now[i] == active.was[i])


## Whether a drive now would show the new plan at work.
func counts() -> bool:
	return in_period() and at_work()


func at_work() -> bool:
	return active.plans != active.was and all_in()


static func run_says(r: Dictionary) -> String:
	return "%d:%02d with %s" % [int(r.secs) / 60, int(r.secs) % 60, "no stops" if r.stops == 0 else ("1 stop" if r.stops == 1 else "%d stops" % r.stops)]


## The last run with the new plan beside the last one the same way with the old: what the work did, as a driver feels it.
static func against(runs: Array) -> String:
	var now: Array = runs.filter(func(r: Dictionary) -> bool: return r.good)
	if now.is_empty():
		return "That's the street as it was. Drive it again with your plan to compare." if not runs.is_empty() and runs[-1].get("was", false) else ""
	var was: Array = runs.filter(func(r: Dictionary) -> bool: return r.get("was", false) and r.up == now[-1].up)
	return "With the old plan it took %s." % run_says(was[-1]) if not was.is_empty() else ""


func driven() -> bool:
	return active.plans != active.was and active.runs.any(func(r: Dictionary) -> bool: return r.good)


# ---------------------------------------------------------------- the end of it

## [what, done, why]
func steps() -> Array:
	var o := active
	var c: Corridor = o.street
	return [
		["Count the traffic at %s" % c._cross(o.busy), o.counted.has(o.busy), "Last year's counts are on file, but traffic has changed. Go to the corner and set up the counter for an hour. Drive the street once first in the %s, and you'll have a run to compare yours with." % Corridor.PERIODS[o.period][0].to_lower()],
		["Make a plan", o.plans != o.was and valid() == "", "Give every signal the same cycle, split the green to match the traffic, then line up the greens with the offsets."],
		["Try it on paper", not o.test.is_empty(), "The simulation runs the real controllers for fifteen minutes. Compare it with how the street ran before."],
		["Send it to the signals", range(o.plans.size()).all(func(i: int) -> bool: return i == o.mute or current_in(i)) and o.plans != o.was, "It goes out over the city's network. Each signal takes a cycle or two to get in step."],
		["Load %s by hand" % c._cross(o.mute), current_in(o.mute) and o.plans != o.was, "Its radio is dead. Open its cabinet and load the plan from the laptop, or type it in at the panel."],
		["Drive it in the %s" % Corridor.PERIODS[o.period][0].to_lower(), driven(), "Drive the truck from one end to the other. Your run gets drawn on the diagram. %s" % against(o.runs)],
	]


## Closes the study. The street as it now runs is simulated first; `after` and `par` have to be in.
func finish() -> void:
	active.after = {}
	active.par = {}
	var c: Corridor = active.street
	_simulate("after", c.current(active.period), truth())
	for cycle: float in c.cycles(_webster()):
		_simulate("par", c.suggest(cycle, truth()), truth())
	active.closing = true
	changed.emit()


## The cycle with the least delay at the busiest signal, by the usual formula.
func _webster() -> float:
	var c: Corridor = active.street
	var most := 60.0
	var vols := truth()
	for i in c.sites.size():
		var p: Dictionary = c.sites[i].ctl.prog
		var y := 0.0
		var lost := 0.0
		for g in 2:
			var a := 0.0
			var l := 0.0
			for r in 2:
				var b := 0.0
				var k := 0.0
				for q: int in Controller.SEQ[r]:
					if Controller.GROUP[q] == g and p.in_use[q]:
						b += vols[i].get(q, 0.0) / (1750.0 * c.lanes(i, q))
						k += 4.0
				a = maxf(a, b)
				l = maxf(l, k)
			y += a
			lost += l
		most = maxf(most, (1.5 * lost + 5.0) / maxf(1.0 - y, 0.15))
	return most


func ready_to_mark() -> bool:
	return not active.is_empty() and active.get("closing", false) and not active.after.is_empty() and not active.par.is_empty() and not busy()


func mark() -> Dictionary:
	var o := active
	var notes := []
	var gain: float = o.before.index - o.after.index
	var most := maxf(o.before.index - o.par.index, 2.0)
	var delay := roundi(MARKS.delay * clampf(gain / (most * 0.9), 0.0, 1.0))
	notes.append([delay, "Trip cost (delay plus stops) is %d, down from %d" % [roundi(o.after.index), roundi(o.before.index)] if gain > 0.5 else "The street doesn't run any better than before"])
	var counted: int = MARKS.count if o.counted.has(o.busy) else 0
	notes.append([counted, "Counted the busiest signal" if counted else "Used last year's figures at the busiest signal"])
	var loaded: int = MARKS.load if all_in() else 0
	notes.append([loaded, "Every signal has the plan" if loaded else "Not every signal has the plan"])
	var drove: int = MARKS.drive if driven() else 0
	notes.append([drove, ("Drove the street to check it: %s. %s" % [run_says(o.runs.filter(func(q: Dictionary) -> bool: return q.good)[-1]), against(o.runs)]).strip_edges() if drove else "Never drove the street to check it"])
	# Nobody on a side street should pay for it with more than a cycle and a half.
	var worst := 0.0
	for s: Dictionary in o.after.phases:
		for q: int in s:
			if s[q].n > 5.0:
				worst = maxf(worst, s[q].delay / s[q].n)
	var side: int = MARKS.side if worst < o.plans[0].cycle * 1.5 else 0
	notes.append([side, "No side street waits too long" if side else "One movement waits %d seconds on average" % roundi(worst)])
	var total := delay + counted + loaded + drove + side
	var stars := 5 if total >= 92 else (4 if total >= 80 else (3 if total >= 65 else (2 if total >= 45 else 1)))
	var r := {"title": "Timing study: %s" % o.street.street, "total": total, "stars": stars, "notes": notes, "pay": o.pay * [0.5, 0.75, 0.9, 1.0, 1.1][stars - 1], "before": o.before, "after": o.after, "street": o.street}
	if not game.jobs.practice:
		game.jobs.money += r.pay
		game.jobs.done_count += 1
		game.jobs.stars_sum += stars
		game.jobs.save()
	for s: SignalSite in o.street.sites:
		s.notes.append("%s. Retimed for the %s." % [game.jobs._date(), Corridor.PERIODS[o.period][0].to_lower()])
	active = {}
	save()
	changed.emit()
	return r


# ---------------------------------------------------------------- between sessions

## The plans on file at every signal that has been retimed, and the study in hand.
func save() -> void:
	if not Saves.on() or game.jobs.practice:
		return
	var out := {}
	for s in game.signals.sites:
		if not s.filed.is_empty():
			out[str(s.id)] = s.filed
	var d := {"map": GameState.map_id, "plans": out}
	if not _elsewhere.is_empty():
		d.maps = _elsewhere
	if not active.is_empty():
		d.study = _pack()
	Saves.save(FILE, d)


## What the simulations said is left out: it is worked out again from the same plans.
func _pack() -> Dictionary:
	var o := {"street": active.street.sites.map(func(s: SignalSite) -> int: return s.id), "tried": not active.test.is_empty()}
	for k: String in ["period", "busy", "mute", "counted", "plans", "was", "old", "runs", "pay"]:
		o[k] = JSON.from_native(active[k])
	return o


func _unpack(d: Dictionary) -> void:
	for c in streets:
		if d.get("street", []).map(func(v: Variant) -> int: return int(v)) != c.sites.map(func(s: SignalSite) -> int: return s.id):
			continue
		var o := make(c, 0)
		for k: String in ["period", "busy", "mute", "counted", "plans", "was", "old", "runs", "pay"]:
			var v: Variant = JSON.to_native(d.get(k))
			if typeof(v) != typeof(o[k]):
				return
			o[k] = v
		if o.plans.size() != c.sites.size() or o.was.size() != c.sites.size() or o.old.size() != c.sites.size() or not o.period in [0, 1, 2]:
			return
		offer = {}
		active = o
		_simulate("before", o.was, truth())
		if d.get("tried", false):
			_simulate("test", o.plans, known())
		return


## A new career begins with nobody's studies on file.
func forget() -> void:
	_elsewhere = {}
	for s in game.signals.sites:
		if not s.filed.is_empty():
			s.filed.clear()
			s.reload_program()
	save()


func restore() -> void:
	var d := Keeper.open(FILE)
	_elsewhere = d.get("maps", {})
	if d.is_empty():
		return
	for s in game.signals.sites:
		var got: Dictionary = d.get("plans", {}).get(str(s.id), {})
		for n: String in got:
			s.filed[int(n)] = got[n]
		if not got.is_empty():
			s.reload_program()
	if d.get("study") is Dictionary:
		_unpack(d.study)
	changed.emit()
