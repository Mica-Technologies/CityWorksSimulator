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
var strollers := Strollers.new()
var crashes := Crashes.new()
var devices := Devices.new()
var bikes := Bikes.new()
var skips := Skips.new()
var coach := Coach.new()
var album := BeforeAfter.new()
var projects := Projects.new()
var storms := Storms.new()
var career := Career.new()
var fire := FireRuns.new()
var watch := AlarmWatch.new()
var air := Air.new()
var alarm := FireTrade.new()
var power := PowerTrade.new()
var sanitation := Sanitation.new()
var bus := BusTrade.new()
var road := RoadCrew.new()
var tow := TowTrade.new()
var tow_service := TowService.new()  # the tow truck that comes by itself
var police := PoliceTrade.new()
var dispatch := DispatchTrade.new()
var water := WaterTrade.new()
var radio := RadioTrade.new()
var paving := PavingTrade.new()
var engine := EngineCompany.new()
var cell := CellTrade.new()
var metro := MetroTrade.new()
var medic := MedicTrade.new()
var snow := SnowCrew.new()
var sweep := SweepCrew.new()
var zone := ZoneCrew.new()
var enforcement := ParkingTrade.new()
var roam := RoamCrew.new()          # free roam: no trade at all
var winter := Winter.new()
var shop_day := ShopDay.new()
var fire_coach: FireCoach:
	get: return alarm.helper as FireCoach
var trade := "signal"               # the work of this game: "signal", the id of a crew, or RoamCrew.ID
var crews := {}                     # the other trades, by id
var crew: Crew:
	get: return roam if roaming else crews.get(trade)
var roaming: bool:
	get: return trade == RoamCrew.ID
## What the tablet and the job card show: the calls, the days and the walk-through of the trade in hand.
var work: Node:
	get: return crew if crew else jobs
var desk: Node:
	get: return crew if crew else career
var helper: Node:
	get: return crew.helper if crew else coach
var started := false:
	set(v):
		started = v
		if v and GameState.at_title:
			GameState.at_title = false
var ready_ := false
var together := Together.new()
var asked_at := Vector3.INF         # where another player has asked this one to go
var _pace := 0.0                     # how fast the truck went when traffic was last told of it
var upkeep := Upkeep.new()
var fueling := Fueling.new()
var keeper := Keeper.new()
var rescue := Rescue.new()
var wreck := PlayerCrash.new()
var seen := SeenCalls.new()            # who comes when the radio sends somebody to a place near by
var first := FirstSteps.new()
var pad := Pad.new()
var scrolling := Scrolling.new()
var music := MenuMusic.new()
var _moving := false
var _call_t := 60.0
var _orbit := 0.0
var _show: SignalSite
var _view: TitleView
var _scene := ""                     # which of TitleView.SCENES is behind the front page
var _staged := 0
var _shade: CanvasLayer
var _weather_t := 900.0
static var first_parts := {}        # as Kit had them, before a map or a trade put in its own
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
	peds.schools = main.school_zones
	peds.crossings = main.crossings
	main.crossings.peds = peds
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
	player.ground_at = ground_at
	add_child(player)
	add_child(truck)
	add_child(jobs)
	add_child(peds)
	add_child(strollers)
	strollers.setup(main.world)
	add_child(crashes)
	coach.game = self
	add_child(coach)
	add_child(album)
	album.game = self
	add_child(hud)
	main.dress.game = self
	main.premises.wanted = _in_use
	devices.game = self
	add_child(devices)
	add_child(windows)
	music.game = self
	add_child(music)
	first.game = self
	pad.game = self
	add_child(pad)
	scrolling.game = self
	add_child(scrolling)
	# Over everything, the menus as well, so that a change of settings shows at once.
	var over := CanvasLayer.new()
	over.layer = 60
	add_child(over)
	over.add_child(PerfOverlay.new())
	jobs.setup(signals)
	main.beacons.done.connect(jobs.at_place)
	main.school_zones.done.connect(jobs.at_place)
	main.stop_lights.done.connect(jobs.at_place)
	main.crossings.ends.done.connect(jobs.at_place)
	add_child(projects)
	projects.setup(self)
	projects.changed.connect(windows.studied)
	add_child(career)
	career.setup(self)
	jobs.shop = career.pack
	add_child(shop_day)
	shop_day.setup(self)
	add_child(storms)
	storms.setup(self)
	storms.changed.connect(windows.stormed)
	storms.finished.connect(windows.weathered)
	GameState.stop_sign.connect(storms.sign_)
	GameState.plug_in.connect(storms.plug)
	GameState.bucket_wanted.connect(_send_bucket)
	truck.mate_maker = func(on: bool) -> float: return jobs.crane(truck, on)
	truck.mate_room = func() -> float: return jobs.crane_room(truck)
	truck.left_behind = func() -> bool: return bikes.by_bike()
	add_child(watch)
	add_child(winter)
	winter.setup(self)
	watch.setup(self)
	main.metro.game = self
	for c: Crew in [alarm, power, water, paving, sanitation, bus, road, snow, sweep, tow, radio, cell, dispatch, engine, medic, police, zone, enforcement, metro]:
		if c == metro and main.metro.net == null:
			continue                 # this map has no trains under it
		# One that the map does not offer is there for the others, who call on it, and never on the list.
		if Maps.offers(c.id):
			crews[c.id] = c
		c.name = c.id.to_pascal_case()
		add_child(c)
		c.setup(self)
		Boot.breathe()
	roam.name = "Roam"
	add_child(roam)
	roam.setup(self)
	Boot.breathe()
	if not crews.has(GameState.trade):
		GameState.trade = "signal"
	add_child(tow_service)
	tow_service.setup(self)
	add_child(bikes)
	bikes.setup(self)
	skips.setup(self)
	Boot.breathe()
	air.game = self
	add_child(air)
	together.game = self
	add_child(together)
	Boot.breathe()
	upkeep.game = self
	add_child(upkeep)
	fueling.game = self
	add_child(fueling)
	Boot.breathe()
	keeper.game = self
	jobs.keeper = keeper
	add_child(keeper)
	rescue.game = self
	add_child(rescue)
	Boot.breathe()
	wreck.game = self
	add_child(wreck)
	add_child(seen)
	seen.setup(self)
	Party.game = self
	main.crossings.tell = Party.crossing
	main.crossings.bank = air.desk.talk.bank
	if first_parts.is_empty():
		first_parts = Kit.PARTS
	signal_parts = SignalGear.parts(first_parts)
	Kit.PARTS = signal_parts
	Kit.sorts = []
	Kit.reset()
	Boot.breathe()
	GameState.remake.connect(func(s: SignalSite) -> void: signals.rebuild(s))
	player.frozen = true
	player.process_mode = Node.PROCESS_MODE_DISABLED
	hud.visible = false


