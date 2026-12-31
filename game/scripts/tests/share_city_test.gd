extends Node
## Playing together in the real city, with no window: this program is the host, and a second player who is only a
## connection joins it over the computer's own network. What the host does in each trade has to reach them, and what
## they do has to reach the host.
##   godot --headless --path game res://scenes/share_city_test.tscn -- --test
## `--only=far` has the other on the far side of the city instead.
## `--only=seen` has them see who comes when the radio sends somebody.
## `--only=power,road` runs those trades, and `--only=fire` none of them: it leaves the joining and the fire engine.
## `--every` does every kind of job of the trades in `--only`.
## `--seed=5 --many=20000` spoils more messages than it does otherwise, and others. `--calls=3000`: as many calls of each trade.

## The trades that are gone through, and what of each when nothing more is asked for. A new trade belongs in here: see
## "Adding a trade" in docs/testing.md. Those with a truck of their own come last: nobody goes back to
## the van from one, and the ambulance is made of it.
const TRADES := {"radio": [], "cell": [], "paving": ["pothole", "crack", "pothole:leak", "crack:wide"], "metro": [], "water": ["break"], "power": ["squirrel", "pole_hit"], "medic": ["chest", "stroke"], "snow": ["priority", "priority:cold", "hydrant:lost", "drain"], "sweep": ["route", "flood"], "engine": ["car_fire", "wires"], "sanitation": ["trash", "trash:moveout"], "road": ["pothole", "crosswalk", "pothole:old", "signdown:tagged", "debris"], "zone": ["inspect", "flag", "inspect:hit"], "parking": ["meters", "hydrant", "bus:van"], "police": ["dark", "disabled", "disabled:flat", "disabled:empty"], "tow": ["rollover", "crash"], "bus": ["short", "detour", "inspect:clean"]}
## Those that put nothing in the street and have no tables, and those that are still to come.
const WITHOUT := ["fire", "dispatch"]
const TO_COME := []

## Several of these run side by side: each has a port of its own, or they would join each other.
var port := 25100 + OS.get_process_id() % 4000


## The other player: Party's own calls, and nothing behind them but what they keep.
class Guest:
	extends Node
	var got := {}                    # kind -> the last of it
	var shown: Shown
	var facts := {}                  # table -> {key: value}
	var bytes := 0

	func say(kind: String, data: Variant) -> void:
		_got.rpc_id(1, kind, data)

	var cars := {}                    # number -> where, from all the parts of the last whole round
	var _round := -1
	var _coming := {}
	var keep: Variant = null          # every packet of them, while this is a list

	## A round of the traffic comes in several packets, and is over when the next one begins.
	func _cars(b: PackedByteArray) -> void:
		if keep != null:
			keep.append(b)
		if b.decode_u16(0) != _round:
			_round = b.decode_u16(0)
			cars = _coming
			_coming = {}
		for i in b.decode_u16(4):
			var o := 6 + i * Wire.CAR
			_coming[b.decode_u32(o)] = Vector3(b.decode_float(o + 9), b.decode_float(o + 13), b.decode_float(o + 17))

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
				var all: Dictionary = Party._unpack(data.facts, 1 << 24)
				for k: String in all:
					facts[k] = {}
					for q: Variant in all[k]:
						facts[k][q] = all[k][q][0]
			"cars": _cars(data)
			"facts": hear(Party._unpack(data, 1 << 24))
			"scene":
				bytes += data.size()
				var d: Dictionary = Party._unpack(data, 1 << 24)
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
				shown.move(Party._unpack(data, 1 << 24), true)
			"shape":
				bytes += data.size()
				var q: Array = Party._unpack(data, 1 << 24)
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
var wheels := []                     # the other's bicycle
var house: Premises.Place = null     # where something was done before anybody came
var thrown: SignalSite = null


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FAIL  ", what)


func until(what: Callable, secs := 40.0) -> bool:
	var end := Dice.msec() + int(secs * 1000.0)
	while Dice.msec() < end:
		if what.call():
			return true
		await get_tree().process_frame
	return false


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await until(func() -> bool: return is_instance_valid(Party.game) and Party.game.ready_, 180.0)
	g = Party.game
	if GameState.args.get("only") == "seen":
		await _seen()
		_end()
		return
	GameState.trade = str(GameState.args.get("only", "radio")).get_slice(",", 0).replace("fire", "radio").replace("metro", "radio").replace("far", "radio")    # those have no shop with doors near by
	await g.begin("practice")
	# Something was done before anybody came.
	g.water.net.turn(33, 0.0)
	# A switch thrown at a cabinet, with nothing replaced: first, for going there may take down the building.
	thrown = g.signals.awake[0] if not g.signals.awake.is_empty() else null
	if thrown:
		var stood := g.player.global_transform
		g.player.global_position = Vector3(thrown.d.cabinet.p[0], g.player.global_position.y, thrown.d.cabinet.p[2])
		thrown.cab.shorts.append([2, 3])
		Input.action_press("work")
		await get_tree().process_frame
		await get_tree().process_frame
		Input.action_release("work")
		g.player.global_transform = stood
	# The city has to have followed the player back, or it may still take down what is far from the cabinet.
	await until(func() -> bool: return g.main.premises.focus.distance_to(g.where()) < 1.0)
	# One that stays: what is up only because the cabinet was near it is taken down again before anybody comes.
	var stays := func(q: Premises.Place) -> bool: return q.ready and q.gap(g.where()) < Premises.DROP and not Share.building(q).doors.is_empty()
	ok(await until(func() -> bool: return g.main.premises.places.any(stays), 180.0), "a building stands near the host")
	for q: Premises.Place in g.main.premises.places.filter(stays):
		if house == null or q.gap(g.where()) < house.gap(g.where()):
			house = q
	if house == null:
		_end()
		return
	house.system.silenced = true
	for i in 20:
		if Party.open(port):
			break
		port += 1
	ok(Party.on and Party.host, "a company opens")
	if not Party.on or not await _joins():
		_end()
		return
	if GameState.args.get("only") == "far":
		await _far()
		_end()
		return
	for t: String in g.crews:
		ok(TRADES.has(t) or t in WITHOUT or t in TO_COME, "%s is not gone through here: add it to TRADES in share_city_test.gd" % t)
	var open_ := Party.works.facts.open_to_all()
	ok(open_.is_empty(), "%s: a table in shared() ends with a function that says what belongs in it. See Ledger.table" % [open_])
	await _stands()
	await _pumps()
	await _rides()
	for t: String in TRADES:
		if not GameState.args.has("only") or t in str(GameState.args.only).split(","):
			await _trade(t, TRADES[t])
		if id == 0:
			_end()               # they were dropped, and nothing after this would say why
			return
	await _sends()
	await _back()
	await _turnout()
	await _real()
	_books()
	await _on_top()
	_halves()
	await _hostile()
	await _flood()
	_end()


func _end() -> void:
	print("share city: %d checks, %d failed" % [checks, fails])
	Party.leave()
	get_tree().quit(1 if fails else 0)


## The network says that the connection is gone, though nobody has left.
func _dropped() -> void:
	if id != 0:
		id = 0
		ok(false, "the other stays connected")


func _joins() -> bool:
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
	p.create_client("127.0.0.1", port, 4)
	api.multiplayer_peer = p
	ok(await until(func() -> bool: return p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED), "somebody connects")
	if p.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	id = api.get_unique_id()
	api.server_disconnected.connect(_dropped)
	Party.multiplayer.peer_disconnected.connect(func(_i: int) -> void: _dropped())
	guest.say("hello", {"version": Party._version(), "map": Party._map_mark(), "name": "Bo", "trade": ""})
	ok(await until(func() -> bool: return guest.got.has("welcome")), "and is let in: %s" % guest.got.get("no", ""))
	ok(guest.facts.get("water.valves", {}).get(33) == 0.0, "a valve that was shut before they came is shut for them")
	var places: Variant = Party._unpack(guest.got.welcome.places)
	ok(house != null and places is Dictionary and places.has(house.id) and places[house.id].sys.silenced and Fit.building(house, places[house.id]), "so is what was done in a building: %s, standing %s, %s" % [house.id if house else "none", house != null and house.ready, places[house.id].sys if places is Dictionary and house and places.has(house.id) else "not told"])
	var sites: Variant = Party._unpack(guest.got.welcome.sites)
	ok(thrown != null and sites is Dictionary and sites.has(thrown.id) and sites[thrown.id].cab.shorts == [[2, 3]], "and what was done at a cabinet")
	guest.got.erase("welcome")
	guest.say("hello", {"version": Party._version(), "map": Party._map_mark(), "name": "Mallory", "trade": ""})
	await get_tree().create_timer(0.5).timeout
	ok(Party.who[id].name == "Bo" and not guest.got.has("welcome"), "and once in, they are not let in again")
	return id != 0


func _process(delta: float) -> void:
	_pose_t -= delta
	if id == 0 or _pose_t > 0.0 or not g.started:
		return
	_pose_t = 0.1
	# They stand a little way from the host, wherever that is, or where they have been put.
	var at := g.player.global_position + Vector3(6, 0, 6) if there == Vector3.INF else there
	guest._quick.rpc_id(1, "pose", [at, 0.0, 0.0, false, false, Transform3D(Basis.IDENTITY, at + Vector3(4, 0, 0)), "service", 0.0, false, wheels])


