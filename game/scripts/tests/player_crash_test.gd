extends Node
## The player drives into things, in the whole city, without a window:
##   godot --headless --path game res://scenes/player_crash_test.tscn -- --test
## A pickup into a wall at 30 mph: the call goes out at once, three units with the lights turned for them are there within
## the minute, the player is all right, and the pickup drives again. A kerb, a nudge and a pole at walking pace are nothing.

var told: Array[String] = []         # what the messages have said
var fails := 0
var checks := 0
var g: Game
var w: PlayerCrash


func ok(good: bool, what: String) -> void:
	checks += 1
	print("ok    " if good else "FAIL  ", what)
	if not good:
		fails += 1


func _ready() -> void:
	Saves.away = {}
	_go()


func _until(what: Callable, secs: float) -> bool:
	var by := w._clock + secs if w else 0.0
	var end := Time.get_ticks_msec() + int(secs * 4000.0)
	while not what.call() and (w == null or w._clock < by) and Time.get_ticks_msec() < end:
		await get_tree().physics_frame
	return what.call()


## A wall across the way, `far` metres before the truck.
func _wall(far: float, high := 3.0) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(8, high, 0.6)
	cs.shape = bx
	cs.position.y = high / 2.0
	b.add_child(cs)
	add_child(b)
	b.global_transform = Transform3D(g.truck.global_basis, g.truck.global_position - g.truck.global_basis.z * far)
	return b


## Into it at this speed. The truck is pushed along until something stops it.
func _drive(v: float, secs := 3.0, clear := true) -> void:
	var t := g.truck
	var end := w._clock + secs
	t.speed = v
	# Nobody else in the way: that would be another crash.
	for c: Traffic.Car in g.main.traffic.cars.duplicate():
		if clear and c.pos.distance_to(t.global_position) < 60.0 and not c.beacon:
			g.main.traffic.pull(c)
	while w._clock < end and w.now.is_empty() and t.speed > v * 0.5:
		t.speed = maxf(t.speed, v) if t.lost < 1.0 else t.speed
		await get_tree().physics_frame


func _again() -> void:
	g.truck.lost = 0.0
	var at := g.rescue.place(g.truck)
	if not at.is_empty():
		g.truck.put(at[0], at[1])
	for i in 5:
		await get_tree().physics_frame


