class_name ResumePlay
extends RefCounted
## Every trade's job left in the middle and taken up again. A job is played by its own walk-through twice from the same
## start: once without a break, and once with the career saved, everything put away and the career opened again half way.
## Both have to come to the same marks. No window is needed:
##   godot --headless --fixed-fps 30 --path game -- --auto=resume --trade=water --only=leak
## `--only=leak+sewer` takes some kinds, `--at=all` leaves at every step of the way, `--at=dig` at that one, `--once`
## leaves out the run without a break, `--steps=1` prints the steps.
## `--again` tries something else: that the next job can be taken and done when one is finished, in the same day, from where
## the first one ended. With `--at=4` the first is left there and taken up on the way, and
## with `--night` they sign off after it and do the next one in the morning.

## What the walk-through of each trade is played by, and a kind that shows the most of what has to come back.
const KINDS := {
	"signal": ["ls_open", "yellow", "pole", "button_stuck", "card_wrong", "passage", "power_dip", "fl_solid", "fl_turned", "sz_clock", "sz_aim", "st_unit", "rb_stuck"], "fire": ["nac_dead"], "water": ["leak"], "paving": ["pothole", "pothole:soft", "pothole:leak", "crack:wide"], "radio": ["wet_jumper", "car_fuse"], "cell": ["radio"], "power": ["tx_dead", "light_street"],
	"medic": ["chest"], "road": ["pothole", "pothole:old", "signdown:tagged", "debris:boards"], "snow": ["hydrant", "stop", "priority:cold", "hydrant:lost"], "sweep": ["route", "drains", "flood", "bikes", "plaza", "inlets", "service", "pretrip", "thirst"], "sanitation": ["trash", "hot", "trash:cleanout", "haul:latch", "jam:low"], "police": ["flagger", "crash", "disabled:flat", "disabled:unwell"], "tow": ["crash"], "bus": ["short", "inspect:worn"], "metro": ["round"], "engine": ["false_alarm", "room_fire", "wires", "medical"], "zone": ["onelane", "inspect:wind", "takedown"], "parking": ["limit", "hydrant", "driveway:stolen", "meters:broken"],
}

var t: Node
var game: Game
var kind := ""
var n := 0                          # steps so far
var at := -1                        # the step to leave at
var name_ := ""                     # or its name
var always := false
var broke := 0
var back := 0                       # times it was taken up where it was
var last := ""
var seen := {}
var got := {}


func _init(test: Node) -> void:
	t = test
	game = test.game


func call_() -> void:
	SavePlay.aside()
	if GameState.args.has("old"):
		# Those with a truck of their own come last: it takes the place of the van.
		for f: String in ["signal", "fire", "water", "paving", "radio", "cell", "power", "metro", "medic", "road", "snow", "sanitation", "tow", "police", "bus", "zone"]:
			await _old(f)
		SavePlay.done()
		return
	var id: String = GameState.args.get("trade", "water")
	GameState.trade = id
	await game.begin("new")
	game.work.finished.connect(func(r: Dictionary) -> void: got = r)
	var list: Array = str(GameState.args.only).split("+") if GameState.args.has("only") else KINDS[id]
	var where: String = GameState.args.get("at", "middle")
	if GameState.args.has("again"):
		await _twice(id, list[0], list[-1], where)
		list = []
	for k: String in list:
		kind = k
		var whole := {}
		if not GameState.args.has("once"):
			await _run(id, k, -1)
			whole = got
		always = where == "all"
		name_ = where if where not in ["all", "middle"] and not where.is_valid_int() else {"thirst": "filling", "inspect:wind": "stand", "button_stuck": "Change the button that's stuck."}.get(k, "")
		await _run(id, k, int(where) if where.is_valid_int() else maxi(1, n / 2))
		always = false
		name_ = ""
		t.ok(broke > 0, "%s: it was left on the way" % k)
		if not whole.is_empty():
			print("  %s: %s marks without a break, %s with %d, taken up %d times" % [k, whole.get("total"), got.get("total"), broke, back])
			t.ok(_fair(got) == _fair(whole), "%s: the same marks: %s %s" % [k, whole.get("notes"), got.get("notes")])
	SavePlay.done()


