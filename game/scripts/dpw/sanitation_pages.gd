class_name SanitationPages
extends CrewPages
## The sanitation crew's pages: as every trade's, and one for the trucks.

func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Trucks":
		_trucks(v)
		return true
	return super(name_, v)


func _trucks(v: VBoxContainer) -> void:
	var c := crew as Sanitation
	var b := w._scroll(v)
	b.add_child(w._words("Four trucks are parked behind the shop. Take one at its door, or here while you're at the yard.", 17, UI.MUTED))
	for k: String in Sanitation.YARD:
		var p: Dictionary = TrashModels.SPEC[k]
		var row := w._card(b)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UI.label("%d   %s" % [Sanitation.NUMBER[k], p.name], 21, UI.TEXT, true))
		col.add_child(w._words(p.note, 17))
		var s: Dictionary = c.state.get(k, {"km": 0.0, "wear": 0.0, "loads": 0})
		var wear := "good" if s.wear < 0.2 else ("fair" if s.wear < 0.4 else ("tired" if s.wear < 0.65 else "worn out"))
		col.add_child(w._words("Holds %.1f tons. One pack cycle: %d seconds. %s miles, condition %s. For: %s." % [float(p.payload) / 907.0, int(p.cycle), Hud.money(s.km * 0.6214), wear, ", ".join(["trash", "recycling", "bulky", "dumpsters"].filter(func(q: String) -> bool: return c.fits(q, k)))], 17, UI.MUTED))
		var go := w._button("In use" if k == c.driving else ("Take it" if c.may(k) else c.levels[Sanitation.FROM[k]] + " and up"), func() -> void:
			if c.choose(k) == "":
				again(), false)
		go.disabled = k == c.driving or not c.may(k)
		go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(go)
	var t := c.truck
	if t and is_instance_valid(t) and c.mine():
		var see := w._button("Watch the packer", func() -> void:
			var no := t.watch.why_not()
			if no != "":
				GameState.toast.emit(no, "warn")
				return
			w.close()
			t.watch.begin(), false)
		see.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.add_child(see)
		b.add_child(w._words(Keys.fill("See what goes into the hopper get crushed, from a safe spot by the truck. {trash_watch} does the same."), 17, UI.MUTED))
	if not crew.practice:
		b.add_child(w._words("So far: %d routes, %s carts, %.1f tons." % [c.rounds, Hud.money(c.carts), c.tons], 17, UI.MUTED))
