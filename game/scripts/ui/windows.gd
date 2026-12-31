class_name Windows
extends CanvasLayer
## Everything that opens over the view: the tablet, the parts bins, the door papers, the report, the
## pause menu, settings and the front page. One at a time.

const MARGIN := 42.0

var game: Game
var open_ := ""
var _root := Control.new()
var _back: ColorRect
var _hold := CenterContainer.new()          # what holds the page now: the view, or the glass of a device
var _view_hold := _hold
var _glass_hold := CenterContainer.new()
var into: TouchScreen           # the device the page is on, or null for the whole view
var _map: StreetMap
var _cause := ""
var _choices: Array = []
var _slot := 1
var _site: SignalSite
var _tab := "Jobs"
var _paper_tab := "Signal plan"
var _was := ""
var _panel_of: FireSystem       # the fire alarm panel that is open
var adder := MapAdder.new(self)
var _asked := ""              # the trade whose page is open at the front
var _asking := false          # whether a new career is meant to take the place of the old one is being asked


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_dress()
	_glass_hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glass_hold.set_meta("kept", true)
	_hold.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_hold)
	visible = false
	add_child(adder)
	adder.changed.connect(func() -> void:
		if open_ == "title" and not _asking:
			show_("title"))
	GameState.paper.connect(func(s: SignalSite) -> void:
		_site = s
		show_("paper"))
	GameState.detector.connect(func(s: SignalSite, card: int) -> void:
		_site = s
		_slot = card
		show_("detector"))
	GameState.open_bins.connect(func() -> void: show_("bins"))
	GameState.open_bag.connect(func() -> void: show_("bag"))
	GameState.dressed.connect(func() -> void:
		_dress()
		# What is open is drawn again in its new colours. A result or a question keeps the old ones until it closes.
		if open_ in ["tablet", "bins", "head", "food", "shelf", "bag", "paper", "pause", "settings", "title", "lessons", "panel", "together"]:
			show_.call_deferred(open_))


func _dress() -> void:
	_root.theme = UI.theme()
	if _back:
		_back.queue_free()
	_back = UI.backdrop()
	_root.add_child(_back)
	_root.move_child(_back, 0)


func busy() -> bool:
	return open_ != "" or game.devices.busy()


## Something is drawn over the whole view, not on a device in it.
func over_all() -> bool:
	return open_ != "" and into == null


## Where the page over the view is, or nothing.
func page() -> Rect2:
	var out := Rect2()
	if over_all():
		for c: Control in _view_hold.get_children():
			out = c.get_global_rect() if out.size == Vector2.ZERO else out.merge(c.get_global_rect())
	return out


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	var esc: bool = e.physical_keycode == KEY_ESCAPE
	if open_ == "":
		if game.devices.phone.up:
			return
		if e.is_action("tablet") or e.is_action("map"):
			if not game.devices.reach_for(e.is_action("map")):
				if e.is_action("map"):
					_tab = "Map"
				show_("tablet")
		elif e.is_action("phone"):
			game.devices.take_phone()
		elif esc:
			if game.player.close_up:
				game.player.step_back()
			else:
				show_("pause")
		elif e.is_action("coach") and not game.work.active.is_empty():
			game.helper.turn(not game.helper.on)
		elif e.is_action("go_on") and game.wreck.may_go_on():
			game.wreck.carry_on()
			game.hud._t = 0.0
		elif e.is_action("go_on") and game.first.leads():
			game.first.skip()
			game.hud._t = 0.0
		elif e.is_action("go_on") and game.helper.on:
			game.helper.go_on()
		else:
			return
	elif open_ in ["day", "phone"]:
		return
	elif open_ == "together":
		if not esc:
			return
		game.together.back()
	elif open_ == "title":
		if not esc or _asked == "" and not _asking:
			return
		if not _asking:
			_asked = ""
		show_("title")
	elif open_ == "wait" or (open_ == "lessons" and not game.started):
		if not esc or open_ == "wait":
			return
		show_("title")
	elif esc or (e.is_action("tablet") and open_ == "tablet") or (e.is_action("use") and open_ in ["bins", "head", "food", "shelf", "bag", "paper", "panel", "detector"]):
		if open_ == "settings":
			show_(_was)
		else:
			close()
	else:
		return
	get_viewport().set_input_as_handled()


func close() -> void:
	open_ = ""
	game.music.look()
	visible = false
	_clear()
	into = null
	_hold = _view_hold
	game.devices.put_away()
	get_tree().paused = false
	game.player.frozen = false
	game.player.capture(game.player.close_up == null)


func show_(what: String) -> void:
	open_ = what
	game.music.look()
	_asking = false
	game.first.opened(what)
	_clear()
	_onto(game.devices.big() if what in ["tablet", "day", "result"] else null)
	visible = into == null
	game.player.frozen = true
	game.player.capture(false)
	if not GameState.automated:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_back.visible = what != "title"
	get_viewport().gui_release_focus()
	get_tree().paused = what in ["pause", "settings"] and game.started and not Party.on
	match what:
		"tablet": _tablet()
		"bins": _bins()
		"head": _new_head()
		"set": _order_set()
		"arms": _order_arms()
		"bag": BikePage.fill(self, _panel("Supply bag", 980, 640))
		"food": _food()
		"shelf": game.shop_day.shelves(self)
		"paper": _paper()
		"panel": _fire_panel()
		"detector": _panel("%s, card %d" % [Sensors.TYPES[_site.sensors[0].type][3] if not _site.sensors.is_empty() else "Detector card", _slot], 1180, 860).add_child(DetectorPage.open(game, _site, _slot))
		"pause": _pause()
		"settings": _settings()
		"title": _title()
		"together": game.together.page()
		"lessons": _lessons()
	_focus.call_deferred()


## The marks of a finished job come next, in a panel of their own.
func show_result() -> void:
	show_("result")


## Draws on the glass of a device from here on, or over the view.
func _onto(s: TouchScreen) -> void:
	if s != into and into and s == null:
		game.devices.put_away()
	into = s
	_hold = _view_hold
	if s == null:
		return
	_hold = _glass_hold
	if _glass_hold.get_parent() != s.root:
		if _glass_hold.get_parent():
			_glass_hold.get_parent().remove_child(_glass_hold)
		s.clear()
		var back := ColorRect.new()
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		s.root.add_child(back)
		s.root.add_child(_glass_hold)
	(s.root.get_child(0) as ColorRect).color = UI.BG
	s.root.theme = UI.theme()
	if game.devices.pc == null:
		game.devices.show_slate()


## The keyboard starts on the button that goes on, or on the first one there is.
func _focus() -> void:
	if _hold.get_viewport().gui_get_focus_owner():
		return
	var all := (_hold if into else _root).find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE)
	var lead := all.filter(func(b: Button) -> bool: return b.has_meta("lead"))
	if not lead.is_empty():
		lead[0].grab_focus()
	elif not all.is_empty():
		all[0].grab_focus()


func panel(s: FireSystem) -> void:
	_panel_of = s
	show_("panel")


func _fire_panel() -> void:
	if is_instance_valid(_panel_of):
		_panel("Fire alarm panel", 1120, 780).add_child(FirePanel.new(game, _panel_of))


func _clear() -> void:
	for h: Control in [_view_hold, _glass_hold]:
		for c in h.get_children():
			h.remove_child(c)
			c.queue_free()
	for c in _root.get_children():
		if c != _back and c != _view_hold:
			_root.remove_child(c)
			c.queue_free()
	_map = null


# ---------------------------------------------------------------- pieces

func _panel(title: String, w: float, h: float) -> VBoxContainer:
	var p := PanelContainer.new()
	var room := get_viewport().get_visible_rect().size
	# Below it there is a margin that takes one line, for messages: see Hud._place_toasts.
	p.custom_minimum_size = Vector2(minf(w, room.x - 40.0), minf(h, room.y - 2.0 * MARGIN))
	if into:
		# On a device the page is the screen, edge to edge; a short one stands in the middle.
		p.custom_minimum_size = Vector2(into.logical) if h > 0.0 else Vector2(w, 0)
		if h > 0.0:
			p.add_theme_stylebox_override("panel", UI.box(UI.BG, 0, 20))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	_hold.add_child(p)
	if title != "":
		var row := HBoxContainer.new()
		var l := UI.label(title, 34, UI.TEXT, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		row.add_child(_button("Close", close))
		v.add_child(row)
	return v


func _button(text: String, act: Callable, main := false, icon := "") -> Button:
	var b := Button.new()
	b.text = text
	if icon != "":
		b.icon = UI.icon(icon, 20)
	if main:
		UI.lead(b)
		b.set_meta("lead", true)
	b.pressed.connect(act)
	return b


func _tabs(list: Array, now: String, pick: Callable, icons := {}) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_to_group("tabs")
	for t: String in list:
		row.add_child(_button(t, pick.bind(t), t == now, icons.get(t, "")))
	return row


## A card in a list.
func _card(b: Control) -> HBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, 16, UI.LINE, 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	p.add_child(row)
	b.add_child(p)
	return row


func _scroll(v: VBoxContainer) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	v.add_child(s)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_right", 12)
	s.add_child(m)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 10)
	m.add_child(b)
	return b


