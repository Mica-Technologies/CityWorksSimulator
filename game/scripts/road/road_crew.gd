class_name RoadCrew
extends Crew
## The city's road crew: potholes, cracks, painted lines, crosswalks and words, saw cuts for loops, and stop signs that
## have been knocked down. A patch truck from the Public Works Yard carries the tools. Work in the street needs its signs
## and cones first, and the lane opens again only when the paint is dry and everything is back on the truck.

const KINDS := {
	"pothole": ["Pothole", ["A driver lost a hubcap in it this morning.", "It's been there since the thaw, and by now it has a name.", "The bus driver goes around it. The next car didn't."], 16, 210, 0, "Pothole"],
	"signdown": ["Stop sign down", ["Somebody drove over the stop sign and kept going.", "The stop sign is lying in the grass. People aren't stopping."], 12, 220, 0, "Stop sign down"],
	"debris": ["Something in the road", ["There's half a truck tire all over the lane. Cars are swerving around it.", "I hit a piece of tire back there and it took my fog light."], 10, 170, 0, "Something in the road"],
	"cracks": ["Seal the cracks", ["Water gets in, and in January it breaks the road. Seal them while it's dry.", "The road is solid, but it's opening up. Seal what you find."], 14, 230, 0, "Seal the cracks"],
	"crosswalk": ["Paint a crosswalk", ["The other half was done yesterday. Finish it before school is out.", "Half a crosswalk doesn't help anybody. Paint the rest."], 16, 260, 1, "Paint a crosswalk"],
	"potholes": ["A row of potholes", ["Three of them in one lane, like stepping stones.", "They've been patched twice by somebody in a hurry."], 26, 380, 2, "A row of potholes"],
	"stencil": ["Paint SLOW on the road", ["People come over this hill at fifty. Paint SLOW in the lane.", "The neighbors asked for a word on the road. SLOW, white, eight feet tall."], 16, 270, 2, "Paint SLOW on the road"],
	"centre": ["Center line worn away", ["You can't see the yellow when it rains.", "Two cars met in the middle last week. The line is nearly gone."], 16, 310, 2, "Center line worn away"],
	"loopcut": ["Cut in a loop", ["The signal shop wants a loop here. Saw it, wire it, seal it. They'll do the splice.", "The old loop is torn. Cut a new six by six and bring the wire to the curb."], 22, 420, 3, "Cut in a loop"],
	"lanes": ["Lane lines worn away", ["People drift from lane to lane because the dashes are gone.", "Repaint the dashes where they were. Don't paint the gaps."], 18, 390, 3, "Lane lines worn away"],
}
## The other forms of some of them: see Forms.
const FORMS := {
	"pothole": {
		"deep": ["Deep pothole", ["It isn't wide, but it goes down forever. I heard my rim hit the bottom.", "Two hubcaps and a muffler are lying next to this one. It's deep."], 3, 30],
		"wide": ["The surface has peeled off", ["The top came off in one big piece. It isn't deep, but everybody brakes for it.", "There's a bare patch the size of a door, and it gets wider every week."], 2, 20],
		"two": ["Two potholes", ["There are two of them side by side. You miss one and you hit the other.", "One hole last month, two now. They'll shake hands by Friday."], 6, 60],
		"old": ["Patch falling apart", ["Somebody filled this hole in the winter, and now the patch is coming out in chunks.", "The cold patch didn't hold. There are black lumps all over the road."], 3, 30],
	},
	"signdown": {
		"gone": ["Stop sign missing", ["There's a post at our corner and nothing on it. Somebody took the stop sign.", "The stop sign is gone. The post is still there, and nobody is stopping."], -3, -20],
		"turned": ["Stop sign turned around", ["The stop sign on our corner spins in the wind. Right now it's facing somebody's garden.", "Your stop sign is hanging sideways by one bolt. You can't read it from the street."], -4, -40],
		"tagged": ["Stop sign painted over", ["Kids spray painted the stop sign. You can hardly tell what it is, and at night you can't.", "The stop sign has scribbles all over it. My mother drove right through."], -1, 0],
	},
	"debris": {
		"ladder": ["Ladder in the road", ["A ladder came off somebody's roof rack. It's lying across the lane.", "There's an aluminum ladder in the lane. Whoever lost it didn't notice."], 0, 0],
		"boards": ["Boards in the road", ["Somebody lost a load of lumber, and the boards have nails in them.", "There are two-by-fours all over the lane, nails up."], 1, 10],
		"gravel": ["Gravel on the road", ["A dump truck went around the corner with its gate open. Now there's gravel all over the lane.", "It's like driving on marbles out here. A motorcycle almost went down."], 1, 10],
	},
	"cracks": {
		"joint": ["Seal the joint", ["The seam between the two passes of the paver has opened up. It's one long crack.", "One crack, straight down the lane. Get it before the water does."], 0, 0],
		"across": ["Seal the cracks", ["The road has cracked from side to side, every ten feet or so.", "Cold weather did this. Cracks straight across the lane, four in a row."], 0, 0],
	},
	"crosswalk": {
		"lines": ["Paint a crosswalk", ["This one is just two lines across. The other half is dry, so finish it.", "Two white lines, a foot wide. The far side was done yesterday."], -2, -10],
	},
	"stencil": {
		"limit": ["Paint the speed limit on the road", ["The neighbors want the speed limit on the pavement, big and white.", "They can't miss it if they drive over it. Paint the limit in the lane."], -3, -20],
	},
}
const LITTER := {"": ["scrap_tire", 3], "ladder": ["scrap_ladder", 1], "boards": ["scrap_board", 4], "gravel": ["gravel", 4]}     # what lies there, and how many
const COVER := [4.0, 34.0]           # how far short of what lies in the lane the truck belongs
const PARTS := {"mix": ["Hot asphalt, for one hole", 38, 6], "tack": ["Can of tack coat", 18, 3], "sealant": ["Joint sealant", 31, 3], "white": ["White traffic paint", 44, 3], "yellow": ["Yellow traffic paint", 46, 2], "loop_wire": ["Loop wire", 27, 2], "post": ["Sign post", 38, 2], "stop_face": ["Stop sign face", 64, 2]}
const NEEDS := {"tack": "tack", "sealer": "sealant", "wire": "loop_wire", "post": "post", "face": "stop_face", "gun": "white"}
const PAINT := {"white": Color(0.73, 0.73, 0.71), "yellow": Color(0.86, 0.60, 0.07)}
const SCOOP := 0.0036                # cubic metres of tight asphalt on a shovel
const LONG := {"pothole": 1.5, "potholes": 9.0, "debris": 7.0, "cracks": 13.0, "crosswalk": 3.0, "stencil": 2.4, "centre": 26.0, "lanes": 27.5, "loopcut": 2.2}
const WET := 0.5

