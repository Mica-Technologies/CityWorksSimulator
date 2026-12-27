class_name DryPlay
extends RefCounted
## Buried lines and wet hydrants played through by the walk-throughs, with the crosshair, like `power` and `water`. It needs
## the small dry town: see dry_test.gd. `dry` does the power company's kinds, `dry_water` the hydrants and the valves between
## pressure zones, and `dry_look`
## only takes pictures of a street. `--only=loop` does one kind.
##   godot --path game -- --auto=dry --map=testdry --maps=<this folder>/.tmp/dry

var t: Node
var g: Game


func _init(test: Node) -> void:
	t = test
	g = test.game


func run(part: String) -> void:
	t.ok(PowerLoops.here() and WetHydrants.here(), "this is the dry town")
	if not PowerLoops.here():
		return
	match part:
		"dry_water":
			GameState.trade = "water"
			await g.begin("practice")
			var w := WaterTest.new(t)
			for k: String in ["hydrant_hit", "hydrant_seat", "flow_test", "prv_high", "prv_low", "cross_check", "valve_frozen", "meter_box", "curb_shut", "meter_stuck"]:
				if GameState.args.get("only", k) == k:
					await w._job(k)
		"dry_look":
			await _look()
			await _open()
			await _poles()
			await _water()
			await _boxes()
			await _high()
		_:
			GameState.trade = "power"
			await g.begin("practice")
			var w := PowerTest.new(t)
			for k: String in PowerLoops.KINDS.keys() + DesertFaults.KINDS.keys() + HighLine.KINDS.keys():
				if GameState.args.get("only", k) == k:
					await w.follow(k)


## From where a person stands, what is new in the street.
func _look() -> void:
	GameState.trade = "power"
	await g.begin("practice")
	var grid := g.power.grid()
	var l: Dictionary = grid.loops[grid.loops.size() / 2]
	var f := Vector3(l.gear[0][3], 0, l.gear[0][4])
	var pad := Vector3(l.gear[0][0], l.gear[0][1], l.gear[0][2])
	var one := int(l.tx[1])
	var side := f.cross(Vector3.UP)
	var hyd := g.water.net.hydrants_near(pad, 200.0)
	hyd.sort_custom(func(a: int, b: int) -> bool: return g.water.net.hydrant_at(a).distance_to(pad) < g.water.net.hydrant_at(b).distance_to(pad))
	for q: Array in [["dry_gear", pad, f * 4.5 + side * 2.0, 0.7], ["dry_pad", grid.tx_at(one), grid.tx_front(one) * 3.2 + side * 1.2, 0.5], ["dry_street", grid.tx_at(one), grid.tx_front(one) * 9.0 - side * 24.0, 0.9],
		["dry_hydrant", g.water.net.hydrant_at(hyd[0]), Vector3(1.3, 0, 1.4), 0.45]]:
		var at: Vector3 = q[1] + q[2]
		await g.settle(at)
		at.y = g.main.world.ground(at, at.y, at.y + 3.0)
		var p := g.player
		p.global_position = at + Vector3(0, 0.05, 0)
		p.velocity = Vector3.ZERO
		await t.frames(4)
		var d: Vector3 = q[1] + Vector3(0, q[3], 0) - p.cam.global_position
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.frames(30)
		await t.pic(q[0])


## The work itself, seen from in front of the open cabinets.
func _open() -> void:
	var w := g.power
	for q: Array in [["loop", ["gear_open"], "gear_fuse", 1.7], ["loop", ["ground_in", "ground_out"], "out", 1.6], ["elbow", ["see"], "in", 1.5], ["elbow", ["ground_in"], "in", 1.5], ["pad_tx", ["hot"], "can", 1.6], ["dig_in", ["ppe"], "digger", 6.0], ["dig_in", ["splice"], "cable", 2.4], ["car_pad", ["ppe"], "car", 6.5]]:
		var j := w.make(q[0])
		w.take(j)
		await w.go_to(j)
		await t.frames(20)
		while not w.next().is_empty():
			var a := w.next()
			if a.get("part", "") != "":
				Kit.reset()
				Kit.load_up(a.part)
			w.do(a)
			if q[1].any(func(s: String) -> bool: return a.id.begins_with(s)):
				break
		var on: String = q[2] if w.things.has(q[2]) else q[2] + str(int(j.bad) - (1 if q[0] == "loop" else 0))
		var u: Usable = w.things[on]
		var out: Vector3 = u.info.out.rotated(Vector3.UP, 0.9 if q[0] == "dig_in" else 0.25)
		var at: Vector3 = u.global_position + out * float(q[3])
		at.y = g.main.world.ground(at, at.y, at.y + 1.0)
		w.helper.turn(false)
		g.player.global_position = at + Vector3(0, 0.05, 0)
		g.player.velocity = Vector3.ZERO
		await t.frames(4)
		var d := u.global_position - g.player.cam.global_position
		g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.get_tree().create_timer(4.0).timeout
		await t.pic("dry_%s_%s" % [q[0], q[2]] + ("_g" if q[1][0].begins_with("ground") else ""))
		w.give_up()
		await t.frames(10)


