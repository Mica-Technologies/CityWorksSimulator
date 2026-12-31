class_name SweepPlay
extends RefCounted
## Street sweeping, played through in the city by its own walk-through. `sweep` does a posted street, `sweep_b` picks up
## leaves with a trip to the yard between, `sweep_day` is what goes wrong, saving, cost and the pages. The truck is driven
## with the same keys a player has. --steps prints every step, --seed picks the place. Without a window it plays the same
## and takes no pictures.

const SPEED := 6.0

var t: Node
var game: Game
var p: Player
var c: SweepCrew
var kind := ""
var seen := {}
var called := false                  # for water, instead of the yard


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	c = game.sweep


func sweep() -> void:
	var y := c.truck
	t.ok(y is SweeperTruck and c.base().gap(y.global_position) < 1.0, "the sweeper stands in the yard")
	await view("sw_yard", y.to_global(Vector3(6.5, 2.6, -8.5)), y.to_global(Vector3(0, 1.3, -0.5)))
	await view("sw_yard_left", y.to_global(Vector3(-6.0, 2.2, 6.5)), y.to_global(Vector3(0, 1.3, 0.3)))
	await job("route")


func sweep_b() -> void:
	await job("leaves")


## The storm: `sweep_storm` opens drains and closes a flooded street, `sweep_small` clears a curve and soaks up a spill.
func sweep_storm() -> void:
	for k: String in ["drains", "flood"]:
		if not GameState.args.has("only") or k in str(GameState.args.only):
			await job(k)


func sweep_small() -> void:
	for k: String in ["curve", "spill"]:
		if not GameState.args.has("only") or k in str(GameState.args.only):
			await job(k)


## What there is to do when nobody sweeps, and the drains before a storm: `sweep_yard`.
func sweep_yard() -> void:
	for k: String in ["service", "pretrip", "inlets", "thaw"]:
		if k not in c.planned() and (not GameState.args.has("only") or k in str(GameState.args.only)):
			await job(k)
	# What was in view when a job ended is asked once more before the player looks again, and the next job may have begun.
	if not GameState.args.has("only"):
		c.take(c.make("service"))
		await wait(0.5)
		var u: Usable = c.yard._n.get("filter")
		t.ok(u != null and Usable.say(u.label) == "Dust filter", "the filter can be looked at")
		c.give_up()
		c.take(c.make("pretrip"))
		if is_instance_valid(u):
			t.ok(Usable.say(u.label) + Usable.say(u.hint) + Usable.say(u.second_hint) == "" and not u.act.is_valid() and not u.second.is_valid(), "it says nothing about the next job")
		c.give_up()


## The tank runs out on a street, and a water crew opens a hydrant. Then what goes wrong with that: `sweep_water`.
func sweep_water() -> void:
	c.truck.tank = 9.0
	await job("route")
	t.ok(called and c.truck.tank > 60.0, "it was filled at a hydrant: %.0f gallons left" % c.truck.tank)
	kind = "water"
	called = false
	c.take(c.make("route"))
	await c.go_to(c.active)
	var y := c.truck
	y.tank = y.cask
	t.ok(not c.hydrant.call_() and not c.hydrant.on(), "with a full tank nobody is sent")
	y.tank = 0.0
	y.push("water")
	t.ok(not y.water, "an empty tank sprays nothing")
	t.ok(c.people().size() == 1 and c.actions(c.active).any(func(a: Array) -> bool: return a[0] == "Call for a hydrant"), "it can be asked for on the phone and on the job page")
	c.people()[0][2].call()
	var by: Array = c.hydrant.stand()
	var kerb := 9.0
	for q: Vector2 in [Vector2(1.15, -4.55), Vector2(1.15, 0.0), Vector2(1.15, 3.35)]:
		var at: Vector3 = by[0] + (by[1] as Vector3).cross(Vector3.UP).normalized() * q.x - by[1] * q.y
		var o := c.hydrant._place(int(c.active.info.hydrant))
		var b := TrashRoute.beside(c.work.open().net.edges[o[0]], Vector2(at.x, at.z))
		kerb = minf(kerb, DirtField.curb_of(c.work.field.index, o[0], o[1], b[0]) - absf(b[1]))
	t.ok(kerb > 0.2, "at the hydrant no corner of the truck comes over the curb: %.2f m to spare" % kerb)
	t.ok(c.hydrant.step() == "called" and c.todo()[0] == "hydrant" and c.spot(c.active).name == c.hydrant.street(), "a crew is on the way to %s" % c.hydrant.street())
	t.ok(not c.hydrant.call_(), "and is asked for once")
	var i := c.hydrant.info()
	c.pass_(2.0)
	await c.go_fill()
	await wait(28.0)
	t.ok(c.hydrant.step() == "fitting" or c.hydrant.step() == "hook", "they come although somebody watches: %s" % c.hydrant.step())
	await wait(11.0)
	t.ok(c.hydrant.step() == "hook" and c.hydrant._n.has("rig") and c.hydrant._n.has("van") and i.flow == 0.0, "the meter and the backflow preventer are on before any water runs")
	var on: Transform3D = t.game.main.world.hydrants.place(int(c.active.info.hydrant))
	await PolicePlay.new(t).view("sw_hydrant", on * Vector3(-1.7, 1.3, -1.5), on * Vector3(0, 0.45, -0.4))
	c.hydrant._pack_up()
	c.hydrant.again()
	t.ok(["inlet", "rig", "hook"].all(func(k: String) -> bool: return is_instance_valid(c.hydrant._n.get(k))), "taken up again, the hose and the hydrant can be used at once")
	if y.driver:
		y.get_out()
	c.hydrant._at_rig()
	t.ok(not i.hose, "nothing to hook up without the hose")
	c.hydrant._take()
	t.ok(c.hydrant.held, "the hose is in the hands")
	c.hydrant._at_rig()
	t.ok(i.hose and not c.hydrant.held, "hooked up")
	await wait(1.0)
	var some: float = i.flow
	await wait(2.0)
	t.ok(some > 0.02 and some < 0.5 and i.flow > some and i.flow < 0.9, "it is opened slowly: %.2f, then %.2f" % [some, i.flow])
	await wait(6.0)
	var gal := y.tank
	t.ok(gal > 20.0 and gal < y.cask, "it fills: %.0f gallons" % gal)
	# Half full, the game is closed and opened again.
	var kept: Dictionary = JSON.parse_string(JSON.stringify(JSON.from_native(c.pack_job())))
	var back: Dictionary = JSON.to_native(kept)
	t.ok(HydrantFill.fits(back.job.info.fill) and int(back.job.info.hydrant) == int(c.active.info.hydrant) and absf(back.truck.tank - y.tank) < 0.01, "a fill half done is written down")
	y.global_position += -y.global_basis.z * 2.5
	for n in 40:
		if not i.hose:
			break
		await wait(0.1)
	t.ok(not i.hose and c.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame" and "hose" in d[1][1]), "driving off with the hose on is blamed")
	c.hydrant._take()
	y.global_position += y.global_basis.z * 2.5
	c.hydrant._at_rig()
	await wait(2.0)
	c.hydrant._at_rig()
	t.ok(i.full, "that's enough, says the driver")
	c.hydrant._at_rig()
	t.ok(c.hydrant.on(), "the hose stays on while there is pressure on it")
	await wait(7.0)
	c.hydrant._at_rig()
	t.ok(not c.hydrant.on() and not c.active.info.has("hydrant") and y.tank > gal, "closed, and the hose is off")
	y.tank = 0.0
	t.ok(c.hydrant.call_(), "another one")
	y.tank = y.cask
	for n in 40:
		if not c.hydrant.on():
			break
		await wait(0.1)
	t.ok(not c.hydrant.on(), "filled at the yard meanwhile, and the crew goes home")
	c.give_up()
	await t.frames(3)
	t.ok(c.hydrant._n.is_empty() and not c.hydrant.is_processing(), "nothing of it is left, and nothing runs")
	var got := 0
	for n in 12:
		var j := c.make("route")
		if c.hydrant.pick(j.at) >= 0:
			got += 1
	t.ok(got >= 11, "there is a hydrant to pull up to from almost anywhere: %d of 12" % got)
	c.truck.tank = c.truck.cask


## No sweeping in the rain: the list, a street that is called off, and what parking enforcement asks: `sweep_rain`.
func sweep_rain() -> void:
	kind = "rain"
	var sky: SkyDome = game.main.sky
	var ids := func() -> Array: return c.open.map(func(j: Dictionary) -> String: return j.kind)
	game._weather_t = 1.0e6
	sky.weather = SkyDome.CLEAR
	c._off_t = 0.0
	c._watch_sky(0.1)
	c.open.clear()
	c.fill()
	t.ok(c.open.size() == 3 and ids.call().all(func(k: String) -> bool: return k in SweepCrew.DRY) and c.notice() == "", "a dry day has routes and the like: %s" % [ids.call()])
	t.ok(SweepDays.sweeping(game) and SweepDays.today(game).size() > 20, "%d curbs are due" % SweepDays.today(game).size())
	var times := [0]
	var count := func(text: String, _k := "") -> void: times[0] += int(text.begins_with("Sweeping is off"))
	GameState.toast.connect(count)
	for w: int in [SkyDome.RAIN, SkyDome.STORM]:
		sky.weather = w
		c._off_t = 0.0
		c._watch_sky(0.1)
		t.ok(c.open.size() >= 2 and ids.call().all(func(k: String) -> bool: return k in SweepCrew.WET + YardWork.KINDS), "%s: other work: %s" % [SkyDome.NAMES[w], ids.call()])
		t.ok("no route" in c.notice() and not SweepDays.sweeping(game) and SweepDays.today(game).is_empty(), "the list says why: %s" % c.notice())
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await t.frames(6)
	t.ok(game.windows.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return c.notice() in l.text), "on the page")
	GameState.toast.disconnect(count)
	t.ok(times[0] == 1 and not game.hud._toasts.get_children().any(func(q: Node) -> bool: return (q.get_child(0) as Label).text.begins_with("Sweeping is ")), "it is said once, although the rain turns into a storm, and doesn't lie over the page: %d" % times[0])
	await pic("sw_rain_jobs")
	game.windows.close()
	# In snow there is only the yard. The forecast brings it, with nobody plowing.
	sky.weather = SkyDome.CLEAR
	var rolls := 0
	while not game.winter.on and rolls < 200:
		rolls += 1
		game._weather_t = -1.0
		await t.frames(1)
	t.ok(game.winter.on and game.winter.from_sky and game.snow.active.is_empty(), "the forecast has snow in it, after %d changes of the weather" % rolls)
	await t.frames(4)
	t.ok(sky.snowing > 0.0 and game._weather_t > 1000.0, "it snows, and that has its end: %.0f s" % game._weather_t)
	game.winter.pass_(20.0 * 3600.0)
	t.ok(game.winter.field.fell < 15.0, "a night of it does not bury the city: %.1f inches" % game.winter.field.fell)
	c._off_t = 0.0
	c._watch_sky(0.1)
	t.ok(SweepDays.off(game) == "snow" and c.open.size() >= 1 and ids.call().all(func(k: String) -> bool: return k in YardWork.KINDS), "in snow the sweeper stays in the yard: %s" % [ids.call()])
	game._weather_t = -1.0
	await t.frames(2)
	t.ok(not game.winter.on and SweepDays.off(game) == "", "and with the next change it is over")
	game._weather_t = 1.0e6
	c._off_t = 0.0
	c._watch_sky(0.1)
	t.ok("thaw" in ids.call(), "then the sand has to come up: %s" % [ids.call()])
	game.winter.come()
	game.winter.hear([])
	t.ok(game.winter.from_sky, "the forecast's snow stays while nobody plows")
	game.winter.hear([3.0, 0.0, 20.0, 6.0, 0.0, 6.0])
	t.ok(game.winter.heard and not game.winter.from_sky and game.winter.fall == 3.0, "somebody else's storm takes its place")
	game.winter.hear([])
	t.ok(not game.winter.on, "and is over with their job")
	game.trade = "signal"
	t.ok(not game.winter.may(), "nobody else gets snow from the forecast")
	game.trade = "sweep"
	# A drizzle stops nobody, and wets the street enough.
	sky.weather = SkyDome.CLOUDY
	sky.drizzle = true
	sky.settle()
	c._off_t = 0.0
	c._watch_sky(0.1)
	t.ok(SweepDays.sweeping(game) and c.damp() and "drizzling" in c.notice() and ids.call().all(func(k: String) -> bool: return k in SweepCrew.DRY), "a drizzle doesn't stop it: %s" % [ids.call()])
	c.take(c.make("route"))
	c.truck.tank = 0.0
	t.ok(c.todo()[0] == "sweep", "and nobody needs water for it")
	var e: int = c.active.sheet[0].e
	var side: int = c.active.sheet[0].side
	t.ok(SweepDays.due(game, e, side) and SweepDays.on_sign(game, e, side).day == c.day() % 7, "the street is posted for today: %s" % SweepDays.on_sign(game, e, side))
	t.ok(c.active.sheet.all(func(q: Dictionary) -> bool: return SweepDays.on_sign(game, q.e, q.side).day == c.day() % 7) and c.route.jobs.size() == c.active.sheet.size(), "and so is every other side on the sheet: %d" % c.route.jobs.size())
	sky.drizzle = false
	sky.settle()
	t.ok(c.todo()[0] == "water", "dry again, it does")
	c.truck.tank = c.truck.cask
	# It dries up under the brooms, and whoever sweeps without water is told.
	var said := []
	var hear := func(m: String, _k: String) -> void: said.append(m)
	GameState.toast.connect(hear)
	c.truck.get_in(p)
	c.truck.brooms = true
	c.truck.water = false
	sky.drizzle = true
	sky.settle()
	await t.frames(3)
	t.ok(said.is_empty(), "no word while it drizzles: %s" % [said])
	sky.drizzle = false
	sky.settle()
	await t.frames(3)
	t.ok(said.any(func(m: String) -> bool: return "dried up" in m and "{" not in m), "it is said that the street has dried up: %s" % [said])
	GameState.toast.disconnect(hear)
	c.truck.brooms = false
	c.truck.get_out()
	await _parked()
	# The rain catches it halfway.
	t.ok(not c.can_call_off(), "in the dry nothing is called off")
	sky.weather = SkyDome.RAIN
	c._off_t = 0.0
	c._watch_sky(0.1)
	t.ok(not SweepDays.due(game, e, side) and c.can_call_off() and c.actions(c.active).any(func(a: Array) -> bool: return a[0] == "Call off the rest of this street"), "in the rain it can be")
	var pay: float = c.active.pay
	c.truck.load_ = 0.0
	c.call_off()
	t.ok(c.active.pay < pay and c.ready_to_close() and c.todo()[0] == "", "then it is over: %s" % [c.checks()])
	var r := c.close("")
	t.ok(r.total >= 95, "and no marks are lost: %s" % [r])
	# On a real career day what was posted for yesterday is gone.
	sky.weather = SkyDome.CLEAR
	c.open.clear()
	c.open.append(c.make("route"))
	var mon: float = c.now
	c.morning()
	t.ok(c.open.all(func(j: Dictionary) -> bool: return j.kind != "route" or SweepDays.on_sign(game, j.sheet[0].e, j.sheet[0].side).day == c.day() % 7), "yesterday's street is off the list")
	# When the hours on the last signs of the day are over, no more routes are given out.
	game.signals.clock = 15.5 * 3600.0
	c.open.clear()
	c.open.append(c.make("route"))
	c._off_t = 0.0
	c._watch_sky(0.1)
	t.ok(not c.suits("route") and ids.call().all(func(k: String) -> bool: return k != "route"), "late in the afternoon no street is posted any more: %s" % [ids.call()])
	c._to(mon)


