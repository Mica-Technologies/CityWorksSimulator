class_name HourPlay
extends RefCounted
## What somebody meets in their first hour, outside the trades: the menus by keyboard and controller, every page at every
## size, the first steps, and what lies over the view. It needs no screen: --auto=hour, with --only= for some parts.

const ALL := "music,settings,career,pages,leaving,pad,letters,glass,mouse,map,cues,captions,first,words,cost,hud"
const SIZES := [[1600, 900, 1.0], [1600, 900, 1.6], [1280, 720, 1.0], [1280, 720, 1.4], [1280, 720, 1.6], [3840, 2160, 1.0]]

var t: Node                         # the play test, whose tools this uses
var game: Game
var w: Windows


func _init(test: Node) -> void:
	t = test
	game = t.game
	w = game.windows


func call_() -> void:
	var from := Time.get_ticks_msec()
	await game.title()
	print("%s behind the front page after %d ms" % [game._scene, Time.get_ticks_msec() - from])
	for part: String in (ALL + ",music_gone").split(","):
		if part in GameState.args.get("only", ALL).split(","):
			print("-- ", part)
			await call("_" + part)
	sized(1600, 900, 1.0)


func ok(c: bool, what: String) -> void:
	t.ok(c, what)


func sized(x: int, y: int, words: float) -> void:
	t.get_window().size = Vector2i(x, y)
	GameState.ui_scale = words
	GameState.save_settings()


func focus() -> Control:
	return t.get_viewport().gui_get_focus_owner()


func button(text: String, root: Node = w) -> Button:
	for b: Button in root.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree() and not b.is_queued_for_deletion():
			return b
	ok(false, "there is a button %s" % text)
	return null


func press(text: String) -> void:
	var b := button(text)
	if b:
		b.grab_focus()
		await t.key(KEY_ENTER)
		await t.frames(3)


# ---------------------------------------------------------------- the music

## Under the front page and its pages, another for each scene, off when it is turned off, and gone once somebody plays.
func _music() -> void:
	var m := game.music
	ok(m.player != null and m.player.playing and m.player.bus == &"Music", "there is music on the front page")
	ok(m.player.stream.loop and m.player.stream.get_length() > 120.0, "which goes round: %.1f s" % m.player.stream.get_length())
	await _secs(MenuMusic.IN + 0.3)
	ok(absf(m.player.volume_db - MenuMusic.LEVEL) < 0.1, "it has come up softly: %.1f dB" % m.player.volume_db)
	w._was = "title"
	SettingsPage.page = "Sound"
	w.show_("settings")
	await t.frames(3)
	ok(m.player != null and m.player.playing, "it goes on in the settings")
	var row := w._root.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "Music")
	ok(row.size() == 1, "which have a slider for it")
	if row.size() == 1:
		var s := row[0].get_parent().find_children("*", "HSlider", true, false)[0] as HSlider
		var bus := AudioServer.get_bus_index("Music")
		var p := m.player
		s.value = s.min_value
		ok(m.player == null and not p.playing, "all the way down it stops, and does not play on unheard")
		ok(AudioServer.get_bus_volume_db(bus) < -70.0, "and its bus is shut")
		s.value = -12.0
		ok(m.player != null and m.player.playing and is_equal_approx(AudioServer.get_bus_volume_db(bus), -12.0), "up again, it plays")
		s.value = GameState.fresh.music_db
	SettingsPage.page = "Display"
	w.show_("title")
	await t.frames(2)
	for q: Array in [[4, "night"], [5, "morning"], [10, "morning"], [11, "day"], [17, "day"], [18, "night"], [0, "night"]]:
		ok(TitleView.by_clock(q[0]) == q[1], "at %d o'clock it is %s: %s" % [q[0], q[1], TitleView.by_clock(q[0])])
	# Each scene there is, picked in the settings with the menu open.
	var count: Node = load("res://scripts/tests/shots.gd").new()
	count.main = game.main
	for i: int in [1, 3, 2]:
		var name_: String = TitleView.SCENES.keys()[i - 1]
		var c: Dictionary = TitleView.SCENES[name_]
		var was := m.player
		var from := Time.get_ticks_msec()
		GameState.title_scene = i
		GameState.save_settings()
		if name_ != "day":
			ok(m.player != was and was.playing and m.player.playing and m.player.stream.resource_path.get_file() == c.music + ".ogg", "%s: its music comes while the other goes" % name_)
		while game._shade and Time.get_ticks_msec() - from < 40000:
			await t.frames(1)
		var took := Time.get_ticks_msec() - from
		await _secs(0.3)
		ok(game._shade == null and w.open_ == "title", "%s: the picture is there, and the menu still" % name_)
		ok(absf(game.main.sky.hour - c.hour) < 0.1 and game._show.d.district in c["in"], "%s: %.2f o'clock, %s" % [name_, game.main.sky.hour, game._show.d.district])
		ok(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("City")), GameState.city_db + c.street), "%s: the street is as loud as it should be" % name_)
		var cars: Traffic = game.main.traffic
		print("%s: %s, score %.1f, %d ms with the fade, %d cars" % [name_, game._show.d.name, game._view.score, took, cars.cars.size()])
		if GameState.args.has("tally"):
			for k in 60:
				await t.frames(1)
			while Plain.busy():
				await t.frames(1)
			var n: int = count._tally("title " + name_, game.player.cam)
			ok(n < 1650, "%s: %d thousand triangles" % [name_, n])
		await t.pic("title_" + name_)
	count.free()
	# Two picks in a row: the last one counts.
	GameState.title_scene = 3
	GameState.save_settings()
	await t.frames(4)
	GameState.title_scene = 1
	GameState.save_settings()
	var since := Time.get_ticks_msec()
	while game._shade and Time.get_ticks_msec() - since < 40000:
		await t.frames(1)
	ok(game._shade == null and game._scene == "morning" and absf(game.main.sky.hour - 6.75) < 0.1 and game._show.d.district in TitleView.SCENES.morning["in"], "picked twice, the last one is shown: %s, %.2f" % [game._scene, game.main.sky.hour])
	GameState.title_scene = 0
	GameState.save_settings()
	while game._shade:
		await t.frames(1)


