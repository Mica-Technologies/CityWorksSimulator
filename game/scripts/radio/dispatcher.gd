class_name Dispatcher
extends Node
## The police, fire and city works radio. The game tells it what has happened; it works out who says what
## and when, one voice at a time on each talkgroup. Of the city it says only what it is told. Its small talk in quiet times is about
## what nobody could look for in the street.
##
## A call has stages, and each is a function: crash() or fire_alarm() gives a number, and on_scene(),
## update() and clear() take it. In quiet times it asks `facts` how things are, and may mention one.
##
## A sound is made while the one before is heard, see PhraseBank. Nobody waits long for one: after a while it is said as far as it is.

## Somebody has begun to talk: for captions and for a log.
signal said(talkgroup: String, who: String, text: String)
## The same for radios: {talkgroup, who, text, voice, parts, seconds, priority, alert}.
signal sent(tx: Dictionary)

enum { CHAT, ROUTINE, URGENT, EMERGENCY }

## How long an exchange may wait for the channel before it is old news, in seconds, by priority.
const LIFE := [12.0, 60.0, 150.0, 400.0]
const KEY_UP := 0.30                # the chirp before the voice, and the tail after it
const TAIL := 0.18
const ALERT := 2.3                  # the station's tones before a fire call
const ALL := ["Police", "Fire", "City works"]    # those that every map has; `channels` has them all
const HOLD := 4.0                   # how long a line may wait for its sound
const PAUSE := [165.0, 345.0]         # seconds between two things said in quiet times
const AGAIN := 9000.0               # and until the same is said again
const SMALL := 0.6                  # how much of it is small talk, and not how things are

## What the city's desk says for each kind of call in Jobs.KINDS.
const SIGNAL_CALLS := {
	"stop_time": "stuck", "police_flash": "flash", "controller_off": "flash", "card": "flash", "ls_open": "flash", "led": "lamp", "led_part": "lamp",
	"button_dead": "button", "button_wire": "button", "police_off": "dark", "ls_short": "flash", "controller_dead": "flash", "supply": "flash", "button_stuck": "walk",
	"clock": "timing", "yellow": "yellow", "ped": "ped", "turned": "turned", "det_card": "no_green", "loop": "long_green", "split": "arrow",
	"surge": "dark", "evp_dead": "evp", "evp_stuck": "long_green", "rail_stuck": "no_green", "rail_short": "rail", "monitor": "flash",
	"contactor": "flash", "splice": "flash", "ground": "dark", "pole": "pole", "flasher": "lamp", "walk_led": "lamp", "walk_half": "lamp", "count_dark": "lamp", "count_wrong": "lamp", "relay_flash": "lamp", "relay_open": "flash", "supply_weak": "flash",
	"cam_dirty": "long_green", "cam_dead": "long_green", "radar_dead": "long_green", "cam_aim": "no_green", "zones": "no_green",
	"radar_aim": "no_green", "puck_flat": "one_lane", "fish_dead": "all_long", "puck_hub": "all_long", "bike_min": "timing", "bbs": "service", "head": "head", "walk_head": "walk_head", "relamp": "service", "relamp_all": "service", "borders": "service", "housings": "service", "masts": "service",
	"card_dirty": "flash", "card_wrong": "flash", "door_flash": "flash", "police_manual": "stuck", "breaker": "dark", "transfer": "dark", "power_dip": "dip", "walk_short": "walk_short",
	"ped_recall": "walk", "free_run": "timing", "max_recall": "long_green", "omit": "no_arrow", "passage": "short_green",
}
const CAUSES := ["smoke", "heat", "pull", "flow", "caller"]

class Exchange:
	var channel := ""
	var priority := ROUTINE
	var incident := 0
	var born := 0.0
	var lines: Array[Dictionary] = []   # {who, parts, wait, alert}
	var begun := false

var talk := RadioTalk.new()         # makes the words; it can be used without a Dispatcher
var bank: PhraseBank = talk.bank
## Gives how things are now: {hour: 14.5, raining: false, dark: [names of signals], flash: [names],
## train: a street the train is crossing or "", waiting: signal calls not taken yet}. Any may be left out.
var facts := Callable()
## Whether the signal at a place runs as it should: (name) -> bool. Without it nobody says so.
var runs := Callable()
var channels: Array = []            # the talkgroups there are
## Those somebody listens to. For the others no sound is made.
var ears: Array = ALL
var mine: Array = []                # the units that are players: nobody speaks for them, and nobody is told that they do something
var chatter := true                 # quiet-time talk
var incidents := {}                 # number -> {channel, kind, place, units, state, announced}
var _state := {}                    # unit -> the number of its call, or 0
var _queue := {}                    # talkgroup -> exchanges waiting
var _now := {}                      # talkgroup -> {ex, until, next}: who has the channel
var _heard := {}                    # numbers of calls that have been on the air
var _told := {}                     # what the chatter has said, and when
var _spoke := {}                    # units that have been heard today
var _chat_at := {}
var _clock := 0.0
var _number := 0
var _rng := RandomNumberGenerator.new()


