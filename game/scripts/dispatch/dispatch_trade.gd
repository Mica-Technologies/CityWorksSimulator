class_name DispatchTrade
extends Crew
## The dispatcher: sits at the console on the dispatch floor, takes the city's calls, asks what matters and
## sends police, fire and city works. Nothing has to be spoken: what is chosen on the console goes out on the
## air in the desk's own voice, and the units answer.
##
## Calls come from all over the city. Those that the city really plays out near the console (crashes, building
## alarms) are the same ones a technician in the street would see.

## Every trade in the city gets its work here as well: what is behind a call is a real job of that trade (see
## Incidents), which its own crews simulate and another player really does (see DispatchLink). The calls and the
## units themselves are kept by DispatchBoard.

const KINDS := Incidents.CALLS
const ASKS := Incidents.ASKS
const Unit := DispatchBoard.Unit
const PACE := [95.0, 75.0, 60.0, 48.0, 38.0]      # seconds between calls, by grade
const CLOSE := 450.0                # metres: a job farther from a call than this is not part of it

var board := DispatchBoard.new()
var link: DispatchLink
var units: Array:
	get: return board.units
var calls: Array:                    # every call not closed yet, the oldest first
	get: return board.calls
var chosen: Dictionary = {}
var shift := {"calls": 0, "stars": 0, "late": 0}      # how today goes: calls, marks
var _next := 20.0
var _bell := AudioStreamPlayer.new()
var _near := {}                     # the city's own events that are calls here


func _init() -> void:
	id = "dispatch"
	title = "Dispatcher"
	icon = "sound"
	group = "Emergency services"
	company = "City Dispatch"
	blurb = "Take the city's calls and send the right crew, from police to paving."
	pitch = "You sit at the console on the dispatch floor at headquarters. Answer the phones, find out what happened and where, and get the right crews on the road. You choose, and the desk says it on the air. You never have to speak."
	home = Maps.at("headquarters")
	levels = ["Trainee", "Dispatcher I", "Dispatcher II", "Senior dispatcher", "Shift supervisor"]
	steps = [0, 10, 25, 50, 90]
	tools = ["Hands", "Keys", "Flashlight"]
	vehicle = "van"
	pages = DispatchPages.new()
	helper = DispatchCoach.new()
	guide = [
		["Stuck?", "Press {coach} and you'll be walked through a call: what to do next, and why. Press {coach} again to go it alone.\nEverything is on the console. Sit down at it with {use}, or press {tablet} to have it with you.\nThe quick keys: {desk_answer} answers the next call, {desk_emergency}, {desk_urgent} and {desk_routine} set how urgent it is, and {desk_send} sends the units you chose.\nNot sure who should go? Once you've said what it is, the right crews move to the top of the list, closest first."],
		["The first minute", "A call can ring for %d seconds. Pick up, listen, and find out where it is: without that you can't send anybody. One or two questions change what you send. Don't ask them all while somebody waits. Aim to have a unit moving within a minute." % int(Incidents.ANSWER)],
		["How urgent is it?", "Emergency: somebody is hurt or about to be. Fires, bad crashes, live wires. Aim for a unit on the road in 60 seconds. Urgent: it's dangerous or getting worse, but nobody is hurt. Dark signals, water in the street, no power, a stop sign down. 90 seconds. Routine: it can wait its turn. A street light, a pothole, missed trash. 150 seconds. Crews drive faster to an emergency, but don't call everything one."],
		["Police and fire", "Crash: one police unit. Somebody hurt: an engine as well, for the medics on it. Fire alarm: an engine and a ladder. Building fire: two engines, a ladder, and police for the road. Wires down: an engine to keep people away, and a line crew."],
		["Signals and power", "Flashing, stuck or badly timed signals are for a signal crew. A dark signal also needs police to direct traffic. Ask if the houses are dark too. If they are, the power is out and the line crew goes first. The signal crew can't do anything until the power is back. Street lights belong to the power company."],
		["Poles", "A car that takes down a signal pole needs four crews: police, an engine, a signal crew for the pole, and a line crew for the wires. If it's a power pole, the signal crew can stay home."],
		["Water and streets", "Breaks, hydrants, taps and sewers are for the water works. A main break needs police for the road, and a paving crew to close the hole after the water crew is done. Potholes, signs and paint are for the road crew. Sunken patches and manholes are for the paving company. Trash is for sanitation, even when it blocks the road."],
		["Radio, phones and buildings", "A radio site or a broken radio is for the radio technician. Bars on the phone are for the cell carrier. A fire alarm that won't reset, beeping panels, sprinklers and exit lights are for life safety, once the fire department has made sure there's no fire."],
		["One after another", "Some calls have a second step. The call turns amber when the first crew is done and the next is needed. Send the second crew too early and it just stands around when it could be helping somebody else."],
		["Two calls, one crash", "A crash in a busy place brings several calls. If the place and the story match one you have, add it to that call. Sending a second crew to the same crash leaves another street without one."],
		["When a unit asks", "The first unit on scene tells you what it sees. If it asks for more help, the call turns amber until that help is on the way. Crews and other players can also ask for another trade."],
		["The closest unit", "The list shows how far each unit is. The closest free one gets there first, but don't pull every engine out of one side of the city. Call a unit back if something worse comes in."],
		["Other players", "In a shared city the other players are on your list under their own names. A job you give them shows up on their phone and tablet. They can say no, so keep an eye on the list. Don't give a second job to somebody who's busy."],
	]


