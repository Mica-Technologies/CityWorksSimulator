class_name MinimapPlay
extends RefCounted
## The small map on the way to a job: there when a call is taken, the same turns as the streets have and as the bus is told,
## gone on arrival, in a close look and behind an open page, and its key and settings. It needs no screen: --auto=minimap.

const TRADES := ["signal", "power", "water", "bus"]

var t: Node
var game: Game
var p: Player
var w: Windows
var m: Minimap


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = game.player
	w = game.windows
	m = game.hud.map


func ok(yes: bool, what: String) -> void:
	t.ok(yes, what)


## Until it has found the way, or ten seconds.
func found() -> bool:
	var from := Dice.msec()
	while (m.way == null or m._busy) and Dice.msec() - from < 10000:
		await t.get_tree().process_frame
	await soon()
	return m.way != null


func soon() -> void:
	game.hud._t = 0.0
	await t.frames(3)
	game.hud._t = 0.0
	await t.frames(3)


func start(id: String) -> void:
	w.show_("title")
	game.started = false
	GameState.trade = id
	await game.begin("practice")
	w.close()
	await t.frames(5)


func far_job() -> Dictionary:
	var work: Node = game.work
	for i in 12:
		for j: Dictionary in work.open:
			var s := game.spot(j)
			if s.name != "" and Vector2(s.at.x - p.global_position.x, s.at.z - p.global_position.z).length() > 700.0:
				return j
		work.fill(p.global_position)
	return {}


func call_() -> void:
	Saves.away = {}
	var kept := [GameState.minimap, GameState.minimap_large, GameState.minimap_north]
	var houses := 0
	_words()
	_ways()
	_corners()
	_addresses()
	for id: String in TRADES:
		if id != "signal" and not game.crews.has(id):
			print("  this map has no ", id)
			continue
		await start(id)
		if id == "bus":
			await _bus()
			continue
		await soon()
		ok(m.visible and not m.face.visible and not m.words.visible and m.place.text != "", "%s: before a call is taken it only says where they are: %s" % [id, m.place.text])
		var j := far_job()
		ok(not j.is_empty(), "%s: there is a call some way off" % id)
		if j.is_empty():
			continue
		game.work.take(j)
		ok(await found() and m.visible, "%s: the way is shown when a call is taken" % id)
		if m.way:
			_reaches(id, game.spot(j).at)
		if id == "signal":
			await _hides()
			await _key()
			await _room()
			await _cost()
		await game.reach(game.spot(j).name, game.spot(j).at, true)
		await soon()
		houses += _houses()
		print("  MINIMAP here: ", m.place.text)
		ok(not m.routed and not m.face.visible and m.place.text != "", "%s: the way is gone when they have arrived: %.0f m off" % [id, game.crew.far(j) if game.crew else 0.0])
		game.work.give_up()
		await soon()
		ok(not m.routed and m.goal.is_empty(), "%s: and nothing is left of it afterward" % id)
	ok(houses > 0, "houses were asked for their address: %d" % houses)
	GameState.minimap = kept[0]
	GameState.minimap_large = kept[1]
	GameState.minimap_north = kept[2]
	Saves.away = null


func _words() -> void:
	ok(Wayfinder.say([200.0, "L", "Elm Street"], 900.0, "") == "In 650 ft, turn left on Elm Street", "a turn: " + Wayfinder.say([200.0, "L", "Elm Street"], 900.0, ""))
	ok(Wayfinder.say([20.0, "R", "Elm Street"], 900.0, "") == "Turn right on Elm Street", "a turn that is here")
	ok(Wayfinder.say([1609.0, "T", "Elm Street"], 1700.0, "") == "In 1.0 mi, go straight onto Elm Street", "a street that changes its name")
	ok(Wayfinder.say([], 500.0, "Elm Street") == "0.3 mi to go on Elm Street", "the last stretch")
	ok(Wayfinder.say([], 20.0, "Elm Street") == "You're almost there", "and the end")


