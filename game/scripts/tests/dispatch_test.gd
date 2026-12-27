extends Node
## The dispatch floor with no screen: every job of every trade has a call it comes in as, calls reach the right
## crews and close, steps follow one another, mistakes cost what they should, other players take part, and the
## board can be sent to another computer. Then the real city is opened, and every kind of call gets its real job.
##   godot --headless --path game res://scenes/dispatch_test.tscn -- --test [--rules]

var bad := 0
var n := 0
var heard: Array = []


func ok(c: bool, what: String) -> void:
	n += 1
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	_tables()
	_all_kinds()
	_steps()
	_marks()
	_players()
	_copy()
	if not "--rules" in OS.get_cmdline_user_args():
		await _city()
	print("dispatch: %d checks, %d bad" % [n, bad])
	get_tree().quit(1 if bad else 0)


# ---------------------------------------------------------------- the tables

func _tables() -> void:
	var trades := {"signal": Jobs.KINDS.merged(SignalGear.KINDS), "fire": FireFaults.KINDS, "road": RoadCrew.KINDS, "sanitation": Sanitation.KINDS, "radio": RadioTrade.KINDS, "cell": CellTrade.KINDS, "power": PowerKit.KINDS, "medic": MedicKit.KINDS, "metro": MetroTrade.KINDS, "parking": ParkingTrade.KINDS, "tow": TowTrade.KINDS}
	for c: Crew in [WaterTrade.new(), PavingTrade.new(), EngineCompany.new(), ZoneCrew.new()]:
		trades[c.id] = c.kinds()
		if c.helper:
			c.helper.free()
		c.free()
	for t: String in trades:
		for k: String in trades[t]:
			ok((Incidents.call_for(t, k) != "") != (k in Incidents.NEVER[t]), "%s: %s comes in as a call, or is on the list of those that never do" % [t, k])
	for k: String in Incidents.CALLS:
		var d: Dictionary = Incidents.CALLS[k]
		ok(d.steps.size() == d.minutes.size(), "%s: every step takes some time" % k)
		ok(k in ["none", "assist"] or Incidents.group_of(k) != "", "%s is on the console" % k)
		ok(d.has("says") or d.has("jobs"), "%s: somebody says something" % k)
		for u: String in d.get("jobs", {}):
			ok(d.steps.any(func(s: Dictionary) -> bool: return s.has(u)), "%s: %s is needed for its job" % [k, u])
			ok(Incidents.trade_of(u) == d.jobs[u][0], "%s: the job is one of %s" % [k, u])
			for j: String in d.jobs[u][1]:
				ok(trades[d.jobs[u][0]].has(j), "%s: %s has a job called %s" % [k, d.jobs[u][0], j])
	# A signal that is dark in flash or comes and goes is told as that, and not as any other signal in flash.
	var rng := RandomNumberGenerator.new()
	for k: String in ["walk_led", "flasher", "relay_flash", "relay_open", "supply_weak"]:
		var type := Incidents.call_for("signal", k)
		var line := Incidents.words(type, {"kind": k, "text": Jobs.KINDS[k][1][0]}, rng) if type != "" else ""
		ok(line != "" and not line in Incidents.CALLS.flash.says["*"], "%s has a caller with words of its own: %s" % [k, line])
	for u: String in Incidents.UNITS:
		ok(Incidents.agency_of(u) != "", "%s has an agency" % u)
		ok(Incidents.unit_of(Incidents.trade_of(u)) in ["", u], "%s and its trade" % u)
	for a: Dictionary in Incidents.ASKS.values().map(func(q: Array) -> Dictionary: return q[1]):
		for k: String in a:
			ok(Incidents.CALLS.keys().any(func(c: String) -> bool: return c == k or c.begins_with(k + "_")), "an answer for %s" % k)


# ---------------------------------------------------------------- the rules

