class_name Upkeep
extends Node
## Food, drink and rest for the technician, whatever their trade: watches how hard they work and in what weather,
## tells them in good time, and gives them somewhere to eat, drink and sit down. The numbers are in Needs. Off in
## practice and in tests, unless a test asks for it.

const FILE := "user://needs.json"
const AT_TRUCK := 6.5               # metres at which the cooler is to hand
const LOADING := 60.0               # near enough to carry the shopping to the truck
const CRAWL := 2.2                  # metres a second: slower than this they may drink at the wheel
const TABLE := 16.0                 # a sit-down lunch
const SHOPS := {"cooler": "drinks", "gondola": "food", "kitchenette": "hot", "checkout": "till"}
const CLOTHS := ["napkin", "green", "blue", "terracotta"]
const STORES := ["corner_store", "fuel_station"]
const WALLS := ["brick", "brick_tan", "brick_brown"]

var game: Game
var needs := Needs.new()
var forced := false                 # a test has turned it on
var shelf := ""                     # what the open page sells: one of Needs.SHELVES, or "" for the cooler
var shop := ""                      # where
var on_break := false
var view := NeedsHud.new()
var eating := {}                    # what is being eaten or drunk
var _bite := 0.0
var _all := {}                      # what is in the file: every trade's
var _hand: Node3D
var _noise := AudioStreamPlayer.new()
var _live := false
var _clock := -1.0
var _effort := 0.0
var _seconds := 0.0
var _night := false
var _said := {"water": 0, "food": 0, "energy": 0}
var _box: Usable                    # the cooler in the truck
var _things: Array[Usable] = []
var _t := 0.0


func _ready() -> void:
	view.up = self
	add_child(view)
	add_child(_noise)
	game.main.premises.opened.connect(_fit)
	game.jobs.finished.connect(func(_r: Dictionary) -> void: save())
	for c: Crew in game.crews.values():
		c.finished.connect(func(_r: Dictionary) -> void: save())


func on() -> bool:
	return GameState.needs > 0 and game.started and (forced or not GameState.automated and not game.work.practice)


func _exit_tree() -> void:
	if _live:
		save()


# ---------------------------------------------------------------- between sessions

## Each player keeps their own, for each trade, on their own computer: also in somebody else's company.
func save() -> void:
	if not Saves.on() or not _live:
		return
	_all[game.trade] = needs.pack().merged({"day": game.desk.day()})
	Saves.save(FILE, _all, true)


func _open() -> void:
	needs.begin()
	if not Saves.on():
		return
	_all = Saves.open(FILE, true)
	var d: Variant = _all.get(game.trade)
	# On the first morning of a new career there is nothing to carry on from.
	if d is Dictionary and not (game.work.done_count == 0 and float(game.desk.now) <= Career.START + 0.5):
		needs.unpack(d)
		# The career has gone on to another day since.
		if d.has("day") and int(d.day) != int(game.desk.day()):
			needs.morning()


# ---------------------------------------------------------------- the day goes by

func _process(delta: float) -> void:
	var live := on()
	if live != _live:
		_switch(live)
	if not live:
		return
	needs.setting = GameState.needs
	_time(delta)
	_eat(delta)
	var p := game.player
	p.pep = needs.pep()
	p.toil = needs.toil()
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_cooler()
		_nudge()


func _switch(live: bool) -> void:
	_live = live
	_clock = -1.0
	if live:
		if not forced or needs.breaks.is_empty():
			_open()
		_night = game.desk.night
		_said = {"water": 0, "food": 0, "energy": 0}
		_cooler()
	else:
		game.player.pep = 1.0
		game.player.toil = 1.0
		_stop()
	for u in _things:
		if is_instance_valid(u):
			u.collision_layer = Usable.LAYER if live else 0
	if is_instance_valid(_box):
		_box.collision_layer = Usable.LAYER if live else 0


func _time(delta: float) -> void:
	if game.desk.night != _night:
		_night = game.desk.night
		if _night:
			needs.woken()
			_clock = -1.0
	var c: float = game.signals.clock
	if _clock < 0.0 or on_break:
		_clock = c
		return
	_effort += effort() * delta
	_seconds += delta
	var m := fposmod(c - _clock, 86400.0) / 60.0
	if m > 300.0:
		_clock = c                 # put back, or another day
	elif m > 0.05:
		# A drive that was skipped is a drive all the same.
		_step(m, Needs.EFFORT.ride if m > 1.0 else (_effort / _seconds if _seconds > 0.0 else 1.0))
		_clock = c
		_effort = 0.0
		_seconds = 0.0


