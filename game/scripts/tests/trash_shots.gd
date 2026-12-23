extends Node3D
## Pictures of the sanitation trucks and what they do, in a plain yard: --gear --studio=<part>,<part>.

var cam := Camera3D.new()


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	var sky := SkyDome.new()
	Mats.setup()
	add_child(sky)
	sky.hour = float(GameState.args.get("hour", "15.0"))
	sky.settle()
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 120)
	g.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.105, 0.105, 0.11)
	m.roughness = 0.93
	g.material_override = m
	add_child(g)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	sb.add_child(cs)
	add_child(sb)
	cam.near = 0.03
	cam.attributes = sky.lens
	add_child(cam)
	cam.current = true
	for part: String in String(GameState.args.get("studio", "trucks")).split(","):
		await call("_" + part)
	get_tree().quit()


func shoot(name_: String, from: Vector3, to: Vector3, fov := 40.0, wait := 40) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	for i in wait:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/t_%s.jpg" % name_, 0.92)


func _trucks() -> void:
	for k: String in TrashModels.KINDS:
		var r := TrashRig.make(k)
		add_child(r)
		await shoot(k + "_f", Vector3(-6.6, 2.6, -10.0), Vector3(0, 1.45, -0.6), 42.0)
		await shoot(k + "_b", Vector3(6.0, 2.7, 10.2), Vector3(0, 1.45, 0.8), 42.0)
		r.queue_free()
		await get_tree().process_frame


func _road() -> void:
	GameState.player = Player.new()
	var r := RoadTruck.make()
	add_child(r)
	r.set_physics_process(false)
	r.mode = "caution"
	r.hot = true
	await shoot("road_f", Vector3(-6.2, 2.6, -8.6), Vector3(0, 1.45, -0.4), 42.0)
	await shoot("road_b", Vector3(5.4, 2.8, 8.2), Vector3(0, 1.45, 0.6), 42.0)
	await shoot("road_side", Vector3(4.6, 2.2, 0.4), Vector3(0.8, 1.7, 0.4), 50.0)
	await shoot("road_deck", Vector3(-4.2, 2.7, 0.9), Vector3(-0.2, 1.45, 0.5), 50.0)
	r.queue_free()
	var x := -2.6
	for k: String in ["striper", "saw", "plate", "shovel_full", "blower", "tack", "sealer", "gun", "wire", "driver", "template"]:
		var mi := MeshInstance3D.new()
		mi.mesh = RoadModels.tool(k)
		mi.position = Vector3(x, 0.02 if k in ["striper", "saw", "plate"] else 0.5, 0)
		mi.rotation.y = -0.6
		add_child(mi)
		x += 1.0 if k in ["striper", "saw", "plate"] else 0.45
	await shoot("road_tools", Vector3(0.2, 1.7, 4.6), Vector3(0.2, 0.45, 0), 60.0)
	var a := WorkZone.sign_("ahead")
	add_child(a)
	a.position = Vector3(-1.2, 0, -4)
	a.rotation.y = PI
	var c := WorkZone.cone()
	add_child(c)
	c.position = Vector3(0, 0, -4)
	var w := RoadSign.wreck()
	add_child(w)
	w.position = Vector3(1.5, 0, -3)
	var f := RoadSign.face()
	add_child(f)
	f.position = Vector3(1.0, 0.8, -4.5)
	f.rotation.y = PI
	await shoot("road_signs", Vector3(0.2, 1.6, -0.6), Vector3(0.2, 0.7, -4), 60.0)


func _items() -> void:
	var x := -4.2
	var z := 0.0
	var n := 0
	for k: String in TrashItem.KINDS:
		var i := TrashItem.make(k, n)
		add_child(i)
		x += i.size.x / 2.0 + 0.15
		i.position = Vector3(x, i.size.y / 2.0 + 0.01, z)
		i.rotation.y = 0.35
		x += i.size.x / 2.0 + 0.15
		if x > 3.4:
			x = -4.2
			z -= 1.7
		n += 1
	for i in 4:
		var c := TrashCart.make("96" if i < 3 else "64", "trash" if i != 1 else "recycling", [["bag", 9.0], ["bag_white", 5.0], ["bag", 8.0]] if i == 2 else [["bag", 9.0]], 412 + i)
		if i == 2:
			c.things.append_array([["bag", 9.0], ["bag", 9.0]])
			c.overfull = true
		add_child(c)
		c.position = Vector3(-4.0 + i * 1.0, 0, 1.5)
		c.rotation.y = PI + 0.4
		if i == 3:
			c.open(true)
		if i == 1:
			c.tag()
	await shoot("items", Vector3(0, 3.0, 7.0), Vector3(-0.4, 0.4, -1.2), 48.0, 90)
	await shoot("carts", Vector3(-3.4, 1.5, 4.6), Vector3(-2.6, 0.55, 1.4), 40.0, 20)
	await shoot("items_b", Vector3(-0.5, 1.7, 2.6), Vector3(-0.5, 0.3, -1.0), 60.0, 20)


