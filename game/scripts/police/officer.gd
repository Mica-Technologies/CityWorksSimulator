class_name Officer
extends RefCounted
## Somebody directing traffic by hand in a junction. What they say to an approach goes before the signal and the signs
## there, for drivers and for people on foot, as long as they can be seen. It keeps count of what came of it: how long
## drivers waited, how long the lines got, who nearly met and who did.
##
## The player gives the words one by one. With `brain` on, the officer gives them alone: one street, then the other,
## the longer line for longer, with the junction empty in between.

const STOP := "stop"
const GO := "go"
const HOLD := "hold"                 # go, but the left turns wait
const DAY := 70.0                    # metres from the stop line at which drivers make out a vest and a raised hand
const DARK := 14.0                   # and at night, with no light in that hand
const WAVE := 7.0                    # seconds in which people step off after they are waved over
const QUEUE := 110.0                 # how far back a line is counted

var site: SignalSite
var traffic: Traffic
var says: Array[String] = []         # to each approach, "" when it has been told nothing
var since: Array[float] = []         # how long ago it was told
var waves := {}                      # number of the crosswalk -> seconds in which people still step off
var vest := true
var wand := true
var night := false
var brain := false
var met := Callable()                # told when two cars meet: (a, b, site)
var clock := 0.0
# What came of it.
var delay := 0.0                     # seconds, of everybody together
var passed := 0
var longest := 0
var near := 0                        # close calls of every kind
var scares := 0                      # those that came of waving on two streets at once
var hits := 0                        # and those who met
var clash := 0.0                     # seconds in which two streets that cross were both told to go
var walked := 0
var walk_clash := 0                  # people waved out in front of a street that was told to go
var orders := 0
var queue: Array[int] = []
var most_wait := 0.0
var _of_lane := {}
var _legs: Array[int] = []           # crosswalk -> the approach it crosses, or -1
var _seen := {}                      # who is on the way across
var _pairs := {}
var _turn := -1
var _stage := "clear"
var _left := 1.5
var _held := 0.0
var _rash := 0.0                     # just after two streets were waved on together
var _told := {}                      # who else has counted for this officer -> what they last said


static func at(t: Traffic, s: SignalSite) -> Officer:
	var o := Officer.new()
	o.site = s
	o.traffic = t
	for i in s.approaches.size():
		o.says.append("")
		o.since.append(0.0)
		o.queue.append(0)
		for l: Dictionary in s.approaches[i].lanes:
			o._of_lane[int(l.id)] = i
	for c: Dictionary in s.d.crosswalks:
		var mid := (_v(c.a) + _v(c.b)) / 2.0
		var best := 9.0
		var leg := -1
		for i in s.approaches.size():
			var d := _v(s.approaches[i].stop).distance_to(mid)
			if d < best:
				best = d
				leg = i
		o._legs.append(leg)
	return o


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func start() -> void:
	traffic.officers[int(site.d.node)] = self


func stop() -> void:
	if traffic.officers.get(int(site.d.node)) == self:
		traffic.officers.erase(int(site.d.node))


# ---------------------------------------------------------------- giving the words

## Tells an approach something. The same again takes nothing back.
func tell(i: int, word_: String) -> void:
	if i < 0 or i >= says.size():
		return
	if says[i] != word_:
		since[i] = 0.0
		orders += 1
	says[i] = word_


func all_stop() -> void:
	for i in says.size():
		tell(i, STOP)


## Waves the people over who wait to cross in front of an approach. How many crosswalks that is.
func wave(i: int) -> int:
	var n := 0
	for k in _legs.size():
		if _legs[k] == i:
			waves[k] = WAVE
			n += 1
	if n > 0 and moving(i):
		walk_clash += 1
	return n


## Which approach lies the way somebody in the junction looks.
func facing(from: Vector3, look: Vector3) -> int:
	var best := 0.35
	var out := -1
	for i in site.approaches.size():
		var h: Array = site.approaches[i].heading
		# A little way back along it: from the middle of the junction the stop lines are close.
		var to := _v(site.approaches[i].stop) - Vector3(h[0], 0, h[1]) * 12.0 - from
		var d := Vector2(to.x, to.z).normalized().dot(Vector2(look.x, look.z).normalized())
		if d > best:
			best = d
			out = i
	return out


