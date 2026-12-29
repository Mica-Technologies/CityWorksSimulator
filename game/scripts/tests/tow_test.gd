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
	if GameState.args.has("city"):
		await _city(GameState.args.city)
		print("%d checks, %d failed" % [checks, fails])
		get_tree().quit(1 if fails > 0 else 0)
		return
	var only: String = GameState.args.get("only", "")
	for q: Array in [["load", _loading], ["askew", _askew], ["close", _too_close], ["beside", _beside], ["drag", _dragging], ["slide", _sliding], ["lift", _lifting], ["roll", _rolling], ["mud", _mud], ["spill", _spill], ["tables", _tables]]:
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


## Nobody parks to the inch: the truck stands off to one side, or at an angle, and the car still comes up onto the bed.
func _askew() -> void:
	for kind: String in ["sedan"]:
		for q: Array in [[1.2, 0.0], [0.0, 22.0], [-0.8, 10.0], [1.0, -12.0]]:
			for skates: bool in [false, true]:
				var t := truck()
				var c := car(kind, Vector3(q[0], 0.05, 13.0), deg_to_rad(q[1]))
				t.know(c)
				c.park = skates
				if skates:
					for w in c.wheels:
						w.skate = c.locked(w)
				await steps(40)
				await hold(t, "slide", 1.0, func() -> bool: return t.slide >= TowTruck.FAR - 0.01)
				await hold(t, "tilt", 1.0, t.down_)
				t.winch.attach(c, "front")
				var lost := [""]
				c.slid.connect(func(how: String, _v: float) -> void: lost[0] += how + " ")
				var ok := await hold(t, "winch", 1.0, func() -> bool: return c.where == "bed" and c.u - c.half() < 0.82, 70.0)
				check(ok and lost[0] == "", "%s, %.1f m to the side and %d degrees off, skates %s: up on the bed (%s, u %.2f, x %.2f, yaw %.0f, rope %.1f) %s" % [kind, q[0], q[1], skates, c.where, c.u - c.half(), c.x, rad_to_deg(c.yaw), t.winch.out, lost[0]])
				await done(t, [c])


## Far off to the side and with wheels that nobody can steer: it stops before it tips over.
func _beside() -> void:
	var t := truck()
	var c := car("sedan", Vector3(2.3, 0.05, 20.0))
	t.know(c)
	for w in c.wheels:
		w.skate = c.locked(w)
	await steps(40)
	await hold(t, "slide", 1.0, func() -> bool: return t.slide >= TowTruck.FAR - 0.01)
	await hold(t, "tilt", 1.0, t.down_)
	t.winch.attach(c, "front")
	var low := [1.0]
	await hold(t, "winch", 1.0, func() -> bool:
		low[0] = minf(low[0], c.car.global_basis.y.y)
		return c.where == "bed" or c.over(), 70.0)
	check(low[0] > 0.93, "a car that comes up beside the bed does not tip over, %.2f at the worst, %s" % [low[0], c.where])
	await done(t, [c])


## A spill that is still spreading, right after the crash, is soaked up and swept like any other.
func _spill() -> void:
	var k := Crashes.new()
	k.traffic = Traffic.new()
	k.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(k)
	var e := {"bits": []}
	k._puddle(e, Vector3(0, 0.02, 0))
	(e.bits[0] as Node).process_mode = Node.PROCESS_MODE_ALWAYS
	await steps(60)
	var m := TowMess.new()
	add_child(m)
	m.gather(e.bits)
	for i in 240:
		m.soak(Vector3.ZERO, 1.0 / 60.0)
		await get_tree().physics_frame
	for i in 240:
		m.sweep(Vector3.ZERO, 1.0 / 60.0)
		await get_tree().physics_frame
	check(m.dry(), "a fresh spill can be cleaned up while it would still spread")
	m.queue_free()
	k.traffic.free()
	k.queue_free()
	await steps(2)


## The bed does not go through a car that stands too close behind it.
func _too_close() -> void:
	var t := truck()
	var c := car("sedan", Vector3(0.1, 0.05, 9.0))
	t.know(c)
	await steps(40)
	var said := [""]
	t.held_up.connect(func(text: String) -> void: said[0] = text)
	await hold(t, "slide", 1.0, func() -> bool: return t.slide >= TowTruck.FAR - 0.01, 14.0)
	var tail := t.to_local(t.bed.to_global(Vector3(0, 0, TowModels.LONG))).z
	check(tail < 9.0 - c.half() + 0.05 and said[0] != "", "the bed stops short of the car behind it: %.2f, its nose at %.2f, %s" % [tail, 9.0 - c.half(), said[0]])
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
	var hung: float = c.car.wheels.front
	var rolls := 0
	for i in 600:
		var before: float = c.car.wheels.back
		t.global_transform = t.global_transform * Transform3D(Basis(Vector3.UP, 0.002), Vector3(0, 0, -0.05))
		await get_tree().physics_frame
		rolls += 1 if c.car.wheels.back != before else 0
	check(c.car.wheels.front == hung and rolls > 100, "its lifted wheels hang still and its others roll (%.2f, %d)" % [c.car.wheels.front - hung, rolls])
	var a := c.car.to_global(Vector3(0, 0, c.wheels[0].at.z))
	check(Vector2(a.x - t.bar().origin.x, a.z - t.bar().origin.z).length() < 0.25, "it follows, %.2f m off" % Vector2(a.x - t.bar().origin.x, a.z - t.bar().origin.z).length())
	check((-c.car.global_basis.z).dot(-t.global_basis.z) > 0.9, "in line behind the truck")
	# Backed up a little crooked: it folds up against the truck, and no farther than that.
	var most := 0.0
	for i in 600:
		t.global_transform = t.global_transform * Transform3D(Basis(Vector3.UP, 0.0008), Vector3(0, 0, 0.03))
		await get_tree().physics_frame
		most = maxf(most, rad_to_deg((c.car.global_basis.z * Vector3(1, 0, 1)).angle_to(t.global_basis.z * Vector3(1, 0, 1))))
	check(most > 45.0 and most < 64.0, "backing up, the car folds up against the truck and does not go through it, %.0f degrees" % most)
	for i in 600:
		t.global_transform = t.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.05))
		await get_tree().physics_frame
	check((-c.car.global_basis.z).dot(-t.global_basis.z) > 0.9, "pulling ahead straightens it out")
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
	var t := TowTrade.new()
	t.practice = true
	for k: String in TowTrade.KINDS:
		var q: Array = TowTrade.KINDS[k]
		check(q.size() == 6 and q[1].size() == 2 and int(q[4]) < t.levels.size(), "%s is complete" % k)
		check(k in TowTrade.FIX or k == "stuck" or TowTrade.OPEN_BY.has(k) or k == "rollover", "%s has a time for the lane" % k)
	for l: String in TowCoach.LESSONS:
		check(TowTrade.KINDS.has(TowCoach.LESSONS[l][2]), "lesson %s is a job there is" % l)
	check(t.alike("fuel").size() == 3 and t.alike("crash").is_empty(), "only a car that won't start needs a cause")
	for i in 20:
		check(t._vin().length() == 17 and t._plate().length() == 7, "papers have the right shape")
	check(TowTrade.COLOURS.size() == Vehicles.PAINT.size(), "every paint has a name")
	# The window: who may have a car, and who may not.
	var right := 0
	for i in 200:
		t.lot = [{"plate": "BR 1234", "vin": "V", "kind": "sedan", "colour": "red", "why": "Crash", "day": 0, "notes": {}, "open": false, "hold": i % 5 == 0, "owner": TowTrade.NAMES[i % 12], "visit": {}, "paint": "ffffff"}]
		t.visitor()
		var q: Dictionary = t.lot[0]
		var v: Dictionary = q.visit
		var fine: bool = v.name == q.owner and v.plate == q.plate and v.insured and not q.hold
		check(v.right == fine, "the papers say what is true")
		right += 1 if fine else 0
		var was := t.standing
		if i % 2 == 0:
			t.release(q, fine)
			check(t.standing >= was and t.lot.is_empty() == fine, "the right answer costs nothing")
		else:
			t.release(q, not fine)
			check(t.standing < was or was == 0.0, "the wrong one does")
			t.standing = 60.0
	# A full lot: the oldest car that nobody has a claim to goes.
	t.lot = []
	for i in TowTrade.LOT:
		t.lot.append({"plate": str(i), "colour": "red", "kind": "sedan", "open": i == 0, "hold": i == 7, "visit": {"name": "x"} if i == 6 else {}})
	t._make_a_stall()
	check(t.lot.map(func(q: Dictionary) -> String: return q.plate) == ["0", "1", "2", "3", "4", "6", "7"], "a full lot keeps what the police hold and what somebody waits for: %s" % [t.lot.map(func(q: Dictionary) -> String: return q.plate)])
	check(right > 60 and right < 160, "most who come may have it, and many may not (%d)" % right)
	t.free()