func setup(map_id: String, how_things_are := Callable()) -> bool:
	facts = how_things_are
	Dice.shake(_rng, "dispatcher")
	talk.rng = _rng
	mine = [Maps.yours("Signal")]
	var there := talk.open(map_id)
	channels = talk.channels() if there else ALL
	ears = channels
	for c: String in channels:
		_queue[c] = [] as Array[Exchange]
		_now[c] = {"ex": null, "until": 0.0, "next": 0.0, "held": -1.0}
		_chat_at[c] = _rng.randf_range(20.0, 70.0)
	if not there:
		set_process(false)
		return false
	for c: String in channels:
		for u: String in speakers(c):
			_state[u] = 0
	return true


## The map's units on a talkgroup.
func units(channel: String) -> Array:
	return bank.phrases.channels[channel].units.keys()


## Everybody on it: those that only the radio knows as well.
func speakers(channel: String) -> Array:
	return talk.speakers[channel].keys()


## The talkgroup a unit is on, or "".
func channel_of(unit: String) -> String:
	for c: String in channels:
		if unit in speakers(c):
			return c
	return ""


# ---------------------------------------------------------------- one message, from anybody

## Puts one message on the air: from a player at the dispatcher's desk, another player's radio, or a script.
## See RadioTalk.build for what is in it; also {priority: ROUTINE, reply: true} when the unit called is to
## answer. False when it cannot be said.
func say(msg: Dictionary) -> bool:
	var t := talk.build(msg)
	if t.is_empty():
		return false
	var x := _exchange(t.talkgroup, int(msg.get("priority", ROUTINE)))
	x.lines.append({"who": t.unit, "parts": t.parts, "wait": 0.0, "alert": msg.get("alert", false)})
	if msg.get("reply", false) and t.unit == "":
		for u: String in str(msg.get("unit", "")).split(", "):
			if u in speakers(t.talkgroup):
				_say(x, u, [talk.crew(t.talkgroup, u, "ack")], _rng.randf_range(0.9, 2.2))
	_send(x)
	return true


## Something a unit says in words that are made elsewhere. False when it is not on the radio.
func speak(unit: String, text: String) -> bool:
	var c := channel_of(unit)
	if c == "":
		return false
	var x := _exchange(c, ROUTINE)
	_say(x, unit, [text])
	_send(x)
	return true


# ---------------------------------------------------------------- police

## Cars have met. `how` is "one", "angle", "rear", "pole" or "train", as in Crashes. More that may be known:
## {cars: 3, middle: true when they stand in the intersection, wires: true, unit: who goes}. Gives the number of the call,
## or 0 when there is no place.
func crash(place: String, how: String, more := {}) -> int:
	var id := _open("Police", "crash_" + how, place, [_named("Police", str(more.get("unit", "")))])
	if id == 0:
		return 0
	var i: Dictionary = incidents[id]
	var unit: String = i.units[0]
	var many := int(more.get("cars", 2)) > 2 and how in ["angle", "rear"]
	var grave := how in ["pole", "train"]
	var x := _exchange("Police", EMERGENCY if grave else URGENT, id)
	var first := [talk.desk("Police", "crash_many" if many else "crash_" + how, _words(place, unit))]
	if grave:
		first.append(talk.desk("Police", "again", _words(place)))
	if more.get("wires", how == "pole"):
		first.append(talk.desk("Police", "wires"))
	if more.get("middle", false) and how != "one":
		first.append(talk.desk("Police", "middle"))
	_say(x, "", first)
	_acks(x, unit, [talk.desk("Police", "rail_told")] if how == "train" else [])
	_send(x)
	return id