## The front page, over the truck at the curb near a signal: in the morning, by day or at night.
func title() -> void:
	_scene = TitleView.choose()
	await _stage()
	ready_ = true
	music.piece = TitleView.SCENES[_scene].music
	windows.show_("title")
	if not GameState.changed.is_connected(_retitle):
		GameState.changed.connect(_retitle)


## Puts up the scene behind the front page. False: it was no longer wanted once it was there.
func _stage() -> bool:
	_staged += 1
	var turn := _staged
	var c: Dictionary = TitleView.SCENES[_scene]
	_show = TitleView.site(_scene, signals.corners)
	signals.set_clock(c.hour * 3600.0)
	main.sky.hour = c.hour
	main.traffic.hour = c.hour
	main.sky.refresh()
	Boot.breathe()
	GameState.street = c.street
	GameState.apply_street()
	Boot.breathe()
	await settle(_show.at)
	if turn != _staged:
		return false
	main.traffic.populate()
	_view = TitleView.new(self, _show)
	return true


## Another scene was picked in the settings: the picture goes dark for a moment, and the music goes over into the other.
## With others in the company the time of day is theirs, and the picture stays.
func _retitle() -> void:
	var to := TitleView.choose()
	if started or _view == null or to == _scene or Party.on or windows.open_ in ["", "wait"]:
		return
	_scene = to
	music.piece = TitleView.SCENES[to].music
	music.look()
	if _shade == null:
		_shade = CanvasLayer.new()
		_shade.layer = 10            # under the menus
		var dark := ColorRect.new()
		dark.color = Color(UI.DARK.BG, 0.0)
		dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		_shade.add_child(dark)
		add_child(_shade)
	var shade := _shade
	await _darken(shade, 1.0, 0.4)
	if shade != _shade or to != _scene:
		return                      # work has begun, or yet another was picked
	if await _stage() and shade == _shade:
		await _darken(shade, 0.0, 0.8)
		if shade == _shade and to == _scene:
			_shade = null
			shade.queue_free()


func _darken(shade: CanvasLayer, to: float, secs: float) -> void:
	var t := create_tween()
	t.tween_property(shade.get_child(0), "color:a", to, secs)
	await t.finished


## Work begins: at ten in the morning, unless the career or the host says otherwise.
func _leave_title() -> void:
	if _scene == "":
		return
	_scene = ""
	_staged += 1
	if _shade:
		_shade.queue_free()
		_shade = null
	GameState.street = 0.0
	GameState.apply_street()
	if Party.host or not Party.on:
		signals.set_clock(36000.0)


