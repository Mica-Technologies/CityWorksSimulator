class_name DispatchTrade
extends Crew
## The dispatcher: sits at the console on the dispatch floor, takes the city's calls, asks what matters and
## sends police, fire and city works. Nothing has to be spoken: what is chosen on the console goes out on the
## air in the desk's own voice, and the units answer.
##
## Calls come from all over the city. Those that the city really plays out near the console (crashes, building
## alarms) are the same ones a technician in the street would see.

## kind: [title, what callers say, [talkgroup, phrase], what it needs, minutes it takes on the spot, level]
## Needs: "Police", "Engine", "Ladder", "Signal", "Line", each with how many.
const KINDS := {
	"crash_rear": ["Crash, rear end", ["Somebody just ran into the back of me at the light.", "There's been a fender bender. They're out of their cars, arguing."], ["Police", "crash_rear"], {"Police": 1}, 9.0, 0],
	"crash_angle": ["Crash in an intersection", ["Two cars just hit each other, right in the middle of the intersection!", "One went through the red. It's a bad one, there's glass everywhere."], ["Police", "crash_angle"], {"Police": 1}, 12.0, 0],
	"flash": ["Signal in flash", ["The lights here are just flashing red. Nobody knows whose turn it is.", "Your traffic light has been blinking all morning."], ["City works", "flash"], {"Signal": 1}, 18.0, 0],
	"button": ["Walk button dead", ["I've pushed the walk button ten times. It does nothing.", "The button at the crossing is dead. I'm in a wheelchair and I can't get over."], ["City works", "button"], {"Signal": 1}, 14.0, 0],
	"alarm": ["Fire alarm", ["This is the monitoring station. We have a fire alarm signal from the building.", "The horns are going in here and everybody is walking out."], ["Fire", "alarm"], {"Engine": 1, "Ladder": 1}, 14.0, 0],
	"dark": ["Signal dark", ["The traffic light is completely out. People are flying through.", "No lights at all at this corner. Somebody is going to get killed."], ["City works", "dark"], {"Signal": 1, "Police": 1}, 20.0, 1],
	"crash_pole": ["Car into a signal pole", ["A car took the light pole down. There are wires all over the road!", "He hit the pole and it came down on the hood."], ["Police", "crash_pole"], {"Police": 1, "Engine": 1, "Signal": 1}, 22.0, 1],
	"wires": ["Wires down", ["There's a power line on the road and it's sparking.", "A branch came down and took the wires with it. They're across the sidewalk."], ["Fire", "wires"], {"Engine": 1, "Line": 1}, 24.0, 1],
	"feeder": ["Power out", ["The power's gone on the whole street.", "Everything went dark here a minute ago. The signals too."], ["City works", "feeder"], {"Line": 1}, 26.0, 1],
	"fire": ["Building fire", ["There's smoke pouring out of a window! Hurry!", "It's on fire! I can see the flames from across the road!"], ["Fire", "fire"], {"Engine": 2, "Ladder": 1, "Police": 1}, 30.0, 2],
	"crash_train": ["Train and car", ["The train just hit a car at the crossing! Oh my God.", "A car was stuck on the tracks. The train couldn't stop."], ["Police", "crash_train"], {"Police": 2, "Engine": 1}, 30.0, 2],
	"none": ["No emergency", ["Hello? Hello? Oh. I think my phone dialed by itself. Sorry.", "What time do the fireworks start?", "My neighbor's leaves are blowing on my lawn. I want an officer.", "Is this the pizza place?"], [], {}, 0.0, 0],
}
## Questions that can be asked, and what each may bring out.
const ASKS := {
	"hurt": ["Is anybody hurt?", {"crash": ["Yes! She's holding her neck. She can't get out.", "No, they're all walking about."], "alarm": ["No. We're all outside."], "fire": ["I think somebody is still up there!", "Everybody's out, I think."], "wires": ["No, nobody has touched it.", "A man went near it. He's on the ground!"]}],
	"road": ["Is the road blocked?", {"crash": ["Completely. Nothing is getting through.", "They've pulled over to the side."], "dark": ["People are treating it like a free for all."], "wires": ["Yes, it's right across."]}],
	"wires": ["Are there wires down?", {"crash": ["Wires? No, I don't see any.", "Yes, there are wires hanging!"], "alarm": ["No."], "fire": ["No, nothing like that."]}],
	"smoke": ["Do you see smoke or flames?", {"alarm": ["I can smell something burning on the second floor.", "No. Only the noise."], "fire": ["Yes! Black smoke, a lot of it!"], "wires": ["Only sparks."], "crash": ["No, just steam."]}],
}
const PACE := [95.0, 75.0, 60.0, 48.0, 38.0]      # seconds between calls, by grade
const ANSWER := 12.0                # seconds a call may ring
const SEND := 60.0                  # and until somebody is on the way
const SPEED := 19.0                 # metres a second through the streets, with the lights on

