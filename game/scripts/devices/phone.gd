class_name Phone
extends Handheld
## The technician's own phone: in a pocket until it is wanted, then held up. The day's calls, the map,
## messages, the weather, the money, a camera and a light. It works the same for every trade: what the
## trade has to say comes through `desk`.
##
## A desk is a Dictionary of Callables, any of which may be missing:
## title() -> String; calls() -> [{title, place, far, text, pay, take, why}]; active() -> {} or {title,
## place, at, text, checks: [[text, done]], actions: [[label, Callable, main]], causes: [[key, label]],
## ready, file: Callable(key)}; money() -> [[label, value]]; people() -> [[name, what they are, Callable]].

const SCREEN := Vector2(0.0665, 0.144)
const PIXELS := Vector2i(430, 932)
const WORK := ["Jobs", "Messages", "Calls", "Money"]      # nobody is after somebody who is only out for a stroll
const APPS := [["Jobs", "report"], ["Map", "map"], ["Messages", "message"], ["Calls", "phone"], ["Weather", "cloud"], ["Money", "wallet"], ["You", "person"], ["Fuel", "fuel"], ["Camera", "camera"], ["Light", "lightbulb"]]

## Newest first: {from, text, at, unread}.
static var inbox: Array[Dictionary] = []

var desk := {}
var app := ""
var _page: VBoxContainer
var _bar: HBoxContainer
var _clock: Label
var _bars: Bars
var _net: Label
var _picked := ""
var _t := 0.0
var _buzz := AudioStreamPlayer3D.new()
var _lens: Camera3D
var _lens_port: SubViewport


static func note(from: String, text: String, at: float) -> void:
	inbox.push_front({"from": from, "text": text, "at": at, "unread": true})
	if inbox.size() > 60:
		inbox.pop_back()


static func unread() -> int:
	return inbox.filter(func(m: Dictionary) -> bool: return m.unread).size()


func _ready() -> void:
	_body()
	screen = TouchScreen.make(SCREEN, PIXELS)
	screen.position.z = 0.0046
	add_child(screen)
	add_child(_buzz)
	held = Vector3(0.052, -0.004, -0.196)
	away = Vector3(0.09, -0.34, -0.14)
	super()
	GameState.dressed.connect(func() -> void:
		screen.root.theme = UI.theme()
		if up:
			show_app(app))


## A slab of glass with a metal rim in a rubber case, and the fingers round it.
func _body() -> void:
	var kit := {}
	Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.0012)), Vector3(0.0378, 0.0768, 0.0050))
	Hardware.box(kit, "alu", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0005)), Vector3(0.0360, 0.0752, 0.0038))
	Hardware.box(kit, "dark", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0042)), Vector3(0.0350, 0.0742, 0.0003))
	for y: float in [0.030, 0.044]:
		Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, Vector3(0.0385, y, 0)), Vector3(0.0009, 0.006, 0.0018))
	for i in 3:
		Hardware.tube(kit, "dark", [Vector3(-0.022, 0.060 - i * 0.017, -0.006), Vector3(-0.022, 0.060 - i * 0.017, -0.0078)], [0.0062, 0.0058], 16)
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# The left hand holds it from behind: a palm, four fingers that come round the edge, and the thumb.
	var limbs := [
		[[Vector3(-0.006, -0.052, -0.030), Vector3(0.004, -0.010, -0.026)], 0.030],
		[[Vector3(-0.034, -0.058, -0.022), Vector3(-0.0465, -0.028, -0.004), Vector3(-0.0435, -0.004, 0.0065)], 0.0098],
	]
	for i in 4:
		var y := 0.016 - i * 0.0205
		limbs.append([[Vector3(0.010, y - 0.012, -0.026), Vector3(0.040, y - 0.004, -0.018), Vector3(0.0465, y, -0.004), Vector3(0.0405, y + 0.001, 0.0062)], 0.0082 - i * 0.0004])
	for l: Array in limbs:
		limb(l[0], l[1], skin())
	limb([Vector3(-0.008, -0.058, -0.032), Vector3(-0.022, -0.120, -0.040), Vector3(-0.034, -0.170, -0.040)], 0.027, skin())
	limb([Vector3(-0.030, -0.150, -0.040), Vector3(-0.060, -0.300, -0.030)], 0.042, sleeve())


# ---------------------------------------------------------------- in and out of the pocket

func raise(to := "") -> void:
	lift()
	show_app(to)


func lower() -> void:
	super()
	_drop_lens()


func put_away() -> void:
	game.devices.put_away()


## A message has come, or somebody is calling.
func buzz() -> void:
	_nudge = 0.5
	_buzz.stream = _hum()
	_buzz.play()
	if up and app in ["", "Messages"]:
		show_app(app)


