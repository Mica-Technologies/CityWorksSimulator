extends Node3D
## Tests of the snow and what is done about it, without a window:
##   godot --headless --path game res://scenes/plow_test.tscn -- --test
## Snow gathers and is packed, a blade moves it to the curb, salt melts it by the cold, drivers feel it, and route
## sheets come out in the right order. Then the truck works a street of the city by its sheet, lane by lane.

var fails := 0
var checks := 0
var net: Dictionary


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var map: Variant = Streets.read(str(Maps.here().dir))
	if not map is Dictionary:
		print("FAIL  the map can't be read. Build it first: see docs/maps.md")
		get_tree().quit(1)
		return
	net = map
	_storm()
	_blade()
	_salt()
	_ice()
	_drivers()
	_routes()
	_shift()
	_tables()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## A street of a class with two ways, straight enough and long enough.
func _a(cls: String, long := 120.0) -> int:
	for e in net.edges.size():
		if net.edges[e].cls == cls and float(net.edges[e].len) > long and net.edges[e].d != "rural":
			return e
	return -1


func _field(temp := 27.0) -> SnowField:
	var f := SnowField.new(net)
	f.temp = temp
	return f


## Lets so many hours of storm go by.
func _go(f: SnowField, h: float) -> void:
	for i in int(h * 60.0):
		f.step(60.0 / SnowField.PACE)


func _mean(t: SnowField.Street, a: PackedFloat32Array, k: int) -> float:
	var s := 0.0
	for i in t.n:
		s += a[i * t.m + k]
	return s / t.n


func _storm() -> void:
	var f := _field()
	f.fall = 1.0
	var t := f.street(_a("collector"))
	var lane := t.strips.find_custom(func(q: Array) -> bool: return q[2] == "lane")
	_go(f, 3.0)
	check(absf(f.fell - 3.0) < 0.05, "an inch an hour for three hours: %.2f" % f.fell)
	check(absf(_mean(t, t.loose, 0) - 3.0) < 0.1, "all of it lies where nobody drives: %.2f" % _mean(t, t.loose, 0))
	check(_mean(t, t.loose, lane) < 2.6 and _mean(t, t.pack, lane) > 0.1, "tires pack it in the lane: %.2f loose, %.2f packed" % [_mean(t, t.loose, lane), _mean(t, t.pack, lane)])
	# A street that is opened late is as deep as one that was watched all along.
	var u := f.street(_a("collector", 200.0))
	check(absf(_mean(u, u.loose, 0) - _mean(t, t.loose, 0)) < 0.1, "a street seen for the first time has the same snow")
	var w := _field(40.0)
	w.lay(1.0)
	var v := w.street(_a("local"))
	_go(w, 3.0)
	check(_mean(v, v.loose, 0) < 0.1, "at 40 degrees an inch is gone in three hours: %.2f" % _mean(v, v.loose, 0))


func _blade() -> void:
	var f := _field()
	f.lay(4.0)
	var t := f.street(_a("local"))
	var near := t.strips.find_custom(func(q: Array) -> bool: return q[2] == "lane" and q[3] == 0)
	var i := t.n / 2
	var had := t.loose[i * t.m + near]
	var moved := f.plow(t, i, -0.15, 3.15, 1)
	check(t.loose[i * t.m + near] < had * 0.15, "one pass cleans a lane: %.2f in left" % t.loose[i * t.m + near])
	check(moved > 0.2 and t.bank[1][i] > 0.05 and t.bank[0][i] == 0.0, "it lies at the right curb: %.2f moved, bank %.2f m high" % [moved, t.high(1, i)])
	check(t.loose[(i + 1) * t.m + near] > 3.9, "and only there")
	# On a wide road the first pass leaves a ridge in the next lane.
	var b := f.street(_a("major"))
	var j := b.n / 2
	var inner := b.strips.find_custom(func(q: Array) -> bool: return q[2] == "lane" and q[3] == 0 and q[4] == 0)
	var mid: float = (b.strips[inner][0] + b.strips[inner][1]) / 2.0
	f.plow(b, j, mid - 1.65, mid + 1.65, 1)
	check(b.loose[j * b.m + inner + 1] > 5.0 and b.bank[1][j] == 0.0, "the ridge is in the next lane: %.1f in" % b.loose[j * b.m + inner + 1])
	f.plow(b, j, mid + 3.5 - 1.65, mid + 3.5 + 1.65, 1)
	check(b.loose[j * b.m + inner + 1] < 1.0 and b.bank[1][j] > 0.1, "and the second pass takes it to the curb")
	f.plow(t, i, -3.15, 0.15, -1)
	check(t.bank[0][i] > 0.05, "the other way it goes to the other curb")
	for k in 6:
		t.loose[i * t.m + near] = 8.0
		f.plow(t, i, -0.15, 3.15, 1)
	check(t.high(1, i) > SnowField.BURIED, "a few storms bury a hydrant: %.2f m" % t.high(1, i))


