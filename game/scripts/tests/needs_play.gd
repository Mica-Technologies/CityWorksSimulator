class_name NeedsPlay
extends RefCounted
## Food, drink and rest over part of a day: lunch packed at the shop, work until thirsty, a drink, a corner store on
## foot, a coffee, and a break in the truck.

var t: Node
var g: Game
var up: Upkeep


func _init(test: Node) -> void:
	t = test
	g = test.game
	up = g.upkeep


func call_() -> void:
	t.ok(not up.on(), "a test run has no needs of its own")
	t.ok(g.player.pep == 1.0 and g.player.toil == 1.0, "and nothing slows it")
	up.forced = true
	GameState.needs = Needs.REALISTIC
	await t.frames(5)
	var n := up.needs
	t.ok(up.on() and n.water > 80.0, "it is on")
	await _shop()
	await _thirst()
	await _store()
	await _break()
	await _table()
	GameState.needs = Needs.OFF
	await t.frames(5)
	t.ok(g.player.pep == 1.0 and g.player.toil == 1.0 and not up.view._row.visible, "switched off it is all gone")


## There is nothing to see without a window.
func _pic(name_: String) -> void:
	if GameState.args.has("steps"):
		printerr("  ", name_)
	if DisplayServer.get_name() != "headless":
		await t.pic(name_)


## Stands in front of something in a building, on the side it is used from, and points at it.
func _at(u: Usable, side: Vector3, what: String) -> bool:
	if u == null:
		t.ok(false, "there is no " + what)
		return false
	var s: Vector3 = (u.get_child(0) as CollisionShape3D).shape.size
	g.player.global_position = Vector3(u.global_position.x, u.global_position.y - s.y / 2.0 + 0.06, u.global_position.z) + side * (absf(s.dot(side)) / 2.0 + 0.6)
	g.player.velocity = Vector3.ZERO
	await t.frames(8)
	return await t.look(u, what)


func _of(p: Premises.Place, model: String) -> Usable:
	for u in up._things:
		if is_instance_valid(u) and p.root.is_ancestor_of(u) and u.get_meta("model") == model:
			return u
	return null


static func _side(p: Premises.Place, model: String) -> Vector3:
	for q: Dictionary in p.map.props:
		if q.get("model", "") == model:
			return {"n": Vector3.FORWARD, "s": Vector3.BACK, "e": Vector3.RIGHT, "w": Vector3.LEFT}[q.face]
	return Vector3.BACK


