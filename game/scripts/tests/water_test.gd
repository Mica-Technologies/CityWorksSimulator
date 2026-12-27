class_name WaterTest
extends RefCounted
## Every kind of call of the water department, done by the walk-through alone: go where it points, take the
## tool it names, and press what it says.

var t: Node
var g: Game
var w: WaterTrade


func _init(test: Node) -> void:
	t = test
	g = test.game
	w = g.water


func call_(part: String) -> void:
	if part == "water":
		_net()
	var all := w.kinds().keys()
	var half := {"water": all.slice(0, 4), "water_b": all.slice(4, 8), "water_c": all.slice(8, 10), "water_d": all.slice(10)}
	for k: String in half.get(part, all) if not GameState.args.has("only") else [GameState.args.only]:
		await _job(k)


func _net() -> void:
	var n := w.net
	t.ok(n.pipes.size() > 1000 and n.hydrants.size() > 1000, "%d mains, %d valves, %d hydrants" % [n.pipes.size(), n.valves.size(), n.hydrants.size()])
	var dry := 0
	var odd := 0
	for p in n.pipes.size():
		if not n.fed(p):
			dry += 1
		else:
			var y := n.valve_at(n.pipes[p].v[0]).y if int(n.pipes[p].v[0]) >= 0 else 80.0
			var s := n.static_psi(p, y)
			if s < 30.0 or s > 130.0:
				odd += 1
	t.ok(dry < n.pipes.size() * 0.03, "the tower reaches the city: %d mains without water" % dry)
	t.ok(odd < n.pipes.size() * 0.05, "%d mains have too much or too little pressure" % odd)
	var p := 0
	while n.cut_off(p).size() != 2 or not n.fed(p) or int(n.pipes[p].v[0]) < 0 or p == int(n.tower.pipe):
		p += 1
	var before := range(n.pipes.size()).filter(func(q: int) -> bool: return n.fed(q)).size()
	for v: int in n.cut_off(p):
		n.turn(v, 0.0)
	var after := range(n.pipes.size()).filter(func(q: int) -> bool: return n.fed(q)).size()
	t.ok(not n.fed(p) and n.psi(p, 80.0) == 0.0, "two valves cut a main off")
	t.ok(before - after < 6, "and little else: %d lost" % (before - after))
	n.reset()
	t.ok(n.fed(p), "it comes back")


func _job(kind: String) -> void:
	Kit.reset()
	var j := w.make(kind)
	t.ok(j.has("spot"), "%s has a place" % kind)
	if not j.has("spot"):
		return
	w.take(j)
	await w.go_to(j)
	w.helper.turn(true)
	g.truck.set_cones(false)
	var c: WaterCoach = w.helper
	var end := Time.get_ticks_msec() + 100000
	var last := ""
	var same := 0
	var n := 0
	while Time.get_ticks_msec() < end:
		await t.frames(3)
		c.refresh()
		if c.step.is_empty():
			continue
		if c.step.id == "report":
			break
		if c.step.id != last:
			last = c.step.id
			same = 0
			# A big main has big valves, and they take their time: only standing still is a failure.
			end = Time.get_ticks_msec() + 100000
			n += 1
			if GameState.args.has("steps"):
				print("  %s: %s" % [last, c.step.do])
		same += 1
		if same > 24:
			break
		await _do(c)
		if GameState.args.has("pics") and last in ["clean", "clamp", "clear", "jet", "mend", "swap", "own", "fill", "gas"] or GameState.args.has("pics") and same == 1 and n < 4:
			await t.pic("water_%s_%d_%s" % [kind, n, last])
	t.ok(c.step.get("id", "") == "report", "%s: the walk-through leads to the report (stopped at %s: %s; %s)" % [kind, c.step.get("id", "nothing"), c.step.get("do", ""), g.player.target.label if g.player.target and g.player.target.label is String else ""])
	var open: Array = w.checks().filter(func(x: Array) -> bool: return not x[1]).map(func(x: Array) -> String: return x[0])
	t.ok(open.is_empty(), "%s: everything is done %s" % [kind, open])
	if not open.is_empty():
		w.give_up()
		return
	var r := w.close(kind)
	t.ok(r.total >= 90, "%s: %d marks in %d minutes %s" % [kind, r.total, r.minutes, r.notes])


func _do(c: WaterCoach) -> void:
	var s: Dictionary = c.step
	match s.act[0]:
		"wait":
			await t.get_tree().create_timer(1.5).timeout
			return
		"page":
			if s.id == "811":
				w._call_811()
			else:
				w._paint(w.right_class())
			g.windows.close()
			return
		"fetch":
			Kit.load_up(s.id.substr(4))
			return
		"drive":
			await w.go_to(w.active)
			return
	if s.id == "cones":
		g.truck.set_cones(true)
		return
	var at: Vector3 = c.where()
	Kit.tool = {"turn": "keys", "hook": "keys", "gauge": "meter", "mark": "meter"}.get(s.act[0], "hands")
	# Step up to it from whichever side is free.
	for k in 8:
		var a := k * TAU / 8.0
		var p := at + Vector3(sin(a), 0, cos(a)) * 1.25
		p.y = g.main.world.ground(p, at.y, at.y + 1.5) + 0.03
		g.player.global_position = p
		g.player.velocity = Vector3.ZERO
		var d := at - (p + Vector3(0, 1.62, 0))
		g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.get_tree().physics_frame
		await t.frames(3)
		if s.act[0] == "mark" or g.player.target != null and g.player.target.global_position.distance_to(at) < 0.6:
			break
	if s.act[0] != "mark" and (g.player.target == null or s.act[0] == "turn" and not g.player.target.info.has("turn")):
		# A car that waits for whoever is in the road may stand on it: step aside and let it go.
		g.player.global_position += Vector3(0, 0, 30)
		await t.get_tree().create_timer(3.0).timeout
		return
	if s.act[0] == "mark":
		g.player.global_position = Vector3(at.x, g.player.global_position.y, at.z)
		g.player.face(0.0, 0.9)
		await t.frames(6)
		Input.action_press("work")
		await t.frames(3)
		Input.action_release("work")
		return
	if s.act[0] in ["turn", "hold"]:
		Input.action_press("work")
		var id: String = s.id
		var stop := Time.get_ticks_msec() + 14000
		var began := Time.get_ticks_msec()
		var u: Usable = g.player.target
		var lost := 0.0
		while Time.get_ticks_msec() < stop and c.step.get("id", "") == id and not w._held_at_end:
			await t.get_tree().process_frame
			# A car has stopped on the lid meanwhile, and it stays for as long as somebody stands in front of it. Holding on
			# would only make the line behind it longer: the next try steps aside.
			lost = 0.0 if g.player.target == u else lost + t.get_process_delta_time()
			if s.act[0] == "turn" and lost > 0.6:
				break
			# A test holds no keys for the player, so the end of the hold is called here.
			if is_instance_valid(u) and u.hold < 100.0 and Time.get_ticks_msec() - began > u.hold * 300.0:
				u.second.call()
				break
		Input.action_release("work")
		await t.frames(2)
	else:
		g.player.use()