func _truck(k: String, at := Vector3.ZERO) -> TrashTruck:
	var t := TrashTruck.make(k, 3)
	add_child(t)
	t.put(at, Vector3.FORWARD)
	t.packer.press("pto")
	return t


## Throws things into the back and runs the plates, with a picture of each move.
func _pack() -> void:
	await _crushing("pack", ["dresser", "bag", "bag_white", "bag", "chair", "carton", "bottles", "bag"])


func _bulky() -> void:
	await _crushing("bulky", ["sofa", "fridge", "bag_white", "tyre", "wood", "bag"])


func _crushing(name_: String, list: Array) -> void:
	var t := _truck("rearhog")
	var z: float = t.rig.q.sill.x
	var from := Vector3(1.2, 2.25, z + 2.3)
	var to := Vector3(0, 1.35, z - 0.8)
	var n := 0
	for k: String in list:
		var i := TrashItem.make(k, n)
		add_child(i)
		i.global_position = Vector3(-0.7 + 0.45 * (n % 4), 1.0, z + 1.0)
		t.toss(i)
		n += 1
		for f in 45:
			await get_tree().physics_frame
	for f in 60:
		await get_tree().physics_frame
	await shoot(name_ + "0", from, to, 55.0, 10)
	print(name_, " in the hopper: ", t.packer.hopper.size(), " of ", list.size())
	t.packer.press("pack")
	var step := 0
	for w: Array in [["slide", 0.55, 1], ["slide", 0.95, 1], ["sweep", 0.62, 2], ["sweep", 0.30, 2], ["slide", 0.80, 3], ["slide", 0.35, 3]]:
		var up: bool = w[2] == 1
		for f in 1200:
			var v: float = t.packer.get(w[0])
			if t.packer.step == w[2] and (v >= w[1] if up else v <= w[1]):
				break
			await get_tree().physics_frame
		step += 1
		await shoot(name_ + str(step), from, to, 55.0, 1)
	for f in 900:
		if t.packer.cycle == "":
			break
		await get_tree().physics_frame
	print("load ", t.packer.kg, " kg, cycle ", t.packer.last_cycle, "  left in the hopper ", t.packer.hopper.map(func(q: Dictionary) -> String: return q.kind))
	await shoot(name_ + "7", from, to, 55.0, 1)
	_clear()
	await get_tree().process_frame


func _clear() -> void:
	for c in get_children():
		if c is TrashItem or c is TrashTruck or c is TrashCart or c is TrashDumpster or c.is_in_group("trash_piles"):
			c.queue_free()


func run(t: TrashTruck, lever: String, way: float, to: float) -> void:
	var no := t.packer.hold(lever, way)
	if no != "":
		print(lever, ": ", no)
	for f in 3000:
		var v: float = t.packer.get(lever)
		if (v >= to if way > 0.0 else v <= to):
			break
		await get_tree().physics_frame
	t.packer.hold(lever, 0.0)


## The arm takes a cart from the kerb.
func _arm() -> void:
	var t := _truck("sidekick")
	t.packer.press("throttle")
	var c := TrashCart.make("96", "trash", [["bag", 9.0], ["bag_white", 5.0], ["bag", 8.0]], 512)
	add_child(c)
	c.global_position = Vector3(3.15, 0.02, -1.65)
	c.rotation.y = PI / 2.0
	for f in 30:
		await get_tree().physics_frame
	var from := Vector3(5.6, 2.5, -7.0)
	var to := Vector3(1.4, 1.7, -1.3)
	var out := (3.15 - 1.20 - 0.48) / 2.4
	await run(t, "out", 1.0, out)
	await shoot("arm0", from, to, 50.0, 1)
	await run(t, "grip", 1.0, 0.98)
	print("arm has it: ", t.cart != null)
	await run(t, "out", -1.0, 0.0)
	await run(t, "up", 1.0, 0.45)
	await shoot("arm1", from, to, 50.0, 1)
	await run(t, "up", 1.0, 1.0)
	await shoot("arm2", from, to, 50.0, 8)
	for f in 100:
		await get_tree().physics_frame
	print("in the hopper: ", t.packer.hopper.size())
	await shoot("arm3", Vector3(0.6, 5.2, -5.2), Vector3(0, 1.4, -1.6), 60.0, 1)
	await run(t, "up", -1.0, 0.0)
	t.packer.press("pack")
	for f in 240:
		await get_tree().physics_frame
	await shoot("arm4", Vector3(0.6, 5.2, -5.2), Vector3(0, 1.4, -1.6), 60.0, 1)
	_clear()
	await get_tree().process_frame


