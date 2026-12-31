class_name CurbDeal
extends RefCounted
## Who is parked along a block, and what about it is right or wrong. It takes the cars that the map has there, gives each a
## plate and a story, and puts in the ones a call is about. The same dice give the same cars.

const LEAST := 6                     # cars worth a walk
const MOST := 16
## Which zone each beat is about.
const ZONE := {"meters": "meter", "limit": "limit", "marks": "limit", "access": "access", "clean": "clean", "round": "meter"}
const CALLS := ["hydrant", "bus", "driveway", "double"]
const STAY := 100.0                  # minutes for which a car that is right stays right

static var _lots := {}               # map folder -> {square: [[where, kind, paint]]}

var net: Dictionary
var rules: CurbRules
var dir := ""                        # the map's folder
var square: Callable                 # which square of the map a place is in
var dice: RandomNumberGenerator
var cars: Array = []
var hidden: Array = []               # posts whose signs cannot be read
var marks := {}                      # id -> [when, where the valves stood]: an earlier round of somebody else's
var key := Vector2i.ZERO
var now := 0.0
var sure := false                    # the car of a call is really in the way
var stays: Variant = null            # where cars are left on a curb that a sweeper has on its sheet, along the street


static func make(world: World, dice_: RandomNumberGenerator) -> CurbDeal:
	var d := CurbDeal.new()
	d.net = world.net
	d.dir = world.info.dir
	d.square = world.key_at
	d.rules = CurbRules.of(d.dir)
	d.dice = dice_
	return d


# ---------------------------------------------------------------- where

## The curbs where a kind of work can be done at a time.
func places(kind: String, t: float) -> Array:
	return rules.curbs.keys().filter(func(k: Vector2i) -> bool: return suits(kind, k, t))


func suits(kind: String, k: Vector2i, t: float) -> bool:
	var b: Dictionary = rules.curbs[k]
	var n: int = b.stalls.size()
	# A driveway or a bus stop is mostly where nobody may park anyway.
	if n < (LEAST if ZONE.has(kind) else 0 if kind in ["bus", "driveway"] else 3) or n > 26:
		return false
	# Where the sweeper is due, everything else has to wait.
	if kind not in ["clean", "round"] and _has(b, "clean", t, STAY):
		return false
	match kind:
		"hydrant": return b.hydrants.any(func(h: float) -> bool: return _clear(b, h))
		"bus": return int(net.edges[k.x].get("n", 1)) == 1 and not _stops(b).is_empty()
		"driveway": return int(net.edges[k.x].get("n", 1)) == 1 and b.drives.any(func(q: Array) -> bool: return _way_in(b, q))
		"double": return int(net.edges[k.x].get("n", 1)) == 1 and net.edges[k.x].cls != "side"
		"access": return b.zones.any(func(z: Dictionary) -> bool: return _is(z, "access") and not z.posts.is_empty())
	for z: Dictionary in b.zones:
		var r := _rule(z, ZONE[kind])
		if r.is_empty() or _in(b, z) < (LEAST if kind != "round" else 5):
			continue
		match kind:
			"limit": if CurbRules.holds(r, t) and CurbRules.holds(r, t - float(r.limit) - 12.0): return true
			"marks": if CurbRules.holds(r, t) and CurbRules.holds(r, t + float(r.limit) + 40.0) and not _has(b, "clean", t, float(r.limit) + 60.0): return true
			"clean": if CurbRules.holds(r, t + 25.0): return true
			_: if CurbRules.holds(r, t) and CurbRules.holds(r, t + 40.0): return true
	return false


func _rule(z: Dictionary, kind: String) -> Dictionary:
	for i: float in z.regs:
		if rules.regs[int(i)].kind == kind:
			return rules.regs[int(i)]
	return {}


func _is(z: Dictionary, kind: String) -> bool:
	return not z.is_empty() and not _rule(z, kind).is_empty()


