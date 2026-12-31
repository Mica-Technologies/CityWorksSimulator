class_name PolicePlay
extends RefCounted
## The traffic detail, played through in the city by its own walk-through: `police` is the roll call and a dark signal
## run by hand, `police_b` a crash scene, a road detail and a crossing without gates, `police_c` the rest. Only what the
## walk-through says is done. --steps prints it, --only=<kind> picks one, --seed=<n> the place. Without a screen
## (--headless) the same runs and no pictures are taken.

const SPEED := 6.0

var t: Node
var game: Game
var p: Player
var c: PoliceTrade
var kind := ""
var seen := {}
var blind := DisplayServer.get_name() == "headless"


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.police


func police() -> void:
	t.ok(game.truck is PoliceCar and c.base().gap(game.truck.global_position) < 1.0, "the patrol car stands at the public safety building")
	await wait(0.6)
	var y := c.car
	y.set_lights("scene")
	y.set_open(true)
	await view("po_car", y.to_global(Vector3(-1.7, 2.3, -3.3)), y.to_global(Vector3(0, 1.0, 0)))
	await view("po_gear", y.to_global(Vector3(-1.6, 2.2, 5.6)), y.to_global(Vector3(0, 0.95, 2.6)))
	y.set_open(false)
	y.set_lights("off")
	await _page("Jobs", "roll_call")
	await job("dark")
	await _alone()


## An officer nobody plays: sent to a dark junction, seen there, and gone when the signal is back.
func _alone() -> void:
	var s: SignalSite = null
	for q in game.signals.awake:
		if q.approaches.size() == 4 and (s == null or q.at.distance_to(p.global_position) < s.at.distance_to(p.global_position)):
			s = q
	t.ok(s != null, "there is a signal near by")
	if s == null:
		return
	var was := PoliceTrade.darken(s)
	await wait(1.0)
	t.ok(c.details.send_to(s.at), "an officer can be sent to a dark signal")
	await wait(20.0)
	var q: Dictionary = c.details.list.get(s.id, {})
	t.ok(not q.is_empty() and is_instance_valid(q.figure) and q.officer.orders > 3, "stands in the middle and directs")
	if not q.is_empty():
		await view("po_alone", s.at + Vector3(4.2, 2.2, 1.6), s.at + Vector3(0, 1.1, 0))
	PoliceTrade.lighten(s, was)
	for i in 60:
		await wait(1.0)
		if c.details.list.is_empty():
			break
	t.ok(c.details.list.is_empty() and game.main.traffic.officers.is_empty(), "and leaves once the signal runs again")


## One page of the tablet, with whatever is on it.
func _page(tab: String, name_: String) -> void:
	game.windows.show_("tablet")
	game.windows._tab = tab
	game.windows.show_("tablet")
	await t.frames(3)
	t.ok(game.windows.visible, "%s: the %s page opens" % [name_, tab])
	if name_ == "crash_report":
		await _messages()
	await pic("po_" + name_)
	game.windows.close()
	await t.frames(2)


## Messages that come while a page fills the view stand below it, not over its last lines.
func _messages() -> void:
	for text: String in ["The tow truck has hauled everything away. Pick up your gear and open the road.", "Report written."]:
		GameState.toast.emit(text, "good")
	await t.frames(5)
	var page := game.windows.page()
	t.ok(page.has_area(), "the report is a page over the view")
	for m: Control in game.hud._toasts.get_children():
		if m.visible:
			var box := m.get_global_rect()
			t.ok(not page.intersects(box) and game.hud._root.get_global_rect().encloses(box), "\"%s\" is below the page: %s and %s" % [(m.get_child(0) as Label).text, page, box])


func police_b() -> void:
	for k: String in ["crash", "flagger", "gates"]:
		await _one(k)


func police_c() -> void:
	for k: String in ["school", "disabled", "letout", "radar"]:
		await _one(k)


