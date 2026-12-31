class_name Career
extends Node
## The working life round the calls: the day with its start and end, the district the shop looks after,
## inspections, parts on order, nights on call and the week's report. A signal nobody has looked at for
## weeks wears, grows a small fault that only an inspection finds, and then fails.

signal changed

const START := 420.0              # 7:00 AM, in minutes of the day
const END := 930.0                # 3:30 PM
const DISTRICT := 28
const EVERY := 21.0               # days between inspections
const OVERTIME := 1.0             # dollars a minute, charged to the shop
const RUSH := 60.0
const DAYS := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
## A fault that has begun: [what it becomes, what the report calls it].
const FLAWS := {"weak": "ls_open", "dim": "led", "few": "led_part", "drift": "clock", "det": "det_card"}

var game: Game
var now := START                  # minutes since the first Monday began
var standing := 60.0              # what the city thinks of the shop, 0 to 100
var district: Array[SignalSite] = []
var care := {}                    # site id -> {wear, flaw, fails}
var orders: Array = []            # {type, n, due}
var on_call := false              # tonight
var night := false                # out of bed for a call
var turned_in := false            # clocked out, and the next day has not begun
var today := {}
var week := {}
var last_week := {}
var _rng := RandomNumberGenerator.new()
var _told := 0
var _slow := 0.0


func setup(g: Game) -> void:
	game = g
	Dice.shake(_rng, "career")
	game.jobs.finished.connect(_done)


func on() -> bool:
	return game.started and not game.jobs.practice


func day() -> int:
	return int(now / 1440.0)


func minute() -> float:
	return fposmod(now, 1440.0)


func weekday() -> String:
	return DAYS[day() % 7]


## The shop's own streets: the signals nearest to the yard.
func begin(fresh: bool) -> void:
	var mid: Array = Maps.here().get("middle", [0, 0])
	var home := Vector3(mid[0], 0, mid[1])
	var list := game.signals.corners.duplicate()
	list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return a.at.distance_squared_to(home) < b.at.distance_squared_to(home))
	district.assign(list.slice(0, DISTRICT))
	if fresh:
		night = false
		turned_in = false
		now = START
		standing = 60.0
		care = {}
		orders = []
		on_call = false
		week = _blank()
		last_week = {}
		game.shop_day.fresh()
		_relight({})
		_rehang({})
	if today.is_empty() or fresh:
		today = _blank()
	if week.is_empty():
		week = _blank()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for s in district:
		if not care.has(s.id):
			care[s.id] = {"wear": rng.randf_range(0.1, 1.25), "flaw": "", "fails": -1}
			_grow(s, rng.randf() < 0.6)
	_told = 0
	game.signals.set_clock(minute() * 60.0)
	if turned_in:
		game.keeper.at_home()
		sleep()
		morning()


static func _blank() -> Dictionary:
	return {"calls": 0, "stars": 0, "inspections": 0, "found": 0, "over": 0.0, "left": 0, "money": 0.0, "crashes": 0, "repairs": 0.0}


func wear(s: SignalSite) -> float:
	return care[s.id].wear if care.has(s.id) else 0.35


func overdue() -> Array:
	var l := district.filter(func(s: SignalSite) -> bool: return wear(s) > 1.0)
	l.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return wear(a) > wear(b))
	return l


## A small fault begins at a worn signal.
func _grow(s: SignalSite, yes := true) -> void:
	var c: Dictionary = care[s.id]
	if c.flaw != "" or c.wear < 0.7 or not yes:
		return
	var can := ["weak", "dim"]
	if s.d.coordinated:
		can.append("drift")
	if Jobs.suits("det_card", s):
		can.append("det")
	if Jobs.suits("led_part", s):
		can.append("few")
	c.flaw = can[_rng.randi() % can.size()]
	c.fails = day() + _rng.randi_range(2, 9)
	if c.flaw == "few":
		c.lamp = LampKind.first_to_go(s)
		_fade(s)


## A module that is losing its LEDs shows it in the street, a few more of them every day. One that somebody has changed
## on the way is no trouble anymore.
func _fade(s: SignalSite) -> void:
	var c: Dictionary = care.get(s.id, {})
	if c.get("flaw", "") == "few" and s.leds.has(int(c.get("lamp", -1))):
		c.flaw = ""
		c.fails = -1
	s.losing = {int(c.lamp): clampi(6 - (int(c.fails) - day()), 1, 5)} if c.get("flaw", "") == "few" and c.has("lamp") else {}


