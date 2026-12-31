class_name Sanitation
extends Crew
## The city's sanitation crew: a truck is chosen at the Public Works Yard, a round of real houses is worked with it,
## and the load is weighed and tipped at the transfer station. Trucks break down and have to be mended.

const YARD := ["packmule", "rearhog", "sidekick", "overlord"]
const NUMBER := {"packmule": 209, "rearhog": 314, "sidekick": 327, "overlord": 341}
const FROM := {"packmule": 0, "rearhog": 0, "sidekick": 1, "overlord": 2}      # the level each is given at
const ROUNDS := ["trash", "recycling", "bulky", "dumpsters", "hot", "green"]
const REPAIRS := ["jam", "latch", "slow", "hose", "stow", "air"]
const FIT := {"trash": ["rear", "side"], "recycling": ["rear", "side"], "green": ["rear", "side"], "bulky": ["rear"], "dumpsters": ["front"], "hot": ["rear"], "stow": ["side"]}
## What a round starts with in the truck, how many stops, and which truck a lesson is given with.
const SHAPE := {"trash": [0.45, 9, "rearhog"], "recycling": [0.35, 9, "sidekick"], "green": [0.40, 9, "sidekick"], "bulky": [0.30, 6, "rearhog"], "dumpsters": [0.40, 5, "overlord"], "hot": [0.35, 6, "rearhog"], "haul": [0.88, 0, "rearhog"]}
const KINDS := {
	"trash": ["Trash route", ["There are nine houses left on this route. The first half is already in the truck.", "The early truck went home sick. Finish its street and bring the load in."], 24, 290, 0, "Trash route"],
	"haul": ["Full truck to the transfer station", ["This one got left full overnight. Weigh it in, tip it, and bring it back empty.", "The body is full and tomorrow's crew needs it. Take it to West School Street."], 14, 170, 0, "Tip a full load"],
	"jam": ["The packer has stopped", ["It groaned, the needle went up, and now the plate won't move.", "Night crew says the packer won't finish its cycle."], 14, 210, 0, "Something wedged behind the plate"],
	"recycling": ["Recycling route", ["Blue carts only. The last load came back with bags in it, so look under the lids."], 24, 300, 1, "Recycling route"],
	"bulky": ["Bulky pickup", ["Six addresses called in for bulky waste. No sticker, no pickup.", "Moving day. There are sofas all along the curb."], 26, 330, 1, "Bulky pickup"],
	"latch": ["Tailgate won't lock", ["The light on the dash says the tailgate isn't locked, but it's down as far as it goes."], 14, 220, 1, "A bag caught in the tailgate hook"],
	"slow": ["The packer is slow", ["A cycle takes half a minute now, and it has no power left."], 14, 220, 1, "A blocked oil filter"],
	"dumpsters": ["Dumpster route", ["Five dumpsters are out at the curb. Watch the wires, and set each one down where you found it."], 24, 360, 2, "Dumpster route"],
	"hose": ["Oil under the truck", ["There's a black puddle under it that wasn't there last night."], 16, 260, 2, "A burst hose"],
	"stow": ["The truck thinks its arm is out", ["The buzzer won't stop and it won't go faster than a walk. The arm is all the way in."], 12, 220, 2, "Dirt on the arm's switch"],
	"air": ["No air, no brakes", ["The brakes are locked on and the air needle keeps falling."], 14, 240, 2, "A leaking air fitting"],
	"hot": ["Hot ashes on the route", ["It's a short route. Somebody on it has been emptying a wood stove."], 26, 380, 3, "Fire in the hopper"],
}
## The other forms of what a new hand gets: see Forms.
const FORMS := {
	"trash": {
		"party": ["Trash route, after the holiday", ["Everybody had company this weekend. The lids won't close, and there are bags all around the carts.", "It's the pickup after the holiday. Fewer houses, but twice the trash at each one."], 2, 20],
		"cleanout": ["Trash route, cleanup week", ["Everybody cleaned out the garage. Look under every lid, because half of that stuff can't go in the truck.", "It's cleanup week. People throw out old paint, batteries, anything. Tag what we can't take."], 0, 30],
		"moveout": ["Trash route, moving day", ["The leases are up on this street. There are chairs and old wood next to the carts, and it all goes.", "A lot of people moved out this weekend, and what didn't fit in the van is at the curb."], 2, 30],
	},
	"haul": {
		"latch": ["Full truck, tailgate not locked", ["It's full, and the dash says the tailgate isn't locked. Fix that before it goes on the road, then tip it.", "Last night's truck never got unloaded, because the tailgate won't lock. Have a look at the hook."], 8, 70],
	},
	"jam": {
		"stop": ["The packer won't start", ["The pump runs, but nothing happens when I push PACK. It worked fine when I parked it.", "Not a sound from the packer this morning. No smoke, no noise, nothing."], -4, -50],
		"low": ["The packer barely moves", ["The plate crawls, and the needle hardly comes up. No puddle under it that I can see.", "It takes forever to pack, and the pressure is way down."], 0, 20],
	},
}
const HOUSES := {"party": 6, "cleanout": 7, "moveout": 5}
const CAUSES := {"stop": "The red button was pushed in", "low": "The oil tank was low"}
## Only where the map gives every house a third cart.
const GREEN := {"green": ["Yard waste route", ["Green carts only: leaves, branches and clippings. A trash bag in one spoils the load.", "The yard waste still has to go out. Green carts only, and look under the lids."], 24, 300, 1, "Yard waste route"]}
const COST := {"near": [15, "Reached in while the plates were moving"], "under": [15, "Stood under the open tailgate"], "gate_drive": [8, "Drove with the tailgate up"], "wires": [10, "Raised the arms under wires"],
	"propane": [15, "A gas cylinder went through the packer"], "battery": [10, "A car battery went through the packer"], "paint": [8, "Paint went through the packer and onto the street"], "over": [5, "Drove over weight"], "burnt": [10, "The body burned out"], "spill": [0, ""], "jam": [0, ""], "fire": [0, ""]}
