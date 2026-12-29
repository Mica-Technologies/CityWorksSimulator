class_name ZonePlan
extends RefCounted
## What the manual asks of a work zone, as numbers: where each sign and each cone goes for a kind of closure, and how what
## has been set out measures up. Places are `u`, along the street the way the closed lane runs, from where the work begins,
## and `x`, across it from the middle toward the curb of the work, both in meters. It knows nothing of the city.

const FT := 0.3048
## Stopping sight distance in feet, by the speed limit. It is the length of the buffer, too.
const SIGHT := {20: 115, 25: 155, 30: 200, 35: 250, 40: 305, 45: 360, 50: 425, 55: 495}
## Streets by their class: half the median, width of a lane, shoulder, verge and sidewalk. As the map is built.
const STREETS := {
	"main": [1.65, 3.3, 2.4, 0.0, 3.8], "major": [1.8, 3.5, 0.6, 1.5, 1.7], "minor": [0.0, 3.4, 1.5, 1.2, 1.6],
	"collector": [0.0, 3.3, 1.2, 1.5, 1.5], "core": [0.0, 3.3, 2.4, 0.0, 3.2], "side": [0.0, 3.1, 2.2, 0.0, 2.6],
	"industrial": [0.0, 3.7, 1.0, 1.2, 1.5], "local": [0.0, 3.0, 1.2, 1.4, 1.5],
}
const NAMES := {"shoulder": "Work on the shoulder", "edge": "Shoulder work close to the lane", "walk": "Sidewalk closed, walkers cross over", "flag": "One lane, two-way, with flaggers", "yield": "One lane, two-way, on a quiet street", "shift": "Both lanes shifted over", "lane": "Right lane closed on a wide street"}
const TA := {"shoulder": "TA-3", "edge": "TA-6", "walk": "TA-28", "flag": "TA-10", "yield": "TA-11"}
## In the order drivers meet them.
const SIGNS := {"shoulder": ["shoulder"], "edge": ["ahead"], "walk": [], "flag": ["ahead", "onelane", "flagger"], "yield": ["ahead", "onelane"], "shift": ["ahead", "shiftl"], "lane": ["ahead", "right", "merge"]}
const TWO_WAY := 16.5                # the taper where both ways share a lane: 50 to 100 ft
const STATION := 6.0                 # from the first cone back to the flagger
const LINE := 11.0                   # and to where the first car stops
const ROOM := 20.0                   # kept free at the corners, about
const QUEUE := 36.0                  # and room to line up, where flaggers stop people
const GATE := 1.72                   # how wide a barricade for a sidewalk is
const OPEN := 0.40                   # the most of a sidewalk that may stay open beside one: nobody gets through sixteen inches
const GATE_NEAR := 7.0               # how far from the end of the work it may stand
const CORNER := 6.0                  # and the notice from the corner
const RAMP := 2.85                   # how far past the middle of the crosswalk, where a corner counts from, the curb is still lowered
const FOOT := Vector2(0.55, 0.39)    # half the room a sign on its stand takes, across the street and along it
const PASS := 1.22                   # what has to stay free to walk on beside a sign: 48 inches
const TURNED := 0.6                  # how far a sign may be turned from those it is for, in radians
const QUIET := 1000                  # cars a day: with no more than that there are gaps enough to go by turns


static func feet(m: float) -> String:
	return "%d ft" % roundi(m / FT)


## Between signs, and from the last one to where things begin. The manual has 100 ft for slow city streets and 350 for fast
## ones and leaves it to each city what is fast: here, 35 mph and up.
static func apart(mph: int, rural: bool) -> float:
	return (500.0 if rural else (350.0 if mph >= 35 else 100.0)) * FT


static func sight(mph: int) -> float:
	return float(SIGHT.get(clampi(int(round(mph / 5.0)) * 5, 20, 55), 200)) * FT


## The full merging taper for an offset of so many meters.
static func taper(across: float, mph: int) -> float:
	var w := across / FT
	return (w * mph * mph / 60.0 if mph <= 40 else w * mph) * FT


## How long the slant has to be: [least, most].
static func slant(g: Dictionary) -> Array:
	var full := taper(float(g.across), int(g.mph))
	match g.app:
		"flag", "yield": return [50.0 * FT, 100.0 * FT]
		"shift": return [full * 0.5, full * 1.2]
		"shoulder", "edge": return [full / 3.0, maxf(full, 20.0)]
	return [full, full * 1.5]


