class_name MapPacks
extends RefCounted
## Maps that are a download of their own. Each is one file, "<name>.citymap", made by tools/pack_map.mjs: a zip with the map's
## folder in it. It is unpacked once into the player's own maps folder, and from then on it is a map like any other. So it
## loads as fast, the installed game is never written to, and nothing in a pack but a map's own data can get in.

const ENDING := "citymap"
const KINDS := ["json", "bin", "png"]                 # what a map is made of. Anything else has no business in a pack
const WHERE := "https://github.com/Mica-Technologies/CityWorksSimulator/releases"
const LIST := "res://data/maps.json"                  # written by tools/world/settings.mjs --list

static var also_known := []          # more of them, for a test


## Every map that is a download of its own, whether it is here or not: [{id, name, region, about}].
static func known() -> Array:
	var l: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	return (l if l is Array else []) + also_known


## Those that cannot be played here now.
static func lacking() -> Array:
	var here := Maps.all().map(func(m: Dictionary) -> String: return m.id)
	return known().filter(func(m: Dictionary) -> bool: return m.id not in here)


## Packs that lie where the player may have put them, and whose map is not here yet: what `look` says of each, with its `path`.
static func waiting() -> Array:
	var here := Maps.all().map(func(m: Dictionary) -> String: return m.id)
	var out := []
	for dir in _places():
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in DirAccess.get_files_at(dir):
			if f.get_extension().to_lower() != ENDING:
				continue
			var info := look(dir.path_join(f))
			if info.why != "" or info.id in here or out.any(func(q: Dictionary) -> bool: return q.id == info.id):
				continue
			info.path = dir.path_join(f)
			out.append(info)
	return out


## The maps folders, and beside the program: on a Mac beside the app, and beside the file of an AppImage, not inside it.
static func _places() -> PackedStringArray:
	var here := OS.get_executable_path().get_base_dir()
	var out := Maps.roots()
	out.append(here)
	if ".app/Contents/" in here + "/":
		out.append(here.get_slice(".app/Contents", 0).get_base_dir())
	if OS.get_environment("APPIMAGE") != "":
		out.append(OS.get_environment("APPIMAGE").get_base_dir())
	return out


## What a pack says of itself, without unpacking it. `why` is what keeps it from being installed, for the player to read, or "".
static func look(path: String) -> Dictionary:
	var zip := ZIPReader.new()
	if not FileAccess.file_exists(path) or zip.open(path) != OK:
		return {"why": "%s isn't a map, or the download didn't finish. Download it again." % path.get_file()}
	var files := zip.get_files()
	var id := files[0].get_slice("/", 0) if not files.is_empty() else ""
	var j := JSON.new()
	if RegEx.create_from_string("^[a-z0-9_]{1,40}$").search(id) == null or not zip.file_exists(id + "/map.json") or j.parse(zip.read_file(id + "/map.json").get_string_from_utf8()) != OK or not j.data is Dictionary or str(j.data.get("id", "")) != id:
		zip.close()
		return {"why": "There's no map in %s." % path.get_file()}
	zip.close()
	var info: Dictionary = j.data
	info.name = str(info.get("name", id))
	info.why = ""
	info.files = files
	if Maps.other_version(info) != "":
		info.why = "%s %s." % [info.name, Maps.other_version(info)]
	elif not Array(files).all(_fits.bind(id)):
		info.why = "%s holds more than a map, so it wasn't installed. Get it from the page the game came from." % path.get_file()
	elif Maps.FILES.any(func(f: String) -> bool: return not Array(files).any(func(q: String) -> bool: return q == id + "/" + f or q.begins_with(id + "/" + f + "/"))):
		info.why = "%s is missing some of its files. Download it again." % info.name
	return info


## Whether a name in a pack stays inside the map's folder, and is of a kind that a map has.
static func _fits(name_: String, id: String) -> bool:
	if name_.ends_with("/"):
		return name_.begins_with(id + "/") and _plain(name_.trim_suffix("/"))
	return name_.begins_with(id + "/") and _plain(name_) and name_.get_extension() in KINDS


static func _plain(name_: String) -> bool:
	return Array(name_.split("/")).all(func(p: String) -> bool: return p.is_valid_filename() and not p.begins_with("."))


## Unpacks one into the player's maps folder. Safe on another thread. `said` hears how far it is, from 0 to 1, and answers whether to go
## on. Returns why it could not be done, for the player to read, or "". Until the last file is there it is no map yet,
## and the one that was there before stays.
static func install(path: String, said: Callable) -> String:
	var info := look(path)
	if info.why != "":
		return info.why
	var id: String = info.id
	var home := ProjectSettings.globalize_path(Maps.home)
	var to := home.path_join(id)
	if Maps.comes_with_game(id):
		return "%s already comes with the game." % info.name
	if Maps.playing == id and DirAccess.dir_exists_absolute(to):
		return "You're in %s now. Choose another map first, and then add this one again." % info.name
	if DirAccess.make_dir_recursive_absolute(home) != OK:
		return "The game can't write to its maps folder: %s" % home
	_clear(home)
	var part := home.path_join(".new-" + id)
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return "%s can't be read. Download it again." % path.get_file()
	var files: PackedStringArray = info.files
	var why := ""
	for i in files.size() + 1:
		# What says that this is a map comes last.
		var f: String = files[i] if i < files.size() else id + "/map.json"
		if f.ends_with("/") or i < files.size() and f == id + "/map.json":
			continue
		if not said.call(float(i) / files.size()):
			why = "stopped"
			break
		var data := zip.read_file(f)
		if data.is_empty():
			why = "Part of %s is damaged. Download it again." % path.get_file()
			break
		var at := part.path_join(f.trim_prefix(id + "/"))
		DirAccess.make_dir_recursive_absolute(at.get_base_dir())
		var w := FileAccess.open(at, FileAccess.WRITE)
		if w == null or not w.store_buffer(data):
			why = "%s couldn't be written. Is there enough room on the disk? It takes about twice the size of the download." % info.name
			break
		w.close()
		if w.get_error() != OK:
			why = "%s couldn't be written. Is there enough room on the disk? It takes about twice the size of the download." % info.name
			break
	zip.close()
	if why == "" and DirAccess.dir_exists_absolute(to) and DirAccess.rename_absolute(to, home.path_join(".old-" + id)) != OK:
		why = "The %s that is here already couldn't be replaced. Close other copies of the game, and try again." % info.name
	if why == "" and DirAccess.rename_absolute(part, to) != OK:
		DirAccess.rename_absolute(home.path_join(".old-" + id), to)
		why = "%s couldn't be put into the maps folder: %s" % [info.name, home]
	_clear(home)
	return why


## Takes away what an installation that was cut short has left, and the map that a newer one has replaced.
static func _clear(home: String) -> void:
	var d := DirAccess.open(home)
	if d == null:
		return
	d.include_hidden = true
	for name_ in d.get_directories():
		if not name_.begins_with(".old-") and not name_.begins_with(".new-"):
			continue
		# The game was stopped between the two names: the old one is the only one there is.
		var id := name_.substr(5)
		if name_.begins_with(".old-") and not d.dir_exists(id) and d.file_exists(name_.path_join("map.json")):
			d.rename(name_, id)
		else:
			_remove(home.path_join(name_))


static func _remove(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.include_hidden = true
	for sub in d.get_directories():
		if d.is_link(sub):
			d.remove(sub)
		else:
			_remove(dir.path_join(sub))
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(dir)