## The street an approach comes along, and which way it is headed.
func name_of(i: int) -> String:
	var net := traffic.net
	var leg: Dictionary = net.nodes[int(site.d.node)].legs[int(site.approaches[i].leg)]
	var h: Array = site.approaches[i].heading
	return "%s, %s" % [net.edges[int(leg.e)].name, compass(Vector3(h[0], 0, h[1]))]


static func compass(d: Vector3) -> String:
	if absf(d.x) > absf(d.z):
		return "eastbound" if d.x > 0.0 else "westbound"
	return "southbound" if d.z > 0.0 else "northbound"


# ---------------------------------------------------------------- what drivers and walkers ask

## How far from the stop line the officer is made out.
func reach() -> float:
	return (DARK if not wand else DAY * 0.8) if night else (DAY if vest else DAY * 0.4)


func index(l: Traffic.Lane) -> int:
	return _of_lane.get(l.id, -1)


## What a driver on this lane, so far from the line, has been told.
func word(l: Traffic.Lane, left := 0.0) -> String:
	var i: int = _of_lane.get(l.id, -1)
	return "" if i < 0 or left > reach() else says[i]


## Whether an approach goes, by hand or by a signal nobody has overruled.
func moving(i: int) -> bool:
	return says[i] in [GO, HOLD] or says[i] == "" and site.aspect(site.approaches[i], false) == "G"


func crossing(i: int, j: int) -> bool:
	var a: Array = site.approaches[i].heading
	var b: Array = site.approaches[j].heading
	return absf(float(a[0]) * float(b[0]) + float(a[1]) * float(b[1])) < 0.7


## Whether another street that crosses this approach has been let go as well.
func crossed(i: int) -> bool:
	if i < 0 or not moving(i):
		return false
	for j in says.size():
		if j != i and moving(j) and crossing(i, j):
			return true
	return false


## Whether people may step off here now.
func lets(way: Dictionary) -> bool:
	for k: int in waves:
		if is_same(site.d.crosswalks[k], way):
			return true
	return false


# ---------------------------------------------------------------- what comes of it

## The time that passes for an officer whose streets are run on another player's computer: that one does the counting.
func look_on(dt: float) -> void:
	for i in since.size():
		since[i] += dt
	for k: int in waves.keys():
		waves[k] -= dt
		if waves[k] <= 0.0:
			waves.erase(k)


## What that computer has counted since it last said so: see PoliceShare._tally.
func credit(l: Array) -> void:
	var was: Array = _told.get(l[0], [])
	if was.is_empty() or l[1] < was[1]:
		was = [0, 0, 0.0, 0, 0, 0, 0, 0.0]
	_told[l[0]] = l
	passed += int(l[1]) - int(was[1])
	delay += maxf(0.0, l[2] - was[2])
	near += maxi(0, l[3] - was[3])
	scares += maxi(0, l[4] - was[4])
	hits += maxi(0, l[5] - was[5])
	walked += maxi(0, l[6] - was[6])
	clash += maxf(0.0, l[7] - was[7])
	longest = maxi(longest, l[9])
	most_wait = maxf(most_wait, l[10])
	for i in mini(queue.size(), l[13].size()):
		queue[i] = int(l[13][i])


func step(dt: float) -> void:
	clock += dt
	look_on(dt)
	var bad := false
	for i in says.size():
		queue[i] = 0
		bad = bad or crossed(i)
		for l: Dictionary in site.approaches[i].lanes:
			var lane := traffic.lane(int(l.id))
			for c: Traffic.Car in lane.cars:
				if lane.length - c.s > QUEUE or c.beacon or c.trouble > 0.0:
					continue
				delay += dt * clampf(1.0 - c.v / maxf(lane.speed * 0.85, 1.0), 0.0, 1.0)
				most_wait = maxf(most_wait, c.stopped)
				if c.v < 1.0:
					queue[i] += 1
		longest = maxi(longest, queue[i])
	_rash = maxf(0.0, _rash - dt)
	if bad:
		clash += dt
		_rash = 4.0
	_across()
	if brain:
		_lead(dt)