## A parking officer goes ahead of the sweeper: the city's own on the street of the sheet, and a player who does that work,
## each with the very cars that the route goes around: `sweep_officer`.
func sweep_officer() -> void:
	kind = "officer"
	var w: CurbWarden = game.enforcement.warden
	var street: CurbStreet = game.enforcement.street
	w.wait = 1e9
	game.main.sky.weather = SkyDome.CLEAR
	var signs := SweepDays.signs(game)
	var some := SweepDays.today(game)
	if some.is_empty():
		some.assign(signs.keys())
	game.signals.set_clock((float(signs[some[0]][1]) + 0.3) * 3600.0)
	# A route with somebody left on it, on a street that is long enough for an officer's call.
	var call := {}
	var k := Vector2i(-1, -1)
	var deal := CurbDeal.make(game.main.world, Dice.of("curb deal"))
	for i in 40:
		c.take(c.make("route"))
		call = c.active.duplicate(true)
		for q: Vector2i in SweepDays.on_route(game):
			deal.stays = SweepDays.left_on_route(game, q)
			if deal.rules.curbs.has(q) and deal.worth_it(q) and deal.suits("clean", q, game.enforcement.time()):
				k = q
				break
		if k.x >= 0:
			break
		c.give_up()
	t.ok(k.x >= 0, "somebody has not moved for the sweeper")
	if k.x < 0:
		return
	await c.go_to(c.active)
	var e: Dictionary = game.main.world.net.edges[k.x]
	deal.stays = SweepDays.left_on_route(game, k)
	print("  %s: %d left at the curb" % [e.name, deal.stays.size()])
	# The city's own.
	p.global_position = CurbRules.at(e, k, 4.0, game.enforcement.rules.curb(k, 4.0).x + 1.0, 0.3)
	for i in 600:
		await t.frames(1)
		if game.main.world.near_square(game.main.world.key_at(w._spot(k, float(e.len) - 5.0, 1.5))) != null:
			break
	await t.frames(30)
	var free := _free(k)
	var out := w.set_out(k)
	if out:
		var beat: Dictionary = street.beats[CurbWarden.KEY]
		await t.frames(20)
		t.ok(beat.cars.all(func(r: Array) -> bool: return deal._stayed({"s": _along(k, r[CurbStreet.AT])})), "the city's officer looks at those who stayed, and no other car stands there: %d" % beat.cars.size())
		t.ok(not w._bad.is_empty(), "and one of them gets a ticket")
		game.signals.clock += CurbWarden.takes(beat.man.plan) - 1.0
		await t.frames(5)
		t.ok(street.beats.has(CurbWarden.KEY) and street.beats[CurbWarden.KEY].cars.any(func(r: Array) -> bool: return int(r[CurbStreet.FLAGS]) & CurbStreet.TICKET != 0), "it is under the wiper")
		street.drop(CurbWarden.KEY)
		await wait(1.0)
	else:
		print("  no way for the city's officer here")
	t.ok(_free(k) == free, "when the officer has gone, those who moved are still gone: %d of %d" % [_free(k), free])
	if out:
		# The officer was there before anybody swept: they start over with those who stay.
		c.give_up()
		await wait(0.5)
		w._ahead = false
		street.put(CurbWarden.KEY, {"curbs": [k], "cars": [], "bags": [], "man": {"from": game.signals.clock, "who": 5, "plan": [[4.0, 1.5, 0.0, ""], [float(e.len) - 4.0, 1.5, 0.0, ""]]}})
		await wait(1.5)
		t.ok(street.beats.has(CurbWarden.KEY), "an officer on a street that nobody sweeps goes on")
		c.take(call)
		await wait(1.5)
		t.ok(not street.beats.has(CurbWarden.KEY) and _free(k) == free, "once a sweeper takes the street they begin again, and the cars have moved: %d of %d" % [_free(k), free])
		w.wait = 1e9
	# A player who does that work.
	var j: Dictionary = game.enforcement.make("clean")
	game.enforcement._find_place(j)
	t.ok(Vector2i(int(j.edge), int(j.side)) in SweepDays.on_route(game), "a player's officer is sent to a street on the sheet")
	k = Vector2i(int(j.edge), int(j.side))
	deal.cars = []
	deal.stays = SweepDays.left_on_route(game, k)
	deal.deal("clean", k, game.enforcement.time())
	t.ok(deal.cars.size() > 0 and deal.cars.size() <= deal.stays.size() and deal.cars.any(func(q: Dictionary) -> bool: return "clean" in deal.rules.wrongs(q, game.enforcement.time())), "they find the ones who stayed, with a ticket to write: %d of %d" % [deal.cars.size(), deal.stays.size()])
	# The other way round: the officer is there first, and the route goes around their cars.
	var full := CurbDeal.make(game.main.world, Dice.of("curb deal"))
	full.deal("clean", k, game.enforcement.time())
	var rows := full.cars.map(func(q: Dictionary) -> Array:
		var at := CurbRules.stands(game.main.world.net.edges[k.x], q)
		return [q.id, q.kind, int(q.paint), at.origin, at.basis.get_euler().y, 0, q.plate])
	street.put("7", {"curbs": [k], "cars": rows, "bags": []})
	var there := Array(c.work.stayed(k.x, k.y))
	t.ok(there.size() == rows.size() and full.cars.all(func(q: Dictionary) -> bool: return there.any(func(s: float) -> bool: return absf(s - float(q.s)) < 1.0)), "a route laid behind an officer goes around the cars they found: %d" % there.size())
	c.work.field.lay(k.x, k.y, "street", c.work.stayed(k.x, k.y))
	c.work.begin()
	await wait(1.0)
	street.drop("7")
	c.give_up()
	await wait(1.0)
	t.ok(c.work.field.curbs.is_empty() and _hidden() == 0, "in the end every parked car of the map is back: %d missing" % _hidden())


