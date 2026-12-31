class_name CrewPages
extends RefCounted
## A trade's pages: the calls, the one in hand, the map, the office. The frame round them is Windows'. A trade
## with more to show extends this and answers to more names in `tab`.

var crew: Crew
var game: Game
var w: Windows
var _choices: Array = []
var _cause := ""


## Draws a page. False when it is one of those every trade has, which Windows draws itself.
func tab(name_: String, v: VBoxContainer) -> bool:
	match name_:
		"Jobs": _calls(v)
		"Map": _map(v)
		"Office": _office(v)
		_: return false
	return true


func again() -> void:
	if game.devices.phone.up:
		game.devices.phone.show_app(game.devices.phone.app)
	else:
		w.show_("tablet")


func causes() -> Array:
	if _choices.is_empty() or crew.active.kind not in _choices:
		_choices = crew.choices()
		_cause = ""
	return _choices


func go(name_: String) -> void:
	w._tab = name_
	again()


func _calls(v: VBoxContainer) -> void:
	var b := w._scroll(v)
	if not crew.active.is_empty():
		_active(b)
		return
	if not crew.practice:
		b.add_child(w._words("%s. %d jobs done%s." % [crew.levels[crew.level()], crew.done_count, ", %.1f stars on average" % (float(crew.stars_sum) / crew.done_count) if crew.done_count else ""], 17, UI.MUTED))
	if crew.notice() != "":
		b.add_child(w._words(crew.notice(), 18, UI.AMBER))
	if crew.open.is_empty():
		b.add_child(w._words("No calls. The phone will ring."))
	for j: Dictionary in crew.open.duplicate():
		var row := w._card(b)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(j.title, 21, UI.TEXT, true))
		c.add_child(w._words("%s, %s away. Pays $%s." % [crew.spot(j).name, Hud.distance(crew.far(j)), Hud.money(j.pay)], 17, UI.MUTED))
		c.add_child(w._words("\"%s\"" % j.text, 17))
		c.add_child(BikePage.line(w, j))
		var b2 := w._button("Take the call", func() -> void:
			crew.take(j)
			again(), j == crew.open[0])
		b2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b2)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(w._button("Wait an hour", func() -> void:
		game.pass_time(60.0)
		again()))
	foot.add_child(w._button("Other calls", func() -> void:
		crew.open.clear()
		crew.fill(game.player.global_position)
		again()))
	b.add_child(foot)
	if not crew.practice:
		return
	b.add_child(UI.label("Practice a job", 20, UI.TEXT, true))
	b.add_child(w._words("Pick one, and press %s any time to be walked through it step by step." % Keys.title("coach"), 17, UI.MUTED))
	var grid := HFlowContainer.new()
	for k: String in crew.kinds():
		grid.add_child(w._button(crew.kinds()[k][5] if crew.kinds()[k].size() > 5 else crew.kinds()[k][0], func() -> void:
			var j := crew.make(k)
			if crew.spot(j).name == "":
				GameState.toast.emit("There's nowhere to do that right now. Pick another job.", "warn")
				return
			crew.take(j)
			again()))
	b.add_child(grid)


func _active(b: VBoxContainer) -> void:
	var j := crew.active
	b.add_child(UI.label(j.title, 24, UI.TEXT, true))
	b.add_child(w._words(str(crew.spot(j).name) + (", %s from here" % Hud.distance(crew.far(j)) if crew.far(j) > 30.0 else ""), 17, UI.MUTED))
	b.add_child(w._words("\"%s\"" % j.text, 19))
	b.add_child(BikePage.line(w, j))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	var way := {}
	if crew.far(j) > 60.0:
		way = game.skips.way(game.bikes.skip(), crew.way_to(j), func() -> void:
			w.close()
			crew.go_to(j))
		row.add_child(w._button(way.text, way.act))
	for a: Array in crew.actions(j):
		row.add_child(w._button(a[0], a[1], a.size() > 2 and a[2]))
	row.add_child(w._button("Stop the walk-through" if crew.helper.on else "Walk me through it", func() -> void:
		crew.helper.turn(not crew.helper.on)
		if crew.helper.on:
			w.close()
		else:
			again(), not crew.helper.on and not crew.ready_to_close()))
	row.add_child(w._button("Give up this call", func() -> void:
		crew.give_up()
		again()))
	b.add_child(row)
	w._why(b, way)
	b.add_child(UI.label("Before you leave", 20, UI.TEXT, true))
	for c: Array in crew.checks():
		b.add_child(UI.check(c[0], c[1]))
	causes()
	if not _choices.is_empty():
		b.add_child(UI.label("What was the cause?", 20, UI.TEXT, true))
	var group := ButtonGroup.new()
	for k: String in _choices:
		var cb := Button.new()
		cb.text = crew.cause(k)
		cb.toggle_mode = true
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for look: String in ["pressed", "hover_pressed"]:
			cb.add_theme_stylebox_override(look, UI.box(Color(UI.ACCENT, 0.2), 6, 10, UI.ACCENT, 2))
		cb.button_group = group
		cb.button_pressed = k == _cause
		cb.set_meta("cause", k)
		cb.toggled.connect(func(on: bool) -> void:
			if on:
				_cause = k)
		b.add_child(cb)
	var done := w._button("File the report", func() -> void: file(_cause), true)
	done.disabled = not crew.ready_to_close()
	b.add_child(done)
	if done.disabled:
		b.add_child(w._words("You can file the report once everything above is done.", 17, UI.MUTED))


