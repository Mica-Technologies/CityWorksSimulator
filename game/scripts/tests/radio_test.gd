extends Node
## Tests of the spoken dispatcher:
##   godot --headless --path game res://scenes/radio_test.tscn -- --test [--say] [--render] [--map=merrimack]
## There are words for all that can happen, the talkgroups keep in order, and a day on each map does not say the same thing over
## and over. With --say that day is printed as somebody who reads the captions sees it. With --render six whole exchanges are
## recorded from the radio's bus, in real time and in silence, to .tmp/radio.

var fails := 0
var checks := 0
var map_id := GameState.map_id
var world: Dictionary
var log_: Array[Dictionary] = []    # {t, c, who, text, secs, priority}
var now := 0.0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 40:
			print("FAIL  ", what)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			map_id = a.trim_prefix("--map=")
	world = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s/world.json" % map_id))
	if "--render" in OS.get_cmdline_user_args():
		Speech.wanted = true
		await _render()
		get_tree().quit()
		return
	_vocabulary()
	_codes()
	_variety()
	_places()
	_kinds()
	_finished_jobs()
	_messages()
	_queues()
	_waits_for_sound()
	_long_day()
	_quiet()
	for id: String in ["merrimack", "mesaquieta"]:
		if FileAccess.file_exists("res://maps/%s/world.json" % id):
			_whole_day(id)
	_crashes()
	await _radio()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## Two crashes at the same place in the same moment are still two on the air.
func _crashes() -> void:
	var c := Crashes.new()
	check(c._open(null, "angle").nr != c._open(null, "angle").nr, "every crash has its own number")
	c.free()


func make(facts := Callable()) -> Dispatcher:
	var d := Dispatcher.new()
	add_child(d)
	d.set_process(false)
	check(d.setup(map_id, facts), "the radio opens")
	d._rng.seed = 5
	now = 0.0
	log_.clear()
	d.sent.connect(func(tx: Dictionary) -> void: log_.append({"t": now, "c": tx.talkgroup, "who": tx.who, "text": tx.text, "secs": tx.seconds, "priority": tx.priority}))
	return d


func run(d: Dispatcher, secs: float) -> void:
	for i in int(secs * 10.0):
		now += 0.1
		d.tick(0.1)


func names(list: Array, key: String) -> Array:
	var out := {}
	for q: Dictionary in list:
		out[q[key]] = true
	return out.keys()


# ---------------------------------------------------------------- the words

## Everything a line may ask for.
const WORDS := ["unit", "company", "engine", "signal_unit", "line_unit", "place", "at", "crossing", "n", "clock", "what"]


func _vocabulary() -> void:
	var d := make()
	var p: Dictionary = d.bank.phrases
	var known: Array = WORDS + p.words.keys()
	var count := 0
	var tables: Array = [p.every_desk, p.every_crew] + p.desk.values() + p.crew.values()
	for m: String in p.manners:
		if p.manners[m] is Dictionary:
			tables += p.manners[m].values()
	for t: Dictionary in tables:
		for k: String in t:
			check(t[k].size() > 0, "words for " + k)
			for way: String in t[k]:
				count += 1
				check(RadioTalk._asks([way]).all(func(w: String) -> bool: return w in known), "all of it can be filled in: " + way)
				check(way.right(1) in [".", "?", "!"] and not "  " in way, "a whole sentence: " + way)
	# What the code asks for is there, with more than one way to say it.
	for f: String in ["dispatcher", "air"]:
		var code := FileAccess.get_file_as_string("res://scripts/radio/%s.gd" % f)
		var re := RegEx.create_from_string("talk\\.(desk|crew)\\((\"[A-Z][^\"]*\"|c|channel|i\\.channel|x\\.channel)(?:, (?:unit|u))?, \"([a-z_]+)\"[,)]")
		var found := re.search_all(code)
		check(f == "air" or found.size() > 30, "the keys in the code are found: %d" % found.size())
		for m in found:
			var on: Array = [m.get_string(2).trim_prefix("\"").trim_suffix("\"")] if m.get_string(2).begins_with("\"") else Dispatcher.ALL
			for c: String in on:
				var way := d.talk.ways(c, "" if m.get_string(1) == "desk" else d.units(c)[0], m.get_string(3))
				# Some are only ever asked of one channel, which the code names by a variable.
				check(way.size() > 1 or on.size() > 1 and Dispatcher.ALL.any(func(o: String) -> bool: return d.talk.ways(o, "" if m.get_string(1) == "desk" else d.units(o)[0], m.get_string(3)).size() > 1), "more than one way to say %s, %s" % [c, m.get_string(3)])
	for k: String in ["crash_one", "crash_angle", "crash_rear", "crash_many", "crash_pole", "crash_train", "officer_dark", "officer_flash", "dark", "flash", "fixed"]:
		check(d.talk.ways("Police", "", k).size() > 1, "the police desk has words for " + k)
	for k: String in ["scene_one", "scene_two", "scene_many", "scene_pole", "scene_train", "scene_signal", "put_flash", "lane", "crew", "clear", "clear_crash", "clear_signal"]:
		check(d.talk.ways("Police", "Unit 12", k).size() > 1, "officers have words for " + k)
	for k: String in ["run", "assist", "wires", "train", "drill", "impaired", "restored", "no_response"] + Dispatcher.CAUSES:
		check(d.talk.ways("Fire", "", k).size() > 1, "the fire desk has words for " + k)
	for k: String in ["nothing", "smoke", "fire", "hurt", "scene", "empty", "out", "held", "false"]:
		check(d.talk.ways("Fire", d.units("Fire")[0], k).size() > 1, "a company has words for " + k)
	# Everybody has a voice, and no two on one channel have the same.
	for c: String in d.channels:
		var had := {}
		for u: String in [""] + d.speakers(c):
			var v: Dictionary = p.voices[d.talk.voice_of(c, u)]
			var is_ := "%s %.2f %.2f" % [v.voice, v.pace, v.pitch]
			check(not had.has(is_), "%s does not sound like %s" % [u, had.get(is_, "")])
			had[is_] = u
			check(v.pace >= 0.9 and v.pace <= 1.15 and v.pitch >= 0.92 and v.pitch <= 1.08, "%s sounds like somebody" % u)
			check(u == "" or p.manners.has(p.manner.get(u, "")), "%s has a way of talking" % u)
	# Small talk can be filled in and is about nothing in the street.
	for c: String in d.channels:
		var all: Array = d.talk.talk.quiet[c]
		check(all.size() > 9, "%s has something to talk about" % c)
		for q: Dictionary in all:
			for t: String in q.say:
				count += 1
				var asks := RadioTalk._asks([t])
				check(asks.all(func(w: String) -> bool: return w in ["a", "b", "clock"] or p.words.has(w)), "small talk can be filled in: " + t)
				check(not "clock" in asks or q.has("clock"), "it waits for a clock: " + t)
				check(t.begins_with("desk: ") or t.begins_with("{a}") or t.begins_with("{b}"), "somebody says it: " + t)
	print("%d lines to put together" % count)
	d.free()