var truck: RoadTruck
var hands: RoadHands
var zone: ZoneSite
var patches: Array[RoadPatch] = []
var strips: Array[RoadStrip] = []
var slots: Array[RoadSlot] = []
var panels: Array[RoadPanel] = []
var sign_: RoadSign
var litter: Array = []               # what lies in the lane, piece by piece: a Usable or a heap of gravel, null when it is gone
var holes := 0                       # mended since the first day
var painted := 0.0                   # metres of line
var signs := 0
var _scene: Node3D
var _spill := 0.0
var _bare := 0.0
var _had := {}                       # kind -> the form it had last


func _init() -> void:
	id = "road"
	title = "Road crew"
	icon = "cone"
	group = "Streets and signals"
	company = "City Highway Division"
	blurb = "Potholes, paint, saw cuts and signs, behind your own cones."
	pitch = "You take care of the city's streets. Close a lane with signs and cones, then fill potholes with hot asphalt, seal cracks, push the line striper, spray crosswalks through a template, saw a loop into the road, or put a stop sign back up. Then open the lane again."
	home = Maps.at("dpw")
	levels = ["Laborer", "Equipment operator", "Skilled operator", "Working foreman", "Road superintendent"]
	parts = PARTS
	tools = ["Hands", "Keys", "Level"]
	vehicle = "truck"
	opinion = "What drivers think of the roads"
	guide = GUIDE
	helper = RoadCoach.new()


func _wire() -> void:
	hands = RoadHands.of(game.player)
	hands.worked.connect(_worked)
	hands.stopped.connect(func(tool: String) -> void:
		if tool == "striper":
			for s in strips:
				s.lift())
	hands.clicked.connect(_clicked)
	GameState.deed.connect(func(what: String, _s: Variant, info: Variant) -> void:
		if mine() and what == "bump":
			blame(4 if float(info) < 6.0 else 8, "Hit something with the truck"))


func kinds() -> Dictionary:
	return KINDS


func forms() -> Dictionary:
	return FORMS


func form() -> String:
	return Forms.of(active, FORMS)


func alike(_kind: String) -> Array:
	return []


func scenery() -> Array:
	return [_scene] if is_instance_valid(_scene) else []


func in_the_way() -> Array:
	return zone.obstacles() if is_instance_valid(zone) else _lying()


## Cars go round what lies in the lane, those that see it.
func _lying() -> Array:
	return litter.filter(func(n: Variant) -> bool: return is_instance_valid(n)).map(func(n: Node3D) -> Array: return [n.global_position, 0.6, true])


func outfit() -> void:
	var old := game.truck
	truck = RoadTruck.make()
	truck.traffic = game.main.traffic
	truck.world = game.main.world
	game.add_child(truck)
	truck.global_transform = old.global_transform
	truck._basis_y = old.global_rotation.y
	game.truck = truck
	GameState.truck = truck
	old.set_cones(false)
	old.queue_free()
	truck.wanted.connect(grab)


func berth() -> Array:
	var b := base()
	return [b.at(37.5, 0.0, 4.0), Vector3.RIGHT] if b else []


# ---------------------------------------------------------------- finding work

func _edges(classes: Array, long: float) -> Array:
	var home_: Vector3 = base().at(27.0, 0.0, 30.0) if base() else Vector3.ZERO
	var out := []
	var net: Dictionary = game.main.world.net
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if not e.cls in classes or float(e.len) < long or e.d == "rural" or e.get("oneway", false):
			continue
		var p: Array = TrashRoute.on(e, float(e.len) / 2.0)
		if Vector2(p[0].x - home_.x, p[0].y - home_.z).length() < 2300.0:
			out.append(i)
	return out


func _find_place(j: Dictionary) -> void:
	j.seed = _rng.randi() % 100000
	Forms.deal(j, FORMS, _rng, _had)
	if j.kind == "signdown":
		_find_sign(j)
		return
	var many: bool = j.kind == "lanes"
	var on: Array = {"centre": ["collector"], "loopcut": ["collector"], "potholes": ["collector", "local"], "stencil": ["local", "collector"], "lanes": ["major"], "pothole": ["local", "collector"], "debris": ["collector", "local"]}.get(j.kind, ["local"])
	var long: float = LONG[j.kind]
	var clear_ := 95.0 if j.kind in ["centre", "lanes"] else 24.0      # away from where the lines open for a turn lane
	var list := _edges(on, clear_ * 2.0 + long + 6.0)
	list = list.filter(func(q: int) -> bool: return _span(j.kind, game.main.world.net.edges[q], clear_)[1] > 0.0)
	if list.is_empty():
		return
	for t in 60:
		var i: int = list[_rng.randi() % list.size()]
		var e: Dictionary = game.main.world.net.edges[i]
		var side := 1.0 if _rng.randf() < 0.5 else -1.0
		var l := float(e.len)
		# `s` is where a car in the closed lane comes upon the work.
		var in_ := _span(j.kind, e, clear_)
		var u := _rng.randf_range(in_[0], in_[0] + in_[1])
		var s := u if side > 0.0 else l - u
		# On a bend the lines and the truck fit badly.
		var a := WorkZone.heading(e, s - 12.0)
		if a.dot(WorkZone.heading(e, s + 24.0 * side)) < 0.985:
			continue
		if ZoneStreet.of(game.main.world.net, i).refuses(closure(j.kind, e, u - 1.5), s - side * 1.5, side, ZoneStreet.stops(game.main.world.info.dir)) != "":
			continue
		j.edge = i
		j.side = side
		j.s = s
		var p: Array = TrashRoute.on(e, s)
		j.at = Vector3(p[0].x, 0, p[0].y)
		j.spot = e.name
		return


## Where the work can begin on a street, as its lane runs: [from, how much farther].
static func _span(kind: String, e: Dictionary, clear_: float) -> Array:
	var g := closure(kind, e, 0.0)
	var lo := maxf(ZonePlan.before(g) + 1.5, clear_)
	return [lo, float(e.len) - maxf(ZonePlan.after(g), clear_ + float(LONG[kind])) - lo]


## The work zone of a job, in numbers. It reaches on past the work, for the truck. `begins` is how far from the corner.
static func closure(kind: String, e: Dictionary, begins: float) -> Dictionary:
	var long := float(LONG[kind]) + 14.5
	var g := ZonePlan.shape("lane" if int(e.n) > 1 else ZonePlan.two_way(e, long), e.cls, int(e.mph), e.d == "rural", long, 0.0)
	if kind == "centre":
		g.line = -0.55           # the lines in the middle are inside it
		g.across = float(g.kerb) + 0.55
	g.over = false               # it is gone again in an hour
	return ZonePlan.buffered(g, begins)


