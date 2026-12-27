class_name Air
extends Node
## What is on the air: watches the city, tells the dispatcher what has really happened, and lets the player
## hear it on the radio they carry, with the words written out.

const CHANNELS := ["Police", "Fire", "City works"]
const COLOURS := {"Police": Color(0.45, 0.70, 1.0), "Fire": Color(1.0, 0.47, 0.40), "City works": Color(1.0, 0.78, 0.30)}
const NOTICED := [7.0, 16.0]        # seconds until somebody has telephoned about a crash

var game: Game
var desk := Dispatcher.new()
var radio := RadioSound.new()
var log := []                       # {t, talkgroup, who, text}, the newest first
var manned := false                 # a player sits at the console: nobody is sent by itself
## How well the radio gets through here, 0 to 1, by the radio system. Without one it always does.
var reach := Callable()
var _crash := {}                    # a crash event -> {id, wait, came, flash}
var _alarm := {}                    # place id -> number
var _areas := []                    # [feeder, number]
var _storm := false
var _calls := {}                    # the works calls that have been read out
var _run := 0
var _run_at := ""
var _passed := 0
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _box := PanelContainer.new()
var _who := Label.new()
var _away: Tween = null              # the words are going
var _measured := []                 # what the height was last worked out for
var _height := 0.0
var _text := Label.new()


func _ready() -> void:
	add_child(desk)
	add_child(radio)
	desk.setup(str(Maps.here().get("voice", GameState.map_id)), facts)
	radio.listen(desk)
	radio.heard.connect(_caption)
	radio.finished.connect(_fade)
	desk.said.connect(func(c: String, who: String, text: String) -> void:
		log.push_front({"t": game.signals.clock, "talkgroup": c, "who": who, "text": text})
		if log.size() > 40:
			log.pop_back())
	game.watch.sent.connect(func(p: Premises.Place) -> void:
		if manned:
			return
		var hot := p.fire.needs_help()
		_alarm[p.id] = desk.fire_alarm(p.d.address, p.d.name, "caller" if hot else _why(p), hot))
	game.watch.arrived.connect(func(p: Premises.Place, burning: bool) -> void:
		var id: int = _alarm.get(p.id, 0)
		desk.on_scene(id, "fire" if burning else "nothing")
		if burning:
			desk.update(id, "out")
		else:
			desk.update(id, "false"))
	for w: Node in [game.jobs, game.career]:
		if w.has_signal("changed"):
			w.connect("changed", _new_calls)
	game.jobs.finished.connect(func(r: Dictionary) -> void:
		if r.get("fixed", true) and not game.jobs.practice:
			desk.signal_done(r.site.d.name))
	var layer := CanvasLayer.new()
	layer.layer = 18
	add_child(layer)
	layer.add_child(_box)
	_box.add_theme_stylebox_override("panel", UI.box(Color(UI.DARK.BG, 0.82), 6, 10))
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.modulate.a = 0.0
	_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_box.position = Vector2(18, -76)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	_box.add_child(v)
	for l: Label in [_who, _text]:
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
	_who.add_theme_font_size_override("font_size", 15)
	_text.add_theme_font_size_override("font_size", 18)
	_text.add_theme_color_override("font_color", UI.DARK.TEXT)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size.x = 520


## How things are, for what is said in quiet times.
func facts() -> Dictionary:
	var f := {"hour": game.signals.clock / 3600.0, "raining": game.main.sky.weather in [SkyDome.RAIN, SkyDome.STORM], "dark": [], "flash": [], "train": "", "waiting": game.jobs.open.size() if game.crew == null else 0}
	if game.jobs.practice:
		f.erase("waiting")
	for s: SignalSite in game.signals.sites:
		if s.cab.mode == Cabinet.DARK:
			f.dark.append(s.d.name)
		elif s.awake and s.cab.mode == Cabinet.FLASH:
			f.flash.append(s.d.name)
	for x: Dictionary in game.main.railway.crossings:
		if x.on:
			f.train = x.street
	return f


