class_name DirtField
extends RefCounted
## What lies in the street along the curb, as numbers: leaves, sand, litter, gravel and mud. Only the streets of a job have
## any. Each side of such a street is a `Curb`: cells two metres long, and across it four strips from the gutter out. A cell
## is one byte, 0 to 255, and beside it one for how wet a sweeper has left the road. The shader reads the same bytes.
##
## Which street is where comes from SnowField, which knows the lanes and how they swing out at a junction.

const LONG := 2.0
const M := 4
const EDGES := [0.0, 0.45, 1.0, 1.8, 2.8]     # metres from the curb
const BLOCK := 16                   # cells that are told to the others, and brought up to date, in one go
## How far the curb is from the line of a rider, by what there is for bicycles. A path beside the street is not one of them.
const LANES := {"lane": 0.7, "buffered": 0.8, "protected": 0.9}
const PIECE := 60.0                 # and drawn in pieces about this long
const CAR := 2.4                    # half the length of a parked car, with a little over
const WIDE := 5.4                   # half a truck and all its room, from the middle of a parked car: it swings out over so many metres
const ROUND := 9.0
const BASE := 1.60                  # the middle of the truck from the curb, when its broom is in the gutter
const NARROW := 0.95                 # the same for the small sweeper
const TURNS := {"core": 1.5, "minor": 1.6, "collector": 1.6, "industrial": 1.6, "ramp": 1.6}      # how far the lanes swing out for a turn lane
const BIKES := {"lane": [1.6, 1.6], "buffered": [2.3, 2.3], "protected": [4.9, 2.7]}      # the strip with a lane for bicycles, and at a turn lane
const STRIP := 0.6                 # what is left beside them there
const ROW := 1.65                   # how much of a plaza it takes at a time: its brooms go a little past that
const OUT := 4.15                   # and when it goes round a parked car

## kind: {m3 in a metre of gutter, how much of a full strip lies from the gutter out, how high it is heaped, whether it is a
## posted sweeping day, whether it is for the small sweeper, whether there is no traffic to go with, its colour, what lies on it: [colour, how many of ten, length, width]}
const KINDS := {
	"street": {"m3": 0.0048, "across": [0.95, 0.62, 0.34, 0.15], "high": 0.02, "posted": true, "color": "584f41", "bits": [["6a5232", 4, 0.07, 0.05], ["d8d5cb", 2, 0.12, 0.08], ["9a2f22", 1, 0.07, 0.07], ["35506e", 1, 0.10, 0.05], ["3d2f20", 2, 0.16, 0.012]]},
	"leaves": {"m3": 0.0125, "across": [1.0, 0.85, 0.55, 0.25], "high": 0.13, "thick": 20.0, "posted": true, "color": "4b3a24", "bits": [["b0641c", 3, 0.10, 0.08], ["8a3b16", 2, 0.09, 0.08], ["c08c2a", 2, 0.10, 0.08], ["6d4a22", 3, 0.10, 0.07]]},
	"sand": {"m3": 0.0140, "across": [1.0, 0.95, 0.75, 0.45], "high": 0.05, "thick": 7.0, "posted": false, "color": "6e5f49", "bits": [["7d7467", 5, 0.05, 0.05], ["5d564c", 3, 0.07, 0.06], ["4a3a26", 2, 0.14, 0.012]]},
	"grit": {"m3": 0.0016, "across": [1.0, 0.92, 0.70, 0.0], "high": 0.03, "thick": 9.0, "posted": false, "small": true, "color": "5f574a", "bits": [["7d7467", 4, 0.05, 0.05], ["6a5232", 2, 0.09, 0.06], ["4f7a4a", 1, 0.05, 0.04], ["a9b8b4", 2, 0.05, 0.04], ["3d2f20", 1, 0.15, 0.012]]},
	"alley": {"m3": 0.0035, "across": [1.0, 0.85, 0.60, 0.0], "high": 0.05, "thick": 9.0, "posted": false, "small": true, "open": true, "color": "4f463a", "bits": [["a48a5e", 3, 0.16, 0.11], ["d8d5cb", 2, 0.12, 0.08], ["6a5232", 2, 0.09, 0.06], ["35506e", 1, 0.10, 0.05], ["3d2f20", 2, 0.16, 0.012]]},
	"party": {"m3": 0.0018, "across": [0.9, 0.9, 0.9, 0.0], "high": 0.03, "thick": 9.0, "posted": false, "small": true, "open": true, "color": "6b655a", "bits": [["e4e0d4", 4, 0.11, 0.09], ["b8342c", 1, 0.06, 0.05], ["d9a51e", 1, 0.06, 0.05], ["2f6ea5", 1, 0.06, 0.05], ["6a5232", 3, 0.09, 0.06]]},
	"mud": {"m3": 0.0160, "across": [1.0, 0.95, 0.80, 0.48], "high": 0.05, "thick": 10.0, "posted": false, "color": "3f3222", "bits": [["2f2417", 4, 0.16, 0.014], ["5a4226", 3, 0.09, 0.07], ["d8d5cb", 1, 0.11, 0.08], ["6a5232", 2, 0.09, 0.06]]},
}

