class_name Game
extends Node3D
## Ties the player, the truck, the calls and the windows to the map.

var main: Node3D
var signals: Signals
var player := Player.new()
var truck := Truck.new()
var jobs := Jobs.new()
var hud := Hud.new()
var windows := Windows.new()
var peds := Pedestrians.new()
var crashes := Crashes.new()
var coach := Coach.new()
var projects := Projects.new()
var storms := Storms.new()
var career := Career.new()
var fire := FireRuns.new()
var watch := AlarmWatch.new()
var alarm := FireTrade.new()
var fire_coach := FireCoach.new()
var trade := "signal"               # the work of this game: "signal" or "fire"
## What the tablet and the job card show: the calls, the days and the walk-through of the trade in hand.
var work: Node:
	get: return alarm if trade == "fire" else jobs
var desk: Node:
	get: return alarm if trade == "fire" else career
var helper: Node:
	get: return fire_coach if trade == "fire" else coach
var started := false
var ready_ := false
var _moving := false
var _call_t := 60.0
var _orbit := 0.0
var _show: SignalSite
var _weather_t := 900.0
static var signal_parts := {}


func _ready() -> void:
	main = get_parent()
	signals = main.signals
	GameState.player = player
	truck.traffic = main.traffic
	truck.world = main.world
	peds.signals = signals
	peds.world = main.world
	peds.traffic = main.traffic
	crashes.traffic = main.traffic
	crashes.signals = signals
	crashes.world = main.world
	crashes.jobs = jobs
	crashes.peds = peds
	main.railway.game = self
	fire.game = self
	add_child(fire)
	fire.setup(main.traffic, signals)
	hud.game = self
	windows.game = self
	add_child(player)
	add_child(truck)
	add_child(jobs)
	add_child(peds)
	add_child(crashes)
	coach.game = self
	add_child(coach)
	add_child(hud)
	add_child(windows)
	# Over everything, the menus as well, so that a change of settings shows at once.
	var over := CanvasLayer.new()
	over.layer = 60
	add_child(over)
	over.add_child(PerfOverlay.new())
	jobs.setup(signals)
	add_child(projects)
	projects.setup(self)
	projects.changed.connect(windows.studied)
	add_child(career)
	career.setup(self)
	jobs.shop = career.pack
	add_child(storms)
	storms.setup(self)
	storms.changed.connect(windows.stormed)
	storms.finished.connect(windows.weathered)
	GameState.stop_sign.connect(storms.sign_)
	GameState.plug_in.connect(storms.plug)
	add_child(watch)
	watch.setup(self)
	alarm.game = self
	add_child(alarm)
	alarm.setup(self)
	fire_coach.game = self
	add_child(fire_coach)
	if signal_parts.is_empty():
		signal_parts = Kit.PARTS
	Kit.PARTS = signal_parts
	Kit.sorts = []
	Kit.reset()
	GameState.remake.connect(func(s: SignalSite) -> void: signals.rebuild.call_deferred(s))
	player.frozen = true
	player.process_mode = Node.PROCESS_MODE_DISABLED
	hud.visible = false


## The front page, over a slow turn about a downtown signal.
func title() -> void:
	var list := signals.sites.filter(func(s: SignalSite) -> bool: return s.d.district == "downtown" and s.d.style != "span")
	_show = list[randi() % list.size()] if not list.is_empty() else signals.sites[0]
	await settle(_show.at)
	main.traffic.populate()
	ready_ = true
	windows.show_("title")


## Waits until the map around a place is there to stand on.
func settle(at: Vector3) -> void:
	main.focus_on(at)
	main.world.refresh()
	var t := Time.get_ticks_msec()
	while not main.world.settled(1) and Time.get_ticks_msec() - t < 20000:
		await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	for i in 40:
		signals.refresh()
	signals.finish()


## A guided lesson: a practice call of the right kind at a signal that suits it.
func lesson(id: String) -> void:
	if FireCoach.LESSONS.has(id):
		await _fire_lesson(id)
		return
	var kind: String = Coach.LESSONS[id][2]
	var list := signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s) and s.d.cabinet.kind == "nema_p" and s.cab.unit_kind == "shelf" and s.d.style not in ["span", "post"] and s.d.district in ["urban", "suburban", "downtown"])
	if list.is_empty():
		list = signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s))
	var s: SignalSite = list[0 if GameState.automated else randi() % list.size()]
	if not started:
		await begin("practice", s)
	else:
		windows.close()
		jobs.practice = true
		jobs.give_up()
		await arrive(s, false)
	Kit.reset()
	jobs.take(jobs.make(kind, s))
	await get_tree().process_frame
	coach.lesson = id
	coach.turn(true)
	windows.close()


