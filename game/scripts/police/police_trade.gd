class_name PoliceTrade
extends StreetCrew
## The traffic detail of the city police: a dark signal run by hand, a crash scene kept safe and written up, a lane shared
## past road work, a crossing whose gates are out, school crossings and crowds going home. Traffic and safety are the
## whole job. Drivers and people on foot go by the officer's hand before any signal, so what is said counts.

const KINDS := {
	"dark": ["Dark signal", ["The signal has no power. Run the intersection by hand until the crew has it back.", "Everything is out at the corner and it's getting busy. Can you take it until the power is back?"], 14, 230, 0, "Dark signal"],
	"school": ["School crossing", ["The crossing guard is out sick. Could you see the kids across?", "School crossing post. The kids come in small groups."], 12, 180, 0, "School crossing"],
	"disabled": ["Car broken down in a lane", ["My car just quit and I'm sitting in the lane. People are honking at me.", "There's a car stopped in the travel lane with its flashers on."], 12, 190, 0, "Car broken down in a lane"],
	"radar": ["Speed count", ["The traffic engineer wants to know how fast people really go here. Twelve cars, please. No stops, just numbers.", "Neighbors say people fly through here. Get us twelve speeds for the traffic engineer."], 10, 150, 0, "Speed count"],
	"crash": ["Crash at a signal", ["Two cars, both in the intersection. Keep it safe and find out what happened.", "Crash with two cars. A witness says everybody is out and standing around."], 24, 380, 1, "Crash at a signal"],
	"flagger": ["Road work detail", ["A crew has one lane dug up. You take this end, their flagger has the other.", "Road work detail: one lane for both directions. Bring the paddle."], 14, 310, 1, "Road work detail"],
	"letout": ["Event letting out", ["The matinee just ended and the whole lot is coming out on one street.", "Everybody leaves the game at once. Keep that street moving without locking up the other one."], 12, 280, 2, "Event letting out"],
	"gates": ["Crossing gates out", ["The gates and lights at the railroad crossing are dead, and trains are still running. Stop traffic by hand for each one.", "Signal maintainers are on the way to the crossing. Until then it's you and a raised hand."], 14, 340, 2, "Crossing gates out"],
}
const CAUSES := {
	"ran_red": "A driver went through a red light",
	"dark": "The signal was out and neither driver gave way",
	"too_close": "A driver followed too close to stop",
	"left_road": "A driver drifted off the road",
	"waved_on": "Two streets were waved on together",
}
const AT_SIGNAL := ["dark", "school", "letout", "crash"]
const RUN := 150.0                   # seconds of traffic run by hand until the relief comes
const KIDS := 9
const TURNS := 4                     # times each end of the road work gets the lane
const TRAINS := 3
const SPEEDS := 12
const TOW := 25.0
const AMBULANCE := 30.0
const FLARES := 3

var car: PoliceCar
var hands: PoliceHands
var details := PoliceDetails.new()
var post: RefCounted                 # the Officer or HandPost of the job in hand
var directing := false
var vest := false
var placed: Array[Node3D] = []
var event := {}                      # the crash in hand, of Crashes
var looking := -1                    # which approach the officer looks at
var directed := 0.0                  # minutes run by hand since the first day
var scenes := 0
var _gone := 0.0
var _staged := false
var _saved := {}
var _mate: PoliceFigure
var _turn := "mine"                  # whose the one lane is at road work: mine, his or none
var _turn_t := 0.0
var _zone: ZoneSite                  # the cones and signs of a road work detail, and the lane both ways share
var _kid_t := 3.0
var _pour_t := 0.0
var _train := {}
var _hits := 0
var _broken: Traffic.Car
var _logged := {}


func _init() -> void:
	id = "police"
	title = "Police Traffic Detail"
	icon = "shield"
	group = "Emergency services"
	company = "City Police, Traffic Unit"
	blurb = "Dark signals, crash scenes and road details, run by hand."
	pitch = "You are the traffic unit of the city police. When a signal is dark you stand in the middle and run it with your hands and a whistle, and drivers go by what you say. Keep crash scenes safe, find out what happened, share one lane past road work, and stop traffic for trains when the gates are out. Safety and courtesy are the whole job."
	channel = "Police"
	home = "headquarters"
	levels = ["Traffic officer", "Senior traffic officer", "Crash investigator", "Traffic sergeant", "Traffic lieutenant"]
	tools = ["Hands", "Keys", "Radar"]
	vehicle = "patrol car"
	opinion = "What drivers think of the traffic unit"
	grant = "From the police budget for next week"
	idle_reading = "-- mph"
	guide = GUIDE
	helper = PoliceCoach.new()
	pages = PolicePages.new()


func _wire() -> void:
	add_child(details)
	details.game = game
	hands = PoliceHands.of(game.player)
	hands.said.connect(say)
	hands.set_down.connect(_put)
	hands.process_mode = Node.PROCESS_MODE_DISABLED
	GameState.deed.connect(_heard)
	# The roll call is on a computer in the officers' own room as well.
	game.main.premises.opened.connect(func(p: Premises.Place) -> void:
		if p.id == home and mine():
			game.devices._desk(p, [38.8, 0.76, 45.0], "n"))


func _heard(what: String, _s: Variant, info: Variant) -> void:
	if not mine() or active.is_empty():
		return
	match what:
		"bump": blame(5, "Hit something with the patrol car")
		"photo": _photo(info)
		"police_switch": deed("panel", info)
		"door_open": blame(4, "Opened the signal cabinet. Police have the small panel, the rest is the signal crew's")



func kinds() -> Dictionary:
	return KINDS


func alike(_kind: String) -> Array:
	return []


## A crash is the one job with something to find out.
func choices() -> Array:
	return CAUSES.keys() if active.get("kind", "") == "crash" else []


func cause(k: String) -> String:
	return CAUSES[k] if CAUSES.has(k) and active.get("kind", "") == "crash" else KINDS[k][5]


func outfit() -> void:
	hands.process_mode = Node.PROCESS_MODE_INHERIT
	var old := game.truck
	car = PoliceCar.make()
	car.traffic = game.main.traffic
	car.world = game.main.world
	game.add_child(car)
	car.global_transform = old.global_transform
	car._basis_y = old.global_rotation.y
	game.truck = car
	GameState.truck = car
	old.set_cones(false)
	old.queue_free()
	car.wanted.connect(grab)


func berth() -> Array:
	var b := base()
	return [b.at(23.0, 0.0, 3.4), Vector3.FORWARD] if b else []


func tabs() -> Array:
	return ["Jobs", "Report", "Map", "Guide"] if practice else ["Jobs", "Report", "Map", "Office", "Guide"]


func arrive() -> void:
	vest = false
	if not practice and not GameState.automated:
		GameState.toast.emit("Roll call. Today's details are on the desk computer and your tablet.", "info")


# ---------------------------------------------------------------- finding work

func _near_home(at: Vector3) -> bool:
	var b := base()
	return b == null or Vector2(at.x - b.at(20, 0, 20).x, at.z - b.at(20, 0, 20).z).length() < 2600.0


