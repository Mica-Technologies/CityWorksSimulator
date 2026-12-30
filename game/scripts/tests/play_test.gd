extends Node
## Plays through calls the way a person would: aims the crosshair at things from where a person can
## stand, uses them, and takes pictures on the way. Run with --auto=<step list> (all when empty).

var game: Game
var fails := 0
var checks := 0
var p: Player
var between := Callable()           # asked before each step of a signal's walk-through


func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FAIL ", what)


func _ready() -> void:
	p = game.player
	get_window().size = Vector2i(1600, 900)
	_go.call_deferred()


func _go() -> void:
	var part: String = GameState.args.auto
	var watch := LaneWatch.on(game.main.traffic)
	if part == "menus":
		await _menus()
	elif part == "hour":
		await HourPlay.new(self).call_()
	elif part == "scroll":
		await ScrollPlay.new(self).call_()
	elif part == "lessons":
		await LessonsPlay.new(self).call_()
	elif part == "free-roam":
		await RoamPlay.new(self).call_()
	elif part == "cones":
		GameState.trade = "signal"
		await game.begin("practice")
		await ConesPlay.new(self).call_()
	elif part == "minimap":
		await MinimapPlay.new(self).call_()
	elif part == "title":
		await game.title()
		await pic("title")
		game.windows.show_("lessons")
		await frames(4)
		var back := game.windows.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Back")
		ok(back.size() == 1, "the lessons page opened from the title has a way back")
		if back.size() == 1:
			back[0].pressed.emit()
			await frames(4)
			ok(game.windows.open_ == "title" and game.windows.visible, "and it goes to the title")
		game.windows.show_("lessons")
		await key(KEY_ESCAPE)
		ok(game.windows.open_ == "title", "Escape does the same")
	elif part == "saving":
		await SavePlay.new(self).call_()
	elif part == "resume":
		await ResumePlay.new(self).call_()
	elif part == "together":
		await TogetherPlay.new(self).call_()
	elif part.begins_with("radio"):
		GameState.trade = "radio"
		await game.begin("practice")
		await RadioPlay.new(self).call(part)
	elif part.begins_with("cell"):
		GameState.trade = "cell"
		await game.begin("practice")
		await CellPlay.new(self).call_part(part)
	elif part.begins_with("look_"):
		GameState.trade = {"look_siren": "police", "look_flush": "engine", "look_crash": "signal", "look_slide": "signal"}.get(part, "fire")
		await game.begin("practice")
		await ResponderLooks.new(self).call(part)
	elif part.begins_with("alarm"):
		GameState.trade = "fire"
		await game.begin("practice")
		await AlarmTest.new(self).call(part)
	elif part.begins_with("dry"):
		await DryPlay.new(self).run(part)
	elif part.begins_with("power"):
		GameState.trade = "power"
		await game.begin("practice")
		await PowerTest.new(self).run(part)
	elif part.begins_with("trash"):
		GameState.trade = "sanitation"
		await game.begin("practice")
		await TrashPlay.new(self).call(part)
	elif part.begins_with("bus"):
		GameState.trade = "bus"
		await game.begin("practice")
		await BusPlay.new(self).call(part)
	elif part.begins_with("road"):
		GameState.trade = "road"
		await game.begin("practice")
		await RoadPlay.new(self).call(part)
	elif part.begins_with("tickets"):
		GameState.trade = "parking"
		await game.begin("practice")
		await ParkingPlay.new(self).call(part)
	elif part.begins_with("zone"):
		GameState.trade = "zone"
		await game.begin("practice")
		await ZonePlay.new(self).call(part)
	elif part.begins_with("tow"):
		GameState.trade = "tow"
		await game.begin("practice")
		await TowPlay.new(self).call(part)
	elif part.begins_with("police"):
		GameState.trade = "police"
		await game.begin("practice")
		await PolicePlay.new(self).call(part)
	elif part.begins_with("sweep"):
		GameState.trade = "sweep"
		await game.begin("practice")
		await SweepPlay.new(self).call(part)
	elif part.begins_with("plow"):
		GameState.trade = "snow"
		await game.begin("practice")
		await PlowPlay.new(self).call(part)
	elif part.begins_with("metro"):
		GameState.trade = "signal" if part == "metro_ride" else "metro"
		await game.begin("practice")
		await MetroPlay.new(self).call_(part)
	elif part in ["net_host", "net_join", "net_tow_host", "net_tow_join"]:
		await NetTest.new(self).call(part.trim_prefix("net_"))
	elif part.begins_with("engine"):
		GameState.trade = "engine"
		await game.begin("practice")
		await EnginePlay.new(self).call_(part)
	elif part == "needs":
		GameState.trade = GameState.args.get("trade", GameState.trade)
		await game.begin("practice")
		await NeedsPlay.new(self).call_()
	elif part == "fuel":
		GameState.trade = GameState.args.get("trade", GameState.trade)
		await game.begin("practice")
		await FuelPlay.new(self).call_()
	elif part.begins_with("paving"):
		GameState.trade = "paving"
		await game.begin("practice")
		await PavingTest.new(self).call_(part)
	elif part.begins_with("water"):
		GameState.trade = "water"
		await game.begin("practice")
		await WaterTest.new(self).call_(part)
	elif part == "hydrants":
		GameState.trade = "water"
		await game.begin("practice")
		await HydrantsPlay.new(self).call_()
	elif part.begins_with("medic"):
		GameState.trade = "medic"
		await game.begin("practice")
		await MedicPlay.new(self).call_(part)
	elif part == "dispatch":
		GameState.trade = "dispatch"
		await game.begin("practice")
		await DeviceTest.new(self).console()
	elif part == "dispatch_b":
		GameState.trade = "dispatch"
		await game.begin("practice")
		await DispatchPlay.new(self).trades()
	elif part == "air":
		await game.begin("practice")
		await DeviceTest.new(self).air()
	elif part == "devices":
		await game.begin("practice")
		await DeviceTest.new(self).call_()
	elif part == "perf":
		var perf := PerfTest.new(self)
		await perf.title()
		await game.begin("practice")
		await perf.call_()
	elif part == "ride":
		await game.begin("practice")
		await RidePlay.new(self).call_()
	elif part == "drive":
		await game.begin("practice")
		if DisplayServer.get_name() != "headless":
			await _drive()
		await DriveTest.new(self).call_()
	elif part == "fleet":
		await game.begin("practice")
		await FleetPlay.new(self).call_()
	elif part == "parking_look":
		await game.begin("practice")
		await ParkingLook.new(self).call_()
	elif part == "warden":
		await game.begin("practice")
		await WardenPlay.new(self).call_()
	elif part == "cabs":
		await game.begin("practice")
		await CabsPlay.new(self).call_()
	elif part == "shop":
		await ShopPlay.new(self).call_()
	elif part in ["walk_heads", "walk_buttons"]:
		await game.begin("practice")
		await WalkHeads.new(self).call(part)
	elif part == "marks":
		await MarksPlay.new(self).call_()
	elif part == "bases":
		await game.begin("practice")
		await BaseTest.new(self).call_()
	else:
		await game.begin("practice")
		await call("_" + part)
	if is_instance_valid(watch):
		ok(watch.bad.is_empty(), "nobody meets anybody in a shared lane: %d times %s" % [watch.bad.size(), watch.bad.slice(0, 6)])
	print("play %s: %d checks, %d failed, fps %d" % [part, checks, fails, Engine.get_frames_per_second()])
	get_tree().quit(1 if fails else 0)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


