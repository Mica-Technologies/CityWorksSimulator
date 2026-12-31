class_name PavingTrade
extends StreetCrew
## A paving company in the industrial quarter: whole lanes milled and laid again with the big machines, and the
## small work between: potholes, trench patches, cracks and sunken manholes. Hot mix does not wait. What is not
## rolled while it is hot never gets tight, and comes up again in its second winter.

const LOCAL := ["local", "collector", "side", "minor", "industrial"]
const HOLES := {
	"pothole": {"size": Vector2(1.1, 1.3), "deep": 0.11, "lifts": 1, "clean": "Blow it out until it's dry", "cut": "Saw the edges square"},
	"trench": {"size": Vector2(1.7, 2.4), "deep": 0.17, "lifts": 2, "clean": "Dig out the cold patch and tamp the gravel", "cut": "Saw a foot back into solid pavement"},
}
## The other forms of the small jobs: see Forms.
const FORMS := {
	"pothole": {
		"soft": ["Pothole that keeps coming back", ["They've filled this one three times since spring, and it's back again.", "It sinks when you step next to it. There's nothing solid under there."], 6, 60],
		"leak": ["Pothole full of water", ["There's a hole full of water in the street, and it hasn't rained all week.", "I watched somebody fill that hole last month. Now there's water running out of it."], -8, -20],
	},
	"trench": {
		"deep": ["Deep trench patch", ["The gas company dug a deep one here, and the patch has dropped three inches.", "There's a dip across the whole lane where they dug. It gets deeper every week."], 12, 160],
	},
	"crack": {
		"wide": ["Cracks, some of them wide", ["Some of these are wide enough to put your thumb in. Sealer alone won't hold in those.", "Seal the block, but look at the wide ones first. They need mix, not sealer."], 6, 50],
	},
}
## How the hole of a form is different from the plain one.
const OTHER := {
	"soft": {"size": Vector2(1.4, 1.6), "deep": 0.14, "base": true, "cut": "Saw it square, back to where it's firm"},
	"leak": {"leak": true, "clean": "Pump the water out"},
	"deep": {"deep": 0.24, "lifts": 3},
}
const WIDE := [1, 3]                 # which cracks are the wide ones
const RISERS := {"riser_10": 1.0, "riser_15": 1.5, "riser_20": 2.0}

var lay: Lay
var rigs := {}                       # kind -> Rig
var riding: Rig = null
var lane := -1
var _dump: LoadTruck
var _dump_s := 0.0
var _dump_to := 0.0
const BEHIND := 25.0                          # the closed lane begins this far before the strip: the truck stands there
const ROOM := [60.0, 60.0]                    # before a small job and after it, for its cones
const AWAY := 24.0                            # how far past the strip the machines and the trucks turn off
var _ways := []                               # the cones that stand, for the cars
var _leaving := []
var _had := {}                                # kind -> the form it had last
var _lines := []                              # where each crack runs


func _init() -> void:
	id = "paving"
	title = "Paving"
	icon = "road"
	group = "Streets and signals"
	company = Maps.agency("paving", "Paving contractor")
	home = Maps.at("paving")
	blurb = "Milling, paving and rolling, and every pothole in between."
	pitch = "Drive the milling machine, the sweeper, the tack truck, the paver and the roller, one after the other, down a lane you have closed. Check the mix when it arrives, and roll it while it's hot. Between the big jobs there are potholes, trenches, cracks and manholes."
	channel = "City works"
	levels = ["Laborer", "Rake hand", "Roller operator", "Screed operator", "Foreman"]
	tools = ["Hands", "", "Thermometer and gauge"]
	vehicle = "truck"
	parts = {
		"hot_mix": ["Hot mix, from the insulated box", 38, 8], "tack_can": ["Tack coat, can and brush", 16, 6], "joint_seal": ["Joint sealer", 22, 6], "crack_seal": ["Rubber crack sealer, block", 19, 10],
		"riser_10": ["Manhole riser, 1 inch", 62, 2], "riser_15": ["Manhole riser, 1 1/2 inch", 66, 2], "riser_20": ["Manhole riser, 2 inch", 71, 2],
		"screed_fuse": ["Fuse, 30 amp", 3, 6], "igniter": ["Screed burner igniter", 58, 2],
	}
	guide = [
		["Stuck?", "Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone.\n\"Skip the drive\" on the Jobs page takes you there. Parts are in the bins on the truck, and {meter} is the thermometer and the gauge. {down} climbs off a machine.\nWhen the paver needs mix, call the asphalt plant: it's under Calls on your phone ({phone}).\nIf you can't get out of a spot, press Esc and choose \"Put me back by the truck\"."],
		["Mill and fill", "The order never changes. Mill off the worn surface. Sweep it until no dust is left. Spray tack coat and let it break, which means it turns from brown to black. Lay the mat. Roll it."],
		["Tack coat", "Tack is the glue between the old pavement and the new. On dust it sticks to the dust. If you pave over it while it's still brown, the mat slides. It breaks in a few minutes on a warm day."],
		["The mix", "It leaves the plant at about 325°F and should reach the paver between 285 and 325. Put the thermometer into every load. Below about 250 it won't get tight no matter how long you roll it, so send it back."],
		["The paver", "Heat the screed before you start, or it drags and tears the mat. Then keep moving, slowly and steadily. Speed tears the mat, and a stop leaves a bump."],
		["Rolling", "Right behind the screed, the mat has about 80 percent of the weight it would have with no air in it. Rolling brings it to between 92 and 97. Every pass over 220°F counts double. Below 175°F all it does is break stones. Keep the drums wet, or they pick up the mat."],
		["The gauge", "Test in at least three places, well apart. Under 92 percent, water gets in. Over 97 there's no room left for the binder on a hot day, and tires leave ruts."],
		["Potholes", "Throw-and-roll lasts a month. Cut square edges into solid pavement, dry it, tack the sides, fill in lifts of three inches or less, compact, and seal the joint. If the bottom is mud, dig it out and tamp in stone first, or the patch goes down with it. If clear water keeps coming back, it's a leak: call the water department and lay a steel plate over the hole."],
		["Cracks", "Blow the crack out until it's dry and clean. The sealer has to be at 380 to 400°F. Any colder and it sits on top and peels off in the first year. In a crack wider than an inch the sealer just runs away. Fill those with hot mix."],
		["Manholes", "After an overlay a manhole sits low, and every wheel drops into it. Lay a straightedge across and measure. The riser has to match to within a quarter inch."],
		["The screed burners", "No heat with gas in the tank means it's electrical. Follow the 12 volts: the battery, the fuse, the igniter. Voltage before the fuse but none after it means the fuse. Voltage at the igniter but no spark means the igniter."],
	]
	remembers = "the engineer remembers"
	idle_reading = "-- °F"
	helper = PavingCoach.new()


func outfit() -> void:
	game.truck.be_van()


func kinds() -> Dictionary:
	return {
		"pothole": ["Pothole", ["It took my wheel off. It was full of water, so you couldn't see it.", "The bus hits it every ten minutes and the whole house shakes."], 40, 240, 0, "Water under the surface, plus a winter"],
		"crack": ["Cracks to seal", ["The city wants the cracks on this block closed before the frost gets into them."], 45, 310, 0, "The surface has shrunk with age"],
		"trench": ["Trench patch", ["The water department dug here in the spring and left a cold patch. It has sunk two inches."], 70, 680, 0, "The backfill settled under a temporary patch"],
		"manhole": ["Low manhole", ["They paved the street and left the manhole down in a hole. Every car goes bang."], 55, 460, 1, "The frame was not raised when the street was paved"],
		"screed_fuse": ["The screed won't heat", ["The burner on number two paver is dead, and we pave at one o'clock."], 40, 260, 1, "The burner's fuse had blown"],
		"screed_igniter": ["The screed won't heat", ["We have gas but no flame on number two paver."], 40, 280, 1, "The igniter gave no spark"],
		"overlay": ["Pave a lane", ["This one gets an inch and a half on top. Sweep it, tack it, lay it, roll it."], 110, 4200, 0, "The surface was worn out"],
		"mill_fill": ["Mill and pave a lane", ["Take off two inches and put two inches back. The city inspector will be there with a gauge."], 150, 6400, 1, "The surface was worn out"],
	}


