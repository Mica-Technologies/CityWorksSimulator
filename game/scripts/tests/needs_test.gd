extends Node3D
## Tests of food, drink and rest, without a window:
##   godot --headless --path game res://scenes/needs_test.tscn -- --test
## Hard work, heat and dark hours take more out of the technician, running low shows and never stops anybody, what
## is eaten helps and is gone, money is the technician's own, and switched off none of it is there.

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	_rates()
	_effects()
	_off()
	_food()
	_money()
	_day()
	_kept()
	_words()
	await _settings()
	_map()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _new(how: int = Needs.REALISTIC) -> Needs:
	var n := Needs.new()
	n.setting = how
	return n


## What an hour takes: {water, food, energy}.
func _hour(how: int, effort: float, hour: float, weather: int, gear := 1.0) -> Dictionary:
	var n := _new(how)
	var was := {"water": n.water, "food": n.food, "energy": n.energy}
	for i in 60:
		n.step(1.0, effort, hour, weather, gear)
	return {"water": was.water - n.water, "food": was.food - n.food, "energy": was.energy - n.energy}


func _rates() -> void:
	var last := {"water": 0.0, "food": 0.0, "energy": 0.0}
	for e: String in ["rest", "ride", "stand", "walk", "work", "run"]:
		var h := _hour(Needs.REALISTIC, Needs.EFFORT[e], 9.0, 0)
		for k: String in Needs.KEYS:
			check(h[k] > last[k], "%s: takes more %s than the one before" % [e, k])
		last = h
	var stand: float = Needs.EFFORT.stand
	check(_hour(2, stand, 15.0, 0).water > 1.4 * _hour(2, stand, 6.0, 0).water, "a hot afternoon makes thirsty")
	check(_hour(2, stand, 15.0, 2).water < _hour(2, stand, 15.0, 0).water, "rain is cooler")
	check(_hour(2, stand, 2.0, 0).energy > 1.5 * _hour(2, stand, 10.0, 0).energy, "a night call is tiring")
	check(_hour(2, stand, 10.0, 3).energy > 1.2 * _hour(2, stand, 10.0, 0).energy, "a storm is tiring")
	check(_hour(2, stand, 10.0, 0, 1.35).water > _hour(2, stand, 10.0, 0).water, "heavy clothes are hot")
	check(_hour(1, stand, 10.0, 0).water < 0.6 * _hour(2, stand, 10.0, 0).water, "relaxed is slower")
	check(Needs.warmth(15.0, 0) > Needs.warmth(5.0, 0) + 15.0, "the afternoon is warmer than the morning")
	# One long step is as good as many short ones, near enough.
	var a := _new()
	var b := _new()
	a.step(30.0, 1.0, 9.0, 0)
	for i in 1800:
		b.step(1.0 / 60.0, 1.0, 9.0, 0)
	check(absf(a.water - b.water) < 0.05, "steps add up")
	# A quiet day: they notice on the way, and are not at the bottom by the end.
	for how: int in [1, 2]:
		var n := _new(how)
		var first := -1.0
		for i in 510:
			n.step(1.0, 1.2, 7.0 + i / 60.0, 0)
			if first < 0.0 and n.level("water") > 0:
				first = i / 60.0
		check(first > (1.5 if how == 2 else 3.5), "setting %d: thirst waits for a while (%.1f h)" % [how, first])
		if how == 1:
			check(n.energy > Needs.POOR, "relaxed: a day can be got through without a break")


