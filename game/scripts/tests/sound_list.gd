class_name SoundList
extends RefCounted
## Every sound that is made in code, found in the code itself: all static functions that give an AudioStreamWAV, with every
## word they know. So a new one is in the tests without anybody having to think of it.

## Numbers a sound is made with, where they are no plain list of words in its function.
const NUMBERS := {"horn": "Sounds\\.horn\\(([0-9.]+)\\)", "discharge": "\"bright\": ([0-9.]+)"}


static func scripts(at := "res://scripts") -> PackedStringArray:
	var out := PackedStringArray()
	for d in DirAccess.get_directories_at(at):
		if d != "tests":
			out.append_array(scripts(at.path_join(d)))
	for f in DirAccess.get_files_at(at):
		if f.ends_with(".gd"):
			out.append(at.path_join(f))
	return out


## [[what makes it, the sound], ...]
static func all() -> Array:
	var out := []
	var every := ""
	var files := scripts()
	for f in files:
		var code := FileAccess.get_file_as_string(f)
		if code.contains("Sounds.horn(") or code.contains("\"bright\""):
			every += code
	for f in files:
		var code := FileAccess.get_file_as_string(f)
		if not code.contains("-> AudioStreamWAV"):
			continue
		var script: GDScript = load(f)
		for m: Dictionary in script.get_script_method_list():
			if not m.flags & METHOD_FLAG_STATIC or m["return"].class_name != &"AudioStreamWAV":
				continue
			# Those that take samples or a function are the tools the others are made with, and a silence has no level.
			if m.args.any(func(a: Dictionary) -> bool: return a.type not in [TYPE_STRING, TYPE_BOOL, TYPE_INT, TYPE_FLOAT]) or m.name in ["_of", "_make", "_silence"]:
				continue
			var from := code.find("static func %s(" % m.name)
			var to := code.find("\nstatic func ", from + 5)
			var body := code.substr(from, to - from if to > 0 else -1)
			if m.name == "get_tone":
				body = code.substr(code.find("static func _make("))
			elif m.name == "sounded":
				body = code.substr(code.find("static func tone("), 1500)
			var calls := [[]]
			for i: int in m.args.size():
				var a: Dictionary = m.args[i]
				var ways := []
				match a.type:
					# One word it doesn't know, for what it gives then.
					TYPE_STRING: ways = _words(body) + ([] if m.name in ["get_tone", "sounded"] or body.contains("}[") else ["any"])
					TYPE_BOOL: ways = [true] if m.name == "get_tone" else [false, true]
					TYPE_INT: ways = [0, 1, 2]
					TYPE_FLOAT: ways = _numbers(every, NUMBERS.get(m.name, ""))
				var more := []
				for c: Array in calls:
					for w: Variant in ways:
						more.append(c + [w])
				calls = more
			var short := f.get_file().get_basename()
			for c: Array in calls:
				out.append(["%s.%s(%s)" % [short, m.name, ", ".join(c.map(func(v: Variant) -> String: return str(v)))], script.callv(m.name, c)])
	return out


static func _words(body: String) -> Array:
	var out := []
	var r := RegEx.create_from_string("(?m)^\\s*((?:\"\\w+\"(?:, )?)+):|\\{(\"\\w+\": [^{}]*)\\}\\[\\w+\\]|[!=]= \"(\\w+)\"")
	var w := RegEx.create_from_string("\"(\\w+)\"")
	for m in r.search_all(body):
		if m.get_string(3) != "":
			out.append(m.get_string(3))
		for q in w.search_all(m.get_string(1) + m.get_string(2)):
			if not q.get_string(1) in out:
				out.append(q.get_string(1))
	return out


static func _numbers(code: String, how: String) -> Array:
	var out := [0.0] if how.contains("bright") else []
	for m in RegEx.create_from_string(how).search_all(code):
		var v := m.get_string(1).to_float()
		if not v in out:
			out.append(v)
	return out
