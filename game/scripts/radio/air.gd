class_name Air
extends Node
## What is on the air: watches the city, tells the dispatcher what has really happened, and lets the player
## hear it on the radio they carry, with the words written out.

const CHANNELS := ["Police", "Fire", "City works"]
const COLOURS := {"Police": Color(0.45, 0.70, 1.0), "Fire": Color(1.0, 0.47, 0.40), "City works": Color(1.0, 0.78, 0.30), "Metro control": Color(0.45, 0.88, 0.70)}
## The trades whose finished work is told on the air.
const TRADES := ["signal", "storm", "power", "water", "road", "paving", "sanitation", "sweep", "snow", "parking", "tow", "radio", "cell", "zone", "bus", "metro", "engine", "medic", "fire", "police"]
const NOTICED := [7.0, 16.0]        # seconds until somebody has telephoned about a crash
const THERE := [50.0, 130.0]        # seconds an engine that only came past is still on its call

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
var _later := []                    # [the call of an engine that has gone by, seconds until it is done there]
var _hauled := {}                   # the crashes whose last car is on a tow truck, and said to be
var _numbers := {}                  # number of a call, the same for everybody -> its number on this desk
var _made := Dice.city.randi() % 1000000 * 1000
var _passed := 0
var _t := 0.0
var _rng := Dice.of("air")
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
	desk.runs = func(place: String) -> bool: return game.signals.sites.any(func(s: SignalSite) -> bool: return s.d.name == place and s.cab.mode == Cabinet.NORMAL)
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
		_alarm[p.id] = desk.fire_alarm(p.d.address, p.d.name, "caller" if hot else _why(p), hot, company(p)))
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
		if not game.jobs.practice:
			_job_done("signal", r.kind, r.site.d.name, r))
	game.storms.finished.connect(func(r: Dictionary) -> void:
		if not game.jobs.practice:
			_job_done("storm", "*", "", r))
	for c: Crew in game.crews.values():
		if c.id == "dispatch":
			continue                 # who sits at the desk hears of it from the crews
		c.finished.connect(func(r: Dictionary) -> void:
			if r.has("kind") and not c.practice:
				_job_done(c.id, r.kind, r.place.d.name if r.has("place") else str(r.get("spot", "")), r))
		c.changed.connect(_crew_calls.bind(c))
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
	if game.crew and not game.crew.practice:
		f.open = {game.crew.channel: game.crew.open.size() + int(not game.crew.active.is_empty())}
	for s: SignalSite in game.signals.sites:
		if game.seen and game.seen.posts.has(s.id):
			continue                     # an officer has been sent, so nobody else is asked to go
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


# ---------------------------------------------------------------- the same for everybody

## Something that happens in the streets that are run from here: it is said here, and to those whose streets they are too.
## `what` is "crash", "run", "medic" or "signal" for a new call, and "scene", "news" or "clear" for one of before. Gives
## the number of the call.
func tell(what: String, args := [], nr := 0) -> int:
	if nr == 0:
		_made += 1
		nr = _made
	_say(what, nr, args)
	if Party.on and Party.led == 0:
		for id: int in Party.followers:
			Party._tell(id, "air", [what, nr, args])
	elif Party.on and what == "done":
		Party._tell(Party.led, "air", [what, nr, args])     # who runs the streets tells it to the others
	return nr


## One who follows has finished a job. Nothing else of theirs is taken.
func told_by(from: int, d: Array) -> void:
	if d[0] != "done":
		return
	heard(d)
	for id: int in Party.followers:
		if id != from:
			Party._tell(id, "air", d)


# ---------------------------------------------------------------- the work of players

## The unit a player of a trade goes out as, or "" when it is not on the radio here.
func unit_of(trade: String) -> String:
	if desk.talk.firsts.has(trade):
		return desk.talk.firsts[trade]
	var kind: String = {"police": "Unit", "storm": "Signal"}.get(trade, Incidents.unit_of(trade))
	if Maps.YOURS.has(kind):
		return Maps.yours(kind)
	for u: String in Maps.units():
		if u.get_slice(" ", 0) == kind:
			return u
	return ""


## A player has closed a job: the desk says so, here and to the others in the company.
func _job_done(trade: String, kind: String, card: String, r: Dictionary) -> void:
	var unit := unit_of(trade)
	if unit != "" and not manned and game.started:
		tell("done", [trade, kind, RadioTalk.spot(trade, kind, card).left(110), unit, clampi(int(r.get("stars", 3)), 1, 5), bool(r.get("fixed", true))])