static func _contrast(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance() + 0.05
	var y := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(x, y) / minf(x, y)


## Every menu in the dark and in the light: it fits the screen, the keyboard has a place to start, and what it
## says can be read.
func _menus() -> void:
	var w := game.windows
	for c: Dictionary in [UI.DARK, UI.LIGHT]:
		for on: String in ["BG", "SURFACE", "RAISED"]:
			for k: String in ["TEXT", "MUTED", "ACCENT", "RED", "AMBER", "GREEN"]:
				ok(_contrast(c[k], c[on]) >= 4.5, "%s on %s: %.2f" % [k, on, _contrast(c[k], c[on])])
			ok(_contrast(c.BORDER, c[on]) >= 3.0, "the lines on %s" % on)
		ok(_contrast(c.ON_ACCENT, c.ACCENT) >= 4.5, "the main button's words")
	var show := func(name_: String) -> void:
		await frames(3)
		await pic(name_)
		var room := get_viewport().get_visible_rect().grow(1.0)
		ok(get_viewport().gui_get_focus_owner() != null, "%s: the keyboard has a place to start" % name_)
		for b: Control in w._root.find_children("*", "PanelContainer", true, false) + w._root.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not _scrolled(b):
				ok(room.encloses(b.get_global_rect()), "%s: %s is on the screen, %s" % [name_, b.get("text") if b is Button else b.name, b.get_global_rect()])
	for mode: String in ["dark", "light"]:
		GameState.colours = 1 if mode == "dark" else 2
		GameState.save_settings()
		if mode == "dark":
			await game.title()
		await show.call("m_%s_title" % mode)
		w._asked = "signal"
		w.show_("title")
		await show.call("m_%s_trade" % mode)
		w._asked = ""
		w._credits()
		await show.call("m_%s_credits" % mode)
		var last: Label = w._root.find_children("*", "Label", true, false).back()
		for i in 80:
			if get_viewport().gui_get_focus_owner() != last:
				await _go_down()
		await frames(4)
		ok(get_viewport().gui_get_focus_owner() == last and (last.get_parent().get_parent().get_parent() as Control).get_global_rect().grow(1.0).encloses(last.get_global_rect()), "the arrow keys go all the way down the credits")
		await show.call("m_%s_thanks" % mode)
		w._was = "title"
		for t: Array in SettingsPage.PAGES:
			SettingsPage.page = t[0]
			w.show_("settings")
			await show.call("m_%s_%s" % [mode, t[0].to_lower()])
		w.show_("title")
	# A key can be changed, works, and can be put back.
	GameState.binds = {"torch": KEY_K}
	GameState.save_settings()
	ok(Keys.of("torch") == KEY_K and Keys.title("torch") == "K", "a key is changed")
	GameState.binds = {}
	GameState.save_settings()
	ok(Keys.of("torch") == KEY_L, "and put back")
	w._was = "title"
	await game.begin("new")
	for mode: String in ["dark", "light"]:
		GameState.colours = 1 if mode == "dark" else 2
		GameState.save_settings()
		for t: String in ["Jobs", "Map", "Parts", "Timing", "Office", "Guide"]:
			w._tab = t
			w.show_("tablet")
			await show.call("m_%s_tab_%s" % [mode, t.to_lower()])
		w.show_("pause")
		await show.call("m_%s_pause" % mode)
		w.show_("bins")
		await show.call("m_%s_bins" % mode)
		game.jobs.take(game.jobs.open[0])
		w._tab = "Jobs"
		w.show_("tablet")
		await show.call("m_%s_call" % mode)
		w.show_("pause")
		await show.call("m_%s_pause2" % mode)
		w.close()
		game.jobs.give_up()
		game.jobs.fill(p.global_position)
	game.jobs.take(game.jobs.open[0])
	game.coach.turn(true)
	GameState.toast.emit("A message at the top of the screen.", "good")
	await frames(20)
	await pic("m_hud")
	# Larger words still fit.
	GameState.ui_scale = 1.4
	GameState.save_settings()
	for t: String in ["settings", "tablet", "pause"]:
		w.show_(t)
		await show.call("m_large_" + t)
	# The front page has the most on it: in both looks, in a small window, and at the largest size the settings
	# allow. Trades that are not there yet stand in for the ones to come.
	w._was = "title"
	var more: Array[Crew] = []
	for i in maxi(0, 18 - game.crews.size()):
		var c := Crew.new()
		c.id = "more_%d" % i
		c.title = "Another trade"
		c.group = Windows.GROUPS[i % Windows.GROUPS.size()]
		game.crews[c.id] = c
		more.append(c)
	for size: Array in [[1600, 900, 1.0], [1600, 900, 1.4], [1600, 900, 1.6], [1280, 720, 1.0], [1280, 720, 1.4]]:
		get_window().size = Vector2i(size[0], size[1])
		GameState.ui_scale = size[2]
		for mode: String in ["dark", "light"]:
			GameState.colours = 1 if mode == "dark" else 2
			GameState.save_settings()
			await frames(4)
			var name_ := "m_title_%d_%d_%s" % [size[1], roundi(size[2] * 100.0), mode]
			w._asked = ""
			w.show_("title")
			await show.call(name_)
			await _every_trade(w)
			await pic(name_ + "_end")
			w._asked = "fire"
			w.show_("title")
			await show.call(name_ + "_trade")
			w._asked = ""
	get_window().size = Vector2i(1600, 900)
	GameState.ui_scale = 1.0
	GameState.save_settings()
	for c in more:
		game.crews.erase(c.id)
		c.free()
	w.show_("title")


## Every trade on the front page can be brought into view with the keyboard, the whole card of it, and a
## gamepad gets from the first to the last and on to the foot.
func _every_trade(w: Windows) -> void:
	var opens := w._root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Open")
	ok(opens.size() == game.crews.size() + 1, "the front page has every trade: %d" % opens.size())
	for b: Button in opens:
		b.grab_focus()
		await frames(4)
		var card: Control = b.get_parent().get_parent()
		var of: String = (b.get_parent().find_children("*", "Label", true, false)[0] as Label).text
		ok(w._about.text.begins_with(of) and w._about.text.length() > of.length() + 3 or of == "Another trade", "what it is about is told: %s" % w._about.text)
		var c: Node = b
		while c and not c is ScrollContainer:
			c = c.get_parent()
		ok(c != null and (c as Control).get_global_rect().grow(1.0).encloses(card.get_global_rect()), "a trade comes into view: %s in %s" % [card.get_global_rect(), (c as Control).get_global_rect()])
	opens[0].grab_focus()
	await frames(4)
	var been := {}
	for i in 30:
		been[get_viewport().gui_get_focus_owner()] = true
		for down: bool in [true, false]:
			var e := InputEventJoypadButton.new()
			e.button_index = JOY_BUTTON_DPAD_DOWN
			e.pressed = down
			Input.parse_input_event(e)
			await frames(2)
	var at := get_viewport().gui_get_focus_owner() as Button
	ok(at != null and at.text in ["Settings", "Play together", "Credits", "Quit"], "a gamepad gets down to the foot: %s" % (at.text if at else "nowhere"))
	var grids := {}
	for b: Button in opens:
		if been.has(b):
			grids[b.get_parent().get_parent().get_parent()] = true
	ok(grids.size() == Windows.GROUPS.size(), "through every kind of trade: %d" % grids.size())
	opens[-1].grab_focus()
	await frames(4)


func _go_down() -> void:
	for on: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = "ui_down"
		e.pressed = on
		Input.parse_input_event(e)
		await frames(1)


func _scrolled(c: Node) -> bool:
	while c:
		if c is ScrollContainer:
			return true
		c = c.get_parent()
	return false


func pic(name_: String) -> void:
	if DisplayServer.get_name() == "headless":
		await frames(12)
		return      # nothing is drawn
	# A system may leave a window that is behind others undrawn, and then no drawing would ever be done to
	# wait for: ask for it.
	for i in 12:
		await get_tree().process_frame
		if not DisplayServer.window_can_draw():
			RenderingServer.force_draw()
	RenderingServer.force_draw()
	get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/p_%s.jpg" % name_, 0.9)


func fast(seconds: float) -> void:
	if not game.jobs.active.get("site") is SignalSite:
		await frames(int(seconds * 30.0))
		return
	for i in int(seconds * 10.0):
		game.signals.step()
		game.jobs._ok_t += 0.1 if game.jobs.active.get("site") and game.jobs.active.site.cab.healthy() else -999.0
		game.jobs._ok_t = maxf(0.0, game.jobs._ok_t)
		if i % 40 == 0:
			await get_tree().process_frame


## The same at a place that is no signal, for one of its own kinds.
func _sent_to(kind: String, want: String) -> Variant:
	if Roadside.of_kind(kind):
		var all := Roadside.fit_for(kind)
		if game.jobs.active.is_empty():
			game.jobs.take(game.jobs.make(kind, all[int(GameState.args.get("place", 1)) % all.size()]))
		var b: Variant = game.jobs.active.site
		await game.arrive(b, true)
		print(kind, " at ", b.d.name)
		return b
	return await call_out(kind, want)


func call_out(kind: String, want := "") -> SignalSite:
	for s in game.signals.sites if game.jobs.active.is_empty() else []:
		if Jobs.suits(kind, s) and (want == "" or s.d.cabinet.kind == want or want in ["span", "arm"] and (s.d.style == "span") == (want == "span") or want == "hybrid" and Hybrid.is_one(s.d)) and s.d.style != "post":
			game.jobs.take(game.jobs.make(kind, s))
			break
	var s: SignalSite = game.jobs.active.site
	await game.arrive(s, true)
	print(kind, " at ", s.d.name)
	return s


func cab(s: SignalSite) -> Cabinet3D:
	return game.signals.cabs[s.id]


## Stands in front of the cabinet, `out` metres from its door.
func stand(s: SignalSite, out := 1.0, side := 0.0) -> void:
	var c := cab(s)
	var f := -c.global_basis.z
	var at: Vector3 = c.global_position + f * (out + c._l.d / 2000.0) + c.global_basis.x * side
	at.y = game.main.world.ground(at, at.y, at.y + 1.5) + 0.03
	p.global_position = at
	p.velocity = Vector3.ZERO
	await frames(4)


func find(root: Node, text: String) -> Usable:
	for u: Node in root.find_children("*", "StaticBody3D", true, false):
		if u is Usable and u.is_inside_tree() and not u.is_queued_for_deletion() and text.to_lower() in Usable.say(u.label).to_lower():
			return u
	return null


## Points at something and checks that the crosshair really lands on it.
func look(u: Usable, what: String) -> bool:
	if u == null:
		ok(false, "there is no " + what)
		return false
	for low: bool in [false, true]:
		p.low = low
		await frames(22)
		var goal := u.global_position
		var d := goal - p.cam.global_position
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await frames(3)
		await get_tree().physics_frame
		p._find()
		if p.target == u:
			return true
	ok(false, "cannot point at %s: %s" % [what, Usable.say(p.target.label) if p.target else ("too far" if p.target_far else "nothing")])
	return false


func act(u: Usable, what: String) -> void:
	if await look(u, what):
		checks += 1
		p.use()
	await frames(3)


## Presses a spot on a part's face, in millimetres from its top left corner.
func press(u: Usable, x: float, y: float, what: String) -> void:
	var s: Vector3 = (u.get_child(0) as CollisionShape3D).shape.size
	var goal := u.to_global(Vector3(s.x / 2.0 - x / 1000.0, s.y / 2.0 - y / 1000.0, -s.z / 2.0))
	p.low = false
	await frames(25)
	var d := goal - p.cam.global_position
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await frames(3)
	await get_tree().physics_frame
	p._find()
	ok(p.target == u and Usable.say(u.hint) == what, "%s: %s" % [what, Usable.say(u.hint)])
	if p.target == u:
		p.use()
	await frames(3)


func hold(u: Usable, what: String) -> void:
	if await look(u, what):
		checks += 1
		u.second.call()
	await frames(3)


func open_up(s: SignalSite) -> void:
	await stand(s)
	Kit.tool = "keys"
	Kit.key = cab(s)._l.key
	await act(find(cab(s), "door"), "cabinet door")
	await frames(60)
	ok(cab(s).open, "the door opens")
	Kit.tool = "hands"


func shut(s: SignalSite) -> void:
	await stand(s, 1.25)
	cab(s).set_open(false, true)
	cab(s).locked = true


func finish(kind: String) -> void:
	await fast(60)
	for c: Array in game.jobs.checks():
		ok(c[1], "%s: %s" % [kind, c[0]])
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await pic(kind + "_report")
	var r := game.jobs.close(kind)
	r.kind = kind
	r.lesson = ""
	game.windows._result(r)
	await pic(kind + "_result")
	print(kind, " scored ", r.total, " ", r.notes)
	ok(r.total >= 95, "%s done well scores %d" % [kind, r.total])
	game.windows.close()


# ---------------------------------------------------------------- the walk-through

func _walk_0() -> void: await _walk(0)
func _walk_1() -> void: await _walk(1)
func _walk_2() -> void: await _walk(2)
func _walk_3() -> void: await _walk(3)
func _walk_4() -> void: await _walk(4)
func _walk_5() -> void: await _walk(5)


## Does what the walk-through says, and nothing else, for every kind of call and both controllers.
func _walk(n: int) -> void:
	var kinds := Jobs.KINDS.keys() + Jobs.ORDERS.keys()
	for i in kinds.size():
		if i % 6 != n or (GameState.args.has("only") and GameState.args.only != kinds[i]):
			continue
		for want: String in (["nema_p", "rack_332"] if i % 4 == 0 else (["nema_p"] if i % 4 != 2 else ["nema_m"])):
			if Jobs.suits(kinds[i], game.signals.sites.filter(func(q: SignalSite) -> bool: return q.d.cabinet.kind == want)[0]) or kinds[i] != "contactor":
				if not game.signals.sites.any(func(q: SignalSite) -> bool: return Jobs.suits(kinds[i], q) and q.d.cabinet.kind == want and q.d.style != "post"):
					want = ""
				await _follow(kinds[i], "nema_p" if kinds[i].begins_with("rail") else want)


## The same with the hardware of the Southwest: start it with --map=southwest_test. `west_look` takes the pictures.
func _west_0() -> void: await _west(0)
func _west_1() -> void: await _west(1)
func _west_2() -> void: await _west(2)


## A signal that is drawn before the street under it is there has its pull boxes and sensors in the pavement all the same.
func _west_boxes() -> void:
	var w: World = game.main.world
	var tried := 0
	var pucks := 0
	var medians := 0
	# Those with sensors first, while nothing near them has been drawn.
	var list := game.signals.sites.filter(func(s: SignalSite) -> bool: return s.sees == "puck")
	list.append_array(game.signals.sites.filter(func(s: SignalSite) -> bool: return s.sees != "puck"))
	for s: SignalSite in list:
		if game.signals.views.has(s.id) or w.near_square(w.key_at(s.at)) != null:
			continue
		p.global_position = s.at + Vector3(6, 1, 6)
		await frames(3)      # what is far from the player is put away again
		if game.signals.views.has(s.id) or w.near_square(w.key_at(s.at)) != null:
			continue
		var v := SiteView.new(s)
		game.signals.add_child(v)
		game.signals.views[s.id] = v
		await get_tree().create_timer(1.0).timeout
		while not w.settled():
			await frames(1)
		await get_tree().create_timer(1.5).timeout
		ok(game.signals.views.get(s.id) == v, "%s is still as it was drawn" % s.d.name)
		if game.signals.views.get(s.id) != v:
			continue
		var off: Array = []
		for pi: int in s.d.poles.size():
			var u: Usable = v.uses.get("handhole:%d" % pi)
			if u and s.d.poles[pi].kind == "mast":
				tried += 1
				var by: float = u.get_parent().global_position.y - w.ground(u.global_position, -1.0, s.d.poles[pi].p[1] + 1.5)
				if absf(by) > 0.02:
					off.append("%d by %.2f m" % [pi, by])
		for pi: int in s.d.poles.size():
			var q: Dictionary = s.d.poles[pi]
			if q.kind == "mast" and q.corner == null:
				medians += 1
				var up: float = w.ground(Vector3(q.p[0], q.p[1], q.p[2]), -1.0, q.p[1] + 1.5) - q.p[1]
				if absf(up) > 0.06:
					off.append("the foot of mast %d in the median by %.2f m" % [pi, -up])
		for i: int in v.puck_at:
			pucks += 1
			var det: Dictionary = s.ctl.detectors[i]
			var by: float = v.puck_at[i].y - v.det_point(det, 0.0, 0.5 if det.mode == "pulse" else 0.55).y
			if absf(by) > 0.02:
				off.append("sensor %d by %.2f m" % [i, by])
		ok(off.is_empty(), "what is in the pavement at %s is at its height: %s" % [s.d.name, off])
		ok(v.loose.is_empty(), "nothing at %s waits for its street any more" % s.d.name)
	ok(tried > 24 and pucks > 0 and medians > 0, "%d pull boxes, %d sensors and %d masts in a median looked at" % [tried, pucks, medians])


func _west(n: int) -> void:
	if n == 0 and not GameState.args.has("only"):
		await _west_boxes()
	ok(SignalGear.west(), "this map has the other set of equipment")
	var kinds := Jobs.kinds().keys()
	for i in kinds.size():
		if i % 3 != n or (GameState.args.has("only") and GameState.args.only != kinds[i]):
			continue
		if not game.signals.sites.any(func(q: SignalSite) -> bool: return Jobs.suits(kinds[i], q)):
			# In the place of the one it is made from, before anybody has been there.
			var made := MadeUp.site(kinds[i], game.signals.sites.filter(func(q: SignalSite) -> bool: return not game.signals.views.has(q.id)), game.signals.clock)
			ok(made != null, "a signal can be made up for " + kinds[i])
			if made == null:
				continue
			game.signals.sites[game.signals.sites.find_custom(func(q: SignalSite) -> bool: return q.id == made.id)] = made
			game.signals.by_node[int(made.d.node)] = made
			print("made up for ", kinds[i])
		await _follow(kinds[i], "rack_west")


## The few old signals of the Southwest, on one wire or on posts, and in every city those with a radar on the wire: from the bucket every head over the road can be pointed at, and calls of each
## sort can be done there by the walk-through.
func _walk_old() -> void:
	var list := game.signals.sites.filter(func(q: SignalSite) -> bool: return q.made_over() or q.d.style == "span" and q.sees == "radar")
	ok(list.size() >= 3, "%d old signals on this map" % list.size())
	var kinds := ["relamp", "head", "walk_head", "loop", "button_dead", "bbs", "yellow", "housings", "led", "det_card"]
	var did := {}
	for i in list.size():
		var s: SignalSite = list[i]
		await game.arrive(s, false)
		for hi in s.d.heads.size() if s.d.style == "span" else 0:
			var v: SiteView = game.signals.views[s.id]
			v.uses["head:%d" % hi].act.call()
			if p.perch.is_empty():
				game.truck.put(v.head_at[hi] * Vector3(1, 0, 1) + Vector3(0, s.at.y + 0.2, 0), Vector3(0, 0, 1))
				v.uses["head:%d" % hi].act.call()
			await get_tree().physics_frame
			await get_tree().physics_frame
			var eye := p.global_position + Vector3(0, Player.EYE, 0)
			p.target = null
			p.aim(eye, (v.point("head:%d" % hi) - eye).normalized())
			ok(p.target == v.uses["head:%d" % hi], "head %d of %s can be pointed at" % [hi, s.d.name])
			game.truck.lower()
		# Two each, and those nobody has done yet first.
		var here := kinds.filter(func(k: String) -> bool: return Jobs.KINDS.has(k) or Jobs.ORDERS.has(k)).filter(func(k: String) -> bool: return Jobs.suits(k, s))
		if s.sees == "radar":
			here = ["radar_dead", "radar_aim", "det_card"]
		here.sort_custom(func(a: String, b: String) -> bool: return did.get(a, 0) * 100 + kinds.find(a) < did.get(b, 0) * 100 + kinds.find(b))
		for kind: String in here.slice(0, 3 if s.sees == "radar" else 2):
			did[kind] = did.get(kind, 0) + 1
			game.jobs.take(game.jobs.make(kind, s))
			await _follow(kind, "")
	print("done at the old signals: ", did)


func _west_look() -> void:
	await WestLook.new(self).run()


## Every kind of call to a flasher over STOP signs or to a school beacon, by its walk-through, and the lessons about them.
func _walk_flasher() -> void:
	await _walk_places(FlasherJobs, ["flasher"], "fl_dead")


func _walk_school() -> void:
	await _walk_places(SchoolJobs, ["beacon_power", "beacon_clock"], "sz_unit")


func _walk_stop() -> void:
	await _walk_places(StopJobs, [], "st_lamp")


func _walk_crossing() -> void:
	await _walk_places(CrossingJobs, ["rapid"], "rb_half")


func _walk_places(sort: Variant, lessons: Array, one: String) -> void:
	if Roadside.of_sort(sort).is_empty():
		print("no such place on this map")
		return
	for kind: String in sort.KINDS:
		if Roadside.fit_for(kind).is_empty():
			print("nowhere on this map for ", kind)
			continue
		if not GameState.args.has("only") or GameState.args.only == kind:
			await _follow(kind, "")
			ok(Roadside.of_sort(sort).all(func(b: Variant) -> bool: return b.fine() and not b.state.has("door")), "%s: nothing is left wrong: %s" % [kind, sort.places().changed()])
	if not GameState.args.has("only"):
		for id: String in lessons:
			await game.lesson(id)
			ok(game.coach.lesson == id and sort.owns(game.jobs.active.get("site")), "the lesson %s is on" % id)
			await _follow(Coach.LESSONS[id][2], "")
		game.practise(one)
		var b: Variant = game.jobs.active.site
		ok(not b.fine(), "one to practice on is broken")
		game.jobs.give_up()
		ok(b.fine() and game.jobs.active.is_empty(), "giving up puts it right")


## Every kind of call to a hybrid beacon, by its walk-through, and the lesson about reading one.
func _walk_hybrid() -> void:
	if not game.signals.sites.any(func(s: SignalSite) -> bool: return Hybrid.is_one(s.d)):
		print("no hybrid beacon on this map")
		return
	for kind: String in HybridJobs.KINDS:
		if not GameState.args.has("only") or GameState.args.only == kind:
			await _follow(kind, "hybrid")
	if not GameState.args.has("only"):
		await game.lesson("hybrid")
		ok(game.coach.lesson == "hybrid" and Hybrid.is_one(game.jobs.active.site.d), "the lesson about it is on")
		await _follow("ped", "hybrid")
		# A lost feeder takes those near it as well, and its return brings them back.
		var s: SignalSite = game.signals.sites.filter(func(q: SignalSite) -> bool: return Hybrid.is_one(q.d))[0]
		seed(3)
		ok(game.storms.start(s.at), "a storm")
		for a: Dictionary in game.storms.active.areas:
			game.storms._restore(a)
		var out: Dictionary = game.storms._feeder(s.at, 0.0, 8, 900.0)
		ok(not out.is_empty() and s in out.rest and not s.cab.utility and not game.storms.active.sites.any(func(r: Dictionary) -> bool: return r.site == s), "it has no power, and isn't on the list")
		if s.cab.battery.is_empty():
			await fast(3)
			ok(s.cab.mode == Cabinet.DARK and s.aspect(s.approaches[0]) == "" and not s.may_walk(Hybrid.PEOPLE), "it is dark: drivers go on")
		game.storms._restore(out)
		ok(s.cab.utility, "it has power again")
		game.storms.clear()


## The railroad lesson, started as a player starts it. On the way ENTER is pressed on something else of the PREEMPT page: a test
## call for a fire engine that stays on, or the RAIL TEST before there is anything to test. It is asked for once afterwards.
func _walk_rail() -> void:
	if not game.signals.sites.any(func(q: SignalSite) -> bool: return Jobs.suits("rail_stuck", q)):
		print("no railroad crossing on this map")
		return
	for field: String in ["", "PH", "RAIL TEST"]:
		await game.lesson("preempt")
		ok(not game.jobs.active.is_empty() and game.jobs.active.kind == "rail_stuck" and game.jobs.practice, "the railroad lesson is on")
		var s: SignalSite = game.jobs.active.site
		var state := {"pressed": false, "asked": 0, "test": 0.0}
		between = func(step: String) -> bool:
			if field != "" and not state.pressed and step == "INPUT says TRAIN.":
				state.pressed = true
				var pan: FrontPanel = game.signals.cabs[s.id].panel
				pan.cursor = pan._f.find_custom(func(f: Dictionary) -> bool: return f.name.begins_with(field))
				pan.key("ENTER")
				ok(s.ctl.preempt > 0 if field == "PH" else s.ctl.rail_test > 0.0, "%s: the key starts it" % field)
			if s.ctl.rail_test > 0.0 and state.test <= 0.0 and game.jobs.mended(game.jobs.active):
				state.asked += 1
			state.test = s.ctl.rail_test
			return false
		await _follow("rail_stuck", "")
		between = Callable()
		ok(state.pressed or field == "", "%s was pressed on the way" % field)
		ok(state.asked == 1, "%s: one rail test after the repair is enough: %d" % [field, state.asked])
		s.ctl.preempt = 0
		s.ctl.rail_test = 0.0


## What somebody changed in the controller on the way is put back by the walk-through as well, before it lets the call go.
func _walk_left() -> void:
	var marked := [false]
	between = func(_step: String) -> bool:
		if not marked[0]:
			marked[0] = true
			var s: SignalSite = game.jobs.active.site
			s.ctl.prog.omit[4] = true
			s.ctl.prog.mode = "FREE"
			for d: Dictionary in s.ctl.detectors:
				if d.phase in [4, 8]:
					s.ctl.prog.recall[d.phase] = false
					d.failed = true
					break
			ok(Jobs.left_wrong(s).size() == 3, "three things are left wrong: %s" % [Jobs.left_wrong(s)])
		return false
	for want: String in ["nema_p", "rack_332"]:
		marked[0] = false
		await _follow("ls_open", want)
	between = Callable()


## A new head of the wrong color, and then a wire on the wrong light: the walk-through has both put right.
func _walk_swap() -> void:
	for kind: String in HeadSwap.KINDS:
		var did := {}
		between = func(step: String) -> bool:
			var s: SignalSite = game.jobs.active.site
			var h: int = game.jobs.active.info.hurt.head
			var st := game.coach.step
			if step.begins_with("Get the new head") and not did.has("paint"):
				did.paint = true
				var want: Dictionary = st.act[3].duplicate()
				want.body = "gray" if want.body != "gray" else "black"
				# Asked for at the bins, on the page that a head has there.
				game.windows.show_("bins")
				ok(game.windows._ask_head(st.act[2]) and game.windows.open_ == "head", "the truck asks what kind of head")
				game.windows._spec = want
				game.windows.show_("head")
				if GameState.args.has("pics"):
					await pic("ask_%s" % kind)
				for b: Button in game.windows.find_children("*", "Button", true, false):
					if b.text == "Take it" and not b.is_queued_for_deletion():
						b.pressed.emit()
						break
				game.windows.close()
				ok(Kit.in_hand() == st.act[2] and Kit.carried[Kit.chosen].spec == want, "%s: it comes as it was asked for: %s" % [kind, Kit.carried])
				# Up it goes, as if nobody had looked.
				HeadSwap.unwire(s, h)
				HeadSwap.lower(s, h)
				HeadSwap.hang(s, h, HeadSwap.clean(Kit.draw(st.act[2]).spec, want.type))
				GameState.remake.emit(s)
				return true
			if step.begins_with("Join the") and not did.has("wire"):
				did.wire = true
				HeadSwap.next_wire(s, h)
			if step.begins_with("Pick the") and not did.has("crossed"):
				did.crossed = true
				await _obey({"act": ["hold", st.act[1]]})
				return true
			if step.begins_with("Take the") and "wire off again" in step:
				did.off = true
			if step.begins_with("Unbolt"):
				did.down = true
			return false
		await _follow(kind, "")
		ok(did.has("off") and did.has("down") and did.has("crossed"), "%s: it was wrong twice, and put right: %s" % [kind, did])
	between = Callable()


## New arrows in lanes that nobody drives in: they are called for from the controller, and it goes back to how it was.
func _walk_quiet() -> void:
	var did := {}
	var was := []
	between = func(step: String) -> bool:
		var s: SignalSite = game.jobs.active.site
		for d: Dictionary in s.ctl.detectors if was.is_empty() else []:
			if int(d.phase) % 2:
				was.append([d, d.delay])
				d.delay = 1e6
		if "on MIN RECALL" in step:
			did.on = true
		if "off MIN RECALL" in step:
			did.off = true
		return false
	await _follow("relamp_all", "nema_p")
	between = Callable()
	for q: Array in was:
		q[0].delay = q[1]
	ok(did.has("on") and did.has("off"), "recall was needed, and came off again: %s" % did)
	# A lane whose loop was given up on in an earlier call keeps its recall.
	var deaf := [0]
	between = func(_step: String) -> bool:
		var s: SignalSite = game.jobs.active.site
		if deaf[0] == 0:
			for i: int in game.jobs.active.info.lamps:
				var ph := Coach._phase_of(s, i)
				for d: Dictionary in s.ctl.detectors:
					if deaf[0] == 0 and int(d.phase) == ph and not s.ctl.prog.recall[ph]:
						d.failed = true
						d.open_loop = true
						s.ctl.prog.recall[ph] = true
						deaf[0] = ph
		return false
	await _follow("relamp", "nema_p")
	between = Callable()
	ok(deaf[0] > 0, "there was a lane with a broken loop: %d" % deaf[0])


## Borders, with the first strips on a dirty plate: the walk-through has them taken off and put on again.
func _walk_borders() -> void:
	for style: String in ["span", "arm"]:
		var did := {}
		between = func(step: String) -> bool:
			if step.begins_with("Wipe") and not did.has("dirt"):
				did.dirt = true
				await _obey({"act": ["use", game.coach.step.act[1]]})
				return true
			if step.begins_with("Pull the strips off"):
				did.off = true
			if step.begins_with("Shine"):
				did.shone = int(did.get("shone", 0)) + 1
			return false
		# The report as a player files it, with its two pictures.
		await _follow("borders", style, style == "span")
		ok(did.has("off") and int(did.get("shone", 0)) > 1, "%s: done over, and seen on every approach: %s" % [style, did])
	between = Callable()


## A new set of heads from the list to the last approach, on wires and on arms, with a head of the wrong color once.
func _walk_housings() -> void:
	for style: String in ["span", "arm"] if not GameState.args.has("style") else [GameState.args.style]:
		var did := {}
		between = func(step: String) -> bool:
			if step.begins_with("Hang the new head beside") and not did.has("odd") and game.player.perch.is_empty() == game.coach.step.act[1].begins_with("view:ped"):
				did.odd = true
				Kit.carried[Kit.chosen].spec.body = "yellow"
			if step.begins_with("Take the wrong one"):
				did.off = true
			return false
		var s: SignalSite = null
		var most := 9
		var n := 0
		while n < most:
			# The first one that suits, and that stays the same one until all of it is new.
			await _follow("housings", style, n == 1)
			if s == null:
				s = game.signals.sites.filter(func(q: SignalSite) -> bool: return not q.renew.is_empty() and not Renewal.next(q).is_empty())[0]
				most = Renewal.groups(s).size() + 1
			n += 1
		ok(did.has("off") and Renewal.next(s).is_empty(), "%s: all of it new after %d visits, and the wrong one came down: %s" % [style, n, did])
	between = Callable()


## A dark light in a bicycle signal: found, fetched and changed from the walk, with no bucket.
func _walk_bike() -> void:
	for id: int in [117, 71]:
		var s: SignalSite = game.signals.sites[id]
		for k in 40:
			game.jobs.take(game.jobs.make("led", s))
			if SignalSite.is_bike(s.d.heads[s.lamps[s.dead_lamps()[0]].head]):
				break
			game.jobs.give_up()
		ok(not game.jobs.active.is_empty() and "bicycle" in game.jobs.active.text, "the call is about the bicycle signal")
		await _follow("led", "")


## Every way of seeing traffic: the device in the street, its card, and what the card shows, right and wrong.
func _detect() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	for kind: String in ["loop", "bullet", "thermal", "hybrid", "fisheye", "radar", "puck", "motion"]:
		if GameState.args.has("only") and GameState.args.only != kind:
			continue
		var list := game.signals.sites.filter(func(q: SignalSite) -> bool: return q.sees == kind)
		ok(list.size() >= 5, "%d signals see by %s" % [list.size(), kind])
		var s: SignalSite = list[list.size() / 2]
		await game.arrive(s, true)
		var v: SiteView = game.signals.views[s.id]
		await fast(30)
		if not s.sensors.is_empty():
			var q: Dictionary = s.sensors[0]
			ok(v.uses.has("sensor:0"), "%s can be pointed at" % q.name)
			cam.fov = 30.0
			cam.look_at_from_position(q.at + q.out * 3.0 + q.out.cross(Vector3.UP) * 2.0 + Vector3(0, 0.3, 0), q.at - Vector3(0, 0.3, 0))
			cam.make_current()
			await pic("dev_" + kind)
			p.cam.make_current()
		var bads: Array = {"bullet": ["", "dirty", "aim", "zones", "dead"], "radar": ["", "aim"]}.get(kind, [""])
		for bad: String in bads:
			if not s.sensors.is_empty():
				s.sensors[0].bad = bad
				s.sensors[0].shift = Vector2(5, 2.5) if bad == "zones" else Vector2.ZERO
			GameState.detector.emit(s, 1)
			for i in 200:
				game.main.traffic._step()
				if i % 3 < 2:
					game.signals.step()
			await frames(30)
			ok(game.windows.open_ == "detector", "the %s card shows its page" % kind)
			await pic("see_%s%s" % [kind, "_" + bad if bad != "" else ""])
			if bad == "zones":
				# Zones that are moved and not saved are where they were, and those that are saved are not.
				for keep: bool in [false, true]:
					if game.windows.open_ != "detector":
						GameState.detector.emit(s, 1)
						await frames(3)
					var was: Vector2 = s.sensors[0].shift
					var by := {}
					for b: Button in game.windows._hold.find_children("*", "Button", true, false):
						by[b.text] = b
					for k in 10:
						by.Farther.pressed.emit()
					if keep:
						by["Save zones"].pressed.emit()
					ok(s.sensors[0].shift != was, "the zones move on the picture")
					game.windows.close()
					await frames(2)
					ok((s.sensors[0].shift != was) == keep, "and are kept only when they are saved: %s, %s" % [was, s.sensors[0].shift])
			game.windows.close()
			await frames(2)
		if not s.sensors.is_empty():
			s.sensors[0].bad = ""
			s.sensors[0].shift = Vector2.ZERO
		await stand(s, 0.9)
		cab(s).set_open(true, true)
		await frames(10)
		var u: Usable = cab(s).uses.det1
		cam.fov = 45.0
		cam.look_at_from_position(u.global_position - cab(s).global_basis.z * 0.62 + Vector3(0.0, 0.12, 0.0), u.global_position - cab(s).global_basis.x * -0.12)
		cam.make_current()
		await pic("card_" + kind)


## The lessons page, and the start of every lesson, with pictures of the steps that matter.
func _lesson() -> void:
	await game.title()
	game.windows.show_("lessons")
	await pic("lessons")
	for id: String in Coach.LESSONS:
		await game.lesson(id)
		await frames(20)
		ok(game.coach.lesson == id and not game.coach.step.is_empty() and game.jobs.active.kind == Coach.LESSONS[id][2], "lesson %s starts" % id)
		if id == "cabinet":
			await pic("lesson_start")
			await key(KEY_G)
			await frames(12)
			ok(game.coach.step.id == "see", "G goes on to the next step")
			await key(KEY_H)
			await frames(12)
			ok(not game.coach.on and game.coach.step.is_empty() and not game.hud._coach.visible, "H puts the walk-through away")
			await key(KEY_H)
			await frames(12)
			ok(game.coach.on and game.coach.step.id == "see" and game.hud._coach.visible, "H brings it back where it was")
			for want: String in ["t_ls", "t_term", "mmu", "inside"]:
				await _until(want)
				await _see()
				await pic("lesson_" + want)
		elif id == "cvm":
			await _until("means")
			await pic("lesson_cvm")
			await _until("load")
			await _obey(game.coach.step)
			await frames(40)
			await pic("lesson_load")
		elif id == "bucket":
			await _until("pull")
			await _see()
			await pic("lesson_bucket")
			game.truck.lower()


## From the bucket every head on an arm can be pointed at where the ring is, turned either way.
func _heads() -> void:
	var list := game.signals.sites.filter(func(s: SignalSite) -> bool: return Jobs.suits("turned", s))
	for n in 8:
		var s: SignalSite = list[n * (list.size() - 1) / 7]
		await game.arrive(s, false)
		game.truck.cones = true
		for hi in s.d.heads.size():
			if s.d.heads[hi].mount != "arm":
				continue
			for turn: float in [-0.75, 0.75]:
				s.turned.clear()
				s.turned[hi] = turn
				GameState.remake.emit(s)
				await frames(3)
				var v: SiteView = game.signals.views[s.id]
				v.uses["head:%d" % hi].act.call()
				if p.perch.is_empty():
					game.truck.put(v.head_at[hi] * Vector3(1, 0, 1) + Vector3(0, s.at.y + 0.2, 0), Vector3(0, 0, 1))
					v.uses["head:%d" % hi].act.call()
				await get_tree().physics_frame
				await get_tree().physics_frame
				var eye := p.global_position + Vector3(0, Player.EYE, 0)
				p.target = null
				p.aim(eye, (v.point("head:%d" % hi) - eye).normalized())
				ok(p.target == v.uses["head:%d" % hi], "head %d (%s) of %s turned %.2f can be pointed at" % [hi, s.d.heads[hi].type, s.d.name, turn])
				game.truck.lower()
		s.turned.clear()
		GameState.remake.emit(s)


## Parked at signals all over the map, the truck stands on its wheels.
func _parking() -> void:
	var part := int(GameState.args.get("from", 0))
	var list := game.signals.sites
	for n in 24:
		var s: SignalSite = list[(n * 3 + part) * (list.size() - 1) / 71]
		await game.arrive(s, false)
		for later in 2:
			var t := game.truck
			var worst := 0.0
			var h := []
			for x: float in [-0.9, 0.9]:
				for z: float in [-2.2, 2.2]:
					var w := t.to_global(Vector3(x, 0, z))
					var g: float = game.main.world.ground(w, -99.0, w.y + 3.0)
					h.append(snappedf(w.y - g, 0.01))
					worst = maxf(worst, absf(w.y - g))
			var lean: float = rad_to_deg(t.global_basis.y.angle_to(Vector3.UP))
			ok(worst < 0.14 and lean < 11.0, "%d %s after %d: wheels off the ground by %s, leaning %.1f" % [s.id, s.d.name, later, h, lean])
			await frames(40)


## Nobody waits or walks inside a post, and a crosswalk signal shows each of its three states.
func _walkers() -> void:
	var list := game.signals.sites.filter(func(s: SignalSite) -> bool: return not s.d.crosswalks.is_empty() and not s.d.peds.is_empty())
	var shown := false
	for n in 8:
		var s: SignalSite = list[n * (list.size() - 1) / 7]
		await game.arrive(s, false)
		var seen := 0
		for i in 400:
			if seen >= 24:
				break
			for w in game.peds.list:
				w.node.queue_free()
			game.peds.list.clear()
			game.peds._more()
			if game.peds.list.is_empty() or game.peds.list[0].site != s:
				continue
			seen += 1
			var w: Pedestrians.Walker = game.peds.list[0]
			var gap := 9.0
			for q: Dictionary in s.d.poles:
				var at := Vector2(q.p[0], q.p[2])
				for k in w.pts.size() - 1:
					var leg := [w.pts[k], w.pts[k + 1]]
					var c := Geometry2D.get_closest_point_to_segment(at, Vector2(leg[0].x, leg[0].z), Vector2(leg[1].x, leg[1].z))
					gap = minf(gap, c.distance_to(at))
			ok(gap > 0.36, "%d %s: someone passes %.2f m from the middle of a pole" % [s.id, s.d.name, gap])
		if shown or s.d.peds.filter(func(q: Dictionary) -> bool: return s.ctl.prog.ped_use[int(q.phase)]).is_empty():
			continue
		shown = true
		var pj := 0
		while not s.ctl.prog.ped_use[int(s.d.peds[pj].phase)]:
			pj += 1
		var ph := int(s.d.peds[pj].phase)
		var v: SiteView = game.signals.views[s.id]
		var f := Vector3(s.d.peds[pj].face[0], 0, s.d.peds[pj].face[1])
		var mid := v.ped_at[pj]
		var eye := Camera3D.new()
		game.main.add_child(eye)
		eye.fov = 40.0
		eye.look_at_from_position(mid + f * 2.0 - Vector3(0, 0.5, 0), mid)
		eye.make_current()
		for want: Array in [[Controller.WALK, "walk", 0, 1], [Controller.CLEAR, "clear", 0, 0], [Controller.DONT_WALK, "hand", 1, 0]]:
			for i in 6000:
				if i % 50 == 0:
					s.ctl.ped_button[ph] = 1
				if s.ctl.ped[ph] == want[0]:
					break
				game.signals.step()
			for i in 15:
				game.signals.step()
				if want[1] == "clear" and s.lit(s.ped_lamps[pj][0]):
					break
			v.update()
			var hand := s.lit(s.ped_lamps[pj][0])
			var man := s.lit(s.ped_lamps[pj][1])
			ok(man == (want[1] == "walk") and hand == (want[1] != "walk"), "crosswalk %s: hand %s, walk %s" % [want[1], hand, man])
			ok((s.ctl.countdown(ph) >= 0) == (want[1] == "clear"), "crosswalk %s: countdown %d" % [want[1], s.ctl.countdown(ph)])
			RenderingServer.force_draw()
			get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/p_ped_%s.jpg" % want[1], 0.92)
		eye.look_at_from_position(mid + f * 16.0 - Vector3(0, 1.1, 0), mid - Vector3(0, 0.6, 0))
		await pic("ped_far")
		eye.queue_free()
		p.cam.make_current()


func _until(id: String) -> void:
	for i in 80:
		game.coach.refresh()
		if game.coach.step.is_empty() or game.coach.step.id == id:
			break
		await _obey(game.coach.step)
		await frames(2)
	ok(not game.coach.step.is_empty() and game.coach.step.id == id, "reaches step " + id)


## Faces what the step is about from where a person would stand.
func _see() -> void:
	if p.close_up:
		p.step_back()
	if game.coach.step.act[1].begins_with("cab:"):
		await stand(game.jobs.active.site, 0.9)
	await frames(40)
	var d: Vector3 = game.coach.where() - p.cam.global_position
	p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	await frames(6)


func _follow(kind: String, want: String, page := false) -> void:
	var c := game.coach
	Kit.reset()
	game.truck.set_cones(false)
	c.turn(true)
	var s: Variant
	if kind.begins_with("inspect"):
		s = await _to_inspect(kind.get_slice(":", 1), want)
		kind = "inspect"
	else:
		s = await _sent_to(kind, want)
	await frames(3)
	var was := ""
	var same := 0
	var n := 0
	var path := []
	while n < 260:
		n += 1
		c.refresh()
		if c.step.is_empty():
			ok(false, "%s: the walk-through has nothing to say after %s" % [kind, was])
			break
		var st := c.step
		var line: String = str(st.do) + str(st.act)
		same = same + 1 if line == was else 0
		if line != was and (path.is_empty() or path[-1] != st.do):
			path.append(st.do)
		was = line
		# Two seconds a turn. A street of a coordinated signal that just got its power back can wait into the second cycle.
		if same > {"wait": 130, "key": 20}.get(st.act[0], 6):
			ok(false, "%s: stuck at: %s %s" % [kind, st.do, st.act])
			if not s is SignalSite:
				print("      %s, points at %s, at %s" % [s.state, Usable.say(p.target.label) if p.target else "nothing", p.global_position])
				break
			print("      points at %s (%s), monitor %d %s, mode %d, close %s, at %s" % [Usable.say(p.target.label) if p.target else "nothing", Usable.say(p.target.hint) if p.target else "", s.cab.m_state, s.cab.fault, s.cab.mode, p.close_up != null, p.global_position - cab(s).global_position])
			for i: int in game.jobs.active.info.get("lamps", []):
				if not game.jobs.active.info.get("seen", {}).has(i):
					var l: Dictionary = s.lamps[i]
					print("      never lit: %s of %s, calls %s, walks called %s, green %s" % [l, s.d.heads[l.head].type if l.head >= 0 else "a walk signal with button %s" % s.d.peds[-1 - l.head].get("button", false), s.ctl.call, s.ctl.ped_call, s.ctl.phase])
			break
		if st.act[0] == "report":
			break
		if st.act.size() > 1:
			ok(c.where() != null, "%s: no place for %s" % [kind, st.act])
		if GameState.args.has("pics"):
			await pic("walk_%s_%02d" % [kind, n])
		if not between.is_valid() or not await between.call(str(st.do)):
			await _obey(st)
		await frames(2)
	if GameState.args.has("only"):
		print("\n".join(path))
	var done := game.jobs.ready_to_close()
	ok(done, "%s: the walk-through ends with the job ready: %s" % [kind, game.jobs.checks()])
	if done:
		if page:
			game.windows._cause = kind
			game.windows._file()
			await pic("report_%s" % kind)
			game.windows.close()
			await frames(3)
			return
		var r := game.jobs.close((kind if s is SignalSite else Roadside.of(s).truth(game.jobs.active)) if kind != "inspect" else (game.jobs.active.info.flaw if game.jobs.active.info.flaw != "" else "none"))
		ok(r.total >= 95, "%s by the walk-through scores %d %s" % [kind, r.total, r.notes])
		print("%s (%s): %d steps, %d points" % [kind, want, n, r.total])
	else:
		game.jobs.give_up()
	await frames(3)


## Where the walk-through wants to go next on an order for borders.
func _next_plate(j: Dictionary) -> int:
	var todo: Array = j.info.plates.filter(func(h: int) -> bool: return not Strips.done(j.site, h))
	return todo.filter(func(h: int) -> bool: return Strips.at(j.site, h) != Strips.TODO).front() if todo.any(func(h: int) -> bool: return Strips.at(j.site, h) != Strips.TODO) else todo[0]


## New mast arms from the survey to the last corner. Where the crew has dug too little, it is sent back.
func _walk_masts() -> void:
	var did := {}
	between = func(step: String) -> bool:
		if step.begins_with("Send the crew back"):
			did.deeper = true
		if step.begins_with("Have the crane"):
			did[step] = int(did.get(step, 0)) + 1
			ok(not game.jobs.active.site.crane.is_empty(), "the crane stands there: %s" % step)
			if GameState.args.has("pics") and step.begins_with("Have the crane hang"):
				var cam := Camera3D.new()
				game.main.add_child(cam)
				cam.current = true
				var mid: Vector3 = game.truck.global_position
				cam.look_at_from_position(mid + game.truck.global_basis.x * -13.0 + Vector3(0, 13, 0) + game.truck.global_basis.z * 16.0, mid)
				await pic("crane")
				cam.queue_free()
				game.player.cam.current = true
		return false
	await _follow("masts", "arm", true)
	var s: SignalSite = game.signals.sites.filter(func(q: SignalSite) -> bool: return not q.masts.is_empty())[0]
	var n := 1
	while n < 9 and MastWork.next(s) >= 0:
		await _follow("masts", "arm", n == 1)
		n += 1
	ok(did.has("deeper") and MastWork.next(s) < 0 and n == 2 + MastWork.masts(s).size() and did.size() == 5, "all of them new after %d visits: %s" % [n, did])
	ok(s.crane.is_empty() and s.raising.is_empty(), "and the crane has gone")
	between = Callable()


## Whether the crane finds room beside the bucket truck at every corner of some signals, with a way past them left for the cars.
func _walk_cranes() -> void:
	var list := game.signals.sites.filter(func(q: SignalSite) -> bool: return Jobs.suits("masts", q))
	var n := int(GameState.args.get("sites", 4))
	var ways := {}
	var tight := 0
	var corners := 0
	for k in mini(n, list.size()):
		var s: SignalSite = list[k * list.size() / n]
		s.masts = MastWork.blank()
		s.masts.stage = MastWork.POURED
		for pi: int in MastWork.masts(s):
			game.jobs.practice = true
			game.jobs.take(game.jobs.make("masts", s))
			await game.arrive(s, true)
			await frames(20)
			var foot := MastWork.place(s.d.poles[pi])
			var spot := await BucketSpot.find(game.truck, foot, foot, get_tree())
			ok(not spot.is_empty(), "%s, corner %d: there is a place for the truck" % [s.d.name, pi])
			if spot.is_empty():
				continue
			game.truck.put(spot[0], spot[1])
			await frames(20)
			game.truck.set_cones(true)
			var z := game.truck._cones as BucketZone
			corners += 1
			ok(not s.crane.is_empty(), "%s, corner %d: the crane has come" % [s.d.name, pi])
			var how := " ".join(z.how.keys())
			ways[how] = int(ways.get(how, 0)) + 1
			if z.how.has("tight"):
				tight += 1
				print("  tight at %s, corner %d: %s, alone it is \"%s\"" % [s.d.name, pi, how, spot[2]])
			game.truck.set_cones(false)
			ok(s.crane.is_empty(), "and it goes with the cones")
			MastWork.finish(s, pi, 0)
			game.jobs.active = {}
		MastWork.put_up(s, {})
	print("  %d corners, %d tight: %s" % [corners, tight, ways])
	ok(tight == 0 and corners > 0, "everywhere there is a way past them: %d of %d tight" % [tight, corners])


func _obey(st: Dictionary) -> void:
	if st.act[0] == "drive" and game.jobs.active.get("site") is Beacon:
		var b: Beacon = game.jobs.active.site
		var way: Vector3 = b.lamps[b.state.lamps.keys()[0] if b.state.has("lamps") else 0].way
		game.truck.put(b.at + Vector3(0, 0.2, 0) + way * -4.0, way)
		return
	var c := game.coach
	var verb: String = st.act[0]
	var id: String = st.act[1] if st.act.size() > 1 else ""
	if id.begins_with("sz:") and verb in ["go", "key"]:
		var e: Variant = SchoolJobs._end(game.jobs.active) if game.jobs.active.site is SchoolZones.Way else CrossingJobs.end_of(game.jobs.active)
		if verb == "go":
			await game.arrive(e, true)
		else:
			e.post.box.uses[id.trim_prefix("sz:")].act.call()
			# The test goes on for a while, and is seen.
			for i in 10:
				game.signals.step()
				game.main.school_zones.refresh()
				await frames(1)
		return
	if p.close_up and verb != "key" and not (verb == "read" and id == "cab:ctl"):
		p.step_back()
	Kit.tool = "meter" if verb in ["meter", "unhook"] else "hands"
	match verb:
		"read": c.go_on()
		# A call that was left and starts over begins at the shop.
		"go": await game.arrive(game.jobs.active.site, true)
		"key": game.signals.cabs[game.jobs.active.site.id].panel.key(id.get_slice("/", 1))
		"fetch":
			if st.act.size() > 2:
				ok(Kit.load_up(st.act[2], st.act[3] if st.act.size() > 3 else {}), "takes a %s" % st.act[2])
			else:
				Kit.put_back(0)
		"order" when game.jobs.active.kind == "masts":
			game.windows.show_("bins")
			game.windows.show_("arms")
			if GameState.args.has("pics"):
				await pic("order_arms")
			var feet := {}
			for pi: int in MastWork.masts(game.jobs.active.site):
				feet[pi] = MastWork.size(game.jobs.active.site.d.poles[pi])
			game.windows.send_arms(feet, "black")
		"order":
			game.windows.show_("bins")
			game.windows.show_("set")
			if GameState.args.has("pics"):
				await pic("order_set")
			game.windows.send_set(Renewal.needs(game.jobs.active.site), {"body": "black", "plate": "border"})
		"cones":
			game.truck.set_cones(not game.truck.cones)
			if game.truck.cones:
				for i in 900:
					game.main.traffic._step()
		"lower":
			if p.perch.has("lower"):
				p.perch.lower.call()
			else:
				game.truck.lower()
		"zones":
			var i: int = game.jobs.active.info.sensor
			GameState.detector.emit(game.jobs.active.site, int(id.trim_prefix("cab:det")))
			await frames(20)
			game.windows.close()
			game.jobs.active.site.sensors[i].shift = Vector2.ZERO
			ok(Sensors.save_zones(game.jobs.active.site, i), "the zones are on the lanes")
			GameState.deed.emit("zones_set", game.jobs.active.site, i)
		"wait":
			if game.coach.step.get("id", "") == "lit" and not between.is_valid():
				# Only the signals run on in here, not the cars, so nobody would come up on the side street for its green. Where a test
				# looks on it may be about just that.
				var ctl: Variant = game.jobs.active.site.ctl
				for a: Dictionary in game.jobs.active.site.approaches:
					for q: int in [int(a.phase), int(a.leftPhase)]:
						if q > 0 and not ctl._is_green(q):
							ctl.place_call(q)
			await fast(2)
		"drive":
			var j := game.jobs.active
			var v: SiteView = game.signals.views[j.site.id]
			var at: Vector3
			var h := Vector3(0, 0, 1)
			if j.info.has("corner"):
				var to: Vector3 = c.where() if c.step.id != "reach" or MastWork.at(j.site, j.info.corner) >= MastWork.HUNG else MastWork.place(j.site.d.poles[j.info.corner])
				if MastWork.at(j.site, j.info.corner) >= MastWork.HUNG:
					for hi: int in MastWork.heads(j.site, j.info.corner):
						if absf(HeadSwap.off(j.site, hi)) > 0.01:
							to = v.head_at[hi]
							break
				game.truck.set_cones(false)
				var spot := await BucketSpot.find(game.truck, to, to, get_tree())
				ok(not spot.is_empty(), "there is a place for the truck")
				if spot.is_empty():
					return
				at = spot[0]
				h = spot[1]
			elif j.info.has("sensor"):
				var q: Dictionary = j.site.sensors[j.info.sensor]
				h = -q.out
				at = q.at * Vector3(1, 0, 1) + h * -5.0
			elif j.kind == "puck_flat":
				var ap: Dictionary = j.site.approaches[j.site.ctl.detectors[j.info.det].approach]
				h = Vector3(ap.heading[0], 0, ap.heading[1])
				at = v.puck_at[j.info.det] * Vector3(1, 0, 1) + h * -7.0
			elif j.kind == "pole":
				# Beside it, and not in front of the cabinet, where the job goes on.
				var cab: Vector3 = game.signals.cabs[j.site.id].global_position
				var pole: Vector3 = v.poles[j.info.pole].global_position
				for d: Vector3 in [Vector3(4.5, 0, 4.5), Vector3(-4.5, 0, 4.5), Vector3(4.5, 0, -4.5), Vector3(-4.5, 0, -4.5)]:
					at = pole + d
					if at.distance_to(cab) > 6.0:
						break
			else:
				# An order has nothing that is dead before it begins: there it is the next bulb.
				var lamp: Array = j.site.dead_lamps() if j.kind not in Jobs.ORDERS or j.info.has("plates") or j.kind == "housings" or not j.site.dead_lamps().is_empty() else j.info.lamps.filter(func(i: int) -> bool: return not j.site.leds.has(i))
				var hi: int = v.evp_head(j.info.phase) if j.kind == "evp_stuck" else j.info.hurt.head if j.kind == "head" else _next_plate(j) if j.info.has("plates") else j.info.heads.filter(func(k: int) -> bool: return k >= 0 and Renewal.todo(j.site, k))[0] if j.kind == "housings" else (j.site.turned.keys()[0] if j.kind == "turned" else j.site.lamps[lamp[0]].head)
				var q: Array = j.site.d.heads[hi].h
				h = Vector3(q[0], 0, q[1])
				at = v.head_at[hi] * Vector3(1, 0, 1) + h * -5.0
			at.y = j.site.at.y + 0.2
			game.truck.put(at, h)
		"use", "look", "hold", "meter", "unhook":
			if id.begins_with("view:puck:"):
				await _road_clear(game.signals.views[game.jobs.active.site.id].puck_at[int(id.get_slice(":", 2))])
			var u := await _aim_at(id)
			if u == null:
				return
			match verb:
				"hold", "unhook":
					u.second.call()
					if id.begins_with("view:evp:"):
						# A hand is seconds over this. A controller that had given up on the old detector hears TEST only after
						# a moment with no call at all.
						await fast(1)
				"meter": await frames(3)
				_: p.use()
			if id in ["cab:door", "cab:police", "cab:bbs_door", "fl:door", "sz:door"]:
				# A door takes its time to swing, however many frames that is.
				var swing := get_tree().create_timer(1.0)
				await frames(60)
				if swing.time_left > 0.0:
					await swing.timeout
			if game.windows.open_ == "detector":
				await frames(20)
				game.windows.close()


## Waits until no car stands over a place in the road, as anybody would: those who were at the light when the cones went
## out leave with the next green. One that is there for good is a fault.
func _road_clear(at: Vector3) -> void:
	for i in 240:
		# Asked of the traffic: a car is solid only near the player, who may still be at the cabinet.
		if not game.main.traffic.cars.any(func(c: Traffic.Car) -> bool: return Vector2(c.pos.x - at.x, c.pos.z - at.z).length() < c.length / 2.0 + 1.0):
			if i > 0:
				print("  waited %d s for the car over the sensor" % i)
			return
		# A second: ten steps of the signals, fifteen of the traffic.
		for k in 5:
			for q in 2:
				game.signals.step()
			for q in 3:
				game.main.traffic._step()
		await frames(1)
	ok(false, "the car over %s leaves within a few minutes" % at)


## Stands somewhere a person could, and points at the place the ring is round.
func _aim_at(id: String) -> Usable:
	var c := game.coach
	var s: Variant = game.jobs.active.site
	var in_cab := id.begins_with("cab:")
	var key := id.trim_prefix("fl:").trim_prefix("sz:").trim_prefix("st:").trim_prefix("cab:").trim_prefix("view:").get_slice("/", 0)
	var box: Cabinet3D = game.signals.cabs.get(s.id)
	var post: SolarPost = SchoolJobs._end(game.jobs.active).post if s is SchoolZones.Way else CrossingJobs.end_of(game.jobs.active).post if s is CrossingEnds.End else s.post if s is StopLights.Light else null
	var u: Usable = post.box.uses.get(key) if post else game.main.beacons.views[s.id].uses.get(key) if s is Beacon else (box.uses if in_cab else game.signals.views[s.id].uses).get(key)
	if u == null:
		ok(false, "nothing called " + id)
		return null
	var at: Vector3 = c.where()
	var stands: Array = []
	if in_cab:
		for q: Array in [[0.72, 0.0], [0.72, -0.35], [0.72, 0.35], [1.0, 0.9], [0.95, -0.9], [1.3, -1.4], [1.7, -0.9], [0.9, 1.4], [1.7, 0.9], [-1.9, 0.0], [0.1, 1.2], [0.1, -1.2]]:
			stands.append(box.global_position - box.global_basis.z * (q[0] + box._l.d / 2000.0) + box.global_basis.x * q[1])
	elif p.perch.is_empty():
		if post:
			for q: Array in [[1.3, 0.0], [1.1, 0.4], [1.1, -0.4], [1.0, 0.0], [1.6, 0.5], [1.6, -0.5]]:
				stands.append(post.global_transform * SolarKit.facing(post.spec) * Vector3(q[1], 0, q[0]))
		if s is Beacon and not key.begins_with("head"):
			var foot: Transform3D = game.main.beacons.views[s.id]._box_at()
			for q: Array in [[1.1, 0.0], [1.0, 0.5], [1.0, -0.5], [1.4, 0.8], [1.4, -0.8], [0.9, 1.0], [0.9, -1.0]]:
				stands.append(foot * Vector3(q[1], 0, -q[0]))
		for r: float in ([6.0, 9.0, 13.0] if key.begins_with("head") else [1.1, 1.8, 2.6]):
			for i in 12:
				stands.append(at + Vector3(cos(i * TAU / 12.0) * r, 0, sin(i * TAU / 12.0) * r))
	else:
		stands.append(p.global_position)
	for q: Vector3 in stands:
		if p.perch.is_empty():
			q.y = game.main.world.ground(q, s.at.y, s.at.y + 3.0) + 0.03
			p.global_position = q
			p.velocity = Vector3.ZERO
		for low: bool in [false, true]:
			p.low = low
			p._eye = 0.95 if low else Player.EYE
			p._blend = 1.0
			var eye := p.global_position + Vector3(0, p._eye, 0)
			p.target = null
			p.aim(eye, (at - eye).normalized())
			if p.target != u:
				continue
			# Feet on the ground first. The body moves 60 times a second and frames may come faster, and an eye that
			# still sinks misses a small button.
			for i in 8:
				await get_tree().physics_frame
			await frames(2)
			# Set down first: from three centimetres up, a small button slips from under the crosshair.
			for i in 30 if p.perch.is_empty() else 0:
				await get_tree().physics_frame
				if i > 1 and p.is_on_floor():
					break
			await frames(1)
			var d := at - p.cam.global_position
			p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
			await frames(2)
			p._find()
			if p.target == u:
				return u
	# What is in the way, from where one would stand first.
	var from: Vector3 = stands[0] + Vector3(0, Player.EYE, 0)
	var ray := PhysicsRayQueryParameters3D.create(from, at + (at - from).normalized() * 0.3, 3 | Usable.LAYER, [p.get_rid()])
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	var what: Variant = null if hit.is_empty() else (hit.collider.name + " " + (Usable.say(hit.collider.label) if hit.collider is Usable else "") + " of " + str(hit.collider.get_parent().name))
	print("could not point at %s this time: %s, %.1f m from it, which is at %s in the cabinet" % [id, what, hit.position.distance_to(at) if hit else 0.0, box.to_local(at) if box else at])
	return null


## Every point the meter can be held to is under the crosshair from somewhere in front of the open cabinet, and says
## there what the cabinet says it is. One cabinet of each kind.
func _probes() -> void:
	var done := {}
	for s in game.signals.corners:
		if done.has(s.d.cabinet.kind):
			continue
		done[s.d.cabinet.kind] = true
		await game.arrive(s, true)
		var box := cab(s)
		box.set_open(true, true)
		await frames(40)
		Kit.tool = "meter"
		var want := {"cab:cvm": "cvm", "cab:tp24": "24v"}
		for ch in range(1, 17):
			for c in 3:
				want["cab:ls%d/in/%d" % [ch, c]] = "in:%d:%d" % [ch, c]
		for ph: int in Controller.PEDS:
			want["cab:walks/%d" % ph] = "walk:%d" % ph
		var missed := []
		for id: String in want:
			var at: Vector3 = box.point(id.trim_prefix("cab:"))
			var hit := false
			for out: float in [0.5, 0.72, 0.95]:
				for side: float in [0.0, -0.3, 0.3]:
					for low: bool in [false, true]:
						if hit:
							continue
						var q: Vector3 = box.global_position - box.global_basis.z * (out + box._l.d / 2000.0) + box.global_basis.x * side
						q.y = game.main.world.ground(q, s.at.y, s.at.y + 3.0)
						p.global_position = q
						var eye: Vector3 = q + Vector3(0, 0.95 if low else Player.EYE, 0)
						p.target = null
						p.reading = ""
						p.aim(eye, (at - eye).normalized())
						hit = p.target != null and (p.target.info.get("probe", p.target.info.get("point", func() -> String: return "")) as Callable).call() == want[id] and p.reading.ends_with("V DC")
			if not hit:
				missed.append(id)
		ok(missed.is_empty(), "%s: the meter reaches %d points; not %s" % [s.d.cabinet.kind, want.size(), missed])
		box.set_open(false, true)
	ok(done.size() == 3, "one cabinet of each kind: %s" % [done.keys()])


func _board() -> void:
	await pic("arrive")
	for t: String in ["Jobs", "Map", "Parts", "Office", "Guide"]:
		game.windows._tab = t
		game.windows.show_("tablet")
		await pic("tab_" + t.left(3).to_lower())
	game.windows.show_("bins")
	await pic("bins")
	game.windows.show_("pause")
	await pic("pause")
	game.windows._was = "pause"
	game.windows.show_("settings")
	await pic("settings")
	game.windows.close()
	var s := game.signals.nearest(p.global_position)
	for t: String in ["Signal plan", "Timing sheet"]:
		game.windows._paper_tab = t
		GameState.paper.emit(s)
		await pic("paper_" + t.right(4))
	game.windows.close()


func _ls() -> void:
	var s := await call_out("ls_open")
	await pic("ls_street")
	game.truck.set_cones(true)
	await open_up(s)
	await pic("ls_open")
	var c := cab(s)
	await act(find(c, "monitor"), "monitor")
	await frames(40)
	await pic("ls_monitor")
	p.step_back()
	await frames(40)
	var ph: int = game.jobs.active.info.phase
	var u := find(c, "load switch %d" % ph)
	await hold(u, "load switch")
	ok(not s.cab.ls[ph].in, "the load switch comes out")
	Kit.load_up("load_switch")
	await hold(find(c, "load switch %d" % ph), "empty socket")
	ok(s.cab.ls[ph].in and s.cab.ls[ph].bad.is_empty(), "the new one goes in")
	await press(find(c, "malfunction"), 24, 118, "Press RESET")
	await fast(20)
	await pic("ls_fixed")
	Kit.tool = "meter"
	await look(find(c, "field"), "field terminal")
	await frames(3)
	print("meter: ", p.reading)
	await pic("ls_meter")
	Kit.tool = "hands"
	await shut(s)
	game.truck.set_cones(false)
	await finish("ls_open")


## Everything in each kind of cabinet can be pointed at.
func _reach() -> void:
	for kind: String in ["nema_p", "nema_m", "rack_332"]:
		var s := await call_out("card", kind)
		await stand(s, 1.0)
		cab(s).police_locked = false
		cab(s)._try_police()
		await frames(40)
		await pic("cab_" + kind)
		var seen := {}
		var police := cab(s)._police.get_parent().find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n is Usable and ("Police switch" in Usable.say(n.label) or "Hand button" in Usable.say(n.label)))
		ok(police.size() == 4, "%s: the police panel has its switches" % kind)
		await _reach_all(s, kind, police, seen)
		await _levers(s, kind, "police:")
		cab(s)._try_police()
		cab(s).set_open(true, true)
		await frames(30)
		await pic("open_" + kind)
		await _levers(s, kind, "sw:")
		await _levers(s, kind, "breaker:")
		await _reach_all(s, kind, cab(s).find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n is Usable and n not in police), seen)
		print(kind, ": ", seen.size(), " things: ", ", ".join(seen.keys()).left(900))
		# Shut and opened again and again: what was inside is gone each time, and nothing may still use it.
		for i in 4:
			cab(s).set_open(false)
			await get_tree().create_timer(1.3).timeout
			ok(cab(s)._in == null or cab(s).open, "%s: shut, the inside is put away" % kind)
			cab(s).set_open(true, true)
			await frames(8)
		ok(cab(s)._toggles.size() == 10, "%s: ten levers after all that, not %d" % [kind, cab(s)._toggles.size()])
		cab(s).set_open(false, true)
		game.jobs.give_up()


