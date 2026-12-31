class_name TrashRoute
extends Node3D
## One round of streets: which houses are on it, what stands at their kerbs, and what has become of each thing. Houses
## come from the map itself, so every stop is a real door on a real street. Stops are only put up near the truck and
## taken down behind it. A thing at the kerb is wanted "take", "tag" (it must not go in the truck) or "leave" (it is
## another truck's); `got` says what was done with it.

signal stop_done(stop: Dictionary)
signal littered(kg: float)

const KERB := 4.2                    # from the middle of a neighbourhood street to its kerb
const NEAR := 120.0
const FAR := 190.0
const LITTER := 30.0                 # how far from its stop loose trash still belongs there
## Half the width on the ground of what stands along a street, by how its name begins; what is not here lies flat or hangs
## in the air. A tree is its trunk.
const ROUND := {"tree": 0.32, "pole": 0.24, "light": 0.22, "sign": 0.12, "hydrant": 0.25, "mailbox": 0.32, "bin": 0.38, "bench": 0.95, "shelter": 2.2, "pad": 1.1, "car": 1.0, "bush": 0.5}
const WAY := 2                       # how a round is planned: one begun in the first way is planned that way again, or its save would not fit
## Where a dumpster goes on its way over the cab, and how high its top is there: [meters back from its place, height].
const SWING := [[0.0, 5.0], [1.5, 7.2], [3.0, 8.0], [4.5, 8.0], [5.8, 7.8]]
const RUN_UP := 19.0                 # a truck at its dumpster, from the pockets to its tail and a bit
const ALLEY := 2.85                  # the same for an alley, which has no curb: the edge of its pavement
const BEHIND := 44.0                 # how far a house may be from the alley it is served from
const STREAMS := {"trash": ["bag", "bag", "bag_white", "bag_white", "carton"], "recycling": ["carton", "bottles", "flats", "cans"], "green": ["bag_leaf", "bag_leaf", "branches", "pumpkin"]}
const WRONG := ["propane", "battery", "paint", "tv"]

var world: Node3D
var net: Dictionary
var kind := "trash"
var form := ""                        # of a round of household trash: see Sanitation.FORMS
var truck: TrashTruck
var stops: Array[Dictionary] = []     # in the order they are met
var start := {}                       # {at, heading}
var streets: Array[String] = []
var rng := RandomNumberGenerator.new()
var rules := {}                       # what the map says about its trash: see docs/maps.md
var planned := WAY
var _t := 0.0
static var _houses := {}              # map square -> [[at, edge, along, side, and of one that is served from an alley the edge, along and side of its street]]
static var _things := {}              # map square -> [[where, half its width, name]]
static var _edges_at := {}
static var _nodes := {}
static var _of := ""


# ---------------------------------------------------------------- finding the houses

static func _index(net_: Dictionary, map: String) -> void:
	if _of == map:
		return
	_of = map
	_houses = {}
	_things = {}
	_edges_at = {}
	_nodes = {}
	for i in net_.edges.size():
		var e: Dictionary = net_.edges[i]
		for q: Variant in [e.a, e.b]:
			_nodes.get_or_add(int(q), []).append(i)
		var seen := {}
		for k in e.pts.size() / 2:
			var key := Vector2i(floori(float(e.pts[k * 2]) / 100.0), floori(float(e.pts[k * 2 + 1]) / 100.0))
			if not seen.has(key):
				seen[key] = true
				_edges_at.get_or_add(key, []).append(i)


## The number of a house by where it stands: `along` and `across` as `beside` has them.
static func number_(e: int, along: float, across: float) -> int:
	return 10 + int(along / 4.0) * 2 + (1 if across > 0.0 else 0) + 100 * (e % 7)


static func address(street: String, e: int, along: float, across: float) -> String:
	return "%d %s" % [number_(e, along, across), street]


## Where a point is beside a street: [distance along, distance across; right of a to b is more than 0].
static func beside(e: Dictionary, p: Vector2) -> Array:
	var best := [0.0, 1e9]
	var s := 0.0
	for i in e.pts.size() / 2 - 1:
		var a := Vector2(e.pts[i * 2], e.pts[i * 2 + 1])
		var b := Vector2(e.pts[i * 2 + 2], e.pts[i * 2 + 3])
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := q.distance_to(p)
		if d < absf(best[1]):
			var t := (b - a).normalized()
			best = [s + a.distance_to(q), d * (1.0 if Vector2(-t.y, t.x).dot(p - q) > 0.0 else -1.0)]
		s += a.distance_to(b)
	return best


## A place on a street: [where, which way it runs].
static func on(e: Dictionary, along: float) -> Array:
	var left := along
	var n: int = e.pts.size() / 2
	for i in n - 1:
		var a := Vector2(e.pts[i * 2], e.pts[i * 2 + 1])
		var b := Vector2(e.pts[i * 2 + 2], e.pts[i * 2 + 3])
		var l := a.distance_to(b)
		if left <= l or i == n - 2:
			return [a.lerp(b, clampf(left / maxf(l, 0.01), 0.0, 1.0)), (b - a).normalized()]
		left -= l
	return [Vector2(e.pts[0], e.pts[1]), Vector2.UP]


