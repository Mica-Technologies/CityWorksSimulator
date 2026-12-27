class_name CurbRules
extends RefCounted
## What the signs, the paint and the law say about each piece of curb, from the map's parking.json, and what a parked car
## does wrong there. It needs no city around it. A curb is Vector2i(street, side): side 0 is on the right of the way the
## street is drawn. Times are minutes since the first Monday, as `Crew.now` has them.
##
## A car is plain values: {id, e, dir, s: how far along the street, x: how far from its middle, y: how high the road is,
## face: 1 with the traffic or -1 against it, kind, paint, plate, from, to: when it comes and goes, and where they matter
## out: double parked, paid: until when, card: the placard ("ok", "old", "hidden" or ""), load: goods are being carried,
## tire: where its valves stood when it parked}.

## What a ticket can say: [its name, what the officer says it is, the fine].
const WRONGS := {
	"hydrant": ["Blocking a hydrant", "within 10 feet of a hydrant", 100],
	"crosswalk": ["On a crosswalk", "on a crosswalk", 85],
	"access": ["Accessible space, no placard", "in an accessible space without a valid placard", 300],
	"driveway": ["Blocking a driveway", "across a driveway", 85],
	"bus": ["In a bus stop", "in a bus stop", 100],
	"double": ["Double parked", "double parked", 65],
	"corner": ["Too close to the corner", "too close to the corner", 60],
	"none": ["No parking here", "where nobody may park", 55],
	"load": ["In a loading zone", "in a loading zone, with nothing being loaded", 65],
	"clean": ["Street cleaning", "on the cleaning side during its hours", 40],
	"meter": ["Meter not paid", "at a meter with no time left", 30],
	"limit": ["Over the time limit", "over the time limit", 35],
	"wrong_way": ["Facing the wrong way", "facing against the traffic", 35],
}
## Those that stand in somebody's way, which a tow truck may be called for.
const TOWED := ["hydrant", "crosswalk", "driveway", "bus", "double", "clean", "access"]
## Those that hold only because a sign says so.
const SIGNED := ["access", "bus", "none", "load", "clean", "limit"]
const HYDRANT := 3.05                # metres to either side, 10 ft

var regs: Array = []
var posts: Array = []
var faces: Array = []
var meters: Array = []
var stations: Array = []
var curbs := {}                      # Vector2i(street, side) -> its block in the file
var step := 10.0
static var _of := {}                 # folder of a map -> its rules


static func of(dir: String) -> CurbRules:
	if not _of.has(dir):
		_of[dir] = from(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("parking.json"))) if FileAccess.file_exists(dir.path_join("parking.json")) else {})
	return _of[dir]


static func from(d: Variant) -> CurbRules:
	var r := CurbRules.new()
	# A map built before cars could be put along its curbs does not say where those are.
	if d is Dictionary and d.has("step"):
		for k: String in ["regs", "posts", "faces", "meters", "stations", "step"]:
			r.set(k, d[k])
		for b: Dictionary in d.blocks:
			r.curbs[Vector2i(int(b.e), int(b.dir))] = b
	return r


# ---------------------------------------------------------------- places

## The curb at a place along a street: Vector2(how far from the middle of the street, how high the road is).
func curb(k: Vector2i, s: float) -> Vector2:
	var l: Array = curbs[k].curb
	var u := clampf(s / step, 0.0, l.size() - 1.0)
	var i := mini(int(u), l.size() - 2)
	return Vector2(l[i][0], l[i][1]).lerp(Vector2(l[i + 1][0], l[i + 1][1]), u - i)


static func at(e: Dictionary, k: Vector2i, s: float, x: float, y: float) -> Vector3:
	var p: Array = TrashRoute.on(e, s)
	var q: Vector2 = p[0] + Vector2(-(p[1] as Vector2).y, (p[1] as Vector2).x) * x * (1.0 if k.y == 0 else -1.0)
	return Vector3(q.x, y, q.y)


## Where a car stands, with its nose to -Z.
static func stands(e: Dictionary, c: Dictionary) -> Transform3D:
	var k := Vector2i(int(c.e), int(c.dir))
	var p: Array = TrashRoute.on(e, c.s)
	var way := Vector3(p[1].x, 0, p[1].y) * (1.0 if k.y == 0 else -1.0) * float(c.get("face", 1))
	return Transform3D(Basis.looking_at(way, Vector3.UP), at(e, k, c.s, c.x, c.y))


## The zones at a place along a curb.
func zones(k: Vector2i, s: float) -> Array:
	return curbs[k].zones.filter(func(z: Dictionary) -> bool: return s >= z.s[0] and s <= z.s[1]) if curbs.has(k) else []


## The sign that speaks for a place in a zone: the number of its post, or -1.
func sign_for(k: Vector2i, z: Dictionary, s: float) -> int:
	var best := -1
	for i: float in z.posts:
		if best < 0 or absf(float(posts[int(i)].s) - s) < absf(float(posts[best].s) - s):
			best = int(i)
	return best


const DAY := {"mon": "Monday", "tue": "Tuesday", "wed": "Wednesday", "thu": "Thursday", "fri": "Friday", "sat": "Saturday", "sun": "Sunday"}

