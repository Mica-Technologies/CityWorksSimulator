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


static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for root in roots():
		if not DirAccess.dir_exists_absolute(root):
			continue
		for d in DirAccess.get_directories_at(root):
			var info := read(root.path_join(d))
			if not info.is_empty() and not out.any(func(m: Dictionary) -> bool: return m.id == info.id):
				out.append(info)
	return out


static func read(dir: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(dir.path_join("map.json")) if FileAccess.file_exists(dir.path_join("map.json")) else ""
	var info: Variant = JSON.parse_string(text) if text != "" else null
	if info is Dictionary and int(info.get("format", 0)) == FORMAT:
		info.dir = dir
		return info
	return {}


static func find(id: String) -> Dictionary:
	var list := all()
	for m in list:
		if m.id == id:
			return m
	return list[0] if not list.is_empty() else {}