# ---------------------------------------------------------------- the clock

func pass_(minutes: float) -> void:
	if not on() or today.is_empty():
		return
	var was := minute()
	now += minutes
	# Over hours are paid by the shop, except in a storm or out on call.
	if game.storms.active.is_empty() and not night:
		var late := minutes if was >= END or was < START - 30.0 else maxf(0.0, was + minutes - END)
		today.over += late
		game.jobs.money -= late * OVERTIME
	for o: Dictionary in orders.duplicate():
		if o.due <= now:
			orders.erase(o)
			game.shop_day.deliver(o.type, o.n, o.get("rush", false))
			changed.emit()


func _process(delta: float) -> void:
	if not on():
		return
	pass_(delta / 60.0)
	_slow -= delta
	if _slow > 0.0:
		return
	_slow = 1.0
	if not night and _told < 1 and minute() > END - 30.0 and minute() < END:
		_told = 1
		GameState.toast.emit("The shift ends at 3:30. Overtime comes out of the shop's money.", "info")
	elif not night and _told < 2 and minute() >= END:
		_told = 2
		GameState.toast.emit("End of the shift. Clock out from the tablet when you're done.", "info")


func shift_over() -> bool:
	return night or minute() >= END or minute() < START - 30.0


# ---------------------------------------------------------------- parts

func order(type: String, rush: bool) -> void:
	var due := now + 90.0 if rush else (day() + (3 if day() % 7 == 4 else 1)) * 1440.0 + START
	orders.append({"type": type, "n": maxi(1, Kit.PARTS[type][2]), "due": due, "rush": rush})
	if rush:
		game.jobs.money -= RUSH
	game.keeper.soon()
	changed.emit()


func coming(type: String) -> Dictionary:
	for o: Dictionary in orders:
		if o.type == type:
			return o
	return {}


func when(at: float) -> String:
	var d := int(at / 1440.0) - day()
	return ("today " if d <= 0 else ("tomorrow " if d == 1 else DAYS[int(at / 1440.0) % 7] + " ")) + Hud.clock(fposmod(at, 1440.0) * 60.0)


# ---------------------------------------------------------------- inspections

func inspection(s: SignalSite) -> Dictionary:
	_fade(s)
	return {"kind": "inspect", "site": s, "title": "Inspection", "text": "Routine inspection. The last one was %d days ago." % roundi(wear(s) * EVERY), "limit": 40, "pay": 190.0, "deeds": [], "started": false, "info": {"seen": {}, "flaw": care[s.id].flaw if care.has(s.id) else ""}}


func _done(r: Dictionary) -> void:
	if not on():
		return
	today.money += r.pay - r.parts
	if r.kind == "inspect":
		today.inspections += 1
		var c: Dictionary = care.get(r.site.id, {})
		if not c.is_empty():
			c.wear = 0.0 if r.total >= 70 else 0.4
			if r.fixed:
				if c.flaw != "":
					today.found += 1
				c.flaw = ""
				c.fails = -1
			elif c.flaw != "":
				c.fails = day() + _rng.randi_range(1, 2)
			_fade(r.site)
		standing = clampf(standing + 1.0, 0.0, 100.0)
	else:
		today.calls += 1
		today.stars += r.stars
		standing = clampf(standing + (r.stars - 2.5) * 0.9, 0.0, 100.0)
		if care.has(r.site.id):
			care[r.site.id].wear = maxf(0.0, care[r.site.id].wear - 0.25)
	game.jobs.save()
	changed.emit()


# ---------------------------------------------------------------- the end of the day

func can_leave() -> String:
	if not game.jobs.active.is_empty():
		return "Finish the call you're on first."
	if not game.storms.active.is_empty():
		return "Not during a storm."
	return ""


## Goes home. Says how the day went, and on a Friday how the week did.
func clock_out() -> Dictionary:
	var r := today.duplicate()
	r.day = weekday()
	r.on_call = on_call
	r.open = game.jobs.open.size()
	today.left = r.open
	standing = clampf(standing - r.open * 0.8 - maxf(0.0, overdue().size() - 4) * 0.25, 0.0, 100.0)
	for k: String in today:
		week[k] += today[k]
	r.standing = standing
	if day() % 7 == 4:
		var grant := roundf((1800.0 + standing * 28.0) / 50.0) * 50.0
		r.week = week.duplicate()
		r.week.grant = grant
		r.week.overdue = overdue().size()
		game.jobs.money += grant
		last_week = r.week
		week = _blank()
	today = _blank()
	turned_in = true
	game.keeper.soon()
	return r