## Waits until the map around a place is there to stand on.
func settle(at: Vector3) -> void:
	main.focus_on(at)
	main.world.refresh()
	Boot.breathe(true)
	var t := Dice.msec()
	while not main.world.settled(1) and Dice.msec() - t < 20000:
		await get_tree().process_frame
	Boot.mark("squares")
	await get_tree().physics_frame
	await get_tree().physics_frame
	signals.finish()
	Boot.mark("signals ahead")


## A guided lesson: a practice call of the right kind at a signal that suits it.
func lesson(id: String) -> void:
	for c: Crew in crews.values():
		if c.lessons().has(id):
			await _crew_lesson(c, id)
			return
	var kind: String = Coach.all()[id][2]
	if Roadside.of_kind(kind):
		await _roadside_lesson(id, kind)
		return
	var list := signals.sites.filter(func(s: SignalSite) -> bool: return Coach.fits(id, kind, s) and (s.d.cabinet.kind == "nema_p" and s.cab.unit_kind == "shelf" or s.d.cabinet.kind == "rack_west") and s.d.style not in ["span", "post"] and s.d.district in ["urban", "suburban", "downtown"])
	if list.is_empty():
		list = signals.sites.filter(func(s: SignalSite) -> bool: return Coach.fits(id, kind, s))
	if list.is_empty():
		return                           # no signal here to learn it on
	var s: SignalSite = list[0 if GameState.automated else Dice.city.randi() % list.size()]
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


## The same at a place that is no signal, near the shop where there is one.
func _roadside_lesson(id: String, kind: String) -> void:
	var b: Variant = Roadside.nearest(kind, signals.sites[0].at)
	if b == null:
		return
	if not started:
		await begin("practice", signals.nearest(b.at))
	windows.close()
	jobs.practice = true
	jobs.give_up()
	await arrive(b, false)
	Kit.reset()
	jobs.take(jobs.make(kind, b))
	await get_tree().process_frame
	coach.lesson = id
	coach.turn(true)
	windows.close()


func _crew_lesson(c: Crew, id: String) -> void:
	if not started:
		await _begin_crew(c, "practice")
	else:
		windows.close()
		c.practice = true
		c.give_up()
		await go_to_base()
	Kit.reset()
	c.take(Forms.plain(c, c.lessons()[id][2]))
	await get_tree().process_frame
	c.helper.lesson = id
	c.helper.turn(true)
	windows.close()


## Another trade: its own vehicle, parts and career, in the same city. The signal shop is shut meanwhile,
## and its signals run on.
func _begin_crew(c: Crew, how: String) -> void:
	_leave_title()
	windows.close()
	windows.open_ = "wait"
	keeper.elsewhere = {}
	trade = c.id
	jobs.practice = true
	jobs.open.clear()
	# The signals out in the street still look up the names of their own parts.
	Kit.PARTS = signal_parts.merged(c.parts)
	Kit.sorts = c.parts.keys()
	Kit.reset()
	c.outfit()
	player.life = c
	c.begin(how)
	await go_to_base()
	c.arrive()
	if how == "continue":
		await keeper.go_back()
	player.process_mode = Node.PROCESS_MODE_INHERIT
	started = true
	skips.begin(how)
	bikes.bring_home()
	keeper.bike_back()
	Party.began()
	windows._tab = "Jobs"
	windows.close()
	if not GameState.automated and c.tabs()[0] == "Jobs":
		windows.show_("tablet")
	keeper.began(how)
	if not roaming:
		first.begin()


## The city with no work in it. `GameState.trade` stays what it was, so the front page still goes on with that career.
func free_roam() -> void:
	if started or Party.on:
		return
	await _begin_crew(roam, "practice")
	GameState.toast.emit(Keys.fill("The city is yours. {map} opens the map, and you can go anywhere on it."), "info")


## Where a call is, for the tablet and the card: {name, at}.
func spot(j: Dictionary) -> Dictionary:
	if crew:
		return crew.spot(j)
	return {"name": j.site.d.name, "at": j.site.at}


