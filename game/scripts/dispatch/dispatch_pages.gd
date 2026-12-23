class_name DispatchPages
extends CrewPages
## The console: what waits, the call in hand, and who can go. It is drawn anew when something changes, and
## only its clocks move in between.

const SHORT := {"free": "Free", "going": "On the way", "there": "On scene", "back": "Going back"}
var _picked := {}                   # unit name -> chosen to be sent
var _type := ""
var _for := -1
var _page: Console


func tab(name_: String, v: VBoxContainer) -> bool:
	if name_ == "Console":
		_page = Console.new()
		_page.pages = self
		_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(_page)
		return true
	return super(name_, v)


func _map(v: VBoxContainer) -> void:
	var m := StreetMap.new(game)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(m)
	m.centre(Vector3.ZERO, 0.075)
	v.add_child(w._words("Blue is police, red is fire, yellow is city works. Drag to move, wheel to zoom.", 17, UI.MUTED))


class Console extends HBoxContainer:
	var pages: DispatchPages
	var _was := ""
	var _clocks: Array = []          # [label, Callable giving its words]
	var _t := 0.0

	func _ready() -> void:
		add_theme_constant_override("separation", 14)
		draw_all()

	func _process(delta: float) -> void:
		_t -= delta
		if _t > 0.0:
			return
		_t = 0.25
		var now := _look()
		if now != _was and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			draw_all()
			return
		for q: Array in _clocks:
			(q[0] as Label).text = q[1].call()

	## Everything that, when it changes, needs the page drawn again.
	func _look() -> String:
		var t := pages.crew as DispatchTrade
		var s := "%s|%d|%s|" % [t.chosen.get("n", 0), t.log_.size(), pages._type]
		for c: Dictionary in t.calls:
			s += "%d%s%s%d," % [c.n, c.state, c.more, c.asked.size()]
		for u: DispatchTrade.Unit in t.units:
			s += u.state[0]
		return s

	func draw_all() -> void:
		_was = _look()
		_clocks.clear()
		for c in get_children():
			remove_child(c)
			c.queue_free()
		var t := pages.crew as DispatchTrade
		var c: Dictionary = t.chosen
		if not c.is_empty() and c not in t.calls:
			t.chosen = {}
			c = {}
		if pages._for != int(c.get("n", -1)):
			pages._for = int(c.get("n", -1))
			pages._picked.clear()
			pages._type = c.get("type", "")
		_queue(t)
		_call(t, c)
		_units(t, c)

	func _column(title: String, wide: float) -> VBoxContainer:
		var v := VBoxContainer.new()
		v.custom_minimum_size.x = wide
		v.add_theme_constant_override("separation", 8)
		add_child(v)
		if title != "":
			v.add_child(UI.label(title, 20, UI.TEXT, true))
		return v

	static func secs(s: float) -> String:
		return "%d:%02d" % [int(s) / 60, int(s) % 60]

	func _queue(t: DispatchTrade) -> void:
		var b := pages.w._scroll(_column("Calls", 300))
		if t.calls.is_empty():
			b.add_child(pages.w._words("Quiet. The phone will ring.", 17, UI.MUTED))
		for c: Dictionary in t.calls:
			var p := PanelContainer.new()
			var mine: bool = is_same(c, t.chosen)
			var edge := UI.RED if c.state == "ringing" else (UI.AMBER if c.state == "open" or c.more != "" else UI.GREEN)
			var sb := UI.box(UI.RAISED if not mine else Color(UI.ACCENT, 0.22), 6, 10, UI.ACCENT if mine else UI.LINE, 1)
			sb.border_width_left = 5
			sb.border_color = edge
			p.add_theme_stylebox_override("panel", sb)
			b.add_child(p)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 2)
			p.add_child(v)
			var top := HBoxContainer.new()
			v.add_child(top)
			var name_: String = "Ringing" if c.state == "ringing" else (DispatchTrade.KINDS[c.type][0] if c.type != "" else "Call %d" % c.n)
			var l := UI.label(name_, 18, UI.TEXT, true)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(l)
			var clock := UI.label("", 16, UI.MUTED)
			top.add_child(clock)
			_clocks.append([clock, func() -> String: return secs(c.since)])
			clock.text = secs(c.since)
			if c.state == "ringing":
				v.add_child(pages.w._button("Answer", func() -> void: t.answer(c), true))
				continue
			v.add_child(pages.w._words(c.place.trim_suffix("."), 16, UI.MUTED))
			if c.more != "":
				v.add_child(pages.w._words("Needs %s" % c.more, 16, UI.AMBER))
			if not mine:
				v.add_child(pages.w._button("Open", func() -> void:
					t.chosen = c
					t.changed.emit()))
		if not t.log_.is_empty():
			b.add_child(UI.label("Closed", 18, UI.TEXT, true))
			for r: Dictionary in t.log_.slice(0, 8):
				b.add_child(pages.w._words("%d. %s, %d of 5. %s" % [r.n, r.title, r.stars, r.why], 16, UI.MUTED))

	func _call(t: DispatchTrade, c: Dictionary) -> void:
		var col := _column("", 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := pages.w._scroll(col)
		if c.is_empty():
			var m := StreetMap.new(pages.game)
			m.custom_minimum_size.y = 430
			b.add_child(m)
			m.centre(Vector3.ZERO, 0.05)
			_air(b, t)
			return
		var head := HBoxContainer.new()
		b.add_child(head)
		var l := UI.label("Call %d" % c.n, 24, UI.TEXT, true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(l)
		var clock := UI.label(secs(c.since), 24, UI.TEXT, true)
		head.add_child(clock)
		_clocks.append([clock, func() -> String: return secs(c.since)])
		for s: String in c.said:
			b.add_child(pages.w._words(s, 19))
		if c.state == "open":
			var asks := HFlowContainer.new()
			b.add_child(asks)
			for k: String in DispatchTrade.ASKS:
				if not c.asked.has(k):
					asks.add_child(pages.w._button(DispatchTrade.ASKS[k][0], func() -> void: t.ask(c, k)))
		b.add_child(UI.label("What is it?", 19, UI.TEXT, true))
		var types := HFlowContainer.new()
		b.add_child(types)
		for k: String in DispatchTrade.KINDS:
			if k == "none":
				continue
			var q := pages.w._button(DispatchTrade.KINDS[k][0], func() -> void:
				pages._type = k)
			q.add_theme_font_size_override("font_size", 16)
			if pages._type == k:
				UI.plate(q, UI.ACCENT)
				for f: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
					q.add_theme_color_override(f, UI.ON_ACCENT)
			types.add_child(q)
		if not c.units.is_empty():
			b.add_child(UI.label("Sent", 19, UI.TEXT, true))
			for u: DispatchTrade.Unit in c.units:
				var row := HBoxContainer.new()
				b.add_child(row)
				var n := UI.label("", 17)
				n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(n)
				var say := func() -> String: return "%s: %s" % [u.name, "on scene" if u.state == "there" else "there in %s" % secs(maxf(0.0, u.left))]
				n.text = say.call()
				_clocks.append([n, say])
				row.add_child(pages.w._button("Call back", func() -> void: t.recall(u)))
		if c.more != "":
			b.add_child(pages.w._words("They need %s." % c.more, 18, UI.AMBER))
		var others := t.calls.filter(func(o: Dictionary) -> bool: return not is_same(o, c) and o.state != "ringing" and o.place == c.place)
		var row := HFlowContainer.new()
		b.add_child(row)
		if c.state == "open":
			for o: Dictionary in others:
				row.add_child(pages.w._button("Same as call %d" % o.n, func() -> void: t.join(c, o)))
			row.add_child(pages.w._button("Nobody is needed", func() -> void: t.hang_up(c)))
		_air(b, t)

	## The last things said on the air.
	func _air(b: VBoxContainer, _t2: DispatchTrade) -> void:
		b.add_child(UI.label("On the air", 19, UI.TEXT, true))
		var l := pages.w._words("", 16, UI.MUTED)
		b.add_child(l)
		var say := func() -> String: return "\n".join(pages.game.air.log.slice(0, 6).map(func(x: Dictionary) -> String: return "%s: %s" % [x.who, x.text]))
		l.text = say.call()
		_clocks.append([l, say])

	func _units(t: DispatchTrade, c: Dictionary) -> void:
		var col := _column("Units", 330)
		var b := pages.w._scroll(col)
		var can: bool = not c.is_empty() and c.state in ["open", "sent"]
		var send: Button
		for ch: String in Air.CHANNELS:
			b.add_child(UI.label(ch, 17, UI.MUTED, true))
			var l: Array = t.units.filter(func(u: DispatchTrade.Unit) -> bool: return u.channel == ch)
			if can:
				l.sort_custom(func(p: DispatchTrade.Unit, q: DispatchTrade.Unit) -> bool: return t._far(p, c.at) + (0.0 if p.state in ["free", "back"] else 1e6) < t._far(q, c.at) + (0.0 if q.state in ["free", "back"] else 1e6))
			for u: DispatchTrade.Unit in l:
				var q := Button.new()
				q.toggle_mode = true
				q.alignment = HORIZONTAL_ALIGNMENT_LEFT
				q.add_theme_font_size_override("font_size", 16)
				q.disabled = not can or u.state in ["going", "there"]
				q.button_pressed = pages._picked.has(u.name) and not q.disabled
				var say := func() -> String: return "%s   %s" % [u.name, "%s away" % Hud.distance(t._far(u, c.at)) if can and u.state in ["free", "back"] else SHORT[u.state]]
				q.text = say.call()
				for look: String in ["pressed", "hover_pressed"]:
					q.add_theme_stylebox_override(look, UI.box(Color(UI.ACCENT, 0.3), 6, 10, UI.ACCENT, 2))
				q.toggled.connect(func(on: bool) -> void:
					if on:
						pages._picked[u.name] = true
					else:
						pages._picked.erase(u.name))
				b.add_child(q)
		send = pages.w._button("Send", func() -> void:
			var who := t.units.filter(func(u: DispatchTrade.Unit) -> bool: return pages._picked.has(u.name) and u.state in ["free", "back"])
			if pages._type == "":
				GameState.toast.emit("Choose what it is first.", "warn")
			elif who.is_empty():
				GameState.toast.emit("Choose who goes first.", "warn")
			else:
				t.send(c, pages._type, who)
				pages._picked.clear(), can)
		send.disabled = not can
		col.add_child(send)
