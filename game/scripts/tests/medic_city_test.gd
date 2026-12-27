extends Node3D
## The ambulance crew's calls in the real city, without a window: every step of the walk-through is pointed at
## from somewhere a person can stand, and then done through the call that the player's hands would make. What is not tested here is how it looks and feels.
##   godot --headless --path game res://scenes/medic_city_test.tscn -- --test --only=chest,crash

var fails := 0
var checks := 0
var game: Game
var w: MedicTrade
var last := {}


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while game == null or not game.ready_:
		await get_tree().process_frame
		for n in main.get_children():
			if n is Game:
				game = n
	w = game.medic
	w._rng.seed = int(GameState.args.get("seed", "5"))
	w.finished.connect(func(r: Dictionary) -> void: last = r)
	GameState.trade = "medic"
	await game.begin("practice")
	check(w.mine() and w.ambulance != null and game.truck.global_position.distance_to(w.base().gate()) < 80.0, "the day begins with the ambulance at the station: %s" % game.truck.global_position)
	var only: PackedStringArray = str(GameState.args.get("only", "rig,chest,crash,sugar,arrest")).split(",")
	for k in only:
		if k == "others":
			await _others()
		else:
			await _play(k)
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _play(kind: String) -> void:
	Kit.reset()
	var t0 := Time.get_ticks_msec()
	var j := w.make(kind)
	check(w.spot(j).name != "", "%s: there is a place for it" % kind)
	if w.spot(j).name == "":
		return
	w.take(j)
	await _frames(3)
	w.helper.turn(true)
	var before := ""
	var same := 0
	var n := 0
	var said: Array[String] = []
	while n < 260:
		n += 1
		w.helper.refresh()
		var st: Dictionary = w.helper.step
		if st.is_empty() or st.act[0] == "report":
			break
		same = same + 1 if st.id == before else 0
		if st.id != before:
			said.append(st.id)
		before = st.id
		if same > 12:
			check(false, "%s: stuck at %s: %s" % [kind, st.id, st.do])
			break
		check(st.do != "" and Keys.fill(w.helper.how()) != "" or st.act[0] == "wait", "%s: says how: %s" % [kind, st.id])
		if st.get("at") is Usable and not str(st.id).begins_with("look_") and st.id != "self_test":
			check(await _reachable(st.at, st.id == "scene"), "%s: it can be pointed at: %s" % [kind, st.id])
		if st.act[0] in ["care", "screen", "page"]:
			await _on_page(st, kind)
		await _do(st)
		await _frames(2)
	if GameState.args.has("steps"):
		print("  ", kind, ": ", ", ".join(said))
	check(w.ready_to_close(), "%s: ready for the report: %s" % [kind, w.checks().filter(func(c: Array) -> bool: return not c[1])])
	if not w.ready_to_close():
		w.give_up()
		return
	w.pages.tab("Jobs", _page())
	w.pages.tab("Patient", _page())
	w.close(kind if kind != "rig" else "")
	check(last.kind == kind and last.total >= 95, "%s: nearly a hundred: %s" % [kind, last])
	check(w.patient == null and w.body == null and w.things.is_empty(), "%s: the street is as it was" % kind)
	print("  %s at %s: %s of 100, %d steps, %.1f s" % [kind, last.spot, last.total, n, (Time.get_ticks_msec() - t0) / 1000.0])


## The page of a step opens and has a button for it that can be pressed.
func _on_page(st: Dictionary, kind: String) -> void:
	var id: String = str(st.id).trim_suffix("_again")
	w.pages.care(MedicPlay.page_of(id, st.act[0]))
	await _frames(1)
	var want := "cpr" if id == "cpr_go" else id
	check(game.windows._root.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.get_meta("id", "") == want and not b.disabled), "%s: its page has a button for %s" % [kind, id])
	game.windows.close()


var _box: VBoxContainer


## Somewhere to draw a page.
func _page() -> VBoxContainer:
	if is_instance_valid(_box):
		_box.queue_free()
	_box = VBoxContainer.new()
	add_child(_box)
	return _box


