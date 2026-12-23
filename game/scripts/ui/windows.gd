class_name Windows
extends CanvasLayer
## Everything that opens over the view: the tablet, the parts bins, the door papers, the report, the
## pause menu, settings and the front page. One at a time.

var game: Game
var open_ := ""
var _root := Control.new()
var _back: ColorRect
var _hold := CenterContainer.new()
var _map: StreetMap
var _cause := ""
var _choices: Array = []
var _site: SignalSite
var _tab := "Calls"
var _paper_tab := "Signal plan"
var _was := ""


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UI.theme()
	add_child(_root)
	_back = UI.backdrop()
	_root.add_child(_back)
	_hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_hold)
	visible = false
	GameState.paper.connect(func(s: SignalSite) -> void:
		_site = s
		show_("paper"))
	GameState.open_bins.connect(func() -> void: show_("bins"))


func busy() -> bool:
	return open_ != ""


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var k: Key = e.physical_keycode
	if open_ == "":
		if k == KEY_TAB or k == KEY_M:
			if k == KEY_M:
				_tab = "Map"
			show_("tablet")
		elif k == KEY_ESCAPE:
			if game.player.close_up:
				game.player.step_back()
			else:
				show_("pause")
		elif k == KEY_H and not game.jobs.active.is_empty():
			game.coach.turn(not game.coach.on)
		elif k == KEY_G and game.coach.on:
			game.coach.go_on()
		else:
			return
	elif open_ in ["title", "day", "phone"]:
		return
	elif open_ == "wait" or (open_ == "lessons" and not game.started):
		if k != KEY_ESCAPE or open_ == "wait":
			return
		show_("title")
	elif k == KEY_ESCAPE or (k == KEY_TAB and open_ == "tablet") or (k == KEY_E and open_ in ["bins", "paper"]):
		if open_ == "settings":
			show_(_was)
		else:
			close()
	else:
		return
	get_viewport().set_input_as_handled()


func close() -> void:
	open_ = ""
	visible = false
	_clear()
	get_tree().paused = false
	game.player.frozen = false
	game.player.capture(game.player.close_up == null)


func show_(what: String) -> void:
	open_ = what
	visible = true
	_clear()
	game.player.frozen = true
	game.player.capture(false)
	if not GameState.automated:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_back.visible = what != "title"
	get_viewport().gui_release_focus()
	get_tree().paused = what in ["pause", "settings"] and game.started
	match what:
		"tablet": _tablet()
		"bins": _bins()
		"paper": _paper()
		"pause": _pause()
		"settings": _settings()
		"title": _title()
		"lessons": _lessons()


func _clear() -> void:
	for c in _hold.get_children():
		_hold.remove_child(c)
		c.queue_free()
	for c in _root.get_children():
		if c != _back and c != _hold:
			_root.remove_child(c)
			c.queue_free()
	_map = null


# ---------------------------------------------------------------- pieces