## The other is in a building, and the host goes far away: it stays up here, as the host has it, until the other goes as
## well. What was done in one that has been taken down is still told to whoever comes later.
func _stands() -> void:
	var home := g.player.global_transform
	var p := house
	p.system.silenced = true
	var valve: Device = null
	for d: Device in Share._devices(p):
		if valve == null and d.system and d.valve_open and d.kind() in ["valve", "osy", "riser", "control_valve"]:
			valve = d
	if valve:
		valve.valve_open = false
		p.system.add_supervisory("valve:%d" % valve.get_instance_id(), "VALVE CLOSED")
	else:
		p.system.add_supervisory("valve:%d" % (Share._devices(p)[0] as Device).get_instance_id(), "VALVE CLOSED")
	var st := Share.building(p)
	ok(st.sys.supervisories.keys().any(func(k: String) -> bool: return k.begins_with("valve:=")), "what the panel says of a valve goes by where it is: %s" % [st.sys.supervisories.keys()])
	Share.into_building(p, bytes_to_var(var_to_bytes(st)))
	ok(p.system.supervisories.size() == st.sys.supervisories.size() and not p.system.supervisories.keys().any(func(k: String) -> bool: return k.contains("=")), "and comes back as the number it has here")
	there = p.at(float(p.d.size[0]) / 2.0, 0.0, float(p.d.size[1]) / 2.0)
	ok(await until(func() -> bool: return Party.mates.has(id) and p.gap(Party.mates[id].place()) == 0.0), "the other goes into %s" % p.id)
	var far: Premises.Place = null
	for q in g.main.premises.places:
		if q.gap(there) > Premises.DROP + 400.0 and (far == null or q.gap(there) < far.gap(there)):
			far = q
	g.player.global_position = far.gate(-3.0)
	ok(await until(func() -> bool: return g.main.premises.focus.distance_to(g.player.global_position) < 5.0 and p.gap(g.main.premises.focus) > Premises.DROP), "the host is far away")
	await get_tree().create_timer(2.0).timeout
	ok(p.ready and is_instance_valid(p.root), "the building the other stands in stays up")
	there = far.gate(-6.0)
	ok(await until(func() -> bool: return p.root == null), "and is taken down when they have left as well")
	var told: Dictionary = Party._places_now()
	ok(told.has(p.id) and told[p.id].sys.silenced and Fit.refuses(Fit.building, [null, told[p.id]]) == "", "somebody who comes now is still told what was done there")
	ok(told.has(p.id) and told[p.id].devs == st.devs and told[p.id].doors == st.doors and told[p.id].sys.supervisories.keys() == st.sys.supervisories.keys(), "every device and door of it")
	g.player.global_transform = home
	there = Vector3.INF
	ok(await until(func() -> bool: return p.ready, 60.0), "it is put up again")
	ok(p.system.silenced and Fit.building(p, bytes_to_var(var_to_bytes(Share.building(p)))), "as it was left, and the others take it from here: %s" % Fit.why)
	p.system.supervisories.clear()


## A nozzle that is out, with its hose, is seen by the others; the hand that holds it and the inside of a cab are not.
func _pumps() -> void:
	var fu := g.fueling
	fu.forced = true
	var was := GameState.fuel
	GameState.fuel = Fuel.REALISTIC
	await until(func() -> bool: return fu.truck != null, 5.0)
	fu.fuel.level = 0.3
	var s := fu.nearest()
	await g.visit(s, false)
	await until(func() -> bool: return s.ready and not FuelStation.pumps(s).is_empty())
	var kind := fu.fuel.takes()
	var good := FuelStation.pumps(s).filter(func(q: FuelStation.Pump) -> bool: return kind in q.kinds and fu.cannot(q, kind) == "")
	if not good.is_empty():
		# Beside a long truck they may stand farther off than the hose reaches.
		var by: Vector3 = good[0].at + good[0].out * 0.9
		g.player.global_position = Vector3(by.x, g.player.global_position.y, by.z)
	ok(not good.is_empty() and fu.take(good[0], kind), "the host takes a nozzle")
	if fu.nozzle.is_empty():
		return
	var mine: Array = [fu._hand, fu._hand.get_node("Fingers"), fu._hose].map(func(n: Node) -> int: return n.get_instance_id())
	ok(await until(func() -> bool: return _same() and guest.shown.nodes.has(mine[0]) and guest.shown.nodes.has(mine[2])), "the other sees it, and the hose")
	ok(not guest.shown.nodes.has(mine[1]), "and no fingers without anybody")
	ok(_refused().is_empty(), "their game takes all of it: %s" % [_refused()])
	var shapes: int = Party.works._show.res.size()
	for i in 5:
		g.player.global_position += Vector3(0.12, 0, 0)
		await get_tree().create_timer(0.15).timeout
	ok(Party.works._show.res.size() <= shapes + 1, "a hose that is carried is not a new shape each time: %d, %d" % [shapes, Party.works._show.res.size()])
	ok(fu.put_in(), "it goes into the truck")
	await get_tree().create_timer(0.6).timeout
	ok(await until(_same) and guest.shown.nodes.has(mine[0]) and guest.shown.nodes[mine[0]].global_position.distance_to(fu.filler.global_position) < 0.6, "and they see it there")
	fu.hang_up()
	ok(await until(func() -> bool: return not guest.shown.nodes.has(mine[0]) and not guest.shown.nodes.has(mine[2])), "and that it is hung up")
	ok(not guest.facts.keys().any(func(k: String) -> bool: return k.contains("fuel")), "how full a tank is stays with whoever drives it")
	fu.forced = false
	GameState.fuel = was
	# The inside of a cab, in a truck that is shown as it stands.
	var t := g.truck
	if CabKit.has(t.kind):
		t.driver = g.player
		var l: Dictionary = Party.works._show.gather([t])
		ok(t.cab != null and t.cab.visible and not l.has(int(t.cab.get_instance_id())) and t.cab.find_children("*", "Node3D", true, false).all(func(n: Node) -> bool: return not l.has(int(n.get_instance_id()))), "the inside of a cab is for whoever sits in it")
		ok(not l.is_empty(), "though the truck is shown")
		t.driver = null


## A bicycle, the other's here and the host's there.
func _rides() -> void:
	var at := g.player.global_position + Vector3(3, 0, 3)
	wheels = [Transform3D(Basis.IDENTITY, at), true, 3.0, 0.1, 0.05]
	var m: Mate = Party.mates[id]
	ok(await until(func() -> bool: return m.wheels.visible and m.wheels.riding and not m.body.visible), "the other rides a bicycle, and is on it")
	ok(await until(func() -> bool: return g.main.traffic.riders.guests.size() == 1), "and the cars here reckon with them")
	wheels = [Transform3D(Basis.IDENTITY, at), false, 0.0, 0.0, 0.0]
	ok(await until(func() -> bool: return m.wheels.visible and not m.wheels.riding and m.body.visible), "they get off, and it stands there")
	wheels = []
	ok(await until(func() -> bool: return not m.wheels.visible), "and it is put away")
	var b: Object = g.bikes.bike
	var stowed: bool = b.stowed
	b.put(at, Vector3.FORWARD)
	ok(await until(func() -> bool: return guest.got.get("pose", []).size() > 9 and guest.got.pose[9].size() == 5 and guest.got.pose[9][1] == false), "the host's stands where they left it, for the other too")
	b.get_on(g.player)
	ok(await until(func() -> bool: return guest.got.pose[9].size() == 5 and guest.got.pose[9][1] == true), "and is ridden")
	ok(Wire.sane("pose", guest.got.pose), "and nothing in that is turned away")
	b.get_off(true)
	if stowed:
		b.stow()


## Trash that is packed while the other looks on: how it lies, the large pieces it breaks into, and the load.
func _hopper() -> void:
	var t: TrashTruck = g.truck
	var c := t.rig.crush
	c.always = true
	for k: String in ["bag", "couch", "bag_white", "bag", "chair", "bag_leaf", "bookcase", "bag"]:
		if TrashItem.KINDS.has(k):
			var d: Dictionary = TrashItem.KINDS[k]
			t.packer.add(k, float(d.kg[1]), d.size, null)
	c.awake = true
	await get_tree().create_timer(3.0).timeout
	ok(await until(_same), "the other has what lies in the hopper")
	var lies := func(p: String) -> int: return guest.shown.nodes.values().filter(func(n: Variant) -> bool: return is_instance_valid(n) and n is MeshInstance3D and n.get_instance_shader_parameter(p) != null).size()
	ok(lies.call("flat_a") > 1 and lies.call("give") > 3, "and each thing keeps to its side of what it lies on: %d, %d" % [lies.call("flat_a"), lies.call("give")])
	var odd := _refused()
	ok(odd.is_empty(), "their game takes all of it: %s" % [odd])
	for b: String in ["pto", "throttle"]:
		t.packer.press(b)
	var from := guest.bytes
	var most := [0, 0]
	var ms := Time.get_ticks_msec()
	for n in 2:
		await until(func() -> bool: return t.packer.cycle == "" and t.packer.press("pack") == "", 10.0)
		await until(func() -> bool:
			var l := c.pieces.filter(func(q: TrashCrush.Piece) -> bool: return is_instance_valid(q.node) and q.node.visible)
			most[0] = maxi(most[0], l.size())
			most[1] = maxi(most[1], l.filter(func(q: TrashCrush.Piece) -> bool: return guest.shown.nodes.has(int(q.node.get_instance_id()))).size())
			return t.packer.cycle == "", 90.0)
	ok(most[1] > 1 and most[1] <= most[0], "they see the large pieces: %d of %d" % most)
	ok(await until(_same) and guest.shown.nodes.has(int(c.wall.get_instance_id())), "and the load it was pressed into")
	odd = _refused()
	ok(odd.is_empty(), "and take all of that: %s" % [odd])
	print("  packing: %d pieces of which they saw %d, %.1f KB a second" % [most[0], most[1], (guest.bytes - from) / 1.024 / (Time.get_ticks_msec() - ms)])
	c.always = false


