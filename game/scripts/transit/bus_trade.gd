class_name BusTrade
extends Crew
## The transit agency's operators: sign in at the garage, look the bus over and write up what is wrong with it, then
## drive a trip to the timetable. Riders, signals, a closed street and a bus that breaks down come with it.
##
## A trip's clock is `info.t`: seconds from when it is due out of its first stop.

const KINDS := {
	"inspect": ["Look over the spare bus", ["The spare has to be ready by the afternoon. Walk around it and write up what you find.", "Nobody has looked at this one since last week. Give it a proper walk-around."], 12, 160, 0, "Walk-around"],
	"short": ["First trip out", ["A short trip on the {short}, with a small bus. A good one to start on.", "The {short} needs a driver for a few stops. Take it easy and stay close to the curb."], 24, 240, 0, "A short trip"],
	"run": ["Take a trip", ["You have the next trip out. The run sheet is on the desk.", "This trip has no driver yet. Look the bus over and take it out."], 34, 320, 1, "A regular trip"],
	"late": ["Catch up a late trip", ["This trip is four minutes behind and people are waiting. The signals will help you a little.", "The driver before you got held up. Take over and get it back on time, without rushing."], 30, 360, 0, "A late trip"],
	"detour": ["A street on the route is closed", ["Road work has closed part of the route. The detour is on your run sheet.", "They are digging up the street. Follow the detour and skip the stops on it."], 34, 380, 2, "A detour"],
	"breakdown": ["The bus that keeps coming back", ["The shop couldn't find anything wrong with it. If it acts up again, stop and call.", "The last driver said this one felt odd. Keep an eye on the dash."], 36, 400, 2, "A breakdown on the road"],
	"full": ["A whole trip, end to end", ["All the way across town, every stop.", "End to end on this one. Keep to the timepoints."], 44, 460, 3, "A whole trip"],
}
## The other forms of a walk-around: see Forms. How much is wrong with the bus goes by it.
const FORMS := {
	"inspect": {
		"clean": ["Look over a bus from the shop", ["This one just came back from the shop. They say it's perfect. Check it anyway.", "It had its yearly inspection last night. Walk around it before it goes out."], -1, 0],
		"worn": ["Look over an old bus", ["This one stood on the back row all winter. Look hard, and write up everything.", "We need every bus we have today, even that one. Find out what's wrong with it."], 3, 40],
	},
}
const WRONG := {"": 2, "clean": 0, "worn": 4}
const PRETRIP := ["inspect", "short", "run", "full"]     # the others had their walk-around this morning
const HOMEWARD := ["short", "run", "full"]              # their driver takes the bus back to the garage
const LENGTH := {"short": 5, "run": 8, "late": 7, "detour": 8, "breakdown": 7}
const FLEET := {"forty": 2114, "thirty": 1406}
const SCHOOLS := ["school", "city_school"]
const JAM := 45.0                    # seconds of standing in a line of cars that belong to any trip
const LONG_FAULT := 480.0            # seconds a mechanic takes to come out and fix it
const TRACKS := 160.0                # metres from which the driver is told about railroad tracks
const TROUBLE := {
	"door": ["The front door won't shut all the way.", "a door that won't shut"],
	"air": ["The buzzer sounds and the air is dropping.", "low air"],
	"hot": ["The engine is running hot.", "a hot engine"],
}

var net: TransitNet
var _had := {}                       # kind -> the form it had last
var bus: CityBus
var watch: BusWatch
var lookout: BusLookout
var voice: BusVoice
var riders: BusRiders
var sheet: RunSheet
var panel: BusHelp
var ai: AiBuses
var size := "forty"
var path: Array = []                 # the legs still to drive, from where the bus is
var most := 99                       # stops to a trip at most: for tests
var trips := 0
var carried := 0
var _rigs: Array[Node3D] = []
var _things: Array[Node3D] = []
var _slow := 0.0
var _off := 0.0
var _was := -1
var _stood := 0.0                    # how long it has been waiting in a line of cars
var _called := -1                    # the last stop that was called out
var _hint := ""                     # what the driver was last told about the way the bus stands at a stop


func _init() -> void:
	id = "bus"
	title = "City bus driver"
	icon = "bus"
	company = Maps.agency("bus", "City Transit")
	group = "Transit"
	blurb = "Forty feet of bus, a timetable, and people who need to get to work."
	pitch = "You drive for the city's bus company. Walk around your bus at the garage and write up what's wrong with it, then take it out on a real route. Pull in close to the curb, let people on and off, put the ramp down when somebody needs it, and leave each timepoint on time, never early."
	home = Maps.at("bus")
	levels = ["Student operator", "Operator", "Regular operator", "Senior operator", "Line instructor"]
	tools = ["Hands", "Flashlight", "Tire gauge"]
	vehicle = "bus"
	opinion = "What riders think of you"
	grant = "From the city for next week"
	guide = GUIDE
	pages = BusPages.new()
	helper = BusCoach.new()


func _wire() -> void:
	net = TransitNet.at(str(Maps.find(GameState.map_id).dir), game.main.world.net)
	panel = BusHelp.new()
	panel.crew = self
	add_child(panel)
	if net:
		for e: int in net.lane_edges:
			for d in 2:
				var list := net.lanes([e, d])
				if list.size() > 1:
					game.main.traffic.bus_lanes[list[-1]] = true
		ai = AiBuses.new()
		ai.trade = self
		add_child(ai)
	game.main.premises.opened.connect(func(p: Premises.Place) -> void:
		if p.id == home:
			_fill_yard())
	GameState.deed.connect(func(what: String, _s: Variant, info: Variant) -> void:
		if what == "bump" and mine() and not active.is_empty():
			# Somebody drove in front of a bus that was already braking for them.
			if lookout.forced() and (bus.pedal > 0.0 or bus.hard):
				_not_mine()
			else:
				blame(8 if float(info) < 6.0 else 15, "Hit something with the bus"))


func kinds() -> Dictionary:
	return KINDS


func alike(_kind: String) -> Array:
	return []


func tabs() -> Array:
	return ["Jobs", "Run", "Defects", "Map", "Guide"] if practice else ["Jobs", "Run", "Defects", "Map", "Office", "Guide"]


func people() -> Array:
	return [["Garage", "Dispatch at " + company, call_garage]]


func _more() -> Dictionary:
	return {"trips": trips, "carried": carried}


func _bring_back(d: Dictionary) -> void:
	trips = int(d.get("trips", 0))
	carried = int(d.get("carried", 0))


# ---------------------------------------------------------------- the bus

func outfit() -> void:
	drive_(size)