## `--old`: careers that the first pre-release wrote, each left in the middle of a job. They have to open in this version,
## with the job as it was left. One file a trade; when the city is built anew their calls go, and that has to be said.
const OLD := "res://scripts/tests/saves/first_pre_release"


func _old(id: String) -> void:
	if GameState.args.has("only") and id not in str(GameState.args.only).split("+"):
		return
	var text := FileAccess.get_file_as_string(OLD.path_join(id + ".json"))
	var d: Dictionary = JSON.parse_string(text)
	_out()
	game.work.give_up()
	game.started = false
	GameState.trade = id
	var f := FileAccess.open(Saves.at(Keeper.file_of(game.crews.get(id))), FileAccess.WRITE)
	f.store_string(text)
	f.close()
	t.ok(Keeper.about(Keeper.file_of(game.crews.get(id))) == "", "%s: an old career opens" % id)
	var told := []
	var hear := func(what: String, _how: String) -> void: told.append(what)
	GameState.toast.connect(hear)
	await game.begin("continue")
	var c: Node = game.work
	var same: bool = d.city == game.keeper.city()
	for i in 1200:
		if game.keeper._half.is_empty():
			break
		if i == 200 and c is Crew and not c.active.is_empty():
			await c.go_to(c.active)
		await t.frames(1)
	GameState.toast.disconnect(hear)
	t.ok(c.done_count == int(d.done) and c.stars_sum == int(d.stars) and is_equal_approx(c.money, float(d.money)), "%s: money and record" % id)
	if not same:
		t.ok(told.has(Keeper.CHANGED) and c.active.is_empty() and not c.open.is_empty(), "%s: the city is another one now, and the player hears of it: %s" % [id, told])
		return
	t.ok(told.all(func(w: String) -> bool: return w not in [Keeper.CHANGED, Keeper.LOST[0]] and not "starts over" in w and not "start over" in w), "%s: nothing was lost: %s" % [id, told])
	t.ok(c.open.size() >= d.calls.size(), "%s: the calls that waited: %d of %d" % [id, c.open.size(), d.calls.size()])
	if (d.get("half", {}) as Dictionary).is_empty():
		t.ok(id in ["engine", "dispatch"], "%s: the job in hand was saved" % id)
		return
	var was: Array = Keeper._native(d.half).done
	var now := Keeper._done(c)
	t.ok(not c.active.is_empty() and now.size() == was.size() and range(was.size()).all(func(i: int) -> bool: return now[i] or not was[i]), "%s: the job is as it was left: %s, now %s" % [id, was, c.checks()])
	print("  %s: %s, %d of %d done" % [id, c.active.get("title", "no job"), now.count(true), now.size()])


## One job and then the next, the way a day goes.
func _twice(id: String, first: String, second: String, where: String) -> void:
	kind = first
	name_ = where if where != "middle" and not where.is_valid_int() else ""
	await _run(id, first, int(where) if where != "middle" else -1)
	t.ok(got.get("kind", "") == first.get_slice(":", 0), "%s, the first of the day, is finished and in the books" % first)
	t.ok(where == "middle" or back > 0, "%s: it was left on the way and taken up" % first)
	name_ = ""
	if GameState.args.has("night"):
		game.work.practice = false
		game.desk.clock_out()
		await game.next_day()
		game.work.practice = true
		t.ok(game.work.active.is_empty() and not game.windows.busy(), "a new morning with nothing begun")
	kind = second
	_afresh(-1)
	await _play(id, second)
	# "thirst" is a route too, with little water in the tank.
	t.ok(got.get("kind", "") == ("route" if second == "thirst" else second.get_slice(":", 0)) and int(got.get("total", 0)) > 0, "%s, the next one, is taken and finished after it" % second)
	print("  %s after %s: %s marks" % [second, first, got.get("total")])


