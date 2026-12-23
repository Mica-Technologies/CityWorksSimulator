extends Node3D
## Tests of the tow truck's work, without a window:
##   godot --headless --path game res://scenes/tow_test.tscn -- --test
## A real winch rope pulls real cars up a real bed: free wheels roll, locked ones drag, skates help, straps hold and
## nothing else does. Then the wheel-lift, a car on its side, one in the mud, and the numbers of the trade.

var fails := 0
var checks := 0
var ground: StaticBody3D


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	GameState.automated = true
	Engine.time_scale = 8.0
	Engine.physics_ticks_per_second = 480
	Engine.max_physics_steps_per_frame = 64
	ground = StaticBody3D.new()
	ground.collision_layer = 1
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(400, 2, 400)
	cs.shape = b
	cs.position.y = -1.0
	ground.add_child(cs)
	add_child(ground)
	var only: String = GameState.args.get("only", "")
	for q: Array in [["load", _loading], ["drag", _dragging], ["slide", _sliding], ["lift", _lifting], ["roll", _rolling], ["mud", _mud], ["tables", _tables]]:
		if only in ["", q[0]]:
			await q[1].call()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func truck(what := "flatbed") -> TowTruck:
	var t := TowTruck.make(what)
	add_child(t)
	return t


func car(kind: String, at: Vector3, yaw := 0.0) -> Casualty:
	var c := Traffic.Car.new()
	c.kind = kind
	c.length = Vehicles.LENGTH[kind]
	c.pos = at
	c.dir = Basis(Vector3.UP, yaw) * Vector3.FORWARD
	c.v = 0.0
	var w := Wreck.of(c)
	add_child(w)
	return Casualty.of(w)


func done(t: TowTruck, list: Array) -> void:
	for c: Casualty in list:
		t.forget(c)
		c.car.queue_free()
	t.queue_free()
	await steps(3)


## Holds a lever until something is so, or for so many seconds.
func hold(t: TowTruck, lever: String, way: float, until: Callable, most := 60.0) -> bool:
	t.pull(lever, way)
	var ok := false
	for i in int(most * 60.0):
		await get_tree().physics_frame
		if until.call():
			ok = true
			break
	t.pull(lever, 0.0)
	return ok


func lower(t: TowTruck) -> void:
	check(await hold(t, "slide", 1.0, func() -> bool: return t.slide >= TowTruck.FAR - 0.01), "the bed slides back")
	check(await hold(t, "tilt", 1.0, t.down_), "the bed tilts until its tail is on the road (%.1f degrees)" % t.tilt)


func _loading() -> void:
	for kind: String in ["sedan", "suv", "pickup", "van"]:
		var t := truck()
		var c := car(kind, Vector3(0.12, 0.05, 12.8), 0.04)
		t.know(c)
		await steps(90)
		check(c.car.freeze and absf(c.car.global_position.y) < 0.03 and c.car.global_basis.y.y > 0.999, "%s: it stands on its wheels, %.3f m off" % [kind, c.car.global_position.y])
		await hold(t, "tilt", 1.0, func() -> bool: return false, 1.0)
		check(t.tilt < 0.1, "the bed does not tilt before it has slid")
		await lower(t)
		check(t.tilt > 12.0 and t.tilt < 18.0, "%s: the ramp is %.1f degrees" % [kind, t.tilt])
		c.park = false
		t.winch.attach(c, "front")
		var top := [0.0]
		var ok := await hold(t, "winch", 1.0, func() -> bool:
			top[0] = maxf(top[0], t.winch.tension)
			return c.where == "bed", 70.0)
		check(ok, "%s: rolls up onto the bed (%s, %.1f m, tension %.0f)" % [kind, c.car.global_position, t.winch.out, t.winch.tension])
		check(top[0] > 2500.0 and top[0] < 22000.0, "%s: the rope pulled %.0f N at most" % [kind, top[0]])
		check(not c.scraped, "%s: nothing scraped at %.1f degrees" % [kind, t.tilt])
		await hold(t, "winch", 1.0, func() -> bool: return c.u - c.half() < 0.75, 40.0)
		check(c.where == "bed" and c.u - c.half() < 0.8, "%s: pulled up to the headboard, %.2f" % [kind, c.u - c.half()])
		await hold(t, "tilt", -1.0, func() -> bool: return t.tilt <= 0.0)
		await hold(t, "slide", -1.0, func() -> bool: return t.slide <= 0.0)
		check(t.stowed() and c.where == "bed" and c in t.cargo, "%s: the bed is home with the car on it" % kind)
		check(absf(c.car.global_position.y - 1.16) < 0.03, "%s: it stands on the deck, %.2f" % [kind, c.car.global_position.y])
		c.straps = [2, 2, 2, 2]
		# And off again.
		await lower(t)
		c.straps = [0, 0, 0, 0]
		ok = await hold(t, "winch", -1.0, func() -> bool: return c.where == "road" and c.wheels.all(func(w: Dictionary) -> bool: return w.on == ground), 90.0)
		check(ok, "%s: let down the bed on the rope (%s, %s, %.1f)" % [kind, c.where, c.car.global_position, t.winch.out])
		await done(t, [c])