# ---------------------------------------------------------------- in the city: --city=<kind, or all>

func _city(which: String) -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	ground.queue_free()
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var game: Game = null
	for i in 3000:
		await get_tree().process_frame
		for n in main.get_children():
			if n is Game:
				game = n
		if game and game.ready_:
			break
	check(game != null and game.ready_, "the city is open")
	if game == null:
		return
	GameState.trade = "tow"
	await game.begin("practice")
	var c := game.tow
	check(game.truck is TowTruck and c.at_yard(game.truck.global_position), "the truck stands in the yard, %s" % game.truck.global_position)
	check(c.lot.size() == 3, "there are cars in the lot")
	if GameState.args.has("layout"):
		if c.truck == null:
			c._take_truck("flatbed")             # a map with no tow yard of its own
		await _layouts(game, which)
		return
	if which in ["all", "service"]:
		await _service(game)
	if which in ["all", "called"]:
		await _called(game)
	if which == "ticketed":
		await _ticketed(game)
	if which in ["all", "parked"]:
		await _parked(game)
	if which in ["all", "hand"]:
		await _handed(game)
	for k: String in TowTrade.KINDS:
		if which not in ["all", k]:
			continue
		c._rng.seed = 5
		var got := 0
		for i in 6:
			if c.spot(c.make(k)).name != "":
				got += 1
		check(got >= 5, "%s: %d of 6 places" % [k, got])
		var j := c.make(k)
		if c.spot(j).name == "":
			continue
		c.take(j)
		c.helper.turn(true)
		if GameState.args.has("sort"):
			c._take_truck(GameState.args.sort)
		await c.go_to(j)
		await steps(60)
		if GameState.args.has("stop") and c.ready_():
			await _stopped(c, GameState.args.stop)
		check(c.ready_(), "%s: it is set up at %s" % [k, c.spot(j).name])
		if not c.ready_():
			c.give_up()
			continue
		var want := {"crash": 1, "crash2": 2}.get(k, 1) as int
		check(c.cases.size() == want, "%s: %d cars" % [k, c.cases.size()])
		check(c.zone.marks.size() in [3, 7], "%s: seven marks, or three right behind a crossing: %d" % [k, c.zone.marks.size()])
		for q in c.cases:
			var at := q.car.global_position
			var g: float = main.world.ground(at, at.y - 1.0, at.y + 2.0)
			check(absf(at.y - g) < (0.3 if k != "rollover" else 1.4), "%s: a %s stands on the ground, %.2f off, tilt %.2f" % [k, q.car.kind, at.y - g, q.car.global_basis.y.y])
			check(q.over() == (k == "rollover"), "%s: the right way up" % k)
			check(c.place_of(at).y < c.zone.kerb + 3.0, "%s: %s from the middle, curb at %.1f" % [k, c.place_of(at), c.zone.kerb])
		_stands_free(c, k)
		if k == "pole":
			await _driven_over(game)
		var tr := c.truck
		var f: Casualty = c.first()
		print("  %s: truck %s, cars %s" % [k, c.place_of(tr.global_position), c.cases.map(func(q: Casualty) -> Vector2: return c.place_of(q.car.global_position))])
		if k not in ["flat", "lockout"] and GameState.args.get("stop", "edge") == "edge":
			var d := f.car.global_position.distance_to(tr.global_position)
			var rel := tr.to_local(f.car.global_position)
			check(rel.z > 9.0 and rel.z < 27.0 and absf(rel.x) < 5.0, "%s: the car is behind the tail, %s, %.1f m" % [k, rel, d])
		check(not c.ready_to_close(), "%s: not done before it is begun" % k)
		c.helper.refresh()
		if GameState.args.has("work"):
			await _by_steps(game, k)
			continue
		if game.player.truck == null:
			check(c.helper.step.get("id", "") == "bar", "%s: first the light bar, not %s" % [k, c.helper.step.get("id", "")])
		c.card_line(j)
		c.give_up()
		await steps(5)
		check(c.cases.is_empty() and c.zone == null and game.crashes.events.is_empty(), "%s: given up, and it is gone" % k)




## A parked car that is taken away is gone near by and from 200 m, picture and body. One that is somebody's job stays.
func _parked(game: Game) -> void:
	var w: World = game.main.world
	var got := []
	for k: Vector2i in w._near:
		if not w._near[k] is Node3D or not got.is_empty():
			continue
		for kind: String in World.PARKED:
			var mmi: MultiMeshInstance3D = w._near[k].get_node_or_null("car_" + kind)
			if mmi and mmi.has_meta("far") and (mmi.get_meta("data") as PackedFloat32Array).size() >= 16:
				got = [k, mmi]
				break
	check(not got.is_empty(), "parked: there is a parked car with a simple version")
	if got.is_empty():
		return
	var mmi: MultiMeshInstance3D = got[1]
	var data: PackedFloat32Array = mmi.get_meta("data")
	var at := World._placed(data, 0).origin
	var solid := func() -> bool:
		var q := PhysicsPointQueryParameters3D.new()
		q.position = at + Vector3(0, 0.78, 0)
		q.collision_mask = 1
		return game.get_world_3d().direct_space_state.intersect_point(q).any(func(h: Dictionary) -> bool: return h.collider.has_meta("boxes"))
	# Without a window nothing is drawn, and where the many are cannot be read back: only a run in a window sees that.
	var drawn := DisplayServer.get_name() != "headless"
	print("  parked: what is drawn is %s" % ("looked at too" if drawn else "NOT looked at, that takes a window"))
	var seen := func() -> bool:
		if not drawn:
			return CarView.parked.any(func(q: Array) -> bool: return q[1].origin.distance_to(at) < 0.5)
		return mmi.multimesh.get_instance_transform(0).basis.get_scale().x > 0.01 or (mmi.get_meta("far") as MultiMesh).get_instance_transform(0).basis.get_scale().x > 0.01 or CarView.parked.any(func(q: Array) -> bool: return q[1].origin.distance_to(at) < 0.5)
	game.player.global_position = at + Vector3(2.5, 0.5, 0)
	# The world looks who is close by a few times a second.
	for i in 300:
		await get_tree().process_frame
		if solid.call() and seen.call():
			break
	check(solid.call() and seen.call(), "parked: it is there to begin with, solid %s, seen %s" % [solid.call(), seen.call()])
	var mine := func(p: Vector3) -> bool: return p.distance_to(at) < 0.5
	w.keeps.append(mine)
	check(w.clear_parked(Transform3D(Basis.IDENTITY, at), Vector2(1.0, 1.0)) == 0 and seen.call(), "parked: one that is somebody's job stays")
	w.keeps.erase(mine)
	check(w.clear_parked(Transform3D(Basis.IDENTITY, at), Vector2(1.0, 1.0)) == 1, "parked: another is taken away")
	await steps(5)
	check(not solid.call(), "parked: nothing solid is left of it")
	check(not seen.call(), "parked: gone from close by")
	for far_: float in [30.0, 200.0, 3.0]:
		game.player.global_position = at + Vector3(far_, 0.5, 0)
		await steps(30)
		if is_instance_valid(mmi):
			check(not seen.call(), "parked: gone from %.0f m" % far_)


