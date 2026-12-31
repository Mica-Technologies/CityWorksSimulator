class_name ZoneCrew
extends Crew
## The work zone crew: temporary traffic control for everybody else who works in the street. Set out a zone by the job
## sheet, look over one that stands, take one in again, follow a crew down the road with the shadow truck, or hold the
## STOP/SLOW paddle at one end of a lane that two directions share.

const KINDS := {
	"walk": ["Close a sidewalk", ["The gas company is opening the sidewalk. People have to know before they get there, not when they get there.", "New slabs today. Send the walkers over at the corner."], 14, 210, 0, "Sidewalk closed"],
	"shoulder": ["Close the shoulder", ["The tree crew needs the shoulder until four.", "Guardrail repair. They stay off the lane, but only just."], 16, 230, 0, "Shoulder closed"],
	"flag": ["Flag traffic", ["The flagger on the near end needs relief for a while.", "One lane past the dig, two directions. Take the paddle."], 14, 240, 0, "Flagging"],
	"inspect": ["Check a work zone", ["Somebody called: \"There's a sign lying around and I nearly hit a cone.\"", "The night crew set this one up in a hurry. Look it over and fix what's wrong."], 16, 260, 0, "Work zone checked"],
	"onelane": ["One lane, two-way", ["They're digging up half the street. Set it up and the flaggers will take it from there.", "Water main, half the street wide. Both directions get what's left."], 28, 390, 1, "One lane, two-way"],
	"shift": ["Shift both lanes", ["There's room for two lanes if everybody moves over.", "Keep both directions moving, just not where they usually drive."], 24, 340, 1, "Lanes shifted"],
	"lane": ["Close a lane on a wide street", ["Two lanes down to one, at forty miles an hour. It takes a long taper.", "The right lane is ours until tonight."], 28, 420, 2, "Lane closed"],
	"takedown": ["Take a work zone in", ["The work is finished. Open the street, in the right order.", "They're done early for once. Pick it all up."], 20, 280, 0, "Work zone taken in"],
	"flag_busy": ["Flag through rush hour", ["It backs up both ways at this hour. Keep it moving.", "Rush hour, one lane, and a hospital down the road."], 16, 330, 2, "Flagging at rush hour"],
	"mobile": ["Follow a moving crew", ["They fill cracks and move on. Stay behind them with the board and the attenuator.", "A few minutes in each spot, all down the street. Be their shield."], 16, 360, 3, "Mobile operation"],
}
## The other forms of some of them: see Forms.
const FORMS := {
	"flag": {
		"ambulance": ["Flag traffic", ["The hospital is up the road from this one. If something with a siren comes, it goes first.", "One lane, two directions, and the ambulances use this street too."], 0, 20],
		"uneven": ["Flag a street with one busy side", ["Everybody is going the same way at this hour. Don't let the other side sit there forever.", "One end backs up and the other is almost empty. Give the long line more time."], 0, 10],
	},
	"inspect": {
		"wind": ["Work zone in the wind", ["It blew hard last night, and half the zone is lying on the road.", "Your cones are rolling around out here, and the signs are on their backs."], 0, 0],
		"hit": ["Somebody drove through the cones", ["A car went right through the taper. Nobody's hurt, but the cones are everywhere.", "Somebody was looking at a phone. There's a hole in your taper."], 0, 10],
		"moved": ["Signs in the wrong places", ["Somebody moved the signs to get a car out, and put them back any old way.", "The cones look fine, but the signs make no sense."], 0, 0],
	},
}
const SIRENS := {"flag_busy": 110.0, "flag:ambulance": 75.0}     # seconds on duty until one comes
## Which closures a kind can be, and how long the work in them is.
const APPS := {"walk": ["walk"], "shoulder": ["edge", "shoulder"], "flag": ["flag"], "inspect": ["edge", "flag", "shift", "lane"], "onelane": ["flag"], "shift": ["shift"], "lane": ["lane"], "takedown": ["edge", "shift", "flag"], "flag_busy": ["flag"], "mobile": ["mobile"]}
const SETTLE := 1.0                  # with the walk-through on, a thing set down this near to its mark goes there
const LONG := {"walk": 16.0, "edge": 22.0, "shoulder": 26.0, "flag": 24.0, "shift": 22.0, "lane": 30.0, "mobile": 90.0}
const STREETS := {"walk": ["side", "core", "collector", "minor", "local"], "edge": ["collector", "industrial", "local"], "shoulder": ["major"], "flag": ["collector", "industrial", "local", "minor"], "shift": ["minor"], "lane": ["major"], "mobile": ["major"]}
const DUTY := {"flag": 200.0, "flag_busy": 270.0}
const ROOM := {"cone": 10, "drum": 4}      # carried at once
const SPOTS := [0.0, 38.0, 76.0]     # where the moving crew stops
const STAY := 25.0                   # seconds at each
const BACK := [15.0, 46.0]           # how far behind them the shadow truck belongs

var truck: ZoneTruck
var hands: RoadHands
var zone: ZoneSite
var watch: FlagZone                  # the street the paddles run, on a flagging job
var zones := 0                       # set out since the first day
var flagged := 0                     # cars sent through
var _scene: Node3D
var _men: Array[ZoneFlagger] = []
var _gang: Node3D
var _tick := 0.0
var _shield := -1                    # the lane the shadow truck closes
var _wanted_at := Vector3.INF
var _had := {}                       # kind -> the form it had last