func _find_place(j: Dictionary) -> void:
	j.seed = _rng.randi() % 100000
	if j.kind in AT_SIGNAL:
		var list := game.signals.sites.filter(func(s: SignalSite) -> bool: return s.approaches.size() == 4 and s.rail.is_empty() and s.d.district != "rural" and _near_home(s.at) and s.cab.mode == Cabinet.NORMAL and not details.list.has(s.id) and (j.kind != "school" or _crossing(s) >= 0) and game.jobs.active.get("site") != s)
		var v := func(s: SignalSite) -> float: return game.storms.volume(s)
		var good := list.filter(func(s: SignalSite) -> bool: return v.call(s) > 350.0 and v.call(s) < 1900.0)
		if good.is_empty():
			good = list
		if good.is_empty():
			return
		j.site = good[_rng.randi() % good.size()]
		j.at = j.site.at
		j.spot = j.site.d.name
		if j.kind == "crash":
			j.truth = ["ran_red", "ran_red", "too_close", "dark"][_rng.randi() % 4]
		return
	if j.kind == "gates":
		var all: Array = game.main.railway.crossings.filter(func(x: Dictionary) -> bool: return game.main.traffic.rails.values().any(func(q: Dictionary) -> bool: return is_same(q, x)))
		if all.is_empty():
			return
		all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_to(base().at(20, 0, 20)) < b.at.distance_to(base().at(20, 0, 20)) if base() else false)
		var x: Dictionary = all[_rng.randi() % mini(3, all.size())]
		j.x = x.i
		j.at = x.at
		j.spot = "%s railroad crossing" % x.street
		for e: int in game.main.traffic.rails:
			if is_same(game.main.traffic.rails[e], x):
				j.edge = e
		return
	var net: Dictionary = game.main.world.net
	var list := []
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if e.d == "rural" or e.get("oneway", false) or float(e.len) < 190.0 or int(e.n) > 1 or not e.cls in ["collector", "minor"]:
			continue
		if game.main.traffic.rails.has(i):
			continue
		var p: Array = TrashRoute.on(e, float(e.len) / 2.0)
		if j.kind == "flagger" and ZoneStreet.of(net, i).refuses(_closure(e), float(e.len) / 2.0 + IN, 1.0, ZoneStreet.stops(game.main.world.info.dir)) != "":
			continue
		if _near_home(Vector3(p[0].x, 0, p[0].y)) and WorkZone.heading(e, float(e.len) / 2.0 - 40.0).dot(WorkZone.heading(e, float(e.len) / 2.0 + 40.0)) > 0.97:
			list.append(i)
	if list.is_empty():
		return
	j.edge = list[_rng.randi() % list.size()]
	var e: Dictionary = net.edges[j.edge]
	j.s = float(e.len) / 2.0
	var p: Array = TrashRoute.on(e, j.s)
	j.at = Vector3(p[0].x, 0, p[0].y)
	j.spot = e.name


## The crosswalk of a signal that a school post would be at: one that crosses an approach.
func _crossing(s: SignalSite) -> int:
	var o := Officer.at(game.main.traffic, s)
	for k in o._legs.size():
		if o._legs[k] >= 0:
			return k
	return -1


# ---------------------------------------------------------------- setting it up

func _set_the_scene() -> void:
	active.info = {"run": 0.0, "kids": 0, "turns": 0, "trains": 0, "speeds": [], "talked": {}, "said": [], "measured": {}, "photos": {}, "hurt": -1, "ambulance": -1.0, "tow": -1.0, "hauled": false, "over": false, "log": false, "protected": false, "wait": 0.0, "alone": 0.0}
	hands.reset()
	car.reset()
	car.stock.vest = 0 if vest else 1
	_staged = false
	_turn = "none"
	_turn_t = 0.0
	_kid_t = 3.0
	_logged = {}
	_hits = game.main.railway.hits
	var t: Traffic = game.main.traffic
	if active.has("site"):
		var s: SignalSite = active.site
		var o := Officer.at(t, s)
		o.met = game.crashes.meet
		post = o
		active.info.alone = Officer.alone(game.storms.volume(s)) + (50.0 if active.kind == "letout" else 0.0)
		if active.kind == "dark" or active.get("truth", "") == "dark":
			_saved = {"utility": s.cab.utility, "battery": s.cab.battery}
			s.cab.utility = false
			s.cab.battery = {}
	elif active.kind == "gates":
		var x: Dictionary = game.main.railway.crossings[active.x]
		x.failed = true
		var e: Dictionary = t.net.edges[active.edge]
		var s := _along_edge(e, x.at)
		post = HandPost.make(t, active.edge, s, s, Railway.STOP + 1.0)
		active.info.alone = 60.0
	elif active.kind == "flagger":
		post = HandPost.make(t, active.edge, float(active.s) - 22.0, float(active.s) + 22.0, 7.0)
		active.info.alone = 60.0


static func _along_edge(e: Dictionary, p: Vector3) -> float:
	var best := 1e9
	var out := 0.0
	for i in int(e.len):
		var q: Array = TrashRoute.on(e, i)
		var d := Vector2(p.x, p.z).distance_to(q[0])
		if d < best:
			best = d
			out = i
	return out


func _clear_the_scene() -> void:
	if post:
		post.stop()
	directing = false
	hands.reset()
	hands.directing = false
	for n in placed:
		if is_instance_valid(n):
			n.queue_free()
	placed.clear()
	if active.has("site") and not _saved.is_empty():
		active.site.cab.utility = _saved.utility
		active.site.cab.battery = _saved.battery
	if active.has("site"):
		for sw: String in ["police_flash", "police_manual"]:
			active.site.cab.sw[sw] = false
		active.site.cab.sw.police_signals = true
	_saved = {}
	if active.has("x"):
		game.main.railway.crossings[active.x].erase("failed")
	if not event.is_empty():
		game.crashes.haul(event)
	event = {}
	if _broken:
		if _broken in game.main.traffic.cars:
			game.main.traffic._remove(game.main.traffic.cars.find(_broken))
		_broken = null
	_mate = null
	_open_up()
	_tidy()
	post = null
	if car:
		car.reset()
		car.stock.vest = 0 if vest else 1
		car.set_lights("off")
		car.board = ""
		car._text.text = ""


func go_to(j: Dictionary) -> void:
	await game._travel(spot(j).name, spot(j).at, true, func() -> Array:
		if is_same(j, active):
			_again()
			_raise()
		if j.has("site"):
			return _by_signal(j.site)
		if j.kind == "flagger":
			return [WorkZone.spot(game.main.world, game.main.world.net.edges[j.edge], float(j.s) + 24.0, 2.9), WorkZone.heading(game.main.world.net.edges[j.edge], float(j.s) + 24.0)]       # behind the cones, out of everybody's way
		if j.kind == "gates":
			# Half up on the verge, short of the crossing, so that nobody has to go round it.
			var e: Dictionary = game.main.world.net.edges[j.edge]
			var s := _along_edge(e, j.at) - 26.0
			return [WorkZone.spot(game.main.world, e, s, WorkZone.find_kerb(game.main.world, e, s, 1.0) + 0.5), WorkZone.heading(e, s)]
		if j.kind == "disabled" and _broken:
			# In the lane behind it, for its lights to be seen first.
			var d: Vector3 = _broken.dir
			return [_broken.pos - d * 17.0, d]
		return game.kerbside(j.at))


## The streets have been filled anew on the way here: what stood in them is gone.
func _again() -> void:
	if active.kind == "crash" and not active.info.hauled and (event.is_empty() or event not in game.crashes.events):
		event = {}
		_staged = false
	elif active.kind == "disabled" and not active.info.hauled and (_broken == null or _broken not in game.main.traffic.cars):
		for k: String in ["driver", "talk"]:
			if things.has(k):
				things[k].queue_free()
				things.erase(k)
		_broken = null
		_staged = false


