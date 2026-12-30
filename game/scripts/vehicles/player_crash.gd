class_name PlayerCrash
extends Node3D
## When the player drives into something hard. Nobody dies of it: they are shaken for a moment, and the vehicle stays where
## it is until it has been looked over. A patrol car, an engine and an ambulance are sent at once and find every light green.
## A paramedic has a look at the player, an officer writes the report and the firefighters look at the vehicle. Once they are
## there the player may carry on without waiting. It costs some time and the repair, and a second one soon after is a
## shorter visit.
##
## Whoever runs the streets sends the units; the player who crashed sees them come in the traffic, as everybody else does.

const HARD := 7.5                    # m/s lost at a stroke that make it a crash: 17 mph. A kerb or a nudge is far below
const TOTALED := 14.0                # and 31 mph: a light vehicle does not drive any more
const DAZED := 2.5                   # seconds until the player can do anything
const AGAIN := 300.0                 # seconds in which another crash brings only a patrol car
const WAIT := 75.0                   # after so long without anybody the player may carry on all the same
const LONGEST := 165.0               # and then it is over, whoever is still talking
const MINUTES := 8.0                 # of the working day
const TOW := {"crew": "pickup", "service": "van", "police": "sedan", "parking": "sedan"}      # what a flatbed takes, and what it looks like up there
const KINDS := ["police", "ambulance", "engine"]

var game: Game
var on := not GameState.automated    # a test drives into things all day long
var now := {}                        # the crash the player is in
var runs: Array[Dictionary] = []     # crashes in the streets that are run from here: {from, e, at, units, t}
var count := 0                       # crashes so far
var last := {}                       # what came of the one before, for the test
var _last := -INF                    # when that was
var _clock := 0.0
var _t := 0.0
var _seen := {}                      # somebody else's units -> their lights
var _shade := ColorRect.new()
var _ring := AudioStreamPlayer.new()


## Somebody who has got out of a unit: walks to where they are wanted, looks at it, and walks back.
class Walker:
	extends Node3D
	var who: Human
	var way: Array = []
	var from := Vector3.ZERO
	var look := Vector3.ZERO
	var pace := 1.5
	var world: World

	func there() -> bool:
		return way.is_empty()

	func _process(delta: float) -> void:
		var to := look - global_position
		if way.is_empty():
			who.stand(delta)
		else:
			to = (way[0] - global_position) * Vector3(1, 0, 1)
			var step := pace * delta
			if to.length() <= step + 0.05:
				way.pop_front()
			global_position += to.limit_length(step)
			global_position.y = world.ground(global_position, global_position.y, global_position.y + 1.2)
			who.walk(pace, delta)
		if Vector2(to.x, to.z).length() > 0.05:
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-delta * 7.0))