func _wire() -> void:
	_bell.stream = Tones.get_tone("telephone")
	add_child(_bell)
	board.rng = _rng
	board.changed.connect(changed.emit)
	board.news.connect(_news)
	board.closed.connect(_closed)
	link = DispatchLink.new(self)
	add_child(link)
	game.crashes.held = func(e: Dictionary) -> bool: return manning() and not e.get("sent", false)
	game.watch.held = func(p: Premises.Place) -> bool: return manning() and not _near.get("p" + p.id, {}).get("sent", false)


## The player is the one who sends them.
func manning() -> bool:
	return mine() and game.started


func kinds() -> Dictionary:
	return {}


func tabs() -> Array:
	return ["Console", "Map", "Guide"] if practice else ["Console", "Map", "Office", "Guide"]


func fill(_n := Vector3.ZERO, _c := 0) -> void:
	changed.emit()


func hints() -> Array:
	return [[Keys.title("use"), "sit down at the console"], [Keys.title("tablet"), "console, from anywhere"], [Keys.title("coach"), "walk-through"]]


## A lesson starts with one call that rings, not with a job in the street.
func make(kind: String) -> Dictionary:
	return {"kind": kind}


func take(j: Dictionary) -> void:
	_next = maxf(_next, 90.0)
	ring_in(j.kind)


func begin(how: String) -> void:
	board.clear()
	chosen = {}
	_near = {}
	_next = 12.0
	shift = {"calls": 0, "stars": 0, "late": 0}
	_muster()
	super(how)
	game.air.manned = true


## How the day has gone and what was closed, and the board: every open call with what has been said and who is on it.
func _more() -> Dictionary:
	var d := {"shift": shift, "shift_day": day(), "log": log_}
	if not calls.is_empty() and not link.follows():
		var b := board.pack(Party._wrap)
		for c: Dictionary in b.calls:
			# Of a job that holds more than can be written down, the call itself stays, and its crew does the rest.
			c.jobs = _plain_jobs(c.jobs)
		if Share.plain(b):
			d.board = JSON.from_native({"city": game.keeper.city(), "all": b, "chosen": int(chosen.get("n", 0)), "next": _next})
	return d


static func _plain_jobs(jobs: Dictionary) -> Dictionary:
	var out := {}
	for k: String in jobs:
		if Share.plain(jobs[k]):
			out[k] = jobs[k]
	return out


func _bring_back(d: Dictionary) -> void:
	log_ = d.get("log", [])
	if d.has("shift") and int(d.get("shift_day", -1)) == day() and not turned_in:
		for k: String in shift:
			shift[k] = int(d.shift.get(k, 0))
	var b := Keeper._native(d.get("board"))
	if turned_in or b.get("city", "") != game.keeper.city() or not Fit.board(b.get("all")):
		return
	board.resume(b.all, Party._unwrap)
	chosen = board.find(int(b.get("chosen", 0)))
	_next = maxf(float(b.get("next", 12.0)), 12.0)
	for c: Dictionary in calls:
		# A pole that really came down stands again in a street that has been set up anew: the job knocks it over itself.
		var j: Dictionary = c.jobs.get("Signal", {})
		if j.erase("live"):
			j.info = {}
		# Somebody directs traffic there again until the signal works.
		if c.units.any(func(u: Unit) -> bool: return u.kind == "Police" and u.state == "there") and c.kind in ["dark", "dark_feeder", "crash_pole"]:
			game.police.details.send_to(c.at)