func _codes() -> void:
	check(RadioCodes.caption(["Unit 12, 10-23.", "Two cars."]) == "Unit 12, 10-23 (on scene). Two cars.", "who reads gets the meaning")
	check(RadioCodes.explained("10-4, I'm 10-8. Showing you 10-8.") == "10-4, I'm 10-8 (in service). Showing you 10-8.", "once in a message")
	check(RadioCodes.explained("210-45 and 10-99, 10 to 4") == "210-45 and 10-99, 10 to 4", "and only for a code")
	# Nothing that is written uses a code that has no meaning here.
	var re := RegEx.create_from_string("10-\\d+")
	for f: String in ["phrases.json", "talk.json"]:
		for m in re.search_all(FileAccess.get_file_as_string("res://sounds/dispatch/" + f)):
			check(RadioCodes.MEANS.has(m.get_string()), "%s: %s has a meaning" % [f, m.get_string()])


## Nothing is put the same way twice in a row, and every way has its turn.
func _variety() -> void:
	var d := make()
	for q: Array in [["Police", "", "copy"], ["Police", "Unit 12", "ack"], ["Fire", "Engine 2", "clear"], ["City works", "", "thanks_good"], ["City works", "", "flash"]]:
		var had := {}
		var last := ""
		var n: int = d.talk.ways(q[0], q[1], q[2]).size()
		for i in n * 3:
			var t := d.talk.draw(q[0], q[1], q[2])
			check(t != last, "not twice in a row: " + t)
			last = t
			if i < n:
				had[t] = true
		check(had.size() == n, "all %d ways to say %s have their turn: %d" % [n, q[2], had.size()])
	# The same between two units that talk alike.
	var was := ""
	for i in 30:
		var t := d.talk.crew("Police", ["Unit 12", "Unit 21", "Unit 14"][i % 3], "ack").substr(7)
		check(t != was, "two units do not echo each other: " + t)
		was = t
	d.free()


func _places() -> void:
	var talk := RadioTalk.new()
	talk.open(map_id)
	for q: Array in [["Elm Street at Lowell Street", "Elm Street at Lowell Street", "at Elm Street and Lowell Street"], ["Elm St", "Elm Street", "on Elm Street"], ["Calle Brisa", "Calle Brisa", "on Calle Brisa"],
			["Crosswalk on Pond Road", "the crosswalk on Pond Road", "at the crosswalk on Pond Road"], ["12 Elm Street, Corner Restaurant.", "12 Elm Street, Corner Restaurant", "at 12 Elm Street, Corner Restaurant"], ["Millyard General", "Millyard General", "at Millyard General"], ["Elm Street and two more", "Elm Street and two more", "on Elm Street and two more"]]:
		var w := talk.place_words(q[0])
		check(w.place == q[1] and w.at == q[2], "said as people say it: %s, %s" % [w.place, w.at])
	for q: Array in [["water", "break", "Elm Street, 8 inch main of 1962", "Elm Street"], ["power", "vault", "Vault 412, Elm Street", "Elm Street"], ["power", "light_block", "Elm Street, 12 lights", "Elm Street"], ["bus", "run", "Loomline Bus Garage", ""], ["radio", "plug_key", "Fire, the portable of Engine 1", ""], ["paving", "screed_fuse", "Our own yard, number two paver", "the yard"]]:
		check(RadioTalk.spot(q[0], q[1], q[2]) == q[3], "where it was: " + RadioTalk.spot(q[0], q[1], q[2]))


func _kinds() -> void:
	var d := make()
	for k: String in Jobs.KINDS:
		check(Dispatcher.SIGNAL_CALLS.has(k), "a call for " + k)
	for k: String in Dispatcher.SIGNAL_CALLS.values():
		check(d.bank.phrases.desk["City works"].has(k), "words for " + k)
		check(d.talk.talk.done.signal.has(k), "and for when it is done: " + k)
	d.free()