class Curb:
	var e := -1
	var side := 0                   # 0 for the right of the way the street is drawn, 1 for the left
	var kind := "street"
	var s0 := 0.0
	var s1 := 0.0
	var base := BASE                # how far from the curb the truck goes that sweeps it
	var part := Vector2.ZERO        # from where to where, when it isn't the whole street
	var run := Vector2.ZERO         # how far the street goes on before and after that
	var n := 1
	var cells := PackedByteArray()  # dirt and wet, for each strip of each cell
	var at := PackedFloat32Array()  # how far the curb is from the middle of the street, by cell
	var free := PackedByteArray()   # 1 where a parked car is in the way: nobody expects that swept
	var stays := PackedFloat32Array()      # where cars are still parked, along the street
	var work := PackedInt32Array()
	var last := 0                   # the cell that was swept last, and when, in milliseconds
	var when := 0
	var mine := true                # of the job in hand, and not of somebody else's
	var damp := false
	var dirty := true
	var tex: ImageTexture
	var looks: Array[ShaderMaterial] = []

	func cell(s: float) -> int:
		return clampi(int((s - s0) / maxf(s1 - s0, 0.01) * n), 0, n - 1)

	func mid(i: int) -> float:
		return lerpf(s0, s1, (i + 0.5) / n)

	func long() -> float:
		return (s1 - s0) / n

	func touch(i: int) -> void:
		dirty = true
		work[i / BLOCK] += 1

	func key(b: int) -> Vector2i:
		return Vector2i(e * 2 + side, b)

var net: Dictionary
var index: SnowField
var curbs := {}                     # Vector2i(edge, side) -> Curb
var _rows := {}                     # the rows of plazas somebody has asked for
var _last := Vector2i(-1, 0)        # where the truck was found the last time


func _init(streets: SnowField) -> void:
	index = streets
	net = streets.net


static func _dice(c: Curb, i: int, k: int) -> float:
	return float(hash(Vector4i(c.e, c.side, i, k)) & 0xffff) / 65535.0


## How much lay in a cell before anybody came: 0 to 255. Everybody's game works out the same.
static func fresh(c: Curb, i: int, k: int) -> int:
	# In drifts some ten metres long, and rough within them.
	var u := i / 5.0
	var a := _dice(c, int(u), 9)
	var b := _dice(c, int(u) + 1, 9)
	var drift := lerpf(a, b, smoothstep(0.0, 1.0, u - floorf(u)))
	# What the water left thins out toward both ends of it.
	var ends := 1.0 if c.part == Vector2.ZERO else smoothstep(0.0, 4.0, minf(i, c.n - 1 - i) + _dice(c, i, k) * 1.5)
	return int(255.0 * ends * clampf(float(KINDS[c.kind].across[k]) * (0.55 + 0.45 * drift + 0.22 * (_dice(c, i, k) - 0.5)), 0.0, 1.0))