class Unit:
	var name := ""
	var kind := ""                  # Police, Engine, Ladder, Signal, Line
	var channel := ""
	var home := Vector3.ZERO
	var at := Vector3.ZERO
	var state := "free"             # free, going, there, back
	var call: Dictionary = {}
	var left := 0.0                 # seconds of driving

var units: Array[Unit] = []
var calls: Array[Dictionary] = []   # every call not closed yet, the oldest first
var chosen: Dictionary = {}
var shift := {}                     # how today goes: calls, marks
var _next := 20.0
var _number := 0
var _bell := AudioStreamPlayer.new()
var _near := {}                     # the city's own events that are calls here


func _init() -> void:
	id = "dispatch"
	title = "Dispatcher"
	icon = "sound"
	company = "City Dispatch"
	blurb = "Take the city's calls and send police, fire and city works."
	pitch = "You sit at the console on the dispatch floor at headquarters. Answer the phones, find out what has happened and where, and put the right crews on the road. You choose, and the desk says it on the air. You never have to speak."
	home = "headquarters"
	levels = ["Trainee", "Dispatcher I", "Dispatcher II", "Senior dispatcher", "Shift supervisor"]
	steps = [0, 10, 25, 50, 90]
	tools = ["Hands", "Keys", "Flashlight"]
	vehicle = "van"
	pages = DispatchPages.new()
	helper = DispatchCoach.new()
	guide = [
		["The first minute", "A call may ring for %d seconds. Pick up, listen, and find the place: without it nobody can be sent. One or two questions change what you send. Do not ask them all while somebody waits. Aim to have a unit moving within a minute." % int(ANSWER)],
		["Who goes to what", "Crash: one police unit. Somebody hurt: an engine as well, for the medics on it. Pole down: police, an engine for the wires, and a signal crew. Fire alarm: an engine and a ladder. Building fire: two engines, a ladder, and police for the road. Wires down or a street without power: a line crew. A dark signal: a signal crew, and police to direct traffic. A signal in flash: a signal crew alone."],
		["Two calls, one crash", "A crash in a busy place brings several calls. If the place and the story match one you have, join it to that call. Sending a second crew to the same crash leaves another street without one."],
		["When a unit asks", "The first unit on the spot tells you what it sees. If it asks for more help, the call turns amber until that help is on the way."],
		["The nearest unit", "The list shows how far each unit is. The nearest free one gets there first, but do not strip one side of the city of every engine."],
	]


func _wire() -> void:
	_bell.stream = Tones.get_tone("telephone")
	add_child(_bell)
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


func begin(how: String) -> void:
	calls.clear()
	chosen = {}
	_near = {}
	_next = 12.0
	shift = {"calls": 0, "stars": 0, "late": 0}
	_muster()
	super(how)
	game.air.manned = true