## What a post says, from the top down, the way somebody would read it out.
func reads(i: int) -> String:
	return " ".join(posts[i].hung.map(func(h: Array) -> String: return aloud(faces[int(h[0])].says)))


static func aloud(says: Array) -> String:
	var out := []
	for w: String in " ".join(says).to_lower().split(" "):
		out.append(" to ".join(Array(w.split("-")).map(func(q: String) -> String:
			if q.left(3) in DAY and (q.length() == 3 or q.ends_with("day")):
				return DAY[q.left(3)]
			return q.trim_suffix(q.right(2)) + " " + q.right(2).to_upper() if q.right(2) in ["am", "pm"] and q[0].is_valid_int() else q)))
	var s := " ".join(out)
	for q: Array in [["1 hr", "1-hour"], ["2 hr", "2-hour"], ["parking bus stop", "parking, bus stop"], ["parking loading zone", "parking, loading zone"], [" street cleaning", ", street cleaning"]]:
		s = s.replace(q[0], q[1])
	return s.left(1).to_upper() + s.substr(1) + "."


## The posts of a curb that somebody at this one sees at the same time: where one zone ends and the next begins, they stand
## a step apart, one behind the other.
func beside(k: Vector2i, i: int) -> Array[int]:
	var out: Array[int] = [i]
	var at := Vector3(posts[i].p[0], posts[i].p[1], posts[i].p[2])
	for z: Dictionary in curbs[k].zones if curbs.has(k) else []:
		for n: float in z.posts:
			if int(n) not in out and at.distance_to(Vector3(posts[int(n)].p[0], posts[int(n)].p[1], posts[int(n)].p[2])) < 2.0:
				out.append(int(n))
	return out


# ---------------------------------------------------------------- times

static func holds(r: Dictionary, t: float) -> bool:
	if not r.has("from"):
		return true
	var m := fposmod(t, 1440.0)
	return float(int(t / 1440.0) % 7) in r.get("days", [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0]) and m >= r.from and m < r.to


## Whether a rule holds at any time from one moment to another of the same day.
static func holds_between(r: Dictionary, t0: float, t1: float) -> bool:
	return holds(r, t0) or r.has("from") and holds(r, floorf(t0 / 1440.0) * 1440.0 + float(r.from)) and float(r.from) < fposmod(t0, 1440.0) + t1 - t0 and float(r.from) >= fposmod(t0, 1440.0)


static func here(c: Dictionary, t: float) -> bool:
	return t >= c.from and t < c.to


# ---------------------------------------------------------------- the verdict

## Everything a car does wrong at a moment, the gravest first. `hidden` are the posts whose signs nobody can read, and
## `swept` is false while street sweeping is called off: a car is in nobody's way then.
func wrongs(c: Dictionary, t: float, hidden: Array = [], swept := true) -> Array:
	var k := Vector2i(int(c.e), int(c.dir))
	if not curbs.has(k):
		return []
	if c.get("out", false):
		return ["double"]
	var b: Dictionary = curbs[k]
	var half: float = float(Vehicles.LENGTH.get(c.kind, 4.7)) / 2.0
	var out := []
	if b.hydrants.any(func(h: float) -> bool: return absf(h - c.s) < HYDRANT + half - 0.25):
		out.append("hydrant")
	if b.walks.any(func(q: Array) -> bool: return c.s + half > q[0] + 0.3 and c.s - half < q[1] - 0.3):
		out.append("crosswalk")
	if b.drives.any(func(q: Array) -> bool: return c.s + half > q[0] + 0.5 and c.s - half < q[1] - 0.5):
		out.append("driveway")
	if not "hydrant" in out and not "crosswalk" in out and b.yellow.any(func(q: Array) -> bool: return c.s > q[0] + 0.3 and c.s < q[1] - 0.3 and not b.hydrants.any(func(h: float) -> bool: return h > q[0] and h < q[1])):
		out.append("corner")
	for z: Dictionary in zones(k, c.s):
		var post := sign_for(k, z, c.s)
		for i: float in z.regs:
			var r: Dictionary = regs[int(i)]
			if not holds(r, t) or post in hidden and r.kind != "meter" or r.kind in out:
				continue
			match r.kind:
				"load": if not c.get("load", false): out.append("load")
				"access": if c.get("card", "") != "ok": out.append("access")
				"clean": if swept: out.append("clean")
				"meter": if t > float(c.get("paid", 0.0)): out.append("meter")
				"limit": if t - float(c.from) > r.limit: out.append("limit")
				_: out.append(r.kind)
	if int(c.get("face", 1)) < 0:
		out.append("wrong_way")
	out.sort_custom(func(p: String, q: String) -> bool: return WRONGS.keys().find(p) < WRONGS.keys().find(q))
	return out


## The time limit where a car stands, in minutes. 0 without one.
func limit_at(c: Dictionary, t: float) -> float:
	for z: Dictionary in zones(Vector2i(int(c.e), int(c.dir)), c.s):
		for i: float in z.regs:
			if regs[int(i)].kind == "limit" and holds(regs[int(i)], t):
				return regs[int(i)].limit
	return 0.0
