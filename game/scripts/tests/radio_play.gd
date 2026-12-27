class_name RadioPlay
extends RefCounted
## The radio trade, played through: `radio_a` is the shop's jobs and `radio_b`, `radio_c`, `radio_d` the sites',
## each by its walk-through alone, with the crosshair and the windows' own buttons; `radio_e` is the working days,
## what goes wrong when it is done wrong, and every page in the dark and the light. `--only=kind` plays one.

var t: Node
var game: Game
var p: Player
var trade: RadioTrade
var lens: Usable                    # what stands for a part while an instrument is in the hand
var _step := {}
var _shots := {}


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	trade = game.radio
	lens = trade._lens
	game.set_process(true)


func radio_a() -> void:
	await kinds(func(k: String) -> bool: return RadioFaults.LIST[k].on == "radio")


func radio_b() -> void:
	await _third(0)


func radio_c() -> void:
	await _third(1)


func radio_d() -> void:
	await _third(2)


func _third(n: int) -> void:
	var all := RadioTrade.KINDS.keys().filter(func(k: String) -> bool: return RadioFaults.LIST[k].on != "radio")
	await kinds(func(k: String) -> bool: return all.find(k) % 3 == n and all.has(k))


func kinds(which: Callable) -> void:
	for k: String in trade.kinds():
		if GameState.args.has("only"):
			if k not in String(GameState.args.only).split("+"):
				continue
		elif not which.call(k):
			continue
		await follow(k)


## Seconds of the game's own time: a busy machine gets through fewer of them than the clock on the wall says.
func fast(seconds: float) -> void:
	Engine.time_scale = 6.0
	var gone := 0.0
	while gone < seconds:
		await t.get_tree().process_frame
		gone += t.get_process_delta_time()
	Engine.time_scale = 1.0


func follow(kind: String) -> void:
	var j := trade.make(kind)
	if GameState.args.has("site") and j.has("where"):
		for i in 40:
			if j.where == GameState.args.site:
				break
			j = trade.make(kind)
	t.ok(trade.spot(j).name != "", "%s: there is a place for it" % kind)
	Kit.reset()
	p.perch = {}
	trade.take(j)
	t.ok(not trade.fixed(), "%s: something is wrong" % kind)
	t.ok(Share.plain(j), "%s: the job can be shared with other players: %s" % [kind, j.keys()])
	t.ok(not trade.ready_to_close(), "%s: not finished before it is begun" % kind)
	var c := trade.helper
	c.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	var steps := 0
	for n in 160:
		c.refresh()
		var st: Dictionary = c.step
		if st.is_empty() or st.act[0] == "report":
			break
		if st.id != last:
			steps += 1
			if GameState.args.has("steps"):
				print("  %s: %s | %s" % [kind, st.do, Keys.fill(c.how())])
		same = same + 1 if st.id == last else 0
		last = st.id
		if same > 14:
			t.ok(false, "%s: stuck at %s: %s" % [kind, st.id, st.do])
			break
		await obey(st, kind)
		await t.frames(3)
	if game.windows.busy():
		game.windows.close()
	await fast(1.0)
	t.ok(trade.ready_to_close(), "%s: ready for the report: %s" % [kind, trade.checks()])
	if not trade.ready_to_close():
		trade.give_up()
		return
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await t.frames(2)
	if kind in ["wet_jumper", "plug_order"]:
		await t.pic("ra_%s_report" % kind)
	t.ok(press("", kind), "%s: the cause can be picked" % kind)
	var got := {}
	trade.finished.connect(func(r: Dictionary) -> void: got.merge(r), CONNECT_ONE_SHOT)
	t.ok(press("File the report"), "%s: the report can be filed" % kind)
	await t.frames(3)
	t.ok(got.get("total", 0) >= 95, "%s: the walk-through is worth full marks: %s %s" % [kind, got.get("total", 0), got.get("notes", [])])
	print("  %s at %s: %s marks, %d steps, %d of %d minutes" % [kind, j.spot, got.get("total", 0), steps, int(got.get("minutes", 0)), j.limit])
	if kind in ["wet_jumper", "plug_order"]:
		await t.pic("ra_%s_result" % kind)
	game.windows.close()
	await t.frames(3)
	t.ok(well(), "%s: the system is as it was: %s" % [kind, trade.world.net.sites.map(func(s: RadioSite) -> Array: return s.alarms())])


