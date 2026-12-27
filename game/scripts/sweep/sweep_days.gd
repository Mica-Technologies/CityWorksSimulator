class_name SweepDays
extends RefCounted
## Which curb is swept when, and whether anybody sweeps in this weather. It needs no job and no sweeper in the city. Parking
## enforcement asks here, and so does the sweeping crew itself. A side of a street is Vector2i(street, side), as in DirtField:
## side 0 is on the right of the way the street is drawn, which is `dir` 0 in the map's parking.json. The signs come from that
## file. A city without one has a day for every street, which follows from its name and so is the same in everybody's game.

const CLASSES := ["side", "core"]        # where cars are parked along the curb
const MORE := ["side", "core", "collector", "minor", "local"]      # for a town with hardly any of those
const FROM := 7.0                   # hours of the day, where a map has no signs of its own
const TO := 15.0
const DAMP := 0.35                  # as wet as this, the street lays its own dust
const LATELY := 20000               # milliseconds: a curb that was swept so lately is the one a sweeper is at

static var _signs := {}             # Vector2i(street, side) -> [day, from, to, from where, to where along the street]
static var _of := ""                # the map those are from
static var _list := {}              # what `left` found the last time, and for which hour of which day


# ---------------------------------------------------------------- the weather

## Why nobody sweeps right now: "rain", "storm" or "snow". "" when sweeping goes on. A drizzle does not stop it.
static func off(g: Game) -> String:
	var sky: SkyDome = g.main.sky
	if g.winter.on and (sky.snowing > 0.0 or g.winter.sleet > 0.0 or g.winter.whole > 0.05):
		return "snow"
	return "storm" if sky.weather == SkyDome.STORM else ("rain" if sky.weather == SkyDome.RAIN else "")


## Whether streets are swept at all just now. Nobody is ticketed for being in the way of a sweeper that isn't coming.
static func sweeping(g: Game) -> bool:
	return off(g) == ""


## The same, for people to read.
static func why(g: Game) -> String:
	return {"rain": "It's raining, so there's no route right now. The brooms would only smear the wet dirt around. There's other work until it lets up.",
		"storm": "It's pouring, so there's no route right now. The gutters are running full, and the storm drains come first.",
		"snow": "There's snow on the ground, so there's no route today. The plows have the streets, and the sweeper stays in the yard."}.get(off(g), "")


## Wet enough by itself that a sweeper raises no dust.
static func damp(g: Game) -> bool:
	return g.main.sky.weather >= SkyDome.RAIN or g.main.sky.drizzling() or g.main.sky.wetness > DAMP


# ---------------------------------------------------------------- the signs

## Every side with a sign that says when it is swept. Read once for a map.
static func signs(g: Game) -> Dictionary:
	if _of != g.main.map.id:
		_of = g.main.map.id
		_list = {}
		var path := str(g.main.map.dir).path_join("parking.json")
		_signs = from_map(JSON.parse_string(FileAccess.get_file_as_string(path))) if FileAccess.file_exists(path) else {}
		if _signs.is_empty():
			_signs = by_name(g.main.world.net)
	return _signs


## What a map's parking.json says about cleaning. Its days count from Monday and its times are minutes of the day.
static func from_map(d: Variant) -> Dictionary:
	var out := {}
	if not d is Dictionary:
		return out
	for b: Dictionary in d.get("blocks", []):
		for z: Dictionary in b.zones:
			for r in z.regs:
				var q: Dictionary = d.regs[int(r)]
				if q.kind != "clean":
					continue
				var k := Vector2i(int(b.e), int(b.dir))
				var was: Array = out.get(k, [0, 0.0, 0.0, INF, -INF])
				out[k] = [int(q.days[0]), float(q.from) / 60.0, float(q.to) / 60.0, minf(was[3], minf(z.s[0], z.s[1])), maxf(was[4], maxf(z.s[0], z.s[1]))]
	return out


## The same for a map without parking signs: the whole of a street on one day.
static func by_name(net: Dictionary, classes := CLASSES) -> Dictionary:
	var out := {}
	for e: int in net.edges.size():
		var d: Dictionary = net.edges[e]
		if d.cls in classes and int(d.n) == 1 and d.d != "rural" and d.name != "" and not SweepRoute._posts(d):
			for side in 2:
				out[Vector2i(e, side)] = [hash(str(d.name)) % 5, FROM, TO, 0.0, float(d.len)]
	return by_name(net, MORE) if out.size() < 60 and classes != MORE else out


## What the sign on a side of a street says: {day: 0 for Monday, name: "Tuesday", from: 8.0, to: 10.0 (hours of the day),
## s0, s1: from where to where along the street}. {} without one.
static func on_sign(g: Game, e: int, side: int) -> Dictionary:
	var q: Array = signs(g).get(Vector2i(e, side), [])
	return {} if q.is_empty() else {"day": q[0], "name": Career.DAYS[q[0]], "from": q[1], "to": q[2], "s0": q[3], "s1": q[4]}


