class_name DeviceTest
extends RefCounted
## The phone, the truck's tablet and the desk computer, worked with a pointer and the keys as a player does.
## Run with --auto=devices.

var t: Node
var game: Game


func _init(test: Node) -> void:
	t = test
	game = test.game


func call_() -> void:
	var d := game.devices
	# Other tests get the pages over the whole view; this one is about the devices themselves.
	GameState.args["devices"] = "1"
	t.ok(d.on(), "the pages are on devices")
	await t.frames(30)
	t.ok(d.by_truck(), "the day starts beside the truck")
	await t.key(KEY_TAB)
	await t.frames(30)
	t.ok(d.slate.up and game.windows.into == d.slate.screen and not game.windows.visible, "the tablet comes out by the truck")
	await t.pic("dev_slate")
	await tap("Map")
	t.ok(game.windows._tab == "Map", "its tabs work with a finger")
	await t.frames(10)
	await t.pic("dev_slate_map")
	await tap("Jobs")
	await t.key(KEY_TAB)
	await t.frames(30)
	t.ok(not d.slate.up and not game.player.frozen and game.windows.open_ == "", "and it is put away again")
	# Away from the truck it is the phone.
	game.player.global_position += Vector3(0, 0, 14)
	await t.frames(20)
	await t.key(KEY_TAB)
	await t.frames(30)
	t.ok(d.phone.up and not d.slate.up, "farther off it is the phone")
	await t.pic("dev_phone")
	for app: String in ["Jobs", "Map", "Messages", "Calls", "Weather", "Money", "Camera"]:
		d.phone.show_app(app)
		await t.frames(12)
		await t.pic("dev_phone_" + app.to_lower())
		var wide := d.phone.screen.root.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree() and not c is StreetMap and c.get_global_rect().end.x > Phone.PIXELS.x + 1.0)
		t.ok(wide.is_empty(), "%s fits the phone: %s" % [app, wide.slice(0, 3)])
	d.phone.show_app("Jobs")
	await t.frames(6)
	await tap("Take it")
	t.ok(not game.work.active.is_empty(), "a call can be taken on the phone")
	await t.frames(6)
	await t.pic("dev_phone_job")
	await t.key(KEY_ESCAPE)
	t.ok(d.phone.app == "", "Escape goes home first")
	await t.key(KEY_ESCAPE)
	await t.frames(30)
	t.ok(not d.phone.up and not d.busy(), "and then to the pocket")
	game.work.give_up()
	# The computer at the shop.
	await game.go_to_base()
	await t.frames(60)
	t.ok(not d.desks.is_empty(), "the shop has a computer")
	if d.desks.is_empty():
		return
	await t.pic("dev_lot")
	var pc := d.desks[0]
	game.player.global_position = pc.global_transform * Vector3(-0.1, 0, -1.25) * Vector3(1, 0, 1) + Vector3(0, pc.global_position.y - 0.74, 0)
	var to := pc.global_transform * Vector3(-0.07, 0.28, 0) - game.player.global_position - Vector3(0, Player.EYE, 0)
	game.player.face(atan2(-to.x, -to.z), atan2(to.y, Vector2(to.x, to.z).length()))
	await t.frames(20)
	await t.pic("dev_desk")
	t.ok(game.player.target == pc.seat, "it can be pointed at: %s" % [game.player.target])
	game.player.use()
	await t.frames(60)
	t.ok(d.pc == pc and game.windows.into == pc.screen, "it can be sat at")
	await t.pic("dev_pc")
	t.ok(pc.screen._over != null, "its picture is sharp: fov %.2f" % game.player.cam.fov)
	await tap("Guide")
	await t.frames(6)
	await t.pic("dev_pc_guide")
	await t.key(KEY_ESCAPE)
	await t.frames(40)
	t.ok(d.pc == null and game.player.close_up == null, "and stood up from")


## Presses the button with this on it through the glass.
func tap(text: String) -> void:
	var s := game.devices.screen()
	var l := s.root.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.is_visible_in_tree() and (b.text == text or b.tooltip_text == text))
	t.ok(not l.is_empty(), "there is a %s button" % text)
	if l.is_empty():
		return
	var at: Vector2 = (l[0] as Button).get_global_rect().get_center() / Vector2(s.logical)
	var w := s.global_transform * Vector3((at.x - 0.5) * s.size_m.x, (0.5 - at.y) * s.size_m.y, 0)
	var p := game.player.cam.unproject_position(w)
	for down: bool in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = p
		e.global_position = p
		game.devices._input(e)
		await t.frames(2)


