class_name Saves
## Where a career is kept. In somebody else's company it is kept with them: what is read here came from
## their computer, and what is written goes back to it.
##
## A file is never written over. The new one is written beside it, read back, and only then takes its place; the one
## before stays as "<file>.old". So whatever happens, one good copy is there, and `open` finds it. The writing is
## done on another thread, the newest text of each file only.

const HOME := "user://"
## What this game writes. Add 1, and a step to `migrate`, when an older save needs changing before it can be read, and also
## when an older game could not make sense of a new one. A key that is only added needs neither: readers do without.
## Beside it a save says in `by` which version of the game wrote it, to be told to the player and to whoever looks into it.
const VERSION := 4

static var away: Variant = null           # {file name: text} while in another's company, else null
static var sent := Callable()             # tells them: (file name, text)
static var ours := Callable()             # while others are in our company: (file name, text), false when it is not ours to write
static var folder := HOME                 # a test puts its own here
static var fell := {}                     # files that were damaged, and came from the copy before
static var cost := 0.0                    # milliseconds the last save took of a frame

static var _seen := {}                    # files that have been looked at: whether a newer game wrote them
static var _lock := Mutex.new()
# These are shared with the writing thread.
static var _queue := {}                   # file: text, still to be written
static var _torn := {}                    # files that cannot be read as they are
static var _busy := false
static var _trouble := ""
# A thread of its own: in the pool a save was seen to wait for ever behind the building of the city.
static var _thread: Thread


# ---------------------------------------------------------------- who may write

## Whether careers are saved at all. In a test only when it says so, and then to memory or to a folder of its own.
static func on() -> bool:
	return not _tested() or folder != HOME or GameState.args.has("saves")


## The last word on it: no test writes where a player's careers are, whatever it asks for.
static func _disk() -> bool:
	return not _tested() or folder != HOME


## A play-through turns `automated` off for a while, to be treated as a person. It is still a test.
static func _tested() -> bool:
	return GameState.automated or ["test", "auto", "smoke", "shot", "gear"].any(func(k: String) -> bool: return GameState.args.has(k))


static func at(path: String) -> String:
	return folder.path_join(path.get_file())


# ---------------------------------------------------------------- reading

## The career in any of its copies.
static func there(path: String) -> bool:
	return [path, path + ".new", path + ".old"].any(FileAccess.file_exists)


static func has(path: String) -> bool:
	if away is Dictionary:
		return away.has(path.get_file())
	finish()
	return there(at(path))


## The text as it is, damaged or not. `open` is the one to use for a career.
static func read(path: String) -> String:
	if away is Dictionary:
		return str(away.get(path.get_file(), ""))
	finish()
	return FileAccess.get_file_as_string(at(path)) if FileAccess.file_exists(at(path)) else ""


## What was saved, brought up to date, or {} when there is nothing that can be read. `here` is for what stays on this
## computer in somebody else's company too.
static func open(path: String, here := false) -> Dictionary:
	if away is Dictionary and not here:
		var got := _parse(str(away.get(path.get_file(), "")))
		return {} if int(got.get("v", 1)) > VERSION else migrate(got)
	finish()
	var p := at(path)
	_seen[p] = false
	for q: String in [p, p + ".new", p + ".old"]:
		if not FileAccess.file_exists(q):
			continue
		var d := _parse(FileAccess.get_file_as_string(q))
		if d.is_empty():
			if q == p:
				_torn[p] = true
			continue
		if int(d.get("v", 1)) > VERSION:
			_seen[p] = true
			return {}
		if q != p:
			fell[p] = true
		return migrate(d)
	return {}


## A newer version of the game wrote it: it is not read, and nothing is written over it.
static func newer(path: String, here := false) -> bool:
	if away is Dictionary and not here:
		return int(_parse(str(away.get(path.get_file(), ""))).get("v", 1)) > VERSION
	var p := at(path)
	if not _seen.has(p):
		open(path, true)
	return _seen[p]


