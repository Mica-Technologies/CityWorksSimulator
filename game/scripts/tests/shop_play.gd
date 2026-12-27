class_name ShopPlay
extends RefCounted
## A working day of the signal technician from the desk to the street and back: the computer, the shelves, the keys,
## the test bench, the drive out, and the end of the day. Run with --auto=shop; add --devices to use the real screens.

var t: Node
var game: Game
var p: Player


func _init(test: Node) -> void:
	t = test
	game = test.game
	p = game.player


func ok(c: bool, what: String) -> void:
	t.ok(c, what)


func pic(name_: String) -> void:
	if DisplayServer.get_name() != "headless":
		await t.pic("shop_" + name_)


## Stands at a place of the plan. The crosshair is brought round by what is looked at next.
func at(x: float, z: float) -> void:
	p.global_position = game.shop_day.place().at(x, 0.05, z)
	p.velocity = Vector3.ZERO
	await t.frames(6)


func texts() -> String:
	var root: Node = game.windows.into.root if game.windows.into else game.windows
	return " | ".join(root.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return not l.is_queued_for_deletion()).map(func(l: Label) -> String: return l.text))


func press(text: String) -> void:
	var root: Node = game.windows.into.root if game.windows.into else game.windows
	var l := root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text and not b.is_queued_for_deletion() and not b.disabled)
	ok(not l.is_empty(), "there is a button: %s" % text)
	if not l.is_empty():
		l[0].pressed.emit()
	await t.frames(6)


func call_() -> void:
	var day := game.shop_day
	var c := game.career
	game.crashes.set_process(false)
	day.from_shop = true
	await game.begin("new")
	await t.frames(20)
	ok(day.on() and day.at_shop() and day.truck_in(), "the day starts at the shop, with the truck in")
	ok(c.weekday() == "Monday" and c.minute() < 423.0, "on Monday at seven")
	var here := game.truck.global_position - day.place().at(0, 0, 0)
	ok(here.z > 24.0 and here.z < 35.0 and here.x > 16.0 and absf(here.y) < 0.3, "the truck stands in a bay: %s" % here)
	ok(absf(p.global_position.y - day.place().d.origin[1]) < 0.4, "the player stands on the floor")
	ok(game.devices.at_hand() == ("phone" if game.devices.on() else "tablet"), "the hint names what Tab brings out: %s" % game.devices.at_hand())
	await pic("morning")
	# The keys come first.
	game.truck.get_in(p)
	ok(p.truck == null and day.no_keys() != "", "the truck does not start without its keys")
	await _desk()
	await _shelves()
	await _bench()
	await at(17.1, 27.05)
	await t.act(t.find(day._rack, "Truck keys"), "the key board")
	ok(day.signed and day.no_keys() == "", "the keys are in the pocket")
	# The other one of the two trucks, and back again.
	var board: Usable = t.find(day._rack, "Hook for Truck 1")
	board.second.call()
	ok(game.truck.kind == "crew" and day.truck_in() and "bucket" in Usable.say(board.second_hint), "the pickup stands in the bay")
	await pic("pickup")
	board.second.call()
	ok(game.truck.kind == "bucket" and day.signed, "and the bucket truck again")
	await pic("keys")
	await _out()
	await _home()
	day.from_shop = false
	game.jobs.practice = true


func _desk() -> void:
	await at(13.2, 33.55)
	ok(not game.devices.desks.is_empty(), "there is a computer")
	if game.devices.desks.is_empty():
		return
	await t.act(game.devices.desks[0].seat, "the computer")
	await t.frames(50)
	ok(game.windows.open_ == "tablet" and game.windows._tab == "Today", "it opens on today: %s" % game.windows._tab)
	var says := texts()
	for w: String in ["Calls", "Inspections due", "On order", game.jobs.open[0].title]:
		ok(w in says, "the page has: %s" % w)
	await pic("today")
	game.windows.close()
	await t.frames(30)


func _shelves() -> void:
	var day := game.shop_day
	var had := day.have("relay")
	Kit.stock.relay = 0
	await at(13.8, 22.7)
	await t.act(t.find(day._rack, "Shop shelves"), "the shelves")
	ok(game.windows.open_ == "shelf", "the parts room's page opens")
	await pic("shelves")
	await press("Load everything it needs")
	ok(Kit.stock.relay == Kit.PARTS.relay[2] and day.have("relay") == had - Kit.PARTS.relay[2], "the truck is filled from the shelf")
	game.windows.close()
	await t.frames(10)


