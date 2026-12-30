class_name SettingsPage
extends PanelContainer
## Every setting, on six pages. What the one under the mouse or the keyboard does is told at the right.

const PAGES := [["Display", "monitor"], ["Graphics", "sliders"], ["Game", "wrench"], ["Controls", "keyboard"], ["Sound", "sound"], ["Comfort", "eye"]]

static var page := "Display"

var _back: Callable
var _list: VBoxContainer
var _name := UI.label("", 24, UI.TEXT, true)
var _note := UI.label("", 18, UI.MUTED)
var _wait := ""               # the action waiting for a key
var _presets: OptionButton
var _shown: Array[String] = []     # the settings on this page: what its reset puts back
var _tools := {}                    # trade -> what its number keys take out


func _init(back: Callable, tools := {}) -> void:
	_back = back
	_tools = tools


func _ready() -> void:
	_draw_page()


## Draws the page: from how far down, and with the keyboard on which row. -1 is the tab at the top.
func _draw_page(at := 0, row := -1) -> void:
	var room := get_viewport_rect().size
	custom_minimum_size = Vector2(minf(1240, room.x - 40.0), minf(800, room.y - 40.0))
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var h := UI.label("Settings", 34, UI.TEXT, true)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(h)
	top.add_child(_button("Back", _back))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	tabs.add_to_group("tabs")
	v.add_child(tabs)
	for p: Array in PAGES:
		var b := _button(p[0], func() -> void:
			page = p[0]
			_wait = ""
			_draw_page())
		b.icon = UI.icon(p[1], 20)
		b.expand_icon = false
		if p[0] == page:
			UI.lead(b, 10)
			b.set_meta("lead", true)
			if row < 0:
				b.grab_focus.call_deferred()
		tabs.add_child(b)
	var two := HBoxContainer.new()
	two.add_theme_constant_override("separation", 28)
	two.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(two)
	var s := ScrollContainer.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	two.add_child(s)
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_right", 14)
	s.add_child(m)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	m.add_child(_list)
	_shown.clear()
	var side := PanelContainer.new()
	side.custom_minimum_size.x = 330 if room.x > 1240.0 else 250
	side.add_theme_stylebox_override("panel", UI.box(UI.BG, 8, 18))
	two.add_child(side)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 10)
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ss := ScrollContainer.new()
	ss.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(ss)
	ss.add_child(sv)
	_name = UI.label("", 24, UI.TEXT, true)
	_note = UI.label("", 18, UI.MUTED)
	for l: Label in [_name, _note]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sv.add_child(l)
	_tell(page, {"Display": "Window, resolution and frame rate.", "Graphics": "How the game looks. Start with a preset and change what you like.", "Game": "How much help you get, how busy the city is, and whether you and the truck run low.",
		"Controls": "You can change any key. Click one, then press the new key. Some keys do different things in different trades: point at one to see what.", "Sound": "How loud things are.", "Comfort": "Make the game easier to read and play."}[page])
	call("_" + page.to_lower())
	var foot := HBoxContainer.new()
	v.add_child(foot)
	foot.add_child(_button("Reset this page", _reset))
	if row >= 0:
		var hot := _hot(row)
		if hot:
			hot.grab_focus.call_deferred()
	if at > 0:
		await get_tree().process_frame
		s.scroll_vertical = at


## The same page again after a change, with the keyboard where it was.
func _again() -> void:
	var s := _list.get_parent().get_parent() as ScrollContainer
	var on := get_viewport().gui_get_focus_owner()
	var row := -1
	for i in _list.get_child_count():
		if on and _list.get_child(i).is_ancestor_of(on):
			row = i
	_draw_page(s.scroll_vertical, row)


## What is worked in a row of the page.
func _hot(row: int) -> Control:
	if row >= _list.get_child_count():
		return null
	for c: Control in _list.get_child(row).find_children("*", "Control", true, false):
		if c is BaseButton or c is Slider:
			return c
	return null