## The most between two cones: in the slant, and beside the work.
static func gaps(g: Dictionary) -> Array:
	var v := float(g.mph) * FT
	return [20.0 * FT if g.app in ["flag", "yield"] else v, v * 2.0]


## How far the kerb is from the middle of a street.
static func kerb_of(cls: String, rural: bool) -> float:
	var c: Array = STREETS.get(cls, STREETS.local)
	return c[0] + c[1] * (2.0 if cls in ["main", "major"] else 1.0) + (maxf(c[2], 1.0) if rural else float(c[2]))


## How both directions share one lane past `long` meters of work: by turns on their own, where few come, slowly, and each
## sees the other through the whole of it; with flaggers everywhere else.
static func two_way(e: Dictionary, long: float) -> String:
	return "yield" if int(e.mph) <= 25 and int(e.get("vol", 9999)) <= QUIET and long < 30.0 else "flag"


## With as much of a buffer as there is room for before `begins`, the distance to the corner.
static func buffered(g: Dictionary, begins: float) -> Dictionary:
	g.buffer = 0.0
	if g.app in ["flag", "lane"]:
		g.buffer = clampf(begins - before(g), 0.0, sight(g.mph))
	return g


static func device(mph: int) -> String:
	return "drum" if mph >= 45 else "cone"


## The numbers of a closure on a street of this class. `buffer` below zero asks for the full one.
static func shape(app: String, cls: String, mph: int, rural: bool, long: float, buffer := -1.0) -> Dictionary:
	var c: Array = STREETS.get(cls, STREETS.local)
	var many: bool = cls in ["main", "major"]
	var shoulder: float = maxf(c[2], 1.0) if rural else float(c[2])
	var kerb := kerb_of(cls, rural)
	var g := {"app": app, "mph": mph, "rural": rural, "long": long, "kerb": kerb, "far": kerb, "many": many, "buffer": 0.0, "lane": float(c[1]), "middle": float(c[0])}
	match app:
		"flag", "yield": g.line = 0.2
		"shift": g.line = kerb - 2.7
		"lane": g.line = float(c[0]) + float(c[1]) - 0.6
		"walk": g.line = kerb
		_: g.line = kerb - shoulder + (0.1 if rural else 0.0)
	g.across = 12.0 * FT if app == "lane" else kerb - float(g.line)
	if app == "shift":
		# Two lanes of ten feet and a row of cones between them have to fit past the work.
		g.across = 1.35
		g.mid = g.line - 3.55
	if app in ["flag", "lane"]:
		g.buffer = sight(mph) if buffer < 0.0 else buffer
	g.over = app in ["flag", "shift", "lane"]      # END ROAD WORK past it
	g.slant = TWO_WAY if app in ["flag", "yield"] else snappedf(float(slant(g)[0]) + 0.3, 0.1)
	g.walk = kerb + 0.15 + float(c[3]) + float(c[4]) / 2.0
	g.wide = float(c[4])
	return g


## Where the slant begins.
static func start(g: Dictionary) -> float:
	return -(float(g.buffer) + float(g.slant) + 3.0)


## Where the cones end.
static func finish(g: Dictionary) -> float:
	return float(g.long) + 3.0 + tail(g)


## The taper past the work that gives the lane back.
static func tail(g: Dictionary) -> float:
	match g.app:
		"walk": return 0.0
		"shift": return g.slant
		"flag", "yield", "lane": return TWO_WAY
	return 3.0


## From where the signs of each way are measured: the first thing that way meets.
static func first(g: Dictionary, way: int) -> float:
	var s := start(g) if way > 0 else finish(g)
	return s - way * STATION if g.app == "flag" else s


## The signs one way meets. Where the lanes shift, those who come the other way shift to their right.
static func signs(g: Dictionary, way: int) -> Array:
	var l: Array = SIGNS[g.app]
	return l if way > 0 else l.map(func(k: String) -> String: return "shiftr" if k == "shiftl" else k)


static func both(g: Dictionary) -> bool:
	return g.app in ["flag", "yield", "shift", "edge"]


## What has to lie within the block: [from, to]. The signs may stand before the corner.
static func span(g: Dictionary) -> Array:
	var more := QUEUE if g.app == "flag" else 4.0
	return [first(g, 1) - more, (first(g, -1) if both(g) else finish(g)) + more]


## The street it takes before the work and after where it begins.
static func before(g: Dictionary) -> float:
	return ROOM - float(span(g)[0])


