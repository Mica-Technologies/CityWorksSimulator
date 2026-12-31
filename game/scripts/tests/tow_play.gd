class_name TowPlay
extends RefCounted
## The tow truck's work, played through in the city by its own walk-through: `tow` clears a crash with the flatbed from
## the call to the impound window, `tow_b` is the roadside work and a car on a hydrant, `tow_c` the harder calls, and
## `tow_ai` the truck that comes by itself. --steps prints every step, --only=<kind> plays one.

const SPEED := 6.0

var t: Node
var game: Game
var p: Player
var c: TowTrade
var kind := ""
var seen := {}


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.tow


func tow() -> void:
	t.ok(game.truck is TowTruck and c.at_yard(game.truck.global_position), "the truck stands in the yard")
	await wait(0.6)
	var y := c.truck
	await view("to_yard", y.to_global(Vector3(-6.0, 2.6, -8.0)), y.to_global(Vector3(0, 1.4, 0)))
	await view("to_side", y.to_global(Vector3(5.5, 1.7, 4.0)), y.to_global(Vector3(0, 1.0, 2.0)))
	await job("crash")


func tow_b() -> void:
	for k: String in ["battery", "flat", "illegal", "blocking", "stuck"]:
		await _one(k)


func tow_c() -> void:
	for k: String in ["fuel", "starter", "lockout", "bike", "rollover", "crash2", "pole"]:
		await _one(k)


## A crash that nobody asked the player to clear: the city's own truck fetches it and the lanes open.
func tow_ai() -> void:
	kind = "ai"
	var s: SignalSite = game.signals.awake[0]
	var done := false
	for i in 120:
		await wait(1.0)
		for q in game.signals.awake:
			if game.crashes.happen(q, "rear") or game.crashes.happen(q, "angle"):
				done = true
				s = q
				break
		if done:
			break
	t.ok(done, "a crash has happened")
	if not done:
		return
	for i in 30:
		await wait(1.0)
		if not game.crashes.events.is_empty() and game.crashes.events[0].settled:
			break
	t.ok(not game.crashes.events.is_empty() and game.tow_service.request_tow(s.at), "a truck is asked for")
	var came := false
	for i in 240:
		await wait(1.0)
		if game.crashes.events.is_empty():
			break
		for r: Dictionary in game.tow_service._runs.values():
			if r.truck != null and r.truck.trouble > 0.0 and not came:
				came = true
				await view("to_ai", r.truck.pos + Vector3(7, 3, 7), r.truck.pos + Vector3(0, 1, 0))
	t.ok(came, "it came")
	t.ok(game.crashes.events.is_empty() and game.main.traffic.closed.is_empty(), "the wrecks are gone and the lanes are open")


func _one(k: String) -> void:
	if not GameState.args.has("only") or GameState.args.only == k:
		await job(k)


func fast(on: bool) -> void:
	Engine.time_scale = SPEED if on else 1.0
	Engine.physics_ticks_per_second = int(60 * SPEED) if on else 60
	Engine.max_physics_steps_per_frame = 32 if on else 8


func wait(seconds: float) -> void:
	fast(true)
	for i in int(seconds * 60.0):
		await t.get_tree().physics_frame
	fast(false)