func begin(how: String, at: SignalSite = null) -> void:
	if how != "practice" and Saves.newer(keeper.file()):
		return                      # a newer game saved it: the front page says so
	if crews.has(GameState.trade) and at == null:
		await _begin_crew(crews[GameState.trade], how)
		return
	_leave_title()
	windows.close()
	windows.open_ = "wait"
	keeper.elsewhere = {}
	jobs.practice = how == "practice"
	if how == "continue":
		jobs.restore()
		projects.restore()
	elif how == "new":
		jobs.money = 2500.0
		jobs.done_count = 0
		jobs.stars_sum = 0
	if how != "continue":
		jobs.mix.clear()
	var home := signals.corners.filter(func(s: SignalSite) -> bool: return s.d.district == "urban" and s.d.style in ["black", "galvanized", "west"] and s.cab.used[2])
	if home.is_empty():
		home = signals.corners
	var s: SignalSite = home[0 if GameState.automated else Dice.city.randi() % home.size()]
	if how in ["new", "continue"]:
		if how == "continue":
			career.unpack(jobs.kept)
		career.begin(how == "new")
		if how == "new":
			# The old career is over now, not only once something has been earned in the new one.
			projects.forget()
			jobs.save()
		s = career.district[0]
		jobs.weigh = career.wear
	else:
		jobs.weigh = Callable()
	if at:
		s = at
	var home_first := shop_day.from_shop and at == null and how in ["new", "continue"]
	if home_first:
		await shop_day.start()
		if how == "continue" and await keeper.go_back():
			home_first = false
	else:
		await arrive(s, false)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	started = true
	trade = "signal"
	skips.begin(how)
	bikes.bring_home()
	keeper.bike_back()
	Party.began()
	jobs.fill(s.at)
	if home_first:
		windows.close()
		shop_day.greet()
		keeper.began(how)
		first.begin()
		return
	windows._tab = "Jobs"
	windows.close()
	if not GameState.automated:
		windows.show_("tablet")
	keeper.began(how)
	first.begin()


## Where to park at a signal: at the approach nearest the cabinet, half over the kerb to leave room to pass,
## where nothing else stands.
func parking(s: Variant) -> Array:
	var box: Vector3 = Vector3(s.d.cabinet.p[0], 0, s.d.cabinet.p[2]) if s is SignalSite else Roadside.of(s).box(s)
	var c := Vector2(box.x, box.z)
	var best := []
	var least := 1e9
	for a: Dictionary in s.d.approaches:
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
		var a: Dictionary = s.d.approaches[0]
		best = [Vector3(a.stop[0], a.stop[1], a.stop[2]) - Vector3(a.heading[0], 0, a.heading[1]) * 13.0, Vector3(a.heading[0], 0, a.heading[1])]
	return best


## Whether the truck can stand here: no parked car, tree or post, and no more slope than a kerb gives.
func _room(s: Variant, at: Vector3, h: Vector3) -> bool:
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
	for q: Dictionary in s.d.poles + ([s.d.cabinet] if s is SignalSite else []):
		var d := Vector3(q.p[0] - at.x, 0, q.p[2] - at.z)
		if absf(d.dot(h)) < 4.0 and absf(d.dot(side)) < 1.9:
			return false
	return true


## A place to leave the van at a building: on its lot, clear of parked cars.
func _lot(p: Premises.Place) -> Array:
	var pump := fueling.bay(p)
	if not pump.is_empty():
		return pump
	if crew and p.id == crew.home and not crew.berth().is_empty():
		return crew.berth()
	if crew == null and shop_day.from_shop and p.id == Maps.at("signals"):
		var bay := shop_day.berth(p)
		if not bay.is_empty():
			return bay
	# Nose out, toward the street the lot opens on. The paved part in front of the building, middle first.
	var south: bool = p.map.get("front", "s") != "n"
	var ahead := Vector3(0, 0, 1 if south else -1)
	var deep: float = p.d.size[1]
	var out := [p.at(p.d.size[0] / 2.0, 0.0, deep - 5.0 if south else 5.0), ahead]
	var best := 1e9
	var door: float = (p.map.spawn.pos[0] if p.map.has("spawn") else p.at(p.d.size[0] / 2.0, 0, 0).x)
	var b := BoxShape3D.new()
	b.size = EngineTruck.ROOM if truck is EngineTruck else Vector3(2.9, 1.5, 8.4)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = [truck.get_rid()]
	for r: Dictionary in p.map.get("paving", []):
		if r.surface != "asphalt" and not p.map.has("rigs"):
			continue
		var a := p.at(0, 0, 0)
		var lo := Vector2(r.rect[0] - a.x, r.rect[1] - a.z)
		var hi := Vector2(r.rect[2] - a.x, r.rect[3] - a.z)
		if (hi.y < deep - 8.0) if south else (lo.y > 8.0):
			continue
		var x := lo.x + 2.0
		while x <= hi.x - 2.0:
			var z := lo.y + 5.0
			while z <= hi.y - 3.6:
				var at := p.at(x, 0.0, z)
				var cost := absf(at.x - door - 4.0) + 0.7 * (deep - z if south else z)
				# Clear of the drives, so that others can get in and out.
				if p.map.get("drives", []).any(func(d: Array) -> bool: return absf(d[0] - x) < 2.6):
					cost += 12.0
				# And not across the way out of the bicycle rack.
				if bikes.racks.has(p.id) and absf(at.x - bikes.racks[p.id][0].x) < Bikes.SLOTS * Bikes.WIDE / 2.0 + 1.7:
					cost += 12.0
				if cost < best:
					at.y = main.world.ground(at, at.y, at.y + 3.0)
					q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.25, 0))
					if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
						best = cost
						out = [at, ahead]
				z += 1.5
			x += 1.5
	return out