func _bench() -> void:
	await at(26.3, 20.3)
	var list := game.main.premises.find(Maps.at("signals")).root.find_children("TestBench", "", true, false) as Array
	ok(list.size() == 1, "there is a bench")
	if list.is_empty():
		return
	var b: TestBench = list[0]
	for i in 60:
		if b.site:
			break
		await t.frames(2)
	ok(b.site != null and b.site.cab.healthy(), "and it runs")
	await pic("bench")
	for q: Array in [["ls2", {"G": "open"}], ["ctl", {"dead": true}]]:
		var item := {"type": b.cab.uses[q[0]].part, "new": false, "bad": q[1]}
		Kit.carried.assign([item])
		await at(26.3, 19.75)
		await t.hold(b.cab.uses[q[0]], "the bench's " + q[0])
		ok(b.yours.has(q[0]), "%s goes on test" % q[0])
		for i in 1000:
			b._step()
			if i % 100 == 0:
				await t.frames(1)
		ok(item.has("tested") and not item.tested and not b.site.cab.healthy(), "%s fails: %s" % [q[0], b.said])
		await pic("bench_" + q[0])
		await t.hold(b.cab.uses[q[0]], "the bench's " + q[0])
		ok(Kit.carried.size() == 1 and b.yours.is_empty(), "and it comes back out")
	for i in 150:
		b._step()
	ok(b.site.cab.healthy(), "the bench is well again")
	await at(24.9, 19.9)
	await t.act(t.find(b, "Bench wiring"), "the wiring switch")
	ok(b.setup_n == 1 and b.site.cab.unit_kind == "rack", "the other controller is on the bench")
	await pic("bench_rack")
	# The bad controller goes back to its maker.
	var money := game.jobs.money
	await at(13.8, 22.7)
	await t.act(t.find(game.shop_day._rack, "Shop shelves"), "the shelves")
	await press("Send for repair")
	ok(Kit.carried.is_empty() and game.jobs.money > money, "it is sent for repair")
	game.windows.close()
	await t.frames(10)


func _out() -> void:
	var truck := game.truck
	var x := truck.global_position.x - game.shop_day.place().at(0, 0, 0).x
	await at(x + 2.0, 31.2)
	await t.act(t.find(truck, "Driver's door"), "the driver's door")
	ok(p.truck == truck, "in the truck")
	var door: BayDoor = null
	for d: Node in game.shop_day.place().root.find_children("*", "", true, false):
		if d is BayDoor and absf((d as Node3D).global_position.x - truck.global_position.x) < 0.5 and (d as Node3D).global_position.z > truck.global_position.z:
			door = d
	ok(door != null, "a door is in front of it")
	if door:
		for i in 600:
			if door.open > 0.98:
				break
			await t.get_tree().physics_frame
		ok(door.open > 0.98, "it opens for the truck")
	await pic("door")
	var from := truck.global_position
	for i in 170:
		truck.drive(1.0 / 60.0, 0.6, 0.0, false)
		await t.get_tree().physics_frame
		if truck.global_position.z - from.z > 12.0:
			break
	ok(truck.global_position.z - from.z > 11.0, "and it drives out: %.1f m" % (truck.global_position.z - from.z))
	truck.speed = 0.0
	truck.get_out()
	await t.frames(10)
	await pic("apron")


func _home() -> void:
	var day := game.shop_day
	var c := game.career
	# To a call and back, without the drive.
	game.jobs.take(game.jobs.open[0])
	await game.arrive(game.jobs.active.site, true)
	await t.frames(40)
	ok(not day.truck_in() and day.no_keys() == "", "at a call")
	game.jobs.heal(game.jobs.active.site)
	game.jobs.close(game.jobs.active.kind)
	game.pass_time(maxf(0.0, Career.END - c.minute() + 1.0))
	game.windows._tab = "Office"
	game.windows.show_("tablet")
	await t.frames(5)
	await pic("office")
	game.windows.close()
	await day.come_back()
	ok(day.at_shop() and day.truck_in(), "the truck is back in")
	await t.frames(20)
	await pic("back")
	game.windows._tab = "Office"
	game.windows.show_("tablet")
	await t.frames(5)
	c.on_call = false
	await press("Clock out")
	await pic("day")
	c.on_call = false
	await game.go_home()
	ok(c.weekday() == "Tuesday" and c.minute() < 423.0 and day.at_shop() and day.truck_in() and not day.signed, "Tuesday at seven, at the desk again, the keys on their board")