func _board() -> DispatchBoard:
	var b := DispatchBoard.new()
	b.rng.seed = 4
	heard = []
	for q: Array in [["Unit 12", "Police"], ["Unit 14", "Police"], ["Engine 1", "Engine"], ["Engine 2", "Engine"], ["Ladder 2", "Ladder"], ["Signal 1", "Signal"], ["Signal 2", "Signal"], ["Line 5", "Line"], ["Line 7", "Line"]]:
		b.add_unit(q[0], q[1], "Police", Vector3(100, 0, 0))
	for k: String in Incidents.crews():
		b.add_unit(k, k.get_slice(" ", 0), "", Vector3(-200, 0, 300))
	b.news.connect(func(what: String, _c: Dictionary, u: DispatchBoard.Unit) -> void: heard.append(what + (" " + u.name if u else "")))
	return b


func _run(b: DispatchBoard, secs: float) -> void:
	for i in int(secs * 4.0):
		b.step(0.25)


func _crew(b: DispatchBoard, c: Dictionary) -> Array:
	var out := []
	for k: String in c.need:
		out.append_array(b.units.filter(func(u: DispatchBoard.Unit) -> bool: return u.kind == k and u.ready()).slice(0, int(c.need[k]) - b.have(c, k)))
	return out


func _call(b: DispatchBoard, kind: String) -> Dictionary:
	var c := b.open(kind, Vector3(800, 0, 400), "Somewhere")
	b.step(1.0)
	b.answer(c)
	return c


func _all_kinds() -> void:
	for k: String in Incidents.CALLS:
		if k in ["none", "assist"]:
			continue
		var b := _board()
		var c := _call(b, k)
		ok(b.lacks(c) != "", "%s needs somebody" % k)
		ok(b.send(c, k, _crew(b, c)), "%s: they go" % k)
		for i in 1500:
			if c.state == "closed":
				break
			if c.step > 0 and c.more != "":
				b.send(c, k, _crew(b, c))
			b.step(0.5)
		ok(c.state == "closed", "%s is cleared" % k)
		ok(c.get("total", 0) == 100 and c.stars == 5, "%s done well gets full marks: %s" % [k, c.get("notes")])
		_run(b, 400.0)
		ok(b.units.all(func(u: DispatchBoard.Unit) -> bool: return u.state == "free" and u.call.is_empty()), "%s: everybody is free again" % k)


func _steps() -> void:
	# The power first, then the signal.
	var b := _board()
	var c := _call(b, "dark_feeder")
	b.send(c, "dark", [b.unit("Signal 1"), b.unit("Unit 12")])
	ok(c.more == "a line crew", "dark for want of power: it lacks %s" % c.more)
	_run(b, 260.0)
	ok("waits Signal 1" in heard and c.step == 0, "the signal crew can do nothing yet: %s" % [heard])
	b.send(c, "dark", [b.unit("Line 5")])
	_run(b, 900.0)
	ok(c.state == "closed" and "next Line 5" in heard or "next Unit 12" in heard, "then the line crew, then the signal: %s" % [heard])
	ok(c.idle == 1 and c.short == 1 and c.stars < 5, "waiting about costs: %s" % [c.notes])
	# The hole has to be paved, and it is known when that is late.
	b = _board()
	c = _call(b, "water_main")
	b.send(c, "water_main", _crew(b, c))
	while c.step == 0:
		b.step(0.5)
	ok(c.more == "a paving crew" and b.unit("Water 1").state == "back", "the water crew leaves and pavers are needed")
	_run(b, 200.0)
	b.send(c, "water_main", _crew(b, c))
	_run(b, 900.0)
	ok(c.state == "closed" and c.late > 80.0, "the second crew came late: %.0f, %s" % [c.late, c.notes])
	# A busy unit cannot be sent twice.
	b = _board()
	c = _call(b, "pothole")
	b.send(c, "pothole", [b.unit("Road 1")])
	var o := _call(b, "sign_down")
	ok(not b.send(o, "sign_down", [b.unit("Road 1")]) and b.unit("Road 1").call.n == c.n, "nobody is in two places")
	b.recall(b.unit("Road 1"))
	ok(c.more == "a road crew", "a call that loses its crew needs one")
	ok(b.send(o, "sign_down", [b.unit("Road 1")]), "and that crew can go to the worse one")
	# Two callers, one crash.
	b = _board()
	c = _call(b, "crash_rear")
	o = _call(b, "crash_rear")
	o.twin = c
	ok(b.join(o, c) and o.stars == 5, "a second caller about the same crash")
	o = _call(b, "crash_rear")
	ok(not b.join(o, c) and o.stars == 1, "and one about another")
	o = _call(b, "none")
	b.hang_up(o)
	ok(o.stars == 5, "a wrong number")
	b.hang_up(c)
	ok(c.stars == 1, "nobody sent to a crash")
	o = b.open("pothole", Vector3.ZERO, "Somewhere")
	_run(b, 70.0)
	ok(o.state == "closed" and o.stars == 1, "a telephone nobody answers")