## The other forms of a car that has quit: each ends in another way.
func police_d() -> void:
	for f: String in PoliceTrade.FORMS.disabled:
		await _one("disabled:" + f)
	# The company won't come for a car that only wants another try, and the ambulance goes before the tow truck.
	for f: String in ["starts", "flat", "unwell"]:
		c.take(c.make(Forms.ask("disabled:" + f)))
		await c.go_to(c.active)
		await wait(0.5)
		c._raise()
		(c.things.talk as Usable).act.call()
		c.request_tow(c.scene_at())
		t.ok((c.active.info.tow >= 0.0) == (f == "unwell"), "%s: a tow truck comes only where one is needed" % f)
		t.ok(c.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame") == (f == "unwell"), "%s: and not before the ambulance" % f)
		c.give_up()


func _one(k: String) -> void:
	if not GameState.args.has("only") or GameState.args.only == k:
		await job(k)


func wait(seconds: float) -> void:
	# Cars that another player's computer drives go no faster for it.
	var speed := 1.0 if game.main.traffic.led else SPEED
	Engine.time_scale = speed
	Engine.physics_ticks_per_second = int(60 * speed)
	Engine.max_physics_steps_per_frame = 32
	for i in int(seconds * 60.0):
		await t.get_tree().physics_frame
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	Engine.max_physics_steps_per_frame = 8


func pic(name_: String) -> void:
	if not blind:
		await t.pic(name_)


func once(what: String) -> void:
	if not seen.has(kind + what):
		seen[kind + what] = true
		await pic("po_%s_%s" % [kind, what])


func view(name_: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
	if blind:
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


func job(k: String) -> void:
	kind = k
	k = Forms.ask(k)
	if GameState.args.has("seed"):
		c._rng.seed = int(GameState.args.seed)
	var j := c.make(k)
	# --corner=<name>: at that signal and no other.
	if GameState.args.has("corner"):
		for i in 20000:
			if c.spot(j).name == GameState.args.corner:
				break
			j = c.make(k)
		t.ok(c.spot(j).name == GameState.args.corner, "%s: at %s" % [k, GameState.args.corner])
	t.ok(c.spot(j).name != "", "%s: there is a place for it" % k)
	if c.spot(j).name == "":
		return
	print("  %s: %s" % [k, c.spot(j).name])
	c.take(j)
	t.ok(Forms.of(j, c.forms()) == Forms.only and Fit.job(j, "police", game), "%s: it is that form, and may be sent" % kind)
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
		var key: String = st.id + str(st.do)
		if GameState.args.has("steps") and key != last:
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last else 0
		last = key
		if same > (int(PoliceTrade.TOW_WAIT + PoliceTrade.TOW) + 10 if st.act[0] == "wait" else (90 if st.act[0] == "clock" else 12)):
			t.ok(false, "%s: stuck at %s: %s (in hand %s, %s)" % [k, st.id, st.do, c.hands.held, c.checks()])
			print("  the officer: directing %s, on post %s, looking at %s, %.1f m from the spot, at %s moving %s, window %s, frozen %s, in the car %s, on the ground %s" % [c.directing, c.in_post(), c.looking, p.global_position.distance_to(c.active.at), p.global_position, p.velocity, game.windows.open_ if game.windows.busy() else "none", p.frozen, p.truck != null, p.is_on_floor()])
			if c.post is HandPost:
				for m: Mate in Party.mates.values():
					print("  a mate's truck: %s" % [c.post.ways.map(func(w: Dictionary) -> Array: return w.lanes.keys().map(func(id: int) -> Array: return [id, HandPost.along(game.main.traffic.lane(id), m.truck_at.origin), Vector2(m.truck_at.origin.x, m.truck_at.origin.z).distance_to(Vector2(Traffic.along(game.main.traffic.lane(id).pts, game.main.traffic.lane(id).cum, HandPost.along(game.main.traffic.lane(id), m.truck_at.origin))[0].x, Traffic.along(game.main.traffic.lane(id).pts, game.main.traffic.lane(id).cum, HandPost.along(game.main.traffic.lane(id), m.truck_at.origin))[0].z))]))])
				print("  the lane: %s for %.0f s, staged %s, led %s, told %s, in it %s, waiting %s, %s" % [c._turn, c._turn_t, c._staged, game.main.traffic.led, c.post.says, [c.post.inside(0), c.post.inside(1)], c.post.queue, c.post.ways.map(func(w: Dictionary) -> Array: return w.lanes.keys().map(func(id: int) -> Array: return [id, w.lanes[id], w.clear[id], game.main.traffic.lane(id).cars.map(func(q: Traffic.Car) -> String: return "%.0f %.1f %s" % [q.s, q.v, q.trouble])]))])
			await pic("po_stuck_%s" % k)
			break
		await obey(st)
	if k == "gates":
		print("  struck by a train at each crossing: %s, the officer is at %d" % [game.main.railway.crossings.map(func(x: Dictionary) -> int: return x.hits), c.active.x])
	await wait(0.3)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [k, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	if k == "crash":
		t.ok(c.active.info.get("at_least", {}).size() > 0, "crash: the report has a speed from the skid marks")
		await _page("Report", "crash_report")
	var said: String = c.active.get("truth", "") if k == "crash" else ""
	if k == "crash":
		t.ok(said in c.choices(), "crash: the cause can be picked")
	if GameState.args.has("steps") and c.post:
		print("    %d through, %.1f s each, lines %s" % [c.post.passed, c.post.average(), c.post.queue])
	var r := c.close(said)
	print("  %s: %d of 100, %d stars, %.1f minutes %s" % [kind, r.total, r.stars, r.minutes, r.notes])
	t.ok(r.total >= 75, "%s: by the walk-through it is good work (%d)" % [k, r.total])
	t.ok(c.active.is_empty() and game.main.traffic.officers.is_empty() and game.main.traffic.paddles.is_empty(), "%s: filed, and the street has nobody left in it" % k)
	c.vest = false
	c.car.stock.vest = 1


func look_at(at: Vector3) -> void:
	var d := at - p.global_position - Vector3(0, p.cam.position.y, 0)
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame


## A key as a player presses it: the engine hands it to whoever listens.
func key(action: String) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = Keys.of(action) as Key
		e.pressed = down
		t.get_viewport().push_input(e)
	await t.get_tree().physics_frame


func stand_by(at: Vector3, from: Vector3) -> void:
	from.y = game.main.world.ground(from, at.y - 1.0, at.y + 2.0) + 0.05
	p.global_position = from
	p.velocity = Vector3.ZERO
	await look_at(at)


## From where a place is reached: behind the car for what is on it, else a step back towards the player.
func from_(at: Vector3) -> Vector3:
	var q := c.car.to_local(at)
	if absf(q.x) < 1.3 and absf(q.z) < 4.0:
		return c.car.to_global(Vector3(q.x, 0, 4.4)) if q.z > 1.5 else c.car.to_global(Vector3(-2.3 if q.x < 0.0 else 2.3, 0, q.z))
	var d := (p.global_position - at) * Vector3(1, 0, 1)
	return at + (d.normalized() if d.length() > 0.2 else Vector3.RIGHT) * 1.7


func press(at: Vector3, second := false) -> void:
	var from := from_(at)
	var hit: bool = not second and c.hands.rolling and await _from_here()
	var id: String = c.helper.step.id
	for i in 24:
		if hit:
			break
		await stand_by(at, from)
		p._find()
		hit = p.target != null and (p.target == c.helper.step.at if c.helper.step.get("at") is Usable else p.target.global_position.distance_to(at) < 1.1) and (p.target.second if second else p.target.act).is_valid()
		if hit:
			break
		if i % 8 == 3:
			await wait(2.0 + i / 4.0)    # somebody may be driving over it, or waiting on it
		if c.helper.step.is_empty() or c.helper.step.id != id:
			return
		from = at + (from - at).rotated(Vector3.UP, PI / 4.0)
	t.ok(hit, "%s: something to press at %s, found %s" % [kind, c.helper.step.id, Usable.say(p.target.label) if p.target else "nothing"])
	if hit:
		(p.target.second if second else p.target.act).call()
	await t.frames(1)


## With the wheel on the ground every step counts. So a player whose crosshair meets a pole beside the car doesn't walk round
## it: they point at another part of the car from where they stand.
func _from_here() -> bool:
	var u := c.helper.step.get("at") as Usable
	if u == null:
		return false
	for z: float in [0.0, 1.0, -1.0, 2.0, -2.0]:
		await look_at(u.to_global(Vector3(0, 0, z)))
		p._find()
		if p.target == u and u.act.is_valid():
			return true
	return false


func obey(st: Dictionary) -> void:
	var at := Vector3.ZERO
	if st.at is Vector3:
		at = st.at
	elif st.at is Node3D and is_instance_valid(st.at):
		at = st.at.global_position
	var id: String = st.id
	match st.act[0]:
		"drive":
			await c.go_to(c.active)
			await wait(0.5)
			return
		"stop", "go", "walk":
			await look_at(at)
			var late: bool = kind == "dark" and c.active.info.run > PoliceTrade.RUN - 25.0
			if late:
				# The power comes back in the very moment the key for GO goes down, which is the key for the keys as well.
				c.active.info.run = PoliceTrade.RUN
			await t.frames(2)
			t.ok(not late or c.active.info.over, "%s: the power is back" % kind)
			var tool: String = Kit.tool
			await key("police_go" if late else "police_" + st.act[0])
			if Kit.tool != tool:
				t.ok(false, "%s: the key for %s picks a tool as well: %s, directing %s, relieved %s, frozen %s" % [kind, st.act[0], Kit.tool, c.hands.directing, c.active.info.over, p.frozen])
			if not seen.has(kind + st.act[0]):
				await t.frames(12)
				await once(st.act[0])
				await _above("%s_above" % st.act[0])
			return
		"wait":
			await wait(1.0)
			await once(id)
			return
		"put":
			await stand_by(at, at + (p.global_position - at).normalized() * 1.7)
			c.hands._put_down()
			await t.frames(1)
			await once("put")
			return
		"photo", "lights":
			await press(at, true)
			return
		"clock":
			for q: Traffic.Car in game.main.traffic.cars:
				if not c._logged.has(q.uid) and q.v > 3.0 and q.pos.distance_to(p.global_position) < 90.0 and q.pos.distance_to(p.global_position) > 8.0:
					await look_at(q.pos + Vector3(0, 0.8, 0))
					await once("clock")
					await key("work")
					return
			await wait(1.0)
			return
		"use", "wear":
			if id.begins_with("to_"):
				# Walked, not jumped: the wheel counts metres.
				var d := (at - p.global_position) * Vector3(1, 0, 1)
				var n := maxi(1, int(maxf(0.0, d.length() - 2.4) / 0.25))
				for i in n:
					p.global_position += d.normalized() * maxf(0.0, d.length() - 2.4) / n
					p.global_position.y = game.main.world.ground(p.global_position, p.global_position.y, p.global_position.y + 1.5) + 0.03
					await t.get_tree().physics_frame
			await press(at)
			await once(id)
			return
	match id:
		"out":
			c.car.get_out()
			await t.frames(2)
		"stand":
			p.global_position = at - Vector3(0, 0.95, 0)
			p.velocity = Vector3.ZERO
			await wait(0.4)
		"gun":
			await key("meter")
			await wait(0.2)
			t.ok(c.hands._gun.visible, "the radar is in the hand")
		"torch":
			p._torch.visible = true
		"ambulance":
			c.request_ambulance(c.scene_at(), "neck pain after a crash" if c.form() != "unwell" else "chest")
		"tow":
			c.request_tow(c.scene_at())
		"write":
			await _page("Report", "report_%s" % kind)
			c.write_up()
		_:
			t.ok(false, "%s: nobody knows how to do %s" % [kind, id])
	await t.frames(1)


func _above(name_: String) -> void:
	var at: Vector3 = p.global_position
	await view("po_%s_%s" % [kind, name_], at + Vector3(16, 15, 16), at, 62.0)