# ---------------------------------------------------------------- the pages

func _display() -> void:
	_pick("Window", "Borderless full screen lets you switch to other programs instantly. Exclusive can be a little faster, and some variable refresh screens need it.", "window_mode", Graphics.WINDOW)
	if DisplayServer.get_screen_count() > 1:
		var names := ["Current screen"]
		for i in DisplayServer.get_screen_count():
			var z := DisplayServer.screen_get_size(i)
			names.append("Screen %d, %d x %d" % [i + 1, z.x, z.y])
		_pick("Screen", "Which screen the game is on.", "monitor", names, -1)
	_pick("V-Sync", "Prevents screen tearing. On waits for the screen. Adaptive only waits while the computer keeps up. Fast draws as many frames as it can and shows the newest. Off has the least delay, but the picture can tear.", "vsync_mode", Graphics.VSYNC)
	_pick("Frame limit", "The most frames per second. A limit just under your screen's refresh rate keeps the computer cool and quiet, and works well with a variable refresh screen.", "fps_cap", Graphics.CAPS.map(func(n: int) -> String: return "None" if n == 0 else str(n)))
	_tick("Slow down in the background", "Runs at 30 frames per second while another window is in front.", "rest_behind")
	_head("Resolution")
	_pick("Method", "How a smaller picture is scaled up to fill the screen. Plain stretches it. FSR 1 sharpens the edges. FSR 2 combines several frames and looks best, but costs more. It also smooths edges on its own.%s" % (" MetalFX is Apple's way of doing what FSR 1 does, and is quick. MetalFX temporal combines several frames like FSR 2: smoother, but it costs more." if Graphics.upscalers().size() > 3 else ""), "upscaler", Graphics.upscalers(), 0, _again)
	var o := OptionButton.new()
	var at := 4
	for i in Graphics.SCALES.size():
		o.add_item("%s, %d%%" % [Graphics.SCALES[i][0], roundi(Graphics.SCALES[i][1] * 100.0)])
		if absf(GameState.render_scale - Graphics.SCALES[i][1]) < 0.012:
			at = i
	o.add_item("My own")
	o.select(at)
	o.item_selected.connect(func(i: int) -> void:
		if i < Graphics.SCALES.size():
			GameState.render_scale = Graphics.SCALES[i][1]
			GameState.save_settings()
			_again())
	_row("Render scale", "How large the city is drawn before it fills the screen. Smaller is faster. Text and menus are always full size.", o)
	_slide("Exactly", "The same setting, as an exact number. Above 100% the picture is drawn larger than the screen and scaled down: very smooth, but very demanding.", "render_scale", 0.4, 1.0 if GameState.upscaler > 0 else 1.5, 0.01, "%")
	if GameState.upscaler in [1, 2]:
		_slide("Sharpness", "How much FSR sharpens the final picture.", "sharpness", 0.0, 1.0, 0.05, "%")
	_head("View")
	_slide("Field of view", "How much you see to the left and right. A wider view can help with motion sickness.", "fov", 60, 100, 1, "°")
	_slide("Brightness", "Turn it up until you can just see into the shadows at night.", "brightness", 0.8, 1.5, 0.05, "%")
	_pick("Title screen", "The scene behind the main menu. Each one has its own music. By time of day goes by the clock on your computer.", "title_scene", ["By time of day", "Morning", "Day", "Night"])
	_pick("Frame rate readout", "Shown in the corner of the screen. The full one also tells you whether the graphics card or the rest of the computer is the bottleneck.", "overlay", ["Off", "Frames per second", "Everything"])