## The version of the game that wrote a career, or "" when it does not say.
static func writer(path: String) -> String:
	return str(_parse(read(path)).get("by", "")).left(40)


## There is a career, and no copy of it can be read.
static func lost(path: String) -> bool:
	return not away is Dictionary and has(path) and not newer(path) and open(path).is_empty()


static func _parse(text: String) -> Dictionary:
	var j := JSON.new()
	return j.data if j.parse(text) == OK and j.data is Dictionary else {}


## Takes an older save forward, one version at a time.
static func migrate(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return d
	var steps: Array[Callable] = [_from_1, _from_2, _from_3]
	for v in range(maxi(1, int(d.get("v", 1))), VERSION):
		steps[v - 1].call(d)
	d.v = VERSION
	return d


## Before the version was written down. What came after was only added, and whoever reads it does without; but an
## order did not always say whether it was a rush.
static func _from_1(d: Dictionary) -> void:
	var s: Variant = d.get("shop")
	if s is Dictionary and s.get("orders") is Array:
		for o: Variant in s.orders:
			if o is Dictionary and not o.has("rush"):
				o.rush = false


## When there was one map only. A career says now which one it stands in; what it left on others is in its `maps`.
static func _from_2(d: Dictionary) -> void:
	if d.has("shop") and not d.has("map"):
		d.map = str(d.get("city", Maps.FIRST)).get_slice(" ", 0)


## The first pre-release. The rooms of a building with a job in it are written shorter now; whoever reads them takes both.
static func _from_3(_d: Dictionary) -> void:
	pass


# ---------------------------------------------------------------- writing

static func save(path: String, d: Dictionary, here := false) -> void:
	d.v = VERSION
	d.by = str(ProjectSettings.get_setting("application/config/version"))
	write(path, JSON.stringify(d), here)


static func write(path: String, text: String, here := false) -> void:
	if away is Dictionary and not here:
		away[path.get_file()] = text
		if sent.is_valid():
			sent.call(path.get_file(), text)
		return
	if not here and ours.is_valid() and not ours.call(path.get_file(), text):
		return
	if not _disk() or newer(path, true):
		return
	_lock.lock()
	_queue[at(path)] = text
	var start := not _busy
	_busy = true
	_lock.unlock()
	if start:
		finish()                    # the last one has nothing left to do
		_thread = Thread.new()
		_thread.start(_write_all, Thread.PRIORITY_LOW)


## Waits until everything is on the disk.
static func finish() -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null


## Why the last save did not work, once, or nothing.
static func trouble() -> String:
	_lock.lock()
	var t := _trouble
	_trouble = ""
	_lock.unlock()
	return t


static func _write_all() -> void:
	while true:
		_lock.lock()
		if _queue.is_empty():
			_busy = false
			_lock.unlock()
			return
		var p: String = _queue.keys()[0]
		var text: String = _queue[p]
		_queue.erase(p)
		var torn: bool = _torn.has(p)
		_lock.unlock()
		var why := _put(p, text, torn)
		_lock.lock()
		if why != "":
			_trouble = why
		else:
			_torn.erase(p)
		_lock.unlock()


## Beside the old one first, and in its place once it has been read back whole.
static func _put(p: String, text: String, torn: bool) -> String:
	if _parse(text).is_empty():
		return "Something went wrong while saving. Your last save is still safe."
	var f := FileAccess.open(p + ".new", FileAccess.WRITE)
	if f == null:
		return "Couldn't save. The game isn't allowed to write to its save folder."
	f.store_string(text)
	f.flush()
	f.close()
	if FileAccess.get_file_as_string(p + ".new") != text:
		return "Couldn't save. Is the disk full? Your last save is still safe."
	if FileAccess.file_exists(p):
		# A damaged one must not push out the good one before it. It is put aside: somebody may want to mend it.
		DirAccess.rename_absolute(p, p + (".damaged" if torn else ".old"))
	if DirAccess.rename_absolute(p + ".new", p) != OK:
		return "Couldn't save. Another program may be using the save file."
	return ""
