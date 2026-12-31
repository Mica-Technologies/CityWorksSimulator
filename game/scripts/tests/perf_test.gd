class_name PerfTest
extends RefCounted
## What the game costs to run: the same places, hours, weather and seeds every time, with counts and times
## written to .tmp/perf/<label>.json. `--auto=perf` for all of them, `--quick=1` for three, `--only=a,b` for some,
## `--views=<file>` for those of a list of cameras such as tools/low_views_mesa.json, for a map the places here don't fit.
## `--label=` names the file, `--quality=` picks the preset, `--seconds=` how long each is watched. `--who=1`
## adds what each script takes and `--draws=1` what each part of the picture takes. tools/perf.mjs compares two files.

const SCENES := ["downtown_evening", "arterial_drive", "hospital", "mall", "school", "shop", "tablet", "phone", "storm", "bucket_night", "paving", "radio_site", "console", "yard", "downtown_drive", "bus_cab", "metro_station", "metro_ride", "snow_storm", "sweeper", "small_sweeper", "flood", "drains", "room_fire", "crush", "work_zone", "metro_desk", "parking", "school_zone", "school_zone_dark"]
const QUICK := ["downtown_evening", "arterial_drive", "hospital"]
const WARM := 3.0
const DRIVE_SPEED := 25.0           # metres a second along the arterial

var t: Node
var game: Game
var p: Player
var out := {}
var _first := Clock.new()
var _last := Clock.new()
var _each := Callable()             # moves things along while a scene is watched
var _after := Callable()            # and puts them right again
var _vp: RID


## Runs before every script of the frame, or after all of them, and notes the time.
class Clock:
	extends Node
	var at := 0
	var fixed := 0
	func _process(_d: float) -> void:
		at = Time.get_ticks_usec()
	func _physics_process(_d: float) -> void:
		fixed = Time.get_ticks_usec()


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p


func call_() -> void:
	var a := GameState.args
	a.devices = "1"
	a.patient = "1"
	t.get_window().size = Vector2i(1920, 1080)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	_vp = t.get_tree().root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vp, true)
	for c: Array in [[_first, -100000], [_last, 100000]]:
		c[0].process_priority = c[1]
		c[0].process_physics_priority = c[1]
		t.add_child(c[0])
	game.crashes.by_chance = false
	var list: Array = QUICK if a.has("quick") else SCENES
	if a.has("only"):
		list = str(a.only).split(",")
	var views := {}
	if a.has("views"):
		for v: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(a.views)):
			if v.has("at") and not v.has("place") and (not a.has("only") or v.name in str(a.only).split(",")):
				views[v.name] = v
		list = views.keys()
	var preset := Graphics.matches()
	if a.get("only") == "visit":
		out.visit = await _visit()
	if a.get("only") == "pictures":
		out.pictures = await _pictures()
	if a.get("only") == "back":
		out.back = await _back()
	if a.get("only") == "trades":
		await _trades()
	if a.get("only") == "swing":
		out.swing = await _swing()
	if a.get("only") == "flashers":
		out.flashers = await _flashers()
	for s: String in list if not a.get("only") in ["chunks", "visit", "pictures", "back", "trades", "swing", "flashers"] else []:
		t.ok(views.has(s) or has_method("_" + s), "there is a scene called " + s)
		if not views.has(s) and not has_method("_" + s):
			continue
		Dice.again(7)
		game.main.traffic._rng.seed = 99
		game.peds._rng.seed = 99
		game._weather_t = 1.0e9
		_each = Callable()
		var began := Time.get_ticks_msec()
		var ready_: bool
		if views.has(s):
			ready_ = await _from(views[s])
		else:
			ready_ = await call("_" + s)
		t.ok(ready_, "%s is set up" % s)
		if not ready_:
			continue
		await _loaded()
		var r := {"load_ms": Time.get_ticks_msec() - began}
		await _wait(WARM)
		r.merge(await _watch(float(a.get("seconds", 10.0)) * (2.5 if s.ends_with("_drive") else 1.0)))
		r.merge(memory())
		out[s] = r
		_say(s, r)
		if a.has("who"):
			await _who()
		if a.has("draws"):
			await _draws()
		if a.has("pics"):
			await t.pic("perf_" + s)
		if game.devices.busy():
			game.windows.close()
			game.devices.put_away()
		if _after.is_valid():
			_after.call()
			_after = Callable()
		if p.truck:
			game.truck.set_physics_process(true)
			game.truck.speed = 0.0
			game.truck.get_out()
	if not a.has("quick") and not a.has("only") or a.get("only") == "chunks":
		out.chunks = _chunks()
		out.signals = _sites()
	var label: String = a.get("label", ["low", "medium", "high", "ultra", "custom"][preset])
	var dir := ProjectSettings.globalize_path("res://").path_join("../.tmp/perf")
	DirAccess.make_dir_recursive_absolute(dir)
	var f := FileAccess.open(dir.path_join(label + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"label": label, "preset": preset, "size": [1920, 1080], "card": RenderingServer.get_video_adapter_name(), "engine": Engine.get_version_info().string, "scenes": out}, "\t"))
	f.close()
	print("PERF written to .tmp/perf/%s.json" % label)


# ---------------------------------------------------------------- the places

func _set_time(hour: float, weather := 0) -> void:
	game.signals.clock = hour * 3600.0
	game.main.sky.hour = hour
	game.main.sky.weather = weather
	game.main.sky.settle()
	game.main.traffic.hour = hour


func _trade(id: String) -> void:
	if game.trade == id and id != "signal":
		return
	for c: Crew in game.crews.values():
		c.give_up()
	game.truck.set_cones(false)
	if game.truck.get_script() != Truck:
		# Nobody changes trades in the middle of a game, so a crew only ever expects the plain truck there.
		var old := game.truck
		game.truck = Truck.new()
		GameState.truck = game.truck
		game.truck.traffic = game.main.traffic
		game.truck.world = game.main.world
		game.add_child(game.truck)
		game.truck.global_transform = old.global_transform
		game.truck._basis_y = old.global_rotation.y
		old.queue_free()
	if id == "signal":
		GameState.trade = "signal"
		p.life = null
	await game.begin("practice") if id == "signal" else await game._begin_crew(game.crews[id], "practice")
	# The same street for its job every time.
	Dice.again(7)
	if game.crews.has(id):
		game.crews[id]._rng.seed = 99


## On the sidewalk short of the stop line, looking over the junction.
func _corner(n: int, hour: float, weather := 0) -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(hour, weather)
	var town := game.signals.sites.filter(func(s: SignalSite) -> bool: return s.d.district == "downtown")
	var s: SignalSite = town[n]
	await game.arrive(s, false)
	var a: Dictionary = s.approaches[0]
	var h := Vector3(a.heading[0], 0, a.heading[1])
	var side := 0.0
	for l: Dictionary in a.lanes:
		side = maxf(side, l.o)
	var at := Vector3(a.stop[0], a.stop[1], a.stop[2]) - h * 26.0 + h.cross(Vector3.UP) * (side + 4.5)
	_stand(at, atan2(-h.x, -h.z), 0.03)
	return true


