extends Node
## Careers that a released version saved still open, with nothing lost. Each is opened, carried on and saved again, and
## everything that was in the old file has to be in the new one. They are in tests/saves, in a folder for each release.
## Those in first_pre_release are for resume_play.gd (--old), which takes up jobs that were left half done.
##   godot --headless --path game res://scenes/old_saves_test.tscn -- --test [--only=tow,power]
## For the next release, with that release's own code and map: put this file and its scene there if they are missing, and
##   godot --headless --path game res://scenes/old_saves_test.tscn -- --test --make=<full path>/game/scripts/tests/saves/<release>
## All of it is made up, and none of it is anybody's career.

const HERE := "res://scripts/tests/saves"
## What is another number a moment later, and by how much it may be: the clock, a truck that settles on its wheels, a tank.
const NEAR := {"now": 10.0, "minutes": 10.0, "truck": 1.0, "bike": 1.0, "call_t": 1e9}

var bad := 0
var n := 0
var game: Game
var main: Node


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	var own := OS.get_temp_dir().path_join("city_works_old_saves_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(own)
	Saves.folder = own
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	while game == null or not game.ready_:
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	game.shop_day.from_shop = true      # the day begins there for a player, and only then the truck is where it was left
	var trades: Array = ["signal"] + game.crews.keys()
	if GameState.args.has("only"):
		trades = String(GameState.args.only).split(",")
	if GameState.args.has("make"):
		for t: String in trades:
			await _make(t)
		game.keeper.forced = false
		Saves.finish()
		DirAccess.make_dir_recursive_absolute(GameState.args.make)
		for f in DirAccess.get_files_at(own):
			if f.ends_with("career.json") or f == "studies.json":
				DirAccess.copy_absolute(own.path_join(f), String(GameState.args.make).path_join(f))
	else:
		for release in DirAccess.get_directories_at(HERE):
			if not FileAccess.file_exists(HERE.path_join(release).path_join("career.json")):
				continue
			for f in DirAccess.get_files_at(HERE.path_join(release)):
				DirAccess.copy_absolute(HERE.path_join(release).path_join(f), own.path_join(f))
			for t: String in trades:
				if FileAccess.file_exists(HERE.path_join(release).path_join(_file(t))):
					await _open(release, t)
		print("old saves: %d checks, %d failed" % [n, bad])
	game.keeper.forced = false
	Saves.finish()
	Saves.folder = Saves.HOME
	for f in DirAccess.get_files_at(own):
		DirAccess.remove_absolute(own.path_join(f))
	DirAccess.remove_absolute(own)
	get_tree().quit(1 if bad else 0)


func _file(trade: String) -> String:
	return Keeper.file_of(game.crews.get(trade)).get_file()


func _begin(trade: String, how: String) -> void:
	game.keeper.forced = false
	GameState.trade = trade
	game.started = false
	game.work.active = {}
	await game.begin(how)


## A career some weeks old, with a call in hand, others waiting, and the truck somewhere in the city.
func _make(trade: String) -> void:
	await _begin(trade, "new")
	var w: Node = game.work
	w.money = 4321.0 + trade.length()
	w.done_count = 17
	w.stars_sum = 71
	game.desk.now += 1440.0 * 9.0
	game.desk.standing = 72.5
	match trade:
		"signal":
			var s: SignalSite = game.signals.sites[5]
			s.leds[0] = true
			game.career.care[s.id] = {"wear": 0.4, "flaw": "", "fails": 2}
			s.filed[2] = {"cycle": 90.0} if s.ctl.prog.patterns.size() < 3 else s.ctl.prog.patterns[2].duplicate()
			game.projects.save()
		"power":
			w.swapped[4] = 5
			w.moved[10] = 20
		"tow":
			w.towed = 7
			w.lot[0].plate = "ZZZ 0000"
		"fire":
			w.visits["headquarters inspect"] = 3
		"dispatch":
			w.log_ = [{"n": 5, "title": "Made-up call", "place": "Nowhere", "stars": 4, "why": ["On time"]}]
	for i in 30:
		await get_tree().process_frame
	if not w.open.is_empty():
		w.take(w.open[0])
	if not game.keeper.common(w).where.is_empty() and trade != "metro":
		game.truck.put(game.truck.global_position + Vector3(300, 0, 200), Vector3(3, 0, -4).normalized())
	for i in 30:
		await get_tree().process_frame
	game.keeper.forced = true
	if game.save_now():
		print("made ", trade, ": ", w.active.get("title", "no call in hand"))
	else:
		bad += 1
		print("FAIL ", trade, " was not saved")
	Saves.finish()


func _open(release: String, trade: String) -> void:
	var who := "%s, %s" % [release, trade]
	var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HERE.path_join(release).path_join(_file(trade))))
	if was.get("city", "") != game.keeper.city():
		print("%s: this map is not the one it was saved on (%s, now %s). Open calls are not kept, and are not looked at." % [who, was.get("city", ""), game.keeper.city()])
		for k in ["city", "calls", "where", "signals", "held", "half", "left"]:
			was.erase(k)
	ok(not game.windows._story(trade).is_empty(), who + ": the front page knows it")
	await _begin(trade, "continue")
	var w: Node = game.work
	if was.has("held"):
		ok(not w.active.is_empty() and str(w.active.title) == str(was.held.get("title", w.active.title)) or w.active.is_empty() and w.open.any(func(j: Dictionary) -> bool: return j.kind == was.held.kind), "%s: the call in hand is there" % who)
	game.keeper.forced = true
	ok(game.save_now(), who + ": saved again")
	Saves.finish()
	var now: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Saves.at(_file(trade))))
	if was.has("half") and not now.has("half"):
		# It starts over: then it waits on the list.
		print("%s: \"%s\" starts over" % [who, was.held.get("kind", "")])
		was.erase("half")
		was.calls.append(was.held)
		was.erase("held")
		was.erase("stock")
	was.erase("v")
	_same(who, was, now, 0.0)
	if trade == "signal":
		ok(game.signals.sites[5].leds.has(0) and game.signals.sites[5].filed.has(2), who + ": the light is an LED, and the plans that were filed are in use")


