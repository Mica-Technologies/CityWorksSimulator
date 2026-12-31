extends Node
## Who comes when the radio sends somebody to a place near the player, in the whole city, without a window:
##   godot --headless --fixed-fps 30 --path game res://scenes/seen_test.tscn -- --test [--only=signal,crash]
## Each kind of call: the vehicle comes from out of sight by road, its people do their part and walk back, it drives
## off, and the street is as it was. Nobody comes to a place where the player has a job.
## With a window, `--pics=<folder>` takes a picture of each.

const PARTS := ["signal", "before", "flash", "job", "run", "boxed", "crash", "wires", "words", "desk", "ladder", "taken", "close", "feeder", "cones", "return"]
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


## Goes to where most signals are near each other, if there are fewer than that around the player.
func _among(least: int) -> void:
	if _near().size() >= least:
		return
	var all: Array = g.signals.corners.filter(func(s: SignalSite) -> bool: return not Hybrid.is_one(s.d))
	var most := 0
	var to: SignalSite = null
	for s: SignalSite in all:
		var n := all.filter(func(o: SignalSite) -> bool: return s.at.distance_to(o.at) < 300.0).size()
		if n > most:
			most = n
			to = s
	print("      to %s, with %d signals around" % [to.d.name, most])
	await g.arrive(to, true)
	await wait(5.0)
	pops.clear()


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
	await until(func() -> bool: return r.has("posted"), 40.0)
	ok(r.get("posted", false) and g.main.traffic.officers.has(int(s.d.node)) and not r.crew[0].visible, "and directs traffic in the middle")
	await wait(6.0)
	if c:
		var side: Vector3 = r.spot.right
		await _pic("signal", c.pos + c.dir * 6.0 + side * 3.4 + Vector3(0, 2.6, 0), s.at + Vector3(0, 0.8, 0))
	ok(g.police.details.words().has(s.id), "for the others to see too")
	await wait(34.0)
	ok(r.stage == "work", "as long as it is dark")
	PoliceTrade.lighten(s, was)
	ok(await until(func() -> bool: return not w.scenery().is_empty() and w.scenery()[0] is Human, 60.0), "who see them walk back as well")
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
	ok(w.officer_to(s) and await until(func() -> bool: return not w.scenes.is_empty(), 60.0), "somebody goes to a flashing signal")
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


## A call the player has: an officer comes to help with the traffic and stays while the player works. Only a call of the
## police is the player's own.
func _job() -> void:
	var s: SignalSite = _near()[0]
	var was := PoliceTrade.darken(s)
	await wait(1.0)
	var held: Dictionary = g.jobs.active
	g.jobs.active = g.jobs.make("police_off", s)
	var own := g.police.active
	g.police.active = {"kind": "dark", "title": "Signal dark", "spot": s.d.name, "at": s.at}
	g.trade = "police"
	ok(not w.officer_to(s), "nobody takes a police officer's own job")
	g.trade = "signal"
	ok(w.officer_to(s), "but the crew of the signal shop gets one")
	var p: Dictionary = w.posts[s.id]
	await until(func() -> bool: return p.scene.has("posted"), 120.0)
	ok(p.scene.get("posted", false), "the officer is at work")
	await wait(60.0)
	ok(p.scene.get("stage", "") == "work" and g.police.details.list.has(s.id), "and stays while the player is")
	g.trade = "police"
	w._attend(p, 0.25)
	g.trade = "signal"
	g.police.active = own
	var over := await until(func() -> bool: return w.scenes.is_empty(), 90.0)
	ok(over and not w.last.at_once and w.posts.is_empty(), "but leaves the place to a player who is with the police")
	g.jobs.active = held
	PoliceTrade.lighten(s, was)
	await wait(1.0)
	await _clear("job", s.at)


