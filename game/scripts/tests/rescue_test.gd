extends Node
## A vehicle that cannot get out by itself: in the real city, with no screen, it is wedged between two walls with its back
## axle down a step. The driver is told what helps, it is set down on the road, and drives away.
##   godot --headless --path game res://scenes/rescue_test.tscn -- --test --trade=power,bus

var bad := 0
var n := 0
var game: Game
var said := []


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var trades: PackedStringArray = str(GameState.args.get("trade", "power")).split(",")
	GameState.trade = trades[0]
	Saves.away = {}
	GameState.toast.connect(func(text: String, _k: String) -> void: said.append(text))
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
		for t in trades:
			GameState.trade = t
			await game.begin("practice")
			game.player.frozen = false
			await _wedged(t)
			await _refused(t)
			# The next trade brings its own.
			if t != trades[-1]:
				await _down()
		await _bike()
	Saves.away = null
	print("rescue %s: %d checks, %d bad" % [",".join(trades), n, bad])
	get_tree().quit(1 if bad else 0)


func wait(secs: float) -> void:
	for i in 3:
		await get_tree().physics_frame
	await get_tree().create_timer(secs).timeout


func _let_off(tr: Truck) -> void:
	if tr is CityBus:
		tr.sys.air = 120.0
		tr.sys.parked = false


## Two walls and a step, round where it stands.
func _pen(tr: Node3D, long: float) -> Node3D:
	var pen := StaticBody3D.new()
	pen.collision_layer = 1
	pen.collision_mask = 0
	for q: Array in [[Vector3(0, 1.5, -long - 0.6), Vector3(4, 5, 0.4)], [Vector3(0, 1.5, long + 0.6), Vector3(4, 5, 0.4)], [Vector3(0, 0.0, -long * 0.5), Vector3(4, 1.7, long)]]:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = q[1]
		cs.shape = b
		cs.position = q[0]
		pen.add_child(cs)
	game.add_child(pen)
	pen.global_transform = Transform3D(Basis(Vector3.UP, tr.global_rotation.y), tr.global_position)
	return pen


func _in_a_lane(at: Vector3, way: Vector3, off: float) -> bool:
	var t: Traffic = game.main.traffic
	for e: Array in t._near:
		var l := t.lane(e[0])
		var p: Array = Traffic.along(l.pts, l.cum, FlagZone.along(l, at))
		if Vector2(p[0].x - at.x, p[0].z - at.z).length() < off and absf(p[0].y - at.y) < 0.7 and p[1].dot(way) > 0.97:
			return true
	return false


func _clear(it: CollisionObject3D, size: Vector3) -> bool:
	var b := BoxShape3D.new()
	b.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = [it.get_rid()]
	q.transform = Transform3D(it.global_basis, it.global_position + Vector3(0, 1.35, 0))
	for own in it.find_children("*", "CollisionObject3D", true, false):
		q.exclude += [(own as CollisionObject3D).get_rid()]
	var hit := it.get_world_3d().direct_space_state.intersect_shape(q, 4)
	for h in hit:
		print("    in it: ", h.collider, " ", h.collider.get_path())
	return hit.is_empty()


