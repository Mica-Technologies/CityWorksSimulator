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
var fronts := 0                       # how many cabinets were looked at, see _one_front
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
		_high()
		await _begin(game.power)
		_calls()
		for k: String in PowerLoops.KINDS.keys() + DesertFaults.KINDS.keys() + HighLine.KINDS.keys():
			for i in 4:
				await _in_order(k)
			await _taken_up(k)
		ok(fronts > 200, "the cabinets were looked at at every step: %d" % fronts)
		await _shops()
		await _astray()
		await _begin(game.water)
		await _hydrants()
		_zones()
		for k: String in ZoneValves.KINDS:
			await _station(k)
		await _station_astray()
		await _by_hand()
		await _purple()
		await _boxes()
		await _big_mains()
		await _drawn_once()
	print("dry: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _begin(c: Crew) -> void:
	GameState.trade = c.id
	await game._begin_crew(c, "practice")
	c.set_process(false)
	c.open.clear()
	c._rng.seed = int(GameState.args.get("seed", "3"))


## A signal that is changed many times in a frame is drawn again once: every one of them has a body for each pole and head.
func _drawn_once() -> void:
	var l := game.signals
	var s: SignalSite = l.sites[0]
	await game.settle(s.at + Vector3(6, 0.5, 6))
	l.focus = s.at
	l.finish()
	ok(l.views.has(s.id), "there is a signal to look at")
	var made := [0]
	var count := func(n_: Node) -> void: made[0] += 1 if n_ is SiteView else 0
	l.child_entered_tree.connect(count)
	for i in 40:
		GameState.remake.emit(s)
	await get_tree().process_frame
	await get_tree().process_frame
	l.child_entered_tree.disconnect(count)
	ok(made[0] == 1, "changed 40 times, it is drawn again once, not %d times" % made[0])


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
	for k: String in DesertFaults.KINDS:
		ok(Incidents.call_for("power", k) != "" and game.power.kinds().has(k) and game.power.helper.tells.has(k), "%s is work here, and comes in as a call" % k)
	ok(game.power.kinds().tx_over[0] == DesertFaults.TOLD.tx_over[0] and game.power.make("tx_over").title == "Low voltage in the heat", "a small transformer is told as the heat's doing")
	ok(game.power.kinds().has("high_line") and "high_line" in Incidents.NEVER.power and game.power.helper.tells.has("high_line"), "the high line is work here")
	for part: String in PowerLoops.PARTS.keys() + DesertFaults.PARTS.keys() + HighLine.PARTS.keys():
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


## A cabinet that stands open is not drawn shut as well, or nobody could see what is in it, and one that is shut is there.
func _one_front(w: PowerTrade, k: String, after: String) -> void:
	var world: World = game.main.world
	var all := [["gear", "pad_gear", w.jobs.loops._gear_at(w.active).origin]]
	for n in (w.active.ring as Array).size():
		var i: int = w.active.ring[n]
		all.append(["pad%d" % n, "pad_three" if w.jobs._pad_kind(i) else "pad_one", w.grid().tx_at(i)])
	for q: Array in all:
		if q[0] == "pad%d" % int(w.active.get("bad", -1)) and k == "car_pad":
			continue                       # that one has been knocked off its pad
		var square: Variant = world._near.get(world.key_at(q[2]))
		if not square is Node3D or not square.has_node(NodePath(q[1])):
			continue
		# Without a window nobody can ask where one of many was drawn, so what the world wrote down about it counts.
		var many: Node = square.get_node(NodePath(q[1]))
		var shown: bool = not many.has_meta("data") or not world.grid.hidden.has(world.gone_key(q[1], q[2]))
		fronts += 1
		if shown == w.pieces.has(q[0]):
			ok(false, "%s: after %s the front of %s is drawn %s" % [k, after, q[0], "twice" if shown else "not at all"])


func _in_order(k: String) -> void:
	var w := game.power
	Kit.reset()
	var j := w.make(k)
	ok(w.spot(j).name != "", "%s has a place" % k)
	if w.spot(j).name == "":
		return
	ok(Fit.unknown(j, "power", game).is_empty() and Fit._in_city(j, "power", game), "%s: another player's game takes it" % k)
	var buried := PowerLoops.KINDS.has(k)
	for q: Array in [["loop", w.grid().loops.size()], ["loop", -1], ["bad", 99], ["bad", 1.5]] if buried else ([["high", w.grid().high.at.size() / 6], ["high", -1], ["high", range(w.grid().high.of.size()).filter(func(i: int) -> bool: return not HighLine.steel(w.grid(), i))[0]]] if k == "high_line" else [["pole", w.grid().n_poles], ["pole", -1]]):
		var wrong := j.duplicate()
		wrong[q[0]] = q[1]
		ok(not Fit._in_city(wrong, "power", game), "%s: but not with %s %s" % [k, q[0], q[1]])
	if k == "car_pad":
		var last := j.duplicate()
		last.bad = int(w.grid().loops[int(j.loop)].open) - 1
		ok(not Fit._in_city(last, "power", game), "car_pad: but not at the last cabinet before the open point")
	w.take(j)
	await _stand(w)
	if k == "pole_fire":
		for q: String in ["smoke", "flame", "glow"]:
			ok(w.pieces.has(q) and not Show.new()._state(w.pieces[q]).is_empty() and (q == "glow" or w.pieces[q].emitting and w.pieces[q].amount_ratio > 0.9), "pole_fire: the %s can be seen from far off, by other players too" % q)
		ok(w.pieces.glow.light_energy >= 3.0 and w.pieces.glow.omni_range >= 12.0, "pole_fire: it lights the street at night")
	ok(w.things.has("gear_door" if buried else ("string" if k == "high_line" else "cutout")), "%s: the scene is there" % k)
	ok(not w.ready_to_close(), "%s: not done before it is begun" % k)
	var dark := func() -> int: return range(w.grid().n_tx).filter(w.grid().is_out).size()
	var before: int = dark.call()
	ok((before > 0) == (k not in ["elbow", "pole_fire", "high_line"]), "%s: %d cabinets are dark" % [k, before])
	for i in 60:
		var a := _step(w)
		if a.is_empty():
			break
		ok(w.did_act(a.id), "%s: %s can be done in its turn" % [k, a.id])
		ok(w.things.has(a.on) or a.on in ["locker", "phone"], "%s: there is a %s to do it to" % [k, a.on])
		if not w.did_act(a.id):
			break
		if buried:
			_one_front(w, k, a.id)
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
	# Firefighters sent to a cabinet that was only thought to be dead, and an extinguisher on a live pole.
	for q: Array in [["car_pad", "free", "fuse_out"], ["pole_fire", "douse", "people"], ["high_line", "off", "see"], ["balloon", "cut", "limb"]]:
		w.take(w.make(q[0]))
		await _stand(w)
		while not w.did_act(q[2]) and not w.next().is_empty():
			_step(w)
		w.do(w.act_of(q[1]))
		ok(not w.did_act(q[1]) and w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "%s: %s has to wait until it is proven dead" % [q[0], q[1]])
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


# ---------------------------------------------------------------- pressure zones

func _zones() -> void:
	var net := game.water.net
	ok(net.zones.size() == 2 and net.stations.size() >= 2 and net.tower.has("tank"), "a lower and an upper zone, a tank and stations between them: %d" % net.stations.size())
	ok(range(net.pipes.size()).all(func(p: int) -> bool: return net.fed(p)), "every main has water")
	var psi := net.hydrants.map(func(h: Array) -> float: return net.static_psi(int(h[5]), h[1]))
	ok(psi.min() >= 40.0 and psi.max() <= 100.0, "hydrants stand between %d and %d psi" % [psi.min(), psi.max()])
	for s in net.stations.size():
		ok(net.ahead_of(s) > net.behind(s) + 12.0 and _between(net.behind(s), 45.0, 80.0), "station %d takes %d psi down to %d" % [s, net.ahead_of(s), net.behind(s)])
	# Mains of two zones meet at a corner and are not joined there, but for the stations.
	for s in net.stations.size():
		net.set_station(s, 0.0)
	var low := range(net.pipes.size()).filter(func(p: int) -> bool: return int(net.pipes[p].z) == 0)
	ok(low.all(func(p: int) -> bool: return not net.fed(p)), "with every station shut the lower town is dry")
	ok(range(net.pipes.size()).all(func(p: int) -> bool: return p in low or net.fed(p)), "and the upper one is not")
	net.reset()
	ok(low.all(func(p: int) -> bool: return net.fed(p)), "they open again")
	# What another player's game says of a station: one that is here, and a pressure that can be.
	var table: Array = game.water.shared().filter(func(q: Array) -> bool: return q[0] == "water.stations")[0]
	ok(table[5].call(0, 0.0) and table[5].call(1, 9.0) and table[5].call(0, null), "others can be told of a station")
	ok(not table[5].call(net.stations.size(), 1.0) and not table[5].call(0, 99.0) and not table[5].call("0", 1.0) and not table[5].call(0, "open"), "but not of one that is not here, or of nonsense")
	table[2].call(0, 9.0)
	ok(net.static_psi(int(net.stations[0].b), net.stations[0].p[1]) > net.behind(0) + 12.0, "and what they say of it changes the mains here")
	table[2].call(0, null)
	ok(net.valve_set.is_empty(), "until it is put right")


func _mains(w: WaterTrade) -> float:
	return w.net.static_psi(w._pipe(), w.net.stations[w.active.info.prv].p[1])


## What the walk-through says next, done as the player would.
func _step_water(w: WaterTrade) -> String:
	var c: WaterCoach = w.helper
	c.on = true
	c._job = w.active
	c.refresh()
	var id: String = c.step.get("id", "")
	Kit.tool = {"turn": "keys", "gauge": "meter"}.get(c.step.act[0] if id != "" else "", "hands")
	match id:
		"cones": game.truck.cones = true
		"street", "after_street": w._hyd_use(w.active.info.hyd[0])
		"hatch", "shut": ZoneValves._hatch(w)
		"gas", "look", "bleed", "after": ZoneValves._look(w)
		"in_c": ZoneValves.turned(w, "pin", 0.0)
		"out_c": ZoneValves.turned(w, "pout", 0.0)
		"in_o": ZoneValves.turned(w, "pin", 1.0)
		"out_o": ZoneValves.turned(w, "pout", 1.0)
		"set": ZoneValves.turned(w, "pscrew", w.active.info.gates.screw + 0.02)
		"mend": ZoneValves._fix(w)
		_:
			if not id.begins_with("get_"):
				return ""
			Kit.load_up(ZoneValves.NEEDS[w.active.kind])
	return id


func _station(k: String) -> void:
	var w := game.water
	ok(Incidents.call_for("water", k) != "" and w.parts.has(ZoneValves.NEEDS[k]), "%s comes in as a call, and the truck carries its part" % k)
	for halves: bool in [false, true]:
		Kit.reset()
		game.truck.cones = false
		var j := w.make(k)
		ok(j.has("spot") and j.info.has("prv"), "%s has a place" % k)
		ok(Fit.unknown(j, "water", game).is_empty() and Fit._in_city(j, "water", game), "%s: another player's game takes it" % k)
		var wrong: Dictionary = j.duplicate(true)
		wrong.info.prv = 99
		ok(not Fit._in_city(wrong, "water", game), "%s: but not a station that is not there" % k)
		w.take(j)
		await _at(w)
		ok(w.at_job and w.things.has("prv"), "%s: the scene is there" % k)
		var want := ZoneValves.wants(w)
		var now := _mains(w)
		ok(now > want + 15.0 if k == "prv_high" else now < want - 6.0, "%s: the mains stand at %d psi, not %d" % [k, now, want])
		ok(not w.ready_to_close(), "%s: not done before it is begun" % k)
		var last := ""
		var did := 0
		for n_ in 80:
			var id := _step_water(w)
			w._run_water(0.1)
			w._hold_handles()
			if id == "":
				break
			if id != last:
				did += 1
				if halves:
					await _again(w, k, id)
			last = id
		ok(did >= 14, "%s: %d steps" % [k, did])
		ok(w.ready_to_close(), "%s: then it is done, after %s: %s" % [k, last, w.checks()])
		ok(absf(_mains(w) - want) <= ZoneValves.CLOSE, "%s: the zone has its %d psi: %d" % [k, want, _mains(w)])
		ok(not w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "%s: nothing in the right order costs: %s" % [k, w.active.deeds])
		if halves:
			w.give_up()
		else:
			var r := w.close(k)
			ok(r.total >= 95, "%s: %s" % [k, r])
		ok(w.net.valve_set.is_empty(), "%s: the city is as it was" % k)


## Written down as a save is, put away, and taken up again.
func _again(w: WaterTrade, k: String, after: String) -> void:
	var held: Dictionary = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(w.pack_job()))))
	var was := [w.active.info.step.duplicate(), w.active.info.gates.duplicate(), w.net.valve_set.duplicate(), w.active.deeds.size()]
	var call_ := w.as_taken
	w.give_up()
	w.take(game.keeper.unpack_job(w, call_))
	await _at(w)
	ok(w.unpack_job(held), "%s: it is taken up after %s" % [k, after])
	game.truck.cones = true
	ok(was == [w.active.info.step, w.active.info.gates, w.net.valve_set, w.active.deeds.size()], "%s: as it was after %s: %s" % [k, after, [w.active.info.step, w.active.info.gates, w.net.valve_set]])
	ok(w.things.has("vault") == w.active.info.step.has("open"), "%s: and the hatch as it was after %s" % [k, after])