func _in(b: Dictionary, z: Dictionary) -> int:
	return b.stalls.filter(func(q: Dictionary) -> bool: return is_same(b.zones[int(q.z)], z)).size()


func _has(b: Dictionary, kind: String, t: float, for_: float) -> bool:
	return b.zones.any(func(z: Dictionary) -> bool: return _is(z, kind) and CurbRules.holds_between(_rule(z, kind), t, t + for_))


## Whether the strip along the curb is there for a car: off the crosswalks and out of the bus stops.
func _clear(b: Dictionary, s: float, posted := false) -> bool:
	return s > 14.0 and s < float(net.edges[int(b.e)].len) - 14.0 and not b.walks.any(func(q: Array) -> bool: return s > q[0] - 5.0 and s < q[1] + 5.0) \
		and not b.zones.any(func(z: Dictionary) -> bool: return (_is(z, "bus") or _is(z, "none") and not posted) and s > z.s[0] - 3.0 and s < z.s[1] + 3.0)


## A driveway with nothing else about it that would be the graver ticket.
func _way_in(b: Dictionary, q: Array) -> bool:
	return _clear(b, (q[0] + q[1]) / 2.0, true) and not b.hydrants.any(func(h: float) -> bool: return h > q[0] - 7.0 and h < q[1] + 7.0)


## Where in the signed bus stops of a block a car is in nothing but the bus's way.
func _stops(b: Dictionary) -> Array:
	var out := []
	for z: Dictionary in b.zones:
		if _is(z, "bus") and not z.posts.is_empty():
			for u: float in [0.5, 0.35, 0.65]:
				var s := lerpf(z.s[0], z.s[1], u)
				if s > 14.0 and s < float(net.edges[int(b.e)].len) - 14.0 and not b.hydrants.any(func(h: float) -> bool: return absf(h - s) < 6.8) \
						and not (b.walks + b.drives).any(func(q: Array) -> bool: return s > q[0] - 4.0 and s < q[1] + 4.0):
					out.append(s)
					break
	return out


func _mid(b: Dictionary, i: int) -> float:
	return (float(b.stalls[i].s[0]) + float(b.stalls[i].s[1])) / 2.0


# ---------------------------------------------------------------- who

## Fills a block for a kind of work, as it is at `t`. Returns the car a call is about, or {}.
func deal(kind: String, k: Vector2i, t: float, hide := false) -> Dictionary:
	key = k
	now = t
	var b: Dictionary = rules.curbs[k]
	var there := _of_map(k)
	for i in b.stalls.size():
		var z: Dictionary = b.zones[int(b.stalls[i].z)]
		if there.has(i) or (_is(z, "access") or _is(z, "load")) and dice.randf() < 0.7:
			_park(i, there.get(i, []))
	# Enough of them to be worth it, and no more than one can look at. The beat's own zone comes first.
	var about: String = ZONE.get(kind, "")
	var free := range(b.stalls.size()).filter(func(i: int) -> bool: return not cars.any(func(c: Dictionary) -> bool: return c.stall == i))
	_shuffle(free)
	free.sort_custom(func(p: int, q: int) -> bool: return _is(b.zones[int(b.stalls[p].z)], about) and not _is(b.zones[int(b.stalls[q].z)], about))
	var many := LEAST + dice.randi() % 3
	while cars.filter(func(c: Dictionary) -> bool: return about == "" or _is(_zone(c), about)).size() < many and not free.is_empty() and cars.size() < MOST:
		_park(free.pop_front(), [])
	while cars.size() > MOST and stays == null:
		cars.remove_at(dice.randi() % cars.size())
	cars.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.s < q.s)
	var of := {}
	if ZONE.has(kind):
		_spoil(kind)
		if hide:
			_hide(about)
	else:
		of = _culprit(kind, b)
	return of