func _marks() -> void:
	# The wrong agency turns round, and the right one is still needed.
	var b := _board()
	var c := _call(b, "street_light")
	b.send(c, "pothole", [b.unit("Road 1")], 1)
	_run(b, 200.0)
	ok("not_ours Road 1" in heard and c.wrong == 1 and c.more == "a line crew", "the wrong crew says so and goes: %s" % [heard])
	b.send(c, "pothole", [b.unit("Line 5")])
	_run(b, 500.0)
	ok(c.state == "closed" and c.stars <= 2, "wrong crew, wrong type and wrong priority: %s" % [c.notes])
	var why := "; ".join(c.notes.map(func(q: Array) -> String: return q[1]))
	ok("wasn't theirs" in why and "Sent as emergency" in why and "went out as" in why, "each is said")
	# Called back before it gets there, a wrong crew costs nothing.
	b = _board()
	c = _call(b, "street_light")
	b.send(c, "street_light", [b.unit("Road 1")])
	b.recall(b.unit("Road 1"))
	b.send(c, "street_light", [b.unit("Line 5")])
	_run(b, 500.0)
	ok(c.wrong == 0 and c.stars == 5, "a mistake put right in time: %s" % [c.notes])
	# Too many, and too slow.
	b = _board()
	c = _call(b, "pothole")
	_run(b, 200.0)
	b.send(c, "pothole", [b.unit("Road 1"), b.unit("Road 2")])
	_run(b, 600.0)
	ok(c.extra == 1 and c.total < 85, "two crews to one hole, late: %s" % [c.notes])
	# Somebody hurt makes it an emergency, and brings an engine.
	b = _board()
	c = b.open("crash_rear", Vector3(500, 0, 0), "Somewhere")
	b.worsen(c, "hurt")
	b.answer(c)
	b.ask(c, "hurt")
	ok("neck" in c.asked.hurt and c.urgent == 1 and c.need.has("Engine"), "somebody hurt: %s" % [c.asked])
	# An emergency is driven to faster.
	b = _board()
	c = _call(b, "wires")
	b.send(c, "wires", [b.unit("Engine 1")], 1)
	b.send(c, "wires", [b.unit("Line 5")], 3)
	ok(b.unit("Engine 1").left < b.unit("Line 5").left, "with the lights on it is quicker")


# ---------------------------------------------------------------- other players