func forms() -> Dictionary:
	return FORMS


func form() -> String:
	return Forms.of(active, FORMS)


## The hole that is being worked on: its size, and what has to be done to it.
func hole() -> Dictionary:
	return (HOLES[active.kind] as Dictionary).merged(OTHER.get(form(), {}), true)


func alike(kind: String) -> Array:
	return ["screed_fuse", "screed_igniter"] if kind.begins_with("screed") else []


func big() -> bool:
	return not active.is_empty() and active.kind in ["overlay", "mill_fill"]


func phases() -> Array:
	return ["mill", "broom", "tack", "paver", "roller"] if active.kind == "mill_fill" else ["broom", "tack", "paver", "roller"]


func people() -> Array:
	return [["Asphalt plant", "Loads leave at 325°F", func() -> void: call_load()]]


# ---------------------------------------------------------------- where

func _find_place(j: Dictionary) -> void:
	Forms.deal(j, FORMS, _rng, _had)
	if j.kind.begins_with("screed"):
		var b := base()
		if b:
			j.at = b.at(38.0, 0.0, 52.0)
			j.spot = "Our own yard, number two paver"
			j.info.merge({"step": {}})
		return
	var t: Traffic = game.main.traffic
	var from := game.player.global_position if game.started else base().at(40, 0, 40)
	var large: bool = j.kind in ["overlay", "mill_fill"]
	var covers: Array = game.main.world.net.get("water", {}).get("manholes", [])
	var pipes: Array = game.main.world.net.get("water", {}).get("pipes", [])
	for n in 2000:
		var id: int
		var s: float
		var info := {"step": {}}
		if j.kind == "manhole":
			if covers.is_empty():
				return
			var c: Array = covers[_rng.randi() % covers.size()]
			var at := Vector3(c[0], c[1], c[2])
			var found := false
			for q in _lanes_of(int(pipes[int(c[3])].e)):
				var l := t.lane(q)
				var near := _near_on(l, at)
				if near[1] < 1.7 and near[0] > ROOM[0] and near[0] < l.length - ROOM[1] and l.right < 0:
					id = q
					s = near[0]
					info.cover = at
					found = true
					break
			if not found:
				continue
		else:
			id = _rng.randi() % t.net.lanes.size()
			if t.net.lanes[id].turn or t.net.edges[int(t.net.lanes[id].e)].cls not in LOCAL:
				continue
			var l := t.lane(id)
			if l.right >= 0 or l.length < ROOM[0] + ROOM[1] or not l.rail.is_empty():
				continue
			s = _rng.randf_range(ROOM[0], l.length - ROOM[1])
			if large:
				s = _strip_at(l, n < 1200)
				if s < 0.0:
					continue
		var l := t.lane(id)
		var a := Traffic.along(l.pts, l.cum, s - (BEHIND - 5.0 if large else 0.0))
		var p: Vector3 = a[0]
		if n < 300 and (p.distance_to(from) > 3400.0 or p.distance_to(from) < 60.0) or open.any(func(o: Dictionary) -> bool: return o.at.distance_to(p) < 150.0):
			continue
		if not large and not _has_room(l, s, 10.0 if j.kind == "crack" else 5.0):
			continue
		if large and covers.any(func(c: Array) -> bool: return absf(c[0] - p.x) < 70.0 and absf(c[2] - p.z) < 70.0 and _on_strip(l, Vector3(c[0], c[1], c[2]), s)):
			continue
		j.at = p
		j.spot = str(t.net.edges[l.edge].name)
		info.merge({"lane": id, "s": s})
		j.info.merge(info, true)
		return


## Where on a lane a strip can begin, with the signs, the tapers and the two flaggers on the same street; or -1.
func _strip_at(l: Traffic.Lane, buffer: bool) -> float:
	var t: Traffic = game.main.traffic
	var e: Dictionary = t.net.edges[l.edge]
	if e.get("oneway", false) or l.left >= 0 or t.lane(l.id).right >= 0:
		return -1.0
	var g := _closure(e, 1.0, INF if buffer else 0.0)
	if not buffer:
		g.buffer = 15.0
	var lo := ZonePlan.before(g)
	var hi := float(e.len) - ZonePlan.after(g)
	if hi < lo:
		return -1.0
	var side := 1.0 if float(t.net.lanes[l.id].dir) <= 0.0 else -1.0
	var u := _rng.randf_range(lo, hi)
	var p: Array = TrashRoute.on(e, u if side > 0.0 else float(e.len) - u)
	g = _closure(e, 1.0, u)
	if ZoneStreet.of(t.net, l.edge).refuses(g, u if side > 0.0 else float(e.len) - u, side, ZoneStreet.stops(game.main.world.info.dir)) != "":
		return -1.0
	return FlagZone.along(l, Vector3(p[0].x, 0, p[0].y)) + BEHIND


## Whether the signs and cones of a small job fit there, with the truck on either side of it.
func _has_room(l: Traffic.Lane, s: float, half: float) -> bool:
	var t: Traffic = game.main.traffic
	var e: Dictionary = t.net.edges[l.edge]
	var side := 1.0 if float(t.net.lanes[l.id].dir) <= 0.0 else -1.0
	var p: Vector3 = Traffic.along(l.pts, l.cum, s - half - 9.0)[0]
	var g := _small(e, half * 2.0 + 18.0)
	return ZoneStreet.of(t.net, l.edge).refuses(g, float(TrashRoute.beside(e, Vector2(p.x, p.z))[0]), side, ZoneStreet.stops(game.main.world.info.dir)) == ""


func _lanes_of(edge: int) -> Array:
	var out := []
	var t: Traffic = game.main.traffic
	for side in 2:
		for i: int in t._of_edge.get(edge * 2 + side, []):
			if not t.net.lanes[i].turn:
				out.append(i)
	out.sort()
	return out


## [how far along the lane a place is, how far off its middle].
func _near_on(l: Traffic.Lane, p: Vector3) -> Array:
	var best := [0.0, INF]
	for i in l.pts.size() - 1:
		var q := Geometry3D.get_closest_point_to_segment(p, l.pts[i], l.pts[i + 1])
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < best[1]:
			best = [l.cum[i] + l.pts[i].distance_to(q), d]
	return best


func _on_strip(l: Traffic.Lane, p: Vector3, s: float) -> bool:
	var q := _near_on(l, p)
	return q[1] < 2.2 and q[0] > s - 1.0 and q[0] < s + Lay.LONG + 1.0


# ---------------------------------------------------------------- the scene

func _set_the_scene() -> void:
	at_job = false
	active.info.step = {}
	active.info.tests = []


func _clear_the_scene() -> void:
	if riding:
		get_off()
	for r: Rig in rigs.values() + _leaving:
		r.queue_free()
	rigs.clear()
	_leaving.clear()
	for n: Node in [lay, _dump]:
		if n:
			n.queue_free()
	lay = null
	_dump = null
	_tidy()
	lane = -1
	if game.truck.zone_maker.is_valid():
		game.truck.zone_maker = Callable()
		if game.truck.cones:
			game.truck.set_cones(false)