func _pulled(bad: int, skates: bool, flat := false) -> float:
	var t := truck()
	var c := car("sedan", Vector3(0, 0.05, 13.5))
	t.know(c)
	c.park = false
	for i in bad:
		c.wheels[i].bad = true
		c.wheels[i].skate = skates
	c.wheels[2].flat = flat
	await steps(60)
	t.winch.attach(c, "front")
	var from := c.car.global_position.z
	# Without the jerk at the start.
	var sum := [0.0, 0.0]
	await hold(t, "winch", 1.0, func() -> bool:
		if from - c.car.global_position.z > 0.8:
			sum[0] += t.winch.tension
			sum[1] += 1.0
		return from - c.car.global_position.z > 2.5, 30.0)
	check(from - c.car.global_position.z > 2.4, "it comes along the road, %.2f m" % (from - c.car.global_position.z))
	check((c.dragged > 1.0) == (bad > 0 and not skates), "dragged %.2f m on %d locked wheels, skates %s" % [c.dragged, bad, skates])
	await done(t, [c])
	return sum[0] / maxf(1.0, sum[1])


func _dragging() -> void:
	var free := await _pulled(0, false)
	var bad := await _pulled(2, false)
	var skated := await _pulled(2, true)
	var flat := await _pulled(0, false, true)
	check(bad > free * 3.0, "two locked wheels pull harder: %.0f against %.0f N" % [bad, free])
	check(skated < bad * 0.5, "skates make it light again: %.0f N" % skated)
	check(flat > free, "a flat tire rolls worse: %.0f N" % flat)


func _on_bed(straps: Array, park := false) -> Array:
	var t := truck()
	var c := car("sedan", Vector3(0, 0.05, 12.0))
	c.park = park
	t.know(c)
	# Set down on the bed at once.
	c.car.global_position = t.bed.to_global(Vector3(0, 0.02, 3.1))
	await steps(20)
	check(c.where == "bed", "a car set on the bed is on it")
	c.straps = straps
	return [t, c]


## A pull on whatever is on the bed, as from a hard stop (ahead) or from pulling away (behind).
func _shake(t: TowTruck, c: Casualty, a: Vector3, seconds: float) -> void:
	for i in int(seconds * 60.0):
		t.hard = a
		await get_tree().physics_frame


func _sliding() -> void:
	var q := await _on_bed([2, 2, 2, 2])
	var c: Casualty = q[1]
	var u := c.u
	await _shake(q[0], c, Vector3(0, 0, 7.0), 2.0)
	await _shake(q[0], c, Vector3(0, 0, -5.0), 2.0)
	await _shake(q[0], c, Vector3(6.0, 0, 0), 2.0)
	check(absf(c.u - u) < 0.02 and absf(c.x) < 0.02, "four tight straps hold it in a hard stop (%.2f, %.2f)" % [c.u - u, c.x])
	await done(q[0], [c])
	q = await _on_bed([0, 0, 0, 0])
	c = q[1]
	var hit := [""]
	c.slid.connect(func(how: String, _v: float) -> void: hit[0] += how + " ")
	u = c.u
	await _shake(q[0], c, Vector3(0, 0, 7.0), 1.5)
	check(c.u < u - 0.1, "with no straps it rolls forward in a stop (%.2f)" % (c.u - u))
	await _shake(q[0], c, Vector3(0, 0, -5.0), 3.0)
	check(c.where == "road" and "tail" in hit[0], "and off the back when the truck pulls away (%s, %s)" % [c.where, hit[0]])
	await done(q[0], [c])
	q = await _on_bed([1, 0, 0, 0], true)
	c = q[1]
	await _shake(q[0], c, Vector3(9.5, 0, 0), 1.5)
	check(absf(c.x) > 0.02 or c.where == "road", "one loose strap is not enough in a hard turn (%.2f)" % c.x)
	await done(q[0], [c])
	# Down the tilted bed with nothing to hold it.
	q = await _on_bed([0, 0, 0, 0])
	c = q[1]
	await hold(q[0], "slide", 1.0, func() -> bool: return q[0].slide > 3.3)
	await hold(q[0], "tilt", 1.0, func() -> bool: return c.where == "road", 12.0)
	await steps(400)
	check(c.where == "road" and c.car.global_position.z > 9.0, "tilt the bed under a loose car and it rolls off (%s, %s)" % [c.where, c.car.global_position])
	await done(q[0], [c])


