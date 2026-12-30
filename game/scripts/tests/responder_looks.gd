class_name ResponderLooks
extends RefCounted
## What the emergency trades and a building's people look like at the moments that matter, with pictures in .tmp/a:
## `look_siren` cars ahead of a patrol car pulling over, `look_flush` a hydrant flushed before the line goes on, and
## `look_crash` a player's own crash, `look_people` people who leave on an alarm and step round a player who stands in their way. With --headless the same
## is checked and no pictures are taken. (The crash report is in `police_b --only=crash`.)

var t: Node
var game: Game
var p: Player
var police: PolicePlay               # for its camera


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	police = PolicePlay.new(test)


func look_siren() -> void:
	var tr: Traffic = game.main.traffic
	var car := game.police.car
	var at := game.police.base().gate(-6.0)
	var best: Traffic.Lane = null
	var near := INF
	for q: Array in tr._near:
		var l := tr.lane(q[0])
		var d := l.pts[0].distance_to(at)
		if l.length > 110.0 and l.right < 0 and d < near:
			near = d
			best = l
	t.ok(best != null, "a street to drive down")
	if best == null:
		return
	car.get_in(p)
	await t.frames(5)
	for c: Traffic.Car in best.cars.duplicate():
		tr.pull(c)
	var front := tr.pour(best.id, 62.0, true)
	var next := tr.pour(best.id, 46.0, true)
	t.ok(front != null and next != null, "two cars ahead")
	if next == null:
		return
	car.set_physics_process(false)
	var put := func() -> void:
		var q := Traffic.along(best.pts, best.cum, maxf(3.0, next.s - 20.0))
		car.global_transform = Transform3D(Basis.looking_at(q[1], Vector3.UP), q[0])
		car.speed = next.v
	var most := 0.0
	for step in 3:
		car.set_lights(["off", "run", "run"][step])
		for i in (30 if step == 0 else 90):
			put.call()
			await t.get_tree().physics_frame
			if next in tr.cars:
				most = maxf(most, next.lat)
		var b := car.global_transform
		await police.view("look_siren_%d" % step, b * Vector3(-3.5, 7.0, 9.0), b * Vector3(0.5, 0.5, -16.0), 62.0)
	t.ok(most > 1.2, "they pull over for the siren: %.1f m" % most)
	car.set_lights("off")
	car.set_physics_process(true)


## The player runs a pickup into the back of a car at 30 mph, from the seat and from the street, until the units have gone.
func look_crash() -> void:
	var w := game.wreck
	var tr: Traffic = game.main.traffic
	var car := game.truck
	car.be_pickup()
	game.crashes.by_chance = false
	w.on = true
	car.get_in(p)
	await t.frames(30)
	var c: Traffic.Car = null
	for i in 900:
		for o: Traffic.Car in tr.cars:
			if o.link.is_empty() and o.v < 0.5 and o.s > 40.0 and o.length < 6.0 and not o.beacon and o.pos.distance_to(p.global_position) < 250.0:
				c = o
		if c:
			break
		await t.frames(1)
	t.ok(c != null, "somebody waits at a light")
	if c == null:
		return
	c.trouble = 1.0
	car.put(c.pos - c.dir * (c.length / 2.0 + 9.0), c.dir)
	for i in 10:
		await t.get_tree().physics_frame
	for i in 180:
		if not w.now.is_empty():
			break
		car.speed = 13.4
		await t.get_tree().physics_frame
	t.ok(not w.now.is_empty(), "a crash at 30 mph")
	if w.now.is_empty():
		return
	await t.pic("look_crash_seat")
	var b := car.global_transform
	for i in 40:
		await t.frames(1)
	await police.view("look_crash_dent", b * Vector3(-4.5, 2.0, -7.0), b * Vector3(0, 0.6, -2.5))
	for i in 9000:
		if w.now.is_empty() or w.now.arrived.size() > 0:
			break
		await t.get_tree().physics_frame
	t.ok(w.may_go_on(), "somebody has come")
	await police.view("look_crash_units", b * Vector3(-9.0, 7.0, -6.0), b * Vector3(0, 0.5, 16.0), 65.0)
	var talks := func(k: String) -> bool: return w.now.is_empty() or w.now.told.has(k)
	for q: Array in [["ambulance1", "medic", Vector3(-5.0, 1.9, -3.5), Vector3(-1.4, 1.1, -0.9)], ["engine1", "engine", Vector3(4.0, 1.9, -7.5), Vector3(0.4, 0.9, -3.0)]]:
		for i in 6000:
			if talks.call(q[0]):
				break
			await t.get_tree().physics_frame
		t.ok(not w.now.is_empty(), "%s talks" % q[1])
		await police.view("look_crash_" + q[1], b * q[2], b * q[3], 60.0)
	for i in 9000:
		if w.now.is_empty():
			break
		await t.get_tree().physics_frame
	t.ok(w.now.is_empty() and not car.held_still(), "it is over, and the pickup is free")
	await t.pic("look_crash_after")