func _find_sign(j: Dictionary) -> void:
	var net: Dictionary = game.main.world.net
	var home_: Vector3 = base().at(27.0, 0.0, 30.0) if base() else Vector3.ZERO
	var list := []
	# Not one with lights of its own: that is no job for a post and a hammer.
	var lights := {}
	for q: Dictionary in net.get("stop_lights", []):
		lights[Vector2i(int(q.node), int(q.leg))] = true
	for i in net.nodes.size():
		var n: Dictionary = net.nodes[i]
		if n.ctl != "stop" or n.d == "rural" or n.legs.size() < 3 or Vector2(n.p[0] - home_.x, n.p[2] - home_.z).length() > 2300.0:
			continue
		for k: int in n.legs.size():
			var l: Dictionary = n.legs[k]
			if l.stops and net.edges[l.e].cls == "local" and not lights.has(Vector2i(i, k)):
				list.append([n, l])
	if list.is_empty():
		return
	var q: Array = list[_rng.randi() % list.size()]
	var d := Vector3(q[1].d[0], 0, q[1].d[1])
	var r := (-d).cross(Vector3.UP)
	j.at = Vector3(q[0].p[0], 0, q[0].p[2]) + d * (float(q[1].cut) + 3.0) + r * 4.95
	j.out = [d.x, d.z]
	j.spot = net.edges[q[1].e].name


# ---------------------------------------------------------------- setting it up

func edge() -> Dictionary:
	return game.main.world.net.edges[active.edge]


## A place at the work: `u` along it the way the lane runs, `x` from the middle of the street to the kerb.
func at_(u: float, x: float) -> Vector3:
	return WorkZone.spot(game.main.world, edge(), float(active.s) + float(active.side) * u, float(active.side) * x)


func ahead_() -> Vector3:
	return WorkZone.heading(edge(), active.s) * float(active.side)


## Lies flat on the road there, its -Z the way the lane runs.
func seat(u: float, x: float) -> Transform3D:
	var p := at_(u, x)
	var f := (at_(u + 0.4, x) - at_(u - 0.4, x)).normalized()
	var r := (at_(u, x + 0.4) - at_(u, x - 0.4)).normalized()
	return Transform3D(Basis.looking_at(f, r.cross(f)), p)


func go_to(j: Dictionary) -> void:
	await game._travel(spot(j).name, spot(j).at, true, func() -> Array:
		if is_same(j, active):
			raise_()
		if is_same(j, active) and j.kind == "debris" and built():
			_make_room()
			return parking()
		if sign_ or zone == null:
			return game.kerbside(j.at)
		_make_room()
		return parking())


## Whoever would have been driving where the truck now stands has gone by already.
func _make_room() -> void:
	var t: Traffic = game.main.traffic
	var f := ahead_()
	var mid: Vector3 = at_(float(LONG[active.kind]) / 2.0, _kerb() / 2.0) if active.kind != "debris" else parking()[0]
	for i in range(t.cars.size() - 1, -1, -1):
		var d: Vector3 = t.cars[i].pos - mid
		if absf(d.dot(f)) < 45.0 and d.length() < 50.0 and t.cars[i].dir.dot(f) > 0.6:
			t._remove(i)


## Where the truck stands: just past the work, its hot box towards it.
func parking() -> Array:
	if active.kind == "debris":
		# In the lane and short of it: its lights are what drivers see first.
		return [at_(-13.0, _kerb() - 2.1), ahead_()]
	return [at_(float(LONG[active.kind]) + 6.2, zone.kerb - (1.85 if not zone.many else 2.1)), ahead_()]


func _kerb() -> float:
	return zone.kerb if zone else float(closure(active.kind, edge(), 0.0).kerb)


## Whether the truck stands between the traffic and what lies in the lane.
func covers() -> bool:
	var q := TrashRoute.beside(edge(), Vector2(truck.global_position.x, truck.global_position.z))
	var u := (float(q[0]) - float(active.s)) * float(active.side)
	var x := float(q[1]) * float(active.side)
	return u < -COVER[0] and u > -COVER[1] and x > 0.2 and x < _kerb() + 0.6


func _set_the_scene() -> void:
	active.info = {}
	if is_instance_valid(_scene):
		_scene.queue_free()
	_scene = null
	hands.reset()
	truck.reset()
	truck.hot = active.kind in ["pothole", "potholes"]
	# Paint and sealant want a dry road: the job is planned for a dry spell.
	if active.kind not in ["pothole", "potholes", "signdown", "debris"] and (Party.host or not Party.on):
		game.main.sky.weather = mini(game.main.sky.weather, 1)
		game._weather_t = maxf(game._weather_t, 1500.0)
	if truck.hot and not practice:
		_spend("mix", 1 if active.kind == "pothole" else 3)


func _spend(part: String, n := 1) -> void:
	Kit.use_up(part, mini(n, int(Kit.stock.get(part, 0))))
	Kit.stock[part] = maxi(0, int(Kit.stock.get(part, 0)) - n)
	Kit.spent += float(PARTS[part][1]) * n


## The signs and cones that belong round the work, for the truck as well.
func _lay_out(parent: Node3D) -> ZoneSite:
	var e := edge()
	var d: float = active.side
	var from := float(active.s) - d * 1.5
	var z := ZoneSite.lay(parent, game.main.world, game.main.traffic, active.edge, d, from, closure(active.kind, e, from if d > 0.0 else float(e.len) - from))
	z.staffed = true
	return z