func _salt() -> void:
	var left := []
	for temp: float in [30.0, 20.0, 5.0]:
		var f := _field(temp)
		f.lay(0.0, 0.0, 0.5)
		var t := f.street(_a("local"))
		var k := t.strips.find_custom(func(q: Array) -> bool: return q[2] == "lane" and q[3] == 0)
		for i in t.n:
			f.spread(t, i, 1.5, 1, 250.0)
		var at_once := _mean(t, t.pack, k)
		_go(f, 2.0)
		check(at_once > 0.45, "salt takes its time")
		left.append(_mean(t, t.pack, k))
	check(left[0] < 0.1, "near freezing it loosens half an inch of pack: %.2f" % left[0])
	check(left[0] < left[1] and left[1] < left[2], "the colder, the less it does: %s" % [left])
	check(left[2] > 0.3, "at 5 degrees it hardly works: %.2f" % left[2])
	# On loose snow it is nearly wasted.
	var f := _field(25.0)
	f.lay(4.0)
	var t := f.street(_a("local"))
	for i in t.n:
		f.spread(t, i, 1.5, 1, 300.0)
	_go(f, 2.0)
	check(_mean(t, t.loose, 2) > 2.5, "salt alone does not clear four inches: %.1f left" % _mean(t, t.loose, 2))
	# Brine first: less sticks.
	var pack := []
	for brine: bool in [false, true]:
		var g := _field(28.0)
		var s := g.street(_a("collector"))
		if brine:
			for i in s.n:
				g.spread(s, i, 1.6, 1, 92.0, 1.0, "brine")
		g.fall = 1.0
		_go(g, 2.0)
		pack.append(_mean(s, s.pack, s.strip(1.6)))
	check(pack[1] < pack[0] * 0.75, "brine before the storm keeps it from packing: %s" % [pack])
	var used := f.spread(t, 0, 1.5, 1, 400.0)
	check(absf(used - 400.0 * 5.0 / 1609.0) < 0.01, "400 pounds a mile is %.2f in five metres" % used)


func _ice() -> void:
	var f := _field(27.0)
	f.glaze = 0.5
	var t := f.street(_a("local"))
	_go(f, 1.0)
	check(_mean(t, t.ice, 1) > 0.4, "freezing rain glazes the road: %.2f" % _mean(t, t.ice, 1))
	f.glaze = 0.0
	for i in t.n:
		f.spread(t, i, 1.5, 2, 200.0)
	_go(f, 1.5)
	check(_mean(t, t.ice, 1) < 0.1, "200 pounds take it off: %.2f" % _mean(t, t.ice, 1))
	# Melt water with no salt left in it freezes.
	t.wet.fill(1.0)
	t.salt.fill(0.0)
	t.ice.fill(0.0)
	t.brine.fill(0.0)
	_go(f, 1.0)
	check(_mean(t, t.ice, 1) > 0.15, "and without salt it freezes again: %.2f" % _mean(t, t.ice, 1))


func _drivers() -> void:
	var dry := SnowField.grip(0, 0, 0)
	var snow := SnowField.grip(2.0, 0.2, 0)
	var ice := SnowField.grip(0, 0, 1.0)
	check(is_equal_approx(dry, 1.0) and snow < 0.55 and ice < 0.3, "grip: dry %.2f, snow %.2f, ice %.2f" % [dry, snow, ice])
	check(SnowField.grip(0, 0, 1.0, 0, 1.0) > ice + 0.15, "sand helps on ice")
	check(is_equal_approx(SnowField.pace(1.0, 0.0), 1.0) and SnowField.pace(ice, 0.0) < 0.75 and SnowField.pace(snow, 6.0) < SnowField.pace(snow, 1.0), "people slow down")
	check(SnowField.danger(ice, 0.07) > SnowField.danger(ice, 0.0) * 2.0 and SnowField.danger(1.0, 0.07) == 0.0, "a hill makes ice worse, and a bare one is fine")
	var f := _field()
	f.lay(3.0)
	var e := _a("collector")
	var id := f.lane_of(e, 0, 0)
	var before := f.lane_feel(id, 40.0)
	var t := f.street(e)
	check(f.lane_feel(id, 40.0).distance_to(before) < 0.05, "a street feels the same near and far")
	for i in t.n:
		f.plow(t, i, 0.0, 3.3, 1)
	var after := f.lane_feel(id, 40.0)
	var other := f.lane_feel(f.lane_of(e, 1, 0), 40.0)
	check(after.x > before.x + 0.1 and after.y > before.y + 0.2, "plowed, the lane is faster: %s, was %s" % [after, before])
	check(other.distance_to(before) < 0.05, "the other lane is as it was: %s" % other)
	var q := f.slides(e, 3600.0)
	check(q[0] < q[1] * 0.8 and q[1] > 0.0, "half plowed, fewer slide: %.2f of %.2f" % q)
	var bare := _field()
	check(bare.lane_feel(id, 40.0) == Vector2.ONE, "with no snow nothing changes")


