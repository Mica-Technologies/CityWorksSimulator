extends Node
## The street trades in the real city, with no screen: the things that go wrong between the parts, and what a job
## leaves behind. One trade at a time:
##   godot --headless --path game res://scenes/street_test.tscn -- --test --trade=paving   (or road, sanitation, zone)

var bad := 0
var n := 0
var game: Game
var watch: LaneWatch


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var trade: String = GameState.args.get("trade", "paving")
	GameState.trade = trade
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Dice.msec() + 80000
	while Dice.msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game and game.ready_:
		await game.begin("practice")
		game.player.frozen = false
		var seed_ := int(GameState.args.get("seed", 1))
		Dice.again(seed_)
		game.main.traffic._rng.seed = seed_
		FlagZone.dice = seed_
		if game.crews.has(trade):
			game.crews[trade]._rng.seed = seed_
		watch = LaneWatch.on(game.main.traffic)
		await call("_" + trade)
		await _skip()
		ok(watch.bad.is_empty(), "nobody meets anybody in a shared lane: %d times %s" % [watch.bad.size(), watch.bad.slice(0, 6)])
	print("street %s: %d checks, %d bad" % [trade, n, bad])
	get_tree().quit(1 if bad else 0)


func wait(secs: float) -> void:
	# What is to be freed goes at the end of a frame, and a long one can use up the whole wait.
	for i in 3:
		await get_tree().process_frame
	await get_tree().create_timer(secs).timeout


## Skipping the drive while the truck is still rolling leaves nobody at the wheel.
func _skip() -> void:
	var t := game.truck
	t.get_in(game.player)
	ok(game.player.truck == t, "at the wheel")
	t.speed = 9.0
	await game.reach("Somewhere", t.global_position + Vector3(150, 0, 0), true)
	ok(game.player.truck == null and t.driver == null and t.speed == 0.0, "out of the truck, and the truck stands")
	ok(game.player.global_position.distance_to(t.global_position) < 8.0, "beside it: %.0f m" % game.player.global_position.distance_to(t.global_position))


## Signs before cones before the hole, and as far apart as the manual has them.
func _paving_zones() -> void:
	var c := game.paving
	var t: Traffic = game.main.traffic
	for k: String in ["pothole", "pothole", "trench", "crack", "crack", "manhole", "manhole", "overlay", "mill_fill"]:
		var j := c.make(k)
		ok(j.has("spot"), "%s has a place" % k)
		if not j.has("spot"):
			continue
		c.take(j)
		await c.go_to(j)
		await wait(0.5)
		game.truck.set_cones(true)
		await wait(0.2)
		var name_ := "%s on %s" % [k, j.spot]
		var z := game.truck._cones as ZoneSite
		ok(z != null and z.complete(), "%s: a whole work zone" % name_)
		if z == null:
			c.give_up()
			continue
		ok(z.judged().ok, "%s: as the manual has it %s" % [name_, z.judged().notes])
		var q := z.measure(game.truck.global_position)
		ok(q[0] > 0.0 and q[0] < float(z.g.long) and q[1] > 0.0, "%s: the truck stands behind the cones, at %.0f of %.0f" % [name_, q[0], z.g.long])
		if z.g.app == "flag":
			var large := k in ["overlay", "mill_fill"]
			ok(z.flags != null and z.flags.rules[0].flagged and (not large or z.g.buffer > 14.0), "%s: flaggers at both ends, a buffer of %.0f m" % [name_, z.g.buffer])
			Engine.time_scale = 3.0
			for r in z.flags.rules:
				r.rate = 6.0             # some come both ways, whatever street it is
			# Both have had their turn: the longer the work, the longer that takes. A turn is 40 s and then as long again
			# as the last car needs to get by, and nobody waits through more than one of those.
			var turn := 45.0 + (z.flags.rules[0].out - z.flags.rules[0].hold) / 5.0
			var past := 0.0
			while past < 3.0 * turn and not z.flags.rules.all(func(r: FlagZone.Rule) -> bool: return r.through > 1):
				await wait(3.0)
				past += 3.0
			Engine.time_scale = 1.0
			if past >= 3.0 * turn:
				print("  %s:%s" % [name_, watch.stuck(z.flags)])
			ok(z.flags.rules.all(func(r: FlagZone.Rule) -> bool: return r.worst < 2.0 * turn), "%s: nobody waits for more than one turn of the others: %.0f and %.0f s of %.0f" % [name_, z.flags.rules[0].worst, z.flags.rules[1].worst, 2.0 * turn])
			ok(z.flags.rules.all(func(r: FlagZone.Rule) -> bool: return r.through > 1), "%s: the paddles turn, and both ways get through: %s" % [name_, z.flags.rules.map(func(r: FlagZone.Rule) -> String: return "%d through, %d waiting, %d near, %s, hold %.0f" % [r.through, r.queue, r.near, "STOP" if r.stop else "SLOW", r.hold])])
		else:
			ok(int(z.edge.mph) <= 25 and int(z.edge.vol) <= ZonePlan.QUIET, "%s: taking turns, on a quiet street" % name_)
		game.truck.set_cones(false)
		ok(t.flags.is_empty() and t.rules.is_empty(), "%s: picked up again" % name_)
		c.give_up()
		await wait(0.1)


