extends Node
## Tests of fuel, without a window:
##   godot --headless --path game res://scenes/fuel_test.tscn -- --test
## What driving, idling and machinery burn, the wrong fuel, running dry and the help that comes, what it costs, and that
## switched off none of it is there. With `--city`: the same in the real city, at a real pump (needs a built map).
## With `--arrive --trade=medic` (or fire, engine, police, tow): whoever is called to a station gets there. `--all` tries
## every other building too, and `--show` prints where they end up.

var fails := 0
var checks := 0
var game: Game


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	if GameState.args.has("pair"):
		_pair.call_deferred()
		return
	if GameState.args.has("guests"):
		_guests.call_deferred()
		return
	if GameState.args.has("arrive"):
		_arrive.call_deferred()
		return
	if GameState.args.has("city"):
		_city.call_deferred()
		return
	_burns()
	_reserve()
	_wrong()
	_pays()
	_off()
	_trucks()
	_fillers()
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


## Every vehicle that can be driven has its filler on the skin of its body: not inside it, and not in the air.
func _fillers() -> void:
	for name_: String in CabsPlay.ALL:
		var t := CabsPlay.make(name_)
		add_child(t)
		if name_ == "line":
			t.be_line_truck()
		elif name_ == "van":
			t.be_van()
		elif name_ == "ambulance":
			AmbulanceRig.fit(t)
		var sort := Fueling.sort_of(t, "signal")
		var at := Fueling.filler_at(t, sort)
		var out := Vector3(int(Fuel.TANKS[sort][6]), 0, 0)
		# How far out the skin is, all over the back of the cap.
		var skin: Array[float] = []
		for d: Vector2 in [Vector2.ZERO, Vector2(0.045, 0), Vector2(-0.045, 0), Vector2(0, 0.045), Vector2(0, -0.045)]:
			skin.append(_skin(t, at + Vector3(0, d.x, d.y), out))
		var gap: float = skin.max() - skin.min()
		check(skin.min() > -0.03 and skin.max() < 0.010, "%s: the filler is on the body, which is %.3f to %.3f m out from it" % [name_, skin.min(), skin.max()])
		if GameState.args.has("show"):
			print("%-10s %-9s %s  skin %.3f to %.3f, uneven by %.3f" % [name_, sort, at, skin.min(), skin.max(), gap])
		t.free()


## How far out from a place the outside of a vehicle is there, looking in from the side. -9 where there is nothing.
func _skin(t: Truck, at: Vector3, out: Vector3) -> float:
	var best := -9.0
	var list: Array = [[t._view.mesh, Transform3D.IDENTITY]] if t._view and t._view.mesh else []
	for m: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
		if m.mesh and m.is_visible_in_tree():
			list.append([m.mesh, t.global_transform.affine_inverse() * m.global_transform])
	for q: Array in list:
		var x: Transform3D = (q[1] as Transform3D).affine_inverse()
		var from := x * (at + out * 0.5)
		if not (q[0] as Mesh).get_aabb().grow(1.0).has_point(from) or (q[0] as Mesh).get_surface_count() == 0:
			continue
		var tri: TriangleMesh = _tri.get_or_add(q[0], (q[0] as Mesh).generate_triangle_mesh())
		var hit := tri.intersect_ray(from, x.basis * -out) if tri else {}
		if not hit.is_empty():
			best = maxf(best, (q[1] * (hit.position as Vector3) - at).dot(out))
	return best


var _tri := {}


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
	if game.trade in Fueling.SEATED:
		await get_tree().create_timer(1.5).timeout
		check(not fu.on() and game.truck.fuel == 1.0 and fu.truck == null, "whoever works from a seat has no tank to fill")
		_end()
		return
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


