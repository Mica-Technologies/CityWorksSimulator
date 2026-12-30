class_name HeadMounts
extends RefCounted
## How the heads of a signal hang on its poles: which side of the pole, on what, and that none of them is in another's
## way. Hardware draws it. Like PushButtons it leans on nothing that draws the game.

const UP := 2.72                # the middle of a pedestrian head: its foot is 8 ft 2 in up, 7 to 10 by MUTCD 4I.03
const INTO := 0.095             # how far behind the front of its box the pipes go in
const PIPE := 0.272             # from its middle to the middle of the pipe over it, and under it
const LOW := 0.235              # and to its foot
const SIGNAL_PIPE := 0.565      # from the middle of a signal head beside its pole to the pipes over and under it
const TOP := 2.43               # of a pole that has its head standing on it
## The pole's middle to the pipe that goes into the head, more than half the pole: beside it, held by a clamp along its
## side, and in front.
const BESIDE := 0.345
const CLOSE := 0.272
const BEFORE := 0.145
const AROUND := 0.36            # from the middle of a cluster to the fronts of its heads: CLUSTER in tools/world/mutcd.mjs
const RAISED := 0.22            # how much higher they are on a post, for what is below them
const WIDER := 0.17             # and that much more beside one with five sections


# ---------------------------------------------------------------- which one

## What the heads of one signal hang on, all alike: "left" or "right" of the pole, as seen from across the street,
## between two pipes; in "front" of it, with the pipes going back; or "clamp", close beside it with no pipes.
static func style(id: int) -> String:
	return PushButtons.pick("mounts", "%d mounts" % id)


## Whether a head that has a pedestal to itself stands on top of it.
static func tops(id: int) -> bool:
	return hash("%d tops" % id) % 100 < int(PushButtons.share("tops"))


## Whether its pipes turn in a square tee with a cap instead of an elbow, as they more often do on old ones (`age` 1).
static func tees(id: int, age := 0.5) -> bool:
	return hash("%d tees" % id) % 100 < 20 + 40 * age


## Half the width of a pole at a height, as SiteView puts it up.
static func thick(d: Dictionary, p: Dictionary, y: float) -> float:
	match p.kind:
		"post", "pedestal": return 0.057
		"strain": return 0.17 - 0.0060 * y
		"bike": return 0.045
	if d.style == "ornamental":
		return lerpf(0.125, 0.10, y / 6.6)
	var longest := 0.0
	for a: Dictionary in p.arms:
		longest = maxf(longest, a.len)
	var h: float = p.get("h", 7.4)
	if d.style == "west":
		var w := clampf(0.13 + longest * 0.0035, 0.15, 0.19)
		return lerpf(w, 0.10, y / 10.7) if p.get("lum", false) else lerpf(w, w * 0.8, y / h)
	var r := clampf(0.13 + longest * 0.0045, 0.15, 0.21)
	return lerpf(r, 0.09, y / 9.6) if p.get("lum", false) else lerpf(r, r * 0.72, y / h)


## Where a signal head on the side of a pole is, in the pole's own space. Two that look opposite ways can be on the same
## side. The later one is then held forward, toward its own drivers, on longer pipes, until it is clear behind the first.
static func beside(d: Dictionary, q: Dictionary, r: float) -> Transform3D:
	if framed(d, int(q.pole)):
		var fwd := Vector3(q.h[0], 0, q.h[1])
		return Transform3D(Basis.looking_at(-fwd, Vector3.UP), Vector3(0, q.y + RAISED, 0) - fwd * around(d, q))
	var f := _aside(d, q, r)
	for o: Dictionary in d.heads:
		if is_same(o, q):
			break
		if o.mount != "post" or int(o.pole) != int(q.pole):
			continue
		var there := solid(beside(d, o, r), o, d.style == "west")
		for i in 40:
			if not meets(solid(f, q, d.style == "west", 0.02), there):
				break
			f.origin -= f.basis.z * 0.02
	return f


## What a signal head fills in its frame `f`, as upright blocks `room` larger all round: the housing, the visors, the plate.
static func solid(f: Transform3D, q: Dictionary, plate: bool, room := 0.0) -> Array:
	var wide := 0.345 if q.type in ["doghouse", Hybrid.TYPE] else 0.175
	var tall := 0.69 if q.type == "fya4" else 0.52
	var y := f.origin.y
	var out := [
		_block(f, Vector2(0, 0.068), Vector2(wide + room, 0.090 + room), y - tall, y + tall),
		_block(f, Vector2(0, -0.147), Vector2(wide - 0.010 + room, 0.125 + room), y - tall, y + tall)]
	if plate:
		out.append(_block(f, Vector2(0, 0.022), Vector2(wide + 0.127 + room, 0.004 + room), y - tall - 0.125, y + tall + 0.125))
	return out


