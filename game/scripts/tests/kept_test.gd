extends Node3D
## A building that is taken down when nobody is near comes back as it was, and nothing of the old one is left in memory:
##   godot --headless --path game res://scenes/kept_test.tscn -- --test
## --plan=<id> tries another building.

var fails := 0
var checks := 0
var game: Game


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while game == null or not game.ready_:
		await get_tree().process_frame
		for n in main.get_children():
			if n is Game:
				game = n
	GameState.trade = "fire"
	await game.begin("practice")
	for id: String in str(GameState.args.get("plan", "office,hotel")).split(","):
		await _one(id)
	await _held()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _up(p: Premises.Place) -> void:
	await game.visit(p, false)
	for i in 4000:
		if p.ready:
			break
		await get_tree().process_frame
	await frames(3)


## Something about everything that can be changed in a building.
func _use(p: Premises.Place) -> void:
	var s := p.system
	var f := p.fire
	var w: FireWiring = p.wiring
	var hung := p.builder.devices().filter(func(d: Device) -> bool: return d.is_system_device() and d.system != null and d.kind() in ["detector", "pull", "detectorstrobe"])
	s.log_event("SOMETHING HAPPENED")
	if hung.size() > 2:
		w.break_wire(hung[0])
		w.kill(hung[1])
		s.report_removed(hung[2])
	w.lift("NAC 2")
	w.worn = true
	w.loaded = "worn"
	for d: Device in p.builder.devices():
		if d.kind() == "valve":
			d.valve_open = false
			s.add_supervisory("valve:%d" % d.get_instance_id(), "VALVE CLOSED")
			break
	for d: Device in p.builder.devices():
		if Hands.is_extinguisher_mount(d):
			d.ext_charge = 0.4
			d.ext_pin_in = false
			break
	var u: Egress.Unit = f.egress.own()[0]
	u.lamps = [true, false]
	u.left = 0.3
	f.egress.breaker = false
	(Share._doors(p)[0] as Door).toggle()
	f.set_power(false, "a test")
	f.sim.rooms[1].soot = 0.7
	f.sim.rooms[1].cells[0].fuel = 1.0
	f.sim.rooms[1].cells[0].damp = 0.5
	f.sim.touched[1] = true
	f.sim.water_damage = 12.0
	f.sim.portals[0].burn = 0.5
	p.lamps_off = true


func _one(id: String) -> void:
	var p: Premises.Place = game.main.premises.find(id)
	await _up(p)
	check(p.ready, "%s is up" % id)
	_use(p)
	p.root.process_mode = Node.PROCESS_MODE_DISABLED
	var was := Kept.take(p)
	var people: int = p.seed
	var ghosts := {"joined": weakref(p.builder.joined), "ceilings": weakref(p.builder.ceilings), "signs": weakref(p.builder.signs), "fire": weakref(p.fire), "fire model": weakref(p.fire.sim), "crowd": weakref(p.fire.crowd), "panel": weakref(p.system)}
	var wall: MeshInstance3D = p.root.find_children("Joined*", "MeshInstance3D", true, false)[0]
	ghosts["wall"] = weakref(wall.mesh)
	wall = null
	game.main.premises.set_process(false)
	game.main.premises.take_down(p)
	check(p.builder._models.is_empty() and p.builder._materials.is_empty() and p.builder.map.is_empty(), "%s: its builder holds nothing any more" % id)
	p.builder = null
	p.fire = null
	p.system = null
	await frames(4)
	for k: String in ghosts:
		check((ghosts[k] as WeakRef).get_ref() == null, "%s: its %s is gone with it" % [id, k])
	check(var_to_str(p.kept) == var_to_str(was), "%s: what is kept is how it was left" % id)
	check(Share.plain(p.kept), "%s: and only plain values" % id)
	game.main.premises.set_process(true)
	# The same place again: the frames of the clock that pass meanwhile are not what is tried here.
	for i in 6000:
		if p.ready:
			break
		await get_tree().process_frame
	check(p.ready, "%s is up again" % id)
	p.root.process_mode = Node.PROCESS_MODE_DISABLED
	var now := Kept.take(p)
	check(p.seed == people, "%s: the same people" % id)
	for k: String in was:
		_same("%s: %s" % [id, k], was[k], now[k])
	for k: String in p.system.troubles.keys() + p.system.supervisories.keys():
		var n := str(k).get_slice(":", 1)
		check(not n.is_valid_int() or is_instance_id_valid(int(n)), "%s: %s is about a device that is there" % [id, k])
	p.fire.set_power(true)


func _same(what: String, a: Variant, b: Variant) -> void:
	if a is Dictionary and b is Dictionary:
		var keys := {}
		for k: Variant in a.keys() + b.keys():
			keys[k] = true
		for k: Variant in keys:
			if not a.has(k) or not b.has(k):
				check(false, "%s %s: only %s" % [what, k, "before" if a.has(k) else "after"])
			else:
				_same("%s %s" % [what, k], a[k], b[k])
	elif a is float and b is float:
		check(absf(a - b) < 0.6 if what.contains("power") or what.ends_with("time") else is_equal_approx(a, b), "%s: %s, and it was %s" % [what, b, a])
	else:
		check(var_to_str(a) == var_to_str(b), "%s: %s, and it was %s" % [what, str(b).left(200), str(a).left(200)])


## With a job in it a building stays, however far off the player is.
func _held() -> void:
	var p: Premises.Place = game.main.premises.find("office")
	await _up(p)
	var c: Crew = game.crews["fire"]
	var was := c.active
	c.active = {"place": p}
	check(game._in_use(p), "a building with a job in it is in use")
	var many := func() -> int: return game.main.premises.places.filter(func(q: Premises.Place) -> bool: return q.ready).size()
	game.main.premises.set_process(false)
	var stood: Vector3 = game.main.premises.focus
	game.main.premises.focus = p.at(0, 0, 0) + Vector3(-500, 0, 0)
	var had: int = many.call()
	for i in 12:
		game.main.premises._ease(1.0e6)
	check(p.ready, "over the limit it stays too, with a job in it")
	c.active = was
	game.main.premises._ease(10.0)
	check(p.ready, "and under the limit nothing is taken down early")
	for i in 12:
		game.main.premises._ease(1.0e6)
	check(not p.ready and many.call() < had, "over the limit it goes once the job is done")
	game.main.premises.focus = stood
	game.main.premises.set_process(true)
	check(not game._in_use(p), "and otherwise not")