func _effects() -> void:
	for how: int in [1, 2]:
		var n := _new(how)
		check(n.pep() == 1.0 and n.toil() == 1.0 and n.narrow() == 0.0, "nothing shows at first")
		n.water = Needs.LOW - 1.0
		check(n.level("water") == 1 and n.pep() == 1.0 and n.toil() == 1.0, "a first word costs nothing")
		n.water = Needs.POOR - 4.0
		check(n.level("water") == 2 and n.pep() < 1.0 and n.toil() > 1.0 and n.narrow() == 0.0, "then it slows them a little")
		var was := n.pep()
		for i in 3000:
			n.step(1.0, Needs.EFFORT.run, 15.0, 0)
		check(n.water == 0.0 and n.food == 0.0 and n.energy == 0.0 and n.level("food") == 3, "it stops at nothing")
		check(n.pep() < was and n.narrow() > 0.0, "it shows the most at the worst")
		check(n.pep() >= 0.7 and n.toil() <= 1.5 and n.narrow() <= 0.7, "and they can always go on")
	check(_worst(1).pep() > _worst(2).pep() and _worst(1).toil() < _worst(2).toil(), "relaxed is milder")


func _worst(how: int) -> Needs:
	var n := _new(how)
	n.water = 0.0
	n.food = 0.0
	n.energy = 0.0
	return n


func _off() -> void:
	var h := _hour(Needs.OFF, Needs.EFFORT.run, 15.0, 3)
	check(h.water == 0.0 and h.food == 0.0 and h.energy == 0.0, "off: nothing is used up")
	var n := _worst(Needs.OFF)
	check(n.pep() == 1.0 and n.toil() == 1.0 and n.narrow() == 0.0, "off: nothing shows, however low")
	var p := Player.new()
	check(p.pep == 1.0 and p.toil == 1.0, "a player without it runs and works as ever")
	p.free()
	check("needs" in GameState.KEPT, "the setting is kept")
	check(GameState.fresh.needs == Needs.RELAXED, "it begins relaxed")
	check(GameState.automated, "this is a test run")


func _food() -> void:
	for type: String in Needs.ITEMS:
		var q: Array = Needs.ITEMS[type]
		check(q.size() == 8 and q[1] >= 0.0 and q[5] >= 2.0, "%s is whole" % type)
		var n := _new()
		n.water = 40.0
		n.food = 40.0
		n.energy = 40.0
		n.take(type)
		for i in 3:
			check(is_equal_approx(n.get(Needs.KEYS[i]), 40.0 + float(q[2 + i])), "%s gives its %s" % [type, Needs.KEYS[i]])
		check(Needs.about(type) != "Good for ", "%s is good for something" % type)
	for s: String in Needs.SHELVES:
		for type: String in Needs.SHELVES[s]:
			check(Needs.ITEMS.has(type) and Needs.ITEMS[type][1] > 0.0, "%s: %s has a price" % [s, type])
	var n := _new()
	n.water = 20.0
	var it := n.best(n.at_hand(true))
	check(it.get("type", "") == "bottle", "thirsty: the water bottle")
	check(n.best(n.at_hand(false)).is_empty(), "nothing in the pocket yet")
	for i in 4:
		n.finish(it)
	check(it.left == 0 and n.cooler.has(it), "the bottle is empty and still theirs")
	check(n.water == 100.0, "and never more than full")
	check(n.at_hand(true).is_empty(), "nothing left")
	check(n.fill("bottle", true) and it.left == 4, "filled again")
	check(not n.fill("bottle", false), "not from far away")
	check(n.fill("thermos", true), "coffee in the thermos")
	check(n.pack_lunch() == "" and n.pack_lunch() != "", "one lunch a day")
	n.food = 20.0
	it = n.best(n.at_hand(true))
	check(it.type == "lunch", "hungry: the lunch")
	n.finish(it)
	check(not n.cooler.any(func(q: Dictionary) -> bool: return q.type == "lunch"), "it is eaten")
	n = _new()
	n.water = 100.0
	n.food = 100.0
	check(n.best(n.at_hand(true)).is_empty(), "full: nothing helps")
	var b: Dictionary = n.cooler[0]
	check(n.move(b) and is_same(n.pocket[0], b) and n.move(b) and n.pocket.is_empty(), "in the pocket and back")