## Two on one garbage truck: the other loads, tags and brings the carts back, and the host's truck does the rest.
func _on_the_crew(c: Sanitation) -> void:
	var t := c.truck
	var list := func() -> Array: return guest.facts.get("trash.round", {}).get("1", [])
	ok(await until(func() -> bool: return not list.call().is_empty()), "crew: the other knows what stands at the stop")
	ok(TrashMate.sound(bytes_to_var(var_to_bytes(list.call()))), "crew: and their game takes it: %s" % [list.call()])
	for bad: Variant in [3, [3], [[1, "sofa", "", "", Vector3.ZERO]], [[1, "cart", "", "", Vector3(NAN, 0, 0)]], [["1", "cart", "", "", Vector3.ZERO]]]:
		ok(not TrashMate.sound(bad), "crew: %s is no list of trash" % [bad])
	# A cart of trash that anybody may take, behind the truck.
	var s := c.route.stops[0]
	var e := {}
	for q: Dictionary in s.elems:
		if q.what == "cart" and q.want == "take":
			e = q
	if e.is_empty():
		ok(false, "crew: there is a cart at the first stop")
		return
	var cart: TrashCart = e.node
	var k := "1:%d" % cart.get_instance_id()
	var told := func() -> Variant: return guest.facts.get("trash.ask", {}).get(k)
	guest.say("facts", Party._pack([["trash.ask", k, ["load", id, ""]]]))
	ok(await until(func() -> bool: return told.call() is Array and told.call()[0] == "no"), "crew: with the pump off they are told why not")
	guest.say("facts", Party._pack([["trash.ask", k, null]]))
	await until(func() -> bool: return not c.mate.asks.has(k))
	t.packer.press("pto")
	guest.say("facts", Party._pack([["trash.ask", k, ["load", id, ""]]]))
	ok(await until(func() -> bool: return e.got == "take" and cart.empty), "crew: they tip a cart into the truck")
	ok(await until(func() -> bool: return list.call().any(func(q: Array) -> bool: return q[0] == cart.get_instance_id() and q[1] == "empty")), "crew: and see that it is empty")
	guest.say("facts", Party._pack([["trash.ask", k, ["back", id, ""]]]))
	ok(await until(func() -> bool: return not cart.hung and c.route.put_back(s, cart)), "crew: they take it back to the curb")
	guest.say("facts", Party._pack([["trash.ask", "1:77", ["load", id, ""]]]))
	ok(await until(func() -> bool: return guest.facts.get("trash.ask", {}).get("1:77", [""])[0] == "no"), "crew: what is not there cannot be loaded")
	guest.say("facts", Party._pack([["trash.ask", "1:77", null]]))
	# The same the other way round: this player walks up to somebody else's truck.
	var n := c.mate
	n.rows[str(id)] = [[5, "cart", "Trash cart 0005", "propane tank", g.player.global_position + Vector3(2, 0, 0)]]
	k = "%d:5" % id
	ok(await until(func() -> bool: return n._spots.has(k)), "crew: there is something to point at on a mate's round")
	if n._spots.has(k):
		var u: Usable = n._spots[k]
		u.second.call()
		ok("propane" in Usable.say(u.label), "crew: a look under the lid says what is in it")
		u.second.call()
		ok(n.asks.get(k, [""])[0] == "tag", "crew: then it is tagged")
	n.asks.erase(k)
	n.rows.erase(str(id))
	ok(await until(func() -> bool: return n._spots.is_empty()), "crew: and it goes when the round goes on")
	t.packer.press("pto")


## A train that the other drives, and what the host says of any.
func _trains() -> void:
	var m: Metro = g.main.metro
	var l := Party.works.facts
	for t: MetroTrain in m.sim.trains.slice(0, 12):
		ok(l._sound(bytes_to_var(var_to_bytes(["metro.trains", id, m.sim.wire(t, true)]))), "a train of the %s is taken over: %s" % [t.line, m.sim.wire(t, true)])
	# An elevator that the other has sent for.
	for s: MetroNet.Station in m.net.stations.values():
		if not s.lifts.is_empty():
			var lift := s.id + ":0"
			guest.say("facts", Party._pack([["metro.lifts", lift, [0, 1, g.signals.clock, 2.6]]]))
			ok(await until(func() -> bool: return m.lifts.has(lift)), "an elevator goes where the other has sent it")
			guest.say("facts", Party._pack([["metro.lifts", lift, [0, 9, 0.0, 2.6]]]))
			await get_tree().create_timer(0.5).timeout
			ok(int(m.lifts[lift][1]) == 1, "and to no floor it does not have")
			m.lifts.erase(lift)
			break
	if m.sim.trains.is_empty():
		return
	var t: MetroTrain = m.sim.trains[0]
	guest.say("facts", Party._pack([["metro.trains", id, m.sim.wire(t, true)]]))
	ok(await until(func() -> bool: return m.heard_.has(id) and m._away.has(id) and m._away[id].away), "the other drives a train, and here it runs as they drive it")
	# Under way it is told where it is again and again. It stays theirs, or it would be left on the line when they go.
	var on_: Array = m.sim.wire(t, true)
	on_[7] = 3.0
	guest.say("facts", Party._pack([["metro.trains", id, on_]]))
	await get_tree().create_timer(2.0).timeout
	ok(l.known["metro.trains"].get(id, [null, 0])[1] == id, "a train on its way is the one's who drives it, and not the host's: %s" % [l.known["metro.trains"].get(id, [null, 0])[1]])
	guest.say("facts", Party._pack([["metro.trains", id, ["nowhere", 1]]]))
	await get_tree().create_timer(0.5).timeout
	ok(m.heard_.get(id, [""])[0] == t.line, "one that no line has is not")
	guest.say("facts", Party._pack([["metro.trains", id, null]]))
	ok(await until(func() -> bool: return not m.heard_.has(id) and not m._away.has(id)), "and the computer has it again when they get off")


## The host works in a trade; its jobs are seen by the other.
func _trade(trade: String, which: Array) -> void:
	if g.trade != trade:
		GameState.trade = trade
		await g.begin("practice")
	var c: Crew = g.crews[trade]
	if GameState.args.has("every"):
		which = c.kinds().keys().filter(func(k: String) -> bool: return k not in c.planned())
	elif which.is_empty():
		which = c.kinds().keys().filter(func(k: String) -> bool: return k not in c.planned()).slice(0, 2)
	for kind: String in which:
		var j := c.make(Forms.ask(kind))
		Forms.only = "*"
		if not j.has("spot"):
			ok(false, "%s: %s has a place" % [trade, kind])
			continue
		c.take(j)
		await c.go_to(j)
		await get_tree().create_timer(3.0).timeout
		var name_ := "%s, %s" % [trade, kind]
		ok(id in Party.works._viewers or Party.works.roots().is_empty(), "%s: the other is shown it" % name_)
		var there := await until(_same)
		ok(there, "%s: they have all %d nodes, %d still to come %s" % [name_, Party.works._show._was.size(), guest.shown.wants.size(), _first()])
		var us := Time.get_ticks_usec()
		for i in 5:
			Party.works._show.gather(Party.works.roots())
		print("  %s: %d nodes, %.0f KB so far, %.1f ms to look through, facts: %s" % [name_, guest.shown.nodes.size(), guest.bytes / 1024.0, (Time.get_ticks_usec() - us) / 5000.0, _facts()])
		ok(await _hears(), "%s: what is changed in the city is known to them" % name_)
		if trade == "snow" and (kind == which[0] or not g.snow.route.jobs.is_empty()):    # some calls have no streets to plow
			await _plows()
		if trade == "sweep" and kind == which[0]:
			await _sweeps()
		if trade == "bus" and kind == "short":
			await _riders(c)
		if trade == "metro" and kind == which[0]:
			await _trains()
		if trade == "sanitation" and kind == which[0]:
			await _on_the_crew(c)
			await _hopper()
		var odd := _refused()
		ok(odd.is_empty(), "%s: another player's game takes all of it: %s" % [name_, odd])
		if trade == "tow" and kind == "crash":
			await _loaded(c)
		if trade in ["police", "medic"] and kind == which[0]:
			await _aid(c)
		if trade == "police" and kind == "dark":
			await _by_hand(j.site)
		c.give_up()
		await get_tree().create_timer(0.8).timeout
		ok(await _hears(), "%s: and that it is over" % name_)


