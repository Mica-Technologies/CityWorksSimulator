class_name ZonePages
extends CrewPages
## The work zone crew's pages: the job sheet with its distances beside those every trade has.


func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Sheet":
		_sheet(v)
		return true
	return super(name_, v)


func _sheet(v: VBoxContainer) -> void:
	var c := crew as ZoneCrew
	var b := w._scroll(v)
	if c.active.is_empty():
		b.add_child(w._words("No job yet. Take one, and the sheet for its work zone is here: which signs, in what order, and how far apart."))
		return
	if c.active.app == "mobile":
		b.add_child(UI.label("Mobile operation, TA-35", 24, UI.TEXT, true))
		b.add_child(w._words("Drive the shadow truck in the crew's lane, behind them. Arrow board to the left, attenuator down. This crew wants you 50 to 150 feet back: close enough that nobody cuts in, far enough to roll if you get hit. When they move up, fold the attenuator and follow."))
		return
	var g := ZoneCrew.shape(c.active, c.edge())
	var app: String = g.app
	b.add_child(UI.label(ZonePlan.NAMES[app] + (", " + str(ZonePlan.TA[app]) if ZonePlan.TA.has(app) else ""), 24, UI.TEXT, true))
	b.add_child(w._words("%s, %d mph. The work is %s long." % [c.active.spot, g.mph, ZonePlan.feet(g.long)], 17, UI.MUTED))
	var rows := []
	if app == "walk":
		rows = [["At each corner", "SIDEWALK CLOSED AHEAD, CROSS HERE, past the ramp, behind the curb, with 4 ft of walk left free, and facing the people who come"], ["At each end of the work", "A SIDEWALK CLOSED barricade, all the way across" if ZonePlan.gates(g) == 1 else "Two SIDEWALK CLOSED barricades side by side, all the way across"]]
	else:
		var a := ZonePlan.apart(g.mph, g.rural)
		for way: int in [1, -1] if ZonePlan.both(g) else [1]:
			var l := ZonePlan.signs(g, way)
			for i in l.size():
				rows.append(["Sign %d%s" % [i + 1, "" if not ZonePlan.both(g) else (", your side" if way > 0 else ", far side")], "%s, %s before the work" % [ZoneModels.word(l[i]), ZonePlan.feet(-(ZonePlan.first(g, 1) - a * (l.size() - i)) if way > 0 else ZonePlan.first(g, -1) + a * (l.size() - i) - float(g.long))]])
		rows.append(["Between signs", ZonePlan.feet(a)])
		var s := ZonePlan.slant(g)
		rows.append(["Taper", "%s to %s" % [ZonePlan.feet(s[0]), ZonePlan.feet(s[1])] if app == "flag" else "at least %s" % ZonePlan.feet(s[0])])
		if float(g.buffer) > 0.0:
			rows.append(["Buffer", ZonePlan.feet(g.buffer)])
		var gap := ZonePlan.gaps(g)
		rows.append(["%ss" % ZoneModels.short(ZonePlan.device(g.mph)), "every %s in the taper, every %s beside the work" % [ZonePlan.feet(gap[0]), ZonePlan.feet(gap[1])]])
		if app == "flag":
			rows.append(["Flaggers", "one at each end, on the shoulder, %s before the first cone" % ZonePlan.feet(ZonePlan.STATION)])
			rows.append(["Drivers need", "%s to see the flagger and stop" % ZonePlan.feet(ZonePlan.sight(g.mph))])
	w._facts(b, rows)
	b.add_child(w._words({"flag": "Put the last cones down in a taper past the work, too.", "shift": "A second row of cones keeps the two directions apart.", "lane": "The arrow board stands at the start of the taper and points left.", "walk": "The barricade needs its bottom rail, so a cane finds it."}.get(app, "Everything stays off the lane that remains open."), 17, UI.MUTED))
	if c.zone == null or not (c.zone.complete() or c.active.kind == "inspect") or c.active.kind.begins_with("flag") or c.active.kind == "takedown":
		return
	b.add_child(UI.label("As it stands", 20, UI.TEXT, true))
	for q: Array in c.zone.judged().rows:
		b.add_child(UI.check("%s: %s (sheet: %s)" % [q[0], q[1], q[2]], q[3], 17))


func _books(b: VBoxContainer) -> void:
	var c := crew as ZoneCrew
	w._facts(b, [["Since you started", "%d work zones, %d cars flagged through" % [c.zones, c.flagged]]])