## At a signal the car stands at the curb of an approach; at a crash it stands between the crash and the traffic.
func _by_signal(s: SignalSite) -> Array:
	if active.get("kind", "") == "crash" and not event.is_empty():
		var a: Dictionary = s.approaches[0]
		var best := 1e9
		for q: Dictionary in s.approaches:
			var d: float = Vector3(q.stop[0], q.stop[1], q.stop[2]).distance_to(event.wrecks[0].global_position)
			if d < best:
				best = d
				a = q
		var h := Vector3(a.heading[0], 0, a.heading[1])
		var at := Vector3(a.stop[0], a.stop[1], a.stop[2]) - h * (34.0 if active.truth == "too_close" else 15.0)
		# Nobody is left standing where the car goes, nor right behind it.
		var t: Traffic = game.main.traffic
		for i in range(t.cars.size() - 1, -1, -1):
			if t.cars[i].trouble == 0.0 and t.cars[i].run < 0.0 and t.cars[i].pos.distance_to(at - h * 4.0) < 13.0:
				t._remove(i)
		return [at, h]
	return game.parking(s)


## Builds what stands there, once there is ground to put it on.
func _raise() -> void:
	if _staged or active.is_empty():
		return
	var w: World = game.main.world
	if w.ground(active.at, -99.0) < -90.0:
		return
	match active.kind:
		"crash":
			event = game.crashes.stage(active.site, active.truth, active.seed)
			if event.is_empty():
				return
			active.truth = event.why.cause
			active.info.hurt = active.seed % 3 - 1
			event.told = true
			event.medic = true    # the officer asks for the ambulance
		"flagger": _road_work()
		"disabled": _break_down()
	_staged = true
	at_job = true


const IN := -2.5                     # where their work begins, from the place of the job


## One lane for both directions, past a crew with their truck and the officer's car behind it.
static func _closure(e: Dictionary) -> Dictionary:
	return ZonePlan.shape("flag", e.cls, int(e.mph), false, 34.0, 0.0)


## The lane is shared by the same rule as at every other work zone: the paddles say who may come, and nobody comes to it
## while there is somebody in it from the other end.
func _paddles() -> void:
	if _zone == null or _zone.flags == null or post == null:
		return
	for i in 2:
		_zone.flags.show_(i, post.says[i] == Officer.STOP)
	if game.main.traffic.led:
		for r in _zone.flags.rules:
			r.look(game.main.traffic.lane(r.lane), get_physics_process_delta_time())


func _road_work() -> void:
	var w: World = game.main.world
	var e: Dictionary = w.net.edges[active.edge]
	var s0: float = active.s
	var root := Node3D.new()
	things.root = root
	add_child(root)
	_zone = ZoneSite.lay(root, w, game.main.traffic, active.edge, 1.0, s0 + IN, _closure(e))
	_zone.fill()
	_zone.leave_be()
	_zone.empty_lane()
	if post and _zone.flags:
		# The lines where they stop are the ones the paddles hold.
		for i in 2:
			var r := _zone.flags.rules[i]
			post.ways[i].lanes = {r.lane: r.hold}
			post.ways[i].clear = {r.lane: r.out}
	# Their truck, and two people at work.
	var mi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = Vehicles.mesh("truck")
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_color(0, Color(0.85, 0.40, 0.05))
	mi.multimesh = mm
	root.add_child(mi)
	mi.global_transform = Transform3D(Basis.looking_at(WorkZone.heading(e, s0 + 9.0), Vector3.UP), WorkZone.spot(w, e, s0 + 9.0, 2.6))
	for i in 2:
		var h := PoliceFigure.make("worker", int(active.seed) + i)
		h.word = Officer.STOP
		h.process_mode = Node.PROCESS_MODE_INHERIT
		h.look = Vector3(cos(i * 2.0), 0, sin(i * 2.0))
		root.add_child(h)
		h.global_position = WorkZone.spot(w, e, s0 - 1.5 + i * 2.5, 2.6)
		h.set_process(false)
	_mate = PoliceFigure.make("worker", int(active.seed) + 9)
	_mate.give_paddle()
	root.add_child(_mate)
	var far := ZonePlan.station(_zone.g, 1)
	_mate.global_position = _zone.at_(far.x, far.y)
	_mate.look = _zone.ahead_(far.x)


func _break_down() -> void:
	var t: Traffic = game.main.traffic
	var best := -1
	for side in 2:
		for id: int in t._of_edge.get(int(active.edge) * 2 + side, []):
			if not t.net.lanes[id].turn:
				best = id
	if best < 0:
		return
	var l := t.lane(best)
	var s := HandPost.along(l, active.at)
	for i in range(t.cars.size() - 1, -1, -1):
		if t.cars[i].pos.distance_to(active.at) < 34.0:
			t._remove(i)
	_broken = t.pour(best, s, true)
	if _broken == null:
		return
	_broken.v = 0.0
	_broken.trouble = 1.0
	var side := _broken.dir.cross(Vector3.UP)
	var who := game.peds.stander(_drop(_broken.pos + side * 3.4), -side)
	things.driver = who
	add_child(who)
	_use("talk", who.position + Vector3(0, 1.0, 0), Vector3(0.7, 1.9, 0.7), "The driver", func() -> void:
		if active.info.talked.is_empty():
			active.info.talked[0] = 2
			active.info.said.append(["Driver", "It just died on me. I put my flashers on and got out on the curb side."])
			GameState.toast.emit("\"It just died on me. I put my flashers on and got out on the curb side.\"", "info")
		else:
			GameState.toast.emit("\"Thanks for stopping.\"", "info"), "Talk")


# ---------------------------------------------------------------- gear

func grab(what: String) -> void:
	if what == "vest":
		vest = not vest
		car.out("vest", 1 if vest else -1)
		return
	if hands.held == what:
		car.out(what, -1)
		hands.take("")
		_marks_reach()
		return
	if hands.held != "":
		GameState.toast.emit("Your hands are full. Put it back first.", "warn")
		return
	if int(car.stock[what]) < 1:
		GameState.toast.emit("None left in the car.", "warn")
		return
	car.out(what, 1)
	hands.take(what)
	_marks_reach()
	if what == "paddle" and post:
		hands.turn_paddle(post.says[0] != Officer.GO)


## Sets something down in the street.
func _put(what: String, at: Vector3, face: Vector3) -> void:
	if active.is_empty():
		GameState.toast.emit("Take a job first. Gear stays in the car until then.", "warn")
		return
	var n := PoliceHands.thing(what)
	add_child(n)
	n.global_position = at
	n.global_basis = Basis.looking_at(-face, Vector3.UP)
	n.set_meta("what", what)
	placed.append(n)
	_noise(at, "clunk")
	var size: Vector3 = {"cone": Vector3(0.4, 0.8, 0.4), "flare": Vector3(0.45, 0.35, 0.45), "stop": Vector3(0.8, 2.3, 0.5)}[what]
	var u := Usable.make(n, Vector3(0, size.y / 2.0, 0), size, {"cone": "Cone", "flare": "LED flare", "stop": "Stop sign"}[what], func() -> void: pick_up(n), "Pick it up")
	u.reach = 3.0
	# Flares and cones go out by the handful: the next one is in the hand at once.
	hands.take("")
	if what in ["cone", "flare"] and int(car.stock[what]) > int(PoliceCar.GEAR[what][3]) - 4:
		car.out(what, 1)
		hands.take(what)
	deed("put", what)


func pick_up(n: Node3D) -> void:
	var k: String = n.get_meta("what")
	if hands.held != "" and hands.held != k:
		GameState.toast.emit("Your hands are full.", "warn")
		return
	# They stack: what is in the hand already goes back in the count.
	if hands.held == k:
		car.out(k, -1)
	placed.erase(n)
	n.queue_free()
	hands.take(k)


func flares_out() -> int:
	return placed.filter(func(n: Node3D) -> bool: return n.get_meta("what") in ["flare", "cone"] and n.global_position.distance_to(scene_at()) < 60.0).size()