## The road is there to be worked on once the ground is.
func raise_() -> void:
	if is_instance_valid(_scene) or active.is_empty():
		return
	var w: World = game.main.world
	if w.ground(active.at, -99.0) < -90.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = active.seed
	if active.kind == "signdown":
		var t: Variant = RoadSign.nearest(w, active.at)
		if t == null:
			return
		_scene = Node3D.new()
		game.main.add_child(_scene)
		var at: Vector3 = t.origin
		at.y = w.ground(at, at.y, at.y + 1.0)
		active.at = at
		sign_ = RoadSign.make(_scene, w, at, Vector3(active.out[0], 0, active.out[1]), form())
		sign_.hide_old()
		if sign_.fallen:
			sign_.fallen.act = func() -> void:
				if hands.held != "":
					GameState.toast.emit("Your hands are full. Put it back first.", "warn")
					return
				_begun(false)
				hands.take("scrap" if form() == "" else "scrap_face")
				sign_.fallen.get_parent().queue_free()
				sign_.fallen = null
		sign_.changed.connect(func(what: String) -> void:
			_begun(false)
			deed(what)
			if what == "driven":
				GameState.toast.emit("Down to its mark.", "good"))
		hands.home = _scene
		return
	_scene = Node3D.new()
	game.main.add_child(_scene)
	hands.home = _scene
	if active.kind == "debris":
		_strew(rng)
		return
	var e := edge()
	var long: float = LONG[active.kind]
	var many: bool = int(e.n) > 1
	var line := (5.3 if e.cls == "major" else 4.95) if many else 0.0
	zone = _lay_out(_scene)
	zone.placed.connect(func(_k: String, _left: int) -> void:
		if zone.complete() and not active.info.has("out"):
			active.info.out = true
			GameState.toast.emit("The lane is closed and the signs are out.", "good"))
	zone.reached.connect(_reach)
	match active.kind:
		"pothole", "potholes":
			if form() == "two":
				for i in 2:
					patches.append(RoadPatch.make(_scene, seat(0.4 + i * 1.3, 1.35 + i * 1.25), int(active.seed) + i, 0.9))
			else:
				for i in 1 if active.kind == "pothole" else 3:
					var f := seat(0.7 + i * 3.6, rng.randf_range(1.5, 2.5))
					patches.append(RoadPatch.make(_scene, f, int(active.seed) + i, rng.randf_range(0.9, 1.1), form()))
		"cracks":
			var lines := []
			if form() == "joint":
				var way := PackedVector3Array()
				for k in 36:
					way.append(at_(0.4 + k * 0.33, 2.0 + 0.05 * sin(k * 0.9) + rng.randf_range(-0.03, 0.03)))
				lines.append(way)
			elif form() == "across":
				for i in 4:
					var u := 0.8 + i * 3.4
					var way := PackedVector3Array()
					for k in 10:
						way.append(at_(u, 0.6 + k * 0.32))
						u += rng.randf_range(-0.10, 0.10)
					lines.append(way)
			for i in 3 if form() == "" else 0:
				var u := 0.4 + i * 4.3
				var x := rng.randf_range(1.0, 2.0)
				var across := i == 1
				var way := PackedVector3Array()
				for k in 13:
					way.append(at_(u, x))
					if across:
						x += rng.randf_range(0.10, 0.20)
						u += rng.randf_range(-0.12, 0.16)
					else:
						u += rng.randf_range(0.20, 0.36)
						x = clampf(x + rng.randf_range(-0.16, 0.18), 0.6, 3.4)
					if x > 3.6:
						break
				lines.append(way)
			slots.append(RoadSlot.make(_scene, lines, RoadSlot.CRACK))
		"loopcut":
			var way := PackedVector3Array()
			var r := 0.25
			for q: Array in [[0.2 + r, 0.85], [2.0 - r, 0.85], [2.0, 0.85 + r], [2.0, 2.65 - r], [2.0 - r, 2.65], [1.1, 2.65], [0.2 + r, 2.65], [0.2, 2.65 - r], [0.2, 0.85 + r], [0.2 + r, 0.85]]:
				way.append(at_(q[0], q[1]))
			slots.append(RoadSlot.make(_scene, [way, PackedVector3Array([at_(1.1, 2.65), at_(1.1, zone.kerb - 0.12)])], RoadSlot.LOOP))
		"crosswalk" when form() == "lines":
			for i in 4:
				var p := RoadPanel.make(_scene, seat(0.3 if i % 2 == 0 else 2.7, 2.1 if i < 2 else -2.1), Vector2(3.0, 0.3))
				if i < 2:
					panels.append(p)
				else:
					p.finish()
		"crosswalk":
			for i in 6:
				var x := 0.6 + 1.2 * (i % 3)
				var p := RoadPanel.make(_scene, seat(1.5, x if i < 3 else -x), Vector2(0.6, 3.0))
				if i < 3:
					panels.append(p)
				else:
					p.finish()
		"stencil":
			var word := "SLOW" if form() == "" else str(int(e.mph))
			for i in word.length():
				panels.append(RoadPanel.make(_scene, seat(1.2, (2.1 if edge().cls == "local" else 1.68) + (i - (word.length() - 1) / 2.0) * (0.64 if edge().cls == "local" else 0.60)), Vector2(0.50, 2.40), word[i]))
		"centre", "lanes":
			var way := PackedVector3Array()
			for i in int(long) + 1:
				way.append(at_(i, line))
			var strip := RoadStrip.make(_scene, way, [-0.1, 0.1] if not many else [0.0], PAINT["white" if many else "yellow"], 0.10, 3.05 if many else 0.0, 9.15 if many else 0.0)
			strip.wants = "yellow" if not many else "white"
			if many:
				strip.phase = _old_dash(strip)
			strips.append(strip)


## What fell off somebody's truck, spread over the lane.
func _strew(rng: RandomNumberGenerator) -> void:
	var q: Array = LITTER[form()]
	var left: Array = active.info.get_or_add("left", [])
	litter.clear()
	for i in int(q[1]):
		if left.size() <= i:
			left.append(1.0)
		var f := seat(0.6 + i * 1.7, rng.randf_range(1.3, 2.7))
		f.basis = f.basis * Basis(Vector3.UP, 1.35 if q[0] == "scrap_ladder" else rng.randf() * TAU)
		if float(left[i]) <= 0.0:
			litter.append(null)
			continue
		var n := MeshInstance3D.new()
		n.mesh = RoadModels.tool(q[0])
		n.set_instance_shader_parameter("dirt", 0.4)
		_scene.add_child(n)
		n.global_transform = f
		litter.append(n)
		if q[0] == "gravel":
			_heap(i)
		else:
			Usable.make(n, Vector3(0, 0.1, 0), Vector3(0.6, 0.3, 2.8) if q[0] == "scrap_ladder" else Vector3(0.45, 0.35, 1.3), RoadHands.SCRAP[q[0]], _take_up.bind(i), "Pick it up").reach = 3.0


## Something from the road, into the hands: as many of a kind as they hold.
func _take_up(i: int) -> void:
	var k: String = LITTER[form()][0]
	if hands.held not in ["", k] or hands.held == k and k != "scrap_board":
		GameState.toast.emit("Your hands are full. Put it on the truck first.", "warn")
		return
	_in_the_lane()
	active.info.left[i] = 0.0
	(litter[i] as Node3D).queue_free()
	litter[i] = null
	hands.take(k, hands.count + 1)
	hands.hit("plate" if k == "scrap_ladder" else "heap", -10.0)


func _in_the_lane() -> void:
	_begun(false)
	if not covers():
		blame(10, "Worked in the lane without the truck behind you")


