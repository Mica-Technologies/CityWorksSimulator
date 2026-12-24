class_name FuelPlay
extends RefCounted
## A tank of fuel from beginning to end: the gauge at the wheel, a word that it is getting low, the station by day and
## by night, the wrong nozzle and the right one, running dry on the road, help, and the company's own pump.

var t: Node
var g: Game
var fu: Fueling


func _init(test: Node) -> void:
	t = test
	g = test.game
	fu = g.fueling


func call_() -> void:
	t.ok(not fu.on(), "a test run burns no fuel of its own")
	t.ok(g.truck.fuel == 1.0 and not g.truck.dry, "and its truck always runs")
	fu.forced = true
	GameState.fuel = Fuel.REALISTIC
	await _until(func() -> bool: return fu.truck != null, 5.0)
	t.ok(fu.on(), "it is on")
	await _wheel()
	var s := fu.nearest()
	t.ok(s != null, "there is a station")
	if s:
		await _station(s)
	await _dry()
	await _home()
	g.windows._day_done({"day": "Monday", "calls": 0, "stars": 0, "inspections": 0, "found": 0, "open": 0, "over": 0.0, "standing": 60.0, "on_call": false})
	await t.frames(5)
	await _pic("fuel_day")
	g.windows.close()
	await t.frames(5)
	GameState.fuel = Fuel.OFF
	await _until(func() -> bool: return not fu._live, 3.0)
	t.ok(not fu.view._gauge.visible and not g.truck.dry, "switched off it is all gone")


func _pic(name_: String) -> void:
	if GameState.args.has("steps"):
		printerr("  ", name_)
	if DisplayServer.get_name() != "headless":
		await t.pic(name_)


