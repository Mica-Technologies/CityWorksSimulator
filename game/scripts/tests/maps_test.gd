extends Node
## More than one map, with no screen: the names, trades and colors come from the map, and a career that goes to another
## map and back has lost nothing. The other map is a small town made for this: tools/world/maps/testflat.mjs.
##   node tools/world/build.mjs testflat --out=.tmp/maps/testflat
##   godot --headless --path game res://scenes/maps_test.tscn -- --test --maps=<this folder>/.tmp/maps
## Every save here is made up, and everything it writes is in a folder of its own. `--only=files` opens no city.

const OTHER := "testflat"
const TOWN := "Tarrowby"

var bad := 0
var n := 0
var game: Game
var main: Node
var dir := ""


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	dir = OS.get_temp_dir().path_join("city_works_maps_test_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	Saves.folder = dir
	_settings()
	_turning()
	_old_save()
	_whose()
	_colors()
	_unfit()
	_nothing()
	_packs()
	if GameState.args.get("only", "") != "files":
		await _there_and_back()
	Saves.finish()
	Saves.folder = Saves.HOME
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	print("maps: %d checks, %d failed" % [n, bad])
	get_tree().quit(1 if bad else 0)


func _on(id: String) -> void:
	GameState.map_id = id


# ---------------------------------------------------------------- what a map says about itself

func _settings() -> void:
	var ids := Maps.all().map(func(m: Dictionary) -> String: return m.id)
	ok(Maps.FIRST in ids and OTHER in ids, "both maps are found: %s" % [ids])
	_on(Maps.FIRST)
	ok(Maps.city() == "Merrimack" and MedicTrade.hospital() == "Millyard General" and Maps.agency("power", "") == "Millrace Power", "the first map has its own names")
	ok(Maps.offers("snow") and Maps.here().trades.size() == 20, "and every trade")
	ok("frozen" in EngineData.causes("pipe"), "and pipes that freeze")
	ok(["Duskmere", "Quillgate", "Fernhollow"].all(func(q: String) -> bool: return Maps.here().fuel.has(q)), "and its fuel brands")
	ok(Incidents.CALLS.keys().all(Incidents.fits), "and every type of call")
	_on(OTHER)
	ok(Maps.city() == TOWN and MedicTrade.hospital() == "Tarrowby Clinic" and Maps.agency("power", "") == "Skerrin Electric" and TransferStation.title() == "Tarrowby Transfer Station", "the other map has others")
	ok(Maps.agency("cell", "Phone company") == "Phone company", "a name that a map lacks is a plain one")
	ok(not Maps.offers("snow") and not Maps.offers("metro") and Maps.offers("road"), "and fewer trades")
	ok("frozen" not in EngineData.causes("pipe") and "ladder" in EngineData.causes("pipe"), "and no pipe that froze, where there is no winter")
	ok(Incidents.fits("pothole") and Incidents.fits("crash_angle") and Incidents.fits("flash") and Incidents.fits("tow_away") and not Incidents.fits("sick") and not Incidents.fits("water_main"), "and only the calls that somebody there can answer")
	ok(Maps.here().climate.high > 100.0 and FuelStation.brand("Wicklebrook Fuel")[0] == "#6b3f1d" and FuelStation.brand("Nobody")[0] == FuelStation.PLAIN[0], "and its own weather and colors")
	ok(Maps.yours("Engine") == "Engine 71" and Maps.home_of("Engine 71") == "firehouse" and Maps.at("dpw") == "street_yard" and Maps.home_of("Road 6") == "street_yard", "and its own units and stations")
	_on(Maps.FIRST)
	ok(Maps.yours("Engine") == "Engine 4" and Maps.home_of("Engine 4") == "station_4" and Maps.home_of("Medic 1") == "station_4" and Maps.at("dpw") == "dpw", "the first map has those it always had")
	_on(OTHER)
	var was := Maps.here()
	Maps._open = {"id": OTHER, "name": "Old Town"}
	ok(Maps.offers("snow") and Maps.city() == "Old Town", "a map built before there were such settings has every trade")
	Maps._open = was


## A map that another version made, or that is not all there, is named and never opened.
func _unfit() -> void:
	_on(Maps.FIRST)
	var good := Maps.all().size()
	ok(Maps.shut().is_empty(), "every map here can be opened: %s" % [Maps.shut()])
	var made := func(id: String, text: String, files: Array) -> void:
		DirAccess.make_dir_recursive_absolute(dir.path_join("maps").path_join(id))
		for f: String in ["map.json"] + files:
			var w := FileAccess.open(dir.path_join("maps").path_join(id).path_join(f), FileAccess.WRITE)
			w.store_string(text if f == "map.json" else "x")
			w.close()
	made.call("later", '{"format": 9, "id": "later", "name": "Later Town"}', Maps.FILES)
	made.call("early", '{"format": 0, "id": "early", "name": "Early Town"}', Maps.FILES)
	made.call("half", '{"format": 1, "id": "half", "name": "Half Town", "region": "Nowhere"}', ["world.json"])
	made.call("torn", '{"format": 1, "id": "to', [])
	made.call("plain", '{"format": 1}', Maps.FILES)
	Maps.also = [dir.path_join("maps")]
	ok(Maps.all().size() == good + 1 and Maps.titled(Maps.find("plain")) == "plain", "a map that says little of itself is still a map, and the others are not offered: %s" % [Maps.all().map(func(m: Dictionary) -> String: return m.id)])
	var why := {}
	for q: Array in Maps.shut():
		why[q[0]] = q[1]
	ok(why.size() == 4 and "damaged" in why["torn"] and "newer" in why["Later Town"] and "older" in why["Early Town"] and "missing" in why["Half Town"], "each with the reason: %s" % [why])
	ok(Maps.find("later").id == Maps.FIRST and Maps.find("gone").id == Maps.FIRST, "the first map is opened in its place")
	ok(Maps.name_of("half") == "Half Town" and Maps.name_of(OTHER) == "Tarrowby Flats" and Maps.name_of("gone") == "another city", "and it can still be spoken of")
	Maps.also = []
	for id: String in ["later", "early", "half", "torn", "plain"]:
		for f in DirAccess.get_files_at(dir.path_join("maps").path_join(id)):
			DirAccess.remove_absolute(dir.path_join("maps").path_join(id).path_join(f))
		DirAccess.remove_absolute(dir.path_join("maps").path_join(id))
	DirAccess.remove_absolute(dir.path_join("maps"))


## A pack with made-up files in it: `files` is name: text.
func _pack(name_: String, files: Dictionary) -> String:
	var path := dir.path_join(name_ + ".citymap")
	var z := ZIPPacker.new()
	z.open(path)
	for f: String in files:
		z.start_file(f)
		z.write_file(files[f].to_utf8_buffer())
		z.close_file()
	z.close()
	return path


func _tiny(id: String, more := {}, format := Maps.FORMAT) -> Dictionary:
	var out := {id + "/map.json": '{"format": %d, "id": "%s", "name": "Tiny Town", "region": "Nowhere"}' % [format, id]}
	for f: String in Maps.FILES:
		out[id + "/" + (f if f != "chunks" else "chunks/0_0.bin")] = "x"
	return out.merged(more, true)


## A map that is a download of its own: the pack that tools/pack_map.mjs made goes in whole, and what is no map stays out.
func _packs() -> void:
	_on(Maps.FIRST)
	Maps.home = dir.path_join("own")
	var going := func(_far: float) -> bool: return true
	var from: String = Maps.find(OTHER).dir
	var pack := from.path_join("../../packs/%s.citymap" % OTHER).simplify_path()
	ok(FileAccess.file_exists(pack), "the pack is there. Make it: node tools/pack_map.mjs testflat 0.0.1 --from=.tmp/maps/testflat --to=.tmp/packs/testflat.citymap")
	var info := MapPacks.look(pack)
	ok(info.why == "" and info.name == "Tarrowby Flats" and info.made == "0.0.1", "a pack says what is in it: %s" % [info.why])
	var steps := []
	var why := MapPacks.install(pack, func(far: float) -> bool:
		steps.append(far)
		return true)
	var to := Maps.home.path_join(OTHER)
	ok(why == "" and steps.size() > 50 and steps[-1] <= 1.0, "it goes in: %s" % why)
	var same := 0
	var other := []
	for f: String in info.files:
		var name_ := f.trim_prefix(OTHER + "/")
		if FileAccess.get_file_as_bytes(to.path_join(name_)) == FileAccess.get_file_as_bytes(from.path_join(name_)):
			same += 1
		else:
			other.append(name_)
	ok(same == info.files.size() - 1 and other == ["map.json"], "with every file as it was built, and the version in map.json: %d, %s" % [same, other])
	ok(Maps.why_shut(Maps.read(to)) == "" and _left().is_empty(), "and nothing is left lying about: %s" % [_left()])
	ok(MapPacks.install(pack, going) == "" and Maps.why_shut(Maps.read(to)) == "" and _left().is_empty(), "a newer one takes its place")
	ok(MapPacks.install(pack, func(far: float) -> bool: return far < 0.5) != "" and Maps.why_shut(Maps.read(to)) == "" and _left().is_empty(), "one that was stopped halfway leaves the one that was there")
	Maps.playing = OTHER
	ok("Choose another map first" in MapPacks.install(pack, going), "nobody takes the city from under the player")
	Maps.playing = Maps.FIRST
	_own_voice(to)
	# What is no map, or not all of one.
	var whole := FileAccess.get_file_as_bytes(pack)
	var w := FileAccess.open(dir.path_join("cut.citymap"), FileAccess.WRITE)
	w.store_buffer(whole.slice(0, whole.size() / 2))
	w.close()
	for q: Array in [[dir.path_join("cut.citymap"), "didn't finish"], [dir.path_join("nowhere.citymap"), "didn't finish"], [_pack("empty", {"readme.txt": "x"}), "no map"],
			[_pack("script", _tiny("tiny", {"tiny/extra.gd": "x"})), "more than a map"], [_pack("out", _tiny("tiny", {"tiny/../../out.json": "x"})), "more than a map"], [_pack("beside", _tiny("tiny", {"other/map.json": "x"})), "more than a map"],
			[_pack("hidden", _tiny("tiny", {"tiny/.new/x.bin": "x"})), "more than a map"], [_pack("later", _tiny("tiny", {}, 9)), "newer version"], [_pack("early", _tiny("tiny", {}, 0)), "older version"],
			[_pack("half", {"tiny/map.json": _tiny("tiny")["tiny/map.json"]}), "missing some"], [_pack("name", {"tiny/map.json": '{"format": 1, "id": "else"}'}), "no map"], [_pack("first", _tiny(Maps.FIRST)), "comes with the game"]]:
		var said := MapPacks.install(q[0], going)
		ok(q[1] in said and not Maps.has("tiny") and _left().is_empty(), "%s is refused: %s" % [q[0].get_file(), said])
	ok(not FileAccess.file_exists(dir.path_join("out.json")) and not FileAccess.file_exists(Maps.home.path_join("out.json")), "and nothing gets out of the folder")
	# The game was stopped just when the old one had been put aside.
	DirAccess.rename_absolute(to, Maps.home.path_join(".old-" + OTHER))
	MapPacks._clear(Maps.home)
	ok(Maps.why_shut(Maps.read(to)) == "" and _left().is_empty(), "an old one that was put aside comes back")
	# One that is known, and is not here.
	MapPacks.also_known = [{"id": "tiny", "name": "Tiny Town", "region": "Nowhere"}]
	ok(Maps.name_of("tiny") == "Tiny Town" and MapPacks.lacking().map(func(m: Dictionary) -> String: return m.id).has("tiny") and MapPacks.waiting().is_empty(), "a map that is not installed has a name")
	DirAccess.rename_absolute(_pack("tiny", _tiny("tiny")), Maps.home.path_join("tiny.citymap"))
	ok(MapPacks.waiting().map(func(m: Dictionary) -> String: return m.id) == ["tiny"], "a pack in the maps folder is found")
	ok(MapPacks.install(MapPacks.waiting()[0].path, going) == "" and Maps.has("tiny") and MapPacks.waiting().is_empty() and not MapPacks.lacking().any(func(m: Dictionary) -> bool: return m.id == "tiny"), "and once it is in, nobody asks for it again")
	MapPacks.also_known = []
	MapPacks._remove(Maps.home)
	Maps.home = "user://maps"


## The street names that come with a map of its own are heard, and without them the desk still talks. `to` is a map's folder.
func _own_voice(to: String) -> void:
	var was := [Maps._open, Maps._of]
	Maps._open = Maps.read(to)
	Maps._of = Maps.playing
	var bank := PhraseBank.new()
	ok(bank.open(OTHER) and not bank.places and bank.has("police", "There are wires on the ground. Use caution."), "a map with no recordings leaves only its places out")
	# Those of the first map stand in for them.
	for q: Array in [[".bank", "voice.bin"], [".json", "voice.json"]]:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(PhraseBank.DIR.path_join(Maps.FIRST) + q[0]), to.path_join(q[1]))
	bank = PhraseBank.new()
	var place: String = "" if not bank.open(OTHER) else bank._clips.police.keys().filter(func(t: String) -> bool: return bank._clips.police[t][0] == OTHER)[0]
	ok(bank.places and bank.stream("police", place) != null, "those that come with a map are opened from its folder: %s" % place)
	for f: String in ["voice.bin", "voice.json"]:
		DirAccess.remove_absolute(to.path_join(f))
	Maps._open = was[0]
	Maps._of = was[1]


