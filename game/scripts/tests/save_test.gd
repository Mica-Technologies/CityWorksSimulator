extends Node
## Saving, with no screen: every trade's career goes out to a file and comes back the same, with its calls, its parts
## and what is in its truck; a damaged file gives way to the one before; an older save opens and a newer one is left
## alone; and a test writes nothing where a player's careers are. Everything it writes is in a folder of its own.
##   godot --headless --path game res://scenes/save_test.tscn -- --test
## `--only=files` leaves out the city, `--only=water,snow` takes some of the trades, `--steps` says when each was done.

var bad := 0
var n := 0
var game: Game
var dir := ""
var only: PackedStringArray = []


func ok(c: bool, what: String) -> void:
	n += 1
	if GameState.args.has("steps"):
		print("%6.1f %s" % [Time.get_ticks_msec() / 1000.0, what])
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	only = str(GameState.args.get("only", "")).split(",", false)
	dir = OS.get_temp_dir().path_join("city_works_save_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	var before := _real()
	Saves.folder = dir
	_files()
	_versions()
	_bare()
	_old_names()
	_settings()
	if not only.has("files"):
		await _city()
	Saves.finish()
	Saves.folder = Saves.HOME
	_nothing_real(before)
	_sweep(dir)
	print("saving: %d checks, %d failed" % [n, bad])
	get_tree().quit(1 if bad else 0)


## What is in the player's own folder, and when it was written.
func _real() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at(Saves.HOME):
		out[f] = [FileAccess.get_modified_time(Saves.HOME + f), FileAccess.get_md5(Saves.HOME + f)]
	return out


func _sweep(d: String) -> void:
	for f in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	for q in DirAccess.get_directories_at(d):
		_sweep(d.path_join(q))
	DirAccess.remove_absolute(d)


func _put(name_: String, text: String) -> void:
	var f := FileAccess.open(dir.path_join(name_), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _text(name_: String) -> String:
	return FileAccess.get_file_as_string(dir.path_join(name_)) if FileAccess.file_exists(dir.path_join(name_)) else ""


# ---------------------------------------------------------------- the files

func _files() -> void:
	const F := "user://a_career.json"
	ok(not Saves.has(F) and Saves.open(F).is_empty() and Keeper.about(F) == "", "no career, and nothing to say about it")
	Saves.save(F, {"money": 1.0})
	ok(Saves.has(F) and Saves.open(F).money == 1.0, "a career is there as soon as it is saved")
	Saves.save(F, {"money": 2.0})
	Saves.finish()
	ok(_text("a_career.json").contains("2.0") and _text("a_career.json.old").contains("1.0") and _text("a_career.json.new") == "", "the one before is kept, and nothing else is left over")
	for i in 40:
		Saves.save(F, {"money": 100.0 + i})
	Saves.finish()
	ok(Saves.open(F).money == 139.0, "of many at once the last one counts")
	# Cut short, as by a power cut.
	Saves.save(F, {"money": 200.0})
	Saves.save(F, {"money": 201.0})
	Saves.finish()
	var older: float = JSON.parse_string(_text("a_career.json.old")).money
	_put("a_career.json", _text("a_career.json").left(9))
	ok(Saves.open(F).get("money") == older and Saves.fell.has(Saves.at(F)), "a file cut short gives way to the one before")
	Saves.save(F, {"money": 300.0})
	Saves.finish()
	ok(Saves.open(F).money == 300.0 and JSON.parse_string(_text("a_career.json.old")).money == older and _text("a_career.json.damaged") != "", "the damaged one does not push out the good one")
	# Stopped between the two steps of putting the new one in place.
	DirAccess.rename_absolute(Saves.at(F), Saves.at(F) + ".new")
	ok(Saves.has(F) and Saves.open(F).money == 300.0, "stopped half way, the new one is found")
	for q: String in ["", ".new", ".old"]:
		_put("a_career.json" + q, "")
	ok(Saves.open(F).is_empty() and Saves.lost(F) and Keeper.about(F) != "", "with every copy gone it says so")
	Saves.write(F, "{\"money\": ")
	Saves.finish()
	ok(Saves.trouble() != "" and Saves.trouble() == "", "what cannot be read back is not put in place, and that is said once")
	# In somebody else's company.
	Saves.away = {}
	var told := []
	Saves.sent = func(f: String, t: String) -> void: told.append([f, t])
	Saves.save("user://b_career.json", {"money": 5.0})
	ok(told.size() == 1 and told[0][0] == "b_career.json" and Saves.open("user://b_career.json").money == 5.0, "in another company it goes to the host")
	Saves.save("user://needs.json", {"signal": {}}, true)
	Saves.finish()
	ok(told.size() == 1 and _text("needs.json") != "" and _text("b_career.json") == "", "and what is the player's own stays here")
	Saves.away = null
	Saves.sent = Callable()


## A job that was left before its scene stood says so in the save, and never after that: what is taken away once the scene
## stands is gone, however often the job is left.
func _bare() -> void:
	var d := {"job": Unfinished.slim({"kind": "x", "info": {"on": 1}})}
	d.job.bare = true
	var j := {"kind": "x", "info": {"on": 1, "cone": true}}
	Unfinished.lay_over(j, JSON.to_native(JSON.from_native(d.job)))
	ok(not j.has("bare"), "the job itself does not say that its scene is missing")
	ok(j.info.has("cone"), "what its scene brought stays")
	j.info.erase("cone")
	var again := {"kind": "x", "info": {"on": 1, "cone": true}}
	Unfinished.lay_over(again, JSON.to_native(JSON.from_native(Unfinished.slim(j))))
	ok(not again.info.has("cone"), "what was taken away since is gone")


func _versions() -> void:
	const F := "user://c_career.json"
	_put("c_career.json", JSON.stringify({"money": 7.0, "shop": {"orders": [{"type": "filter", "n": 1, "due": 5.0}]}}))
	var d := Saves.open(F)
	ok(int(d.v) == Saves.VERSION and d.shop.orders[0].rush == false and d.money == 7.0, "a save from before versions is brought up to date")
	var future := JSON.stringify({"v": Saves.VERSION + 1, "money": 9.0})
	_put("d_career.json", future)
	ok(Saves.newer("user://d_career.json") and Saves.open("user://d_career.json").is_empty(), "a save from a newer game is not opened")
	ok("newer version" in Keeper.about("user://d_career.json"), "and the player is told why")
	_put("f_career.json", JSON.stringify({"v": Saves.VERSION + 1, "by": "7.5.0"}))
	ok("7.5.0" in Keeper.about("user://f_career.json"), "with the version that wrote it, when it says so")
	Saves.save("user://g_career.json", {"money": 1.0})
	Saves.finish()
	ok(Saves.writer("user://g_career.json") == str(ProjectSettings.get_setting("application/config/version")), "a save says which version wrote it")
	Saves.save("user://d_career.json", {"money": 1.0})
	Saves.finish()
	ok(_text("d_career.json") == future and _text("d_career.json.old") == "", "and nothing is written over it")
	_put("e_career.json", future)
	Saves.save("user://e_career.json", {"money": 1.0})
	Saves.finish()
	ok(_text("e_career.json") == future, "not even when nobody has looked at it first")


## The folders of the names the game had before.
func _old_names() -> void:
	var here := dir.path_join("New Name")
	var old := dir.path_join("Old Name")
	DirAccess.make_dir_recursive_absolute(here)
	DirAccess.make_dir_recursive_absolute(old)
	_put("Old Name/career.json", "{\"money\": 3}")
	_put("Old Name/fire_career.json", "{\"money\": 4}")
	_put("New Name/fire_career.json.old", "{\"money\": 5}")
	GameState.bring(here, ["Old Name"])
	ok(_text("New Name/career.json") == "{\"money\": 3}", "a career comes along from the old name")
	ok(_text("New Name/fire_career.json") == "", "but not over one that has only its copy left")


func _settings() -> void:
	var f := dir.path_join("settings.cfg")
	var was := GameState.voice_db
	GameState.voice_db = -11.0
	GameState.write_settings(f)
	GameState.voice_db = -12.0
	GameState.write_settings(f)
	var c := ConfigFile.new()
	ok(c.load(f) == OK and c.get_value("settings", "voice_db") == -12.0 and _text("settings.cfg.new") == "", "new settings take the place of the old ones, with nothing left over")
	# No room beside it: a folder is in the way.
	DirAccess.make_dir_absolute(f + ".new")
	GameState.voice_db = -13.0
	GameState.write_settings(f)
	ok(c.load(f) == OK and c.get_value("settings", "voice_db") == -12.0, "settings that cannot be written leave the old ones as they were")
	DirAccess.remove_absolute(f + ".new")
	GameState.voice_db = was


## Whatever asks for it, a test does not write where the careers are.
func _nothing_real(before: Dictionary) -> void:
	GameState.args.saves = "1"
	Saves.save("user://zz_career.json", {"money": 1.0})
	if game:
		game.keeper.forced = true
		game.save_now()
		game.work.save()
	Saves.finish()
	GameState.args.erase("saves")
	ok(not Saves.on(), "a test does not save by itself")
	var after := _real()
	for f: String in after:
		ok(before.get(f) == after[f] or not (f.contains(".json") or f == "settings.cfg"), "untouched: %s" % f)
	ok(not after.has("zz_career.json"), "and nothing new is there")


# ---------------------------------------------------------------- the trades

func _city() -> void:
	GameState.trade = "water"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game == null or not game.ready_:
		return
	if only.is_empty() or only.has("signal"):
		await _signal()
	if only.is_empty() or only.has("when"):
		await _when()
	# Those with a truck of their own come last: it takes the place of the van, which the metro has standing by.
	for id: String in ["fire", "water", "paving", "radio", "cell", "power", "dispatch", "metro", "medic", "road", "snow", "sweep", "sanitation", "tow", "engine", "police", "bus", "zone", "parking"]:
		if game.crews.has(id) and (only.is_empty() or only.has(id)):
			await _trade(game.crews[id])
	for id: String in game.crews:
		ok(id in ["fire", "water", "paving", "radio", "cell", "power", "dispatch", "medic", "road", "snow", "sweep", "sanitation", "tow", "engine", "police", "bus", "zone", "parking", "metro"], "%s is in this test" % id)


func _cost(id: String) -> void:
	game.keeper.forced = true
	var all := []
	for i in 9:
		ok(game.save_now(), "%s: saved" % id)
		all.append(Saves.cost)
	all.sort()
	game.keeper.forced = false
	Saves.finish()
	print("%s: %.2f ms of a frame, %.1f at worst, %d kB" % [id, all[4], all[8], _text(game.keeper.file().get_file()).length() / 1024])


## A call as it stands on the list, in words that can be compared.
func _plain(j: Dictionary) -> String:
	return var_to_str(Keeper.pack_job(j, game.crew == null))


func _signal() -> void:
	GameState.trade = "signal"
	await game.begin("new")
	var jobs := game.jobs
	jobs.money = 4321.0
	jobs.done_count = 12
	jobs.stars_sum = 50
	game.career.order("filter", true)
	game.career.order("relay", false)
	Kit.load_up("load_switch")
	BikeBag.pack("relay")
	var whole := BikeBag.kept()
	var waiting: Array = jobs.open.map(_plain)
	var id: int = jobs.open[0].site.id
	jobs.take(jobs.open[0])
	Kit.draw("load_switch")
	var stock := BikeBag.kept()
	jobs.active.deeds.append(["looked", "monitor"])
	jobs.minutes = 11.0
	game.truck.put(game.truck.global_position + Vector3(400, 0, 0), Vector3.FORWARD)
	var at := game.truck.global_position
	_cost("signal")
	ok("right where you left it" in game.keeper.promise() and "right where you left it" in game.keeper.waiting(null), "signal: the player is told that it goes on")
	var now := game.career.now
	jobs.give_up()
	jobs.open.clear()
	jobs.money = 0.0
	jobs.done_count = 0
	Kit.reset()
	game.started = false
	await game.begin("continue")
	ok(jobs.money == 4261.0 and jobs.done_count == 12 and jobs.stars_sum == 50, "signal: money and record: %s" % jobs.money)
	ok(not jobs.active.is_empty() and jobs.active.site.id == id and jobs._did("looked") == 1 and absf(jobs.minutes - 11.0) < 0.1, "signal: the call in hand goes on where it was")
	ok(jobs.open.slice(0, waiting.size() - 1).map(_plain) == waiting.slice(1), "signal: and the others are on the list")
	ok(game.career.orders.size() == 2 and game.career.orders[0].rush, "signal: what is on order")
	ok(absf(game.career.now - now) < 1.0, "signal: the time of day")
	ok(BikeBag.has("relay") and BikeBag.kept() == stock and Kit.used == {"load_switch": 1} and is_equal_approx(Kit.spent, 45.0), "signal: every part is somewhere, one of them in the bag and one in the signal")
	await _company(id)
	await _left_changed(id)
	# Something about it cannot be put back: then it starts over, with every part.
	jobs.give_up()
	jobs.open.clear()
	Kit.reset()
	var broken: Dictionary = JSON.parse_string(_text("career.json"))
	var half: Dictionary = JSON.to_native(broken.half)
	half.done = half.done.map(func(_q: bool) -> bool: return true)
	broken.half = JSON.from_native(half)
	_put("career.json", JSON.stringify(broken))
	game.started = false
	await game.begin("continue")
	ok(jobs.active.is_empty() and jobs.open.slice(0, waiting.size()).map(_plain) == waiting and jobs.open[0].site.id == id, "signal: a call that cannot be put back as it was is on top of the list again")
	ok(BikeBag.kept() == whole and Kit.used.is_empty() and Kit.spent == 0.0, "signal: with the parts that went into it: %s, %s for %s, the bag %s and before %s" % [jobs.open[0].kind, Kit.used, Kit.spent, BikeBag.kept(), whole])
	ok(jobs.open[0].site.fine() if not jobs.open[0].site is SignalSite else Jobs._parts_good(jobs.open[0].site.cab), "signal: and nothing is left broken by it")
	# With no working day at the shop, as in a test, the start is at a signal: the way back is asked for here.
	game.keeper._where = {"truck": [at.x, at.y, at.z, 0.0]}
	ok(await game.keeper.go_back() and Vector2(game.truck.global_position.x - at.x, game.truck.global_position.z - at.z).length() < 1.0, "signal: the truck is where it was left")
	# Out with the pickup: that is what stands there again.
	game.keeper._where = {"truck": [at.x, at.y, at.z, 0.0], "pickup": true}
	ok(await game.keeper.go_back() and game.truck.kind == "crew" and game.keeper.where().get("pickup", false) and not game.truck.can_reach(game.truck.global_position), "signal: the pickup is where it was left")
	await game.bring_bucket("the bucket truck", at)
	ok(game.truck.kind == "bucket" and not game.keeper.where().has("pickup"), "signal: and the bucket truck comes when it is asked for")
	# A study.
	var pro := game.projects
	pro.offer = {}
	pro.active = {}
	pro.find_one()
	pro.take(pro.offer)
	pro.active.counted[1] = true
	pro.active.plans[0].offset = 11.0
	while pro.busy():
		await get_tree().process_frame
	pro.save()
	var was := pro.active
	pro.active = {}
	pro.restore()
	ok(not pro.active.is_empty() and pro.active.street == was.street and pro.active.plans == was.plans and pro.active.was == was.was and pro.active.counted == was.counted and pro.active.pay == was.pay, "signal: a timing study goes on")
	while pro.busy():
		await get_tree().process_frame
	ok(is_equal_approx(float(pro.active.before.index), float(was.before.index)), "signal: and is measured against the same street")
	var first: SignalSite = was.street.sites[0]
	var slot: int = Corridor.PERIODS[was.period][1] - 1
	pro.give_up()
	ok(was.old[0][1] == null or first.ctl.prog.patterns[slot] == was.old[0][1], "signal: and given up, the street has the plans it had before")
	# Clocked out, and then the game was closed.
	var day := game.career.day()
	game.career.clock_out()
	jobs.save()
	game.started = false
	await game.begin("continue")
	ok(game.career.day() > day and not game.career.turned_in and is_equal_approx(floorf(game.career.minute()), Career.START), "signal: the game was closed after clocking out, and it is the next morning")
	await _orders()


## The shop puts parts on the truck for some orders. When such an order cannot be put back, they are not there twice.
func _orders() -> void:
	var jobs := game.jobs
	for kind: String in ["borders", "relamp"]:
		jobs.give_up()
		jobs.open.clear()
		BikeBag.items.clear()
		Kit.reset()
		var fit := game.jobs.signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits(kind, q))
		ok(not fit.is_empty(), "orders: somewhere to do %s" % kind)
		if fit.is_empty():
			continue
		var before := BikeBag.kept()
		jobs.open.append(jobs.make(kind, fit[0]))
		jobs.take(jobs.open[0])
		jobs.minutes = 3.0
		var loaded := BikeBag.kept()
		ok(loaded != before, "orders: the shop put the parts for %s on the truck" % kind)
		game.keeper.forced = true
		ok(game.save_now(), "orders: %s is saved" % kind)
		game.keeper.forced = false
		Saves.finish()
		await _again()
		ok(not jobs.active.is_empty() and BikeBag.kept() == loaded, "orders: %s goes on with its parts: %s, not %s" % [kind, BikeBag.kept().get("strips"), loaded.get("strips")])
		game.keeper.forced = true
		ok(game.save_now(), "orders: %s is saved" % kind)
		game.keeper.forced = false
		Saves.finish()
		var broken: Dictionary = JSON.parse_string(_text("career.json"))
		var half: Dictionary = JSON.to_native(broken.half)
		half.done = half.done.map(func(_q: bool) -> bool: return true)
		broken.half = JSON.from_native(half)
		_put("career.json", JSON.stringify(broken))
		await _again()
		ok(jobs.active.is_empty() and BikeBag.kept() == before, "orders: %s starts over, and its parts are off the truck again: %s, not %s" % [kind, BikeBag.kept(), before])


## The game is closed and opened again: nothing is left of the truck and the list but what was saved.
func _again() -> void:
	game.jobs.give_up()
	game.jobs.open.clear()
	Kit.reset()
	game.started = false
	await game.begin("continue")


## The host of a company goes on with the job in hand. Somebody else keeps the books: then it is not the host's to go on with.
func _company(id: int) -> void:
	var jobs := game.jobs
	for other: bool in [false, true]:
		jobs.active = {}
		jobs.open.clear()
		Kit.reset()
		game.started = false
		Party.on = true
		Party.host = true
		Party.who = {1: {"name": "Host", "trade": ""}}
		if other:
			Party.who[900] = {"name": "Alma", "trade": ""}
			Party._takes_up(900, "signal")
		await game.begin("continue")
		if other:
			ok(jobs.active.is_empty(), "signal: but not when somebody else keeps the books")
		else:
			ok(not jobs.active.is_empty() and jobs.active.site.id == id and jobs._did("looked") == 1, "signal: the host of a company goes on with the job in hand too")
		Party.on = false
		Party.host = false
		Party.who = {}
	jobs.active = {}
	jobs.open.clear()
	Kit.reset()
	game.started = false
	await game.begin("continue")


## Signals that were changed with no job there: they stay as the technician left them.
func _left_changed(id: int) -> void:
	var jobs := game.jobs
	var near := game.signals.awake.filter(func(s: SignalSite) -> bool: return s.id != id and s.visited and not jobs.open.any(func(j: Dictionary) -> bool: return j.site == s))
	ok(not near.is_empty(), "signal: another one is near")
	if near.is_empty():
		return
	var s: SignalSite = near[0]
	var t := Time.get_ticks_usec()
	var before: Dictionary = jobs.left().duplicate(true)
	print("signal: %.2f ms to look over %d signals" % [(Time.get_ticks_usec() - t) / 1000.0, game.signals.awake.size()])
	ok(not before.has(s.id), "signal: one that nobody has touched is not written down: %s" % str(before).left(300))
	s.cab.sw.flash = true
	s.cab.ls[2].in = false
	s.ctl.prog.min_green[2] = 23.0
	s.ctl.detectors[0].delay = 7.0
	s.ctl.detectors[0].failed = true
	var d: Variant = JSON.to_native(JSON.parse_string(JSON.stringify(JSON.from_native(jobs.left()))))
	ok(d.has(s.id) and str(d).length() < 40000, "signal: one that was changed is")
	jobs.heal(s)
	s.ctl.detectors[0].delay = 0.0
	s.ctl.detectors[0].failed = false
	var older: Dictionary = d.duplicate(true)
	for row: Array in older[s.id].loops:
		row.resize(6)
	jobs.put_left(older)
	ok(s.ctl.detectors[0].delay == 7.0 and not s.ctl.detectors[0].failed, "signal: a save that says nothing of detectors marked FAILED opens too")
	jobs.put_left(d)
	ok(s.ctl.detectors[0].failed, "signal: a detector marked FAILED is still passed over")
	ok(s.cab.sw.flash and not s.cab.ls[2].in and s.ctl.prog.min_green[2] == 23.0 and s.ctl.detectors[0].delay == 7.0, "signal: and comes back changed")
	var n := SignalSite.new(s.d, 0.0)
	jobs.heal(s)
	s.ctl.detectors[0].delay = n.ctl.detectors[0].delay
	s.ctl.detectors[0].failed = false
	ok(not jobs.left().has(s.id), "signal: put right again, it is forgotten")


## When it is saved, and coming back to a truck and a bicycle that were left in the street.
func _when() -> void:
	var c: Crew = game.water
	const F := "water_career.json"
	GameState.trade = "water"
	await game.begin("new")
	c.practice = true
	game.keeper.forced = true
	ok(not game.save_now(), "practice is not saved")
	c.practice = false
	var saved := func() -> Dictionary:
		await get_tree().process_frame
		await get_tree().process_frame
		Saves.finish()
		return JSON.parse_string(_text(F)) if _text(F) != "" else {}
	game.save_now()
	var part: String = c.parts.keys()[0]
	c.order(part, true)
	var d: Dictionary = await saved.call()
	ok(d.shop.orders.size() == 1 and d.money == c.money, "an order is saved at once, with what it cost")
	c.take(c.open[0])
	d = await saved.call()
	ok(d.has("held"), "and a call that is taken")
	c.give_up()
	d = await saved.call()
	ok(not d.has("held") and d.money == c.money, "and one that is given up, with the penalty")
	c.money = 777.0
	game.keeper._process(Keeper.EVERY - 5.0)
	d = await saved.call()
	ok(d.money != 777.0, "nothing asks for a save")
	game.keeper._process(6.0)
	d = await saved.call()
	ok(d.money == 777.0, "and a while later it is saved by itself")
	c.money = 778.0
	game.keeper.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	d = await saved.call()
	ok(d.money == 778.0, "going to another window saves")
	c.money = 779.0
	game.keeper.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	ok(JSON.parse_string(_text(F)).money == 779.0, "closing the game saves, and waits for the disk")
	# Somebody else's company, all of a sudden: this career is not theirs, and theirs is not this player's.
	Saves.away = {}
	ok(not game.save_now() and Saves.away.is_empty(), "a career of one's own is not written into another company")
	Saves.away = null
	# Out in the street, by bicycle.
	var at := game.truck.global_position + Vector3(300, 0, 200)
	game.truck.put(at, Vector3.RIGHT)
	game.bikes.bike.put(at + Vector3(60, 0, 0), Vector3.RIGHT)
	at = game.truck.global_position
	var bike := game.bikes.bike.global_position
	c.night = true
	game.save_now()
	game.keeper.forced = false
	game.started = false
	var said := []
	var hear := func(t: String, _k: String) -> void: said.append(t)
	GameState.toast.connect(hear)
	Saves.finish()
	_put(F + ".old", _text(F))
	_put(F, "{")
	await game.begin("continue")
	GameState.toast.disconnect(hear)
	ok(Vector2(game.truck.global_position.x - at.x, game.truck.global_position.z - at.z).length() < 1.0 and game.player.global_position.distance_to(at) < 8.0, "the truck is where it was left, and the player beside it")
	ok(Vector2(game.bikes.bike.global_position.x - bike.x, game.bikes.bike.global_position.z - bike.z).length() < 1.0, "and so is the bicycle")
	ok(c.night, "still out on call")
	# The same, but the player was riding it, a good way from the truck.
	var far := bike + Vector3(150, 0, 0)
	for riding: bool in [true, false]:
		game.keeper._where = {"truck": [at.x, at.y, at.z, 0.0], "bike": [far.x, far.y, far.z, 0.0], "riding": riding}
		await game.keeper.go_back()
		game.keeper.bike_back()
		ok(game.bikes.bike.global_position.distance_to(far) < 6.0 and Vector2(game.truck.global_position.x - at.x, game.truck.global_position.z - at.z).length() < 1.0, "a bicycle that was ridden stands where the player got to, and the truck where it was left")
		ok((game.player.global_position.distance_to(far) < 6.0) == riding, "and the player is beside the one of the two they were with")
	game.keeper._where = {}
	ok(said.any(func(t: String) -> bool: return "damaged" in t), "a damaged save is said, once the player can read it")
	game.keeper.forced = true
	await game.next_day()
	d = await saved.call()
	ok(game.bikes.bike.stowed or c.base().gap(game.bikes.bike.global_position) < Keeper.OUT, "in the morning the bicycle is in its rack")
	ok(c.base().gap(game.truck.global_position) < Keeper.OUT and Vector2(d.where.truck[0] - at.x, d.where.truck[2] - at.z).length() > 50.0, "and the truck is at the shop, which is what is saved")
	game.keeper.forced = false


func _trade(c: Crew) -> void:
	GameState.trade = c.id
	game.started = false
	await game.begin("new")
	c.set_process(false)
	game.keeper.forced = false
	c.money = 1234.5
	c.done_count = 7
	c.stars_sum = 30
	c.standing = 71.0
	c.record = ["Monday, week 1. A job, Mill Street."]
	var parts: Array = c.parts.keys().filter(func(k: String) -> bool: return int(Kit.stock.get(k, 0)) > 0)
	if not parts.is_empty():
		c.order(parts[0], true)
		c.order(parts[0], false)
		Kit.load_up(parts[-1])
	var stock := BikeBag.kept()
	var money := c.money
	var waiting: Array = c.open.map(_plain)
	if c.id != "dispatch":
		ok(waiting.size() > 0 and not waiting.any(func(s: String) -> bool: return s == "{}"), "%s: every call can be written down" % c.id)
		_fit(c)
		c.take(c.open[0])
		for i in 3:
			await get_tree().process_frame
	else:
		_fit(c)
	_cost(c.id)
	if c.id != "dispatch":
		var whole := not game.keeper.half(c).is_empty()
		ok(("right where" if whole else "starts over") in game.keeper.promise() and c.active.title.to_lower() in game.keeper.waiting(c) and ("right where" if whole else "starts over") in game.keeper.waiting(c), "%s: the player is told what becomes of the call: %s %s" % [c.id, game.keeper.promise(), game.keeper.waiting(c)])
	var saved := _text(c.file().get_file())
	ok(JSON.parse_string(saved) is Dictionary, "%s: it is a whole file" % c.id)
	# Everything else, and then the career again.
	c.give_up()
	c.money = 0.0
	c.done_count = 0
	c.stars_sum = 0
	c.orders = []
	c.record = []
	_unset(c)
	Kit.reset()
	c.begin("continue")
	ok(is_equal_approx(c.money, money) and c.done_count == 7 and c.stars_sum == 30 and is_equal_approx(c.standing, 71.0) and c.record.size() == 1, "%s: money and record" % c.id)
	ok(c.orders.size() == (0 if parts.is_empty() else 2) and (parts.is_empty() or c.orders[0].rush), "%s: what is on order" % c.id)
	ok(BikeBag.kept() == stock, "%s: every part is back" % c.id)
	ok(c.open.slice(0, waiting.size()).map(_plain) == waiting, "%s: the same calls, the one in hand first" % c.id)
	_same(c)
	if c.id != "dispatch":
		# It can be taken again, from what was read. How far it had got is for --auto=resume.
		game.keeper._half = {}
		c.take(c.open[0])
		await get_tree().process_frame
		ok(not c.active.is_empty() and c.spot(c.active).name != "", "%s: the call can be taken again" % c.id)
		c.give_up()
	if c.id == "water":
		_left_open(c)
	if c.id == "water":
		_told_why(c, saved)
	# A save from before there were versions.
	var old: Dictionary = JSON.parse_string(saved)
	for k: String in ["v", "calls", "held", "bag", "hands", "where", "city"]:
		old.erase(k)
	for k: String in ["night", "turned_in"]:
		old.shop.erase(k)
	_put(c.file().get_file(), JSON.stringify(old))
	Kit.reset()
	c.begin("continue")
	ok(is_equal_approx(c.money, money) and c.done_count == 7 and (c.id == "dispatch" or not c.open.is_empty()), "%s: an older save opens, with new calls" % c.id)
	c.open.clear()
	c.set_process(true)


## The city was built anew since, or a call is of a kind there is no more: the career opens, and the player hears what went.
func _told_why(c: Crew, saved: String) -> void:
	for how: String in ["same", "city", "call", "calls"]:
		var d: Dictionary = JSON.parse_string(saved)
		if how == "city":
			d.city = "somewhere 1 2 3"
		elif how != "same":
			for i in (1 if how == "call" else 2):
				d.calls[i] = {"all": 5}
		_put(c.file().get_file(), JSON.stringify(d))
		c.begin("continue")
		var told: String = game.keeper._gone
		ok(told == {"same": "", "city": Keeper.CHANGED, "call": Keeper.LOST[0], "calls": Keeper.LOST[1] % 2}[how] and not c.open.is_empty(), "%s: what the player is told: %s, %d calls" % [how, told, c.open.size()])
	game.keeper._gone = ""
	game.keeper._half = {}


## What only some trades have.
func _fit(c: Crew) -> void:
	match c.id:
		"sanitation":
			c.truck.fuel = 0.4
			c.truck.packer.kg = 900.0
			c.truck.packer.m3 = 3.0
			c.state.sidekick.rig = {"kind": "sidekick", "kg": 500.0, "m3": 2.0, "fuel": 0.7, "wear": 0.2, "dirt": 0.4, "faults": [], "trail": 0.0}
		"snow":
			c.truck.hopper = 3100.0
			c.truck.tank = 55.0
			c.truck.load_ = "sand"
		"sweep":
			c._bring_out("sweeper")
			c.truck.load_ = 3.25
			c.truck.tank = 60.0
		"dispatch":
			c.shift = {"calls": 3, "stars": 12, "late": 1}
			c.log_ = [{"n": 4, "title": "Alarm", "place": "Mill Street", "stars": 4, "why": "Quick"}]
			_calls(c)
		"power": c.swapped = {3: 1}


var _board := {}


## A phone that rings, a call that is half asked, crews on the way, a job whose second step has begun, one that another player
## was sent to, and two calls about one crash.
func _calls(t: DispatchTrade) -> void:
	var crew := func(c: Dictionary) -> Array:
		var out := []
		for k: String in c.need:
			out.append_array(t.units.filter(func(u: DispatchBoard.Unit) -> bool: return u.kind == k and u.ready()).slice(0, int(c.need[k]) - t.board.have(c, k)))
		return out
	t.board.clear()
	t._muster()
	t.ring_in("water_main")
	var on: Dictionary = t.calls[-1]
	t.answer(on)
	t.board.send(on, "water_main", crew.call(on))
	for i in 4000:
		if on.step > 0:
			break
		t.board.step(0.5)
	ok(on.step == 1 and on.more != "", "dispatch: a call at its second step: %s" % on.more)
	t.ring_in("crash_angle")
	var crash: Dictionary = t.calls[-1]
	t.answer(crash)
	t.ask(crash, "hurt")
	t.board.send(crash, "crash_angle", crew.call(crash))
	t.board.step(3.0)
	var again := t._new("crash_angle", crash.at, crash.place, false)
	again.twin = crash
	t.answer(again)
	var mate := t.board.add_unit("Somebody", "Signal", "", Vector3.ZERO)
	mate.player = 7
	t.ring_in("flash")
	t.answer(t.calls[-1])
	t.board.send(t.calls[-1], "flash", [mate])
	t.ring_in("pothole")
	t.board.step(40.0)
	t.chosen = crash
	_board = {"calls": t.calls.map(_told), "at": crash.units.map(func(u: DispatchBoard.Unit) -> Vector3: return u.at)}


static func _told(c: Dictionary) -> Array:
	return [c.n, c.kind, c.place, c.state, c.said, c.asked, c.step, c.need, snappedf(c.answered, 0.01), c.units.filter(func(u: DispatchBoard.Unit) -> bool: return u.player == 0).map(func(u: DispatchBoard.Unit) -> String: return u.name + " " + u.state), c.jobs.keys(), c.twin.n if c.twin is Dictionary else 0]


func _calls_back(t: DispatchTrade) -> void:
	ok(t.calls.map(_told) == _board.calls, "dispatch: every open call is there, with what was said and who is on it:\n  %s\n  %s" % [_board.calls, t.calls.map(_told)])
	if t.calls.size() != 5:
		return
	ok(t.chosen.get("kind", "") == "crash_angle" and t.chosen.units.map(func(u: DispatchBoard.Unit) -> Vector3: return u.at) == _board.at, "dispatch: the same call is open, and its crews are as far as they were")
	ok(t.calls[4].rang == 0.0 and t.calls[3].more != "" and t.board.unit("Somebody") == null, "dispatch: the phone starts to ring again, and the call another player had asks for a crew")
	ok(is_same(t.calls[2].twin, t.calls[1]), "dispatch: two calls about one crash still belong together")
	ok(t.units.size() == 16 + Incidents.crews().size(), "dispatch: every unit is there once: %d" % t.units.size())
	ok("open calls" in game.keeper.promise() and "5 calls" in game.keeper.waiting(t), "dispatch: the player is told so: %s %s" % [game.keeper.promise(), game.keeper.waiting(t)])
	# And all of it can be brought to an end.
	t.practice = true
	var was := int(t.shift.calls)
	t.join(t.calls[2], t.calls[1])
	for i in 6000:
		for c: Dictionary in t.calls.duplicate():
			t.answer(c)
			if c.more != "" or not c.sent:
				var who := []
				for k: String in c.need:
					who.append_array(t.units.filter(func(u: DispatchBoard.Unit) -> bool: return u.kind == k and u.ready()).slice(0, maxi(0, int(c.need[k]) - t.board.have(c, k))))
				t.board.send(c, c.kind, who)
		if t.calls.is_empty():
			break
		t.board.step(0.5)
	ok(t.calls.is_empty() and int(t.shift.calls) == was + 5, "dispatch: and every one of them can be closed: %s" % [t.calls.map(_told)])
	t.practice = false


## A valve and a hydrant that were left open or shut with no job in hand.
func _left_open(c: WaterTrade) -> void:
	var v: int = c.net.valves.size() / 2
	var h: int = c.net.hydrants.size() / 2
	c.net.turn(v, 0.4)
	c.net.hyd_open[h] = 0.5
	c.net.hyd_shut[h + 1] = true
	game.keeper.forced = true
	ok(c.active.is_empty() and game.save_now(), "water: saved with no job in hand")
	game.keeper.forced = false
	Saves.finish()
	c.net.turn(v, 1.0)
	c.net.hyd_open.erase(h)
	c.net.hyd_shut.erase(h + 1)
	c.begin("continue")
	ok(is_equal_approx(c.net.open.get(v, 1.0), 0.4) and c.net.hyd_open.get(h) == 0.5 and c.net.hyd_shut.get(h + 1) == true, "water: a valve and two hydrants are as they were left: %s %s %s" % [c.net.open, c.net.hyd_open, c.net.hyd_shut])
	c.net.turn(v, 1.0)
	c.net.hyd_open.clear()
	c.net.hyd_shut.clear()


func _unset(c: Crew) -> void:
	match c.id:
		"sanitation":
			c.truck.fuel = 1.0
			c.truck.packer.kg = 0.0
			c.state.sidekick.erase("rig")
		"snow":
			c.truck.hopper = 0.0
			c.truck.tank = 0.0
			c.truck.load_ = "salt"
		"sweep":
			c.truck.load_ = 0.0
			c.truck.tank = SweeperTruck.TANK
		"dispatch":
			c.shift = {"calls": 0, "stars": 0, "late": 0}
			c.log_ = []
			c.board.clear()
		"power": c.swapped = {}


func _same(c: Crew) -> void:
	match c.id:
		"sanitation":
			ok(is_equal_approx(c.truck.packer.kg, 900.0) and is_equal_approx(c.truck.packer.m3, 3.0) and absf(c.truck.fuel - 0.4) < 0.01, "sanitation: the truck has the load and the fuel it had before the round: %s kg" % c.truck.packer.kg)
			ok(c.state.sidekick.rig.kg == 500.0, "sanitation: and the one in the yard has its own")
			c.drive_("sidekick")
			ok(is_equal_approx(c.truck.packer.kg, 500.0) and is_equal_approx(c.truck.fuel, 0.7), "sanitation: which is there when it is taken")
		"snow": ok(c.truck.hopper == 3100.0 and c.truck.tank == 55.0 and c.truck.load_ == "sand", "snow: what is in the hopper and the tanks")
		"sweep": ok(c._inside("sweeper") == [3.25, 60.0], "sweep: what is in the hopper and the tank, also when the call needs another truck: %s, %s" % [c._inside("sweeper"), c.truck.kind])
		"dispatch":
			ok(c.shift.calls == 3 and c.shift.stars == 12 and c.log_.size() == 1, "dispatch: how the day has gone")
			_calls_back(c)
		"power": ok(c.swapped.get(3) == 1, "power: the lights that were changed")
