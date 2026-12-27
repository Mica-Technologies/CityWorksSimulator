class_name PoliceShare
extends Node
## An officer at work, for the others in the company. The computer that runs the streets for everybody near by drives the
## cars, so it has to know what an officer on another one tells them. Each officer has one row, in plain values: where
## they stand, what they have told whom, and what their job puts in the street. Whoever runs the streets there puts up
## a second Officer that says the same, and sends back what came of it.
##
## It does nothing, and costs nothing, while nobody else is on a detail.

const OFTEN := 0.25                  # seconds between two counts sent back
const TALLY := 14

var traffic: Traffic
var sites: Array = []
var rail: Railway
var peds: Pedestrians
var details: PoliceDetails
var meet := Callable()               # what happens when two cars are waved into each other: see Officer.met
var mine := Callable()               # gives this player's own row, {} with no job in hand
var counted := Callable()            # told what came of this player's own words
var me := func() -> int: return Party.me()
var leads := func(id: int) -> bool: return Party.led == 0 and id in Party.followers
var rows := {}                       # "2" -> {d: what they say, post, up, run, ...}
var sirens := {}                     # "2" -> the vehicle of theirs whose siren is on
var _ways := {}                      # "2" -> its RightOfWay, while their streets are run from here
var where := func(id: int) -> Variant: return Party.mates[id].truck_at if Party.mates.has(id) and is_instance_valid(Party.mates[id]) else null
var tallies := {}                    # "2" -> what came of it: see _tally
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_process(false)


func tables() -> Array:
	return [["police.posts", _posts, hear, false, Callable(), func(k: Variant, v: Variant) -> bool: return Fit.word(k, 20) and (v == null or Fit.plain(v, 2000) and sound(v))],
		["police.tally", func() -> Dictionary: return tallies, _hear_tally, false, Callable(), func(k: Variant, v: Variant) -> bool: return Fit.word(k, 20) and (v == null or tally(v))],
		["sirens", _sounding, _hear_siren, false, Callable(), func(k: Variant, v: Variant) -> bool: return Fit.word(k, 20) and (v == null or siren(v))],
		["police.details", details.words, details.hear, false, Callable(), details.fits]]


func _posts() -> Dictionary:
	var out := {}
	for k: String in rows:
		out[k] = rows[k].d
	var own: Dictionary = mine.call() if mine.is_valid() else {}
	if not own.is_empty():
		out[str(me.call())] = own
	return out


# ---------------------------------------------------------------- sirens

## Drivers pull over for the siren of a player whose streets somebody else runs, too: it is told of here.
func _sounding() -> Dictionary:
	var out := sirens.duplicate()
	if RightOfWay.sounding != "":
		out[str(me.call())] = RightOfWay.sounding
	return out


static func siren(v: Variant) -> bool:
	return v is String and v in ["police", "engine", "ambulance"]


func _hear_siren(key: Variant, v: Variant) -> void:
	if not key is String or key == str(me.call()):
		return
	if siren(v):
		sirens[key] = v
	else:
		sirens.erase(key)
		if _ways.has(key):
			_ways[key].off(traffic)
			_ways.erase(key)
	_rest()


func _make_way(delta: float) -> void:
	for key: String in sirens:
		var at: Variant = where.call(int(key)) if not traffic.led and leads.call(int(key)) else null
		if at == null:
			if _ways.has(key):
				_ways[key].off(traffic)
				_ways.erase(key)
			continue
		if not _ways.has(key):
			_ways[key] = RightOfWay.new(sirens[key], {"engine": 9.9, "ambulance": 7.2}.get(sirens[key], 4.7))
			_ways[key].own = false
		_ways[key].step(delta, true, traffic, at, 0.0)


func _rest() -> void:
	set_process(not rows.is_empty() or not sirens.is_empty())


# ---------------------------------------------------------------- what others say

