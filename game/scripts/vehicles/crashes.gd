class_name Crashes
extends Node3D
## Crashes that happen where the player can see them: a driver runs the red, drifts off into a pole, or
## does not see that the queue has stopped. The cars become physics bodies, what they hit is really hit,
## and the street deals with it: traffic goes round, the police come, and there may be work in it.

const FAR := 120.0
## Seconds between crashes, on the average, by the setting: off, rare, normal, often.
const EVERY := [0.0, 2700.0, 1100.0, 350.0]

var traffic: Traffic
var signals: Signals
var world: World
var jobs: Jobs
var peds: Pedestrians
var events: Array[Dictionary] = []
var by_chance: bool = not GameState.automated    # tests set crashes off themselves
var slick := Callable()              # how much likelier a crash is at a place, in winter
var held := Callable()               # whether a crash still waits for a dispatcher to send somebody
var towing := Callable()             # whether a tow truck is on its way to a crash, or at work there
var kept := Callable()               # whether somebody is still at work at a crash: it stays until they are done
var sender := Callable()             # finds a patrol car its way to a place: gives the car, or null
var leaves := Callable()             # whether the officer still has to walk back to the car: then it stays until they have
var _pair := {}                     # two cars about to meet: {a, b, site, t}
var _t := 0.0
var _made := 0                       # crashes so far: each has its number
var _rng := RandomNumberGenerator.new()
static var _soft: Texture2D


func _ready() -> void:
	Dice.shake(_rng, "crashes")
	# Made now, while the map loads: each takes long enough to be seen as a hitch.
	Sounds.siren()
	for k: String in ["crash", "skid", "fall", "zap"]:
		Sounds.small(k)
	soft()
	traffic.after_step = _watch


## A soft round blot, for steam and puddles.
static func soft() -> Texture2D:
	if _soft == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.55))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(0.5, 0.0)
		t.width = 96
		t.height = 96
		_soft = t
	return _soft


## Forgets everything, when the player goes elsewhere: all but a crash an officer has in hand.
func clear() -> void:
	_let_off()
	for e in events.duplicate():
		if not e.kept:
			_close(e)


# ---------------------------------------------------------------- when

func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		var every: float = EVERY[GameState.crashes]
		if by_chance and every > 0.0 and events.is_empty() and _pair.is_empty():
			for s in _close_by():
				# A dark or flashing signal is a dangerous one, and so is a yellow that is too short.
				# With somebody directing traffic there, people look.
				if traffic.officers.has(int(s.d.node)):
					continue
				var risk := 9.0 if s.cab.mode == Cabinet.DARK and not s.approaches[0].get("signed", false) else 6.0 if s.cab.mode != Cabinet.NORMAL else (3.0 if not s.ctl.audit().is_empty() else 1.0)
				if slick.is_valid():
					risk *= float(slick.call(s.at))
				if _rng.randf() < 0.5 * risk / every:
					happen(s)
					break
	for e in events.duplicate():
		_live(e, delta)


func _close_by() -> Array:
	return signals.awake.filter(func(s: SignalSite) -> bool: return s.catch_up <= 0 and not Hybrid.is_one(s.d) and traffic.foci.gap(s.at, traffic.focus) < FAR)


## Tries to set one off at a signal. False when no two cars are placed for it just now.
func happen(s: SignalSite, how := "") -> bool:
	var ways := ["angle", "pole", "rear"] if how == "" else [how]
	if how == "":
		Dice.shuffle(ways)
	for w: String in ways:
		match w:
			"angle":
				if _angle(s): return true
			"pole":
				if _pole(s): return true
			"rear":
				if _rear(s): return true
	return false


# ---------------------------------------------------------------- how

const LIGHT := ["sedan", "suv", "pickup", "van"]

## One driver does not stop for the red, and meets another who has the green.
func _angle(s: SignalSite) -> bool:
	var into: Array[Traffic.Car] = []
	for a: Dictionary in s.approaches:
		for x: Dictionary in a.lanes:
			var l := traffic.lane(int(x.id))
			if not l.cars.is_empty() and l.cars[0].want >= 0 and l.next[l.cars[0].want].mv == "T" and l.cars[0].trouble == 0.0 and not l.cars[0].beacon:
				into.append(l.cars[0])
	var best := {}
	var least := 6.0
	for r in into:
		var lr := traffic.lane(r.lane)
		if r.kind not in LIGHT or s.aspect(lr.ap) in ["G", "GA"] or r.v < 5.0:
			continue
		for x in into:
			var lx := traffic.lane(x.lane)
			if x == r or s.aspect(lx.ap) in ["R", "Y"] or x.v < 5.0:
				continue
			var m := _meet(lr.next[r.want], lx.next[x.want])
			if m.is_empty():
				continue
			var t: float = (lx.length - x.s + m[1]) / x.v
			var v: float = (lr.length - r.s + m[0]) / maxf(t, 0.1)
			if t > 0.7 and t < 5.0 and v > 8.0 and v < 20.0 and absf(v - r.v) < least:
				least = absf(v - r.v)
				best = {"a": r, "b": x, "site": s, "t": t + 1.2, "v": v}
	if best.is_empty():
		return false
	best.why = why(s, best.a, best.b)
	best.a.run = best.v
	best.b.run = best.b.v
	_pair = best
	return true