func _afresh(leave: int) -> void:
	n = 0
	broke = 0
	back = 0
	last = ""
	seen = {}
	at = leave
	got = {}


func _run(id: String, k: String, leave: int) -> void:
	_afresh(leave)
	_out()
	game.started = false
	# What falls and rolls falls the same way in both.
	Dice.again(7)
	await game.begin("new")
	game.work.practice = true
	game.work._rng.seed = int(GameState.args.get("seed", 7))
	await _play(id, k)


func _play(id: String, k: String) -> void:
	match id:
		"signal":
			t.between = between
			await t._follow(k, "nema_p" if k.begins_with("inspect") else "")
			t.between = Callable()
		"fire":
			var a := FireHalf.new(t)
			a.half = self
			if not a.at_().ready:
				await game.visit(a.at_(), false)
			var flaws: Array = FireFaults.FOUND.keys() if k == "inspect" else (EgressWork.ROUNDS[k][4] if FireTrade.round_(k) else [""])
			await a.follow(k, flaws[mini(3, flaws.size() - 1)])
		"water":
			var a := WaterHalf.new(t)
			a.half = self
			await a._job(k)
		"paving":
			var a := PavingHalf.new(t)
			a.half = self
			await a._job(k)
		"radio":
			var a := RadioHalf.new(t)
			a.half = self
			await a.follow(k)
		"cell":
			var a := CellHalf.new(t)
			a.half = self
			await a.follow(k)
		"power":
			var a := PowerHalf.new(t)
			a.half = self
			await a.follow(k)
		"medic":
			var a := MedicHalf.new(t)
			a.half = self
			await a.follow(k)
		"road":
			var a := RoadHalf.new(t)
			a.half = self
			await a.job(k)
		"snow":
			var a := SnowHalf.new(t)
			a.half = self
			await a.job(k)
		"sweep":
			var a := SweepHalf.new(t)
			a.half = self
			# The same weather for both, or one of them needs no water.
			game.main.sky.weather = SkyDome.CLEAR
			game.main.sky.drizzle = false
			game.main.sky.settle()
			game._weather_t = 1.0e6
			# "thirst": the same street, with a tank that runs out on it.
			game.work.truck.tank = 9.0 if k == "thirst" else game.work.truck.cask
			await a.job("route" if k == "thirst" else k)
		"sanitation":
			# In practice the truck changes by itself when the job is taken; in a career the call was planned for it.
			var lesson: bool = game.work.practice
			game.work.practice = false
			if Sanitation.SHAPE.has(k.get_slice(":", 0)):
				game.work.drive_(Sanitation.SHAPE[k.get_slice(":", 0)][2])
			game.work.practice = lesson
			var a := TrashHalf.new(t)
			a.half = self
			await a.job(k)
		"police":
			var a := PoliceHalf.new(t)
			a.half = self
			await a.job(k)
		"tow":
			var a := TowHalf.new(t)
			a.half = self
			await a.job(k)
		"bus":
			var a := BusHalf.new(t)
			a.half = self
			# How well it is driven through the traffic is bus_city_test's to say.
			a.least = 0
			a.speed = 2.0
			await a.job(k)
		"metro":
			var a := MetroHalf.new(t)
			a.half = self
			a.speed = 1.0
			await a.job(k, true)
		"zone":
			var a := ZoneHalf.new(t)
			a.half = self
			await a.job(k)
		"parking":
			var a := ParkingHalf.new(t)
			a.half = self
			await a.job(k)
		"engine":
			var a := EngineHalf.new(t)
			a.half = self
			await a._job(k)


## The marks without those that go by what others happened to do: how much fell out of a cart, and how long the drivers of
## that day waited. The streets fill anew when a career is opened, so those are never twice the same.
const LUCK := ["left lying in the street", "Drivers waited", "Drivers lost", "Somebody waited", "Stepped into a lane", "Stepped out in front", "without the vest"]
## And a bus is out in it the whole way: what it meets there is never the same twice.
const BUS_LUCK := ["Hit something", "Braked hard", "Ran the wheels over", "A rough ride", " late at ", "Took "]