func hear(key: Variant, v: Variant) -> void:
	if not key is String or key == str(me.call()):
		return
	if v == null:
		if rows.has(key):
			_end(rows[key])
			rows.erase(key)
		tallies.erase(key)
	elif sound(v):
		if rows.has(key) and rows[key].d.post != v.post:
			_end(rows[key])
			rows.erase(key)
		if not rows.has(key):
			rows[key] = {"d": v, "post": _make(v.post), "up": false, "run": false, "waves": v.waves.duplicate(), "kids": v.kids, "train": v.train, "scene": [], "car": null, "gates": -1, "dark": {}, "pour": 0.0, "hits": 0}
			if rows[key].post is HandPost:
				rows[key].hits = rows[key].post.struck()
		_say(rows[key], v)
	_rest()


## Whether a row is made as they all are. It comes from another computer.
func sound(v: Variant) -> bool:
	if not v is Dictionary:
		return false
	for q: Array in [["by", TYPE_INT], ["post", TYPE_ARRAY], ["on", TYPE_BOOL], ["counts", TYPE_BOOL], ["says", TYPE_ARRAY], ["sees", TYPE_ARRAY], ["at", TYPE_VECTOR3], ["waves", TYPE_DICTIONARY], ["pour", TYPE_ARRAY], ["kids", TYPE_ARRAY], ["train", TYPE_ARRAY], ["car", TYPE_ARRAY], ["scene", TYPE_ARRAY], ["gates", TYPE_INT], ["dark", TYPE_INT]]:
		if typeof(v.get(q[0])) != q[1]:
			return false
	var p: Array = v.post
	var lanes := traffic.net.lanes.size() as int
	return (p.is_empty() or p.size() == 2 and p[0] is String and p[0] == "node" and p[1] is int or p.size() == 5 and p[0] is String and p[0] == "edge" and p[1] is int and p[1] >= 0 and p[1] < traffic.net.edges.size() and p.slice(2).all(Wire.num)) \
		and v.says.all(func(w: Variant) -> bool: return w in ["", Officer.STOP, Officer.GO, Officer.HOLD]) \
		and v.sees.size() == 3 and v.sees.all(func(b: Variant) -> bool: return b is bool) \
		and v.waves.keys().all(func(k: Variant) -> bool: return k is int and v.waves[k] is int) \
		and (v.pour.is_empty() or v.pour.size() == 2 and Wire.num(v.pour[0]) and v.pour[0] > 0.5 and v.pour[1] is Array and not v.pour[1].is_empty() and v.pour[1].all(func(q: Variant) -> bool: return q is Array and q.size() == 3 and q[0] is int and q[0] >= 0 and q[0] < lanes and Wire.num(q[1]) and q[2] is int)) \
		and (v.kids.is_empty() or v.kids.size() == 4 and v.kids.all(func(n: Variant) -> bool: return n is int) and v.kids[2] in range(1, 9)) \
		and (v.train.is_empty() or v.train.size() == 5 and v.train[0] is int and v.train[1] is int and v.train[2] in ["freight", "passenger"] and Wire.num(v.train[3]) and v.train[4] in [1, -1]) \
		and (v.car.is_empty() or v.car.size() == 4 and v.car[0] is int and v.car[0] >= 0 and v.car[0] < lanes and Wire.num(v.car[1]) and Vehicles.LENGTH.has(v.car[2]) and v.car[3] is Color) \
		and (v.scene.is_empty() or v.scene.size() == 2 and Wire.spot(v.scene[0]) and Wire.num(v.scene[1]) and v.scene[1] < 60.0)


func site_at(node: int) -> SignalSite:
	for s: SignalSite in sites:
		if int(s.d.node) == node:
			return s
	return null


## From ["edge", which, where the one end is, the other, how far before them cars stop].
static func hand_post(t: Traffic, p: Array) -> HandPost:
	return HandPost.make(t, p[1], p[2], p[3], p[4])


func _make(p: Array) -> RefCounted:
	if p.is_empty():
		return null
	if p[0] == "edge":
		return hand_post(traffic, p)
	var s := site_at(p[1])
	if s == null:
		return null
	var o := Officer.at(traffic, s)
	o.met = meet
	return o


