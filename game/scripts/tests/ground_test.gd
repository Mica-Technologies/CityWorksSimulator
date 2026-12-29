extends Node3D
## What the map says of the ground, against the map itself, without a window:
##   godot --headless --path game res://scenes/ground_test.tscn -- --test [--map=... --maps=...]
## Every lane, walk and place of work is as good as a street; beside them there is open ground; and a truck drives over both.

const MPH := 0.44704

var fails := 0
var checks := 0
var world := World.new()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	Saves.away = {}
	var map: Dictionary = Maps.find(GameState.map_id)
	add_child(world)
	world.setup(map)
	var net: Dictionary = world.net
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var all := {}
	var on_lanes := 0
	var off: Array = []
	var took := 0
	var squares := 0
	var open := Vector3.INF
	for place in 12:
		var l: Dictionary = net.lanes[rng.randi() % net.lanes.size()]
		var e: Dictionary = net.edges[l.e]
		var mid: Array = TrashRoute.on(e, float(e.len) / 2.0)
		var at := Vector3(mid[0].x, 0, mid[0].y)
		await _go(at)
		for k: Vector2i in world._near:
			if not world._near[k] is Node3D:
				continue
			var f := world._file(k)
			var t0 := Time.get_ticks_usec()
			GroundKind.of(f, Vector2(k) * world.chunk - Vector2(world.half, world.half), world.chunk)
			took += Time.get_ticks_usec() - t0
			squares += 1
			for kind: int in world._near[k].get_meta("under"):
				all[kind] = all.get(kind, 0) + 1
		# Along every street here, from its middle out to near its curb.
		for q: Dictionary in net.edges:
			for s in range(4, int(q.len) - 4, 9):
				var on: Array = TrashRoute.on(q, float(s))
				var p := Vector3(on[0].x, 0, on[0].y)
				if p.distance_to(at) > 150.0:
					break
				p.y = world.ground(p)
				on_lanes += 1
				if world.under(p) != GroundKind.PAVED:
					off.append("%s at %d of %d: %s" % [q.name, s, int(q.len), GroundKind.NAMES[world.under(p)]])
		if open == Vector3.INF:
			for i in 3000:
				var p := at + Vector3(rng.randf_range(-150, 150), 0, rng.randf_range(-150, 150))
				p.y = world.ground(p)
				if range(-3, 16).all(func(n: int) -> bool: return _clear(p + Vector3(0, 0, n * -1.6)) and world.under(p + Vector3(0, 0, n * -1.6)) in [GroundKind.LAWN, GroundKind.EARTH, GroundKind.DESERT, GroundKind.SAND]):
					open = p
					break
	all.erase(GroundKind.NONE)
	var sum := 0
	for kind: int in all:
		sum += all[kind]
	var said := []
	for kind: int in all:
		said.append("%s %.0f%%" % [GroundKind.NAMES[kind], 100.0 * all[kind] / sum])
	print("  %s: %s; %.0f ms a square to work out" % [map.id, ", ".join(said), took / 1000.0 / maxi(squares, 1)])
	check(on_lanes > 200 and off.is_empty(), "the middle of every street is pavement: %d of %d are not: %s" % [off.size(), on_lanes, off.slice(0, 5)])
	check(all.size() >= 3, "and there is open ground beside them")
	check(open != Vector3.INF, "somewhere there is a stretch of it")
	if open != Vector3.INF:
		await _go(open)
		var t := Truck.new()
		t.world = world
		add_child(t)
		t.be_pickup()
		var p := Player.new()
		p.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(p)
		t.put(open, Vector3.FORWARD)
		t.driver = p
		Input.action_press("forward")
		for i in 90:
			await get_tree().physics_frame
		print("  a pickup sets off on %s at %s: %.0f mph after a second and a half, %.0f of the top speed" % [GroundKind.NAMES[world.under(t.global_position)], open.round(), t.speed / MPH, t.foot.pace * 100.0])
		check(t.foot.on and t.foot.pace < 1.0 and t.speed > 1.5, "a truck feels it, and gets on")
		Input.action_release("forward")
		t.driver = null
		t.free()
		p.free()
	Saves.away = null
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Whether there is room for a truck.
func _clear(p: Vector3) -> bool:
	p.y = world.ground(p) + 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	var s := SphereShape3D.new()
	s.radius = 1.3
	q.shape = s
	q.transform.origin = p
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _go(at: Vector3) -> void:
	world.focus = at
	for i in 4000:
		await get_tree().process_frame
		if world.settled(1):
			break
	for i in 6:
		await get_tree().physics_frame
