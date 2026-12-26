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
const PIECE := 60.0                 # and drawn in pieces about this long
const CAR := 2.4                    # half the length of a parked car, with a little over
const WIDE := 5.4                   # half a truck and all its room, from the middle of a parked car: it swings out over so many metres
const ROUND := 9.0
const BASE := 1.60                  # the middle of the truck from the curb, when its broom is in the gutter
const OUT := 4.15                   # and when it goes round a parked car

## kind: {m3 in a metre of gutter, how much of a full strip lies from the gutter out, how high it is heaped, whether it is a
## posted sweeping day, its colour, what lies on it: [colour, how many of ten, length, width]}
const KINDS := {
	"street": {"m3": 0.0048, "across": [0.95, 0.62, 0.34, 0.15], "high": 0.02, "posted": true, "color": "584f41", "bits": [["6a5232", 4, 0.07, 0.05], ["d8d5cb", 2, 0.12, 0.08], ["9a2f22", 1, 0.07, 0.07], ["35506e", 1, 0.10, 0.05], ["3d2f20", 2, 0.16, 0.012]]},
	"leaves": {"m3": 0.0125, "across": [1.0, 0.85, 0.55, 0.25], "high": 0.13, "thick": 20.0, "posted": true, "color": "4b3a24", "bits": [["b0641c", 3, 0.10, 0.08], ["8a3b16", 2, 0.09, 0.08], ["c08c2a", 2, 0.10, 0.08], ["6d4a22", 3, 0.10, 0.07]]},
	"sand": {"m3": 0.0140, "across": [1.0, 0.95, 0.75, 0.45], "high": 0.05, "thick": 7.0, "posted": false, "color": "6e5f49", "bits": [["7d7467", 5, 0.05, 0.05], ["5d564c", 3, 0.07, 0.06], ["4a3a26", 2, 0.14, 0.012]]},
	"mud": {"m3": 0.0160, "across": [1.0, 0.95, 0.80, 0.48], "high": 0.05, "thick": 10.0, "posted": false, "color": "3f3222", "bits": [["2f2417", 4, 0.16, 0.014], ["5a4226", 3, 0.09, 0.07], ["d8d5cb", 1, 0.11, 0.08], ["6a5232", 2, 0.09, 0.06]]},
}

class Curb:
	var e := -1
	var side := 0                   # 0 for the right of the way the street is drawn, 1 for the left
	var kind := "street"
	var s0 := 0.0
	var s1 := 0.0
	var part := Vector2.ZERO        # from where to where, when it isn't the whole street
	var run := Vector2.ZERO         # how far the street goes on before and after that
	var n := 1
	var cells := PackedByteArray()  # dirt and wet, for each strip of each cell
	var at := PackedFloat32Array()  # how far the curb is from the middle of the street, by cell
	var free := PackedByteArray()   # 1 where a parked car is in the way: nobody expects that swept
	var stays := PackedFloat32Array()      # where cars are still parked, along the street
	var work := PackedInt32Array()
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
	var t := index.street(e)
	var c := Curb.new()
	c.e = e
	c.side = side
	c.kind = kind
	c.s0 = t.s0
	c.s1 = t.s1
	if part.y > part.x:
		c.part = part
		c.s0 = clampf(part.x, t.s0, t.s1 - 4.0)
		c.s1 = clampf(part.y, c.s0 + 4.0, t.s1)
		c.run = Vector2(c.s0 - t.s0, t.s1 - c.s1)
	c.n = maxi(1, roundi((c.s1 - c.s0) / LONG))
	c.stays = stays
	c.cells.resize(c.n * M * 2)
	c.at.resize(c.n)
	c.free.resize(c.n)
	c.work.resize(ceili(float(c.n) / BLOCK))
	var half := SnowField.half(net.edges[e].cls)
	for i in c.n:
		c.at[i] = half + t.shift[side][t.cell(c.mid(i))]
		c.free[i] = 1 if off(c, c.mid(i)) > BASE + 0.25 else 0
		for k in M:
			c.cells[(i * M + k) * 2] = fresh(c, i, k)
	curbs[Vector2i(e, side)] = c
	return c


## How far from the curb the middle of the truck goes at a place along it.
static func off(c: Curb, s: float) -> float:
	var most := 0.0
	for q: float in c.stays:
		most = maxf(most, 1.0 - smoothstep(CAR + 1.0, CAR + 1.0 + ROUND, absf(s - q)))
	return lerpf(BASE, OUT, most)


## A place beside the curb: `s` along the street the way it is drawn, `x` from the curb.
func place(c: Curb, s: float, x: float) -> Vector2:
	var q: Array = TrashRoute.on(net.edges[c.e], s)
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
	var d: Dictionary = net.edges[e]
	if absf(p.x - float(d.pts[0])) + absf(p.y - float(d.pts[1])) > float(d.len) * 1.5 + 30.0:
		return []
	var q := TrashRoute.beside(d, p)
	var c: Curb = curbs.get(Vector2i(e, 0 if q[1] >= 0.0 else 1))
	if c == null or q[0] < c.s0 - 0.5 or q[0] > c.s1 + 0.5 or absf(q[1]) > c.at[c.cell(q[0])] + 1.5:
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