## Both of them by the walk-through alone: go to where it points, look at it, take the tool it names, and use it or hold
## the key. So everything has to be where the crosshair finds it.
func _by_hand() -> void:
	var w := game.water
	w.set_process(true)
	for k: String in ZoneValves.KINDS:
		await WaterTest.new(self)._job(k)
	# One strip where the two are apart, and one where they are not: the dice are thrown until they fall that way.
	for crossed: bool in [false, true]:
		var was := w._rng.state
		while w.make("cross_check").info.crossed != crossed:
			was = w._rng.state
		w._rng.state = was
		await WaterTest.new(self)._job("cross_check")
	# And the first ones a new hand gets, at the kind of meter box they have here.
	for k: String in StreetBoxes.KINDS.keys() + ["curb_shut", "meter_stuck"]:
		await WaterTest.new(self)._job(k)
	w.set_process(false)


func frames(many: int) -> void:
	for i in many:
		await get_tree().process_frame


## Nothing is drawn here.
func pic(_name: String) -> void:
	await frames(1)


func _station_astray() -> void:
	var w := game.water
	var blames := func() -> int: return w.active.deeds.filter(func(d: Array) -> bool: return d[0] == "blame").size()
	Kit.reset()
	w.take(w.make("prv_high"))
	await _at(w)
	game.truck.cones = true
	Kit.load_up("prv_diaphragm")
	Kit.tool = "hands"
	ZoneValves._fix(w)
	ok(not w.active.info.step.has("fixed"), "nothing is mended through a closed hatch")
	ZoneValves._hatch(w)
	ZoneValves._fix(w)
	ok(blames.call() == 1 and not w.active.info.step.has("fixed"), "nobody reaches in before the air is tested")
	Kit.tool = "meter"
	ZoneValves._look(w)
	Kit.tool = "hands"
	ZoneValves.turned(w, "pin", 0.0)
	ZoneValves._look(w)
	ok(blames.call() == 2 and not w.active.info.step.has("bled"), "one valve closed is not enough")
	ZoneValves.turned(w, "pout", 0.0)
	ZoneValves._fix(w)
	ok(blames.call() == 3 and not w.active.info.step.has("fixed"), "nor is a vault with the pressure still in it")
	ok(w.net.fed(w._pipe()) and _mains(w) < ZoneValves.wants(w), "the other stations feed the zone, and it sags")
	ZoneValves._look(w)
	ZoneValves._fix(w)
	ok(w.active.info.step.has("fixed"), "then it is mended")
	ZoneValves.turned(w, "pin", 1.0)
	ZoneValves.turned(w, "pout", 1.0)
	ZoneValves.turned(w, "pscrew", 1.5)
	Kit.tool = "meter"
	ZoneValves._look(w)
	ok(_mains(w) > ZoneValves.wants(w) + 10.0 and not ZoneValves.proved(w), "a pilot turned in too far gives too much: %d psi" % _mains(w))
	ZoneValves.turned(w, "pscrew", 1.0)
	ok(not ZoneValves.proved(w), "and set right it has to be read again")
	ZoneValves._look(w)
	ok(ZoneValves.proved(w), "then it counts")
	w.give_up()


