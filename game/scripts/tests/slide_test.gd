extends Node3D
## The handbrake and what follows, on a flat field and without a window:
##   godot --headless --path game res://scenes/slide_test.tscn -- --test
## Without the handbrake every vehicle goes where its front wheels point, exactly as before. With it a light one steps out,
## can be held by steering the other way and comes back; a heavy one goes on nearly straight and never comes round.

const MPH := 0.44704

## A flat field without end, of one kind of ground.
class Field extends World:
	var kind := GroundKind.PAVED
	func ground(_p: Vector3, _y := 0.0, _top := 300.0) -> float:
		return 0.0
	func under(_p: Vector3) -> int:
		return kind

var field := Field.new()

var fails := 0
var checks := 0
var p := Player.new()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	Saves.away = {}
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(4000, 2, 4000)
	cs.shape = b
	cs.position.y = -1.0
	ground.add_child(cs)
	add_child(ground)
	add_child(p)
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var pickup := func() -> Truck:
		var t := Truck.new()
		t.world = field
		add_child(t)
		t.be_pickup()
		return t
	var made := {"pickup": pickup, "bucket truck": func() -> Truck: return _in(Truck.new()), "patrol car": func() -> Truck: return _in(PoliceCar.make()), "enforcement car": func() -> Truck: return _in(ParkingCar.make()),
		"engine": func() -> Truck: return _in(EngineTruck.make(1)), "garbage truck": func() -> Truck: return _in(TrashTruck.make("rearhog")), "tow truck": func() -> Truck: return _in(TowTruck.make("flatbed")), "bus": func() -> Truck: return _in(CityBus.make("forty")), "sweeper": func() -> Truck: return _in(SweeperTruck.make()), "plow truck": func() -> Truck: return _in(PlowTruck.make())}
	for name_: String in made:
		if GameState.args.has("only") and GameState.args.only != name_:
			continue
		var t: Truck = made[name_].call()
		await _one(name_, t)
		await _rough(name_, t)
		t.driver = null
		t.free()
	await _bike()
	field.grass.free()
	field.free()
	Saves.away = null
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _in(t: Truck) -> Truck:
	t.world = field
	add_child(t)
	return t


func _keys(l: Array) -> void:
	for a: String in ["forward", "back", "left", "right", "handbrake", "jump"]:
		if a in l:
			Input.action_press(a)
		else:
			Input.action_release(a)


## Drives for some seconds with these keys held: {most: the widest angle between nose and way, turned, off: seconds until
## it held the road again, or -1, way: how far it went}.
func _drive(t: Truck, keys: Array, secs: float) -> Dictionary:
	_keys(keys)
	var out := {"most": 0.0, "turned": 0.0, "off": -1.0, "rate": 0.0, "bent": 0.0}
	var was := t._basis_y
	for i in int(secs * Engine.physics_ticks_per_second):
		var at := t.global_position
		var y := t._basis_y
		await get_tree().physics_frame
		var went := t.global_position - at
		if went.length() > 0.02:
			var f := -t.global_basis.z
			out.most = maxf(out.most, absf(Vector2(f.x, f.z).angle_to(Vector2(went.x, went.z))))
		out.rate = maxf(out.rate, absf(t._basis_y - y) * Engine.physics_ticks_per_second)
		if out.off < 0.0 and not t.skid.on:
			out.off = i / float(Engine.physics_ticks_per_second)
	out.turned = absf(t._basis_y - was)
	return out


func _start(t: Truck, v: float) -> void:
	_keys([])
	t.put(Vector3(0, 0.0, 0), Vector3.FORWARD)
	t.steer = 0.0
	if t is CityBus:
		t.sys.parked = false
		t.sys.air = 120.0
	if t is TrashTruck:
		t.packer.air = 120.0
	t.driver = p
	p.truck = t
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.speed = v


## Its wheels as they are seen, front and back, in radians: part of its body or by themselves.
func _seen(t: Truck) -> Vector2:
	var own: Array = t.rig.wheels if t is TrashTruck or t is CityBus else (t._wheels if "_wheels" in t else [])
	if own.is_empty():
		return -TAU * Vector2(t.wheels.front, t.wheels.back)
	var out := Vector2.ZERO
	for w: Node3D in own:
		out[0 if w.get_meta("front") else 1] = (w.get_node("Spin") as Node3D if t is CityBus else w).rotation.x
	return out