## A list as tall as what is in it, which scrolls once the page would not fit the view any more. What is added to the
## page itself afterwards, such as its button, stays below it.
func _scroll_if_long(v: VBoxContainer) -> VBoxContainer:
	var b := _scroll(v)
	var s := b.get_parent().get_parent() as ScrollContainer
	var fit := func() -> void:
		var room := _hold.size.y - 40.0 if into else get_viewport().get_visible_rect().size.y - 2.0 * MARGIN
		var rest := (v.get_parent() as Control).get_combined_minimum_size().y - s.custom_minimum_size.y
		s.custom_minimum_size.y = clampf(b.get_combined_minimum_size().y, 0.0, maxf(80.0, room - rest))
	b.minimum_size_changed.connect(fit)
	v.child_entered_tree.connect(func(_c: Node) -> void: fit.call_deferred())
	fit.call_deferred()
	return b


func _words(text: String, size := 17, color := UI.TEXT) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


# ---------------------------------------------------------------- the tablet

const TAB_ICONS := {"Time and weather": "sun", "Today": "clock", "Jobs": "report", "Console": "sound", "Map": "map", "Parts": "box", "Timing": "clock", "Office": "briefcase", "Guide": "book", "Phone": "sound", "Sites": "antenna", "Network": "cell", "Report": "report"}


func _tablet() -> void:
	var v := _panel("", 1300, 820)
	# The bar along the top: the time, the day, the trade. The city goes on behind the tablet.
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 22)
	v.add_child(bar)
	bar.add_child(UI.label(Hud.clock(game.signals.clock), 22, UI.TEXT, true))
	var day := UI.label("Free roam in %s" % Maps.city() if game.roaming else ("Practice" if game.work.practice else "%s, week %d" % [game.desk.weekday(), game.desk.day() / 7 + 1]) + "    " + (game.crew.company if game.crew else SIGNAL[0]), 18, UI.MUTED)
	day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(day)
	if not game.work.practice:
		bar.add_child(UI.label("$" + Hud.money(game.work.money), 22, UI.TEXT, true))
	FuelPage.badge(game.fueling, bar)
	bar.add_child(_button("Close", close))
	var list := ["Jobs", "Map", "Timing", "Guide"] if game.jobs.practice else ["Jobs", "Map", "Parts", "Timing", "Office", "Guide"]
	if game.crew:
		list = game.crew.tabs()
	elif game.shop_day.at_desk():
		list.push_front("Today")
	if _tab not in list:
		_tab = list[0]
	v.add_child(_tabs(list, _tab, func(t: String) -> void:
		_tab = t
		show_("tablet"), TAB_ICONS))
	if game.crew and game.crew.pages.tab(_tab, v):
		return
	match _tab:
		"Jobs":
			if game.storms.active.is_empty() or not game.jobs.active.is_empty():
				_calls(v)
			else:
				_storm(v)
		"Today": game.shop_day.today(self, v)
		"Parts": _parts(v)
		"Office": _shop(v)
		"Timing": v.add_child(TimingPage.new(game, self))
		"Map": _map_page(v)
		"Guide":
			var b := _scroll(v)
			for p: Array in (game.crew.guide if game.crew else SignalGear.pages(GuideDetectors.with(Guide.PAGES))) + Guide.shared(game):
				b.add_child(UI.label(p[0], 24, UI.TEXT, true))
				b.add_child(_words(Keys.fill(p[1])))