## Every unit the radio knows and every crew that is only on the screen, each at its own station.
func _muster() -> void:
	var at := func(id_: String) -> Vector3:
		var p: Premises.Place = game.main.premises.find(id_)
		return p.at(p.d.size[0] / 2.0, 0, p.d.size[1]) if p else Vector3.ZERO
	var beat := 0
	for c: String in Air.CHANNELS:
		for n: String in game.air.desk.units(c):
			if n in Incidents.crews():
				continue
			var kind: String = "Police" if c == "Police" else n.get_slice(" ", 0)
			if c == "Police":
				# Each patrols a part of the city.
				var s: SignalSite = game.signals.corners[(beat * 23 + 7) % game.signals.corners.size()]
				beat += 1
				board.add_unit(n, kind, c, s.at)
			elif Incidents.serves(kind):
				board.add_unit(n, kind, c, at.call(Maps.home_of(n)))
	for n: String in Incidents.crews():
		var kind := n.get_slice(" ", 0)
		if Incidents.serves(kind):
			board.add_unit(n, kind, game.air.desk.channel_of(n), at.call(Maps.home_of(n)))


# ---------------------------------------------------------------- calls come in

func _work(delta: float) -> void:
	if link.follows():
		_follow(delta)
	else:
		board.step(delta)
		_next -= delta
		if _next <= 0.0 and calls.size() < DispatchBoard.MOST:
			_next = float(PACE[level()]) * _rng.randf_range(0.6, 1.5) * (0.5 if not game.storms.active.is_empty() else 1.0)
			if practice and helper.lesson != "" and not calls.is_empty():
				return
			ring_in()
		_city()
	var ringing := calls.any(func(c: Dictionary) -> bool: return c.state == "ringing")
	if _bell.stream and ringing != _bell.playing and not GameState.automated:
		_bell.playing = ringing


## Another dispatcher keeps the board: here only the clocks run on until the next word of it.
func _follow(delta: float) -> void:
	for c: Dictionary in calls:
		c.since += delta
		if c.state == "ringing":
			c.rang += delta
	for u: Unit in units:
		if u.state in ["going", "back"] and not u.player:
			u.at = u.at.lerp(u.call.at if u.state == "going" else u.home, delta / maxf(u.left, delta))
			u.left = maxf(0.0, u.left - delta)


## Whether this city has crews and places for a kind of call: some have no signal beside a railroad crossing.
func can_be(kind: String) -> bool:
	return Incidents.fits(kind) and (kind not in ["rail", "crash_train"] or game.signals.sites.any(func(s: SignalSite) -> bool: return not s.rail.is_empty())) and (kind not in ["beacon", "school", "stop_light", "crossing"] or not Roadside.fit_for({"beacon": "fl_dead", "school": "sz_battery", "stop_light": "st_battery", "crossing": "rb_battery"}[kind]).is_empty())


## Kinds of call that may come in now: one group of trades is as likely as another.
func _pick() -> String:
	if not game.storms.active.is_empty() and _rng.randf() < 0.5:
		var l: Array = ["wires", "feeder", "dark", "dark_feeder", "flooded", "drain"].filter(can_be)
		return _drawn(l)
	if _rng.randf() < 0.07:
		return "none"
	var wet: bool = game.main.sky.weather >= SkyDome.RAIN or game.main.sky.wetness > 0.6
	var groups := {}
	for g: String in Incidents.GROUPS:
		var can: Array = Incidents.GROUPS[g].filter(func(k: String) -> bool: return can_be(k) and (wet or k not in ["flooded", "drain"]) and (int(KINDS[k].level) <= level() or practice and _rng.randf() < 0.4))
		if not can.is_empty():
			groups[g] = can
	# As many kinds as a group has, they share what the group comes in at.
	var all := {}
	for g: String in groups:
		for k: String in groups[g]:
			all[k] = 1.0 / groups[g].size()
	return _drawn(all.keys(), func(k: String) -> float: return all[k])


