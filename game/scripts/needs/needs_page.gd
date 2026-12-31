class_name NeedsPage
extends RefCounted
## The pages of food, drink and rest: how the technician is, what they have with them, what a shop sells, and breaks.
## The same rows go on the phone and over the view.


## `again` draws the page once more after something on it has changed. `done` puts it away.
static func you(up: Upkeep, v: VBoxContainer, again: Callable, done: Callable, phone: bool) -> void:
	var n := up.needs
	for k: String in Needs.KEYS:
		var at := n.level(k)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		row.add_child(UI.icon_rect(NeedsHud.ICON[k], 22, UI.TEXT))
		var name_ := UI.label({"water": "Water", "food": "Food", "energy": "Energy"}[k], 18)
		name_.custom_minimum_size.x = 70
		row.add_child(name_)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.value = float(n.get(k))
		bar.custom_minimum_size = Vector2(90, 10)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("background", UI.box(UI.RAISED, 4, 0, UI.LINE, 1))
		bar.add_theme_stylebox_override("fill", UI.box([UI.GREEN, UI.AMBER, UI.RED, UI.RED][at], 4))
		row.add_child(bar)
		var how := UI.label("Fine" if at == 0 else NeedsHud.WORDS[k][at - 1], 16, UI.MUTED if at == 0 else UI.TEXT)
		how.custom_minimum_size.x = 100
		row.add_child(how)
	_say(v, "$%.2f of your own. It's %d°F out." % [n.wallet, roundi(Needs.warmth(up.game.signals.clock / 3600.0, up.game.main.sky.weather))], UI.MUTED)
	var near := up.by_truck()
	v.add_child(UI.label("With you", 20, UI.TEXT, true))
	if n.pocket.is_empty():
		_say(v, "Nothing. You can carry two things.", UI.MUTED)
	for it: Dictionary in n.pocket:
		_item(up, v, it, true, near, again, done)
	v.add_child(UI.label("In the cooler", 20, UI.TEXT, true))
	if near:
		for it: Dictionary in n.cooler:
			_item(up, v, it, true, true, again, done)
	else:
		_say(v, "%d things. It's in the truck, %s away." % [n.cooler.size(), Hud.distance(up.game.player.global_position.distance_to(up.game.truck.global_position))], UI.MUTED)
	v.add_child(UI.label("Take a break", 20, UI.TEXT, true))
	var why := up.no_break()
	for q: Array in [["Fifteen minutes", 15, "break"], ["Lunch, half an hour", 30, "lunch"]]:
		var b := _button(v, q[0], func() -> void:
			done.call()
			up.take_break(q[1], q[2]))
		b.disabled = why != ""
	_say(v, why if why != "" else ("The clock runs on, but the time on your call doesn't." if not Party.on else "You rest, and everybody's clock stays as it is."), UI.MUTED)
	var s := up.nearest()
	if s and phone:
		v.add_child(UI.label("Nearest store", 20, UI.TEXT, true))
		var far := up._far(s)
		_say(v, "%s, %s\n%s away" % [s.d.name, s.d.address, Hud.distance(far)])
		_button(v, "Show on the map", func() -> void:
			var ph := up.game.devices.phone
			ph.show_app("Map")
			for m: StreetMap in ph.screen.root.find_children("*", "StreetMap", true, false):
				m.centre(s.at(s.d.size[0] / 2.0, 0.0, s.d.size[1] / 2.0), 0.3))
		if far > 60.0 and not up.game.truck.raised:
			skip(up.game, v, s, done)


## To a building without the drive.
static func skip(game: Game, v: VBoxContainer, p: Premises.Place, done: Callable, home := false) -> void:
	var q := game.skips.way(game.bikes.skip(), p.at(p.d.size[0] / 2.0, 0.0, p.d.size[1] / 2.0), func() -> void:
		done.call()
		game.visit(p, true), home)
	_button(v, q.text, q.act)
	if q.why != "":
		_say(v, q.why, UI.MUTED)


static func _item(up: Upkeep, v: VBoxContainer, it: Dictionary, here: bool, near: bool, again: Callable, done: Callable) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, 10, UI.LINE, 1))
	v.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	p.add_child(row)
	_say(row, Needs.title(it))
	var have := _button(row, "Drink" if Needs.drink(it.type) else "Eat", func() -> void:
		done.call()
		up.have_something(it))
	have.disabled = it.left <= 0 or not here
	have.size_flags_horizontal = Control.SIZE_SHRINK_END
	if near:
		var out: bool = up.needs.cooler.any(func(q: Dictionary) -> bool: return is_same(q, it))
		var mv := _button(row, "Take along" if out else "Put back", func() -> void:
			if not up.needs.move(it):
				GameState.toast.emit("You can only carry two things." if out else "The cooler is full.", "info")
			again.call())
		mv.size_flags_horizontal = Control.SIZE_SHRINK_END


static func shop(up: Upkeep, v: VBoxContainer, again: Callable) -> void:
	_say(v, "You have $%.2f of your own." % up.needs.wallet, UI.MUTED)
	for type: String in Needs.SHELVES[up.shelf]:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UI.box(UI.RAISED, 8, 12, UI.LINE, 1))
		v.add_child(p)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		p.add_child(row)
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		c.add_child(UI.label("%s   $%.2f" % [Needs.ITEMS[type][0], Needs.ITEMS[type][1]], 19, UI.TEXT, true))
		c.add_child(UI.label(Needs.about(type), 16, UI.MUTED))
		for now: bool in [true, false]:
			var b := _button(row, ("Drink it here" if Needs.drink(type) else "Eat it here") if now else "Take it along", func() -> void:
				if up.buy(type, now) and not now:
					again.call())
			b.size_flags_horizontal = Control.SIZE_SHRINK_END
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b.disabled = not up.needs.can_pay(Needs.ITEMS[type][1])


static func _say(v: Control, text: String, color := Color.TRANSPARENT) -> Label:
	var l := UI.label(text, 17, UI.TEXT if color == Color.TRANSPARENT else color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(l)
	return l


static func _button(v: Control, text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 42
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(act)
	v.add_child(b)
	return b
