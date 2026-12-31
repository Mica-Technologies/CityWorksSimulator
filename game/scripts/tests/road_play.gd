class_name RoadPlay
extends RefCounted
## The road crew's trade, played through in the city by its own walk-through: `road` is a pothole from the yard to the
## report, `road_sign` a stop sign, `road_paint` the painted jobs, `road_cut` cracks and a loop, `road_more` the rest,
## `road_forms` and `road_debris` the other forms of the calls a new player gets,
## and `road_day` what goes wrong, saving and the pages. Only what the walk-through says is done. --steps prints it.

const SPEED := 6.0

var t: Node
var game: Game
var p: Player
var c: RoadCrew
var kind := ""
var seen := {}


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.road


func road() -> void:
	t.ok(game.truck is RoadTruck and c.base().gap(game.truck.global_position) < 1.0, "the truck stands in the yard")
	await wait(0.6)
	var y := c.truck
	await view("ro_yard", y.to_global(Vector3(-6.0, 2.6, -8.0)), y.to_global(Vector3(0, 1.4, 0)), 55.0)
	await job("pothole")


func road_sign() -> void:
	await job("signdown")


func road_paint() -> void:
	for k: String in ["crosswalk", "stencil", "centre", "lanes"]:
		await _one(k)


func road_cut() -> void:
	for k: String in ["cracks", "loopcut"]:
		await _one(k)


func road_more() -> void:
	await job("potholes")


## The other forms of the calls a new player gets most: each has its own moves.
func road_forms() -> void:
	for f: String in RoadCrew.FORMS.signdown:
		await job("signdown:" + f)
	for f: String in RoadCrew.FORMS.pothole:
		await job("pothole:" + f)


func road_debris() -> void:
	await job("debris")
	for f: String in RoadCrew.FORMS.debris:
		await job("debris:" + f)
	await _no_cover()
	for q: String in ["cracks:joint", "cracks:across", "crosswalk:lines", "stencil:limit"]:
		await job(q)


## Out in the lane with the truck somewhere else: that is what goes wrong with this one. And a call that comes back
## half done has the rest of it lying there, and no more.
func _no_cover() -> void:
	var j := c.make(Forms.ask("debris:boards"))
	Forms.only = "*"
	c.take(j)
	await c.go_to(j)
	await wait(0.3)
	t.ok(c.covers() and c.litter.size() == 4, "boards: the truck is where it belongs, and four of them lie there")
	c.truck.mode = "caution"
	c._take_up(0)
	t.ok(not c.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "behind the truck there is nothing to blame")
	c.grab("blower")
	t.ok(c.hands.held == "scrap_board", "with boards in hand no tool is taken")
	c.truck.global_position = c.at_(9.0, 2.0)
	t.ok(not c.covers(), "past the work it covers nobody")
	c._take_up(1)
	t.ok(c.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "without the truck behind them it is blamed")
	t.ok(c.hands.count == 2 and not c.work_done(), "two boards under the arm, two to go")
	c.grab("scrap")
	t.ok(c.hands.held == "", "and onto the rack")
	c.give_up()
	t.ok(c.litter.is_empty(), "given up: nothing is left of it")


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


## A picture the first time something is done in a job.
func once(what: String) -> void:
	if not seen.has(kind + what):
		seen[kind + what] = true
		await t.pic("ro_%s_%s" % [kind, what])