## From the moment a job is taken until somebody directs traffic there, for a player who drives to it at the speed of the
## street and never waits at a light.
func _taken() -> void:
	const PACE := 13.0                # metres a second
	var net := Wayfinder.table(g.main.world.net)
	w.by_chance = true
	for q: Array in [[350.0, "police_off"], [500.0, "ls_open"], [700.0, "surge"], [900.0, "controller_dead"], [1100.0, "police_off"], [1300.0, "ground"]]:
		var here := g.where()
		var s: SignalSite = null
		for o: SignalSite in g.signals.corners:
			if o.cab.mode == Cabinet.NORMAL and o.approaches.size() > 2 and Jobs.suits(q[1], o) and not g.jobs._busy(o) and not _had_one.has(o.id) and (s == null or absf(w._gap(o.at) - q[0]) < absf(w._gap(s.at) - q[0])):
				s = o
		_had_one[s.id] = true
		aired.clear()
		var way := Wayfinder.find(net, Vector2(here.x, here.z), Vector2(0, 1), Vector2(s.at.x, s.at.z))
		var park: Array = g.parking(s)
		var from := _clock
		var j := g.jobs.make(q[1], s)
		g.jobs.take(j)
		var out := await until(func() -> bool: return w.posts.has(s.id), 5.0)
		var sent := _clock - from
		g.truck.get_in(g.player)
		var m := way.from
		# Only the one who was sent: others are out on calls of their own.
		var who: String = g.air.desk.incidents[g.air._numbers[w.posts[s.id].nr]].units[0] if out else ""
		var there := [INF, INF]        # seconds until the officer is there, and how far the player still was
		while m < way.to:
			await get_tree().physics_frame
			var p := _on_way(way, m)
			# Not with Truck.put, which clears the street before it.
			g.truck.global_position = p[0]
			g.truck._basis_y = atan2(-p[1].x, -p[1].z)
			g.truck.speed = 0.0
			m += PACE / 30.0
			if there[0] == INF and g.police.details.list.has(s.id):
				there = [_clock - from, way.to - m]
		park = g.parking(s)              # from afar, with the ground there not built yet, it can come out as another place
		g.truck.put(park[0], park[1])
		g.truck.get_out()
		var arrived := _clock - from
		if there[0] == INF:
			await until(func() -> bool: return g.police.details.list.has(s.id), 200.0)
			there = [_clock - from if g.police.details.list.has(s.id) else INF, 0.0]
		print("      %s, %s, %d m: sent after %.0f s, there after %.0f s with %d m to go, the player after %.0f s" % [q[1], s.d.name, way.to - way.from, sent, there[0], there[1], arrived])
		# From so near that the player could see the place when it happened, the car has to come by road.
		var near := way.to - way.from < 450.0
		ok(out and there[0] < (75.0 if near else arrived), "%s: the officer is there %s" % [q[1], "first" if there[0] < arrived else "soon"])
		await wait(8.0)
		var r: Dictionary = w.posts[s.id].scene if w.posts.has(s.id) else {}
		var car: Traffic.Car = r.units[0].engine if not r.is_empty() and not r.units.is_empty() else null
		ok(car != null and car.pos.distance_to(Vector3(s.d.cabinet.p[0], car.pos.y, s.d.cabinet.p[2])) > 8.0 and car.pos.distance_to(g.truck.global_position) > 15.0, "%s: with the car at the curb, clear of the cabinet and of the truck: %s" % [q[1], r.get("spot") if car == null else "%.0f m, %.0f m" % [car.pos.distance_to(Vector3(s.d.cabinet.p[0], car.pos.y, s.d.cabinet.p[2])), car.pos.distance_to(g.truck.global_position)]])
		await wait(40.0)
		ok(g.police.details.list.has(s.id), "%s: and stays while the player works" % q[1])
		var f := g.air.facts()
		ok(s.d.name not in f.dark and s.d.name not in f.flash, "%s: and nobody else is asked to go there" % q[1])
		ok(_units_said(who, "10-23 (on scene)").size() == 1, "%s: which the radio says once: %s" % [q[1], aired])
		ok(aired.any(func(l: String) -> bool: return l.begins_with("Dispatch: Unit ") and s.d.name.get_slice(" at ", 0) in l), "%s: and where they were sent" % q[1])
		ok(_units_said(who, "city works is here").size() + _units_said(who, "signal crew is here").size() == 1, "%s: and that the crew has come, once: %s" % [q[1], aired])
		aired.clear()
		_mend(s)
		from = _clock
		var ran := [_clock]           # it flashes for a while before it runs
		await until(func() -> bool:
			if s.cab.mode != Cabinet.NORMAL:
				ran[0] = _clock
			return not g.police.details.list.has(s.id), 90.0)
		ok(_clock - ran[0] > 4.0 and _clock - ran[0] < 20.0, "%s: they stop %.0f s after it runs again" % [q[1], _clock - ran[0]])
		ok(await until(func() -> bool: return not w.posts.has(s.id), 120.0) and not w.last.get("at_once", true), "%s: walk back and drive off, %.0f s after it" % [q[1], _clock - ran[0]])
		g.jobs.active = {}
		await wait(15.0)
		ok(_units_said(who, "10-8 (in service)").size() == 1, "%s: and say so once: %s" % [q[1], aired])
	w.by_chance = false


