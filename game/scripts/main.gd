extends Node3D
## Opens the map, then hands over to the game, a test or a picture run.

var world: World
var sky: SkyDome
var signals: Signals
var school_zones: SchoolZones
var crossings: Crossings
var beacons: Beacons
var stop_lights: StopLights
var traffic: Traffic
var railway: Railway
var premises: Premises
var dress: BaseDress
var metro := Metro.new()
var missed := ""                     # the map that was asked for and could not be opened
var map: Dictionary
var foci := Foci.new()               # where the city runs besides: see Party


## Moves the middle of everything that follows the player.
func focus_on(p: Vector3, facing := Vector3.FORWARD) -> void:
	world.focus = p
	signals.focus = p
	traffic.focus = p
	traffic.facing = facing
	premises.focus = p
	world.grass.focus = p


func _ready() -> void:
	if GameState.args.has("gear"):
		add_child(load("res://scripts/tests/gear_shots.gd").new())
		return
	if GameState.args.has("smoke") and GameState.args.has("pack"):
		# The check of a map that is a download of its own: tools/smoke.mjs --pack.
		Maps.home = GameState.args.own
		var why := MapPacks.install(GameState.args.pack, func(_far: float) -> bool: return true)
		if why != "":
			print("The pack was refused: ", why)
			get_tree().quit(1)
			return
		GameState.map_id = MapPacks.look(GameState.args.pack).id
	map = Maps.find(GameState.map_id)
	if map.is_empty():
		push_error("No maps found. Build one with: node tools/world/build.mjs")
		if GameState.automated:
			get_tree().quit(1)
			return
		var empty := LoadingScreen.new()
		add_child(empty)
		empty.stop("The game's map is missing or damaged, so there's no city to open. Install the game again, and your careers will still be there.")
		return
	# One that has been taken off this computer gives way to another, and the front page says so.
	missed = GameState.map_id if GameState.map_id != map.id else ""
	GameState.map_id = map.id
	if Vehicles.repaint():
		StockKit.forget()
	var loading := LoadingScreen.new()
	add_child(loading)
	# Nothing of the city is seen before it is all there.
	get_viewport().disable_3d = Boot.on
	loading.say("Loading " + map.name, 0.32)
	Boot.mark("autoloads")
	await get_tree().process_frame
	await get_tree().process_frame
	sky = SkyDome.new()
	add_child(sky)
	var blind: Camera3D = _blind() if Boot.on else null
	if blind:
		await _bare()
		Boot.hold(get_viewport())
	world = World.new()
	world.foci = foci
	add_child(world)
	world.setup(map)
	Boot.mark("world")
	loading.say("Switching the signals on", 0.42)
	signals = Signals.new()
	signals.foci = foci
	add_child(signals)
	signals.setup(world.net, sky.hour * 3600.0)
	school_zones = SchoolZones.new()
	add_child(school_zones)
	school_zones.setup(world.net, signals)
	crossings = Crossings.new()
	add_child(crossings)
	crossings.setup(world.net, signals)
	beacons = Beacons.new()
	add_child(beacons)
	beacons.setup(world, signals)
	stop_lights = StopLights.new()
	add_child(stop_lights)
	stop_lights.setup(world.net, signals, world)
	Boot.mark("signals")
	loading.say("Laying out the traffic", 0.46)
	traffic = Traffic.new()
	traffic.foci = foci
	add_child(traffic)
	traffic.zoned = school_zones.stretches()
	traffic.schools = school_zones
	traffic.crossed = crossings.lines()
	traffic.setup(world.net, signals)
	Boot.mark("traffic")
	Boot.breathe()
	railway = Railway.new()
	add_child(railway)
	railway.setup(world.net, traffic, signals)
	add_child(metro)
	metro.setup(map, self)
	Boot.mark("trains")
	Boot.breathe()
	premises = Premises.new()
	premises.sky = sky
	dress = BaseDress.new()
	premises.dress = dress
	add_child(dress)
	add_child(premises)
	premises.setup(world.net.get("premises", []), world.net.get("edges", []))
	for p in premises.places:
		world.grass.bare.append(p.rect().grow_individual(0, 0, 0, 0))
	if GameState.args.has("shot"):
		loading.queue_free()
		add_child(load("res://scripts/tests/shots.gd").new())
		return
	Boot.mark("buildings")
	if blind:
		await get_tree().process_frame      # the first turn of all this takes a while, and that of the crews as long again
		await get_tree().process_frame
	loading.say("Calling in the crews", 0.5)
	var game := Game.new()
	add_child(game)
	Boot.mark("crews")
	if blind:
		blind.make_current()
	if GameState.args.has("smoke"):
		# The check of a finished build: the map opens and the city runs. tools/smoke.mjs reads this line.
		for i in 120:
			await get_tree().process_frame
		print("SMOKE %s %s %d signals" % [ProjectSettings.get_setting("application/config/version"), map.id, signals.sites.size()])
		Speech.wanted = true
		var who := {"voice": "martha"}
		var by := Time.get_ticks_msec() + 30000
		Speech.prepare("Radio check.", who)
		while Speech.on() and not Speech.has_line("Radio check.", who) and Time.get_ticks_msec() < by:
			await get_tree().process_frame
		var w := Speech.get_line("Radio check.", who)
		print("VOICE %s" % ("%.1f s" % w.get_length() if w != null else "none. " + Speech.trouble))
		get_tree().quit()
		return
	if GameState.args.has("auto"):
		loading.queue_free()
		var t: Node = load("res://scripts/tests/play_test.gd").new()
		t.game = game
		add_child(t)
		return
	loading.say("Filling the streets", 0.75)
	await game.title()
	if blind:
		loading.say("Getting the graphics ready", 0.9)
		await _drawn(blind, game.player.cam, loading)
	GameState.at_title = true
	if not Party.changed.is_connected(GameState.pace):      # another map opens in the same game
		Party.changed.connect(GameState.pace)
	Boot.over()
	GameState.pace()
	loading.queue_free()
	Boot.mark("title")
	if Boot.marks:
		await get_tree().create_timer(4.0).timeout
		print("IDLE %d frames a second, limit %d" % [Engine.get_frames_per_second(), Engine.max_fps])