func _paving() -> void:
	var c := game.paving
	for q: Array in [["hot_mix", "a load of hot mix"], ["tack_can", "a can of tack coat"], ["crack_seal", "a block of crack sealer"], ["riser_20", "a 2-inch manhole riser"], ["riser_15", "a 1 1/2-inch manhole riser"], ["screed_fuse", "a 30-amp fuse"], ["igniter", "a screed burner igniter"]]:
		ok(Kit.a(q[0]) == q[1], "%s, not %s" % [q[1], Kit.a(q[0])])
	await _paving_zones()
	# One block of sealer, melted in the kettle, fills every crack.
	c.take(Forms.plain(c, "crack"))
	await c.go_to(c.active)
	await wait(0.5)
	game.truck.set_cones(true)
	var i: Dictionary = c.active.info
	Kit.reset()
	c.things.kettle_use.act.call()
	ok(not i.lit, "the burner stays off under an empty kettle")
	Kit.load_up("crack_seal")
	c.things.kettle_use.second.call()
	ok(i.get("melted", false) and not Kit.has("crack_seal"), "the block goes in the kettle")
	c.things.kettle_use.act.call()
	ok(i.lit, "and the burner lights")
	i.kettle = 380.0
	for turn in 2:
		for k in 5:
			c.things["crack%d" % k].second.call()
	ok(i.cracks.all(func(q: Dictionary) -> bool: return q.sealed) and int(Kit.used.get("crack_seal", 0)) == 1, "five cracks are filled from one block: %s" % [Kit.used])
	c.give_up()
	await wait(0.2)
	# A load that is sent back is not waited for.
	c.take(c.make("overlay"))
	await c.go_to(c.active)
	await wait(0.5)
	c.lay.fill(c.lay.dust, 0.0)
	c.lay.fill(c.lay.tack, 1.0)
	await wait(0.3)
	game.truck.set_cones(true)
	c.helper.on = true
	if c.rigs.has("paver"):
		c.rigs.paver.burner = true
		c.call_load()
		c._send_back()
		c.helper.refresh()
		ok(c.helper.step.get("id", "") == "gone", "it is told to pull away, not waited for: %s" % c.helper.step.get("do", ""))
	else:
		ok(false, "the paver is there: %s" % [c.rigs.keys()])
	c.helper.on = false
	c.give_up()
	await wait(0.2)
	c.take(c.make("overlay"))
	await c.go_to(c.active)
	await wait(0.5)
	ok(c.lay != null and not c.rigs.is_empty(), "the machines are there")
	if c.rigs.is_empty():
		return
	game.truck.set_cones(true)
	var r: Rig = c.rigs.values()[0]
	c.get_on(r)
	await wait(0.2)
	ok(c.riding == r and not game.player.perch.is_empty(), "on the %s" % r.kind)
	game.unstick()
	await wait(0.2)
	ok(c.riding == null and game.player.perch.is_empty() and game.player.global_position.distance_to(game.truck.global_position) < 6.0, "put back by the truck, and not held on the machine")
	ok(not r.ridden and r.usable.process_mode == Node.PROCESS_MODE_INHERIT, "which can be climbed on again")
	c.get_on(r)
	await wait(0.1)
	var at := game.truck.global_position + Vector3(120, 0, 0)
	await game.reach("Somewhere", at, true)
	await wait(0.2)
	ok(game.player.perch.is_empty() and game.player.global_position.distance_to(game.truck.global_position) < 8.0, "a drive skipped from the seat of it ends by the truck")


## Signs and cones as far apart as the manual has them, wherever the work is.
func _zones(kind: String, times: int) -> void:
	var c := game.road
	var found := 0
	var streets := {}
	var apps := {}
	for i in times:
		var j := c.make(kind)
		if not j.has("edge"):
			continue
		found += 1
		streets[j.edge] = true
		c.take(j)
		var z := c._lay_out(game.main)
		z.fill()
		var name_ := "%s on %s, %d mph" % [kind, j.spot, z.g.mph]
		var q := z.judged()
		if not q.ok:
			ok(false, "%s: as the manual has it %s" % [name_, q.notes])
		var bad := z.marks.filter(func(m: Dictionary) -> bool: return m.kind != "cone" and z.street.gaps.any(func(w: Array) -> bool: return z.from + z.side * m.u > w[0] + 0.1 and z.from + z.side * m.u < w[1] - 0.1))
		if not bad.is_empty():
			ok(false, "%s: a sign in a crossing" % name_)
		for k: String in ["cone", "ahead", "right", "onelane", "flagger", "merge", "drum", "end"]:
			var n := z.marks.filter(func(m: Dictionary) -> bool: return m.kind == k).size()
			if n > int(RoadTruck.HOLDS.get(k, 0)):
				ok(false, "%s: %d of %s, more than the truck has" % [name_, n, k])
		var way: String = "lane" if int(z.edge.n) > 1 else ("flag" if int(z.edge.mph) > 25 or int(z.edge.vol) > ZonePlan.QUIET else "")
		if way != "" and z.g.app != way:
			ok(false, "%s: closed as %s" % [name_, z.g.app])
		apps[z.g.app] = apps.get(z.g.app, 0) + 1
		z.clear()
		c.give_up()
		await get_tree().process_frame
	ok(found == times and streets.size() > 3, "%s: %d of %d places found, on %d streets, as %s" % [kind, found, times, streets.size(), apps])