func well() -> bool:
	return trade.world.net.sites.all(func(s: RadioSite) -> bool: return s.alarms().filter(func(k: String) -> bool: return k != "temp").is_empty() and s.powered()) and trade.world.net.radios.keys().all(func(n: int) -> bool: return trade.world.net.differences(n).is_empty() and not trade.world.net.radios[n].dead)


func press(text: String, id := "") -> bool:
	for b: Button in game.windows._root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (id != "" and (b.get_meta("id", "") == id or b.get_meta("cause", "") == id) or id == "" and b.text == text):
			if b.toggle_mode:
				b.button_pressed = true
			else:
				b.pressed.emit()
			return true
	return false


func obey(st: Dictionary, kind: String) -> void:
	_step = st
	var c := trade.helper
	var verb: String = st.act[0]
	if game.windows.busy():
		game.windows.close()
		await t.frames(2)
	Kit.tool = {"second": "keys", "meter": "meter"}.get(verb, "hands")
	match verb:
		"drive": await trade.go_to(trade.active)
		"read": c.go_on()
		"wait": await fast(3.0)
		"phone":
			game.windows._tab = "Phone"
			game.windows.show_("tablet")
			await t.frames(2)
			t.ok(press("", st.act[1]), "%s: the phone has: %s" % [kind, st.act[1]])
			await t.frames(2)
			game.windows.close()
		"fetch":
			t.ok(game.truck.global_position.distance_to(p.global_position) < 120.0, "%s: the van is near" % kind)
			game.truck.bins[0].act.call()
			t.ok(game.windows.open_ == "bins", "the van's shelves open")
			game.windows.close()
			t.ok(Kit.load_up(st.id.trim_prefix("get_")), "%s: takes a %s" % [kind, st.id])
		"down":
			p.perch.lower.call()
			await t.frames(3)
		"bench":
			if await aim(st) == null:
				return
			p.use()
			await t.frames(3)
			t.ok(game.windows.open_ == "bench" and is_instance_valid(trade._bench), "%s: the laptop opens" % kind)
			var b := trade._bench
			match st.act[2]:
				"Recover":
					t.ok(press("Recover"), "recovery can be started")
					await t.frames(2)
				"Read": t.ok(press("Read"), "%s: the radio can be read" % kind)
				"Write":
					if b.copy.is_empty():
						press("Read")
						await t.frames(2)
					for d in b.wrong():
						if d.page != "Talkgroups":
							b.change(d.field, d.wants.duplicate(true) if d.wants is Array or d.wants is Dictionary else d.wants)
						else:
							b.show_page("Talkgroups")
							await t.frames(2)
							press("Load the standard list")
							await t.frames(2)
							break
					b.show_page(b.page)
					t.ok(b.wrong().is_empty(), "%s: it can all be corrected: %s" % [kind, b.wrong()])
					if shot("bench"):
						await t.pic("ra_bench")
					t.ok(press("Write"), "%s: it can be written" % kind)
					await t.frames(2)
			var end := Time.get_ticks_msec() + 9000
			Engine.time_scale = 6.0
			while is_instance_valid(b) and b.busy != "" and Time.get_ticks_msec() < end:
				await t.get_tree().process_frame
			Engine.time_scale = 1.0
			await t.frames(2)
			game.windows.close()
		"climb":
			if await aim(st) == null:
				return
			p.use()
			await t.frames(3)
			if shot("ladder"):
				await t.pic("ra_ladder")
			t.ok(press("", st.act[1]), "%s: the ladder goes to %s" % [kind, st.act[1]])
			await t.frames(6)
			if shot("up_" + st.act[1]):
				await t.pic("ra_up_%s" % st.act[1])
		"use", "hold", "second", "meter", "look":
			var u := await aim(st)
			if u == null:
				return
			if shot("%s_%s" % [verb, u.part]) and GameState.args.has("pics"):
				await t.pic("ra_%s_%s" % [verb, u.part])
			match verb:
				"hold":
					t.ok(u.second.is_valid() and Usable.say(u.second_hint) != "", "%s: there is longer work to do at: %s" % [kind, st.do])
					if u.second.is_valid():
						u.second.call()
				"meter": t.ok(p.reading != "", "%s: the meter reads something at: %s" % [kind, st.do])
				"look": pass
				_:
					t.ok(u.act.is_valid(), "%s: something can be done: %s (%s)" % [kind, st.do, Usable.say(u.hint)])
					p.use()
					await t.frames(3)
					if verb == "second":
						t.ok(game.windows.open_ == "bench", "%s: the test set opens" % kind)
						if shot("set_" + trade._bench.page):
							await t.pic("ra_set_%s" % trade._bench.page)
						game.windows.close()
			await fast(0.8)