## Every part the truck carries, and what is on its way. The same list as in the truck's bins.
func _parts(v: VBoxContainer) -> void:
	v.add_child(_words("What the %s carries. Orders come with the morning delivery, or a courier can bring one today for $%d. Take parts out at its doors." % [game.crew.vehicle if game.crew else "truck", int(Career.RUSH)], 18, UI.MUTED))
	var b := _scroll(v)
	b.add_theme_constant_override("separation", 4)
	for k: String in Kit.stock:
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 46
		row.add_theme_constant_override("separation", 14)
		var n := _words(Kit.PARTS[k][0], 18)
		row.add_child(n)
		row.add_child(UI.label("$%s" % Hud.money(Kit.PARTS[k][1]), 18, UI.MUTED))
		var left := UI.label("%d of %d" % [Kit.stock[k], maxi(Kit.PARTS[k][2], Kit.stock[k])], 18, UI.TEXT if Kit.stock[k] > 0 else UI.RED)
		left.custom_minimum_size.x = 80
		left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(left)
		if game.shop_day.on():
			row.add_child(UI.label("%d at the shop" % game.shop_day.have(k), 18, UI.MUTED))
		_order(row, k, "tablet")
		b.add_child(row)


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
	what.add_child(_words("The shift is 7:00 AM to 3:30 PM.%s" % (" You're on call tonight." if c.on_call else (" Out on call." if c.night else " Someone else is on call tonight.")), 17, UI.AMBER if c.on_call else UI.MUTED))
	var why := c.can_leave()
	var out := _button("Clock out" if not c.night else "Go home to bed", func() -> void:
		if c.night:
			game.next_day()
		else:
			_day_done(c.clock_out()), c.shift_over())
	if game.shop_day.on() and not c.night and not (game.shop_day.at_shop() and game.shop_day.truck_in()):
		# The day ends where it began, with the truck in its bay.
		out.free()
		var p := game.shop_day.place()
		var way := game.skips.way("Go back to the shop", p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0), game.shop_day.come_back, true)
		out = _button(way.text, way.act, c.shift_over())
	out.disabled = why != ""
	out.tooltip_text = why
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(out)
	var up: int = Jobs.STEPS[jobs.level() + 1] - jobs.done_count if jobs.level() + 1 < Jobs.STEPS.size() else 0
	_facts(b, [
		["Grade", Jobs.LEVELS[jobs.level()] + (", %d more jobs to the next" % up if up > 0 else "")],
		["The city's opinion", "%d of 100. It sets your weekly budget." % roundi(c.standing)],
		["Shop account", "$" + Hud.money(jobs.money)],
		["Today", "%d calls, %d inspections, %d calls waiting%s" % [c.today.calls, c.today.inspections, jobs.open.size(), ", %d minutes of overtime" % roundi(c.today.over) if c.today.over >= 1.0 else ""]],
	])
	if not c.orders.is_empty():
		b.add_child(UI.label("On order", 20, UI.TEXT, true))
		for o: Dictionary in c.orders:
			b.add_child(_words("%d x %s, %s" % [o.n, Kit.low(o.type), c.when(o.due)], 17, UI.MUTED))
	var late := c.overdue()
	b.add_child(UI.label("Your district", 20, UI.TEXT, true))
	b.add_child(_words("%d signals. Each one needs an inspection every three weeks. %s A neglected signal develops small faults that only an inspection finds, and it fails more often." % [c.district.size(), "%d are overdue." % late.size() if late.size() != 1 else "1 is overdue."], 17, UI.MUTED))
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
		row.add_child(UI.label("%d days, %s away" % [roundi(w * Career.EVERY), Hud.distance(_far(s))], 17, UI.RED if w > 1.0 else UI.MUTED))
		if jobs.active.is_empty():
			var go := _button("Inspect", func() -> void:
				jobs.take(c.inspection(s))
				_tab = "Jobs"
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
func _order(row: HBoxContainer, k: String, from := "bins") -> void:
	var due: Dictionary = game.desk.coming(k)
	if not due.is_empty():
		row.add_child(UI.label("%d %s" % [due.n, game.desk.when(due.due)], 17, UI.AMBER))
	elif Kit.stock[k] + game.shop_day.have(k) < Kit.PARTS[k][2]:
		row.add_child(_button("Order", func() -> void:
			game.desk.order(k, false)
			show_(from)))
		if Kit.stock[k] <= 0:
			row.add_child(_button("Courier, $%d" % int(Career.RUSH), func() -> void:
				game.desk.order(k, true)
				show_(from)))
	if from != "bins":
		return
	var take := _button("Take", func() -> void:
		if _ask_head(k):
			return
		if not Kit.load_up(k):
			GameState.toast.emit("Your hands are full. Put something back first.", "warn")
		show_("bins"))
	take.disabled = Kit.stock[k] <= 0
	row.add_child(take)


## The cooler in the truck, or what a store sells.
func _food() -> void:
	var up := game.upkeep
	var v := _panel(up.shop if up.shelf != "" else "Your cooler", 760, 760)
	if up.shelf != "":
		NeedsPage.shop(up, _scroll(v), show_.bind("food"))
	else:
		NeedsPage.you(up, _scroll(v), show_.bind("food"), close, false)
	v.add_child(_button("Close", close))


func _day_done(r: Dictionary) -> void:
	show_("day")
	var v := _panel("", 700, 0)
	v.add_child(UI.label("End of %s" % r.day, 34, UI.TEXT, true))
	var foot := v
	v = _scroll_if_long(v)
	_facts(v, [
		["Calls closed", "%d%s" % [r.calls, ", %.1f stars on average" % (float(r.stars) / r.calls) if r.calls > 0 else ""]],
		["Inspections", "%d%s" % [r.inspections, ", %d faults found early" % r.found if r.found > 0 else ""]],
		["Calls left waiting", "%d" % r.open],
		["Overtime", "%d minutes" % roundi(r.over)],
		[game.crew.opinion if game.crew else "The city's opinion", "%d of 100" % roundi(r.standing)],
	])
	if r.has("week"):
		var w: Dictionary = r.week
		v.add_child(UI.label("The week", 24, UI.TEXT, true))
		_facts(v, [
			["Calls closed", "%d%s" % [w.calls, ", %.1f stars on average" % (float(w.stars) / w.calls) if w.calls > 0 else ""]],
			["Inspections", "%d, and %d signals overdue" % [w.inspections, w.overdue] if w.has("overdue") else str(int(w.inspections))],
			["Faults found early", str(int(w.found))],
			[game.crew.grant if game.crew else "From the city for next week", "$" + Hud.money(w.grant)],
		])
	game.upkeep.day_done(r, v)
	game.fueling.day_done(v)
	game.skips.day_done(v)
	game.wreck.day_done(r, v)
	if r.on_call:
		v.add_child(_words("You're on call tonight. Keep the phone by the bed.", 17, UI.AMBER))
	foot.add_child(_button("Go home", func() -> void: game.go_home(), true))


func phone(j: Dictionary) -> void:
	show_("phone")
	var v := _panel("", 640, 0)
	v.add_child(UI.label(Hud.clock(fposmod(j.get("when", j.at), 1440.0) * 60.0) + ". The phone.", 34, UI.TEXT, true))
	v.add_child(_words("Dispatch: %s at %s." % [j.title.to_lower(), game.spot(j).name], 19))
	v.add_child(_words("\"%s\"" % j.text, 18, UI.MUTED))
	v.add_child(_words("Night calls pay time and a half. If you leave it, it waits until morning, and %s." % (game.crew.remembers if game.crew else "the city remembers"), 17, UI.MUTED))
	v.add_child(_button("Get up and go", func() -> void:
		close()
		game.desk.answer(j)
		if game.crew:
			game.crew.go_to(j)
		else:
			game.arrive(j.site, true), true))
	v.add_child(_button("Leave it for the morning", func() -> void:
		game.desk.leave(j)
		game.next_day()))


## The signals without power, the ones in most need first.
func _storm(v: VBoxContainer) -> void:
	var st := game.storms
	var b := _scroll(v)
	b.add_child(_words("On the truck: %d of %d stop signs, %s." % [st.signs_left(), Storms.SIGNS, "one generator" if st.generators_left() > 0 else "no generator"], 19))
	b.add_child(_words("A dark signal is an all-way stop by law, but many drivers go straight through. A stop sign at every approach makes it clear. A generator runs the whole signal, but there's only one. Some signals run on batteries for a while, then flash, then die. Do busy signals first.", 17, UI.MUTED))
	for r: Dictionary in st.worst():
		var s: SignalSite = r.site
		var now := Storms.state(s)
		var row := _card(b)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(s.d.name, 19, UI.TEXT, true))
		var power := "Power company says power by about %s" % Hud.clock(fposmod(game.signals.clock + maxf(300.0, r.area.left + r.area.slip), 86400.0)) if not r.area.on else "Power is back"
		if s.cab.source() == "battery":
			power = "On battery, about %d min left. %s" % [ceili(s.cab.battery.left / 60.0), power]
		elif s.cab.source() == "generator":
			power = "On the generator. " + power
		elif r.area.on and now in ["dark", "signs"]:
			power = "Power is back on the street but not here. See the calls."
		c.add_child(_words("%s cars an hour, %s away, %d approaches. %s." % [Hud.money(roundf(st.volume(s) / 10.0) * 10.0), Hud.distance(_far(s)), s.approaches.size(), power.trim_suffix(".")], 17, UI.MUTED))
		var w := UI.label(Storms.WORD[now], 17, {"dark": UI.RED, "signs": UI.AMBER, "flash": UI.AMBER, "normal": UI.GREEN}[now], true)
		if r.area.on and now == "normal" and not Storms._clean(s):
			w.text = "Running. Clean up"
			w.add_theme_color_override("font_color", UI.AMBER)
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(w)
		if _far(s) > 90.0:
			var way := game.skips.way("Go", s.at, func() -> void:
				close()
				game.arrive(s, true))
			var go := _button(way.text, way.act, now == "dark")
			go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(go)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(_button("Wait ten minutes", func() -> void:
		game.pass_time(10.0)
		if open_ == "tablet":
			show_("tablet")))
	foot.add_child(_button("Leave the rest to the morning crew", func() -> void: st.finish()))
	b.add_child(foot)


func stormed() -> void:
	if open_ == "tablet" and _tab == "Jobs":
		show_.call_deferred("tablet")


func weathered(r: Dictionary) -> void:
	into = null
	show_("result")
	var v := _panel("", 760, 0)
	v.add_child(UI.label("The storm is over", 34, UI.TEXT, true))
	v.add_child(UI.label("%d signals, %d minutes" % [r.count, r.minutes], 17, UI.MUTED))
	v.add_child(UI.stars(r.stars, r.total))
	var foot := v
	v = _scroll_if_long(v)
	for n: Array in r.notes:
		v.add_child(_words("%s%s" % ["%+d   " % n[0] if n[0] != 0 else "", n[1]], 17, UI.GREEN if n[0] > 0 else UI.MUTED))
	v.add_child(UI.label("Overtime $%s" % Hud.money(r.pay), 18))
	foot.add_child(_button("Continue", close, true))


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
	v.add_child(UI.label("Study filed", 34, UI.TEXT, true))
	v.add_child(UI.label(r.street.title(), 17, UI.MUTED))
	v.add_child(UI.stars(r.stars, r.total))
	var foot := v
	v = _scroll_if_long(v)
	for n: Array in r.notes:
		v.add_child(_words("%s%s" % ["%+d   " % n[0] if n[0] != 0 else "", n[1]], 17, UI.GREEN if n[0] > 0 else UI.MUTED))
	v.add_child(_words("Drivers now stop %.1f times instead of %.1f, and lose %d seconds instead of %d." % [r.after.stops, r.before.stops, roundi(r.after.street), roundi(r.before.street)], 17))
	v.add_child(UI.label("Invoice $%s" % Hud.money(r.pay), 18))
	foot.add_child(_button("Continue", func() -> void:
		_tab = "Jobs"
		show_("tablet"), true))