## An ambulance that one trade asks for goes to a player who is the medic, and they say how it is getting on.
func _aid(c: Crew) -> void:
	var w := g.medic
	var at := c.spot(c.active).at as Vector3 + Vector3(400, 0, 0)
	if c != w:
		# The guest is the medic.
		guest.say("trade", ["medic", false])
		await until(func() -> bool: return Party.who[id].trade == "medic")
		w.ems.clear()
		w.ems.waiting.clear()
		guest.got.erase("ems")
		ok(w.request_ambulance(at, "crash", "Elm Street", true), "an ambulance is asked for")
		var q := w.calls.near(at)
		ok(await until(func() -> bool: return guest.got.get("ems", [""])[0] == "call") and guest.got.ems[2].at == at and guest.got.ems[2].nature == "crash", "the other player, who is the medic, gets the call")
		ok(w.ems.waiting.is_empty() and MedicCalls.waited_for(q), "and none of the city's own is sent")
		ok(not w.request_ambulance(at, "crash"), "it is asked for once")
		if q.is_empty() or not guest.got.has("ems"):
			guest.say("trade", ["", false])
			return
		var nr: int = guest.got.ems[1]
		guest.say("ems", ["say", nr, "coming"])
		ok(await until(func() -> bool: return q.state == "coming"), "they say that they are coming")
		guest.say("ems", ["say", nr, "there"])
		ok(await until(func() -> bool: return q.state == "there"), "and that they are there")
		guest.say("ems", ["say", nr, "done"])
		ok(await until(func() -> bool: return w.calls.calls.is_empty()) and w.ems.waiting.is_empty(), "then the call is over, and nobody else goes")
		w.request_ambulance(at, "crash", "", true)
		q = w.calls.near(at)
		await until(func() -> bool: return guest.got.ems[1] == q.nr)
		q.to = -1
		w.calls._news(Party.me(), q.nr, "coming")
		ok(q.state == "called", "somebody who is no medic cannot take it")
		w.calls._news(id, q.nr, "coming")
		ok(q.state == "coming" and q.to == id, "a second medic can, though it was not them who was asked")
		guest.say("ems", ["say", q.nr, "no"])
		ok(await until(func() -> bool: return q.state == "city") and w.ems.waiting.size() == 1, "when they give it back, one of the city's own goes")
		w.ems.waiting.clear()
		w.request_ambulance(at, "crash", "", true)
		q = w.calls.near(at)
		q.t = MedicCalls.ANSWER + 1.0
		ok(await until(func() -> bool: return q.state == "city") and w.ems.waiting.size() == 1, "and when they do not answer")
		ok(await until(func() -> bool: return guest.got.ems == ["off", q.nr]), "and they are told")
		w.ems.waiting.clear()
		guest.say("trade", ["", false])
		await until(func() -> bool: return Party.who[id].trade == "")
		return
	# The host is the medic, and the guest asks.
	var mine := func() -> Array: return w.open.filter(func(j: Dictionary) -> bool: return j.has("caller"))
	var had := w.active
	var stood := w.practice
	w.practice = false
	for n in 2:
		guest.say("ems", ["call", 7, {"at": at, "nature": "crash", "place": "Elm Street", "scene": true}])
	ok(await until(func() -> bool: return not mine.call().is_empty()), "somebody else's call for an ambulance is on the medic's list")
	await get_tree().create_timer(0.5).timeout
	var l: Array = mine.call()
	ok(l.size() == 1, "once: %d, with %d on the list" % [l.size(), w.open.size()])
	if not l.is_empty():
		ok(l[0].at == at and l[0].spot == "Elm Street", "and it is where they are: %s, %s and not %s" % [l[0].spot, l[0].at, at])
		ok(Fit.job(l[0], "medic", g), "and another player's game takes it: %s" % [l[0]])
	for trade: String in ["medic", "tow"]:
		for who: int in [1, 0x7FFFFFFF]:
			ok(Fit._in_city({"info": {}, "caller": [who, 7]}, trade, g), "%s: a call from player %d is taken" % [trade, who])
		for bad: Variant in [3, [7], ["1", 7], [0, 7], [1, NAN], [1, -1]]:
			ok(not Fit._in_city({"info": {}, "caller": bad}, trade, g), "%s: and none from %s" % [trade, bad])
	guest.say("ems", ["off", 7])
	ok(await until(func() -> bool: return mine.call().is_empty()), "called off, it is gone")
	w.practice = stood
	ok(is_same(w.active, had), "and the call in hand goes on")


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


## The dirt lies the same for both, and either may sweep it.
func _sweeps() -> void:
	var f := g.sweep.work.field
	var c := g.sweep.route.curb(g.sweep.route.jobs[0])
	f.sweep(c, 0, -0.2, 2.8, 0.97, 0.97, true)
	ok(await until(func() -> bool: return guest.facts.get("sweep.streets", {}).get(c.key(0), [0])[0] == c.work[0]), "the other sees what was swept")
	ok(guest.facts["sweep.streets"][c.key(0)][3] == f.block(c, 0), "and how clean it is")
	var d := f.block(c, 0)
	d.fill(0)
	guest.say("facts", Party._pack([["sweep.streets", c.key(0), [70, c.kind, Array(c.stays), d, c.part]]]))
	ok(await until(func() -> bool: return c.work[0] == 70), "what they sweep is swept here")
	ok(c.cells[0] == 0 and c.cells[2] == 0, "and as clean as they left it")
	# Somebody else's street, which this player has no job in.
	var e := int(g.main.world.net.edges.find_custom(func(q: Dictionary) -> bool: return q.cls == "local" and float(q.len) > 150.0 and float(q.len) < 160.0))
	var o := DirtField.new(f.index).lay(e, 0, "leaves")
	guest.say("facts", Party._pack([["sweep.streets", Vector2i(e * 2, 0), [3, "leaves", [], o.cells.slice(0, DirtField.BLOCK * DirtField.M * 2), Vector2.ZERO]]]))
	ok(await until(func() -> bool: return f.curbs.has(Vector2i(e, 0))), "their street is dirty here too")
	ok(not f.curbs[Vector2i(e, 0)].mine and g.sweep.route.jobs.size() < f.curbs.size(), "and is theirs")
	guest.say("facts", Party._pack([["sweep.streets", Vector2i(e * 2, 0), null]]))
	ok(await until(func() -> bool: return not f.curbs.has(Vector2i(e, 0))), "until they are done")
	await _hydrants()


## A sweeper is out of water, and somebody in the water trade opens a hydrant for it: first the other, then this player.
func _hydrants() -> void:
	var h := g.sweep.hydrant
	var y := g.sweep.truck
	var was: Array = [Party.who[id].trade, g.trade, y.tank]
	Party.who[id].trade = "water"
	y.tank = 0.0
	ok(h.call_() and int(h.info().mate) == id and h.step() == "fitting", "whoever is the water crew is asked")
	var at := int(g.sweep.active.info.hydrant)
	ok(await until(func() -> bool: return guest.facts.get("sweep.asks", {}).get(Party.me(), []) == [at, id, false, false]), "and told which hydrant")
	guest.say("facts", Party._pack([["sweep.helps", Party.me(), [1.0, 0.0]]]))
	ok(await until(func() -> bool: return h.step() == "hook"), "they put the fittings on")
	h.info().hose = true
	h._hooked = y.global_position
	ok(await until(func() -> bool: return guest.facts["sweep.asks"][Party.me()][2]), "they know that the hose is on")
	guest.say("facts", Party._pack([["sweep.helps", Party.me(), [1.0, 1.0]]]))
	ok(await until(func() -> bool: return y.tank > 3.0), "and the water runs when they open it: %.0f gallons" % y.tank)
	h.enough()
	ok(await until(func() -> bool: return guest.facts["sweep.asks"][Party.me()][3]), "they are told that it's enough")
	guest.say("facts", Party._pack([["sweep.helps", Party.me(), [1.0, 0.0]]]))
	ok(await until(func() -> bool: return h.step() == "unhook"), "and close it")
	h._done()
	ok(await until(func() -> bool: return not guest.facts.get("sweep.asks", {}).has(Party.me())), "then it is over for both")
	# They go home in the middle of it.
	y.tank = 0.0
	ok(h.call_() and int(h.info().mate) == id, "asked again")
	h.send_another()
	ok(int(h.info().mate) == 0 and h.step() == "called", "somebody else can be sent instead")
	h.call_off()
	Party.who[id].trade = was[0]
	# The other way round.
	if g.crews.water.today.is_empty():
		g.crews.water.today = Career._blank()
	g.trade = "water"
	guest.say("facts", Party._pack([["sweep.asks", id, [at, Party.me(), false, false]]]))
	ok(await until(func() -> bool: return h.asks.has(id)), "their sweeper asks here")
	ok(g.asked_at.distance_to(g.water.net.hydrant_at(at)) < 0.1, "and it is on the map")
	h.help(id)
	h.help(id)
	h.help(id)
	ok(await until(func() -> bool: return guest.facts.get("sweep.helps", {}).get(id, []) == [1.0, 0.0]), "it stays closed until their hose is on")
	guest.say("facts", Party._pack([["sweep.asks", id, [at, Party.me(), true, false]]]))
	ok(await until(func() -> bool: return h.asks[id][2]), "their hose is on")
	h.help(id)
	ok(await until(func() -> bool: return guest.facts["sweep.helps"][id][1] == 0.25), "it is opened a quarter at a time")
	guest.say("facts", Party._pack([["sweep.asks", id, [at, 77777777, "yes", false]]]))
	guest.say("facts", Party._pack([["sweep.asks", id, [9999999, 1, false, false]]]))
	guest.say("facts", Party._pack([["sweep.asks", id, null]]))
	ok(await until(func() -> bool: return not h.asks.has(id) and not h.helps.has(id)), "nonsense is not taken, and then they are done")
	g.trade = was[1]
	y.tank = was[2]
	await get_tree().create_timer(0.3).timeout
	# A drizzle is the same for both.
	var kept: bool = g.main.sky.drizzle
	g.main.sky.drizzle = true
	ok(Party._clock_now().size() == 8 and Party._clock_now()[5] == true, "the clock says whether it drizzles")
	ok(Party._clock_now()[6] == g.main.sky.fog and Party._clock_now()[7] == g.main.sky.fog_stays, "and how much fog there is")
	g.main.sky.drizzle = kept


