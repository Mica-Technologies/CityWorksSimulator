extends Node
## Who comes when the radio sends somebody to a place near the player, in the whole city, without a window:
##   godot --headless --fixed-fps 30 --path game res://scenes/seen_test.tscn -- --test [--only=signal,crash]
## Each kind of call: the vehicle comes from out of sight by road, its people do their part and walk back, it drives
## off, and the street is as it was. Nobody comes to a place where the player has a job.
## With a window, `--pics=<folder>` takes a picture of each.

const PARTS := ["signal", "before", "flash", "job", "run", "boxed", "crash", "wires", "words", "desk", "ladder"]
const LIMIT := 900.0                 # seconds of real time

var only: Array = PARTS
var fails := 0
var checks := 0
var g: Game
var w: SeenCalls
var aired: Array[String] = []
var pops: Array[String] = []         # vehicles that appeared or went before the player's eyes
var _known := {}
var _clock := 0.0                    # of this test: the scenes' own stands still in a run without them


func ok(good: bool, what: String) -> void:
	checks += 1
	print("ok    " if good else "FAIL  ", what)
	if not good:
		fails += 1


func _ready() -> void:
	Saves.away = {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
	_go()


func wait(secs: float) -> void:
	var end := _clock + secs
	while _clock < end:
		await get_tree().physics_frame


func until(what: Callable, secs: float) -> bool:
	var end := _clock + secs
	while not what.call() and _clock < end:
		await get_tree().physics_frame
	return what.call()


## Every vehicle with its lights on that is new or gone, and whether that could be seen.
func _process(_delta: float) -> void:
	# However it goes, this ends. By the clock on the wall: with --fixed-fps a timer goes by the game's own.
	if Time.get_ticks_msec() > LIMIT * 1000.0:
		print("FAIL  not done after %d s" % LIMIT)
		get_tree().quit(1)


func _physics_process(delta: float) -> void:
	_clock += delta
	if g == null or not g.started or g._moving:
		return
	var t: Traffic = g.main.traffic
	var now := {}
	for c in t.beacons:
		now[c.uid] = [c.kind, c.pos]
		if not _known.has(c.uid) and not t.foci.unseen(c.pos, t.focus, t.facing, 90.0, 200.0):
			pops.append("%s appeared %d m off" % [c.kind, c.pos.distance_to(t.focus)])
	for id: int in _known:
		if not now.has(id) and not t.cars.any(func(c: Traffic.Car) -> bool: return c.uid == id) and _known[id][1].distance_to(t.focus) < 200.0:
			pops.append("%s was gone %d m off" % [_known[id][0], _known[id][1].distance_to(t.focus)])
	_known = now


func _go() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var end := Dice.msec() + 180000
	while not (is_instance_valid(Party.game) and Party.game.ready_) and Dice.msec() < end:
		await get_tree().physics_frame
	g = Party.game
	GameState.trade = "signal"
	await g.begin("new")
	w = g.seen
	g.crashes.by_chance = false
	g.air.desk.said.connect(func(_c: String, who: String, text: String) -> void: aired.append("%s: %s" % [who, text]))
	await wait(5.0)
	if "--without" in OS.get_cmdline_user_args():
		# As it was before anybody got out, to compare the traffic with.
		w.set_process(false)
		g.crashes.sender = Callable()
		g.crashes.leaves = Callable()
	for p: String in PARTS:
		if p in only:
			print(p)
			aired.clear()
			pops.clear()
			await call("_" + p)
			ok(pops.is_empty(), "%s: nothing comes or goes before the player's eyes: %s" % [p, pops])
	_cost()
	print("seen: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## The signals near the player that somebody can stop at, the nearest first.
func _near(least := 0.0) -> Array:
	var l: Array = g.signals.awake.filter(func(s: SignalSite) -> bool: return not Hybrid.is_one(s.d) and s.cab.mode == Cabinet.NORMAL and w._gap(s.at) > least and w._gap(s.at) < SeenCalls.REACH and not w.curb_by(s, 9.8).is_empty())
	l.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return w._gap(a.at) < w._gap(b.at))
	return l


func _pic(name_: String, from: Vector3, to: Vector3) -> void:
	var dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pics="):
			dir = a.trim_prefix("--pics=")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	var was := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	cam.attributes = was.attributes
	cam.far = was.far
	cam.fov = 60.0
	add_child(cam)
	cam.look_at_from_position(from, to)
	cam.current = true
	g.hud.visible = false
	for i in 20:
		await RenderingServer.frame_post_draw
	# Not in the moment between two flashes of a light bar.
	for i in 60:
		if w.scenes.is_empty() or w.scenes[0].units.is_empty() or w.scenes[0].units[0]._lights.any(func(q: Array) -> bool: return q[0].emission_energy_multiplier > 1.0):
			break
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join("seen_%s.png" % name_))
	was.current = true
	cam.queue_free()
	g.hud.visible = true