func _kinds_of(c: Crew) -> Array:
	var out := c.kinds().keys()
	c.free()
	return out


## The kinds of work of every trade, from the trade's own table.
func _work() -> Dictionary:
	return {"signal": Jobs.KINDS.keys() + SchoolJobs.KINDS.keys() + StopJobs.KINDS.keys() + CrossingJobs.KINDS.keys() + FlasherJobs.KINDS.keys(), "water": _kinds_of(WaterTrade.new()) + PurplePipe.KINDS.keys() + StreetBoxes.KINDS.keys() + ZoneValves.KINDS.keys(), "road": RoadCrew.KINDS.keys(), "paving": _kinds_of(PavingTrade.new()),
		"sanitation": Sanitation.KINDS.keys(), "sweep": SweepCrew.KINDS.keys(), "snow": SnowCrew.KINDS.keys(), "parking": ParkingTrade.KINDS.keys(), "tow": TowTrade.KINDS.keys(), "cell": CellTrade.KINDS.keys(), "zone": ZoneCrew.KINDS.keys(),
		"bus": BusTrade.KINDS.keys(), "metro": MetroTrade.KINDS.keys(), "engine": EngineData.KINDS.keys(), "medic": MedicKit.KINDS.keys(), "police": PoliceTrade.KINDS.keys(), "power": PowerKit.KINDS.keys(), "radio": RadioFaults.LIST.keys(), "fire": FireFaults.KINDS.keys(), "storm": ["*"]}


## Whoever finishes something hears of it, in every trade, and the city's own crews say it themselves.
func _finished_jobs() -> void:
	var d := make()
	d.chatter = false
	var air := Air.new()
	air.desk.free()
	air.desk = d
	var a: String = world.signals[0].name
	var n := 0
	var all := _work()
	for trade: String in all:
		check(trade in Air.TRADES, "%s may be told to the others" % trade)
		var unit := air.unit_of(trade)
		if unit == "" or d.channel_of(unit) == "":
			check(not Maps.offers(trade), "%s has a unit on the radio" % trade)
			continue
		for kind: String in all[trade]:
			for how: int in 4:
				log_.clear()
				if how == 3:
					d.crew_done(trade, kind, a, unit)
				else:
					d.job_done(trade, kind, a if how != 1 else "", unit, [5, 3, 1][how], true)
				run(d, 40.0)
				n += 1
				var own := log_.filter(func(l: Dictionary) -> bool: return l.c == d.channel_of(unit))    # the police may hear of it too
				check(own.size() > 0 and unit in own[0].text and not "{" in own[0].text, "%s, %s: finished" % [trade, kind])
				check(how == 3 or own[0].who != unit, "nobody speaks for a player")
				check(how != 3 or own[0].who == unit, "a crew speaks for itself")
				check(["sloppy", "poor", "bad job"].all(func(w: String) -> bool: return not w in own[0].text.to_lower()), "nobody is told off")
	d.job_done("water", "break", a, air.unit_of("water"), 2, false)
	log_.clear()
	run(d, 30.0)
	check(log_.size() == 1 and "list" in log_[0].text or "open" in log_[0].text, "what is not fixed is not said to be")
	check(d.talk.missing.is_empty(), "nothing lacks words: %s" % [d.talk.missing.slice(0, 5)])
	# What a signal's repair ends, the police hear of. A lamp is no news to them.
	log_.clear()
	d.job_done("signal", "police_off", a, Maps.yours("Signal"), 4)
	run(d, 40.0)
	check(log_.any(func(l: Dictionary) -> bool: return l.c == "Police"), "the police hear that a dark signal runs again")
	log_.clear()
	d.job_done("signal", "led", a, Maps.yours("Signal"), 4)
	run(d, 40.0)
	check(not log_.any(func(l: Dictionary) -> bool: return l.c == "Police"), "and nothing of a lamp")
	print("%d jobs finished" % n)
	air.radio.free()
	air.free()
	for q: Array in [["done", 5, ["water", "break", "Elm Street", "Water 1", 4, true], true], ["done", 5, ["nonsense", "break", "Elm Street", "Water 1", 4, true], false], ["done", 5, ["water", "break", "Elm Street", "Water 1", 9, true], false], ["done", 5, ["water"], false],
			["medic", 5, [a], true], ["medic", 5, [a, "Medic 2"], true], ["medic", 5, [a, 7], false], ["scene", 5, ["hurt"], true], ["news", 5, ["crew"], true], ["hauled", 5, [a, "Tow 1"], true], ["hauled", 5, [a, "x".repeat(400)], false]]:
		check(Air.sane(q.slice(0, 3)) == q[3], "what others send is looked over: %s" % [q])
	# Words nobody here knows are taken in without harm.
	d.job_done("water", "from a later version", "Elm Street", "Water 1")
	d.job_done("water", "break", "Elm Street", "Water 99")
	d.hauled(a, "Nobody 1")
	d.hauled(a, "Unit 12")
	run(d, 60.0)
	d.free()


