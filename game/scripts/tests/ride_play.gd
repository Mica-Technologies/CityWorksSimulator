class_name RidePlay
extends RefCounted
## A call done by bicycle: the bag packed at the shop, out of the rack, along a bicycle lane to the line of a signal
## that sees the rider, a load switch changed out of the bag, and home again. Run with --auto=ride.

var t: Node
var game: Game
var p: Player
var bike: WorkBike


func _init(test: Node) -> void:
	t = test
	game = test.game
	p = game.player
	bike = game.bikes.bike


func call_() -> void:
	await game.go_to_base()
	await t.frames(60)
	t.ok(not bike.stowed and not game.bikes.racks.is_empty(), "there is a bicycle in a rack at the shop")
	if bike.stowed:
		return
	var home := bike.global_position
	await _beside()
	await t.look(bike.use, "the bicycle")
	await t.pic("ride_rack")
	bike.use.second.call()
	await t.frames(4)
	t.ok(game.windows.open_ == "bag", "the supply bag opens")
	BikeBag.usual("signal")
	game.windows.show_("bag")
	await t.pic("ride_bag")
	game.windows.close()
	t.ok(BikeBag.has("load_switch"), "a load switch is in it")
	# A call it is good for, at a signal with a bicycle lane.
	var way := _way()
	t.ok(not way.is_empty(), "there is a signal with a bicycle lane to it")
	if way.is_empty():
		return
	var s: SignalSite = way[0]
	var track: Cyclists.Track = way[1]
	game.jobs.take(game.jobs.make("ls_open", s))
	t.ok(game.bikes.says(game.jobs.active) == "Fine by bike", "the call says the bike will do")
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await t.pic("ride_call")
	game.windows.close()
	await t.act(bike.use, "the bicycle")
	t.ok(p.bike == bike, "the player gets on")
	if p.bike == null:
		return
	await t.pic("ride_on")
	# Out of the rack and into the lot.
	var out := home - bike.global_basis.z * 9.0
	await _to([out], 1.5, 12.0)
	t.ok(bike.global_position.distance_to(home) > 4.0 and p.bike == bike, "it rides out of the rack: %.1f m" % bike.global_position.distance_to(home))
	await t.pic("ride_lot")
	var truck := game.truck.global_position
	await game.arrive(s, true)
	t.ok(game.truck.global_position.distance_to(truck) < 1.0, "the truck stays at the shop")
	t.ok(bike.global_position.distance_to(p.global_position) < 4.0, "and the bike comes along")
	# To the cabinet, and the job out of the bag.
	var c: Cabinet3D = t.cab(s)
	var side := c.global_position - c.global_basis.z * 3.2 + c.global_basis.x * 1.8
	side.y = game.main.world.ground(side, side.y, side.y + 1.5)
	bike.put(side, c.global_basis.x)
	if p.bike == null:
		bike.get_on(p)
	await t.frames(5)
	await t.key(KEY_E)
	await t.frames(10)
	t.ok(p.bike == null and p.collision_layer == 4, "the player gets off")
	await _beside()
	await t.look(bike.use, "the parked bicycle")
	await t.pic("ride_parked")
	await t.open_up(s)
	await t.act(t.find(c, "monitor"), "monitor")
	await t.frames(40)
	p.step_back()
	await t.frames(40)
	var i: int = game.jobs.active.info.phase
	await t.hold(t.find(c, "load switch %d" % i), "load switch")
	t.ok(not s.cab.ls[i].in, "the old load switch comes out")
	var n := BikeBag.items.find_custom(func(q: Dictionary) -> bool: return q.type == "load_switch" and q.new)
	t.ok(n >= 0 and BikeBag.take(n), "a new one comes out of the bag")
	await t.hold(t.find(c, "load switch %d" % i), "empty socket")
	t.ok(s.cab.ls[i].in and s.cab.ls[i].bad.is_empty(), "and goes in")
	await t.press(t.find(c, "malfunction"), 24, 118, "Press RESET")
	await t.fast(20)
	await t.shut(s)
	await t.finish("ls_open")
	game.windows.close()
	# Home.
	await _beside()
	await t.act(bike.use, "the bicycle")
	t.ok(p.bike == bike and Kit.carried.is_empty(), "on again, with the old part in the bag")
	# Up the bicycle lane to the line, now that the signal works: one in flash looks for nobody.
	game.main.traffic.riders.clear()
	var pts := track.pts
	var cum := PackedFloat32Array([0.0])
	for k in range(1, pts.size()):
		cum.append(cum[-1] + pts[k].distance_to(pts[k - 1]))
	var long := cum[-1]
	var from := maxf(0.5, long - 45.0)
	var a := Traffic.along(pts, cum, from)
	bike.put(a[0], a[1])
	if p.bike == null:
		bike.get_on(p)
	await t.frames(5)
	var line := []
	var at := from + 5.0
	while at < long - 1.6:
		line.append(Traffic.along(pts, cum, at)[0])
		at += 4.0
	line.append(Traffic.along(pts, cum, long - 1.4)[0])
	var ph := int(track.ap.phase)
	await _to(line.slice(0, maxi(1, line.size() - 3)), 2.5, 30.0)
	await t.pic("ride_lane")
	await _to(line.slice(maxi(1, line.size() - 3)), 1.2, 20.0, true)
	t.ok(p.bike == bike, "nobody falls off on the way")
	# Cars call for the same green, so only what the bicycle asks for counts.
	s.ctl.bike_call[ph] = 0
	var seen := false
	for k in 240:
		await t.get_tree().physics_frame
		seen = seen or (s.ctl.bike_call[ph] == 1 if track.ap.get("detectSymbol", false) else s.ctl.call[ph] == 1)
	t.ok(seen, "the signal sees the bicycle at the line and gives it the longer green, %.1f m from it" % bike.global_position.distance_to(pts[-1]))
	await _speed_shows()
	await t.pic("ride_line")
	await game.go_to_base(true)
	await t.frames(30)
	t.ok(bike.global_position.distance_to(home) < 80.0 and game.truck.global_position.distance_to(truck) < 1.0, "and home to the shop, where the truck still is")
	await t.pic("ride_home")