func _players() -> void:
	var b := _board()
	var alma := b.add_unit("Alma", "Line", "", Vector3.ZERO)
	alma.player = 7
	var told := []
	b.sent.connect(func(_c: Dictionary, who: Array) -> void: told.append_array(who.map(func(u: DispatchBoard.Unit) -> String: return u.name)))
	b.released.connect(func(_c: Dictionary, u: DispatchBoard.Unit) -> void: told.append("off " + u.name))
	var c := _call(b, "feeder")
	b.send(c, "feeder", [alma])
	ok(alma.state == "told" and told == ["Alma"], "a player is told of the job")
	_run(b, 600.0)
	ok(c.state == "sent" and alma.state == "told", "and nothing is done for them")
	b.refuse(alma)
	ok(c.more == "a line crew" and alma.state == "free" and "refused Alma" in heard, "they may say no")
	b.send(c, "feeder", [alma])
	b.arrive(alma)
	_run(b, 600.0)
	ok(c.state == "sent", "it takes as long as they take")
	alma.done = true
	b.step(0.25)
	ok(c.state == "closed" and c.stars == 5 and alma.state == "free", "and it is over when they say so: %s" % [c.get("notes")])
	alma.busy = true
	c = _call(b, "feeder")
	b.send(c, "feeder", [alma])
	b.arrive(alma)
	alma.done = true
	b.step(0.25)
	ok(c.double == 1 and c.total == 92, "a second job for somebody busy costs: %s" % [c.get("notes")])
	# A crew asks for another trade.
	c = b.request("Alma", "Paving", Vector3(50, 0, 50), "Elm Street", 7)
	ok(c.need == {"Paving": 1} and c.type == "assist" and c.asker == 7, "a crew asks for pavers")
	b.answer(c)
	b.send(c, "assist", [b.unit("Paving 1")], 2)
	_run(b, 600.0)
	ok(c.state == "closed" and c.stars == 5, "and gets them: %s" % [c.get("notes")])


# ---------------------------------------------------------------- the same on another computer

func _copy() -> void:
	var b := _board()
	var c := _call(b, "water_main")
	c.jobs = {"Water": {"kind": "break", "at": Vector3(1, 2, 3)}}
	b.send(c, "water_main", _crew(b, c))
	var o := _call(b, "crash_rear")
	o.twin = c
	var plain := func(v: Variant) -> Variant: return v
	var sent: Dictionary = bytes_to_var(var_to_bytes(b.pack(plain)))
	ok(Share.plain(sent), "the board is plain values")
	var q := DispatchBoard.new()
	q.unpack(sent, plain)
	ok(q.calls.size() == 2 and q.units.size() == b.units.size(), "it is all there")
	var d := q.find(c.n)
	ok(d.units.size() == 2 and is_same(d.units[0].call, d) and d.jobs.Water.at == Vector3(1, 2, 3), "with who is on what")
	ok(is_same(q.find(o.n).twin, d), "and which calls are one")
	_run(b, 5.0)
	q.unpack(bytes_to_var(var_to_bytes(b.pack(plain))), plain)
	ok(is_same(q.find(c.n), d) and d.since > 5.0, "what is on the screen stays the same call")
	# The first dispatcher leaves: the second carries on from there.
	for i in 1500:
		if d.state == "closed":
			break
		if d.step > 0 and d.more != "":
			q.send(d, "water_main", _crew(q, d))
		q.step(0.5)
	ok(d.state == "closed" and d.stars == 5, "the other one can finish it: %s" % [d.get("notes")])


# ---------------------------------------------------------------- in the real city

func _city() -> void:
	GameState.trade = "dispatch"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var game: Game = null
	var end := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	ok(game != null and game.ready_, "the city opens")
	if game == null or not game.ready_:
		return
	var t := game.dispatch
	t.practice = true
	t._muster()
	ok(t.units.size() == 16 + Incidents.crews().size(), "units: %d" % t.units.size())
	ok(t.units.all(func(u: DispatchBoard.Unit) -> bool: return u.home != Vector3.ZERO), "each has a station")
	var far := {}
	for k: String in Incidents.CALLS:
		if k == "assist":
			continue
		for i in 3:
			var c := t.ring_in(k)
			ok(c.get("kind", "") == k and c.place != "" and c.at != Vector3.ZERO, "%s: a place for it, %s" % [k, c.get("place")])
			if c.is_empty():
				continue
			for u: String in c.jobs:
				var trade := Incidents.trade_of(u)
				var j: Dictionary = c.jobs[u]
				ok(j.has("kind") and Incidents.call_for(trade, j.kind) != "", "%s: a real job of %s" % [k, trade])
				ok(Share.plain(Party._wrap(j)), "%s: the %s job can be sent to a player" % [k, trade])
				var at: Dictionary = game.jobs.active if trade == "" else t.place_of(trade, j)
				ok(at.name != "" and at.at.distance_to(c.at) < 1000.0, "%s: %s is at %s" % [k, trade, at])
			for u: String in Incidents.CALLS[k].get("jobs", {}):
				far[k + " " + u] = far.get(k + " " + u, 0) + (0 if c.jobs.has(u) else 1)
			t.answer(c)
			t.send(c, k, _crew(t.board, c)) if k != "none" else t.hang_up(c)
		t.board.clear()
		t.chosen = {}
		t._muster()
	print("calls with no job for one of their crews, of 3: ", far.keys().filter(func(q: String) -> bool: return far[q] > 0).map(func(q: String) -> String: return "%s %d" % [q, far[q]]))
	print("on the air: ", game.air.log.slice(0, 6).map(func(x: Dictionary) -> String: return "%s: %s" % [x.who, x.text]))
	await _console(t)
	await _messages(game)
	await _party(game)


