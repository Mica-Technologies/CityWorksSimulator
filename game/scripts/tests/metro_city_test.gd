extends Node
## The metro in the real city with no window: a run by the walk-through, and a ride by somebody of another trade.
##   godot --headless --fixed-fps 20 --path game res://scenes/metro_city_test.tscn -- --test --part=metro_first
## Parts are those of MetroPlay: metro_ride, metro_red, or metro_ and a kind of job.

var game: Game
var checks := 0
var fails := 0


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FAIL  ", what)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func pic(_name: String) -> void:
	await get_tree().process_frame


func key(k: Key) -> void:
	for on: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = on
		Input.parse_input_event(e)
		await frames(2)


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	add_child(load("res://scenes/main.tscn").instantiate())
	while not (is_instance_valid(Party.game) and Party.game.ready_):
		await get_tree().process_frame
	game = Party.game
	var part: String = GameState.args.get("part", "metro_first")
	GameState.args.auto = part          # the keys work the player from here on
	GameState.trade = "signal" if part == "metro_ride" else "metro"
	await game.begin("practice")
	var began := Time.get_ticks_msec()
	var n := Engine.get_process_frames()
	var play := MetroPlay.new(self)
	play.speed = 1.0
	await play.call_(part)
	print("  %d frames in %.0f s, begun after %.0f s" % [Engine.get_process_frames() - n, (Time.get_ticks_msec() - began) / 1000.0, began / 1000.0])
	print("metro city, %s: %d checks, %d failed" % [part, checks, fails])
	get_tree().quit(1 if fails else 0)
