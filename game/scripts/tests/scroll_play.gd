class_name ScrollPlay
extends RefCounted
## Two fingers on a trackpad and the wheel of a mouse, over every page that has more than it shows: over its buttons, its
## words, its fields and the bare page, in the view and on the glass of the phone, the tablet and the computer. The page has
## to turn both ways, and nothing on it or behind it may change. It needs no screen: --auto=scroll, --trade= for some trades.
## A page that a script opens and that is not named here fails, so that a new one is not forgotten.

## The pages of the windows that are opened below.
const OPENED := ["title", "settings", "lessons", "together", "tablet", "pause", "bins", "bag", "food", "shelf", "paper", "detector", "panel", "bench", "result", "day"]
## Pages that never hold a list: a question with a few buttons, or a form that is always shown whole.
const WHOLE := ["head", "set", "arms", "ladder", "laptop", "care", "phone", "wait"]
const PAN := 2.5

var t: Node
var game: Game
var w: Windows
var turned := {}                    # page -> how many places on it turned it


func _init(test: Node) -> void:
	t = test
	game = t.game
	w = game.windows


func call_() -> void:
	_names()
	# Small, with large words: there everything has more than it shows.
	t.get_window().size = Vector2i(1280, 720)
	GameState.ui_scale = 1.4
	GameState.save_settings()
	# Free roam first: it wants the truck the city begins with, and none that a trade has brought.
	var trades: Array = GameState.args.get("trade", ",".join([RoamCrew.ID, "signal"] + game.crews.keys())).split(",")
	if "signal" in trades:
		await _front()
	for id: String in trades:
		await _trade(id)
	if "signal" in trades:
		await _glass()
		await _city()
		for p: String in ["title", "credits", "settings Controls", "settings Graphics", "signal Guide", "phone Jobs", "phone Messages", "slate Guide", "computer Guide", "a long list"]:
			t.ok(turned.get(p, 0) > 0, "%s has more than it shows, and turns" % p)
	print("%d places on %d pages: %s" % [turned.values().reduce(func(a: int, b: int) -> int: return a + b, 0), turned.size(), turned])