func packed() -> bool:
	return placed.is_empty() and hands.held == "" and car.all_back()


# ---------------------------------------------------------------- directing traffic

## Where the job is: for a crash, between the wrecks.
func scene_at() -> Vector3:
	if not event.is_empty() and event.wrecks.size() > 1 and is_instance_valid(event.wrecks[0]) and is_instance_valid(event.wrecks[1]):
		return (event.wrecks[0].global_position + event.wrecks[1].global_position) / 2.0
	return _broken.pos if _broken else active.get("at", Vector3.ZERO)


## Where the officer stands to be seen.
func stand() -> Vector3:
	var at: Vector3 = active.at
	if active.kind == "flagger":
		var e: Dictionary = game.main.world.net.edges[active.edge]
		var near := ZonePlan.station(_closure(e), 0)
		at = WorkZone.spot(game.main.world, e, float(active.s) + IN + near.x, near.y)
	elif active.kind == "gates":
		# Beside the track, off to the side of the street.
		var x: Dictionary = game.main.railway.crossings[active.x]
		at = x.at + _off_road(x)
	at.y = game.main.world.ground(at, at.y, at.y + 3.0)
	return at


## Beside the street and short of the track, on the officer's side.
func _off_road(x: Dictionary) -> Vector3:
	var e: Dictionary = game.main.traffic.net.edges[active.edge]
	var s := _along_edge(e, x.at)
	return WorkZone.spot(game.main.world, e, s - Railway.STOP + 1.0, WorkZone.find_kerb(game.main.world, e, s - Railway.STOP, 1.0) - 0.4) - x.at


func reach_() -> float:
	if post is Officer:
		var r := 8.0
		for a: Dictionary in active.site.approaches:
			r = maxf(r, Vector2(a.stop[0] - active.at.x, a.stop[2] - active.at.z).length())
		return minf(r, 24.0) + 1.0
	return 16.0 if active.kind == "gates" else 12.0


func in_post() -> bool:
	if post == null or game.player.truck or active.is_empty():
		return false
	var at: Vector3 = active.at if post is Officer or active.kind == "gates" else stand()
	return Vector2(game.player.global_position.x - at.x, game.player.global_position.z - at.z).length() < reach_()


## Gives a word to whoever the officer looks at.
func say(word: String) -> void:
	if post == null or not directing:
		return
	var i := looking
	if active.kind == "flagger":
		i = 0
	if i < 0:
		GameState.toast.emit("Look down the street you mean.", "warn")
		return
	helper.saw("said")
	if word == "walk":
		var n: int = post.wave(i)
		if n == 0:
			GameState.toast.emit("There is no crosswalk on that side.", "warn")
		elif post.moving(i):
			blame(12, "Waved people out in front of cars that had been told to go")
		return
	if word == Officer.HOLD and not post is Officer:
		word = Officer.GO
	post.tell(i, word)


func _work(delta: float) -> void:
	if active.is_empty():
		return
	if is_instance_valid(_zone):
		(game.main.traffic.obstacles as Array).append_array(_zone.obstacles())
		_paddles()
	if _broken:
		for k: float in [-0.3, 0.0, 0.3]:
			(game.main.traffic.obstacles as Array).append([_broken.pos + _broken.dir * _broken.length * k, 0.95, true, _broken])
	if car.driver == null and car.lights != "off" and active.kind in ["crash", "disabled", "flagger"] and _staged:
		# Room to work behind a car with its lights on, and on the marks in the road.
		(game.main.traffic.obstacles as Array).append([car.global_position + car.global_basis.z * 6.2, 1.7, true])
		if active.info.has("begin") and not active.info.hauled:
			for at: Vector3 in active.info.begin.values():
				(game.main.traffic.obstacles as Array).append([at, 1.6, true])
	for n in placed:
		(game.main.traffic.obstacles as Array).append([n.global_position, 0.8, true])
	if directing:
		# Drivers go round somebody who stands still and directs them, where they would wait for anybody else.
		for o: Array in game.main.traffic.obstacles:
			if o.size() == 2 and o[1] == 0.5 and (o[0] as Vector3).distance_squared_to(game.player.global_position) < 0.1:
				o.append(true)
	if post:
		_post(delta)
	match active.kind:
		"flagger": _share(delta)
		"gates": _trains()
		"school": _kids(delta)
		"letout": _crowd(delta)
	_timers(delta)


func _post(delta: float) -> void:
	var here := in_post()
	if here:
		_gone = 0.0
		if not directing and not active.info.over:
			directing = true
			post.start()
	elif directing:
		# A step or two out of it is still being there.
		_gone += delta
		if _gone > 4.0:
			directing = false
			post.stop()
	hands.directing = directing
	post.vest = vest
	post.night = GameState.night > 0.35
	post.wand = game.player._torch.visible
	looking = 0 if active.kind == "flagger" and directing else (post.facing(game.player.global_position, -game.player.cam.global_basis.z) if directing else -1)
	if post is HandPost:
		# At road work and at the crossing the count goes on wherever the officer is.
		if active.kind == "flagger" or directing:
			post.step(delta)
	if directing and post.orders > 0:
		active.info.run += delta
	elif not directing and post is Officer and active.kind == "letout" and active.site.cab.sw.police_manual and not active.info.over and far(active) < 60.0:
		# Run by the button on the cord instead: the same minutes and the same waits count.
		active.info.run += delta
		post.step(delta)
	if post is Officer and not active.info.over:
		if post.hits > 0:
			blame(25, "Waved on two streets at once, and two cars met")
		elif post.scares > 0:
			blame(12, "Waved on two streets at once, and cars nearly met")
		elif post.clash > 2.0:
			blame(8, "Two streets that cross were told to go together")
	if active.kind in ["dark", "letout"] and active.info.run >= RUN and not active.info.over:
		_relieved()


## The crew has the power back, or the crowd has gone.
func _relieved() -> void:
	active.info.over = true
	if active.kind == "dark":
		active.site.cab.utility = true
		active.site.cab.battery = _saved.get("battery", {})
		_saved = {}
		GameState.toast.emit("The power is back and the signal is starting up. Nice work. Step out when it's clear.", "good")
	else:
		GameState.toast.emit("The lot is empty. The signal can have it back.", "good")
	_leave_post()


func _leave_post() -> void:
	directing = false
	hands.directing = false
	post.stop()


func _look() -> void:
	if not _staged and not game._moving and active.kind not in ["dark", "school", "letout", "radar", "gates"] and far(active) < 200.0:
		_raise()
	if not event.is_empty():
		_scene()
	_safe()
	if not active.info.protected and active.kind in ["crash", "disabled"] and _staged and car.driver == null and car.lights == "scene" and car.global_position.distance_to(scene_at()) < 45.0:
		active.info.protected = true
		GameState.toast.emit("Your car covers the scene.", "good")


## The officer's own safety, which is watched the same as everybody's.
func _safe() -> void:
	var p := game.player
	if p.truck or not p.perch.is_empty() or far(active) > 90.0:
		return
	var at := p.global_position
	# Whoever stands still and directs is where they should be, and drivers go round them.
	var posted: bool = directing and post.orders > 0 and p.velocity.length() < 0.6
	for c: Traffic.Car in game.main.traffic.cars if not posted else []:
		var to := at - c.pos
		if to.length_squared() > 900.0 or c.v < 5.5 or c.trouble > 0.0:
			continue
		var ahead := to.dot(c.dir)
		if absf(to.dot(Vector3(-c.dir.z, 0, c.dir.x))) > 1.3:
			continue
		if ahead < c.v * 1.6 + c.length * 0.5 and ahead > 0.0:
			var i: int = post.index(game.main.traffic.lane(c.lane)) if post is Officer else -1
			# One who was told to stop and is still braking is nobody's fault.
			if i >= 0 and post.says[i] == Officer.STOP and post.since[i] < 5.0:
				continue
			blame(8, "Stepped into a lane before stopping it")
			if not vest:
				blame(7, "Worked in the road without the vest")
	if not vest and (directing and post.orders > 0 or not placed.is_empty()):
		blame(7, "Worked in the road without the vest")


