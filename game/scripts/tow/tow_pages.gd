class_name TowPages
extends CrewPages
## The towing company's pages: the impound lot, with who has come for a car, and what the office keeps count of.

var _said := ""


func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Impound":
		_impound(v)
		return true
	return super(name_, v)


func tow() -> TowTrade:
	return crew as TowTrade


func _impound(v: VBoxContainer) -> void:
	var t := tow()
	var b := w._scroll(v)
	if _said != "":
		b.add_child(w._words(_said, 18, UI.AMBER))
		_said = ""
	b.add_child(UI.label("At the window", 20, UI.TEXT, true))
	var here := t.lot.filter(func(q: Dictionary) -> bool: return not q.visit.is_empty())
	if here.is_empty():
		b.add_child(w._words("Nobody is waiting.", 17, UI.MUTED))
	for q: Dictionary in here:
		var row := w._card(b)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label("%s wants a car back" % q.visit.name, 21, UI.TEXT, true))
		c.add_child(w._words("Their papers: plate %s, %s." % [q.visit.plate, "insurance is current" if q.visit.insured else "insurance has run out"], 17))
		c.add_child(w._words("Our file: plate %s, owner %s, %s %s. %s. They owe %s." % [q.plate, q.owner, q.colour, q.kind, "The police have a hold on it" if q.hold else "No police hold", t.fee_words(q)], 17, UI.MUTED))
		row.add_child(w._button("Hand it over", func() -> void: _answer(q, true)))
		row.add_child(w._button("Send them away", func() -> void: _answer(q, false)))
	b.add_child(UI.label("In the lot: %d of %d stalls" % [t.lot.size(), TowTrade.LOT], 20, UI.TEXT, true))
	for q: Dictionary in t.lot:
		var row := w._card(b)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label("%s %s, %s" % [str(q.colour).capitalize(), q.kind, q.plate], 19, UI.TEXT, true))
		c.add_child(w._words("%s. In since %s.%s%s" % [q.why, Career.DAYS[int(q.day) % 7], " Police hold." if q.hold else "", " The form is still open." if q.open else ""], 17, UI.MUTED))
		var bad: Array = ["front", "rear", "left", "right"].filter(func(k: String) -> bool: return str(q.notes.get(k, "no damage")) != "no damage")
		c.add_child(w._words("VIN %s. %s" % [q.vin, "Damage noted: " + ", ".join(bad.map(func(k: String) -> String: return "%s, %s" % [k, q.notes[k]])) if not bad.is_empty() else "No damage noted."], 16, UI.MUTED))
	b.add_child(w._words("%d cars given back so far." % t.released, 17, UI.MUTED))


func _answer(q: Dictionary, yes: bool) -> void:
	_said = tow().release(q, yes)
	again()


func _books(b: VBoxContainer) -> void:
	var t := tow()
	w._facts(b, [["Cars towed", str(t.towed)], ["Drivers sent on their way", str(t.helped)], ["Cars given back", str(t.released)]])