## The cars that the map has in the stalls of a curb: {number of the stall: [kind, paint]}.
func _of_map(k: Vector2i) -> Dictionary:
	var out := {}
	var b: Dictionary = rules.curbs[k]
	for i in b.stalls.size():
		var q: Dictionary = b.stalls[i]
		if not q.has("car"):
			continue
		var p := CurbRules.at(net.edges[k.x], k, _mid(b, i), q.x, q.y)
		for c: Array in _lot(square.call(p)):
			if Vector2(c[0].x - p.x, c[0].z - p.z).length() < 0.8:
				out[i] = [c[1], c[2]]
				break
	return out


## Every parked car of a square of the map.
func _lot(sq: Vector2i) -> Array:
	var all: Dictionary = _lots.get_or_add(dir, {})
	if not all.has(sq):
		var l := []
		var path := dir.path_join("chunks/%d_%d.bin" % [sq.x, sq.y])
		if FileAccess.file_exists(path):
			var inst := PackFile.open(FileAccess.get_file_as_bytes(path)).instances()
			for kind: String in World.PARKED:
				var d: PackedFloat32Array = inst.get("car_" + kind, PackedFloat32Array())
				for i in range(0, d.size(), 16):
					l.append([Vector3(d[i + 3], d[i + 7], d[i + 11]), kind, paint_of(Color(d[i + 12], d[i + 13], d[i + 14]))])
		all[sq] = l
	return all[sq]


## The number of the paint that is most like a color.
static func paint_of(c: Color) -> int:
	var best := 0
	var near := 1e9
	for i in Vehicles.PAINT.size():
		var q: Color = Vehicles.PAINT[i]
		var d := Vector3(q.r - c.r, q.g - c.g, q.b - c.b).length_squared()
		if d < near:
			near = d
			best = i
	return best


func _plate() -> String:
	return "%s%s%s %d%d%d" % ["BCDFGHKLMN"[dice.randi() % 10], "PRSTVWXYZJ"[dice.randi() % 10], "ACEHKMPTXY"[dice.randi() % 10], 1 + dice.randi() % 9, dice.randi() % 10, dice.randi() % 10]


var _n := 0

func _car(s: float, x: float, y: float, look: Array) -> Dictionary:
	var kinds := ["sedan", "suv", "sedan", "suv", "pickup"]
	_n += 1
	return {"id": "c%d" % _n, "e": key.x, "dir": key.y, "s": s, "x": x, "y": y, "face": 1, "stall": -1,
		"kind": look[0] if look else kinds[dice.randi() % kinds.size()], "paint": look[1] if look else dice.randi() % Vehicles.PAINT.size(), "plate": _plate(),
		"from": now - dice.randf_range(4.0, 40.0), "to": now + dice.randf_range(STAY + 140.0, 600.0), "tire": dice.randi() % 156}


## Somebody who does it right, in a stall.
func _park(i: int, look: Array) -> Dictionary:
	var b: Dictionary = rules.curbs[key]
	var q: Dictionary = b.stalls[i]
	var c := _car(_mid(b, i), q.x, q.y, look)
	c.stall = i
	var z := _zone(c)
	if _is(z, "meter"):
		c.paid = now + dice.randf_range(STAY * 0.6, STAY + 20.0)
		c.meter = c.paid
	if _is(z, "limit"):
		c.from = now - dice.randf_range(3.0, 20.0)
	if _is(z, "access"):
		c.card = "ok"
	if _is(z, "load"):
		c.load = true
		c.kind = "van"
	cars.append(c)
	return c


func _zone(c: Dictionary) -> Dictionary:
	return rules.curbs[key].zones[int(rules.curbs[key].stalls[c.stall].z)] if c.stall >= 0 else {}


func _shuffle(l: Array) -> void:
	for i in range(l.size() - 1, 0, -1):
		var k := dice.randi() % (i + 1)
		var q: Variant = l[i]
		l[i] = l[k]
		l[k] = q