static func houses(world_: Node3D, key: Vector2i) -> Array:
	if _houses.has(key):
		return _houses[key]
	var out := []
	_houses[key] = out
	var stand := []
	_things[key] = stand
	var path: String = world_.info.dir.path_join("chunks/%d_%d.bin" % [key.x, key.y])
	if not FileAccess.file_exists(path):
		return out
	var by_alley: bool = world_.info.get("trash", {}).get("alleys", false)
	var inst := PackFile.open(FileAccess.get_file_as_bytes(path)).instances()
	for name_: String in inst:
		if not name_.begins_with("house_"):
			var wide: float = ROUND.get(name_.get_slice("_", 0), 0.0)
			if wide > 0.0:
				var d: PackedFloat32Array = inst[name_]
				for i in d.size() / 16:
					var at := Vector2(d[i * 16 + 3], d[i * 16 + 11])
					if name_.begins_with("car"):
						var way := Vector2(d[i * 16 + 2], d[i * 16 + 10]).normalized() * 1.5
						stand.append([at + way, wide, name_])
						stand.append([at - way, wide, name_])
					stand.append([at, wide, name_])
			continue
		var d: PackedFloat32Array = inst[name_]
		for i in d.size() / 16:
			var o := i * 16
			var p := Vector2(d[o + 3], d[o + 11])
			var best := 34.0
			var hit := []
			var near := BEHIND
			var back := []
			var k := Vector2i(floori(p.x / 100.0), floori(p.y / 100.0))
			for x in range(-1, 2):
				for z in range(-1, 2):
					for e: int in _edges_at.get(k + Vector2i(x, z), []):
						var q := beside(world_.net.edges[e], p)
						if world_.net.edges[e].cls == "alley":
							if by_alley and absf(q[1]) < near and q[0] > 13.0 and q[0] < float(world_.net.edges[e].len) - 13.0:
								near = absf(q[1])
								back = [Vector3(p.x, d[o + 7], p.y), e, q[0], signf(q[1])]
							continue
						# In a bend two pieces of a street are often just as near. Then it is the one with the lower number, as
						# Whereabouts has it, or the house would have two addresses. And nobody lives on a ramp.
						if world_.net.edges[e].cls != "ramp" and (absf(q[1]) < best or absf(q[1]) == best and not hit.is_empty() and e < int(hit[1])):
							best = absf(q[1])
							hit = [Vector3(p.x, d[o + 7], p.y), e, q[0], signf(q[1])]
			if not hit.is_empty():
				out.append(hit if back.is_empty() else back + hit.slice(1))
	return out


## What stands within `far` of a place: [[where, half its width, name]].
static func standing(world_: Node3D, at: Vector2, far: float) -> Array:
	_index(world_.net, world_.info.get("id", world_.info.dir))
	var out := []
	var keys := {}
	for q: Vector2 in [Vector2(-far, -far), Vector2(far, -far), Vector2(-far, far), Vector2(far, far)]:
		keys[world_.key_at(Vector3(at.x + q.x, 0, at.y + q.y))] = true
	for key: Vector2i in keys:
		houses(world_, key)
		out.append_array(_things[key].filter(func(q: Array) -> bool: return (q[0] as Vector2).distance_to(at) < far))
	return out


func _on_edge(e: int, side: float) -> Array:
	var ed: Dictionary = net.edges[e]
	var keys := {}
	for k in ed.pts.size() / 2:
		var p := Vector2(ed.pts[k * 2], ed.pts[k * 2 + 1])
		for q: Vector2 in [Vector2.ZERO, Vector2(24, 0), Vector2(-24, 0), Vector2(0, 24), Vector2(0, -24)] + ([Vector2(44, 0), Vector2(-44, 0), Vector2(0, 44), Vector2(0, -44)] if ed.cls == "alley" else []):
			keys[world.key_at(Vector3(p.x + q.x, 0, p.y + q.y))] = true
	var out := []
	for key: Vector2i in keys:
		for h: Array in houses(world, key):
			if h[1] == e and h[3] == side and h[2] > 13.0 and h[2] < float(ed.len) - 13.0:
				out.append(h)
	return out


## Lays out a round of about `count` stops within reach of `home`. False when there are no streets for it.
func plan(world_: Node3D, home: Vector3, kind_: String, count: int, seed_: int, truck_type := "rear") -> bool:
	world = world_
	net = world.net
	kind = kind_
	rng.seed = seed_
	rules = world.info.get("trash", {})
	_index(net, world.info.get("id", world.info.dir))
	if kind == "dumpsters" and _behind_shops(home, count):
		return true
	var from := []
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if not _serves(e) or float(e.len) < 90.0 or not e.d in ["suburb", "urban"]:
			continue
		var d := Vector2(float(e.pts[0]) - home.x, float(e.pts[1]) - home.z).length()
		if d > 350.0 and d < 1900.0:
			from.append(i)
	for attempt in (40 if planned >= WAY else 14):
		if from.is_empty():
			return false
		var on_ := [[from[rng.randi() % from.size()], rng.randf() < 0.5]]
		stops.clear()
		streets.clear()
		if _walk(on_, count, truck_type) >= count:
			break
	if planned < WAY:
		_clear_up(truck_type)
	return stops.size() >= maxi(3, count - 3)


