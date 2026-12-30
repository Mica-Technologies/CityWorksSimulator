extends Node3D
## The cones round the bucket truck, at real junctions and in real streets, without a window or the city around them:
##   godot --headless --path game res://scenes/bucket_test.tscn -- --test [--map=mesaquieta]
## The truck is left on the near side, on the far side, in a lane, in the middle of the junction and out in the block. No
## cone may stand in a lane that is open; at least one way stays open in each direction where there is room; no car
## drives through a cone, and nobody waits for ever.
##   --part=lay      only what is laid, at every signal
##   --part=reach    the bucket sent up from there to a signal head that hangs over the road: nobody drives under it
##   --part=drive    only the traffic: --sites= how many signals, --minutes= at each
##   --half=0        every other one of those places, and --half=1 the rest
##   --old           scores the fixed row of cones that there was before
##   --at=, --case=  only the signals and the places with this in their name; --say lists each, and with --trace=hits
##                   what a car did before it went through one

const LANE := 1.42                   # half of the narrowest lane, less a hand's width: a cone nearer to its middle stands in it
const JAM := 240.0                   # seconds in one place

class Flat extends World:
	func ground(_p: Vector3, y := 0.0, _top := 300.0) -> float:
		return y

var fails := 0
var checks := 0
var net: Dictionary
var signals: Signals
var traffic: Traffic
var truck: Truck
var old := false
var _cones: Array = []               # that stand now
var _shut := {}
var _crossed := 0                    # crosswalks that the truck stood in, and those of them that were open
var _open := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	GameState.automated = true
	old = GameState.args.has("old")
	net = Streets.read(Maps.find(GameState.map_id).dir)
	signals = Signals.new()
	add_child(signals)
	signals.setup(net, 36000.0)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(net, signals)
	signals.set_process(false)
	traffic.set_process(false)
	var world := Flat.new()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	world.net = net
	truck = Truck.new()
	truck.world = world
	truck.traffic = traffic
	add_child(truck)
	truck.process_mode = Node.PROCESS_MODE_DISABLED
	var part: String = GameState.args.get("part", "")
	if part in ["", "lay"]:
		_lay_all()
	if part in ["", "reach"]:
		await _reach_all()
	if part in ["", "drive"]:
		await _drive_all()
	print("%s, %s: %d checks, %d failed" % [GameState.map_id, "the row there was" if old else "the cones as they are", checks, fails])
	truck.set_cones(false)
	world.free()
	get_tree().quit(1 if fails > 0 else 0)


# ---------------------------------------------------------------- where it stands

## [name, place, way] round a signal.
func _places(s: SignalSite) -> Array:
	var out := []
	var beacon := Hybrid.is_one(s.d)
	var node: Array = s.d.p if beacon else net.nodes[int(s.d.node)].p
	for i in s.approaches.size():
		var a: Dictionary = s.approaches[i]
		var h := Vector3(a.heading[0], 0, a.heading[1]).normalized()
		var r := Vector3(-h.z, 0, h.x)
		var stop := Vector3(a.stop[0], a.stop[1], a.stop[2])
		var lanes: Array = _beside(s, h) if beacon else a.lanes
		var os: Array = lanes.map(func(l: Dictionary) -> float: return l.o)
		var hi: float = os.max()
		var lo: float = os.min()
		var ramp: bool = net.edges[traffic.lane(int(lanes[0].id)).edge].cls == "ramp"
		var way := "%s%s, %d lanes" % [a.bound, " off a ramp" if ramp else "", lanes.size()]
		out.append(["near side, " + way, stop + r * (hi + 1.4) - h * 13.0, h])
		if i == 0 or ramp:
			out.append(["in the lane, " + way, stop + r * hi - h * 11.0, h])
			out.append(["over the crosswalk, " + way, stop + r * hi + h * 2.5, h])
			out.append(["in the left lane, " + way, stop + r * lo - h * 11.0, h])
			out.append(["middle, " + way, Vector3(node[0], node[1], node[2]) + r * 0.8, h])
			out.append(["aslant in the middle, " + way, Vector3(node[0], node[1], node[2]) + r * 3.0 - h * 3.0, (h + r * 0.6).normalized()])
		# Beyond a beacon the same street goes on.
		for x: Dictionary in lanes if not beacon else []:
			var on := traffic.lane(int(x.id)).next.filter(func(w: Dictionary) -> bool: return w.mv == "T")
			if (i == 0 or i == 1) and not on.is_empty():
				var l := traffic.lane(on[0].to)
				while l.right >= 0:
					l = traffic.lane(l.right)
				if l.length > 40.0:
					var q: Array = Traffic.along(l.pts, l.cum, 14.0)
					var f := Vector3(q[1].x, 0, q[1].z).normalized()
					out.append(["far side, " + way, q[0] + Vector3(-f.z, 0, f.x) * 1.4, f])
					break
	return out


