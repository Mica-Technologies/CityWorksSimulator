class_name AlarmTest
extends RefCounted
## The life safety trade, played through: `alarm` is every kind of call by its walk-through, `alarm_b` the
## rest of them with the inspection, and `alarm_c` a false alarm with the engine, saving, the working day
## and every page in the dark and the light. Only what the walk-through says is done, with the crosshair
## and the windows' own buttons.

var t: Node
var game: Game
var p: Player
var pics := true
var where := "office"             # the building the test works in


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	game.set_process(true)


func at_() -> Premises.Place:
	return game.main.premises.find(where)


## Seconds of the game's own time. A busy machine gets through fewer of them than the clock on the wall says,
## and a wait by that clock ended before the waterflow switch had tripped or the station had telephoned.
func fast(seconds: float) -> void:
	Engine.time_scale = 6.0
	var end := Time.get_ticks_msec() + int(seconds * 1000.0) + 5000
	var gone := 0.0
	while gone < seconds and Time.get_ticks_msec() < end:
		await t.get_tree().process_frame
		gone += t.get_process_delta_time()
	Engine.time_scale = 1.0


func alarm() -> void:
	await kinds(FireFaults.KINDS.keys().slice(0, 7))


func alarm_b() -> void:
	await kinds(FireFaults.KINDS.keys().slice(7).filter(func(k: String) -> bool: return not Egress.KINDS.has(k) or k == "elight_battery") + ["inspect"])


## Emergency lights and exit signs: every kind of fault, and both rounds.
func alarm_d() -> void:
	await game.visit(at_(), false)
	await egress_facts()
	await kinds(Egress.KINDS.keys() + ["el_month", "el_year"])


## The rest of the town: calls in buildings of every size, some with floors above. tools/test.mjs reads the names from here
## and gives a few of them to each part.
const PLACES := {"life": ["batteries", "el_lamp"], "restaurant": ["ext_used", "ex_dark"], "hospital": ["nac_dead", "el_charger", "el_month"], "midrise": ["pull_latched", "ex_arrow"],
		"school": ["ground", "el_aim"], "mall": ["detector_dusty", "el_breaker", "inspect"], "retail": ["inspect"], "hotel": ["device_missing", "ex_missing"], "station_2": ["ac_power", "ex_blocked"], "factory": ["inspect"], "apartments": ["el_year"], "fuel_4": ["pull_latched", "ext_used", "el_lamp"]}


func alarm_e() -> void:
	var asked: Array = Array(str(GameState.args.place).split(",")) if GameState.args.has("place") else PLACES.keys()
	for id: String in asked:
		t.ok(PLACES.has(id), "there is a list of calls for %s" % id)
	t.ok(game.alarm.base().id == "life", "the van starts at its own shop")
	for id: String in PLACES:
		if id not in asked:
			continue
		where = id
		_count = 0
		var from := Time.get_ticks_msec()
		await game.visit(at_(), false)
		var began := Time.get_ticks_usec()
		for i in 20:
			game.alarm._look() if not game.alarm.active.is_empty() else null
			at_().builder.devices()
		print("  one look at every device: %.2f ms" % [(Time.get_ticks_usec() - began) / 20000.0])
		t.ok(at_().ready and at_().gap(p.global_position) < 1.0, "%s: parked on its lot" % id)
		var d := at_().door() - p.global_position
		print("  %s: up in %.1f s, %d devices, the door is %d m from the van, the van %.1f m up" % [id, (Time.get_ticks_msec() - from) / 1000.0, at_().builder.devices().size(), int(d.length()), game.truck.global_position.y - at_().d.origin[1]])
		await t.frames(20)
		await t.pic("fa_at_%s" % id)
		await kinds(PLACES[id])
	where = "office"


func kinds(list: Array) -> void:
	if not at_().ready:
		await game.visit(at_(), false)
	for k: String in list:
		if GameState.args.has("only") and GameState.args.only != k:
			continue
		var flaws: Array = FireFaults.FOUND.keys() if k == "inspect" else (EgressWork.ROUNDS[k][4] if FireTrade.round_(k) else [""])
		for i in (flaws.size() if GameState.args.has("all") else 1):
			await follow(k, flaws[i if GameState.args.has("all") else (3 if flaws.size() > 3 else 0)])


## A building that is put up nearby during a call has breakers too. The walk-through still means the ones in this building.
func another_goes_up() -> void:
	var boards: Array = at_().map.get("props", []).filter(func(q: Dictionary) -> bool: return q.get("model", "") == "panelboard")
	if shots.has("another") or boards.is_empty():
		return
	shots.another = true
	var was: Array = [game.alarm._six, game.alarm._breaker, game.alarm._switch]
	var other := Premises.Place.new()
	other.root = Node3D.new()
	other.fire = at_().fire
	game.add_child(other.root)
	game.alarm._handles(other, boards[0])
	t.ok(was[0] != null and was == [game.alarm._six, game.alarm._breaker, game.alarm._switch], "the breakers are the ones in this building")
	other.root.free()