func _along(k: Vector2i, at: Vector3) -> float:
	return TrashRoute.beside(game.main.world.net.edges[k.x], Vector2(at.x, at.z))[0]


## How many cars of the map are gone from a curb.
func _free(k: Vector2i) -> int:
	var d: Dictionary = game.main.world.net.edges[k.x]
	return _gone(func(at: Vector3) -> bool:
		var q := TrashRoute.beside(d, Vector2(at.x, at.z))
		return (0 if q[1] >= 0.0 else 1) == k.y and absf(q[1]) < 12.0)


func _hidden() -> int:
	return _gone(func(_at: Vector3) -> bool: return true)


func _gone(which: Callable) -> int:
	var w: World = game.main.world
	var n := 0
	for sq: Vector2i in w.near_squares():
		for kind_: String in World.PARKED:
			var m: MultiMeshInstance3D = w.near_square(sq).get_node_or_null("car_" + kind_)
			if m == null:
				continue
			var v: PackedFloat32Array = m.get_meta("data")
			for o in range(0, v.size(), 16):
				n += int(v[o + 7] < -400.0 and which.call(Vector3(v[o + 3], 0, v[o + 11])))
	return n


## Where the game thinks the curb is, there is one in the built map, all the way to the signals: `sweep_curbs`.
func sweep_curbs() -> void:
	kind = "curbs"
	var f := c.work.open()
	var world: World = game.main.world
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for cls: String in ["core", "minor", "collector", "side", "local"]:
		var l := range(f.net.edges.size()).filter(func(e: int) -> bool: return f.net.edges[e].cls == cls and int(f.net.edges[e].n) == 1 and f.net.edges[e].d != "rural" and f.index.hill(e) < SnowRoute.HILL and (cls in ["side", "local"] or f.net.nodes[int(f.net.edges[e].b)].ctl == "signal"))
		var some := 0
		var good := 0
		for n in 6:
			var e: int = l[rng.randi() % l.size()]
			var t_ := f.index.street(e)
			var there := c.storm.by_curb(e, 0, t_.s1 - 12.0, 3.0)
			await game._travel("", there, false, func() -> Array: return [there, c.storm.way(e, 0, t_.s1 - 12.0)])
			await t.frames(4)
			var bad := ""
			for side in 2:
				for k in 12:
					var s := t_.s1 - 2.0 - k * 4.0
					if s < t_.s0 + 2.0:
						break
					var a := c.storm.by_curb(e, side, s, 0.35)
					var b := c.storm.by_curb(e, side, s, -0.35)
					var up := world.ground(b, -99.0, a.y + 1.5) - world.ground(a, -99.0, a.y + 1.5)
					some += 1
					# Where a driveway comes out the curb is cut down.
					if up > 0.05 and up < 0.35:
						good += 1
					else:
						bad += " %d/%.0f:%.2f" % [side, t_.s1 - s, up]
			if bad != "" and GameState.args.has("steps"):
				print("    %s %d %s:%s" % [cls, e, f.net.edges[e].name, bad])
		t.ok(good > some * 0.85, "%s: there is a curb where it should be: %d of %d" % [cls, good, some])


## Cars at the curb, as parking enforcement asks for them.
func _parked() -> void:
	var w := c.work
	var some := 0
	var right := 0
	var clock: float = game.signals.clock
	var signs := SweepDays.signs(game)
	for k: Vector2i in SweepDays.today(game):
		game.signals.clock = (float(signs[k][1]) + 0.5) * 3600.0
		for s: float in w.parked(k.x, k.y).filter(func(q: float) -> bool: return q > signs[k][3] and q < signs[k][4]).slice(0, 2):
			some += 1
			if SweepDays.blocks(game, _car(k, s)):
				right += 1
		if some > 60:
			break
	t.ok(some > 10 and right > some * 0.9, "cars parked against the sign are in the way: %d of %d" % [right, some])
	var e: int = c.active.sheet[0].e
	var side: int = c.active.sheet[0].side
	var q := SweepDays.on_sign(game, e, side)
	var half: float = (q.s0 + q.s1) / 2.0
	var at := _car(Vector2i(e, side), half)
	game.signals.clock = (q.from + 0.5) * 3600.0
	t.ok(SweepDays.in_hours(game, e, side) and SweepDays.blocks(game, at) and SweepDays.in_the_way(game, at), "a car on the route is, at %.1f o'clock" % (q.from + 0.5))
	t.ok(not SweepDays.blocks(game, c.storm.by_curb(e, side, half, -5.0)), "one in a driveway isn't")
	game.signals.clock = (q.to + 0.1) * 3600.0
	t.ok(not SweepDays.blocks(game, at) and SweepDays.in_the_way(game, at), "after the hours on the sign nobody gets a ticket, though the sweeper is still coming")
	game.signals.clock = (q.from + 0.5) * 3600.0
	t.ok(SweepDays.now(game).is_empty() and Vector2i(e, side) in SweepDays.on_route(game), "it is on the sheet, and nobody is sweeping yet")
	var curb := c.route.curb(c.route.jobs[0])
	# Only as far as past that car, or a sheet with one side on it would be finished.
	for i in curb.n:
		if curb.mid(i) < half + 12.0:
			w.field.sweep(curb, i, -0.2, 2.8, 0.9, 0.9, true)
	var here := SweepDays.now(game)
	t.ok(here.size() == 1 and here[0].e == e and here[0].side == side and here[0].mine, "then it says where the broom is: %s" % [here])
	t.ok(not SweepDays.in_the_way(game, at), "and behind it a car is not in the way any more")
	var from := Time.get_ticks_usec()
	for i in 100:
		SweepDays.blocks(game, at)
	print("  one car asked about: %.3f ms" % ((Time.get_ticks_usec() - from) / 100000.0))
	SweepDays._of = ""
	from = Time.get_ticks_usec()
	SweepDays.signs(game)
	print("  the signs of the city read, once: %.1f ms, %d sides" % [(Time.get_ticks_usec() - from) / 1000.0, signs.size()])
	game.signals.clock = clock
	await t.frames(1)


func _car(k: Vector2i, s: float) -> Vector3:
	return c.storm.by_curb(k.x, k.y, s, 1.1)


## What the small sweeper is for: a lane for bicycles, and a plaza.
func sweep_tight() -> void:
	for k: String in ["bikes", "plaza", "alley"]:
		if k not in c.planned() and (not GameState.args.has("only") or k in str(GameState.args.only)):
			await job(k)
			t.ok(c.truck is CompactTruck, "%s: the small sweeper was brought out" % k)


func fast(on: bool) -> void:
	Engine.time_scale = SPEED if on else 1.0
	Engine.physics_ticks_per_second = int(60 * SPEED) if on else 60
	Engine.max_physics_steps_per_frame = 32 if on else 8


func wait(seconds: float) -> void:
	fast(true)
	for i in int(seconds * 60.0):
		await t.get_tree().physics_frame
	fast(false)


func pic(name_: String) -> void:
	if DisplayServer.get_name() != "headless":
		await t.pic(name_)