func _step(m: float, how: float) -> void:
	needs.step(m, how, game.signals.clock / 3600.0, game.main.sky.weather, game.crew.burden() if game.crew else 1.0)


## How hard they work just now.
func effort() -> float:
	var p := game.player
	if p.truck:
		return Needs.EFFORT.ride
	if p.held > 0.0 or Input.is_action_pressed("work"):
		return Needs.EFFORT.work
	if not p.perch.is_empty() and not p.perch.has("metro") or absf(p.velocity.y) > 0.8:
		return Needs.EFFORT.climb
	var v := Vector2(p.velocity.x, p.velocity.z).length()
	return Needs.EFFORT.run if v > 3.2 else (Needs.EFFORT.walk if v > 0.4 else Needs.EFFORT.stand)


## The next working day.
func morning() -> void:
	if not _live:
		return
	needs.pay_day(0.0)
	needs.morning()
	_said = {"water": 0, "food": 0, "energy": 0}
	_clock = -1.0
	_night = false
	save()


## The day's pay, and how they looked after themselves, on the page that ends the day.
func day_done(r: Dictionary, v: VBoxContainer) -> void:
	if not _live:
		return
	var n := needs.pay_day(float(r.over))
	game.windows._facts(v, [["Breaks", needs.summary()], ["Into your own pocket", "$%.0f. You have $%.2f" % [n, needs.wallet] if n > 0.0 else "$%.2f" % needs.wallet]])
	save()


# ---------------------------------------------------------------- telling them

func _nudge() -> void:
	for k: String in Needs.KEYS:
		var n := needs.level(k)
		if n == 0 and float(needs.get(k)) > Needs.LOW + 8.0:
			_said[k] = 0
		if n <= int(_said[k]) or on_break or not eating.is_empty():
			continue
		_said[k] = n
		var text := Keys.fill(words(k, n))
		GameState.toast.emit(text, "info" if n == 1 else "warn")
		if n == 1:
			Phone.note("Reminder", text, game.signals.clock)
			game.devices.phone.buzz()
		return


func words(k: String, n: int) -> String:
	var how: String = {"water": ["You're getting thirsty.", "You're really thirsty, and it's starting to slow you down.", "You're parched. Get something to drink when you can."],
		"food": ["You're getting hungry.", "You're really hungry. Your hands aren't as steady.", "You're starving. Time for something to eat."],
		"energy": ["You're getting tired.", "You're worn out, and work takes longer.", "You can hardly keep your eyes open. Take a break."]}[k][n - 1]
	return how + " " + _where(k)


## Where the nearest help is.
func _where(k: String) -> String:
	var it := needs.best(needs.at_hand(false), k)
	if not it.is_empty():
		return "{snack} to have your %s." % str(Needs.ITEMS[it.type][0]).to_lower()
	it = needs.best(needs.at_hand(true), k)
	if not it.is_empty():
		var what: String = {"bottle": "water", "water": "water", "thermos": "coffee", "lunch": "lunch"}.get(it.type, "something")
		return "There's %s right here in the cooler: {snack}." % what if by_truck() else "There's %s in the truck." % what
	if k == "energy":
		return "A break in the truck or a coffee would help."
	var s := nearest()
	return "%s is %s away." % [s.d.name, Hud.distance(_far(s))] if s else "There's water at the shop."


func _far(p: Premises.Place) -> float:
	return p.gap(game.where())


func nearest() -> Premises.Place:
	var out: Premises.Place = null
	for p: Premises.Place in game.main.premises.places:
		if p.d.plan in STORES and (out == null or _far(p) < _far(out)):
			out = p
	return out


func home() -> Premises.Place:
	return game.crew.base() if game.crew else game.main.premises.find(Maps.at("signals"))


## The nearest store and the shop, ringed on the map.
func mark(m: StreetMap) -> void:
	if not _live:
		return
	var font := UI.display_font()
	for p: Premises.Place in [nearest(), home()]:
		if p == null:
			continue
		var at := m._to(p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0))
		m.draw_arc(at, 14.0, 0, TAU, 32, Color(0.1, 0.1, 0.12), 5.0, true)
		m.draw_arc(at, 14.0, 0, TAU, 32, Color.WHITE, 2.5, true)
		m.draw_string_outline(font, at + Vector2(18, 5), p.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 6, Color.WHITE)
		m.draw_string(font, at + Vector2(18, 5), p.d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.1, 0.1, 0.12))


