extends Node
## Water, power, the phone network and the radio system in the real city, with no screen: that a job which is
## given up leaves nothing behind, that a check cannot be met by what was done too early, and that finding a
## job is quick. The walk-throughs of these trades play whole calls; this asks what they do not.
##   godot --headless --path game res://scenes/utility_test.tscn -- --test

var bad := 0
var n := 0
var game: Game


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	GameState.trade = "water"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game and game.ready_ and GameState.args.has("places"):
		await _places()
	elif game and game.ready_:
		await _water()
		await _power()
		await _cell()
		await _radio()
		for c: Crew in [game.water, game.power, game.cell, game.radio]:
			_career(c)
		_guides()
	print("utilities: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _begin(c: Crew) -> void:
	await game._begin_crew(c, "practice")
	c.set_process(false)
	c.open.clear()


## The guide of every trade, with the pages they share: each key in it has a name, and no page comes twice.
func _guides() -> void:
	var was := game.trade
	for c: Crew in game.crews.values():
		game.trade = c.id
		var pages: Array = c.guide + Guide.shared(game)
		var titles := pages.map(func(p: Array) -> String: return p[0])
		ok(Guide.TOGETHER[0] in titles and (Guide.BICYCLE[0] in titles) == (c.id != "dispatch"), "%s: the guide has the shared pages" % c.id)
		ok(titles.all(func(t: String) -> bool: return titles.count(t) == 1), "%s: no page comes twice" % c.id)
		for p: Array in pages + [Guide.FUEL, Guide.FOOD]:
			ok("{" not in Keys.fill(p[1]), "%s, %s: every key has a name" % [c.id, p[0]])
	game.trade = was


## A career is kept and comes back as it was. In memory: nothing is written where a player's careers are.
func _career(c: Crew) -> void:
	Saves.away = {}
	GameState.args.saves = "1"
	c.begin("new")
	ok(not c.open.is_empty(), "%s: a new career has calls" % c.id)
	c.money = 1234.0
	c.done_count = 7
	c.stars_sum = 30
	c.save()
	ok(Saves.away.keys() == [c.file().get_file()], "%s: kept in memory only: %s" % [c.id, Saves.away.keys()])
	c.money = 1.0
	c.done_count = 0
	c.stars_sum = 0
	ok(c.restore() and is_equal_approx(c.money, 1234.0) and c.done_count == 7 and c.stars_sum == 30, "%s: a career comes back" % c.id)
	GameState.args.erase("saves")
	Saves.away = null
	c.practice = true


## How long something takes, in milliseconds: the middle one of some tries, so that a busy computer does not count.
func _cost(times: int, what: Callable) -> float:
	var all := []
	for i in times:
		var t := Time.get_ticks_usec()
		what.call()
		all.append(Time.get_ticks_usec() - t)
	all.sort()
	return all[times / 2] / 1000.0


# ---------------------------------------------------------------- water

func _water() -> void:
	var w := game.water
	var net := w.net
	await _begin(w)
	for q: Array in [["clamp_6", "a 6-inch repair clamp"], ["clamp_8", "an 8-inch repair clamp"], ["chlorine", "a jug of chlorine and swabs"], ["patch", "a bag of cold patch"]]:
		ok(Kit.a(q[0]) == q[1], "%s, not %s" % [q[1], Kit.a(q[0])])
	# Against going once through every hydrant on this computer, however busy it is.
	var scan := _cost(9, func() -> void:
		for h in net.hydrants.size():
			net.hydrant_at(h).distance_to(Vector3.ZERO))
	for k: String in w.kinds():
		var j := {}
		var ms := _cost(9, func() -> void: j.merge(w.make(k), true))
		ok(j.has("spot"), "%s has a place" % k)
		ok(k == "sewer" or range(20).all(func(_n: int) -> bool:
			var o := w.make(k)
			return net.static_psi(o.info.pipe, o.at.y) >= WaterNet.MIN_PSI and net.serves(o.info.pipe, o.at.y)), "%s comes where there is water enough" % k)
		print("  water %-12s %.1f ms to find" % [k, ms])
		ok(ms < scan * 12.0, "%s is found without going through every hydrant over and over: %.1f ms" % [k, ms])
	var weak := range(net.pipes.size()).filter(func(p: int) -> bool: return not net.serves(p, w._on(p, 0.5 * (float(net.pipes[p].lo) + float(net.pipes[p].hi))).y)).size()
	print("  water: %d of %d mains are too weak for a job" % [weak, net.pipes.size()])
	ok(weak < net.pipes.size() * 0.5, "most mains have pressure and flow enough for a job: %d do not" % weak)
	print("  water: every hydrant once %.2f ms" % scan)
	print("  water: handles %.2f ms, marks %.2f ms" % [_cost(9, w._hold_handles), _cost(9, w.marks)])
	# What is sorted by place and by main finds the same as looking at everything.
	for i in 40:
		var p := i * 71 % net.pipes.size()
		var all := range(net.hydrants.size()).filter(func(h: int) -> bool: return int(net.hydrants[h][5]) == p)
		var some := net.nearest_hydrants(p, Vector3.ZERO, maxi(all.size(), 1))
		ok(all.is_empty() or some.size() == all.size() and all.all(func(h: int) -> bool: return h in some), "the hydrants of main %d" % p)
		var at := net.valve_at(i * 137 % net.valves.size())
		var near := net.valves_near(at, 34.0)
		ok(range(net.valves.size()).all(func(v: int) -> bool: return net.valve_at(v).distance_to(at) > 34.0 or v in near), "the valves around %s" % at)
	# A hydrant's own valve left half way, and the job given up.
	w.take(w.make("hydrant_hit"))
	w._part[w.active.info.hyd[0]] = 0.5
	w.give_up()
	w.take(w.make("valve_shut"))
	for v: int in w.active.info.shut:
		net.turn(v, 1.0)
	ok(w._all_open(), "what was left half way in one job does not spoil the next")
	w.give_up()
	# A hydrant with hardly any pressure gets a class like any other.
	w.take(w.make("flow_test"))
	for q: Array in [[80.0, 60.0, 900.0, 0], [35.0, 20.0, 700.0, 2], [20.0, 12.0, 400.0, 3], [12.0, 5.0, 350.0, 3], [60.0, 60.0, 900.0, 0]]:
		w.active.deeds.clear()
		ok(w.actions(w.active).is_empty(), "no color before it is tested")
		w.deed("gauge", [w.active.info.hyd[0], q[0], 0.0, false])
		w.deed("gauge", [w.active.info.hyd[0], q[1], 0.0, true])
		w.deed("gauge", [w.active.info.hyd[1], q[1], q[2], false])
		ok(is_finite(w.rated()) and w.right_class() == q[3] and w.actions(w.active).size() == 4, "%d and %d psi: %.0f gallons a minute, class %d" % [q[0], q[1], w.rated(), w.right_class()])
	w.give_up()
	# 811 marks where the digging will be, and does not know where the leak is.
	w.take(w.make("leak"))
	var paint := func() -> Array: return w.things.keys().filter(func(k: String) -> bool: return k.begins_with("paint"))
	w.at_job = true
	w.active.info.at = w._on(w._pipe(), w.active.info.s)
	w._call_811()
	ok(w.did("marked") == 0 and paint.call().is_empty() and w.actions(w.active).is_empty(), "811 has nothing to mark before the leak is found")
	w.active.info.mark = w.active.info.at + Vector3(12, 0, 0)
	w._call_811()
	ok(w.did("marked") == 1 and paint.call().size() == 10, "with a mark on the pavement they come")
	ok(paint.call().all(func(k: String) -> bool: return (w.things[k] as Node3D).position.distance_to(w.active.info.mark) < 6.0), "and paint where the mark is, right or wrong")
	w.give_up()
	# A hydrant that is knocked over takes water from its main until its own valve is shut.
	w.take(w.make("hydrant_hit"))
	var hit: int = w.active.info.hyd[0]
	var main: int = w._pipe()
	var still := net.static_psi(main, net.hydrants[hit][1])
	ok(net.drawn(main) > 1000.0 and net.psi(main, net.hydrants[hit][1]) < still, "a hydrant knocked over drains its main")
	net.hyd_shut[hit] = true
	ok(net.drawn(main) == 0.0 and is_equal_approx(net.psi(main, net.hydrants[hit][1]), still), "and no longer once its own valve is shut")
	w.give_up()
	ok(net.broken.is_empty(), "nor when the job is over")
	# A hydrant that is knocked over stays out of sight when its square is built again.
	var h: int = net.hydrants_near(game.player.global_position, 130.0)[0]
	var at := net.hydrant_at(h)
	await game.settle(at)
	var world: World = game.main.world
	var props: Node = world._near[world.key_at(at)].get_node_or_null("hydrant")
	ok(props != null, "the world can find its hydrants again")
	var there := func(what: String, p: Vector3) -> bool:
		var root: Variant = world._near.get(world.key_at(p))
		if not root is Node3D or not root.has_node(what):
			return false
		var data: PackedFloat32Array = root.get_node(what).get_meta("data")
		return range(data.size() / 16).any(func(k: int) -> bool: return absf(data[k * 16 + 3] - p.x) < 0.3 and absf(data[k * 16 + 11] - p.z) < 0.3)
	ok(net.hydrants_near(at, 60.0).all(func(q: int) -> bool: return there.call("hydrant", net.hydrant_at(q))), "each hydrant is where the water works say")
	var lids := net.covers.filter(func(c: Array) -> bool: return Vector2(c[0] - at.x, c[2] - at.z).length() < 120.0)
	ok(lids.size() > 0 and lids.all(func(c: Array) -> bool: return there.call("manhole", Vector3(c[0], c[1], c[2]))), "and each manhole: %d" % lids.size())
	print("  taking a hydrant away: %.2f ms" % _cost(1, w._hide.bind("hydrant", at)))
	# With no screen nothing can be asked of what is drawn: the list is what a square is built from.
	ok(world.grid.hidden.values().any(func(q: Array) -> bool: return q[0] == "hydrant" and q[1] == at), "a hydrant that is knocked over is on the list of what is hidden")
	w._unhide()
	ok(world.grid.hidden.values().all(func(q: Array) -> bool: return q[0] != "hydrant"), "until the job is over")
	# A reading from before the valves were open says nothing about after.
	w.take(w.make("valve_part"))
	var i: Dictionary = w.active.info
	i.step = {}
	w.at_job = true
	Kit.tool = "meter"
	w._hyd_use(i.hyd[0])
	ok(w.active.deeds[-1][1][1] > 20.0, "nearly shut, the main still reads well with nothing running: %s" % [w.active.deeds[-1]])
	_turn(w, i.shut)
	ok(not w.ready_to_close(), "low pressure: the first reading does not count for the one after")
	w.helper.on = true
	w.helper._job = w.active
	w.helper.refresh()
	ok(w.helper.step.get("id", "") == "after", "and the walk-through asks for another: %s" % w.helper.step.get("id", ""))
	w._hyd_use(i.hyd[0])
	ok(w.ready_to_close(), "with one more it is done: %s" % [w.checks()])
	w.give_up()


## Every valve wide open, by the key.
func _turn(w: WaterTrade, valves: Array) -> void:
	Kit.tool = "keys"
	for v: int in valves:
		var u := Usable.make(w._ground, w.net.valve_at(v), Vector3.ONE * 0.3, "valve")
		u.info.turn = "v%d" % v
		game.player.target = u
		w.dir["v%d" % v] = 1.0
		w._held_at_end = false
		Input.action_press("work")
		for k in 400:
			if w._held_at_end:
				break
			w._work(0.1)
			game.player.target = u
		Input.action_release("work")
		w._held_at_end = false
		game.player.target = null
		u.queue_free()
	Kit.tool = "meter"


# ---------------------------------------------------------------- where a bucket truck stands

## Everything a job of the power company can send a bucket up to: [what, where].
func _high_places(w: PowerTrade) -> Array:
	var g := w.grid()
	var out := []
	for i in g.n_lights:
		if g.head(i) != 6 and w.jobs.can_light(i):
			out.append(["light %d" % i, g.light_foot(i), g.light_at(i)])
	for i in g.n_poles:
		if w.jobs._calm(int(g.poles[i * PowerGrid.POLE + 5])) and w.jobs._pole_curb(i):
			out.append(["pole %d" % i, g.pole_at(i), g.pole_at(i)])
	for s: Dictionary in g.secs:
		if s.kind == "recloser" and int(s.pole) >= 0 and w.jobs._pole_curb(int(s.pole)):
			out.append(["recloser %d" % int(s.pole), g.pole_at(int(s.pole)), g.pole_at(int(s.pole))])
	return out


## Every one of them, square by square: the truck finds a place from which the bucket gets there. Too long for
## each time: `--places` does it all, `--places=2 --parts=8` one part. To be done when the map has changed.
func _places() -> void:
	var w := game.power
	await _begin(w)
	var squares := {}
	for q: Array in _high_places(w):
		squares.get_or_add(Vector2i(floori(q[1].x / 200.0), floori(q[1].z / 200.0)), []).append(q)
	var keys: Array = squares.keys()
	keys.sort()
	var parts := int(GameState.args.get("parts", "1"))
	var part := int(GameState.args.places) if parts > 1 else 0
	var seen := 0
	game._moving = true
	# `--sample=40`: one square in forty, spread over the whole city. That is what the suite does each time.
	for k in range(keys.size() * part / parts, keys.size() * (part + 1) / parts, int(GameState.args.get("sample", "1"))):
		var list: Array = squares[keys[k]]
		await game.settle(Vector3((keys[k].x + 0.5) * 200.0, list[0][1].y, (keys[k].y + 0.5) * 200.0))
		game.main.traffic.clear()
		game.main.traffic._find_near()
		for q: Array in list:
			seen += 1
			ok(_stands(q[1], q[2]), "the bucket gets to %s at %s" % [q[0], q[1]])
	game._moving = false
	ok(seen > 0, "there were places to look at")
	print("  %d places of %d squares" % [seen, keys.size()])


func _stands(to: Vector3, it: Vector3) -> bool:
	# With no place at all it answers with one beside the thing itself: that does not count.
	if game.kerbside(to, Truck.REACH - 0.5).is_empty():
		return false
	var at: Vector3 = game.kerbside(to)[0]
	return Vector2(at.x - it.x, at.z - it.z).length() < Truck.REACH


# ---------------------------------------------------------------- power

func _power() -> void:
	var w := game.power
	await _begin(w)
	for q: Array in [["LED driver", "an LED driver"], ["RF warning sign", "an RF warning sign"], ["relay", "a relay"], ["overhead camera", "an overhead camera"], ["25 kVA transformer", "a 25 kVA transformer"]]:
		ok(Kit.an(q[0]) == q[1], "%s, not %s" % [q[1], Kit.an(q[0])])
	ok(Kit.a("connector") == "a set of service connectors", "connectors come by the set: " + Kit.a("connector"))
	for type: String in w.parts:
		ok(not Kit.low(type).contains("led ") and not Kit.low(type).contains("kva"), "short names keep their capitals: " + Kit.low(type))
	for k: String in w.kinds():
		var j := {}
		var ms := _cost(5, func() -> void: j.merge(w.make(k), true))
		ok(w.spot(j).name != "", "%s has a place" % k)
		print("  power %-14s %.1f ms to find" % [k, ms])
	for i in 12:
		for k: String in ["tree", "wire_down", "pole_hit"]:
			var pole: int = w.make(k).pole
			ok(not w.jobs._span_of(w.jobs.sec_at(pole)).is_empty(), "%s: a span to break after pole %d" % [k, pole])
	# From where the truck is sent, the bucket gets to everything that is done up there.
	for k: String in w.kinds():
		w.take(w.make(k))
		var stops := {}
		for on: String in w.active.where:
			stops.get_or_add(w.active.where[on], []).append(on)
		for to: Vector3 in stops:
			await game.reach("", to, true)
			w._look()
			for on: String in stops[to]:
				if w.things.has(on) and w.things[on].info.high:
					ok(game.truck.can_reach(w.things[on].global_position), "%s at %s: the bucket reaches the %s" % [k, w.active.spot, on])
		w.give_up()


	# The truck is up the hill from the work: whoever closes the job stays where they are.
	var p := game.player
	w.take(w.make("light_led"))
	p.global_position = game.truck.global_position - Vector3(20, 5, 0)
	var was := p.global_position
	w.give_up()
	ok(p.global_position.distance_to(was) < 0.1, "nobody is moved at the end of a job on a hill")
	w.take(w.make("vault"))
	var top: Vector3 = w.active.at
	w.active.room = Transform3D(Basis.IDENTITY, top - Vector3(0, PowerJobs.DEEP, 0))
	p.global_position = w.active.room * Vector3(-1.7, 0.1, -0.6)
	w.give_up()
	ok(p.global_position.y > top.y - 1.0, "nobody is left in a vault that is gone")
	# What a job changed twice goes back to what it was before either.
	var order := []
	w.take(w.make("light_led"))
	for n in 3:
		w.undo(func() -> void: order.append(n))
	w.give_up()
	ok(order == [2, 1, 0], "the newest change is put back first: %s" % [order])
	for k: String in w.kinds():
		await _in_order(w, k)
	_gloves(w)
	# By day a ballast has nothing to give until its photocell is covered; after dark it has.
	var night := GameState.night
	for dark: bool in [false, true]:
		GameState.night = 1.0 if dark else 0.0
		w.take(w.make("light_ballast"))
		for a: String in ["ppe", "open", "supply", "pulses"]:
			w.do(w.act_of(a))
		ok(w.did_act("pulses") == dark, "the ballast sends pulses %s" % ("at night" if dark else "by day with the photocell in the light"))
		if not dark:
			w.do(w.act_of("cover"))
			w.do(w.act_of("pulses"))
			ok(w.did_act("pulses"), "and under a glove")
		w.give_up()
	GameState.night = night
	await _while_loading(w.grid())


## The acts of a job in the order the walk-through gives them: nothing is refused, nothing hurts, a hundred marks.
func _in_order(w: PowerTrade, k: String) -> void:
	Kit.reset()
	w.take(w.make(k))
	game.player.global_position = w.active.at + Vector3(2.0, 0.3, 0)
	await game.settle(w.active.at)
	w._look()
	ok(not w.things.is_empty(), "%s: the scene is there" % k)
	for a: Dictionary in w.acts().duplicate():
		if a.get("part", "") != "":
			Kit.reset()
			Kit.load_up(a.part)
		w.do(a)
		ok(w.did_act(a.id), "%s: %s can be done in its turn" % [k, a.id])
	ok(not w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "%s: nothing in the right order hurts: %s" % [k, w.active.deeds])
	ok(w.ready_to_close(), "%s: then it is done: %s" % [k, w.checks()])
	var ids := w.acts().map(func(a: Dictionary) -> String: return a.id)
	if k in ["squirrel", "tx_dead", "tx_over"]:
		var want := ["take", "tester", "test", "ground"]
		ok(want.all(func(q: String) -> bool: return q in ids) and range(3).all(func(n: int) -> bool: return ids.find(want[n]) < ids.find(want[n + 1])), "%s: open and tagged, a tried tester, dead, grounded: %s" % [k, ids])
	w.give_up()


## What is measured or touched up high before its turn, and with bare hands.
func _gloves(w: PowerTrade) -> void:
	w.take(w.make("tx_dead"))
	w.do(w.act_of("see"))
	w.do(w.act_of("ohms"))
	ok(not w.did_act("ohms"), "nobody measures a winding with the fuse in")
	w.do(w.act_of("take"))
	w.do(w.act_of("test"))
	ok(not w.did_act("test"), "nor trusts a tester that was not tried")
	var before: int = w.active.deeds.size()
	w.do(w.act_of("tester"))
	ok(w.active.deeds.size() > before, "bare hands on the high side count")
	w.give_up()
	w.take(w.make("squirrel"))
	for a: String in ["ppe", "see", "take", "guard"]:
		w.do(w.act_of(a))
	ok(not w.did_act("guard"), "no guard goes on a can that is not tested and grounded")
	game.player._stun = 0.0
	w.give_up()


## Squares are made on other threads while the main one changes lights, arms and wires.
func _while_loading(g: PowerGrid) -> void:
	var world: World = game.main.world
	var i := range(g.n_lights).filter(func(q: int) -> bool: return g.fault[q] == PowerGrid.OK)[0] as int
	game.player.global_position = g.light_foot(i) + Vector3(1.5, 0.3, 0)
	await game.settle(g.light_foot(i))
	var k := g.key(g.light_at(i))
	var stop := [false]
	var made := [0, 0]
	# Threads of their own: on a small computer the pool may have no two to spare, and the second would never begin.
	var tasks: Array[Thread] = []
	for n in 2:
		tasks.append(Thread.new())
		tasks[n].start(func() -> void:
			while not stop[0]:
				g.heads(k, world._prefabs).free()
				g.wires(k)
				g.hidden_things()
				made[n] += 1)
	# Until each has made enough squares amid enough changes, however long that takes here.
	var end := Time.get_ticks_msec() + 60000
	var turns := 0
	while Time.get_ticks_msec() < end and (turns < 2000 or mini(made[0], made[1]) < 100):
		turns += 1
		g._lock.lock()
		g.fault[i] = turns % 6
		g._lock.unlock()
		g.put_up("line_arm", Transform3D(Basis.IDENTITY, g.light_at(i)))
		g.set_cut("test%d" % (turns % 50), "0" if turns % 2 else "")
		g.set_hidden("test%d" % (turns % 50), ["nothing", Vector3.ZERO] if turns % 2 else [])
		if turns % 20 == 0:
			g.extra.erase(k)
			await get_tree().process_frame
	stop[0] = true
	for one in tasks:
		one.wait_to_finish()
	g.extra.erase(k)
	for n in 50:
		g.set_cut("test%d" % n, "")
		g.set_hidden("test%d" % n, [])
	g.fault[i] = PowerGrid.OK
	ok(mini(made[0], made[1]) >= 100 and turns >= 2000, "squares are made while the lights change: %s, %d changes" % [made, turns])
	# A light that changes while its square is on the way in is right when the square is there.
	var root: Node3D = world._near[k]
	world.relight(k)
	world._near[k] = true
	g.set_fault(i, PowerGrid.GONE)
	world._near[k] = root
	ok(g.head_node(i) != null, "a square that was read too early still has the light")
	world._catch_up(k)
	ok(g.head_node(i) == null and world._late.is_empty(), "and is made again once it is here")
	g.set_fault(i, PowerGrid.OK)


func _cell() -> void:
	var w := game.cell
	await _begin(w)
	_hour(w, w.world)
	# The generator's test counts once it has been seen to work, whatever the meter says after it is stopped.
	w.take(w.make("audit"))
	w._saw("generator", "240 V")
	w._saw("generator", "0 V")
	ok(w.checks().any(func(c: Array) -> bool: return "240 V" in c[0] and c[1]), "a yearly visit: a stopped generator does not undo its test")
	w._saw("dc", "54.0 V")
	w._saw("dc", "53.8 V")
	ok(w.seen.dc == "53.8 V", "any other reading is the newest one")
	w.active.info.monitor = true
	var site: CellArt = w.art()
	for k: String in CellSite.SECTORS:
		site.cell.rec.sectors[k].locked = true
	await _up_and_down(w, site, "sector_a")
	var p := game.player.global_position
	print("  phone bars: %.2f ms" % _cost(10, func() -> void: (game.cell.world.net as CellNet).phone(p)))


func _radio() -> void:
	await _begin(game.radio)
	_hour(game.radio, game.radio.world)
	var w := game.radio
	w.take(w.make("dish"))
	await _up_and_down(w, w.world.sites[w.active.where], "dish")


## The mast asks how far up, the ladder brings the player there, and back down to the ground.
func _up_and_down(w: SiteTrade, a: SiteArt, stop: String) -> void:
	await w.go_to(w.active)
	w._ladder(a)
	ok(game.windows.open_ == "ladder", "%s: the ladder asks how far up" % w.id)
	game.windows.close()
	w.climb_to(a, stop)
	var p := game.player
	ok(p.perch.get("stop", "") == stop and w.did("climbed") == 1, "%s: up at the %s" % [w.id, stop])
	if p.perch.has("lower"):
		p.perch.lower.call()
	ok(p.perch.is_empty() and p.global_position.distance_to(a.global_position) < 40.0, "%s: down again beside the mast" % w.id)
	w.give_up()


## An hour that is waited out is an hour for the sites as well, and a minute is a minute.
func _hour(w: Crew, world: RadioWorld) -> void:
	var s := world.net.sites[0]
	var was := float(s.rec.clock.hours)
	var sats: Variant = s.rec.clock.sats
	s.rec.clock.sats = 0
	w.pass_(60.0)
	ok(absf(float(s.rec.clock.hours) - was - 1.0) < 0.01, "%s: an hour goes by at a site: %.2f" % [w.id, float(s.rec.clock.hours) - was])
	was = float(s.rec.clock.hours)
	w.pass_(0.1)
	ok(absf((float(s.rec.clock.hours) - was) * 60.0 - 0.1) < 0.01, "%s: and six seconds are six seconds" % w.id)
	s.rec.clock.sats = sats
	s.tick(0.1)