## Nothing is left of it, and traffic runs.
func _clear(what: String, at: Vector3) -> void:
	var t: Traffic = g.main.traffic
	ok(w.scenes.is_empty() and w.get_children().filter(func(n: Node) -> bool: return n not in w._left and not n.is_queued_for_deletion()).is_empty(), "%s: nobody is left" % what)
	# An ambulance that came to somebody who was hurt has its own time, and may have waited in the line.
	await until(func() -> bool: return not t.beacons.any(func(c: Traffic.Car) -> bool: return c.kind == "ambulance" and c.pos.distance_to(at) < 200.0), 400.0)
	ok(t.beacons.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_to(at) < 200.0).is_empty() and t.cars.all(func(c: Traffic.Car) -> bool: return c.trouble == 0.0 and c.parks == 0.0), "%s: no vehicle stands there any more: %s" % [what, t.cars.filter(func(c: Traffic.Car) -> bool: return c.trouble != 0.0 or c.parks != 0.0 or c in t.beacons).map(func(c: Traffic.Car) -> String: return "%s %d m off, trouble %.0f, parks %.1f, %.0f m/s" % [c.kind, c.pos.distance_to(at), c.trouble, c.parks, c.v])])
	ok(t.officers.is_empty(), "%s: no one directs traffic" % what)
	var stuck := func() -> Array: return t.cars.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_to(at) < 130.0 and c.stopped > 75.0)
	# The line that forms behind a crash takes some minutes to go, with or without anybody there.
	var free := await until(func() -> bool: return stuck.call().is_empty(), 300.0)
	if not free:
		_why(stuck.call(), at)
	ok(free, "%s: the streets there are free: %s" % [what, stuck.call().map(func(c: Traffic.Car) -> String: return "%s %.0f s" % [c.kind, c.stopped])])


## Where they stand, and what is there.
func _why(l: Array, at: Vector3) -> void:
	var t: Traffic = g.main.traffic
	print("      closed %s, laid %s, passes %d, wrecks %d, obstacles %s" % [t.closed, t.laid.size(), t.passes.size(), g.crashes.events.size(), t.obstacles.filter(func(q: Array) -> bool: return q[0].distance_to(at) < 60.0).map(func(q: Array) -> Array: return [q[0].snapped(Vector3.ONE * 0.1), q[1]])])
	for c: Traffic.Car in l:
		var s: SignalSite = t.lane(c.lane).site
		print("      %s uid %d at %s, %.0f m off, lane %d %.0f of %.0f %s, over %.1f to %.1f, %.0f s, held %s, signal %s" % [c.kind, c.uid, c.pos.snapped(Vector3.ONE * 0.1), c.pos.distance_to(at), c.lane, c.s, t.lane(c.lane).length, "in the junction to %d %s" % [c.link.to, c.link.mv] if not c.link.is_empty() else "", c.lat, c.dodge, c.stopped, c.held, "none" if s == null else "%s mode %d" % [s.aspect(t.lane(c.lane).ap), s.cab.mode]])


func _watch(r: Dictionary) -> void:
	while r in w.scenes and r.stage == "coming":
		var u: CrashUnit = r.units[0]
		print("      %3.0f s  %s" % [r.all, "not on the road yet" if u.engine == null else "%d m, %.0f m/s, stood %.0f s, %s" % [u.engine.pos.distance_to(r.at), u.engine.v, u.engine.stopped, "lane %d of %s, %.0f, over %.1f" % [u.engine.lane, r.spot.get("lane", -1), u.engine.s, u.engine.lat]]])
		await wait(6.0)


