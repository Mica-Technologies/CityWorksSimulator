extends Node
## Where the measuring wheel starts at a crash, in the whole city, without a window:
##   godot --headless --path game res://scenes/skid_test.tscn -- --test
## Crashes of every cause are set up and come to rest. Both cars that slid have left marks, and the ring where each began
## to skid is on the pavement, down the lane that car came by, and can be got at. `--many=` and `--seed=` try more.

var fails := 0
var checks := 0


func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	Saves.away = {}
	_go()


func _until(what: Callable, secs: float) -> bool:
	var by := Time.get_ticks_msec() + int(secs * 1000.0)
	while not what.call() and Time.get_ticks_msec() < by:
		await get_tree().physics_frame
	return what.call()


func _go() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _until(func() -> bool: return is_instance_valid(Party.game) and Party.game.ready_, 180.0)
	var g: Game = Party.game
	GameState.trade = "police"
	await g.begin("practice")
	var c: PoliceTrade = g.crews.police
	var rng := RandomNumberGenerator.new()
	rng.seed = int(GameState.args.get("seed", 1))
	var causes := ["too_close", "ran_red", "too_close", "dark"]
	for i in int(GameState.args.get("many", 8)):
		c._rng.seed = rng.randi()
		var j := c.make("crash")
		if j.has("no_place"):
			continue
		j.truth = causes[i % causes.size()]
		c.take(j)
		await c.go_to(j)
		var there := await _until(func() -> bool: return not c.event.is_empty() and c.event.settled and c.things.has("start1"), 40.0)
		var name_ := "%s, %s, crash %d" % [j.spot, j.truth, i]
		ok(there, "%s: there is a place to measure from for both cars" % name_)
		if there:
			c.hands.held = "wheel"
			await _until(func() -> bool: return (c.things.start1 as Usable).collision_layer != 0, 5.0)
			for k in 2:
				_look(g, c, k, "%s, car %d" % [name_, k])
			# With a third car in it both places can come to lie behind that one.
			var begin: Dictionary = c.active.info.begin
			begin[0] = begin[1]
			begin.erase(1)
			var apart: float = ((c._begins(1) - begin[0]) * Vector3(1, 0, 1)).length()
			ok(apart > 1.0, "%s: one ring does not lie on the other: %.1f m apart" % [name_, apart])
			c.hands.held = ""
		c.give_up()
		for n in 20:
			await get_tree().physics_frame
	print("skids: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _look(g: Game, c: PoliceTrade, k: int, name_: String) -> void:
	var u: Usable = c.things["start%d" % k]
	var at := u.global_position
	var w: Wreck = c.event.wrecks[k]
	var world: World = g.main.world
	var far := ((at - w.global_position) * Vector3(1, 0, 1)).length()
	ok(far < 45.0, "%s: the ring is near the car: %.1f m" % [name_, far])
	var went := ((w.global_position - w.began) * Vector3(1, 0, 1)).length()
	ok(went < 2.0 or not w.marks[0].is_empty() or not w.marks[1].is_empty(), "%s: its tires have left marks over %.1f m" % [name_, went])
	var first := c._first_mark(k)
	# On a hill it came down the street as well as along it, which is not to the side.
	var off := ((at - first) * Vector3(1, 0, 1)).slide((w.came * Vector3(1, 0, 1)).normalized()).length()
	ok(off < 0.3, "%s: the ring lies down the lane it came by, %.2f m to the side" % [name_, off])
	# Somebody who stands beside it looks at it, from all round.
	var sees := 0
	var by := {}
	for q in 8:
		var from := at + Vector3(1.7, 0, 0).rotated(Vector3.UP, q * PI / 4.0)
		from.y = world.ground(from, at.y - 1.0, at.y + 2.0) + 1.7
		var r := PhysicsRayQueryParameters3D.create(from, from + (at - from).normalized() * u.reach, 3 | Usable.LAYER, [g.player.get_rid()])
		var hit := world.get_world_3d().direct_space_state.intersect_ray(r)
		if not hit.is_empty() and hit.collider == u:
			sees += 1
		else:
			by["nothing" if hit.is_empty() else str(hit.collider)] = true
	ok(sees >= 4, "%s: it can be got at from %d of 8 sides: %s" % [name_, sees, by.keys()])
