class_name SnowField
extends RefCounted
## Snow and ice on the streets, as numbers. A street is cut into strips across (lanes, the middle, the shoulders) and
## into cells five metres long. Each cell has its loose snow, packed snow, ice, melt water, salt, brine and grit.
## Only streets near the player, or that somebody has worked on, have cells of their own. All the others are like one of
## a few streets that nobody plows: the more cars a street has, the harder its snow is packed. Those few are also what
## the marking compares with.
##
## Depths are in inches and salt in pounds to a mile of lane, as the trade counts them. A storm goes by PACE times as
## fast as the clock, so that a night of snow fits a shift.

const LONG := 5.0
const GRID := 40.0                  # streets are looked up by squares of this size
const BLOCK := 12                   # cells along a street that are brought up to date in one go
const PIECE := 60.0                 # and drawn in pieces about this long
const PACE := 10.0
const INCH := 0.0254
const BLADE := 3.3                  # metres of road under a straight blade
const WING := 1.5                   # what the wing adds on the right
const CLEAN := 0.35                 # loose snow left that still counts as plowed, inches
const DENSE := 2.4                  # how much tighter snow lies in a bank than where it fell
const BURIED := 0.55                # a bank this high hides a hydrant, metres
## Lanes each way, their width, half the middle lane, the shoulder: as the builder of the map lays them.
const SECTION := {"main": [2, 3.3, 1.65, 2.4], "major": [2, 3.5, 1.8, 0.6], "minor": [1, 3.4, 0.0, 1.5], "collector": [1, 3.3, 0.0, 1.2], "core": [1, 3.3, 0.0, 2.4], "side": [1, 3.1, 0.0, 2.2], "industrial": [1, 3.7, 0.0, 1.0], "local": [1, 3.0, 0.0, 1.2], "ramp": [1, 4.2, 0.0, 2.0], "alley": [1, 2.7, 0.0, 0.3]}
## Pounds of ice that a pound of salt melts, by the degree Fahrenheit.
const MELTS := [[32.0, 60.0], [30.0, 46.0], [25.0, 14.4], [20.0, 8.6], [15.0, 6.3], [10.0, 4.9], [5.0, 4.1], [0.0, 3.7]]
const LB_ICE := 3000.0              # to clear a mile of lane of a full glaze
const LB_PACK := 6500.0             # to break an inch of packed snow loose
const LB_SNOW := 33000.0            # to melt an inch of loose snow: which is why it is plowed first
const FLOWS := [0.0, 15.0, 60.0, 180.0, 400.0, 700.0]     # cars an hour in a lane, of the streets nobody plows