## One call, from taking it to the report, by the walk-through alone.
func follow(kind: String, flaw := "") -> void:
	var j := game.alarm.make(kind, at_())
	if flaw != "":
		j.info.flaw = flaw
	Kit.reset()
	count()
	game.alarm.take(j)
	t.ok(not game.alarm.set_up() or not FireFaults.fixed(at_(), game.alarm.wiring(), j.fault) or flaw == "none", "%s: something is wrong" % kind)
	t.ok(not game.alarm.ready_to_close(), "%s: not finished before it is begun" % kind)
	another_goes_up()
	game.fire_coach.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	for n in 700:      # a big building's inspection has some two hundred and fifty; `same` catches a stuck one
		game.fire_coach.refresh()
		var st: Dictionary = game.fire_coach.step
		if st.is_empty() or st.act[0] == "report":
			break
		if GameState.args.has("steps") and st.id != last:
			print("  %s: %s | %s" % [kind, st.do, Keys.fill(game.fire_coach.how())])
		same = same + 1 if st.id == last else 0
		last = st.id
		if same > 14:
			t.ok(false, "%s: stuck at %s: %s" % [kind, st.id, st.do])
			break
		await obey(st, kind)
		await t.frames(3)
	var end: Dictionary = game.fire_coach.step
	t.ok(not end.is_empty() and end.act[0] == "report", "%s: the walk-through comes to an end, not to %s" % [kind, end.get("id", "nothing")])
	if game.windows.busy():
		game.windows.close()
	await fast(1.0)
	t.ok(game.alarm.ready_to_close(), "%s: ready for the report: %s %s %s %s" % [kind, at_().system.events.slice(0, 5), at_().system.troubles, at_().system.supervisories, game.alarm.checks()])
	if not game.alarm.ready_to_close():
		game.alarm.give_up()
		return
	t.ok(game.alarm.did("false_alarm") == 0 and game.fire.engine == null, "%s: nobody was called out" % kind)
	for q: Array in game.alarm.checks():
		t.ok(q[1], "%s: the walk-through leaves nothing out: %s" % [kind, q[0]])
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await t.frames(2)
	if kind in ["nac_dead", "inspect"]:
		await t.pic("fa_%s_report" % kind)
	t.ok(press("", kind if flaw == "" else flaw), "%s: the cause can be picked" % kind)
	t.ok(press("File the report"), "%s: the report can be filed" % kind)
	await t.frames(3)
	t.ok(game.windows.open_ == "result" and game.alarm.active.is_empty(), "%s: it is filed" % kind)
	var mark: Array = game.windows._root.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return " of 100" in l.text or "/100" in l.text or l.text.is_valid_int())
	print("  %s: %s, %d steps" % [kind, mark[0].text if not mark.is_empty() else "?", same])
	if kind in ["nac_dead", "inspect"]:
		await t.pic("fa_%s_result" % kind)
	game.windows.close()
	await fast(0.5)
	t.ok(game.alarm.normal(at_()) and at_().builder.devices().size() == count(), "%s: the building is as it was" % kind)


var _count := 0


func count() -> int:
	if _count == 0:
		_count = at_().builder.devices().size()
	return _count


## Presses a button in the open window, by its words or by what it stands for.
func press(text: String, id := "") -> bool:
	for b: Button in game.windows._root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (id != "" and (b.get_meta("id", "") == id or b.get_meta("cause", "") == id) or id == "" and b.text == text):
			if b.toggle_mode:
				b.button_pressed = true
				if b.get_meta("cause", "") == "":
					b.pressed.emit()
			else:
				b.pressed.emit()
			return true
	return false


var _step := {}