## What an installation has left behind.
func _left() -> Array:
	var d := DirAccess.open(Maps.home)
	d.include_hidden = true
	return Array(d.get_directories()).filter(func(q: String) -> bool: return q.begins_with("."))


## The front page names a map that is not here, and adds one.
func _front_page() -> void:
	var texts := func() -> String: return "\n".join(game.windows.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) + game.windows.find_children("*", "Button", true, false).map(func(b: Button) -> String: return b.text))
	Maps.home = dir.path_join("own")
	DirAccess.make_dir_recursive_absolute(Maps.home)
	game.windows._asked = ""
	game.windows.show_("title")
	ok(not "Add a map" in texts.call(), "with every map here nobody is asked to add one")
	MapPacks.also_known = [{"id": "tiny", "name": "Tiny Town", "region": "Nowhere"}]
	game.main.missed = "tiny"
	game.windows.show_("title")
	var page: String = texts.call()
	ok("Tiny Town isn't installed on this computer any more. You're in Merrimack Valley" in page and "Not installed: Tiny Town, Nowhere. It's a separate download" in page and "Add a map" in page and "Open the download page" in page, "a map that is missing is named, with what to do")
	# A career that was last there.
	Saves.save(Jobs.FILE, {"money": 77.0, "map": "tiny", "city": "tiny 1 2 3", "calls": [{"kind": "led", "site": 3}]})
	Saves.finish()
	var line := game.keeper.waiting(null)
	ok("last in Tiny Town, which isn't installed here" in line and "until you install it again" in line, "and so is the career that was last there: %s" % line)
	var d := Keeper.open(Jobs.FILE)
	ok(d.money == 77.0 and d.maps.tiny.calls.size() == 1 and not d.has("calls"), "which opens here, and keeps what waits there")
	game.windows.adder.take(_pack("script", _tiny("tiny", {"tiny/extra.gd": "x"})))
	ok("holds more than a map" in texts.call() and game.windows.adder.busy == "", "what is no map is refused on the page")
	game.windows.adder.take(_pack("tiny", _tiny("tiny")))
	ok("Adding Tiny Town" in texts.call(), "one that is goes in while the page says how far it is")
	for i in 600:
		if game.windows.adder.busy == "":
			break
		await get_tree().process_frame
	await get_tree().process_frame
	page = texts.call()
	ok(Maps.has("tiny") and "Tiny Town is installed" in page and not "any more" in page and not "Not installed" in page, "and then it can be chosen")
	DirAccess.remove_absolute(Saves.at(Jobs.FILE))
	Saves._seen.clear()
	game.main.missed = ""
	game.windows.adder.news = ""
	MapPacks.also_known = []
	MapPacks._remove(Maps.home)
	Maps.home = "user://maps"