func _init() -> void:
	id = "zone"
	title = "Work zone crew"
	icon = "paddle"
	company = "City Traffic Control"
	blurb = "Signs, tapers and the STOP/SLOW paddle, so everybody else can work."
	pitch = "Before anybody digs, paves or climbs in the street, you make it safe. Set out signs and cones by the job sheet, measure them against the speed limit, check what others have left standing, guard a moving crew with the arrow board and the attenuator, or flag two directions through a single lane."
	home = Maps.at("dpw")
	group = "Streets and signals"
	levels = ["Cone hand", "Flagger", "Traffic control technician", "Zone lead", "Traffic control supervisor"]
	parts = {}
	tools = ["Hands", "Keys", "Level"]
	vehicle = "truck"
	opinion = "What drivers and crews think"
	guide = ZoneCoach.GUIDE
	helper = ZoneCoach.new()
	pages = ZonePages.new()


func _wire() -> void:
	hands = RoadHands.of(game.player)
	hands.clicked.connect(_clicked)
	GameState.deed.connect(func(what: String, _s: Variant, info: Variant) -> void:
		if mine() and what == "bump":
			blame(4 if float(info) < 6.0 else 8, "Hit something with the truck")
		elif mine() and what == "tma_down":
			blame(4, "Drove off with the attenuator down"))


func kinds() -> Dictionary:
	return KINDS


func forms() -> Dictionary:
	return FORMS


func form() -> String:
	return Forms.of(active, FORMS)


## When a siren comes up on the player's end, or never.
func siren_due() -> float:
	return SIRENS.get(active.kind + (":" + form() if form() != "" else ""), INF)


func alike(_kind: String) -> Array:
	return []


func tabs() -> Array:
	return ["Jobs", "Sheet", "Map", "Guide"] if practice else ["Jobs", "Sheet", "Map", "Office", "Guide"]


func shared() -> Array:
	return [FlagZone.table(game.main.traffic)]


func scenery() -> Array:
	return [_scene] if is_instance_valid(_scene) else []


func in_the_way() -> Array:
	return zone.obstacles() if is_instance_valid(zone) else []


func outfit() -> void:
	var old := game.truck
	truck = ZoneTruck.make() as ZoneTruck
	truck.traffic = game.main.traffic
	truck.world = game.main.world
	game.add_child(truck)
	truck.global_transform = old.global_transform
	truck._basis_y = old.global_rotation.y
	game.truck = truck
	GameState.truck = truck
	old.set_cones(false)
	old.queue_free()
	truck.wanted.connect(_grab)


func berth() -> Array:
	var b := base()
	return [b.at(37.5, 0.0, 4.0), Vector3.RIGHT] if b else []


func marks() -> Array:
	return [[base().at(27.0, 0.0, 32.0), "Public Works Yard", Color("3a7a4a")]] if base() else []


# ---------------------------------------------------------------- finding work

## Other trades who work beside a street, and what they are called in a request.
const ASKERS := {"water": "The water crew", "power": "The line crew", "cell": "The cell technician"}


## Now and then the work is for a call another trade has open, where that is beside a street.
func fill(near := Vector3.ZERO, count := 3) -> void:
	if not practice and not Party.helps() and open.size() < count and level() >= int(KINDS.shoulder[4]) and not open.any(func(j: Dictionary) -> bool: return j.kind == "shoulder"):
		var wants := []
		for k: String in ASKERS:
			if game.crews.has(k):
				for j: Dictionary in game.crews[k].open:
					var s: Dictionary = game.crews[k].spot(j)
					if s.name != "":
						wants.append([s.at, ASKERS[k]])
		if not wants.is_empty() and _rng.randf() < 0.5:
			var q: Array = wants[_rng.randi() % wants.size()]
			request(q[0], q[1])
	super(near, count)


## Another trade wants a zone where it is about to work: puts it on this crew's list. {} when nothing there fits.
func request(at: Vector3, who: String) -> Dictionary:
	_wanted_at = at
	var j := make("shoulder")
	_wanted_at = Vector3.INF
	if spot(j).name == "":
		return {}
	j.text = "%s wants the shoulder closed before they start." % who
	open.append(j)
	changed.emit()
	return j


## The closure of a job, in numbers.
static func shape(j: Dictionary, e: Dictionary) -> Dictionary:
	return ZonePlan.shape(j.app, e.cls, int(e.mph), e.d == "rural", LONG[j.app])


## Where work can begin on a street, as far as somebody driving in that lane has come: [least, most], or [].
static func room(app: String, e: Dictionary) -> Array:
	if app == "mobile":
		return [70.0, float(e.len) - 130.0] if float(e.len) > 210.0 else []
	if app == "walk":
		return [float(e.len) * 0.5 - 14.0, float(e.len) * 0.5 - 4.0] if float(e.len) > 80.0 and float(e.len) < 260.0 else []
	var g := ZonePlan.shape(app, e.cls, int(e.mph), e.d == "rural", LONG[app])
	var lo := ZonePlan.before(g)
	var hi := float(e.len) - ZonePlan.after(g)
	return [lo, hi] if hi > lo else []