## A pole that burns and a balloon in the wires, from the street and from the bucket's height.
func _poles() -> void:
	var w := g.power
	for q: Array in [["pole_fire", "top"], ["balloon", "limb"]]:
		var j := w.make(q[0])
		w.take(j)
		await w.go_to(j)
		await t.frames(20)
		w.helper.turn(false)
		var u: Usable = w.things[q[1]]
		var out: Vector3 = u.info.out
		await _see("dry_%s_street" % q[0], u.global_position - Vector3(0, 11.0, 0), out * 9.0, 9.0)
		if q[0] == "pole_fire":
			var along := out.cross(Vector3.UP)
			var hour: float = g.signals.clock
			await _see("dry_pole_fire_block", u.global_position - Vector3(0, 11.0, 0), out * 5.0 + along * 80.0, 11.0)
			g.pass_time(fposmod(22.0 * 3600.0 - hour, 86400.0) / 60.0)
			await t.frames(60)
			await _see("dry_pole_fire_block_night", u.global_position - Vector3(0, 11.0, 0), out * 5.0 + along * 80.0, 11.0)
			await _see("dry_pole_fire_street_night", u.global_position - Vector3(0, 11.0, 0), out * 9.0, 9.0)
			g.pass_time(fposmod(hour - 22.0 * 3600.0, 86400.0) / 60.0)
			await t.frames(60)
		var p := g.player
		p.frozen = true
		p.global_position = u.global_position + out * 2.6 - Vector3(0, 1.6, 0)
		await t.frames(4)
		var d := u.global_position - p.cam.global_position
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.pic("dry_%s_near" % q[0])
		p.frozen = false
		w.give_up()
		await t.frames(10)


## The tank, a vault shut and open, and the pilot from above.
func _water() -> void:
	var w := g.water
	GameState.trade = "water"
	await g.begin("practice")
	var net := w.net
	var tank := Vector3(net.tower.p[0], net.tower.p[1], net.tower.p[2])
	await _see("dry_tank", tank, Vector3(34, 0, 12), 5.0)
	var j := w.make("prv_high")
	w.take(j)
	await w.go_to(j)
	await t.frames(20)
	w.helper.turn(false)
	var q: Dictionary = net.stations[j.info.prv]
	var f := Vector3(q.f[0], 0, q.f[1])
	var r := Vector3(-f.z, 0, f.x)
	await _see("dry_vault", j.info.at, f * 3.4 + r * 1.4, 0.2)
	g.truck.set_cones(true)
	ZoneValves._hatch(w)
	await _see("dry_vault_open", j.info.at, f * 2.2 + r * 0.4, 0.0)
	await _see("dry_vault_side", j.info.at, r * 4.0 + f * 1.2, 0.3)
	Kit.tool = "meter"
	ZoneValves._look(w)
	await _see("dry_vault_gauges", (w.things.prv as Node3D).global_position, f * 1.5, 0.0)
	Kit.tool = "keys"
	await _see("dry_vault_pilot", (w.things.gate_screw as Node3D).global_position, f * 1.5, 0.0)
	w.give_up()
	var s: Dictionary = net.strips[0]
	f = Vector3(s.f[0], 0, s.f[1])
	r = Vector3(-f.z, 0, f.x)
	await _see("dry_purple", Vector3(s.p[0], s.p[1], s.p[2]), f * 3.6 - r * 1.2, 0.4)
	await _see("dry_purple_near", Vector3(s.p[0], s.p[1], s.p[2]) - r * 0.6, f * 1.6, 0.6)


