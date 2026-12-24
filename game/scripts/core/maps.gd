class_name Maps
extends RefCounted
## The maps the game can open. A map is a folder with a map.json (its name, rules and size) and the
## files the world builder wrote beside it; adding a map means adding a folder. See docs/maps.md.

const FORMAT := 1


## Where map folders may be: beside the project while developing, beside the program when installed
## (inside the app on a Mac), and in the player's own folder for maps added later.
static func roots() -> PackedStringArray:
	var here := OS.get_executable_path().get_base_dir()
	return [ProjectSettings.globalize_path("res://maps"), here.path_join("maps"), here.path_join("../Resources/maps").simplify_path(), ProjectSettings.globalize_path("user://maps")]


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


## By its id, hidden or not. An id that is not there gives a map to play on.
static func find(id: String) -> Dictionary:
	for m in all(true):
		if m.id == id:
			return m
	var list := all()
	return list[0] if not list.is_empty() else {}