## The lanes past a beacon in the middle of a block that go this way, and how far each is from the middle of the street.
func _beside(s: SignalSite, h: Vector3) -> Array:
	var out := []
	var on: int = net.midblock.filter(func(q: Dictionary) -> bool: return int(q.id) == int(s.d.crossing))[0].e
	for k in 2:
		for id: int in traffic._of_edge.get(on * 2 + k, []):
			var l := traffic.lane(id)
			var best: Array = []
			for i in int(l.length):
				var p: Array = Traffic.along(l.pts, l.cum, float(i))
				if best.is_empty() or p[0].distance_squared_to(s.at) < best[0].distance_squared_to(s.at):
					best = p
			if best[1].dot(h) > 0.5:
				out.append({"id": id, "o": (best[0] - s.at).dot(Vector3(-h.z, 0, h.x))})
	return out


## Out in the block, as at a pole or a manhole: one street of each class.
func _blocks() -> Array:
	var out := []
	var had := {}
	for i in net.edges.size():
		var e: Dictionary = net.edges[(i * 389) % net.edges.size()]
		var k: int = (i * 389) % net.edges.size()
		var kind := "%s %d" % [e.cls, int(e.n)]
		if e.cls in ["alley"] or had.get(kind, 0) >= 3 or float(e.len) < 170.0:
			continue
		had[kind] = had.get(kind, 0) + 1
		var side := 1.0 if had[kind] % 2 else -1.0
		var p: Array = TrashRoute.on(e, float(e.len) / 2.0)
		var id := FlagZone.lane_on(traffic, k, side, Vector3(p[0].x, 0, p[0].y))
		if id < 0:
			id = FlagZone.lane_on(traffic, k, -side, Vector3(p[0].x, 0, p[0].y))
		var l := traffic.lane(id)
		while l.right >= 0 and not net.lanes[l.right].turn:
			l = traffic.lane(l.right)
		var q: Array = Traffic.along(l.pts, l.cum, l.length * 0.5)
		var f := Vector3(q[1].x, 0, q[1].z).normalized()
		out.append(["at the curb of %s, a %s street" % [e.name, kind], q[0] + Vector3(-f.z, 0, f.x) * 1.5, f])
		out.append(["in the lane of %s, a %s street" % [e.name, kind], q[0], f])
	return out


func _asked(name_: String) -> bool:
	return not GameState.args.has("case") or name_.contains(GameState.args.case)


func _park(at: Vector3, way: Vector3) -> void:
	truck.set_cones(false)
	_clear_old()
	truck.global_position = at
	truck._basis_y = atan2(-way.x, -way.z)
	truck.global_basis = Basis(Vector3.UP, truck._basis_y)
	_cones = []
	if old:
		_old_row(at, way)
	else:
		truck.set_cones(true)


func _clear_old() -> void:
	for id: int in _shut:
		traffic.closed.erase(id)
	_shut.clear()


## What was there before: twelve cones in the truck's own frame, and the lane under it closed.
func _old_row(at: Vector3, way: Vector3) -> void:
	var t := Transform3D(Basis.looking_at(way, Vector3.UP), at)
	for i in 9:
		var z := 5.0 + i * 3.0
		_cones.append(t * Vector3(-1.5 + maxf(0.0, (z - 14.0)) * 0.2, 0, z))
	for z: float in [2.0, -1.5, -5.0]:
		_cones.append(t * Vector3(-1.75, 0, z))
	var best := 2.4
	var id := -1
	var from := 0.0
	for q: Array in traffic._near:
		var l := traffic.lane(q[0])
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(at, l.pts[i], l.pts[i + 1])
			var far := Vector2(p.x - at.x, p.z - at.z).length()
			if far < best:
				best = far
				id = l.id
				from = maxf(4.0, l.cum[i] + l.pts[i].distance_to(p) - 24.0)
	if id >= 0:
		traffic.closed[id] = from
		_shut[id] = true


