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
## The other forms of some of them: see Forms.
const FORMS := {
	"disabled": {
		"starts": ["Car stalled in a lane", ["A car stalled in front of us. The driver keeps turning the key.", "There's a car sitting in the lane with its hood up."], -2, -10],
		"flat": ["Flat tire in a lane", ["Somebody has a flat and is trying to change it with cars going by. That can't be safe.", "I've got a flat and a spare, but nobody is slowing down for me."], 0, 0],
		"unwell": ["Driver who doesn't feel well", ["A man stopped in the middle of the lane. He doesn't look well.", "I pulled over as far as I could. I feel dizzy, and I shouldn't drive."], 2, 40],
		"empty": ["Car left in a lane", ["There's a car in the lane with nobody in it. It's been there since I went to lunch.", "Somebody just walked away from their car. It's blocking the whole lane."], -1, 0],
	},
}
## What is said there, the first time and after that: [who, first, then].
const HEARD := {
	"": ["Driver", "It just died on me. I put my flashers on and got out on the curb side.", "Thanks for stopping."],
	"starts": ["Driver", "It died when I stopped, and then it wouldn't start. That was a while ago. Should I try it again?", "It's running! I'll take it straight to a shop."],
	"flat": ["Driver", "It's only a flat, and I have a spare. I just didn't want to kneel next to that traffic by myself.", "Almost done. Thanks for watching my back."],
	"unwell": ["Driver", "I got dizzy, and my chest feels tight. I didn't want to hurt anybody, so I stopped.", "I'll sit right here. Thank you for staying with me."],
	"empty": ["Note on the dash", "Nobody inside. The engine is cold, and there's a note on the dash: Out of gas, back soon.", "Nobody inside, and nobody coming."],
}
const FIX := 40.0                    # seconds it takes to change a tire, once somebody keeps the traffic off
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
const TOW_WAIT := 180.0              # for the truck that really comes, before the cars go anyway
const AMBULANCE := 30.0
const FLARES := 3
const TOOLS := ["Hands", "Keys", "Radar"]
const BY_HAND := ["", "", ""]        # while the same keys are words to the drivers

var car: PoliceCar
var hands: PoliceHands
var details := PoliceDetails.new()
var share := PoliceShare.new()
var post: RefCounted                 # the Officer or HandPost of the job in hand
var directing := false
var vest := false
var placed: Array[Node3D] = []
var event := {}                      # the crash in hand, of Crashes
var _aid := {}                       # the ambulance asked for, while another player has the call: see MedicCalls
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
var _stream := []                    # cars the job brings: see PoliceShare.pour. [seconds between them, where from]
var _dark := -1                      # node of the signal this job has put out
var _put_ := []                      # the car that has quit, as PoliceShare.put_car takes it
var _asked := []                     # the train asked for of whoever runs the streets
var _kids_asked := []
var _waves := {}                     # crosswalk -> how often people were waved over there
var _rail_hits := 0
var _had := {}                       # kind -> the form it had last


func _init() -> void:
	id = "police"
	title = "Police traffic detail"
	icon = "shield"
	group = "Emergency services"
	company = "City Police, Traffic Unit"
	blurb = "Dark signals, crash scenes and road details, run by hand."
	pitch = "You're the traffic unit of the city police. When a signal goes dark, you stand in the middle and run it with your hands and a whistle, and drivers do what you tell them. Keep crash scenes safe, find out what happened, share one lane past road work, and stop traffic for trains when the gates are out. Safety and courtesy are the whole job."
	channel = "Police"
	home = Maps.at("headquarters")
	levels = ["Traffic officer", "Senior traffic officer", "Crash investigator", "Traffic sergeant", "Traffic lieutenant"]
	tools = TOOLS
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
	share.traffic = game.main.traffic
	share.sites = game.signals.corners
	share.rail = game.main.railway
	share.peds = game.peds
	share.details = details
	share.meet = game.crashes.meet
	share.mine = _told_of
	share.counted = _counted
	add_child(share)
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


func forms() -> Dictionary:
	return FORMS


func form() -> String:
	return Forms.of(active, FORMS)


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
	Forms.deal(j, FORMS, _rng, _had)
	if j.kind in AT_SIGNAL:
		var list := game.signals.corners.filter(func(s: SignalSite) -> bool: return s.approaches.size() == 4 and s.rail.is_empty() and s.d.district != "rural" and _near_home(s.at) and s.cab.mode == Cabinet.NORMAL and not details.list.has(s.id) and (j.kind != "school" or _crossing(s) >= 0) and game.jobs.active.get("site") != s)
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
	if j.kind == "radar":
		# Where there is something to count.
		list.sort_custom(func(a: int, b: int) -> bool: return net.edges[a].vol > net.edges[b].vol)
		list = list.slice(0, maxi(6, list.size() / 5))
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
	_stream = []
	_asked = []
	_kids_asked = []
	_waves = {}
	_rail_hits = 0
	_pour_t = 0.0
	idle_reading = "-- mph"
	var t: Traffic = game.main.traffic
	if active.has("site"):
		var s: SignalSite = active.site
		var o := Officer.at(t, s)
		o.met = game.crashes.meet
		post = o
		active.info.alone = Officer.alone(game.storms.volume(s)) + (50.0 if active.kind == "letout" else 0.0)
		if active.kind == "dark" or active.get("truth", "") == "dark":
			_saved = darken(s)
			_dark = int(s.d.node)
		if active.kind == "letout":
			_stream = [2.6, []]
			for q: Dictionary in s.approaches[heavy()].lanes:
				var l := t.lane(int(q.id))
				_stream[1].append([l.id, maxf(l.starts + 6.0, l.length - 190.0), -1])
	elif active.kind == "gates":
		var x: Dictionary = game.main.railway.crossings[active.x]
		x.failed = true
		var e: Dictionary = t.net.edges[active.edge]
		var s := _along_edge(e, x.at)
		post = HandPost.make(t, active.edge, s, s, Railway.STOP + 1.0)
		_hits = post.struck()
		active.info.alone = 60.0
	elif active.kind == "flagger":
		post = PoliceShare.hand_post(t, _ends())
		active.info.alone = 60.0
	elif active.kind == "radar":
		_stream = [4.5, _far_off(t, active.edge, active.at)]