## Does a round go along this street?
func _serves(e: Dictionary) -> bool:
	return e.cls == "local" and int(e.n) == 1 or e.cls == "alley" and rules.get("alleys", false)


## From the middle of a street to where its carts stand.
func _kerb(e: int) -> float:
	return ALLEY if net.edges[e].cls == "alley" else KERB


## A round of the dumpsters behind the shops, where the map has them: the nearest to one that is picked, each after the
## one before it. False where there are too few.
func _behind_shops(home: Vector3, count: int) -> bool:
	var all: Array = net.get("dumpsters", []) if rules.get("malls", false) else []
	var left := all.filter(func(q: Dictionary) -> bool: return Vector2(q.p[0] - home.x, q.p[2] - home.z).length() < 2600.0 and not _low_over(q))
	if left.size() < count:
		return false
	stops.clear()
	streets.clear()
	var now: Dictionary = left[rng.randi() % left.size()]
	while stops.size() < count:
		left.erase(now)
		var e := int(now.e)
		var t := Vector3(now.t[0], 0, now.t[1])
		var at := Vector3(now.p[0], now.p[1], now.p[2])
		var s := {"n": stops.size() + 1, "edge": e, "ahead": now.side > 0, "along": now.s, "house": at, "street": net.edges[e].name, "address": "%s, around back" % now.name, "at": at, "t": t, "r": Vector3(-t.z, 0, t.x),
			"elems": [], "up": false, "done": false, "missed": false, "blocked": "", "number": 0, "yard": true, "stood": true, "slid": 0.0}
		_fill(s, "front")
		s.elems[0].across = 0.0
		stops.append(s)
		if stops.size() == 1:
			start = spot(e, s.ahead, clampf(float(s.along) - (30.0 if s.ahead else -30.0), 9.0, float(net.edges[e].len) - 9.0))
		if not s.street in streets:
			streets.append(s.street)
		if not left.is_empty():
			now = left.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if _from(a, at) < _from(b, at) else b)
	return true


static func _from(q: Dictionary, at: Vector3) -> float:
	return Vector2(q.p[0] - at.x, q.p[2] - at.z).length_squared()


func _low_over(q: Dictionary) -> bool:
	var at := Vector3(q.p[0], q.p[1], q.p[2])
	return _under_wires({"at": at, "house": at, "t": Vector3(q.t[0], 0, q.t[1]), "r": Vector3.ZERO}, 0.0, 0.0) if world.get("grid") else false


## A round of the first way has stops with things in the way: moves those that nobody has touched to where nothing is.
func _clear_up(truck_type: String) -> void:
	for s in stops:
		if s.done or s.missed or s.elems.any(func(e: Dictionary) -> bool: return e.got != "" or e.has("gone")) or in_the_way(s, truck_type) == "":
			continue
		if _place(s, truck_type):
			for e: Dictionary in s.elems:
				e.erase("place")


func _walk(way: Array, count: int, truck_type: String) -> int:
	var used := {}
	var first := true
	for step in 14:
		var e: int = way[-1][0]
		var ahead: bool = way[-1][1]
		used["%d%s" % [e, ahead]] = true
		used[e] = int(used.get(e, 0)) + 1
		var ed: Dictionary = net.edges[e]
		var list := _on_edge(e, 1.0 if ahead else -1.0)
		if first and list.size() < 3:
			return 0
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] if ahead else a[2] > b[2])
		if first:
			var s := clampf(float(list[0][2]) - (26.0 if ahead else -26.0), 9.0, float(ed.len) - 9.0)
			start = spot(e, ahead, s)
			first = false
		var last := -1e9
		for h: Array in list:
			if stops.size() >= count:
				return stops.size()
			if absf(float(h[2]) - last) < (26.0 if kind == "dumpsters" else 13.0) or rng.randf() < (0.5 if kind in ["bulky", "dumpsters"] else 0.15):
				continue
			last = h[2]
			var s := _stop(e, ahead, h, truck_type)
			if planned >= WAY and not _place(s, truck_type):
				continue
			stops.append(s)
			var name_: String = ed.name if ed.name != "" else "Alley behind " + s.street
			if not name_ in streets:
				streets.append(name_)
		# On to the next street: not back the way it came, best where it has not been.
		var node := int(ed.b if ahead else ed.a)
		var next := []
		for o: int in _nodes.get(node, []):
			var oe: Dictionary = net.edges[o]
			if o == e or not _serves(oe):
				continue
			var on_ := int(oe.a) == node
			next.append([rng.randf() + 2.0 * int(used.get(o, 0)) + (8.0 if used.has("%d%s" % [o, on_]) else 0.0) - minf(1.0, _on_edge(o, 1.0 if on_ else -1.0).size() / 4.0), o, on_])
		if next.is_empty():
			return stops.size()
		next.sort()
		way.append([next[0][1], next[0][2]])
	return stops.size()