## An officer goes to a signal that is "dark" or in "flash", to direct traffic. Gives the number of the call. `quietly` when
## they went before anybody here had the radio on: then they are on the scene already.
func signal_watch(place: String, state: String, unit := "", quietly := false) -> int:
	unit = _named("Police", unit)
	var id := _open("Police", "signal", place, [unit])
	if id == 0:
		return 0
	if quietly:
		incidents[id].state = "scene"
		_heard[id] = true
		return id
	var x := _exchange("Police", URGENT, id)
	_say(x, "", [talk.desk("Police", "officer_" + state, _words(place, unit))])
	_acks(x, unit)
	_send(x)
	return id


## The traffic signal somewhere is "dark", "flash" or "fixed", for the police to know. Fire hears of dark ones.
func signal_state(place: String, state: String) -> void:
	_notice("Police", state, place, ["all_way"] if state == "dark" else [], URGENT if state == "dark" else ROUTINE)
	if state == "dark":
		_notice("Fire", state, place, [], ROUTINE)


# ---------------------------------------------------------------- fire

## A building's alarm. `address` and `name` are as in the map's premises; `cause` is one of CAUSES or "".
## With `burning` it is sent as a building fire: say so only when somebody knows.
func fire_alarm(address: String, name_: String, cause := "", burning := false, company := "") -> int:
	if company == "":
		company = _company()
	var where := "%s, %s" % [address, name_]
	var id := _open("Fire", "fire" if burning else "alarm", where, company.split(", "))
	var x := _exchange("Fire", EMERGENCY, id)
	var first := [talk.desk("Fire", "fire" if burning else "alarm", {"company": company}.merged(talk.place_words(where)))]
	if cause in CAUSES:
		first.append(talk.desk("Fire", cause))
	first.append(talk.desk("Fire", "again", _words(address)))
	_say(x, "", first, 0.0, true)
	for u: String in incidents[id].units:
		_say(x, u, [talk.crew("Fire", u, "ack")], _rng.randf_range(0.8, 1.8))
	_say(x, "", [talk.desk("Fire", "copy", {"unit": incidents[id].units[-1]})] + _time(), 0.6)
	_send(x)
	return id


## A fire engine goes out. `why` is "run" when the game gives no reason, or "assist" (a crash the police
## have), "wires" or "train". `unit` may name the engine.
func engine_run(place: String, why := "run", unit := "") -> int:
	unit = _named("Fire", unit, "Engine")
	var id := _open("Fire", why, place, [unit])
	if id == 0:
		return 0
	var x := _exchange("Fire", URGENT, id)
	_say(x, "", [talk.desk("Fire", why, _words(place, unit))], 0.0, true)
	_acks(x, unit)
	_send(x)
	return id


## An ambulance is sent to a crash as well. Gives the number of the call.
func medic(place: String, unit := "") -> int:
	unit = _named("Fire", unit, "Medic")
	var id := _open("Fire", "medic", place, [unit])
	if id == 0:
		return 0
	var x := _exchange("Fire", URGENT, id)
	_say(x, "", [talk.desk("Fire", "medic", _words(place, unit))])
	_acks(x, unit)
	_send(x)
	return id


## The engine came to a signal that did not see it. City works hears where.
func engine_held_up(id: int, place: String, job := true) -> void:
	if not _live(id):
		return
	var unit: String = incidents[id].units[0]
	var x := _exchange("Fire", ROUTINE, id)
	_say(x, unit, [talk.crew("Fire", unit, "no_green")])
	_say(x, "", [talk.desk("Fire", "copy", {"unit": unit})] + ([talk.desk("Fire", "told_works")] if job else []), 0.8)
	_send(x)
	if job:
		signal_call("evp_dead", place)


## "drill", "impaired" (the building's alarm is out of service) or "restored".
func building_notice(address: String, name_: String, what: String) -> void:
	_notice("Fire", what, "%s, %s" % [address, name_], ["no_response"] if what == "drill" else [], ROUTINE)


# ---------------------------------------------------------------- city works

## A call for the signal shop: `kind` is a key of Jobs.KINDS; one not listed here "needs service". `unit` is "Signal shop", "Signal 1" or
## "Signal 2"; a named unit answers when `answers` is set.
func signal_call(kind: String, place: String, unit := "Signal shop", answers := false, wires := false) -> void:
	if place == "":
		return
	var x := _exchange("City works", URGENT if kind == "pole" else ROUTINE)
	_say(x, "", [talk.desk("City works", SIGNAL_CALLS.get(kind, "service"), {"signal_unit": unit}.merged(talk.place_words(place)))] + ([talk.desk("City works", "wires")] if wires else []) + [talk.desk("City works", "again", _words(place))])
	if answers and unit in units("City works"):
		_acks(x, unit)
	_send(x)