func _graphics() -> void:
	_presets = OptionButton.new()
	for t: String in Graphics.PRESETS:
		_presets.add_item(t)
	_presets.add_item("My own")
	_presets.select(GameState.quality)
	_presets.item_selected.connect(func(i: int) -> void:
		Graphics.choose(i)
		GameState.save_settings()
		_again())
	_row("Quality", "Sets everything on this page. Low is for older computers and integrated graphics. Medium suits most. High adds bounced light, shadows from street lamps and wet reflections. Ultra is for the most powerful graphics cards.", _presets)
	_head("Light")
	_level("Sun shadows", "How sharp sun and moon shadows are, and how far away they show.", "g_shadows", ["Low", "Medium", "High", "Ultra"])
	_level("Street lamp shadows", "Cars, people and poles cast shadows under the street lamps nearest you at night.", "g_lamp_shadows", ["Off", "Nearest", "More"])
	_level("Contact shadows", "The soft dark in corners and where things touch the ground.", "g_ao", ["Off", "On", "Fine"])
	_level("Bounced light", "A sunlit wall lights the ground in front of it with its own color.", "g_bounce", ["Off", "On", "Fine"])
	_level("Reflections", "Reflections on wet roads and in glass.", "g_reflections", ["Off", "On", "Fine"])
	_level("Haze", "Beams of light in fog and rain.", "g_haze", ["Off", "On"])
	_level("Halos in fog", "Signals and street lamps glow through the fog at night.", "g_halos", ["Off", "On"])
	_level("Glow", "A soft glow around the brightest lights.", "g_bloom", ["Off", "On"])
	_level("Eyes adjust", "The view takes a moment to adjust to dark and bright, like your eyes do.", "g_eye", ["Off", "On"])
	_head("The city")
	_level("Ground depth", "Grass, gravel and sand near you have real bumps and hollows.", "g_ground", ["Off", "On", "Fine"])
	_level("Surface detail", "Grain, cracks and wear on roads, walls and ground.", "g_detail", ["Low", "Medium", "High"])
	_level("Grass", "How thick the grass is, and how far away it shows.", "g_grass", ["Off", "Some", "Thick", "Meadow"])
	_level("Clouds", "How detailed the clouds are.", "g_clouds", ["Low", "Medium", "High", "Ultra"])
	_slide("Full detail distance", "In map squares. Farther away, buildings and trees are simpler.", "view_chunks", 2, 5, 1, "", true)
	_head("Edges")
	_level("Smooth edges", "FXAA is fastest and a little soft. SMAA is sharper. MSAA is best for thin wires and poles, but more demanding. TAA is steady but can smear. FSR 2 does this on its own, so this isn't used with it.", "g_aa", Graphics.AA)


func _game() -> void:
	_pick("Help", "Shows part names, the keys that work them, and hints. With it off, you work from the drawings, like on the real job.", "help", ["None", "Names and keys", "Names, hints and faults"])
	_tick("Walk me through every call", "Tells you what to do next and why. {coach} turns it on or off during a call.", "walk")
	_tick("Sliding", "The handbrake ({handbrake}) makes the back end step out. Steer the other way to catch it. With this off, it only slows you down.", "sliding")
	_tick("Rough ground", "Off the pavement you go slower, take longer to stop and get shaken about. With this off, a lawn drives like a street.", "rough_ground")
	_slide("Traffic", "How many cars are on the roads. Fewer cars are easier on the processor.", "traffic_density", 0.3, 1.6, 0.1, "%")
	_pick("Crashes", "How often drivers make mistakes.", "crashes", ["None", "Rare", "Now and then", "Often"])
	_pick("Food, drink and rest", "You get hungry, thirsty and tired as you work. Running low slows you down but never stops you. Realistic wears you out twice as fast as Relaxed, and you notice it more.", "needs", ["Off", "Relaxed", "Realistic"])
	_pick("Fuel", "Your truck uses fuel, and you fill it up at a station or in your own yard. If it runs out, you can have some brought to you. Realistic uses it twice as fast as Relaxed, and fuel costs the company more.", "fuel", ["Off", "Relaxed", "Realistic"])
	_pick("Discord status", "If Discord is running, your friends there can see your trade and the job you're on, or just that you're playing. It never shows your name or anything you've typed.", "discord", ["Off", "Just the game", "What I'm doing"])
	_live(Discord.how)