# ---------------------------------------------------------------- what is laid

func _far(pts: PackedVector3Array, p: Vector3) -> float:
	var out := 1e9
	for i in pts.size() - 1:
		out = minf(out, Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(pts[i].x, pts[i].z), Vector2(pts[i + 1].x, pts[i + 1].z)).distance_to(Vector2(p.x, p.z)))
	return out


## How many cones stand in a lane or on a way that is open, and whether one of the streets here has no way past.
func _look_at(at: Vector3) -> Array:
	var z := truck._cones as BucketZone
	if not old:
		_cones = z.cones + z._waiting
	var inside := {}
	var where := ""
	var streets := {}                    # [street, side] -> open there
	var lanes := {}
	var by := Vector2i(floori(at.x / 200.0), floori(at.z / 200.0))
	for x in range(-1, 2):
		for y in range(-1, 2):
			for e: int in traffic._edges_at.get(by + Vector2i(x, y), []):
				if absf(TrashRoute.beside(net.edges[e], Vector2(at.x, at.z))[1]) > 60.0:
					continue
				for k in 2:
					for id: int in traffic._of_edge.get(e * 2 + k, []):
						lanes[id] = true
	var t := Transform3D(truck.global_basis, at)
	for id: int in lanes:
		var l := traffic.lane(id)
		if l.pts.size() < 2 or absf(Traffic.along(l.pts, l.cum, FlagZone.along(l, at))[0].y - at.y) > 3.5:
			continue
		var near := _far(l.pts, at) < 45.0
		var r: FlagZone.Rule = traffic.rules.get(id)
		if r == null and z and z._next:
			for q in z._next.rules:
				if q.lane == id:
					r = q
		var shut: float = traffic.closed.get(id, INF)
		if near:
			# Whether a car gets by the truck in this lane as it runs now.
			var free := true
			for i in l.pts.size() - 1:
				for m in 4:
					var p := l.pts[i].lerp(l.pts[i + 1], m / 4.0)
					if r and r.flagged:
						continue
					var to := t.affine_inverse() * p
					if absf(to.x) < 1.1 + 0.95 and absf(to.z) < 3.6 + 0.95:
						free = false
			var key := [l.edge, float(net.lanes[id].dir) > 0.0]
			streets[key] = streets.get(key, false) or free and shut == INF and (l.next.is_empty() or l.next.any(func(w: Dictionary) -> bool: return not traffic.shut(w)))
		for c: Vector3 in _cones:
			var s := FlagZone.along(l, c)
			if s > shut + 1.0 or shut < 5.0 or net.lanes[id].turn and s < l.starts + 12.0:
				continue
			var q: Array = Traffic.along(l.pts, l.cum, s)
			var x: float = (c - q[0]).dot(Vector3(-q[1].z, 0, q[1].x).normalized())
			if r and r.lane == id and r.flagged:
				x -= r.lat * (smoothstep(r.a, r.a + 8.0, s) if r.a > 0.0 else 1.0) * (1.0 - smoothstep(r.b, r.b + 8.0, s))
			if absf(x) < LANE and absf((c - q[0]).dot(q[1])) < 0.5:
				inside[c] = true
				where = "lane %d at %.0f, %.2f over" % [id, s, x]
		for w: Dictionary in l.next:
			if traffic.shut(w) or shut < l.length - 60.0 and shut < INF or not near:
				continue
			if z and z.ways.has(w.id) and z.ways[w.id].swings:
				# Over to the side at its end, into a lane that is shared.
				for c: Vector3 in _cones:
					if z.ways[w.id].off(Vector2(c.x, c.z)) < LANE:
						inside[c] = true
						where = "way %s %s, as it swings" % [w.mv, w.id]
				continue
			for c: Vector3 in _cones:
				if _far(w.pts, c) < LANE:
					inside[c] = true
					where = "way %s %s, %.2f" % [w.mv, w.id, _far(w.pts, c)]
	# Nobody walks over a crosswalk that the truck stands in.
	for s in signals.sites:
		if s.at.distance_to(at) > 60.0:
			continue
		for w: Dictionary in s.d.crosswalks:
			var a := Vector3(w.a[0], w.a[1], w.a[2])
			var b := Vector3(w.b[0], w.b[1], w.b[2])
			var on := range(33).any(func(i: int) -> bool:
				var to := t.affine_inverse() * a.lerp(b, i / 32.0)
				return absf(to.x) < 1.1 and absf(to.z) < 3.6)
			_crossed += int(on)
			_open += int(on and not traffic.walks.values().any(func(q: Array) -> bool: return q.size() > 3 and is_same(q[3], w)))
	return [inside.size(), streets.values().count(false), where]