## Where a camera of a list stands, on the ground there.
func _from(v: Dictionary) -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(v.get("hour", 14.0))
	var at := Vector3(v.at[0], v.at[1], v.at[2])
	var way := (Vector3(v.look[0], v.look[1], v.look[2]) - at) * Vector3(1, 0, 1)
	# The file has heights above the ground.
	await game._travel(v.name, at, false, func() -> Array: return [Vector3(at.x, game.main.world.ground(at, 0.0), at.z), way.normalized()])
	_stand(Vector3(at.x, game.main.world.ground(at, 0.0), at.z), atan2(-way.x, -way.z))
	return Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < 5.0


func _stand(at: Vector3, yaw: float, pitch := 0.0) -> void:
	at.y = game.main.world.ground(at, at.y, at.y + 2.5) + 0.05
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.face(yaw, pitch)


func _downtown_evening() -> bool:
	return await _corner(20, 17.2)


func _storm() -> bool:
	return await _corner(20, 17.2, SkyDome.STORM)


## Down the busiest long street, on rails: the same metres at the same speed whatever the frame rate.
func _arterial_drive() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(14.0)
	var tr: Traffic = game.main.traffic
	return await _rails(_straight_way(tr, 1000.0), DRIVE_SPEED)


## Down a street in the middle of town, where most is near: 30 mph.
func _downtown_drive() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(14.0)
	return await _rails(_straight_way(game.main.traffic, 420.0, "downtown"), 13.4)


## The same street at the wheel of a city bus, whose mirrors are pictures of their own.
func _bus_cab() -> bool:
	await _trade("bus")
	_set_time(14.0)
	return game.truck is CityBus and await _rails(_straight_way(game.main.traffic, 420.0, "downtown"), 9.0)


## And with nothing in the mirrors, to see what they take.
func _bus_blind() -> bool:
	var ok: bool = await _bus_cab()
	if ok:
		(game.truck as CityBus).mirrors = false
		_after = func() -> void: (game.truck as CityBus).mirrors = true
	return ok


## At night in a storm, with the wipers going and a lit shelter by the road.
func _bus_storm() -> bool:
	var ok: bool = await _bus_cab()
	_set_time(21.5, SkyDome.STORM)
	if ok:
		_shelter_lamp()
	return ok


## The same without the drops on the glass and that lamp, to see what they take.
func _bus_storm_bare() -> bool:
	var ok: bool = await _bus_cab()
	_set_time(21.5, SkyDome.STORM)
	if ok:
		var rig: BusRig = (game.truck as CityBus).rig
		rig._wet.layers = 0
		_after = func() -> void: rig._wet.layers = 1
	return ok


## The lamp of BusRiders, that goes along ahead of the bus: here it is always the one stop that is near.
func _shelter_lamp() -> void:
	var o := OmniLight3D.new()
	o.omni_range = 5.5
	o.light_energy = 1.6
	o.light_specular = 0.1
	o.position = Vector3(4.0, 2.3, -16.0)
	game.truck.add_child(o)
	_after = o.queue_free


## By day with every place aboard taken.
func _bus_full() -> bool:
	var ok: bool = await _bus_cab()
	if ok:
		var b := game.truck as CityBus
		var net: TransitNet = game.bus.net
		var q := BusRiders.new()
		q.bus = b
		q.net = net
		q.sheet = RunSheet.of(net, net.routes[0], 0)
		q.plan = q.sheet.list.map(func(_x: Dictionary) -> Array: return [])
		game.add_child(q)
		var all := []
		for i in BusRiders.CROWD:
			all.append([i * 37 + 5, "", 0, 9, i, true, 0.0, {}, false, false, "", false])
		q.keep({"people": all, "shown": range(q.plan.size())})
		_after = q.queue_free
	return ok


func _rails(way: Array, speed: float) -> bool:
	if way.is_empty():
		return false
	var pts: PackedVector3Array = way[0]
	var cum: PackedFloat32Array = way[1]
	await game._travel("the avenue", pts[0], false, func() -> Array: return [pts[0], (pts[1] - pts[0]).normalized()])
	game.truck.get_in(p)
	game.truck.set_physics_process(false)
	var s := [0.0]
	_each = func(d: float) -> void:
		s[0] = minf(s[0] + d * speed, cum[-1] - 1.0)
		var at := Traffic.along(pts, cum, s[0])
		game.truck.global_transform = Transform3D(Basis.looking_at(at[1], Vector3.UP), at[0])
		game.truck.speed = speed
	return p.truck != null


## The lanes straight on from the busiest edge that has a kilometre of them.
func _straight_way(tr: Traffic, want: float, district := "") -> Array:
	var ids := range(tr.net.lanes.size()).filter(func(i: int) -> bool: return not tr.net.lanes[i].turn)
	if district != "":
		ids = []
		for s: SignalSite in game.signals.sites:
			if s.d.district == district:
				for a: Dictionary in s.approaches:
					ids.append_array(a.lanes.map(func(l: Dictionary) -> int: return int(l.id)))
	ids.sort_custom(func(a: int, b: int) -> bool:
		var x: float = tr.net.edges[int(tr.net.lanes[a].e)].vol
		var y: float = tr.net.edges[int(tr.net.lanes[b].e)].vol
		return x > y or x == y and a < b)
	for first: int in ids.slice(0, 400):
		var pts := PackedVector3Array()
		var seen := {}
		var l := tr.lane(first)
		var far := 0.0
		while l != null and not seen.has(l.id) and far < want:
			seen[l.id] = true
			pts.append_array(l.pts)
			far += l.length
			var on: Traffic.Lane = null
			for w: Dictionary in l.next:
				if w.mv == "T":
					pts.append_array(w.pts)
					far += w.length
					on = tr.lane(w.to)
					break
			l = on
		if far < want:
			continue
		var clean := PackedVector3Array([pts[0]])
		var cum := PackedFloat32Array([0.0])
		for q in pts:
			if q.distance_to(clean[-1]) > 0.5:
				cum.append(cum[-1] + q.distance_to(clean[-1]))
				clean.append(q)
		return [clean, cum]
	return []


## In a building, at a place of its plan, looking at another.
func _inside(id: String, from: Vector3, to: Vector3, hour := 11.0) -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(hour)
	return await _in_place(id, from, to)


func _in_place(id: String, from: Vector3, to: Vector3) -> bool:
	var pl: Premises.Place = game.main.premises.find(id)
	if pl == null:
		return false
	await game.visit(pl, false)
	await _until(func() -> bool: return pl.ready, 60.0)
	p.global_position = pl.at(from.x, from.y + 0.05, from.z)
	p.velocity = Vector3.ZERO
	var d := to - from
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	return pl.ready


func _hospital() -> bool:
	return await _inside("hospital", Vector3(26, 0, 37), Vector3(74, 0, 27))


func _mall() -> bool:
	return await _inside("mall", Vector3(33, 0, 35), Vector3(110, 0, 35))


func _school() -> bool:
	return await _inside("school", Vector3(78, 0, 28), Vector3(86, 0, 60))


func _shop() -> bool:
	return await _inside("signals", Vector3(17, 0, 35), Vector3(31, 0, 20))


func _yard() -> bool:
	await _trade("sanitation")
	_set_time(9.0)
	var pl: Premises.Place = game.main.premises.find("dpw")
	await game.visit(pl, false)
	return await _until(func() -> bool: return pl.ready, 60.0)


