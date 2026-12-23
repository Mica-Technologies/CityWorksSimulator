extends Node3D
## Tests of the streets as they load and of what drives on them, without a window:
##   godot --headless --path game res://scenes/world_test.tscn -- --test [--map=merrimack]
## A square that is changed while it is being made comes out changed, grass is planted once, trains run the whole
## line, a cleared crash is forgotten, and traffic keeps moving at any frame rate without cars in one another.

var fails := 0
var checks := 0
var world := World.new()
var signals := Signals.new()
var traffic := Traffic.new()
var railway := Railway.new()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var id := "merrimack"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			id = a.trim_prefix("--map=")
	add_child(world)
	world.setup(Maps.find(id))
	world.process_mode = Node.PROCESS_MODE_DISABLED     # moved on by hand, so that things can change in between
	add_child(signals)
	signals.setup(world.net, 10.0 * 3600.0)
	signals.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(traffic)
	traffic.setup(world.net, signals)
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(railway)
	railway.setup(world.net, traffic, signals)
	railway.process_mode = Node.PROCESS_MODE_DISABLED
	await _squares()
	await _grass()
	_trains()
	_cleared()
	_gives_way()
	_by_hand()
	_still_inside()
	_seen_by_loops()
	_flow()
	_closed_block()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Lets the threads finish, without taking anything over from them.
func _threads() -> void:
	while not world._tasks.is_empty() and world._done.size() < world._tasks.size():
		await get_tree().process_frame


func _settle() -> void:
	for i in 4000:
		world._process(1.0 / 60.0)
		if world.settled() and world.idle():
			return
		await get_tree().process_frame


# ---------------------------------------------------------------- squares

## Lines and lamps that change while their square is on a thread. Whether a pole itself is drawn cannot be asked
## without a graphics card.
func _squares() -> void:
	var g := world.grid
	if g == null:
		return
	# A pole with a span and a lamp near it, well inside the map.
	var pole := -1
	for i in g.n_poles:
		var p := g.pole_at(i)
		if int(g.poles[i * PowerGrid.POLE + 9]) >= 0 and absf(p.x) < 2000.0 and absf(p.z) < 2000.0 and g._lights_in.has(g.key(p)):
			pole = i
			break
	var at := g.pole_at(pole)
	var k := g.key(at)
	var lamp: int = g._lights_in[k][0]
	var name_: String = g.pole_parts(pole)[0]
	var span := "%d-%d" % [pole, int(g.poles[pole * PowerGrid.POLE + 9])]
	var others := world.get_child_count()
	world.focus = at
	world.refresh()
	check(world._near.get(k) is bool, "the square is being made")
	await _threads()
	world.set_shown(name_, at, false)
	g.set_cut(span, "all")
	world.relight(k, true)
	g.set_fault(lamp, PowerGrid.GONE)
	GameState.night = 1.0
	await _settle()
	var root: Node3D = world._near[k]
	check(_lamps_at(root, g.light_at(lamp)) == 0, "a lamp taken down while its square was loading is gone")
	var less: int = root.get_node("Lines").mesh.surface_get_array_len(0)
	check(root.get_node("Lights").get_child(0).visible, "night fell while it was loading, and the lamps are lit")
	world.set_shown(name_, at, true)
	g.set_cut(span, "")
	world.relight(k, true)
	g.set_fault(lamp, PowerGrid.OK)
	check(root.get_node("Lines").mesh.surface_get_array_len(0) > less, "the wires are put back")
	check(_lamps_at(root, g.light_at(lamp)) == 1, "and its lamp")
	# What hangs over a sign that is knocked down goes with it, and stays away when the square is made again.
	var words := root.get_children().filter(func(c: Node) -> bool: return c.has_meta("lettering"))
	check(not words.is_empty(), "there is lettering in the square")
	var spot: Vector3 = words[0].position if not words.is_empty() else at
	var seen := func() -> int: return (world._near[k] as Node3D).get_children().filter(func(c: Node) -> bool: return c.has_meta("lettering") and world._over(c.position, spot) and c.visible).size()
	var had: int = seen.call()
	world.set_lettering(spot, false)
	check(had > 0 and seen.call() == 0, "the names go with the sign")
	# Gone and come back to: nothing is left behind.
	world.focus = at + Vector3(1600, 0, 0)
	await _settle()
	world.focus = at
	world.refresh()
	check(world._near.get(k) is bool, "the square is made again")
	await _threads()
	g.set_out("test", [], [g.light_tx(lamp)])
	await _settle()
	check(_lamps_at(world._near[k], g.light_at(lamp)) == 0, "the power failed while it was loading, and its lamp is dark")
	g.set_out("test")
	check(_lamps_at(world._near[k], g.light_at(lamp)) == 1, "and is lit when the power is back")
	check(seen.call() == 0, "the names are still down")
	world.set_lettering(spot, true)
	check(had > 0 and seen.call() == had, "and come back with the new sign")
	await get_tree().process_frame
	var known := (world._near.values() + world._far.values()).filter(func(n: Variant) -> bool: return n is Node).size()
	check(world.get_child_count() == others + known, "squares left behind are let go: %d known, %d there" % [known, world.get_child_count() - others])
	GameState.night = 0.0