## Not one that is on the board now, where there is another.
func _drawn(l: Array, how := Callable()) -> String:
	var free := l.filter(func(k: String) -> bool: return not calls.any(func(c: Dictionary) -> bool: return c.kind == k))
	var kind := mix.pick(free if not free.is_empty() else l, _rng, how)
	mix.note(kind)
	return kind


## A new call, or a second one about something already known.
func ring_in(kind := "", tries := 0) -> Dictionary:
	if kind == "":
		var open_ := calls.filter(func(c: Dictionary) -> bool: return c.kind.begins_with("crash") or c.kind in ["fire", "water_main", "hydrant"])
		if not open_.is_empty() and _rng.randf() < 0.18:
			var o: Dictionary = open_[_rng.randi() % open_.size()]
			var d := _new(o.kind, o.at, o.place, o.building)
			d.twin = o
			return d
		kind = _pick()
	if kind in ["alarm", "fire"]:
		var l: Array = game.main.premises.places.filter(func(p: Premises.Place) -> bool: return p.id != home)
		var p: Premises.Place = l[_rng.randi() % l.size()]
		var c := _new(kind, _door(p), _address(p), true)
		# What a player on the engine finds there.
		var run := game.engine.make_at("room_fire" if kind == "fire" or c.facts.has("smoke") else "false_alarm", p)
		if not run.is_empty():
			c.jobs.Engine = run
		if kind == "alarm" and not c.facts.has("smoke") and _rng.randf() < 0.4:
			# No fire: somebody has to make the panel stop.
			var j := job("fire", ["pull_latched", "detector_dusty"], Vector3.INF, p)
			if not j.is_empty():
				board.add_step(c, {"Safety": 1}, 12.0, {"Safety": j})
		return c
	if kind in ["none", "crash_rear", "crash_angle", "crash_one", "crash_train"]:
		var sites: Array = game.signals.corners
		if kind == "crash_train":
			sites = sites.filter(func(s: SignalSite) -> bool: return not s.rail.is_empty())
			if sites.is_empty():
				return ring_in("flash")          # no railroad here
		var s: SignalSite = sites[_rng.randi() % sites.size()]
		return _new(kind, s.at, s.d.name, false)
	# The first crew's own job says where it is. What the others do there is found close by.
	var want: Dictionary = KINDS[kind].jobs
	var kinds_ := want.keys()
	var first: String = kinds_[0]
	var j := job(want[first][0], Incidents.work(kind, first))
	if j.is_empty():
		return ring_in("flash") if kind != "flash" else {}
	var at := place_of(want[first][0], j)
	var jobs := {first: j}
	for u: String in kinds_.slice(1):
		var o := job(want[u][0], Incidents.work(kind, u), at.at)
		if not o.is_empty():
			jobs[u] = o
	if kind in ["dark_feeder", "crash_pole"]:
		if not jobs.has("Signal"):
			return ring_in(kind, tries + 1) if tries < 12 else ring_in("flash")
		at = place_of("signal", jobs.Signal)
	return _new(kind, at.at, at.name, want[first][0] == "fire", jobs)


func _door(p: Premises.Place) -> Vector3:
	return p.at(p.d.size[0] / 2.0, 0, p.d.size[1])


func _address(p: Premises.Place) -> String:
	return "%s, %s." % [p.d.address, p.d.name]


