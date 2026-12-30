class_name MastWork
extends RefCounted
## New mast arms for a whole signal, over several visits: a survey and the order, the foundations, and then one corner at a
## time. Each new pole stands on a foundation of its own behind the old one, and its arm is longer by as much. So whatever
## hangs from it stays over its lane, and the plan of the signal holds.
## `SignalSite.masts` is what lasts, {stage, finish, wait, up}, and `SignalSite.raising` how far each pole is in the visit
## that is on: pole -> one of the steps below.

const ORDERED := 1
const POURED := 2
const BACK := 1.2               ## metres from the old foundation to the new one
const CLEAR := 1.0              ## and how far that has to be from anything else
const ERA := 0.5
const FINISHES := {"galv": "Galvanized", "black": "Black"}
const CURE := 3                 ## days until a pole may stand on new concrete

# The foundations.
const HOLE := 0
const SHALLOW := 1              ## measured, and not deep enough
const MEASURED := 2
const TURNED := 3               ## its bolts are in line with the arm
const FULL := 4
# A corner.
const OLD := 10
const SIGNED := 11              ## STOP signs stand where its heads were for
const LOOSE := 12               ## its wires are off
const NO_ARM := 13
const CUT := 14                 ## the old pole is down, and its foundation is still in the ground
const BARE := 15                ## that is broken out and filled up
const STOOD := 16
const TIGHT := 17
const HUNG := 18
const WIRED := 19
const FT := 0.3048
const SIZES := [15, 20, 25, 30, 35, 40, 45, 50, 55, 60]     ## feet of arm that the maker has. Each is cut to its measure

static var surveying := -1      ## the signal that is being surveyed now
static var chipped := {}        ## [signal, pole] -> how much of its old foundation somebody has broken before they let go
static var marked := {}         ## [signal, pole] whose new place has been marked in that survey


static func masts(s: SignalSite) -> Array:
	return range(s.d.poles.size()).filter(func(pi: int) -> bool: return s.d.poles[pi].kind == "mast")


static func dir(p: Dictionary) -> Vector3:
	return Vector3(p.arms[0].dir[0], 0, p.arms[0].dir[1])


static func up(s: SignalSite) -> Array:
	return s.masts.get("up", [])


## Where the new pole of a corner goes, or stands.
static func place(p: Dictionary) -> Vector3:
	return Vector3(p.p[0], p.p[1], p.p[2]) - dir(p) * (BACK - float(p.get("back", 0.0)))


## Where the old one stood.
static func was(p: Dictionary) -> Vector3:
	return Vector3(p.old[0][0], p.old[0][1], p.old[0][2]) if p.has("old") else Vector3(p.p[0], p.p[1], p.p[2])


## Old ones that carry an arm each and nothing else, with room behind every one.
static func can(s: SignalSite) -> bool:
	var d := s.d
	var l := masts(s)
	if d.style not in ["galvanized", "black"] or float(d.era) > ERA or l.size() < 3:
		return false
	for pi: int in l:
		var p: Dictionary = d.poles[pi]
		if p.arms.size() != 1 or d.peds.any(func(q: Dictionary) -> bool: return int(q.pole) == pi) or d.heads.any(func(q: Dictionary) -> bool: return q.mount == "post" and int(q.pole) == pi):
			return false
		var at := place(p)
		for pj in d.poles.size():
			if pj != pi and _flat(at, d.poles[pj].p) < CLEAR:
				return false
		if _flat(at, d.cabinet.p) < CLEAR + 0.5:
			return false
		for c: Dictionary in d.crosswalks:
			var a := Vector2(c.a[0], c.a[2])
			var b := Vector2(c.b[0], c.b[2])
			var on := (b - a).normalized() * 2.0
			var v := Vector2(at.x, at.z)
			if Geometry2D.get_closest_point_to_segment(v, a - on, b + on).distance_to(v) < float(c.w) / 2.0 + 0.6:
				return false
	return true


static func _flat(at: Vector3, p: Array) -> float:
	return Vector2(at.x - p[0], at.z - p[2]).length()


static func suits(s: SignalSite) -> bool:
	if not s.broken.is_empty() or not s.fallen.is_empty():
		return false
	if s.masts.is_empty():
		return can(s) and s.renew.is_empty()
	return int(s.masts.wait) <= 0 and next(s) >= 0


## The corner whose turn it is, or -1 with all of them done.
static func next(s: SignalSite) -> int:
	for pi: int in masts(s):
		if not pi in up(s):
			return pi
	return -1


## Which visit this is, and of how many.
static func visit(s: SignalSite) -> Array:
	return [1 if s.masts.is_empty() else 2 if s.masts.stage == ORDERED else 3 + up(s).size(), 2 + masts(s).size()]