## Every unit the radio knows, each at its own station.
func _muster() -> void:
	units.clear()
	var at := func(id_: String) -> Vector3:
		var p: Premises.Place = game.main.premises.find(id_)
		return p.at(p.d.size[0] / 2.0, 0, p.d.size[1]) if p else Vector3.ZERO
	var homes := {"Engine 1": "headquarters", "Ladder 2": "headquarters", "Engine 2": "station_2", "Ladder 3": "station_3", "Engine 4": "station_4", "Engine 6": "station_3", "Signal": "signals", "Line": "power"}
	var beat := 0
	for c: String in Air.CHANNELS:
		for n: String in game.air.desk.units(c):
			var u := Unit.new()
			u.name = n
			u.channel = c
			u.kind = "Police" if c == "Police" else n.get_slice(" ", 0)
			if c == "Police":
				# Each patrols a part of the city.
				var s: SignalSite = game.signals.sites[(beat * 23 + 7) % game.signals.sites.size()]
				beat += 1
				u.home = s.at
			else:
				u.home = at.call(homes.get(n, homes.get(u.kind, "headquarters")))
			u.at = u.home
			units.append(u)


# ---------------------------------------------------------------- calls come in

func _work(delta: float) -> void:
	_drive_units(delta)
	for c: Dictionary in calls.duplicate():
		_step(c, delta)
	_next -= delta
	if _next <= 0.0 and calls.size() < 7:
		_next = float(PACE[level()]) * _rng.randf_range(0.6, 1.5) * (0.5 if not game.storms.active.is_empty() else 1.0)
		if practice and helper.lesson != "" and not calls.is_empty():
			return
		ring_in()
	_city()
	var ringing := calls.any(func(c: Dictionary) -> bool: return c.state == "ringing")
	if _bell.stream and ringing != _bell.playing and not GameState.automated:
		_bell.playing = ringing


## A new call, or a second one about something already known.
func ring_in(kind := "") -> Dictionary:
	if kind == "":
		var open_ := calls.filter(func(c: Dictionary) -> bool: return c.kind.begins_with("crash") or c.kind == "fire")
		if not open_.is_empty() and _rng.randf() < 0.18:
			var o: Dictionary = open_[_rng.randi() % open_.size()]
			var d := _new(o.kind, o.at, o.place, o.building)
			d.twin = o
			return d
		var can := KINDS.keys().filter(func(k: String) -> bool: return int(KINDS[k][5]) <= level() or practice and _rng.randf() < 0.4)
		kind = can[_rng.randi() % can.size()]
		if not game.storms.active.is_empty() and _rng.randf() < 0.5:
			kind = ["wires", "feeder", "dark"][_rng.randi() % 3]
	if kind in ["alarm", "fire"]:
		var l: Array = game.main.premises.places.filter(func(p: Premises.Place) -> bool: return p.id != home)
		var p: Premises.Place = l[_rng.randi() % l.size()]
		return _new(kind, p.at(p.d.size[0] / 2.0, 0, p.d.size[1]), "%s, %s." % [p.d.address, p.d.name], true)
	var sites: Array = game.signals.sites
	if kind == "crash_train":
		sites = game.signals.sites.filter(func(s: SignalSite) -> bool: return not s.rail.is_empty())
	var s: SignalSite = sites[_rng.randi() % sites.size()]
	return _new(kind, s.at, s.d.name, false)


func _new(kind: String, at: Vector3, place: String, building: bool) -> Dictionary:
	_number += 1
	var k: Array = KINDS[kind]
	var c := {"n": _number, "kind": kind, "at": at, "place": place, "building": building, "text": k[1][_rng.randi() % k[1].size()], "state": "ringing",
		"rang": 0.0, "since": 0.0, "answered": -1.0, "sent": false, "sent_at": -1.0, "type": "", "asked": {}, "need": k[3].duplicate(), "units": [], "notes": [], "more": "", "work": 0.0, "twin": null, "facts": {}, "real": null}
	# Some are worse than they sound.
	if kind.begins_with("crash") and _rng.randf() < 0.35:
		c.facts.hurt = true
		c.need.Engine = int(c.need.get("Engine", 0)) + (0 if c.need.has("Engine") else 1)
	if kind == "alarm" and _rng.randf() < 0.25:
		c.facts.smoke = true
		c.need.Engine = 2
	if kind == "wires" and _rng.randf() < 0.3:
		c.facts.hurt = true
	calls.append(c)
	if not GameState.automated:
		GameState.toast.emit("The phone is ringing.", "info")
	changed.emit()
	return c