## Where a truck stands at the kerb: {at, heading}.
func spot(e: int, ahead: bool, along: float, across := 2.72) -> Dictionary:
	var q := on(net.edges[e], along)
	var h: Vector2 = q[1] if ahead else -q[1]
	var r := Vector2(-h.y, h.x)
	var p: Vector2 = q[0] + r * across
	return {"at": Vector3(p.x, 0, p.y), "heading": Vector3(h.x, 0, h.y)}


func _stop(e: int, ahead: bool, h: Array, truck_type: String) -> Dictionary:
	var ed: Dictionary = net.edges[e]
	var line := on(ed, h[2])
	var t: Vector2 = line[1] if ahead else -line[1]
	var r := Vector2(-t.y, t.x)
	# One that is served from the alley has its number on the street in front.
	var f: Array = h.slice(1, 4) if h.size() < 7 else h.slice(4, 7)
	var number := number_(int(f[0]), f[1], f[2])
	var street: String = net.edges[f[0]].name
	var kerb := _kerb(e)
	var s := {"n": stops.size() + 1, "edge": e, "ahead": ahead, "along": h[2], "house": h[0], "street": street, "address": "%d %s%s" % [number, street, " (alley)" if ed.cls == "alley" else ""], "at": Vector3(line[0].x + r.x * (kerb + 0.6), 0, line[0].y + r.y * (kerb + 0.6)), "t": Vector3(t.x, 0, t.y), "r": Vector3(r.x, 0, r.y),
		"elems": [], "up": false, "done": false, "missed": false, "blocked": "", "number": number}
	_fill(s, truck_type)
	# Whoever parks in an alley shuts it for everybody.
	if ed.cls == "alley":
		s.blocked = ""
	return s


## Everything that stands within reach of a stop, in the stop's own measures: [along, across, half its width, name].
func _round_about(at: Vector3, t: Vector3, r: Vector3, far: float) -> Array:
	var out := []
	var keys := {}
	for q: Vector2 in [Vector2(-far, -far), Vector2(far, -far), Vector2(-far, far), Vector2(far, far)]:
		keys[world.key_at(at + Vector3(q.x, 0, q.y))] = true
	for key: Vector2i in keys:
		houses(world, key)
		for q: Array in _things[key]:
			var d := Vector2(q[0].x - at.x, q[0].y - at.z)
			var along := d.dot(Vector2(t.x, t.z))
			var across := d.dot(Vector2(r.x, r.z))
			if absf(along) < far and absf(across) < far:
				out.append([along, across, q[1], q[2]])
	return out


## Half the room a thing takes up along the street and across it.
static func _half(e: Dictionary) -> Vector2:
	match e.what:
		"cart":
			return Vector2(TrashCart.KINDS[e.size].w, TrashCart.KINDS[e.size].d)
		"dumpster":
			# It stands with its pockets along the street.
			return Vector2(float(TrashDumpster.YARDS[e.yards][1]) / 2.0, float(TrashDumpster.YARDS[e.yards][0]) / 2.0 + 0.14)
	var z: Vector3 = TrashItem.KINDS[e.what].size
	return Vector2(z.x, z.z) / 2.0


## What is in the way of a stop as it stands now, in words; "" when nothing is. Nothing may stand in anything, the cart
## has to have room for whoever takes it by the handle, the arm a way in, the forks a straight run, and nobody's drive
## or hydrant is shut off.
func in_the_way(s: Dictionary, truck_type: String) -> String:
	var ed: Dictionary = net.edges[s.edge]
	var near := _round_about(s.at, s.t, s.r, 14.0)
	var way: float = 1.0 if s.ahead else -1.0
	var from_start: float = s.along if s.ahead else float(ed.len) - float(s.along)
	for e: Dictionary in s.elems:
		var h := _half(e)
		var x: float = e.along
		var y: float = e.across
		if from_start + x - h.x < 8.0 or float(ed.len) - from_start - x - h.x < 8.0:
			return "the corner"
		if e.what == "dumpster":
			if from_start + x < RUN_UP + 9.0:
				return "the corner"
			if world.get("grid") and _under_wires(s, x, y):
				return "a wire over %s" % e.what
		var room: Array[Rect2] = [Rect2(x - h.x, y - h.y, h.x * 2.0, h.y * 2.0).grow(0.15)]
		var works: bool = e.want != "leave"
		if works and e.what != "dumpster":
			# Whoever takes it stands behind it.
			room.append(Rect2(x - 0.4, y, 0.8, 1.4))
		if works and truck_type == "side":
			room.append(Rect2(x - 0.75, -2.2, 1.5, 2.2 + y))
		if e.what == "dumpster":
			# The truck comes straight up behind it.
			room.append(Rect2(x - 15.0, y - 1.4, 15.0, 2.8))
		for q: Array in near:
			var clear: float = 1.4 if q[3] == "hydrant" else 0.0
			for r in room:
				if Vector2(clampf(q[0], r.position.x, r.end.x), clampf(q[1], r.position.y, r.end.y)).distance_to(Vector2(q[0], q[1])) < float(q[2]) + clear:
					return "%s at %s" % [q[3], e.what]
		var drives: Array = ed.get("drives", [])
		for i in range(0, drives.size() - 2, 3):
			if (float(drives[i]) > 0.0) == bool(s.ahead) and absf(float(drives[i + 1]) - (float(s.along) + x * way)) < float(drives[i + 2]) + h.x + 0.3:
				return "a drive at %s" % e.what
	return ""


