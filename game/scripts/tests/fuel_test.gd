extends Node
## Tests of fuel, without a window:
##   godot --headless --path game res://scenes/fuel_test.tscn -- --test
## What driving, idling and machinery burn, the wrong fuel, running dry and the help that comes, what it costs, and that
## switched off none of it is there. With `--city`: the same in the real city, at a real pump (needs a built map).

var fails := 0
var checks := 0
var game: Game


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	if GameState.args.has("city"):
		_city.call_deferred()
		return
	_burns()
	_reserve()
	_wrong()
	_pays()
	_off()
	_trucks()
	_kept()
	_stations()
	_end()


func _end() -> void:
	print("fuel: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails else 0)


func _new(sort := "van", how: int = Fuel.REALISTIC) -> Fuel:
	var f := Fuel.new()
	f.sort = sort
	f.setting = how
	f.level = 1.0
	return f


func _took(f: Fuel, miles: float, hours: float, working := false, load := 1.0) -> float:
	var was := f.level
	f.burn(miles, hours, working, load)
	return (was - f.level) * f.tank()


func _burns() -> void:
	for s: String in Fuel.TANKS:
		var t: Array = Fuel.TANKS[s]
		check(t.size() == 7 and Fuel.PRICES.has(t[1]) and absi(t[6]) == 1, "%s is whole" % s)
		var near := _took(_new(s), 1.0, 0.0)
		check(near > 0.0 and is_equal_approx(near, Fuel.PACE[2] / float(t[3])), "%s: a mile takes %.2f" % [s, near])
		check(_took(_new(s), 2.0, 0.0) > near * 1.9, "%s: two miles take twice as much" % s)
		check(_took(_new(s, Fuel.RELAXED), 1.0, 0.0) < near * 0.6, "%s: relaxed takes less" % s)
		check(_took(_new(s), 1.0, 0.0, false, 1.5) > near * 1.4, "%s: a load takes more" % s)
		check(_took(_new(s), 0.0, 1.0, true) >= _took(_new(s), 0.0, 1.0), "%s: machinery takes no less than idling" % s)
		var f := _new(s, Fuel.RELAXED)
		check(f.range_() > 25.0, "%s: a relaxed tank lasts for more than a day (%.0f miles)" % [s, f.range_()])
		check(_new(s).range_() > 12.0, "%s: a realistic one for a good part of a day (%.0f miles)" % [s, _new(s).range_()])
	for s: String in ["bucket", "trash", "engine", "plow", "road"]:
		check(_took(_new(s), 0.0, 1.0, true) > 1.4 * _took(_new(s), 0.0, 1.0), "%s: its machinery takes a good deal" % s)
	# One long step is as good as many short ones.
	var a := _new()
	var b := _new()
	a.burn(3.0, 0.1)
	for i in 1000:
		b.burn(0.003, 0.0001)
	check(absf(a.level - b.level) < 0.0001, "steps add up")
	var last := -1
	var f := _new()
	while f.level > 0.0:
		f.burn(0.05, 0.0)
		check(f.state() >= last, "it only gets lower")
		last = f.state()
	check(last == 3 and f.stopped() == "empty", "and in the end it is empty")


func _reserve() -> void:
	var f := _new("bucket")
	f.burn(0.0, 500.0, true)
	check(is_equal_approx(f.level, Fuel.RESERVE) and f.stopped() == "", "a raised bucket never runs the tank dry")
	f.skipped(400.0)
	check(f.level >= Fuel.RESERVE - 0.0001, "nor does a drive that was skipped")
	f.level = 0.01
	f.burn(0.0, 1.0, true)
	check(is_equal_approx(f.level, 0.01), "standing still on the last drops leaves them")
	f.level = 0.0
	f.skipped(3.0)
	check(f.level == 0.0, "an empty tank stays empty")


func _wrong() -> void:
	check(not Fuel.fits("electric", "gas") and not Fuel.fits("diesel", "electric") and Fuel.fits("gas", "diesel"), "a plug is not a nozzle")
	var f := _new("bucket")
	f.level = 0.5
	var spill := f.pour("gas", 0.2)
	check(is_equal_approx(spill, 0.2) and not f.foul(), "a splash of the wrong one does no harm")
	f.pour("gas", 5.0)
	check(f.foul() and f.stopped() == "", "five gallons do, and it still runs for a moment")
	f.burn(Fuel.FAR + 0.05, 0.0)
	check(f.stopped() == "drain", "then the engine stops")
	var r := f.help("a street")
	check(r.how == "drain" and f.stopped() == "" and not f.foul() and f.level >= Fuel.CANS, "it is drained, and it goes again")
	var e := _new("bucket")
	e.level = 0.5
	e.pour("gas", 5.0)
	var early := e.help("a pump")
	check(early.how == "early" and early.cost < r.cost, "noticed at the pump it costs less ($%.0f, not $%.0f)" % [early.cost, r.cost])
	check(not e.foul() and e.level > 0.0, "and is put right")


func _pays() -> void:
	var f := _new("van")
	f.level = 0.25
	var n := f.pour("gas", 1000.0)
	check(is_equal_approx(n, 0.75 * f.tank()) and f.level == 1.0, "it stops when it is full")
	check(f.pour("gas", 1.0) == 0.0, "and takes no more")
	var r := f.paid("gas", 10.0, 3.0, "Duskmere Fuel")
	check(is_equal_approx(r.cost, 30.0), "ten gallons at three dollars")
	var g := _new("van", Fuel.RELAXED)
	check(g.paid("gas", 10.0, 3.0, "x").cost < 30.0, "relaxed: the city has a discount")
	check(f.paid("gas", 10.0, 0.0, "x").cost == 0.0 and Fueling.receipt(f.receipts[-1]).ends_with("free"), "the company's own is free")
	check(is_equal_approx(f.spent(), 30.0) and f.receipts.size() == 2, "the receipts add up")
	for how: int in [1, 2]:
		var h := _new("trash", how)
		h.level = 0.0
		var q := h.help("a street")
		check(h.stopped() == "" and h.level > Fuel.LOW[how] * 0.9, "setting %d: help always gets it going" % how)
		check(q.cost > 30.0 and q.cost < 260.0, "setting %d: for a price ($%.0f)" % [how, q.cost])
	for i in 7:
		for k: String in Fuel.PRICES:
			var p := Fuel.price(k, "fuel_%d" % (i + 1))
			check(absf(p / float(Fuel.PRICES[k]) - 1.0) < 0.1, "a fair price")
			check(p == Fuel.price(k, "fuel_%d" % (i + 1)), "that is the same each time")


func _off() -> void:
	var f := _new("engine", Fuel.OFF)
	f.burn(1000.0, 1000.0, true, 3.0)
	check(f.level == 1.0, "off: nothing is burned")
	f.level = 0.0
	f.wrong = 20.0
	f.since = 9.0
	check(f.stopped() == "", "off: nothing stops an engine")
	check("fuel" in GameState.KEPT and GameState.fresh.fuel == Fuel.RELAXED, "the setting is kept, and begins relaxed")
	check(GameState.automated, "this is a test run")


func _trucks() -> void:
	var t := Truck.new()
	add_child(t)
	check(t.fuel == 1.0 and not t.dry, "a truck without it always runs")
	var want := {"service": "van", "bucket": "bucket", "ambulance": "ambulance"}
	for k: String in want:
		t.kind = k
		check(Fueling.sort_of(t, "signal") == want[k], "%s has its tank" % k)
	t.kind = "service"
	check(Fueling.sort_of(t, "cell") == "electric", "the phone company drives electric")
	t.burns = "bus"
	check(Fueling.sort_of(t, "signal") == "bus", "a truck can say what it has")
	t.burns = ""
	t.dry = true
	check(t._engine.max_db < -60.0, "dry: the engine is quiet")
	t.dry = false
	check(t._engine.max_db > 0.0, "and is heard again")
	t.free()


func _kept() -> void:
	var f := _new("plow")
	f.level = 0.42
	f.wrong = 3.0
	f.since = 0.1
	var back := _new("plow")
	back.unpack(JSON.parse_string(JSON.stringify(f.pack())))
	check(is_equal_approx(back.level, 0.42) and back.foul() and is_equal_approx(back.since, 0.1), "what is in the tank is kept")
	back.unpack({"level": 7, "wrong": -3})
	check(back.level == 1.0 and back.wrong == 0.0, "nonsense in the file is put right")
	back.unpack({})
	check(back.level == Fuel.START, "a new vehicle has a good half of a tank")
	check(Wire.is_save(Fueling.file("signal").get_file()), "a shared company can keep it")


func _stations() -> void:
	var world: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s/world.json" % GameState.map_id))
	if not world is Dictionary:
		return
	var n := 0
	for d: Dictionary in world.premises:
		if d.plan != FuelStation.PLAN:
			continue
		n += 1
		check(FuelStation.BRANDS.has(str(d.name).get_slice(" ", 0)), "%s has its colors" % d.name)
	if n == 0:
		print("This map has no fuel stations: build it again to test them.")
	else:
		check(n >= 5, "there are stations about (%d)" % n)


# ---------------------------------------------------------------- in the city

func _until(what: Callable, secs := 30.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await get_tree().process_frame
	return what.call()


func _city() -> void:
	add_child(load("res://scenes/main.tscn").instantiate())
	await _until(func() -> bool: return is_instance_valid(Party.game) and Party.game.ready_, 60.0)
	game = Party.game
	GameState.trade = GameState.args.get("trade", "signal")
	await game.begin("practice")
	var fu := game.fueling
	check(not fu.on() and game.truck.fuel == 1.0, "off in practice")
	fu.forced = true
	GameState.fuel = Fuel.REALISTIC
	await _until(func() -> bool: return fu.truck != null, 5.0)
	check(fu.on() and fu.truck == game.truck and is_instance_valid(fu.filler), "asked for, it is on")
	var f := fu.fuel
	var kind := f.takes()
	var s := fu.nearest()
	check(s != null, "there is a station on the map")
	if s == null:
		_end()
		return
	f.level = 0.3
	await game.visit(s, true)
	await _until(func() -> bool: return s.ready and not FuelStation.pumps(s).is_empty())
	var pumps := FuelStation.pumps(s)
	check(pumps.size() == 9, "two islands of two pumps with two sides each, and a charger (%d)" % pumps.size())
	await _until(func() -> bool: return f.level < 0.3, 3.0)
	check(f.level < 0.3 and f.level > 0.1, "the drive that was skipped took some (%.2f left)" % f.level)
	# Every lot has room for the truck beside some pump, and that pump reaches.
	var good := pumps.filter(func(q: FuelStation.Pump) -> bool: return kind in q.kinds and fu.cannot(q, kind) == "")
	check(good.size() > 0, "the truck was left at a pump that reaches: %s" % fu.cannot(pumps[0], kind))
	if good.is_empty():
		_end()
		return
	var q: FuelStation.Pump = good[0]
	for u: Usable in [fu.filler, q.uses[kind]]:
		var out: Vector3 = q.out if u != fu.filler else game.truck.global_basis.x * f.side()
		var eye := Vector3(u.global_position.x, game.truck.global_position.y + 1.65, u.global_position.z) + out * 1.1
		await get_tree().physics_frame
		var hit := game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, u.global_position, 1 | 2 | Usable.LAYER, [game.player.get_rid()]))
		check(hit.get("collider") == u, "%s can be pointed at, not %s" % ["the filler" if u == fu.filler else "the nozzle", hit.get("collider")])
	var money: float = game.work.money
	check(fu.take(q, kind), "the nozzle comes out")
	check(fu.put_in(), "and goes in")
	await _until(func() -> bool: return float(fu.nozzle.gal) > 0.5, 5.0)
	var had: float = fu.nozzle.gal
	check(had > 0.5 and is_instance_valid(fu._hose) and fu._hose.mesh != null, "it runs (%.2f)" % had)
	fu.hang_up()
	check(fu.nozzle.is_empty() and game.work.money < money and f.receipts.size() == 1, "hung up and paid")
	money = game.work.money
	check(fu.fill_now(q, kind) and f.level == 1.0 and game.work.money < money, "filled at once")
	check(fu.cannot(q, kind).contains("already"), "and it takes no more")
	f.level = 0.5
	var other := pumps.filter(func(m: FuelStation.Pump) -> bool: return kind in m.kinds and m.at.distance_to(q.at) < 1.0 and m != q)
	if not other.is_empty():
		check(fu.cannot(other[0], kind) != "", "not from the back of the pump")
	if kind != "electric":
		var bad := "gas" if kind == "diesel" else "diesel"
		check(fu.fill_now(q, bad) and f.foul(), "the wrong one goes in as well")
		check(fu.needs_help() and await fu.call_for_help() and not f.foul(), "and comes out again")
	await _dry(fu)
	var home := fu.home()
	if home and FuelStation.at_plan(home):
		await game.visit(home, false)
		await _until(func() -> bool: return home.ready and not FuelStation.pumps(home).is_empty())
		check(FuelStation.pumps(home).size() == 1 and FuelStation.pumps(home)[0].home, "%s has a pump of its own" % home.d.name)
		var at := fu.room(home)
		check(not at.is_empty(), "with room for the truck beside it")
		if not at.is_empty():
			game.truck.put(at[0], at[1])
			f.level = 0.5
			await get_tree().physics_frame
			var own: FuelStation.Pump = FuelStation.pumps(home)[0]
			check(fu.fill_now(own, kind) and f.receipts[-1].cost == 0.0, "and it is free: " + fu.cannot(own, kind))
	await _saved(fu)
	GameState.fuel = Fuel.OFF
	await _until(func() -> bool: return not fu._live, 3.0)
	check(not game.truck.dry and game.truck.fuel == 1.0, "switched off, the truck always runs")
	_end()


