class_name SweepPlay
extends RefCounted
## Street sweeping, played through in the city by its own walk-through. `sweep` does a posted street, `sweep_b` picks up
## leaves with a trip to the yard between, `sweep_day` is what goes wrong, saving, cost and the pages. The truck is driven
## with the same keys a player has. --steps prints every step, --seed picks the place. Without a window it plays the same
## and takes no pictures.

const SPEED := 6.0

var t: Node
var game: Game
var p: Player
var c: SweepCrew
var kind := ""
var seen := {}


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.sweep


func sweep() -> void:
	var y := c.truck
	t.ok(y is SweeperTruck and c.base().gap(y.global_position) < 1.0, "the sweeper stands in the yard")
	await view("sw_yard", y.to_global(Vector3(6.5, 2.6, -8.5)), y.to_global(Vector3(0, 1.3, -0.5)))
	await view("sw_yard_left", y.to_global(Vector3(-6.0, 2.2, 6.5)), y.to_global(Vector3(0, 1.3, 0.3)))
	await job("route")


func sweep_b() -> void:
	await job("leaves")


func fast(on: bool) -> void:
	Engine.time_scale = SPEED if on else 1.0
	Engine.physics_ticks_per_second = int(60 * SPEED) if on else 60
	Engine.max_physics_steps_per_frame = 32 if on else 8


func wait(seconds: float) -> void:
	fast(true)
	for i in int(seconds * 60.0):
		await t.get_tree().physics_frame
	fast(false)


func pic(name_: String) -> void:
	if DisplayServer.get_name() != "headless":
		await t.pic(name_)