## The forks take a dumpster over the cab.
func _front() -> void:
	var t := _truck("overlord", Vector3(0, 0, 0))
	t.packer.press("throttle")
	var d := TrashDumpster.make(6, [["bag", 12.0], ["bag", 12.0], ["carton", 3.0], ["wood", 18.0], ["bag_white", 6.0], ["flats", 7.0]], 1)
	add_child(d)
	var f := TrashModels.fork_shaft(t.p)
	d.global_position = Vector3(0, 0, f.x - 0.30 - 0.775)
	d.rotation.y = PI
	for i in 20:
		await get_tree().physics_frame
	var from := Vector3(-9.0, 4.2, -9.5)
	var to := Vector3(0, 2.6, -3.0)
	await shoot("front0", from, to, 50.0, 3)
	await run(t, "arms", 1.0, 0.45)
	print("on the forks: ", t.dumpster != null)
	await shoot("front1", from, to, 50.0, 1)
	await run(t, "arms", 1.0, 1.0)
	await run(t, "forks", 1.0, 1.0)
	await shoot("front2", from, to, 50.0, 1)
	for i in 120:
		await get_tree().physics_frame
	print("in the hopper: ", t.packer.hopper.size())
	await run(t, "forks", -1.0, 0.0)
	await run(t, "arms", -1.0, 0.0)
	await shoot("front3", from, to, 50.0, 1)
	_clear()
	await get_tree().process_frame


## The load goes out of the back; then a load that burns.
func _dump() -> void:
	for hot: float in [0.0, 0.75]:
		var t := _truck("rearhog")
		t.packer.kg = 6200.0
		t.packer.m3 = 10.5
		t.packer.heat = hot
		t.packer.press("key")
		t.packer.press("throttle")
		var from := Vector3(8.2, 3.0, 12.2)
		var to := Vector3(0, 1.5, 4.6)
		if hot > 0.0:
			for i in 200:
				await get_tree().physics_frame
			await shoot("hot0", from, to, 46.0, 3)
		await run(t, "gate", 1.0, 1.0)
		await shoot("dump0" if hot == 0.0 else "hot1", from, to, 46.0, 3)
		await run(t, "eject", 1.0, 0.6)
		await shoot("dump1" if hot == 0.0 else "hot2", from, to, 46.0, 3)
		await run(t, "eject", 1.0, 1.0)
		print("left ", t.packer.kg)
		_clear()
		await get_tree().process_frame


## From the seat.
func _cab() -> void:
	for k: String in ["rearhog", "sidekick", "packmule"]:
		var t := _truck(k)
		t.packer.kg = 4200.0
		t.packer.m3 = 7.0
		var pl := Player.new()
		add_child(pl)
		GameState.player = pl
		t.get_in(pl)
		for a: Array in [["", 0.0, -0.12], ["_box", 0.55 * -float(TrashModels.places(t.p).side) * -1.0, -0.75]]:
			pl.face(a[1], a[2])
			for i in 40:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/t_cab_%s%s.jpg" % [k, a[0]], 0.92)
		t.driver = null
		t.queue_free()
		pl.queue_free()
		cam.current = true
		await get_tree().process_frame


func _station() -> void:
	var s := TransferStation.build(self, {"street": "Test Street", "at": [0, 0.02, 8.5], "out": [0, -1], "level": 0.3, "low": 0.2})
	for i in 90:
		await get_tree().physics_frame
	await shoot("st0", Vector3(-27, 7.0, 19), Vector3(-2, 2.5, -20), 62.0, 20)
	var t := _truck("rearhog", Vector3(0, 0.3, 0))
	t.packer.kg = 6100.0
	t.packer.m3 = 10.4
	s.attach(t)
	s.weighed.connect(func(w: String, kg: float) -> void: print("weighed ", w, " ", kg))
	s.ticket.connect(func(q: Dictionary) -> void: print("ticket ", q))
	var stand := func(what: String) -> void:
		var q := s.place(what)
		t.put(q.origin, -q.basis.z)
	stand.call("scale")
	for i in 140:
		await get_tree().physics_frame
	await shoot("st1", Vector3(-19.5, 2.2, -1.0), Vector3(-13.5, 2.0, -14), 60.0, 3)
	stand.call("bay")
	t.packer.press("key")
	t.packer.press("throttle")
	await run(t, "gate", 1.0, 1.0)
	await run(t, "eject", 1.0, 1.0)
	await shoot("st2", Vector3(-3.5, 2.6, -36.5), Vector3(9, 1.6, -47), 70.0, 3)
	await run(t, "eject", -1.0, 0.0)
	await run(t, "gate", -1.0, 0.0)
	await shoot("st3", Vector3(-5, 3.0, -14), Vector3(8, 3.6, -40), 62.0, 3)
	stand.call("leave")
	for i in 440:
		await get_tree().physics_frame
	await shoot("st4", Vector3(1.0, 2.4, -36.5), Vector3(8, 1.6, -48), 70.0, 3)
	for i in 500:
		await get_tree().physics_frame
	await shoot("st5", Vector3(1.0, 2.4, -36.5), Vector3(8, 1.6, -50), 70.0, 3)