func _say(q: Dictionary, v: Dictionary) -> void:
	q.d = v
	var o: RefCounted = q.post
	if o:
		o.vest = v.sees[0]
		o.wand = v.sees[1]
		o.night = v.sees[2]
		for i in mini(v.says.size(), o.says.size()):
			if o.says[i] != v.says[i]:
				o.tell(i, v.says[i])
		for k: int in v.waves:
			if q.waves.get(k, 0) != v.waves[k]:
				q.waves[k] = v.waves[k]
				if o is Officer and k >= 0 and k < o._legs.size():
					o.waves[k] = Officer.WAVE
	# A signal with no power and gates that are out are so for everybody, whoever runs the streets.
	if q.gates != v.gates:
		_gates(q.gates, false)
		q.gates = v.gates
		_gates(q.gates, true)
	var node: int = q.dark.get("node", -1)
	if node != v.dark:
		if node >= 0:
			PoliceTrade.lighten(q.dark.site, q.dark.was)
		q.dark = {}
		var s := site_at(v.dark) if v.dark >= 0 else null
		if s:
			q.dark = {"node": v.dark, "site": s, "was": PoliceTrade.darken(s)}


func _gates(i: int, out: bool) -> void:
	if rail == null or i < 0 or i >= rail.crossings.size():
		return
	if out:
		rail.crossings[i].failed = true
	else:
		rail.crossings[i].erase("failed")


func _end(q: Dictionary) -> void:
	_stand_down(q)
	_gates(q.gates, false)
	if not q.dark.is_empty():
		PoliceTrade.lighten(q.dark.site, q.dark.was)


## These streets are no longer run from here, or the officer has gone.
func _stand_down(q: Dictionary) -> void:
	if q.up:
		q.post.stop()
		q.up = false
	_tow(q)
	q.run = false


func _tow(q: Dictionary) -> void:
	if q.car != null and q.car in traffic.cars:
		traffic._remove(traffic.cars.find(q.car))
	q.car = null


# ---------------------------------------------------------------- where the streets are run from here

func _process(delta: float) -> void:
	if not sirens.is_empty():
		_make_way(delta)
	_t -= delta
	var count := _t <= 0.0
	if count:
		_t = OFTEN
	for key: String in rows:
		var q: Dictionary = rows[key]
		var run: bool = not traffic.led and leads.call(int(q.d.by))
		if not run:
			if q.run:
				_stand_down(q)
			# What was asked for while somebody else ran them is theirs to do.
			q.kids = q.d.kids
			q.train = q.d.train
			q.scene = q.d.scene
			continue
		q.run = true
		_run(q, delta)
		if count:
			if q.d.car.is_empty():
				_tow(q)
			elif q.car == null or q.car not in traffic.cars:
				q.car = put_car(traffic, q.d.car)
			if q.post:
				tallies[key] = _tally(q)


func _run(q: Dictionary, delta: float) -> void:
	var d: Dictionary = q.d
	if q.scene != d.scene:
		q.scene = d.scene
		if not d.scene.is_empty():
			clear(traffic, d.scene[0], d.scene[1])
	# The work zone comes by another table, before this or after it. Cars that are let past its line may not be stopped
	# again in the middle of the work: nobody at either end could go on then.
	if q.post is HandPost and not q.has("lined"):
		for f: FlagZone in traffic.flags.values():
			if q.post.line_up(f):
				q.lined = true
				break
	if q.post and q.up != d.on:
		q.up = d.on
		if d.on:
			q.post.start()
		else:
			q.post.stop()
	if d.on:
		# Drivers go round somebody who stands there and directs them.
		for o: Array in traffic.obstacles:
			if o.size() == 2 and o[1] == 0.5 and (o[0] as Vector3).distance_squared_to(d.at) < 2.5:
				o.append(true)
	elif d.counts and q.post is Officer:
		q.post.step(delta)
	if not d.pour.is_empty():
		q.pour -= delta
		if q.pour <= 0.0:
			q.pour = float(d.pour[0])
			pour(traffic, d.pour[1], _rng)
	if q.kids != d.kids:
		q.kids = d.kids
		var s: SignalSite = q.post.site if q.post is Officer else null
		if s and peds and not d.kids.is_empty() and d.kids[1] >= 0 and d.kids[1] < s.d.crosswalks.size():
			peds.group(s, d.kids[1], d.kids[2], clampi(d.kids[3], 0, 1))
	if q.train != d.train:
		q.train = d.train
		if rail and not d.train.is_empty() and d.train[1] >= 0 and d.train[1] < rail.crossings.size():
			rail.send(d.train[1], d.train[2], clampf(d.train[3], 20.0, 120.0), d.train[4])