func _secs(n: float) -> void:
	await t.get_tree().create_timer(n).timeout


## In a game that has begun. This part ends the front page, so it has to be the last that is asked for.
func _music_gone() -> void:
	var m := game.music
	# Right in the middle of a change of scene.
	GameState.title_scene = 3
	GameState.save_settings()
	await t.frames(3)
	ok(m.player != null, "there is music before the game begins")
	await game.begin("practice")
	ok(m.player == null, "it goes when a game begins")
	await _secs(MenuMusic.OUT + 0.3)
	ok(m.get_child_count() == 0, "and has stopped")
	ok(absf(game.main.sky.hour - 10.0) < 0.2 and game._shade == null and GameState.street == 0.0, "work begins at ten, whatever the front page showed: %.2f" % game.main.sky.hour)
	w.show_("pause")
	await t.frames(3)
	ok(m.get_child_count() == 0, "the pause page has none either")
	w.close()
	GameState.title_scene = 0


# ---------------------------------------------------------------- the settings

func _settings() -> void:
	w._was = "title"
	SettingsPage.page = "Controls"
	w.show_("settings")
	await t.frames(3)
	# A key that is waited for is forgotten when the player goes elsewhere.
	await press("L")
	ok(button("Press a key") != null, "the flashlight waits for its new key")
	# By mouse: with the keyboard, Enter would be the new key.
	button("Sound").pressed.emit()
	await t.frames(3)
	await t.key(KEY_K)
	ok(Keys.of("torch") == KEY_L, "a key pressed on another page changes nothing: %s" % Keys.title("torch"))
	# After a change the keyboard is where it was, not back at the top.
	await press("Controls")
	await press("L")
	await t.key(KEY_K)
	await t.frames(3)
	ok(Keys.of("torch") == KEY_K, "the flashlight has a new key")
	ok(focus() is Button and (focus() as Button).text == "K", "and the keyboard is still on it: %s" % focus())
	GameState.binds = {}
	GameState.save_settings()
	await press("Graphics")
	var o := w._root.find_children("*", "OptionButton", true, false)[0] as OptionButton
	o.grab_focus()
	o.select(2)
	o.item_selected.emit(2)
	await t.frames(4)
	ok(GameState.quality == 2 and focus() is OptionButton, "after another preset the keyboard is on the presets: %s" % focus())
	Graphics.choose(1)
	GameState.save_settings()
	w.show_("title")
	await t.frames(2)


# ---------------------------------------------------------------- the front page

func _career() -> void:
	w._asked = "water"
	w.show_("title")
	w._confirm_new()
	await t.frames(3)
	ok(focus() is Button and (focus() as Button).text == "Keep my career", "the keyboard starts on the safe answer: %s" % focus())
	await t.key(KEY_ESCAPE)
	await t.frames(3)
	ok(w._asked == "water" and w.open_ == "title" and focus() != null, "Escape goes back to the trade, not past it")
	w._asked = ""
	w.show_("title")
	await t.frames(2)


# ---------------------------------------------------------------- every page at every size

func _pages() -> void:
	for size: Array in SIZES:
		sized(size[0], size[1], size[2])
		await t.frames(3)
		w._was = "title"
		for id: String in ["signal", "fire", "engine", "bus"]:
			w._asked = id
			w.show_("title")
			await fits("trade " + id, size)
		w._confirm_new()
		await fits("confirm", size)
		w.show_("lessons")
		await fits("lessons", size)
		w._credits()
		await fits("credits", size)
		w._asked = ""
		for p: Array in SettingsPage.PAGES:
			SettingsPage.page = p[0]
			w.show_("settings")
			await fits("settings " + p[0], size)
		await _company(size)
	sized(1600, 900, 1.0)
	await game.begin("new")
	for size: Array in SIZES:
		sized(size[0], size[1], size[2])
		await t.frames(3)
		for tab: String in ["Jobs", "Map", "Parts", "Timing", "Office", "Guide"]:
			w._tab = tab
			w.show_("tablet")
			await fits("tab " + tab, size)
		for p: String in ["bins", "bag", "food", "shelf", "pause", "lessons"]:
			w.show_(p)
			await fits(p, size)
		if game.jobs.active.is_empty():
			game.jobs.take(game.jobs.open[0])
		w.show_("pause")
		await fits("pause on a call", size)
		w._day_done({"day": "Friday", "calls": 4, "stars": 17, "inspections": 2, "found": 1, "open": 3, "over": 40.0, "standing": 66.0, "on_call": true, "week": {"calls": 18, "stars": 80, "inspections": 6, "overdue": 4, "found": 2, "grant": 1800.0}})
		await fits("day", size)
		var notes := []
		for i in 9:
			notes.append([-4, "Something that could have been done better, told in a sentence that is long enough to need two lines when words are large"])
		w._result({"title": "A call", "site": game.jobs.active.site, "stars": 3, "total": 61, "notes": notes, "kind": "ls_open", "pay": 210.0, "parts": 120.0, "minutes": 33.0, "level": 1, "was": 0, "lesson": ""})
		await fits("result", size)
		w.weathered({"count": 6, "minutes": 95, "stars": 3, "total": 66, "notes": notes, "pay": 340.0})
		await fits("storm", size)
	sized(1600, 900, 1.0)
	w.close()


