class_name MetroPlay
extends RefCounted
## A train operator's day done by the walk-through alone: every step is read off the coach and done with the keys and the crosshair.
## The same is played in a window (--auto=metro, metro_b, metro_ride) and without one (scenes/metro_city_test.tscn).

var t: Node
var g: Game
var w: MetroTrade
var m: Metro
var speed := 6.0                    # how many times as fast the city goes while a train runs
var same_ := 0


func _init(test: Node) -> void:
	t = test
	g = test.game
	w = g.metro
	m = g.main.metro


func call_(part: String) -> void:
	match part:
		"metro":
			await job("first")
			await job("round")
		"metro_b":
			# --only=held,door plays just those.
			var only: PackedStringArray = str(GameState.args.get("only", "held,door,slow,alarm,brake,power,red")).split(",")
			if GameState.args.has("only"):
				await tour()
			for k in only:
				if k == "red":
					await red()
				else:
					await job(k)
		"metro_turn":
			await job("round", true)
		"metro_ways":
			await ways()
		"metro_lifts":
			await lifts()
		"metro_red":
			await red()
		"metro_ride":
			await ride()
		_:
			await job(part.trim_prefix("metro_"), true)


## `short`: once under way the train is put near the end of the line, so that turning back can be tried without the long run.
func job(kind: String, short := false) -> void:
	Kit.reset()
	var j := w.make(kind)
	t.ok(j.get("spot", "") != "", "%s has a place" % kind)
	w.take(j)
	await w.go_to(j)
	var c := w.helper as MetroCoach
	c.turn(true)
	Engine.time_scale = speed
	var last := ""
	var same := 0
	var shots := {}
	var began: float = m.sim.time
	while m.sim.time - began < 5400.0:
		await t.frames(1)
		c.refresh()
		if c.step.is_empty():
			continue
		if c.step.id == "report":
			break
		if c.step.id != last:
			last = c.step.id
			same = 0
			if GameState.args.has("steps"):
				var tr := w.train()
				print("  %.0f s, frame %d, %s %s: %s%s" % [Time.get_ticks_msec() / 1000.0, Engine.get_process_frames(), Hud.clock(m.sim.time), last, c.step.do, "" if tr == null else "  [x %.1f v %.1f %s]" % [tr.x, tr.v, tr.state]])
		same += 1
		same_ = same
		if short and w.train() and w.train().state == "run" and not w.train().ai and w.train().v > 8.0 and _dull(w.train()):
			_jump(w.train())
		if same > (40 if c.step.act[0] not in ["wait", "notch", "walk", "ride", "board"] else 60000):
			break
		if not shots.has(last) and last in ["track", "sit_0", "notch", "dwell", "through", "door", "rider"]:
			shots[last] = true
			await t.pic("metro_%s_%s" % [kind, last])
			if last == "notch" and GameState.args.has("only"):
				await desk(kind)
		if GameState.args.has("only") and w.seated() and w.train().v > 5.0:
			await _portal(w.train(), shots)
		Engine.time_scale = speed
		await _do(c)
	_let_go()
	Engine.time_scale = 1.0
	t.ok(c.step.get("id", "") == "report", "%s: the walk-through leads to the report (stopped at %s: %s)" % [kind, c.step.get("id", "nothing"), c.step.get("do", "")])
	var left: Array = w.checks().filter(func(x: Array) -> bool: return not x[1]).map(func(x: Array) -> String: return x[0])
	t.ok(left.is_empty(), "%s: everything is done %s" % [kind, left])
	if not left.is_empty():
		w.give_up()
		return
	var worst := 0.0
	for s: Dictionary in w.active.stops:
		worst = maxf(worst, absf(s.off))
	t.ok(worst <= 1.0, "%s: every stop within a meter of the mark, the worst %.2f" % [kind, worst])
	var n: int = w.active.stops.size()
	var r := w.close(kind)
	print("  %s: %d marks, %d stops, the worst %.2f m off, %.0f minutes %s" % [kind, r.total, n, worst, (m.sim.time - began) / 60.0, r.notes])
	t.ok(r.total >= 90, "%s: %d marks %s" % [kind, r.total, r.notes])