## Puts a signal out, battery and all. Gives what `lighten` needs to put it back.
static func darken(s: SignalSite) -> Dictionary:
	var was := {"utility": s.cab.utility, "left": s.cab.battery.get("left", 0.0)}
	s.cab.utility = false
	if not s.cab.battery.is_empty():
		s.cab.battery.left = 0.0
	return was


static func lighten(s: SignalSite, was: Dictionary) -> void:
	s.cab.utility = was.utility
	if not s.cab.battery.is_empty():
		s.cab.battery.left = was.left


## Where cars can come from to pass a place on a street both ways, out of sight of it where the streets allow.
static func _far_off(t: Traffic, edge: int, at: Vector3) -> Array:
	const FAR := 170.0
	var out := []
	for side in 2:
		for id: int in t._of_edge.get(edge * 2 + side, []):
			if t.net.lanes[id].turn:
				continue
			var far := HandPost.along(t.lane(id), at)
			var n := out.size()
			if far < FAR:
				for k in t.net.lanes.size():
					for w: Dictionary in t.net.lanes[k].next:
						if w.to.any(func(q: Variant) -> bool: return int(q) == id):
							var l := t.lane(k)
							for i in l.next.size():
								if l.next[i].to == id:
									out.append([k, maxf(l.starts + 6.0, l.length - (FAR - far)), i])
			if out.size() == n:
				out.append([id, maxf(6.0, far - FAR), -1])
	return out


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


# ---------------------------------------------------------------- a job half done

const COUNTS := ["says", "delay", "passed", "longest", "orders"]
const AT_LIGHTS := ["near", "scares", "hits", "clash", "walked", "walk_clash", "most_wait"]
const SWITCHES := ["police_flash", "police_manual", "police_signals"]


func built() -> bool:
	return active.kind in ["dark", "school", "letout", "radar", "gates"] or _staged or bool(active.info.get("hauled", false))


## Two cars that met are written down as they lie. Only while they still slide does a crash start over.
func pack_job() -> Dictionary:
	var here: bool = active.kind == "crash" and _staged and not active.info.hauled
	if here and (event.is_empty() or not event.settled or event.wrecks.is_empty()):
		return {}
	var d := {"job": Unfinished.slim(active), "city": {}, "vest": vest, "gear": [], "lights": car.lights, "board": car.board}
	if here:
		d.crash = game.crashes.kept_as(event)
	d.car = car.stock.duplicate()
	if hands.held != "":
		d.car[hands.held] = int(d.car[hands.held]) + 1
	for n in placed:
		d.gear.append([n.get_meta("what"), n.global_transform])
	if post:
		d.post = Unfinished.props(post, COUNTS + (AT_LIGHTS if post is Officer else []))
	if active.has("site"):
		d.panel = SWITCHES.map(func(k: String) -> bool: return bool(active.site.cab.sw.get(k, k == "police_signals")))
	return d


## The street fills anew, so whoever had the one lane has left it, and a train that was on its way is sent again.
func unpack_job(d: Dictionary) -> bool:
	super(d)
	var i: Dictionary = active.info
	vest = d.vest
	car.reset()
	for k: String in d.car:
		car.stock[k] = int(d.car[k])
		car._fill(k)
	car.set_lights(d.lights)
	car.board = d.board
	car._text.text = d.board
	for q: Array in d.gear:
		_stand_out(q[0], q[1].origin, q[1].basis)
	if post and d.has("post"):
		Unfinished.set_props(post, d.post)
	if d.has("panel"):
		for k in SWITCHES.size():
			active.site.cab.sw[SWITCHES[k]] = d.panel[k]
	if active.kind == "gates":
		_train = {}
		i.met_ = false
		if i.over:
			game.main.railway.crossings[active.x].erase("failed")
	elif active.kind == "flagger":
		if i.over:
			_open_up()
			if things.has("root"):
				things.root.queue_free()
				things.erase("root")
		else:
			post.says[1] = Officer.STOP
	elif d.has("crash"):
		# In place of the one that has just been set up.
		_clear_the_cars()
		if not event.is_empty():
			game.crashes.haul(event)
		event = game.crashes.put_back(d.crash, active.site)
		event.medic = true
	elif active.kind == "dark" and i.over and not _saved.is_empty():
		lighten(active.site, _saved)
		active.site.cab.utility = true
		_saved = {}
		_dark = -1
	if i.hauled:
		_staged = true
		at_job = true
		if _broken:
			if _broken in game.main.traffic.cars:
				game.main.traffic._remove(game.main.traffic.cars.find(_broken))
			_broken = null
		for k: String in ["driver", "talk"]:
			if things.has(k):
				things[k].queue_free()
				things.erase(k)
	return true


func _clear_the_scene() -> void:
	_aid = {}
	if post:
		post.stop()
	directing = false
	_by_hand(false)
	hands.reset()
	for n in placed:
		if is_instance_valid(n):
			n.queue_free()
	placed.clear()
	if active.has("site") and not _saved.is_empty():
		lighten(active.site, _saved)
	if active.has("site"):
		for sw: String in ["police_flash", "police_manual"]:
			active.site.cab.sw[sw] = false
		active.site.cab.sw.police_signals = true
	_saved = {}
	_dark = -1
	_put_ = []
	_stream = []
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
	elif active.kind == "disabled" and not active.info.hauled and (_broken == null or _broken not in game.main.traffic.cars and not game.main.traffic.led):
		for k: String in ["driver", "talk"]:
			if things.has(k):
				things[k].queue_free()
				things.erase(k)
		_broken = null
		_staged = false


const BACK := 34.0                    # m behind the stop line, where a whole row of cars ran into each other