## What this unit said with that in it. The desk may ask for it again, and then it is the same words twice, without who it
## is. An answer to how it goes ("still 10-23") is no second report.
func _units_said(who: String, what: String) -> Array:
	var out := []
	for l in aired:
		var said := l.trim_prefix(who + ": ").trim_prefix(who + ", ").to_lower()
		if l.begins_with(who + ": ") and what in said and "still" not in said and said not in out:
			out.append(said)
	return out


func _mend(s: SignalSite) -> void:
	g.jobs.heal(s)


func _on_way(x: Wayfinder.Way, s: float) -> Array:
	for i in x.pts.size() - 1:
		if x.cum[i + 1] >= s and x.cum[i + 1] > x.cum[i]:
			var p := x.pts[i].lerp(x.pts[i + 1], clampf((s - x.cum[i]) / (x.cum[i + 1] - x.cum[i]), 0.0, 1.0))
			var d := (x.pts[i + 1] - x.pts[i]).normalized()
			var at := Vector3(p.x - d.y * 2.6, 0, p.y + d.x * 2.6)
			at.y = g.main.world.ground(at, 60.0, 90.0)
			return [at, Vector3(d.x, 0, d.y)]
	return [Vector3(x.pts[-1].x, g.main.world.ground(Vector3(x.pts[-1].x, 0, x.pts[-1].y), 60.0, 90.0), x.pts[-1].y), Vector3.FORWARD]


## The player stands at the corner when it happens, and looks: the car comes by road.
func _close() -> void:
	var took := []
	var curb := 0
	await _among(5)
	for s: SignalSite in _near().slice(0, 5):
		var park := g.parking(s)
		g.truck.put(park[0], park[1])
		g.player.global_position = park[0] + (park[1] as Vector3).cross(Vector3.UP) * 3.0 + Vector3(0, 0.3, 0)
		await wait(2.0)
		var was := PoliceTrade.darken(s)
		# There is a line at each street by now, as when a signal has been out for a while.
		await wait(45.0)
		g.player.face(atan2(-(s.at.x - g.player.global_position.x), -(s.at.z - g.player.global_position.z)))
		if not w.officer_to(s):
			ok(false, "somebody can go to %s" % s.d.name)
			PoliceTrade.lighten(s, was)
			continue
		var p: Dictionary = w.posts[s.id]
		var from := _clock
		if not p.scene.is_empty():
			_watch(p.scene)
		await until(func() -> bool: return g.police.details.list.has(s.id), 260.0)
		took.append(roundi(_clock - from) if g.police.details.list.has(s.id) else 999)
		print("      %s, %d m off: %d s" % [s.d.name, w._gap(s.at), took[-1]])
		if g.police.details.list.has(s.id):
			# The rest of the way for the car, if the officer went ahead of it.
			ok(await until(func() -> bool: return p.scene.get("stage", "") == "work", 90.0), "and the car is there after %.0f s" % (_clock - from))
			var c: Traffic.Car = p.scene.units[0].engine if not p.scene.units.is_empty() else null
			curb += int(c != null)
			ok(c == null or c.lane == p.scene.spot.lane and c.lat > 0.3, "at the curb" if c else "or has driven on, for it only stood in the line")
		PoliceTrade.lighten(s, was)
		await until(func() -> bool: return w.posts.is_empty(), 150.0)
		await wait(15.0)
	ok(curb >= 3, "%d of the cars stand at the curb" % curb)
	ok(took.size() == 5 and took.max() < 90, "by road, before the player's eyes, they take %s s" % [took])


