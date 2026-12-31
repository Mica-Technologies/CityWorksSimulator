class_name TogetherPlay
extends ResumePlay
## Two games on this computer, with no window: this one is the host and starts the other, which joins it and does a call of
## a trade from beginning to end by its own walk-through. On the way, and when it is done, both have to have the same city.
##   godot --headless --path game -- --auto=together --trade=water --only=leak
## `--host=tow` says which trade the host is in, and `--same` puts them in one. `--late` turns it round: the host works, and the other comes half way.
## `--leave` has the other go half way and come back to the call. Not with `--late`: the host would close the company behind it.

var folder := ""
var port := 0
var heard := []
var pid := 0
var me_first := false                # this game does the work
var marks := []                      # when the two were compared
var leave_at := int(GameState.args.get("leave", "0"))
var _busy := false
var _boxes := {}                    # what the other saw at the battery cabinet, state by state
var _box := -1                      # and at which signal


func _init(test: Node) -> void:
	super(test)
	Party.said.connect(func(_w: String, text: String, what: String) -> void:
		if what == "chat":
			heard.append(text)
		else:
			print("  together: %.0f s, %s" % [Time.get_ticks_msec() / 1000.0, text]))


func until(what: Callable, secs := 30.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await t.get_tree().process_frame
	return false


func told(text: String, secs := 60.0) -> bool:
	var got := await until(func() -> bool: return text in heard, secs)
	heard.erase(text)
	return got


func call_() -> void:
	SavePlay.aside()
	# As many pictures as a modest computer draws: the walk-throughs count their tries by them.
	Engine.max_fps = int(GameState.args.get("fps", "30"))
	if GameState.args.has("port"):
		port = int(GameState.args.port)
		folder = GameState.args.folder
		await _other()
	else:
		port = 25100 + OS.get_process_id() % 4000
		folder = Saves.folder
		await _host()
	SavePlay.done()


## The trade of the one who does not do the work: one that puts nothing in the other's way, or what `--host` says.
func _own_trade(trade: String) -> String:
	if GameState.args.has("host"):
		return GameState.args.host
	return trade if GameState.args.has("same") else ("signal" if trade != "signal" else "water")


func _host() -> void:
	var trade: String = GameState.args.get("trade", "water")
	kind = GameState.args.get("only", KINDS[trade][0])
	var late := GameState.args.has("late")
	if late and leave_at > 0:
		t.ok(false, "--late has the host do the work, and it cannot leave its own company: take --late or --leave")
		return
	while not Party.open(port):
		port += 1
	GameState.trade = trade if late else _own_trade(trade)
	await game.begin("new")
	game.keeper.forced = true
	if game.trade == "parking" and trade == "sweep" and not SweepDays.today(game).is_empty():
		# Within the hours on the signs.
		game.signals.set_clock((float(SweepDays.signs(game)[SweepDays.today(game)[0]][1]) + 0.1) * 3600.0)
	if late:
		me_first = true
		await _whole(trade)
		Party.say("all done")
		await until(func() -> bool: return not OS.is_process_running(pid), 60.0)
		_theirs()
		return
	_start(trade)
	t.ok(await until(func() -> bool: return Party.who.size() == 2, 240.0), "somebody joins")
	t.ok(await until(func() -> bool: return Party.mates.size() == 1, 120.0), "and is seen in the city")
	await _look_on()


func _start(trade: String) -> void:
	var a := PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", _log(), "--", "--auto=together", "--port=%d" % port, "--folder=" + folder, "--trade=" + trade, "--only=" + kind])
	for k: String in ["same", "steps", "trace", "host", "late", "leave", "stall", "fps", "steps", "map", "maps", "seed", "every"]:
		if GameState.args.has(k):
			a.append("--%s=%s" % [k, GameState.args[k]])
	if Dice.fixed:
		a.append_array(["--dice=%d" % (Dice.number + 1), "--dice-live"])
	pid = OS.create_process(OS.get_executable_path(), a)


func _log() -> String:
	return folder.path_join("other.txt")


var _ahead := {}                     # the call of an officer who goes ahead of the other's sweeper

func _go_ahead() -> void:
	var o := game.enforcement
	var deal := CurbDeal.make(game.main.world, Dice.of("curb deal"))
	var fit := SweepDays.on_route(game).filter(func(k: Vector2i) -> bool:
		deal.stays = SweepDays.left_on_route(game, k)
		return deal.rules.curbs.has(k) and deal.suits("clean", k, o.time()) and deal.worth_it(k))
	_ahead = o.make("clean")
	o._find_place(_ahead)
	print("  together: %d of the other's %d curbs have somebody to ticket, and the officer goes to %s" % [fit.size(), SweepDays.on_route(game).size(), _ahead.get("spot", "")])
	if not _ahead.has("edge"):
		return
	var k := Vector2i(int(_ahead.edge), int(_ahead.side))
	t.ok(fit.is_empty() or k in fit, "together: the officer is sent ahead of the other's sweeper")
	o.take(_ahead)
	if k in fit:
		var stays := Array(SweepDays.left_on_route(game, k))
		t.ok(not o.active.info.cars.is_empty() and o.active.info.cars.all(func(q: Dictionary) -> bool: return stays.any(func(s: float) -> bool: return absf(s - float(q.s)) < 1.0)), "together: and finds the cars that the sweeper goes around: %d" % o.active.info.cars.size())


## The host goes where the other is, and says what its city is like when it is asked.
func _look_on() -> void:
	var end := Time.get_ticks_msec() + int(GameState.args.get("most", "900")) * 1000
	while Time.get_ticks_msec() < end and "all done" not in heard:
		await t.get_tree().process_frame
		if Party.mates.is_empty():
			if pid != 0 and not OS.is_process_running(pid) or not Party.on:
				break
			continue
		if game.trade == "parking" and _ahead.is_empty() and not SweepDays.on_route(game).is_empty():
			_go_ahead()
		if not game._moving and _in_their_way():
			# Whoever has parked where the other has to go by moves on, as a friend would: to behind them.
			await game.join_mate(Party.mates.keys()[0])
		if "car in the way" in heard:
			heard.erase("car in the way")
			_clear_ahead(Party.mates.values()[0])
		if "lamps on" in heard or "lamps off" in heard:
			var on := "lamps on" in heard
			heard.erase("lamps on" if on else "lamps off")
			var m: Mate = Party.mates.values()[0]
			var see := func() -> bool: return (m._strobes != null and m._strobes.visible and m._strobes.mesh != null) == on
			t.ok(await until(see, 15.0), "the lamps of the other's truck are %s here too: %s" % ["on" if on else "off", m._kind])
			print("  together: the lamps of the other's %s are %s here" % [m._kind, "on" if m._strobes and m._strobes.visible else "off"])
			Party.say("lamps seen")
		elif "list this" in heard:
			heard.erase("list this")
			game.work.open.push_front(game.keeper.unpack_job(game.work, _read("other").call))
		elif "compare" in heard:
			heard.erase("compare")
			_put("host", _city())
			Party.say("here is mine")
		elif not game._moving and game.where().distance_to(Party.mates.values()[0].place()) > 90.0 and _still():
			await game.join_mate(Party.mates.keys()[0])
			t.ok(true, "")
	t.ok("all done" in heard, "the other comes to the end of it")
	if pid == 0:
		return
	if GameState.args.has("slow"):
		# A host that hardly gets on: how long it takes to notice that somebody has gone.
		Engine.max_fps = 1
		var from := Time.get_ticks_msec()
		t.ok(await until(func() -> bool: return Party.who.size() == 1, 60.0) and Party.mates.is_empty(), "a host at one picture a second sees them go")
		print("  together: it knew after %.1f s" % ((Time.get_ticks_msec() - from) / 1000.0))
		Engine.max_fps = 30
	await until(func() -> bool: return not OS.is_process_running(pid), 30.0)
	if OS.is_process_running(pid):
		OS.kill(pid)
	_theirs()


## Whether the other drives up to where this one has parked.
func _in_their_way() -> bool:
	var m: Mate = Party.mates.values()[0]
	var to := m.truck_at.affine_inverse() * game.truck.global_position
	return m.driving and game.player.truck == null and to.z < 0.0 and to.z > -30.0 and absf(to.x) < 2.6 and absf(to.y) < 3.0


## A car that this computer drives stands before the other's truck. There it would be taken away after a while.
func _clear_ahead(m: Mate) -> void:
	var cars: Array[Traffic.Car] = game.main.traffic.cars
	for k in range(cars.size() - 1, -1, -1):
		var v: Vector3 = m.truck_at.affine_inverse() * cars[k].pos
		if v.z < -2.0 and v.z > -16.0 and absf(v.x) < 3.5:
			print("  together: takes a %s out of the other's way, %.1f m/s: %s" % [cars[k].kind, cars[k].v, cars[k].uid])
			game.main.traffic._remove(k)


## The walk-through makes a call of its own. Here it goes on the list of whoever keeps it, and is taken off that.
func _off_the_list() -> void:
	var w: Node = game.work
	_put("other", {"call": w.as_taken})
	Party.say("list this")
	# On its way a round is where its next stop is: on the list it goes by where it begins.
	var place: String = game.spot(game.keeper.unpack_job(w, w.as_taken)).name
	var mine := func(j: Dictionary) -> bool: return j.kind == w.active.kind and j.has("uid") and game.spot(j).name == place
	t.ok(await until(func() -> bool: return w.open.any(mine), 20.0), "the call is on the list they share")
	for j: Dictionary in w.open.filter(mine):
		w.active.uid = j.uid
		w.open.erase(j)
	await t.get_tree().create_timer(2.5).timeout


## The other comes while the work is half done.
func _have_them(step: String) -> void:
	var was := Engine.time_scale
	Engine.time_scale = 1.0
	print("  together: they come at %s" % step)
	_start(GameState.trade)
	t.ok(await until(func() -> bool: return Party.mates.size() == 1, 240.0), "somebody joins")
	t.ok(await until(near_, 90.0), "and comes to where the work is")
	await _compare("%s, come late" % step)
	Engine.time_scale = was


var _last_at := Vector3.INF
var _since := 0

## They have stopped somewhere for a moment.
func _still() -> bool:
	var p: Vector3 = Party.mates.values()[0].place()
	if p.distance_to(_last_at) > 6.0:
		_last_at = p
		_since = Time.get_ticks_msec()
	return Time.get_ticks_msec() - _since > 2500


## What the other counted, and whatever went wrong there.
func _theirs() -> void:
	var text := FileAccess.get_file_as_string(_log())
	var sum := ""
	for l in text.split("\n"):
		if l.begins_with("play together"):
			sum = l
		elif l.begins_with("FAIL") or l.begins_with("  ") and "together:" in l or "SCRIPT ERROR" in l or l.begins_with("   at:") and "res://" in l:
			print("  other: ", l)
	t.ok(sum.contains(" 0 failed") and not "SCRIPT ERROR" in text, "all is well there too: %s" % sum)
	if GameState.args.has("keep"):
		DirAccess.copy_absolute(_log(), GameState.args.keep)


func _put(who: String, d: Dictionary) -> void:
	var f := FileAccess.open(folder.path_join("city_%s.bin" % who), FileAccess.WRITE)
	f.store_var(d)
	f.close()


func _read(who: String) -> Dictionary:
	var f := FileAccess.open(folder.path_join("city_%s.bin" % who), FileAccess.READ)
	return f.get_var() if f else {}


## What both should have alike.
func _city() -> Dictionary:
	var l := Party.works.facts
	var out := {"tables": {}, "shown": 0, "wants": 0, "roots": Party.works._show._was.size(), "money": game.work.money, "done": game.work.done_count, "trade": game.trade, "open": game.work.open.map(func(j: Dictionary) -> int: return j.get("uid", 0)), "refused": Party.refused, "away": Party.turned_away.duplicate(), "dropped": Party.rates.dropped.duplicate(true), "batteries": _batteries()}
	for k: String in l.tables:
		var now: Dictionary = l.tables[k].read.call()
		var h := {}
		for q: Variant in now:
			h[str(q)] = [l._like(l.tables[k], q, now[q]), str(now[q]).left(400)]
		out.tables[k] = h
	for s: Variant in Party.works._seen.values():
		if is_instance_valid(s):
			out.shown += s.nodes.size()
			out.wants += s.wants.size()
	if game.crew == null or not game.jobs.active.is_empty():
		pass
	return out


## The battery cabinets near here, where the signals have any: how each is, and how it looks to whoever stands there.
func _batteries() -> Dictionary:
	var out := {}
	for id: int in game.signals.cabs:
		var box: Cabinet3D = game.signals.cabs[id]
		if box._b_door == null:
			continue
		var c := box.site.cab
		out[id] = {"door": c.bbs_open, "in": c.bbs.in, "dead": not c.bbs.bad.is_empty(), "bypass": c.bypass, "door drawn": box._b_shown}
		if box._b_in and c.bbs_open:
			out[id]["set drawn"] = box._b_in.get_meta("batteries").visible
			out[id]["screen"] = str(box._batt.text).get_slice(" ", 0)
	return out


## Asks the host for its city and holds it against this one. What still moves is given a moment.
func _compare(when: String, scene := true) -> void:
	var odd := []
	for n in 8:
		await t.get_tree().create_timer(1.0).timeout
		if _box >= 0 and _at_box() and not await until(near_, 60.0):
			odd = ["the host does not come to the battery cabinet"]
			break
		heard.erase("here is mine")
		Party.say("compare")
		if not await told("here is mine", 40.0):
			odd = ["the host does not answer"]
			break
		odd = _apart(_city(), _read("host"), scene)
		if odd.is_empty():
			break
	t.ok(odd.is_empty(), "together: %s: both have the same city: %s" % [when, odd])


func _apart(a: Dictionary, b: Dictionary, scene: bool) -> Array:
	var out := []
	for k: String in a.tables:
		var x: Dictionary = a.tables[k]
		var y: Dictionary = b.tables.get(k, {})
		for q: String in x:
			if not y.has(q) or y[q][0] != x[q][0]:
				out.append("%s %s: %s here, %s there" % [k, q, x[q][1], y[q][1] if y.has(q) else "none"])
		for q: String in y:
			if not x.has(q):
				out.append("%s %s: none here, %s there" % [k, q, y[q][1]])
	if scene and near_() and (b.shown != a.roots or b.wants > 0):
		out.append("%d things stand here, %d are seen there and %d wanted" % [a.roots, b.shown, b.wants])
	if kind == "bbs" and not game.jobs.active.is_empty():
		_box = game.jobs.active.site.id
	if _box >= 0 and _at_box() and not near_():
		# It was on its way somewhere else when it was asked. How the cabinet looks now is over with the next step, so it is asked again.
		out.append("the host is not at the battery cabinet")
	elif _box >= 0 and _at_box():
		var x: Dictionary = a.batteries.get(_box, {})
		var y: Dictionary = b.batteries.get(_box, {})
		if x.is_empty() or x != y:
			out.append("the battery cabinet: %s here, %s there" % [x, y])
		else:
			_boxes[str(y)] = y
	if b.refused + a.refused > 0:
		out.append("%d refused there, %d here: %s" % [b.refused, a.refused, b.away + a.away])
	for d: Dictionary in [a.dropped, b.dropped]:
		# Where somebody is comes all at once after a computer has stood still for a moment, and only the last of it matters.
		for id: Variant in d.keys():
			d[id].erase("pose")
			if d[id].is_empty():
				d.erase(id)
		if not d.is_empty():
			out.append("dropped: %s" % d)
	return out.slice(0, 6)


## Whether this one stands where the battery cabinet is: from the other end of the city neither of them sees it.
func _at_box() -> bool:
	return game.signals.sites.any(func(s: SignalSite) -> bool: return s.id == _box and s.at.distance_to(game.where()) < 100.0)


func near_() -> bool:
	return Party.mates.values().any(func(m: Mate) -> bool: return m.place().distance_to(game.where()) < 200.0)


# ---------------------------------------------------------------- the other

func _other() -> void:
	var trade: String = GameState.args.trade
	kind = GameState.args.only
	t.ok(Party.join("127.0.0.1", port), "asks to join")
	t.ok(await until(func() -> bool: return Party.joined, 60.0), "is let in: %s" % Party.trouble)
	if GameState.args.has("late"):
		GameState.trade = _own_trade(trade)
		await game.begin("new")
		await _look_on()
		return
	GameState.trade = trade
	await game.begin("new")
	t.ok(await until(func() -> bool: return Party.mates.size() == 1, 30.0), "the host is seen")
	for m: Mate in Party.mates.values():
		var long: float = (m._box.shape as BoxShape3D).size.z
		var seen_: float = Vehicles.LENGTH.get(m._kind.get_slice(":", 0), long)
		t.ok(absf(long - seen_) < 0.1, "the host's %s is as long to run into as it looks: %.1f m, %.1f m" % [m._kind, long, seen_])
	await _lamps()
	await _whole(trade)
	Party.say("all done")
	await t.get_tree().create_timer(1.0).timeout


## The cones come off the truck, so its lamps flash, and go back on: the host has to see both.
func _lamps() -> void:
	var v := game.truck
	if v == null or not Fleet.has(v.kind) or v.kind.begins_with("parking"):
		return
	for on: bool in [true, false]:
		v.set_cones(on)
		t.ok(Fleet.flashes(v.shown()) == on, "lamps: %s here" % v.shown())
		Party.say("lamps on" if on else "lamps off")
		t.ok(await told("lamps seen", 40.0), "lamps: the host has looked")


func _whole(trade: String) -> void:
	game.work.finished.connect(func(r: Dictionary) -> void: got = r)
	var c: Node = game.work
	c._rng.seed = int(GameState.args.get("seed", 7))
	var had := [c.money, c.done_count]
	_afresh(-1)
	await _play(trade, kind)
	t.ok(got.get("kind", "") == kind and int(got.get("total", 0)) > 0, "together: %s is finished: %s" % [kind, got.get("notes", "nothing")])
	print("  together: %s %s: %s marks, %d steps" % [trade, kind, got.get("total"), n])
	await _compare("after")
	if kind == "bbs":
		var l := _boxes.values()
		for what: Array in [["the door open", func(q: Dictionary) -> bool: return q["door drawn"]], ["dead batteries", func(q: Dictionary) -> bool: return q.dead and q.get("screen") == "BATTERY"], ["BYPASS", func(q: Dictionary) -> bool: return q.bypass and q.get("screen") == "BYPASS"],
			["the shelves empty", func(q: Dictionary) -> bool: return not q.in and q.get("set drawn") == false], ["the new set in", func(q: Dictionary) -> bool: return q.in and not q.dead and q.get("set drawn") == true], ["the backup ready again", func(q: Dictionary) -> bool: return not q.dead and q.in and not q.bypass], ["the door shut", func(q: Dictionary) -> bool: return not q["door drawn"]]]:
			t.ok(l.any(what[1]), "together: the host saw %s: %s" % [what[0], l])
	var b := _read("host")
	if b.trade == trade:
		t.ok(absf(b.money - c.money) < 0.6 and b.done == c.done_count and c.done_count == had[1] + 1, "together: the pay and the call are in the one set of books: %.2f, %d here and %.2f, %d there" % [c.money, c.done_count, b.money, b.done])


## Between two steps the two are held against each other, once in the middle at least.
func between(step: String) -> bool:
	var id := step.get_slice("  ", 0)
	if id == last or _busy:
		return false
	last = id
	n += 1
	if n == 1 and Party.helps():
		_busy = true
		await _off_the_list()
		_busy = false
	if me_first and pid == 0:
		if n == int(GameState.args.late):
			_busy = true
			await _have_them(id)
			_busy = false
		return false
	if n == 2 and GameState.args.has("stall"):
		# A slow computer that builds what is round it.
		game._moving = true
		await t.get_tree().create_timer(0.5).timeout
		OS.delay_msec(int(float(GameState.args.stall) * 1000.0))
		await t.frames(3)
		game._moving = false
		await t.get_tree().create_timer(3.0).timeout
		t.ok(Party.on and Party.mates.size() == 1, "who stands still for %s s to build a street is still in the company" % GameState.args.stall)
	if n == leave_at and broke == 0:
		_busy = true
		print("  together: leaves at %s" % id)
		await leave(id)
		t.ok(back == (0 if Party.helps() else 1), "whoever keeps the trade's books goes on where they were, and a helper finds the call on the list")
		await _compare("back at %s" % id)
		_busy = false
		return true
	if GameState.args.has("steps"):
		print("  -- %d %s" % [n, id])
	if n % int(GameState.args.get("every", "4")) == 0:
		_busy = true
		var was := Engine.time_scale
		Engine.time_scale = 1.0
		await _compare("%s at %s" % [kind, id])
		Engine.time_scale = was
		_busy = false
	return false


## The game would load its scene anew here, and this play with it: it is told that there is none.
func _goes() -> void:
	var g := game
	# With the scene the host's cars would go. Here those half way across a junction have to be let go of.
	Party._let_go()
	Party.game = null
	Party.leave()
	Party.game = g


func _comes() -> void:
	await t.get_tree().create_timer(3.0).timeout
	t.ok(Party.join("127.0.0.1", port), "asks to join again")
	t.ok(await until(func() -> bool: return Party.joined, 60.0), "is let in again: %s" % Party.trouble)


func _is_back(title: String, sort: String) -> void:
	if game.work.active.is_empty() and Party.helps():
		await until(func() -> bool: return game.work.open.any(func(j: Dictionary) -> bool: return j.title == title and j.kind == sort), 20.0)