## The channels this trade works on. The others are only scanned.
func own() -> String:
	return "City works" if game.crew == null else game.crew.channel


func _caption(c: String, who: String, text: String, quality: float) -> void:
	if GameState.captions == 0 or not game.started:
		return
	if quality < 0.7:
		# What does not come through is not written either.
		var words := text.split(" ")
		for i in words.size():
			if _rng.randf() > quality / 0.75:
				words[i] = "…"
		text = " ".join(words).replace("… …", "…").replace("… …", "…")
	_who.text = "%s   %s" % [c.to_upper(), who]
	_who.add_theme_color_override("font_color", COLOURS.get(c, UI.DARK.ACCENT))
	_text.text = text
	if _away:
		_away.kill()                  # or the last words would take these with them
		_away = null
	_box.reset_size()
	_box.modulate.a = 1.0


## The words stay a little after the voice, longer for whoever has messages stay longer.
func _fade() -> void:
	if _away:
		_away.kill()
	_away = create_tween()
	_away.tween_interval(1.2 * GameState.toast_time)
	_away.tween_property(_box, "modulate:a", 0.0, 0.8)


## The words stand with their lower left corner at a place in the view, and are no wider than that.
func stand(at: Vector2, wide: float) -> void:
	var view := _box.get_viewport_rect().size
	_box.offset_left = at.x
	_box.offset_bottom = at.y - view.y
	_box.offset_right = _box.offset_left
	_box.offset_top = _box.offset_bottom
	_text.custom_minimum_size.x = wide - 24.0


## How much room the words take when they are this wide, with the space over them. Measured only when either changed.
func tall(wide: float) -> float:
	if _box.modulate.a < 0.01:
		return 0.0
	var now := [_text.text, wide, UI.body_font()]
	if now != _measured:
		_measured = now
		var font := _text.get_theme_font("font")
		var size_ := _text.get_theme_font_size("font_size")
		var words := font.get_multiline_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, wide - 24.0, size_).y
		_height = _who.get_minimum_size().y + 28.0 + words * (1.0 + _text.get_theme_constant("line_spacing") / font.get_height(size_))
	return _height


func _why(p: Premises.Place) -> String:
	# The newest alarm in the panel's own list says what began it.
	for i in range(p.system.events.size() - 1, -1, -1):
		var e: String = p.system.events[i].to_lower()
		if "alarm" in e:
			for k: Array in [["smoke", "smoke"], ["duct", "smoke"], ["beam", "smoke"], ["heat", "heat"], ["pull", "pull"], ["flow", "flow"]]:
				if k[0] in e:
					return k[1]
	return ""


func _new_calls() -> void:
	if game.crew or game.jobs.practice:
		return
	var now := {}
	for j: Dictionary in game.jobs.open:
		var key := "%s %d" % [j.kind, j.site.id]
		now[key] = true
		if not _calls.has(key) and game.started and j.kind != "inspect" and _calls.size() > 0:
			desk.signal_call(j.kind, j.site.d.name, Maps.yours("Signal"))
	var a: Dictionary = game.jobs.active
	if not a.is_empty():
		now["%s %d" % [a.kind, a.site.id]] = true
	now[""] = true
	_calls = now


func _process(delta: float) -> void:
	radio.on = GameState.radio > 0 and game.started and game.ready_ and not GameState.automated
	radio.volume_db = GameState.radio_db
	radio.talkgroups = CHANNELS if GameState.radio == 2 else [own()]
	desk.chatter = game.started and not manned
	_box.visible = not game.windows.over_all() and not get_tree().paused
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	radio.quality = clampf(reach.call(game.player.global_position, own()), 0.0, 1.0) if reach.is_valid() else 1.0
	_crashes(0.25)
	_storms()
	_engine()
	for id: String in _alarm.keys():
		if game.watch.state(id) in ["known", ""]:
			desk.clear(_alarm[id])
			_alarm.erase(id)