# ---------------------------------------------------------------- reclaimed water

func _purple() -> void:
	var w := game.water
	var net := w.net
	ok(net.strips.size() >= 5, "there are strips with both kinds of water: %d" % net.strips.size())
	var raw: Dictionary = game.main.world.net.water.purple
	for m: Dictionary in raw.mains:
		var of: Array = net.pipes.filter(func(p: Dictionary) -> bool: return p.e == m.e)
		ok(of.size() == 1 and absf(float(of[0].o) - float(m.o)) >= 3.04, "%s: the purple main keeps 10 ft from the drinking water" % net.edges[int(m.e)].name)
	ok("cross_check" in Incidents.NEVER.water and w.parts.has("pipe_caps"), "it is work nobody telephones about")
	for crossed: bool in [false, true]:
		var j := w.make("cross_check")
		ok(j.has("spot") and Fit.unknown(j, "water", game).is_empty() and Fit._in_city(j, "water", game), "a check has a place, and another player's game takes it")
		var wrong: Dictionary = j.duplicate(true)
		wrong.info.strip = 999
		ok(not Fit._in_city(wrong, "water", game), "but not at a strip that is not there")
		j.info.crossed = crossed
		w.take(j)
		await _at(w)
		var last := ""
		for i in 60:
			var id := _step_purple(w)
			if id == "report" or id == last:
				ok(id == "report", "crossed %s: stuck at %s" % [crossed, id])
				break
			last = id
			# Put away and taken up again after every step.
			var held: Dictionary = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(w.pack_job()))))
			var was := [w.active.info.step.duplicate(), w.active.info.gates.duplicate()]
			var call_ := w.as_taken
			w.give_up()
			w.take(game.keeper.unpack_job(w, call_))
			await _at(w)
			ok(w.unpack_job(held) and was == [w.active.info.step, w.active.info.gates], "it is as it was after %s" % id)
		ok(w.ready_to_close() and w.active.info.step.has("cut") == crossed, "crossed %s: done: %s" % [crossed, w.checks()])
		ok(not w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "and nothing in the right order costs")
		w.give_up()
	# What proves nothing: no hour, the other one off as well, or a cut with the water on.
	var j := w.make("cross_check")
	j.info.crossed = true
	w.take(j)
	await _at(w)
	PurplePipe.turned(w, "qpurple", 0.0)
	Kit.tool = "hands"
	PurplePipe._tap(w, "purple")
	Kit.tool = "meter"
	PurplePipe._tap(w, "purple")
	ok(not w.active.info.step.has("found") and not w.active.info.step.has("clear_purple"), "a reading at once proves nothing")
	PurplePipe.turned(w, "qblue", 0.0)
	Kit.tool = "hands"
	PurplePipe._wait(w)
	ok(not w.active.info.step.has("hour_purple"), "nor an hour with both of them off")
	PurplePipe.turned(w, "qblue", 1.0)
	PurplePipe._wait(w)
	Kit.tool = "meter"
	PurplePipe._tap(w, "purple")
	ok(w.active.info.step.has("found") and not w.ready_to_close(), "an hour with one on finds it")
	Kit.load_up("pipe_caps")
	Kit.tool = "hands"
	PurplePipe._cut(w)
	ok(not w.active.info.step.has("cut") and w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "nobody cuts it with the water on")
	w.give_up()