# ---------------------------------------------------------------- each kind of post

func _open_up() -> void:
	if is_instance_valid(_zone):
		_zone.clear()
	_zone = null


func _share(delta: float) -> void:
	if not _staged or active.info.over:
		return
	# The other end keeps its paddle to STOP until this one has stopped its own and the lane is empty.
	var mine_: bool = post.says[0] == Officer.GO
	_turn_t += delta
	match _turn:
		"none":
			post.tell(1, Officer.STOP)
			if post.says[0] == "":
				# Nobody has taken this end yet.
				return
			if mine_:
				_turn = "mine"
				_turn_t = 0.0
			elif post.inside(0) == 0 and (_turn_t > 10.0 or post.queue[1] > 0 and active.info.get("last", "") != "his"):
				_turn = "his"
				_turn_t = 0.0
				post.tell(1, Officer.GO)
		"mine":
			if not mine_:
				_turn = "none"
				_turn_t = 0.0
				if active.info.get("last", "") != "mine":
					active.info.last = "mine"
					active.info.turns += 1
		"his":
			if mine_ and _turn_t < 2.0:
				# Both at the same moment: they give way.
				_turn_t = 9.0
				post.queue[1] = 0
			elif mine_:
				blame(20, "Sent cars into the one lane while the other end was using it")
			if _turn_t > 22.0 or _turn_t > 8.0 and post.queue[1] == 0:
				post.tell(1, Officer.STOP)
				_turn = "his_out"
				_turn_t = 0.0
		"his_out":
			if mine_ and post.inside(1) > 0:
				blame(20, "Sent cars into the one lane while the other end was using it")
			if post.inside(1) == 0 or _turn_t > 25.0:
				_turn = "none"
				_turn_t = -8.0
				active.info.last = "his"
				GameState.toast.emit("The other end is holding. The lane is yours.", "info")
	if is_instance_valid(_mate):
		_mate.word = post.says[1]
	if active.info.turns >= TURNS and _turn == "none":
		active.info.over = true
		post.tell(0, Officer.GO)
		post.tell(1, Officer.GO)
		_leave_post()
		GameState.toast.emit("The crew is done for the day and the road is open both ways.", "good")
		_open_up()
		if things.has("root"):
			things.root.queue_free()
			things.erase("root")


## The other flagger is holding and the lane is empty.
func lane_free() -> bool:
	return post is HandPost and _turn in ["none", "mine"] and post.says[1] == Officer.STOP and post.inside(1) == 0


func _trains() -> void:
	if active.info.over or not directing and active.info.trains == 0 and post.orders == 0:
		return
	var r: Railway = game.main.railway
	var x: Dictionary = r.crossings[active.x]
	var due := r.due(x)
	if _train.is_empty():
		# The slow one comes last, and all of them the same way: nobody meets on the one track.
		active.info.gap = float(active.info.get("gap", 30.0)) + get_process_delta_time()
		if due > 900.0 and active.info.gap > 25.0:
			_train = r.send(active.x, "freight" if active.info.trains == TRAINS - 1 else "passenger", 42.0, int(active.info.get("way", 0)))
			active.info.way = _train.way
			active.info.met_ = false
			GameState.toast.emit("Dispatch: a train will be at your crossing in about 40 seconds.", "warn")
		return
	if r.hits > _hits:
		_hits = r.hits
		blame(30, "A train hit a car at the crossing")
	if due < 11.0 and due > 0.0 and post.says.any(func(w: String) -> bool: return w != Officer.STOP):
		blame(15, "Traffic was not stopped both ways with a train close")
	if due < 0.5:
		active.info.met_ = true
	if active.info.met_ and due > 900.0:
		_train = {}
		active.info.gap = 0.0
		active.info.trains += 1
		if active.info.trains >= TRAINS:
			active.info.over = true
			x.erase("failed")
			_leave_post()
			GameState.toast.emit("The maintainer has the gates working again. The crossing can look after itself.", "good")


func train_due() -> float:
	return game.main.railway.due(game.main.railway.crossings[active.x]) if active.has("x") else 9999.0


func _kids(delta: float) -> void:
	if active.info.over or not directing:
		return
	active.info.kids = post.walked
	if post.walked >= KIDS:
		active.info.over = true
		GameState.toast.emit("That was the last group. They're all across.", "good")
		_leave_post()
		return
	_kid_t -= delta
	if _kid_t > 0.0 or game.peds.list.any(func(w: Pedestrians.Walker) -> bool: return w.stage == 1 and is_same(w.way, active.site.d.crosswalks[_crossing(active.site)])):
		return
	_kid_t = 16.0
	game.peds.group(active.site, _crossing(active.site), 3, _rng.randi() % 2)


## The approach a crowd comes in on, and the one a school crosses in front of.
func heavy() -> int:
	if active.kind == "school":
		return post._legs[_crossing(active.site)]
	return int(active.seed) % active.site.approaches.size()


func _crowd(delta: float) -> void:
	_pour_t -= delta
	if active.info.over or _pour_t > 0.0 or far(active) > 200.0:
		return
	_pour_t = 2.6
	var lanes: Array = active.site.approaches[heavy()].lanes
	var l: Traffic.Lane = game.main.traffic.lane(int(lanes[_rng.randi() % lanes.size()].id))
	game.main.traffic.pour(l.id, maxf(l.starts + 6.0, l.length - 190.0))


# ---------------------------------------------------------------- radar

## The car nearest the crosshair, for the radar.
func _aimed() -> Traffic.Car:
	var c := game.player.cam
	var best := 0.9985
	var out: Traffic.Car = null
	for q: Traffic.Car in game.main.traffic.cars:
		var to := q.pos + Vector3(0, 0.8, 0) - c.global_position
		if to.length() > 130.0 or to.length() < 6.0:
			continue
		var d := to.normalized().dot(-c.global_basis.z)
		if d > (best if to.length() > 40.0 else best - 0.004):
			best = d
			out = q
	return out


## Reads and logs one car's speed. The number is for the traffic engineer; nobody is stopped for it.
func clock_car() -> void:
	var c := _aimed()
	if c == null:
		GameState.toast.emit("No car in the beam.", "warn")
		return
	if _logged.has(c.uid) or c.v < 2.0:
		return
	_logged[c.uid] = true
	active.info.speeds.append(roundi(c.v * 2.23694))
	GameState.toast.emit("%d mph. %d of %d." % [active.info.speeds[-1], active.info.speeds.size(), SPEEDS], "info")


func _unhandled_input(e: InputEvent) -> void:
	if not mine() or active.get("kind", "") != "radar" or game.player.truck or game.player.frozen or game.player.close_up:
		return
	if e is InputEventKey and e.pressed and not e.echo and e.is_action("work"):
		clock_car()


# ---------------------------------------------------------------- a crash scene

func label(k: int) -> String:
	var q: Dictionary = event.why.a if k == 0 else event.why.b
	return "%s %s" % [q.get("color", "gray"), {"suv": "SUV"}.get(q.get("kind", "car"), q.get("kind", "car"))]


