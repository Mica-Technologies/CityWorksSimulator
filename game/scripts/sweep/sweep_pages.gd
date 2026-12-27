class_name SweepPages
extends CrewPages
## The sweeper's pages: the route sheet beside those every trade has.


func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Route":
		_route(v)
		return true
	return super(name_, v)


func _route(v: VBoxContainer) -> void:
	var c := crew as SweepCrew
	var b := w._scroll(v)
	if c.route == null or c.route.jobs.is_empty():
		b.add_child(w._words(SweepDays.why(game) if SweepDays.off(game) != "" and c.active.is_empty() else ("There are no curbs to sweep on this job." if not c.active.is_empty() else "No route yet. Take a job and its curbs are listed here.")))
		return
	b.add_child(UI.label("Route sheet", 24, UI.TEXT, true))
	b.add_child(w._words(("%.1f miles to sweep." if c.active.get("kind", "") in SweepCrew.SMALL else "%.1f miles of curb.") % c.route.miles() + " On the map, a wide orange line still needs sweeping, and a thin green one is done.", 17, UI.MUTED))
	for j: Dictionary in c.route.jobs:
		var stays := c.route.curb(j).stays.size()
		var text := ("%s, %s half of a row: %d%% swept" if c.active.kind == "plaza" else "%s, %s side: %d%% swept") % [j.name, _side(c, j), int(c.route.share(j) * 100.0)]
		if stays > 0:
			text += ", %d parked car%s to go around" % [stays, "" if stays == 1 else "s"]
		b.add_child(UI.check(text, not c.route.left(j)))
	b.add_child(w._words("The hopper has %.1f of %.0f cubic yards in it, and there is water for about %.1f miles." % [c.truck.load_ * 1.308, c.truck.room * 1.308, c.truck.tank / c.truck.sip / 1609.0], 17, UI.MUTED))


## Which side of the street a curb is on, by the compass.
static func _side(c: SweepCrew, j: Dictionary) -> String:
	var d: Vector3 = c.route.along(j, c.route.length(j) / 2.0)[1]
	var right := Vector2(-d.z, d.x)
	return ("east" if right.x > 0.0 else "west") if absf(right.x) > absf(right.y) else ("south" if right.y > 0.0 else "north")


func _books(b: VBoxContainer) -> void:
	var c := crew as SweepCrew
	w._facts(b, [["Since you started", "%.1f miles of curb swept, %d cubic yards picked up" % [c.miles, roundi(c.yards)]]])