func _wedged(t: String) -> void:
	var tr := game.truck
	if game.player.truck == null:
		tr.get_in(game.player)
	ok(game.player.truck == tr, "%s: at the wheel" % t)
	_let_off(tr)
	var long: float = tr.half() if tr is CityBus else tr._shape.size.z / 2.0 if tr._shape else 4.5
	var pen := _pen(tr, long)
	await wait(0.6)
	said.clear()
	game.rescue._quiet = 0.0
	var was := tr.global_position
	Input.action_press("forward")
	await wait(6.0)
	Input.action_release("forward")
	print("  %s: %s, moved %.1f m, hangs %s: %s" % [t, tr.get_script().get_global_name(), tr.global_position.distance_to(was), game.rescue.hangs(tr), said])
	ok(said.any(func(x: String) -> bool: return x.begins_with("Stuck?") and game.rescue.title() in x), "%s: the driver is told what helps: %s" % [t, said])
	await wait(1.0)
	tr.speed = 5.0
	ok(not game.rescue.go(), "%s: not while it moves" % t)
	tr.speed = 0.0
	game.windows.show_("pause")
	var there := game.windows.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == game.rescue.title())
	ok(there.size() == 1, "%s: the pause menu has it" % t)
	var from := tr.global_position
	if there.size() == 1:
		there[0].pressed.emit()
	else:
		game.windows.close()
	# At a wall it can be let go of a moment later than asked.
	await wait(0.5)
	var way := -tr.global_basis.z
	print("    set down %.0f m away, said %s" % [tr.global_position.distance_to(from), said.slice(-1)])
	ok(tr.global_position.distance_to(from) > 1.0, "%s: it is somewhere else" % t)
	ok(_in_a_lane(tr.global_position, way, 0.7), "%s: in a lane, facing along it" % t)
	ok(game.player.truck == tr and tr.driver == game.player, "%s: with the driver in the seat" % t)
	ok(absf(tr.speed) < 0.3, "%s: standing still" % t)
	ok(not game.rescue.hangs(tr), "%s: on level ground" % t)
	pen.free()
	await wait(0.2)
	ok(_clear(tr, Vector3(2.1, 1.2, long * 2.0)), "%s: nothing stands in it" % t)
	var a := tr.global_position
	_let_off(tr)
	Input.action_press("forward")
	await wait(5.0)
	Input.action_release("forward")
	var went := (tr.global_position - a).length()
	print("    drives %.0f m in 5 s" % went)
	ok(went > 7.0, "%s: it drives away: %.1f m" % [t, went])
	tr.speed = 0.0
	await wait(0.2)


## Where it would leave something or somebody behind, it says so and does nothing.
func _refused(t: String) -> void:
	var tr := game.truck
	var set_ := Callable()
	var back := Callable()
	if tr is CityBus:
		set_ = func() -> void: tr.sys.front_want = true
		back = func() -> void: tr.sys.front_want = false
	elif tr is TowTruck:
		set_ = func() -> void: tr.winch.state = "hand"
		back = func() -> void: tr.winch.state = "home"
	elif tr is VacTruck or tr is SweeperTruck:
		set_ = func() -> void: tr.tip = true
		back = func() -> void: tr.tip = false
	elif tr is TrashTruck:
		set_ = func() -> void: tr.packer.gate = 0.6
		back = func() -> void: tr.packer.gate = 0.0
	elif tr is ZoneTruck:
		set_ = func() -> void: tr.tma = true
		back = func() -> void: tr.tma = false
	else:
		return
	var at := tr.global_position
	set_.call()
	ok(game.rescue.why_not() != "", "%s: not with something out or open" % t)
	ok(not game.rescue.go() and tr.global_position.distance_to(at) < 0.5, "%s: and it stays where it is" % t)
	back.call()


func _down() -> void:
	var tr := game.truck
	tr.speed = 0.0
	if tr is CityBus:
		tr.sys.parked = true
	if game.player.truck:
		await tr.get_out()
	ok(game.player.truck == null, "out of it again")


func _bike() -> void:
	var tr := game.truck
	await _down()
	var b := game.bikes.bike
	game.bikes.leave_at(game.player.global_position + Vector3(0, 0.05, 0), -tr.global_basis.z)
	await wait(0.3)
	b.get_on(game.player)
	ok(game.player.bike == b, "on the bicycle")
	if game.player.bike == null:
		return
	ok(game.rescue.title() == "Put the bike back on the road", "it is called what it is: %s" % game.rescue.title())
	ok(game.rescue.go(), "the bicycle can be put back too")
	await wait(0.3)
	ok(game.player.bike == b and _in_a_lane(b.global_position, -b.global_basis.z, 1.5), "it stands at the side of a lane with its rider")
	b.get_off(true)
