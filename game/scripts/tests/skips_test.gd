extends Node
## What it costs to skip a drive, with no screen: by distance and by how many there were that day, on every page that has
## a button for it, in every trade; what is free; the morning, saving, an older save and a shared company; and that the
## price fits on the buttons in the smallest window with the largest words. It needs a built map.
##   godot --headless --path game res://scenes/skips_test.tscn -- --test
## `--only=water,snow` takes some of the trades.

const USUAL := 1200.0               # metres to a usual call

var bad := 0
var n := 0
var game: Game
var w: Windows
var dir := ""
var only: PackedStringArray = []


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	only = str(GameState.args.get("only", "")).split(",", false)
	dir = OS.get_temp_dir().path_join("city_works_skips_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	Saves.folder = dir
	_prices()
	await _city()
	Saves.finish()
	Saves.folder = Saves.HOME
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	print("skips: %d checks, %d failed" % [n, bad])
	get_tree().quit(1 if bad else 0)


# ---------------------------------------------------------------- the numbers

func _prices() -> void:
	ok(Skips.price(40.0, 5, 300.0) == 0.0, "a few steps are free")
	var row := range(6).map(func(i: int) -> float: return Skips.price(USUAL, i, 300.0))
	print("a call that pays $300, %d m off: %s" % [int(USUAL), row])
	ok(row[0] > 5.0 and row[0] <= 30.0, "the first is a small part of the pay: %s" % row[0])
	ok(row[4] >= 180.0 and row[4] <= 300.0, "the fifth is most of it: %s" % row[4])
	for i in 5:
		ok(row[i + 1] > row[i], "each costs more than the last: %s" % [row])
	ok(row.all(func(x: float) -> bool: return x == roundf(x)), "in whole dollars")
	ok(Skips.price(3000.0, 0, 300.0) > Skips.price(1500.0, 0, 300.0) and Skips.price(1500.0, 0, 300.0) > Skips.price(300.0, 0, 300.0), "farther costs more")
	for pay: float in [60.0, 120.0, 300.0, 9200.0]:
		for i: int in [0, 4, 9, 500]:
			ok(Skips.price(9000.0, i, pay) <= minf(pay * Skips.SHARE + 1.0, Skips.MOST), "never more than a job's pay")
	ok(Skips.price(USUAL, 9, 0.0) <= Skips.USUAL, "nor with no job in hand")
	# A round with thirty stops, every one of them skipped.
	var had := 0.0
	for i in 30:
		had += Skips.price(300.0, 3, 380.0, had)
	ok(had == 380.0, "a whole round costs no more than it pays: %s" % had)
	var some := {"kind": "trash", "call": 12.0}
	ok(Skips._same(some, "trash") and not Skips._same(some, "haul") and not Skips._same({"kind": "", "call": 12.0}, ""), "a call goes up one step, and trips with no call one each")


# ---------------------------------------------------------------- finding and pressing

func _frames(k: int) -> void:
	for i in k:
		await get_tree().process_frame


## The buttons for a trip on what is open, by how their words begin.
func _buttons(root: Node, words: String) -> Array:
	return root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.is_queued_for_deletion() and b.is_visible_in_tree() and b.text.begins_with(words))


static func _price_on(b: Button) -> float:
	return float(b.text.get_slice("($", 1).trim_suffix(")")) if "($" in b.text else 0.0


## Presses it, waits for the trip to be over, and says whether what it said is what was paid.
func _press(root: Node, words: String, what: String, dear := true) -> void:
	var l := _buttons(root, words)
	ok(l.size() == 1, "%s: there is a button \"%s\"" % [what, words])
	if l.is_empty():
		return
	var b: Button = l[0]
	var c := _price_on(b)
	ok((c > 0.0) == dear, "%s: \"%s\" %s" % [what, b.text, "says what it costs" if dear else "is free"])
	var money: float = game.work.money
	var count: int = game.skips.today().trips
	b.pressed.emit()
	var paid: float = money - game.work.money
	ok(is_equal_approx(paid, c) and game.skips.today().trips == count + int(dear), "%s: that is what is paid: %.2f for \"%s\"" % [what, paid, "" if not is_instance_valid(b) else b.text])
	await _still()