## The bus others see is the one that is driven, with whoever sits in it.
func _riders(c: BusTrade) -> void:
	var was: int = Party.works._show._was.size()
	var r := Passenger.make(3, "")
	c.bus.rig.add_child(r)
	r.position = Vector3(0.6, 0.9, 1.0)
	ok(await until(func() -> bool: return Party.works._show._was.size() > was and _same()), "bus: somebody who gets on is seen aboard by the other")
	var many: int = Party.works._show._was.size() - was
	var far := func() -> float:
		var near := INF
		for n: Variant in guest.shown.nodes.values():
			if is_instance_valid(n) and n is Node3D and not n is Label3D:
				near = minf(near, n.global_position.distance_to(c.bus.rig.to_global(Vector3(0.6, 0.9, 1.0))))
		return near
	print("  a rider is %d nodes" % many)
	c.bus.global_position += -c.bus.global_basis.z * 3.0
	ok(await until(func() -> bool: return far.call() < 1.3), "bus: and goes along when it drives: %.2f m" % far.call())
	r.queue_free()


## The bed slides back and tilts with a car on it, on the hook: the other sees every part where it is.
func _loaded(c: TowTrade) -> void:
	var t := c.truck
	var has := func(n: Node3D) -> bool:
		var q: Node3D = guest.shown.nodes.get(int(n.get_instance_id()))
		return q != null and q.global_position.distance_to(n.global_position) < 0.05
	ok(await until(func() -> bool: return has.call(t.bed)), "the other sees the bed of the truck")
	var d := c.pack_job()
	d.cases[0].is.where = "bed"
	d.cases[0].is.u = 3.0
	d.cases[0].is.x = 0.0
	d.cases[0].is.straps = [2, 2, 2, 2]
	d.rope = [0, "front", 3.0, false]
	c.unpack_job(d)
	t = c.truck
	t.slide = TowTruck.FAR
	t.tilt = 8.0
	t._pose()
	await get_tree().create_timer(1.0).timeout
	ok(await until(func() -> bool: return has.call(t.bed)), "and that it has slid back")
	var car := c.first().car
	ok(await until(func() -> bool: return has.call(car)), "and the car on it")
	ok(await until(func() -> bool: return has.call(t.winch._hook)), "on the hook")
	var line := t.winch._rope.filter(func(m: MeshInstance3D) -> bool: return m.visible)
	ok(not line.is_empty() and await until(func() -> bool: return line.all(has)), "with the line to it: %d pieces" % line.size())
	ok(await until(_same), "and all of the rest, %.0f KB so far" % (guest.bytes / 1024.0))
	var odd := _refused()
	ok(odd.is_empty(), "their game takes all of it: %s" % [odd])


## The other directs traffic at the next signal, where the host runs the cars.
func _by_hand(but: SignalSite) -> void:
	var s: SignalSite = null
	var others := g.signals.awake.filter(func(q: SignalSite) -> bool: return q != but and q.approaches.size() >= 3)
	# Where the call is by itself, the nearest there is.
	for q: SignalSite in others if not others.is_empty() else g.signals.sites:
		if q != but and q.approaches.size() >= 3 and (s == null or q.at.distance_to(g.where()) < s.at.distance_to(g.where())):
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


## What stands in the city now that another player would turn away, and why: what has to be taught to Fit.
func _refused() -> Array:
	var out := []
	var l := Party.works.facts
	for k: String in l.tables:
		var now: Dictionary = l.tables[k].read.call()
		for q: Variant in now:
			Fit.why = ""
			if not l._sound(bytes_to_var(var_to_bytes([k, q, now[q]]))):
				out.append("table %s, %s: %s (%s)" % [k, q, Fit.why if Fit.why != "" else "its own check in shared() turns it away", str(now[q]).left(200)])
	for q: Array in Party.works._show.all():
		var why := Fit.refuses(Fit.node, [q])
		if why != "":
			var n: Object = instance_from_id(q[0])
			out.append("%s in the street: %s (%s)" % [n.get_path() if n is Node else str(n), why, str(q[3]).left(200)])
	for k: String in Party.works._show.res:
		var why := Fit.refuses(Fit.shape, [Party.works._show.pack(k)])
		if why != "":
			out.append("%s: %s" % [Party.works._show.res[k], why])
	return out


## Every kind of job there is, and every fault of a signal, as another player gets them: none may be turned away.
func _real() -> void:
	var made := 0
	for t: String in g.crews:
		var c: Crew = g.crews[t]
		if t == "dispatch":
			continue
		ok(not _kinds(c).is_empty(), "%s has kinds of calls" % t)
		for kind: String in _kinds(c):
			for i in 3:
				var j: Dictionary = c.make(kind)
				if j.has("no_place"):
					continue
				var got: Variant = Party._unwrap(Party._unpack(Party._pack(Party._wrap(j))))
				made += 1
				Fit.why = ""
				ok(Fit.job(got, t, g), "%s, %s is taken over: %s %s" % [t, kind, Fit.why, str(got).left(400)])
				for q: String in Fit.unknown(got, t, g):
					ok(false, "Fit._how_many does not say what the number %s is" % q)
				_wrong(got, t)
	await _spoiled_calls()
	var i := 0
	for kind: String in Jobs.KINDS:
		var l := g.signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s))
		for k in mini(3, l.size()):
			i += 1
			var d: Dictionary = l[(i * 37) % l.size()].d
			var s := SignalSite.new(d, 36000.0)
			var other := SignalSite.new(d, 36000.0)
			var j: Dictionary = g.jobs.make(kind, s)
			g.jobs.inject(j)
			for q in 1200:
				s.tick()
			ok(Fit.site(other, bytes_to_var(var_to_bytes(Share.site(s)))), "%s at a signal is taken over" % kind)
			ok(Fit.job(Party._unwrap(Party._unpack(Party._pack(Party._wrap(j)))), "signal", g), "and the call for it")
	var ones := g.signals.sites.filter(func(s: SignalSite) -> bool: return Hybrid.is_one(s.d))
	for kind: String in HybridJobs.KINDS if not ones.is_empty() else []:
		i += 1
		var d: Dictionary = ones[i % ones.size()].d
		var s := SignalSite.new(d, 36000.0)
		var j: Dictionary = g.jobs.make(kind, s)
		g.jobs.inject(j)
		s.ctl.ped_call[Hybrid.PEOPLE] = 1
		for q in 300:
			s.tick()
		ok(Fit.site(SignalSite.new(d, 36000.0), bytes_to_var(var_to_bytes(Share.site(s)))), "%s at a hybrid beacon is taken over" % kind)
		j.info.walked = true
		j.info.proved = true
		ok(Fit.job(Party._unwrap(Party._unpack(Party._pack(Party._wrap(j)))), "signal", g), "and the call for %s there: %s" % [kind, Fit.why])
	for kind: String in Roadside.all("KINDS", true):
		var all := Roadside.fit_for(kind)
		var b: Variant = all[i % all.size()]
		var j: Dictionary = g.jobs.make(kind, b)
		g.jobs.inject(j)
		var some: Array = Roadside.of(b).group(b).filter(func(q: Variant) -> bool: return not q.fine())
		ok(not some.is_empty() and some.all(func(q: Variant) -> bool: return q.fits(bytes_to_var(var_to_bytes(q.state)))), "%s at %s is taken over" % [kind, b.d.name])
		var got: Dictionary = Party._unwrap(Party._unpack(Party._pack(Party._wrap(j))))
		ok(got.site == b and Fit.job(got, "signal", g), "and the call for it")
		got.site = g.signals.sites[0]
		ok(not Fit.job(got, "signal", g), "but not at a signal")
		got.site = Roadside.places().filter(func(q: Variant) -> bool: return Roadside.of(q) != Roadside.of(b)).pop_back()
		ok(got.site == null or not Fit.job(got, "signal", g), "nor at another sort of place")
		g.jobs.heal(b)
	var stood := 0
	for p in g.main.premises.places:
		if p.ready:
			stood += 1
			ok(Fit.building(p, bytes_to_var(var_to_bytes(Share.building(p)))), "the state of %s is taken over" % p.id)
	# Every trade's career as it is saved, sent to the host instead of to a file.
	var ours := Saves.ours
	Saves.ours = Callable()
	Saves.away = {}
	GameState.args["saves"] = "1"
	for c: Variant in [g.jobs] + g.crews.values():
		if c is DispatchTrade:
			continue
		var was: bool = c.practice
		c.practice = false
		c.save()
		c.practice = was
	var many := 0
	for f: String in Saves.away:
		many += 1
		ok(Wire.is_save(f) and Fit.career(f, Saves.away[f]), "the career in %s is taken over: %s" % [f, str(Saves.away[f]).left(300)])
	ok(many >= g.crews.size() - 1, "every trade has one: %s" % [Saves.away.keys()])
	GameState.args.erase("saves")
	Saves.away = null
	Saves.ours = ours
	print("  %d jobs, %d signals and %d buildings, as another player gets them" % [made, i, stood])


## The kinds of call a trade has. The fire trade keeps its own in other tables.
static func _kinds(c: Crew) -> Array:
	return FireFaults.KINDS.keys() + FireTrade.EVERY.keys() if c is FireTrade else c.kinds().keys()


