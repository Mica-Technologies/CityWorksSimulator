class_name Together
extends CanvasLayer
## Playing together, as the player sees it: the page to open or join a company, what the others write,
## and who is talking.

var game: Game
var _log := VBoxContainer.new()
var _line := LineEdit.new()
var _talk := HBoxContainer.new()
var _talk_text: Label
var _box := VBoxContainer.new()
var _rows: Array = []                # [row, when it came]
var _found: VBoxContainer
var _look := 0.0
var _tall := INF                     # the room there is for the messages


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.offset_left = 24
	_box.offset_bottom = -250
	_box.custom_minimum_size.x = 460
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_box)
	_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(_log)
	_box.add_child(_talk)
	_talk.add_child(UI.icon_rect("sound", 20, UI.DARK.GREEN))
	_talk_text = UI.label("", 17, UI.DARK.TEXT)
	_outline(_talk_text)
	_talk.add_child(_talk_text)
	_line.placeholder_text = "Message everyone"
	_line.max_length = 240
	_line.visible = false
	_line.theme = UI.theme()
	_box.add_child(_line)
	_line.text_submitted.connect(func(t: String) -> void:
		Party.say(t)
		_shut())
	_line.focus_exited.connect(_shut)
	Party.said.connect(_said)
	Party.changed.connect(_changed)
	Party.found.connect(_list)


## The messages and the line to write one, with their lower left corner at a place in the view. The oldest ones make way
## when there is no more room than this.
func stand(at: Vector2, wide: float, tall: float) -> void:
	_tall = tall
	_box.offset_left = at.x
	_box.offset_right = at.x
	_box.offset_bottom = at.y - _box.get_viewport_rect().size.y
	_box.offset_top = _box.offset_bottom
	if not is_equal_approx(_box.custom_minimum_size.x, wide):
		_box.custom_minimum_size.x = wide
		for r: Array in _rows:
			r[0].custom_minimum_size.x = wide
	var left := tall - (28.0 if _talk.visible else 0.0) - (44.0 if _line.visible else 0.0)
	for i in range(_rows.size() - 1, -1, -1):
		left -= _rows[i][0].get_combined_minimum_size().y + 4.0
		_rows[i][0].visible = left >= 0.0


func _outline(l: Label) -> void:
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))


