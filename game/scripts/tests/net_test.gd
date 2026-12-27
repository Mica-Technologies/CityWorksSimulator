class_name NetTest
extends RefCounted
## Two games on one computer, one the host and one that joins it. Each does its half and they tell each other
## by the chat what they have done and seen.

var t: Node
var g: Game
var heard: Array = []


func _init(test: Node) -> void:
	t = test
	g = test.game
	Party.said.connect(func(_w: String, text: String, kind: String) -> void:
		if kind == "chat":
			heard.append(text))


func until(what: Callable, secs := 30.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await t.get_tree().process_frame
	return false


func told(text: String, secs := 40.0) -> bool:
	return await until(func() -> bool: return text in heard, secs)


func near(kinds := ["nema_p"]) -> SignalSite:
	for s in g.signals.sites:
		if s.d.district == "urban" and s.d.cabinet.kind in kinds and s.cab.used[2] and s.fallen.is_empty():
			return s
	return g.signals.sites[0]


## The cars round the player: number -> where.
func _near_cars() -> Dictionary:
	var out := {}
	for c: Traffic.Car in g.main.traffic.cars:
		if c.pos.distance_to(g.where()) < 500.0:
			out[c.uid] = c.pos
	return out


func host() -> void:
	Party.name_ = "Alma"
	t.ok(Party.open(), "a company opens on the network")
	GameState.trade = "signal"
	await g.begin("new")
	var s := near()
	await g.arrive(s, false)
	g.jobs.money = 4321.0
	t.ok(await until(func() -> bool: return Party.who.size() == 2, 150.0), "somebody joins")
	t.ok(await until(func() -> bool: return Party.mates.size() == 1, 90.0), "they are seen in the city")
	t.ok(await told("near you", 90.0), "they have come")
	t.ok(await until(func() -> bool: return Party.followers.size() == 1), "their streets are run from here")
	Party.say("cars %d" % g.main.traffic.cars.size())
	t.ok(await told("flash on"), "they say what they did")
	t.ok(await until(func() -> bool: return s.cab.sw.police_flash, 6.0), "the switch they threw is thrown here")
	t.ok(await until(func() -> bool: return s.cab.mode == Cabinet.FLASH, 8.0), "and the signal flashes")
	var c: Cabinet3D = g.signals.cabs[s.id]
	t.ok(await until(func() -> bool: return c.open, 6.0), "the door they opened is open")
	t.ok(await until(func() -> bool: return not s.cab.ls[2].in, 6.0), "the part they pulled is out")
	Party.say("seen it")
	t.ok(await told("took one"), "they take a call")
	var n := int(heard[-1]) if heard[-1].is_valid_int() else 0
	t.ok(await until(func() -> bool: return absf(g.jobs.money - 4421.0) < 0.6, 6.0), "their pay goes into the one company's money (%.2f)" % g.jobs.money)
	t.ok(not g.jobs.open.any(func(j: Dictionary) -> bool: return j.uid == int(heard.filter(func(x: String) -> bool: return x.begins_with("uid ")).back().substr(4))), "the call they took is off the list here")
	t.ok(await told("talking"), "they talk")
	t.ok(await until(func() -> bool: return Party.radio_from != "" or Party.get_meta("radio", false), 4.0), "their voice comes by radio")
	Party.say("heard you")
	await t.pic("net_host")
	await _works_host(s)
	t.ok(await told("door open", 60.0), "they opened a door elsewhere")
	var p: Premises.Place = g.main.premises.find("headquarters")
	await g.visit(p, false)
	t.ok(await until(func() -> bool: return Share._doors(p).any(func(d: Door) -> bool: return d.is_open), 15.0), "it is open for whoever comes later")
	Party.say("bye")
	# They have to hear it and close their game first: on a busy computer that alone can take longer than any fair clock.
	t.ok(await told("goodbye", 120.0), "they say goodbye")
	# From the moment their game is gone: at once, or within the half minute it takes to notice when the goodbye is lost.
	await until(func() -> bool: return Party.who.size() == 1, 90.0)
	t.ok(Party.who.size() == 1 and Party.mates.is_empty(), "when they leave they are gone")


func join() -> void:
	Party.name_ = "Alma"
	t.ok(not Party.join("8.8.8.8"), "an address outside the network is refused")
	t.ok(await until(func() -> bool:
		if Engine.get_process_frames() % 30 == 0:
			Party.look()
		return not Party.list.is_empty(), 150.0), "the company is found on the network")
	t.ok(Party.join("127.0.0.1"), "asks to join")
	t.ok(await until(func() -> bool: return Party.joined, 20.0), "is let in: %s" % Party.trouble)
	t.ok(Party.name_ == "Alma 2", "two of one name are told apart: %s" % Party.name_)
	g.windows.show_("title")
	await t.frames(5)
	await t.pic("net_title")
	GameState.trade = "signal"
	await g.begin("continue")
	t.ok(await until(func() -> bool: return absf(g.jobs.money - 4321.0) < 0.6, 15.0), "the company's money is the host's (%.2f)" % g.jobs.money)
	# The money is in the career that comes with the welcome; the calls come with the books a moment later.
	t.ok(await until(func() -> bool: return g.jobs.open.size() >= 3, 15.0), "and so are its calls: %d" % g.jobs.open.size())
	t.ok(await until(func() -> bool: return Party.mates.size() == 1, 20.0), "the host is seen")
	var s := near()
	await g.arrive(s, false)
	Party.say("near you")
	t.ok(await until(func() -> bool: return Party.led == 1 and g.main.traffic.led and g.main.traffic.cars.size() > 3, 15.0), "the traffic is the host's")
	t.ok(await until(func() -> bool: return heard.any(func(x: String) -> bool: return x.begins_with("cars "))), "the host says how many cars it has")
	# The host runs our streets from the moment we join, so the first cars to come may still be those of the place we left.
	print("  on arrival %d cars, %d of them near" % [g.main.traffic.cars.size(), _near_cars().size()])
	t.ok(await until(func() -> bool: return _near_cars().size() > 3, 10.0), "there are cars round us: %d" % _near_cars().size())
	var a := _near_cars()
	await t.get_tree().create_timer(3.0).timeout
	var b := _near_cars()
	var stay := b.keys().filter(func(id: int) -> bool: return a.has(id))
	var moved := stay.filter(func(id: int) -> bool: return b[id].distance_to(a[id]) > 3.0).size()
	t.ok(stay.size() > a.size() / 2, "%d of the %d cars are still there" % [stay.size(), a.size()])
	t.ok(moved > 3, "%d of %d cars have driven on" % [moved, stay.size()])
	t.ok(Party.now() - Party._cars_at < 1.0, "and the news of them keeps coming")
	var m: Mate = Party.mates[1]
	g.player.face(atan2(-(m.global_position.x - g.player.global_position.x), -(m.global_position.z - g.player.global_position.z)))
	t.ok(m.global_position.distance_to(g.player.global_position) > 4.0, "they do not stand in each other")
	await t.frames(20)
	await t.pic("net_mate")
	var c: Cabinet3D = g.signals.cabs[s.id]
	c.locked = false
	c.set_open(true)
	s.cab.sw.police_flash = true
	s.cab.ls[2].in = false
	Party.touch(s)
	Party.say("flash on")
	t.ok(await told("seen it"), "the host has seen it")
	await t.get_tree().create_timer(3.0).timeout
	t.ok(s.cab.sw.police_flash and not s.cab.ls[2].in, "and it stays so here")
	s.cab.sw.police_flash = false
	s.cab.ls[2].in = true
	Party.touch(s)
	var j: Dictionary = g.jobs.open[0]
	Party.say("uid %d" % j.uid)
	g.jobs.take(j)
	g.jobs.money += 100.0
	await t.get_tree().create_timer(2.5).timeout
	t.ok(absf(g.jobs.money - 4421.0) < 0.6, "pay is counted once (%.2f)" % g.jobs.money)
	Party.say("took one")
	var tone := PackedFloat32Array()
	for i in Talk.PACKET:
		tone.append(0.5 * sin(i * 0.2))
	var back := Talk.open_up(Talk.press(tone))
	var off := 0.0
	for i in tone.size():
		off = maxf(off, absf(tone[i] - back[i]))
	t.ok(off < 0.02, "speech survives being made small (%.3f)" % off)
	Party.say("talking")
	for i in 40:
		for id: int in Party.mates:
			Party._voice.rpc_id(id, i < 20, Talk.press(tone))
		await t.get_tree().create_timer(0.04).timeout
	t.ok(await told("heard you"), "the host heard it")
	await _works_join()
	g.jobs.give_up()
	var p: Premises.Place = g.main.premises.find("headquarters")
	await g.visit(p, false)
	t.ok(await until(func() -> bool: return g.main.traffic.led and g.main.traffic.cars.size() > 3, 20.0), "away from the host the streets are still the host's, and there is traffic: %d" % g.main.traffic.cars.size())
	t.ok(await until(func() -> bool: return g.main.traffic.cars.size() > 3 and g.main.traffic.cars.all(func(c: Traffic.Car) -> bool: return c.pos.distance_to(g.where()) < 700.0), 5.0), "all of it round here")
	var d: Door = Share._doors(p)[0]
	for x: Door in Share._doors(p):
		if not x.closer and not x._self_closing:
			d = x
	if not d.is_open:
		d.toggle()
	Party._mine[p.id] = Party.now() + 2.0
	await t.get_tree().create_timer(1.5).timeout
	Party.say("door open")
	t.ok(await told("bye", 90.0), "the host came")
	Party.say("goodbye")


# ---------------------------------------------------------------- what the trades do to the city

## One of each: a lamp that is good on this map, and where the others are.
func _lamp() -> int:
	for i in g.main.world.grid.n_lights:
		if g.main.world.grid.fault[i] in [PowerGrid.OK, PowerGrid.DEAD] and Party.works._fault0[i] == PowerGrid.OK:
			return i
	return 0


func _works_host(s: SignalSite) -> void:
	var w: World = g.main.world
	var lamp := _lamp()
	var r: RadioSite = g.radio.world.net.sites[0]
	var c: RadioSite = g.cell.world.net.sites[0]
	g.water.net.turn(33, 0.0)
	g.water.net.losses[12] = 900.0
	w.grid.set_out("job", [3], [])
	w.grid.set_fault(lamp, PowerGrid.DEAD)
	r.rec.tx.coax.state = "crushed"
	c.rec.link.dirt = 13.5
	g.main.traffic.closed[17] = 42.0
	g.truck.set_cones(true)
	Party.say("broke it")
	t.ok(await told("mended it"), "they mend what is broken")
	t.ok(await until(func() -> bool: return g.water.net.opening(33) == 1.0 and g.water.net.losses.is_empty(), 6.0), "the valve they opened is open and the main is whole")
	t.ok(await until(func() -> bool: return w.grid.fault[lamp] == PowerGrid.OK, 6.0), "the lamp they changed burns")
	t.ok(await until(func() -> bool: return r.rec.tx.coax.state == r.good.tx.coax.state, 6.0), "the radio site they repaired works")
	t.ok(await until(func() -> bool: return c.rec.link.dirt == c.good.link.dirt, 6.0), "and so does the cell site")
	t.ok(await until(func() -> bool: return not g.main.traffic.closed.has(17), 6.0), "the lane they opened is open")
	w.grid.set_out("job")
	g.truck.set_cones(false)
	Party.say("mends seen")
	# An engine leaves its house, and both see the same one.
	g.main.dress.turnout.tested = true
	await g.visit(_station(), false)
	Party.say("at the station")
	t.ok(await told("send one", 60.0), "they come to the station and ask for an engine")
	t.ok(await until(func() -> bool: return g.main.dress.turnout.state != "" or g.fire.engine != null, 20.0), "it is sent from here")
	t.ok(await told("engine seen", 60.0), "and they see it")
	g.main.dress.turnout.tested = false
	g.fire.clear()
	await g.arrive(s, false)
	Party.say("back again")


func _station() -> Premises.Place:
	for p in g.main.premises.places:
		if p.d.plan == "fire_station":
			return p
	return g.main.premises.find("headquarters")


func _works_join() -> void:
	var w: World = g.main.world
	var r: RadioSite = g.radio.world.net.sites[0]
	var c: RadioSite = g.cell.world.net.sites[0]
	t.ok(await told("broke it", 60.0), "the host breaks things")
	t.ok(await until(func() -> bool: return g.water.net.opening(33) == 0.0 and g.water.net.losses.has(12), 6.0), "a valve is shut here too, and a main is broken")
	t.ok(await until(func() -> bool: return w.grid.live.count(0) > 0, 6.0), "the same houses are dark: %d" % w.grid.live.count(0))
	var lamp := w.grid.fault.duplicate()
	var at := -1
	for i in lamp.size():
		if lamp[i] == PowerGrid.DEAD and Party.works._fault0[i] == PowerGrid.OK:
			at = i
	t.ok(at >= 0, "and a street light is out")
	t.ok(r.rec.tx.coax.state == "crushed" and is_equal_approx(c.rec.link.dirt, 13.5), "a radio site and a cell site are broken")
	t.ok(g.main.traffic.closed.has(17), "a lane is closed")
	t.ok(await until(func() -> bool: return Party.works._seen.has(1) and not Party.works._seen[1].nodes.is_empty() and Party.works._seen[1].wants.is_empty(), 10.0), "their cones stand in the road")
	var shown: Array = Party.works._seen[1].nodes.values().filter(func(n: Node3D) -> bool: return n is MeshInstance3D)
	var mid := Vector3.ZERO
	for n: Node3D in shown:
		mid += n.global_position / shown.size()
	var cam := Camera3D.new()
	t.add_child(cam)
	cam.look_at_from_position(mid + (mid - Party.mates[1].place()).normalized() * 5.0 + Vector3(0, 2.6, 0), mid)
	cam.current = true
	await t.pic("net_cones")
	cam.queue_free()
	g.player.cam.current = true
	g.water.net.turn(33, 1.0)
	g.water.net.losses.erase(12)
	if at >= 0:
		w.grid.set_fault(at, PowerGrid.OK)
	r.renew("tx.coax")
	c.renew("link")
	g.main.traffic.closed.erase(17)
	Party.say("mended it")
	t.ok(await told("mends seen", 60.0), "the host has all of it")
	t.ok(await until(func() -> bool: return w.grid.live.count(0) == 0 and Party.works._seen[1].nodes.is_empty(), 8.0), "the lights are on and the cones are picked up")
	t.ok(await told("at the station", 90.0), "the host goes to the fire station")
	var p := _station()
	await g.visit(p, false)
	t.ok(await until(func() -> bool: return Party.led == 1, 10.0), "the streets there are the host's")
	g.fire.to_address(p.gate(-3.0) + Vector3(0, 0, 250))
	Party.say("send one")
	t.ok(await until(func() -> bool: return g.main.dress.turnout.state != "" or g.fire.engine != null, 30.0), "an engine leaves its house, here as there")
	await t.pic("net_engine")
	Party.say("engine seen")
	t.ok(await told("back again", 90.0), "the host goes back to work")


# ---------------------------------------------------------------- a car to be towed, from one player to the other

const TOW_PORT := 24871


## Two halves in two logs: with the time, they can be laid side by side.
func _ok(good: bool, what: String) -> void:
	print("  %s %s %s" % [Time.get_time_string_from_system(), "ok  " if good else "bad ", what])
	t.ok(good, what)


func tow_host() -> void:
	SavePlay.aside()
	Party.name_ = "Alma"
	_ok(Party.open(TOW_PORT), "a company opens on the network")
	GameState.trade = "tow"
	await g.begin("new")
	_ok(await until(func() -> bool: return Party.who.size() == 2, 150.0), "somebody joins")
	var c := g.tow
	var mine := func() -> Array: return c.open.filter(func(j: Dictionary) -> bool: return j.has("caller"))
	_ok(await until(func() -> bool: return not mine.call().is_empty(), 120.0), "their call is on the list")
	if mine.call().is_empty():
		return
	var j: Dictionary = mine.call()[0]
	_ok(j.car.plate == "KT 4471" and j.text.begins_with("Blocking the sweeper"), "with the plate and the reason: %s, %s" % [j.car.plate, j.text])
	c.take(j)
	await c.go_to(j)
	_ok(await until(func() -> bool: return c.ready_(), 30.0) and c.papers[c.cases[0]].plate == "KT 4471", "the car stands there")
	_ok(await told("gone here", 60.0), "and it is gone from the caller's street")
	c.give_up()
	Party.say("gave up")
	_ok(await until(func() -> bool: return not mine.call().is_empty(), 90.0), "another call comes")
	_ok(await until(func() -> bool: return mine.call().is_empty(), 40.0), "and goes when it has not been taken")
	_ok(await told("towed", 180.0), "somebody else has fetched it")
	# They would start over too if the company closed before their game does.
	await until(func() -> bool: return Party.who.size() == 1, 90.0)
	SavePlay.done()


func tow_join() -> void:
	SavePlay.aside()
	Party.name_ = "Bo"
	# On a port of its own, so that it does not meet another test on the same computer. The host may not be up yet.
	_ok(await until(func() -> bool:
		if not Party.on and Engine.get_process_frames() % 60 == 0:
			Party.join("127.0.0.1", TOW_PORT)
		return Party.joined, 170.0), "is let in: %s" % Party.trouble)
	GameState.trade = "sanitation"
	await g.begin("continue")
	_ok(await until(func() -> bool: return Party.first("tow", true) == 1, 30.0), "somebody here drives a tow truck")
	g.tow._rng.seed = 11
	var p := g.tow.make("bike")
	await g.reach(g.tow.spot(p).name, g.tow.spot(p).at, true)
	var e: Dictionary = g.main.world.net.edges[p.edge]
	var at := WorkZone.spot(g.main.world, e, p.s, float(p.side) * (WorkZone.find_kerb(g.main.world, e, p.s, p.side) - 1.2))
	var gone := [0]
	var what := {"kind": "suv", "paint": Vehicles.PAINT[3], "plate": "KT 4471", "why": "Blocking the sweeper", "gone": func() -> void: gone[0] += 1}
	var call_ := g.tow_service.request_car(at, WorkZone.heading(e, p.s) * float(p.side), what)
	_ok(call_.to == 1, "the call goes to them")
	_ok(await until(func() -> bool: return call_.state != "called", 90.0), "they are coming: %s" % call_.state)
	_ok(await until(func() -> bool: return gone[0] == 1, 90.0), "they have the car: %s" % call_.state)
	Party.say("gone here")
	_ok(await told("gave up", 60.0), "they give it up")
	_ok(await until(func() -> bool: return call_.state == "done", 20.0) and gone[0] == 1, "and nothing of it is left here: %s, %d" % [call_.state, gone[0]])
	call_ = g.tow_service.request_car(at, WorkZone.heading(e, p.s) * float(p.side), what)
	await t.get_tree().create_timer(8.0).timeout
	_ok(call_.state == "called", "nobody takes the next one")
	call_.t = TowService.ANSWER
	_ok(await until(func() -> bool: return call_.get("ours", false), 20.0), "the city's truck is sent for")
	# It gets longer than a player does to answer, or it would be called off on its way.
	call_.t = TowService.ANSWER
	await t.get_tree().create_timer(1.0).timeout
	_ok(call_.t > TowService.ANSWER, "and is left to get on with it")
	_ok(await until(func() -> bool: return call_.state == "done", 170.0) and gone[0] == 2, "so the truck that comes by itself does: %s, %d" % [call_.state, gone[0]])
	Party.say("towed")
	# Long enough for it to get there. Whoever leaves a company starts over at the title, and this test with it.
	await t.get_tree().create_timer(0.5).timeout
	SavePlay.done()