const FIRE_BILL := 350.0
const EMPTY := 60.0                  # kilograms: what sticks to the walls is no load
const PARTS := {"hose": ["Packer hose", 145, 1], "oil": ["Can of hydraulic oil", 62, 2], "oil_filter": ["Oil filter", 48, 1], "absorbent": ["Bag of absorbent", 14, 2], "air_fitting": ["Air fitting", 11, 3]}

var driving := "rearhog"             # the truck in use
var picked := false                  # by the player, for practice
var state := {}                      # kind: {"km", "wear", "loads", "rounds"}
var carts := 0                       # emptied since the first day
var tons := 0.0
var rounds := 0
var truck: TrashTruck
var repair: TruckRepair
var route: TrashRoute
var station: TransferStation
var panel: CabHelp
var mate := TrashMate.new()          # somebody else who works on this truck, or whose truck this player works on
var _rigs := {}
var _had := {}                       # kind -> the form it had last
var _last_at := Vector3.ZERO
var _station_tries := false
var _sink := 0.0
var _before := {}                    # the truck as it was when the job was taken


func _init() -> void:
	id = "sanitation"
	title = "Sanitation"
	icon = "cart"
	group = "Public works"
	company = "City Sanitation"
	blurb = "Garbage trucks, carts, sofas, and a packer that crushes it all."
	pitch = "You drive a garbage truck for the city. Pick one of four at the yard, work your route, load what can go in and tag what can't, run the packer, and tip the load at the transfer station. It breaks down like any machine, and then you fix it."
	home = Maps.at("dpw")
	levels = ["Helper", "Loader", "Driver", "Senior driver", "Route foreman"]
	parts = PARTS
	tools = ["Hands", "Soap bottle", "Gauge"]
	vehicle = "truck"
	opinion = "What the streets think of you"
	grant = "From the city for next week"
	guide = GUIDE
	pages = SanitationPages.new()
	helper = SanitationCoach.new()


func _wire() -> void:
	panel = CabHelp.new()
	panel.crew = self
	add_child(panel)
	mate.crew = self
	add_child(mate)
	game.main.premises.opened.connect(func(p: Premises.Place) -> void:
		if p.id == home and mine():
			_fill_yard())
	var hands := TrashHands.of(game.player)
	hands.tagged.connect(func(n: Node) -> void:
		if route:
			route.tagged(n)
			deed("tag"))
	GameState.deed.connect(func(what: String, _s: Variant, info: Variant) -> void:
		if not mine() or active.is_empty():
			return
		if what == "bump":
			blame(4 if float(info) < 6.0 else 8, "Hit something with the truck")
		elif what == "jam_cleared":
			deed("mended", "jam"))


func kinds() -> Dictionary:
	return KINDS if not (Maps.here().get("trash", {}).get("carts", []) as Array).has("green") else KINDS.merged(GREEN)


func forms() -> Dictionary:
	return FORMS


func form() -> String:
	return Forms.of(active, FORMS)


## The words for a cause in the report: a form can have another one than its kind.
func cause(k: String) -> String:
	return CAUSES.get(form(), super(k)) if k == active.get("kind", "") else super(k)


## The fault behind a call for a repair.
func trouble() -> String:
	return form() if active.kind == "jam" and form() != "" else str(active.kind)


## Stops on a round.
func _houses(j: Dictionary) -> int:
	return HOUSES.get(Forms.of(j, FORMS), SHAPE[j.kind][1])


## A fire is not on the list of work. It comes by itself on somebody's round.
func planned() -> Array:
	return ["hot"]


func alike(kind: String) -> Array:
	return REPAIRS.filter(func(k: String) -> bool: return not FIT.has(k) or truck.p.type in FIT[k]) if kind in REPAIRS else []


func tabs() -> Array:
	return ["Jobs", "Map", "Trucks", "Guide"] if practice else ["Jobs", "Map", "Trucks", "Parts", "Office", "Guide"]


# ---------------------------------------------------------------- the trucks

func may(kind: String) -> bool:
	return practice or level() >= int(FROM[kind])


func fits(kind: String, truck_kind: String) -> bool:
	return not FIT.has(kind) or TrashModels.SPEC[truck_kind].type in FIT[kind]


## Whether the truck in use can do the job in hand.
func suited() -> bool:
	return active.is_empty() or fits(active.kind, driving)


func outfit() -> void:
	if state.is_empty() or practice:
		for k: String in YARD:
			state[k] = {"km": 21000.0 + 9000.0 * YARD.find(k), "wear": [0.42, 0.18, 0.12, 0.10][YARD.find(k)], "loads": 0}
	if station == null:
		var lot := TransferStation.lot(GameState.map_id)
		if not lot.is_empty():
			station = TransferStation.build(game.main, lot)
			game.main.world.grass.bare.append(station.rect())
			_listen()
	drive_(driving)


