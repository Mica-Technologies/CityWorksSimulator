class_name FleetPlay
extends RefCounted
## The city's own trucks at a signal, from outside: all round by day, the doors of their lockers open, the bucket up at
## a signal head, and after dark with everything flashing. Then the same paint on the city's other trucks.
##   --auto=fleet            all of it
##   --only=bucket,crew      some: bucket, crew, others, or one of the others by its name

const OTHERS := ["parking", "police", "ambulance", "engine", "road", "zone", "plow", "rearhog", "sidekick", "overlord", "packmule"]
const EMERGENCY := ["parking", "police", "ambulance", "engine"]       # and these behind, in the dark, with their lamps on
## Name, where the camera is from the middle of the truck, and what it looks at.
const ROUND := [["front_left", Vector3(-5.2, 2.0, -7.6), Vector3(0, 1.3, -0.8)], ["left", Vector3(-8.8, 1.7, 0.1), Vector3(0, 1.35, 0.1)], ["back_right", Vector3(4.8, 2.4, 7.8), Vector3(0, 1.3, 0.6)], ["right", Vector3(8.8, 1.7, 0.1), Vector3(0, 1.35, 0.1)],
	["nose", Vector3(-1.6, 1.5, -6.6), Vector3(0, 1.0, -3.2)], ["door", Vector3(-3.4, 1.4, -2.6), Vector3(-1.0, 1.05, -1.5)], ["tail", Vector3(-1.8, 1.9, 7.4), Vector3(0, 1.2, 3.0)], ["above", Vector3(-4.6, 6.4, 5.2), Vector3(0, 1.6, 0)]]

var t: Node
var game: Game
var cam := Camera3D.new()
var _cabs: CabsPlay


func _init(test: Node) -> void:
	t = test
	game = t.game
	_cabs = CabsPlay.new(test)


func call_() -> void:
	var a := _cabs._approach()
	t.ok(not a.is_empty(), "there is a signal over the street to stop at")
	if a.is_empty():
		return
	var h := Vector3(a.heading[0], 0, a.heading[1]).normalized()
	var line := Vector3(a.stop[0], a.stop[1], a.stop[2]) + Vector3(-h.z, 0, h.x) * float(a.lanes[0].o)
	await game._travel("the signal", line, false, func() -> Array: return [line - h * 5.5, h])
	await t.frames(30)
	game.crashes.by_chance = false
	game.main.add_child(cam)
	cam.fov = 48.0
	game.hud.visible = false
	var v := game.truck
	_clock(13.0)
	for kind: String in ["bucket", "crew"]:
		if CabsPlay._wanted(kind):
			await _truck(v, kind, line, h)
	v.be_bucket()
	if OTHERS.any(CabsPlay._wanted) or CabsPlay._wanted("others"):
		v.global_position += Vector3(0, -40, 0)
		v.set_physics_process(false)
		for name_: String in OTHERS:
			if CabsPlay._wanted(name_) or CabsPlay._wanted("others"):
				await _other(name_, line, h)
	game.hud.visible = true
	cam.queue_free()
	game.player.cam.current = true


func _clock(hour: float) -> void:
	game.signals.clock = hour * 3600.0


func _shot(v: Node3D, name_: String, from: Vector3, to: Vector3) -> void:
	cam.current = true
	cam.look_at_from_position(v.to_global(from), v.to_global(to))
	_cabs.empty()
	await t.pic(name_)