static func after(g: Dictionary) -> float:
	return ROOM + float(span(g)[1])


## Every sign, cone and barricade in its place: [{kind, u, x, way}]. `way` 1 is for those who drive in the closed lane and
## -1 for those who come the other way; walkers likewise. `ends` are the corners, for a sidewalk. `clear` moves a sign
## out of a crossing: it is given a `u` and the way that has to see it.
static func lay(g: Dictionary, ends := [], clear := Callable()) -> Array:
	var out := []
	var put := func(kind: String, u: float, x: float, way: int) -> void: out.append({"kind": kind, "u": u, "x": x, "way": way})
	var long: float = g.long
	if g.app == "walk":
		for way: int in [1, -1]:
			var c: Array = corner(g, ends, way)
			put.call("cross", c[0], c[1], way)
		for way: int in [1, -1]:
			put.call("walk", 0.0 if way > 0 else long, walk_x(g, way) + _gate_at(g, 0), way)
		# On a wide one, more beside the first, a step behind it so that they overlap. They come last: a save knows the
		# others by their number.
		for i in range(1, gates(g)):
			for way: int in [1, -1]:
				put.call("walk", (0.0 if way > 0 else long) + way * 0.35 * (i % 2), walk_x(g, way) + _gate_at(g, i), way)
		return out
	var a := apart(g.mph, g.rural)
	for way: int in [1, -1] if both(g) else [1]:
		var l := signs(g, way)
		var us := []
		var at := first(g, way)
		for i in l.size():
			at -= way * a
			if clear.is_valid():
				at = clear.call(at, way)
			us.push_front(at)
		for i in l.size():
			put.call(l[i], us[i], (float(g.kerb) if way > 0 else -float(g.far)) + 0.75 * way, way)
	for way: int in ([1, -1] if both(g) else [1]) if g.over else []:
		var at := (first(g, -way) if both(g) else finish(g)) + way * 100.0 * FT
		if clear.is_valid():
			at = clear.call(at, -way)
		put.call("end", at, (float(g.kerb) if way > 0 else -float(g.far)) + 0.75 * way, way)
	var dev := device(g.mph)
	var gap := gaps(g)
	var x0: float = float(g.kerb) - minf(0.45, float(g.across) * 0.15) if g.app != "shift" else minf(float(g.line) + float(g.across), float(g.kerb) - 0.3)
	var from := start(g)
	var full := from + float(g.slant)
	var n := maxi(1, ceili(float(g.slant) / (float(gap[0]) * 0.98)))
	for i in n + 1:
		var k := i / float(n)
		put.call(dev, lerpf(from, full, k), lerpf(x0, g.line, k), 1)
	# Beside the buffer and the work, up to the end of it.
	var to := long + 3.0
	var m := maxi(1, ceili((to - full) / minf(float(gap[1]) * 0.98, 12.0 if g.app in ["edge", "shoulder"] else 99.0)))
	for i in range(1, m + 1):
		put.call(dev, lerpf(full, to, i / float(m)), g.line, 1)
	if tail(g) > 4.0:
		# About twenty feet apart, where it is a short one.
		var p := n if g.app == "shift" else ceili(tail(g) / (20.0 * FT))
		for i in range(1, p + 1):
			var k := i / float(p)
			put.call(dev, lerpf(to, finish(g), k), lerpf(g.line, x0, k), 1)
	else:
		put.call(dev, to + 3.0, lerpf(g.line, g.kerb, 0.5), 1)
	if g.app == "shift":
		var c := maxi(1, ceili((to - full) / (float(gap[1]) * 0.98)))
		for i in c + 1:
			put.call(dev, lerpf(full, to, i / float(c)), g.mid, 1)
	return out


## How many barricades it takes to close a sidewalk from edge to edge.
static func gates(g: Dictionary) -> int:
	return maxi(1, ceili((float(g.wide) - 0.2) / GATE))


## Where each of them stands, from the middle of the walk.
static func _gate_at(g: Dictionary, i: int) -> float:
	var n := gates(g)
	return 0.0 if n == 1 else lerpf(-1.0, 1.0, i / float(n - 1)) * (float(g.wide) - GATE) / 2.0


## The middle of the sidewalk at that end of the work. A closure on a real street knows it: see `ZoneWalk.fit`.
static func walk_x(g: Dictionary, way: int) -> float:
	return g.gates_x[0 if way > 0 else 1] if g.has("gates_x") else float(g.walk)