## A pickup and a bus thrown round with the handbrake at 40 mph on a street kept clear, with the marks they leave, and the
## pickup across the grass from the seat.
func look_slide() -> void:
	var tr: Traffic = game.main.traffic
	var car := game.truck
	car.be_pickup()
	game.crashes.by_chance = false
	var best: Traffic.Lane = null
	for q: Array in tr._near:
		var l := tr.lane(q[0])
		if l.right < 0 and (best == null or l.length > best.length):
			best = l
	t.ok(best != null and best.length > 90.0, "a street to slide on")
	if best == null:
		return
	for c: Traffic.Car in tr.cars.duplicate():
		if c.pos.distance_to(best.pts[0]) < best.length + 60.0:
			tr.pull(c)
	car.get_in(p)
	await t.frames(5)
	var a := best.pts[0]
	var way := (best.pts[1] - a).normalized()
	car.put(a + way * 6.0, way)
	for i in 10:
		await t.get_tree().physics_frame
	car.speed = 17.9
	Input.action_press("handbrake")
	Input.action_press("left")
	var most := 0.0
	for i in 50:
		await t.get_tree().physics_frame
		most = maxf(most, absf(car.skid.side))
		if i == 34:
			await t.pic("look_slide_seat")
	for k in ["handbrake", "left"]:
		Input.action_release(k)
	t.ok(most > 2.0, "the back end steps out: %.1f m/s sideways" % most)
	var b := car.global_transform
	await police.view("look_slide_marks", b.origin - way * 16.0 + Vector3(4.0, 6.0, 0), b.origin - way * 3.0, 60.0)
	await police.view("look_slide_car", b * Vector3(5.0, 1.8, -5.0), b * Vector3(0, 0.6, 0), 55.0)


func look_flush() -> void:
	var play := Flush.new(t)
	await play.call_("engine")
	t.ok(play.took, "a hydrant was flushed on the way")


class Flush:
	extends EnginePlay
	var took := false
	var joined := false

	func call_(_part: String) -> void:
		await _job("room_fire")

	func _do(c: EngineCoach, same: int) -> void:
		var id: String = c.step.id
		var before: int = e.info().get("flushed", {}).size()
		await super(c, same)
		if e.info().get("hyd", -1) >= 0 and e.net().hyd_open.has(e.info().hyd) and not joined:
			joined = true
			var on: Transform3D = t.game.main.world.hydrants.place(e.info().hyd)
			await PolicePlay.new(t).view("look_hydrant_line", on * Vector3(-1.5, 1.3, -1.7), on * Vector3(0, 0.45, -0.3))
		if id != "flush" or e.info().get("flushed", {}).size() == before:
			return
		took = true
		var h: int = e.info().flushed.keys()[-1]
		t.ok(e.things.has("flush%d" % h), "water comes out of it")
		var g: Gush = e.things["flush%d" % h]
		await t.frames(2)
		var ends := (g._arc.mesh as ArrayMesh).get_aabb()
		t.ok(g._arc.visible and absf(ends.position.y + Gush.DROP) < 0.2 and ends.size.z > 1.5, "in one stream that comes down on the street %.1f m out" % ends.size.z)
		t.ok(g._mist.position.z < -1.5, "with the spray out there, and not in the face of whoever opened it")
		await t.get_tree().create_timer(0.8).timeout
		await t.pic("look_flush_player")
		var at := e.net().hydrant_at(h)
		await PolicePlay.new(t).view("look_flush_side", at + Vector3(4.5, 2.2, 4.5), at + Vector3(0, 0.6, 0))


func look_people() -> void:
	var a := AlarmTest.new(t)
	var b := a.at_()
	await game.visit(b, true)
	for i in 600:
		if b.fire and b.fire.crowd and b.fire.crowd.started and not b.fire.crowd.people.filter(_inside).is_empty():
			break
		await t.frames(1)
	var crowd := b.fire.crowd
	t.ok(not crowd.people.filter(_inside).is_empty(), "there are people in the building")
	# Right behind the way out that most of them take, facing in.
	var many := {}
	for q: Dictionary in crowd.people.filter(_inside):
		var way := {}
		for e: Dictionary in crowd.exits:
			if way.is_empty() or e.inside.distance_to(q.pos) < way.inside.distance_to(q.pos):
				way = e
		many[way.portal] = int(many.get(way.portal, 0)) + 1
	var door: Dictionary = crowd.exits[0]
	for e: Dictionary in crowd.exits:
		if many.get(e.portal, 0) > many.get(door.portal, 0):
			door = e
	var into: Vector3 = ((door.inside - door.outside) * Vector3(1, 0, 1)).normalized()
	p.global_position = door.inside + into * 2.2 + Vector3(0, 0.05, 0)
	p.velocity = Vector3.ZERO
	p.face(atan2(-into.x, -into.z), -0.1)
	var stood := p.global_position
	(FireFaults.of_kind(b, ["pull"])[0] as Device).interact(p)
	var near := INF
	var by := 0
	var shots := 0
	var close_ := {}
	var off := 0.0
	Engine.time_scale = 1.0
	for i in 60 * 150:
		await t.get_tree().physics_frame
		off = maxf(off, ((p.global_position - stood) * Vector3(1, 0, 1)).length())
		for id: int in b.fire._npcs:
			var n: Npc = b.fire._npcs[id]
			var d := ((n.global_position - p.global_position) * Vector3(1, 0, 1)).length()
			if d < 1.6 and absf(n.global_position.y - p.global_position.y) < 1.0:
				near = minf(near, d)
				if not close_.has(id):
					close_[id] = true
					by += 1
					if shots < 5:
						shots += 1
						await t.pic("look_people_%d" % shots)
						var side := into.cross(Vector3.UP)
						await police.view("look_people_%d_side" % shots, p.global_position + side * 1.8 + into * 1.6 + Vector3(0, 2.2, 0), p.global_position + Vector3(0, 1.1, 0), 80.0)
		if by >= 6 or i > 3000 and crowd.people.filter(_inside).is_empty():
			break
	print("  %d people came by, the nearest %.2f m from the player" % [by, near])
	t.ok(by > 0, "somebody passes the player on the way out")
	t.ok(off < 0.1, "and nobody pushes them: %.2f m" % off)


func _inside(q: Dictionary) -> bool:
	return q.act in [Crowd.Act.GOING, Crowd.Act.STAYING, Crowd.Act.LEAVING_ALARM]
