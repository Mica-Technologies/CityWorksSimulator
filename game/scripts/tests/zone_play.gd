class_name ZonePlay
extends RefCounted
## The work zone crew's trade, played through in the city by its own walk-through: `zone` sets a zone out from the yard
## to the report, puts right what the night crew left, takes one down and shields a crew that moves; `zone_b` flags,
## with little traffic and with a lot. Only what the walk-through says is done. --steps prints it, --only= does one kind.

const SPEED := 5.0

var t: Node
var game: Game
var p: Player
var c: ZoneCrew
var kind := ""
var seen := {}


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.zone


func zone() -> void:
	t.ok(game.truck is ZoneTruck and c.base().gap(game.truck.global_position) < 1.0, "the truck stands in the yard")
	await wait(0.6)
	var y := c.truck
	await view("zn_yard", y.to_global(Vector3(-6.0, 2.6, -8.0)), y.to_global(Vector3(0, 1.4, 0)), 55.0)
	await view("zn_bed", y.to_global(Vector3(-4.6, 2.9, 6.0)), y.to_global(Vector3(0, 1.2, 1.0)), 60.0)
	y.fold()
	await wait(3.0)
	await view("zn_tma", y.to_global(Vector3(-5.5, 2.2, 9.0)), y.to_global(Vector3(0, 1.0, 4.5)), 60.0)
	y.fold()
	for k: String in ["onelane", "lane", "shift", "walk", "inspect", "takedown", "mobile"]:
		await _one(k)
	for f: String in ZoneCrew.FORMS.inspect:
		await _one("inspect:" + f)


func zone_b() -> void:
	for k: String in ["flag", "flag_busy", "flag:ambulance", "flag:uneven"]:
		await _one(k)


func _one(k: String) -> void:
	if not GameState.args.has("only") or GameState.args.only == k:
		await job(k)


func fast(on: bool, by := SPEED) -> void:
	Engine.time_scale = by if on else 1.0
	Engine.physics_ticks_per_second = int(60 * by) if on else 60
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


## A picture the first time something is done in a job.
func once(what: String) -> void:
	if not seen.has(kind + what):
		seen[kind + what] = true
		await t.pic("zn_%s_%s" % [kind, what])