func _calls(v: VBoxContainer) -> void:
	var jobs := game.jobs
	var b := _scroll(v)
	if not jobs.active.is_empty():
		var j := jobs.active
		b.add_child(UI.label(j.title, 24, UI.TEXT, true))
		b.add_child(_words("%s, %s from here" % [j.site.d.name, Hud.distance(_far(j.site))], 17, UI.MUTED))
		b.add_child(_words("\"%s\"" % j.text, 19))
		b.add_child(BikePage.line(self, j))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 8)
		var way := {}
		row.add_child(_button("Show on the map", func() -> void:
			_tab = "Map"
			show_("tablet")))
		if _far(j.site) > 150.0:
			way = game.skips.way(game.bikes.skip(), j.site.at, func() -> void:
				close()
				game.arrive(j.site, true))
			row.add_child(_button(way.text, way.act))
		elif game.truck.too_high.distance_to(j.site.at) < 90.0 and (not game.truck.can_reach(game.truck.too_high) or game.truck.cars_below()) and not game.bikes.by_bike():
			row.add_child(_button("Move the truck there" if game.truck.kind != "crew" else "Have the bucket truck brought", func() -> void:
				close()
				game.bring_bucket(j.site.d.name, game.truck.too_high)))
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
		_why(b, way)
		b.add_child(UI.label("Before you leave", 20, UI.TEXT, true))
		for c: Array in jobs.checks():
			b.add_child(UI.check(c[0], c[1]))
		b.add_child(UI.label("Service report", 20, UI.TEXT, true))
		b.add_child(_words("What did you find?" if j.kind == "inspect" else ("What did you do?" if j.kind in Jobs.ORDERS else "What was the cause?"), 17, UI.MUTED))
		if _choices.is_empty() or (jobs.active.kind if j.kind != "inspect" else "none") not in _choices:
			_choices = jobs.choices()
			_cause = _choices[0] if _choices.size() == 1 else ""
		var group := ButtonGroup.new()
		for k: String in _choices:
			var cb := Button.new()
			cb.text = Jobs.cause(k)
			cb.toggle_mode = true
			cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
			for look: String in ["pressed", "hover_pressed"]:
				cb.add_theme_stylebox_override(look, UI.box(Color(UI.ACCENT, 0.2), 6, 10, UI.ACCENT, 2))
			cb.button_group = group
			cb.button_pressed = k == _cause
			cb.toggled.connect(func(on: bool) -> void:
				if on:
					_cause = k)
			b.add_child(cb)
		var done := _button("File the report", _file, true)
		done.disabled = not jobs.ready_to_close()
		b.add_child(done)
		if done.disabled:
			b.add_child(_words("You can file the report once everything above is done." if j.kind != "inspect" else "You can file the report once the signal is normal and locked. Anything you skip counts against the inspection.", 17, UI.MUTED))
		return
	b.add_child(_words("%s. %d jobs done%s." % [Jobs.LEVELS[jobs.level()], jobs.done_count, ", %.1f stars on average" % (float(jobs.stars_sum) / jobs.done_count) if jobs.done_count else ""], 17, UI.MUTED))
	if jobs.open.is_empty():
		b.add_child(_words("No calls. The phone will ring."))
	for j: Dictionary in jobs.open.duplicate():
		var row := _card(b)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(j.title, 21, UI.TEXT, true))
		c.add_child(_words("%s, %s away. Pays $%s." % [j.site.d.name, Hud.distance(_far(j.site)), Hud.money(j.pay)], 17, UI.MUTED))
		c.add_child(_words("\"%s\"" % j.text, 17))
		c.add_child(BikePage.line(self, j))
		var t := _button("Take the call", func() -> void:
			jobs.take(j)
			show_("tablet"), j == jobs.open[0])
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(t)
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
			b.add_child(_words("Lightning knocks out power to eight signals. Decide which to help first.", 17, UI.MUTED))
			var go := _button("Start a storm", func() -> void:
				if game.storms.start(game.player.global_position):
					_tab = "Jobs"
				show_("tablet"))
			go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.add_child(go)
		b.add_child(UI.label("Practice an inspection", 20, UI.TEXT, true))
		b.add_child(_words("A signal that seems to be running fine. Now and then one really is.", 17, UI.MUTED))
		var ins := _button("Inspect a signal", func() -> void:
			var near := game.signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("det_card", q) and q.d.coordinated and _far(q) < 1500.0)
			var j := game.career.inspection(near[Dice.city.randi() % near.size()] if not near.is_empty() else game.signals.nearest(game.player.global_position))
			var flaws := ["", "weak", "dim", "drift", "det"] + (["few"] if Jobs.suits("led_part", j.site) else [])
			j.info.flaw = flaws[Dice.city.randi() % flaws.size()]
			j.text = "Routine inspection."
			jobs.take(j)
			show_("tablet"))
		ins.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_child(ins)
		b.add_child(UI.label("Practice a fault", 20, UI.TEXT, true))
		b.add_child(_words("Pick one, and press %s any time to be walked through it step by step. The guided lessons start from the beginning." % Keys.title("coach"), 17, UI.MUTED))
		var learn := _button("Guided lessons", func() -> void: show_("lessons"))
		learn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_child(learn)
		var grid := HFlowContainer.new()
		var all := Jobs.kinds().merged(Roadside.all("KINDS", true))
		var causes := Roadside.all("CAUSES")
		for k: String in all:
			# A checkup has no cause, so its button says what it is.
			var plain: bool = Roadside.of_kind(k) != null and not causes.has(k)
			grid.add_child(_button(all[k][0] if plain else Jobs.cause(k), func() -> void:
				game.practise(k)
				show_("tablet")))
		b.add_child(grid)


## Why skipping a drive costs what it does, under the button for it.
func _why(b: VBoxContainer, way: Dictionary) -> void:
	if way.get("why", "") != "":
		b.add_child(_words(way.why, 17, UI.MUTED))


func _far(s: Variant) -> float:
	var p := game.player.global_position
	return Vector2(s.at.x - p.x, s.at.z - p.z).length()


## The causes to choose from for the job in hand, the same ones each time it is asked.
func causes() -> Array:
	if game.crew:
		return game.crew.pages.causes()
	var j := game.jobs.active
	if _choices.is_empty() or (j.kind if j.kind != "inspect" else "none") not in _choices:
		_choices = game.jobs.choices()
		_cause = ""
	return _choices


func file_from_phone(said: String) -> void:
	if game.crew:
		game.crew.pages.file(said)
	else:
		_cause = said
		_file()


func _file() -> void:
	var lesson := game.coach.lesson
	var kind: String = game.jobs.active.get("kind", "")
	if _cause == "":
		GameState.toast.emit("Pick the cause first.", "warn")
		return
	var upgrade: bool = game.jobs.active.get("info", {}).has("show")
	if upgrade:
		game.album.end(game.signals.views.get(game.jobs.active.site.id))
	var r := game.jobs.close(_cause)
	r.pictures = upgrade
	_choices = []
	r.kind = kind
	r.lesson = lesson
	_result(r)