## A real job of a trade, of one of these kinds: anywhere, or near a place, or in one building. Empty when there is none.
func job(trade: String, of: Array, near := Vector3.INF, p: Premises.Place = null) -> Dictionary:
	if not Maps.offers(trade):
		return {}
	var table: Dictionary = Jobs.all_kinds() if trade == "signal" else (FireFaults.KINDS if trade == "fire" else game.crews[trade].kinds())
	of = of.filter(func(k: String) -> bool: return table.has(k))
	Dice.shuffle(of)
	# What the crews of a trade are sent to: first what they have not had lately.
	var work := game.jobs.mix if trade == "signal" else (game.crews[trade].mix as JobMix)
	var odds := work.odds(of, Jobs.common if trade == "signal" else game.crews[trade].common)
	for k: String in odds:
		odds[k] = _rng.randf() * odds[k]
	of.sort_custom(func(a: String, b: String) -> bool: return odds[a] > odds[b])
	for kind: String in of:
		if Roadside.of_kind(kind):
			var some := Roadside.fit_for(kind, func(b: Variant) -> bool: return (near == Vector3.INF or b.at.distance_to(near) < CLOSE))
			if some.is_empty():
				continue
			return game.jobs.make(kind, some[_rng.randi() % some.size()])
		if trade == "signal":
			var l: Array = game.signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s) and s.fallen.is_empty() and (near == Vector3.INF or s.at.distance_to(near) < CLOSE))
			if l.is_empty():
				continue
			if near != Vector3.INF:
				l.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return a.at.distance_squared_to(near) < b.at.distance_squared_to(near))
			return game.jobs.make(kind, l[_rng.randi() % l.size()] if near == Vector3.INF else l[0])
		var crew: Crew = game.crews[trade]
		if trade == "fire":
			var l: Array = [p] if p else game.alarm.places(kind)
			l = l.filter(func(q: Premises.Place) -> bool: return FireFaults.can(q, kind))
			if not l.is_empty():
				return game.alarm.make(kind, l[_rng.randi() % l.size()])
			continue
		if trade == "paving" and near != Vector3.INF:
			return _patch(near, kind)
		if trade == "power":
			# Poles and lights are looked for near a place: here, or anywhere in the city.
			game.power.jobs.about = near if near != Vector3.INF else game.signals.sites[_rng.randi() % game.signals.sites.size()].at
			var j := crew.make(kind)
			game.power.jobs.about = Vector3.INF
			if crew.spot(j).name != "" and (near == Vector3.INF or crew.spot(j).at.distance_to(near) < CLOSE):
				return j
			continue
		var best := {}
		for i in 6 if near == Vector3.INF else 40:
			var j := crew.make(kind)
			if crew.spot(j).name == "":
				continue
			if near == Vector3.INF:
				return j
			if crew.spot(j).at.distance_to(near) < (CLOSE if best.is_empty() else crew.spot(best).at.distance_to(near)):
				best = j
		if not best.is_empty():
			return best
	return {}


## A patch to pave right where a crew has dug.
func _patch(at: Vector3, kind: String) -> Dictionary:
	var t: Traffic = game.main.traffic
	var best := -1
	var least := 45.0
	var s := 0.0
	for i: int in t.net.lanes.size():
		var q: Dictionary = t.net.lanes[i]
		if q.turn or t.net.edges[int(q.e)].cls not in PavingTrade.LOCAL:
			continue
		# Far off by where its street begins alone: a lane is unpacked for good, and there are thousands in a city.
		var e: Dictionary = t.net.edges[int(q.e)]
		if Vector2(e.pts[0] - at.x, e.pts[1] - at.z).length() > float(e.len) + 110.0:
			continue
		var l := t.lane(i)
		if l.right >= 0 or l.length < 60.0 or not l.rail.is_empty() or l.pts[0].distance_to(at) > l.length + 60.0:
			continue
		var n: Array = game.paving._near_on(l, at)
		if n[1] < least:
			least = n[1]
			best = i
			s = clampf(n[0], 30.0, l.length - 20.0)
	if best < 0:
		return {}
	var j := game.paving.make(kind)
	var l := t.lane(best)
	j.at = Traffic.along(l.pts, l.cum, s)[0]
	j.spot = str(t.net.edges[l.edge].name)
	j.info = {"step": {}, "lane": best, "s": s}
	return j


## Where a job is, as a caller would put it: {name, at}.
func place_of(trade: String, j: Dictionary) -> Dictionary:
	if trade == "signal":
		return {"name": j.site.d.name, "at": j.site.at}
	if trade == "fire":
		return {"name": _address(j.place), "at": _door(j.place)}
	var q: Dictionary = game.crews[trade].spot(j)
	var n: String = q.name
	if trade == "water":
		n = n.get_slice(", ", 0)
	elif trade == "power" and j.kind not in ["station_fan", "neutral"]:
		n = n.get_slice(", ", n.get_slice_count(", ") - 1)
	return {"name": n, "at": q.at}


