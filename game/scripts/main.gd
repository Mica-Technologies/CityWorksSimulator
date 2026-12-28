extends Node3D
## Opens the map, then hands over to the game, a test or a picture run.

var world: World
var sky: SkyDome
var signals: Signals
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
	var tour := GameState.args.has("shot") or GameState.args.has("auto")
	# The city itself is not drawn before there is something to see.
	get_viewport().disable_3d = not tour
	loading.say("Loading " + map.name, 0.32)
	Boot.mark("autoloads")
	await get_tree().process_frame
	await get_tree().process_frame
	sky = SkyDome.new()
	add_child(sky)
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
	Boot.mark("signals")
	loading.say("Laying out the traffic", 0.46)
	traffic = Traffic.new()
	traffic.foci = foci
	add_child(traffic)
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
	loading.say("Calling in the crews", 0.5)
	var game := Game.new()
	add_child(game)
	Boot.mark("crews")
	if GameState.args.has("smoke"):
		# The check of a finished build: the map opens and the city runs. tools/smoke.mjs reads this line.
		for i in 120:
			await get_tree().process_frame
		print("SMOKE %s %s %d signals" % [ProjectSettings.get_setting("application/config/version"), map.id, signals.sites.size()])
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
	loading.say("Getting the graphics ready", 0.92)
	get_viewport().disable_3d = false
	await _drawn()
	GameState.at_title = true
	Party.changed.connect(GameState.pace)
	Boot.over()
	loading.queue_free()
	Boot.mark("title")
	if Boot.marks:
		await get_tree().create_timer(4.0).timeout
		print("IDLE %d frames a second, limit %d" % [Engine.get_frames_per_second(), Engine.max_fps])


## The first time something is drawn the graphics card has to learn how. That happens behind the loading screen, until nothing
## new has come up for a while, or it has taken long enough.
func _drawn() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var began := Time.get_ticks_msec()
	var made := -1
	var calm := 0
	while calm < 12 and Time.get_ticks_msec() - began < 30000:
		await get_tree().process_frame
		var now := 0
		for k: RenderingServer.RenderingInfo in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
			now += RenderingServer.get_rendering_info(k)
		calm = calm + 1 if now == made else 0
		made = now
	if Boot.marks:
		print("MADE %d pipelines" % made)


func _exit_tree() -> void:
	Human.settle()
	Plain.settle()