## Would a dumpster, or the arms that lift it, come near a wire?
func _under_wires(s: Dictionary, x: float, y: float) -> bool:
	for q: Array in SWING:
		var at: Vector3 = s.at + s.t * (x - float(q[0])) + s.r * y
		# The house's own ground: what is loaded of the street must not change the round.
		at.y = (s.house as Vector3).y
		if world.grid.low_wire(at, 1.4) < at.y + float(q[1]) + 0.3:
			return true
	return false


## Moves a stop along its street to the nearest place where nothing is in the way. False when there is none before the
## next house.
func _place(s: Dictionary, truck_type: String) -> bool:
	s.slid = 0.0
	for n in 31:
		var to := s.duplicate()
		_along(to, 0.8 * ceili(n / 2.0) * (1.0 if n % 2 else -1.0))
		if in_the_way(to, truck_type) != "" or stops.any(func(o: Dictionary) -> bool: return not is_same(o, s) and o.edge == s.edge and o.ahead == s.ahead and absf(float(o.along) - float(to.along)) < 8.0):
			continue
		s.merge(to, true)
		if s.blocked != "" and _shuts_off(s):
			s.blocked = ""
		return true
	return false


## Would the car parked at a stop stand before a drive or a hydrant?
func _shuts_off(s: Dictionary) -> bool:
	var long: float = Vehicles.LENGTH[s.blocked] / 2.0
	if _round_about(s.at, s.t, s.r, 9.0).any(func(q: Array) -> bool: return q[3] == "hydrant" and absf(q[0] - 0.4) < long + 1.5):
		return true
	var drives: Array = net.edges[s.edge].get("drives", [])
	for i in range(0, drives.size() - 2, 3):
		if (float(drives[i]) > 0.0) == bool(s.ahead) and absf(float(drives[i + 1]) - float(s.along)) < float(drives[i + 2]) + long + 0.4:
			return true
	return false


# ---------------------------------------------------------------- what is put out

func _bags(n: int, stream := "trash") -> Array:
	var out := []
	for i in n:
		var k: String = STREAMS[stream][rng.randi() % STREAMS[stream].size()]
		# Every fourth house has an old pumpkin in with the bags.
		if i == 2 and stream == "trash" and stops.size() % 4 == 1:
			k = "pumpkin"
		out.append([k, snappedf(rng.randf_range(TrashItem.KINDS[k].kg[0], TrashItem.KINDS[k].kg[1]) * 0.8, 0.1)])
	return out


## Adds a thing: `along` and `across` are from the stop's place at the kerb.
func _put(s: Dictionary, what: String, want: String, along: float, across: float, d := {}) -> void:
	s.elems.append({"what": what, "want": want, "got": "", "along": along, "across": across, "node": null, "seed": rng.randi() % 100000}.merged(d))


## What is left at the curb when somebody moves out: nothing that needs a sticker, but all of it is carried by hand.
func _household(s: Dictionary) -> void:
	var x := -1.0
	for i in rng.randi_range(2, 3):
		var k: String = ["chair", "wood", "bin", "flats", "carton", "bicycle", "bin", "chair"][rng.randi() % 8]
		var wide: float = maxf(TrashItem.KINDS[k].size.x, 0.5)
		_put(s, k, "take", x - wide / 2.0, 0.15)
		x -= wide + 0.25


func _fill(s: Dictionary, truck_type: String) -> void:
	var by_hand := truck_type == "rear"
	match kind:
		"trash", "hot", "recycling", "green":
			var mine := kind if kind in ["recycling", "green"] else "trash"
			var load_ := _bags(rng.randi_range(2, 4), mine)
			var want := "take"
			var bad := rng.randf() < ((0.16 if form != "cleanout" else 0.45) if s.n > 1 else 0.0)
			if bad:
				# On top, where it is seen as soon as the lid is up.
				var w: String = WRONG[rng.randi() % 3] if mine == "trash" else (["bag", "propane", "bag"][rng.randi() % 3])
				load_.append([w, TrashItem.KINDS[w].kg[0]])
				want = "tag"
			elif rng.randf() < 0.18:
				load_ += _bags(3, mine)
			if form == "party" and not bad:
				load_ += _bags(3, mine)
			_put(s, "cart", want, 0.0, 0.0, {"stream": mine, "things": load_, "size": "96"})
			if by_hand and form == "moveout":
				_household(s)
			elif by_hand and mine == "trash" and rng.randf() < (0.42 if form != "party" else 0.9):
				for i in rng.randi_range(1, 2) + (1 if form == "party" else 0):
					var b: Array = _bags(1)[0]
					_put(s, b[0], "take", -1.1 - 0.55 * i, rng.randf_range(-0.05, 0.15), {"kg": b[1]})
			if rng.randf() < 0.28:
				var other := "trash" if mine != "trash" else "recycling"
				if (rules.get("carts", []) as Array).has("green") and mine != "green" and rng.randf() < 0.5:
					other = "green"
				_put(s, "cart", "leave", 1.6, 0.1, {"stream": other, "things": _bags(2, other), "size": "64"})
			if by_hand and rng.randf() < (0.10 if form != "cleanout" else 0.4):
				_put(s, WRONG[rng.randi() % 4], "tag", 2.6, 0.1)
			if rng.randf() < (0.10 if s.n > 1 else 0.0):
				s.blocked = ["sedan", "suv", "pickup"][rng.randi() % 3]
		"bulky":
			var n := rng.randi_range(1, 3)
			var x := -1.2
			for i in n:
				var k: String = ["sofa", "armchair", "mattress", "fridge", "washer", "dresser", "chair", "wood", "tyre", "flats", "table", "bookcase", "bicycle", "pallet", "bin"][rng.randi() % 15]
				var paid: bool = not TrashItem.KINDS[k].has("bulky") or rng.randf() < 0.8
				_put(s, k, "take" if paid else "tag", x, 0.35, {"sticker": paid and TrashItem.KINDS[k].has("bulky")})
				x += maxf(TrashItem.KINDS[k].size.x, 0.7) + 0.5
			if rng.randf() < 0.3:
				_put(s, WRONG[rng.randi() % 4], "tag", x, 0.2)
		"dumpsters":
			var list := _bags(rng.randi_range(6, 10))
			list.append(["wood", 18.0])
			_put(s, "dumpster", "take", 0.0, -1.62, {"things": list, "yards": [4, 6, 6][rng.randi() % 3]})