func _tablet() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(11.0)
	await game.arrive(game.signals.sites[0], false)
	game.windows._tab = "Map"
	game.windows.show_("tablet")
	await t.frames(20)
	return game.devices.slate.up


func _phone() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(11.0)
	await game.arrive(game.signals.sites[0], false)
	p.global_position += Vector3(0, 0.3, 14)
	await t.frames(10)
	game.devices.take_phone()
	game.devices.phone.show_app("Map")
	await t.frames(20)
	return game.devices.phone.up


func _paving() -> bool:
	await _trade("paving")
	_set_time(10.0)
	var w := game.paving
	Kit.reset()
	w.take(w.make("overlay"))
	await w.go_to(w.active)
	game.truck.set_cones(true)
	if not await _until(func() -> bool: return w.lay != null and not w.rigs.is_empty(), 20.0):
		return false
	# Swept and tacked already, so that the paver, the roller and their people are there.
	w.lay.dust.fill(0.0)
	w.lay.tack.fill(1.0)
	if not await _until(func() -> bool: return w.rigs.has("paver"), 20.0):
		return false
	w.get_on(w.rigs.paver)
	return w.riding != null


func _bucket_night() -> bool:
	await _trade("power")
	_set_time(21.5)
	var w := game.power
	var play := PowerTest.new(t)
	Kit.reset()
	w.take(w.make("light_lamp"))
	w.helper.turn(true)
	await t.frames(4)
	for i in 60:
		if game.truck.raised and not game.truck.moving():
			break
		w.helper.refresh()
		if w.helper.step.is_empty():
			break
		await play.obey(w.helper.step, "light_lamp")
		await t.frames(3)
	w.helper.turn(false)
	game.windows.close()
	_set_time(21.5)
	p.face(p.rotation.y + PI, -0.12)
	return game.truck.raised


func _radio_site() -> bool:
	await _trade("radio")
	_set_time(13.0)
	var w := game.radio
	Kit.reset()
	for i in 60:
		w.take(w.make("wet_jumper"))
		if w.active.get("where", "") == w.world.sites.keys()[0]:
			break
		w.give_up()
	if not w.active.has("where"):
		return false
	await w.go_to(w.active)
	return true


func _console() -> bool:
	await _trade("dispatch")
	_set_time(17.0)
	await game.go_to_base()
	var pl: Premises.Place = game.crew.base()
	if not await _until(func() -> bool: return pl.ready and not game.devices.desks.is_empty(), 60.0):
		return false
	game.crew.arrive()
	await t.frames(30)
	if p.target and p.target.info.has("computer"):
		p.use()
	await t.frames(60)
	var c := game.crew as DispatchTrade
	for k: String in ["crash_pole", "wires"]:
		c.answer(c.ring_in(k))
	return true


## On the platform, with the city above put away.
func _metro_station() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(17.0)
	var m: Metro = game.main.metro
	var s: MetroNet.Station = m.net.stations.values()[0]
	await game._travel(s.name, MetroNet.v3(s.ways[0].p), true, func() -> Array: return game.kerbside(MetroNet.v3(s.ways[0].p)))
	var side := 3.0 if s.kind == "island" else 5.0
	await m.put(s.place(-20.0, 1.07, side), 0.0)
	var to := s.place(20.0, 1.07, side * 0.5) - p.global_position
	p.face(atan2(-to.x, -to.z), 0.0)
	return m.under


## In the cab, once the train is under way through the tunnel; the walk-through keeps driving it.
func _metro_ride() -> bool:
	await _trade("metro")
	_set_time(17.0)
	var play := MetroPlay.new(t)
	var w := game.metro
	Kit.reset()
	var j := w.make("first")
	w.take(j)
	await w.go_to(j)
	var c := w.helper as MetroCoach
	c.turn(true)
	Engine.time_scale = 4.0
	var end := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < end and not (w.seated() and w.train().v > 9.0):
		await t.frames(1)
		c.refresh()
		if c.step.is_empty():
			continue
		play.same_ += 1
		Engine.time_scale = 4.0          # walking through the cars sets it back to one
		await play._do(c)
	Engine.time_scale = 1.0
	_each = func(_d: float) -> void:
		c.refresh()
		if not c.step.is_empty() and c.step.act[0] == "notch":
			play._handle(int(c.step.act[1]))
	_after = func() -> void:
		play._let_go()
		c.turn(false)
	return w.seated() and w.train().v > 9.0


## Behind the rear loader in its yard, with a full hopper that is packed over and over.
func _crush() -> bool:
	await _trade("sanitation")
	_set_time(10.0)
	var play := TrashPlay.new(t)
	var tr: TrashTruck = game.sanitation.truck
	var k := tr.packer
	if k.type != "rear":
		return false
	if not k.pto:
		k.press("pto")
	k.throttle = true
	k.kg = 1500.0
	k.m3 = 3.2
	await play.stand_by(tr.to_global(Vector3(0.4, 1.0, 5.0)), tr.to_global(Vector3(1.4, 0.0, 6.6)))
	var n := 0
	for kind: String in ["bag", "bag_white", "carton", "bag", "bottles", "chair", "bag_white", "bag", "bin", "bag"]:
		var i := TrashItem.make(kind, n * 7 + 2)
		tr._loose().add_child(i)
		i.global_position = tr.to_global(Vector3(-0.55 + 0.36 * (n % 4), 1.4, 5.4))
		tr.toss(i)
		n += 1
		for q in 40:
			await t.get_tree().physics_frame
	k.press("pack")
	return k.hopper.size() > 5


## Beside a street with a whole flagging zone on it, and both flaggers at work.
func _work_zone() -> bool:
	await _trade("zone")
	_set_time(10.0)
	var c := game.zone
	Kit.reset()
	var j := c.make("flag")
	if not j.has("edge"):
		return false
	c.take(j)
	await c.go_to(j)
	if not await _until(func() -> bool: return c.zone != null and c.zone.flags != null, 20.0):
		return false
	var from := c.at_(-14.0, float(c.zone.g.kerb) + 1.6)
	var to := c.at_(20.0, 0.0) - from
	from.y = game.main.world.ground(from) + 0.1
	_stand(from, atan2(-to.x, -to.z), -0.03)
	return true


## On the sidewalk beside the beacon of a school zone while children come, at dusk so that its lamps glow.
func _school_zone() -> bool:
	if game.trade != "signal":
		await _trade("signal")
	var z: SchoolZones = game.main.school_zones
	if z.ways.is_empty():
		return false
	var w := z.ways[0]
	_set_time((SchoolDays.bells(w.zone.id).start - 25) / 60.0)
	var b := w.post.global_transform
	var at := b * Vector3(1.5, 0, 22.0)
	await game._travel("the school", at, false, func() -> Array: return [at, -b.basis.z])
	_stand(at, b.basis.get_euler().y, 0.04)
	return true