func _lifting() -> void:
	var t := truck()
	var c := car("sedan", Vector3(0, 0.05, 14.0))
	c.park = false
	t.know(c)
	await hold(t, "reach", 1.0, func() -> bool: return t.reach_ > 1.95)
	await hold(t, "lift", -1.0, func() -> bool: return t.up <= 0.08)
	var z: float = t.bar().origin.z - c.wheels[0].at.z
	c.car.freeze = true
	c.car.global_position = Vector3(0.1, 0.0, z + 0.2)
	await steps(5)
	c.car.freeze = false
	await steps(60)
	check(t.under() == c, "the bar stands under its front axle %s" % [c.meets(t.bar())])
	await hold(t, "lift", 1.0, func() -> bool: return t.up > 0.4)
	check(c.where == "road", "without the arms it lifts nothing")
	await hold(t, "lift", -1.0, func() -> bool: return t.up <= 0.08)
	t.arms(true)
	await hold(t, "lift", 1.0, func() -> bool: return t.up > 0.4)
	check(c.where == "lift" and t.lifted() == c, "with them it lifts the front (%s)" % c.where)
	check(c.car.global_basis.z.y < -0.08, "the nose is up")
	check(t.stowed(), "and the truck may go")
	# Drawn round a corner.
	for i in 600:
		t.global_transform = t.global_transform * Transform3D(Basis(Vector3.UP, 0.002), Vector3(0, 0, -0.05))
		await get_tree().physics_frame
	var a := c.car.to_global(Vector3(0, 0, c.wheels[0].at.z))
	check(Vector2(a.x - t.bar().origin.x, a.z - t.bar().origin.z).length() < 0.25, "it follows, %.2f m off" % Vector2(a.x - t.bar().origin.x, a.z - t.bar().origin.z).length())
	check((-c.car.global_basis.z).dot(-t.global_basis.z) > 0.9, "in line behind the truck")
	await hold(t, "lift", -1.0, func() -> bool: return c.where == "road")
	await steps(90)
	check(c.where == "road" and c.car.global_basis.y.y > 0.999, "let down, it stands on its wheels")
	await done(t, [c])


func _rolling() -> void:
	for what: String in ["flatbed", "wrecker"]:
		var t := truck(what)
		# On its right side across the road, its wheels toward the truck.
		var c := car("sedan", Vector3(0, 0.05, 15.0))
		t.know(c)
		c.car.global_transform = Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3.BACK, -PI / 2.0), Vector3(0, 1.0, 15.0))
		await steps(120)
		var under_ := -c.car.global_basis.y
		check(c.over() and absf(c.car.global_basis.y.y) < 0.3, "%s: it lies on its side (%.2f), wheels toward %s" % [what, c.car.global_basis.y.y, under_])
		var high := "left" if c.car.to_global(c.eye("left")).y > c.car.to_global(c.eye("right")).y else "right"
		if what == "wrecker":
			await hold(t, "tilt", 1.0, func() -> bool: return t.tilt > 40.0)
		t.winch.attach(c, high)
		var ok := await hold(t, "winch", 1.0, func() -> bool: return c.car.global_basis.y.y > 0.9, 60.0)
		check(ok, "%s: the winch puts it on its wheels (%.2f, %.0f N, %s)" % [what, c.car.global_basis.y.y, t.winch.tension, c.car.global_position])
		await hold(t, "winch", -1.0, func() -> bool: return false, 2.0)
		await steps(240)
		check(c.car.global_basis.y.y > 0.98, "%s: and there it stays (%.2f)" % [what, c.car.global_basis.y.y])
		await done(t, [c])


func _mud() -> void:
	var t := truck()
	var c := car("suv", Vector3(1.5, 0.05, 15.0), 0.15)
	t.know(c)
	c.park = false
	c.bog = 2.5
	await steps(60)
	t.winch.attach(c, "front")
	var from := c.car.global_position
	var most := [0.0]
	var ok := await hold(t, "winch", 1.0, func() -> bool:
		most[0] = maxf(most[0], t.winch.tension)
		return c.bog <= 0.0, 60.0)
	check(ok, "out of the mud, %.2f m left" % c.bog)
	check(most[0] > 8000.0, "and it took some pulling: %.0f N" % most[0])
	check(from.distance_to(c.car.global_position) > 2.0, "it moved %.1f m" % from.distance_to(c.car.global_position))
	await done(t, [c])


func _tables() -> void:
	pass