## The city on the air: a crash, a storm and an alarm are read out, with what they were told.
func air() -> void:
	var a := game.air
	GameState.automated = false
	game.crashes.by_chance = false
	var heard := []
	a.desk.said.connect(func(c: String, who: String, text: String) -> void:
		heard.append([c, who, text])
		print("  %s | %s: %s" % [c, who, text]))
	var near: Array = game.signals.awake.filter(func(s: SignalSite) -> bool: return s.at.distance_to(game.player.global_position) < 300.0)
	var ok := false
	for i in 200:
		for s: SignalSite in near:
			ok = game.crashes.happen(s)
			if ok:
				break
		if ok:
			break
		await t.frames(20)
	t.ok(ok, "two cars meet")
	Engine.time_scale = 4.0
	var end := Time.get_ticks_msec() + 22000
	while Time.get_ticks_msec() < end and not heard.any(func(h: Array) -> bool: return h[0] == "Police" and h[1].begins_with("Unit") and "scene" in h[2].to_lower()):
		await t.get_tree().process_frame
	await t.pic("air_caption")
	t.ok(heard.any(func(h: Array) -> bool: return h[0] == "Police"), "the police hear of the crash")
	t.ok(heard.any(func(h: Array) -> bool: return h[1].begins_with("Unit")), "and a unit answers")
	t.ok(game.storms.start(game.player.global_position), "a storm")
	end = Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < end:
		await t.get_tree().process_frame
	t.ok(heard.any(func(h: Array) -> bool: return h[0] == "City works" and h[1].begins_with("Line")), "a line crew goes to the feeder")
	Engine.time_scale = 1.0
	GameState.automated = true


## A stretch at the dispatcher's console: calls answered, asked about and sent, to the end.
func console() -> void:
	var c := game.crew as DispatchTrade
	await t.frames(60)
	t.ok(c != null and c.units.size() >= 14, "units: %d" % c.units.size())
	await t.pic("disp_room")
	if not game.devices.on():
		game.windows._tab = "Console"
		game.windows.show_("tablet")
	else:
		t.ok(game.player.target != null and game.player.target.info.has("computer"), "stands before the console: %s" % [game.player.target])
		game.player.use()
		await t.frames(60)
	c._next = 1e9
	for kind: String in ["crash_rear", "crash_angle", "flash", "button", "alarm", "dark", "crash_pole", "wires", "feeder", "fire", "crash_train", "none"]:
		var call_ := c.ring_in(kind)
		await t.frames(8)
		c.answer(call_)
		await t.frames(20)
		if kind == "crash_pole":
			await t.pic("disp_call")
		if kind == "none":
			c.hang_up(call_)
			continue
		c.ask(call_, "hurt")
		var who := []
		for k: String in call_.need:
			var l := c.units.filter(func(u: DispatchTrade.Unit) -> bool: return u.kind == k and u.state in ["free", "back"])
			who.append_array(l.slice(0, int(call_.need[k])))
		c.send(call_, kind, who)
		t.ok(call_.more == "" or who.size() < 4, "%s has what it needs: %s" % [kind, call_.more])
		await t.frames(10)
		if kind == "wires":
			await t.pic("disp_sent")
		Engine.time_scale = 60.0
		var end := Time.get_ticks_msec() + 30000
		while call_ in c.calls and Time.get_ticks_msec() < end:
			if call_.step > 0 and call_.more != "":
				# An alarm with no fire goes on to the life safety people.
				c.send(call_, kind, c.units.filter(func(u: DispatchTrade.Unit) -> bool: return call_.need.has(u.kind) and u.ready()).slice(0, 1))
			await t.get_tree().process_frame
		Engine.time_scale = 1.0
		t.ok(call_ not in c.calls, "%s ends: %s" % [kind, call_.units.map(func(u: DispatchTrade.Unit) -> String: return u.name + " " + u.state)])
		if call_ not in c.calls:
			t.ok(int(call_.get("stars", 0)) >= 4, "%s is marked %s: %s" % [kind, call_.get("stars"), call_.notes])
	print("on the air: ", game.air.log.slice(0, 12).map(func(x: Dictionary) -> String: return "%s: %s" % [x.who, x.text]))
	# A second caller about the same crash.
	var a := c.ring_in("crash_rear")
	c.answer(a)
	var b := c._new("crash_rear", a.at, a.place, false)
	b.twin = a
	c.answer(b)
	c.join(b, a)
	t.ok(b.stars == 5 and is_same(c.chosen, a), "a second call is joined to the first")
	c.hang_up(a)
	t.ok(a.stars == 1, "and sending nobody to a crash is marked down")
	await t.frames(20)
	await t.pic("disp_end")