class Street:
	var e := -1                     # the street, or -1
	var node := -1                  # the junction, or -1
	var s0 := 0.0                   # where along the street the cells begin
	var s1 := 0.0
	var n := 1                      # cells along it
	var m := 1                      # strips across it, from the left of the way it is drawn to the right
	var strips: Array = []          # [from, to, what: "lane", "middle" or "edge", side, which lane from the middle]
	var flow := PackedFloat32Array()        # cars an hour in each strip
	var loose := PackedFloat32Array()
	var pack := PackedFloat32Array()
	var ice := PackedFloat32Array()
	var wet := PackedFloat32Array()
	var salt := PackedFloat32Array()
	var brine := PackedFloat32Array()
	var grit := PackedFloat32Array()
	var dose := PackedFloat32Array()        # all the salt it has been given
	var passes := PackedInt32Array()
	var bank: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]    # square metres of snow: left, right
	var shift: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]   # how far the lanes swing out: right, left
	var first := 1.6                # the middle of the first lane, from the middle of the street
	var steep := 0.0                # rise over run
	var look: ShaderMaterial        # how it is drawn, once it is: see SnowSheet
	var tex: ImageTexture
	var bytes: PackedByteArray
	var worked := false             # somebody has plowed or spread here
	var work := PackedInt32Array()         # for each block of cells: how often a truck has done something to it
	var dirty := true
	var upto := PackedFloat64Array()        # for each block of cells: the storm second it has been worked out to
	var wide := 0.0                 # half its width

	func make(cells: int, across: int) -> void:
		n = cells
		m = across
		loose.resize(n * m); pack.resize(n * m); ice.resize(n * m); wet.resize(n * m)
		salt.resize(n * m); brine.resize(n * m); grit.resize(n * m); dose.resize(n * m)
		passes.resize(n * m)
		bank[0].resize(n)
		bank[1].resize(n)
		upto.resize(ceili(float(n) / BLOCK))
		work.resize(upto.size())

	## Somebody has done something to a cell.
	func touch(i: int) -> void:
		worked = true
		dirty = true
		work[mini(i / BLOCK, work.size() - 1)] += 1

	func cell(s: float) -> int:
		return clampi(int((s - s0) / maxf(s1 - s0, 0.01) * n), 0, n - 1)

	func strip(x: float) -> int:
		for k in m:
			if x >= strips[k][0] and x < strips[k][1]:
				return k
		return -1

	## Lanes swing out near a junction, where a turn lane opens between them. This takes a place across the street to
	## where it would be with the lanes straight.
	func straight(i: int, x: float) -> float:
		var d: float = shift[0 if x >= 0.0 else 1][i]
		var a := absf(x)
		return signf(x) * (a * first / (first + d) if a < first + d else a - d)

	## And back again.
	func real(i: int, x: float) -> float:
		var d: float = shift[0 if x >= 0.0 else 1][i]
		var a := absf(x)
		return signf(x) * (a * (first + d) / first if a < first else a + d)

	func high(side: int, i: int) -> float:
		return sqrt(maxf(0.0, bank[side][i]))

var net: Dictionary
var fall := 0.0                     # inches an hour
var glaze := 0.0                    # freezing rain: how much of a full coat of ice an hour
var temp := 27.0                    # of the road, degrees Fahrenheit
var busy := 0.065                   # the share of a day's cars that comes in this hour
var fell := 0.0                     # inches since it began
var hours := 0.0                    # of the storm
var streets := {}                   # edge -> Street
var corners := {}                   # node -> Street
var plain: Street                   # one strip for each of FLOWS
var used := 0.0                     # pounds of salt spread
var lb_brine := 0.0
var _near := {}                     # map square -> edges
var _nodes := {}                    # map square -> junctions
var _pieces := {}                   # map square -> [what is drawn there, its middle]
var _hill := {}                     # edge -> rise over run
var _lane := {}                     # [edge, side, lane from the middle] -> lane of the map
var _queue: Array = []              # [street, block], still to be brought up to date
var _clock := 0.0                   # storm seconds


func _init(n: Dictionary) -> void:
	net = n
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		var seen := {}
		for k in e.pts.size() / 2 - 1:
			var a := Vector2(e.pts[k * 2], e.pts[k * 2 + 1])
			var b := Vector2(e.pts[k * 2 + 2], e.pts[k * 2 + 3])
			var steps := ceili(a.distance_to(b) / (GRID * 0.5))
			for u in steps + 1:
				var key := square(a.lerp(b, float(u) / maxi(1, steps)))
				if not seen.has(key):
					seen[key] = true
					_near.get_or_add(key, []).append(i)
	for i in net.nodes.size():
		_nodes.get_or_add(square(Vector2(net.nodes[i].p[0], net.nodes[i].p[2])), []).append(i)
	for i in net.get("lanes", []).size():
		var l: Dictionary = net.lanes[i]
		if not l.turn:
			_lane[Vector3i(int(l.e), int(l.dir), int(l.b))] = i
			var up: float = net.edges[int(l.e)].get("rise", 0.0) if not l.has("p") else absf(float(l.p[1]) - float(l.p[-2]))
			_hill[int(l.e)] = up / maxf(10.0, float(net.edges[int(l.e)].len))
	plain = Street.new()
	plain.make(1, FLOWS.size())
	for k in FLOWS.size():
		plain.strips.append([k, k + 1, "lane", 0, 0])
		plain.flow.append(FLOWS[k])


static func square(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / GRID), floori(p.y / GRID))


## How many pieces a street is drawn in.
func parts(e: int) -> int:
	return maxi(1, roundi(float(net.edges[e].len) / PIECE))