## The same without any of it, as a map without zones would be: what they cost is the difference.
func _school_zone_dark() -> bool:
	if not await _school_zone():
		return false
	var z: SchoolZones = game.main.school_zones
	var tr: Traffic = game.main.traffic
	var hold := [tr.schools, tr.zoned]
	z.set_process(false)
	z.on = 0
	for w in z.ways:
		w.on = false
		w.post.wanted = false
		w.post.show_(0.0)
	tr.schools = null
	game.peds.schools = null
	_after = func() -> void:
		z.set_process(true)
		tr.schools = hold[0]
		game.peds.schools = z
	return true


## On the sidewalk of a block that is being ticketed, cars along both curbs.
func _parking() -> bool:
	await _trade("parking")
	_set_time(10.4)
	var c := game.enforcement
	var j := c.make("meters")
	if not j.has("edge"):
		return false
	c.take(j)
	await c.go_to(j)
	var q := c.present()
	if q.is_empty() or not await _until(func() -> bool: return not c.street.bodies.is_empty(), 20.0):
		return false
	var of := c.stands(q[0])
	var from: Vector3 = of * Vector3(float(q[0].face) * 2.6, 0.5, 5.0)
	var to: Vector3 = of * Vector3(0, 0.5, -20.0) - from
	from.y = game.main.world.ground(from, from.y, from.y + 2.0) + 0.1
	_stand(from, atan2(-to.x, -to.z), -0.03)
	return true


## At the desk of a train that stands in a station, where the platform cameras draw their pictures.
func _metro_desk() -> bool:
	if not await _metro_ride():
		return false
	var w := game.metro
	var c := w.helper as MetroCoach
	var play := MetroPlay.new(t)
	Engine.time_scale = 4.0
	var end := Time.get_ticks_msec() + 90000
	while Time.get_ticks_msec() < end and not (w.train().v == 0.0 and not w.train().at_stop().is_empty()):
		await t.frames(1)
		c.refresh()
		if not c.step.is_empty():
			play.same_ += 1
			await play._do(c)
	Engine.time_scale = 1.0
	_each = Callable()
	return w.train().v == 0.0


## Behind the plow with snow coming down: along the street the job begins in.
func _snow_storm() -> bool:
	await _trade("snow")
	var w := game.snow
	Kit.reset()
	w.take(w.make("storm"))
	await w.go_to(w.active)
	if w.route == null or w.route.jobs.is_empty():
		return false
	var j: Dictionary = w.route.jobs[0]
	var l := w.route.length(j)
	var y := w.truck
	y.get_in(p)
	y.set_physics_process(false)
	var s := [0.0]
	_each = func(d: float) -> void:
		s[0] = fmod(s[0] + d * 9.0, l)
		var at := w.route.along(j, s[0])
		y.global_transform = Transform3D(Basis.looking_at(at[1], Vector3.UP), at[0])
		y.speed = 9.0
	return p.truck != null and game.winter.on


## Along a curb full of leaves with everything running, and the leaves always there again.
func _sweeper(what := "leaves") -> bool:
	await _trade("sweep")
	var w := game.sweep
	Kit.reset()
	w._rng.seed = 4 if what == "leaves" else 8
	w.take(w.make(what))
	await w.go_to(w.active)
	if w.route == null or w.route.jobs.is_empty():
		return false
	var j: Dictionary = w.route.jobs[0]
	var l := w.route.length(j)
	var y := w.truck
	if y.driver == null:
		y.get_in(p)
	y.set_physics_process(false)
	for k: String in ["brooms", "head", "fan", "water"]:
		if not y.get(k):
			y.push(k)
	var fresh := w.route.curb(j).cells.duplicate()
	var s := [0.0]
	_each = func(d: float) -> void:
		s[0] += d * minf(4.0, y.good)
		if s[0] > l:
			s[0] = 0.0
			w.route.curb(j).cells = fresh.duplicate()
		y.load_ = minf(y.load_, y.room * 0.7)
		y.tank = y.cask * 0.8
		var at := w.route.along(j, s[0])
		y.global_transform = Transform3D(Basis.looking_at(at[1], Vector3.UP), at[0])
		y.speed = 4.0
		y.work()
	return p.truck != null and w.work.on()


## The small one in a lane for bicycles behind posts, downtown.
func _small_sweeper() -> bool:
	return await _sweeper("bikes")


## A street under water in the rain, both ends of it closed, and the hose in the hand.
func _flood() -> bool:
	await _trade("sweep")
	var w := game.sweep
	w.give_up()
	Kit.reset()
	w._rng.seed = 4
	w.take(w.make("flood"))
	await w.go_to(w.active)
	for i in w.active.items.size():
		w.active.info.up[i] = true
	w.storm._all_items()
	w.storm._shut()
	await w.go_to(w.active)
	w.storm.grab("hose")
	var at := w.storm.focus()
	var from := at + w.storm.way(w.active.edge, 0, w.active.s) * 9.0
	p.global_position = Vector3(from.x, at.y + 0.3, from.z)
	var d := at - p.global_position
	p.face(atan2(-d.x, -d.z), -0.12)
	return w.storm._up and w.storm.stage() == "drains"


## A blocked drain in the rain, the boom of the vacuum truck out and its tube in the hands.
func _drains() -> bool:
	await _trade("sweep")
	var w := game.sweep
	w.give_up()
	Kit.reset()
	w._rng.seed = 5
	w.take(w.make("drains"))
	await w.go_to(w.active)
	w.active.info.drains[0].rake = 0
	w.storm.grab("hose")
	var d: Dictionary = w.active.drains[0]
	var from := w.storm.by_curb(d.e, d.side, d.s, 1.4)
	p.global_position = Vector3(from.x, d.at.y + 0.3, from.z)
	await t.frames(300)
	return w.storm._up and w.truck is VacTruck and not (w.truck as VacTruck).rested()


## A room on fire with the line charged and the nozzle open.
func _room_fire() -> bool:
	await _trade("engine")
	_set_time(11.0)
	var play := EnginePlay.new(t)
	var e := game.engine
	Kit.reset()
	await game.visit(e.base(), true)
	await t.frames(20)
	e.take(e.make("room_fire"))
	e.helper.turn(true)
	var c: EngineCoach = e.helper
	var last := ""
	var same := 0
	var end := Time.get_ticks_msec() + 240000
	while Time.get_ticks_msec() < end:
		await t.frames(3)
		c.refresh()
		if c.step.is_empty():
			continue
		if c.step.act[0] == "spray":
			break
		same = same + 1 if c.step.id == last else 0
		last = c.step.id
		await play._do(c, same)
	if c.step.is_empty() or c.step.act[0] != "spray":
		print("  no water yet, at %s" % last)
		return false
	await play._walk_to(c.where(), 3.0)
	play._face(c.where())
	p.hands.squeeze_override = true
	_after = func() -> void:
		p.hands.squeeze_override = false
		e.helper.turn(false)
	return true


# ---------------------------------------------------------------- memory

## One building after another, all over the city: what is held must level off and not climb with every visit.
const ROUND := ["hospital", "school", "mall", "factory", "hotel", "apartments", "retail", "restaurant", "headquarters", "signals", "dpw", "power", "bus", "station_2", "life", "metro", "store_1", "city_school", "midrise", "fuel_4", "store_2", "hospital", "street"]