static func _fair(r: Dictionary) -> int:
	var n := int(r.get("total", -1))
	for q: Array in r.get("notes", []):
		if (LUCK + (BUS_LUCK if GameState.trade == "bus" else [])).any(func(w: String) -> bool: return w in str(q[1])):
			n -= int(q[0])
	return n


## What a trade has counted so far that no line of its card shows.
static func _counts(c: Node) -> Array:
	if c is PoliceTrade and c.post and c.active.kind != "crash":
		return [c.post.passed, roundi(c.post.delay), c.post.longest, float(c.active.info.run), c.placed.size(), c.vest]
	if c is PoliceTrade and not c.active.is_empty():
		return [c.placed.size(), c.vest]
	if c is ParkingTrade and not c.active.is_empty():
		return [c.chosen, c.active.info.read.size(), c.active.info.pics.size(), c.active.info.tickets.size(), c.active.info.towed.size()]
	if c is BusTrade and c.sheet:
		return [c.sheet.kept(), c.riders.kept().people.size(), c.active.deeds.size()]
	if c is EngineCompany and not c.active.is_empty():
		var i: Dictionary = c.info()
		var out: Array = c.lines.keys().filter(func(k: String) -> bool: return c._out(k) and (k == "attack" or not c.lines[k].nozzle_held))
		return [c.coat, c.pack.worn, snappedf(c.truck.pump.tank, 0.01), snappedf(c.pack.psi, 0.01), out, i.get("tapes", {}).size(), i.get("fan", ""), i.get("hyd", -1), c._open_hydrant() >= 0,
			i.get("searched", {}).size(), i.get("people", []).map(func(w: Dictionary) -> String: return w.state), c.did("scene")]
	if c is ZoneCrew and c.watch and (c.post() or c.active.info.has("sent")):
		var i: Dictionary = c.active.info
		return [roundi(i.t), i.palms, (i.get("worst", c.watch.rules.map(func(r: FlagZone.Rule) -> float: return r.worst)) as Array).map(func(w: float) -> int: return roundi(w)), i.get("sent", c.watch.rules.map(func(r: FlagZone.Rule) -> int: return r.through))]
	return []


## The same. Seconds, which are the only fractions here, may be one off: the career took that long to open.
static func _near(a: Variant, b: Variant) -> bool:
	if a is Array and b is Array:
		return a.size() == b.size() and range(a.size()).all(func(i: int) -> bool: return _near(a[i], b[i]))
	return absf(a - b) <= 1.0 if a is float and b is float else str(a) == str(b)


## The next career has another truck: nobody sits in the one that goes.
func _out() -> void:
	if is_instance_valid(game.player.truck):
		game.player.truck.speed = 0.0
		game.player.truck.get_out()
	game.player.truck = null


## Asked before every step. True when the game was left here: then the step is worked out again.
func between(step: String) -> bool:
	var id := step.get_slice("  ", 0)
	if id == last:
		return false
	last = id
	if seen.has(id):
		return false                # a door that came back shut is opened again
	seen[id] = true
	n += 1
	if at < 0 or not always and (broke > 0 or name_ != id and (name_ != "" or n < at)):
		return false
	await leave(id)
	return true