func _step_purple(w: WaterTrade) -> String:
	var c: WaterCoach = w.helper
	c.on = true
	c._job = w.active
	c.refresh()
	var id: String = c.step.get("id", "")
	Kit.tool = {"turn": "keys", "gauge": "meter"}.get(c.step.act[0], "hands")
	var k := id.get_slice("_", 1)
	match c.step.act[0]:
		"turn": PurplePipe.turned(w, "q" + (("blue" if id.begins_with("on_blue") else "purple") if id.begins_with("on_") else k), 1.0 if id.begins_with("on_") else 0.0)
		"fetch": Kit.load_up(id.substr(4))
		"gauge": PurplePipe._tap(w, "blue" if id == "on" else k)
		"hold":
			if id == "cut": PurplePipe._cut(w)
			else: PurplePipe._flush(w)
		"hands":
			if id.begins_with("hour"): PurplePipe._wait(w)
			else: PurplePipe._tap(w, k)
	return id


# ---------------------------------------------------------------- a valve that sticks, and a meter box

func _boxes() -> void:
	var w := game.water
	ok(w.guide.any(func(q: Array) -> bool: return "check the meter box" in q[1]) and not w.guide.any(func(q: Array) -> bool: return "meter pit" in q[1]), "the handbook speaks of the boxes they have here")
	ok("valve_frozen" in Incidents.NEVER.water and Incidents.call_for("water", "meter_box") == "tap", "one is on the yearly round, and the other is phoned in")
	for k: String in StreetBoxes.KINDS:
		Kit.reset()
		game.truck.cones = false
		var j := w.make(k)
		ok(j.has("spot") and Fit.unknown(j, "water", game).is_empty() and Fit._in_city(j, "water", game), "%s has a place, and another player's game takes it" % k)
		w.take(j)
		await _at(w)
		ok(not w.ready_to_close(), "%s: not done before it is begun" % k)
		var last := ""
		var did := 0
		for i in 60:
			var id := _step_box(w)
			if id == "report" or id == last:
				ok(id == "report", "%s: stuck at %s" % [k, id])
				break
			last = id
			did += 1
			var held: Dictionary = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(w.pack_job()))))
			var was := [w.active.info.step.duplicate(), w.active.info.gates.duplicate(), w.net.open.duplicate(), _drawn(w)]
			var call_ := w.as_taken
			w.give_up()
			ok(w.net.open.is_empty(), "%s: put away, the valve is as it was" % k)
			w.take(game.keeper.unpack_job(w, call_))
			await _at(w)
			ok(w.unpack_job(held), "%s: it is taken up after %s" % [k, id])
			await frames(1)
			game.truck.cones = true
			ok(was == [w.active.info.step, w.active.info.gates, w.net.open, _drawn(w)], "%s: as it was after %s: %s" % [k, id, [w.active.info.step, w.net.open, _drawn(w)]])
		ok(did >= (11 if k == "valve_frozen" else 9) and w.ready_to_close(), "%s: done in %d steps: %s" % [k, did, w.checks()])
		ok(not w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "%s: nothing in the right order costs: %s" % [k, w.active.deeds])
		w.give_up()
	# Forced where it stops, and turned through the sand.
	Kit.reset()
	w.take(w.make("valve_frozen"))
	await _at(w)
	game.truck.cones = true
	Kit.tool = "keys"
	StreetBoxes.turning(w, "xstem", 9.0, false)
	ok(w.net.open.is_empty(), "no key gets hold of it through a lid")
	_step_box(w)
	Kit.tool = "keys"
	StreetBoxes.turning(w, "xstem", 9.0, false)
	ok(w.net.open.is_empty(), "or through the sand")
	_step_box(w)
	_step_box(w)
	var stuck := w.net.opening(StreetBoxes.valve(w))
	w.dir["xstem"] = -1.0
	StreetBoxes.turning(w, "xstem", 3.0, false)
	ok(is_equal_approx(w.net.opening(StreetBoxes.valve(w)), stuck) and _blamed(w) == 1, "forcing it only bends the stem")
	ok(w.net.fed(w._pipe()), "nobody is without water meanwhile")
	# Closed again after everything is written down: the lid waits until it's open.
	for i in 40:
		if w.active.info.step.has("noted"):
			break
		_step_box(w)
	w.net.turn(StreetBoxes.valve(w), 0.3)
	Kit.tool = "hands"
	StreetBoxes._valve_use(w)
	ok(w.active.info.step.has("noted") and w.active.info.step.has("off") and not w.ready_to_close(), "no lid goes on a valve that was left closed")
	for i in 5:
		_step_box(w)
	ok(w.ready_to_close(), "and it can still be finished: %s" % [w.checks()])
	w.give_up()
	# Reaching in, and loosening it with the water on.
	w.take(w.make("meter_box"))
	await _at(w)
	Kit.tool = "hands"
	StreetBoxes._box_use(w)
	ok(_blamed(w) == 1 and w.active.info.step.has("off"), "a hand goes in there before an eye: that costs")
	StreetBoxes._box_hold(w)
	ok(not w.active.info.step.has("bailed"), "it can't be bailed while it leaks")
	w.active.info.gates.stop = 0.0
	StreetBoxes._box_hold(w)
	w.active.info.gates.stop = 1.0
	Kit.load_up("meter_gaskets")
	StreetBoxes._box_hold(w)
	ok(_blamed(w) == 2 and not w.active.info.step.has("sealed"), "nor sealed with its valve open")
	w.give_up()


