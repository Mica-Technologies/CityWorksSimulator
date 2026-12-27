extends Node3D
## Tests of parked cars and what is wrong with them, without a window:
##   godot --headless --path game res://scenes/curb_test.tscn -- --test [--map=merrimack]
## First each rule by itself on a street made up for it, right and wrong by a little. Then many blocks of the real map, as
## each kind of job fills them: something to find, nobody in anybody else's place, and nobody wrong by accident.

const MON := 0.0
const TUE := 1440.0
const SUN := 6.0 * 1440.0

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 60:
			print("FAIL  ", what)


func _ready() -> void:
	_each()
	_when()
	_aloud()
	var id := GameState.map_id
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			id = a.trim_prefix("--map=")
	var map := Maps.find(id)
	if map.is_empty() or CurbRules.of(map.dir).curbs.is_empty():
		check(false, "the map \"%s\" says where cars may stand: build it first" % id)
	else:
		var world := World.new()
		add_child(world)
		world.setup(map)
		world.process_mode = Node.PROCESS_MODE_DISABLED
		_blocks(world)
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


# ---------------------------------------------------------------- one rule at a time

const REGS := [{"kind": "none"}, {"kind": "bus"}, {"kind": "access"}, {"kind": "load"}, {"kind": "clean", "from": 600.0, "to": 720.0, "days": [1.0]},
	{"kind": "limit", "limit": 60.0, "from": 480.0, "to": 1080.0, "days": [0.0, 1.0, 2.0, 3.0, 4.0]}, {"kind": "meter", "limit": 120.0, "from": 480.0, "to": 1080.0, "days": [0.0, 1.0, 2.0, 3.0, 4.0, 5.0]}, {"kind": "corner"}]

func _street() -> CurbRules:
	var zones := []
	for i in REGS.size():
		zones.append({"s": [100.0 + i * 20.0, 120.0 + i * 20.0], "regs": [float(i)], "posts": [float(i)]})
	return CurbRules.from({"step": 100.0, "regs": REGS, "faces": [], "meters": [], "stations": [], "posts": range(REGS.size()).map(func(i: int) -> Dictionary: return {"s": 110.0 + i * 20.0, "hung": []}),
		"blocks": [{"e": 0, "dir": 0, "zones": zones, "stalls": [], "curb": [[5.0, 10.0], [5.0, 12.0], [6.0, 12.0], [6.0, 12.0]], "hydrants": [40.0], "yellow": [[36.95, 43.05], [12.0, 18.0]], "walks": [[6.0, 10.0]], "drives": [[60.0, 65.0]]}]})


func _car(s: float, more := {}) -> Dictionary:
	return {"id": "c", "e": 0, "dir": 0, "s": s, "x": 4.0, "y": 10.0, "face": 1, "kind": "sedan", "paint": 0, "plate": "BPA 100", "from": 0.0, "to": 1e9, "tire": 0}.merged(more, true)


func _is(what: Array, r: CurbRules, c: Dictionary, t: float, why: String, hidden := [], swept := true) -> void:
	var got := r.wrongs(c, t, hidden, swept)
	check(got == what, "%s: %s and not %s" % [why, what, got])


func _each() -> void:
	var r := _street()
	var noon := MON + 700.0
	_is([], r, _car(80.0), noon, "a car where nothing is said")
	_is(["hydrant"], r, _car(40.0), noon, "at a hydrant")
	_is(["hydrant"], r, _car(44.5), noon, "with its tail 7 ft from one")
	_is([], r, _car(46.0), noon, "with its tail well past 10 ft")
	_is(["crosswalk"], r, _car(9.0), noon, "on a crosswalk")
	_is(["corner"], r, _car(15.0), noon, "at the yellow curb by the corner")
	_is(["driveway"], r, _car(62.0), noon, "across a driveway")
	_is([], r, _car(68.0), noon, "beside a driveway")
	_is(["double"], r, _car(80.0, {"out": true}), noon, "in the second row")
	_is(["wrong_way"], r, _car(80.0, {"face": -1}), noon, "with its nose against the traffic")
	_is(["none"], r, _car(110.0), noon, "where nobody may park")
	_is(["bus"], r, _car(130.0), noon, "in a bus stop")
	_is(["access"], r, _car(150.0), noon, "in an accessible space, without a placard")
	_is(["access"], r, _car(150.0, {"card": "old"}), noon, "with a placard that has run out")
	_is([], r, _car(150.0, {"card": "ok"}), noon, "with a good one")
	_is(["load"], r, _car(170.0), noon, "in a loading zone")
	_is([], r, _car(170.0, {"load": true}), noon, "while something is unloaded")
	_is(["corner"], r, _car(250.0), noon, "past the sign at the corner")
	_is(["clean"], r, _car(190.0), TUE + 610.0, "on cleaning day")
	_is([], r, _car(190.0), TUE + 610.0, "on cleaning day, called off for the rain", [], false)
	_is(["limit"], r, _car(210.0, {"from": MON + 600.0}), MON + 661.0, "61 minutes of 60")
	_is([], r, _car(210.0, {"from": MON + 600.0}), MON + 659.0, "59 minutes of 60")
	_is(["meter"], r, _car(230.0, {"paid": MON + 600.0}), MON + 601.0, "a minute after what was paid for")
	_is([], r, _car(230.0, {"paid": MON + 600.0}), MON + 599.0, "a minute before")
	_is(["meter", "wrong_way"], r, _car(230.0, {"face": -1}), noon, "two things, and the graver one first")
	for i in REGS.size():
		var got := r.wrongs(_car(110.0 + i * 20.0), TUE + 700.0, [i])
		check((got == ["meter"]) if REGS[i].kind == "meter" else got.is_empty(), "a sign nobody can read says nothing: %s" % [got])
	var c := r.curb(Vector2i(0, 0), 150.0)
	check(is_equal_approx(c.x, 5.5) and is_equal_approx(c.y, 12.0), "the curb between two places where it was measured: %s" % c)
	for k: String in CurbRules.TOWED + CurbRules.SIGNED:
		check(CurbRules.WRONGS.has(k), "%s has a name" % k)