## The page of a company with as many in it as there can be.
func _company(size: Array) -> void:
	var was := [Party.on, Party.host, Party.joined, Party.who]
	w.show_("together")
	await fits("together", size)
	Party.on = true
	Party.host = true
	Party.joined = true
	Party.who = {}
	for i in 8:
		Party.who[i + 1] = {"name": "Technician %d" % (i + 1), "trade": "water"}
	w.show_("together")
	await fits("together with eight", size)
	Party.on = was[0]
	Party.host = was[1]
	Party.joined = was[2]
	Party.who = was[3]


## The page is on the screen with all that is in it, or in something that scrolls, and the keyboard is on it.
func fits(what: String, size: Array) -> void:
	await t.frames(4)
	var name_ := "%s at %d x %d, words %d%%" % [what, size[0], size[1], roundi(size[2] * 100.0)]
	var room: Rect2 = t.get_viewport().get_visible_rect().grow(1.0)
	ok(focus() != null, "%s: the keyboard has a place to start" % name_)
	for c: Control in w._root.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and (c is PanelContainer or c is Button or c is Label and (c as Label).text != "") and not t._scrolled(c) and not room.encloses(c.get_global_rect()):
			ok(false, "%s: %s is not on the screen, %s of %s" % [name_, str(c.get("text")).left(30) if not c is PanelContainer else "the page", c.get_global_rect(), room.size])
			return
	t.checks += 1


# ---------------------------------------------------------------- leaving the game

func _leaving() -> void:
	sized(1600, 900, 1.0)
	w.show_("title")
	game.started = false
	GameState.trade = "signal"
	await game.begin("practice")
	w.show_("pause")
	await t.frames(3)
	ok(button("Exit to main menu") != null and button("Quit") != null, "practice keeps nothing, and the pause page doesn't say it does")
	w.close()
	# A disk that is full: the game stays open and says so.
	Saves._trouble = "The disk is full."
	w.show_("pause")
	w._leave(true)
	await t.frames(3)
	ok(button("Try again") != null and button("Leave without saving") != null and focus() is Button and (focus() as Button).text == "Try again", "a save that failed stops the game from closing")
	await press("Go back to the game")
	ok(w.open_ == "pause", "and the way back is the pause page: %s" % w.open_)
	# The host is told who would be cut off.
	var was := [Party.on, Party.host, Party.who]
	Party.on = true
	Party.host = true
	Party.who = {1: {"name": "One", "trade": "water"}, 2: {"name": "Two", "trade": "water"}}
	w._leave(true)
	await t.frames(3)
	ok(focus() is Button and (focus() as Button).text == "Stay", "a host with company is asked first: %s" % focus())
	Party.on = was[0]
	Party.host = was[1]
	Party.who = was[2]
	w.close()


# ---------------------------------------------------------------- with a controller

