class_name RoamPlay
extends RefCounted
## Free roam from the front page and back to it: on foot, by bicycle, in the pickup and over the map, with the time and the
## weather changed, and that no call, no radio talk and no save came of it. It needs no screen: --auto=free-roam.

const KEPT := "water_career.json"

signal over                          # never comes

static var _was := []                # once it has gone back to the front page: [checks, failures, the careers]

var t: Node
var game: Game
var p: Player
var w: Windows
var c: RoamCrew
var heard := []


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = game.player
	w = game.windows
	c = game.roam


func ok(yes: bool, what: String) -> void:
	t.ok(yes, what)


func button(text: String, root: Node = w) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	return null


func press(text: String, root: Node = w) -> void:
	var b := button(text, root)
	ok(b != null and not b.disabled, "there is a button %s" % text)
	if b:
		b.pressed.emit()
	await t.frames(3)


## What feet fall on is known: a lawn, a street, a floor, and a street under snow.
func _ground() -> void:
	var grass: Grass = game.main.world.grass
	var lawns := 0
	var right := 0
	for s: Dictionary in grass._lawns.values():
		for k: Vector2i in s.keys().slice(0, 20):
			var tri: PackedVector3Array = s[k]
			var at := (tri[0] + tri[1] + tri[2]) / 3.0
			if Grass.tile_at(at) != k or tri[0].y < -1.0:
				continue
			lawns += 1
			right += int(game.ground_at(at) in ["grass", "gravel", "floor"])
	ok(lawns > 20 and right == lawns, "a lawn sounds like one: %d of %d" % [right, lawns])
	var street := 0
	for i in 40:
		var e: Dictionary = game.main.world.net.edges[i * 7]
		if e.d != "tunnel":
			var q := HandPost.spot_(e, float(e.len) / 2.0)
			street += int(game.ground_at(q) == "pavement" or q.y < -2.0)
	ok(street >= 39, "and a street like pavement: %d of 40" % street)
	var b: Rect2 = game.main.premises.places[0].rect()
	var floor_ := Vector3(b.get_center().x, 0.2, b.get_center().y)
	ok(game.ground_at(floor_) == "floor", "indoors there is a floor")
	var was := game.winter.whole
	game.winter.whole = 1.0
	ok(game.ground_at(HandPost.spot_(game.main.world.net.edges[7], 5.0)) == "snow", "and in deep snow it is snow")
	game.winter.whole = was
	var heard_ := {}
	for i in 12:
		var foot := p._foot
		p._step(Player.WALK)
		ok(p._foot != foot, "no two steps in a row are the same")
		heard_[p._feet.stream.resource_name] = true
	ok(heard_.size() == 3 and p._feet.volume_db < -2.0, "there are three of them, and walking is softer than running")


func call_() -> void:
	if not _was.is_empty():
		await _back()
		return
	# Somebody with a career in water, which must be the same afterward.
	Saves.away = {KEPT: JSON.stringify({"v": Saves.VERSION, "money": 1234.0, "done": 7, "stars": 21, "shop": {}})}
	var careers: Dictionary = Saves.away.duplicate(true)
	GameState.trade = "water"
	game.keeper.forced = true
	game.first.forced = true
	var told := GameState.first_told
	GameState.first_told = false
	game.air.desk.said.connect(func(channel: String, _who: String, text: String) -> void: heard.append([channel, text]))
	await game.title()
	await t.frames(3)
	ok(button("Continue") != null, "the career in water is there to go on with")
	await _starts()
	if not game.started:
		return
	await _walks()
	_ground()
	await _rides()
	await _drives()
	await _pages()
	await _jumps()
	await _sky()
	await _nothing()
	GameState.first_told = told
	w.show_("pause")
	await t.frames(3)
	ok(button("Play together") == null, "nobody is asked in: it is for one")
	ok(button("Save and exit to main menu") == null, "and nothing is said to be saved")
	ok(Saves.away == careers, "no career was written or changed: %s" % [Saves.away.keys()])
	ok(button("Exit to main menu") != null, "there is a way back")
	_was = [t.checks, t.fails, careers]
	# The city opens again from the beginning, and this test with it: `_back` goes on there, and here nothing more does.
	button("Exit to main menu").pressed.emit()
	await over


func _back() -> void:
	t.checks += _was[0]
	t.fails += _was[1]
	Saves.away = _was[2]             # leaving put it back to the player's own, which no test may open
	await game.title()
	await t.frames(3)
	ok(not game.started and not game.roaming and w.open_ == "title", "back at the front page")
	ok(GameState.trade == "water" and button("Continue") != null, "which still goes on with the career in water")
	Saves.away = null