## They roll the way it goes, stand when it does, and the handbrake holds the back ones.
func _wheels(name_: String, t: Truck) -> void:
	await _start(t, 3.0)
	for i in 3:
		await get_tree().physics_frame
	var was := _seen(t)
	var at := t.global_position.z
	for i in 6:
		await get_tree().physics_frame
	var by := _seen(t) - was
	var far := at - t.global_position.z
	for k in 2:
		var turned := wrapf(by[k], -PI, PI)
		check(far > 0.1 and turned < 0.0 and absf(far / turned) > 0.28 and absf(far / turned) < 0.62, "%s: %s wheels roll forward by the way over their radius: %.2f m, %.2f rad" % [name_, ["front", "back"][k], far, turned])
	await _start(t, 12.0)
	_keys(["handbrake"])
	await get_tree().physics_frame
	await get_tree().physics_frame
	was = _seen(t)
	for i in 3:
		await get_tree().physics_frame
	by = _seen(t) - was
	check(t.skid.hand and by.y == 0.0 and by.x != 0.0, "%s: the handbrake holds the back wheels and not the front ones: %s" % [name_, by])
	await _start(t, 0.0)
	was = _seen(t)
	for i in 10:
		await get_tree().physics_frame
	check((_seen(t) - was).length() < 0.001, "%s: it stands, and so do its wheels: %s" % [name_, _seen(t) - was])


func _one(name_: String, t: Truck) -> void:
	var v := 40.0 * MPH if not t is CityBus else 30.0 * MPH
	# All the pedal and all the wheel, as somebody at a keyboard drives: nothing lets go on a dry street.
	await _start(t, v)
	var plain := await _drive(t, ["forward", "left"], 2.0)
	check(not t.skid.on and t.skid.side == 0.0 and t.skid.turns == 0.0, "%s: no slide without the handbrake" % name_)
	await _wheels(name_, t)
	await _start(t, v)
	var hard := await _drive(t, ["handbrake", "left"], 0.9)
	var free := await _drive(t, ["forward"], 4.0)
	print("  %-16s light %.2f: %3.0f degrees sideways, turned %3.0f (%3.0f without), %.1f rad/s, holds again after %.1f s at %.0f mph" % [name_, t.lightness(), rad_to_deg(hard.most), rad_to_deg(hard.turned), rad_to_deg(plain.turned), hard.rate, free.off, t.speed / MPH])
	check(free.off >= 0.0 and free.off < 3.0 and not t.skid.on, "%s: it holds the road again: %.1f s" % [name_, free.off])
	check(t.speed > 2.0, "%s: and goes on the way it points: %.1f" % [name_, t.speed])
	if t.lightness() >= 0.9:
		check(hard.most > deg_to_rad(18.0), "%s: the tail steps out: %.0f degrees" % [name_, rad_to_deg(hard.most)])
		await _start(t, v)
		await _drive(t, ["handbrake", "left"], 0.4)
		var on := await _drive(t, ["handbrake", "left"], 0.7)
		await _start(t, v)
		await _drive(t, ["handbrake", "left"], 0.4)
		var against := await _drive(t, ["handbrake", "right"], 0.7)
		check(against.most < on.most - 0.05, "%s: steering the other way catches it: %.0f degrees against %.0f" % [name_, rad_to_deg(against.most), rad_to_deg(on.most)])
		# Held with the pedal: it goes on sliding for a while after the handbrake is off.
		await _start(t, v)
		await _drive(t, ["handbrake", "left"], 0.6)
		var held := await _drive(t, ["forward", "left"], 1.0)
		check(held.off < 0.0 or held.off > 0.6, "%s: the pedal keeps it sliding: %.1f s" % [name_, held.off])
		# A wet street at speed, with everything held hard over.
		Truck.wet = 1.0
		await _start(t, 20.0)
		await _drive(t, ["forward", "left"], 0.5)
		check(not t.skid.on, "%s: a short turn in the rain is nothing" % name_)
		await _drive(t, ["forward", "left"], 1.0)
		check(t.skid.far > 0.03, "%s: a long one at speed lets go" % name_)
		Truck.wet = 0.0
	elif t.lightness() < 0.2:
		check(hard.most < deg_to_rad(20.0) + plain.most, "%s: it ploughs on: %.0f degrees" % [name_, rad_to_deg(hard.most)])
		check(hard.turned < plain.turned + 0.05, "%s: and does not come round: %.0f degrees" % [name_, rad_to_deg(hard.turned)])
	# With the setting off it is only a brake.
	GameState.sliding = false
	await _start(t, v)
	var off := await _drive(t, ["handbrake", "left"], 0.9)
	check(not t.skid.on and t.speed < v - 2.0, "%s: with sliding off the handbrake only slows it: %.1f" % [name_, t.speed])
	check(off.turned <= plain.turned + 0.1, "%s: and it turns no more than ever" % name_)
	GameState.sliding = true
	_keys([])


# ---------------------------------------------------------------- off the pavement