func _scene() -> void:
	if not event.settled or active.info.hauled:
		return
	for k in mini(2, event.wrecks.size()):
		var w: Wreck = event.wrecks[k]
		if not is_instance_valid(w):
			continue
		if not things.has("car%d" % k):
			var u := _use("car%d" % k, w.global_position + Vector3(0, 0.8, 0), Vector3(2.2, 1.7, w.length + 0.3), label(k).capitalize().replace("Suv", "SUV"), _roll_to.bind(k), func() -> String: return "Take the measurement here" if hands.rolling and active.info.get("from", -1) == k else ("" if active.info.measured.has(k) else "Roll the wheel here from the start of its marks"), func() -> void: photo(k), "Take a picture")
			u.global_basis = w.global_basis
			var from := _begins(k)
			var chalk := MeshInstance3D.new()
			var s := Solid.new()
			s.turned(Vector3.ZERO, Vector3.UP, [Vector2(0.20, 0.0), Vector2(0.20, 0.008), Vector2(0.14, 0.008), Vector2(0.14, 0.0)], "#f1f0e8:0.95", 28)
			chalk.mesh = s.mesh()
			_stand("chalk%d" % k, chalk, _drop(from))
			_use("start%d" % k, from + Vector3(0, 0.1, 0), Vector3(0.7, 0.5, 0.7), "Where the %s began to skid" % label(k), _roll_from.bind(k), func() -> String: return "Start the measuring wheel" if hands.held == "wheel" else "Bring the measuring wheel")
		# A car that is nudged takes its place along.
		(things["car%d" % k] as Usable).global_transform = Transform3D(w.global_basis, w.global_position + Vector3(0, 0.8, 0))
	_marks_reach()
	for k in mini(2, event.people.size()):
		var n: Node3D = event.people[k]
		if is_instance_valid(n) and not things.has("who%d" % k):
			if k == 1 and is_instance_valid(event.people[0]) and n.global_position.distance_to(event.people[0].global_position) < 1.5:
				# Not one inside the other.
				n.global_position = _drop(event.people[0].global_position + event.wrecks[1].global_basis.z * 1.6)
			_use("who%d" % k, n.global_position + Vector3(0, 1.0, 0), Vector3(0.8, 1.9, 0.8), "Driver of the %s" % label(k), talk.bind(k), func() -> String: return "Ask if they are hurt" if not active.info.talked.has(k) else ("Ask what happened" if active.info.talked[k] == 1 else ""))


## The marks are in nobody's way until there is something to measure them with.
func _marks_reach() -> void:
	for k in 2:
		if things.has("start%d" % k):
			(things["start%d" % k] as Usable).collision_layer = Usable.LAYER if hands.held == "wheel" else 0


## Where a car's tires locked. When a car has come to rest on top of the place, as far back along the skid as it can be
## got at.
func _begins(k: int) -> Vector3:
	if active.info.has("begin") and active.info.begin.has(k):
		return active.info.begin[k]
	var at := _first_mark(k)
	var own: Vector3 = event.wrecks[k].global_position
	var back := (at - own) * Vector3(1, 0, 1)
	back = back.normalized() if back.length() > 0.3 else (event.wrecks[k].global_basis.z as Vector3)
	for i in 30:
		var under := false
		for w: Wreck in event.wrecks:
			var q := w.to_local(at)
			under = under or absf(q.x) < 1.9 and absf(q.z) < w.length / 2.0 + 0.8
		if not under:
			break
		at += back * 0.5
	at = _drop(at)
	if event.settled:
		if not active.info.has("begin"):
			active.info.begin = {}
		active.info.begin[k] = at
	return at


func _first_mark(k: int) -> Vector3:
	var w: Wreck = event.wrecks[k]
	var best := w.global_position + w.global_basis.z * 4.0
	var most := 0.0
	for line in w.marks:
		if not line.is_empty() and line[0].distance_to(w.global_position) > most:
			most = line[0].distance_to(w.global_position)
			best = line[0]
	return best


func true_length(k: int) -> float:
	var a := _begins(k)
	var b: Vector3 = event.wrecks[k].global_position
	return Vector2(a.x - b.x, a.z - b.z).length()


## How far along a skid the player stands, from its start.
func _along_skid(k: int) -> float:
	var a := _begins(k)
	var d: Vector3 = (event.wrecks[k].global_position - a) * Vector3(1, 0, 1)
	return (game.player.global_position - a).dot(d.normalized())


func _roll_from(k: int) -> void:
	if hands.held != "wheel":
		GameState.toast.emit("The measuring wheel is in the back of the car.", "warn")
		return
	hands.rolled = 0.0
	hands.rolling = true
	active.info.from = k
	active.info.stood = _along_skid(k)
	GameState.toast.emit("The wheel is at zero. Walk it straight to the %s." % label(k), "info")


func _roll_to(k: int) -> void:
	if not hands.rolling or active.info.get("from", -1) != k:
		return
	hands.rolling = false
	# The wheel itself starts on the mark and ends at the car, wherever its owner stands: only a crooked walk adds to it.
	var got := hands.rolled + float(active.info.stood) + true_length(k) - _along_skid(k)
	active.info.measured[k] = got
	if not active.info.has("lengths"):
		active.info.lengths = {}
	active.info.lengths[k] = true_length(k)
	GameState.toast.emit("%s: %s." % [label(k).capitalize().replace("Suv", "SUV"), feet(got)], "good")


static func feet(m: float) -> String:
	return "%d feet" % roundi(m / 0.3048)


func photo(k: int) -> void:
	if active.info.photos.has(k):
		return
	active.info.photos[k] = true
	GameState.toast.emit("Picture of the %s." % label(k), "good")


## A picture taken with the phone counts for whatever is in it.
func _photo(from: Variant) -> void:
	if event.is_empty() or not from is Transform3D:
		return
	for k in mini(2, event.wrecks.size()):
		var to: Vector3 = event.wrecks[k].global_position - from.origin
		if to.length() < 30.0 and to.normalized().dot(-from.basis.z.normalized()) > 0.85:
			photo(k)


func talk(k: int) -> void:
	var said := ""
	if not active.info.talked.has(k):
		active.info.talked[k] = 1
		said = "My neck hurts. I'd like somebody to look at it." if active.info.hurt == k else "I'm shaken up, but I'm okay."
	elif active.info.talked[k] == 1:
		active.info.talked[k] = 2
		said = statement(k)
	else:
		said = "That's all I remember."
	if said != "That's all I remember.":
		active.info.said.append(["Driver of the %s" % label(k), said])
	GameState.toast.emit("\"%s\"" % said, "info")


## What a driver says of it. It comes from what they were really shown.
func statement(k: int) -> String:
	var a: Dictionary = event.why.a
	var b: Dictionary = event.why.b
	match active.truth:
		"ran_red": return "I was going %s. I thought I still had time. I didn't look at the light again." % a.way if k == 0 else "I was going %s and my light was green. They came out of %s right in front of me." % [b.way, a.street]
		"dark": return "There were no lights at all, so I kept going." if k == 0 else "Nothing was lit up. I figured the other street would wait for me."
		"too_close": return "They stopped and I was right behind them. I hit the brakes, but there was no room." if k == 0 else "I was standing at the line. Then somebody hit me from behind."
		"waved_on": return "The officer waved me through." if k == 0 else "I was waved through too."
	return "It happened so fast."


## An ambulance for somebody who is hurt. Another trade may take the call; with none, it comes by itself after a while.
func request_ambulance(at: Vector3, nature: String) -> void:
	if active.is_empty() or active.info.ambulance >= 0.0:
		return
	active.info.ambulance = 0.0
	for c: Crew in game.crews.values():
		if c != self and c.has_method("request_ambulance"):
			c.call("request_ambulance", at, "crash" if active.kind == "crash" else nature)
	GameState.toast.emit("Dispatch: an ambulance is on the way to you.", "info")


