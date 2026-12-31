class_name MedicTrade
extends StreetCrew
## The ambulance crew: a call, the drive, the patient, the hospital. Nothing here is a script of what will happen: the
## Patient goes on by itself, the player looks, asks, measures and gives what they think is right, and the marks come
## from what was done and when. MedicKit has the calls and the standing orders, Ambulance the vehicle.
##
## A call goes through stages, in active.info.stage: scene, aboard, there (at the hospital), given, or released.

const BLIND := 1.9                  # metres from the patient at which it is too late to look at the scene
const NEAR := 4.5                   # metres from the patient at which what is carried is put down
const HANDS := 2.6
const RESPONSE := {1: 9.0, 2: 14.0, 3: 20.0}      # minutes to get there, by how urgent it is
const ON_SCENE := {1: 16.0, 2: 24.0, 3: 30.0}     # and to be on the way again

var patient: Patient
var body: PatientBody
var partner: PatientBody.Partner
var bystander: PatientBody.Partner
var nurse: PatientBody.Partner
var ambulance: AmbulanceRig
var ems := EmsRuns.new()
var calls := MedicCalls.new()          # those that go to another player who is a medic, and theirs to this one
var cot: Node3D
var cot_use: Usable
var helping := false                 # the partner does compressions
var pushing := false                 # and so does the player
var short_: Array = []               # what the rig check would find missing
var _cot_mesh: MeshInstance3D
var _cot_back: MeshInstance3D
var _lockers := {}
var _cupboards := {}
var _cart: Usable                    # supplies, where the ambulance stands at its station
var _dwell := 0.0
var _dwell_on := ""
var _face := Vector3.FORWARD


func _init() -> void:
	id = "medic"
	title = "Paramedic"
	icon = "medic"
	group = "Emergency services"
	company = "City Ambulance"
	blurb = "Lights, siren and a steady hand: from the call to the hospital door."
	pitch = "You ride the city's ambulance out of {station}. Find out what's wrong, measure it, treat it by the standing orders, and take people to %s. It's a game, not medical training." % hospital()
	channel = "Fire"
	home = Maps.home_of(Maps.yours("Medic"))
	levels = ["Trainee", "EMT", "Paramedic", "Senior paramedic", "Field supervisor"]
	steps = [0, 4, 10, 20, 34]
	parts = MedicKit.PARTS
	tools = ["Hands", "Bag", "Monitor"]
	vehicle = "ambulance"
	opinion = "What the city thinks of its ambulance"
	grant = "From the city for next week"
	idle_reading = "--"
	remembers = "people remember who came"
	guide = MedicKit.guide()
	pages = MedicPages.new()
	helper = MedicCoach.new()


func _wire() -> void:
	calls.trade = self
	pitch = pitch.format({"station": base().d.name if base() else "the fire station"})
	ems.trade = self
	ems.game = game
	add_child(ems)
	ems.setup(game.main.traffic, game.signals)
	game.crashes.kept = func(e: Dictionary) -> bool: return mine() and is_same(active.get("real"), e) and active.info.stage == "scene"
	game.watch.sent.connect(func(p: Premises.Place) -> void:
		if not mine() and not GameState.automated and p.ready and p.fire.needs_help():
			ems.ask(p.gate(), 25.0))
	GameState.deed.connect(func(what: String, _site: Variant, _info: Variant) -> void:
		if mine() and what == "bump":
			blame(8, "Hit something with the ambulance")
		elif mine() and what == "slide" and active.get("info", {}).get("stage", "") == "aboard":
			blame(4, "Threw the patient around with the handbrake")
		elif mine() and what == "rough" and active.get("info", {}).get("stage", "") == "aboard":
			blame(2, "Shook the patient on rough ground"))


func kinds() -> Dictionary:
	return MedicKit.KINDS


## The rig check starts the day by itself, and some trouble comes only with its weather or its hour.
func planned() -> Array:
	var h := game.signals.clock / 3600.0
	var wet: bool = game.main.sky.weather >= SkyDome.RAIN
	var out := ["rig"]
	if h < 11.0 or h > 19.0 or wet or game.winter.on:
		out.append("heat")
	if h > 9.0 and h < 19.0 and not wet and not game.winter.on or not Maps.offers("snow"):
		out.append("cold")
	if h < 7.0 or h > 17.0:
		out.append("worker")
	return out


func alike(kind: String) -> Array:
	for g: Array in MedicKit.ALIKE:
		if g[0] == kind:
			return g
	for g: Array in MedicKit.ALIKE:
		if kind in g:
			return g
	return []


func urgent() -> Array:
	return ["chest", "asthma"] + (["stroke", "arrest"] if level() >= 2 else [])


func tabs() -> Array:
	return ["Jobs", "Patient", "Map", "Guide"] if practice else ["Jobs", "Patient", "Map", "Parts", "Office", "Guide"]


func hints() -> Array:
	var out := [[Keys.title("tablet"), "tablet"], [Keys.title("hands"), "hands"], [Keys.title("keys"), "open the bag"], [Keys.title("meter"), "measure"]]
	if not game.player.perch.is_empty():
		out.push_front([Keys.title("down"), "climb out"])
	return out


func marks() -> Array:
	var e := er()
	return [[e.bay, "Emergency entrance", Color("c23b3b")]]


func card_line(_j: Dictionary) -> String:
	if patient == null or active.is_empty() or not active.info.has("t_there"):
		return ""
	if active.info.stage in ["given", "released"]:
		return outcome()
	return patient.aware() if not patient.stopped else "No pulse"


# ---------------------------------------------------------------- the vehicle

func outfit() -> void:
	if ambulance:
		return
	var t := game.truck
	ambulance = AmbulanceRig.fit(t)
	ambulance.shine = game.fire.shine
	for q: Array in [["airway", -0.1, 1.95], ["drugs", -0.1, 1.25], ["monitor", 3.02, 1.95], ["splints", 3.02, 1.25]]:
		for s: float in [-1.0, 1.0]:
			var u := Usable.make(t, Vector3(s * 1.2, q[2], q[1]), Vector3(0.16, 0.62, 0.72), MedicKit.bag_name(q[0]), take_gear.bind(q[0]), _gear_hint.bind(q[0]))
			u.reach = 3.0
			_lockers[q[0] + ("" if s > 0.0 else "_l")] = u
	for s: float in [-1.0, 1.0]:
		var g := Usable.make(t, Vector3(s * 1.2, 1.45, 0.72), Vector3(0.16, 0.7, 0.5), "Gloves", gloves, func() -> String: return "" if active.is_empty() or active.info.get("gloves", false) else "Put gloves on")
		g.reach = 3.0
		_lockers["gloves" + ("" if s > 0.0 else "_l")] = g
		var d := Usable.make(t, Vector3(s * 1.2, 1.6, 1.75), Vector3(0.16, 1.5, 1.0), "Side door", climb_in, "Climb in the back")
		d.reach = 3.0
		_lockers["door" + ("" if s > 0.0 else "_l")] = d
	t._rear.position = Vector3(0, 1.5, 3.72)
	t._rear.reach = 3.2
	t._rear.label = "Rear doors"
	t._rear.hint = _rear_hint
	t._rear.act = _rear
	var i := 0
	for c: String in MedicKit.CUPBOARDS:
		var u := Usable.make(t, Vector3(-0.70, 2.28, Ambulance.FRONT + 0.45 + i * 0.72), Vector3(0.12, 0.9, 0.62), MedicKit.CUPBOARDS[c][0], look_in.bind(c), func() -> String: return "Look through it" if _rig_open(c) else "See what's left")
		u.reach = 3.4
		u.hold = 1.0
		if c == "monitor":
			u.second = self_test
			u.second_hint = func() -> String: return "Run its self-test" if not active.is_empty() and active.kind == "rig" and not active.info.get("tested", false) else ""
		_cupboards[c] = u
		i += 1
	cot = Node3D.new()
	_cot_mesh = MeshInstance3D.new()
	cot.add_child(_cot_mesh)
	_cot_back = MeshInstance3D.new()
	_cot_back.mesh = Ambulance.cot_back()
	cot.add_child(_cot_back)
	add_child(cot)
	cot_use = Usable.make(cot, Vector3(0, 0.62, 0), Vector3(0.72, 0.85, 1.9), "Stretcher", _cot_act, _cot_hint)
	cot_use.reach = 3.0
	_shape_cot(true)


func _rig_open(c: String) -> bool:
	return not active.is_empty() and active.kind == "rig" and not active.info.seen.has(c)


func _unhandled_key_input(e: InputEvent) -> void:
	if not mine() or ambulance == null or not game.started or game.windows.busy() or game.typing():
		return
	var k := e as InputEventKey
	if k and k.pressed and not k.echo and k.is_action("siren") and (game.player.truck or _by_truck(6.0)):
		lights()
		get_viewport().set_input_as_handled()


func lights() -> void:
	ambulance.next_mode()
	if not active.is_empty() and ambulance.mode > 0:
		active.info.lights = true