## The city's own cars at every station: they turn in, fill up and leave, and go through nobody on the way.
##   --guests [--place=fuel_3] [--minutes=6]
func _guests() -> void:
	add_child(load("res://scenes/main.tscn").instantiate())
	await _until(func() -> bool: return is_instance_valid(Party.game) and Party.game.ready_, 60.0)
	game = Party.game
	GameState.trade = "signal"
	await game.begin("practice")
	game.crashes.by_chance = false
	var tr: Traffic = game.main.traffic
	for s: Premises.Place in game.main.premises.places.filter(func(p: Premises.Place) -> bool: return p.d.plan == FuelStation.PLAN):
		if GameState.args.get("place", s.id) != s.id:
			continue
		game.signals.clock = 17.0 * 3600.0
		await game.visit(s, false)
		var mine := func() -> Array: return FuelGuests.all.filter(func(x: FuelGuests) -> bool: return x.place == s)
		await _until(func() -> bool: return not mine.call().is_empty())
		var g: FuelGuests = mine.call()[0]
		game.truck.global_position = s.at(20.0, 0.0, 17.5)
		game.player.global_position = s.at(24.0, 0.1, 17.5)
		await get_tree().create_timer(0.5).timeout
		for n: Node in [game, tr, g, game.signals]:
			n.set_process(false)
		var before: Array = tr.obstacles.filter(func(o: Array) -> bool: return o.size() < 4)
		var seen := {}
		var done := 0
		var hits := 0
		var jumps := 0
		var worst := 0.0
		var edge := {}
		for i in int(float(GameState.args.get("minutes", 6)) * 60.0 / Traffic.STEP):
			if i % 60 == 0:
				await get_tree().physics_frame
			if i % 2 == 0:
				game.signals._process(Traffic.STEP * 2.0)
			tr.obstacles = before + FuelGuests.obstacles()
			tr._step()
			g._process(Traffic.STEP)
			for q: Dictionary in g.list:
				var c: Traffic.Car = q.car
				seen[c.uid] = c
				if q.stage == "edge":
					edge[c.uid] = float(edge.get(c.uid, 0.0)) + Traffic.STEP
			for id: int in seen:
				var c: Traffic.Car = seen[id]
				# As far as the end of the street it came back to: from there on it is one car among the others.
				if not tr.cars.has(c) or c.link.is_empty() and c.lane != g.lane or not c.link.is_empty() and int(c.link.node) != g._node:
					continue
				if c.old_pos.distance_to(c.pos) > c.v * Traffic.STEP * 1.6 + 0.12:
					jumps += 1
				for a: Traffic.Car in tr.cars:
					if a != c and _inside(a, c):
						hits += 1
						if hits < 4:
							print("  %s in %s: lane %d s %.1f v %.1f / way %s s %.1f v %.1f stage %s" % [a.kind, c.kind, a.lane, a.s, a.v, not c.link.is_empty(), c.s, c.v, g.list.filter(func(q: Dictionary) -> bool: return q.car == c).map(func(q: Dictionary) -> String: return q.stage)])
		for id: int in seen:
			if seen[id].link.is_empty():
				done += 1
			worst = maxf(worst, edge.get(id, 0.0))
		var took := Time.get_ticks_usec()
		for i in 1000:
			g._process(FuelGuests.LOOK)
		took = Time.get_ticks_usec() - took
		print("%s: lane %d, %d came, %d left, longest wait at the street %.0f s, %d touched, %d jumped, a look %.3f ms" % [s.d.name, g.lane, seen.size(), done, worst, hits, jumps, took / 1000000.0])
		if g.lane < 0:
			continue
		check(seen.size() >= 2, "%s: some come" % s.d.name)
		check(done >= 1, "%s: and leave" % s.d.name)
		check(hits == 0, "%s: nobody goes through anybody" % s.d.name)
		check(jumps == 0, "%s: nobody jumps" % s.d.name)
		check(worst < 120.0, "%s: nobody waits for ever to pull out" % s.d.name)
		for n: Node in [game, tr, g, game.signals]:
			n.set_process(true)
	_end()


## The second player of `_pair`: a connection that keeps where the host's cars are.
class Buyer:
	extends "res://scripts/tests/share_city_test.gd".Guest
	var cars := {}                   # uid: where

	func _take(kind: String, data: Variant) -> void:
		super(kind, data)
		if kind == "cars":
			var t := Traffic.new()
			var into := {}
			var b := StreamPeerBuffer.new()
			b.data_array = data
			b.seek(4)
			t.net = Party.game.main.traffic.net
			for i in b.get_u16():
				var at := b.get_position()
				var id := b.get_u32()
				b.seek(at + 9)
				into[id] = Vector3(b.get_float(), b.get_float(), b.get_float())
				b.seek(at + Wire.CAR)
			cars.merge(into, true)
			t.free()