func view(name_: String, from: Vector3, to: Vector3, fov := 55.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	cam.attributes = p.cam.attributes
	cam.near = 0.05
	cam.far = p.cam.far
	game.add_child(cam)
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.current = true
	var was := game.hud.visible
	game.hud.process_mode = Node.PROCESS_MODE_DISABLED
	game.hud.visible = false
	await t.pic(name_)
	game.hud.process_mode = Node.PROCESS_MODE_INHERIT
	game.hud.visible = was
	p.cam.current = true
	cam.queue_free()


## A picture the first time something is done in a job.
func once(what: String) -> void:
	if not seen.has(kind + what):
		seen[kind + what] = true
		await pic("sw_%s_%s" % [kind, what])


func job(k: String) -> void:
	kind = k
	if GameState.args.has("seed"):
		c._rng.seed = int(GameState.args.seed)
	var from := Dice.msec()
	var j := c.make(k)
	# --street=Lowell looks for one on a street of that name.
	for n in 200:
		if not GameState.args.has("street") or str(GameState.args.street) in str(c.spot(j).name):
			break
		j = c.make(k)
	t.ok(c.spot(j).name != "", "%s: there is a place for it" % k)
	if c.spot(j).name == "":
		return
	var planned := Dice.msec() - from
	c.take(j)
	print("  %s: %s, planned in %d ms, laid in %d ms, %d cars left" % [k, c.spot(j).name, planned, Dice.msec() - from - planned, c.route.jobs.reduce(func(a: int, q: Dictionary) -> int: return a + c.route.curb(q).stays.size(), 0)])
	t.ok(not c.ready_to_close(), "%s: not finished before it is begun" % k)
	c.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	for n in 900:
		c.helper.refresh()
		var st: Dictionary = c.helper.step
		if st.is_empty() or st.id == "report":
			break
		var key: String = st.id + str(st.do) + str(c.route.progress()) + "%.1f" % c.truck.load_ + str(c.active.info)
		if GameState.args.has("steps") and st.id + str(st.do) != last.left(len(st.id + str(st.do))):
			print("    %s: %s | %s" % [st.id, Keys.fill(st.do), Keys.fill(c.helper.how())])
		same = same + 1 if key == last else 0
		last = key
		if same > 30:
			t.ok(false, "%s: stuck at %s: %s (%s, %s)" % [k, st.id, st.do, c.card_line(c.active), c.checks()])
			if c.storm.on():
				print("    the truck is at %s, wanted at %s, for %s; the job is at %s" % [c.truck.global_position.round(), c.storm.stand(), c.storm.focus().round(), c.active.at])
			await pic("sw_stuck_%s" % k)
			break
		await obey(st)
	await wait(0.4)
	t.ok(c.ready_to_close(), "%s: ready for the report: %s" % [k, c.checks()])
	if not c.ready_to_close():
		c.give_up()
		return
	await pic("sw_%s_done" % k)
	if k == "flood":
		t.ok(game.main.traffic.closed.is_empty(), "flood: every lane is open again")
	var r := c.close("")
	print("  %s: %d of 100, %d stars, %.1f minutes %s" % [k, r.total, r.stars, r.minutes, r.notes])
	t.ok(r.total >= 80, "%s: by the walk-through it is good work (%d)" % [k, r.total])
	t.ok(c.active.is_empty() and not c.work.on() and c.work._sheets.is_empty(), "%s: it is filed, and nothing of it is left" % k)


## A place beside the curb of a job.
func _by(q: DirtField.Curb, s: float, x: float) -> Vector3:
	var f := c.work.field
	var p := f.place(q, s, x)
	var u := (s - q.s0 + q.run.x) / maxf(q.s1 - q.s0 + q.run.x + q.run.y, 0.01)
	return Vector3(p.x, f.height(q.e, q.side, u if q.side == 0 else 1.0 - u), p.y)


## The dirt is there to be seen, on the road and not under it.
func _lies() -> void:
	c.work.settle()
	var worst := 0.0
	var n := 0
	for k: Vector3i in c.work._sheets:
		var q: DirtField.Curb = c.work._sheets[k].c
		var pieces := c.work._pieces(q)
		var s := lerpf(q.s0, q.s1, (k.z + 0.5) / pieces)
		var at := _by(q, s, 1.0)
		var box: AABB = (c.work._sheets[k].get_child(0) as MeshInstance3D).get_aabb()
		worst = maxf(worst, maxf(box.position.y - at.y, at.y - box.end.y))
		n += 1
	t.ok(n > 0 and worst < 0.35, "%s: the dirt lies on the road: %d pieces, %.2f m off" % [kind, n, worst])
	var j: Dictionary = c.route.jobs[0]
	var q := c.route.curb(j)
	var mid := (q.s0 + q.s1) / 2.0 if q.part != Vector2.ZERO else q.s0 + 25.0
	var f: Vector3 = c.route.along(j, mid - q.s0 if int(j.side) == 0 else q.s1 - mid)[1]
	var to := _by(q, mid, 1.5)
	await view("sw_%s_dirt" % kind, to - f * 9.0 + Vector3(f.z, 0, -f.x) * 3.0 + Vector3(0, 3.2, 0), to)


func press(at: Vector3, from: Vector3, what: String, second := false) -> void:
	from.y = game.main.world.ground(from, at.y - 1.0, at.y + 2.0) + 0.05
	# Whoever drives round the sweeper just now goes by first: nobody steps out into a car.
	for i in 60:
		if not game.main.traffic.cars.any(func(q: Traffic.Car) -> bool: return Vector2(q.pos.x - from.x, q.pos.z - from.z).length() < q.length / 2.0 + 1.5):
			break
		await wait(0.25)
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d := at - from - Vector3(0, p.cam.position.y, 0)
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	p._find()
	if p.target == null:
		# What stands at the far end of a street finds its place once the ground there has come.
		await wait(0.5)
		p._find()
	# A post or a tree in the way: a step to the side, as anybody would, and down onto the ground there.
	var off := (from - at).cross(Vector3.UP).normalized()
	for by: float in [0.5, -0.5, 0.9, -0.9]:
		if p.target != null:
			break
		p.global_position = from + off * by
		p.global_position.y = game.main.world.ground(p.global_position, at.y - 1.0, at.y + 2.0) + 0.05
		d = at - p.global_position - Vector3(0, p.cam.position.y, 0)
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.get_tree().physics_frame
		await t.get_tree().physics_frame
		p._find()
	var hit := p.target != null and (p.target.second if second else p.target.act).is_valid()
	if not hit:
		var ray := PhysicsRayQueryParameters3D.create(p.cam.global_position, p.cam.global_position - p.cam.global_basis.z * 6.0, 0xffffffff, [p.get_rid()])
		var met := p.get_world_3d().direct_space_state.intersect_ray(ray)
		print("      stood at %s, meant %s, aimed at %s, met %s at %s" % [p.global_position, from, at, met.get("collider"), met.get("position")])
	t.ok(hit, "%s: something to press at %s: %s" % [kind, what, Usable.say(p.target.label) if p.target else "nothing"])
	if hit and GameState.args.has("steps"):
		print("      %s" % Usable.say(p.target.label))
	await once(what)
	if hit:
		(p.target.second if second else p.target.act).call()
	await t.frames(1)


func obey(st: Dictionary) -> void:
	var id: String = st.id
	var at := Vector3.ZERO
	if st.at is Vector3:
		at = st.at
	elif st.at is Node3D:
		at = st.at.global_position
	var y := c.truck
	if id.begins_with("lever_") and not c.route.jobs.is_empty() and not seen.has(kind + "dirt"):
		seen[kind + "dirt"] = true
		await _lies()
	if id.begins_with("lever_"):
		var e := InputEventKey.new()
		e.physical_keycode = Keys.of(SweeperTruck.KEYS.filter(func(k: Array) -> bool: return k[1] == st.act[1])[0][0])
		e.pressed = true
		y._unhandled_input(e)
		await t.frames(2)
		if st.act[1] != "tip":
			await once(id)
		return
	var s := c.storm
	if id.begins_with("get_") or id.begins_with("back_"):
		await press(at, y.to_global(Vector3(2.5, 0, y.to_local(at).z + (0.2 if y.to_local(at).z > 0.0 else -0.2))), id)
		return
	if id.begins_with("take_") or id.begins_with("set_") or id.begins_with("down_"):
		var k := s.next_item()
		var out: Vector3 = c.active.items[k].face if s.info().up[k] or s.item >= 0 else -c.active.items[k].home_face
		await press(at, at + out * 1.9 + Vector3(0.05, 0, 0.0), id)
		if id.begins_with("set_"):
			await once("up_" + str(c.active.items[k].k))
			if kind == "flood" and s.info().get("closed", false) and not seen.has("turned"):
				seen.turned = true
				await _turned_away()
		return
	if id.begins_with("round_") or id.begins_with("yard_"):
		var l := y.to_local(at)
		var out := Vector3(signf(l.x) * 1.6, 0, 0) if absf(l.x) > 0.8 and absf(l.z) < 4.0 or absf(l.x) > 1.0 else Vector3(0, 0, signf(l.z) * 1.6)
		if id in ["yard_hose", "yard_hang"]:
			out = y.to_local(y.global_position + c._pipe.global_basis.z * 1.6 + c._pipe.global_basis.x * 0.3)
		await press(at, at + y.global_basis * out, id, st.act[0] == "hold")
		return
	match id:
		"rake", "look", "muck", "pile", "jet", "spread", "suck":
			var e: int = c.active.edge if c.active.has("edge") else c.active.drains[s.at_drain()].e
			var side: int = c.active.side if c.active.has("side") else c.active.drains[maxi(s.at_drain(), 0)].side
			var f := s.way(e, side, c.active.s if c.active.has("s") else c.active.drains[s.at_drain()].s)
			await press(at, at + Vector3(f.z, 0, -f.x) * 1.3 - f * 1.1, id, true)
			await wait(0.5)
			await once(id + "2")
			if not seen.has(kind + "scene" + id):
				seen[kind + "scene" + id] = true
				await view("sw_%s_scene_%s" % [kind, id], at + Vector3(f.z, 0, -f.x) * 5.0 + f * 6.0 + Vector3(0, 2.6, 0), at)
		"falls", "soak", "boom":
			await wait(3.0)
			await once(id)
		"end": await c.go_stand(1 - s.near_end())
		"drive", "line", "stand", "at_hydrant":
			var in_ := y.driver != null
			await c.go_to(c.active)
			if in_ and y.driver == null:
				y.get_in(p)
			await wait(0.3)
		"in": await press(at, y.to_global(Vector3(-2.0, 0, -2.02)), id)
		"out":
			for i in 300:
				if absf(y.speed) < 0.1:
					break
				Input.action_press("jump")
				await t.get_tree().physics_frame
			Input.action_release("jump")
			y.get_out()
			await t.frames(2)
		"yard" when kind == "route" and c.todo()[0] == "water" and not called:
			called = c.hydrant.call_()
			t.ok(called, "a water crew was asked for")
		"crew", "filling":
			await wait(4.0)
			await once(id)
		"fill_hose", "hook_up", "unhook":
			var side := y.global_basis.x
			var ahead := -y.global_basis.z
			await press(at, at + side * 1.5 if id == "fill_hose" else at - ahead * 1.4 + side * 0.25, id)
			await view("sw_water_" + id, y.to_global(Vector3(5.5, 2.4, -7.5)), y.to_global(Vector3(1.0, 0.7, -0.6)))
		"yard":
			var in_ := y.driver != null
			await c.to_yard()
			if in_ and y.driver == null:
				y.get_in(p)
			await wait(0.5)
		"tap": await press(at, at + (c.dock()[0] - at).normalized() * Vector3(1.7, 0, 1.7) + Vector3(0, 0, 0.0), id)
		"pour": await wait(3.0)
		"pouring":
			await wait(2.5)
			if y._lean > 0.7 and not seen.has(kind + "tip"):
				seen[kind + "tip"] = true
				await view("sw_%s_tip" % kind, y.to_global(Vector3(6.5, 2.6, 10.5)), y.to_global(Vector3(0, 1.4, 2.6)))
				await pic("sw_%s_tip_cab" % kind)
		"lowering": await wait(1.5)
		"follow": await follow()
		_:
			t.ok(false, "%s: nobody knows how to do %s" % [kind, id])
			await t.frames(2)


## What the truck has run into, so that it can be found.
func _what(k: KinematicCollision3D) -> String:
	var n := k.get_collider() as CollisionObject3D
	if n == null:
		return str(k.get_collider())
	var o := n.shape_find_owner(k.get_collider_shape_index())
	var form := n.shape_owner_get_shape(o, 0)
	return "%s of %s: %s %s at %s" % [n.name, n.get_parent().name, form.get_class(), form.get("size"), (n.global_transform * n.shape_owner_get_transform(o)).origin.snappedf(0.1)]


## Drives the curb to its end, with the wheel and the pedals.
func follow() -> void:
	var y := c.truck
	var j: Dictionary = c.todo()[1]
	if j.is_empty():
		await t.frames(2)
		return
	var l := c.route.length(j)
	fast(true)
	var held := 0
	var stood := 0                   # steps in a row with something in the way
	var bumps := 0
	for i in 60 * 200:
		var q := c.route.nearest(j, y.global_position)
		var past := (y.global_position - (c.route.along(j, l)[0] as Vector3)).dot(c.route.along(j, l)[1])
		if q[0] > l - 0.5 and past > 5.0 or c.todo()[0] != "sweep" or not y.water and not c.damp():
			break
		# A look ahead along the line, or straight on past its end.
		var look := 4.5 + y.speed * 0.45
		var s: float = q[0] + look
		if q[0] < 0.5:
			var from: Array = c.route.along(j, 0.0)
			s = minf(look, (y.global_position - (from[0] as Vector3)).dot(from[1]) + look)
		var to: Vector3 = c.route.along(j, s)[0]
		var d := y.to_local(to)
		var turn := clampf(atan2(-d.x, -d.z) * 2.6, -1.0, 1.0)
		var ahead := false
		for k in range(game.main.traffic.cars.size() - 1, -1, -1):
			var car: Traffic.Car = game.main.traffic.cars[k]
			# From its nose to its tail, whichever way it stands.
			if [-0.5, 0.0, 0.5].any(func(f: float) -> bool:
				var v := y.to_local(car.pos + car.dir * car.length * f)
				return v.z < -2.0 and v.z > -8.7 - y.speed * 1.5 and absf(v.x) < 2.4) or _crosses(car) or _squeezes(car):
				ahead = true
				held += 1
				if held > 60 * 4:
					# One that another player's computer drives is not ours to take away, so they are asked to.
					if car.link.get("node", 0) != -1:
						game.main.traffic._remove(k)
					else:
						print("      asks for a %s to be taken away: %s, %.1f m/s, %s" % [car.kind, y.to_local(car.pos).snappedf(0.1), car.v, car.link])
						Party.say("car in the way")
					held = 0
				break
		for m: Mate in Party.mates.values():
			# Another player has parked there: they see the sweeper come, and move.
			var v := y.to_local(m.truck_at.origin)
			if v.z < 0.0 and v.z > -9.0 - m.half() - y.speed * 1.5 and absf(v.x) < 2.4 and absf(v.y) < 3.0:
				ahead = true
		if c.hydrant._left != Vector3.INF and c.hydrant._n.has("van"):
			# The water crew pulls out first.
			var v := y.to_local(c.hydrant._n.van.global_position)
			if v.z < 0.0 and v.z > -14.0:
				ahead = true
		stood = stood + 1 if ahead and y.speed < 0.1 else 0
		if stood > 60 * 60:
			var near: Array = game.main.traffic.cars.filter(func(q_: Traffic.Car) -> bool: return q_.pos.distance_to(y.global_position) < 20.0)
			t.ok(false, "%s: nothing stands in the way for a minute: %s, others at %s" % [kind,
				near.map(func(q_: Traffic.Car) -> String: return "%s at %s, %.1f m/s, %s" % [q_.kind, y.to_local(q_.pos).snappedf(0.1), q_.v, q_.link]),
				Party.mates.values().map(func(m: Mate) -> Vector3: return y.to_local(m.truck_at.origin).snappedf(0.1))])
			break
		Input.action_release("left")
		Input.action_release("right")
		if turn > 0.02:
			Input.action_press("left", turn)
		elif turn < -0.02:
			Input.action_press("right", -turn)
		var most := 4.0
		if ahead or y.speed > most + 0.7:
			Input.action_release("forward")
			if ahead:
				Input.action_press("jump")
		else:
			Input.action_release("jump")
			if y.speed < most:
				Input.action_press("forward")
			else:
				Input.action_release("forward")
		await t.get_tree().physics_frame
		if y.get_slide_collision_count() > 0:
			bumps += 1
			if bumps == 1:
				print("      touched %s at %.0f of %.0f m, %.1f m off the line, it stands at %s" % [_what(y.get_last_slide_collision()), q[0], l, q[1], y.to_local(y.get_last_slide_collision().get_position()).snappedf(0.1)])
				# Who was moving, the sweeper or the other one?
				for car: Traffic.Car in game.main.traffic.cars:
					if car.pos.distance_to(y.global_position) < 12.0:
						print("        the sweeper at %.1f m/s, a car of %.1f m at %.1f m/s, at %s, %s, %s" % [y.speed, car.length, car.v, y.to_local(car.pos).snappedf(0.1), (y.global_basis.inverse() * car.dir).snappedf(0.1), "in a junction" if not car.link.is_empty() else "in a lane"])
		if GameState.args.has("trace") and i % 120 == 0:
			print("        %.0f of %.0f m, %.1f m off, %.1f m/s, wheel %.2f, held %s" % [q[0], l, q[1], y.speed, turn, ahead])
			if ahead:
				for car: Traffic.Car in game.main.traffic.cars:
					if car.pos.distance_to(y.global_position) < 30.0:
						print("          %s of %.1f m, %.1f m/s, at %s, facing %s, link %s" % [car.kind, car.length, car.v, y.to_local(car.pos).snappedf(0.1), (y.global_basis.inverse() * car.dir).snappedf(0.1), car.link])
				for m: Mate in Party.mates.values():
					print("          the other's truck at %s, driving %s, they are at %s" % [y.to_local(m.truck_at.origin).snappedf(0.1), m.driving, y.to_local(m.place()).snappedf(0.1)])
		if i == 60 * 9 and not seen.has(kind + "driving"):
			fast(false)
			await once("driving")
			await view("sw_%s_work" % kind, y.to_global(Vector3(6.0, 2.6, -8.0)), y.to_global(Vector3(0.6, 0.6, -0.5)))
			await view("sw_%s_side" % kind, y.to_global(Vector3(4.2, 1.5, 1.6)), y.to_global(Vector3(1.0, 0.4, -0.2)))
			await view("sw_%s_behind" % kind, y.to_global(Vector3(-1.5, 3.4, 14.0)), y.to_global(Vector3(1.0, 0.0, 1.0)))
			await view("sw_%s_ahead" % kind, y.to_global(Vector3(0.0, 1.7, -5.0)), y.to_global(Vector3(1.4, 0.0, -16.0)))
			fast(true)
	for a: String in ["left", "right", "forward", "jump"]:
		Input.action_release(a)
	fast(false)
	t.ok(bumps < 20, "%s: it runs into nothing: %d" % [kind, bumps])
	if GameState.args.has("steps"):
		print("      %s side %d: %.0f%% swept, wander %.1f m, %.1f m3, %.0f gal" % [j.name, j.side, c.route.share(j) * 100.0, c.route.nearest(j, y.global_position)[1], y.load_, y.tank])


# ---------------------------------------------------------------- what goes wrong, and the day

func sweep_day() -> void:
	await _swap()
	await _get_out()
	kind = "day"
	var y := c.truck
	y.get_in(p)
	y.push("tip")
	t.ok(not y.tip, "an empty hopper isn't tipped")
	y.load_ = 1.0
	y.push("brooms")
	y.push("tip")
	t.ok(not y.tip, "nor with the brooms down")
	y.push("brooms")
	y.push("tip")
	t.ok(not y.tip, "nor beside the other trucks")
	await c.to_yard()
	if y.driver == null:
		y.get_in(p)
	await wait(0.3)
	y.push("tip")
	t.ok(y.tip, "in the open part of the yard it is: %s" % c._may_tip())
	await wait(9.0)
	t.ok(y.load_ == 0.0 and c._piles.size() == 1 and absf(c._piles[0][1] - 1.0) < 0.05, "and all of it lies in one pile: %s" % [c._piles.map(func(q: Array) -> float: return q[1])])
	Input.action_press("forward")
	await wait(1.0)
	Input.action_release("forward")
	t.ok(absf(y.speed) < 0.1, "it does not drive with the hopper up")
	y.push("tip")
	await wait(7.5)
	t.ok(y.stowed(), "down again")
	c.take(c.make("route"))
	y.dusty = 60.0
	y.trail = 90.0
	y.against = 40.0
	c._work(0.1)
	var blames: Array = c.active.deeds.filter(func(d: Array) -> bool: return d[0] == "blame").map(func(d: Array) -> String: return d[1][1])
	t.ok(blames.size() == 3, "dust, a trail and the wrong side are blamed: %s" % [blames])
	c.give_up()
	t.ok(not c.work.on(), "given up: the streets are as they were")
	c.practice = false
	c.miles = 12.5
	c.yards = 90.0
	var kept: Dictionary = JSON.parse_string(JSON.stringify(c._more()))
	c._bring_back({})
	t.ok(c.miles == 0.0 and y.tank == SweeperTruck.TANK, "a new career starts from nothing, with water in the tank")
	c._bring_back(kept)
	t.ok(is_equal_approx(c.miles, 12.5) and is_equal_approx(c.yards, 90.0), "the career comes back")
	c.practice = true
	for k: String in SweepCrew.KINDS.keys().filter(func(q: String) -> bool: return q not in c.planned()):
		var got := 0
		for i in 6:
			if c.spot(c.make(k)).name != "":
				got += 1
		t.ok(got == 6, "%s: %d of 6 places" % [k, got])
	await curbs_()
	c.take(c.make("leaves"))
	await c.go_to(c.active)
	# What it costs: the sheets near the truck, then a frame with everything in place.
	var worst := 0
	for i in 200:
		var a := Time.get_ticks_usec()
		c.work._process(0.03)
		worst = maxi(worst, Time.get_ticks_usec() - a)
	var from := Time.get_ticks_usec()
	for i in 600:
		c.work._process(0.016)
	var each := (Time.get_ticks_usec() - from) / 600.0
	print("  dirt: %d sheets, %.3f ms a frame, %.1f ms at worst" % [c.work._sheets.size(), each / 1000.0, worst / 1000.0])
	t.ok(c.work._sheets.size() > 1 and each < 100.0, "it is cheap")
	for name_: String in ["Jobs", "Route", "Map", "Guide"]:
		game.windows._tab = name_
		game.windows.show_("tablet")
		await t.frames(6)
		await pic("sw_page_%s" % name_.to_lower())
	game.windows.close()
	c.give_up()


## The curbs of the map are where the dirt is laid, and the parked cars that should be gone are gone.
func curbs_() -> void:
	var off := []
	var gone := 0
	var stay := 0
	var solid := 0
	var drives := 0
	# Without a window some renderers forget where they put each one of many. Then there is nothing to read back.
	var probe := MultiMesh.new()
	probe.transform_format = MultiMesh.TRANSFORM_3D
	probe.instance_count = 1
	probe.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, -7, 0)))
	var reads := probe.get_instance_transform(0).origin.y == -7.0
	var plain := 0
	var wrong := {}
	var left_ := 0
	var back := 0
	for n in 8:
		c.take(c.make("route" if n < 5 else "bikes"))
		await c.go_to(c.active)
		await wait(0.5)
		var sent := []
		var f := c.work.field
		for j: Dictionary in c.route.jobs:
			var q := c.route.curb(j)
			for i in range(4, q.n - 4, 6):
				var road := f.place(q, q.mid(i), 0.8)
				var y0: float = game.main.world.ground(Vector3(road.x, 0, road.y), -99.0, c.truck.global_position.y + 30.0)
				if y0 < -90.0:
					continue
				var at := 9.0
				# A curb is a step up. Where a driveway comes out, the ground only rises slowly.
				var last := y0
				for x in 24:
					var u := f.place(q, q.mid(i), 0.8 - x * 0.1)
					var y_: float = game.main.world.ground(Vector3(u.x, 0, u.y), y0 - 0.5, y0 + 1.0)
					if y_ > last + 0.055:
						at = 0.8 - x * 0.1
						break
					last = y_
				if at < 9.0:
					off.append(at)
					if absf(at) > 0.25:
						var where_ := "%s side %d" % [j.name, j.side]
						wrong[where_] = wrong.get(where_, []) + ["%.0f m: %.1f" % [q.mid(i), at]]
				else:
					drives += 1          # no step up: somebody's driveway, or a ramp
		for sq: Array in c.work._away.values():
			gone += sq[1].size()
			solid += sq[1].filter(func(x: Array) -> bool: return not x[3].is_empty()).size()
			for x: Array in sq[1]:
				if x[0].has_meta("far"):
					plain += 1
					left_ += int((x[0].get_meta("far") as MultiMesh).get_instance_transform(x[1]).origin.y > -400.0)
					sent.append(x)
		# The simple version of each, for far off, is gone too, and comes back with it.
		stay += c.route.jobs.reduce(func(a: int, x: Dictionary) -> int: return a + c.route.curb(x).stays.size(), 0)
		c.give_up()
		for x: Array in sent:
			if is_instance_valid(x[0]):
				back += int((x[0].get_meta("far") as MultiMesh).get_instance_transform(x[1]).origin.y < -400.0)
	off.sort()
	if not wrong.is_empty():
		print("  the curb is elsewhere: %s" % wrong)
	print("  curbs: %d places and %d driveways, off by %.2f to %.2f m, half within %.2f; %d parked cars gone, %d of them solid, %d stayed" % [off.size(), drives, off[0], off[-1], absf(off[off.size() / 2]), gone, solid, stay])
	t.ok(off.size() > 60 and drives < off.size() / 5 and off.filter(func(x: float) -> bool: return absf(x) < 0.25).size() > off.size() * 0.95, "the curb is where the dirt is")
	t.ok(gone > 0 and solid == gone, "parked cars that should have moved are gone, and nobody runs into them")
	if reads:
		t.ok(plain > 0 and left_ == 0 and back == 0, "so are their simple versions for far off, until the job is over: %d, %d still there, %d not back" % [plain, left_, back])
	else:
		print("  the simple versions of the cars can only be looked at with a window: %d of them" % plain)