func _blamed(w: WaterTrade) -> int:
	return w.active.deeds.filter(func(d: Array) -> bool: return d[0] == "blame").size()


## The big streets have big mains, and the truck can carry a clamp for them.
func _big_mains() -> void:
	var w := game.water
	var most := 0
	for i in w.net.pipes.size():
		most = maxi(most, int(w.net.pipes[i].d))
	ok(most == 24, "the biggest main is 24 inches: %d" % most)
	for d: float in Maps.here().water.mains.values():
		ok(w.parts.has("clamp_%d" % int(d)), "there is a clamp for %d inches" % int(d))
	var seen := {}
	for i in 60:
		var j := w.make("break")
		if j.info.has("pipe"):
			seen[int(w.net.pipes[int(j.info.pipe)].d)] = j
	ok(seen.keys().all(func(d: int) -> bool: return w.parts.has("clamp_%d" % d)), "every main that breaks can be mended: %s" % [seen.keys()])
	ok(seen.keys().any(func(d: int) -> bool: return d > 12), "a big one breaks too: %s" % [seen.keys()])


# ---------------------------------------------------------------- the high line, and the lines of shops and works

## A map whose high line runs on wooden poles alone has no place for the work on it: nobody is sent there, and nothing breaks.
func _nowhere() -> void:
	var w := game.power
	var at: Array = w.grid().high.at
	w.grid().high.at = range(at.size()).map(func(i: int) -> Variant: return 0 if i % 6 == 5 else at[i])
	var j := w.make("high_line")
	ok(w.spot(j).name == "", "without a steel pole the high line has no place")
	w.take(j)
	ok(w.active.is_empty() and w.root == null, "and the job is not begun")
	w.jobs.begin(j)
	w.jobs.build(j)
	ok(not j.has("acts"), "not even when it is asked for all the same")
	w.grid().high.at = at
	ok(w.spot(w.make("high_line")).name != "", "with them it has one again")