# ---------------------------------------------------------------- eating and drinking

func by_truck(far := AT_TRUCK) -> bool:
	return game.player.truck != null or game.player.global_position.distance_to(game.truck.global_position) < far


## Why they cannot eat or drink just now, or "".
func blocked() -> String:
	var p := game.player
	if p.truck and absf(p.truck.speed) > CRAWL:
		return "Pull over first."
	if not p.perch.is_empty() and not p.perch.has("metro"):
		return "Come down from the bucket first."
	if Kit.tool == "meter" and p.reading != "" and p.truck == null:
		return "Take the meter off first."
	if p.hands.held != Hands.Held.NONE:
		return "Put down what you're carrying first."
	if p.held > 0.0 or p.close_up != null:
		return "Finish what you're doing first."
	return "You're on your break." if on_break else ""


func _unhandled_input(e: InputEvent) -> void:
	if _live and e is InputEventKey and e.pressed and not e.echo and e.is_action("snack") and not game.windows.busy() and not game.typing():
		have_something()
		get_viewport().set_input_as_handled()


## Has this, or whatever does the most good.
func have_something(it := {}) -> bool:
	if not _live or not eating.is_empty():
		return false
	var why := blocked()
	if why == "" and it.is_empty():
		it = needs.best(needs.at_hand(by_truck()))
		if it.is_empty():
			why = "You don't need anything just now." if not needs.at_hand(by_truck()).is_empty() else "You have nothing with you to eat or drink."
	if why != "":
		GameState.toast.emit(why, "info")
		return false
	_start(it, func() -> void: needs.finish(it))
	return true


func _start(it: Dictionary, then: Callable) -> void:
	eating = {"type": it.type, "then": then}
	_bite = 0.0
	_hand = NeedsHud.held(Needs.ITEMS[it.type][6])
	game.player.cam.add_child(_hand)
	_sip()


func _sip() -> void:
	_noise.stream = NeedsHud.sound(Needs.drink(eating.type))
	_noise.volume_db = -16.0
	_noise.pitch_scale = randf_range(0.92, 1.08)
	_noise.play()


func _eat(delta: float) -> void:
	if eating.is_empty():
		return
	if blocked() != "":
		_stop()
		return
	var long: float = Needs.ITEMS[eating.type][5]
	var was := _bite
	_bite += delta / long
	# Up to the mouth, three times to a sandwich and once to a cup, and away.
	var up := smoothstep(0.0, 0.18, _bite) * (1.0 - smoothstep(0.86, 1.0, _bite))
	var near := up * (1.0 if Needs.drink(eating.type) else 0.45 + 0.55 * absf(sin(_bite * PI * 3.0)))
	_hand.position = Vector3(0.20, -0.36, -0.34).lerp(Vector3(0.015, -0.115, -0.21), near)
	_hand.rotation = Vector3(1.05 * near if Needs.drink(eating.type) else 0.25 * near, 0.35 * (1.0 - near), -0.25 * (1.0 - near))
	if int(was * 3.0) != int(_bite * 3.0) and _bite < 0.9:
		_sip()
	if _bite >= 1.0:
		var type: String = eating.type
		var then: Callable = eating.then
		_stop()
		then.call()
		GameState.toast.emit({"cup": "Hot coffee. That's better.", "bottle": "That's better."}.get(Needs.ITEMS[type][6], "That hit the spot."), "good")


func _stop() -> void:
	eating = {}
	if is_instance_valid(_hand):
		_hand.queue_free()
	_hand = null


# ---------------------------------------------------------------- breaks

## Why there can be no break here, or "".
func no_break() -> String:
	var p := game.player
	if on_break or game._moving:
		return "You're on your break."
	if not p.perch.is_empty():
		return "Come down from the bucket first."
	if p.truck:
		return "" if absf(p.truck.speed) < 0.3 else "Pull over first."
	return "" if by_truck() or in_break_room() else "Take your break in the truck or in a break room."


func in_break_room() -> bool:
	var at := game.player.global_position
	for p: Premises.Place in game.main.premises.places:
		if p.map.is_empty() or p.gap(at) > 0.0:
			continue
		for f: Dictionary in p.map.floors:
			if absf(at.y - float(f.y)) > 1.5:
				continue
			for r: Dictionary in f.rooms:
				var q := Rect2(r.rect[0], r.rect[1], r.rect[2] - r.rect[0], r.rect[3] - r.rect[1])
				if q.has_point(Vector2(at.x, at.z)):
					for w: String in ["break", "day room", "kitchen", "dining"]:
						if w in str(r.name).to_lower():
							return true
	return false