## Gravel gets less as it is blown to the side.
func _heap(i: int) -> void:
	var v := float(active.info.left[i])
	if v <= 0.0:
		(litter[i] as Node3D).queue_free()
		litter[i] = null
	else:
		(litter[i] as Node3D).scale = Vector3(lerpf(0.5, 1.0, v), lerpf(0.4, 1.0, v), lerpf(0.5, 1.0, v))


## Where the walk-through points: the piece of it that is nearest.
func next_piece() -> Node3D:
	return helper.nearest("litter", litter.filter(func(n: Variant) -> bool: return is_instance_valid(n)))


## Where the worn dashes begin, along the new line: they are looked for in the road itself.
func _old_dash(strip: RoadStrip) -> float:
	var w: World = game.main.world
	var found := []
	var white: Material = Mats.of("paint_white")
	for root: Variant in w._near.values():
		if not root is Node3D or root.get_child_count() == 0 or not root.get_child(0) is MeshInstance3D:
			continue
		var m: Mesh = root.get_child(0).mesh
		for i in m.get_surface_count():
			if m.surface_get_material(i) != white:
				continue
			for v: Vector3 in m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = root.global_transform * v
				if p.distance_to(strip.pts[0]) > strip.length + 14.0:
					continue
				var q := strip.beside(p)
				if absf(q[1]) < 0.09 and q[0] > 0.02 and q[0] < strip.length - 0.02:
					found.append(q[0])
	found.sort()
	for i in found.size():
		for k in range(i + 1, found.size()):
			var gap: float = found[k] - found[i]
			if absf(gap - 3.05) < 0.12 and not found.slice(0, i).any(func(o: float) -> bool: return found[i] - o > 0.2 and found[i] - o < 8.0):
				return found[i]
	return 1.0


# ---------------------------------------------------------------- a job half done

const KEPT := {
	"patches": ["dirt", "tack", "fill", "tight", "heat"], "slots": ["stage", "part", "bead", "stray"], "panels": ["coat", "miss", "loose", "wet", "smeared", "laid"],
}


func built() -> bool:
	return is_instance_valid(_scene)


func pack_job() -> Dictionary:
	var d := _as_it_stands()
	if not built():
		return d
	d.board = truck.mode
	d.paint = hands.paint
	d.spill = [_spill, _bare]
	# What they hold goes back on the truck, or in the box if it is a part.
	d.out = hands.lying.map(func(n: Node3D) -> String: return n.get_meta("what", "")) + [hands.held]
	for k: String in KEPT:
		d[k] = (get(k) as Array).map(func(o: Object) -> Dictionary: return Unfinished.props(o, KEPT[k]))
	d.strips = strips.map(func(s: RoadStrip) -> Dictionary: return s.kept())
	if zone:
		d.zone = zone.kept()
	if sign_:
		d.sign = sign_.kept()
	return d


func unpack_job(d: Dictionary) -> bool:
	super(d)
	if not d.has("board"):
		return true
	truck.mode = d.board
	hands.paint = d.paint
	_spill = d.spill[0]
	_bare = d.spill[1]
	var kept: Array = active.deeds.duplicate(true)
	for k: String in KEPT:
		var list: Array = get(k)
		if list.size() != d[k].size():
			return false
		for i in list.size():
			Unfinished.set_props(list[i], d[k][i])
			list[i]._stale = true
	for p in panels:
		p.lay(p.laid)
		if p.laid:
			truck.out("template", true)
	for i in strips.size():
		strips[i].keep(d.strips[i])
	if active.kind == "debris":
		for i in litter.size():
			if litter[i] == null or float(active.info.left[i]) >= 1.0:
				continue
			if LITTER[form()][0] == "gravel":
				_heap(i)
			else:
				litter[i].queue_free()
				litter[i] = null
	if zone and d.has("zone"):
		zone.keep(d.zone)
		for n: Node3D in zone._all():
			truck.out(n.get_meta("kind"), true)
	if sign_ and d.has("sign"):
		sign_.keep(d.sign)
	active.deeds = kept
	for k: String in d.out:
		if k in ["post", "face"] or k == "wire" and not slots.any(func(q: RoadSlot) -> bool: return q.stages.has("wire") and q.through("wire") > 0.0):
			_refund(NEEDS[k])
	return true


func _clear_the_scene() -> void:
	hands.reset()
	hands.home = null
	if zone:
		zone.clear()
		zone = null
	if sign_:
		sign_.clear()
		sign_ = null
	if not active.has("closing") and is_instance_valid(_scene):
		_scene.queue_free()
		_scene = null
	patches.clear()
	strips.clear()
	slots.clear()
	panels.clear()
	litter.clear()
	if truck:
		truck.reset()
		truck.hot = false
		truck.mode = "off"


# ---------------------------------------------------------------- tools on and off the truck

## Somebody reaches for what hangs on the truck, or brings it back.
func grab(what: String) -> void:
	var h := hands
	var say := func(t: String) -> void: GameState.toast.emit(t, "warn")
	if what == "mix":
		if h.held != "shovel":
			say.call("Take the shovel first.")
		elif h.load_ > 0.0:
			say.call("The shovel is full.")
		elif not truck.hot:
			say.call("The hot box is empty. It only gets filled on days you patch.")
		else:
			h.scoop(SCOOP, RoadTruck.HOT_AT)
		return
	if what == "scrap":
		if not RoadHands.SCRAP.has(h.held):
			say.call("Broken signs and whatever you pick up off the road go here.")
			return
		h.give()
		h.hit("plate", -10.0)
		if sign_:
			sign_.gone = true
			deed("scrap")
		return
	if h.held == what:
		if RoadTruck.HOLDS.has(what) and h.count < h.most(what) and truck.has(what):
			var n := mini(h.most(what) - h.count, int(truck.stock[what]))
			truck.out(what, true, n)
			h.take(what, h.count + n)
			return
		truck.out(what, false, h.count)
		# Wire that lies in the slot is not put back with what is left of the roll.
		if what in ["post", "face", "wire"] and not (what == "wire" and slots.any(func(q: RoadSlot) -> bool: return q.stages.has("wire") and q.through("wire") > 0.0)):
			_refund(NEEDS[what])
		h.give()
		h.hit("cone" if what == "cone" else "shovel", -12.0)
		return
	if h.held != "":
		say.call("Your hands are full. Put it back first.")
		return
	if not truck.has(what):
		say.call("It isn't here. It's out on the road somewhere.")
		return
	var part: String = NEEDS.get(what, "")
	if what == "striper":
		part = h.paint
	if part != "" and not active.is_empty():
		var used: Array = active.info.get_or_add("used", [])
		if not part in used or what in ["post", "face"]:
			if int(Kit.stock.get(part, 0)) <= 0:
				say.call("No %s left. Order some at the yard." % Kit.low(part))
				return
			used.append(part)
			_spend(part)
	var n := 1
	if RoadTruck.HOLDS.has(what):
		n = mini(h.most(what), int(truck.stock[what]))
	truck.out(what, true, n)
	h.take(what, n)
	h.hit("shovel", -14.0)


