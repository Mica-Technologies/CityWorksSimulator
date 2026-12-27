class_name EnginePlay
extends RefCounted
## Runs with the fire engine, done by the walk-through alone: go where it points, take the tool it names, and do
## what it says. `engine` is a room fire from the tones to the report, with a drive of its own; `engine_b` is an
## alarm with no fire, a car fire and a broken sprinkler; `engine_c` is wires down and a lift assist.

const MOST := 420000                 # milliseconds a run may take

var t: Node
var g: Game
var e: EngineCompany


func _init(test: Node) -> void:
	t = test
	g = test.game
	e = g.engine


func call_(part: String) -> void:
	var list: Array = {"engine": ["room_fire"], "engine_b": ["false_alarm", "car_fire", "pipe"], "engine_c": ["wires", "medical"]}.get(part, ["room_fire"])
	if GameState.args.has("only"):
		list = [GameState.args.only]
	if GameState.args.has("seed"):
		e._rng.seed = int(GameState.args.seed)
	if part == "engine":
		await _emitter()
	for k: String in list:
		await _job(k)


## The green: the engine stands before a signal it has to wait for, with its lights on.
func _emitter() -> void:
	await t.frames(30)
	t.ok(g.truck is EngineTruck, "the crew has an engine")
	t.ok(is_instance_valid(e._rack) and is_instance_valid(e._sheet) and is_instance_valid(e._desk), "gear, run sheet and a computer in the station")
	await t.pic("engine_station")
	var near: SignalSite = null
	for s: SignalSite in g.signals.sites:
		if near == null or s.at.distance_to(e.base().at(30, 0, 40)) < near.at.distance_to(e.base().at(30, 0, 40)):
			near = s
	await g.reach("a signal", near.at, true)
	await t.frames(60)
	var a: Dictionary = {}
	for q: Dictionary in near.approaches:
		if near.evp.has(int(q.phase)):
			a = q
	if a.is_empty():
		t.ok(true, "the nearest signal has no detector for engines: nothing to try there")
		return
	var h := Vector3(a.heading[0], 0, a.heading[1])
	var at := Vector3(a.stop[0], a.stop[1], a.stop[2]) - h * 40.0
	at.y = g.main.world.ground(at, at.y, at.y + 4.0)
	g.truck.put(at, h)
	g.truck.get_in(g.player)
	e.truck.set_lights(true)
	e.truck.set_siren("wail")
	var seen := false
	var green := false
	var stop := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < stop and not green:
		await t.get_tree().create_timer(0.25).timeout
		seen = seen or near.evp_seen.get(int(a.phase), 0.0) > 0.0
		green = seen and near.aspect(a) in ["G", "GA"]
	t.ok(seen, "the signal sees the emitter")
	t.ok(green, "and gives the engine the green")
	await t.pic("engine_green")
	e.truck.set_lights(false)
	g.truck.speed = 0.0
	g.truck.get_out()