func _panel(title: String, w: float, h: float) -> VBoxContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(w, h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	_hold.add_child(p)
	if title != "":
		var row := HBoxContainer.new()
		var l := UI.label(title, 28, UI.TEXT, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_button("Close", close))
		v.add_child(row)
	return v


func _button(text: String, act: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 17)
	if main:
		UI.plate(b, UI.ACCENT.darkened(0.12), 12)
	b.pressed.connect(act)
	return b


func _tabs(list: Array, now: String, pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for t: String in list:
		row.add_child(_button(t, pick.bind(t), t == now))
	return row


func _scroll(v: VBoxContainer) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(s)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_right", 12)
	s.add_child(m)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 10)
	m.add_child(b)
	return b


func _words(text: String, size := 17, color := UI.TEXT) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


# ---------------------------------------------------------------- the tablet

func _tablet() -> void:
	var v := _panel("Tablet", 1120, 760)
	var storm := not game.storms.active.is_empty()
	if _tab == "Storm" and not storm:
		_tab = "Calls"
	v.add_child(_tabs((["Storm"] if storm else []) + (["Calls"] if game.jobs.practice else ["Calls", "Shop"]) + ["Timing", "Map", "Field guide"], _tab, func(t: String) -> void:
		_tab = t
		show_("tablet")))
	match _tab:
		"Storm": _storm(v)
		"Calls": _calls(v)
		"Shop": _shop(v)
		"Timing": v.add_child(TimingPage.new(game, self))
		"Map": _map_page(v)
		"Field guide":
			var b := _scroll(v)
			for p: Array in Guide.PAGES:
				b.add_child(UI.label(p[0], 22, UI.ACCENT, true))
				b.add_child(_words(p[1]))


## The shop: the day, the district and who looks after it, and what is on order.
func _shop(v: VBoxContainer) -> void:
	var c := game.career
	var jobs := game.jobs
	var b := _scroll(v)
	var top := HBoxContainer.new()
	b.add_child(top)
	var what := VBoxContainer.new()
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(what)
	what.add_child(UI.label("%s, week %d" % [c.weekday(), c.day() / 7 + 1], 24, UI.TEXT, true))
	what.add_child(_words("The shift is 7:00 AM to 3:30 PM.%s" % (" You are on call tonight." if c.on_call else (" Out on call." if c.night else " Somebody else is on call tonight.")), 17, UI.AMBER if c.on_call else UI.MUTED))
	var why := c.can_leave()
	var out := _button("Clock out" if not c.night else "Go home to bed", func() -> void:
		if c.night:
			game.next_day()
		else:
			_day_done(c.clock_out()), c.shift_over())
	out.disabled = why != ""
	out.tooltip_text = why
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(out)
	var up: int = Jobs.STEPS[jobs.level() + 1] - jobs.done_count if jobs.level() + 1 < Jobs.STEPS.size() else 0
	_facts(b, [
		["Grade", Jobs.LEVELS[jobs.level()] + (", %d more jobs to the next" % up if up > 0 else "")],
		["The city's opinion", "%d of 100. It sets the weekly money." % roundi(c.standing)],
		["Shop account", "$" + Hud.money(jobs.money)],
		["Today", "%d calls, %d inspections, %d calls waiting%s" % [c.today.calls, c.today.inspections, jobs.open.size(), ", %d minutes of overtime" % roundi(c.today.over) if c.today.over >= 1.0 else ""]],
	])
	if not c.orders.is_empty():
		b.add_child(UI.label("On order", 20, UI.TEXT, true))
		for o: Dictionary in c.orders:
			b.add_child(_words("%d x %s, %s" % [o.n, Kit.low(o.type), c.when(o.due)], 16, UI.MUTED))
	var late := c.overdue()
	b.add_child(UI.label("Your district", 20, UI.TEXT, true))
	b.add_child(_words("%d signals, each to be inspected every three weeks. %s A neglected signal grows small faults that only an inspection finds, and fails more often." % [c.district.size(), "%d are overdue." % late.size() if late.size() != 1 else "1 is overdue."], 16, UI.MUTED))
	var list := c.district.duplicate()
	list.sort_custom(func(p: SignalSite, q: SignalSite) -> bool: return c.wear(p) > c.wear(q))
	for s: SignalSite in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var w := c.wear(s)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(110, 10)
		bar.max_value = 1.5
		bar.value = w
		bar.show_percentage = false
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background", UI.box(UI.BG, 3))
		bar.add_theme_stylebox_override("fill", UI.box(UI.RED if w > 1.0 else (UI.AMBER if w > 0.7 else UI.GREEN), 3))
		row.add_child(bar)
		row.add_child(_words(s.d.name, 17))
		row.add_child(UI.label("%d days, %s away" % [roundi(w * Career.EVERY), Hud.distance(_far(s))], 16, UI.RED.lightened(0.3) if w > 1.0 else UI.MUTED))
		if jobs.active.is_empty():
			var go := _button("Inspect", func() -> void:
				jobs.take(c.inspection(s))
				_tab = "Calls"
				show_("tablet"))
			go.disabled = jobs._busy(s)
			row.add_child(go)
		b.add_child(row)


func _facts(b: VBoxContainer, rows: Array) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 5)
	for r: Array in rows:
		g.add_child(UI.label(r[0], 17, UI.MUTED))
		g.add_child(UI.label(r[1], 17))
	b.add_child(g)


## In the bins: take one, or order more. It comes with the morning delivery, or by courier today.
func _order(row: HBoxContainer, k: String) -> void:
	var due := game.career.coming(k)
	if not due.is_empty():
		row.add_child(UI.label("%d %s" % [due.n, game.career.when(due.due)], 15, UI.AMBER))
	elif Kit.stock[k] < Kit.PARTS[k][2]:
		row.add_child(_button("Order", func() -> void:
			game.career.order(k, false)
			show_("bins")))
		if Kit.stock[k] <= 0:
			row.add_child(_button("Courier, $%d" % int(Career.RUSH), func() -> void:
				game.career.order(k, true)
				show_("bins")))
	var take := _button("Take", func() -> void:
		if not Kit.load_up(k):
			GameState.toast.emit("Your hands are full.", "warn")
		show_("bins"))
	take.disabled = Kit.stock[k] <= 0
	row.add_child(take)