## At a signal the car stands at the curb of an approach; at a crash it stands between the crash and the traffic.
func _by_signal(s: SignalSite) -> Array:
	if active.get("kind", "") == "crash" and not event.is_empty():
		var a: Dictionary = s.approaches[0]
		var best := 1e9
		for q: Dictionary in s.approaches:
			var d: float = Vector3(q.stop[0], q.stop[1], q.stop[2]).distance_to(game.crashes.middle(event))
			if d < best:
				best = d
				a = q
		var h := Vector3(a.heading[0], 0, a.heading[1])
		var at := Vector3(a.stop[0], a.stop[1], a.stop[2]) - h * (BACK if active.truth == "too_close" else 15.0)
		# Nobody is left standing where the car goes, nor right behind it.
		var t: Traffic = game.main.traffic
		for i in range(t.cars.size() - 1, -1, -1):
			if t.cars[i].trouble == 0.0 and t.cars[i].run < 0.0 and t.cars[i].pos.distance_to(at - h * 4.0) < 13.0:
				t._remove(i)
		return [at, h]
	return game.parking(s)


## Builds what stands there, once there is ground to put it on.
func _raise() -> void:
	if _staged or active.is_empty() or active.info.hauled:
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


## Where the lane they share begins and ends, and how far before it cars stop. Another computer that runs these streets is
## told the same: with other lines there, whoever waits would count as being in the lane, and no turn would ever come.
func _ends() -> Array:
	var g := _closure(game.main.traffic.net.edges[active.edge])
	return ["edge", active.edge, float(active.s) + IN + ZonePlan.start(g), float(active.s) + IN + ZonePlan.finish(g), ZonePlan.LINE]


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
	_zone.empty_lane(true)
	if post and _zone.flags:
		post.line_up(_zone.flags)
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
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 2.4, Vehicles.LENGTH.truck)
	cs.shape = box
	cs.position.y = 1.4
	body.add_child(cs)
	mi.add_child(body)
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
	PoliceShare.clear(t, active.at, 34.0)
	_put_ = [best, s, ["sedan", "suv", "van"][int(active.seed) % 3], Crashes.COLORS.values()[int(active.seed) % Crashes.COLORS.size()]]
	_broken = PoliceShare.put_car(t, _put_)
	var side := _broken.dir.cross(Vector3.UP)
	if form() == "empty":
		var u := _use("talk", _broken.pos + Vector3(0, 0.9, 0), Vector3(2.0, 1.4, 3.0), "The car", _ask, "Look inside")
		u.global_basis = Basis.looking_at(_broken.dir, Vector3.UP)
		return
	if form() == "unwell":
		active.info.hurt = 0
		if active.info.ambulance >= AMBULANCE:
			return
	var who := game.peds.stander(_drop(_broken.pos + side * 3.4), -side)
	things.driver = who
	add_child(who)
	_use("talk", who.position + Vector3(0, 1.0, 0), Vector3(0.7, 1.9, 0.7), "The driver", _ask, func() -> String: return "Have them try it again" if form() == "starts" and not active.info.talked.is_empty() else "Talk")


## A word with whoever is with the car that has quit, or a look into it.
func _ask() -> void:
	var q: Array = HEARD[form()]
	var i: Dictionary = active.info
	var first: bool = i.talked.is_empty()
	GameState.toast.emit(q[1 if first else 2] if form() == "empty" else "\"%s\"" % q[1 if first else 2], "info")
	if first:
		i.talked[0] = 2
		i.said.append([q[0], q[1]])
		if form() == "flat":
			i.fix = 0.0
	elif form() == "starts":
		_drive_off("It started. The lane is free. Pick up your gear.")


## They drive away by themselves: nobody has to come for the car.
func _drive_off(text: String) -> void:
	active.info.hauled = true
	if _broken:
		_broken.trouble = 0.0
	_broken = null
	_put_ = []
	_clear_the_cars()
	GameState.toast.emit(text, "good")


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
	_stand_out(what, at, Basis.looking_at(-face, Vector3.UP))
	_noise(at, "clunk")
	# Flares and cones go out by the handful: the next one is in the hand at once.
	hands.take("")
	if what in ["cone", "flare"] and int(car.stock[what]) > int(PoliceCar.GEAR[what][3]) - 4:
		car.out(what, 1)
		hands.take(what)
	deed("put", what)


func _stand_out(what: String, at: Vector3, turned: Basis) -> void:
	var n := PoliceHands.thing(what)
	add_child(n)
	n.global_position = at
	n.global_basis = turned
	n.set_meta("what", what)
	placed.append(n)
	var size: Vector3 = {"cone": Vector3(0.4, 0.8, 0.4), "flare": Vector3(0.45, 0.35, 0.45), "stop": Vector3(0.8, 2.3, 0.5)}[what]
	var u := Usable.make(n, Vector3(0, size.y / 2.0, 0), size, {"cone": "Cone", "flare": "LED flare", "stop": "Stop sign"}[what], func() -> void: pick_up(n), "Pick it up")
	u.reach = 3.0


func pick_up(n: Node3D) -> void:
	var k: String = n.get_meta("what")
	if hands.held != "" and hands.held != k:
		GameState.toast.emit("Your hands are full. Put it back first.", "warn")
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

## Whether the car is near enough to keep the traffic off the scene.
func covers() -> bool:
	return car.global_position.distance_to(scene_at()) < 45.0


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
		if post is Officer:
			for k: int in post._legs.size():
				if post._legs[k] == i:
					_waves[k] = int(_waves.get(k, 0)) + 1
		if n == 0:
			GameState.toast.emit("There's no crosswalk on that side. Look at one of the others.", "warn")
		elif post.moving(i):
			blame(12, "Waved people out in front of cars that had been told to go")
		return
	if word == Officer.HOLD and not post is Officer:
		word = Officer.GO
	if active.kind == "school" and word != Officer.STOP:
		# The signal works here: a street that is let go goes by its light again, not through a red one.
		word = ""
	post.tell(i, word)


## What drivers keep clear of: gear on the road, the crew's side of the cones, and room to work behind the car.
func _ways() -> Array:
	var out := []
	if car.driver == null and car.lights != "off" and active.kind in ["crash", "disabled", "flagger"] and _staged:
		out.append([car.global_position + car.global_basis.z * 6.2, 1.7, true])
		if active.info.has("begin") and not active.info.hauled:
			for at: Vector3 in active.info.begin.values():
				out.append([at, 1.6, true])
	for n in placed:
		out.append([n.global_position, 0.8, true])
	return out