func _signal() -> void:
	var s: SignalSite = _near()[0]
	var was := PoliceTrade.darken(s)
	await wait(1.0)
	w.by_chance = true
	var opened := await until(func() -> bool: return not w.scenes.is_empty(), 60.0)
	w.by_chance = false
	ok(opened, "somebody is sent to a dark signal by itself, %d m off" % w._gap(s.at))
	if not opened:
		return
	var r := w.scenes[0]
	_watch(r)
	var there := await until(func() -> bool: return r.stage == "work", 150.0)
	ok(there, "the patrol car is there after %.0f s" % r.all)
	var c: Traffic.Car = r.units[0].engine
	if c:
		ok(c.lane == r.spot.lane and c.pos.distance_to(r.spot.at) < 9.0, "it stands where it was meant to: %.1f m from it, %.1f m over" % [c.pos.distance_to(r.spot.at), c.lat])
	ok(not w.scenery().is_empty() and w.scenery()[0] is Human, "the officer is out, for the others to see too")
	await until(func() -> bool: return r.has("posted"), 40.0)
	ok(r.get("posted", false) and g.main.traffic.officers.has(int(s.d.node)) and not r.crew[0].visible, "and directs traffic in the middle")
	await wait(6.0)
	if c:
		var side: Vector3 = r.spot.right
		await _pic("signal", c.pos + c.dir * 6.0 + side * 3.4 + Vector3(0, 2.6, 0), s.at + Vector3(0, 0.8, 0))
	await wait(34.0)
	ok(r.stage == "work", "as long as it is dark")
	PoliceTrade.lighten(s, was)
	var over := await until(func() -> bool: return w.scenes.is_empty(), 120.0)
	ok(over and not w.last.at_once, "when the signal runs again they walk back and drive off")
	await wait(20.0)
	print("      ", aired)
	var unit := ""
	var sent := aired.filter(func(l: String) -> bool: return ("signal is dark" in l or "signal is out" in l) and l.begins_with("Dispatch: Unit ") and s.d.name.get_slice(" at ", 0) in l)
	if not sent.is_empty():
		unit = sent[0].get_slice(": ", 1).get_slice(",", 0)
	ok(unit != "", "the radio said where")
	ok(unit != "" and aired.any(func(l: String) -> bool: return l.begins_with(unit + ":") and "10-23 (on scene)" in l), "%s said that they were there" % unit)
	ok(aired.any(func(l: String) -> bool: return l.begins_with(unit + ":") and "10-8 (in service)" in l) and not aired.any(func(l: String) -> bool: return "crash" in l), "and that they were done")
	await _clear("signal", s.at)


## One that has been dark for a while when the player comes near.
func _before() -> void:
	var s: SignalSite = null
	for q: SignalSite in _near(210.0):
		if w._unseen(q.at, 90.0, 200.0) and w._unseen(w.curb_by(q, Vehicles.LENGTH.police).at, 90.0, 200.0):
			s = q
	ok(s != null, "a signal out of sight, and the curb by it")
	if s == null:
		return
	var was := PoliceTrade.darken(s)
	await wait(1.0)
	# Whoever is just driving past the curb would be in the way of the car, and then the officer comes by road.
	var t: Traffic = g.main.traffic
	var q := w.curb_by(s, Vehicles.LENGTH.police)
	var way := t.lane(q.lane)
	for i in range(t.cars.size() - 1, -1, -1):
		var c: Traffic.Car = t.cars[i]
		if (c.lane == way.id if c.link.is_empty() else c.link.to == way.id) and c.pos.distance_to(q.at) < 60.0:
			t._remove(i)
	ok(t.room_for(way, q.s, Vehicles.LENGTH.police), "the curb is free")
	ok(w.officer_to(s, true) and w.scenes[0].stage == "work", "an officer has been there for a while")
	await wait(3.0)
	var r := w.scenes[0]
	ok(r.get("posted", false) and r.units[0].engine.trouble > 0.0 and absf(r.units[0].engine.lat - r.spot.parks) < 0.1, "in the middle, with the car at the curb")
	await wait(10.0)
	ok(aired.is_empty() or not aired.any(func(l: String) -> bool: return "direct traffic" in l or "traffic control" in l or "work the intersection" in l), "nothing new is said of it")
	PoliceTrade.lighten(s, was)
	await until(func() -> bool: return w.scenes.is_empty(), 120.0)
	await _clear("before", s.at)


func _flash() -> void:
	var s: SignalSite = _near()[-1]
	s.cab.sw.police_flash = true
	await wait(1.0)
	ok(w.officer_to(s), "somebody goes to a flashing signal")
	var r := w.scenes[0]
	_watch(r)
	var over := await until(func() -> bool: return w.scenes.is_empty(), 480.0)
	ok(over and r.get("posted", false), "directs traffic for a while and leaves, after %.0f s" % r.all)
	s.cab.sw.police_flash = false
	await _clear("flash", s.at)
	w.by_chance = true
	s.cab.sw.police_flash = true
	await wait(45.0)
	ok(w.scenes.is_empty(), "and nobody comes again so soon")
	w.by_chance = false
	s.cab.sw.police_flash = false
	await wait(2.0)