static func blank(finish := "galv") -> Dictionary:
	return {"stage": ORDERED, "finish": finish, "wait": 0, "up": []}


static func at(s: SignalSite, pi: int) -> int:
	return int(s.raising.get(pi, -1))


## The corner where the crew has dug less than it should.
static func short(s: SignalSite) -> int:
	var l := masts(s)
	return l[s.id % l.size()]


static func depth(s: SignalSite, pi: int) -> float:
	return (9.5 if pi == short(s) and at(s, pi) <= SHALLOW else 12.0)


## The heads on the arm of a pole.
static func heads(s: SignalSite, pi: int) -> Array:
	return range(s.d.heads.size()).filter(func(h: int) -> bool: return s.d.heads[h].mount == "arm" and int(s.d.heads[h].pole) == pi)


static func lamps(s: SignalSite, pi: int) -> Array:
	return heads(s, pi).reduce(func(l: Array, h: int) -> Array: return l + HeadSwap.lamps(s, h), [])


static func live(s: SignalSite, pi: int) -> bool:
	return heads(s, pi).any(func(h: int) -> bool: return HeadSwap.live(s, h))


## Whether the arm of a pole is on the ground, and all that hangs from it.
static func armless(s: SignalSite, pi: int) -> bool:
	return at(s, pi) in [NO_ARM, CUT, BARE, STOOD, TIGHT]


static func unplug(s: SignalSite, pi: int) -> void:
	s.raising[pi] = LOOSE
	for i: int in lamps(s, pi):
		s.lamps[i].bad = "dead"


## The next step at a corner, in order. The arm comes with new heads on it, which want aiming.
static func step(s: SignalSite, pi: int) -> void:
	s.raising[pi] = at(s, pi) + 1
	if at(s, pi) == STOOD:
		apply(s)
	elif at(s, pi) == HUNG:
		for h: int in heads(s, pi):
			var r := HeadSwap.right(s, h)
			s.fresh[h] = {"type": r.type, "body": r.body, "plate": r.plate, "off": HeadSwap.ASKEW if h % 2 else -HeadSwap.ASKEW, "wires": []}
			s.turned.erase(h)
			for i: int in HeadSwap.lamps(s, h):
				s.leds[i] = true
				s.losing.erase(i)
	elif at(s, pi) == WIRED:
		for i: int in lamps(s, pi):
			s.lamps[i].bad = ""


static func corner_done(s: SignalSite, pi: int) -> bool:
	return at(s, pi) == WIRED and heads(s, pi).all(func(h: int) -> bool: return HeadSwap.wrong(s, h).is_empty())


## What this visit was for is done, and lasts.
static func finish(s: SignalSite, pi: int, days: int) -> void:
	if pi >= 0:
		s.masts.up.append(pi)
	elif s.masts.stage == ORDERED and not s.raising.is_empty():
		s.masts.stage = POURED
	s.masts.wait = days
	chipped.clear()
	s.raising.clear()
	apply(s)


## Stands each pole where it belongs by now, old or new. It can be called at any time.
static func apply(s: SignalSite) -> void:
	var moved := false
	for pi: int in masts(s) if can_ever(s) else []:
		moved = _move(s, pi, BACK if pi in up(s) or at(s, pi) >= STOOD else 0.0) or moved
	if not moved:
		return
	# What watches the traffic from an arm is still over the same spot. What is on a pole itself has gone with it.
	var was := s.sensors.duplicate()
	Sensors.fit(s)
	for i in was.size():
		s.sensors[i].bad = was[i].bad
		s.sensors[i].shift = was[i].shift


static func _move(s: SignalSite, pi: int, by: float) -> bool:
	var p: Dictionary = s.d.poles[pi]
	var more: float = by - float(p.get("back", 0.0))
	if more == 0.0 or p.arms.is_empty():
		return false
	var a: Dictionary = p.arms[0]
	if not p.has("old"):
		p.old = [p.p, a.len]
	# The same to the last digit each time it goes back.
	var to := dir(p) * -by
	p.p = p.old[0] if by == 0.0 else [p.old[0][0] + to.x, p.old[0][1], p.old[0][2] + to.z]
	p.back = by
	a.len = p.old[1] + by
	if a.get("sign") and not a.sign.has("post"):
		a.sign.u += more
	for h: int in heads(s, pi):
		s.d.heads[h].u += more
	return true


## Half a corner is nothing to leave behind: whoever finishes it puts everything back as it was before the visit.
static func settle(s: SignalSite) -> void:
	for pi: int in s.raising:
		if at(s, pi) > OLD:
			for h: int in heads(s, pi):
				s.fresh.erase(h)
			for i: int in lamps(s, pi):
				s.lamps[i].bad = ""
	chipped.clear()
	s.raising.clear()
	apply(s)