## Both signs of a kind set down where they don't belong. The rack is empty then, so they are picked up, not fetched.
func _astray() -> void:
	var c := game.road
	c.take(c.make("centre"))
	await get_tree().process_frame
	await c.go_to(c.active)
	await wait(0.3)
	c.helper.turn(true)
	c.truck.mode = "caution" if c.zone == null or not c.zone.many else "left"
	var kinds := c.zone.missing("sign").map(func(m: Dictionary) -> String: return m.kind)
	var k: String = kinds[0]
	for i in kinds.count(k):
		c.truck.out(k, true, 1)
		c.zone.put(k, c.zone.missing(k)[i].at + c.zone.missing(k)[i].face * 4.0, Vector3.FORWARD)
	c.helper.refresh()
	ok(c.zone.loose.size() == kinds.count(k) and c.helper.step.id == "loose" and "Move it" in c.helper.step.why, "%d of %d signs that went astray are picked up first: %s, %s" % [c.zone.loose.size(), kinds.count(k), c.helper.step.id, c.helper.step.why])
	c.give_up()
	await wait(0.1)


## The tow truck asked for before anything else is done. Nobody is asked to leave people unheard, and what cannot be done
## any more once the cars are gone costs marks, but the report can still be written.
func _early_tow(k: String) -> void:
	var c := game.police
	var j := c.make(Forms.ask(k))
	Forms.only = "*"
	ok(j.has("spot"), "%s has a place" % k)
	if not j.has("spot"):
		return
	c.take(j)
	await c.go_to(j)
	var people := ["talk"] if k == "disabled" else ["who0", "who1"]
	for i in 200:
		if people.all(func(q: String) -> bool: return c.things.has(q)):
			break
		await wait(0.1)
	ok(people.all(func(q: String) -> bool: return c.things.has(q)), "%s: the people are out of their cars" % k)
	c.request_tow(c.scene_at())
	ok(c.active.info.tow < 0.0, "%s: no tow before anybody has been asked if they are all right" % k)
	for q: String in people:
		(c.things[q] as Usable).act.call()
	c.request_tow(c.scene_at())
	ok(c.active.info.tow >= 0.0, "%s: then it comes" % k)
	c.active.info.towing = PoliceTrade.TOW_WAIT
	Engine.time_scale = 6.0
	for i in 100:
		if c.active.info.hauled:
			break
		await wait(0.5)
	Engine.time_scale = 1.0
	ok(c.active.info.hauled, "%s: towed" % k)
	if c.active.info.hurt >= 0 and k == "crash":
		c.request_ambulance(c.active.at, "neck pain after a crash")
		c.active.info.ambulance = PoliceTrade.AMBULANCE
	ok(c.can_write(), "%s: the report can still be written: %s" % [k, c.checks()])
	c.write_up()
	ok(c.ready_to_close(), "%s: and filed" % k)
	var r := c.close(j.get("truth", ""))
	ok(r.total <= 90 and r.notes.any(func(q: Array) -> bool: return int(q[0]) < 0 and "flares" in q[1]), "%s: what was left out costs marks: %d %s" % [k, r.total, r.notes])
	await wait(0.1)


## The road work detail of the police, with cars from both ends for minutes: first with nobody at the near end yet, then
## with somebody who turns the paddle, and once at the wrong moment.
func _police() -> void:
	var c := game.police
	for k: String in ["disabled", "crash"]:
		await _early_tow(k)
	for n_ in int(GameState.args.get("times", 1)):
		var j := c.make("flagger")
		ok(j.has("edge"), "there is a street for a road work detail")
		if not j.has("edge"):
			continue
		c.take(j)
		await c.go_to(j)
		await wait(0.5)
		var name_ := "road work detail on %s" % j.spot
		ok(c._zone != null and c._zone.flags != null, "%s: the lane is shared" % name_)
		if c._zone == null or c._zone.flags == null:
			c.give_up()
			continue
		var f := c._zone.flags
		ok(c._zone.judged().ok, "%s: as the manual has it %s" % [name_, c._zone.judged().notes])
		# With the streets run on another computer the cars stop at the same lines there. Farther in, they would be in the lane.
		var there := PoliceShare.hand_post(game.main.traffic, c._told_of().post)
		for i in 2:
			var here_: float = c.post.ways[i].lanes.values()[0]
			ok(absf(float(there.ways[i].lanes.values()[0]) - here_) < 1.0, "%s: they stop at the same line for the others in the company, end %d: %.1f and %.1f" % [name_, i, there.ways[i].lanes.values()[0], here_])
		for i in 2:
			ok(is_equal_approx(c.post.ways[i].lanes.values()[0], f.rules[i].hold), "%s: they stop where the paddle is, end %d" % [name_, i])
			f.rules[i].rate = 7.0
		Engine.time_scale = 3.0
		await wait(60.0)
		c.post.start()
		for turn in 4:
			c.post.tell(0, Officer.STOP)
			await wait(30.0)
			if c._zone == null:
				break
			c.post.tell(0, Officer.GO)
			await wait(20.0)
		Engine.time_scale = 1.0
		ok(f.rules.all(func(r: FlagZone.Rule) -> bool: return r.through > 2), "%s: both ways get through: %d and %d" % [name_, f.rules[0].through, f.rules[1].through])
		c.give_up()
		await wait(0.1)
		ok(game.main.traffic.flags.is_empty() and game.main.traffic.rules.is_empty(), "%s: the street is as it was" % name_)