func _money() -> void:
	var n := _new()
	n.wallet = 5.0
	check(n.buy("water", false) == "" and is_equal_approx(n.wallet, 3.0) and n.pocket.size() == 1, "bought and in the pocket")
	check(n.buy("sandwich", false) != "" and is_equal_approx(n.wallet, 3.0), "not without the money")
	n.wallet = 100.0
	check(n.buy("bar", false) == "" and n.buy("bar", false) != "", "two in the pocket and no more")
	check(is_equal_approx(n.wallet, 98.0), "what does not fit is not paid for")
	while n.buy("apple", true) == "":
		pass
	check(n.cooler.size() == Needs.COOLER, "the cooler fills up")
	n.wallet = 0.0
	check(n.pay_day(0.0) == Needs.PAY and n.pay_day(0.0) == 0.0, "paid once a day")
	n.morning()
	check(n.pay_day(60.0) > Needs.PAY, "more for overtime")


func _day() -> void:
	var n := _new()
	n.energy = 30.0
	n.rest(15.0)
	check(n.energy > 50.0, "a break helps")
	n.breaks.append({"what": "lunch", "at": 43200.0, "minutes": 30})
	check(n.lunch_taken() and "Lunch at 12:00 PM, 30 minutes" in n.summary(), "lunch is on the timesheet: " + n.summary())
	n.woken()
	check(n.energy < 60.0, "out of bed at night")
	n.morning()
	check(n.energy == 100.0 and n.breaks.is_empty() and not n.packed, "a new day")


func _kept() -> void:
	var n := _new()
	n.water = 41.5
	n.wallet = 12.25
	n.pack_lunch()
	n.put("tea", true)
	n.finish(n.cooler[0])
	n.breaks.append({"what": "break", "at": 36000.0, "minutes": 15})
	var m := _new()
	m.unpack(JSON.parse_string(JSON.stringify(n.pack())))
	check(JSON.stringify(m.pack()) == JSON.stringify(n.pack()) or is_equal_approx(m.water, n.water) and m.pocket == n.pocket and m.cooler == n.cooler and m.breaks == n.breaks, "the same after it is read back")
	m.unpack({"water": 400.0, "pocket": [{"type": "gold", "left": 1}], "cooler": []})
	check(m.water == 100.0 and m.pocket.is_empty() and m.cooler.size() == 2, "a spoilt file does no harm")


func _words() -> void:
	check("{snack}" != Keys.fill("{snack}"), "the key has a name")
	for a: Array in Keys.LIST:
		check(a[0] == "snack" or int(a[3]) != KEY_X, "nothing else is on the key")
		var other := Keys.taken(Keys.of(a[0]), a[0])
		check(other == "", "%s has a key of its own, and not that of %s" % [a[0], other])
	check(Keys.taken(KEY_T, "siren") == "" and Keys.taken(KEY_T, "plow_wing") == "plow_press" and Keys.taken(KEY_X, "trash_stop") == "snack", "two vehicles can share a key, but not with what works in the cab")
	check(Keys.taken(KEY_R, "tow_winch_in") == "mop" and Keys.taken(KEY_T, "tow_winch_in") == "tow_lights" and Keys.taken(KEY_T, "tow_lights") == "", "the levers of the tow truck are worked on foot, so its keys keep clear of what hands do")
	check(Keys.taken(KEY_R, "plow_blade") == "" and Keys.taken(KEY_KP_8, "arms_up") == "" and Keys.taken(KEY_T, "arm_up") == "trash_pto", "nor with the rest of the same truck")
	check(Keys.taken(KEY_W, "train_power") == "" and Keys.taken(KEY_W, "forward") == "" and Keys.taken(KEY_S, "train_power") == "train_brake" and Keys.taken(KEY_E, "train_horn") == "use", "a train is driven with the keys for walking, but not with what works in its cab")
	check(Keys.taken(KEY_S, "desk_answer") == "desk_send" and Keys.taken(KEY_V, "desk_send") == "talk" and Keys.taken(KEY_A, "left") == "", "the dispatcher's desk keeps clear of itself and of what works while its page is open")
	for q: String in Keys.USES:
		check(InputMap.has_action(q), "%s is a key" % q)
	var named := {}
	for q: Array in PlowTruck.KEYS + SweeperTruck.KEYS + TowTruck.KEYS + TrashTruck.KEYS + TrashTruck.KEYS_SIDE + TrashTruck.KEYS_FRONT:
		check(InputMap.has_action(q[0]) and not named.has(q[0]), "%s can be changed in the settings" % q[0])
		named[q[0]] = true
	for q: Array in VacTruck.SWITCHES:
		check(SweeperTruck.KEYS.any(func(k: Array) -> bool: return k[0] == q[0]), "%s is the same key in the vacuum truck as in the sweeper" % q[0])
	var own := GameState.binds
	Keys.set_up({"plow_left": KEY_F5})
	check(Keys.fill("{plow_left} and {plow_right}") == "F5 and .", "and is called by its new name: %s" % Keys.fill("{plow_left} and {plow_right}"))
	Keys.set_up(own)
	for k: String in Needs.KEYS:
		check(UI.ICONS.has(NeedsHud.ICON[k]), "%s has a mark" % k)


