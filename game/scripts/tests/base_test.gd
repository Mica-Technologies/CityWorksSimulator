class_name BaseTest
extends RefCounted
## The engine leaves its station: the door goes up, it pulls out, joins the traffic and is backed in again.
## Run with --auto=bases, and --only=<place> for one house.

var t: Node
var game: Game


func _init(test: Node) -> void:
	t = test
	game = test.game


func until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await t.get_tree().process_frame
	return false


func call_() -> void:
	game.set_process(true)
	if GameState.args.get("only", "") == "clear":
		for p: Premises.Place in game.main.premises.places:
			if p.d.plan in ["public_safety", "fire_station"] or str(p.d.plan).begins_with("base_"):
				await _clear(p)
		return
	for id: String in [GameState.args.get("only", "")] if GameState.args.has("only") else ["station_2", "headquarters"]:
		await _house(id)


func _house(id: String) -> void:
	var p: Premises.Place = game.main.premises.find(id)
	await game.visit(p, false)
	t.ok(await until(func() -> bool: return p.ready and game.main.dress.stages.has(id), 40.0), "%s stands and is fitted out" % id)
	if not game.main.dress.stages.has(id):
		return
	var to: Turnout = game.main.dress.turnout
	to.tested = true
	var front := p.at(p.d.size[0] / 2.0 + 14.0, 0.0, p.d.size[1] - 2.0)
	game.player.global_position = front + Vector3(0, game.main.world.ground(front, front.y - 3.0, front.y + 3.0) - front.y + 0.05, 0)
	var stage: Stage = game.main.dress.stages[id]
	var rig: Vector3 = stage.rigs[0].node.global_position
	var cam := Camera3D.new()
	t.add_child(cam)
	cam.look_at_from_position(front + Vector3(6, 2.6, 5), rig + Vector3(0, 1.0, 12))
	cam.fov = 80
	cam.current = true
	await t.frames(30)
	# A door down the street, as an alarm there would send it.
	var away := p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] + 3.0) + Vector3(0, 0, 0)
	var far: Vector3 = away
	for q: Array in game.main.traffic._near:
		var l: Traffic.Lane = game.main.traffic.lane(q[0])
		var m: Vector3 = l.pts[l.pts.size() / 2]
		if m.distance_to(away) > 150.0 and m.distance_to(away) < 210.0:
			far = m
			break
	t.ok(game.fire.to_address(far), "%s: an engine is sent to a door %d m off" % [id, int(far.distance_to(away))])
	t.ok(to.state == "muster", "from this house: %s" % to.state)
	await t.pic("base_%s_muster" % id)
	Engine.time_scale = 2.0
	t.ok(await until(func() -> bool: return to.state == "out", 20.0), "it gets under way")
	t.ok(to._door != null and to._door.open > 0.98, "through an open door")
	for i in 3:
		await until(func() -> bool: return to.state != "out" or to._s > [11.0, 24.0, 33.0][i], 20.0)
		await t.pic("base_%s_out%d" % [id, i])
	t.ok(await until(func() -> bool: return to.state == "away", 40.0), "it joins the traffic: %s at %.1f of %.1f" % [to.state, to._s, to._end()])
	t.ok(game.fire.engine != null, "as one of the cars")
	await t.pic("base_%s_street" % id)
	t.ok(await until(func() -> bool: return game.fire.at_door(), 60.0), "and gets to the door")
	game.fire.leave()
	to._t = 0.0
	cam.look_at_from_position(front + Vector3(6, 2.6, 5), front + Vector3(6, 2.6, -40))
	t.ok(await until(func() -> bool: return to.state == "home", 60.0), "it comes home once nobody looks")
	cam.look_at_from_position(front + Vector3(6, 2.6, 5), rig + Vector3(0, 1.0, 12))
	await until(func() -> bool: return to._s < 20.0, 40.0)
	await t.pic("base_%s_home" % id)
	t.ok(await until(func() -> bool: return to.state == "", 60.0), "and stands in its bay: %s" % to.state)
	t.ok(stage.rigs[0].node.global_position.distance_to(rig) < 0.05, "just where it was")
	Engine.time_scale = 1.0
	cam.queue_free()
	game.player.cam.current = true