## Calls with something wrong in them: they are turned away, or the crew can say where they are.
func _spoiled_calls() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(GameState.args.get("seed", 9))
	var watch := Spite.watch()
	var let := 0
	var most := 0
	for t: String in g.crews:
		var c: Crew = g.crews[t]
		var kinds := _kinds(c)
		if t == "dispatch" or kinds.is_empty():
			continue
		var made: Array[Dictionary] = []
		for i in int(GameState.args.get("calls", 300)):
			var n: int = i % (kinds.size() * 3)
			if n == made.size():
				made.append(c.make(kinds[n % kinds.size()]))
			var j: Dictionary = made[n]
			if j.has("no_place"):
				continue
			if i % 500 == 499:
				await get_tree().process_frame
			var bad: Variant = Party._unwrap(bytes_to_var(var_to_bytes(Spite.twist(Party._wrap(j), r))))
			var us := Time.get_ticks_usec()
			if Fit.job(bad, t, g):
				let += 1
				c.spot(bad)
			most = maxi(most, Time.get_ticks_usec() - us)
	var l := watch.since()
	OS.remove_logger(watch)
	for e: String in l.slice(0, 12):
		print("      ", e)
	ok(l.is_empty(), "spoiled calls do no harm (%d were still sound, the slowest took %.1f ms)" % [let, most / 1000.0])
	print("  spoiled calls: %d were still sound, the slowest took %.1f ms" % [let, most / 1000.0])


## The same job with a number in it that this city does not have.
func _wrong(j: Dictionary, t: String) -> void:
	for d: Dictionary in [j, j.info]:
		for k: Variant in d.keys():
			if d[k] is int and Fit._how_many("%s.%s" % [t, k], j, g) != null:
				var was: int = d[k]
				for bad: Variant in [-1, 1 << 30, was + 0.5, "2", null]:
					d[k] = bad
					if Fit.job(j, t, g):
						ok(false, "%s with %s %s is not taken over" % [t, k, bad])
				d[k] = was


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


## The other hears of every change within a few seconds. A bag that rolls or a light that turns
## in this very frame is still on its way to them. What never arrives is printed.
func _hears() -> bool:
	return await until(_told.bind(true), 5.0) or _told()


## Every table of the host, as the other has it.
func _told(quiet := false) -> bool:
	var l := Party.works.facts
	for k: String in l.tables:
		var now: Dictionary = l.tables[k].read.call()
		var has: Dictionary = guest.facts.get(k, {})
		for q: Variant in now:
			if not has.has(q) or l._like(l.tables[k], q, has[q]) != l._like(l.tables[k], q, now[q]):
				if not quiet:
					print("      ", k, " ", q, " is ", now[q], ", they have ", has.get(q))
				return false
		if has.size() != now.size():
			if not quiet:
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
	id = 0
	Party._part(guest.multiplayer)
	var since := Time.get_ticks_msec()
	ok(await until(func() -> bool: return Party.who.size() == 1, 5.0), "they leave, and the host knows it at once")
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

## An officer who came to a dark signal before the other did, an engine that comes while they are there, and the words
## for both: the other sees and hears what the host does.
func _seen() -> void:
	Saves.away = {}
	GameState.trade = "signal"
	await g.begin("new")
	g.crashes.by_chance = false
	var w := g.seen
	var s: SignalSite = null
	for q: SignalSite in g.signals.awake:
		if not Hybrid.is_one(q.d) and not w.curb_by(q, 6.0).is_empty() and (s == null or w._gap(q.at) < w._gap(s.at)):
			s = q
	ok(s != null, "a signal near the host")
	if s == null:
		return
	var was := PoliceTrade.darken(s)
	await get_tree().create_timer(1.0).timeout
	ok(w.officer_to(s), "an officer is sent to it")
	ok(await until(func() -> bool: return not w.scenes.is_empty() and w.scenes[0].has("posted"), 150.0), "and directs traffic")
	for i in 20:
		if Party.open(port):
			break
		port += 1
	if w.scenes.is_empty() or not await _joins_plainly():
		return
	var car: Traffic.Car = w.scenes[0].units[0].engine
	ok(await until(func() -> bool: return guest.cars.has(car.uid)), "somebody who joins later sees the patrol car")
	ok(guest.facts.get("police.details", {}).has(s.id), "and the officer in the middle: %s" % [guest.facts.get("police.details", {}).keys()])
	PoliceTrade.lighten(s, was)
	ok(await until(func() -> bool: return guest.facts.get("police.details", {}).is_empty()), "who stops when the signal runs")
	var officer: Human = w.scenes[0].crew[0].who if not w.scenes.is_empty() else null
	ok(officer != null and await until(func() -> bool: return is_instance_valid(officer) and guest.shown.nodes.has(officer.get_instance_id())), "and whom they see walk back to the car")
	ok(await until(func() -> bool: return w.scenes.is_empty(), 60.0), "it drives off")
	guest.got.erase("air")
	var near: Array = g.signals.awake.filter(func(q: SignalSite) -> bool: return q != s and not Hybrid.is_one(q.d) and not w.curb_by(q, 9.8).is_empty())
	near.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return w._gap(a.at) < w._gap(b.at))
	ok(near.any(func(q: SignalSite) -> bool: return w.engine_run(q)), "an engine is sent")
	if w.scenes.is_empty():
		return
	var r := w.scenes[0]
	ok(await until(func() -> bool: return guest.got.has("air"), 60.0) and guest.got.air[0] == "run" and guest.got.air[2][0] == r.site.d.name and Air.sane(guest.got.air), "the other hears where to: %s" % [guest.got.get("air")])
	ok(await until(func() -> bool: return r.stage == "work", 150.0), "it comes")
	ok(guest.cars.has(r.units[0].engine.uid), "they see it")
	ok(await until(func() -> bool: return r.crew.all(func(x: PlayerCrash.Walker) -> bool: return guest.shown.nodes.has(x.who.get_instance_id()))), "and both firefighters")
	ok(_refused().is_empty(), "their game takes all of it: %s" % [_refused()])
	ok(await until(func() -> bool: return w.scenes.is_empty(), 200.0), "and it leaves")
	ok(await until(func() -> bool: return guest.got.get("air", [""])[0] == "clear"), "which they hear as well")
	# The other has a job at a dark signal, and the host's city sends the officer.
	var theirs: SignalSite = near[0]
	was = PoliceTrade.darken(theirs)
	await get_tree().create_timer(1.0).timeout
	guest.got.erase("air")
	guest.say("trade", "signal")
	guest.say("doing", [Jobs.kinds().surge[0], theirs.d.name])
	w.by_chance = true
	ok(await until(func() -> bool: return w.posts.has(theirs.id), 10.0) and w._ours.get(theirs.id, "") == "dark", "an officer goes to the signal that the other has a job at")
	ok(await until(func() -> bool: return guest.got.get("air", [""])[0] == "signal" and guest.got.air[2][0] == theirs.d.name, 10.0), "and they hear it")
	ok(await until(func() -> bool: return guest.facts.get("police.details", {}).has(theirs.id), 150.0), "and see who directs traffic")
	guest.say("trade", "police")
	ok(await until(func() -> bool: return Party.who[id].trade == "police" and w._barred(theirs), 10.0), "for a police officer it is their own")
	ok(await until(func() -> bool: return w.posts.is_empty() and w.scenes.is_empty(), 90.0), "and whoever was there leaves it to them")
	w.by_chance = false
	PoliceTrade.lighten(theirs, was)
	guest.say("doing", ["", ""])
	# In the streets that somebody else runs, nobody is sent from here.
	Party.led = 1
	ok(not w.run() and not w.officer_to(s), "whoever runs the streets sends them, and nobody else")
	Party.led = 0


## The connection alone, without what `_joins` looks for in a building.
func _joins_plainly() -> bool:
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
	p.create_client("127.0.0.1", port, 4)
	api.multiplayer_peer = p
	ok(await until(func() -> bool: return p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED), "somebody connects")
	if p.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return false
	id = api.get_unique_id()
	guest.say("hello", {"version": Party._version(), "map": Party._map_mark(), "name": "Bo", "trade": ""})
	ok(await until(func() -> bool: return guest.got.has("welcome")), "and is let in: %s" % guest.got.get("no", ""))
	return guest.got.has("welcome")


## The cars that are the host's alone, but for buses and whoever has a siren.
func _own_cars() -> int:
	var tr: Traffic = g.main.traffic
	var apart := tr.cars.filter(func(c: Traffic.Car) -> bool: return not c.route.is_empty() or c.beacon)
	return tr._count() - apart.filter(func(c: Traffic.Car) -> bool: return (tr._theirs[c.lane] if tr._theirs.has(c.lane) else tr.foci.whose(c.pos, tr.focus)) == null).size()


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
	var together := traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.route.is_empty() and not c.beacon).size()
	there = s.at + Vector3(12, 0, 12)
	ok(await until(func() -> bool: return id in Party.followers and main.foci.list.size() == 1), "the host runs the streets there")
	ok(await until(func() -> bool: return s.awake and s.catch_up <= 0, 20.0), "the signal there runs")
	ok(await until(func() -> bool: return not guest.cars.is_empty() and guest.cars.values().all(func(p: Vector3) -> bool: return p.distance_to(there) < 520.0) and traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_to(there) < 400.0).size() > 12, 20.0), "there are cars there")
	var was := guest.cars
	ok(not was.is_empty() and was.values().all(func(p: Vector3) -> bool: return p.distance_to(there) < 520.0), "they are sent the cars round them, and no others: %d" % was.size())
	ok(await until(func() -> bool:
		var now := guest.cars
		return now.keys().any(func(c: int) -> bool: return was.has(c) and now[c].distance_to(was[c]) > 5.0)), "and these drive")
	guest.keep = []
	await get_tree().create_timer(4.0).timeout
	var rounds: Array = guest.keep
	guest.keep = null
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
	# The buses keep to a timetable, and what they had round them when they left the host drives on till it is out of
	# reach. Nothing may come on top of that.
	var mine := _own_cars()
	ok(mine <= maxi(traffic.wanted() + 2, together), "the host's own streets are no fuller: %d, %d wanted, %d before they left" % [mine, traffic.wanted(), together])
	await _frames("far apart", 5.0)
	# The host goes somewhere else: what the other sees goes on.
	var before := guest.cars.keys()
	traffic.populate()
	await get_tree().create_timer(0.4).timeout
	var left := before.filter(func(c: int) -> bool: return guest.cars.has(c)).size()
	ok(left > before.size() * 0.8, "%d of %d stay: filling the host's streets leaves theirs alone" % [left, before.size()])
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
	await _cab()
	_replay(rounds)