## The car that has quit is one of the traffic, so it is there only as long as the traffic is. When somebody else runs
## the streets it stands in theirs; when they come back to this computer it has to be put in again.
func _keep_there() -> void:
	var t: Traffic = game.main.traffic
	if t.led or game._moving:
		return
	if _broken not in t.cars:
		_broken = PoliceShare.put_car(t, _put_)


func _work(delta: float) -> void:
	if active.is_empty():
		return
	(game.main.traffic.obstacles as Array).append_array(_ways())
	if is_instance_valid(_zone):
		(game.main.traffic.obstacles as Array).append_array(_zone.obstacles())
		_paddles()
	if _broken:
		_keep_there()
	if directing:
		# Drivers go round somebody who stands still and directs them, where they would wait for anybody else.
		for o: Array in game.main.traffic.obstacles:
			if o.size() == 2 and o[1] == 0.5 and (o[0] as Vector3).distance_squared_to(game.player.global_position) < 0.1:
				o.append(true)
	if post:
		_post(delta)
	if not _stream.is_empty():
		_bring(delta)
	if not event.is_empty() and game.main.traffic.led:
		# Crashes rest while somebody else runs the streets. This one is worked here.
		game.crashes._live(event, delta)
	match active.kind:
		"flagger": _share(delta)
		"gates": _trains(delta)
		"school": _kids(delta)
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
	_by_hand(directing and not _at_cabinet())
	if game.main.traffic.led and post is Officer:
		post.look_on(delta)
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


## While the officer directs, the keys that pick a tool are words to the drivers instead. At the cabinet they are tools
## again, for the police panel.
func _by_hand(yes: bool) -> void:
	if hands.directing == yes:
		return
	hands.directing = yes
	tools = BY_HAND if yes else TOOLS
	if yes:
		Kit.tool = "hands"


func _at_cabinet() -> bool:
	if not post is Officer:
		return false
	var at: Array = active.site.d.cabinet.p
	return Vector2(at[0] - game.player.global_position.x, at[2] - game.player.global_position.z).length_squared() < 7.0


## The crew has the power back, or the crowd has gone.
func _relieved() -> void:
	active.info.over = true
	if active.kind == "dark":
		if not _saved.is_empty():
			lighten(active.site, _saved)
		active.site.cab.utility = true
		_saved = {}
		_dark = -1
		GameState.toast.emit("The power is back and the signal is starting up. Nice work. Step out when it's clear.", "good")
	else:
		GameState.toast.emit("The lot is empty. The signal can have it back.", "good")
	_leave_post()


func _leave_post() -> void:
	if directing:
		hands.relieved = 1.0
	directing = false
	_by_hand(false)
	post.stop()


func _look() -> void:
	if not _staged and not game._moving and active.kind not in ["dark", "school", "letout", "radar", "gates"] and far(active) < 200.0:
		_raise()
	if not event.is_empty():
		_scene()
	if active.kind == "radar":
		_read()
	_safe()
	if not active.info.protected and active.kind in ["crash", "disabled"] and _staged and car.driver == null and car.lights == "scene" and covers():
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
			blame(8, "Stepped into a lane before stopping it" if post else "Stepped out in front of a moving car")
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


func _trains(delta: float) -> void:
	if active.info.over or not directing and active.info.trains == 0 and post.orders == 0:
		return
	var r: Railway = game.main.railway
	var x: Dictionary = r.crossings[active.x]
	var due := r.due(x)
	if _train.is_empty():
		# The slow one comes last, and all of them the same way: nobody meets on the one track.
		active.info.gap = float(active.info.get("gap", 30.0)) + delta
		if due > 900.0 and active.info.gap > 25.0:
			var kind_ := "freight" if active.info.trains == TRAINS - 1 else "passenger"
			if not active.info.has("way"):
				active.info.way = 1 if _rng.randf() < 0.5 else -1
			if game.main.traffic.led:
				_asked = [1 if _asked.is_empty() else int(_asked[0]) + 1, active.x, kind_, 42.0, active.info.way]
				_train = {"asked": true}
			else:
				_train = r.send(active.x, kind_, 42.0, active.info.way)
			active.info.lost = 0.0
			active.info.met_ = false
			GameState.toast.emit("Dispatch: a train will be at your crossing in about 40 seconds.", "warn")
		return
	if not game.main.traffic.led and post.struck() > _hits:
		_hits = post.struck()
		blame(30, "A train hit a car at the crossing")
	if due < 11.0 and due > 0.0 and post.says.any(func(w: String) -> bool: return w != Officer.STOP):
		blame(15, "Traffic was not stopped both ways with a train close")
	if due < 0.5:
		active.info.met_ = true
	if not active.info.met_ and due > 900.0:
		# It went with the streets when another player's computer took them over, or never came: another one is sent.
		active.info.lost += delta
		if active.info.lost > 12.0:
			_train = {}
		return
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
	if _kid_t > 0.0 or on_foot()[0] > 0:
		return
	_kid_t = 16.0
	var end := _rng.randi() % 2
	_kids_asked = [1 if _kids_asked.is_empty() else int(_kids_asked[0]) + 1, _crossing(active.site), 3, end]
	if not game.main.traffic.led:
		game.peds.group(active.site, _crossing(active.site), 3, end)


## How many wait to cross at the school, and how many are on their way over.
func on_foot() -> Array:
	return active.info.get("on_foot", [0, 0]) if game.main.traffic.led else PoliceShare.on_foot(game.peds, active.site, active.site.d.crosswalks[_crossing(active.site)])


## Whether anybody still drives through the middle.
func box_busy() -> bool:
	var t: Traffic = game.main.traffic
	if t.led:
		return t.cars.any(func(q: Traffic.Car) -> bool: return not q.link.is_empty() and q.v > 0.3 and q.pos.distance_squared_to(active.at) < 900.0)
	return t._on_node.get(int(active.site.d.node), []).any(func(q: Traffic.Car) -> bool: return q.trouble == 0.0 and q.v > 0.3)