func obey(st: Dictionary, kind: String) -> void:
	_step = st
	var c := game.fire_coach
	var verb: String = st.act[0]
	if game.windows.busy() and (verb != "panel" or game.windows.open_ != "panel") and verb != "phone" and verb != "wait":
		game.windows.close()
		await t.frames(2)
	Kit.tool = {"tester": "keys", "meter": "meter"}.get(verb, "hands")
	match verb:
		"go": await game.visit(at_(), true)
		"read": c.go_on()
		"wait": await fast(3.0)
		"phone":
			game.windows._tab = "Phone"
			game.windows.show_("tablet")
			await t.frames(2)
			t.ok(press("", st.act[2]), "the phone has: %s" % st.act[2])
			await t.frames(2)
			game.windows.close()
		"fetch":
			game.truck.bins[0].act.call()
			t.ok(game.windows.open_ == "bins", "the van's shelves open")
			game.windows.close()
			t.ok(Kit.load_up(st.act[2]), "takes a %s" % st.act[2])
			while Kit.carried.size() > 4:
				Kit.put_back(0)
		"look":
			var d: Vector3 = c.where()
			await gaze(d, st.do)
		"light":
			var d: Vector3 = c.where()
			Kit.tool = "light"
			for i in 16:
				var q := d + Vector3(cos(i * TAU / 16.0) * 0.9, 0, sin(i * TAU / 16.0) * 0.9)
				if clear(q):
					break
			await t.frames(2)
			var to := d - p.cam.global_position
			p.face(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
			await t.frames(6)
			t.ok("fc" in p.reading, "the light meter reads the floor: %s" % p.reading)
			print("    light on the floor: %s" % p.reading)
			if not shots.has(kind + verb):
				shots[kind + verb] = true
				await t.pic("fa_%s_light" % kind)
		"walk":
			var d: Vector3 = c.where()
			stand(d, 2.0)
			await fast(1.0)
		"panel":
			if game.windows.open_ != "panel":
				var u := await aim("panel", c.where())
				if u == null:
					return
				p.use()
				await t.frames(2)
				t.ok(game.windows.open_ == "panel", "the panel opens")
			var what: String = st.act[2]
			var page := what.get_slice(",", 0)
			if page in FirePanel.PAGES:
				press(page)
				await t.frames(2)
			if kind == "ground" and page == "Circuits" and not pressed_shot:
				pressed_shot = true
				await t.pic("fa_panel_circuits")
			if "Load test" in what:
				t.ok(press("", "load"), "a load test can be started")
			elif "Install new" in what:
				t.ok(press("", "fit"), "new batteries can be fitted")
			elif "ENABLE" in what:
				t.ok(press("", "zone_" + str(game.alarm.active.fault.zone)), "the zone can be enabled")
			elif "LIFT" in what:
				# One after another, as it says, each put back when it was not the one.
				var w := game.alarm.wiring()
				for q: String in FireWiring.CIRCUITS:
					press("", "circuit_" + q)
					await t.frames(2)
					w.step()
					if not at_().system.troubles.has("ground"):
						break
					press("", "circuit_" + q)
					await t.frames(2)
			elif "LAND" in what:
				t.ok(press("", "circuit_" + game.alarm.wiring().lifted.keys()[0]), "the circuit can be landed")
			elif what in ["RESET", "Sign the log book"]:
				t.ok(press(what), "the panel has: %s" % what)
			await t.frames(2)
		"use", "hold", "tester", "meter":
			var u := await aim(st.do, c.where())
			if u == null:
				return
			if verb == "tester":
				await t.frames(30)
			if pics and kind in ["elight_battery", "el_charger", "el_aim", "el_switched", "ex_arrow", "ex_missing", "ex_blocked", "el_breaker", "el_month", "nac_dead", "detector_dusty", "device_missing", "ac_power", "ext_used", "head_fused"] and not shots.has(kind + verb):
				shots[kind + verb] = true
				await t.frames(8)
				await t.pic("fa_%s_%s" % [kind, verb])
			if verb == "hold":
				if p.target == null:
					return          # somebody walks by in between: the walk-through asks for it again
				t.ok(p.target.second.is_valid(), "there is longer work to do at: %s" % st.do)
				if p.target.second.is_valid():
					p.target.second.call()
			elif verb == "meter":
				# Somebody who stands still and holds it there sees it all the time.
				await t.frames(3)
				var blank := 0
				for i in 30:
					blank += int(p.reading == "")
					await t.frames(1)
				t.ok(blank == 0, "the meter reads something at: %s (nothing for %d of 30 frames: %s)" % [st.do, blank, _in_the_way(u)])
				if kind == "nac_dead" and not shots.has("passer_by"):
					shots.passer_by = true
					await passer_by()
			else:
				if p.target == null:
					return
				t.ok(p.target.act.is_valid(), "something can be done: %s (%s)" % [st.do, Usable.say(p.target.hint)])
				p.use()
				await fast(0.4)


var shots := {}
var pressed_shot := false


## Stands where a person could look up at something on the wall, and looks.
func gaze(at: Vector3, what: String) -> void:
	for r: float in [2.4, 1.6, 3.2, 1.0]:
		for i in 24:
			var q := at + Vector3(cos(i * TAU / 24.0) * r, 0, sin(i * TAU / 24.0) * r)
			q.y = floor_(q)
			var eye := q + Vector3.UP * Player.EYE
			var seen := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye.lerp(at, 1.0 - 0.3 / eye.distance_to(at)), 1))
			if not seen.is_empty() or not clear(q):
				continue
			await t.frames(2)
			var to := at - p.cam.global_position
			p.face(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
			await t.frames(3)
			await fast(0.4)
			game.fire_coach.refresh()
			if game.fire_coach.step.get("id", "") != _step.id:
				return
	t.ok(false, "cannot see it: %s" % what)


## The floor under a point.
func floor_(at: Vector3) -> float:
	var y: float = at_().d.origin[1]
	for f: Dictionary in at_().map.floors:
		if f.y <= at.y + 0.1:
			y = maxf(y, f.y)
	return y + 0.05


func clear(q: Vector3) -> bool:
	q.y = floor_(q)
	if not fits(q):
		return false
	p.global_position = q
	p.velocity = Vector3.ZERO
	return true


func stand(at: Vector3, r: float) -> bool:
	var fw := at_().fire
	var room := fw.sim.room_at(at)
	for i in 16:
		var q := at + Vector3(cos(i * TAU / 16.0) * r, 0, sin(i * TAU / 16.0) * r)
		q.y = floor_(at)
		if room >= 0 and fw.sim.room_at(q + Vector3.UP) != room:
			continue
		if fits(q):
			p.global_position = q
			p.velocity = Vector3.ZERO
			return true
	return false


## Whether a person has room there. In a gap that is too narrow for one, what stands on both sides of it goes on shoving the
## player to and fro, and the crosshair with them.
func fits(q: Vector3) -> bool:
	var s := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.26
	c.height = 1.7
	s.shape = c
	s.transform = Transform3D(Basis.IDENTITY, q + Vector3(0, 0.98, 0))
	s.collision_mask = 3
	s.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty()


## Stands somewhere a person could, and points at it.
func aim(what: String, at: Vector3, must := true) -> Usable:
	for r: float in [1.2, 0.8, 1.6, 0.5, 2.0, 2.4]:
		if not stand(at, r):
			continue
		var home := p.global_position
		for i in 16:
			var q := at + Vector3(cos(i * TAU / 16.0) * r, 0, sin(i * TAU / 16.0) * r)
			q.y = home.y
			var room := at_().fire.sim.room_at(q + Vector3.UP)
			if room < 0 or room != at_().fire.sim.room_at(home + Vector3.UP):
				continue
			if not fits(q):
				continue
			for low: bool in [false, true]:
				p.global_position = q
				p.velocity = Vector3.ZERO
				p.low = low
				p._eye = 0.95 if low else Player.EYE
				p._blend = 1.0
				var eye := q + Vector3(0, p._eye, 0)
				p.target = null
				p.aim(eye, (at - eye).normalized())
				if p.target == null or not right(p.target):
					continue
				await t.frames(2)
				var d := at - p.cam.global_position
				p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
				await t.frames(2)
				p._find()
				if p.target != null and right(p.target):
					return p.target
	t.ok(not must, "cannot point at it: %s" % what)
	return null


## Somebody hurries by between the player and what the meter is held on, and then right through where the player stands.
## The meter goes on reading, and the player stays put.
func passer_by() -> void:
	var low := FireFaults.of_kind(at_(), ["pull"])
	low.sort_custom(func(a: Device, b: Device) -> bool: return a.global_position.distance_squared_to(p.global_position) < b.global_position.distance_squared_to(p.global_position))
	var d: Device = null
	for q: Device in low:
		_step = {"act": ["meter", "dev"], "at": q}
		if d == null and await aim("the %s" % q.label(), q.global_position, false):
			d = q
	t.ok(d != null, "a pull station can be metered")
	if d == null:
		return
	await t.frames(3)
	t.ok(p.reading != "", "the meter reads a pull station")
	var at := p.global_position
	var to := (d.global_position - at) * Vector3(1, 0, 1)
	var side := to.normalized().cross(Vector3.UP)
	var who: Dictionary = {"id": 9999, "look": {"seed": 5, "role": "office"}, "pos": at + to * 0.5 + side * 1.2, "yaw": 0.0}
	var n := Npc.new().setup(who)
	n.set_process(false)
	at_().root.add_child(n)
	var blank := 0
	var off := 0.0
	for from: float in [0.5, 0.0]:
		for i in 60:
			n.global_position = at + to * from + side * lerpf(1.2, -1.2, i / 59.0)
			await t.frames(1)
			blank += int(p.reading == "")
			off = maxf(off, (p.global_position - at).length())
	# Drawn as in the game, on a way that leads right through the player: they go round, where nothing stands beside.
	var near := INF
	# Room for it on one side or the other, all along the piece of the way that is near the player.
	var clear_ := [-1.1, 1.1].any(func(x: float) -> bool:
		return range(-4, 5).all(func(k: int) -> bool:
			var from := at + side * k * 0.45 + Vector3(0, 0.9, 0)
			return n.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + to.normalized() * x, 1, [p.get_rid()])).is_empty()))
	who.merge({"act": Crowd.Act.LEAVING_ALARM, "sitting": false, "ext": "", "spraying": false}, true)
	who.pos = at + side * 2.4
	n.global_position = who.pos
	for i in 110:
		who.pos = at + side * lerpf(2.4, -2.4, i / 109.0)
		n.sync(1.0 / 30.0, p.cam.global_position)
		near = minf(near, ((n.global_position - at) * Vector3(1, 0, 1)).length())
	var again_: float = (n.global_position - who.pos).length()
	print("  somebody whose way leads through the player keeps %.2f m off%s" % [near, "" if clear_ else ", with little room"])
	t.ok(near > 0.5 or not clear_, "they step round the player: %.2f m" % near)
	t.ok(again_ < 0.35, "and are back on their way after it: %.2f m" % again_)
	var us := Time.get_ticks_usec()
	for i in 2000:
		n._step_aside(0.016, p.cam.global_position + side * 0.3, who.pos + side)
	print("  stepping aside: %.1f us for each person that near" % ((Time.get_ticks_usec() - us) / 2000.0))
	n.queue_free()
	t.ok(blank == 0, "somebody who walks by does not come between: nothing on the meter for %d of 120 frames" % blank)
	t.ok(off < 0.02, "nor push anybody off their spot: %.2f m" % off)
	p.face(p.rotation.y + PI, 0.6)
	await t.frames(3)
	if p.reading == "":
		t.ok(game.hud._volts.text == "-- V", "on nothing it does not say that a wire is dead: %s" % game.hud._volts.text)


