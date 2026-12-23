extends Node
## Playing together in the real city, with no window: this program is the host, and a second player who is only a
## connection joins it over the computer's own network. What the host does in each trade has to reach them, and what
## they do has to reach the host.
##   godot --headless --path game res://scenes/share_city_test.tscn -- --test
## `--only=far` has the other on the far side of the city instead. `--only=power,road` runs those trades, and `--only=fire` none of them: it leaves the joining and the fire engine.

static var PORT := 24950 + OS.get_process_id() % 1000     # its own, so that several of these can run at once


## The other player: Party's own calls, and nothing behind them but what they keep.
class Guest:
	extends Node
	var got := {}                    # kind -> the last of it
	var shown: Shown
	var facts := {}                  # table -> {key: value}
	var bytes := 0

	func say(kind: String, data: Variant) -> void:
		_got.rpc_id(1, kind, data)

	func hear(l: Array) -> void:
		for c: Array in l:
			var t: Dictionary = facts.get_or_add(c[0], {})
			if c[2] == null:
				t.erase(c[1])
			else:
				t[c[1]] = c[2]

	func _ask() -> void:
		var ask := shown.ask()
		if not ask.is_empty():
			say("want", ask)

	func _take(kind: String, data: Variant) -> void:
		got[kind] = data
		match kind:
			"welcome":
				var all: Dictionary = Party._unpack(data.facts)
				for k: String in all:
					facts[k] = {}
					for q: Variant in all[k]:
						facts[k][q] = all[k][q][0]
			"facts": hear(Party._unpack(data))
			"scene":
				bytes += data.size()
				var d: Dictionary = Party._unpack(data)
				if d.has("all"):
					shown.clear()
					shown.put(d.all)
				else:
					shown.drop(d.gone)
					shown.put(d.new)
					shown.move(d.rest, true)
				_ask()
			"moves":
				bytes += data.size()
				shown.move(Party._unpack(data), true)
			"shape":
				bytes += data.size()
				var q: Array = Party._unpack(data)
				shown.got(q[0], q[1])
				_ask()

	@rpc("any_peer", "call_remote", "reliable", 1)
	func _got(kind: String, data: Variant) -> void:
		_take(kind, data)

	@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
	func _quick(kind: String, data: Variant) -> void:
		_take(kind, data)

	@rpc("any_peer", "call_remote", "unreliable_ordered", 3)
	func _voice(_near: bool, _b: PackedByteArray) -> void:
		pass


var checks := 0
var fails := 0
var g: Game
var guest := Guest.new()
var id := 0
var _pose_t := 0.0
var there := Vector3.INF             # where the other is; beside the host when it is INF


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FAIL  ", what)