func tilt(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
	await t.frames(3)


func push(b: JoyButton, down := true, up := true) -> void:
	for on: bool in [true, false]:
		if (on and down) or (not on and up):
			var e := InputEventJoypadButton.new()
			e.button_index = b
			e.pressed = on
			Input.parse_input_event(e)
			await t.frames(3)


func _pad() -> void:
	sized(1600, 900, 1.0)
	game.started = false
	w._asked = ""
	w.show_("title")
	await t.frames(4)
	var first := focus()
	await push(JOY_BUTTON_DPAD_DOWN)
	ok(focus() != null and focus() != first, "the D-pad moves along the front page")
	# Into the settings, through their pages, and out again.
	button("Settings").grab_focus()
	await push(JOY_BUTTON_A)
	await t.frames(3)
	ok(w.open_ == "settings", "A presses the marked button: %s" % w.open_)
	var page := SettingsPage.page
	await push(JOY_BUTTON_RIGHT_SHOULDER)
	await t.frames(3)
	ok(SettingsPage.page != page, "a shoulder button turns to the next page of the settings")
	await push(JOY_BUTTON_B)
	await t.frames(3)
	ok(w.open_ == "title", "B goes back: %s" % w.open_)
	# Out in the street.
	GameState.trade = "signal"
	await game.begin("practice")
	w.close()
	await t.frames(5)
	var p := game.player
	ok(Pad.on and Keys.title("use") == "A" and Keys.fill("{move}") == "Left stick", "prompts name the buttons: %s, %s" % [Keys.title("use"), Keys.fill("{move}")])
	await push(JOY_BUTTON_START)
	ok(w.open_ == "pause", "Menu pauses")
	await push(JOY_BUTTON_B)
	await t.frames(3)
	ok(w.open_ == "", "and B goes on playing: %s" % w.open_)
	await tilt(JOY_AXIS_LEFT_Y, -0.6)
	var half := Input.get_axis("back", "forward")
	ok(half > 0.2 and half < 0.8, "half a stick is half as fast: %.2f" % half)
	await push(JOY_BUTTON_START)
	await t.frames(3)
	ok(not Input.is_action_pressed("forward"), "nobody walks on while a page is open")
	await push(JOY_BUTTON_B)
	await tilt(JOY_AXIS_LEFT_Y, 0.0)
	ok(not Input.is_action_pressed("forward"), "letting go of the stick stops")
	ok(not game.pad.is_processing(), "and a controller at rest costs nothing")
	# The view turns: what goes out is a move of the mouse.
	var seen := Seen.new()
	t.get_tree().root.add_child(seen)
	await tilt(JOY_AXIS_RIGHT_X, 1.0)
	await tilt(JOY_AXIS_RIGHT_X, 0.0)
	ok(seen.moved.x > 1.0 and absf(seen.moved.y) < 0.01, "the right stick turns the view: %s" % seen.moved)
	seen.queue_free()
	# Tools, light, tablet.
	var tool: String = Kit.tool
	await push(JOY_BUTTON_RIGHT_SHOULDER)
	ok(Kit.tool != tool, "a shoulder button takes the next tool")
	await push(JOY_BUTTON_BACK)
	await t.frames(3)
	ok(w.open_ == "tablet" or game.devices.busy(), "View brings out the tablet")
	await push(JOY_BUTTON_B)
	await t.frames(4)
	ok(not w.busy(), "and B puts it away")
	# The wheel.
	game.truck.get_in(p)
	await t.frames(3)
	await tilt(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	ok(Input.get_axis("back", "forward") > 0.9 and Keys.title("forward") == "RT", "the right trigger drives: %s" % Keys.title("forward"))
	await tilt(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	game.truck.speed = 0.0
	await push(JOY_BUTTON_A)
	ok(p.truck == null, "A gets out")
	# Every key of every trade can be reached: by a button, or on the list.
	for id: String in ["signal"] + game.crews.keys():
		var was := game.trade
		game.trade = id
		var list: Array = game.pad.rest().map(func(a: Array) -> String: return a[0])
		for a: Array in Keys.LIST:
			if a[2] in ["Working", "Tablet and help"] + Pad.OWN.get(id, []):
				ok(a[0] in list or Pad.title(a[0]) != Pad.called(Pad.MORE), "%s: %s can be reached with a controller" % [id, a[0]])
		game.trade = was
	for g: String in Keys.VEHICLES + [Keys.BY_HAND, Keys.DESK]:
		ok(Pad.OWN.values().any(func(l: Array) -> bool: return g in l), "the keys of the group %s belong to a trade" % g)
	# The list: something on it works, for as long as the button is held.
	await push(JOY_BUTTON_DPAD_DOWN)
	ok(game.pad._panel.visible, "the D-pad down opens the list of everything else")
	game.pad._row = game.pad._rows.map(func(a: Array) -> String: return a[0]).find("talk")
	if game.pad._row < 0:
		game.pad._row = game.pad._rows.map(func(a: Array) -> String: return a[0]).find("snack")
	var what: String = game.pad._rows[game.pad._row][0]
	await push(JOY_BUTTON_A, true, false)
	ok(Input.is_action_pressed(what), "A holds %s" % what)
	await push(JOY_BUTTON_A, false, true)
	ok(not Input.is_action_pressed(what), "and lets go of it")
	await push(JOY_BUTTON_B)
	ok(not game.pad._panel.visible, "B closes the list")
	# Pulled out in the middle of it.
	Input.joy_connection_changed.emit(0, false)
	await t.frames(3)
	ok(w.open_ == "pause" and not Pad.on, "a controller that comes loose pauses the game")
	w.close()
	await push(JOY_BUTTON_DPAD_UP)
	await t.key(KEY_L)
	ok(not Pad.on and Keys.title("use") == "E", "a key on the keyboard brings back the names of the keys")


# ---------------------------------------------------------------- writing with a controller

## Types with the keys on the screen: goes to each letter by the D-pad and presses A.
func write(text: String) -> void:
	var b := game.pad.board
	for c in text:
		var want := "Space" if c == " " else c
		for y in b._keys.size():
			for i in b._keys[y].size():
				if (b._keys[y][i][3] as Label).text.to_lower() == want.to_lower():
					for n in 12:
						if b.at.y == y:
							break
						await push(JOY_BUTTON_DPAD_DOWN)
					for n in 12:
						if b._key_at(b.at.x, y) == i:
							break
						await push(JOY_BUTTON_DPAD_RIGHT)
		await push(JOY_BUTTON_A)


func _letters() -> void:
	sized(1002, 564, 1.0)
	game.started = false
	w._asked = ""
	w.show_("title")
	var was := [Party.name_, GameState.net_name, Party.on]
	w.show_("together")
	await t.frames(4)
	Pad.on = false
	await push(JOY_BUTTON_DPAD_DOWN)
	var b := game.pad.board
	var field := w._root.find_children("*", "LineEdit", true, false)[0] as LineEdit
	field.text = ""
	field.grab_focus()
	await t.frames(2)
	ok(not b.visible, "going past a field with the D-pad doesn't open the keys")
	await push(JOY_BUTTON_A)
	ok(b.visible and b.edit == field, "A on a field brings up the keys")
	ok(t.get_viewport().get_visible_rect().encloses(b._panel.get_global_rect()), "all of them are on the screen at 1002 x 564: %s" % b._panel.get_global_rect())
	await write("bo 7")
	ok(field.text == "Bo 7" and Party.name_ == "Bo 7", "a name can be written, and is taken: %s, %s" % [field.text, Party.name_])
	await push(JOY_BUTTON_X)
	ok(field.text == "Bo ", "X takes the last letter away: '%s'" % field.text)
	await push(JOY_BUTTON_B)
	await t.frames(2)
	ok(not b.visible and w.open_ == "together" and focus() == field, "B closes the keys and nothing else")
	# Whatever else is on the page can still be reached.
	await push(JOY_BUTTON_DPAD_DOWN)
	ok(focus() != field, "and the D-pad goes on to the rest of the page")
	# The address, which starts with a figure.
	var other := w._root.find_children("*", "LineEdit", true, false)[1] as LineEdit
	other.grab_focus()
	await push(JOY_BUTTON_A)
	await write("10.0")
	ok(other.text == "10.0", "an address can be written: %s" % other.text)
	# A key on the keyboard: whoever has one doesn't need these.
	await t.key(KEY_SHIFT)
	ok(not b.visible and other.text == "10.0", "a real keyboard puts them away and keeps what is written")
	Party.name_ = was[0]
	GameState.net_name = was[1]
	GameState.save_settings()
	# A message to the others, from the street.
	sized(1600, 900, 1.0)
	GameState.trade = "signal"
	await game.begin("practice")
	w.close()
	Party.on = true
	var sent := []
	var hear := func(_from: String, text: String, kind: String) -> void: if kind == "chat": sent.append(text)
	Party.said.connect(hear)
	await push(JOY_BUTTON_DPAD_DOWN)
	game.pad._row = game.pad._rows.map(func(a: Array) -> String: return a[0]).find("chat")
	await push(JOY_BUTTON_A)
	await t.frames(2)
	ok(b.visible and not game.pad._panel.visible, "a message to the others opens the keys")
	var at := game.player.global_position
	await tilt(JOY_AXIS_LEFT_Y, -1.0)
	ok(not Input.is_action_pressed("forward"), "nobody walks while writing")
	await tilt(JOY_AXIS_LEFT_Y, 0.0)
	await write("ok")
	var line: LineEdit = game.together._line
	ok(line.text == "Ok", "it is written into the line: %s" % line.text)
	await push(JOY_BUTTON_B)
	await t.frames(2)
	ok(not line.visible and not b.visible and not game.player.frozen, "B gives it up, and the player can move again")
	ok(game.player.global_position.distance_to(at) < 0.5, "and nobody has gone anywhere")
	# Once more, and off it goes.
	await push(JOY_BUTTON_DPAD_DOWN)
	await push(JOY_BUTTON_A)
	await t.frames(2)
	await write("hi")
	await push(JOY_BUTTON_START)
	await t.frames(2)
	ok(not line.visible and not b.visible and not game.player.frozen, "Menu sends it and closes")
	ok("Hi" in sent, "and the others get it: %s" % [sent])
	Party.said.disconnect(hear)
	Party.on = was[2]
	Pad.on = false


# ---------------------------------------------------------------- a screen in the hand

## Where something on a screen in the hand is in the view.
func seen_at(s: TouchScreen, c: Control) -> Vector2:
	var p := c.get_global_rect().get_center() / Vector2(s.logical)
	return game.player.cam.unproject_position(s.global_transform * Vector3((p.x - 0.5) * s.size_m.x, (0.5 - p.y) * s.size_m.y, 0.0))


## Steers the pointer to a place with the left stick, as somebody would: fast from afar, slowly close by.
func steer(to: Vector2) -> bool:
	for i in 900:
		var off: Vector2 = to - (game.pad._at if game.pad._at != Vector2.INF else t.get_viewport().get_visible_rect().size / 2.0)
		if off.length() < 5.0 and game.pad._at != Vector2.INF:
			break
		var v := off.normalized() * clampf(off.length() / 220.0, 0.38, 1.0)
		for k: Array in [[JOY_AXIS_LEFT_X, v.x], [JOY_AXIS_LEFT_Y, v.y]]:
			var e := InputEventJoypadMotion.new()
			e.axis = k[0]
			e.axis_value = k[1]
			Input.parse_input_event(e)
		await t.get_tree().process_frame
	await tilt(JOY_AXIS_LEFT_X, 0.0)
	await tilt(JOY_AXIS_LEFT_Y, 0.0)
	return game.pad._at != Vector2.INF and game.pad._at.distance_to(to) < 12.0


func on_glass(s: TouchScreen, text := "") -> Button:
	for b: Button in s.port.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion() and Rect2(Vector2.ZERO, s.logical).encloses(b.get_global_rect()) and (text == "" or b.text == text):
			return b
	return null


## The pointer goes over the screen that is held up, and presses what is under it.
func _glass() -> void:
	sized(1600, 900, 1.0)
	w.show_("title")
	game.started = false
	GameState.trade = "signal"
	await game.begin("practice")
	w.close()
	var had: Variant = GameState.args.get("devices")
	GameState.args["devices"] = "1"
	var d := game.devices
	for what: String in ["tablet", "phone"]:
		if what == "phone":
			game.player.global_position = game.truck.global_position + Vector3(14, 0.2, 0)
		else:
			game.truck.get_in(game.player)
		await t.frames(5)
		await push(JOY_BUTTON_BACK)
		await t.frames(20)
		var s := d.screen()
		ok(s != null and (d.slate.up if what == "tablet" else d.phone.up), "View brings out the %s" % what)
		if s == null:
			continue
		# By the D-pad: something is marked on the glass, and it moves.
		await push(JOY_BUTTON_DPAD_DOWN)
		var was: Control = s.port.gui_get_focus_owner()
		ok(was != null, "%s: the D-pad marks something on it" % what)
		await push(JOY_BUTTON_DPAD_RIGHT)
		await push(JOY_BUTTON_DPAD_DOWN)
		ok(s.port.gui_get_focus_owner() != was, "%s: and goes on from there" % what)
		# By the stick.
		var b := on_glass(s, "Guide" if what == "tablet" else "")
		ok(b != null, "%s: there is a button on it" % what)
		if b:
			var hit := [false]
			b.pressed.connect(func() -> void: hit[0] = true)
			ok(await steer(seen_at(s, b)), "%s: the stick takes the pointer to a button" % what)
			await push(JOY_BUTTON_A)
			await t.frames(3)
			ok(hit[0], "%s: and A presses what is under it" % what)
		for i in 6:
			if not game.windows.busy():
				break
			await push(JOY_BUTTON_B)
			await t.frames(20)
		ok(not game.windows.busy(), "%s: B puts it away" % what)
		if game.player.truck:
			game.truck.speed = 0.0
			game.truck.get_out()
	if had == null:
		GameState.args.erase("devices")
	Pad.on = false


# ---------------------------------------------------------------- the buttons of the mouse

func _click(b: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)
	await t.frames(3)


func _mouse() -> void:
	sized(1600, 900, 1.0)
	game.started = false
	Pad.on = false
	w._was = "title"
	SettingsPage.page = "Controls"
	w.show_("settings")
	await t.frames(3)
	await press("L")
	await _click(MOUSE_BUTTON_XBUTTON1, true)
	await _click(MOUSE_BUTTON_XBUTTON1, false)
	ok(Keys.title("torch") == "Mouse 4", "a side button of the mouse can be the flashlight: %s" % Keys.title("torch"))
	w.show_("title")
	GameState.trade = "signal"
	await game.begin("practice")
	w.close()
	await t.frames(3)
	await _click(MOUSE_BUTTON_XBUTTON1, true)
	ok(Input.is_action_pressed("torch"), "and works for as long as it is held")
	await _click(MOUSE_BUTTON_XBUTTON1, false)
	ok(not Input.is_action_pressed("torch"), "and lets go")
	ok(Keys.taken(Keys.of("torch"), "siren") == "torch", "a second use of it is pointed out")
	GameState.binds = {}
	GameState.save_settings()
	ok(Keys.title("torch") == "L", "and it can be put back")


# ---------------------------------------------------------------- what is told by color

## Whatever a color says is said by a shape or a letter too.
func _cues() -> void:
	ok(TimeSpace.GREEN_TALL > TimeSpace.RED_TALL * 2.0, "on the timing page green is a thick line and red a thin one")
	var bent := StreetMap.dashes(PackedVector2Array([Vector2.ZERO, Vector2(10, 0), Vector2(10, 30)]), 8.0)
	ok(bent.size() == 6 and bent[2] == Vector2(10, 6), "a line is cut into dashes that run on round a bend: %s" % bent)
	for id: String in ["snow", "sanitation", "water"]:
		if not game.crews.has(id):
			continue
		w.show_("title")
		game.started = false
		GameState.trade = id
		await game.begin("practice")
		w.close()
		var work: Crew = game.crews[id]
		work.take(work.make({"snow": "storm", "sanitation": "trash", "water": work.kinds().keys()[0]}[id]))
		await t.frames(5)
		var looks := {}              # color -> how it is drawn
		if id == "snow":
			# One street plowed, one plowed and salted, and the rest as they were.
			for i in 2:
				var street: Variant = work.route.field.street(work.route.streets[i].e)
				street.loose.fill(0.0)
				street.pack.fill(0.0)
				street.dose.fill(120.0 * i)
			for q: Array in work.ribbons():
				looks.get_or_add(q[1], {})[str(q[2]) if q.size() > 2 else ""] = true
			ok(looks.size() == 3, "to plow, to salt and done are three colors: %s" % looks)
		if id == "sanitation":
			var n := 0
			for s: Variant in work.route.stops if work.route else []:
				match n:
					0: s.done = true
					1: s.missed = true
				n += 1
			for m: Array in work.marks():
				looks.get_or_add(m[2], {})[str(m[3]) if m.size() > 3 else ""] = true
			ok(n < 3 or looks.size() >= 3, "done, missed and still to do are three colors: %s" % looks)
		if id == "water":
			# Beside a valve, which the call may be a long way from.
			game.player.global_position = game.crew.spot(work.active).at
			var v: int = work.net.valves_near(game.player.global_position, 2000.0)[0]
			game.player.global_position = work.net.valve_at(v)
			var before: float = work.net.opening(v)
			for to: float in [0.0, 0.5, 1.0]:
				work.net.turn(v, to)
				for m: Array in work.marks():
					looks.get_or_add(m[2], {})[str(m[3]) if m.size() > 3 else ""] = true
			work.net.turn(v, before)
			ok(looks.size() >= 3, "open, partly open and shut are three colors: %s" % looks)
		var seen := {}
		for c: Color in looks:
			for how: String in looks[c]:
				if how != "":
					ok(not seen.has(how) or seen[how] == c, "%s: one shape, one meaning: %s" % [id, how])
				elif seen.has(""):
					ok(false, "%s: %s and %s are told apart by nothing but color" % [id, seen[""], c])
				seen[how] = c
		ok(not seen.is_empty(), "%s: there is something to tell apart" % id)
		work.give_up()


# ---------------------------------------------------------------- what is said, in words

func _captions() -> void:
	w.show_("title")
	game.started = false
	GameState.trade = "signal"
	await game.begin("practice")
	w.close()
	var air := game.air
	var others: Array = [air, air.desk, air.radio].filter(func(n: Node) -> bool: return n.is_processing())
	for n: Node in others:
		n.set_process(false)             # nobody else speaks meanwhile
	air._caption("City works", "Dispatch", "Signal 4, there's a light out at Main and Elm.", 1.0)
	air.radio.finished.emit()
	await t.get_tree().create_timer(0.3).timeout
	ok(air._box.modulate.a > 0.95, "the words stay a moment after the voice: %.2f" % air._box.modulate.a)
	air._caption("City works", "Signal 4", "On my way.", 1.0)
	await t.get_tree().create_timer(1.2 * GameState.toast_time + 1.2).timeout
	ok(air._box.modulate.a > 0.95 and "way" in air._text.text, "an answer that follows at once isn't faded out with the question: %.2f, %s" % [air._box.modulate.a, air._text.text])
	air.radio.finished.emit()
	await t.get_tree().create_timer(1.2 * GameState.toast_time + 1.2).timeout
	ok(air._box.modulate.a < 0.05, "and when all is said they go")
	for n: Node in others:
		n.set_process(true)


# ---------------------------------------------------------------- the map

func _map() -> void:
	Pad.on = false
	game.started = false
	w.show_("title")
	GameState.trade = "signal"
	await game.begin("practice")
	w._tab = "Map"
	w.show_("tablet")
	await t.frames(4)
	var m := t.get_tree().root.find_children("*", "StreetMap", true, false)
	var map: StreetMap = w._map if w._map else (m[0] if not m.is_empty() else null)
	ok(map != null and map.focus_mode == Control.FOCUS_ALL, "the keyboard can go to the map")
	map.grab_focus()
	await t.frames(2)
	var at := map.mid
	await t.key(KEY_RIGHT)
	ok(map.mid.x > at.x, "an arrow key moves it: %s to %s" % [at, map.mid])
	var k := map.scale_
	await t.key(KEY_EQUAL)
	ok(map.scale_ > k, "plus brings it closer")
	map.centre(game.signals.sites[3].at)
	await t.key(KEY_ENTER)
	ok(map.chosen == game.signals.sites[3], "Enter picks the signal in the middle")
	await t.key(KEY_TAB)
	w.close()


class Seen extends Node:
	var moved := Vector2.ZERO
	func _input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			moved += e.relative


# ---------------------------------------------------------------- the first steps

func _first() -> void:
	sized(1600, 900, 1.0)
	var f := game.first
	for id: String in ["signal", "water", "metro"]:
		# Not every city has a metro.
		if id != "signal" and not Maps.offers(id):
			continue
		w.show_("title")
		game.started = false
		GameState.trade = id
		GameState.first_told = false
		f.forced = true
		game.jobs.give_up()
		await game.begin("practice")
		w.close()
		await t.frames(3)
		var p := game.player
		ok(f.on and f.step.id == "look", "%s: a new player is told how to look round first: %s" % [id, f.step])
		game.hud._t = 0.0
		await t.frames(3)
		ok(game.hud._coach.visible and "mouse" in game.hud._coach_how.text, "%s: and it's on the card: %s" % [id, game.hud._coach_how.text])
		p.face(p._yaw + 1.2, 0.0)
		await said(f, "walk")
		ok("W A S D" in Keys.fill(f.step.how), "%s: then how to walk: %s" % [id, Keys.fill(f.step.how)])
		p.global_position += Vector3(2.5, 0.2, 0)
		await said(f, "calls")
		w.show_("tablet")
		await t.frames(3)
		w.close()
		await said(f, "take")
		if game.work.open.is_empty():
			game.work.fill(p.global_position)
		game.work.take(game.work.open[0])
		await said(f, "help" if id == "metro" else "truck")
		if id != "metro":
			ok(f.where() is Vector3, "%s: the ring is on the door" % id)
			game.truck.get_in(p)
			await said(f, "drive")
			ok("W S" in Keys.fill(f.step.how), "%s: and how to drive: %s" % [id, Keys.fill(f.step.how)])
			game.truck.get_out()
		var n := 0
		while f.on and n < 12:
			await t.key(Keys.of("go_on"))
			n += 1
		ok(not f.on and GameState.first_told, "%s: any of it can be skipped, and then it's never said again" % id)
		game.work.give_up()
		f.begin()
		ok(not f.on, "%s: not a second time" % id)
	# Whoever begins with a lesson learns to walk first, and hears nothing twice afterwards.
	for id: String in ["signal", "water"]:
		w.show_("title")
		game.started = false
		GameState.trade = id
		GameState.first_told = false
		await game.lesson((game.crews[id].lessons() if game.crews.has(id) else Coach.LESSONS).keys()[0])
		await t.frames(3)
		for i in 5:
			game.hud._t = 0.0
			await t.frames(2)
		ok(f.leads() == (id != "signal"), "%s: a lesson begins with walking: %s" % [id, f.step])
		if id != "signal":
			game.player.face(game.player._yaw + 1.2, 0.0)
			await said(f, "walk")
			game.player.global_position += Vector3(2.5, 0.2, 0)
			for i in 5:
				game.hud._t = 0.0
				await t.frames(2)
		ok(not f.on and GameState.first_told and not game.helper.step.is_empty(), "%s: then the lesson goes on by itself" % id)
		game.helper.turn(false)
		game.helper.lesson = ""
		game.work.give_up()
	f.forced = false


func said(f: FirstSteps, id: String) -> void:
	for i in 5:
		game.hud._t = 0.0
		await t.frames(2)
	ok(f.on and f.step.id == id, "%s comes next: %s" % [id, f.step.get("id", "nothing")])


# ---------------------------------------------------------------- the names of keys

## What the player reads names the key as it is set, never the one it was once.
func _words() -> void:
	ok(Kit.KEYS.size() == 3 and range(3).map(Kit.key_name) == ["No. 2 cabinet key", "police panel key", "P-17 padlock key"], "keys in the middle of a sentence: %s" % [range(3).map(Kit.key_name)])
	ok(Graphics.named("high") == 2 and Graphics.named("Low") == 0 and Graphics.named("3") == 3 and Graphics.named("best") < 0 and Graphics.named("4") < 0, "a quality goes by its name or its number, and nothing else")
	var bad := RegEx.create_from_string("\\b(Press|press|Hold|hold) (E|F|Q|H|G|L|Tab|Space)\\b|W and S |A and D |Space (brakes|stops|holds)|[Ll]eft mouse button|Right mouse|Right click")
	var n := 0
	for dir: String in DirAccess.get_directories_at("res://scripts"):
		if dir == "tests":
			continue
		for f: String in DirAccess.get_files_at("res://scripts/" + dir):
			if not f.ends_with(".gd") or f == "keys.gd":
				continue
			for l: String in FileAccess.get_file_as_string("res://scripts/%s/%s" % [dir, f]).split("\n"):
				if l.strip_edges().begins_with("#"):
					continue
				n += 1
				var m := bad.search(l.get_slice("\t# ", 0))
				if m:
					ok(false, "%s names a key that can be changed: %s" % [f, l.strip_edges().left(110)])
	ok(n > 1000, "the scripts were read: %d lines" % n)
	# Nor a place that only one of the maps has. Snow and the metro are only where a map has them.
	var there := RegEx.create_from_string("\\b([Tt]he river|[Mm]illyard|Merrimack|first plow)\\b")
	for dir: String in DirAccess.get_directories_at("res://scripts"):
		if dir in ["tests", "winter", "metro"]:
			continue
		for f: String in DirAccess.get_files_at("res://scripts/" + dir):
			if f.ends_with(".gd"):
				for l: String in FileAccess.get_file_as_string("res://scripts/%s/%s" % [dir, f]).split("\n"):
					if not l.strip_edges().begins_with("#"):
						ok(there.search(l.get_slice("\t# ", 0)) == null, "%s speaks of a place that not every map has: %s" % [f, l.strip_edges().left(110)])
	for word: String in Keys.WAYS:
		Pad.on = false
		ok(Keys.fill("{%s}" % word) != "" and not "{" in Keys.fill("{%s}" % word), "{%s} has a name on the keyboard" % word)
		Pad.on = true
		ok(Keys.fill("{%s}" % word) != "" and not "{" in Keys.fill("{%s}" % word), "{%s} has a name on a controller" % word)
	Pad.on = false


# ---------------------------------------------------------------- what it costs

func _cost() -> void:
	GameState.first_told = true
	w.show_("title")
	game.started = false
	GameState.trade = "signal"
	await game.begin("practice")
	w.close()
	await t.frames(30)
	ok(not game.pad.is_processing(), "no controller, no work for one")
	var at := Time.get_ticks_usec()
	for i in 200:
		game.hud._arrange()
	var each := (Time.get_ticks_usec() - at) / 200.0
	print("     finding room for the view: %.0f us, five times a second, so %.1f us a frame at 60" % [each, each / 12.0])
	ok(each < 3000.0, "finding room takes no time to speak of: %.0f us" % each)
	at = Time.get_ticks_usec()
	for i in 200:
		game.first.tick(0.0)
	ok((Time.get_ticks_usec() - at) / 200.0 < 20.0, "and the first steps, once told, cost nothing")


# ---------------------------------------------------------------- over the view

func _hud() -> void:
	for id: String in GameState.args.get("trade", ",".join(["signal"] + game.crews.keys())).split(","):
		sized(1600, 900, 1.0)
		w.show_("title")
		game.started = false
		GameState.trade = id
		await game.begin("practice")
		w.close()
		var work: Node = game.work
		if work.active.is_empty():
			if work.open.is_empty():
				work.fill(game.player.global_position)
			if not work.open.is_empty():
				work.take(work.open[0])
		game.helper.turn(true)
		await t.frames(20)
		game.upkeep.forced = true
		game.fueling.forced = true
		for k: String in ["water", "food", "energy"]:
			game.upkeep.needs.set(k, 12.0)
		for k: String in Kit.stock.keys().slice(0, 3):
			Kit.load_up(k)
		var thing := Usable.make(game, Vector3(0, -50, 0), Vector3.ONE * 0.1, "Signal cabinet", func() -> void: pass, "Open the door")
		thing.second = func() -> void: pass
		thing.second_hint = "Turn the key"
		for size: Array in SIZES:
			sized(size[0], size[1], size[2])
			game.air._caption("City works", "Dispatch", "Signal 4, there's a report of a light out at the corner of Main and Elm. Whenever you're free, please have a look at it.", 1.0)
			game.together._said("Technician 2", "I'm on my way over with the parts you asked for", "chat")
			game.hud.toast("Somebody has something to say, and it takes a line or two to say it: the truck is at the curb and the lane is open.", "info")
			for how: String in ["on foot", "walk-through off", "driving"]:
				if how == "driving":
					if id in ["dispatch", "metro"]:
						continue
					game.truck.get_in(game.player)
				game.helper.turn(how == "on foot")
				# Something under the crosshair, so that what it is is told as well.
				game.player.set_process(how == "driving")
				game.player.target = null if how == "driving" else thing
				await t.frames(6)
				if how == "driving":
					# The gauge comes on by itself a little later, and what is beside it makes room at once.
					for i in 200:
						if game.fueling.view._gauge.visible:
							break
						await t.frames(1)
					await t.frames(6)
				# Until nothing new has been said meanwhile.
				for again in 8:
					var before: Array = game.hud._toasts.get_children()
					game.hud._t = 0.0
					await t.frames(4)
					game.hud._t = 0.0
					await t.frames(4)
					if game.hud._toasts.get_children() == before:
						break
				apart("%s, %s, %d x %d, words %d%%" % [id, how, size[0], size[1], roundi(size[2] * 100.0)])
			game.player.set_process(true)
			if game.player.truck:
				game.truck.speed = 0.0
				game.truck.get_out()
			for c in game.hud._toasts.get_children():
				c.queue_free()
			await t.frames(3)
		game.player.target = null
		thing.queue_free()
		work.give_up()


## Nothing that lies over the view lies over something else there, or runs off the screen.
func apart(what: String) -> void:
	var room: Rect2 = t.get_viewport().get_visible_rect().grow(1.0)
	var all: Array[Control] = []
	for l: CanvasLayer in t.get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l.visible and l != w and l.layer < 40:
			_blocks(l, all)
	for i in all.size():
		var a := all[i].get_global_rect()
		if not room.encloses(a):
			ok(false, "%s: %s runs off the screen: %s of %s" % [what, _says(all[i]), a, room.size])
		for k in range(i + 1, all.size()):
			var b := all[k].get_global_rect()
			if a.grow(-1.0).intersects(b.grow(-1.0)):
				ok(false, "%s: %s %s lies over %s %s" % [what, _says(all[i]), a, _says(all[k]), b])
	t.checks += 1


## The pieces that lie over the view: whole cards, and lines that stand by themselves.
func _blocks(n: Node, out: Array[Control]) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			continue                 # it is asked for itself
		if c is Control:
			if not c.visible or c.modulate.a < 0.05:
				continue
			if c is PanelContainer or c is HBoxContainer or c is GridContainer or c is Label:
				if c.size.x > 2.0 and c.size.y > 2.0 and (not c is Label or (c as Label).text != "") and (not c is HBoxContainer or c.get_child_count() > 0):
					out.append(c)
				continue
		_blocks(c, out)


func _says(c: Control) -> String:
	if c is Label:
		return "\"%s\"" % (c as Label).text.left(30)
	var l := c.find_children("*", "Label", true, false).filter(func(q: Label) -> bool: return q.text != "" and q.visible)
	return "[%s]" % (l[0] as Label).text.left(30).replace("\n", " ") if not l.is_empty() else c.get_class()