func _fits(i: int, app: String) -> bool:
	var e: Dictionary = game.main.world.net.edges[i]
	if not e.cls in STREETS[app] or e.get("oneway", false) or (e.d == "rural") != (app == "shoulder") or game.main.traffic.rails.has(i):
		return false
	if app == "walk":
		var nodes: Array = game.main.world.net.nodes
		if nodes[int(e.a)].legs.size() < 3 or nodes[int(e.b)].legs.size() < 3 or e.get("bike", {}).get("k", "") == "path" or not ZoneWalk.known(CurbRules.of(game.main.world.info.dir), i, e):
			return false
	return not room(app, e).is_empty()


func _find_place(j: Dictionary) -> void:
	j.seed = _rng.randi() % 100000
	Forms.deal(j, FORMS, _rng, _had)
	var net: Dictionary = game.main.world.net
	var home_: Vector3 = base().at(27.0, 0.0, 30.0) if base() else Vector3.ZERO
	var from := home_ if _wanted_at == Vector3.INF else _wanted_at
	var apps: Array = APPS[j.kind].duplicate()
	Dice.shuffle(apps)
	for app: String in apps:
		for reach: float in [3200.0, 9000.0] if _wanted_at == Vector3.INF else [250.0]:
			var list := []
			for i in net.edges.size():
				if _fits(i, app):
					var p: Array = TrashRoute.on(net.edges[i], float(net.edges[i].len) / 2.0)
					if Vector2(p[0].x - from.x, p[0].y - from.z).length() < reach:
						list.append(i)
			for t in 40 if not list.is_empty() else 0:
				var i: int = list[_rng.randi() % list.size()]
				if _settle_on(j, i, app):
					return


func _settle_on(j: Dictionary, i: int, app: String) -> bool:
	var e: Dictionary = game.main.world.net.edges[i]
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	if app == "walk" and not ZoneWalk.there(e, side):
		side = -side
	var r := room(app, e)
	var u := _rng.randf_range(r[0], r[1])
	var s := u if side > 0.0 else float(e.len) - u
	# Drivers have to see it, and a truck has to fit: no bends.
	var f := WorkZone.heading(e, s)
	var see := maxf(70.0, ZonePlan.sight(int(e.mph)))
	for q: float in [-see, -35.0, 35.0, see] if app != "walk" else [0.0]:
		if f.dot(WorkZone.heading(e, clampf(s + side * q, 2.0, float(e.len) - 2.0))) < 0.97:
			return false
	if app not in ["walk", "mobile"] and ZoneStreet.of(game.main.world.net, i).refuses(ZonePlan.shape(app, e.cls, int(e.mph), e.d == "rural", LONG[app]), s, side, ZoneStreet.stops(game.main.world.info.dir)) != "":
		return false
	# Light poles, bins and drives leave no place for the sign at a few corners.
	if app == "walk" and _sidewalk({"app": app, "edge": i, "side": side, "s": s}).tight:
		return false
	j.app = app
	j.edge = i
	j.side = side
	j.s = s
	j.end = _rng.randi() % 2
	var p: Array = TrashRoute.on(e, s)
	j.at = Vector3(p[0].x, 0, p[0].y)
	j.spot = e.name
	return true


func edge() -> Dictionary:
	return game.main.world.net.edges[active.edge]


## A sidewalk to close, as it is on that street.
func _sidewalk(j: Dictionary) -> Dictionary:
	var world: World = game.main.world
	return ZoneWalk.fit(shape(j, world.net.edges[j.edge]), world.net, CurbRules.of(world.info.dir), j.edge, j.side, j.s, _corners(j), ZoneWalk.standing.bind(world))


## Where the corners of a block are, seen from the work.
func _corners(j := active) -> Array:
	var e: Dictionary = game.main.world.net.edges[j.edge]
	var out := [0.0, 0.0]
	for q: Array in [[int(e.a), 0], [int(e.b), 1]]:
		var cut := 12.0
		for l: Dictionary in game.main.world.net.nodes[q[0]].legs:
			if int(l.e) == int(j.edge):
				cut = l.cut
		var s: float = cut + 1.5 if q[1] == 0 else float(e.len) - cut - 1.5
		var u := (s - float(j.s)) * float(j.side)
		out[0 if u < 0.0 else 1] = u
	return out


# ---------------------------------------------------------------- the street

func at_(u: float, x: float) -> Vector3:
	return WorkZone.spot(game.main.world, edge(), float(active.s) + float(active.side) * u, float(active.side) * x)


func ahead_(u := 0.0) -> Vector3:
	return WorkZone.heading(edge(), float(active.s) + float(active.side) * u) * float(active.side)


func go_to(j: Dictionary) -> void:
	await game._travel(spot(j).name, spot(j).at, true, func() -> Array:
		if is_same(j, active):
			raise_()
			_make_room()
			return parking()
		return game.kerbside(j.at))


## Where the truck stands: beside the first of it, out of the lanes that stay open.
func parking() -> Array:
	var g := shape(active, edge()) if active.app != "mobile" else ZonePlan.shape("lane", edge().cls, int(edge().mph), false, 90.0)
	var x := float(g.kerb) - 1.35
	if active.app == "mobile":
		return [at_(-30.0, float(g.kerb) - 2.2), ahead_(-30.0)]
	if active.app == "walk":
		return [at_(-9.0, x), ahead_(-9.0)]
	if active.kind.begins_with("flag"):
		# Behind the cones, clear of the buffer and of both lines of cars.
		var in_ := float(g.long) - 6.0
		return [at_(in_, x), ahead_(in_)]
	# Where drivers line up or swing out, nothing may stand beside them.
	var u := ZonePlan.start(g) - (44.0 if g.app in ["flag", "shift"] else 16.0)
	return [at_(u, x), ahead_(u)]