## The call that has come in for the player's crew is read out. An engine company is sent by the desk when it takes one.
func _crew_calls(c: Crew) -> void:
	if not c.mine() or not c.on() or c.channel != "City works" or manned:
		return
	var now := {c.id: true}
	for j: Dictionary in c.open + ([c.active] if not c.active.is_empty() else []):
		var card: String = c.spot(j).name
		var key := "%s %s" % [j.kind, card]
		now[key] = true
		# What was there when the day began is on the tablet.
		if _calls.has(c.id) and not _calls.has(key) and not is_same(j, c.active):
			var where := RadioTalk.spot(c.id, j.kind, card)
			if where != "":
				desk.work_call(unit_of(c.id), str(j.title), where)
	_calls = now


func _say(what: String, nr: int, args: Array) -> void:
	match what:
		"crash": _numbers[nr] = desk.crash(args[0], args[1], {"cars": args[2], "middle": args[3], "wires": args[4], "unit": args[5]})
		"run": _numbers[nr] = desk.engine_run(args[0], args[1], args[2])
		"signal": _numbers[nr] = desk.signal_watch(args[0], args[1], args[2], args[3])
		"medic": _numbers[nr] = desk.medic(args[0], args[1] if args.size() > 1 else "")
		"done": desk.job_done(args[0], args[1], args[2], args[3], args[4], args[5])
		"hauled": desk.hauled(args[0], args[1])
		"scene": desk.on_scene(_numbers.get(nr, 0), args[0])
		"news": desk.update(_numbers.get(nr, 0), args[0])
		"clear":
			desk.clear(_numbers.get(nr, 0), args[0])
			_numbers.erase(nr)


## What whoever runs the streets here says. A player at the console sends the units, and hears of calls from the callers.
func heard(d: Array) -> void:
	if not manned and _numbers.size() < 60:
		_say(d[0], d[1], d[2])


## Whether what somebody else says is one of these.
static func sane(d: Variant) -> bool:
	if not (d is Array and d.size() == 3 and d[0] is String and Fit.whole(d[1], 1, 1 << 40) and d[2] is Array):
		return false
	var a: Array = d[2]
	var like := func(kinds: Array) -> bool: return a.size() == kinds.size() and range(a.size()).all(func(i: int) -> bool: return typeof(a[i]) == kinds[i] and (not a[i] is String or a[i].length() < 120))
	match d[0]:
		"crash": return like.call([TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_BOOL, TYPE_BOOL, TYPE_STRING]) and a[1] in ["one", "angle", "rear", "pole", "train"]
		"run": return like.call([TYPE_STRING, TYPE_STRING, TYPE_STRING]) and a[1] in ["run", "assist", "wires", "train"]
		"signal": return like.call([TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_BOOL]) and a[1] in ["dark", "flash"]
		"medic": return like.call([TYPE_STRING]) or like.call([TYPE_STRING, TYPE_STRING])
		"done": return like.call([TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_BOOL]) and a[0] in TRADES and a[4] >= 1 and a[4] <= 5
		"hauled": return like.call([TYPE_STRING, TYPE_STRING])
		"scene": return like.call([TYPE_STRING]) and a[0] in ["", "one", "two", "many", "pole", "train", "hurt"]
		"news": return like.call([TYPE_STRING]) and a[0] in ["put_flash", "lane", "crew"]
		"clear": return like.call([TYPE_BOOL])
	return false