## Where on this map a storm has work, and that all of it can be reached: `sweep_places`, some of each kind.
## Is this car beside the sweeper and coming closer? Ahead of a signal the parking ends, and the lane swings over to the curb.
## Then it is let by.
func _squeezes(car: Traffic.Car) -> bool:
	if car.v < 0.5 or car.pos.distance_squared_to(c.truck.global_position) > 200.0:
		return false
	var at := c.truck.to_local(car.pos)
	var to: Vector3 = c.truck.global_basis.inverse() * car.dir
	return to.z < -0.7 and at.x < 0.0 and at.x > -1.15 - 0.5 - (1.2 if car.length > 6.0 else 0.95) and absf(at.z) < 4.0 + car.length / 2.0


## Is this car about to come across the sweeper's nose? One it is in the way of already is not waited for.
func _crosses(car: Traffic.Car) -> bool:
	if car.v < 2.0 or car.pos.distance_squared_to(c.truck.global_position) > 1600.0:
		return false
	var at := c.truck.to_local(car.pos)
	var to: Vector3 = c.truck.global_basis.inverse() * car.dir
	if absf(to.x) < 0.5 or at.x * to.x > 0.0:
		return false
	var soon := -at.x / to.x / car.v        # seconds until it is in front of the sweeper
	var z := at.z + to.z * car.v * soon
	return soon < 2.5 and z < -3.6 and z > -9.0 - c.truck.speed * 1.5


