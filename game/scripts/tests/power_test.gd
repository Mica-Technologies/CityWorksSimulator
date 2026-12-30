class_name PowerTest
extends RefCounted
## The power company, played through by its walk-throughs alone, with the crosshair and the windows' own
## buttons: `power` to `power_d` every kind of call to a hundred, `power_e` what goes wrong when the order is
## wrong, a career with its changed lights, an outage on the map, and the pages in the dark and the light.
## `power_look` only takes pictures of the work from outside.

const PARTS := {
	"power": ["light_lamp", "light_day", "light_fuse", "light_cycle", "light_ballast", "light_driver"],
	"power_b": ["light_violet", "light_led", "light_street", "light_block", "light_move", "light_down", "squirrel"],
	"power_c": ["tx_dead", "tx_over", "neutral", "tree", "recloser", "tie"],
	"power_d": ["wire_down", "pole_hit", "cable", "vault", "station_fan"],
}

var t: Node
var game: Game
var p: Player
var w: PowerTrade
var _step := {}


func _init(test: Node) -> void:
	t = test
	game = t.game
	p = t.p
	w = game.power
	if GameState.args.has("seed"):
		w._rng.seed = int(GameState.args.seed)
	game.set_process(true)
	w.finished.connect(func(r: Dictionary) -> void: _last = r)


func run(part: String) -> void:
	if part == "power_street":
		await street_pictures()
		return
	if part == "power_look":
		await pictures()
		return
	if part == "power_e":
		await wrong_order()
		await half_a_street()
		_on_the_sun()
		await outage()
		await days()
		await pages()
		return
	for k: String in PARTS[part]:
		if GameState.args.has("only") and GameState.args.only != k:
			continue
		for n in int(GameState.args.get("times", 1)):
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
	if GameState.args.has("night"):
		game.signals.clock = 21.5 * 3600.0
	var j := w.make(kind)
	t.ok(w.spot(j).name != "", "%s: there is a place for it" % kind)
	if w.spot(j).name == "":
		return
	Kit.reset()
	w.take(j)
	t.ok(not w.ready_to_close(), "%s: not finished before it is begun" % kind)
	w.helper.turn(true)
	await t.frames(4)
	var last := ""
	var same := 0
	var n := 0
	while n < (400 if kind == "light_street" else 140):
		n += 1
		w.helper.refresh()
		var st: Dictionary = w.helper.step
		if st.is_empty() or st.act[0] == "report":
			break
		if GameState.args.has("steps") and st.id != last:
			print("  %s: %s | %s" % [kind, st.do, Keys.fill(w.helper.how())])
		same = same + 1 if st.id == last else 0
		last = st.id
		if same > 9:
			var q: Vector3 = st.at if st.get("at") is Vector3 else (st.at as Node3D).global_position if st.get("at") is Node3D else Vector3.ZERO
			t.ok(false, "%s: stuck at %s: %s (it %s, eye %s, truck %s, bucket %s)" % [kind, st.id, st.do, q, p.cam.global_position, game.truck.global_position, p.perch])
			break
		await obey(st, kind)
		await t.frames(3)
	if game.windows.busy():
		game.windows.close()
	await fast(0.5)
	t.ok(w.ready_to_close(), "%s: ready for the report: %s" % [kind, w.checks().filter(func(c: Array) -> bool: return not c[1])])
	if not w.ready_to_close():
		w.give_up()
		return
	game.windows._tab = "Jobs"
	game.windows.show_("tablet")
	await t.frames(2)
	if not w.alike(kind).is_empty():
		t.ok(press("", kind), "%s: the cause can be picked" % kind)
	t.ok(press("File the report"), "%s: the report can be filed" % kind)
	await t.frames(3)
	t.ok(game.windows.open_ == "result" and w.active.is_empty(), "%s: it is filed" % kind)
	var said := ""
	for l: Label in game.windows._root.find_children("*", "Label", true, false):
		if l.text.ends_with("of 100") or l.text.ends_with("/ 100") or l.text.is_valid_int():
			said = l.text
	t.ok(_last.get("total", 0) == 100, "%s: a hundred: %s" % [kind, _last])
	print("  %s: %s, %d steps, %s" % [kind, _last.get("total"), n, said])
	if kind in ["tx_dead"]:
		await t.pic("pw_result")
	game.windows.close()
	await fast(0.5)
	t.ok(range(w.grid().n_tx).all(func(i: int) -> bool: return not w.grid().is_out(i)) and w.grid().cut.is_empty() and w.grid().hidden.values().all(func(q: Array) -> bool: return q[0] == "line_arm"), "%s: the street is as it was" % kind)


