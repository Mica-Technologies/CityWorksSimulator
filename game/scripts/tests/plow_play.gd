class_name PlowPlay
extends RefCounted
## Snow and ice, played through in the city by its own walk-through. `plow` loads salt and clears a street; `plow_b` lays
## brine, takes the ice off a hill and digs out a hydrant; `plow_storm` works a whole storm shift; `plow_day` is what goes
## wrong, saving and the pages. The truck is driven with the same keys a player has. --steps prints every step, --seed
## picks the place. Without a window it plays the same and takes no pictures.

const SPEED := 6.0

var t: Node
var game: Game
var p: Player
var c: SnowCrew
var kind := ""
var seen := {}


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.snow


func plow() -> void:
	var y := c.truck
	t.ok(y is PlowTruck and c.base().gap(y.global_position) < 1.0, "the truck stands in the yard")
	await view("sn_yard", y.to_global(Vector3(-6.5, 2.6, -9.5)), y.to_global(Vector3(0, 1.3, -1.0)))
	await view("sn_yard_back", y.to_global(Vector3(5.5, 3.2, 8.5)), y.to_global(Vector3(0, 1.3, 0.5)))
	await job("priority")


func plow_b() -> void:
	for k: String in ["brine", "hill", "hydrant"]:
		if not GameState.args.has("only") or GameState.args.only == k:
			await job(k)


func plow_storm() -> void:
	await job("storm")


## The other forms of a through street: the cold, the slush and the packed snow each want other levers.
func plow_forms() -> void:
	for f: String in SnowCrew.FORMS.priority:
		await job("priority:" + f)
	# A blade that floats only rides over packed snow, and salt in that cold is wasted.
	c.take(c.make(Forms.ask("priority:hard")))
	var e: int = c.route.jobs[0].e
	var s := c.route.field.street(e)
	for i in s.n:
		c.route.field.plow(s, i, -20.0, 20.0, 1, 0.92, 0.35)
	t.ok(c.route.jobs.any(func(j: Dictionary) -> bool: return c.route.left(j, "plow")), "hard: one pass with the blade alone is not enough")
	c.give_up()
	c.take(c.make(Forms.ask("priority:cold")))
	for j: Dictionary in c.route.jobs:
		var q := c.route.field.street(j.e)
		for i in q.dose.size():
			q.dose[i] = 300.0
			q.passes[i] = 1
	var m := c.salt_mark()
	t.ok(m[0] < 0.5 and "sand" in m[1], "cold: salt is marked down: %s" % [m])
	c.give_up()


## What is done with the shovel.
func plow_digs() -> void:
	for k: String in ["hydrant:lost", "stop", "drain"]:
		await job(k)
	var j := c.make(Forms.ask("hydrant:lost"))
	c.take(j)
	await c.go_to(j)
	for i in 60:
		if c.at_job:
			break
		await wait(0.5)
	t.ok(c.things.has("flag") and c.things.has("dig3"), "four piles, and a flag on one")
	c._dig(2)
	t.ok(int(c.active.info.bites[2]) == 7, "nobody digs with their hands")
	c._grab("shovel")
	for i in 7:
		c._dig(2)
	t.ok(not c.things.has("dig2") and not c.dug(), "a pile that is gone, and it was not the one")
	var notes := []
	t.ok(c._craft(notes) == 32 and notes.size() == 1, "which costs a little: %s" % [notes])
	c._grab("shovel")
	c.give_up()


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
		await pic("sn_%s_%s" % [kind, what])