func _job() -> void:
	var s: SignalSite = _near()[0]
	var was := PoliceTrade.darken(s)
	await wait(1.0)
	var held: Dictionary = g.jobs.active
	g.jobs.active = g.jobs.make("police_off", s)
	ok(not w.officer_to(s), "nobody comes to the player's own job")
	g.jobs.active = held
	ok(w.officer_to(s), "but does without one")
	var r := w.scenes[0]
	await until(func() -> bool: return r.has("posted"), 200.0)
	ok(r.get("posted", false), "the officer is at work")
	g.jobs.active = g.jobs.make("police_off", s)
	var over := await until(func() -> bool: return w.scenes.is_empty(), 90.0)
	ok(over and not w.last.at_once, "and leaves the place to a player who takes the job")
	g.jobs.active = held
	PoliceTrade.lighten(s, was)
	await wait(1.0)
	await _clear("job", s.at)


func _run() -> void:
	ok(w.run(), "an engine is sent to somebody near by")
	if w.scenes.is_empty():
		return
	var r := w.scenes[0]
	_watch(r)
	var there := await until(func() -> bool: return r.stage == "work", 150.0)
	ok(there and r.crew.size() == 2, "it is there after %.0f s, and two firefighters are out" % r.all)
	await wait(20.0)
	ok(r.crew.all(func(x: PlayerCrash.Walker) -> bool: return x.there() and x.global_position.distance_to(w._corner(r.site, r.units[0].engine.pos)) < 3.0), "they are with whoever called, on the sidewalk")
	if there:
		var c: Traffic.Car = r.units[0].engine
		await _pic("engine", c.pos + c.dir * 13.0 - r.spot.right * 6.0 + Vector3(0, 3.0, 0), r.crew[0].global_position + Vector3(0, 1, 0))
	var over := await until(func() -> bool: return w.scenes.is_empty(), 180.0)
	ok(over and not w.last.at_once, "they get back in and drive off after %.0f s" % r.all)
	await wait(20.0)
	print("      ", aired)
	ok(aired.any(func(l: String) -> bool: return "lights and siren" in l.to_lower()) and aired.any(func(l: String) -> bool: return l.begins_with("Engine") and "on scene" in l) and aired.any(func(l: String) -> bool: return l.begins_with("Engine") and ["clear", "in service", "vailable", "that's that"].any(func(w: String) -> bool: return w in l)), "the radio said so")
	await _clear("run", r.at)


## A player beside it who wants to get out.
func _boxed() -> void:
	var s: SignalSite = _near(60.0)[0]
	if not w.engine_run(s):
		ok(false, "an engine")
		return
	var r := w.scenes[0]
	await until(func() -> bool: return r.stage == "work", 150.0)
	var c: Traffic.Car = r.units[0].engine
	var had := g.truck.global_transform
	g.truck.put(c.pos + c.dir.cross(Vector3.UP) * 3.6, c.dir)
	g.truck.get_in(g.player)
	var from: float = r.all
	await until(func() -> bool: return r.stage == "back", 40.0)
	ok(r.stage == "back" and r.all - from < 20.0, "it makes room for a player whom it would hold in, after %.0f s" % (r.all - from))
	g.truck.get_out()
	g.truck.put(had.origin, -had.basis.z)
	await until(func() -> bool: return w.scenes.is_empty(), 90.0)
	await _clear("boxed", r.at)