## A tow truck for what cannot drive away. The same: it comes by itself when nobody else takes it.
func request_tow(at: Vector3) -> void:
	if active.is_empty() or active.info.tow >= 0.0:
		return
	if active.kind == "crash" and (active.info.measured.size() < 2 or active.info.photos.size() < 2):
		blame(4, "Had the cars towed before the scene was measured and photographed")
	active.info.tow = 0.0
	for c: Crew in game.crews.values():
		if c != self and c.has_method("request_tow"):
			c.call("request_tow", at)
	GameState.toast.emit("Harborside Towing: we're on the way.", "info")


func _timers(delta: float) -> void:
	var i: Dictionary = active.info
	if i.ambulance >= 0.0 and i.ambulance < AMBULANCE:
		# One that is on its way through the streets is waited for, but not for ever.
		i.called = float(i.get("called", 0.0)) + delta
		var ems := game.medic.ems
		if i.ambulance + delta < AMBULANCE or i.called > 70.0 or ems._there > 0.0 or ems.engine == null and ems.waiting.is_empty():
			i.ambulance += delta
		if i.ambulance >= AMBULANCE:
			GameState.toast.emit("The ambulance crew has the driver. They'll be fine.", "good")
			if not event.is_empty() and i.hurt >= 0 and event.people.size() > i.hurt and is_instance_valid(event.people[i.hurt]):
				event.people[i.hurt].visible = false
	if i.tow >= 0.0 and i.tow < TOW:
		i.tow += delta
		if i.tow >= TOW:
			i.hauled = true
			for k: String in things.keys():
				if k.begins_with("car") or k.begins_with("who") or k.begins_with("chalk") or k.begins_with("start") or k in ["talk", "driver"]:
					if is_instance_valid(things[k]):
						things[k].queue_free()
					things.erase(k)
			if not event.is_empty():
				i.why = event.why
				i.sketch = sketch()
				game.crashes.haul(event)
				event = {}
			if _broken:
				if _broken in game.main.traffic.cars:
					game.main.traffic._remove(game.main.traffic.cars.find(_broken))
				_broken = null
			GameState.toast.emit("The tow truck has hauled everything away. Pick up your gear and open the road.", "good")


## The scene from above, for the diagram: [{at, turn, length, from, name}] in metres from the middle of the junction.
func sketch() -> Array:
	if event.is_empty():
		return active.info.get("sketch", [])
	var out := []
	for k in mini(2, event.wrecks.size()):
		var w: Wreck = event.wrecks[k]
		if not is_instance_valid(w):
			continue
		var f := -w.global_basis.z
		var a := _begins(k)
		out.append({"at": Vector2(w.global_position.x - active.at.x, w.global_position.z - active.at.z), "turn": atan2(f.x, -f.z), "length": w.length, "from": Vector2(a.x - active.at.x, a.z - active.at.z), "name": label(k)})
	return out


# ---------------------------------------------------------------- how it stands

func checks() -> Array:
	if active.is_empty():
		return []
	var i: Dictionary = active.info
	var out := []
	match active.kind:
		"dark": out = [["Traffic run by hand until the power is back: %d%%" % int(minf(1.0, i.run / RUN) * 100.0), i.over]]
		"letout": out = [["The crowd is out: %d%%" % int(minf(1.0, i.run / RUN) * 100.0), i.over]]
		"school": out = [["Kids across: %d of %d" % [mini(i.kids, KIDS), KIDS], i.over]]
		"flagger": out = [["Turns taken with the one lane: %d of %d" % [mini(i.turns, TURNS), TURNS], i.over]]
		"gates": out = [["Trains through safely: %d of %d" % [mini(i.trains, TRAINS), TRAINS], i.over]]
		"radar": out = [["Speeds logged: %d of %d" % [mini(i.speeds.size(), SPEEDS), SPEEDS], i.speeds.size() >= SPEEDS]]
		"disabled": out = [["Car behind it with the lights on", i.protected], ["Flares or cones out behind: %d of %d" % [mini(_most_out(), FLARES), FLARES], _most_out() >= FLARES], ["Talked to the driver", not i.talked.is_empty()], ["Towed away", i.hauled]]
		"crash":
			out = [["Scene covered by your car", i.protected], ["Flares or cones out: %d of %d" % [mini(_most_out(), FLARES), FLARES], _most_out() >= FLARES],
				["Both drivers checked and heard", i.talked.size() > 1 and i.talked.values().min() > 1]]
			if i.hurt >= 0 and i.talked.has(i.hurt):
				out.append(["Ambulance for the hurt driver", i.ambulance >= AMBULANCE])
			out.append(["Skids measured: %d of 2" % i.measured.size(), i.measured.size() > 1 or i.hauled, true])
			out.append(["Pictures of both cars", i.photos.size() > 1 or i.hauled, true])
			out.append(["Cars towed", i.hauled])
	if active.kind != "radar":
		out.append(["All your gear is back in the car", packed() and (not out.is_empty() and out[0][1])])
	out.append(["Report written on the tablet", i.log])
	return out


func _most_out() -> int:
	active.info.out_ = maxi(active.info.get("out_", 0), flares_out() if _staged and not active.info.hauled else 0)
	return active.info.out_


## The report can be written when the rest is done.
func can_write() -> bool:
	return not active.is_empty() and checks().slice(0, -1).all(func(c: Array) -> bool: return c[1] or c.size() > 2)


func write_up() -> void:
	if can_write():
		active.info.log = true
		GameState.toast.emit("Report written.", "good")


# ---------------------------------------------------------------- the marks

## Out of a hundred: 35 for safety, 20 for the work, 20 for the true cause where there is one to find (else the work
## counts 40), 15 for the time drivers lost against the same place with nobody there, 10 for the records.
func close(said: String) -> Dictionary:
	var notes := []
	var i: Dictionary = active.info
	var care := 35
	for d: Array in active.deeds:
		if d[0] == "blame":
			care -= int(d[1][0])
			notes.append([-int(d[1][0]), d[1][1]])
	care = maxi(0, care)
	var full := 20 if active.kind == "crash" else 40
	var work_ := maxi(0, full - _missed(notes))
	var total := care + work_
	if active.kind == "crash":
		if said == active.truth:
			total += 20
			notes.append([20, "Found the true cause: %s" % CAUSES[said].to_lower()])
		else:
			notes.append([0, "What really happened: %s" % CAUSES[active.truth].to_lower()])
	var time := 15
	if post and post.passed > 5 and active.kind in ["dark", "letout", "flagger", "gates"]:
		time = Officer.marks(post.average(), i.alone, 15)
		notes.append([time - 15, "Drivers lost %d seconds each. With nobody here it would be about %d" % [roundi(post.average()), roundi(i.alone)]])
		if post.longest > 0:
			notes.append([0, "Longest line: %d cars" % post.longest])
	else:
		time = maxi(0, 15 - int(maxf(0.0, minutes / float(active.limit) - 1.0) * 20.0))
		if time < 15:
			notes.append([time - 15, "Took %d minutes. The target was %d" % [int(minutes), active.limit]])
	total += time
	var rec := _records(notes)
	total += rec
	var stars := mini(2 if care < 18 else 5, 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1))))
	if not practice:
		directed += i.run / 60.0
		scenes += int(active.kind == "crash")
	return _book(said, total, stars, notes)