## With no map at all there is a page that says so, and a way out.
func _nothing() -> void:
	var l := LoadingScreen.new()
	add_child(l)
	l.stop("There is nothing.")
	ok(l.find_children("*", "Button", true, false).size() == 1 and l.picture.what == "There is nothing." and l.picture.plain, "without a map the player is told, and can quit")
	l.free()


## A map paints its vehicles its own way, and the first one's come back as they were.
func _colors() -> void:
	_on(Maps.FIRST)
	Vehicles.repaint()
	var red: Color = Vehicles.mat("engine_paint").albedo_color
	ok(red == Vehicles.mat("engine_red").albedo_color and not Vehicles.repaint(), "the first map's engines are red, and nothing is painted twice")
	_on(OTHER)
	ok(Vehicles.repaint() and Vehicles.mat("engine_paint").albedo_color == Color.html("b88a12") and Vehicles.mat("engine_red").albedo_color == red, "the other town's are not")
	ok(MedicKit.crew(1) != null and Maps.livery("bus", BusRig.COLORS)[1] == "#7a2f1d", "it has buses and uniforms of its own")
	var works: Array = Maps.livery("works", [])
	ok(works.size() == 4 and works.all(func(c: String) -> bool: return Color.html_is_valid(c)) and Maps.livery("works_words", []) == ["TOWN OF {CITY}", "STREETS"] and Maps.livery("works_seal", "mill") == "mesa", "and paint, words and a seal for its own trucks: %s" % [works])
	ok(DutyCab.paint().begins_with("#2f6f73") and DutyCab.words() == ["TOWN OF %s" % Maps.city().to_upper(), "STREETS"] and DutyCab._c.is_empty(), "which its sweepers wear too: %s, %s" % [DutyCab.paint(), DutyCab.words()])
	_on(Maps.FIRST)
	ok(Vehicles.repaint() and Vehicles.mat("engine_paint").albedo_color == red and Maps.livery("bus", BusRig.COLORS) == BusRig.COLORS and Maps.livery("works", []).is_empty() and DutyCab.words()[1] == "PUBLIC WORKS" and DutyCab.paint().begins_with("#e2580a"), "and back again")