func job(k: String) -> void:
	kind = k
	k = Forms.ask(k)
	if GameState.args.has("seed"):
		c._rng.seed = int(GameState.args.seed)
	var from := Time.get_ticks_msec()
	var j := c.make(k)
	t.ok(c.spot(j).name != "", "%s: there is a place for it" % k)
	print("  %s: %s, planned in %d ms" % [kind, c.spot(j).name, Time.get_ticks_msec() - from])
	if c.spot(j).name == "":
		return
	c.take(j)
	t.ok(Forms.of(j, c.forms()) == Forms.only and Fit.job(j, "snow", game), "%s: it is that form, and may be sent" % kind)
	t.ok(game.winter.on, "%s: it is winter" % kind)
	t.ok(not c.ready_to_close(), "%s: not finished before it is begun" % kind)
	c.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	for n in 900:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty() or st.id == "report":
			break
		var key: String = st.id + str(st.do) + str(c.route.progress() if c.route else c.active.info.get("bites"))
		if GameState.args.has("steps") and st.id + str(st.do) != last.left(len(st.id + str(st.do))):
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last else 0
		last = key
		if same > 30:
			t.ok(false, "%s: stuck at %s: %s (%s, %s)" % [kind, st.id, st.do, c.card_line(c.active), c.checks()])
			await pic("sn_stuck_%s" % kind)
			break
		if st.id == "dig0" and not seen.has(kind + "heaps"):
			seen[kind + "heaps"] = true
			for i in c.digs().size():
				var n_ := "heap%d" % i
				var up: float = c.things[n_].global_position.y - c.active.at.y
				t.ok(absf(up) < 1.0, "%s: %s lies on the ground by the hydrant, %.2f m from its foot" % [kind, n_, up])
		await obey(st)
	await wait(0.4)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [kind, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	await pic("sn_%s_done" % kind)
	if c.route and not c.route.jobs.is_empty():
		var q := c.route.along(c.route.jobs[0], c.route.length(c.route.jobs[0]) / 2.0)
		await view("sn_%s_street" % k, q[0] + Vector3(0, 6.0, 0) - q[1] * 14.0, q[0] + q[1] * 10.0, 62.0)
	var r := c.close("")
	print("  %s: %d of 100, %d stars, %.1f minutes %s" % [kind, r.total, r.stars, r.minutes, r.notes])
	t.ok(r.total >= 80, "%s: by the walk-through it is good work (%d)" % [kind, r.total])
	t.ok(c.active.is_empty() and not game.winter.on, "%s: it is filed, and winter is over" % kind)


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
		e.physical_keycode = Keys.of(PlowTruck.KEYS.filter(func(k: Array) -> bool: return k[1] == st.act[1])[0][0])
		e.pressed = true
		y._unhandled_input(e)
		await t.frames(2)
		await once(id)
		return
	match id:
		"drive", "line":
			var in_ := y.driver != null
			await c.go_to(c.active)
			if in_:
				y.get_in(p)
			await wait(0.3)
		"in": await press(at, y.to_global(Vector3(-2.6, 0, -2.02)), id)
		"out":
			y.get_out()
			await t.frames(2)
		"shed":
			await c.to_yard()
			await wait(0.3)
		"load": await press(at, at + (c.dock()[0] - at).normalized() * Vector3(2.6, 0, 2.6), id)
		"tank": await press(at, at + (c.dock()[0] - at).normalized() * Vector3(1.6, 0, 1.6), id)
		"pour":
			await once("pour")
			await wait(4.0)
		"wait": await wait(1.0)
		"get_shovel", "put_shovel": await press(at, y.to_global(Vector3(2.7, 0, 0.75)), id)
		"dig0", "dig1", "dig2", "dig3": await press(at, at + (y.global_position - at).normalized() * Vector3(2.0, 0, 2.0), id, true)
		"follow": await follow()
		_:
			t.ok(false, "%s: nobody knows how to do %s" % [kind, id])
			c.helper._seen[id] = true
			await t.frames(2)


## Drives the lane to its end, with the wheel and the pedals.
func follow() -> void:
	var y := c.truck
	var j: Dictionary = c.todo()[1]
	if j.is_empty():
		await t.frames(2)
		return
	var l := c.route.length(j)
	var most := 7.0 if kind == "hill" else 11.0
	fast(true)
	var held := 0
	for i in 60 * 90:
		var q := c.route.nearest(j, y.global_position)
		var past := (y.global_position - (c.route.along(j, l)[0] as Vector3)).dot(c.route.along(j, l)[1])
		if q[0] > l - 0.5 and past > 6.0:
			break
		# A look ahead along the lane, or straight on past its end.
		var look := 7.0 + y.speed * 0.6
		var s: float = q[0] + look
		var to: Vector3 = c.route.along(j, minf(s, l))[0] + c.route.along(j, l)[1] * maxf(0.0, s - l)
		if q[0] < 0.5 and q[1] > 1.0:
			to = c.route.along(j, maxf(1.0, look - q[1]))[0]
		var d := y.to_local(to)
		var turn := clampf(atan2(-d.x, -d.z) * 2.2, -1.0, 1.0)
		var ahead := false
		for k in range(game.main.traffic.cars.size() - 1, -1, -1):
			var car: Traffic.Car = game.main.traffic.cars[k]
			var v := y.to_local(car.pos)
			if v.z < -4.0 and v.z > -15.0 - y.speed * 1.9 and absf(v.x) < 1.9:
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
		if ahead or y.speed > most + 1.0:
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
		if GameState.args.has("trace") and i % 120 == 0:
			print("        %.0f of %.0f m, %.1f m off, %.1f m/s, wheel %.2f, held %s, hit %s" % [q[0], l, q[1], y.speed, turn, ahead, y.get_last_slide_collision().get_collider() if y.get_slide_collision_count() > 0 else null])
		if i == 60 * 5:
			fast(false)
			await once("driving")
			await view("sn_%s_work" % kind, y.to_global(Vector3(-7.0, 3.0, -13.0)), y.to_global(Vector3(0, 0.8, -2.0)))
			await view("sn_%s_behind" % kind, y.to_global(Vector3(3.5, 4.0, 13.0)), y.to_global(Vector3(0, 0.3, 0)))
			fast(true)
	for a: String in ["left", "right", "forward", "jump"]:
		Input.action_release(a)
	fast(false)
	if GameState.args.has("steps"):
		print("      %s lane %d: %s, wander %.1f m, %.0f lb left" % [j.name, j.lane, c.route.field.lane_state(j.e, j.side, j.k), c.route.nearest(j, y.global_position)[1], y.hopper])


# ---------------------------------------------------------------- what goes wrong, and the day

func plow_day() -> void:
	kind = "day"
	var y := c.truck
	y.push("wing")
	t.ok(not y.wing, "the wing waits for the blade")
	y.push("spread")
	t.ok(not y.spreading, "an empty hopper spreads nothing")
	c.take(Forms.plain(c, "priority"))
	c._jolted("casting", 14.0)
	y.boxes = [[y.global_position, false]]
	c._jolted("mailbox", 14.0)
	var blames: Array = c.active.deeds.filter(func(d: Array) -> bool: return d[0] == "blame").map(func(d: Array) -> String: return d[1][1])
	t.ok(blames.size() == 2, "a manhole and a mailbox are blamed: %s" % [blames])
	t.ok(game.main.traffic.slick.is_valid() and game.crashes.slick.is_valid(), "drivers feel the snow")
	c.give_up()
	t.ok(not game.winter.on and not game.main.traffic.slick.is_valid() and Sensors.snowed == 0.0 and y.tread == 1.0, "given up: it is not winter any more")
	c.practice = false
	c.miles = 12.5
	c.salted = 900.0
	var kept: Dictionary = JSON.parse_string(JSON.stringify(c._more()))
	c._bring_back({})
	t.ok(c.miles == 0.0, "a new career starts from nothing")
	c._bring_back(kept)
	t.ok(is_equal_approx(c.miles, 12.5) and is_equal_approx(c.salted, 900.0), "the career comes back")
	c.practice = true
	for k: String in SnowCrew.KINDS:
		var got := 0
		for i in 6:
			if c.spot(c.make(k)).name != "":
				got += 1
		t.ok(got == 6, "%s: %d of 6 places" % [k, got])
	c.take(c.make("storm"))
	# What it costs: the sheets near the yard, then a frame of winter with everything in place.
	var w := game.winter
	var worst := 0
	for i in 400:
		var a := Time.get_ticks_usec()
		w._process(0.03)
		worst = maxi(worst, Time.get_ticks_usec() - a)
	var from := Time.get_ticks_usec()
	for i in 200:
		w._process(0.016)
	var each := (Time.get_ticks_usec() - from) / 200.0
	print("  winter: %d sheets, %.2f ms a frame, %.1f ms at worst while they are laid" % [w._sheets.size(), each / 1000.0, worst / 1000.0])
	t.ok(w._sheets.size() > 5 and each < 1500.0, "it is cheap once the snow is laid")
	for name_: String in ["Jobs", "Route", "Map", "Guide"]:
		game.windows._tab = name_
		game.windows.show_("tablet")
		await t.frames(6)
		await pic("sn_page_%s" % name_.to_lower())
	game.windows.close()
	c.give_up()