## The approach a crowd comes in on, and the one a school crosses in front of.
func heavy() -> int:
	if active.kind == "school":
		return post._legs[_crossing(active.site)]
	return int(active.seed) % active.site.approaches.size()


## The cars of the job, one after the other. Whoever runs the streets does it when that is not this computer.
func _bring(delta: float) -> void:
	_pour_t -= delta
	if _done_pouring() or game.main.traffic.led or _pour_t > 0.0 or far(active) > 200.0:
		return
	_pour_t = _stream[0]
	PoliceShare.pour(game.main.traffic, _stream[1], _rng)


func _done_pouring() -> bool:
	return active.info.over or active.kind == "radar" and active.info.speeds.size() >= SPEEDS


# ---------------------------------------------------------------- with others in the city

func shared() -> Array:
	return share.tables()


## What the others have to know of this officer: see PoliceShare.
func _told_of() -> Dictionary:
	if not mine() or active.is_empty() or active.info.is_empty():
		return {}
	var at := []
	if post is Officer:
		at = ["node", int(active.site.d.node)]
	elif active.kind == "gates":
		var s := _along_edge(game.main.traffic.net.edges[active.edge], active.at)
		at = ["edge", active.edge, s, s, Railway.STOP + 1.0]
	elif post:
		at = _ends()
	var near := far(active) < 200.0
	return {"by": Party.me(), "post": at, "on": directing, "counts": not directing and active.kind == "letout" and bool(active.site.cab.sw.police_manual) and not active.info.over,
		"says": Array(post.says) if post else [], "sees": [vest, bool(game.player._torch.visible), GameState.night > 0.35], "at": game.player.global_position.snapped(Vector3.ONE * 0.5) if directing else Vector3.ZERO,
		"waves": _waves.duplicate(), "pour": _stream.duplicate(true) if near and not _stream.is_empty() and not _done_pouring() else [], "kids": _kids_asked.duplicate(), "train": _asked.duplicate(),
		"car": _put_.duplicate() if _broken else [], "scene": [active.at, 34.0] if _staged and active.kind in ["crash", "disabled"] else [],
		"gates": int(active.x) if active.kind == "gates" and not active.info.over else -1, "dark": _dark}


## The computer that runs the streets has counted what came of it.
func _counted(l: Array) -> void:
	if active.is_empty() or post == null or not game.main.traffic.led:
		return
	if active.kind == "gates":
		if int(l[8]) > _rail_hits:
			blame(30, "A train hit a car at the crossing")
		_rail_hits = int(l[8])
	if not post is Officer:
		return
	post.credit(l)
	active.info.on_foot = [int(l[11]), int(l[12])]


func scenery() -> Array:
	var out := super()
	if not event.is_empty():
		out.append_array(event.people)
		if game.main.traffic.led:
			out.append_array(event.wrecks)
	return out.filter(func(n: Variant) -> bool: return is_instance_valid(n))


func in_the_way() -> Array:
	if active.is_empty() or car == null:
		return []
	var out := _ways()
	if not event.is_empty() and game.main.traffic.led:
		for w: Variant in event.wrecks:
			if is_instance_valid(w):
				out.append_array(w.circles())
	return out


# ---------------------------------------------------------------- radar

func gun_out() -> bool:
	return Kit.tool == "meter" and hands.gun_shown()


## The car nearest the crosshair, for the radar. One that has been logged gives way to one that has not.
func _aimed() -> Traffic.Car:
	var c := game.player.cam
	var look := -c.global_basis.z
	var best := 0.0
	var out: Traffic.Car = null
	for q: Traffic.Car in game.main.traffic.cars:
		var to := q.pos + Vector3(0, 0.8, 0) - c.global_position
		var far_ := to.length()
		if far_ > 130.0 or far_ < 5.0 or q.v < 2.0:
			continue
		# Within a car's width and a bit of the crosshair, or three degrees.
		var off := acos(clampf(to.dot(look) / far_, -1.0, 1.0))
		var most := maxf(0.052, 2.2 / far_)
		var fit := 1.0 - off / most - (0.5 if _logged.has(q.uid) else 0.0)
		if off < most and (out == null or fit > best):
			best = fit
			out = q
	return out


## The number on the back of the gun, for as long as it is pointed at somebody.
func _read() -> void:
	var c: Traffic.Car = _aimed() if gun_out() else null
	idle_reading = "%d mph" % roundi(c.v * 2.23694) if c else "-- mph"
	hands.show_speed(idle_reading.get_slice(" ", 0))


## Reads and logs one car's speed. The number is for the traffic engineer; nobody is stopped for it.
func clock_car() -> void:
	if active.info.speeds.size() >= SPEEDS:
		GameState.toast.emit("That's all twelve. Write the report on the tablet.", "info")
		return
	var c := _aimed()
	if c == null:
		GameState.toast.emit("No car in the beam. Put the crosshair on one that's moving.", "warn")
		return
	if _logged.has(c.uid):
		GameState.toast.emit("You already have that one.", "warn")
		return
	_logged[c.uid] = true
	active.info.speeds.append(roundi(c.v * 2.23694))
	_noise(game.player.global_position, "click")
	GameState.toast.emit("%d mph. %d of %d." % [active.info.speeds[-1], active.info.speeds.size(), SPEEDS], "info")


func _unhandled_key_input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo or not mine() or car == null or not game.started or game.windows.busy() or game.typing():
		return
	var used := true
	if game.player.truck == car:
		if k.is_action("police_lights"):
			car.switch_lights()
		elif k.is_action("police_siren"):
			car.switch_siren()
		elif k.is_action("police_board"):
			car.next_board()
		else:
			used = false
	elif active.get("kind", "") == "radar" and k.is_action("work") and not game.player.frozen and game.player.close_up == null and not (game.player.target and game.player.target.second.is_valid()):
		if gun_out():
			clock_car()
		else:
			GameState.toast.emit("Take the radar out first: %s." % Keys.title("meter"), "warn")
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- a crash scene

func label(k: int) -> String:
	var q: Dictionary = event.why.a if k == 0 else event.why.b
	return "%s %s" % [q.get("color", "gray"), {"suv": "SUV"}.get(q.get("kind", "car"), q.get("kind", "car"))]