## Written to a folder of its own, and read again.
func _saved(fu: Fueling) -> void:
	var folder := "user://fuel_test"
	DirAccess.make_dir_recursive_absolute(folder)
	Saves.folder = folder
	game.work.practice = false
	game.keeper.forced = true
	game.desk.now = Career.START + 90.0
	fu.fuel.level = 0.37
	check(game.save_now(), "the career is saved")
	Saves.finish()
	fu.levels = {}
	fu._open()
	check(is_equal_approx(float(fu.levels.get(fu._key, {}).get("level", 0.0)), 0.37), "and what is in the tank with it")
	game.keeper.forced = false
	game.work.practice = true
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)
	Saves.folder = Saves.HOME


func _dry(fu: Fueling) -> void:
	var t := game.truck
	t.get_in(game.player)
	fu.fuel.level = 0.0
	await _until(func() -> bool: return t.dry, 3.0)
	check(t.dry, "empty: the engine stops")
	t.speed = 8.0
	Input.action_press("forward")
	for i in 30:
		await get_tree().physics_frame
	Input.action_release("forward")
	check(t.speed < 8.0 and t.speed > 0.5, "it rolls on and slows down (%.1f)" % t.speed)
	t.speed = 0.0
	var money: float = game.work.money
	check(await fu.call_for_help(), "help comes")
	check(not t.dry and fu.fuel.level >= Fuel.CANS - 0.01 and game.work.money < money, "and it runs again, for a price")
	check(not game.player.frozen and not game.windows.busy(), "and the player can go on")
	t.get_out()