func _visit() -> Array:
	var rows := []
	var note := func(id: String) -> void:
		await _loaded()
		await _wait(2.0)
		var m := {"id": id, "up": game.main.premises.places.filter(func(q: Premises.Place) -> bool: return q.root != null).size()}
		for k: Array in [["video_mb", Performance.RENDER_VIDEO_MEM_USED], ["texture_mb", Performance.RENDER_TEXTURE_MEM_USED], ["buffer_mb", Performance.RENDER_BUFFER_MEM_USED], ["static_mb", Performance.MEMORY_STATIC]]:
			m[k[0]] = Performance.get_monitor(k[1]) / 1048576.0
		m.nodes = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		m.resources = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
		m.merge(memory())
		rows.append(m)
		print("VISIT %s video %5.0f (pictures %5.0f, shapes %5.0f)  memory %5.0f  held %5.0f  %d buildings up, %d nodes, %d resources" % [id.rpad(14), m.video_mb, m.texture_mb, m.buffer_mb, m.static_mb, m.get("held_mb", 0.0), m.up, m.nodes, m.resources])
		if GameState.args.has("held"):
			_held()
	await _corner(20, 11.0)
	await note.call("street")
	var round_: Array = str(GameState.args.places).split(",") if GameState.args.has("places") else ROUND
	for id: String in round_:
		if id == "street":
			await _corner(20, 11.0)
		elif id == "metro":
			await _metro_station()
		else:
			var pl: Premises.Place = game.main.premises.find(id)
			if pl == null:
				continue
			await game.visit(pl, false)
			await _until(func() -> bool: return pl.ready, 60.0)
			var d := pl.door()
			p.global_position = d + (pl.at(pl.d.size[0] / 2.0, 0.0, pl.d.size[1] / 2.0) - d).normalized() * 3.0 + Vector3(0, 0.1, 0)
		await note.call(id)
	var most: float = Premises.MOST[clampi(Graphics.matches(), 0, 3)]
	var top: float = rows.map(func(m: Dictionary) -> float: return m.video_mb).max()
	if DisplayServer.get_name() != "headless":
		t.ok(top < most, "video memory stays under %.0f MB, %.0f at most" % [most, top])
	return rows


## What the pictures the renderer keeps for itself take, by turning one thing off at a time. Those are most of what a
## high preset holds: the frame in several layers, the shadows, the light that is thrown back.
## What the flashers over STOP signs cost, before the one that has the most to draw: they are taken away and brought back in turn.
func _flashers() -> Dictionary:
	var all: Beacons = game.main.beacons
	_set_time(14.0, SkyDome.CLOUDY)
	var most: Beacon = all.list[0]
	for b in all.list:
		if b.d.hangers.size() * 100 + b.lamps.size() > most.d.hangers.size() * 100 + most.lamps.size():
			most = b
	var ap: Dictionary = most.d.approaches[0]
	var h := Vector3(ap.heading[0], 0, ap.heading[1])
	_stand(Vector3(ap.stop[0], ap.stop[1], ap.stop[2]) - h * 4.0, atan2(-h.x, -h.z), 0.25)
	await _loaded()
	await _wait(WARM)
	for n: Node in [game, game.main.traffic, game.peds, game.signals, game.main.premises]:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var sums := {true: [], false: []}
	var r := {"at": most.d.name, "drawn": all.views.size()}
	for i in 16:
		var there := i % 2 == 0
		all.visible = there
		all.process_mode = Node.PROCESS_MODE_INHERIT if there else Node.PROCESS_MODE_DISABLED
		await _wait(0.6)
		var one := [0.0, 0.0, 0.0, 0.0, 0.0]
		for k in 150:
			await t.get_tree().process_frame
			var now := [RenderingServer.viewport_get_measured_render_time_gpu(_vp), RenderingServer.viewport_get_measured_render_time_cpu(_vp), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]
			for q in 5:
				one[q] += now[q] / 150.0
		if i > 1:
			sums[there].append(one)
	for there: bool in sums:
		for k in 5:
			var list: Array = sums[there].map(func(q: Array) -> float: return q[k])
			list.sort()
			r["%s_%s" % [["gpu_ms", "cpu_ms", "script_ms", "draws", "tris"][k], "with" if there else "without"]] = list[list.size() / 2]
	all.visible = true
	all.process_mode = Node.PROCESS_MODE_INHERIT
	print("FLASHERS ", r)
	return r


## What it costs that signals on wires swing. At the one with the most heads and in a street where all stands still, the
## signals are put up in turn as they are and as if there were no wind.
func _swing() -> Dictionary:
	if game.trade != "signal":
		await _trade("signal")
	_set_time(14.0, SkyDome.CLOUDY)
	var most: SignalSite = null
	var count := func(s: SignalSite) -> int: return s.d.heads.filter(func(q: Dictionary) -> bool: return q.mount == "span").size()
	for s in game.signals.sites:
		if most == null or count.call(s) > count.call(most):
			most = s
	await game.arrive(most, false)
	var ap: Dictionary = most.approaches[0]
	var h := Vector3(ap.heading[0], 0, ap.heading[1])
	_stand(Vector3(ap.stop[0], ap.stop[1], ap.stop[2]) - h * 10.0 + h.cross(Vector3.UP) * 8.0, atan2(-h.x, -h.z), 0.2)
	await _loaded()
	await _wait(WARM)
	for n: Node in [game, game.main.traffic, game.peds, game.signals, game.main.premises]:
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var near := game.signals.sites.filter(func(s: SignalSite) -> bool: return s.d.style == "span" and game.signals.views.has(s.id))
	var sums := {true: [], false: []}
	var r := {"signals": near.size(), "heads": count.call(most)}
	for i in 16:
		Wind.on = i % 2 == 0
		for s: SignalSite in near:
			game.signals.rebuild(s)
		await _wait(0.6)
		var one := [0.0, 0.0, 0.0, 0.0]
		for k in 150:
			await t.get_tree().process_frame
			for q: Array in [[0, RenderingServer.viewport_get_measured_render_time_gpu(_vp)], [1, RenderingServer.viewport_get_measured_render_time_cpu(_vp)], [2, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)], [3, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)]]:
				one[q[0]] += q[1] / 150.0
		if i > 1:
			sums[Wind.on].append(one)
	for on: bool in sums:
		for k in 4:
			var list: Array = sums[on].map(func(q: Array) -> float: return q[k])
			list.sort()
			r["%s_%s" % [["gpu_ms", "cpu_ms", "draws", "tris"][k], "swings" if on else "still"]] = list[list.size() / 2]
	# Putting one up, all of it at once.
	for on: bool in [true, false]:
		Wind.on = on
		var from := Time.get_ticks_usec()
		for i in 6:
			SiteView.new(most).free()
		r["build_ms_%s" % ("swings" if on else "still")] = (Time.get_ticks_usec() - from) / 6000.0
	Wind.on = true
	# And drawing it again because a head on a wire was aimed.
	var hi: int = most.d.heads.find_custom(func(q: Dictionary) -> bool: return q.mount == "span")
	var v := SiteView.new(most)
	var us := 0
	for i in 6:
		most.turned[hi] = 0.3 if i % 2 == 0 else 0.0
		var from := Time.get_ticks_usec()
		var to := SiteView.new(most, false, v)
		us += Time.get_ticks_usec() - from
		v.free()
		v = to
	v.free()
	most.turned.erase(hi)
	r.aim_ms = us / 6000.0
	print("SWING ", r)
	return r