func sweep_places() -> void:
	StormWork._bends.clear()
	var t0 := Time.get_ticks_usec()
	var curves := not c.storm.bends().is_empty()
	t0 = Time.get_ticks_usec() - t0
	print("  %d streets with a low point, %d with a curve, those found in %.0f ms" % [c.storm.lows().size(), c.storm.bends().size(), t0 / 1000.0])
	t.ok(c.storm.lows().size() > 5, "there are places enough")
	# A city of straight streets has no such job, and no lesson about it.
	t.ok(("curve" in c.planned()) != curves and c.lessons().has("sw_curve") == curves, "there is work on curves where there are curves")
	var tight := c.storm.bends().filter(func(q: Array) -> bool: return not c.work.clear(q[0], q[1] - 24.0, q[1] + 24.0))
	print("  %d curves with something in the way: %s" % [tight.size(), tight.map(func(q: Array) -> String: return game.main.world.net.edges[q[0]].name)])
	t.ok(not curves or c.storm.bends().size() - tight.size() > 20, "there are curves enough with a clear curb: %d" % (c.storm.bends().size() - tight.size()))
	var far := 0                     # signs that are too far from the closure to walk to
	for k: String in ["flood", "drains", "spill"] + (["curve"] if curves else []):
		for n in int(GameState.args.get("many", 6)):
			c._rng.seed = n * 31 + 5
			c.take(c.make(k))
			if c.spot(c.active).name == "":
				t.ok(false, "%s %d: a place" % [k, n])
				continue
			if k == "flood":
				# The job page has to put the truck where the walk-through can go on, also for the sign up the other street.
				var i_ := c.storm.info()
				var was: Array = i_.up.duplicate()
				i_.up = i_.up.map(func(_u: bool) -> bool: return true)
				for q in c.active.items.size():
					var it: Dictionary = c.active.items[q]
					far += int((c.storm.stand(it.end)[0] as Vector3).distance_to(it.at) > 75.0)
					var by: Vector3 = c.storm.stand_for(q)[0]
					t.ok(by.distance_to(it.at) < 70.0, "flood %d: the truck gets to the %s, %.0f m" % [n, it.k, by.distance_to(it.at)])
					var lane := c.storm._index().find(Vector2(by.x, by.z))
					t.ok(not lane.is_empty(), "flood %d: and stands on a street there" % n)
				i_.up = was
			if k == "curve":
				var part: Dictionary = c.active.sheet[0]
				t.ok(c.work.clear(part.e, part.from, part.to), "curve %d: nothing stands in the street" % n)
			await c.go_to(c.active)
			var world: World = game.main.world
			if k == "curve":
				t.ok(c.route.jobs.size() == 2, "curve %d at %s: both sides" % [n, c.active.spot])
			else:
				t.ok(c.storm.build(), "%s %d at %s: it stands" % [k, n, c.active.spot])
				for q: Dictionary in c.active.get("drains", []):
					var road := world.ground(q.at, -99.0, q.at.y + 1.5)
					t.ok(absf(road - q.at.y) < 0.35, "%s %d: the drain lies in the street: %.2f" % [k, n, road - q.at.y])
				t.ok(k == "flood" or c.truck.global_position.distance_to(c.storm.focus()) < StormWork.REACH, "%s %d: the hose reaches from where the truck stands" % [k, n])
			if k == "flood":
				var r: Vector2 = c.active.info.reach
				print("    %s: water from %.0f to %.0f of %.0f m, %d things to set up" % [c.active.spot, r.x, r.y, game.main.world.net.edges[c.active.edge].len, c.active.items.size()])
				t.ok(r.y - r.x < 75.0 and r.y - r.x > 16.0, "flood %d: a pond, not a lake" % n)
				for end in 2:
					t.ok(c.active.items.filter(func(q: Dictionary) -> bool: return q.end == end and q.k != "ahead").size() == 2, "flood %d: two barricades at end %d" % [n, end])
				for i in c.active.items.size():
					var q: Dictionary = c.active.items[i]
					for w: Vector3 in [q.at, q.home]:
						if world.ground(w, -99.0) < -90.0:
							continue
						var g := world.ground(w, -99.0, w.y + 6.0)
						t.ok(absf(g - w.y) < 0.8, "flood %d: %s %d stands on the ground: %.2f" % [n, q.k, i, g - w.y])
			c.give_up()
			t.ok(game.main.traffic.closed.is_empty(), "%s %d: nothing is left of it" % [k, n])
	print("  %d signs ahead of a closure too far from it to walk to" % far)
	# Drains that are blocks apart: the street of the last one isn't there yet when the first is looked at.
	for k: String in ["drains", "inlets"]:
		var j := {}
		var most := 0.0
		for n in 40:
			var q := c.make(k)
			var l: Array = q.get("drains", [])
			if l.size() > 1 and l[0].at.distance_to(l[-1].at) > most:
				j = q
				most = l[0].at.distance_to(l[-1].at)
		c.take(j)
		for i in c.active.drains.size():
			await c.go_to(c.active)
			var by: float = c.truck.global_position.distance_to(c.storm.focus())
			t.ok(c.storm.at_drain() == i and c.storm.build() and c.storm._n.has("drain%d" % i) and by < StormWork.REACH, "%s over %.0f m: the truck gets to drain %d, and it is there" % [k, most, i + 1])
			var d: Dictionary = c.active.info.drains[i]
			d.merge({"rake": 0, "look": 0, "muck": 0, "pile": 0, "pipe": 0, "low": d.deep}, true)
		c.storm.again()
		t.ok(c.storm.build(), "%s: taken up again with all of them done" % k)
		c.give_up()


