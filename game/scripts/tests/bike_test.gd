extends Node3D
## Tests of the work bicycle, without a window:
##   godot --headless --path game res://scenes/bike_test.tscn -- --test
## With --racks: that there is room for a rack at the door of every shop.
## It goes as fast as legs make it, leans no further than it should, climbs a kerb and not a stair, stops at a wall,
## carries only what fits its bag, is seen by the detectors at a signal, and cars keep off it.

const STEP := 1.0 / 60.0

var fails := 0
var checks := 0
var bike := WorkBike.new()
var p := Player.new()
var dress := BaseDress.new()          # the shops look for it here


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	if GameState.args.has("racks"):
		await _racks()
		print("%d checks, %d failed" % [checks, fails])
		get_tree().quit(1 if fails > 0 else 0)
		return
	_pace()
	_turns()
	_tables()
	_bag()
	await _ground()
	await _streets()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## How fast it goes in the end.
func _after(v: float, push: float, hard: bool, brake: bool, slope: float, seconds: float) -> float:
	for i in int(seconds / STEP):
		v = WorkBike.pace(v, push, hard, brake, slope, STEP)
	return v


func _pace() -> void:
	var easy := _after(0.0, 1.0, false, false, 0.0, 40.0)
	var hard := _after(0.0, 1.0, true, false, 0.0, 40.0)
	var up := _after(0.0, 1.0, false, false, 0.06, 40.0)
	var steep := _after(0.0, 1.0, false, false, 0.2, 40.0)
	var down := _after(3.0, 0.0, false, false, -0.06, 60.0)
	print("  pedalling %.1f m/s, hard %.1f, up a hill %.1f, up a steep one %.1f, coasting down %.1f" % [easy, hard, up, steep, down])
	check(easy > 5.0 and easy < 7.5, "an easy pace: %.1f" % easy)
	check(hard > easy + 1.0 and hard < 10.5, "and a hard one: %.1f" % hard)
	check(up < easy * 0.75 and up > 1.5, "slower uphill: %.1f" % up)
	check(steep >= 1.0 and steep < up, "still going up a steep one: %.1f" % steep)
	check(down > 6.0 and down <= WorkBike.TOP, "faster downhill without pedalling: %.1f" % down)
	var v := 6.0
	var far := 0.0
	while v > 0.0 and far < 500.0:
		v = WorkBike.pace(v, 0.0, false, false, 0.0, STEP)
		far += v * STEP
	check(v == 0.0 and far > 40.0, "it coasts to a stop: %.0f m" % far)
	v = 6.0
	far = 0.0
	while v > 0.0:
		v = WorkBike.pace(v, 0.0, false, true, 0.0, STEP)
		far += v * STEP
	check(far > 1.5 and far < 5.0, "the hard brake stops it in %.1f m" % far)
	check(_after(0.0, 0.0, false, false, -0.1, 5.0) == 0.0, "it stands still on a hill with a foot down")
	check(is_equal_approx(_after(0.0, -1.0, false, false, 0.0, 4.0), -0.9), "and can be walked back")


func _turns() -> void:
	for v: float in [0.5, 2.0, 4.0, 6.0, 9.0, 13.0]:
		var most := WorkBike.most_steer(v)
		check(absf(WorkBike.lean_of(v, most)) <= WorkBike.LEAN + 0.01, "leans %.2f at %.1f m/s" % [WorkBike.lean_of(v, most), v])
		check(WorkBike.lean_of(v, most) < 0.0 and WorkBike.lean_of(v, -most) > 0.0, "into the turn at %.1f m/s" % v)
	check(WorkBike.WHEELS / tan(WorkBike.most_steer(1.5)) < 2.2, "it turns round in a lane at a walk")