## Changes the truck: the one in use goes and the other stands where it is put.
func drive_(kind: String, at: Array = []) -> void:
	var old := game.truck
	if old is TrashTruck and at.is_empty():
		at = [old.global_position, -old.global_basis.z]
	driving = kind
	truck = TrashTruck.make(kind, NUMBER[kind])
	truck.traffic = game.main.traffic
	truck.world = game.main.world
	game.add_child(truck)
	if not at.is_empty():
		truck.put(at[0], at[1])
	game.truck = truck
	GameState.truck = truck
	if is_instance_valid(old) and old != truck:
		old.set_cones(false)
		old.queue_free()
	if is_instance_valid(route):
		route.truck = truck
		truck.route_node = route
	if state[kind].has("rig"):
		truck.unpack(state[kind].rig)
	truck.wear = float(state[kind].wear)
	repair = TruckRepair.on(truck)
	repair.mended.connect(func(what: String) -> void:
		deed("mended", what)
		GameState.toast.emit({"slow": "New filter in. Run it once.", "hose": "New hose on. Open the valve and fill the tank.", "oil": "The tank is full.", "absorbent": "It soaks up the oil.", "latch": "The hook is clear. Bar away, tailgate down.", "stow": "The switch is clean.", "air": "The hiss has stopped. The needle climbs."}.get(what, "Fixed."), "good"))
	repair.careless.connect(func(n: int, text: String) -> void: blame(n, text))
	truck.trouble.connect(_trouble)
	truck.loaded.connect(_loaded)
	truck.carted.connect(func(c: TrashCart) -> void:
		carts += 1
		if route:
			route.took(c)
		deed("cart"))
	truck.tipped.connect(func(d: TrashDumpster) -> void:
		if route:
			route.took(d)
		deed("cart"))
	truck.dumped.connect(_dumped)
	# The box behind the cab, with what is needed on the road.
	var p := truck.p
	var side := -1.0 if p.type != "side" else 1.0
	var z := lerpf(float(p.axles[0]), float(p.axles[1]), 0.5) + (0.2 if p.type != "side" else 1.4)
	var s := Solid.new()
	s.box(Vector3(side * (float(p.w) - 0.22), 0.82, z), Vector3(0.22, 0.24, 0.48), "steel", 0.02)
	s.box(Vector3(side * (float(p.w) + 0.003), 0.90, z), Vector3(0.006, 0.02, 0.06), "black", 0.004)
	s.node(truck, 0.4)
	truck.bins.append(Usable.make(truck, Vector3(side * float(p.w), 0.85, z), Vector3(0.20, 0.62, 1.0), "Tool box", func() -> void: GameState.open_bins.emit(), "Open it"))
	if station:
		station.attach(truck)
	_last_at = Vector3.ZERO
	_fill_yard()


## Where a truck of the yard stands, and which way it faces.
func slot(kind: String) -> Array:
	var b := base()
	var at := b.at(37.5, 0.0, 4.0 + 4.9 * YARD.find(kind))
	return [at, Vector3.RIGHT]


func berth() -> Array:
	return slot(driving)


## Stands the trucks that are not in use in the yard.
func _fill_yard() -> void:
	var b := base()
	if b == null or not b.ready:
		return
	for k: String in YARD:
		if k == driving:
			if _rigs.has(k):
				_rigs[k].queue_free()
				_rigs.erase(k)
		elif not _rigs.has(k):
			_rigs[k] = _stand(k)


func _stand(kind: String) -> Node3D:
	var root := Node3D.new()
	b_add(root)
	var at := slot(kind)
	var y: float = game.main.world.ground(at[0], at[0].y, at[0].y + 3.0)
	root.global_transform = Transform3D(Basis.looking_at(at[1], Vector3.UP), Vector3(at[0].x, y, at[0].z))
	var rig := TrashRig.make(kind, Packer.new(kind), 0.72 if kind == "packmule" else 0.34)
	root.add_child(rig)
	var p: Dictionary = TrashModels.SPEC[kind]
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(p.w) * 2.0, 2.6, float(p.l) * 2.0)
	cs.shape = box
	cs.position.y = 1.75
	body.add_child(cs)
	root.add_child(body)
	var pl := TrashModels.places(p)
	Usable.make(root, Vector3(float(pl.side) * (float(pl.w) + 0.10), 1.55, float(pl.front) + 0.56), Vector3(0.14, 1.5, 0.95), "%s, truck %d" % [p.name, NUMBER[kind]], func() -> void: choose(kind), func() -> String: return "Take this truck" if may(kind) else "For a %s" % str(levels[FROM[kind]]).to_lower())
	return root


func b_add(n: Node3D) -> void:
	game.main.add_child(n)


## Takes another truck, at the yard. What is wrong comes back in words.
func choose(kind: String) -> String:
	var no := ""
	if kind == driving:
		no = "You already have that one."
	elif not may(kind):
		no = "You need to be a %s for that one." % str(levels[FROM[kind]]).to_lower()
	elif base() == null or base().gap(truck.global_position) > 15.0 or base().gap(game.player.global_position) > 15.0:
		no = "You swap trucks at the yard. Bring this one back first."
	elif not active.is_empty() and active.kind in REPAIRS:
		no = "Fix this one first."
	elif TrashHands.of(game.player).busy():
		no = "Your hands are full. Put down what you hold first."
	if no != "":
		GameState.toast.emit(no, "warn")
		return no
	keep()
	var old := driving
	if _rigs.has(kind):
		_rigs[kind].queue_free()
		_rigs.erase(kind)
	driving = kind
	picked = true
	drive_(kind, slot(kind))
	if not active.is_empty() and active.kind in ROUNDS + ["haul"]:
		_part_load()
	GameState.toast.emit("%s, truck %d. The %s stays in the yard." % [truck.p.name, NUMBER[kind], str(TrashModels.SPEC[old].name).get_slice(" ", 1)], "good")
	changed.emit()
	return ""


## Writes down what the truck in use has been through, and what is in it. It waits in the yard with its load until
## somebody takes it again, or the night shift empties it. For a save, a job that is not finished has not begun: the
## truck has the load it had before.
func keep(for_save := false) -> void:
	if truck and is_instance_valid(truck):
		state[driving].wear = truck.wear
		var r := truck.pack()
		if for_save and not active.is_empty() and _before.get("kind", "") == driving:
			for k: String in ["kg", "m3", "faults"]:
				r[k] = _before[k]
		state[driving].rig = r