func _build() -> void:
	at_job = true
	var i: Dictionary = active.info
	if active.kind.begins_with("screed"):
		_yard()
		return
	var l: Traffic.Lane = game.main.traffic.lane(i.lane)
	lane = i.lane
	var a := Traffic.along(l.pts, l.cum, i.s)
	i.at = _drop(a[0])
	i.dir = Vector3(a[1].x, 0, a[1].z).normalized()
	match active.kind:
		"overlay", "mill_fill":
			lay = Lay.new()
			add_child(lay)
			lay.air = 58.0
			lay.setup(l.pts, l.cum, i.s, game.main.world)
			active.at = lay.spot(Lay.LONG / 2.0, 0.0)
			if active.kind == "overlay":
				lay.fill(lay.dust, 1.0)
		"pothole", "trench":
			_hole()
			_keep_clear()
		"crack": _cracks(l)
		"manhole":
			_cover()
			_keep_clear()
	game.truck.zone_maker = _signs
	if game.truck.cones:
		game.truck.set_cones(true)


func _keep_clear() -> void:
	game.truck.hole = active.info.at


# --- the signs and cones

## The work zone, as the manual has it for this street: signs for both ways, a taper, and cones past the work and the
## truck. A lane that is paved is closed for hours, so two flaggers let the cars by one way at a time.
func _signs() -> Node3D:
	_ways = []
	if active.is_empty() or not at_job or lane < 0:
		return null
	var t: Traffic = game.main.traffic
	var l := t.lane(lane)
	var e: Dictionary = t.net.edges[l.edge]
	var side := 1.0 if float(t.net.lanes[lane].dir) <= 0.0 else -1.0
	var here := func(s: float) -> float:
		var p: Vector3 = Traffic.along(l.pts, l.cum, s)[0]
		return float(TrashRoute.beside(e, Vector2(p.x, p.z))[0])
	var s0 := float(active.info.s)
	if big():
		var g := _closure(e, side, here.call(s0 - BEHIND))
		var z := ZoneSite.lay(game.main, game.main.world, t, l.edge, side, here.call(s0 - BEHIND), g)
		z.staffed = true
		z.fill()
		z.leave_be()
		_ways = z.obstacles()
		return z
	var a := s0 - (10.0 if active.kind == "crack" else 5.0)
	var b := s0 + (10.0 if active.kind == "crack" else 5.0)
	var by := _near_on(l, game.truck.global_position)
	if by[1] < 3.5 and absf(by[0] - s0) < 26.0:
		a = minf(a, by[0] - 5.5)
		b = maxf(b, by[0] + 5.5)
	var g := _small(e, b - a)
	var from: float = here.call(a)
	var street := ZoneStreet.of(t.net, l.edge)
	street.buffered(g, from, side)
	# Where its signs would come to stand in a crossing or too far out, it begins earlier or goes on longer.
	for i in range(1, 49 if street.refuses(g, from, side, []) in ZoneStreet.TIGHT else 1):
		var more := Vector2(i % 7, i / 7) * 3.0
		var q := _small(e, b - a + more.x + more.y)
		var start := from - side * more.x
		street.buffered(q, start, side)
		if street.refuses(q, start, side, []) == "":
			g = q
			from = start
			break
	var z := ZoneSite.lay(game.main, game.main.world, t, l.edge, side, from, g)
	z.staffed = true
	z.fill()
	z.leave_be()
	_ways = z.obstacles()
	return z


## The closure for a strip, with as much of a buffer as the street has room for.
static func _closure(e: Dictionary, side: float, from: float) -> Dictionary:
	var g := ZonePlan.shape("flag", e.cls, int(e.mph), e.d == "rural", BEHIND + Lay.LONG + AWAY + 5.0, 0.0)
	return ZonePlan.buffered(g, from if side > 0.0 else float(e.len) - from)


## And for a small job. It is over in an hour, so nobody is told where it ends.
static func _small(e: Dictionary, long: float) -> Dictionary:
	var g := ZonePlan.shape(ZonePlan.two_way(e, long), e.cls, int(e.mph), e.d == "rural", long, 0.0)
	g.over = false
	return g


func in_the_way() -> Array:
	return _ways if game.truck.cones else []


func go_to(j: Dictionary) -> void:
	if not j.kind in ["overlay", "mill_fill"] or not j.info.has("lane"):
		await super(j)
		return
	# In the closed lane, behind the machines.
	var l: Traffic.Lane = game.main.traffic.lane(j.info.lane)
	var a := Traffic.along(l.pts, l.cum, float(j.info.s) - BEHIND + 5.0)
	var h := Vector3(a[1].x, 0, a[1].z).normalized()
	await game._travel(spot(j).name, j.at, true, func() -> Array: return [a[0] + h.cross(Vector3.UP) * 1.5, h])


func _flag(delta: float) -> void:
	if not game.truck.cones:
		return
	(game.main.traffic.obstacles as Array).append_array(_ways)
	var z := game.truck._cones as ZoneSite
	if z:
		z.mind(delta)


# --- the big machines

func phase() -> int:
	var l := phases()
	for k in l.size():
		if not done(l[k]):
			return k
	return l.size()


func done(k: String) -> bool:
	if lay == null:
		return false
	match k:
		"mill": return Lay.share_of(lay.milled, 0.5) > 0.97
		"broom": return (active.kind != "mill_fill" or done("mill")) and Lay.share_of(lay.dust, 0.5) < 0.03
		"tack": return Lay.share_of(lay.tack, 0.5) > 0.97
		"paver": return Lay.share_of(lay.laid, 0.5) > 0.97
		"roller": return done("paver") and lay.rolled(2) > 0.97
	return false


func _train(delta: float) -> void:
	var l := phases()
	var at := phase()
	for k in l.size():
		var name_: String = l[k]
		var wanted: bool = k == at or name_ == "roller" and at >= k
		if wanted and not rigs.has(name_):
			var r := Rig.new()
			add_child(r)
			r.setup(name_, lay, self, -8.0, -0.78 if name_ == "roller" else 0.0)
			rigs[name_] = r
			r.usable = Usable.make(r, Vector3(0, 1.2, 0), Vector3(2.6, 2.0, maxf(3.0, float(r.spec(3)) - 1.0)), r.spec(0), func() -> void: get_on(r), func() -> String: return "Climb on" if riding == null else "")
			r.usable.reach = 4.0
			if name_ == "paver":
				r.usable.second = call_load
				r.usable.second_hint = func() -> String: return "Radio the plant for a load" if riding == null and _dump == null and r.mix <= 0.0 else ""
				var u := Usable.make(r, Vector3(0, 0.75, 3.3), Vector3(3.3, 1.2, 0.7), func() -> String: return "Screed, %d°F" % roundi(r.screed), func() -> void: r.burner = not r.burner, func() -> String: return "Shut the burners off" if r.burner else "Light the burners")
				u.reach = 3.5
				r.set_meta("screed", u)
		elif rigs.has(name_) and k < at and rigs[name_] != riding:
			# Somebody else takes it on to the next street.
			_leaving.append(rigs[name_])
			rigs.erase(name_)
	for r: Rig in _leaving.duplicate():
		r.on = false
		r.v = 3.0
		r.s += delta * 3.0
		if r.usable:
			r.usable.queue_free()
			r.usable = null
		if r.s > Lay.LONG + AWAY:
			_leaving.erase(r)
			r.queue_free()
	_feed(delta)


