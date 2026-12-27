class_name HourPlay
extends RefCounted
## What somebody meets in their first hour, outside the trades: the menus by keyboard and controller, every page at every
## size, the first steps, and what lies over the view. It needs no screen: --auto=hour, with --only= for some parts.

const SIZES := [[1600, 900, 1.0], [1600, 900, 1.6], [1280, 720, 1.0], [1280, 720, 1.4], [1280, 720, 1.6], [3840, 2160, 1.0]]

var t: Node                         # the play test, whose tools this uses
var game: Game
var w: Windows


func _init(test: Node) -> void:
	t = test
	game = t.game
	w = game.windows


func call_() -> void:
	await game.title()
	for part: String in ["settings", "career", "pages", "leaving", "pad", "map", "first", "words", "cost", "hud"]:
		if not GameState.args.has("only") or part in GameState.args.only.split(","):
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
				await t.frames(6)
				# Until nothing new has been said meanwhile.
				for again in 8:
					var before: int = game.hud._toasts.get_child_count()
					game.hud._t = 0.0
					await t.frames(4)
					game.hud._t = 0.0
					await t.frames(4)
					if game.hud._toasts.get_child_count() == before:
						break
				apart("%s, %s, %d x %d, words %d%%" % [id, how, size[0], size[1], roundi(size[2] * 100.0)])
			if game.player.truck:
				game.truck.speed = 0.0
				game.truck.get_out()
			for c in game.hud._toasts.get_children():
				c.queue_free()
			await t.frames(3)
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