static func _aside(d: Dictionary, q: Dictionary, r: float) -> Transform3D:
	var fwd := Vector3(q.h[0], 0, q.h[1])
	var f := Transform3D(Basis.looking_at(-fwd, Vector3.UP), Vector3.ZERO)
	# On the side away from the traffic.
	var side: Vector3 = f.basis.x * (-1.0 if q.get("extra", false) or q.type == "ball3" else 1.0)
	var out := r + 0.27
	if d.style == "west":
		# These have backplates too, and an arrow for the left lanes hangs to the left of its pole, away from the road.
		out = r + 0.36
		if q.type == "arrow3":
			side = f.basis.x
	f.origin = Vector3(0, q.y, 0) + side * out - fwd * 0.02
	return f


## The pedestrian heads of a pole, each {pj, kind, frame, clear}: `frame` in the pole's own space with -Z to whoever
## crosses, and the kind as in `style`, or "far" for one in front on longer pipes, or "top". What the signal has comes
## first. Where that would put one into its neighbour, a signal head or its pipes, the nearest to it that does not.
## `busy`: something else is up there that needs the pole at its full height.
static func on(id: int, d: Dictionary, pi: int, busy := false) -> Array:
	var p: Dictionary = d.poles[pi]
	var mine := range(d.peds.size()).filter(func(pj: int) -> bool: return int(d.peds[pj].pole) == pi)
	if mine.is_empty():
		return []
	var others := []
	for q: Dictionary in d.heads:
		if q.mount == "post" and int(q.pole) == pi:
			others.append(_signal(d, q, thick(d, p, q.y)))
	if mine.size() == 1 and others.is_empty() and p.kind == "pedestal" and not busy and tops(id):
		return [{"pj": mine[0], "kind": "top", "frame": _frame(d, p, mine[0], "top"), "clear": true}]
	var hand := "l" if hash("%d hand" % id) % 2 else "r"
	var other := "r" if hand == "l" else "l"
	var order: Array = {
		"left": ["left", "right", "front", "far"],
		"right": ["right", "left", "front", "far"],
		"front": ["front", "far", "left", "right"],
		"clamp": ["clamp_" + hand, "clamp_" + other, "front", "far", "left", "right"]}[style(id)]
	if framed(d, pi):
		order = ["left", "right", "front", "far"]
	if d.style == "west":
		# Where their streets have a median a one-way sign, 4 ft wide and as high as these, stands to the left of the pole.
		var last := order.filter(func(k: String) -> bool: return k in ["left", "clamp_l"])
		order = order.filter(func(k: String) -> bool: return k not in last) + last
	var ways := [[]]
	for pj: int in mine:
		var next := []
		for w: Array in ways:
			for k: String in order:
				next.append(w + [k])
		ways = next
	var best := []
	var least := 1e9
	for w: Array in ways:
		var cost := 0.0
		for k: String in w:
			# As the others here if it can be.
			cost += order.find(k) + (0.0 if k == w[0] else 1.5)
		if cost >= least:
			continue
		var boxes := others.duplicate()
		var hits := 0
		for i in w.size():
			var b := boxes_of(d, p, mine[i], w[i])
			for o: Array in boxes:
				hits += 1 if meets(b, o) else 0
			boxes.append(b)
		cost += hits * 100.0
		if cost < least:
			least = cost
			best = w
	return range(mine.size()).map(func(i: int) -> Dictionary:
		return {"pj": mine[i], "kind": best[i], "frame": _frame(d, p, mine[i], best[i]), "clear": least < 100.0})


static func _frame(d: Dictionary, p: Dictionary, pj: int, kind: String) -> Transform3D:
	var q: Dictionary = d.peds[pj]
	var fwd := Vector3(q.face[0], 0, q.face[1]).normalized()
	var f := Transform3D(Basis.looking_at(fwd, Vector3.UP), Vector3.ZERO)
	var r := thick(d, p, UP)
	var at := Vector3.ZERO
	match kind:
		"left": at = f.basis.x * (r + BESIDE)
		"right": at = f.basis.x * -(r + BESIDE)
		"clamp_l": at = f.basis.x * (r + CLOSE)
		"clamp_r": at = f.basis.x * -(r + CLOSE)
		"front": at = fwd * (r + BEFORE)
		"far": at = fwd * maxf(r + BEFORE, 0.38)
	f.origin = at + fwd * INTO + Vector3(0, UP, 0)
	return f


