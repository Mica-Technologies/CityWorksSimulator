class_name FirePages
extends CrewPages
## The life safety technician's pages: the calls, the telephone, the building, the office. The windows
## round them are those of the signal trade.

const TABS := ["Jobs", "Phone", "Map", "Parts", "Office", "Guide"]
const PRACTICE := ["Jobs", "Phone", "Map", "Guide"]


func tab(name_: String, v: VBoxContainer) -> bool:
	match name_:
		"Jobs": _calls(v)
		"Phone": _phone(v)
		"Map": _map(v)
		"Office": _office(v)
		_: return false
	return true


func far(p: Premises.Place) -> float:
	return p.gap(game.player.global_position)


func _calls(v: VBoxContainer) -> void:
	var t := game.alarm
	var b := w._scroll(v)
	if not t.active.is_empty():
		_active(b)
		return
	b.add_child(w._words("%s. %d jobs done%s." % [FireTrade.LEVELS[t.level()], t.done_count, ", %.1f stars on average" % (float(t.stars_sum) / t.done_count) if t.done_count else ""], 17, UI.MUTED))
	if t.open.is_empty():
		b.add_child(w._words("No calls. The phone will ring."))
	for j: Dictionary in t.open.duplicate():
		var row := w._card(b)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(j.title, 21, UI.TEXT, true))
		c.add_child(w._words("%s, %s. Pays $%s." % [j.place.d.name, j.place.d.address, Hud.money(j.pay)], 17, UI.MUTED))
		c.add_child(w._words("\"%s\"" % j.text, 17))
		c.add_child(BikePage.line(w, j))
		var go := w._button("Take the call", func() -> void:
			t.take(j)
			again(), j == t.open[0])
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(go)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(w._button("Wait an hour", func() -> void:
		game.pass_time(60.0)
		again()))
	foot.add_child(w._button("Other calls", func() -> void:
		t.open.clear()
		t.fill()
		again()))
	b.add_child(foot)
	if not t.practice:
		return
	b.add_child(UI.label("Practice an inspection", 20, UI.TEXT, true))
	b.add_child(w._words("The whole system, device by device. There may be one thing wrong, or nothing at all.", 17, UI.MUTED))
	var ins := HFlowContainer.new()
	b.add_child(ins)
	for k: Array in [["inspect", "Fire alarm, yearly"], ["el_month", "Emergency lights, monthly"], ["el_year", "Emergency lights, ninety minutes"]]:
		ins.add_child(w._button(k[1], func() -> void:
			t.take(t.make(k[0]))
			again()))
	b.add_child(UI.label("Practice a fault", 20, UI.TEXT, true))
	b.add_child(w._words("Pick one, and press %s any time to be walked through it step by step. The guided lessons start from the beginning." % Keys.title("coach"), 17, UI.MUTED))
	var learn := w._button("Guided lessons", func() -> void: w.show_("lessons"))
	learn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_child(learn)
	var grid := HFlowContainer.new()
	for k: String in FireFaults.KINDS:
		if t.places(k).is_empty():
			continue
		grid.add_child(w._button(FireFaults.CAUSES[k], func() -> void:
			t.take(t.make(k))
			again()))
	b.add_child(grid)


func _active(b: VBoxContainer) -> void:
	var t := game.alarm
	var j := t.active
	b.add_child(UI.label(j.title, 24, UI.TEXT, true))
	b.add_child(w._words("%s, %s" % [j.place.d.name, j.place.d.address] + (", %s from here" % Hud.distance(far(j.place)) if far(j.place) > 30.0 else ""), 17, UI.MUTED))
	b.add_child(w._words("\"%s\"" % j.text, 19))
	b.add_child(BikePage.line(w, j))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	var way := {}
	if far(j.place) > 60.0:
		way = game.skips.way(game.bikes.skip(), t.way_to(j), func() -> void:
			w.close()
			game.visit(j.place, true))
		row.add_child(w._button(way.text, way.act))
	row.add_child(w._button("Call the station", go.bind("Phone"), false, "sound"))
	row.add_child(w._button("Stop the walk-through" if game.fire_coach.on else "Walk me through it", func() -> void:
		game.fire_coach.turn(not game.fire_coach.on)
		if game.fire_coach.on:
			w.close()
		else:
			again(), not game.fire_coach.on and not t.ready_to_close()))
	row.add_child(w._button("Give up this call", func() -> void:
		t.give_up()
		again()))
	b.add_child(row)
	w._why(b, way)
	b.add_child(UI.label("Before you leave", 20, UI.TEXT, true))
	for c: Array in t.checks():
		b.add_child(UI.check(c[0], c[1]))
	b.add_child(UI.label("Service report", 20, UI.TEXT, true))
	b.add_child(w._words("What was the cause?" if not FireTrade.round_(j.kind) else "What did you find?", 17, UI.MUTED))
	causes()
	var group := ButtonGroup.new()
	for k: String in _choices:
		var cb := Button.new()
		cb.text = game.alarm.cause(k)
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
	var done := w._button("File the report", _file, true)
	done.disabled = not t.ready_to_close()
	b.add_child(done)
	if done.disabled:
		b.add_child(w._words("You can file the report once everything above is done." if not FireTrade.round_(j.kind) else "You can file the report once more than half is done, the panel is normal and the building is back in service. Anything you skip counts against the inspection.", 17, UI.MUTED))


