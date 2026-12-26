extends Node
## Power and water the way a hot, dry city lays them, with no screen: buried loops and hydrants that stand full of water,
## on the small town made for it (tools/world/maps/testdry.mjs). That every kind of such a job is found, that it can be
## done in the order the walk-through gives and costs nothing then, what the wrong order costs, that a job half done is
## taken up again, and that the city is as it was afterwards.
##   node tools/world/build.mjs testdry --out=.tmp/dry/testdry
##   godot --headless --path game res://scenes/dry_test.tscn -- --test --map=testdry --maps=<this folder>/.tmp/dry
## `--seed=5` picks other places.

var bad := 0
var n := 0
var game: Game


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	# Nothing of a test is written where a player's careers are.
	Saves.away = {}
	_halving()
	GameState.trade = "power"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_ and Maps.here().get("id", "") == "testdry", "the dry town opens")
	if game and game.ready_ and Maps.here().get("id", "") == "testdry":
		_grid()
		await _begin(game.power)
		_calls()
		for k: String in PowerLoops.KINDS:
			for i in 4:
				await _in_order(k)
			await _taken_up(k)
		await _astray()
		await _begin(game.water)
		await _hydrants()
	print("dry: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _begin(c: Crew) -> void:
	GameState.trade = c.id
	await game._begin_crew(c, "practice")
	c.set_process(false)
	c.open.clear()
	c._rng.seed = int(GameState.args.get("seed", "3"))


# ---------------------------------------------------------------- buried lines

## Halving always ends with the two cabinets on either side of the fault, and never looks into more than it must.
func _halving() -> void:
	for all in range(2, 9):
		for b in range(1, all):
			var way := PowerLoops.path(all, b)
			ok(b in way and b - 1 in way and way.size() <= ceili(log(all + 1.0) / log(2.0)), "%d cabinets, fault before %d: %s" % [all, b, way])


func _grid() -> void:
	var g := game.power.grid()
	ok(g.loops.size() >= 6, "there are loops: %d" % g.loops.size())
	for l: Dictionary in g.loops:
		ok(int(l.open) >= 3 and int(l.open) < l.tx.size() and l.gear.size() == 2, "%s: open somewhere in the middle, switchgear at both ends" % l.name)
		for k in l.tx.size():
			var i := int(l.tx[k])
			ok(g.tx_kind(i) == 1 and g.tx_kva(i) <= 100.0 and g.in_loop(i), "%s: %d is a cabinet for houses" % [l.name, i])
			ok(k == 0 or _between(g.tx_at(i).distance_to(g.tx_at(int(l.tx[k - 1]))), 40.0, 130.0), "%s: the next cabinet is not far" % l.name)
	var fed := 0
	for l: Dictionary in g.loops:
		for i: float in l.tx:
			fed += g.customers(int(i))
	ok(fed > 150, "they feed the houses there: %d" % fed)
	# The older streets kept their poles, so the work on those is still there too.
	for k: String in ["squirrel", "tx_dead", "tx_over"]:
		ok(game.power.spot(game.power.make(k)).name != "", "%s has a place on the older streets" % k)


static func _between(x: float, a: float, b: float) -> bool:
	return x >= a and x <= b


## All of it comes in as a call where the map has it, and none of it where it does not.
func _calls() -> void:
	for k: String in PowerLoops.KINDS:
		ok(Incidents.call_for("power", k) != "", "%s comes in as a call" % k)
		ok(game.power.kinds().has(k), "%s is work here" % k)
	for part: String in PowerLoops.PARTS:
		ok(game.power.parts.has(part), "the truck carries %s" % part)


func _stand(w: PowerTrade) -> void:
	game.player.global_position = w.active.at + Vector3(2.0, 0.3, 0)
	await game.settle(w.active.at)
	w._look()


## What the walk-through would do next, until there is nothing left.
func _step(w: PowerTrade) -> Dictionary:
	var a := w.next()
	if a.get("part", "") != "":
		Kit.reset()
		Kit.load_up(a.part)
	if not a.is_empty():
		w.do(a)
	return a


func _in_order(k: String) -> void:
	var w := game.power
	Kit.reset()
	var j := w.make(k)
	ok(w.spot(j).name != "", "%s has a place" % k)
	ok(Fit.unknown(j, "power", game).is_empty() and Fit._in_city(j, "power", game), "%s: another player's game takes it" % k)
	for q: Array in [["loop", w.grid().loops.size()], ["loop", -1], ["bad", 99], ["bad", 1.5]]:
		var wrong := j.duplicate()
		wrong[q[0]] = q[1]
		ok(not Fit._in_city(wrong, "power", game), "%s: but not with %s %s" % [k, q[0], q[1]])
	w.take(j)
	await _stand(w)
	ok(w.things.has("gear_door"), "%s: the scene is there" % k)
	ok(not w.ready_to_close(), "%s: not done before it is begun" % k)
	var dark := func() -> int: return range(w.grid().n_tx).filter(w.grid().is_out).size()
	var before: int = dark.call()
	ok((before > 0) == (k != "elbow"), "%s: %d cabinets are dark" % [k, before])
	for i in 60:
		var a := _step(w)
		if a.is_empty():
			break
		ok(w.did_act(a.id), "%s: %s can be done in its turn" % [k, a.id])
		ok(w.things.has(a.on) or a.on in ["locker", "phone"], "%s: there is a %s to do it to" % [k, a.on])
		if not w.did_act(a.id):
			break
	ok(not w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "%s: nothing in the right order costs: %s" % [k, w.active.deeds])
	ok(w.ready_to_close(), "%s: then it is done: %s" % [k, w.checks()])
	ok(dark.call() == 0, "%s: everybody has power" % k)
	ok(w.pieces.keys().all(func(q: String) -> bool: return not q.begins_with("pad") and not q.begins_with("ground") and q != "gear"), "%s: every cabinet is shut and no ground is left: %s" % [k, w.pieces.keys()])
	var r := w.close(k)
	ok(r.total == 100, "%s: a hundred: %s" % [k, r])


## Left at every fourth step, written down the way a save is, and taken up again.
func _taken_up(k: String) -> void:
	var w := game.power
	var j := w.make(k)
	w.take(j)
	await _stand(w)
	for i in 60:
		if _step(w).is_empty():
			break
		if i % 4 != 3:
			continue
		var did: Array = w.active.info.did.keys()
		var out: Array = range(w.grid().n_tx).filter(w.grid().is_out)
		var there: Array = w.pieces.keys()
		there.sort()
		var held: Dictionary = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(w.pack_job()))))
		var call_ := w.as_taken
		w.give_up()
		ok(range(w.grid().n_tx).filter(w.grid().is_out).is_empty(), "%s: put away, nobody is dark" % k)
		w.take(game.keeper.unpack_job(w, call_))
		await _stand(w)
		ok(w.unpack_job(held), "%s: it is taken up after %s" % [k, did[-1]])
		var now: Array = w.pieces.keys()
		now.sort()
		ok(w.active.info.did.keys() == did and now == there, "%s: with all that was done: %s, %s" % [k, there, now])
		ok(range(w.grid().n_tx).filter(w.grid().is_out) == out, "%s: and the same cabinets dark" % k)
	ok(w.ready_to_close(), "%s: and finished: %s" % [k, w.checks()])
	w.give_up()