func _controls() -> void:
	_slide("Mouse speed", "How fast the view turns.", "mouse_sensitivity", 0.2, 3.0, 0.1, "x")
	_tick("Mouse up looks down", "Inverts the view up and down.", "invert_y")
	_pick("Longer tasks", "Taking a part out or putting one in takes a moment. Hold the key, or press it once and let go.", "press_once", ["Hold the key", "Press once"])
	_head("Controller")
	_slide("Stick speed", "How fast the sticks turn the view and move the pointer.", "pad_look", 0.3, 2.5, 0.1, "x")
	_slide("Dead zone", "How far a stick has to move before it counts. Turn it up if the view drifts on its own.", "pad_dead", 0.05, 0.4, 0.01, "%")
	_pick("Button names", "What the buttons are called on your controller, for the prompts on the screen.", "pad_names", ["A, B, X, Y", "Cross, Circle, Square, Triangle", "B, A, Y, X"], 0, _again)
	_shown.append("pad_binds")
	var can := Keys.LIST.filter(func(a: Array) -> bool: return a[2] in ["Moving", "Working", "Tablet and help", "Playing together"] and a[0] not in ["forward", "back", "left", "right", "tablet"] + Pad.TOOLS)
	for q: Array in Pad.FREE:
		var o := OptionButton.new()
		for a: Array in can:
			o.add_item(a[1])
			if a[0] == Pad.bound(q[0]):
				o.select(o.item_count - 1)
		o.fit_to_longest_item = false
		o.clip_text = true
		o.item_selected.connect(func(i: int) -> void:
			GameState.pad_binds[q[0]] = can[i][0]
			GameState.save_settings())
		_row(Pad.called(q[0]), "What this button does. Whatever has no button of its own is on a list: %s opens it." % Pad.called(Pad.MORE), o)
	_shown.append("binds")
	var group := ""
	for a: Array in Keys.LIST:
		if a[2] != group:
			group = a[2]
			_head(group)
		var b := _button("Press a key" if _wait == a[0] else Keys.name_of(Keys.of(a[0])), Callable())
		b.pressed.connect(func() -> void:
			_wait = a[0]
			b.grab_focus()
			_again())
		if _wait == a[0]:
			UI.lead(b, 10)
		var other := Keys.taken(Keys.of(a[0]), a[0])
		_row(a[1], "Click, then press the new key, the middle mouse button or one of the side ones. Esc cancels." + _by_trade(a[0]) + ("\n\nThis key is also used for: %s." % _what(other).to_lower() if other != "" else ""), b, other != "")


## What a key does in each trade, where that is not the same everywhere. Trades that agree share a line.
func _by_trade(action: String) -> String:
	var lines := {}                  # what it does -> the trades
	var i: int = Keys.TOOL_KEYS.find(action)
	if i >= 0:
		for t: String in _tools:
			if _tools[t].size() > i and str(_tools[t][i]) != "":
				lines.get_or_add(str(_tools[t][i]), []).append(t)
	for q: Array in Keys.USES.get(action, []):
		lines[q[1]] = [q[0]]
	var out := ""
	for what: String in lines:
		var who: Array = lines[what]
		out += "\n\n%s: %s." % ["Every trade" if who.size() == _tools.size() and i >= 0 else ", ".join(who), what.left(1).to_lower() + what.substr(1)]
	return out


func _what(action: String) -> String:
	for a: Array in Keys.LIST:
		if a[0] == action:
			return a[1]
	return ""