## What the crosshair is on instead.
func _in_the_way(u: Usable) -> String:
	var from := p.cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - p.cam.global_basis.z * 30.0, 3 | Usable.LAYER, [p.get_rid()])
	var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
	return "%s with the %s, on %s at %.2f m, meant %s, player at %s moving %s" % [Usable.say(p.target.label) if p.target else "nothing", Kit.tool, hit.collider.get_path() if not hit.is_empty() else "nothing", from.distance_to(hit.position) if not hit.is_empty() else 0.0, u.info.get("of"), p.global_position, p.velocity]


## The crosshair is on what the walk-through means.
func right(u: Usable) -> bool:
	var st := _step
	if st.is_empty():
		return false
	if st.get("at") is Device:
		return u.info.get("of") == st.at
	match st.act[1]:
		"panel": return u.info.get("of") is Device and u.info.of.kind() == "panel"
		"breaker": return u == game.alarm._breaker
		"breaker6": return u == game.alarm._six
		"lights": return u == game.alarm._switch
		"cover": return u == game.alarm._cover
		"base": return u.get_parent() == game.alarm._base
	return true


## The building as it stands: a sign at every way out, no path without one, and light enough on the floor of
## every way out when the power is gone.
func egress_facts() -> void:
	var pl := at_()
	var e := pl.fire.egress
	t.ok(e.units.size() >= 12, "lights and signs hang: %d" % e.units.size())
	for x: Dictionary in pl.fire.crowd.exits:
		t.ok(e.signs().any(func(u: Egress.Unit) -> bool: return Vector2(u.pos.x - x.inside.x, u.pos.z - x.inside.z).length() < 2.2), "a sign over the way out at %s" % (x.inside - pl.at(0, 0, 0)))
	game.signals.clock = 22.5 * 3600.0
	await t.frames(20)
	pl.fire.set_power(false, "a test")
	await t.frames(20)
	t.ok(e.units.all(func(u: Egress.Unit) -> bool: return u.lit), "all of them run on their batteries")
	var worst := 99.0
	var sum := 0.0
	var n := 0
	for q: Array in [[17.5, 17.0], [19.0, 17.0], [21.0, 17.0], [23.0, 17.0], [25.0, 17.0], [27.0, 17.0], [29.0, 17.0], [16.0, 17.2], [14.5, 18.5], [13.8, 20.0], [13.6, 21.5], [13.5, 23.0]]:
		var fc := e.level(pl.at(q[0], 0.02, q[1]), Vector3.UP)
		if fc < 0.3:
			print("    dim at %s: %.2f" % [q, fc])
		worst = minf(worst, fc)
		sum += fc
		n += 1
	print("  on the way out in the dark: %.2f fc on average, %.2f at the worst" % [sum / n, worst])
	t.ok(sum / n >= 1.0 and worst >= 0.1, "light enough on the way out: %.2f, %.2f" % [sum / n, worst])
	for q: Array in [["corridor", 18.2, 17.0, 29.0, 16.9], ["lobby", 16.3, 17.0, 13.0, 23.0], ["east", 26.0, 17.3, 29.8, 16.9]]:
		clear(pl.at(q[1], 0, q[2]))
		await t.frames(2)
		var to: Vector3 = pl.at(q[3], 1.5, q[4]) - p.cam.global_position
		p.face(atan2(-to.x, -to.z), 0.05)
		await t.pic("fa_dark_%s" % q[0])
	pl.fire.set_power(true)
	await t.frames(40)
	t.ok(not e.units.any(func(u: Egress.Unit) -> bool: return u.lit), "and go off when it comes back")
	game.signals.clock = 10.0 * 3600.0
	await t.frames(10)