## Looking where nobody asked for it costs nothing. The wrong order does.
func _astray() -> void:
	var w := game.power
	var j := w.make("loop")
	w.take(j)
	await _stand(w)
	for a: String in ["ppe", "gear_open", "fuse_look"]:
		w.do(w.act_of(a))
	var far: int = j.ring.size() - 1
	for i in far:
		w.do(w.act_of("open%d" % i))
		w.do(w.act_of("flag%d" % i))
	ok(range(far).all(func(i: int) -> bool: return w.did_act("flag%d" % i)), "every cabinet may be looked into")
	ok(w.next().id == "fuse_out", "and then it goes on: %s" % w.next().get("id"))
	ok(range(far).all(func(i: int) -> bool: return w.checks().any(func(c: Array) -> bool: return c[0] == "%s locked" % PowerLoops._name(j.ring[i]).capitalize())), "each that was opened has to be locked: %s" % [w.checks()])
	w.do(w.act_of("fuse_out"))
	w.do(w.act_of("ask"))
	# The fuse goes back in with the bad cable still on.
	Kit.load_up("gear_fuse")
	w.do(w.act_of("fuse_in"))
	ok(not w.did_act("fuse_in") and w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "nobody closes in on the bad cable")
	game.player._stun = 0.0
	w.give_up()
	# Made live again before operations had heard that everybody was clear.
	for k: String in ["elbow", "pad_tx", "dig_in"]:
		w.take(w.make(k))
		await _stand(w)
		while not w.next().is_empty() and w.next().id != "clear_off":
			_step(w)
		ok(w.next().get("id", "") == "clear_off" and w.pieces.keys().all(func(q: String) -> bool: return not q.begins_with("ground")), "%s: the grounds are off before the clearance goes back: %s" % [k, w.pieces.keys()])
		var plug: String = w.acts().filter(func(a: Dictionary) -> bool: return a.id.begins_with("plug"))[0].id
		w.do(w.act_of(plug))
		ok(not w.did_act(plug) and w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "%s: nothing goes live before that" % k)
		game.player._stun = 0.0
		w.give_up()
	# A digger's cable, cut into before it was grounded.
	w.take(w.make("dig_in"))
	await _stand(w)
	ok(w.next().id == "ppe" and w.act_of("splice").needs == ["clear"], "nobody goes near the hole first")
	w.do(w.act_of("splice"))
	ok(not w.did_act("splice"), "nor splices what is still live")
	w.give_up()