## The night: signals go on wearing, and the phone may ring. A call to get up for, or nothing.
func sleep() -> Dictionary:
	var days := 3 if day() % 7 == 4 else 1
	var broke := []
	# Two alike on one list are no two calls to look forward to: the second waits for another night.
	var has := game.jobs.open.map(func(j: Dictionary) -> String: return j.kind)
	for k in days:
		for s in district:
			var c: Dictionary = care[s.id]
			c.wear = minf(2.0, c.wear + 1.0 / EVERY)
			_grow(s, _rng.randf() < 0.10)
			_fade(s)
			if game.jobs._busy(s) or game.jobs.open.size() >= 7:
				continue
			if c.flaw != "" and c.fails >= 0 and c.fails <= day() + k + 1:
				if FLAWS[c.flaw] not in has:
					broke.append([FLAWS[c.flaw], s, c])
					has.append(FLAWS[c.flaw])
			elif _rng.randf() < 0.002 + 0.012 * c.wear * c.wear:
				var kind := _any(s, has)
				if kind != "":
					broke.append([kind, s, {}])
					has.append(kind)
	for b: Array in broke:
		if game.jobs.open.size() < 7 and Jobs.suits(b[0], b[1]) and not game.jobs._busy(b[1]):
			game.jobs.open.append(game.jobs.make(b[0], b[1]))
			game.jobs.mix.note(b[0])
			# Only now is the small fault a big one. With no room on the board it waits for another night.
			if b[2].has("flaw"):
				b[2].flaw = ""
				_fade(b[1])
	var ring := on_call and _rng.randf() < 0.6
	if not ring:
		return {}
	var kinds := ["ls_open", "supply", "ground", "monitor", "controller_dead", "police_off", "ls_short"].filter(func(k: String) -> bool: return Jobs.kinds()[k][4] <= game.jobs.level())
	var list := game.signals.corners.filter(func(s: SignalSite) -> bool: return s.at.distance_to(game.player.global_position) < 3000.0 and not game.jobs._busy(s))
	list.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return wear(a) > wear(b))
	if list.is_empty() or kinds.is_empty():
		return {}
	var kind := game.jobs.mix.pick(kinds, _rng, Jobs.common)
	list = list.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s))
	if list.is_empty():
		return {}
	var j := game.jobs.make(kind, list[_rng.randi() % mini(12, list.size())])
	j.at = (day() + 1) * 1440.0 + _rng.randf_range(60.0, 285.0)
	return j


func _any(s: SignalSite, but: Array) -> String:
	var ids := Jobs.kinds().keys().filter(func(k: String) -> bool: return k not in Jobs.ORDERS and Jobs.kinds()[k][4] <= game.jobs.level() and Jobs.kinds()[k][4] < 3 and Jobs.suits(k, s) and (not k in HeadSwap.KINDS or Housings.years(s.id, s.d) > 15) and k not in but)
	return game.jobs.mix.pick(ids, _rng, Jobs.common)


## Up and out in the dark. The city pays half as much again.
func answer(j: Dictionary) -> void:
	night = true
	turned_in = false
	on_call = false
	_to(j.at)
	j.pay *= 1.5
	j.text = "Dispatch, %s. %s" % [Hud.clock(minute() * 60.0), j.text]
	game.jobs.take(j)


## The call waits for the morning, in flash or in the dark.
func leave(j: Dictionary) -> void:
	standing = clampf(standing - 6.0, 0.0, 100.0)
	game.jobs.open.push_front(j)


## The next working day, at seven.
func morning() -> void:
	var d := day()
	var was := d
	if minute() > START - 1.0:
		d += 1
	while d % 7 > 4:
		d += 1
	night = false
	turned_in = false
	_to(d * 1440.0 + START)
	_told = 0
	# The next part of a set is at the yard.
	for s in game.signals.sites:
		if s.renew.get("wait", false):
			s.renew.wait = false
		# Concrete takes its time.
		if int(s.masts.get("wait", 0)) > 0:
			s.masts.wait = maxi(0, int(s.masts.wait) - (d - was))
	on_call = game.jobs.level() > 0 and _rng.randf() < 0.4
	game.jobs.fill(game.player.global_position)
	pass_(0.0)
	game.jobs.save()
	changed.emit()


func _to(at: float) -> void:
	now = at
	game.signals.set_clock(minute() * 60.0)


# ---------------------------------------------------------------- between sessions