func _result(r: Dictionary) -> void:
	show_("result")
	var v := _panel("", 720, 0)
	v.add_child(UI.label("Report filed", 34, UI.TEXT, true))
	v.add_child(UI.label("%s, %s" % [r.title, r.site.d.name], 17, UI.MUTED))
	v.add_child(UI.stars(r.stars, r.total))
	var foot := v
	v = _scroll_if_long(v)
	if r.get("pictures", false) and game.album.before and game.album.after:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		for q: Array in [["Before", game.album.before], ["After", game.album.after]]:
			var col := VBoxContainer.new()
			var pic := TextureRect.new()
			pic.texture = q[1]
			col.add_child(pic)
			col.add_child(UI.label(q[0], 15, UI.MUTED))
			row.add_child(col)
		v.add_child(row)
	for n: Array in r.notes:
		v.add_child(_words("%s%s" % ["%+d   " % n[0] if n[0] != 0 else "", n[1]], 17, UI.GREEN if n[0] > 0 else (UI.TEXT if n[0] < 0 else UI.MUTED)))
	if SignalGear.tell(r.kind, r.site) != "":
		v.add_child(_words("What gave it away: " + SignalGear.tell(r.kind, r.site), 17))
	v.add_child(UI.label("Invoice $%s    Parts $%s%s    %d minutes" % [Hud.money(r.pay), Hud.money(r.parts), Skips.on_report(r), int(r.minutes)], 18))
	if r.level > r.was:
		v.add_child(UI.label("Promoted to %s. You'll get new kinds of calls." % Jobs.LEVELS[r.level], 19, UI.GREEN))
	if r.lesson != "":
		if r.lesson not in GameState.learned:
			GameState.learned.append(r.lesson)
			GameState.save_settings()
		foot.add_child(_button("On to the next lesson", func() -> void: show_("lessons"), true))
	foot.add_child(_button("Continue" if r.lesson == "" else "Practice on my own", func() -> void:
		game.jobs.fill(game.player.global_position)
		_tab = "Jobs"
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
	v.add_child(_words("Each one is a real call with someone beside you, telling you what to do next and why. Do them in any order, or skip them.", 17, UI.MUTED))
	var list := _scroll(v)
	var next := true
	var lessons := _lessons_of(game.trade if game.started else GameState.trade)
	for id: String in lessons:
		var l: Array = lessons[id]
		var done: bool = id in GameState.learned
		var row := _card(list)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label(l[0], 22, UI.TEXT, true))
		c.add_child(_words(l[1], 17, UI.MUTED))
		if done:
			row.add_child(UI.icon_rect("check", 24, UI.GREEN))
			row.add_child(UI.label("Done", 18, UI.GREEN))
		var go := _button("Again" if done else "Start", func() -> void: game.lesson(id), next and not done)
		go.custom_minimum_size.x = 100
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(go)
		if not done:
			next = false


func _map_page(v: VBoxContainer) -> void:
	_map = StreetMap.new(game)
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_map)
	var s: Variant = game.jobs.active.get("site")
	if s:
		_map.chosen = s
		var a := game.player.global_position
		_map.centre((a + s.at) / 2.0, clampf(420.0 / maxf(300.0, a.distance_to(s.at)), 0.06, 0.6))
	else:
		_map.centre(game.player.global_position)
	var row := HBoxContainer.new()
	v.add_child(row)
	var what := _words("You're the round marker, the truck is the square one. Drag to move, scroll to zoom, click a signal.", 17, UI.MUTED)
	row.add_child(what)
	var way := {}
	var go := _button("Drive there now", func() -> void: way.act.call())
	# What it costs goes by what is chosen.
	var aim := func(to: Variant) -> void:
		way.merge(game.skips.way("Drive there now", to.at, func() -> void:
			close()
			game.arrive(to, true)), true)
		go.text = way.text
		go.visible = true
	go.visible = false
	if s:
		aim.call(s)
	row.add_child(go)
	row.add_child(_button(game.rescue.title(), func() -> void:
		close()
		game.rescue.go()))
	_map.picked.connect(func(q: Variant) -> void:
		aim.call(q)
		if not q is SignalSite:
			what.text = "%s, %s away. %s" % [q.d.name, Hud.distance(_far(q)), Roadside.of(q).about(q)]
			return
		what.text = "%s. %s signal, %s cabinet, %s." % [q.d.name, {"span": "Span wire", "post": "Post-mounted"}.get(q.d.style, "Mast arm"), {"nema_p": "large NEMA", "nema_m": "small NEMA", "rack_332": "332 rack", "rack_west": "tall rack"}[q.d.cabinet.kind], Hud.distance(_far(q)) + " away"])


# ---------------------------------------------------------------- the truck's bins

