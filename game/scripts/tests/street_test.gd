extends Node
## The street trades in the real city, with no screen: the things that go wrong between the parts, and what a job
## leaves behind. One trade at a time:
##   godot --headless --path game res://scenes/street_test.tscn -- --test --trade=paving   (or road, sanitation)

var bad := 0
var n := 0
var game: Game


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
	var end := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game and game.ready_:
		await game.begin("practice")
		game.player.frozen = false
		await call("_" + trade)
		await _skip()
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


func _paving() -> void:
	var c := game.paving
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
	for i in times:
		var j := c.make(kind)
		if not j.has("edge"):
			continue
		found += 1
		streets[j.edge] = true
		c.take(j)
		var z := c._lay_out(game.main)
		var far := func(q: Dictionary) -> float: return Vector2(q.at.x - j.at.x, q.at.z - j.at.z).length()
		var ahead := z.marks.filter(func(m: Dictionary) -> bool: return m.kind == "ahead")
		var cones := z.marks.filter(func(m: Dictionary) -> bool: return m.kind == "cone")
		var long: float = far.call(cones[0])
		var need := WorkZone.taper(z.edge, z.many)
		var good: bool = long > need * 0.97 and far.call(ahead[0]) > long + 29.0 * (2.0 if z.many else 1.0) and cones.size() <= RoadTruck.HOLDS.cone
		if z.many:
			var right := z.marks.filter(func(m: Dictionary) -> bool: return m.kind == "right")
			good = good and far.call(right[0]) > long + 29.0 and far.call(ahead[0]) > far.call(right[0]) + 29.0
			good = good and need >= (74.0 if int(z.edge.mph) == 35 else 97.0)
		else:
			good = good and need > 15.24 and need < 30.5 and ahead.size() == 2 and far.call(ahead[1]) > float(RoadCrew.LONG[kind]) + 13.0 + 29.0
		if not good:
			ok(false, "%s on %s: taper %.0f of %.0f m, signs %s, %d cones" % [kind, j.spot, long, need, ahead.map(far), cones.size()])
		z.clear()
		c.give_up()
		await get_tree().process_frame
	ok(found == times and streets.size() > 3, "%s: %d of %d places found, on %d streets" % [kind, found, times, streets.size()])


func _road() -> void:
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
	c.take(c.make("trash"))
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


func _sanitation() -> void:
	await _levers()
	await _carts()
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