func _road() -> void:
	await _astray()
	var c := game.road
	for k: String in ["lanes", "centre", "pothole", "potholes", "cracks", "crosswalk", "stencil", "loopcut"]:
		await _zones(k, 12)
	# Every cone on its mark shuts the lane, from where the taper starts.
	c.take(c.make("lanes"))
	await c.go_to(c.active)
	var z := c.zone
	for m in z.marks:
		z.put(m.kind, m.at, m.face)
	ok(z.complete() and z.lane >= 0, "all set out: the lane is shut")
	if z.lane >= 0:
		var l: Traffic.Lane = game.main.traffic.lane(z.lane)
		var first: Dictionary = z.marks.filter(func(m: Dictionary) -> bool: return m.kind == "cone")[0]
		var best := 1e9
		var s := 0.0
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(first.at, l.pts[i], l.pts[i + 1])
			if p.distance_to(first.at) < best:
				best = p.distance_to(first.at)
				s = l.cum[i] + l.pts[i].distance_to(p)
		var shut: float = game.main.traffic.closed[z.lane]
		ok(shut < s and shut > s - 16.0 or shut <= 4.0, "from just before the first cone: %.0f, the cone at %.0f" % [shut, s])
	c.give_up()
	await wait(0.1)
	ok(game.main.traffic.closed.is_empty(), "and open again")
	# The wrong paint in the striper is noticed before it is on the road, and what is on the road can be put right.
	c.take(c.make("centre"))
	await c.go_to(c.active)
	c.truck.mode = "caution"
	c.active.info.out = true
	c.helper.on = true
	c.hands.paint = "white"
	c.hands.take("striper")
	c.helper.refresh()
	ok(c.helper.step.get("id", "") == "put_striper", "white in the striper for a yellow line: it goes back first: %s" % c.helper.step.get("do", ""))
	c.helper.on = false
	var line := c.strips[0]
	for k in 30:
		c._worked("striper", line.at(k * 0.1)[0], line.at(k * 0.1)[1], 0.1)
	ok(line.colour == RoadCrew.PAINT.white and line.covered() > 0.05, "white paint where yellow belongs is white")
	line.thick.fill(1.0)
	ok(line.done() and not c._done_work()[0][1], "a yellow line painted white is not finished work")
	c.hands.paint = "yellow"
	c._worked("striper", line.at(0.0)[0], line.at(0.0)[1], 0.1)
	ok(line.colour == RoadCrew.PAINT.yellow and line.covered() < 0.05, "and with yellow the line starts again")
	c.hands.give()
	c.give_up()
	await wait(0.1)
	# Wire that lies in the slot has been used.
	c.take(c.make("loopcut"))
	await c.go_to(c.active)
	c.grab("wire")
	ok(c.hands.held == "wire", "the wire in hand")
	var had := int(Kit.stock.get("loop_wire", 0))
	c.grab("wire")
	ok(int(Kit.stock.get("loop_wire", 0)) == had + 1, "put back unused, it is not paid for")
	c.grab("wire")
	had = int(Kit.stock.get("loop_wire", 0))
	c.slots[0].stage[0] = 3
	c.grab("wire")
	ok(int(Kit.stock.get("loop_wire", 0)) == had, "but it is once some of it is in the road")
	c.give_up()
	await wait(0.1)


func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


## A lever held by its key: the key can come up where the truck never hears of it.
func _levers() -> void:
	var t := game.sanitation.truck
	var k := t.packer
	t.get_in(game.player)
	k.pto = true
	k.key = true
	key(KEY_PAGEUP, true)
	await wait(0.4)
	ok(k.held.has("gate") and k.gate > 0.0, "the tailgate goes up while the key is down")
	game.player.frozen = true
	await wait(0.1)
	ok(not k.held.has("gate"), "and stops when the tablet is opened")
	key(KEY_PAGEUP, false)
	game.player.frozen = false
	key(KEY_PAGEUP, true)
	await wait(0.2)
	ok(k.held.has("gate"), "again")
	t.speed = 0.0
	t.get_out()
	await wait(0.1)
	ok(not k.held.has("gate"), "and stops when the driver gets out")
	key(KEY_PAGEUP, false)
	await wait(0.1)
	t.get_in(game.player)
	key(KEY_PAGEDOWN, true)
	await wait(0.1)
	key(KEY_PAGEDOWN, false)
	await wait(0.1)
	ok(k.held.is_empty(), "or the key comes up")
	t.get_out()
	k.gate = 0.0
	k.pto = false
	# What was said about a truck once is said again in the next job.
	var said := []
	var hear := func(what: String) -> void: said.append(what)
	t.trouble.connect(hear)
	for i in 2:
		t.start_over()
		t._once("over")
		t._once("over")
	t.trouble.disconnect(hear)
	ok(said == ["over", "over"], "once in every job: %s" % [said])


## Driving off with a cart still on the truck: its stop is not taken down, or a second cart would stand there later.
func _carts() -> void:
	var c := game.sanitation
	c.take(Forms.plain(c, "trash"))
	var r := c.route
	ok(r != null and r.stops.size() > 3, "a round of stops")
	var s: Dictionary = r.stops[0]
	await game._travel(s.address, s.at, true, func() -> Array: return c.at_stop(s))
	await wait(0.3)
	ok(s.up, "the first is put up")
	var cart: TrashCart = s.elems[0].node
	cart.hang(true)
	var from := game.player.global_position
	game.player.global_position = from + Vector3(400, 0, 0)
	r._t = 0.0
	r._process(0.1)
	ok(s.up and is_instance_valid(s.elems[0].node), "it stays while its cart is on the truck")
	cart.hang(false)
	r._t = 0.0
	r._process(0.1)
	ok(not s.up, "and goes once the cart is down")
	game.player.global_position = from
	c.give_up()
	await wait(0.1)
	ok(c.route == null, "the round is over")


