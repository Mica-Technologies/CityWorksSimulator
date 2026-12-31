class_name Devices
extends Node
## What the technician looks things up on: the phone in the pocket, the tablet that lives in the truck and
## the computer on the desk at the shop. Which one comes out depends on where they are. Tests, and players
## who turn it off in the settings, get the same pages over the whole view instead.

const TRUCK_REACH := 6.5            # metres from the truck at which the tablet is to hand

var game: Game
var phone := Phone.new()
var slate := Slate.new()
var pc: DeskPc                      # the one they sit at
var desks: Array[DeskPc] = []
var _layer := CanvasLayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_layer.layer = 15
	add_child(_layer)
	for h: Handheld in [phone, slate]:
		h.game = game
		game.player.cam.add_child(h)
	phone.desk = _phone_desk()
	game.main.premises.opened.connect(_furnish)


## Whether the pages are on things in the world.
func on() -> bool:
	return GameState.held_devices and (not GameState.automated or GameState.args.has("devices"))


func busy() -> bool:
	return phone.up or slate.up or pc != null


## The screen that the big pages go on just now, or null for the whole view.
func big() -> TouchScreen:
	if not on():
		return null
	if pc:
		return pc.screen
	return slate.screen if by_truck() else null


## What the tablet key brings out here, for the row of hints.
func at_hand() -> String:
	return "phone" if on() and pc == null and not by_truck() else "tablet"


func by_truck() -> bool:
	if game.player.bike:
		return false                 # the tablet stays in the truck
	return game.player.truck != null or game.player.global_position.distance_to(game.truck.global_position) < TRUCK_REACH


## The tablet key, or the map key: brings out what is to hand. True when it was the phone.
func reach_for(map := false) -> bool:
	if not on() or pc or by_truck():
		return false
	if not game.player.perch.is_empty() and by_truck():
		return false
	_take(true)
	phone.raise("Map" if map else ("Jobs" if not game.work.active.is_empty() else ""))
	return true


func take_phone() -> void:
	if on() and pc == null:
		_take(true)
		phone.raise()


func show_slate() -> void:
	if pc == null and not slate.up:
		slate.lift()
		_take(true)


func sit(at: DeskPc) -> void:
	if game.shop_day.on():
		game.windows._tab = "Today"
	if not on():
		game.windows.show_("tablet")
		return
	pc = at
	game.player.look_closer(at.seat)
	at.screen.wake(true)
	game.windows.show_("tablet")


func put_away() -> void:
	if phone.up:
		phone.lower()
	if slate.up:
		slate.lower()
	if pc:
		pc.screen.wake(false)
		pc._idle()
		pc = null
		game.player.step_back()
	_take(false)


func _take(yes: bool) -> void:
	game.player.frozen = yes
	game.player.viewing = yes
	game.player.capture(not yes and game.player.close_up == null)


func screen() -> TouchScreen:
	return phone.screen if phone.up else (slate.screen if slate.up else (pc.screen if pc else null))


func _input(e: InputEvent) -> void:
	var s := screen()
	if s == null or get_tree().paused or game.windows.over_all():
		return
	if e is InputEventMouse:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
			if e.pressed:
				_down()
		else:
			s.poke(game.player.cam, e)
		get_viewport().set_input_as_handled()
	elif e is InputEventKey:
		if e.pressed and not e.echo and (e.physical_keycode == KEY_ESCAPE or e.is_action("tablet")) or phone.up and e.is_action_pressed("map"):
			_down()
			get_viewport().set_input_as_handled()
		elif s.poke(game.player.cam, e):
			get_viewport().set_input_as_handled()


func _down() -> void:
	if phone.up and phone.app != "" and not Input.is_physical_key_pressed(KEY_TAB):
		phone.show_app("")
	elif game.windows.open_ != "":
		game.windows.close()
	else:
		put_away()