# ---------------------------------------------------------------- saves

## What goes along with a career to any map. Something new that is saved has to be here, or in Keeper.HERE or
## Keeper.HERE_SHOP if it is about a place: a street, a building, a light, a car on the lot.
const TRAVELS := ["map", "maps", "money", "done", "stars", "stock", "bag", "hands", "shop"]
const TRAVELS_SHOP := ["now", "standing", "orders", "on_call", "today", "week", "last", "record", "night", "turned_in", "shelf",
	"towed", "released", "helped", "zones", "flagged", "holes", "painted", "signs", "trips", "carried", "directed", "scenes", "shift", "shift_day",
	"miles", "salted", "hopper", "tank", "load", "air", "driving", "trucks", "carts", "tons", "rounds", "yards", "vacuum", "compact", "written", "fair"]
const PLANS := ["map", "maps"]


## Every name that a trade saves is on one list and no more, or a career would take one town's streets to another.
func _whose() -> void:
	var files := {}
	var walk := func(dir_: String, me: Callable) -> void:
		for f in DirAccess.get_files_at(dir_):
			if f.ends_with(".gd"):
				files[dir_.path_join(f)] = FileAccess.get_file_as_string(dir_.path_join(f))
		for d in DirAccess.get_directories_at(dir_):
			if d != "tests":
				me.call(dir_.path_join(d), me)
	walk.call("res://scripts", walk)
	var shop := {}
	for f: String in files:
		# A trade begins with one of these; `_more` elsewhere is something else.
		if "func _bring_back(" in files[f]:
			for k in _names(files[f], "_more"):
				shop[k] = f
	ok(shop.has("swapped") and shop.has("lot") and shop.has("visits") and shop.has("hopper"), "what the trades save is found: %s" % [shop.keys()])
	for k in _names(files["res://scripts/jobs/career.gd"], "pack"):
		shop[k] = "career.gd"
	var top := {}
	for f: String in ["res://scripts/trades/crew.gd", "res://scripts/jobs/jobs.gd"]:
		var all := _names(files[f], "save")
		for k in all:
			if k in ["money", "done", "stars", "shop"]:
				top[k] = f
			else:
				shop[k] = f
	for k in _names(files["res://scripts/core/keeper.gd"], "common"):
		top[k] = "keeper.gd"
	ok(shop.size() > 40 and top.has("calls") and top.has("half") and top.has("left"), "and what they all save: %s" % [top.keys()])
	_listed(shop, Keeper.HERE_SHOP, TRAVELS_SHOP, "HERE_SHOP")
	_listed(top, Keeper.HERE, TRAVELS, "HERE")
	var plans := {}
	for k in _names(files["res://scripts/timing/projects.gd"], "save"):
		plans[k] = "projects.gd"
	ok(plans.has("plans") and plans.has("study"), "so are the plans")
	_listed(plans, Keeper.HERE, PLANS, "HERE")
	for k: String in Keeper.HERE_SHOP + TRAVELS_SHOP:
		ok(shop.has(k), "%s is still saved" % k)


func _listed(names: Dictionary, here: Array, travels: Array, list: String) -> void:
	for k: String in names:
		ok((k in here) != (k in travels), "%s saves \"%s\". If it is about a place it belongs in Keeper.%s, and if not in this test's list of what travels" % [names[k].get_file(), k, list])


## The names a function puts into what it saves: "name": or out.name =. What is packed under one of them goes where that goes.
func _names(text: String, what: String) -> Array:
	var body := text.get_slice("func %s(" % what, 1).get_slice("\nfunc ", 0).get_slice("\nstatic func ", 0)
	body = RegEx.create_from_string("from_native\\(\\{.*\\}\\)").sub(body, "", true)
	var r := RegEx.create_from_string("\"(\\w+)\": |\\b(?:out|d)\\.(\\w+) = ")
	return r.search_all(body).map(func(m: RegExMatch) -> String: return m.get_string(1) + m.get_string(2))