func get_on(r: Rig) -> void:
	if riding or game.player.truck:
		return
	if not game.truck.cones:
		blame(12, "You took a machine into a street with no signs or cones out")
	riding = r
	r.ridden = true
	r.usable.process_mode = Node.PROCESS_MODE_DISABLED
	(r.usable as CollisionObject3D).collision_layer = 0
	game.player.perch = {"at": r.seat(), "site": null, "lower": get_off}
	var h := lay.heading(r.s)
	game.player.face(atan2(-h.x, -h.z), -0.25)


func get_off() -> void:
	var r := riding
	riding = null
	if r == null:
		return
	_leave_be(r)
	game.player.perch = {}
	var p := lay.spot(r.s, r.x + 2.1)
	game.player.global_position = _drop(p) + Vector3(0, 0.05, 0)
	game.player.velocity = Vector3.ZERO


## Nobody is on it any more: it can be climbed on again.
func _leave_be(r: Rig) -> void:
	r.ridden = false
	if r.usable:
		r.usable.process_mode = Node.PROCESS_MODE_INHERIT
		(r.usable as CollisionObject3D).collision_layer = Usable.LAYER


func call_load() -> void:
	if not big() or not at_job or _dump != null or not rigs.has("paver") or rigs.paver.mix > 0.0:
		GameState.toast.emit("Asphalt plant: tell us when the paver is ready.", "info")
		return
	var i: Dictionary = active.info
	i.loads = int(i.get("loads", 0)) + 1
	# One load in three has waited in traffic too long. The next one after it never has.
	i.load_heat = _rng.randf_range(202.0, 236.0) if int(i.loads) == 1 and _rng.randf() < 0.34 else _rng.randf_range(294.0, 322.0)
	i.erase("read_load")
	GameState.toast.emit("Asphalt plant: truck on its way.", "info")
	_load_comes(Lay.LONG + AWAY - 6.0)


func _load_comes(from: float) -> void:
	var i: Dictionary = active.info
	_dump = LoadTruck.new()
	add_child(_dump)
	_dump_s = from
	_dump_to = rigs.paver.s + 10.0
	var u := Usable.make(_dump, Vector3(0, 1.6, 2.6), Vector3(2.6, 2.4, 3.4), func() -> String: return "" if riding else ("Dump truck, 16 tons" if i.has("load_heat") else "Dump truck, tipping"), func() -> void: _take_load(), func() -> String: return "Wave it back to the paver" if absf(_dump_s - _dump_to) < 0.1 and i.has("load_heat") else "")
	u.second = _send_back
	u.second_hint = func() -> String: return "Send it back to the plant" if i.has("load_heat") else ""
	u.reach = 4.0
	u.info.load = true
	_dump.set_meta("usable", u)


func _take_load() -> void:
	var i: Dictionary = active.info
	if absf(_dump_s - _dump_to) > 0.1 or not i.has("load_heat"):
		return
	if not i.has("read_load"):
		blame(6, "You took a load without checking it with the thermometer")
	var r: Rig = rigs.paver
	r.mix_heat = i.load_heat
	i.laid_heat = i.load_heat
	i.erase("load_heat")
	r.mix = 15.0
	_dump.up = true
	_dump_to = r.s + 6.7
	_noise(_dump.global_position, "clunk")


func _send_back() -> void:
	var i: Dictionary = active.info
	if not i.has("load_heat"):
		return
	if float(i.load_heat) > 270.0:
		deed("good_load_back")
	i.erase("load_heat")
	_dump_to = Lay.LONG + AWAY


func _feed(delta: float) -> void:
	if _dump == null:
		return
	var r: Rig = rigs.get("paver")
	if r and r.mix > 0.0 and not active.info.has("load_heat"):
		_dump_to = r.s + 6.7
		# The hopper has it all by now: it lets its bed down and drives off, and the road ahead is clear to see again.
		if r.mix < 10.0:
			_dump.up = false
			_dump_to = Lay.LONG + AWAY
	elif r == null:
		_dump_to = Lay.LONG + AWAY
	var was := _dump_s
	_dump_s = move_toward(_dump_s, _dump_to, delta * 3.4)
	_dump.roll(_dump_s - was)
	_dump.global_transform = Transform3D(Basis.looking_at(lay.heading(_dump_s), Vector3.UP), lay.spot(_dump_s, 0.0) + Vector3(0, 0.02, 0))
	if _dump_s > Lay.LONG + AWAY - 1.0 and _dump_to > Lay.LONG + AWAY - 1.0:
		_dump.queue_free()
		_dump = null


# --- a hole in the street, small or long

func _hole() -> void:
	var i: Dictionary = active.info
	var h := hole()
	var off: Vector3 = i.dir.cross(Vector3.UP) * (0.4 if active.kind == "pothole" else 0.0)
	i.at = _drop(i.at + off)
	i.lift = 0
	i.heat = 0.0
	i.dens = Lay.LOOSE
	_pit(h.size * 0.86, float(h.deep) * 0.8, active.kind == "pothole", Color(0.035, 0.034, 0.033) if active.kind == "trench" else Color(0.11, 0.095, 0.08))
	if active.kind == "pothole":
		(things.pit.material_override as ShaderMaterial).set_shader_parameter("water", 0.05)
		(things.pit.material_override as ShaderMaterial).set_shader_parameter("murk", 0.4)
	var u := _use("hole", i.at + Vector3(0, 0.1, 0), Vector3(h.size.x + 0.1, 0.35, h.size.y + 0.1), _hole_label, Callable(), "", _hole_work, _hole_hint, 2.2)
	u.rotation.y = atan2(-i.dir.x, -i.dir.z)
	var pl := MeshInstance3D.new()
	pl.mesh = RigModels.mesh("plate")
	_stand("plate", pl, _drop(i.at + i.dir.cross(Vector3.UP) * (h.size.x / 2.0 + 0.7)))
	pl.rotation.y = u.rotation.y


func _pit(size: Vector2, deep: float, ragged: bool, bottom: Color) -> void:
	if things.has("pit"):
		things.pit.queue_free()
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	m.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pit.gdshader")
	mat.set_shader_parameter("half_size", size / 2.0)
	mat.set_shader_parameter("depth", deep)
	mat.set_shader_parameter("pipe_r", 0.0)
	mat.set_shader_parameter("ragged", ragged)
	mat.set_shader_parameter("floor_color", bottom)
	m.material_override = mat
	_stand("pit", m, active.info.at + Vector3(0, 0.024, 0))
	_lie_on(m, active.info.dir)


func _hole_next() -> String:
	var i: Dictionary = active.info
	var s: Dictionary = i.step
	for k: String in ["cut"] + (["dig", "stone"] if hole().has("base") else []) + (["clean", "tack"] if not hole().has("leak") else ["clean", "call", "steel"]):
		if not s.has(k):
			return k
	if hole().has("leak"):
		return ""
	if int(i.lift) < int(hole().lifts) or not s.has("filled"):
		if not s.has("filled"):
			return "fill"
	if not s.has("tight"):
		return "tamp"
	return "" if s.has("seal") else "seal"


func _hole_label() -> String:
	var i: Dictionary = active.info
	match _hole_next():
		"cut": return ("Pothole" if not hole().has("leak") else "Pothole, full of clear water") if active.kind == "pothole" else "Cold patch, sunk %s inches" % ("two" if form() == "" else "three")
		"dig": return "Square edges, and mud at the bottom"
		"stone": return "Dug out to firm ground"
		"call": return "Water coming up from below"
		"steel": return "Water coming up from below. The water department knows"
		"clean": return "Square edges" + (", and water in it" if active.kind == "pothole" else "")
		"tack": return "Clean and dry"
		"fill": return "Tacked" if int(i.lift) == 0 else "Lift %d, tight" % int(i.lift)
		"tamp": return "Hot mix, %d°F" % roundi(i.heat) if Kit.tool == "meter" else "Loose hot mix"
		"seal": return "Tight, flush with the street"
	return "New patch" if not hole().has("leak") else "Steel plate"


