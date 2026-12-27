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
	loading.say("Opening " + map.name, 0.05)
	await get_tree().process_frame
	await get_tree().process_frame
	sky = SkyDome.new()
	add_child(sky)
	world = World.new()
	world.foci = foci
	add_child(world)
	world.setup(map)
	signals = Signals.new()
	signals.foci = foci
	add_child(signals)
	signals.setup(world.net, sky.hour * 3600.0)
	traffic = Traffic.new()
	traffic.foci = foci
	add_child(traffic)
	traffic.setup(world.net, signals)
	railway = Railway.new()
	add_child(railway)
	railway.setup(world.net, traffic, signals)
	add_child(metro)
	metro.setup(map, self)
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
	loading.say("Filling the streets", 0.6)
	var game := Game.new()
	add_child(game)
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
	await game.title()
	loading.queue_free()


func _exit_tree() -> void:
	Human.settle()
	Plain.settle()