## Saves, puts everything away as if the game had been closed, and opens the career again.
func leave(id: String) -> void:
	broke += 1
	if game.windows.busy():
		game.windows.close()
	var c: Node = game.work
	var title: String = c.active.title
	var sort: String = c.active.kind
	var was: Array = c.checks().map(func(q: Array) -> Array: return [q[0], q[1]])
	# A work zone nobody has driven to yet has no count of what is left to put out.
	var bare: bool = c is ZoneCrew and c.zone == null
	var full: bool = c is ZoneCrew and c.hands.held != ""
	var minutes: float = c.minutes
	# The wires somebody has taken off the walk buttons to find the one that is stuck.
	var loose: Array = c.active.site.unhooked.keys() if c is Jobs and c.active.site is SignalSite else []
	t.ok(kind != "button_stuck" or name_ == "" or not loose.is_empty(), "%s: it is left with a wire off its button" % kind)
	var spent := Kit.spent
	var stood: Transform3D = game.truck.global_transform
	# A part of the road crew's that was in the hands goes back into the stock.
	var held: String = c.hands.held if c is RoadCrew else ""
	var kept := _counts(c)
	var laid: bool = held == "wire" and c.slots.any(func(q: RoadSlot) -> bool: return q.through("wire") > 0.0)
	var part: String = c.NEEDS.get(held, "") if held in ["post", "face", "wire"] and not laid else ""
	if part != "":
		spent -= float(Kit.PARTS[part][1])
	var wrote: Dictionary = bytes_to_var(var_to_bytes(c.pack_job())) if GameState.args.has("steps") else {}
	var parts := [BikeBag.kept(), Kit.carried.map(func(q: Dictionary) -> String: return "%s %s" % [q.type, q.new])]
	if part != "":
		parts[0] = parts[0].duplicate()
		parts[0][part] = int(parts[0].get(part, 0)) + 1
	# Only while wrecked cars still slide does a call start over, or when somebody else keeps the trade's books: then it is
	# back on the list, whole.
	var mine: bool = game.keeper._mine()
	var over: bool = GameState.args.has("over") or c.pack_job().is_empty() or not mine
	t.ok(not over or GameState.args.has("over") or not mine or c is PoliceTrade and not c.event.is_empty() and not c.event.settled, "%s at %s: the job can be written down" % [kind, id])
	var lesson: bool = c.practice
	c.practice = false
	# A career keeps count of the time of day, which practice does not.
	if c is Crew:
		c.now = c.day() * 1440.0 + game.signals.clock / 60.0
	game.keeper.forced = true
	t.ok(game.save_now(), "%s at %s: saved" % [kind, id])
	game.keeper.forced = false
	Saves.finish()
	if GameState.args.has("steps"):
		print("  -- left at %s, %.1f ms, %d kB" % [id, Saves.cost, FileAccess.get_file_as_string(Saves.at(game.keeper.file())).length() / 1024])
	await _goes()
	_out()
	c.give_up()
	c.open.clear()
	Kit.reset()
	c.minutes = 99.0
	Engine.time_scale = 1.0
	await t.frames(3)
	game.started = false
	game.shop_day.from_shop = c is Jobs and game.shop_day.place() != null
	await _comes()
	await game.begin("continue")
	game.shop_day.from_shop = false
	c.practice = lesson
	await _is_back(title, sort)
	if game.windows.busy():
		game.windows.close()
	var drove := false
	for i in 900:
		if game.keeper._half.is_empty():
			break
		if i == 120 and not c.active.is_empty() and c is Crew:
			drove = true
			await c.go_to(c.active)
		await t.frames(1)
	if c.active.is_empty():
		# Two faults can go by one title: a few houses out is a squirrel, or a dead transformer.
		var again: Array = c.open.filter(func(j: Dictionary) -> bool: return j.title == title and j.kind == sort)
		print("  %s at %s: starts over" % [kind, id])
		t.ok(over and not again.is_empty(), "%s at %s: taken up where it was left" % [kind, id])
		if not again.is_empty():
			c.take(again[0])
	else:
		back += 1
		var stands: Transform3D = game.truck.global_transform
		# The paving of a place comes a little later, and the truck with it.
		for i in 20:
			if absf(stands.origin.y - stood.origin.y) < 0.1 or game.truck.driver != null or ((stands.origin - stood.origin) * Vector3(1, 0, 1)).length() >= 1.0:
				break
			await t.get_tree().create_timer(0.5).timeout
			stands = game.truck.global_transform
		if ((stands.origin - stood.origin) * Vector3(1, 0, 1)).length() < 1.0:
			var lean := rad_to_deg(stands.basis.y.angle_to(stood.basis.y))
			t.ok(lean < 3.0 and absf(stands.origin.y - stood.origin.y) < 0.1, "%s at %s: the truck stands as it stood: %.1f degrees off, %.2f m higher" % [kind, id, lean, stands.origin.y - stood.origin.y])
		var now: Array = c.checks().map(func(q: Array) -> Array: return [q[0], q[1]])
		t.ok(not c is Jobs or not c.active.site is SignalSite or c.active.site.unhooked.keys() == loose, "%s at %s: the same wires are off their buttons: %s" % [kind, id, loose])
		if bare:
			now = now.map(func(q: Array) -> Array: return [q[0].get_slice(": ", 0) if q[0].ends_with(" left") else q[0], q[1]])
		# What was open comes back shut, and a tool that was in the hands hangs on the truck again.
		var same: bool = now.size() == was.size() and range(was.size()).all(func(i: int) -> bool: return now[i] == was[i] or now[i][0] == was[i][0] and now[i][1] and (["shut", "lock", "on the truck", "on the sweeper", "on the vacuum truck", "hose hung up", "in the car", "Pump off", "Fan off", "blower off", "everything off", "Blade up, spreader off"] + (["On the scene"] if drove else [])).any(func(q: String) -> bool: return q in now[i][0]) or full and now[i][0] == "Nothing left lying around" and was[i][0] == now[i][0] and now[i][1] or id == "shut" and now[i][0] == "Check the train" and now[i][1] or "rooms searched" in was[i][0] and now[i][0] >= was[i][0])
		t.ok(same, "%s at %s: as it was: %s, now %s" % [kind, id, was, now])
		t.ok((drove or absf(c.minutes - minutes) < 0.5) and is_equal_approx(Kit.spent, spent), "%s at %s: %.1f minutes and %.0f dollars, now %.1f and %.0f" % [kind, id, minutes, spent, c.minutes, Kit.spent])
		var have := [BikeBag.kept(), Kit.carried.map(func(q: Dictionary) -> String: return "%s %s" % [q.type, q.new])]
		t.ok(_near(_counts(c), kept), "%s at %s: the same counts: %s, now %s" % [kind, id, kept, _counts(c)])
		if not wrote.is_empty():
			for line in _changed_in(wrote, c.pack_job(), ""):
				print("  ~~ %s at %s: %s" % [kind, id, line])
		for f: FlagZone in game.main.traffic.flags.values():
			if not f.rules[0].flagged or drove:
				continue
			# The streets of a guest go on at the host's while they are away, and somebody may be on the way through by right. But
			# never from both ends. What a guest sees lags a little, so only the middle of it counts.
			var led: bool = game.main.traffic.led
			var edge := 8.0 if led else 1.0
			var within: Array = f.rules.map(func(r: FlagZone.Rule) -> bool: return game.main.traffic.lane(r.lane).cars.any(func(q: Traffic.Car) -> bool: return q.s > r.hold + edge and q.s - q.length < r.out - (edge if led else 0.0)))
			if led:
				t.ok(not (within[0] and within[1]), "%s at %s: nobody comes the other way in the shared lane when it comes back" % [kind, id])
			else:
				t.ok(not within[0] and not within[1], "%s at %s: nobody is in the shared lane when it comes back" % [kind, id])
		t.ok(have == parts, "%s at %s: the same parts: %s, now %s" % [kind, id, parts[1], have[1]])
	if c is Crew:
		c.helper.turn(true)
	else:
		game.coach.turn(true)
	await t.frames(4)