## What is drawn in a square of the map: [[street, piece] or [-1 - junction, 0], its middle]. Worked out once.
func pieces(k: Vector2i) -> Array:
	if _pieces.has(k):
		return _pieces[k]
	var out := []
	for e: int in _near.get(k, []):
		var n := parts(e)
		for i in n:
			var mid: Vector2 = TrashRoute.on(net.edges[e], float(net.edges[e].len) * (i + 0.5) / n)[0]
			if square(mid) == k:
				out.append([Vector2i(e, i), mid])
	for i: int in _nodes.get(k, []):
		if net.nodes[i].legs.size() > 1:
			out.append([Vector2i(-1 - i, 0), Vector2(net.nodes[i].p[0], net.nodes[i].p[2])])
	_pieces[k] = out
	return out


func hill(e: int) -> float:
	return _hill.get(e, 0.0)


## The lane of the map for a side of a street, counted from the middle. -1 where there is none.
func lane_of(e: int, side: int, k: int) -> int:
	return _lane.get(Vector3i(e, side, k), -1)


static func half(cls: String) -> float:
	var q: Array = SECTION.get(cls, SECTION.local)
	return q[2] + q[0] * q[1] + q[3]


# ---------------------------------------------------------------- streets with cells of their own

func _cut(node: int, e: int, end: int) -> float:
	for l: Dictionary in net.nodes[node].legs:
		if int(l.e) == e and int(l.end) == end:
			return float(l.cut)
	return 0.0


## The cells of a street, made the first time somebody comes near.
func street(e: int) -> Street:
	if streets.has(e):
		return streets[e]
	var d: Dictionary = net.edges[e]
	var t := Street.new()
	t.e = e
	t.s0 = _cut(int(d.a), e, 0)
	t.s1 = maxf(t.s0 + 1.0, float(d.len) - _cut(int(d.b), e, 1))
	var q: Array = SECTION.get(d.cls, SECTION.local)
	var lanes := int(q[0])
	var per := float(d.vol) * 0.5 / lanes
	for side: int in [1, 0]:
		var row := []
		for k in lanes:
			row.append([float(q[2]) + k * float(q[1]), float(q[2]) + (k + 1) * float(q[1]), "lane", side, k])
		row.append([float(q[2]) + lanes * float(q[1]), half(d.cls), "edge", side, lanes])
		if side == 1:
			row.reverse()
			row = row.map(func(r: Array) -> Array: return [-r[1], -r[0], r[2], r[3], r[4]])
			if float(q[2]) > 0.0:
				row.append([-float(q[2]), float(q[2]), "middle", 0, 0])
		t.strips.append_array(row)
	for r: Array in t.strips:
		t.flow.append(per if r[2] == "lane" else (per * 0.06 if r[2] == "middle" else 0.0))
	t.wide = half(d.cls)
	t.steep = hill(e)
	t.make(maxi(1, ceili((t.s1 - t.s0) / LONG)), t.strips.size())
	t.first = float(q[2]) + float(q[1]) / 2.0
	for side in 2:
		t.shift[side].resize(t.n)
		var id := lane_of(e, side, 0)
		if id < 0:
			continue
		var most := {}
		for p in Streets.lane(net, id):
			var b := beside(d, Vector2(p.x, p.z))
			most[b[0]] = maxf(0.0, absf(b[1]) - t.first)
		var at := most.keys()
		at.sort()
		for i in t.n:
			var s := lerpf(t.s0, t.s1, (i + 0.5) / t.n)
			var k := clampi(at.bsearch(s), 1, at.size() - 1)
			t.shift[side][i] = lerpf(most[at[k - 1]], most[at[k]], clampf((s - at[k - 1]) / maxf(at[k] - at[k - 1], 0.01), 0.0, 1.0))
	_like_the_rest(t)
	streets[e] = t
	return t