## What a sign says when somebody reads it out.
func _aloud() -> void:
	for q: Array in [["NO STOPPING ANY TIME", "No stopping any time."], ["2 HR METERED PARKING 8AM-6PM MON-SAT", "2-hour metered parking 8 AM to 6 PM Monday to Saturday."],
			["NO PARKING 10AM-NOON TUESDAY STREET CLEANING", "No parking 10 AM to noon Tuesday, street cleaning."], ["NO PARKING BUS STOP", "No parking, bus stop."],
			["1 HR PARKING 8AM-6PM MON-FRI", "1-hour parking 8 AM to 6 PM Monday to Friday."], ["RESERVED PARKING", "Reserved parking."]]:
		check(CurbRules.aloud(q[0].split(" ")) == q[1], "%s is read as: %s" % [q[0], CurbRules.aloud(q[0].split(" "))])


func _when() -> void:
	for q: Array in [[TUE + 599.9, false], [TUE + 600.0, true], [TUE + 719.9, true], [TUE + 720.0, false], [MON + 650.0, false], [TUE + 7 * 1440.0 + 650.0, true], [SUN + 650.0, false]]:
		check(CurbRules.holds(REGS[4], q[0]) == q[1], "Tuesday 10 to noon at %s: %s" % q)
	check(CurbRules.holds(REGS[0], SUN + 100.0), "a rule without hours holds at night")
	check(CurbRules.holds_between(REGS[4], TUE + 500.0, TUE + 620.0) and not CurbRules.holds_between(REGS[4], TUE + 500.0, TUE + 590.0) and not CurbRules.holds_between(REGS[4], TUE + 730.0, TUE + 900.0), "whether it begins before long")


# ---------------------------------------------------------------- the real streets

## When each kind of work is looked for: days and minutes at which it has to have places.
const TIMES := {"hydrant": [430.0], "bus": [430.0], "driveway": [430.0], "double": [430.0], "access": [430.0, 900.0], "meters": [490.0, 700.0, 880.0], "limit": [640.0, 880.0], "marks": [490.0, 700.0], "clean": [480.0, 590.0, 780.0], "round": [540.0, 860.0]}