## Where what the job writes down now is not what it wrote down before: for whoever looks a trade over with --steps.
func _changed_in(a: Variant, b: Variant, at: String) -> Array[String]:
	var out: Array[String] = []
	if a is Dictionary and b is Dictionary:
		for k: Variant in a:
			if b.has(k):
				out.append_array(_changed_in(a[k], b[k], "%s/%s" % [at, k]))
			else:
				out.append("%s/%s: gone, was %s" % [at, k, str(a[k]).left(120)])
		for k: Variant in b:
			if not a.has(k):
				out.append("%s/%s: new, %s" % [at, k, str(b[k]).left(120)])
	elif a is Array and b is Array and a.size() == b.size():
		for i in a.size():
			out.append_array(_changed_in(a[i], b[i], "%s/%d" % [at, i]))
	elif (a is float or a is int) and (b is float or b is int):
		if absf(a - b) > maxf(0.05, absf(a) * 0.02):
			out.append("%s: %s, now %s" % [at, a, b])
	elif typeof(a) != typeof(b) or str(a) != str(b):
		out.append("%s: %s, now %s" % [at, str(a).left(120), str(b).left(120)])
	return out.slice(0, 12)


## For a play that has others in it: see TogetherPlay.
func _goes() -> void:
	pass


func _comes() -> void:
	pass