func corner(node: int) -> Street:
	if corners.has(node):
		return corners[node]
	var t := Street.new()
	t.node = node
	var r := 5.0
	var cars := 0.0
	for l: Dictionary in net.nodes[node].legs:
		r = maxf(r, float(l.cut))
		cars += float(net.edges[int(l.e)].vol) * 0.25
	t.strips = [[-r, r, "lane", 0, 0]]
	t.flow.append(cars)
	t.wide = r
	t.make(1, 1)
	_like_the_rest(t)
	corners[node] = t
	return t


## What a strip with this many cars looks like where nobody has plowed: [loose, pack, ice, wet, grit].
func unplowed(cars_a_day: float) -> Array:
	var q := cars_a_day * busy
	for k in range(1, FLOWS.size()):
		if q <= FLOWS[k] or k == FLOWS.size() - 1:
			var t := clampf((q - FLOWS[k - 1]) / (FLOWS[k] - FLOWS[k - 1]), 0.0, 1.0)
			return [lerpf(plain.loose[k - 1], plain.loose[k], t), lerpf(plain.pack[k - 1], plain.pack[k], t), lerpf(plain.ice[k - 1], plain.ice[k], t), lerpf(plain.wet[k - 1], plain.wet[k], t), lerpf(plain.grit[k - 1], plain.grit[k], t)]
	return [0.0, 0.0, 0.0, 0.0, 0.0]


func _like_the_rest(t: Street) -> void:
	t.upto.fill(_clock)
	for k in t.m:
		var q := unplowed(t.flow[k])
		for i in t.n:
			var c := i * t.m + k
			t.loose[c] = q[0]
			t.pack[c] = q[1]
			t.ice[c] = q[2]
			t.wet[c] = q[3]


## Forgets streets that nobody has worked on and nobody is near.
func forget(keep: Dictionary) -> void:
	for e: int in streets.keys():
		if not streets[e].worked and not keep.has(e):
			streets.erase(e)
	for k: int in corners.keys():
		if not corners[k].worked and not keep.has(-1 - k):
			corners.erase(k)


## Every street as it would be with so much snow on it, or so much ice.
func lay(inches: float, coat := 0.0, packed := 0.0) -> void:
	fell = inches
	for t: Street in [plain] + streets.values() + corners.values():
		t.loose.fill(inches)
		t.pack.fill(packed)
		t.ice.fill(coat)
		t.dirty = true


# ---------------------------------------------------------------- time

## Goes on by so many seconds of the clock. `most` is how many blocks of cells are brought up to date in one go; the
## others wait their turn and catch up.
func step(seconds: float, most := 999999) -> void:
	var d := seconds * PACE
	hours += d / 3600.0
	fell += fall * d / 3600.0
	_clock += d
	_run(plain, 0)
	if _queue.is_empty() or most > _queue.size():
		_queue.clear()
		for all: Dictionary in [streets, corners]:
			for t: Street in all.values():
				for b in t.upto.size():
					_queue.append([t, b])
	for i in mini(most, _queue.size()):
		var q: Array = _queue.pop_back()
		_run(q[0], q[1])


static func melts(f: float) -> float:
	if f >= MELTS[0][0]:
		return MELTS[0][1]
	for i in range(1, MELTS.size()):
		if f >= MELTS[i][0]:
			return lerpf(MELTS[i][1], MELTS[i - 1][1], (f - MELTS[i][0]) / (MELTS[i - 1][0] - MELTS[i][0]))
	return MELTS[-1][1] * 0.6


func _run(t: Street, block: int) -> void:
	var d := _clock - t.upto[block]
	t.upto[block] = _clock
	if d <= 0.0:
		return
	t.dirty = true
	# In slices of ten minutes at most: skipped time comes in lumps.
	while d > 600.0:
		_slice(t, block, 600.0)
		d -= 600.0
	_slice(t, block, d)