var _last := {}


func press(text: String, id := "") -> bool:
	for b: Button in game.windows._root.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and (id != "" and b.get_meta("cause", "") == id or id == "" and b.text == text):
			if b.toggle_mode:
				b.button_pressed = true
			else:
				b.pressed.emit()
			return true
	return false


func obey(st: Dictionary, kind: String) -> void:
	_step = st
	var verb: String = st.act[0]
	Kit.tool = {"second": "keys", "meter": "meter"}.get(verb, "hands")
	match verb:
		"drive": await w.go_to(w.active)
		"read": w.helper.go_on()
		"wait": await fast(3.0)
		"down":
			game.truck.lower()
			await t.frames(2)
		"phone", "park":
			game.windows._tab = "Jobs"
			game.windows.show_("tablet")
			await t.frames(2)
			var what: String = "Move the truck there" if verb == "park" else w.calls()[0].hint
			t.ok(press(what), "%s: the job page has: %s" % [kind, what])
			await t.frames(3)
			while game._moving:
				await t.frames(2)
			game.windows.close()
		"fetch":
			var part: String = st.id.trim_prefix("get_")
			game.truck.bins[0].act.call()
			t.ok(game.windows.open_ == "bins", "the bins open")
			game.windows.close()
			t.ok(Kit.load_up(part), "takes a %s" % part)
		"cones":
			var u := await aim(st, st.at)
			if u:
				p.use()
				await t.frames(2)
		"bucket":
			var u := await aim(st, st.at)
			if u:
				t.ok("bucket" in Usable.say(u.hint).to_lower(), "%s: it says so: %s" % [kind, Usable.say(u.hint)])
				p.use()
				await t.frames(3)
				t.ok(game.truck.raised, "the bucket goes up")
		"use", "second", "hold", "meter":
			var u := await aim(st, st.at)
			if u == null:
				return
			if verb == "second":
				await t.frames(20)
			if verb in ["hold", "second"] and not shots.has(kind + verb) or GameState.args.has("all_pics"):
				shots[kind + verb] = true
				await t.pic("pw_%s_%s" % [kind, st.id if GameState.args.has("all_pics") else verb])
				p._find()
			if verb == "hold":
				t.ok(Usable.say(p.target.second_hint) != "", "%s: there is longer work at: %s" % [kind, st.do])
				p.target.second.call()
			elif verb == "meter":
				for i in 40:
					await t.get_tree().process_frame
					if w.did_act(st.id):
						break
				t.ok(p.reading != "", "%s: the meter reads something at: %s" % [kind, st.do])
			else:
				t.ok(Usable.say(p.target.hint) != "", "%s: it says what can be done: %s" % [kind, st.do])
				p.use()
				if w.did_act("in") or w.did_act("prove"):
					await t.frames(6)
			await fast(0.3)


var shots := {}