## A call for any other crew. `what` is what there is to do, in a few words.
func work_call(unit: String, what: String, place: String) -> void:
	var c := channel_of(unit)
	if c == "" or place == "":
		return
	var x := _exchange(c, ROUTINE)
	_say(x, "", [talk.desk(c, "work", {"what": RadioTalk.first_up(what)}.merged(_words(place, unit)))])
	_send(x)


## A signal crew has finished, and the signal really runs.
func signal_done(place: String, unit := "") -> void:
	if unit == "":
		unit = Maps.yours("Signal")
	var x := _exchange("City works", ROUTINE)
	_say(x, unit, [talk.crew("City works", unit, "fixed")])
	_say(x, "", [talk.desk("City works", "copy_clear", {"unit": unit})] + _time(), 0.8)
	_send(x)
	signal_state(place, "fixed")


## A player has finished a job: the desk says so and thanks them, for nobody speaks in a player's place. `place` may be "". Without
## `fixed` the trouble is still there.
func job_done(trade: String, kind: String, place: String, unit: String, stars := 3, fixed := true) -> void:
	var c := channel_of(unit)
	if c == "":
		return
	var w := _words(place, unit)
	var parts := [talk.desk(c, ("done" if fixed else "left") + ("" if place != "" else "_bare"), w)]
	if fixed:
		parts.append(talk.done(trade, kind))
		# Work that went badly is noted like any other. Work that went well is told so, though not every time.
		if stars >= 4 and _rng.randf() < 0.8:
			parts.append(talk.desk(c, "thanks_good", w))
		elif _rng.randf() < 0.6:
			parts.append(talk.desk(c, "thanks", w))
	var x := _exchange(c, ROUTINE)
	_say(x, "", parts)
	_send(x)
	if fixed and trade == "signal" and SIGNAL_CALLS.get(kind, "") in ["dark", "flash", "pole"] and not incidents.values().any(func(i: Dictionary) -> bool: return i.kind == "signal" and i.place == place):
		_notice("Police", "fixed", place, [], ROUTINE)     # or the officer there says it


## A crew of the city's own has finished one, and says so. With somebody at the desk that is all.
func crew_done(trade: String, kind: String, place: String, unit: String, answered := true) -> void:
	var c := channel_of(unit)
	if c == "":
		return
	var x := _exchange(c, ROUTINE)
	_reply(x, unit, [talk.crew(c, unit, "done" if place != "" else "done_bare", _words(place)), talk.done(trade, kind)] + ([talk.crew(c, unit, "back")] if _rng.randf() < 0.7 else []))
	if answered:
		_say(x, "", [talk.desk(c, "copy_clear", {"unit": unit})] + _time(), 0.8)
	_send(x)


## A tow truck has the last car of a crash on it.
func hauled(place: String, unit: String) -> void:
	var c := channel_of(unit)
	if c != "City works":
		return
	var x := _exchange(c, ROUTINE)
	_reply(x, unit, [talk.crew(c, unit, "hauled", _words(place))])
	_say(x, "", [talk.desk(c, "copy", {"unit": unit})] + _time(), 0.8)
	_send(x)


# ---------------------------------------------------------------- storms and trains

func storm() -> void:
	for c: String in ALL:            # the metro runs under it
		_bare(c, "storm", URGENT)


func storm_over() -> void:
	for c: String in ALL:
		_bare(c, "storm_over", ROUTINE)


## A feeder is down: its signals have no power. The line crew that goes has the number that comes back.
func power_out(near: String, signals_out := 0) -> int:
	var unit := _free("City works", "Line")
	var id := _open("City works", "feeder", near, [unit])
	if id == 0:
		return 0
	var x := _exchange("City works", URGENT, id)
	_say(x, "", [talk.desk("City works", "feeder", {"line_unit": unit}.merged(talk.place_words(near)))] + talk.count("City works", "no_power", signals_out))
	_acks(x, unit)
	_send(x)
	_notice("Police", "power_out", near, [], URGENT, talk.count("Police", "no_power", signals_out))
	_notice("Fire", "power_out", near, [], ROUTINE)
	return id