func _hole_hint() -> String:
	var h := hole()
	match _hole_next():
		"cut": return h.cut
		"clean": return h.clean
		"dig": return "Dig out the mud"
		"stone": return "Tamp in crushed stone"
		"call": return "You can't patch over that. Call the water department"
		"steel": return "Lay the steel plate over it"
		"tack": return "Brush tack on the bottom and the sides" if Kit.has("tack_can") else "Needs a can of tack coat from the truck"
		"fill": return ("Shovel in hot mix" if int(h.lifts) == 1 else "Shovel in lift %d of %d" % [int(active.info.lift) + 1, h.lifts]) if Kit.has("hot_mix") else "Needs hot mix from the truck"
		"tamp": return "Go over it with the plate"
		"seal": return "Seal the joint all around" if Kit.has("joint_seal") else "Needs joint sealer from the truck"
	return ""


func _hole_work() -> void:
	var i: Dictionary = active.info
	var s: Dictionary = i.step
	var h := hole()
	if not game.truck.cones:
		blame(8, "You worked in the street with no signs or cones out")
	match _hole_next():
		"cut":
			s.cut = true
			_show_hole()
		"clean", "dig", "stone", "steel":
			s[_hole_next()] = true
			if hole().has("leak") and s.has("clean") and not s.has("steel"):
				GameState.toast.emit("It fills right up again, from below. That's a leak in the main.", "warn")
			_show_hole()
		"call":
			GameState.toast.emit("Asphalt won't stick with water under it. Call the water department from the Jobs page.", "warn")
			return
		"tack":
			if Kit.draw("tack_can").is_empty():
				return
			s.tack = true
			_show_hole()
		"fill":
			if Kit.draw("hot_mix").is_empty():
				return
			s.filled = true
			i.lift = int(i.lift) + 1
			i.heat = 292.0
			i.dens = Lay.LOOSE
			_show_hole()
		"tamp":
			if float(i.heat) <= 175.0:
				blame(6, "You compacted a patch that had gone cold")
			i.dens = float(i.dens) + (0.985 - float(i.dens)) * (0.45 if float(i.heat) > 175.0 else 0.15)
			i.plates = int(i.get("plates", 0)) + 1
			things.plate.global_position = i.at + Vector3(0, 0.07, 0)
			_press_mix()
			if float(i.dens) >= 0.92:
				if int(i.lift) < int(h.lifts):
					s.erase("filled")
				else:
					s.tight = true
				things.plate.global_position = _drop(i.at + i.dir.cross(Vector3.UP) * (h.size.x / 2.0 + 0.7))
		"seal":
			if Kit.draw("joint_seal").is_empty():
				return
			s.seal = true
			_show_joint()
	_noise(i.at, "rattle")


func _show_mix() -> void:
	var i: Dictionary = active.info
	var h := hole()
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(h.size.x, 0.09, h.size.y)
	m.mesh = b
	var a := StandardMaterial3D.new()
	a.albedo_color = Color(0.028, 0.027, 0.026)
	a.roughness = 0.75
	a.roughness_texture = Mats.grain()
	m.material_override = a
	_stand("mix", m, i.at + Vector3(0, 0.022, 0))
	_lie_on(m, i.dir)


func _press_mix() -> void:
	if things.has("mix"):
		things.mix.scale.y = 1.0 - 0.72 * clampf((float(active.info.dens) - 0.8) / 0.14, 0.0, 1.0)


func _show_joint() -> void:
	var i: Dictionary = active.info
	var h := hole()
	var e := MeshInstance3D.new()
	var st := {}
	for q: Array in [[Vector3(h.size.x / 2.0, 0, 0), Vector3(0.05, 0.004, h.size.y / 2.0 + 0.05)], [Vector3(0, 0, h.size.y / 2.0), Vector3(h.size.x / 2.0 + 0.05, 0.004, 0.05)]]:
		for k: float in [-1.0, 1.0]:
			Hardware.box(st, "black", Transform3D(Basis(), q[0] * k), q[1])
	e.mesh = Hardware.commit(st)
	_stand("joint", e, i.at + Vector3(0, 0.036, 0))
	_lie_on(e, i.dir)


## The bottom of the hole as far as it has got.
func _show_hole() -> void:
	var h := hole()
	var s: Dictionary = active.info.step
	var lift := int(active.info.lift)
	if s.has("steel"):
		_steel(h.size)
	if lift > 0 and lift < int(h.lifts) or lift > 1:
		_pit(h.size, h.deep * (1.0 - float(mini(lift, int(h.lifts) - 1)) / float(h.lifts)), false, Color(0.03, 0.029, 0.028))
	elif s.has("tack"):
		_pit(h.size, h.deep, false, Color(0.018, 0.014, 0.012))
	elif s.has("clean"):
		_pit(h.size, h.deep, false, Color(0.2, 0.17, 0.14))
		if h.has("leak"):
			(things.pit.material_override as ShaderMaterial).set_shader_parameter("water", 0.03)
	elif s.has("stone"):
		_pit(h.size, h.deep, false, Color(0.34, 0.32, 0.30))
	elif s.has("dig"):
		_pit(h.size, h.deep * 1.8, false, Color(0.16, 0.12, 0.08))
	elif s.has("cut"):
		_pit(h.size, h.deep, false, Color(0.13, 0.11, 0.09))
		if active.kind == "pothole":
			(things.pit.material_override as ShaderMaterial).set_shader_parameter("water", 0.07)
	if lift == int(h.lifts):
		_show_mix()
		_press_mix()
	if s.has("seal"):
		_show_joint()


## The plate that keeps wheels out of the hole until the pipe is fixed.
func _steel(size: Vector2) -> void:
	var box := BoxMesh.new()
	box.size = Vector3(size.x + 0.6, 0.025, size.y + 0.6)
	var rusty := StandardMaterial3D.new()
	rusty.albedo_color = Color(0.17, 0.125, 0.095)
	rusty.albedo_texture = Mats.grain()
	rusty.uv1_triplanar = true
	rusty.uv1_scale = Vector3(1.4, 1.4, 1.4)
	rusty.roughness = 0.75
	var m := MeshInstance3D.new()
	m.mesh = box
	m.material_override = rusty
	_stand("steel", m, active.info.at + Vector3(0, 0.04, 0))
	_lie_on(m, active.info.dir)


func actions(j: Dictionary) -> Array:
	var out := super(j)
	if at_job and is_same(j, active) and active.kind == "pothole" and _hole_next() == "call":
		out.append(["Call the water department", func() -> void:
			active.info.step.call = true
			GameState.toast.emit("\"We'll send a crew to find the leak. Can you put a plate over it until then?\"", "good")
			pages.again(), true])
	return out


# --- cracks