## Out front, pointing at the street: beside the bus of another driver when one stands there, with room to walk round both.
func berth() -> Array:
	for x: float in [31.0, 25.6, 36.4, 20.2]:
		var at := base().at(x, 0.0, 66.5)
		if not Party.taken(at, Vector3.BACK):
			return [at, Vector3.BACK]
	return [base().at(31.0, 0.0, 66.5), Vector3.BACK]


func drive_(kind: String, at: Array = []) -> void:
	var old := game.truck
	if old is CityBus and at.is_empty():
		at = [old.global_position, -old.global_basis.z]
	if riders and is_instance_valid(riders):
		riders.queue_free()
		riders = null
	size = kind
	bus = CityBus.make(kind, int(Maps.livery("fleet", FLEET)[kind]))
	bus.traffic = game.main.traffic
	bus.world = game.main.world
	game.add_child(bus)
	if not at.is_empty():
		bus.put(at[0], at[1])
	game.truck = bus
	GameState.truck = bus
	if is_instance_valid(old) and old != bus:
		if old.driver:
			old.driver.truck = null
		old.set_cones(false)
		old.queue_free()
	bus.jolted.connect(_jolted)
	bus.inspected.connect(_inspected)
	bus.called.connect(call_garage)
	watch = BusWatch.new()
	watch.bus = bus
	watch.traffic = game.main.traffic
	watch.wrong.connect(blame)
	lookout = BusLookout.new()
	lookout.bus = bus
	lookout.traffic = game.main.traffic
	lookout.peds = game.peds
	voice = BusVoice.new()
	voice.bank = game.air.desk.talk.bank
	voice.position = Vector3(0, 2.2, bus.rig.nose() + 1.8)
	bus.rig.add_child(voice)
	bus.rig.sign_("", "NOT IN SERVICE")
	_fill_yard()


## Three more buses stand behind the garage.
func _fill_yard() -> void:
	_rigs = _rigs.filter(func(n: Variant) -> bool: return is_instance_valid(n))
	var b := base()
	if b == null or not b.ready or not _rigs.is_empty():
		return
	for i in 3:
		var kind: String = ["forty", "forty", "thirty"][i]
		var root := StaticBody3D.new()
		root.collision_layer = 2
		root.collision_mask = 0
		b.root.add_child(root)
		var at := b.at(21.0, 0.0, 6.5 + i * 5.2)
		root.global_transform = Transform3D(Basis.looking_at(Vector3.RIGHT, Vector3.UP), at)
		var rig := BusRig.make(kind)
		root.add_child(rig)
		rig.pose(BusSystems.new())
		rig.sign_("", "NOT IN SERVICE")
		rig.night(false, false)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(BusRig.W * 2.0, 2.8, float(rig.q.l) * 2.0)
		cs.shape = box
		cs.position.y = 1.6
		root.add_child(cs)
		_rigs.append(root)


# ---------------------------------------------------------------- finding work

func forms() -> Dictionary:
	return FORMS


func _find_place(j: Dictionary) -> void:
	if net == null or base() == null:
		return
	j.at = base().at(31.0, 0.0, 66.0)
	j.spot = base().d.name
	if j.kind == "inspect":
		Forms.deal(j, FORMS, _rng, _had)
		return
	j.seed = _rng.randi() % 1000000
	for i in 24:
		if _plan(j):
			j.title = "%s: route %s to %s" % [KINDS[j.kind][0], j.route, j.to]
			j.text = j.text.format({"short": j.route})
			return
	j.spot = ""


## Picks the trip: which route, which way, from which stop to which.
func _plan(j: Dictionary) -> bool:
	var r: Dictionary = net.small() if j.kind == "short" else net.routes[_rng.randi() % net.routes.size()]
	if r.is_empty() or (j.kind != "short" and r.bus == "thirty"):
		return false
	var dir := _rng.randi() % 2
	var q: Dictionary = r.dirs[dir]
	var n: int = q.stops.size()
	var long := mini(mini(n, most), LENGTH.get(j.kind, n))
	var a := _rng.randi_range(0, n - long)
	j.merge({"route": r.number, "dir": dir, "a": a, "b": a + long - 1, "to": q.to, "bus": r.bus}, true)
	# A bus that goes home before the end of the route says where it stops, as its sign does.
	if j.kind in HOMEWARD and int(j.b) < n - 1:
		j.to = net.stops[int(q.stops[j.b].stop)].name
	var legs := trip_legs(q, a, a + long - 1)
	if legs.size() < 2:
		return false
	j.legs = legs
	j.erase("shut")
	if j.kind == "detour":
		return _close_street(j, q)
	return true


## The legs of a direction from one of its stops to another.
func trip_legs(q: Dictionary, a: int, b: int) -> Array:
	var from: Dictionary = net.stops[int(q.stops[a].stop)]
	var to: Dictionary = net.stops[int(q.stops[b].stop)]
	var i0 := -1
	var i1 := -1
	for i in q.legs.size():
		var k := TransitNet.key(q.legs[i])
		if i0 < 0 and k == TransitNet.key([from.e, from.dir]):
			i0 = i
		if i0 >= 0 and k == TransitNet.key([to.e, to.dir]):
			i1 = i
	return q.legs.slice(i0, i1 + 1) if i0 >= 0 and i1 >= i0 else []


## Finds a block of the trip that can be driven round, and the way round it.
func _close_street(j: Dictionary, q: Dictionary) -> bool:
	var legs: Array = j.legs
	var order := range(2, legs.size() - 2)
	order.reverse()
	if order.size() > 2 and _rng.randf() < 0.5:
		order = order.slice(order.size() / 2) + order.slice(0, order.size() / 2)
	for i: int in order:
		var k := TransitNet.key(legs[i])
		var shut := net.narrow.merged(net.tight)
		shut[k] = true
		if net.edge_length(legs[i][0]) < 60.0:
			continue
		var hit := []
		for n in range(int(j.a), int(j.b) + 1):
			var s: Dictionary = net.stops[int(q.stops[n].stop)]
			if TransitNet.key([s.e, s.dir]) == k:
				hit.append(n - int(j.a))
		if hit.size() > 2 or hit.has(0) or hit.has(int(j.b) - int(j.a)) or hit.has(1):
			continue
		# Back on to the route as soon as it can be.
		for m in range(i + 1, mini(i + 4, legs.size())):
			var round_ := net.way(legs[i - 1], legs[m], shut)
			var far := 0.0
			for g: Array in round_:
				far += net.edge_length(g[0])
			if round_.is_empty() or not net.roomy(round_) or far > 2600.0 or round_.any(func(g: Array) -> bool: return TransitNet.key(g) != TransitNet.key(legs[i - 1]) and TransitNet.key(g) != TransitNet.key(legs[m]) and legs.slice(0, i).any(func(x: Array) -> bool: return TransitNet.key(x) == TransitNet.key(g))):
				continue
			# Stops on the blocks that are left out as well.
			var out := []
			for x in range(i, m):
				for n in range(int(j.a), int(j.b) + 1):
					var s: Dictionary = net.stops[int(q.stops[n].stop)]
					if TransitNet.key([s.e, s.dir]) == TransitNet.key(legs[x]) and n - int(j.a) not in out:
						out.append(n - int(j.a))
			if out.has(1) or out.has(0) or out.has(int(j.b) - int(j.a)) or out.size() > 3:
				continue
			j.shut = legs[i]
			j.skips = out
			j.round = round_
			var short := 0.0
			for g: Array in legs.slice(i - 1, m + 1):
				short += net.edge_length(g[0])
			j.longer = maxf(0.0, far - short) / 7.5
			j.legs = legs.slice(0, i - 1) + round_ + legs.slice(m + 1)
			return true
	return false