func _sound() -> void:
	_slide("Everything", "All sound.", "master_db", -40, 6, 1, "dB")
	_slide("City", "Traffic, engines, sirens, trains and weather.", "city_db", -40, 6, 1, "dB")
	_slide("Music", "Soft music in the main menu. It stops when you start playing.", "music_db", -40, 6, 1, "dB")
	_slide("Alarms", "Horns, bells and voices of the fire alarm systems. Real ones are painful up close. These don't have to be.", "alarm_db", -40, 0, 1, "dB")
	_pick("Radio", "What you hear on your shoulder radio. It carries police, fire and city works.", "radio", ["Off", "My own channel", "Every channel"])
	_slide("Radio volume", "Dispatchers and crews on the air.", "radio_db", -40, 6, 1, "dB")
	_pick("Voices of other players", "For playing together. Hold %s to talk to people near you, or %s for the radio. The microphone is only on while you do." % [Keys.title("talk"), Keys.title("talk_radio")], "voice", ["Off", "On"])
	_slide("Their volume", "How loud other players are.", "voice_db", -20, 12, 1, "dB")
	_pick("Radio captions", "Shows what's said on the radio at the bottom of the screen.", "captions", ["Off", "On"])
	_tick("Whistle when directing", "As police, your stop and go signals come with a whistle. Without it, drivers obey your hands all the same.", "whistle")
	_tick("Mute in the background", "No sound while another window is in front.", "hush_behind")


func _comfort() -> void:
	_pick("Menu colors", "Match your computer, or pick your own. The display you see while you work stays dark, so it reads well at night.", "colours", ["Match computer", "Dark", "Light"])
	_slide("Text and menu size", "Makes all text and menus larger or smaller.", "ui_scale", 0.8, 1.6, 0.05, "%", false, true)
	_tick("Less flashing", "No lightning, and strobes and beacons glow instead of flashing. Turn this on if you're sensitive to flashing lights.", "reduce_flashing")
	_tick("Steadier view", "The view doesn't bob when you walk or shake when you hit something.", "steady_view")
	_tick("Hold the phone and tablet", "The phone, truck tablet and desk computer appear as real objects in your hands and on the desk. Turn this off to have their pages fill the screen, with larger text.", "held_devices")
	_slide("Message time", "How long messages stay on the screen, and radio captions after the voice.", "toast_time", 0.5, 4.0, 0.25, "x")
	_tick("Hopper camera in the corner", "While you pack in a garbage truck's cab, shows the hopper on the right of the screen. The low graphics preset leaves it out.", "hopper_cam")
	_tick("Small map in the corner", "Tells you where you are, and shows the way and your next turn when you have somewhere to go. {minimap} turns it on or off while you play.", "minimap")
	_tick("Larger small map", "Takes more of the corner, and shows more of the streets around you.", "minimap_large")
	_tick("Small map with north up", "Otherwise it turns with you, and what is ahead of you is at the top.", "minimap_north")
	_pick("Pointer", "The dot in the middle of the screen.", "dot", ["Small", "Large", "Cross"])


# ---------------------------------------------------------------- pieces

