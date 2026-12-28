extends Node3D
## Tests of street sweeping, without a window:
##   godot --headless --path game res://scenes/sweep_test.tscn -- --test
## Dirt lies along the curbs of the map, brooms, head, fan, water and speed each do their part, and the line round a parked
## car keeps clear of it. Then the truck sweeps whole streets of the city by their sheet, side by side.

var fails := 0
var checks := 0
var net: Dictionary
var index: SnowField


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
	index = SnowField.new(net)
	_dirt()
	_brooms()
	_line()
	_racks()
	_vac()
	_small()
	_plans()
	_shift()
	_signs()
	_kept()
	_tables()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## A street of a class with two ways, long enough.
func _a(cls: String, long := 120.0) -> int:
	for e in net.edges.size():
		if net.edges[e].cls == cls and float(net.edges[e].len) > long and net.edges[e].d != "rural" and index.lane_of(e, 0, 0) >= 0 and index.lane_of(e, 1, 0) >= 0:
			return e
	return -1


func _dirt() -> void:
	var f := DirtField.new(index)
	for kind: String in DirtField.KINDS:
		var c := f.lay(_a("local"), 0, kind)
		var all := f.left_on(c)
		var each := all / (c.s1 - c.s0)
		check(absf(each / float(DirtField.KINDS[kind].m3) - 1.0) < 0.15, "%s: %.4f m3 a metre lie there" % [kind, each])
		check(f.share(c) == 0.0, "%s: none of it is swept" % kind)
		var gutter := 0
		var outer := 0
		for i in c.n:
			gutter += c.cells[i * DirtField.M * 2]
			outer += c.cells[(i * DirtField.M + 3) * 2]
		check(gutter > outer * 2, "%s: most of it is in the gutter" % kind)
	for side in 2:
		var c := f.lay(_a("core"), side, "street")
		var s := (c.s0 + c.s1) / 2.0
		for x: float in [0.0, 1.6, 2.8]:
			var q := f.find(f.place(c, s, x))
			check(not q.is_empty() and q[0] == c and absf(q[1] - s) < 0.6 and absf(q[2] - x) < 0.1, "a place %.1f m from the curb is found again: %s" % [x, q])
	check(f.find(Vector2(9000, 9000)).is_empty(), "there is nothing out in the woods")


func _brooms() -> void:
	var f := DirtField.new(index)
	var e := _a("local")
	var run := func(speed: float, set_: Array, x := 1.6) -> SweeperTruck:
		f.curbs.clear()
		f._last = Vector2i(-1, 0)
		f.lay(e, 0, "street")
		return _drive(f, {"e": e, "side": 0, "name": ""}, speed, set_, x)
	var all := ["brooms", "head", "fan", "water"]
	var c := func() -> DirtField.Curb: return f.curbs[Vector2i(e, 0)]
	var y: SweeperTruck = run.call(4.0, all)
	var good := f.share(c.call())
	check(good > 0.93, "one pass at 9 mph cleans it: %.2f" % good)
	check(y.picked > 0.2 and absf(y.load_ - y.picked) < 0.001 and y.tank < SweeperTruck.TANK - 10.0, "it is in the hopper, and water is used: %.2f m3, %.0f gallons left" % [y.picked, y.tank])
	check(absf(y.swept - (c.call().s1 - c.call().s0)) < 12.0, "%.0f m of curb" % y.swept)
	check(y.dusty == 0.0 and y.trail == 0.0 and y.against == 0.0, "nothing to say about how")
	y.free()
	y = run.call(9.0, all)
	check(f.share(c.call()) < good - 0.3 and y.trail > 60.0, "at 20 mph it leaves a trail: %.2f" % f.share(c.call()))
	y.free()
	y = run.call(4.0, ["brooms", "head", "water"])
	check(f.share(c.call()) < 0.25, "without the fan little is picked up: %.2f" % f.share(c.call()))
	y.free()
	y = run.call(4.0, ["head", "fan", "water"])
	var no_broom := f.share(c.call())
	check(no_broom < 0.75 and no_broom > 0.3 and c.call().cells[c.call().n / 2 * DirtField.M * 2] > 80, "without the broom the gutter stays full: %.2f" % no_broom)
	y.free()
	y = run.call(4.0, ["brooms", "head", "fan"])
	check(f.share(c.call()) > 0.9 and y.dusty > 60.0, "without water it is clean, and dusty: %.0f m" % y.dusty)
	y.free()
	y = run.call(4.0, all, 2.6)
	check(f.share(c.call()) < 0.75, "a yard too far out it misses the gutter: %.2f" % f.share(c.call()))
	y.free()
	y = run.call(4.0, [])
	check(f.share(c.call()) == 0.0 and y.picked == 0.0, "driving by does nothing")
	y.free()
	# A full hopper takes no more.
	f.curbs.clear()
	f.lay(e, 0, "leaves")
	y = _truck(f, all)
	y.load_ = SweeperTruck.HOPPER - 0.1
	var told := [0]
	y.full.connect(func() -> void: told[0] += 1)
	_along(y, f, {"e": e, "side": 0, "name": ""}, 4.0, 1.6)
	check(y.load_ <= SweeperTruck.HOPPER and told[0] >= 1 and f.share(c.call()) < 0.5, "a full hopper takes no more: %.2f" % f.share(c.call()))
	y.free()
	# The road is wet behind it, and dries.
	check(c.call().damp, "the road is wet behind it")
	for i in 60:
		f.dry(c.call(), 7)
	check(not c.call().damp, "and dries")