func _still() -> void:
	await _frames(3)
	var end := Dice.msec() + 60000
	while game._moving and Dice.msec() < end:
		await get_tree().process_frame
	await _frames(2)


func _tablet(tab: String) -> Node:
	w._tab = tab
	w.show_("tablet")
	await _frames(3)
	return w


func _off(metres: float) -> void:
	var p := game.player.global_position + Vector3(metres, 0, 0)
	if game.player.truck:
		game.truck.get_out()
	game.player.global_position = p


# ---------------------------------------------------------------- in the city

func _city() -> void:
	GameState.trade = "signal"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Dice.msec() + 80000
	while Dice.msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game == null or not game.ready_:
		return
	w = game.windows
	if only.is_empty() or only.has("signal"):
		await _signal()
		await _kept()
		await _free()
		await _shared()
		await _fits()
	for id: String in game.crews:
		if game.crews[id] is RoamCrew or not only.is_empty() and not only.has(id):
			continue
		await _trade(game.crews[id])


func _far_call() -> void:
	var jobs := game.jobs
	if not jobs.active.is_empty():
		jobs.active = {}
		game.skips.today()           # as any page does while there is no call
	var s: SignalSite = game.signals.corners.filter(func(q: SignalSite) -> bool: return Jobs.suits("controller_off", q) and q.at.distance_to(game.player.global_position) > 900.0 and not jobs._busy(q))[0]
	jobs.take(jobs.make("controller_off", s))