func _truck(v: Truck, kind: String, line: Vector3, h: Vector3) -> void:
	if kind == "crew":
		v.be_pickup()
	else:
		v.be_bucket()
	v.put(line - h * 5.5, h)
	game.player.global_position = v.to_global(Vector3(-3.2, 0.3, 9.0))
	await t.frames(20)
	_cabs.alone(kind, v, 4.2 if kind == "bucket" else 3.1)
	await t.frames(2)
	t.ok(v.kind == kind and v.shown() == kind, "%s: stands closed, with its cones on it: %s" % [kind, v.shown()])
	for q: Array in ROUND:
		await _shot(v, "fleet_%s_%s" % [kind, q[0]], q[1], q[2])
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		game.player.global_position = v.to_global(Vector3(s * 2.6, 0.3, 4.4))
		v.bins[i].act.call()
		game.windows.close()
		await t.frames(50)
		t.ok(v.shown() == kind + (":left" if i == 0 else ":left,right"), "%s: a side is open: %s" % [kind, v.shown()])
		await _shot(v, "fleet_%s_open_%s" % [kind, "left" if i == 0 else "right"], Vector3(s * 4.6, 1.9, 0.4), Vector3(0, 1.2, 1.2))
	await _shot(v, "fleet_%s_shelves" % kind, Vector3(2.5, 1.6, 1.9), Vector3(0.8, 1.35, 1.7))
	game.player.global_position = v.to_global(Vector3(-3.0, 0.3, 14.0))
	await t.wait(1.4) if t.has_method("wait") else await t.get_tree().create_timer(1.4).timeout
	t.ok(v.shown() == kind, "%s: the doors shut when nobody is at them: %s" % [kind, v.shown()])
	v.set_cones(true)
	t.ok(v.shown() == kind + ":bare" and v._strobes.visible, "%s: the cones are out, and its lamps flash" % kind)
	await _shot(v, "fleet_%s_cones" % kind, Vector3(-5.0, 2.6, 9.6), Vector3(-0.6, 1.0, 2.0))
	var best := _cabs._heads[0]
	if kind == "crew":
		t.ok(not v.can_reach(best) and "bucket" in v.up_hint(best), "crew: it says that there is no bucket")
		_clock(22.5)
		await t.frames(30)
		await _shot(v, "fleet_crew_night", Vector3(-5.0, 2.2, 8.6), Vector3(0, 1.3, 0.4))
	else:
		for hour: float in [13.0, 22.5]:
			_clock(hour)
			var tag := "" if hour < 20.0 else "_night"
			v.put(best - h * 7.0 - Vector3(0, best.y - line.y, 0), h)
			await t.frames(20)
			v.raise(best, -h, null)
			await t.frames(20)
			t.ok(v.shown() == "bucket:up,bare" and v._boom.get_child_count() == Fleet.PIECES, "the bucket is up: %s" % v.shown())
			await _shot(v, "fleet_bucket_up%s" % tag, Vector3(-10.5, 2.4, 3.5), Vector3(0, 3.0, -2.6))
			await _shot(v, "fleet_bucket_up_near%s" % tag, Vector3(-4.0, 6.4, -2.4), v.to_local(best) + Vector3(0, -0.6, 0.8))
			await _shot(v, "fleet_bucket_up_back%s" % tag, Vector3(4.6, 2.4, 8.2), Vector3(0, 2.6, 0))
			# From the bucket, back down at the truck.
			game.player.cam.current = true
			game.player.face(game.player.rotation.y + PI, -0.9)
			await t.pic("fleet_bucket_down%s" % tag)
			v.lower()
			t.ok(v.shown() == "bucket:bare", "and down again")
	v.set_cones(false)
	_clock(13.0)
	await t.frames(20)
	t.ok(v.shown() == kind and not v._strobes.visible, "%s: all packed up" % kind)


func _other(name_: String, line: Vector3, h: Vector3) -> void:
	var v := CabsPlay.make(name_)
	v.traffic = game.main.traffic
	v.world = game.main.world
	t.add_child(v)
	if name_ == "ambulance":
		AmbulanceRig.fit(v)
	# The game has to know of it, or the traffic would drive through it.
	var own := game.truck
	game.truck = v
	GameState.truck = v
	v.put(line - h * 7.0, h)
	await t.frames(20)
	var nose: float = {"parking": 2.0, "police": 2.6, "engine": 5.1}.get(name_, 4.6)
	_cabs.alone(name_, v, nose)
	await _shot(v, "fleet_%s" % name_, Vector3(-7.4, 2.2, -8.0), Vector3(0, 1.5, -0.5))
	await _shot(v, "fleet_%s_door" % name_, Vector3(-4.2, 1.6, -3.4), Vector3(-1.0, 1.25, -2.6))
	if name_ in EMERGENCY:
		var far := 1.0 if name_ in ["parking", "police"] else 1.7
		await _shot(v, "fleet_%s_side" % name_, Vector3(-7.0 * far, 1.6, 0.0), Vector3(0, 1.0 * far, 0))
		await _shot(v, "fleet_%s_back" % name_, Vector3(3.0, 1.9, 5.6) * far, Vector3(0, 0.9 * far, 0.4))
		if name_ == "parking":
			(v as ParkingCar).set_open(true)
			t.ok((v as ParkingCar)._gate.visible, "parking: its hatch is up")
			await _shot(v, "fleet_parking_open", Vector3(1.5, 1.8, 4.6), Vector3(0, 0.95, 1.9))
			(v as ParkingCar).set_open(false)
		_clock(22.5)
		match name_:
			"parking": (v as ParkingCar).set_lights(true)
			"police": (v as PoliceCar).set_lights("scene")
			"engine": (v as EngineTruck).set_lights(true)
		for c in v.get_children():
			if c is AmbulanceRig:
				(c as AmbulanceRig).set_mode(1)
		await t.frames(40)
		if name_ == "parking":
			t.ok(v.working() and v.shown() == "parking:lit", "parking: its bar is on: %s" % v.shown())
		_cabs.alone(name_ + " after dark", v, nose)
		await t.frames(2)
		await _shot(v, "fleet_%s_night" % name_, Vector3(-4.0, 1.8, -5.6) * far, Vector3(0, 0.9 * far, -0.4))
		_clock(13.0)
	game.truck = own
	GameState.truck = own
	v.queue_free()
	await t.frames(3)