func _pictures() -> Dictionary:
	await _corner(20, 21.0)
	await _loaded()
	var mb := func() -> float: return Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0
	var r := {"all": mb.call()}
	print("PICTURES  all %.0f MB, video %.0f" % [r.all, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	# The renderer lets go of a picture it no longer needs only when the frame changes its size.
	var settle := func() -> void:
		GameState.apply()
		var vp := t.get_tree().root.get_viewport()
		var full: float = vp.scaling_3d_scale
		vp.scaling_3d_scale = 0.5
		await t.frames(4)
		vp.scaling_3d_scale = full
		await t.frames(16)
	for k: String in Graphics.LEVELS:
		var was: int = GameState.get(k)
		if k == "view_chunks":
			continue
		var from: float = mb.call()
		GameState.set(k, 0)
		await settle.call()
		r[k] = from - mb.call()
		GameState.set(k, was)
		await settle.call()
		print("PICTURES  %s %d -> 0: %.1f MB, and %.1f back on" % [k.rpad(16), was, r[k], mb.call() - from])
	t.get_window().size = Vector2i(960, 540)
	await t.frames(20)
	r.quarter = mb.call()
	t.get_window().size = Vector2i(1920, 1080)
	await t.frames(20)
	print("PICTURES  in a window a quarter the size: %.0f MB" % r.quarter)
	for v: Viewport in t.get_tree().root.find_children("*", "SubViewport", true, false):
		print("PICTURES  screen %s of %s" % [v.size, v.get_parent().name])
	return r


## What it does to the frames when a building goes up in the distance: the first time, and again after it was taken down.
func _back() -> Dictionary:
	var pl: Premises.Place = game.main.premises.find(str(GameState.args.get("places", "hotel")))
	_set_time(11.0)
	var mid := pl.at(pl.d.size[0] / 2.0, 0.0, pl.d.size[1] / 2.0)
	var out_ := (Vector3(0, mid.y, 0) - mid).normalized()
	var r := {}
	for what: String in ["first", "again"]:
		p.global_position = mid + out_ * 900.0 + Vector3(0, 40, 0)
		p.velocity = Vector3.ZERO
		# To the building, so that every run draws the same.
		p.face(atan2(out_.x, out_.z), -0.05)
		p.process_mode = Node.PROCESS_MODE_DISABLED
		await _wait(1.0)
		await _loaded()
		t.ok(not pl.ready, "it is down from far away")
		var on := 900.0
		while pl.gap(p.global_position) > Premises.BUILD + 8.0:
			on -= 4.0
			p.global_position = mid + out_ * on + Vector3(0, 40, 0)
		await _wait(1.0)
		await _loaded()
		p.global_position -= out_ * 14.0
		var began := Time.get_ticks_msec()
		r[what] = await _watch(float(GameState.args.get("seconds", 12.0)))
		t.ok(await _until(func() -> bool: return pl.ready, 60.0), "it is up")
		print("BACK %s %s: a frame %.1f ms, slowest hundredth %.1f, worst %.1f, %d over 33 ms, up within %.1f s" % [pl.id, what, r[what].frame_ms, r[what].low1_ms, r[what].worst_ms, r[what].over_33ms, (Time.get_ticks_msec() - began) / 1000.0])
		p.global_position = mid + out_ * 60.0
		await _wait(2.0)
	p.process_mode = Node.PROCESS_MODE_INHERIT
	return r


## Whose shapes are held: everything in the tree that is drawn, each mesh counted once, by the part of the game it is in.
func _held() -> void:
	var by := {}
	var seen := {}
	var many := {}
	for g: Node in t.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var l: Array = []
		if g is MeshInstance3D and g.mesh:
			l = [g.mesh]
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			l = [g.multimesh.mesh]
		var up: Node = g
		while up.get_parent() and not up.get_parent() in [game, game.main, game.main.world, game.main.premises, t.get_tree().root]:
			up = up.get_parent()
		var key := (_name_of(up.get_parent()) if up.get_parent().get_script() else "root") + "/" + (_name_of(up) if up.get_script() else ("square" if up.get_parent() == game.main.world else str(up.name)))
		for m: Mesh in l:
			many[key] = many.get(key, 0) + 1
			if seen.has(m):
				continue
			seen[m] = true
			var n := 0.0
			if m is ArrayMesh:
				for i in m.get_surface_count():
					var f: int = m.surface_get_format(i)
					var each := 12 + (8 if f & Mesh.ARRAY_FORMAT_NORMAL else 0) + (4 if f & Mesh.ARRAY_FORMAT_COLOR else 0) + (8 if f & Mesh.ARRAY_FORMAT_TEX_UV else 0) + (8 if f & Mesh.ARRAY_FORMAT_TEX_UV2 else 0)
					for c in 4:
						if f & (Mesh.ARRAY_FORMAT_CUSTOM0 << c):
							each += 16
					n += m.surface_get_array_len(i) * each + m.surface_get_array_index_len(i) * 4
			if not by.has(key):
				by[key] = [0, 0.0]
			by[key][0] += 1
			by[key][1] += n / 1048576.0
	var keys := by.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return by[a][1] > by[b][1])
	var all := 0.0
	for k: String in keys:
		all += by[k][1]
	print("  HELD %.0f MB of shapes can be found, %d of them" % [all, seen.size()])
	for k: String in keys.slice(0, 12):
		print("  HELD %s %6.1f MB in %d shapes, shown %d times" % [k.rpad(44), by[k][1], by[k][0], many[k]])
	var ports := t.get_tree().root.find_children("*", "SubViewport", true, false).map(func(v: SubViewport) -> String: return "%s %s" % [_name_of(v.get_parent()) if v.get_parent().get_script() else str(v.get_parent().name), v.size])
	print("  HELD screens within the picture: ", ports)

## What the system says this program holds, in MB: now, and the most so far. On a Mac that is the footprint, with what
## the graphics card has of the same memory in it.
static func memory() -> Dictionary:
	var said := []
	var id := str(OS.get_process_id())
	match OS.get_name():
		"macOS":
			OS.execute("footprint", [id], said)
			var by := {"KB": 1.0 / 1024.0, "MB": 1.0, "GB": 1024.0}
			var r := {}
			for l: String in "".join(said).split("\n"):
				var w := l.strip_edges().split(" ", false)
				if w.size() == 3 and w[0].begins_with("phys_footprint"):
					r["held_most_mb" if "peak" in w[0] else "held_mb"] = float(w[1]) * by.get(w[2], 0.0)
			return r
		"Linux":
			var r := {}
			for l: String in FileAccess.get_file_as_string("/proc/self/status").split("\n"):
				if l.begins_with("VmRSS:") or l.begins_with("VmHWM:"):
					r["held_mb" if l.begins_with("VmRSS") else "held_most_mb"] = float(l.split(":")[1]) / 1024.0
			return r
		"Windows":
			OS.execute("powershell", ["-NoProfile", "-Command", "$p = Get-Process -Id %s; \"$($p.WorkingSet64) $($p.PeakWorkingSet64)\"" % id], said)
			var w := "".join(said).strip_edges().split(" ")
			if w.size() == 2:
				return {"held_mb": float(w[0]) / 1048576.0, "held_most_mb": float(w[1]) / 1048576.0}
	return {}


## Before anything is begun: only the title and the city behind it.
func title() -> void:
	await game.title()
	await t.frames(120)
	out.title = memory()
	print("PERF at the title: %s" % [out.title])


# ---------------------------------------------------------------- watching

func _until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await t.get_tree().process_frame
	return false


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		await t.get_tree().process_frame


## Every square, building and lawn that is going to be there is there.
func _loaded() -> void:
	await t.frames(3)
	var w: World = game.main.world
	await _until(func() -> bool: return w.settled(1) and w.idle() and w._done.is_empty() and game.main.premises.settled() and w.grass.settled() and game.signals._pending.is_empty(), 60.0)


## What has joined the tree since the last frame, for the frames that come late.
var _added: Array[Node] = []

func _note(n: Node) -> void:
	_added.append(n)


func _tally() -> String:
	var by := {}
	for n in _added:
		if is_instance_valid(n) and n.get_parent() and not n.get_parent() in _added:
			var k := _name_of(n) if n.get_script() else n.get_class()
			k += " of " + (_name_of(n.get_parent()) if n.get_parent().get_script() else str(n.get_parent().name))
			by[k] = by.get(k, 0) + 1
	return str(by)


## Shaders made ready since the start: for the canvas, meshes, surfaces, draws and specializations.
static func _pipes() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(m: Performance.Monitor) -> int: return int(Performance.get_monitor(m)))