func until(what: Callable, secs := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await get_tree().process_frame
	return false


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await until(func() -> bool: return is_instance_valid(Party.game) and Party.game.ready_, 60.0)
	g = Party.game
	GameState.trade = str(GameState.args.get("only", "radio")).get_slice(",", 0).replace("fire", "radio").replace("far", "radio")
	await g.begin("practice")
	# Something was done before anybody came.
	g.water.net.turn(33, 0.0)
	ok(Party.open(PORT), "a company opens")
	await _joins()
	if GameState.args.get("only") == "far":
		await _far()
		_end()
		return
	# The two with a truck of their own come last: nobody goes back to the van from one of those.
	for t: Array in [["radio", []], ["cell", []], ["paving", []], ["water", ["break"]], ["power", ["squirrel", "pole_hit"]], ["snow", ["priority"]], ["engine", ["car_fire", "wires"]], ["sanitation", ["trash"]], ["road", ["pothole", "crosswalk"]], ["police", ["dark", "disabled"]]]:
		if not GameState.args.has("only") or t[0] in str(GameState.args.only).split(","):
			await _trade(t[0], t[1])
	await _sends()
	await _back()
	await _turnout()
	_end()


func _end() -> void:
	print("share city: %d checks, %d failed" % [checks, fails])
	Party.leave()
	get_tree().quit(1 if fails else 0)


func _joins() -> void:
	var root := Node.new()
	root.name = "Elsewhere"
	get_tree().root.add_child(root)
	var api := SceneMultiplayer.new()
	get_tree().set_multiplayer(api, root.get_path())
	guest.name = "Party"
	guest.shown = Shown.new()
	guest.shown.world = g.main.world
	root.add_child(guest)
	guest.add_child(guest.shown)
	var p := ENetMultiplayerPeer.new()
	p.create_client("127.0.0.1", PORT, 4)
	api.multiplayer_peer = p
	ok(await until(func() -> bool: return p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED), "somebody connects")
	id = api.get_unique_id()
	guest.say("hello", {"version": Party._version(), "map": Party._map_mark(), "name": "Bo", "trade": ""})
	ok(await until(func() -> bool: return guest.got.has("welcome")), "and is let in: %s" % guest.got.get("no", ""))
	ok(guest.facts.get("water.valves", {}).get(33) == 0.0, "a valve that was shut before they came is shut for them")
	guest.got.erase("welcome")
	guest.say("hello", {"version": Party._version(), "map": Party._map_mark(), "name": "Mallory", "trade": ""})
	await get_tree().create_timer(0.5).timeout
	ok(Party.who[id].name == "Bo" and not guest.got.has("welcome"), "and once in, they are not let in again")


func _process(delta: float) -> void:
	_pose_t -= delta
	if id == 0 or _pose_t > 0.0 or not g.started:
		return
	_pose_t = 0.1
	# They stand a little way from the host, wherever that is.
	var at := g.player.global_position + Vector3(6, 0, 6) if there == Vector3.INF else there
	guest._quick.rpc_id(1, "pose", [at, 0.0, 0.0, false, false, Transform3D(Basis.IDENTITY, at + Vector3(4, 0, 0)), "service", 0.0, false])


## The host works in a trade; its jobs are seen by the other.
func _trade(trade: String, which: Array) -> void:
	if g.trade != trade:
		GameState.trade = trade
		await g.begin("practice")
	var c: Crew = g.crews[trade]
	if which.is_empty():
		which = c.kinds().keys().filter(func(k: String) -> bool: return k not in c.planned()).slice(0, 2)
	for kind: String in which:
		var j := c.make(kind)
		if not j.has("spot"):
			ok(false, "%s: %s has a place" % [trade, kind])
			continue
		c.take(j)
		await c.go_to(j)
		await get_tree().create_timer(3.0).timeout
		var name_ := "%s, %s" % [trade, kind]
		ok(id in Party.works._viewers or Party.works.roots().is_empty(), "%s: the other is shown it" % name_)
		var there := await until(_same, 12.0)
		ok(there, "%s: they have all %d nodes, %d still to come %s" % [name_, Party.works._show._was.size(), guest.shown.wants.size(), _first()])
		var us := Time.get_ticks_usec()
		for i in 5:
			Party.works._show.gather(Party.works.roots())
		print("  %s: %d nodes, %.0f KB so far, %.1f ms to look through, facts: %s" % [name_, guest.shown.nodes.size(), guest.bytes / 1024.0, (Time.get_ticks_usec() - us) / 5000.0, _facts()])
		ok(_told(), "%s: what is changed in the city is known to them" % name_)
		if trade == "snow":
			await _plows()
		if trade == "police" and kind == "dark":
			await _by_hand(j.site)
		c.give_up()
		await get_tree().create_timer(0.8).timeout
		ok(_told(), "%s: and that it is over" % name_)


## The snow lies the same for both, and either may plow it.
func _plows() -> void:
	var f := g.winter.field
	var e := int(g.snow.route.jobs[0].e)
	var t := f.street(e)
	f.plow(t, 0, -4.0, 4.0, 1)
	ok(await until(func() -> bool: return guest.facts.get("snow.streets", {}).has(Vector2i(e, 0))), "the other sees what was plowed")
	ok(guest.facts.get("snow.storm", {}).has(1), "and knows of the winter")
	var d := f.cells_of(t, 0)
	d.fill(0.125)
	guest.say("facts", Party._pack([["snow.streets", Vector2i(e, 0), [7, d]]]))
	ok(await until(func() -> bool: return t.work[0] == 7), "what they plow is plowed here")
	ok(absf(t.loose[0] - 0.125) < 0.1 and absf(t.bank[0][0] - 0.125) < 0.01, "and as deep as they left it: %.2f" % t.loose[0])


## The other directs traffic at the next signal, where the host runs the cars.
func _by_hand(but: SignalSite) -> void:
	var s: SignalSite = null
	for q in g.signals.awake:
		if q != but and q.approaches.size() == 4 and (s == null or q.at.distance_to(g.where()) < s.at.distance_to(g.where())):
			s = q
	ok(s != null, "there is another signal near by")
	if s == null:
		return
	var node := int(s.d.node)
	var row := {"by": id, "post": ["node", node], "on": true, "counts": false, "says": s.approaches.map(func(_a: Dictionary) -> String: return Officer.STOP), "sees": [true, true, false], "at": s.at, "waves": {}, "pour": [], "kids": [], "train": [], "car": [], "scene": [], "gates": -1, "dark": -1}
	guest.say("facts", Party._pack([["police.posts", str(id), row]]))
	ok(await until(func() -> bool: return g.main.traffic.officers.has(node)), "the host's cars go by the other's hand")
	ok(await until(func() -> bool: return guest.facts.get("police.tally", {}).has(str(id))), "and the other hears what came of it")
	guest.say("facts", Party._pack([["police.posts", str(id), null]]))
	ok(await until(func() -> bool: return not g.main.traffic.officers.has(node)), "and they are free again when the other goes")


func _same() -> bool:
	var was: Dictionary = Party.works._show._was
	return guest.shown.wants.is_empty() and guest.shown.nodes.size() == was.size() and was.keys().all(func(q: int) -> bool: return is_instance_valid(guest.shown.nodes.get(q)))


## What is missing, for the message.
func _first() -> String:
	for q: String in guest.shown.wants:
		return "%s is %s" % [q, Party.works._show.res.get(q)]
	return ""


func _facts() -> String:
	var out := []
	for k: String in guest.facts:
		if not guest.facts[k].is_empty():
			out.append("%s %d" % [k, guest.facts[k].size()])
	return ", ".join(out)


## Every table of the host, as the other has it.
func _told() -> bool:
	var l := Party.works.facts
	for k: String in l.tables:
		var now: Dictionary = l.tables[k].read.call()
		var has: Dictionary = guest.facts.get(k, {})
		for q: Variant in now:
			if not has.has(q) or l._like(l.tables[k], q, has[q]) != l._like(l.tables[k], q, now[q]):
				print("      ", k, " ", q, " is ", now[q], ", they have ", has.get(q))
				return false
		if has.size() != now.size():
			print("      ", k, ": they have ", has.keys(), ", it is ", now.keys())
			return false
	return true


## The other asks for an engine where the host runs the streets.
func _sends() -> void:
	var t: Turnout = g.main.dress.turnout
	var p: Premises.Place = null
	for q in g.main.premises.places:
		if p == null and q.d.plan == "fire_station":
			p = q
	t.tested = true
	await g.visit(p, false)
	# They know who runs the streets a little before the host does: what they ask for then must not be lost.
	Party._t["lead"] = Party.now() + 1.5
	Party.followers = []
	guest.say("engine", ["to", p.gate(-3.0) + Vector3(0, 0, 250)])
	await get_tree().create_timer(0.5).timeout
	ok(t.state == "", "nobody is sent before the host knows whose streets they are")
	ok(await until(func() -> bool: return t.state == "muster"), "then an engine is sent for the other")
	ok(await until(func() -> bool: return guest.got.get("station", []).size() > 2), "and they are told of it")
	guest.say("engine", ["leave", p.gate(-3.0) + Vector3(0, 0, 250)])
	ok(await until(func() -> bool: return t.state == ""), "and it stays when they have done with it")
	g.fire.clear()
	t.drop()
	t.tested = false


## What the other does.
func _back() -> void:
	var r: RadioSite = g.radio.world.net.sites[0]
	var broken: Dictionary = r.rec.tx.duplicate(true)
	broken.coax.state = "crushed"
	guest.say("facts", Party._pack([["water.valves", 33, null], ["water.hydrants", 3, 1.0], ["streets.closed", 9, 20.0], ["power.out", "job@%d" % id, {"secs": [2], "tx": []}], ["radio.sites", r.id + ".tx", broken]]))
	ok(await until(func() -> bool: return g.water.net.opening(33) == 1.0 and g.water.net.hyd_open.get(3) == 1.0), "the other opens the valve again and a hydrant")
	ok(g.main.traffic.closed.get(9) == 20.0, "and closes a lane")
	ok(g.main.world.grid.live.count(0) > 0, "and has the power off")
	ok(r.rec.tx.coax.state == "crushed", "and a radio site is broken")
	guest.say("facts", Party._pack([["radio.sites", r.id + ".tx", null]]))
	ok(await until(func() -> bool: return r.rec.tx.coax.state == r.good.tx.coax.state), "and mended")
	guest.multiplayer.multiplayer_peer.close()
	id = 0
	# When the goodbye is lost, on a busy computer, the network takes a while to notice.
	var since := Time.get_ticks_msec()
	ok(await until(func() -> bool: return Party.who.size() == 1, 40.0), "they leave")
	print("  gone after %.1f s" % ((Time.get_ticks_msec() - since) / 1000.0))
	ok(not g.main.traffic.closed.has(9) and g.main.world.grid.live.count(0) == 0 and g.water.net.hyd_open.is_empty(), "their lane opens, the lights come on and the hydrant is shut")
	ok(Party.works._viewers.is_empty(), "and nobody is shown anything")


## An engine that somebody else plays out.
func _turnout() -> void:
	var t: Turnout = g.main.dress.turnout
	ok(t.seen().is_empty(), "no engine is out")
	for p in g.main.premises.places:
		if p.d.plan == "fire_station":
			await g.visit(p, false)
			break
	await until(func() -> bool: return g.main.dress.stages.values().any(func(s: Stage) -> bool: return not s.rigs.is_empty()))
	for k: String in g.main.dress.stages:
		var s: Stage = g.main.dress.stages[k]
		if s.rigs.is_empty():
			continue
		var home: Transform3D = s.rigs[0].node.global_transform
		var out := home.translated(Vector3(0, 0, 6))
		t.follow([k, 0, "out", out, true, true])
		ok(t.state == "out" and g.fire.rolling == s.rigs[0].node, "an engine rolls out as it does for the other")
		await get_tree().create_timer(0.8).timeout
		ok(s.rigs[0].node.global_position.distance_to(out.origin) < 0.2, "over the apron")
		t.follow([k, 0, "away", out, true, false])
		ok(not s.rigs[0].node.visible and g.fire.rolling == null, "and is gone")
		t.follow([])
		ok(s.rigs[0].node.visible and s.rigs[0].node.global_transform.is_equal_approx(home) and t.state == "", "and stands in its house again")
		return
	ok(false, "a fire station stands, with an engine in it")


# ---------------------------------------------------------------- far apart

## The cars in the last packet they were sent: number -> where.
func _sent_cars() -> Dictionary:
	var out := {}
	var b: PackedByteArray = guest.got.get("cars", PackedByteArray())
	if b.is_empty():
		return out
	for i in b.decode_u16(4):
		var o := 6 + i * Wire.CAR
		out[b.decode_u32(o)] = Vector3(b.decode_float(o + 9), b.decode_float(o + 13), b.decode_float(o + 17))
	return out


## The other is on the far side of the city: the host runs the traffic, the people and the signals there for them, and
## loads no more of it than what is solid.
func _far() -> void:
	var main: Node3D = g.main
	g.signals.set_clock(17.0 * 3600.0)
	guest.say("trade", "radio")
	ok(await until(func() -> bool: return Party.who[id].trade == "radio"), "they take up a trade")
	var here := g.where()
	var world: World = main.world
	var traffic: Traffic = main.traffic
	await get_tree().create_timer(12.0).timeout
	await _frames("near each other", 5.0)
	# A signal with people and cars about it, a long way off.
	var s: SignalSite = null
	for q in g.signals.sites:
		if q.at.distance_to(here) > 2500.0 and q.d.district == "downtown" and q.approaches.size() == 4 and not q.d.crosswalks.is_empty():
			s = q
			break
	if s == null:
		for q in g.signals.sites:
			if q.at.distance_to(here) > 2500.0 and q.approaches.size() == 4 and not q.d.crosswalks.is_empty():
				s = q
				break
	ok(not s.awake, "nothing runs there yet")
	there = s.at + Vector3(12, 0, 12)
	ok(await until(func() -> bool: return id in Party.followers and main.foci.list.size() == 1), "the host runs the streets there")
	ok(await until(func() -> bool: return s.awake and s.catch_up <= 0, 20.0), "the signal there runs")
	ok(await until(func() -> bool: return guest.got.get("cars", PackedByteArray()).size() > 6 and traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_to(there) < 400.0).size() > 12, 20.0), "there are cars there")
	var was := _sent_cars()
	ok(not was.is_empty() and was.values().all(func(p: Vector3) -> bool: return p.distance_to(there) < 520.0), "they are sent the cars round them, and no others: %d" % was.size())
	ok(await until(func() -> bool:
		var now := _sent_cars()
		return now.keys().any(func(c: int) -> bool: return was.has(c) and now[c].distance_to(was[c]) > 5.0)), "and these drive")
	var states := {}
	ok(await until(func() -> bool:
		var d: Array = guest.got.get("site", [])
		if not d.is_empty() and d[0] == s.id:
			states[hash(d[1])] = true
		return states.size() > 3, 30.0), "they are told what the signal shows, as it changes: %d" % states.size())
	var ways := Wire.sane("riders", guest.got.get("riders"))
	var riding: PackedFloat32Array = guest.got.get("riders", PackedFloat32Array())
	ok(ways and range(0, riding.size(), Cyclists.PARTS).all(func(i: int) -> bool: return Vector3(riding[i + 3], riding[i + 4], riding[i + 5]).distance_to(there) < 320.0), "and of who rides a bicycle near them")
	ok(await until(func() -> bool: return world._plain.get(world.key_at(there)) is Node3D, 20.0), "what is solid there is loaded")
	ok(world.near_square(world.key_at(there)) == null, "and nothing else of it")
	ok(world.ground(there, -99.0) > -90.0, "so that people stand on the ground: %.1f" % world.ground(there, -99.0))
	ok(not g.signals.views.has(s.id), "the host draws nothing of the signal")
	ok(await until(func() -> bool: return g.peds.list.any(func(w: Pedestrians.Walker) -> bool: return w.node.position.distance_to(there) < 260.0), 40.0), "people walk there")
	ok(await until(func() -> bool: return guest.got.get("folk", []).size() > 0), "and they see them")
	ok(g.peds.list.all(func(w: Pedestrians.Walker) -> bool: return w.node.position.distance_to(there) > 260.0 or not w.node.visible), "the host does not draw those")
	ok(traffic._count() <= traffic.wanted() + 3, "the host's own streets are no fuller: %d of %d" % [traffic._count(), traffic.wanted()])
	await _frames("far apart", 5.0)
	# The host goes somewhere else: what the other sees goes on.
	var before := _sent_cars().keys()
	traffic.populate()
	await get_tree().create_timer(0.4).timeout
	# They come in parts, and only the last one is kept here.
	ok(await until(func() -> bool: return before.any(func(c: int) -> bool: return _sent_cars().has(c)), 2.0), "filling the host's streets leaves theirs alone")
	# Those who stop cars themselves run their own.
	guest.say("trade", "police")
	ok(await until(func() -> bool: return Party.followers.is_empty() and main.foci.list.is_empty()), "a police officer far away runs their own streets")
	ok(await until(func() -> bool: return world._plain.is_empty() and not s.awake), "and nothing is kept there for them")
	guest.say("trade", "radio")
	ok(await until(func() -> bool: return id in Party.followers), "and not in another trade")
	# Next to the host.
	there = Vector3.INF
	ok(await until(func() -> bool: return main.foci.list.size() == 1 and main.foci.list[0].at.distance_to(g.where()) < 40.0), "they come to the host")
	await get_tree().create_timer(3.0).timeout
	ok(traffic.cars.size() <= traffic.wanted() * 1.25 + 8, "two together have the cars of one: %d, %d wanted" % [traffic.cars.size(), traffic.wanted()])
	ok(world._plain.is_empty(), "and one city's squares")
	guest.multiplayer.multiplayer_peer.close()
	id = 0
	ok(await until(func() -> bool: return Party.who.size() == 1 and main.foci.list.is_empty(), 40.0), "they leave, and nobody else is looked after")


## What a frame of all this takes, with nothing drawn.
func _frames(what: String, secs: float) -> void:
	var n := 0
	var worst := 0
	var from := Time.get_ticks_usec()
	var last := from
	while last - from < secs * 1000000.0:
		await get_tree().process_frame
		worst = maxi(worst, Time.get_ticks_usec() - last)
		last = Time.get_ticks_usec()
		n += 1
	print("  %s: %.1f ms a frame, %.1f at worst, %d cars, %d signals, %d people, %d riders, %d solid squares, %.0f MB" % [what, (last - from) / 1000.0 / n, worst / 1000.0, g.main.traffic.cars.size(), g.signals.awake.size(), g.peds.list.size(), g.main.traffic.riders.list.size(), g.main.world._plain.size(), OS.get_static_memory_usage() / 1e6])