## Nothing solid of the city, such as a parked car, stands where the truck is put.
func _stands_free(c: TowTrade, what: String) -> void:
	if GameState.args.get("stop", "edge") != "edge":
		return
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 0.8, 8.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	q.exclude = [c.truck.get_rid()]
	q.transform = c.truck.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 0.6))
	var hits := c.game.get_world_3d().direct_space_state.intersect_shape(q, 4).filter(func(h: Dictionary) -> bool: return h.collider.has_meta("boxes"))
	check(hits.is_empty(), "%s: the truck stands in %d things of the city" % [what, hits.size()])


## A car that has tipped over at the tail of the truck, or that the winch cannot move: the job is finished all the same.
func _handed(game: Game) -> void:
	var c := game.tow
	for how: String in ["over", "stalled", "caught"]:
		c._rng.seed = 5
		var j := c.make("bike")
		c.take(j)
		c.helper.turn(true)
		await c.go_to(j)
		await steps(60)
		check(c.ready_(), "a hand: it is set up")
		if not c.ready_():
			c.give_up()
			continue
		var f: Casualty = c.first()
		if how == "over":
			f.car.freeze = true
			f.car.global_transform = Transform3D(f.car.global_basis * Basis(Vector3.BACK, PI / 2.0), f.car.global_position + Vector3(0, 1.0, 0))
			f.wake()
			await steps(180)
			check(f.over(), "a hand: the car lies on its side")
		elif how == "stalled":
			c.truck.winch.attach(f, "front")
			c.truck.winch.stalled.emit()
			c.truck.winch.stalled.emit()
		else:
			# The player left the truck where a parked car is in the way.
			var wall := StaticBody3D.new()
			wall.set_meta("boxes", true)
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			(cs.shape as BoxShape3D).size = Vector3(1.9, 3.0, 1.0)
			wall.add_child(cs)
			c._scene.add_child(wall)
			wall.global_transform = Transform3D(f.car.global_basis, f.car.to_global(Vector3(0, 0.8, -f.half() - 1.4)))
			for w in f.wheels:
				w.skate = f.locked(w)
			c.truck.winch.attach(f, "front")
			var most := [0.0]
			var said := [""]
			var hear := func(text: String) -> void: said[0] = text
			c.truck.held_up.connect(hear)
			await hold(c.truck, "winch", 1.0, func() -> bool:
				most[0] = maxf(most[0], c.truck.winch.tension)
				return c.truck.snag != null, 20.0)
			c.truck.held_up.disconnect(hear)
			check(most[0] < 25000.0 and said[0].contains("caught on something"), "a hand: the winch stops at something solid and says so, %.0f N at most, %s" % [most[0], said[0]])
			wall.free()
		check(c.hopeless() == f, "a hand: the yard can be called, %s" % how)
		await _by_steps(game, "bike")


## Whether a person finds room to stand and a clear line to all that the walk-through asks them to point at, in many
## places: --city=<kind, or all> --layout --seeds=20
func _layouts(game: Game, which: String) -> void:
	var c := game.tow
	for k: String in TowTrade.KINDS:
		if which not in ["all", k]:
			continue
		for n in int(GameState.args.get("seeds", "8")):
			var seed_ := int(GameState.args.get("first", "1")) + n
			c._rng.seed = seed_
			var j := c.make(k)
			if GameState.args.has("wide"):
				_on_a_wide_street(game, j)
			if c.spot(j).name == "":
				continue
			c.take(j)
			await c.go_to(j)
			if not c.ready_():
				check(false, "%s, seed %d: it is set up" % [k, seed_])
				c.give_up()
				continue
			await steps(30)
			_stands_free(c, "%s, seed %d" % [k, seed_])
			for m in c.zone.marks:
				c.zone.put(m.kind, m.at, m.face)
			game.main.traffic.clear()
			game.player.global_position.y += 60.0        # out of its own way
			await steps(3)
			var hidden := []
			for q: Array in _asked(c):
				if not _can_reach(game, q[1]):
					hidden.append(q[0])
			check(hidden.is_empty(), "%s, seed %d: no room to stand and point at %s, at %s" % [k, seed_, hidden, c.cases.map(func(q: Casualty) -> Array: return [q.car.kind, c.place_of(q.car.global_position).snappedf(0.1), snappedf(q.half(), 0.1)])])
			await _closed_right(game, "%s, seed %d" % [k, seed_])
			c.give_up()
			await steps(3)


## Puts a job on a street of many lanes with a median, or on a ramp with --wide=ramp.
func _on_a_wide_street(game: Game, j: Dictionary) -> void:
	var c := game.tow
	var net: Dictionary = game.main.world.net
	if j.kind in ["crash", "crash2"] and GameState.args.wide != "ramp":
		for i in 60:
			if j.get("edge", -1) >= 0 and net.edges[j.edge].has("median") and (GameState.args.wide != "inner" or j.get("inner", false)):
				return
			c._find_signal(j)
		return
	var list := range(net.edges.size()).filter(func(i: int) -> bool: return net.edges[i].cls == "ramp" if GameState.args.wide == "ramp" else net.edges[i].has("median") and float(net.edges[i].len) > 130.0)
	for i in 40:
		var e: int = list[c._rng.randi() % list.size()]
		var side := 1.0 if GameState.args.wide == "ramp" or c._rng.randf() < 0.5 else -1.0
		var s := c._rng.randf_range(50.0, float(net.edges[e].len) - 50.0)
		if c._straight(net.edges[e], s, side):
			c._put(j, e, side, s)
			return


