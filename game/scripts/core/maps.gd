class_name Maps
extends RefCounted
## The maps the game can open. A map is a folder with a map.json (its name, rules and size) and the
## files the world builder wrote beside it; adding a map means adding a folder. See docs/maps.md.

const FORMAT := 1
const FILES := ["world.json", "regions.bin", "prefabs.bin", "far.bin", "chunks"]     # what no map can do without
const FIRST := "merrimack"          # where a new player starts, and where every career was before there were more maps

## Who is on the radio and on the dispatch floor's screens, and where each works out of. The first word says what it is; police
## units patrol. A map with units of its own lists all of them. See docs/maps.md.
const UNITS := {
	"Unit 12": "", "Unit 14": "", "Unit 17": "", "Unit 21": "", "Unit 23": "", "Unit 31": "",
	"Engine 1": "headquarters", "Engine 2": "station_2", "Engine 4": "station_4", "Engine 6": "station_3", "Ladder 2": "headquarters", "Ladder 3": "station_3",
	"Signal 1": "signals", "Signal 2": "signals", "Line 5": "power", "Line 7": "power",
	"Water 1": "water", "Water 2": "water", "Road 1": "dpw", "Road 2": "dpw", "Paving 1": "paving", "Sanitation 1": "dpw", "Sanitation 2": "dpw",
	"Radio 1": "headquarters", "Cell 1": "cell", "Cell 2": "cell", "Tow 1": "tow", "Tow 2": "tow", "Sweeper 1": "dpw", "Sweeper 2": "dpw", "Parking 1": "dpw", "Parking 2": "dpw", "Safety 1": "life", "Safety 2": "life", "Medic 1": "station_4", "Medic 2": "hospital",
}
const YOURS := {"Engine": "Engine 4", "Medic": "Medic 1", "Signal": "Signal 1"}    # those a player goes out as

static var playing := FIRST          # the id of the one that is played: GameState.map_id, which is saved with the settings
static var also := []                # folders of maps that a test has made
static var home := "user://maps"     # the player's own, where MapPacks puts what they add. A test has another
static var _open := {}               # what it says about itself
static var _of := ""                 # and whose that is


## `--maps=<folder>`: one more place to look, for the tests.
static func _asked() -> Array:
	return Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return a.begins_with("--maps=")).map(func(a: String) -> String: return a.trim_prefix("--maps=")) + also


## Where map folders may be: beside the project while developing, beside the program when installed
## (inside the app on a Mac), and in the player's own folder for maps added later.
static func roots() -> PackedStringArray:
	return _asked() + _with_game() + [ProjectSettings.globalize_path(home)]


static func _with_game() -> Array:
	var here := OS.get_executable_path().get_base_dir()
	return [ProjectSettings.globalize_path("res://maps"), here.path_join("maps"), here.path_join("../Resources/maps").simplify_path()]


## Whether a map that can be played was installed with the game itself.
static func comes_with_game(id: String) -> bool:
	return _with_game().any(func(root: String) -> bool: return why_shut(_look(root.path_join(id))) == "")