## What is put out stands on the ground beside the street, and somebody on foot can get at it: `--rounds=` of every kind.
func _curbs() -> void:
	var c := game.sanitation
	var p := game.player
	var hands := TrashHands.of(p)
	for go in int(GameState.args.get("rounds", 1)):
		for kind: String in ["trash", "recycling", "bulky", "dumpsters"]:
			var type: String = {"recycling": "side", "dumpsters": "front"}.get(kind, "rear")
			var r := TrashRoute.new()
			game.main.add_child(r)
			r.set_process(false)
			r.truck = c.truck
			ok(r.plan(game.main.world, c.base().at(27.0, 0.0, 60.0), kind, Sanitation.SHAPE[kind][1], 900 + go * 17 + int(GameState.args.get("seed", 1)), type), "%s: a round" % kind)
			for s in r.stops:
				p.global_position = s.at + s.r * 3.0 + Vector3(0, 60.0, 0)
				p.frozen = true
				for i in 900:
					await get_tree().process_frame
					game.main.world.focus = s.at
					if i > 4 and game.main.world.settled(1):
						break
				r._raise(s)
				await get_tree().physics_frame
				await get_tree().physics_frame
				if kind == "dumpsters" and game.main.world.grid:
					var under: float = game.main.world.grid.low_wire(s.elems[0].node.global_position - s.t * 3.0, 1.2) - s.at.y
					ok(under > 8.0, "nothing hangs over the dumpster at %s: a wire at %.1f m" % [s.address, under])
				var road: float = game.main.world.ground(s.at - s.r * 2.5, -99.0)
				for e: Dictionary in s.elems:
					var n: Node3D = e.node
					ok(absf(n.global_position.y - road) < 1.3, "%s at %s stands on the ground: %.1f m over the street" % [e.what, s.address, n.global_position.y - road])
					if e.want == "leave":
						continue
					var from: Vector3 = n.global_position + (s.r * 0.95 if e.what != "dumpster" else -s.t * 2.4)
					from.y = game.main.world.ground(from, -99.0) + 1.62
					ok(absf(from.y - 1.62 - road) < 1.5, "there is ground to stand on at %s" % s.address)
					p.global_position = from - Vector3(0, 1.62, 0)
					p.target = null
					var at: Vector3 = n.global_position + Vector3(0, 0.0 if n is TrashItem else 0.8, 0)
					p.aim(from, (at - from).normalized())
					ok(p._target() == n, "%s at %s can be pointed at" % [e.what, s.address])
				r._lower(s)
			r.queue_free()
	p.frozen = false
	if c.truck.driver:
		c.truck.get_out()
	p.global_position = c.truck.global_position + c.truck.global_basis.x * 3.0
	await wait(0.5)
	ok(hands != null and not hands.busy(), "with empty hands again")


func _sanitation() -> void:
	await _levers()
	await _carts()
	await _curbs()
	var c := game.sanitation
	var s := c.station
	ok(s != null, "the transfer station stands")
	# What is tipped is pushed back once the truck has gone: a career of loads leaves no heaps on the floor.
	var bay := s.place("bay")
	for load_ in 2:
		c.truck.put(bay.origin, -bay.basis.z)
		s.attach(c.truck)
		var k := c.truck.packer
		k.kg = 3000.0
		k.m3 = 5.0
		k.pto = true
		k.key = true
		k.gate = 1.0
		k.eject = 0.0
		k.locked = false
		ok(k.hold("eject", 1.0) == "", "the blade goes out")
		for i in 60 * 40:
			k.tick(1.0 / 60.0)
		k.hold("eject", 0.0)
		ok(k.kg == 0.0 and s.on_floor > 2900.0, "the load is on the floor: %.0f kg" % s.on_floor)
	ok(get_tree().get_nodes_in_group("trash_piles").size() == 2, "in two heaps")
	c.truck.put(s.place("leave").origin, Vector3.FORWARD)
	for i in 400:
		s._process(0.1)
	await wait(0.1)
	ok(get_tree().get_nodes_in_group("trash_piles").is_empty(), "the loader has pushed both back: %d left" % get_tree().get_nodes_in_group("trash_piles").size())
	ok(is_instance_valid(s._loader) and s._push.is_empty(), "and stands where it did")


# ---------------------------------------------------------------- the work zone crew

func _zone() -> void:
	var c := game.zone
	for k: String in ZoneCrew.KINDS:
		var streets := {}
		for i in 8:
			var j := c.make(k)
			if j.has("edge"):
				streets[j.edge] = true
		ok(streets.size() > 2, "%s: places on %d streets" % [k, streets.size()])
	for k: String in GameState.args.get("only", "walk,shoulder,shoulder,onelane,shift,lane,inspect,inspect,inspect,inspect:wind,inspect:hit,inspect:moved,takedown,mobile,flag,flag_busy,flag:ambulance,flag:uneven").split(","):
		if k == "walk":
			_walkers()
		await _zone_job(k, true)
	_corners()
	await _carried()
	await _by_hand()
	await _settles()
	# A zone for somebody else.
	var got := false
	for i in 40:
		var e: Dictionary = game.main.world.net.edges[(i * 97) % game.main.world.net.edges.size()]
		var j := c.request(Vector3(e.pts[0], 0, e.pts[1]), "The tree crew")
		got = got or not j.is_empty()
	ok(got, "another crew can ask for one")
	c.open.clear()
	var had: Array = game.crews.water.open.duplicate()
	var was := c.practice
	c.practice = false
	got = false
	for i in 60:
		var e: Dictionary = game.main.world.net.edges[(i * 97) % game.main.world.net.edges.size()]
		game.crews.water.open.assign([{"kind": "x", "spot": "Here", "at": Vector3(e.pts[0], 0, e.pts[1])}])
		c.open.clear()
		c.fill(Vector3.ZERO, 1)
		got = got or c.open.any(func(j: Dictionary) -> bool: return str(j.text).begins_with("The water crew"))
	c.practice = was
	ok(got, "and now and then one has, for a call it has open")
	game.crews.water.open.assign(had)
	c.open.clear()


