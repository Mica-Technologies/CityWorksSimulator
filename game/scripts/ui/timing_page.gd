class_name TimingPage
extends VBoxContainer
## The tablet's Timing page: the study on offer, or the one at hand with its diagram, plan and steps.

var game: Game
var win: Windows
var pro: Projects
var _ts: TimeSpace
var _bands_l: Label
var _rows := {}


func _init(g: Game, w: Windows) -> void:
	game = g
	win = w
	pro = g.projects
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)


func _ready() -> void:
	if pro.active.is_empty():
		_offer()
	else:
		_study()


func _again() -> void:
	pro.changed.emit()


func _offer() -> void:
	add_child(UI.label("Timing studies", 24, UI.TEXT, true))
	add_child(win._words("Signals on a street are timed so a driver who leaves one on green hits the next one green too. Traffic changes and clocks drift, so every few years an engineer counts the cars and retimes the street.", 17, UI.MUTED))
	if pro.offer.is_empty():
		pro.find_one()
	if pro.offer.is_empty():
		add_child(win._words("No street needs one right now.", 17))
		return
	var o := pro.offer
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, 16))
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(UI.label(o.street.title(), 22, UI.TEXT, true))
	v.add_child(win._words("%d signals over %s. %s. Pays $%s." % [o.street.sites.size(), Hud.distance(o.street.length()), Corridor.PERIODS[o.period][0], Hud.money(o.pay)], 17, UI.MUTED))
	v.add_child(win._words("\"%s\"" % ["I hit every single red on my way to work.", "It's the middle of the day and I still stop at every light.", "It takes longer to get out of town than to drive home from there."][o.period], 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	row.add_child(win._button("Take the study", func() -> void: pro.take(o), true))
	row.add_child(win._button("Another street", func() -> void:
		pro.offer = {}
		pro.find_one()
		_again()))


func _study() -> void:
	var o := pro.active
	var c: Corridor = o.street
	var top := HBoxContainer.new()
	add_child(top)
	var name_ := UI.label("%s  ·  %s" % [c.title(), Corridor.PERIODS[o.period][0].to_lower()], 22, UI.TEXT, true)
	name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_)
	_bands_l = UI.label("", 17, UI.MUTED)
	top.add_child(_bands_l)
	var b := win._scroll(self)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 16)
	b.add_child(mid)
	_ts = TimeSpace.new(c, o.plans)
	_ts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ts.result = o.test if not o.test.is_empty() else (o.before if o.plans == o.was else {})
	_ts.runs = o.runs.slice(-2)
	_ts.dragged.connect(func(i: int) -> void:
		_ts.result = {}
		_rows[i].text = str(roundi(o.plans[i].offset))
		_tell())
	_ts.dropped.connect(func() -> void:
		o.test = {}
		_again())
	mid.add_child(_ts)
	mid.add_child(_steps())
	b.add_child(_controls())
	b.add_child(_table())
	b.add_child(_numbers())
	_tell()


func _tell() -> void:
	var o := pro.active
	var c: Corridor = o.street
	var s := c.bands(o.plans)
	_bands_l.text = "Green band %d s toward %s, %d s back" % [s[0], c._cross(c.sites.size() - 1), s[2]] if pro.same_cycle() else "No bands: the cycles differ"