func _day_done(r: Dictionary) -> void:
	show_("day")
	var v := _panel("", 700, 0)
	v.add_child(UI.label("End of %s" % r.day, 30, UI.TEXT, true))
	_facts(v, [
		["Calls closed", "%d%s" % [r.calls, ", %.1f stars on average" % (float(r.stars) / r.calls) if r.calls > 0 else ""]],
		["Inspections", "%d%s" % [r.inspections, ", %d faults found early" % r.found if r.found > 0 else ""]],
		["Calls left waiting", "%d" % r.open],
		["Overtime", "%d minutes" % roundi(r.over)],
		["The city's opinion", "%d of 100" % roundi(r.standing)],
	])
	if r.has("week"):
		var w: Dictionary = r.week
		v.add_child(UI.label("The week", 24, UI.TEXT, true))
		_facts(v, [
			["Calls closed", "%d%s" % [w.calls, ", %.1f stars on average" % (float(w.stars) / w.calls) if w.calls > 0 else ""]],
			["Inspections", "%d, and %d signals overdue" % [w.inspections, w.overdue]],
			["Faults found early", str(int(w.found))],
			["From the city for next week", "$" + Hud.money(w.grant)],
		])
	if r.on_call:
		v.add_child(_words("You are on call tonight. Keep the phone by the bed.", 17, UI.AMBER))
	v.add_child(_button("Go home", func() -> void: game.go_home(), true))


func phone(j: Dictionary) -> void:
	show_("phone")
	var v := _panel("", 640, 0)
	v.add_child(UI.label(Hud.clock(fposmod(j.at, 1440.0) * 60.0) + ". The phone.", 30, UI.TEXT, true))
	v.add_child(_words("Dispatch: %s at %s." % [j.title.to_lower(), j.site.d.name], 19))
	v.add_child(_words("\"%s\"" % j.text, 18, UI.MUTED))
	v.add_child(_words("Night calls pay half as much again. If you leave it, it waits for the morning, and the city remembers.", 16, UI.MUTED))
	v.add_child(_button("Get up and go", func() -> void:
		close()
		game.career.answer(j)
		game.arrive(j.site, true), true))
	v.add_child(_button("Leave it for the morning", func() -> void:
		game.career.leave(j)
		game.next_day()))


## The signals without power, the ones in most need first.
func _storm(v: VBoxContainer) -> void:
	var st := game.storms
	var b := _scroll(v)
	b.add_child(_words("On the truck: %d of %d stop signs, %s." % [st.signs_left(), Storms.SIGNS, "one generator" if st.generators_left() > 0 else "no generator"], 19))
	b.add_child(_words("A dark signal is an all-way stop by law, but many drivers go straight through. A stop sign at every approach makes it plain. A generator runs the whole signal, and there is only one. Batteries run some signals for a while, then flash, then die. Busy signals first.", 16, UI.MUTED))
	for r: Dictionary in st.worst():
		var s: SignalSite = r.site
		var now := Storms.state(s)
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, 12))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		p.add_child(row)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(s.d.name, 19, UI.TEXT, true))
		var power := "Utility says power by about %s" % Hud.clock(fposmod(game.signals.clock + maxf(300.0, r.area.left + r.area.slip), 86400.0)) if not r.area.on else "Power is back"
		if s.cab.source() == "battery":
			power = "On battery, about %d min left. %s" % [ceili(s.cab.battery.left / 60.0), power]
		elif s.cab.source() == "generator":
			power = "On the generator. " + power
		elif r.area.on and now in ["dark", "signs"]:
			power = "Power is back on the street but not here. See the calls."
		c.add_child(_words("%s cars an hour, %s away, %d approaches. %s." % [Hud.money(roundf(st.volume(s) / 10.0) * 10.0), Hud.distance(_far(s)), s.approaches.size(), power.trim_suffix(".")], 16, UI.MUTED))
		var w := UI.label(Storms.WORD[now], 17, {"dark": UI.RED.lightened(0.25), "signs": UI.AMBER, "flash": UI.AMBER, "normal": UI.GREEN}[now], true)
		if r.area.on and now == "normal" and not Storms._clean(s):
			w.text = "Running. Clear up"
			w.add_theme_color_override("font_color", UI.AMBER)
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(w)
		if _far(s) > 90.0:
			var go := _button("Go", func() -> void:
				close()
				game.arrive(s, true), now == "dark")
			go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(go)
		b.add_child(p)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(_button("Wait ten minutes", func() -> void:
		game.pass_time(10.0)
		if open_ == "tablet":
			show_("tablet")))
	foot.add_child(_button("Leave the rest to the morning crew", func() -> void: st.finish()))
	b.add_child(foot)


func stormed() -> void:
	if open_ == "tablet" and _tab == "Storm":
		show_.call_deferred("tablet")


func weathered(r: Dictionary) -> void:
	show_("result")
	var v := _panel("", 760, 0)
	v.add_child(UI.label("The storm is over", 30, UI.TEXT, true))
	v.add_child(UI.label("%d signals, %d minutes" % [r.count, r.minutes], 17, UI.MUTED))
	v.add_child(UI.label("★".repeat(r.stars) + "☆".repeat(5 - r.stars) + "    %d out of 100" % r.total, 30, UI.AMBER))
	for n: Array in r.notes:
		v.add_child(_words("%s%s" % ["%+d   " % n[0] if n[0] != 0 else "", n[1]], 17, UI.GREEN if n[0] > 0 else UI.MUTED))
	v.add_child(UI.label("Overtime $%s" % Hud.money(r.pay), 18))
	v.add_child(_button("Carry on", close, true))


