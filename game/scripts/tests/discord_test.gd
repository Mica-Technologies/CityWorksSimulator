extends Node
## What Discord is told, when, and how: byte for byte, against tools/discord/fake.mjs, which needs Node on the path.
##   godot --headless --path game res://scenes/discord_test.tscn -- --test
##   ... -- --test --real    shows a line in the Discord that runs here for fifteen seconds, and prints what it answers

const NAME := "Zebedee Quillfeather"
const FAKE := "../tools/discord/fake.mjs"

var bad := 0
var n := 0
var _node := 0                       # the process that stands in for Discord
var _log := ""
var _at := ""


## Keeps what it is told.
class Ear:
	var said := []
	var knocks := 0

	func say(a: Dictionary) -> void:
		said.append(a)

	func knock() -> void:
		knocks += 1


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	if GameState.args.has("real"):
		await _real()
		return
	_frames()
	_words()
	_roles()
	_private()
	_off()
	_pace()
	await _line()
	print("discord: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _tell() -> Node:
	return load("res://scripts/core/discord.gd").new()


func _text(b: PackedByteArray) -> String:
	return b.slice(8).get_string_from_utf8()


# ---------------------------------------------------------------- without a line

func _frames() -> void:
	ok(DiscordLine.hello("12").hex_encode() == "0000000018000000" + '{"client_id":"12","v":1}'.to_utf8_buffer().hex_encode(), "the greeting, byte for byte: %s" % DiscordLine.hello("12").hex_encode())
	var gone := '{"args":{"activity":null,"pid":99},"cmd":"SET_ACTIVITY","nonce":"7"}'
	ok(DiscordLine.activity({}, 7, 99).hex_encode() == "0100000044000000" + gone.to_utf8_buffer().hex_encode(), "taking it away, byte for byte: %s" % DiscordLine.activity({}, 7, 99).hex_encode())
	var long := DiscordLine.activity({"details": "é…"}, 1, 1)
	ok(long.decode_u32(0) == 1 and long.decode_u32(4) == long.size() - 8, "the length is in bytes, not letters")
	var stamped := _text(DiscordLine.activity({"timestamps": {"start": 1767225600123}}, 1, 1))
	ok(stamped.contains('"start":1767225600123'), "a time goes out whole: %s" % stamped)


func _words() -> void:
	var d := _tell()
	var f := {"at": "way", "trade": "water", "title": "Water", "practice": false, "city": "Merrimack", "since": 5, "job": "Buried valve"}
	var w: Dictionary = d.words(f)
	ok(w.details == "Driving to a job: Buried valve" and w.state == "Water system operator in Merrimack", "on the way: %s" % w)
	ok(w.timestamps.start == 5 and w.assets == {"large_image": "logo", "large_text": "City Works Simulator", "small_image": "role_water", "small_text": "Water system operator"}, "the pictures and the time: %s" % w)
	ok(not w.has("party") and not w.has("secrets") and not w.has("buttons"), "nobody can ask to join")
	ok(d.words(f.merged({"at": "job"}, true)).details == "On the job: Buried valve", "at it")
	ok(d.words(f.merged({"practice": true}, true)).state == "Practicing as a water system operator in Merrimack", "practice")
	ok(d.words(f.merged({"party": ["x", 2, 8]}, true)).party == {"id": "x", "size": [2, 8]}, "with others")
	ok(d.words(f.merged({"at": "job", "job": "{engine} got no green"}, true)).details == "On the job", "no gaps in a title")
	ok(d.words(f.merged({"at": "job", "trade": "medic", "job": "Not breathing"}, true)).details == "On a medical call", "a patient's trouble stays out of it")
	ok(d.words(f.merged({"at": "job", "job": "x".repeat(300)}, true)).details.length() == 128, "no longer than Discord takes")
	ok(d.words(f, true) == {"assets": {"large_image": "logo", "large_text": "City Works Simulator"}}, "just the game")
	ok(d.words({"at": "menu"}).details == "In the menus" and d.words({"at": "career"}).details == "Choosing a career", "the menus")
	var roam: Dictionary = d.words({"at": "roam", "city": "Merrimack", "since": 5})
	ok(roam.details == "Exploring Merrimack" and roam.state == "Free roam" and roam.timestamps.start == 5 and not roam.assets.has("small_image"), "free roam: %s" % roam)
	ok(d.words({"at": "roam", "city": "Merrimack", "since": 5}, true) == d.words(f, true), "and just the game there too")
	var other: Dictionary = d.words(f.merged({"trade": "unheard_of", "title": "Bridges"}, true))
	ok(other.state == "Bridges in Merrimack" and not other.assets.has("small_image"), "a trade that is not in the table: %s" % other)
	for t: String in d.ROLES:
		for at: String in ["way", "job", "desk", "off", "storm", "driving", "bike", "base", "between"]:
			var q: Dictionary = d.words(f.merged({"trade": t, "at": at}, true))
			ok(q.details.length() >= 2 and q.state.length() >= 2 and not (q.details + q.state).contains("  "), "%s, %s: %s" % [t, at, q])
	d.free()


## Every trade there is has its words and its picture, and there is no picture too many.
func _roles() -> void:
	var d := _tell()
	var ids := ["signal"]
	var of := RegEx.create_from_string('(?m)^\\tid = "(\\w+)"$')
	for dir in DirAccess.get_directories_at("res://scripts"):
		if dir == "tests":
			continue
		for f in DirAccess.get_files_at("res://scripts/" + dir):
			var m := of.search(FileAccess.get_file_as_string("res://scripts/%s/%s" % [dir, f])) if f.ends_with(".gd") else null
			if m:
				ids.append(m.get_string(1))
	ok(ids.size() >= 19, "the trades are found: %s" % [ids])
	for id: String in ids:
		ok(d.ROLES.has(id), "%s has a line in the table" % id)
	var docs := ProjectSettings.globalize_path("res://").path_join("../docs").simplify_path()
	var want: Array = d.ROLES.values().map(func(r: Array) -> String: return r[0] + ".png") + [d.LOGO + ".png"]
	var have := Array(DirAccess.get_files_at(docs.path_join("discord/art"))).filter(func(f: String) -> bool: return f.ends_with(".png"))
	want.sort()
	have.sort()
	ok(want == have, "the pictures are those of the table: %s, %s" % [want, have])
	var page := FileAccess.get_file_as_string(docs.path_join("discord.md"))
	for f: String in have:
		var i := Image.load_from_file(docs.path_join("discord/art").path_join(f))
		ok(i != null and i.get_size() == Vector2i(1024, 1024), "%s is 1024 across" % f)
		ok(page.contains("`%s`" % f.get_basename()), "%s is in docs/discord.md" % f)
	d.free()


## A career, a company and a player with names one would know again: none of it goes out.
func _private() -> void:
	var d := _tell()
	var g := Game.new()
	var was := [Party.name_, Party.who, Party.on, Party.game, GameState.net_name]
	GameState.net_name = NAME
	Party.name_ = NAME
	Party.game = g
	g.crews = {"water": g.water}
	g.trade = "water"
	g.started = true
	g.water.active = {"title": "Water main break", "spot": NAME + " Street", "at": Vector3.ZERO, "who": NAME, "says": NAME, "text": "10.20.30.40"}
	Party.who = {1: {"name": NAME, "trade": "water"}, 2: {"name": "10.20.30.40", "trade": "bus"}, 3: {"name": NAME, "trade": "road"}}
	Party.on = true
	var seen := []
	for practice: bool in [false, true]:
		g.water.practice = practice
		var a: Dictionary = d.words(d.look())
		seen.append(a)
		var out := _text(DiscordLine.activity(a, 1, 1))
		ok(not out.contains("Quill") and not out.contains("Zebedee") and not out.contains("10.20"), "no names or addresses: %s" % out)
	ok(seen[0].details == "On the job: Water main break" and seen[0].party.size == [3, Party.MOST], "and the rest is there: %s" % seen[0])
	ok(seen[0].timestamps == seen[1].timestamps, "the time runs on")
	g.water.active = {"title": "Low pressure: Main St at Elm St", "spot": "", "at": Vector3.ZERO}
	ok(d.words(d.look()).details == "On the job: Low pressure", "the next one, without its street")
	Party.on = was[2]
	Party.name_ = was[0]
	Party.who = was[1]
	Party.game = was[3]
	GameState.net_name = was[4]
	d.free()


func _off() -> void:
	ok(Discord.line == null, "a test tells Discord nothing")
	GameState.args["discord-at"] = "nowhere-at-all"
	var d := _tell()
	ok(d.APPLICATION == "" or d.APPLICATION.is_valid_int(), "the application's id is a number, kept as text")
	add_child(d)
	ok((d.line != null) == (d.APPLICATION != ""), "on, there is a line if there is an application")
	GameState.discord = 0
	GameState.changed.emit()
	ok(d.line == null and d._timer.is_stopped(), "off, there is none, and nothing ticks")
	GameState.discord = 2
	GameState.changed.emit()
	ok((d.line != null) == (d.APPLICATION != ""), "and on again")
	GameState.args.erase("discord-at")
	d.free()


## Only what is new, and no more than one in fifteen seconds.
func _pace() -> void:
	var d := _tell()
	var ear := Ear.new()
	d.line = ear
	d.tick(1000)
	ok(ear.said.size() == 1, "the first goes out at once")
	d.tick(20000)
	ok(ear.said.size() == 1, "the same is not said twice")
	GameState.discord = 1
	d.tick(20001)
	GameState.discord = 2
	d.tick(25000)
	GameState.discord = 1
	d.tick(30000)
	ok(ear.said.size() == 2, "what changes too soon waits: %d" % ear.said.size())
	GameState.discord = 2
	d.tick(35000)
	ok(ear.said.size() == 2, "until the time has passed")
	d.tick(35001)
	ok(ear.said.size() == 3 and ear.said[2].get("details") == "In the menus", "and then the last one goes out: %s" % [ear.said])
	d.tick(60000)
	ok(ear.knocks == 0, "no look yet")
	d.tick(65001)
	d.tick(70000)
	ok(ear.knocks == 1, "now and then it looks whether Discord is there: %d" % ear.knocks)
	d.line = null
	d.free()


# ---------------------------------------------------------------- with one

func _heard(op := -1) -> Array:
	var all := Array(FileAccess.get_file_as_string(_log).split("\n", false)).map(func(l: String) -> Variant: return JSON.parse_string(l)).filter(func(m: Variant) -> bool: return m is Dictionary)
	return all if op < 0 else all.filter(func(m: Dictionary) -> bool: return m.op is float and int(m.op) == op)


## Waits until Discord has heard so many messages of a kind.
func _hears(op: int, count := 1) -> bool:
	return await _until(func() -> bool: return _heard(op).size() >= count)


func _until(done: Callable, secs := 10.0) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < secs * 1000.0:
		if done.call():
			return true
		await get_tree().create_timer(0.02).timeout
	return false


func _noted(what: String) -> bool:
	return FileAccess.file_exists(_log) and _heard().any(func(m: Dictionary) -> bool: return m.op is String and m.op == what)


func _open(extra := []) -> bool:
	if FileAccess.file_exists(_log):
		DirAccess.remove_absolute(_log)
	_node = OS.create_process("node", [ProjectSettings.globalize_path("res://").path_join(FAKE).simplify_path(), _at, _log] + extra)
	return _node > 0 and await _until(_noted.bind("ready"))


func _shut() -> void:
	OS.kill(_node)
	await get_tree().create_timer(0.3).timeout


func _new_line(id: String) -> DiscordLine:
	var l := DiscordLine.new()
	l.id = id
	l.at = _at
	return l


func _line() -> void:
	var tag := "itsd%d" % OS.get_process_id()
	var dir := (OS.get_environment("TEMP") if OS.get_name() == "Windows" else "/tmp").replace("\\", "/").path_join(tag)
	DirAccess.make_dir_recursive_absolute(dir)
	_log = dir.path_join("heard.log")
	_at = tag + "-" if OS.get_name() == "Windows" else dir
	var line := _new_line("1234567890123456789")
	# Nobody there: it costs the game nothing, and it keeps what it was told.
	var t := Time.get_ticks_msec()
	line.say({"details": "First"})
	ok(Time.get_ticks_msec() - t < 200, "saying it does not wait: %d ms" % (Time.get_ticks_msec() - t))
	await get_tree().create_timer(0.3).timeout
	ok(not line.up and not line.refused, "with no Discord there is no line")
	if not await _open():
		ok(false, "the stand-in for Discord starts (it needs Node)")
		line.stop()
		return
	line.knock()
	ok(await _hears(1), "it is told once it is there")
	ok(_heard(0)[0].raw == DiscordLine.hello("1234567890123456789").hex_encode(), "first the greeting: %s" % _heard(0)[0])
	ok(_heard(1)[0].raw == DiscordLine.activity({"details": "First"}, 1, OS.get_process_id()).hex_encode(), "then what was said before: %s" % _heard(1)[0])
	line.knock()
	ok(await _hears(3) and line.up and _heard(1).size() == 1, "a look is only a ping")
	line.say({"details": "Second"})
	ok(await _hears(1, 2) and _heard(0).size() == 1 and _heard(1)[1].body.args.activity.details == "Second", "a change goes over the same line")
	# Discord closes, and is opened again.
	await _shut()
	line.knock()
	ok(await _until(func() -> bool: return not line.up), "it notices that Discord has gone")
	ok(await _open(), "Discord is opened again")
	line.knock()
	ok(await _hears(1) and _heard(0).size() == 1 and _heard(1)[0].body.args.activity.details == "Second", "and is told again: %s" % [_heard()])
	t = Time.get_ticks_msec()
	line.stop()
	ok(Time.get_ticks_msec() - t < 600, "leaving does not wait: %d ms" % (Time.get_ticks_msec() - t))
	ok(await _hears(1, 2) and _heard(1)[1].body.args.activity == null, "and takes it away")
	await _shut()
	ok(await _open(["--ping"]), "a Discord that asks after us")
	line = _new_line("1")
	line.say({"details": "Third"})
	ok(await _hears(4, 2) and _heard(4)[0].body == {"asked": true}, "gets its answer")
	line.stop()
	await _shut()
	ok(await _open(["--refuse"]), "a Discord that does not know the application")
	line = _new_line("1")
	line.say({"details": "Fourth"})
	ok(await _until(func() -> bool: return line.refused), "says so")
	line.knock()
	await get_tree().create_timer(0.3).timeout
	ok(_heard(0).size() == 1 and _heard(1).is_empty(), "and is not asked again")
	line.stop()
	await _shut()
	ok(await _open(["--deaf"]), "a Discord that takes the call and never answers")
	line = _new_line("1")
	line.patience = 60000
	line.say({"details": "Fifth"})
	ok(await _hears(0) and not line.stuck(), "is given some time")
	line.give_up = 0
	ok(line.stuck(), "but not for ever")
	var next := line.anew()
	next.knock()
	await get_tree().create_timer(0.5).timeout
	ok(await _until(func() -> bool: return next.silent and next._asked == 0) and not next.up and _heard(0).size() == 1, "and is not called again")
	next.deaf.clear()
	next.patience = DiscordLine.PATIENCE
	await _shut()
	ok(await _open(), "until it is well again")
	next.knock()
	ok(await _hears(1) and next.up and not next.silent and _heard(1)[0].body.args.activity.details == "Fifth", "then it is told what was said before: %s" % [_heard()])
	ok(await _until(func() -> bool: return not line._thread.is_alive()), "the one that was left waiting ends by itself")
	next.stop()
	ok(DiscordLine._left.is_empty(), "and is let go of")
	await _shut()
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## By hand, with Discord open: is it let in, and what does Discord make of it?
func _real() -> void:
	var d := _tell()
	var line := DiscordLine.new()
	line.id = d.APPLICATION
	line.loud = true
	line.say(d.words({"at": "job", "trade": "signal", "practice": true, "city": "Merrimack", "since": d._stamp(), "job": "Light out"}))
	await get_tree().create_timer(2.0).timeout
	print("Discord: ", "shown" if line.up else ("it does not know the application" if line.refused else "not there"))
	await get_tree().create_timer(13.0 if line.up else 0.1).timeout
	line.knock()
	await get_tree().create_timer(1.0).timeout
	line.stop()
	d.free()
	get_tree().quit()