func _refund(part: String) -> void:
	if active.is_empty() or not active.info.has("used"):
		return
	active.info.used.erase(part)
	Kit.stock[part] = int(Kit.stock.get(part, 0)) + 1
	Kit.use_up(part, -1)
	Kit.spent -= float(PARTS[part][1])


## Takes up a cone or a sign that stands in the street.
func _reach(n: Node3D) -> void:
	var k: String = n.get_meta("kind")
	if hands.held != "" and hands.held != k:
		GameState.toast.emit("Your hands are full. Put it back first.", "warn")
		return
	if hands.held == k and hands.count >= hands.most(k):
		GameState.toast.emit("That's as many as you can carry.", "warn")
		return
	zone.take_node(n)
	hands.take(k, hands.count + 1 if hands.held == k else 1)
	hands.hit("cone", -12.0)
	if wet() > 0.0 and not zone.closed():
		blame(6, "Opened the lane on wet paint")


func wet() -> float:
	var t := 0.0
	for s in strips:
		t = maxf(t, s.wet)
	for p in panels:
		t = maxf(t, p.wet)
	return t


# ---------------------------------------------------------------- the work

## What the arrow board has to show here.
func board() -> String:
	return "caution" if zone == null or not zone.many else "left"


## The first time a tool is used: is it safe to?
func _begun(road := true) -> void:
	if active.is_empty():
		return
	var need := board()
	if truck.mode == "off":
		blame(5, "Worked with the arrow board off")
	elif truck.mode != need:
		blame(5, "The arrow board showed the wrong thing")
	if road and zone:
		if not zone.closed():
			blame(15, "Worked in the lane with no cones out")
		elif not zone.missing("sign").is_empty() and not active.info.has("out"):
			blame(8, "Worked with no warning sign up the road")


func _near_patch(at: Vector3, more := 0.35) -> RoadPatch:
	for p in patches:
		if p.near(at, more):
			return p
	return null


func _worked(tool: String, at: Vector3, dir: Vector3, delta: float) -> void:
	if active.is_empty() or not is_instance_valid(_scene):
		if tool == "shovel" and hands.load_ > 0.0:
			hands.empty()
		return
	if active.kind == "debris":
		_blow_off(tool, at, delta)
		return
	if tool != "driver":
		_begun()
	match tool:
		"blower":
			for p in patches:
				p.blow(at, delta)
				if p.clumps() and p.near(at, 0.1) and not active.info.has("stuck"):
					active.info.stuck = true
					GameState.toast.emit("The lumps of the old patch don't move. Dig them out with the shovel.", "warn")
			for s in slots:
				s.work("blower", at, delta)
		"tack":
			var p := _near_patch(at)
			if p:
				p.spray(at, delta)
		"shovel":
			var bad := _near_patch(at, 0.2) if at != Vector3.INF else null
			if hands.load_ <= 0.0 and bad != null and bad.clumps():
				bad.dig(at)
				hands.hit("shovel")
				if not bad.clumps():
					GameState.toast.emit("The old patch is out.", "good")
			elif hands.load_ <= 0.0:
				GameState.toast.emit("The shovel is empty. Hot asphalt is at the back of the truck.", "warn")
			elif at == Vector3.INF:
				hands._once = false
			else:
				var p := _near_patch(at, 0.12)
				if p == null:
					_spill += hands.load_
					deed("spill")
					GameState.toast.emit("That went on the road.", "warn")
				else:
					if p.total() <= 0.0:
						if p.clean() < 0.85:
							_poor("loose", 8, "Filled over loose stone and water")
						if p.tacked() < 0.60:
							_poor("dry", 6, "No tack coat, so the patch won't hold")
					p.drop(at, hands.load_, hands.heat)
				hands.empty()
		"plate":
			var p := _near_patch(at, 0.45)
			if p:
				if p.layer() > RoadPatch.LIFT + 0.02:
					_poor("thick", 5, "Pressed too thick a layer at once")
				p.tamp(at, atan2(-dir.x, -dir.z), delta)
			else:
				_bare += delta
		"saw", "wire", "sealer":
			for s in slots:
				s.work(tool, at, delta)
		"striper":
			for s in strips:
				var q := s.beside(at)
				if absf(q[1]) < 0.7 and q[0] > -0.01:
					if hands.paint != s.wants:
						_poor("colour", 20, "The wrong color")
						s.colour = PAINT[hands.paint]
					elif not right_paint(s):
						s.over(PAINT[s.wants])
						GameState.toast.emit("The wrong color is ground off. Paint this line again from the start.", "info")
					s.spray(at, dir, delta)
				else:
					_spill += delta * 0.01
		"gun":
			for p in panels:
				if p.near(at, 0.12):
					p.spray(at, delta)
		"driver":
			if sign_ and Vector2(at.x - sign_.global_position.x, at.z - sign_.global_position.z).length() < 1.6 or sign_ and _by_sign():
				if sign_.drive():
					hands.hit("drive", 0.0)


## Gravel in the lane goes to the side with the blower. Nothing else does.
func _blow_off(tool: String, at: Vector3, delta: float) -> void:
	if tool != "blower" or at == Vector3.INF:
		return
	_in_the_lane()
	if LITTER[form()][0] != "gravel":
		return
	for i in litter.size():
		if is_instance_valid(litter[i]) and Vector2(at.x - litter[i].global_position.x, at.z - litter[i].global_position.z).length() < 0.6:
			active.info.left[i] = maxf(0.0, float(active.info.left[i]) - delta * 0.7)
			_heap(i)


func _by_sign(far := 2.0) -> bool:
	return sign_ != null and Vector2(sign_.global_position.x - game.player.global_position.x, sign_.global_position.z - game.player.global_position.z).length() < far


## Bad work, once each: [points, what].
func _poor(key: String, points: int, text: String) -> void:
	var p: Dictionary = active.info.get_or_add("poor", {})
	if not p.has(key):
		p[key] = [points, text]
		GameState.toast.emit(text + ".", "warn")