func _truck(f: DirtField, set_: Array) -> SweeperTruck:
	var y := SweeperTruck.new()
	add_child(y)
	y.set_physics_process(false)
	y.set_process(false)
	y.dirt = f
	for k: String in set_:
		y.push(k)
	return y


func _drive(f: DirtField, j: Dictionary, speed: float, set_: Array, x: float) -> SweeperTruck:
	var y := _truck(f, set_)
	_along(y, f, j, speed, x)
	return y


## Along one side from before its start to past its end, so far from the curb, or on the line of the route.
func _along(y: SweeperTruck, f: DirtField, j: Dictionary, speed: float, x := -1.0) -> void:
	var r := SweepRoute.new(f)
	y.speed = speed
	y._last = Vector3.INF
	var l := r.length(j)
	var s := -8.0
	while s < l + 8.0:
		var q := r.along(j, s)
		var right := Vector3(-q[1].z, 0, q[1].x)
		y.global_position = q[0] - right * (x - DirtField.BASE if x > 0.0 else 0.0)
		y.global_basis = Basis.looking_at(q[1])
		y.work()
		s += speed / 15.0


## Round a parked car the truck keeps clear of it, and comes back to the curb.
func _line() -> void:
	var f := DirtField.new(index)
	var e := _a("side")
	var t := index.street(e)
	var mid := (t.s0 + t.s1) / 2.0
	for side in 2:
		var c := f.lay(e, side, "street", PackedFloat32Array([mid]))
		var r := SweepRoute.new(f)
		var j := {"e": e, "side": side, "name": ""}
		var near := 1e9
		var steep := 0.0
		var was: Vector3 = r.along(j, 0.0)[1]
		var car := f.place(c, mid, 1.2)
		var way: Vector2 = TrashRoute.on(net.edges[e], mid)[1]
		for i in int(r.length(j) * 2.0):
			var q := r.along(j, i * 0.5)
			steep = maxf(steep, was.angle_to(q[1]))
			was = q[1]
			# The corners of the truck and the reach of its broom, against the car as a box.
			for p: Vector2 in [Vector2(-4.1, 1.16), Vector2(-0.37, SweeperTruck.ARM), Vector2(3.1, 1.16), Vector2(1.4, 1.16)]:
				var at: Vector3 = q[0] - q[1] * p.x + Vector3(-q[1].z, 0, q[1].x) * p.y
				var d := Vector2(at.x, at.z) - car
				var a := absf(d.dot(way)) - 2.4
				var b := absf(d.dot(Vector2(-way.y, way.x))) - 0.95
				near = minf(near, Vector2(maxf(a, 0.0), maxf(b, 0.0)).length() if a > 0.0 or b > 0.0 else -minf(-a, -b))
		check(near > 0.10, "side %d: the truck passes the car %.2f m off" % [side, near])
		check(steep < 0.12, "side %d: and never turns hard: %.2f" % [side, steep])
		check(absf(DirtField.off(c, mid + 20.0) - DirtField.BASE) < 0.01 and c.free.count(1) > 6 and c.free.count(1) < 16, "side %d: then it is back at the curb: %d cells left out" % [side, c.free.count(1)])