## Every page that any script opens is one of those above.
func _names() -> void:
	var re := RegEx.create_from_string("show_\\(\"(\\w+)\"")
	var dirs := ["res://scripts"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for f in DirAccess.get_directories_at(d):
			if f != "tests":
				dirs.append(d + "/" + f)
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				for m in re.search_all(FileAccess.get_file_as_string(d + "/" + f)):
					t.ok(m.get_string(1) in OPENED + WHOLE, "%s opens the page \"%s\": add it to scroll_play.gd" % [f, m.get_string(1)])


func _front() -> void:
	await game.title()
	await over("title")
	for id: String in ["signal"] + game.crews.keys():
		w._asked = id
		w.show_("title")
		await over("trade " + id)
	w._credits()
	await over("credits")
	w._asked = ""
	w.show_("lessons")
	await over("lessons")
	w._was = "title"
	for p: Array in SettingsPage.PAGES:
		SettingsPage.page = p[0]
		w.show_("settings")
		await over("settings " + p[0])
	await _drops()
	w.show_("together")
	await over("together")


func _trade(id: String) -> void:
	w.show_("title")
	game.started = false
	GameState.trade = id
	if id == RoamCrew.ID:
		await game.free_roam()
	else:
		await game.begin("new" if id == "signal" else "practice")
	w.close()
	var work: Node = game.work
	if work.active.is_empty():
		if work.open.is_empty():
			work.fill(game.player.global_position)
		if not work.open.is_empty():
			work.take(work.open[0])
	var list: Array = game.crew.tabs() if game.crew else ["Jobs", "Map", "Parts", "Timing", "Office", "Guide"]
	for tab: String in list:
		w._tab = tab
		w.show_("tablet")
		await over("%s %s" % [id, tab])
	for p: String in ["pause", "bins"]:
		w.show_(p)
		await over("%s %s" % [id, p])
	var notes := []
	for i in 9:
		notes.append([-4, "Something that could have been done better, told in a sentence that is long enough to need two lines when words are large"])
	match id:
		"signal":
			for p: String in ["bag", "food", "shelf"]:
				w.show_(p)
				await over(p)
			w._site = game.signals.sites[0]
			for p: String in ["Signal plan", "Timing sheet", "Log book"]:
				w._paper_tab = p
				w.show_("paper")
				await over("paper " + p)
			for s: SignalSite in game.signals.sites:
				if not s.sensors.is_empty():
					w._site = s
					w.show_("detector")
					await over("detector")
					break
			w._day_done({"day": "Friday", "calls": 4, "stars": 17, "inspections": 2, "found": 1, "open": 3, "over": 40.0, "standing": 66.0, "on_call": true, "week": {"calls": 18, "stars": 80, "inspections": 6, "overdue": 4, "found": 2, "grant": 1800.0}})
			await over("day")
			w._result({"title": "A call", "site": game.signals.sites[0], "stars": 3, "total": 61, "notes": notes, "kind": "ls_open", "pay": 210.0, "parts": 120.0, "minutes": 33.0, "level": 1, "was": 0, "lesson": ""})
			await over("result")
		"fire":
			for p: String in FirePanel.PAGES:
				FirePanel.page = p
				w.panel(game.alarm.active.place.system)
				await over("fire panel " + p)
		"radio":
			var trade := game.crew as RadioTrade
			var b := RadioBench.for_radio(trade.world.net, trade.world.net.radios.keys()[0])
			trade._show(b)
			b.read_radio()
			await over("radio bench")
			for tab: String in RadioBench.PAGES:
				b.show_page(tab)
				await over("radio bench " + tab)
			trade._show(RadioBench.for_site(trade.world.net, "northwest", "sweep"))
			await over("radio bench sweep")
	w.close()
	work.give_up()


## The phone, the tablet and the computer at the shop, held as a player holds them.
func _glass() -> void:
	w.show_("title")
	game.started = false
	GameState.trade = "signal"
	await game.begin("practice")
	w.close()
	var had: Variant = GameState.args.get("devices")
	GameState.args["devices"] = "1"
	var d := game.devices
	await t.frames(10)
	w._tab = "Guide"
	w.show_("tablet")
	await t.frames(40)
	t.ok(d.slate.up, "the tablet is out")
	await over("slate Guide")
	w._tab = "Map"
	w.show_("tablet")
	await _zooms("the tablet", w._map, d.slate.screen)
	w.close()
	await t.frames(20)
	game.player.global_position = game.truck.global_position + Vector3(14, 0.2, 0)
	for i in 14:
		Phone.note("Dispatch", "A message that takes a line or two on a screen as narrow as this one.", 30000.0 + i)
	d.take_phone()
	await t.frames(40)
	for a: Array in [["", ""]] + Phone.APPS:
		if a[0] not in ["Camera", "Light"]:
			d.phone.show_app(a[0])
			await over("phone " + a[0])
	d.phone.show_app("Map")
	await _zooms("the phone", d.phone._page.find_children("*", "StreetMap", true, false)[0], d.phone.screen)
	# The way to a report, which is where it was missed.
	game.work.take(game.work.open[0])
	d.phone.show_app("Jobs")
	await over("phone Jobs")
	_long(d.phone._scroll(d.phone._page))
	await over("a long list")
	d.put_away()
	game.work.give_up()
	var pc := DeskPc.new()
	pc.game = game
	pc.position = game.player.global_position + Vector3(0, 1.0, -2)
	game.add_child(pc)
	await t.frames(3)
	d.sit(pc)
	await t.frames(60)
	w._tab = "Guide"
	w.show_("tablet")
	t.ok(w.into == pc.screen, "the pages are on the computer")
	await over("computer Guide")
	w.close()
	pc.queue_free()
	if had == null:
		GameState.args.erase("devices")
	await t.frames(3)


## A map comes closer and goes back, by two fingers and by the wheel, about what is under them.
func _zooms(what: String, m: StreetMap, s: TouchScreen) -> void:
	await t.frames(4)
	var at := m.get_global_rect().get_center() + Vector2(40, 30)
	var p := s.seen(at, game.player.cam) if s else at
	var here := m.get_global_transform().affine_inverse() * at
	var place := (here - m.size / 2.0) / m.scale_ + m.mid
	var was := m.scale_
	await pan(p, Vector2(0, -0.5))
	t.ok(m.scale_ > was and m.scale_ < was * 1.2, "two fingers bring the map on %s closer, by less than a turn of the wheel: %.4f from %.4f" % [what, m.scale_, was])
	t.ok(place.distance_to((here - m.size / 2.0) / m.scale_ + m.mid) < 1.0 / m.scale_, "and what is under them stays there")
	await pan(p, Vector2(0, 0.5))
	t.ok(is_equal_approx(m.scale_, was), "and goes back")
	await wheel(p, false)
	t.ok(is_equal_approx(m.scale_, was * 1.2), "the wheel does the same")
	await wheel(p, true)


## A list that drops down over a page turns too, and the page under it stays.
func _drops() -> void:
	SettingsPage.page = "Display"
	w._was = "title"
	w.show_("settings")
	await t.frames(4)
	var o: OptionButton = w._root.find_children("*", "OptionButton", true, false)[0]
	for i in 80:
		o.add_item("One more")
	o.show_popup()
	await t.frames(6)
	var pop := o.get_popup()
	var bar: Array = pop.find_children("*", "ScrollContainer", true, false)
	bar.append_array(pop.get_children(true).filter(func(n: Node) -> bool: return n is ScrollContainer))
	for n in pop.get_children(true):
		bar.append_array(n.find_children("*", "ScrollContainer", true, false))
		bar.append_array(n.get_children(true).filter(func(k: Node) -> bool: return k is ScrollContainer))
	t.ok(not bar.is_empty(), "a long choice drops down a list that scrolls")
	if not bar.is_empty():
		var c: ScrollContainer = bar[0]
		var at := Vector2(pop.position) + Vector2(pop.size) / 2.0
		await pan(at, Vector2(0, PAN))
		var once := c.scroll_vertical
		t.ok(once > 0, "two fingers turn it: %d" % once)
		await wheel(at, true)
		t.ok(c.scroll_vertical > once, "and the wheel: %d" % c.scroll_vertical)
	pop.hide()
	w.show_("title")
	await t.frames(3)


## One of everything that can stand on a page.
func _long(b: VBoxContainer) -> void:
	for i in 6:
		for c: Control in [Button.new(), LineEdit.new(), CheckBox.new(), OptionButton.new(), TextEdit.new()]:
			c.custom_minimum_size = Vector2(100, 44)
			b.add_child(c)


## With no page open the gesture is nobody's, and the wheel still chooses what is in the hands.
func _city() -> void:
	w.close()
	await t.frames(3)
	for k: String in Kit.stock.keys().slice(0, 3):
		Kit.load_up(k)
	var was := _behind()
	await pan(Vector2(300, 300), Vector2(0, PAN))
	t.ok(_behind() == was, "two fingers change nothing in the street: %s to %s" % [was, _behind()])
	await wheel(Vector2(300, 300), true)
	t.ok(Kit.chosen != was[0], "the wheel does")


func _behind() -> Array:
	return [Kit.chosen, Kit.tool, game.player.cam.fov if game.player.truck else 0.0]


# ---------------------------------------------------------------- one page

## Turns every list on the page that is open, from one of each kind of thing on it.
func over(what: String) -> void:
	await t.frames(4)
	var s: TouchScreen = null if w.over_all() else game.devices.screen()
	var root: Node = s.port if s else w._root
	for c: ScrollContainer in root.find_children("*", "ScrollContainer", true, false):
		if not is_instance_valid(c) or not c.is_visible_in_tree() or not Scrolling.more(c):
			continue
		for kind: String in _kinds(c):
			var before := _values(root) + _behind()
			for how: String in ["two fingers", "the wheel"]:
				var end := int(c.get_v_scroll_bar().max_value - c.get_v_scroll_bar().page)
				var q := _kinds(c).get(kind) as Control
				c.scroll_vertical = 0
				await t.frames(2)            # where things are is known once they are laid out again
				if q and q != c:
					c.scroll_vertical = int(q.get_global_rect().get_center().y - c.get_global_rect().get_center().y)
				await t.frames(2)
				var at := (q.get_global_rect() if q != c else Rect2(c.get_global_rect().position, Vector2(6.0, c.size.y))).intersection(c.get_global_rect()).get_center()
				var from := c.scroll_vertical
				var up := from > end / 2
				var p := s.seen(at, game.player.cam) if s else at
				if how == "two fingers":
					await pan(p, Vector2(0, -PAN if up else PAN))
				else:
					await wheel(p, not up)
				var to := c.scroll_vertical
				t.ok(to < from if up else to > from, "%s: %s over %s turns it %s: %d to %d of %d, at %s in %s, under it %s" % [what, how, kind, "up" if up else "down", from, to, end, at, c.get_global_rect(), (s.port if s else t.get_viewport()).gui_get_hovered_control()])
				if how == "two fingers" and to > 0 and to < end:
					await pan(p, Vector2(0, PAN if up else -PAN))
					t.ok(absi(c.scroll_vertical - from) <= 1, "%s: and back, over %s: %d for %d" % [what, kind, c.scroll_vertical, from])
			t.ok(_values(root) + _behind() == before, "%s: over %s nothing else changes" % [what, kind])
			turned[what] = turned.get(what, 0) + 1
	await _stick(what, s, root)


## The right stick of a controller turns the page wherever the marked button is, on the list or above it.
func _stick(what: String, s: TouchScreen, root: Node) -> void:
	var c := Scrolling.list_of((s.port if s else t.get_viewport()).gui_get_focus_owner(), root)
	if c == null:
		return
	c.scroll_vertical = 0
	await t.frames(2)
	for v: float in [1.0, 0.0]:
		var e := InputEventJoypadMotion.new()
		e.axis = JOY_AXIS_RIGHT_Y
		e.axis_value = v
		Input.parse_input_event(e)
		for i in 60:
			await t.frames(1)
			if v == 0.0 or c.scroll_vertical > 0:
				break
	t.ok(c.scroll_vertical > 0, "%s: the right stick of a controller turns it" % what)
	Pad.on = false


## The first thing of each kind in the list, and the list itself for its bare edge.
func _kinds(c: ScrollContainer) -> Dictionary:
	var out := {"the bare page": c}
	for q: Control in c.find_children("*", "Control", true, false):
		if q.is_visible_in_tree() and not q is Container and not q is ScrollBar and q.size.x >= 6.0 and q.size.y >= 6.0 and not out.has(q.get_class()):
			out[q.get_class()] = q
	return out


## Whatever the wheel could have changed on the page.
func _values(root: Node) -> Array:
	var out := []
	for c in root.find_children("*", "Control", true, false):
		if c is Slider or c is SpinBox:
			out.append(c.value)
		elif c is OptionButton:
			out.append(c.selected)
	return out


func _put(e: InputEvent, at: Vector2) -> void:
	e.position = t.get_viewport().get_screen_transform() * at
	if e is InputEventMouse:
		e.global_position = e.position
	Input.parse_input_event(e)


func pan(at: Vector2, by: Vector2) -> void:
	var e := InputEventPanGesture.new()
	e.delta = by
	_put(e, at)
	await t.frames(2)


func wheel(at: Vector2, down: bool) -> void:
	for on: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		e.pressed = on
		_put(e, at)
	await t.frames(2)
