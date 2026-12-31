class_name PhraseBank
extends RefCounted
## What can be said on the air, and by whom: the phrases of sounds/dispatch/phrases.json, with the units of this map. The sound
## comes from Speech, which can say anything, so nothing has to be recorded.
##
## Making a line takes a moment. Whoever is about to say one calls `prepare`, and plays it when it is `ready`.

const DIR := "res://sounds/dispatch"

var phrases: Dictionary = {}
var places := true
var quiet := {}                     # voices nobody listens to now: no work is done for them


func open(_map := "") -> bool:
	phrases = read()
	if phrases.is_empty():
		push_warning("The dispatcher has no phrases.")
	return not phrases.is_empty()


## What can be said, with the units of the map that is played.
static func read() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join("phrases.json")))
	if not d is Dictionary:
		return {}
	man(d, Maps.units())
	return d


## The units of a map in the place of the first one's. A unit the phrases know keeps its voice, the others take turns with
## theirs.
static func man(p: Dictionary, units: Dictionary) -> void:
	var of := {}                    # Engine: ["Engine 1", "Engine 2"]
	for u: String in units:
		of.get_or_add(u.get_slice(" ", 0), []).append(u)
	for c: String in p.channels:
		var was: Dictionary = p.channels[c].units
		var words := {}
		for u: String in was:
			words[u.get_slice(" ", 0)] = true
		var mine := {}
		for k: String in words:
			for u: String in of.get(k, []):
				mine[u] = was.get(u, was.values()[mine.size() % was.size()])
		p.channels[c].units = mine
	var pairs: Array = p.lists.company
	if not pairs.all(func(t: String) -> bool: return Array(t.split(", ")).all(func(u: String) -> bool: return units.has(u))):
		var ladders: Array = of.get("Ladder", [])
		pairs = range(of.Engine.size()).map(func(i: int) -> String: return of.Engine[i] + (", " + ladders[i % ladders.size()] if not ladders.is_empty() else ""))
	p.lists.company = pairs
	p.lists.signal_unit = ["Signal shop"] + of.Signal
	p.lists.line_unit = of.Line


func has(_voice: String, text: String) -> bool:
	return text != ""


## Who that is: {voice, pace, pitch}, see Speech.
func who(voice: String) -> Dictionary:
	return phrases.get("voices", {}).get(voice, {})


## Said in one breath, as a line is, and not part by part.
static func whole(parts: Array) -> String:
	return " ".join(parts)


func prepare(voice: String, parts: Array) -> void:
	if not quiet.has(voice):
		Speech.prepare(whole(parts), who(voice))


## Whether it can be played, or never will be.
func ready(voice: String, parts: Array) -> bool:
	return not Speech.on() or quiet.has(voice) or Speech.has_line(whole(parts), who(voice))


## The sound of a line, or [] when there is none.
func line(voice: String, parts: Array) -> Array[AudioStream]:
	var w := Speech.get_line(whole(parts), who(voice))
	var out: Array[AudioStream] = []
	if w != null:
		out.append(w)
	return out


## How long it takes, in seconds: exactly once it is ready, and about as long before.
func lasts(voice: String, parts: Array) -> float:
	var w := Speech.get_line(whole(parts), who(voice))
	return w.get_length() if w != null else Speech.guess(whole(parts), who(voice))