## The heads that are held together with `q`, itself among them: at one place on a wire, or on a frame at the top of a
## post. More than one of them stand round what holds them, each toward its own drivers.
static func cluster(d: Dictionary, q: Dictionary) -> Array:
	if q.mount == "post":
		return _on_post(d, int(q.pole)) if framed(d, int(q.pole)) else [d.heads.find(q)]
	return range(d.heads.size()).filter(func(i: int) -> bool:
		var o: Dictionary = d.heads[i]
		return o.mount == "span" and q.mount == "span" and int(o.span) == int(q.span) and absf(float(o.u) - float(q.u)) < 0.05)


static func _on_post(d: Dictionary, pi: int) -> Array:
	return range(d.heads.size()).filter(func(i: int) -> bool: return d.heads[i].mount == "post" and int(d.heads[i].pole) == pi)


## Whether the signal heads of a post are on one frame at its top, with those for people on another below: at a few of
## the signals that stand on posts, or where the map says so, wherever two streets or more have theirs on the same one.
static func framed(d: Dictionary, pi: int) -> bool:
	if d.style != "post" or not d.has("id") or not d.get("framed", false) and hash("%d frames" % int(d.id)) % 100 >= 14:
		return false
	var mine := _on_post(d, pi)
	return mine.size() > 1 and mine.all(func(i: int) -> bool: return mine.all(func(j: int) -> bool:
		var a: Dictionary = d.heads[i]
		var b: Dictionary = d.heads[j]
		return i == j or a.h[0] * b.h[0] + a.h[1] * b.h[1] < 0.3))


## How far before its hanger, or the middle of its post, a head is: right under a hanger when it is alone.
static func around(d: Dictionary, q: Dictionary) -> float:
	var by := cluster(d, q).map(func(i: int) -> Dictionary: return d.heads[i]).filter(func(o: Dictionary) -> bool: return not is_same(o, q))
	if by.is_empty():
		return 0.0
	return AROUND + (WIDER if by.any(func(o: Dictionary) -> bool: return o.type == "doghouse") else 0.0)



# ---------------------------------------------------------------- the wires

const HEADS := 6.0                      # the middle of the heads on a wire, over the middle of the junction
const TETHER := 5.25                    # and the tether below them, at its poles

## One wire: {a, b: its ends, long, sag}.
static func wire(d: Dictionary, wi: int) -> Dictionary:
	var w: Dictionary = d.spans[wi]
	var p: Array = d.poles[int(w.a)].p
	var q: Array = d.poles[int(w.b)].p
	var a := Vector3(p[0], d.p[1] + 8.7, p[2])
	var b := Vector3(q[0], d.p[1] + 8.7, q[2])
	var long := a.distance_to(b)
	# A long one across the junction is drawn tighter, or its middle would be too low.
	return {"a": a, "b": b, "long": long, "sag": minf(0.05 * long, 1.4) if d.spans.size() == 1 else 0.05 * long}


## A place on it, so far from its first end.
static func on_wire(w: Dictionary, u: float) -> Vector3:
	var f: float = u / w.long
	return (w.a as Vector3).lerp(w.b, f) - Vector3(0, 4.0 * w.sag * f * (1.0 - f), 0)


## Whether a signal has a light tether below its heads, from pole to pole, which keeps them from swinging much. Many have.
static func tied(id: int) -> bool:
	return hash("%d tether" % id) % 100 < 55


## How high the tether is over `HEADS`' level, so far along.
static func tether(w: Dictionary, u: float) -> float:
	var f: float = u / w.long
	return TETHER - 0.48 * f * (1.0 - f)


## Where on the wire of an approach what sees its cars hangs, as [wire, how far along]: as near to its heads as there is room beside
## all that hangs there. `others`: the places of those that are there already. Nothing where there is no room.
static func eye_at(d: Dictionary, ap: Dictionary, others: Array) -> Array:
	var mine: Array = d.heads.filter(func(q: Dictionary) -> bool: return q.mount == "span" and int(q.leg) == int(ap.leg))
	if d.style != "span" or mine.is_empty():
		return []
	var wi := int(mine[0].span)
	var long: float = wire(d, wi).long
	var busy := others.filter(func(o: Array) -> bool: return o[0] == wi).map(func(o: Array) -> float: return o[1])
	for q: Dictionary in d.heads:
		if q.mount == "span" and int(q.span) == wi:
			busy.append(float(q.u))
	for a: Dictionary in d.approaches:
		var s := sign_at(d, a)
		if not s.is_empty() and s[0] == wi:
			busy.append(s[1])
	var mid: float = mine.map(func(q: Dictionary) -> float: return q.u).reduce(func(t: float, u: float) -> float: return t + u) / mine.size()
	for i in 80:
		var u := mid + 0.1 * (i / 2) * (1.0 if i % 2 else -1.0)
		if u > 1.5 and u < long - 1.5 and busy.all(func(o: float) -> bool: return absf(o - u) > 0.9):
			return [wi, u]
	return []