## Whether it is the hour on the sign of a side, on its day. Nothing about the weather.
static func in_hours(g: Game, e: int, side: int) -> bool:
	var q: Array = signs(g).get(Vector2i(e, side), [])
	return not q.is_empty() and q[0] == _day(g) and _hour(g) >= q[1] and _hour(g) < q[2]


# ---------------------------------------------------------------- today

## Whether a side of a street is to be swept today: by its sign, or because a sweeper has it on its sheet. Never while
## sweeping is called off.
static func due(g: Game, e: int, side: int) -> bool:
	if not sweeping(g):
		return false
	var c: DirtField.Curb = _curbs(g).get(Vector2i(e, side))
	return c != null and DirtField.KINDS[c.kind].posted or signs(g).has(Vector2i(e, side)) and signs(g)[Vector2i(e, side)][0] == _day(g)


## Every side whose sign says today, whatever the hour. [] while sweeping is called off.
static func today(g: Game) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if sweeping(g):
		out.assign(signs(g).keys().filter(func(k: Vector2i) -> bool: return _signs[k][0] == _day(g)))
	return out


## Those of today whose hours are not over yet, also while sweeping is called off. Kept until the hour changes.
static func left(g: Game) -> Array:
	var l := signs(g)
	var key := [_day(g), int(_hour(g))]
	if _list.get("key") != key:
		_list = {"key": key, "sides": l.keys().filter(func(k: Vector2i) -> bool: return l[k][0] == key[0] and l[k][2] > key[1] + 0.5)}
	return _list.sides


## The sides that the sweepers in this city have on their sheets, of any player.
static func on_route(g: Game) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: Vector2i in _curbs(g):
		if DirtField.KINDS[_curbs(g)[k].kind].posted:
			out.append(k)
	return out


## Where a broom is at work right now: [{e, side, s: how far along the street, mine: whether it is this player's}].
static func now(g: Game) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k: Vector2i in _curbs(g):
		var c: DirtField.Curb = _curbs(g)[k]
		if c.when > 0 and Time.get_ticks_msec() - c.when < LATELY:
			out.append({"e": k.x, "side": k.y, "s": c.mid(c.last), "mine": c.mine})
	return out


## The curb a parked car stands at: {e, side, s: how far along the street}. {} where there is none.
static func curb_at(g: Game, at: Vector3) -> Dictionary:
	var f := g.sweep.work.open()
	var q := f.index.find(Vector2(at.x, at.z))
	if q.is_empty() or q[0].e < 0:
		return {}
	var t: SnowField.Street = q[0]
	var b := TrashRoute.beside(f.net.edges[t.e], Vector2(at.x, at.z))
	var side := 0 if b[1] >= 0.0 else 1
	var curb: float = DirtField.curb_of(f.index, t.e, side, b[0])
	return {"e": t.e, "side": side, "s": b[0]} if absf(b[1]) > curb - 2.6 and absf(b[1]) < curb + 0.3 and b[0] > t.s0 and b[0] < t.s1 else {}


## Whether a car parked at a place is there against the cleaning sign: on its day, in its hours, between its posts, and not
## while sweeping is called off. This is what a ticket is for.
static func blocks(g: Game, at: Vector3) -> bool:
	if not sweeping(g):
		return false
	var c := curb_at(g, at)
	if c.is_empty() or not in_hours(g, c.e, c.side):
		return false
	var q := on_sign(g, c.e, c.side)
	return c.s > q.s0 and c.s < q.s1


## Whether it is in the way of a sweeper that has this curb on its sheet and has not been past it yet, whatever the sign says.
static func in_the_way(g: Game, at: Vector3) -> bool:
	var k := curb_at(g, at)
	var c: DirtField.Curb = _curbs(g).get(Vector2i(k.e, k.side)) if not k.is_empty() else null
	return c != null and k.s > c.s0 and k.s < c.s1 and c.work[mini(c.cell(k.s) / DirtField.BLOCK, c.work.size() - 1)] == 0


## Where along a curb cars stay on sweeping day, though the sign says otherwise: metres along the street. The same ones for
## everybody, and the ones a sweeper has to go around.
static func stayers(g: Game, e: int, side: int) -> PackedFloat32Array:
	g.sweep.work.open()
	return g.sweep.work.stayed(e, side)


## The same for a curb that a sweeper has on its sheet: those are the cars its route goes around. null for any other curb.
static func left_on_route(g: Game, k: Vector2i) -> Variant:
	var c: DirtField.Curb = _curbs(g).get(k)
	return c.stays if c != null and DirtField.KINDS[c.kind].posted else null


static func _curbs(g: Game) -> Dictionary:
	return g.sweep.work.field.curbs if g.sweep.work.field else {}


static func _day(g: Game) -> int:
	return g.desk.day() % 7


static func _hour(g: Game) -> float:
	return g.signals.clock / 3600.0
