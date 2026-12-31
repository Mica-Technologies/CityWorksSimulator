class_name PavingTest
extends RefCounted
## Every kind of work of the paving company, done by the walk-through alone, machines and all.

var t: Node
var g: Game
var w: PavingTrade
var _n := 0


func _init(test: Node) -> void:
	t = test
	g = test.game
	w = g.paving


func call_(part: String) -> void:
	var parts := {"paving": ["pothole", "trench", "crack", "manhole", "screed_fuse", "screed_igniter"], "paving_forms": ["pothole:soft", "pothole:leak", "trench:deep", "crack:wide"], "paving_b": ["overlay"], "paving_c": ["mill_fill"]}
	for k: String in parts[part] if not GameState.args.has("only") else [GameState.args.only]:
		await _job(k)


func _job(kind: String) -> void:
	Kit.reset()
	var whole := kind
	kind = Forms.ask(kind)
	var j := w.make(kind)
	t.ok(Forms.of(j, w.forms()) == Forms.only and Fit.job(j, "paving", g), "%s: it is that form, and may be sent" % whole)
	t.ok(j.has("spot"), "%s has a place" % kind)
	if not j.has("spot"):
		return
	w.take(j)
	await w.go_to(j)
	w.helper.turn(true)
	g.truck.set_cones(false)
	var c: PavingCoach = w.helper
	var end := Dice.msec() + 200000
	var last := ""
	var same := 0
	_n = 0
	while Dice.msec() < end:
		await t.frames(3)
		c.refresh()
		if c.step.is_empty():
			continue
		if c.step.id == "report":
			break
		if c.step.id != last:
			last = c.step.id
			same = 0
			_n += 1
			if GameState.args.has("steps"):
				print("  %s: %s" % [last, c.step.do])
		same += 1
		if same > 24:
			break
		await _do(c, kind)
		if GameState.args.has("pics") and same == 1:
			await t.pic("paving_%s_%02d_%s" % [kind, _n, last])
	t.ok(c.step.get("id", "") == "report", "%s: the walk-through leads to the report (stopped at %s: %s)" % [kind, c.step.get("id", "nothing"), c.step.get("do", "")])
	var open: Array = w.checks().filter(func(x: Array) -> bool: return not x[1]).map(func(x: Array) -> String: return x[0])
	t.ok(open.is_empty(), "%s: everything is done %s" % [kind, open])
	if not open.is_empty():
		w.give_up()
		return
	if w.lay:
		print("  %.0f%% of the mat is tight, heat %.0f, tests %s" % [w.lay.good() * 100.0, w.lay.heat[0], w.active.info.tests])
	var r := w.close(kind)
	t.ok(r.total >= 90, "%s: %d marks in %d minutes %s" % [whole, r.total, r.minutes, r.notes])


func _hold(action: String, until: Callable, limit := 60.0) -> void:
	Input.action_press(action)
	Engine.time_scale = 3.0
	var stop := Dice.msec() + int(limit * 1000.0)
	while Dice.msec() < stop and not until.call():
		await t.get_tree().process_frame
	Input.action_release(action)
	Engine.time_scale = 1.0
	await t.frames(2)


func _tap(action: String) -> void:
	Input.action_press(action)
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	Input.action_release(action)
	await t.frames(2)


func _do(c: PavingCoach, kind: String) -> void:
	var s: Dictionary = c.step
	var r := w.riding
	match s.act[0]:
		"jobs":
			t.ok(not w.actions(w.active).is_empty(), "%s: the button is on the Jobs page" % kind)
			w.actions(w.active)[0][1].call()
			return
		"wait":
			await t.get_tree().create_timer(1.5).timeout
			return
		"fetch":
			Kit.load_up(s.id.substr(4))
			return
		"drive":
			await w.go_to(w.active)
			return
		"switch":
			await _tap("work")
			return
		"off":
			g.player.perch.lower.call()
			return
		"go":
			var began := Dice.msec()
			var shot := [false]
			await _hold("forward", func() -> bool:
				if not shot[0] and Dice.msec() - began > 4000 and GameState.args.has("pics"):
					shot[0] = true
					_look(kind, r)
				return w.done(r.kind))
			await _hold("back", func() -> bool: return absf(r.v) < 0.1, 2.0)
			if r.kind == "paver":
				t.ok(w._dump == null or not w._dump.up, "the truck has let its bed down and gone before the paver is at the end")
			return
		"roll":
			for side: float in [-0.78, 0.78]:
				for n in 4:
					var ahead := n % 2 == 0
					await _hold("forward" if ahead else "back", func() -> bool:
						var left: bool = r.x > side + 0.04
						var right: bool = r.x < side - 0.04
						if left != Input.is_action_pressed("left"):
							if left: Input.action_press("left")
							else: Input.action_release("left")
						if right != Input.is_action_pressed("right"):
							if right: Input.action_press("right")
							else: Input.action_release("right")
						return r.s > Lay.LONG + 0.5 if ahead else r.s < 0.0, 30.0)
					if side < 0.0 and n == 1:
						_look(kind, r)
			Input.action_release("left")
			Input.action_release("right")
			return
	if s.id == "cones":
		g.truck.set_cones(true)
		return
	var at: Vector3 = c.where()
	Kit.tool = {"gauge": "meter", "look": "meter", "test": "meter"}.get(s.act[0], "hands")
	for k in 8:
		var a := k * TAU / 8.0
		var far := 1.6 if at.y - w.active.info.at.y < 0.6 else 3.0
		if w.active.kind.begins_with("screed"):
			far = 1.3
		var p := at + Vector3(sin(a), 0, cos(a)) * far
		p.y = g.main.world.ground(p, at.y, at.y + 1.5) + 0.03
		g.player.global_position = p
		g.player.velocity = Vector3.ZERO
		var d := at - (p + Vector3(0, 1.62, 0))
		g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.get_tree().physics_frame
		await t.frames(3)
		if s.act[0] == "test" or g.player.target != null and g.player.target.global_position.distance_to(at) < 0.8:
			break
	if s.act[0] == "look":
		await t.frames(4)
		return
	if s.act[0] == "test":
		await _tap("work")
		return
	var u := g.player.target
	if u == null:
		g.player.global_position += Vector3(0, 0, 30)
		await t.get_tree().create_timer(2.0).timeout
		return
	if s.act[0] in ["hold", "second"]:
		await t.get_tree().create_timer(u.hold * 0.3).timeout
		if is_instance_valid(u):
			u.second.call()
	else:
		g.player.use()


## A picture from the side of the street, with the machine at work.
func _look(kind: String, r: Rig) -> void:
	if not GameState.args.has("pics"):
		return
	var cam := Camera3D.new()
	t.add_child(cam)
	cam.fov = 60.0
	cam.global_position = w.lay.spot(r.s + 5.5, 6.5) + Vector3(0, 2.7, 0)
	cam.look_at(r.global_position + Vector3(0, 0.9, 0))
	cam.current = true
	await t.pic("paving_%s_side_%s" % [kind, r.kind])
	g.player.cam.current = true
	cam.queue_free()
	if w.riding == r:
		await t.pic("paving_%s_seat_%s" % [kind, r.kind])