func shot(k: String) -> bool:
	if _shots.has(k):
		return false
	_shots[k] = true
	return true


func right(u: Usable) -> bool:
	var at: Usable = _step.at
	return u == at or u == lens and u.part == at.part and u.info.get("of") == at.info.get("of")


## Stands somewhere a person could, and points at it.
func aim(st: Dictionary) -> Usable:
	if not is_instance_valid(st.at):
		t.ok(false, "%s has a place" % st.do)
		return null
	var at: Vector3 = st.at.global_position
	if not p.perch.is_empty():
		var d := at - p.cam.global_position
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.frames(3)
		p._find()
		if p.target != null and right(p.target):
			return p.target
		t.ok(false, "cannot reach it from the ladder: %s, %.1f m, sees %s" % [st.do, d.length(), p.target.label if p.target else p.target_far])
		return null
	var space := p.get_world_3d().direct_space_state
	var c := CapsuleShape3D.new()
	c.radius = 0.26
	c.height = 1.7
	for r: float in [1.3, 0.9, 1.7, 2.1, 0.6, 2.6, 3.2]:
		for i in 16:
			var q := at + Vector3(cos(i * TAU / 16.0) * r, 0, sin(i * TAU / 16.0) * r)
			for top: float in [0.5, 1.6, -0.6]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, top, 0), q - Vector3(0, 4.5, 0), 1))
				if hit.is_empty() or hit.normal.y < 0.7:
					continue
				var s := PhysicsShapeQueryParameters3D.new()
				s.shape = c
				s.transform = Transform3D(Basis.IDENTITY, hit.position + Vector3(0, 0.98, 0))
				s.collision_mask = 3
				if not space.intersect_shape(s, 1).is_empty():
					continue
				for low: bool in [false, true]:
					p.global_position = hit.position + Vector3(0, 0.05, 0)
					p.velocity = Vector3.ZERO
					p.low = low
					p._eye = 0.95 if low else Player.EYE
					p._blend = 1.0
					var eye := p.global_position + Vector3(0, p._eye, 0)
					p.target = null
					p.aim(eye, (at - eye).normalized())
					if p.target == null or not right(p.target):
						continue
					await t.frames(2)
					var d := at - p.cam.global_position
					p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
					await t.frames(2)
					p._find()
					if p.target != null and right(p.target):
						return p.target
	t.ok(false, "cannot point at it: %s" % st.do)
	if shot("lost_" + st.id):
		p.global_position = at + Vector3(0.9, -1.2, -1.4)
		var d := at - p.global_position - Vector3(0, Player.EYE, 0)
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.pic("ra_lost_%s" % st.id)
	return null


# ---------------------------------------------------------------- the rest

func radio_e() -> void:
	await wrong()
	await days()
	await pages()