func _home() -> Vector2:
	var yard: Dictionary = net.premises.filter(func(p: Dictionary) -> bool: return p.id == "dpw")[0]
	return Vector2(yard.origin[0], yard.origin[2])


## Whoever stands beside the truck, on the street or up on a curb, points at each tool without another one in the way.
func _racks() -> void:
	for hooks: Dictionary in [StormWork.RACK, VacTruck.HOOKS]:
		_rack(hooks)


func _rack(hooks: Dictionary) -> void:
	for k: String in hooks:
		var at: Vector3 = hooks[k][0]
		for eye: float in [1.3, 1.5, 1.7, 1.9]:
			for off: float in [-0.6, 0.0, 0.6]:
				var from := Vector3(2.5, eye, at.z + off)
				for o: String in hooks:
					if o != k:
						var big: Vector3 = hooks[o][1]
						check(AABB(hooks[o][0] - big / 2.0, big).intersects_segment(from, at) == null, "the %s is not behind the %s for an eye at %.1f m" % [k, o, eye])


## The small sweeper by itself, what it is counted at, and one job of each of its kinds: the curb is where the lane for
## bicycles ends, a plaza is swept row by row, and each is clean after one pass a side.
func _small() -> void:
	var tris := func(m: Mesh) -> int:
		var n := 0
		for s in m.get_surface_count():
			var a := m.surface_get_arrays(s)
			n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
		return n
	var y := CompactTruck.new()
	add_child(y)
	y.set_physics_process(false)
	y.set_process(false)
	var sum := 0
	var many := 0
	var widest := 0.0
	for q: MeshInstance3D in y.find_children("*", "MeshInstance3D", true, false):
		if q.mesh and q.visibility_range_begin <= 0.0 and q != y._shade:
			sum += tris.call(q.mesh)
			many += 1
			var b := y.global_transform.affine_inverse() * q.global_transform * q.get_aabb()
			widest = maxf(widest, maxf(absf(b.position.x), absf(b.end.x)))
	var far: int = tris.call(CompactBody.far())
	print("  small sweeper: %d triangles in %d meshes, %d from far away, %.2f m to its widest" % [sum, many, far, widest])
	check(sum <= 90000 and many <= 60 and far < 1000, "it keeps to the standard: %d in %d, %d" % [sum, many, far])
	check(y.cask == CompactTruck.DRUM and y.room == CompactTruck.BIN and y.hooks().is_empty(), "it holds what a small one holds")
	for d in 2:
		check(CompactBody.SEAT.eye.y < CompactBody.ROOF - 0.25, "the driver's head is under the roof")
	for q: MeshInstance3D in y._wheels.map(func(w: Node3D) -> Node: return w.get_child(0)):
		var b := y.global_transform.affine_inverse() * q.global_transform * q.get_aabb()
		check(absf(b.position.y) < 0.02 and absf(b.end.x) < 0.66 and absf(b.position.x) < 0.66, "a wheel stands on the road, under the truck: %s" % b)
	y.free()
	var f := DirtField.new(index)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var seen := {}
	for n in 24:
		var l := SweepRoute.plan_lanes(index, _home(), rng, 300.0)
		check(not l.is_empty(), "there is a lane for bicycles to sweep")
		for e: int in l:
			seen[net.edges[e].bike.k] = e
	# Not every city has lanes behind posts.
	var posts: bool = net.edges.any(func(d: Dictionary) -> bool: return SweepRoute._posts(d))
	check(seen.has("protected") == posts and seen.keys().any(func(q: String) -> bool: return q != "protected"), "some behind posts where there are any, some not: %s" % [seen.keys()])
	for k: String in seen:
		_pass(f, seen[k], "grit", k)
		var c: DirtField.Curb = f.curbs[Vector2i(seen[k], 0)]
		var rider := Streets.bike(net, seen[k], 0)
		var p := rider[rider.size() / 2]
		var q := f.find(Vector2(p.x, p.z))
		check(not q.is_empty() and absf(q[2] - float(DirtField.LANES[k])) < 0.1, "%s: riders keep to the middle of what is swept: %s" % [k, q.slice(1)])
		check(c.base + CompactBody.W < float({"lane": 1.6, "buffered": 1.6, "protected": 1.8}[k]) and c.base - CompactBody.W > 0.2, "%s: the truck has room in it" % k)
	var plaza := SweepRoute.plan_plaza(net, rng)
	check(plaza.size() >= 2 and plaza.size() < 64, "the city has a plaza of %d rows" % plaza.size())
	for e: int in plaza:
		_pass(f, e, "party", "plaza")
	check(f.edge(net.edges.size() + net.premises.size() * 64 + 3).is_empty(), "and no rows where there is no plaza")
	if plaza.size() >= 2:
		var a := f.edge(plaza[0])
		var b := f.edge(plaza[1])
		check(absf(Vector2(a.pts[0], a.pts[1]).distance_to(Vector2(b.pts[0], b.pts[1])) - DirtField.ROW * 2.0) < 0.01, "its rows lie side by side")
	# The big sweeper never goes behind posts.
	for n in 60:
		for e: int in SweepRoute.plan(index, _home(), rng, [["side", "core"]], 330.0):
			check(not SweepRoute._posts(net.edges[e]), "a truck is not sent behind posts")
	# An alley, as a map with alleys has them: one street is made one for the time.
	var e := _a("local")
	var was: Dictionary = net.edges[e]
	net.edges[e] = was.merged({"cls": "alley", "name": ""}, true)
	var g := DirtField.new(SnowField.new(net))
	check(g.called(e).begins_with("the alley off "), "an alley is called %s" % g.called(e))
	_pass(g, e, "alley", "alley")
	net.edges[e] = was