## A study has moved on: draw its page again where it was scrolled to, or show how it went.
func studied() -> void:
	if game.projects.ready_to_mark():
		_studied(game.projects.mark())
		return
	if open_ != "tablet" or _tab != "Timing":
		return
	var was := 0
	for s: ScrollContainer in _hold.find_children("*", "ScrollContainer", true, false):
		was = s.scroll_vertical
	show_("tablet")
	await get_tree().process_frame
	for s: ScrollContainer in _hold.find_children("*", "ScrollContainer", true, false):
		s.scroll_vertical = was


func _studied(r: Dictionary) -> void:
	show_("result")
	var v := _panel("", 760, 0)
	v.add_child(UI.label("Study filed", 30, UI.TEXT, true))
	v.add_child(UI.label(r.street.title(), 17, UI.MUTED))
	v.add_child(UI.label("★".repeat(r.stars) + "☆".repeat(5 - r.stars) + "    %d out of 100" % r.total, 30, UI.AMBER))
	for n: Array in r.notes:
		v.add_child(_words("%s%s" % ["%+d   " % n[0] if n[0] != 0 else "", n[1]], 17, UI.GREEN if n[0] > 0 else UI.MUTED))
	v.add_child(_words("A driver on the street stops %.1f times where it was %.1f, and loses %d seconds where it was %d." % [r.after.stops, r.before.stops, roundi(r.after.street), roundi(r.before.street)], 17))
	v.add_child(UI.label("Invoice $%s" % Hud.money(r.pay), 18))
	v.add_child(_button("Carry on", func() -> void:
		_tab = "Calls"
		show_("tablet"), true))


func _calls(v: VBoxContainer) -> void:
	var jobs := game.jobs
	var b := _scroll(v)
	if not jobs.active.is_empty():
		var j := jobs.active
		b.add_child(UI.label(j.title, 24, UI.TEXT, true))
		b.add_child(_words("%s, %s from here" % [j.site.d.name, Hud.distance(_far(j.site))], 17, UI.MUTED))
		b.add_child(_words("\"%s\"" % j.text, 19))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_button("Show on the map", func() -> void:
			_tab = "Map"
			show_("tablet")))
		if _far(j.site) > 150.0:
			row.add_child(_button("Skip the drive", func() -> void:
				close()
				game.arrive(j.site, true)))
		row.add_child(_button("Stop the walk-through" if game.coach.on else "Walk me through it", func() -> void:
			game.coach.turn(not game.coach.on)
			if game.coach.on:
				close()
			else:
				show_("tablet"), not game.coach.on))
		row.add_child(_button("Give up this call", func() -> void:
			jobs.give_up()
			show_("tablet")))
		b.add_child(row)
		b.add_child(UI.label("Before you leave", 20, UI.TEXT, true))
		for c: Array in jobs.checks():
			b.add_child(UI.label(("✓  " if c[1] else "○  ") + c[0], 17, UI.GREEN if c[1] else UI.MUTED))
		b.add_child(UI.label("Service report", 20, UI.TEXT, true))
		b.add_child(_words("What was the cause?" if j.kind != "inspect" else "What did you find?", 17, UI.MUTED))
		if _choices.is_empty() or (jobs.active.kind if j.kind != "inspect" else "none") not in _choices:
			_choices = jobs.choices()
			_cause = ""
		var group := ButtonGroup.new()
		for k: String in _choices:
			var cb := Button.new()
			cb.text = Jobs.cause(k)
			cb.toggle_mode = true
			cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			cb.add_theme_stylebox_override("pressed", UI.box(UI.ACCENT.darkened(0.25), 6, 10, UI.ACCENT, 1))
			cb.add_theme_stylebox_override("hover_pressed", UI.box(UI.ACCENT.darkened(0.2), 6, 10, UI.ACCENT, 1))
			cb.button_group = group
			cb.button_pressed = k == _cause
			cb.add_theme_font_size_override("font_size", 17)
			cb.toggled.connect(func(on: bool) -> void:
				if on:
					_cause = k)
			b.add_child(cb)
		var done := _button("File the report", _file, true)
		done.disabled = not jobs.ready_to_close()
		b.add_child(done)
		if done.disabled:
			b.add_child(_words("The report can be filed when the checks above are done." if j.kind != "inspect" else "The report can be filed when the signal is normal and locked. What you leave out counts against the inspection.", 15, UI.MUTED))
		return
	b.add_child(_words("%s. %d jobs done%s." % [Jobs.LEVELS[jobs.level()], jobs.done_count, ", %.1f stars on average" % (float(jobs.stars_sum) / jobs.done_count) if jobs.done_count else ""], 17, UI.MUTED))
	if jobs.open.is_empty():
		b.add_child(_words("No calls. The phone will ring."))
	for j: Dictionary in jobs.open.duplicate():
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, 14))
		var row := HBoxContainer.new()
		p.add_child(row)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(j.title, 21, UI.TEXT, true))
		c.add_child(_words("%s, %s away. Pays $%s." % [j.site.d.name, Hud.distance(_far(j.site)), Hud.money(j.pay)], 16, UI.MUTED))
		c.add_child(_words("\"%s\"" % j.text, 17))
		var t := _button("Take the call", func() -> void:
			jobs.take(j)
			show_("tablet"), true)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(t)
		b.add_child(p)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(_button("Wait an hour", func() -> void:
		game.pass_time(60.0)
		show_("tablet")))
	foot.add_child(_button("Other calls", func() -> void:
		jobs.open.clear()
		jobs.fill(game.player.global_position)
		show_("tablet")))
	b.add_child(foot)
	if jobs.practice:
		if game.storms.active.is_empty():
			b.add_child(UI.label("Practice a storm", 20, UI.TEXT, true))
			b.add_child(_words("Lightning takes the power from eight signals. Decide which to help first.", 16, UI.MUTED))
			var go := _button("Start a storm", func() -> void:
				if game.storms.start(game.player.global_position):
					_tab = "Storm"
				show_("tablet"))
			go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.add_child(go)
		b.add_child(UI.label("Practice an inspection", 20, UI.TEXT, true))
		b.add_child(_words("A signal that seems to run well. One in five really does.", 16, UI.MUTED))
		var ins := _button("Inspect a signal", func() -> void:
			var near := game.signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("det_card", q) and q.d.coordinated and _far(q) < 1500.0)
			var j := game.career.inspection(near[randi() % near.size()] if not near.is_empty() else game.signals.nearest(game.player.global_position))
			j.info.flaw = ["", "weak", "dim", "drift", "det"][randi() % 5]
			j.text = "Routine inspection."
			jobs.take(j)
			show_("tablet"))
		ins.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_child(ins)
		b.add_child(UI.label("Practice a fault", 20, UI.TEXT, true))
		b.add_child(_words("Pick one, and press H at any time to be walked through it step by step. The guided lessons start from the beginning.", 16, UI.MUTED))
		var learn := _button("Guided lessons", func() -> void: show_("lessons"))
		learn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_child(learn)
		var grid := HFlowContainer.new()
		for k: String in Jobs.KINDS:
			grid.add_child(_button(Jobs.CAUSES[k], func() -> void:
				game.practise(k)
				show_("tablet")))
		b.add_child(grid)