func power_back(id: int) -> void:
	if not _live(id):
		return
	var i: Dictionary = incidents[id]
	var unit: String = i.units[0]
	var x := _exchange("City works", ROUTINE, id)
	_say(x, unit, [talk.crew("City works", unit, "power_on")])
	_say(x, "", [talk.desk("City works", "power_back", _words(i.place)), talk.desk("City works", "start_flash")], 1.0)
	_say(x, unit, [talk.crew("City works", unit, "clear", _words(i.place))], 1.2)
	_send(x)
	_notice("Police", "power_back", i.place, ["start_flash"], ROUTINE)
	_notice("Fire", "power_back", i.place, [], ROUTINE)
	_close(id)


## A signal's battery has run out in a power cut.
func battery_flat(place: String) -> void:
	_notice("City works", "flat", place, [], URGENT)
	signal_state(place, "dark")


## A train stands or runs on a crossing; `street` is one the railroad crosses.
func train_on(street: String) -> void:
	_bare("Police", "train", ROUTINE, {"crossing": street})
	_bare("Fire", "train_on", ROUTINE, {"crossing": street})


# ---------------------------------------------------------------- what comes after

## The first unit is there. `found` says what it sees: for a crash "two", "many", "pole" or "train"; for a
## building "nothing", "smoke" or "fire"; "hurt" for an ambulance; "" when there is nothing to add.
func on_scene(id: int, found := "") -> void:
	if not _live(id):
		return
	var i: Dictionary = incidents[id]
	i.state = "scene"
	var unit: String = i.units[0]
	var key := found if i.channel == "Fire" and found != "" else ("scene_" + found if found != "" else ("scene_signal" if i.kind == "signal" else "scene"))
	var x := _exchange(i.channel, URGENT, id)
	_reply(x, unit, [talk.crew(i.channel, unit, key, _words(i.place))])
	_say(x, "", [talk.desk(i.channel, "copy_scene", {"unit": unit})] + _time() + ([talk.desk("Police", "told_works")] if found == "pole" else []), 0.7)
	_send(x)


## News from the scene. Police: "put_flash", "lane", "crew" (the signal crew is there and works on it). Fire: "empty" (everybody is out), "out", "held" (the
## sprinklers did it), "false".
func update(id: int, news: String) -> void:
	if not _live(id):
		return
	var i: Dictionary = incidents[id]
	var unit: String = i.units[0]
	var x := _exchange(i.channel, URGENT if i.channel == "Fire" else ROUTINE, id)
	_reply(x, unit, [talk.crew(i.channel, unit, news, _words(i.place))])
	_say(x, "", [talk.desk(i.channel, "copy", {"unit": unit})], 0.7)
	_send(x)


## Done, and every unit is free again. When the game has forgotten a call, `quietly` frees them unheard.
func clear(id: int, quietly := false) -> void:
	if not _live(id):
		return
	var i: Dictionary = incidents[id]
	if quietly:
		_drop_calls(id)
	else:
		var x := _exchange(i.channel, ROUTINE, id)
		var unit: String = i.units[0]
		var key := "clear"
		if str(i.kind).begins_with("crash"):
			key = "clear_crash"
		elif i.kind == "signal" and runs.is_valid() and runs.call(i.place):
			key = "clear_signal"
		# One speaks for all who came.
		var all := " and ".join(i.units)
		_reply(x, unit, [talk.crew(i.channel, unit, key, _words(i.place, all))])
		_say(x, "", [talk.desk(i.channel, "copy_clear", {"unit": all})] + _time(), 0.7)
		_send(x)
	_close(id)


# ---------------------------------------------------------------- time goes on

func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	_clock += delta
	for c: String in channels:
		_channel(c)


func busy(channel: String) -> bool:
	return _clock < float(_now[channel].until)


func waiting(channel: String) -> int:
	return _queue[channel].size() + (1 if _now[channel].ex != null else 0)