func _steps() -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 350
	v.add_theme_constant_override("separation", 7)
	var next := true
	for s: Array in pro.steps():
		v.add_child(UI.check(s[0], s[1], 18, UI.GREEN if s[1] else (UI.TEXT if next else UI.MUTED)))
		if next and not s[1]:
			v.add_child(win._words(s[2], 17, UI.MUTED))
			next = false
	var row := HFlowContainer.new()
	v.add_child(row)
	var o := pro.active
	var near: Corridor = o.street
	for i in near.sites.size():
		if not pro.here(i):
			continue
		if not o.counted.has(i):
			row.add_child(win._button("Count here for an hour", func() -> void: pro.count(i), true))
		var cab: Cabinet3D = game.signals.cabs.get(near.sites[i].id)
		if i == o.mute and not pro.current_in(i):
			var load_ := win._button("Load the plan here", func() -> void: pro.load_here(i), true)
			load_.disabled = cab == null or not cab.open or pro.valid() != ""
			load_.tooltip_text = "Open the cabinet first"
			row.add_child(load_)
	if pro.all_in() and o.plans != o.was and not pro.in_period():
		row.add_child(win._button("Wait for the %s" % Corridor.PERIODS[o.period][0].to_lower(), func() -> void: pro.wait_for_period()))
	for q: Array in [["Go to %s" % near._cross(o.busy), o.busy, not o.counted.has(o.busy)], ["Go to %s" % near._cross(o.mute), o.mute, o.counted.has(o.busy) and not o.sent.is_empty() and not pro.current_in(o.mute)], ["Go to the start", 0, pro.all_in() and o.plans != o.was and not pro.driven()]]:
		if q[2] and not pro.here(q[1]):
			var way := game.skips.way(q[0], near.sites[q[1]].at, func() -> void:
				win.close()
				game.arrive(near.sites[q[1]], true))
			row.add_child(win._button(way.text, way.act))
			break
	return v


func _stepper(text: String, less: Callable, more: Callable) -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	var l := UI.label(text, 17)
	l.custom_minimum_size.x = 42
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(_small("−", less))
	h.add_child(l)
	h.add_child(_small("+", more))
	return [h, l]


func _small(t: String, act: Callable) -> Button:
	var b := win._button(t, act)
	b.custom_minimum_size = Vector2(34, 0)
	b.add_theme_stylebox_override("normal", UI.box(UI.RAISED, 5, 4, UI.LINE, 1))
	return b


func _changed() -> void:
	pro.active.test = {}
	_again()


func _set_cycle(cycle: float) -> void:
	var o := pro.active
	var c: Corridor = o.street
	cycle = clampf(cycle, c.least_cycle(), 180.0)
	for i in c.sites.size():
		var was: Dictionary = o.plans[i]
		var r := c.room(i, cycle)
		var share := clampf(roundf(Corridor.main_of(was, c.sites[i].ctl.prog) / maxf(was.cycle, 1.0) * cycle), r[0], r[1])
		o.plans[i] = c.make(i, cycle, share, roundf(was.offset / maxf(was.cycle, 1.0) * cycle), pro.known()[i])
	_changed()


func _controls() -> Control:
	var o := pro.active
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	var cyc: float = o.plans[0].cycle
	row.add_child(UI.label("Cycle for all", 17))
	row.add_child(_stepper(str(roundi(cyc)) if pro.same_cycle() else "mixed", func() -> void: _set_cycle(cyc - 5.0), func() -> void: _set_cycle(cyc + 5.0))[0])
	if GameState.help > 0:
		var share := win._button("Share the green by traffic", func() -> void:
			var c: Corridor = o.street
			for i in o.plans.size():
				var r := c.room(i, o.plans[i].cycle)
				o.plans[i] = c.make(i, o.plans[i].cycle, roundf(clampf(c.fair(i, o.plans[i].cycle, pro.known()[i]) + cyc * 0.03, r[0], r[1])), o.plans[i].offset, pro.known()[i])
			_changed())
		share.disabled = not pro.same_cycle()
		row.add_child(share)
		var line := win._button("Line up the greens", func() -> void: pro.best_offsets())
		line.disabled = not pro.same_cycle()
		row.add_child(line)
	row.add_child(win._button("Start over", func() -> void:
		o.plans = o.was.duplicate(true)
		_changed()))
	var why := pro.valid()
	var run := win._button("Running…" if pro.busy() else "Try it on paper", pro.try_out, o.test.is_empty())
	run.disabled = pro.busy()
	row.add_child(run)
	var send := win._button("Send to the signals", func() -> void:
		pro.send()
		o.sent = {"yes": true}
		_again(), not o.test.is_empty())
	send.disabled = why != "" or o.plans == o.was
	row.add_child(send)
	var fin := win._button("File the study", func() -> void: pro.finish())
	fin.disabled = o.sent.is_empty() or pro.busy()
	row.add_child(fin)
	row.add_child(win._button("Give up this study", func() -> void: pro.give_up()))
	if why != "" and o.plans != o.was:
		row.add_child(win._words(why, 17, UI.AMBER))
	return row