func _process(_delta: float) -> void:
	var cam := game.player.cam
	if phone.visible:
		phone.screen.sharpen(cam if phone.steady() else null, _layer)
	if slate.visible:
		slate.screen.sharpen(cam if slate.steady() else null, _layer)
	if pc:
		pc.screen.sharpen(cam if game.player.settled() else null, _layer)
	_layer.visible = not game.windows.over_all()


# ---------------------------------------------------------------- the desk

## Puts the computer on the desk of a crew's shop when it is built.
func _furnish(p: Premises.Place) -> void:
	var base: Dictionary = p.map.get("base", {})
	if base.is_empty():
		return
	_desk(p, base.desk, base.face)
	if base.has("console"):
		_desk(p, base.console, base.console_face)


func _desk(p: Premises.Place, at: Array, face: String) -> void:
	var d := DeskPc.new()
	d.game = game
	# Every desk is modelled facing -Z; the plan says which way this one is turned.
	d.position = p.at(at[0], at[1], at[2])
	d.rotation.y = {"n": 0.0, "s": PI, "w": PI / 2.0, "e": -PI / 2.0}[face]
	p.root.add_child(d)
	desks.append(d)
	d.tree_exited.connect(func() -> void: desks.erase(d))


# ---------------------------------------------------------------- what the phone asks for

func _phone_desk() -> Dictionary:
	return {
		"title": func() -> String: return ("%s, week %d" % [game.desk.weekday(), game.desk.day() / 7 + 1]) if not game.work.practice else "Free roam" if game.roaming else "Practice",
		"calls": func() -> Array: return game.work.open.map(func(j: Dictionary) -> Dictionary:
			var at := game.spot(j)
			return {"title": j.title, "place": at.name, "far": Hud.distance(_far(at.at)), "text": j.text, "bike": game.bikes.says(j), "pay": Hud.money(j.pay), "take": func() -> void: game.work.take(j)}),
		"active": _active,
		"money": func() -> Array: return [["Shop account", "$" + Hud.money(game.work.money)], ["Today", "%d calls" % int(game.desk.today.get("calls", 0))], [game.crew.opinion if game.crew else "The city's opinion", "%d of 100" % roundi(game.desk.standing)]] if not game.work.practice else [],
		"people": func() -> Array: return (game.crew.people() if game.crew else []) + game.dispatch.link.people(),
	}


func _far(at: Vector3) -> float:
	return Vector2(at.x - game.player.global_position.x, at.z - game.player.global_position.z).length()


func _active() -> Dictionary:
	var j: Dictionary = game.work.active
	if j.is_empty():
		return {}
	var at := game.spot(j)
	var acts := []
	var way := {}
	if _far(at.at) > 60.0:
		way = game.skips.way(game.bikes.skip(), game.crew.way_to(j) if game.crew else at.at, func() -> void:
			put_away()
			if game.crew:
				game.crew.go_to(j)
			else:
				game.arrive(j.site, true))
		acts.append([way.text, way.act])
	if game.bikes.by_bike() and game.bikes.says(j).begins_with("Needs"):
		acts.append(["Go back for the %s" % (game.crew.vehicle if game.crew else "truck"), func() -> void:
			put_away()
			game.bikes.to_truck()])
	if game.crew:
		for a: Array in game.crew.actions(j):
			acts.append(a)
	acts.append(["Stop the walk-through" if game.helper.on else "Walk me through it", func() -> void:
		game.helper.turn(not game.helper.on)
		put_away(), not game.helper.on])
	acts.append(["Give up this call", func() -> void:
		game.work.give_up()
		phone.show_app("Jobs")])
	var causes: Array = game.windows.causes()
	return {"title": j.title, "place": at.name, "at": at.at, "site": j.get("site"), "text": j.text, "bike": game.bikes.says(j), "checks": game.work.checks(), "actions": acts, "why": way.get("why", ""),
		"causes": causes.map(func(k: String) -> Array: return [k, game.crew.cause(k) if game.crew else Jobs.cause(k)]),
		"ready": game.work.ready_to_close(), "file": game.windows.file_from_phone}