## A line is down, and more signals are dark than there are officers.
func _feeder() -> void:
	await _among(5)
	var l := _near()
	var dark: Array = l.slice(0, 7)
	w._had.clear()
	var was := {}
	for s: SignalSite in dark:
		was[s] = PoliceTrade.darken(s)
	w.by_chance = true
	await until(func() -> bool: return w.posts.size() >= SeenCalls.OFFICERS, 90.0)
	await wait(20.0)
	ok(w.posts.size() == SeenCalls.OFFICERS, "%d of %d dark signals have an officer" % [w.posts.size(), dark.size()])
	print("      ", dark.map(func(s: SignalSite) -> String: return "%s, %d m, %d an hour%s" % [s.d.name, w._gap(s.at), g.storms.volume(s), ", an officer" if w.posts.has(s.id) else ""]))
	var worst := -INF
	for id: int in w.posts:
		worst = maxf(worst, w._weight(w.posts[id].site))
	ok(dark.all(func(s: SignalSite) -> bool: return w.posts.has(s.id) or w._weight(s) > worst or not w._fit(s)), "where the player is near and the streets are busy")
	var left: Array = dark.filter(func(s: SignalSite) -> bool: return not w.posts.has(s.id) and w._fit(s))
	if not left.is_empty():
		var s: SignalSite = left[-1]
		g.jobs.take(g.jobs.make("police_off", s))
		ok(await until(func() -> bool: return w.posts.has(s.id), 5.0), "and whichever the player takes gets one at once")
		ok(w.posts.size() <= SeenCalls.OFFICERS + 1, "with %d in all" % w.posts.size())
	await until(func() -> bool: return g.police.details.list.size() >= SeenCalls.OFFICERS, 150.0)
	ok(g.police.details.list.size() >= SeenCalls.OFFICERS, "%d of them direct traffic" % g.police.details.list.size())
	for s: SignalSite in dark:
		PoliceTrade.lighten(s, was[s])
		s.cab.sw.police_signals = true
	g.jobs.active = {}
	ok(await until(func() -> bool: return w.posts.is_empty() and w.scenes.is_empty(), 200.0), "the power is back, and all of them leave")
	w.by_chance = false
	await wait(10.0)
	await _clear("feeder", dark[0].at)


## The player works in the junction with cones out, and closes the lane where the patrol car stands.
func _cones() -> void:
	var s: SignalSite = _near()[0]
	var was := PoliceTrade.darken(s)
	await wait(1.0)
	var t: Traffic = g.main.traffic
	ok(w.officer_to(s), "an officer is sent")
	var p: Dictionary = w.posts[s.id]
	await until(func() -> bool: return p.scene.get("stage", "") == "work" and p.scene.has("posted"), 150.0)
	var had := g.truck.global_transform
	# Under a signal head, as far out as the bucket needs it: next to the officer.
	var parked: Vector3 = p.scene.units[0].engine.dir
	var h := Vector3.ZERO
	for a: Dictionary in s.approaches:
		var way := Vector3(a.heading[0], 0, a.heading[1])
		if h == Vector3.ZERO or way.dot(parked) < h.dot(parked):
			h = way
	var at := s.at - h.cross(Vector3.UP) * 0.6 - h * 1.0
	at.y = g.main.world.ground(at, at.y, at.y + 1.0)
	g.truck.put(at, h)
	g.truck.set_cones(true)
	await wait(12.0)
	var f: PoliceFigure = g.police.details.list.get(s.id, {}).get("figure")
	ok(is_instance_valid(f) and absf((f.global_position - g.truck.global_position).dot(h.cross(Vector3.UP).normalized())) > 2.5, "the officer steps aside for a truck in the junction")
	var o: Officer = t.officers.get(int(s.d.node))
	print("      ", p.scene.get("stage"))
	var went := o.passed if o else 0
	await wait(60.0)
	ok(o != null and is_same(t.officers.get(int(s.d.node)), o) and o.passed > went, "and gets the traffic past the cones: %d cars in a minute" % (o.passed - went if o else 0))
	ok(g.crashes.events.is_empty() and (o == null or o.hits == 0), "and nobody meets")
	print("      cones: %d lanes with a flagger, %d closed, %d ways led round" % [t.rules.size(), t.closed.size(), t.laid.size()])
	g.truck.set_cones(false)
	g.truck.put(had.origin, -had.basis.z)
	await wait(5.0)
	var c: Traffic.Car = p.scene.units[0].engine if not p.scene.units.is_empty() else null
	ok(c != null, "the patrol car was in nobody's way")
	if c:
		t.closed[c.lane] = maxf(4.0, c.s - 25.0)
		ok(await until(func() -> bool: return c.trouble == 0.0 and c.parks == 0.0, 5.0), "and drives off when its lane is closed")
		await wait(30.0)
		ok(is_same(t.officers.get(int(s.d.node)), o), "while the officer stays")
		t.closed.erase(c.lane)
	# A player with the police comes to do it by hand.
	var own := Officer.at(t, s)
	own.start()
	ok(await until(func() -> bool: return w.posts.is_empty(), 60.0) and is_same(t.officers.get(int(s.d.node)), own), "and goes when somebody else directs traffic")
	own.stop()
	PoliceTrade.lighten(s, was)
	await until(func() -> bool: return w.posts.is_empty(), 150.0)
	await _clear("cones", s.at)