## Made up, as the game before this one wrote it.
func _made_up() -> Dictionary:
	return {"v": 2, "money": 812.0, "done": 6, "stars": 25, "map": Maps.FIRST, "city": "merrimack 1 2 3", "stock": {"relay": 5, "filter": 2}, "bag": [], "hands": [],
		"calls": [{"kind": "led", "site": 3}], "where": {"truck": [10.0, 60.0, 20.0, 0.5], "cones": false}, "signals": {"7": "changed"}, "held": {"kind": "card", "site": 4},
		"half": {"own": {}, "stock": {"relay": 4, "filter": 2}}, "shop": {"now": 900.0, "standing": 71.0, "care": {"7": {"wear": 0.5, "flaw": "", "fails": 1}}, "leds": {"7": [0, 1]}, "shelf": {"a": 1}, "tank": 300.0}}


func _turning() -> void:
	var d := Keeper.turn(_made_up(), Maps.FIRST)
	ok(d == _made_up(), "on the map it was saved on nothing changes")
	d = Keeper.turn(d, OTHER)
	ok(d.map == OTHER and not ["city", "calls", "where", "signals", "held", "half"].any(func(k: String) -> bool: return d.has(k)) and not d.shop.has("care") and not d.shop.has("leds"), "on another map it has no calls yet, and nothing is changed there")
	ok(d.money == 812.0 and d.stock.relay == 5 and d.shop.now == 900.0 and d.shop.shelf == {"a": 1} and d.shop.tank == 300.0, "but the money, the day, the parts and what is in the truck come along")
	ok(Fit.career("career.json", JSON.stringify(d)), "the host takes such a save")
	var odd := d.duplicate(true)
	odd.maps = {"x": 5}
	ok(not Fit.career("career.json", JSON.stringify(odd)), "but not one with nonsense for a map")
	# Work there: calls of its own, and two relays gone.
	d.calls = [{"kind": "ped", "site": 1}]
	d.city = "testflat 1 2 3"
	d.shop.care = {"1": {"wear": 0.1, "flaw": "", "fails": 0}}
	d.stock.relay = 3
	d.money = 900.0
	d = JSON.parse_string(JSON.stringify(d))
	d = Keeper.turn(d, Maps.FIRST)
	var old := _made_up()
	ok(["city", "calls", "where", "signals", "held"].all(func(k: String) -> bool: return JSON.stringify(d[k]) == JSON.stringify(JSON.parse_string(JSON.stringify(old[k])))), "back again, the calls, the truck and the signals are as they were")
	ok(d.shop.care.has("7") and not d.shop.care.has("1") and d.shop.leds.has("7") and d.money == 900.0, "so is the wear, with the money made elsewhere")
	ok(int(d.stock.relay) == 3 and int(d.half.stock.relay) == 2 and int(d.half.stock.filter) == 2, "and the job in hand knows of the parts used elsewhere: %s" % [d.half.stock])
	ok(d.maps.keys() == [OTHER] and d.maps[OTHER].calls.size() == 1, "what was left there is kept too")
	d = Keeper.turn(d, OTHER)
	ok(d.calls[0].kind == "ped" and d.shop.care.has("1") and d.maps.keys() == [Maps.FIRST], "and there when the player goes there again")