func _clicked(tool: String, at: Vector3) -> void:
	if active.is_empty() or not is_instance_valid(_scene):
		return
	if RoadTruck.HOLDS.has(tool):
		if zone == null:
			GameState.toast.emit("This job doesn't need any. Work from the side of the road.", "warn")
			return
		var say := zone.advice(zone.put(tool, at, (game.player.global_position - at).normalized() * Vector3(1, 0, 1)))
		if say != "":
			GameState.toast.emit(Keys.fill(say) + ".", "warn")
		hands.hit("cone", -10.0)
		hands.count -= 1
		if hands.count <= 0:
			hands.give()
		else:
			hands._look()
		return
	match tool:
		"template", "gun", "":
			var to: RoadPanel = null
			var from: RoadPanel = null
			for p in panels:
				if p.laid:
					from = p
				if p.near(at, 0.0):
					to = p
			if tool == "template" and to and not to.laid:
				_begun()
				to.lay(true)
				hands.give()
				hands.hit("plate", -14.0)
			elif tool == "gun" and to and from and to != from:
				from.lay(false)
				to.lay(true)
				hands.hit("plate", -16.0)
			elif tool == "" and to and to.laid:
				to.lay(false)
				hands.take("template")
		"post":
			if _by_sign(2.4) and sign_.can_stand():
				hands.give()
				sign_.stand_post()
				hands.hit("heap")
			elif _by_sign(2.4):
				GameState.toast.emit("The old stub is still in the hole. Pull it out first.", "warn")
		"face":
			if _by_sign(2.4) and sign_.form == "tagged" and sign_.fallen:
				GameState.toast.emit("Take the old one down first.", "warn")
			elif _by_sign(2.4) and sign_.driven() and sign_.plate == null:
				hands.give()
				sign_.hang(game.player.global_position)
				if sign_.turned > 0.0:
					_poor("turned", 12, "The sign isn't facing the drivers")
			elif _by_sign(2.4):
				GameState.toast.emit("The post isn't down to its mark yet. Drive it in further.", "warn")


func _work(delta: float) -> void:
	if active.is_empty():
		return
	if zone and is_instance_valid(zone):
		(game.main.traffic.obstacles as Array).append_array(zone.obstacles())
		zone.mind(delta)
		zone.guide = helper.on
		var hold := RoadTruck.HOLDS.has(hands.held)
		zone.show_marks(hands.held if hold else "", hands.aim() if hold and zone.guide else Vector3.INF)


func _look() -> void:
	if not is_instance_valid(_scene) and far(active) < 170.0:
		raise_()
	if sign_ and _hide_t <= 0:
		_hide_t = 14
		sign_.hide_old()
	_hide_t -= 1


var _hide_t := 0


# ---------------------------------------------------------------- how it stands

func _done_work() -> Array:
	var out := []
	match active.kind:
		"pothole", "potholes":
			var n := patches.filter(func(p: RoadPatch) -> bool: return p.done()).size()
			out.append(["Filled flush and pressed: %d of %d" % [n, patches.size()] if patches.size() > 1 else "Hole filled flush and pressed", n > 0 and n == patches.size()])
		"cracks":
			out.append(["Cracks blown out", not slots.is_empty() and slots[0].through("blower") > 0.97])
			out.append(["Cracks sealed", not slots.is_empty() and slots[0].done()])
		"loopcut":
			for q: Array in [["saw", "Slot cut"], ["blower", "Slot blown out"], ["wire", "Wire laid"], ["sealer", "Slot sealed"]]:
				out.append([q[1], not slots.is_empty() and slots[0].through(q[0]) > 0.97])
		"crosswalk", "stencil":
			var n := panels.filter(func(p: RoadPanel) -> bool: return p.done()).size()
			var all: int = panels.size() if not panels.is_empty() else {"crosswalk": 3, "crosswalklines": 2, "stencil": 4}.get(active.kind + form(), 2)
			out.append(["%s painted: %d of %d" % [("Lines" if form() == "lines" else "Bars") if active.kind == "crosswalk" else ("Letters" if form() == "" else "Numbers"), n, all], n > 0 and n == panels.size()])
		"centre", "lanes":
			out.append(["Line painted: %d%%" % int((strips[0].covered() if not strips.is_empty() else 0.0) * 100.0), not strips.is_empty() and strips[0].done() and right_paint(strips[0])])
		"signdown":
			if form() == "":
				out.append(["Broken sign and post cleared away", sign_ != null and sign_.gone and sign_.stub == null])
				out.append(["New post driven to its mark", sign_ != null and sign_.driven()])
			elif form() == "tagged":
				out.append(["Old sign taken down", sign_ != null and sign_.gone])
			out.append(["Sign up, two bolts tight", sign_ != null and sign_.bolts == 2])
		"debris":
			var n := litter.count(null)
			out.append(["Lane clear" if litter.size() < 2 else "Cleared: %d of %d" % [n, litter.size()], not litter.is_empty() and n == litter.size()])
	return out


## Yellow between the two directions and white between lanes that go the same way: the other one is not a finished line.
static func right_paint(s: RoadStrip) -> bool:
	return s.colour.is_equal_approx(PAINT[s.wants])


func work_done() -> bool:
	return is_instance_valid(_scene) and _done_work().all(func(q: Array) -> bool: return q[1])


func packed() -> bool:
	return hands.held == "" and hands.lying.is_empty() and truck.all_back()


func checks() -> Array:
	var out := []
	if active.kind not in ["signdown", "debris"]:
		out.append(["Lane closed: signs and cones out", active.info.has("out")])
	out.append_array(_done_work())
	if active.kind in ["signdown", "debris"]:
		out.append(["Tools back on the truck", packed()])
	else:
		out.append(["Lane open again, everything on the truck", active.info.has("out") and zone != null and zone.out() == 0 and packed()])
	return out


func card_line(_j: Dictionary) -> String:
	var w := wet()
	if w > 0.0:
		return "Paint dries in %d s" % ceili(w)
	if active.kind == "debris" and built() and not covers():
		return "Park the truck in the lane, short of it"
	if zone and not active.info.has("out"):
		return "To set out: %d signs, %d cones" % [zone.missing("sign").size(), zone.missing("cone").size()]
	for p in patches:
		if p.total() > 0.0 and not p.done():
			return "Patch: %d F, %d%% pressed, %+.1f in" % [int(p.heat * 1.8 + 32.0), int(p.pressed() * 100.0), p.level()[0] / 25.4]
	return "Arrow board: %s" % truck.mode


func hints() -> Array:
	var k := hands.held
	if k == "":
		return [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("coach"), "walk me through"], [Keys.title("torch"), "light"]]
	var out := []
	if RoadTruck.HOLDS.has(k):
		out.append([Keys.title("use"), "set down"])
	elif k in RoadHands.WORKS:
		out.append([Keys.title("work"), {"shovel": "throw it in" if hands.load_ > 0.0 else "dig", "driver": "strike"}.get(k, "hold: work it")])
	elif k in ["template", "post", "face"]:
		out.append([Keys.title("use"), "put it there"])
	if k == "gun":
		out.append([Keys.title("use"), "move the template to the next"])
	out.append([Keys.title("next_key"), "lay it down"])
	return out