# ---------------------------------------------------------------- where it has got to

## "yard", "out", "run", "lay", "end" or "done".
func phase() -> String:
	if active.is_empty():
		return ""
	if active.kind in PRETRIP and not active.info.get("handed", false):
		return "yard"
	if active.kind == "inspect":
		return "done"
	if sheet == null or not sheet.finished():
		return "run" if active.info.get("began", false) else "out"
	if not active.info.get("swept", false):
		return "lay"
	return "done" if active.info.get("over", false) else "end"


## Whether the trip ends at the garage, or with somebody who takes over in the street.
func pulls_in() -> bool:
	return active.kind in HOMEWARD


func next_stop() -> Dictionary:
	return {} if sheet == null or sheet.finished() else net.stops[int(sheet.current().stop)]


func spot(j: Dictionary) -> Dictionary:
	if is_same(j, active) and sheet:
		match phase():
			"out", "run":
				var s := next_stop()
				return {"name": s.name, "at": s.p}
			"lay": return {"name": "the end of the trip", "at": bus.global_position}
			"end", "done":
				if not pulls_in():
					return {"name": sheet.list[-1].name, "at": net.stops[int(sheet.list[-1].stop)].p}
	return super(j)


func way_to(j: Dictionary) -> Vector3:
	return super(j) if phase() in ["out", "run"] or base() == null else base().at(base().d.size[0] / 2.0, 0.0, base().d.size[1] / 2.0)


func go_to(j: Dictionary) -> void:
	match phase():
		"out", "run":
			var i := sheet.next
			var s := next_stop()
			await game._travel(s.name, s.p, true, func() -> Array: return short_of(s, 60.0))
			bus.sys.parked = false
			bus.get_in(game.player)
			watch.lane = null
			path = []
			# Skipping the drive takes no time off the timetable, and none is lost by it.
			if i == 0:
				active.info.t = maxf(active.info.t, late_by() - 40.0)
				active.info.t = minf(active.info.t, late_by() - 25.0)
			elif i > 0:
				active.info.t = maxf(active.info.t, sheet.list[i].t - 20.0)
		_: await game.visit(base(), true)


## In the lane, some way before a stop; or drawn up at it, where the stop is close to the corner.
func short_of(s: Dictionary, back: float) -> Array:
	var id: int = net.lanes([s.e, s.dir])[-1]
	var here := net.along(id, s.p)
	if here[1] < back + 9.0:
		var h: Vector3 = s.h
		var by: Vector3 = s.p - h.cross(Vector3.UP) * (BusRig.W + 0.25) - h * (bus.half() - 0.97)
		by.y = game.main.world.ground(by, by.y, by.y + 2.0)
		return [by, h]
	var l: Traffic.Lane = game.main.traffic.lane(id)
	var q := Traffic.along(l.pts, l.cum, maxf(9.0, here[1] - back))
	var at: Vector3 = q[0]
	at.y = game.main.world.ground(at, at.y, at.y + 2.0)
	return [at, Vector3(q[1].x, 0, q[1].z).normalized()]


## The riders who wait, the barricades of a detour, and the bus with everybody aboard: see Works.
func scenery() -> Array:
	return super() + (_things + [riders]).filter(func(n: Variant) -> bool: return is_instance_valid(n) and n is Node3D)


## Nobody drives through a barricade.
func in_the_way() -> Array:
	return _things.filter(func(n: Variant) -> bool: return is_instance_valid(n) and n is StaticBody3D).map(func(n: Node3D) -> Array: return [n.global_position, 1.6, true])


func late_by() -> float:
	return 240.0 if active.kind == "late" else 0.0


## What the way round a closed street costs, seconds.
func longer() -> float:
	return float(active.get("longer", 0.0))


# ---------------------------------------------------------------- the scene

func _set_the_scene() -> void:
	active.info = {"t": 0.0, "seen": {}, "card": {}, "hits": 0}
	path = []
	_was = -1
	_off = 0.0
	var want: String = active.get("bus", "forty" if _rng.randf() < 0.6 else "thirty")
	var home_ := base() != null and base().gap(bus.global_position) < 20.0
	if want != size or home_:
		if game.player.truck == bus:
			bus.speed = 0.0
			bus.sys.parked = true
			bus.get_out()
		drive_(want, berth() if home_ else [])
	bus.sys.parked = true
	bus.sys.mend()
	if active.kind in PRETRIP:
		var all := BusSystems.DEFECTS.keys()
		var n: int = WRONG[Forms.of(active, FORMS)] if active.kind == "inspect" else (1 if _rng.randf() < 0.75 else 0)
		for i in n:
			var k: String = all.pop_at(_rng.randi() % all.size())
			bus.sys.defects[k] = true
		active.info.had = bus.sys.defects.keys()
	if active.kind == "inspect":
		return
	var r := net.route(active.route)
	sheet = RunSheet.of(net, r, active.dir, active.a, active.b)
	sheet.to = active.to
	_called = -1
	active.limit = ceili((sheet.list[-1].t + late_by() + longer()) / 60.0) + (17 if active.kind in PRETRIP else 13) + (8 if active.kind == "breakdown" else 0)
	if active.has("shut"):
		_shut_street()
	riders = BusRiders.new()
	riders.bus = bus
	riders.net = net
	riders.sheet = sheet
	riders.raining = game.peds.raining
	riders.plan_trip(active.seed, 0.8 if active.kind == "short" else 1.0, helper.lesson != "" or active.has("sure"), _school(), active.has("mix"))
	game.main.add_child(riders)
	riders.boarded.connect(func(r: Passenger) -> void:
		carried += 1
		# The timetable knows nothing of a class or a bicycle: what those take is not the driver's doing.
		sheet.excused += {"school": 3.0, "bike": 15.0, "stroller": 6.0}.get(r.brings, 0.0)
		active.info.rode = int(active.info.get("rode", 0)) + 1)
	riders.spoke.connect(func(text: String) -> void: panel.say(text))
	riders.caught.connect(func(_r: Passenger) -> void:
		active.info.held = true
		panel.say("Oh, thank you so much for waiting!"))
	riders.alighted.connect(_goodbye)
	riders.full.connect(func() -> void:
		if not active.info.has("full"):
			active.info.full = true
			GameState.toast.emit("The bus is full. Whoever doesn't fit takes the next one, and that doesn't count against you.", "info"))
	riders.unhelped.connect(func(need: String) -> void: blame(8 if need == "ramp" else 4, "Left somebody without the ramp" if need == "ramp" else "Did not lower the step for somebody who asked"))
	bus.rig.sign_(active.route, active.to)
	if active.kind == "breakdown":
		active.info.fault = [_rng.randi_range(1, 3), ["door", "air", "hot"][_rng.randi() % 3]]
	if active.kind not in PRETRIP:
		_send_out()
	if active.kind == "full" or active.has("dark") or (active.kind == "run" and _rng.randf() < 0.3):
		_go_dark()