## Every kind of message can be said by whoever picks it from a menu, and a half-filled one is refused.
func _messages() -> void:
	var talk := RadioTalk.new()
	check(talk.open(map_id), "the words work without a dispatcher")
	var a: String = world.signals[20].name
	var count := 0
	for c: String in Dispatcher.ALL:
		for from: String in [""] + talk.speakers[c].keys():
			var all := talk.kinds(c, from)
			for k: String in all:
				var way: String = all[k].text
				var asks := RadioTalk._asks(talk.ways(c, from, k))
				var msg := {"talkgroup": c, "from": from, "kind": k, "n": 3, "hour": 14.5}
				if "unit" in all[k].needs:
					msg.unit = "Engine 4, Ladder 2" if "company" in asks else ("Engine 4" if "engine" in asks else ("Signal 1" if "signal_unit" in asks else ("Line 5" if "line_unit" in asks else talk.speakers[c].keys()[0])))
				if "place" in all[k].needs:
					check(not talk.ways(c, from, k).all(func(w: String) -> bool: return RadioTalk._asks([w]).any(func(q: String) -> bool: return q in ["place", "at", "crossing"])) or talk.build(msg).is_empty(), "%s, %s wants a place" % [c, k])
					msg.place = world.rail.crossings[0].street if "{crossing}" in way else a
				var t := talk.build(msg)
				count += 1
				check(not t.is_empty() and t.seconds > 0.5 and not "{" in t.text, "can be said: %s, %s, %s" % [c, from, k])
	check(talk.build({"talkgroup": "Police", "kind": "nonsense"}).is_empty() and talk.build({"talkgroup": "Police", "kind": "crash_rear", "unit": "Unit 99", "place": a}).is_empty(), "nonsense is refused")
	print("%d messages from a menu" % count)
	var d := make()
	d.chatter = false
	check(d.say({"talkgroup": "Police", "unit": "Unit 12", "kind": "crash_pole", "place": a, "code": "wires", "hour": 9.1, "reply": true}), "a message goes on the air")
	run(d, 40.0)
	check(log_.size() == 2 and log_[0].text.begins_with("Unit 12, ") and "car into a signal pole, %s." % a in log_[0].text and log_[0].text.ends_with(" 09:06.") and log_[1].who == "Unit 12", "as it was put, and answered")
	d.free()


# ---------------------------------------------------------------- order on the air

func _in_order(what: String) -> void:
	var until := {}
	for l in log_:
		check(float(l.t) >= float(until.get(l.c, 0.0)) - 0.001, "%s: nobody talks over another: %s" % [what, l.text])
		until[l.c] = float(l.t) + float(l.secs)


func _said(d: Dispatcher, c: String, text: String) -> int:
	assert(d != null)
	for i in log_.size():
		if log_[i].c == c and text in log_[i].text:
			return i
	return -1


const FLASHES := ["in flash", "is flashing"]
const AGAIN := ["working again", "back to normal", "running again"]


## The first line that has any of these in it.
func _first(d: Dispatcher, words: Array) -> int:
	assert(d != null)
	for i in log_.size():
		if words.any(func(w: String) -> bool: return w in RegEx.create_from_string(" \\([a-z ]+\\)").sub(log_[i].text, "", true)):
			return i
	return -1


## A bank that takes its time.
class Slow extends PhraseBank:
	var late := true
	var asked := 0

	func prepare(_voice: String, _parts: Array) -> void:
		asked += 1

	func ready(_voice: String, _parts: Array) -> bool:
		return not late


func _waits_for_sound() -> void:
	var d := make()
	d.chatter = false
	var slow := Slow.new()
	slow.phrases = d.bank.phrases
	d.bank = slow
	d.crash(world.signals[0].name, "angle")
	check(slow.asked == 3, "every line is made ahead: %d" % slow.asked)
	run(d, 3.5)
	check(log_.is_empty(), "a line waits for its sound")
	run(d, 1.0)
	check(log_.size() == 1, "but not for ever")
	slow.late = false
	run(d, 30.0)
	check(log_.size() == 3 and d.waiting("Police") == 0, "and the rest follows")
	d.ears = ["Fire"]
	slow.late = true
	slow.asked = 0
	log_.clear()
	d.crash(world.signals[1].name, "angle")
	run(d, 1.0)
	check(slow.asked == 0 and log_.size() == 1, "for a channel nobody listens to nothing is made, and nothing waits")
	d.free()