func _signal() -> void:
	game.started = false
	GameState.trade = "signal"
	await game.begin("new")
	ok(game.skips.today().n == 0, "a new career begins with none")
	_far_call()
	var root := await _tablet("Jobs")
	ok(not _says(root, "Skips cost more"), "nothing is explained before it gets dearer")
	await _press(root, "Skip the drive", "the tablet")
	ok(game.player.global_position.distance_to(game.jobs.active.site.at) < 90.0, "and they are there")
	var usual := func() -> float: return game.skips.way("", game.player.global_position + Vector3(USUAL, 0, 0), func() -> void: pass).cost
	var first: float = usual.call()
	ok(first == Skips.price(USUAL, 0, game.jobs.active.pay, game.skips.today().call), "another trip for the same call costs no more: %s" % first)
	_far_call()
	root = await _tablet("Jobs")
	ok(_says(root, "Skips cost more with every call"), "then the page says why")
	w.close()
	game.devices.phone.show_app("Jobs")
	await _frames(3)
	ok(_says(game.devices.phone, "Skips cost more with every call"), "and so does the phone")
	await _press(game.devices.phone, "Skip the drive", "the phone")
	ok(usual.call() > first * 1.5, "as far again costs more each time: %s, then %s" % [first, usual.call()])
	_far_call()
	await _press(await _tablet("Map"), "Drive there now", "the map")
	# Another place is picked on the map: its price is another.
	root = await _tablet("Map")
	var by_far := game.signals.sites.duplicate()
	by_far.sort_custom(func(a: SignalSite, b: SignalSite) -> bool: return a.at.distance_to(game.player.global_position) < b.at.distance_to(game.player.global_position))
	game.skips.today().n = 0
	w._map.picked.emit(by_far[3])
	var near := _price_on(_buttons(root, "Drive there now")[0])
	w._map.picked.emit(by_far[-1])
	ok(_price_on(_buttons(root, "Drive there now")[0]) > near, "a place farther off costs more")
	w.close()
	# The report says what it came to.
	var r := {"kind": game.jobs.active.kind}
	game.skips.today().merge({"kind": r.kind, "call": 45.0}, true)
	game.skips._done(r)
	ok(r.skipped == 45.0 and "Skipped drives $45" in Skips.on_report(r) and game.skips.today().call == 0.0, "the report says what was skipped for the call: %s" % r)
	ok(Skips.on_report({}) == "", "and nothing when nothing was")
	# Once a call has cost all it pays, the rest of it is free.
	game.skips.today().merge({"n": 7, "kind": r.kind, "call": game.jobs.active.pay}, true)
	_off(700.0)
	root = await _tablet("Jobs")
	ok(_says(root, "the rest of them are free"), "it says why they are free now")
	await _press(root, "Skip the drive", "a call that has cost all it pays", false)
	game.jobs.give_up()
	ok(game.skips.today().call == 0.0 and game.skips.today().kind == "", "a call that is given up is forgotten")
	# An account with nothing in it keeps nobody where they are.
	game.skips.today().merge({"n": 2}, true)
	game.jobs.money = 0.0
	_far_call()
	await _press(await _tablet("Jobs"), "Skip the drive", "with no money")
	ok(game.jobs.money < 0.0 and game.player.global_position.distance_to(game.jobs.active.site.at) < 90.0, "they get there on credit")
	game.jobs.active = {}
	# The pages of food and fuel.
	_off(500.0)
	var v := VBoxContainer.new()
	add_child(v)
	NeedsPage.you(game.upkeep, v, func() -> void: pass, func() -> void: pass, true)
	await _press(v, "Skip the drive", "food")
	for q in v.get_children():
		q.free()
	_off(500.0)
	FuelPage._place(game.fueling, v, game.fueling.nearest(), "Nearest station", "", func() -> void: pass)
	await _press(v, "Skip the drive", "fuel")
	for q in v.get_children():
		q.free()
	_off(900.0)
	game.truck.dry = true
	FuelPage._place(game.fueling, v, game.fueling.nearest(), "Nearest station", "", func() -> void: pass)
	ok(_buttons(v, "Skip the drive").all(func(b: Button) -> bool: return _price_on(b) == 0.0), "out of fuel it is free")
	game.truck.dry = false
	v.free()
	# A storm.
	if game.storms.start(game.player.global_position):
		root = await _tablet("Jobs")
		var go := _buttons(root, "Go ($")
		ok(not go.is_empty(), "the dark signals of a storm say it too")
		if not go.is_empty():
			var c := _price_on(go[0])
			var money: float = game.jobs.money
			go[0].pressed.emit()
			ok(is_equal_approx(money - game.jobs.money, c), "and that is what is paid")
			await _still()
		game.storms.clear()
	# A timing study.
	var pro := game.projects
	pro.take(pro.make(pro.streets[0], 0))
	_off(900.0)
	await _press(await _tablet("Timing"), "Go to", "a timing study")
	pro.give_up()
	# And back to the shop, where the day ends.
	game.shop_day.from_shop = true
	_off(900.0)
	await _press(await _tablet("Office"), "Go back to the shop", "the office page")
	game.shop_day.from_shop = false
	w.close()
	# The way home: a drive like any other, until the shift is over.
	var shop := func() -> Dictionary: return game.skips.way("Home", game.player.global_position + Vector3(900, 0, 0), func() -> void: pass, true)
	game.career.now = Career.START + 200.0
	ok(shop.call().cost > 0.0, "back to the shop costs something during the shift")
	game.career.now = Career.END + 5.0
	ok(shop.call().cost == 0.0 and shop.call().text == "Home", "and nothing once it is over")
	ok(game.skips.way("Out", game.player.global_position + Vector3(900, 0, 0), func() -> void: pass).cost > 0.0, "but any other way does")
	game.career.now = Career.START + 200.0
	# The page that ends the day.
	var t := game.skips.today()
	t.merge({"n": 3, "trips": 3, "cost": 1105.0}, true)
	w._day_done(game.career.clock_out())
	await _frames(2)
	ok(_says(w, "Skipped drives") and _says(w, "3, for $1,105"), "the day's page says what they came to")
	w.close()
	await game.next_day()
	ok(game.skips.today().n == 0 and game.skips.today().cost == 0.0, "in the morning it starts over")


func _says(root: Node, words: String) -> bool:
	return root.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return not l.is_queued_for_deletion() and words in l.text)


# ---------------------------------------------------------------- saving

func _again(how := "continue") -> void:
	game.keeper.forced = true
	game.save_now()
	game.keeper.forced = false
	Saves.finish()
	game.skips._all = {}
	game.started = false
	await game.begin(how)