func _far(s: SignalSite) -> float:
	var p := game.player.global_position
	return Vector2(s.at.x - p.x, s.at.z - p.z).length()


func _file() -> void:
	var lesson := game.coach.lesson
	var kind: String = game.jobs.active.get("kind", "")
	if _cause == "":
		GameState.toast.emit("Pick the cause first.", "warn")
		return
	var r := game.jobs.close(_cause)
	_choices = []
	r.kind = kind
	r.lesson = lesson
	_result(r)


func _result(r: Dictionary) -> void:
	open_ = "result"
	_clear()
	var v := _panel("", 720, 0)
	v.add_child(UI.label("Report filed", 30, UI.TEXT, true))
	v.add_child(UI.label("%s, %s" % [r.title, r.site.d.name], 17, UI.MUTED))
	v.add_child(UI.label("★".repeat(r.stars) + "☆".repeat(5 - r.stars) + "    %d out of 100" % r.total, 30, UI.AMBER))
	for n: Array in r.notes:
		v.add_child(_words("%s%s" % ["%+d   " % n[0] if n[0] != 0 else "", n[1]], 17, UI.GREEN if n[0] > 0 else (UI.TEXT if n[0] < 0 else UI.MUTED)))
	if Coach.TELLS.has(r.kind):
		v.add_child(_words("What gave it away: " + Coach.TELLS[r.kind], 17))
	v.add_child(UI.label("Invoice $%s    Parts $%s    %d minutes" % [Hud.money(r.pay), Hud.money(r.parts), int(r.minutes)], 18))
	if r.level > r.was:
		v.add_child(UI.label("Promoted to %s. New kinds of call will come in." % Jobs.LEVELS[r.level], 19, UI.GREEN))
	if r.lesson != "":
		if r.lesson not in GameState.learned:
			GameState.learned.append(r.lesson)
			GameState.save_settings()
		v.add_child(_button("On to the next lesson", func() -> void: show_("lessons"), true))
	v.add_child(_button("Carry on" if r.lesson == "" else "Practise on my own", func() -> void:
		game.jobs.fill(game.player.global_position)
		_tab = "Calls"
		show_("tablet"), r.lesson == ""))


