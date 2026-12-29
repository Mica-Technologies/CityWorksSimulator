extends Node3D
## Tests of the school zones, without a window:
##   godot --headless --path game res://scenes/school_test.tscn -- --test [--map=merrimack]
## The days and the bells, how a beacon flashes, and the traffic: as fast as ever while the beacons are dark; and while they
## flash it slows down in good time, keeps to the limit, queues no farther than before and goes on afterward.

const SECS := 160
const DICE := [7, 8, 9]              # one throw says little about a queue at an all-way stop

var fails := 0
var checks := 0
var world := World.new()
var signals := Signals.new()
var traffic := Traffic.new()
var zones := SchoolZones.new()
var peds := Pedestrians.new()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	_days()
	add_child(world)
	world.setup(Maps.find(GameState.map_id))
	world.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(signals)
	signals.setup(world.net, 10.0 * 3600.0)
	signals.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(zones)
	zones.setup(world.net, signals)
	zones.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(traffic)
	traffic.zoned = zones.stretches()
	traffic.schools = zones
	traffic.setup(world.net, signals)
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(peds)
	peds.signals = signals
	peds.world = world
	peds.traffic = traffic
	peds.schools = zones
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	check(not zones.ways.is_empty(), "this map has a school zone with beacons")
	_flash()
	for z: Dictionary in zones.zones:
		if not z.ways.is_empty():
			_drive(z)
	await _children()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


# ---------------------------------------------------------------- the days

func _days() -> void:
	var seen := {}
	for day in 84:
		var k := SchoolDays.kind(day)
		seen[k] = int(seen.get(k, 0)) + 1
		check(SchoolDays.SAYS.has(k), "day %d has a name" % day)
		check((k == SchoolDays.WEEKEND) == (day % 7 >= 5), "day %d is a weekend or is not" % day)
	check(seen.size() == 5 and seen[SchoolDays.FULL] > 50, "most days are school days, and there is one of each kind: %s" % seen)
	for id: String in ["school", "city_school", "zone", "a", "b", "c"]:
		var b := SchoolDays.bells(id)
		var full := SchoolDays.hours(id, SchoolDays.FULL)
		var early := SchoolDays.hours(id, SchoolDays.EARLY)
		check(full.size() == 2 and full[0][0] < b.start and full[0][1] > b.start and full[1][0] < b.out and full[1][1] > b.out, "%s: it flashes round both bells" % id)
		check(early[0] == full[0] and early[1][1] < full[1][0], "%s: on an early day it is over before the usual time" % id)
		check(full[0][0] >= 420 and full[1][1] <= 960, "%s: it is within the day, %s" % [id, full])
		for k: String in [SchoolDays.HOLIDAY, SchoolDays.TEACHERS, SchoolDays.WEEKEND]:
			check(SchoolDays.hours(id, k).is_empty(), "%s: nothing on a %s" % [id, k])
		check(SchoolDays.rush(id, 0, b.start - 5) == 1 and SchoolDays.rush(id, 0, b.out + 5) == -1 and SchoolDays.rush(id, 0, 720.0) == 0 and SchoolDays.rush(id, 5, b.start - 5) == 0, "%s: they come, go, and stay at home on Saturday" % id)


# ---------------------------------------------------------------- the beacons

func _clock(minute: float, day := 0) -> void:
	signals.set_clock(minute * 60.0)
	zones.day = day
	zones.refresh()