func _scene() -> void:
	if not event.settled or active.info.hauled or event.lifted:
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
	# Back down its own lane. Straight away from the car could be sideways, over the curb and into a wall.
	var back := _came_from(k)
	# With three cars in a row both of the places can come to lie behind the last, and one ring would hide the other.
	var other: Vector3 = active.info.get("begin", {}).get(1 - k, Vector3.ONE * 1.0e6)
	for i in 40:
		if not _covered(at) and ((at - other) * Vector3(1, 0, 1)).length() > 1.4:
			break
		at += back * 0.5
	at = _drop(at)
	if event.settled:
		if not active.info.has("begin"):
			active.info.begin = {}
		active.info.begin[k] = at
	return at


func _came_from(k: int) -> Vector3:
	return (-(event.wrecks[k] as Wreck).came * Vector3(1, 0, 1)).normalized()


## Whether a car or anything else stands where the wheel would be set down.
func _covered(at: Vector3) -> bool:
	for w: Wreck in event.wrecks:
		var q := w.to_local(at)
		if absf(q.x) < 1.9 and absf(q.z) < w.length / 2.0 + 0.8:
			return true
	var b := BoxShape3D.new()
	b.size = Vector3(0.7, 1.0, 0.7)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = [game.player.get_rid()]
	q.transform = Transform3D(Basis.IDENTITY, _drop(at) + Vector3(0, 0.85, 0))
	return not game.main.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _first_mark(k: int) -> Vector3:
	var w: Wreck = event.wrecks[k]
	# One that was only nudged has left none: then it is where it stood.
	var best := w.began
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
	active.info.get_or_add("at_least", {})[k] = [skid_speed(got, _road()), _road(), _limit(k)]
	GameState.toast.emit("%s: %s." % [label(k).capitalize().replace("Suv", "SUV"), feet(got)], "good")


static func cars(n: int) -> String:
	return "1 car" if n == 1 else "%d cars" % n


## How well tires hold when they are locked: the drag factor of a crash report.
const HOLDS := {"dry": 0.62, "wet": 0.45, "snowy": 0.25}


## The least speed a car had when its wheels locked, in mph, from the length of its skid in metres: the square root of
## thirty times the feet times the drag factor. What it still had when it hit comes on top.
static func skid_speed(m: float, road: String) -> int:
	return int(sqrt(30.0 * maxf(0.0, m) / 0.3048 * HOLDS[road]))


func _road() -> String:
	var w: int = game.main.sky.weather
	return "snowy" if game.main.traffic.slick.is_valid() else ("wet" if w >= SkyDome.RAIN else "dry")


## The limit on the street a car came from, in mph, or 0.
func _limit(k: int) -> int:
	var s: SignalSite = active.get("site")
	if s == null or event.is_empty():
		return 0
	var came: Vector3 = (event.wrecks[k] as Wreck).came
	var best := 0.7
	var mph := 0
	for a: Dictionary in s.approaches:
		var like := Vector2(a.heading[0], a.heading[1]).dot(Vector2(came.x, came.z).normalized())
		if like > best:
			best = like
			mph = int(s.street(game.main.world.net, a).mph)
	return mph


static func feet(m: float) -> String:
	return "%d feet" % roundi(m / 0.3048)


func photo(k: int) -> void:
	if active.info.photos.has(k):
		return
	active.info.photos[k] = true
	GameState.toast.emit("Picture of the %s." % label(k), "good")


## A picture taken with the phone counts for whatever is in it.
func _photo(from: Variant) -> void:
	if event.is_empty() or event.lifted or not from is Transform3D:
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


## An ambulance for somebody who is hurt. Another player who is a medic gets the call; with none, it comes by itself
## after a while.
func request_ambulance(at: Vector3, nature: String) -> void:
	if active.is_empty() or active.info.ambulance >= 0.0:
		return
	var i: Dictionary = active.info
	i.ambulance = 0.0
	# To the one who is hurt, wherever they stand beside the cars.
	if not event.is_empty() and i.hurt >= 0 and event.people.size() > i.hurt and is_instance_valid(event.people[i.hurt]):
		at = event.people[i.hurt].global_position
	game.medic.request_ambulance(at, "crash" if active.kind == "crash" else nature, spot(active).name, true)
	_aid = game.medic.calls.near(at)
	GameState.toast.emit("Dispatch: we'll get an ambulance to you.", "info")


## Whether somebody stands there whom the officer has not said a word to yet.
func _unasked() -> bool:
	if active.kind == "disabled":
		return things.has("talk") and active.info.talked.is_empty()
	return range(2).any(func(k: int) -> bool: return things.has("who%d" % k) and not active.info.talked.has(k))


## A tow truck for what cannot drive away. The same: it comes by itself when nobody else takes it.
func request_tow(at: Vector3) -> void:
	if active.is_empty() or active.info.tow >= 0.0 or active.info.hauled:
		return
	if not _unasked() and form() in ["starts", "flat"]:
		GameState.toast.emit("\"Tidewrack Towing. %s\"" % ("Have them try it once more before we come all the way out." if form() == "starts" else "If they have a spare, they don't need us. Just keep the traffic off them."), "warn")
		return
	if form() == "unwell" and active.info.ambulance < 0.0 and not _unasked():
		blame(6, "Called for the tow truck before the ambulance")
	if _unasked():
		GameState.toast.emit("\"Tidewrack Towing. We can come right over. Is everybody all right there? Check on them first, then call us back.\"", "warn")
		return
	if active.kind == "crash" and (active.info.measured.size() < 2 or active.info.photos.size() < 2):
		blame(4, "Had the cars towed before the scene was measured and photographed")
	active.info.tow = 0.0
	if active.kind == "crash" and not game.main.traffic.led:
		game.tow_service.request_tow(at)
	GameState.toast.emit("Tidewrack Towing: we're on the way.", "info")