## The guided lessons, in order. The first one not done yet is the one to press.
func _lessons() -> void:
	var v := _panel("Guided lessons", 820, 760)
	var back := game.started
	if not back:
		var b := v.get_child(0).get_child(1) as Button
		b.text = "Back"
		b.pressed.disconnect(close)
		b.pressed.connect(func() -> void: show_("title"))
	v.add_child(_words("Each one is a real call with somebody beside you. They say what to do next and why. Do them in any order, or none.", 17, UI.MUTED))
	var list := _scroll(v)
	var next := true
	for id: String in Coach.LESSONS:
		var l: Array = Coach.LESSONS[id]
		var done: bool = id in GameState.learned
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, 12))
		var row := HBoxContainer.new()
		p.add_child(row)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(("✓  " if done else "") + l[0], 20, UI.GREEN if done else UI.TEXT, true))
		c.add_child(_words(l[1], 16, UI.MUTED))
		var go := _button("Again" if done else "Start", func() -> void: game.lesson(id), next and not done)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(go)
		if not done:
			next = false
		list.add_child(p)


func _map_page(v: VBoxContainer) -> void:
	_map = StreetMap.new(game)
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_map)
	var s: SignalSite = game.jobs.active.get("site")
	if s:
		_map.chosen = s
		var a := game.player.global_position
		_map.centre((a + s.at) / 2.0, clampf(420.0 / maxf(300.0, a.distance_to(s.at)), 0.06, 0.6))
	else:
		_map.centre(game.player.global_position)
	var row := HBoxContainer.new()
	v.add_child(row)
	var what := _words("Blue is you, orange is the truck. Drag to move, wheel to zoom, click a signal.", 16, UI.MUTED)
	row.add_child(what)
	var go := _button("Drive there now", func() -> void:
		var to := _map.chosen
		close()
		game.arrive(to, true))
	go.visible = s != null
	row.add_child(go)
	_map.picked.connect(func(q: SignalSite) -> void:
		what.text = "%s. %s signal, %s cabinet, %s." % [q.d.name, {"span": "Span wire", "post": "Post-mounted"}.get(q.d.style, "Mast arm"), {"nema_p": "large NEMA", "nema_m": "small NEMA", "rack_332": "332 rack"}[q.d.cabinet.kind], Hud.distance(_far(q)) + " away"]
		go.visible = true)


# ---------------------------------------------------------------- the truck's bins

func _bins() -> void:
	var v := _panel("Parts bins", 980, 700)
	v.add_child(_words("You can carry %d things. New parts are charged to the job when they are fitted." % Kit.CARRY, 16, UI.MUTED))
	var two := HBoxContainer.new()
	two.size_flags_vertical = Control.SIZE_EXPAND_FILL
	two.add_theme_constant_override("separation", 24)
	v.add_child(two)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	two.add_child(left)
	left.add_child(UI.label("In the truck", 20, UI.TEXT, true))
	var b := _scroll(left)
	b.add_theme_constant_override("separation", 4)
	for k: String in Kit.PARTS:
		var row := HBoxContainer.new()
		row.add_child(_words(Kit.PARTS[k][0]))
		row.add_child(UI.label("$%s" % Hud.money(Kit.PARTS[k][1]), 16, UI.MUTED))
		var n := UI.label("%d left" % Kit.stock[k], 16, UI.MUTED if Kit.stock[k] > 0 else UI.RED)
		n.custom_minimum_size.x = 64
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(n)
		if game.career.on():
			_order(row, k)
			b.add_child(row)
			continue
		var take := _button("Take" if Kit.stock[k] > 0 else "Order", func() -> void:
			if Kit.stock[k] > 0:
				if not Kit.load_up(k):
					GameState.toast.emit("Your hands are full.", "warn")
			else:
				Kit.stock[k] += Kit.PARTS[k][2]
				game.pass_time(45.0)
				GameState.toast.emit("The shop sent some out. That took 45 minutes.", "info")
			show_("bins"))
		row.add_child(take)
		b.add_child(row)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	two.add_child(right)
	right.add_child(UI.label("In your hands", 20, UI.TEXT, true))
	if Kit.carried.is_empty():
		right.add_child(_words("Nothing.", 16, UI.MUTED))
	for i in Kit.carried.size():
		var row := HBoxContainer.new()
		row.add_child(_words(Kit.title(Kit.carried[i])))
		row.add_child(_button("Put back" if Kit.carried[i].new else "Scrap", func() -> void:
			Kit.put_back(i)
			show_("bins")))
		right.add_child(row)


# ---------------------------------------------------------------- the papers in the door