func view(name_: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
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


func once(what: String) -> void:
	if not seen.has(kind + what):
		seen[kind + what] = true
		await t.pic("to_%s_%s" % [kind, what])


func job(k: String) -> void:
	kind = k
	var seed_ := int(GameState.args.get("seed", Dice.city.randi() % 1000))
	c._rng.seed = seed_
	print("  %s: --seed=%d" % [k, seed_])
	var j := c.make(k)
	t.ok(c.spot(j).name != "", "%s: there is a place for it" % k)
	if c.spot(j).name == "":
		return
	print("  %s: %s" % [k, c.spot(j).name])
	c.take(j)
	var watch := TowWatch.on(c)
	c.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	for n in 400:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty() or st.id == "report":
			break
		var key: String = st.id + str(st.do)
		if GameState.args.has("steps") and key != last:
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last else 0
		last = key
		if same > 14 and not st.id.begins_with("mess") or same > 60:
			t.ok(false, "%s: stuck at %s: %s (%s, in hand %s, %s)" % [k, st.id, st.do, c.card_line(c.active), c.hands.held, c.checks()])
			var tr := c.truck
			print("      truck %s leaning %.2f, slide %.2f, tilt %.1f, tail %.2f over what is under it, levers %s" % [c.place_of(tr.global_position), tr.global_basis.y.y, tr.slide, tr.tilt, tr._tail_room(), tr.levers])
			print("      parking officer's blocks: %s" % [game.enforcement.street.beats.values().map(func(b: Dictionary) -> Array: return [b.curbs, b.cars.map(func(q: Array) -> String: return "%s %.1f m" % [q[0], q[3].distance_to(tr.global_position)])])])
			var box := BoxShape3D.new()
			box.size = Vector3(2.6, 3.0, 14.0)
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = box
			q.transform = tr.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 2.5))
			for h: Dictionary in p.get_world_3d().direct_space_state.intersect_shape(q, 24):
				var o: CollisionObject3D = h.collider
				var at := tr.to_local(o.global_transform * o.shape_owner_get_transform(o.shape_find_owner(h.shape)).origin)
				print("      in the way: %s, layer %d, at %s" % [o, o.collision_layer, at])
			await t.pic("to_stuck_%s" % k)
			break
		await obey(st)
	await wait(0.4)
	print("  %s: %d cars came by" % [k, watch.passed.size()])
	t.ok(c.truck.global_basis.y.y > 0.97, "%s: the truck stands on its wheels, %.2f" % [k, c.truck.global_basis.y.y])
	t.ok(watch.bad.is_empty(), "%s: no car drives through another or through the scene: %s" % [k, watch.bad])
	watch.queue_free()
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [k, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	var r := c.close(k)
	print("  %s: %d of 100, %d stars, %.1f minutes %s" % [k, r.total, r.stars, r.minutes, r.notes])
	t.ok(r.total >= 80, "%s: by the walk-through it is good work (%d)" % [k, r.total])
	t.ok(c.active.is_empty() and c.zone == null and c.cases.is_empty(), "%s: it is filed" % k)


func stand_by(at: Vector3, from: Vector3) -> void:
	# On the street, and not on the roof of a parked car.
	var low: float = game.main.world.ground(at, at.y - 1.5, at.y + 0.1)
	from.y = game.main.world.ground(from, low, low + 0.9) + 0.05
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := at - from - Vector3(0, p.cam.position.y, 0)
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	# Between two cars there is hardly room to stand: look again from where that left them.
	d = at - p.global_position - Vector3(0, p.cam.position.y, 0)
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.get_tree().physics_frame


## Points at a thing from wherever around it a person can, and says whether it was reached.
func point(st: Dictionary, at: Vector3) -> Usable:
	var out := (at - c.truck.global_position) * Vector3(1, 0, 1)
	if st.at is Node3D and st.at.get_parent() is Casualty:
		out = (at - (st.at.get_parent() as Casualty).car.global_position) * Vector3(1, 0, 1)
	elif st.id.begins_with("get_") or st.id.begins_with("put_") or st.id.begins_with("lever") or st.id in ["bar", "vest"]:
		var q := c.truck.to_local(at)
		out = c.truck.global_basis.x * signf(q.x if absf(q.x) > 0.3 else 1.0)
		if st.id.begins_with("lever"):
			at += out * 0.08         # the face of it: from close by, the lever above it is in the way
	elif st.id == "form":
		out = Vector3.BACK
	if st.id == "arms":
		# The car hides the middle of the bar. Its ends stick out on both sides.
		at += c.truck.global_basis.x * 1.15
		out = c.truck.global_basis.x
	for turn: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, PI]:
		for far: float in [1.5, 2.1, 0.9]:
			await stand_by(at, at + out.normalized().rotated(Vector3.UP, turn) * far)
			p._find()
			if p.target and (st.at is Vector3 and p.target.global_position.distance_to(at) < 0.2 or st.at is Object and p.target == st.at or st.id == "off_" + str(p.target.name)):
				return p.target
	return null


