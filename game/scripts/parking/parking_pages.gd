class_name ParkingPages
extends CrewPages
## Parking enforcement's pages: the reader, with the car whose plate was read last, what is known of it, and the tickets.


func pt() -> ParkingTrade:
	return crew as ParkingTrade


func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Reader":
		_reader(v)
		return true
	if name_ == "Jobs":
		var off := ParkingTrade.off(game) != ""
		v.add_child(w._words(ParkingTrade.sweeping(game), 17, UI.AMBER if off else UI.MUTED))
	return super(name_, v)


func _reader(v: VBoxContainer) -> void:
	var t := pt()
	var b := w._scroll(v)
	if t.active.is_empty():
		b.add_child(w._words("Take a job first. Then read a plate, and what's known about the car is here."))
		return
	var i: Dictionary = t.active.info
	var c := t.car(t.chosen)
	if c.is_empty():
		b.add_child(w._words("Point at a parked car and read its plate."))
	else:
		_car(b, t, c)
	b.add_child(UI.label("Tickets on this job", 20, UI.TEXT, true))
	if i.tickets.is_empty():
		b.add_child(w._words("None yet.", 17, UI.MUTED))
	for id_: String in i.tickets:
		var q: Dictionary = i.tickets[id_]
		b.add_child(w._words("%s, %s at %s, $%d" % [t.car(id_).plate, CurbRules.WRONGS[q.kind][0].to_lower(), ParkingTrade.clock(q.t), CurbRules.WRONGS[q.kind][2]], 17))
	if not i.signs.is_empty():
		b.add_child(UI.label("Signs you've read here", 20, UI.TEXT, true))
		var said := {}
		for n: int in i.signs:
			said[t.rules.reads(n)] = true
		for q: String in said:
			b.add_child(w._words(q, 17))


func _car(b: VBoxContainer, t: ParkingTrade, c: Dictionary) -> void:
	var i: Dictionary = t.active.info
	b.add_child(UI.label("%s, %s" % [c.plate, ParkingTrade.looks(c)], 24, UI.TEXT, true))
	b.add_child(w._words("It's %s. %s" % [ParkingTrade.clock(t.time()), t.record_of(c)], 17))
	b.add_child(UI.check("Picture of the car", i.pics.has(c.id), 17))
	b.add_child(UI.check("The sign for this spot, read or in the picture", t._post_of(c) in i.signs or i.pics.has(c.id) and t._post_of(c) in i.pics[c.id].signs, 17))
	if i.tickets.has(c.id):
		if t.can_tow(c):
			b.add_child(w._words("It's in the way. You can have it towed.", 17))
			b.add_child(w._button("Send for a tow truck", func() -> void:
				t.tow_(c)
				again(), true))
		elif i.towed.has(c.id):
			b.add_child(w._words("A tow truck has been called.", 17, UI.MUTED))
		return
	if i.print.get("id", "") == c.id:
		b.add_child(w._words("The ticket is printed: %s. Put it under the wiper." % CurbRules.WRONGS[i.print.kind][0].to_lower(), 17, UI.GREEN))
	else:
		b.add_child(w._words("What's wrong with it? If nothing is, walk on.", 17))
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	for k: String in CurbRules.WRONGS:
		var n := w._button("%s  $%d" % [CurbRules.WRONGS[k][0], CurbRules.WRONGS[k][2]], func() -> void:
			t.print_(c, k)
			again(), i.print.get("kind", "") == k and i.print.get("id", "") == c.id)
		n.set_meta("wrong", k)
		grid.add_child(n)
	b.add_child(grid)


func _books(b: VBoxContainer) -> void:
	w._facts(b, [["Tickets", "%d written, %d of them upheld" % [pt().written, pt().fair]]])