func _cracks(l: Traffic.Lane) -> void:
	var i: Dictionary = active.info
	same_dice("cracks")
	_lines = []
	i.cracks = []
	i.kettle = 70.0
	i.lit = false
	for k in 5:
		var s: float = float(i.s) + (k - 2) * 2.2
		var a := Traffic.along(l.pts, l.cum, s)
		var d := Vector3(a[1].x, 0, a[1].z).normalized()
		var r := d.cross(Vector3.UP)
		var pts := []
		var wild := _rng.randf_range(-0.5, 0.5)
		for n in 17:
			var x := lerpf(-1.55, 1.55, n / 16.0)
			var p: Vector3 = a[0] + r * x + d * (wild * x + _rng.randf_range(-0.07, 0.07) + sin(n * 0.6 + k) * 0.12)
			p.y = game.main.world.ground(p, p.y, p.y + 1.0)
			pts.append(p)
		i.cracks.append({"at": pts[8], "blown": false, "sealed": false, "wide": form() == "wide" and k in WIDE})
		things["pts%d" % k] = null
		_lines.append(pts)
		_ribbon(k, pts, 0.018 if not i.cracks[k].wide else 0.05, Color(0.008, 0.008, 0.008), 0.95, 0.014)
		var n := k
		var u := _use("crack%d" % k, pts[8] + Vector3(0, 0.1, 0), Vector3(3.2, 0.3, 0.9), func() -> String: return "Crack, sealed" if i.cracks[n].sealed else ("Crack, clean and dry" if i.cracks[n].blown else "Crack, full of sand and seeds"), Callable(), "", func() -> void: _crack_work(n, pts), func() -> String: return "" if i.cracks[n].sealed else ("Blow it out with the hot lance" if not i.cracks[n].blown else ("Fill it with the wand" if i.get("melted", false) else "There's no sealer in the kettle yet")), 1.3)
		u.rotation.y = atan2(-d.x, -d.z)
	var ke := MeshInstance3D.new()
	ke.mesh = RigModels.mesh("kettle")
	var away := 7.6 if (game.truck.global_position - i.at).dot(i.dir) < 0.0 else -7.6
	var at := _drop(i.at + i.dir * away + i.dir.cross(Vector3.UP) * 0.5)
	ke.set_instance_shader_parameter("dirt", 0.4)
	var hand := MeshInstance3D.new()
	hand.name = "Hand"
	hand.mesh = RigModels.mesh("kettle_hand")
	hand.position = RigBodies.DIAL
	hand.rotation.z = RigBodies.hand(70.0)
	ke.add_child(hand)
	_stand("kettle", ke, at)
	ke.rotation.y = atan2(-i.dir.x, -i.dir.z)
	_use("kettle_use", at + Vector3(0, 0.9, 0), Vector3(1.5, 1.8, 2.8), func() -> String: return "Sealer kettle, %d°F" % roundi(i.kettle), _burner, func() -> String: return "Shut the burner off" if i.lit else "Light the burner", _melt, func() -> String: return "" if i.get("melted", false) else ("Put the block in" if Kit.has("crack_seal") else "Needs a block of crack sealer from the truck"))


func _burner() -> void:
	var i: Dictionary = active.info
	if not i.lit and not i.get("melted", false):
		GameState.toast.emit("The kettle is empty. Put a block of sealer in first.", "warn")
		return
	i.lit = not i.lit


## One block is enough for all of them: it melts in the kettle and goes on with the wand.
func _melt() -> void:
	var i: Dictionary = active.info
	if i.get("melted", false) or Kit.draw("crack_seal").is_empty():
		return
	i.melted = true
	_noise((things.kettle_use as Node3D).global_position, "clunk")


func _ribbon(k: int, pts: Array, w: float, c: Color, rough: float, up: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side := func(n: int) -> Vector3: return ((pts[mini(n + 1, pts.size() - 1)] as Vector3) - (pts[maxi(n - 1, 0)] as Vector3)).normalized().cross(Vector3.UP) * w * (0.75 + 0.5 * absf(sin(n * 2.3)))
	for n in pts.size() - 1:
		var a: Vector3 = pts[n]
		var b: Vector3 = pts[n + 1]
		var r: Vector3 = side.call(n)
		var r2: Vector3 = side.call(n + 1)
		for v: Vector3 in [a - r, b - r2, b + r2, a - r, b + r2, a + r]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v + Vector3(0, up, 0))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = mat
	if things.get("line%d" % k):
		things["line%d" % k].queue_free()
	_stand("line%d" % k, m, Vector3.ZERO)


func _crack_work(k: int, pts: Array) -> void:
	var i: Dictionary = active.info
	var c: Dictionary = i.cracks[k]
	if c.sealed:
		return
	if not game.truck.cones:
		blame(8, "You worked in the street with no signs or cones out")
	if not c.blown:
		c.blown = true
		_show_crack(k)
		_noise(c.at, "rattle")
		return
	if c.get("wide", false):
		if Kit.draw("hot_mix").is_empty():
			GameState.toast.emit("Sealer would just run down into this one. It takes hot mix from the truck.", "warn")
			return
		c.sealed = true
		_show_crack(k)
		_noise(c.at, "rattle")
		return
	if float(i.kettle) < 370.0:
		GameState.toast.emit("At %d°F it just drags in strings. It needs 380." % roundi(i.kettle), "warn")
		deed("cold_seal")
		return
	if not i.get("melted", false):
		GameState.toast.emit("The kettle is empty. Put a block of sealer in first.", "warn")
		return
	c.sealed = true
	_show_crack(k)


func _show_crack(k: int) -> void:
	var c: Dictionary = active.info.cracks[k]
	if c.get("wide", false):
		_ribbon(k, _lines[k], 0.085 if c.sealed else 0.06, Color(0.03, 0.029, 0.028) if c.sealed else Color(0.004, 0.004, 0.004), 0.85, 0.018)
	elif c.sealed:
		_ribbon(k, _lines[k], 0.055, Color(0.012, 0.012, 0.013), 0.18, 0.018)
	elif c.blown:
		_ribbon(k, _lines[k], 0.026, Color(0.004, 0.004, 0.004), 1.0, 0.014)


# --- a manhole that sits low

func _cover() -> void:
	var i: Dictionary = active.info
	i.at = _drop(i.cover)
	i.low = [1.0, 1.5, 2.0][_rng.randi() % 3]
	_hide("manhole", i.cover)
	_ring_pit(float(i.low) * 0.0254 + 0.012)
	_use("cover", i.at + Vector3(0, 0.1, 0), Vector3(1.0, 0.35, 1.0), func() -> String:
		if Kit.tool == "meter":
			return "Straightedge: %s" % (_inches(i.low) + " low" if not i.step.has("raised") else ("flush" if absf(float(i.gap)) < 0.26 else _inches(absf(i.gap)) + (" low" if float(i.gap) > 0.0 else " high")))
		return "Manhole, raised" if i.step.has("raised") else ("Manhole frame, dug free" if i.step.has("free") else "Manhole, low"),
		func() -> void:
			if Kit.tool == "meter":
				i.step["checked" if i.step.has("packed") else "measured"] = true, func() -> String: return "Lay the straightedge across" if Kit.tool == "meter" else "",
		_cover_work, _cover_hint, 2.4)


func _inches(v: float) -> String:
	return {0.5: "1/2 in", 1.0: "1 in", 1.5: "1 1/2 in", 2.0: "2 in"}.get(v, "%.1f in" % v)


func _ring_pit(deep: float) -> void:
	if things.has("pit"):
		things.pit.queue_free()
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.72, 0.72)
	m.mesh = pm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pit.gdshader")
	mat.set_shader_parameter("half_size", Vector2(0.35, 0.35))
	mat.set_shader_parameter("depth", deep)
	mat.set_shader_parameter("round_", true)
	mat.set_shader_parameter("lid", true)
	mat.set_shader_parameter("pipe_r", 0.0)
	m.material_override = mat
	_stand("pit", m, active.info.at + Vector3(0, 0.024, 0))
	_lie_on(m, active.info.dir)


func _riser() -> String:
	for t: String in RISERS:
		if Kit.has(t):
			return t
	return ""