func _fire_lesson(id: String) -> void:
	if not started:
		await _begin_fire("practice")
	else:
		windows.close()
		alarm.practice = true
		alarm.give_up()
		await visit(alarm.places(FireCoach.LESSONS[id][2])[0], false)
	Kit.reset()
	alarm.take(alarm.make(FireCoach.LESSONS[id][2]))
	await get_tree().process_frame
	fire_coach.lesson = id
	fire_coach.turn(true)
	windows.close()


## The life safety trade: its own van, parts and career, in the same city. The signal trade's shop is shut
## meanwhile, and its signals run on.
func _begin_fire(how: String) -> void:
	windows.close()
	windows.open_ = "wait"
	trade = "fire"
	jobs.practice = true
	jobs.open.clear()
	# The signals out in the street still look up the names of their own parts.
	Kit.PARTS = signal_parts.merged(FireKit.PARTS)
	Kit.sorts = FireKit.PARTS.keys()
	Kit.reset()
	truck.be_van()
	player.life = alarm
	alarm.begin(how)
	await visit(alarm.home(), false)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	started = true
	windows._tab = "Jobs"
	windows.close()
	if not GameState.automated:
		windows.show_("tablet")


## Where a call is, for the tablet and the card: {name, at}.
func spot(j: Dictionary) -> Dictionary:
	if j.has("place"):
		return {"name": "%s, %s" % [j.place.d.name, j.place.d.address], "at": j.place.at(j.place.d.size[0] / 2.0, 0.0, j.place.d.size[1] / 2.0)}
	return {"name": j.site.d.name, "at": j.site.at}


func begin(how: String, at: SignalSite = null) -> void:
	if GameState.trade == "fire" and at == null and not main.premises.places.is_empty():
		await _begin_fire(how)
		return
	windows.close()
	windows.open_ = "wait"
	jobs.practice = how == "practice"
	if how == "continue":
		jobs.restore()
		projects.restore()
	elif how == "new":
		jobs.money = 2500.0
		jobs.done_count = 0
		jobs.stars_sum = 0
	var home := signals.sites.filter(func(s: SignalSite) -> bool: return s.d.district == "urban" and s.d.style in ["black", "galvanized"] and s.cab.used[2])
	if home.is_empty():
		home = signals.sites
	var s: SignalSite = home[0 if GameState.automated else randi() % home.size()]
	if how in ["new", "continue"]:
		if how == "continue":
			career.unpack(jobs.kept)
		career.begin(how == "new")
		s = career.district[0]
		jobs.weigh = career.wear
	else:
		jobs.weigh = Callable()
	if at:
		s = at
	await arrive(s, false)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	started = true
	jobs.fill(s.at)
	windows._tab = "Jobs"
	windows.close()
	if not GameState.automated:
		windows.show_("tablet")


## Where to park at a signal: at the approach nearest the cabinet, half over the kerb to leave room to pass,
## where nothing else stands.
func parking(s: SignalSite) -> Array:
	var c := Vector2(s.d.cabinet.p[0], s.d.cabinet.p[2])
	var best := []
	var least := 1e9
	for a: Dictionary in s.approaches:
		var h := Vector2(a.heading[0], a.heading[1])
		var r := Vector2(-h.y, h.x)
		var hi := 0.0
		for l: Dictionary in a.lanes:
			hi = maxf(hi, l.o)
		for back: float in [13.0, 16.0, 19.0, 22.0, 26.0, 30.0, 35.0, 40.0]:
			var p := Vector2(a.stop[0], a.stop[2]) + r * (hi + 1.4) - h * back
			var at := Vector3(p.x, a.stop[1], p.y)
			var cost := p.distance_to(c)
			if cost < least and _room(s, at, Vector3(h.x, 0, h.y)):
				least = cost
				best = [at, Vector3(h.x, 0, h.y)]
	if best.is_empty():
		var a: Dictionary = s.approaches[0]
		best = [Vector3(a.stop[0], a.stop[1], a.stop[2]) - Vector3(a.heading[0], 0, a.heading[1]) * 13.0, Vector3(a.heading[0], 0, a.heading[1])]
	return best


