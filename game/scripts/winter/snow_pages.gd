class_name SnowPages
extends CrewPages
## The snow crew's pages: the route sheet beside those every trade has.


func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Route":
		_route(v)
		return true
	return super(name_, v)


func _route(v: VBoxContainer) -> void:
	var c := crew as SnowCrew
	var b := w._scroll(v)
	if c.route == null or c.route.jobs.is_empty():
		b.add_child(w._words("No route yet. Take a job and its streets are listed here in the order to do them."))
		return
	b.add_child(UI.label("Route sheet", 24, UI.TEXT, true))
	b.add_child(w._words("%.1f lane miles. Start at the top. On the map, white streets need plowing, orange dashes need salt, and thin green lines are done." % c.route.miles(), 17, UI.MUTED))
	var brine: bool = c.active.kind == "brine"
	var last := 0
	for s: Dictionary in c.route.streets:
		if s.pri != last:
			last = s.pri
			b.add_child(UI.label("%d. %s" % [last, SnowRoute.WORD[last]], 20, UI.TEXT, true))
		var mine := c.route.jobs.filter(func(j: Dictionary) -> bool: return j.e == s.e)
		var plow := 0
		var treat := 0
		for j: Dictionary in mine:
			plow += 0 if c.route.left(j, "plow") else 1
			treat += 0 if c.route.left(j, "brine" if brine else "treat") else 1
		var text := "%s (%s): " % [s.name, s.why]
		if not brine and c.active.kind != "hill":
			text += "%d of %d lanes plowed, " % [plow, mine.size()]
		text += "%d of %d %s" % [treat, mine.size(), "brined" if brine else "salted"]
		b.add_child(UI.check(text, treat == mine.size() and (brine or c.active.kind == "hill" or plow == mine.size())))


func _books(b: VBoxContainer) -> void:
	var c := crew as SnowCrew
	w._facts(b, [["Since you started", "%.1f lane miles plowed, %s lb of salt" % [c.miles, Hud.money(c.salted)]]])