## Nothing put down in a base stands in a doorway, a bay, before anything on a wall that is worked by hand, or at the
## desk.
func _clear(p: Premises.Place) -> void:
	await game.visit(p, false)
	t.ok(await until(func() -> bool: return p.ready and game.main.dress.stages.has(p.id), 40.0), "%s is fitted out" % p.id)
	if not game.main.dress.stages.has(p.id):
		return
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	var stage: Stage = game.main.dress.stages[p.id]
	var asked := 0
	var taken := []                 # bays with a vehicle parked in them: the only thing that may stand there
	var through := 0
	for d: Node in p.root.find_children("*", "", true, false):
		if d is Door or d is BayDoor:
			var n: Node3D = d
			var bay := n is BayDoor
			for side: float in [-1.0, 1.0]:
				var size := Vector3(3.0, 2.2, 2.4) if bay else Vector3(0.7, 1.7, 0.9)
				var at: Vector3 = n.global_position + (Vector3.ZERO if bay else n.global_basis.x * (n as Door).width / 2.0) + n.global_basis.z * side * (1.6 if bay else 0.65) + Vector3(0, 0.15 + size.y / 2.0, 0)
				asked += 1
				var free := _free(stage, at, size, n.global_basis)
				if bay and side > 0.0:
					# The inside. One of a crew's own may be parked here, but not in the bay that leads to the yard.
					if free:
						through += 1
					else:
						taken.append(_plan(p, at))
					continue
				t.ok(free, "%s: %s at %s is clear" % [p.id, "bay" if bay else "door", _plan(p, at)])
	t.ok(through > 0, "%s: a bay is free to drive into" % p.id)
	if p.map.has("base") and p.map.base.bays.size() > 0:
		# The first and the last are kept for whoever drives in; those between may hold a vehicle of the crew's.
		for b: Array in [p.map.base.bays[0], p.map.base.bays[-1]]:
			t.ok(_free(stage, p.at(b[0], 1.3, b[1]), Vector3(2.6, 2.2, 6.0), Basis()), "%s: the bay at %s is free" % [p.id, b])
	print("  %s: vehicles stand in %s" % [p.id, taken])
	for q: Dictionary in p.map.get("devices", []):
		if q.face in ["n", "s", "e", "w"] and q.at[1] - p.d.origin[1] < 9.0:
			var face: Vector3 = MapBuilder.FACES[q.face]
			var at: Vector3 = Vector3(q.at[0], q.at[1], q.at[2]) + face * 0.5
			asked += 1
			t.ok(_free(stage, at, Vector3(0.3, 0.3, 0.3), Basis()), "%s: %s at %s can be got at" % [p.id, q.id, _plan(p, at)])
	if p.map.has("base"):
		var b: Dictionary = p.map.base
		var at: Vector3 = p.at(b.desk[0], b.desk[1], b.desk[2]) + MapBuilder.FACES[b.face] * 0.9
		asked += 1
		t.ok(_free(stage, at + Vector3(0, 0.2, 0), Vector3(1.0, 1.2, 0.7), Basis()), "%s: the desk can be sat at, %s" % [p.id, _plan(p, at)])
	print("  %s: %d places asked, %d draws, %d triangles, %d fps" % [p.id, asked, stage.draws, stage.points / 3, Engine.get_frames_per_second()])


func _plan(p: Premises.Place, at: Vector3) -> Vector3:
	return (at - p.at(0, 0, 0)).snapped(Vector3.ONE * 0.1)


func _free(s: Stage, at: Vector3, size: Vector3, turned: Basis) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = size
	q.shape = b
	q.transform = Transform3D(turned.orthonormalized(), at)
	q.collision_mask = 0xFFFFFFFF
	return game.get_world_3d().direct_space_state.intersect_shape(q, 32).all(func(h: Dictionary) -> bool: return h.collider != s.body and not (h.collider.get_parent() in s.rigs.map(func(r: Dictionary) -> Node: return r.node)))
