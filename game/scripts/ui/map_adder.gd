class_name MapAdder
extends Node
## The part of the front page about maps that are a download of their own: which are not installed, where to get them, and
## the way to add one. A pack that is dropped on the window is taken too. The unpacking runs on a thread of its own, and goes
## on whatever page is open.

signal changed                       # the front page has something else to say

const FAR := 0.25                    # seconds between two looks at how far it is

var w: Windows
var busy := ""                       # the name of the map that is being unpacked
var news := ""                       # what came of the last one
var _well := true
var _thread: Thread
var _far := 0.0
var _go := true
var _lock := Mutex.new()
var _said: Label
var _t := 0.0


func _init(windows: Windows) -> void:
	w = windows


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().files_dropped.connect(func(files: PackedStringArray) -> void:
		for f in files:
			if f.get_extension().to_lower() == MapPacks.ENDING:
				take(f)
				return)


func _exit_tree() -> void:
	_finish(false)


## Leaves off, or waits until it is through.
func _finish(whole: bool) -> void:
	if _thread == null:
		return
	_lock.lock()
	_go = whole
	_lock.unlock()
	_thread.wait_to_finish()
	_thread = null


## Starts on a pack.
func take(path: String) -> void:
	if busy != "":
		return
	var info := MapPacks.look(path)
	if info.why != "":
		_tell(info.why, false)
		return
	busy = info.name
	news = ""
	_far = 0.0
	_go = true
	_thread = Thread.new()
	_thread.start(_work.bind(path))
	changed.emit()


func _work(path: String) -> void:
	var why := MapPacks.install(path, _hear)
	_through.call_deferred(why)


func _hear(far: float) -> bool:
	_lock.lock()
	_far = far
	var on := _go
	_lock.unlock()
	return on


func _through(why: String) -> void:
	if _thread == null:
		return
	_finish(true)
	var name_ := busy
	busy = ""
	_tell(why if why != "" else "%s is installed. Choose it under Where to play. You can delete the download." % name_, why == "")


func _tell(what: String, well: bool) -> void:
	news = what
	_well = well
	if w.game.started:
		GameState.toast.emit(what.replace("Choose it under Where to play.", "You'll find it in the main menu."), "good" if well else "warn")
	changed.emit()


func _process(delta: float) -> void:
	_t += delta
	if busy == "" or _t < FAR or not is_instance_valid(_said):
		return
	_t = 0.0
	_said.text = _line()


func _line() -> String:
	_lock.lock()
	var far := _far
	_lock.unlock()
	return "Adding %s: %d%%. You can play in the meantime." % [busy, int(far * 100.0)]


## Opens the system's own window for choosing a file.
func choose() -> void:
	var d := FileDialog.new()
	d.use_native_dialog = true
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	d.title = "Add a map"
	d.filters = PackedStringArray(["*.%s;Maps" % MapPacks.ENDING])
	d.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
	d.file_selected.connect(take)
	d.visibility_changed.connect(func() -> void:
		if not d.visible:
			d.queue_free())
	add_child(d)
	d.popup_centered_ratio(0.6)


## Writes it on the page.
func show_on(v: VBoxContainer) -> void:
	if busy != "":
		_said = w._words(_line(), 18, UI.ACCENT)
		v.add_child(_said)
		return
	if news != "":
		v.add_child(w._words(news, 18, UI.GREEN if _well else UI.AMBER))
	var here := MapPacks.waiting()
	for info: Dictionary in here:
		var b := w._button("Add " + Maps.titled(info), take.bind(str(info.path)), false, "map")
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(b)
	var ids := here.map(func(m: Dictionary) -> String: return m.id)
	var lacking := MapPacks.lacking().filter(func(m: Dictionary) -> bool: return m.id not in ids)
	if lacking.is_empty():
		return
	v.add_child(w._words("Not installed: %s. %s a separate download. Get the file for it, which ends in .%s, and then choose Add a map." % [
		" and ".join(lacking.map(func(m: Dictionary) -> String: return Maps.titled(m))), "It's" if lacking.size() == 1 else "Each is", MapPacks.ENDING], 18, UI.MUTED))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	v.add_child(row)
	row.add_child(w._button("Open the download page", func() -> void: OS.shell_open(MapPacks.WHERE)))
	row.add_child(w._button("Add a map", choose))
