extends Node
## The street trades in the real city, with no screen: the things that go wrong between the parts, and what a job
## leaves behind. One trade at a time:
##   godot --headless --path game res://scenes/street_test.tscn -- --test --trade=paving   (or road, sanitation)

var bad := 0
var n := 0
var game: Game


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var trade: String = GameState.args.get("trade", "paving")
	GameState.trade = trade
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
		game.player.frozen = false
		await call("_" + trade)
		await _skip()
	print("street %s: %d checks, %d bad" % [trade, n, bad])
	get_tree().quit(1 if bad else 0)


func wait(secs: float) -> void:
	await get_tree().create_timer(secs).timeout


## Skipping the drive while the truck is still rolling leaves nobody at the wheel.
func _skip() -> void:
	var t := game.truck
	t.get_in(game.player)
	ok(game.player.truck == t, "at the wheel")
	t.speed = 9.0
	await game.reach("Somewhere", t.global_position + Vector3(150, 0, 0), true)
	ok(game.player.truck == null and t.driver == null and t.speed == 0.0, "out of the truck, and the truck stands")
	ok(game.player.global_position.distance_to(t.global_position) < 8.0, "beside it: %.0f m" % game.player.global_position.distance_to(t.global_position))


func _paving() -> void:
	var c := game.paving
	c.take(c.make("overlay"))
	await c.go_to(c.active)
	await wait(0.5)
	ok(c.lay != null and not c.rigs.is_empty(), "the machines are there")
	if c.rigs.is_empty():
		return
	game.truck.set_cones(true)
	var r: Rig = c.rigs.values()[0]
	c.get_on(r)
	await wait(0.2)
	ok(c.riding == r and not game.player.perch.is_empty(), "on the %s" % r.kind)
	game.unstick()
	await wait(0.2)
	ok(c.riding == null and game.player.perch.is_empty() and game.player.global_position.distance_to(game.truck.global_position) < 6.0, "put back by the truck, and not held on the machine")
	ok(not r.ridden and r.usable.process_mode == Node.PROCESS_MODE_INHERIT, "which can be climbed on again")
	c.get_on(r)
	await wait(0.1)
	var at := game.truck.global_position + Vector3(120, 0, 0)
	await game.reach("Somewhere", at, true)
	await wait(0.2)
	ok(game.player.perch.is_empty() and game.player.global_position.distance_to(game.truck.global_position) < 8.0, "a drive skipped from the seat of it ends by the truck")


func _road() -> void:
	pass


func _sanitation() -> void:
	pass