func _by_truck(far_: float) -> bool:
	return game.player.global_position.distance_to(game.truck.global_position) < far_


func climb_in() -> void:
	var p := game.player
	if not p.perch.is_empty() or p.truck:
		return
	p.perch = {"at": game.truck.global_transform * Ambulance.STAND, "lower": climb_out}
	p.global_position = p.perch.at
	var look := game.truck.global_basis.z - game.truck.global_basis.x * 0.6
	p.face(atan2(-look.x, -look.z), -0.25)
	ambulance.lit = true


func climb_out() -> void:
	var p := game.player
	p.perch = {}
	ambulance.lit = false
	var at := game.truck.global_transform * Vector3(2.0, 0, 1.75)
	at.y = game.main.world.ground(at, game.truck.global_position.y, game.truck.global_position.y + 2.0) + 0.05
	p.global_position = at
	p.velocity = Vector3.ZERO


## At the start of the day the ambulance stands at its station with a cart of supplies beside it.
func arrive() -> void:
	if _cart == null:
		var m := MeshInstance3D.new()
		m.mesh = Ambulance.bag("cart")
		add_child(m)
		_cart = Usable.make(m, Vector3(0, 0.65, 0), Vector3(1.1, 1.3, 0.6), "Supply cart", restock, "Restock the ambulance")
		_cart.reach = 3.0
	var t := game.truck.global_transform
	var n: Node3D = _cart.get_parent()
	n.global_position = _floor(t * Vector3(3.6, 0.5, 0.6))
	n.rotation.y = game.truck.rotation.y + PI / 2.0
	# Once a day: not again when a day goes on in which it has been done.
	var left := open.filter(func(j: Dictionary) -> bool: return j.kind == "rig")
	if not practice and (not _carried_on or not left.is_empty()):
		for j: Dictionary in left:
			open.erase(j)
		_run_short()
		open.push_front(make("rig"))
		changed.emit()


## Something is always missing after the night shift.
func _run_short() -> void:
	short_ = []
	var all: Array = MedicKit.PARTS.keys().filter(func(k: String) -> bool: return k not in ["sheet", "strip"])
	while short_.size() < 2:
		var k: String = all[_rng.randi() % all.size()]
		if k not in short_:
			short_.append(k)
			Kit.stock[k] = 0


# ---------------------------------------------------------------- the rig check

func look_in(c: String) -> void:
	var out: Array = MedicKit.CUPBOARDS[c][1]
	if not active.is_empty() and active.kind == "rig":
		active.info.seen[c] = true
	var gone: Array = out.filter(func(k: String) -> bool: return Kit.stock.get(k, 0) == 0)
	if gone.is_empty():
		GameState.toast.emit("%s: all there. %s." % [MedicKit.CUPBOARDS[c][0], ", ".join(out.map(func(k: String) -> String: return "%d %s" % [Kit.stock.get(k, 0), Kit.low(k)]))], "good")
	else:
		GameState.toast.emit("%s: no %s. Restock from the cart." % [MedicKit.CUPBOARDS[c][0], " and no ".join(gone.map(Kit.low))], "warn")
	changed.emit()


func self_test() -> void:
	if active.is_empty():
		return
	active.info.tested = true
	_noise(game.truck.global_position, "beep")
	GameState.toast.emit("The monitor passes its self-test. The battery is full.", "good")
	changed.emit()


func restock() -> void:
	for k: String in MedicKit.PARTS:
		Kit.stock[k] = maxi(Kit.stock.get(k, 0), MedicKit.PARTS[k][2])
	Kit.used.clear()
	short_ = []
	if not active.is_empty():
		active.info.stocked = true
	GameState.toast.emit("The ambulance is fully stocked.", "good")
	changed.emit()


func full() -> bool:
	return MedicKit.PARTS.keys().all(func(k: String) -> bool: return Kit.stock.get(k, 0) > 0)


# ---------------------------------------------------------------- where

func make(kind: String) -> Dictionary:
	var j := super(kind)
	if kind != "rig":
		j.seed = _rng.randi() % 100000
		j.text = MedicKit.words(j.text, Patient.make(kind, j.seed).woman)
	return j


func _find_place(j: Dictionary) -> void:
	if j.kind == "rig":
		var b := base()
		if b:
			j.merge({"at": b.gate(6.0), "spot": b.d.name}, true)
		return
	var c: Dictionary = MedicKit.CONDITIONS[j.kind]
	var ways: Array = c.where.duplicate()
	var first: String = ways[_rng.randi() % ways.size()]
	ways.erase(first)
	for how: String in [first] + ways:
		if _place_in(j, how):
			j.where = how
			return


func _place_in(j: Dictionary, how: String) -> bool:
	var from := game.player.global_position if game.started else (base().gate() if base() else Vector3.ZERO)
	var places: Array = game.main.premises.places
	match how:
		"house":
			var net: Dictionary = game.main.world.net
			TrashRoute._index(net, game.main.world.info.get("id", game.main.world.info.dir))
			for t in 60:
				var e: Dictionary = net.edges[_rng.randi() % net.edges.size()]
				if e.cls not in ["local", "side", "collector"] or e.d not in ["suburb", "urban"] or float(e.len) < 60.0:
					continue
				var mid := Vector3(e.pts[e.pts.size() / 2 / 2 * 2], from.y, e.pts[e.pts.size() / 2 / 2 * 2 + 1])
				if t < 45 and (mid.distance_to(from) > 3000.0 or mid.distance_to(from) < 250.0):
					continue
				var list: Array = TrashRoute.houses(game.main.world, game.main.world.key_at(mid))
				if list.is_empty():
					continue
				var h: Array = list[_rng.randi() % list.size()]
				var street: Dictionary = net.edges[h[1]]
				var on_: Vector2 = TrashRoute.on(street, h[2])[0]
				j.house = [on_.x, on_.y]
				j.at = h[0]
				j.spot = "%d %s" % [2 * int(float(h[2]) / 7.0) + (101 if h[3] > 0.0 else 100), street.name]
				return true
		"street", "crash":
			var l: Array = game.signals.corners.filter(func(s: SignalSite) -> bool: return s.rail.is_empty() and s.at.distance_to(from) > 200.0 and s.at.distance_to(from) < 3500.0 and (how == "crash" or not s.d.crosswalks.is_empty()))
			if l.is_empty():
				return false
			var s: SignalSite = l[_rng.randi() % l.size()]
			j.site = s
			j.at = s.at
			j.spot = s.d.name
			return true
		"inside", "yard", "lot":
			var shops := ["signals", "dpw", "power", "water", "paving", "cell"].map(Maps.at)
			var l: Array = places.filter(func(p: Premises.Place) -> bool: return p.id in shops if how == "yard" else p.id not in shops and p.id not in ["hospital", "headquarters", "life"].map(Maps.at) and p.d.plan != "fire_station")
			if l.is_empty():
				return false
			var p: Premises.Place = l[_rng.randi() % l.size()]
			j.place = p
			j.at = p.gate(8.0)
			j.spot = "%s, %s" % [p.d.name, p.d.address]
			return true
	return false


static func hospital() -> String:
	return Maps.agency("hospital", "the hospital")


## The emergency entrance of the hospital: where the ambulance backs in, the nurse waits, and the cart stands.
func er() -> Dictionary:
	var p: Premises.Place = game.main.premises.find(Maps.at("hospital"))
	if p == null:
		var b := base()
		var g: Vector3 = b.gate(6.0) if b else Vector3.ZERO
		return {"place": b, "name": "the hospital's crew", "bay": g, "face": Vector3.BACK, "door": g + Vector3(5, 0, 3), "cart": g + Vector3(5, 0, 6)}
	return {"place": p, "name": p.d.name, "bay": p.at(87.2, 0.0, 13.0), "face": Vector3.FORWARD, "door": p.at(83.3, 0.0, 13.6), "cart": p.at(82.7, 0.0, 19.2)}


func spot(j: Dictionary) -> Dictionary:
	if is_same(j, active) and not active.is_empty() and active.info.get("stage", "") in ["aboard", "there", "given"]:
		return {"name": hospital() + ", emergency entrance" if er().name == hospital() else str(er().name), "at": er().bay}
	return super(j)


## A stretch of the way with signals that are dark: everybody crawls through those, an ambulance too.
func dark_between(a: Vector3, b: Vector3) -> int:
	return game.signals.corners.filter(func(s: SignalSite) -> bool:
		var p := Geometry3D.get_closest_point_to_segment(s.at, a, b)
		return s.cab.mode == Cabinet.DARK and Vector2(p.x - s.at.x, p.z - s.at.z).length() < 130.0).size()


## A building is reached at its lot, however far inside the patient is.
func far(j: Dictionary) -> float:
	if j.has("place") and not (is_same(j, active) and active.info.get("stage", "") in ["aboard", "there", "given"]):
		return j.place.gap(game.player.global_position)
	return super(j)


