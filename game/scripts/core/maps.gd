class_name Maps
extends RefCounted
## The maps the game can open. A map is a folder with a map.json (its name, rules and size) and the
## files the world builder wrote beside it; adding a map means adding a folder. See docs/maps.md.

const FORMAT := 1
const FIRST := "merrimack"          # where a new player starts, and where every career was before there were more maps

static var playing := FIRST          # the id of the one that is played: GameState.map_id, which is saved with the settings
static var _open := {}               # what it says about itself
static var _of := ""                 # and whose that is


## `--maps=<folder>`: one more place to look, for the tests.
static func _asked() -> Array:
	return Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a.begins_with("--maps=")).map(func(a: String) -> String: return a.trim_prefix("--maps="))


## Where map folders may be: beside the project while developing, beside the program when installed
## (inside the app on a Mac), and in the player's own folder for maps added later.
static func roots() -> PackedStringArray:
	var here := OS.get_executable_path().get_base_dir()
	return _asked() + [ProjectSettings.globalize_path("res://maps"), here.path_join("maps"), here.path_join("../Resources/maps").simplify_path(), ProjectSettings.globalize_path("user://maps")]


## The maps a player may choose from. One that is only there to test the tools with says `playable: false`, and is left
## out unless `hidden` asks for it as well.
static func all(hidden := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for root in roots():
		if not DirAccess.dir_exists_absolute(root):
			continue
		for d in DirAccess.get_directories_at(root):
			var info := read(root.path_join(d))
			if not info.is_empty() and (hidden or info.get("playable", true)) and not out.any(func(m: Dictionary) -> bool: return m.id == info.id):
				out.append(info)
	return out


static func read(dir: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(dir.path_join("map.json")) if FileAccess.file_exists(dir.path_join("map.json")) else ""
	var info: Variant = JSON.parse_string(text) if text != "" else null
	if info is Dictionary and int(info.get("format", 0)) == FORMAT:
		info.dir = dir
		return info
	return {}


## The map that is played, with what it says about itself: its names, trades, weather and colors. See docs/maps.md.
static func here() -> Dictionary:
	if _of != playing:
		_of = playing
		_open = find(playing)
	return _open


static func city() -> String:
	return str(here().get("city", here().get("name", "the city")))


## Who does something here: a trade's company goes by the trade's id. `plain` is for a map that has no name for it.
static func agency(what: String, plain: String) -> String:
	return str(here().get("agency", {}).get(what, plain))


## The first word of a company's name in capitals, as it is on the side of a truck.
static func short(what: String, plain: String) -> String:
	return agency(what, plain).get_slice(" ", 0).to_upper()


## A street of the city, for the signs in the sign shops.
static func street(i: int) -> String:
	var l: Array = here().get("streets", [])
	return str(l[i % l.size()]) if not l.is_empty() else "Main St"


## Whether this map has a trade. A map that says nothing about it has all of them.
static func offers(trade: String) -> bool:
	var l: Array = here().get("trades", [])
	return l.is_empty() or trade in l


## By its id, hidden or not. An id that is not there gives a map to play on.
static func find(id: String) -> Dictionary:
	for m in all(true):
		if m.id == id:
			return m
	var list := all()
	return list[0] if not list.is_empty() else {}