## Gone there at once instead of driving, and a career that is taken up again in the middle of the job.
func _return() -> void:
	w.by_chance = true
	var far: SignalSite = null
	for q: SignalSite in g.signals.corners:
		if Jobs.suits("police_off", q) and q.approaches.size() > 3 and w._gap(q.at) > 900.0 and not g.jobs._busy(q) and not w.curb_by(q, Vehicles.LENGTH.police).is_empty() and (far == null or w._gap(q.at) < w._gap(far.at)):
			far = q
	g.jobs.take(g.jobs.make("police_off", far))
	await until(func() -> bool: return w.posts.has(far.id), 5.0)
	await g.arrive(far, true)
	_known.clear()
	await until(func() -> bool: return g.police.details.list.has(far.id), 5.0)
	await wait(0.2)
	pops.clear()                      # not before the player's eyes: they have only just come
	ok(g.police.details.list.has(far.id), "whoever goes there at once finds the officer at work")
	await wait(40.0)
	aired.clear()
	Saves.folder = "user://seen_test"      # only so that it is saved at all: with `away` nothing is written to it
	g.keeper.forced = true
	ok(g.keeper.save_now(), "the career is saved")
	g.started = false
	g.jobs.active = {}
	await wait(3.0)
	ok(w.posts.is_empty(), "the day is over, and nobody is there any more")
	await g.begin("continue")
	await until(func() -> bool: return g.keeper._half.is_empty() and not g.jobs.active.is_empty(), 20.0)
	g.keeper.forced = false
	Saves.folder = Saves.HOME
	var s: SignalSite = g.jobs.active.get("site")
	ok(s != null, "the career goes on with the job in hand")
	if s == null:
		return
	ok(await until(func() -> bool: return w.posts.has(s.id) and w.posts[s.id].there, 20.0), "and an officer is there already")
	await g.arrive(s, true)
	await until(func() -> bool: return g.police.details.list.has(s.id), 5.0)
	await wait(0.2)
	pops.clear()                      # not before the player's eyes: they have only just come
	ok(g.police.details.list.has(s.id), "for whoever gets there")
	await wait(20.0)
	ok(not aired.any(func(l: String) -> bool: return l.begins_with("Unit ") and ("10-76" in l or "on my way" in l or "en route" in l)), "who was not sent only now: %s" % [aired])
	_mend(s)
	ok(await until(func() -> bool: return w.posts.is_empty(), 150.0), "and leaves when the signal runs")
	g.jobs.active = {}
	w.by_chance = false


var _had_one := {}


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
	ok(w.officer_for(s.at) and await until(func() -> bool: return w.scenes.size() == 1, 60.0), "whom a dispatcher sends comes by car")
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
	var s := _near()[0] as SignalSite
	w._ours[s.id] = "dark"
	from = Time.get_ticks_usec()
	w._curb_for(s)
	print("      %.1f ms to find it a place at the curb" % ((Time.get_ticks_usec() - from) / 1000.0))
	from = Time.get_ticks_usec()
	w._all_sites()
	print("      %.2f ms to look at every signal of the city, every other second" % ((Time.get_ticks_usec() - from) / 1000.0))
