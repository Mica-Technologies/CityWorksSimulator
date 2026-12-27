extends Node
## The sanitation crew's jobs when they do not go by the book, in the real city and with no screen: another truck in the
## middle of a round, a stop that was left out, a body that is full too soon, a load that went where it should not.
## None of them may leave a job that cannot be finished.
##   godot --headless --path game res://scenes/round_test.tscn -- --test

var bad := 0
var n := 0
var game: Game
var c: Sanitation


func ok(yes: bool, what: String) -> void:
	n += 1
	if not yes:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	GameState.trade = "sanitation"
	Saves.away = {}
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for q in main.get_children():
			if q is Game:
				game = q
	ok(game != null and game.ready_, "the city opens")
	if game and game.ready_:
		c = game.sanitation
		await game._begin_crew(c, "new")
		c.done_count = 60
		await _other_truck()
		await _left_out()
		await _full()
		await _astray()
		await _bill()
		await _hanging()
	Saves.away = null
	print("round: %d checks, %d failed" % [n, bad])
	get_tree().quit(1 if bad else 0)


func until(yes: Callable, seconds := 20.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not yes.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


func start(kind: String) -> void:
	await game.visit(c.base(), true)
	c.open.clear()
	c.take(c.make(kind))
	c.active.info.erase("breaks")
	c.active.info.erase("hot")


## Shuts the truck up as it should be at the end.
func shut() -> void:
	var k := c.truck.packer
	k.gate = 0.0
	k.eject = 0.0
	k.locked = true


## Everything in the body goes, over the floor of the station or somewhere else.
func tip(inside: bool) -> void:
	var k := c.truck.packer
	var kg := k.load_kg()
	k.kg = 0.0
	k.m3 = 0.0
	k.hopper.clear()
	c.truck.dumped.emit(kg, c.station.to_global(Vector3(0, 0, TransferStation.FRONT - 6.0) if inside else Vector3(0, 0, 400.0)))


## Over the scale: the station weighs what stands on it, and prints a ticket for what was tipped since the last time.
func weigh() -> void:
	c.truck.put(c.station.to_global(TransferStation.SCALE), c.station.global_basis.z)
	c.truck.speed = 0.0
	await until(func() -> bool: return not c.station.on_scale(), 0.3)
	ok(c.station.on_scale(), "it stands on the scale")
	ok(await until(func() -> bool: return c.station._done), "it is weighed")
	c.truck.put(c.base().at(27.0, 0.0, 60.0), Vector3.RIGHT)
	await until(func() -> bool: return not c.station._done, 3.0)


func coached() -> String:
	c.helper.step = {}                 # not what it said the last time
	c.helper.on = true
	await until(func() -> bool: return not c.helper.step.is_empty(), 3.0)
	c.helper.on = false
	return "" if c.helper.step.is_empty() else str(c.helper.step.id)


## A round is taken with a truck that cannot do it, and the right one is fetched afterward.
func _other_truck() -> void:
	c.drive_("rearhog", c.slot("rearhog"))
	await start("dumpsters")
	ok(not c.suited() and c.route != null, "dumpsters are nothing for a rear loader")
	ok(c.choose("overlord") == "" and c.suited(), "the front loader is taken in the yard")
	# Driven there, not taken there: the round has to notice the truck by itself.
	var s := c.route.next()
	await game._travel(s.address, s.at, true, func() -> Array: return [s.at - s.t * 20.0, s.t])
	ok(await until(func() -> bool: return s.up), "another truck: the dumpster stands at the first stop")
	ok(c.truck.route_node == c.route, "another truck: and what falls beside it belongs to the round")
	c.give_up()


func _left_out() -> void:
	c.drive_("rearhog", c.slot("rearhog"))
	await start("trash")
	c.skip()
	var s := c.route.stops[0]
	ok(s.missed and c.route.next().n == 2, "left out: the next stop is the second")
	# They think better of it.
	await game._travel(s.address, s.at, true, func() -> Array: return c.at_stop(s))
	await until(func() -> bool: return s.up)
	for e: Dictionary in s.elems:
		if e.want != "leave":
			e.got = e.want
	ok(await until(func() -> bool: return s.done), "left out: worked after all, it is done")
	var notes := []
	c._craft(notes)
	ok(not notes.any(func(q: Array) -> bool: return "missed" in q[1]), "left out: and nobody counts it as missed: %s" % [notes])
	ok(c.route.count("done") + c.route.count("missed") == 1, "left out: nor twice")
	c.give_up()


func _full() -> void:
	c.drive_("rearhog", c.slot("rearhog"))
	await start("trash")
	var k := c.truck.packer
	k.kg = float(k.spec.payload) * 1.25
	k.m3 = k.room()
	ok(TransferStation.title() in str(c.spot(c.active).name), "full: the way leads to the station: %s" % c.spot(c.active).name)
	var step := await coached()
	ok(step in ["in", "scale"], "full: and the walk-through goes there: %s" % step)
	await weigh()
	tip(true)
	ok(c.phase() == "station", "full: tipped, it has to be weighed again")
	await weigh()
	ok(c.phase() == "route" and not c.active.info.has("ticket"), "full: then the round goes on")
	# Nobody else has anything out.
	while not c.route.finished():
		c.skip()
	shut()
	ok(await until(c.ready_to_close, 4.0), "full: an empty truck need not go back to the station: %s" % [c.checks()])
	c.give_up()


func _astray() -> void:
	for how: String in ["on the road", "without weighing in"]:
		c.drive_("rearhog", c.slot("rearhog"))
		await start("haul")
		tip(how != "on the road")
		await weigh()
		shut()
		ok(await until(c.ready_to_close, 4.0), "tipped %s: the job can be ended: %s" % [how, c.checks()])
		ok(c.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame"), "tipped %s: and it costs something" % how)
		c.give_up()


func _bill() -> void:
	c.drive_("rearhog", c.slot("rearhog"))
	await start("trash")
	c.active.info.fire = 1.0
	c.active.info.fire_out = true
	TrashHands.of(game.player).strain = 9
	var had := c.money
	var r := c.close("")
	ok(r.bill == 350.0 and is_equal_approx(c.money, had + r.pay - r.parts - r.bill), "a fire: the bill is in the report: %s" % r.bill)
	TrashHands.of(game.player).strain = 9
	await start("trash")
	ok(TrashHands.of(game.player).strain == 0, "a sore back is over with the job it came from")
	c.give_up()


## Fire in the hopper while a cart hangs on the tipper, and the red button is pressed. The truck cannot be driven off like
## that, so the walk-through has to bring the tipper down first.
func _hanging() -> void:
	c.drive_("rearhog", c.slot("rearhog"))
	await start("trash")
	var k := c.truck.packer
	if c.truck.driver:
		c.truck.get_out()
	k.pto = true
	k.tip = 0.5
	k.press("stop")
	c.active.info.burning = true
	var step := await coached()
	ok(step == "tip_stop", "a cart in the air: first the red button comes out: %s" % step)
	c.truck.get_in(game.player)
	ok(c.truck.driver == null, "a cart in the air: nobody drives off with it")
	k.press("release")
	k.pto = false
	step = await coached()
	ok(step == "tip_pump", "a cart in the air: then the pump goes on: %s" % step)
	k.press("pto")
	ok(await until(func() -> bool: return k.tip <= 0.05, 10.0), "a cart in the air: the tipper comes down")
	step = await coached()
	ok(step == "in", "a cart in the air: and then the way leads into the cab: %s" % step)
	c.truck.get_in(game.player)
	ok(c.truck.driver == game.player, "a cart in the air: they get in")
	c.give_up()