func _ready() -> void:
	Sounds.small("ring")
	add_child(_ring)
	var over := CanvasLayer.new()
	over.layer = 17
	add_child(over)
	_shade.color = Color(0, 0, 0, 0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.visible = false
	over.add_child(_shade)
	GameState.deed.connect(func(what: String, _s: Variant, _i: Variant) -> void:
		if what == "bump" and on:
			_met())


# ---------------------------------------------------------------- the blow

func _met() -> void:
	var t := game.truck
	if t.lost < HARD or not now.is_empty() or not game.started or game._moving or t.driver != game.player:
		return
	var car: Traffic.Car = null
	var what := "wall"
	var at := t.to_global(Vector3(0, 0.7, -t.needs_behind() + 1.0))
	for i in t.get_slide_collision_count():
		var hit := t.get_slide_collision(i)
		var body := hit.get_collider() as Node
		if body == null:
			continue
		at = hit.get_position()
		if body.has_meta("car") and body.get_meta("car") != null:
			car = body.get_meta("car")
			break
		if body.has_meta("pole"):
			what = "pole"
	begin(t.lost, at, car, what)


func begin(lost: float, at: Vector3, car: Traffic.Car, what := "wall") -> void:
	var t := game.truck
	var way := (-t.global_basis.z * Vector3(1, 0, 1)).normalized() * (-1.0 if t.speed < 0.0 else 1.0)
	count += 1
	last = {}
	now = {"lost": lost, "at": t.global_position, "way": way, "what": what, "fault": _fault(car, at, way), "short": _clock - _last < AGAIN, "t": 0.0, "stage": "coming",
		"bits": [], "crew": {}, "told": {}, "tow": {}, "towed": false, "arrived": {},
		"before": game.main.traffic.beacons.filter(func(c: Traffic.Car) -> bool: return c.trouble > 0.0)}
	now.totaled = lost >= TOTALED and TOW.has(t.kind) and t.stays() == ""
	_last = _clock
	t.speed = 0.0
	t.broken = true
	t.dent(at, -way, lost)
	if now.fault in ["them", "turned"]:
		_not_mine()
	_daze(lost)
	if car == null or Party.led != 0:
		game.crashes._noise({}, "crash", at, clampf(lost * 0.6 - 9.0, -6.0, 0.0))
		game.crashes._burst(now, at, way, lost * 0.7)
	if Party.on and Party.led != 0:
		Party._tell(Party.led, "crash", ["call", t.global_position, way, car.uid if car else 0, lost, now.short])
	else:
		_open(0, t.global_position, way, car, lost, now.short)
	if now.totaled:
		now.tow = game.tow_service.request_car(t.global_position, way, {"kind": TOW[t.kind], "paint": Color(0.86, 0.86, 0.84), "why": "Crashed and won't start", "gone": _hooked})
		for r: Dictionary in game.tow_service._runs.values():
			if r.get("car", {}).get("nr", 0) == now.tow.nr:
				r.t = 3.0
	GameState.toast.emit("You've crashed. %s" % ("The police are on their way." if now.short else "Help is on its way."), "danger")


## The world goes dark and comes back, with a ringing in the ears.
func _daze(lost: float) -> void:
	game.player.jar = DAZED
	_ring.stream = Sounds.small("ring")
	_ring.play()
	_dark(clampf(0.45 + lost * 0.025, 0.6, 0.9), DAZED)


func _dark(deep: float, secs: float) -> void:
	_shade.visible = true
	_shade.color.a = deep
	var tw := create_tween()
	tw.tween_property(_shade, "color:a", 0.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(_shade.hide)


## Who is to blame: "one" when nobody else was in it, "them" when they had the red, "turned" when they turned across the
## player's green, "red" when the player had it, "behind" or "mine".
func _fault(c: Traffic.Car, at: Vector3, way: Vector3) -> String:
	if c == null:
		return "one"
	var from := c.dir
	if c.v > 1.0:
		for s in game.signals.awake:
			if Hybrid.is_one(s.d) or s.at.distance_to(at) > 32.0 or s.cab.mode != Cabinet.NORMAL:
				continue
			var mine := _leg(s, way)
			var theirs := _leg(s, c.dir)
			if not c.link.is_empty() and int(c.link.from) >= 0:
				var l: Traffic.Lane = game.main.traffic.lane(int(c.link.from))
				if l.site == s and not l.ap.is_empty():
					theirs = l.ap
					from = Vector3(l.ap.heading[0], 0, l.ap.heading[1])
			if mine.is_empty() or theirs.is_empty() or mine == theirs:
				break
			var i_may: bool = s.aspect(mine) != "R"
			var they_may: bool = s.aspect(theirs) != "R"
			if i_may and from.dot(way) < -0.7 and c.link.get("mv", "") == "L":
				return "turned"
			if i_may != they_may and absf(from.dot(way)) < 0.7:
				return "them" if i_may else "red"
			break
	return "behind" if from.dot(way) > 0.7 else "mine"


static func _leg(s: SignalSite, way: Vector3) -> Dictionary:
	for a: Dictionary in s.approaches:
		if way.dot(Vector3(a.heading[0], 0, a.heading[1])) > 0.8:
			return a
	return {}


## The other one drove into it: what was just held against the player for it is taken back.
func _not_mine() -> void:
	var deeds: Array = game.work.active.get("deeds", [])
	if deeds.is_empty():
		return
	var d: Array = deeds[-1]
	if d[0] == "bump" or d[0] == "blame" and str(d[1][1]).begins_with("Hit something"):
		deeds.pop_back()


# ---------------------------------------------------------------- the streets: whoever runs them

func _open(from: int, at: Vector3, way: Vector3, car: Traffic.Car, lost: float, short: bool) -> void:
	var t: Traffic = game.main.traffic
	var e := {}
	var near: SignalSite = null
	for s in game.signals.awake.filter(func(q: SignalSite) -> bool: return not Hybrid.is_one(q.d)):
		if near == null or s.at.distance_squared_to(at) < near.at.distance_squared_to(at):
			near = s
	if near != null:
		var how := "one" if car == null else ("rear" if car.dir.dot(way) > 0.7 else "angle")
		e = game.crashes._open(near, how)
		e.merge({"kept": true, "medic": true, "told": true, "now": true, "at": at, "units": 1 if short else 3}, true)
		if car != null and car in t.cars:
			var v := car.dir * car.v
			var mid := car.pos
			var w := game.crashes._throw(e, car)
			w.let_go()
			w.linear_velocity = v * 0.6 + way * lost * 0.35
			var touch := mid + (at - mid).limit_length(1.2) + Vector3(0, 0.6, 0)
			game.crashes._struck(w, touch, way, clampf(lost * 0.6, 3.5, 9.0), null, e)
	var units: Array[CrashUnit] = []
	for k: String in (["police"] if short else KINDS):
		var u := CrashUnit.of(k, t, game.signals)
		add_child(u)
		u.place = at
		units.append(u)
	runs.append({"from": from, "e": e, "at": at, "units": units, "t": 0.0})


## The units go home. Somebody else's car stays until it has been towed, and the officer with it, as after any crash.
func _shut(r: Dictionary) -> void:
	runs.erase(r)
	var e: Dictionary = r.e
	var stays: bool = not e.is_empty() and e in game.crashes.events and not e.wrecks.is_empty()
	for u: CrashUnit in r.units:
		if not is_instance_valid(u):
			continue
		if stays and u.kind == "police" and u.there and u.engine != null:
			e.police = u.engine
			u.engine = null
			u.queue_free()
		else:
			u.leave()
	if e.is_empty() or e not in game.crashes.events:
		return
	e.kept = false
	if stays:
		e.stay = 30.0
		if e.police != null:
			e.came = e.t
		game.tow_service.request_tow(game.crashes.middle(e))
	else:
		game.crashes._close(e)


## What another player says who has crashed in the streets that are run from here.
func heard(from: int, d: Array) -> void:
	if from not in Party.followers:
		return
	var had := runs.filter(func(r: Dictionary) -> bool: return r.from == from)
	for r: Dictionary in had:
		_shut(r)
	if d[0] == "call":
		var car: Traffic.Car = null
		for c in game.main.traffic.cars:
			if d[3] != 0 and c.uid == d[3] and not c.beacon and c.pos.distance_to(d[1]) < 40.0:
				car = c
		_open(from, d[1], d[2], car, d[4], d[5])


# ---------------------------------------------------------------- the scene

func _process(delta: float) -> void:
	_clock += delta
	if game == null or not game.started:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.2
	for r: Dictionary in runs.duplicate():
		r.t += 0.2
		if not r.e.is_empty() and r.e.came < 0.0 and r.units[0].there:
			r.e.came = r.e.t
		if r.t > LONGEST + 30.0 or r.from != 0 and r.from not in Party.followers:
			_shut(r)
	if Party.led != 0 or not _seen.is_empty():
		_lights()
	if not now.is_empty():
		_live(0.2)


## In somebody else's streets their units are among the cars, and have their lights and sirens from here.
func _lights() -> void:
	var t: Traffic = game.main.traffic
	var have := {}
	for c in t.beacons if Party.led != 0 else []:
		if (c.kind in KINDS or c.kind == "ladder") and c != game.fire.engine and c != game.medic.ems.engine and have.size() < 6:
			have[c] = true
			if not _seen.has(c):
				var u := CrashUnit.of(c.kind, t, game.signals)
				u.others = true
				add_child(u)
				u.engine = c
				_seen[c] = u
	for c: Traffic.Car in _seen.keys():
		if not have.has(c):
			_seen[c].queue_free()
			_seen.erase(c)


## The unit of this kind that has come, or null. One that stood here for another crash is not it.
func _unit(kind: String) -> Traffic.Car:
	if Party.led == 0:
		for r: Dictionary in runs:
			for u: CrashUnit in r.units:
				if r.from == 0 and u.kind == kind and u.there:
					return u.engine
		return null
	for c in game.main.traffic.cars:
		if c.kind == kind and c.beacon and c.trouble > 0.0 and c not in now.before and c.pos.distance_to(now.at) < 150.0:
			return c
	return null


## Whether the player may leave the rest of it to the units.
func may_go_on() -> bool:
	return not now.is_empty() and now.stage != "leaving" and now.t > DAZED and (not now.arrived.is_empty() or now.t > WAIT)


func carry_on() -> void:
	if may_go_on():
		last.skipped = true
		_finish()


func _live(delta: float) -> void:
	now.t += delta
	if now.stage == "leaving":
		if now.t > now.until or now.crew.values().all(func(w: Walker) -> bool: return w.there()):
			_gone()
		return
	if now.t > DAZED and not now.told.has("shaken"):
		now.told.shaken = true
		GameState.toast.emit("You're shaken, but you're all right.", "info")
	var wanted: Array = ["police"] if now.short else KINDS
	for k: String in wanted:
		if not now.arrived.has(k):
			var c := _unit(k)
			if c != null:
				now.arrived[k] = now.t
				if now.arrived.size() == 1:
					GameState.toast.emit(Keys.fill("They're here. If you'd rather not wait, press {go_on} to carry on."), "info")
				_get_out(k, c)
	var done := 0
	for k: String in now.crew:
		done += int(_talk(k, now.crew[k], delta))
	# Somebody who drives off or walks away has carried on.
	if done == wanted.size() or now.t > LONGEST or not now.arrived.is_empty() and game.where().distance_to(now.at) > 70.0:
		_finish()


func _get_out(kind: String, c: Traffic.Car) -> void:
	var w := Walker.new()
	w.who = Human.make(count * 31 + kind.hash() % 1000, {"police": "police", "engine": "firefighter"}.get(kind, "office"))
	if kind == "ambulance":
		w.who.look.top = Color.html("1b2740")
		w.who.look.bottom = Color.html("1a1f2b")
		w.who.look.cut = Look.PLAIN
		w.who.look.leg = "trousers"
		w.who.look.has_tie = false
	w.world = game.main.world
	w.add_child(w.who)
	add_child(w)
	var t := game.truck
	var side := -1.0 if kind != "engine" else 1.0
	var from := c.pos + c.dir.cross(Vector3.UP) * 1.6
	# From the last of a line of units it would be a long walk.
	from = now.at + (from - now.at).limit_length(35.0)
	from.y = game.main.world.ground(from, from.y, from.y + 2.0)
	w.global_position = from
	w.from = from
	var goal := t.to_global(Vector3(0.7, 0, -t.needs_behind() - 0.6)) if kind == "engine" else _beside(kind, from)
	var here := t.to_local(from)
	if here.z > 0.0 and game.player.truck == t or kind == "engine" and here.z > 0.0:
		w.way.append(t.to_global(Vector3(side * 2.2, 0, t.needs_behind())))
	w.way.append(goal)
	w.look = t.global_position if kind == "engine" else game.where()
	w.pace = clampf(from.distance_to(goal) / 7.0, 1.6, 4.5)
	now.crew[kind] = w
	w.set_meta("t", -1.0)


## Where somebody stands who talks to the player: at the driver's door, or a step and a half from them.
func _beside(kind: String, from: Vector3) -> Vector3:
	var t := game.truck
	if game.player.truck == t:
		return t.to_global(Vector3(-1.75, 0, -0.9 if kind == "ambulance" else -2.3))
	var p := game.player.global_position
	var to := ((from - p) * Vector3(1, 0, 1)).normalized()
	return p + to.rotated(Vector3.UP, 0.45 if kind == "ambulance" else -0.45) * 1.4


## What each of them says, one thing after another. True when they are done.
func _talk(kind: String, w: Walker, delta: float) -> bool:
	if not w.there():
		return false
	var t: float = w.get_meta("t")
	if t < 0.0 and kind != "engine" and w.global_position.distance_to(game.where()) > 4.5 and now.t < LONGEST - 40.0:
		w.look = game.where()
		w.way = [_beside(kind, w.global_position)]        # the player has moved
		return false
	t = maxf(t, 0.0) + delta
	w.set_meta("t", t)
	if kind != "engine":
		w.look = game.where()
	# The officer waits for the paramedic, so that nobody talks over the other.
	var first: float = {"ambulance": 0.4, "police": 0.4 if now.short else 5.0, "engine": 2.6}[kind]
	var second := first + 4.6
	for q: Array in [[first, 0], [second, 1]]:
		if t >= q[0] and not now.told.has("%s%d" % [kind, q[1]]):
			now.told["%s%d" % [kind, q[1]]] = true
			var words := says(kind, q[1])
			if words != "":
				GameState.toast.emit("%s: \"%s\"" % [{"police": "Officer", "ambulance": "Paramedic", "engine": "Firefighter"}[kind], words], "info")
	return t > second + 3.0


func says(kind: String, n: int) -> String:
	match kind:
		"ambulance":
			if n == 0:
				return "One of our own! Hold still, let me have a look at you." if game.trade == "medic" else "Hold still for me. Does your neck hurt?"
			var more := ""
			if game.trade == "bus" and is_instance_valid(game.bus.riders) and not game.bus.riders.aboard().is_empty():
				more = " Your riders are all right too, just a few bumps."
			elif game.trade == "medic" and game.medic.patient != null and not game.medic.active.is_empty():
				more = " We looked at your patient first. Get them to the hospital."
			return "Nothing's broken. You'll be sore tomorrow." + more
		"police":
			if n == 0:
				if now.short:
					return "You again? Are you all right?"
				return "You, of all people. What happened?" if game.trade == "police" else "Glad you're all right. Tell me what happened."
			return {
				"them": "They had the red. That's on them, not on you. I've got it all down.",
				"turned": "They turned right in front of you. That's on them, not on you.",
				"red": "You had the red light. I have to write that up.",
				"behind": "So you hit them from behind. Leave more room next time.",
				"mine": "So you drove into them. I'm writing it up that way.",
			}.get(now.fault, "Just you and the pole, then. Take it slower next time." if now.what == "pole" else "Nobody else in it, then. Take it slower next time.")
	if n == 0:
		return "Nothing's leaking, and nothing's hot."
	return "It's not going anywhere, though. The tow truck will take it." if now.totaled else "It has a good dent, but it'll drive."


# ---------------------------------------------------------------- and what it costs

## What the shop asks for it, in dollars.
static func repair(lost: float) -> float:
	return roundf((40.0 + lost * 18.0) / 10.0) * 10.0


func _finish() -> void:
	var t := game.truck
	now.stage = "leaving"
	now.until = now.t + 9.0
	for w: Walker in now.crew.values():
		w.way = [w.from]
		w.pace = 2.2
	var theirs: bool = now.fault in ["them", "turned"]
	var bill := 0.0 if theirs or game.work.practice else repair(now.lost)
	var minutes := MINUTES * (0.5 if now.short else 1.0)
	if not game.work.practice:
		var d: Dictionary = game.desk.today
		d.crashes = int(d.get("crashes", 0)) + 1
		d.repairs = float(d.get("repairs", 0.0)) + bill
		if bill > 0.0:
			game.fueling._pay({"cost": bill})
	game.pass_time(minutes)
	if now.totaled:
		if now.tow.get("state", "") not in ["hooked", "done"]:
			game.tow_service.cancel_car(now.tow)
		_replace()
	t.broken = false
	last = {"bill": bill, "minutes": minutes, "fault": now.fault, "short": now.short, "towed": now.towed, "swapped": now.totaled, "arrived": now.arrived.duplicate(), "t": now.t, "skipped": last.get("skipped", false)}
	if bill > 0.0:
		GameState.toast.emit("The repair costs $%d. It goes on today's report." % int(bill), "warn")
	elif theirs and not game.work.practice:
		GameState.toast.emit("Their insurance pays for the repair.", "good")


## The tow truck has it on the hook.
func _hooked() -> void:
	if now.is_empty() or not now.totaled:
		return
	now.towed = true
	_replace()


## Another one like it, from the yard, on the nearest free stretch of road.
func _replace() -> void:
	if now.has("replaced"):
		return
	now.replaced = true
	var t := game.truck
	var at := game.rescue.place(t)
	if not at.is_empty():
		t.put(at[0], at[1])
		game.main.traffic.moved(0)
	t.mend()
	t.broken = false
	if game.player.truck == t:
		_dark(0.95, 0.9)
	GameState.toast.emit("The yard sent you another %s.%s" % [game.rescue.called(), "" if game.player.truck == t else " It's parked nearby."], "good")


func _gone() -> void:
	for n: Variant in now.crew.values() + now.bits:
		if is_instance_valid(n):
			n.queue_free()
	now = {}
	if Party.on and Party.led != 0:
		Party._tell(Party.led, "crash", ["done"])
	for r: Dictionary in runs.duplicate():
		if r.from == 0:
			_shut(r)


## The player goes somewhere else.
func clear() -> void:
	if not now.is_empty():
		if now.stage != "leaving":
			_finish()
		_gone()
	for r: Dictionary in runs.duplicate():
		_shut(r)
	game.player.jar = 0.0


## The shop has had it overnight.
func morning() -> void:
	game.truck.mend()


## What the day's report says about it.
func day_done(r: Dictionary, v: VBoxContainer) -> void:
	var n := int(r.get("crashes", 0))
	if n > 0:
		game.windows._facts(v, [["Crashes", "%d%s" % [n, ", $%d in repairs" % int(r.repairs) if float(r.get("repairs", 0.0)) > 0.0 else ", not your fault"]]])
