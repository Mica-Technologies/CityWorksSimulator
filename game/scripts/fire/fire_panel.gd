class_name FirePanel
extends VBoxContainer
## The fire alarm control panel with its door open: what the screen says, the keys, the zones, the field
## circuits, the power, and the list of events. Anybody may look. Only the life safety technician has the
## key to more than ACK and SILENCE.

const PAGES := ["Zones", "Circuits", "Power", "Events"]
const LEDS := [["AC POWER", "GREEN"], ["FIRE ALARM", "RED"], ["SUPERVISORY", "AMBER"], ["TROUBLE", "AMBER"], ["SILENCED", "AMBER"]]

static var page := "Zones"

var game: Game
var sys: FireSystem
var w: FireWiring
var place: Premises.Place
var _lcd := RichTextLabel.new()
var _leds: Array[Panel] = []
var _say := Label.new()
var _body: VBoxContainer
var _live := {}                     # labels that change all the time
var _was := ""
var _t := 0.0


func _init(g: Game, s: FireSystem) -> void:
	game = g
	sys = s
	for p in g.main.premises.places:
		if p.system == s:
			place = p
			w = g.watch.wiring.get(p.id)


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	game.alarm.deed("panel")
	game.fire_coach.saw("panel")
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	add_child(top)
	# The screen and its lamps look the same in the dark and in the light, as they do on the wall.
	var face := PanelContainer.new()
	face.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	face.add_theme_stylebox_override("panel", UI.box(Color(0.10, 0.105, 0.11), 8, 14, Color(0.30, 0.31, 0.32), 1))
	top.add_child(face)
	var in_ := HBoxContainer.new()
	in_.add_theme_constant_override("separation", 20)
	face.add_child(in_)
	var glass := PanelContainer.new()
	glass.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glass.add_theme_stylebox_override("panel", UI.box(Color(0.015, 0.06, 0.035), 4, 14, Color(0, 0, 0), 2))
	in_.add_child(glass)
	_lcd.bbcode_enabled = true
	_lcd.custom_minimum_size.y = 152
	_lcd.scroll_active = false
	_lcd.add_theme_font_override("normal_font", UI.mono_font())
	_lcd.add_theme_font_size_override("normal_font_size", 19)
	_lcd.add_theme_color_override("default_color", Color(0.56, 1.0, 0.64))
	glass.add_child(_lcd)
	var lamps := VBoxContainer.new()
	lamps.add_theme_constant_override("separation", 8)
	lamps.alignment = BoxContainer.ALIGNMENT_CENTER
	in_.add_child(lamps)
	for q: Array in LEDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var led := Panel.new()
		led.custom_minimum_size = Vector2(14, 14)
		led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(led)
		row.add_child(UI.label(q[0], 16, Color(0.86, 0.87, 0.88)))
		lamps.add_child(row)
		_leds.append(led)
	# The keys.
	var keys := HBoxContainer.new()
	keys.add_theme_constant_override("separation", 8)
	add_child(keys)
	keys.add_child(_key("ACK", func() -> void:
		sys.acknowledge()
		_tell("Buzzer off. The lamp stays on until the cause is gone.")))
	keys.add_child(_key("SILENCE", func() -> void:
		var no := sys.silence()
		_tell(no if no != "" else ("Horns off. The strobes go on until the reset." if sys.in_alarm else "Nothing is sounding."))))
	if game.alarm.mine():
		keys.add_child(_key("RESET", func() -> void:
			var no := sys.reset()
			w.step()
			_tell(no if no != "" else ("Reset. " + ("Everything is normal." if not sys.has_off_normal() else "Something is still wrong: see the screen.")))))
		keys.add_child(_key("DRILL", func() -> void:
			sys.start_drill()
			_tell("Every horn and strobe is on. A drill is not reported to the station.")))
		var log := _key("Sign the log book", func() -> void:
			if not game.alarm.active.is_empty():
				game.alarm.active.info.signed = true
			_tell("Signed: %s, %s." % [game.alarm.weekday() if not game.alarm.practice else "today", Hud.clock(game.signals.clock)]))
		log.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
		keys.add_child(log)
	_say.add_theme_font_size_override("font_size", 18)
	_say.add_theme_color_override("font_color", UI.ACCENT)
	_say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_say.custom_minimum_size.y = 26
	_say.text = "The door is open." if game.alarm.mine() else "The rest is locked. It takes a life safety technician's key."
	add_child(_say)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	add_child(tabs)
	var group := ButtonGroup.new()
	for t: String in PAGES if game.alarm.mine() else ["Events"]:
		var b := _key(t, func() -> void:
			page = t
			_draw_page())
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = t == page
		for look: String in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(look, UI.box(Color(UI.ACCENT, 0.2), 6, 10, UI.ACCENT, 2))
		tabs.add_child(b)
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(s)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	s.add_child(_body)
	_draw_page()
	_look()


func _key(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void:
		act.call()
		_look())
	return b


func _tell(text: String) -> void:
	_say.text = text


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.2
		_look()