func _bins() -> void:
	var v := _panel("Van shelves" if game.crew and game.crew.vehicle == "van" else "Parts bins", 980, 700)
	v.add_child(_words("You can carry %d things. New parts are charged to the job when you install them." % Kit.CARRY, 17, UI.MUTED))
	var job := game.jobs.active
	if game.crew == null and job.get("kind", "") == "housings":
		if job.info.first and job.site.renew.is_empty():
			v.add_child(_button("Order the new heads for this signal", func() -> void:
				_count = {}
				_spec = {}
				show_("set"), true))
		elif job.info.get("crate", false):
			v.add_child(_button("Have the yard bring the new heads out (25 minutes)", func() -> void:
				game.jobs.load_crate(true)
				show_("bins"), true))
	if game.crew == null and job.get("kind", "") == "masts" and job.info.survey and job.site.masts.is_empty():
		v.add_child(_button("Order the new mast arms", func() -> void:
			_feet = {}
			show_("arms"), true))
	var two := HBoxContainer.new()
	two.size_flags_vertical = Control.SIZE_EXPAND_FILL
	two.add_theme_constant_override("separation", 24)
	v.add_child(two)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	two.add_child(left)
	left.add_child(UI.label("In the " + (game.crew.vehicle if game.crew else "truck"), 20, UI.TEXT, true))
	var b := _scroll(left)
	b.add_theme_constant_override("separation", 4)
	for k: String in Kit.stock:
		var row := HBoxContainer.new()
		row.add_child(_words(Kit.PARTS[k][0]))
		row.add_child(UI.label("$%s" % Hud.money(Kit.PARTS[k][1]), 17, UI.MUTED))
		var n := UI.label("%d left" % Kit.stock[k], 17, UI.MUTED if Kit.stock[k] > 0 else UI.RED)
		n.custom_minimum_size.x = 64
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(n)
		if game.desk.on():
			_order(row, k)
			b.add_child(row)
			continue
		var take := _button("Take" if Kit.stock[k] > 0 else "Order", func() -> void:
			if Kit.stock[k] > 0:
				if _ask_head(k):
					return
				if not Kit.load_up(k):
					GameState.toast.emit("Your hands are full. Put something back first.", "warn")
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
		right.add_child(_words("Nothing.", 17, UI.MUTED))
	for i in Kit.carried.size():
		var row := HBoxContainer.new()
		row.add_child(_words(Kit.title(Kit.carried[i])))
		row.add_child(_button("Put back" if Kit.carried[i].new else "Scrap", func() -> void:
			Kit.put_back(i)
			show_("bins")))
		right.add_child(row)


var _head := ""                     # the sort of signal head that is being asked for
var _count := {}                     # heads on an order, by kind
var _spec := {}                     # and how it is to be

## A signal head comes in many kinds, so the truck asks which.
func _ask_head(k: String) -> bool:
	var type := HeadSwap.type_of(k)
	if type == "":
		return false
	_head = k
	_spec = HeadSwap.clean(_spec, type)
	show_("head")
	return true


## The order for all the heads of a signal: how many of each kind, and how all of them look.
func _order_set() -> void:
	var s: SignalSite = game.jobs.active.site
	if not _spec.has("body") or not _spec.has("plate"):
		_spec = {"body": Housings.casing(s.id, s.d).body, "plate": "border"}
	var v := _panel("New heads for %s" % s.d.name, 1080, 0)
	for d: Array in game.jobs.active.deeds:
		if d[0] == "listed_as":
			v.add_child(_words(d[1], 17, UI.MUTED))
	for q: Array in [["Housing, the same for all", "body", HeadSwap.PAINTS], ["Backplate", "plate", HeadSwap.PLATES]]:
		v.add_child(UI.label(q[0], 20, UI.TEXT, true))
		var names: Dictionary = q[2]
		v.add_child(_tabs(names.values(), names[_spec[q[1]]], func(t: String) -> void:
			_spec[q[1]] = names.find_key(t)
			show_("set")))
	v.add_child(UI.label("How many of each", 20, UI.TEXT, true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 40)
	v.add_child(grid)
	for t: String in HeadSwap.PARTS:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 12)
		row.add_child(_words(Kit.PARTS[HeadSwap.PARTS[t]][0], 18))
		var less := _button("Fewer", func() -> void:
			_count[t] = maxi(0, int(_count.get(t, 0)) - 1)
			show_("set"))
		less.disabled = int(_count.get(t, 0)) == 0
		row.add_child(less)
		row.add_child(UI.label(str(int(_count.get(t, 0))), 20))
		row.add_child(_button("More", func() -> void:
			_count[t] = mini(Renewal.MOST, int(_count.get(t, 0)) + 1)
			show_("set")))
		grid.add_child(row)
	v.add_child(_button("Send the order", func() -> void: send_set(_count, _spec), true))


var _feet := {}                      # the arms on an order: pole -> feet
var _finish := "galv"

## The order for the mast arms of a signal: the size of each by what was measured, and what all of them are coated with.
func _order_arms() -> void:
	var s: SignalSite = game.jobs.active.site
	var v := _panel("New mast arms for %s" % s.d.name, 900, 0)
	v.add_child(_words("The maker has arms in steps of five feet and cuts each one to your measure. Take the shortest that will do.", 17, UI.MUTED))
	v.add_child(_tabs(MastWork.FINISHES.values(), MastWork.FINISHES[_finish], func(t: String) -> void:
		_finish = MastWork.FINISHES.find_key(t)
		show_("arms")))
	var known := game.jobs.corners("surveyed")
	for pi: int in MastWork.masts(s):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(_words("%s: %s" % [MastWork.corner(s, pi), "%s needed" % MastView.feet(MastWork.reach(s.d.poles[pi])) if pi in known else "not measured yet"], 18))
		var n: int = _feet.get(pi, 0)
		var i := MastWork.SIZES.find(n)
		var less := _button("Shorter", func() -> void:
			_feet[pi] = MastWork.SIZES[i - 1]
			show_("arms"))
		less.disabled = i < 1
		row.add_child(less)
		row.add_child(UI.label("%d ft" % n if n else "none", 20))
		var more := _button("Longer", func() -> void:
			_feet[pi] = MastWork.SIZES[i + 1]
			show_("arms"))
		more.disabled = i == MastWork.SIZES.size() - 1 or not pi in known
		row.add_child(more)
		v.add_child(row)
	v.add_child(_button("Send the order", func() -> void: send_arms(_feet, _finish), true))


func send_arms(n: Dictionary, finish: String) -> void:
	var s: SignalSite = game.jobs.active.site
	var all := MastWork.masts(s).size()
	if game.jobs.corners("surveyed").size() < all or game.jobs.corners("marked").size() < all:
		GameState.toast.emit("Measure every arm and mark every new foundation first.", "warn")
		return
	var no := MastWork.mistake(s, n)
	if no != "":
		GameState.deed.emit("miscount", s, null)
		GameState.toast.emit(no, "warn")
		return
	s.masts = MastWork.blank(finish)
	GameState.deed.emit("ordered", s, null)
	GameState.toast.emit("Ordered. The utilities come and mark their lines, and then the drill rig can start.", "good")
	GameState.remake.emit(s)
	close()


func send_set(n: Dictionary, look: Dictionary) -> void:
	var s: SignalSite = game.jobs.active.site
	var no := Renewal.mistake(s, look.plate, n)
	if no != "":
		if not "backplates" in no:
			GameState.deed.emit("miscount", s, null)
		GameState.toast.emit(no, "warn")
		return
	Renewal.order(s, look.body, look.plate)
	GameState.deed.emit("ordered", s, null)
	GameState.toast.emit("Ordered. The yard gets the set ready, one approach at a time.", "good")
	GameState.remake.emit(s)
	close()


func _new_head() -> void:
	var v := _panel(Kit.PARTS[_head][0], 760, 0)
	v.add_child(_words("It has to look like the others at the signal and fit the bracket that's up there.", 17, UI.MUTED))
	var job := game.jobs.active
	if game.crew == null and not job.is_empty():
		for d: Array in job.deeds:
			if d[0] == "noted":
				v.add_child(_words("You wrote down: %s." % d[1], 18))
				break
	for q: Array in [["Housing", "body", HeadSwap.PAINTS], ["Backplate", "plate", HeadSwap.PLATES], ["Bracket", "mount", HeadSwap.MOUNTS]]:
		if _head == HeadSwap.PARTS.ped and q[1] != "body":
			continue
		v.add_child(UI.label(q[0], 20, UI.TEXT, true))
		var names: Dictionary = q[2]
		v.add_child(_tabs(names.values(), names[_spec[q[1]]], func(t: String) -> void:
			_spec[q[1]] = names.find_key(t)
			show_("head")))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.add_child(_button("Take it", func() -> void:
		if not Kit.load_up(_head, _spec):
			GameState.toast.emit("Your hands are full. Put something back first.", "warn")
		show_("bins")))
	foot.add_child(_button("Back", func() -> void: show_("bins")))
	v.add_child(foot)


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
	var rows := [["Phase"], ["Movement"], ["Speed, 85th (mph)"], ["Min green"], ["Min green, bicycles"], ["Passage"], ["Max 1"], ["Yellow"], ["All red"], ["Walk"], ["Walk before green"], ["Ped clearance"], ["Crossing (ft)"], ["Recall"]]
	for q: int in use:
		var ph: Dictionary = _site.d.phases[str(q)]
		var ped: bool = p.ped_use[q]
		var vals := [str(q), "Left" if q % 2 else "Through", str(int(p.speed[q])), "%.0f" % p.min_green[q], "%.0f" % p.bike_min[q] if p.bike_need[q] > 0.0 else "", "%.1f" % p.passage[q], "%.0f" % p.max1[q], "%.1f" % p.yellow[q], "%.1f" % p.red[q], "%.0f" % p.walk[q] if ped else "", "%.0f" % p.adv_walk[q] if p.adv_walk[q] > 0.0 else "", "%.0f" % p.ped_clear[q] if ped else "", "%.0f" % p.crossing_ft[q] if ped else "", "Min" if p.recall[q] else ""]
		for i in rows.size():
			rows[i].append(vals[i])
	b.add_child(UI.label("Phase timing (seconds)", 20, UI.TEXT, true))
	_table(b, rows)
	if p.bike_ch > 0:
		b.add_child(UI.label("Bicycle signal", 20, UI.TEXT, true))
		_table(b, [["Channel", "Green with phases", "Yellow", "All red", "In flash"], [str(p.bike_ch), "2 and 6", "%.1f" % p.yellow[2], "%.1f" % p.red[2], "Yellow" if p.flash_color[2] == 2 else "Red"]])
	if p.rail_phase > 0:
		b.add_child(UI.label("Railroad preemption", 20, UI.TEXT, true))
		_table(b, [["Track phase", "Track green", "Then", "Interconnect"], [str(p.rail_phase), "%d s" % roundi(p.rail_need), "Phases that don't cross the track", "Closed with no train"]])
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
	var v := _panel("", 940, 0)
	v.add_child(UI.label("Paused", 34, UI.TEXT, true))
	v.add_child(UI.bend())
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 36)
	v.add_child(two)
	var a := VBoxContainer.new()
	a.custom_minimum_size.x = 340
	a.add_theme_constant_override("separation", 12)
	two.add_child(a)
	a.add_child(_button("Continue", close, true, "play"))
	a.add_child(_button("Settings", func() -> void:
		_was = "pause"
		show_("settings"), false, "sliders"))
	if not game.roaming:
		a.add_child(_button("Play together" if not Party.on else "Who is here", func() -> void: show_("together"), false, "person"))
	a.add_child(_button("Put me back by the " + (game.crew.vehicle if game.crew else "truck"), func() -> void:
		close()
		game.unstick(), false, "undo"))
	a.add_child(_button(game.rescue.title(), func() -> void:
		close()
		game.rescue.go(), false, "road"))
	var kept: bool = not game.work.practice
	a.add_child(_button("Save and exit to main menu" if kept else "Exit to main menu", _leave.bind(false), false, "save" if kept else "undo"))
	a.add_child(_button("Save and quit" if kept else "Quit", _leave.bind(true), false, "quit"))
	for b: Button in a.get_children():
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var ago := game.keeper.ago()
	if ago != "":
		a.add_child(_words(ago, 17, UI.MUTED))
	# What was I doing?
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 8)
	two.add_child(c)
	var j: Dictionary = game.work.active
	if game.roaming:
		c.add_child(UI.label("Free roam", 24, UI.TEXT, true))
		c.add_child(_words(Keys.fill("Nobody needs you anywhere. {map} opens the map, to go wherever you like."), 18, UI.MUTED))
	elif j.is_empty():
		c.add_child(UI.label("No call taken", 24, UI.TEXT, true))
		c.add_child(_words("%d calls are waiting. %s opens the %s." % [game.work.open.size(), Keys.title("tablet"), game.devices.at_hand()], 18, UI.MUTED))
	else:
		c.add_child(UI.label(j.title, 24, UI.TEXT, true))
		var at: Vector3 = game.spot(j).at
		c.add_child(_words("%s, %s from here" % [game.spot(j).name, Hud.distance(Vector2(at.x - game.player.global_position.x, at.z - game.player.global_position.z).length())], 18, UI.MUTED))
		c.add_child(_words("\"%s\"" % j.text, 18))
		for q: Array in game.work.checks():
			c.add_child(UI.check(q[0], q[1]))
		var after := game.keeper.promise()
		if after != "":
			c.add_child(_words(after, 18, UI.AMBER if "starts over" in after or "won't" in after else UI.MUTED))
	c.add_child(_words(Keys.fill("{use}  use     {work}  longer work     {tablet}  tablet     {torch}  flashlight"), 17, UI.MUTED))