func _starts() -> void:
	await press("Free roam")
	var from := Time.get_ticks_msec()
	while not game.started and Time.get_ticks_msec() - from < 90000:
		await t.get_tree().process_frame
	await t.frames(10)
	ok(game.started and game.roaming and game.crew == c, "free roam starts from the front page")
	ok(w.open_ == "" and not p.frozen, "with nothing in the way: '%s'" % w.open_)
	ok(not game.first.on, "nobody is walked through a first call")
	ok(game.truck.kind == "crew", "the city's pickup is there: %s" % game.truck.kind)
	ok(not game.bikes.bike.stowed and game.bikes.bike.global_position.distance_to(p.global_position) < 60.0, "and the bicycle: %.0f m away" % game.bikes.bike.global_position.distance_to(p.global_position))


func ahead(ticks: int) -> void:
	Input.action_press("forward")
	for i in ticks:
		await t.get_tree().physics_frame
	Input.action_release("forward")
	await t.frames(3)


func _walks() -> void:
	var at := p.global_position
	# Along the lot, away from the door.
	p.face(p.rotation.y + PI / 2.0)
	await ahead(90)
	ok(p.global_position.distance_to(at) > 1.5, "they walk: %.1f m" % p.global_position.distance_to(at))


func _rides() -> void:
	var bike := game.bikes.bike
	p.global_position = bike.beside()
	p.velocity = Vector3.ZERO
	await t.look(bike.use, "the bicycle")
	ok(not bike.use.second.is_valid(), "there is no supply bag to pack")
	p.use()
	await t.frames(5)
	ok(p.bike == bike, "they get on the bicycle")
	if p.bike == null:
		return
	var at := bike.global_position
	await ahead(120)
	ok(bike.global_position.distance_to(at) > 2.0, "and ride it: %.1f m" % bike.global_position.distance_to(at))
	bike.get_off(true)
	await t.frames(5)


func _drives() -> void:
	var truck := game.truck
	ok((truck.bins + [truck._rear]).all(func(u: Usable) -> bool: return u.collision_layer == 0), "the pickup's work gear is shut away")
	truck.get_in(p)
	var at := truck.global_position
	truck.collision_mask = 1             # through a car in the way, which is none of its fault
	await ahead(150)
	truck.collision_mask = 3
	ok(truck.global_position.distance_to(at) > 5.0, "they drive the pickup: %.1f m" % truck.global_position.distance_to(at))
	truck.speed = 0.0
	truck.get_out()
	await t.frames(5)


func _pages() -> void:
	w.show_("tablet")
	await t.frames(3)
	ok(w._tab == "Map", "the tablet opens on the map: %s" % w._tab)
	for no: String in ["Jobs", "Parts", "Office", "Timing"]:
		ok(button(no) == null, "it has no page %s" % no)
	await press("Guide")
	ok(w._root.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "No strings attached"), "the guide is that of free roam")
	w.close()
	var phone := game.devices.phone
	phone.show_app("")
	await t.frames(3)
	for no: String in Phone.WORK:
		ok(phone.find_children("*", "Button", true, false).all(func(b: Button) -> bool: return b.is_queued_for_deletion() or b.tooltip_text != no), "the phone has no %s" % no)
	for app: String in ["Map", "Weather"]:
		phone.show_app(app)
		await t.frames(3)
		ok(phone.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return not b.is_queued_for_deletion() and b.text == ("Go there" if app == "Map" else "Noon")), "the phone's %s does what the tablet's does" % app.to_lower())
	phone.show_app("")
	# The smallest window with the largest words.
	t.get_window().size = Vector2i(1280, 720)
	GameState.ui_scale = 1.6
	GameState.save_settings()
	for page: String in c.tabs() + ["pause"]:
		if page != "pause":
			w._tab = page
		w.show_("pause" if page == "pause" else "tablet")
		await t.frames(4)
		var room: Rect2 = t.get_viewport().get_visible_rect().grow(1.0)
		for b: Button in w._root.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not b.is_queued_for_deletion() and not t._scrolled(b):
				ok(room.encloses(b.get_global_rect()), "%s: %s is on the screen, %s in %s" % [page, b.text, b.get_global_rect(), room])
		w.close()
	t.get_window().size = Vector2i(1600, 900)
	GameState.ui_scale = 1.0
	GameState.save_settings()


## Picks a spot on the tablet's map, as a click there would.
func pick(at: Vector3) -> StreetMap:
	w._tab = "Map"
	w.show_("tablet")
	await t.frames(3)
	var m := w._root.find_children("*", "StreetMap", true, false).filter(func(q: Node) -> bool: return not q.is_queued_for_deletion())[0] as StreetMap
	m.centre(at, 0.5)
	m._pick_at(m._to(at), 16.0)
	await t.frames(2)
	return m