# ---------------------------------------------------------------- wet hydrants

func _hydrants() -> void:
	var w := game.water
	ok(w.wet and w.kinds().hydrant_hit[5].contains("sheared"), "the hydrants here are the wet kind")
	ok(w.guide.any(func(q: Array) -> bool: return q[0] == "Hydrants" and "geyser" in q[1]) and not w.guide.any(func(q: Array) -> bool: return "frost line" in q[1]), "and the guide says so")
	for k: String in w.kinds():
		ok(w.make(k).has("spot"), "water: %s has a place" % k)
	# Knocked over: it runs until its own valve is shut.
	w.take(w.make("hydrant_hit"))
	await _at(w)
	var h: int = w.active.info.hyd[0]
	ok(w.at_job and w.things.has("fallen"), "a hydrant is down")
	w._run_water(0.1)
	ok(w.things.gush.power > 0.9, "and the water goes up")
	Kit.load_up("flange_kit")
	w._fit_flange()
	ok(not w.active.info.step.has("up"), "nobody stands it up in that")
	w.net.hyd_shut[h] = true
	w._run_water(0.1)
	ok(w.things.gush.power == 0.0, "its valve in the street stops it")
	w._fit_flange()
	ok(w.active.info.step.has("up"), "with new bolts it stands again")
	w.net.hyd_shut.erase(h)
	w.deed("opened")
	w.deed("gauge", [h, w.net.psi(w._pipe(), w.net.hydrants[h][1]), 0.0, false])
	ok(w.ready_to_close(), "and that is all: %s" % [w.checks()])
	w.give_up()
	# A worn outlet: shut off, drained, changed.
	w.take(w.make("hydrant_seat"))
	await _at(w)
	h = w.active.info.hyd[0]
	Kit.load_up("hydrant_valve")
	Kit.tool = "hands"
	w.net.hyd_shut[h] = true
	w._new_seat(h)
	ok(not w.active.info.step.has("seat"), "a full hydrant keeps its valve")
	ok("drain" in w._hyd_hint(h), "it says to drain it first: %s" % w._hyd_hint(h))
	w._hyd_use(h)
	ok(w.active.info.step.has("bled") and not w.diffuser.has(h), "it is drained")
	# Left there, and taken up again.
	var held: Dictionary = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(w.pack_job()))))
	w.active.info.step.erase("bled")
	ok(w.unpack_job(held) and w.active.info.step.has("bled"), "and still is when the job is taken up again")
	w._new_seat(h)
	ok(w.active.info.step.has("seat"), "then the outlet valve can be changed")
	w.net.hyd_shut.erase(h)
	ok(w.ready_to_close(), "and that is all: %s" % [w.checks()])
	w.give_up()


func _at(w: WaterTrade) -> void:
	game.player.global_position = w.active.at + Vector3(2.0, 0.3, 0)
	await game.settle(w.active.at)
	if not w.at_job:
		w._build()