func _new(kind: String, at: Vector3, place: String, building: bool, jobs := {}) -> Dictionary:
	var c := board.open(kind, at, place, jobs, building)
	if kind.begins_with("crash") and _rng.randf() < 0.35:
		board.worsen(c, "hurt")
	if kind == "alarm" and _rng.randf() < 0.25:
		board.worsen(c, "smoke")
	if kind == "wires" and _rng.randf() < 0.3:
		board.worsen(c, "hurt")
	if not GameState.automated:
		GameState.toast.emit({"phone": "The phone is ringing.", "alarm": "An alarm just came in.", "radio": "A crew is calling on the radio."}[c.from], "info")
	changed.emit()
	return c


## Another player asks for a trade: it rings like any other call.
func asked(who: String, kind: String, at: Vector3, place: String, from: int) -> void:
	board.request(who, kind, at, place, from)
	if not GameState.automated:
		GameState.toast.emit("%s asks for %s." % [who, Incidents.UNITS[kind][1]], "info")


## The real crashes and alarms round the console.
func _city() -> void:
	for e: Dictionary in game.crashes.events:
		if not e.told or e.has("call"):
			continue
		e.call = true
		var s: SignalSite = e.site
		var jobs := {}
		if e.how == "pole":
			# The pole is really down, so the job is that very one.
			var j := game.jobs.make("pole", s)
			j.live = true
			j.info = {"pole": e.pole, "phase": 2}
			jobs.Signal = j
			var line := job("power", ["wire_down"], s.at)
			if not line.is_empty():
				jobs.Line = line
		var c := _new("crash_angle" if e.how == "angle" else ("crash_rear" if e.how == "rear" else ("crash_pole" if e.how == "pole" else ("crash_one" if e.how == "one" else "crash_train"))), s.at, s.d.name, false, jobs)
		c.real = e
	for p: Premises.Place in game.main.premises.places:
		if p.ready and game.watch.state(p.id) == "asked" and not _near.has("p" + p.id):
			var c := _new("fire" if p.fire.sim.burning() else "alarm", _door(p), _address(p), true)
			c.real = p
			_near["p" + p.id] = c


# ---------------------------------------------------------------- what the player does

func answer(c: Dictionary) -> void:
	if c.state != "ringing":
		return
	chosen = c
	helper.saw("answer")
	if not link.passed("answer", c.n):
		board.answer(c)


func ask(c: Dictionary, what: String) -> void:
	helper.saw("ask")
	if not link.passed("ask", c.n, [what]):
		board.ask(c, what)


## The caller's story is one we have: it goes with that one.
func join(c: Dictionary, to: Dictionary) -> void:
	chosen = to
	if not link.passed("join", c.n, [to.n]):
		if c.real:
			_let_go(c)
		board.join(c, to)


## Nobody is needed.
func hang_up(c: Dictionary) -> void:
	chosen = {}
	if link.passed("hang_up", c.n):
		return
	if c.real:
		_let_go(c)
	board.hang_up(c)


## Sends units: says it on the air, one message to each channel. `prio` 1, 2 or 3; 0 is the usual one.
func send(c: Dictionary, type: String, who: Array, prio := 0) -> void:
	if link.passed("send", c.n, [type, who.map(func(u: Unit) -> String: return u.name), prio]):
		helper.saw("send")
		return
	if not board.send(c, type, who, prio):
		return
	_let_go(c)
	var gone: Array = who.filter(func(u: Unit) -> bool: return u.call.get("n", 0) == c.n)
	for ch: String in Air.CHANNELS:
		var l: Array = gone.filter(func(u: Unit) -> bool: return u.channel == ch)
		if not l.is_empty():
			_speak(c, ch, l, type)
	for u: Unit in gone:
		if u.channel == "":
			_write("City works", "Dispatch", "%s, %s, %s." % [u.name, c.jobs.get(u.kind, {}).get("title", c.title if type == "assist" else Incidents.title(type)).to_lower(), c.place.trim_suffix(".")])
	# An ambulance is seen in the street too: on its own calls, and wherever somebody is hurt or there is a fire.
	# A player who is the medic has the call from the board already when they are one of those who go.
	if gone.any(func(u: Unit) -> bool: return u.kind == "Medic" and u.player != 0):
		pass
	elif type == "fire" or c.facts.has("hurt") or gone.any(func(u: Unit) -> bool: return u.kind == "Medic"):
		game.medic.request_ambulance(c.at, "fire" if type == "fire" else "crash")
	helper.saw("send")


