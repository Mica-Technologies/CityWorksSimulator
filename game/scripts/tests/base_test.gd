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