## Points at a thing: from the bucket, or from somewhere on the ground where a person can stand.
func aim(st: Dictionary, what: Variant) -> Usable:
	var at: Vector3 = what if what is Vector3 else what.global_position
	var fits := func() -> bool: return p.target != null and (p.target == what if what is Usable else (p.target in w.lockers))
	if not p.perch.is_empty():
		var d := at - p.cam.global_position
		p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		await t.frames(3)
		p._find()
		if fits.call():
			return p.target
		t.ok(false, "from the bucket, cannot point at it: %s (%s)" % [st.do, Usable.say(p.target.label) if p.target else "nothing"])
		return null
	var far: bool = what is Usable and what.reach > 10.0 and (what.info.high or w.act_of(st.id).get("tool", "") == "look")
	for r: float in ([6.0, 8.0, 4.0, 11.0, 14.0] if far else [1.3, 1.7, 1.0, 2.1, 2.6]):
		for i in 16:
			var q := at + Vector3(cos(i * TAU / 16.0) * r, 0, sin(i * TAU / 16.0) * r)
			var floor_ := (w.active.at as Vector3).y if not far and at.y > (w.active.at as Vector3).y - 1.0 else at.y
			q.y = game.main.world.ground(q, -999.0, at.y + (1.5 if not far or at.y < floor_ + 3.0 else 0.0))
			if q.y < -900.0:
				continue
			var s := PhysicsShapeQueryParameters3D.new()
			var c := CapsuleShape3D.new()
			c.radius = 0.26
			c.height = 1.6
			s.shape = c
			s.transform = Transform3D(Basis.IDENTITY, q + Vector3(0, 1.1, 0))
			s.collision_mask = 3
			if not p.get_world_3d().direct_space_state.intersect_shape(s, 1).is_empty():
				continue
			p.global_position = q + Vector3(0, 0.05, 0)
			p.velocity = Vector3.ZERO
			p._blend = 1.0
			var eye := q + Vector3(0, Player.EYE + 0.05, 0)
			p.target = null
			p.aim(eye, (at - eye).normalized())
			if not fits.call():
				continue
			await t.frames(2)
			var d := at - p.cam.global_position
			p.face(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
			await t.frames(2)
			p._find()
			if fits.call():
				return p.target
	t.ok(false, "cannot point at it: %s" % st.do)
	return null


# ---------------------------------------------------------------- the rest

## Taking hold of a line that nobody has tested.
func wrong_order() -> void:
	w.take(w.make("tx_dead"))
	await w.go_to(w.active)
	await fast(2.0)
	t.ok(w.things.has("can"), "the scene is there")
	for a: String in ["see", "take"]:
		w.do(w.act_of(a))
	Kit.load_up("can_25")
	w.do(w.act_of("down"))
	t.ok(not w.did_act("down") and p._stun > 0.0, "it throws you back")
	t.ok(w.active.deeds.any(func(d: Array) -> bool: return d[0] == "blame" and d[1][0] == PowerTrade.SHOCK), "and it is on the record")
	await t.pic("pw_shock")
	await fast(3.0)
	var ids := ["ppe", "tester", "apart", "test", "ground", "down", "up"]
	for a: String in ids:
		w.do(w.act_of(a))
	Kit.load_up("link_10")
	for a: String in ["link", "shut", "volts", "tell"]:
		w.do(w.act_of(a))
	t.ok(w.ready_to_close(), "it can still be finished: %s" % [w.checks()])
	var r := w.close("tx_dead")
	t.ok(r.stars <= 2, "with two stars at the most: %d, %d" % [r.stars, r.total])
	# Given up half way, the street is whole again.
	w.take(w.make("pole_hit"))
	await w.go_to(w.active)
	await fast(2.0)
	t.ok(not w.grid().cut.is_empty() and w.grid().hidden.size() > 0, "a pole is down")
	w.give_up()
	t.ok(w.grid().cut.is_empty() and w.grid().hidden.is_empty(), "somebody else puts it up")


## The lights of the town follow the grid.
func outage() -> void:
	var g := w.grid()
	var s := range(g.secs.size()).filter(func(i: int) -> bool: return g.secs[i].kind == "recloser")[0] as int
	var all := g.below(s)
	g.set_out("test", [s])
	var dark := range(g.n_tx).filter(func(i: int) -> bool: return g.is_out(i))
	t.ok(dark.size() > 0 and dark.all(func(i: int) -> bool: return g.tx_sec(i) in all), "a recloser takes what is beyond it, and nothing else: %d transformers" % dark.size())
	g.set_out("other", [], [dark[0]])
	g.set_out("test")
	t.ok(g.is_out(dark[0]) and not g.is_out(dark[1]), "two reasons do not cancel")
	g.set_out("other")
	t.ok(not g.is_out(dark[0]), "and all is well")
	# What is not on a pole of the power company's: lamps of buildings, and the signals.
	var game: Game = w.game
	var sig: Array = game.signals.sites.filter(func(q: SignalSite) -> bool: return q.cab.utility and g.feeds(q.at) >= 0 and game.jobs.active.get("site") != q)
	t.ok(sig.size() > game.signals.sites.size() * 0.9, "%d of %d signals are on a transformer" % [sig.size(), game.signals.sites.size()])
	var s0: SignalSite = sig[0]
	var lamp := World.street_lamps()
	lamp.add_child(OmniLight3D.new())
	lamp.get_child(0).position = s0.at
	game.main.add_child(lamp)
	t.ok(lamp.get_child(0).visible, "a lamp by %s is lit" % s0.d.name)
	var held: float = s0.cab.battery.get("left", 0.0)
	g.set_out("test", [], [g.feeds(s0.at)])
	game.storms._follow_grid(1.0)
	t.ok(not lamp.get_child(0).visible, "and out with the transformer there")
	t.ok(not s0.cab.utility and s0.cab.source() != "utility", "so is the signal's supply")
	game.storms._follow_grid(held + 5.0)
	t.ok(s0.cab.source() == "" and s0.cab.line_v() == 0.0, "and the signal is dark when its battery is empty")
	var late := World.street_lamps()
	late.add_child(OmniLight3D.new())
	late.get_child(0).position = s0.at
	game.main.add_child(late)
	t.ok(not late.get_child(0).visible, "a lamp that loads meanwhile is out as well")
	g.set_out("test")
	game.storms._follow_grid(1.0)
	t.ok(lamp.get_child(0).visible and s0.cab.source() == "utility", "all of it comes back")
	game.storms._follow_grid(99999.0)
	t.ok(game.storms._off.is_empty(), "and the batteries charge")
	lamp.queue_free()
	late.queue_free()


## A street that is changed over two shifts: what hangs stays and is paid for, and the next work order takes up the rest.
func half_a_street() -> void:
	Kit.reset()
	w.swapped.clear()
	var j := w.make("light_street")
	t.ok(j.has("row") and j.row.size() >= StreetLed.LEAST and w.grid().amber(j.row[0]), "there is a street to change: %s" % [j.get("spot")])
	if not j.has("row"):
		return
	var street := StreetLed.street_of(w.grid(), j.row[0])
	t.ok(StreetLed.sound(w.grid(), j) and [[], [3], [-1, 3], [0, w.grid().n_lights], ["a", "b"]].all(func(row: Array) -> bool: return not StreetLed.sound(w.grid(), {"row": row})), "another player's game takes it with its lights, and not without")
	w.take(j)
	await w.go_to(j)
	await fast(2.0)
	var stop := func() -> bool: return w.calls().any(func(q: Dictionary) -> bool: return q.id == "stop")
	w.game.truck.set_cones(true)
	for id: String in ["ppe", "see", "cell_off0", "dead", "off0"]:
		w.do(w.act_of(id))
	t.ok(not stop.call(), "nobody stops with a light off its arm")
	for id: String in ["fix0", "cell_off1", "off1", "fix1"]:
		if id.begins_with("fix"):
			Kit.load_up("head_street")
		w.do(w.act_of(id))
	t.ok(stop.call() and w.card_line(j).begins_with("2 of"), "after two lights one may: %s" % w.card_line(j))
	t.ok(not w.ready_to_close(), "not finished before operations know")
	for id: String in ["stop", "prove", "box"]:
		w.do(w.act_of(id))
	t.ok(w.ready_to_close() and w.next().is_empty(), "then it can be filed")
	var r := w.close("light_street")
	t.ok(r.total >= 95 and w.swapped.size() == 2, "two lights were changed: %s" % [r])
	t.ok(is_equal_approx(float(j.pay), StreetLed.START + 2.0 * StreetLed.EACH), "and paid for: %s" % j.pay)
	var m := w.make("light_street")
	t.ok(StreetLed.street_of(w.grid(), m.row[0]) == street and not m.row.any(func(i: int) -> bool: return w.swapped.has(i)), "the next order is for the rest of it: %s, %s" % [street, m.get("spot")])
	for i: int in w.swapped:
		w.grid().set_head(i, 0)
	w.swapped.clear()


func days() -> void:
	# Kept in memory, so that nothing of a test is ever written where a player's careers are.
	Saves.away = {}
	GameState.args.saves = "1"
	w.begin("new")
	t.ok(w.open.size() == 3 and w.on(), "a new career has calls: %s" % [w.open.map(func(j: Dictionary) -> String: return j.kind)])
	var j := w.make("light_led")
	w.take(j)
	await w.go_to(j)
	await fast(2.0)
	for a: Dictionary in w.acts().duplicate():
		if a.get("part", "") != "":
			Kit.load_up(a.part)
		w.do(a)
	var r := w.close("light_led")
	t.ok(r.total >= 95 and w.done_count == 1, "a light is changed: %s" % [r])
	var i: int = j.light
	var m := w.make("light_move")
	w.take(m)
	await w.go_to(m)
	await fast(2.0)
	for a: Dictionary in w.acts().duplicate():
		if a.get("part", "") != "":
			Kit.load_up(a.part)
		w.do(a)
	var at := w.grid().light_at(m.light)
	r = w.close("light_move")
	t.ok(w.moved.size() == 1 and at.distance_to(w.grid().pole_at(m.to)) < 10.0, "and one is moved")
	w.swapped.clear()
	w.moved.clear()
	w.grid().set_head(i, 0)
	t.ok(w.restore() and not w.grid().amber(i) and w.moved.has(m.light), "both are kept with the career")
	GameState.args.erase("saves")
	Saves.away = null
	w.practice = true


func pages() -> void:
	var win := game.windows
	var show := func(name_: String) -> void:
		await t.frames(3)
		await t.pic(name_)
		var room: Rect2 = t.get_viewport().get_visible_rect().grow(1.0)
		t.ok(t.get_viewport().gui_get_focus_owner() != null, "%s: the keyboard has a place to start" % name_)
		for b: Control in win._root.find_children("*", "PanelContainer", true, false) + win._root.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and not t._scrolled(b):
				t.ok(room.encloses(b.get_global_rect()), "%s: %s is on the screen, %s" % [name_, b.get("text") if b is Button else b.name, b.get_global_rect()])
	w.fill()
	for mode: String in ["dark", "light"]:
		GameState.colours = 1 if mode == "dark" else 2
		GameState.save_settings()
		win._asked = "power"
		win.show_("title")
		await show.call("pw_%s_trade" % mode)
		win._asked = ""
		win.show_("title")
		await show.call("pw_%s_front" % mode)
		win.show_("lessons")
		await show.call("pw_%s_lessons" % mode)
		w.practice = false
		for x: String in w.tabs():
			win._tab = x
			win.show_("tablet")
			await show.call("pw_%s_%s" % [mode, x.to_lower()])
		w.practice = true
		win.show_("bins")
		await show.call("pw_%s_bins" % mode)
		w.take(w.make("wire_down"))
		win._tab = "Jobs"
		win.show_("tablet")
		await show.call("pw_%s_call" % mode)
		win.close()
		w.give_up()


# ---------------------------------------------------------------- pictures

var _cam: Camera3D


func look(name_: String, from: Vector3, to: Vector3, fov := 60.0) -> void:
	if _cam == null:
		_cam = Camera3D.new()
		t.add_child(_cam)
		_cam.cull_mask = p.cam.cull_mask
	_cam.fov = fov
	_cam.current = true
	_cam.look_at_from_position(from, to)
	await t.frames(10)
	await t.pic("pw_" + name_)
	p.cam.current = true


## The first acts of a job done, up to one of them.
func through(kind: String, last: String, hour := 10.0) -> void:
	game.signals.clock = hour * 3600.0
	w.take(w.make(kind))
	await w.go_to(w.active)
	await fast(2.0)
	for a: Dictionary in w.acts():
		if a.id == last:
			break
		if a.get("part", "") != "":
			Kit.reset()
			Kit.load_up(a.part)
		w.do(a)
	await t.frames(5)


## Where a map has lights with a panel and a battery, the grid has nothing to do with them.
func _on_the_sun() -> void:
	var g := w.grid()
	var sun := range(g.n_lights).filter(func(i: int) -> bool: return g.head(i) == 7)
	if sun.is_empty():
		return
	g.set_out("test", range(g.secs.size()), range(g.n_tx))
	t.ok(sun.all(func(i: int) -> bool: return g.glow(i).a == 1.0) and g.glow(0).a == 0.0, "%d solar lights stay on without power" % sun.size())
	g.set_out("test")
	t.ok(range(200).all(func(_i: int) -> bool: return w.jobs._light(func(_q: int) -> bool: return true) not in sun), "and nobody is sent to one for a blown fuse")


## One street at night with its old lights, half changed and all changed.
func street_pictures() -> void:
	game.hud.visible = false
	game.signals.clock = 21.5 * 3600.0
	var g := w.grid()
	var j := w.make("light_street")
	w.take(j)
	await w.go_to(j)
	await fast(3.0)
	var a := g.light_foot(j.row[0])
	var b := g.light_foot(j.row[-1])
	var on := (b - a).normalized()
	var from := a - on * 14.0 + g.light_front(j.row[0]) * 3.5 + Vector3(0, 1.8, 0)
	w.do(w.act_of("ppe"))
	w.do(w.act_of("see"))
	for part: Array in [["before", 0], ["half", j.row.size() / 2], ["after", j.row.size()]]:
		for q: Dictionary in w.acts():
			if q.tool != "call" and q.on != "locker" and not w.did_act(q.id) and q.id != "see" and int(str(q.on).right(1)) < int(part[1]):
				if q.get("part", "") != "":
					Kit.load_up(q.part)
				w.do(q)
		await fast(2.0)
		await look("street_%s" % part[0], from, a + on * 60.0 + Vector3(0, 2.5, 0), 65.0)
	w.give_up()


## Looks at the work from outside, by day and by night.
func pictures() -> void:
	game.hud.visible = false
	var g := w.grid()
	await through("tx_dead", "down")
	game.truck.set_cones(true)
	var u: Usable = w.things.can
	game.truck.bring(u.global_position, u.info.out)
	await fast(14.0)
	var side: Vector3 = u.global_basis.x
	await look("see_bucket", u.global_position + u.info.out * 11.0 + side * 9.0 - Vector3(0, 6.5, 0), u.global_position + u.info.out * 2.0 - Vector3(0, 3.5, 0), 65.0)
	await look("see_can", u.global_position + u.info.out * 2.6 - side * 1.6 + Vector3(0, 0.8, 0), u.global_position + Vector3(0, 0.4, 0), 60.0)
	w.give_up()
	await through("pole_hit", "free")
	var a: Vector3 = w.active.at
	var f: Vector3 = g.pole_front(w.active.pole)
	await look("see_hit", a + f * 9.0 + f.cross(Vector3.UP) * 8.0 + Vector3(0, 2.2, 0), a + Vector3(0, 3.0, 0), 70.0)
	w.give_up()
	await through("wire_down", "take")
	a = w.active.at
	f = g.pole_front(w.active.span[0])
	var to: Vector3 = g.pole_at(w.active.span[1])
	await look("see_wire", a + f * 6.5 + (a - to).normalized() * 3.0 + Vector3(0, 1.8, 0), a.lerp(to, 0.4) + Vector3(0, 1.0, 0), 75.0)
	w.give_up()
	await through("vault", "read")
	var v: Transform3D = w.active.room
	await look("see_vault", v * Vector3(-2.6, 1.7, -1.1), v * Vector3(0.6, 1.2, 0.8), 75.0)
	w._up_top()
	await look("see_grate", (w.active.top as Transform3D) * Vector3(-3.2, 1.8, -3.4), (w.active.top as Transform3D) * Vector3(0.3, 0.3, 0), 65.0)
	w.give_up()
	await through("cable", "mark")
	var c := g.tx_at(w.active.ring[0])
	f = g.tx_front(w.active.ring[0])
	await look("see_pad", c + f * 3.4 + f.cross(Vector3.UP) * 1.3 + Vector3(0, 1.5, 0), c + Vector3(0, 0.6, 0) - f.cross(Vector3.UP) * 0.4, 60.0)
	w.give_up()
	await through("station_fan", "fix")
	v = w.jobs._yard(w.active.sub)
	await look("see_fan", v * Vector3(12.6, 1.7, 0.6), v * Vector3(9.6, 1.5, 5.0), 65.0)
	await look("see_yard", v * Vector3(-19.0, 3.4, -27.0), v * Vector3(2.0, 2.5, 3.0), 70.0)
	w.give_up()
	await through("light_cycle", "volts", 21.5)
	a = g.light_at(w.active.light)
	f = g.light_front(w.active.light)
	game.truck.set_cones(true)
	game.truck.bring(a - Vector3(0, 0.85, 0), f)
	await fast(14.0)
	await look("see_night", a + f * 9.0 + f.cross(Vector3.UP) * 11.0 - Vector3(0, 7.0, 0), a - Vector3(0, 3.0, 0), 70.0)
	w.give_up()
	await through("light_block", "coil", 21.5)
	a = g.light_foot(w.active.light)
	f = g.light_front(w.active.light)
	await look("see_row_dark", a + f * 5.0 + f.cross(Vector3.UP) * -14.0 + Vector3(0, 2.0, 0), a + f * 4.0 + f.cross(Vector3.UP) * 30.0 + Vector3(0, 4.0, 0), 65.0)
	for q: String in ["coil", "breaker", "fix", "on"]:
		Kit.reset()
		Kit.load_up("contactor_coil")
		w.do(w.act_of(q))
	w.do(w.act_of("hand"))
	await t.frames(20)
	await look("see_row_lit", a + f * 5.0 + f.cross(Vector3.UP) * -14.0 + Vector3(0, 2.0, 0), a + f * 4.0 + f.cross(Vector3.UP) * 30.0 + Vector3(0, 4.0, 0), 65.0)
	w.give_up()
	await through("recloser", "read", 21.5)
	a = w.active.at
	await look("see_out", a + Vector3(-40, 45, 40), a + Vector3(60, 0, -60), 70.0)
	g.set_out("job")
	await look("see_back", a + Vector3(-40, 45, 40), a + Vector3(60, 0, -60), 70.0)
	w.give_up()
	game.hud.visible = true