## Where the crew works from.
func go_to_base(driven := false) -> void:
	if crew and await crew.turn_up(driven):
		return
	var p: Premises.Place = crew.base() if crew else main.premises.find(Maps.at("signals"))
	if p == null and not main.premises.places.is_empty():
		p = main.premises.places[0]
	if p:
		await visit(p, driven)


## Goes to a place in the street and parks at the kerb beside it.
func reach(name_: String, to: Vector3, driven: bool) -> void:
	await _travel(name_, to, driven, func() -> Array:
		if crew is PowerTrade and truck.kind != "crew" and main.world.ground(to, to.y, to.y) < to.y - 4.0:
			var at := await BucketSpot.find(truck, to, to, get_tree())
			if not at.is_empty():
				return at
		return kerbside(to))


const OUT := 14.0                    # how far past a stop line the bucket truck may stand under a head


## The kerb nearest a place where the truck has room: [where, which way it faces]. With `within`, only what is no
## farther than that over the ground, in the lane beside the parked cars too, or nothing at all. Without it, that is
## tried first with what the crew needs (`Crew.works_within`): a bucket or a hose has to get there.
## `over_it` takes any lane and on past its end into the crossing: that is where a signal head hangs.
func kerbside(to: Vector3, within := 0.0, room := Vector3(2.5, 1.4, 8.6), over_it := false) -> Array:
	if crew and within <= 0.0:
		for r: float in crew.works_within:
			var near := kerbside(to, r, room)
			if not near.is_empty():
				return near
	var tight := within > 0.0
	var t: Traffic = main.traffic
	var best := []
	var least := 1e9
	var b := BoxShape3D.new()
	b.size = room
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	var out: Array[RID] = [truck.get_rid()]
	if tight:
		# Cars that only drive by make room (see `_travel`).
		for c in t._boxes:
			out.append(c.get_rid())
	q.exclude = out
	for e: Array in t._near:
		var l := t.lane(e[0])
		# Beside a lane that is only for turning right it is the lane at the curb, up to where that one begins.
		var last := l.length
		if l.right >= 0 and not over_it:
			var bay := t.lane(l.right)
			last = bay.starts - 6.0 if bay.starts > 0.0 and bay.right < 0 else 0.0
		if (last < 30.0 or l.length < 30.0) and not over_it:
			continue
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(to, l.pts[i], l.pts[i + 1])
			var d := Vector2(p.x - to.x, p.z - to.z).length()
			if d > least + 14.0 or d > 90.0:
				continue
			var h := (l.pts[i + 1] - l.pts[i])
			h.y = 0.0
			h = h.normalized()
			for along: float in [9.0, -9.0, 11.0, -11.0, 7.0, -7.0, 5.0, -5.0, 3.0, -3.0, 1.0, -1.0, 14.0, -14.0, 18.0, -18.0] if tight else [9.0, -9.0, 11.5, -11.5, 14.0, -14.0, 6.0, -6.0, 0.0, 22.0, -22.0]:
				var s: float = l.cum[i] + l.pts[i].distance_to(p) + along
				var ends := -OUT if over_it else (5.0 if tight else 12.0)
				if s < ends or s > last - ends:
					continue
				# At the curb, or in the lane beside a parked car if a bucket cannot reach otherwise.
				for over: float in [0.0] if over_it else ([1.5, -0.6] if tight else [1.5]):
					var on := clampf(s, 0.0, l.length)
					var at: Vector3 = Traffic.along(l.pts, l.cum, on)[0] + h * (s - on) + h.cross(Vector3.UP) * over
					var cost := d + absf(along) * 0.8 + (8.0 if absf(along) < 7.0 else 0.0) + (12.0 if over < 0.0 else 0.0)
					if cost >= least or tight and Vector2(at.x - to.x, at.z - to.z).length() > within:
						continue
					at.y = main.world.ground(at, at.y, at.y + 2.0)
					q.transform = Transform3D(Basis.looking_at(h, Vector3.UP), at + Vector3(0, 1.3, 0))
					if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
						least = cost
						best = [at, h]
	return best if tight or not best.is_empty() else [to + Vector3(4, 0, 4), Vector3.FORWARD]