## Those on foot, where a sidewalk is closed: some would have gone along it, there is another way for them, and one who is
## on it already when the barricades go up turns back before the first.
func _walkers() -> void:
	var p := game.peds
	var t: Traffic = game.main.traffic
	var s: SignalSite = null
	for q in game.main.signals.sites:
		if q.d.district == "downtown" and q.d.crosswalks.size() > 2:
			s = q
			break
	Streets.walks(game.main.world.net, s.d)
	var w := Pedestrians.Walker.new()
	w.site = s
	var way: Dictionary = s.d.crosswalks.filter(func(c: Dictionary) -> bool: return not c.on[0].is_empty() and not c.on[1].is_empty())[0]
	var line: Array = way.on[0][0]
	var a := p._v(line[-2])
	var b := p._v(line[-1])
	t.walks[-1] = [a.lerp(b, 0.4), a.lerp(b, 0.7), 1.5]
	var over := 0
	var by := 0
	for i in 80:
		if p._draw_up(w):
			if p._shut(w):
				over += 1
			else:
				by += 1
	ok(over > 0 and by > 0, "a closed sidewalk: %d would have used it, and %d ways lead round it" % [over, by])
	t.walks.clear()
	w.way = way
	w.cross = -1
	var on := (a - b).normalized()
	w.pts = [b - on * 12.0, a + on * 12.0]
	w.node = Human.make(3)
	w.node.position = w.pts[0]
	p.add_child(w.node)
	var least := 1e9
	for i in 600:
		if i == 10:
			t.walks[-1] = [a.lerp(b, 0.4), a.lerp(b, 0.7), 1.5]
		if not p._go(w, 0.1):
			break
		least = minf(least, p._over(w.node.position, w.node.position) if i > 10 else 1e9)
	ok(least > 1e6, "who comes to the barricade turns back, and does not go through")
	ok(w.k == 1 and w.pts[1].distance_to(b - on * 12.0) < 0.1 or w.node.position.distance_to(b - on * 12.0) < 13.0, "and is on the way back")
	w.node.queue_free()
	t.walks.clear()


func _node_at(c: ZoneCrew, at: Vector3) -> Node3D:
	var best: Node3D = null
	for n: Node3D in c.zone._all():
		if best == null or n.global_position.distance_to(at) < best.global_position.distance_to(at):
			best = n
	return best


func _go(at: Vector3, look: Vector3) -> void:
	at.y = game.main.world.ground(at, at.y, at.y + 2.0) + 0.05
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	game.player.face(atan2(-look.x, -look.z))


## A whole job, one step of the walk-through after another.
func _zone_job(k: String, swap := false) -> void:
	var c := game.zone
	var all := k
	var j := c.make(Forms.ask(k))
	k = Forms.ask(k)
	Forms.only = "*"
	ok(all == k or j.form == all.get_slice(":", 1) and Fit.job(j, "zone", game), "%s: it is that form, and may be sent" % all)
	c.take(j)
	await get_tree().process_frame
	c.helper.on = true
	await c.go_to(j)
	await wait(0.2)
	var name_ := "%s (%s, %s)" % [k, j.app, j.spot]
	ok(is_instance_valid(c._scene), "%s: the street is ready" % name_)
	if k == "inspect" and swap and c.zone.loose.is_empty():
		var two := c.zone.marks.filter(func(m: Dictionary) -> bool: return m.kind in ZonePlan.FACED and m.node != null and m.way == 1)
		if two.size() > 1:
			for m: Dictionary in two.slice(0, 2):
				c.zone.take_node(m.node)
			c.zone._stand(two[0].kind, two[1].at, two[1].face)
			c.zone._stand(two[1].kind, two[0].at, two[0].face)
	if k == "inspect":
		ok(not c.zone.judged().ok and c.zone.judged().notes.size() > 1, "%s: something is wrong with it: %s" % [name_, c.zone.judged().notes])
	var last := ""
	var same := 0
	var gone := 0.0                  # by the clock of the game: a slow computer takes longer, and that is all
	# Faster than the traffic can be stepped, it would fall behind the clock.
	Engine.time_scale = 3.0 if k.begins_with("flag") else 5.0
	while gone < 900.0:
		await get_tree().process_frame
		gone += get_process_delta_time()
		c.helper.refresh()
		var s: Dictionary = c.helper.step
		if s.is_empty():
			continue
		if s.id == "report":
			break
		var waits: bool = s.act[0] == "wait"
		same = same + 1 if s.id == last and not waits and not s.id.begins_with("set_") and not s.id.begins_with("in_") else 0
		last = s.id
		if same > 12:
			break
		_zone_step(c, s)
	Engine.time_scale = 1.0
	await wait(0.1)
	c.helper.refresh()
	ok(c.helper.step.get("id", "") == "report", "%s: the walk-through leads to the report, and not to %s: %s" % [name_, c.helper.step.get("id", "nothing"), c.helper.step.get("do", "")])
	var open: Array = c.checks().filter(func(x: Array) -> bool: return not x[1])
	ok(open.is_empty(), "%s: everything is done %s" % [name_, open])
	if not open.is_empty():
		c.give_up()
		return
	var r := c.close(k)
	ok(r.total >= 90, "%s: %d marks %s" % [name_, r.total, r.notes])
	await wait(0.1)
	var t: Traffic = game.main.traffic
	ok(t.flags.is_empty() and t.rules.is_empty() and t.closed.is_empty() and c.hands.held == "", "%s: the street is as it was" % name_)