## Whether the truck can stand here: no parked car, tree or post, and no more slope than a kerb gives.
func _room(s: SignalSite, at: Vector3, h: Vector3) -> bool:
	var side := h.cross(Vector3.UP)
	var y: float = main.world.ground(at, at.y, at.y + 5.0)
	for z in range(-4, 5):
		var low := 1e9
		var high := -1e9
		for x in range(-4, 5):
			var g: float = main.world.ground(at + h * z * 0.8 + side * x * 0.3, y - 9.0, y + 5.0)
			low = minf(low, g)
			high = maxf(high, g)
		if high - low > 0.42 or absf(low - y) > 0.8:
			return false
	for q: Dictionary in s.d.poles + [s.d.cabinet]:
		var d := Vector3(q.p[0] - at.x, 0, q.p[2] - at.z)
		if absf(d.dot(h)) < 4.0 and absf(d.dot(side)) < 1.9:
			return false
	return true


## A place to leave the van at a building: on its lot, clear of parked cars.
func _lot(p: Premises.Place) -> Array:
	var ahead := Vector3(0, 0, -1) if int(p.d.get("side", -1)) < 0 else Vector3(0, 0, 1)
	var door := p.door()
	var space := get_world_3d().direct_space_state
	var spots := []
	for r: Dictionary in p.map.get("paving", []):
		if r.get("surface", "") != "asphalt":
			continue
		var x: float = r.rect[0] + 2.0
		while x <= r.rect[2] - 3.4:
			var z: float = r.rect[1] + 3.4
			while z <= r.rect[3] - 3.4:
				var far := Vector2(x - door.x, z - door.z).length()
				if far > 5.5 and far < 70.0:
					spots.append([far, Vector3(x, p.d.origin[1], z)])
				z += 1.5
			x += 1.5
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(4.4, 1.2, 6.6)
	q.shape = b
	q.collision_mask = 1
	for s: Array in spots:
		var at: Vector3 = s[1]
		at.y = main.world.ground(at, at.y, at.y + 3.0)
		# Room for the van, and for getting out on its right.
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0.9 if ahead.z < 0.0 else -0.9, 1.0, 0))
		if absf(at.y - p.d.origin[1]) < 0.4 and space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP, at + Vector3.UP * 25.0, 1)).is_empty() and space.intersect_shape(q, 1).is_empty():
			return [at, ahead]
	return [p.gate(6.0), ahead]


## Parks at a building and gets out, facing its door.
func visit(p: Premises.Place, driven: bool) -> void:
	await _travel(p.d.address, p.gate(14.0), driven, func() -> Array:
		var t := Time.get_ticks_msec()
		while not main.premises.settled() and Time.get_ticks_msec() - t < 30000:
			await get_tree().process_frame
		return _lot(p))
	var to := p.door() - player.global_position
	player.face(atan2(-to.x, -to.z))


func arrive(s: SignalSite, driven: bool) -> void:
	await _travel(s.d.name, s.at, driven, func() -> Array: return parking(s))


func _travel(name_: String, to: Vector3, driven: bool, park: Callable) -> void:
	if _moving:
		return
	_moving = true
	var cover := LoadingScreen.new()
	add_child(cover)
	cover.say(name_, 0.4)
	player.frozen = true
	if player.truck:
		truck.get_out()
		truck.speed = 0.0
	if truck.raised:
		truck.lower()
	truck.set_cones(false)
	if driven:
		var miles := player.global_position.distance_to(to) / 1609.0
		pass_time(3.0 + miles * 2.6)
		if not jobs.active.is_empty():
			jobs.minutes += 2.0
	crashes.clear()
	main.railway.clear()
	fire.clear()
	await settle(to)
	main.traffic.hour = signals.clock / 3600.0
	main.traffic.obstacles = []
	main.traffic.populate()
	var at: Array = await park.call()
	at[0].y = main.world.ground(at[0], at[0].y, at[0].y + 3.0)
	truck.put(at[0], at[1])
	var r: Vector3 = at[1].cross(Vector3.UP)
	var p: Vector3 = at[0] + r * 2.4 + at[1] * 2.0
	p.y = main.world.ground(p, at[0].y, at[0].y + 3.0) + 0.05
	player.global_position = p
	player.velocity = Vector3.ZERO
	var look := to - p
	player.face(atan2(-look.x, -look.z))
	player.frozen = false
	player.capture(true)
	cover.queue_free()
	_moving = false