# ---------------------------------------------------------------- finding work

func _find_place(j: Dictionary) -> void:
	# The arm takes carts and nothing else.
	Forms.deal(j, FORMS, _rng, _had, func(f: String) -> bool: return f != "moveout" or TrashModels.SPEC[driving].type != "side")
	if j.kind in REPAIRS or j.kind == "haul":
		var b := base()
		if b:
			j.at = b.at(31.0, 0.0, 60.0)
			j.spot = b.d.name
		return
	j.seed = _rng.randi()
	var r := TrashRoute.new()
	var type: String = TrashModels.SPEC[driving].type if fits(j.kind, driving) else TrashModels.SPEC[SHAPE[j.kind][2]].type
	j.type = type
	j.way = TrashRoute.WAY
	r.form = Forms.of(j, FORMS)
	if r.plan(game.main.world, base().at(27.0, 0.0, 60.0), j.kind, _houses(j), j.seed, type):
		j.at = r.start.at
		j.heading = r.start.heading
		var n := r.streets.size() - 1
		j.spot = r.streets[0] + ("" if n < 1 else " and %s more" % (["one", "two", "three", "four"][mini(n, 4) - 1]))
	r.free()


## What the crew is after now: the truck, the next stop, or the station.
func spot(j: Dictionary) -> Dictionary:
	if is_same(j, active) and not j.has("closing"):
		if not suited() and base():
			return {"name": "the yard, for another truck", "at": base().at(37.0, 0.0, 12.0)}
		match phase():
			"route":
				var s := route.next()
				if not s.is_empty():
					return {"name": s.address, "at": s.at}
			"station":
				if station:
					return {"name": TransferStation.title() + ", " + station.street, "at": station.place("gate").origin}
			"fire":
				return {"name": "a clear place, away from houses", "at": truck.global_position} if not active.info.has("dump") else {"name": "the burning load", "at": active.info.dump}
	return super(j)


## "yard", "route", "fire", "station" or "end".
func phase() -> String:
	if active.is_empty():
		return ""
	if active.kind in REPAIRS:
		return "yard"
	# With its tailgate loose it stays here until the hook is clear and the bar is off again.
	if active.info.has("broke") and active.kind == "haul" and not active.info.has("tons") and (truck.packer.faults.has("latch") or station and station.gross == 0.0 and not closed_up()):
		return "yard"
	if active.info.has("fire") and not active.info.has("fire_out"):
		return "fire"
	if route and not route.finished() and not active.info.has("fire"):
		return "station" if _on_the_way() else "route"
	if active.info.has("ticket") or active.info.has("fire"):
		return "end"
	return "station"


## The body is full before the round is over, or has been tipped and not been weighed out yet.
func _on_the_way() -> bool:
	return station != null and (truck.packer.full() > 0.96 or station.gross > 0.0 and station.on_floor >= 1.0)


## With the load on fire there is nowhere to be taken to.
func way_to(j: Dictionary) -> Vector3:
	return game.player.global_position if suited() and phase() == "fire" else super(j)


func go_to(j: Dictionary) -> void:
	if not suited():
		await game.visit(base(), true)
		return
	match phase():
		"route":
			var s := route.next()
			await game._travel(s.address, s.at, true, func() -> Array: return at_stop(s))
		"station":
			await game._travel(TransferStation.title(), station.global_position, true, func() -> Array:
				var q := station.place("gate")
				return [q.origin, -q.basis.z])
		"yard", "end": await game.visit(base(), true)


func at_stop(s: Dictionary) -> Array:
	if not s.up:
		route._raise(s)
	var q := route.stand(s, truck)
	q.at.y = game.main.world.ground(q.at, 0.0)
	return [q.at, q.heading]


func _set_the_scene() -> void:
	active.info = {}
	_before = truck.pack()
	_sink = 0.0
	TrashHands.of(game.player).strain = 0
	if practice and (not suited() or (not picked and SHAPE.has(active.kind) and SHAPE[active.kind][2] != driving)):
		var k: String = SHAPE[active.kind][2] if SHAPE.has(active.kind) else "sidekick"
		drive_(k, slot(k) if base() and base().gap(truck.global_position) < 15.0 else [])
		if active.has("type"):
			active.type = truck.p.type
	repair.bar = false
	truck.start_over()
	if station and active.kind == "haul":
		# Still on the scale from the last load: this one is weighed for itself. A round comes back to it later.
		station._done = false
	if active.kind in REPAIRS:
		repair.break_(trouble(), _rng.randi() % 50)
		active.info.cycles = truck.packer.cycles
		return
	_part_load()
	if active.kind == "haul":
		if form() == "latch":
			active.info.broke = "latch"
			repair.break_("latch")
		return
	route = TrashRoute.new()
	route.truck = truck
	route.planned = int(active.get("way", 1))
	route.form = form()
	game.main.add_child(route)
	truck.route_node = route
	if not route.plan(game.main.world, base().at(27.0, 0.0, 60.0), active.kind, _houses(active), active.seed, active.type):
		route.clear()
		route = null
		return
	route.stop_done.connect(func(s: Dictionary) -> void:
		var left := route.stops.size() - route.count("done") - route.count("missed")
		GameState.toast.emit("%s is done. %s" % [s.address, "%d to go." % left if left > 0 else _last_one()], "good"))
	if active.kind == "hot":
		active.info.hot = 2
	elif not practice:
		# A worn truck lets you down on the road now and then.
		if _rng.randf() < 0.10 + truck.wear * 0.5:
			active.info.breaks = [_rng.randi_range(2, 6), (["stow", "slow"] if truck.p.type == "side" else ["slow", "slow", "hose"])[_rng.randi() % (2 if truck.p.type == "side" else 3)]]
		if level() > 1 and active.kind == "trash" and truck.p.type == "rear" and _rng.randf() < 0.12:
			active.info.hot = _rng.randi_range(2, 5)