## Two players at one station, the second only a connection: the host's cars at the pumps reach them, none drives
## into where they stand, what the host pays is the company's, and the host's truck is known to have moved.
## Everybody who can be called to a station gets there when they skip the drive, and stands on clear ground.
func _arrive() -> void:
	add_child(load("res://scenes/main.tscn").instantiate())
	await _until(func() -> bool: return is_instance_valid(Party.game) and Party.game.ready_, 60.0)
	game = Party.game
	for t: String in str(GameState.args.get("trade", "medic")).split(","):
		GameState.trade = t
		await game.begin("practice")
		game.crashes.by_chance = false
		check(game.crew != null and game.crew.mine(), "%s is at work" % t)
		for p: Premises.Place in game.main.premises.places:
			if p.d.plan != FuelStation.PLAN and not GameState.args.has("all") or t in ["fire", "engine"] and p.d.plan == "fire_station":
				continue
			var j := {}
			match t:
				"fire": j = (game.crew as FireTrade).make("detector_dusty", p)
				"engine": j = game.engine.make_at("false_alarm", p)
				_: j = {"kind": {"medic": "chest", "police": "burglary", "tow": "battery"}[t], "place": p, "at": p.gate(8.0), "spot": p.d.name, "info": {}}
			if j.is_empty():
				check(p.d.plan != FuelStation.PLAN, "%s: there is a job for them at %s" % [t, p.d.name])
				continue
			# A real call, taken: some of them move their mark once the building stands.
			var real: bool = t in ["medic", "fire", "engine"]
			if real:
				if t == "medic":
					j = game.crew.make("chest")
					j.merge({"where": "inside", "place": p, "at": p.gate(8.0), "spot": p.d.name}, true)
				game.crew.take(j)
			for i in 2:
				await game.crew.go_to(j)
				for k in 20:
					await get_tree().process_frame
			await get_tree().physics_frame
			var away: float = game.crew.far(j)
			var off := Vector2(game.truck.global_position.x - p.gate().x, game.truck.global_position.z - p.gate().z).length()
			check(away < (20.0 if real else 45.0), "%s: arrives at %s, %.0f m away" % [t, p.d.name, away])
			check(off < 60.0, "%s: the truck is at %s too, %.0f m from its gate" % [t, p.d.name, off])
			var b := BoxShape3D.new()
			b.size = Vector3(2.0, 1.2, 6.0)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = b
			q.collision_mask = 3
			var own: Array[RID] = [game.truck.get_rid()]
			for n in game.truck.find_children("*", "CollisionObject3D", true, false):
				own.append((n as CollisionObject3D).get_rid())
			# Cars that only drive by are not in the way.
			for c in game.main.traffic._boxes:
				own.append(c.get_rid())
			q.exclude = own
			q.transform = game.truck.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0))
			var hit := game.get_world_3d().direct_space_state.intersect_shape(q, 1)
			check(hit.is_empty(), "%s: stands clear at %s: %s" % [t, p.d.name, hit[0].collider if hit else ""])
			if GameState.args.has("show"):
				var at: Vector3 = game.truck.global_position - p.at(0, 0, 0)
				print("  %s at %s: %.0f m, truck %.0f m, on the plan %.1f %.1f, job %.0f m" % [t, p.d.name, away, off, at.x, at.z, game.player.global_position.distance_to(j.get("at", p.door()))])
			if real:
				game.crew.give_up()
	_end()