## Sits down for a while. The clock runs on, but not the time on the call in hand. With others in the city the clock
## is everybody's, so then only the rest counts.
func take_break(minutes: int, what := "break") -> bool:
	var why := no_break()
	if why != "":
		GameState.toast.emit(why, "info")
		return false
	if game.windows.busy():
		game.windows.close()
	if what == "lunch":
		for k: String in ["food", "water"]:
			var it := needs.best(needs.at_hand(by_truck()), k)
			if not it.is_empty():
				needs.finish(it)
	await _sit(minutes, what)
	return true


func _sit(minutes: int, what: String) -> void:
	_stop()
	on_break = true
	needs.breaks.append({"what": what, "at": game.signals.clock, "minutes": minutes})
	game.windows.open_ = "wait"
	game.player.frozen = true
	var mine: float = game.work.minutes
	var theirs := game.jobs.minutes
	for i in minutes:
		if not Party.on:
			game.pass_time(1.0)
		game.work.minutes = mine
		game.jobs.minutes = theirs
		_step(1.0, Needs.EFFORT.rest)
		needs.rest(1.0)
		view.resting(what, minutes - i)
		await get_tree().create_timer(0.02 if GameState.automated else 5.0 / minutes).timeout
	on_break = false
	_clock = game.signals.clock
	view.resting("", 0)
	game.windows.close()
	for k: String in Needs.KEYS:
		_said[k] = mini(int(_said[k]), needs.level(k))
	GameState.toast.emit("Lunch is over. You feel a lot better." if what == "lunch" else "Break's over. You feel rested.", "good")


## A table at the restaurant.
func sit_down(p: Premises.Place) -> void:
	var h := game.signals.clock / 3600.0
	if h < float(p.map.occupancy.open) or h >= float(p.map.occupancy.close):
		GameState.toast.emit("They open at %s." % Hud.clock(float(p.map.occupancy.open) * 3600.0), "info")
		return
	if not needs.can_pay(TABLE):
		GameState.toast.emit("Lunch is $%.0f, and you only have $%.2f on you." % [TABLE, needs.wallet], "info")
		return
	if on_break or blocked() != "":
		return
	needs.wallet -= TABLE
	needs.food = minf(100.0, needs.food + 85.0)
	needs.water = minf(100.0, needs.water + 65.0)
	needs.had.meals += 1
	game.keeper.soon()
	await _sit(45, "lunch")


# ---------------------------------------------------------------- where it is

func open(what: String, where := "") -> void:
	shelf = what
	shop = where
	game.windows.show_("food")


## Buys one thing. `now` has it on the spot.
func buy(type: String, now: bool) -> bool:
	if now:
		var price: float = Needs.ITEMS[type][1]
		var why := blocked() if eating.is_empty() else "One thing at a time."
		if why == "" and not needs.can_pay(price):
			why = "You only have $%.2f on you." % needs.wallet
		if why != "":
			GameState.toast.emit(why, "info")
			return false
		needs.wallet -= price
		game.keeper.soon()
		game.windows.close()
		_start({"type": type}, func() -> void: needs.take(type))
		return true
	var to := needs.room(by_truck(LOADING))
	var no := needs.buy(type, by_truck(LOADING))
	if no != "":
		GameState.toast.emit(no, "info")
		return false
	game.keeper.soon()
	GameState.toast.emit("%s, $%.2f. %s" % [Needs.ITEMS[type][0], Needs.ITEMS[type][1], "It's in your pocket." if to == "pocket" else "It goes in the cooler in the truck."], "good")
	return true


## The cooler stands behind the passenger's seat, or hangs under the cab of a big truck, of whatever they drive now.
func _cooler() -> void:
	var t := game.truck
	if is_instance_valid(_box) and _box.get_parent() == t and _box.info.get("kind", "") == t.kind:
		return
	if is_instance_valid(_box):
		_box.queue_free()
	var at := Vector3(1.05 if t.kind == "service" else 1.14, 1.35, -0.85)
	var size := Vector3(0.14, 0.9, 0.5)
	if t.kind == "crew":
		at = Vector3(1.0, 1.35, 0.42)
	if t.kind == "parking":
		at = Vector3(0.88, 0.95, 0.62)
	if t is RoadTruck or t is TrashTruck:
		var q := (t as RoadTruck).seat() if t is RoadTruck else TrashModels.places((t as TrashTruck).p)
		at = Vector3(1.12 if t is RoadTruck else -float(q.side) * (float((t as TrashTruck).p.w) + 0.05), 0.55, float(q.front) + 0.56)
		size = Vector3(0.14, 0.4, 0.6)
		if t is CompactTruck:
			at = Vector3(0.60, 0.56, -0.03)      # on the water tank
	_box = Usable.make(t, at, size, "Your cooler", func() -> void: open(""), "Food, drink and breaks")
	_box.second = func() -> void: have_something()
	_box.second_hint = func() -> String:
		var it := needs.best(needs.at_hand(true))
		return "" if it.is_empty() else "Have your " + str(Needs.ITEMS[it.type][0]).to_lower()
	_box.hold = 0.3
	_box.info.kind = t.kind
	_box.collision_layer = Usable.LAYER if _live else 0