func _old_save() -> void:
	_on(Maps.FIRST)
	var old := _made_up()
	var f := FileAccess.open(dir.path_join("career.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	var d := Keeper.open(Jobs.FILE)
	old.v = Saves.VERSION
	ok(JSON.stringify(d, "", true) == JSON.stringify(JSON.parse_string(JSON.stringify(old)), "", true).replace("\"v\":%.1f" % Saves.VERSION, "\"v\":%d" % Saves.VERSION), "an older save opens with everything in its place")
	old = _made_up()
	old.erase("map")
	old.erase("v")
	ok(Saves.migrate(old).map == Maps.FIRST, "one from before a save named its map belongs to the first")
	old.erase("map")
	old.erase("city")
	old.v = 1
	ok(Saves.migrate(old).map == Maps.FIRST, "and so does one that says nothing of a city")
	DirAccess.remove_absolute(dir.path_join("career.json"))


# ---------------------------------------------------------------- there and back

func _open_city(id: String) -> bool:
	if main:
		game.keeper.forced = false
		Saves.finish()
		main.queue_free()
		game = null
		await get_tree().process_frame
		await get_tree().process_frame
		Kit.reset()
	_on(id)
	main = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Time.get_ticks_msec() + 120000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_ and game.main.map.id == id, "%s opens" % id)
	return game != null and game.ready_


func _carry_on(trade: String, how := "continue") -> void:
	GameState.trade = trade
	game.started = false
	await game.begin(how)


func _calls() -> Array:
	return game.work.open.map(func(j: Dictionary) -> String: return var_to_str(Keeper.pack_job(j, game.crew == null)))


func _there_and_back() -> void:
	GameState.trade = "signal"
	if not await _open_city(Maps.FIRST):
		return
	ok(game.crews.has("snow") and game.windows._trades().size() == 20, "the first map has all the trades: %d" % game.windows._trades().size())
	ok(_words_on(game.road.truck).any(func(t: String) -> bool: return t == "CITY OF MERRIMACK") if game.road.truck else true, "and its name on the trucks")
	_chooser()
	await _front_page()
	# A signal technician with a job half done, a light changed to LEDs, and a street with plans of its own.
	await _carry_on("signal", "new")
	var jobs := game.jobs
	jobs.money = 4321.0
	jobs.done_count = 12
	var sig: SignalSite = game.signals.sites[5]
	sig.leds[0] = true
	game.career.care[sig.id] = {"wear": 0.4, "flaw": "", "fails": 2}
	sig.filed[2] = sig.ctl.prog.patterns[2].duplicate() if sig.ctl.prog.patterns.size() > 2 and sig.ctl.prog.patterns[2] is Dictionary else {"cycle": 90.0}
	game.projects.save()
	jobs.take(jobs.open[0])
	Kit.draw("load_switch")
	jobs.active.deeds.append(["looked", "monitor"])
	jobs.minutes = 11.0
	var in_hand: int = jobs.active.site.id
	var waiting := _calls()
	var spare := int(BikeBag.kept().load_switch)
	game.truck.put(game.truck.global_position + Vector3(400, 0, 0), Vector3.FORWARD)
	var at := game.truck.global_position
	game.keeper.forced = true
	ok(game.save_now(), "saved on the first map")
	# A water crew with a list of its own.
	game.keeper.forced = false
	await _carry_on("water", "new")
	var water := _calls()
	game.keeper.forced = true
	ok(game.save_now(), "and the water crew")

	await _changes_at_home()
	await _same_map()
	if game == null:
		return
	if not await _open_city(OTHER):
		return
	var line := game.keeper.waiting(null)
	ok(line.begins_with("You were last in Merrimack Valley.") and not "middle of a call" in line, "the front page says where the career was, and that its calls wait there: %s" % line)
	game.windows._asked = "signal"
	game.windows.show_("title")
	ok(not game.windows.find_children("Maps*", "OptionButton", true, false).is_empty(), "and the page of the trade opens in the other town")
	ok(not game.crews.has("snow") and not game.crews.has("bus") and game.windows._trades().keys() == ["signal", "fire", "power", "water", "road", "tow", "dispatch", "engine", "police", "zone"], "the other map has its own trades: %s" % [game.windows._trades().keys()])
	ok(game.snow != null and game.snow.is_inside_tree(), "a trade it lacks is still there for the others to call on")
	ok(game.radio.world.ready_ == false and not Maps.offers("radio"), "with no radio sites the radio trade is not offered")
	ok(_warmest() > 95.0, "it is hot there: %.0f" % _warmest())
	var told := []
	var hear := func(what: String, _how: String) -> void: told.append(what)
	GameState.toast.connect(hear)
	await _carry_on("signal")
	GameState.toast.disconnect(hear)
	ok(Keeper.CHANGED not in told, "nobody is told that a city has changed when they only went to another: %s" % [told])
	var old := {"city": "somewhere 1 2 3", "calls": [{"all": 5}]}
	ok(game.keeper._rebuilt(old) and not game.keeper._rebuilt({"city": game.keeper.city(), "calls": [{"all": 5}]}) and not game.keeper._rebuilt({"city": "somewhere 1 2 3"}), "one that was built anew is another matter, if there were calls in it")
	ok(not game.keeper._rebuilt(Keeper.turn(old.merged({"map": "somewhere"}), OTHER)), "and calls on another map are not lost")
	jobs = game.jobs
	ok(jobs.money == 4321.0 and jobs.done_count == 12, "the career goes along")
	ok(jobs.active.is_empty() and jobs.open.all(func(j: Dictionary) -> bool: return j.site in game.signals.sites or j.site in Roadside.places()) and not jobs.open.is_empty(), "with calls of this town")
	ok(game.signals.sites.all(func(s: SignalSite) -> bool: return s.leds.is_empty() and s.filed.is_empty()) and float(game.career.care.get(sig.id, {"wear": 0.0}).wear) != 0.4, "and nothing changed here yet")
	jobs.money = 5000.0
	var here := _calls()
	game.keeper.forced = true
	ok(game.save_now(), "saved in the other town")
	game.projects.save()
	game.keeper.forced = false
	await _changes_abroad()
	await _dispatch()
	ok(_refusals(), "a player on another map is told which one to choose")

	if not await _open_city(Maps.FIRST):
		return
	line = game.keeper.waiting(null)
	ok(line.begins_with("You were last in Tarrowby Flats.") and "You were in the middle of a call" in line and "right where you left it" in line, "at home it speaks of the job in hand too: %s" % line)
	game.windows._asked = "signal"
	game.windows._confirm_new()
	ok(game.windows.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return "calls you left in other cities" in l.text), "who starts over is told that it goes for other cities too")
	await _carry_on("signal")
	jobs = game.jobs
	ok(jobs.money == 5000.0, "back home with the money made elsewhere")
	ok(not jobs.active.is_empty() and jobs.active.site.id == in_hand and jobs._did("looked") == 1 and absf(jobs.minutes - 11.0) < 0.2, "the job in hand goes on where it was")
	ok(_calls().slice(0, waiting.size()) == waiting, "the same calls wait")
	ok(int(BikeBag.kept().load_switch) == spare, "with the same parts")
	ok(game.signals.sites[5].leds.has(0) and int(game.career.care.get(game.signals.sites[5].id, {"fails": 0}).fails) == 2, "the light is still an LED, and the wear is known")
	ok(game.signals.sites[5].filed.has(2), "the plans that were filed are in use")
	var w: Array = game.keeper._where.get("truck", [])
	ok(w.size() == 4 and Vector2(w[0] - at.x, w[2] - at.z).length() < 1.0, "and the truck is where it was left")
	game.keeper.forced = true
	ok(game.save_now(), "saved again")
	Saves.finish()
	var d: Dictionary = Saves.open(Jobs.FILE)
	ok(d.maps.keys() == [OTHER] and d.maps[OTHER].calls.size() == here.size(), "what waits in the other town is in the save")
	game.keeper.forced = false
	await _carry_on("water")
	ok(_calls().slice(0, water.size()) == water, "the water crew, who never left, have their own calls")
	await _changes_back()
	await _carry_on("signal", "new")
	Saves.finish()
	d = Saves.open(Jobs.FILE)
	ok(not d.has("maps"), "a new career begins with nothing on any map")