## Out of the game, or back to the front page. Whoever would be cut off is thought of first, and nobody leaves believing
## that something was saved when it was not.
func _leave(out: bool, sure := false) -> void:
	var others := Party.who.size() - 1 if Party.on and Party.host else 0
	if others > 0 and not sure:
		_question("Leave the others?", "%s playing in your company. When you leave, it closes for everyone, and each of them goes back to their own game." % ("Somebody else is" if others == 1 else "%d other people are" % others), [["Stay", show_.bind("pause")], ["Leave", _leave.bind(out, true)]])
		return
	game.save_now()
	Saves.finish()
	var why := Saves.trouble()
	if why != "":
		_question("It wasn't saved", why, [["Try again", _leave.bind(out, true)], ["Go back to the game", show_.bind("pause")], ["Leave without saving", _go.bind(out)]])
		return
	_go(out)


func _go(out: bool) -> void:
	if out:
		get_tree().quit()
		return
	get_tree().paused = false
	Party.leave()
	get_tree().reload_current_scene()


## A question over the page that is open. The first answer is the safe one, and the keyboard starts there.
func _question(title: String, text: String, answers: Array) -> void:
	_clear()
	var v := _panel("", 520, 0)
	v.add_child(UI.label(title, 26, UI.TEXT, true))
	v.add_child(_words(text, 18, UI.MUTED))
	for a: Array in answers:
		v.add_child(_button(a[0], a[1], a == answers[0]))
	_focus.call_deferred()


## The page that is open, drawn again because something on it changed. The keyboard stays on the button it was on.
func again() -> void:
	var on := _hold.get_viewport().gui_get_focus_owner() as Button
	var text := on.text if on else ""
	show_(open_)
	if text != "":
		for b: Button in _root.find_children("*", "Button", true, false):
			if b.text == text and not b.disabled:
				b.grab_focus()
				return


# ---------------------------------------------------------------- the front page

var _about: Label                   # what the trade in question is, below the cards

const SIGNAL := ["Traffic signals", "signal", "Cabinets, timing and the heads over the road, at %d intersections.", "Open cabinets with the right key, read the monitor, trace the fault and fix it. Retime a street. Head out in the storm."]


## The headings of the front page, in order. A crew says which is its own; one that is not here comes after.
const GROUPS := ["Streets and signals", "Utilities", "Public works", "Emergency services", "Transit"]


## Every trade: id -> [name, icon, one line, what the work is].
func _trades() -> Dictionary:
	var out := {"signal": SIGNAL}
	for c: Crew in game.crews.values():
		out[c.id] = [c.title, c.icon, c.blurb, c.pitch]
	return out


func _lessons_of(t: String) -> Dictionary:
	return game.crews[t].lessons() if game.crews.has(t) else Coach.here(game.signals.sites)


func _title() -> void:
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(UI.BG, 0.95), Color(UI.BG, 0.93), Color(UI.BG, 0.0)])
	# Dark as far as the words go, however large they are.
	var edge := 704.0 / get_viewport().get_visible_rect().size.x
	g.gradient.offsets = PackedFloat32Array([0.0, minf(edge, 0.98), minf(edge * 1.55, 1.0)])
	g.width = 512
	shade.texture = g
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 64
	v.offset_right = 64 + 620
	v.offset_top = 48
	v.offset_bottom = -40
	v.add_theme_constant_override("separation", 14)
	_root.add_child(v)
	if _short():
		v.offset_top = 24
		v.offset_bottom = -20
	v.add_child(UI.wordmark())
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	v.add_child(gap)
	if _asked == "":
		_front(v)
	else:
		# The largest words do not fit with all of it: the page scrolls, and the foot stays.
		var page := _scroll(v)
		page.add_theme_constant_override("separation", 14)
		_trade_page(page, _asked)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	v.add_child(foot)
	foot.add_child(_button("Settings", func() -> void:
		_was = "title"
		show_("settings"), false, "sliders"))
	foot.add_child(_button("Play together", func() -> void: show_("together"), false, "person"))
	foot.add_child(_button("Credits", _credits, false, "person"))
	foot.add_child(_button("Quit", func() -> void: get_tree().quit(), false, "quit"))
	var ver := UI.label("Version " + str(ProjectSettings.get_setting("application/config/version")), 17, UI.MUTED)
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	foot.add_child(ver)


## What a trade's career has come to, or nothing when there is none: [grade, a line about it].
func _story(trade: String) -> Array:
	var c: Crew = game.crews.get(trade)
	var file := c.file() if c else Jobs.FILE
	var d := Saves.open(file)
	if d.is_empty():
		return []
	var n := 0
	var at: Array = c.steps if c else Jobs.STEPS
	for i in at.size():
		if int(d.get("done", 0)) >= int(at[i]):
			n = i
	var now := float(d.get("shop", {}).get("now", Career.START))
	return [(c.levels if c else Jobs.LEVELS)[n], "%s, week %d. %d calls closed." % [Career.DAYS[int(now / 1440.0) % 7], int(now / 1440.0) / 7 + 1, int(d.get("done", 0))]]


## A small window or large words: there is little height beside the name and the foot.
func _short() -> bool:
	return get_viewport().get_visible_rect().size.y < 600.0


## The way back to work, and every trade under the heading of its kind. There are more than fit: they scroll,
## and the foot stays. With little height all of it scrolls.
func _front(v: VBoxContainer) -> void:
	var page := v
	var list: VBoxContainer = _scroll(v) if _short() else null
	if list:
		v = list
	var last := _story(GameState.trade)
	if not last.is_empty():
		var b := _button("Continue", func() -> void: game.begin("continue"), true, "play")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_override("font", UI.display_font())
		b.add_theme_font_size_override("font_size", 26)
		b.custom_minimum_size.y = 58
		v.add_child(b)
		v.add_child(_words("%s. %s  %s" % [_trades().get(GameState.trade, SIGNAL)[0], last[0] + ".", last[1]], 18, UI.MUTED))
		var left := game.keeper.waiting(game.crews.get(GameState.trade))
		if left != "":
			v.add_child(_words(left, 18, UI.TEXT))
	else:
		v.add_child(_words("Choose your trade. They all work in the same city, and each has its own career.", 20))
	_map_picker(v)
	if not Party.on:
		adder.show_on(v)
	var trades := _trades()
	if Party.on:
		v.add_child(_words(game.together.line(), 18, UI.GREEN))
	if list == null:
		list = _scroll(v)
	# On top of what scrolls, so that it takes no height from the trades in a small window.
	if not Party.on:
		_roam_row(list)
	var view := list.get_parent().get_parent() as ScrollContainer
	var small := trades.size() > 3
	var groups := {}
	for g: String in GROUPS:
		groups[g] = []
	for t: String in trades:
		groups.get_or_add(game.crews[t].group if game.crews.has(t) else GROUPS[0], []).append(t)
	for g: String in groups:
		if not groups[g].is_empty():
			var title := UI.label(g, 19, UI.MUTED, true)
			list.add_child(title)
			_cards(list, view, title, groups[g], small, last.is_empty())
	# So many cards have no room for words: what the one under the mouse or the keyboard is about stands below them.
	_about = null
	if small:
		_about = _words("", 18)
		_about.custom_minimum_size.y = 54
		page.add_child(_about)
		_tell_about(GameState.trade if trades.has(GameState.trade) else "signal")