static func kerb_at(g: Dictionary, way: int) -> float:
	return g.kerbs[0 if way > 0 else 1] if g.has("kerbs") else float(g.kerb)


## Where the sign for that corner goes, [u, x].
static func corner(g: Dictionary, ends: Array, way: int) -> Array:
	var i := 0 if way > 0 else 1
	return g.corners[i] if g.has("corners") else [float(ends[i]) + way * (RAMP + FOOT.y + 0.4), beside(g, float(g.kerb))]


## Whether there is a strip between the curb and the walk that a sign fits on.
static func strip(g: Dictionary) -> float:
	return float(g.walk) - float(g.wide) / 2.0 - float(g.kerb) - 0.15


## Where a sign stands beside a walk whose curb is here: in the middle of the strip. Where there is none, on the walk itself
## right behind the curb, with the rest of it left to walk on.
static func beside(g: Dictionary, kerb: float) -> float:
	return kerb + 0.15 + (strip(g) / 2.0 if strip(g) >= FOOT.x * 2.0 else FOOT.x + 0.03)


## How much of the walk stays free in one piece beside a sign.
static func left_of(g: Dictionary, kerb: float, x: float) -> float:
	var from := kerb + 0.15 + strip(g)
	var to := from + float(g.wide)
	return clampf(maxf(x - FOOT.x - from, to - x - FOOT.x), 0.0, float(g.wide))


## The widest way past barricades that stand at these places across a sidewalk.
static func way_past(g: Dictionary, xs: Array, way := 1) -> float:
	var l := xs.duplicate()
	l.sort()
	var at := walk_x(g, way) - float(g.wide) / 2.0
	var most := 0.0
	for x: float in l:
		most = maxf(most, x - GATE / 2.0 - at)
		at = maxf(at, x + GATE / 2.0)
	return maxf(most, walk_x(g, way) + float(g.wide) / 2.0 - at)


## Where a flagger stands: `end` 0 is before the closed lane, 1 the far end. On the shoulder, beside those they stop.
static func station(g: Dictionary, end: int) -> Vector2:
	return Vector2(first(g, 1), float(g.kerb) + 0.7) if end == 0 else Vector2(first(g, -1), -float(g.far) - 0.7)


## What is wrong with standing there to flag: "" when nothing is, else "lane", "across" or "away".
static func post(g: Dictionary, end: int, u: float, x: float) -> String:
	var way := 1.0 if end == 0 else -1.0
	var up := (u - first(g, int(way))) * way
	if up < -20.0 or up > 28.0:
		return "away"
	if x * way < 0.0:
		return "across"
	# Behind the first cones the lane is closed, on the side where there are any.
	if x * way < float(g.kerb) - 0.35 and not (end == 0 and up > STATION + 1.0):
		return "lane"
	return ""


# ---------------------------------------------------------------- how it measures up

## Looks over what stands: [{kind, u, x, way, off}], where `off` is how far it is turned from those it is for, in radians,
## and `down` a cone that lies on its side. Gives {ok, notes: [[points, text]], rows: [[what, measured, wanted, right]]}.
static func judge(g: Dictionary, things: Array, ends := []) -> Dictionary:
	var notes := []
	var rows := []
	var off := func(points: int, text: String) -> void:
		if not notes.any(func(q: Array) -> bool: return q[1] == text):
			notes.append([points, text])
	if things.any(func(t: Dictionary) -> bool: return t.get("down", false)):
		off.call(6, "A cone is lying on its side")
	if g.app == "walk":
		_walkers(g, things, ends, off, rows)
	else:
		for way: int in [1, -1] if both(g) else [1]:
			_signs(g, things, way, off, rows)
		_cones(g, things, off, rows)
	return {"ok": notes.is_empty(), "notes": notes, "rows": rows}


## How near and how far signs may stand from each other, as parts of what `apart` says.
const NEAR := 0.85
const FAR := 2.5