## How near counts as there: the street in front of a lot, or a walk from the place itself.
func close_by(j: Dictionary) -> float:
	return 20.0 if j.has("place") else 45.0


## On the way to the hospital the partner drives.
func is_driven() -> bool:
	return not active.is_empty() and active.info.get("stage", "") == "aboard"


func go_to(j: Dictionary) -> void:
	if j.kind == "rig":
		await game.go_to_base(true)
		return
	if is_same(j, active) and active.info.stage == "aboard":
		await transport(active.info.get("hot", false))
		return
	if not game.player.perch.is_empty():
		climb_out()
	var slow := dark_between(game.where(), spot(j).at)
	# Into the lot of a building: from the street it can be a long way to carry everything.
	if j.has("place"):
		await game.visit(j.place, true)
	else:
		await super(j)
	if slow > 0:
		_crawl(slow, "slow_there")
		GameState.toast.emit("%d signal%s on the way %s dark, so it took a little longer." % [slow, "" if slow == 1 else "s", "was" if slow == 1 else "were"], "warn")


## Signals that are dark on the way take time, and the patient feels it. It is nobody's fault, so the marks leave it out.
func _crawl(slow: int, on_way: String) -> void:
	var before := minutes
	pass_(slow * 1.4)
	if not active.is_empty():
		active.info[on_way] = float(active.info.get(on_way, 0.0)) + minutes - before


func pass_(m: float) -> void:
	super(m)
	if patient and not active.is_empty() and active.info.stage in ["scene", "aboard"]:
		patient.pressing = helping
		patient.step(m * 0.5 * 60.0)


# ---------------------------------------------------------------- the scene

func _set_the_scene() -> void:
	active.info = {"stage": "scene", "got": {}, "seen": {}, "asked": {}, "gear": {}, "cot": "rig", "on": false, "low": true, "push": false}
	helping = false
	at_job = false
	patient = null
	if active.kind == "rig":
		if short_.is_empty():
			_run_short()
		return
	patient = Patient.make(active.kind, active.seed)
	_tell_caller("coming")
	_shape_cot(true)
	partner = PatientBody.Partner.make(MedicKit.crew(4242))
	partner.ground = _under
	add_child(partner)
	partner.global_position = game.truck.global_transform * Vector3(2.2, 0, -1.0)
	partner.visible = false


# ---------------------------------------------------------------- a job half done

const STATE := ["s", "began", "t", "given", "times", "now", "least", "waiting", "rhythm", "stopped", "back", "flow", "pressed", "shocks", "good", "takes", "_low"]


func built() -> bool:
	return at_job or active.kind == "rig" or active.info.stage != "scene"


func pack_job() -> Dictionary:
	var d := {"job": Unfinished.slim(active), "city": {}, "short": short_.duplicate()}
	if patient:
		d.patient = Unfinished.props(patient, STATE)
		d.helping = helping
		d.mode = ambulance.mode
		d.cot = cot.global_transform
		if body:
			d.pose = [body.pose, body.raised]
	return d


## The patient is as they were, with the bags beside them. The stretcher stands where it was let go of.
func unpack_job(d: Dictionary) -> bool:
	super(d)
	short_ = d.short.duplicate()
	var i: Dictionary = active.info
	if patient == null:
		return true
	i.push = false
	Unfinished.set_props(patient, d.patient)
	helping = d.helping
	ambulance.set_mode(d.mode)
	if i.stage in ["aboard", "there"] and body == null:
		_somebody()
	if body:
		if at_job:
			active.at = body.global_position
		if d.has("pose"):
			body.raised = d.pose[1]
			body.set_pose(d.pose[0])
	if i.get("scene", false) and things.has("scene"):
		(things.scene as Usable).collision_layer = 0
	for g: String in i.gear:
		if i.gear[g] == "here" and body:
			_put_down(g)
	_shape_cot(i.low)
	if i.cot == "out":
		ambulance.doors = true
		cot.global_transform = d.cot
		cot.global_position = _floor(cot.global_position + Vector3(0, 0.3, 0))
	_place_all()
	return true


func _clear_the_scene() -> void:
	_tell_caller("done" if active.info.get("told", "") == "there" else "no")
	_tidy()
	for n: Variant in [body, partner, bystander, nurse]:
		if is_instance_valid(n):
			n.queue_free()
	body = null
	partner = null
	bystander = null
	nurse = null
	patient = null
	helping = false
	if ambulance:
		ambulance.doors = false
		ambulance.set_mode(0)
		_shape_cot(true)


func _floor(at: Vector3) -> Vector3:
	at.y = game.main.world.ground(at, at.y, at.y + 1.3)
	return at


func _under(at: Vector3) -> float:
	return game.main.world.ground(at, at.y, at.y + 1.2)


func _look() -> void:
	if active.kind == "rig":
		return
	var i: Dictionary = active.info
	if not at_job and i.stage == "scene" and far(active) < 230.0 and game.main.world.settled():
		_build()
	if body == null:
		return
	var d := game.player.global_position.distance_to(body.global_position)
	if i.stage == "scene":
		if d < 25.0 and not i.has("t_there") and game.player.truck == null:
			i.t_there = minutes
			_tell_caller("there")
			# The siren has done its work; the lights stay on to warn whoever drives by.
			if ambulance.mode == 2:
				ambulance.set_mode(1)
			patient.waiting = false
			patient.least = patient.now.spo2 if not patient.stopped else 80.0
		# Behind a door the patient may only be seen from close by, so it counts at arm's length.
		if d < BLIND and not i.get("scene", false):
			blame(8, "Walked in without looking at the scene first")
			scene_safe()
		if d < NEAR and i.get("scene", false):
			for g: String in i.gear:
				if i.gear[g] == "hand":
					_put_down(g)
	elif i.stage == "aboard" and game.truck.global_position.distance_to(er().bay) < 30.0 and absf(game.truck.speed) < 0.4:
		_arrived()
	if i.stage in ["there", "given"] and nurse == null and game.main.world.settled():
		_open_er()
	body.live(i.stage in ["scene", "aboard", "there"] and i.get("scene", false) and not i.push)


func _build() -> void:
	var how: String = active.where
	var p: Premises.Place = active.get("place")
	if p and (not p.ready or how == "inside" and (p.fire.crowd == null or p.fire.crowd.exits.is_empty())):
		return
	at_job = true
	active.at = active.get_or_add("came_to", active.at)
	var from := Vector3.INF
	var tries := []
	var sides := [0.0, 1.2, -1.2, 2.4, -2.4, 3.6, -3.6]
	match how:
		"house":
			var road := Vector3(active.house[0], active.at.y, active.house[1])
			var way: Vector3 = active.at - road
			way.y = 0.0
			var deep := way.length()
			way = way.normalized()
			_face = -way
			for back: float in [clampf(deep - 7.5, 6.5, 12.0), 8.0, 7.0, 6.0]:
				for s: float in sides:
					tries.append(road + way * back + way.cross(Vector3.UP) * s)
		"street":
			var cw: Dictionary = active.site.d.crosswalks[int(active.seed) % active.site.d.crosswalks.size()]
			var a := Vector3(cw.a[0], cw.a[1], cw.a[2])
			var out := (a - Vector3(cw.b[0], cw.b[1], cw.b[2])).normalized()
			_face = -out
			for k: float in [2.4, 3.2, 1.8, 4.2]:
				for s: float in [2.4, -2.4, 3.6, -3.6, 1.2, -1.2, 5.0, -5.0]:
					tries.append(a + out * k + out.cross(Vector3.UP) * s)
		"crash":
			# A drive that is skipped clears the streets, and the crash with them: then it is set up again.
			if not active.has("real") or active.real.wrecks.is_empty() or not active.real.wrecks.all(func(q: Variant) -> bool: return is_instance_valid(q) and not q.is_queued_for_deletion()):
				active.real = _stage_crash(active.site, int(active.seed))
			var w: Wreck = active.real.wrecks[0]
			for q: Wreck in active.real.wrecks:
				if is_instance_valid(q) and q.damage > w.damage:
					w = q
			_face = w.global_basis.x
			_face.y = 0.0
			_face = _face.normalized()
			for x: float in [2.1, 2.6, -2.1, 3.2, -2.8]:
				for z: float in [0.3, -1.2, 1.6]:
					tries.append(w.global_position + w.global_basis.x * x + w.global_basis.z * z)
		"there":
			# Whoever asked is here already, and so is what happened: only room for the patient is looked for.
			_face = (game.player.global_position - active.at) * Vector3(1, 0, 1)
			_face = _face.normalized() if _face.length() > 1.0 else Vector3.BACK
			for r: float in [0.0, 1.2, 2.2, 3.4, 5.0, 7.0]:
				for k in 8 if r > 0.0 else 1:
					tries.append(active.at + Vector3.BACK.rotated(Vector3.UP, k * TAU / 8.0) * r)
		"inside":
			var ex: Dictionary = {}
			for e: Dictionary in p.fire.crowd.exits:
				if ex.is_empty() or e.outside.distance_to(p.door()) < ex.outside.distance_to(p.door()):
					ex = e
			var into: Vector3 = ex.inside - ex.outside
			into.y = 0.0
			into = into.normalized()
			_face = -into
			from = ex.inside
			for k: float in [2.4, 1.8, 3.2, 1.2, 0.6]:
				for s: float in sides:
					tries.append(ex.inside + into * k + into.cross(Vector3.UP) * s)
		_:
			var door := p.door()
			var out := p.gate() - door
			out.y = 0.0
			out = out.normalized() if out.length() > 1.0 else Vector3.BACK
			_face = out
			for k: float in [2.5, 4.0, 5.5, 7.0]:
				for s: float in [2.5, -2.5, 4.0, -4.0, 0.0]:
					tries.append(door + out * k + out.cross(Vector3.UP) * s)
	var at: Vector3 = tries[0]
	# Somebody who lies there needs room for all of them, along the way in or across it.
	var lies: bool = patient.c.pose == "lie"
	var found := false
	for turn: float in [0.0, PI / 2.0] if lies else [0.0]:
		var way := _face.rotated(Vector3.UP, turn)
		for q: Vector3 in tries:
			if _free(q, from, way if lies else Vector3.ZERO):
				at = q
				_face = way
				found = true
				break
		if found:
			break
	at = _floor(at)
	active.at = at
	_somebody()
	body.global_transform = Transform3D(Basis.looking_at(_face, Vector3.UP), at)
	var u := _use("scene", at + Vector3(0, 0.8, 0), Vector3(2.0, 1.7, 2.0), "The scene", scene_safe, "Is it safe to go in?")
	u.reach = 30.0
	# Somebody who saw it, or who called.
	if patient.now.awake < 0.6 or how in ["inside", "house"] and active.seed % 2 == 0:
		bystander = PatientBody.Partner.make(Human.make(int(active.seed) + 9000, "office" if how == "inside" else ""))
		add_child(bystander)
		bystander.ground = _under
		var side := _face.cross(Vector3.UP)
		var by := at + side * 1.7 + _face * -0.2
		if not _free(by, at + Vector3(0, 0, 0)):
			by = at - side * 1.7
		bystander.global_position = _floor(by)
		bystander.to = bystander.global_position
		bystander.facing = at
	if active.kind == "standby" and p and game.fire.engine == null:
		game.fire.to_address(p.gate())
	changed.emit()