## Both sides of a street or a row, once each.
func _pass(f: DirtField, e: int, what: String, name_: String) -> void:
	for side in 2:
		f.lay(e, side, what)
	for side in 2:
		var y := CompactTruck.new()
		add_child(y)
		y.set_physics_process(false)
		y.set_process(false)
		y.dirt = f
		for k: String in ["brooms", "head", "fan", "water"]:
			y.push(k)
		_along(y, f, {"e": e, "side": side, "name": ""}, 3.2)
		var c: DirtField.Curb = f.curbs[Vector2i(e, side)]
		check(f.share(c) > 0.93, "%s, side %d: one pass cleans it: %.2f" % [name_, side, f.share(c)])
		check(y.against == 0.0 and y.trail == 0.0, "%s, side %d: nothing to say about how: %.0f, %.0f" % [name_, side, y.against, y.trail])
		y.free()


## The vacuum truck by itself: what it weighs on a computer, how its boom goes, and that it only moves with everything in.
func _vac() -> void:
	var y := VacTruck.new()
	y.set_physics_process(false)
	add_child(y)
	y.set_process(false)
	var tris := 0
	var meshes := 0
	for n: MeshInstance3D in y.find_children("*", "MeshInstance3D", true, false):
		if n.mesh and n.visibility_range_begin <= 0.0 and n != y._shade:
			meshes += 1
			for i in n.mesh.get_surface_count():
				var a := n.mesh.surface_get_arrays(i)
				tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	print("  vacuum truck: %d triangles in %d meshes, %d from far away (the sweeper %d)" % [tris, meshes, VacBody.far().surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3, SweepBody.far().surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3])
	check(tris < 90000 and meshes <= 60, "the vacuum truck keeps to what a vehicle may cost: %d triangles, %d meshes" % [tris, meshes])
	check(VacBody.far().surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3 < 1000 and SweepBody.far().surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3 < 1000, "and is plain from far away, as the sweeper is: %d" % (VacBody.far().surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3))
	check(y.rested() and y.stowed() and y.tank == VacTruck.CLEAN, "it comes out with the boom in its rest and full of water")
	# Whoever holds the tube stands ahead at the curb, behind it, or on the other side of the street.
	for at: Vector3 in [Vector3(1.6, 1.4, -7.2), Vector3(3.5, 1.4, 1.0), Vector3(1.8, 1.4, 6.0), Vector3(-3.0, 1.4, -6.0)]:
		y.aim(at)
		var least := 0.0
		for i in 60 * 12:
			y._move(1.0 / 60.0)
			least = minf(least, y._yaw)
		var end := y.boom_end()
		check(Vector2(end.x - at.x, end.z - at.z).length() < 2.6 and end.y > 2.4, "the boom ends near %s: %s" % [at, end])
		check(least > -0.61, "and does not go round over the traffic")
		check(not y.stowed(), "it is not put away like that")
		y.push("tip")
		check(not y.tip, "nor is the tank tipped with the boom out")
		y.aim(Vector3.INF)
		for i in 60 * 14:
			y._move(1.0 / 60.0)
		check(y.rested(), "and it goes back to its rest")
	var was := y.tank
	check(y.jet(Vector3.ZERO) and y.tank == was - VacTruck.JET, "a push up the pipe takes water")
	var turn: float = y._parts.reel.rotation.x
	y._move(0.1)
	check(y._parts.reel.rotation.x != turn, "and turns the reel")
	y.tank = 1.0
	check(not y.jet(Vector3.ZERO), "there is none without water")
	# The rams never come apart, and the boom is out of the way before the door swings up.
	y.push("tip")
	var far := 0.0
	var near := 9.0
	for i in 60 * 14:
		y._move(1.0 / 60.0)
		var d: float = (y._parts.barrel.position as Vector3).distance_to(y._parts.ram.position)
		far = maxf(far, d)
		near = minf(near, d)
		if y._lean > 0.02:
			check(y._lift > 0.15, "the boom is up while the tank is")
	check(y._lean == 1.0 and near > 0.88 and far < 0.88 + 0.76, "the rams reach: %.2f to %.2f" % [near, far])
	y.push("tip")
	for i in 60 * 14:
		y._move(1.0 / 60.0)
	check(y.stowed(), "and all of it comes down again")
	y.queue_free()


