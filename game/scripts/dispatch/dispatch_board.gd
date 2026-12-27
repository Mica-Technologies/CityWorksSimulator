class_name DispatchBoard
extends RefCounted
## The calls and the units of the dispatch floor, and what becomes of them: who is on the way, who is waiting,
## what is still needed and how it went. It knows nothing of the city, the radio or the screen, so it can be
## run and tested by itself; DispatchTrade gives it calls and listens to what it says.

signal changed
## Something happened to a unit on a call: "arrived", "short" (they need more), "not_ours", "waits" (for somebody
## else to finish), "next" (a step is done and somebody else is needed), "refused" (a player said no).
signal news(what: String, c: Dictionary, u: Unit)
## Units have been sent, called back, or let go: another player's own game has to hear of it.
signal sent(c: Dictionary, who: Array)
signal released(c: Dictionary, u: Unit)
signal closed(c: Dictionary, why: String)

const SPEED := {1: 24.0, 2: 19.0, 3: 16.0}      # metres a second through the streets, by priority
const MOST := 8                     # calls at once

class Unit:
	var name := ""
	var kind := ""                  # a key of Incidents.UNITS
	var channel := ""               # the talkgroup it is on, or "" when it has no voice there
	var home := Vector3.ZERO
	var at := Vector3.ZERO
	var state := "free"             # free, told (a player who has not taken it yet), going, there, back
	var call: Dictionary = {}
	var left := 0.0                 # seconds of driving
	var player := 0                 # another player: who
	var busy := false               # and they have a job of their own in hand
	var done := false               # their part of the call is finished
	var waited := 0.0               # seconds stood on the spot with nothing to do


	## Whether it can be sent. A player may be given a second job, but it counts against the dispatcher.
	func ready() -> bool:
		return state in ["free", "back"]


var units: Array[Unit] = []
var calls: Array[Dictionary] = []   # every call not closed yet, the oldest first
var number := 0
var rng := RandomNumberGenerator.new()


func clear() -> void:
	units.clear()
	calls.clear()


func add_unit(name_: String, kind: String, channel: String, home: Vector3) -> Unit:
	var u := Unit.new()
	u.name = name_
	u.kind = kind
	u.channel = channel
	u.home = home
	u.at = home
	units.append(u)
	return u


func unit(name_: String) -> Unit:
	for u in units:
		if u.name == name_:
			return u
	return null


func find(n: int) -> Dictionary:
	for c in calls:
		if c.n == n:
			return c
	return {}


# ---------------------------------------------------------------- calls

## A new call. `jobs` holds the real work behind it, by the kind of unit that does it.
func open(kind: String, at: Vector3, place: String, jobs := {}, building := false) -> Dictionary:
	number += 1
	var k: Dictionary = Incidents.CALLS[kind]
	var text := Incidents.words(kind, jobs.values()[0] if not jobs.is_empty() else {}, rng)
	var c := {"n": number, "kind": kind, "title": k.title, "from": k.get("from", "phone"), "at": at, "place": place, "building": building, "text": text, "state": "ringing",
		"rang": 0.0, "since": 0.0, "answered": -1.0, "sent": false, "sent_at": -1.0, "type": "", "prio": 0, "urgent": k.urgent, "asked": {}, "said": [], "facts": {},
		"steps": k.steps.duplicate(true), "minutes": k.minutes.duplicate(), "step": 0, "need": k.steps[0].duplicate(), "units": [], "jobs": jobs, "more": "", "work": 0.0,
		"step_at": 0.0, "late": 0.0, "wrong": 0, "extra": 0, "short": 0, "idle": 0, "double": 0, "crews": [], "twin": null, "real": null, "asker": 0}
	calls.append(c)
	return c


## Some are worse than they sound: one more thing is true, and it changes who is needed or how fast.
func worsen(c: Dictionary, fact: String) -> void:
	c.facts[fact] = true
	if fact == "hurt":
		c.urgent = 1
		if c.kind.begins_with("crash") and not c.need.has("Engine"):
			c.need.Engine = 1
	elif fact == "smoke":
		c.need.Engine = 2
	c.steps[0] = c.need.duplicate()