func _tables() -> void:
	var all := {"signal": [Kit.PARTS, Jobs.all_kinds().keys()]}
	for c: Crew in [FireTrade.new(), PowerTrade.new(), WaterTrade.new(), PavingTrade.new(), Sanitation.new(), RoadCrew.new(), RadioTrade.new(), CellTrade.new()]:
		all[c.id] = [c.parts, c.kinds().keys()]
		c.free()
	# These three list their calls only once their part of the city is up.
	all.fire[1] = FireFaults.KINDS.keys()
	all.radio[1] = RadioTrade.KINDS.keys()
	all.cell[1] = CellTrade.KINDS.keys()
	var known := {}
	for t: String in all:
		known.merge(all[t][0])
		check(BikeBag.LIGHT.has(t), "%s says which calls can be ridden to" % t)
		for k: String in BikeBag.LIGHT.get(t, []):
			check(k in all[t][1] or k == "inspect", "%s has a call %s" % [t, k])
		var n := 0
		for k: String in BikeBag.USUAL.get(t, []):
			check(all[t][0].has(k), "%s has a part %s" % [t, k])
			n += BikeBag.size(k)
		check(n <= BikeBag.ROOM, "what is usual for %s fits: %d" % [t, n])
	for k: String in BikeBag.SIZES:
		check(known.has(k), "there is a part %s" % k)
	check(BikeBag.says("signal", "ls_open") == "Fine by bike" and BikeBag.says("signal", "pole") == "Needs the truck", "it says which calls need the truck")
	check(BikeBag.says("fire", "batteries", "van") == "Needs the van" and BikeBag.says("bus", "x") == "", "in the trade's own words, or not at all")


func _bag() -> void:
	Kit.reset()
	var full := Kit.stock.duplicate()
	BikeBag.usual("signal")
	check(BikeBag.used() == BikeBag.ROOM and BikeBag.has("load_switch"), "the usual is packed: %d" % BikeBag.used())
	check(int(Kit.stock.load_switch) == int(full.load_switch) - 2, "out of the truck's stock")
	check(BikeBag.kept() == full, "and what is saved still counts it")
	BikeBag.usual("signal")
	check(BikeBag.used() == BikeBag.ROOM, "packing twice adds nothing")
	check(not BikeBag.pack("flasher"), "no more goes in when it is full")
	check(BikeBag.take(0) and Kit.has("load_switch"), "a part comes out into the hands")
	Kit.draw("load_switch")
	check(Kit.take_out("load_switch", {"dead": true}) and BikeBag.clear_hands() == "" and Kit.carried.is_empty(), "the old one rides home in the bag")
	check(int(BikeBag.kept().load_switch) == int(full.load_switch) - 1, "and does not count as stock")
	Kit.load_up("controller")
	check(BikeBag.clear_hands() != "" and Kit.has("controller"), "nobody rides with a controller under their arm")
	BikeBag.items.clear()
	Kit.carried.clear()
	Kit.load_up("splice")
	Kit.load_up("det_camera")
	check(BikeBag.clear_hands() != "" and Kit.carried.size() == 2 and BikeBag.items.is_empty(), "and then nothing has moved")
	check(not BikeBag.pack("det_camera") and not BikeBag.pack("led_red_ball"), "big parts do not fit")
	Kit.reset()
	check(BikeBag.items.is_empty(), "a new day starts with an empty bag")


# ---------------------------------------------------------------- on the ground

func _box(size: Vector3, at: Vector3, tilt := 0.0, layer := 1) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	b.position = at
	b.rotation.x = tilt
	add_child(b)


func _floor(q: Vector3, y := 0.0, top := 300.0) -> float:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, top, q.z), Vector3(q.x, -60, q.z), 1))
	return hit.position.y if not hit.is_empty() else y


## Rides so long from a place, to the north, and says where it ends.
func _ride(at: Vector3, seconds: float, push := 1.0, turn := 0.0, hard := false) -> Vector3:
	bike.put(at, Vector3.FORWARD)
	for i in int(seconds / STEP):
		await get_tree().physics_frame
		bike.drive(STEP, push, turn, false, hard)
		if bike.rider == null and p.is_inside_tree() and p._stun > 0.0:
			break
	return bike.global_position