## Every lever leans toward the word for the setting it is on, in both of its settings.
func _levers(s: SignalSite, kind: String, which: String) -> void:
	var c := cab(s)
	var words: Array[Node] = c.find_children("*", "Label3D", true, false)
	var eye := Camera3D.new()
	game.main.add_child(eye)
	for id: String in c.uses:
		if not id.begins_with(which):
			continue
		var u: Usable = c.uses[id]
		var lever: Node3D = null
		for t: Array in c._toggles:
			if is_instance_valid(t[0]) and (lever == null or t[0].global_position.distance_to(u.global_position) < lever.global_position.distance_to(u.global_position)):
				lever = t[0]
		for turn in 2:
			u.act.call()
			await frames(30)
			var tip := lever.to_global(Vector3(0, 0, -0.021))
			var best := ""
			var near := 9.0
			for w: Label3D in words:
				if is_instance_valid(w) and w.text != "" and absf(w.global_position.y - tip.y) < 0.012 and w.global_position.distance_to(tip) < near:
					near = w.global_position.distance_to(tip)
					best = w.text
			var on := Usable.say(u.label).replace(":", "").get_slice(" ", Usable.say(u.label).get_slice_count(" ") - 1).to_upper()
			ok(best == on, "%s: %s and its lever points at %s" % [kind, Usable.say(u.label), best])
		if id in ["police:FLASH", "sw:STOP TIME", "breaker:signal"]:
			var out := (lever.global_basis * Vector3(0, 0, -1)).rotated(Vector3.UP, -lever.rotation.y)
			eye.look_at_from_position(u.global_position + out * 0.30 + Vector3(0, 0.03, 0), u.global_position)
			eye.fov = 50.0
			eye.near = 0.02
			eye.make_current()
			await pic("levers_%s_%s" % [which.trim_suffix(":"), kind])
			p.cam.make_current()
	eye.queue_free()


