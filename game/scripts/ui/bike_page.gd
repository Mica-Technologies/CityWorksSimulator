class_name BikePage
extends RefCounted
## The supply bag of the bicycle, opened up: what is in it, what is in the hands, and at the shop or beside the
## truck what could go in.


static func fill(w: Windows, v: VBoxContainer) -> void:
	var game := w.game
	var van: String = game.crew.vehicle if game.crew else "truck"
	var again := func() -> void: w.show_("bag")
	var top := HBoxContainer.new()
	v.add_child(top)
	top.add_child(w._words("%d of %d filled. Your meter, keys and hand tools ride along anyway. Big parts, cones and the bucket stay with the %s." % [BikeBag.used(), BikeBag.ROOM, van], 17, UI.MUTED))
	var stock := game.bikes.at_stock()
	if stock and not BikeBag.USUAL.get(game.trade, []).is_empty():
		top.add_child(w._button("Pack the usual", func() -> void:
			BikeBag.usual(game.trade)
			again.call(), true))
	var two := HBoxContainer.new()
	two.size_flags_vertical = Control.SIZE_EXPAND_FILL
	two.add_theme_constant_override("separation", 24)
	v.add_child(two)
	var left := _side(two, 1.0)
	left.add_child(UI.label("In the bag", 20, UI.TEXT, true))
	if BikeBag.items.is_empty():
		left.add_child(w._words("Nothing yet.", 17, UI.MUTED))
	for i in BikeBag.items.size():
		var row := HBoxContainer.new()
		row.add_child(w._words(Kit.title(BikeBag.items[i])))
		row.add_child(w._button("Take", func() -> void:
			if not BikeBag.take(i):
				GameState.toast.emit("Your hands are full. Put something back first.", "warn")
			again.call()))
		if stock:
			row.add_child(w._button("Put back" if BikeBag.items[i].new else "Scrap", func() -> void:
				BikeBag.unpack(i)
				again.call()))
		left.add_child(row)
	left.add_child(UI.label("In your hands", 20, UI.TEXT, true))
	if Kit.carried.is_empty():
		left.add_child(w._words("Nothing.", 17, UI.MUTED))
	for i in Kit.carried.size():
		var row := HBoxContainer.new()
		row.add_child(w._words(Kit.title(Kit.carried[i])))
		var b := w._button("Pack", func() -> void:
			BikeBag.stow(i)
			again.call())
		_may(b, Kit.carried[i].type)
		row.add_child(b)
		left.add_child(row)
	var right := _side(two, 1.3)
	right.add_child(UI.label("Small parts on the " + van, 20, UI.TEXT, true))
	if not stock:
		right.add_child(w._words("Bring the bike to the shop or beside the %s to pack more." % van, 17, UI.MUTED))
		return
	var list := w._scroll(right)
	for k: String in Kit.stock:
		if BikeBag.size(k) == 0:
			continue
		var row := HBoxContainer.new()
		row.add_child(w._words(Kit.PARTS[k][0]))
		row.add_child(UI.label("%d left" % Kit.stock[k], 17, UI.MUTED if Kit.stock[k] > 0 else UI.RED))
		var b := w._button("Pack", func() -> void:
			BikeBag.pack(k)
			again.call())
		_may(b, k)
		b.disabled = b.disabled or int(Kit.stock[k]) <= 0
		row.add_child(b)
		list.add_child(row)


static func _side(two: HBoxContainer, share: float) -> VBoxContainer:
	var s := VBoxContainer.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_stretch_ratio = share
	two.add_child(s)
	return s


static func _may(b: Button, type: String) -> void:
	b.disabled = not BikeBag.fits(type)
	b.tooltip_text = "Too big for the bag." if BikeBag.size(type) == 0 else ("The bag is full. Take something out first." if b.disabled else "")


## The line on a call that says whether the bicycle will do.
static func line(w: Windows, j: Dictionary) -> Label:
	var t := w.game.bikes.says(j)
	var l := w._words(t, 17, UI.GREEN if t.begins_with("Fine") else UI.AMBER)
	l.visible = t != ""
	return l