func _is_back(_title: String, _sort: String) -> void:
	pass


class FireHalf extends AlarmTest:
	var half: ResumePlay
	func obey(st: Dictionary, k: String) -> void:
		if not await half.between(st.id):
			await super(st, k)


class WaterHalf extends WaterTest:
	var half: ResumePlay
	func _do(c: WaterCoach) -> void:
		if not await half.between(c.step.id):
			await super(c)


class PavingHalf extends PavingTest:
	var half: ResumePlay
	func _do(c: PavingCoach, k: String) -> void:
		if not await half.between(c.step.id):
			await super(c, k)


class RadioHalf extends RadioPlay:
	var half: ResumePlay
	func obey(st: Dictionary, k: String) -> void:
		if not await half.between(st.id):
			await super(st, k)


class CellHalf extends CellPlay:
	var half: ResumePlay
	func obey(st: Dictionary, k: String) -> void:
		if not await half.between(st.id):
			await super(st, k)


class PowerHalf extends PowerTest:
	var half: ResumePlay
	func obey(st: Dictionary, k: String) -> void:
		if not await half.between(st.id):
			await super(st, k)


class MedicHalf extends MedicPlay:
	var half: ResumePlay
	func obey(st: Dictionary, k: String) -> void:
		if not await half.between(st.id):
			await super(st, k)


class RoadHalf extends RoadPlay:
	var half: ResumePlay
	func obey(st: Dictionary) -> void:
		if not await half.between(st.id):
			await super(st)


class SnowHalf extends PlowPlay:
	var half: ResumePlay
	func obey(st: Dictionary) -> void:
		if not await half.between(st.id):
			await super(st)


class SweepHalf extends SweepPlay:
	var half: ResumePlay
	func obey(st: Dictionary) -> void:
		if not await half.between(st.id):
			await super(st)


class TrashHalf extends TrashPlay:
	var half: ResumePlay
	func obey(st: Dictionary, k: String) -> void:
		if not await half.between(st.id):
			await super(st, k)


class PoliceHalf extends PolicePlay:
	var half: ResumePlay
	func obey(st: Dictionary) -> void:
		if not await half.between(st.id):
			await super(st)


class TowHalf extends TowPlay:
	var half: ResumePlay
	func obey(st: Dictionary) -> void:
		if not await half.between(st.id):
			await super(st)


class ZoneHalf extends ZonePlay:
	var half: ResumePlay
	func obey(st: Dictionary) -> void:
		if not await half.between(st.id):
			await super(st)


class ParkingHalf extends ParkingPlay:
	var half: ResumePlay
	func obey(st: Dictionary) -> void:
		if not await half.between(st.id):
			await super(st)


class BusHalf extends BusPlay:
	var half: ResumePlay
	func obey(st: Dictionary, k: String) -> void:
		if not await half.between(st.id):
			await super(st, k)


class MetroHalf extends MetroPlay:
	var half: ResumePlay
	func _do(c: MetroCoach) -> void:
		var sat: bool = w.seated()
		if not await half.between(c.step.id):
			await super(c)
		elif sat:
			# Nobody presses anything before they are back in the seat.
			for k in 300:
				if w.seated():
					break
				await t.frames(1)


class EngineHalf extends EnginePlay:
	var half: ResumePlay
	func _do(c: EngineCoach, same: int) -> void:
		if not await half.between(c.step.id):
			await super(c, same)