func _timers(delta: float) -> void:
	var i: Dictionary = active.info
	if i.ambulance >= 0.0 and i.ambulance < AMBULANCE and not MedicCalls.waited_for(_aid):
		# One that is on its way through the streets is waited for, but not for ever.
		if _aid.get("state", "") in ["there", "done"]:
			i.ambulance = AMBULANCE    # another player has taken over
		i.called = float(i.get("called", 0.0)) + delta
		var ems := game.medic.ems
		if i.ambulance + delta < AMBULANCE or i.called > 70.0 or ems._there > 0.0 or ems.engine == null and ems.waiting.is_empty():
			i.ambulance += delta
		if i.ambulance >= AMBULANCE:
			GameState.toast.emit("The ambulance crew has the driver. They'll be fine.", "good")
			if not event.is_empty() and i.hurt >= 0 and event.people.size() > i.hurt and is_instance_valid(event.people[i.hurt]):
				event.people[i.hurt].visible = false
			for k: String in ["driver", "talk"]:
				if active.kind == "disabled" and things.has(k):
					things[k].queue_free()
					things.erase(k)
	if i.has("fix") and not i.hauled and i.protected and covers() and car.lights == "scene":
		i.fix = float(i.fix) + delta
		if i.fix >= FIX:
			_drive_off("The spare is on, and they're on their way. Pick up your gear.")
	if i.tow < 0.0 and not event.is_empty() and event.lifted:
		# Another player's truck has come for them before anybody here asked.
		i.tow = 0.0
	if i.tow >= 0.0 and i.tow < TOW:
		# A truck that is on its way is waited for, but not for ever.
		i.towing = float(i.get("towing", 0.0)) + delta
		if not event.is_empty() and event.settled and not i.has("why"):
			if event.wrecks.size() > 1:
				i.sketch = sketch()
			if event.lifted:
				_let_go_of_the_cars()
		if i.towing > TOW_WAIT or game.main.traffic.led or event.is_empty() or event.wrecks.is_empty() or not game.tow_service.coming(event):
			i.tow = TOW if not event.is_empty() and event.wrecks.is_empty() else i.tow + delta
		if i.tow >= TOW:
			i.hauled = true
			_let_go_of_the_cars()
			if not event.is_empty():
				game.crashes.haul(event)
				event = {}
			if _broken:
				if _broken in game.main.traffic.cars:
					game.main.traffic._remove(game.main.traffic.cars.find(_broken))
				_broken = null
			GameState.toast.emit("The tow truck has hauled everything away. Pick up your gear and open the road.", "good")


## The first car is on its way up: what there was to measure and ask is over.
func _let_go_of_the_cars() -> void:
	if not event.is_empty():
		active.info.why = event.why
		active.info.sketch = sketch()
	_clear_the_cars()


func _clear_the_cars() -> void:
	for k: String in things.keys():
		if k.begins_with("car") or k.begins_with("who") or k.begins_with("chalk") or k.begins_with("start") or k in ["talk", "driver"]:
			if is_instance_valid(things[k]):
				things[k].queue_free()
			things.erase(k)


## The scene from above, for the diagram: [{at, turn, length, from, name}] in metres from the middle of the junction.
func sketch() -> Array:
	if event.is_empty() or event.lifted:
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

## What can only be done while the cars are there may be left once they are gone: it costs marks, and holds nobody up.
func checks() -> Array:
	if active.is_empty():
		return []
	var out := _checks()
	if active.info.hauled:
		for q: Array in out.slice(0, -2):
			if q.size() < 3 and not q[1] and not str(q[0]).begins_with("Ambulance"):
				q.append(true)
	return out


func _checks() -> Array:
	var i: Dictionary = active.info
	var out := []
	match active.kind:
		"dark": out = [["Traffic run by hand until the power is back: %d%%" % int(minf(1.0, i.run / RUN) * 100.0), i.over]]
		"letout": out = [["The crowd is out: %d%%" % int(minf(1.0, i.run / RUN) * 100.0), i.over]]
		"school": out = [["Kids across: %d of %d" % [mini(i.kids, KIDS), KIDS], i.over]]
		"flagger": out = [["Turns taken with the one lane: %d of %d" % [mini(i.turns, TURNS), TURNS], i.over]]
		"gates": out = [["Trains through safely: %d of %d" % [mini(i.trains, TRAINS), TRAINS], i.over]]
		"radar": out = [["Speeds logged: %d of %d" % [mini(i.speeds.size(), SPEEDS), SPEEDS], i.speeds.size() >= SPEEDS]]
		"disabled":
			out = [["Car behind it with the lights on", i.protected], ["Flares or cones out behind: %d of %d" % [mini(_most_out(), FLARES), FLARES], _most_out() >= FLARES], ["Talked to the driver" if form() != "empty" else "Looked inside", not i.talked.is_empty()]]
			if form() == "unwell" and not i.talked.is_empty():
				out.append(["Ambulance for the driver", i.ambulance >= AMBULANCE])
			out.append([{"starts": "Running again and out of the lane", "flat": "Tire changed: %d%%" % int(100.0 if i.hauled else float(i.get("fix", 0.0)) / FIX * 100.0)}.get(form(), "Towed away"), i.hauled])
		"crash":
			out = [["Scene covered by your car", i.protected], ["Flares or cones out: %d of %d" % [mini(_most_out(), FLARES), FLARES], _most_out() >= FLARES],
				["Both drivers checked and heard", i.talked.size() > 1 and i.talked.values().min() > 1]]
			if i.hurt >= 0 and i.talked.has(i.hurt):
				out.append(["Ambulance for the hurt driver", i.ambulance >= AMBULANCE])
			out.append(["Skids measured: %d of 2" % i.measured.size(), i.measured.size() > 1 or i.hauled, true])
			out.append(["Pictures of both cars", i.photos.size() > 1 or i.hauled, true])
			out.append(["Cars towed", i.hauled])
	if active.kind != "radar":
		out.append(["All your gear is back in the car", packed() and (i.hauled or not out.is_empty() and out[0][1])])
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
			notes.append([0, "Longest line: %s" % cars(post.longest)])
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
	if active.kind in ["crash", "disabled"]:
		if not active.info.protected:
			off.append([6, "Your car never covered the scene"])
		if _most_out() < FLARES:
			off.append([4, "The scene was never marked off with flares or cones"])
		if active.info.talked.is_empty():
			off.append([6, "Nobody was asked if they were all right" if form() != "empty" else "Nobody looked inside the car"])
	match active.kind:
		"crash":
			if not active.info.talked.is_empty() and (active.info.talked.size() < 2 or active.info.talked.values().min() < 2):
				off.append([5, "Both drivers should be heard before the cars go"])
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
		return [[Keys.title("work"), "clock the car in the crosshair"] if gun_out() else [Keys.title("meter"), "take the radar out"], [Keys.title("tablet"), "tablet"]]
	if hands.directing and post:
		var out := []
		if active.kind == "flagger":
			out.append(["Your end", SAID[post.says[0]]])
			return out + [[Keys.title("police_stop"), "STOP"], [Keys.title("police_go"), "SLOW"], [Keys.title("police_whistle"), "whistle"]]
		out.append(["Facing", "%s: %s" % [post.name_of(looking), "by the light" if active.kind == "school" and post.says[looking] == "" else SAID[post.says[looking]]] if looking >= 0 else "look down a street"])
		out += [[Keys.title("police_stop"), "stop"], [Keys.title("police_go"), "go"]]
		if post is Officer:
			out += [[Keys.title("police_hold"), "go, lefts wait"], [Keys.title("police_walk"), "wave people across"]]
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
	if form() == "unwell" and not i.talked.is_empty() and i.ambulance < 0.0:
		out.append(["Ask for an ambulance", func() -> void:
			request_ambulance(scene_at(), "chest")
			pages.again(), true])
	if active.kind in ["crash", "disabled"] and _staged and i.tow < 0.0 and not i.hauled:
		out.append(["Ask for a tow truck", func() -> void:
			request_tow(scene_at())
			pages.again()])
	return out