func _ground() -> void:
	_box(Vector3(400, 1, 400), Vector3(0, -0.5, 0))
	_box(Vector3(6, 3, 0.4), Vector3(0, 1.5, -20), 0.0, 2)          # a wall
	_box(Vector3(6, 0.15, 60), Vector3(20, 0.075, -40))              # a kerb and its sidewalk
	for i in 12:
		_box(Vector3(6, 0.17 * (i + 1), 0.28), Vector3(40, 0.085 * (i + 1), -10.0 - i * 0.28))      # stairs
	_box(Vector3(8, 1, 80), Vector3(60, 1.0, -48), 0.06)             # a hill
	bike.floor_at = _floor
	add_child(bike)
	add_child(p)
	bike.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	p.global_position = Vector3(1.5, 0.1, 0)
	bike.put(Vector3.ZERO, Vector3.FORWARD)
	check(not bike.stowed and bike.visible and p.bike == null, "it stands there")
	bike.get_on(p)
	check(p.bike == bike and bike.rider == p, "the player gets on")
	var end := await _ride(Vector3(0, 0, 0), 3.0)
	check(end.z < -5.0 and absf(end.x) < 0.05 and absf(end.y) < 0.02, "it rides straight ahead: %s" % end)
	check(bike.eyes(0.0, 0.0).origin.y > 1.5, "the eyes are over the bars")
	bike.get_off()
	check(bike.rider == p, "nobody steps off at speed")
	end = await _ride(Vector3(-40, 0, 0), 4.0, 0.7, 1.0)
	check(bike._yaw > 0.8 and end.x < -41.0, "it turns left: %.2f, %s" % [bike._yaw, end])
	end = await _ride(Vector3(20, 0, 0), 5.0)
	check(end.z < -10.5 and absf(end.y - 0.15) < 0.03, "up a kerb: %s" % end)
	end = await _ride(Vector3(40, 0, -6.0), 4.0, 0.4)
	check(end.z > -10.6 and end.y < 0.2, "not up the stairs: %s" % end)
	end = await _ride(Vector3(60, 0, 0), 12.0)
	check(end.z < -20.0 and end.y > 0.5, "up a hill: %s" % end)
	# Into the wall at a walk, then at speed.
	if bike.rider == null:
		p._stun = 0.0
		bike.get_on(p)
	end = await _ride(Vector3(0, 0, -16.5), 3.0, 0.15)
	check(end.z > -19.3 and bike.rider == p, "a wall stops it, and at a walk the rider stays on: %s" % end)
	end = await _ride(Vector3(0, 0, 10), 8.0, 1.0, 0.0, true)
	check(end.z > -19.4 and bike.rider == null and p.bike == null and p._stun > 0.0, "at speed the rider comes off: %s" % end)
	check(p.global_position.distance_to(bike.global_position) < 1.6 and p.global_position.z > -19.8 and p.collision_layer == 4, "beside it, and on this side of the wall")
	var stood := bike.global_transform
	for i in 30:
		await get_tree().physics_frame
	check(bike.global_transform.is_equal_approx(stood), "it stays where it is left")
	# Somebody else's, as their game tells of it.
	var m := MateBike.of(7)
	add_child(m)
	m.pose([Transform3D(Basis.IDENTITY, Vector3(5, 0, 5)), true, 4.0, 0.1, -0.2])
	for i in 5:
		await get_tree().process_frame
	check(m.visible and m.riding and m._up.visible and m._up.who != null and m.global_position.distance_to(Vector3(5, 0, 5)) < 0.1, "another player is seen riding")
	m.pose([Transform3D(Basis.IDENTITY, Vector3(5, 0, 4)), false, 0.0, 0.0, 0.0])
	check(not m.riding and not m._up.visible and m._left.visible, "and their bicycle on its stand")
	m.pose([])
	check(not m.visible, "or not at all")
	m.queue_free()
	# A car.
	var c := Traffic.Car.new()
	c.length = 4.8
	c.dir = Vector3.RIGHT
	c.v = 8.0
	c.pos = bike.global_position + Vector3(-2.0, 0, 0)
	check(bike.hit_by(c), "a car on top of it is a hit")
	c.pos = bike.global_position + Vector3(0, 0, 3.0)
	check(not bike.hit_by(c), "one that goes by is not")
	c.pos = bike.global_position
	c.v = 0.0
	check(not bike.hit_by(c), "and nor is one that stands")


# ---------------------------------------------------------------- in the streets