func _watch(seconds: float) -> Dictionary:
	var ms := PackedFloat32Array()
	var sum := {}
	var top := {}
	var n := 0
	var fixed := Engine.get_physics_frames()
	var fixed_us := 0.0
	var end := Time.get_ticks_usec() + int(seconds * 1.0e6)
	var was := Time.get_ticks_usec()
	var hits := 0
	var late := []
	var pipes := _pipes()
	_added.clear()
	t.get_tree().node_added.connect(_note)
	while was < end:
		await t.get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - was) / 1000.0
		was = now
		ms.append(dt)
		if dt > 33.4:
			hits += 1
			if ms.size() > 1:
				var up: Array = game.main.premises.places.filter(func(q: Premises.Place) -> bool: return q.root != null and not q.ready).map(func(q: Premises.Place) -> String: return q.id)
				late.append([dt, (now - end) / 1.0e6 + seconds, " (building %s)" % ", ".join(up) if not up.is_empty() else "", "%d nodes in %s, pipelines %s" % [_added.size(), _tally(), range(5).map(func(i: int) -> int: return _pipes()[i] - pipes[i])]])
		_added.clear()
		pipes = _pipes()
		if _each.is_valid():
			_each.call(minf(dt / 1000.0, 0.1))
		# The scripts of the frame before: this runs ahead of this frame's.
		var row := {
			"script_ms": maxf(0.0, (_last.at - _first.at) / 1000.0),
			"draw_cpu_ms": RenderingServer.viewport_get_measured_render_time_cpu(_vp) + RenderingServer.get_frame_setup_time_cpu(),
			"gpu_ms": RenderingServer.viewport_get_measured_render_time_gpu(_vp),
			"draws": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			"shadow_draws": RenderingServer.viewport_get_render_info(_vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			"tris": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			"objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		}
		if _last.fixed > _first.fixed:
			fixed_us = maxf(fixed_us, float(_last.fixed - _first.fixed))
		for k: String in row:
			sum[k] = sum.get(k, 0.0) + row[k]
			top[k] = maxf(top.get(k, 0.0), row[k])
		n += 1
	ms = ms.slice(1)
	var all := 0.0
	for x in ms:
		all += x
	ms.sort()
	var slow := ms.slice(int(ms.size() * 0.99))
	var low := 0.0
	for x in slow:
		low += x
	var r := {
		"frames": ms.size(), "frame_ms": all / ms.size(), "low1_ms": low / maxi(1, slow.size()), "worst_ms": ms[-1], "over_33ms": hits,
		"physics_script_ms_max": fixed_us / 1000.0, "physics_ms": Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		"physics_steps": Engine.get_physics_frames() - fixed,
		"draws_max": top.draws, "tris_max": top.tris, "script_ms_max": top.script_ms,
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"static_mb": Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, "video_mb": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		"texture_mb": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, "buffer_mb": Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0,
		"bodies": Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS),
	}
	for k: String in sum:
		r[k] = sum[k] / n
	t.get_tree().node_added.disconnect(_note)
	late.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	if not late.is_empty():
		print("  LATE ", "\n        ".join(late.slice(0, 8).map(func(l: Array) -> String: return "%d ms at %.1f s%s, %s" % l)))
	return r


var _headed := false

func _say(s: String, r: Dictionary) -> void:
	const COLS := [["frame_ms", 2], ["low1_ms", 1], ["worst_ms", 0], ["script_ms", 2], ["draw_cpu_ms", 2], ["gpu_ms", 2], ["draws", 0], ["shadow_draws", 0], ["tris", 0], ["objects", 0], ["nodes", 0], ["orphans", 0], ["static_mb", 0], ["video_mb", 0], ["held_mb", 0], ["held_most_mb", 0], ["load_ms", 0]]
	if not _headed:
		_headed = true
		var head := "PERF " + "scene".rpad(17)
		for c: Array in COLS:
			head += str(c[0]).lpad(13)
		print(head)
	var line := "PERF " + s.rpad(17)
	for c: Array in COLS:
		line += String.num(r.get(c[0], 0.0), c[1]).lpad(13)
	print(line)


## How long a detailed square takes to make on a worker thread, and to put in on the main one.
func _chunks() -> Dictionary:
	var w: World = game.main.world
	var k := w.key_at(p.global_position)
	var made := []
	var put := []
	for i in 9:
		var q := k + Vector2i(i % 3 - 1, i / 3 - 1)
		if not w._far_index.has(q):
			continue
		var t0 := Time.get_ticks_usec()
		var n := w._near_node(q)
		var t1 := Time.get_ticks_usec()
		t.add_child(n)
		for l: Dictionary in n.get_meta("labels"):
			n.add_child(w._label(l))
		put.append((Time.get_ticks_usec() - t1) / 1000.0)
		made.append((t1 - t0) / 1000.0)
		n.free()
	var mean := func(l: Array) -> float: return l.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxi(1, l.size())
	var r := {"make_ms": mean.call(made), "make_ms_max": made.max(), "put_ms": mean.call(put), "put_ms_max": put.max()}
	print("PERF a square of the map: %s" % [r])
	return r


## How long the pieces of a signal take: each is done in a frame of its own.
func _sites() -> Dictionary:
	var took := {"start": [], "pole": [], "cabinet": []}
	var time := func(k: String, what: Callable) -> Variant:
		var from := Time.get_ticks_usec()
		var x: Variant = what.call()
		took[k].append((Time.get_ticks_usec() - from) / 1000.0)
		return x
	for s: SignalSite in game.signals.sites.slice(0, 40):
		var v: SiteView = time.call("start", func() -> SiteView:
			var n := SiteView.new(s, true)
			t.add_child(n)
			return n)
		while not time.call("pole", v.more):
			OS.delay_usec(3000)              # as between two frames
		var c: Cabinet3D = time.call("cabinet", func() -> Cabinet3D:
			var n := Cabinet3D.new(s)
			t.add_child(n)
			return n)
		v.free()
		c.free()
	var r := {}
	for k: String in took:
		if not took[k].is_empty():
			took[k].sort()
			r[k + "_ms"] = took[k][took[k].size() / 2]
			r[k + "_ms_99"] = took[k][int(took[k].size() * 0.99)]
			r[k + "_ms_max"] = took[k][-1]
	print("PERF a signal: %s" % [r])
	return r


# ---------------------------------------------------------------- where it goes

## What each script takes in a frame: every node's work is done here for a while instead, by the clock.
func _who() -> void:
	var list: Array[Node] = []
	var fixed: Array[Node] = []
	for n: Node in t.get_tree().root.find_children("*", "", true, false):
		if n == t or n is Clock or n.get_script() == null or not n.can_process():
			continue
		if n.is_processing() and n.has_method("_process"):
			list.append(n)
		if n.is_physics_processing() and n.has_method("_physics_process"):
			fixed.append(n)
	for n in list:
		n.set_process(false)
	var took := {}               # name: [microseconds in each frame, how many calls]
	const FRAMES := 240
	for i in FRAMES:
		await t.get_tree().process_frame
		for n in list:
			if not is_instance_valid(n) or not n.is_inside_tree():
				continue
			var k: String = _name_of(n)
			if not took.has(k):
				took[k] = [PackedInt32Array(), 0]
				took[k][0].resize(FRAMES)
			var t0 := Time.get_ticks_usec()
			n._process(1.0 / 60.0)
			took[k][0][i] += Time.get_ticks_usec() - t0
			took[k][1] += 1
	for n in list:
		if is_instance_valid(n):
			n.set_process(true)
	for n in fixed:
		if is_instance_valid(n):
			n.set_physics_process(false)
	for i in FRAMES:
		await t.get_tree().physics_frame
		for n in fixed:
			if not is_instance_valid(n) or not n.is_inside_tree():
				continue
			var k: String = _name_of(n) + " (60 a second)"
			if not took.has(k):
				took[k] = [PackedInt32Array(), 0]
				took[k][0].resize(FRAMES)
			var t0 := Time.get_ticks_usec()
			n._physics_process(1.0 / 60.0)
			took[k][0][i] += Time.get_ticks_usec() - t0
			took[k][1] += 1
	for n in fixed:
		if is_instance_valid(n):
			n.set_physics_process(true)
	# Without the slowest three in a hundred: on a busy computer those are what else it was doing.
	var mean := {}
	for k: String in took:
		var us: PackedInt32Array = took[k][0]
		us.sort()
		var sum := 0
		for i in int(FRAMES * 0.97):
			sum += us[i]
		mean[k] = sum / 1000.0 / int(FRAMES * 0.97)
	var names := took.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return mean[a] > mean[b])
	for k: String in names.slice(0, 16):
		print("  WHO %s  %.3f ms a frame, one in twenty over %.2f, at most %.2f, %d of them" % [k.rpad(34), mean[k], took[k][0][int(FRAMES * 0.95)] / 1000.0, took[k][0][-1] / 1000.0, roundi(took[k][1] / float(FRAMES))])