## Files the report and shows the marks.
func file(said: String) -> void:
	if said == "" and not crew.choices().is_empty():
		GameState.toast.emit("Pick the cause first.", "warn")
		return
	var lesson := crew.helper.lesson
	var r := crew.close(said)
	_choices = []
	w.show_result()
	var v := w._panel("", 760, 0)
	v.add_child(UI.label("Report filed", 34, UI.TEXT, true))
	v.add_child(UI.label("%s, %s" % [r.title, r.spot], 17, UI.MUTED))
	v.add_child(UI.stars(r.stars, r.total))
	var foot := v
	v = w._scroll_if_long(v)
	for n: Array in r.notes:
		v.add_child(w._words("%s%s" % ["%+d   " % n[0] if n[0] != 0 else "", n[1]], 17, UI.GREEN if n[0] > 0 else (UI.TEXT if n[0] < 0 else UI.MUTED)))
	if crew.helper.tells.has(r.kind):
		v.add_child(w._words("What gave it away: " + str(crew.helper.tells[r.kind]), 17))
	v.add_child(UI.label("Pay $%s    Parts $%s%s    %d minutes" % [Hud.money(r.pay), Hud.money(r.parts), ("    Bill $%s" % Hud.money(r.bill) if r.bill > 0.0 else "") + Skips.on_report(r), int(r.minutes)], 18))
	if r.level > r.was:
		v.add_child(UI.label("Promoted to %s. You'll get new kinds of calls." % crew.levels[r.level], 19, UI.GREEN))
	if lesson != "":
		if lesson not in GameState.learned:
			GameState.learned.append(lesson)
			GameState.save_settings()
		foot.add_child(w._button("On to the next lesson", func() -> void: w.show_("lessons"), true))
	foot.add_child(w._button("Continue" if lesson == "" else "Practice on my own", func() -> void:
		crew.fill(game.player.global_position)
		go("Jobs"), lesson == ""))
	w._focus.call_deferred()


func _map(v: VBoxContainer) -> void:
	var m := StreetMap.new(game)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(m)
	var a := game.player.global_position
	var row := HBoxContainer.new()
	if crew.active.is_empty():
		m.centre(a)
	else:
		var at: Vector3 = crew.spot(crew.active).at
		m.centre((a + at) / 2.0, clampf(420.0 / maxf(300.0, a.distance_to(at)), 0.06, 0.9))
	v.add_child(row)
	row.add_child(w._words("You're the round marker, the %s is the square one. Drag to move, scroll to zoom." % crew.vehicle, 17, UI.MUTED))
	row.add_child(w._button(game.rescue.title(), func() -> void:
		w.close()
		game.rescue.go()))
	if not crew.active.is_empty() and crew.far(crew.active) > 60.0:
		_way(row, "Drive there now", crew.way_to(crew.active), func() -> void: crew.go_to(crew.active))
	elif crew.base() and crew.base().gap(a) > 60.0:
		var p := crew.base()
		_way(row, "Back to the shop", p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0), func() -> void: game.visit(p, true), true)
	elif crew.base() == null and crew.active.is_empty():
		_way(row, "Back to the yard", crew.home_at(), func() -> void: game.go_to_base(true), true)


## A button under the map that leaves out the drive.
func _way(row: Control, text: String, at: Vector3, go_: Callable, home := false) -> void:
	var q := game.skips.way(text, at, func() -> void:
		w.close()
		go_.call(), home)
	row.add_child(w._button(q.text, q.act))


func _office(v: VBoxContainer) -> void:
	var t := crew
	var b := w._scroll(v)
	var top := HBoxContainer.new()
	b.add_child(top)
	var what := VBoxContainer.new()
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(what)
	what.add_child(UI.label("%s, week %d" % [t.weekday(), t.day() / 7 + 1], 24, UI.TEXT, true))
	what.add_child(w._words("The shift is 7:00 AM to 3:30 PM.%s" % (" You're on call tonight." if t.on_call else (" Out on call." if t.night else "")), 17, UI.AMBER if t.on_call else UI.MUTED))
	var why := t.can_leave()
	var out := w._button("Clock out" if not t.night else "Go home to bed", func() -> void:
		if t.night:
			game.next_day()
		else:
			w._day_done(t.clock_out()), t.shift_over())
	out.disabled = why != ""
	out.tooltip_text = why
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(out)
	var up: int = int(t.steps[t.level() + 1]) - t.done_count if t.level() + 1 < t.steps.size() else 0
	w._facts(b, [
		["Grade", t.levels[t.level()] + (", %d more jobs to the next" % up if up > 0 else "")],
		[t.opinion, "%d of 100. It sets your weekly budget." % roundi(t.standing)],
		["Shop account", "$" + Hud.money(t.money)],
		["Today", "%d calls, %d waiting%s" % [t.today.calls, t.open.size(), ", %d minutes of overtime" % roundi(t.today.over) if t.today.over >= 1.0 else ""]],
	])
	if not t.orders.is_empty():
		b.add_child(UI.label("On order", 20, UI.TEXT, true))
		for o: Dictionary in t.orders:
			b.add_child(w._words("%d x %s, %s" % [o.n, Kit.low(o.type), t.when(o.due)], 17, UI.MUTED))
	_books(b)
	b.add_child(UI.label("Service record", 20, UI.TEXT, true))
	if t.record.is_empty():
		b.add_child(w._words("Nothing yet.", 17, UI.MUTED))
	for r: String in t.record:
		b.add_child(w._words(r, 17, UI.MUTED))


## What a trade adds to its office page.
func _books(_b: VBoxContainer) -> void:
	pass