## Whoever would have been driving where the truck now stands has gone by already.
func _make_room() -> void:
	var t: Traffic = game.main.traffic
	var p: Array = parking()
	for i in range(t.cars.size() - 1, -1, -1):
		var d: Vector3 = t.cars[i].pos - (p[0] as Vector3)
		if absf(d.dot(p[1])) < 22.0 and d.length() < 26.0 and t.cars[i].dir.dot(p[1]) > 0.6:
			t._remove(i)


func _set_the_scene() -> void:
	active.info = {}
	if is_instance_valid(_scene):
		_scene.queue_free()
	_scene = null
	hands.reset()
	hands.room = ROOM
	truck.reset()


## The street is there to be worked in once the ground is.
func raise_() -> void:
	if is_instance_valid(_scene) or active.is_empty() or game.main.world.ground(active.at, -99.0) < -90.0:
		return
	_scene = Node3D.new()
	game.main.add_child(_scene)
	hands.home = _scene
	var rng := RandomNumberGenerator.new()
	rng.seed = active.seed
	_gang = Node3D.new()
	_scene.add_child(_gang)
	if active.app == "mobile":
		_people(rng, 0.0, 2)
		active.info.merge({"spot": 0, "t": 0.0})
		return
	var g := _sidewalk(active) if active.app == "walk" else shape(active, edge())
	var ends := _corners() if active.app == "walk" else []
	zone = ZoneSite.lay(_scene, game.main.world, game.main.traffic, active.edge, active.side, active.s, g, ends)
	zone.near = SETTLE
	zone.exact = helper.on
	zone.placed.connect(_placed)
	zone.reached.connect(_reach)
	if active.kind in ["inspect", "takedown", "flag", "flag_busy"]:
		zone.fill()
		_clear_lane()
		_people(rng, 6.0, 2)
	else:
		_stakes()
	if active.kind == "takedown":
		for m in zone.marks:
			truck.out(m.kind, true)
		for c in _gang.get_children():
			c.queue_free()
	elif active.kind == "inspect":
		_spoil(rng)
	if zone.g.app == "flag" and zone.flags:
		_flaggers()
	if DUTY.has(active.kind):
		watch = zone.flags
		active.info.merge({"t": 0.0, "on": false, "back": 0.0, "away": 0.0, "siren": 0.0, "palms": 0, "waves": 0, "through": 0})
		if watch:
			watch.said.connect(func(text: String) -> void: GameState.toast.emit("Far end: \"%s\"" % text, "info"))
			_flow()


## Nobody is in the lane that has just been closed.
func _clear_lane() -> void:
	var t: Traffic = game.main.traffic
	if zone.flags == null or t.led or not zone.flags.rules[0].flagged:
		return
	for r in zone.flags.rules:
		for c: Traffic.Car in t.lane(r.lane).cars.duplicate():
			if c.s > r.hold and c.s - c.length < r.out:
				t._remove(t.cars.find(c))


func _people(rng: RandomNumberGenerator, u: float, n: int) -> void:
	var x := 0.0
	if active.app == "mobile":
		x = 7.0
	else:
		x = (float(zone.g.line) + float(zone.g.kerb)) / 2.0 if active.app in ["flag", "lane", "shift"] else float(zone.g.kerb) + 0.9
	for i in n:
		var h := Human.make(rng.randi() % 9999, "worker")
		_gang.add_child(h)
		h.global_transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), _drop(at_(u + i * 1.3, x + (0.4 if i else -0.4))))


func _drop(p: Vector3) -> Vector3:
	p.y = game.main.world.ground(p, p.y, p.y + 3.0)
	return p


## Two stakes with ribbon show where the work will be.
func _stakes() -> void:
	for u: float in [0.0, float(zone.g.long)]:
		var s := Solid.new()
		s.box(Vector3(0, 0.55, 0), Vector3(0.018, 0.55, 0.012), "tan", 0.004)
		s.box(Vector3(0, 1.0, 0), Vector3(0.024, 0.06, 0.018), "#ff3c8a:0.6", 0.004)
		s.node(_gang, 0.1).global_position = _drop(at_(u, float(zone.g.kerb) + 0.35))


func _flaggers() -> void:
	for i in 2:
		var p := ZonePlan.station(zone.g, i)
		var way := 1.0 if i == 0 else -1.0
		_men.append(ZoneFlagger.make(_scene, _drop(zone.at_(p.x, p.y)), -zone.ahead_(p.x) * way, int(active.seed) + 31 + i, zone.flags.rules[i]))


## How many cars come: it changes as the job goes on.
func _flow() -> void:
	var busy: bool = active.kind == "flag_busy"
	for r in watch.rules:
		r.rate = _rng.randf_range(7.0, 12.0) if busy else _rng.randf_range(3.0, 7.0)
	if form() == "uneven":
		# Which end it is goes by the job, so that it stays the same one all the while.
		var most := int(active.seed) % 2
		watch.rules[most].rate = _rng.randf_range(9.0, 12.0)
		watch.rules[1 - most].rate = _rng.randf_range(1.5, 2.5)