func _last_one() -> String:
	return "That was the last one." + ("" if phase() != "station" else " On to the transfer station.")


## What the round before has left in the body.
func _part_load() -> void:
	var k := truck.packer
	var f: float = SHAPE[active.kind][0]
	if k.full() < f:
		k.kg = float(k.spec.payload) * f * 0.97
		k.m3 = k.room() * f
	active.info.first = k.load_kg()


# ---------------------------------------------------------------- a job half done

func pack_job() -> Dictionary:
	if active.has("closing"):
		return {}
	var k := truck.packer
	var d := _as_it_stands()
	d.driving = driving
	d.truck = truck.pack()
	d.packer = Unfinished.props(k, ["gate", "eject", "stop", "key", "locked", "oil", "hot_oil", "air", "heat", "faults", "cycles", "mix", "auto_pack"])
	if k.faults.has("jam"):
		d.packer.merge(Unfinished.props(k, ["slide", "sweep", "ram"]))
	d.hopper = k.hopper.map(func(i: Dictionary) -> Array: return [i.kind, i.get("seed", 0), i.kg, i.need, i.s])
	d.repair = repair.kept()
	d.strain = TrashHands.of(game.player).strain
	d.pile = truck.pile_kept()
	if route:
		d.route = route.kept()
	if station:
		d.scale = Unfinished.props(station, ["gross", "on_floor", "_done"])
	return d


## The arm, the forks and the plates are at rest again, and what was on them is at the curb. What lay in the hopper lies
## there still, but not pressed yet.
func unpack_job(d: Dictionary) -> bool:
	if d.driving != driving or (route != null) != d.has("route"):
		return false
	if route and not route.keep(d.route):
		return false
	var k := truck.packer
	var lay := k.hopper.duplicate()
	k.hopper.clear()
	truck.rig.crush.clear()
	for i: Dictionary in lay:
		if is_instance_valid(i.node):
			i.node.queue_free()
	k.hopper_kg = 0.0
	truck.unpack(d.truck)
	for q: Array in d.hopper:
		var i := TrashItem.make(q[0], q[1], q[2])
		truck.get_parent().add_child(i)
		i.global_position = truck.to_global(truck.hopper_mid() - Vector3(0, 0.5, 0))
		truck.load_(i, q[4])
		k.hopper[-1].need = q[3]
	Unfinished.set_props(k, d.packer)
	repair.keep(d.repair)
	TrashHands.of(game.player).strain = d.strain
	if station and d.has("scale"):
		Unfinished.set_props(station, d.scale)
	truck.put_pile(d.get("pile", []))
	# Last, for the loading was not done twice.
	if not super(d):
		return false
	# The fire engine that was called sets out again.
	if active.info.get("burning", false) and active.info.has("called"):
		active.info.sent = game.fire.to_address(active.info.get("dump", truck.global_position))
	return true


func shared() -> Array:
	return mate.tables()


func scenery() -> Array:
	return ([route] if is_instance_valid(route) else []) + get_tree().get_nodes_in_group("trash_piles")


## Somebody else hauls to the transfer station: it has to stand here as well.
func look_on(_delta: float) -> void:
	if station == null and Party.who.values().any(func(w: Dictionary) -> bool: return w.trade == id):
		var lot := TransferStation.lot(GameState.map_id)
		if not lot.is_empty():
			station = TransferStation.build(game.main, lot)
			game.main.world.grass.bare.append(station.rect())
			_listen()


func _listen() -> void:
	station.ticket.connect(_ticket)
	station.weighed.connect(func(which: String, kg: float) -> void:
		if which == "in":
			GameState.toast.emit("Weighed in at %s lb. %s" % [Hud.money(TransferStation.pounds(kg)), "Go to a door, back in and tip." if truck.packer.load_kg() > EMPTY else "There's nothing in it to tip."], "good")
			deed("weighed"))
	station.spilled.connect(func(kg: float) -> void:
		if not active.is_empty() and kg > 0.0 and not active.info.get("burning", false):
			_gone()
			blame(8, "Tipped outside the building"))
	station.tipped.connect(func(_kg: float) -> void:
		if not active.is_empty() and station.gross == 0.0 and not active.info.get("burning", false) and not active.info.has("gone"):
			_gone()
			blame(6, "Tipped without weighing in"))


func _clear_the_scene() -> void:
	keep()
	if route:
		route.clear()
		route = null
	truck.route_node = null
	var k := truck.packer
	for f: String in k.faults.keys():
		if practice or active.kind in REPAIRS + ["haul"]:
			k.faults.erase(f)
	k.oil = maxf(k.oil, 0.9)
	k.heat = 0.0
	repair.shut = false
	repair.bar = false
	repair._puddle.visible = false
	k.stop = false
	if active.kind in ROUNDS and active.info.has("ticket"):
		rounds += 1
	for n in get_tree().get_nodes_in_group("trash_piles"):
		if station == null or not station.over_floor(n.global_position):
			n.queue_free()
	truck.leave_pile()


# ---------------------------------------------------------------- what happens on the round

func _trouble(what: String) -> void:
	if active.is_empty():
		return
	var c: Array = COST.get(what, [0, ""])
	if c[1] != "":
		blame(c[0], c[1])
	if what == "spill":
		deed("spill")
	if what == "fire" and not active.info.has("fire"):
		active.info.fire = minutes
		active.info.burning = true
		GameState.toast.emit("Stop packing. Drive to an open place, raise the tailgate and push the load out. Then call 911 from the tablet.", "danger")