func pack() -> Dictionary:
	return {"now": now, "standing": standing, "care": care, "orders": orders, "on_call": on_call, "today": today, "week": week, "last": last_week, "shelf": game.shop_day.pack(), "leds": lit(), "heads": hung(), "strips": taped(), "renew": renewed(), "masts": raised(), "night": night, "turned_in": turned_in}


func unpack(d: Dictionary) -> void:
	now = float(d.get("now", START))
	standing = float(d.get("standing", 60.0))
	care = {}
	for k: String in d.get("care", {}):
		var c: Dictionary = d.care[k]
		care[int(k)] = {"wear": float(c.wear), "flaw": str(c.flaw), "fails": int(c.fails)}
		if c.has("lamp"):
			care[int(k)].lamp = int(c.lamp)
	orders = []
	for o: Dictionary in d.get("orders", []):
		if Kit.PARTS.has(o.type):
			orders.append({"type": o.type, "n": int(o.n), "due": float(o.due), "rush": bool(o.get("rush", false))})
	on_call = d.get("on_call", false)
	today = _blank().merged(d.get("today", {}), true)
	week = _blank().merged(d.get("week", {}), true)
	last_week = d.get("last", {})
	night = bool(d.get("night", false))
	turned_in = bool(d.get("turned_in", false))
	game.shop_day.unpack(d.get("shelf", {}))
	_relight(d.get("leds", {}))
	# Those that are up now come down first, while it still shows which of them are right.
	_rehang({})
	_reorder(d.get("renew", {}))
	_remast(d.get("masts", {}))
	_retape(d.get("strips", {}))
	_rehang(d.get("heads", {}))


## The lights that have been changed from bulbs to LEDs: signal id -> which of its lights.
func lit() -> Dictionary:
	var out := {}
	for s in game.signals.sites:
		if not s.leds.is_empty():
			out[str(s.id)] = s.leds.keys()
	return out


## The signals that are getting a new set of heads, or have got one: signal id -> what was ordered.
func renewed() -> Dictionary:
	var out := {}
	for s in game.signals.sites:
		if not s.renew.is_empty():
			out[str(s.id)] = s.renew.duplicate()
	return out


func _reorder(d: Dictionary) -> void:
	for s in game.signals.sites:
		s.renew = Renewal.sane(d.get(str(s.id)))


## The signals that are getting new mast arms, or have them: signal id -> how far that is.
func raised() -> Dictionary:
	var out := {}
	for s in game.signals.sites:
		if not s.masts.is_empty():
			out[str(s.id)] = s.masts.duplicate(true)
	return out


func _remast(d: Dictionary) -> void:
	for s in game.signals.sites:
		var was := MastWork.up(s).duplicate()
		var stage := int(s.masts.get("stage", 0))
		if s.masts.is_empty() and s.raising.is_empty() and not d.has(str(s.id)):
			continue
		MastWork.put_up(s, d.get(str(s.id)))
		if was != MastWork.up(s) or stage != int(s.masts.get("stage", 0)):
			GameState.remake.emit(s)


## The backplates that have got a reflective border: signal id -> which of its heads.
func taped() -> Dictionary:
	var out := {}
	for s in game.signals.sites:
		var l := Strips.kept(s)
		if not l.is_empty():
			out[str(s.id)] = l
	return out


func _retape(d: Dictionary) -> void:
	for s in game.signals.sites:
		var was := Strips.kept(s)
		if s.strips.is_empty() and not d.has(str(s.id)):
			continue
		Strips.put_up(s, d.get(str(s.id)))
		if was != Strips.kept(s):
			GameState.remake.emit(s)


## The heads that have been changed for new ones: signal id -> which of its heads, as in HeadSwap.
func hung() -> Dictionary:
	var out := {}
	for s in game.signals.sites:
		if not s.fresh.is_empty():
			var l := HeadSwap.done(s)
			if not l.is_empty():
				out[str(s.id)] = l
	return out


func _rehang(d: Dictionary) -> void:
	for s in game.signals.sites:
		var was := s.fresh.keys()
		HeadSwap.put_up(s, d.get(str(s.id), []))
		if was != s.fresh.keys():
			GameState.remake.emit(s)


func _relight(d: Dictionary) -> void:
	for s in game.signals.sites:
		var was := s.leds.size()
		s.leds.clear()
		for i: Variant in d.get(str(s.id), []):
			if int(i) >= 0 and int(i) < s.lamps.size():
				s.leds[int(i)] = true
		if was != s.leds.size():
			GameState.remake.emit(s)
		_fade(s)