## Cubic metres in a full cell of one strip.
static func room(c: Curb, k: int) -> float:
	var all: Array = KINDS[c.kind].across
	return float(KINDS[c.kind].m3) * c.long() * (float(EDGES[k + 1]) - float(EDGES[k])) / _sum(all)


static func _sum(across: Array) -> float:
	var s := 0.0
	for k in M:
		s += float(across[k]) * (float(EDGES[k + 1]) - float(EDGES[k])) * 0.775
	return s


## Lays dirt along one side of a street, or only a part of it. `stays`: where cars are left, along it.
func lay(e: int, side: int, kind: String, stays := PackedFloat32Array(), part := Vector2.ZERO) -> Curb:
	var t := index.street(e) if e < net.edges.size() else null
	var d := edge(e)
	var c := Curb.new()
	c.e = e
	c.side = side
	c.kind = kind
	c.base = NARROW if KINDS[kind].get("small", false) else BASE
	c.s0 = t.s0 if t else 0.0
	c.s1 = t.s1 if t else float(d.len)
	var ride := _riders(e, side)
	if KINDS[kind].get("small", false) and not ride.is_empty():
		# Only as far as the lane is painted.
		c.s0 = maxf(c.s0, ride[0].x)
		c.s1 = minf(c.s1, ride[-1].x)
	if part.y > part.x:
		c.part = part
		c.run = Vector2(-c.s0, c.s1)
		c.s0 = clampf(part.x, c.s0, c.s1 - 4.0)
		c.s1 = clampf(part.y, c.s0 + 4.0, c.s1)
		c.run += Vector2(c.s0, -c.s1)
	c.n = maxi(1, roundi((c.s1 - c.s0) / LONG))
	c.stays = stays
	c.cells.resize(c.n * M * 2)
	c.at.resize(c.n)
	c.free.resize(c.n)
	c.work.resize(ceili(float(c.n) / BLOCK))
	for i in c.n:
		c.at[i] = curb_of(index, e, side, c.mid(i)) if t else ROW
		if not ride.is_empty():
			c.at[i] = _between(ride, c.mid(i))
		c.free[i] = 1 if off(c, c.mid(i)) > c.base + 0.25 else 0
		for k in M:
			c.cells[(i * M + k) * 2] = fresh(c, i, k)
	curbs[Vector2i(e, side)] = c
	return c


## How far the curb is from the middle of a street. Where the lanes swing out for a turn lane, parking and shoulder end, and
## most of the room for it comes from there: the curb hardly moves, and on a street with parking it even comes in.
static func curb_of(field: SnowField, e: int, side: int, s: float) -> float:
	var d: Dictionary = field.net.edges[e]
	var t := field.street(e)
	var strip: float = SnowField.SECTION.get(d.cls, SnowField.SECTION.local)[3]
	var out: float = t.shift[side][t.cell(s)]
	var x := SnowField.half(d.cls) + out
	var bike: String = d.bike.k if d.get("bike") else ""
	if bike == "path":
		return x - strip + STRIP
	if BIKES.has(bike):
		x += float(BIKES[bike][0]) - strip
		strip = BIKES[bike][0]
	elif not TURNS.has(d.cls):
		return x
	var parks: bool = d.cls == "core" and not BIKES.has(bike)
	var part := clampf(out / float(TURNS.get(d.cls, 1.6)), 0.0, 1.0)
	if parks and part < 0.01:
		# Without a turn lane the parking still ends before a signal.
		for end in 2:
			var n: Dictionary = field.net.nodes[int(d.a if end == 0 else d.b)]
			if n.ctl == "signal":
				part = maxf(part, 1.0 - clampf(((s - t.s0 if end == 0 else t.s1 - s) - 14.0) / 5.0, 0.0, 1.0))
	return x - maxf(0.0, strip - (0.5 if parks else (float(BIKES[bike][1]) if BIKES.has(bike) else STRIP))) * part