## Where the bucket is when somebody works on what hangs there: before the lenses of a signal head.
func before(to: Vector3) -> Vector3:
	for v: SiteView in signals.views.values():
		for i in v.head_at.size():
			if v.head_at[i].distance_to(to) < 0.1:
				var q: Array = v.site.d.heads[i].h
				return to - Vector3(q[0], 0, q[1]) * 0.95
	return to


## Brings the truck to where its bucket gets to `to`: where the cones can keep cars out from under it if there is such a place,
## at the curb, or in the lane right under it.
func bring_bucket(name_: String, to: Vector3) -> void:
	if player.truck:
		truck.speed = 0.0
		truck.get_out()
	truck.be_bucket()
	await _travel(name_, to, true, func() -> Array:
		var best := await BucketSpot.find(truck, to, before(to), get_tree())
		if not best.is_empty():
			return best
		for q: Array in [[Truck.REACH - 2.5, false], [Truck.REACH - 0.5, false], [Truck.REACH - 0.5, true]]:
			var at := kerbside(to, q[0], Vector3(2.5, 1.4, 8.6), q[1])
			if not at.is_empty():
				return at
		return kerbside(to))


## Somebody at a thing the boom does not reach asks for the truck there. One who came by bicycle has none here to move.
func _send_bucket(name_: String, to: Vector3) -> void:
	if _moving or truck.can_reach(to):
		return
	if bikes.by_bike():
		GameState.toast.emit("Your truck isn't here. Go back and get it first.", "warn")
		return
	await bring_bucket(name_, to)
	if not truck.can_reach(to):
		GameState.toast.emit("There's no room to park closer right now. Try again in a moment, or drive the truck closer yourself.", "warn")


## Parks at a building and gets out, facing its door.
## A job is in this building, or somebody of the crew is at it: it is not taken down, however far away this player is.
func _in_use(p: Premises.Place) -> bool:
	for c: Crew in crews.values():
		if p in c.active.values() or c.active.get("place") is String and c.active.place == p.id:
			return true
	return Party.mates.values().any(func(m: Node) -> bool: return p.gap(m.place()) < Premises.BUILD)


func visit(p: Premises.Place, driven: bool) -> void:
	await _travel(p.d.address, p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0), driven, func() -> Array:
		var t := Dice.msec()
		while not main.premises.settled() and Dice.msec() - t < 30000:
			await get_tree().process_frame
		return _lot(p))
	var to := p.door() - player.global_position
	player.face(atan2(-to.x, -to.z))


func arrive(s: Variant, driven: bool) -> void:
	await _travel(s.d.name, s.at, driven, func() -> Array: return parking(s))


func _travel(name_: String, to: Vector3, driven: bool, park: Callable) -> void:
	if _moving:
		return
	_moving = true
	var by_bike := driven and bikes.by_bike()
	if player.bike:
		player.bike.get_off(true)
	var cover := LoadingScreen.new()
	add_child(cover)
	cover.say(name_, 0.4)
	player.frozen = true
	if player.truck:
		truck.speed = 0.0            # nobody gets out of a moving one
		truck.get_out()
	if truck.raised:
		truck.lower()
	_step_down()
	truck.set_cones(false)
	if driven:
		var miles := player.global_position.distance_to(to) / 1609.0
		pass_time(2.0 + miles * 5.0 if by_bike else 3.0 + miles * 2.6)
		if not jobs.active.is_empty():
			jobs.minutes += 2.0
	wreck.clear()
	seen.clear()
	crashes.clear()
	main.railway.clear()
	fire.clear()
	await settle(to)
	main.traffic.hour = signals.clock / 3600.0
	main.traffic.obstacles = []
	main.traffic.populate()
	var at: Array = await park.call()
	# Behind whoever has parked there already, and never right before somebody who is driving.
	for i in 7:
		if Party.taken(at[0], at[1]):
			at[0] -= at[1] * 9.0
	at[0].y = main.world.ground(at[0], at[0].y, at[0].y + 3.0)
	if not by_bike:
		main.traffic.make_room(at[0], at[1], truck.half() if truck is CityBus else 5.5)
		truck.put(at[0], at[1])
	var r: Vector3 = at[1].cross(Vector3.UP)
	var p: Vector3 = at[0] + r * 2.4 + at[1] * 2.0
	p.y = main.world.ground(p, at[0].y, at[0].y + 3.0) + 0.05
	player.global_position = p
	player.velocity = Vector3.ZERO
	if by_bike:
		bikes.leave_at(p + at[1] * 1.6, at[1])
	var look := to - player.global_position
	player.face(atan2(-look.x, -look.z))
	player.frozen = false
	player.capture(true)
	cover.queue_free()
	_moving = false


## Off a machine or down from a tower: whatever the player is on holds them where it is.
func _step_down() -> void:
	if player.perch.has("lower"):
		player.perch.lower.call()