# ---------------------------------------------------------------- a sign between two heads

const SIGN := Vector2(0.61, 0.76)       # NO TURN ON RED, 24 by 30 in
const SIGN_UNDER := 0.22                # its top below the wire

## Where on its wire the sign of an approach whose drivers may not turn on red hangs: midway between two of its heads, as
## [wire, how far along]. Nothing where they may, or where there is no room beside the heads.
static func sign_at(d: Dictionary, ap: Dictionary) -> Array:
	if d.style != "span" or not ap.get("ntor", false):
		return []
	var mine: Array = d.heads.filter(func(q: Dictionary) -> bool: return q.mount == "span" and int(q.leg) == int(ap.leg))
	for i in mine.size() - 1:
		var u := (float(mine[i].u) + float(mine[i + 1].u)) / 2.0
		if mine[i].span == mine[i + 1].span and d.heads.all(func(q: Dictionary) -> bool: return q.mount != "span" or q.span != mine[i].span or absf(float(q.u) - u) > 0.95):
			return [int(mine[i].span), u]
	return []


# ---------------------------------------------------------------- what is in whose way

## The room that a pedestrian head and what holds it take up, as upright blocks: [middle, axis, half, from, to].
static func boxes_of(d: Dictionary, p: Dictionary, pj: int, kind: String) -> Array:
	var f := _frame(d, p, pj, kind)
	# The hood before it, and the box behind.
	var out := [_block(f, Vector2(0, 0.015), Vector2(0.25, 0.185), UP - 0.275, UP + 0.275)]
	var r := thick(d, p, UP)
	var to := f * Vector3(0, 0, INTO) * Vector3(1, 0, 1)
	if to.length() < 0.01:
		return out
	var way := Transform3D(Basis.looking_at(to, Vector3.UP), Vector3.ZERO)
	var from := r * 0.8
	if kind.begins_with("clamp"):
		out.append(_block(way, Vector2(0, -(from + to.length()) / 2.0), Vector2(0.055, (to.length() - from) / 2.0), UP - 0.16, UP + 0.16))
	else:
		for y: float in [UP - PIPE, UP + PIPE]:
			out.append(_block(way, Vector2(0, -(from + to.length()) / 2.0), Vector2(0.034, (to.length() - from) / 2.0), y - 0.03, y + 0.03))
			out.append(_block(way, Vector2(0, -(r + 0.02)), Vector2(0.037, 0.03), y - 0.063, y + 0.063))
	return out


static func _signal(d: Dictionary, q: Dictionary, r: float) -> Array:
	var f := beside(d, q, r)
	var wide := 0.36 if q.type in ["doghouse", Hybrid.TYPE] else 0.19
	var tall := 0.69 if q.type == "fya4" else 0.52
	var out := [_block(f, Vector2(0, -0.06), Vector2(wide, 0.22), f.origin.y - tall, f.origin.y + tall)]
	if d.style == "west":
		out.append(_block(f, Vector2(0, 0.022), Vector2(wide + 0.12, 0.01), q.y - tall - 0.125, q.y + tall + 0.125))
	var to := f.origin * Vector3(1, 0, 1)
	var way := Transform3D(Basis.looking_at(to, Vector3.UP), Vector3.ZERO)
	for y: float in [f.origin.y + SIGNAL_PIPE, f.origin.y - SIGNAL_PIPE]:
		out.append(_block(way, Vector2(0, -to.length() / 2.0), Vector2(0.024, to.length() / 2.0), y - 0.024, y + 0.024))
		out.append(_block(way, Vector2(0, -(r + 0.02)), Vector2(0.037, 0.03), y - 0.041, y + 0.041))
	return out


static func _block(f: Transform3D, at: Vector2, half: Vector2, from: float, to: float) -> Array:
	var c := f * Vector3(at.x, 0, at.y)
	return [Vector2(c.x, c.z), Vector2(f.basis.x.x, f.basis.x.z).normalized(), half, from, to]


static func meets(a: Array, b: Array) -> bool:
	for p: Array in a:
		for q: Array in b:
			if p[3] < q[4] and q[3] < p[4] and _over(p, q):
				return true
	return false


## Whether two rectangles on the ground overlap: they do unless one of their four directions has a gap.
static func _over(p: Array, q: Array) -> bool:
	for n: Vector2 in [p[1], (p[1] as Vector2).orthogonal(), q[1], (q[1] as Vector2).orthogonal()]:
		var reach := 0.0
		for b: Array in [p, q]:
			reach += absf(n.dot(b[1])) * b[2].x + absf(n.dot((b[1] as Vector2).orthogonal())) * b[2].y
		if absf(n.dot(p[0] - q[0])) >= reach:
			return false
	return true