func _plans() -> void:
	for kind: String in SweepCrew.ROUTES.keys().filter(func(k: String) -> bool: return k not in SweepCrew.SMALL and not SweepCrew.ROUTES[k][1].is_empty() and (k != "thaw" or Maps.offers("snow"))):
		var q: Array = SweepCrew.ROUTES[kind]
		var names := {}
		var least := 1e9
		var most := 0.0
		for n in 40:
			var rng := RandomNumberGenerator.new()
			rng.seed = n * 13 + 1
			var l := SweepRoute.plan(index, _home(), rng, q[1], q[2])
			check(not l.is_empty(), "%s %d: there is a street" % [kind, n])
			if l.is_empty():
				continue
			var f := DirtField.new(index)
			var r := SweepRoute.new(f)
			for e: int in l:
				r.add(e)
			for j: Dictionary in r.jobs:
				f.lay(j.e, j.side, q[0])
				check(index.hill(j.e) < SnowRoute.HILL and int(net.edges[j.e].n) == 1, "%s %d: it is flat, with one lane each way" % [kind, n])
			check(r.jobs.size() == l.size() * 2, "%s %d: both sides of it" % [kind, n])
			names[r.jobs[0].name] = true
			least = minf(least, r.miles())
			most = maxf(most, r.miles())
		print("  %s: %d different streets of 40, %.2f to %.2f miles of curb" % [kind, names.size(), least, most])
		check(names.size() > 12 and least > 0.1 and most < 1.0, "%s: a job's worth, and not always the same" % kind)