func _flash() -> void:
	for w in zones.ways:
		var b := SchoolDays.bells(w.zone.id)
		var what := "%s, way %d" % [w.zone.name, w.dir]
		_clock(b.start - 5)
		check(w.on and w.post.flashing, "%s: it flashes before school" % what)
		_clock(720.0)
		check(not w.on and _lit(w.post) == [], "%s: it is dark at noon" % what)
		_clock(b.start - 5, 5)
		check(not w.on, "%s: it is dark on Saturday" % what)
		_clock(b.out + 5, 9)
		check(not w.on, "%s: on an early day it has long finished" % what)
		_clock(b.early + 5, 9)
		check(w.on, "%s: and flashes when they are let out" % what)
		# Two minutes of it, as the signals' clock goes.
		_clock(b.start - 5)
		var n: int = w.post.spec.heads.size()
		var starts := 0
		var on := 0
		var both := 0
		var none := 0
		var was := false
		for i in 1200:
			w.post.show_(signals.clock + i * 0.1)
			var lit := _lit(w.post)
			if 0 in lit:
				on += 1
				starts += int(not was)
			was = 0 in lit
			both += int(lit.size() > 1)
			none += int(lit.is_empty())
		check(starts >= 100 and starts <= 121, "%s: %d flashes in two minutes" % [what, starts])
		check(on >= 590 and on <= 805, "%s: lit for %.2f of the time" % [what, on / 1200.0])
		check(n == 1 or both == 0 and none == 0, "%s: its two take turns, both %d, none %d" % [what, both, none])
		GameState.reduce_flashing = true
		var still := {}
		for i in 30:
			w.post.show_(signals.clock + i * 0.1)
			still[str(_lit(w.post))] = true
		check(still.size() == 1 and _lit(w.post).size() == n, "%s: with less flashing it glows" % what)
		GameState.reduce_flashing = false
	for z: Dictionary in zones.zones:
		var two := zones.ways.filter(func(w: SchoolZones.Way) -> bool: return w.zone == z)
		for m in range(0, 1440, 5):
			_clock(m)
			if two.any(func(w: SchoolZones.Way) -> bool: return w.on != two[0].on or _lit(w.post) != _lit(two[0].post)):
				check(false, "%s: its ends are in step at %d" % [z.name, m])
				break


func _lit(p: SolarPost) -> Array:
	return range(p.spec.heads.size()).filter(func(i: int) -> bool: return p._lit[i] > 0.0)


# ---------------------------------------------------------------- the traffic

## Everything round a zone for some minutes, once at a time when the beacons are dark and once while they flash.
func _drive(z: Dictionary) -> void:
	var mine := zones.ways.filter(func(w: SchoolZones.Way) -> bool: return w.zone == z)
	var bells := SchoolDays.bells(z.id)
	var got := []
	for on: bool in [false, true]:
		var r := {"n": 0, "v": 0.0, "fast": 0, "hard": 0, "stood": 0, "past": 0, "went": {}, "after": 0.0, "k": 0, "worst": 0.0, "in": 0}
		for dice: int in DICE:
			_clock(bells.start - 30 if on else 720.0)
			traffic.hour = 8.0              # as busy both times
			traffic.clear()
			traffic._rng.seed = dice
			signals.focus = mine[0].post.position.lerp(mine[1].post.position, 0.5)
			traffic.focus = signals.focus
			signals.refresh()
			for s in signals.awake:
				s.catch_up = 0
			traffic._find_near()
			traffic.populate()
			for i in SECS * 15:
				if i % 3 < 2:
					signals.step()
				if i % 15 == 0:
					zones.refresh()
				traffic._step()
				if i < 45 * 15:
					continue
				for c in traffic.cars:
					if not c.link.is_empty() or c.beacon:
						continue
					var l := traffic.lane(c.lane)
					for q: Array in l.slow:
						if q[2] not in mine:
							continue
						if c.s >= q[0] and c.s <= q[1]:
							r.went[c.uid] = true
							r.n += 1
							r.v += c.v
							# A few meters to come all the way down to it.
							r.fast += int(c.s > q[0] + 6.0 and c.v > q[2].speed * 1.15 + 0.3)
							r.worst = maxf(r.worst, c.v / q[2].speed)
						elif c.s < q[0] and c.s > q[0] - 90.0:
							r["in"] += 1
							r.hard += int(c.acc < -3.4)
							r.stood += int(c.v < 0.5 and _held_up(c, l, q[0]))
						elif c.s > q[1] + 45.0 and c.s < l.length - 60.0:
							r.after += c.v
							r.k += 1
				if i % 5 == 0:
					r.past += _overlaps()
		got.append(r)
		print("  %s, %s: %d cars, %.1f mph in the zone, at most %.2f of its limit; before it %d of %d hard on the brakes, %d standing; %.1f mph beyond" % [z.name, "flashing" if on else "dark", r.went.size(), r.v / maxi(1, r.n) * 2.237, r.worst, r.hard, r["in"], r.stood, r.after / maxi(1, r.k) * 2.237])
	var dark: Dictionary = got[0]
	var flash: Dictionary = got[1]
	check(dark.went.size() > 8 and flash.went.size() > 8, "%s: cars go through, %d and %d" % [z.name, dark.went.size(), flash.went.size()])
	check(dark.worst > 1.3, "%s: while it is dark nobody slows down for it: %.2f" % [z.name, dark.worst])
	check(flash.fast == 0, "%s: %d times somebody was too fast while it flashed" % [z.name, flash.fast])
	check(flash.went.size() > dark.went.size() * 0.8, "%s: it lets as many through, %d and %d" % [z.name, flash.went.size(), dark.went.size()])
	check(flash.hard <= dark.hard + flash["in"] * 0.01, "%s: nobody brakes hard for it: %d of %d, %d without it" % [z.name, flash.hard, flash["in"], dark.hard])
	check(flash.stood <= dark.stood + flash["in"] * 0.05, "%s: nobody has to stand before it: %d of %d, %d without it" % [z.name, flash.stood, flash["in"], dark.stood])
	check(flash.k == 0 or flash.after / flash.k > z.mph * 0.44704 * 1.15, "%s: beyond it they pick up speed: %.1f mph" % [z.name, flash.after / maxi(1, flash.k) * 2.237])
	check(flash.past <= dark.past + 2, "%s: nobody drives into another: %d, %d without it" % [z.name, flash.past, dark.past])