func _until(done: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await t.frames(1)
	return done.call()


func _shop() -> void:
	var b := up.home()
	await g.visit(b, false)
	await _until(func() -> bool: return b.ready and _of(b, "fridge") != null, 30.0)
	if await _at(_of(b, "fridge"), _side(b, "fridge"), "the fridge at the shop"):
		await _pic("needs_fridge")
		g.player.use()
		await t.frames(3)
	t.ok(up.needs.packed and up.needs.cooler.any(func(q: Dictionary) -> bool: return q.type == "lunch"), "lunch is packed")
	if await _at(_of(b, "kitchenette"), _side(b, "kitchenette"), "the sink at the shop"):
		_of(b, "kitchenette").second.call()
		await t.frames(3)
		t.ok(up.needs.cooler.any(func(q: Dictionary) -> bool: return q.type == "thermos" and q.left == 3), "the thermos is full")


func _thirst() -> void:
	var n := up.needs
	var was := n.water
	g.pass_time(60.0)
	await t.frames(5)
	t.ok(n.water < was - 3.0, "an hour goes by and they are thirstier (%.0f, then %.0f)" % [was, n.water])
	n.water = Needs.LOW - 1.0
	await _until(func() -> bool: return int(up._said.water) == 1, 3.0)
	t.ok(int(up._said.water) == 1 and "thirsty" in Phone.inbox[0].text, "they are told: " + Phone.inbox[0].text)
	n.water = 3.0
	await t.frames(10)
	t.ok(g.player.pep < 0.8 and g.player.toil > 1.3, "parched, it shows")
	await _pic("needs_parched")
	# Beside the truck, with the key and nothing else.
	var truck := g.truck
	g.player.global_position = truck.to_global(Vector3(up._box.position.x * 2.1, 0.4, up._box.position.z))
	await t.frames(20)
	if await t.look(up._box, "the cooler in the truck"):
		await _pic("needs_cooler")
	await t.key(KEY_X)
	t.ok(up.eating.get("type", "") == "bottle", "the key takes the water bottle")
	await t.frames(50)
	await _pic("needs_drink")
	await _until(func() -> bool: return up.eating.is_empty(), 6.0)
	t.ok(n.water > 25.0, "and it helps (%.0f)" % n.water)
	truck.speed = 0.0
	g.player.truck = truck
	truck.speed = 10.0
	t.ok(up.blocked() != "", "not while driving")
	truck.speed = 0.0
	g.player.truck = null
	up.open("")
	await t.frames(5)
	await _pic("needs_page")
	g.windows.close()
	await t.frames(5)


func _store() -> void:
	var s := up.nearest()
	t.ok(s != null, "there is a store")
	if s == null:
		return
	await g.visit(s, true)
	await _until(func() -> bool: return s.ready and _of(s, "checkout") != null, 30.0)
	var look := s.at(s.d.size[0] / 2.0, 0.0, 12.0) - g.player.global_position
	g.player.face(atan2(-look.x, -look.z), 0.1)
	await _pic("needs_store")
	if await _at(_of(s, "cooler"), _side(s, "cooler"), "the cold drinks"):
		await _pic("needs_drinks")
	if await _at(_of(s, "checkout"), _side(s, "checkout"), "the counter"):
		await _pic("needs_counter")
		g.player.use()
		await t.frames(5)
	t.ok(g.windows.open_ == "food" and up.shelf == "till", "the counter sells")
	await _pic("needs_buy")
	var n := up.needs
	var had := n.wallet
	n.energy = 40.0
	t.ok(up.buy("coffee", true), "a coffee")
	t.ok(is_equal_approx(n.wallet, had - 2.5), "is paid for")
	await _until(func() -> bool: return up.eating.is_empty(), 7.0)
	t.ok(n.energy > 60.0, "and wakes them up (%.0f)" % n.energy)
	t.ok(up.buy("sandwich", false), "a sandwich to take along")
	g.devices.phone.show_app("Map")
	await t.frames(5)
	g.devices.phone.show_app("You")
	await t.frames(5)


func _break() -> void:
	var n := up.needs
	g.player.global_position = g.truck.to_global(Vector3(up._box.position.x * 2.1, 0.4, up._box.position.z))
	await t.frames(20)
	n.energy = 30.0
	n.food = 20.0
	var c: float = g.signals.clock
	var m: float = g.work.minutes
	t.ok(up.no_break() == "", "a break can be had at the truck")
	await up.take_break(30, "lunch")
	t.ok(absf(g.signals.clock - c - 1800.0) < 30.0, "half an hour went by (%.0f s)" % (g.signals.clock - c))
	t.ok(absf(float(g.work.minutes) - m) < 0.2, "and not on the job's time")
	t.ok(n.energy > 65.0 and n.food > 60.0, "rested and fed")
	t.ok(n.lunch_taken() and not g.player.frozen, "and back to work: " + n.summary())
	g.windows._day_done({"day": "Monday", "calls": 0, "stars": 0, "inspections": 0, "found": 0, "open": 0, "over": 0.0, "standing": 60.0, "on_call": false})
	await t.frames(5)
	await _pic("needs_day")
	t.ok(n.paid, "the day is paid")
	g.windows.close()


func _table() -> void:
	var r: Premises.Place = g.main.premises.find("restaurant")
	await g.visit(r, true)
	await _until(func() -> bool: return r.ready and _of(r, "host_stand") != null, 30.0)
	g.signals.clock = 12.0 * 3600.0
	await t.frames(5)
	up.needs.food = 10.0
	await up.sit_down(r)
	t.ok(up.needs.food > 80.0, "a proper lunch")
