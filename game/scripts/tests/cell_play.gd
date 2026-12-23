class_name CellPlay
extends RadioPlay
## The cell technician's trade, played through: `cell`, `cell_b`, `cell_c` and `cell_d` play every kind by its
## walk-through alone; `cell_e` is careless work, the bars on the phone, a working day and every page.
## `--only=kind` plays one, `--site=water` at one site.

const PARTS := {"cell": ["small_breaker", "small_modem", "breaker", "filter", "vswr"], "cell_b": ["fan", "gen_fuel", "gen_battery", "pim"], "cell_c": ["rectifier", "battery", "gps", "tilt"], "cell_d": ["audit", "fibre_dirty", "fibre_cut", "radio"]}

var cell: CellTrade


func _init(test: Node) -> void:
	super(test)
	cell = game.cell
	lens = cell._lens



func _play(part: String) -> void:
	var list: Array = String(GameState.args.only).split("+") if GameState.args.has("only") else PARTS[part]
	for k: String in list:
		await follow(k)


func call_part(part: String) -> void:
	if PARTS.has(part):
		await _play(part)
	elif part == "cell_e":
		await careless()
		await working_days()
		await every_page()
	else:
		await look()


func follow(kind: String) -> void:
	var j := cell.make(kind)
	t.ok(cell.spot(j).name != "", "%s: there is a place for it" % kind)
	Kit.reset()
	p.perch = {}
	cell.take(j)
	t.ok(not cell.fixed(), "%s: something is wrong" % kind)
	t.ok(Share.plain(j), "%s: the job can be shared with other players: %s" % [kind, j.keys()])
	t.ok(not cell.ready_to_close(), "%s: not finished before it is begun" % kind)
	var c := cell.helper
	c.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	var steps := 0
	for n in 120:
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
		if same > 10:
			t.ok(false, "%s: stuck at %s: %s" % [kind, st.id, st.do])
			break
		await obey(st, kind)
		await t.frames(3)
	if game.windows.busy():
		game.windows.close()
	t.ok(cell.ready_to_close(), "%s: ready for the report: %s" % [kind, cell.checks()])
	if not cell.ready_to_close():
		cell.give_up()
		return
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await t.frames(2)
	if kind != "audit":
		t.ok(press("", kind), "%s: the cause can be picked" % kind)
	var got := {}
	cell.finished.connect(func(r: Dictionary) -> void: got.merge(r), CONNECT_ONE_SHOT)
	t.ok(press("File the report"), "%s: the report can be filed" % kind)
	await t.frames(3)
	t.ok(got.get("total", 0) >= 95, "%s: the walk-through is worth full marks: %s %s" % [kind, got.get("total", 0), got.get("notes", [])])
	print("  %s at %s: %s marks, %d steps, %d of %d minutes" % [kind, j.spot, got.get("total", 0), steps, int(got.get("minutes", 0)), j.limit])
	game.windows.close()
	await t.frames(3)
	t.ok(all_well(), "%s: the network is as it was: %s" % [kind, cell.world.net.sites.map(func(s: RadioSite) -> Array: return s.alarms())])


func all_well() -> bool:
	return cell.world.net.sites.all(func(s: RadioSite) -> bool: return s.alarms().is_empty() and CellSite.SECTORS.all(func(k: String) -> bool: return (s as CellSite).sending(k))) and (cell.world.net as CellNet).small.all(func(c: Dictionary) -> bool: return c.breaker and c.modem)


func obey(st: Dictionary, kind: String) -> void:
	_step = st
	var verb: String = st.act[0]
	if game.windows.busy():
		game.windows.close()
		await t.frames(2)
	Kit.tool = {"second": "keys", "lock": "keys", "meter": "meter"}.get(verb, "hands")
	match verb:
		"drive": await cell.go_to(cell.active)
		"phone":
			game.windows._tab = "Phone"
			game.windows.show_("tablet")
			await t.frames(2)
			t.ok(press("", st.act[1]), "%s: the phone has: %s" % [kind, st.act[1]])
			await t.frames(2)
			game.windows.close()
		"fetch":
			t.ok(game.truck.global_position.distance_to(p.global_position) < 130.0, "%s: the van is near" % kind)
			game.truck.bins[0].act.call()
			t.ok(game.windows.open_ == "bins", "the van's shelves open")
			game.windows.close()
			t.ok(Kit.load_up(st.id.trim_prefix("get_")), "%s: takes a %s" % [kind, st.id])
		"down":
			p.perch.lower.call()
			await t.frames(3)
		"climb", "lock":
			if await aim(st) == null:
				return
			p.use()
			await t.frames(3)
			if shot(verb):
				await t.pic("ce_" + verb)
			t.ok(press("", st.act[1]), "%s: there is a button for %s" % [kind, st.act[1]])
			await t.frames(6)
			if verb == "climb":
				t.ok(not p.perch.is_empty(), "%s: up the tower" % kind)
				await t.pic("ce_up_%s" % kind)
			elif shot("locked"):
				await t.pic("ce_locked")
			game.windows.close()
		"use", "hold", "second", "meter":
			var u := await aim(st)
			if u == null:
				return
			if GameState.args.has("pics") and shot("%s_%s" % [verb, u.part]):
				await t.pic("ce_%s_%s_%s" % [kind, verb, u.part])
			match verb:
				"hold":
					t.ok(u.second.is_valid() and Usable.say(u.second_hint) != "", "%s: there is longer work to do at: %s" % [kind, st.do])
					if u.second.is_valid():
						u.second.call()
				"meter": t.ok(p.reading != "", "%s: the meter reads something at: %s" % [kind, st.do])
				_:
					t.ok(u.act.is_valid(), "%s: something can be done: %s (%s)" % [kind, st.do, Usable.say(u.hint)])
					p.use()
					await t.frames(3)
					if verb == "second":
						t.ok(game.windows.open_ == "laptop", "%s: the laptop opens" % kind)
						game.windows.close()
			await fast(0.8)


