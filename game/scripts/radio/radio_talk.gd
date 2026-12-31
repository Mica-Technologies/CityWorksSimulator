class_name RadioTalk
extends RefCounted
## Puts words to what is said on the radio: who says it, on which talkgroup, and how. The same thing is never put the same way
## twice in a row. The automatic Dispatcher uses it, and so can a player's own radio or desk: nothing here decides anything.
##
## The words are in sounds/dispatch/phrases.json and talk.json. What is spoken and what is written differ in one way: see RadioCodes.

const TALK := "res://sounds/dispatch/talk.json"
const NAMED := ["unit", "company", "engine", "signal_unit", "line_unit"]    # a unit goes in any of these
const GIVEN := ["unit", "company", "engine", "signal_unit", "line_unit", "place", "at", "crossing", "n"]    # what a message can hold
## A street is "on", anything else is "at".
const STREETS := ["Street", "Avenue", "Road", "Drive", "Lane", "Court", "Place", "Terrace", "Circle", "Way", "Trail", "Mile", "Highway", "Grade", "Boulevard", "Parkway"]
const CALLES := ["Calle", "Camino", "Paseo", "Vereda", "Avenida", "Via"]

var bank := PhraseBank.new()
var missing: Array[String] = []     # keys asked for that have no words
var rng := Dice.of("radio talk")
var speakers := {}                  # talkgroup -> {unit: voice}: those of the map, and those that are on no list of units
var firsts := {}                    # trade -> the one of those who is the player
var talk := {}                      # talk.json
var _bags := {}                     # what there is to draw from -> what has not been drawn yet
var _last := {}                     # what was drawn last, by what was asked for


func open(map_id: String) -> bool:
	if not bank.open(map_id):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TALK))
	talk = d if d is Dictionary else {"done": {}, "quiet": {}}
	var p := bank.phrases
	for c: String in p.channels:
		speakers[c] = p.channels[c].units.duplicate()
	for trade: String in p.extra:
		if not p.extra[trade] is Dictionary or not Maps.offers(trade) or trade == "metro" and not FileAccess.file_exists(str(Maps.here().get("dir", "")).path_join("metro.json")):
			continue
		var x: Dictionary = p.extra[trade]
		if not p.channels.has(x.channel):
			p.channels[x.channel] = {"desk": x.desk, "called": x.called, "units": {}}
			speakers[x.channel] = {}
		speakers[x.channel].merge(x.units)
		firsts[trade] = x.units.keys()[0]
	return true


## The talkgroups of this map.
func channels() -> Array:
	return bank.phrases.channels.keys()


## One message:
##   talkgroup  "Police", "Fire" or "City works"
##   from       the unit that talks, or "" for the desk
##   unit       the unit the desk calls, or a company as in the list ("Engine 4, Ladder 2")
##   kind       a key of phrases.json for that talkgroup: "crash_angle", "dark", "copy", "scene" ...
##   place      a signal's name, a street, or "address, name" of a building
##   what       for the kind "work": what there is to do, in a few words
##   code       more to add: a key or a list of keys, such as "wires" or "all_way"
##   n, hour    a number, and the time of day (14.5) to end with
## Gives {talkgroup, unit (who talks, "" for the desk), who, voice, parts, text, seconds}, or an empty one when
## it cannot be said because something it needs was left out.
func build(msg: Dictionary) -> Dictionary:
	var c: String = msg.get("talkgroup", "")
	var from: String = msg.get("from", "")
	if not speakers.has(c) or from != "" and not speakers[c].has(from):
		return {}
	var called: String = from if from != "" else str(msg.get("unit", ""))
	if from == "" and Array(called.split(", ", false)).any(func(u: String) -> bool: return not speakers[c].has(u) and u != "Signal shop"):
		return {}
	var words := {"n": str(int(msg.get("n", 0)))}
	if called != "":
		for k: String in NAMED:
			words[k] = called
	if str(msg.get("place", "")) != "":
		words.merge(place_words(msg.place))
		words.crossing = words.place
	if msg.has("what"):
		words.what = first_up(str(msg.what))
	if msg.has("hour"):
		words.clock = time(float(msg.hour) * 60.0)
	var parts := []
	var code: Variant = msg.get("code", [])
	for k: String in [msg.get("kind", "")] + ([code] if code is String else code):
		var way := draw(c, from, k, false)
		if way == "":
			return {}
		var t := fill(way, words)
		if "{" in t:
			return {}
		parts.append(t)
	if from == "" and msg.has("hour"):
		parts.append(words.clock + ".")
	var voice := voice_of(c, from)
	return {"talkgroup": c, "unit": from, "who": name_of(c, from), "voice": voice, "parts": parts, "text": RadioCodes.caption(parts), "seconds": bank.lasts(voice, parts)}


## What the desk, or a unit, can say on a talkgroup, for a menu: {kind: {text, needs}}, where needs lists
## what else the message must have, of "unit", "place" and "n".
func kinds(channel: String, from := "") -> Dictionary:
	var p: Dictionary = bank.phrases
	var all: Dictionary = (p.every_desk if from == "" else p.every_crew).duplicate()
	all.merge((p.desk if from == "" else p.crew).get(channel, {}), true)
	var out := {}
	for k: String in all:
		var words := _asks(all[k])
		if k == "again" or words.any(func(w: String) -> bool: return w not in GIVEN):
			continue
		var needs := []
		if from == "" and words.any(func(w: String) -> bool: return w in NAMED):
			needs.append("unit")
		if words.any(func(w: String) -> bool: return w in ["place", "at", "crossing"]):
			needs.append("place")
		if "n" in words:
			needs.append("n")
		var way: String = all[k][0]
		out[k] = {"text": way.format({"unit": from}) if from != "" else way, "needs": needs}
	return out


