class_name MedicPlay
extends RefCounted
## The ambulance crew, played through by its walk-through alone, with the crosshair and the pages' own buttons:
## `medic` the rig check and a chest pain from the call to the handover, `medic_b` a crash, a diabetic who stays at
## home and a heart that has stopped. `--only=` plays one kind, `--steps` prints each step.

const PARTS := {"medic": ["rig", "chest"], "medic_b": ["crash", "sugar", "arrest"], "medic_c": ["asthma", "allergy", "stroke", "overdose", "fall", "worker", "heat", "cold", "lift", "standby"]}

var t: Node
var game: Game
var p: Player
var w: MedicTrade
var _last := {}
var _shot := {}


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	w = game.medic
	game.set_process(true)
	w.finished.connect(func(r: Dictionary) -> void: _last = r)


func call_(part: String) -> void:
	for k: String in PARTS.get(part, PARTS.medic):
		if GameState.args.has("only") and GameState.args.only != k:
			continue
		await follow(k)


## Seconds of the game's own time: a busy machine gets through fewer of them than the clock on the wall says.
func fast(seconds: float) -> void:
	Engine.time_scale = 6.0
	var gone := 0.0
	while gone < seconds:
		await t.get_tree().process_frame
		gone += t.get_process_delta_time()
	Engine.time_scale = 1.0


func follow(kind: String) -> void:
	Kit.reset()
	var j := w.make(kind)
	t.ok(w.spot(j).name != "", "%s: there is a place for it" % kind)
	if w.spot(j).name == "":
		return
	w.take(j)
	t.ok(not w.ready_to_close(), "%s: not finished before it is begun" % kind)
	w.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	var n := 0
	while n < 220:
		n += 1
		w.helper.refresh()
		var st: Dictionary = w.helper.step
		if st.is_empty() or st.act[0] == "report":
			break
		if GameState.args.has("steps") and st.id != last:
			print("  %s: %s | %s" % [kind, st.do, Keys.fill(w.helper.how())])
		same = same + 1 if st.id == last else 0
		last = st.id
		if same > (60 if st.act[0] == "wait" else 9):
			t.ok(false, "%s: stuck at %s: %s (eye %s, ambulance %s)" % [kind, st.id, st.do, p.cam.global_position, game.truck.global_position])
			break
		await obey(st, kind)
		await t.frames(3)
		if st.id in ["walk", "cot_move", "cpr", "cot_out2", "handover", "gloves"] and not _shot.has(kind + st.id):
			_shot[kind + st.id] = true
			await t.pic("md_%s_%s" % [kind, st.id])
			# Whoever has just left the call and come back stands before it again.
			if st.id == "walk" and is_instance_valid(w.body):
				await view("md_%s_side" % kind, w.body.global_transform * Vector3(1.9, 1.6, -1.6), w.body.global_position + Vector3(0, 0.5, 0))
			elif st.id == "cot_move" and is_instance_valid(w.cot):
				await view("md_%s_cot" % kind, w.cot.global_transform * Vector3(1.6, 1.3, -0.3), w.cot.global_transform * Vector3(0, 0.5, 0.2))
		if st.id.begins_with("team_") and kind in ["chest", "crash"] and not _shot.has(kind + "in"):
			_shot[kind + "in"] = true
			await view("md_%s_inside" % kind, game.truck.global_transform * Vector3(0.75, 2.3, 0.0), game.truck.global_transform * Vector3(-0.3, 1.1, 2.4))
			await view("md_%s_bay" % kind, game.truck.global_transform * Vector3(5.0, 3.0, 8.0), game.truck.global_transform * Vector3(0, 1.2, 0))
	if game.windows.busy():
		game.windows.close()
	if not p.perch.is_empty():
		w.climb_out()
	await fast(0.5)
	t.ok(w.ready_to_close(), "%s: ready for the report: %s" % [kind, w.checks().filter(func(c: Array) -> bool: return not c[1])])
	if not w.ready_to_close():
		w.give_up()
		return
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await t.frames(3)
	t.ok(press("", "File the report"), "%s: the report can be filed" % kind)
	await t.frames(3)
	t.ok(game.windows.open_ == "result" and w.active.is_empty(), "%s: it is filed" % kind)
	t.ok(_last.get("total", 0) >= 95, "%s: nearly a hundred: %s" % [kind, _last])
	print("  %s: %s of 100, %d steps" % [kind, _last.get("total"), n])
	await t.pic("md_%s_result" % kind)
	game.windows.close()
	await fast(0.5)