## The inside of a cab is for whoever sits in it: the others get the truck without it.
func _cab() -> void:
	g.truck.get_in(g.player)
	await get_tree().process_frame
	var cab: Node3D = g.truck.cab
	ok(cab != null and cab.is_visible_in_tree(), "the inside of the cab is there for the driver")
	var sent := Show.new().gather([g.truck])
	ok(cab != null and not sent.is_empty() and not sent.keys().any(func(q: int) -> bool: return q == int(cab.get_instance_id()) or cab.is_ancestor_of(instance_from_id(q))), "and the others are not sent it: %d parts" % sent.size())


## What the other was sent, put through the game as it is when it is the one who joins: the cars have to get from round
## to round there as well, in what is kept of them and in what is drawn.
func _replay(rounds: Array) -> void:
	var tr: Traffic = g.main.traffic
	tr.led = true
	Party.host = false
	Party.led = 1
	Party.set_process(false)
	tr.set_process(false)
	Party.rates.clear()
	Party._take(1, "cars", rounds[0])
	var first := {}
	var drawn := {}
	for b: PackedByteArray in rounds:
		Party.rates.clear()
		Party._take(1, "cars", b)
		if b.decode_u16(0) == rounds[0].decode_u16(0):
			continue
		tr._follow(0.1)
		for c in tr.cars:
			if not first.has(c.uid):
				first[c.uid] = c.pos
				drawn[c.uid] = tr.shown_at(c).origin
	var stay := tr.cars.filter(func(c: Traffic.Car) -> bool: return first.has(c.uid))
	var moved := stay.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_to(first[c.uid]) > 3.0 and tr.shown_at(c).origin.distance_to(drawn[c.uid]) > 3.0).size()
	ok(Party._cars.size() > 12 and stay.size() > 12, "whoever joins has the cars: %d" % Party._cars.size())
	ok(moved > 3, "and sees them drive: %d of %d in %d packets" % [moved, stay.size(), rounds.size()])
	Party.host = true
	Party.led = 0
	Party.set_process(true)
	tr.set_process(true)
	tr.led = false
	tr.settle_in()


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


## As a helper of somebody else who keeps the books: what dispatch gave to me stays on my list, and what I earned is
## told again when they go before they have confirmed it.
func _books() -> void:
	var who_ := Party.who
	var practice: bool = g.work.practice
	var open: Array = g.work.open.duplicate()
	g.work.practice = false
	for id: int in Party.mates:
		g.player.global_position = Party.mates[id].place() + Vector3(900, 0, 0)
		g.windows.show_("together")
		var way := g.skips.way("Go there", Party.mates[id].place(), func() -> void: pass)
		ok(way.cost > 0.0 and g.windows._root.find_children("*", "Button", true, false).any(func(q: Button) -> bool: return not q.is_queued_for_deletion() and q.text == way.text), "going to another player says what it costs: %s" % way.text)
	g.windows.close()
	Party.host = false
	Party.who = {1: {"name": "Host", "trade": g.trade, "since": 5}, 999: {"name": "Alma", "trade": g.trade, "since": 1}, 998: {"name": "Bo", "trade": g.trade, "since": 3}}
	g.work.practice = false
	Party._books = {}
	var b := {"open": [], "money": 100.0, "done_count": 1, "stars_sum": 3, "standing": 50.0}
	var mine := {"kind": "x", "title": "Mine", "uid": 71, "desk": 4}
	g.work.open.assign([mine, {"kind": "x", "title": "Old", "uid": 72}])
	Party._see_books(999, b)
	ok(g.work.open.size() == 1 and is_same(g.work.open[0], mine) and Party._books.calls.is_empty(), "a call that is only mine stays, and is not said to be taken")
	g.work.money += 40.0
	Party._say_books()
	ok(Party.earned.owed() == {"money": 40.0}, "what I earned is not in the books yet")
	Party._see_books(999, b.merged({"money": 110.0}, true))
	ok(g.work.money == 150.0, "books that were sent before that arrived do not take it away again")
	Party.who.erase(999)
	Party._say_books()
	ok(Party._books.keeper == 998 and Party.earned.owed() == {"money": 40.0}, "and it is told to the next who keeps the books")
	Party._see_books(998, b.merged({"money": 150.0, "taken": {Party.earned.mark: {"money": 40.0}}}, true))
	ok(Party.earned.owed().is_empty() and g.work.money == 150.0, "who has it in them")
	g.work.money += 5.0
	Party._say_books()
	var mark: int = Party.earned.mark
	Party.who.erase(998)
	Party._say_books()
	ok(g.work.money == 155.0 and Party._books.is_empty() and Party.earned.mark != mark and Party.earned.taken[mark] == {"money": 45.0}, "when it is me who keeps them, all of it is in what I have")
	# A drive that a helper skips is paid by the company: it goes into the books as pay does.
	Party.who[997] = {"name": "Cleo", "trade": g.trade, "since": 1}
	Party._see_books(997, b.merged({"money": 500.0}, true))
	var skip := g.skips.way("Go", g.player.global_position + Vector3(1200, 0, 0), func() -> void: pass)
	skip.act.call()
	Party._say_books()
	ok(skip.cost > 0.0 and Party.earned.owed() == {"money": -skip.cost} and is_equal_approx(g.work.money, 500.0 - skip.cost), "a drive that a helper skips is told to whoever keeps the books: %s" % [Party.earned.owed()])
	Party._see_books(997, b.merged({"money": 480.0}, true))
	ok(is_equal_approx(g.work.money, 480.0 - skip.cost), "and new books do not give it back")
	g.skips.today().merge({"n": 0, "cost": 0.0}, true)
	g.work.open.assign(open)
	g.work.practice = practice
	Party.who = who_
	Party._books = {}
	Party.host = true


## Another player's truck that comes to stand right where the player is does not push them into the ground, and is
## solid again once they are clear of it. Whoever is under the ground all the same is put back on it.
func _on_top() -> void:
	var p := g.player
	var at := p.global_position
	Party.who[7777] = {"name": "Mallory", "trade": "road"}
	for q: Array in [[Vector3.ZERO, 0.0], [Vector3(0.7, 0, 0), 0.0], [Vector3(0, 0, 3.2), 0.0], [Vector3(0.4, 0, 1.0), 1.1]]:
		var there := Transform3D(Basis(Vector3.UP, q[1]), at + q[0])
		Party._take(7777, "pose", [at, 0.0, 0.0, false, true, there, "service", 0.0, false, []])
		var low_ := 0.0
		for i in 60:
			await get_tree().physics_frame
			low_ = maxf(low_, p.global_position.distance_to(at))
		ok(low_ < 0.15, "a truck put down on the player, %s off, moves them %.2f m" % [q[0], low_])
		var block: PhysicsBody3D = Party.mates[7777]._block
		there.origin += Vector3(40, 0, 0)
		Party._take(7777, "pose", [there.origin, 0.0, 0.0, false, true, there, "service", 0.0, false, []])
		for i in 20:
			await get_tree().physics_frame
		ok(not block.get_rid() in p._through, "and it is solid to them again when it has gone")
		for side: float in [1.0, -1.0]:
			var from := Transform3D(p.global_basis, there.origin + there.basis.x * 2.0 * side + Vector3(0, 0.3, 0))
			var step := there.basis.x * -0.05 * side
			var gone := 0
			while gone < 30 and not p.test_move(from.translated(step * gone), step):
				gone += 1
			ok(gone > 8 and gone < 18, "so that they walk into its side, %s off: after %.2f m" % [q[0], gone * 0.05])
		p.global_position = at
	for deep: float in [1.9, 12.0]:
		p.global_position = at - Vector3(0, deep, 0)
		p.velocity = Vector3.ZERO
		await get_tree().create_timer(2.0).timeout
		ok(absf(p.global_position.y - at.y) < 0.3, "a player %.0f m under the ground is put back on it: %.2f m off" % [deep, p.global_position.y - at.y])
		p.global_position = at
		p.velocity = Vector3.ZERO
	# The same over a tunnel: there is a floor to land on down there, and no way up from it. All of them is under the street,
	# for what still sticks out of it is pushed up by itself.
	var floor_ := StaticBody3D.new()
	var box := CollisionShape3D.new()
	box.shape = BoxShape3D.new()
	box.shape.size = Vector3(20, 0.5, 20)
	floor_.add_child(box)
	g.add_child(floor_)
	floor_.global_position = at - Vector3(0, 7.0, 0)
	for i in 20:
		await get_tree().physics_frame
	p.global_position = at - Vector3(0, 2.4, 0)
	p.velocity = Vector3(0, -2.0, 0)
	await get_tree().create_timer(2.5).timeout
	ok(absf(p.global_position.y - at.y) < 0.3, "nor do they end up in a tunnel under the street: %.2f m off" % (p.global_position.y - at.y))
	floor_.queue_free()
	# Whoever goes to somebody at the wheel comes to stand behind them, or they could not drive on.
	var spot := g.kerbside(at)
	var bus := Transform3D(Basis.looking_at(spot[1]), spot[0])
	Party._take(7777, "pose", [spot[0], 0.0, 0.0, false, true, bus, "city_bus", 0.0, false, []])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var ends := PhysicsRayQueryParameters3D.create(bus * Vector3(0, 1.4, -9.0), bus * Vector3(0, 1.4, 0), 2, [g.truck.get_rid()])
	var nose := g.get_world_3d().direct_space_state.intersect_ray(ends)
	ok(not nose.is_empty() and absf((bus.affine_inverse() * nose.position).z + 6.1) < 0.4, "a mate's bus is solid all the way to its nose: %s" % [nose.get("position")])
	# The free place that is found is 14 m before it.
	await g._travel("a mate", bus.origin, true, func() -> Array: return [bus * Vector3(0, 0, -14.0), spot[1]])
	var off := bus.affine_inverse() * g.truck.global_position
	ok(off.length() > 9.0 and not (off.z < 0.0 and off.z > -40.0 and absf(off.x) < 3.2), "whoever comes to a bus at its stop is not put in its way: %s from it" % off)
	# Two bus drivers begin their day out front at the same garage.
	var first_: Array = g.crews.bus.berth()
	var parked := Transform3D(Basis.looking_at(first_[1]), first_[0])
	Party._take(7777, "pose", [parked.origin, 0.0, 0.0, false, false, parked, "city_bus", 0.0, false, []])
	var next_: Array = g.crews.bus.berth()
	ok(first_[0].distance_to(next_[0]) > 5.0 , "a second bus stands beside the first, with room to walk round it: %.1f m off" % first_[0].distance_to(next_[0]))
	Party._went(7777)
	ok(g.crews.bus.berth()[0] == first_[0], "and in its place when that one has gone")
	# Whoever joins is told where the others' trucks are while the city is still being built, and starts beside them.
	Party.who[7777] = {"name": "Mallory", "trade": "bus"}
	g.started = false
	Party._take(7777, "pose", [parked.origin, 0.0, 0.0, false, false, parked, "city_bus", 0.0, false, []])
	ok(g.crews.bus.berth()[0] == next_[0], "whoever joins starts beside a bus that was there before")
	g.started = true
	p.global_position = at
	p.velocity = Vector3.ZERO
	Party._went(7777)
	await get_tree().physics_frame


