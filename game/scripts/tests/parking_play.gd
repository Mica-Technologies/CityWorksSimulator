class_name ParkingPlay
extends RefCounted
## Parking enforcement played through in the city by its own walk-through, with the player's own eyes and hands: `tickets` does
## the calls and the meters, `tickets_forms` their other forms, `tickets_b` the time limits, the cleaning side and the rest, and `tickets_wrong` does things that an
## officer should not. Only what the walk-through says is done in the first two. --steps prints it, --only= does one kind.

var t: Node
var game: Game
var p: Player
var c: ParkingTrade
var kind := ""
var at_last := "nothing"             # what was pointed at


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.enforcement


func tickets() -> void:
	t.ok(game.crew == c and c.base().gap(game.truck.global_position) < 1.0, "the car stands in the yard")
	for k: String in ["hydrant", "driveway", "bus", "double", "meters"]:
		await _one(k)


## The other forms of the first calls.
func tickets_forms() -> void:
	for k: String in ParkingTrade.FORMS:
		for f: String in ParkingTrade.FORMS[k]:
			await _one(k + ":" + f)
	# A ticket for a stolen car, or at a dead meter, is canceled.
	for k: String in ["driveway:stolen", "meters:broken"]:
		if GameState.args.has("only") or not begin(k):
			continue
		var i: Dictionary = c.active.info
		var q: Dictionary = c.car(i.of) if k == "driveway:stolen" else c.present().filter(func(o: Dictionary) -> bool: return o.has("dead"))[0]
		c.read(q)
		c.picture(q, Transform3D(Basis.IDENTITY, c._middle(q) + Vector3(0, 0, 4)))
		c.print_(q, "driveway" if k == "driveway:stolen" else "meter")
		c.glass_(q)
		t.ok(not i.tickets[q.id].right and not c.ready_to_close(), "%s: that ticket won't stand, and the job isn't done" % k)
		c.give_up()
	# Whoever would rather write a ticket than ask may do so: the driver leaves all the same.
	if not GameState.args.has("only") and begin("hydrant:driver"):
		var q: Dictionary = c.car(c.active.info.of)
		c.read(q)
		c.print_(q, "hydrant")
		c.glass_(q)
		t.ok(c.active.info.tickets[q.id].right and not c.can_tow(q) and c.ready_to_close(), "hydrant:driver: a ticket is right too, and no tow truck is needed: %s" % [c.checks()])
		c.give_up()


func tickets_b() -> void:
	for k: String in ["limit", "marks", "clean", "access", "round"]:
		await _one(k)


func _one(k: String) -> void:
	if not GameState.args.has("only") or GameState.args.only == k:
		await job(k)


func fast(on: bool) -> void:
	Engine.time_scale = 5.0 if on else 1.0


## Takes a job of a kind. False when there is none.
func begin(k: String) -> bool:
	kind = k
	if GameState.args.has("seed"):
		c._rng.seed = int(GameState.args.seed)
	game.main.sky.weather = SkyDome.CLEAR
	var j := c.make(Forms.ask(k))
	t.ok(Forms.of(j, c.forms()) == Forms.only and Fit.job(j, "parking", game), "%s: it is that form, and may be sent" % k)
	t.ok(j.has("edge"), "%s: there is a place for it" % k)
	if not j.has("edge"):
		return false
	c.take(j)
	t.ok(not c.ready_to_close(), "%s: not finished before it is begun" % k)
	print("  %s: %s, %d cars, a sign covered: %s" % [k, j.spot, c.present().size(), not j.info.bags.is_empty()])
	return true