## How far along each of two ways across a junction they cross, or empty.
func _meet(a: Dictionary, b: Dictionary) -> Array:
	for i in a.pts.size() - 1:
		for j in b.pts.size() - 1:
			var p: Variant = Geometry2D.segment_intersects_segment(Vector2(a.pts[i].x, a.pts[i].z), Vector2(a.pts[i + 1].x, a.pts[i + 1].z), Vector2(b.pts[j].x, b.pts[j].z), Vector2(b.pts[j + 1].x, b.pts[j + 1].z))
			if p != null:
				return [a.cum[i] + Vector2(a.pts[i].x, a.pts[i].z).distance_to(p), b.cum[j] + Vector2(b.pts[j].x, b.pts[j].z).distance_to(p)]
	return []


## Somebody looking at something else drives into the back of the queue.
func _rear(s: SignalSite) -> bool:
	for a: Dictionary in s.approaches:
		for x: Dictionary in a.lanes:
			var l := traffic.lane(int(x.id))
			for i in range(1, l.cars.size()):
				var c: Traffic.Car = l.cars[i]
				var q: Traffic.Car = l.cars[i - 1]
				var gap := q.s - q.length - c.s
				if c.v > 7.0 and q.v < 1.0 and gap > 5.0 and gap < 45.0 and c.kind in LIGHT and q.trouble == 0.0 and not q.beacon and not c.beacon:
					c.run = c.v
					q.run = q.v
					_pair = {"a": c, "b": q, "site": s, "t": gap / c.v + 1.5, "why": why(s, c, q, "too_close")}
					return true
	return false


## A car leaves the road and heads for a signal pole.
func _pole(s: SignalSite) -> bool:
	if jobs and jobs.active.get("site") == s or not s.fallen.is_empty() or not _pole_free(s):
		return false
	var space := get_world_3d().direct_space_state
	for pi in s.d.poles.size():
		var p: Dictionary = s.d.poles[pi]
		if p.kind not in ["mast", "post", "pedestal"]:
			continue
		var at := Vector3(p.p[0], p.p[1], p.p[2])
		for c in traffic.cars:
			var to := at - c.pos
			to.y = 0.0
			var far := to.length()
			if c.kind not in LIGHT or c.beacon or c.v < 7.0 or far < 9.0 or far > 40.0 or absf(c.dir.signed_angle_to(to, Vector3.UP)) > 0.42:
				continue
			# Nothing between them but the pole.
			var from := c.pos + c.dir * (c.length * 0.5 + 0.4) + Vector3(0, 0.7, 0)
			var q := PhysicsRayQueryParameters3D.create(from, Vector3(at.x, at.y + 0.7, at.z), 3)
			var hit := space.intersect_ray(q)
			if hit.is_empty() or not hit.collider.has_meta("pole") or int(hit.collider.get_meta("pole")) != pi:
				continue
			var e := _open(s, "pole")
			e.why = why(s, c, null, "left_road")
			var w := _throw(e, c)
			w.head_for(at, maxf(c.v, 10.5))
			_noise(e, "skid", c.pos)
			return true
	return false


func _pole_free(s: SignalSite) -> bool:
	return jobs == null or not jobs.open.any(func(j: Dictionary) -> bool: return j.site == s)


## After every step of the traffic: have the two met?
func _watch() -> void:
	if _pair.is_empty():
		return
	_pair.t -= Traffic.STEP
	var a: Traffic.Car = _pair.a
	var b: Traffic.Car = _pair.b
	if a not in traffic.cars or b not in traffic.cars or _pair.t < 0.0:
		_let_off()
		return
	if not _touch(a, b):
		return
	var e := _open(_pair.site, "angle" if absf(a.dir.dot(b.dir)) < 0.7 else "rear")
	e.why = _pair.why
	_pair = {}
	_throw(e, a).let_go()
	_throw(e, b).let_go()


## Two cars have met by themselves, waved on together by somebody directing traffic.
func meet(a: Traffic.Car, b: Traffic.Car, s: SignalSite) -> void:
	if a not in traffic.cars or b not in traffic.cars or events.size() > 1:
		return
	_let_off()
	var e := _open(s, "angle")
	e.why = why(s, a, b, "waved_on")
	_throw(e, a).let_go()
	_throw(e, b).let_go()


## What brought it about, kept for whoever has to find out: {cause, a, b}, each driver with what they were shown.
## The first is the one who should have stopped.
func why(s: SignalSite, a: Traffic.Car, b: Traffic.Car, cause := "") -> Dictionary:
	var out := {"cause": cause, "a": _of(s, a), "b": _of(s, b) if b else {}}
	if cause == "":
		out.cause = "dark" if s.cab.mode != Cabinet.NORMAL else "ran_red"
	return out


