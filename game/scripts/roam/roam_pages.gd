class_name RoamPages
extends CrewPages
## The pages of free roam: a map to go anywhere on, and the time and weather. The tablet and the phone draw the same ones:
## `say` puts a line of text in a box, and `press` a button.

const SKY := "Time and weather"


func tab(name_: String, v: VBoxContainer) -> bool:
	match name_:
		"Map": map(v, _words_in, _button_in, w.close)
		SKY: sky(w._scroll(v), _words_in, _button_in)
		_: return false
	return true


func _words_in(box: Control, text: String) -> Label:
	var l := w._words(text, 18, UI.MUTED)
	box.add_child(l)
	return l


func _button_in(box: Control, text: String, act: Callable, main := false) -> Button:
	var b := w._button(text, act, main)
	box.add_child(b)
	return b


func map(v: VBoxContainer, say: Callable, press: Callable, away: Callable) -> void:
	var m := StreetMap.new(game)
	m.free = true
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.centre(game.player.global_position)
	v.add_child(m)
	var row := HBoxContainer.new()
	v.add_child(row)
	var line: Label = say.call(row, "Pick any spot, and go there at once or follow the way. You're the round marker, and the pickup is the square one. Drag to move, scroll to zoom.")
	var to := {}
	var go: Button = press.call(row, "Go there", func() -> void:
		away.call()
		(crew as RoamCrew).jump(to), true)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.disabled = true
	var show: Button = press.call(row, "Show the way", func() -> void:
		away.call()
		(crew as RoamCrew).lead(to))
	show.size_flags_horizontal = Control.SIZE_SHRINK_END
	show.disabled = true
	m.placed.connect(func(at: Vector3) -> void:
		to.clear()
		to.merge((crew as RoamCrew).place(at, 16.0 / m.scale_))
		go.disabled = to.is_empty()
		show.disabled = to.is_empty()
		m.spot = to.get("at", Vector3.INF)
		var a := game.player.global_position
		line.text = "There's no street near there. Try another spot." if to.is_empty() else "%s, %s from here." % [to.name, Hud.distance(Vector2(to.at.x - a.x, to.at.z - a.z).length())])


func sky(v: VBoxContainer, say: Callable, press: Callable) -> void:
	var c := crew as RoamCrew
	v.add_child(UI.label("Time of day", 22, UI.TEXT, true))
	say.call(v, "It's %s." % Hud.clock(game.signals.clock))
	var row := HFlowContainer.new()
	v.add_child(row)
	for q: Array in RoamCrew.HOURS:
		press.call(row, q[0], func() -> void:
			c.set_hour(q[1])
			_drawn_again())
	v.add_child(UI.label("Weather", 22, UI.TEXT, true))
	say.call(v, "Right now: %s." % c.sky_now().to_lower())
	row = HFlowContainer.new()
	v.add_child(row)
	for k: String in c.skies():
		press.call(row, k, func() -> void:
			c.set_sky(k)
			_drawn_again())


func _drawn_again() -> void:
	if game.devices.phone.up:
		game.devices.phone.show_app(game.devices.phone.app)
	else:
		w.again()