func _somebody() -> void:
	body = PatientBody.make(patient, active.seed, "firefighter" if active.kind == "standby" else ("worker" if active.kind == "worker" else ""))
	add_child(body)
	body.set_pose(patient.c.pose)
	for z: String in PatientBody.ZONES:
		_wire_zone(z)
	body.live(false)


## Room for somebody on the ground: nothing solid, and level enough. `from` is a place it has to be seen from,
## and `along` is which way they lie, if they do.
func _free(at: Vector3, from := Vector3.INF, along := Vector3.ZERO) -> bool:
	var w := game.get_world_3d().direct_space_state
	var g := _floor(at)
	if absf(g.y - at.y) > 1.2:
		return false
	var b := BoxShape3D.new()
	b.size = Vector3(1.1, 0.9, 1.1 if along == Vector3.ZERO else 1.9)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = b
	q.collision_mask = 3
	q.exclude = [game.player.get_rid()]
	q.transform = Transform3D(Basis.IDENTITY if along == Vector3.ZERO else Basis.looking_at(along, Vector3.UP), g + Vector3(0, 0.75, 0))
	if not w.intersect_shape(q, 1).is_empty():
		return false
	for d: Vector3 in [Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0.7), Vector3(0, 0, -0.7)]:
		if absf(_floor(g + d + Vector3(0, 0.3, 0)).y - g.y) > 0.22:
			return false
	if from != Vector3.INF:
		var r := PhysicsRayQueryParameters3D.create(from + Vector3(0, 0.9, 0), g + Vector3(0, 0.9, 0), 3)
		return w.intersect_ray(r).is_empty()
	return true


## Two cars that met before the crew came: real wrecks, so the traffic goes round them and the police come.
func _stage_crash(s: SignalSite, seed_: int) -> Dictionary:
	var c := game.crashes
	var tr: Traffic = game.main.traffic
	var e := c._open(s, "rear")
	var a: Dictionary = s.approaches[seed_ % s.approaches.size()]
	var l := tr.lane(int(a.lanes[-1].id))
	var at := maxf(14.0, l.length - 9.0)
	for i in 2:
		var q: Array = Traffic.along(l.pts, l.cum, at - i * 5.1)
		var car := Traffic.Car.new()
		car.kind = ["sedan", "suv", "pickup"][(seed_ + i) % 3]
		car.length = Vehicles.LENGTH[car.kind]
		car.paint = Vehicles.PAINT[(seed_ * 3 + i * 5) % Vehicles.PAINT.size()]
		car.dir = q[1]
		car.pos = game.main.world.ground(q[0], q[0].y, q[0].y + 2.0) * Vector3.UP + Vector3(q[0].x, 0, q[0].z)
		# What was driving there is somewhere else.
		for o: Traffic.Car in tr.cars.duplicate():
			if o.pos.distance_to(car.pos) < 7.0:
				tr.pull(o)
		var w := Wreck.of(car)
		w.struck.connect(c._struck.bind(e))
		c.add_child(w)
		e.wrecks.append(w)
		var push := q[1] as Vector3 * (1.0 if i == 0 else -1.0)
		w.dent(w.global_position + Vector3(0, 0.6, 0) - push * car.length * 0.48, push, 7.5)
		w.damage = maxf(w.damage, 7.5)
	e.grazed = true
	e.told = true
	e.t = 1.5
	return e


## Whether somebody was hurt in a crash of the traffic's own: it goes by how hard they hit.
static func hurt(e: Dictionary) -> bool:
	return e.how in ["pole", "train"] or e.wrecks.any(func(w: Variant) -> bool: return is_instance_valid(w) and w.damage > 6.5)


## A crash that really happened near the player, or a call a dispatcher passes on.
func _real_calls() -> void:
	for e: Dictionary in game.crashes.events:
		if not e.told or not e.settled or e.has("medic") or is_same(active.get("real"), e):
			continue
		e.medic = true
		if hurt(e) and open.size() < 5 and not e.wrecks.is_empty() and is_instance_valid(e.wrecks[0]):
			var j := make("crash")
			j.merge({"real": e, "site": e.site, "at": e.wrecks[0].global_position, "spot": e.site.d.name, "where": "crash"}, true)
			open.push_front(j)
			ring(j)
			changed.emit()


## An ambulance is wanted at a place: a dispatcher, or another trade, asks for it. `nature` is a kind of call, "fire",
## or anything that begins with "crash". The player gets the call when they are the medic; otherwise another ambulance
## goes. False when none can.
## Another player who is a medic comes before the city's own. `scene`: whoever asks stands there with the hurt, so
## nothing is set up around them.
func request_ambulance(at: Vector3, nature: String, place := "", scene := false) -> bool:
	if not (mine() and game.started):
		if not calls.near(at).is_empty():
			return false
		return not calls.ask(at, nature, place, scene).is_empty() or ems.ask(at)
	if open.any(func(j: Dictionary) -> bool: return (j.get("asked_at", j.get("at", Vector3.INF)) as Vector3).distance_to(at) < 60.0):
		return false
	open.push_front(_job_at(at, nature, place, scene))
	ring(open[0])
	changed.emit()
	return true


static func kind_of(nature: String) -> String:
	return "crash" if nature.begins_with("crash") else ("standby" if nature in ["fire", "alarm"] else (nature if MedicKit.CONDITIONS.has(nature) else "chest"))


func _job_at(at: Vector3, nature: String, place: String, scene: bool) -> Dictionary:
	var kind := kind_of(nature)
	var j := make(kind)
	j.asked_at = at
	var near: SignalSite = null
	for s in game.signals.corners:
		if near == null or s.at.distance_squared_to(at) < near.at.distance_squared_to(at):
			near = s
	if scene:
		for k: String in ["place", "house", "site"]:
			j.erase(k)
		j.merge({"at": at, "spot": place if place != "" else (near.d.name if near else "the street"), "where": "there"}, true)
	elif kind == "standby":
		# At the fire, and not at some other building.
		var by: Premises.Place = null
		for p: Premises.Place in game.main.premises.places:
			if p.gap(at) < (by.gap(at) if by else 60.0):
				by = p
		j.erase("place")
		j.merge({"place": by, "at": by.gate(8.0), "spot": "%s, %s" % [by.d.name, by.d.address]} if by else {"at": at, "spot": place if place != "" else "the fire", "where": "there"}, true)
	elif near and (kind == "crash" or not MedicKit.CONDITIONS[kind].where.has("lot")):
		j.merge({"site": near, "at": near.at, "spot": place if place != "" else near.d.name, "where": "crash" if kind == "crash" else "street"}, true)
	return j