## On a school day, a class rides to school in the morning and home in the afternoon: [from, to] in stops of this trip,
## or nothing. It stays the same when the trip is taken up again.
func _school() -> Array:
	if active.has("school"):
		return active.school
	active.school = []
	var hour := fposmod(game.signals.clock, 86400.0) / 3600.0
	var there := hour >= 6.75 and hour < 8.5
	if active.has("sure") or helper.lesson != "" or sheet.list.size() < 4 or weekday() in ["Saturday", "Sunday"] or not (there or hour >= 14.0 and hour < 16.0):
		return []
	var best := -1
	var near := 450.0
	for p: Premises.Place in game.main.premises.places:
		if p.id in SCHOOLS:
			for i in range(1, sheet.list.size() - 1):
				var d := p.gap(net.stops[sheet.list[i].stop].p)
				if d < near and not sheet.list[i].skip:
					near = d
					best = i
	if there and best >= 2:
		active.school = [best - 2 if best > 2 else 1, best]
	elif not there and best >= 1:
		active.school = [best, mini(best + 3, sheet.list.size() - 1)]
	return active.school


## The trip's clock starts: time to get to the first stop, and a little to spare.
func _send_out() -> void:
	_replan()
	var far := 0.0
	for g: Array in path:
		far += net.edge_length(g[0])
		if TransitNet.key(g) == TransitNet.key(active.legs[0]):
			break
	active.info.t = late_by() - far / 7.5 - 60.0
	active.info.lead = -active.info.t
	sheet.excused = late_by() + longer()
	sheet.leave = game.signals.clock - active.info.t


func _go_dark() -> void:
	var list := net.signals_on(active.legs)
	if list.size() < 3:
		return
	var q: Array = list[_rng.randi_range(1, list.size() - 1)]
	var s: SignalSite = game.signals.by_node.get(q[1])
	if s and s.cab.breaker.main:
		s.cab.breaker.main = false
		active.info.dark = s


## Barricades and signs across the block that is closed, and everybody else kept out of it too.
func _shut_street() -> void:
	for i: int in active.skips:
		sheet.skip(i, i)
	var ids := net.lanes(active.shut)
	for id: int in ids:
		game.main.traffic.closed[id] = 16.0
	var l: Traffic.Lane = game.main.traffic.lane(ids[-1])
	var q := Traffic.along(l.pts, l.cum, 15.0)
	var h := Vector3(q[1].x, 0, q[1].z).normalized()
	var r := h.cross(Vector3.UP)
	for i in ids.size():
		var at: Vector3 = q[0] - r * 3.4 * i
		at.y = game.main.world.ground(at, at.y, at.y + 2.0)
		var b := barricade("ROAD CLOSED" if i == 0 else "")
		game.main.add_child(b)
		b.global_transform = Transform3D(Basis.looking_at(h, Vector3.UP), at)
		_things.append(b)
	_sign_the_detour()
	for i: int in active.skips:
		var s: Dictionary = net.stops[int(sheet.list[i].stop)]
		if s.has("sign"):
			_post(StopArt.covered, s.sign + Vector3.UP * StopArt.UP, s.h)


## DETOUR signs with an arrow before every turn of the way round, and one where it ends.
func _sign_the_detour() -> void:
	for q: Array in detour_signs(net, active.round):
		var l: Traffic.Lane = game.main.traffic.lane(net.lanes(q[0])[-1])
		var at := Traffic.along(l.pts, l.cum, clampf(l.length - 32.0, l.length * 0.4, l.length) if q[1] != "" else minf(30.0, l.length * 0.5))
		var h := Vector3(at[1].x, 0, at[1].z).normalized()
		var p: Vector3 = at[0] + h.cross(Vector3.UP) * 2.35
		p.y = game.main.world.ground(p, p.y, p.y + 2.0)
		_post(StopArt.detour.bind(q[1]), p, h)


## Where the way round needs a sign: [leg, "L" or "R" for the turn at its end], and [leg, ""] where it is over.
static func detour_signs(n: TransitNet, round_: Array) -> Array:
	var out := []
	for i in round_.size() - 1:
		var mv := n.turn(round_[i], round_[i + 1])
		if mv in ["L", "R"]:
			out.append([round_[i], mv])
	if not round_.is_empty():
		out.append([round_[-1], ""])
	return out


func _post(art: Callable, at: Vector3, h: Vector3) -> void:
	var n := Node3D.new()
	art.call(n)
	game.main.add_child(n)
	n.global_transform = Transform3D(Basis.looking_at(h, Vector3.UP), at)
	_things.append(n)


## A Type 3 barricade across one lane, its boards striped and lit.
static func barricade(text: String) -> StaticBody3D:
	var root := StaticBody3D.new()
	root.collision_layer = 2
	root.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.5, 1.6, 0.5)
	cs.shape = box
	cs.position.y = 0.8
	root.add_child(cs)
	var s := Solid.new()
	for x: float in [-1.05, 1.05]:
		s.box(Vector3(x, 0.03, 0), Vector3(0.03, 0.03, 0.75), "steel", 0.005)
		s.box(Vector3(x, 0.78, 0), Vector3(0.025, 0.75, 0.025), "steel", 0.005)
	for y: float in [0.55, 1.0, 1.45]:
		for i in 8:
			s.box(Vector3(-1.05 + i * 0.3, y, 0.04), Vector3(0.15, 0.10, 0.012), "#e8762c:0.5" if i % 2 == 0 else "white", 0.002)
	s.node(root, 0.2)
	if text != "":
		var sign_ := Node3D.new()
		sign_.position = Vector3(0, 1.95, 0.05)
		root.add_child(sign_)
		sign_.add_child(SignBoard.sign_("R11-2"))
	return root