## What each trade's scripts take at a job of each of its kinds, the truck there and the tools out. `--places=` picks trades.
func _trades() -> void:
	var want := str(GameState.args.get("places", ",".join(game.crews.keys()))).split(",")
	for id: String in want:
		await _trade(id)
		_set_time(14.0)
		var c: Crew = game.crews[id]
		var kinds: Array = c.kinds().keys()
		for i in mini(int(GameState.args.get("kinds", 2)), kinds.size()):
			Kit.reset()
			var j := c.make(kinds[i])
			if j.is_empty():
				continue
			c.take(j)
			await c.go_to(j)
			await _loaded()
			await _wait(2.0)
			var r := await _watch(float(GameState.args.get("seconds", 5.0)))
			out["%s_%s" % [id, kinds[i]]] = r
			_say("%s %s" % [id, kinds[i]], r)
			await _who()
			c.give_up()


static func _name_of(n: Node) -> String:
	var s: Script = n.get_script()
	return str(s.get_global_name()) if s.get_global_name() != &"" else s.resource_path.get_file() + ":" + n.get_class()


## What each part of the picture adds: hidden one at a time.
func _draws() -> void:
	var w: World = game.main.world
	var parts := {}
	var add := func(k: String, n: Node) -> void:
		if not parts.has(k):
			parts[k] = []
		if n.visible:
			parts[k].append(n)
	for k: Vector2i in w._far:
		if w._far[k] is Node3D:
			add.call("far squares", w._far[k])
	for k: Vector2i in w._near:
		if w._near[k] is Node3D:
			for c: Node in w._near[k].get_children():
				if c is MultiMeshInstance3D:
					add.call("prefab " + _prefab(w, c), c)
					add.call("ALL prefabs", c)
				elif c is MeshInstance3D:
					add.call("near ground" if c.get_index() == 0 else ("near lines" if c.name == "Lines" else "near buildings"), c)
				elif c is Node3D and not c is StaticBody3D:
					add.call("street lights" if c.name == "Lights" or c.is_in_group("street_light") else "labels", c)
	for n: Node in game.main.get_children() + game.get_children():
		if n is Node3D and n != w and n != game and n != p and not n is WorldEnvironment:
			add.call(_name_of(n) if n.get_script() else n.get_class(), n)
	for k: Vector2i in w.grass._tiles:
		if w.grass._tiles[k] is Node:
			add.call("grass", w.grass._tiles[k])
	if game.truck is TrashTruck and game.truck.rig:
		for n: Node in game.truck.rig.things.get_children():
			if n is Node3D:
				add.call("things in the hopper", n)
		for q in game.truck.rig.crush.pieces:
			if is_instance_valid(q.node):
				add.call("pieces in the hopper", q.node)
	add.call("the sun", game.main.sky._sun)
	var base := await _count()
	var rows := []
	for k: String in parts:
		if parts[k].is_empty():
			continue
		for n: Variant in parts[k]:
			if is_instance_valid(n):
				n.visible = false
		var now := await _count()
		for n: Variant in parts[k]:
			if is_instance_valid(n):
				n.visible = true
		rows.append([k, base[0] - now[0], base[1] - now[1], base[2] - now[2], parts[k].size()])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	print("  DRAWS all: %d draws, %d triangles, %.2f ms" % base)
	for r: Array in rows.slice(0, 26):
		print("  DRAWS %s  %5d draws  %8d triangles  %.2f ms, %d nodes" % [str(r[0]).rpad(28), r[1], r[2], r[3], r[4]])


func _prefab(w: World, n: MultiMeshInstance3D) -> String:
	for k: String in w._prefabs:
		if w._prefabs[k] == n.multimesh.mesh:
			return k
	return "?"


func _count() -> Array:
	await t.frames(4)
	var a := [0.0, 0.0, 0.0]
	for i in 6:
		await t.frames(1)
		a[0] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) / 6.0
		a[1] += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 6.0
		a[2] += RenderingServer.viewport_get_measured_render_time_gpu(_vp) / 6.0
	return a