## Another player asks for an ambulance. `caller` is [who, their number for it].
func called(d: Dictionary, caller: Array) -> bool:
	if active.get("caller", []) == caller or open.any(func(j: Dictionary) -> bool: return j.get("caller", []) == caller):
		return true
	if open.size() > 11:
		return false
	var j := _job_at(d.at, d.nature, d.place, d.scene)
	if not j.has("at"):
		return false
	j.caller = caller
	open.push_front(j)
	ring(j)
	changed.emit()
	return true


## They do not need it any more, or have waited too long. A call already in hand is finished all the same.
func called_off(caller: Array) -> void:
	var was := open.size()
	open.assign(open.filter(func(j: Dictionary) -> bool: return j.get("caller", []) != caller))
	if open.size() < was:
		GameState.toast.emit("Another ambulance took that call.", "info")
		changed.emit()


## How the call is getting on, for whoever made it.
func _tell_caller(state: String) -> void:
	if active.has("caller") and active.info.get("told", "") != state:
		active.info.told = state
		calls.say(active.caller, state)


# ---------------------------------------------------------------- what is pointed at

func _wire_zone(z: String) -> void:
	var u: Usable = body.zones[z]
	u.reach = HANDS + 0.5
	u.label = func() -> String: return "" if patient == null else {"head": patient.name_, "chest": "Chest", "arm": "Upper arm", "hand": "Wrist", "finger": "Fingertip", "leg": "Legs and feet"}[z]
	u.hint = _zone_hint.bind(z)
	u.act = _zone_act.bind(z)
	u.info.reading = _zone_read.bind(z)
	if z == "head":
		u.hold = 0.8
		u.second = check.bind("airway")
		u.second_hint = func() -> String: return "" if active.is_empty() or active.info.seen.has("airway") else "Check the airway"
	elif z == "chest":
		u.hold = 9999.0
		u.second = func() -> void: pass
		u.second_hint = func() -> String: return "Compressions" if patient and patient.stopped else ""


const HAND_JOB := {"chest": ["breathing", "Watch the breathing"], "hand": ["pulse", "Feel the pulse"], "leg": ["look", "Look them over"], "arm": ["look", "Look them over"]}
const PROBE := {"head": "temp", "chest": "rhythm", "arm": "bp", "finger": "spo2", "hand": "sugar"}


func _zone_hint(z: String) -> String:
	if patient == null or active.is_empty():
		return ""
	match Kit.tool:
		"keys": return "Open the bag"
		"meter": return MedicKit.MEASURE[PROBE[z]][0] if PROBE.has(z) else ""
	if z == "head":
		return "Talk to them" if patient.now.awake >= 0.5 else "Talk to them, or whoever is with them"
	return HAND_JOB[z][1] if HAND_JOB.has(z) else ""


func _zone_act(z: String) -> void:
	if patient == null or active.is_empty():
		return
	if Kit.tool == "keys":
		pages.care("Treat")
	elif Kit.tool == "meter":
		pages.care("Monitor")
	elif z == "head":
		talk()
	elif HAND_JOB.has(z):
		check(HAND_JOB[z][0])


## The monitor in the hand: held on a part of them for a moment, it measures what that part can tell.
func _zone_read(z: String) -> String:
	if patient == null or active.is_empty() or not PROBE.has(z):
		return ""
	var what: String = PROBE[z]
	if not near_gear("monitor"):
		return "The monitor is in the ambulance"
	if _dwell_on != z:
		_dwell_on = z
		_dwell = 0.0
	_dwell += get_process_delta_time()
	if _dwell > 0.7 and (not active.info.got.has(what) or minutes - float(active.info.got[what][-1][0]) > 0.6):
		measure(what)
	return patient.read(what) if active.info.got.has(what) else "Measuring"


## A bag is at the patient, or everything is, in the ambulance.
func near_gear(g: String) -> bool:
	return g == "" or not active.is_empty() and (active.info.gear.get(g, "") == "here" or active.info.stage in ["aboard", "there"])


func _spend(seconds: float) -> void:
	active.info.spent = float(active.info.get("spent", 0.0)) + seconds
	minutes += seconds / 60.0
	patient.step(seconds)


## Before anybody is touched.
func _touch() -> void:
	if not active.info.get("gloves", false):
		blame(10, "Touched the patient with no gloves on")
	if not active.info.get("scene", false):
		scene_safe()


func scene_safe() -> void:
	if active.is_empty() or active.info.get("scene", false):
		return
	active.info.scene = true
	if things.has("scene"):
		(things.scene as Usable).collision_layer = 0
	GameState.toast.emit({"crash": "Cars are going by. The wrecks have stopped, nothing leaks, no wires are down. Your partner waves traffic over. Safe to go in.", "yard": "The machines are off and the steel is back on its stack. Safe to go in.", "lot": "The fire is out and the crew is on a break. Safe to go in.", "there": "The road is held and nothing is burning near them. Safe to go in.", "street": "On the sidewalk, away from the cars. Safe to go in.", "inside": "Nothing smells wrong, and somebody waves you over. Safe to go in."}.get(active.where, "The door is open, no dog, nothing wrong here. Safe to go in."), "good")
	changed.emit()


func gloves() -> void:
	if active.is_empty() or active.info.get("gloves", false):
		return
	active.info.gloves = true
	GameState.toast.emit("Gloves on.", "good")
	changed.emit()


func _gear_hint(g: String) -> String:
	if active.is_empty() or active.kind == "rig":
		return ""
	return "Take it to the patient" if not active.info.gear.has(g) and active.info.stage == "scene" else ""


func take_gear(g: String) -> void:
	if active.is_empty() or active.kind == "rig" or active.info.gear.has(g) or active.info.stage != "scene":
		return
	active.info.gear[g] = "hand"
	var n: int = active.info.gear.values().count("hand")
	GameState.toast.emit("You take the %s." % MedicKit.GEAR[g] if n < 3 else "Your partner carries the %s." % MedicKit.GEAR[g], "info")
	changed.emit()


func _put_down(g: String) -> void:
	active.info.gear[g] = "here"
	var i := MedicKit.GEAR.keys().find(g)
	var side := _face.cross(Vector3.UP)
	var at: Vector3 = body.global_position + side * (-1.15 if i % 2 == 0 else 1.15) + _face * (0.75 if i < 2 else -0.05)
	var m := MeshInstance3D.new()
	m.mesh = Ambulance.bag(g)
	_stand("bag_" + g, m, _floor(at))
	m.rotation.y = atan2(-_face.x, -_face.z) + (0.3 if i % 2 == 0 else -0.3)
	if g == "monitor":
		var v := SubViewport.new()
		v.size = Vector2i(340, 200)
		v.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
		var s := RhythmStrip.new()
		s.trade = self
		s.small = true
		s.size = Vector2(340, 200)
		v.add_child(s)
		m.add_child(v)
		var face := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.32, 0.188)
		face.mesh = quad
		face.position = Vector3(0, 0.19, -0.121)
		face.rotation.y = PI
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = v.get_texture()
		face.material_override = mat
		m.add_child(face)
	var u := Usable.make(m, Vector3(0, 0.18, 0), Vector3(0.62, 0.38, 0.32), MedicKit.bag_name(g), _bag_act.bind(g), _bag_hint.bind(g))
	u.reach = 3.0


func _bag_hint(g: String) -> String:
	if active.is_empty():
		return ""
	if active.info.stage == "released":
		return "Pack up"
	if not active.info.get("gloves", false):
		return "Put gloves on"
	return "Look at the screen" if g == "monitor" else "Open the bag"


func _bag_act(g: String) -> void:
	if active.is_empty():
		return
	if active.info.stage == "released":
		pack_up()
	elif not active.info.get("gloves", false):
		gloves()
	else:
		pages.care("Monitor" if g == "monitor" else "Treat")


## What there is to point at to pack up: a bag beside the patient, or the rear doors when all of it is still carried.
func to_pack() -> Usable:
	for g: String in active.info.gear:
		var m: Variant = things.get("bag_" + g)
		if is_instance_valid(m):
			for u: Node in (m as Node).get_children():
				if u is Usable:
					return u
	return game.truck._rear


func pack_up(say := true) -> void:
	for g: String in active.info.gear:
		if things.has("bag_" + g) and is_instance_valid(things["bag_" + g]):
			things["bag_" + g].queue_free()
			things.erase("bag_" + g)
	active.info.gear = {}
	active.info.packed = true
	if say:
		GameState.toast.emit("Everything is back in the ambulance.", "good")
	changed.emit()


# ---------------------------------------------------------------- finding out

func talk() -> void:
	_first("talk")
	pages.care("Talk")


func _first(what: String) -> void:
	if not active.info.seen.has(what):
		active.info.seen[what] = minutes
		changed.emit()