func _lamps_at(root: Node3D, at: Vector3) -> int:
	return root.get_node("Lights").get_child(0).get_children().filter(func(l: Node3D) -> bool: return l.position.distance_to(at) < 1.5).size()


# ---------------------------------------------------------------- grass

## The setting is changed while tiles are being planted.
func _grass() -> void:
	var was: int = GameState.g_grass
	var grass := world.grass
	grass.process_mode = Node.PROCESS_MODE_DISABLED
	# Out where there are lawns.
	var some: Dictionary = {}
	for s: Vector2i in grass._lawns:
		if grass._lawns[s].size() > some.size():
			some = grass._lawns[s]
	var tile: Vector2i = some.keys()[some.size() / 2]
	grass.focus = Vector3(tile.x * Grass.TILE, 0, tile.y * Grass.TILE)
	for round_ in 3:
		for level: int in [1, 3, 2]:
			GameState.g_grass = level
			grass._t = 0.0
			grass._process(0.01)
	for i in 2000:
		grass._process(0.2)
		if grass.settled():
			break
		await get_tree().process_frame
	await get_tree().process_frame
	var there := grass.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()
	var known := grass._tiles.values().filter(func(n: Variant) -> bool: return n is Node).size()
	check(known > 0 and there == known, "every tile of grass is planted once: %d tiles, %d meshes" % [known, there])
	GameState.g_grass = was


# ---------------------------------------------------------------- trains

func _trains() -> void:
	if railway.crossings.is_empty():
		return
	for way: int in [1, -1]:
		# From so far that it starts before the line does.
		var x: Dictionary = railway.crossings[0 if way > 0 else -1]
		traffic.focus = x.at
		var from: float = (x.s if way > 0 else railway.cum[-1] - x.s) / 15.6 + 10.0
		railway.send(railway.crossings.find(x), "freight", from, way, 77)
		railway._run(0.1)
		check(railway.trains.size() == 1, "a train that is yet to come on to the line is not lost")
		var early: Node3D = railway.trains[0].cars[-1][0]
		check(not early.visible and early.position.y < -100.0, "its last car waits out of sight")
		var closed := false
		var t := 0.0
		while not railway.trains.is_empty() and t < 900.0:
			railway._run(0.1)
			t += 0.1
			if absf(t - from) < 0.2:
				closed = x.up == 0.0
		check(closed, "the gates are down when it comes")
		check(t < 900.0, "it leaves in the end")
		for i in 100:
			railway._run(0.1)
		check(x.up == 1.0 and not x.closed and x.idle, "and the gates are up after it")


# ---------------------------------------------------------------- crashes

func _cleared() -> void:
	var c := Crashes.new()
	c.traffic = traffic
	c.signals = signals
	c.by_chance = false
	var l := _long_lane()
	var car := traffic.beacon_car(l.id, l.pts[-1], 10.0)
	check(car in traffic.beacons, "a police car on its way has everybody make room")
	var e := {"site": signals.sites[0], "police": car, "wrecks": [], "people": [], "bits": [], "closed": [], "flashed": false}
	c.events.append(e)
	c._close(e)
	check(car not in traffic.beacons and not car.beacon, "and nobody once the crash is cleared")
	traffic.clear()
	c.free()


func _long_lane() -> Traffic.Lane:
	for i in world.net.lanes.size():
		if traffic.lane(i).length > 150.0 and not traffic.lane(i).next.is_empty():
			return traffic.lane(i)
	return null


# ---------------------------------------------------------------- traffic