## The big lines out in the open: every tower has a model and wires, and those hang well over its feet. That they keep off the ground and the wires below is for the build to see.
func _towers(g: PowerGrid) -> void:
	var t: Dictionary = g.towers
	ok(t.get("lines", []).size() > 0, "big lines cross the open land")
	if t.is_empty():
		return
	ok(t.kinds.all(func(k: Dictionary) -> bool: return game.main.world._prefabs.has(k.name) and game.main.world._prefabs.has(k.name + "~near") and k.web.size() % 7 == 0 and not k.hooks.is_empty()), "each of their %d kinds has its models, its bars and its hooks" % t.kinds.size())
	var drawn: Array[Node] = game.main.world.find_children("Towers", "", false, false)
	ok(drawn.size() == 1 and drawn[0].get_child_count() > t.lines.reduce(func(n: int, l: Dictionary) -> int: return n + l.at.size() / 6 * 3, 0), "and they are drawn")
	var low := 1000.0
	for l: Dictionary in t.lines:
		for i in range(0, l.at.size() - 6, 6):
			var a: Dictionary = t.kinds[int(l.at[i + 5])]
			var b: Dictionary = t.kinds[int(l.at[i + 11])]
			var into: Array = b.get("back", b.hooks)
			for n in mini(a.hooks.size(), into.size()):
				var u: Vector3 = drawn[0]._stand(l, i) * Towers._v(a.hooks[n])
				var v: Vector3 = drawn[0]._stand(l, i + 6) * Towers._v(into[n])
				var mid := (u + v) * 0.5 - Vector3(0, Towers.deep(u.distance_to(v)), 0)
				low = minf(low, mid.y - (l.at[i + 1] + l.at[i + 7]) * 0.5)
	ok(low > 6.0, "their wires hang %.1f m over the feet of their towers at the least" % low)