# What the power crew, the tow operator and the life safety technician have changed in a town stays there.

const PLATE := "ZZZ 0000"           # made up, and not of the kind that the lot makes for itself
var _light := [-1, 0, -1, -1]       # a light with another lamp, and which; one that hangs on another pole, and which
var _cars := 0
var _round := ""


func _saved(trade: String, change: Callable, how := "new") -> void:
	await _carry_on(trade, how)
	change.call()
	game.keeper.forced = true
	ok(game.save_now(), "the %s crew is saved" % trade)
	game.keeper.forced = false


func _changes_at_home() -> void:
	var t := game.power
	var g := t.grid()
	await _saved("power", func() -> void:
		t.money = 1111.0
		_light[0] = 4
		_light[1] = 6 if g.head(4) != 6 else 5
		t.swapped[4] = _light[1]
		_light[2] = 10
		_light[3] = 20
		t.moved[_light[2]] = 20
		t._lay_changes())
	ok(g.head(4) == _light[1] and g.light_foot(_light[2]).distance_to(g.pole_at(20)) < 1.0, "a lamp is changed and a light hangs on another pole")
	await _saved("tow", func() -> void:
		game.tow.money = 2222.0
		game.tow.towed = 7
		game.tow.lot[0].plate = PLATE
		_cars = game.tow.lot.size())
	await _saved("fire", func() -> void:
		game.alarm.money = 3333.0
		_round = Maps.at("headquarters") + " inspect"
		game.alarm.visits[_round] = game.alarm.day())


func _changes_abroad() -> void:
	var g := game.power.grid()
	var heads := range(12).map(g.head)
	await _saved("power", func() -> void:
		ok(game.power.money == 1111.0 and game.power.swapped.is_empty() and game.power.moved.is_empty() and range(12).map(g.head) == heads, "no street light here is changed by what was done at home")
		game.power.swapped[1] = 5
		game.power._lay_changes()
		game.power.money = 1200.0, "continue")
	await _saved("tow", func() -> void:
		ok(game.tow.money == 2222.0 and game.tow.towed == 7, "the tow operator comes along with what they have done")
		ok(not game.tow.lot.is_empty() and not game.tow.lot.any(func(c: Dictionary) -> bool: return c.plate == PLATE), "but the lot here has cars of its own")
		game.tow.towed = 8
		game.tow.lot.resize(1), "continue")
	await _saved("fire", func() -> void:
		ok(game.alarm.money == 3333.0 and game.alarm.visits.is_empty(), "no building here has had its round")
		game.alarm.visits["office inspect"] = 1, "continue")
	ok(game.engine.base().id == "firehouse" and game.engine.unit == "Engine 71" and game.road.base().id == "street_yard" and game.zone.base() != null, "the engine and the street crew have the stations this town gave them")


func _changes_back() -> void:
	var g := game.power.grid()
	await _saved("power", func() -> void:
		ok(game.power.money == 1200.0 and game.power.swapped == {_light[0]: _light[1]} and g.head(_light[0]) == _light[1] and not game.power.swapped.has(1), "at home the lamp is the one that was put up")
		ok(game.power.moved == {_light[2]: _light[3]} and g.light_foot(_light[2]).distance_to(g.pole_at(_light[3])) < 1.0, "and the light hangs where it was moved to"), "continue")
	await _saved("tow", func() -> void:
		ok(game.tow.towed == 8 and game.tow.lot.size() == _cars and game.tow.lot[0].plate == PLATE, "the car is still on the lot"), "continue")
	await _saved("fire", func() -> void:
		ok(game.alarm.visits.keys() == [_round], "and the round is known: %s" % [game.alarm.visits]), "continue")
	Saves.finish()
	for q: Array in [["power", "swapped", "1"], ["tow", "lot", ""], ["fire", "visits", "office inspect"]]:
		var there: Dictionary = Saves.open(game.crews[q[0]].file()).maps[OTHER].shop
		ok(there.has(q[1]) and (q[2] == "" and there.lot.size() == 1 or q[2] != "" and there[q[1]].has(q[2])), "what the %s crew left in the other town is kept" % q[0])