## The cones close every lane that the car or the truck stands in, and no other, and nobody who comes by touches them.
func _closed_right(game: Game, what: String) -> void:
	var c := game.tow
	var t: Traffic = game.main.traffic
	var e := c.edge()
	var xs := c.cases.map(func(q: Casualty) -> float: return c.place_of(q.car.global_position).y) + [c.place_of(c.truck.global_position).y]
	if int(e.n) > 1:
		for i in t.net.lanes.size():
			var l := t.lane(i)
			if l.edge != int(c.active.edge) or t.net.lanes[i].turn:
				continue
			var q := TowTrade.along(e, Traffic.along(l.pts, l.cum, l.length * 0.5)[0])
			var dir: float = signf((l.pts[-1] - l.pts[0]).dot(c.ahead_()))
			var x := q.y * float(c.active.side)
			if dir < 0.0:
				check(not t.closed.has(i), "%s: the other direction stays open" % what)
			elif not t.closed.has(i):
				check(xs.all(func(y: float) -> bool: return absf(y - x) > 2.3), "%s: a car or the truck stands in an open lane at %.1f: %s, on a street of class %s with %d lanes, curb at %.1f" % [what, x, xs, e.cls, e.n, c.zone.kerb])
	for m: Dictionary in c.zone.marks:
		var x := c.place_of(m.at).y
		check(x > float(e.get("median", 0.0)) / 2.0 and x < c.zone.kerb + 0.2, "%s: a %s on its side of the street, at %.1f of %.1f" % [what, m.kind, x, c.zone.kerb])
	if not GameState.args.has("soak"):
		return
	game.player.global_position = c.at_(-6.0, c.zone.kerb + 1.5) + Vector3(0, 0.2, 0)
	t.populate()
	c._make_room()
	var watch := TowWatch.on(c)
	await steps(60 * int(GameState.args.soak))
	print("  %s: %d came by, class %s, %d lanes" % [what, watch.passed.size(), e.cls, e.n])
	check(watch.bad.is_empty(), "%s: nobody drives through another or the scene: %s" % [what, watch.bad])
	watch.queue_free()


## [what, the thing] for all that can be asked for before the first car moves.
func _asked(c: TowTrade) -> Array:
	var out := []
	for q in c.cases:
		var names := ["front", "rear", "left", "right", "plate", "vin"] if c.papers[q].goal == "tow" else {"battery": ["hood"], "fuel": ["door", "hood", "cap"], "lockout": ["door"], "flat": ["wheel_%d" % int(c.active.info.get("wheel", 1))], "stuck": ["eye_front"]}.get(c.active.kind, []) as Array
		if c.active.kind == "starter":
			names += ["door", "hood"]
		if q.over():
			names = names.filter(func(k: String) -> bool: return q.to_global(q.get_node(k).position).y - q.car.global_position.y > -0.3)
		elif c.papers[q].goal == "tow" and q == c.first():
			names += ["door", "eye_front"]
			for i in 4:
				if q.wheels[i].bad:
					names.append("wheel_%d" % i)
		for k: String in names:
			out.append(["%s of the %s %d" % [k, q.car.kind, c.cases.find(q)], q.get_node(k)])
	for n: Node3D in c.zone._all():
		for u in n.get_children():
			if u is Usable:
				out.append([n.get_meta("kind"), u])
	return out


func _can_reach(game: Game, u: Usable) -> bool:
	var space := game.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.28
	body.height = 1.70
	var at := u.global_position
	for turn in 16:
		for far: float in [0.5, 0.8, 1.1, 1.5, 2.0, 2.6]:
			var p := at + Vector3.FORWARD.rotated(Vector3.UP, turn * TAU / 16.0) * far
			p.y = game.main.world.ground(p, -99.0, at.y + 0.6)
			if p.y < at.y - 2.2:
				continue
			var stands := PhysicsShapeQueryParameters3D.new()
			stands.shape = body
			stands.transform.origin = p + Vector3(0, 0.98, 0)
			stands.collision_mask = 3
			if not space.intersect_shape(stands, 1).is_empty():
				continue
			var eye := p + Vector3(0, Player.EYE, 0)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + (at - eye).normalized() * 5.0, 3 | Usable.LAYER))
			if not hit.is_empty() and hit.collider == u and eye.distance_to(hit.position) <= u.reach:
				return true
	return false


## The scene comes up while somebody drives by right there: they may not end up on top of the car.
func _driven_over(game: Game) -> void:
	var c := game.tow
	var t: Traffic = game.main.traffic
	var at := c.cases[0].car.global_position
	# It would come up again by itself before anybody is there.
	c.process_mode = Node.PROCESS_MODE_DISABLED
	c._drop_scene()
	await steps(3)
	# The turn at the crossing that comes closest to it.
	var near := 9.0
	var on: Traffic.Lane = null
	var turn := -1
	var s := 0.0
	for i in t.net.lanes.size():
		var l := t.lane(i)
		if l.pts.is_empty() or l.pts[-1].distance_to(at) > 60.0:
			continue
		for n in l.next.size():
			var w: Dictionary = l.next[n]
			for k in int(w.length):
				var d: float = (Traffic.along(w.pts, w.cum, float(k))[0] as Vector3).distance_to(at)
				if d < near:
					near = d
					on = l
					turn = n
					s = k
	check(on != null and near < 3.0, "pole: cars turn close by it, %.1f m" % near)
	if on == null:
		c.process_mode = Node.PROCESS_MODE_INHERIT
		c.raise_()
		return
	var link: Dictionary = on.next[turn]
	for other: Traffic.Car in t.cars.duplicate():
		if other.pos.distance_to(at) < 12.0:
			t.pull(other)
	var o := Traffic.Car.new()
	o.kind = "suv"
	o.length = Vehicles.LENGTH.suv
	o.lane = on.id
	o.want = turn
	o.link = link
	o.s = s + o.length / 2.0 - 1.0
	o.v = 0.5
	t._place(o)
	o.old_pos = o.pos
	o.old_dir = o.dir
	t.cars.append(o)
	link.cars.append(o)
	if not t._on_node.has(link.node):
		t._on_node[link.node] = []
	t._on_node[link.node].append(o)
	await steps(6)
	check(o in t.cars and o.pos.distance_to(at) < 5.0, "pole: somebody drives by, %.1f m off" % o.pos.distance_to(at))
	check(c.cases.is_empty(), "pole: the scene is not up yet")
	c.process_mode = Node.PROCESS_MODE_INHERIT
	c.raise_()
	var low := 0.0
	for i in 90:
		await get_tree().physics_frame
		var q := c.cases[0].car.global_position
		low = minf(low, q.y - game.main.world.ground(q, q.y - 1.0, q.y + 2.0))
	check(o not in t.cars, "pole: who drove there is gone")
	check(low > -0.1 and c.cases[0].car.global_position.distance_to(at) < 0.3, "pole: nobody presses it into the ground: %.2f at the lowest, %.2f m moved" % [low, c.cases[0].car.global_position.distance_to(at)])