## [who counted, cars through, seconds lost, close calls, those from waving on two streets, crashes, people across,
## seconds two streets went together, cars hit by a train, longest line, longest wait, waiting to cross, crossing, lines]
func _tally(q: Dictionary) -> Array:
	if q.post is HandPost:
		# Its own computer sees all of the rest in the cars it is shown.
		return [me.call(), 0, 0.0, 0, 0, 0, 0, 0.0, q.post.struck() - int(q.hits), 0, 0.0, 0, 0, []]
	var o: Officer = q.post
	var by := [0, 0]
	if peds and not q.d.kids.is_empty() and q.d.kids[1] >= 0 and q.d.kids[1] < o.site.d.crosswalks.size():
		by = on_foot(peds, o.site, o.site.d.crosswalks[q.d.kids[1]])
	return [me.call(), o.passed, snappedf(o.delay, 0.1), o.near, o.scares, o.hits, o.walked, snappedf(o.clash, 0.1), 0, o.longest, snappedf(o.most_wait, 1.0), by[0], by[1], Array(o.queue)]


static func tally(v: Variant) -> bool:
	return v is Array and v.size() == TALLY and v[0] is int and v.slice(1, 13).all(Wire.num) and v[13] is Array and v[13].size() < 100 and v[13].all(Wire.num)


func _hear_tally(key: Variant, v: Variant) -> void:
	if not key is String:
		return
	if v == null:
		tallies.erase(key)
	elif tally(v):
		tallies[key] = v
		if key == str(me.call()) and counted.is_valid():
			counted.call(v)


# ---------------------------------------------------------------- what an officer's own computer does the same way

## How many wait at a crosswalk, and how many are on it.
static func on_foot(p: Pedestrians, s: SignalSite, way: Dictionary) -> Array:
	var out := [0, 0]
	for w in p.list:
		if w.site == s and w.stage in [1, 2] and is_same(w.way, way):
			out[w.stage - 1] += 1
	return out


## One more car out of [[lane, how far along it, which way it goes at the end, or -1], ...].
static func pour(t: Traffic, from: Array, rng: RandomNumberGenerator) -> void:
	var q: Array = from[rng.randi() % from.size()]
	var c := t.pour(q[0], clampf(q[1], 6.0, maxf(6.0, t.lane(q[0]).length - 10.0)))
	if c and q[2] >= 0 and q[2] < t.lane(q[0]).next.size():
		c.want = q[2]


static func clear(t: Traffic, at: Vector3, r: float) -> void:
	for i in range(t.cars.size() - 1, -1, -1):
		# Flat: a place on a street is known without its height.
		if Vector2(t.cars[i].pos.x - at.x, t.cars[i].pos.z - at.z).length() < r and t.cars[i].trouble == 0.0:
			t._remove(i)


## A car that has quit in its lane: [lane, how far along, kind, paint].
static func put_car(t: Traffic, d: Array) -> Traffic.Car:
	var c := t.pour(d[0], clampf(d[1], 6.0, t.lane(d[0]).length), true)
	c.kind = d[2]
	c.length = Vehicles.LENGTH[c.kind]
	c.paint = d[3]
	c.v = 0.0
	c.trouble = 1.0
	return c