## A look, a touch or a small test. Says what it finds.
func check(what: String) -> String:
	if patient == null or active.is_empty():
		return ""
	if what == "twelve" and not near_gear("monitor"):
		GameState.toast.emit("You need the cardiac monitor for that.", "warn")
		return ""
	_touch()
	_spend({"airway": 5.0, "breathing": 8.0, "pulse": 8.0, "look": 20.0, "fast": 20.0, "twelve": 35.0}.get(what, 5.0))
	_first(what)
	var said := MedicKit.finds(what, patient.kind)
	if patient.back:
		said = {"pulse": "There's a pulse. Weak, but it's there.", "breathing": "A breath now and then. Keep helping with the bag."}.get(what, said)
	elif patient.kind == "overdose" and patient.s < 0.4 and what == "breathing":
		said = "Breathing on their own again."
	elif patient.kind in ["asthma", "allergy"] and patient.s < 0.3 and what == "breathing":
		said = "Much easier now, with only a little wheeze."
	active.info.get_or_add("found", {})[what] = said
	if what == "breathing":
		_note("breaths")
	if what == "twelve":
		active.info.twelve = true
	GameState.toast.emit(said, "info")
	changed.emit()
	return said


## Whoever can answer does.
func ask(what: String) -> String:
	var said := MedicKit.answer(what, patient.kind, patient.woman)
	active.info.asked[what] = said
	_first("talk")
	_spend(6.0)
	changed.emit()
	return said


func measure(what: String) -> String:
	if patient == null or active.is_empty():
		return ""
	if not near_gear("monitor"):
		GameState.toast.emit("The monitor is still in the ambulance.", "warn")
		return ""
	var part: String = MedicKit.MEASURE[what][2]
	if part != "" and not _use_up(part):
		return ""
	_touch()
	_spend(float(MedicKit.MEASURE[what][3]))
	_note(what)
	changed.emit()
	return patient.read(what)


func _note(what: String) -> void:
	(active.info.got.get_or_add(what, []) as Array).append([minutes, patient.read(what)])


const BRING := 180.0                  # seconds until somebody has brought what was missing

func _use_up(part: String) -> bool:
	if Kit.stock.get(part, 0) <= 0:
		# No call may hang on it: it comes, but the patient has to wait.
		GameState.toast.emit("There's no %s left. The rig check would have caught that. Your supervisor brings more, and that costs you %d minutes." % [Kit.low(part), int(BRING / 60.0)], "warn")
		deed("missing", part)
		Kit.stock[part] = 1
		if patient:
			_spend(BRING)
		else:
			minutes += BRING / 60.0
		return false
	Kit.stock[part] -= 1
	Kit.spent += float(MedicKit.PARTS[part][1])
	Kit.use_up(part)
	return true


# ---------------------------------------------------------------- doing something about it

## Gives a treatment. False when it cannot be given now.
func treat(what: String) -> bool:
	var t: Array = MedicKit.TREAT[what]
	if patient == null or active.is_empty() or active.info.stage not in ["scene", "aboard", "there"]:
		return false
	if not near_gear(t[2]):
		GameState.toast.emit("The %s is still in the ambulance." % MedicKit.GEAR[t[2]], "warn")
		return false
	if what == "stand" and patient.c.pose == "lie":
		GameState.toast.emit("They can't stand.", "warn")
		return false
	if t[1] != "" and not _use_up(t[1]):
		return false
	_touch()
	if what in ["glucose", "snack", "aspirin"] and not patient.can_swallow():
		blame(15, "Put something in the mouth of somebody who couldn't swallow")
		patient.s = minf(1.0, patient.s + 0.1)
		return false
	patient.give(what)
	if what == MedicKit.AT_ONCE.get(patient.kind, "") and not active.info.has("first_aid"):
		active.info.first_aid = float(active.info.get("spent", 0.0))
	_spend(float(t[4]))
	if not active.info.has("t_treat") and wants().any(func(g: Array) -> bool: return what in g):
		active.info.t_treat = minutes
	if active.info.stage == "scene" and not active.info.on:
		match what:
			"flat": body.set_pose("lie")
			"stand": body.set_pose("stand")
			"sit_up": body.set_pose("sit")
	if what in ["sit_up", "flat"]:
		body.raised = what == "sit_up"
		body._place()
	deed("treat", what)
	GameState.toast.emit(t[3], "good")
	changed.emit()
	return true


## Compressions by the partner, so that the player's hands are free.
func start_cpr() -> void:
	if patient == null:
		return
	_touch()
	if not patient.stopped:
		blame(10, "Did compressions on a heart that was beating")
		return
	patient.give("cpr")
	helping = true
	GameState.toast.emit("Your partner starts compressions, hard and fast.", "info")
	changed.emit()


func stand_clear() -> void:
	helping = false
	if patient:
		patient.pressing = false
	GameState.toast.emit("Everybody is clear.", "info")
	changed.emit()


func shock() -> void:
	if patient == null or not patient.has("pads"):
		return
	if helping or pushing:
		blame(35, "Gave a shock while somebody was touching the patient")
		stand_clear()
	if not patient.shockable():
		blame(6, "Gave a shock that couldn't help")
		return
	_noise(body.global_position, "clunk")
	var early := patient.good > 0 and patient.pressed < Patient.CPR_ROUND
	if patient.shock():
		GameState.toast.emit("The heart is beating again! Weak, but there's a pulse.", "good")
	elif early:
		GameState.toast.emit("No change. It was too soon: the heart needs a minute and a half of compressions first.", "warn")
	else:
		GameState.toast.emit("No change yet. Straight back to compressions.", "warn")
	deed("shock")
	changed.emit()


## What the orders ask for here: groups of which one is enough. Oxygen goes by the number.
func wants() -> Array:
	var out: Array = patient.c.needs.duplicate()
	if patient.least < 94.0 and not patient.stopped and not patient.back and patient.kind != "overdose":
		out.append(["oxygen", "bvm"])
	return out


func treated() -> bool:
	return wants().all(func(g: Array) -> bool: return g.any(patient.has))


func unneeded() -> Array:
	var fine: Array = patient.c.okay.duplicate() + ["cpr"]
	for g: Array in wants():
		fine.append_array(g)
	if patient.back or patient.kind in ["overdose", "arrest"]:
		fine.append("oxygen")
	return patient.given.keys().filter(func(k: String) -> bool: return k not in fine)


# ---------------------------------------------------------------- the stretcher

func _shape_cot(low: bool) -> void:
	_cot_mesh.mesh = Ambulance.cot(low)
	_cot_back.position = Ambulance.HINGE + Vector3(0, 0.0 if low else 0.52, 0)
	cot_use.position.y = 0.36 if low else 0.62


func _rear_hint() -> String:
	if active.is_empty() or active.kind == "rig":
		return ""
	var i: Dictionary = active.info
	if i.cot == "rig":
		if i.stage == "released" and not i.get("packed", false):
			return "Pack up your bags"
		return "Take the stretcher out" if i.stage in ["scene", "there"] else ""
	return "Put the stretcher in" if _cot_ready_in() and _cot_by_rear() else ""


func _cot_by_rear() -> bool:
	return cot.global_position.distance_to(game.truck.global_transform * Vector3(0, 0, 4.6)) < 3.2


func _cot_ready_in() -> bool:
	var i: Dictionary = active.info
	return i.cot == "out" and not i.low and (i.stage != "given" or i.get("clean", false)) and (i.stage != "there")


func _rear() -> void:
	if active.is_empty() or active.kind == "rig":
		return
	if active.info.cot == "rig":
		if active.info.stage in ["scene", "there"]:
			unload()
		elif active.info.stage == "released" and not active.info.get("packed", false):
			pack_up()
	elif _cot_ready_in() and _cot_by_rear():
		load_()


func unload() -> void:
	var i: Dictionary = active.info
	i.cot = "out"
	i.low = false
	_shape_cot(false)
	ambulance.doors = true
	cot.global_transform = Transform3D(Basis(Vector3.UP, game.truck.rotation.y + PI), _floor(game.truck.global_transform * Vector3(0, 0.6, 5.0)))
	if game.player.perch.size() > 0:
		climb_out()
	_noise(cot.global_position, "rattle")
	changed.emit()


func load_() -> void:
	var i: Dictionary = active.info
	i.cot = "rig"
	i.push = false
	i.low = true
	_shape_cot(true)
	ambulance.doors = false
	_noise(game.truck.global_position, "door")
	if i.stage == "scene" and i.on:
		i.stage = "aboard"
		i.t_left = minutes
		pack_up(false)
		GameState.toast.emit("The patient is in, and so are your bags. Call the hospital, then go.", "good")
	changed.emit()