## A signal with a cabinet to open, and the bicycle lane that leads up to it.
func _way() -> Array:
	var riders: Cyclists = game.main.traffic.riders
	for symbol: bool in [true, false]:
		for s in game.signals.corners:
			if s.d.style == "post" or not Jobs.suits("ls_open", s):
				continue
			for leg: Dictionary in game.main.traffic.net.nodes[int(s.d.node)].legs:
				var k: Cyclists.Track = riders.track(int(leg.e) * 2 + 1 - int(leg.end))
				if k and k.kind != "" and k.site == s and k.cross < 0 and not k.ap.is_empty() and (k.ap.get("detectSymbol", false) or not symbol):
					return [s, k]
	return []


## The speed stands clear of the keys in a small window, and with larger words.
func _speed_shows() -> void:
	var win: Window = t.get_window()
	var was := win.size
	for how: Array in [[Vector2i(1600, 900), 1.0], [Vector2i(1280, 720), 1.0], [Vector2i(1280, 720), 1.4]]:
		win.size = how[0]
		win.content_scale_factor = how[1]
		await t.frames(20)
		var a: Rect2 = game.hud._speed.get_global_rect()
		var b: Rect2 = game.hud._keys.get_global_rect()
		t.ok(not a.intersects(b) and t.get_viewport().get_visible_rect().encloses(a), "the speed is clear of the keys at %s, words x %.1f: %s, %s" % [how[0], how[1], a, b])
		await t.pic("ride_speed_%d_%d" % [how[0].x, roundi(how[1] * 10)])
	win.content_scale_factor = GameState.ui_scale
	win.size = was
	await t.frames(10)


func _beside() -> void:
	p.global_position = bike.beside()
	p.velocity = Vector3.ZERO
	await t.frames(10)


## Rides through these places with the keys, and stops at the last one if asked to.
func _to(places: Array, near: float, seconds: float, stop := false) -> void:
	var left := seconds
	for i in places.size():
		var goal: Vector3 = places[i]
		while left > 0.0 and p.bike == bike:
			await t.get_tree().physics_frame
			left -= 1.0 / Engine.physics_ticks_per_second
			var to := (goal - bike.global_position) * Vector3(1, 0, 1)
			var f := -bike.global_basis.z
			var last := i == places.size() - 1
			if to.length() < near or last and to.dot(f) < 0.0:
				break
			var off := f.signed_angle_to(to.normalized(), Vector3.UP)
			var want := minf(5.0, 0.8 + to.length() * 0.45) if last and stop else 5.0
			_press("left", clampf(off * 2.5, 0.0, 1.0))
			_press("right", clampf(-off * 2.5, 0.0, 1.0))
			_press("forward", 1.0 if bike.speed < want else 0.0)
			_press("back", 1.0 if bike.speed > want + 0.8 else 0.0)
	for k: String in ["left", "right", "forward", "back"]:
		Input.action_release(k)
	Input.action_press("jump")
	while p.bike == bike and bike.speed > 0.05:
		await t.get_tree().physics_frame
	Input.action_release("jump")


func _press(k: String, how: float) -> void:
	if how > 0.02:
		Input.action_press(k, how)
	else:
		Input.action_release(k)