## The save of somebody who keeps the books of the signals, on another computer than the host's, is let in with a job half done.
func _halves() -> void:
	var s: SignalSite = g.signals.awake[0] if not g.signals.awake.is_empty() else g.signals.sites[0]
	for kind: String in ["flasher", "walk_led", "ls_open"]:
		g.jobs.practice = true
		g.jobs.take(g.jobs.make(kind, s))
		var d: Dictionary = g.keeper.half(g.jobs)
		ok(not d.is_empty(), "%s can be written down half done" % kind)
		Fit.why = ""
		ok(Fit.career("career.json", JSON.stringify({"money": 10.0, "half": d})), "and the host lets it in: %s" % Fit.why)
		g.jobs.give_up()


## Every kind of message, spoiled, both ways: to the host from a player, and to a player from the host. The city goes on
## through all of it.
func _hostile() -> void:
	var at := g.player.global_position
	var j: Dictionary = g.crews.road.make("pothole")
	j.uid = 4242
	for q in g.main.premises.places:
		if q.ready:
			house = q
	var good := {
		"pose": [at, 0.0, 0.0, false, false, Transform3D(Basis.IDENTITY, at), "service", 0.0, false, [Transform3D(Basis.IDENTITY, at), true, 3.0, 0.1, 0.0]],
		"trade": ["road", false], "doing": ["Pothole", "Elm Street"], "chat": "Hello", "took": 5, "task": ["pothole", "Elm Street", at], "add": ["road", 7, {"money": 5.0}],
		"books": {"open": [Party._wrap(j)], "money": 5.0, "done_count": 1, "stars_sum": 3, "standing": 50.0},
		"save": ["road_career.json", JSON.stringify({"money": 5})], "way": [[at, 3.0, false]], "want": ["1"], "shape": Party._pack(["1", {"class": "BoxMesh", "props": {"size": Vector3.ONE}}]),
		"clock": Party._clock_now(), "engine": ["to", at], "station": [house.id, 0, "out", Transform3D(Basis.IDENTITY, at), true, true], "train": [0, "freight", 10.0, 1, 60],
		"site": [thrown.id, Party._pack(Share.site(thrown)), null], "place": [house.id, Party._pack(Share.building(house))],
		"facts": Party._pack([["water.valves", 33, 0.5], ["streets.closed", 9, 20.0]]), "scene": Party._pack({"all": [[5, 0, Transform3D(Basis.IDENTITY, at), ["omni", {"light_energy": 1.0}]]]}), "moves": Party._pack([[5, Transform3D(Basis.IDENTITY, at)]]),
		"folk": [[5, 5, at, 0.0, false]], "wrecks": [[5, "sedan", 4.5, Color.RED, Transform3D(Basis.IDENTITY, at)]], "who": Party.who.duplicate(true), "cars": Party._cars_now(at)[0],
		"riders": PackedFloat32Array([5.0, 77.0, 0.0, at.x, at.y, at.z, 1.0, 4.0]),
		"desk": ["job", 4, Party._wrap(j), "Pothole", "Elm Street", at, 2],
	}
	var watch := Spite.watch()
	var r := RandomNumberGenerator.new()
	r.seed = int(str(GameState.args.get("seed", "77")))
	for kind: String in good:
		ok(Wire.sane(kind, good[kind]), "a real %s passes" % kind)
	var from := 7777
	var many := int(str(GameState.args.get("many", "2600")))
	var worst := 0
	var slow := ""
	var where_ := g.player.global_position
	var sunk := 0.0
	for as_host: bool in [true, false]:
		Party.host = as_host
		if not as_host:
			from = 1
			Party.led = 1
		for i in many:
			var kind: String = good.keys()[r.randi() % good.size()]
			var d: Variant = good[kind]
			# In a packed one it is the inside that is spoiled, as often as not.
			if d is PackedByteArray and kind != "cars" and r.randf() < 0.8:
				d = Party._pack(Spite.twist(Party._unpack(d), r))
			elif kind in ["site", "place"] and r.randf() < 0.8:
				d = d.duplicate()
				d[1] = Party._pack(Spite.twist(Party._unpack(d[1]), r))
			elif i % 9 != 0:
				d = Spite.twist(d, r)
			if as_host and not Party.who.has(from):
				Party.who[from] = {"name": "Mallory", "trade": "road"}
			if not as_host:
				Party.who[1] = {"name": "Host", "trade": "road"}
			Party.rates.clear()
			var t := Time.get_ticks_usec()
			Party._take(from, kind, d)
			t = Time.get_ticks_usec() - t
			if t > worst:
				worst = t
				slow = kind
			if i % 25 == 0:
				await get_tree().process_frame
				sunk = maxf(sunk, where_.y - g.player.global_position.y)
		for i in 60:
			await get_tree().physics_frame
			sunk = maxf(sunk, where_.y - g.player.global_position.y)
		var l := watch.since()
		for e: String in l.slice(0, 12):
			print("      ", e)
		ok(l.is_empty(), "%d spoiled messages do %s no harm (%d kinds of error)" % [many, "the host" if as_host else "a player", l.size()])
	print("  the slowest took %.1f ms, a %s" % [worst / 1000.0, slow])
	ok(is_instance_valid(g) and Party.on and g.started and g.player.global_position.distance_to(where_) < 20.0, "and the game goes on")
	ok(sunk < 0.3, "and the player never sinks into the ground: %.2f m" % sunk)
	ok(Party._kept.keys().all(func(f: String) -> bool: return Till.trade_of(f) == "signal" or g.crews.has(Till.trade_of(f))), "nothing is written that is no career: %s" % [Party._kept.keys()])
	Party.host = true
	Party._went(7777)
	OS.remove_logger(watch)


## Whoever will not stop sending is put out, with a word why, and may come again.
func _flood() -> void:
	Party.who = {1: {"name": "Host", "trade": g.trade}}
	guest.got.clear()
	var p := ENetMultiplayerPeer.new()
	p.create_client("127.0.0.1", port, 4)
	var api: SceneMultiplayer = guest.multiplayer
	api.multiplayer_peer = p
	ok(await until(func() -> bool: return p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED), "somebody comes again")
	guest.say("hello", {"version": Party._version(), "map": Party._map_mark(), "name": "Mallory", "trade": ""})
	ok(await until(func() -> bool: return guest.got.has("welcome")), "and is let in")
	var since := Dice.msec()
	while not guest.got.has("no") and Dice.msec() < since + 40000 and p.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		for i in 60:
			guest.say("chat", "Hello")
		await get_tree().create_timer(0.1).timeout
	ok(str(guest.got.get("no", "")).contains("sending too much"), "one who sends without end is told so: %s" % guest.got.get("no"))
	print("  put out after %.0f s" % ((Dice.msec() - since) / 1000.0))
	ok(await until(func() -> bool: return Party.who.size() == 1, 10.0), "and is gone")
	ok(Party.on and Party.host, "and the company is still open")