func _job(kind: String) -> void:
	Kit.reset()
	e.coat = false
	e.pack = AirPack.new()
	await g.visit(e.base(), true)
	await t.frames(20)
	var j := e.make(kind)
	t.ok(e.spot(j).name != "", "%s has a place" % kind)
	if e.spot(j).name == "":
		return
	if kind == "room_fire":
		j.info.dead = true
	e.take(j)
	e.helper.turn(true)
	var c: EngineCoach = e.helper
	var end := Time.get_ticks_msec() + MOST
	var last := ""
	var same := 0
	var since := 0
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
			since = Time.get_ticks_msec()
			n += 1
			if GameState.args.has("steps"):
				print("  %s: %s" % [last, c.step.do])
		# The floor plan is made on another thread, which on a busy computer may not get its turn for minutes.
		if not (last == "ready" and e.place() and not (e.place().ready and e.place().fire.nav_ready())):
			same += 1
		# Tries and seconds: on a fast machine many frames pass before the game has had time for anything.
		if same > (400 if c.step.act[0] in ["spray", "wait"] else 24) and Time.get_ticks_msec() - since > 12000:
			break
		await _do(c, same)
		if same == 1 and last in ["sheet", "coat", "drive", "panel", "spray", "throttle", "find0", "fan_set", "overhaul", "hood", "clue", "dead", "care", "desk", "couple"]:
			await t.pic("engine_%s_%d_%s" % [kind, n, last])
	if c.step.get("id", "") != "report":
		print(_where(c))
	t.ok(c.step.get("id", "") == "report", "%s: the walk-through leads to the report (stopped at %s: %s)" % [kind, c.step.get("id", "nothing"), c.step.get("do", "")])
	var left: Array = e.checks().filter(func(x: Array) -> bool: return not x[1]).map(func(x: Array) -> String: return x[0])
	t.ok(left.is_empty(), "%s: everything is done %s" % [kind, left])
	if not left.is_empty():
		e.give_up()
		return
	if kind == "room_fire":
		t.ok(e.did("dead_hydrant") > 0 and e.did("hydrant") > 0, "the first hydrant was dead, and the second gave water")
		t.ok(e.did("rescued") > 0, "somebody was brought out")
	# A call that was left and taken up again is another one by now, and may have another cause.
	var r := e.close(e.active.info.get("cause", ""))
	t.ok(r.total >= 85, "%s: %d marks in %d minutes %s" % [kind, r.total, r.minutes, r.notes])
	await t.frames(20)


## All that says why a step cannot be done: who stands where, what is in the line of sight, and what holds the hose.
func _where(c: EngineCoach) -> String:
	var p := g.player
	var to: Variant = c.where()
	var l := ["STUCK at %s after %s" % [c.step.get("id", "nothing"), c.step.get("act", [])], "at %s" % e.spot(e.active).name,
		"player %s, pointing at %s" % [p.global_position.snappedf(0.01), p.target.name_ if p.target and "name_" in p.target else p.target],
		"engine %s, %.1f m off" % [e.truck.global_position.snappedf(0.01), e.truck.global_position.distance_to(p.global_position)]]
	var b := e.place()
	if b:
		l.append("the building is up: %s, its floor plan is ready: %s, the trouble has begun: %s, %s s before the call" % [b.ready, b.ready and b.fire.nav_ready(), e.info().get("planted", false), e.info().get("lead")])
	if to is Vector3:
		var eye := p.cam.global_position
		l.append("goes to %s, %.1f m from the player, %.1f m from the engine" % [(to as Vector3).snappedf(0.01), eye.distance_to(to), e.truck.global_position.distance_to(to)])
		var hit := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + (to - eye) * 1.02, 3 | Usable.LAYER, [p.get_rid()]))
		l.append("in the line of sight: %s" % ("nothing" if hit.is_empty() else "%s under %s at %s" % [hit.collider, hit.collider.get_parent().name, (hit.position as Vector3).snappedf(0.01)]))
	for k: String in e.lines:
		var h: EngineLine = e.lines[k]
		if is_instance_valid(h) and h.out:
			l.append("%s line: %.0f of %.0f m out, in hand %s, charged %s, bends %s" % [k, h.laid_length(), h.length, h.nozzle_held, h.charged(), h.points])
	return "\n  ".join(l)