func _said(from: String, text: String, kind: String) -> void:
	if kind != "chat":
		if game.started:
			GameState.toast.emit(text, kind)
		return
	if _tall < 64.0:
		GameState.toast.emit("%s: %s" % [from, text], "info")
		return
	var l := UI.label("%s: %s" % [from, text], 18, UI.DARK.TEXT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = _box.custom_minimum_size.x
	_outline(l)
	_log.add_child(l)
	_rows.append([l, Party.now()])
	if _rows.size() > 7:
		_rows.pop_front()[0].queue_free()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		if _line.visible and e.physical_keycode == KEY_ESCAPE:
			_shut()
			get_viewport().set_input_as_handled()
		elif e.is_action("chat") and Party.on and game.started and not game.windows.busy() and not _line.visible:
			_line.visible = true
			_line.text = ""
			_line.grab_focus()
			game.player.frozen = true
			get_viewport().set_input_as_handled()


func _shut() -> void:
	if not _line.visible:
		return
	_line.visible = false
	_line.release_focus()
	game.player.frozen = game.windows.busy()


func _process(delta: float) -> void:
	for r: Array in _rows:
		var age: float = Party.now() - r[1]
		r[0].modulate.a = 1.0 if _line.visible else clampf(14.0 - age, 0.0, 1.0)
	var t := ""
	if Party.talk.on and GameState.voice > 0:
		t = "You, on the radio" if Input.is_action_pressed("talk_radio") else "You"
	elif Party.radio_from != "":
		t = "%s, on the radio" % Party.radio_from
	else:
		for m: Mate in Party.mates.values():
			if m.talking > 0.0:
				t = m.name_
	_talk.visible = t != "" and game.started
	_talk_text.text = t
	if _found and is_instance_valid(_found) and _found.is_inside_tree():
		_look -= delta
		if _look < 0.0:
			_look = 1.5
			Party.look()
			_list()
	elif _look != 0.0:
		_look = 0.0
		Party.stop_looking()


# ---------------------------------------------------------------- the page

## Who is here, in one line.
func line() -> String:
	if not Party.joined:
		return ""
	if Party.host:
		return "Your company is open to the network. %d here." % Party.who.size()
	return "In %s's company. Choose your trade." % Party.who.get(1, {"name": "somebody"}).name


func back() -> void:
	game.windows.show_("pause" if game.started else "title")


func _changed() -> void:
	if game.windows.open_ == "together":
		if Party.on and Party.joined and not Party.host and not game.started and _found != null:
			_found = null
			game.windows.show_("title")
		else:
			game.windows.again()
	elif game.windows.open_ == "title":
		game.windows.again()


func page() -> void:
	var w := game.windows
	_found = null
	var v := w._panel("", 820, 0)
	var head := HBoxContainer.new()
	v.add_child(head)
	var l := UI.label("Play together", 34, UI.TEXT, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(l)
	head.add_child(w._button("Back", back))
	var foot := v
	v = w._scroll_if_long(v)
	if Party.trouble != "":
		var t := w._words(Party.trouble, 18, UI.AMBER)
		v.add_child(t)
	if not Party.on:
		v.add_child(w._words("Up to eight people on the same home network, in one city. You can share a trade or each have your own. The host's computer keeps the company.", 18, UI.MUTED))
		var n := HBoxContainer.new()
		n.add_theme_constant_override("separation", 12)
		v.add_child(n)
		n.add_child(UI.label("Your name", 18))
		var e := LineEdit.new()
		e.text = Party.name_
		e.max_length = 20
		e.custom_minimum_size.x = 260
		e.text_changed.connect(func(x: String) -> void:
			Party.name_ = x.strip_edges() if x.strip_edges() != "" else "Technician"
			GameState.net_name = x.strip_edges())
		e.focus_exited.connect(GameState.save_settings)
		n.add_child(e)
		var open := w._button("Open my company to the network", func() -> void: Party.open(), true, "briefcase")
		open.alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(open)
		if game.started:
			return
		v.add_child(UI.label("Companies on this network", 22, UI.TEXT, true))
		_found = VBoxContainer.new()
		_found.add_theme_constant_override("separation", 8)
		v.add_child(_found)
		_list()
		var by := HBoxContainer.new()
		by.add_theme_constant_override("separation", 12)
		v.add_child(by)
		by.add_child(UI.label("Or type the host's address", 18))
		var a := LineEdit.new()
		a.placeholder_text = "192.168.1.20"
		a.custom_minimum_size.x = 220
		by.add_child(a)
		var go := func() -> void: Party.join(a.text)
		a.text_submitted.connect(func(_t: String) -> void: go.call())
		by.add_child(w._button("Join", go))
		return
	if not Party.joined:
		v.add_child(w._words("Asking to join…", 20))
		v.add_child(w._button("Stop", func() -> void: Party.leave()))
		return
	if Party.host:
		v.add_child(w._words("Your company is open. Others on this network find it under Play together, or by this computer's address: %s. If they can't, allow the game through this computer's firewall on private networks." % Party.here(), 18, UI.MUTED))
	for id: int in Party.who:
		var row := w._card(v)
		row.add_child(UI.icon_rect("person", 26, UI.ACCENT))
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(c)
		var q: Dictionary = Party.who[id]
		c.add_child(UI.label(q.name + ("  (you)" if id == Party.me() else "") + ("  (host)" if id == 1 else ""), 20, UI.TEXT, true))
		var what: String = w._trades().get(q.trade, ["Choosing a trade"])[0]
		var d: Array = Party.doing.get(id, ["", ""])
		if d[0] != "":
			what += ". %s, %s" % [d[0], d[1]]
		c.add_child(w._words(what, 17, UI.MUTED))
		if id != Party.me() and Party.mates.has(id) and game.started:
			var way := game.skips.way("Go there", Party.mates[id].place(), func() -> void:
				w.close()
				game.join_mate(id))
			row.add_child(w._button(way.text, way.act))
		if Party.host and id != 1:
			row.add_child(w._button("Remove", func() -> void: Party.turn_out(id)))
	DispatchPages.board(v, game)
	v.add_child(w._words("%s messages everyone. Hold %s to talk to people near you, or %s for the radio." % [Keys.title("chat"), Keys.title("talk"), Keys.title("talk_radio")], 17, UI.MUTED))
	foot.add_child(w._button("Close it to the network" if Party.host else "Leave this company", func() -> void:
		if not Party.host and game.started:
			game.work.save()
		Party.leave(), false, "quit"))


func _list() -> void:
	if _found == null or not is_instance_valid(_found):
		return
	# The list is drawn again every other second: the keyboard stays on the company it was on.
	# An answer may still come when the page has just been put away.
	var on := _found.get_viewport().gui_get_focus_owner() if _found.is_inside_tree() else null
	var at := str(on.get_meta("at", "")) if on and _found.is_ancestor_of(on) else ""
	for c in _found.get_children():
		_found.remove_child(c)
		c.queue_free()
	if Party.list.is_empty():
		_found.add_child(UI.label("Looking…", 18, UI.MUTED))
	for a: String in Party.list:
		var q: Dictionary = Party.list[a]
		var same: bool = q.version == Party._version()
		var b := game.windows._button("%s    %s    %d here%s" % [q.name, q.map, q.people, "" if same else "    version %s" % q.version], func() -> void: Party.join(a), false, "briefcase")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not same
		b.set_meta("at", a)
		_found.add_child(b)
		if a == at and same:
			b.grab_focus()