# ---------------------------------------------------------------- the rest

func alarm_c() -> void:
	await game.visit(at_(), false)
	await false_alarm()
	await days()
	await pages()


## A detector set off with nobody told: the engine comes through the streets, and it costs.
func false_alarm() -> void:
	var j := game.alarm.make("zone_disabled", at_())
	game.alarm.take(j)
	var s := at_().system
	s.set_zone_option(j.fault.zone, "disabled", false)
	var d: Device = FireFaults.smokes(at_())[0]
	t.ok(await near_(d, 1.2), "stands under the detector")
	Kit.tool = "keys"
	game.alarm._try(d)
	await fast(8.0)
	t.ok(s.in_alarm and game.watch.state("office") == "calling", "the station has it: %s" % game.watch.state("office"))
	await t.pic("fa_alarm")
	t.ok(game.alarm.did("emptied") > 0, "everybody walks out, untold")
	await fast(30.0)
	t.ok(game.watch.state("office") == "coming" and game.fire.engine != null, "Engine 4 is on its way: %s" % game.watch.state("office"))
	var from := game.fire.engine.pos if game.fire.engine else Vector3.ZERO
	var end := Time.get_ticks_msec() + 120000
	Engine.time_scale = 4.0
	while game.watch.state("office") == "coming" and Time.get_ticks_msec() < end:
		await t.get_tree().process_frame
	Engine.time_scale = 1.0
	t.ok(game.watch.state("office") == "there" and game.fire.at_door(), "and stops in front of the building")
	for q: Array in game.fire.passed:
		print("  signal %s, preemption on %s, green %s, %.1f m/s" % [q[0].d.name, q[0].evp.keys(), q[1], q[2]])
	print("  signals with preemption near: %s" % [game.signals.awake.filter(func(q: SignalSite) -> bool: return not q.evp.is_empty()).map(func(q: SignalSite) -> String: return "%s %s %d m" % [q.d.name, q.evp.keys(), at_().gap(q.at)])])
	t.ok(game.fire.passed.any(func(q: Array) -> bool: return not q[0].evp.is_empty() and q[1]), "a signal turned green for it on the way")
	print("  the engine came %d m, past %d signals, %d of them green" % [int(from.distance_to(game.fire.engine.pos)) if game.fire.engine else 0, game.fire.passed.size(), game.fire.passed.filter(func(q: Array) -> bool: return q[1]).size()])
	if game.fire.engine:
		var cam := Camera3D.new()
		t.add_child(cam)
		cam.current = true
		var e := game.fire.engine
		cam.look_at_from_position(at_().at(20.0, 2.4, 34.0), e.pos + Vector3(0, 1.4, 0))
		await t.frames(8)
		await t.pic("fa_engine")
		cam.queue_free()
		p.cam.current = true
	t.ok(game.alarm.did("engine") > 0, "it is on the job's record")
	var party: Variant = game.watch._calls.get("office", {}).get("party")
	t.ok(is_instance_valid(party) and party._who.size() == 2, "two firefighters get out")
	if is_instance_valid(party) and party._who.size() == 2:
		var cam := Camera3D.new()
		t.add_child(cam)
		cam.current = true
		for n in 2:
			await fast(4.0)
			var late := Time.get_ticks_msec() + 20000
			while n == 1 and party._who[1][1] < party._long - 1.5 and Time.get_ticks_msec() < late:
				await fast(1.0)
			var h: Human = party._who[0][0]
			var ahead := -h.global_basis.z
			cam.look_at_from_position(h.global_position + ahead * (3.2 if n == 0 else 1.9) + Vector3(0, 1.6, 0) + ahead.cross(Vector3.UP) * 0.9, h.global_position + Vector3.UP)
			await t.frames(6)
			await t.pic("fa_firefighters_%d" % n)
		t.ok(at_().fire.sim.room_at(party._who[0][0].global_position + Vector3.UP) >= 0, "they go in")
		cam.queue_free()
		p.cam.current = true
	s.reset()
	await fast(100.0)
	t.ok(game.fire.engine == null and not at_().fire.fd_on_site, "the engine goes home")
	game.alarm.active.info.signed = true
	game.alarm.active.proved[FireFaults.smokes(at_()).filter(func(q: Device) -> bool: return q.zone_label() == j.fault.zone)[0]] = true
	t.ok(game.alarm.ready_to_close(), "the job can still be closed: %s" % [game.alarm.checks()])
	var r := game.alarm.close("zone_disabled")
	t.ok(r.stars <= 2, "but with two stars at the most (%d, %d)" % [r.stars, r.total])
	# On test, the same thing calls nobody.
	game.watch.test(at_(), 60.0)
	game.alarm.tell_people(at_(), true)
	game.alarm._try(d)
	await fast(40.0)
	t.ok(s.in_alarm and game.watch.state("office") == "known" and game.fire.engine == null, "on test nobody comes")

	t.ok(at_().fire.crowd.counts().inside > 0 or not at_().fire.crowd.has_people(), "and nobody gets up")
	s.reset()
	game.watch.restore(at_())
	game.alarm.tell_people(at_(), false)
	# In time to say it was nothing.
	await fast(2.0)
	game.alarm._try(d)
	await fast(8.0)
	t.ok(game.watch.cancel(at_()), "a false alarm can be called off")
	await fast(40.0)
	t.ok(game.fire.engine == null, "and the engine stays where it is")
	s.reset()
	await fast(2.0)
	# The strobes hold still for those who ask for it.
	GameState.reduce_flashing = true
	game.watch.test(at_(), 60.0)
	game.alarm._try(d)
	await fast(5.0)
	var h: Device = FireFaults.sounders(at_()).filter(func(q: Device) -> bool: return q.has_strobe())[0]
	var flips := 0
	var was := h._lens.visible
	for i in 90:
		await t.get_tree().process_frame
		if h._lens.visible != was:
			flips += 1
			was = h._lens.visible
	t.ok(was and flips == 0 and not h._light.visible, "less flashing: the strobes glow and do not flash (%d)" % flips)
	GameState.reduce_flashing = false
	s.reset()
	game.watch.restore(at_())