func _ladder() -> void:
	var p: Premises.Place = null
	for q: Premises.Place in g.main.premises.places:
		if "Ladder" in g.air.company(q) and (p == null or w._gap(q.gate(-3.0)) < w._gap(p.gate(-3.0))):
			p = q
	ok(p != null, "a building whose company has a ladder truck")
	if p == null:
		return
	await g.visit(p, false)
	await wait(4.0)
	_known.clear()
	pops.clear()
	g.watch._send(p)
	ok(w.scenes.size() == 1 and w.scenes[0].kind == "ladder", "%s comes to %s" % [g.air.company(p), p.d.name])
	if w.scenes.is_empty():
		return
	var r := w.scenes[0]
	_watch(r)
	var there := await until(func() -> bool: return r.stage == "work" or r not in w.scenes, 200.0)
	ok(there and r in w.scenes, "the ladder truck is there after %.0f s, the engine: %s" % [r.all, g.watch.state(p.id)])
	if there and not r.units.is_empty() and r.units[0].engine:
		var c: Traffic.Car = r.units[0].engine
		await _pic("ladder", c.pos + c.dir * 15.0 - c.dir.cross(Vector3.UP).normalized() * 7.0 + Vector3(0, 3.0, 0), c.pos + Vector3(0, 1.5, 0))
	var over := await until(func() -> bool: return w.scenes.is_empty(), 400.0)
	ok(over and not w.last.at_once, "and leaves when the engine does, after %.0f s" % r.all)
	await _clear("ladder", r.at)


func _crash() -> void:
	var s: SignalSite = null
	var hit := false
	for i in 9000:
		s = _near()[i % mini(3, _near().size())]
		if g.crashes.happen(s, "angle"):
			hit = await until(func() -> bool: return not g.crashes.events.is_empty(), 6.0)
			if hit:
				break
		await get_tree().physics_frame
	ok(hit, "two cars meet")
	if not hit:
		return
	var e: Dictionary = g.crashes.events[0]
	var from := [INF]
	await until(func() -> bool:
		if e.police != null and from[0] == INF:
			from[0] = e.police.pos.distance_to(w.game.where())
		return e.came > 0.0, 200.0)
	ok(e.came > 0.0, "a patrol car is there after %.0f s, from %.0f m off" % [e.came, from[0]])
	await until(func() -> bool: return not w.scenes.is_empty(), 15.0)
	ok(not w.scenes.is_empty() and w.scenes[0].kind == "crash", "the officer gets out")
	if w.scenes.is_empty():
		return
	var r := w.scenes[0]
	await until(func() -> bool: return r.talked > 0 and r.crew[0].there(), 60.0)
	print("      drivers to be seen: ", e.people.map(func(n: Node3D) -> bool: return n.visible))
	ok(e.people.any(func(n: Node3D) -> bool: return r.crew[0].global_position.distance_to(n.global_position) < 2.5), "and talks to a driver: %s, %d so far, %s m off, on the way %s, %s, crash %.0f s" % [r.stage, r.talked, e.people.map(func(n: Node3D) -> float: return snappedf(r.crew[0].global_position.distance_to(n.global_position), 0.1)), r.crew[0].way, r.crew[0].global_position, e.t])
	if not e.people.is_empty():
		var by: Vector3 = r.crew[0].global_position
		var off := (by - g.crashes.middle(e)) * Vector3(1, 0, 1)
		await _pic("crash", by + off.normalized() * 6.0 + off.normalized().cross(Vector3.UP) * 3.0 + Vector3(0, 2.4, 0), by.lerp(g.crashes.middle(e), 0.4) + Vector3(0, 0.8, 0))
	var c: Traffic.Car = e.police
	var away := await until(func() -> bool: return e not in g.crashes.events, 500.0)
	ok(away, "the wrecks are cleared after %.0f s" % e.t)
	await until(func() -> bool: return w.scenes.is_empty(), 60.0)
	ok(w.scenes.is_empty() and (c not in g.main.traffic.cars or c.trouble == 0.0 and not c.beacon), "the officer is back in the car and drives off")
	await wait(20.0)
	print("      ", aired)
	await _clear("crash", s.at)


func _wires() -> void:
	var s: SignalSite = null
	var hit := false
	for i in 9000:
		for q: SignalSite in _near():
			if g.crashes.happen(q, "pole"):
				s = q
				hit = await until(func() -> bool: return g.crashes.events.any(func(e: Dictionary) -> bool: return e.pole >= 0), 6.0)
				break
		if hit:
			break
		if g.crashes.events.is_empty():
			await get_tree().physics_frame
		else:
			g.crashes.clear()
	ok(hit, "a car takes a pole down")
	if not hit:
		return
	var e: Dictionary = g.crashes.events[0]
	var r := {}
	await until(func() -> bool:
		for q in w.scenes:
			if q.kind == "wires":
				r.merge({"r": q})
		return not r.is_empty(), 40.0)
	ok(not r.is_empty(), "an engine is sent for the wires")
	if r.is_empty():
		return
	r = r.r
	_watch(r)
	await until(func() -> bool: return r.stage == "work", 200.0)
	ok(r.stage == "work" and r.crew.size() == 2, "it is there after %.0f s" % r.all)
	await until(func() -> bool: return r not in w.scenes, 250.0)
	ok(r not in w.scenes, "and done after %.0f s" % r.all)
	print("      ", aired)
	await until(func() -> bool: return e not in g.crashes.events and w.scenes.is_empty(), 400.0)
	for q in g.signals.awake:
		q.fallen.clear()
	await _clear("wires", s.at)