## What the night crew left behind: three or four things wrong, no two of a kind.
func _spoil(rng: RandomNumberGenerator) -> void:
	var signs := zone.marks.filter(func(m: Dictionary) -> bool: return m.kind in ZonePlan.FACED and m.kind != "end")
	var row := zone.marks.filter(func(m: Dictionary) -> bool: return m.kind in ["cone", "drum"] and float(m.u) > ZonePlan.start(zone.g) + 1.0 and float(m.u) < float(zone.g.long))
	var ways := ["down", "turned", "gone", "close", "gap"]
	if (ZonePlan.SIGNS[zone.g.app] as Array).size() > 1:
		ways.append("swapped")
	var left := 3 + rng.randi() % 2
	match form():
		"wind":
			# What stands tall and light goes over first.
			ways = ["down", "down", "down", "over", "over", "turned"]
			left = 6
		"hit":
			# It came in at the taper and took what was in its way.
			ways = ["over"]
			left = 1
			var from := mini(1, row.size() - 1)
			for i in range(from, mini(from + 4, row.size())):
				if i == from + 1:
					zone.take_node(row[i].node)
				else:
					zone.knock(row[i].node)
		"moved":
			ways = ["close", "turned", "swapped" if "swapped" in ways else "gone"]
			left = 3
	while left > 0 and not ways.is_empty():
		var what: String = ways.pop_at(rng.randi() % ways.size())
		var free := signs.filter(func(m: Dictionary) -> bool: return m.node != null and not m.get("bad", false))
		var stood := row.filter(func(m: Dictionary) -> bool: return m.node != null and not m.node.has_meta("down"))
		match what:
			"over":
				if free.is_empty():
					continue
				var m: Dictionary = free[rng.randi() % free.size()]
				m.bad = true
				zone.knock(m.node)
			"down":
				if stood.is_empty():
					continue
				zone.knock(stood[rng.randi() % stood.size()].node)
			"gap":
				var m: Dictionary = stood[mini(1, stood.size() - 1)]
				zone.take_node(m.node)
			"swapped":
				var pair := free.filter(func(m: Dictionary) -> bool: return int(m.way) == 1)
				if pair.size() < 2:
					continue
				var a: Dictionary = pair[0]
				var b: Dictionary = pair[1]
				zone.take_node(a.node)
				zone.take_node(b.node)
				zone._stand(a.kind, b.at, b.face)
				zone._stand(b.kind, a.at, a.face)
				a.bad = true
				b.bad = true
			_:
				if free.is_empty():
					continue
				var m: Dictionary = free[rng.randi() % free.size()]
				m.bad = true
				if what == "turned":
					(m.node as Node3D).rotate_y(PI * rng.randf_range(0.6, 1.1))
				else:
					zone.take_node(m.node)
					if what == "close":
						var u := float(m.u) + float(m.way) * ZonePlan.apart(zone.g.mph, zone.g.rural) * 0.55
						zone._stand(m.kind, zone.at_(u, m.x), m.face)
		left -= 1
	zone._stale = true


# ---------------------------------------------------------------- a job half done

func built() -> bool:
	return is_instance_valid(_scene)


func pack_job() -> Dictionary:
	var d := {"job": Unfinished.slim(active), "city": {}, "stock": truck.stock.duplicate(), "four": true, "mode": truck.mode, "tma": truck.tma}
	if d.stock.has(hands.held):
		d.stock[hands.held] = int(d.stock[hands.held]) + hands.count
	if zone:
		d.zone = zone.kept()
	if post():
		var i: Dictionary = d.job.info
		i.on = false
		i.back = 0.0
		i.away = 0.0
		i.worst = watch.rules.map(func(r: FlagZone.Rule) -> float: return r.worst)
		i.sent = watch.rules.map(func(r: FlagZone.Rule) -> int: return r.through)
		i.siren_due = watch.called()
	return d


## What was carried is on the truck. Somebody has held the paddle meanwhile, and hands it over again.
func unpack_job(d: Dictionary) -> bool:
	super(d)
	if zone:
		zone.stay()
	var i: Dictionary = active.info
	truck.stock = d.stock.duplicate()
	if active.app == "walk" and ZonePlan.gates(shape(active, edge())) > 1 and not d.get("four", false):
		truck.stock.walk = int(truck.stock.walk) + 2     # from before a wide sidewalk took two at each end
	for k: String in truck.stock:
		truck._fill(k)
	truck.mode = d.mode
	truck.tma = d.tma
	if zone and d.has("zone"):
		zone.keep(d.zone)
		if watch and zone.flags != watch:
			watch = zone.flags
		if i.get("out", false) and active.kind != "inspect" and _men.is_empty():
			_move_in()
	elif active.app == "mobile" and int(i.get("spot", 0)) > 0:
		_gang.global_position += _drop(at_(SPOTS[mini(int(i.spot), SPOTS.size() - 1)], 7.0)) - _drop(at_(SPOTS[0], 7.0))
	return true


func _clear_the_scene() -> void:
	hands.reset()
	hands.home = null
	hands.room = {}
	_unshield()
	for m in _men:
		if is_instance_valid(m):
			m.queue_free()
	_men.clear()
	watch = null
	if zone:
		zone.clear()
		zone = null
	if is_instance_valid(_scene):
		_scene.queue_free()
	_scene = null
	if truck:
		truck.reset()


# ---------------------------------------------------------------- on and off the truck