## The valve that sticks and the meter box, as they are found, open, and put right. And the pumps, which this town has no
## hill for, stood on the sidewalk for the picture.
func _boxes() -> void:
	var w := g.water
	for k: String in StreetBoxes.KINDS:
		var j := w.make(k)
		w.take(j)
		await w.go_to(j)
		await t.frames(20)
		w.helper.turn(false)
		g.truck.set_cones(true)
		var out: Vector3 = j.info.get("out", Vector3(0.7, 0, 0.7))
		await _see("dry_%s_found" % k, j.info.at, out * 1.5, 0.0)
		var s: Dictionary = j.info.step
		s.off = true
		StreetBoxes.again(w)
		await _see("dry_%s_open" % k, j.info.at, out * 1.2, 0.0)
		for q: String in ["sand", "bailed", "sealed"]:
			s[q] = true
		StreetBoxes.again(w)
		await _see("dry_%s_clear" % k, j.info.at, out * 1.2, 0.0)
		if k == "meter_box":
			s.boxed = true
			s.erase("off")
			StreetBoxes.again(w)
			await _see("dry_meter_box_new", j.info.at, out * 1.5, 0.0)
		w.give_up()
	var h := w.net.hydrant_at(w.net.hydrants_near(g.player.global_position, 300.0)[0])
	var m := MeshInstance3D.new()
	m.mesh = g.main.world._prefabs.get("pump_station")
	t.ok(m.mesh != null, "there is a pump house to look at")
	g.add_child(m)
	m.global_position = h + Vector3(4, 0, 0)
	await _see("dry_pump_house", m.global_position, Vector3(-2.5, 0, -5.0), 0.8)
	m.queue_free()


## The high line: over the wooden poles, on poles of its own, and where it leaves the substation. And the cabinets of the works.
func _high() -> void:
	var grid := g.power.grid()
	var seen := {}
	for i in grid.high.at.size() / 6:
		var kind := int(grid.high.at[i * 6 + 5])
		if seen.get(kind, 0) >= (2 if kind < 2 else 1):
			continue
		seen[kind] = seen.get(kind, 0) + 1
		var at := grid.high_at(i)
		var f := -at.basis.z
		var r := at.basis.x
		await _see("dry_high_%s%d" % [["wood", "steel", "yard"][kind], seen[kind]], at.origin, f * (16.0 if kind < 2 else 62.0) + r * 20.0, 10.0)
	# The string that was shot at, from the street and from the bucket, and the new one.
	GameState.trade = "power"
	await g.begin("practice")
	var w := g.power
	var j := w.make("high_line")
	w.take(j)
	await w.go_to(j)
	await t.frames(20)
	w.helper.turn(false)
	var u: Usable = w.things.string
	var out: Vector3 = u.info.out
	await _see("dry_high_line_street", j.at, out * 9.0, 14.0)
	for q: Array in [["broken", ""], ["grounded", "ground"], ["new", "hang"]]:
		while q[1] != "" and not w.did_act(q[1]) and not w.next().is_empty():
			var a := w.next()
			if a.get("part", "") != "":
				Kit.reset()
				Kit.load_up(a.part)
			w.do(a)
			if not w.did_act(a.id):
				break
		g.player.frozen = true
		g.player.global_position = u.global_position + out * 2.6 + out.cross(Vector3.UP) * 0.8 - Vector3(0, 1.7, 0)
		await t.frames(4)
		var d := u.global_position - g.player.cam.global_position
		g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.frames(20)
		await t.pic("dry_high_line_%s" % q[0])
		g.player.frozen = false
	w.give_up()
	await t.frames(10)
	for i in grid.n_tx:
		if grid.tx_kind(i) == 1 and not grid.in_loop(i) and grid.customers(i) > 1 and g.main.world.net.edges[int(grid.tx[i * PowerGrid.TX + 9])].d == "industrial":
			await _see("dry_works_cabinet", grid.tx_at(i), grid.tx_front(i) * 6.0 + grid.tx_front(i).cross(Vector3.UP) * 3.0, 0.8)
			break


## A picture of a place from beside it, standing on whatever ground is there.
func _see(name_: String, of: Vector3, from: Vector3, up: float) -> void:
	var at := of + from
	await g.settle(at)
	at.y = g.main.world.ground(at, at.y, at.y + 3.0)
	g.player.global_position = at + Vector3(0, 0.05, 0)
	g.player.velocity = Vector3.ZERO
	await t.frames(4)
	var d := of + Vector3(0, up, 0) - g.player.cam.global_position
	g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.frames(30)
	await t.pic(name_)