func _paper() -> void:
	var v := _panel(_site.d.name, 1120, 800)
	v.add_child(_tabs(["Signal plan", "Timing sheet", "Log book"], _paper_tab, func(t: String) -> void:
		_paper_tab = t
		show_("paper")))
	match _paper_tab:
		"Signal plan":
			var p := PlanView.new(_site, game.signals.views.get(_site.id))
			p.size_flags_vertical = Control.SIZE_EXPAND_FILL
			v.add_child(p)
		"Timing sheet": _sheet(v)
		"Log book":
			var b := _scroll(v)
			if _site.notes.is_empty():
				b.add_child(_words("No entries.", 17, UI.MUTED))
			for i in range(_site.notes.size() - 1, -1, -1):
				b.add_child(_words(_site.notes[i]))


## The approved values, as designed, whatever is in the controller now.
func _sheet(v: VBoxContainer) -> void:
	var p := SignalSite.new(_site.d, game.signals.clock).ctl.prog
	var b := _scroll(v)
	var use := range(1, 9).filter(func(q: int) -> bool: return p.in_use[q])
	var rows := [["Phase"], ["Movement"], ["Speed, 85th (mph)"], ["Min green"], ["Passage"], ["Max 1"], ["Yellow"], ["All red"], ["Walk"], ["Ped clearance"], ["Crossing (ft)"], ["Recall"]]
	for q: int in use:
		var ph: Dictionary = _site.d.phases[str(q)]
		var ped: bool = p.ped_use[q]
		var vals := [str(q), "Left" if q % 2 else "Through", str(int(p.speed[q])), "%.0f" % p.min_green[q], "%.1f" % p.passage[q], "%.0f" % p.max1[q], "%.1f" % p.yellow[q], "%.1f" % p.red[q], "%.0f" % p.walk[q] if ped else "", "%.0f" % p.ped_clear[q] if ped else "", "%.0f" % p.crossing_ft[q] if ped else "", "Min" if p.recall[q] else ""]
		for i in rows.size():
			rows[i].append(vals[i])
	b.add_child(UI.label("Phase timing (seconds)", 20, UI.TEXT, true))
	_table(b, rows)
	if p.rail_phase > 0:
		b.add_child(UI.label("Railroad preemption", 20, UI.TEXT, true))
		_table(b, [["Track phase", "Track green", "Then", "Interconnect"], [str(p.rail_phase), "%d s" % roundi(p.rail_need), "Phases that do not cross the track", "Closed with no train"]])
	if not p.patterns.is_empty():
		b.add_child(UI.label("Coordination patterns (seconds)", 20, UI.TEXT, true))
		var head := ["Pattern", "Cycle", "Offset"]
		for q: int in use:
			head.append("Split %d" % q)
		var list := [head]
		for i in p.patterns.size():
			var row := [str(i + 1), str(int(p.patterns[i].cycle)), str(int(p.patterns[i].offset))]
			for q: int in use:
				row.append(str(int(p.patterns[i].splits[q])))
			list.append(row)
		_table(b, list)
		b.add_child(UI.label("Day plan", 20, UI.TEXT, true))
		var day := []
		for e: Array in p.day_plan:
			day.append([Hud.clock(e[0] * 60.0), "Pattern %d" % e[1] if e[1] > 0 and e[1] < 255 else ("Flash" if e[1] == 255 else "Free")])
		_table(b, day)


func _table(b: VBoxContainer, rows: Array) -> void:
	var g := GridContainer.new()
	g.columns = rows[0].size() if not rows.is_empty() else 1
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 5)
	for i in rows.size():
		for k in rows[i].size():
			var l := UI.label(rows[i][k], 17, UI.MUTED if k == 0 or i == 0 else UI.TEXT)
			if k > 0:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			g.add_child(l)
	b.add_child(g)


# ---------------------------------------------------------------- menus

func _pause() -> void:
	var v := _panel("", 380, 0)
	v.add_child(UI.label("Paused", 30, UI.TEXT, true))
	v.add_child(_button("Carry on", close, true))
	v.add_child(_button("Settings", func() -> void:
		_was = "pause"
		show_("settings")))
	v.add_child(_button("Put me back beside the truck", func() -> void:
		close()
		game.unstick()))
	v.add_child(_button("Save and go to the front page", func() -> void:
		game.jobs.save()
		get_tree().paused = false
		get_tree().reload_current_scene()))
	v.add_child(_button("Save and quit", func() -> void:
		game.jobs.save()
		get_tree().quit()))