func _do(c: EngineCoach, same: int) -> void:
	var s: Dictionary = c.step
	var p := g.player
	match s.act[0]:
		"wait":
			await t.get_tree().create_timer(0.5).timeout
			return
		"lights":
			e.truck.set_lights(true)
			return
		"siren":
			e.truck.set_siren("wail")
			return
		"use_seat":
			g.truck.speed = 0.0
			g.truck.get_out()
			return
		"drive":
			await e.go_to(e.active)
			return
		"mask":
			e._mask()
			return
		"drop":
			p.hands.drop()
			return
		"page":
			if s.id == "called":
				e.call_power()
			else:
				await g.visit(e.base(), true)
			return
	var to: Variant = c.where()
	if to == null:
		await t.frames(10)
		return
	var at: Vector3 = to
	Kit.tool = {"pry": "keys", "tic": "light"}.get(s.act[0], "hands")
	if s.act[0] == "go":
		await _walk_to(at)
		return
	if s.act[0] in ["spray", "tic"]:
		await _walk_to(at, 3.0)
		_face(at)
		p.hands.squeeze_override = s.act[0] == "spray"
		await t.get_tree().create_timer(0.6).timeout
		p.hands.squeeze_override = false
		return
	# Step up to it from whichever side is free. What hangs over a shelf is seen from the next aisle, or from right under it.
	var r: float = [1.3, 0.4, 2.0, 2.8][maxi(same - 1, 0) % 4]
	for k in 8:
		var a := (k + same) * TAU / 8.0
		var q := at + Vector3(sin(a), 0, cos(a)) * r
		if e.inside() or e.place() and e.place().ready and e.place().fire.sim.room_at(at) >= 0:
			q.y = _floor(at)
		else:
			q.y = g.main.world.ground(q, at.y - 1.0, at.y + 1.5) + 0.03
		if r != 1.3 and not _free(q):
			continue
		p.global_position = q
		p.velocity = Vector3.ZERO
		_face(at)
		await t.get_tree().physics_frame
		await t.frames(3)
		if p.target != null and p.target.global_position.distance_to(at) < 0.05 or s.at is Node3D and p._target() != null and (p._target() as Node3D).global_position.distance_to(at) < 1.2:
			break
	if p.target == null or p._target() == null and p.target.global_position.distance_to(at) > 0.05:
		return
	if r != 1.3 and GameState.args.has("steps"):
		print("  %s: done from %.1f m to the side" % [s.id, r])
	if s.act[0] in ["hold", "pry"]:
		if p.target.second.is_valid():
			p.target.second.call()
	else:
		p.use()
	await t.frames(4)
	if p.close_up:
		p.step_back()
	if g.windows.visible:
		g.windows.close()


## Somebody could stand there, and walk there.
func _free(q: Vector3) -> bool:
	var c := CapsuleShape3D.new()
	c.radius = 0.26
	c.height = 1.6
	var s := PhysicsShapeQueryParameters3D.new()
	s.shape = c
	s.transform.origin = q + Vector3(0, 1.1, 0)
	s.collision_mask = 3
	s.exclude = [g.player.get_rid()]
	var b := e.place()
	return g.player.get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty() and not (b and b.ready and b.fire.nav_ready() and e.sim().room_at(q + Vector3.UP) >= 0 and not b.fire.crowd.reachable(q))


func _floor(at: Vector3) -> float:
	var ri := e.place().fire.sim.room_at(at)
	return (e.place().fire.sim.rooms[ri].floor_y if ri >= 0 else at.y - 1.0) + 0.05


## No wall between: in the same room, or both out of doors.
func _same_room(at: Vector3) -> bool:
	return e.sim() == null or e.sim().room_at(at) == e.sim().room_at(g.player.global_position + Vector3.UP)


func _face(at: Vector3) -> void:
	var d := at - (g.player.global_position + Vector3(0, 1.62, 0))
	g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))


## Goes along the way the building's own people would take, a metre at a time.
func _walk_to(at: Vector3, near := 0.6) -> void:
	var p := g.player
	var way := PackedVector3Array([at])
	var b := e.place()
	if b and b.ready and b.gap(p.global_position) < 60.0:
		var found := b.fire.crowd.path(p.global_position, at)
		if found.size() > 1:
			way = found
	for q: Vector3 in way:
		for i in 60:
			var d := q - p.global_position
			d.y = 0.0
			if d.length() < 0.3 or Vector2(at.x - p.global_position.x, at.z - p.global_position.z).length() < near and _same_room(at):
				break
			var to := p.global_position + d.limit_length(0.8)
			to.y = q.y + 0.05 if way.size() > 1 else p.global_position.y
			p.global_position = to
			p.velocity = Vector3.ZERO
			if b and b.ready:
				for door: Variant in b.fire.crowd.doors:
					if is_instance_valid(door) and not door.is_open and door._middle().distance_to(to + Vector3.UP) < 1.6 and not door.has_meta("jammed"):
						door.open_for(to)
			await t.frames(2)
	await t.get_tree().physics_frame