static func _hum() -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.resource_name = "phone_buzz"
	var g := Loudness.gain("phone_buzz")
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 22050
	var n := 22050 * 7 / 10
	var d := PackedByteArray()
	d.resize(n * 2)
	for i in n:
		var t := i / 22050.0
		var on := 1.0 if t < 0.24 or t > 0.36 and t < 0.6 else 0.0
		d.encode_s16(i * 2, int(clampf(g * 0.28 * on * (sin(t * TAU * 172.0) + 0.4 * sin(t * TAU * 344.0) + 0.2 * sin(t * TAU * 520.0)) / 1.6, -1.0, 1.0) * 32000.0))
	w.data = d
	return w


func _process(delta: float) -> void:
	super(delta)
	if not visible:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		if is_instance_valid(_clock):
			_clock.text = Hud.clock(game.signals.clock)
		_signal()
	if _lens:
		_lens.global_transform = (get_parent() as Node3D).global_transform


# ---------------------------------------------------------------- what is on it

func show_app(name_: String) -> void:
	_drop_lens()
	app = name_
	screen.clear()
	var back := ColorRect.new()
	back.color = UI.BG
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.root.add_child(back)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s: String in ["left", "right"]:
		m.add_theme_constant_override("margin_" + s, 18)
	m.add_theme_constant_override("margin_top", 14)
	m.add_theme_constant_override("margin_bottom", 10)
	screen.root.add_child(m)
	screen.root.theme = UI.theme()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	_status(v)
	_page = v
	match app:
		"": _home(v)
		"Jobs": _jobs(v)
		"Map": _map(v)
		"Messages": _messages(v)
		"Calls": _calls(v)
		"Phone": _own(v)
		"Reader": game.crew.pages.tab("Reader", v)   # the parking officer's, which goes where the officer goes
		"Weather": _weather(v)
		"Money": _money(v)
		"You": _you(v)
		"Fuel": _fuel(v)
		"Camera": _camera(v)
	# The bar at the foot: a long press-free way home, as on a real one.
	var foot := Button.new()
	foot.custom_minimum_size = Vector2(150, 30)
	foot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	foot.text = "Home" if app != "" else "Put away"
	foot.pressed.connect(func() -> void:
		if app != "":
			show_app("")
		else:
			put_away())
	v.add_child(foot)


func _status(v: VBoxContainer) -> void:
	_bar = HBoxContainer.new()
	v.add_child(_bar)
	_clock = UI.label(Hud.clock(game.signals.clock), 17, UI.TEXT, true)
	_clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.add_child(_clock)
	# What the network gives here: a carrier's site that is down takes the bars away.
	_bars = Bars.new()
	_bars.custom_minimum_size = Vector2(20, 18)
	_bar.add_child(_bars)
	_net = UI.label("", 15, UI.TEXT)
	_bar.add_child(_net)
	_signal()
	_bar.add_child(UI.label("  %d%%" % (100 - int(fmod(game.signals.clock / 3600.0, 24.0) * 2.6)), 15, UI.TEXT))


## Four bars, as many of them bright as there is signal.
class Bars extends Control:
	var n := 4

	func _draw() -> void:
		for i in 4:
			var h := 4.0 + i * 3.6
			draw_rect(Rect2(i * 5.0, size.y / 2.0 + 8.0 - h, 3.4, h), UI.TEXT if i < n else Color(UI.TEXT, 0.25))


func _signal() -> void:
	if not is_instance_valid(_bars):
		return
	var got: Dictionary = game.cell.world.phone(game.player.global_position)
	_net.text = " 5G" if got.bars > 0 else " No service"
	if _bars.n != int(got.bars):
		_bars.n = got.bars
		_bars.queue_redraw()


func _title(v: VBoxContainer, text: String) -> void:
	v.add_child(UI.label(text, 32, UI.TEXT, true))


func _say(v: Control, text: String, size := 18, color := UI.TEXT) -> Label:
	var l := UI.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(l)
	return l


func _button(v: Control, text: String, act: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 50
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(act)
	if main:
		UI.lead(b)
	v.add_child(b)
	return b


func _scroll(v: VBoxContainer) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(s)
	var b := VBoxContainer.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_constant_override("separation", 12)
	s.add_child(b)
	return b


func _card(v: Control) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.box(UI.SURFACE, 14, 14, UI.LINE, 1))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(p)
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 6)
	p.add_child(b)
	return b


func _ask(key: String, or_: Variant = null) -> Variant:
	return desk[key].call() if desk.has(key) else or_