func _table() -> Control:
	var o := pro.active
	var c: Corridor = o.street
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 6)
	for h in ["Signal", "Offset", "Street's share", "Side's share", "Busiest movement", "Traffic counts"]:
		g.add_child(UI.label(h, 17, UI.MUTED))
	for i in range(c.sites.size() - 1, -1, -1):
		var pl: Dictionary = o.plans[i]
		var p: Dictionary = c.sites[i].ctl.prog
		g.add_child(UI.label(c._cross(i) + ("  (radio dead)" if i == o.mute else ""), 16))
		var st := _stepper(str(roundi(pl.offset)), func() -> void:
			pl.offset = fposmod(pl.offset - 1.0, pl.cycle)
			_changed(), func() -> void:
			pl.offset = fposmod(pl.offset + 1.0, pl.cycle)
			_changed())
		_rows[i] = st[1]
		g.add_child(st[0])
		var share := Corridor.main_of(pl, p)
		var move := func(by: float) -> void:
			var r := c.room(i, pl.cycle)
			if not r.is_empty():
				o.plans[i] = c.make(i, pl.cycle, clampf(share + by, r[0], r[1]), pl.offset, pro.known()[i])
				_changed()
		g.add_child(_stepper(str(roundi(share)), move.bind(-1.0), move.bind(1.0))[0])
		g.add_child(UI.label("%d of %d s" % [roundi(pl.cycle - share), roundi(pl.cycle)], 17, UI.TEXT if absf(pl.cycle - o.plans[0].cycle) < 0.1 else UI.AMBER))
		var full := pro.fullness(i)
		var top := 0
		for q: int in full:
			if top == 0 or full[q] > full[top]:
				top = q
		var x: float = full.get(top, 0.0)
		g.add_child(UI.label("Phase %d%s, %d%% full" % [top, " (left)" if top % 2 == 1 else "", roundi(x * 100.0)], 17, UI.RED if x > 1.0 else (UI.AMBER if x > 0.9 else UI.TEXT)))
		g.add_child(UI.label("Counted today" if o.counted.has(i) else "Last year's", 17, UI.GREEN if o.counted.has(i) else UI.MUTED))
	return g


## The street as it was against the plan.
func _numbers() -> Control:
	var o := pro.active
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 22)
	g.add_theme_constant_override("v_separation", 6)
	for h in ["Average for a driver", "Seconds lost on the street", "Stops on the street", "Seconds lost at the side", "Longest side queue", "Trip cost"]:
		g.add_child(UI.label(h, 17, UI.MUTED))
	for q: Array in [["Before", o.before], ["Your plan, on paper", o.test]]:
		var r: Dictionary = q[1]
		g.add_child(UI.label(q[0], 16))
		if r.is_empty():
			for k in 5:
				g.add_child(UI.label("…" if pro.busy() else "not tried", 17, UI.MUTED))
			continue
		var most := 0.0
		for s: Dictionary in r.phases:
			for k: int in s:
				most = maxf(most, s[k].most)
		var old: Dictionary = o.before
		for n: Array in [[r.street, "street", "%.0f"], [r.stops, "stops", "%.1f"], [r.side.delay, "", "%.0f"], [most, "", "%.0f cars"], [r.index, "index", "%.0f"]]:
			var col := UI.TEXT
			if n[1] != "" and not old.is_empty() and r != old:
				col = UI.GREEN if n[0] < old[n[1]] - 0.05 else UI.AMBER
			g.add_child(UI.label(n[2] % n[0], 16, col))
	return g
