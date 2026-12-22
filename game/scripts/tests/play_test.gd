extends Node
## Plays through calls the way a person would: aims the crosshair at things from where a person can
## stand, uses them, and takes pictures on the way. Run with --auto=<step list> (all when empty).

var game: Game
var fails := 0
var checks := 0
var p: Player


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
	if part == "title":
		await game.title()
		await pic("title")
	else:
		await game.begin("practice")
		await call("_" + part)
	print("play %s: %d checks, %d failed, fps %d" % [part, checks, fails, Engine.get_frames_per_second()])
	get_tree().quit(1 if fails else 0)


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func pic(name_: String) -> void:
	await frames(12)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://../.tmp/a/p_%s.jpg" % name_, 0.9)


func fast(seconds: float) -> void:
	for i in int(seconds * 10.0):
		game.signals.step()
		game.jobs._ok_t += 0.1 if game.jobs.active.get("site") and game.jobs.active.site.cab.healthy() else -999.0
		game.jobs._ok_t = maxf(0.0, game.jobs._ok_t)
		if i % 40 == 0:
			await get_tree().process_frame


func call_out(kind: String, want := "") -> SignalSite:
	for s in game.signals.sites:
		if Jobs.suits(kind, s) and (want == "" or s.d.cabinet.kind == want) and s.d.style != "post":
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
	game.windows._tab = "Calls"
	game.windows.show_("tablet")
	await pic(kind + "_report")
	var r := game.jobs.close(kind)
	game.windows._result(r)
	await pic(kind + "_result")
	print(kind, " scored ", r.total, " ", r.notes)
	ok(r.total >= 95, "%s done well scores %d" % [kind, r.total])
	game.windows.close()


func _board() -> void:
	await pic("arrive")
	for t: String in ["Calls", "Map", "Field guide"]:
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
		cab(s)._try_police()
		cab(s).set_open(true, true)
		await frames(30)
		await pic("open_" + kind)
		await _reach_all(s, kind, cab(s).find_children("*", "StaticBody3D", true, false).filter(func(n: Node) -> bool: return n is Usable and n not in police), seen)
		print(kind, ": ", seen.size(), " things: ", ", ".join(seen.keys()).left(900))
		cab(s).set_open(false, true)
		game.jobs.give_up()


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
	var had := FileAccess.file_exists(Jobs.FILE)
	if had:
		print("a career is saved here already: left alone")
	else:
		game.jobs.money = 4321.0
		game.jobs.done_count = 5
		game.jobs.save()
		game.jobs.money = 0.0
		ok(game.jobs.restore() and game.jobs.money == 4321.0 and game.jobs.done_count == 5, "a career comes back")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Jobs.FILE))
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
	var low := 999.0
	for i in 240:
		game.truck.drive(1.0 / 60.0, 1.0, 0.0, false)
		await get_tree().physics_frame
		low = minf(low, Engine.get_frames_per_second())
		if i == 150:
			await pic("drive")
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