func _crashes(dt: float) -> void:
	var now: Array = game.crashes.events
	for e: Dictionary in now:
		if not e.told:
			continue
		var key: int = e.nr
		if not _crash.has(key):
			_crash[key] = {"id": 0, "wait": 0.1 if e.has("now") else _rng.randf_range(NOTICED[0], NOTICED[1]), "e": e, "came": false, "flash": false, "fire": 0}
		var c: Dictionary = _crash[key]
		if c.wait > 0.0:
			c.wait -= dt
			if c.wait > 0.0 or manned:
				continue
			var middle: bool = e.wrecks.any(func(w: Node3D) -> bool: return is_instance_valid(w) and w.global_position.distance_to(e.site.at) < 14.0)
			if e.has("now"):
				_player_crash(c, middle)
				continue
			c.id = desk.crash(e.site.d.name, e.how, {"cars": e.wrecks.size(), "middle": middle, "wires": e.pole >= 0})
			if e.how == "train":
				c.fire = desk.engine_run(e.site.d.name, "train")
			elif e.pole >= 0:
				c.fire = desk.engine_run(e.site.d.name, "wires")
		if e.came > 0.0 and not c.came:
			c.came = true
			desk.on_scene(c.id, "" if e.how == "one" else "pole" if e.pole >= 0 else ("train" if e.how == "train" else ("many" if e.wrecks.size() > 2 else "two")))
			if e.flashed:
				desk.update(c.id, "put_flash")
			elif not e.closed.is_empty():
				desk.update(c.id, "lane")
	for key: int in _crash.keys():
		if _crash[key].e not in now:
			for id: int in [_crash[key].id, _crash[key].fire]:
				desk.clear(id, not _crash[key].came)
			_crash.erase(key)


## A player has crashed, and three units go at once. There is no recording of a crash with one vehicle in it, nor of an
## ambulance being sent, so those words are only written.
func _player_crash(c: Dictionary, middle: bool) -> void:
	var e: Dictionary = c.e
	var where: String = e.site.d.name
	if e.how == "one":
		_write("Police", "Unit 12, respond to a vehicle crash, %s." % where)
	else:
		c.id = desk.crash(where, e.how, {"cars": e.wrecks.size() + 1, "middle": middle, "wires": false})
	if e.units > 1:
		c.fire = desk.engine_run(where, "assist")
		if e.how != "one":
			_write("Fire", "Medic 3, respond to a crash and check the driver, %s." % where)


## Words on the air that nobody has recorded.
func _write(channel: String, text: String) -> void:
	log.push_front({"t": game.signals.clock, "talkgroup": channel, "who": "Dispatch", "text": text})
	if radio.on and channel in radio.talkgroups:
		_caption(channel, "Dispatch", text, 1.0)
		_fade()


func _storms() -> void:
	var a: Dictionary = game.storms.active
	if a.is_empty():
		if _storm:
			desk.storm_over()
			for q: Array in _areas:
				desk.clear(q[1], true)
			_areas.clear()
		_storm = false
		return
	if not _storm:
		_storm = true
		desk.storm()
	for f: Dictionary in a.areas:
		var known := _areas.filter(func(q: Array) -> bool: return is_same(q[0], f))
		if known.is_empty():
			_areas.append([f, desk.power_out(f.sites[0].d.name, f.sites.size()), false])
		elif f.on and not known[0][2]:
			known[0][2] = true
			desk.power_back(known[0][1])


## An engine passing by on a run of its own.
func _engine() -> void:
	var f := game.fire
	if f.engine == null or f._door != Vector3.INF:
		if _run > 0:
			desk.clear(_run, true)
			_run = 0
		return
	if _run == 0 and f.goal != null:
		_run = desk.engine_run(f.goal.d.name)
		_passed = 0
	while _passed < f.passed.size():
		var q: Array = f.passed[_passed]
		_passed += 1
		var s: SignalSite = q[0]
		if not q[1] and not s.evp.is_empty() and float(q[2]) < 4.0:
			desk.engine_held_up(_run, s.d.name, false)
			break
