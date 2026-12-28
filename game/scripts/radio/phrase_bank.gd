class_name PhraseBank
extends RefCounted
## The recorded phrases of the dispatcher: which there are, how long each is, and its sound. Every clip is
## an Ogg file whose first 4 kB are the same as every other's, so a bank keeps those once, at its front.
## Made by tools/voice/build.mjs.

const DIR := "res://sounds/dispatch"
const GAP := 0.08                   # seconds more of silence after a full stop, when something follows it

var phrases: Dictionary = {}
var places := false                 # there are recordings of this map's streets
var _files := {}                    # bank -> the open file
var _heads := {}                    # bank -> what every clip in it begins with
var _clips := {}                    # voice -> text -> [bank, from, size, seconds]


## Opens the phrases that every map shares, and the street names of this one. A map without any has "" for a voice: then
## the dispatcher leaves the places out.
func open(voice: String) -> bool:
	phrases = read()
	if phrases.is_empty():
		push_warning("The dispatcher has no phrases.")
		return false
	if not _bank("general"):
		return false
	places = voice != "" and _bank(voice)
	return true


## Where the recordings of a map are: with those of the game, or with the map when it is a download of its own. While
## developing, those of such a map are in sounds/maps, which no build takes along.
static func _where(id: String) -> PackedStringArray:
	for at: String in [DIR.path_join(id) + ".bank", str(Maps.here().get("dir", "")).path_join("voice.bin"), "res://sounds/maps".path_join(id) + ".bank"]:
		var list := at.get_basename() + ".json"
		if FileAccess.file_exists(at) and FileAccess.file_exists(list):
			return [at, list]
	return []


## What can be said, with the units of the map that is played.
static func read() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join("phrases.json")))
	if not d is Dictionary:
		return {}
	man(d, Maps.units())
	return d


## The units of a map in the place of the first one's. A unit the phrases know keeps its voice, the others take turns with
## theirs. tools/voice/build.mjs does the same.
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


func _bank(id: String) -> bool:
	var at := _where(id)
	if at.is_empty():
		push_warning("No voice recordings: " + id)
		return false
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(at[1]))
	var f := FileAccess.open(at[0], FileAccess.READ)
	_files[id] = f
	_heads[id] = f.get_buffer(int(d.head))
	for voice: String in d.clips:
		var mine: Dictionary = _clips.get_or_add(voice, {})
		var more: Dictionary = d.clips[voice]
		for text: String in more:
			var c: Array = more[text]
			mine[text] = [id, int(c[0]), int(c[1]), float(c[2])]
	return true


func has(voice: String, text: String) -> bool:
	return _clips.has(voice) and _clips[voice].has(text)


func seconds(voice: String, text: String) -> float:
	return float(_clips[voice][text][3]) if has(voice, text) else 0.0


func stream(voice: String, text: String) -> AudioStream:
	if not has(voice, text):
		return null
	var c: Array = _clips[voice][text]
	var f: FileAccess = _files[c[0]]
	f.seek(int(c[1]))
	return AudioStreamOggVorbis.load_from_buffer((_heads[c[0]] as PackedByteArray) + f.get_buffer(int(c[2])))


## What is said one after the other, with a breath between two sentences.
func line(voice: String, parts: Array) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	for i in parts.size():
		out.append(stream(voice, parts[i]))
		if _breath(parts, i):
			out.append(_silence())
	return out


## How long `line` takes, in seconds.
func lasts(voice: String, parts: Array) -> float:
	var secs := 0.0
	for i in parts.size():
		secs += seconds(voice, parts[i]) + (GAP if _breath(parts, i) else 0.0)
	return secs


static func _breath(parts: Array, i: int) -> bool:
	return i < parts.size() - 1 and not str(parts[i]).ends_with(",")


static var _hush: AudioStreamWAV

static func _silence() -> AudioStreamWAV:
	if _hush == null:
		_hush = AudioStreamWAV.new()
		_hush.format = AudioStreamWAV.FORMAT_16_BITS
		_hush.mix_rate = 22050
		var d := PackedByteArray()
		d.resize(int(GAP * 22050) * 2)
		_hush.data = d
	return _hush


## Every text a voice has.
func texts(voice: String) -> Array:
	return _clips.get(voice, {}).keys()