func marks() -> Array:
	var out := []
	if base():
		out.append([base().at(27.0, 0.0, 32.0), "Public Works Yard", Color("3a7a4a")])
	return out


# ---------------------------------------------------------------- the marks

func _craft(notes: Array) -> int:
	var n := 40
	var off := func(points: int, text: String) -> void:
		if points > 0:
			n -= points
			notes.append([-points, text])
	# A callable cannot change what it has caught, so the sum is taken from the notes.
	for k: String in active.info.get("poor", {}):
		off.call(active.info.poor[k][0], active.info.poor[k][1])
	for p in patches:
		var l := p.level()
		if l[0] > 9.0:
			off.call(clampi(int((l[0] - 6.0) / 2.0), 2, 12), "A patch sticks up %.1f in above the road" % (l[0] / 25.4))
		elif l[0] < -5.0:
			off.call(4, "A patch sits %.1f in low" % (-l[0] / 25.4))
		if p.pressed() < 0.93:
			off.call(8, "A patch isn't pressed tight")
	for s in strips:
		if s.wander() > 28.0:
			off.call(clampi(int((s.wander() - 20.0) / 6.0), 2, 12), "The line wanders off by %.1f in" % (s.wander() / 25.4))
		if s.uneven() > 0.2:
			off.call(clampi(int(s.uneven() * 20.0), 3, 10), "Thin and thick paint: keep an even walk")
		if s.stray > 1.5:
			off.call(clampi(int(s.stray), 2, 10), "Paint in the gaps between the dashes" if s.dash > 0.0 else "Paint beside the line")
	for s in slots:
		if s.stray > 0.8:
			off.call(clampi(int(s.stray * 2.0), 2, 10), "Saw cuts beside the line")
		if s.heaped() > 0.25:
			off.call(5, "Sealant piled up above the road")
	var loose := 0.0
	for p in panels:
		loose += p.loose
	if loose > 0.05:
		off.call(clampi(int(loose * 40.0), 3, 14), "Paint outside the template")
	if did("spill") > 0:
		off.call(mini(8, did("spill") * 2), "Asphalt spilled on the road")
	var sum := 0
	for q: Array in notes:
		if q[1] not in active.deeds.filter(func(d: Array) -> bool: return d[0] == "blame").map(func(d: Array) -> String: return d[1][1]):
			sum += int(q[0])
	n = maxi(0, 40 + sum)
	if strips.size() > 0:
		notes.append([0, "%d ft of line, %.1f in off on average" % [int(strips[0].length * 3.281), strips[0].wander() / 25.4]])
	return n


func close(said: String) -> Dictionary:
	active.closing = true
	if not practice:
		holes += patches.size()
		signs += 1 if sign_ else 0
		for s in strips:
			painted += s.length
	return super(said)


func _more() -> Dictionary:
	return {"holes": holes, "painted": painted, "signs": signs}


func _bring_back(d: Dictionary) -> void:
	holes = int(d.get("holes", 0))
	painted = float(d.get("painted", 0.0))
	signs = int(d.get("signs", 0))


const GUIDE := [
	["Stuck?", """Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone."""],
	["The work zone", """1. Drive up and stop just past the work, so the hot box is beside it. "Skip the drive" parks you there.
2. Turn on the arrow board: caution on a street with one lane each way, an arrow on a wide road. Never an arrow that sends people into the other direction.
3. Signs before cones. Drivers need to know before they get there. When you're holding a sign, its mark lights up on the ground.
4. On a street with one lane each way you need ONE LANE ROAD signs too. Where many people drive, two flaggers join you and take turns letting cars by, and their own signs go up last.
5. Then the cones: the slanted row that closes the lane, the row beside the work, and the row that gives the lane back.
6. Do the work.
7. Pick up in reverse order: cones first, signs last. Wait until the paint is dry."""],
	["Hands and tools", """- Everything hangs on the truck and goes back in its own spot. {use} takes it and puts it back.
- Hold {work} to work a tool. {next_key} lays it on the ground.
- Cones: six at a time. {use} sets one down or picks one up.
- The striper, the saw and the plate are pushed. They run ahead of you and turn when you turn."""],
	["Potholes", """1. Blow out the stones and the water. Asphalt doesn't stick to dirt.
2. Tack: a thin black coat on the bottom and the sides. It's the glue.
3. Fill in layers of two inches or less. A shovel is about eighteen pounds.
4. Press each layer with the plate until it's smooth and dark.
5. Finish flush, or a hair high: traffic presses it a little more. Loose asphalt sits a quarter higher than it will once it's pressed.
Below 185 F it won't press tight anymore, so don't take too long.
- If an old patch is coming apart in the hole, dig the lumps out with the empty shovel first. The blower can't move them.
- A deep hole takes two or three layers. Press each one before the next."""],
	["Things in the road", """1. Stop in the lane, short of whatever is lying there, so the truck takes the hit and not you. Board on caution.
2. Carry it to the scrap rack on the truck. Boards may have nails in them.
3. Loose gravel goes to the side with the blower.
4. It only takes a few minutes, so no cones. But never walk out there without the truck behind you."""],
	["Lines", """- Two yellow lines keep the two directions apart. White lines separate lanes going the same way. Fill the striper with the right one: hold {work} at the striper on the truck to change it.
- Walk at a normal, even pace. Too fast and it's thin, too slow and it runs.
- Dashes are ten feet with thirty feet between them. Let go of the trigger in the gaps, and paint over the old ones.
- Keep the pointer on the old line and look well ahead of it."""],
	["Crosswalks and words", """- Lay the template on the chalk marks with {use}, then take the gun.
- Sweep over the opening and stop as soon as it's white.
- With the gun in your hand, {use} on the next mark moves the template there.
- Letters are stretched long because drivers see them from low down."""],
	["Cracks and loops", """- A crack: blow it out, then run the wand along it. Fill it level. Any extra makes a bump, and plows tear it off.
- A loop: saw along the chalk, blow the slurry out, lay the wire, seal it. The corners are cut off so the wire doesn't have to make a sharp turn.
- The slot runs to the curb. The signal shop makes the splice."""],
	["Stop signs", """1. Pick the broken sign up and hang it on the scrap rack.
2. Hold {work} on the stub to pull it.
3. Stand a new post in the hole and hit it with the driver until it's down to its mark, thirty inches.
4. Stand where the drivers come from and hang the sign so it faces them.
5. Two bolts, both tight. The bottom of the sign is seven feet up.
If the post is still sound, leave it. A missing sign needs a new face, one that has turned needs its bolts, and one that's painted over comes down and goes on the scrap rack."""],
]