func _press(page: Node, id: String) -> void:
	await get_tree().create_timer(0.3).timeout
	for b: Button in page.find_children("*", "Button", true, false):
		if b.get_meta("id", b.text) == id and not b.disabled:
			if b.toggle_mode:
				b.button_pressed = true
			else:
				b.pressed.emit()
			return
	ok(false, "a button for %s" % id)


## A message never covers the page that is open, whatever that page is.
func _messages(game: Game) -> void:
	var hud := game.hud
	for what: String in ["food", "bag", "pause"]:
		game.windows.show_(what)
		for text: String in ["You're really thirsty, and it's starting to slow you down. There's water in the truck.", "You're getting hungry.", "Your hands are full."]:
			GameState.toast.emit(text, "warn")
		for i in 4:
			await get_tree().process_frame
		var page := game.windows.page()
		var box := hud._toasts.get_global_rect()
		ok(page.has_area() and hud._toasts.get_child_count() == 3 and not page.intersects(box) and hud._root.get_global_rect().encloses(box), "%s: messages are beside the page: %s and %s" % [what, page, box])
		game.windows.close()
	# A page with no room beside it: they are in one line below it.
	for c in hud._toasts.get_children():
		c.free()
	game.windows.show_("tablet")
	for text: String in ["The tow truck has hauled everything away. Pick up your gear and open the road.", "Report written."]:
		GameState.toast.emit(text, "good")
	for i in 4:
		await get_tree().process_frame
	var page := game.windows.page()
	for c: Control in hud._toasts.get_children():
		var box := c.get_global_rect()
		ok(c.visible and not page.intersects(box) and hud._root.get_global_rect().encloses(box), "the tablet: \"%s\" is below the page: %s and %s" % [(c.get_child(0) as Label).text, page, box])
	game.windows.close()
	await get_tree().process_frame
	await get_tree().process_frame
	ok(hud._toasts.get_global_rect().position.y < 60.0 and absf(hud._toasts.get_global_rect().get_center().x - hud._root.size.x / 2.0) < 2.0, "and at the top again once it is closed: %s" % hud._toasts.get_global_rect())
	ok(Hud.beside(Rect2(20, 20, 1560, 860), Vector2(1600, 900)) == 0.0, "a page as wide as the window leaves no room beside it")


func _on_page(page: Control, when: String) -> void:
	var air := page.find_child("Air", true, false) as Control
	ok(air != null and air.size.y >= 100.0 and air.get_global_rect().end.y <= page.get_global_rect().end.y + 1.0, "%s: the list of what was said is all on the page: %s of %s" % [when, air.get_global_rect() if air else null, page.get_global_rect()])