func _title() -> void:
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(UI.BG, 0.94), Color(UI.BG, 0.80), Color(UI.BG, 0.0)])
	g.gradient.offsets = PackedFloat32Array([0.0, 0.32, 0.62])
	shade.texture = g
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	v.offset_left = 90
	v.offset_top = -270
	v.custom_minimum_size.x = 420
	v.add_theme_constant_override("separation", 12)
	_root.add_child(v)
	var mark := ColorRect.new()
	mark.color = UI.ACCENT
	mark.custom_minimum_size = Vector2(64, 6)
	mark.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(mark)
	v.add_child(UI.label("Signal Engineer\nSimulator", 54, UI.TEXT, true))
	var maps := Maps.all()
	v.add_child(UI.label("%s, %s. %d signals." % [game.main.map.name, game.main.map.region, int(game.main.map.signals)], 17, UI.MUTED))
	if maps.size() > 1:
		var o := OptionButton.new()
		for i in maps.size():
			o.add_item(maps[i].name)
			if maps[i].id == game.main.map.id:
				o.select(i)
		o.item_selected.connect(func(i: int) -> void:
			GameState.map_id = maps[i].id
			GameState.save_settings()
			get_tree().reload_current_scene())
		v.add_child(o)
	var fresh := GameState.learned.is_empty() and not FileAccess.file_exists(Jobs.FILE)
	if fresh:
		v.add_child(_button("New here? Start with the guided lessons", func() -> void: show_("lessons"), true))
	if FileAccess.file_exists(Jobs.FILE):
		v.add_child(_button("Continue", func() -> void: game.begin("continue"), true))
		v.add_child(_button("New career", func() -> void: _confirm_new()))
	else:
		v.add_child(_button("Start work", func() -> void: game.begin("new"), not fresh))
	if not fresh:
		v.add_child(_button("Guided lessons", func() -> void: show_("lessons")))
	v.add_child(_button("Practice: pick any fault, any signal", func() -> void: game.begin("practice")))
	v.add_child(_button("Settings", func() -> void:
		_was = "title"
		show_("settings")))
	v.add_child(_button("Quit", func() -> void: get_tree().quit()))


func _confirm_new() -> void:
	_clear()
	var v := _panel("", 460, 0)
	v.add_child(UI.label("Start a new career?", 26, UI.TEXT, true))
	v.add_child(_words("Your money, your grade and your record so far will be replaced.", 17, UI.MUTED))
	v.add_child(_button("Start over", func() -> void: game.begin("new")))
	v.add_child(_button("Keep my career", func() -> void: show_("title"), true))


func _settings() -> void:
	var v := _panel("Settings", 720, 720)
	(v.get_child(0).get_child(1) as Button).text = "Back"
	(v.get_child(0).get_child(1) as Button).pressed.disconnect(close)
	(v.get_child(0).get_child(1) as Button).pressed.connect(func() -> void: show_(_was))
	var b := _scroll(v)
	_pick(b, "Help", "help", ["None: no names, no hints", "Names and keys", "Names, hints and faults pointed out"])
	_tick(b, "Walk me through every call (H turns it on and off)", "walk")
	_pick(b, "Crashes", "crashes", ["None", "Rare", "Now and then", "Often"])
	_pick(b, "Picture quality", "quality", ["Low", "Medium", "High", "Ultra"])
	_slide(b, "Distance with full detail", "view_chunks", 2, 5, 1)
	_slide(b, "Traffic", "traffic_density", 0.3, 1.6, 0.1)
	_slide(b, "Field of view", "fov", 60, 100, 1)
	_slide(b, "Brightness", "brightness", 0.8, 1.5, 0.05)
	_slide(b, "Mouse speed", "mouse_sensitivity", 0.2, 3.0, 0.1)
	_slide(b, "Volume", "master_db", -40, 6, 1)
	_tick(b, "Full screen", "fullscreen")
	_tick(b, "Wait for the display (vsync)", "vsync")
	_tick(b, "Turn the view the other way up and down", "invert_y")
	_tick(b, "No lightning flashes", "reduce_flashing")
	_tick(b, "Show frame rate", "overlay")


func _row(b: VBoxContainer, name_: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_child(_words(name_))
	b.add_child(r)
	return r


func _pick(b: VBoxContainer, name_: String, key: String, list: Array) -> void:
	var o := OptionButton.new()
	for t: String in list:
		o.add_item(t)
	o.select(GameState.get(key))
	o.item_selected.connect(func(i: int) -> void:
		GameState.set(key, i)
		GameState.save_settings())
	_row(b, name_).add_child(o)


func _slide(b: VBoxContainer, name_: String, key: String, lo: float, hi: float, step: float) -> void:
	var r := _row(b, name_)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = GameState.get(key)
	s.custom_minimum_size = Vector2(240, 24)
	var l := UI.label(str(snappedf(s.value, step)), 16, UI.MUTED)
	l.custom_minimum_size.x = 48
	s.value_changed.connect(func(x: float) -> void:
		l.text = str(snappedf(x, step))
		GameState.set(key, int(x) if typeof(GameState.get(key)) == TYPE_INT else x)
		GameState.save_settings())
	r.add_child(s)
	r.add_child(l)


func _tick(b: VBoxContainer, name_: String, key: String) -> void:
	var c := CheckButton.new()
	c.button_pressed = bool(GameState.get(key))
	c.toggled.connect(func(on: bool) -> void:
		GameState.set(key, int(on) if typeof(GameState.get(key)) == TYPE_INT else on)
		GameState.save_settings())
	_row(b, name_).add_child(c)
