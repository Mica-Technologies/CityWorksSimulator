class_name RadioTalk
extends RefCounted
## Turns a structured message into words that have been recorded: who says it, on which talkgroup, and what.
## The automatic Dispatcher uses it, and so can a player's own radio or desk: nothing here decides anything.

var bank := PhraseBank.new()
var missing: Array[String] = []     # texts asked for that have no recording
var rng := RandomNumberGenerator.new()

const NAMED := ["unit", "company", "engine", "signal_unit", "line_unit"]    # a unit goes in any of these


## One message:
##   talkgroup  "Police", "Fire" or "City works"
##   from       the unit that talks, or "" for the desk
##   unit       the unit the desk calls, or a company as in the list ("Engine 4, Ladder 2")
##   kind       a key of phrases.json for that talkgroup: "crash_angle", "dark", "copy", "scene" ...
##   place      a signal's name, a street, or "address, name" of a building
##   code       more to add: a key or a list of keys, such as "wires" or "all_way"
##   n, hour    a number, and the time of day (14.5) to end with
## Gives {talkgroup, unit (who talks, "" for the desk), who, voice, parts, text, seconds}, or an empty one when
## it cannot be said: something it needs was left out, or has no recording.
func build(msg: Dictionary) -> Dictionary:
	var c: String = msg.get("talkgroup", "")
	var from: String = msg.get("from", "")
	if not bank.phrases.channels.has(c) or from != "" and not bank.phrases.channels[c].units.has(from):
		return {}
	var voice := voice_of(c, from)
	var words := {"n": str(int(msg.get("n", 0))), "crossing": msg.get("place", "")}
	for k: String in NAMED:
		words[k] = from if from != "" else msg.get("unit", "")
	var ways := _ways(c, from, msg.get("kind", ""))
	if ways.is_empty():
		return {}
	var way: String = ways[rng.randi() % ways.size()]
	var parts := [way.format(words)]
	var place: String = msg.get("place", "")
	if from == "" and place != "" and not "{crossing}" in way:
		var there := at(c, place)
		if there.is_empty():
			return {}
		parts += there
	elif way.ends_with(","):
		return {}
	var code: Variant = msg.get("code", [])
	for k: String in ([code] if code is String else code):
		var more := _ways(c, from, k)
		if more.is_empty():
			return {}
		parts.append(str(more[0]).format(words))
	if from == "" and msg.has("hour"):
		parts.append(time(float(msg.hour) * 60.0))
	if not parts.all(func(p: String) -> bool: return bank.has(voice, p)):
		return {}
	return {"talkgroup": c, "unit": from, "who": name_of(c, from), "voice": voice, "parts": parts, "text": caption(parts), "seconds": bank.lasts(voice, parts)}


## What the desk, or a unit, can say on a talkgroup, for a menu: {kind: {text, needs}}, where needs lists
## what else the message must have, of "unit", "place" and "n".
func kinds(channel: String, from := "") -> Dictionary:
	var p: Dictionary = bank.phrases
	var all: Dictionary = (p.every_desk if from == "" else p.every_crew).duplicate()
	all.merge(p.desk[channel] if from == "" else p.crew[channel], true)
	var out := {}
	for k: String in all:
		var way: String = all[k][0]
		if k in ["place", "street", "cross", "again", "stamp", "clock", "at"]:
			continue
		var needs := []
		if from == "" and NAMED.any(func(w: String) -> bool: return "{%s}" % w in way):
			needs.append("unit")
		if way.ends_with(",") or "{crossing}" in way:
			needs.append("place")
		if "{n}" in way:
			needs.append("n")
		out[k] = {"text": way.format({"unit": from}) if from != "" else way, "needs": needs}
	return out


func voice_of(channel: String, unit: String) -> String:
	var c: Dictionary = bank.phrases.channels[channel]
	return c.desk if unit == "" else c.units[unit]


func name_of(channel: String, unit: String) -> String:
	return unit if unit != "" else str(bank.phrases.channels[channel].called)


static func caption(parts: Array) -> String:
	return " ".join(parts)


## The time of day to the nearest five minutes, from minutes after midnight: only those are recorded.
static func time(minutes: float) -> String:
	var m := roundi(minutes / 5.0) * 5 % 1440
	return "%02d:%02d." % [m / 60, m % 60]


func desk(channel: String, key: String, words := {}) -> String:
	return _pick(_ways(channel, "", key), key, words)


func crew(channel: String, unit: String, key: String) -> String:
	return _pick(_ways(channel, unit, key), key, {"unit": unit})


func _ways(channel: String, from: String, key: String) -> Array:
	var p: Dictionary = bank.phrases
	if from == "":
		return p.desk[channel].get(key, p.every_desk.get(key, []))
	return p.crew[channel].get(key, p.every_crew.get(key, []))


func _pick(ways: Array, key: String, words: Dictionary) -> String:
	if ways.is_empty():
		lack("phrases", key)
		return ""
	return str(ways[rng.randi() % ways.size()]).format(words)


## A place as it is said: a whole recording for a signal or a building, else its two streets, else the street.
func at(channel: String, place: String) -> Array:
	var voice := voice_of(channel, "")
	var names := place.split(" at ")
	for p: String in [place, " at ".join([names[-1], names[0]])]:
		if bank.has(voice, p + "."):
			return [p + "."]
	if Array(names).all(func(s: String) -> bool: return bank.has(voice, s + ",")):
		return [names[0] + ","] if names.size() == 1 else [names[0] + ",", desk(channel, "cross"), names[1] + ","]
	lack(voice, place)
	return []


## Whether a place can be said at all.
func knows(channel: String, place: String) -> bool:
	var voice := voice_of(channel, "")
	var names := Array(place.split(" at "))
	return not bank.places or bank.has(voice, place + ".") or bank.has(voice, "%s at %s." % [names[-1], names[0]]) or names.all(func(s: String) -> bool: return bank.has(voice, s + ","))


func count(channel: String, key: String, n: int) -> Array:
	return [desk(channel, key, {"n": n})] if n >= 2 and n <= 30 else []


func lack(voice: String, text: String) -> void:
	if not bank.places:
		return
	var what := "%s: %s" % [voice, text]
	if what not in missing:
		missing.append(what)
		push_warning("No recording for " + what)