## One more step after the others: a job somebody on the spot has found.
func add_step(c: Dictionary, need: Dictionary, minutes: float, jobs := {}) -> void:
	c.steps.append(need)
	c.minutes.append(minutes)
	c.jobs.merge(jobs)


## A crew in the street asks for another trade.
func request(who: String, kind: String, at: Vector3, place: String, asker := 0) -> Dictionary:
	var c := open("assist", at, place)
	c.title = "%s asks for %s" % [who, Incidents.UNITS[kind][1]]
	c.text = "This is %s. I need %s here." % [who, Incidents.UNITS[kind][1]]
	c.steps = [{kind: 1}]
	c.need = {kind: 1}
	c.asker = asker
	c.type = "assist"
	changed.emit()
	return c


func answer(c: Dictionary) -> void:
	if c.state != "ringing":
		return
	c.state = "open"
	c.answered = c.rang
	c.since = 0.0
	c.said = ["\"%s\"" % c.text, "\"I'm at %s.\"" % c.place.trim_suffix(".") if c.from == "phone" else "%s." % c.place.trim_suffix(".")]
	changed.emit()


func ask(c: Dictionary, what: String) -> void:
	if c.asked.has(what) or c.state == "ringing":
		return
	var said := Incidents.reply(c, what)
	c.asked[what] = said
	c.said.append("\"%s\"" % said)
	changed.emit()


## The caller's story is one we have: it goes with that one. Says whether it was.
func join(c: Dictionary, to: Dictionary) -> bool:
	calls.erase(c)
	var right: bool = is_same(c.twin, to)
	_finish(c, 100 if right else 30, 5 if right else 1, [] if right else [[-70, "That was a different %s, and nobody went" % c.title.to_lower()]], "Added to call %d" % to.n)
	return right


## Nobody is needed.
func hang_up(c: Dictionary) -> void:
	calls.erase(c)
	if c.kind == "none":
		_finish(c, 100, 5, [], "No emergency")
	else:
		_finish(c, 20, 1, [[-80, "Closed without sending anyone: %s" % c.title.to_lower()]], "")


func _finish(c: Dictionary, total: int, stars: int, notes: Array, why: String) -> void:
	for u: Unit in c.units.duplicate():
		_let_go(c, u)
	c.total = total
	c.stars = stars
	c.notes = notes
	c.state = "closed"
	closed.emit(c, notes[0][1] if not notes.is_empty() else (why if why != "" else "Right crews, right away"))
	changed.emit()


# ---------------------------------------------------------------- units

## Sends units. `prio` is 1, 2 or 3; left out, it is the usual one for that type of call.
func send(c: Dictionary, type: String, who: Array, prio := 0) -> bool:
	who = who.filter(func(u: Unit) -> bool: return u.ready())
	if who.is_empty() or type == "" or c.state not in ["open", "sent"]:
		return false
	var first: bool = not c.sent
	if first or prio > 0:
		c.prio = prio if prio > 0 else (int(Incidents.CALLS[type].urgent) if type != c.kind else int(c.urgent))
	if first:
		c.type = type
		c.sent = true
		c.sent_at = c.answered + c.since
		c.state = "sent"
	for u: Unit in who:
		if u.player and u.busy:
			c.double += 1
		u.state = "told" if u.player else "going"
		u.call = c
		u.done = false
		u.waited = 0.0
		u.left = 8.0 + far(u, c.at) / float(SPEED[c.prio])
		c.units.append(u)
		c.crews.append(u.name)
	c.more = lacks(c)
	if first:
		# Of what belongs to this step, how many kinds were forgotten.
		c.short = c.need.keys().filter(func(k: String) -> bool: return have(c, k) < int(c.need[k])).size()
	elif c.step > 0 and c.more == "":
		c.late = maxf(c.late, c.since - c.step_at - float(Incidents.TARGET[c.prio]))
	for k: String in c.need:
		c.extra = maxi(c.extra, have(c, k) - int(c.need[k]))
	sent.emit(c, who)
	changed.emit()
	return true


## Calls a unit back: it is needed more elsewhere.
func recall(u: Unit) -> void:
	if u.state in ["told", "going", "there"]:
		var c := u.call
		_let_go(c, u)
		c.more = lacks(c)
		changed.emit()