func _of(s: SignalSite, c: Traffic.Car) -> Dictionary:
	if c.lane < 0:
		return {"kind": c.kind, "color": color_name(c.paint), "street": s.d.name, "way": Officer.compass(c.dir), "speed": c.v, "saw": ""}
	var l := traffic.lane(int(c.link.from) if not c.link.is_empty() else c.lane)
	return {"kind": c.kind, "color": color_name(c.paint), "street": traffic.net.edges[l.edge].name, "way": Officer.compass((l.pts[-1] - l.pts[-2]).normalized()), "speed": c.v, "saw": s.aspect(l.ap) if l.site == s else ""}


const COLORS := {"white": Color(0.85, 0.85, 0.83), "silver": Color(0.55, 0.56, 0.58), "gray": Color(0.25, 0.26, 0.28), "black": Color(0.03, 0.03, 0.035), "red": Color(0.50, 0.04, 0.04), "blue": Color(0.06, 0.14, 0.40), "green": Color(0.06, 0.24, 0.12), "tan": Color(0.55, 0.45, 0.30)}

static func color_name(c: Color) -> String:
	var best := 1e9
	var out := "gray"
	for k: String in COLORS:
		var d := Vector3(c.r - COLORS[k].r, c.g - COLORS[k].g, c.b - COLORS[k].b).length()
		if d < best:
			best = d
			out = k
	return out