## Whether a car that stands does so for the zone. In a queue that reaches back from a line, all stand from there on.
func _held_up(c: Traffic.Car, l: Traffic.Lane, from: float) -> bool:
	var front := c.s
	var on := true
	while on:
		on = false
		for o in traffic.cars:
			if o.lane == c.lane and o.link.is_empty() and o.v < 2.0 and o.s > front + 0.1 and o.s - front < 18.0:
				front = o.s
				on = true
	return l.length - front > 25.0 and front < from + 30.0


func _overlaps() -> int:
	var n := 0
	for i in traffic.cars.size():
		var a := traffic.cars[i]
		for j in i:
			var b := traffic.cars[j]
			if a.pos.distance_squared_to(b.pos) < 100.0 and absf(a.pos.y - b.pos.y) < 2.0:
				var d := b.pos - a.pos
				if absf(d.dot(a.dir)) < (a.length + b.length) * 0.5 - 0.6 and absf(d.dot(Vector3(-a.dir.z, 0, a.dir.x))) < 1.4 and a.dir.dot(b.dir) > 0.9:
					n += 1
	return n


# ---------------------------------------------------------------- the children

func _children() -> void:
	for z: Dictionary in zones.zones:
		if not z.has("node") or z.ways.is_empty():
			continue
		var p: Array = world.net.nodes[int(z.node)].p
		var at := Vector3(p[0], p[1], p[-1])
		_clock(SchoolDays.bells(z.id).start - 30)
		signals.focus = at
		traffic.focus = at
		signals.refresh()
		for s in signals.awake:
			s.catch_up = 0
		traffic._find_near()
		traffic.populate()
		peds.clear()
		peds.hour = signals.clock / 3600.0
		peds._rng.seed = 5
		var most := 0
		var crossed := {}
		var hit := 0
		var small := {}
		for i in 240 * 15:
			if i % 3 < 2:
				signals.step()
			traffic.obstacles = peds.in_road()
			traffic._step()
			peds._process(1.0 / 15.0)
			for w in peds.list:
				if w.seed_ >= 0:
					continue
				small[w.node] = true
				if w.stage == 2:
					crossed[w.node] = true
					for c in traffic.cars:
						var d := w.node.position - c.pos
						if absf(d.dot(c.dir)) < c.length * 0.5 and absf(d.dot(c.dir.cross(Vector3.UP))) < 0.9 and absf(d.y) < 2.0:
							hit += 1
			most = maxi(most, peds.list.size())
			if i % 600 == 0:
				await get_tree().process_frame
		print("  %s: %d children in four minutes, %d of them over the street, at most %d people" % [z.name, small.size(), crossed.size(), most])
		check(small.size() >= 3, "%s: children come: %d" % [z.name, small.size()])
		check(crossed.size() >= 1, "%s: and cross the street: %d" % [z.name, crossed.size()])
		check(hit == 0, "%s: no car goes through one: %d" % [z.name, hit])
		check(most <= Pedestrians.MOST + 3, "%s: there are no more people than otherwise: %d" % [z.name, most])
		peds.clear()
		_clock(720.0)
		check(zones.rush(at, 200.0).is_empty(), "%s: none come at noon" % z.name)