# ---------------------------------------------------------------- putting it up and taking it down

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or truck == null or not is_instance_valid(truck):
		return
	_t = 0.2
	var me := GameState.player.global_position
	for s in stops:
		var d := Vector2(s.at.x - me.x, s.at.z - me.z).length()
		if not s.up and d < NEAR and world.settled(1):
			_raise(s)
		elif s.up and d > FAR and not _in_hand(s):
			_lower(s)
		if s.up and not s.done:
			_judge(s)


## A cart of this stop is still on the truck or in somebody's hands: put up again, there would be two of it.
func _in_hand(s: Dictionary) -> bool:
	return s.elems.any(func(e: Dictionary) -> bool: return is_instance_valid(e.node) and (e.node is TrashCart and e.node.hung or e.node is TrashDumpster and e.node.ridden))


## Takes the round down.
func clear() -> void:
	for s in stops:
		if s.up:
			_lower(s)
	queue_free()


## Moves a stop along its street, round the bend if there is one.
func _along(s: Dictionary, by: float) -> void:
	if by == 0.0:
		return
	var ed: Dictionary = net.edges[s.edge]
	s.along = clampf(float(s.along) + by * (1.0 if s.ahead else -1.0), 7.0, float(ed.len) - 7.0)
	var line := on(ed, s.along)
	var t: Vector2 = line[1] if s.ahead else -line[1]
	s.t = Vector3(t.x, 0, t.y)
	s.r = Vector3(-t.y, 0, t.x)
	s.at = Vector3(line[0].x, s.at.y, line[0].y) + s.r * (_kerb(s.edge) + 0.6)


func _raise(s: Dictionary) -> void:
	s.up = true
	s.at.y = world.ground(s.at, 0.0)
	_hold(s, false)
	var space := get_world_3d().direct_space_state
	# The place was picked with the round, clear of all that belongs to the map. What has come since, a car that was left
	# there or a hole in the street, is only seen now.
	if not s.has("stood"):
		s.stood = true
		var q := PhysicsShapeQueryParameters3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(3.4 if kind != "bulky" else 5.0, 1.0, 1.3)
		q.shape = b
		q.collision_mask = 1 | 2
		for n in 21:
			var to := s.duplicate()
			_along(to, 0.8 * ceili(n / 2.0) * (1.0 if n % 2 else -1.0))
			if n > 0 and in_the_way(to, truck.p.type if truck else "rear") != "":
				continue
			to.at.y = world.ground(to.at, s.at.y)
			q.transform = Transform3D(Basis(Vector3.UP, atan2(to.r.x, to.r.z)), to.at + Vector3(0, 0.95, 0))
			if space.intersect_shape(q, 1).is_empty():
				s.merge(to, true)
				break
	var yaw := atan2(s.r.x, s.r.z)            # local -Z faces the street
	for e: Dictionary in s.elems:
		if e.has("gone"):
			continue
		var at: Vector3 = s.at + s.t * e.along + s.r * e.across
		at.y = world.ground(at, s.at.y)
		var n: Node3D
		match e.what:
			"cart":
				n = TrashCart.make(e.size, e.stream, e.things, 1000 + int(e.seed) % 8999)
				n.empty = e.get("empty", false)
				n.tagged = e.got == "tag"
			"dumpster":
				n = TrashDumpster.make(e.yards, e.things, e.seed)
			_:
				n = TrashItem.make(e.what, e.seed, e.get("kg", -1.0))
				n.sticker = e.get("sticker", false)
				at.y += TrashItem.KINDS[e.what].size.y / 2.0 + 0.03
		n.stop = s
		n.set_meta("elem", e)
		e.node = n
		add_child(n)
		if n is TrashItem and e.got == "tag":
			n.tag()
		n.global_transform = e.get("place", Transform3D(Basis(Vector3.UP, yaw + (0.0 if e.what in ["cart", "dumpster"] else sin(float(e.seed)) * 0.5)), at))
		if e.what == "dumpster":
			n.global_rotation.y = atan2(s.t.x, s.t.z)
		if n is RigidBody3D and not e.what == "dumpster":
			n.reset_physics_interpolation()
	if s.blocked != "":
		_park_in_front(s)