## Who goes to a building's alarm: the same for everybody who hears it.
func company(p: Premises.Place) -> String:
	var all: Array = desk.bank.phrases.get("lists", {}).get("company", [])
	return "" if all.is_empty() else all[absi(hash(p.d.address)) % all.size()]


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
	radio.talkgroups = desk.channels if GameState.radio == 2 else [own()]
	desk.ears = radio.talkgroups if radio.on else []
	desk.chatter = game.started and not manned
	_box.visible = not game.windows.over_all() and not get_tree().paused
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	radio.quality = clampf(reach.call(game.player.global_position, own()), 0.0, 1.0) if reach.is_valid() else 1.0
	_crashes(0.25)
	desk.mine = [unit_of(game.trade)]
	_storms()
	_engine()
	for q: Array in _later.duplicate():
		q[1] -= 0.25
		if q[1] <= 0.0:
			_later.erase(q)
			tell("clear", [false], q[0])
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
			_crash[key] = {"id": 0, "wait": 0.1 if e.has("now") else _rng.randf_range(NOTICED[0], NOTICED[1]), "e": e, "came": false, "medic": false, "ems": 0, "helped": false, "fire": 0}
		var c: Dictionary = _crash[key]
		if c.wait > 0.0:
			c.wait -= dt
			if c.wait > 0.0 or manned:
				continue
			var middle: bool = e.wrecks.any(func(w: Node3D) -> bool: return is_instance_valid(w) and w.global_position.distance_to(e.site.at) < 14.0)
			if e.has("now"):
				_player_crash(c, middle)
				continue
			c.id = tell("crash", [e.site.d.name, e.how, e.wrecks.size(), middle, e.pole >= 0, desk._free("Police")])
			# Only when one can be seen to come.
			if e.how == "train" or e.pole >= 0:
				var why := "train" if e.how == "train" else "wires"
				game.seen.engine_to(e, func() -> int:
					c.fire = tell("run", [e.site.d.name, why, desk._free("Fire", "Engine")])
					return c.fire)
		if e.came > 0.0 and not c.came:
			c.came = true
			tell("scene", ["one" if e.how == "one" else "pole" if e.pole >= 0 else ("train" if e.how == "train" else ("many" if e.wrecks.size() > 2 else "two"))], c.id)
			if e.flashed:
				tell("news", ["put_flash"], c.id)
			elif not e.closed.is_empty():
				tell("news", ["lane"], c.id)
		var ems: EmsRuns = game.medic.ems
		if not c.medic and ems.engine != null and ems._called.distance_to(game.crashes.middle(e)) < 60.0:
			c.medic = true
			c.ems = tell("medic", [e.site.d.name, desk._free("Fire", "Medic")])
		if c.ems != 0:
			var here: bool = ems.engine != null and ems._called.distance_to(game.crashes.middle(e)) < 60.0 and ems.at_door()
			if here and not c.helped:
				c.helped = true
				tell("scene", ["hurt"], c.ems)
			elif c.helped and not here:
				tell("clear", [false], c.ems)
				c.ems = 0
		_haul(e)
	for key: int in _crash.keys():
		if _crash[key].e not in now:
			var was: Dictionary = _crash[key]
			if was.id != 0:
				tell("clear", [not was.came], was.id)
			_haul(was.e)
			_hauled.erase(key)
			if was.ems != 0:
				tell("clear", [not was.helped], was.ems)
			if was.fire != 0 and was.e.has("now"):
				tell("clear", [not was.came], was.fire)
			_crash.erase(key)


## The tow truck that came by itself has the last car of a crash.
func _haul(e: Dictionary) -> void:
	var run: Dictionary = game.tow_service._runs.get(e.nr, {})
	if not _hauled.has(e.nr) and e.wrecks.is_empty() and run.get("done", false) and not run.cargo.is_empty():
		_hauled[e.nr] = true
		var unit := desk._free("City works", "Tow")
		if unit != "":
			tell("hauled", [e.site.d.name, unit])


## A player has crashed, and three units go at once.
func _player_crash(c: Dictionary, middle: bool) -> void:
	var e: Dictionary = c.e
	var where: String = e.site.d.name
	c.medic = true
	c.id = tell("crash", [where, e.how, e.wrecks.size() + 1, middle and e.how != "one", false, desk._free("Police")])
	if e.units > 1:
		c.fire = tell("run", [where, "assist", desk._free("Fire", "Engine")])
		c.ems = tell("medic", [where, desk._free("Fire", "Medic")])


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
			# The line crew goes to a place of it where nobody here looks for them.
			var far: SignalSite = f.sites[0]
			for s: SignalSite in f.sites:
				if game.main.traffic.foci.gap(s.at, game.main.traffic.focus) > game.main.traffic.foci.gap(far.at, game.main.traffic.focus):
					far = s
			_areas.append([f, desk.power_out(far.d.name, f.sites.size()), false])
		elif f.on and not known[0][2]:
			known[0][2] = true
			desk.power_back(known[0][1])


## An engine passing by on a run of its own.
func _engine() -> void:
	var f := game.fire
	if f.engine == null or f._door != Vector3.INF:
		if _run > 0:
			_later.append([_run, _rng.randf_range(THERE[0], THERE[1])])
			_run = 0
		return
	if _run == 0 and f.goal != null:
		_run = tell("run", [_beyond(f), "run", desk._free("Fire", "Engine")])
		_passed = 0
	while _passed < f.passed.size():
		var q: Array = f.passed[_passed]
		_passed += 1
		var s: SignalSite = q[0]
		if not q[1] and not s.evp.is_empty() and float(q[2]) < 4.0:
			desk.engine_held_up(_numbers.get(_run, 0), s.d.name, false)
			break


## Where an engine is going that only comes past: a signal farther along its way, too far off for anybody here to see
## that nothing happens there.
func _beyond(f: FireRuns) -> String:
	var t := f.traffic
	var best := f.goal
	var least := INF
	for s: SignalSite in game.signals.corners:
		var to := s.at - f.engine.pos
		var gap := t.foci.gap(s.at, t.focus)
		if gap > 450.0 and to.normalized().dot(f.engine.dir) > 0.6 and to.length() < least:
			least = to.length()
			best = s
	return best.d.name