## The job done by the steps of the walk-through, each through the same call the player's hands make. (Whether every
## thing can be pointed at is for the play-through in a window.)
func _by_steps(game: Game, k: String) -> void:
	var c := game.tow
	var last := ""
	var same := 0
	if k in ["crash", "fuel"]:
		# Nothing left on the truck: that costs more, and the job is finished all the same.
		Kit.stock.absorb = 0
		Kit.stock.gas = 0
	for n in 400:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty() or st.id == "report":
			break
		var key: String = st.id + str(st.do)
		if key != last and GameState.args.has("steps"):
			print("    %s: %s" % [st.id, Keys.fill(st.do)])
		same = same + 1 if key == last else 0
		last = key
		if same > (90 if st.id.begins_with("mess") else 12):
			check(false, "%s: stuck at %s: %s. %s, in hand %s" % [k, st.id, st.do, c.card_line(c.active), c.hands.held])
			if c.mess and is_instance_valid(c.mess):
				print("      road: %d of %d pieces left, %d wet spots" % [c.mess.left, c.mess.total, c.mess.spots.size()])
			for q in c.cases:
				if is_instance_valid(q) and is_instance_valid(q.car):
					print("      car %s %s tilt %.2f bog %.2f u %.2f drag %d" % [q.where, c.place_of(q.car.global_position), q.car.global_basis.y.y, q.bog, q.u, q.dragging()])
			break
		await _step(game, st)
	await steps(20)
	check(c.ready_to_close(), "%s: ready for the report: %s" % [k, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	check(not c.active.info.has("used_absorb") and not c.active.info.has("used_gas") or Kit.spent > 0.0, "%s: what was used is on the bill" % k)
	check(k not in TowTrade.BILL or c.active.info.has("settled"), "%s: the driver got the bill" % k)
	var r := c.close(k)
	print("  %s: %d of 100, %.1f minutes %s" % [k, r.total, r.minutes, r.notes])
	check(r.total >= 80, "%s: by the walk-through it is good work" % k)
	check(c.active.is_empty() and c.zone == null and c.cases.is_empty() and game.crashes.events.all(func(e: Dictionary) -> bool: return not e.kept), "%s: filed, and nothing is left" % k)


## The truck stands the way somebody left it who does not know better: --stop=behind, close, askew or far.
func _stopped(c: TowTrade, how: String) -> void:
	var f := c.first()
	var tr := c.truck
	var q := c.place_of(f.car.global_position)
	var to := tr.global_transform
	match how:
		"behind": to = Transform3D(Basis.looking_at(c.ahead_()), c.at_(q.x - f.half() - 9.0, minf(q.y, c.zone.kerb - 1.45)))
		"close": to.origin -= (-to.basis.z) * 3.2
		"askew": to = to.translated_local(Vector3(0.7, 0, -1.5)) * Transform3D(Basis(Vector3.UP, deg_to_rad(9.0)), Vector3.ZERO)
		"far": to = to.translated_local(Vector3(-0.8, 0, -7.0))
	to.origin.y = c.game.main.world.ground(to.origin, to.origin.y - 1.0, to.origin.y + 2.0)
	tr.put(to.origin, -to.basis.z)
	await steps(20)


func _step(game: Game, st: Dictionary) -> void:
	var c := game.tow
	var p := game.player
	var id: String = st.id
	var at := Vector3.ZERO
	if st.at is Vector3:
		at = st.at
	elif st.at is Node3D:
		at = st.at.global_position
	if at != Vector3.ZERO:
		var out := (at - c.truck.global_position) * Vector3(1, 0, 1)
		if id.begins_with("lever"):
			out = c.truck.global_basis.x
		p.global_position = at + out.normalized() * 1.5 - Vector3(0, 0.8, 0)
		p.global_position.y = game.main.world.ground(p.global_position, at.y - 2.0, at.y + 2.0) + 0.05
		p.velocity = Vector3.ZERO
		await steps(2)
	if id == "yard":
		await c.to_yard()
		if GameState.args.get("stop", "") == "edge":
			# In at the gate, and no farther: the tail is still over the street.
			var in_ := c.base().at(33.0, 0.0, 61.0)
			in_.y = game.main.world.ground(in_, in_.y - 1.0, in_.y + 2.0)
			c.truck.put(in_, Vector3.FORWARD)
			await steps(30)
	elif id == "drive":
		await c.go_to(c.active)
		await steps(30)
	elif id == "hand":
		c.lend_a_hand()
		await steps(120)
	elif id == "fetch":
		await c.to_yard()
	elif id == "flatbed":
		c.swap()
	elif id == "beside":
		var way := c.parking()
		way[0].y = game.main.world.ground(way[0], way[0].y - 1.0, way[0].y + 2.0)
		c.truck.put(way[0], way[1])
		await steps(30)
	elif id in ["ahead", "line_up", "crooked"]:
		# What somebody at the wheel makes of it: past the car, its tail toward the nose.
		var q: Casualty = st.at
		var f := -q.car.global_basis.z
		var to: Vector3 = q.car.to_global(Vector3(0, 0, -q.half())) + f * 11.0
		if q.over() or q.bog > 0.0:
			await c.game._travel("", c.spot(c.active).at, true, func() -> Array: return c.parking())
			return
		to.y = game.main.world.ground(to, to.y - 1.0, to.y + 2.0)
		c.truck.put(to, f)
		await steps(30)
	elif id == "out":
		c.truck.get_out()
	elif id == "ring":
		c.call_signals()
	elif id in ["clear", "rolls"]:
		await steps(180)
	elif id == "back":
		var q: Casualty = st.at
		var f := -q.car.global_basis.z
		var to: Vector3 = q.car.to_global(Vector3(0, 0, q.wheels[0].at.z)) + f * (c.truck.to_local(c.truck.bar().origin).z - 0.1)
		to.y = game.main.world.ground(to, to.y - 1.0, to.y + 2.0)
		c.truck.put(to, f)
		await steps(60)
	elif id.begins_with("set_"):
		c._clicked(id.trim_prefix("set_"), at - Vector3(0, 0.3, 0))
	elif id.begins_with("get_") or id.begins_with("put_"):
		c.grab(id.substr(4))
	elif id == "bar":
		c.truck.switch("bar")
	elif id == "vest":
		c.grab("vest")
	elif id == "arms":
		c.grab("arms")
	elif id == "form":
		c.check_in()
	elif id in ["ask", "settle"]:
		(c.person.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is Usable)[0] as Usable).act.call()
	elif id.begins_with("mess_"):
		for i in 40:
			c._worked(id.trim_prefix("mess_"), at, 1.0 / 60.0)
	elif id.begins_with("in_"):
		var best: Node3D = null
		for n: Node3D in c.zone._all():
			if best == null or n.global_position.distance_to(at) < best.global_position.distance_to(at):
				best = n
		c._reach(best)
	elif id.begins_with("lever"):
		var l: Usable = st.at
		c._lever(l.info.lever)
		c.truck.pull(l.info.lever, l.info.way)
		Engine.time_scale = 6.0
		Engine.physics_ticks_per_second = 360
		Engine.max_physics_steps_per_frame = 32
		for i in 60 * 40:
			await get_tree().physics_frame
			if i % 600 == 599 and GameState.args.has("steps") and l.info.lever == "winch" and c.truck.winch.on:
				var q := c.truck.winch.on
				print("      %.0f N, %.1f m out, car %s %s yaw %.2f, tilt %.2f, wheels %s" % [c.truck.winch.tension, c.truck.winch.out, q.where, c.place_of(q.car.global_position), (-q.car.global_basis.z).signed_angle_to(c.ahead_(), Vector3.UP), q.car.global_basis.y.y, q.wheels.map(func(w: Dictionary) -> Variant: return (w.on as Node).name if w.on else "-")])
				print("      hits ", q.car.get_colliding_bodies())
			if i % 15 == 0:
				c.helper.refresh()
				if c.helper.step.get("id", "") != id:
					break
		c.truck.pull(l.info.lever, 0.0)
		Engine.time_scale = 1.0
		Engine.physics_ticks_per_second = 60
		Engine.max_physics_steps_per_frame = 8
	elif st.at is Usable:
		var u: Usable = st.at
		if st.act[0] == "hold":
			u.second.call()
		elif st.act[0] == "meter":
			u.info.reading.call()
		else:
			u.act.call()
	await steps(3)


## The truck that comes by itself: it takes both wrecks and the lanes open again.
func _service(game: Game) -> void:
	var t: Traffic = game.main.traffic
	await _keys(game)
	check(not game.tow_service.request_tow(game.player.global_position), "with nothing to fetch, no truck comes")
	var c := game.tow
	var j := c.make("crash")
	await game.reach(c.spot(j).name, c.spot(j).at, true)
	await steps(30)
	var e: Dictionary = game.main.world.net.edges[j.edge]
	var site: SignalSite = null
	for s in game.signals.sites:
		if s.id == j.site:
			site = s
	var f: Vector3 = WorkZone.heading(e, j.s) * float(j.side)
	var ev := game.crashes.stage(site, "too_close", 1, {"at": WorkZone.spot(game.main.world, e, j.s, float(j.side) * float(j.lane_x)), "way": f, "kinds": ["sedan", "suv"]})
	ev.kept = false
	Engine.time_scale = 4.0
	for i in 900:
		await get_tree().physics_frame
		if ev.settled:
			break
	check(ev.settled and ev.wrecks.size() == 2, "a crash has happened")
	check(game.tow_service.request_tow(site.at), "a truck is asked for")
	var came := false
	var one := false
	for i in 60 * 90:
		await get_tree().physics_frame
		for r: Dictionary in game.tow_service._runs.values():
			came = came or r.truck != null and r.truck.kind == "tow"
			one = one or r.cargo.size() == 1 and ev.wrecks.size() == 1
		if ev not in game.crashes.events:
			break
	Engine.time_scale = 1.0
	check(came, "it comes")
	check(one, "it takes one car and then the other")
	check(ev not in game.crashes.events and ev.closed.is_empty(), "the wrecks are gone and the lanes are open (%d left, %.0f s)" % [ev.wrecks.size(), ev.t])
	check(t.closed.is_empty(), "no lane is left closed: %s" % t.closed)
	await _officers(game, site, WorkZone.spot(game.main.world, e, j.s, float(j.side) * float(j.lane_x)), f)


## Puts a car that far behind another one, in its lane or in one that leads into it, and nobody between them.
func _behind(t: Traffic, tr: Traffic.Car, far: float) -> Traffic.Car:
	if not tr.link.is_empty():
		return null
	for a in t.cars.duplicate():
		if a != tr and a.pos.distance_to(tr.pos) < far * 2.0 and a.dir.dot(tr.dir) > 0.7 and (tr.pos - a.pos).dot(tr.dir) > 0.0:
			t._remove(t.cars.find(a))
	var l := t.lane(tr.lane)
	var s := tr.s - tr.length - far
	if s > 2.0:
		return t.pour(l.id, s, true)
	for id: int in t._into.get(t._begins(l), []):
		var o := t.lane(id)
		for w in o.next.size():
			if o.next[w].to == l.id and o.next[w].mv == "T":
				return t.add_car(id, maxf(2.0, o.length - 4.0), w, 6.0)
	return null


## Another trade sends for a car. With nobody to answer, the truck that comes by itself takes it; a player with a tow truck
## finds the very same car where it stood, whichever way it points.
func _called(game: Game) -> void:
	var c := game.tow
	var s := game.tow_service
	c._rng.seed = 11
	var place := c.make("bike")
	await game.reach(c.spot(place).name, c.spot(place).at, true)
	await steps(30)
	var e: Dictionary = game.main.world.net.edges[place.edge]
	var f: Vector3 = WorkZone.heading(e, place.s) * float(place.side)
	var x := WorkZone.find_kerb(game.main.world, e, place.s, place.side) - 1.2
	var at := WorkZone.spot(game.main.world, e, place.s, float(place.side) * x)
	var gone := [0]
	var what := {"kind": "pickup", "paint": Vehicles.PAINT[12], "plate": "KT 4471", "why": "Blocking the street sweeper", "gone": func() -> void: gone[0] += 1}
	var q := s.request_car(at, f, what)
	check(q.state == "called" and gone[0] == 0, "a car is called in")
	Engine.time_scale = 4.0
	var states := {}
	var t: Traffic = game.main.traffic
	var stood := 0
	var solid := false
	var behind: Array[Traffic.Car] = []
	var through := {}
	var brushed := {}
	for i in 60 * 120:
		await get_tree().physics_frame
		states[q.state] = true
		var run_: Dictionary = {} if s._runs.is_empty() else s._runs.values()[0]
		var tr: Traffic.Car = run_.get("truck")
		if tr and tr.trouble > 0.0:
			# Whoever comes up behind it while it loads waits, or goes round it. The player cannot walk through it either.
			stood += 1
			game.player.global_position = tr.pos - tr.dir.cross(Vector3.UP) * -4.0 + Vector3(0, 0.3, 0)
			solid = solid or t._boxes.any(func(b: AnimatableBody3D) -> bool: return b.collision_layer == 2 and b.has_meta("car") and b.get_meta("car") == tr)
			if behind.is_empty():
				var a := _behind(t, tr, 28.0)
				if a:
					behind.append(a)
			for a in t.cars:
				if a != tr and a.pos.distance_squared_to(tr.pos) < 200.0 and LaneWatch.touch(a, tr):
					# A long one that is just going round it as it stops may brush its corner: that is not through it.
					if absf((a.pos - tr.pos).dot(tr.dir.cross(Vector3.UP))) > 1.7:
						brushed[a] = true
						continue
					through[a] = true
		if q.state == "done":
			break
	Engine.time_scale = 1.0
	print("  the truck stood %d steps, %d came up behind it, %d went through it, %d brushed it" % [stood, behind.size(), through.size(), brushed.size()])
	check(stood > 100 and not behind.is_empty(), "it stands in the street while it loads, and somebody comes up behind it")
	check(through.is_empty(), "nobody drives through it")
	check(solid, "and it is solid to whoever walks up to it")
	check(states.has("coming") and q.state == "done" and gone[0] == 1, "a truck comes and takes it, and says so once: %s, %d" % [states.keys(), gone[0]])
	for i in 1200:
		await get_tree().physics_frame
		if s._runs.is_empty():
			break
	check(s._runs.values().all(func(r: Dictionary) -> bool: return r.done) and s.calls.is_empty(), "and nothing of it is left to do")
	q = s.request_car(at, f, what)
	s.cancel_car(q)
	check(s.calls.is_empty() and s._runs.values().all(func(r: Dictionary) -> bool: return r.done) and gone[0] == 1, "a call can be taken back")
	# From another player, as it comes over the wire.
	var told := TowService._told(q)
	# Called off and sent for again in one breath, as a slow connection delivers it.
	for m: Array in [["truck", 7, told], ["off", 7], ["truck", 7, told]]:
		s.heard(9, m)
	check(s._runs.has("9 car 7") and not s._runs["9 car 7"].done, "a truck that is sent for again does come")
	s.heard(9, ["off", 7])
	for m: Array in [["call", 7, told], ["truck", 7, told], ["off", 7], ["say", 7, "hooked"]]:
		check(Wire.sane("tow", m), "%s is a message there is" % [m[0]])
	for m: Array in [["call", 7], ["call", 7, {}], ["say", 7, "maybe"], ["call", "7", told], ["call", 7, told.merged({"kind": "tank"}, true)], ["call", 7, told.merged({"way": Vector3(0, 0, NAN)}, true)]]:
		check(not Wire.sane("tow", m), "%s is not" % [m])
	_many(game, told)
	for way: Vector3 in [f, -f]:
		var name_ := "with the traffic" if way == f else "against the traffic"
		c.open.clear()
		c.called(told.merged({"way": way}, true), [9, 7])
		c.called(told.merged({"way": way}, true), [9, 7])
		check(c.open.size() == 1, "%s: it is on the list, once" % name_)
		if c.open.is_empty():
			continue
		var j: Dictionary = c.open[0]
		check(Fit.job(j, "tow", game) and int(j.edge) == int(place.edge) and float(j.side) == float(place.side), "%s: a job on the right side of the right street" % name_)
		c.called_off([9, 7])
		check(c.open.is_empty(), "%s: called off, it is gone" % name_)
		c.called(told.merged({"way": way}, true), [9, 7])
		j = c.open[0]
		c.take(j)
		c.helper.turn(true)
		await c.go_to(j)
		await steps(60)
		check(c.ready_() and c.cases.size() == 1, "%s: it is set up" % name_)
		if not c.ready_():
			c.give_up()
			continue
		var car_ := c.cases[0]
		check(car_.car.kind == "pickup" and c.papers[car_].plate == "KT 4471" and car_.car.global_position.distance_to(at) < 0.4 and (-car_.car.global_basis.z).dot(way) > 0.99, "%s: the same car in the same place, %.2f m off" % [name_, car_.car.global_position.distance_to(at)])
		check(j.info.get("told", "") == "hooked", "%s: whoever called takes theirs away" % name_)
		await _by_steps(game, "blocking")
		check(not c.lot.is_empty() and c.lot[0].plate == "KT 4471" and c.lot[0].why == "Blocking the street sweeper", "%s: and it is in the lot, with the reason" % name_)


## A car with a ticket on it, sent for by another player who is a parking officer. It stands between that officer's cars,
## which nobody asks to move: they have their own plates and tickets, and are where they are for everybody.
func _ticketed(game: Game) -> void:
	var c := game.tow
	var s := game.tow_service
	var street := game.enforcement.street
	var dice := RandomNumberGenerator.new()
	for kind: String in (["double", "hydrant", "bus", "clean"] if not GameState.args.has("kind") else [str(GameState.args.kind)]):
		dice.seed = int(GameState.args.get("seed", "5"))
		var deal := CurbDeal.make(game.main.world, dice)
		var t := 10.0 * 60.0
		var blocks: Array = deal.places(kind, t)
		check(not blocks.is_empty(), "ticketed, %s: there is a block for it" % kind)
		if blocks.is_empty():
			continue
		# One with somebody close ahead of the car.
		var of := {}
		var room := 0.0
		for i in 60:
			deal = CurbDeal.make(game.main.world, dice)
			var k: Vector2i = blocks[dice.randi() % blocks.size()]
			of = deal.deal(kind, k, t)
			if of.is_empty():
				of = deal.cars[deal.cars.size() / 2]
			var ahead := deal.cars.filter(func(q: Dictionary) -> bool: return not is_same(q, of) and (q.s - of.s) * (1.0 if k.y == 0 else -1.0) > 0.0).map(func(q: Dictionary) -> float: return absf(q.s - of.s))
			room = ahead.min() if not ahead.is_empty() else 99.0
			if room < 9.0:
				break
		var e: Dictionary = game.main.world.net.edges[deal.key.x]
		var at := CurbRules.stands(e, of)
		var rows := func(without: String) -> Array:
			var l := []
			for q: Dictionary in deal.cars:
				if q.id != without:
					var w := CurbRules.stands(e, q)
					l.append([q.id, q.kind, int(q.paint), w.origin, w.basis.get_euler().y, CurbStreet.TICKET if is_same(q, of) else 0, q.plate])
			return l
		var beat := {"curbs": [deal.key], "cars": rows.call(""), "bags": []}
		check(CurbStreet.fits(beat, game.main.world), "ticketed, %s: a block that can be shown" % kind)
		street.put("9", beat)
		var gone := [0]
		var told: Array = []
		s.said = func(_to: int, _nr_: int, state: String) -> void:
			told.append(state)
			if state == "hooked":
				gone[0] += 1
				# The officer hears of it, and we hear of that, a little later.
				await get_tree().create_timer(0.4).timeout
				street.put("9", {"curbs": [deal.key], "cars": rows.call(of.id), "bags": []})
		c.open.clear()
		c.called({"at": at.origin, "way": -at.basis.z, "kind": of.kind, "paint": Vehicles.PAINT[int(of.paint)], "plate": of.plate, "why": "Blocking the street sweeper"}, [9, 7])
		check(c.open.size() == 1, "ticketed, %s: it is on the list" % kind)
		if c.open.is_empty():
			street.drop("9")
			continue
		var j: Dictionary = c.open[0]
		c.take(j)
		c.helper.turn(true)
		await c.go_to(j)
		await steps(60)
		check(c.ready_() and c.cases.size() == 1, "ticketed, %s: it is set up, %.1f m to the next car ahead" % [kind, room])
		if not c.ready_():
			c.give_up()
			street.drop("9")
			continue
		var car_ := c.cases[0].car
		check(car_.global_position.distance_to(at.origin) < 0.5 and car_.global_basis.y.y > 0.98, "ticketed, %s: it stands where it stood, %.2f m off, tilt %.2f" % [kind, car_.global_position.distance_to(at.origin), car_.global_basis.y.y])
		check(gone[0] == 1 and not street.bodies.keys().any(func(q: Array) -> bool: return q[1] == of.id), "ticketed, %s: the officer's own is gone, once" % kind)
		check(_curbed(c).is_empty(), "ticketed, %s: the truck stands in no other car: %s" % [kind, _curbed(c)])
		await _by_steps(game, "blocking")
		check(told[-1] == "done" and gone[0] == 1, "ticketed, %s: the officer hears how it went: %s" % [kind, told])
		check(street.beats["9"].cars.size() == deal.cars.size() - 1, "ticketed, %s: the others are still there" % kind)
		street.drop("9")
		if kind != "clean":
			continue
		# The city's own officer makes room: they are only there to be seen.
		s.said = func(_to: int, _nr_: int, _state: String) -> void: pass
		var plan := [[20.0, 1.5, 0.0, ""], [float(e.len) - 20.0, 1.5, 0.0, ""]]
		street.put(CurbWarden.KEY, {"curbs": [deal.key], "cars": rows.call(of.id), "bags": [], "man": {"from": game.signals.clock, "who": 5, "plan": plan}})
		c.called({"at": at.origin, "way": -at.basis.z, "kind": of.kind, "paint": Vehicles.PAINT[int(of.paint)], "plate": of.plate, "why": ""}, [9, 8])
		j = c.open[0]
		c.take(j)
		await c.go_to(j)
		await steps(60)
		check(c.ready_() and street.beats.is_empty() and not game.enforcement.warden.set_out(deal.key), "the city's officer has left the block, and keeps off it: set up %s, blocks %s" % [c.ready_(), street.beats.keys()])
		check(c.ready_() and not c.boxed_in(c.cases[0]) and c.truck.global_basis.y.y > 0.97, "and the truck stands in line with the car as ever: %s" % [[c._officers_in(c.cases[0].car.global_transform, 0.0, 20.0, 2.1).size(), c.truck.global_basis.y.y] if c.ready_() else "no scene"])
		c.give_up()
	s.said = Callable()


## The cars of an officer's block that the truck stands in.
func _curbed(c: TowTrade) -> Array:
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 0.8, 8.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	q.exclude = [c.truck.get_rid()]
	q.transform = c.truck.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 0.6))
	return c.game.get_world_3d().direct_space_state.intersect_shape(q, 8).filter(func(h: Dictionary) -> bool: return h.collider.has_meta("row")).map(func(h: Dictionary) -> String: return h.collider.get_meta("row")[0])