## Ways between places all over the city, against the streets themselves.
func _ways() -> void:
	var world: Dictionary = game.main.world.net
	var net := Wayfinder.table(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var usable: Array = world.edges.filter(func(e: Dictionary) -> bool: return e.cls != "ramp" and e.len > 60.0)
	var none := 0
	var longest := 0.0
	var took := 0.0
	var many := 0
	for i in 40:
		var a: Dictionary = usable[rng.randi() % usable.size()]
		var b: Dictionary = usable[rng.randi() % usable.size()]
		var from := (Vector2(a.pts[0], a.pts[1]) + Vector2(a.pts[2], a.pts[3])) / 2.0
		var to := (Vector2(b.pts[0], b.pts[1]) + Vector2(b.pts[2], b.pts[3])) / 2.0
		var face := (Vector2(a.pts[2], a.pts[3]) - Vector2(a.pts[0], a.pts[1])).normalized()
		var t0 := Time.get_ticks_usec()
		var x := Wayfinder.find(net, from, face, to)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		took += ms
		longest = maxf(longest, ms)
		if x == null:
			none += 1
			continue
		many += 1
		ok(x.to >= x.from - 5.0, "way %d goes forward: %.0f to %.0f" % [i, x.from, x.to])
		# The turns that are told, against those that the line takes.
		var said := net.directions(x.legs).filter(func(q: Array) -> bool: return q[0].begins_with("Left") or q[0].begins_with("Right")).map(func(q: Array) -> String: return q[0].left(1) + " " + str(q[1]))
		var mine := x.turns.filter(func(q: Array) -> bool: return q[1] != "T").map(func(q: Array) -> String: return str(q[1]) + " " + str(q[2]))
		ok(said == mine, "way %d has the turns the bus's directions have: %s, %s" % [i, said, mine])
		for q: Array in x.turns:
			if q[1] == "T":
				continue
			var at := spot(x, q[0])
			var before := at - spot(x, q[0] - 25.0)
			var after := spot(x, q[0] + 25.0) - at
			var bend := before.angle_to(after)
			ok((bend > 0.0) == (q[1] == "R") or absf(bend) < 0.35, "way %d bends where it says %s on %s: %.2f" % [i, q[1], q[2], bend])
	ok(none == 0, "there is a way between any two streets: %d of 40 had none" % none)
	print("  MINIMAP search: %.1f ms on average, %.1f at most, over %d ways, on another thread" % [took / 40.0, longest, many])


## What it says about places all over the city, against the streets themselves.
func _corners() -> void:
	var world: Dictionary = game.main.world.net
	var at := Whereabouts.new(game)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 30:
		# At a junction of two streets.
		var e: Dictionary = world.edges[rng.randi() % world.edges.size()]
		var names := {}
		for q: Dictionary in world.edges:
			# An alley has no name to be told by.
			if q.cls != "ramp" and q.name != "" and (int(q.a) == int(e.a) or int(q.b) == int(e.a)):
				names[q.name] = true
		var p := Whereabouts._node(world, int(e.a))
		var said := at.say(p)
		ok(said != "" and (names.size() < 2 or names.keys().any(func(n: String) -> bool: return said.begins_with(n + " at "))), "a corner is told: %s, %s" % [said, names.keys()])
		# And in the middle of a block.
		if e.cls == "ramp" or e.len < 150.0:
			continue
		var mid: Array = TrashRoute.on(e, e.len / 2.0)
		said = at.say(mid[0])
		ok(e.name in said or said.begins_with("Near "), "and a block of %s: %s" % [e.name, said])


## Nor has any house of the city another address there than here. It may stand in a bend, as near to one piece of its street as to the next.
func _addresses() -> void:
	var root := game.main.world as World
	var net: Dictionary = root.net
	TrashRoute._index(net, root.info.get("id", root.info.dir))
	var n := 0
	var two: Array[String] = []
	for file in DirAccess.get_files_at(root.info.dir.path_join("chunks")):
		var key := Vector2i(int(file.get_slice("_", 0)), int(file.get_slice("_", 1)))
		if TrashRoute._houses.has(key) or root.info.get("trash", {}).get("alleys", false):
			continue
		for h: Array in TrashRoute.houses(root, key):
			n += 1
			var at := Vector2(h[0].x, h[0].z)
			if h[2] > 0.01 and h[2] < float(net.edges[h[1]].len) - 0.01:
				continue             # beside its own piece, and not past the end of it
			var off := absf(TrashRoute.beside(net.edges[h[1]], at)[1])
			# The pieces that meet at either end of its own are the only ones that can be just as near.
			for e: int in TrashRoute._nodes[int(net.edges[h[1]].a)] + TrashRoute._nodes[int(net.edges[h[1]].b)]:
				if e < h[1] and not net.edges[e].cls in ["alley", "ramp"] and absf(TrashRoute.beside(net.edges[e], at)[1]) <= off:
					two.append(TrashRoute.address(net.edges[h[1]].name, h[1], h[2], h[3]))
		TrashRoute._houses.erase(key)
		TrashRoute._things.erase(key)
	ok(two.is_empty(), "each of %d houses has one address: %s" % [n, two.slice(0, 5)])


## A house nearby has the address that the garbage rounds know it by.
func _houses() -> int:
	var world: Dictionary = game.main.world.net
	var at := Whereabouts.new(game)
	var root := game.main.world as World
	var tried := 0
	TrashRoute._index(world, root.info.get("id", root.info.dir))
	for key: Vector2i in root._near:
		if tried >= 20 or not root._near[key] is Node3D:
			continue
		if root.info.get("trash", {}).get("alleys", false):
			# Here the carts stand in the alley, and what a route is told of a house is another matter.
			for h: Vector2 in (root._near[key].get_meta("homes", PackedVector2Array()) as PackedVector2Array).slice(0, 4):
				var said := at._house(world, h) if at.say(h) != "" else ""
				if said == "":
					continue
				tried += 1
				var e: Dictionary = world.edges[at._street(world, h)[0]]
				ok(said.get_slice(" ", 0).is_valid_int() and said.ends_with(" " + e.name), "a house has a number on its street: %s, %s" % [said, e.name])
			continue
		for h: Array in TrashRoute.houses(root, key).slice(0, 4):
			var want := TrashRoute.address(world.edges[h[1]].name, h[1], h[2], h[3])
			var got := at._house(world, Vector2(h[0].x, h[0].z)) if at.say(Vector2(h[0].x, h[0].z)) != "" else ""
			tried += 1
			ok(got == want, "a house has one address: %s, %s" % [got, want])
	return tried


func spot(x: Wayfinder.Way, s: float) -> Vector2:
	for i in x.pts.size() - 1:
		if x.cum[i + 1] >= s and x.cum[i + 1] > x.cum[i]:
			return x.pts[i].lerp(x.pts[i + 1], clampf((s - x.cum[i]) / (x.cum[i + 1] - x.cum[i]), 0.0, 1.0))
	return x.pts[-1]


## It ends beside the place, and what is said comes true all along it.
func _reaches(id: String, at: Vector3) -> void:
	var there := Vector2(at.x, at.z)
	var near: Array = Wayfinder.beside(game.main.world.net, there)
	ok(spot(m.way, m.way.to).distance_to(there) < near[2] + 15.0, "%s: the way ends beside the place: %.0f m, the nearest street is %.0f m off" % [id, spot(m.way, m.way.to).distance_to(there), near[2]])
	ok(m.words.text == m.say() and m.words.text != "", "%s: it says what is next: %s" % [id, m.words.text])
	ok(not m._route.is_empty() and m._route[0].size() > 0 and not (m._route[1] as PackedInt32Array).is_empty(), "%s: and the line is drawn" % id)
	var was := [m.at, m._piece, m._most, m._off]
	var last := -1.0
	var back := 0
	var s := m.way.from
	while s < m.way.to:
		m._follow(spot(m.way, s), 0.2)
		if m.at < last - 1.0:
			back += 1
		last = m.at
		s += 8.0
	ok(back == 0 and absf(last - m.way.to) < 20.0 and m._off == 0.0, "%s: it is followed from one end to the other: %d steps back, %.0f of %.0f m" % [id, back, last, m.way.to])
	m.at = was[0]
	m._piece = was[1]
	m._most = was[2]
	m._off = was[3]


func _hides() -> void:
	w.show_("map")
	await soon()
	ok(not m.is_visible_in_tree(), "nothing of it is over an open page")
	w.close()
	await soon()
	ok(m.is_visible_in_tree(), "and it is back when the page is closed")
	var thing := Usable.make(game, Vector3(0, -50, 0), Vector3.ONE * 0.1, "Cabinet", func() -> void: pass, "Look")
	var old := p.close_up
	p.close_up = thing
	m.tick(0.2)
	ok(not m.visible, "it is away while they look closely at something")
	p.close_up = old
	thing.queue_free()
	m.tick(0.2)
	ok(m.visible, "and back after that")


func _key() -> void:
	var k := Keys.of("minimap")
	ok(k == KEY_0 and Keys.taken(k, "minimap") == "", "its key is its own")
	await t.key(k)
	await soon()
	ok(not m.visible and not GameState.minimap, "the key hides it")
	ok("minimap" in GameState.KEPT and "minimap_large" in GameState.KEPT and "minimap_north" in GameState.KEPT, "which is kept with the settings")
	await t.key(k)
	ok(await found() and m.visible and GameState.minimap, "and shows it again")


func _room() -> void:
	GameState.minimap_large = false
	await soon()
	var small := m.size
	GameState.minimap_large = true
	await soon()
	ok(m.fits == 2 and m.face.visible, "there is room for the larger one in a usual window, on foot: %d" % m.fits)
	ok(m.size.x > small.x + 50.0, "the larger one is larger: %s, %s" % [small, m.size])
	game.truck.get_in(p)
	await soon()
	ok(m.fits == 2 and m.face.visible, "and at the wheel: %d, %s" % [m.fits, m.get_global_rect()])
	game.truck.get_out()
	await t.frames(3)
	GameState.minimap_large = false
	await soon()
	var up := m._city.transform.get_rotation()
	var f := -(p.truck if p.truck else p as Node3D).global_basis.z
	ok(Vector2(f.x, f.z).normalized().rotated(up).distance_to(Vector2.UP) < 0.02, "what is ahead is at the top")
	GameState.minimap_north = true
	await soon()
	ok(absf(m._city.transform.get_rotation()) < 0.001, "or north is")
	GameState.minimap_north = false
	await soon()
	ok(Rect2(Vector2.ZERO, m.face.size).has_point(m._pin.position), "the pin stays in the picture: %s" % m._pin.position)


## What it takes on the main thread.
func _cost() -> void:
	var from := Dice.msec()
	while m._mesh.is_empty() and Dice.msec() - from < 10000:
		await t.get_tree().process_frame
	ok(not m._mesh.is_empty() and m._mesh[1].size() > 100, "the streets are drawn")
	if m._mesh.is_empty() or m.way == null:
		return
	var each := _time(m._process.bind(0.016))
	var ticks := _time(m.tick.bind(0.0))
	var here := _time(func() -> void: m.here.say(Vector2(p.global_position.x, p.global_position.z)))
	print("  MINIMAP where they are: %.3f ms, no more than five times a second and only once they have moved" % here)
	var fresh := _time(func() -> void:
		m.here._middle = Vector2.INF
		m.here.say(Vector2(p.global_position.x, p.global_position.z)))
	print("  MINIMAP a few blocks on: %.3f ms once" % fresh)
	ok(fresh < 8.0, "nor is there a hitch a few blocks on: %.3f ms" % fresh)
	ok(here < 3.0, "and so does where they are: %.3f ms" % here)
	var with := _time(game.hud._arrange)
	m.wanted = false
	var without := _time(game.hud._arrange)
	m.wanted = true
	print("  MINIMAP finding room for it: %.3f ms five times a second" % (with - without))
	ok(with - without < 2.0, "and so does its place: %.3f ms" % (with - without))
	print("  MINIMAP cost: %.4f ms a frame, %.3f ms five times a second; %d triangles of streets, %d of the way" % [each, ticks, m._mesh[1].size() / 3, m._route[1].size() / 3])
	ok(each < 0.1 and ticks < 2.0, "it costs next to nothing: %.4f ms a frame, %.3f ms five times a second" % [each, ticks])


static func _time(what: Callable) -> float:
	var all := []
	for i in 200:
		var t0 := Time.get_ticks_usec()
		what.call()
		all.append(Time.get_ticks_usec() - t0)
	all.sort()
	return all[100] / 1000.0


## The bus has a way of its own, and the map must not have another.
func _bus() -> void:
	var c: BusTrade = game.bus
	var j := {}
	for i in 30:
		for q: Dictionary in game.work.open:
			if q.has("legs"):
				j = q
		if not j.is_empty():
			break
		game.work.fill(p.global_position)
	ok(not j.is_empty(), "bus: there is a trip")
	if j.is_empty():
		return
	game.work.take(j)
	j.info.handed = true             # what comes before the drive is for its own test
	await t.frames(10)
	if p.truck == null and c.bus:
		c.bus.get_in(p)
	ok(await found(), "bus: there is a way before it is in the street")
	c._replan()                      # as it does once it is
	await soon()
	ok(not c.path.is_empty() and m._bus_legs == c.path and m.way.legs == c.path, "bus: the line is the way the bus is sent: %s, at the wheel %s, shown %s, %d legs, %d here, %d in the way" % [c.phase(), p.truck != null, m.routed, c.path.size(), m._bus_legs.size(), m.way.legs.size() if m.way else 0])
	var q := c.next_turn()
	if q.is_empty():
		ok("turn" not in m.say().to_lower(), "bus: no turn to come, and none is told: %s" % m.say())
	else:
		ok(("turn " + q[0].to_lower()) in m.say().to_lower() and m.say().ends_with(q[1]), "bus: the next turn is the one beside the wheel: %s, %s" % [q, m.say()])
	game.work.give_up()