# ---------------------------------------------------------------- a job half done

func built() -> bool:
	return true


func pack_job() -> Dictionary:
	var d := {"job": Unfinished.slim(active), "city": {}}
	d.sys = Unfinished.props(bus.sys, ["air", "heat", "bell", "hazards", "faults", "defects"])
	if sheet:
		d.sheet = sheet.kept()
		d.leave = sheet.leave - game.signals.clock
		d.riders = riders.kept()
	return d


## The bus stands with its doors shut and the parking brake on. Those who were on it sit where they sat.
func unpack_job(d: Dictionary) -> bool:
	super(d)
	Unfinished.set_props(bus.sys, d.sys)
	if sheet:
		sheet.keep(d.sheet)
		sheet.leave = game.signals.clock + float(d.leave)
		riders.keep(d.riders)
	path = []
	return true


func _clear_the_scene() -> void:
	if sheet and phase() == "done":
		trips += 1
	if active.has("shut"):
		for id: int in net.lanes(active.shut):
			game.main.traffic.closed.erase(id)
	for n in _things:
		if is_instance_valid(n):
			n.queue_free()
	_things.clear()
	if active.info.has("dark"):
		active.info.dark.cab.breaker.main = true
	if riders and is_instance_valid(riders):
		riders.clear()
		riders.queue_free()
	riders = null
	sheet = null
	path = []
	bus.sys.mend()
	bus.rig.sign_("", "NOT IN SERVICE")
	bus.show_text("")


# ---------------------------------------------------------------- the walk-around

func _inspected(point: String) -> void:
	if phase() == "lay" and point == "seat":
		if not riders.aboard().is_empty():
			GameState.toast.emit("People are still getting off.", "warn")
			return
		active.info.swept = true
		GameState.toast.emit(["Nobody asleep in the back. Nothing left behind.", "An umbrella under a seat. It goes to lost and found.", "All clear. One newspaper."][_rng.randi() % 3], "good")
		return
	var q := bus.sys.look(point)
	var bad: bool = q[1] != ""
	if not active.is_empty():
		active.info.seen[point] = true
		if bad:
			active.info.found = active.info.get("found", [])
			if q[1] not in active.info.found:
				active.info.found.append(q[1])
	GameState.toast.emit(q[0], "warn" if bad else "info")


## Every point looked at.
func walked() -> bool:
	return active.info.seen.size() >= BusSystems.POINTS.size()


## Gives the defect card to the shop. They fix what is on it, and what was missed when they look for themselves.
func hand_in() -> void:
	if active.is_empty() or active.kind not in PRETRIP or active.info.get("handed", false):
		return
	if not walked():
		GameState.toast.emit("You haven't looked at everything yet.", "warn")
		return
	var had: Array = active.info.had
	var card: Dictionary = active.info.card
	var missed := had.filter(func(k: String) -> bool: return not card.has(k))
	var wrong := card.keys().filter(func(k: String) -> bool: return k not in had)
	active.info.handed = true
	active.info.missed = missed.size()
	active.info.wrong = wrong.size()
	bus.sys.mend()
	if not had.is_empty():
		game.pass_time(6.0)
	if not missed.is_empty():
		GameState.toast.emit("The shop found something you didn't write up: %s. It's fixed now." % str(BusSystems.DEFECTS[missed[0]][2]).to_lower(), "warn")
	elif not had.is_empty():
		GameState.toast.emit("Good catch. The shop has fixed it.", "good")
	else:
		GameState.toast.emit("A clean card. The bus is yours." if active.kind != "inspect" else "A clean card. The bus is ready to go out.", "good")
	if active.kind != "inspect":
		_send_out()


# ---------------------------------------------------------------- under way

func _work(delta: float) -> void:
	if bus == null or not is_instance_valid(bus):
		return
	bus.rain = 0.0 if not game.peds.raining else (1.0 if game.main.sky.weather == SkyDome.STORM else 0.6)
	if active.is_empty():
		return
	if bus.driver:
		watch.tick(delta)
		lookout.tick(delta)
	if sheet == null:
		return
	var p := phase()
	if p in ["out", "run"]:
		active.info.t += delta
		_stops()
		_faults(delta)
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.25
		if riders:
			riders.raining = game.peds.raining
		_follow(0.25)
		_call_out()
		wait_in_line(0.25)
		_ask()
		_show()
	if p == "end":
		var there: bool = base() and base().gap(bus.global_position) < 2.0 if pulls_in() else true
		if there and bus.driver == null and bus.sys.parked and absf(bus.speed) < 0.1:
			active.info.over = true
			GameState.toast.emit("The bus is home. File your report." if pulls_in() else "Your relief takes it from here. File your report.", "good")


## What happens at the stop ahead: pulled in, served, left, or driven past.
func _stops() -> void:
	var i := sheet.next
	if sheet.finished():
		return
	var s := next_stop()
	var b := bus.beside(s)
	var t: float = active.info.t
	var last := i == sheet.list.size() - 1
	if not sheet.here():
		if riders.at_stop(i) and bus.speed == 0.0 and (bus.sys.front > 0.9 or bus.sys.rear > 0.9):
			sheet.arrive(t, maxf(0.0, b.x))
			active.info.began = true
			if i > 0 and sheet.list[i].gap > RunSheet.CLOSE:
				GameState.toast.emit("That's a long step to the curb.", "warn")
		elif bus.speed == 0.0 and (bus.sys.front > 0.9 or bus.sys.rear > 0.9):
			_say_where(b)
		elif b.y > 16.0 and b.y < 90.0 and absf(b.x) < 16.0 and i > 0 and not last:
			var left := riders.waiting(i).size()
			var bell: int = riders.leave_stop(i)[1]
			sheet.passed(t, left, bell)
			if left + bell > 0:
				panel.say("Hey! That was my stop!" if bell else "Hey! Wait!")
				standing = clampf(standing - 1.0, 0.0, 100.0)
	elif last:
		if riders.settled(i) and bus.sys.parked:
			riders.leave_stop(i)
			sheet.depart(t)
	elif bus.speed > 1.0 and b.y > 1.5 + maxf(0.0, _was_past()):
		if not watch.signaled(-1):
			blame(3, "Pulled out from a stop without signaling")
		var q := riders.leave_stop(i)
		sheet.list[i].missed = q[0]
		sheet.list[i].carried = q[1]
		sheet.depart(t)