## What goes to a screen and not on the air: only into the log.
func _write(channel_: String, who: String, text: String) -> void:
	game.air.desk.said.emit(channel_, who, text)


## What goes on the air for some units on a channel.
func _speak(c: Dictionary, ch: String, l: Array, type: String) -> void:
	var d := game.air.desk
	var names: Array = l.map(func(u: Unit) -> String: return u.name)
	var said := false
	var key := _phrase(c, l[0], type)
	if ch == "Fire" and names.size() == 2:
		said = d.say({"talkgroup": ch, "unit": ", ".join(names), "kind": key, "place": c.place, "reply": true, "priority": Dispatcher.URGENT, "alert": true})
	if said:
		return
	for u: Unit in l:
		key = _phrase(c, u, type)
		var ok := key != "" and d.say({"talkgroup": ch, "unit": u.name, "kind": key, "place": c.place, "reply": true, "priority": Dispatcher.URGENT, "alert": ch == "Fire" and u.kind != "Safety"})
		if not ok:
			ok = d.say({"talkgroup": ch, "unit": u.name, "kind": "work", "what": c.title if type == "assist" else Incidents.title(type), "place": c.place, "reply": true, "priority": Dispatcher.URGENT})
		if not ok:
			_write(ch, "Dispatch", "%s, respond to %s, %s." % [u.name, (c.title if type == "assist" else Incidents.title(type)).to_lower(), c.place.trim_suffix(".")])


## The words that fit a unit's part of a call, or "" when it is told plainly what there is to do.
func _phrase(c: Dictionary, u: Unit, type: String) -> String:
	match u.channel:
		"Police":
			return type if type.begins_with("crash") else {"dark": "officer_dark", "dark_feeder": "officer_dark", "flash": "officer_flash"}.get(type, "")
		"Fire":
			if u.kind == "Safety":
				return ""
			return {"alarm": "alarm", "fire": "fire", "wires": "wires", "crash_pole": "wires", "pole_power": "wires", "crash_train": "train"}.get(type, "assist" if type.begins_with("crash") else "run")
	if u.kind not in ["Line", "Signal"]:
		return ""
	if u.kind == "Line":
		return "feeder" if type in ["wires", "feeder", "dark_feeder", "crash_pole", "pole_power"] else ""
	return {"crash_pole": "pole", "dark": "dark", "dark_feeder": "dark", "flash": "flash"}.get(type, Dispatcher.SIGNAL_CALLS.get(c.jobs.get("Signal", {}).get("kind", ""), "service"))


## Calls a unit back: it is needed more elsewhere.
func recall(u: Unit) -> void:
	if not link.passed("recall", u.call.get("n", 0), [u.name]):
		board.recall(u)


## The city's own police car or engine may start now.
func _let_go(c: Dictionary) -> void:
	if c.real is Dictionary:
		c.real.sent = true
	elif c.real is Premises.Place:
		game.watch._send(c.real)


# ---------------------------------------------------------------- what comes back

func _far(u: Unit, to: Vector3) -> float:
	return board.far(u, to)


func _lacks(c: Dictionary) -> String:
	return board.lacks(c)


func _news(what: String, c: Dictionary, u: Unit) -> void:
	var where: String = c.place.get_slice(",", 0).trim_suffix(".")
	var text := ""
	var from := u.name if u else "City works"
	match what:
		"arrived":
			if u.kind == "Police" and c.kind in ["dark", "dark_feeder", "crash_pole"]:
				# Somebody in the middle of the junction until the signal crew is done.
				# Where a player can see it they come by car.
				if not game.seen.officer_for(c.at):
					game.police.details.send_to(c.at)
			if u.channel != "" and u.player == 0:
				_on_scene(c, u)
			else:
				_write("City works", u.name, "%s, on scene." % u.name)
			return
		"short": text = "%s, at %s: we need %s here." % [from, where, c.more]
		"not_ours": text = "%s, at %s: this isn't a job for us. We're heading back." % [from, where]
		"waits": text = "%s, at %s: we can't start until %s done." % [from, where, _before(c)]
		"next": text = "%s, at %s: our part is done. Now it needs %s." % [from, where, c.more] if c.more != "" else ""
		"refused": text = "%s can't take the job at %s." % [from, where]
	if text == "":
		return
	if u == null or u.channel == "" or not game.air.desk.speak(u.name, text):
		_write(u.channel if u and u.channel != "" else "City works", from, text)
	if not GameState.automated:
		GameState.toast.emit(text, "info" if what == "next" else "warn")