func _loaded(_kind: String, _kg: float, from: Node) -> void:
	if route == null:
		return
	route.took(from)
	deed("load")
	if active.info.has("hot") and not active.info.has("lit") and route.count("done") >= int(active.info.hot) - 1:
		active.info.lit = true
		truck.packer.heat = 0.03


func _dumped(kg: float, at: Vector3) -> void:
	if active.is_empty() or not active.info.get("burning", false):
		if not active.is_empty() and kg > 0.0 and (station == null or not station.over_floor(at)) and station and station.to_local(at).length() > 90.0:
			_gone()
			blame(20, "Dumped the load in the street")
		return
	if active.info.has("dump"):
		return
	active.info.dump = at
	if not clear_place(at):
		blame(10, "Dumped a burning load too close to a house, a tree or wires")


## The load went where nobody can weigh it any more. The job goes on without a ticket for it.
func _gone() -> void:
	active.info.gone = true


## Nothing within reach of the flames: no house, no tree, nothing overhead.
func clear_place(at: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = 6.5
	s.height = 5.0
	q.shape = s
	q.collision_mask = 1
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 4.4, 0))
	for hit: Dictionary in truck.get_world_3d().direct_space_state.intersect_shape(q, 4):
		if hit.collider is StaticBody3D:
			return false
	return true


func call_911() -> void:
	if not active.info.has("dump"):
		blame(5, "Called for an engine with the fire still in the truck")
	active.info.called = minutes
	var at: Vector3 = active.info.get("dump", truck.global_position)
	active.info.sent = game.fire.to_address(at)
	GameState.toast.emit(Maps.yours("Engine") + " is on its way. Get the truck well clear of the pile.", "good")


func _ticket(t: Dictionary) -> void:
	tons += t.ton
	state[driving].loads += 1
	GameState.toast.emit("Ticket: %.1f tons. The city pays the station $%s." % [t.ton, Hud.money(t.ton * TransferStation.PER_TON)], "good")
	if active.is_empty() or not active.kind in ROUNDS + ["haul"]:
		return
	active.info.tons = active.info.get("tons", 0.0) + t.ton
	if route == null or route.finished():
		active.info.ticket = t


func _work(delta: float) -> void:
	if truck == null or not is_instance_valid(truck):
		return
	# The whole length of the truck, and a dumpster standing in the lane, are in the way of cars.
	var list: Array = game.main.traffic.obstacles
	for z: float in [-float(truck.p.l) + 0.6, float(truck.p.l) + 0.4]:
		list.append([truck.global_transform * Vector3(0, 0, z), 1.25, absf(truck.speed) < 0.3])
	if route:
		for s in route.stops:
			if s.up:
				for e: Dictionary in s.elems:
					if e.what == "dumpster" and is_instance_valid(e.node) and not e.node.ridden:
						list.append([e.node.global_position, 1.0, true])
	if _last_at != Vector3.ZERO:
		var went := truck.global_position.distance_to(_last_at)
		if went < 30.0:
			state[driving].km += went / 1000.0
			truck.wear = minf(1.0, truck.wear + went * 0.0000012)
	_last_at = truck.global_position
	if active.is_empty():
		return
	if active.info.has("breaks") and route and route.count("done") >= int(active.info.breaks[0]):
		var f: String = active.info.breaks[1]
		active.info.erase("breaks")
		active.info.broke = f
		repair.break_(f, _rng.randi() % 50)
		GameState.toast.emit({"slow": "The packer has gone slow and weak.", "hose": "Something let go under the truck. There's oil on the road.", "stow": "The dash says the arm is out. It isn't."}[f], "warn")
	if active.info.get("burning", false) and active.info.has("dump"):
		_burn(delta)


## The heap burns until there is water on it.
func _burn(delta: float) -> void:
	var at: Vector3 = active.info.dump
	if not active.info.has("called"):
		return
	var there: bool = game.fire.at_door() if active.info.get("sent", false) else minutes - float(active.info.called) > 0.8
	if not there and minutes - float(active.info.called) > 3.0:
		there = true
	if not there:
		return
	_sink += delta
	if fmod(_sink, 1.0) < delta:
		TrashFx.burst(game.main, at + Vector3(0, 0.8, 0), "dust", 12, 1.2, Vector3(1.4, 0.4, 1.4), 3.0)
	for n in get_tree().get_nodes_in_group("trash_piles"):
		if n.global_position.distance_to(at) < 6.0:
			n.set_instance_shader_parameter("burn", clampf(1.0 - _sink / 14.0, 0.0, 1.0))
	if _sink > 14.0:
		_sink = 0.0
		active.info.fire_out = true
		active.info.burning = false
		game.fire.leave()
		GameState.toast.emit("It's out. A loader is coming for what's left, and the night crew will finish the route.", "good")


func _look() -> void:
	# With nothing left in the truck there is nothing to weigh: it was all tipped on the way, or it lies in a street.
	var info: Dictionary = active.info
	if (info.has("tons") or info.has("gone")) and not info.has("ticket") and not info.has("fire") and (route == null or route.finished()) and truck.packer.load_kg() < EMPTY and not _on_the_way():
		info.ticket = {"ton": 0.0}
	if route == null:
		return
	# Loose rubbish that the truck has driven away from.
	for i: TrashItem in route.get_children().filter(func(n: Node) -> bool: return n is TrashItem and not n.has_meta("elem") and not n.has_meta("left")):
		if i.global_position.distance_to(truck.global_position) > 45.0 and i.global_position.distance_to(game.player.global_position) > 45.0:
			i.set_meta("left", true)
			deed("left", i.kind)


## Gives up on the stop the crew is at.
func skip() -> void:
	var s := route.next()
	if s.is_empty():
		return
	s.missed = true
	GameState.toast.emit("%s is marked as missed. %s" % [s.address, "You can still go back for it." if not route.finished() else _last_one()], "warn")