## The cones and the ways that are open, by the lane the truck stands nearest to: how far along and how far to its right.
func _draw_it(z: BucketZone) -> void:
	var own: BucketZone.Way = null
	for w: BucketZone.Way in z.ways.values():
		if w.link.is_empty() and (own == null or w.gap < own.gap):
			own = w
	var l := traffic.lane(own.id)
	var at := func(p: Vector3) -> String:
		var s := FlagZone.along(l, p)
		var q: Array = Traffic.along(l.pts, l.cum, s)
		return "%.0f/%.1f" % [s, (p - q[0]).dot(Vector3(-q[1].z, 0, q[1].x))]
	print("    truck at %s in lane %d of %.0f m" % [at.call(truck.global_position), own.id, l.length])
	print("    cones ", _cones.map(func(p: Vector3) -> String: return at.call(p)))
	if z._next:
		for r in z._next.rules:
			print("    rule for lane %d: waits at %.0f, over by %.1f from %.0f to %.0f, out at %.0f" % [r.lane, r.hold, r.lat, r.a, r.b, r.out])
	for w: BucketZone.Way in z.ways.values():
		if not w.open or w.bent() or w.gap < BucketZone.NEED:
			var most := 0.0
			for x in w.dx:
				most = x if absf(x) > absf(most) else most
			print("    %s %s: %s" % ["lane" if w.id >= 0 else "way " + w.mv, w.key, "led %.1f over" % most if w.open else "shut"])


func _lay_all() -> void:
	var cones := 0
	var wrong := 0
	var set_ := 0
	var with := 0
	var shut := 0
	var few := 0
	var how := {}
	var took := []
	var told := []
	var only: String = GameState.args.get("at", "")
	var groups := []
	for s: SignalSite in signals.sites:
		groups.append([s.d.name, s.at, _places(s)])
	groups.append(["", Vector3.INF, _blocks()])
	for g: Array in groups:
		if only != "" and not str(g[0]).contains(only):
			continue
		for q: Array in g[2]:
			if not _asked(q[0]):
				continue
			traffic.focus = q[1]
			if g[1] == Vector3.INF or traffic._near.is_empty() or q == g[2][0]:
				traffic._find_near()
			var t0 := Time.get_ticks_usec()
			_park(q[1], q[2])
			took.append(Time.get_ticks_usec() - t0)
			var r := _look_at(q[1])
			set_ += 1
			cones += _cones.size()
			wrong += r[0]
			with += int(r[0] > 0)
			var z := truck._cones as BucketZone
			var tight: bool = z != null and (z.how.has("tight") or z.how.has("ahead"))   # the player is told
			var what := " ".join(z.how.keys()) if z else "row"
			how[what] = how.get(what, 0) + 1
			few += int(tight)
			shut += int(r[1] > 0)
			if not old and (r[0] > 0 and not (z and z.how.has("tight")) or r[1] > 0 and not tight):
				told.append("%s, %s (%s): %d cones in %s, %d directions shut" % [g[0], q[0], what, r[0], r[2], r[1]])
			if GameState.args.has("draw") and z:
				_draw_it(z)
			if GameState.args.has("say"):
				print("  %s, %s: %s, %d cones, %d in the way %s, %d directions shut, closed %s" % [g[0], q[0], what, _cones.size(), r[0], r[2], r[1], traffic.closed])
	truck.set_cones(false)
	_clear_old()
	took.sort()
	print("  laid %d times: %d cones, %d of them in an open lane, at %d places; %d places with a direction shut; it took %.1f ms, and one in a hundred over %.1f" % [set_, cones, wrong, with, shut, took[took.size() / 2] / 1000.0, took[took.size() * 99 / 100] / 1000.0])
	var names := how.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return how[a] > how[b])
	print("  ", ", ".join(names.map(func(k: String) -> String: return "%s %d" % [k, how[k]])))
	check(set_ > 0 and told.is_empty() and (not old or wrong == 0), "no cone in an open lane, and a way each way: %d of %d places are not so: %s" % [told.size() if not old else with, set_, "\n        ".join(told.slice(0, int(GameState.args.get("list", 25))))])
	check(old or only != "" or few < set_ * 0.15, "there is no room past the truck in few places: %d of %d" % [few, set_])
	print("  the truck stood in %d crosswalks, %d of them open to walkers" % [_crossed, _open])
	check(_open == 0, "a crosswalk with the truck in it is closed")
	check(traffic.walks.is_empty() and traffic.closed.is_empty() and traffic.laid.is_empty() and traffic.rules.is_empty(), "picked up again, the streets are as they were")