## What it does on each kind of ground with the pedal down: {top, stop: metres from thirty miles an hour, bounce, lean, bent}.
func _over(t: Truck, kind: int) -> Dictionary:
	field.kind = kind
	await _start(t, 10.0)
	_keys(["forward"])
	for i in 60 * 45:
		await get_tree().physics_frame
	var out := {"top": 0.0, "stop": 0.0, "bounce": 0.0, "lean": 0.0, "bent": 0.0}
	var lo := INF
	var hi := -INF
	var yaw := t._basis_y
	for i in 60 * 6:
		await get_tree().physics_frame
		out.top += t.speed / 360.0
		lo = minf(lo, t.global_position.y)
		hi = maxf(hi, t.global_position.y)
		out.lean = maxf(out.lean, absf(t.global_basis.x.y))
		out.bent = maxf(out.bent, absf(t._basis_y - yaw))
	out.bounce = hi - lo
	await _start(t, 30.0 * MPH)
	var at := t.global_position
	_keys(["jump"])
	for i in 60 * 20:
		await get_tree().physics_frame
		if t.speed == 0.0:
			break
	out.stop = t.global_position.distance_to(at)
	_keys([])
	return out


func _rough(name_: String, t: Truck) -> void:
	var on := {}
	var said := ""
	for kind: int in [GroundKind.PAVED, GroundKind.GRAVEL, GroundKind.LAWN, GroundKind.DESERT, GroundKind.SAND]:
		on[kind] = await _over(t, kind)
		said += "  %s %.0f mph, %.0f m, %.0f cm, %.1f deg" % [GroundKind.NAMES[kind], on[kind].top / MPH, on[kind].stop, on[kind].bounce * 100.0, rad_to_deg(on[kind].lean)]
	print("    ", said)
	var road: Dictionary = on[GroundKind.PAVED]
	var lawn: Dictionary = on[GroundKind.LAWN]
	var sand: Dictionary = on[GroundKind.SAND]
	check(road.bounce < 0.001 and road.bent == 0.0, "%s: a street is even" % name_)
	check(lawn.top > road.top * 0.6 and lawn.top < road.top * 0.86, "%s: a lawn takes some of its speed: %.0f of %.0f mph" % [name_, lawn.top / MPH, road.top / MPH])
	check(sand.top < lawn.top * 0.9 and sand.top > 3.0, "%s: sand takes more, and it still gets on: %.0f mph" % [name_, sand.top / MPH])
	check(lawn.stop > road.stop * 1.15 and sand.stop > road.stop * 1.05 and lawn.stop < road.stop * 2.0, "%s: it takes longer to stop: %.0f, %.0f and %.0f m" % [name_, road.stop, lawn.stop, sand.stop])
	check(lawn.bounce > 0.004 and on[GroundKind.DESERT].bounce < 0.25, "%s: it is shaken: %.0f cm" % [name_, lawn.bounce * 100.0])
	check(lawn.bent < 0.12, "%s: and has to be held straight, but not fought: %.1f degrees" % [name_, rad_to_deg(lawn.bent)])
	# From a stand in the worst of it, wet and deep in snow.
	field.kind = GroundKind.LAWN
	Truck.wet = 1.0
	var wet := await _over(t, GroundKind.LAWN)
	check(wet.top < lawn.top and wet.stop > lawn.stop, "%s: wet grass is worse: %.0f mph, %.0f m" % [name_, wet.top / MPH, wet.stop])
	Footing.snow = 1.0
	await _start(t, 0.0)
	await _drive(t, ["forward"], 6.0)
	check(t.speed > 1.5, "%s: it creeps out of deep snow: %.1f m/s" % [name_, t.speed])
	await _start(t, 0.0)
	var still := t.global_transform
	await _drive(t, [], 1.0)
	check(t.global_transform.is_equal_approx(still), "%s: it stands level and still where it is parked" % name_)
	Footing.snow = 0.0
	Truck.wet = 0.0
	GameState.rough_ground = false
	var off := await _over(t, GroundKind.SAND)
	check(absf(off.top - road.top) < 0.2 and off.bounce < 0.001, "%s: with the setting off a lawn is a street" % name_)
	GameState.rough_ground = true
	field.kind = GroundKind.PAVED


func _bike() -> void:
	var b := WorkBike.new()
	add_child(b)
	b.floor_at = field.ground
	b.set_physics_process(false)
	var tops := []
	for kind: int in [GroundKind.PAVED, GroundKind.LAWN]:
		field.kind = kind
		b.speed = 0.0
		var lean := 0.0
		for i in 60 * 30:
			b.drive(1.0 / 60.0, 1.0, 0.0)
			lean = maxf(lean, absf(b.lean))
		tops.append([b.speed, lean])
	print("  bicycle: %.0f mph on a street, %.0f on grass, leaning up to %.1f degrees" % [tops[0][0] / MPH, tops[1][0] / MPH, rad_to_deg(tops[1][1])])
	check(tops[1][0] < tops[0][0] * 0.8 and tops[1][0] > 1.5, "a bicycle is slow on grass")
	check(tops[0][1] == 0.0 and tops[1][1] > 0.005 and tops[1][1] < 0.15, "and wobbles")
	b.free()