func people() -> Array:
	return [["Tidewrack Towing", "Tows whatever cannot drive away", func() -> void:
		if active.get("kind", "") in ["crash", "disabled"] and _staged:
			request_tow(scene_at())
		else:
			GameState.toast.emit("\"Tidewrack Towing. Call us when you have something to haul.\"", "info")],
		["Dispatch, ambulance desk", "For anybody who is hurt", func() -> void:
		if active.get("kind", "") == "crash" and active.info.hurt >= 0 and active.info.talked.has(active.info.hurt):
			request_ambulance(scene_at(), "neck pain after a crash")
		elif not active.is_empty() and form() == "unwell" and not active.info.talked.is_empty():
			request_ambulance(scene_at(), "chest")
		else:
			GameState.toast.emit("\"Is somebody hurt? Check on them first and call us back.\"", "info")]]


func marks() -> Array:
	var out := []
	for q: Dictionary in details.list.values():
		out.append([q.site.at, "Officer directing", UI.ACCENT])
	return out


const GUIDE := [
	["Stuck?", """Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone."""],
	["Hand signals", """Stand where every driver can see you, in the middle if you can. Look down the street you mean, then give the word. A whistle goes with it.
- {police_stop}: stop. An arm straight out, palm up. One long blast.
- {police_go}: go. The arm bends and beckons. Two short blasts.
- {police_hold}: go, but left turns wait.
- {police_walk}: people on that side may walk.
- {police_whistle}: just the whistle, when somebody needs to look up.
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
	["The police panel", """The signal cabinet has a small door marked POLICE. Your key fits that one and no other. At the cabinet {keys} takes your keys out.
- SIGNALS turns the lights off.
- FLASH puts it in flash.
- CONTROL to MANUAL hands it to the button on the cord: each press moves the signal to its next step, so you can stretch a green for a crowd.
Put every switch back before you go. The rest of the cabinet belongs to the signal crew."""],
	["A crash scene", """1. Stop your car between the crash and the traffic with the light bar on.
2. Put flares or cones out behind it.
3. Check on people first. If somebody is hurt, ask for an ambulance from the Jobs page or your phone. The tow truck only comes once you have talked to them.
4. Hear both drivers. Be kind. They have had a bad day.
5. Take a picture of each car, with {work} at the car or with your phone.
6. Roll the measuring wheel from where the skid begins to where the car stands.
7. Ask for a tow truck. When the cars are gone, pick up your gear.
8. The report works out from each skid how fast that car was going at the very least. A wet road makes the same speed leave a longer skid.
9. Say what happened on the report. The skids, the lights and what people saw should fit together."""],
	["A car broken down", """Block the lane with your car and put flares behind it, as at a crash. Make sure the driver is all right and off the road, then ask for a tow truck from the Jobs page or your phone. Stay until the car is gone, and pick up your gear.
It isn't always a tow:
- A car that stalled may start again after a few minutes. Have them try it.
- With a flat and a good spare they only need somebody to keep the traffic off them.
- If the driver doesn't feel well, the ambulance comes first and the car can wait.
- If nobody is there, look inside before you do anything else."""],
	["The school crossing", """1. Walk out to the middle in a gap, before the kids step off the curb.
2. Stop the cars. Give them a few seconds, and make sure every one of them stands still.
3. Wave the kids across.
4. Once the last one is on the far curb, let the cars go."""],
	["Road work and the paddle", """One lane is left for both directions. You have one end and the crew's flagger has the other.
- Hold STOP with {police_stop}. The other end lets its line through when your side is empty.
- Wait until they hold and the last car is past you. Then show SLOW with {police_go}.
- Never turn to SLOW while somebody is still in the lane."""],
	["A crossing with no gates", """The trains still run and nothing warns the drivers. Dispatch tells you about each one.
Stop both directions at least fifteen seconds before the train. Keep them stopped until the last car is by, then let them go."""],
	["The patrol car", """At the wheel {police_lights} switches the light bar, {police_siren} the siren and {police_board} the message board behind. From outside, point at the driver's door for the lights and at the rear door for the board. The siren stops when you get out."""],
	["Speed counts", """Stand well off the road and take the radar out with {meter}. Put the crosshair on a car and press {work}. The numbers go to the traffic engineer, who may change the timing or the signs. Nobody is stopped for it."""],
]