# ---------------------------------------------------------------- the bucket up over the road

## Where the bucket goes for each head on an arm that the boom reaches from there.
func _heads(s: SignalSite) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for q: Dictionary in s.d.heads:
		if q.mount in ["span", "post"] or q.get("arm", -1) == null or not q.has("u"):
			continue
		var p: Dictionary = s.d.poles[int(q.pole)]
		var a: Dictionary = p.arms[int(q.arm)]
		var at := Vector3(p.p[0], p.p[1], p.p[2]) + Vector3(a.dir[0], 0, a.dir[1]) * float(q.u) + Vector3(0, a.y, 0)
		if truck.can_reach(at):
			out.append(at - Vector3(q.h[0], 0, q.h[1]) * 1.25 - Vector3(0, 1.3, 0))
	return out


## Lanes and ways that are open and have cars drive under the bucket or the boom.
func _under(up: Vector3) -> Array:
	var out := []
	var z := truck._cones as BucketZone
	var foot := truck.global_transform * Fleet.FOOT
	var spots := []
	for k in 9:
		var p := foot.lerp(up, k / 8.0)
		var on := truck.global_transform.affine_inverse() * p
		if absf(on.x) > 1.1 or absf(on.z) > 3.6:
			spots.append(Vector3(p.x, truck.global_position.y, p.z))
	for w: BucketZone.Way in z.ways.values():
		if not w.link.is_empty():
			if not traffic.shut(w.link) and spots.any(func(p: Vector3) -> bool: return (w.off(Vector2(p.x, p.z)) if w.swings else _far(w.link.pts, p)) < 1.3) and not traffic.closed.get(int(w.link.from), INF) < traffic.lane(w.link.from).length - 40.0:
				out.append("way %s %s" % [w.mv, w.key])
			continue
		var l := traffic.lane(w.id)
		var r: FlagZone.Rule = traffic.rules.get(w.id)
		if r == null and z._next:
			for q in z._next.rules:
				if q.lane == w.id:
					r = q
		for p: Vector3 in spots:
			var s := FlagZone.along(l, p)
			if s > traffic.closed.get(w.id, INF) or traffic.closed.get(w.id, INF) < 5.0 or w.turn and s < l.starts:
				continue
			var q: Array = Traffic.along(l.pts, l.cum, s)
			var x: float = (p - q[0]).dot(Vector3(-q[1].z, 0, q[1].x).normalized())
			if r and r.lane == w.id and r.flagged:
				x -= r.lat * (smoothstep(r.a, r.a + 8.0, s) if r.a > 0.0 else 1.0) * (1.0 - smoothstep(r.b, r.b + 8.0, s))
			if absf(x) < 1.3 and absf((p - q[0]).dot(q[1])) < 0.6:
				out.append("lane %d" % w.id)
				break
	return out


## Where the game parks the truck for one of them when it is asked to: at a curb the boom reaches it from.
func _curb(s: SignalSite) -> Array:
	var best := 12.0
	var out := []
	for q: Dictionary in s.d.heads:
		if q.mount in ["span", "post"] or not q.has("u"):
			continue
		var p: Dictionary = s.d.poles[int(q.pole)]
		var a: Dictionary = p.arms[int(q.arm)]
		var at := Vector3(p.p[0], p.p[1], p.p[2]) + Vector3(a.dir[0], 0, a.dir[1]) * float(q.u)
		for k: Array in traffic._near:
			var l := traffic.lane(k[0])
			if l.right >= 0 or net.lanes[l.id].turn or l.pts[0].distance_to(at) > 60.0 and l.pts[-1].distance_to(at) > 60.0:
				continue
			for i in range(6, int(l.length) - 6, 2):
				if i > 60 and i < l.length - 60.0:
					continue
				var on: Array = Traffic.along(l.pts, l.cum, i)
				var f := Vector3(on[1].x, 0, on[1].z).normalized()
				var spot: Vector3 = on[0] + Vector3(-f.z, 0, f.x) * 1.4
				var far := Vector2(spot.x - at.x, spot.z - at.z).length()
				if far < best and absf(spot.y - at.y) < 4.0:
					best = far
					out = [["at the curb it is reached from, ", spot, f]]
	return out