## The city's truck in the streets that another player runs: what it says when it cannot come, and what whoever asked makes
## of that. Nobody waits for ever, and nobody is told that a car is gone that nobody has fetched.
func _many(game: Game, told: Dictionary) -> void:
	var s := game.tow_service
	s.set_process(false)
	s._runs.clear()
	s.calls.clear()
	check(Wire.sane("tow", ["say", 7, "wait"]), "held up is a message there is")
	var heard: Array = []
	s.said = func(to: int, nr: int, state: String) -> void: heard.append([to, nr, state])
	for i in 13:
		s.heard(9, ["truck", 100 + i, told])
	check(s._runs.size() == 12 and heard == [[9, 112, "wait"]], "the thirteenth car at a time is told to wait: %d, %s" % [s._runs.size(), heard])
	s.heard(9, ["off", 100])
	s.heard(9, ["truck", 112, told])
	check(s._runs.has("9 car 112") and heard.size() == 1, "and has its place as soon as one is off the list")
	# Somebody else begins to run these streets in the middle of it.
	heard.clear()
	game.main.traffic.led = true
	s._process(0.1)
	game.main.traffic.led = false
	check(s._runs.is_empty() and heard.size() == 12 and heard.all(func(q: Array) -> bool: return q[2] == "wait"), "when somebody else runs the streets, all that wait hear of it: %d left, %s" % [s._runs.size(), heard])
	s.said = Callable()
	# The other side of it, with a truck that somebody else has sent.
	var gone := [0]
	var c := {"nr": 5, "at": told.at, "way": told.way, "kind": "sedan", "paint": Color.WHITE, "plate": "KT 4471", "why": "", "gone": func() -> void: gone[0] += 1, "state": "called", "to": 9, "t": 90.0, "ours": true}
	var ask := func() -> void:
		s._runs.clear()
		s.calls[5] = c
		c.state = "called"
		c.to = 9
	ask.call()
	s.news(5, "wait")
	s._wait(1.0)
	check(c.state == "called" and s._runs.is_empty() and gone[0] == 0, "held up: it is not asked for again at once")
	s._wait(TowService.AGAIN)
	check(s._runs.has("0 car 5"), "but in a while")
	var was := Party.who
	var on := Party.on
	Party.on = true
	Party.who = {1: {}, 9: {}}
	ask.call()
	s.news(5, "coming")
	check(c.state == "coming" and c.t == 0.0, "a truck has set out")
	s._wait(TowService.LOST - 1.0)
	check(c.state == "coming" and s._runs.is_empty(), "it has its time")
	s._wait(2.0)
	check(c.state == "called" and s._runs.has("0 car 5") and gone[0] == 0, "one that never arrives is asked for again: %s" % c.state)
	ask.call()
	c.ours = false
	s.news(5, "coming")
	s._wait(TowService.LOST * 3.0)
	check(c.state == "coming" and s._runs.is_empty(), "a player who has taken it is not hurried")
	Party.who = was
	Party.on = on
	c.ours = true
	ask.call()
	for i in TowService.HELD_UP + 1:
		s.news(5, "wait")
	check(gone[0] == 1 and s.calls.is_empty(), "and nobody waits for ever: %d" % gone[0])
	s._runs.clear()
	s.set_process(true)