func _reach_all(s: SignalSite, kind: String, list: Array, seen: Dictionary) -> void:
	var c := cab(s)
	for n: Usable in list:
		var hit := false
		for at: Array in [[0.72, 0.0], [0.72, -0.35], [0.72, 0.35], [1.0, 0.9], [0.95, -0.9], [1.3, -1.4], [1.7, -0.9], [0.9, 1.4], [1.7, 0.9], [-1.9, 0.0], [0.1, 1.2], [0.1, -1.2]]:
			p.global_position = c.global_position - c.global_basis.z * (at[0] + c._l.d / 2000.0) + c.global_basis.x * at[1]
			for eye: float in [1.68, 0.95]:
				var from: Vector3 = p.global_position + Vector3(0, eye - 0.1, 0)
				p.target = null
				p.aim(from, (n.global_position - from).normalized())
				hit = hit or p.target == n
			if hit:
				break
		ok(hit, "%s: %s in reach" % [kind, Usable.say(n.label)])
		seen[Usable.say(n.label).get_slice(",", 0)] = true


func _led() -> void:
	var s := await call_out("led")
	var i: int = s.dead_lamps()[0]
	var hi: int = s.lamps[i].head
	var v: SiteView = game.signals.views[s.id]
	game.truck.set_cones(true)
	await pic("led_cones")
	# Bring the truck under the head.
	if not game.truck.can_reach(v.head_at[hi]):
		game.truck.set_cones(false)
		var h: Array = s.d.heads[hi].h
		game.truck.put(v.head_at[hi] * Vector3(1, 0, 1) + Vector3(h[0], 0, h[1]) * -5.0 + Vector3(0, s.at.y + 0.2, 0), Vector3(h[0], 0, h[1]))
		await frames(3)
		game.truck.set_cones(true)
	ok(game.truck.can_reach(v.head_at[hi]), "the truck reaches the head")
	var q: Array = s.d.heads[hi].h
	game.truck.raise(v.head_at[hi], -Vector3(q[0], 0, q[1]), s)
	await frames(30)
	await pic("led_bucket")
	var part := s.part_of(i)
	Kit.load_up(part)
	var m: Usable = null
	for u: Node in v.find_children("*", "StaticBody3D", true, false):
		if u is Usable and u.part == part and u.fallback and u.global_position.distance_to(v.head_at[hi]) < 1.0:
			var was: String = s.lamps[i].bad
			s.lamps[i].bad = "dim"
			var mine := "dim" in Usable.say(u.label)
			s.lamps[i].bad = was
			if mine:
				m = u
	await hold(m, "dead module")
	ok(s.lamps[i].bad == "out", "the module comes out")
	await hold(m, "empty housing")
	ok(s.lamps[i].bad == "", "the new module lights")
	await pic("led_done")
	game.truck.lower()
	game.truck.set_cones(false)
	await finish("led")