func _high() -> void:
	var g := game.power.grid()
	var h: Dictionary = g.high
	ok(h.get("kv", 0) == 69 and h.spans.size() >= 20, "a high line runs to the substations")
	if h.is_empty():
		return
	# Every substation hangs on it, by way of the poles.
	var ends := {0: true}
	for again in h.spans.size():
		var was := ends.size()
		for s in h.spans.size() / 2:
			if ends.has(int(h.spans[s * 2])) or ends.has(int(h.spans[s * 2 + 1])):
				ends[int(h.spans[s * 2])] = true
				ends[int(h.spans[s * 2 + 1])] = true
		if ends.size() == was:
			break
	ok(ends.size() == h.at.size() / 6, "it is one line: %d of %d" % [ends.size(), h.at.size() / 6])
	ok(range(g.subs.size()).all(func(i: int) -> bool: return g.high_at(i).origin.distance_to(Vector3(g.subs[i].p[0], g.subs[i].p[1], g.subs[i].p[2])) < 30.0), "it begins in the yards")
	var steel := range(h.of.size()).filter(func(i: int) -> bool: return HighLine.steel(g, i))
	var good := steel.filter(func(i: int) -> bool: return HighLine.fits(game.power.jobs, i))
	ok(good.size() > 3, "a truck can work on some of its steel poles: %d of %d on this map, which has %d substations" % [good.size(), steel.size(), g.subs.size()])
	_nowhere()
	var tall := range(g.n_poles).filter(func(i: int) -> bool: return g.role(i) & PowerGrid.R_HIGH != 0)
	ok(tall.size() == range(h.at.size() / 6).filter(func(i: int) -> bool: return int(h.at[i * 6 + 5]) == 0).size() and tall.size() > 5, "%d wooden poles carry it" % tall.size())
	ok(tall.all(func(i: int) -> bool: return g.pole_parts(i).any(func(part: String) -> bool: return part.begins_with("pole_high"))), "and are taller for it")
	_towers(g)
	for s in h.spans.size() / 2:
		var p := g.high_hooks(int(h.spans[s * 2]))
		var q := g.high_hooks(int(h.spans[s * 2 + 1]))
		var long: float = p[0].distance_to(q[0])
		# Also the first one out of a yard: poles along the yard's own street lead to the corner.
		if long > 110.0:
			ok(false, "span %d is %.0f m long" % [s, long])
	ok(h.of.size() == h.at.size() / 6 and range(h.of.size()).all(func(i: int) -> bool: return (int(h.of[i]) < 0) == (int(h.at[i * 6 + 5]) == 2)), "it is known which street each of its poles stands in")
	var other: PackedVector3Array = g.wires(g.key(g.pole_at(tall[0]))).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if not tall.is_empty() else PackedVector3Array()
	ok(not other.is_empty(), "there are wires on them")
	for i in h.at.size() / 6:
		var p := g.high_hooks(i)
		if int(h.at[i * 6 + 5]) < 2:
			ok(p.all(func(q: Vector3) -> bool: return Vector2(q.x - g.high_at(i).origin.x, q.z - g.high_at(i).origin.z).length() > 1.4) and g.high_peak(i).y > p[2].y + 1.0, "pole %d holds its wires well out, on long strings" % i)
	for q: String in ["pole_high", "pole_steel", "pole_steel_open"]:
		ok(game.main.world._prefabs.has(q), "there is a %s" % q)
	var k := g.key(g.high_at(int(h.spans[0])).origin)
	var with := g.wires(k)
	var kept := g._high_in
	g._high_in = {}
	var without := g.wires(k)
	g._high_in = kept
	ok(with != null and (without == null or with.get_faces().size() > without.get_faces().size()), "its wires are drawn")
	for i in g.subs.size():
		for j in i:
			var a: Array = g.subs[i].p
			var b: Array = g.subs[j].p
			ok(Vector2(a[0] - b[0], a[2] - b[2]).length() > 700.0, "%s and %s are well apart" % [g.subs[i].name, g.subs[j].name])