## A player says no, gives it up or leaves the game.
func refuse(u: Unit) -> void:
	if u.call.is_empty():
		return
	var c := u.call
	_let_go(c, u, false)
	c.more = lacks(c)
	news.emit("refused", c, u)
	changed.emit()


func _let_go(c: Dictionary, u: Unit, tell := true) -> void:
	c.units.erase(u)
	u.call = {}
	u.done = false
	u.waited = 0.0
	u.state = "free" if u.player else "back"
	u.left = far(u, u.home) / float(SPEED[3])
	if tell:
		released.emit(c, u)


func far(u: Unit, to: Vector3) -> float:
	return absf(u.at.x - to.x) + absf(u.at.z - to.z)


func have(c: Dictionary, kind: String) -> int:
	return c.units.filter(func(u: Unit) -> bool: return u.kind == kind).size()


## Whether a kind of unit has something to do on a call after this step.
func later(c: Dictionary, kind: String) -> bool:
	return c.steps.slice(c.step + 1).any(func(s: Dictionary) -> bool: return s.has(kind))


## What a call still needs now, in words, or "".
func lacks(c: Dictionary) -> String:
	var out := []
	for k: String in c.need:
		var got := have(c, k)
		var n: int = int(c.need[k]) - got
		if n > 0:
			var one: String = Incidents.UNITS[k][1]
			out.append(("another " + one.get_slice(" ", 1) if got > 0 and k in ["Police", "Engine", "Ladder"] else one) + (" and one more" if n > 1 else ""))
	return " and ".join(out)


# ---------------------------------------------------------------- time goes on

func step(delta: float) -> void:
	for u in units:
		_drive(u, delta)
	for c: Dictionary in calls.duplicate():
		_step(c, delta)


func _drive(u: Unit, delta: float) -> void:
	if u.player or u.state not in ["going", "back"]:
		return
	var to: Vector3 = u.call.at if u.state == "going" else u.home
	u.at = u.at.lerp(to, delta / maxf(u.left, delta))
	u.left -= delta
	if u.left > 0.0:
		return
	u.at = to
	if u.state == "back":
		u.state = "free"
	else:
		arrive(u)
	changed.emit()


func arrive(u: Unit) -> void:
	var c := u.call
	u.state = "there"
	if not c.need.has(u.kind):
		if later(c, u.kind):
			news.emit("waits", c, u)
		elif c.steps.any(func(s: Dictionary) -> bool: return s.has(u.kind)):
			_let_go(c, u)
		else:
			c.wrong += 1
			_let_go(c, u)
			news.emit("not_ours", c, u)
		return
	var there: int = c.units.filter(func(o: Unit) -> bool: return o.state == "there").size()
	news.emit("arrived", c, u)
	if there == 1 and lacks(c) != "":
		c.more = lacks(c)
		news.emit("short", c, u)


func _step(c: Dictionary, delta: float) -> void:
	c.since += delta
	if c.state == "ringing":
		c.rang += delta
		if c.rang > 60.0:
			calls.erase(c)
			_finish(c, 20, 1, [[-80, "The phone rang for a minute and nobody picked up"]], "")
		return
	if c.state != "sent":
		return
	for u: Unit in c.units:
		if u.state == "there" and not c.need.has(u.kind):
			var was := u.waited
			u.waited += delta
			if was <= Incidents.IDLE and u.waited > Incidents.IDLE:
				c.idle += 1
	var crew: Array = c.units.filter(func(u: Unit) -> bool: return c.need.has(u.kind))
	if lacks(c) != "" or not crew.all(func(u: Unit) -> bool: return u.state == "there" or u.done):
		return
	c.work += delta / 60.0 * 6.0        # the work goes by six times as fast as the clock
	# The city's own crews take the time it takes. A player is done when they say so.
	var players := crew.filter(func(u: Unit) -> bool: return u.player != 0)
	if not players.all(func(u: Unit) -> bool: return u.done) or crew.size() > players.size() and c.work < float(c.minutes[c.step]):
		return
	_next(c)