## What is heard from whoever runs the streets is looked over, and said.
func _words() -> void:
	var name_: String = _near()[0].d.name
	for good: Array in [["crash", 5, [name_, "angle", 2, true, false, "Unit 12"]], ["run", 6, [name_, "wires", "Engine 2"]], ["signal", 7, [name_, "dark", "Unit 14", false]], ["scene", 5, ["two"]], ["news", 5, ["lane"]], ["clear", 5, [false]], ["medic", 8, [name_]]]:
		ok(Wire.sane("air", good), "%s may be said" % good[0])
		g.air.heard(good)
	for bad: Variant in [["crash", 5, []], ["signal", 5, [name_, "fixed", "Unit 14", false]], ["shout", 1, [""]], ["scene", 5, ["nothing"]], [], "x", ["medic", -1, [name_]], ["medic", 1, ["x".repeat(500)]]]:
		ok(not Wire.sane("air", bad), "but not %s" % str(bad).left(50))
	await wait(90.0)
	print("      ", aired)
	ok(aired.any(func(l: String) -> bool: return "Unit 12" in l) and aired.any(func(l: String) -> bool: return "Engine 2" in l) and aired.any(func(l: String) -> bool: return "Unit 14" in l), "with the units that are seen there")
	ok(w.scenes.is_empty(), "and nobody is sent from here for it")
	# A player's own job is told by the desk, in whatever trade it was.
	var c: Crew = g.crews.water
	var was := c.practice
	aired.clear()
	for practice: bool in [true, false]:
		c.practice = practice
		c.finished.emit({"kind": "hydrant_hit", "title": "Hydrant", "spot": "%s, 8 inch main" % name_.get_slice(" at ", 0), "total": 96, "stars": 5, "notes": [], "pay": 0.0, "parts": 0.0, "bill": 0.0, "minutes": 9.0, "was": "", "level": "", "said": ""})
		await wait(45.0)
		var told := aired.filter(func(l: String) -> bool: return "Water 1" in l and name_.get_slice(" at ", 0) in l)
		ok(told.size() == (0 if practice else 1), "a finished job is%s on the air: %s" % [" not" if practice else "", told])
	c.practice = was


## A dispatcher has sent somebody to a dark signal, and has said so.
func _desk() -> void:
	var s: SignalSite = _near()[0]
	ok(not w.officer_for(s.at), "nobody goes where the signal runs")
	var was := PoliceTrade.darken(s)
	await wait(1.0)
	ok(not w.officer_for(s.at + Vector3(3000, 0, 0)), "nor by car to where nobody would see it")
	var calls := func() -> int: return g.air.desk.incidents.values().filter(func(i: Dictionary) -> bool: return i.kind == "signal").size()
	var had: int = calls.call()
	ok(w.officer_for(s.at) and w.scenes.size() == 1, "whom a dispatcher sends comes by car")
	var r := w.scenes[0]
	ok(await until(func() -> bool: return r.has("posted"), 200.0) and g.police.details.list.has(s.id), "and directs traffic")
	# That the signal is dark may still be mentioned when the air is quiet: it is true.
	print("      ", aired)
	ok(r.nr == 0 and calls.call() <= had, "and nobody is sent there on the air a second time")
	# The call is closed at the desk.
	g.police.details.recall_from(s.at)
	ok(await until(func() -> bool: return w.scenes.is_empty(), 90.0) and not w.last.at_once, "and leaves when the call is closed")
	PoliceTrade.lighten(s, was)
	await wait(1.0)
	await _clear("desk", s.at)


func _cost() -> void:
	var from := Time.get_ticks_usec()
	for i in 1000:
		w._process(0.0166)
	print("      %.2f us a picture with nothing to do" % ((Time.get_ticks_usec() - from) / 1000.0))
	from = Time.get_ticks_usec()
	for i in 10:
		var c := w.car_to(_near()[0].at)
		if c:
			g.main.traffic.pull(c)
	print("      %.1f ms to find a car its way" % ((Time.get_ticks_usec() - from) / 10000.0))