## The sign, the awning and the brick of a corner store, before it is built.
static func paint(p: Premises.Place) -> void:
	var n := absi(int(p.id.get_slice("_", 1)))
	for q: Dictionary in p.map.props:
		if q.get("model", "") == "shop_sign":
			q.opts.text = str(p.d.name).to_upper()
		elif q.get("model", "") == "awning":
			q.opts = {"cloth": CLOTHS[n % CLOTHS.size()]}
	var wall: String = WALLS[n % WALLS.size()]
	for f: Dictionary in p.map.floors:
		for w: Dictionary in f.walls:
			if w.has("outside"):
				w.outside = wall
	for r: Dictionary in p.map.roofs:
		r.edge = wall


## What can be had in a building that has just been built.
func _fit(p: Premises.Place) -> void:
	_things = _things.filter(func(u: Variant) -> bool: return is_instance_valid(u))
	var store: bool = p.d.plan in STORES
	for q: Dictionary in p.map.get("props", []):
		var u: Usable = null
		var m: String = q.get("model", "")
		if store:
			if SHOPS.has(m):
				u = _on(p, q, {"cooler": "Cold drinks", "gondola": "Snacks and sandwiches", "kitchenette": "Coffee and hot food", "checkout": "The counter"}[m], open.bind(SHOPS[m], p.d.name), "See what they have")
		elif m in ["water_cooler", "drinking_fountain"]:
			u = _on(p, q, "Water", func() -> void:
				if eating.is_empty() and blocked() == "":
					_start({"type": "water"}, func() -> void: needs.take("water")), "Have a drink")
			u.second = _fill.bind("bottle")
			u.second_hint = "Fill your bottle"
			u.hold = 1.5
		elif m == "kitchenette":
			u = _on(p, q, "Sink and coffee maker", _fill.bind("bottle"), "Fill your bottle", 0.45)
			u.second = _fill.bind("thermos")
			u.second_hint = "Fill your thermos with coffee"
			u.hold = 2.0
		elif m == "fridge" and is_same(p, home()):
			u = _on(p, q, "Fridge", func() -> void:
				var no := needs.pack_lunch()
				GameState.toast.emit(no if no != "" else "Lunch is packed, with an apple. It's in the cooler in the truck.", "info" if no != "" else "good"), func() -> String: return "" if needs.packed else "Pack your lunch")
		elif m == "vending":
			u = _on(p, q, "Vending machine", open.bind("machine", "Vending machine"), "See what's in it")
		elif m == "host_stand" and p.d.plan == "restaurant":
			u = _on(p, q, "A table for one", sit_down.bind(p), "Sit down for lunch, $%.0f" % TABLE)
		if u:
			_things.append(u)


func _on(p: Premises.Place, q: Dictionary, name_: String, act: Callable, hint: Variant, over := 0.0) -> Usable:
	var a := Vector3(q.box[0], q.box[1], q.box[2])
	var b := Vector3(q.box[3], q.box[4] + over, q.box[5])
	var u := Usable.make(p.root, (a + b) / 2.0, b - a + Vector3.ONE * 0.06, name_, act, hint)
	u.collision_layer = Usable.LAYER if _live else 0
	u.set_meta("model", q.model)
	return u


func _fill(what: String) -> void:
	if needs.fill(what, by_truck(LOADING)):
		_noise.stream = NeedsHud.pour()
		_noise.volume_db = -14.0
		_noise.pitch_scale = 1.0
		_noise.play()
		GameState.toast.emit("Your water bottle is full." if what == "bottle" else "The thermos is full of hot coffee.", "good")
	else:
		GameState.toast.emit("Your %s is in the truck. Bring it, or bring the truck closer." % ("water bottle" if what == "bottle" else "thermos"), "info")