## The maps a player may choose from. One that is made for another version of the game, or not all there, is left out: see
## `shut`. So is one that is only there to test the tools with and says `playable: false`, unless `hidden` asks for it as well.
static func all(hidden := false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for root in roots():
		if not DirAccess.dir_exists_absolute(root):
			continue
		for d in DirAccess.get_directories_at(root):
			var info := read(root.path_join(d))
			if not info.is_empty() and (hidden or info.get("playable", true)) and why_shut(info) == "" and not out.any(func(m: Dictionary) -> bool: return m.id == info.id):
				out.append(info)
	return out


## The maps that are here and cannot be played: [name, why, id].
static func shut() -> Array:
	var out := []
	var good := all().map(func(m: Dictionary) -> String: return m.id)
	for root in roots():
		for d in (DirAccess.get_directories_at(root) if DirAccess.dir_exists_absolute(root) else PackedStringArray()):
			var info := _look(root.path_join(d))
			if info.is_empty() or info.get("playable", true) == false or str(info.id) in good:
				continue
			var why := why_shut(info)
			if why != "" and not out.any(func(q: Array) -> bool: return q[2] == str(info.id)):
				out.append([str(info.name), why, str(info.id)])
	return out


## Why a map cannot be played, for the player to read, or "".
static func why_shut(info: Dictionary) -> String:
	if info.has("torn"):
		return "is damaged. Install it again to play there"
	if other_version(info) != "":
		return other_version(info)
	if FILES.any(func(f: String) -> bool: return not FileAccess.file_exists(info.dir.path_join(f)) and not DirAccess.dir_exists_absolute(info.dir.path_join(f))):
		return "is missing some of its files. Install it again to play there"
	return ""


static func other_version(info: Dictionary) -> String:
	var made := int(info.get("format", 0))
	return "" if made == FORMAT else ("needs a newer version of the game" if made > FORMAT else "was made for an older version of the game")


## "Merrimack Valley, New England", and whether it is still being worked on.
static func titled(info: Dictionary) -> String:
	var name_ := ", ".join([str(info.get("name", "")), str(info.get("region", ""))].filter(func(t: String) -> bool: return t != ""))
	return name_ + (" (early look)" if info.get("early", false) else "")


## What a map is called, also one that cannot be opened now; "another city" when nobody knows.
static func name_of(id: String) -> String:
	for m in all():
		if m.id == id:
			return m.name
	for q: Array in shut():
		if q[2] == id:
			return q[0]
	for m: Dictionary in MapPacks.known():
		if m.id == id:
			return m.name
	return "another city"


## Whether it can be played here now.
static func has(id: String) -> bool:
	return all().any(func(m: Dictionary) -> bool: return m.id == id)


static func read(dir: String) -> Dictionary:
	var info := _look(dir)
	return info if int(info.get("format", 0)) == FORMAT else {}


## What a folder says of itself, whatever version wrote it, or {}.
static func _look(dir: String) -> Dictionary:
	var f := dir.path_join("map.json")
	if not FileAccess.file_exists(f):
		return {}
	var j := JSON.new()
	var info: Dictionary = j.data if j.parse(FileAccess.get_file_as_string(f)) == OK and j.data is Dictionary else {"torn": true}
	info.dir = dir
	info.get_or_add("id", dir.get_file())
	info.get_or_add("name", info.id)
	return info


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


## The colors and words an agency has on its vehicles and clothes, or `plain`.
## bus: [body, skirt, stripe]; police: [stripe, line, letters]; ambulance: [band, line]; engine: the paint;
## police_clothes, fire_clothes and medic_clothes: [top, bottom]; medical: the words on an ambulance; fleet: the buses' numbers.
static func livery(what: String, plain: Variant) -> Variant:
	return here().get("livery", {}).get(what, plain)


static func units() -> Dictionary:
	return here().get("units", UNITS)


## The unit a player goes out as: an "Engine", a "Medic" or a "Signal".
static func yours(kind: String) -> String:
	return str(here().get("yours", YOURS).get(kind, YOURS[kind]))


## The building that has a part in the game ("dpw", "headquarters"): it has that name for an id, unless the map gives the part
## to another.
static func at(part: String) -> String:
	return str(here().get("bases", {}).get(part, part))


## The building a unit works out of.
static func home_of(unit: String) -> String:
	return at(str(units().get(unit, "headquarters")))


## The number at the end of a name: "4" of "Fire Station 4".
static func number(name_: String, plain := "") -> String:
	var n := name_.get_slice(" ", name_.get_slice_count(" ") - 1)
	return n if n.is_valid_int() else plain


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
	# That one is not here, or not all of it: the first map if it is, or else any.
	var list := all()
	for m in list:
		if m.id == FIRST:
			return m
	return list[0] if not list.is_empty() else {}