func _kept() -> void:
	game.skips.today().n = 0
	game.jobs.active = {}
	_far_call()
	await _press(await _tablet("Jobs"), "Skip the drive", "before saving")
	var d := game.skips.today().duplicate()
	await _again()
	ok(game.skips.today().n == 1 and game.skips.today().cost == d.cost and d.cost > 0.0, "saving and loading does not start it over: %s, was %s" % [game.skips.today(), d])
	ok(game.skips.today().call == d.call and game.skips.today().kind == d.kind, "nor what the call has cost")
	# Out of bed for a call is a day of its own, and so is the morning after.
	game.career.night = true
	ok(game.skips.today().n == 0, "a night on call begins with none")
	game.skips.today().n = 4
	game.career.night = false
	ok(game.skips.today().n == 0, "and the morning after it too")
	game.skips.today().n = 4
	game.skips._save()
	# A career that was saved before there was a price.
	Saves.finish()
	for f in DirAccess.get_files_at(dir):
		if f.begins_with("skips.json"):
			DirAccess.remove_absolute(dir.path_join(f))
	await _again()
	ok(game.skips.today().n == 0 and game.jobs.money != 0.0, "an older save opens with none")
	# Nonsense in the file.
	game.skips._all[game.skips._key] = {"day": game.skips.today().day, "n": -4.0, "cost": -2, "kind": 7}
	ok(game.skips.today().n == 0 and game.skips.today().cost == 0.0 and game.skips.today().call == 0.0, "nonsense in the file is put right")
	game.skips.today().n = 3
	game.skips._save()
	await _again("new")
	ok(game.skips.today().n == 0, "a new career does not begin with those of the one before")
	await _again()
	ok(game.skips.today().n == 0, "nor when it is opened again")


# ---------------------------------------------------------------- what is free

func _free() -> void:
	game.first.forced = true
	GameState.first_told = false
	game.first.begin()
	ok(game.first.on, "a new player is shown the way")
	_far_call()
	await _press(await _tablet("Jobs"), "Skip the drive", "a new player's first steps", false)
	while game.first.on:
		game.first.skip()
	game.first.forced = false
	game.jobs.active = {}
	game.started = false
	await game.begin("practice")
	game.skips.today().n = 6
	_far_call()
	var root := await _tablet("Jobs")
	ok(not _says(root, "Skips cost more"), "practice has nothing to explain")
	await _press(root, "Skip the drive", "practice", false)
	game.jobs.active = {}
	await game.lesson(Coach.all().keys()[0])
	_off(800.0)
	await _press(await _tablet("Jobs"), "Skip the drive", "a lesson", false)
	game.jobs.give_up()
	game.skips.today().n = 0


# ---------------------------------------------------------------- in a company

func _shared() -> void:
	game.started = false
	await game.begin("new")
	game.skips.today().n = 4
	var own: String = game.skips._key
	# In somebody else's company the count is another, and it stays on this computer.
	Saves.away = {}
	var told := []
	Saves.sent = func(f: String, _t: String) -> void: told.append(f)
	game.skips.begin("continue")
	ok(game.skips._key != own and game.skips.today().n == 0, "in another's company the count is its own")
	var money: float = game.jobs.money
	var far := game.player.global_position + Vector3(1200, 0, 0)
	var q := game.skips.way("Go", far, func() -> void: pass)
	q.act.call()
	ok(q.cost > 0.0 and is_equal_approx(money - game.jobs.money, q.cost), "the company pays")
	ok(not told.has("skips.json"), "the count is not sent to the host")
	Saves.finish()
	game.skips._all = {}
	game.skips.begin("continue")
	ok(game.skips.today().n == 1, "who leaves and comes back goes on with theirs")
	Saves.away = null
	Saves.sent = Callable()
	game.skips._key = own
	game.jobs.active = {}


# ---------------------------------------------------------------- every trade