func _jumps() -> void:
	# To a street far away, a signal and a building.
	var here := p.global_position
	var far: Dictionary = {}
	for e: Dictionary in game.main.world.net.edges:
		var a := Vector3(e.pts[0], 0, e.pts[1])
		if e.cls != "ramp" and e.len > 150.0 and Vector2(a.x - here.x, a.z - here.z).length() > 1200.0:
			var q := c.place(Vector3((e.pts[0] + e.pts[-2]) / 2.0, 0, (e.pts[1] + e.pts[-1]) / 2.0), 16.0)
			if not q.is_empty() and q.name == e.name:
				far = q
				break
	ok(not far.is_empty(), "there is a street far away")
	var signal_: SignalSite = game.signals.sites.filter(func(s: SignalSite) -> bool: return s.at.distance_to(here) > 1000.0)[0]
	var house: Premises.Place = game.main.premises.places.filter(func(q: Premises.Place) -> bool: return q.gap(here) > 500.0)[0]
	for q: Array in [[far.get("at", here), far.get("name", "")], [signal_.at, signal_.d.name], [house.at(house.d.size[0] / 2.0, 0, house.d.size[1] / 2.0), house.d.name]]:
		var clock := game.signals.clock
		await pick(q[0])
		ok(w._root.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.begins_with(q[1] + ", ")), "the map says what is there: %s" % q[1])
		await press("Go there")
		while game._moving:
			await t.get_tree().process_frame
		await t.frames(3)
		var off := Vector2(p.global_position.x - q[0].x, p.global_position.z - q[0].z).length()
		ok(off < 110.0, "they are at %s: %.0f m off" % [q[1], off])
		ok(game.truck.global_position.distance_to(p.global_position) < 8.0 and game.bikes.bike.global_position.distance_to(p.global_position) < 8.0, "with the pickup %.1f m and the bicycle %.1f m away" % [game.truck.global_position.distance_to(p.global_position), game.bikes.bike.global_position.distance_to(p.global_position)])
		ok(game.signals.clock - clock < 60.0, "and no time has gone by: %.0f s" % (game.signals.clock - clock))
		await t.frames(20)
	# Or they go there themselves, and are shown the way.
	var there: SignalSite = game.signals.sites.filter(func(s: SignalSite) -> bool: return s.at.distance_to(p.global_position) > 800.0)[0]
	var map := game.hud.map
	await pick(there.at)
	await press("Show the way")
	var from := Time.get_ticks_msec()
	while map.way == null and Time.get_ticks_msec() - from < 10000:
		await t.get_tree().process_frame
	await t.frames(30)
	ok(w.open_ == "" and p.global_position.distance_to(there.at) > 700.0, "they stay where they are")
	ok(map.is_visible_in_tree() and map.routed and map.way != null and map.words.text != "", "and the small map shows the way: %s" % map.words.text)
	await game.arrive(there, true)
	game.hud._t = 0.0
	await t.frames(30)
	ok(c.goal.is_empty() and not map.routed and map.place.text != "", "until they are there: %s" % map.place.text)
	await pick(Vector3(0, 0, 1e6))
	ok(button("Go there").disabled, "where there is no street there is no going")
	w.close()


func _sky() -> void:
	w._tab = RoamPages.SKY
	w.show_("tablet")
	await t.frames(3)
	await press("Night")
	ok(absf(game.signals.clock / 3600.0 - 22.5) < 0.1, "it is night: %s" % Hud.clock(game.signals.clock))
	await press("Thunderstorm")
	ok(game.main.sky.weather == SkyDome.STORM, "there is a thunderstorm")
	if Maps.offers("snow"):
		await press("Snow")
		ok(game.winter.on and c.sky_now() == "Snow", "it snows")
	await press("Clear")
	ok(not game.winter.on and game.main.sky.weather == SkyDome.CLEAR, "and clears up")
	await press("Noon")
	w.close()


## Everything that would bring work is asked to, and none comes.
func _nothing() -> void:
	game._call_t = -1.0
	game._weather_t = -1.0
	c._call_t = -1.0
	game.keeper.soon()
	await t.frames(120)
	ok(not game.save_now(), "there is nothing to save")
	ok(c.open.is_empty() and c.active.is_empty() and game.jobs.open.is_empty() and game.jobs.active.is_empty(), "no calls")
	ok(not c.is_processing() and not c.helper.is_processing(), "and nothing that waits for one")
	ok(game.storms.active.is_empty(), "no storm duty")
	ok(not game.upkeep.on() and not game.fueling.on(), "no hunger and no empty tank")
	ok(game.air.own() == "" and heard.all(func(q: Array) -> bool: return q[0] != ""), "nobody on the radio is talking to them")
	ok(game.dispatch.link.people().is_empty(), "there is nobody at the desk to ask")
	var d: Node = load("res://scripts/core/discord.gd").new()
	var says: Dictionary = d.words(d.look())
	ok(says.details == "Exploring %s" % Maps.city() and says.state == "Free roam", "Discord says %s" % says)
	d.free()
	ok(GameState.trade == "water", "the front page keeps its career: %s" % GameState.trade)