func _cover_hint() -> String:
	var s: Dictionary = active.info.step
	if not s.has("free"):
		return "Saw around the frame and dig it free"
	if not s.has("raised"):
		return "Set the %s" % Kit.low(_riser()) if _riser() != "" else "Needs a manhole riser from the truck"
	if absf(float(active.info.gap)) > 0.26 and not s.has("packed"):
		return "Take the riser back out"
	if not s.has("packed"):
		return "Pack hot mix around it" if Kit.has("hot_mix") else "Needs hot mix from the truck"
	return ""


func _cover_work() -> void:
	var i: Dictionary = active.info
	var s: Dictionary = i.step
	if not game.truck.cones:
		blame(8, "You worked in the street with no signs or cones out")
	if not s.has("free"):
		s.free = true
		_show_collar()
	elif not s.has("raised"):
		var t := _riser()
		if t == "" or Kit.draw(t).is_empty():
			return
		i.riser = t
		i.gap = float(i.low) - RISERS[t]
		s.raised = true
		if not s.has("measured"):
			blame(5, "You set a riser without measuring first")
		_show_ring()
	elif absf(float(i.gap)) > 0.26 and not s.has("packed"):
		s.erase("raised")
		Kit.take_out(i.riser, {})
		deed("wrong_riser")
		_show_ring()
	elif not s.has("packed"):
		if Kit.draw("hot_mix").is_empty():
			return
		s.packed = true
	_noise(i.at, "clunk")


func _show_collar() -> void:
	var k := {}
	for n in 24:
		var a := n * TAU / 24.0
		Hardware.box(k, "dull", Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.45, 0, sin(a) * 0.45)), Vector3(0.09, 0.003, 0.065))
	var m := MeshInstance3D.new()
	m.mesh = Hardware.commit(k)
	_stand("collar", m, active.info.at + Vector3(0, 0.026, 0))
	_lie_on(m, active.info.dir)


func _show_ring() -> void:
	var i: Dictionary = active.info
	_ring_pit(maxf(0.006, float(i.gap) * 0.0254 + 0.006) if i.step.has("raised") else float(i.low) * 0.0254 + 0.012)


# --- the paver in the yard

func _yard() -> void:
	var i: Dictionary = active.info
	i.at = _drop(active.at)
	i.dir = Vector3(0, 0, 1)
	i.lit = false
	i.heat = 58.0
	var m := MeshInstance3D.new()
	m.mesh = RigModels.mesh("paver")
	_stand("machine", m, i.at)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(2.3, 1.8, 4.6)
	cs.shape = b
	cs.position = Vector3(0, 1.0, -0.5)
	body.add_child(cs)
	m.add_child(body)
	var bad: String = active.kind.trim_prefix("screed_")
	_use("fuse", i.at + Vector3(-1.4, 1.15, 2.9), Vector3(0.5, 0.5, 0.4), func() -> String:
		var after: float = 0.0 if bad == "fuse" and not i.step.has("new_fuse") else 12.6
		return "Burner fuse: 12.6 V before it, %.1f V after it" % after if Kit.tool == "meter" else "Screed control box, burner fuse",
		func() -> void:
			if Kit.tool == "meter":
				i.step.read_fuse = true, func() -> String: return "Take both readings" if Kit.tool == "meter" else "",
		func() -> void: _swap("screed_fuse", "new_fuse", bad == "fuse"), func() -> String: return "Change the fuse" if Kit.has("screed_fuse") else "Needs a 30 amp fuse from the truck", 1.0)
	_use("igniter", i.at + Vector3(0.0, 0.75, 3.0), Vector3(0.7, 0.6, 0.5), func() -> String:
		var volts: float = 0.0 if bad == "fuse" and not i.step.has("new_fuse") or not i.lit else 12.5
		return "Igniter: %.1f V" % volts if Kit.tool == "meter" else "Burner igniter",
		func() -> void:
			if Kit.tool == "meter":
				i.step.read_igniter = i.lit, func() -> String: return "Take the reading" if Kit.tool == "meter" else "",
		func() -> void: _swap("igniter", "new_igniter", bad == "igniter"), func() -> String: return "Change the igniter" if Kit.has("igniter") else "Needs an igniter from the truck", 1.6)
	_use("burner", i.at + Vector3(1.4, 1.15, 2.9), Vector3(0.5, 0.5, 0.4), func() -> String: return "Burner switch, %s. Screed %d°F" % ["on" if i.lit else "off", roundi(i.heat)], func() -> void: i.lit = not i.lit, func() -> String: return "Turn it off" if i.lit else "Turn it on")


func _swap(part: String, name_: String, right: bool) -> void:
	var i: Dictionary = active.info
	if i.lit:
		blame(6, "You changed a burner part with it switched on")
		i.lit = false
	if i.step.has(name_) or Kit.draw(part).is_empty():
		return
	i.step[name_] = true
	if not right:
		deed("needless")
	_noise(i.at, "clunk")


func burns() -> bool:
	return active.info.lit and active.info.step.has("new_fuse" if active.kind == "screed_fuse" else "new_igniter")


# ---------------------------------------------------------------- every frame

func _work(delta: float) -> void:
	if not active.is_empty() and not at_job and far(active) < 75.0 and game.main.world.settled(1):
		_build()
	idle_reading = "-- °F"
	if active.is_empty() or not at_job:
		return
	var i: Dictionary = active.info
	_flag(delta)
	if big():
		_train(delta)
		_ride(delta)
		_gauge()
	elif i.has("kettle"):
		i.kettle = move_toward(float(i.kettle), 388.0 if i.lit else 70.0, delta * (24.0 if i.lit else 1.0))
		if things.get("kettle"):
			(things.kettle.get_node("Hand") as Node3D).rotation.z = RigBodies.hand(i.kettle)
	elif active.kind in HOLES:
		i.heat = 58.0 + (float(i.heat) - 58.0) * exp(-0.0045 * delta) if float(i.heat) > 0.0 else 0.0
		if Kit.tool == "meter" and game.player.target == things.hole and float(i.heat) > 0.0:
			idle_reading = "%d°F  %.1f%%" % [roundi(i.heat), float(i.dens) * 100.0]
	elif active.kind.begins_with("screed"):
		i.heat = move_toward(float(i.heat), 290.0 if burns() else 58.0, delta * (22.0 if burns() else 1.0))


func _ride(delta: float) -> void:
	if riding == null:
		return
	if not is_instance_valid(riding) or game.player.perch.is_empty():
		if is_instance_valid(riding):
			_leave_be(riding)
		riding = null
		return
	var typing: bool = game.player.frozen
	riding.drive(delta, 0.0 if typing else Input.get_axis("back", "forward"), 0.0 if typing else Input.get_axis("left", "right"), Input.is_action_pressed("run"))
	if not typing and Input.is_action_just_pressed("work"):
		switch(riding)
	game.player.perch.at = riding.seat()
	if riding.kind == "paver" and riding.on and lay.share(lay.laid, 0.5) > 0.0 and did("began") == 0:
		deed("began")
		if lay.cured < 0.95:
			blame(10, "You paved over tack that was still brown")
		if Lay.share_of(lay.dust, 0.5) > 0.1:
			blame(8, "You paved over dust")


func switch(r: Rig) -> void:
	if r.kind == "paver" and not r.on:
		if r.mix <= 0.0:
			GameState.toast.emit("The hopper is empty. The plant is waiting for your call.", "warn")
			return
		if r.screed < 240.0:
			blame(8, "You started on a cold screed")
	if r.kind == "tack" and not r.on and Lay.share_of(lay.dust, 0.5) > 0.1:
		blame(6, "You sprayed tack on dust")
	r.switch()