func _reach_all() -> void:
	var up := 0
	var anew := 0
	var under := 0
	var wrong := 0
	var said := 0
	var how := {}
	var curb := [0, 0, 0]                # from there: how often, with a direction that has to turn off, and with cars still under it
	var told := []
	var best := {"n": 0, "none": 0, "ahead": 0, "tight": 0, "led": 0, "ms": 0, "most": 0, "wrong": [], "never": []}
	var only: String = GameState.args.get("at", "")
	for s: SignalSite in signals.sites:
		if only != "" and not str(s.d.name).contains(only):
			continue
		var first := true
		traffic.focus = s.at
		traffic._find_near()
		for q: Array in _curb(s) + _places(s):
			if not _asked(q[0]):
				continue
			traffic.focus = q[1]
			if first:
				traffic._find_near()
				first = false
			_park(q[1], q[2])
			var heads := _heads(s)
			if heads.is_empty():
				continue
			var to: Vector3 = heads[up % heads.size()]
			var was := truck._cones
			var z0 := was as BucketZone
			var before := " ".join(z0.how.keys())
			var lost: bool = z0.how.has("ahead") or z0.how.has("tight")
			up += 1
			under += int(not _under(to).is_empty())
			truck._goes_over(to)
			var z := truck._cones as BucketZone
			anew += int(z != was)
			var r := _look_at(q[1])
			var left := _under(to)
			var tells: bool = z._below or z.how.has("tight")
			said += int(tells or z.how.has("ahead") and not lost)
			if str(q[0]).begins_with("at the curb"):
				curb[0] += 1
				curb[1] += int(z.how.has("ahead"))
				curb[2] += int(tells)
				await _picked(s, to, best)
			var what := " ".join(z.how.keys()) + (" below" if z._below else "") if z != was else "as it was"
			how[what] = how.get(what, 0) + 1
			if r[0] > 0 and not z.how.has("tight") or not left.is_empty() and not tells or r[1] > 0 and not tells and not z.how.has("ahead"):
				wrong += 1
				told.append("%s, %s (%s, before %s): %d cones in %s, %d directions shut, under it %s" % [s.d.name, q[0], what, before, r[0], r[2], r[1], left])
			if GameState.args.has("say"):
				print("  %s, %s: %s, then %s, under it %s" % [s.d.name, q[0], before, what, left])
			if GameState.args.has("draw") and (GameState.args.draw != "bad" or r[0] > 0 or not left.is_empty() and not tells):
				print("    ", s.d.name, ", ", q[0], " ", _cones.filter(func(p: Vector3) -> bool: return str(r[2]).contains("lane") and _far(traffic.lane(int(str(r[2]).get_slice(" ", 1))).pts, p) < 1.5).map(func(p: Vector3) -> Vector3: return (truck.global_transform.affine_inverse() * p).snappedf(0.1)))
				print("    bucket %s from the truck" % (truck.global_transform.affine_inverse() * to).snappedf(0.1))
				_draw_it(z)
	truck.set_cones(false)
	print("  the bucket went up %d times, %d of them over cars; laid anew %d times; the player is told of something %d times" % [up, under, anew, said])
	print("  from the nearest curb %d times: a direction has to turn off %d times, cars still go under it %d times" % curb)
	print("  from where the game brings the truck %d times: nowhere to stand %d, flaggers or turns %d, a direction has to turn off %d, cars still go under it %d; found in %d ms, at most %d" % [best.n, best.none, best.led, best.ahead, best.tight, best.ms / maxi(1, best.n), best.most])
	# Over the center line of a street with two lanes the boom is in the way of both, wherever the truck stands.
	check(best.none == 0 and (only != "" or best.tight <= best.n / 50), "all but at a few signals there is a place where nobody has to drive under the bucket: not at %s" % [", ".join(best.never)])
	check(best.wrong.is_empty(), "what the game thought of the place is what comes of it: %s" % ["\n        ".join(best.wrong.slice(0, 20))])
	var names := how.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return how[a] > how[b])
	print("  ", ", ".join(names.map(func(k: String) -> String: return "%s %d" % [k, how[k]])))
	check(up > 0 and told.is_empty(), "nobody drives under the bucket: %d of %d are not so: %s" % [wrong, up, "\n        ".join(told.slice(0, int(GameState.args.get("list", 25))))])
	check(traffic.walks.is_empty() and traffic.closed.is_empty() and traffic.laid.is_empty() and traffic.rules.is_empty(), "picked up again, the streets are as they were")