func _slice(t: Street, block: int, d: float) -> void:
	var h := d / 3600.0
	var snow := fall * h
	var coat := glaze * h
	var each := melts(temp)
	var acts := 1.0 - exp(-d / (1100.0 * (1.0 + maxf(0.0, 30.0 - temp) / 12.0)))
	var warm := maxf(0.0, temp - 32.0) * h
	var sets := clampf((32.0 - temp) / 6.0, 0.0, 1.0) * (1.0 - exp(-h * 2.0))
	var dries := exp(-h * 0.7)
	for k in t.m:
		var cars := t.flow[k] * (busy if t != plain else 1.0) * h
		var press := 1.0 - exp(-cars * 0.010)
		var wear := exp(-cars * 0.00045)
		for i in range(block * BLOCK, mini(t.n, (block + 1) * BLOCK)):
			var c := i * t.m + k
			var loose := t.loose[c] + snow
			var pack := t.pack[c]
			var ice := minf(1.0, t.ice[c] + coat)
			var salt := t.salt[c]
			var brine := t.brine[c]
			var wet := t.wet[c]
			if loose <= 0.0 and pack <= 0.0 and ice <= 0.0 and wet <= 0.0 and salt <= 0.0:
				continue
			# Tyres press some of it down hard and throw some of it aside. On brine or salt it is slush, and does not stick.
			var free := clampf(maxf(brine, salt / 160.0), 0.0, 0.9)
			var down := loose * press
			loose -= down * (0.75 + 0.20 * free)
			pack += down * 0.28 * (1.0 - free)
			# Salt: the ice first, then what holds the packed snow to the road, then the loose snow.
			if salt > 0.0:
				var spent := salt * acts
				var lb := spent * each
				salt = (salt - spent) * wear
				var a := minf(ice, lb / LB_ICE)
				ice -= a
				lb -= a * LB_ICE
				wet += a * 0.5
				a = minf(pack, lb / LB_PACK)
				pack -= a
				loose += a * 0.8
				lb -= a * LB_PACK
				a = minf(loose, lb / LB_SNOW)
				loose -= a
				wet += a * 2.0
				if salt < 1.0:
					salt = 0.0
			brine = maxf(0.0, brine - snow * 0.16 - cars * 0.0004)
			if warm > 0.0:
				var a := minf(loose, warm * 0.10)
				loose -= a
				wet += a
				pack = maxf(0.0, pack - warm * 0.04)
				ice = maxf(0.0, ice - warm * 0.10)
			# Melt water runs off, dries, or freezes again once the salt is spent.
			wet = clampf(wet, 0.0, 1.0) * dries
			if temp < 32.0 and salt < 25.0 and brine < 0.15 and wet > 0.02:
				var a := wet * sets
				wet -= a
				ice = minf(1.0, ice + a * 0.7)
			t.loose[c] = loose
			t.pack[c] = pack
			t.ice[c] = ice
			t.wet[c] = wet
			t.salt[c] = salt
			t.brine[c] = brine
			t.grit[c] *= wear * (1.0 - minf(0.9, snow * 0.6))


# ---------------------------------------------------------------- finding the place

## Where a point is beside a street: [along, across]. Right of the way it is drawn is more than 0.
static func beside(e: Dictionary, p: Vector2) -> Array:
	return TrashRoute.beside(e, p)


## The street under a place, or the junction: [Street, along, across]. Empty where there is neither.
func find(p: Vector2) -> Array:
	var best := []
	var least := 1e9
	var k := square(p)
	var seen := {}
	for x in range(-1, 2):
		for z in range(-1, 2):
			for e: int in _near.get(k + Vector2i(x, z), []):
				if seen.has(e):
					continue
				seen[e] = true
				var d: Dictionary = net.edges[e]
				var q := beside(d, p)
				var far := absf(q[1])
				if far < least and far < half(d.cls) + 1.2:
					least = far
					best = [e, q[0], q[1]]
	if best.is_empty():
		return []
	var d: Dictionary = net.edges[best[0]]
	var a := _cut(int(d.a), best[0], 0)
	var b := float(d.len) - _cut(int(d.b), best[0], 1)
	if best[1] < a and net.nodes[int(d.a)].legs.size() > 2:
		return [corner(int(d.a)), 0.0, 0.0]
	if best[1] > b and net.nodes[int(d.b)].legs.size() > 2:
		return [corner(int(d.b)), 0.0, 0.0]
	var t := street(best[0])
	return [t, best[1], t.straight(t.cell(best[1]), best[2])]