## Drivers with a stop sign see what a player drives along the street they come to.
func _gives_way() -> void:
	var tried := 0
	var seen := 0
	var early := 0
	var gone := 0
	for i in world.net.lanes.size():
		if tried >= 30:
			break
		var l := traffic.lane(i)
		if not l.stops or l.site != null or l.next.is_empty():
			continue
		for id: int in traffic._into[l.to]:
			var o := traffic.lane(id)
			var w: Dictionary = l.next[0]
			if o.edge == l.edge or o.stops or o.site != null or o.length < 90.0:
				continue
			var through: Array = o.next.filter(func(x: Dictionary) -> bool: return x.mv == "T")
			if through.is_empty() or not traffic._cross(w, through[0]):
				continue
			var c := Traffic.Car.new()
			c.pos = l.pts[-1]
			c.dir = (l.pts[-1] - l.pts[-2]).normalized()
			var h := (o.pts[-1] - o.pts[-2]).normalized()
			tried += 1
			for q: Array in [[-25.0, h], [-85.0, h], [45.0, h]]:
				traffic.driven.assign([o.pts[-1] + h * float(q[0]), h * 12.0, h * 6.0])
				var waits := traffic._player_comes(c, l, w)
				if q[0] == -25.0:
					seen += int(waits)
				elif q[0] == -85.0:
					early += int(waits)
				else:
					gone += int(waits)
			break
	traffic.driven.clear()
	check(tried > 10 and seen == tried, "drivers at a stop sign wait for a player who comes: %d of %d" % [seen, tried])
	check(early == 0 and gone == 0, "but not for one far off or already past: %d, %d" % [early, gone])


## A player who is late out of a junction is let out of it, by those with a green arrow too. One who waits at the line,
## or is well past, holds nobody up.
func _still_inside() -> void:
	var tried := 0
	var held := 0
	var early := 0
	for s: SignalSite in signals.sites.slice(0, 40):
		for a: Dictionary in s.approaches:
			for x: Dictionary in a.lanes:
				var l := traffic.lane(int(x.id))
				for w: Dictionary in l.next:
					if w.mv != "L":
						continue
					# Straight at it, from the leg across.
					var h := (l.pts[-1] - l.pts[-2]).normalized()
					var mid: Vector3 = w.pts[w.pts.size() / 2]
					var c := Traffic.Car.new()
					c.pos = l.pts[-1] - h * 3.0
					c.dir = h
					tried += 1
					traffic.driven.assign([mid + h * 3.0, -h * 6.0, -h * 6.0])
					held += int(traffic._blocked(c, w, true))
					traffic.driven.assign([mid + h * 45.0, -h * 6.0, -h * 6.0])
					early += int(traffic._blocked(c, w, true))
	traffic.driven.clear()
	check(tried > 50 and held > tried * 0.95 and early == 0, "a player still in a junction is let out: %d of %d, and %d held up too early" % [held, tried, early])


## A signal knows that a player waits there: every lane's detector at the line sees what they sit in, and only that lane's.
func _seen_by_loops() -> void:
	var tried := 0
	var seen := 0
	var beside := 0
	for s: SignalSite in signals.sites.slice(0, 40):
		for q in s.ctl.detectors:
			var l := traffic.lane(q.lane)
			if float(q.at) < -12.0 or l.pts.size() < 2 or not l.cars.is_empty():
				continue
			var h := (l.pts[-1] - l.pts[-2]).normalized()
			tried += 1
			traffic.wheels.assign([l.pts[-1] - h * 4.5, h * 3.6])
			seen += int(traffic._player_over(s, l, l.length + q.at, q.len))
			traffic.wheels[0] += h.cross(Vector3.UP) * 3.3
			beside += int(traffic._player_over(s, l, l.length + q.at, q.len))
	traffic.wheels.clear()
	check(tried > 50 and seen == tried and beside == 0, "detectors see a player who waits: %d of %d, and %d from the next lane" % [seen, tried, beside])


## A whole block is closed past a busy signal: drivers turn off, and nobody stands there for ever.
func _closed_block() -> void:
	var l: Traffic.Lane = null
	for s: SignalSite in signals.sites:
		for a: Dictionary in s.approaches:
			var ids: Array = a.lanes.map(func(x: Dictionary) -> int: return int(x.id))
			var only := ids.filter(func(i: int) -> bool: return traffic.lane(i).next.size() == 1 and traffic.lane(i).next[0].mv == "T")
			if l == null and not only.is_empty() and ids.size() > 2 and traffic.lane(only[0]).length > 100.0 and world.net.edges[traffic.lane(only[0]).edge].cls == "main":
				l = traffic.lane(only[0])
	var to := traffic.lane(l.next[0].to)
	for i: int in world.net.lanes.size():
		if int(world.net.lanes[i].e) == to.edge and int(world.net.lanes[i].dir) == int(world.net.lanes[to.id].dir):
			traffic.closed[i] = 16.0
	check(traffic.barred(to.id), "a closed block is seen to be closed")
	signals.focus = l.site.at
	signals.refresh()
	traffic.focus = l.site.at
	traffic.hour = 17.0
	traffic.populate()
	var went_in := 0
	var came := {}
	var row: Array = l.ap.lanes.map(func(x: Dictionary) -> int: return int(x.id))
	var worst := 0.0
	for i in 240 * 60:
		if i % 2 == 0:
			signals._process(Traffic.STEP * 2.0)
		traffic._step()
		if i % 60 == 0 and i > 60 * 60:
			went_in = maxi(went_in, to.cars.filter(func(c: Traffic.Car) -> bool: return c.s < 16.0).size())
			for id: int in row:
				for c in traffic.lane(id).cars:
					came[c.uid] = true
					worst = maxf(worst, c.stopped)
	print("  past a closed block: %d cars came, and the longest wait is %.0f s" % [came.size(), worst])
	check(came.size() > 15, "cars come up to a closed block: %d" % came.size())
	check(went_in == 0, "nobody drives into a closed block: %d" % went_in)
	check(worst < 200.0, "and nobody waits for ever to: %.0f s" % worst)
	traffic.closed.clear()