static func _signs(g: Dictionary, things: Array, way: int, off: Callable, rows: Array) -> void:
	var want := signs(g, way)
	var a := apart(g.mph, g.rural)
	var mid := float(g.long) / 2.0
	var base := first(g, way)
	var side := "" if not both(g) else (", your side" if way > 0 else ", far side")
	# From the one that is met first.
	var here := things.filter(func(t: Dictionary) -> bool: return t.kind in FACED and t.kind != "end" and (t.u < mid) == (way > 0))
	here.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.u * way < q.u * way)
	if g.over:
		var last := things.filter(func(t: Dictionary) -> bool: return t.kind == "end" and (t.u > mid) == (way > 0))
		if last.is_empty() and not way in g.get("past_end", []):
			off.call(3, "Nothing tells drivers%s that it's over" % (" on the far side" if way < 0 else ""))
		elif not last.is_empty() and float(last[0].off) > 0.6:
			off.call(8, "A sign facing the wrong way")
	var order := here.map(func(t: Dictionary) -> String: return t.kind)
	for k: String in want:
		if order.count(k) == 0:
			off.call(12, "Missing sign: %s" % ZoneModels.word(k))
	for k: String in order:
		if k not in want:
			off.call(6, "A sign that doesn't belong here: %s" % ZoneModels.word(k))
	var seen := order.filter(func(k: String) -> bool: return k in want)
	if seen != want.filter(func(k: String) -> bool: return k in seen):
		off.call(12, "Signs in the wrong order")
	for i in here.size():
		var t: Dictionary = here[i]
		var next: float = here[i + 1].u if i + 1 < here.size() else base
		var gap := (next - float(t.u)) * way
		var right := gap > a * NEAR and gap < a * FAR
		rows.append(["%s to %s%s" % [ZoneModels.short(t.kind), ZoneModels.short(here[i + 1].kind) if i + 1 < here.size() else ("the flagger" if g.app == "flag" else "the first cone"), side], feet(gap), feet(a), right])
		if gap <= a * NEAR:
			off.call(6, "Signs too close together: %s where it should be %s" % [feet(gap), feet(a)])
		elif gap >= a * FAR:
			off.call(4, "A sign too far out: %s where %s would do" % [feet(gap), feet(a)])
		if float(t.off) > 0.6:
			off.call(8, "A sign facing the wrong way")
		var out := absf(t.x) - float(g.kerb if way > 0 else g.far)
		if out < -0.35 and not (float(t.x) * way < 0.0):
			off.call(6, "A sign standing in the road")
		elif float(t.x) * way < 0.0:
			off.call(6, "A sign on the wrong side of the street")
		elif out > 4.0:
			off.call(4, "A sign too far off the road to be read")


## What has a face that has to be turned to somebody.
const FACED := ["ahead", "onelane", "flagger", "shiftl", "shiftr", "shoulder", "right", "merge", "cross", "end"]