## The console, worked by its buttons alone.
func _console(t: DispatchTrade) -> void:
	var page := DispatchPages.Console.new()
	page.pages = t.pages as DispatchPages
	add_child(page)
	# In a window of 1600 by 900 what is said on the air can be read without going down the page.
	page.size = Vector2(1500, 700)
	for i in 3:
		await get_tree().process_frame
	_on_page(page, "with no call open")
	for k: String in ["water_main", "crash_pole", "truck_down", "cell_down"]:
		var c := t.ring_in(k)
		await _press(page, "answer %d" % c.n)
		ok(c.state == "open" and is_same(t.chosen, c), "%s: answered" % k)
		_on_page(page, k)
		await _press(page, Incidents.group_of(k))
		await _press(page, Incidents.title(k))
		await _press(page, "Send")
		ok(not c.sent, "%s: nothing goes without a priority" % k)
		await _press(page, "%d  %s" % [c.urgent, Incidents.PRIORITY[c.urgent]])
		for u: DispatchBoard.Unit in _crew(t.board, c):
			await _press(page, "unit " + u.name)
		await _press(page, "Send")
		ok(c.sent and c.more == "" and c.prio == c.urgent and c.type == k, "%s: sent, and lacks %s" % [k, c.more])
	var first: Dictionary = t.calls[0]
	await _press(page, "open %d" % first.n)
	ok(is_same(t.chosen, first), "another call is opened")
	for i in 6000:
		if first.state == "closed":
			break
		if first.step > 0 and first.more != "":
			t.send(first, "water_main", _crew(t.board, first))
		t.board.step(0.5)
	ok(first.state == "closed" and first.stars >= 4 and t.log_.any(func(r: Dictionary) -> bool: return r.n == first.n), "and it goes to the list of those closed: %s, step %d, needs %s, %s" % [first.get("notes"), first.step, first.more, first.units.map(func(u: DispatchBoard.Unit) -> String: return u.name + " " + u.state)])
	# The keys, as fast as they come: the page has not been drawn again between answering and the priority.
	var q := t.ring_in("street_light")
	await get_tree().create_timer(0.3).timeout
	t.calls.filter(func(o: Dictionary) -> bool: return o.state == "ringing" and o.n != q.n).map(t.hang_up)
	_key(KEY_A)
	_key(KEY_3)
	ok(q.state == "open" and is_same(t.chosen, q), "A answers")
	await _press(page, Incidents.group_of("street_light"))
	ok((t.pages as DispatchPages)._prio == 3, "3 makes it routine, and it stays so")
	await _press(page, Incidents.title("street_light"))
	for u: DispatchBoard.Unit in _crew(t.board, q):
		await _press(page, "unit " + u.name)
	Keys.set_up({"desk_send": KEY_F6})
	_key(KEY_S)
	ok(not q.sent, "a key that was changed no longer does it")
	_key(KEY_F6)
	Keys.set_up(GameState.binds)
	ok(q.sent and q.prio == 3 and q.type == "street_light", "and the new one sends")
	await get_tree().create_timer(0.3).timeout
	page.queue_free()