## A drain brings the vacuum truck out under the driver, the next route brings the sweeper back, and each keeps what is in it.
func _swap() -> void:
	c.truck.get_in(p)
	c.truck.load_ = 1.5
	c.truck.tank = 100.0
	var at := c.truck.global_position
	c.take(c.make("drains"))
	await t.frames(4)
	var y := c.truck
	t.ok(y is VacTruck and game.truck == y and GameState.truck == y and p.truck == y and y.driver == p, "the vacuum truck is there and the player sits in it")
	t.ok(y.global_position.distance_to(at) < 0.5 and y.load_ == 0.0 and y.tank == VacTruck.CLEAN and c.vehicle == "vacuum truck", "where the sweeper was, empty and full of water")
	t.ok(c.active.info.drains.filter(func(d: Dictionary) -> bool: return int(d.get("pipe", 0)) > 0).size() == 1, "one pipe is blocked")
	y.load_ = 0.7
	y.tank = 400.0
	var kept := c._more()
	t.ok(kept.hopper == 1.5 and kept.tank == 100.0 and kept.vacuum == [0.7, 400.0], "both are written down: %s" % kept)
	c.give_up()
	c.take(c.make("route"))
	await t.frames(4)
	y = c.truck
	t.ok(not y is VacTruck and y.driver == p and y.load_ == 1.5 and y.tank == 100.0, "the sweeper comes back as it was")
	c.give_up()
	c._bring_back(kept)
	t.ok(c._inside("vacuum") == [0.7, 400.0] and c.truck.load_ == 1.5, "and both come back out of a save")
	c._bring_back({"hopper": 0.5, "tank": 50.0})
	t.ok(c._inside("vacuum") == [0.0, VacTruck.CLEAN] and c.truck.load_ == 0.5, "a save from before there was one gives a full vacuum truck")
	c._bring_back({})
	c.truck.get_out()
	await t.frames(2)


## The vacuum truck from all sides, with the boom out over a drain, and tipping. For the eye: `sweep_vac_look`.
func sweep_vac_look() -> void:
	c._rng.seed = 5
	c.take(c.make("drains"))
	await c.go_to(c.active)
	var y := c.truck as VacTruck
	if y.driver:
		y.get_out()
	await wait(0.5)
	var eye := func(name_: String, from: Vector3, to: Vector3, fov := 42.0) -> void: await view("vac_look_" + name_, y.to_global(from), y.to_global(to), fov)
	await eye.call("front", Vector3(3.9, 1.9, -9.4), Vector3(0, 1.35, -2.6))
	await eye.call("left", Vector3(-10.4, 1.9, -0.8), Vector3(0, 1.5, -0.8))
	await eye.call("right", Vector3(10.4, 2.2, -0.8), Vector3(0, 1.5, -0.8))
	await eye.call("rear", Vector3(-2.8, 2.0, 8.6), Vector3(0, 1.6, 2.6))
	await eye.call("above", Vector3(5.5, 6.4, 6.5), Vector3(0, 1.6, 0.0))
	await eye.call("panel", Vector3(3.2, 1.8, -1.0), Vector3(1.0, 1.7, -0.6), 55.0)
	await eye.call("reel", Vector3(2.0, 1.7, -6.6), Vector3(0, 1.0, -4.6), 55.0)
	y.aim(y.to_global(Vector3(1.6, 1.4, -7.2)))
	await wait(7.0)
	await eye.call("boom", Vector3(9.0, 3.0, -9.0), Vector3(0.4, 1.8, -3.0), 50.0)
	y.aim(Vector3.INF)
	await wait(8.0)
	y.may_tip = Callable()
	y.push("tip")
	await wait(9.0)
	await eye.call("tip", Vector3(7.0, 2.8, 9.0), Vector3(0, 2.0, 2.2), 50.0)
	c.give_up()


## The small sweeper from every side, at work, inside and tipping.
func sweep_small_look() -> void:
	c._rng.seed = 8
	c.take(c.make("bikes"))
	await c.go_to(c.active)
	var y := c.truck
	if y.driver:
		y.get_out()
	await wait(0.5)
	var eye := func(name_: String, from: Vector3, to: Vector3, fov := 42.0) -> void: await view("small_look_" + name_, y.to_global(from), y.to_global(to), fov)
	await eye.call("front", Vector3(2.6, 1.6, -5.6), Vector3(0, 0.95, -1.0))
	await eye.call("left", Vector3(-5.6, 1.5, -0.2), Vector3(0, 0.95, -0.2))
	await eye.call("right", Vector3(5.6, 1.5, -0.2), Vector3(0, 0.95, -0.2))
	await eye.call("rear", Vector3(-1.9, 1.7, 5.0), Vector3(0, 1.0, 1.0))
	await eye.call("above", Vector3(3.2, 4.2, 3.6), Vector3(0, 0.9, 0.0))
	y.get_in(p)
	for k: String in ["brooms", "head", "fan", "water"]:
		y.push(k)
	await wait(2.0)
	await eye.call("work", Vector3(3.0, 1.5, -4.4), Vector3(0.2, 0.4, -1.2), 50.0)
	p.face(0.0, -0.35)
	await wait(0.3)
	await pic("small_look_seat")
	p.face(-0.6, -0.55)
	await wait(0.3)
	await pic("small_look_switches")
	p.face(0.0, -0.08)
	y.reset()
	await wait(2.0)
	y.may_tip = Callable()
	y.push("tip")
	await wait(9.0)
	await eye.call("tip", Vector3(4.2, 1.9, 4.6), Vector3(0, 1.2, 0.8), 50.0)
	t.ok(y is CompactTruck, "the small sweeper is out")
	c.give_up()