## Whether a person could stand somewhere near and have it under the crosshair. They end up where they were.
func _reachable(u: Usable, far := false) -> bool:
	var p := game.player
	var was := p.global_position
	var at := u.global_position
	var found := false
	await get_tree().physics_frame
	for r: float in ([2.2, 2.6, 3.0, 5.0, 8.0] if far else [1.3, 1.7, 1.0, 2.1, 2.6, 3.0]):
		for i in 16:
			var q := at + Vector3(cos(i * TAU / 16.0) * r, 0, sin(i * TAU / 16.0) * r)
			q.y = game.main.world.ground(q, at.y - 0.5, at.y + 1.0)
			var c := CapsuleShape3D.new()
			c.radius = 0.26
			c.height = 1.6
			var s := PhysicsShapeQueryParameters3D.new()
			s.shape = c
			s.transform = Transform3D(Basis.IDENTITY, q + Vector3(0, 1.1, 0))
			s.collision_mask = 3
			s.exclude = [p.get_rid()]
			if not get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty():
				continue
			var eye := q + Vector3(0, Player.EYE + 0.05, 0)
			p.global_position = q + Vector3(0, 0.05, 0)
			p.target = null
			p.aim(eye, (at - eye).normalized())
			if p.target == u:
				found = true
				break
		if found:
			break
	p.global_position = was
	p.target = null
	return found


## Puts the player somewhere, as if they had walked.
func _go(at: Vector3) -> void:
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	await _frames(12)


func _do(st: Dictionary) -> void:
	var id: String = str(st.id).trim_suffix("_again")
	var i: Dictionary = w.active.info
	var rear := game.truck.global_transform * Vector3(0, 0.3, 4.9)
	if st.act[0] == "drive":
		await w.go_to(w.active)
		await _frames(30)
	elif id in ["lights", "lights_on"]:
		w.lights()
	elif id.begins_with("look_"):
		if game.player.perch.is_empty():
			w.climb_in()
		await _frames(4)
		var cup: Usable = w._cupboards[id.trim_prefix("look_")]
		var eye: Vector3 = game.player.cam.global_position
		game.player.aim(eye, (cup.global_position - eye).normalized())
		check(game.player.target == cup, "it can be pointed at from inside: %s (%s)" % [id, Usable.say(game.player.target.label) if game.player.target else "nothing"])
		cup.act.call()
	elif id == "self_test":
		w.self_test()
	elif id in ["restock", "restock_er"]:
		if not game.player.perch.is_empty():
			w.climb_out()
		w.restock()
	elif id == "gloves":
		w.gloves()
	elif id == "scene":
		w.scene_safe()
	elif id.begins_with("take_"):
		w.take_gear(id.trim_prefix("take_"))
	elif id == "near":
		await _go(w.active.at + Vector3(12, 1, 0))
	elif id == "walk":
		await _go(w.body.global_position + w._face * 1.7 + Vector3(0, 0.1, 0))
		await _frames(20)
	elif id.begins_with("ask_"):
		w.ask(id.trim_prefix("ask_"))
	elif id.begins_with("check_"):
		check(w.check(id.trim_prefix("check_")) != "", "something is found: %s" % id)
	elif id.begins_with("measure_"):
		w.measure(id.trim_prefix("measure_"))
	elif id.begins_with("give_"):
		check(w.treat(id.trim_prefix("give_")), "it can be given: %s" % id)
	elif id.begins_with("dx_"):
		w.pages.note(id.trim_prefix("dx_"))
	elif id in ["cpr", "cpr_go"]:
		w.start_cpr()
	elif id == "clear":
		w.stand_clear()
	elif id == "shock":
		w.shock()
	elif id in ["cpr_wait", "wait"]:
		w._spend(15.0)
	elif id == "release":
		if w.active.kind == "sugar":
			# The stretcher was brought for nothing. It has to go back in, and the walk-through says so.
			w.unload()
		w.release()
	elif id == "pack":
		# At the rear doors it can be done as well as beside the patient.
		check(st.at is Usable and w.to_pack() == st.at, "%s: there is something to point at to pack up" % w.active.kind)
		check(w._rear_hint() == "Pack up your bags", "%s: the rear doors offer it too: %s" % [w.active.kind, w._rear_hint()])
		w._rear()
		check(w.active.info.get("packed", false) and w._rear_hint() == "", "%s: and then it is done" % w.active.kind)
	elif id.begins_with("team_"):
		w.call_ahead(id.trim_prefix("team_"))
	elif id.begins_with("go_"):
		await w.transport(id == "go_hot")
		await _frames(30)
	elif id in ["cot_out", "cot_out2", "cot_load", "cot_load2", "cot_load3"]:
		await _go(rear + game.truck.global_basis.z * 1.4)
		w._rear()
	elif id == "cot_there":
		await _go(w.body.global_position + w._face * 3.4 + Vector3(0, 0.1, 0))
		game.player.face(atan2(w._face.x, w._face.z))
		await _frames(4)
	elif id == "cot_nurse":
		var to: Vector3 = w.er().bay - w.nurse.global_position
		to.y = 0.0
		await _go(w.nurse.global_position + to.normalized() * 3.2 + Vector3(0, 0.1, 0))
		game.player.face(atan2(to.x, to.z))
		await _frames(4)
	elif id in ["cot_back", "cot_back2", "cot_back3"]:
		await _go(rear + game.truck.global_basis.z * 1.6)
		game.player.face(game.truck.rotation.y)
		await _frames(4)
	elif id.begins_with("cot_"):
		w._cot_act()
	elif id == "handover":
		w.handover()
	else:
		check(false, "a step nobody knows how to do: %s" % id)
	assert(i != null)