# ---------------------------------------------------------------- the job page and the card

func actions(_j: Dictionary) -> Array:
	var out := []
	if active.info.get("burning", false) and not active.info.has("called"):
		out.append(["Call 911: load on fire", func() -> void:
			call_911()
			pages.again(), true])
	if phase() == "route" and suited():
		out.append(["Leave this stop out", func() -> void:
			skip()
			pages.again()])
	return out


func closed_up() -> bool:
	var k := truck.packer
	return k.gate <= 0.01 and k.locked and not repair.bar


func checks() -> Array:
	var k := truck.packer
	var i: Dictionary = active.info
	if active.kind in REPAIRS:
		var out := [["Fault fixed", not k.faults.has(trouble())] if trouble() != "stop" else ["Red button out", not k.stop]]
		if trouble() == "low":
			out = [["Oil in the tank", k.oil > 0.8]]
		match active.kind:
			"jam", "slow": out.append(["Run once: one whole cycle", k.cycles > int(i.cycles) and not k.faults.has(trouble())])
			"hose":
				out.append(["Oil in the tank, valve open", k.oil > 0.8 and not repair.shut])
				out.append(["Oil on the ground soaked up", repair.soaked])
				out.append(["Run once: one whole cycle", k.cycles > int(i.cycles) and not k.faults.has("hose")])
			"air": out.append(["Air above 100 psi", k.air > 100.0])
		out.append(["Tailgate down and locked", closed_up()])
		out.append(["Pump off", not k.pto])
		return out
	if i.has("fire"):
		return [["Load pushed out in a clear place", i.has("dump")], ["911 called", i.has("called")], ["Fire out", i.has("fire_out")], ["Tailgate down and locked", closed_up()]]
	var out := []
	if not suited():
		out.append(["A truck that can do this: %s" % " or ".join(YARD.filter(func(q: String) -> bool: return fits(active.kind, q)).map(func(q: String) -> String: return str(TrashModels.SPEC[q].name).get_slice(" ", 1))), false])
	if active.kind == "haul" and i.has("broke"):
		out.append(["Tailgate hook clear", not k.faults.has("latch")])
	if route:
		out.append(["Stops worked: %d of %d" % [route.count("done") + route.count("missed"), route.stops.size()], route.finished()])
	out.append(["Load weighed and tipped" if not i.has("gone") else "Truck empty", i.has("ticket")])
	out.append(["Tailgate down and locked", closed_up()])
	return out


func card_line(_j: Dictionary) -> String:
	var k := truck.packer
	return "Truck %d: %d%% full, %.1f tons on board%s" % [NUMBER[driving], int(minf(1.0, k.full()) * 100.0), k.load_kg() / 907.0, ", OVER WEIGHT" if k.overweight() else ""]


func hints() -> Array:
	var h := TrashHands.of(game.player)
	if h.cart:
		return [[Keys.title("use"), "let go"], [Keys.title("mop"), "tip it by hand"]]
	if h.item:
		return [[Keys.title("use"), "throw"], [Keys.title("next_key"), "put down"]]
	if h.aimed() is TrashCart:
		return [[Keys.title("mop"), "lid"], [Keys.title("work"), "hold: tag it"]]
	if h.aimed() is TrashItem:
		return [[Keys.title("work"), "hold: tag it"]]
	return [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("coach"), "walk me through"], [Keys.title("torch"), "light"]]


func marks() -> Array:
	var out := []
	if base():
		out.append([base().at(27.0, 0.0, 32.0), "Public Works Yard", Color("3a7a4a"), "Y"])
	if station:
		out.append([station.global_position, TransferStation.title(), Color("3a7a4a"), "T"])
	if route:
		for s in route.stops:
			out.append([s.at, "", Color("5a6a60") if s.done else (Color("c04030") if s.missed else Color("e0a020")), "ring" if s.done else ("!" if s.missed else "")])
	return out


# ---------------------------------------------------------------- the marks

func _craft(notes: Array) -> int:
	var n := 40
	if active.kind in REPAIRS or route == null:
		return n
	var missed := 0
	var wrong := 0
	var good := 0
	var other := 0
	var late := 0
	for s in route.stops:
		if active.info.has("fire") and not s.done:
			continue
		if s.missed:
			missed += 1
		for e: Dictionary in s.elems:
			if e.want == "tag" and e.got == "take":
				if e.get("late", false):
					late += 1
				else:
					wrong += 1
			elif e.want == "take" and e.got == "tag":
				good += 1
			elif e.want == "leave" and e.got == "take":
				other += 1
	for q: Array in [[missed, 5, "%d stop%s missed"], [wrong, 6, "%d item%s went in that should have been tagged"], [late, 2, "%d cart%s tagged only after it was tipped"], [good, 4, "%d thing%s tagged that should have been loaded"], [other, 5, "%d cart%s emptied for the wrong truck"], [did("left"), 2, "%d item%s left lying in the street"], [did("spill"), 1, "%d spill%s beside the truck"]]:
		if q[0] > 0:
			var off := mini(20, int(q[0]) * int(q[1]))
			n -= off
			notes.append([-off, q[2] % [q[0], "" if q[0] == 1 else "s"]])
	var h := TrashHands.of(game.player)
	if h.strain > 3 and active.kind != "bulky":
		n -= 4
		notes.append([-4, "Lifted too much alone. Drag it, or use the tipper"])
	h.strain = 0
	if active.info.has("ticket"):
		notes.append([0, "%.1f tons weighed in, %d carts and items loaded" % [active.info.get("tons", 0.0), did("cart") + did("load")]])
	if active.info.has("broke") and did("mended") > 0:
		notes.append([0, "Fixed the truck on the road"])
	return maxi(0, n)