## The edges with some part within so far of a place.
func around(p: Vector2, far: float) -> Array:
	var out := []
	var seen := {}
	var r := ceili(far / GRID)
	var k := square(p)
	for x in range(-r, r + 1):
		for z in range(-r, r + 1):
			for e: int in _near.get(k + Vector2i(x, z), []):
				if not seen.has(e):
					seen[e] = true
					if absf(beside(net.edges[e], p)[1]) < far:
						out.append(e)
	return out


# ---------------------------------------------------------------- the work

## A blade goes over one cell. `x0` to `x1` is what it covers, across; `throw` is the side the snow goes to: 1 for the
## right of the way the street is drawn, -1 for its left. `force` is how well it cleans, `scrape` how much packed
## snow it takes. Gives back how much snow it moved, in square metres of its section.
func plow(t: Street, i: int, x0: float, x1: float, throw: int, force := 0.92, scrape := 0.35) -> float:
	var moved := 0.0
	t.touch(0 if t.node >= 0 else i)
	if t.node >= 0:
		# A junction is wide: each pass takes its share of it.
		var part := clampf((x1 - x0) / (t.wide * 1.3), 0.0, 0.6)
		moved = t.loose[0] * INCH * (x1 - x0) * part
		t.loose[0] *= 1.0 - force * minf(1.0, part * 1.5)
		t.pack[0] *= 1.0 - scrape * part
		t.passes[0] += 1
		return moved
	for k in t.m:
		var a: float = t.strips[k][0]
		var b: float = t.strips[k][1]
		var over := minf(x1, b) - maxf(x0, a)
		if over <= 0.05:
			continue
		var c := i * t.m + k
		# A foot missed at the edge of a lane is not a lane missed.
		var part := clampf(over / minf(b - a, BLADE) * 1.08, 0.0, 1.0)
		var take := t.loose[c] * force * part
		t.loose[c] -= take
		moved += take * INCH * (b - a)
		var up := t.pack[c] * scrape * part
		t.pack[c] -= up
		t.ice[c] *= 1.0 - scrape * 0.4 * part
		moved += up * INCH * (b - a) * 0.5
		# The salt goes with the snow it lies in.
		t.salt[c] *= 1.0 - 0.5 * part * clampf(take / 1.0, 0.0, 1.0)
		if part > 0.5:
			t.passes[c] += 1
	if moved <= 0.0:
		return 0.0
	var to := (x1 + 0.4) if throw > 0 else (x0 - 0.4)
	var into := t.strip(to)
	if into >= 0 and t.strips[into][2] != "edge":
		# Not at the kerb yet: a ridge in the next lane, for the next pass.
		var w: float = t.strips[into][1] - t.strips[into][0]
		t.loose[i * t.m + into] += moved / DENSE / (w * INCH)
	else:
		var side := 1 if to > 0.0 else 0
		t.bank[side][i] += moved / DENSE
	return moved


## Salt, brine or sand on one cell. `rate` in pounds a mile of lane, `share` how much of the way over the cell
## this is. Gives back the pounds used.
func spread(t: Street, i: int, x: float, lanes: int, rate: float, share := 1.0, what := "salt") -> float:
	t.touch(0 if t.node >= 0 else i)
	var miles := (LONG if t.node < 0 else t.wide * 2.0) / 1609.0 * share
	if t.node >= 0:
		_grain(t, 0, rate * share * 0.6, what)
		return rate * miles * lanes
	var at := t.strip(x)
	for k in t.m:
		if t.strips[k][2] == "edge":
			continue
		if k == at or lanes > 1 and absi(k - at) == 1:
			_grain(t, i * t.m + k, rate * share, what)
	return rate * miles * lanes


func _grain(t: Street, c: int, lb: float, what: String) -> void:
	match what:
		"salt":
			t.salt[c] += lb
			t.dose[c] += lb
		"sand":
			# One part of salt keeps it from freezing into a lump.
			t.grit[c] = minf(1.0, t.grit[c] + lb / 350.0)
			t.salt[c] += lb * 0.1
		"brine":
			t.brine[c] = 1.0 if t.loose[c] < 0.4 else maxf(t.brine[c], 0.3)
			t.salt[c] += lb