## A camera that sees nothing, for as long as the city is put together. The engine asks for the shaders of a thing the first
## time a view is drawn while it is there, seen or not, and makes them on other threads. So most of them are ready when
## there is something to see. Without it, all are wanted in the first picture, which then stands still for seconds.
func _blind() -> Camera3D:
	var c := Camera3D.new()
	c.cull_mask = 0
	c.far = 1.0
	c.position.y = -4000.0
	add_child(c)
	c.make_current()
	get_viewport().disable_3d = false
	return c


## The sky with nothing under it, one effect after another: each has the graphics card learn something, and the engine have the kinds of
## shaders made that go with it.
func _bare() -> void:
	var env: Environment = get_world_3d().environment
	if env == null:
		for n in sky.find_children("*", "WorldEnvironment", true, false):
			env = n.environment
	var on := []
	if env:
		for k: String in ["ssao_enabled", "ssil_enabled", "ssr_enabled", "glow_enabled", "volumetric_fog_enabled", "sdfgi_enabled", "adjustment_enabled"]:
			if env.get(k):
				on.append(k)
				env.set(k, false)
	Boot.step = ", the bare sky"
	await get_tree().process_frame
	await get_tree().process_frame
	for k: String in on:
		Boot.step = ", " + k
		env.set(k, true)
		await get_tree().process_frame
	await get_tree().process_frame
	Boot.step = ""


## The first time something is seen the graphics card has to learn how, and that happens behind the loading screen. What the
## blind camera has asked for is finished first. Then the view opens a little farther with each picture, so that no
## single one has to wait for everything.
func _drawn(blind: Camera3D, cam: Camera3D, loading: LoadingScreen) -> void:
	while Boot.holds():
		if Boot.shaders_left() > 0:
			loading.picture.what = Boot.count_shaders()
		await get_tree().process_frame
	loading.picture.what = "Getting the graphics ready"
	var began := Time.get_ticks_msec()
	Boot.step = ", shaders"
	await _calm(began, func(i: int) -> void: loading.picture.done = 0.96 - 0.06 * exp(-i / 60.0))
	var far := cam.far
	cam.far = 10.0
	cam.make_current()
	blind.queue_free()
	while cam.far < far:
		Boot.step = ", view of %d m" % cam.far
		await get_tree().process_frame
		cam.far = minf(cam.far * 1.5, far)
		loading.picture.done = 0.96 + 0.03 * log(cam.far / 10.0) / log(far / 10.0)
	Boot.step = ", the whole view"
	await _calm(began, func(_i: int) -> void: loading.picture.done = 1.0)
	if Boot.marks:
		print("MADE %d pipelines in %d ms" % [_made(), Time.get_ticks_msec() - began])


## Until no new pipeline has come up for a while, and those that have are done or in hand, or it has taken long enough.
func _calm(began: int, each: Callable) -> void:
	var made := -1
	var calm := 0
	var last := -1                   # work that stands in line behind theirs
	var i := 0
	while Time.get_ticks_msec() - began < 30000:
		await get_tree().process_frame
		i += 1
		each.call(i)
		var now := _made()
		calm = calm + 1 if now == made else 0
		made = now
		if last >= 0 and WorkerThreadPool.is_task_completed(last):
			WorkerThreadPool.wait_for_task_completion(last)
			last = -1
			if calm >= 8:
				return
		if last < 0:
			last = WorkerThreadPool.add_task(func() -> void: pass)
	if last >= 0:
		WorkerThreadPool.wait_for_task_completion(last)


static func _made() -> int:
	var n := 0
	for k: RenderingServer.RenderingInfo in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += RenderingServer.get_rendering_info(k)
	return n


func _exit_tree() -> void:
	Human.settle()
	Plain.settle()