func near_(d: Device, r: float) -> bool:
	var ok := stand(d.global_position, r)
	await t.frames(3)
	return ok


## A career: a day, an order, the night, and what is kept in the file.
func days() -> void:
	var a := game.alarm
	# Kept in memory: a test that is stopped half way must not leave a career behind.
	Saves.away = {}
	GameState.args.saves = "1"
	a.begin("new")
	t.ok(a.open.size() == 3 and a.on(), "a new career has calls")
	Kit.stock.smoke_detector = 0
	a.order("smoke_detector", true)
	game.pass_time(100.0)
	t.ok(Kit.stock.smoke_detector == 3, "the courier has been")
	for i in 5:
		var j: Dictionary = a.open[0]
		j.place = at_()
		a.take(j)
		await t.frames(2)
		FireFaults.heal(at_(), a.wiring())
		if j.kind == "device_missing":
			at_().builder.spawn_device(j.fault.id, j.fault.pos, j.fault.normal, 0, at_().system)
		var r := a.close(j.kind)
		t.ok(r.fixed, "%s closed" % j.kind)
		a.fill()
	t.ok(a.level() == 1 and a.today.calls == 5, "five calls make a technician: level %d" % a.level())
	var money := a.money
	game.pass_time(700.0)
	t.ok(a.money < money, "overtime is paid")
	var day := a.day()
	game.windows._day_done(a.clock_out())
	await t.frames(3)
	await t.pic("fa_day")
	a.sleep()
	a.morning()
	game.windows.close()
	t.ok(a.day() > day and absf(a.minute() - Career.START) < 1.0, "the next day begins at seven")
	var was := {"money": a.money, "done": a.done_count, "now": a.now, "rec": a.record.size()}
	Kit.stock.horn = 0
	a.save()
	a.money = 1.0
	a.done_count = 0
	a.record = []
	Kit.reset()
	t.ok(a.restore() and is_equal_approx(a.money, was.money) and a.done_count == was.done and absf(a.now - was.now) < 0.01 and a.record.size() == was.rec and Kit.stock.horn == 0, "a career is kept and comes back")
	t.ok(not game.windows._story("fire").is_empty(), "and the front page tells of it")
	GameState.args.erase("saves")
	Saves.away = null