# ---------------------------------------------------------------- for others in the city

## The street of a key, or the junction: -1 - junction.
func named(e: int) -> Street:
	if e >= 0:
		return street(e) if e < net.edges.size() else null
	return corner(-1 - e) if -1 - e < net.nodes.size() else null


## One block of cells as plain numbers.
func cells_of(t: Street, b: int) -> PackedFloat32Array:
	var from := b * BLOCK
	var to := mini(t.n, from + BLOCK)
	var out := PackedFloat32Array()
	for l: PackedFloat32Array in [t.loose, t.pack, t.ice, t.wet, t.salt, t.brine, t.grit]:
		out.append_array(l.slice(from * t.m, to * t.m))
	out.append_array(t.bank[0].slice(from, to))
	out.append_array(t.bank[1].slice(from, to))
	return out


## A block as somebody else has left it.
func put_block(t: Street, b: int, work: int, d: PackedFloat32Array) -> void:
	if b < 0 or b >= t.work.size():
		return
	var from := b * BLOCK
	var n := mini(t.n, from + BLOCK) - from
	if d.size() != n * (t.m * 7 + 2):
		return
	var k := n * t.m
	for i in k:
		var c := from * t.m + i
		t.loose[c] = d[i]
		t.pack[c] = d[k + i]
		t.ice[c] = d[k * 2 + i]
		t.wet[c] = d[k * 3 + i]
		t.salt[c] = d[k * 4 + i]
		t.brine[c] = d[k * 5 + i]
		t.grit[c] = d[k * 6 + i]
	for i in n:
		t.bank[0][from + i] = d[k * 7 + i]
		t.bank[1][from + i] = d[k * 7 + n + i]
	t.upto[b] = _clock
	t.work[b] = work
	t.worked = true
	t.dirty = true


# ---------------------------------------------------------------- for the save

const CELLS := ["loose", "pack", "ice", "wet", "salt", "brine", "grit", "dose", "passes", "work", "upto"]


## The storm so far, and the streets somebody has worked on. All the others are like the plain ones again.
func kept() -> Dictionary:
	var d := Unfinished.props(self, ["fell", "hours", "used", "lb_brine", "_clock"])
	d.plain = Unfinished.props(plain, CELLS)
	d.streets = {}
	for all: Dictionary in [streets, corners]:
		for t: Street in all.values():
			if t.worked:
				var q := Unfinished.props(t, CELLS)
				q.bank = t.bank.map(func(a: PackedFloat32Array) -> String: return Unfinished.squeeze(a))
				d.streets[t.e if t.node < 0 else -1 - t.node] = q
	return d


func keep(d: Dictionary) -> void:
	_queue.clear()
	Unfinished.set_props(self, {"fell": d.fell, "hours": d.hours, "used": d.used, "lb_brine": d.lb_brine, "_clock": d._clock})
	Unfinished.set_props(plain, d.plain)
	for all: Dictionary in [streets, corners]:
		for t: Street in all.values():
			_like_the_rest(t)
			t.dirty = true
	for e: int in d.streets:
		var t := named(e)
		if t == null:
			continue
		var q: Dictionary = d.streets[e].duplicate()
		for side in 2:
			t.bank[side] = Unfinished.spread(q.bank[side])
		q.erase("bank")
		Unfinished.set_props(t, q)
		t.worked = true
		t.dirty = true


# ---------------------------------------------------------------- what it is like to drive on

## 1 is a dry road, and about 0.15 is wet ice.
static func grip(loose: float, pack: float, ice: float, wet := 0.0, grit := 0.0) -> float:
	var g := 1.0 - 0.10 * clampf(wet, 0.0, 1.0)
	g *= 1.0 - 0.50 * clampf(loose / 1.6, 0.0, 1.0)
	g *= 1.0 - 0.62 * (1.0 - exp(-maxf(0.0, pack) / 0.35))
	g *= 1.0 - 0.72 * clampf(ice, 0.0, 1.0)
	return clampf(g + grit * 0.28 * (1.0 - g), 0.12, 1.0)