## Somebody has parked right against the cart.
func _park_in_front(s: Dictionary) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.collision_mask = 0
	var mi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Vehicles.mesh(s.blocked)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, [Color(0.55, 0.57, 0.60), Color(0.06, 0.09, 0.20), Color(0.35, 0.03, 0.03), Color(0.75, 0.75, 0.73)][int(s.along) % 4])
	mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
	mi.multimesh = mm
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.86, 1.5, Vehicles.LENGTH[s.blocked])
	cs.shape = box
	cs.position.y = 0.85
	b.add_child(cs)
	add_child(b)
	var at: Vector3 = s.at + s.t * (s.slid + 0.4) - s.r * 1.62
	at.y = world.ground(at, s.at.y)
	b.global_transform = Transform3D(Basis.looking_at(s.t, Vector3.UP), at)
	s.car = b


## Is a cart still shut in by the car parked at its stop, where no arm gets to it?
func shut_in(s: Dictionary, n: Node3D) -> bool:
	if not is_instance_valid(s.get("car")):
		return false
	return absf((n.global_position - (s.car as Node3D).global_position).dot(s.t)) < float(Vehicles.LENGTH[s.blocked]) / 2.0 + 0.6


## Where to roll a cart that is shut in: back along the curb, far enough for the truck to stand behind the car, or only
## just clear of the car where the street begins too soon for that.
func clear_of_car(s: Dictionary, t: TrashTruck) -> Vector3:
	var back: float = Vehicles.LENGTH[s.blocked] / 2.0 - 0.4 + float(t.p.l) - 1.65 + 0.6
	var from_start: float = s.along if s.ahead else float(net.edges[s.edge].len) - float(s.along)
	if from_start - back - 1.65 < 1.0:
		back = Vehicles.LENGTH[s.blocked] / 2.0 + 1.2
	var at: Vector3 = s.at - s.t * back
	at.y = world.ground(at, s.at.y)
	return at


## What fell out at a stop lies still while nobody is near: the ground under it may go, and it would fall for ever.
func _hold(s: Dictionary, still: bool) -> void:
	for n in get_children():
		if n is TrashItem and is_same(n.stop, s) and not n.has_meta("elem") and n.global_position.distance_to(s.at) < LITTER:
			n.freeze = still


func _lower(s: Dictionary) -> void:
	s.up = false
	_hold(s, true)
	for e: Dictionary in s.elems:
		var n: Variant = e.node
		e.node = null
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		if n is TrashCart:
			if n.hung:
				continue
			e.empty = n.empty
		if n is TrashCart or n is TrashDumpster:
			e.things = n.things
		e.place = n.global_transform
		n.queue_free()
	if s.has("car"):
		if is_instance_valid(s.car):
			s.car.queue_free()
		s.erase("car")


# ---------------------------------------------------------------- for the save

## What has changed since the round was planned: the same seed plans the rest of it again.
func kept() -> Dictionary:
	var out := []
	for s in stops:
		var d := {"done": s.done, "missed": s.missed, "elems": []}
		if s.has("stood"):
			d.stand = [s.slid, s.along, s.t, s.r, s.at]
		for e: Dictionary in s.elems:
			var q := {}
			for k: String in ["got", "gone", "late", "empty", "things", "place"]:
				if e.has(k):
					q[k] = e[k]
			var n: Variant = e.node
			if is_instance_valid(n):
				# One that hangs on the truck is back at the curb.
				if n is TrashCart:
					q.empty = n.empty
				if n is TrashCart or n is TrashDumpster:
					q.things = n.things
				if n.is_inside_tree() and not (n is TrashCart and n.hung or n is TrashDumpster and n.ridden) and n.get_parent() == self:
					q.place = n.global_transform
			d.elems.append(q)
		out.append(d)
	var loose := []
	for i in get_children():
		if i is TrashItem and not i.has_meta("elem") and not i.is_queued_for_deletion():
			loose.append([i.kind, i.seed_, i.kg, i.global_transform, stops.find_custom(func(s: Dictionary) -> bool: return is_same(s, i.stop)), i.has_meta("left")])
	return {"way": planned, "stops": out, "loose": loose}