func _pole() -> void:
	var s := await call_out("pole")
	var pi: int = game.jobs.active.info.pole
	await frames(5)
	var v: SiteView = game.signals.views[s.id]
	var at := v.poles[pi].global_position
	var to := s.at - at
	to.y = 0
	p.global_position = at - to.normalized() * 6.0 + Vector3(0, 0.6, 0)
	await frames(20)
	p.face(atan2(-to.x, -to.z), -0.1)
	await pic("pole_down")
	await open_up(s)
	await act(find(cab(s), "signal breaker"), "signal breaker")
	ok(not s.cab.breaker.signal, "the signal breaker opens")
	var u := find(v, "knocked-down")
	ok(u != null, "the pole lies there")
	u.second.call()
	await frames(5)
	v = game.signals.views[s.id]
	var h := at + Vector3(0, 0, 4)
	if not game.truck.can_reach(at):
		var a := game.parking(s)
		game.truck.put(at + Vector3(4.5, 0.2, 4.5), a[1])
	game.truck.set_cones(true)
	await frames(5)
	p.global_position = h + Vector3(0, 0.6, 0)
	await pic("pole_clear")
	u = find(v, "foundation")
	ok(u != null, "the foundation is there")
	u.second.call()
	await frames(5)
	ok(s.fallen.is_empty(), "the pole is up")
	await stand(s)
	await act(find(cab(s), "signal breaker"), "signal breaker")
	await fast(12)
	if s.cab.m_state == Cabinet.M_FAULT:
		await act(find(cab(s), "monitor"), "monitor")
		p.step_back()
		await frames(40)
		await press(find(cab(s), "malfunction"), 24, 118, "Press RESET")
	await shut(s)
	game.truck.set_cones(false)
	await finish("pole")


## The truck stands too far off, and the key held at the foundation brings it, as the words there say. Only a second hold sets
## the pole.
func _pole_far() -> void:
	for kind: String in ["bucket", "crew"]:
		var s := await call_out("pole")
		var pi: int = game.jobs.active.info.pole
		await frames(5)
		s.cab.breaker.signal = false
		s.cut_loose(pi)
		s.fallen[pi].stage = 2
		GameState.remake.emit(s)
		await frames(5)
		var at: Vector3 = game.signals.views[s.id].poles[pi].global_position
		if kind == "crew":
			game.truck.be_pickup()
		# Farther than 60 m, or the truck still counts as at hand for somebody who rode here.
		for d: Vector3 in [Vector3(80, 0, 0), Vector3(-80, 0, 0), Vector3(0, 0, 80), Vector3(0, 0, -80), Vector3(100, 0, 0), Vector3(-100, 0, 0)]:
			var a := game.kerbside(at + d)
			game.truck.put(a[0], a[1])
			if a[0].distance_to(at) > 66.0:
				break
		game.truck.set_cones(true)
		await frames(5)
		ok(not game.truck.can_reach(at), "%s: the truck stands too far off" % kind)
		var u := await _to_stump(s, pi)
		var says := Usable.say(u.second_hint)
		ok(says == ("Bring the truck closer" if kind == "bucket" else "Have the bucket truck brought"), "%s: it says %s" % [kind, says])
		if kind == "bucket":
			# Somebody who came by bicycle has no truck here to move, and nothing offers it.
			var stood := p.global_position
			game.bikes.leave_at(stood + Vector3(1.5, 0, 1.5), Vector3.FORWARD)
			ok(game.bikes.by_bike() and Usable.say(u.second_hint) == "", "by bicycle nothing promises the truck: %s" % Usable.say(u.second_hint))
			await _hold_work(u)
			ok(not game.truck.can_reach(at) and p.global_position.distance_to(stood) < 1.0, "nor does it come")
			game.bikes.bike.stow()
			u = await _to_stump(s, pi)
		await _hold_work(u)
		ok(game.truck.can_reach(at), "%s: held, and the truck is there, %.1f m away" % [kind, game.truck.global_position.distance_to(at)])
		ok(s.fallen.has(pi), "%s: the pole is not up yet" % kind)
		ok(not game.truck.cones and not p.frozen and p.truck == null, "%s: cones in the truck, and on foot beside it" % kind)
		u = await _to_stump(s, pi)
		ok(Usable.say(u.second_hint) == "Set the new pole with the boom", "%s: now it says: %s" % [kind, Usable.say(u.second_hint)])
		await _hold_work(u)
		ok(s.fallen.is_empty(), "%s: the second hold sets the pole" % kind)
		game.jobs.give_up()
		await frames(5)


## Stands at the foundation, wherever there is room, and points at it.
func _to_stump(s: SignalSite, pi: int) -> Usable:
	var u: Usable = game.signals.views[s.id].uses["stump:%d" % pi]
	for i in 12:
		var q := u.global_position + Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0)) * 1.5
		q.y = game.main.world.ground(q, s.at.y, s.at.y + 3.0) + 0.03
		p.global_position = q
		p.velocity = Vector3.ZERO
		p.low = false
		await frames(12)
		var d := u.global_position - p.cam.global_position
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await frames(4)
		if p.target == u:
			return u
	ok(false, "points at the foundation")
	return u


## Holds the work key as a hand does, a second longer than the thing takes, and waits out a trip that comes of it.
func _hold_work(u: Usable) -> void:
	GameState.automated = false
	Input.action_press("work")
	var left := int((u.hold + 1.0) * 30.0)
	while left > 0:
		left -= 1
		await get_tree().process_frame
	while game._moving:
		await get_tree().process_frame
	await frames(20)
	Input.action_release("work")
	GameState.automated = true
	await frames(3)


func key(k: Key, down := true, up := true) -> void:
	for on: bool in [true, false]:
		if (on and down) or (not on and up):
			var e := InputEventKey.new()
			e.physical_keycode = k
			e.keycode = k
			e.pressed = on
			Input.parse_input_event(e)
			await frames(3)


## The real keys and the real mouse, with the test switches off.
func _input_() -> void:
	var s := await call_out("yellow")
	GameState.automated = false
	p.capture(true)
	await frames(4)
	ok(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "the mouse is held while walking")
	var yaw := p._yaw
	var m := InputEventMouseMotion.new()
	m.relative = Vector2(120, 30)
	Input.parse_input_event(m)
	await frames(4)
	ok(absf(p._yaw - yaw) > 0.1, "the mouse turns the view")
	var from := p.global_position
	await key(KEY_W, true, false)
	await frames(60)
	await key(KEY_W, false, true)
	ok(p.global_position.distance_to(from) > 0.5, "W walks")
	await key(KEY_TAB)
	ok(game.windows.open_ == "tablet" and p.frozen, "Tab opens the tablet")
	await key(KEY_ESCAPE)
	ok(not game.windows.busy() and not p.frozen, "Esc closes it")
	await key(KEY_ESCAPE)
	ok(game.windows.open_ == "pause" and get_tree().paused, "Esc pauses")
	await key(KEY_ESCAPE)
	ok(not get_tree().paused, "and carries on")
	await stand(s)
	await key(KEY_2)
	while Kit.key != cab(s)._l.key:
		await key(KEY_Q)
	await look(find(cab(s), "cabinet door"), "door")
	p.low = false
	await key(KEY_E)
	await get_tree().create_timer(1.2).timeout
	ok(cab(s).open, "the right key and E open the cabinet")
	await key(KEY_1)
	var c := cab(s)
	await look(part(c, "controller"), "controller")
	GameState.look_closer.emit(part(c, "controller"))
	await frames(40)
	ok(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "the mouse is free up close")
	# Retime it as a technician would: main menu, timing, phase timing, down to YELLOW, type, ENTER.
	for k: Key in [KEY_HOME, KEY_2, KEY_1]:
		await key(k)
	ok(c.panel.path == "21", "the keyboard works the controller's keys: at %s" % c.panel.path)
	for f: Array in [["YELLOW", "yellow"], ["RED CLR", "red"]]:
		for q in range(1, 9):
			if not s.ctl.prog.in_use[q]:
				continue
			var need: float = SignalSite.new(s.d, 0.0).ctl.prog[f[1]][q]
			if s.ctl.prog[f[1]][q] >= need - 0.01:
				continue
			c.panel.lines()
			for i in c.panel._f.size():
				if c.panel._f[i].name == "%s %d" % [f[0], q]:
					c.panel.cursor = i
			for d in str(roundi(need * 10.0)):
				await key((KEY_0 + int(d)) as Key)
			await key(KEY_ENTER)
			ok(absf(s.ctl.prog[f[1]][q] - need) < 0.01, "%s %d typed in: %.1f for %.1f" % [f[0], q, s.ctl.prog[f[1]][q], need])
	await pic("retime")
	ok(s.ctl.audit().is_empty(), "the timing passes: %s" % [s.ctl.audit()])
	# The mouse on the drawn keys.
	var u := part(c, "controller")
	await key(KEY_ESCAPE)
	ok(p.close_up == null and not game.windows.busy(), "Esc steps back from the panel")
	await frames(40)
	GameState.automated = true
	await shut(s)
	await finish("yellow")
	# Saving and restoring a career.
	GameState.automated = false
	game.jobs.practice = false
	SavePlay.aside()
	game.jobs.money = 4321.0
	game.jobs.done_count = 5
	game.jobs.save()
	game.jobs.money = 0.0
	ok(game.jobs.restore() and game.jobs.money == 4321.0 and game.jobs.done_count == 5, "a career comes back")
	SavePlay.done()
	GameState.automated = true


## The rack controller: retimed with its own keys, then changed for a new one that needs the data key.
func _rack() -> void:
	var s := await call_out("yellow", "rack_332")
	await stand(s)
	var c := cab(s)
	c.set_open(true, true)
	await frames(6)
	var u := part(c, "controller_rack")
	await look(u, "rack controller")
	await pic("rack_door")
	# Pressed one by one with the crosshair, as from a step away.
	for k: String in ["MAIN", "1", "1"]:
		for q: Array in Cabinet3D.RACK_KEYS:
			if q[1] == k:
				await press(u, q[2], q[3], "Press " + k)
				break
	ok(c.panel.path == "11", "the drawn keys reach PHASE TIMES: at %s" % c.panel.path)
	GameState.look_closer.emit(u)
	await frames(40)
	GameState.automated = false
	await pic("rack_timing")
	for f: Array in [["YELLOW", "yellow"], ["RED CLR", "red"]]:
		for q in range(1, 9):
			var need: float = SignalSite.new(s.d, 0.0).ctl.prog[f[1]][q]
			if not s.ctl.prog.in_use[q] or s.ctl.prog[f[1]][q] >= need - 0.01:
				continue
			# The arrows really move there.
			await key(KEY_HOME)
			await key(KEY_1)
			await key(KEY_1)
			for i in 200:
				c.panel.lines()
				if c.panel._f[c.panel.cursor].name == "%s %d" % [f[0], q]:
					break
				await key(KEY_RIGHT if c.panel._f[c.panel.cursor].name.begins_with(f[0]) else KEY_DOWN)
			for d in str(roundi(need * 10.0)):
				await key((KEY_0 + int(d)) as Key)
			await key(KEY_ENTER)
			ok(absf(s.ctl.prog[f[1]][q] - need) < 0.01, "%s %d typed in: %.1f for %.1f" % [f[0], q, s.ctl.prog[f[1]][q], need])
	await pic("rack_yellow")
	ok(s.ctl.audit().is_empty(), "the timing passes: %s" % [s.ctl.audit()])
	await key(KEY_A)
	ok(c.panel.path == "71", "A jumps to the status page: at %s" % c.panel.path)
	await fast(20)
	await pic("rack_status")
	for k: Key in [KEY_HOME, KEY_1, KEY_2, KEY_Y]:
		await key(k)
	c.panel.lines()
	ok(c.panel._f[c.panel.cursor].get.call() == true, "YES sets a mark")
	await key(KEY_N)
	ok(c.panel._f[c.panel.cursor].get.call() == false, "NO clears it")
	await key(KEY_HOME)
	await pic("rack_main")
	await key(KEY_ESCAPE)
	await frames(40)
	GameState.automated = true
	# A shelf unit will not go in; the right one will, and it comes with nothing in it.
	ok(Kit.load_up("controller"), "a shelf unit from the truck")
	await look(u, "rack controller")
	u.second.call()
	ok(not s.cab.unit.in, "the old unit slides out")
	await fast(3)
	ok(s.cab.mode == Cabinet.FLASH, "the signal flashes without it")
	Kit.carried = Kit.carried.filter(func(q: Dictionary) -> bool: return q.type == "controller")
	u.second.call()
	ok(not s.cab.unit.in, "a shelf unit does not fit a rack")
	ok(Kit.load_up("controller_rack"), "a rack unit from the truck")
	u.second.call()
	ok(s.cab.unit.in, "the new unit slides in")
	await fast(8)
	for k in ["MAIN", "8", "3", "ENTER"]:
		c.panel.key(k)
	s.cab.reset()
	await fast(40)
	ok(s.ctl.audit().is_empty() and s.cab.healthy(), "the data key brings it back: %s %s" % [s.cab.fault, s.ctl.audit()])
	await shut(s)
	await finish("yellow")


## Crashes of each sort, watched from the corner: the cars must meet, stop, and be dealt with.
## A quarter of an hour of traffic at three signals: it must still be moving at the end.
func _flow_a() -> void: await _flow(0)
func _flow_b() -> void: await _flow(3)
func _flow_c() -> void: await _flow(6)


func _flow(n: int) -> void:
	game.crashes.set_process(false)
	var list: Array = game.signals.corners.filter(func(x: SignalSite) -> bool: return x.d.style == "galvanized" and x.phases_main() > 1)
	var q: SignalSite = list[n]
	await game.arrive(q, true)
	var tr: Traffic = game.main.traffic
	var parts := [{}, {}, {}]
	for i in 15 * 900:
		tr._step()
		if i % 3 < 2:
			game.signals.step()
		for x: Traffic.Car in tr.cars:
			if not x.link.is_empty() and game.signals.by_node.get(x.link.node) == q:
				parts[i / 4500][x] = true
		if i % 200 == 0:
			await get_tree().process_frame
	var stuck: Array = tr.cars.filter(func(x: Traffic.Car) -> bool: return x.stopped > 180.0)
	print("%s: cars through in each five minutes %s, stuck %s" % [q.d.name, parts.map(func(x: Dictionary) -> int: return x.size()), stuck.map(func(x: Traffic.Car) -> Array: return [x.kind, int(x.stopped), x.pos.snappedf(1.0), x.link.get("mv", "-"), tr.lane(x.lane).mv])])
	ok(stuck.is_empty(), "nobody is stuck for good")
	ok(parts[2].size() > parts[0].size() * 0.6, "traffic does not dry up")