## Every setting is on one page, and the reset of that page puts it back and touches no other.
func _settings() -> void:
	var seen := {}
	var was := {}
	for k: String in GameState.fresh:
		was[k] = GameState.get(k)
	for p: Array in SettingsPage.PAGES:
		SettingsPage.page = p[0]
		var s := SettingsPage.new(Callable(), {"One": ["Hands", "Keys", "Meter"], "Two": ["Hands", "Irons", "", "Camera"]})
		add_child(s)
		await get_tree().process_frame
		check(not s._shown.is_empty(), "%s has settings" % p[0])
		for k in s._shown:
			check(not seen.has(k) and GameState.fresh.has(k), "%s is on one page: %s, %s" % [k, p[0], seen.get(k, "")])
			seen[k] = p[0]
		if p[0] == "Comfort":
			GameState.held_devices = not GameState.fresh.held_devices
			GameState.press_once = 1 - int(GameState.fresh.press_once)
			s._reset()
			check(GameState.held_devices == GameState.fresh.held_devices and GameState.press_once != GameState.fresh.press_once, "the reset keeps to its page")
		if p[0] == "Controls":
			check("Two: irons" in s._by_trade("keys") and "Every trade: hands" in s._by_trade("hands") and "Two: camera" in s._by_trade("gauge") and "Sanitation: open a cart's lid" in s._by_trade("mop"), "a key says what it does in each trade")
		s.queue_free()
	for k: String in was:
		GameState.set(k, was[k])
	GameState.save_settings()


## Every corner store is one and the same plan with its own front.
func _map() -> void:
	var n := 0
	var fronts := {}
	var world: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s/world.json" % GameState.map_id))
	if world is Dictionary:
		for d: Dictionary in world.premises:
			if d.plan != "corner_store":
				continue
			n += 1
			var p := Premises.Place.new()
			p.id = d.id
			p.d = d
			p.map = Premises.moved(JSON.parse_string(FileAccess.get_file_as_string("res://data/life/sites/corner_store.json")), Vector3.ZERO)
			Upkeep.paint(p)
			var models := {}
			for q: Dictionary in p.map.props:
				models[q.model] = q
			for m: String in Upkeep.SHOPS:
				check(models.has(m), "%s has its %s" % [d.name, m])
			check(models.shop_sign.opts.text == str(d.name).to_upper(), "%s has its name up" % d.name)
			check(Props.FINISHES.has(models.awning.opts.cloth), "%s has an awning" % d.name)
			fronts["%s %s" % [models.awning.opts.cloth, p.map.roofs[0].edge]] = true
		check(n >= 5, "there are corner stores about (%d)" % n)
		check(fronts.size() >= 5, "and they look different")