func pages() -> void:
	var w := game.windows
	var show := func(name_: String) -> void:
		await t.frames(3)
		await t.pic(name_)
		var room: Rect2 = t.get_viewport().get_visible_rect().grow(1.0)
		t.ok(t.get_viewport().gui_get_focus_owner() != null, "%s: the keyboard has a place to start" % name_)
		for b: Control in w._root.find_children("*", "PanelContainer", true, false) + w._root.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not t._scrolled(b):
				t.ok(room.encloses(b.get_global_rect()), "%s: %s is on the screen, %s" % [name_, b.get("text") if b is Button else b.name, b.get_global_rect()])
	game.alarm.fill()
	for mode: String in ["dark", "light"]:
		GameState.colours = 1 if mode == "dark" else 2
		GameState.save_settings()
		w._asked = "fire"
		w.show_("title")
		await show.call("fa_%s_trade" % mode)
		w._asked = ""
		w.show_("title")
		await show.call("fa_%s_front" % mode)
		w.show_("lessons")
		await show.call("fa_%s_lessons" % mode)
		for x: String in FirePages.TABS:
			w._tab = x
			w.show_("tablet")
			await show.call("fa_%s_%s" % [mode, x.to_lower()])
		w.show_("bins")
		await show.call("fa_%s_bins" % mode)
		game.alarm.take(game.alarm.make("ground"))
		w._tab = "Jobs"
		w.show_("tablet")
		await show.call("fa_%s_call" % mode)
		w.show_("pause")
		await show.call("fa_%s_pause" % mode)
		for x: String in FirePanel.PAGES:
			FirePanel.page = x
			w.panel(at_().system)
			await show.call("fa_%s_panel_%s" % [mode, x.to_lower()])
		w.close()
		game.alarm.give_up()
	# The largest words.
	GameState.ui_scale = 1.3
	GameState.save_settings()
	w._asked = "fire"
	w.show_("title")
	await show.call("fa_large_trade")
	w._asked = ""
	w._tab = "Phone"
	w.show_("tablet")
	await show.call("fa_large_phone")
	w.panel(at_().system)
	await show.call("fa_large_panel")
	GameState.ui_scale = 1.0
	GameState.save_settings()
	w.close()