## The {words} that any of these lines wants.
static func _asks(list: Array) -> Array:
	var out := {}
	for t: String in list:
		for bit in t.split("{").slice(1):
			out[bit.get_slice("}", 0)] = true
	return out.keys()


func voice_of(channel: String, unit: String) -> String:
	return bank.phrases.channels[channel].desk if unit == "" else speakers[channel][unit]


func name_of(channel: String, unit: String) -> String:
	return unit if unit != "" else str(bank.phrases.channels[channel].called)


## The time of day, from minutes after midnight.
static func time(minutes: float) -> String:
	var m := posmod(int(minutes), 1440)
	return "%02d:%02d" % [m / 60, m % 60]


# ---------------------------------------------------------------- one line

func desk(channel: String, key: String, words := {}) -> String:
	return fill(draw(channel, "", key), words)


func crew(channel: String, unit: String, key: String, words := {}) -> String:
	return fill(draw(channel, unit, key), {"unit": unit}.merged(words))


func count(channel: String, key: String, n: int) -> Array:
	return [desk(channel, key, {"n": n})] if n >= 2 else []


## All the ways to say something. A unit has its own beside everybody's.
func ways(channel: String, from: String, key: String) -> Array:
	var p: Dictionary = bank.phrases
	if from == "":
		return p.desk.get(channel, {}).get(key, p.every_desk.get(key, []))
	var own: Dictionary = p.manners.get(p.manner.get(from, ""), {})
	return p.crew.get(channel, {}).get(key, p.every_crew.get(key, [])) + own.get(channel, own.get("every", {})).get(key, [])


## One of them, with its {words} still open.
func draw(channel: String, from: String, key: String, needed := true) -> String:
	var all := ways(channel, from, key)
	if all.is_empty():
		if needed:
			lack("%s: %s" % [channel, key])
		return ""
	var group := "%s|%s|%s" % [channel, "" if from == "" else "crew", key]
	return all[from_bag(group if from == "" else "%s|%s" % [group, bank.phrases.manner.get(from, "")], all, group)]


## Which of a list is next. All of them have their turn before one comes again, and none comes twice in a row. `group` is for bags
## that hold some of the same.
func from_bag(id: String, all: Array, group := "") -> int:
	var bag: Array = _bags.get_or_add(id, [])
	if bag.is_empty():
		for i in all.size():
			bag.insert(rng.randi_range(0, i), i)
	if group == "":
		group = id
	if str(all[bag[-1]]) == _last.get(group, "") and all.size() > 1:
		if bag.size() > 1:
			bag.push_front(bag.pop_back())
		else:
			var other := (int(bag[0]) + 1) % all.size()
			_last[group] = str(all[other])
			return other
	var i: int = bag.pop_back()
	_last[group] = str(all[i])
	return i


## Puts the words in. One that nobody gave is taken from the lists, and stays the same for whoever uses `words` again.
func fill(way: String, words: Dictionary) -> String:
	var lists: Dictionary = bank.phrases.words
	for w: String in _asks([way]):
		if not words.has(w) and lists.has(w):
			words[w] = lists[w][from_bag("word|" + w, lists[w])]
	return way.format(words)


static func first_up(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


# ---------------------------------------------------------------- places and work

## A place as it is said: {place, at}. A corner is "Elm Street at Lowell Street", and one is "at Elm Street and Lowell Street".
func place_words(place: String) -> Dictionary:
	var t := place.trim_suffix(".")
	var long: Dictionary = bank.phrases.bus.long
	t = " ".join(Array(t.split(" ")).map(func(w: String) -> String: return long[w.trim_suffix(",")] + ("," if w.ends_with(",") else "") if long.has(w.trim_suffix(",")) else w))
	if t.begins_with("Crosswalk on "):
		t = "the c" + t.substr(1)
	var name_ := t.get_slice(" and ", 0)
	var street := not name_.left(1).is_valid_int() and not "," in name_ and not " at " in name_ and not name_.begins_with("the ") and (name_.get_slice(" ", name_.get_slice_count(" ") - 1) in STREETS or name_.get_slice(" ", 0) in CALLES)
	return {"place": t, "at": ("on " if street else "at ") + (t.replace(" at ", " and "))}


## Whether a place can be said at all.
func knows(_channel: String, place: String) -> bool:
	return place != ""


## Where a job was, short enough for the radio, out of what the job card says; "" when it has no place in the street.
static func spot(trade: String, kind: String, card: String) -> String:
	if trade in ["bus", "metro"] or trade == "radio" and (kind.begins_with("plug_") or kind.begins_with("car_") or kind in ["bricked", "stuck_mic", "wrong_tone"]):
		return ""
	if "yard" in card.to_lower() and trade in ["paving", "sweep"]:
		return "the yard"
	var bits := card.split(", ")
	if trade == "power" and bits.size() > 1:
		return bits[1] if bits[0].begins_with("Vault") or bits[0].begins_with("Cabinet") or not bits[1].left(1).is_valid_int() else bits[0]
	return bits[0]


## What has come of a job, as a sentence that the crew and the desk can both say.
func done(trade: String, kind: String) -> String:
	var all: Dictionary = talk.done.get(trade, {})
	var key := kind
	if not all.has(key) and trade == "signal":
		key = Dispatcher.SIGNAL_CALLS.get(kind, kind)
	if not all.has(key):
		key = "*"
		for k: String in all:
			if k.ends_with("_") and kind.begins_with(k):
				key = k
	if not all.has(key):
		lack("done: %s, %s" % [trade, kind])
		return ""
	return all[key][from_bag("done|%s|%s" % [trade, key], all[key])]


func lack(what: String) -> void:
	if what not in missing:
		missing.append(what)
		push_warning("The radio has no words for " + what)