## False when it is another round than the one that was saved.
func keep(d: Dictionary) -> bool:
	if int(d.get("way", 1)) != planned or d.stops.size() != stops.size():
		return false
	for n in stops.size():
		var s := stops[n]
		var q: Dictionary = d.stops[n]
		if q.elems.size() != s.elems.size():
			return false
		if s.up:
			_lower(s)
		s.done = q.done
		s.missed = q.missed
		if q.has("stand"):
			s.stood = true
			s.slid = q.stand[0]
			s.along = q.stand[1]
			s.t = q.stand[2]
			s.r = q.stand[3]
			s.at = q.stand[4]
		for k in s.elems.size():
			(s.elems[k] as Dictionary).erase("place")
			(s.elems[k] as Dictionary).merge(q.elems[k], true)
	if planned < WAY:
		_clear_up(truck.p.type)
	for q: Array in d.loose:
		var i := TrashItem.make(q[0], q[1], q[2])
		if int(q[4]) >= 0:
			i.stop = stops[int(q[4])]
		if q[5]:
			i.set_meta("left", true)
		i.freeze = true
		add_child(i)
		i.global_transform = q[3]
	_t = 0.0
	return true


# ---------------------------------------------------------------- what has been done

## Something went into the truck, or was tagged.
func took(n: Node) -> void:
	if n.has_meta("elem"):
		var e: Dictionary = n.get_meta("elem")
		if e.got == "" or e.got == "tag":
			e.got = "take"
		if n is TrashItem:
			e.gone = true
	_t = 0.0


func tagged(n: Node) -> void:
	if n.has_meta("elem"):
		var e: Dictionary = n.get_meta("elem")
		if e.got == "":
			e.got = "tag"
		else:
			e.late = true
	_t = 0.0


## Back on the verge, on its wheels, near where it was.
func put_back(s: Dictionary, n: Node3D) -> bool:
	if n is TrashCart and (n.hung or n.global_basis.y.y < 0.8):
		return false
	var d: Vector3 = n.global_position - (s.at + s.t * float(s.get("slid", 0.0)))
	# One that was behind a parked car is left clear of it.
	return d.dot(s.r) > -0.45 and absf(d.dot(s.t)) < (8.0 if s.blocked != "" else 5.0) and d.dot(s.r) < 4.0


func waiting(s: Dictionary) -> Array:
	return s.elems.filter(func(e: Dictionary) -> bool: return e.want != "leave" and e.got == "")


func _judge(s: Dictionary) -> void:
	if not waiting(s).is_empty():
		return
	for e: Dictionary in s.elems:
		if e.what == "cart" and is_instance_valid(e.node) and e.got == "take" and not put_back(s, e.node):
			return
		if e.what == "dumpster" and is_instance_valid(e.node) and e.node.ridden:
			return
	if litter(s.at + s.t * float(s.get("slid", 0.0)), 9.0).any(func(i: TrashItem) -> bool: return i.stop == s):
		return
	s.done = true
	s.missed = false                   # they went back for it
	stop_done.emit(s)


## Loose things from carts lying near a place, that nobody has picked up.
func litter(at: Vector3, far: float) -> Array:
	return get_children().filter(func(n: Node) -> bool: return n is TrashItem and not n.has_meta("elem") and n.global_position.distance_to(at) < far and not n.is_queued_for_deletion())


## The next stop to work, in the order of the round.
func next() -> Dictionary:
	for s in stops:
		if not s.done and not s.missed:
			return s
	return {}


func finished() -> bool:
	return next().is_empty()


func count(what: String) -> int:
	return stops.filter(func(s: Dictionary) -> bool: return s[what]).size()


## Where the truck should stand for a stop: a rear loader just past it, a side loader with its arm at the cart, a front
## loader back from it.
func stand(s: Dictionary, t: TrashTruck) -> Dictionary:
	if s.has("yard"):
		return {"at": s.at - s.t * (float(t.p.l) + 5.5), "heading": s.t}
	var kerb := _kerb(s.edge)
	var along := {"rear": float(t.p.l) + 2.4, "side": -1.65, "front": -float(t.p.l) - 5.5}[t.p.type] as float
	if t.p.type == "side" and not waiting(s).is_empty():
		along += float(waiting(s)[0].along)
	var a: float = s.along + (s.get("slid", 0.0) + along) * (1.0 if s.ahead else -1.0)
	var hold := func(x: float) -> float: return clampf(x, 0.5, float(net.edges[s.edge].len) - 0.5)
	var off := kerb - (1.48 if t.p.type != "front" else 1.02)
	var q := spot(s.edge, s.ahead, hold.call(a), off)
	for go in 2:
		if t.p.type == "side" and not waiting(s).is_empty() and is_instance_valid(waiting(s)[0].get("node")):
			# In a bend the verge is longer or shorter than the street: the arm has to stand level with the cart itself.
			var to: Vector3 = waiting(s)[0].node.global_position
			for i in 3:
				a += ((to - q.at).dot(q.heading) - 1.65) * (1.0 if s.ahead else -1.0)
				q = spot(s.edge, s.ahead, hold.call(a), off)
		# Out in the lane where a parked car is in the way.
		if not is_instance_valid(s.get("car")) or absf(((s.car as Node3D).global_position - q.at).dot(s.t)) > float(t.p.l) + float(Vehicles.LENGTH[s.blocked]) / 2.0 + 0.2:
			break
		off = kerb + 0.6 - 1.62 - 0.93 - float(t.p.w) - 0.25
		q = spot(s.edge, s.ahead, hold.call(a), off)
	return q
