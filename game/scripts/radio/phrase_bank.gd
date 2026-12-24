class_name PhraseBank
extends RefCounted
## The recorded phrases of the dispatcher: which there are, how long each is, and its sound. Every clip is
## an Ogg file whose first 4 kB are the same as every other's, so a bank keeps those once, at its front.
## Made by tools/voice/build.mjs.

const DIR := "res://sounds/dispatch"

var phrases: Dictionary = {}
var places := false                 # there are recordings of this map's streets
var _files := {}                    # bank -> the open file
var _heads := {}                    # bank -> what every clip in it begins with
var _clips := {}                    # voice -> text -> [bank, from, size, seconds]


## Opens the phrases that every map shares, and the street names of this one. A map without any has "" for a voice: then
## the dispatcher leaves the places out.
func open(voice: String) -> bool:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join("phrases.json")))
	if not d is Dictionary:
		push_warning("The dispatcher has no phrases.")
		return false
	phrases = d
	places = voice != ""
	return _bank("general") and (voice == "" or _bank(voice))


func _bank(id: String) -> bool:
	var at := DIR.path_join(id)
	if not FileAccess.file_exists(at + ".bank") or not FileAccess.file_exists(at + ".json"):
		push_warning("No voice recordings: " + id)
		return false
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(at + ".json"))
	var f := FileAccess.open(at + ".bank", FileAccess.READ)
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


## Every text a voice has.
func texts(voice: String) -> Array:
	return _clips.get(voice, {}).keys()