## A street of the city by its number, or one row of a plaza: those are counted on from where the streets end, 64 to a place.
func edge(e: int) -> Dictionary:
	if e < net.edges.size():
		return net.edges[e]
	if not _rows.has(e):
		var n: int = e - net.edges.size()
		for q: Dictionary in rows(net, n / 64):
			_rows[q.id] = q
	return _rows.get(e, {})


## The rows of the plaza of a place: each is a line down the middle of two strips, so that it has a right and a left side as
## a street has. Empty where there is none. A map says where its plaza is ("plaza": [x, z, x, z] from the corner of the
## place); without that it is a large paved court of the building's own plan.
static func rows(n: Dictionary, i: int) -> Array:
	var out := []
	var l: Array = n.get("premises", [])
	if i < 0 or i >= l.size():
		return out
	var d: Dictionary = l[i]
	var r := court(d)
	if r.size == Vector2.ZERO:
		return out
	var o := Vector2(d.origin[0], d.origin[2])
	var flat := r.size.x >= r.size.y
	var deep := minf(r.size.x, r.size.y)
	var many := mini(int((deep + 0.01) / (ROW * 2.0)), 64)
	for k in many:
		var x := (deep - many * ROW * 2.0) / 2.0 + (k + 0.5) * ROW * 2.0
		var a := o + r.position + (Vector2(0.4, x) if flat else Vector2(x, 0.4))
		var b := o + r.position + (Vector2(r.size.x - 0.4, x) if flat else Vector2(x, r.size.y - 0.4))
		out.append({"id": n.edges.size() + i * 64 + k, "a": -1, "b": -1, "cls": "plaza", "name": d.name, "n": 1, "mph": 5, "vol": 0, "d": "", "len": a.distance_to(b), "y": float(d.origin[1]), "pts": [a.x, a.y, b.x, b.y]})
	return out


static var _courts := {}             # plan -> the court in it

static func court(d: Dictionary) -> Rect2:
	if d.has("plaza"):
		return Rect2(d.plaza[0], d.plaza[1], d.plaza[2] - d.plaza[0], d.plaza[3] - d.plaza[1])
	var plan: String = d.get("plan", "")
	if not _courts.has(plan):
		var best := Rect2()
		var file := "res://data/life/sites/%s.json" % plan
		var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(file)) if FileAccess.file_exists(file) else null
		# A court of one of the city's own yards is where the trucks stand.
		if m is Dictionary and not m.has("base"):
			for q: Dictionary in m.get("paving", []):
				var r := Rect2(q.rect[0], q.rect[1], q.rect[2] - q.rect[0], q.rect[3] - q.rect[1])
				if q.surface == "concrete" and minf(r.size.x, r.size.y) >= 7.0 and maxf(r.size.x, r.size.y) >= 30.0 and r.get_area() > best.get_area():
					best = r
			best = _clear(best, m.get("props", []))
		_courts[plan] = best
	return _courts[plan]


## The widest strip of a court, all along it, where nothing stands: no flagpole, bench or bicycle rack.
static func _clear(r: Rect2, props: Array) -> Rect2:
	var flat := r.size.x >= r.size.y
	var in_way := []
	for p: Dictionary in props:
		var b: Array = p.get("box", [])
		if b.size() == 6 and p.get("collide", true) and float(b[1]) < 2.2 and r.intersects(Rect2(b[0], b[2], float(b[3]) - float(b[0]), float(b[5]) - float(b[2]))):
			in_way.append(Vector2(b[2], b[5]) if flat else Vector2(b[0], b[3]))
	var end := r.end.y if flat else r.end.x
	var from := r.position.y if flat else r.position.x
	in_way.append(Vector2(end, end))
	in_way.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var best := Vector2.ZERO
	for q: Vector2 in in_way:
		if q.x - from > best.y - best.x:
			best = Vector2(from, q.x)
		from = maxf(from, q.y)
	if best.y - best.x < ROW * 2.0:
		return Rect2()
	return Rect2(r.position.x, best.x, r.size.x, best.y - best.x) if flat else Rect2(best.x, r.position.y, best.y - best.x, r.size.y)