## The real crashes and alarms round the console.
func _city() -> void:
	for e: Dictionary in game.crashes.events:
		if not e.told or e.has("call"):
			continue
		e.call = true
		var c := _new("crash_angle" if e.how == "angle" else ("crash_rear" if e.how == "rear" else ("crash_pole" if e.how == "pole" else "crash_train")), e.site.at, e.site.d.name, false)
		c.real = e
	for p: Premises.Place in game.main.premises.places:
		if p.ready and game.watch.state(p.id) == "asked" and not _near.has("p" + p.id):
			var hot := p.fire.sim.burning()
			var c := _new("fire" if hot else "alarm", p.at(p.d.size[0] / 2.0, 0, p.d.size[1]), "%s, %s." % [p.d.address, p.d.name], true)
			c.real = p
			_near["p" + p.id] = c


# ---------------------------------------------------------------- what the player does

func answer(c: Dictionary) -> void:
	if c.state != "ringing":
		return
	c.state = "open"
	c.answered = c.rang
	c.since = 0.0
	chosen = c
	c.said = ["\"%s\"" % c.text, "\"I'm at %s.\"" % c.place.trim_suffix(".")]
	helper.saw("answer")
	changed.emit()


func ask(c: Dictionary, what: String) -> void:
	if c.asked.has(what):
		return
	var group: String = c.kind.get_slice("_", 0)
	var l: Array = ASKS[what][1].get(group, [])
	var said := "I don't know. I'm just telling you what I see."
	if not l.is_empty():
		var bad: bool = c.facts.get(what, c.kind == "crash_pole" and what == "wires")
		if group == "crash" and what == "wires":
			said = l[1] if bad else l[0]
		else:
			said = l[0] if (bad or l.size() == 1) else l[1]
	c.asked[what] = said
	c.said.append("\"%s\"" % said)
	helper.saw("ask")
	changed.emit()


## The caller's story is one we have: it goes with that one.
func join(c: Dictionary, to: Dictionary) -> void:
	calls.erase(c)
	chosen = to
	var right: bool = is_same(c.twin, to)
	if right:
		_mark(c, 5, "Joined to call %d." % to.n)
	else:
		c.notes.append([-40, "That was another %s, and nobody went" % KINDS[c.kind][0].to_lower()])
		_mark(c, 1, "Joined to the wrong call.")
	changed.emit()


## Nobody is needed.
func hang_up(c: Dictionary) -> void:
	calls.erase(c)
	if c.kind == "none":
		_mark(c, 5, "No emergency.")
	else:
		c.notes.append([-60, "Nobody was sent to a %s" % KINDS[c.kind][0].to_lower()])
		_mark(c, 1, "Closed with nobody sent.")
		if c.real:
			_let_go(c)
	chosen = {}
	changed.emit()


## Sends units: says it on the air, one message to each channel.
func send(c: Dictionary, type: String, who: Array) -> void:
	if who.is_empty() or type == "":
		return
	c.type = type
	if not c.sent:
		c.sent = true
		c.sent_at = c.answered + c.since
		c.state = "sent"
	_let_go(c)
	for ch: String in Air.CHANNELS:
		var l: Array = who.filter(func(u: Unit) -> bool: return u.channel == ch)
		if l.is_empty():
			continue
		_speak(c, ch, l, type)
		for u: Unit in l:
			u.state = "going"
			u.call = c
			u.left = 8.0 + _far(u, c.at) / SPEED
			c.units.append(u)
	c.more = _lacks(c)
	helper.saw("send")
	changed.emit()


