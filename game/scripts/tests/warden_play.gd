class_name WardenPlay
extends RefCounted
## The city's own parking officer, at work while the player does something else: they come from out of sight, walk the block,
## leave tickets on the cars that have earned one and on no other, and are gone again, with the map's cars back as they were.

var t: Node
var game: Game
var p: Player
var w: CurbWarden


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	w = game.enforcement.warden


func call_() -> void:
	game.signals.set_clock(10.0 * 3600.0)
	game.main.sky.weather = SkyDome.CLEAR
	var rules := game.enforcement.rules
	var came := 0
	var tried := 0
	var deal := CurbDeal.make(game.main.world, RandomNumberGenerator.new())
	var l: Array = deal.places("meters", 600.0)
	# A city with few meters has streets with a time limit.
	l.append_array(deal.places("limit", 600.0).filter(func(k: Vector2i) -> bool: return k not in l))
	for k: Vector2i in l:
		if came == 2 or tried == 12:
			break
		tried += 1
		var e: Dictionary = game.main.world.net.edges[k.x]
		var c := rules.curb(k, 2.0)
		var at := CurbRules.at(e, k, 2.0, c.x + 1.0, c.y + 0.1)
		p.global_position = at
		p.velocity = Vector3.ZERO
		if not await _until(func() -> bool: return game.main.world.near_square(game.main.world.key_at(at)) != null and game.main.world.near_square(game.main.world.key_at(w._spot(k, float(e.len) - 5.0, 1.5))) != null, 20.0):
			continue
		await t.frames(20)
		w._rng.seed = 5
		# With something to write up, or there is nothing to see.
		for i in 12:
			if not w.set_out(k) or not w._bad.is_empty():
				break
			w.street.drop(CurbWarden.KEY)
		if w.street.beats.has(CurbWarden.KEY):
			came += 1
			t.ok(not w._bad.is_empty(), "somebody has earned a ticket")
			await _follow(k, came)
	t.ok(came == 2, "two blocks have been walked, of %d tried" % tried)
	# It costs nothing to speak of while nobody is out.
	var from := Time.get_ticks_usec()
	for i in 1000:
		w.wait = 100.0
		w._process(0.016)
	print("  nobody out: %.4f ms a frame" % ((Time.get_ticks_usec() - from) / 1e6))
	from = Time.get_ticks_usec()
	var n := 0
	for i in 10:
		n += int(w.set_out())
		w.street.drop(CurbWarden.KEY)
	print("  looking for a block: %.2f ms, %d of 10 found one" % [(Time.get_ticks_usec() - from) / 10000.0, n])


func _follow(k: Vector2i, n: int) -> void:
	var name_: String = game.main.world.net.edges[k.x].name
	var beat: Dictionary = w.street.beats[CurbWarden.KEY]
	var all := CurbWarden.takes(beat.man.plan)
	var stops: Array = beat.man.plan.filter(func(q: Array) -> bool: return q[3] != "")
	print("  %s: %d cars, %d to write up, %.0f s" % [name_, beat.cars.size(), w._bad.size(), all])
	t.ok(CurbStreet.fits(beat, game.main.world), "%s: another player can be told of it" % name_)
	t.ok(stops.size() == beat.cars.size() and all < 1200.0, "%s: every car is looked at" % name_)
	await t.frames(3)
	t.ok(w.who != null and w.who.global_position.distance_to(p.global_position) > 40.0, "%s: they come from down the street" % name_)
	var start := game.signals.clock
	var seen := {}
	var most := 0.0
	var written := {}
	var shot := false
	for i in 400:
		var u := float(i) / 399.0 * (all + 3.0)
		game.signals.clock = fposmod(start + u, 86400.0)
		var was: Vector3 = w.who.global_position if w.who else Vector3.ZERO
		await t.frames(1)
		if not w.street.beats.has(CurbWarden.KEY):
			t.ok(false, "%s: they leave before they are through" % name_)
			return
		most = maxf(most, was.distance_to(w.who.global_position))
		var q := CurbWarden.place(beat.man.plan, u)
		if q[2] != "":
			seen[q[2]] = true
		for c: Array in w.street.beats[CurbWarden.KEY].cars:
			if int(c[CurbStreet.FLAGS]) & CurbStreet.TICKET and not written.has(c[CurbStreet.ID]):
				written[c[CurbStreet.ID]] = true
				t.ok(q[2] == c[CurbStreet.ID] or absf(q[0] - _s(beat, c[CurbStreet.ID])) < 4.0, "%s: a ticket comes from where they stand" % name_)
		if not shot and q[2] != "" and w._bad.has(q[2]) and q[3] > 5.0:
			shot = true
			await _view("warden_%d" % n, k, q[0])
	t.ok(seen.size() == stops.size(), "%s: they stop at %d of %d" % [name_, seen.size(), stops.size()])
	var bad := w._bad.keys()
	bad.sort()
	var have := written.keys()
	have.sort()
	t.ok(have == bad, "%s: a ticket for %s, and %s had earned one" % [name_, have, bad])
	t.ok(most < 8.0, "%s: they walk, and don't jump: %.1f m at most" % [name_, most])
	w._says()
	# Nobody takes their leave in plain sight; out of it they are gone and the block is the map's again.
	p.global_position += Vector3(0, 2.0, 0)
	var far := w.who.global_position + (p.global_position - w.who.global_position).normalized() * 100.0
	far.y = game.main.world.ground(far, far.y, far.y + 3.0) + 0.1
	p.global_position = far
	await t.frames(4)
	t.ok(w.street.beats.is_empty() and w.street._away.is_empty(), "%s: they are gone, and the map's cars are back" % name_)
	await t.frames(3)
	t.ok(w.who == null, "%s: and nobody stands there" % name_)


func _until(f: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if f.call():
			return true
		await t.frames(1)
	return false


func _s(beat: Dictionary, id: String) -> float:
	for q: Array in beat.man.plan:
		if q[3] == id:
			return q[0]
	return -1e6


func _view(name_: String, k: Vector2i, s: float) -> void:
	var cam := Camera3D.new()
	cam.attributes = p.cam.attributes
	cam.near = 0.05
	cam.far = p.cam.far
	game.add_child(cam)
	cam.fov = 55.0
	var to := w._spot(k, s, 0.0) + Vector3(0, 1.1, 0)
	cam.look_at_from_position(w._spot(k, s + 5.0, 2.2) + Vector3(0, 1.8, 0), to)
	cam.current = true
	await t.pic(name_)
	p.cam.current = true
	cam.queue_free()