func _shops() -> void:
	var w := game.power
	var g := w.grid()
	ok(PowerLoops.volts() == "7,200" and PowerLoops.volts(-10) == "7,190" and PowerLoops.bus() == "69,000", "the jobs name the voltages they have here")
	for i in 12:
		for k: String in ["pole_fire", "pole_hit"]:
			var j := w.make(k)
			ok(not j.has("pole") or not w.jobs._tall(int(j.pole)), "%s: never a pole that carries the high line" % k)
	var works := 0
	for i in 8:
		Kit.reset()
		var j := w.make("cable")
		ok(j.has("tx"), "there are cabinets of shops and works to mend")
		if not j.has("tx"):
			return
		works += 1 if game.main.world.net.edges[int(g.tx[int(j.tx) * PowerGrid.TX + 9])].d == "industrial" else 0
		ok(not g.in_loop(int(j.tx)) and g.customers(int(j.tx)) > 0, "somebody hangs on it, and it is no loop of houses")
		w.take(j)
		await _stand(w)
		for n in 60:
			var a := _step(w)
			if a.is_empty() or not w.did_act(a.id):
				break
		ok(w.ready_to_close(), "cable: done: %s" % [w.checks()])
		ok(not JSON.stringify(w.acts().map(func(a: Dictionary) -> String: return str(a.get("why", "")))).contains("7,970"), "cable: it says the voltage they have here")
		w.close("cable")
	# Eight may all be elsewhere by chance: a few more are only looked at.
	for i in 40:
		if works == 0:
			var j := w.make("cable")
			works += 1 if j.has("tx") and game.main.world.net.edges[int(g.tx[int(j.tx) * PowerGrid.TX + 9])].d == "industrial" else 0
	ok(works > 0, "some of them are in streets of works")


## What stands there, by name.
func _drawn(w: WaterTrade) -> Array:
	var l := w.things.keys()
	l.sort()
	return l


func _step_box(w: WaterTrade) -> String:
	var c: WaterCoach = w.helper
	c.on = true
	c._job = w.active
	c.refresh()
	var id: String = c.step.get("id", "")
	Kit.tool = {"turn": "keys", "hook": "keys", "gauge": "meter"}.get(c.step.act[0], "hands")
	var box: bool = w.active.kind == "meter_box"
	match c.step.act[0]:
		"use": game.truck.cones = true
		"fetch": Kit.load_up(id.substr(4))
		"turn": StreetBoxes.turning(w, "xstop" if box else "xstem", 90.0, false)
		"hold":
			if box: StreetBoxes._box_hold(w)
			else: StreetBoxes._scoop(w)
		"hands", "hook", "gauge":
			if box: StreetBoxes._box_use(w)
			else: StreetBoxes._valve_use(w)
	return id
