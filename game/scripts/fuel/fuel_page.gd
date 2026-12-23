class_name FuelPage
extends RefCounted
## The Fuel page of the phone: how much is left and how far it goes, where the nearest pump is, help when it has run
## out, and today's receipts. And the small gauge at the top of the tablet.


## `done` puts the phone away.
static func show(f: Fueling, v: VBoxContainer, done: Callable) -> void:
	var u := f.fuel
	var at := u.state()
	var name_: String = Fuel.TANKS[u.sort][0]
	NeedsPage._say(v, "%s: %s" % [name_.left(1).to_upper() + name_.substr(1), Fuel.NAMES[u.takes()]])
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.value = u.level * 100.0
	bar.custom_minimum_size.y = 14
	bar.add_theme_stylebox_override("background", UI.box(UI.RAISED, 4, 0, UI.LINE, 1))
	bar.add_theme_stylebox_override("fill", UI.box([UI.GREEN, UI.AMBER, UI.RED, UI.RED][at], 4))
	v.add_child(bar)
	NeedsPage._say(v, "Empty" if at == 3 else "%d%%, about %s. The filler is on the %s." % [roundi(u.level * 100.0), f.miles(), "right" if u.side() > 0 else "left"], UI.MUTED)
	if u.foul():
		NeedsPage._say(v, "There's the wrong fuel in the tank. Don't drive it: have it drained.", UI.RED)
	if f.needs_help():
		var b := NeedsPage._button(v, f.help_words(), func() -> void:
			done.call()
			f.call_for_help())
		UI.lead(b)
	var s := f.nearest()
	if s:
		_place(f, v, s, "Nearest station", "$%.2f a %s" % [f.price(s), "kilowatt hour" if u.takes() == "electric" else "gallon"], done)
	var h := f.home()
	if h and FuelStation.at_plan(h):
		_place(f, v, h, "The company's own pump", "Free", done)
	v.add_child(UI.label("Today's receipts", 20, UI.TEXT, true))
	if u.receipts.is_empty():
		NeedsPage._say(v, "None yet.", UI.MUTED)
	for r: Dictionary in u.receipts:
		NeedsPage._say(v, Fueling.receipt(r))
	if u.receipts.size() > 1:
		NeedsPage._say(v, "$%.2f in all, on the company card." % u.spent(), UI.MUTED)


static func _place(f: Fueling, v: VBoxContainer, p: Premises.Place, head: String, cost: String, done: Callable) -> void:
	v.add_child(UI.label(head, 20, UI.TEXT, true))
	var far := f.far(p)
	NeedsPage._say(v, "%s, %s\n%s. %s" % [p.d.name, p.d.address, cost, "You're here" if far < 1.0 else "%s away" % Hud.distance(far)])
	NeedsPage._button(v, "Show on the map", func() -> void:
		var ph := f.game.devices.phone
		ph.show_app("Map")
		for m: StreetMap in ph.screen.root.find_children("*", "StreetMap", true, false):
			m.centre(p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0), 0.3))
	if far > 60.0 and not f.game.truck.raised and not f.waiting:
		NeedsPage._button(v, "Skip the drive", func() -> void:
			done.call()
			f.game.visit(p, true))


## For the bar along the top of the tablet.
static func badge(f: Fueling, bar: HBoxContainer) -> void:
	if not f._live or f.truck == null:
		return
	var c: Color = [UI.TEXT, UI.AMBER, UI.RED, UI.RED][f.fuel.state()]
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.add_child(UI.icon_rect("bolt" if f.fuel.takes() == "electric" else "fuel", 22, c))
	h.add_child(UI.label("%d%%" % roundi(f.fuel.level * 100.0), 22, c, true))
	bar.add_child(h)