## Some of them are not right, and some only look as if they were not.
func _spoil(kind: String) -> void:
	var mine := cars.filter(func(c: Dictionary) -> bool: return _is(_zone(c), ZONE[kind]))
	_shuffle(mine)
	var bad := clampi(roundi(mine.size() * dice.randf_range(0.25, 0.45)), 2 if mine.size() > 3 else 1, 5)
	match kind:
		"meters", "round":
			_meters(mine, bad)
		"access":
			for c: Dictionary in mine:
				c.card = ["", "old", "ok"][dice.randi() % 3]
			if not mine.is_empty() and mine.all(func(c: Dictionary) -> bool: return c.card == "ok"):
				mine[0].card = ""
			var rest := cars.filter(func(c: Dictionary) -> bool: return _is(_zone(c), "meter"))
			_shuffle(rest)
			_meters(rest, mini(2, rest.size() / 3))
		"limit":
			_earlier(mine, bad)
		"marks":
			_later(mine, bad)
		"clean":
			_swept(mine)
	for c: Dictionary in cars:
		if c.get("load", false) and kind in ["round", "access"] and dice.randf() < 0.6:
			c.load = false
			c.kind = "sedan"
	if kind in ["round", "clean"]:
		var l := cars.filter(func(c: Dictionary) -> bool: return c.stall >= 0 and rules.wrongs(c, now).is_empty())
		if not l.is_empty() and dice.randf() < 0.7:
			l[dice.randi() % l.size()].face = -1
	if kind == "round":
		_extra()


func _meters(mine: Array, bad: int) -> void:
	for n in mine.size():
		var c: Dictionary = mine[n]
		if n < bad:
			c.paid = now - dice.randf_range(6.0, 70.0) if dice.randf() < 0.7 else 0.0
			c.meter = c.paid
			c.from = minf(c.from, now - 15.0)
		elif n == bad:
			# The meter says that the time is up. The driver has paid with a phone.
			c.meter = now - dice.randf_range(3.0, 20.0)
			c.phone = true


## Second time around: somebody marked the tires a little longer ago than the limit.
func _earlier(mine: Array, bad: int) -> void:
	for n in mine.size():
		var c: Dictionary = mine[n]
		var limit := float(_rule(_zone(c), "limit").limit)
		var then := now - limit - dice.randf_range(6.0, 11.0)
		if n < bad:
			c.from = then - dice.randf_range(2.0, 30.0)
			marks[c.id] = [then, c.tire]
		else:
			c.from = now - dice.randf_range(4.0, limit * 0.3)
			if n <= bad + 1:
				# It went away and came back.
				marks[c.id] = [then, (int(c.tire) + 5 + dice.randi() % 100) % 156]


## First time around: some will still be there when the time is up.
func _later(mine: Array, bad: int) -> void:
	for n in mine.size():
		var c: Dictionary = mine[n]
		var limit := float(_rule(_zone(c), "limit").limit)
		c.from = now - dice.randf_range(3.0, 25.0)
		c.to = now + limit + 400.0
		if n < bad:
			continue
		c.to = now + dice.randf_range(limit * 0.5, limit * 0.75)
		if n > bad and dice.randf() < 0.5:
			continue
		# The place is taken again: by the same car, or by another.
		var d := c.duplicate()
		_n += 1
		d.id = "c%d" % _n
		d.from = c.to + limit * dice.randf_range(0.05, 0.15)
		d.to = now + limit + 400.0
		d.tire = (int(c.tire) + 7 + dice.randi() % 90) % 156
		if n != bad:
			d.plate = _plate()
			d.paint = dice.randi() % Vehicles.PAINT.size()
		cars.append(d)


## Most have moved for the sweeper.
func _swept(mine: Array) -> void:
	if stays != null:
		# The sweeper's route goes around these, and has the rest of the curb free.
		cars = cars.filter(_stayed)
		return
	var stay := mini(mine.size(), 3 + dice.randi() % 3)
	for n in mine.size():
		if n >= stay:
			cars.erase(mine[n])