## The careless way costs what it should.
func wrong() -> void:
	var j := trade.make("wet_jumper")
	trade.take(j)
	await trade.go_to(j)
	var a := trade.art()
	t.ok(a.work("ladder", "climb") != "" and p.perch.is_empty(), "nobody climbs to antennas that send")
	t.ok(a.work("jumper", "replace") != "" and not trade.fixed(), "a part has to be in the bag to be fitted")
	a.work("breaker", "turn")
	t.ok(trade.did("blame") == 1, "a site off the air untold is held against you")
	a.work("breaker", "turn")
	a.work("breaker", "turn")
	t.ok(trade.did("blame") == 1, "but once")
	Kit.reset()
	Kit.load_up("r_arrestor")
	a.work("arrestor_tx", "replace")
	t.ok(trade.did("waste") == 1 and trade.did("blind") == 1, "a good part changed without measuring is noted")
	trade.climb_to(a, "jumper")
	await t.frames(4)
	t.ok(p.global_position.y > a.site.pos.y + 3.0, "up the tower")
	trade.give_up()
	t.ok(p.perch.is_empty() and well() and a.site.powered(), "giving up brings you down and the site back")
	# The dispatcher speaks through the system.
	var net := trade.world.net
	t.ok(trade.world.units.size() >= 6, "the crews have radios: %d" % trade.world.units.size())
	var heard: Array = []
	game.air.desk.sent.connect(func(tx: Dictionary) -> void: heard.append(tx))
	t.ok(game.air.desk.radio_check(trade.world.units.keys()[0]), "dispatch answers a radio check")
	await fast(12.0)
	t.ok(not heard.is_empty(), "and it goes out: %d" % heard.size())
	var here := p.global_position
	var t0 := Time.get_ticks_usec()
	t.ok(game.air.reach.is_valid() and float(game.air.reach.call(here, "Police")) > 0.7, "a radio in the city hears it well: %.2f" % game.air.reach.call(here, "Police"))
	print("  one answer takes %d us" % (Time.get_ticks_usec() - t0))
	var by := net.site("southwest").pos + Vector3(60, 1.5, 60)
	t.ok(float(game.air.reach.call(by, "Fire")) > 0.7, "and beside a site")
	net.site("southwest").rec.control.on = false
	net.refresh()
	await fast(4.0)
	t.ok(float(game.air.reach.call(by, "Fire")) == 0.0, "but not when that site stands alone")
	net.site("southwest").rec.control.on = true
	net.refresh()
	for s in net.sites:
		s.rec.power.breaker = false
	net.refresh()
	var c := trade.world.check(trade.world.units.values()[0], p.global_position)
	await fast(4.0)
	t.ok(float(game.air.reach.call(p.global_position, "Police")) == 0.0, "with every site down the air is dead")
	t.ok(not c.ok, "with every site down nobody answers: %s" % c.say)
	for s in net.sites:
		s.rec.power.breaker = true
	net.refresh()
	# A cable pulled in the middle of a write.
	j = trade.make("plug_nac")
	trade.take(j)
	await trade.go_to(j)
	await t.frames(5)
	t.ok(is_instance_valid(trade.shop), "the radio is on the bench")
	if is_instance_valid(trade.shop):
		trade._shop("laptop", "open")
		await t.frames(2)
		press("Read")
		await t.frames(2)
		press("Write")
		await t.frames(4)
		game.windows.close()
		await t.frames(2)
		t.ok(net.radios[j.target].dead and trade.did("blame") == 1, "a broken write kills the radio, and it is held against you")
	trade.give_up()
	t.ok(well(), "and all is well again")


func days() -> void:
	# Kept in memory, so that nothing of a test is ever written where a player's careers are.
	Saves.away = {}
	GameState.args.saves = "1"
	trade.begin("new")
	t.ok(trade.open.size() == 3 and trade.on(), "a new career has calls: %d" % trade.open.size())
	t.ok(trade.open.all(func(j: Dictionary) -> bool: return int(RadioTrade.KINDS[j.kind][4]) == 0), "easy ones at first")
	Kit.stock.r_jumper = 0
	trade.order("r_jumper", true)
	game.pass_time(100.0)
	t.ok(Kit.stock.r_jumper == 2, "the courier has been")
	for i in 5:
		var j: Dictionary = trade.open[0]
		trade.take(j)
		await t.frames(2)
		var r := trade.close(j.kind)
		t.ok(r.has("total"), "%s closed" % j.kind)
		trade.fill()
	t.ok(trade.level() == 1 and well(), "five calls make a technician: level %d" % trade.level())
	game.windows._day_done(trade.clock_out())
	await t.frames(3)
	trade.morning()
	game.windows.close()
	var was := {"money": trade.money, "done": trade.done_count, "now": trade.now}
	trade.save()
	trade.money = 1.0
	trade.done_count = 0
	Kit.reset()
	t.ok(trade.restore() and is_equal_approx(trade.money, was.money) and trade.done_count == was.done and absf(trade.now - was.now) < 0.01, "a career is kept and comes back")
	t.ok(Saves.away.has(trade.file().get_file()), "and it was kept in memory only")
	GameState.args.erase("saves")
	Saves.away = null