## A call that another player made from where they stand: the patient is there, and no second crash is set up.
func _asked() -> void:
	var s: SignalSite = game.signals.sites.filter(func(q: SignalSite) -> bool: return q.rail.is_empty())[6]
	var at: Vector3 = s.at + Vector3(4, 0, 3)
	var many := game.crashes.events.size()
	check(w.called({"at": at, "nature": "crash", "place": "Elm Street", "scene": true}, [9, 7]) and w.open.size() == 1, "another player's call is on the list")
	check(w.called({"at": at, "nature": "crash", "place": "Elm Street", "scene": true}, [9, 7]) and w.open.size() == 1, "once")
	w.take(w.open[0])
	check(w.active.info.get("told", "") == "coming", "they hear that the medic is coming")
	await w.go_to(w.active)
	var t := 0.0
	while w.body == null and t < 40.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	check(w.body != null and w.body.global_position.distance_to(at) < 9.0, "the patient is where they called from")
	check(game.crashes.events.size() == many, "and nothing else is set up there")
	if w.body:
		await _go(w.body.global_position + Vector3(3.0, 0.2, 0))
		for i in 600:
			await get_tree().process_frame
			if w.active.info.told == "there":
				break
		check(w.active.info.told == "there", "they hear that the medic is there: %s" % w.active.info.told)
	w.give_up()
	var fire: Premises.Place = game.main.premises.places[3]
	var j := w._job_at(fire.gate(-3.0), "fire", "", false)
	check(j.kind == "standby" and j.place == fire, "to stand by at a fire is at that fire")


## Other ambulances, a call passed on by a dispatcher, and a crash that the traffic made.
func _others() -> void:
	var at: Vector3 = game.player.global_position
	w.open.clear()
	check(w.request_ambulance(at + Vector3(300, 0, 0), "crash") and w.open.size() == 1 and w.open[0].kind == "crash", "the medic gets the call that is passed on")
	check(not w.request_ambulance(at + Vector3(300, 0, 0), "crash"), "once")
	w.open.clear()
	await _asked()
	var s: SignalSite = game.signals.sites.filter(func(q: SignalSite) -> bool: return q.rail.is_empty())[4]
	await game.reach(s.d.name, s.at, false)
	var e := w._stage_crash(s, 3)
	await _frames(20)
	e.settled = true
	await _frames(4)
	check(w.open.any(func(j: Dictionary) -> bool: return j.kind == "crash" and is_same(j.get("real"), e)), "a crash of the traffic's own is a call")
	game.crashes.clear()
	# Nobody is a medic: another ambulance goes, and by itself where somebody is hurt.
	game.trade = "signal"
	e = w._stage_crash(s, 4)
	e.settled = true
	var wait := 0.0
	while not e.has("medic") and wait < 5.0:
		await get_tree().process_frame
		wait += get_process_delta_time()
	check(w.ems.waiting.size() == 1, "a crash brings one by itself")
	w.ems.waiting.clear()
	check(w.request_ambulance(s.at, "crash"), "another ambulance is asked for")
	check(not w.request_ambulance(s.at, "crash"), "and only one")
	var t := 0.0
	while w.ems.engine == null and t < 40.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	check(w.ems.engine != null and w.ems.engine.kind == "ambulance", "it sets out after %.0f s" % t)
	Engine.time_scale = 4.0
	t = 0.0
	while w.ems.engine != null and not w.ems.at_door() and t < 160.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	Engine.time_scale = 1.0
	check(w.ems.engine != null and w.ems.at_door(), "and gets there after %.0f s, past %d signals" % [t, w.ems.passed.size()])
	game.trade = "medic"