## The engine writes a dictionary as one row of keys and values. A key that is new may stand anywhere in it.
func _pairs(row: Array) -> Dictionary:
	var out := {}
	for i in range(0, row.size(), 2):
		out[str(row[i]).trim_prefix("sn:").trim_prefix("s:")] = row[i + 1]
	return out


## Everything in `was` is in `now`. There may be more.
func _same(at: String, was: Variant, now: Variant, near: float) -> void:
	if was is Dictionary and now is Dictionary:
		if was.get("type", "") == "Dictionary" and now.get("type", "") == "Dictionary":
			was = _pairs(was.args)
			now = _pairs(now.args)
		for k: String in was:
			if not now.has(k):
				ok(false, "%s: %s is lost: %s" % [at, k, str(was[k]).left(200)])
			else:
				_same("%s.%s" % [at, k], was[k], now[k], NEAR.get(k, near))
	elif was is Array and now is Array and at.ends_with(".calls"):
		for q: Dictionary in was:
			ok(now.any(func(p: Dictionary) -> bool: return p.kind == q.kind and p.get("site") == q.get("site") and str(p.get("all", "")) == str(q.get("all", ""))), "%s: a call is lost: %s" % [at, str(q).left(200)])
	elif was is Array and now is Array:
		ok(was.size() <= now.size(), "%s: %d of %d" % [at, now.size(), was.size()])
		for i in mini(was.size(), now.size()):
			_same("%s[%d]" % [at, i], was[i], now[i], 5.0 if i == 1 and at.contains(".where.") else near)     # a truck stands on the ground, however high that is
	elif was is float and now is float:
		ok(absf(was - now) <= maxf(near, 0.002), "%s: %s, now %s" % [at, was, now])
	else:
		# A name may be of either of the engine's two kinds.
		if was is String and now is String:
			was = was.trim_prefix("sn:").trim_prefix("s:")
			now = now.trim_prefix("sn:").trim_prefix("s:")
		ok(typeof(was) == typeof(now) and was == now, "%s: %s, now %s" % [at, str(was).left(200), str(now).left(200)])