func causes() -> Array:
	var j := game.alarm.active
	if _choices.is_empty() or (j.kind if not FireTrade.round_(j.kind) else "none") not in _choices:
		_choices = game.alarm.choices()
		_cause = ""
	return _choices


func file(said: String) -> void:
	_cause = said
	_file()


func _file() -> void:
	if _cause == "":
		GameState.toast.emit("Pick the cause first." if not FireTrade.round_(game.alarm.active.kind) else "Say what you found first.", "warn")
		return
	var lesson := game.fire_coach.lesson
	var r := game.alarm.close(_cause)
	_choices = []
	w.show_result()
	var v := w._panel("", 760, 0)
	v.add_child(UI.label("Report filed", 34, UI.TEXT, true))
	v.add_child(UI.label("%s, %s" % [r.title, r.place.d.name], 17, UI.MUTED))
	v.add_child(UI.stars(r.stars, r.total))
	var foot := v
	v = w._scroll_if_long(v)
	for n: Array in r.notes:
		v.add_child(w._words("%s%s" % ["%+d   " % n[0] if n[0] != 0 else "", n[1]], 17, UI.GREEN if n[0] > 0 else (UI.TEXT if n[0] < 0 else UI.MUTED)))
	var tell: String = FireCoach.TELLS.get(r.kind, EgressWork.TELLS.get(r.kind, ""))
	if tell != "":
		v.add_child(w._words("What gave it away: " + tell, 17))
	v.add_child(UI.label("Invoice $%s    Parts $%s%s    %d minutes" % [Hud.money(r.pay), Hud.money(r.parts), Skips.on_report(r), int(r.minutes)], 18))
	if r.level > r.was:
		v.add_child(UI.label("Promoted to %s. You'll get new kinds of calls." % FireTrade.LEVELS[r.level], 19, UI.GREEN))
	if lesson != "":
		if lesson not in GameState.learned:
			GameState.learned.append(lesson)
			GameState.save_settings()
		foot.add_child(w._button("On to the next lesson", func() -> void: w.show_("lessons"), true))
	foot.add_child(w._button("Continue" if lesson == "" else "Practice on my own", func() -> void:
		game.alarm.fill()
		go("Jobs"), lesson == ""))
	w._focus.call_deferred()


# ---------------------------------------------------------------- the telephone

func _phone(v: VBoxContainer) -> void:
	var b := w._scroll(v)
	var watch := game.watch
	# The building of the job, those with something going on, and the one you stand in.
	var me := game.player.global_position
	var list: Array = game.main.premises.places.filter(func(p: Premises.Place) -> bool: return is_same(p, game.alarm.active.get("place")) or watch.on_test(p.id) or watch.state(p.id) != "" or p.gap(me) < 40.0)
	list.sort_custom(func(a: Premises.Place, c: Premises.Place) -> bool: return is_same(a, game.alarm.active.get("place")) and not is_same(c, a))
	if list.is_empty():
		b.add_child(w._words("Take a call first. The station needs to know which building it's about."))
	for p: Premises.Place in list:
		b.add_child(UI.label("Monitoring station", 24, UI.TEXT, true))
		var on := watch.on_test(p.id)
		var st := watch.state(p.id)
		b.add_child(w._words("%s, %s" % [p.d.name, p.d.address], 18))
		b.add_child(w._words({"calling": "An alarm just came in. The operator is about to call the fire department.", "coming": Maps.yours("Engine") + " is on its way.", "there": Maps.yours("Engine") + " is at the building."}.get(st, "On test until %s. Alarms are logged and nobody is called." % Hud.clock(watch.until(p.id)) if on else "In service. An alarm here sends %s." % Maps.yours("Engine")), 18, UI.RED if st in ["calling", "coming", "there"] else (UI.AMBER if on else UI.GREEN)))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		b.add_child(row)
		if st == "calling":
			row.add_child(w._button("It's a false alarm. Don't send anyone", func() -> void:
				watch.cancel(p)
				again(), true))
		if on:
			row.add_child(_id(w._button("Put it back in service", func() -> void:
				watch.restore(p)
				if p.ready:
					game.alarm.tell_people(p, false)
				again(), true), "restore"))
			row.add_child(w._button("Another hour", func() -> void:
				watch.test(p, 60.0 + (watch._until[p.id] - watch.minutes))
				again()))
		else:
			row.add_child(_id(w._button("Put it on test for two hours", func() -> void:
				watch.test(p, 120.0)
				again(), st != "calling"), "test"))
		b.add_child(UI.label("Front desk, %s" % p.d.name, 24, UI.TEXT, true))
		var told: bool = p.ready and p.fire.people_told
		b.add_child(w._words("They know it's a test and will stay at their desks." if told else ("They haven't been told. If the horns sound, everybody walks out." if p.ready else "Tell them when you're there."), 18, UI.GREEN if told else UI.MUTED))
		var tell := _id(w._button("Tell them you're testing" if not told else "Tell them you're finished", func() -> void:
			game.alarm.tell_people(p, not told)
			again()), "people")
		tell.disabled = not p.ready
		tell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_child(tell)
	b.add_child(UI.label("The station's log", 20, UI.TEXT, true))
	if watch.log.is_empty():
		b.add_child(w._words("Nothing yet.", 17, UI.MUTED))
	for q: Array in watch.log:
		b.add_child(w._words("%s   %s" % [Hud.clock(q[0]), q[1]], 17, UI.MUTED))