func unstick() -> void:
	if player.bike:
		player.bike.get_off(true)
	if truck.raised:
		truck.lower()
		return
	_step_down()
	var p := truck.global_transform * Vector3(2.2, 0, -1.0)
	p.y = main.world.ground(p, truck.global_position.y, truck.global_position.y + 3.0) + 0.1
	player.global_position = p
	player.velocity = Vector3.ZERO


## The clock goes on without the player watching.
func pass_time(minutes: float) -> void:
	if Party.on:
		# With others in the city the clock is everybody's, and a drive takes no time off it.
		work.minutes += minutes * 0.5 if not work.active.is_empty() else 0.0
		return
	signals.clock = fposmod(signals.clock + minutes * 60.0, 86400.0)
	for s in signals.awake:
		s.ctl.clock = fposmod(s.ctl.clock + minutes * 60.0, 86400.0)
	if not jobs.active.is_empty():
		jobs.minutes += minutes * 0.5
	_weather_t -= minutes * 60.0
	storms.pass_(minutes * 60.0)
	career.pass_(minutes)
	watch.pass_(minutes)
	winter.pass_(minutes * 60.0)
	if crew:
		crew.pass_(minutes)


## Home for the night, and back at seven or when the phone rings.
func go_home() -> void:
	if Party.on and not Party.host:
		GameState.toast.emit("The day ends for everyone when %s clocks out." % Party.who.get(1, {"name": "the host"}).name, "info")
		return
	var j: Dictionary = desk.sleep()
	if j.is_empty():
		await next_day()
	else:
		windows.phone(j)


func next_day() -> void:
	windows.close()
	keeper.rest(true)
	desk.morning()
	bikes.bring_home()
	upkeep.morning()
	fueling.morning()
	wreck.morning()
	if crew:
		await go_to_base()
	elif shop_day.from_shop:
		await shop_day.start()
		windows.close()
		shop_day.greet()
		keeper.rest(false)
		return
	else:
		await arrive(career.district[0], false)
	keeper.rest(false)
	windows._tab = "Office"
	if not GameState.automated:
		windows.show_("tablet")


## Saves the career, what the player has eaten and the timing studies: whatever is new, now. The disk is another
## thread's work. False when there is nothing to save. With others in the city this is this player's own trade only.
func save_now() -> bool:
	return keeper.save_now()


## Where this player is, for the others.
func where() -> Vector3:
	return truck.global_position if player.truck else player.global_position


## Letters go into a text box now, and are not keys.
func typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


## The host has ended the day. Whoever has no call in hand starts the next one at the shop.
func new_day_with_all() -> void:
	if work.active.is_empty() and not _moving and player.close_up == null:
		await next_day()


## Drives to where another player is.
func join_mate(id: int) -> void:
	if Party.mates.has(id):
		var m: Mate = Party.mates[id]
		await reach(m.name_, m.place(), true)


## Another player asks this one to go somewhere: [what, place, where].
func sent_task(from: String, d: Array) -> void:
	asked_at = d[2]
	GameState.toast.emit("%s is asking for you: %s, %s. It's on your map." % [from, str(d[0]).left(80), str(d[1]).left(60)], "info")


func practise(kind: String) -> void:
	if Roadside.of_kind(kind):
		var all := Roadside.fit_for(kind, func(b: Variant) -> bool: return not Roadside.busy(b, []))
		all.sort_custom(func(a: Variant, b: Variant) -> bool: return a.at.distance_squared_to(player.global_position) < b.at.distance_squared_to(player.global_position))
		if not all.is_empty():
			jobs.take(jobs.make(kind, all[Dice.city.randi() % mini(3, all.size())]))
		return
	var near := signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits(kind, s))
	near.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return a.at.distance_squared_to(player.global_position) < b.at.distance_squared_to(player.global_position))
	jobs.take(jobs.make(kind, near[Dice.city.randi() % mini(5, near.size())]))