## The same head from where the game leaves the truck. Nothing but the streets is known here: no parked car, tree or post.
func _picked(s: SignalSite, high: Vector3, best: Dictionary) -> void:
	truck.set_cones(false)
	var from := Time.get_ticks_msec()
	var q := await BucketSpot.find(truck, high, high)
	var ms := Time.get_ticks_msec() - from
	best.n += 1
	best.ms += ms
	best.most = maxi(best.most, ms)
	if q.is_empty():
		best.none += 1
		return
	_park(q[0], q[1])
	truck._goes_over(high)
	var z := truck._cones as BucketZone
	var tells: bool = z._below or z.how.has("tight")
	best.led += int(z.how.has("flag") or z.how.has("turns"))
	best.ahead += int(z.how.has("ahead"))
	best.tight += int(tells)
	if tells:
		best.never.append(s.d.name)
	if GameState.args.has("say"):
		print("  %s, picked: %s, %.0f m away%s" % [s.d.name, " ".join(z.how.keys()), Vector2(q[0].x - high.x, q[0].z - high.z).length(), ", cars under it" if tells else ""])
	if tells != (q[2] == "tight") or not tells and not _under(high).is_empty():
		best.wrong.append("%s: thought %s, is %s, under it %s" % [s.d.name, q[2], " ".join(z.how.keys()), _under(high)])


# ---------------------------------------------------------------- the traffic past it

func _drive_all() -> void:
	var sites := int(GameState.args.get("sites", 6))
	var minutes := float(GameState.args.get("minutes", 4))
	var only: String = GameState.args.get("at", "")
	var places := []
	var named := signals.sites.filter(func(s: SignalSite) -> bool: return only == "" or str(s.d.name).contains(only))
	for i in mini(sites, named.size()):
		var s: SignalSite = named[(i * 37) % named.size()]
		var l := _places(s)
		# Another way of standing there at each, and a few at every one.
		var some := {}
		for q: Array in l:
			var kind := str(q[0]).get_slice(",", 0)
			if not some.has(kind):
				some[kind] = [s.d.name] + q
		places.append_array(some.values())
	if only == "":
		for q: Array in _blocks().filter(func(b: Array) -> bool: return str(b[0]).begins_with("in the lane")):
			places.append([""] + q)
	places = places.filter(func(q: Array) -> bool: return _asked(q[1]))
	if GameState.args.has("half"):
		places = range(places.size()).filter(func(i: int) -> bool: return i % 2 == int(GameState.args.half)).map(func(i: int) -> Array: return places[i])
	var through := 0
	var jams := 0
	var bad := []
	var stuck := []
	for i in places.size():
		var q: Array = places[i]
		var r := _drive(q, hash(str(q[0]) + str(q[1])) % 100000, minutes)
		through += r[0]
		jams += r[1]
		if r[0] > 0:
			bad.append("%s %s: %d" % [q[0], q[1], r[0]])
		if r[1] > 0:
			stuck.append("%s %s: %d for %.0f s" % [q[0], q[1], r[1], r[2]])
		print("  %s %s: %s, %d came by, %d went through a cone, the longest wait %.0f s%s" % [q[0], q[1], r[4], r[3], r[0], r[2], ", %d cones never put down" % r[5] if r[5] > 0 else ""])
		if i % 4 == 0:
			await get_tree().process_frame
	print("  %d places, %.0f minutes at each: %d times through a cone, %d stood for more than %.0f s" % [places.size(), minutes, through, jams, JAM])
	check(bad.is_empty(), "nobody drives through a cone: %s" % "; ".join(bad.slice(0, 20)))
	check(stuck.is_empty(), "nobody waits for ever: %s" % "; ".join(stuck.slice(0, 20)))