## What goes on the air for some units on a channel.
func _speak(c: Dictionary, ch: String, l: Array, type: String) -> void:
	var d := game.air.desk
	var names: Array = l.map(func(u: Unit) -> String: return u.name)
	var key := type
	match ch:
		"Police":
			key = type if type.begins_with("crash") else ("dark" if type == "dark" else "assist")
		"Fire":
			key = {"alarm": "alarm", "fire": "fire", "wires": "wires", "crash_pole": "wires", "crash_train": "train"}.get(type, "assist" if type.begins_with("crash") else "run")
		"City works":
			key = {"crash_pole": "pole", "wires": "feeder", "feeder": "feeder", "dark": "dark", "flash": "flash", "button": "button"}.get(type, "service")
	var said := false
	if ch == "Fire" and names.size() == 2:
		said = d.say({"talkgroup": ch, "unit": ", ".join(names), "kind": key, "place": c.place, "reply": true, "priority": Dispatcher.URGENT, "alert": true})
	if not said:
		for n: String in names:
			var ok := d.say({"talkgroup": ch, "unit": n, "kind": key, "place": c.place, "reply": true, "priority": Dispatcher.URGENT, "alert": ch == "Fire"})
			if not ok:
				ok = d.say({"talkgroup": ch, "unit": n, "kind": "run", "place": c.place, "reply": true, "priority": Dispatcher.URGENT})
			if not ok:
				d.said.emit(ch, "Dispatch", "%s, respond to %s, %s." % [n, KINDS[type][0].to_lower(), c.place.trim_suffix(".")])


## Calls a unit back: it is needed more elsewhere.
func recall(u: Unit) -> void:
	if u.state in ["going", "there"]:
		u.call.units.erase(u)
		u.call.more = _lacks(u.call)
		u.call = {}
		u.state = "back"
		u.left = _far(u, u.home) / SPEED
		changed.emit()


## The city's own police car or engine may start now.
func _let_go(c: Dictionary) -> void:
	if c.real is Dictionary:
		c.real.sent = true
	elif c.real is Premises.Place:
		game.watch._send(c.real)


# ---------------------------------------------------------------- on the road

func _far(u: Unit, to: Vector3) -> float:
	return (absf(u.at.x - to.x) + absf(u.at.z - to.z))


func _drive_units(delta: float) -> void:
	for u: Unit in units:
		if u.state in ["going", "back"]:
			var to: Vector3 = u.call.at if u.state == "going" else u.home
			var step := delta / maxf(u.left, delta)
			u.at = u.at.lerp(to, step)
			u.left -= delta
			if u.left <= 0.0:
				u.at = to
				if u.state == "going":
					u.state = "there"
					_arrived(u)
				else:
					u.state = "free"
				changed.emit()


func _arrived(u: Unit) -> void:
	var c: Dictionary = u.call
	if u.kind == "Police" and c.kind in ["dark", "crash_pole"] and c.get("site") is SignalSite:
		# Somebody in the middle of the junction until the signal crew is done.
		game.police.details.send(c.site)
	var first: bool = c.units.filter(func(o: Unit) -> bool: return o.state == "there").size() == 1
	var d := game.air.desk
	var key := ""
	if first:
		if u.channel == "Police":
			key = {"crash_angle": "scene_two", "crash_rear": "scene_two", "crash_pole": "scene_pole", "crash_train": "scene_train"}.get(c.kind, "scene")
		elif u.channel == "Fire":
			key = {"fire": "fire", "alarm": "smoke" if c.facts.has("smoke") else "nothing"}.get(c.kind, "scene")
		else:
			key = "scene"
	if key != "":
		d.say({"talkgroup": u.channel, "from": u.name, "kind": key})
	if first and _lacks(c) != "":
		c.more = _lacks(c)
		if not GameState.automated:
			GameState.toast.emit("%s, at %s: we need %s here." % [u.name, c.place.get_slice(",", 0).trim_suffix("."), c.more], "warn")