func _home(v: VBoxContainer) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 34
	v.add_child(gap)
	var big := UI.label(Hud.clock(game.signals.clock), 62, UI.TEXT, true)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(big)
	var line := _say(v, str(_ask("title", "")), 18, UI.MUTED)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var a: Dictionary = _ask("active", {})
	if not a.is_empty():
		var c := _card(v)
		c.add_child(UI.label(a.title, 20, UI.TEXT, true))
		_say(c, a.place, 16, UI.MUTED)
	elif unread() > 0:
		var c := _card(v)
		var m: Dictionary = inbox.filter(func(q: Dictionary) -> bool: return q.unread)[0]
		c.add_child(UI.label(m.from, 18, UI.TEXT, true))
		_say(c, m.text, 16, UI.MUTED)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 18)
	v.add_child(g)
	for q: Array in APPS + ([["Reader", "report"]] if game.crew and "Reader" in game.crew.tabs() else []):
		if q[0] == "You" and not game.upkeep.on() or q[0] == "Fuel" and not game.fueling.on() or game.roaming and q[0] in WORK:
			continue
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation", 5)
		g.add_child(cell)
		var b := Button.new()
		b.custom_minimum_size = Vector2(72, 72)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.icon = UI.icon(q[1], 34)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.tooltip_text = q[0]
		for look: String in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(look, UI.box(UI.RAISED if look == "normal" else Color(UI.ACCENT, 0.35), 18, 8))
		b.pressed.connect(func() -> void:
			if q[0] == "Light":
				game.player.light()
				show_app("")
				return
			show_app(q[0]))
		cell.add_child(b)
		var n := unread() if q[0] == "Messages" else 0
		var l := UI.label(q[0] if n == 0 else "%s (%d)" % [q[0], n], 14, UI.TEXT if n == 0 else UI.ACCENT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.add_child(l)


func _jobs(v: VBoxContainer) -> void:
	_title(v, "Jobs")
	var b := _scroll(v)
	var a: Dictionary = _ask("active", {})
	if a.is_empty():
		var list: Array = _ask("calls", [])
		if list.is_empty():
			_say(b, "Nothing waiting.", 18, UI.MUTED)
		for j: Dictionary in list:
			var c := _card(b)
			c.add_child(UI.label(j.title, 21, UI.TEXT, true))
			_say(c, "%s\n%s away, pays $%s" % [j.place, j.far, j.pay], 16, UI.MUTED)
			_say(c, "“%s”" % j.text, 17)
			if j.get("bike", "") != "":
				_say(c, j.bike, 16, UI.GREEN if j.bike.begins_with("Fine") else UI.AMBER)
			_button(c, "Take it", func() -> void:
				j.take.call()
				show_app("Jobs"), true)
		return
	b.add_child(UI.label(a.title, 24, UI.TEXT, true))
	if game.crew and "Reader" in game.crew.tabs():
		_button(b, "Open the reader", func() -> void: show_app("Reader"), true)
	_say(b, a.place, 17, UI.MUTED)
	_say(b, "“%s”" % a.text, 18)
	if a.get("bike", "") != "":
		_say(b, a.bike, 17, UI.GREEN if a.bike.begins_with("Fine") else UI.AMBER)
	_button(b, "Show on the map", func() -> void: show_app("Map"))
	for q: Array in a.get("actions", []):
		_button(b, q[0], q[1], q.size() > 2 and q[2])
	if a.get("why", "") != "":
		_say(b, a.why, 16, UI.MUTED)
	b.add_child(UI.label("Before you leave", 20, UI.TEXT, true))
	for c: Array in a.get("checks", []):
		var row := UI.check(c[0], c[1], 16)
		for l in row.get_children():
			if l is Label:
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_child(row)
	if a.get("causes", []).is_empty():
		return
	b.add_child(UI.label("What did you find?", 20, UI.TEXT, true))
	var group := ButtonGroup.new()
	for k: Array in a.causes:
		var cb := _button(b, k[1], func() -> void: pass)
		cb.toggle_mode = true
		cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		cb.button_group = group
		cb.button_pressed = k[0] == _picked
		for look: String in ["pressed", "hover_pressed"]:
			cb.add_theme_stylebox_override(look, UI.box(Color(UI.ACCENT, 0.2), 6, 10, UI.ACCENT, 2))
		cb.toggled.connect(func(on: bool) -> void:
			if on:
				_picked = k[0])
	var send := _button(b, "File the report", func() -> void:
		if _picked == "":
			GameState.toast.emit("Pick the cause first.", "warn")
			return
		var said := _picked
		_picked = ""
		put_away()
		a.file.call(said), true)
	send.disabled = not a.get("ready", false)
	if send.disabled:
		_say(b, "You can file the report once everything above is done.", 16, UI.MUTED)


func _map(v: VBoxContainer) -> void:
	if game.roaming:
		(game.crew.pages as RoamPages).map(v, _roam_say, _roam_press, put_away)
		return
	var m := StreetMap.new(game)
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(m)
	var a: Dictionary = _ask("active", {})
	var here := game.player.global_position
	if a.has("at"):
		m.chosen = a.get("site")
		m.centre((here + a.at) / 2.0, clampf(360.0 / maxf(300.0, here.distance_to(a.at)), 0.05, 0.5))
	else:
		m.centre(here)


func _roam_say(v: Control, text: String) -> Label:
	return _say(v, text, 17, UI.MUTED)


## As wide as its words, for several in a row.
func _roam_press(v: Control, text: String, act: Callable, main := false) -> Button:
	var b := _button(v, text, act, main)
	b.autowrap_mode = TextServer.AUTOWRAP_OFF
	return b


func _messages(v: VBoxContainer) -> void:
	_title(v, "Messages")
	var b := _scroll(v)
	if inbox.is_empty():
		_say(b, "No messages.", 18, UI.MUTED)
	for m: Dictionary in inbox:
		var c := _card(b)
		c.add_child(UI.label(m.from, 19, UI.ACCENT if m.unread else UI.TEXT, true))
		_say(c, m.text, 17)
		_say(c, Hud.clock(m.at), 14, UI.MUTED)
		m.unread = false


## The numbers a trade needs, laid out by the trade: the monitoring station, the control room.
func _own(v: VBoxContainer) -> void:
	game.crew.pages.tab("Phone", v)


func _calls(v: VBoxContainer) -> void:
	_title(v, "Calls")
	if game.crew and "Phone" in game.crew.tabs():
		_button(v, "Monitoring station and front desks" if game.trade == "fire" else "%s, control room" % game.crew.company, func() -> void: show_app("Phone"), true)
	var b := _scroll(v)
	for q: Array in _ask("people", []):
		var c := _card(b)
		c.add_child(UI.label(q[0], 20, UI.TEXT, true))
		_say(c, q[1], 16, UI.MUTED)
		_button(c, "Call", func() -> void:
			put_away()
			q[2].call())


func _weather(v: VBoxContainer) -> void:
	_title(v, "Weather")
	var sky: SkyDome = game.main.sky
	var c := _card(v)
	c.add_child(UI.label("Snow" if sky.snowing > 0.0 else "Drizzle" if sky.drizzling() else "Fog" if GameState.mist > 0.2 else ["Clear", "Cloudy", "Rain", "Thunderstorm"][sky.weather], 34, UI.TEXT, true))
	_say(c, "%s, now" % game.main.map.name, 17, UI.MUTED)
	if game.roaming:
		(game.crew.pages as RoamPages).sky(_scroll(v), _roam_say, _roam_press)
		return
	_say(v, "Sunrise and sunset change what drivers see. Low sun blinds cameras that face it.", 16, UI.MUTED)


func _money(v: VBoxContainer) -> void:
	_title(v, "Money")
	var b := _scroll(v)
	for q: Array in _ask("money", []):
		var c := _card(b)
		_say(c, q[0], 16, UI.MUTED)
		c.add_child(UI.label(q[1], 26, UI.TEXT, true))
	_say(b, "Orders and the accounts are on the computer at the shop.", 16, UI.MUTED)


# ---------------------------------------------------------------- the camera

## Food, drink and rest.
func _you(v: VBoxContainer) -> void:
	_title(v, "You")
	if game.upkeep.on():
		NeedsPage.you(game.upkeep, _scroll(v), show_app.bind("You"), put_away, true)


func _fuel(v: VBoxContainer) -> void:
	_title(v, "Fuel")
	if game.fueling.on():
		FuelPage.show(game.fueling, _scroll(v), put_away)


func _camera(v: VBoxContainer) -> void:
	_lens_port = SubViewport.new()
	_lens_port.size = Vector2i(390, 640)
	_lens_port.world_3d = game.get_viewport().world_3d
	_lens_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_lens_port)
	_lens = Camera3D.new()
	_lens.near = 0.32
	_lens.far = 1200.0
	_lens.fov = 58.0
	_lens_port.add_child(_lens)
	_lens.current = true
	_lens.global_transform = (get_parent() as Node3D).global_transform
	var t := TextureRect.new()
	t.texture = _lens_port.get_texture()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(t)
	_button(v, "Take a picture", func() -> void:
		await RenderingServer.frame_post_draw
		if _lens_port == null:
			return
		DirAccess.make_dir_recursive_absolute("user://photos")
		var to := "user://photos/%s.jpg" % Time.get_datetime_string_from_system().replace(":", "-")
		_lens_port.get_texture().get_image().save_jpg(to, 0.92)
		GameState.deed.emit("photo", null, _lens.global_transform)
		GameState.toast.emit("Saved to your photos.", "good"), true)


func _drop_lens() -> void:
	if _lens_port:
		_lens_port.queue_free()
		_lens_port = null
		_lens = null