func job(k: String) -> void:
	kind = k
	k = Forms.ask(k)
	if GameState.args.has("seed"):
		c._rng.seed = int(GameState.args.seed)
	var j := c.make(k)
	t.ok(j.has("edge"), "%s: there is a place for it" % k)
	if not j.has("edge"):
		return
	c.take(j)
	t.ok(not c.ready_to_close(), "%s: not finished before it is begun" % k)
	c.helper.turn(true)
	await t.frames(4)
	print("  %s: %s, %s" % [k, j.app, j.spot])
	var last := ""
	var same := 0
	var end := Dice.msec() + 240000
	while Dice.msec() < end:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty():
			await t.frames(1)
			continue
		if st.id == "report":
			break
		var key: String = st.id + str(st.do)
		if GameState.args.has("steps") and key != last:
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last and st.act[0] != "wait" and not st.id.begins_with("set_") and not st.id.begins_with("in_") else 0
		last = key
		if same > 20:
			t.ok(false, "%s: stuck at %s: %s (in hand %s, %s)" % [k, st.id, st.do, c.hands.held, c.checks()])
			await t.pic("zn_stuck_%s" % k)
			break
		await obey(st)
	fast(false)
	await wait(0.4)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [k, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	var r := c.close("")
	print("  %s: %d of 100, %d stars, %.1f minutes %s" % [k, r.total, r.stars, r.minutes, r.notes])
	t.ok(r.total >= 85, "%s: by the walk-through it is good work (%d)" % [k, r.total])
	t.ok(c.active.is_empty() and game.main.traffic.flags.is_empty(), "%s: it is filed, and the street is open" % k)


func stand_by(at: Vector3, from: Vector3) -> void:
	from.y = game.main.world.ground(from, at.y - 1.0, at.y + 2.0) + 0.05
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := at - from - Vector3(0, p.cam.position.y, 0)
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame


## Presses use at something, as a player would, from whichever side it can be reached: a step to the side where a pole or
## a tree by the kerb is in the way, and then all the way round.
const SIDES := [0.0, 0.3, -0.3, 0.6, -0.6, PI / 3.0, 2.0 * PI / 3.0, PI, 4.0 * PI / 3.0, 5.0 * PI / 3.0]


func press(at: Vector3, from: Vector3, what: String, second := false) -> void:
	var hit := false
	# The racks on the truck stand close together: from the side the next one is met first.
	var rack := what.begins_with("get_") or what.begins_with("put_")
	for a: float in SIDES:
		await stand_by(at, at + (from - at).rotated(Vector3.UP, a))
		p._find()
		hit = p.target != null and (p.target.second if second else p.target.act).is_valid() and (not rack or p.target.global_position.distance_to(at) < 0.1)
		if hit:
			break
		await wait(0.3)
	t.ok(hit, "%s: something to press at %s: %s" % [kind, what, Usable.say(p.target.label) if p.target else "nothing"])
	if hit:
		(p.target.second if second else p.target.act).call()
	await t.frames(1)


## From which side of the truck a place on it is reached.
func beside(at: Vector3) -> Vector3:
	var q := c.truck.to_local(at)
	if q.z > 3.0:
		return c.truck.to_global(Vector3(q.x, 0, q.z + 1.6))
	return c.truck.to_global(Vector3(2.35 if q.x > 0.4 else -2.35, 0, q.z))


func key(action: String) -> void:
	for down: bool in [true, false]:
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				var k: InputEventKey = e.duplicate()
				k.pressed = down
				Input.parse_input_event(k)
				break
		await t.frames(2)


func obey(st: Dictionary) -> void:
	var id: String = st.id
	var at := Vector3.ZERO
	if st.at is Vector3:
		at = st.at
	elif st.at is Node3D:
		at = st.at.global_position
	if id == "drive":
		await c.go_to(c.active)
		await wait(0.3)
		await _over("start")
		return
	if id in ["out", "step"]:
		if c.truck.driver:
			c.truck.get_out()
		await t.frames(2)
		return
	if id.begins_with("get_") or id.begins_with("put_") or id in ["board", "off", "down", "up", "fold"]:
		await press(at, beside(at), id)
		if id in ["down", "up", "fold"]:
			await wait(3.0)
		await once(id)
		return
	if id.begins_with("set_"):
		# The outline of where it goes: from some way off, and close enough to turn green.
		await stand_by(at + Vector3(0, 0.4, 0), at - c.zone.ahead_() * 7.0)
		await t.frames(3)
		await once("far_" + id)
		await stand_by(at - Vector3(0, 0.3, 0), at - c.zone.ahead_() * 2.4)
		await t.frames(3)
		await once("near_" + id)
		await stand_by(at - Vector3(0, 0.3, 0), at - c.zone.ahead_() * 1.6)
		c.hands._since = 1.0
		c.hands._unhandled_input(_use())
		await t.frames(1)
		await once(id)
		if c.zone.missing().is_empty():
			await _over("zone")
			var m: Dictionary = c.zone.marks[0]
			await view("zn_%s_warn" % kind, m.at + m.face * 6.0 - c.zone.ahead_().cross(Vector3.UP) * 2.0 + Vector3(0, 1.4, 0), m.at + Vector3(0, 1.1, 0))
			t.ok(c.active.app in ["walk", "shoulder", "edge"] or c.zone.lane >= 0, "%s: the cars know" % kind)
			await wait(6.0)
			await _over("cars")
		return
	if id.begins_with("in_") or id in ["wrong", "loose", "stand"]:
		await once("before_" + id)
		await press(at, at + c.zone.ahead_() * 1.5, id)
		return
	match id:
		"face":
			var way: Vector3 = c.zone.ahead_()
			for m in c.zone.marks:
				if m.node and m.at.distance_to(Vector3(at.x, m.at.y, at.z)) < 1.0:
					way = m.face
			await press(at, at + way * 1.9, id, true)
			await once(id)
		"post":
			var way := 1.0 if int(c.active.end) == 0 else -1.0
			await stand_by(at - c.zone.ahead_() * way * 12.0 + Vector3(0, 1.4, 0), at)
			await wait(0.4)
			await once("post")
		"palm", "wave":
			await stand_by(at, p.global_position)
			await key("use")
			await once(id)
		"slow", "stop":
			await key("work")
			await wait(0.4)
			await once(id)
		"give", "ask": await key("next_key")
		"hold", "flow":
			fast(true, 3.0)
			for i in 30:
				await t.get_tree().physics_frame
			fast(false)
			await once(id)
			if not seen.has(kind + "queue") and c.watch and c.watch.rules[c.active.end].queue > 3:
				await once("queue")
				await _over("flagging")
		"in":
			c.truck.put(c.at_(float(ZoneCrew.SPOTS[c.active.info.spot]) - 30.0, 7.1), c.ahead_())
		"park":
			c.truck.put(at, c.ahead_())
			await wait(0.3)
			await once(id)
		"stay":
			await wait(1.0)
			await once(id)
		_:
			t.ok(false, "%s: nobody knows how to do %s" % [kind, id])
			c.helper._seen[id] = true


## The whole of it from above, and as a driver sees it.
func _over(what: String) -> void:
	if not is_instance_valid(c.zone):
		return
	await view("zn_%s_%s" % [kind, what], c.zone.at_(-42.0, -6.0) + Vector3(0, 13.0, 0), c.zone.at_(4.0, 1.5), 62.0)
	await view("zn_%s_%s_road" % [kind, what], c.zone.at_(ZonePlan.start(c.zone.g) - 22.0, 1.6) + Vector3(0, 1.5, 0), c.zone.at_(0.0, 1.6) + Vector3(0, 0.6, 0), 50.0)


func _use() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = Keys.of("use")
	e.keycode = Keys.of("use")
	e.pressed = true
	return e