func job(k: String) -> void:
	if not begin(k):
		return
	c.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	var end := Dice.msec() + 400000
	while Dice.msec() < end:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty():
			await t.frames(1)
			continue
		# In the rain nobody sweeps, and there is nothing left but the report.
		if st.id in ["report", "off"]:
			break
		if GameState.args.has("steps") and st.id != last:
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if st.id == last and st.id != "gone" else 0
		last = st.id
		if same > 12:
			t.ok(false, "%s: stuck at %s: %s, pointing at %s %s (%s)" % [k, st.id, st.do, at_last, st.at, c.checks()])
			await t.pic("pk_stuck_%s" % k)
			break
		await obey(st)
	fast(false)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [k, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	await _block(k)
	var n: int = c.active.info.tickets.size()
	var r := c.close("")
	print("  %s: %d of 100, %d stars, %.1f minutes, %d tickets %s" % [k, r.total, r.stars, r.minutes, n, r.notes])
	t.ok(r.total >= 85, "%s: by the walk-through it is good work (%d) %s" % [k, r.total, r.notes])
	t.ok(c.active.is_empty() and c.street.beats.is_empty() and c.street.is_processing() != c.street._going.is_empty(), "%s: it is filed, and the street is as it was: %s, %s" % [k, c.active.is_empty(), c.street.beats.keys()])
	await t.frames(3)
	# Only somebody who is just driving off may still be seen.
	t.ok(CarView.curb.size() == c.street._going.size() and c.street.bodies.is_empty(), "%s: with none of its cars left" % k)


## A picture along the block, from the sidewalk where no pole is in the way.
func _block(k: String) -> void:
	if not c.present().is_empty():
		var q: Dictionary = c.present()[0]
		for i: Dictionary in c.present():
			if c.active.info.tickets.has(i.id):
				q = i
		var e := c.edge()
		var to := c._middle(q)
		var key := Vector2i(int(c.active.edge), int(c.active.side))
		var space := p.get_world_3d().direct_space_state
		for q2: Array in [[8.0, 1.6], [-8.0, 1.6], [6.5, 1.2], [-6.5, 1.2], [9.5, 2.2], [-9.5, 2.2]]:
			var s := clampf(float(q.s) + q2[0], 1.0, float(e.len) - 1.0)
			var x := c.rules.curb(key, s)
			var eye := CurbRules.at(e, key, s, x.x + q2[1], x.y) + Vector3(0, 1.7, 0)
			var free := true
			for up: float in [-0.5, 0.0, 0.8]:
				for out: float in [-0.7, 0.7]:
					var way := (to - eye).normalized()
					var aim := eye + way * 4.0 + way.cross(Vector3.UP) * out + Vector3(0, up, 0)
					free = free and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, aim, 1)).is_empty()
			if free:
				p.cam.look_at_from_position(eye, to + Vector3(0, 0.3, 0))
				break
	await t.pic("pk_%s_done" % k)


func obey(st: Dictionary) -> void:
	match st.act[0]:
		"drive":
			await c.go_to(c.active)
			await t.frames(20)
		"use", "picture":
			await hand(st.at, st.act[0] == "picture")
		"reader":
			await reader(st)
		"jobs":
			await press_page("Jobs", func(b: Button) -> bool: return b.text.begins_with("Come back") or b.text.begins_with("Wait until") or b.text.begins_with("Tell ") or b.text.begins_with("Report "))
		"read_":
			fast(true)
			await t.frames(60)
			fast(false)
	await t.frames(2)


## Stands beside a thing, looks at it and does what can be done.
func hand(at: Vector3, second := false) -> void:
	var e := c.edge()
	var q := TrashRoute.beside(e, Vector2(at.x, at.z))
	var way: Array = TrashRoute.on(e, q[0])
	var out := Vector3(-way[1].y, 0, way[1].x) * signf(q[1])
	var from := at + out * 1.5
	for car_: Dictionary in c.present():
		if car_.get("out", false) and c._middle(car_).distance_to(at) < 3.0:
			from = at - out * 1.5
	if c.helper.step.id.begins_with("sign") or c.helper.step.id.begins_with("bag"):
		from = at + Vector3(way[1].x, 0, way[1].y) * 2.2
	var eye := Vector3.ZERO
	var about: String = c.helper.step.id
	# A tree or a meter may be in the way: then a step to the side.
	# A sign can also be read from its other side, where a tree or a pole hides it from this one.
	for step: float in [0.0, 0.7, -0.7, 1.3, -1.3] + ([-4.4, -3.7, -5.1] if c.helper.step.id.begins_with("sign") else []):
		var stand := from + Vector3(way[1].x, 0, way[1].y) * step
		stand.y = game.main.world.ground(stand, at.y - 1.0, at.y + 1.5) + 0.05
		p.global_position = stand
		p.velocity = Vector3.ZERO
		# The bodies of the cars come a quarter of a second after the player.
		for i in 24:
			await t.get_tree().physics_frame
		eye = p.global_position + Vector3(0, 1.62, 0)
		if not _clear(stand):
			continue
		p.target = null
		p.aim(eye, (at - eye).normalized())
		if p.target and _meant(p.target):
			break
		if GameState.args.has("steps"):
			print("      not from %s: %s at %s, stood at %s, %s" % [eye - at, p.target.label if p.target else "nothing", at, stand, p.is_on_floor()])
		p.target = null
	if p.target == null:
		t.ok(false, "%s: nothing to point at for %s from %s, now it is %s" % [kind, about, eye - at, c.helper.step.id])
		return
	at_last = "%s at %s from %s" % [Usable.say(p.target.label), p.target.global_position, eye]
	if second:
		p.cam.global_transform = Transform3D(Basis.looking_at((at - eye).normalized(), Vector3.UP), eye)
		p.target.second.call()
	else:
		p.target.act.call()


