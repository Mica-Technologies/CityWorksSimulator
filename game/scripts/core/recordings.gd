class_name Recordings
extends RefCounted
## The sounds that were recorded rather than made in code. tools/sounds/build.mjs has cut them, brought them to the level of
## their tier and joined the ends of those that go on. Where each is from is in data/recordings.json, and on the Credits page.

const FILE := "res://data/recordings.json"
static var _c := {}
static var _lock := Mutex.new()       # TrashSounds.warm asks from a thread of its own


static func _of(key: String, loop := false) -> AudioStreamWAV:
	_lock.lock()
	var s: AudioStreamWAV = _c.get(key)
	if s == null:
		s = load("res://sounds/real/%s.wav" % key)
		s.resource_name = key
		if loop:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = s.data.size() / 2
		_c[key] = s
	_lock.unlock()
	return s


static func table() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))


## Whom to thank: [[who, [what, ...]], ...] in the order of their names.
static func thanks() -> Array:
	var by := {}
	for q: Dictionary in table().from.values():
		by.get_or_add(q.by, []).append(q)
	var who := by.keys()
	who.sort_custom(func(a: String, b: String) -> bool: return a.naturalnocasecmp_to(b) < 0)
	return who.map(func(k: String) -> Array: return [k, by[k]])