func _queues() -> void:
	var a: String = world.signals[0].name
	var b: String = world.signals[40].name
	# What matters more goes first, but never into the middle of an exchange.
	var d := make()
	d.chatter = false
	d.signal_state(a, "flash")
	run(d, 0.3)
	d.signal_state(b, "fixed")
	var id := d.crash(b, "pole")
	run(d, 90.0)
	check(FLASHES.any(func(t: String) -> bool: return t in log_[0].text), "the first is first: " + log_[0].text)
	check(_said(d, "Police", "into a signal pole") > 0 and _said(d, "Police", "into a signal pole") < _first(d, AGAIN), "an emergency goes before news")
	var i := _said(d, "Police", "into a signal pole")
	check(log_[i + 1].who == d.incidents[id].units[0] and log_[i + 2].who == "Dispatch", "call, answer, copy")
	_in_order("priority")
	# The stages of a call stay in order, however fast they come.
	log_.clear()
	d.on_scene(id, "pole")
	d.update(id, "put_flash")
	d.clear(id)
	run(d, 120.0)
	check(_said(d, "Police", "signal pole is down") >= 0 and _said(d, "Police", "signal pole is down") < _first(d, ["directing traffic", "working traffic"]) and _first(d, ["directing traffic", "working traffic"]) < _first(d, ["10-50 is cleared", "last car is off"]), "a call goes in order")
	check(d.incidents.is_empty() and d._state.values().all(func(s: int) -> bool: return s == 0), "every unit is free again")
	d.free()
	# A call that was heard is followed to its end, however long the channel is taken.
	d = make()
	d.chatter = false
	id = d.crash(a, "angle")
	run(d, 30.0)
	for k in 8:
		d.crash(world.signals[k + 90].name, "pole")
	d.clear(id)
	run(d, 700.0)
	check(log_.any(func(l: Dictionary) -> bool: return "10-50 (crash) is cleared" in l.text or "last car is off" in l.text), "the end of a call is not lost")
	d.free()
	# Old news is dropped, and so is the rest of a call that nobody heard of.
	d = make()
	d.chatter = false
	for k in 12:
		d.signal_state(world.signals[k].name, "fixed")
	var late := d.crash(a, "rear")
	for k in 30:
		d.crash(world.signals[k + 50].name, "pole")
	d.on_scene(late, "two")
	run(d, 900.0)
	check(_first(d, ["rear end", "Rear end", "back of another"]) < 0 and _first(d, ["Two cars", "two car"]) < 0 and not d.incidents.has(late), "a call too old to matter is let go whole")
	check(log_.filter(func(l: Dictionary) -> bool: return AGAIN.any(func(t: String) -> bool: return t in l.text)).is_empty(), "old news is dropped")
	check(d.waiting("Police") == 0, "the queue empties")
	_in_order("backlog")
	d.free()
	# Talk that belongs to no call goes stale as well, once other such talk has been heard.
	d = make()
	d.chatter = false
	d.signal_state(a, "fixed")
	run(d, 20.0)
	check(log_.size() > 0, "the news is heard")
	for k in 12:
		d.crash(world.signals[k + 50].name, "pole")
	d.signal_state(b, "fixed")
	run(d, 900.0)
	check(log_.filter(func(l: Dictionary) -> bool: return AGAIN.any(func(t: String) -> bool: return t in l.text)).size() == 1, "and later news that has waited too long is not")
	d.free()
	# A forgotten call falls silent.
	d = make()
	d.chatter = false
	id = d.crash(a, "angle")
	d.clear(id, true)
	run(d, 60.0)
	check(log_.is_empty() and d.incidents.is_empty(), "a call taken back is not heard")
	# Small talk stops for a call, wherever it has got to.
	d = make()
	d.chatter = false
	var x := d._exchange("Police", Dispatcher.CHAT)
	for k in 5:
		d._say(x, "Unit 12", ["Unit 12, small talk."])
	d._send(x)
	run(d, 1.0)
	d.crash(a, "angle")
	run(d, 20.0)
	check(log_.filter(func(l: Dictionary) -> bool: return "small talk" in l.text).size() == 1 and "10-50" in log_[1].text and log_[1].t < 6.0, "small talk makes way at once")
	d.free()


func _long_day() -> void:
	# Six hours with everything happening at random: nothing without a voice, nobody over another.
	var box := {"m": 0.0}
	var d := make(func() -> Dictionary: return {"hour": fmod(6.0 + box.m / 60.0, 24.0), "raining": int(box.m) % 2 == 0, "dark": [world.signals[3].name, world.signals[9].name], "flash": [world.signals[4].name], "train": world.rail.crossings[0].street, "waiting": int(box.m) % 5})
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var ids := []
	var cuts := []
	var home: Dictionary = world.premises[0]
	for step in 2160:
		var s: String = world.signals[r.randi() % world.signals.size()].name
		if r.randf() < 0.14:
			match r.randi() % 13:
				0: ids.append(d.crash(s, ["angle", "rear", "pole", "train"][r.randi() % 4], {"cars": r.randi_range(2, 4), "middle": r.randf() < 0.5}))
				1: ids.append(d.fire_alarm(home.address, home.name, ["", "smoke", "heat", "pull", "flow", "caller"][r.randi() % 6], r.randf() < 0.3))
				2: ids.append(d.engine_run(s, ["run", "assist", "wires", "train"][r.randi() % 4]))
				3: d.signal_call(Jobs.KINDS.keys()[r.randi() % Jobs.KINDS.size()], s, ["Signal shop", "Signal 1", "Signal 2"][r.randi() % 3], true, r.randf() < 0.2)
				4: d.signal_done(s, ["Signal 1", "Signal 2"][r.randi() % 2])
				5: d.signal_state(s, ["dark", "flash", "fixed"][r.randi() % 3])
				6: cuts.append(d.power_out(s, r.randi_range(0, 9)))
				7: d.building_notice(home.address, home.name, ["drill", "impaired", "restored"][r.randi() % 3])
				8: d.train_on(world.rail.crossings[r.randi() % world.rail.crossings.size()].street)
				9: d.battery_flat(s)
				10: [d.storm, d.storm_over][r.randi() % 2].call()
				11, 12:
					if not cuts.is_empty():
						d.power_back(cuts.pop_back())
		for id: int in ids.duplicate():
			if not d.incidents.has(id):
				ids.erase(id)
				continue
			var i: Dictionary = d.incidents[id]
			if r.randf() < 0.10:
				if i.state == "going":
					d.on_scene(id, ["", "two", "many", "pole", "train"][r.randi() % 5] if i.channel == "Police" else ["", "nothing", "smoke", "fire"][r.randi() % 4])
				elif r.randf() < 0.5:
					if i.channel == "Police":
						d.update(id, ["put_flash", "lane"][r.randi() % 2])
					else:
						d.update(id, ["empty", "out", "held", "false"][r.randi() % 4])
						d.engine_held_up(id, s)
				else:
					d.clear(id)
		run(d, 10.0)
		box.m += 10.0 / 60.0
	check(d.talk.missing.is_empty(), "nothing lacks words: %s" % [d.talk.missing.slice(0, 5)])
	check(log_.all(func(l: Dictionary) -> bool: return l.text != "" and l.who != "" and l.secs > 0.8 and not "{" in l.text), "every line has words and a voice")
	_not_twice("long day")
	_in_order("long day")
	print("%d transmissions in six busy hours" % log_.size())
	d.free()