# ---------------------------------------------------------------- the rest

func careless() -> void:
	var net := cell.world.net as CellNet
	t.ok(net.sites.size() == 8 and net.small.size() >= 20, "the network is there: %d sites, %d small cells" % [net.sites.size(), net.small.size()])
	# What a phone gets over the city.
	var counts := [0, 0, 0, 0, 0]
	var t0 := Time.get_ticks_usec()
	for x in 20:
		for z in 20:
			var at := Vector3(-4000.0 + x * 420.0, 0, -4000.0 + z * 420.0)
			at.y = net.height_at(at.x, at.z) + 1.5
			counts[net.phone(at).bars] += 1
	print("  bars over the city: %s, one answer takes %d us" % [counts, (Time.get_ticks_usec() - t0) / 400])
	t.ok(counts[4] + counts[3] > 140 and counts[0] < 60, "most of the city has bars: %s" % [counts])
	var c := net.cell("ridge")
	# On the ground there, which falls away from the site: in the air over it a phone would see the next tower.
	var by := c.pos + Vector3(200, 0, 200)
	by.y = net.height_at(by.x, by.z) + 1.5
	var was: Dictionary = net.phone(by)
	c.rec.link.break_m = 5.0
	var now: Dictionary = net.phone(by)
	t.ok(was.bars == 4 and was.site == "ridge" and now.bars < was.bars, "a site that is down takes the bars away: %s, then %s" % [was, now])
	c.rec.link.break_m = 0.0
	var s: Dictionary = net.small[0]
	by = s.at + Vector3(12, 1.5, 0)
	t.ok(net.phone(by).sector == s.id, "beside a small cell the phone uses it")
	s.modem = false
	t.ok(net.phone(by).sector != s.id, "and not when it is dead")
	s.modem = true
	# The wrong way up a tower.
	var j := cell.make("vswr")
	cell.take(j)
	await cell.go_to(j)
	var a := cell.art()
	var stop: String = "sector_" + j.sector
	t.ok(a.work("ladder", "climb") != "" and p.perch.is_empty() and not game.windows.busy(), "nobody climbs without a harness")
	a.work("ladder", "gear")
	a.work("ladder", "gear")
	t.ok(j.info.harness and j.info.monitor, "harness and monitor are on")
	t.ok(not cell.climb_to(a, stop) and p.perch.is_empty() and cell.did("blame") == 0, "the monitor turns you back from a live antenna")
	j.info.monitor = false
	t.ok(cell.climb_to(a, stop) and cell.did("blame") == 2, "without it you stand in the beam, and it is held against you")
	t.ok(a.work("jumper_" + j.sector, "replace") != "" and not cell.fixed(), "a jumper with power in it stays on")
	cell.lock(a, j.sector)
	t.ok(cell.did("blame") == 3 and not a.cell.sending(j.sector), "a sector locked untold is held against you")
	t.ok(a.work("jumper_" + j.sector, "replace") != "", "a part has to be in the bag to be fitted")
	Kit.reset()
	Kit.load_up("c_jumper")
	a.work("jumper_" + j.sector, "replace")
	t.ok(cell.fixed() and not cell.proved(), "fitted, and not yet proved")
	game.windows.close()
	cell.give_up()
	t.ok(p.perch.is_empty() and all_well(), "giving up brings you down and the site back")