func _go() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var end := Time.get_ticks_msec() + 180000
	while not (is_instance_valid(Party.game) and Party.game.ready_) and Time.get_ticks_msec() < end:
		await get_tree().physics_frame
	g = Party.game
	GameState.trade = "signal"
	await g.begin("new")
	w = g.wreck
	w.on = true
	GameState.toast.connect(func(text: String, _k: String) -> void: told.append(text))
	g.crashes.by_chance = false
	g.truck.be_pickup()
	g.truck.get_in(g.player)
	await _again()
	await _small()
	await _wall_at_thirty()
	await _second()
	await _totaled()
	await _into_a_car()
	_cost("with no crash")
	_blame()
	_others()
	print("player crash: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _of_crash() -> int:
	return told.filter(func(t: String) -> bool: return t.begins_with("You've crashed")).size()


func _small() -> void:
	var b := _wall(9.0)
	told.clear()
	await _drive(5.0)
	ok(told.count("You hit something.") >= 1 and _of_crash() == 0, "a bump says so, and nothing of a crash: %s" % [told])
	ok(g.truck.lost > 0.0 and w.now.is_empty() and w.count == 0, "a wall at 11 mph is a bump, not a crash: lost %.1f m/s" % g.truck.lost)
	b.queue_free()
	await _again()
	b = _wall(12.0, 0.15)
	await _drive(13.4, 1.5)
	ok(w.now.is_empty() and w.count == 0, "a kerb at 30 mph is nothing")
	b.queue_free()
	await _again()


func _wall_at_thirty() -> void:
	var money: float = g.desk.today.get("money", 0.0) if g.desk.today is Dictionary else 0.0
	var b := _wall(14.0)
	told.clear()
	await _drive(13.4)
	ok(_of_crash() == 1 and not "You hit something." in told, "a crash has one message, its own: %s" % [told])
	ok(not w.now.is_empty() and w.now.what == "wall" and w.now.lost > 12.0, "a wall at 30 mph is a crash: lost %.1f m/s" % g.truck.lost)
	if w.now.is_empty():
		return
	ok(g.truck.speed == 0.0 and g.truck.held_still() and g.player.jar > 0.0, "the pickup stops and the player is shaken")
	ok(w.runs.size() == 1 and w.runs[0].units.size() == 3, "three units are sent at once")
	var sent := await _until(func() -> bool: return w.runs[0].units.all(func(u: CrashUnit) -> bool: return u.engine != null), 4.0)
	ok(sent, "all three are on the road within four seconds")
	var far: Array = w.runs[0].units.map(func(u: CrashUnit) -> int: return roundi(u.engine.pos.distance_to(w.now.at)) if u.engine else -1)
	print("      they start %s m off" % [far])
	if not sent:
		_why_not(w.now.at)
	_watch()
	await _until(func() -> bool: return false, 1.0)
	var lit := g.signals.awake.filter(func(s: SignalSite) -> bool: return not s.sent_for.is_empty())
	var want := 0
	for u: CrashUnit in w.runs[0].units:
		want += u.asked
	ok(lit.size() > 0 or want == 0, "the signals on their way are asked for: %d of them, %d calls" % [lit.size(), want])
	ok(lit.all(func(s: SignalSite) -> bool: return s.ctl.evp_in > 0 or s.cab.mode != Cabinet.NORMAL), "and every one of them has the call")
	ok(g.air.log.any(func(l: Dictionary) -> bool: return "vehicle crash" in l.text), "the call is on the air")
	await _until(func() -> bool: return g.player.jar <= 0.0, 5.0)
	ok(g.player.jar <= 0.0 and not g.player.frozen and w.now.t < 4.0, "the player can move after %.1f s" % w.now.t)
	g.truck.get_out()
	ok(g.player.truck == null, "and get out")
	var came := await _until(func() -> bool: return w.now.is_empty() or w.now.arrived.size() == 3, 90.0)
	var units: Array = w.runs[0].units.map(func(u: CrashUnit) -> String: return "%s %s" % [u.kind, "there" if u.there else ("%d m off, %.0f s still" % [u.engine.pos.distance_to(w.now.at), u.engine.stopped] if u.engine else "gone")]) if not w.runs.is_empty() else []
	print("      arrived after %s s; %s" % [w.now.get("arrived", {}), units])
	_cost("with three units there")
	ok(came and not w.now.is_empty() and w.now.arrived.values().all(func(t: float) -> bool: return t < 75.0), "all three are there within 75 seconds")
	ok(w.may_go_on(), "the player may carry on now")
	var over := await _until(func() -> bool: return w.now.is_empty(), 90.0)
	ok(over and not w.last.get("skipped", false), "it is over by itself")
	print("      ", w.last)
	ok(w.last.get("t", 999.0) < 150.0, "in %.0f s" % w.last.get("t", 0.0))
	ok(w.runs.is_empty() and g.crashes.events.is_empty(), "the units have gone, and nothing is left of it in the street")
	ok(w.last.bill == PlayerCrash.repair(13.4) or absf(w.last.bill - 280.0) <= 20.0, "the repair costs $%d" % w.last.bill)
	ok(int(g.desk.today.get("crashes", 0)) == 1 and is_equal_approx(money - float(g.desk.today.money), w.last.bill), "it is on today's report")
	ok(not g.truck.blows.is_empty() and not g.truck.held_still(), "the pickup has a dent and is free")
	b.queue_free()
	await get_tree().physics_frame
	g.truck.get_in(g.player)
	var from := g.truck.global_position
	for i in 90:
		g.truck.drive(1.0 / 60.0, 1.0, 0.0, false)
		await get_tree().physics_frame
	ok(g.truck.global_position.distance_to(from) > 1.0, "it drives")
	g.truck.speed = 0.0
	await _again()


## What it takes of a picture, in microseconds: the crash itself and its units.
func _cost(when: String) -> void:
	var from := Time.get_ticks_usec()
	for i in 200:
		w._process(0.0)
		for r: Dictionary in w.runs:
			for u: CrashUnit in r.units:
				u._process(0.0)
	print("      %.1f us a picture %s" % [(Time.get_ticks_usec() - from) / 200.0, when])


## Whose fault it is, by the lights: nobody is blamed for a car that ran the red.
func _blame() -> void:
	for s in g.signals.awake:
		if s.cab.mode != Cabinet.NORMAL:
			continue
		for a: Dictionary in s.approaches:
			for b: Dictionary in s.approaches:
				var x := Vector3(a.heading[0], 0, a.heading[1]).normalized()
				var y := Vector3(b.heading[0], 0, b.heading[1]).normalized()
				if s.aspect(a) == "R" or s.aspect(b) != "R" or absf(x.dot(y)) > 0.3:
					continue
				var c := Traffic.Car.new()
				c.v = 9.0
				c.dir = y
				ok(w._fault(c, s.at, x) == "them", "a car that ran the red is to blame")
				c.dir = x
				ok(w._fault(c, s.at, y) == "red", "and the player who did is")
				c.v = 0.0
				ok(w._fault(c, s.at, y) == "mine", "a car that stood is not to blame")
				return
	ok(false, "a signal with one street on green")


## Somebody else crashes in the streets that are run from here.
func _others() -> void:
	var at := g.truck.global_position
	var call_ := ["call", at, Vector3.FORWARD, 0, 13.0, false]
	ok(Wire.sane("crash", call_) and Wire.sane("crash", ["done"]) and not Wire.sane("crash", ["call", at, Vector3(NAN, 0, 0), 0, 13.0, false]) and not Wire.sane("crash", ["call"]), "what another player says of a crash is looked over")
	w.heard(7, call_)
	ok(w.runs.is_empty(), "a stranger gets no units")
	Party.followers.append(7)
	w.heard(7, call_)
	ok(w.runs.size() == 1 and w.runs[0].units.size() == 3 and w.now.is_empty(), "a player in these streets does")
	w.heard(7, ["done"])
	ok(w.runs.is_empty(), "and they go when it is over")
	Party.followers.erase(7)


## The streets that lead to a place, when nobody could be sent.
func _why_not(at: Vector3) -> void:
	var t: Traffic = g.main.traffic
	print("      at %s, lanes in use: %d" % [at, t.about().size()])
	for q: Array in t.about():
		var l := t.lane(q[0])
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(at, l.pts[i], l.pts[i + 1])
			if Vector2(p.x - at.x, p.z - at.z).length() < 30.0:
				var into := t.about().filter(func(o: Array) -> bool: return t.lane(o[0]).next.any(func(x: Dictionary) -> bool: return x.to == l.id)).size()
				print("      lane %d, %.0f m off, at %.0f of %.0f m, %d lead into it" % [l.id, p.distance_to(at), l.cum[i] + l.pts[i].distance_to(p), l.length, into])


## Where each of them is, every five seconds.
func _watch() -> void:
	while not w.runs.is_empty() and w.now.get("arrived", {}).size() < 3:
		print("      %3.0f s  " % w.now.get("t", 0.0), w.runs[0].units.map(func(u: CrashUnit) -> String: return "%s %d m %.0f m/s stood %.0f" % [u.kind, u.engine.pos.distance_to(w.runs[0].at), u.engine.v, u.engine.stopped] if u.engine else u.kind + " none"))
		for u: CrashUnit in w.runs[0].units:
			if u.engine and not u.there and u.engine.v < 1.0:
				print("            ", u.kind, " ", _held(u.engine))
		await _until(func() -> bool: return false, 5.0)


## What stands before it.
func _held(c: Traffic.Car) -> String:
	var t: Traffic = g.main.traffic
	var out := "lane %d at %.0f of %.0f" % [c.lane, c.s, t.lane(c.lane).length]
	if not c.link.is_empty():
		out = "in the junction to lane %d, %.0f of %.0f, %s" % [c.link.to, c.s, c.link.length, c.link.mv]
	elif t.lane(c.lane).site:
		out += ", signal %s" % t.lane(c.lane).site.aspect(t.lane(c.lane).ap)
	var l := []
	for o in t.cars:
		var d := o.pos - c.pos
		if o != c and d.dot(c.dir) > 0.0 and d.length() < 26.0 and absf(d.dot(c.dir.cross(Vector3.UP))) < 4.0:
			l.append("%s %.0f m ahead %.1f to the side, %.1f m/s, lane %d, over %.1f to %.1f" % [o.kind, d.dot(c.dir), d.dot(c.dir.cross(Vector3.UP)), o.v, o.lane, o.lat, o.dodge])
	return out + "; " + ", ".join(l)


func _second() -> void:
	var b := _wall(14.0)
	await _drive(13.4)
	ok(w.now.get("short", false) and w.runs.size() == 1 and w.runs[0].units.size() == 1, "a second crash soon after brings one patrol car")
	var came := await _until(func() -> bool: return w.may_go_on(), 90.0)
	ok(came and w.now.arrived.has("police") and w.now.arrived.police > 5.0, "it is there after %.0f s" % w.now.get("t", 0.0))
	w.carry_on()
	ok(not g.truck.held_still() and w.last.skipped, "the player carries on without waiting")
	await _until(func() -> bool: return w.now.is_empty(), 15.0)
	ok(w.now.is_empty() and w.runs.is_empty(), "and the officer leaves")
	b.queue_free()
	w._last = -INF
	await _again()


func _totaled() -> void:
	g.truck.mend()
	var b := _wall(16.0)
	await _drive(20.0)
	var at: Vector3 = w.now.get("at", Vector3.ZERO)
	ok(w.now.get("totaled", false) and not w.now.tow.is_empty(), "at 45 mph it does not drive any more, and a tow truck is sent for")
	await _until(func() -> bool: return w.now.is_empty() or w.may_go_on(), 90.0)
	await _until(func() -> bool: return w.now.is_empty(), 120.0)
	print("      ", w.last)
	ok(w.last.swapped and g.truck.global_position.distance_to(at) > 2.0 and not g.truck.held_still() and g.truck.blows.is_empty(), "another one stands on the road, %.0f m away" % g.truck.global_position.distance_to(at))
	b.queue_free()
	w._last = -INF
	await _again()


func _into_a_car() -> void:
	var c: Traffic.Car = null
	for i in 400:
		var ahead := -g.truck.global_basis.z
		for o in g.main.traffic.cars:
			if o.link.is_empty() and o.trouble == 0.0 and not o.beacon and o.length < 6.0 and o.s > 45.0 and o.pos.distance_to(g.truck.global_position) < 200.0 and o.v < 1.0 and o.lane >= 0:
				c = o
				break
		if c != null:
			break
		await get_tree().physics_frame
	ok(c != null, "somebody waits at a light")
	if c == null:
		return
	g.truck.put(c.pos - c.dir * (c.length / 2.0 + 9.0), c.dir)
	c.trouble = 1.0                  # they stay there
	for i in 12:
		await get_tree().physics_frame
	await _drive(13.4, 3.0, false)
	ok(not w.now.is_empty() and w.now.fault in ["behind", "mine"], "into the back of a car that stands: %s" % w.now.get("fault", "no crash"))
	if w.now.is_empty():
		return
	var e: Dictionary = w.runs[0].e
	ok(not e.is_empty() and e.wrecks.size() >= 1, "their car is a wreck in the street")
	ok(g.crashes.events.size() == 1, "and it is one crash, not two")
	await _until(func() -> bool: return w.may_go_on() and w.now.arrived.has("police"), 90.0)
	w.carry_on()
	await _until(func() -> bool: return w.now.is_empty(), 15.0)
	ok(not e.kept and (e.police != null or e not in g.crashes.events), "the officer stays with their car until it is towed")
	var gone := await _until(func() -> bool: return e not in g.crashes.events, 240.0)
	ok(gone, "and in the end the street is clear")