## Who the others are waiting for: "the line crew is".
func _before(c: Dictionary) -> String:
	var l: Array = c.need.keys().filter(func(k: String) -> bool: return k != "Police").map(func(k: String) -> String: return "the " + str(Incidents.UNITS[k][1]).split(" ", true, 1)[1])
	return " and ".join(l) + (" is" if l.size() == 1 else " are")


func _on_scene(c: Dictionary, u: Unit) -> void:
	var first: bool = c.units.filter(func(o: Unit) -> bool: return o.state == "there").size() == 1
	if not first:
		return
	var key := "scene"
	if u.channel == "Police":
		key = {"crash_angle": "scene_two", "crash_rear": "scene_two", "crash_pole": "scene_pole", "crash_train": "scene_train"}.get(c.kind, "scene")
	elif u.channel == "Fire":
		key = {"fire": "fire", "alarm": "smoke" if c.facts.has("smoke") else "nothing"}.get(c.kind, "scene")
	game.air.desk.say({"talkgroup": u.channel, "from": u.name, "kind": key, "place": c.place})


## A call is over: it is marked, and it goes in the books.
func _closed(c: Dictionary, why: String) -> void:
	game.police.details.recall_from(c.at)
	if is_same(chosen, c):
		chosen = {}
	var last := board.unit(str(c.get("last", "")))
	if last and last.channel != "":
		var job: Dictionary = c.jobs.get(last.kind, {})
		if job.has("kind"):
			game.air.desk.crew_done(Incidents.trade_of(last.kind), job.kind, c.place, last.name, false)
		else:
			game.air.desk.say({"talkgroup": last.channel, "from": last.name, "kind": "clear", "place": c.place})
	var stars: int = c.stars
	shift.calls += 1
	shift.stars += stars
	log_.push_front({"n": c.n, "title": c.title, "place": c.place, "stars": stars, "why": why})
	log_.resize(mini(log_.size(), 25))
	if not practice:
		done_count += 1
		stars_sum += stars
		var pay: float = [8.0, 14.0, 20.0, 26.0, 32.0][stars - 1]
		money += pay
		today.money += pay
		today.calls += 1
		today.stars += stars
		standing = clampf(standing + (stars - 2.8) * 0.5, 0.0, 100.0)
		save()
	if not GameState.automated:
		GameState.toast.emit("Call %d closed: %d of 5 stars. %s." % [c.n, stars, why.trim_suffix(".")], "good" if stars >= 4 else ("info" if stars == 3 else "warn"))
	finished.emit({"kind": c.kind, "stars": stars, "notes": c.notes, "title": c.title, "spot": c.place})

var log_: Array = []




func marks() -> Array:
	var out := []
	for u: Unit in units:
		out.append([u.at, u.name, {"Police": Air.COLOURS.Police, "Fire": UI.DARK.RED}.get(u.channel, UI.DARK.GREEN if u.player else UI.DARK.AMBER)])
	for c: Dictionary in calls:
		if c.state != "ringing":
			out.append([c.at, "Call %d" % c.n, UI.DARK.TEXT])
	return out


func can_leave() -> String:
	return "" if calls.is_empty() else "Somebody is still waiting for you."


## Up the stairs and at the console: nobody has to look for it on the first day.
func arrive() -> void:
	var p := base()
	if p == null or not p.map.base.has("console"):
		return
	var k: Array = p.map.base.console
	var to := p.at(k[0], k[1], k[2])
	game.player.global_position = to + Vector3(0.3, -0.70, -1.35)
	game.player.velocity = Vector3.ZERO
	var look := to + Vector3(-0.07, 0.25, 0) - game.player.global_position - Vector3(0, Player.EYE, 0)
	game.player.face(atan2(-look.x, -look.z), atan2(look.y, Vector2(look.x, look.z).length()))
