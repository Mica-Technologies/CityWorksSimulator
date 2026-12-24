class_name DispatchPages
extends CrewPages
## The console: what waits, the call in hand, and who can go. It is drawn anew when something changes, and
## only its clocks move in between.

const SHORT := {"free": "Free", "told": "Has the job", "going": "On the way", "there": "On scene", "back": "Going back"}
const KEYS := {1: "Emergency", 2: "Urgent", 3: "Routine"}
var _picked := {}                   # unit name -> chosen to be sent
var _type := ""
var _prio := 0
var _group := ""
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
	v.add_child(w._words("Blue is police, red is fire, yellow is city and company crews, and green is another player. White is a call. Drag to move, scroll to zoom.", 17, UI.MUTED))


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
		# A page drawn anew while the mouse is down would swallow the click.
		if now != _was and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			draw_all()
			return
		for q: Array in _clocks:
			q[0].text = q[1].call()

	## Everything that, when it changes, needs the page drawn again.
	func _look() -> String:
		var t := pages.crew as DispatchTrade
		var s := "%s|%d|%s|%s|%d|" % [t.chosen.get("n", 0), int(t.log_[0].n) if not t.log_.is_empty() else 0, pages._type, pages._group, pages._prio]
		for c: Dictionary in t.calls:
			s += "%d%s%s%d%d," % [c.n, c.state, c.more, c.said.size(), c.units.size()]
		for u: DispatchTrade.Unit in t.units:
			s += u.state[0] + ("+" if u.busy else "")
		return s

	func draw_all() -> void:
		# The keyboard stays on the button it was on, or on the one that has its place.
		var at := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
		var held: String = at.get_meta("id", at.get("text")) if at is Button and is_ancestor_of(at) else ""
		_clocks.clear()
		for c in get_children():
			remove_child(c)
			c.queue_free()
		var t := pages.crew as DispatchTrade
		var c: Dictionary = t.chosen
		if not c.is_empty() and c not in t.calls:
			t.chosen = {}
			c = {}
		_follow(c)
		_was = _look()
		_queue(t)
		_call(t, c)
		_units(t, c)
		if held != "":
			_hold.call_deferred(held)

	## Another call is on the screen: what was picked for the last one goes. A quick key can come before the page is
	## drawn again, so the keys ask for this too. Otherwise the next drawing would wipe what they set.
	func _follow(c: Dictionary) -> void:
		if pages._for != int(c.get("n", -1)):
			pages._for = int(c.get("n", -1))
			pages._picked.clear()
			pages._type = c.get("type", "")
			pages._prio = c.get("prio", 0)
			pages._group = Incidents.group_of(pages._type)

	func _hold(id: String) -> void:
		var all := find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.disabled and b.is_visible_in_tree())
		for b: Button in all:
			if b.get_meta("id", b.text) == id:
				b.grab_focus()
				return
		for b: Button in all:
			if b.has_meta("lead"):
				b.grab_focus()
				return
		if not all.is_empty():
			all[0].grab_focus()

	## Short cuts, so that no hand has to leave the keyboard. They are in the settings with all the other keys.
	func _unhandled_key_input(e: InputEvent) -> void:
		if not (e is InputEventKey and e.pressed and not e.echo) or not is_visible_in_tree():
			return
		var t := pages.crew as DispatchTrade
		if e.is_action("desk_answer"):
			var l := t.calls.filter(func(c: Dictionary) -> bool: return c.state == "ringing")
			if l.is_empty():
				return
			t.answer(l[0])
		elif e.is_action("desk_emergency"):
			_set_prio(1)
		elif e.is_action("desk_urgent"):
			_set_prio(2)
		elif e.is_action("desk_routine"):
			_set_prio(3)
		elif e.is_action("desk_send"):
			_send()
		else:
			return
		get_viewport().set_input_as_handled()

	func _set_prio(n: int) -> void:
		var c := (pages.crew as DispatchTrade).chosen
		if not c.is_empty():
			_follow(c)
			pages._prio = n

	func _send() -> void:
		var t := pages.crew as DispatchTrade
		var c := t.chosen
		if c.is_empty() or c.state not in ["open", "sent"]:
			return
		_follow(c)
		var who := t.units.filter(func(u: DispatchTrade.Unit) -> bool: return pages._picked.has(u.name) and u.ready())
		if pages._type == "":
			GameState.toast.emit("Choose what it is first.", "warn")
		elif pages._prio == 0:
			GameState.toast.emit("Choose how urgent it is first.", "warn")
		elif who.is_empty():
			GameState.toast.emit("Pick who goes first.", "warn")
		else:
			t.send(c, pages._type, who, pages._prio)
			pages._picked.clear()

	func _chip(text: String, on: bool, act: Callable) -> Button:
		var q := pages.w._button(text, act)
		q.add_theme_font_size_override("font_size", 16)
		if on:
			UI.plate(q, UI.ACCENT)
			for f: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
				q.add_theme_color_override(f, UI.ON_ACCENT)
		return q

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
			var name_: String = {"phone": "Ringing", "alarm": "Alarm", "radio": "On the radio"}[c.from] if c.state == "ringing" else (c.title if c.type == "assist" else (Incidents.title(c.type) if c.type != "" else "Call %d" % c.n))
			var l := UI.label(name_, 18, UI.TEXT, true)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(l)
			var clock := UI.label("", 16, UI.MUTED)
			top.add_child(clock)
			_clocks.append([clock, func() -> String: return secs(c.since)])
			clock.text = secs(c.since)
			if c.state == "ringing":
				var go := pages.w._button("Answer", func() -> void: t.answer(c), true)
				go.set_meta("id", "answer %d" % c.n)
				v.add_child(go)
				continue
			v.add_child(pages.w._words(c.place.trim_suffix("."), 16, UI.MUTED))
			if c.more != "":
				v.add_child(pages.w._words("Needs %s" % c.more, 16, UI.AMBER))
			if not mine:
				var see := pages.w._button("Open", func() -> void:
					t.chosen = c
					t.changed.emit())
				see.set_meta("id", "open %d" % c.n)
				v.add_child(see)
		if not t.log_.is_empty():
			b.add_child(UI.label("Closed", 18, UI.TEXT, true))
			for r: Dictionary in t.log_.slice(0, 8):
				b.add_child(pages.w._words("%d. %s, %d of 5. %s" % [r.n, r.title, r.stars, r.why], 16, UI.MUTED))

	func _call(t: DispatchTrade, c: Dictionary) -> void:
		var col := _column("", 0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if c.is_empty():
			var m := StreetMap.new(pages.game)
			m.size_flags_vertical = Control.SIZE_EXPAND_FILL
			col.add_child(m)
			m.centre(Vector3.ZERO, 0.05)
			_air(col)
			return
		var b := pages.w._scroll(col)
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
		if c.type != "assist":
			b.add_child(UI.label("What is it?", 19, UI.TEXT, true))
			var groups := HFlowContainer.new()
			b.add_child(groups)
			for g: String in Incidents.GROUPS:
				if not Incidents.GROUPS[g].any(Incidents.fits):
					continue
				groups.add_child(_chip(g, pages._group == g, func() -> void: pages._group = g))
			if pages._group != "":
				var types := HFlowContainer.new()
				b.add_child(types)
				for k: String in Incidents.GROUPS[pages._group].filter(Incidents.fits):
					types.add_child(_chip(Incidents.title(k), pages._type == k, func() -> void: pages._type = k))
		b.add_child(UI.label("How urgent is it?", 19, UI.TEXT, true))
		var how := HFlowContainer.new()
		b.add_child(how)
		for n: int in KEYS:
			how.add_child(_chip("%d  %s" % [n, KEYS[n]], pages._prio == n, _set_prio.bind(n)))
		if not c.units.is_empty():
			b.add_child(UI.label("Sent", 19, UI.TEXT, true))
			for u: DispatchTrade.Unit in c.units:
				var row := HBoxContainer.new()
				b.add_child(row)
				var n := UI.label("", 17)
				n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(n)
				var say := func() -> String: return "%s: %s" % [u.name, ("waiting for its turn" if not c.need.has(u.kind) else "on scene") if u.state == "there" else ("hasn't taken it yet" if u.state == "told" else ("on the way" if u.player else "there in %s" % secs(maxf(0.0, u.left))))]
				n.text = say.call()
				_clocks.append([n, say])
				var back := pages.w._button("Call back", func() -> void: t.recall(u))
				back.set_meta("id", "back " + u.name)
				row.add_child(back)
		if c.more != "":
			b.add_child(pages.w._words(("Now they need %s." if c.step > 0 else "They need %s.") % c.more, 18, UI.AMBER))
		var others := t.calls.filter(func(o: Dictionary) -> bool: return not is_same(o, c) and o.state != "ringing" and o.place == c.place)
		var row := HFlowContainer.new()
		b.add_child(row)
		if c.state == "open":
			for o: Dictionary in others:
				row.add_child(pages.w._button("Same as call %d" % o.n, func() -> void: t.join(c, o)))
			row.add_child(pages.w._button("Nobody is needed", func() -> void: t.hang_up(c)))
		_air(col)

	## The last things said on the air, in a list of their own at the foot of the page.
	func _air(col: VBoxContainer) -> void:
		col.add_child(UI.label("On the air", 19, UI.TEXT, true))
		var b := pages.w._scroll(col)
		var s := b.get_parent().get_parent() as ScrollContainer
		s.name = "Air"
		s.size_flags_vertical = Control.SIZE_FILL
		s.custom_minimum_size.y = 130
		var l := pages.w._words("", 16, UI.MUTED)
		b.add_child(l)
		var say := func() -> String: return "\n".join(pages.game.air.log.slice(0, 12).map(func(x: Dictionary) -> String: return "%s: %s" % [x.who, x.text]))
		l.text = say.call()
		_clocks.append([l, say])

	func _units(t: DispatchTrade, c: Dictionary) -> void:
		var col := _column("Units", 330)
		var b := pages.w._scroll(col)
		var can: bool = not c.is_empty() and c.state in ["open", "sent"]
		# Whoever the chosen type is for comes first, then the rest in their own order.
		var all: Array = Incidents.AGENCIES.keys()
		if can and pages._type not in ["", "assist"]:
			var first := Incidents.agencies_for(pages._type)
			all = first + all.filter(func(a: String) -> bool: return a not in first)
		for a: String in all:
			var l: Array = t.units.filter(func(u: DispatchTrade.Unit) -> bool: return u.kind in Incidents.AGENCIES[a])
			if l.is_empty():
				continue
			b.add_child(UI.label(a, 17, UI.MUTED, true))
			if can:
				l.sort_custom(func(p: DispatchTrade.Unit, q: DispatchTrade.Unit) -> bool: return t._far(p, c.at) + (0.0 if p.ready() else 1e6) < t._far(q, c.at) + (0.0 if q.ready() else 1e6))
			for u: DispatchTrade.Unit in l:
				var q := Button.new()
				q.set_meta("id", "unit " + u.name)
				q.toggle_mode = true
				q.alignment = HORIZONTAL_ALIGNMENT_LEFT
				q.add_theme_font_size_override("font_size", 16)
				q.disabled = not can or not u.ready()
				q.button_pressed = pages._picked.has(u.name) and not q.disabled
				var say := func() -> String: return "%s   %s%s" % [u.name, "%s away" % Hud.distance(t._far(u, c.at)) if can and u.ready() else SHORT[u.state], ", busy" if u.busy and u.ready() else ""]
				q.text = say.call()
				if u.player:
					q.icon = UI.icon("person", 18)
				_clocks.append([q, say])
				for look: String in ["pressed", "hover_pressed"]:
					q.add_theme_stylebox_override(look, UI.box(Color(UI.ACCENT, 0.3), 6, 10, UI.ACCENT, 2))
				q.toggled.connect(func(on: bool) -> void:
					if on:
						pages._picked[u.name] = true
					else:
						pages._picked.erase(u.name))
				b.add_child(q)
		var send := pages.w._button("Send", _send, can)
		send.disabled = not can
		col.add_child(send)
		col.add_child(pages.w._words("Keys: A to answer, 1 2 3 for priority, S to send.", 15, UI.MUTED))


## What dispatch is working on, as every player in the city may see it.
static func board(v: VBoxContainer, g: Game) -> void:
	var l: Array = g.dispatch.link.shown.get("calls", [])
	if l.is_empty() or DispatchLink.desk() == 0:
		return
	v.add_child(UI.label("What dispatch is working on", 20, UI.TEXT, true))
	for c: Array in l.slice(0, 6):
		v.add_child(g.windows._words("%d. %s, %s. %s%s" % [c[0], c[1], c[2], c[3] + ". " if c[3] != "" else "", ", ".join(c[4]) if not c[4].is_empty() else "Nobody sent yet"], 17, UI.MUTED))
