class_name FirstSteps
extends RefCounted
## What a brand-new player is told, once: to look, to walk, where the calls are, how to take one and how to get there.
## Each step goes away when it has been done. A walk-through that is on has the card to itself, once the player can walk.
## The view asks for it a few times a second while it runs, and never again after that.

const NO_TRUCK := ["metro", "dispatch"]

var game: Game
var on := false
var step := {}                       # {id, do, why, how}
var forced := false                  # by a test
var _list: Array = []
var _at := 0
var _yaw := 0.0
var _from := Vector3.ZERO
var _seen_page := false
var _t := 0.0


## At the start of a career, or of practice, unless it was all told before.
func begin() -> void:
	on = false
	step = {}
	if GameState.first_told or GameState.automated and not forced or game.helper.lesson != "":
		return
	var shop: bool = game.crew == null and game.shop_day.on()
	_list = ["look", "walk", "calls", "take"]
	if game.trade not in NO_TRUCK:
		_list.append_array((["keys"] if shop else []) + ["truck", "drive"])
	_list.append("help")
	_at = 0
	on = true
	_enter()


## Whether the card is this one's rather than the walk-through's.
func leads() -> bool:
	return on and (game.helper.step.is_empty() or step.id in ["look", "walk"])


func skip() -> void:
	_at += 1
	_enter()


func _enter() -> void:
	if _at >= _list.size():
		on = false
		step = {}
		GameState.first_told = true
		GameState.save_settings()
		return
	_yaw = game.player.cam.global_rotation.y
	_from = game.where()
	_seen_page = false
	_t = 0.0
	var to: String = game.devices.at_hand()
	var car: String = game.crew.vehicle if game.crew else "truck"
	var desk := _desk() != null
	var q: Array = {
		"look": ["Look around", "Take your time. Nothing is on fire yet.", "Look with {look_with}"],
		"walk": ["Walk a few steps", "The small dot in the middle is what you point with. When you can use something, its name shows up next to the dot.", "{move}  walk     {run}  run"],
		"calls": ["Sit down at the computer" if desk else "Open your %s" % to, "Today's calls are on it.", "Walk up to it, point at it and press {use}" if desk else "{tablet}"],
		"take": ["Take a call", "They're under Jobs. The ones at the top are the most urgent, and any of them is fine for a start.", "Walk up to the computer and press {use}" if desk else "{tablet} opens the %s" % to],
		"keys": ["Take the truck keys", "They hang on the board by the door to the office.", "Point at them and press {use}"],
		"truck": ["Get in the %s" % car, "", "Point at the driver's door and press {use}"],
		"drive": ["Drive to the call", "The card on the left says how far it is and which way. {map} opens the map. You can also skip the drive from the tablet. That's free this time, but later it costs the company money.", "{drive}  drive, brake     {steer}  steer     {use}  get out"],
		"help": ["Want a hand with the work itself?", "The walk-through takes you through any call, one step at a time. You can turn it on and off whenever you like.", "{coach}  walk me through it"],
	}[_list[_at]]
	step = {"id": _list[_at], "do": q[0], "why": q[1], "how": q[2]}


## Looks whether the step has been done. The seconds are those since the last time.
func tick(seconds: float) -> void:
	if not on:
		return
	_t += seconds
	# A lesson shows the rest by itself. The first one of the signal trade begins with walking, too.
	if game.helper.lesson != "":
		_list = ["look", "walk"] if game.crew else []
		if _at >= _list.size():
			_enter()
			return
	var p := game.player
	var gone := false
	match step.id:
		"look": gone = absf(angle_difference(_yaw, p.cam.global_rotation.y)) > 0.5
		"walk": gone = game.where().distance_to(_from) > 2.0 or p.truck != null
		"calls": gone = _seen_page or _has_call()
		"take": gone = _has_call()
		"keys": gone = game.shop_day.no_keys() == "" or p.truck != null
		"truck": gone = p.truck != null or p.bike != null or _there()
		"drive": gone = _there() or not _has_call()
		"help": gone = game.helper.on or _t > 30.0
	if gone:
		skip()


## The view is not told what is open over it, so the pages say so themselves.
func opened(page: String) -> void:
	if on and page == "tablet":
		_seen_page = true


func where() -> Variant:
	if not on:
		return null
	match step.id:
		"calls", "take":
			var d := _desk()
			return d.seat.global_position if d else null
		"keys": return game.shop_day.keys_at()
		"truck": return game.truck.to_global(Vector3(-1.12, 1.35, -1.8))
		"drive": return game.spot(game.work.active).at + Vector3(0, 1.4, 0) if _has_call() else null
	return null


func _has_call() -> bool:
	return not game.work.active.is_empty()


func _there() -> bool:
	if not _has_call():
		return false
	var at: Vector3 = game.spot(game.work.active).at
	return Vector2(at.x - game.where().x, at.z - game.where().z).length() < 60.0


## The computer the calls are on, when the player is near enough to walk to it.
func _desk() -> DeskPc:
	if game.crew or not game.shop_day.at_shop():
		return null
	for d: DeskPc in game.devices.desks:
		if d.global_position.distance_to(game.player.global_position) < 40.0:
			return d
	return null