## What a call still needs, in words, or "".
func _lacks(c: Dictionary) -> String:
	var out := []
	for k: String in c.need:
		var have: int = c.units.filter(func(u: Unit) -> bool: return u.kind == k).size()
		var n: int = int(c.need[k]) - have
		if n > 0:
			out.append(("%s %s" % ["another" if have > 0 else ("an" if k == "Engine" else "a"), {"Police": "police unit", "Engine": "engine", "Ladder": "ladder", "Signal": "signal crew", "Line": "line crew"}[k]]) + (" and one more" if n > 1 else ""))
	return " and ".join(out)


func _step(c: Dictionary, delta: float) -> void:
	c.since += delta
	match c.state:
		"ringing":
			c.rang += delta
			if c.rang > 60.0:
				calls.erase(c)
				c.notes.append([-60, "The phone rang for a minute and nobody picked up"])
				_mark(c, 1, "Nobody answered.")
		"sent":
			var there: Array = c.units.filter(func(u: Unit) -> bool: return u.state == "there")
			if _lacks(c) == "" and there.size() == c.units.size() and not there.is_empty():
				c.work += delta / 60.0 * 6.0       # the work goes by six times as fast as the clock
				if c.work >= float(KINDS[c.kind][4]):
					_done(c)


func _done(c: Dictionary) -> void:
	calls.erase(c)
	if c.get("site") is SignalSite:
		game.police.details.recall(c.site)
	if is_same(chosen, c):
		chosen = {}
	for u: Unit in c.units:
		u.call = {}
		u.state = "back"
		u.left = _far(u, u.home) / SPEED
	game.air.desk.say({"talkgroup": c.units[0].channel, "from": c.units[0].name, "kind": "clear"})
	_grade(c)


## Marks: how fast it was answered and sent, whether the right crews went, and whether it was called what it was.
func _grade(c: Dictionary) -> void:
	var total := 100
	if c.answered > ANSWER:
		var n := mini(20, int((c.answered - ANSWER) * 0.8) + 4)
		total -= n
		c.notes.append([-n, "Rang for %d seconds" % int(c.answered)])
	var wait: float = c.sent_at - c.answered
	if wait > SEND:
		var n := mini(30, int((wait - SEND) * 0.4) + 5)
		total -= n
		c.notes.append([-n, "%d seconds from the call to a unit on the road" % int(wait)])
	if c.type != c.kind:
		total -= 10
		c.notes.append([-10, "It went out as a %s, and was a %s" % [KINDS[c.type][0].to_lower(), KINDS[c.kind][0].to_lower()]])
	var extra := 0
	for k: String in ["Police", "Engine", "Ladder", "Signal", "Line"]:
		extra += maxi(0, c.units.filter(func(u: Unit) -> bool: return u.kind == k).size() - int(c.need.get(k, 0)))
	if extra > 0:
		total -= mini(24, extra * 8)
		c.notes.append([-mini(24, extra * 8), "%d more unit%s than it needed" % [extra, "" if extra == 1 else "s"]])
	var stars := 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1)))
	_mark(c, stars, "")


func _mark(c: Dictionary, stars: int, why: String) -> void:
	shift.calls += 1
	shift.stars += stars
	var worst: Array = c.notes[0] if not c.notes.is_empty() else [0, why if why != "" else "Right crews, right away"]
	c.stars = stars
	log_.push_front({"n": c.n, "title": KINDS[c.kind][0], "place": c.place, "stars": stars, "why": worst[1]})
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
		GameState.toast.emit("Call %d closed: %d of 5 stars. %s." % [c.n, stars, str(worst[1]).trim_suffix(".")], "good" if stars >= 4 else ("info" if stars == 3 else "warn"))
	finished.emit({"kind": c.kind, "stars": stars, "notes": c.notes, "title": KINDS[c.kind][0], "spot": c.place})
	changed.emit()

var log_: Array = []


func marks() -> Array:
	var out := []
	for u: Unit in units:
		out.append([u.at, u.name, {"Police": UI.DARK.ACCENT, "Fire": UI.DARK.RED, "City works": UI.DARK.AMBER}[u.channel]])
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