## What the stretcher would do next: [what, words].
func cot_next() -> Array:
	if active.is_empty() or active.kind == "rig" or active.info.cot == "rig":
		return ["", ""]
	var i: Dictionary = active.info
	if i.push:
		if _cot_ready_in() and _cot_by_rear() and (i.on or i.stage in ["released", "given"]):
			return ["load", "Put it in the ambulance"]
		return ["stop", "Let go of it"]
	if i.stage == "given" and not i.get("clean", false):
		return ["clean", "Clean it and put on a fresh sheet"]
	if i.on:
		if i.low:
			return ["raise", "Raise it"]
		if i.stage == "scene" and _cot_by_rear():
			return ["load", "Put it in the ambulance"]
		return ["push", "Push it"]
	if i.stage == "scene" and body and cot.global_position.distance_to(body.global_position) < 2.8:
		return ["move", "Help the patient onto it"] if i.low else ["lower", "Lower it"]
	if i.low:
		return ["raise", "Raise it"]
	if _cot_ready_in() and _cot_by_rear() and i.stage in ["released", "given"]:
		return ["load", "Put it in the ambulance"]
	return ["push", "Push it"]


func _cot_hint() -> String:
	return cot_next()[1]


func _cot_act() -> void:
	var i: Dictionary = active.get("info", {})
	match cot_next()[0]:
		"load": load_()
		"stop":
			i.push = false
			cot.global_position = _floor(cot.global_position + Vector3(0, 0.3, 0))
		"push": i.push = true
		"raise", "lower":
			i.low = not i.low
			_shape_cot(i.low)
			_noise(cot.global_position, "clunk")
		"clean":
			if _use_up("sheet"):
				_noise(cot.global_position, "rattle")
			i.clean = true
			GameState.toast.emit("Wiped down, with a fresh sheet.", "good")
		"move":
			_touch()
			if patient.c.get("neck", false) and not patient.has("collar"):
				blame(15, "Moved somebody with a sore neck without a collar")
				patient.s = minf(1.0, patient.s + 0.1)
			i.on = true
			_spend(20.0)
			body.raised = patient.c.get("breath", false) and not patient.has("flat") or patient.has("sit_up")
			body.set_pose("lie")
			_place_all()
			GameState.toast.emit("On three. They are on the stretcher, with the straps done up.", "good")
	changed.emit()


## Where the stretcher is, and whoever lies on it.
func _place_all() -> void:
	var i: Dictionary = active.get("info", {})
	if i.is_empty() or i.get("cot", "rig") == "rig":
		cot.global_transform = game.truck.global_transform * Transform3D(Basis(Vector3.UP, PI), Ambulance.COT)
	elif i.push:
		var p := game.player
		if p.truck or not p.perch.is_empty():
			i.push = false
		else:
			var f := -p.global_basis.z
			var at := _floor(p.global_position + f * 1.5 + Vector3(0, 0.3, 0))
			cot.global_transform = Transform3D(Basis(Vector3.UP, p.rotation.y), at)
	cot_use.collision_layer = Usable.LAYER if i.get("cot", "rig") == "out" and (not i.on or i.push or cot_next()[0] in ["raise", "load", "push"]) else 0
	var up: bool = body != null and i.get("on", false) and body.raised
	_cot_back.rotation.x = -PatientBody.BACK if up else 0.0
	if body and i.get("on", false):
		body.global_transform = cot.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.42 if i.low else 0.94, 0))
		# The rails are pointed at from the side, the patient from above.
		cot_use.position.y = 0.17 if i.low else 0.52


# ---------------------------------------------------------------- the hospital

func call_ahead(team: String) -> void:
	active.info.told = team
	_spend(15.0)
	GameState.toast.emit("%s: \"Copy. %s, five minutes out. We'll be at the door.\"" % [hospital(), "No special team" if team == "none" else MedicKit.TEAMS[team] + " is on the way down"], "good")
	changed.emit()


## The partner drives. How fast is the player's choice.
func transport(hot: bool) -> void:
	if active.is_empty() or active.info.stage != "aboard" or game._moving:
		return
	active.info.hot = hot
	ambulance.set_mode(2 if hot else 0)
	if not game.player.perch.is_empty():
		climb_out()
	var e := er()
	var slow := dark_between(game.truck.global_position, e.bay)
	var before := minutes
	await game._travel(str(e.name), e.bay, true, func() -> Array: return [e.bay, e.face])
	if hot and minutes > before:
		minutes -= (minutes - before) * 0.3
	if slow > 0:
		_crawl(slow, "slow_in")
		GameState.toast.emit("%d dark signal%s slowed you down." % [slow, "" if slow == 1 else "s"], "warn")
	_arrived()


func _arrived() -> void:
	if active.is_empty() or active.info.stage != "aboard":
		return
	var i: Dictionary = active.info
	if not i.has("hot"):
		i.hot = ambulance.mode == 2
	ambulance.set_mode(0)
	i.stage = "there"
	i.t_in = minutes
	GameState.toast.emit("You're at the emergency entrance.", "info")
	changed.emit()


func _open_er() -> void:
	var e := er()
	var h := Human.make(3107, "office")
	h.look.top = Color.html("2f6f8a")
	h.look.bottom = h.look.top
	h.look.cut = Look.PLAIN
	h.look.sleeve = 0.45
	h.look.leg = "trousers"
	h.look.has_tie = false
	nurse = PatientBody.Partner.make(h)
	add_child(nurse)
	nurse.ground = _under
	nurse.global_position = _floor(e.door + Vector3(0, 0.6, 0))
	nurse.to = nurse.global_position
	nurse.facing = e.bay
	var u := _use("nurse", nurse.global_position + Vector3(0, 1.0, 0), Vector3(0.7, 1.9, 0.7), "Emergency nurse", handover, func() -> String: return "" if active.info.stage != "there" else ("Give your handover" if _cot_at_nurse() else "Bring the patient over"))
	u.reach = 3.4
	var m := MeshInstance3D.new()
	m.mesh = Ambulance.bag("cart")
	_stand("er_cart", m, _floor(e.cart + Vector3(0, 0.6, 0)))
	m.rotation.y = PI / 2.0
	_use("er_restock", m.global_position + Vector3(0, 0.65, 0), Vector3(0.6, 1.3, 1.1), "Supply cart", restock, "Restock the ambulance")


func _cot_at_nurse() -> bool:
	return active.info.cot == "out" and active.info.on and nurse != null and cot.global_position.distance_to(nurse.global_position) < 3.4


func handover() -> void:
	if active.is_empty() or active.info.stage != "there":
		return
	if not _cot_at_nurse():
		GameState.toast.emit("Bring the patient to the nurse on the stretcher.", "warn")
		return
	var i: Dictionary = active.info
	active.info.end = outcome()
	i.stage = "given"
	i.on = false
	i.push = false
	helping = false
	body.queue_free()
	body = null
	# Whoever takes over helps them across, and the stretcher is free.
	cot_use.position.y = 0.62
	GameState.toast.emit("%s, %d. %s. The nurse takes over. %s." % [patient.name_, patient.age, cause(i.dx) if i.get("dx", "") != "" else "Cause not clear", outcome()], "good")
	changed.emit()


func outcome() -> String:
	if active.info.has("end"):
		return active.info.end
	if patient.stopped:
		return "Resuscitation continues at the hospital"
	return "The patient improved" if patient.better() else ("The patient got worse on the way" if patient.worse() else "The patient is stable")


## They stay where they are, and sign for it.
func release() -> void:
	if active.is_empty() or active.info.stage != "scene" or active.info.on:
		return
	if "release" not in patient.c.go:
		blame(20, "Left somebody who needed a hospital")
	elif patient.now.awake < 0.85 or patient.kind == "sugar" and patient.now.sugar < 70.0:
		blame(12, "Left before they were wide awake")
	active.info.end = outcome()
	active.info.stage = "released"
	active.info.t_left = minutes
	GameState.toast.emit("They sign the form, and know to call again if it comes back.", "good")
	if active.info.gear.is_empty():
		active.info.packed = true
	changed.emit()


# ---------------------------------------------------------------- the report

func checks() -> Array:
	var i: Dictionary = active.info
	if active.kind == "rig":
		var out := [["Every cupboard looked through", MedicKit.CUPBOARDS.keys().all(func(c: String) -> bool: return i.seen.has(c))], ["The monitor passed its self-test", i.get("tested", false)], ["The lights work", i.get("lights", false)], ["Nothing is missing", full()]]
		return out
	var left: bool = i.stage == "released"
	var out := [
		["Scene safe, gloves on", i.get("scene", false) and i.get("gloves", false), 0],
		["Airway, breathing and pulse checked", ["airway", "breathing", "pulse"].all(func(k: String) -> bool: return i.seen.has(k)), 0],
		["Vital signs taken", vitals() > 0, 0],
		["Working diagnosis noted", i.get("dx", "") != ""],
		["Treated by the standing orders", treated(), 0]]
	if left:
		out.append(["The patient signed", true])
		out.append(["Everything is packed up", i.get("packed", false) and i.cot == "rig"])
	else:
		out.append(["Handed over to the hospital", i.stage == "given"])
		out.append(["Stretcher clean and back in", i.stage == "given" and i.get("clean", false) and i.cot == "rig"])
	return out


## How many whole rounds of vital signs are on the record.
func vitals() -> int:
	var n := 99
	for k: String in MedicKit.FIRST:
		n = mini(n, (active.info.got.get(k, []) as Array).size())
	return n