func _grab(what: String) -> void:
	var h := hands
	var say := func(t: String) -> void: GameState.toast.emit(t, "warn")
	if h.held == what:
		if what != "paddle" and h.count < h.most(what) and truck.has(what):
			var n := mini(h.most(what) - h.count, int(truck.stock[what]))
			truck.out(what, true, n)
			h.take(what, h.count + n)
			return
		truck.out(what, false, h.count)
		h.give()
		h.hit("cone", -12.0)
		return
	if h.held != "":
		say.call("Your hands are full. Put it back first.")
		return
	if not truck.has(what):
		say.call("None left on the truck. Pick up one you've set out.")
		return
	var n := 1 if what == "paddle" else mini(h.most(what), int(truck.stock[what]))
	truck.out(what, true, n)
	h.take(what, n)
	h.turned = 0.0
	h.hit("shovel", -14.0)


func _reach(n: Node3D) -> void:
	var k: String = n.get_meta("kind")
	if hands.held != "" and hands.held != k:
		GameState.toast.emit("Your hands are full. Put it back first.", "warn")
		return
	if hands.held == k and hands.count >= hands.most(k):
		GameState.toast.emit("That's as many as you can carry.", "warn")
		return
	# Taking a zone in goes the other way around: whoever drives up is warned to the last.
	if active.kind == "takedown" and not k in ["cone", "drum"] and zone.standing() > 0:
		blame(10, "Took a warning sign away while the cones were still out")
	zone.take_node(n)
	hands.take(k, hands.count + 1 if hands.held == k else 1)
	hands.hit("cone", -12.0)


func _clicked(tool: String, at: Vector3) -> void:
	if not mine() or active.is_empty() or zone == null or not RoadHands.FULL.has(tool):
		return
	var to := (game.player.global_position - at) * Vector3(1, 0, 1)
	var n := zone.put(tool, at, to.normalized() if to.length() > 0.05 else -ahead_())
	var say := zone.advice(n)
	if say != "":
		GameState.toast.emit(Keys.fill(say) + ".", "warn")
	for text in zone.ordered:
		if active.kind != "inspect":
			blame(8, text)
	zone.ordered.clear()
	hands.hit("cone", -10.0)
	hands.count -= 1
	if hands.count <= 0:
		hands.give()
	else:
		hands._look()


func _placed(_kind: String, _left: int) -> void:
	if zone.complete() and not active.info.has("out"):
		active.info.out = true
		if active.kind == "inspect":
			return
		GameState.toast.emit("Everything on the sheet is out.", "good")
		_move_in()


## The crew it is for comes to work in it.
func _move_in() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = active.seed
	_people(rng, 6.0, 2)
	if zone.flags and zone.g.app == "flag":
		_flaggers()


# ---------------------------------------------------------------- with the paddle

func _unhandled_input(e: InputEvent) -> void:
	if not mine() or hands == null or hands.held != "paddle" or active.is_empty() or game.player.frozen or game.player.truck or e is InputEventKey and e.echo:
		return
	var u := game.player.target
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT or e is InputEventKey and e.pressed and e.is_action("use"):
		if u == null or not u.act.is_valid():
			signal_()
	elif e is InputEventKey and e.pressed and e.is_action("work"):
		if u == null or not u.second.is_valid():
			flip()
	elif e is InputEventKey and e.pressed and e.is_action("next_key"):
		radio()


## The rule for the player's end while they are on duty, or null.
func post() -> FlagZone.Rule:
	return watch.rules[active.end] if watch and not active.is_empty() and active.info.get("on", false) else null


func flip() -> void:
	var r := post()
	if r == null:
		return
	watch.show_(active.end, not r.stop)
	hands.hit("template", -18.0)
	if not r.stop and not watch.empty(active.end):
		blame(15, "Sent cars into the ones coming through")


## The free hand: a palm for those who have to stop, a wave for those who may go.
func signal_() -> void:
	var r := post()
	if r == null:
		return
	if r.stop:
		active.info.palms += 1
		GameState.toast.emit("Palm up. The front car sees you.", "info")
	else:
		active.info.waves += 1
		watch.show_(active.end, false, true)
		GameState.toast.emit("You wave them through.", "info")


func radio() -> void:
	if post():
		watch.radio(active.end)


