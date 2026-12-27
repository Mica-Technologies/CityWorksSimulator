extends Node
## Where the truck is left for a job, in the real city and with no screen: near enough for what the trade works
## with. The bucket truck of the power company has its own list in utility_test (`--places`).
##   godot --headless --path game res://scenes/reach_test.tscn -- --test --trade=engine   (or water, cell, radio, signal)

var bad := 0
var n := 0
var game: Game


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var trade: String = GameState.args.get("trade", "engine")
	GameState.trade = trade
	Saves.away = {}
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game and game.ready_:
		await game.begin("practice")
		await call("_" + trade)
	Saves.away = null
	print("reach %s: %d checks, %d bad" % [trade, n, bad])
	get_tree().quit(1 if bad else 0)


## Hose from the engine to the door and through the building to where a fire can start.
func _engine() -> void:
	var w := game.engine
	for p: Premises.Place in game.main.premises.places:
		var j := w.make_at("room_fire", p)
		if j.is_empty():
			continue
		await game.visit(p, true)
		var t0 := Time.get_ticks_msec()
		var empty := false
		while not p.ready or not p.fire.nav_ready():
			if p.ready:
				var r: NavigationRegion3D = p.fire.get_node_or_null("Navigation")
				empty = empty or r != null and (r.navigation_mesh == null or r.navigation_mesh.get_polygon_count() == 0)
			await get_tree().process_frame
			if Time.get_ticks_msec() - t0 > 90000:
				break
		ok(not empty, "%s: its floor plan comes to the walking map whole" % p.id)
		ok(p.ready and p.fire.nav_ready(), "%s: people can walk in it (after %.1f s)" % [p.id, (Time.get_ticks_msec() - t0) / 1000.0])
		if not p.ready or not p.fire.nav_ready():
			continue
		w._park(p)
		var need := EngineCompany._to_door(w.truck.global_position, -w.truck.global_basis.z, p.door())
		var deep := w._inside(p)
		print("  %-12s %5.1f m to the door, %5.1f m inside" % [p.id, need, deep])
		ok(need + deep < EngineCompany.HOSE, "%s: the hose gets to every fire: %.0f m and %.0f m inside" % [p.id, need, deep])
		ok(w._room_at(w.truck.global_position, -w.truck.global_basis.z), "%s: there is room round the engine" % p.id)


func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _water() -> void:
	var w := game.water
	for k: String in w.kinds():
		for i in 3:
			var j := w.make(k)
			await w.go_to(j)
			var d := _flat(game.truck.global_position, w.spot(j).at)
			ok(d < 40.0, "%s at %s: the truck stands %.0f m from the work" % [k, w.spot(j).at, d])
	await _bays()
	# Watered strips stand along the big streets of some maps: the truck gets to each of them.
	for k in w.net.strips.size():
		var q: Array = w.net.strips[k].p
		var at := Vector3(q[0], q[1], q[2])
		await game.reach("strip", at, true)
		var d := _flat(game.truck.global_position, at)
		ok(d < 40.0, "strip %d at %s: the truck stands %.0f m from it" % [k, at, d])
		if d >= 40.0:
			_in_the_way(at)


## Streets with a lane of its own for right turns at their end: the truck stands on the side of the street
## where the work is, not across from it.
func _bays() -> void:
	var t: Traffic = game.main.traffic
	var net: Dictionary = game.main.world.net
	var ids := range(net.lanes.size()).filter(func(i: int) -> bool: return net.lanes[i].turn and net.lanes[i].mv == "R" and float(net.lanes[i].split) > 150.0)
	ok(not ids.is_empty() or Maps.here().get("id", "") != "merrimack", "there are lanes for right turns")
	for k in mini(ids.size(), 8):
		var bay := t.lane(ids[k * ids.size() / mini(ids.size(), 8)])
		if bay.left < 0 or bay.right >= 0:
			continue
		var l := t.lane(bay.left)
		var q: Array = Traffic.along(l.pts, l.cum, bay.starts * 0.5)
		var at: Vector3 = q[0] + (q[1] as Vector3).cross(Vector3.UP) * 6.0
		await game.reach("bay", at, true)
		var d := _flat(game.truck.global_position, at)
		ok(d < 18.0, "beside lane %d at %s: the truck stands %.0f m from the work" % [l.id, at, d])
		if d >= 18.0:
			_in_the_way(at)


## What stands at the curbs around a place.
func _in_the_way(to: Vector3) -> void:
	var t: Traffic = game.main.traffic
	var b := BoxShape3D.new()
	b.size = Vector3(2.5, 1.4, 8.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = [game.truck.get_rid()]
	for e: Array in t._near:
		var l := t.lane(e[0])
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(to, l.pts[i], l.pts[i + 1])
			if _flat(p, to) > 30.0:
				continue
			var h := ((l.pts[i + 1] - l.pts[i]) * Vector3(1, 0, 1)).normalized()
			var at := p + h.cross(Vector3.UP) * 1.5
			at.y = game.main.world.ground(at, at.y, at.y + 2.0)
			q.transform = Transform3D(Basis.looking_at(h, Vector3.UP), at + Vector3(0, 1.3, 0))
			print("    lane %s, right %d, %.0f m long, %.1f m off: %s" % [e[0], l.right, l.length, _flat(p, to), game.get_world_3d().direct_space_state.intersect_shape(q, 4).map(func(x: Dictionary) -> String: return str(x.collider.get_path()).right(60))])


func _cell() -> void:
	await _sites(game.cell.world)


func _radio() -> void:
	await _sites(game.radio.world)


func _sites(world: RadioWorld) -> void:
	for id: String in world.sites.keys() + (world.cells.keys() if world is CellWorld else []):
		await game._travel(id, world.entrance(id), true, world.parking.bind(id))
		var d := _flat(game.truck.global_position, world.entrance(id))
		print("  %-10s %.1f m" % [id, d])
		# The water tower stands back from its street.
		ok(d < 45.0, "%s: the van stands %.0f m from the way in" % [id, d])


## Every head of some signals, or of all with `--all`: the truck can be brought to where the bucket gets there.
func _signal() -> void:
	var list := game.signals.sites
	var step := 1 if GameState.args.has("all") else 7
	for i in range(3, list.size(), step):
		var s: SignalSite = list[i]
		await game.arrive(s, true)
		var v: SiteView = game.signals.views.get(s.id)
		if v == null:
			ok(false, "%s stands" % s.d.name)
			continue
		var heads := v.head_at.duplicate()
		for hi in heads.size():
			await game.bring_bucket(s.d.name, heads[hi])
			ok(game.truck.can_reach(heads[hi]), "%s: the bucket gets to head %d, %.1f m away" % [s.d.name, hi, _flat(game.truck.global_position, heads[hi])])