## A storm from the first dark signal to the last sign taken in, the way a sensible person would do it.
func _storm() -> void:
	game.crashes.set_process(false)
	var st := game.storms
	st._rng.seed = int(GameState.args.get("seed", "3"))
	game.signals.clock = 17.0 * 3600.0
	ok(st.start(p.global_position), "a storm starts")
	ok(st.active.sites.size() == 5 and Storms.state(st.worst()[0].site) == "dark", "five signals are off, the worst of them dark")
	st.active.second = 400.0
	st.active.damage = -1.0
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await pic("storm_list")
	game.windows.close()
	# The worst gets the generator, the next two get the signs.
	var one: SignalSite = st.worst()[0].site
	await game.arrive(one, true)
	var box := cab(one)
	await fast(3)
	ok(one.cab.mode == Cabinet.DARK, "it is dark")
	await stand(one, 1.0, 0.75)
	if await look(box.uses.inlet, "generator inlet"):
		p.use()
	ok(one.cab.generator and one.cab.line_v() == 0.0, "the generator is plugged in, and nothing is fed yet")
	if await look(box.uses.transfer, "transfer switch"):
		p.use()
	await fast(30)
	ok(one.cab.source() == "generator" and one.cab.healthy(), "it runs from the generator: %s" % one.cab.fault)
	await pic("storm_generator")
	p.global_position = box.global_position - box.global_basis.z * 3.4 + box.global_basis.x * 1.6
	p.face(atan2(-(box.global_position - p.global_position).x, -(box.global_position - p.global_position).z), -0.15)
	await pic("storm_generator_far")
	var two: SignalSite = st.worst()[0].site
	ok(two != one, "another is the worst now")
	await game.arrive(two, true)
	await fast(3)
	await pic("storm_dark")
	var view: SiteView = game.signals.views[two.id]
	for i in two.approaches.size():
		var u: Usable = view.uses.get("stop:%d" % i)
		if u == null:
			ok(false, "no place for a sign at %d" % i)
			continue
		var a: Dictionary = two.approaches[i]
		p.global_position = u.global_position - Vector3(a.heading[0], 0, a.heading[1]) * 2.2 + Vector3(0, 0.2, 0)
		p.global_position.y = game.main.world.ground(p.global_position, two.at.y, two.at.y + 3.0) + 0.05
		await frames(4)
		if await look(u, "stop sign place %d" % i):
			p.use()
		ok(a.get("signed", false), "a sign stands at approach %d" % i)
		if i == 0:
			await pic("storm_sign")
	ok(Storms.state(two) == "signs", "every approach is signed")
	ok(st.signs_left() == Storms.SIGNS - two.approaches.size(), "the truck has that many fewer")
	await frames(200)
	await pic("storm_signs_far")
	game.signals.clock = 21.5 * 3600.0
	await frames(5)
	await pic("storm_night")
	game.windows._tab = "Map"
	game.windows.show_("tablet")
	await pic("storm_map")
	game.windows.close()
	# On to the end, tidying up as the power comes back.
	var tries := 0
	var surged: SignalSite = null
	while not st.active.is_empty() and tries < 60:
		tries += 1
		for r: Dictionary in st.active.get("sites", []).duplicate():
			var s: SignalSite = r.site
			if not r.area.on and Storms.state(s) == "dark" and st.signs_left() >= s.approaches.size():
				await game.arrive(s, true)
				for i in s.approaches.size():
					st.sign_(s, i, s.at)
			if st.active.is_empty() or not r.area.on:
				continue
			for j: Dictionary in game.jobs.open.duplicate():
				if j.site == s and j.kind == "surge":
					surged = s
					await game.arrive(s, true)
					await fast(5)
					ok(s.cab.mode == Cabinet.DARK, "the one that was struck stays dark")
					game.jobs.take(j)
					s.cab.surge.bad = {}
					s.cab.breaker.main = true
					for k in 12:
						if not game.jobs.ready_to_close():
							await fast(15)
					ok(game.jobs.ready_to_close(), "the struck one is mended: %s" % str(game.jobs.checks()))
					game.jobs.close("surge")
					game.windows.close()
			if not Storms._clean(s):
				await game.arrive(s, true)
				await fast(20)
				if s.cab.generator:
					s.cab.inlet = "LINE"
					st.plug(cab(s))
				for i in s.approaches.size():
					if s.approaches[i].get("signed", false):
						st.sign_(s, i, s.at)
		await frames(3)
		if st.over():
			await frames(80)
		elif not st.active.is_empty():
			game.pass_time(3.0)
	ok(surged != null, "one was struck as the power came back")
	ok(st.active.is_empty() and game.windows.open_ == "result", "the storm ends by itself")
	await pic("storm_result")
	print([ "minutes", tries ])
	game.windows.close()
	ok(game.signals.sites.all(func(s: SignalSite) -> bool: return s.cab.utility and Storms._clean(s)), "nothing is left behind")
	ok(GameState.outages.is_empty(), "the lights are on again")
	# With nobody doing anything it must score badly.
	st._rng.seed = 9
	ok(st.start(p.global_position), "another storm")
	for i in 40:
		game.pass_time(3.0)
	var bad := st.finish()
	ok(bad.total < 45, "doing nothing scores %d" % bad.total)
	game.jobs.open.clear()


func _to_inspect(flaw: String, want: String) -> SignalSite:
	for s in game.signals.sites:
		if Jobs.suits("det_card", s) and s.d.coordinated and s.d.cabinet.kind == want and s.d.style != "post" and s.at.distance_to(p.global_position) > 100.0:
			var j := game.career.inspection(s)
			j.info.flaw = flaw
			game.jobs.take(j)
			await game.arrive(s, true)
			return s
	return null


## Every kind of inspection by the walk-through, then some weeks of the working life.
func _shift() -> void:
	game.crashes.set_process(false)
	for q: Array in [["", "nema_p"], ["weak", "rack_332"], ["dim", "nema_p"], ["drift", "nema_m"], ["det", "nema_p"]]:
		await _follow("inspect:" + q[0], q[1])
	# One done badly.
	var s := await _to_inspect("weak", "nema_p")
	var r := game.jobs.close("none")
	ok(r.total < 40 and not r.fixed and s.cab.ls.all(func(l: Dictionary) -> bool: return l.bad.is_empty()), "a drive-by inspection scores %d" % r.total)
	game.jobs.practice = false
	var c := game.career
	c._rng.seed = 5
	game.jobs._rng.seed = 5
	c.begin(true)
	game.jobs.weigh = c.wear
	game.jobs.open.clear()
	ok(absf(game.signals.clock - 25200.0) < 5.0 and c.weekday() == "Monday", "the career starts on Monday at seven")
	ok(c.district.size() == Career.DISTRICT and c.overdue().size() > 2, "%d signals are overdue at the start" % c.overdue().size())
	game.windows._tab = "Office"
	game.windows.show_("tablet")
	await pic("shop")
	# Parts.
	Kit.stock.relay = 0
	Kit.stock.supply = 0
	c.order("relay", false)
	c.order("supply", true)
	game.windows.show_("bins")
	await pic("bins")
	game.pass_time(95.0)
	ok(Kit.stock.supply == 1 and Kit.stock.relay == 0, "the courier has come, the morning delivery has not")
	# An inspection from the list.
	var before := c.overdue().size()
	var one: SignalSite = c.overdue()[0]
	game.jobs.take(c.inspection(one))
	await game.arrive(one, true)
	var truth: String = game.jobs.active.info.flaw
	c.night = false
	var money := game.jobs.money
	r = game.jobs.close(truth if truth != "" else "none")
	ok(c.today.inspections == 1 and game.jobs.money > money, "it is on the day's sheet and paid")
	ok(before == c.overdue().size() + 1, "one fewer is overdue")
	# Overtime, and home.
	game.pass_time(930.0 - c.minute() + 30.0)
	ok(absf(c.today.over - 30.0) < 2.0, "half an hour of overtime: %.1f" % c.today.over)
	ok(c.shift_over() and c.can_leave() == "", "the shift is over")
	game.windows._day_done(c.clock_out())
	await pic("day")
	c.on_call = false
	await game.go_home()
	ok(c.weekday() == "Tuesday" and absf(c.minute() - 420.0) < 3.0, "Tuesday, seven o'clock: %s %.0f" % [c.weekday(), c.minute()])
	ok(Kit.stock.relay > 0, "the morning delivery has come")
	# Kept and put back.
	var kept: Dictionary = JSON.parse_string(JSON.stringify(c.pack()))
	var was := c.pack().duplicate(true)
	c.unpack(kept)
	var same: bool = absf(c.now - was.now) < 0.1 and c.orders.size() == was.orders.size() and c.care.size() == was.care.size()
	for k: int in was.care:
		same = same and c.care[k].flaw == was.care[k].flaw and c.care[k].fails == was.care[k].fails and absf(c.care[k].wear - was.care[k].wear) < 0.001
	ok(same, "the career comes back from its file as it was")
	# The phone at night.
	var rang := false
	for i in 12:
		c.on_call = true
		c.clock_out()
		var j := c.sleep()
		if j.is_empty():
			c.morning()
			continue
		rang = true
		game.windows.phone(j)
		await pic("phone")
		game.windows.close()
		c.answer(j)
		ok(c.minute() < 300.0 and game.jobs.active == j and c.night, "up at %s" % Hud.clock(c.minute() * 60.0))
		var d := c.day()
		money = game.jobs.money
		game.pass_time(60.0)
		ok(game.jobs.money == money, "no overtime charge on a night call")
		game.jobs.heal(j.site)
		game.jobs.close(j.kind)
		c.morning()
		ok(c.minute() < 421.0 and (c.day() == d or c.day() % 7 == 0), "back at seven the same day, or on Monday")
		break
	ok(rang, "the phone rings within a dozen nights on call")
	# Six weeks of care against six weeks of neglect.
	var fails := []
	for tended: bool in [true, false]:
		c.begin(true)
		c._rng.seed = 21
		var n := 0
		var friday := {}
		for i in 30:
			game.jobs.open.clear()
			c.clock_out()
			c.on_call = false
			c.sleep()
			n += game.jobs.open.size()
			game.jobs.open.clear()
			if tended:
				for q: SignalSite in c.overdue().slice(0, 3):
					c.care[q.id] = {"wear": 0.0, "flaw": "", "fails": -1}
			var d := c.day() + 1
			while d % 7 > 4:
				d += 1
			c._to(d * 1440.0 + 420.0)
		fails.append(n)
		friday = c.last_week
		ok(friday.has("grant") and friday.grant > 0, "the city pays each Friday: %s" % str(friday))
	ok(fails[1] > fails[0] * 1.6, "neglect brings more failures: %d with care, %d without" % fails)
	print("failures in six weeks: ", fails)
	await game.begin("new")
	ok(c.on() and c.weekday() == "Monday" and c.minute() < 422.0 and p.global_position.distance_to(c.district[0].at) < 90.0, "a new career starts at the shop on Monday")
	ok(game.jobs.open.size() >= 3 and game.jobs.money == 2500.0, "with calls waiting")
	game.jobs.practice = true


## Down the street of a study at the pace of traffic, on the clock.
func _drive_study(o: Dictionary) -> void:
	await game.arrive(o.street.sites[0], true)
	game.truck.set_process(false)
	game.truck.set_physics_process(false)
	p.truck = game.truck
	var had: int = o.runs.size()
	var c: Corridor = o.street
	var x := 0.0
	for i in 4000:
		x += 6.0
		game.signals.clock += 0.45
		var at := 0.0
		for k in c.path.size() - 1:
			var d := c.path[k].distance_to(c.path[k + 1])
			if x < at + d:
				game.truck.global_position = c.path[k].lerp(c.path[k + 1], (x - at) / d)
				break
			at += d
		game.truck.speed = 13.0
		game.projects._follow()
		if o.runs.size() > had or x > c.length() + 50.0:
			break
	p.truck = null
	game.truck.set_process(true)
	game.truck.set_physics_process(true)


## A timing study from the tablet to the last mile.
func _study() -> void:
	game.crashes.set_process(false)
	var pro := game.projects
	ok(pro.streets.size() > 12, "streets to study")
	pro._rng.seed = 4
	var o := pro.make(pro.streets.filter(func(c: Corridor) -> bool: return c.title().begins_with("Belcourt Road, Valley"))[0], 0)
	await game.arrive(o.street.sites[o.busy], true)
	pro.offer = o
	game.windows._tab = "Timing"
	game.windows.show_("tablet")
	await pic("study_offer")
	pro.take(o)
	for i in 1200:
		if not pro.busy():
			break
		await get_tree().process_frame
	ok(not o.before.is_empty(), "the street as it was is simulated")
	await pic("study_before")
	# A drive before the work is kept to compare with, and is not the check of a plan that is not there yet.
	pro.wait_for_period()
	await _drive_study(o)
	ok(o.runs.size() == 1 and not pro.driven(), "driving the old timing is not the check: %s" % str(o.runs.map(func(r: Dictionary) -> Array: return [r.secs, r.good])))
	await game.arrive(o.street.sites[o.busy], true)
	ok(pro.here(o.busy), "at the corner to count")
	pro.count(o.busy)
	var page := func() -> Array: return game.windows._hold.find_children("*", "Button", true, false)
	var push := func(t: String) -> bool:
		for b: Button in page.call():
			if b.text.begins_with(t) and not b.disabled:
				b.pressed.emit()
				return true
		return false
	ok(push.call("+"), "the cycle can be changed")
	await frames(3)
	ok(pro.same_cycle(), "one cycle for all")
	ok(push.call("Share the green"), "the green is shared by traffic")
	await frames(3)
	ok(push.call("Line up"), "the greens are lined up")
	await frames(3)
	ok(pro.valid() == "", "the plan can run: %s" % pro.valid())
	ok(push.call("Try it"), "it is tried")
	await frames(3)
	for i in 1200:
		if not pro.busy():
			break
		await get_tree().process_frame
	await frames(3)
	ok(o.test.index < o.before.index, "the plan is better on paper: %.0f, not %.0f" % [o.test.index, o.before.index])
	await pic("study_plan")
	ok(push.call("Send"), "it is sent")
	await frames(3)
	ok(not pro.current_in(o.mute) and pro.current_in(o.busy), "all but the one without a radio have it")
	await game.arrive(o.street.sites[o.mute], true)
	var cab_: Cabinet3D = game.signals.cabs[o.street.sites[o.mute].id]
	cab_.set_open(true, true)
	p.global_position = cab_.global_position + cab_.global_basis.z * -1.5
	game.windows.show_("tablet")
	await frames(3)
	ok(push.call("Load the plan"), "the last one is loaded at its cabinet")
	cab_.set_open(false, true)
	ok(pro.all_in(), "every signal has the plan")
	pro.wait_for_period()
	ok(pro.in_period(), "it is the right time of day")
	game.windows.close()
	await _drive_study(o)
	ok(pro.driven(), "the drive is recorded: %s" % str(o.runs.map(func(r: Dictionary) -> Array: return [r.secs, r.good])))
	game.windows._tab = "Timing"
	game.windows.show_("tablet")
	await pic("study_done")
	ok(push.call("File the study"), "it is filed")
	for i in 2400:
		if pro.active.is_empty():
			break
		await get_tree().process_frame
	ok(pro.active.is_empty() and game.windows.open_ == "result", "it is marked")
	await pic("study_result")
	# What was loaded outlives a job at the same signal.
	var s: SignalSite = o.street.sites[1]
	var kept: float = s.ctl.prog.patterns[0].offset
	s.reload_program()
	ok(s.ctl.prog.patterns[0].offset == kept, "the plan is on file")


func _cars_a() -> void: await _cars(0, false)
func _cars_b() -> void: await _cars(4, false)
func _cars_c() -> void: await _cars(1, true)
func _cars_d() -> void: await _cars(7, true)


## Whether two cars' bodies cross, each a little slimmer than it is.
func _touch(a: Traffic.Car, b: Traffic.Car) -> bool:
	var to := Vector2(b.pos.x - a.pos.x, b.pos.z - a.pos.z)
	var da := Vector2(a.dir.x, a.dir.z).normalized()
	var db := Vector2(b.dir.x, b.dir.z).normalized()
	var wa := 0.8 if a.length < 7.0 else 1.1
	var wb := 0.8 if b.length < 7.0 else 1.1
	for ax: Vector2 in [da, da.orthogonal(), db, db.orthogonal()]:
		var ra := absf(da.dot(ax)) * a.length * 0.48 + absf(da.orthogonal().dot(ax)) * wa
		var rb := absf(db.dot(ax)) * b.length * 0.48 + absf(db.orthogonal().dot(ax)) * wb
		if absf(to.dot(ax)) > ra + rb:
			return false
	return true