func close(said: String) -> Dictionary:
	active.closing = true
	return super(said)


func _book(said: String, total: int, stars: int, notes: Array, _bill := 0.0) -> Dictionary:
	var burned: bool = active.info.has("fire")
	if burned:
		notes.append([0, "The city bills you $%d for the engine and the cleanup" % int(FIRE_BILL)])
	return super(said, total, stars, notes, FIRE_BILL if burned else 0.0)


func save() -> void:
	keep(true)
	super()


func _more() -> Dictionary:
	return {"driving": driving, "trucks": state, "carts": carts, "tons": tons, "rounds": rounds}


func _bring_back(d: Dictionary) -> void:
	carts = int(d.get("carts", 0))
	tons = float(d.get("tons", 0.0))
	rounds = int(d.get("rounds", 0))
	var was: Dictionary = d.get("trucks", {})
	for k: String in was:
		if state.has(k):
			state[k] = {"km": float(was[k].km), "wear": float(was[k].wear), "loads": int(was[k].get("loads", 0))}
			if was[k].get("rig") is Dictionary:
				state[k].rig = was[k].rig
	var want: String = d.get("driving", "rearhog" if not d.is_empty() else driving)
	if want in YARD and truck and want != driving:
		drive_(want)
	elif truck:
		if state[driving].has("rig"):
			truck.unpack(state[driving].rig)
		truck.wear = float(state[driving].wear)


## A night in the workshop: washed and greased.
func morning() -> void:
	super()
	for k: String in state:
		state[k].wear = maxf(0.05, float(state[k].wear) - 0.06)
		if state[k].has("rig"):
			state[k].rig.merge({"fuel": 1.0, "kg": 0.0, "m3": 0.0}, true)
	truck.wear = float(state[driving].wear)
	if active.is_empty():
		truck.packer.kg = 0.0
		truck.packer.m3 = 0.0


const GUIDE := [
	["Stuck?", """Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone."""],
	["The route", """1. Take a job, and a truck that can do it. The trucks are parked behind the shop.
2. Drive to the first stop. {map} shows them all. Stop with the hopper just past the cart.
3. Load what can go in. Put the cart back by the curb, on its wheels, clear of the driveway.
4. Pack before the hopper overflows. The truck with the arm sweeps its own hopper.
5. After the last stop, or when the body is full: transfer station. Weigh in, tip inside, close up, weigh out.
6. File the report."""],
	["Carts and hands", """- {use} takes a cart by its handle. {use} again lets go.
- {mop} opens the lid. Look before you tip.
- Point at the tipper with the cart in your hands and press {use}: it hooks on, goes up, and comes back down on its own. Take the cart back to the curb.
- Bags and boxes: {use} picks up, {use} again throws. {next_key} puts down. Over 57 lb you drag it.
- Hold {work} on a cart or an item to tie a tag on it."""],
	["What can't go in", """- Propane tanks burst when they're crushed. Car batteries burn. Wet paint runs out all over the street. Screens go to the city's electronics day.
- Bags in a recycling cart spoil the load.
- Furniture, mattresses, fridges and washers need the orange sticker.
Tag it, leave it, go on. A blue cart on a trash day belongs to the next truck."""],
	["The packer", """- Pump on ({trash_pto} in the cab, the blue button at the back), then PACK. The lower plate swings out, the upper one comes down, the lower one sweeps in, and together they lift it all into the body.
- Never reach in while the plates move. The red button stops everything.
- Want to see it crush? Press {trash_watch} by the truck to watch from a safe spot. In the cab, the hopper camera comes up while you pack.
- Sofas, fridges and tires spring back. Give them a second cycle.
- If the needle is at the top and nothing moves, something is wedged. REVERSE, then STOP, then clear it with your hands from the sill."""],
	["Arm and forks", """- The arm works on the curb side. Stop with the cart level with it, a good three feet away. Out, close the belts, in a little, up. Down again, open, in. The truck won't drive with the arm out.
- Front loader: forks level at the pockets, creep in straight, arms up. Look for wires first. Don't shake it: at the top, tip the forks back and it empties."""],
	["Transfer station", """- Stop on the scale, all wheels on it, until it beeps and the light is green.
- Drive around and back in at a free door. The spotter waves you in.
- Tailgate key, tailgate up, blade out until the body is empty. Pull forward a little as it falls.
- Blade in, tailgate down, wait for the lock. Then go over the scale again, facing out."""],
	["Smoke from the hopper", """Hot ashes and batteries start fires, and the packer fans them.
1. Stop packing.
2. Drive to an open place: no houses, no trees, no wires.
3. Tailgate up, push the load out.
4. Call 911 from the tablet, and pull the truck well away.
A burning pile on the road is a bad day. A burning truck is a worse one."""],
	["Two on one truck", """When you play together, walk up to your partner's truck at one of their stops.
- {use} on a cart rolls it to the tipper and sends it up. {use} on a bag throws it in.
- {work} on a cart looks under the lid, and {work} again ties a tag on it.
- {use} on an empty cart takes it back to the curb.
The driver keeps the pump on, runs the packer and moves the truck. The round and its marks are the driver's."""],
	["When it breaks", """- Pump off and key out before you lay a hand on it.
- Tailgate up: safety bar under it, always.
- Burst hose: pump off, valve at the tank shut, absorbent on the oil, new hose, valve open, fill up, try it.
- Nothing at all when you push PACK: look at the red button first. Somebody may have left it in.
- Slow and weak: look at the needle on the oil filter, and at the level in the tank.
- Air falls: spray the fittings with soap. The one that bubbles is leaking.
- ARM OUT with the arm in: wipe its switch."""],
]