func _until(done: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await t.frames(1)
	return done.call()


## Stands before something, `out` of it, and points at it.
func _at(u: Usable, out: Vector3, what: String) -> bool:
	var at := u.global_position + out * 0.95
	at.y = g.main.world.ground(at, at.y - 2.0, at.y) + 0.2
	g.player.global_position = at
	g.player.velocity = Vector3.ZERO
	await t.frames(12)
	return await t.look(u, what)


func _wheel() -> void:
	g.truck.get_in(g.player)
	await t.frames(20)
	t.ok(fu.view._gauge.visible, "the gauge shows at the wheel")
	await _pic("fuel_gauge")
	fu.fuel.level = Fuel.LOW[2] - 0.01
	await _until(func() -> bool: return fu._said == 1, 3.0)
	t.ok(fu._said == 1 and "getting low" in Phone.inbox[0].text, "they are told: " + Phone.inbox[0].text)
	fu.fuel.level = Fuel.POOR[2] - 0.01
	await _until(func() -> bool: return fu._said == 2, 3.0)
	t.ok("nearly empty" in Phone.inbox[0].text, "and told again: " + Phone.inbox[0].text)
	await _pic("fuel_low")
	g.truck.get_out()
	await t.frames(5)


func _station(s: Premises.Place) -> void:
	fu.fuel.level = 0.3
	await g.visit(s, true)
	await _until(func() -> bool: return s.ready and not FuelStation.pumps(s).is_empty(), 30.0)
	await t.frames(30)
	var kind := fu.fuel.takes()
	var good := FuelStation.pumps(s).filter(func(q: FuelStation.Pump) -> bool: return kind in q.kinds and fu.cannot(q, kind) == "")
	t.ok(not good.is_empty(), "the truck is at a pump")
	# From the street, then close by.
	var was := g.player.global_position
	var from := s.at(float(s.d.size[0]) + 6.0, 0.0, float(s.d.size[1]) + 3.0)
	from.y = g.main.world.ground(from, from.y - 4.0, from.y + 4.0) + 0.1
	g.player.global_position = from
	var to := s.at(20.0, 0.0, 24.0) - from
	g.player.face(atan2(-to.x, -to.z))
	for x: FuelGuests in FuelGuests.all:
		if x.place == s and await _until(func() -> bool: return x.lane != -1, 5.0):
			for i in 10:
				if x.list.size() < 2:
					x._seed(4.0)
	await t.frames(40)
	await _pic("fuel_station")
	# The price sign, from the sidewalk on the other side of the driveway.
	from = s.at(8.5, 0.0, 47.0)
	from.y = g.main.world.ground(from, from.y - 4.0, from.y + 4.0) + 0.1
	g.player.global_position = from
	to = s.at(1.9, 0.0, 41.8) - from
	g.player.face(atan2(-to.x, -to.z), 0.28)
	await t.frames(20)
	await _pic("fuel_sign")
	var clock: float = g.signals.clock
	g.player.global_position = s.at(37.0, 0.3, 41.0)
	to = s.at(20.0, 0.0, 27.0) - g.player.global_position
	g.player.face(atan2(-to.x, -to.z), 0.08)
	await t.frames(20)
	await _pic("fuel_canopy")
	g.signals.clock = 21.5 * 3600.0
	await t.frames(60)
	await _pic("fuel_station_night")
	g.signals.clock = clock
	await t.frames(30)
	g.player.global_position = was
	if good.is_empty():
		return
	var q: FuelStation.Pump = good[0]
	if await _at(q.uses[kind], q.out, "the nozzle"):
		await _pic("fuel_pump")
		g.player.use()
		await t.frames(20)
	t.ok(not fu.nozzle.is_empty(), "the nozzle is in the hand")
	await _pic("fuel_nozzle")
	var side := g.truck.global_basis.x * fu.fuel.side()
	# The filler on its truck, from a few steps back.
	var off := fu.filler.global_position + side * 2.3 + g.truck.global_basis.z * 1.2
	off.y = g.main.world.ground(off, off.y - 2.0, off.y) + 0.1
	g.player.global_position = off
	await t.frames(12)
	var d := fu.filler.global_position - g.player.cam.global_position
	g.player.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.frames(5)
	await _pic("fuel_side")
	if await _at(fu.filler, side, "the filler"):
		g.player.use()
	await _until(func() -> bool: return float(fu.nozzle.get("gal", 0.0)) > 3.0, 8.0)
	t.ok(float(fu.nozzle.get("gal", 0.0)) > 3.0, "the pump runs")
	await _pic("fuel_running")
	var money: float = g.work.money
	fu.hang_up()
	t.ok(g.work.money < money, "and it is paid")
	fu.fill_now(q, kind)
	t.ok(fu.fuel.level == 1.0, "filled at once")
	fu.fuel.level = 0.5
	if kind != "electric":
		fu.fill_now(q, "gas" if kind == "diesel" else "diesel")
		await t.frames(10)
		await _pic("fuel_wrong")
		t.ok(fu.needs_help() and await fu.call_for_help(), "the wrong one is pumped out again")
	g.devices._take(true)
	g.devices.phone.raise("Fuel")
	await t.frames(30)
	await _pic("fuel_phone")
	g.devices.phone.show_app("Map")
	await t.frames(30)
	await _pic("fuel_map")
	g.devices.phone.put_away()
	await t.frames(20)


func _dry() -> void:
	var tr := g.truck
	tr.get_in(g.player)
	tr.speed = 9.0
	fu.fuel.level = 0.0
	await _until(func() -> bool: return tr.dry, 3.0)
	t.ok(tr.dry, "empty: the engine stops")
	await _until(func() -> bool: return absf(tr.speed) < 0.4, 20.0)
	await _pic("fuel_dry")
	tr.speed = 0.0
	fu.call_for_help()
	await t.frames(20)
	await _pic("fuel_help")
	await _until(func() -> bool: return not fu.waiting, 30.0)
	t.ok(not tr.dry and fu.fuel.level >= Fuel.CANS - 0.01, "help came, and it runs again")
	tr.get_out()
	await t.frames(5)


func _home() -> void:
	var b := fu.home()
	if b == null or not FuelStation.at_plan(b):
		return
	await g.visit(b, false)
	await _until(func() -> bool: return b.ready and not FuelStation.pumps(b).is_empty(), 30.0)
	var l := FuelStation.pumps(b)
	t.ok(l.size() == 1, "the company has a pump of its own")
	if not l.is_empty() and await _at(l[0].uses[fu.fuel.takes()], l[0].out, "the company's pump"):
		await _pic("fuel_home")