## [times a car went through a cone, how many stood too long, the longest wait, how many came by, how it was laid, cones that never came]
func _drive(q: Array, seed_: int, minutes: float) -> Array:
	truck.set_cones(false)
	_clear_old()
	var at: Vector3 = q[2]
	Dice.again(seed_ + 1)
	traffic.obstacles = []
	traffic.focus = at
	traffic.hour = 17.0
	traffic._rng.seed = seed_ + 1
	signals.awake.clear()
	for s in signals.sites:
		if s.at.distance_to(at) < 450.0:
			signals.awake.append(s)
	traffic.populate()
	for i in 150:
		_tick(i, [])
	traffic.make_room(at, q[3], 5.0)
	_park(at, q[3])
	var z := truck._cones as BucketZone
	var stands := []
	for x: float in Traffic.spread(3.6):
		stands.append([truck.global_transform * Vector3(0, 0, x), 1.25, true])
	var hits := {}
	var by := {}
	var long := 0.0
	var jam := {}
	var been := {}
	var signal_: Array = signals.sites.filter(func(s: SignalSite) -> bool: return str(s.d.name) == str(q[0]))
	var heads: Array[Vector3] = []
	if z and not signal_.is_empty():
		heads = _heads(signal_[0])
	for i in int(minutes * 60.0 / Traffic.STEP):
		if i == 450 and not heads.is_empty():
			# Half a minute later somebody goes up.
			truck._goes_over(heads[seed_ % heads.size()])
			z = truck._cones as BucketZone
		if z and z._timer and i % 4 == 0:
			z._look()
		if z and z.is_processing():
			z._process(Traffic.STEP)
		_tick(i, stands + truck.cones_out())
		var cones: Array = z.cones if z else _cones
		for c in traffic.cars:
			var far := c.pos.distance_to(at)
			if far > 90.0:
				continue
			by[c.uid] = true
			if GameState.args.get("trace", "") == "hits" and i % 8 == 0:
				if not been.has(c.uid):
					been[c.uid] = []
				been[c.uid].append("%.1f s %s" % [i * Traffic.STEP, _how(c)])
				if been[c.uid].size() > 40:
					been[c.uid].pop_front()
			if c.stopped > long:
				long = c.stopped
			if GameState.args.has("trace") and c.stopped > 60.0 and i % 300 == 0:
				print("       %d s, waits: %s" % [i * Traffic.STEP, _how(c)])
			if c.stopped > JAM and not jam.has(c.uid):
				jam[c.uid] = true
				if GameState.args.has("say"):
					print("     stuck: %s" % _how(c))
			if GameState.args.get("trace", "") == "all" and far < 45.0 and absf(c.lat) > 1.0 and i % 15 == 0:
				print("       %d s: %s" % [i * Traffic.STEP, _how(c)])
			if far > 60.0 and old:
				continue
			for p: Vector3 in cones:
				var to := p - c.pos
				if absf(to.x) < 8.0 and absf(to.z) < 8.0 and absf(to.y) < 3.0 and absf(to.dot(c.dir)) < c.length * 0.5 and absf(to.dot(Vector3(-c.dir.z, 0, c.dir.x))) < (1.15 if c.length > 7.0 else 0.92) + 0.06:
					if not hits.has([c.uid, p]):
						hits[[c.uid, p]] = true
						if GameState.args.has("say"):
							print("     at %.0f s through a cone: %s, %.2f over, cone %s from the truck" % [i * Traffic.STEP, _how(c), to.dot(Vector3(-c.dir.z, 0, c.dir.x)), (p - at).snappedf(0.1)])
							for w: String in been.get(c.uid, []):
								print("         ", w)
							been.erase(c.uid)
	var left := z._waiting.size() if z else 0
	return [hits.size(), jam.size(), long, by.size(), " ".join(z.how.keys()) + (", up over the road" if z and z._boxes.size() > 1 else "") if z else "row", left]


func _how(c: Traffic.Car) -> String:
	return "%s %d %s at %.1f of %.1f, %.1f m/s, %.1f over (%.1f)%s, wants %s, still for %.0f s" % [c.kind, c.uid, "lane %d" % c.lane if c.link.is_empty() else "way %s %s" % [c.link.mv, c.link.id], c.s, traffic.lane(c.lane).length if c.link.is_empty() else c.link.length, c.v, c.lat, c.dodge, " held" if c.held else "", traffic.lane(c.lane).next[c.want].id if c.link.is_empty() and c.want >= 0 and c.want < traffic.lane(c.lane).next.size() else "-", c.stopped]


func _tick(i: int, stands: Array) -> void:
	if i * 10 / 15 != (i - 1) * 10 / 15 or i == 0:
		signals.step()
	traffic.obstacles = stands
	traffic._step()