## What can be seen from somewhere else than the player's eyes.
func view(name_: String, from: Vector3, to: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	cam.attributes = p.cam.attributes
	cam.near = 0.05
	cam.far = p.cam.far
	game.add_child(cam)
	cam.fov = 60.0
	cam.look_at_from_position(from, to)
	cam.current = true
	await t.pic(name_)
	p.cam.current = true
	cam.queue_free()


func press(id: String, text := "") -> bool:
	for h: Control in [game.windows._root, game.windows._glass_hold]:
		for b: Button in h.find_children("*", "Button", true, false):
			if not b.disabled and (id != "" and b.get_meta("id", "") == id or id == "" and b.text == text):
				b.pressed.emit()
				return true
	return false


## The page a step of the walk-through is done on.
static func page_of(id: String, verb: String) -> String:
	if id == "release" or verb == "page":
		return "Hospital"
	if id.begins_with("dx_"):
		return "Record"
	if id.begins_with("ask_") or id in ["check_look", "check_fast"]:
		return "Talk"
	return "Monitor" if verb == "screen" else "Treat"


## Opens a page and presses its button.
func on_page(page: String, id: String, kind: String) -> void:
	w.pages.care(page)
	await t.frames(3)
	if not _shot.has(page + kind) and kind in ["chest", "arrest"]:
		_shot[page + kind] = true
		await t.pic("md_page_%s_%s" % [kind, page.to_lower()])
	t.ok(press(id), "%s: the page has a button for %s" % [kind, id])
	await t.frames(2)
	while game._moving:
		await t.frames(2)
	if game.windows.busy():
		game.windows.close()


func obey(st: Dictionary, kind: String) -> void:
	var id: String = str(st.id).trim_suffix("_again")
	var verb: String = st.act[0]
	Kit.tool = {"care": "keys", "screen": "meter"}.get(verb, "hands")
	match verb:
		"drive":
			await w.go_to(w.active)
			await fast(2.0)
		"press": w.lights()
		"page": await on_page("Hospital", id, kind)
		"care", "screen":
			var u := await aim(st, st.at)
			if u:
				p.use()
				await t.frames(2)
				t.ok(game.windows.open_ == "care", "%s: the patient's page opens at: %s" % [kind, st.do])
			await on_page(page_of(id, verb), "cpr" if id == "cpr_go" else id, kind)
		"wait":
			if st.at != null and w.active.info.push:
				await push_to(st)
			elif id in ["walk", "near"]:
				await walk_to(st.at if st.at is Vector3 else (st.at as Node3D).global_position, 3.0 if id == "walk" else 12.0)
			else:
				await fast(6.0)
		"use", "hands", "hold":
			if id.begins_with("look_") or id == "self_test":
				if p.perch.is_empty():
					var d := await aim(st, w._lockers.door)
					if d:
						p.use()
					await t.frames(3)
					return
			elif not p.perch.is_empty():
				p.perch.lower.call()
				await t.frames(3)
			if id.begins_with("cot_") and w.active.info.push:
				w._cot_act() if id not in ["cot_load", "cot_load2", "cot_load3"] else w.load_()
				return
			var u := await aim(st, st.at)
			if u == null:
				return
			if verb == "hold":
				t.ok(Usable.say(p.target.second_hint) != "", "%s: there is longer work at: %s" % [kind, st.do])
				p.target.second.call()
			else:
				t.ok(Usable.say(p.target.hint) != "", "%s: it says what can be done: %s" % [kind, st.do])
				p.use()
			await fast(0.3)


func walk_to(at: Vector3, r: float) -> void:
	for i in 16:
		var q := at + Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0)) * r
		q.y = game.main.world.ground(q, at.y, at.y + 1.0)
		if stands(q):
			p.global_position = q + Vector3(0, 0.05, 0)
			break
	await fast(1.0)


func stands(q: Vector3) -> bool:
	var s := PhysicsShapeQueryParameters3D.new()
	var c := CapsuleShape3D.new()
	c.radius = 0.26
	c.height = 1.6
	s.shape = c
	s.transform = Transform3D(Basis.IDENTITY, q + Vector3(0, 1.1, 0))
	s.collision_mask = 3
	return p.get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty()


## Walks with the stretcher in front until the step is done.
func push_to(st: Dictionary) -> void:
	var to: Vector3 = (st.at as Node3D).global_position if st.id not in ["cot_back", "cot_back2", "cot_back3"] else game.truck.global_transform * Vector3(0, 0, 4.9)
	for i in 16:
		var a := i * TAU / 16.0
		var q := to + Vector3(cos(a), 0, sin(a)) * 3.1
		q.y = game.main.world.ground(q, to.y, to.y + 1.2)
		if not stands(q):
			continue
		p.global_position = q + Vector3(0, 0.05, 0)
		var d := to - q
		p.face(atan2(-d.x, -d.z), -0.3)
		await fast(0.6)
		w.helper.refresh()
		if w.helper.step.get("id", "") != st.id:
			return


func aim(st: Dictionary, what: Variant) -> Usable:
	if what == null:
		t.ok(false, "nothing to point at: %s" % st.do)
		return null
	var at: Vector3 = what if what is Vector3 else (what as Node3D).global_position
	var fits := func() -> bool: return p.target != null and p.target == what
	if not p.perch.is_empty():
		var d := at - p.cam.global_position
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.frames(3)
		p._find()
		if fits.call():
			return p.target
		t.ok(false, "from inside, cannot point at it: %s (%s)" % [st.do, Usable.say(p.target.label) if p.target else "nothing"])
		return null
	# The scene is looked at on the way in, everything else from beside it.
	for r: float in ([5.0, 6.5, 4.0, 3.0, 2.6, 2.2, 8.0] if st.id == "scene" else [1.3, 1.7, 1.0, 2.1, 2.6, 3.0]):
		for i in 16:
			var q := at + Vector3(cos(i * TAU / 16.0) * r, 0, sin(i * TAU / 16.0) * r)
			q.y = game.main.world.ground(q, at.y - 0.5, at.y + 1.0)
			if not stands(q):
				continue
			p.global_position = q + Vector3(0, 0.05, 0)
			p.velocity = Vector3.ZERO
			p._blend = 1.0
			var eye := q + Vector3(0, Player.EYE + 0.05, 0)
			p.target = null
			p.aim(eye, (at - eye).normalized())
			if not fits.call():
				continue
			await t.frames(2)
			var d := at - p.cam.global_position
			p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
			await t.frames(2)
			p._find()
			if fits.call():
				return p.target
	t.ok(false, "cannot point at it: %s" % st.do)
	return null