func _streets() -> void:
	var map := Maps.find(GameState.map_id)
	var net: Dictionary = Streets.read(map.dir)
	var signals := Signals.new()
	add_child(signals)
	signals.setup(net, 36000.0)
	signals.set_process(false)
	var tr := Traffic.new()
	add_child(tr)
	tr.setup(net, signals)
	tr.set_process(false)
	var me := Cyclists.Rider.new()
	tr.riders.guests.append(me)
	# Stopped at the line of every bicycle lane and path that ends at a signal.
	var asked := 0
	var longer := 0
	var ways := 0
	var lanes := 0
	var by_lane := 0
	for s in signals.corners:
		for leg: Dictionary in net.nodes[int(s.d.node)].legs:
			var t := tr.riders.track(int(leg.e) * 2 + 1 - int(leg.end))
			if t == null or t.kind == "" or t.site != s or t.cross >= 0 or t.ap.is_empty():
				continue
			ways += 1
			var ph := int(t.ap.phase)
			s.ctl.call[ph] = 0
			s.ctl.bike_call[ph] = 0
			var f := (t.pts[-1] - t.pts[-2]).normalized()
			Bikes._follow(me, t.pts[-1] - f * 1.6, f, 4.0, STEP)
			check(not Bikes.wait_at(me, [s], tr.riders) and s.ctl.call[ph] == 0, "%s: nobody is called for in passing" % s.d.name)
			Bikes._follow(me, t.pts[-1] - f * 1.6, f, 0.0, STEP)
			asked += int(Bikes.wait_at(me, [s], tr.riders) and s.ctl.call[ph] == 1)
			longer += int(s.ctl.bike_call[ph] == 1)
		# And in the middle of an ordinary lane.
		for ap: Dictionary in s.approaches:
			for l: Dictionary in ap.lanes:
				lanes += 1
				var h := Vector3(ap.heading[0], 0, ap.heading[1])
				var ph := int(l.phase)
				s.ctl.call[ph] = 0
				Bikes._follow(me, Vector3(ap.stop[0], ap.stop[1], ap.stop[2]) + Vector3(-h.z, 0, h.x) * float(l.o) - h * 1.5, h, 0.0, STEP)
				by_lane += int(Bikes.wait_at(me, [s], tr.riders) and s.ctl.call[ph] == 1)
	print("  %d of %d bicycle ways ask for a green, %d for the longer one; %d of %d lanes" % [asked, ways, longer, by_lane, lanes])
	check(ways > 20 and asked == ways and longer > 0, "the detectors see a rider at the line")
	check(by_lane > lanes * 0.97, "and in the lanes of the cars")
	_loops(signals, tr, me)
	# Riding slowly in front of cars, standing in their lane, and over a junction: nobody drives through it.
	var hits := 0
	var near := 0
	for id: int in [117, 20, 119, 40]:
		var s: SignalSite = signals.corners[id]
		tr.focus = s.at
		# Awake without being drawn: there is nobody to see them.
		signals.awake.clear()
		for q in signals.corners:
			q.awake = q.at.distance_to(s.at) < 500.0
			if q.awake:
				signals.awake.append(q)
		tr.hour = 17.0
		tr.clear()
		tr.riders.guests.clear()
		tr._find_near()
		tr.populate()
		tr.riders.guests.append(me)
		for round_ in 3:
			var l: Traffic.Lane = null
			for q: Dictionary in s.approaches[round_ % s.approaches.size()].lanes:
				l = tr.lane(int(q.id))
			var at := maxf(2.0, l.length - 70.0)
			var pace: float = [3.5, 0.0, 5.0][round_]
			for c in tr.cars.duplicate():
				# Nor in the lane that runs into this one there, where it would stand on top of them.
				if c.lane == l.id and absf(c.s - at) < 14.0 + c.v * 2.0 or c.pos.distance_to(Traffic.point(l.pts, l.cum, at)) < 10.0 + c.v * 2.0:
					tr._remove(tr.cars.find(c))
			for i in 15 * 40:
				# To the right of the lane's middle, and on over the junction the same way.
				var q := Traffic.along(l.pts, l.cum, minf(at, l.length - 0.1))
				var f: Vector3 = q[1]
				var pos: Vector3 = q[0] + f * maxf(0.0, at - l.length) + Vector3(-f.z, 0, f.x) * 0.5
				var wait := at < l.length and at > l.length - 2.0 and s.aspect(l.ap, l.is_left) not in ["G", "GA"]
				# A rider stops behind a car that is in the way: only what the cars do is looked at here.
				for c in tr.cars:
					var to := c.pos - pos
					var ahead := to.dot(f)
					if ahead > 0.0 and ahead < c.length * 0.5 + 2.0 and absf(to.dot(Vector3(-f.z, 0, f.x))) < 1.6 and absf(to.y) < 3.0:
						wait = true
				var v := 0.0 if wait else pace
				at += v * Traffic.STEP
				if at > l.length + 40.0:
					break
				Bikes._follow(me, pos, f, v, Traffic.STEP)
				if i % 3 == 0:
					Bikes.wait_at(me, [s], tr.riders)
				tr._step()
				if i % 3 < 2:
					signals.step()
				for c in tr.cars:
					var to := pos - c.pos
					if to.length() < 9.0:
						near += 1
					if c.v > 1.2 and absf(to.dot(c.dir)) < c.length * 0.5 + 0.5 and absf(to.dot(Vector3(-c.dir.z, 0, c.dir.x))) < 1.1:
						hits += 1
						if hits < 6:
							print("    hit at %s: round %d, rider %.1f of %.1f v %.1f, car %s v %.1f in %s, going %.2f" % [s.d.name, round_, at, l.length, v, c.kind, c.v, "a turn " + str(c.link.mv) if not c.link.is_empty() else "lane", c.dir.dot(f)])
						break
	print("  %d car-moments near, %d hits" % [near, hits])
	check(near > 100 and hits == 0, "cars keep off a player's bicycle: %d hits" % hits)