func _zone_step(c: ZoneCrew, s: Dictionary) -> void:
	var id: String = s.id
	var at: Vector3 = s.at if s.at is Vector3 else Vector3.ZERO
	if id.begins_with("get_") or id.begins_with("put_"):
		c._grab(id.substr(4))
	elif id.begins_with("set_"):
		c._clicked(id.substr(4), at)
	elif id.begins_with("in_") or id in ["wrong", "loose"]:
		c._reach(_node_at(c, at))
	match id:
		"board", "off": c.truck.turn_board()
		"down", "up", "fold": c.truck.fold()
		"stand": c.zone._pointed(_node_at(c, at))
		"face":
			var n := _node_at(c, at)
			var m: Dictionary = c.zone.marks.filter(func(q: Dictionary) -> bool: return q.node == n)[0]
			_go(n.global_position + m.face * 2.0, -m.face)
			c.zone.turn(n)
		"post":
			var way := 1.0 if int(c.active.end) == 0 else -1.0
			_go(at, -c.zone.ahead_() * way)
		"palm", "wave": c.signal_()
		"slow", "stop": c.flip()
		"give", "ask": c.radio()
		"in": c.truck.put(c.at_(float(ZoneCrew.SPOTS[c.active.info.spot]) - 30.0, 7.1), c.ahead_())
		"park": c.truck.put(at, c.ahead_())
		"out", "step":
			if c.truck.driver:
				c.truck.get_out()


## The sign at every corner of every sidewalk that can be closed on this map, by all of its feet.
func _corners() -> void:
	var c := game.zone
	var world: World = game.main.world
	var rules := CurbRules.of(world.info.dir)
	var now := {}
	var before := {}
	var corners := 0
	var streets := 0
	var left_out := 0
	var most := 0.0
	for i: int in world.net.edges.size():
		if not c._fits(i, "walk"):
			continue
		streets += 1
		var e: Dictionary = world.net.edges[i]
		for side: float in [1.0, -1.0]:
			if not ZoneWalk.there(e, side):
				continue
			var s := float(e.len) / 2.0 - side * 8.0
			c.active = {"edge": i, "side": side, "s": s, "app": "walk"}
			var ends := c._corners()
			var was := Time.get_ticks_usec()
			var g := c._sidewalk(c.active)
			most = maxf(most, (Time.get_ticks_usec() - was) / 1000.0)
			for k in 2:
				corners += 1
				var way := 1 - 2 * k
				_feet(before, world, rules, i, side, s, g, ends, way, [ends[k], float(g.walk) - float(g.wide) / 2.0 - 0.15])
				if g.tight:
					left_out += 1
					continue
				_feet(now, world, rules, i, side, s, g, ends, way, ZonePlan.corner(g, ends, way))
	c.active = {}
	print("      %d corners on %d streets, %d of them on sidewalks left out for want of a place, the longest to find %.1f ms" % [corners, streets, left_out, most])
	print("      signs that stood wrong before: ", before)
	print("      now: ", now)
	ok(corners > 1000 and left_out < corners / 20 and now.get("any", 0) == 0, "every sign at a corner stands behind the curb, off the ramp and beside those who walk: %s" % now)
	ok(before.get("any", 0) > corners / 2, "which they did not before")


func _feet(n: Dictionary, world: World, rules: CurbRules, i: int, side: float, s: float, g: Dictionary, ends: Array, way: int, at: Array) -> void:
	var e: Dictionary = world.net.edges[i]
	var kerb := 0.0
	for d: float in [-0.35, 0.0, 0.35]:
		kerb = maxf(kerb, ZoneWalk.kerb(rules, i, e, side, s + side * (float(at[0]) + d)))
	var bad := []
	var x: float = at[1]
	if x - 0.54 < kerb + 0.1:
		bad.append("over the curb")
	if (float(at[0]) - float(ends[0 if way > 0 else 1])) * way - 0.38 < ZonePlan.RAMP:
		bad.append("on the ramp")
	var from := kerb + float(g.walk) - float(g.kerb) - float(g.wide) / 2.0
	if maxf(x - 0.54 - from, from + float(g.wide) - x - 0.54) < 1.219:
		bad.append("under 4 ft to walk")
	if ZoneWalk._in_the_way(e, side, s + side * float(at[0]), side * x, ZoneWalk.standing.bind(world)) > 0.0:
		bad.append("in something that stands there")
	for b: String in bad:
		n[b] = int(n.get(b, 0)) + 1
	if not bad.is_empty():
		n["any"] = int(n.get("any", 0)) + 1