func _key(k: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		get_viewport().push_input(e)


## Two players' sides of a job, one after the other in this one game. Nothing is really sent.
func _party(game: Game) -> void:
	var t := game.dispatch
	var link := t.link
	for n: Node in [game, Party, link] + game.crews.values():
		n.set_process(false)
	game.started = true
	Party.on = true
	game.trade = "dispatch"
	Party.who = {1: {"name": "Me", "trade": "dispatch"}, 2: {"name": "Alma", "trade": "power"}, 3: {"name": "Ben", "trade": "signal"}}
	t.board.clear()
	t._muster()
	link._people()
	var alma := t.board.unit("Alma")
	ok(alma != null and alma.kind == "Line" and t.board.unit("Ben").kind == "Signal", "the others are on the list of units")
	var c := t.ring_in("crash_pole")
	t.answer(c)
	var job: Dictionary = c.jobs.Line
	t.send(c, "crash_pole", [alma, t.board.unit("Ben")])
	link.heard(2, ["at", c.n, "going"])
	ok(alma.state == "going", "they say they are on the way")
	link.heard(2, ["at", c.n, "there"])
	link.heard(2, ["at", c.n, "done"])
	link.heard(3, ["at", c.n, "no"])
	ok(alma.done and "signal crew" in c.more, "one is done, the other said no: %s" % c.more)
	link.heard(3, ["ask", "power", "Elm Street", Vector3(10, 0, 10)])
	ok(t.calls[-1].kind == "assist" and t.calls[-1].need == {"Line": 1} and t.calls[-1].asker == 3, "a player asks for the power company")
	link.heard(9, ["ask", "power", "Elm Street", Vector3(10, 0, 10)])
	ok(t.calls.size() == 2, "a stranger is not heard")
	ok(link.summary().calls.size() == 1 and Share.plain(link.summary()), "what everybody may see")
	Party.who.erase(2)
	link._people()
	ok(t.board.unit("Alma") == null and "line crew" in c.more, "a player who leaves leaves the job too")
	# A second dispatcher does nothing by themselves.
	Party.who = {1: {"name": "Me", "trade": "dispatch", "since": 4}, 95: {"name": "First", "trade": "dispatch", "since": 3}}
	ok(link.follows(), "the first of two dispatchers keeps the board")
	t.recall(t.board.units[0])
	Party.who.erase(95)
	# The other side: a line technician gets the job.
	t.board.clear()
	Party.who = {1: {"name": "Me", "trade": "power"}, 2: {"name": "Alma", "trade": "dispatch"}}
	game.trade = "power"
	var mine: Crew = game.power
	mine.open.clear()
	link.heard(2, ["job", 41, bytes_to_var(var_to_bytes(Party._wrap(job))), job.title, "Elm Street", job.at, 1])
	ok(mine.open.size() == 1 and mine.open[0].kind == "wire_down" and mine.open[0].pole == job.pole, "the job is on the list, the same one")
	mine.open.clear()
	link._watch(0.25)
	ok(mine.open.size() == 1, "and stays there when the shared list is replaced")
	mine.practice = true
	mine.take(mine.open[0])
	link._watch(0.25)
	ok(link.given[41].state in ["going", "there"], "taken: %s" % link.given[41].state)
	mine.finished.emit({})
	ok(link.given[41].state == "done", "and reported")
	mine.give_up()
	link.heard(2, ["job", 42, bytes_to_var(var_to_bytes(Party._wrap(job))), job.title, "Elm Street", job.at, 2])
	link.heard(2, ["off", 42])
	ok(mine.open.is_empty() and not link.given.has(42), "called off again")
	link.heard(2, ["job", 43, {}, "Help", "Elm Street", game.where(), 2])
	for i in 100:
		link._watch(0.25)
	ok(link.given[43].state == "done", "standing by somebody who asked for help counts")
	link.heard(2, ["board", {"calls": [[1, "Pothole", "Elm Street", "Routine", ["Road 1"]]], "log": []}])
	var v := VBoxContainer.new()
	add_child(v)
	DispatchPages.board(v, game)
	ok(v.get_child_count() == 2, "and everybody sees what dispatch is on")
	ok(link.people().size() == Incidents.UNITS.values().filter(func(u: Array) -> bool: return u[0] not in ["", game.trade]).size(), "the other trades can be asked for: %d" % link.people().size())
	v.queue_free()
	# The same for a fire alarm technician, whose trade keeps its kinds of calls in tables of its own.
	link.given.clear()
	Party.who[1].trade = "fire"
	game.trade = "fire"
	var fire: Crew = game.alarm
	for kind: String in FireFaults.KINDS:
		var f: Dictionary = t.job("fire", [kind])
		if f.is_empty():
			continue
		fire.open.clear()
		link.heard(2, ["job", 50, bytes_to_var(var_to_bytes(Party._wrap(f))), f.title, "Elm Street", fire.spot(f).at, 1])
		ok(fire.open.size() == 1 and fire.open[0].kind == kind and fire.open[0].place == f.place, "%s reaches a fire alarm technician" % kind)
	fire.open.clear()
	Party.on = false
	Party.who = {}
	await get_tree().process_frame