func _routes() -> void:
	var yard: Dictionary = {}
	for p: Dictionary in net.premises:
		if p.id == "dpw":
			yard = p
	var home := Vector2(yard.origin[0], yard.origin[2])
	var worst := 0
	for seed_ in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_ * 7 + 1
		var f := _field()
		f.lay(3.0)
		var r := SnowRoute.new(f)
		check(r.plan_storm(int(yard.e), home, rng), "storm %d has a sheet" % seed_)
		var last := 0
		for s: Dictionary in r.streets:
			check(s.pri >= last, "storm %d is in order" % seed_)
			last = s.pri
		var kinds := [1, 2, 3].filter(func(n: int) -> bool: return r.streets.any(func(s: Dictionary) -> bool: return s.pri == n))
		check(kinds == [1, 2, 3], "storm %d has every priority: %s" % [seed_, kinds])
		check(r.miles() > 1.5 and r.miles() < 6.0, "storm %d is a shift's work: %.1f lane miles" % [seed_, r.miles()])
		var from := r.start(r.jobs[-1])
		check(r.next(from[0], from[1], "plow").pri == 1, "the emergency route comes first, wherever the truck is")
		for steep: bool in [false, true]:
			var one := SnowRoute.new(f)
			check(one.plan_street(home, rng, steep) and one.jobs.size() >= 2, "a %s to do" % ("hill" if steep else "street"))
			if steep:
				check(f.hill(one.jobs[0].e) >= SnowRoute.HILL, "and it is steep")
		worst = maxi(worst, r.jobs.size())
	print("  up to %d lanes on a sheet" % worst)


## The truck goes over a sheet as its driver would: next lane, along it, next.
func _shift() -> void:
	var w := Winter.new()
	add_child(w)
	w.set_process(false)
	w.field = _field()
	w.field.lay(3.0)
	w.on = true
	var truck := PlowTruck.new()
	add_child(truck)
	truck.set_physics_process(false)
	truck.set_process(false)
	truck.winter = w
	truck.hopper = 2000.0
	for k: String in ["blade", "spread"]:
		truck.push(k)
	check(truck.blade == "float" and truck.spreading, "blade down, spreader on")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var r := SnowRoute.new(w.field)
	var yard: Dictionary = net.premises.filter(func(p: Dictionary) -> bool: return p.id == "dpw")[0]
	r.plan_street(Vector2(yard.origin[0], yard.origin[2]), rng, false)
	var n := 0
	while n < 40:
		var j := r.next(truck.global_position, -truck.global_basis.z, "plow")
		if j.is_empty():
			break
		n += 1
		truck.speed = 11.0
		var s := -6.0
		while s < r.length(j) + 8.0:
			var q := r.along(j, maxf(0.0, s))
			truck.global_position = q[0] + q[1] * minf(0.0, s) + (q[1] * maxf(0.0, s - r.length(j)))
			truck.global_basis = Basis.looking_at(Vector3(q[1].x, 0, q[1].z))
			truck.work()
			s += 1.0
	var p := r.progress()
	print("  %d passes for %d lanes: %.0f%% plowed, %.0f%% treated, %.0f lb a mile, %.0f lb used" % [n, r.jobs.size(), p.plowed * 100.0, p.treated * 100.0, p.dose, truck.thrown])
	check(n <= r.jobs.size() + 1 and p.plowed > 0.9 and p.treated > 0.85, "every lane takes one pass")
	check(absf(p.dose - 200.0) < 40.0, "200 pounds a mile is what lies there: %.0f" % p.dose)
	check(absf((2000.0 - truck.hopper) - truck.thrown) < 1.0 and truck.thrown > 40.0, "and it came out of the hopper")
	truck.hopper = 1.0
	truck.global_position = r.along(r.jobs[0], 5.0)[0]
	truck.work()
	for i in 12:
		truck.global_position = r.along(r.jobs[0], 5.0 + i * 2.0)[0]
		truck.work()
	check(truck.hopper == 0.0 and not truck.spreading, "it runs out and stops")
	truck.queue_free()
	w.queue_free()


func _tables() -> void:
	var c := SnowCrew.new()
	for k: String in SnowCrew.KINDS:
		var q: Array = SnowCrew.KINDS[k]
		check(q.size() == 6 and q[1].size() >= 2 and q[2] > 5 and q[3] > 100 and q[4] < c.levels.size(), "%s is described" % k)
		check(SnowCrew.WINTERS.has(k), "%s has its weather" % k)
		for f: String in SnowCrew.FORMS.get(k, {}):
			var v: Array = SnowCrew.FORMS[k][f]
			var j := {"kind": k, "form": f}
			check(v.size() == 4 and v[1].size() >= 2, "%s, %s is described" % [k, f])
			check(c.which(SnowCrew.WINTERS, j) != k or c.which(SnowCrew.DIGS, j) != k, "%s, %s is another job, and not only other words" % [k, f])
	check(SnowCrew.DIGS.keys() == SnowCoach.PILES.keys(), "every place to dig is walked through")
	for l: String in SnowCoach.LESSONS:
		check(SnowCrew.KINDS.has(SnowCoach.LESSONS[l][2]), "lesson %s is a job there is" % l)
	var used := {}
	for k: Array in PlowTruck.KEYS:
		check(not used.has(k[0]), "%s has a key of its own" % k[1])
		used[k[0]] = true
	c.helper.free()
	c.free()