## Nobody says twice in a row what was just said on that channel, but for one who is asked to.
func _not_twice(what: String) -> void:
	var last := {}
	for l in log_:
		check(last.get(l.c, "") != l.text, "%s: not twice: %s" % [what, l.text])
		last[l.c] = l.text


func _quiet() -> void:
	# With no clock and no weather nobody speaks of them.
	var d := make()
	run(d, 7200.0)
	check(log_.size() > 20 and log_.size() < 400, "some talk in quiet times, not much: %d" % log_.size())
	for l in log_:
		check(not [" rain", "in flash", "is dark", "a train is", "Good morning", "Good evening", "signal calls"].any(func(w: String) -> bool: return w in l.text), "only what is known: " + l.text)
	d.free()
	d = make(func() -> Dictionary: return {"hour": 14.27, "raining": false, "dark": [], "flash": [], "waiting": 3, "open": {"Police": 1}})
	d.mine = [d.units("Police")[0]]
	run(d, 36000.0)
	var secs := {}
	for l in log_:
		secs[l.c] = secs.get(l.c, 0.0) + l.secs
		check(not ["wet", "it's raining", "Rain,", "is dark", "in flash", "train is on", "blocked by a train", "out across", "signal list is empty", "no signal calls"].any(func(w: String) -> bool: return w in l.text), "only what is so: " + l.text)
		check(l.who != d.mine[0] and not l.text.begins_with(d.mine[0]), "nobody speaks for a player: " + l.text)
		check(l.c != "Police" or not "no calls are waiting" in l.text, "nor says that nothing waits when something does")
	print("ten quiet hours: %d transmissions, seconds by channel: %s" % [log_.size(), secs])
	for c: String in Dispatcher.ALL:
		check(secs[c] < 1310.0, "no more talk than there ever was, %s: %.0f s in ten hours" % [c, secs[c]])
	check(_said(d, "Police", "14:15") >= 0 or _said(d, "Fire", "14:15") >= 0, "a time check")
	check(_first(d, ["3 signal calls"]) >= 0, "how many calls wait")
	_not_twice("quiet")
	d.free()


## A day in the city, much as the game tells it. Nothing in it comes too often.
func _whole_day(id: String) -> void:
	var was := [map_id, world, Maps.playing]
	map_id = id
	Maps.playing = id
	world = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s/world.json" % id))
	var box := {"m": 0.0, "dark": [], "flash": []}
	var d := make(func() -> Dictionary: return {"hour": fmod(6.0 + box.m / 60.0, 24.0), "raining": box.m > 480.0 and box.m < 660.0, "dark": box.dark, "flash": box.flash, "train": "", "waiting": 2})
	d.runs = func(p: String) -> bool: return p not in box.dark and p not in box.flash
	var air := Air.new()
	air.desk.free()
	air.desk = d
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var all := _work()
	var trades := all.keys().filter(func(t: String) -> bool: return Maps.offers(t) and air.unit_of(t) != "")
	var due := []                    # [minute, what then]
	var say := "--say" in OS.get_cmdline_user_args()
	for minute in 1440:
		box.m = float(minute)
		for q: Array in due.duplicate():
			if q[0] <= minute:
				due.erase(q)
				q[1].call()
		var s: String = world.signals[r.randi() % world.signals.size()].name
		if r.randf() < 0.055:
			match r.randi() % 6:
				0, 1:
					var nr := d.crash(s, ["angle", "rear", "one", "pole"][r.randi() % 4], {"cars": 2, "middle": r.randf() < 0.4})
					var ems := d.medic(s) if r.randf() < 0.4 else 0
					due.append([minute + 4, func() -> void: d.on_scene(nr, "two"); d.on_scene(ems, "hurt")])
					due.append([minute + 9, func() -> void: d.clear(ems)])
					due.append([minute + 13, func() -> void: d.hauled(s, d._free("City works", "Tow"))])
					due.append([minute + 14, func() -> void: d.clear(nr)])
				2:
					var state: String = ["dark", "flash"][r.randi() % 2]
					box[state].append(s)
					var nr := d.signal_watch(s, state)
					d.signal_call("police_off" if state == "dark" else "ls_open", s)
					due.append([minute + 4, func() -> void: d.on_scene(nr)])
					due.append([minute + 8, func() -> void: d.update(nr, "crew")])
					due.append([minute + 25, func() -> void:
						box[state].erase(s)
						d.job_done("signal", "police_off" if state == "dark" else "ls_open", s, Maps.yours("Signal"), 4)
						d.clear(nr)])
				3:
					var home: Dictionary = world.premises[r.randi() % world.premises.size()]
					var nr := d.fire_alarm(home.address, home.name, ["smoke", "pull", "heat"][r.randi() % 3])
					due.append([minute + 5, func() -> void: d.on_scene(nr, "nothing")])
					due.append([minute + 12, func() -> void: d.update(nr, "false"); d.clear(nr)])
				4:
					var nr := d.engine_run(s)
					due.append([minute + 7, func() -> void: d.on_scene(nr)])
					due.append([minute + 16, func() -> void: d.clear(nr)])
				5:
					var nr := d.power_out(s, r.randi_range(2, 7))
					due.append([minute + 30, func() -> void: d.power_back(nr)])
		if r.randf() < 0.03:
			var trade: String = trades[r.randi() % trades.size()]
			var kind: String = all[trade][r.randi() % all[trade].size()]
			var street: String = s.get_slice(" at ", 0)
			var unit := air.unit_of(trade)
			d.job_done(trade, kind, "" if trade in ["bus", "metro", "storm"] else street, unit, r.randi_range(2, 5))
		run(d, 60.0)
	check(d.talk.missing.is_empty(), "%s: nothing lacks words: %s" % [id, d.talk.missing.slice(0, 5)])
	_in_order(id)
	_not_twice(id)
	var often := {}
	var hours := {}                  # hour -> {line: how often}
	for l in log_:
		check(not "{" in l.text and not ".." in l.text and not " ," in l.text and not "  " in l.text, "%s: well written: %s" % [id, l.text])
		var plain: String = l.text
		for u: String in d.speakers(l.c):
			plain = plain.replace(u, "#")
		often[plain] = often.get(plain, 0) + 1
		var hour: Dictionary = hours.get_or_add(int(l.t / 3600.0), {})
		hour[plain] = hour.get(plain, 0) + 1
		if say:
			print("DAY %s %s  %-13s %-14s %s" % [id, RadioTalk.time(360.0 + l.t / 60.0), l.c, l.who, l.text])
	# "10-4, Unit 12" may come often. What says more may not.
	var most := often.keys().filter(func(t: String) -> bool: return t.split(" ").size() > 5)
	most.sort_custom(func(a: String, b: String) -> bool: return often[a] > often[b])
	print("%s: %d transmissions in a day, %d of them different; most often: %s" % [id, log_.size(), often.size(), most.slice(0, 5).map(func(t: String) -> String: return "%d x %s" % [often[t], t])])
	for t: String in most:
		check(often[t] <= 36, "%s: not too often in a day, %d times: %s" % [id, often[t], t])
	for h: int in hours:
		var all_ := 0
		for t: String in hours[h]:
			all_ += hours[h][t]
			check(hours[h][t] <= 3 or t not in most, "%s: not too often in an hour, %d times: %s" % [id, hours[h][t], t])
		check(hours[h].size() > all_ * 0.7, "%s: in an hour most of it is said once: %d of %d" % [id, hours[h].size(), all_])
	air.radio.free()
	air.free()
	d.free()
	map_id = was[0]
	world = was[1]
	Maps.playing = was[2]