## Every tenth of a second at the post.
func _stand_post(dt: float) -> void:
	var i: Dictionary = active.info
	var end: int = active.end
	var p := ZonePlan.station(zone.g, end)
	var q := zone.measure(game.player.global_position)
	var way := 1.0 if end == 0 else -1.0
	var r := watch.rules[end]
	if game.main.traffic.led:
		for k in 2:
			watch.rules[k].look(game.main.traffic.lane(watch.rules[k].lane), dt)
	if not i.on:
		watch.think(dt)
		if float(i.t) < float(DUTY[active.kind]) and hands.held == "paddle" and game.player.truck == null and absf(float(q[0]) - p.x) < 7.0 and ZonePlan.post(zone.g, end, q[0], q[1]) == "":
			i.on = true
			for k in 2:
				watch.rules[k].worst = i.get("worst", [0.0, 0.0])[k]
				watch.rules[k].through = i.get("sent", [0, 0])[k]
			i.erase("worst")
			i.erase("sent")
			if i.get("siren_due", false):
				i.erase("siren_due")
				watch.siren_way = end
				watch.sirens += 1
			if end < _men.size():
				_men[end].queue_free()
				_men[end] = null
			GameState.toast.emit("The other flagger hands over to you. The far end is on the radio.", "good")
		return
	watch.think(dt, end)
	var was := float(i.t)
	i.t = was + dt
	if int(was / 45.0) != int(float(i.t) / 45.0):
		_flow()
	if was < siren_due() and float(i.t) >= siren_due():
		watch.siren_way = end
		watch.sirens += 1
		GameState.toast.emit("Dispatch: \"Ambulance coming up on your end. Can you get them through?\"", "warn")
	if r.siren:
		i.siren += dt
		# What is up to the flagger: the road not asked for, given away, or free and still at STOP.
		var far := watch.rules[1 - end]
		if not far.stop and not watch.asked or r.stop and far.stop and far.inside == 0:
			i.lag = float(i.get("lag", 0.0)) + dt
	var wrong := ZonePlan.post(zone.g, end, q[0], q[1])
	if wrong == "lane" and r.near > 0:
		blame(12, "Stood in the lane with cars still moving")
	elif wrong == "across":
		blame(10, "Flagged from the wrong side of the street")
	i.away = float(i.away) + dt if wrong == "away" or hands.held != "paddle" else 0.0
	if i.away > 8.0:
		blame(12, "Left your post with nobody holding the paddle")
	var look := -game.player.global_basis.z
	i.back = float(i.back) + dt if look.dot(-zone.ahead_(p.x) * way) < -0.2 and r.near + r.queue > 0 else 0.0
	if i.back > 5.0:
		blame(6, "Turned your back on traffic")
	if not r.stop and r.t > 0.4 and (not watch.rules[1 - end].stop):
		blame(15, "Sent cars into the ones coming through")
	if i.t >= float(DUTY[active.kind]):
		i.on = false
		i.through = watch.rules[0].through + watch.rules[1].through
		watch.turn = end if not r.stop else 1 - end
		watch.clearing = r.stop and watch.rules[1 - end].stop
		var at := ZonePlan.station(zone.g, end)
		_men[end] = ZoneFlagger.make(_scene, _drop(zone.at_(at.x, at.y + 0.9 * way)), -zone.ahead_(at.x) * way, int(active.seed) + 77, r)
		GameState.toast.emit("Your relief is here. Nice work. Put the paddle back on the truck.", "good")


# ---------------------------------------------------------------- behind a moving crew

## Where the truck is, seen from the crew: how far behind, and whether it is in their lane.
func behind() -> Array:
	var q := TrashRoute.beside(edge(), Vector2(truck.global_position.x, truck.global_position.z))
	var u := (float(q[0]) - float(active.s)) * float(active.side)
	var x := float(q[1]) * float(active.side)
	return [SPOTS[mini(int(active.info.spot), SPOTS.size() - 1)] - u, x > 5.2 and x < 9.0 and (-truck.global_basis.z).dot(ahead_(u)) > 0.9]


func guarded() -> bool:
	var b := behind()
	return b[1] and b[0] > BACK[0] and b[0] < BACK[1] and absf(truck.speed) < 0.3 and truck.mode == "left" and truck.tma


func _unshield() -> void:
	if _shield >= 0:
		game.main.traffic.closed.erase(_shield)
		_shield = -1


func _follow(dt: float) -> void:
	var i: Dictionary = active.info
	var b := behind()
	# Cars change lanes for the board.
	if b[1] and truck.mode == "left":
		if _shield < 0:
			_shield = FlagZone.lane_on(game.main.traffic, active.edge, active.side, at_(0.0, 7.1))
		if _shield >= 0:
			game.main.traffic.closed[_shield] = maxf(4.0, FlagZone.along(game.main.traffic.lane(_shield), truck.global_position) - 24.0)
	else:
		_unshield()
	if int(i.spot) >= SPOTS.size():
		return
	if b[1] and b[0] < BACK[0] and b[0] > -2.0 and truck.tma:
		blame(8, "Parked too close behind the crew")
	if not guarded():
		return
	i.t += dt
	if i.t >= STAY:
		i.t = 0.0
		i.spot = int(i.spot) + 1
		var last: bool = int(i.spot) >= SPOTS.size()
		GameState.toast.emit("Crew: \"That's the last one. Thanks for the cover.\"" if last else "Crew: \"Done here. Moving up.\"", "good")
		if not last:
			_gang.global_position += (_drop(at_(SPOTS[i.spot], 7.0)) - _drop(at_(SPOTS[int(i.spot) - 1], 7.0)))


# ---------------------------------------------------------------- as it goes

func _work(delta: float) -> void:
	if active.is_empty() or not is_instance_valid(_scene):
		return
	if zone:
		(game.main.traffic.obstacles as Array).append_array(zone.obstacles())
		zone.guide = zone.exact
		var hold := zone.exact and RoadHands.FULL.has(hands.held)
		zone.show_marks(hands.held if hold else "", hands.aim() if hold else Vector3.INF)
	var r := post()
	if hands.held == "paddle":
		hands.turned = move_toward(hands.turned, 0.0 if r == null or r.stop else PI, delta * 8.0)
	_tick += delta
	if _tick < 0.1:
		return
	if watch:
		_stand_post(_tick)
	elif zone and zone.flags and not _men.is_empty():
		if game.main.traffic.led:
			for k in zone.flags.rules:
				k.look(game.main.traffic.lane(k.lane), _tick)
		zone.flags.think(_tick)
	elif active.app == "mobile":
		_follow(_tick)
	_tick = 0.0


func _look() -> void:
	if not is_instance_valid(_scene) and far(active) < 190.0:
		raise_()
	if zone:
		zone.exact = helper.on


# ---------------------------------------------------------------- how it stands