func _id(b: Button, id: String) -> Button:
	b.set_meta("id", id)
	return b


# ---------------------------------------------------------------- the map and the office

func _map(v: VBoxContainer) -> void:
	var m := StreetMap.new(game)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(m)
	var p: Premises.Place = game.alarm.active.get("place", game.alarm.base())
	var a := game.player.global_position
	var at: Vector3 = p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0)
	m.centre((a + at) / 2.0, clampf(420.0 / maxf(300.0, a.distance_to(at)), 0.06, 0.9))
	var row := HBoxContainer.new()
	v.add_child(row)
	row.add_child(w._words("%s, %s. You're the round marker, the van is the square one. Drag to move, scroll to zoom." % [p.d.name, p.d.address], 17, UI.MUTED))
	if far(p) > 60.0:
		_way(row, "Drive there now", at, func() -> void: game.visit(p, true), p == game.alarm.base())


func _office(v: VBoxContainer) -> void:
	var t := game.alarm
	var b := w._scroll(v)
	var top := HBoxContainer.new()
	b.add_child(top)
	var what := VBoxContainer.new()
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(what)
	what.add_child(UI.label("%s, week %d" % [t.weekday(), t.day() / 7 + 1], 24, UI.TEXT, true))
	what.add_child(w._words("The shift is 7:00 AM to 3:30 PM.%s" % (" You're on call tonight." if t.on_call else (" Out on call." if t.night else " Someone else is on call tonight.")), 17, UI.AMBER if t.on_call else UI.MUTED))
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
	var up: int = FireTrade.STEPS[t.level() + 1] - t.done_count if t.level() + 1 < FireTrade.STEPS.size() else 0
	w._facts(b, [
		["Grade", FireTrade.LEVELS[t.level()] + (", %d more jobs to the next" % up if up > 0 else "")],
		["What customers think", "%d of 100. It sets your weekly budget." % roundi(t.standing)],
		["Shop account", "$" + Hud.money(t.money)],
		["Today", "%d calls, %d inspections, %d calls waiting%s" % [t.today.calls, t.today.inspections, t.open.size(), ", %d minutes of overtime" % roundi(t.today.over) if t.today.over >= 1.0 else ""]],
	])
	if not t.orders.is_empty():
		b.add_child(UI.label("On order", 20, UI.TEXT, true))
		for o: Dictionary in t.orders:
			b.add_child(w._words("%d x %s, %s" % [o.n, Kit.low(o.type), t.when(o.due)], 17, UI.MUTED))
	b.add_child(UI.label("Your buildings", 20, UI.TEXT, true))
	for p in game.main.premises.places:
		var row := w._card(b)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(p.d.name, 21, UI.TEXT, true))
		c.add_child(w._words(p.d.address, 17, UI.MUTED))
		for k: Array in [["inspect", "Fire alarm, yearly", 30], ["el_month", "Emergency lights, monthly", 5], ["el_year", "Emergency lights, ninety minutes", 30]]:
			if not FireFaults.can(p, k[0]):
				continue
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 12)
			c.add_child(line)
			var n := t.days_to(p, k[0])
			line.add_child(w._words("%s: %s." % [k[1], "due in %d day%s" % [n, "" if n == 1 else "s"] if n > 0 else "due now"], 17, UI.MUTED if n > k[2] else UI.AMBER))
			if t.active.is_empty():
				var now := w._button("Do it now", func() -> void:
					t.take(t.inspection(p, k[0]))
					go("Jobs"))
				now.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				line.add_child(now)
	b.add_child(UI.label("Service record", 20, UI.TEXT, true))
	if t.record.is_empty():
		b.add_child(w._words("Nothing yet.", 17, UI.MUTED))
	for r: String in t.record:
		b.add_child(w._words(r, 17, UI.MUTED))