## Out to the title page and back in on the same map, as a player does: once with a save of this game, and once with the
## same career as the version before wrote it. The city is opened anew each time.
func _same_map() -> void:
	for v: int in [Saves.VERSION, 2]:
		game.keeper.forced = true
		game.fueling.forced = true
		await _carry_on("snow", "new")
		var c := game.snow
		c.money = 3333.0
		c.done_count = 4                    # not the first morning, when every tank is full
		c.truck.hopper = 3100.0
		c.truck.tank = 55.0
		c.truck.load_ = "sand"
		# Off to somewhere else in the city, and turned round.
		game.truck.put(game.truck.global_position + Vector3(300, 0, 200), Vector3(3, 0, -4).normalized())
		var at := game.truck.global_position
		var turned := game.truck.global_rotation.y
		for i in 60:
			await get_tree().process_frame
		game.fueling.fuel.level = 0.37
		ok(game.save_now(), "version %d: saved" % v)
		game.keeper.forced = false
		Saves.finish()
		var f := dir.path_join("snow_career.json")
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
		ok(not d.has("maps") and d.has("where"), "version %d: with nothing on other maps a save has the shape it always had" % v)
		d.v = v
		var w := FileAccess.open(f, FileAccess.WRITE)
		w.store_string(JSON.stringify(d))
		w.close()
		if not await _open_city(Maps.FIRST):
			game = null
			return
		game.keeper.forced = true
		game.fueling.forced = true
		await _carry_on("snow")
		for i in 60:
			await get_tree().process_frame
		var t := game.truck
		ok(Vector2(t.global_position.x - at.x, t.global_position.z - at.z).length() < 1.0, "version %d: the truck is where it was left: %s, not %s" % [v, t.global_position, at])
		ok(absf(angle_difference(t.global_rotation.y, turned)) < 0.02, "version %d: and faces the same way" % v)
		c = game.snow
		ok(c.money == 3333.0 and c.truck.hopper == 3100.0 and c.truck.tank == 55.0 and c.truck.load_ == "sand", "version %d: with its load: %s %s %s" % [v, c.truck.hopper, c.truck.tank, c.truck.load_])
		ok(game.fueling._live and absf(game.fueling.fuel.level - 0.37) < 0.01, "version %d: and its fuel: %.3f" % [v, game.fueling.fuel.level])
		game.keeper.forced = false
		game.fueling.forced = false


## The front page and the page of a trade have the list of maps, but not while others are here.
func _chooser() -> void:
	var w := game.windows
	var lists := func() -> Array: return w.find_children("Maps*", "OptionButton", true, false).filter(func(o: Node) -> bool: return not o.is_queued_for_deletion())
	w._asked = ""
	w.show_("title")
	var l: Array = lists.call()
	ok(l.size() == 1 and l[0].item_count == Maps.all().size() and l[0].get_item_text(l[0].selected).begins_with("Merrimack Valley"), "the front page has the list of maps, at this one: %d" % l.size())
	w._asked = "water"
	w.show_("title")
	ok(lists.call().size() == 1, "and so has the page of a trade")
	Party.on = true
	w.show_("title")
	ok(lists.call().is_empty(), "but nobody goes elsewhere while they play with others")
	Party.on = false
	var said := func() -> String: return " ".join(w.find_children("*", "Label", true, false).filter(func(l_: Node) -> bool: return not l_.is_queued_for_deletion()).map(func(l_: Label) -> String: return l_.text))
	w._asked = ""
	w.show_("title")
	ok(Maps.here().about in said.call() and not "for now" in said.call(), "it says what the city is like")
	game.main.missed = "gone"
	w.show_("title")
	ok("The map you last played on isn't installed on this computer any more. You're in Merrimack Valley for now" in said.call(), "and that the last map is gone, when it is")
	game.main.missed = ""
	w._asked = ""
	w.show_("title")


func _warmest() -> float:
	return Needs.warmth(15.0, 0)


func _words_on(root: Node) -> Array:
	return root.find_children("*", "Label3D", true, false).map(func(l: Label3D) -> String: return l.text)


## Whatever rings on the dispatch floor is for somebody who works in this town.
func _dispatch() -> void:
	await _carry_on("dispatch", "practice")
	var c := game.dispatch
	ok(c.units.map(func(u: DispatchTrade.Unit) -> String: return u.name).all(func(u: String) -> bool: return Maps.units().has(u)) and c.units.size() == Maps.units().size(), "only the crews of this town are on the board: %s" % [c.units.map(func(u: DispatchTrade.Unit) -> String: return u.name)])
	var seen := {}
	for i in 60:
		var q := c.ring_in()
		if q.is_empty():
			continue
		seen[q.kind] = true
		for u: String in q.jobs:
			ok(Incidents.serves(u), "%s: %s works here" % [q.kind, u])
		c.calls.clear()
	ok(seen.keys().all(Incidents.fits) and seen.size() > 5, "calls that can be answered here: %s" % [seen.keys()])
	ok(c.job("medic", ["chest"]).is_empty(), "and no work for a trade there is not")


func _refusals() -> bool:
	var a := Party._other_map({"map": "merrimack 1 2 3", "city": "Merrimack Valley"})
	var b := Party._other_map({"map": OTHER + " 9 9 9", "city": "Tarrowby Flats"})
	ok("If it isn't on your list" in a and "main menu" in a, "one whose game does not say which maps it has hears both")
	var has := Party._other_map({"map": "merrimack 1 2 3", "city": "Merrimack Valley", "maps": ["merrimack", OTHER]})
	ok("Choose Tarrowby Flats in the main menu" in has and not "separate download" in has and not "isn't on your list" in has, "one who has the map only has to choose it: %s" % has)
	MapPacks.also_known = [{"id": OTHER, "name": "Tarrowby Flats", "region": "Nowhere"}]
	var lacks := Party._other_map({"map": "merrimack 1 2 3", "city": "Merrimack Valley", "maps": ["merrimack"]})
	ok("You don't have Tarrowby Flats yet: it's a separate download" in lacks and "how to add it" in lacks, "one who lacks it hears that it is a download: %s" % lacks)
	ok("separate download" in Party._other_map({"map": "merrimack 1 2 3", "maps": 7}), "and nonsense for a list is no list")
	var old := Party._other_map({"map": OTHER + " 9 9 9", "maps": [OTHER]})
	ok("same download" in old and not "version of the game" in old, "two different downloads of a map are told apart from two games: %s" % old)
	MapPacks.also_known = []
	return "Tarrowby Flats" in a and "Merrimack Valley" in a and "different" in b and "Tarrowby Flats" in b
