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
	if game and game.ready_:
		await _water()
		await _power()
		await _cell()
		await _radio()
	print("utilities: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _begin(c: Crew) -> void:
	await game._begin_crew(c, "practice")
	c.set_process(false)
	c.open.clear()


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
	for k: String in w.kinds():
		var j := {}
		var ms := _cost(9, func() -> void: j.merge(w.make(k), true))
		ok(j.has("spot"), "%s has a place" % k)
		print("  water %-12s %.1f ms to find" % [k, ms])
		ok(ms < 12.0, "%s is found without a hitch: %.1f ms" % [k, ms])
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


# ---------------------------------------------------------------- power

func _power() -> void:
	var w := game.power
	await _begin(w)
	for k: String in w.kinds():
		var j := {}
		var ms := _cost(5, func() -> void: j.merge(w.make(k), true))
		ok(w.spot(j).name != "", "%s has a place" % k)
		print("  power %-14s %.1f ms to find" % [k, ms])
		ok(ms < 20.0, "%s is found without a hitch: %.1f ms" % [k, ms])
	for i in 12:
		for k: String in ["tree", "wire_down", "pole_hit"]:
			var pole: int = w.make(k).pole
			ok(not w.jobs._span_of(w.jobs.sec_at(pole)).is_empty(), "%s: a span to break after pole %d" % [k, pole])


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


func _cell() -> void:
	await _begin(game.cell)
	var p := game.player.global_position
	print("  phone bars: %.2f ms" % _cost(10, func() -> void: (game.cell.world.net as CellNet).phone(p)))


func _radio() -> void:
	await _begin(game.radio)