func obey(st: Dictionary) -> void:
	var id: String = st.id
	var at := Vector3.ZERO
	if st.at is Vector3:
		at = st.at
	elif st.at is Node3D:
		at = st.at.global_position
	match id:
		"drive":
			await c.go_to(c.active)
			await wait(0.5)
			await view("to_%s_scene" % kind, c.at_(-12.0, 1.0) + Vector3(0, 4.0, 0), c.at_(4.0, 2.5))
			return
		"yard":
			await view("to_%s_loaded" % kind, c.truck.to_global(Vector3(7.0, 2.6, 7.0)), c.truck.to_global(Vector3(0, 1.4, 1.5)))
			await c.to_yard()
			await wait(0.5)
			return
		"out":
			c.truck.get_out()
			await t.frames(2)
			return
		"ring":
			c.call_signals()
			return
		"clear", "rolls":
			await wait(3.0)
			return
		"hand":
			c.lend_a_hand()
			await wait(2.0)
			return
		"fetch":
			await c.to_yard()
			return
		"flatbed":
			c.swap()
			return
		"line_up", "ahead":
			var way := c.parking()
			c._drive_off(way[0])
			c.truck.put(way[0], way[1])
			await wait(0.5)
			return
		"crooked":
			# Rope out, and the truck in line with it again.
			var out: float = c.truck.winch.out + 9.0
			c.truck.pull("winch", -1.0)
			for i in 60 * 40:
				await t.get_tree().physics_frame
				if c.truck.winch.out >= out:
					break
			c.truck.let_go()
			var way := c.parking()
			c._drive_off(way[0])
			c.truck.put(way[0], way[1])
			await wait(0.5)
			return
		"back":
			# Backed up by hand: the bar against the front tires.
			var q: Casualty = st.at
			var f := -q.car.global_basis.z
			var axle: Vector3 = q.car.to_global(Vector3(0, 0, q.wheels[0].at.z))
			var off := c.truck.to_local(c.truck.bar().origin)
			var to := axle + f * (off.z - 0.1)
			to.y = game.main.world.ground(to, to.y - 1.0, to.y + 2.0)
			c.truck.put(to, f)
			await wait(1.0)
			return
	if id.begins_with("set_"):
		await stand_by(at - Vector3(0, 0.3, 0), at + c.ahead_() * 1.6)
		c.hands._unhandled_input(_use())
		await t.frames(1)
		return
	if id.begins_with("lever"):
		var u := await point(st, at)
		t.ok(u != null, "%s: the lever can be reached: %s" % [kind, st.do])
		var l: Usable = st.at
		l.info.keep = true
		l.act.call()
		fast(true)
		for i in 60 * 60:
			await t.get_tree().physics_frame
			if i % 15 == 0:
				c.helper.refresh()
				if c.helper.step.get("id", "") != id:
					break
		fast(false)
		l.info.erase("keep")
		c.truck.let_go()
		await once(id)
		return
	if id.begins_with("mess_"):
		# From wherever around it the head of the broom comes down on it.
		for turn: float in [0.0, PI, 1.6, -1.6, 0.8, -0.8]:
			await stand_by(at, at - c.ahead_().rotated(Vector3.UP, turn) * 1.3)
			var head := c.hands.aim()
			if head != Vector3.INF and Vector2(head.x - at.x, head.z - at.z).length() < 0.4:
				break
		c.hands.force = true
		await wait(0.7)
		await once(id)
		c.hands.force = false
		await t.frames(1)
		return
	var u := await point(st, at)
	for i in 4:
		if u == null and (id.begins_with("note_") or id.begins_with("in_")):
			print("    %s: waits for %s to drive on" % [id, _what_is_at(at)])
			await wait(8.0)          # somebody has pulled up right behind it, or stands over it
			u = await point(st, at)
	if u == null and st.at is Usable:
		t.ok(false, "%s: %s can be pointed at (it sees %s)" % [kind, id, Usable.say(p.target.label) if p.target else "nothing"])
		u = st.at
	t.ok(u != null, "%s: something to press for %s at %s, where there is %s" % [kind, id, c.place_of(at).snappedf(0.1), _what_is_at(at)])
	if u == null:
		return
	await once(id)
	if st.act[0] == "hold":
		u.second.call()
	elif st.act[0] == "meter":
		u.info.reading.call()
	else:
		u.act.call()
	await wait(0.15)


## Who drives or stands within reach of a place, for the messages.
func _what_is_at(at: Vector3) -> String:
	var near: Array = game.main.traffic.cars.filter(func(q: Traffic.Car) -> bool: return q.pos.distance_to(at) < 5.0)
	return ", ".join(near.map(func(q: Traffic.Car) -> String: return "a %s (%.1f m/s, %.1f m off)" % [q.kind, q.v, q.pos.distance_to(at)])) if not near.is_empty() else "nobody"


func _use() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = Keys.of("use")
	e.keycode = Keys.of("use")
	e.pressed = true
	return e