func _process(delta: float) -> void:
	main.sky.hour = signals.clock / 3600.0
	main.traffic.hour = main.sky.hour
	main.school_zones.day = desk.day() if desk.has_method("day") else 0
	peds.hour = main.sky.hour
	peds.raining = main.sky.weather >= SkyDome.RAIN
	main.traffic.riders.raining = peds.raining
	main.traffic.riders.walkers = peds
	if not started:
		if ready_ and _view:
			_orbit += delta * 0.035
			player.cam.global_transform = _view.at(_orbit)
		return
	if _moving:
		return
	var p := truck.global_position if player.truck else player.global_position
	main.focus_on(p, -player.cam.global_basis.z)
	Wind.people.assign([player.global_position])
	for m: Mate in Party.mates.values():
		if is_instance_valid(m):
			Wind.people.append(m.place())
	strollers.hour = main.sky.hour
	strollers.raining = peds.raining
	strollers.near(p, delta)
	var list: Array = peds.in_road()
	main.crossings.feet = Party.on_foot()
	if player.truck == null and player.bike == null and player.perch.is_empty() and not main.metro.under:
		list.append([p, 0.5])
		main.crossings.feet.append(p)
	list.append_array(bikes.obstacles())
	var long: float = truck.half() if truck is CityBus else 3.6
	var working: bool = truck.cones or truck is CityBus and truck.sys.hazards or truck.broken
	# Asked while it drives too, or where it stood last would count for the next place.
	var waits: bool = player.truck != null and main.traffic.in_line(0, truck.global_position, -truck.global_basis.z * long, truck.speed, delta)
	var stands: bool = (absf(truck.speed) < 0.3 or main.traffic.pinned(0)) and (working or not waits)
	if not player.truck:
		main.traffic.moved(0)
	for z: float in Traffic.spread(long):
		list.append([truck.global_transform * Vector3(0, 0, z), 1.35 if truck is CityBus else 1.25, stands])
	list.append_array(truck.cones_out())
	list.append_array(crashes.obstacles())
	list.append_array(seen.obstacles())
	list.append_array(Party.obstacles(delta))
	list.append_array(FuelGuests.obstacles())
	list.append_array(main.dress.turnout.obstacles())
	main.traffic.obstacles = list
	main.traffic.driven.clear()
	main.traffic.wheels.clear()
	if player.truck:
		main.traffic.wheels.append_array([truck.global_position, -truck.global_basis.z * long])
	for m: Mate in Party.mates.values():
		if is_instance_valid(m) and m.driving:
			main.traffic.wheels.append_array([m.truck_at.origin, -m.truck_at.basis.z.normalized() * m.half()])
	# One that sets off is soon faster: others reckon with that. One that slows down counts for what it does.
	var pace := maxf(truck.speed, 4.0) if player.truck and truck.speed > 0.3 and truck.speed >= _pace else (truck.speed if player.truck else 0.0)
	_pace = truck.speed if player.truck else 0.0
	if player.truck and absf(pace) > 1.5:
		var ahead := -truck.global_basis.z
		main.traffic.driven.append_array([truck.global_position, ahead * pace, ahead * long])
	if asked_at != Vector3.INF and Vector2(asked_at.x - p.x, asked_at.z - p.z).length() < 25.0:
		asked_at = Vector3.INF
	_weather_t -= delta
	if _weather_t < 0.0 and (Party.host or not Party.on):
		_weather_t = Dice.city.randf_range(1500.0, 5000.0)
		var snowed := winter.from_sky
		if snowed:
			winter.end()
		main.sky.weather = Scenery.roll()
		main.sky.drizzle = Dice.city.randf() < 0.35
		main.sky.fog = Scenery.fog()
		main.sky.fog_stays = false
		if snowed:
			main.sky.weather = mini(main.sky.weather, SkyDome.CLOUDY)
			GameState.toast.emit("It has stopped snowing, and the streets are clearing up.", "info")
		elif Dice.city.randi() % 8 == 0 and winter.may():
			winter.come()
			GameState.toast.emit("It's snowing.", "info")
		if main.sky.weather == SkyDome.STORM and not jobs.practice and jobs.done_count >= 3 and jobs.active.is_empty() and not GameState.automated:
			storms.start(p)
	if not jobs.active.is_empty() and jobs.active.kind == "splice" and main.sky.weather < 2:
		main.sky.weather = 2
	_call_t -= delta
	if _call_t < 0.0 and trade == "signal":
		_call_t = Dice.city.randf_range(100.0, 260.0)
		if jobs.open.size() < 6 and not Party.helps():
			var n := jobs.open.size()
			jobs.fill(p, n + 1)
			if jobs.open.size() > n and jobs.active.is_empty():
				GameState.toast.emit("New call: %s at %s." % [jobs.open[-1].title.to_lower(), jobs.open[-1].site.d.name], "info")


## What somebody walks on at a place, for the sound of it.
func ground_at(p: Vector3) -> String:
	var at := Vector2(p.x, p.z)
	if p.y < -2.0 or main.premises.places.any(func(b: Premises.Place) -> bool: return b.rect().has_point(at)):
		return "floor"
	if main.world.grass.stones.any(func(r: Rect2) -> bool: return r.has_point(at)):
		return "gravel"
	var lawn: bool = main.world.grass.lawn_at(p)
	if winter.whole > (0.3 if lawn else 0.6):
		return "snow"
	return "grass" if lawn else "pavement"