func _pair() -> void:
	add_child(load("res://scenes/main.tscn").instantiate())
	await _until(func() -> bool: return is_instance_valid(Party.game) and Party.game.ready_, 60.0)
	game = Party.game
	GameState.trade = "signal"
	await game.begin("practice")
	game.crashes.by_chance = false
	var fu := game.fueling
	fu.forced = true
	GameState.fuel = Fuel.REALISTIC
	game.signals.clock = 17.0 * 3600.0
	var s := fu.nearest()
	await game.visit(s, false)
	await _until(func() -> bool: return s.ready and FuelGuests.all.any(func(x: FuelGuests) -> bool: return x.place == s))
	var port := 25100 + OS.get_process_id() % 4000
	for i in 20:
		if Party.open(port):
			break
		port += 1
	check(Party.on and Party.host, "a company opens")
	var root := Node.new()
	root.name = "Elsewhere"
	get_tree().root.add_child(root)
	var api := SceneMultiplayer.new()
	get_tree().set_multiplayer(api, root.get_path())
	var buyer := Buyer.new()
	buyer.name = "Party"
	buyer.shown = Shown.new()
	buyer.shown.world = game.main.world
	root.add_child(buyer)
	buyer.add_child(buyer.shown)
	var peer := ENetMultiplayerPeer.new()
	peer.create_client("127.0.0.1", port, 4)
	api.multiplayer_peer = peer
	await _until(func() -> bool: return peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED)
	buyer.say("hello", {"version": Party._version(), "map": Party._map_mark(), "name": "Bo", "trade": ""})
	check(await _until(func() -> bool: return buyer.got.has("welcome")), "a second player is let in")
	# They have parked across one of the lanes between the pumps.
	var g: FuelGuests = FuelGuests.all.filter(func(x: FuelGuests) -> bool: return x.place == s)[0]
	var z := FuelStation.ISLANDS[1] + 2.1
	var stand := s.at(23.0, 0.0, z)
	var pose := func() -> void: buyer._quick.rpc_id(1, "pose", [stand + Vector3(0, 0, 0), 0.0, 0.0, false, false, Transform3D(Basis.looking_at(s.at(0, 0, z) - s.at(1, 0, z)), stand), "service", 0.0, false])
	for i in 10:
		pose.call()
		await get_tree().create_timer(0.1).timeout
	check(Party.obstacles().any(func(o: Array) -> bool: return (o[0] as Vector3).distance_to(stand) < 5.0), "the host sees where they are")
	var picked := {}
	for i in 60:
		var spot := g._free()
		if not spot.is_empty():
			picked[spot.z] = true
	check(not picked.is_empty() and not picked.has(z), "no car is sent where they stand: %s" % str(picked.keys()))
	# A car at a pump is where the host has it for them as well.
	for i in 40:
		if g.list.is_empty():
			g._seed(5.0)
	check(not g.list.is_empty(), "a car is at a pump")
	if not g.list.is_empty():
		var c: Traffic.Car = g.list[0].car
		g.list[0].until = 600.0
		check(await _until(func() -> bool:
			pose.call()
			return buyer.cars.has(c.uid) and (buyer.cars[c.uid] as Vector3).distance_to(c.pos) < 0.5, 10.0), "and the other sees it there")
		check(FuelGuests.taken(g.list[0].at, 1.0), "a truck is not put on top of it")
	var kind := fu.fuel.takes()
	fu.fuel.level = 0.4
	var near := fu.room(s)
	check(not near.is_empty(), "the host finds a pump that is free")
	if not near.is_empty():
		game.truck.put(near[0], near[1])
		await get_tree().physics_frame
		var good := FuelStation.pumps(s).filter(func(q: FuelStation.Pump) -> bool: return kind in q.kinds and fu.cannot(q, kind) == "")
		var money: float = game.work.money
		check(not good.is_empty() and fu.fill_now(good[0], kind) and game.work.money < money, "and fills up from the company's money")
	check(Party.who.size() >= 1 and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED, "nobody was dropped")
	Party.leave()
	_end()


## Two cars in the same place, whichever way they face: each a row of three circles, a little inside its own sides.
static func _inside(a: Traffic.Car, b: Traffic.Car) -> bool:
	if a.pos.distance_squared_to(b.pos) > 150.0 or absf(a.pos.y - b.pos.y) > 2.0:
		return false
	for i in [-0.34, 0.0, 0.34]:
		for j in [-0.34, 0.0, 0.34]:
			var d := a.pos + a.dir * a.length * float(i) - b.pos - b.dir * b.length * float(j)
			if Vector2(d.x, d.z).length() < 1.5:
				return true
	return false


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