## Whatever is carried leaves the middle of the view free, looking level and down at where it is going.
func _carried() -> void:
	var c := game.zone
	c.take(c.make("onelane"))
	await get_tree().process_frame
	await c.go_to(c.active)
	var h := RoadHands.of(game.player)
	var all := RoadHands.FULL.keys() + ["face", "scrap", "template"]
	for k: String in all:
		h.take(k, h.most(k))
		var worst := INF
		for pitch: float in [0.0, -0.25, -0.5, -0.75]:
			game.player.face(0.0, pitch)
			for i in 3:
				await get_tree().physics_frame
				await get_tree().process_frame
			var cam := game.player.cam
			var size := cam.get_viewport().get_visible_rect().size
			for m: MeshInstance3D in h._node.find_children("*", "MeshInstance3D", true, false):
				for f in m.mesh.get_surface_count():
					var v: PackedVector3Array = m.mesh.surface_get_arrays(f)[Mesh.ARRAY_VERTEX]
					for j in range(0, v.size(), 3):
						# Along the edges too: a long board can cross the middle with both its ends outside.
						for t: float in [0.0, 0.25, 0.5, 0.75]:
							var p: Vector3 = m.global_transform * v[j].lerp(v[mini(j + 1, v.size() - 1)], t)
							if not cam.is_position_behind(p):
								worst = minf(worst, absf(cam.unproject_position(p).x / size.x * 2.0 - 1.0))
		print("      %s: free to %.2f of the way to the side" % [k, worst])
		ok(worst > 0.2, "carrying %s, the middle of the view is free: %.2f" % [k, worst])
		h.give()
	c.give_up()
	await wait(0.1)


## With the walk-through on, what is set down near its place goes there and faces the right way; farther off it stays, and the
## words say which way to move it. The place itself shows as the thing, see-through, and green when it will settle.
func _settles() -> void:
	var c := game.zone
	c.take(c.make("walk"))
	await get_tree().process_frame
	c.helper.on = true
	await c.go_to(c.active)
	await wait(0.4)
	var z := c.zone
	z.exact = true
	z.guide = true
	z.show_marks("walk")
	var gates := z.marks.filter(func(m: Dictionary) -> bool: return m.kind == "walk")
	ok(gates.size() == 2 * ZonePlan.gates(z.g) and gates.size() <= int(c.truck.stock.walk), "the truck carries the %d barricades it takes" % gates.size())
	ok(z._ghosts.size() == gates.size() and z._ghosts.values().all(func(q: Array) -> bool: return q[0].get_meta("parts").size() > 2), "each of their places shows as a barricade")
	var m: Dictionary = gates[0]
	var i := z.marks.find(m)
	ok(z._ghosts[i][1] == 1 and z._ghosts.values().filter(func(q: Array) -> bool: return q[1] == 1).size() == 1, "the next one stands out")
	var ahead := z.ahead_(m.u)
	z.show_marks("walk", m.at + ahead * 0.5)
	ok(z._ghosts[i][1] == 2, "and it's green where a barricade would go to it")
	z.show_marks("walk", m.at - ahead * 1.5)
	ok(z._ghosts[i][1] == 1, "but not a step and a half away")
	var n := z.put("walk", m.at - ahead * 1.5, ahead)
	ok(m.node == null and n in z.loose and z.advice(n) == "Move it 5 ft toward the work", "5 ft off it stays, and it says: %s" % z.advice(n))
	z.take_node(n)
	var out := ahead.cross(Vector3.UP)
	n = z.put("walk", m.at + out * 1.5, ahead)
	ok(z.advice(n) == "Move it 5 ft toward the street", "across the walk it says: %s" % z.advice(n))
	z.take_node(n)
	n = z.put("walk", m.at + ahead * 0.5, ahead)
	ok(m.node == n and n.global_position.distance_to(m.at) < 0.05 and z.advice(n) == "" and ZoneSite.turned(n, m) < 0.01, "half a meter off it goes to its place and faces the walkers")
	for q in z.marks:
		if q.node == null:
			z.put(q.kind, q.at + ahead * 0.5, ahead)
	ok(z.complete() and z.judged().ok, "a sidewalk closed like that passes: %s" % [z.judged().notes])
	# Without the walk-through nothing moves, and only what would not pass is spoken of.
	z.exact = false
	z.take_node(m.node)
	n = z.put("walk", m.at + ahead * 0.5, m.face)
	ok(n.global_position.distance_to(m.at) > 0.4 and z.advice(n) == "" and z.judged().ok, "by hand it stays half a meter off, and passes")
	z.take_node(n)
	n = z.put("walk", m.at + out * 0.9, -m.face)
	ok("3 ft toward the street" in z.advice(n) and "people walking up to it" in z.advice(n) and not z.judged().ok, "too far over and turned away, it says: %s" % z.advice(n))
	c.give_up()
	await wait(0.1)


## With nobody to tell where things go, they stay where they are put, and are measured there.
func _by_hand() -> void:
	var c := game.zone
	c.take(c.make("onelane"))
	await get_tree().process_frame
	c.helper.on = false
	await c.go_to(c.active)
	await wait(0.4)
	ok(not c.zone.exact, "nothing snaps")
	for m in c.zone.marks:
		_go(m.at + m.face * 1.4, -m.face)
		c._clicked(m.kind, m.at + Vector3(0.3, 0, 0.2))
	ok(c.zone.complete() and c.zone.judged().ok, "set out by eye, it passes: %s" % [c.zone.judged().notes])
	var n: Node3D = c.zone.marks[0].node
	ok(n.global_position.distance_to(c.zone.marks[0].at) > 0.2, "and stands where it was put")
	c.zone.take_node(n)
	c.zone.put("ahead", c.zone.marks[1].at + c.zone.marks[1].face * 8.0, c.zone.marks[1].face)
	ok(not c.zone.judged().ok, "a sign too close is seen")
	c.give_up()
	await wait(0.1)
	c.take(c.make("onelane"))
	await c.go_to(c.active)
	c._clicked("cone", c.zone.marks[8].at)
	ok(c.did("blame") == 1, "cones before signs are blamed")
	c.give_up()
	await wait(0.1)