## A step is done: its units are free, and the next one can begin.
func _next(c: Dictionary) -> void:
	var gone: Array = c.units.filter(func(u: Unit) -> bool: return c.need.has(u.kind) and not later(c, u.kind))
	c.last = gone[0].name if not gone.is_empty() else ""
	if c.step + 1 >= c.steps.size():
		calls.erase(c)
		# Whoever is still on the way to it for nothing counts too.
		for u: Unit in c.units:
			if not c.steps.any(func(s: Dictionary) -> bool: return s.has(u.kind)):
				c.wrong += 1
		var m := Incidents.marks(c)
		_finish(c, m[0], m[1], m[2], "")
		return
	for u: Unit in gone:
		_let_go(c, u)
	c.step += 1
	c.need = c.steps[c.step].duplicate()
	c.work = 0.0
	c.step_at = c.since
	c.more = lacks(c)
	for u: Unit in c.units:
		u.done = false
	news.emit("next", c, gone[0] if not gone.is_empty() else null)
	changed.emit()


# ---------------------------------------------------------------- the same board on another computer

## Everything as plain values. `wrap` turns the jobs, which hold signals and buildings, into something that can be sent.
func pack(wrap: Callable) -> Dictionary:
	var l := []
	for c in calls:
		var d := c.duplicate()
		d.units = c.units.map(func(u: Unit) -> String: return u.name)
		d.twin = c.twin.n if c.twin is Dictionary else 0
		d.jobs = wrap.call(c.jobs)
		d.erase("real")
		l.append(d)
	return {"number": number, "calls": l, "units": units.map(func(u: Unit) -> Array: return [u.name, u.kind, u.channel, u.home, u.at, u.state, u.left, u.player, u.busy, u.done, u.waited, u.call.get("n", 0)])}


## Takes it in. Calls and units that were here already stay the same ones, so that what is on the screen holds.
func unpack(d: Dictionary, unwrap: Callable) -> void:
	number = int(d.number)
	var had := {}
	for u in units:
		had[u.name] = u
	units.clear()
	for q: Array in d.units:
		var u: Unit = had.get(q[0], Unit.new())
		u.name = q[0]
		u.kind = q[1]
		u.channel = q[2]
		u.home = q[3]
		u.at = q[4]
		u.state = q[5]
		u.left = q[6]
		u.player = q[7]
		u.busy = q[8]
		u.done = q[9]
		u.waited = q[10]
		u.call = {}
		units.append(u)
	var old := {}
	for c in calls:
		old[c.n] = c
	calls.clear()
	for q: Dictionary in d.calls:
		var c: Dictionary = old.get(q.n, {"real": null})
		c.merge(q, true)
		c.jobs = unwrap.call(q.jobs)
		c.units = q.units.map(unit).filter(func(u: Unit) -> bool: return u != null)
		for u: Unit in c.units:
			u.call = c
		calls.append(c)
	for c in calls:
		c.twin = find(int(c.twin)) if int(c.twin) > 0 else null
		if c.twin is Dictionary and c.twin.is_empty():
			c.twin = null
	changed.emit()


## The board as it was when the game was left, on units that have just reported in at their stations. Other players and
## what they asked for are not on it any more, and a phone that was ringing starts to ring again.
func resume(d: Dictionary, unwrap: Callable) -> void:
	var here := units.duplicate()
	var homes := {}
	for u: Unit in here:
		homes[u.name] = [u.kind, u.channel, u.home]
	var q := d.duplicate(true)
	q.calls = q.calls.filter(func(c: Dictionary) -> bool: return c.asker == 0)
	q.units = q.units.filter(func(u: Array) -> bool: return u[7] == 0 and homes.has(u[0]) and homes[u[0]][0] == u[1])
	unpack(q, unwrap)
	for u: Unit in here:
		if u not in units:
			units.append(u)
		u.channel = homes[u.name][1]
		u.home = homes[u.name][2]
		if u.call.is_empty() and u.state in ["told", "going", "there"]:
			u.state = "back"
			u.done = false
			u.waited = 0.0
			u.left = far(u, u.home) / float(SPEED[3])
	for c in calls:
		if c.state == "ringing":
			c.rang = 0.0
			c.since = 0.0
		elif c.sent:
			c.more = lacks(c)