## A day off: beside the careers, on whichever map is picked.
func _roam_row(v: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	row.add_child(_button("Free roam", game.free_roam, false, "pin"))
	var what := _words("No job, no clock to punch. Wander around %s on foot, by bike or in a pickup." % game.main.map.name, 18, UI.MUTED)
	what.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(what)


func _tell_about(t: String) -> void:
	if is_instance_valid(_about):
		_about.text = "%s. %s" % [_trades()[t][0], _blurb(t)]


## The cards of one kind of trade.
func _cards(list: VBoxContainer, view: ScrollContainer, title: Label, of: Array, small: bool, fresh: bool) -> void:
	var trades := _trades()
	var row := GridContainer.new()
	row.columns = 3 if small else 2
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 12)
	list.add_child(row)
	for t: String in of:
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UI.box(UI.SURFACE, 10, 12 if small else 18, UI.BORDER, 1))
		row.add_child(p)
		var c := VBoxContainer.new()
		c.add_theme_constant_override("separation", 5 if small else 10)
		p.add_child(c)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		c.add_child(head)
		head.add_child(UI.icon_rect(trades[t][1], 26 if small else 34, UI.ACCENT))
		head.add_child(UI.label(trades[t][0], 21 if small else 26, UI.TEXT, true))
		var text := _words(_blurb(t), 18, UI.MUTED)
		text.custom_minimum_size.y = 84
		text.visible = not small
		c.add_child(text)
		var story := _story(t)
		c.add_child(UI.label(story[0] if not story.is_empty() else ("Not started" if Keeper.about(Keeper.file_of(game.crews.get(t))) == "" else "Can't be opened"), 18))
		var open := _button("Open", func() -> void:
			_asked = t
			show_("title"), fresh and t == "signal")
		c.add_child(open)
		p.mouse_entered.connect(_tell_about.bind(t))
		open.mouse_entered.connect(_tell_about.bind(t))
		open.focus_entered.connect(_tell_about.bind(t))
		# The keyboard brings the whole card into view, name and all, once the page has its size.
		open.focus_entered.connect(func() -> void:
			await get_tree().process_frame
			if is_instance_valid(p) and p.is_inside_tree():
				if p.get_index() < row.columns:
					view.ensure_control_visible(title)
					# What has just been scrolled stands in its new place a frame later, and the card is measured there.
					await get_tree().process_frame
				if is_instance_valid(p) and p.is_inside_tree():
					view.ensure_control_visible(p))
	# A kind with one or two trades keeps its cards as wide as the rest.
	for i in maxi(0, row.columns - of.size()):
		var room := Control.new()
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(room)


func _blurb(t: String) -> String:
	var s: String = _trades()[t][2]
	return s % int(game.main.map.signals) if "%d" in s else s


## Where to play, when there is more than one map here. False when there is nothing to choose, and while others are in the
## same company, who are all on the one map. A map that is here and cannot be opened is named, with the reason.
func _map_picker(v: VBoxContainer) -> bool:
	var maps := Maps.all()
	var lost: String = game.main.missed
	for q: Array in Maps.shut():
		v.add_child(_words("%s %s.%s" % [q[0], q[1], _instead() if q[2] == lost else ""], 18, UI.AMBER))
		if q[2] == lost:
			lost = ""
	if lost != "" and not Maps.has(lost):
		var name_ := Maps.name_of(lost)
		v.add_child(_words((name_ if name_ != "another city" else "The map you last played on") + " isn't installed on this computer any more." + _instead(), 18, UI.AMBER))
	if maps.size() < 2 or Party.on:
		return false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	v.add_child(row)
	row.add_child(UI.label("Where to play", 18, UI.MUTED))
	var o := OptionButton.new()
	o.name = "Maps"
	for i in maps.size():
		o.add_item(Maps.titled(maps[i]))
		if maps[i].id == game.main.map.id:
			o.select(i)
	o.item_selected.connect(func(i: int) -> void:
		GameState.map_id = maps[i].id
		GameState.save_settings()
		get_tree().reload_current_scene())
	row.add_child(o)
	if game.main.map.get("about", "") != "":
		v.add_child(_words(game.main.map.about, 18, UI.MUTED))
	if game.main.map.get("early", false):
		v.add_child(_words("This is an early look. You can work every job here, but we're still finishing the streets and buildings.", 18, UI.MUTED))
	return true


func _instead() -> String:
	return " You're in %s for now, and what you left there is safe." % game.main.map.name


func _trade_page(v: VBoxContainer, t: String) -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	v.add_child(head)
	var what: Array = _trades()[t]
	head.add_child(UI.icon_rect(what[1], 40, UI.ACCENT))
	var l := UI.label(what[0], 34, UI.TEXT, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	head.add_child(_button("Back", func() -> void:
		_asked = ""
		show_("title")))
	v.add_child(_words(what[3], 19))
	if t in ["fire", "engine"]:
		v.add_child(_flashing())
	if not _map_picker(v):
		v.add_child(_words(Maps.titled(game.main.map), 18, UI.MUTED))
	var story := _story(t)
	var fresh := story.is_empty() and not GameState.learned.any(func(id: String) -> bool: return _lessons_of(t).has(id))
	var go := func(how: String) -> void:
		GameState.trade = t
		GameState.save_settings()
		game.begin(how)
	var list: Array[Button] = []
	var shut := Keeper.about(Keeper.file_of(game.crews.get(t)))
	if shut != "":
		v.add_child(_words(shut, 18, UI.AMBER))
	if not story.is_empty():
		v.add_child(UI.label("%s. %s" % story, 19))
		var left := game.keeper.waiting(game.crews.get(t))
		if left != "":
			v.add_child(_words(left, 18, UI.MUTED))
		list.append(_button("Continue this career", go.bind("continue"), true, "play"))
	if fresh:
		list.append(_button("New here? Start with the guided lessons", _teach.bind(t), true, "book"))
	if (story.is_empty() or not Party.on or Party.host) and not Saves.newer(Keeper.file_of(game.crews.get(t))):
		list.append(_button("Start a new career", func() -> void:
			if story.is_empty():
				go.call("new")
			else:
				_confirm_new(), false, "briefcase"))
	if not fresh:
		list.append(_button("Guided lessons", _teach.bind(t), false, "book"))
	list.append(_button("Practice any fault", go.bind("practice"), false, "wrench"))
	for b in list:
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 48
		v.add_child(b)


## Alarms flash: said before the first one, with the way to stop it beside it.
func _flashing() -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.SURFACE, 8, 14, UI.AMBER, 1))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	p.add_child(row)
	var i := UI.icon_rect("warn", 30, UI.AMBER)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(i)
	row.add_child(_words("This trade has bright lights that flash once a second, and loud horns. If you're sensitive to flashing lights, turn on Less flashing.", 17))
	var b := CheckButton.new()
	b.text = "Less flashing"
	b.button_pressed = GameState.reduce_flashing
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.toggled.connect(func(on: bool) -> void:
		GameState.reduce_flashing = on
		GameState.save_settings())
	row.add_child(b)
	return p


func _teach(t: String) -> void:
	GameState.trade = t
	show_("lessons")


func _credits() -> void:
	_clear()
	_back.visible = true
	open_ = "lessons"
	var v := _panel("Credits", 820, 700)
	var x := v.get_child(0).get_child(1) as Button
	x.text = "Back"
	x.pressed.disconnect(close)
	x.pressed.connect(func() -> void: show_("title"))
	x.grab_focus.call_deferred()
	var b := _scroll(v)
	for p: Array in Guide.CREDITS:
		b.add_child(UI.label(p[0], 22, UI.TEXT, true))
		b.add_child(_words(p[1].replace("{city}", Maps.city()), 18, UI.MUTED))
	b.add_child(UI.label("Recorded sounds", 22, UI.TEXT, true))
	b.add_child(_words("Most sounds in the game are made by the game itself. These were recorded by people who gave them to everybody (CC0). Thank you!", 18, UI.MUTED))
	for q: Array in Recordings.thanks():
		b.add_child(_words("%s: %s" % [q[0], ", ".join(q[1].map(func(s: Dictionary) -> String: return "\u201c%s\u201d" % s.name))], 18, UI.MUTED))
	# There is nothing to press in it, so that a keyboard or a gamepad gets down the page the words themselves can be gone to.
	for l: Label in b.get_children():
		l.focus_mode = Control.FOCUS_ALL
		l.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _confirm_new() -> void:
	_clear()
	_asking = true
	_focus.call_deferred()
	var v := _panel("", 460, 0)
	v.add_child(UI.label("Start a new career?", 26, UI.TEXT, true))
	v.add_child(_words("Your money, your grade and your record so far will be replaced." + (" So will the calls you left in other cities." if not Saves.open(Keeper.file_of(game.crews.get(_asked if _asked != "" else GameState.trade))).get("maps", {}).is_empty() else ""), 17, UI.MUTED))
	v.add_child(_button("Start over", func() -> void:
		GameState.trade = _asked if _asked != "" else GameState.trade
		GameState.save_settings()
		game.begin("new")))
	v.add_child(_button("Keep my career", func() -> void: show_("title"), true))


func _settings() -> void:
	var tools := {SIGNAL[0]: ["Hands", "Keys", "Meter"]}
	for c: Crew in game.crews.values():
		tools[c.title] = c.tools
	_hold.add_child(SettingsPage.new(func() -> void: show_(_was), tools))