func _missed(notes: Array) -> int:
	var n := 0
	var off := []
	match active.kind:
		"crash":
			if active.info.measured.size() < 2:
				off.append([6, "Both skids should be measured before the tow"])
			if active.info.photos.size() < 2:
				off.append([4, "Take pictures of both cars"])
		"dark", "letout":
			if post and post.most_wait > 100.0:
				off.append([8, "Somebody waited %d seconds" % int(post.most_wait)])
			if post and post.walk_clash > 0:
				off.append([6, "People were waved out while cars had the go"])
	for q: Array in off:
		n += q[0]
		notes.append([-q[0], q[1]])
	return n


func _records(notes: Array) -> int:
	if active.kind != "crash":
		return 10
	var n := 10
	for k: int in active.info.measured:
		var real: float = active.info.get("lengths", {}).get(k, -1.0)
		if real > 0.0 and absf(active.info.measured[k] - real) > maxf(1.5, real * 0.2):
			n -= 3
			notes.append([-3, "A skid was measured at %s and is %s long" % [feet(active.info.measured[k]), feet(real)]])
	if active.info.measured.size() < 2:
		n -= 2
		notes.append([-2, "The diagram has no distances for both cars"])
	return n


func _more() -> Dictionary:
	return {"directed": directed, "scenes": scenes}


func _bring_back(d: Dictionary) -> void:
	directed = float(d.get("directed", 0.0))
	scenes = int(d.get("scenes", 0))


# ---------------------------------------------------------------- what the card and the phone show

func card_line(_j: Dictionary) -> String:
	if active.is_empty() or post == null or not directing:
		return ""
	if active.kind == "gates":
		var d := train_due()
		return "Train in %d seconds" % int(d) if d < 100.0 and d > 0.0 else ("Train crossing" if d <= 0.0 else "No train close")
	if active.kind == "flagger":
		return "Your paddle: %s. Other end: %s" % ["SLOW" if post.says[0] == Officer.GO else "STOP", "SLOW" if post.says[1] == Officer.GO else "STOP"]
	return "Average wait %d s. In line: %s" % [roundi(post.average()), ", ".join(post.queue.map(func(n: int) -> String: return str(n)))]


const SAID := {"": "no word yet", "stop": "stopped", "go": "going", "hold": "going, lefts wait"}

func hints() -> Array:
	if active.get("kind", "") == "radar" and not game.player.truck:
		return [[Keys.title("work"), "clock the car in the crosshair"], [Keys.title("tablet"), "tablet"]]
	if directing and post:
		var out := []
		if active.kind == "flagger":
			out.append(["Your end", SAID[post.says[0]]])
			return out + [[Keys.title("hands"), "STOP"], [Keys.title("keys"), "SLOW"]]
		out.append(["Facing", "%s: %s" % [post.name_of(looking), SAID[post.says[looking]]] if looking >= 0 else "look down a street"])
		out += [[Keys.title("hands"), "stop"], [Keys.title("keys"), "go"]]
		if post is Officer:
			out += [[Keys.title("meter"), "go, lefts wait"], [Keys.title("gauge"), "wave people across"]]
		return out
	if hands.held == "wheel":
		return [["Wheel", feet(hands.rolled) if hands.rolling else "not started"], [Keys.title("use"), "start and stop at the marks"]]
	if hands.held != "":
		return [[Keys.title("use"), "set it down"], [Keys.title("coach"), "walk me through"]]
	return [[Keys.title("tablet"), "tablet"], [Keys.title("phone"), "phone"], [Keys.title("torch"), "light"], [Keys.title("coach"), "walk me through"]]


func actions(_j: Dictionary) -> Array:
	var out := []
	if active.is_empty():
		return out
	var i: Dictionary = active.info
	if active.kind == "crash" and i.hurt >= 0 and i.talked.has(i.hurt) and i.ambulance < 0.0:
		out.append(["Ask for an ambulance", func() -> void:
			request_ambulance(scene_at(), "neck pain after a crash")
			pages.again(), true])
	if active.kind in ["crash", "disabled"] and _staged and i.tow < 0.0:
		out.append(["Ask for a tow truck", func() -> void:
			request_tow(scene_at())
			pages.again()])
	return out


func people() -> Array:
	return [["Harborside Towing", "Tows whatever cannot drive away", func() -> void:
		if active.get("kind", "") in ["crash", "disabled"] and _staged:
			request_tow(scene_at())
		else:
			GameState.toast.emit("\"Harborside Towing. Call us when you have something to haul.\"", "info")],
		["Dispatch, ambulance desk", "For anybody who is hurt", func() -> void:
		if active.get("kind", "") == "crash" and active.info.hurt >= 0 and active.info.talked.has(active.info.hurt):
			request_ambulance(scene_at(), "neck pain after a crash")
		else:
			GameState.toast.emit("\"Is somebody hurt? Check on them first and call us back.\"", "info")]]


func marks() -> Array:
	var out := []
	for q: Dictionary in details.list.values():
		out.append([q.site.at, "Officer directing", UI.ACCENT])
	return out


const GUIDE := [
	["Stuck?", """Press {coach} on any job and somebody walks you through it: the next thing to do, why, and a ring round the place. Press {coach} again to go on alone."""],
	["Hand signals", """Stand where every driver can see you, in the middle if you can. Look down the street you mean, then give the word. A whistle goes with it.
- {hands}: stop. An arm straight out, palm up. One long blast.
- {keys}: go. The arm bends and beckons. Two short blasts.
- {meter}: go, but left turns wait.
- {gauge}: people on that side may walk.
Your hand counts for more than the signal, a stop sign, or a flashing light. Every driver follows it as long as they can see you.
Wear the vest. After dark turn your light on with {torch}, or they see you far too late."""],
	["Running an intersection", """1. Stop everybody before you walk out.
2. Let the street with the longer line go, both directions of it.
3. When its line is gone, or the other one has waited long enough, stop it. Wait until the middle is empty.
4. Wave people across in front of the street that is stopped.
5. Then let the other street go.
Never let two streets that cross go at once. They trust you, and nobody looks.
A long line needs a longer turn. Short turns waste time, because every change leaves the middle empty for a while.
Hold the left turns when they block the cars behind them, and give them the road when the other side is empty."""],
	["The police panel", """The signal cabinet has a small door marked POLICE. Your key fits that one and no other. Take the keys out with {keys} when you are not directing.
- SIGNALS turns the lights off.
- FLASH puts it in flash.
- CONTROL to MANUAL hands it to the button on the cord: each press moves the signal to its next step, so you can stretch a green for a crowd.
Put every switch back before you go. The rest of the cabinet belongs to the signal crew."""],
	["A crash scene", """1. Stop your car between the crash and the traffic with the light bar on.
2. Put flares or cones out behind it.
3. Check on people first. If somebody is hurt, ask for an ambulance from the job page or your phone.
4. Hear both drivers. Be kind. They have had a bad day.
5. Take a picture of each car, with {work} at the car or with your phone.
6. Roll the measuring wheel from where the skid begins to where the car stands.
7. Ask for a tow truck. When the cars are gone, pick up your gear.
8. Say what happened on the report. The skids, the lights and what people saw should fit together."""],
	["Road work and the paddle", """One lane is left for both directions. You have one end and the crew's flagger has the other.
- Hold STOP with {hands}. The other end lets its line through when your side is empty.
- Wait until they hold and the last car is past you. Then show SLOW with {keys}.
- Never turn to SLOW while somebody is still in the lane."""],
	["A crossing with no gates", """The trains still run and nothing warns the drivers. Dispatch tells you about each one.
Stop both directions at least fifteen seconds before the train. Keep them stopped until the last car is by, then let them go."""],
	["Speed counts", """Stand well off the road, put the crosshair on a car and press {work}. The numbers go to the traffic engineer, who may change the timing or the signs. Nobody is stopped for it."""],
]