func view(name_: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	cam.attributes = p.cam.attributes
	cam.near = 0.05
	cam.far = p.cam.far
	game.add_child(cam)
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.current = true
	var was := game.hud.visible
	game.hud.process_mode = Node.PROCESS_MODE_DISABLED
	game.hud.visible = false
	await t.pic(name_)
	game.hud.process_mode = Node.PROCESS_MODE_INHERIT
	game.hud.visible = was
	p.cam.current = true
	cam.queue_free()


## A picture the first time something is done in a job.
func once(what: String) -> void:
	if not seen.has(kind + what):
		seen[kind + what] = true
		await pic("sw_%s_%s" % [kind, what])


func job(k: String) -> void:
	kind = k
	if GameState.args.has("seed"):
		c._rng.seed = int(GameState.args.seed)
	var from := Time.get_ticks_msec()
	var j := c.make(k)
	t.ok(c.spot(j).name != "", "%s: there is a place for it" % k)
	if c.spot(j).name == "":
		return
	var planned := Time.get_ticks_msec() - from
	c.take(j)
	print("  %s: %s, planned in %d ms, laid in %d ms, %d cars left" % [k, c.spot(j).name, planned, Time.get_ticks_msec() - from - planned, c.route.jobs.reduce(func(a: int, q: Dictionary) -> int: return a + c.route.curb(q).stays.size(), 0)])
	t.ok(not c.ready_to_close(), "%s: not finished before it is begun" % k)
	c.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	for n in 900:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty() or st.id == "report":
			break
		var key: String = st.id + str(st.do) + str(c.route.progress()) + "%.1f" % c.truck.load_
		if GameState.args.has("steps") and st.id + str(st.do) != last.left(len(st.id + str(st.do))):
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last else 0
		last = key
		if same > 30:
			t.ok(false, "%s: stuck at %s: %s (%s, %s)" % [k, st.id, st.do, c.card_line(c.active), c.checks()])
			await pic("sw_stuck_%s" % k)
			break
		await obey(st)
	await wait(0.4)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [k, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	await pic("sw_%s_done" % k)
	var r := c.close("")
	print("  %s: %d of 100, %d stars, %.1f minutes %s" % [k, r.total, r.stars, r.minutes, r.notes])
	t.ok(r.total >= 80, "%s: by the walk-through it is good work (%d)" % [k, r.total])
	t.ok(c.active.is_empty() and not c.work.on() and c.work._sheets.is_empty(), "%s: it is filed, and nothing of it is left" % k)


func press(at: Vector3, from: Vector3, what: String, second := false) -> void:
	from.y = game.main.world.ground(from, at.y - 1.0, at.y + 2.0) + 0.05
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := at - from - Vector3(0, p.cam.position.y, 0)
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	p._find()
	var hit := p.target != null and (p.target.second if second else p.target.act).is_valid()
	t.ok(hit, "%s: something to press at %s: %s" % [kind, what, Usable.say(p.target.label) if p.target else "nothing"])
	await once(what)
	if hit:
		(p.target.second if second else p.target.act).call()
	await t.frames(1)


func obey(st: Dictionary) -> void:
	var id: String = st.id
	var at := Vector3.ZERO
	if st.at is Vector3:
		at = st.at
	elif st.at is Node3D:
		at = st.at.global_position
	var y := c.truck
	if id.begins_with("lever_"):
		var e := InputEventKey.new()
		e.physical_keycode = Keys.of(SweeperTruck.KEYS.filter(func(k: Array) -> bool: return k[1] == st.act[1])[0][0])
		e.pressed = true
		y._unhandled_input(e)
		await t.frames(2)
		if st.act[1] != "tip":
			await once(id)
		return
	match id:
		"drive", "line":
			var in_ := y.driver != null
			await c.go_to(c.active)
			if in_ and y.driver == null:
				y.get_in(p)
			await wait(0.3)
		"in": await press(at, y.to_global(Vector3(-2.6, 0, -2.02)), id)
		"out":
			y.get_out()
			await t.frames(2)
		"yard":
			var in_ := y.driver != null
			await c.to_yard()
			if in_ and y.driver == null:
				y.get_in(p)
			await wait(0.5)
		"tap": await press(at, at + (c.dock()[0] - at).normalized() * Vector3(1.7, 0, 1.7) + Vector3(0, 0, 0.0), id)
		"pour": await wait(3.0)
		"pouring":
			await wait(2.5)
			if y._lean > 0.7 and not seen.has(kind + "tip"):
				seen[kind + "tip"] = true
				await view("sw_%s_tip" % kind, y.to_global(Vector3(6.5, 2.6, 10.5)), y.to_global(Vector3(0, 1.4, 2.6)))
				await pic("sw_%s_tip_cab" % kind)
		"lowering": await wait(1.5)
		"follow": await follow()
		_:
			t.ok(false, "%s: nobody knows how to do %s" % [kind, id])
			await t.frames(2)


## Drives the curb to its end, with the wheel and the pedals.
func follow() -> void:
	var y := c.truck
	var j: Dictionary = c.todo()[1]
	if j.is_empty():
		await t.frames(2)
		return
	var l := c.route.length(j)
	fast(true)
	var held := 0
	var bumps := 0
	for i in 60 * 200:
		var q := c.route.nearest(j, y.global_position)
		var past := (y.global_position - (c.route.along(j, l)[0] as Vector3)).dot(c.route.along(j, l)[1])
		if q[0] > l - 0.5 and past > 5.0 or c.todo()[0] != "sweep":
			break
		# A look ahead along the line, or straight on past its end.
		var look := 4.5 + y.speed * 0.45
		var s: float = q[0] + look
		if q[0] < 0.5:
			var from: Array = c.route.along(j, 0.0)
			s = minf(look, (y.global_position - (from[0] as Vector3)).dot(from[1]) + look)
		var to: Vector3 = c.route.along(j, s)[0]
		var d := y.to_local(to)
		var turn := clampf(atan2(-d.x, -d.z) * 2.6, -1.0, 1.0)
		var ahead := false
		for k in range(game.main.traffic.cars.size() - 1, -1, -1):
			var car: Traffic.Car = game.main.traffic.cars[k]
			var v := y.to_local(car.pos)
			if v.z < -2.0 and v.z > -11.0 - y.speed * 1.5 and absf(v.x) < 2.4:
				ahead = true
				held += 1
				if held > 60 * 4:
					game.main.traffic._remove(k)
					held = 0
				break
		Input.action_release("left")
		Input.action_release("right")
		if turn > 0.02:
			Input.action_press("left", turn)
		elif turn < -0.02:
			Input.action_press("right", -turn)
		var most := 4.0
		if ahead or y.speed > most + 0.7:
			Input.action_release("forward")
			if ahead:
				Input.action_press("jump")
		else:
			Input.action_release("jump")
			if y.speed < most:
				Input.action_press("forward")
			else:
				Input.action_release("forward")
		await t.get_tree().physics_frame
		if y.get_slide_collision_count() > 0:
			bumps += 1
			if bumps == 1:
				print("      touched %s at %.0f of %.0f m, %.1f m off the line, it stands at %s" % [y.get_last_slide_collision().get_collider(), q[0], l, q[1], y.to_local(y.get_last_slide_collision().get_position()).snappedf(0.1)])
		if GameState.args.has("trace") and i % 120 == 0:
			print("        %.0f of %.0f m, %.1f m off, %.1f m/s, wheel %.2f, held %s" % [q[0], l, q[1], y.speed, turn, ahead])
		if i == 60 * 9 and not seen.has(kind + "driving"):
			fast(false)
			await once("driving")
			await view("sw_%s_work" % kind, y.to_global(Vector3(6.0, 2.6, -8.0)), y.to_global(Vector3(0.6, 0.6, -0.5)))
			await view("sw_%s_side" % kind, y.to_global(Vector3(4.2, 1.5, 1.6)), y.to_global(Vector3(1.0, 0.4, -0.2)))
			await view("sw_%s_behind" % kind, y.to_global(Vector3(-1.5, 3.4, 14.0)), y.to_global(Vector3(1.0, 0.0, 1.0)))
			await view("sw_%s_ahead" % kind, y.to_global(Vector3(0.0, 1.7, -5.0)), y.to_global(Vector3(1.4, 0.0, -16.0)))
			fast(true)
	for a: String in ["left", "right", "forward", "jump"]:
		Input.action_release(a)
	fast(false)
	t.ok(bumps < 20, "%s: it runs into nothing: %d" % [kind, bumps])
	if GameState.args.has("steps"):
		print("      %s side %d: %.0f%% swept, wander %.1f m, %.1f m3, %.0f gal" % [j.name, j.side, c.route.share(j) * 100.0, c.route.nearest(j, y.global_position)[1], y.load_, y.tank])


# ---------------------------------------------------------------- what goes wrong, and the day

func sweep_day() -> void:
	kind = "day"
	var y := c.truck
	y.get_in(p)
	y.push("tip")
	t.ok(not y.tip, "an empty hopper isn't tipped")
	y.load_ = 1.0
	y.push("brooms")
	y.push("tip")
	t.ok(not y.tip, "nor with the brooms down")
	y.push("brooms")
	y.push("tip")
	t.ok(not y.tip, "nor beside the other trucks")
	await c.to_yard()
	if y.driver == null:
		y.get_in(p)
	await wait(0.3)
	y.push("tip")
	t.ok(y.tip, "in the open part of the yard it is: %s" % c._may_tip())
	await wait(9.0)
	t.ok(y.load_ == 0.0 and c._piles.size() == 1 and absf(c._piles[0][1] - 1.0) < 0.05, "and all of it lies in one pile: %s" % [c._piles.map(func(q: Array) -> float: return q[1])])
	Input.action_press("forward")
	await wait(1.0)
	Input.action_release("forward")
	t.ok(absf(y.speed) < 0.1, "it does not drive with the hopper up")
	y.push("tip")
	await wait(7.5)
	t.ok(y.stowed(), "down again")
	c.take(c.make("route"))
	y.dusty = 60.0
	y.trail = 90.0
	y.against = 40.0
	c._work(0.1)
	var blames: Array = c.active.deeds.filter(func(d: Array) -> bool: return d[0] == "blame").map(func(d: Array) -> String: return d[1][1])
	t.ok(blames.size() == 3, "dust, a trail and the wrong side are blamed: %s" % [blames])
	c.give_up()
	t.ok(not c.work.on(), "given up: the streets are as they were")
	c.practice = false
	c.miles = 12.5
	c.yards = 90.0
	var kept: Dictionary = JSON.parse_string(JSON.stringify(c._more()))
	c._bring_back({})
	t.ok(c.miles == 0.0 and y.tank == SweeperTruck.TANK, "a new career starts from nothing, with water in the tank")
	c._bring_back(kept)
	t.ok(is_equal_approx(c.miles, 12.5) and is_equal_approx(c.yards, 90.0), "the career comes back")
	c.practice = true
	for k: String in SweepCrew.KINDS:
		var got := 0
		for i in 6:
			if c.spot(c.make(k)).name != "":
				got += 1
		t.ok(got == 6, "%s: %d of 6 places" % [k, got])
	await curbs_()
	c.take(c.make("leaves"))
	await c.go_to(c.active)
	# What it costs: the sheets near the truck, then a frame with everything in place.
	var worst := 0
	for i in 200:
		var a := Time.get_ticks_usec()
		c.work._process(0.03)
		worst = maxi(worst, Time.get_ticks_usec() - a)
	var from := Time.get_ticks_usec()
	for i in 600:
		c.work._process(0.016)
	var each := (Time.get_ticks_usec() - from) / 600.0
	print("  dirt: %d sheets, %.3f ms a frame, %.1f ms at worst" % [c.work._sheets.size(), each / 1000.0, worst / 1000.0])
	t.ok(c.work._sheets.size() > 1 and each < 100.0, "it is cheap")
	for name_: String in ["Jobs", "Route", "Map", "Guide"]:
		game.windows._tab = name_
		game.windows.show_("tablet")
		await t.frames(6)
		await pic("sw_page_%s" % name_.to_lower())
	game.windows.close()
	c.give_up()


## The curbs of the map are where the dirt is laid, and the parked cars that should be gone are gone.
func curbs_() -> void:
	var off := []
	var gone := 0
	var stay := 0
	var solid := 0
	var drives := 0
	for n in 5:
		c.take(c.make("route"))
		await c.go_to(c.active)
		await wait(0.5)
		var f := c.work.field
		for j: Dictionary in c.route.jobs:
			var q := c.route.curb(j)
			for i in range(4, q.n - 4, 6):
				var road := f.place(q, q.mid(i), 0.8)
				var y0: float = game.main.world.ground(Vector3(road.x, 0, road.y), -99.0, c.truck.global_position.y + 30.0)
				if y0 < -90.0:
					continue
				var at := 9.0
				for x in 24:
					var u := f.place(q, q.mid(i), 0.8 - x * 0.1)
					if game.main.world.ground(Vector3(u.x, 0, u.y), y0, y0 + 1.0) > y0 + 0.07:
						at = 0.8 - x * 0.1
						break
				if at < 9.0:
					off.append(at)
				else:
					drives += 1          # no step up: somebody's driveway, or a ramp
		for sq: Array in c.work._away.values():
			gone += sq[1].size()
			solid += sq[1].filter(func(x: Array) -> bool: return not x[3].is_empty()).size()
		stay += c.route.jobs.reduce(func(a: int, x: Dictionary) -> int: return a + c.route.curb(x).stays.size(), 0)
		c.give_up()
	off.sort()
	print("  curbs: %d places and %d driveways, off by %.2f to %.2f m, half within %.2f; %d parked cars gone, %d of them solid, %d stayed" % [off.size(), drives, off[0], off[-1], absf(off[off.size() / 2]), gone, solid, stay])
	t.ok(off.size() > 60 and drives < off.size() / 5 and off.filter(func(x: float) -> bool: return absf(x) < 0.25).size() > off.size() * 0.95, "the curb is where the dirt is")
	t.ok(gone > 0 and solid == gone, "parked cars that should have moved are gone, and nobody runs into them")