func _channel(c: String) -> void:
	var n: Dictionary = _now[c]
	if _clock < float(n.next):
		return
	var q: Array[Exchange] = _queue[c]
	if n.ex == null:
		var best: Exchange = null
		for x: Exchange in q.duplicate():
			if _clock - x.born > float(LIFE[EMERGENCY if _heard.has(x.incident) else x.priority]):    # what was begun is finished
				q.erase(x)
				_forget(x)
			elif best == null or x.priority > best.priority and not _after(x, q):
				best = x
		if best == null:
			if chatter and _clock > float(_chat_at[c]):
				# The metro has little to say, and only to itself.
				_chat_at[c] = _clock + _rng.randf_range(PAUSE[0], PAUSE[1]) * (1.0 if c in ALL else 2.0)
				_chat(c)
			return
		if _held(c, best.lines[0]):
			return                   # and something that matters more may still come before it
		q.erase(best)
		n.ex = best
	var e: Exchange = n.ex
	if e.priority == CHAT and q.any(func(x: Exchange) -> bool: return x.priority > CHAT):
		n.ex = null                  # small talk stops where it is
		return
	if _held(c, e.lines[0]):
		return
	var l: Dictionary = e.lines.pop_front()
	n.held = -1.0
	e.begun = true
	if incidents.has(e.incident):
		incidents[e.incident].announced = true
	if e.incident != 0:
		_heard[e.incident] = true       # 0 is all the talk that belongs to no call
	var secs := _speak(e, l)
	n.until = _clock + secs
	if e.lines.is_empty():
		n.ex = null
		n.next = _clock + secs + _rng.randf_range(1.6, 4.5)
		_chat_at[c] = maxf(float(_chat_at[c]), _clock + secs + 25.0)
	else:
		n.next = _clock + secs + float(e.lines[0].wait)


## Whether a line has to wait for its sound, and may.
func _held(c: String, l: Dictionary) -> bool:
	if c not in ears or bank.ready(talk.voice_of(c, l.who), l.parts):
		return false
	var n: Dictionary = _now[c]
	if float(n.held) < 0.0:
		n.held = _clock
	return _clock - float(n.held) < HOLD


## Whether an earlier part of the same call is still to be said.
func _after(x: Exchange, q: Array[Exchange]) -> bool:
	return x.incident != 0 and q.any(func(o: Exchange) -> bool: return o != x and o.incident == x.incident and q.find(o) < q.find(x))


## A call nobody heard of is not followed up either.
func _forget(x: Exchange) -> void:
	if x.incident == 0 or _heard.has(x.incident):
		return
	_drop_calls(x.incident)
	if incidents.has(x.incident):
		_close(x.incident)


func _drop_calls(id: int) -> void:
	for c: String in channels:
		_queue[c].assign(_queue[c].filter(func(x: Exchange) -> bool: return x.incident != id))


func _speak(e: Exchange, l: Dictionary) -> float:
	var voice := talk.voice_of(e.channel, l.who)
	var secs := KEY_UP + TAIL + (ALERT if l.alert else 0.0) + bank.lasts(voice, l.parts)
	var who: String = l.who if l.who != "" else bank.phrases.channels[e.channel].called
	var text := RadioCodes.caption(l.parts)
	_spoke[l.who] = true
	said.emit(e.channel, who, text)
	sent.emit({"talkgroup": e.channel, "who": who, "text": text, "voice": voice, "parts": l.parts, "seconds": secs, "priority": e.priority, "alert": l.alert, "bank": bank})
	return secs


# ---------------------------------------------------------------- quiet times

## Something to say when nothing goes on: how things are, or small talk. Says nothing when there is nothing new.
func _chat(c: String) -> void:
	var f: Dictionary = facts.call() if facts.is_valid() else {}
	if _rng.randf() < SMALL and _small_talk(c, f):
		return
	var can := []                   # [what it is, the parts]
	var hour := float(f.get("hour", -1.0))
	if hour >= 0.0 and fmod(hour * 60.0, 15.0) < 2.0:
		can.append(["time", [talk.desk(c, "clock", {"clock": RadioTalk.time(int(hour * 4.0) * 15.0)})]])
	var quiet := not _busy_with_calls(c, f)
	if c in ALL:
		var dark: Array = f.get("dark", [])
		if dark.size() > 1:
			can.append(["dark_count", talk.count(c, "out_count", dark.size())])
		if c == "Police":
			for k: String in ["dark", "flash"]:
				var list: Array = f.get(k, [])
				if not list.is_empty():
					var p: String = list[_rng.randi() % list.size()]
					can.append([k + p, [talk.desk(c, k, _words(p))] + ([talk.desk(c, "all_way")] if k == "dark" else [])])
			if f.get("raining", false):
				can.append(["rain", [talk.desk(c, "rain")]])
		var street: String = f.get("train", "")
		if street != "" and c != "City works":
			can.append(["train", [talk.desk(c, "train" if c == "Police" else "train_on", {"crossing": street})]])
		if c == "City works":
			if f.has("waiting"):
				var n := int(f.waiting)
				can.append(["waiting", [talk.desk(c, "quiet")] if n == 0 else ([talk.desk(c, "waiting_one")] if n == 1 else talk.count(c, "waiting", n))])
		elif quiet:
			can.append(["quiet", [talk.desk(c, "quiet")]])
	can.append(["check", []])
	can.append(["status", []])
	can = can.filter(func(o: Array) -> bool: return _clock - float(_told.get(c + o[0], -9999.0)) > (4800.0 if o[1].is_empty() else 2400.0))
	if can.is_empty():
		_small_talk(c, f)
		return
	var it: Array = can[_rng.randi() % can.size()]
	var x := _exchange(c, CHAT)
	if it[1].is_empty():
		var some := speakers(c).filter(func(u: String) -> bool: return u not in mine and not u.begins_with("Plow"))
		if some.is_empty():
			return
		var unit: String = some[_rng.randi() % some.size()]
		if it[0] == "check":
			_say(x, unit, [talk.crew(c, unit, "check")])
			_say(x, "", [talk.desk(c, "check_ok", {"unit": unit})], 0.8)
		else:
			var i: Dictionary = incidents.get(_state[unit], {})
			_say(x, "", [talk.desk(c, "ask", {"unit": unit})])
			_say(x, unit, [talk.crew(c, unit, "free" if i.is_empty() else ("busy" if i.state == "scene" else "going"))], 1.2)
			_say(x, "", [talk.desk(c, "copy", {"unit": unit})], 0.6)
	else:
		_say(x, "", it[1])
	_told[c + it[0]] = _clock
	_send(x)