func _button(text: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	if act.is_valid():
		b.pressed.connect(act)
	return b


func _tell(name_: String, note: String) -> void:
	_name.text = name_
	_note.text = Keys.fill(note)


func _head(text: String) -> void:
	var l := UI.label(text, 22, UI.TEXT, true)
	l.custom_minimum_size.y = 46
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_list.add_child(l)


func _row(name_: String, note: String, c: Control, warn := false) -> void:
	var p := PanelContainer.new()
	var plain := UI.box(Color.TRANSPARENT, 6, 6)
	var lit := UI.box(Color(UI.ACCENT, 0.12), 6, 6)
	for sb: StyleBoxFlat in [plain, lit]:
		sb.content_margin_left = 12
		sb.content_margin_right = 8
	p.add_theme_stylebox_override("panel", plain)
	p.custom_minimum_size.y = 50
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(r)
	var l := UI.label(name_, 18)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	if warn:
		r.add_child(UI.icon_rect("warn", 22, UI.AMBER))
	if c is OptionButton or c is Button and not c is CheckButton:
		c.custom_minimum_size.x = 260
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(c)
	_list.add_child(p)
	var on := func() -> void:
		p.add_theme_stylebox_override("panel", lit)
		_tell(name_, note)
	var off := func() -> void: p.add_theme_stylebox_override("panel", plain)
	p.mouse_entered.connect(on)
	p.mouse_exited.connect(off)
	var hot: Control = c.get_child(0) if c is HBoxContainer else c
	hot.mouse_filter = Control.MOUSE_FILTER_PASS
	hot.focus_entered.connect(on)
	hot.focus_exited.connect(off)


func _pick(name_: String, note: String, key: String, list: Array, first := 0, then := Callable()) -> void:
	var o := OptionButton.new()
	for t: String in list:
		o.add_item(t)
	_shown.append(key)
	o.select(clampi(int(GameState.get(key)) - first, 0, list.size() - 1))
	o.item_selected.connect(func(i: int) -> void:
		GameState.set(key, i + first)
		GameState.save_settings()
		if then.is_valid():
			then.call())
	_row(name_, note, o)


## A line under a setting that says how it stands with it right now.
func _live(says: Callable) -> void:
	var l := UI.label(says.call(), 15, UI.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var t := Timer.new()
	t.autostart = true
	t.timeout.connect(func() -> void: l.text = says.call())
	l.add_child(t)
	_list.add_child(l)


## One of the settings a quality covers: changing it can make the quality another, or the player's own.
func _level(name_: String, note: String, key: String, list: Array) -> void:
	_pick(name_, note, key, list, 0, _own)


func _own() -> void:
	GameState.quality = Graphics.matches()
	GameState.save_settings()
	_presets.select(GameState.quality)


func _slide(name_: String, note: String, key: String, lo: float, hi: float, step: float, unit := "", part := false, late := false) -> void:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 14)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = GameState.get(key)
	if key not in _shown:
		_shown.append(key)
	s.custom_minimum_size = Vector2(250, 28)
	s.scrollable = false             # the wheel turns the page, and does not change what it happens to be over
	r.add_child(s)
	var l := UI.label("", 18, UI.MUTED)
	l.custom_minimum_size.x = 66
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	r.add_child(l)
	var say := func(x: float) -> void:
		l.text = {"%": "%d%%" % roundi(x * 100.0), "x": "%.2f x" % x, "dB": "Off" if x <= -39.0 else "%+d dB" % roundi(x)}.get(unit, "%d%s" % [roundi(x), unit])
	say.call(s.value)
	var put := func(x: float) -> void:
		GameState.set(key, int(x) if typeof(GameState.get(key)) == TYPE_INT else x)
		if part:
			_own()
		else:
			GameState.save_settings()
	s.value_changed.connect(func(x: float) -> void:
		say.call(x)
		# The size of the menu itself waits until the mouse lets go, or it would run from under it.
		if not late or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			put.call(x))
	if late:
		s.drag_ended.connect(func(_c: bool) -> void: put.call(s.value))
	_row(name_, note, r)


func _tick(name_: String, note: String, key: String) -> void:
	var c := CheckButton.new()
	_shown.append(key)
	c.button_pressed = bool(GameState.get(key))
	c.toggled.connect(func(on: bool) -> void:
		GameState.set(key, int(on) if typeof(GameState.get(key)) == TYPE_INT else on)
		GameState.save_settings())
	_row(name_, note, c)


## Exactly what the page shows, no more and no less.
func _reset() -> void:
	if page == "Graphics":
		Graphics.choose(1)
	else:
		for k in _shown:
			GameState.set(k, GameState.fresh[k].duplicate() if GameState.fresh[k] is Dictionary else GameState.fresh[k])
	GameState.save_settings()
	_again()


## The next key pressed is the new one.
func _input(e: InputEvent) -> void:
	if _wait == "" or not (e is InputEventKey and e.pressed and not e.echo):
		return
	get_viewport().set_input_as_handled()
	if e.physical_keycode != KEY_ESCAPE:
		GameState.binds[_wait] = int(e.physical_keycode)
		GameState.save_settings()
	_wait = ""
	_again()