## The doors are open near a stop, but nobody can use them from there: the driver hears why.
func _say_where(b: Vector2) -> void:
	var say := where(b)
	if say != "" and say != _hint:
		GameState.toast.emit(say, "warn")
	_hint = say


## What is wrong with the way the bus stands at a stop: x from the curb, y past the sign, see CityBus.beside.
static func where(b: Vector2) -> String:
	if absf(b.x) > 9.0 or b.y < -45.0 or b.y > 16.0:
		return ""
	if b.y >= 5.0:
		return "You're past the sign, and nobody can reach the door. Close up and back up a little."
	if b.y <= -17.0:
		return "The stop is a little farther on. Close up and pull forward to the sign."
	if b.x >= 1.8:
		return "You're too far from the curb for them to get on. Close up and pull in closer."
	if b.x <= -0.7:
		return "The bus is up on the curb. Close up and straighten out by the sign."
	return ""


## How far past the sign it stood while it served the stop.
func _was_past() -> float:
	if bus.speed == 0.0:
		return 0.0
	return clampf(bus.beside(next_stop()).y - 1.5, 0.0, 5.0) if riders.at_stop(sheet.next) else 0.0


## Which way to go from here, worked out again when the bus has left it.
func _follow(delta: float) -> void:
	if watch.lane == null or sheet.finished() and not pulls_in():
		return
	var e := watch.lane.edge
	var d := int(net.net.lanes[watch.lane.id].dir)
	if active.has("shut") and TransitNet.key(active.shut) == e * 2 + d and watch.s > 20.0:
		blame(12, "Drove into the closed street")
	for i in path.size():
		if TransitNet.key(path[i]) == e * 2 + d:
			path = path.slice(i)
			_off = 0.0
			return
	_off += delta
	if _off > 3.0 or path.is_empty():
		_off = 0.0
		_replan()


## The legs from the bus to the next stop, and along the trip from there.
func _replan() -> void:
	var from := []
	if watch.lane:
		from = [watch.lane.edge, int(net.net.lanes[watch.lane.id].dir)]
	else:
		from = net.leg_at(bus.global_position, -bus.global_basis.z, 60.0)
	if from.is_empty():
		return
	var goal := []
	if sheet and not sheet.finished():
		var s := next_stop()
		goal = [s.e, s.dir]
	elif base():
		goal = net.leg_at(base().gate(), Vector3.ZERO, 60.0)
	if goal.is_empty():
		return
	var shut := {TransitNet.key(active.shut): true} if active.has("shut") else {}
	var a := net.way(from, goal, shut)
	# Out of the garage it can turn either way.
	if watch.lane == null:
		var b := net.way([from[0], 1 - int(from[1])], goal, shut)
		if not b.is_empty() and (a.is_empty() or _cost(b) < _cost(a)):
			a = b
	if a.is_empty():
		return
	path = a
	for i in active.legs.size():
		if TransitNet.key(active.legs[i]) == TransitNet.key(goal):
			path = a + active.legs.slice(i + 1)
			break


func _cost(way: Array) -> float:
	var out := 0.0
	for g: Array in way:
		out += net.edge_length(g[0])
	return out


## The next turn on the way: [words, street, metres to it], or nothing when it is straight on to the stop.
func next_turn() -> Array:
	var far: float = watch.left if watch.lane else 0.0
	var s := next_stop()
	for i in path.size() - 1:
		if not s.is_empty() and TransitNet.key(path[i]) == TransitNet.key([s.e, s.dir]) and bus.beside(s).y < 0.0:
			return []
		var mv := net.turn(path[i], path[i + 1])
		if mv in ["L", "R"]:
			return ["Left" if mv == "L" else "Right", str(net.net.edges[int(path[i + 1][0])].name), far]
		far += net.edge_length(path[i + 1][0])
	return []


## Metres from the nose to railroad tracks on the way at which the bus has yet to stop, or INF. Tracks may lie close behind a
## junction, where they come into view late.
func tracks() -> float:
	if bus == null or path.is_empty():
		return INF
	var nose := bus.to_global(Vector3(0, 0, bus.rig.nose()))
	for i in mini(path.size(), 3):
		var e := int(path[i][0])
		if not game.main.traffic.rails.has(e) or i == 0 and watch.halted_rail:
			continue
		var to: Vector3 = game.main.traffic.rails[e].at - nose
		# Straight on: they are measured in the middle of the street, and the bus drives beside that.
		var far := to.dot(-bus.global_basis.z)
		if far > 0.0 and to.length() < TRACKS:
			return far
	return INF


## How far along the trip the bus is, metres.
func progress() -> float:
	if sheet == null or sheet.finished():
		return 0.0
	var i := sheet.next
	var d: float = sheet.list[i].d
	var to := to_stop()
	return maxf(d - to, sheet.list[i - 1].d if i > 0 else -to)


## Metres to the next stop, by the way the bus goes there: round a corner or a closed street it is farther than it looks.
func to_stop() -> float:
	var s := next_stop()
	var straight := Vector2(s.p.x - bus.global_position.x, s.p.z - bus.global_position.z).length()
	if watch.lane == null:
		return straight
	var far := watch.left
	var goal := TransitNet.key([s.e, s.dir])
	for k in path.size():
		if TransitNet.key(path[k]) == goal:
			if k == 0:
				return straight
			return maxf(straight, far + (float(s.s) if s.dir == 0 else net.edge_length(s.e) - float(s.s)))
		if k > 0:
			far += net.edge_length(path[k][0])
	return straight


func behind() -> float:
	if sheet == null or sheet.finished():
		return 0.0
	return sheet.late(active.info.t, progress()) if phase() == "run" else maxf(0.0, active.info.t)


## A late bus asks the signal ahead for a little help, once its doors are shut and it is on its way.
func _ask() -> void:
	active.info.asking = false
	if phase() != "run" or behind() < RunSheet.PRIORITY or bus.driver == null or not bus.sys.shut() or bus.sys.parked:
		return
	var l := watch.lane
	if l == null or l.site == null or l.ap.is_empty() or watch.left > 170.0 or watch.left < 0.0:
		return
	l.site.tsp_seen[int(l.ap.phase)] = 1.5
	active.info.asking = true
	deed("priority")