func _busy_with_calls(c: String, f: Dictionary) -> bool:
	return int(f.get("open", {}).get(c, 0)) > 0 or incidents.values().any(func(i: Dictionary) -> bool: return i.channel == c)


## A few words between people who have nothing to do. Each of them has its turn before one comes again. False when none fits now.
func _small_talk(c: String, f: Dictionary) -> bool:
	var all: Array = talk.talk.quiet.get(c, [])
	var idle := speakers(c).filter(func(u: String) -> bool: return _state[u] == 0 and u not in mine and not u.begins_with("Plow"))
	for k in all.size():
		var n := talk.from_bag("quiet|" + c, all)
		var q: Dictionary = all[n]
		var id := "%s small %d" % [c, n]
		if _clock - float(_told.get(id, -9999.0)) < AGAIN or not _suits(q, c, f):
			continue
		var some := idle.filter(func(u: String) -> bool: return not q.has("who") or u.get_slice(" ", 0) in q.who)
		if q.get("first", false):
			some = some.filter(func(u: String) -> bool: return not _spoke.has(u))
		var two: bool = q.say.any(func(t: String) -> bool: return "{b}" in t)
		if some.is_empty() or two and idle.size() < 2:
			continue
		var words := {"a": some[_rng.randi() % some.size()]}
		if two:
			var rest := idle.filter(func(u: String) -> bool: return u != words.a)
			var alike := rest.filter(func(u: String) -> bool: return q.has("who") and u.get_slice(" ", 0) in q.who)
			rest = rest if alike.is_empty() else alike
			words.b = rest[_rng.randi() % rest.size()]
		if f.has("hour"):
			words.clock = RadioTalk.time(float(f.hour) * 60.0)
		_told[id] = _clock
		var x := _exchange(c, CHAT)
		for t: String in q.say:
			var who: String = "" if t.begins_with("desk: ") else (words.b if t.begins_with("{b}") else words.a)
			_say(x, who, [RadioTalk.first_up(talk.fill(t.trim_prefix("desk: "), words))], 0.0 if x.lines.is_empty() else _rng.randf_range(0.6, 1.4))
		_send(x)
		return true
	return false


## Whether a piece of small talk goes with the hour, the weather and what is going on.
func _suits(q: Dictionary, c: String, f: Dictionary) -> bool:
	var hour := float(f.get("hour", -1.0))
	if hour < 0.0 and (q.has("from") or q.has("clock")):
		return false
	if q.has("from") and not (hour >= float(q.from) and hour < float(q.to) or hour + 24.0 < float(q.to)):
		return false
	if q.has("rain") and (not f.has("raining") or f.raining != q.rain):
		return false
	return not q.get("quiet", false) or not _busy_with_calls(c, f)


## A crew tries its radio, and the dispatcher says how well they are heard. False when they have no voice.
func radio_check(unit: String) -> bool:
	for c: String in channels:
		if unit in speakers(c):
			var x := _exchange(c, URGENT)
			_say(x, unit, [talk.crew(c, unit, "check")])
			_say(x, "", [talk.desk(c, "check_ok", {"unit": unit})], 0.8)
			_send(x)
			return true
	return false