func _across() -> void:
	var on: Array = traffic._on_node.get(int(site.d.node), [])
	var now := {}
	for c: Traffic.Car in on:
		now[c.uid] = true
		if not _seen.has(c.uid):
			passed += 1
	_seen = now
	for i in on.size():
		for j in range(i + 1, on.size()):
			var a: Traffic.Car = on[i]
			var b: Traffic.Car = on[j]
			if a.link.is_empty() or b.link.is_empty() or a.trouble > 0.0 or b.trouble > 0.0 or a.v < 1.5 or b.v < 1.5 or a.v + b.v < 7.0:
				continue
			if absf(a.dir.dot(b.dir)) > 0.8 or not traffic._cross(a.link, b.link):
				continue
			var key := Vector2i(mini(a.uid, b.uid), maxi(a.uid, b.uid))
			if Crashes._touch(a, b) and _rash > 0.0:
				if _pairs.get(key, "") != "hit":
					_pairs[key] = "hit"
					hits += 1
					if met.is_valid():
						met.call(a, b, site)
						return
			elif not _pairs.has(key) and _soon(a, b):
				_pairs[key] = "near"
				near += 1
				scares += int(_rash > 0.0)


## Whether two cars will pass within a hand's breadth in the next second and a half, as they are going.
static func _soon(a: Traffic.Car, b: Traffic.Car) -> bool:
	var d := Vector2(b.pos.x - a.pos.x, b.pos.z - a.pos.z)
	var v := Vector2(b.dir.x, b.dir.z) * b.v - Vector2(a.dir.x, a.dir.z) * a.v
	var t := -d.dot(v) / maxf(v.length_squared(), 0.01)
	return t > 0.0 and t < 1.5 and (d + v * t).length() < 2.6


## Seconds a driver lost here, on the average.
func average() -> float:
	return delay / maxf(1.0, passed)


## About what a driver loses at the same junction with no signal and nobody there, by the cars an hour that come
## through. Kept on the low side of what the traffic of the game does: see --sweep in police_test.gd.
static func alone(volume: float) -> float:
	return 20.0 + 0.02 * maxf(0.0, volume - 600.0)


## Marks out of `most` for the waits, against a junction left to itself.
static func marks(average_: float, alone_: float, most: int) -> int:
	return clampi(roundi(most * remap(average_ / maxf(alone_, 1.0), 1.4, 0.6, 0.0, 1.0)), 0, most)


# ---------------------------------------------------------------- an officer who manages alone

## Approaches that can go together: those along one street.
func groups() -> Array:
	var out := []
	for i in says.size():
		var put := false
		for g: Array in out:
			if not crossing(g[0], i):
				g.append(i)
				put = true
				break
		if not put:
			out.append([i])
	return out


func _lead(dt: float) -> void:
	var gs := groups()
	_left -= dt
	_held += dt
	if _turn < 0:
		all_stop()
		_turn = 0
	if _stage == "go":
		var here: Array = gs[_turn % gs.size()]
		var coming := false
		var others := false
		for i in says.size():
			if i in here:
				coming = coming or _coming(i)
			else:
				others = others or queue[i] > 0
		if others and (_left <= 0.0 or not coming and _held > 6.0):
			for i: int in here:
				tell(i, STOP)
			_stage = "clear"
			_left = 2.5
		return
	# Nobody goes until the junction is empty, and nobody waits for ever for one who is stuck in it.
	if _left > 0.0 or _left > -6.0 and traffic._on_node.get(int(site.d.node), []).any(func(c: Traffic.Car) -> bool: return c.trouble == 0.0 and c.link.length - c.s > 3.0):
		return
	for k in gs.size():
		_turn = (_turn + 1) % gs.size()
		if gs[_turn].any(func(i: int) -> bool: return queue[i] > 0 or _coming(i)):
			break
	var line := 0
	for i: int in gs[_turn]:
		line = maxi(line, queue[i])
		tell(i, GO)
	for i in says.size():
		if i not in gs[_turn]:
			wave(i)
	_stage = "go"
	_held = 0.0
	_left = clampf(6.0 + line * 2.3, 9.0, 40.0)


func _coming(i: int) -> bool:
	for l: Dictionary in site.approaches[i].lanes:
		var lane := traffic.lane(int(l.id))
		if not lane.cars.is_empty() and lane.length - lane.cars[0].s < 45.0:
			return true
	return false