# ---------------------------------------------------------------- the radio

func _recorder() -> AudioEffectRecord:
	RadioSound.make_bus()
	var i := AudioServer.get_bus_index(RadioSound.BUS)
	var r := AudioEffectRecord.new()
	r.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(i, r)
	return r


func _loud(w: AudioStreamWAV, from := 0.0, to := 1.0) -> float:
	var step := 4 if w.stereo else 2
	var n := w.data.size() / step
	var sum := 0.0
	var k := 0
	for i in range(int(n * from), int(n * to), 3):
		sum += pow(w.data.decode_s16(i * step) / 32768.0, 2)
		k += 1
	return 10.0 * log(sum / maxf(k, 1) + 1e-12) / log(10.0)


## Until the next line is on the air: its sound is made first, and that takes real time.
func _begins(d: Dispatcher) -> void:
	var n := log_.size()
	var by := Dice.msec() + 8000
	d.tick(0.1)
	while log_.size() == n and Dice.msec() < by:
		await get_tree().process_frame
		d.tick(0.0)


func _radio() -> void:
	Speech.wanted = true
	var d := make()
	d.chatter = false
	var r := RadioSound.new()
	add_child(r)
	r.listen(d)
	var rec := _recorder()
	var levels := {}
	var lost := {}
	var set_to := {}                # how far the voice is turned up where it is not lost, and the hiss
	var hiss := {}
	for place: String in ["ear", "desk"]:
		r.carried = place == "ear"
		if place == "desk":
			var ear := Camera3D.new()
			add_child(ear)
			ear.make_current()
			r.position = Vector3(0, 0, -1)
		for q: float in [1.0, 0.4, 0.0]:
			if place == "desk" and q == 0.4:
				continue
			r.quality = q
			await get_tree().create_timer(0.4).timeout    # what was playing dies away first
			d.chatter = false
			rec.set_recording_active(true)
			d._now.Police.next = 0.0
			# The same words each time, or one line is louder than the other by itself.
			var x := d._exchange("Police", Dispatcher.ROUTINE)
			d._say(x, "", ["All units, a storm is coming in. Watch for dark signals and wires on the ground."])
			d._send(x)
			await _begins(d)
			check(r.playing.is_empty() == (q == 0.0), "it plays unless it is deaf (%s, %.1f)" % [place, q])
			# How much of the time its speech is lost. The draw is the same every time.
			r._rng.seed = 5
			var by := Dice.msec() + 4000
			var frames := 0
			var gone := 0
			while Dice.msec() < by:
				await get_tree().process_frame
				if not r.playing.is_empty():
					frames += 1
					var loud: float = (r._voice if place == "ear" else r._voice_3d).volume_db
					gone += int(loud < -60.0)
					set_to[place + str(q)] = maxf(set_to.get(place + str(q), -99.0), loud)
					if loud >= -60.0:
						hiss[place + str(q)] = (r._hiss if place == "ear" else r._hiss_3d).volume_db
			lost[place + str(q)] = float(gone) / maxi(frames, 1)
			rec.set_recording_active(false)
			var w := rec.get_recording()
			levels[place + str(q)] = _loud(w) if w != null else -120.0
			r.stop()
			d.tick(60.0)
	print("radio levels, dBFS: ", levels)
	check(levels["ear1.0"] > -35.0, "a carried radio is heard")
	check(levels["desk1.0"] > -45.0, "a radio on a desk is heard")
	check(levels["ear0.0"] < -65.0, "with no signal there is nothing")
	check(lost["ear1.0"] == 0.0 and lost["ear0.4"] > 0.10 and lost["ear0.4"] < 0.85, "a poor signal loses speech, and not all of it: %.0f%%, and %.0f%% with a good one" % [lost["ear0.4"] * 100.0, lost["ear1.0"] * 100.0])
	# Not by a meter on the whole: the radio's compressor evens the voice out, and the hiss fills in what is missing.
	check(set_to["ear0.4"] < set_to["ear1.0"] - 2.0, "and what is left is fainter: %.1f dB" % (set_to["ear0.4"] - set_to["ear1.0"]))
	check(hiss["ear0.4"] > hiss["ear1.0"] + 20.0, "in much more hiss: %.0f dB" % (hiss["ear0.4"] - hiss["ear1.0"]))
	# It goes from start to finish by itself, and is ready for the next.
	r.carried = true
	r.quality = 1.0
	d._bare("Fire", "quiet", Dispatcher.ROUTINE)
	await _begins(d)
	var t := Dice.msec()
	await r.finished
	check(absf((Dice.msec() - t) / 1000.0 - float(log_[-1].secs)) < 0.5, "as long as it should be")
	AudioServer.remove_bus_effect(AudioServer.get_bus_index(RadioSound.BUS), AudioServer.get_bus_effect_count(AudioServer.get_bus_index(RadioSound.BUS)) - 1)
	r.queue_free()
	d.queue_free()