# ---------------------------------------------------------------- putting it together

func _open(channel: String, kind: String, place: String, who: Array) -> int:
	if place == "":
		return 0
	_number += 1
	incidents[_number] = {"channel": channel, "kind": kind, "place": place, "units": who, "state": "going", "announced": false}
	for u: String in who:
		_state[u] = _number
	return _number


func _live(id: int) -> bool:
	return incidents.has(id)


func _close(id: int) -> void:
	for u: String in incidents[id].units:
		if _state[u] == id:
			_state[u] = 0
	incidents.erase(id)


## The one that is named, if there is one of that name here, or any that is free.
func _named(channel: String, unit: String, kind := "") -> String:
	return unit if unit in speakers(channel) else _free(channel, kind)


## A unit with nothing to do, or the one that has been out longest.
func _free(channel: String, kind := "") -> String:
	var all := units(channel).filter(func(u: String) -> bool: return u.begins_with(kind))
	if all.is_empty():
		return ""
	var others := all.filter(func(u: String) -> bool: return u not in mine)
	if not others.is_empty():
		all = others
	var idle := all.filter(func(u: String) -> bool: return _state[u] == 0)
	if idle.is_empty():
		all.sort_custom(func(a: String, b: String) -> bool: return _state[a] < _state[b])
		return all[0]
	return idle[_rng.randi() % idle.size()]


func _company() -> String:
	var all: Array = bank.phrases.lists.company
	var idle := all.filter(func(c: String) -> bool: return Array(c.split(", ")).all(func(u: String) -> bool: return _state[u] == 0))
	if idle.is_empty():
		idle = all
	return idle[_rng.randi() % idle.size()]


func _exchange(channel: String, priority: int, incident := 0) -> Exchange:
	var x := Exchange.new()
	x.channel = channel
	x.priority = priority
	x.incident = incident
	return x


func _say(x: Exchange, who: String, parts: Array, wait := 0.0, alert := false) -> void:
	var good := parts.filter(func(p: String) -> bool: return p != "")
	if not good.is_empty():
		x.lines.append({"who": who, "parts": good, "wait": wait, "alert": alert})


## What a unit has to say on a call. Now and then the desk did not get it, and hears it once more; not when others wait.
func _reply(x: Exchange, unit: String, parts: Array) -> void:
	_say(x, unit, parts)
	var said_: String = parts[0]
	if not said_.begins_with(unit + ", ") or _rng.randf() > 0.06 or waiting(x.channel) > 0:
		return
	_say(x, "", [talk.desk(x.channel, "say_again", {"unit": unit})], 0.7)
	_say(x, unit, [RadioTalk.first_up(said_.trim_prefix(unit + ", "))] + parts.slice(1), 0.9)


## The unit that was called answers, and the desk notes it.
func _acks(x: Exchange, unit: String, more := []) -> void:
	_say(x, unit, [talk.crew(x.channel, unit, "ack")], _rng.randf_range(0.9, 2.2))
	_say(x, "", [talk.desk(x.channel, "copy", {"unit": unit})] + _time() + more, 0.7)


## What a line may need to know of a place, and who it is about.
func _words(place: String, unit := "") -> Dictionary:
	var w := talk.place_words(place) if place != "" else {}
	if unit != "":
		for k: String in RadioTalk.NAMED:
			w[k] = unit
	return w


func _send(x: Exchange) -> void:
	if x.lines.is_empty():
		return
	x.born = _clock
	if x.channel in ears:
		for l: Dictionary in x.lines:
			bank.prepare(talk.voice_of(x.channel, l.who), l.parts)
	_queue[x.channel].append(x)


func _notice(channel: String, key: String, place: String, then: Array, priority: int, more := []) -> void:
	var x := _exchange(channel, priority)
	_say(x, "", [talk.desk(channel, key, _words(place))] + more + then.map(func(k: String) -> String: return talk.desk(channel, k)))
	_send(x)


func _bare(channel: String, key: String, priority: int, words := {}) -> void:
	var x := _exchange(channel, priority)
	_say(x, "", [talk.desk(channel, key, words)])
	_send(x)


## The time on the city's clock, when the game gives it. Not every time.
func _time() -> Array:
	var f: Dictionary = facts.call() if facts.is_valid() else {}
	if not f.has("hour") or _rng.randf() > 0.55:
		return []
	return [talk.desk("Police", "stamp", {"clock": RadioTalk.time(float(f.hour) * 60.0)})]