## The truck goes over sheets as its driver would: the next side, along it, the next.
func _shift() -> void:
	for kind: String in SweepCrew.ROUTES.keys().filter(func(k: String) -> bool: return k not in SweepCrew.SMALL and not SweepCrew.ROUTES[k][1].is_empty() and (k != "thaw" or Maps.offers("snow"))):
		var trips := 0
		for n in 6:
			var rng := RandomNumberGenerator.new()
			rng.seed = n * 7 + 3
			var q: Array = SweepCrew.ROUTES[kind]
			var f := DirtField.new(index)
			var r := SweepRoute.new(f)
			for e: int in SweepRoute.plan(index, _home(), rng, q[1], q[2]):
				r.add(e)
			for j: Dictionary in r.jobs:
				f.lay(j.e, j.side, q[0])
			if kind == "leaves" and "--steps" in OS.get_cmdline_user_args():
				print("    %s: %d sides, %.0f m, blocks %s" % [r.jobs[0].name, r.jobs.size(), r.jobs.reduce(func(q_: float, j: Dictionary) -> float: return q_ + float(index.net.edges[j.e].len), 0.0), r.jobs.map(func(j: Dictionary) -> int: return int(index.net.edges[j.e].len))])
			var y := _truck(f, ["brooms", "head", "fan", "water"])
			var passes := 0
			while passes < 40:
				var j := r.next(y.global_position, -y.global_basis.z)
				if j.is_empty():
					break
				if y.load_ > SweeperTruck.HOPPER - 0.25:
					y.load_ = 0.0
					trips += 1
				passes += 1
				_along(y, f, j, 4.0)
			if kind == "leaves" and "--steps" in OS.get_cmdline_user_args():
				print("      picked %.2f m3" % y.picked)
			check(passes <= r.jobs.size() + 3 and r.progress() > 0.93, "%s %d: %d sides take %d passes, and %.0f%% is swept" % [kind, n, r.jobs.size(), passes, r.progress() * 100.0])
			check(y.trail == 0.0 and y.against == 0.0 and y.dusty == 0.0, "%s %d: done right" % [kind, n])
			y.free()
		if kind == "thaw":
			check(trips <= 6, "a winter's sand fills it once at most: %d trips in 6 streets" % trips)
		elif kind == "leaves":
			check(trips >= 3, "leaves take more than one hopper more often than not: %d of 6" % trips)
			print("  leaves: %d trips to the yard in 6 jobs" % trips)
		else:
			check(trips == 0, "a posted street fits in one hopper")