## Out of the truck and never into a car: at the door if that is free, or further back, or on the other side.
func _get_out() -> void:
	c._rng.seed = 4
	c.take(c.make("route"))
	await c.go_to(c.active)
	var y := c.truck
	if y.driver == null:
		y.get_in(p)
	var tr: Traffic = game.main.traffic
	var had := tr.cars.duplicate()
	var door := Vector3(-1.75, 0, float(TrashModels.places(RoadTruck.P).front) + 0.6)
	# Cars that are only there for as long as it is asked, so that none of them is driven anywhere.
	var with := func(l: Array) -> Vector3:
		tr.cars.clear()
		for q: Array in l:
			var car := Traffic.Car.new()
			car.pos = y.to_global(q[0])
			car.dir = (y.global_basis * (q[1] as Vector3)).normalized()
			car.length = q[2]
			car.v = q[3]
			tr.cars.append(car)
		var at := y.foot_at(door)
		tr.cars.assign(had)
		return y.to_local(at) if at != Vector3.INF else at
	await t.get_tree().physics_frame
	var at: Vector3 = with.call([])
	t.ok(absf(at.x - door.x) < 0.2 and absf(at.z - door.z) < 0.2, "with nobody about it is at the door: %s" % at)
	at = with.call([[Vector3(-2.7, 0, -2.0), Vector3.FORWARD, 4.7, 1.0]])
	t.ok(at.x < 0.0 and at.z > 0.5 and at.z < 4.0, "beside a car at the door it is further back: %s" % at)
	at = with.call([[Vector3(-2.7, 0, 9.0), Vector3.FORWARD, 4.7, 8.0]])
	t.ok(at.x > 1.0, "in the path of a car that is about to squeeze by it is the other side: %s" % at)
	at = with.call([[Vector3(-3.0, 0, 0.0), Vector3.BACK, 11.8, 0.0]])
	t.ok(at.x > 1.0, "and so it is with a bus all along it: %s" % at)
	at = with.call([[Vector3(-4.6, 0, 9.0), Vector3.FORWARD, 4.7, 12.0]])
	t.ok(at.x < 0.0 and absf(at.z - door.z) < 0.2, "a car in the next lane changes nothing: %s" % at)
	at = with.call([[Vector3(-2.7, 0, 0.0), Vector3.FORWARD, 11.8, 1.0], [Vector3(2.7, 0, 0.0), Vector3.FORWARD, 11.8, 1.0]])
	t.ok(at == Vector3.INF, "with cars on both sides nobody gets out")
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 2.4, 3.0)
	cs.shape = box
	wall.add_child(cs)
	game.main.add_child(wall)
	wall.global_transform = y.global_transform * Transform3D(Basis.IDENTITY, Vector3(-1.75, 1.2, door.z))
	await t.get_tree().physics_frame
	await t.get_tree().physics_frame
	at = with.call([])
	t.ok(at.x < 0.0 and at.z - door.z > 1.6, "past a wall at the door: %s" % at)
	wall.queue_free()
	await t.frames(2)
	y.speed = 0.0
	y.get_out()
	t.ok(p.truck == null and y.driver == null, "and then the player is out")
	c.give_up()
	await t.frames(2)


## The truck from all sides: standing, at work, tipping, at night. For the eye: `sweep_look`.
func sweep_look() -> void:
	c._rng.seed = 4
	c.take(c.make("route"))
	await c.go_to(c.active)
	var y := c.truck
	if y.driver:
		y.get_out()
	await wait(0.5)
	var tris := 0
	var n := 0
	for m: MeshInstance3D in y.find_children("*", "MeshInstance3D", true, false):
		n += 1
		var some := 0
		for i in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(i)
			some += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
		if m.visibility_range_begin == 0.0:
			tris += some
		else:
			print("    from far away: %d triangles" % some)
	print("  the sweeper: %d meshes, %d triangles near by" % [n, tris])
	var eye := func(name_: String, from: Vector3, to: Vector3, fov := 42.0) -> void:
		# Nobody drives up between the camera and the truck.
		c._make_room(y.global_position)
		await view("sw_look_" + name_, y.to_global(from), y.to_global(to), fov)
	await eye.call("front", Vector3(3.6, 1.9, -8.6), Vector3(0, 1.35, -2.6))
	await eye.call("left", Vector3(-9.6, 1.9, -0.6), Vector3(0, 1.45, -0.4))
	await eye.call("right", Vector3(9.6, 2.2, -0.6), Vector3(0, 1.45, -0.4))
	await eye.call("rear", Vector3(-2.6, 2.0, 8.2), Vector3(0, 1.5, 2.6))
	await eye.call("above", Vector3(5.5, 6.0, 6.5), Vector3(0, 1.4, 0.0))
	await eye.call("side_close", Vector3(3.6, 1.6, -0.9), Vector3(0.9, 0.95, -0.6), 60.0)
	y.brooms = true
	y.head = true
	y.water = true
	y.fan = true
	y.get_in(p)
	await wait(2.0)
	await eye.call("work", Vector3(4.6, 1.5, -5.2), Vector3(0.8, 0.8, -1.2), 50.0)
	await eye.call("broom", Vector3(2.9, 0.9, -3.2), Vector3(1.0, 0.35, -1.4), 55.0)
	await pic("sw_look_cab")
	p.face(-0.55, -0.62)
	await pic("sw_look_console")
	p.face(0.0, -0.08)
	y.brooms = false
	y.head = false
	y.water = false
	y._backing = true
	y.load_ = 3.0
	y.may_tip = Callable()
	y.tip = true
	await wait(4.5)
	await eye.call("tip", Vector3(5.6, 2.6, 7.4), Vector3(0, 2.0, 1.4), 50.0)
	await wait(1.5)
	await eye.call("tip_side", Vector3(8.2, 3.0, 2.4), Vector3(0, 2.0, 0.6), 50.0)
	y.tip = false
	await wait(7.0)
	await eye.call("far", Vector3(0.4, 3.0, -72.0), Vector3(0, 1.4, 0.0), 10.0)
	await eye.call("near", Vector3(0.4, 2.8, -60.0), Vector3(0, 1.4, 0.0), 12.0)
	game.signals.clock = 21.5 * 3600.0
	game.main.sky.hour = 21.5
	y.brooms = true
	y.head = true
	await wait(2.0)
	await eye.call("night", Vector3(-3.6, 2.0, 8.4), Vector3(0, 1.4, 1.0), 50.0)
	await eye.call("night_front", Vector3(4.6, 1.8, -8.0), Vector3(0, 1.2, -2.0), 50.0)
	t.ok(y._parts.size() > 8, "all of it is there")


## A bus on its route and a car, sent at the closed street from either end: each finds another way, and nobody is left
## standing at the barricades.
func _turned_away() -> void:
	var tr: Traffic = game.main.traffic
	var here := c.storm.lanes(c.active.edge, 0) + c.storm.lanes(c.active.edge, 1)
	var sent := []
	for end in 2:
		var into := c.storm.lanes(c.active.edge, end)
		for l: int in tr.net.lanes.size():
			var way := range(tr.lane(l).next.size()).filter(func(i: int) -> bool: return tr.lane(l).next[i].to in into)
			if way.is_empty() or l in here or tr.lane(l).length < 60.0:
				continue
			for i in range(tr.cars.size() - 1, -1, -1):
				if tr.cars[i].lane == l:
					tr._remove(i)
			var bus := tr.put_bus(l, tr.lane(l).length - 45.0, {l: way[0]}, [])
			var car := tr.add_car(l, tr.lane(l).length - 25.0, way[0], 4.0)
			for q: Traffic.Car in [bus, car]:
				if q:
					sent.append([q, l, end])
			break
	t.ok(sent.size() == 4, "flood: a bus and a car come at each end (%d)" % sent.size())
	var went := {}
	var in_ := 0
	for n in 240:
		await wait(0.5)
		for q: Traffic.Car in tr.cars:
			if q.lane in here:
				in_ += 1
				if in_ < 12:
					print("    in the closed street: car %d%s%s, %.1f of %.1f m at %.1f m/s, closed from %s, %s" % [q.uid, " with its lights on" if q.beacon else "", " sent by the test" if sent.any(func(x: Array) -> bool: return x[0] == q) else "", q.s, tr.lane(q.lane).length, q.v, tr.closed.get(q.lane), "in a junction to %s" % q.link.get("to") if not q.link.is_empty() else "in its lane"])
		for q: Array in sent:
			if not q[0] in tr.cars or q[0].lane != q[1]:
				went[q[0].uid] = true
		if went.size() == sent.size() and n > 30:
			break
	t.ok(in_ == 0, "flood: nobody drives into the closed street (%d)" % in_)
	t.ok(went.size() == sent.size(), "flood: they all found another way: %d of %d, the rest at %s" % [went.size(), sent.size(), sent.filter(func(q: Array) -> bool: return not went.has(q[0].uid)).map(func(q: Array) -> String: return "%s, %.0f m short" % [q[0].kind, tr.lane(q[1]).length - q[0].s])])