func _trade(c: Crew) -> void:
	game.started = false
	GameState.trade = c.id
	await game.begin("new")
	c.set_process(false)
	ok(game.skips.today().n == 0, "%s: begins with none" % c.id)
	if c is DispatchTrade:
		return
	c.money = 1000.0
	if c.active.is_empty():
		if c.open.is_empty():
			c.fill(game.player.global_position)
		ok(not c.open.is_empty(), "%s: there is a call" % c.id)
		if c.open.is_empty():
			return
		c.take(c.open[0])
	await _frames(5)
	# Far enough from it that there is something to skip, wherever it is.
	if c.far(c.active) < 400.0 or c.way_to(c.active).distance_to(game.player.global_position) < 400.0:
		_off(900.0)
	var root := await _tablet("Jobs")
	await _press(root, "Skip the drive", c.id)
	if c is SnowCrew and not (c as SnowCrew).by_hand() or c is SweepCrew:
		# The truck too: at the shed there is nothing to go back for.
		_off(900.0)
		game.truck.put(game.player.global_position, Vector3.FORWARD)
		await _press(await _tablet("Jobs"), "Back to the", c.id + ", for another load")
	if c is TowTrade:
		_off(900.0)
		var q := (c as TowTrade)._yard_way("Take it to the yard")
		ok(q.cost > 0.0 and q.text == "Take it to the yard ($%d)" % int(q.cost), "tow: so does the way to the yard: %s" % q.text)
	if c is MedicTrade:
		var stage: String = c.active.info.get("stage", "")
		c.active.info.stage = "aboard"
		ok(game.skips.way("Go", game.player.global_position + Vector3(900, 0, 0), func() -> void: pass).cost == 0.0, "medic: the partner drives to the hospital, and that is free")
		c.active.info.stage = stage
	game.skips.today().merge({"n": 9, "call": 0.0}, true)
	_off(900.0)
	await _narrow(await _tablet("Jobs"), c.id)
	await _narrow(await _tablet("Map"), c.id + ", map")
	sized(1600, 900, 1.0)
	w.close()
	c.give_up()
	# With no call in hand the map has the way back.
	if c.id in ["water", "fire", "metro"]:
		game.skips.today().n = 0
		_off(900.0)
		await _press(await _tablet("Map"), "Drive there now" if c.id == "fire" else "Back to the", c.id + ", back")
	c.set_process(true)


# ---------------------------------------------------------------- the words on the buttons

func sized(x: int, y: int, words: float) -> void:
	get_window().size = Vector2i(x, y)
	GameState.ui_scale = words
	GameState.save_settings()


## With the largest words in the smallest window, and three figures in the price, nothing is cut off at the side.
func _narrow(_root: Node, what: String) -> void:
	sized(1280, 720, 1.6)
	await _frames(3)
	w.show_("tablet")
	await _frames(4)
	var room: Rect2 = get_viewport().get_visible_rect().grow(1.0)
	for b: Button in w._root.find_children("*", "Button", true, false):
		if b.is_queued_for_deletion() or not b.is_visible_in_tree():
			continue
		var at := b.get_global_rect()
		var clip := room
		var up := b.get_parent()
		while up != null and up != w:
			if up is ScrollContainer:
				clip = (up as ScrollContainer).get_global_rect().grow(1.0)
				break
			up = up.get_parent()
		ok(at.position.x >= clip.position.x and at.end.x <= clip.end.x, "%s: \"%s\" fits, %s in %s" % [what, b.text, at, clip])


func _fits() -> void:
	game.started = false
	await game.begin("new")
	game.skips.today().n = 9
	_far_call()
	game.coach.turn(true)
	for tab: String in ["Jobs", "Map", "Office"]:
		await _narrow(await _tablet(tab), "signal, " + tab)
	sized(1600, 900, 1.0)
	w.close()
	game.coach.turn(false)
	var phone := game.devices.phone
	phone.show_app("Jobs")
	await _frames(4)
	var l := _buttons(phone, "Skip the drive ($")
	ok(l.size() == 1 and l[0].get_global_rect().end.x <= phone.screen.root.get_viewport_rect().size.x + 1.0, "it fits on the phone")
	game.devices.put_away()
	game.jobs.give_up()