## Sets a crash up at once, a second before it happens, for a call that finds it: two cars that cross, or one behind the
## other. `cause` is ran_red, dark or too_close. Empty when the junction has no two ways for it. `where` asks for one that
## is too close at a certain place: {at, way, kinds}, with the car that has stopped at `at`, facing `way`.
## The crash is kept until whoever asked for it has it hauled.
func stage(s: SignalSite, cause: String, seed_ := 0, where := {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	if not where.is_empty():
		return _stage_at(s, rng, where)
	var ways := []
	for ap: Dictionary in s.approaches:
		for x: Dictionary in ap.lanes:
			var l := traffic.lane(int(x.id))
			for w: Dictionary in l.next:
				if w.mv == "T":
					ways.append([l, w])
	var got := []
	for i in ways.size():
		if cause == "too_close":
			if ways[i][0].length > 30.0:
				got.append([ways[i], ways[i], [ways[i][0].length - 9.5, ways[i][0].length - 1.0]])
			continue
		for j in ways.size():
			var m := _meet(ways[i][1], ways[j][1])
			if i != j and not m.is_empty():
				# The one who is shown green, when somebody is, is not the one to blame.
				got.append([ways[i], ways[j], m, 0 if s.aspect(ways[j][0].ap) in ["G", "GA"] else 1])
	if got.is_empty():
		return {}
	if cause == "ran_red" and got.any(func(q: Array) -> bool: return q[3] == 0):
		got = got.filter(func(q: Array) -> bool: return q[3] == 0)
	var q: Array = got[rng.randi() % got.size()]
	_make_room(s.at)
	var names := COLORS.keys()
	var pair: Array[Traffic.Car] = []
	for k in 2:
		var c := Traffic.Car.new()
		var l: Traffic.Lane = q[k][0]
		c.lane = l.id
		c.kind = LIGHT[rng.randi() % LIGHT.size()]
		c.length = Vehicles.LENGTH[c.kind]
		c.paint = COLORS[names[(rng.randi() % 4) * 2 + k]]
		var p: Array
		if cause == "too_close":
			p = Traffic.along(l.pts, l.cum, float(q[2][k]) - (c.length * 0.5) - (6.0 if k == 0 else 0.0))
			c.v = 13.0 if k == 0 else 0.0
		else:
			# Braking for the last few metres, which is what leaves the marks.
			var w: Dictionary = q[k][1]
			var back: float = float(q[2][k]) - (10.0 if k == 0 else 6.5)
			p = Traffic.along(w.pts, w.cum, back) if back >= 0.0 else Traffic.along(l.pts, l.cum, l.length + back)
			c.v = 14.5 if k == 0 else 11.0
		c.pos = p[0]
		c.dir = p[1]
		pair.append(c)
	var e := _open(s, "rear" if cause == "too_close" else "angle")
	e.kept = true
	e.why = why(s, pair[0], pair[1], cause)
	if cause == "ran_red":
		e.why.a.saw = "R"
		e.why.b.saw = "G"
	for c in pair:
		_throw(e, c).let_go()
	return e


## Nobody who only passes by is to be drawn into it.
func _make_room(at: Vector3) -> void:
	for i in range(traffic.cars.size() - 1, -1, -1):
		if traffic.cars[i].pos.distance_to(at) < 34.0:
			traffic._remove(i)


func _stage_at(s: SignalSite, rng: RandomNumberGenerator, where: Dictionary) -> Dictionary:
	_make_room(where.at)
	var way: Vector3 = where.way
	var pair: Array[Traffic.Car] = []
	for k in 2:
		var c := Traffic.Car.new()
		c.lane = -1    # in none: it stands where it was asked for
		c.kind = where.kinds[k]
		c.length = Vehicles.LENGTH[c.kind]
		c.paint = Vehicles.PAINT[rng.randi() % Vehicles.PAINT.size()]
		c.dir = way
		c.v = 0.0 if k == 0 else 13.0
		c.pos = where.at if k == 0 else where.at - way * (pair[0].length / 2.0 + 1.6 + c.length / 2.0)
		c.pos.y = world.ground(c.pos, where.at.y, where.at.y + 2.0)
		pair.append(c)
	var e := _open(s, "rear")
	e.kept = true
	e.told = true
	e.at = where.at
	e.why = why(s, pair[1], pair[0], "too_close")
	for c in pair:
		_throw(e, c).let_go()
	return e


## A crash that has come to rest, as plain values that can be written down: the cars as they lie, their marks on the road
## and who stands beside them.
func kept_as(e: Dictionary) -> Dictionary:
	return {"how": e.how, "why": e.why, "at": e.at, "lifted": e.lifted,
		"wrecks": e.wrecks.filter(is_instance_valid).map(func(w: Wreck) -> Dictionary: return {"kind": w.kind, "paint": w.paint, "at": w.global_transform, "bends": w.bends(), "marks": w.marks.map(func(m: PackedVector3Array) -> Array: return Array(m))}),
		"people": e.people.filter(is_instance_valid).map(func(n: Node3D) -> Array: return [n.global_transform, n.visible])}


## The same crash again, at rest, for somebody who has it in hand.
func put_back(d: Dictionary, s: SignalSite) -> Dictionary:
	_make_room(d.at)
	var e := _open(s, d.how)
	e.merge({"why": d.why, "at": d.at, "lifted": d.lifted, "kept": true, "told": true, "grazed": true, "settled": true, "t": 10.0}, true)
	for q: Dictionary in d.wrecks:
		var c := Traffic.Car.new()
		c.lane = -1
		c.kind = q.kind
		c.length = Vehicles.LENGTH[c.kind]
		c.paint = q.paint
		c.pos = q.at.origin
		c.dir = -q.at.basis.z
		var w := _throw(e, c)
		w.global_transform = q.at
		w.let_go()
		w.bend(q.bends)
		for i in w.marks.size():
			w.marks[i] = PackedVector3Array(q.marks[i])
	_settle(e)
	e.at = d.at
	for q: Array in d.people:
		var n := peds.stander(q[0].origin, -q[0].basis.z)
		n.transform = q[0]
		n.visible = q[1]
		add_child(n)
		e.people.append(n)
	return e


## The tow truck has taken one wreck, or all that was left when none is named: then the street is as it was.
func haul(e: Dictionary, w: Wreck = null) -> void:
	if w:
		e.wrecks.erase(w)
		e.lifted = true
		reopen(e)
	elif e in events:
		_close(e)


## Opens the lanes that no wreck blocks any more.
func reopen(e: Dictionary) -> void:
	for id: int in e.closed:
		traffic.closed.erase(id)
	e.closed.clear()
	for w: Wreck in e.wrecks:
		_shut(e, w)


func _let_off() -> void:
	if not _pair.is_empty():
		_pair.a.run = -1.0
		_pair.b.run = -1.0
	_pair = {}


## Whether two cars' outlines will overlap a step from now.
static func _touch(a: Traffic.Car, b: Traffic.Car) -> bool:
	var d := (b.pos + b.dir * b.v * Traffic.STEP) - (a.pos + a.dir * a.v * Traffic.STEP)
	d.y = 0.0
	if d.length() > (a.length + b.length) * 0.5 + 1.5:
		return false
	var ax := Vector3(-a.dir.z, 0, a.dir.x)
	var bx := Vector3(-b.dir.z, 0, b.dir.x)
	for n: Vector3 in [a.dir, ax, b.dir, bx]:
		var ra := absf(a.dir.dot(n)) * a.length * 0.5 + absf(ax.dot(n)) * 0.92
		var rb := absf(b.dir.dot(n)) * b.length * 0.5 + absf(bx.dot(n)) * 0.92
		if absf(d.dot(n)) > ra + rb:
			return false
	return true


# ---------------------------------------------------------------- the crash itself

func _open(s: SignalSite, how: String) -> Dictionary:
	_made += 1
	var e := {"why": {}, "kept": false, "lifted": false, "site": s, "how": how, "t": 0.0, "nr": _made, "wrecks": [], "people": [], "bits": [], "police": null, "came": -1.0, "closed": [], "settled": false, "told": false, "pole": -1, "flashed": false, "stay": _rng.randf_range(90.0, 160.0)}
	events.append(e)
	return e


func _throw(e: Dictionary, c: Traffic.Car) -> Wreck:
	if c in traffic.cars:
		traffic.pull(c)
	var w := Wreck.of(c)
	w.struck.connect(_struck.bind(e))
	add_child(w)
	e.wrecks.append(w)
	return w


func _struck(w: Wreck, at: Vector3, push: Vector3, hard: float, what: Object, e: Dictionary) -> void:
	# A blow is told after the step it fell in, and the crash may have been cleared up since.
	if not is_instance_valid(w) or e.get("over", false):
		return
	var first := w.damage == 0.0
	var was := -push * hard
	if w.heading_for != Vector3.INF:
		w.let_go()
	w.dent(at, push, hard)
	if hard > 3.0:
		_noise(e, "crash", at, clampf(hard * 1.1 - 12.0, -8.0, 4.0))
		_burst(e, at, was, hard)
	if is_instance_valid(what) and what.has_meta("car") and e.wrecks.size() < 5:
		# Into somebody else's car: that one is in it now too.
		var other: Traffic.Car = what.get_meta("car")
		if other in traffic.cars and not other.beacon:
			var o := _throw(e, other)
			o.let_go()
			o.linear_velocity += was * 0.45
			o.dent(at, -push, hard * 0.8)
	if is_instance_valid(what) and what.has_meta("pole") and hard > 5.0 and e.pole < 0:
		_fell(e, what as Node3D, w, was)
	if first and not e.told:
		e.told = true
		if e.how == "train":
			GameState.toast.emit("A train has hit a car that was stopped on the track at %s." % e.site.d.name, "danger")
		elif e.how != "pole":
			GameState.toast.emit("A crash at %s." % e.site.d.name, "warn")


## A train has met a car on the crossing. It does not stop, and the car goes where it is sent.
func train(c: Traffic.Car, s: SignalSite, push: Vector3) -> void:
	if s == null or c.trouble > 0.0 and c.beacon:
		traffic.pull(c)
		return
	var e := _open(s, "train")
	e.grazed = true
	var w := _throw(e, c)
	w.let_go()
	var side := c.dir * (1.0 if _rng.randf() < 0.5 else -1.0)
	w.linear_velocity = push * 0.75 + side * 5.0 + Vector3(0, 2.0, 0)
	_struck(w, c.pos - push.normalized() * 0.9 + Vector3(0, 0.7, 0), push.normalized(), 13.0, null, e)


## The pole's base lets go, as it is made to, and the car keeps some of its way.
func _fell(e: Dictionary, body: Node3D, w: Wreck, was: Vector3) -> void:
	var pi := int(body.get_meta("pole"))
	var v: Node = body
	while v and not v is SiteView:
		v = v.get_parent()
	if v == null:
		return
	var s: SignalSite = (v as SiteView).site
	if s.fallen.has(pi) or s.d.poles[pi].kind not in ["mast", "post", "pedestal"] or (jobs and jobs.active.get("site") == s) or not _pole_free(s):
		return
	e.pole = pi
	var d := Vector3(was.x, 0, was.z).normalized()
	var way := atan2(-d.x, d.z)
	s.knock_down(pi, way)
	(v as SiteView).topple(pi)
	w.linear_velocity += Vector3(was.x, 0, was.z) * 0.35
	e.site = s
	if jobs:
		jobs.happened("pole", s, {"pole": pi, "phase": 2}, "Police dispatch: a car just took down a signal pole. There are wires on the ground.")
	GameState.toast.emit("A car has knocked down a signal pole at %s. The call is on your tablet." % s.d.name, "warn")


## Where it happened.
func middle(e: Dictionary) -> Vector3:
	return nearest(e, e.get("at", e.site.at))


## The wreck of a crash that lies nearest to a place, or the scene itself when none is left. One may have ended up far off.
func nearest(e: Dictionary, to: Vector3) -> Vector3:
	var out: Vector3 = e.get("at", e.site.at)
	var near := INF
	for w: Wreck in e.wrecks:
		if is_instance_valid(w) and w.global_position.distance_squared_to(to) < near:
			near = w.global_position.distance_squared_to(to)
			out = w.global_position
	return out


# ---------------------------------------------------------------- afterwards

## The marks tires leave, in every step the cars slide: a slow picture would miss a short skid altogether.
func _physics_process(_delta: float) -> void:
	for e in events:
		if not e.settled:
			for w: Wreck in e.wrecks:
				if is_instance_valid(w):
					w.scrub(func(p: Vector3) -> float: return world.ground(p, p.y, p.y + 0.8))


func _live(e: Dictionary, delta: float) -> void:
	e.t += delta
	var s: SignalSite = e.site
	var rest := true
	if e.how != "pole" and e.t > 0.4 and not e.has("grazed") and e.wrecks.size() > 1:
		# A glancing touch leaves its mark too.
		e.grazed = true
		var mid: Vector3 = (e.wrecks[0].global_position + e.wrecks[1].global_position) * 0.5 + Vector3(0, 0.6, 0)
		for i in 2:
			var w: Wreck = e.wrecks[i]
			if w.damage < 2.5:
				_struck(w, mid, (w.global_position - mid).normalized(), 3.2, null, e)
	for w: Wreck in e.wrecks:
		w._lamps()
		rest = rest and w.at_rest()
	if not e.settled and (rest and e.t > 1.0 or e.t > 9.0):
		e.settled = true
		_settle(e)
	if e.t > 9.0 and e.people.is_empty():
		for w: Wreck in e.wrecks:
			_driver(e, w)
	if e.t > 22.0 and e.police == null and not e.kept and not (held.is_valid() and held.call(e)) and int(e.t * 2.0) != int((e.t - delta) * 2.0):
		_send_police(e)
	var c: Traffic.Car = e.police
	if c != null and e.came < 0.0 and c.stopped > 2.0 and c.pos.distance_to(middle(e)) < (80.0 if c.stopped < 15.0 else 200.0):    # or on foot from there, sooner or later
		e.came = e.t
		c.trouble = 1.0
		# With cars in the junction, the officer puts the signal in flash and directs what is left.
		if not (jobs and jobs.active.get("site") == s) and s.cab.mode == Cabinet.NORMAL and _pole_free(s) and e.wrecks.any(func(w: Wreck) -> bool: return w.global_position.distance_to(s.at) < 22.0):
			s.cab.sw.police_flash = true
			e.flashed = true
	_beacons(e)
	if e.kept:
		return    # somebody has it in hand, and says when it is over
	var far: float = traffic.foci.gap(middle(e), traffic.focus)
	var tow: bool = towing.is_valid() and towing.call(e)
	var over: bool = (e.came > 0.0 and e.t > e.came + e.stay or e.t > 330.0) and not tow
	if far > 320.0 or over and _unseen(e) and not (kept.is_valid() and kept.call(e)):
		_close(e)


## Whether nobody would see the wrecks go.
func _unseen(e: Dictionary) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	for w: Wreck in e.wrecks:
		var to := w.global_position - cam.global_position
		if to.length() < 110.0 and to.normalized().dot(-cam.global_basis.z) > 0.25:
			return false
	return true


func _close(e: Dictionary) -> void:
	events.erase(e)
	e.over = true
	for id: int in e.closed:
		traffic.closed.erase(id)
	for n: Node in e.wrecks + e.people + e.bits:
		if is_instance_valid(n):
			n.queue_free()
	if e.police != null and not (leaves.is_valid() and leaves.call(e)):
		# Back to work.
		e.police.trouble = 0.0
		e.police.beacon = false
		traffic.beacons.erase(e.police)
	if e.flashed:
		var s: SignalSite = e.site
		if jobs and (jobs.active.get("site") == s or not _pole_free(s)):
			pass    # there is a call here now, and the switch is part of what its technician finds
		elif jobs and by_chance and _rng.randf() < 0.4:
			jobs.happened("police_flash", s, {"phase": 2}, "We cleared a crash there a while ago. It's been flashing ever since.")
		else:
			s.cab.sw.police_flash = false


## Everything has stopped: lanes close, and what ran and broke stays on the road.
func _settle(e: Dictionary) -> void:
	e.at = middle(e)
	for w: Wreck in e.wrecks:
		w.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		w.freeze = true
		_marks(e, w)
		if w.damage > 6.0:
			_puddle(e, w.to_global(Vector3(0.1, 0.0, -w.length * 0.38)))
		_shut(e, w)


func _shut(e: Dictionary, w: Wreck) -> void:
	for q: Array in traffic.about():
		var l := traffic.lane(q[0])
		if traffic.closed.has(l.id):
			continue
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(w.global_position, l.pts[i], l.pts[i + 1])
			# Only where there is a lane beside it to move over to; elsewhere drivers squeeze round.
			if Vector2(p.x - w.global_position.x, p.z - w.global_position.z).length() < 1.5 and (l.left >= 0 or l.right >= 0):
				traffic.closed[l.id] = maxf(2.0, l.cum[i] + l.pts[i].distance_to(p) - w.length * 0.5 - 8.0)
				e.closed.append(l.id)
				break


func _driver(e: Dictionary, w: Wreck) -> void:
	# At the nearest corner if there is one close, else beside the car.
	var side := w.global_basis.x
	var away: Vector3 = w.global_position - e.site.at
	if side.dot(away) < 0.0:
		side = -side
	var p := w.global_position + side * 2.2 + w.global_basis.z * _rng.randf_range(-1.2, 1.2)
	var near := 26.0
	for c: Dictionary in e.site.d.crosswalks:
		for q: Array in [[c.a, c.b], [c.b, c.a]]:
			var k := Vector3(q[0][0], q[0][1], q[0][2])
			var out := (k - Vector3(q[1][0], q[1][1], q[1][2])).normalized()
			k += out * 1.6 + Vector3(out.z, 0, -out.x) * _rng.randf_range(-1.6, 1.6)
			var d := k.distance_to(w.global_position)
			if d < near and d > 2.6:
				near = d
				p = k
	for o: Variant in e.people:
		# Beside whoever stands there already, not inside them.
		if is_instance_valid(o) and Vector2(o.global_position.x - p.x, o.global_position.z - p.z).length() < 1.0:
			p = o.global_position + (w.global_position - p).cross(Vector3.UP).normalized() * 1.2
	p.y = world.ground(p, p.y, p.y + 1.2)
	var n := peds.stander(p, w.global_position - p)
	add_child(n)
	e.people.append(n)


func _send_police(e: Dictionary) -> void:
	var to := middle(e)
	if sender.is_valid() and e.t < 40.0:
		# From out of sight, if there is a way.
		e.police = sender.call(to)
		if e.police != null:
			_noise(e, "siren", e.police.pos, -4.0)
		return
	var ways := []
	for q: Array in traffic.about():
		var l := traffic.lane(q[0])
		var near := 40.0
		var from := -1.0
		# Where along the lane it passes closest. The car has to come up to that point, not start beyond it.
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(to, l.pts[i], l.pts[i + 1])
			var d := Vector2(p.x - to.x, p.z - to.z).length()
			var s: float = l.cum[i] + l.pts[i].distance_to(p)
			if d < near and s > 55.0:
				near = d
				from = s
		if from > 0.0:
			ways.append([near, l.id, from])
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	# Where a queue stands in the usual place, from farther back or closer, or by another lane.
	for way: Array in ways:
		for back: float in [120.0, 145.0, 170.0, 100.0, 80.0, 60.0]:
			if way[2] - back < 6.0 and back != 60.0 and back != 120.0:
				continue
			e.police = traffic.beacon_car(way[1], to, way[2] - back)
			if e.police != null:
				_noise(e, "siren", e.police.pos, -4.0)
				return


func _beacons(e: Dictionary) -> void:
	var c: Traffic.Car = e.police
	if c == null:
		return
	if c not in traffic.cars:
		e.police = null
		if is_instance_valid(e.get("siren")):
			e.siren.stop()
		if e.has("car"):
			e.car.visible = false
		return
	if not e.has("lights"):
		var n := Node3D.new()
		add_child(n)
		e.bits.append(n)
		e.lights = []
		for i in 2:
			var col := Color(1.0, 0.03, 0.02) if i == 0 else Color(0.03, 0.12, 1.0)
			var l := OmniLight3D.new()
			l.position = Vector3(-0.35 if i == 0 else 0.35, 2.1, 0.10)
			l.omni_range = 15.0
			l.light_color = col
			n.add_child(l)
			var mi := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.55, 0.060, 0.266)
			var m := StandardMaterial3D.new()
			m.albedo_color = col * 0.3
			m.emission_enabled = true
			m.emission = col
			b.material = m
			mi.mesh = b
			mi.position = Cruiser.BAR + Vector3(-0.287 if i == 0 else 0.287, 0.068, 0)
			n.add_child(mi)
			e.lights.append([l, m])
		e.car = n
	e.car.visible = true
	e.car.global_transform = traffic.shown_at(c)
	var t: float = Dice.msec() / 1000.0
	for i in 2:
		var on: bool = fmod(t * 1.7 + i * 0.5, 1.0) < 0.5 and (GameState.reduce_flashing or fmod(t * 9.0, 1.0) < 0.6)
		e.lights[i][0].light_energy = (6.0 if on else 0.0) * (1.0 if GameState.night > 0.2 else 0.35)
		e.lights[i][1].emission_energy_multiplier = 9.0 if on else 0.05
	if e.has("siren") and is_instance_valid(e.siren):
		e.siren.global_position = c.pos
		# One that is stuck stops wailing until it gets on.
		var on: bool = e.came <= 0.0 and c.stopped < FireRuns.STUCK
		if on != e.siren.playing:
			e.siren.playing = on


## What cars should keep clear of: the wrecks, and poles lying in the road.
func obstacles() -> Array:
	var out := []
	for e in events:
		for w: Wreck in e.wrecks:
			out.append_array(w.circles())
	# Whatever stands in its lane to stay: a police car, a tow truck that is loading, one that has broken down. The drivers
	# behind take it for something in the street and not for a queue, so it has to be here. With a crash, also anybody
	# caught in the junction behind it all.
	var crash := not events.is_empty()
	for c in traffic.cars:
		if c.trouble > 0.0 or crash and not c.link.is_empty() and c.stopped > 15.0:
			for k: float in [-0.3, 0.0, 0.3]:
				out.append([c.pos + c.dir * c.length * k, 0.95, true, c])
	for s in signals.awake:
		for pi: int in s.fallen:
			if s.fallen[pi].stage != 1:
				continue
			var p: Dictionary = s.d.poles[pi]
			var b := SiteView.lying(p, s.fallen[pi].way)
			var at := Vector3(p.p[0], p.p[1], p.p[2])
			var h: float = p.get("h", 3.2)
			var line := [[Vector3.ZERO, Vector3(0, h, 0)]]
			for a: Dictionary in p.arms:
				line.append([Vector3(0, a.y, 0), Vector3(a.dir[0] * a.len, a.y, a.dir[1] * a.len)])
			for q: Array in line:
				var n := ceili(q[0].distance_to(q[1]) / 1.4)
				for i in n + 1:
					var x: Vector3 = at + b * q[0].lerp(q[1], float(i) / n)
					if x.y < at.y + 1.8:
						out.append([x, 0.5, true])
	return out


# ---------------------------------------------------------------- what is left on the road

func _noise(e: Dictionary, what: String, at: Vector3, db := 0.0) -> void:
	if what == "siren" and is_instance_valid(e.get("siren")):
		# Another car comes in place of one that is gone.
		e.siren.global_position = at
		e.siren.play()
		return
	var a := AudioStreamPlayer3D.new()
	a.stream = Sounds.siren() if what == "siren" else Sounds.small(what)
	a.unit_size = 14.0
	a.max_distance = 420.0
	a.volume_db = db
	if what == "siren":
		Sounds.out_loud(a)
	add_child(a)
	a.global_position = at
	a.play()
	if what == "siren":
		e.siren = a
		e.bits.append(a)
	else:
		a.finished.connect(a.queue_free)


## Glass and plastic: thrown up, then lying about.
func _burst(e: Dictionary, at: Vector3, way: Vector3, hard: float) -> void:
	if e.bits.size() > 14:
		return
	var p := GPUParticles3D.new()
	p.amount = int(clampf(hard * 9.0, 30.0, 130.0))
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 1.1
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3(way.x, 3.0, way.z).normalized()
	m.spread = 65.0
	m.initial_velocity_min = 1.5
	m.initial_velocity_max = 3.0 + hard * 0.45
	m.angular_velocity_min = -500.0
	m.angular_velocity_max = 500.0
	m.scale_min = 0.4
	m.scale_max = 1.6
	p.process_material = m
	p.draw_pass_1 = _bit(Color(0.62, 0.70, 0.72))
	add_child(p)
	p.global_position = at
	p.emitting = true
	e.bits.append(p)
	# The same pieces where they come to rest.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _bit(Color.WHITE)
	mm.instance_count = int(clampf(hard * 8.0, 20.0, 110.0))
	var lie := PackedVector3Array()
	for i in mm.instance_count:
		var r := _rng.randf() * _rng.randf() * (2.0 + hard * 0.28)
		var a := _rng.randf() * TAU
		var q := at + Vector3(cos(a) * r, 0, sin(a) * r) + Vector3(way.x, 0, way.z) * 0.09 * _rng.randf()
		q.y = world.ground(q, at.y - 0.6, at.y + 0.5) + 0.012
		var big := 1.0 if _rng.randf() < 0.86 else 5.0
		lie.append(q)
		mm.set_instance_transform(i, Transform3D(Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))).scaled(Vector3(_rng.randf_range(0.6, 1.8) * big, 0.7, _rng.randf_range(0.6, 1.8) * big)), q))
		mm.set_instance_color(i, [Color(0.55, 0.64, 0.66), Color(0.03, 0.03, 0.035), Color(0.30, 0.02, 0.02), Color(0.75, 0.32, 0.03)][0 if big == 1.0 and _rng.randf() < 0.75 else 1 + _rng.randi() % 3])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mm.set_meta("lie", lie)    # for whoever sweeps them up
	add_child(mi)
	mi.visible = false
	e.bits.append(mi)
	mi.create_tween().tween_callback(mi.show).set_delay(0.7)