## Pictures of the desk from the seat: straight ahead, in a smaller window, and of the switches on both sides.
func desk(kind: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var was := Engine.time_scale
	Engine.time_scale = 1.0
	var yaw: float = m.ride.cars.cars[m.ride.c].global_rotation.y
	var full := g.get_window().size
	for q: Array in [["seat", 0.0, -0.12, full], ["seat_720", 0.0, -0.12, Vector2i(1280, 720)], ["left", 0.65, -0.3, full], ["right", -0.6, -0.3, full], ["screen", -0.75, 0.0, full], ["side", -1.4, 0.0, full]]:
		g.get_window().size = q[3]
		g.player.face(yaw + q[1], q[2])
		await t.get_tree().create_timer(0.6).timeout
		await t.pic("metro_%s_%s" % [kind, q[0]])
	g.get_window().size = full
	Engine.time_scale = was


## Pictures on the way: in the tunnel, before its mouth, at it and beyond.
func _portal(tr: MetroTrain, shots: Dictionary) -> void:
	if DisplayServer.get_name() == "headless" or not tr.path.roofed(tr.x - 60.0) and not shots.has("mouth"):
		return
	for q: Array in [["tunnel", 600.0, true], ["before", 180.0, false], ["mouth", 40.0, false], ["out", -30.0, false]]:
		if shots.has(q[0]) or tr.path.roofed(clampf(tr.x + q[1], 0.0, tr.path.length)) != q[2]:
			continue
		shots[q[0]] = true
		var was := Engine.time_scale
		Engine.time_scale = 1.0
		g.player.face(m.ride.cars.cars[m.ride.c].global_rotation.y, -0.12)
		await t.get_tree().create_timer(0.25).timeout
		await t.pic("metro_%s" % q[0])
		Engine.time_scale = was


## Pictures of a station from the street down to the platform.
func tour() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for id: String in ["webster", "crossing"]:
		var s: MetroNet.Station = m.net.stations[id]
		var l := _way_down(s, 0)
		var at := func(p: Vector3, to: Vector3) -> Array: return [p + Vector3(0, 0.05, 0), atan2(p.x - to.x, p.z - to.z)]
		var side := 5.0 if s.kind == "side" else 3.0
		var list := [["street", at.call(l[0], l[1])], ["steps", at.call(l[1], l[2])], ["foot", at.call(l[2], l[1])], ["hall", at.call(l[5], l[6])], ["down", at.call(l[6], l[7])],
			["platform", at.call(s.place(20.0, 1.05, side), s.place(38.0, 1.05, side + 0.4))], ["map", at.call(s.place(24.6, 1.05, 5.0 if s.kind == "side" else 1.9), s.place(24.6, 1.05, 7.0 if s.kind == "side" else 0.0))],
			["across", at.call(s.place(4.0, 1.05, side), s.place(0.0, 1.05, -side))]]
		for q: Array in list:
			await m.put(q[1][0], q[1][1])
			await t.get_tree().create_timer(1.4).timeout
			await t.pic("metro_%s_%s" % [id, q[0]])


## What this run is about is over, and there are more stations to come.
func _dull(tr: MetroTrain) -> bool:
	var n := tr.path.stops.size()
	if tr.trip.i >= n - 1 or w.active.stops.is_empty() or tr.path.stops[n - 1].x - tr.x < 800.0:
		return false
	if w.active.kind in MetroTrade.FAULTS:
		return w.did("fixed") > 0 and w.did("written") > 0
	if w.active.kind == "slow":
		for s: Dictionary in tr.path.stops:
			if s.id == "canal":
				return tr.x > s.x + 750.0
	return w.active.kind != "first"


## Puts the train a little before the last station of its way, on time.
func _jump(tr: MetroTrain) -> void:
	var n := tr.path.stops.size() - 1
	for i in n:
		tr.path.stops[i].done = true
	m.sim.trains.assign(m.sim.trains.filter(func(o: MetroTrain) -> bool: return o == tr or o.line != tr.line))
	tr.x = tr.path.stops[n].x - 600.0
	tr.trip.i = n
	tr.trip.start += m.sim.time + 70.0 - m.sim.due(tr, n, false)
	m.sim.held.clear()
	m.sim._occupy()


# ---------------------------------------------------------------- doing what it says

const MOVES := ["forward", "back", "left", "right", "run", "jump", "train_power", "train_brake", "train_left", "train_right"]


func _let_go() -> void:
	for a: String in MOVES:
		Input.action_release(a)


func _do(c: MetroCoach) -> void:
	var s: Dictionary = c.step
	var act: Array = s.act
	if act[0] not in ["walk", "ride", "board", "notch"]:
		_let_go()
	if same_ % 400 == 1199 and GameState.args.has("steps") and w.train():
		var tr := w.train()
		print("  still %s %s: x %.1f v %.2f notch %d limit %d room %.0f %s, aim %s, next %s" % [c.step.id, act, tr.x, tr.v, tr.notch, tr.code, tr.room, tr.why, tr.aim(), tr.next_stop().get("id")])
	match act[0]:
		"wait":
			pass
		"notch":
			_handle(int(act[1]))
		"doors":
			await _hold_door(act[1])
		"stand":
			await t.key(Keys.of("train_stand"))
		"walk", "board":
			if same_ % 300 == 599:
				print("  still walking, at %s to %s, doors %s, in the car %s" % [g.player.global_position, act[1] if act.size() > 1 else (m.doorway(w.train()) if m.doorway(w.train()) != null else g.player.global_position), w.train().doors, m.shown[w.train()].cars[0].global_transform.affine_inverse() * g.player.global_position if m.shown.has(w.train()) else 0])
			_toward(act[1] if act[0] == "walk" else (m.doorway(w.train()) if m.doorway(w.train()) != null else g.player.global_position))
		"ride":
			_through(int(act[1]))
		"use":
			if act[1] != "gauge" or await _reach(s.at):
				if await _aim(c.where()):
					g.player.use()
		"hold":
			if m.ride.is_empty() or await _reach(c.step.at):
				if await _aim(c.where()) and g.player.target.second.is_valid():
					g.player.target.second.call()
		"drive":
			await w.go_to(w.active)


## One press for each notch.
func _handle(n: int) -> void:
	Input.action_release("train_power")
	Input.action_release("train_brake")
	var tr := w.train()
	if tr == null or tr.notch == n:
		return
	Input.action_press("train_power" if n > tr.notch else "train_brake")


func _hold_door(side: String) -> void:
	var tr := w.train()
	var i := 0 if side == "left" else 1
	var was: bool = tr.open[i]
	Input.action_press("train_" + side)
	for k in 60:
		await t.frames(1)
		if tr.open[i] != was:
			break
	Input.action_release("train_" + side)
	await t.frames(2)


func _toward(to: Vector3) -> void:
	var d := to - g.player.global_position
	g.player.face(atan2(-d.x, -d.z))
	Input.action_press("forward")


## Along the inside of the train to a cab: to the middle of the aisle first, and in through the cab's doorway.
func _through(e: int) -> void:
	if m.ride.is_empty():
		return
	# At six times the pace one step is wider than the way from car to car, and they would never get through.
	Engine.time_scale = 1.0
	var c: MetroCars = m.ride.cars
	var to := 0 if e == 0 else MetroTrain.CARS - 1
	var way := -1.0 if e == 0 else 1.0
	var z: float = m.ride.z
	var x := 0.0
	if m.ride.c == to and z * way > 5.2:
		x = 0.66 * (1.0 if e == 0 else -1.0)
	var goal := Vector3(x, 0, z + way * 1.2)
	if absf(z) > 6.3 and z * way < 0.0 and (m.ride.c == 0 and z < 0.0 or m.ride.c == MetroTrain.CARS - 1 and z > 0.0):
		x = 0.66 if m.ride.c == 0 else -0.66        # out of the cab by its doorway
		goal.x = x
	if absf(m.ride.x - x) > 0.12:
		goal.z = z + way * 0.05
	var d := c.cars[m.ride.c].global_basis * (goal - Vector3(m.ride.x, 0, z))
	g.player.face(atan2(-d.x, -d.z))
	Input.action_press("forward")
	Input.action_press("run")


## Walks through the train until a thing in it is near enough to work.
func _reach(what: Variant) -> bool:
	if not is_instance_valid(what):
		return false
	var u := what as Usable
	Engine.time_scale = 1.0
	for k in 3000:
		if m.ride.is_empty() or not is_instance_valid(u):
			break
		if Vector2(g.player.global_position.x - u.global_position.x, g.player.global_position.z - u.global_position.z).length() < 1.5:
			_let_go()
			return true
		var c: MetroCars = m.ride.cars
		var car: int = c.cars.find(u.get_parent())
		var z: float = m.ride.z
		var to := u.position.z + (car - int(m.ride.c)) * MetroTrain.CAR
		var x := 0.0
		# Out of the cab by its doorway.
		if absf(z) > 6.3 and (m.ride.c == 0 and z < 0.0 or m.ride.c == MetroTrain.CARS - 1 and z > 0.0):
			x = 0.66 if m.ride.c == 0 else -0.66
		var goal := Vector3(x - m.ride.x, 0, signf(to - z) * (0.05 if absf(m.ride.x - x) > 0.12 else 1.0))
		var d := c.cars[m.ride.c].global_basis * goal
		g.player.face(atan2(-d.x, -d.z))
		Input.action_press("forward")
		await t.frames(1)
	_let_go()
	return false


## Points at something. False when it is not under the crosshair.
func _aim(at: Variant) -> bool:
	if not at is Vector3:
		return false
	for k in 3:
		var from := g.player.global_position + Vector3(0, Player.EYE, 0)
		if m.ride.is_empty() and from.distance_to(at) > 2.2:
			# The key stays down until the next look: a person is only moved 60 times a second, and one let go of after a
			# single picture would never be seen where more than that are drawn.
			_toward(at)
			return false
		var d: Vector3 = at - from
		g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.get_tree().physics_frame
		await t.frames(2)
		var u := g.player.target
		if u != null and u.global_position.distance_to(at) < 0.5:
			return true
	if GameState.args.has("steps") and same_ == 5:
		var q := PhysicsRayQueryParameters3D.create(g.player.cam.global_position, at, 11, [g.player.get_rid()])
		var hit := g.player.get_world_3d().direct_space_state.intersect_ray(q)
		print("  not under the crosshair: at %s from %s, target %s, far %s, in the way %s" % [at, g.player.cam.global_position, g.player.target, g.player.target_far, [hit.get("collider"), hit.get("position"), Usable.say(hit.collider.label) if hit.get("collider") is Usable else ""]])
	return false


# ---------------------------------------------------------------- a red signal passed

func red() -> void:
	Kit.reset()
	var j := w.make("first")
	w.take(j)
	await w.go_to(j)
	var tr := w.train()
	w.deed("sheet")
	tr.open = [false, false]
	tr.doors = [0.0, 0.0]
	var c: MetroCars = await _shown(tr)
	t.ok(c != null, "the train in the yard is there to see")
	m.get_on(c, 0, 0.6, -7.5)
	m.sit(0)
	w.cab.merge({"key": true, "lights": true, "tested": true}, true)
	for i in MetroTrain.CARS:
		j.seen[i] = true
	# A red signal right in front of the yard, and an operator who does not look.
	m.sim.book(tr, m.sim.departure("warp", -1, m.sim.time + 125.0))
	Engine.time_scale = speed
	for k in 600:
		await t.frames(1)
		if tr.room > 200.0:
			break
	for b: Dictionary in tr.path.parts:
		if b.res != "" and b.a > tr.x + 60.0:
			m.sim.stop_here[b.res] = "test"
			break
	for k in 4000:
		await t.frames(1)
		w.notch(1 if tr.v < 3.5 else 0)     # below the cab's limit, so only the signal's own stop can catch it
		if tr.tripped != "":
			break
	t.ok(tr.tripped != "", "a red signal passed trips the train")
	for k in 600:
		await t.frames(1)
		if tr.v == 0.0:
			break
	Engine.time_scale = 1.0
	t.ok(tr.v == 0.0, "and it stops")
	t.ok(j.deeds.any(func(d: Array) -> bool: return d[0] == "blame" and d[1][0] == MetroTrade.SAFE), "it costs all the marks for safety")
	await t.pic("metro_red")
	w.call_control()
	t.ok(tr.tripped == "", "control lets it go on")
	# And the worst mistake: the doors over the tracks.
	var st: Dictionary = tr.path.stops[1]
	tr.x = st.x
	tr.v = 0.0
	tr.notch = -4
	j.deeds.clear()
	w.press_doors("left" if st.side > 0 else "right")
	t.ok(j.deeds.any(func(d: Array) -> bool: return d[0] == "blame" and d[1][0] == MetroTrade.SAFE), "doors opened over the tracks cost them all too")
	w.give_up()
	t.ok(m.ride.is_empty() or m.ride.cars.train.ai, "giving up leaves nobody at a train's handle")


func _shown(tr: MetroTrain) -> MetroCars:
	for k in 200:
		if m.shown.has(tr):
			return m.shown[tr]
		await t.frames(1)
	return null


# ---------------------------------------------------------------- anybody can ride

func ride() -> void:
	var s: MetroNet.Station = m.net.stations["webster"]
	t.ok(g.crew != w, "a technician of another trade rides")
	await _down(s)
	await t.pic("metro_street")
	var here := signf(s.to_local(g.player.global_position).z)
	await m.put(s.place(10.0, 1.07, here * (3.0 if s.kind == "island" else 5.0)), 0.0)
	t.ok(absf(g.player.global_position.y - s.place(0, 1.05, 0).y) < 0.3, "there is a platform to stand on")
	t.ok(m.under, "and the city above is put away")
	await t.pic("metro_platform")
	Engine.time_scale = speed
	var c: MetroCars = null
	var began: float = m.sim.time
	while c == null and m.sim.time - began < 1000.0:
		await t.frames(1)
		for tr: MetroTrain in m.shown:
			if tr.line == "warp" and tr.state == "stop" and tr.at_stop().get("id", "") == s.id and maxf(tr.doors[0], tr.doors[1]) > 0.95 and _in(m.shown[tr], g.player.global_position).distance_to(g.player.global_position) < 6.5:
				c = m.shown[tr]
	Engine.time_scale = 1.0
	t.ok(c != null, "a train comes")
	if c == null:
		return
	await t.pic("metro_train_in")
	var door := _in(c, g.player.global_position)
	for k in 1200:
		_toward(door)
		await t.frames(1)
		if not m.ride.is_empty():
			break
	_let_go()
	t.ok(not m.ride.is_empty(), "they walk in by an open door")
	if m.ride.is_empty():
		return
	var tr := c.train
	var from := g.player.global_position
	# Another player in the same train, whose own clock has it somewhere else: they are shown in the car all the same.
	var mate := Mate.new()
	mate.game = g
	mate.name_ = "Casey"
	g.add_child(mate)
	mate.pose([from + Vector3(25, 0, 0), g.player.rotation.y, 0.0, false, false, Transform3D.IDENTITY, "", 0.0, true, [], m.seat_of()])
	var stops := 0
	var seen := ""
	Engine.time_scale = speed
	began = m.sim.time
	var pic_ := false
	while m.sim.time - began < 700.0:
		await t.frames(1)
		if tr.v > 12.0 and not pic_:
			pic_ = true
			await t.pic("metro_aboard")
			t.ok(m.squares.settled(g.player.global_position, 10.0), "the tunnel is loaded where the train is")
		var at := tr.at_stop()
		if tr.state in ["stop", "end"] and at.id != s.id and at.id != seen and maxf(tr.doors[0], tr.doors[1]) > 0.95:
			seen = at.id
			stops += 1
			if stops == 2:
				break
	Engine.time_scale = 1.0
	t.ok(stops == 2, "two stops go by")
	t.ok(mate.global_position.distance_to(g.player.global_position) < 0.3, "somebody who rides along is still beside them, %.1f m off" % mate.global_position.distance_to(g.player.global_position))
	mate.queue_free()
	t.ok(from.distance_to(g.player.global_position) > 800.0, "and they have come %.0f m" % from.distance_to(g.player.global_position))
	var side := 1.0 if tr.open[1] else -1.0
	for k in 1200:
		if m.ride.is_empty():
			break
		var car: Node3D = c.cars[m.ride.c]
		var z: float = m.ride.z
		var near: float = MetroTrain.DOORS[0]
		for d: float in MetroTrain.DOORS:
			if absf(d - z) < absf(near - z):
				near = d
		_toward(car.global_transform * (Vector3(side * 3.0, 0, near) if absf(z - near) < 0.3 else Vector3(0.0, 0, near)))
		await t.frames(1)
	_let_go()
	t.ok(m.ride.is_empty(), "they walk out again")
	await t.get_tree().create_timer(1.0).timeout
	var there: MetroNet.Station = m.net.stations[seen]
	t.ok(absf(there.to_local(g.player.global_position).y - 1.05) < 0.3, "onto the platform at %s" % there.name)
	await _out(there)


func _in(c: MetroCars, p: Vector3) -> Vector3:
	var side := 1.0 if c.train.open[1] else -1.0
	var best := Vector3.INF
	for n in c.cars:
		for d: float in MetroTrain.DOORS:
			var q := n.global_transform * Vector3(side * 0.5, MetroCars.FLOOR, d)
			if q.distance_to(p) < best.distance_to(p):
				best = q
	return best


## On foot from the street: down the stairs and through a gate to the platform.
func _down(s: MetroNet.Station) -> void:
	await g._travel(s.name, MetroNet.v3(s.ways[0].p), true, func() -> Array: return g.kerbside(MetroNet.v3(s.ways[0].p)))
	var street := MetroNet.v3(s.ways[0].p)
	g.player.global_position = street + Vector3(0, 0.05, 0)
	await _walk(_way_down(s, 0), "down from the street at %s" % s.name)
	t.ok(absf(s.to_local(g.player.global_position).y - 1.05) < 0.4, "they come down to the platform on foot, %s" % s.to_local(g.player.global_position))


func _out(s: MetroNet.Station) -> void:
	var l := _way_down(s, 0).slice(0, -2)
	l.reverse()
	# Along the edge of the platform to the nearest stairs on this side, and round to the foot of them.
	var at := s.to_local(g.player.global_position)
	var side := signf(at.z)
	var st := []
	for e: Array in s.steps:
		if (s.kind == "island" or signf(s.to_local(e[0]).z) == side) and (st.is_empty() or e[0].distance_to(g.player.global_position) < st[0].distance_to(g.player.global_position)):
			st = e
	var foot := s.to_local(st[0])
	var front := foot.x + signf(foot.x - s.to_local(st[1]).x) * 1.3
	var lane := side * (3.4 if s.kind == "island" else 4.9)
	await _walk([s.place(at.x, 1.05, lane), s.place(front, 1.05, lane), s.place(front, 1.05, foot.z), st[0], st[1]] + l, "up to the street at %s" % s.name)
	t.ok(not m.under, "and the city is there again")


func _way_down(s: MetroNet.Station, i: int) -> Array:
	var q: Dictionary = s.ways[i]
	var foot := MetroNet.v3(q.foot)
	var hall := MetroNet.v3(q.hall)
	var out := [MetroNet.v3(q.p), MetroNet.v3(q.stair), foot]
	if s.gates.is_empty() or s.steps.is_empty():
		return out + [hall]
	# In by a gate, straight on.
	var gate: Vector3 = s.gates[0]
	for e: Vector3 in s.gates:
		if e.distance_to(foot) + e.distance_to(hall) < gate.distance_to(foot) + gate.distance_to(hall):
			gate = e
	var on := s.r * signf((hall - foot).dot(s.r))
	out.append_array([gate - on * 1.6, gate + on * 1.4, hall])
	var st: Array = s.steps[0]
	for e: Array in s.steps:
		if e[1].distance_to(hall) < st[1].distance_to(hall):
			st = e
	out.append_array([st[1], st[0]])
	return out


## In by every way of every station.
func ways() -> void:
	for id: String in m.net.stations:
		var s: MetroNet.Station = m.net.stations[id]
		for i in s.ways.size():
			var l := _way_down(s, i)
			await m.put(l[1], 0.0)
			l = l.slice(1)
			Input.action_press("run")
			await _walk(l, "%s, way %d" % [id, i + 1])
			Input.action_release("run")
			t.ok(absf(s.to_local(g.player.global_position).y - 1.05) < 0.5 or s.gates.is_empty(), "%s, way %d: ends on the platform, %s" % [id, i + 1, s.to_local(g.player.global_position)])


func _walk(l: Array, what: String) -> void:
	var p := g.player
	for i in l.size():
		var to: Vector3 = l[i]
		var stuck := 0
		var near := INF
		while Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() > 0.35:
			_toward(to)
			await t.frames(1)
			var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length()
			if d < near - 0.05:
				near = d
				stuck = 0
			stuck += 1
			if stuck > 200:
				_let_go()
				t.ok(false, "%s: stuck %.1f m from point %d of %d, at %s" % [what, d, i + 1, l.size(), p.global_position])
				return
	_let_go()


## Every elevator there is: called by its button, ridden down from the street to the platform and up again; its doors on somebody who
## stands in them; away and back again in the middle of a ride; another player's word; and the power gone.
func lifts() -> void:
	var p := g.player
	var none := []
	for s: MetroNet.Station in m.net.stations.values():
		if s.lifts.is_empty():
			none.append(s.id)
			continue
		if not GameState.args.has("only") or s.id in str(GameState.args.only).split(","):
			await _lift_ride(s)
	t.ok(none.size() < m.net.stations.size(), "some stations have elevators; none at %s" % [none])
	if GameState.args.has("only"):
		return
	var s: MetroNet.Station = m.net.stations.values().filter(func(o: MetroNet.Station) -> bool: return not o.lifts.is_empty())[0]
	var n: int = s.lifts.size() - 1
	var out := Vector3(s.lifts[n].f[0], 0, s.lifts[n].f[1])
	var top := Vector3(s.lifts[n].p[0], s.lifts[n].high, s.lifts[n].p[2])
	await m.put(top + out * 1.4 + Vector3(0, 0.05, 0), 0.0)
	var l := m.lift("%s:%d" % [s.id, n])
	# The doors on somebody.
	l.press(1)
	await _until(func() -> bool: return l.open_ >= 1.0, 20.0)
	await _walk([l.global_transform * Vector3(0, l.rise, -0.15)], "into the door")
	for i in 240:
		await t.get_tree().physics_frame
		t.checks += 1
		if absf(l.y - l.rise) > 0.03 or l.open_ < 0.3:
			t.ok(false, "with somebody in the door it stays, open %.2f, at %.2f" % [l.open_, l.y])
			break
	var began: float = m.lift_clock
	while m.lift_clock - began < 14.0:
		await t.frames(1)
	t.ok(l.open_ > 0.3 and absf(l.y - l.rise) < 0.03, "after the time is long up as well")
	l.press(0, true)
	await _wait_for(4.0)
	t.ok(absf(l.y - l.rise) < 0.03, "and when it is sent off")
	# In, and it goes. Halfway the clock is put on by an hour, as when a day is over.
	await _walk([l.global_transform * Vector3(0, l.rise, -1.2)], "into the car")
	l.press(0, true)
	await _until(func() -> bool: return l.y < l.rise - 1.0, 30.0)
	t.ok(l.aboard(p.global_position), "they go down with it, %s" % l.local(p.global_position))
	var told := m.seat_of()
	t.ok(told.size() == 6 and m.car_of(told[0], 0) != null, "the others are told of it like of a train: %s" % [told])
	var mate := Mate.new()
	mate.game = g
	mate.name_ = "Casey"
	g.add_child(mate)
	mate.pose([p.global_position + Vector3(0, 1.4, 0), p.rotation.y, 0.0, false, false, Transform3D.IDENTITY, "", 0.0, false, [], told])
	await t.frames(3)
	t.ok(mate.global_position.distance_to(p.global_position) < 0.35, "somebody with them stands on the same floor, %.2f m off" % mate.global_position.distance_to(p.global_position))
	mate.queue_free()
	g.signals.clock = fposmod(g.signals.clock + 3600.0, 86400.0)
	await _wait_for(1.0)
	t.ok(l.aboard(p.global_position) and l.y < 0.03, "when the clock is put on they are down with it, %s" % l.local(p.global_position))
	# From the shaft without a car, as after a save: out before the nearest door.
	p.global_position = l.global_transform * Vector3(0, l.rise + 0.3, -1.2)
	await _wait_for(0.3)
	var at := l.local(p.global_position)
	t.ok(at.z > 0.4 and absf(at.y - l.rise) < 0.3, "nobody stays in the shaft: %s" % at)
	# Another player sends it; what they say is looked at first.
	var works := Ledger.new()
	for q: Array in g.crews.metro.shared():
		works.table.callv(q)
	t.ok(works._sound(["metro.lifts", l.id, [0, 1, m.lift_clock, 2.6]]), "another player's word for it is taken")
	for bad: Array in [["metro.lifts", l.id, [0, 7, 0.0, 1.0]], ["metro.lifts", "nowhere:0", [0, 1, 0.0, 1.0]], ["metro.lifts", l.id, "up"], ["metro.lifts", s.id + ":99", null], ["metro.lifts", l.id, [0, 1, INF, 1.0]]]:
		t.ok(not works._sound(bad), "and nonsense is not: %s" % [bad])
	works.changes()
	works.hear([["metro.lifts", l.id, [0, 1, m.lift_clock, 2.6], 9]])
	await _until(func() -> bool: return l.y > l.rise - 0.01 and l.open_ > 0.95, 30.0)
	t.ok(l.y > l.rise - 0.01 and l.open_ > 0.95, "it comes for them here too")
	# Away and back: made anew, it is where the fact says.
	await _until(func() -> bool: return l.open_ <= 0.0, 30.0)
	await m.put(m.net.stations.values().filter(func(o: MetroNet.Station) -> bool: return Vector2(o.c.x - s.c.x, o.c.z - s.c.z).length() > 600.0)[0].c + Vector3(0, 1.1, 0), 0.0)
	await t.frames(20)
	t.ok(m.lift(l.id if is_instance_valid(l) else "%s:%d" % [s.id, n]) == null, "far away it is freed")
	await m.put(top + out * 1.4 + Vector3(0, 0.05, 0), 0.0)
	l = m.lift("%s:%d" % [s.id, n])
	t.ok(l != null and l.y > l.rise - 0.01 and l.open_ <= 0.0, "back again it stands where it was left")
	# The power goes while they are on their way.
	l.press(1)
	await _until(func() -> bool: return l.open_ >= 1.0, 20.0)
	await _walk([l.global_transform * Vector3(0, l.rise, -1.2)], "into the car again")
	l.press(0, true)
	await _until(func() -> bool: return l.y < l.rise - 1.0, 30.0)
	var was: Array = GameState.outages
	GameState.outages = [Vector4(s.c.x, s.c.z, 300.0, 1.0)]
	await _until(func() -> bool: return l.open_ >= 1.0, 30.0)
	t.ok(l.y < 0.03 and l.open_ >= 1.0 and l.aboard(p.global_position), "without power it goes to a floor and opens")
	await _wait_for(16.0)
	t.ok(l.open_ >= 1.0, "and stays open")
	l.press(1, true)
	await _wait_for(5.0)
	t.ok(l.y < 0.03 and l.open_ >= 1.0, "and goes nowhere")
	await _walk([l.global_transform * Vector3(0, 0, 1.2)], "out of it")
	GameState.outages = was
	await _until(func() -> bool: return l.open_ <= 0.0, 30.0)
	t.ok(l.open_ <= 0.0, "with the power back the doors shut")
	l.press(1)
	await _until(func() -> bool: return l.y > l.rise - 0.01, 40.0)
	t.ok(l.y > l.rise - 0.01, "and it runs again")


func _until(done: Callable, most: float) -> void:
	var began: float = m.lift_clock
	while not done.call() and fposmod(m.lift_clock - began, 86400.0) < most:
		await t.frames(1)


func _wait_for(seconds: float) -> void:
	await _until(func() -> bool: return false, seconds)


## From the sidewalk down to each platform, and back up.
func _lift_ride(s: MetroNet.Station) -> void:
	var p := g.player
	var n: int = s.lifts.size() - 1
	for i in n:
		for way: Array in [[n, 1, 0], [i, 1, 0], [i, 0, 1], [n, 0, 1]]:
			var q: Dictionary = s.lifts[way[0]]
			var out := Vector3(q.f[0], 0, q.f[1])
			var door := func(level: int, off: float) -> Vector3: return Vector3(q.p[0], q.high if level else q.low, q.p[2]) + out * off
			var what := "%s, elevator %d, %s" % [s.id, way[0], "down" if way[1] else "up"]
			if way == [n, 1, 0]:
				await m.put(door.call(1, 1.3) + Vector3(0, 0.05, 0), 0.0)
			else:
				await m.put(door.call(way[1], 1.3) + Vector3(0, 0.05, 0), 0.0)
			var l := m.lift("%s:%d" % [s.id, way[0]])
			t.ok(l != null and absf(l.local(p.global_position).y - way[1] * l.rise) < 0.12, "%s: there is a floor before its door, %s" % [what, l.local(p.global_position) if l else null])
			if l == null:
				return
			# A shut door holds.
			if absf(l.y - way[1] * l.rise) > 0.1:
				for k in 40:
					_toward(door.call(way[1], -1.2))
					await t.frames(1)
				_let_go()
				t.ok(l.local(p.global_position).z > 0.1, "%s: nobody walks into the shaft, %s" % [what, l.local(p.global_position)])
				await _walk([door.call(way[1], 1.3)], what)
			# The button is where a hand can get at it.
			p.face(l.global_rotation.y, 0.0)
			await t.get_tree().physics_frame
			var b: Vector3 = l.to_global(Vector3(0.69, way[1] * l.rise + 1.067, 0.05))
			p.target = null
			p.aim(p.cam.global_position, (b - p.cam.global_position).normalized())
			var u: Usable = p.target if p.target != null else p.target_far
			t.ok(u != null and Usable.say(u.label) == "Elevator", "%s: its button is found, %s" % [what, u.label if u else null])
			if u:
				u.act.call()
			await _until(func() -> bool: return l.open_ >= 1.0, 40.0)
			await _lift_pic(s, l, way, "open")
			t.ok(l.open_ >= 1.0 and absf(l.y - way[1] * l.rise) < 0.01, "%s: it comes and opens" % what)
			await _walk([door.call(way[1], 0.6), door.call(way[1], -1.2)], what)
			t.ok(l.aboard(p.global_position), "%s: they are in the car, %s" % [what, l.local(p.global_position)])
			var pb: Vector3 = l.car.to_global(MetroLift._panel() * Vector3(0, MetroLift.BUTTONS[1 - way[2]][0], 0.03))
			p.target = null
			p.aim(p.cam.global_position, (pb - p.cam.global_position).normalized())
			var v: Usable = p.target
			t.ok(v != null and Usable.say(v.label) == l.names[way[2]], "%s: the panel in the car is in reach, %s" % [what, v.label if v else null])
			if v:
				v.act.call()
			var worst := 0.0
			var began: float = m.lift_clock
			while not (absf(l.y - way[2] * l.rise) < 0.01 and l.open_ >= 1.0) and fposmod(m.lift_clock - began, 86400.0) < 40.0:
				await t.frames(1)
				worst = maxf(worst, absf(l.local(p.global_position).y - l.y))
			t.ok(absf(l.y - way[2] * l.rise) < 0.01 and l.open_ >= 1.0 and l.aboard(p.global_position), "%s: it takes them there and opens, %s" % [what, l.local(p.global_position)])
			t.ok(worst < 0.15, "%s: with the floor under their feet all the way, %.2f m" % [what, worst])
			await _walk([door.call(way[2], 0.5), door.call(way[2], 1.4)], what)
			t.ok(absf(l.local(p.global_position).y - way[2] * l.rise) < 0.12, "%s: and they walk out, %s" % [what, l.local(p.global_position)])
			# Between the elevators, and from the street, it can all be walked.
			if way == [n, 1, 0]:
				await _walk(_through_gate(s, door.call(0, 1.4)), "%s: through a gate to the hall" % what)
	# The pad outside leads to the sidewalk without a step.
	var q: Dictionary = s.lifts[n]
	var out := Vector3(q.f[0], 0, q.f[1])
	var top := Vector3(q.p[0], q.high, q.p[2])
	await m.put(MetroNet.v3(q.walk) + Vector3(0, 0.05, 0), 0.0)
	await _walk([top + out * 1.0], "%s: from the sidewalk to its door" % s.id)
	t.ok(absf(p.global_position.y - top.y) < 0.1, "%s: which is level with the pad, %.2f m off" % [s.id, p.global_position.y - top.y])


## From the passage by the street's elevator through a fare gate.
func _through_gate(s: MetroNet.Station, from: Vector3) -> Array:
	var gate: Vector3 = s.gates[0]
	for e: Vector3 in s.gates:
		if e.distance_to(from) < gate.distance_to(from):
			gate = e
	var on := s.r * -signf(s.to_local(from).z)
	return [gate - on * 1.6, gate + on * 1.4]


## With a window: the elevator on the street, from the sidewalk and from its door.
func _lift_pic(s: MetroNet.Station, l: MetroLift, way: Array, what: String) -> void:
	if DisplayServer.get_name() == "headless" or not l.street or way[1] != 1:
		return
	var p := g.player
	var was := p.global_position
	var walk := MetroNet.v3(s.lifts[-1].walk)
	for q: Array in [["walk", walk + (walk - l.to_global(Vector3(0, l.rise, 0))).normalized() * 3.0], ["along", walk + l.global_basis.z * 7.0], ["door", was]]:
		p.global_position = q[1]
		p.frozen = true
		var to: Vector3 = l.to_global(Vector3(0, l.rise + 1.4, 0)) - p.cam.global_position
		p.face(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
		l.hold()
		await t.get_tree().create_timer(1.2).timeout
		await t.pic("lift_%s_%s_%s" % [s.id, q[0], what])
	p.frozen = false
	p.global_position = was