## Whether every vital sign was taken again once the treatment was given, which shows whether it works.
func again() -> bool:
	return MedicKit.FIRST.all(func(k: String) -> bool:
		var l: Array = active.info.got.get(k, [])
		return l.size() > 1 and float(l[-1][0]) >= float(active.info.get("t_treat", 0.0)))


func close(said: String) -> Dictionary:
	return _close_rig() if active.kind == "rig" else _close_call(said)


func _close_rig() -> Dictionary:
	var notes := []
	for d: Array in active.deeds:
		if d[0] == "blame":
			notes.append([-int(d[1][0]), d[1][1]])
	var total := 100
	for n: Array in notes:
		total += n[0]
	var over := maxi(0, int((minutes / float(active.limit) - 1.0) * 25.0))
	if over > 0:
		total -= mini(15, over)
		notes.append([-mini(15, over), "Took %d minutes" % int(minutes)])
	notes.append([0, "The ambulance is ready for the day"])
	return _book("rig", clampi(total, 0, 100), _stars(total), notes)


static func _stars(total: int) -> int:
	return 5 if total >= 95 else (4 if total >= 85 else (3 if total >= 70 else (2 if total >= 55 else 1)))


## Out of a hundred: 35 for safety, 20 for the right treatment, 20 for the right diagnosis, 15 for time, 10 for records.
func _close_call(said: String) -> Dictionary:
	var notes := []
	var parts_ := score(said, notes)
	var total := 0
	for k: String in parts_:
		total += int(parts_[k])
	var stars := mini(2 if parts_.safety < 18 else 5, _stars(total))
	notes.append([0, outcome()])
	var r := _book(said, total, stars, notes)
	r.parts_of = parts_
	return r


func score(said: String, notes: Array) -> Dictionary:
	var i: Dictionary = active.info
	var c: Dictionary = patient.c
	# Safety.
	var safety := 35
	var take_off := func(points: int, text: String) -> void:
		notes.append([-points, text])
	for d: Array in active.deeds:
		if d[0] == "blame":
			safety -= int(d[1][0])
			take_off.call(int(d[1][0]), d[1][1])
	var sent: bool = i.stage != "released"
	if sent and i.get("hot", false) and "hot" not in c.go:
		safety -= 5
		take_off.call(5, "Lights and siren for somebody who didn't need them")
	# The right treatment, and nothing else.
	var care := 20
	for g: Array in wants():
		if not g.any(patient.has):
			care -= 10
			take_off.call(10, "Never did this: %s" % (str(MedicKit.TREAT[g[0]][0]).to_lower() if MedicKit.TREAT.has(g[0]) else "compressions"))
	# What kills first is seen to first. Counted in the time that checks take, not in how long the player reads.
	if float(i.get("first_aid", 0.0)) > MedicKit.SOON:
		care -= 3
		take_off.call(3, "This should have come sooner: %s" % str(MedicKit.TREAT[MedicKit.AT_ONCE[patient.kind]][0]).to_lower())
	for k: String in unneeded():
		var bad: bool = c.get("harm", {}).has(k)
		care -= 10 if bad else 5
		take_off.call(10 if bad else 5, "%s: %s" % ["That could have hurt them" if bad else "Not needed", str(MedicKit.TREAT[k][0]).to_lower()])
	if sent and not i.get("hot", false) and "cold" not in c.go and "release" not in c.go:
		care -= 5
		take_off.call(5, "This one needed lights and siren")
	if sent and i.get("told", "") != "" and i.told != c.tell:
		care -= 3
		take_off.call(3, "The wrong team was waiting: %s" % MedicKit.TEAMS[i.told].to_lower())
	if patient.kind == "arrest" and patient.shocks == 0:
		care -= 10
		take_off.call(10, "Never gave a shock")
	for k: String in c.exam:
		if not i.seen.has(k) and not i.got.has(k):
			care -= 4
			take_off.call(4, "Never checked: %s" % ({"twelve": "the 12-lead", "look": "a look from head to toe", "fast": "smile, arms and speech"}.get(k, str(MedicKit.MEASURE.get(k, ["", k])[1]).to_lower())))
	# The working diagnosis.
	var right: int = 20 if said == active.kind else 0
	notes.append([20, "Right diagnosis: %s" % cause(said).to_lower()] if right > 0 else [-20, "It was: %s" % cause(active.kind).to_lower()])
	# Time: getting there, on the scene, and to the hospital door.
	var time := 15
	var late := func(took: float, target: float, text: String) -> int:
		var n := clampi(ceili((took - target) / target * 5.0), 0, 5)
		if n > 0:
			take_off.call(n, text % [int(took), int(target)])
		return n
	time -= late.call(float(i.get("t_there", minutes)) - float(i.get("slow_there", 0.0)), RESPONSE[c.pri], "%d minutes to get there; the target was %d")
	time -= late.call(float(i.get("t_left", minutes)) - float(i.get("t_there", 0.0)), ON_SCENE[c.pri], "%d minutes with the patient before leaving; the target was %d")
	if sent:
		time -= late.call(float(i.get("t_in", minutes)) - float(i.get("t_left", minutes)) - float(i.get("slow_in", 0.0)), 12.0, "%d minutes to the hospital; the target was %d")
	# The patient care report.
	var records := 10
	for q: Array in [[vitals() < 1, 4, "The report has no full set of vital signs"], [vitals() == 1 and patient.kind != "lift", 2, "Vital signs were taken only once"], [vitals() > 1 and patient.kind != "lift" and not again(), 2, "Vital signs weren't taken again after the treatment"], [i.asked.size() < 3, 2, "Asked fewer than three questions"], [sent and i.get("told", "") == "", 2, "The hospital didn't know you were coming"]]:
		if q[0]:
			records -= q[1]
			take_off.call(q[1], q[2])
	return {"safety": maxi(0, safety), "care": maxi(0, care), "cause": right, "time": maxi(0, time), "records": maxi(0, records)}


# ---------------------------------------------------------------- pages, phone and time

func actions(_j: Dictionary) -> Array:
	var i: Dictionary = active.info
	var out := []
	if active.kind == "rig":
		return out
	if i.stage in ["scene", "aboard", "there"] and i.get("scene", false):
		out.append(["Patient", func() -> void: pages.care("Record"), false])
	if i.stage in ["scene", "aboard"] and i.get("told", "") == "" and (i.on or i.stage == "aboard"):
		out.append(["Call " + hospital(), func() -> void: pages.care("Hospital"), i.stage == "aboard"])
	if i.stage == "aboard":
		for hot: bool in [true, false]:
			out.append(["To the hospital, %s" % ("lights and siren" if hot else "no siren"), func() -> void:
				game.windows.close()
				transport(hot), i.get("told", "") != ""])
	return out


func people() -> Array:
	if active.is_empty() or active.kind == "rig" or active.info.stage not in ["scene", "aboard"]:
		return []
	return [[hospital(), "Emergency department", func() -> void: pages.care("Hospital")]]


func _work(delta: float) -> void:
	if ambulance == null:
		return
	if not game.player.perch.is_empty() and ambulance.lit:
		game.player.perch.at = game.truck.global_transform * Ambulance.STAND
	_place_all()
	_real_calls()
	if active.is_empty() or active.kind == "rig":
		return
	var pl := game.player
	pushing = patient.stopped and body != null and pl.target == body.zones.get("chest") and pl.target != null and Input.is_action_pressed("work") and not game.windows.busy()
	if pushing and not patient.has("cpr"):
		_touch()
		patient.give("cpr")
		changed.emit()
	patient.pressing = (helping or pushing) and patient.stopped
	if not patient.stopped:
		helping = false
	if active.info.stage in ["scene", "aboard", "there"]:
		patient.step(delta)
	_partner(delta)


func _partner(_delta: float) -> void:
	if partner == null:
		return
	var i: Dictionary = active.info
	var pl := game.player
	partner.visible = pl.truck == null and pl.perch.is_empty() and i.stage != "aboard" and far(active) < 90.0
	if not partner.visible:
		partner.to = Vector3.INF
		partner.global_position = game.truck.global_transform * Vector3(2.2, 0, -1.0)
		return
	var working: bool = i.stage == "scene" and body != null and not i.on and i.get("scene", false) and pl.global_position.distance_to(body.global_position) < 5.0
	if working:
		var b := body.global_transform
		var lying := body.pose == "lie"
		partner.to = b * (Vector3(0.62, 0, 0.42) if lying else Vector3(-1.0, 0, -0.35))
		partner.facing = b * (Vector3(0, 0, 0.42) if lying else Vector3.ZERO)
		partner.kneel = lying or body.pose == "ground"
	else:
		var side := pl.global_basis.x
		partner.to = pl.global_position + side * 1.25 + pl.global_basis.z * 0.6
		partner.facing = pl.global_position - pl.global_basis.z * 3.0
		partner.kneel = false
	partner.press = helping