## The state of a signal has come from somebody else, or from a save: only what can be.
static func tidy(s: SignalSite) -> void:
	s.masts = sane(s, s.masts)
	var l := masts(s) if can_ever(s) else []
	for pi: int in s.raising.keys():
		if not pi in l or at(s, pi) < HOLE or at(s, pi) > WIRED or at(s, pi) > FULL and at(s, pi) < OLD or s.masts.is_empty():
			s.raising.erase(pi)
	apply(s)


## `can`, whether or not some of the poles have moved already.
static func can_ever(s: SignalSite) -> bool:
	return s.d.style in ["galvanized", "black"] and masts(s).size() >= 3 and masts(s).all(func(pi: int) -> bool: return s.d.poles[pi].arms.size() == 1)


static func sane(s: SignalSite, v: Variant) -> Dictionary:
	if not v is Dictionary or v.is_empty() or not can_ever(s) or not FINISHES.has(v.get("finish")):
		return {}
	var out := blank(v.finish)
	out.stage = clampi(int(v.stage), ORDERED, POURED) if v.get("stage") is int or v.get("stage") is float else ORDERED
	out.wait = clampi(int(v.wait), 0, 9) if v.get("wait") is int or v.get("wait") is float else 0
	var l := masts(s)
	for q: Variant in v.get("up") if v.get("up") is Array and out.stage == POURED else []:
		if (q is int or q is float) and int(q) in l and not int(q) in out.up:
			out.up.append(int(q))
	return out


static func put_up(s: SignalSite, v: Variant) -> void:
	s.raising.clear()
	s.masts = sane(s, v)
	apply(s)



## What a pole and its arm are of: `key` until the new one stands.
static func steel(s: SignalSite, pi: int, key: String) -> String:
	return key if float(s.d.poles[pi].get("back", 0.0)) == 0.0 else str(s.masts.get("finish", "galv"))


## Drivers on an approach whose heads are down go by STOP signs meanwhile.
static func stops(s: SignalSite, phase: int) -> bool:
	for pi: int in s.raising:
		if at(s, pi) >= SIGNED and at(s, pi) < WIRED and int(s.d.poles[pi].arms[0].phase) == phase:
			return true
	return false


## How long the new arm of a corner is, in feet, and which of the maker's sizes that takes.
static func reach(p: Dictionary) -> float:
	return (float(p.arms[0].len) + BACK - float(p.get("back", 0.0))) / FT


static func size(p: Dictionary) -> int:
	for n: int in SIZES:
		if n >= reach(p) - 0.05:
			return n
	return SIZES[-1]


## What the maker has to say about an order, or "". `n`: pole -> feet.
static func mistake(s: SignalSite, n: Dictionary) -> String:
	for pi: int in masts(s):
		if int(n.get(pi, 0)) < size(s.d.poles[pi]):
			return "The maker held your order against the plan. The arm for %s is too short to get to the last lane." % corner(s, pi)
		if int(n.get(pi, 0)) > size(s.d.poles[pi]):
			return "The maker held your order against the plan. A shorter arm will do for %s, and it weighs a lot less." % corner(s, pi)
	return ""


static func corner(s: SignalSite, pi: int) -> String:
	var ph := int(s.d.poles[pi].arms[0].phase)
	for a: Dictionary in s.d.approaches:
		if int(a.phase) == ph:
			return "%s %s" % [a.street, a.bound]
	return "corner %d" % (masts(s).find(pi) + 1)


## The spans of power lines within ten feet of where the crane swings a pole and its arm: [pole, pole] of the power company.
static func wires(g: PowerGrid, p: Dictionary) -> Array:
	var out := []
	if g == null:
		return out
	var a := place(p)
	var b := a + dir(p) * reach(p) * FT
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var here := g.key(a)
	for x in range(-1, 2):
		for z in range(-1, 2):
			var k := here + Vector2i(x, z)
			var l := []
			for i: int in g._poles_in.get(k, PackedInt32Array()):
				var n := int(g.poles[i * PowerGrid.POLE + 9])
				if n >= 0:
					l.append([i, n])
			for i: int in g._spans_in.get(k, PackedInt32Array()):
				l.append([g.spans[i * 2], g.spans[i * 2 + 1]])
			for q: Array in l:
				var u := g.pole_at(q[0])
				var w := g.pole_at(q[1])
				var near := Geometry2D.get_closest_points_between_segments(a2, b2, Vector2(u.x, u.z), Vector2(w.x, w.z))
				if near[0].distance_to(near[1]) < 10.0 * FT + 1.0:
					out.append(q)
	return out