static func _cones(g: Dictionary, things: Array, off: Callable, rows: Array) -> void:
	var dev := device(g.mph)
	var row := things.filter(func(t: Dictionary) -> bool: return t.kind in ["cone", "drum"] and not t.get("down", false))
	var mid := row.filter(func(t: Dictionary) -> bool: return g.has("mid") and float(t.x) < float(g.line) - 1.6)
	row = row.filter(func(t: Dictionary) -> bool: return not t in mid)
	row.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.u < q.u)
	if row.size() < 3:
		off.call(20, "No row of %ss to close it" % dev)
		return
	if dev == "drum" and row.any(func(t: Dictionary) -> bool: return t.kind == "cone"):
		off.call(4, "Cones on a fast road, where drums belong")
	var from := float(row[0].u)
	var full := NAN
	for t: Dictionary in row:
		if float(t.x) < float(g.line) + minf(0.4, float(g.across) * 0.3):
			full = t.u
			break
	if is_nan(full) or full > 1.0:
		off.call(14, "The %ss never reach the line they should close" % dev)
		full = minf(0.0, float(row[row.size() / 2].u)) if is_nan(full) else full
	var l := full - from
	var s := slant(g)
	var most := float(s[1]) * 1.1
	rows.append(["Length of the taper", feet(l), "%s to %s" % [feet(s[0]), feet(s[1])] if g.app in ["flag", "yield"] else "at least %s" % feet(s[0]), l >= float(s[0]) * 0.93 and l <= most])
	if l < float(s[0]) * 0.93:
		off.call(12, "Taper too short: %s where it should be %s" % [feet(l), feet(s[0])])
	elif l > most:
		off.call(4, "Taper longer than it should be: %s" % feet(l))
	var gap := gaps(g)
	var wide := 0.0
	var loose := 0.0
	for i in row.size() - 1:
		var d := float(row[i + 1].u) - float(row[i].u)
		if float(row[i].u) < full - 0.1:
			wide = maxf(wide, d)
		elif float(row[i].u) < float(g.long):
			loose = maxf(loose, d)
	rows.append(["Widest gap in the taper", feet(wide), "at most %s" % feet(gap[0]), wide <= float(gap[0]) * 1.12])
	rows.append(["Widest gap beside the work", feet(loose), "at most %s" % feet(gap[1]), loose <= float(gap[1]) * 1.12])
	if wide > float(gap[0]) * 1.12:
		off.call(8, "A gap of %s in the taper, where %s is the most" % [feet(wide), feet(gap[0])])
	if loose > float(gap[1]) * 1.12:
		off.call(8, "A gap of %s beside the work, where %s is the most" % [feet(loose), feet(gap[1])])
	if float(g.buffer) > 0.0:
		var b := -full
		rows.append(["Buffer before the work", feet(b), feet(g.buffer), b >= float(g.buffer) * 0.9])
		if b < float(g.buffer) * 0.9:
			off.call(8, "Buffer too short: %s where it should be %s" % [feet(b), feet(g.buffer)])
	if float(row[-1].u) < float(g.long) - 0.5:
		off.call(8, "The %ss stop before the work does" % dev)
	elif g.app in ["flag", "yield", "lane"]:
		var d := float(row[-1].u) - float(g.long)
		rows.append(["Taper past the work", feet(d), "50 to 100 ft", d >= 50.0 * FT * 0.9 and d <= 100.0 * FT * 1.2])
		if d < 50.0 * FT * 0.9:
			off.call(5, "No proper taper past the work")
	if g.has("mid"):
		mid.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.u < q.u)
		var open := 999.0 if mid.is_empty() else maxf(float(mid[0].u) - full, float(g.long) - float(mid[-1].u))
		for i in mid.size() - 1:
			open = maxf(open, float(mid[i + 1].u) - float(mid[i].u))
		rows.append(["Row between the two lanes", "missing" if mid.is_empty() else "gaps up to %s" % feet(open), "at most %s" % feet(gap[1]), open <= float(gap[1]) * 1.12])
		if open > float(gap[1]) * 1.12:
			off.call(10, "Nothing keeps the two directions apart" if mid.is_empty() else "A gap in the row between the two lanes")


static func _walkers(g: Dictionary, things: Array, ends: Array, off: Callable, rows: Array) -> void:
	for way: int in [1, -1]:
		var side := "near end" if way > 0 else "far end"
		var at := 0.0 if way > 0 else float(g.long)
		var gate := things.filter(func(t: Dictionary) -> bool: return t.kind == "walk" and absf(float(t.u) - at) < GATE_NEAR)
		if gate.is_empty():
			off.call(15, "The sidewalk is open at the %s" % side)
		else:
			var past := way_past(g, gate.map(func(t: Dictionary) -> float: return t.x), way)
			rows.append(["%s across the sidewalk, %s" % ["Barricade" if gates(g) == 1 else "Barricades", side], "in place" if past <= OPEN else "%s left open" % feet(past), "all the way across", past <= OPEN])
			if past > OPEN:
				off.call(8, "A barricade that people can walk around")
			if gate.any(func(t: Dictionary) -> bool: return float(t.off) > TURNED):
				off.call(6, "A sign facing the wrong way")
		var end: float = ends[0 if way > 0 else 1]
		var sign_ := things.filter(func(t: Dictionary) -> bool: return t.kind == "cross" and (float(t.u) - float(g.long) / 2.0) * way < 0.0)
		if sign_.is_empty():
			off.call(12, "No sign at the corner, %s" % side)
			continue
		var c: Dictionary = sign_[0]
		var far := absf(float(c.u) - end)
		rows.append(["Sign at the corner, %s" % side, "at the corner" if far < CORNER else "%s from it" % feet(far), "where people can still cross", far < CORNER])
		if far >= CORNER:
			off.call(10, "People find out too far from the corner")
		if float(c.off) > 0.6:
			off.call(6, "A sign facing the wrong way")
		# All of its feet count, not only the middle of it.
		var kerb := kerb_at(g, way)
		if float(c.x) - FOOT.x < kerb - 0.05:
			off.call(6, "A sign standing over the road")
		elif (float(c.u) - end) * way < RAMP + FOOT.y - 0.1:
			off.call(5, "A sign standing in the way of the crosswalk")
		elif left_of(g, kerb, float(c.x)) < PASS:
			off.call(5, "A sign standing in the way of walkers")