func job(k: String) -> void:
	kind = k
	k = Forms.ask(k)
	var form := Forms.only
	Kit.reset()                      # the truck was filled up last night
	if GameState.args.has("seed"):
		c._rng.seed = int(GameState.args.seed)
	var from := Time.get_ticks_msec()
	var j := c.make(k)
	Forms.only = "*"
	t.ok(Forms.of(j, c.forms()) == form and Fit.job(j, "road", game), "%s: it is that form, and may be sent" % kind)
	t.ok(c.spot(j).name != "", "%s: there is a place for it" % kind)
	print("  %s: %s, planned in %d ms" % [kind, c.spot(j).name, Time.get_ticks_msec() - from])
	if c.spot(j).name == "":
		return
	c.take(j)
	t.ok(not c.ready_to_close(), "%s: not finished before it is begun" % kind)
	c.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	for n in 700:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty() or st.id == "report":
			break
		var key: String = st.id + str(st.do)
		if GameState.args.has("steps") and key != last:
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last else 0
		last = key
		if same > 26:
			t.ok(false, "%s: stuck at %s: %s (%s, in hand %s, load %.4f, %s)" % [kind, st.id, st.do, c.card_line(c.active), c.hands.held, c.hands.load_, c.checks()])
			await t.pic("ro_stuck_%s" % kind)
			break
		await obey(st)
	await wait(0.4)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [kind, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	var mid: Vector3 = c.at_(float(RoadCrew.LONG[k]) / 2.0, 1.8) if k != "signdown" else c.sign_.global_position
	var back: Vector3 = c.at_(-6.5, 1.6) if k != "signdown" else c.sign_.global_position + c.sign_.out * 5.0
	await view("ro_%s_done" % k, back + Vector3(0, 1.9, 0), mid + Vector3(0, 0.1 if k != "signdown" else 1.6, 0), 55.0)
	var r := c.close("")
	print("  %s: %d of 100, %d stars, %.1f minutes %s" % [kind, r.total, r.stars, r.minutes, r.notes])
	t.ok(r.total >= 80, "%s: by the walk-through it is good work (%d)" % [kind, r.total])
	t.ok(c.active.is_empty() and c.zone == null, "%s: it is filed" % kind)


func stand_by(at: Vector3, from: Vector3) -> void:
	from.y = game.main.world.ground(from, at.y - 1.0, at.y + 2.0) + 0.05
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := at - from - Vector3(0, p.cam.position.y, 0)
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame


## Presses use at something, as a player would.
func press(at: Vector3, from: Vector3, what: String) -> void:
	var hit := false
	# The tools on the truck hang close together, and only the one that is wanted counts. A step to the side does where a
	# pole or a tree by the kerb is in the way.
	var rack := what.begins_with("get_") or what.begins_with("put_")
	var sides: Array[float] = [0.0]
	if rack:
		sides = [0.0, 0.3, -0.3, 0.6, -0.6]
	# Somebody may be driving by just there.
	for i in 8:
		for a in sides:
			await stand_by(at, at + (from - at).rotated(Vector3.UP, a))
			p._find()
			hit = p.target != null and p.target.act.is_valid() and (not rack or p.target.global_position.distance_to(at) < 0.1)
			if hit:
				break
		if hit:
			break
		await wait(2.0)
		if i % 2 == 1:
			# Or stand there: from each side in turn.
			from = at + (from - at).rotated(Vector3.UP, PI if i % 4 == 1 else PI / 2.0) if what.begins_with("in_") else from
	t.ok(hit, "%s: something to press at %s: %s" % [kind, what, Usable.say(p.target.label) if p.target else "nothing"])
	if hit:
		p.target.act.call()
	await t.frames(1)


## From which side of the truck a place on it is reached.
func beside(at: Vector3) -> Vector3:
	var q := c.truck.to_local(at)
	if q.z > 3.0:
		return c.truck.to_global(Vector3(q.x, 0, 4.7))
	return c.truck.to_global(Vector3(2.35 if q.x > 0.4 else -2.35, 0, q.z))


## Puts a machine's working end on a place, facing a way.
func push_to(at: Vector3, dir: Vector3) -> void:
	var yaw := atan2(-dir.x, -dir.z)
	var b := Basis(Vector3.UP, yaw)
	var o: Vector3 = RoadHands.PUSHED[c.hands.held]
	var to := at - b * (o + Vector3(0, 0, -RoadHands.AHEAD))
	to.y = game.main.world.ground(to, at.y, at.y + 1.5) + 0.02
	p.global_position = to
	p.velocity = Vector3.ZERO
	p.face(yaw, -0.45)
	c.hands.yaw = yaw


func obey(st: Dictionary) -> void:
	var h := c.hands
	var id: String = st.id
	var at := Vector3.ZERO
	if st.at is Vector3:
		at = st.at
	elif st.at is Node3D:
		at = st.at.global_position
	if id == "drive":
		await c.go_to(c.active)
		await wait(0.3)
		return
	if id == "out":
		c.truck.get_out()
		await t.frames(2)
		return
	if id.begins_with("get_") or id.begins_with("put_") or id in ["board", "scoop"]:
		var was := h.held
		var was_mode := c.truck.mode
		await press(at, beside(at), id)
		if id == "board" and c.truck.mode == was_mode or id != "board" and id != "scoop" and h.held == was and not RoadTruck.HOLDS.has(was):
			await t.pic("ro_miss_%s" % id)
		await once(id)
		return
	if id.begins_with("set_"):
		# Whoever walks by may be in front of the mark just then: wait a moment, or step to the side.
		var left := c.zone.missing().size()
		for a: float in [0.0, 0.0, 0.5, -0.5, 1.0, -1.0]:
			await stand_by(at - Vector3(0, 0.3, 0), at + (c.ahead_() * 1.6).rotated(Vector3.UP, a))
			c.hands._unhandled_input(_use())
			await t.frames(1)
			if c.zone.missing().size() < left:
				break
			print("    %s: in the way: %s" % [id, Usable.say(p.target.label) if p.target else "nothing to point at"])
			await wait(1.0)
		if c.zone.missing().is_empty():
			var a := c.at_(-15.0, 0.4) + Vector3(0, 3.2, 0)
			await view("ro_%s_zone" % kind, a, c.at_(2.0, 1.5), 62.0)
			var m: Dictionary = c.zone.marks[0]
			await view("ro_%s_warn" % kind, m.at + m.face * 6.0 - c.ahead_().cross(Vector3.UP) * 2.0 + Vector3(0, 1.4, 0), m.at + Vector3(0, 1.1, 0), 55.0)
			t.ok(c.zone.lane >= 0, "%s: the lane is closed to cars" % kind)
		return
	if id.begins_with("in_") or id.begins_with("up_") or id in ["wreck", "loose"]:
		var from := at + (p.global_position - at).normalized() * Vector3(1.6, 0, 1.6)
		if id == "in_cone":
			# From the middle of the street, clear of the truck.
			from = at - c.ahead_().cross(Vector3.UP) * 1.5
		elif from.distance_to(at) < 0.8:
			from = at + Vector3(1.5, 0, 0)
		await press(at, from, id)
		return
	match id:
		"dig":
			await stand_by(at, at - c.ahead_() * 1.4)
			h._swing = 0.0
			h.force = true
			for i in 3:
				await t.get_tree().physics_frame
			h.force = false
			await wait(0.3)
			await once(id)
		"turn":
			await stand_by(at, at + c.sign_.out * 1.5)
			p._find()
			t.ok(p.target == st.at, "%s: the loose sign can be pointed at: %s" % [kind, Usable.say(p.target.label) if p.target else "nothing"])
			await once(id)
			(st.at as Usable).second.call()
			await t.frames(1)
		"blow", "tack":
			await stand_by(at, at - c.ahead_() * 1.3)
			h.force = true
			fast(true)
			for i in 40:
				await t.get_tree().physics_frame
			fast(false)
			await once(id)
			h.force = false
			await t.frames(1)
		"drop":
			await stand_by(at, at - c.ahead_() * 1.4)
			h._swing = 0.0
			h.force = true
			for i in 3:
				await t.get_tree().physics_frame
			h.force = false
			await wait(0.3)
			await once(id)
		"press":
			h.force = true
			fast(true)
			var hole: RoadPatch = c._near_patch(at, 0.5)
			for u in range(-4, 5):
				push_to(hole.to_global(Vector3(0.18 * (u % 2), 0, -u * 0.08)), c.ahead_())
				for i in 9:
					await t.get_tree().physics_frame
			# A wide hole reaches farther than that: then where the walk-through points.
			push_to(at, c.ahead_())
			for i in 30:
				await t.get_tree().physics_frame
			fast(false)
			await once(id)
			h.force = false
			await t.frames(1)
		"spray":
			var pan: RoadPanel = null
			for q in c.panels:
				if q.laid:
					pan = q
			await stand_by(pan.global_position, pan.global_position - c.ahead_() * 1.3)
			h.force = true
			fast(true)
			for i in 30:
				var b := pan.bare()
				await stand_by(b, b - c.ahead_() * 1.3)
				for k in 8:
					await t.get_tree().physics_frame
				if pan.covered() > 0.97:
					break
				if i == 6:
					fast(false)
					await once(id)
					fast(true)
			fast(false)
			h.force = false
			await t.frames(1)
		"lay", "shift", "lift", "stand":
			await stand_by(at, at - c.ahead_() * 1.4 if c.sign_ == null else at + c.sign_.out * 1.4)
			h._since = 1.0
			h._unhandled_input(_use())
			await t.frames(1)
			await once(id)
		"hang":
			await stand_by(at, at + c.sign_.out * 1.6)
			h._since = 1.0
			h._unhandled_input(_use())
			await t.frames(1)
			await once(id)
		"stub", "bolt":
			await stand_by(at, at + c.sign_.out * 1.4)
			p._find()
			t.ok(p.target == st.at, "%s: %s can be pointed at: %s" % [kind, id, Usable.say(p.target.label) if p.target else "nothing"])
			await once(id)
			(st.at as Usable).second.call()
			await t.frames(1)
		"strike":
			await stand_by(at, at + c.sign_.out * 1.1)
			h.force = true
			fast(true)
			for i in 40:
				await t.get_tree().physics_frame
			fast(false)
			await once(id)
			h.force = false
		"fill":
			await stand_by(at, beside(at))
			p._find()
			t.ok(p.target != null and p.target.second.is_valid(), "%s: the striper can be filled" % kind)
			if p.target and p.target.second.is_valid():
				p.target.second.call()
		"stripe":
			await _stripe()
		"dry":
			await wait(8.0)
		_:
			if id.begins_with("slot_"):
				await _along(id.trim_prefix("slot_"))
			else:
				t.ok(false, "%s: nobody knows how to do %s" % [kind, id])
				c.helper._seen[id] = true
				await t.frames(2)


func _use() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = Keys.of("use")
	e.keycode = Keys.of("use")
	e.pressed = true
	return e


## Pushes the striper along at a walk, letting go in the gaps.
func _stripe() -> void:
	var s := c.strips[0]
	var from := s.next_bare()
	var u := maxf(0.0, from - 0.05)
	var dt := 1.0 / 60.0
	push_to(s.at(u)[0], s.at(u)[1])
	for i in 4:
		await t.get_tree().physics_frame
	c.hands.force = true
	fast(true)
	var n := 0
	while u < s.length and (s.wanted(clampi(int(u / RoadStrip.CELL), 0, s.thick.size() - 1)) or u < from + 0.1):
		push_to(s.at(u)[0] + (s.at(u)[1] as Vector3).cross(Vector3.UP) * 0.008 * sin(u * 0.8), s.at(u)[1])
		await t.get_tree().physics_frame
		u += 1.08 * dt
		n += 1
		if n == 420:
			fast(false)
			await once("stripe")
			await view("ro_%s_striper" % kind, p.global_position + c.ahead_() * 3.4 + c.ahead_().cross(Vector3.UP) * 2.4 + Vector3(0, 1.5, 0), p.global_position + c.ahead_() * 0.8 + Vector3(0, 0.5, 0), 50.0)
			fast(true)
	c.hands.force = false
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	fast(false)


## Works a tool along a slot from cell to cell.
func _along(tool: String) -> void:
	var s := c.slots[0]
	var i := s.stages.find(tool)
	var h := c.hands
	fast(true)
	var n := 0
	for k in s.cells.size():
		if s.stage[k] != i:
			continue
		var at: Vector3 = s.cells[k][0]
		var dir: Vector3 = s.cells[k][1]
		for f in 90:
			if RoadHands.PUSHED.has(tool):
				push_to(at, dir)
			else:
				if f % 6 == 0:
					await stand_by(at, at - c.ahead_() * 1.3)
			h.force = true
			await t.get_tree().physics_frame
			if s.stage[k] != i:
				break
		n += 1
		if n == 20:
			fast(false)
			await once(tool)
			fast(true)
	h.force = false
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	fast(false)
	await once(tool + "_end")


# ---------------------------------------------------------------- what goes wrong, and the day

func road_day() -> void:
	kind = "day"
	# Work without a zone is blamed, and what is done badly costs.
	var j := Forms.plain(c, "pothole")
	c.take(j)
	await c.go_to(j)
	await wait(0.3)
	t.ok(c.zone != null and c.patches.size() == 1, "the hole is there")
	c.grab("shovel")
	t.ok(c.hands.held == "shovel", "the shovel is in hand")
	c.grab("blower")
	t.ok(c.hands.held == "shovel", "and nothing else goes in it")
	c.grab("mix")
	t.ok(c.hands.load_ > 0.0, "hot asphalt on the shovel")
	var hole := c.patches[0]
	c._worked("shovel", hole.global_position, c.ahead_(), 0.02)
	var blames: Array = c.active.deeds.filter(func(d: Array) -> bool: return d[0] == "blame").map(func(d: Array) -> String: return d[1][1])
	t.ok(blames.size() == 2, "no cones and a dark board are blamed: %s" % [blames])
	t.ok(c.active.info.poor.size() == 2, "and so is asphalt on dirt: %s" % [c.active.info.poor])
	c.hands.lay_down()
	t.ok(c.hands.held == "" and c.hands.lying.size() == 1 and not c.packed(), "a tool on the ground is not on the truck")
	c.give_up()
	t.ok(c.truck.all_back() and c.hands.lying.is_empty() and c.zone == null, "given up: everything is back")
	# The career is kept and comes back.
	c.practice = false
	c.holes = 7
	c.painted = 120.5
	c.signs = 3
	var kept: Dictionary = JSON.parse_string(JSON.stringify(c._more()))
	c._bring_back({})
	t.ok(c.holes == 0, "a new career starts from nothing")
	c._bring_back(kept)
	t.ok(c.holes == 7 and c.signs == 3 and is_equal_approx(c.painted, 120.5), "the career comes back")
	c.practice = true
	for k: String in RoadCrew.KINDS:
		var got := 0
		for i in 6:
			if c.spot(c.make(k)).name != "":
				got += 1
		t.ok(got >= 5, "%s: %d of 6 places" % [k, got])
	for name_: String in ["Jobs", "Map", "Guide"]:
		game.windows._tab = name_
		game.windows.show_("tablet")
		await t.frames(6)
		await t.pic("ro_page_%s" % name_.to_lower())
	game.windows.close()