## Cars move as cars do: they turn only as they roll, along the way they point, and never jump.
func _cars(n: int, wreck: bool) -> void:
	game.crashes.set_process(false)
	var list: Array = game.signals.corners.filter(func(x: SignalSite) -> bool: return x.d.style == "galvanized" and x.phases_main() > 1)
	var q: SignalSite = list[n]
	await game.arrive(q, true)
	var tr: Traffic = game.main.traffic
	tr.set_process(false)
	if wreck:
		game.crashes.happen(q, "angle")
	var bad := {"spin": 0, "slide": 0, "jump": 0, "swerve": 0}
	var told := {}
	var steps := 0
	var full := {}
	var most := {}
	var laps := {}
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60.0
	cam.look_at_from_position(q.at + Vector3(0.1, 46, 0), q.at)
	for i in 15 * 360:
		if wreck:
			game.main.traffic.obstacles = game.crashes.obstacles()
		tr._step()
		if i % 3 < 2:
			game.signals.step()
		for x: Traffic.Car in tr.cars:
			var gone := x.pos - x.old_pos
			gone.y = 0.0
			var far := gone.length()
			var turned := absf(Vector2(x.old_dir.x, x.old_dir.z).angle_to(Vector2(x.dir.x, x.dir.z)))
			# Net turning, forgotten over some ten seconds: a full circle on the spot shows, a drive round the block does not.
			full[x] = full.get(x, 0.0) * 0.993 + Vector2(x.old_dir.x, x.old_dir.z).angle_to(Vector2(x.dir.x, x.dir.z))
			most[x] = maxf(most.get(x, 0.0), absf(full[x]))
			steps += 1
			var what := ""
			# No car turns tighter than a circle of about 4 metres.
			if turned > 0.01 + maxf(far, x.v * Traffic.STEP) / 3.5:
				what = "spin"
			elif far > x.v * Traffic.STEP * 1.6 + 0.12:
				what = "jump"
			elif far > 0.1 and absf(gone.normalized().dot(x.dir)) < 0.8:
				what = "slide"
			elif turned / Traffic.STEP > 1.6:
				what = "swerve"
			if what != "":
				bad[what] += 1
				told[what] = told.get(what, 0) + 1
				if told[what] <= 4:
					print("  %s: %s v %.1f turned %.0f deg, moved %.2f m, lat %.1f, %s s %.1f, dodge %.1f" % [what, x.kind, x.v, rad_to_deg(turned), far, x.lat, x.link.get("mv", "lane"), x.s, x.dodge])
		# Two cars in one place.
		if i % 5 == 0:
			for a in tr.cars.size():
				var x: Traffic.Car = tr.cars[a]
				for b in a:
					var y: Traffic.Car = tr.cars[b]
					if x.pos.distance_squared_to(y.pos) < 150.0 and absf(x.pos.y - y.pos.y) < 2.0 and _touch(x, y):
						var key := [x, y]
						laps[key] = laps.get(key, 0) + 1
						if laps[key] == 3 and laps.size() < 14:
							print("  overlap: %s %s s %.1f lat %.1f v %.1f lane %d / %s %s s %.1f lat %.1f v %.1f lane %d, %.0f m from the middle" % [x.kind, x.link.get("mv", "lane"), x.s, x.lat, x.v, x.lane, y.kind, y.link.get("mv", "lane"), y.s, y.lat, y.v, y.lane, x.pos.distance_to(q.at)])
		if n >= 0 and i in [1200, 2000, 2800, 3600, 4400, 5200]:
			cam.current = true
			tr._draw(1.0)
			await pic("cars_%d_%d" % [n, i])
		if i % 120 == 0:
			await get_tree().process_frame
	var round_ := most.values().filter(func(a: float) -> bool: return a > 4.7).size()
	print("%s: %d pairs of cars overlapped, %d of them for over a second" % [q.d.name, laps.size(), laps.values().filter(func(a: int) -> bool: return a > 3).size()])
	ok(laps.size() < 14, "%s: cars keep out of each other (%d pairs)" % [q.d.name, laps.size()])
	ok(round_ == 0, "%s: nobody goes round in a circle (%d)" % [q.d.name, round_])
	print("%s: %d cars, %d car steps, %s, %d turned more than a full circle in all" % [q.d.name, full.size(), steps, bad, round_])
	for k: String in bad:
		ok(bad[k] == 0, "%s: no car does this: %s (%d)" % [q.d.name, k, bad[k]])


## Nothing forced: how long until one comes by itself, and does it get cleared away?
func _crash_auto() -> void:
	var c := game.crashes
	GameState.crashes = 3
	c.by_chance = true
	c.set_process(false)
	var q: SignalSite = game.signals.corners.filter(func(x: SignalSite) -> bool: return x.d.style == "galvanized" and x.phases_main() > 1)[0]
	await game.arrive(q, true)
	var waits := []
	var t0 := Time.get_ticks_msec()
	var sim := 0.0
	var ran := func(secs: float) -> void:
		for i in int(secs * 15.0):
			game.main.traffic.obstacles = c.obstacles()
			game.main.traffic._step()
			if i % 3 < 2:
				game.signals.step()
	while waits.size() < 4 and Time.get_ticks_msec() - t0 < 40000:
		ran.call(0.5)
		c._process(0.5)
		sim += 0.5
		if int(sim * 2.0) % 10 == 0:
			await get_tree().process_frame
		if not c.events.is_empty():
			waits.append(sim)
			sim = 0.0
			if waits.size() < 4:
				c.clear()
	print("crashes by chance after %s s, then %.0f s without" % [waits, sim])
	ok(not waits.is_empty(), "a crash comes by itself")
	if waits.is_empty():
		return
	for i in 400:
		if not c.events.is_empty():
			break
		if c._pair.is_empty():
			c.happen(q)
		ran.call(0.2)
		await get_tree().process_frame
	var e: Dictionary = c.events[0] if not c.events.is_empty() else {}
	ok(not e.is_empty(), "one to follow to its end")
	if e.is_empty():
		return
	c.set_process(true)
	for i in 600:
		await get_tree().process_frame
	c.set_process(false)
	# Look away, and let the time pass.
	var at: Vector3 = e.wrecks[0].global_position
	p.cam.look_at(p.cam.global_position * 2.0 - at)
	t0 = Time.get_ticks_msec()
	while not c.events.is_empty() and Time.get_ticks_msec() - t0 < 25000:
		ran.call(0.5)
		c._process(0.5)
		p.cam.look_at(p.cam.global_position * 2.0 - at)
		if int(e.t * 2.0) % 10 == 0:
			await get_tree().process_frame
	print("%d wrecks, pole hit: %d" % [e.wrecks.size(), e.pole])
	print("%s cleared after %.0f s, police at %.0f s, flash %s, open calls there: %s" % [e.how, e.t, e.came, e.flashed, game.jobs.open.filter(func(j: Dictionary) -> bool: return j.site == e.site).map(func(j: Dictionary) -> String: return j.kind)])
	ok(c.events.is_empty() and game.main.traffic.closed.is_empty(), "the wrecks are towed")
	ok(not e.flashed or not e.site.cab.sw.police_flash or not c._pole_free(e.site), "a flash left on has a call for it")


func _crash_a() -> void: await _crash(["angle"])
func _crash_a2() -> void: await _crash(["angle"])
func _crash_a3() -> void: await _crash(["angle"])
func _pp() -> void:
	var hit := 0
	var n := 0
	var list: Array = game.signals.corners.filter(func(x: SignalSite) -> bool: return x.d.style == "galvanized" and x.phases_main() > 1 and Jobs.suits("pole", x))
	var from: int = int(GameState.args.get("from", "0"))
	for q: SignalSite in list.slice(from, from + 9):
		await game.arrive(q, true)
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 2500 and game.crashes.events.is_empty():
			game.crashes.happen(q, "pole")
			for i in 2:
				game.main.traffic._step()
				game.signals.step()
			await get_tree().process_frame
		if game.crashes.events.is_empty():
			continue
		n += 1
		var e: Dictionary = game.crashes.events[0]
		t0 = Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 5000 and e.pole < 0:
			await get_tree().process_frame
		hit += 1 if e.pole >= 0 else 0
		print("-- ", q.d.name, " hit ", e.pole)
	print("poles hit %d of %d" % [hit, n])
	ok(n > 0 and hit >= n * 0.6, "most of the cars that leave the road find the pole")


func _pole_a() -> void: await _pp()
func _pole_b() -> void: await _pp()
func _pole_c() -> void: await _pp()


func _crash_r() -> void: await _crash(["rear"])
func _crash_p() -> void: await _crash(["pole"])


func _crash(sorts: Array) -> void:
	GameState.traffic_density = 1.6
	for how: String in sorts:
		var c := game.crashes
		var s: SignalSite = null
		var tries := 0
		for q in game.signals.corners.filter(func(x: SignalSite) -> bool: return x.d.style == "galvanized" and x.phases_main() > 1 and Jobs.suits("pole", x)):
			tries += 1
			if tries > 6:
				break
			await game.arrive(q, true)
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 6000 and c.events.is_empty():
				if c._pair.is_empty():
					c.happen(q, how)
				for i in 3:
					if c.events.is_empty():
						game.main.traffic._step()
						game.signals.step()
				await get_tree().process_frame
			# One of our own making, not one that came about by chance down the road.
			if not c.events.is_empty() and c.events[0].site == q:
				s = q
				break
		ok(s != null, "a crash of the %s sort comes about" % how)
		if s == null:
			continue
		var e: Dictionary = c.events[0]
		var w: Wreck = e.wrecks[0]
		# From a few steps away, like a bystander.
		var cam := Camera3D.new()
		add_child(cam)
		var from := w.global_position + w.global_basis.x * 11.0 - w.global_basis.z * 9.0
		from.y = game.main.world.ground(from, w.global_position.y, w.global_position.y + 3.0) + 2.4
		cam.look_at_from_position(from, w.global_position + Vector3(0, 0.6, 0))
		cam.fov = 70.0
		cam.current = true
		var t1 := Time.get_ticks_msec()
		var worst := 0.0
		var shots := [0.25, 1.0, 2.2, 12.0]
		while Time.get_ticks_msec() - t1 < 13000:
			await get_tree().process_frame
			if get_process_delta_time() > maxf(worst, 0.05):
				print("  a frame of %.0f ms, %.2f s in" % [get_process_delta_time() * 1000.0, e.t])
			worst = maxf(worst, get_process_delta_time())
			if e.wrecks[0].global_position.distance_to(cam.global_position) > 5.0:
				cam.look_at(e.wrecks[0].global_position + Vector3(0, 0.6, 0))
			if not shots.is_empty() and (Time.get_ticks_msec() - t1) / 1000.0 > shots[0]:
				RenderingServer.force_draw()
				get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/p_%s_%d.jpg" % [how, 5 - shots.size()], 0.9)
				shots.pop_front()
		print("heights ", e.wrecks.map(func(x: Wreck) -> Array: return [snappedf(x.global_position.y - game.main.world.ground(x.global_position, x.global_position.y, x.global_position.y + 0.3), 0.01), x.global_basis.y.snappedf(0.01)]))
		print("%s: %d wrecks, damage %s, longest frame %.0f ms" % [how, e.wrecks.size(), e.wrecks.map(func(x: Wreck) -> int: return int(x.damage)), worst * 1000.0])
		ok(e.wrecks.all(func(x: Wreck) -> bool: return x.freeze), "%s: they come to rest" % how)
		ok(e.wrecks.any(func(x: Wreck) -> bool: return x.damage > 2.0), "%s: they are damaged" % how)
		ok(e.wrecks.all(func(x: Wreck) -> bool: return absf(x.global_position.y - game.main.world.ground(x.global_position, x.global_position.y, x.global_position.y + 1.0)) < 0.5), "%s: they are on the ground" % how)
		ok(not e.people.is_empty(), "%s: the drivers are out" % how)
		if how == "pole":
			ok(e.pole >= 0 and not s.fallen.is_empty(), "the pole is down")
			ok(game.jobs.open.any(func(j: Dictionary) -> bool: return j.site == e.site and j.kind == "pole"), "and there is a call for it")
			ok(s.cab.mode != Cabinet.NORMAL or s.dead_lamps().size() > 0, "the signal shows it: %s %s" % [s.cab.fault, s.cab.mode])
		var d := w.global_basis * Vector3(w.worst_at.x, 0, w.worst_at.z).normalized()
		if how == "pole":
			var at: Array = e.site.d.poles[e.pole].p if e.pole >= 0 else [w.global_position.x, w.global_position.y, w.global_position.z]
			var mid := Vector3(at[0], at[1], at[2])
			from = mid + (mid - e.site.at).normalized().rotated(Vector3.UP, 0.9) * 13.0 + Vector3(0, 4.5, 0)
			cam.look_at_from_position(from, mid.lerp(e.site.at, 0.2))
			await pic("pole_7")
		from = w.to_global(w.worst_at) + d * 3.6 + d.cross(Vector3.UP) * 2.2
		from.y = game.main.world.ground(from, w.global_position.y, w.global_position.y + 3.0) + 1.7
		cam.look_at_from_position(from, w.to_global(w.worst_at * 0.7))
		await pic("%s_6" % how)
		# On to the police.
		e.t = maxf(e.t, 22.0)
		# Counted in simulated time, so that a busy computer gives the same answer: two minutes at most.
		for i in 450:
			if e.came > 0.0:
				break
			for k in 4:
				game.main.traffic._step()
			await get_tree().process_frame
		if e.came < 0.0:
			print("police: ", e.police, " ", [e.police.v, e.police.pos.distance_to(w.global_position), e.police.stopped] if e.police else [])
		ok(e.came > 0.0, "%s: the police come" % how)
		if e.police:
			from = e.police.pos + e.police.dir * 9.0 + Vector3(-e.police.dir.z, 0, e.police.dir.x) * 6.0
			from.y = game.main.world.ground(from, e.police.pos.y, e.police.pos.y + 3.0) + 2.6
			cam.look_at_from_position(from, e.police.pos.lerp(w.global_position, 0.3) + Vector3(0, 0.8, 0))
			await pic("%s_5" % how)
		# Traffic must find its way past: two minutes of it, counting who gets through.
		var through := {}
		for i in 1800:
			game.main.traffic.obstacles = c.obstacles()
			game.main.traffic._step()
			if i % 3 < 2:
				game.signals.step()
			for q: Traffic.Car in game.main.traffic.cars:
				if not q.link.is_empty() and game.signals.by_node.get(q.link.node) == s:
					through[q] = true
			if i % 60 == 0:
				await get_tree().process_frame
		var stuck: Array = game.main.traffic.cars.filter(func(q: Traffic.Car) -> bool: return q.stopped > 90.0 and q.trouble == 0.0 and q.pos.distance_to(s.at) < 150.0)
		print("%s: %d cars got through in two minutes, %d stuck" % [how, through.size(), stuck.size()])
		if through.size() > 12:
			ok(true, "%s: traffic gets past" % how)
		else:
			# The wreck fills the junction. Then it has to run again once that is cleared away.
			cam.look_at_from_position(w.global_position + Vector3(0, 40, 0), w.global_position + Vector3(200, 60, 0))
			e.t = 400.0
			for i in 600:
				if not c.events.has(e):
					break
				await get_tree().process_frame
			ok(not c.events.has(e), "%s: the wreck is cleared away" % how)
			through.clear()
			for i in 1800:
				game.main.traffic.obstacles = c.obstacles()
				game.main.traffic._step()
				if i % 3 < 2:
					game.signals.step()
				for q: Traffic.Car in game.main.traffic.cars:
					if not q.link.is_empty() and game.signals.by_node.get(q.link.node) == s:
						through[q] = true
				if i % 60 == 0:
					await get_tree().process_frame
			print("%s: %d cars in the two minutes after it was cleared" % [how, through.size()])
			ok(through.size() > 20, "%s: traffic runs again once the wreck is gone (%d)" % [how, through.size()])
		cam.queue_free()
		p.cam.current = true
		c.clear()
		if how == "pole" and e.pole >= 0:
			# The call that came of it is a real one, mended like any other.
			var j: Dictionary = game.jobs.open.filter(func(x: Dictionary) -> bool: return x.get("live", false))[0]
			game.jobs.take(j)
			ok(not game.jobs.mended(j), "the call finds the pole still down")
			s.stand_up(e.pole)
			GameState.remake.emit(s)
			s.cab.reset()
			await fast(60)
			ok(game.jobs.mended(j) and s.cab.healthy() and s.dead_lamps().is_empty(), "a new pole puts it right: %s" % s.cab.fault)
		ok(c.events.is_empty() and game.main.traffic.closed.is_empty(), "%s: the street is given back" % how)


func _night() -> void:
	game.pass_time(11.5 * 60.0)
	await frames(30)
	await pic("night_street")
	var dt := game.signals.sites.filter(func(s: SignalSite) -> bool: return s.d.district == "downtown")
	await game.arrive(dt[20], true)
	await pic("night_town")
	game.main.sky.weather = 2
	await game.get_tree().create_timer(3.0).timeout
	await pic("night_rain")
	game.main.sky.weather = 0
	await stand(game.jobs.active.site if game.jobs.active else dt[20])
	cab(dt[20]).set_open(true, true)
	p.face(cab(dt[20]).global_rotation.y + PI, -0.45)
	await pic("night_cab")


func _drive() -> void:
	p.global_position = game.truck.global_position + game.truck.global_basis.x * -2.0
	game.truck.get_in(p)
	var from := game.truck.global_position
	# Through any car in the way, which is none of its fault.
	game.truck.collision_mask = 1
	Input.action_press("forward")
	for i in 240:
		await get_tree().physics_frame
		if i == 150:
			await pic("drive")
	Input.action_release("forward")
	game.truck.collision_mask = 3
	print("drove %.0f m, %.0f mph" % [from.distance_to(game.truck.global_position), game.truck.speed * 2.237])
	ok(from.distance_to(game.truck.global_position) > 15.0, "the truck drives")
	game.truck.speed = 0.0
	game.truck.get_out()
	await frames(10)
	ok(p.truck == null and p.global_position.distance_to(game.truck.global_position) < 4.0, "and the driver gets out beside it")
	for i in 200:
		game.peds._t = 0.0
		await get_tree().process_frame
	await pic("peds")
	print("people ", game.peds.list.size())


func part(root: Node, type: String) -> Usable:
	for u: Node in root.find_children("*", "StaticBody3D", true, false):
		if u is Usable and u.part == type:
			return u
	return null


# ---------------------------------------------------------------- the railroad and the fire engines

func _rail_0() -> void: await _rail(0)
func _rail_1() -> void: await _rail(1)
func _rail_2() -> void: await _rail(2)
func _rail_3() -> void: await _rail(3)