## Over a loop in the road the rider is there, and beside it not.
func _loops(signals: Signals, tr: Traffic, me: Cyclists.Rider) -> void:
	var n := 0
	var seen := 0
	for s in signals.corners.slice(0, 60):
		for d: Dictionary in s.ctl.detectors:
			var l := tr.lane(d.lane)
			var a: float = l.length + d.at
			if a < 0.0 or a + d.len > l.length + 3.0 or l.length < 30.0:
				continue
			n += 1
			var q := Traffic.along(l.pts, l.cum, clampf(a + d.len * 0.5, 0.0, l.length))
			Bikes._follow(me, q[0], q[1], 3.0, STEP)
			tr._sense(s)
			var on: bool = d.seen
			Bikes._follow(me, q[0] + Vector3(-q[1].z, 0, q[1].x) * 7.0, q[1], 3.0, STEP)
			tr._sense(s)
			seen += int(on and not d.seen)
	print("  %d of %d detectors see it go over" % [seen, n])
	check(n > 100 and seen > n * 0.9, "detectors in the lanes see it")


# ---------------------------------------------------------------- at the shops

func _racks() -> void:
	# The dispatchers' screens want a whole game to show.
	get_tree().node_added.connect(func(n: Node) -> void:
		if n is DispatchScreens:
			n.visible = false)
	var world := World.new()
	add_child(world)
	world.setup(Maps.find(GameState.map_id))
	var places := Premises.new()
	places.sky = SkyDome.new()
	add_child(places.sky)
	places.dress = dress
	add_child(dress)
	add_child(places)
	places.setup(world.net.get("premises", []))
	var homes := ["signals"]
	for c: Crew in [FireTrade.new(), PowerTrade.new(), WaterTrade.new(), PavingTrade.new(), Sanitation.new(), RoadCrew.new(), RadioTrade.new(), CellTrade.new(), SnowCrew.new(), SweepCrew.new(), EngineCompany.new(), TowTrade.new(), ZoneCrew.new()]:
		if c.home not in homes:
			homes.append(c.home)
		c.free()
	for id: String in homes:
		var q := places.find(id)
		check(q != null, "there is a shop %s" % id)
		if q == null:
			continue
		world.focus = q.gate()
		places.focus = q.gate()
		var t := Time.get_ticks_msec()
		while not (q.ready and world.settled()) and Time.get_ticks_msec() - t < 40000:
			await get_tree().process_frame
		for i in 5:
			await get_tree().physics_frame
		check(q.ready, "%s is up" % id)
		if not q.ready:
			continue
		var r := Bikes.room(q, world)
		var door := q.door()
		print("  %s: rack %.1f m from the door, %s, facing %s, room %s" % [id, r[0].distance_to(door), (r[0] - door).snapped(Vector3.ONE * 0.1), r[1], r[2]])
		check(r[2] and r[0].distance_to(door) < 14.0, "%s has room for a rack by its door" % id)