## How much slower people drive.
static func pace(g: float, loose: float) -> float:
	return clampf(0.42 + 0.58 * pow(g, 0.7), 0.4, 1.0) * (1.0 - 0.30 * clampf((loose - 1.5) / 6.0, 0.0, 1.0))


func grip_at(t: Street, i: int, k: int) -> float:
	var c := i * t.m + k
	return grip(t.loose[c], t.pack[c], t.ice[c], t.wet[c], t.grit[c])


## For a car in a lane of the map: how fast it goes, and how it holds the road.
func lane_feel(lane: int, s: float) -> Vector2:
	var l: Dictionary = net.lanes[lane]
	var e := int(l.e)
	if not streets.has(e):
		var q := unplowed(float(net.edges[e].vol) * 0.5 / int(SECTION.get(net.edges[e].cls, SECTION.local)[0]))
		var g := grip(q[0], q[1], q[2], q[3])
		return Vector2(pace(g, q[0]), g)
	var t: Street = streets[e]
	var i := t.cell(t.s0 + s if int(l.dir) == 0 else t.s1 - s)
	for k in t.m:
		var r: Array = t.strips[k]
		if r[2] == "lane" and r[3] == int(l.dir) and (r[4] == int(l.b) or l.turn and r[4] == 0):
			var g := grip_at(t, i, k)
			return Vector2(pace(g, t.loose[i * t.m + k]), g)
	return Vector2.ONE


## How likely a driver is to slide, for each kilometre: next to nothing on a bare road, much more on a hill.
static func danger(g: float, steep: float) -> float:
	return 0.02 * pow(1.0 - g, 2.0) * (1.0 + steep * 22.0)


## Drivers who slide on a street in so many storm seconds: [as it is, as it would be with nobody plowing].
func slides(e: int, d: float) -> Array:
	var t := street(e)
	var is_ := 0.0
	var was := 0.0
	var km := (t.s1 - t.s0) / 1000.0
	for k in t.m:
		if t.strips[k][2] != "lane":
			continue
		var cars := t.flow[k] * busy * d / 3600.0
		var sum := 0.0
		for i in t.n:
			sum += danger(grip_at(t, i, k), t.steep)
		is_ += cars * km * sum / t.n
		var q := unplowed(t.flow[k])
		was += cars * km * danger(grip(q[0], q[1], q[2], q[3]), t.steep)
	return [is_, was]


## The part of a lane that is plowed, treated, and bare to the road: each from 0 to 1.
func lane_state(e: int, side: int, k: int) -> Dictionary:
	var t := street(e)
	var out := {"plowed": 0.0, "treated": 0.0, "bare": 0.0, "brined": 0.0, "passed": 0.0, "dose": 0.0, "grit": 0.0, "scraped": 0.0}
	for j in t.m:
		var r: Array = t.strips[j]
		if r[2] != "lane" or r[3] != side or r[4] != k:
			continue
		for i in t.n:
			var c := i * t.m + j
			# Snow that cars have pressed flat is not a street that has been plowed.
			out.plowed += 1.0 if t.loose[c] < CLEAN and (t.passes[c] > 0 or t.pack[c] < 0.08) else 0.0
			out.passed += 1.0 if t.passes[c] > 0 else 0.0
			out.scraped += 1.0 if t.loose[c] < CLEAN and t.pack[c] < 0.18 else 0.0
			out.treated += 1.0 if t.dose[c] >= 60.0 or t.grit[c] > 0.2 else 0.0
			out.brined += 1.0 if t.brine[c] > 0.2 else 0.0
			out.bare += 1.0 if t.loose[c] < CLEAN and t.pack[c] < 0.08 and t.ice[c] < 0.12 else 0.0
			out.dose += t.dose[c]
			out.grit += t.grit[c]
	for q: String in out:
		out[q] /= t.n
	return out


## Salt that does the job at this temperature, in pounds a mile of lane: [least, most]. Below 15 degrees it hardly works.
static func right_rate(f: float) -> Array:
	return [80.0, 220.0] if f >= 30.0 else ([140.0, 320.0] if f >= 25.0 else ([200.0, 420.0] if f >= 20.0 else [250.0, 520.0]))