func unstick() -> void:
	if truck.raised:
		truck.lower()
		return
	var p := truck.global_transform * Vector3(2.2, 0, -1.0)
	p.y = main.world.ground(p, truck.global_position.y, truck.global_position.y + 3.0) + 0.1
	player.global_position = p
	player.velocity = Vector3.ZERO


## The clock goes on without the player watching.
func pass_time(minutes: float) -> void:
	signals.clock = fposmod(signals.clock + minutes * 60.0, 86400.0)
	for s in signals.awake:
		s.ctl.clock = fposmod(s.ctl.clock + minutes * 60.0, 86400.0)
	if not jobs.active.is_empty():
		jobs.minutes += minutes * 0.5
	_weather_t -= minutes * 60.0
	storms.pass_(minutes * 60.0)
	career.pass_(minutes)
	watch.pass_(minutes)
	for e: Variant in watch.egress.values():
		if is_instance_valid(e):
			e.pass_(minutes)
	if trade == "fire":
		alarm.pass_(minutes)


## Home for the night, and back at seven or when the phone rings.
func go_home() -> void:
	var j: Dictionary = desk.sleep()
	if j.is_empty():
		await next_day()
	else:
		windows.phone(j)


func next_day() -> void:
	windows.close()
	desk.morning()
	if trade == "fire":
		await visit(alarm.home(), false)
	else:
		await arrive(career.district[0], false)
	windows._tab = "Office"
	if not GameState.automated:
		windows.show_("tablet")


func practise(kind: String) -> void:
	var near := signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s))
	near.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return a.at.distance_squared_to(player.global_position) < b.at.distance_squared_to(player.global_position))
	jobs.take(jobs.make(kind, near[randi() % mini(5, near.size())]))


func _process(delta: float) -> void:
	main.sky.hour = signals.clock / 3600.0
	main.traffic.hour = main.sky.hour
	peds.hour = main.sky.hour
	peds.raining = main.sky.weather >= SkyDome.RAIN
	if not started:
		if ready_ and _show:
			_orbit += delta * 0.035
			var at := _show.at + Vector3(cos(_orbit) * 24.0, 5.2, sin(_orbit) * 24.0)
			player.cam.global_transform = Transform3D(Basis.IDENTITY, at).looking_at(_show.at + Vector3(0, 3.6, 0))
		return
	if _moving:
		return
	var p := truck.global_position if player.truck else player.global_position
	main.focus_on(p, -player.cam.global_basis.z)
	var list: Array = peds.in_road()
	if player.truck == null and player.perch.is_empty():
		list.append([p, 0.5])
	for z: float in [-2.4, 0.0, 2.4]:
		list.append([truck.global_transform * Vector3(0, 0, z), 1.25, absf(truck.speed) < 0.3])
	list.append_array(crashes.obstacles())
	main.traffic.obstacles = list
	_weather_t -= delta
	if _weather_t < 0.0:
		_weather_t = randf_range(1500.0, 5000.0)
		main.sky.weather = [0, 0, 0, 1, 1, 2, 2, 3][randi() % 8]
		if main.sky.weather == SkyDome.STORM and not jobs.practice and jobs.done_count >= 3 and jobs.active.is_empty() and not GameState.automated:
			storms.start(p)
	if not jobs.active.is_empty() and jobs.active.kind == "splice" and main.sky.weather < 2:
		main.sky.weather = 2
	_call_t -= delta
	if _call_t < 0.0 and trade == "signal":
		_call_t = randf_range(100.0, 260.0)
		if jobs.open.size() < 6:
			var n := jobs.open.size()
			jobs.fill(p, n + 1)
			if jobs.open.size() > n and jobs.active.is_empty():
				GameState.toast.emit("New call: %s at %s." % [jobs.open[-1].title.to_lower(), jobs.open[-1].site.d.name], "info")