## Now and then somebody who gets off by the front says so.
func _goodbye(r: Passenger) -> void:
	if r.who % 3 == 0 and riders.asking == null and bus.to_local(r.global_position).z < bus.rig.front_door().z + 1.5:
		panel.say(["Thanks, driver!", "Have a good one!", "Thank you. Drive safe!"][r.who / 3 % 3])


## Whether the bus may go by the next stop: nobody waits there, nobody has rung, and it is no timepoint.
func may_pass() -> bool:
	if sheet == null or sheet.finished() or sheet.here() or sheet.next == 0 or sheet.next == sheet.list.size() - 1 or sheet.current().timepoint:
		return false
	return riders.waiting(sheet.next).is_empty() and riders.rung(sheet.next).is_empty()


## A driver can't help a jam: past the first while, standing behind others counts neither as late nor as slow work.
func wait_in_line(delta: float) -> void:
	if phase() != "run" or sheet.here() or bus.driver == null or bus.speed > 1.0 or bus.sys.parked or not bus.sys.shut():
		_stood = 0.0
		return
	if bus.speed > 0.3 or not (lookout.behind_somebody(14.0) or watch.left < 14.0 and watch.light() == "R"):
		return
	_stood += delta
	if _stood <= JAM:
		return
	sheet.excused += delta
	var had := float(active.info.get("jam", 0.0))
	active.info.jam = had + delta
	if had == 0.0:
		GameState.toast.emit("You're stuck in traffic. Dispatch can see it, and the wait doesn't count against you.", "info")
	if int(active.info.jam / 60.0) > int(had / 60.0):
		active.limit += 1


## The next stop is called out once the bus is on its way to it, when somebody is aboard to hear it.
func _call_out() -> void:
	if phase() != "run" or sheet.here() or _called == sheet.next or bus.speed < 4.0 or riders.asking or riders.aboard().is_empty():
		return
	_called = sheet.next
	panel.tell(voice.call_out(str(sheet.current().name), sheet.next == sheet.list.size() - 1))


## What the driver's display shows.
func _show() -> void:
	var out := PackedStringArray()
	var bad := false
	if not bus.sys.warnings().is_empty():
		out.append(bus.sys.warnings()[0])
		bad = true
	var p := phase()
	if p in ["out", "run"]:
		var s := sheet.current()
		var late := behind()
		out.append("%s  %s" % [sheet.number, Hud.clock(sheet.leave + active.info.t)])
		out.append("Next: " + str(s.name).replace(" at ", "\nat "))
		out.append("Due %s%s" % [Hud.clock(sheet.leave + float(s.t)), " TP" if s.timepoint else ""])
		var hold := sheet.hold(active.info.t)
		if sheet.here() and hold > 0.0 and sheet.next < sheet.list.size() - 1:
			out.append("WAIT %d:%02d" % [int(hold) / 60, int(hold) % 60])
		else:
			out.append(RunSheet.words(late).to_upper() + ("  PRIORITY" if active.info.get("asking", false) else ""))
		var q := next_turn()
		if tracks() < INF:
			out.append("STOP AT TRACKS")
		elif not q.is_empty() and q[2] < 500.0:
			out.append("%s: %s" % [q[0], q[1]])
		if bus.sys.bell:
			out.append("STOP REQUESTED")
		bus.rig.sign_(sheet.number, sheet.to, str(s.name))
	elif p in ["lay", "end"]:
		out.append("NOT IN SERVICE")
		bus.rig.sign_("", "NOT IN SERVICE")
	bus.show_text("\n".join(out), bad)


func _jolted(what: String, how: float) -> void:
	if riders == null or active.is_empty() or phase() != "run":
		return
	# A hit is marked as one, and not as a hard stop too.
	if what != "hit" and lookout.forced() and what == "brake":
		_not_mine()
		return
	if riders.standing() > 0 and what != "hit":
		blame(6, {"brake": "Braked hard with people standing", "corner": "Took a corner too fast with people standing"}.get(what, "A rough ride"))
	if not riders.aboard().is_empty():
		active.info.hits += 1
		if how > 1.0 and int(active.info.hits) % 2 == 1:
			panel.say(["Whoa! Easy!", "Careful up there!"][_rng.randi() % 2])


## A hard stop that saved somebody costs nothing, and the driver is told so.
func _not_mine() -> void:
	active.info.saves = int(active.info.get("saves", 0)) + 1
	if int(active.info.saves) == 1:
		GameState.toast.emit({"cut": "That driver cut you off. The hard stop isn't on you.", "ahead": "The one ahead slammed on the brakes. The hard stop isn't on you.", "walk": "They stepped right out in front of you. The hard stop isn't on you."}.get(lookout.why, ""), "info")
	if not riders.aboard().is_empty():
		panel.say(["Good stop! Where did they come from?", "Wow. Nice save, driver."][_rng.randi() % 2])


# ---------------------------------------------------------------- when it breaks

func _faults(_delta: float) -> void:
	if active.info.has("fault") and phase() == "run" and sheet.next > int(active.info.fault[0]):
		var k: String = active.info.fault[1]
		# A door shows it when it is next worked.
		bus.sys.faults[k] = true
		active.info.broke = k
		active.info.erase("fault")
	if bus.sys.heat > 114.0 and bus.speed > 1.0:
		blame(10, "Kept driving with a hot engine")


## What is wrong with the bus and shows, or "".
func trouble() -> String:
	for k: String in bus.sys.faults:
		if k == "air" and bus.sys.air < BusSystems.LOW_AIR or k == "hot" and bus.sys.heat > 104.0 or k == "door" and bus.sys.front > 0.02 and not bus.sys.front_want and bus.sys.front < 0.2:
			return k
	return ""


## Whether the bus stands or goes along a street, and not in a junction or just before one.
func clear_of_corner() -> bool:
	return watch.lane != null and watch.s > bus.half() * 2.0 + 4.0 and watch.left > 12.0


func call_garage() -> void:
	var k := trouble()
	if k == "":
		GameState.toast.emit("Garage: \"Nothing on our side. %s\"" % ("Carry on, you're doing fine." if not active.is_empty() else "Come by the desk for a trip."), "info")
		return
	if absf(bus.speed) > 0.1 or not bus.sys.parked:
		GameState.toast.emit("Garage: \"Stop somewhere safe and set the parking brake, then call me back.\"", "warn")
		return
	if not bus.sys.hazards:
		GameState.toast.emit("Garage: \"Put your hazards on first, so people see you.\"", "warn")
		return
	bus.sys.mend([k])
	bus.sys.air = BusSystems.FULL
	active.info.fixed = k
	active.info.t += LONG_FAULT
	sheet.excused += LONG_FAULT
	game.pass_time(LONG_FAULT / 60.0)
	deed("called")
	GameState.toast.emit("The mechanic came out and fixed %s. You're 8 minutes behind, and dispatch knows why." % TROUBLE[k][1], "good")