## Where the curb is along a street with a lane for bicycles, from the line that riders keep to: [along, how far from the
## middle], or nothing. Such a street is wider than others of its class.
func _riders(e: int, side: int) -> Array:
	if e >= net.edges.size():
		return []
	var d: Dictionary = net.edges[e]
	var out := []
	if d.get("bike") and LANES.has(d.bike.k):
		for p in Streets.bike(net, e, side):
			var q := TrashRoute.beside(d, Vector2(p.x, p.z))
			out.append(Vector2(q[0], absf(q[1]) + float(LANES[d.bike.k])))
		out.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	return out


static func _between(l: Array, s: float) -> float:
	for i in range(1, l.size()):
		if s < l[i].x:
			return lerpf(l[i - 1].y, l[i].y, clampf((s - l[i - 1].x) / maxf(l[i].x - l[i - 1].x, 0.01), 0.0, 1.0))
	return l[-1].y


## How high the road is, so far along a side the way its traffic goes, from 0 to 1.
func height(e: int, side: int, u: float) -> float:
	if e >= net.edges.size():
		return edge(e).y
	var p := Streets.lane(net, index.lane_of(e, side, 0))
	var x := clampf(u, 0.0, 1.0) * (p.size() - 1)
	return lerpf(p[int(x)].y, p[mini(int(x) + 1, p.size() - 1)].y, x - floorf(x))


## What people call it: an alley has no name of its own.
func called(e: int) -> String:
	var d := edge(e)
	if d.name != "" or d.a < 0:
		return d.name
	for node: int in [int(d.a), int(d.b)]:
		for l: Dictionary in net.nodes[node].legs:
			if net.edges[int(l.e)].name != "":
				return "the alley off " + str(net.edges[int(l.e)].name)
	return "an alley"


## How far from the curb the middle of the truck goes at a place along it.
static func off(c: Curb, s: float) -> float:
	var most := 0.0
	for q: float in c.stays:
		most = maxf(most, 1.0 - smoothstep(CAR + 1.0, CAR + 1.0 + ROUND, absf(s - q)))
	return lerpf(c.base, OUT, most)


## A place beside the curb: `s` along the street the way it is drawn, `x` from the curb.
func place(c: Curb, s: float, x: float) -> Vector2:
	var q: Array = TrashRoute.on(edge(c.e), s)
	var d: Vector2 = q[1]
	var u := clampf((s - c.s0) / maxf(c.s1 - c.s0, 0.01) * c.n - 0.5, 0.0, c.n - 1.0)
	var at := lerpf(c.at[int(u)], c.at[mini(int(u) + 1, c.n - 1)], u - floorf(u))
	return q[0] + Vector2(-d.y, d.x) * (at - x) * (1.0 if c.side == 0 else -1.0)


## The curb beside a place in the street: [Curb, along, how far from it]. Empty where no job has any dirt.
func find(p: Vector2) -> Array:
	if _last.x >= 0:
		var q := _beside(_last.x, p)
		if not q.is_empty():
			return q
		_last.x = -1
	for k: Vector2i in curbs:
		var q := _beside(k.x, p)
		if not q.is_empty():
			_last = k
			return q
	return []


func _beside(e: int, p: Vector2) -> Array:
	var d := edge(e)
	if absf(p.x - float(d.pts[0])) + absf(p.y - float(d.pts[1])) > float(d.len) * 1.5 + 30.0:
		return []
	var q := TrashRoute.beside(d, p)
	var c: Curb = curbs.get(Vector2i(e, 0 if q[1] >= 0.0 else 1))
	if c == null or q[0] < c.s0 - 0.5 or q[0] > c.s1 + 0.5 or absf(q[1]) > c.at[c.cell(q[0])] + (1.5 if d.a >= 0 else 0.05):
		return []
	return [c, q[0], c.at[c.cell(q[0])] - absf(q[1])]