## What an alarm costs in the biggest building, part by part.
func alarm_prof() -> void:
	where = GameState.args.get("place", "hospital")
	var most := 0
	for id: String in ([] if GameState.args.has("quick") else ["hospital", "midrise", "apartments", "school", "city_school", "mall", "hospital"]):
		await game.visit(game.main.premises.find(id), false)
		var rooms: Array = game.main.premises.find(id).fire.sim.rooms
		for i in range(0, rooms.size(), 3):
			var r: Dictionary = rooms[i]
			p.global_position = Vector3((r.rect[0] + r.rect[2]) / 2.0, r.floor_y + 0.1, (r.rect[1] + r.rect[3]) / 2.0)
			p.velocity = Vector3.ZERO
			for n in 4:
				p.face(n * TAU / 4.0, 0.0)
				await t.frames(4)
		most = maxi(most, t.get_tree().root.find_children("*", "ReflectionProbe", true, false).filter(func(q: ReflectionProbe) -> bool: return q.is_visible_in_tree()).size())
		print("  %s: %d rooms with reflections, %d shown" % [id, t.get_tree().get_nodes_in_group("room_probes").size(), most])
	t.ok(GameState.args.has("quick") or most > 0 and most <= Premises.PROBES, "never more reflections than the renderer holds: %d" % most)
	await game.visit(at_(), false)
	var pl := at_()
	game.alarm.take(game.alarm.make("nac_dead", pl))
	game.watch.test(pl, 120.0)
	game.alarm.tell_people(pl, true)
	for ringing: bool in [false, true]:
		if ringing:
			game.alarm._try(FireFaults.smokes(pl)[0])
			await fast(6.0)
		print("ringing: %s, in alarm: %s" % [ringing, pl.system.in_alarm])
		var from := Time.get_ticks_msec()
		var f0 := Engine.get_process_frames()
		while Time.get_ticks_msec() - from < 3000:
			await t.get_tree().process_frame
		print("  %.1f fps, process %.1f ms, physics %.1f ms" % [(Engine.get_process_frames() - f0) / 3.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
		var w := game.alarm.wiring()
		for q: Array in [["trade look", game.alarm._look], ["checks", game.alarm.checks], ["coach", game.fire_coach.refresh], ["wiring", w.step], ["hearing", pl.fire.update_hearing], ["devices", pl.fire._tick_devices], ["read signals", pl.fire.crowd._read_signals.bind(pl.fire._devices)], ["fire step", pl.fire._tick], ["egress", pl.fire.egress._run.bind(0.0, 0.0)], ["hud slow", game.hud._slow], ["audible_active", pl.system.audible_active], ["sim step", pl.fire.sim.step]]:
			var a := Time.get_ticks_usec()
			for i in 3:
				q[1].call()
			print("  %s: %.2f ms" % [q[0], (Time.get_ticks_usec() - a) / 3000.0])
	var sorts := {}
	for g: GeometryInstance3D in pl.root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree():
			continue
		var near := g.visibility_range_end <= 0.0 or g.visibility_range_end > (g.global_position - p.global_position).length()
		var up: Node = g
		while up.get_parent() != pl.root and up.get_parent() != pl.builder.indoors and up.get_script() == null:
			up = up.get_parent()
		var n := 1
		if g is MeshInstance3D and g.mesh:
			n = g.mesh.get_surface_count()
		var key := "%s %s %s" % [g.get_class(), up.get_script().resource_path.get_file() if up.get_script() else up.name.rstrip("0123456789").left(16), "near" if near else "far"]
		var q: Array = sorts.get_or_add(key, [0, 0, 0])
		q[0] += 1
		q[1] += n
		q[2] += 1 if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0
	var keys := sorts.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return sorts[a][1] > sorts[b][1])
	for k: String in keys.slice(0, 16):
		print("  sort %s: %d, %d surfaces, %d cast" % [k, sorts[k][0], sorts[k][1], sorts[k][2]])
	var devs := pl.builder.devices()
	var rid := t.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var span := func(what: String) -> void:
		await t.frames(20)
		var a := Time.get_ticks_usec()
		await t.frames(60)
		print("  frame %s: %.1f ms (draws %d, cpu %.1f, gpu %.1f)" % [what, (Time.get_ticks_usec() - a) / 60000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_measured_render_time_cpu(rid), RenderingServer.viewport_get_measured_render_time_gpu(rid)])
	await span.call("as it is")
	for d: Device in devs:
		d.set_process(false)
	await span.call("devices asleep")
	var by := {}
	for n: Node in pl.root.find_children("*", "", true, false):
		if n.is_processing() or n.is_physics_processing():
			by.get_or_add(n.get_script().resource_path.get_file() if n.get_script() else n.get_class(), []).append(n)
	for k: String in by:
		print("  %d of %s" % [by[k].size(), k])
		for n: Node in by[k]:
			n.process_mode = Node.PROCESS_MODE_DISABLED
		await span.call("without " + k)
	pl.root.process_mode = Node.PROCESS_MODE_DISABLED
	await span.call("building asleep")
	pl.builder.indoors.visible = false
	await span.call("rooms hidden")
	pl.root.visible = false
	await span.call("building hidden")
	game.set_process(false)
	await span.call("game asleep")
