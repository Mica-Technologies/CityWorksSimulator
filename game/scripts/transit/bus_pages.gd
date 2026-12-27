class_name BusPages
extends CrewPages
## The operator's pages: the run sheet, as the paper paddle on the garage desk has it, and the defect card.

func tab(name_: String, v: VBoxContainer) -> bool:
	match name_:
		"Run": _run(v)
		"Defects": _defects(v)
		_: return super(name_, v)
	return true


func _run(v: VBoxContainer) -> void:
	var c := crew as BusTrade
	var b := w._scroll(v)
	var s := c.sheet
	if s == null:
		b.add_child(w._words("No trip in hand. Take one on the Jobs page.", 19))
		if c.net:
			b.add_child(UI.label("Routes", 20, UI.TEXT, true))
			for r: Dictionary in c.net.routes:
				b.add_child(w._words("%s   %s: %s and %s" % [r.number, r.name, r.dirs[0].to, r.dirs[1].to], 17))
			if not c.practice:
				b.add_child(w._words("So far: %d trips and %s riders." % [c.trips, Hud.money(c.carried)], 17, UI.MUTED))
		return
	b.add_child(UI.label("Route %s to %s" % [s.number, s.to], 24, UI.TEXT, true))
	b.add_child(w._words("Bus %d. TP marks a timepoint: never leave it early." % c.bus.fleet, 17, UI.MUTED))
	if c.active.has("shut"):
		var street: String = c.net.net.edges[int(c.active.shut[0])].name
		b.add_child(UI.label("%s is closed on your route" % street, 20, UI.AMBER, true))
		var steps := PackedStringArray()
		for q: Array in c.net.directions(c.active.round):
			steps.append("%s %s" % q)
		b.add_child(w._words("Detour: " + ", then ".join(steps) + ".", 18))
		if c.longer() >= 30.0:
			b.add_child(w._words("It takes about %d %s longer. Dispatch knows, so don't rush." % [maxi(1, roundi(c.longer() / 60.0)), "minute" if roundi(c.longer() / 60.0) < 2 else "minutes"], 17, UI.MUTED))
		if not c.active.skips.is_empty():
			b.add_child(w._words("Stops marked \"not served\" are left out today.", 17, UI.MUTED))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	b.add_child(grid)
	var known: bool = not c.active.kind in BusTrade.PRETRIP or c.active.info.get("handed", false)
	var rows := s.rows()
	for i in rows.size():
		var r: Array = rows[i]
		var now := i == s.next
		var col := UI.TEXT if now else (UI.MUTED if i < s.next or s.list[i].skip else UI.TEXT)
		var t := float(s.list[i].t)
		grid.add_child(UI.label(Hud.clock(r[1]) if known else "+%d min" % roundi(t / 60.0), 18, col, r[3]))
		grid.add_child(UI.label("TP" if r[3] else "", 16, UI.ACCENT, true))
		var l := UI.label(r[0], 18, col, now)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(l)
		grid.add_child(UI.label("next" if now and r[2] == "" else r[2], 17, UI.MUTED))
	if known and c.phase() in ["out", "run"]:
		b.add_child(UI.label("From here", 20, UI.TEXT, true))
		for q: Array in c.net.directions(c.path).slice(0, 7):
			b.add_child(w._words("%s %s" % q, 17))


func _defects(v: VBoxContainer) -> void:
	var c := crew as BusTrade
	var b := w._scroll(v)
	b.add_child(UI.label("Defect card, bus %d" % c.bus.fleet, 24, UI.TEXT, true))
	if c.active.is_empty() or c.active.kind not in BusTrade.PRETRIP:
		b.add_child(w._words("This bus had its walk-around this morning. There's nothing to write." if not c.active.is_empty() else "Take a trip or an inspection first.", 18))
		return
	var i: Dictionary = c.active.info
	if i.get("handed", false):
		b.add_child(w._words("The shop has the card. The bus is ready.", 18, UI.GREEN))
		return
	b.add_child(w._words("Look at each of these on the bus, then mark what needs fixing.", 17, UI.MUTED))
	for p: Array in BusSystems.POINTS:
		b.add_child(UI.check(p[1], i.seen.has(p[0])))
	b.add_child(UI.label("Needs fixing", 20, UI.TEXT, true))
	for k: String in BusSystems.DEFECTS:
		var cb := CheckBox.new()
		cb.text = BusSystems.DEFECTS[k][2]
		cb.button_pressed = i.card.has(k)
		cb.toggled.connect(func(on: bool) -> void:
			if on:
				i.card[k] = true
			else:
				i.card.erase(k))
		b.add_child(cb)
	var done := w._button("Give the card to the shop", func() -> void:
		c.hand_in()
		again(), true)
	done.disabled = not c.walked()
	b.add_child(done)
	if done.disabled:
		b.add_child(w._words("%d of %d looked at. The extinguisher and the seats are checked from the driver's seat." % [i.seen.size(), BusSystems.POINTS.size()], 17, UI.MUTED))


func _books(b: VBoxContainer) -> void:
	var c := crew as BusTrade
	b.add_child(w._words("%d trips driven and %s riders carried." % [c.trips, Hud.money(c.carried)], 17, UI.MUTED))