func pages() -> void:
	var w := game.windows
	var show := func(name_: String) -> void:
		await t.frames(3)
		await t.pic(name_)
		var room: Rect2 = t.get_viewport().get_visible_rect().grow(1.0)
		t.ok(t.get_viewport().gui_get_focus_owner() != null, "%s: the keyboard has a place to start" % name_)
		for b: Control in w._root.find_children("*", "PanelContainer", true, false) + w._root.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not t._scrolled(b):
				t.ok(room.encloses(b.get_global_rect()), "%s: %s is on the screen, %s" % [name_, b.get("text") if b is Button else b.name, b.get_global_rect()])
	trade.fill()
	for mode: String in ["dark", "light"]:
		GameState.colours = 1 if mode == "dark" else 2
		GameState.save_settings()
		w._asked = "radio"
		w.show_("title")
		await show.call("ra_%s_trade" % mode)
		w._asked = ""
		w.show_("title")
		await show.call("ra_%s_front" % mode)
		w.show_("lessons")
		await show.call("ra_%s_lessons" % mode)
		for x: String in trade.tabs():
			w._tab = x
			w.show_("tablet")
			await show.call("ra_%s_%s" % [mode, x.to_lower()])
		w.show_("bins")
		await show.call("ra_%s_bins" % mode)
		trade.take(trade.make("tower_light"))
		for x: String in ["Jobs", "Phone", "Sites"]:
			w._tab = x
			w.show_("tablet")
			await show.call("ra_%s_job_%s" % [mode, x.to_lower()])
		trade._ladder(trade.art())
		await show.call("ra_%s_ladder" % mode)
		trade._show(RadioBench.for_site(trade.world.net, "northwest", "sweep"))
		await show.call("ra_%s_bench" % mode)
		w.close()
		trade.give_up()
	GameState.ui_scale = 1.3
	GameState.save_settings()
	trade.take(trade.make("door_lock"))
	w._tab = "Phone"
	w.show_("tablet")
	await show.call("ra_large_phone")
	trade._show(RadioBench.for_site(trade.world.net, "northwest", "distance"))
	await show.call("ra_large_bench")
	GameState.ui_scale = 1.0
	GameState.colours = 0
	GameState.save_settings()
	w.close()
	trade.give_up()


# ---------------------------------------------------------------- pictures

## `radio_look`: the shop, the yard and the five sites, for looking at.
func radio_look() -> void:
	var cam := Camera3D.new()
	cam.fov = 62.0
	t.add_child(cam)
	game.hud.visible = false
	var view := func(from: Vector3, to: Vector3, name_: String) -> void:
		cam.current = true
		cam.look_at_from_position(from, to)
		await t.frames(20)
		await t.pic("ra_look_" + name_)
	for k: String in ["plug_order", "car_whip", "car_fuse"]:
		var j := trade.make(k)
		trade.take(j)
		await trade.go_to(j)
		await t.frames(20)
		if is_instance_valid(trade.shop):
			var s := trade.shop
			if k == "plug_order":
				await view.call(s.to_global(Vector3(0.9, 0.75, -1.5)), s.to_global(Vector3(-0.1, 0.05, 0.3)), "bench")
			else:
				await view.call(s.to_global(Vector3(1.3, 1.6, s.length / 2.0 + 1.6)), s.to_global(Vector3(0, 0.9, s.length / 2.0)), k)
				await view.call(s.to_global(Vector3(4.5, 1.9, s.length / 2.0 + 5.0)), s.to_global(Vector3(0, 0.9, 0)), k + "_far")
		trade.give_up()
	for s in trade.world.net.sites:
		var a: SiteArt = trade.world.sites[s.id]
		await game._travel(s.title, trade.world.entrance(s.id), true, trade.world.parking.bind(s.id))
		await fast(3.0)
		if s.kind == "roof":
			var d := trade.world.stairs
			await view.call(d.street + d.face * 6.0 + Vector3(2.5, 1.7, 1.5), d.street + Vector3(0, 1.5, 0), "street_door")
			await view.call(d.street + d.face * 38.0 + Vector3(12, 3.0, 8), s.pos, "street_far")
			await view.call(a.to_global(Vector3(-2.0, 2.4, -6.5)), a.to_global(Vector3(-7.5, 1.4, 0)), "stairhead")
			await view.call(a.to_global(Vector3(-12.0, 5.0, -9.0)), a.to_global(Vector3(0, 2.0, 0)), "roof")
			continue
		await view.call(a.to_global(Vector3(6.0, 2.2, -SiteArt.LOT - 24.0)), a.to_global(Vector3(0, 3.5, 0)), s.id)
		await view.call(a.to_global(Vector3(-2.0, 1.7, -SiteArt.LOT - 3.0)), a.to_global(Vector3(0.6, 0.0, -SiteArt.LOT - 18.0)), s.id + "_way")
	cam.queue_free()
	t.ok(true, "looked")