## A sweeper goes over one cell. `x0` to `x1` is what its broom and its head cover, from the curb; `gutter` and `rest` are
## how well each picks up, 0 to 1. Gives back the cubic metres that went into the hopper.
func sweep(c: Curb, i: int, x0: float, x1: float, gutter: float, rest: float, spray: bool, most := 1e9) -> float:
	var got := 0.0
	for k in M:
		var a := float(EDGES[k])
		var b := float(EDGES[k + 1])
		var share := clampf((minf(b, x1) - maxf(a, x0)) / (b - a), 0.0, 1.0)
		if share <= 0.0:
			continue
		var o := (i * M + k) * 2
		var was := c.cells[o]
		var left := int(was * (1.0 - share * (gutter if k == 0 else rest)))
		var m3 := (was - left) / 255.0 * room(c, k)
		if got + m3 > most:
			break
		got += m3
		c.cells[o] = left
		if spray:
			c.cells[o + 1] = maxi(c.cells[o + 1], int(255.0 * share))
			c.damp = true
	c.touch(i)
	c.last = i
	c.when = Time.get_ticks_msec()
	return got


## The road dries. True while some of it is still wet.
func dry(c: Curb, by: int) -> void:
	if not c.damp:
		return
	c.damp = false
	for o in range(1, c.cells.size(), 2):
		if c.cells[o] > 0:
			c.cells[o] = maxi(0, c.cells[o] - by)
			c.damp = c.damp or c.cells[o] > 0
	c.dirty = true


## How much of a side is clean, from 0 to 1, by what lay there.
func share(c: Curb) -> float:
	var was := 0.0
	var left := 0.0
	for i in c.n:
		if c.free[i]:
			continue
		for k in M:
			var r := room(c, k)
			was += fresh(c, i, k) * r
			left += c.cells[(i * M + k) * 2] * r
	return 1.0 if was <= 0.0 else clampf(1.0 - left / was, 0.0, 1.0)


## Cubic metres still lying on one side, what is round parked cars left out.
func left_on(c: Curb) -> float:
	var sum := 0.0
	for i in c.n:
		if not c.free[i]:
			for k in M:
				sum += c.cells[(i * M + k) * 2] / 255.0 * room(c, k)
	return sum


# ---------------------------------------------------------------- for the others, and for the save

func block(c: Curb, b: int) -> PackedByteArray:
	return c.cells.slice(b * BLOCK * M * 2, mini(c.n, (b + 1) * BLOCK) * M * 2)


func put_block(c: Curb, b: int, work: int, d: PackedByteArray) -> void:
	var from := b * BLOCK * M * 2
	if b < 0 or b >= c.work.size() or d.size() != mini(c.cells.size(), from + BLOCK * M * 2) - from:
		return
	for i in d.size():
		c.cells[from + i] = d[i]
		if i % 2 and d[i]:
			c.damp = true
	if work != c.work[b]:
		c.last = mini(b * BLOCK, c.n - 1)
		c.when = Time.get_ticks_msec()
	c.work[b] = work
	c.dirty = true


func kept() -> Array:
	return curbs.values().filter(func(c: Curb) -> bool: return c.mine).map(func(c: Curb) -> Array:
		return [c.e, c.side, c.kind, Array(c.stays), Marshalls.raw_to_base64(c.cells.compress(FileAccess.COMPRESSION_ZSTD)), Array(c.work), c.part])


func keep(l: Array) -> void:
	for q: Array in l:
		var c: Curb = curbs.get(Vector2i(int(q[0]), int(q[1])))
		if c == null or c.kind != str(q[2]):
			c = lay(int(q[0]), int(q[1]), str(q[2]), PackedFloat32Array(q[3]), q[6] if q.size() > 6 else Vector2.ZERO)
		var d := Marshalls.base64_to_raw(str(q[4])).decompress(c.cells.size(), FileAccess.COMPRESSION_ZSTD)
		if d.size() == c.cells.size():
			c.cells = d
			c.damp = true
		for b in mini(c.work.size(), q[5].size()):
			c.work[b] = int(q[5][b])
		c.dirty = true