func _look() -> void:
	if not is_instance_valid(sys):
		return
	var lines := [sys.state_text(), ""]
	for t: String in sys.alarm_zones:
		lines.append("FIRE         " + (t if t != "*" else "GENERAL ALARM"))
	for d: Device in FireFaults.of_kind(place, ["pull", "detector", "riser"]):
		if d.latched and d.system == sys:
			lines.append("IN ALARM     " + d.alarm_text())
	for t: String in sys.supervisories.values():
		lines.append("SUPERVISORY  " + t)
	for t: String in sys.troubles.values():
		lines.append("TROUBLE      " + t)
	if lines.size() == 2:
		lines.append("%d devices answer. %s" % [sys.device_count(), Hud.clock(game.signals.clock)])
	if lines.size() > 7:
		lines = lines.slice(0, 6) + ["and %d more" % (lines.size() - 6)]
	_lcd.text = "\n".join(lines.map(func(t: String) -> String: return t.left(74)))
	var beat := fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.5 or GameState.reduce_flashing
	var lit := [sys.ac_power, sys.in_alarm and (beat or sys.acknowledged), not sys.supervisories.is_empty(), not sys.troubles.is_empty(), sys.in_alarm and sys.silenced]
	for i in _leds.size():
		var c: Color = {"GREEN": Color(0.25, 0.95, 0.35), "RED": Color(1.0, 0.16, 0.12), "AMBER": Color(1.0, 0.70, 0.12)}[LEDS[i][1]]
		_leds[i].add_theme_stylebox_override("panel", UI.box(c if lit[i] else c.darkened(0.78), 7, 0))
	# What the page shows is drawn again when any of it has changed.
	var now := str(sys.troubles.keys(), sys.supervisories.keys(), sys.events.size(), sys.events[0] if not sys.events.is_empty() else "", w.lifted.keys(), w.loaded, w.load_t >= 0.0, w.worn, Kit.has("panel_battery"))
	if now != _was and _was != "":
		_draw_page()
	_was = now
	if _live.has("volts"):
		(_live.volts as Label).text = "%.1f V DC" % w.battery_volts()


func _row(a: String, b: String, color := UI.TEXT) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.custom_minimum_size.y = 40
	var l := UI.label(a, 18, UI.TEXT, true)
	l.custom_minimum_size.x = 210
	row.add_child(l)
	var m := UI.label(b, 18, color)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(m)
	_body.add_child(row)
	return row


func _draw_page() -> void:
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var held: String = str(focus.get_meta("id", "")) if focus and _body.is_ancestor_of(focus) else ""
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_live = {}
	var here := page if game.alarm.mine() else "Events"
	game.fire_coach.saw(here.to_lower())
	match here:
		"Zones":
			for z: String in sys.zones():
				var n := FireFaults.of_kind(place, ["detector", "pull", "riser"]).filter(func(d: Device) -> bool: return d.zone_label() == z).size()
				if n == 0 and not sys.zone_option(z, "disabled"):
					continue
				var off := sys.zone_option(z, "disabled")
				_act(_row(z.capitalize(), "Disabled: an alarm here rings nothing" if off else "On, %d device%s" % [n, "" if n == 1 else "s"], UI.AMBER if off else UI.MUTED), "ENABLE" if off else "DISABLE", func() -> void:
					sys.set_zone_option(z, "disabled", not off)
					game.alarm.deed("zone", z)
					_tell("%s is %s." % [z.capitalize(), "on again" if off else "disabled. Put it back before you go"]), "zone_" + z)
		"Circuits":
			for c: String in FireWiring.CIRCUITS:
				var off := w.lifted.has(c)
				_act(_row(c, FireWiring.CIRCUITS[c] + (". Lifted: meter it for ohms to ground" if off else ""), UI.AMBER if off else UI.MUTED), "LAND" if off else "LIFT", func() -> void:
					if off:
						w.land(c)
					else:
						w.lift(c)
					game.alarm.deed("lift", c)
					_tell("%s is %s" % [c, "back on its terminals." if off else ("off its terminals." + (" The ground fault is still there." if sys.troubles.has("ground") else (" The ground fault has cleared." if w.ground else "")))]), "circuit_" + c)
		"Power":
			_row("120 volt supply", "%.1f V AC%s" % [w.ac_volts(), "" if w.ac_volts() > 0.0 else ". Its breaker is in the electrical panel in this room"], UI.TEXT if w.ac_volts() > 0.0 else UI.AMBER)
			_row("Charger", "27.3 V DC" if w.ac_volts() > 0.0 else "0.0 V DC")
			var v := _row("Standby batteries", "")
			_live.volts = v.get_child(1)
			_act(v, "Load test", func() -> void:
				w.loaded = ""
				w.load_t = 0.0
				_tell("Five seconds on the full alarm current."), "load").disabled = w.load_t >= 0.0
			if w.loaded != "":
				_row("Load test", "Held above 24 volts: good" if w.loaded == "good" else "Fell below 20 volts: worn out", UI.GREEN if w.loaded == "good" else UI.RED)
			_act(_row("", "They are changed as a pair, about every five years.", UI.MUTED), "Fit new batteries", func() -> void: _tell(game.alarm.fit_batteries(w)), "fit").disabled = not Kit.has("panel_battery")
		"Events":
			if sys.events.is_empty():
				_row("", "Nothing has happened since the panel was started.", UI.MUTED)
			for e: String in sys.events.slice(0, 40):
				var l := UI.label(e, 16, UI.RED if "ALARM  " in e else (UI.AMBER if "TROUBLE  " in e or "SUPERVISORY  " in e else UI.MUTED))
				l.add_theme_font_override("font", UI.mono_font())
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				_body.add_child(l)
	if held != "":
		for b: Button in _body.find_children("*", "Button", true, false):
			if b.get_meta("id", "") == held:
				b.grab_focus()


func _act(row: HBoxContainer, text: String, act: Callable, id: String) -> Button:
	var b := _key(text, act)
	b.set_meta("id", id)
	b.custom_minimum_size.x = 150
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	return b