## Trains at one crossing, with the streets full: the queue gets off the track before each of them, the street
## that crosses is held, the other goes on, and every car stops for the gates.
func _rail(n: int) -> void:
	var w: Railway = game.main.railway
	var tr: Traffic = game.main.traffic
	var x := w.crossings[n]
	var s: SignalSite = x.site
	ok(s != null, "crossing %d has a signal" % n)
	game.signals.clock = 17.0 * 3600.0
	await game.arrive(s, true)
	game.crashes.set_process(false)
	w.set_process(false)
	tr.set_process(false)
	game.set_process(false)
	tr.hour = 17.0
	tr.obstacles = []
	w.game = null
	var ph: int = s.ctl.prog.rail_phase
	print("%s: phase %d, track green %d s, no %s with a train" % [s.d.name, ph, s.ctl.prog.rail_green, s.ctl.prog.rail_omit])
	ok(s.ctl.audit().is_empty(), "the timing passes its own check: %s" % [s.ctl.audit()])
	for short: bool in [false, true]:
		s.ctl.prog.rail_green = 3.0 if short else s.ctl.prog.rail_need
		w.hits = 0
		var ran := 0          # cars that passed the lights while they were on
		var cleared := 0
		var served := 0
		var wrong := 0
		var on_track := 0
		var trains := 8
		var clear_at := []
		for k in trains:
			for i in 15 * 75:
				_both(tr, w, i)
			w.send(n, "passenger" if k % 2 else "freight", 44.0, 1 if k % 4 < 2 else -1)
			var saw := false
			var other := false
			var before := {}
			for i in 15 * 140:
				_both(tr, w, i)
				if s.ctl.rail_st == Controller.TRAIN_DWELL and not saw:
					saw = true
					clear_at.append(roundi(w.due(x)))
				if s.ctl.rail_st == Controller.TRAIN_DWELL:
					for q in range(1, 9):
						if s.ctl.prog.in_use[q] and s.ctl.out[q] == 4:
							if Controller.GROUP[q] == Controller.GROUP[ph] or q in s.ctl.prog.rail_omit:
								if w.due(x) < 12.0 and w.due(x) > -900.0:
									wrong += 1
							else:
								other = true
				if x.closed and x.t > 5.0:
					for c in tr.cars:
						if c.link.is_empty() and not tr.lane(c.lane).rail.is_empty() and is_same(tr.lane(c.lane).rail.x, x):
							var past: bool = c.s > tr.lane(c.lane).rail.at - 6.0
							if before.has(c) and past and not before[c]:
								ran += 1
							before[c] = past
				elif not before.is_empty():
					before.clear()
				if w.trains.is_empty() and not x.closed and i > 600:
					break
			cleared += int(saw)
			served += int(other)
			await get_tree().process_frame
		print("  %s: %d trains, clear with %s s to spare, %d cars struck, %d drove past the lights" % ["short" if short else "right", trains, clear_at, w.hits, ran])
		if short:
			continue
		ok(cleared == trains, "every train gets a green to clear the track (%d of %d)" % [cleared, trains])
		ok(served == trains, "the other street runs while the train goes by (%d)" % served)
		ok(wrong == 0, "nothing toward the track is green with a train there (%d)" % wrong)
		ok(clear_at.all(func(q: int) -> bool: return q >= 5), "the queue is off the track in time: %s" % [clear_at])
		ok(w.hits == 0, "no car is struck (%d)" % w.hits)
		ok(ran == 0, "nobody drives past the lights (%d)" % ran)
		ok(s.cab.healthy(), "the monitor stays content: %s" % s.cab.fault)
	s.ctl.prog.rail_green = s.ctl.prog.rail_need
	# After the last train it all goes back to normal.
	for i in 15 * 100:
		_both(tr, w, i)
	ok(s.ctl.rail_st == Controller.NO_TRAIN and s.ctl.pre == 0 and x.up == 1.0, "all is normal after the train")
	# A dead relay looks like a train that never goes.
	s.cab.link.bad = {"open": true}
	var greens := 0
	for i in 15 * 200:
		_both(tr, w, i)
		if i > 900 and s.ctl.out[ph] == 4:
			greens += 1
	ok(greens == 0 and s.ctl.rail_st == Controller.TRAIN_DWELL, "with the relay open the street that crosses gets nothing")
	ok(absf(s.cab.read("rail") - 24.3) < 1.0 and s.cab.read("link") < 1.0, "and the meter tells the relay from the circuit")
	s.cab.link.bad = {}
	for i in 15 * 60:
		_both(tr, w, i)
	if n != 1:
		return
	# Pictures: a train on the crossing, and a wreck.
	w.game = game
	game.signals.clock = 10.0 * 3600.0
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 60.0
	for q: Array in [["rail_gates", 4.0, "freight", 26.0, 10.0], ["rail_train", -4.0, "freight", 30.0, 9.0], ["rail_coach", -3.0, "passenger", 26.0, 8.0]]:
		w.clear()
		w.send(n, q[2], 50.0, 1)
		var i := 0
		while w.due(x) > q[1]:
			_both(tr, w, i)
			i += 1
		var side: Vector3 = Vector3(-x.dir.z, 0, x.dir.x)
		var at: Vector3 = x.at + x.dir * q[3] + side * q[4] + Vector3(0, 2.2, 0)
		cam.current = true
		cam.look_at_from_position(at, x.at + Vector3(0, 2.4, 0))
		tr._draw(1.0)
		await pic(q[0])
	cam.queue_free()


func _both(tr: Traffic, w: Railway, i: int) -> void:
	tr._step()
	w._run(Traffic.STEP)
	if i % 3 < 2:
		game.signals.step()


## An engine at a signal with everything working, then with a dead card, then with nobody to help it.
func _fire() -> void:
	var tr: Traffic = game.main.traffic
	var f := game.fire
	var list := game.signals.sites.filter(func(q: SignalSite) -> bool: return q.evp.size() == 4 and q.d.style == "galvanized")
	game.signals.clock = 16.5 * 3600.0
	var won := {true: 0, false: 0}
	var out := {true: 0, false: 0}
	var speed := {true: 0.0, false: 0.0}
	for k in 4:
		var s: SignalSite = list[k * 5]
		await game.arrive(s, true)
		game.crashes.set_process(false)
		game.set_process(false)
		f.set_process(false)
		tr.set_process(false)
		tr.obstacles = []
		tr.hour = 16.5
		for good: bool in [true, false]:
			s.cab.evp.bad = {} if good else {"dead": true}
			for ph: int in s.evp:
				for i in 15 * 40:
					tr._step()
					if i % 3 < 2:
						game.signals.step()
				if not f.send(s, ph):
					continue
				var t := 0
				while f.engine != null and t < 15 * 150 and not f.passed.any(func(q: Array) -> bool: return q[0] == s):
					tr._step()
					f._process(0.0)
					if t % 3 < 2:
						game.signals.step()
					t += 1
					if t % 60 == 0:
						await get_tree().process_frame
					if k == 0 and good and ph == s.evp.keys()[0] and f.engine != null and t > 60:
						var to := Vector3(s.at.x, 0, s.at.z) - Vector3(f.engine.pos.x, 0, f.engine.pos.z)
						if to.length() < 60.0 and not has_meta("shot"):
							set_meta("shot", true)
							var cam := Camera3D.new()
							add_child(cam)
							cam.current = true
							cam.look_at_from_position(f.engine.pos + f.engine.dir * 11.0 + Vector3(-f.engine.dir.z, 0, f.engine.dir.x) * 5.0 + Vector3(0, 2.0, 0), f.engine.pos + Vector3(0, 1.6, 0))
							tr._draw(1.0)
							await pic("fire_engine")
							cam.queue_free()
				var got: Array = f.passed.filter(func(q: Array) -> bool: return q[0] == s)
				if got.is_empty():
					print("  %s phase %d: the engine never got there in %d s (%s)" % [s.d.name, ph, t / 15, "good" if good else "dead"])
				else:
					out[good] += 1
					won[good] += int(got[0][1])
					speed[good] += got[0][2]
				if f.engine != null and f.engine in tr.cars:
					tr.pull(f.engine)
				f.clear()
				ok(s.cab.healthy(), "%s: the monitor stays content: %s" % [s.d.name, s.cab.fault])
		s.cab.evp.bad = {}
	print("with preemption: %d of %d on a green, %.1f m/s at the line; without: %d of %d, %.1f m/s" % [won[true], out[true], speed[true] / maxf(1, out[true]), won[false], out[false], speed[false] / maxf(1, out[false])])
	ok(out[true] >= 10, "engines get to the signal (%d)" % out[true])
	ok(won[true] >= out[true] - 1, "and find it green (%d of %d)" % [won[true], out[true]])
	ok(won[false] < out[false], "with a dead card they do not always")
	# A detector that calls for ever is let go after two minutes.
	var s: SignalSite = list[0]
	await game.arrive(s, true)
	var ph: int = s.evp.keys()[0]
	s.evp_bad[ph] = "stuck"
	var held := 0
	var freed := 0
	for i in 3000:
		game.signals.step()
		held += int(s.ctl.pre == ph)
		freed += int(s.ctl.pre == 0)
	print("stuck detector: held %d s, free %d s of 300" % [held / 10, freed / 10])
	ok(held > 1500 and freed > 300, "a stuck detector holds one street and is let go now and then")
	s.evp_bad.clear()


## Whether a bicycle and a car are in one place.
func _hit(r: Cyclists.Rider, c: Traffic.Car) -> bool:
	var to := r.pos - c.pos
	if absf(to.y) > 2.0 or to.length_squared() > 60.0:
		return false
	var side := Vector3(-c.dir.z, 0, c.dir.x)
	for z: float in [-0.75, 0.0, 0.75]:
		var q := to + r.dir * z
		if absf(q.dot(c.dir)) < c.length * 0.48 and absf(q.dot(side)) < 0.95:
			return true
	return false


## What they cost: a frame with nobody riding, and one with as many near as there ever are.
func _bikes_cost() -> void:
	var ri: Cyclists = game.main.traffic.riders
	game.main.traffic.set_process(true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await game.arrive(game.signals.sites[119], true)
	var near: Array = range(game.main.world.net.edges.size()).filter(func(i: int) -> bool: return game.main.world.net.edges[i].get("bike") != null and game.main.world.net.edges[i].bike.k == "protected")
	var t := ri.track(int(near[2]) * 2)
	p.global_position = Traffic.along(t.pts, t.cum, t.length * 0.5)[0] + Vector3(0, 0.2, 0)
	var out := []
	var sum := {0: 0.0, 26: 0.0}
	for n: int in [0, 26, 0, 26, 0, 26, 0, 26]:
		ri.clear()
		game.main.traffic.focus = p.global_position
		ri.look()
		for i in 400:
			if ri.list.size() < n:
				ri._spawn(0.0)
		ri._sum = 0.0
		for i in 40:
			ri._near.clear()
			await frames(10)
		var t0 := Time.get_ticks_usec()
		var a := 0
		for i in 400:
			ri._near.clear()
			ri._sum = 0.0
			await frames(1)
		sum[n] += (Time.get_ticks_usec() - t0) / 400000.0 / 4.0
		for i in 50:
			var t1 := Time.get_ticks_usec()
			ri.step()
			a += Time.get_ticks_usec() - t1
		var b := 0
		for i in 50:
			var t1 := Time.get_ticks_usec()
			ri.draw(1.0, 0.016)
			b += Time.get_ticks_usec() - t1
		out.append("%d riders, %d close: step %.2f ms, draw %.2f ms" % [ri.list.size(), ri.list.filter(func(r: Cyclists.Rider) -> bool: return r.bike != null).size(), a / 50000.0, b / 50000.0])
	ri.populate()
	await frames(3)
	ok(not ri.list.is_empty(), "riders come back")
	game.main.traffic.led = true
	await frames(5)
	ri.populate()
	ok(ri.list.is_empty() and ri._far.visible_instance_count == 0, "no riders while another computer runs the cars")
	game.main.traffic.led = false
	print("frame: ", out, " whole frame %.2f ms with nobody, %.2f ms with riders" % [sum[0], sum[26]])
	ok(sum[26] - sum[0] < 1.5, "riders cost less than 1.5 ms a frame (%.2f)" % (sum[26] - sum[0]))


## People on bicycles: clear of every pole, stopping at red, out from under cars, and getting where they are going.
func _bikes() -> void:
	game.crashes.set_process(false)
	var tr: Traffic = game.main.traffic
	var ri: Cyclists = tr.riders
	tr.set_process(false)
	var near := 0
	var ways := 0
	for s: SignalSite in game.signals.corners:
		var poles: Array = s.d.poles.filter(func(q: Dictionary) -> bool: return q.kind != "wood").map(func(q: Dictionary) -> Vector2: return Vector2(q.p[0], q.p[2]))
		for leg: Dictionary in game.main.world.net.nodes[int(s.d.node)].legs:
			var t := ri.track(int(leg.e) * 2 + 1 - int(leg.end))
			var u := ri.track(int(leg.e) * 2 + int(leg.end))
			var lines: Array = []
			if t:
				lines.append(t.pts)
				for w: Dictionary in ri._ways(t):
					lines.append(w.pts)
			if u:
				lines.append(u.pts)
			for l: PackedVector3Array in lines:
				ways += 1
				for at: Vector2 in poles:
					for k in l.size() - 1:
						var c := Geometry2D.get_closest_point_to_segment(at, Vector2(l[k].x, l[k].z), Vector2(l[k + 1].x, l[k + 1].z))
						if c.distance_to(at) < 0.52:
							near += 1
							if near < 8:
								print("  %d %s: a way passes %.2f m from a pole at %s" % [s.id, s.d.name, c.distance_to(at), at])
							break
	ok(near == 0 and ways > 1000, "no way for a bicycle goes through a pole (%d of %d)" % [near, ways])
	var kinds := {}
	var ran := 0
	var hits := {}
	var gone := 0
	var stuck := 0
	var pics := {}
	var trail := {}
	var jams := {}
	for id: int in (Array(GameState.args.sites.split_floats(",")) if GameState.args.has("sites") else [117, 20, 119, 40, 6, 203]):
		trail.clear()
		var s: SignalSite = game.signals.sites[id]
		await game.arrive(s, true)
		game.main.sky.hour = 17.0
		tr.hour = 17.0
		var was := {}
		var on := {}
		for i in 15 * 240:
			# More of them than on any real afternoon.
			if ri.list.size() < 34 and i % 10 == 0:
				ri._spawn(0.0)
			for r in ri.list:
				on[r] = r.link.is_empty()
			tr._step()
			if i % 3 < 2:
				game.signals.step()
			for r in ri.list:
				kinds[r.track.kind] = kinds.get(r.track.kind, 0) + 1
				var step := r.pos.distance_to(r.old_pos)
				if step > r.v * Traffic.STEP * 1.8 + 0.12:
					was["jump"] = was.get("jump", 0) + 1
					print("  jump of %.2f: v %.1f s %.1f of %.1f lat %.2f %s %s" % [step, r.v, r.s, r.track.length, r.lat, r.track.kind, r.link.get("mv", "")])
				if on.get(r, false) and not r.link.is_empty():
					gone += 1
					var t := r.track
					var see := "G"
					if t.site and t.cross < 0:
						see = t.site.bike_aspect() if t.kind == "path" and t.site.cab.bike_ch > 0 else (t.site.aspect(t.ap, false) if not t.ap.is_empty() else "")
					if see == "R":
						ran += 1
						print("  %s: rode through a red, %s, want %s, v %.1f, %.0f m off, awake %s" % [t.site.d.name, t.kind, r.link.mv, r.v, r.pos.distance_to(s.at), t.site.awake])
				# In a line of cars it waits as long as they do; that is a jam, and not of its making.
				if r.stopped > 150.0 and r.link.is_empty() and tr.cars.any(func(c: Traffic.Car) -> bool: return c.dir.dot(r.course) > 0.9 and (c.pos - r.pos).dot(r.course) > 0.0 and (c.pos - r.pos).dot(r.course) < 9.0 and absf((c.pos - r.pos).dot(Vector3(-r.course.z, 0, r.course.x))) < 0.8):
					jams[r] = true
				elif r.stopped > 150.0:
					stuck += 1
					if stuck < 6:
						print("  stuck: %s at %s s %.1f of %.1f, link %s, want %s, go %s, waited %.0f, %s" % [r.track.kind, r.pos, r.s, r.track.length, r.link.get("mv", ""), r.want.get("mv", ""), r.go, r.waited, "%s %s walk %s" % [r.track.site.d.name, r.track.site.d.crosswalks[r.track.cross], r.track.site.ctl.ped] if r.track.cross >= 0 else ""])
						if r.track.site:
							var q := r.track.site.ctl
							print("    around %s lat %.1f aside %.1f; %s sees %s, phase %s, calls %s, on %s %s, clear %s" % [r.around, r.lat, r.aside, r.track.site.d.name, r.track.site.aspect(r.track.ap, false) if not r.track.ap.is_empty() else "-", r.track.ap.get("phase"), q.call, q.phase, q.iv, ri._clear(r, r.want) if not r.want.is_empty() else true])
							print("    near: ", game.main.traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_to(r.pos) < 12.0).map(func(c: Traffic.Car) -> Array: return [c.kind, snappedf((c.pos - r.pos).dot(r.course), 0.1), snappedf((c.pos - r.pos).dot(Vector3(-r.course.z, 0, r.course.x)), 0.1), snappedf(c.stopped, 1.0), c.lane]), game.main.traffic.obstacles.map(func(o: Array) -> Array: return [snappedf((o[0] - r.pos).dot(r.course), 0.1), snappedf((o[0] - r.pos).dot(Vector3(-r.course.z, 0, r.course.x)), 0.1), o[1]]))
					r.stopped = 0.0
				for c in tr.cars:
					if c.pos.distance_squared_to(r.pos) < 400.0:
						var tk := [r, c]
						if not trail.has(tk):
							trail[tk] = []
						trail[tk].append("%d: car s %.1f v %.1f a %.1f lat %.1f lane %d want %d | rider s %.1f v %.1f %s ahead %.1f side %.1f" % [i, c.s, c.v, c.acc, c.lat, c.lane, c.want, r.s, r.v, r.link.get("mv", "lane"), (r.pos - c.pos).dot(c.dir), (r.pos - c.pos).dot(Vector3(-c.dir.z, 0, c.dir.x))])
					if _hit(r, c):
						var key := [r, c]
						hits[key] = hits.get(key, 0) + 1
						if hits[key] == 1 and hits.size() < 14:
							print("  hit: %s %s s %.1f v %.1f / %s %s v %.1f lat %.1f dodge %.1f stopped %.0f, %.0f m from %d; rider lat %.1f %s at %s, car at %s going %s s %.1f lane %d" % [r.track.kind, r.link.get("mv", "lane"), r.s, r.v, c.kind, c.link.get("mv", "lane"), c.v, c.lat, c.dodge, c.stopped, r.pos.distance_to(s.at), id, r.lat, r.around, r.pos, c.pos, c.dir, c.s, c.lane])
							for q: String in trail[key].slice(-48):
								print("      ", q)
			if i % 120 == 0:
				await get_tree().process_frame
			if i in [900, 1800, 2700]:
				var best: Cyclists.Rider = null
				for r in ri.list:
					if best == null or r.pos.distance_to(s.at) < best.pos.distance_to(s.at):
						best = r
				if best:
					var eye := Camera3D.new()
					add_child(eye)
					eye.fov = 45.0
					game.main.focus_on(best.pos)
					eye.look_at_from_position(best.pos + best.dir * 6.5 + Vector3(-best.dir.z, 0, best.dir.x) * -3.0 + Vector3(0, 2.0, 0), best.pos + Vector3(0, 0.9, 0))
					eye.current = true
					for k in 12:
						ri.draw(1.0, 0.03)
						await get_tree().process_frame
					tr._draw(1.0)
					await pic("bikes_%d_%d" % [id, i])
					eye.queue_free()
					p.cam.make_current()
					game.main.focus_on(s.at)
		ok(was.is_empty(), "%s: no rider jumps (%s)" % [s.d.name, was])
		print("  %s: %d riders, %d cars" % [s.d.name, ri.list.size(), tr.cars.size()])
	print("rider steps by place: %s, %d times over a junction" % [kinds, gone])
	print("%d riders sat in a line of cars for over 150 s" % jams.size())
	ok(gone > 150, "riders cross junctions (%d)" % gone)
	ok(ran == 0, "nobody rides through a red (%d)" % ran)
	ok(hits.size() == 0, "nobody is hit by a car (%d)" % hits.size())
	ok(stuck == 0, "nobody waits for ever (%d)" % stuck)
	tr.set_process(true)