func working_days() -> void:
	# Kept in memory, so that nothing of a test is ever written where a player's careers are.
	Saves.away = {}
	GameState.args.saves = "1"
	cell.begin("new")
	t.ok(cell.open.size() == 3 and cell.open.all(func(j: Dictionary) -> bool: return int(CellTrade.KINDS[j.kind][4]) == 0), "a new career has easy calls")
	for i in 4:
		var j: Dictionary = cell.open[0]
		cell.take(j)
		await t.frames(2)
		t.ok(cell.close(j.kind).has("total"), "%s closed" % j.kind)
		cell.fill()
	t.ok(cell.level() == 1 and all_well(), "four calls make a technician")
	var was := cell.money
	cell.save()
	cell.money = 1.0
	Kit.reset()
	t.ok(cell.restore() and is_equal_approx(cell.money, was), "a career is kept and comes back")
	t.ok(Saves.away.has(cell.file().get_file()), "and it was kept in memory only")
	GameState.args.erase("saves")
	Saves.away = null
	cell.begin("practice")


func every_page() -> void:
	var w := game.windows
	var show := func(name_: String) -> void:
		await t.frames(3)
		await t.pic(name_)
		var room: Rect2 = t.get_viewport().get_visible_rect().grow(1.0)
		for b: Control in w._root.find_children("*", "PanelContainer", true, false) + w._root.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not t._scrolled(b):
				t.ok(room.encloses(b.get_global_rect()), "%s: %s is on the screen, %s" % [name_, b.get("text") if b is Button else b.name, b.get_global_rect()])
	for mode: String in ["dark", "light"]:
		GameState.colours = 1 if mode == "dark" else 2
		GameState.save_settings()
		w._asked = "cell"
		w.show_("title")
		await show.call("ce_%s_trade" % mode)
		w._asked = ""
		w.show_("title")
		await show.call("ce_%s_front" % mode)
		w.show_("lessons")
		await show.call("ce_%s_lessons" % mode)
		var j := cell.make("fibre_dirty")
		cell.take(j)
		for x: String in cell.tabs():
			w._tab = x
			w.show_("tablet")
			await show.call("ce_%s_%s" % [mode, x.to_lower()])
		(cell.pages as CellPages).laptop(cell.art())
		await show.call("ce_%s_laptop" % mode)
		w.close()
		cell.give_up()
	GameState.colours = 0
	GameState.save_settings()


# ---------------------------------------------------------------- pictures

## `cell_look`: the sites from outside, the cabinets open, a sector close by, and a small cell.
func look() -> void:
	var cam := Camera3D.new()
	cam.fov = 62.0
	t.add_child(cam)
	game.hud.visible = false
	var view := func(from: Vector3, to: Vector3, name_: String) -> void:
		cam.current = true
		cam.look_at_from_position(from, to)
		await t.frames(20)
		await t.pic("ce_look_" + name_)
	for id: String in String(GameState.args.get("site", "north+west+mill+water+s1+s8")).split("+"):
		await game._travel(cell.world.title(id), cell.world.entrance(id), true, cell.world.parking.bind(id))
		await fast(2.0)
		await t.frames(10)
		if cell.world.cells.has(id):
			var c: SmallCell = cell.world.cells[id]
			await view.call(c.to_global(Vector3(2.6, 1.9, -4.2)), c.to_global(Vector3(0, 2.2, 0)), id)
			c.open = true
			c.refresh()
			await view.call(c.to_global(Vector3(0.25, 1.6, -1.1)), c.to_global(Vector3(0, 1.36, 0)), id + "_open")
			c.restore()
			continue
		var a: CellArt = cell.world.sites[id]
		var h := a.foot + Vector3(0, a.site.tower, 0)
		await view.call(a.to_global(Vector3(9.0, 2.4, -26.0)), a.to_global(Vector3(-0.5, 9.0, 0)), id)
		a.work("cab_r", "swing")
		a.work("cab_p", "swing")
		await fast(3.0)
		await view.call(a.to_global(Vector3(3.6, 1.75, -2.3)), a.to_global(Vector3(3.85, 1.2, 0.5)), id + "_cabinets")
		await view.call(a.to_global(Vector3(3.15, 1.55, -0.65)), a.to_global(Vector3(3.15, 1.35, 0.5)), id + "_radio")
		await view.call(a.to_global(Vector3(4.62, 1.55, -0.65)), a.to_global(Vector3(4.62, 1.25, 0.5)), id + "_power")
		await view.call(a.to_global(Vector3(-0.5, 2.2, -4.5)), a.to_global(a.foot + Vector3(0, 1.4, 0)), id + "_foot")
		await view.call(a.to_global(h + Vector3(7, 4, -7)), a.to_global(h - Vector3(0, 2.5, 0)), id + "_top")
		await view.call(a.to_global(a.eyes.a), a.to_global(a.stops.sector_a + Vector3(0, -0.4, 0)), id + "_sector")
		a.restore()
	cam.queue_free()
	t.ok(true, "looked")