func _render() -> void:
	var out := ProjectSettings.globalize_path("res://").path_join("../.tmp/radio").simplify_path()
	DirAccess.make_dir_recursive_absolute(out)
	var home: Dictionary = world.premises[0]
	var s := names(world.signals, "name")
	var scenes := {
		"1_crash": ["Police", 1.0, func(d: Dispatcher) -> void:
			var id := d.crash("Elm Street at Lowell Street", "angle", {"middle": true})
			d.on_scene(id, "two")
			d.update(id, "put_flash")
			d.clear(id)],
		"2_pole": ["Police", 1.0, func(d: Dispatcher) -> void:
			var id := d.crash("South Fern Avenue at South Oak Street", "pole")
			d.on_scene(id, "pole")
			d.clear(id)],
		"3_fire": ["Fire", 1.0, func(d: Dispatcher) -> void:
			var id := d.fire_alarm(home.address, home.name, "smoke", true)
			d.on_scene(id, "fire")
			d.update(id, "empty")
			d.update(id, "out")
			d.clear(id)],
		"4_engine": ["Fire", 0.6, func(d: Dispatcher) -> void:
			var id := d.engine_run("Valley Street at East Westland Street")
			d.engine_held_up(id, "Bridge Street at Exit 3")
			d.clear(id)],
		"5_storm": ["City works", 1.0, func(d: Dispatcher) -> void:
			d.storm()
			var id := d.power_out("Belcourt Road at West Spruce Terrace", 5)
			d.battery_flat("Granite Street at Tri-City Turnpike ramp")
			d.power_back(id)
			d.signal_call("surge", "Belcourt Road at West Smyth Terrace", "Signal 1", true)
			d.signal_done("Belcourt Road at West Smyth Terrace")],
		"6_weak": ["Police", 0.35, func(d: Dispatcher) -> void:
			d.signal_state(s[7], "dark")
			d.power_out(s[11], 4)
			d.train_on(world.rail.crossings[0].street)],
	}
	for name_: String in scenes:
		var box := {"hour": 14.55}
		var d := make(func() -> Dictionary: return box)
		d.chatter = false
		var r := RadioSound.new()
		add_child(r)
		r.talkgroups = [scenes[name_][0]]
		r.quality = scenes[name_][1]
		r.listen(d)
		var rec := _recorder()
		scenes[name_][2].call(d)
		var text := PackedStringArray()
		r.heard.connect(func(c: String, who: String, words: String, _q: float) -> void: text.append("%6.1f  %s, %s: %s" % [now, c, who, words]))
		rec.set_recording_active(true)
		var last := Time.get_ticks_usec()
		while d.waiting(scenes[name_][0]) > 0 or not r.playing.is_empty():
			await get_tree().process_frame
			var t := Time.get_ticks_usec()
			now += (t - last) / 1e6
			box.hour += (t - last) / 3.6e9
			d.tick((t - last) / 1e6)
			last = t
		await get_tree().create_timer(0.3).timeout
		rec.set_recording_active(false)
		rec.get_recording().save_to_wav(out.path_join(name_ + ".wav"))
		FileAccess.open(out.path_join(name_ + ".txt"), FileAccess.WRITE).store_string("\n".join(text) + "\n")
		AudioServer.remove_bus_effect(AudioServer.get_bus_index(RadioSound.BUS), AudioServer.get_bus_effect_count(AudioServer.get_bus_index(RadioSound.BUS)) - 1)
		print("%s: %.0f s, %d transmissions" % [name_, now, text.size()])
		r.queue_free()
		d.queue_free()