## The cleaning signs: as a map's own file has them, and as a map without any gets them.
func _signs() -> void:
	var d := {"regs": [{"kind": "none"}, {"kind": "clean", "from": 480, "to": 600, "days": [1]}, {"kind": "clean", "from": 720, "to": 840, "days": [3]}, {"kind": "meter", "limit": 60}],
		"blocks": [{"e": 5, "dir": 0, "zones": [{"s": [20.0, 60.0], "regs": [1, 3]}, {"s": [70.0, 90.0], "regs": [1]}]}, {"e": 5, "dir": 1, "zones": [{"s": [80.0, 30.0], "regs": [2]}]}, {"e": 6, "dir": 0, "zones": [{"s": [1.0, 9.0], "regs": [0]}]}]}
	var l := SweepDays.from_map(d)
	check(l == {Vector2i(5, 0): [1, 8.0, 10.0, 20.0, 90.0], Vector2i(5, 1): [3, 12.0, 14.0, 30.0, 80.0]}, "a map's signs: %s" % l)
	check(SweepDays.from_map(null).is_empty() and SweepDays.from_map({}).is_empty(), "a map without them has none")
	var by := SweepDays.by_name(net)
	var days := {}
	for k: Vector2i in by:
		days[by[k][0]] = int(days.get(by[k][0], 0)) + 1
	check(days.size() == 5 and days.values().min() > 10, "by name, every working day has streets: %s" % days)
	# One side of a street has its day, the other has another: a job is the sides of one day.
	var l2 := {}
	for k: Vector2i in by:
		l2[k] = (int(by[k][0]) + k.y * 2) % 5
	for n in 20:
		var rng := RandomNumberGenerator.new()
		rng.seed = n
		var got := SweepRoute.plan_signs(index, _home(), rng, 330.0, func(e: int) -> Array: return [0, 1].filter(func(side: int) -> bool: return l2.get(Vector2i(e, side), -1) == n % 5))
		var r := SweepRoute.new(DirtField.new(index))
		for k: Vector2i in got:
			r.add(k.x, k.y)
			r.field.lay(k.x, k.y, "street")
		check(not got.is_empty() and got.all(func(k: Vector2i) -> bool: return l2[k] == n % 5) and r.jobs.size() == got.size(), "signs %d: only the sides of that day: %d" % [n, got.size()])
		check(r.miles() > 0.05 and r.miles() < 0.7, "signs %d: a job's worth: %.2f miles" % [n, r.miles()])


func _kept() -> void:
	var f := DirtField.new(index)
	var e := _a("side")
	var c := f.lay(e, 0, "street", PackedFloat32Array([50.0]))
	f.sweep(c, 3, -0.2, 2.8, 0.97, 0.97, true)
	var saved: Array = str_to_var(var_to_str(f.kept()))
	var g := DirtField.new(index)
	g.keep(saved)
	var d: DirtField.Curb = g.curbs[Vector2i(e, 0)]
	check(d.cells == c.cells and d.work == c.work and d.stays == c.stays, "a street half swept comes back as it was")
	var h := DirtField.new(index)
	var o := h.lay(e, 0, "street", PackedFloat32Array([50.0]))
	check(o.cells != c.cells, "a new one is dirty")
	for b in c.work.size():
		h.put_block(o, b, c.work[b], f.block(c, b))
	check(o.cells == c.cells, "and block by block somebody else has it the same")
	h.put_block(o, 0, 9, PackedByteArray([1, 2, 3]))
	h.put_block(o, 99, 9, PackedByteArray())
	check(o.work[0] == c.work[0], "a block of the wrong size is not taken")
	# What a storm leaves lies on a part of a street only, and that comes back the same.
	var m := f.lay(e, 1, "mud", PackedFloat32Array(), Vector2(30.0, 70.0))
	check(absf(m.s0 - 30.0) < 0.1 and absf(m.s1 - 70.0) < 0.1 and m.n == 20, "mud lies from 30 to 70 metres")
	check(m.cells[0] < m.cells[(m.n / 2) * DirtField.M * 2], "and thins out toward its ends")
	f.sweep(m, 4, -0.2, 2.8, 0.97, 0.97, true)
	var back := DirtField.new(index)
	back.keep(str_to_var(var_to_str(f.kept())))
	var q: DirtField.Curb = back.curbs[Vector2i(e, 1)]
	check(q.cells == m.cells and q.part == m.part and q.s0 == m.s0, "mud half swept comes back as it was")


func _tables() -> void:
	var c := SweepCrew.new()
	for k: String in SweepCrew.KINDS:
		var q: Array = SweepCrew.KINDS[k]
		check(q.size() == 6 and q[1].size() >= 2 and q[2] > 5 and q[3] > 100 and q[4] < c.levels.size(), "%s is described" % k)
	for l: String in SweepCoach.LESSONS:
		check(SweepCrew.KINDS.has(SweepCoach.LESSONS[l][2]), "lesson %s is a job there is" % l)
	for k: Array in SweeperTruck.KEYS:
		check(Keys.of(k[0]) != 0 and Keys.taken(Keys.of(k[0]), k[0]) == "", "%s has a key of its own" % k[1])
	c.helper.free()
	c.free()