func _blocks(world: World) -> void:
	# Where two posts stand a step apart, one hides the other: whoever reads one has read both.
	var rules := CurbRules.of(world.info.dir)
	var pairs := 0
	for k: Vector2i in rules.curbs:
		for z: Dictionary in rules.curbs[k].zones:
			for n: float in z.posts:
				var l := rules.beside(k, int(n))
				pairs += int(l.size() > 1)
				check(l[0] == int(n) and l.size() < 4 and l.all(func(i: int) -> bool: return int(n) in rules.beside(k, i)), "posts beside each other: %s" % [l])
	check(pairs > 0, "%d posts have another beside them" % pairs)
	var dice := RandomNumberGenerator.new()
	var worst := 0
	var fair := {}
	for kind: String in TIMES:
		var n := 0
		var cars := 0
		var bad := 0
		var bags := 0
		for day in 5:
			for m: float in TIMES[kind]:
				var t := day * 1440.0 + m
				var from := Time.get_ticks_usec()
				var l := CurbDeal.make(world, dice).places(kind, t)
				worst = maxi(worst, Time.get_ticks_usec() - from)
				check(l.size() > 4 or kind == "clean", "%s, day %d at %d: enough places, %d" % [kind, day, m, l.size()])
				for i in mini(4, l.size()):
					dice.seed = hash([kind, day, m, i])
					var k: Vector2i = l[dice.randi() % l.size()]
					var d := CurbDeal.make(world, dice)
					var of := d.deal(kind, k, t, i % 2 == 0)
					n += 1
					cars += d.cars.size()
					bags += d.hidden.size()
					bad += _block(kind, d, of, t)
					fair[kind] = fair.get(kind, 0) + (1 if CurbDeal.CALLS.has(kind) and d.rules.wrongs(of, t).is_empty() else 0)
					# The same dice, the same street.
					dice.seed = hash([kind, day, m, i])
					dice.randi()
					var d2 := CurbDeal.make(world, dice)
					d2.deal(kind, k, t, i % 2 == 0)
					check(hash(d2.cars) == hash(d.cars) and d2.hidden == d.hidden, "%s: the same dice give the same cars" % kind)
		print("%-9s %3d blocks, %.1f cars each, %.1f to write up, %d signs covered, %d calls about nothing" % [kind, n, float(cars) / n, float(bad) / n, bags, fair.get(kind, 0)])
	print("places are found in %.1f ms at worst" % (worst / 1000.0))


func _block(kind: String, d: CurbDeal, of: Dictionary, t: float) -> int:
	var what := "%s at %s" % [kind, d.key]
	var e: Dictionary = d.net.edges[d.key.x]
	var there := d.cars.filter(func(c: Dictionary) -> bool: return CurbRules.here(c, t))
	check(there.size() >= (1 if kind in ["bus", "driveway"] else 3) and there.size() <= CurbDeal.MOST + 1, "%s: a walk's worth of cars, %d" % [what, there.size()])
	var plates := {}
	var ids := {}
	var wrong := 0
	var end := t + (170.0 if kind == "marks" else 30.0)
	for c: Dictionary in d.cars:
		check(not ids.has(c.id), "%s: every car has a number of its own" % what)
		ids[c.id] = true
		plates[c.plate] = true
		check(World.PARKED.has(c.kind) and c.paint >= 0 and c.paint < Vehicles.PAINT.size(), "%s: a car that can be drawn: %s" % [what, c.kind])
		check(c.s > 2.0 and c.s < float(e.len) - 2.0 and c.x > 1.0 and c.x < d.rules.curb(d.key, c.s).x - 0.6, "%s: it stands in the street: %.1f across, the curb is at %.1f" % [what, c.x, d.rules.curb(d.key, c.s).x])
		var w := d.rules.wrongs(c, t + 25.0, d.hidden)
		wrong += 0 if w.is_empty() else 1
		for q: String in w:
			check(CurbRules.WRONGS.has(q), "%s: a ticket can say %s" % [what, q])
		# A car that is right does not turn wrong while somebody works his way down the block.
		if d.rules.wrongs(c, t, d.hidden).is_empty() and kind != "clean" and kind != "marks" and c.stall >= 0:
			check(w.is_empty(), "%s: a car that was right is %s before long" % [what, w])
		for c2: Dictionary in d.cars:
			if c.id < c2.id and c.get("out", false) == c2.get("out", false) and maxf(c.from, c2.from) < minf(c.to, c2.to) and maxf(c.from, c2.from) < end and minf(c.to, c2.to) > t:
				check(absf(c.s - c2.s) > 4.9, "%s: two cars %.1f m apart" % [what, absf(c.s - c2.s)])
	if of.is_empty():
		var about := d.cars.filter(func(c: Dictionary) -> bool: return CurbDeal.ZONE[kind] in d.rules.wrongs(c, end if kind == "marks" else t + 25.0, d.hidden))
		check(not about.is_empty(), "%s: there is something to find" % what)
		if kind == "limit":
			for c: Dictionary in about:
				check(d.marks.has(c.id) and d.marks[c.id][1] == c.tire and t - d.marks[c.id][0] > d.rules.limit_at(c, t), "%s: it can be proved" % what)
			check(d.marks.keys().any(func(id: String) -> bool: return d.cars.any(func(c: Dictionary) -> bool: return c.id == id and c.tire != d.marks[id][1])), "%s: one came back" % what)
		return wrong
	check(d.cars.any(func(c: Dictionary) -> bool: return is_same(c, of)), "%s: the car of the call is one of them" % what)
	var w := d.rules.wrongs(of, t)
	check(w.is_empty() or w[0] == kind, "%s: the call is right about it or it is about nothing: %s" % [what, w])
	return wrong