func packed() -> bool:
	return hands.held == "" and hands.lying.is_empty()


func checks() -> Array:
	var i: Dictionary = active.info
	var up := zone != null
	var dev := "Drums" if up and ZonePlan.device(zone.g.mph) == "drum" else "Cones"
	match active.kind:
		"flag", "flag_busy":
			var all: float = DUTY[active.kind]
			var t := minf(float(i.get("t", 0.0)), all)
			return [["Traffic flagged: %d:%02d of %d:%02d" % [int(t) / 60, int(t) % 60, int(all) / 60, int(all) % 60], t >= all], ["Paddle back on the truck", t >= all and packed() and truck.has("paddle")]]
		"mobile":
			return [["Crew covered: %d of %d spots" % [int(i.get("spot", 0)), SPOTS.size()], int(i.get("spot", 0)) >= SPOTS.size()], ["Attenuator up and board off", int(i.get("spot", 0)) >= SPOTS.size() and not truck.tma and truck.mode == "off"]]
		"inspect":
			return [["Every sign and cone right", up and zone.judged().ok], ["Hands free", up and packed()]]
		"takedown":
			return [[dev + " picked up", up and zone.standing() == 0], ["Signs picked up", up and zone.out() == 0], ["Everything back on the truck", up and zone.out() == 0 and packed() and truck.all_back()]]
	var out := [["Signs out: %d left" % zone.missing("sign").size() if up else "Signs out", up and zone.missing("sign").is_empty()]]
	if active.app != "walk":
		var n := zone.missing("cone").size() + zone.missing("drum").size() if up else 1
		out.append(["%s out: %d left" % [dev, n] if up else dev + " out", up and n == 0])
	if active.app == "lane":
		out.append(["Arrow board pointing left", truck.mode == "left"])
	out.append(["Nothing left lying around", up and zone.complete() and packed() and zone.loose.is_empty()])
	return out


func card_line(_j: Dictionary) -> String:
	if not is_instance_valid(_scene):
		return ""
	var r := post()
	if r:
		var o := watch.rules[1 - int(active.end)]
		return "You: %s, %d waiting. Far end: %s, %d waiting. %d in the lane" % ["STOP" if r.stop else "SLOW", r.queue, "STOP" if o.stop else "SLOW", o.queue, r.inside + o.inside]
	if active.app == "mobile":
		var b := behind()
		return "%s behind the crew" % ZonePlan.feet(b[0]) if b[1] and b[0] > 0.0 else "Get in their lane, behind the crew"
	return zone.tape(game.player.global_position, hands.held) if zone and not watch else ""


func hints() -> Array:
	var k := hands.held
	if k == "":
		return [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("coach"), "walk me through"], [Keys.title("torch"), "light"]]
	if k == "paddle":
		var r := post()
		if r == null:
			return [["", "Take it to the flagger station"]] if active.info.get("t", 0.0) <= 0.0 else [[Keys.title("use"), "at the truck: put it back"]]
		return [[Keys.title("work"), "turn to SLOW" if r.stop else "turn to STOP"], [Keys.title("use"), "palm up" if r.stop else "wave them on"], [Keys.title("next_key"), "radio: your turn" if watch.rules[1 - int(active.end)].stop else "radio: stop yours"]]
	return [[Keys.title("use"), "set down"], [Keys.title("next_key"), "set it down here"]]


# ---------------------------------------------------------------- the marks

func _craft(notes: Array) -> int:
	var n := 40
	var bad := []
	var i: Dictionary = active.info
	if watch:
		for q: Array in [[watch.rules[active.end], "your end"], [watch.rules[1 - int(active.end)], "the far end"]]:
			var w: float = q[0].worst
			if w > FlagZone.LONGEST:
				bad.append([mini(16, 4 + int((w - FlagZone.LONGEST) / 8.0)), "Somebody waited %d:%02d at %s" % [int(w) / 60, int(w) % 60, q[1]]])
		# How long the lane takes to clear, and the corner past it, is nobody's fault.
		var lag := float(i.get("lag", 0.0))
		if lag > 12.0:
			bad.append([mini(16, int(lag - 12.0) / 2 + 4), "The ambulance was held up for %d seconds that you could have saved" % int(lag)])
		elif i.siren > 0.0:
			notes.append([0, "The ambulance went through first"])
		if i.palms == 0:
			bad.append([4, "Never raised a hand to stop anybody. Drivers look for the palm"])
		notes.append([0, "%d cars through" % int(i.through)])
	elif active.app != "mobile" and active.kind != "takedown" and zone:
		bad = zone.judged().notes.duplicate()
		if active.app == "lane" and truck.mode != "left" and active.kind == "lane":
			bad.append([10, "The arrow board isn't pointing left"])
	if active.app in ["flag", "edge", "shoulder", "shift"] and truck.mode in ["left", "right"]:
		bad.append([5, "An arrow on a two-way street sends people into the other lane"])
	for q: Array in bad:
		n -= int(q[0])
		notes.append([-int(q[0]), q[1]])
	return maxi(0, n)


func close(said: String) -> Dictionary:
	if not practice:
		if watch:
			flagged += int(active.info.through)
		elif active.kind != "takedown":
			zones += 1
	return super(said)


func _more() -> Dictionary:
	return {"zones": zones, "flagged": flagged}


func _bring_back(d: Dictionary) -> void:
	zones = int(d.get("zones", 0))
	flagged = int(d.get("flagged", 0))