func _bit(c: Color) -> Mesh:
	var b := BoxMesh.new()
	b.size = Vector3(0.022, 0.012, 0.022)
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.25
	b.material = m
	return b


func _puddle(e: Dictionary, at: Vector3) -> void:
	var d := Decal.new()
	d.texture_albedo = soft()
	d.modulate = Color(0.012, 0.016, 0.013, 1.0)
	d.size = Vector3(0.3, 1.0, 0.3)
	d.cull_mask = 1
	add_child(d)
	d.global_position = at
	d.rotation.y = _rng.randf() * TAU
	e.bits.append(d)
	var t := d.create_tween()
	t.tween_property(d, "size", Vector3(_rng.randf_range(1.6, 2.4), 1.0, _rng.randf_range(1.2, 1.7)), 25.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	d.set_meta("spreads", t)


func _marks(e: Dictionary, w: Wreck) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for line in w.marks:
		for i in range(1, line.size()):
			var f := (line[i] - line[i - 1]).normalized()
			var s := Vector3(-f.z, 0, f.x) * 0.10
			any = true
			for v: Vector3 in [line[i - 1] - s, line[i - 1] + s, line[i] + s, line[i - 1] - s, line[i] + s, line[i] - s]:
				st.set_normal(Vector3.UP)
				st.add_vertex(v - w.global_position)
	if not any:
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.012, 0.012, 0.013, 0.62)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	st.set_material(m)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	add_child(mi)
	mi.global_position = w.global_position
	e.bits.append(mi)
