extends Node
## A truck that is set down before a moving car, in the whole city, without a window: along a street from behind, across a
## junction from the side, and before one that comes the other way over its corner. Nobody drives into it, whoever is far
## enough off or in another lane stays, and nobody goes before the eyes of somebody else if it can be helped.
##   godot --headless --path game res://scenes/set_down_test.tscn -- --test

const TOUCH := 0.15                 # metres that count as standing in each other: the boxes are a little larger than the cars

var bad := 0
var n := 0
var game: Game
var t: Traffic


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	Saves.away = {}
	GameState.trade = "sweep"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game and game.ready_:
		await game.begin("practice")
		game.player.frozen = false
		t = game.main.traffic
		GameState.traffic_density = 0.0
		await _along_a_street()
		await _over_junctions()
		await _others()
	Saves.away = null
	print("set down: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


## Streets near here with room for it, the longest first.
func _lanes() -> Array:
	var out := t._near.map(func(e: Array) -> Traffic.Lane: return t.lane(e[0]))
	out = out.filter(func(l: Traffic.Lane) -> bool: return l.length > 70.0 and l.rail.is_empty() and not l.next.is_empty() and not t.bus_lanes.has(l.id))
	out.sort_custom(func(a: Traffic.Lane, b: Traffic.Lane) -> bool: return a.length > b.length)
	return out


func _empty() -> void:
	for c: Traffic.Car in t.cars.duplicate():
		t.pull(c)


## Sets the truck down and watches the car for some seconds: how deep it was in the truck at the worst, in metres.
func _watch(c: Traffic.Car, at: Vector3, way: Vector3, secs := 7.0) -> float:
	at.y = game.main.world.ground(at, at.y, at.y + 2.0)
	game.truck.put(at, way)
	var deep := 0.0
	var end := t._steps + int(secs / Traffic.STEP)
	while t._steps < end and c in t.cars:
		await get_tree().process_frame
		deep = maxf(deep, _in(c))
	return deep


func _in(c: Traffic.Car) -> float:
	var f := -game.truck.global_basis.z
	var side := game.truck.global_basis.x
	var out := INF
	var d := c.pos - game.truck.global_position
	var own := Vector3(-c.dir.z, 0, c.dir.x)
	for a: Vector3 in [f, side, c.dir, own]:
		var reach := absf(a.dot(f)) * game.truck.half_long() + absf(a.dot(side)) * game.truck.half_wide() + absf(a.dot(c.dir)) * c.length / 2.0 + absf(a.dot(own)) * 0.9
		out = minf(out, reach - absf(d.dot(a)))
	return maxf(0.0, out)


func _along_a_street() -> void:
	var l: Traffic.Lane = _lanes()[0]
	for far: float in [2.0, 6.0, 10.0, 15.0, 22.0, 45.0]:
		_empty()
		var c := t.add_car(l.id, 12.0, -1, 12.0)
		var p := Traffic.along(l.pts, l.cum, 12.0 + far + game.truck.half_long())
		var deep := await _watch(c, p[0], (p[1] * Vector3(1, 0, 1)).normalized())
		ok(deep < TOUCH, "%.0f m before a car behind it nobody runs into it: %.2f m" % [far, deep])
		ok(c in t.cars or far < 30.0, "one that can stop stays: %.0f m" % far)
	# In the next lane, and well behind it.
	_empty()
	var s := l.length * 0.5
	var q := Traffic.along(l.pts, l.cum, s)
	var c2 := t.add_car(l.id, s, -1, 10.0)
	game.truck.put(q[0] + (q[1] as Vector3).cross(Vector3.UP) * 6.0, q[1])
	ok(c2 in t.cars and c2.v > 9.0, "who drives past beside it is let be")


## Across the way of a car that is in a junction, or about to be: straight on, to the left and to the right.
func _over_junctions() -> void:
	var tried := {}
	for l: Traffic.Lane in _lanes():
		for k in l.next.size():
			var w: Dictionary = l.next[k]
			if tried.get(w.mv, 0) >= 3 or float(w.length) < 8.0:
				continue
			tried[w.mv] = tried.get(w.mv, 0) + 1
			# From its nose to the side of the truck. Nobody could stop within the first few.
			for far: float in [1.5, 3.0, 5.0, 8.0, 14.0]:
				if far + 2.0 > float(w.length):
					continue
				_empty()
				var c := t.add_car(l.id, l.length - 0.3, k, 10.8)
				c.goes = true
				var p := Traffic.along(w.pts, w.cum, far + game.truck.half_wide())
				# Square across it.
				var deep := await _watch(c, p[0], (p[1] as Vector3).cross(Vector3.UP).normalized(), 4.0)
				ok(deep < TOUCH, "%s, %.1f m before a car: %.2f m in the truck, %s" % [w.mv, far, deep, "still there" if c in t.cars else "gone"])
	ok(tried.size() >= 2, "ways that go straight and turn: %s" % tried)
	print("    ways over a junction: %s" % tried)


## Others who play look on: who isn't there yet slows down before their eyes, and does not vanish. What another player's
## computer drives is left alone.
func _others() -> void:
	var l: Traffic.Lane = _lanes()[0]
	var a := Traffic.along(l.pts, l.cum, 20.0)
	_empty()
	var c := t.add_car(l.id, 20.0, -1, 13.0)
	t.foci.put(7, (a[0] as Vector3) - (a[1] as Vector3) * 15.0, a[1])
	var p := Traffic.along(l.pts, l.cum, 20.0 + 12.0 + game.truck.half_long())
	var deep := await _watch(c, p[0], (p[1] * Vector3(1, 0, 1)).normalized(), 5.0)
	ok(c in t.cars, "a car in somebody else's view does not vanish")
	ok(deep < TOUCH, "and stops in time all the same: %.2f m" % deep)
	t.foci.keep([])
	_empty()
	var d := t.add_car(l.id, 20.0, -1, 13.0)
	t.led = true
	t.make_room(p[0], p[1])
	ok(d in t.cars and d.v == 13.0, "a car another player's computer drives is left alone")
	t.led = false