## A crash an officer has in hand is left alone until the officer asks, and then the same truck comes.
func _officers(game: Game, site: SignalSite, at: Vector3, f: Vector3) -> void:
	var ev := game.crashes.stage(site, "too_close", 2, {"at": at, "way": f, "kinds": ["sedan", "sedan"]})
	check(ev.kept and ev.why.cause == "too_close" and ev.why.a.speed > ev.why.b.speed, "it is known who ran into whom")
	Engine.time_scale = 4.0
	for i in 900:
		await get_tree().physics_frame
		if ev.settled:
			break
	await steps(60)
	check(not game.tow_service.coming(ev), "nobody is sent to a crash that an officer has in hand")
	# One of them has ended up far away. The other still lies here.
	ev.wrecks[0].global_position += f * 138.0
	check(game.crashes.middle(ev).distance_to(at) < 20.0, "a car that was thrown far off does not take the scene with it, %.0f m" % game.crashes.middle(ev).distance_to(at))
	check(game.tow_service.request_tow(at) and game.tow_service.coming(ev), "until the officer asks (%d cars, %s m away)" % [ev.wrecks.size(), ev.wrecks.map(func(w: Wreck) -> float: return snappedf(w.global_position.distance_to(at), 0.1))])
	for i in 60 * 90:
		await get_tree().physics_frame
		if ev.wrecks.is_empty():
			break
	Engine.time_scale = 1.0
	check(ev.wrecks.is_empty() and ev.lifted and ev in game.crashes.events, "the cars are gone, and the officer closes the scene (%s)" % _tow_state(game, ev, at))
	game.crashes.haul(ev)
	check(ev not in game.crashes.events and game.main.traffic.closed.is_empty(), "then the street is as it was")
	# Where no truck can get into the street, the officer does not wait for ever.
	ev = game.crashes.stage(site, "too_close", 3, {"at": at, "way": f, "kinds": ["sedan", "sedan"]})
	Engine.time_scale = 4.0
	for i in 900:
		await get_tree().physics_frame
		if ev.settled:
			break
	check(game.tow_service.request_tow(at), "one more is asked for")
	for w: Wreck in ev.wrecks:
		w.global_position += Vector3(0, 0, 3000)         # no street here that is open now
	for i in 60 * 60:
		await get_tree().physics_frame
		if ev.wrecks.is_empty():
			break
	Engine.time_scale = 1.0
	check(ev.wrecks.is_empty() and ev in game.crashes.events, "with no way there for a truck, the officer can still close the scene (%s)" % _tow_state(game, ev, at))
	game.crashes.haul(ev)