## What an officer says to a bus goes before the signal.
func _by_hand() -> void:
	var s: SignalSite = signals.sites[42]
	var o := Officer.at(traffic, s)
	o.start()
	var bus := CityBus.make("forty", 1)
	bus.set_physics_process(false)
	add_child(bus)
	for q: Array in [[Officer.GO, "R", 0], [Officer.STOP, "G", 20], ["", "R", 20], ["", "G", 0]]:
		var w := BusWatch.new()
		w.bus = bus
		w.traffic = traffic
		w.lane = traffic.lane(int(s.approaches[0].lanes[0].id))
		var lost := [0]
		w.wrong.connect(func(n: int, _text: String) -> void: lost[0] += n)
		o.says[0] = q[0]
		w.left = 0.5
		w._line()
		w._showed = q[1]
		w.left = -1.0
		w._line()
		check(lost[0] == q[2], "told \"%s\" at a %s light: %d points" % [q[0], q[1], lost[0]])
	o.stop()
	bus.free()


## Two minutes at each of three busy signals, each at another frame rate.
func _flow() -> void:
	traffic.hour = 17.0
	for q: Array in [[24.0, 5], [60.0, 42], [144.0, 190]]:
		var fps: float = q[0]
		var s: SignalSite = signals.sites[int(q[1]) % signals.sites.size()]
		signals.focus = s.at
		signals.refresh()
		traffic.focus = s.at
		traffic.populate()
		var all := traffic.cars.size()
		var inside := 0
		var jumps := 0
		var slow := 0.0
		var went := {}
		var t := 0.0
		var took := Time.get_ticks_usec()
		while t < 60.0:
			signals._process(1.0 / fps)
			traffic._process(1.0 / fps)
			t += 1.0 / fps
		took = Time.get_ticks_usec() - took
		for i in 15 * 60:
			if i % 2 == 0:
				signals._process(Traffic.STEP * 2.0)
			traffic._step()
			for c in traffic.cars:
				if c.old_pos.distance_to(c.pos) > 25.0 * Traffic.STEP + 0.3:
					jumps += 1
				if c.v > 3.0:
					went[c.uid] = true
			inside += _overlaps()
			if i % 15 == 0:
				slow += traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.stopped > 150.0).size()
		print("  %s at %d frames a second: %d cars, %.2f ms a frame, %d moving in a minute" % [s.d.name, fps, all, took / 1000.0 / (60.0 * fps), went.size()])
		check(all > 40, "the streets are busy: %d cars" % all)
		check(jumps == 0, "nobody jumps at %d frames a second: %d" % [fps, jumps])
		# A tail brushed on the way into a turn lane is let go: standing in one another is not.
		check(inside < 40, "nobody drives through another at %d frames a second: %d" % [fps, inside])
		check(went.size() > all / 2, "traffic moves at %d frames a second: %d of %d" % [fps, went.size(), all])
		check(slow < 30.0, "nobody stands for ever at %d frames a second: %d" % [fps, slow])


## Pairs of cars in the same place now.
func _overlaps() -> int:
	var n := 0
	for i in traffic.cars.size():
		var a := traffic.cars[i]
		for j in i:
			var b := traffic.cars[j]
			if a.pos.distance_squared_to(b.pos) < 100.0 and absf(a.pos.y - b.pos.y) < 2.0:
				var d := b.pos - a.pos
				if absf(d.dot(a.dir)) < (a.length + b.length) * 0.5 - 0.6 and absf(d.dot(Vector3(-a.dir.z, 0, a.dir.x))) < 1.4 and a.dir.dot(b.dir) > 0.9:
					n += 1
	return n