func _stayed(c: Dictionary) -> bool:
	return Array(stays).any(func(s: float) -> bool: return absf(s - float(c.s)) < 1.0)


## Whether any car left on the curb is there against the cleaning sign.
func worth_it(k: Vector2i) -> bool:
	var b: Dictionary = rules.curbs[k]
	return range(b.stalls.size()).any(func(i: int) -> bool: return b.stalls[i].has("car") and _is(b.zones[int(b.stalls[i].z)], "clean") and _stayed({"s": _mid(b, i)}))


## What else an officer meets on a round: a hydrant, or the corner.
func _extra() -> void:
	var b: Dictionary = rules.curbs[key]
	var spots: Array = b.hydrants.filter(func(h: float) -> bool: return _clear(b, h))
	for q: Array in b.yellow:
		if q[1] - q[0] > 4.5 and not b.hydrants.any(func(h: float) -> bool: return h > q[0] - 1.0 and h < q[1] + 1.0) and not b.walks.any(func(w: Array) -> bool: return w[1] > q[0] and w[0] < q[1]):
			spots.append((q[0] + q[1]) / 2.0)
	if not spots.is_empty():
		_put(spots[dice.randi() % spots.size()])


## A car where there is no stall. Whoever stood in its way is not there. `beside`: in the second row, next to that one.
func _put(s: float, beside := {}) -> Dictionary:
	var v := rules.curb(key, s)
	var c := _car(s, v.x - 1.05, v.y, [])
	# Without a parking strip it stands in the lane, and the traffic has to know.
	c.lane = v.x - 2.1 < int(net.edges[key.x].get("n", 1)) * 3.5
	if beside.is_empty():
		cars = cars.filter(func(q: Dictionary) -> bool: return absf(q.s - s) >= 5.6)
	else:
		c.x = float(beside.x) - 2.2
		c.out = true
	cars.append(c)
	return c


## The car that somebody has called about. Now and then it stands beside the place they mean, and is right by a hair.
func _culprit(kind: String, b: Dictionary) -> Dictionary:
	var spots := []
	match kind:
		"double":
			var mid := cars.filter(func(c: Dictionary) -> bool: return c.s > 25.0 and c.s < float(net.edges[key.x].len) - 25.0)
			var by: Dictionary = (mid if not mid.is_empty() else cars)[dice.randi() % (mid if not mid.is_empty() else cars).size()]
			return _put(by.s, by)
		"bus": spots = _stops(b)
		"hydrant": spots = b.hydrants.filter(func(h: float) -> bool: return _clear(b, h))
		"driveway": spots = b.drives.filter(func(q: Array) -> bool: return _way_in(b, q)).map(func(q: Array) -> float: return (q[0] + q[1]) / 2.0)
	var s: float = spots[dice.randi() % spots.size()]
	if kind != "bus" and not sure and dice.randf() < 0.2:
		for i in b.stalls.size():
			if absf(_mid(b, i) - s) > 12.0:
				continue
			var c := _park(i, [])
			if rules.wrongs(c, now).is_empty():
				cars = cars.filter(func(q: Dictionary) -> bool: return q.stall != i or is_same(q, c))
				return c
			cars.erase(c)
	return _put(s + dice.randf_range(-0.8, 0.8))


## One sign that nobody can read: a bag has been pulled over it. The cars it speaks for are in the clear.
func _hide(about: String) -> void:
	var l := []
	for z: Dictionary in rules.curbs[key].zones:
		if _is(z, about) and z.posts.size() > 1:
			l.append_array(z.posts.map(func(i: float) -> int: return int(i)))
	_shuffle(l)
	var wrong := func(without: Array) -> int: return cars.filter(func(c: Dictionary) -> bool: return about in rules.wrongs(c, now + 25.0, without)).size()
	for i: int in l:
		var left: int = wrong.call([i])
		if left >= 1 and left < wrong.call([]):
			hidden = [i]
			return