## How far the city's truck has got with a crash, for when a check fails.
func _tow_state(game: Game, ev: Dictionary, at: Vector3) -> String:
	var r: Dictionary = game.tow_service._runs.get(ev.nr, {})
	var left: Array = ev.wrecks.map(func(w: Wreck) -> float: return snappedf(w.global_position.distance_to(at), 0.1))
	if r.is_empty():
		return "cars left at %s m, no truck on the list, over %s" % [left, ev.get("over", false)]
	var c: Traffic.Car = r.truck
	return "cars left at %s m, %d tries, %d aboard, done %s, %s" % [left, r.tries, r.cargo.size(), r.done, "no truck on the street" if c == null else "the truck %.0f m off at %.1f m/s, stood %.0f s" % [c.pos.distance_to(at), c.v, c.stopped]]


## The levers have keys, for whoever stands beside them.
func _keys(game: Game) -> void:
	var tr := game.tow.truck
	var p := game.player
	var was := p.global_transform
	var stiff := p.frozen
	p.frozen = false
	var press := func(action: String, down: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = Keys.of(action) as Key
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	for q: Array in TowTruck.KEYS:
		if q[1] == "":
			continue
		var u := tr.lever(q[1], q[2], 1.0)
		p.global_position = u.global_position + tr.global_basis.x * 0.8
		press.call(q[0], true)
		await get_tree().process_frame
		var held: float = tr.levers.get(q[1], 0.0)
		press.call(q[0], false)
		await get_tree().process_frame
		await get_tree().process_frame
		check(held == q[2] and tr.levers.is_empty(), "%s moves the lever while it is held" % q[0])
	p.global_position = tr.to_global(Vector3(3.0, 1.0, -9.0))
	press.call("tow_winch_in", true)
	await get_tree().process_frame
	check(tr.levers.is_empty(), "and not from far away")
	press.call("tow_winch_in", false)
	tr.reset()
	p.global_transform = was
	p.frozen = stiff