# ---------------------------------------------------------------- for the menus

func checks() -> Array:
	var i: Dictionary = active.info
	var out := []
	if active.kind in PRETRIP:
		out.append(["Walk around the bus: %d of %d looked at" % [i.seen.size(), BusSystems.POINTS.size()], walked()])
		out.append(["Give the defect card to the shop", i.get("handed", false)])
	if sheet:
		out.append(["Drive the trip: %d of %d stops" % [mini(sheet.next, sheet.list.size()), sheet.list.size()], sheet.finished()])
		if i.has("broke"):
			out.append(["Get help for %s" % TROUBLE[i.broke][1], i.has("fixed")])
		out.append(["Walk through the bus at the end", i.get("swept", false)])
		out.append(["Park the bus at the garage and get out" if pulls_in() else "Park, and hand the bus over", i.get("over", false)])
	return out


func _craft(notes: Array) -> int:
	var i: Dictionary = active.info
	var d := {"missed": i.get("missed", 0), "wrong": i.get("wrong", 0)}
	if sheet == null:
		var out := 40 - int(d.missed) * 12 - int(d.wrong) * 4
		if int(d.missed) > 0:
			notes.append([-int(d.missed) * 12, "Missed %d %s on the walk-around" % [d.missed, "defect" if int(d.missed) == 1 else "defects"]])
		if int(d.wrong) > 0:
			notes.append([-int(d.wrong) * 4, "Wrote up something that was fine"])
		return out
	var n := sheet.mark(notes, d)
	var more := mini(8, maxi(0, int(i.hits) - 1) * 2)
	if more > 0:
		notes.append([-more, "A rough ride: %d hard stops or corners" % i.hits])
	elif int(i.hits) == 0:
		notes.append([0, "A smooth ride"])
	var saves := int(i.get("saves", 0))
	if saves > 0:
		notes.append([0, "Stopped hard for somebody else's mistake %s. That doesn't count against you" % ("once" if saves == 1 else "%d times" % saves)])
	if i.get("held", false):
		notes.append([2, "Waited for somebody who was running for the bus"])
		n += 2
	var rode := int(i.get("rode", 0))
	if rode > 0:
		notes.append([0, "Carried %d %s" % [rode, "rider" if rode == 1 else "riders"]])
	if i.get("rude", false):
		notes.append([-2, "Gave a rider the wrong answer"])
		n -= 2
	return n - more


func answer_rider(n: int) -> void:
	if riders and riders.asking and not riders.answer(n):
		active.info.rude = true


func marks() -> Array:
	var out := []
	if sheet == null:
		return out
	for i in range(sheet.next, sheet.list.size()):
		if not sheet.list[i].skip:
			out.append([net.stops[int(sheet.list[i].stop)].p, sheet.list[i].name if i == sheet.next else "", sheet.color])
	if active.has("shut"):
		var pts: Array = net.net.edges[int(active.shut[0])].pts
		var k: int = pts.size() / 4 * 2
		out.append([Vector3(pts[k], 0, pts[k + 1]), "Closed", UI.RED])
	return out


func card_line(_j: Dictionary) -> String:
	if sheet == null or phase() not in ["out", "run"]:
		return ""
	var q := next_turn()
	return ("%s on %s. " % [q[0], q[1]] if not q.is_empty() and q[2] < 500.0 else "") + ("Due %s." % Hud.clock(sheet.leave + float(sheet.current().t)) if phase() == "out" else RunSheet.words(behind()).capitalize().replace(" Min ", " min ").replace(" Late", " late").replace(" Early", " early").replace(" Time", " time") + ".")


const GUIDE := [
	["Stuck?", "Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone.\nThe Run page of the tablet ({tablet}) has your stops and times, and Defects is the card for the shop. {map} shows the route.\nIf the bus won't go on, stop somewhere safe, set the parking brake with {bus_park}, turn on the hazards with {bus_hazards} and call the garage with {bus_call}. It's also under Calls on your phone ({phone}).\nIf you can't get out of a spot, press Esc and choose \"Put me back by the bus\"."],
	["The walk-around", "Before a bus goes out, its driver walks around it: windshield, lights, tires, ramp, doors, mirrors. The extinguisher and the seats are checked from inside. Look at each one, then write what's wrong on the defect card and give it to the shop. A clean card is fine when nothing is wrong. A guess isn't."],
	["At the wheel", "The bus pivots on its back axle. Go farther into the junction than you would in a car, then turn, and watch the back wheels in the mirror. Ease onto the brake: people are standing. The brakes hold while a door is open, the ramp is out or the front is down, so nobody can drive off like that."],
	["Serving a stop", "Signal right, roll in along the curb and stop with the front door by the sign, no more than a hand's width from the curb. Open the front door for people getting on and the back for people getting off. Once everybody's settled, close up, signal left, look in the mirror and go."],
	["The ramp and the step", "Somebody in a wheelchair needs the ramp: open the front door and fold it out. Somebody who has trouble with the step will ask you to lower the front. If you can see they need it, do it before they have to ask."],
	["Bikes, strollers and a full bus", "Somebody with a bicycle puts it on the rack on the front of the bus, and takes it off again at their stop. The brakes hold until they're clear. A stroller rolls in more easily with the front lowered. If there's no room left, close up and go: whoever is still waiting takes the next bus, and it isn't on you."],
	["The timetable", "Some stops are timepoints. Never leave one early: somebody who shows up on time should find the bus there. A minute or two behind is normal. If you're more than a minute late, the bus asks the signals for a longer or an earlier green. They help a little, but they don't clear the way like they do for a fire engine."],
	["Railroad tracks and dark signals", "A bus stops at every railroad crossing, before the line, even with nothing coming. Look, listen, then go. A dark signal is a stop sign for everybody: stop, take your turn, go when it's clear."],
	["A closed street", "When a street on your route is closed, the Run page has the detour, turn by turn. Stops marked \"not served\" are left out for the day. Get back on your route as soon as the detour lets you."],
	["When it breaks down", "Three things take a bus out of service right away: a door that won't shut, low air, and a hot engine. Stop somewhere safe, set the parking brake, turn on the hazards and call the garage. Nobody blames you for the delay."],
	["The end of the trip", "Set the parking brake and walk through the bus before you leave it. People fall asleep. Then take it back to the garage, or leave it to the driver who relieves you."],
]