## The mat, felt with the thermometer and the gauge where the player looks at it.
func _gauge() -> void:
	var i: Dictionary = active.info
	if Kit.tool != "meter":
		return
	var u: Usable = game.player.target
	if u and u.info.has("load") and i.has("load_heat"):
		idle_reading = "%d°F" % roundi(i.load_heat)
		if absf(_dump_s - _dump_to) < 0.1:
			i.read_load = true
		return
	if u:
		return
	var h: Dictionary = game.player._ray(5.0)
	if h.is_empty():
		return
	var q := lay.find(h.position)
	var c := lay.cell(q.x, q.y)
	if c < 0:
		return
	if lay.laid[c] < 0.5:
		idle_reading = "2.0 in" if lay.milled[c] > 0.5 else "-- °F"
		return
	idle_reading = "%d°F  %.1f%%" % [roundi(lay.heat[c]), lay.dens[c] * 100.0]
	if Input.is_action_just_pressed("work"):
		test(q, c)


func test(q: Vector2, c: int) -> void:
	var l: Array = active.info.tests
	if l.any(func(o: Array) -> bool: return Vector2(o[0], o[1]).distance_to(q) < 5.0):
		GameState.toast.emit("Too close to the last one. Take the next at least 15 feet away.", "info")
		return
	l.append([q.x, q.y, lay.dens[c]])
	game.hud.toast("Test %d: %.1f percent" % [l.size(), lay.dens[c] * 100.0], "good" if lay.dens[c] >= 0.92 and lay.dens[c] <= 0.97 else "warn")
	_show_test(l.size())


func _show_test(n: int) -> void:
	var q: Array = active.info.tests[n - 1]
	var m := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.10
	t.outer_radius = 0.13
	m.mesh = t
	m.scale.y = 0.1
	m.material_override = Hardware.mat("white")
	_stand("test%d" % n, m, _drop(lay.spot(q[0], q[1])) + Vector3(0, 0.05, 0))


# ---------------------------------------------------------------- a job half done

func pack_job() -> Dictionary:
	var d := _as_it_stands()
	if at_job and lay:
		d.lay = Unfinished.props(lay, ["milled", "dust", "tack", "laid", "heat", "dens", "torn", "passes", "cold", "cured"])
		d.rigs = {}
		for k: String in rigs:
			d.rigs[k] = Unfinished.props(rigs[k], ["s", "x", "screed", "burner", "mix", "mix_heat"])
		# One that is unloading has given the paver all it needs.
		if _dump and active.info.has("load_heat"):
			d.dump = _dump_s
	return d


func unpack_job(d: Dictionary) -> bool:
	# Saved before anybody had got there: what has been built since is as it should be.
	if at_job and not d.job.info.has("dir"):
		return true
	super(d)
	if not at_job:
		return true
	var i: Dictionary = active.info
	match active.kind:
		"overlay", "mill_fill":
			if not d.has("lay"):
				return false
			Unfinished.set_props(lay, d.lay)
			lay._dirty = true
			_train(0.0)
			for k: String in d.rigs:
				if rigs.has(k):
					Unfinished.set_props(rigs[k], d.rigs[k])
					rigs[k]._place()
					rigs[k]._tool = rigs[k].tool_at()
			if d.has("dump") and rigs.has("paver"):
				_load_comes(d.dump)
			else:
				i.erase("load_heat")
			for n in i.tests.size():
				_show_test(n + 1)
		"pothole", "trench":
			_show_hole()
		"crack":
			for k in _lines.size():
				_show_crack(k)
		"manhole":
			if i.step.has("free"):
				_show_collar()
			_show_ring()
	return true


# ---------------------------------------------------------------- what the job needs

func card_line(j: Dictionary) -> String:
	if riding:
		var line := "%s, %d ft/min" % [riding.spec(0), roundi(absf(riding.v) * 197.0)]
		match riding.kind:
			"paver": line += ". %.0f tons, screed %d°F" % [riding.mix, roundi(riding.screed)] + (", laying" if riding.on else "")
			"roller":
				var c := lay.cell(riding.s, riding.x)
				line += ". Water %s" % ("on" if riding.on else "off") + (". Here %d°F, %d passes" % [roundi(lay.heat[c]), lay.passes[c]] if c >= 0 and lay.laid[c] > 0.5 else "")
			_: line += ". %s" % ("Working" if riding.on else "Not working")
		return line
	if j.kind == "crack" and at_job:
		return "Kettle %d°F" % roundi(j.info.kettle)
	return ""


func hints() -> Array:
	if riding:
		return [[Keys.both("forward", "back"), "drive"], [Keys.both("left", "right"), "steer"], [Keys.title("work"), (riding.spec(7)[1 if riding.on else 0] as String).to_lower()], [Keys.title("down"), "climb down"]]
	if Kit.tool == "meter" and big():
		return [[Keys.title("work"), "keep the reading"]]
	return []


func checks() -> Array:
	var i: Dictionary = active.info
	var s: Dictionary = i.get("step", {})
	match active.kind:
		"overlay", "mill_fill":
			var l := [["Swept clean", done("broom") or done("paver")], ["Tacked all over", done("tack")], ["New mat down", done("paver")], ["Every part of it rolled", done("roller")], ["Three density tests", (i.get("tests", []) as Array).size() >= 3]]
			if active.kind == "mill_fill":
				l.push_front(["Milled", done("mill")])
			return l
		"pothole", "trench":
			if hole().has("leak"):
				return [["Cut back to solid pavement", s.has("cut")], ["Water department called", s.has("call")], ["Steel plate over the hole", s.has("steel")]]
			return ([["Mud out, new stone in", s.has("stone")]] if hole().has("base") else []) + [["Cut back to solid pavement", s.has("cut")], ["Clean, dry and tacked", s.has("tack")], ["Filled and tight", s.has("tight")], ["Joint sealed", s.has("seal")]]
		"crack":
			var n: int = (i.get("cracks", []) as Array).filter(func(c: Dictionary) -> bool: return c.sealed).size()
			return [["Cracks sealed, %d of 5" % n, n == 5], ["Burner off", at_job and not i.lit]]
		"manhole": return [["Frame raised", s.has("raised") and absf(float(i.gap)) < 0.26], ["Packed with hot mix", s.has("packed")], ["Checked with the straightedge", s.has("checked")]]
		"screed_fuse", "screed_igniter": return [["Screed gets hot", at_job and float(i.heat) > 150.0], ["Burner back off", at_job and not i.lit and s.has("new_fuse" if active.kind == "screed_fuse" else "new_igniter")]]
	return []


func _craft(notes: Array) -> int:
	var mark := 40
	var i: Dictionary = active.info
	for q: Array in [["cold_seal", 4, "You tried the sealer before it was hot"], ["wrong_riser", 8, "The first riser didn't fit"], ["needless", 10, "You replaced a good part"], ["good_load_back", 6, "You sent a good load back"]]:
		if did(q[0]):
			mark -= q[1] * mini(2, did(q[0]))
			notes.append([-q[1], q[2]])
	if big() and lay:
		if float(i.get("laid_heat", 300.0)) < 250.0:
			mark -= 15
			notes.append([-15, "You laid a load that came at %d°F" % roundi(i.laid_heat)])
		var ok := lay.good()
		if ok < 0.85:
			var cost := 8 if ok > 0.6 else 18
			mark -= cost
			notes.append([-cost, "Only %d percent of the mat is as tight as it should be" % roundi(ok * 100.0)])
		if Lay.share_of(lay.torn, 0.3) > 0.08:
			mark -= 10
			notes.append([-10, "The mat is torn: a cold screed, too much speed, or dry drums"])
	return mark