## Whether somebody can stand there at all, with no pole or tree in them.
func _clear(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CylinderShape3D.new()
	body.radius = 0.24
	body.height = 1.0
	q.shape = body
	q.transform.origin = at + Vector3(0, 1.0, 0)
	q.collision_mask = 1
	q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Whether it is the thing that the step is about, and not the car behind it.
func _meant(u: Usable) -> bool:
	var id_: String = c.helper.step.id
	if id_.begins_with("sign") or id_.begins_with("bag"):
		return Usable.say(u.label) == "Parking sign"
	return u.get_parent().has_meta("row") and id_.ends_with(str(u.get_parent().get_meta("row")[CurbStreet.ID]))


func reader(st: Dictionary) -> void:
	if st.id == "tow":
		await press_page("Reader", func(b: Button) -> bool: return b.text == "Send for a tow truck")
		return
	var car_ := c.car(str(st.id).trim_prefix("print"))
	c.chosen = car_.id
	var w := c.wrongs(car_).filter(func(q: String) -> bool: return q != "limit" or c._overstayed(car_))
	await press_phone(func(b: Button) -> bool: return b.get_meta("wrong", "") == w[0])


## On foot it is the phone: from its Jobs page to the reader, and the button that fits.
func press_phone(fits: Callable) -> void:
	var ph := game.devices.phone
	ph.raise("Jobs")
	await t.frames(3)
	var to := ph.screen.root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Open the reader")
	t.ok(not to.is_empty(), "%s: the phone's Jobs page opens the reader" % kind)
	if not to.is_empty():
		to[0].pressed.emit()
	await t.frames(3)
	var l := ph.screen.root.find_children("*", "Button", true, false).filter(fits)
	t.ok(ph.app == "Reader" and not l.is_empty(), "%s: the button is on the phone's reader" % kind)
	if not l.is_empty():
		l[0].pressed.emit()
	await t.frames(2)
	ph.put_away()
	await t.frames(2)


## Opens a page of the tablet and presses the button that fits.
func press_page(page: String, fits: Callable) -> void:
	game.windows._tab = page
	game.windows.show_("tablet")
	await t.frames(3)
	var l := game.windows._root.find_children("*", "Button", true, false).filter(fits)
	t.ok(not l.is_empty(), "%s: the button is on the %s page" % [kind, page])
	if not l.is_empty():
		l[0].pressed.emit()
	await t.frames(2)
	if game.windows.busy():
		game.windows.close()


# ---------------------------------------------------------------- what an officer should not do

func tickets_wrong() -> void:
	# A ticket for everybody.
	if begin("meters"):
		await c.go_to(c.active)
		var right := 0
		for q: Dictionary in c.present():
			c.read(q)
			c.picture(q, Transform3D(Basis.IDENTITY, c._middle(q) + Vector3(0, 0, 4)))
			right += 1 if "meter" in c.wrongs(q) else 0
			c.print_(q, "meter")
			c.glass_(q)
		var n: int = c.present().size()
		t.ok(right > 0 and right < n, "meters: %d of %d have not paid" % [right, n])
		var r := c.close("")
		t.ok(r.total <= 62 and r.stars <= 2, "meters: a ticket for everybody is bad work: %d, %s" % [r.total, r.notes])
		t.ok(r.notes.filter(func(q: Array) -> bool: return "canceled" in q[1]).size() == n - right, "meters: every wrong one is named")
	# A job from a save of another evening, when the player went by another number, while somebody else is at work today.
	if begin("hydrant"):
		await c.go_to(c.active)
		await t.frames(10)
		var own: String = c._whose()
		var d := c.pack_job()
		d.city["parking.beats"]["4711"] = c.street.beats[own].duplicate(true)
		var other: Dictionary = c.street.beats[own].duplicate(true)
		other.curbs = [Vector2i(other.curbs[0].x, 1 - other.curbs[0].y)]
		other.cars = []
		c.street.put("12", other)
		t.ok(c.unpack_job(d), "hydrant: taken up from a save")
		var l := c.street.beats.keys()
		l.sort()
		t.ok(l == ["12", own] or l == [own, "12"], "hydrant: my block and today's other one, and none of that evening: %s" % [l])
		c.street.drop("12")
		c.give_up()
		t.ok(c.street.beats.is_empty(), "hydrant: and nothing is left of it")
	# The guide stays with one car, also when the cameras have read them all and another one is nearer.
	if begin("meters"):
		await c.go_to(c.active)
		await t.frames(10)
		c.helper.turn(true)
		for q: Dictionary in c.present():
			c.read(q, true)
		c.chosen = ""
		c.helper.refresh()
		var first: String = c.helper.step.id
		var flips := []
		for q: Dictionary in c.present():
			p.global_position = c.helper._place(q) + Vector3(0, 0.3, 0)
			c.helper.refresh()
			if c.helper.step.id != first:
				flips.append(c.helper.step.id)
		t.ok(first != "report" and flips.is_empty(), "meters: the guide stays at %s, and doesn't change to %s" % [first, flips])
		c.give_up()
	# What it costs: a look at the block four times a second, and the crew's own turn.
	if begin("round"):
		await c.go_to(c.active)
		await t.frames(20)
		var from := Time.get_ticks_usec()
		for n in 100:
			c.street._tick()
		var tick := (Time.get_ticks_usec() - from) / 100000.0
		from = Time.get_ticks_usec()
		for n in 100:
			c._look()
		var look := (Time.get_ticks_usec() - from) / 100000.0
		from = Time.get_ticks_usec()
		for n in 100:
			c._work(0.016)
		print("  the block: %.3f ms and the job: %.3f ms, each four times a second; %.4f ms a frame besides" % [tick, look, (Time.get_ticks_usec() - from) / 100000.0])
		t.ok(tick + look < 6.0, "the parked cars cost little")
		c.give_up()
	# No ticket at all.
	if begin("meters"):
		for q: Dictionary in c.present():
			c.read(q)
		t.ok(c.ready_to_close(), "meters: it can be filed without a ticket")
		var r := c.close("")
		t.ok(r.total <= 72 and r.notes.any(func(q: Array) -> bool: return "Missed" in q[1]), "meters: what was missed is said: %d, %s" % [r.total, r.notes])
	# The right ticket, without a picture: it does not stand.
	if begin("meters"):
		for q: Dictionary in c.present():
			c.read(q)
			if "meter" in c.wrongs(q):
				c.print_(q, "meter")
				c.glass_(q)
		var r := c.close("")
		t.ok(r.notes.any(func(q: Array) -> bool: return "thrown out" in q[1]), "meters: tickets without a picture are thrown out: %s" % [r.notes])
	# A ticket taken back in time does no harm.
	if begin("meters"):
		for q: Dictionary in c.present():
			c.read(q)
			if c.wrongs(q).is_empty():
				c.print_(q, "none")
				c.glass_(q)
				t.ok(c.active.info.tickets.has(q.id), "a ticket is on it")
				c.glass_(q)
				t.ok(not c.active.info.tickets.has(q.id), "and off again")
		c.give_up()
	# A car that went away and came back has not been there too long, whatever the plate says.
	if begin("limit"):
		var i: Dictionary = c.active.info
		for q: Dictionary in c.present():
			c.read(q)
			if i.marks.has(q.id):
				var moved: bool = i.marks[q.id][1] != q.tire
				t.ok(("limit" in c.wrongs(q)) != moved, "limit: it is over the time or it has been driven")
				c.tire_(q)
				t.ok(c._overstayed(q) != moved, "limit: and the mark on its tire tells which")
		c.give_up()
	# Rain in the middle of a cleaning round.
	if begin("clean"):
		c.wait(maxf(0.0, c.opens() - c.time() + 1.0))
		t.ok(c.present().any(func(q: Dictionary) -> bool: return "clean" in c.wrongs(q)), "clean: somebody is in the way")
		t.ok(not c.ready_to_close(), "clean: and it is not done")
		game.main.sky.weather = SkyDome.RAIN
		c._look()
		t.ok(ParkingTrade.off(game) == "rain" and not c.present().any(func(q: Dictionary) -> bool: return "clean" in c.wrongs(q)), "clean: in the rain nobody is")
		t.ok(c.ready_to_close() and "off" in c.card_line(c.active), "clean: the card says so, and the job can be filed")
		t.ok(c.make("clean").get("spot", "") == "", "clean: and there is no more of it")
		var q: Dictionary = c.present()[0]
		c.read(q)
		c.print_(q, "clean")
		c.glass_(q)
		var r := c.close("")
		t.ok(r.notes.any(func(n: Array) -> bool: return "sweeping was called off" in n[1]), "clean: a ticket then is canceled: %s" % [r.notes])
		game.main.sky.weather = SkyDome.CLEAR
	# The map's own cars are where they were.
	t.ok(c.street._away.is_empty(), "the map's own cars are back")
