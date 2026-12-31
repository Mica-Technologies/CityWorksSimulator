class_name TowTrade
extends Crew
## The recovery operator: works for a towing company that is on the city police's rotation. Dispatch calls when a crash
## has to come off the road, a car stands where it may not, or somebody's car has let them down. The crash is one that
## the city's own physics had, and the cars are the same bodies: they roll, drag and slide as their wheels allow.

const KINDS := {
	"crash": ["Crash to clear", ["Rear-ender at the light. One drove off, the other isn't going anywhere.", "One car left in the lane, leaking. Traffic is stacking up behind it."], 34, 340, 0, "Crash to clear"],
	"battery": ["Car won't start", ["It just clicks. I'm late, I'm in the way, and people keep honking.", "I left the lights on, or something. It's dead."], 20, 150, 0, "Dead battery"],
	"flat": ["Flat tire", ["I heard a bang and pulled over. I have a spare, I just can't get the wheel off.", "Hit a pothole. The tire is done."], 20, 160, 0, "Flat tire"],
	"illegal": ["Car on a hydrant", ["Officer wants it gone. It's parked right on the hydrant, nobody around.", "Fire department called it in. There's a car on their hydrant."], 32, 240, 0, "Car on a hydrant"],
	"fuel": ["Car won't start", ["It coughed and quit. Now it only cranks.", "It ran fine all day, then it just rolled to a stop."], 20, 140, 1, "Out of gas"],
	"starter": ["Car won't start", ["I turn the key and get one clunk. That's all.", "It was fine this morning. Now nothing happens."], 34, 260, 1, "Bad starter"],
	"lockout": ["Keys locked in the car", ["I can see my keys. They're on the seat. The doors are locked.", "I shut the door and heard it lock. My phone's in there too. I'm borrowing this one."], 16, 120, 1, "Keys locked in the car"],
	"bike": ["Car in the bike lane", ["It's been in the bike lane since last night. Riders are going out into traffic.", "Third complaint today. Same car, same bike lane."], 32, 240, 1, "Car in the bike lane"],
	"blocking": ["Car in the way", ["Sweeper can't get past it, and the owner's nowhere to be found.", "It has a ticket on the windshield and it's still sitting there. They want it gone."], 32, 240, 0, "Car in the way"],
	"stuck": ["Stuck in the mud", ["I pulled over to let somebody by and went right off the edge.", "The wheels just spin. The more I try, the deeper it goes."], 24, 230, 1, "Stuck in the mud"],
	"rollover": ["Car on its side", ["Single car, on its side off the road. Driver walked away.", "It's lying on its side in the grass. Nobody hurt, thank God."], 40, 430, 2, "Car on its side"],
	"crash2": ["Two cars to clear", ["Rear-ender, and neither one drives. Bring the flatbed, you'll need both ends of it.", "Two cars to come in, one truck. Lane's closed until you're done."], 48, 560, 2, "Two cars to clear"],
	"pole": ["Car against a signal pole", ["It's up against the signal pole and the pole is cracked. Wires may be live. Talk to the signal shop first.", "Car hit the signal pole. Don't touch it until the signal shop says the power's off."], 38, 420, 3, "Car against a signal pole"],
}
const PARTS := {"absorb": ["Bag of absorbent", 14, 6], "gas": ["Two gallons of gas", 9, 4]}
const LOT := 8                       # stalls along the back fence
const NAMES := ["R. Pellworth", "D. Quillan", "M. Ostrander", "J. Tamblyn", "S. Okereke-Lund", "A. Brisbois", "T. Vandergrift", "L. Castellane", "K. Ferrow", "N. Halvorsen-Pike", "P. Dunmarsh", "E. Yarrowby"]
const COLOURS := ["silver", "white", "gray", "black", "black", "black", "charcoal", "charcoal", "gray", "silver", "silver", "red", "red", "blue", "blue", "green", "tan", "brown"]
const FIX := ["battery", "fuel", "flat", "lockout"]

var truck: TowTruck
var hands: TowHands
var zone: TowZone
var cases: Array[Casualty] = []
var papers := {}                     # casualty -> {plate, vin, seen, goal, colour, eye}
var mess: TowMess
var person: Node3D                   # whoever called
var event := {}                      # the crash, while its cars are being cleared
var lot: Array = []                  # what stands in the impound lot
var towed := 0
var released := 0
var helped := 0
var _scene: Node3D
var _lot_root: Node3D
var _lot_key := ""
var _wait := 0.0
var _touched := {}
var _again := false                  # the job comes back from a save: its cars are not left to chance


func _init() -> void:
	id = "tow"
	group = "Public works"
	title = "Recovery operator"
	icon = "hook"
	company = Maps.agency("tow", "Towing company")
	blurb = "Clear crashes, help stranded drivers and run the impound lot."
	pitch = "You drive for a towing company on the police rotation. Winch wrecked cars onto the flatbed, strap them down and get the lane open. Jump dead batteries, change tires, pull cars out of the mud, tow the one on the hydrant, and look after the impound lot."
	home = Maps.at("tow")
	levels = ["Driver's helper", "Tow operator", "Recovery operator", "Heavy operator", "Lead operator"]
	parts = PARTS
	tools = ["Hands", "Keys", "Meter"]
	vehicle = "truck"
	opinion = "What the police and drivers think of you"
	grant = "From the police rotation for next week"
	idle_reading = "-- V"
	guide = GUIDE
	pages = TowPages.new()
	helper = TowCoach.new()


func _wire() -> void:
	hands = TowHands.of(game.player)
	hands.worked.connect(_worked)
	hands.clicked.connect(_clicked)
	hands.dropped.connect(func(what: String) -> void:
		if what == "hook" and truck:
			truck.winch.home())
	GameState.deed.connect(func(what: String, _s: Variant, info: Variant) -> void:
		if mine() and what == "bump":
			blame(4 if float(info) < 6.0 else 8, "Hit something with the truck"))


func kinds() -> Dictionary:
	return KINDS


## Three things keep a car from starting, and the caller cannot tell which.
func alike(kind: String) -> Array:
	return ["battery", "fuel", "starter"] if kind in ["battery", "fuel", "starter"] else []


func urgent() -> Array:
	return ["crash"]


func tabs() -> Array:
	return ["Jobs", "Map", "Impound", "Guide"] if practice else ["Jobs", "Map", "Impound", "Parts", "Office", "Guide"]


# ---------------------------------------------------------------- the truck

func outfit() -> void:
	_take_truck("flatbed")
	_window()


func _take_truck(sort: String) -> void:
	var old := game.truck
	truck = TowTruck.make(sort)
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
	truck.careless.connect(func(points: int, text: String) -> void: blame(points, text))
	truck.moved.connect(_lever)
	truck.held_up.connect(func(text: String) -> void: GameState.toast.emit(text, "warn"))
	truck.winch.stalled.connect(func() -> void:
		if not active.is_empty():
			active.info.stalls = int(active.info.get("stalls", 0)) + 1
		GameState.toast.emit("The winch is stalled. Something is holding the car." if active.is_empty() or int(active.info.stalls) < STALLS else "It won't come. Let some rope out and line it up, or call the yard for a hand on the Jobs page.", "warn"))


func berth() -> Array:
	var b := base()
	if b == null:
		return []
	# With a car to unload, behind the shop, its tail to the open yard. Otherwise nose out on the drive.
	return [b.at(12.4, 0.0, 14.0), Vector3.LEFT] if truck and not truck.cargo.is_empty() else [b.at(33.0, 0.0, 40.0), Vector3.BACK]


func at_yard(p: Vector3) -> bool:
	var b := base()
	if b == null:
		return false
	var q := p - b.at(0, 0, 0)
	return q.x > -2.0 and q.x < 40.0 and q.z > -2.0 and q.z < 68.0


## Whether a car has been brought in: it stands in the yard, or behind a truck that does. Nobody is that strict about the gate.
func brought(c: Casualty) -> bool:
	return at_yard(c.car.global_position) or at_yard(truck.global_position) and active.info.has("cleared") and c.car.global_position.distance_to(truck.global_position) < 24.0


const STALLS := 2                    # so often, and it is no use pulling any longer

## The car that cannot be got any farther with what is on the truck: it lies over where it should stand, or the winch
## does not move it. Null when there is none.
func hopeless() -> Casualty:
	if active.is_empty() or at_yard(truck.global_position):
		return null
	var w := truck.winch
	for c in cases:
		if not is_instance_valid(c) or c.where != "road":
			continue
		if c.over() and (c.still() or c.car.global_basis.y.y < 0.35):
			if active.kind != "rollover" or active.info.has("righted") or w.on == c and w.out < 0.9:
				return c
		elif w.on == c and (int(active.info.get("stalls", 0)) >= STALLS or truck.snag == c or truck.beside(c)):
			return c
	return null


## The cars of a parking officer's block that stand in a strip: along `at` from `lo` to `hi` ahead of it, `wide` to each side.
## They have plates and tickets and stay where they are, so nobody can be asked to move them. The one towed here is not meant.
func _officers_in(at: Transform3D, lo: float, hi: float, wide: float) -> Array:
	var out := []
	for beat: Dictionary in game.enforcement.street.beats.values():
		for row: Array in beat.cars:
			var p := at.affine_inverse() * (row[CurbStreet.AT] as Vector3)
			var half: float = Vehicles.LENGTH[row[CurbStreet.KIND]] / 2.0
			if absf(p.x) < wide and -p.z + half > lo and -p.z - half < hi and absf(p.y) < 3.0 and row[CurbStreet.PLATE] != active.get("car", {}).get("plate", ""):
				out.append(row)
	return out


## Whether a car cannot come out the way it points, because one that stays is parked ahead of it, where the truck and the
## rope would have to be.
func boxed_in(c: Casualty) -> bool:
	return c.where == "road" and not c.over() and not _officers_in(c.car.global_transform, c.half(), c.half() + 16.0, 2.1).is_empty()


## Whether the truck stands where a car like that can be rolled out behind it.
func room_behind(c: Casualty) -> bool:
	return c.car.global_position.distance_to(truck.global_position) < 24.0 and _officers_in(_behind(c), -c.half(), c.half(), 1.95).is_empty()


## The place on the road behind the truck from where a car can be taken.
func _behind(c: Casualty) -> Transform3D:
	var tail := truck.to_local(truck.bed.to_global(Vector3(0, 0, TowModels.LONG)) if truck.sort == "flatbed" else truck.bar().origin).z
	var z := maxf(TowCoach.NEAREST, tail + 1.5) + 0.3 + c.half()
	while cases.any(func(o: Casualty) -> bool: return o != c and is_instance_valid(o) and o.car.global_position.distance_to(truck.to_global(Vector3(0, 0, z))) < o.half() + c.half() + 0.8) and z < 40.0:
		z += 1.0
	var ends: Array[Vector3] = []
	for e: float in [-1.0, 1.0]:
		var p := truck.to_global(Vector3(0, 0, z + e * c.half() * 0.6))
		p.y = game.main.world.ground(p, p.y - 2.0, p.y + 2.0)
		ends.append(p)
	return Transform3D(Basis.looking_at((ends[0] - ends[1]).normalized(), Vector3.UP), (ends[0] + ends[1]) / 2.0)


## Somebody from the yard comes by and sets it on its wheels behind the truck, where the job goes on.
func lend_a_hand() -> void:
	var c := hopeless()
	var boxed := false
	if c == null and not cases.is_empty() and is_instance_valid(first()) and boxed_in(first()):
		c = first()
		boxed = true
		if not room_behind(c):
			GameState.toast.emit("Stop in the lane next to it first, a little ahead, so there's room behind the truck.", "warn")
			return
	if c == null:
		return
	if hands.held == "hook":
		hands.give()
	truck.let_go()
	truck.winch.home()
	var to := _behind(c)
	var mid := to.origin
	_drive_off(mid)
	_clear_between(mid, truck.global_position)
	truck.snag = null
	c.car.freeze = true
	c.car.global_transform = Transform3D(to.basis, mid + Vector3(0, 0.05, 0))
	c.car.linear_velocity = Vector3.ZERO
	c.car.angular_velocity = Vector3.ZERO
	c.bog = 0.0
	c.wake()
	if game.player.global_position.distance_to(mid) < c.half() + 1.0:
		game.player.global_position = truck.to_global(Vector3(2.6, 0.3, 1.0))
	active.info.erase("stalls")
	if boxed:
		# Nobody could have done that alone.
		GameState.toast.emit("Two people from the yard rolled the car out on dollies. It's behind your truck. Take it from there.", "good")
	else:
		blame(8, "Needed a hand from the yard")
		GameState.toast.emit("Two people from the yard set the car on its wheels behind your truck. Take it from there.", "good")
	pages.again()


func actions(j: Dictionary) -> Array:
	var out := []
	if is_same(j, active) and (hopeless() != null or ready_() and not cases.is_empty() and is_instance_valid(first()) and boxed_in(first())):
		out.append(["Call the yard for a hand", lend_a_hand, true])
	if loaded() and not at_yard(truck.global_position):
		var in_ := _yard_way("Take it to the yard")
		out.append([in_.text, in_.act, true])
	if j.kind == "pole" and not j.info.get("clear", false):
		out.append(["Call the signal shop", call_signals, true])
	if wrong_truck() and not at_yard(truck.global_position):
		var back := _yard_way("Go back for the flatbed")
		out.append([back.text, back.act, true])
	if at_yard(truck.global_position) and truck.cargo.is_empty() and (truck.sort == "wrecker" or j.kind != "crash2"):
		out.append(["Take the %s instead" % ("wrecker" if truck.sort == "flatbed" else "flatbed"), swap])
	return out


## Two cars at once take both ends of the flatbed. The wrecker has room for one.
func wrong_truck() -> bool:
	return not active.is_empty() and active.kind == "crash2" and truck.sort != "flatbed" and not active.info.has("cleared")


## The other truck comes out of the bay.
func swap() -> void:
	if game.player.truck:
		truck.get_out()
	if hands.held != "":
		GameState.toast.emit("Put away what you're holding first.", "warn")
		return
	_take_truck("wrecker" if truck.sort == "flatbed" else "flatbed")
	for c in cases:
		truck.know(c)
	# What stands in the street already is not on this truck as well.
	if zone:
		for n: Node3D in zone._all():
			truck.take_out(n.get_meta("kind"), true)
	truck._show.vest.visible = not hands.vest
	GameState.toast.emit("You have the %s now." % truck.sort, "good")
	pages.again()


func _yard_way(text: String) -> Dictionary:
	return game.skips.way(text, base().at(base().d.size[0] / 2.0, 0.0, base().d.size[1] / 2.0), to_yard)


func to_yard() -> void:
	game.windows.close()
	await game.visit(base(), true)


## Everything that has to come in is on the truck.
func loaded() -> bool:
	var n := 0
	for c in cases:
		if papers[c].goal == "tow":
			n += 1
			if c.where == "road":
				return false
	return n > 0


func strapped() -> bool:
	return cases.all(func(c: Casualty) -> bool: return c.where != "bed" or c.tight() == 4)


# ---------------------------------------------------------------- finding work

func _edges(classes: Array, long: float, rural := false, far := 2300.0) -> Array:
	var home_: Vector3 = base().at(16.0, 0.0, 30.0) if base() else Vector3.ZERO
	var out := []
	var net: Dictionary = game.main.world.net
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if not e.cls in classes or float(e.len) < long or (e.d == "rural") != rural or e.get("oneway", false):
			continue
		var p: Array = TrashRoute.on(e, float(e.len) / 2.0)
		if Vector2(p[0].x - home_.x, p[0].y - home_.z).length() < far:
			out.append(i)
	return out


## How far along a street a place is, and how far to the right of its middle.
static func along(e: Dictionary, at: Vector3) -> Vector2:
	var p := Vector2(at.x, at.z)
	var best := Vector2.ZERO
	var near := 1e9
	var s := 0.0
	for i in e.pts.size() / 2 - 1:
		var a := Vector2(e.pts[i * 2], e.pts[i * 2 + 1])
		var b := Vector2(e.pts[i * 2 + 2], e.pts[i * 2 + 3])
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := (b - a).normalized()
		if q.distance_to(p) < near:
			near = q.distance_to(p)
			best = Vector2(s + a.distance_to(q), (p - q).dot(Vector2(-d.y, d.x)))
		s += a.distance_to(b)
	return best


func _straight(e: Dictionary, s: float, side: float) -> bool:
	return WorkZone.heading(e, s - 14.0 * side).dot(WorkZone.heading(e, s + 24.0 * side)) > 0.985


func _put(j: Dictionary, i: int, side: float, s: float) -> void:
	var e: Dictionary = game.main.world.net.edges[i]
	j.edge = i
	j.side = side
	j.s = s
	var p: Array = TrashRoute.on(e, s)
	j.at = Vector3(p[0].x, 0, p[0].y)
	j.spot = e.name


func _find_place(j: Dictionary) -> void:
	j.seed = _rng.randi() % 100000
	match j.kind:
		"crash", "crash2", "pole": _find_signal(j)
		"illegal": _find_hydrant(j)
		_:
			var rural: bool = j.kind in ["stuck", "rollover"]
			var on: Array = ["collector", "minor", "major", "local"] if rural else (["collector", "minor", "industrial", "local"])
			var list := _edges(on, 110.0, rural, 4200.0 if rural else 2300.0)
			if j.kind == "bike":
				list = _edges(["minor", "collector"], 110.0).filter(func(i: int) -> bool: return game.main.world.net.edges[i].get("bike", {}).get("k", "") in ["lane", "buffered"])
			for t in 24:
				if list.is_empty():
					return
				var i: int = list[_rng.randi() % list.size()]
				var e: Dictionary = game.main.world.net.edges[i]
				var side := 1.0 if _rng.randf() < 0.5 else -1.0
				var u := _rng.randf_range(42.0, float(e.len) - 42.0)
				if _straight(e, u, side):
					_put(j, i, side, u)
					return


# ---------------------------------------------------------------- calls from other trades, see TowService.request_car

## Another player has sent for a car to be towed. `caller` is [who, their number for it].
func called(car: Dictionary, caller: Array) -> void:
	if open.any(func(j: Dictionary) -> bool: return j.get("caller", []) == caller) or active.get("caller", []) == caller:
		return
	var j := job_for(car)
	if j.is_empty():
		game.tow_service._say(caller[0], caller[1], "no")
		return
	j.caller = caller
	open.push_front(j)
	ring(j)
	changed.emit()


## They do not need it any more, or have waited too long.
func called_off(caller: Array) -> void:
	var was := open.size()
	open.assign(open.filter(func(j: Dictionary) -> bool: return j.get("caller", []) != caller))
	if open.size() < was:
		GameState.toast.emit("A tow call was taken care of without you.", "info")
		changed.emit()


## A job for one car that stands on some street, or {} where there is no street near it.
func job_for(car: Dictionary) -> Dictionary:
	var net: Dictionary = game.main.world.net
	var best := -1
	var near := 16.0
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		var q := along(e, car.at)
		var p: Array = TrashRoute.on(e, clampf(q.x, 0.0, float(e.len)))
		var d := Vector2(p[0].x - car.at.x, p[0].y - car.at.z).length()
		if d < near:
			near = d
			best = i
	if best < 0:
		return {}
	var e: Dictionary = net.edges[best]
	var q := along(e, car.at)
	var j := make("blocking")
	j.erase("hydrant")
	_put(j, best, 1.0 if q.y >= 0.0 else -1.0, clampf(q.x, 8.0, float(e.len) - 8.0))
	j.car = car.duplicate()
	if car.why != "":
		j.text = car.why.trim_suffix(".") + "."
	return j


## Whether the car of this job points against the traffic on its side of the street.
func backward() -> bool:
	return active.has("car") and (active.car.way as Vector3).dot(ahead_()) < 0.0


## How the call is getting on, for whoever made it.
func _tell_caller(state: String) -> void:
	if active.has("caller") and active.info.get("told", "") != state:
		active.info.told = state
		game.tow_service._say(int(active.caller[0]), int(active.caller[1]), state)


func _find_signal(j: Dictionary) -> void:
	var home_: Vector3 = base().at(16.0, 0.0, 30.0) if base() else Vector3.ZERO
	var list := game.signals.corners.filter(func(s: SignalSite) -> bool: return s.at.distance_to(home_) < 2600.0 and s.d.style != "span")
	var t: Traffic = game.main.traffic
	for n in 40:
		if list.is_empty():
			return
		var s: SignalSite = list[_rng.randi() % list.size()]
		if j.kind == "pole":
			if _find_pole(j, s):
				return
			continue
		var a: Dictionary = s.approaches[_rng.randi() % s.approaches.size()]
		var l := t.lane(int(a.lanes[-1].id))
		# On a street with a median, some meet in the lane beside that.
		var inner: bool = game.main.world.net.edges[l.edge].has("median") and _rng.randf() < 0.4
		if inner:
			for x: Dictionary in a.lanes:
				if not game.main.world.net.lanes[int(x.id)].turn:
					l = t.lane(int(x.id))
					break
		if l.length < 105.0:
			continue
		var e: Dictionary = game.main.world.net.edges[l.edge]
		# Where people drive fast, whoever comes round the last corner has to have room to stop before the scene.
		if int(e.mph) >= 40 and l.length < 63.0 + ZonePlan.sight(int(e.mph)):
			continue
		var p: Vector3 = Traffic.along(l.pts, l.cum, l.length - 48.0)[0]
		var d: Vector3 = l.pts[-1] - Traffic.along(l.pts, l.cum, l.length - 60.0)[0]
		var q := along(e, p)
		var side := 1.0 if d.dot(WorkZone.heading(e, q.x)) > 0.0 else -1.0
		if not _straight(e, q.x, side) or q.x < 40.0 or q.x > float(e.len) - 40.0:
			continue
		_put(j, l.edge, side, q.x)
		j.site = s.id
		j.lane_x = absf(q.y)
		j.inner = inner
		j.spot = "%s at %s" % [e.name, s.d.name] if not str(e.name) in str(s.d.name) else s.d.name
		return


## A pole on the far side of a crossing, just past the curb of the street that leads away from it.
func _find_pole(j: Dictionary, s: SignalSite) -> bool:
	var net: Dictionary = game.main.world.net
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if int(e.a) != int(s.d.node) and int(e.b) != int(s.d.node) or float(e.len) < 90.0:
			continue
		var side := 1.0 if int(e.a) == int(s.d.node) else -1.0
		for pi in s.d.poles.size():
			var p: Dictionary = s.d.poles[pi]
			if p.kind not in ["mast", "post"]:
				continue
			var q := along(e, Vector3(p.p[0], 0, p.p[2]))
			var u := q.x if side > 0.0 else float(e.len) - q.x
			var x := q.y * side
			if u > 1.0 and u < 26.0 and x > 3.5 and x < 13.0 and _straight(e, q.x + side * 14.0, side):
				_put(j, i, side, q.x)
				j.site = s.id
				j.pole = pi
				j.pole_x = x
				j.at = Vector3(p.p[0], p.p[1], p.p[2])
				j.spot = s.d.name
				return true
	return false


func _find_hydrant(j: Dictionary) -> void:
	var home_: Vector3 = base().at(16.0, 0.0, 30.0) if base() else Vector3.ZERO
	var net: Dictionary = game.main.world.net
	var list: Array = net.water.hydrants
	var on := _edges(["local", "collector", "minor", "side", "industrial"], 90.0)
	for n in 60:
		var h: Array = list[_rng.randi() % list.size()]
		var at := Vector3(h[0], h[1], h[2])
		if Vector2(at.x - home_.x, at.z - home_.z).length() > 2300.0:
			continue
		for i: int in on:
			var e: Dictionary = net.edges[i]
			var q := along(e, at)
			if absf(q.y) < 9.0 and q.x > 34.0 and q.x < float(e.len) - 34.0:
				var side := signf(q.y)
				if _straight(e, q.x, side):
					_put(j, i, side, q.x)
					j.hydrant = [at.x, at.y, at.z]
					return


# ---------------------------------------------------------------- a job half done

func built() -> bool:
	return ready_()


func pack_job() -> Dictionary:
	var d := _as_it_stands()
	if not built():
		return d
	var known := papers.keys().filter(func(c: Variant) -> bool: return is_instance_valid(c) and c is Casualty and c in cases)
	d.cases = known.map(_case)
	d.stored = papers.keys().filter(func(c: Variant) -> bool: return not c in known).map(func(c: Variant) -> Dictionary: return papers[c].duplicate(true))
	d.zone = zone.kept()
	d.span = [zone.from, zone.to]
	d.vest = hands.vest
	d.truck = Unfinished.props(truck, KEPT)
	d.arms = truck.armed()
	var w := truck.winch
	if w.state == "on" and w.on in known:
		d.rope = [known.find(w.on), w.eye, w.out, w.free]
	if is_instance_valid(mess):
		d.mess = mess.kept()
	return d


const KEPT := ["sort", "slide", "tilt", "reach_", "up", "lights", "work"]
const CASE := ["where", "park", "bog", "scraped", "straps", "dolly", "u", "x", "yaw", "low_end", "dragged"]


func _case(c: Casualty) -> Dictionary:
	return {"kind": c.car.kind, "paint": papers[c].paint, "at": c.car.global_transform, "bends": c.car.bends(), "is": Unfinished.props(c, CASE),
		"wheels": c.wheels.map(func(w: Dictionary) -> Array: return [w.bad, w.flat, w.skate]), "papers": papers[c].duplicate(true)}


## Nothing but the ground it happened on: the rest comes out of the save.
func _bare_scene() -> void:
	_scene = Node3D.new()
	game.main.add_child(_scene)
	hands.home = _scene
	_lay(active.s, active.s)


## From far off only when the cars are on the truck, or stand where the player is: at the yard, say.
func unpack_far(d: Dictionary) -> bool:
	super(d)
	_again = d.has("cases")
	if _again and not is_instance_valid(_scene) and d.cases.all(func(q: Dictionary) -> bool: return q.is.where != "road" or game.main.world.ground(q.at.origin, -99.0) > -90.0):
		_bare_scene()
	return true


func unpack_job(d: Dictionary) -> bool:
	var info: Dictionary = active.info.duplicate(true)
	super(d)
	_again = false
	if not d.has("cases"):
		# It was left before the cars stood there: what they have been given since is theirs.
		active.info.merge(info)
		return true
	_drop_scene()
	_roomy = false
	if d.truck.sort != truck.sort:
		_take_truck(d.truck.sort)
	truck.reset()
	hands.reset()
	_bare_scene()
	zone.clear()
	_lay(d.span[0], d.span[1])
	zone.keep(d.zone)
	for n: Node3D in zone._all():
		truck.take_out(n.get_meta("kind"), true)
	_stand_again(d.cases)
	Unfinished.set_props(truck, d.truck)
	truck.arms(d.arms)
	_drive_off(truck.global_position, 60.0)        # they were on their way through an empty street
	truck._pose()
	hands.vest = d.vest
	truck._show.vest.visible = not hands.vest
	for q: Dictionary in d.cases:
		_uncase(q)
	for p: Dictionary in d.stored:
		papers[RefCounted.new()] = p.duplicate(true)
	if d.has("rope"):
		var w := truck.winch
		w.attach(cases[d.rope[0]], d.rope[1])
		w.out = d.rope[2]
		w.free = d.rope[3]
	if d.has("mess"):
		mess = TowMess.new()
		_scene.add_child(mess)
		mess.keep(d.mess, game.crashes._bit(Color.WHITE))
	if not cases.is_empty() and not at_yard(cases[0].car.global_position):
		_people(Dice.of("tow people"))
	return true


## The truck has been put back where it stood, and the cars that were asked to move are parked there again. They go once
## more, and the truck comes down off their roofs: leaning over on one, its bed would never reach the road.
func _stand_again(list: Array) -> void:
	if at_yard(truck.global_position):
		return
	var at := truck.global_position
	var f := -truck.global_basis.z * Vector3(1, 0, 1)
	_clear_between(at - f.normalized() * 6.0, at)
	for q: Dictionary in list:
		if (q.at as Transform3D).origin.distance_to(at) < 40.0:
			_clear_between(q.at.origin, at)
	truck.put(at, f.normalized())


## Takes away who drives where something is put back.
func _drive_off(at: Vector3, far_ := 9.0) -> void:
	var t: Traffic = game.main.traffic
	for i in range(t.cars.size() - 1, -1, -1):
		if t.cars[i].pos.distance_to(at) < far_ and t.cars[i].trouble == 0.0:
			t._remove(i)


func _uncase(q: Dictionary) -> void:
	var at: Transform3D = q.at
	var wr := _car(q.kind, at.origin, -at.basis.z)
	wr.painted(q.paint)
	wr.global_transform = at
	wr.bend(q.bends)
	var c := _take(wr, q.papers.goal)
	papers[c] = q.papers.duplicate(true)
	for i in c.wheels.size():
		c.wheels[i].bad = q.wheels[i][0]
		c.wheels[i].flat = q.wheels[i][1]
		c.wheels[i].skate = q.wheels[i][2]
		if c.wheels[i].skate:
			truck.take_out("skates", true)
	Unfinished.set_props(c, q.is)
	if c.dolly:
		truck.take_out("dolly", true)
	match c.where:
		"road":
			# It lies as it lay, and whoever has driven into the empty place meanwhile is gone.
			wr.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			wr.freeze = true
			_drive_off(at.origin)
		"bed":
			c.deck = truck.bed
			c.long = TowModels.LONG
			wr.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
			wr.freeze = true
			truck.cargo.append(c)
			c._seat()
		"lift":
			c.lift(c.low_end)
			truck.cargo.append(c)
			c.follow(truck.bar(), truck._ground)
	TowPoints.show_all(self, c)


# ---------------------------------------------------------------- setting it up

func edge() -> Dictionary:
	return game.main.world.net.edges[active.edge]


## A place at the job: `u` along the street the way the lane runs, `x` from its middle to the curb.
func at_(u: float, x: float) -> Vector3:
	return WorkZone.spot(game.main.world, edge(), float(active.s) + float(active.side) * u, float(active.side) * x)


func ahead_() -> Vector3:
	return WorkZone.heading(edge(), active.s) * float(active.side)


## How far past the job's own mark something is, and how far to the right.
func place_of(p: Vector3) -> Vector2:
	var q := along(edge(), p)
	return Vector2((q.x - float(active.s)) * float(active.side), q.y * float(active.side))


func go_to(j: Dictionary) -> void:
	await game._travel(spot(j).name, spot(j).at, true, func() -> Array:
		if is_same(j, active):
			for i in 900:
				raise_()
				_crash_on(1.0 / 60.0)
				_rest()
				if ready_():
					break
				await get_tree().physics_frame
		if not is_same(j, active) or not ready_():
			return game.kerbside(j.at)
		_make_room()
		_roomy = false
		_ask_to_move()
		return parking())


var _roomy := false                  # the cars parked in the way are gone

## Whoever is parked between the car and the place of the truck has been asked to move. The truck would stand in their
## car, and the winch would pull the other one into it.
func _ask_to_move() -> void:
	if _roomy or not ready_() or cases.is_empty() or active.info.has("cleared"):
		return
	_roomy = true
	_clear_between(first().car.global_position, parking()[0])


func _clear_between(from: Vector3, to: Vector3) -> void:
	var way := ((to - from) * Vector3(1, 0, 1)).normalized()
	to += way * 5.5
	# The city's own parking officer looks after some other block meanwhile. Their cars go, and the map's are there again.
	var beat: Dictionary = game.enforcement.street.beats.get(CurbWarden.KEY, {})
	if not beat.is_empty() and beat.cars.any(func(row: Array) -> bool: return row[CurbStreet.AT].distance_to((from + to) / 2.0) < 40.0):
		game.enforcement.warden.leave()
	# So wide that somebody has room to stand at the lockers and at the wheels, on both sides.
	game.main.world.clear_parked(Transform3D(Basis.looking_at(way), (from + to) / 2.0), Vector2(6.4, from.distance_to(to) + 4.0))


func ready_() -> bool:
	return is_instance_valid(_scene) and zone != null


func _make_room() -> void:
	var t: Traffic = game.main.traffic
	var f := ahead_()
	var mid := at_(4.0, 3.0)
	for i in range(t.cars.size() - 1, -1, -1):
		var d: Vector3 = t.cars[i].pos - mid
		if absf(d.dot(f)) < 40.0 and d.length() < 46.0 and t.cars[i].dir.dot(f) > 0.6 and t.cars[i].trouble == 0.0:
			t.pull(t.cars[i])
	_clear_road()


## Nobody drives where a car is put down, straight on or on a turn, nor comes up to it too fast to stop: whoever is on
## top of it there would press it into the ground.
func _clear_road() -> void:
	var t: Traffic = game.main.traffic
	if t.led:
		return
	for q in cases:
		if not is_instance_valid(q) or q.where != "road":
			continue
		var at := q.car.global_position
		var long := q.car.global_basis.z * q.half()
		for c: Traffic.Car in t.cars.duplicate():
			if absf(c.pos.y - at.y) > 4.0 or c.pos.distance_squared_to(at) > 3600.0:
				continue
			var nose := c.pos + c.dir * (c.length / 2.0 + 0.5 + c.v * 0.6 + c.v * c.v / 5.0)
			var two := Geometry3D.get_closest_points_between_segments(at - long, at + long, c.pos - c.dir * c.length / 2.0, nose)
			if Vector2(two[0].x - two[1].x, two[0].z - two[1].z).length() < 2.5:
				t.pull(c)


## The car the truck deals with first: the one farthest ahead.
func first() -> Casualty:
	var best: Casualty = null
	for c in cases:
		if is_instance_valid(c) and c.where == "road" and papers[c].goal != "free" and (best == null or place_of(c.car.global_position).x > place_of(best.car.global_position).x):
			best = c
	return best if best else (cases[0] if not cases.is_empty() else null)


## Where the truck stands: with its tail to the car's nose, or behind it to shield whoever kneels at the wheel.
func parking() -> Array:
	var c := first()
	var q := place_of(c.car.global_position)
	var room := zone.kerb - 1.45
	if boxed_in(c):
		# In the lane beside the parked cars, so that it can be rolled straight out behind the truck.
		var x := q.y
		for row: Array in _officers_in(c.car.global_transform, c.half(), c.half() + 16.0, 2.1):
			x = minf(x, place_of(row[CurbStreet.AT]).y)
		var way := -1.0 if backward() else 1.0
		return [at_(q.x + way * (c.half() + 9.8), x - 2.5), ahead_() * way]
	if backward():
		return [at_(q.x - c.half() - 11.8, minf(q.y, room)), -ahead_()]
	if active.kind in ["flat", "lockout"]:
		return [at_(q.x - c.half() - 9.5, minf(q.y, room)), ahead_()]
	var nose := q.x + absf(c.car.global_basis.z.dot(ahead_())) * c.half() + (1.0 if c.over() else 0.0)
	if c.over():
		# Farther off: once it is on its wheels, it needs the way to swing in line with the bed.
		return [at_(nose + 23.0, maxf(1.6, minf(q.y, room) - 1.0)), ahead_()]
	if active.kind == "stuck" or q.y - room > 1.0 and q.y - zone.kerb < 3.0 and not c.stiff():
		# Off the grass or the sidewalk and into line behind the truck, which stands well ahead and along the street.
		return [at_(nose + 22.0, maxf(1.6, zone.kerb - 2.6)), WorkZone.heading(edge(), float(active.s) + float(active.side) * (nose + 18.0)) * float(active.side)]
	var to := at_(nose + (22.0 if q.y - room > 1.0 else 11.8), minf(q.y, room))
	# The tail points at the car, or it would miss the bed where the street bends.
	return [to, ((to - c.car.global_position) * Vector3(1, 0, 1)).normalized()]


func _set_the_scene() -> void:
	active.info = {"block": 0.0}
	_drop_scene()
	hands.reset()
	truck.reset()
	_touched = {}
	_wait = 0.0
	_again = false
	_tell_caller("coming")


func _car(kind: String, at: Vector3, dir: Vector3) -> Wreck:
	var c := Traffic.Car.new()
	c.kind = kind
	c.length = Vehicles.LENGTH[kind]
	c.pos = at
	c.dir = dir
	c.v = 0.0
	c.paint = Vehicles.PAINT[int(active.seed) % Vehicles.PAINT.size()]
	var w := Wreck.of(c)
	_scene.add_child(w)
	return w


## Along the verge to where no tree, pole or fence stands in the way of a car.
func _find_room() -> void:
	var was: float = active.s
	var box := BoxShape3D.new()
	box.size = Vector3(5.6, 1.4, 12.0)       # with the way it is pulled out, ahead of it
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = 1
	for u: float in [0.0, 5.0, -5.0, 10.0, -10.0, 15.0, -15.0, 20.0, -20.0]:
		active.s = was + u
		if active.s < 14.0 or active.s > float(edge().len) - 14.0:
			continue
		var kerb := WorkZone.find_kerb(game.main.world, edge(), clampf(active.s, 3.0, float(edge().len) - 3.0), active.side)
		q.transform = Transform3D(Basis.looking_at(ahead_()), at_(3.2, kerb + 1.4) + Vector3(0, 1.4, 0))
		if game.main.world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			active.at = at_(0.0, 0.0) * Vector3(1, 0, 1)
			return
	active.s = was


func raise_() -> void:
	if is_instance_valid(_scene) or active.is_empty():
		return
	_roomy = false
	var w: World = game.main.world
	if w.ground(active.at, -99.0) < -90.0:
		return
	if _again:
		_bare_scene()
		return
	_scene = Node3D.new()
	game.main.add_child(_scene)
	hands.home = _scene
	var r := RandomNumberGenerator.new()
	r.seed = active.seed
	var f := ahead_()
	if active.kind in ["crash", "crash2"]:
		var s: SignalSite = _site()
		var kinds_ := ["sedan", "suv", "pickup", "van"]
		event = game.crashes.stage(s, "too_close", active.seed, {"at": at_(0.0, active.lane_x), "way": f, "kinds": [kinds_[r.randi() % 3], kinds_[r.randi() % 2]]})
		return
	if active.kind in ["stuck", "rollover"]:
		_find_room()
		f = ahead_()
	var kerb := WorkZone.find_kerb(w, edge(), clampf(active.s, 3.0, float(edge().len) - 3.0), active.side)
	var kind: String = ["sedan", "suv", "sedan", "pickup", "van"][r.randi() % 5]
	match active.kind:
		"stuck":
			var x := kerb + 1.7
			var c := _take(_car("sedan" if kind == "van" else kind, at_(0.0, x) + Vector3(0, 0.05, 0), f.rotated(Vector3.UP, 0.10)), "free")
			c.bog = 2.6
			c.park = false
		"rollover":
			var side := f.cross(Vector3.UP)
			var wr := _car("suv" if kind == "van" else kind, at_(0.0, kerb + 1.2), f)
			# On its side across the verge, its nose to the street and its wheels toward the truck.
			var b := Basis(-f, f.cross(side) * 0.0 + Vector3.UP, side)
			b = Basis.looking_at(-side, -f)
			wr.global_transform = Transform3D(b, at_(0.0, kerb + 1.2) + Vector3(0, 0.98, 0))
			wr.dent(wr.global_position + b.y * 1.2, -b.y, 5.0)
			_take(wr, "tow")
		"pole":
			var wr := _car("sedan" if kind == "van" else kind, Vector3.ZERO, f)
			wr.global_position = at_(-wr.length / 2.0 - 0.15, float(active.pole_x) - 1.25) + Vector3(0, 0.05, 0)
			wr.dent(wr.to_global(Vector3(0.75, 0.6, -wr.length / 2.0)), -f, 9.0)
			var c := _take(wr, "tow")
			c.wheels[1].bad = true
		_:
			var x := kerb - 1.15
			var wr := _car(kind if not active.has("car") else str(active.car.kind), at_(0.0, x) + Vector3(0, 0.05, 0), f)
			if active.has("car"):
				_as_told(wr)
			var c := _take(wr, "fix" if active.kind in FIX else "tow")
			if active.kind == "flat":
				var n := 1 if r.randf() < 0.5 else 3
				c.wheels[n].flat = true
				active.info.wheel = n
				_sag(c)
			active.info.fix = {"hood": false, "clamps": 0, "gas": false, "key": "", "runs": false, "open": active.kind != "lockout", "seen": false, "nuts": 0, "up": 0.0, "off": false, "on": false, "tight": 0}
	_people(r)
	_zone()
	_clear_road()


## The very car somebody sent for, where they have it. Theirs goes.
func _as_told(wr: Wreck) -> void:
	var at: Vector3 = active.car.at
	at.y = game.main.world.ground(at, at.y - 1.0, at.y + 2.0) + 0.05
	wr.global_transform = Transform3D(Basis.looking_at(active.car.way), at)
	wr.painted(active.car.paint)
	game.enforcement.street.take(str(active.car.plate))
	_tell_caller("hooked")


func _site() -> SignalSite:
	for s in game.signals.sites:
		if s.id == active.site:
			return s
	return null


## A car becomes something to work on: its papers, and what can be pointed at.
func _take(w: Wreck, goal: String) -> Casualty:
	var c := Casualty.of(w)
	cases.append(c)
	# What drives by moves as it is told, and nothing stops it: one that cuts the corner would shove the car off its line.
	game.main.traffic.let_be(w)
	var i := Vehicles.PAINT.find(w.paint)
	var colour := 0
	for k in Vehicles.PAINT.size():
		if Vector3(Vehicles.PAINT[k].r, Vehicles.PAINT[k].g, Vehicles.PAINT[k].b).distance_to(Vector3(w.paint.r, w.paint.g, w.paint.b)) < 0.01:
			colour = k
			break
	papers[c] = {"plate": active.car.plate if active.has("car") and active.car.plate != "" else _plate(), "vin": _vin(), "seen": {}, "goal": goal, "colour": COLOURS[colour if i < 0 else i], "paint": Vehicles.PAINT[colour if i < 0 else i], "keys": active.kind not in ["illegal", "bike", "blocking"], "stored": false}
	c.slid.connect(_slid.bind(c))
	truck.know(c)
	TowPoints.dress(self, c)
	return c


func _plate() -> String:
	return "%s%s %d%d%d%d" % ["BCDFGHKLMN"[_rng.randi() % 10], "PRSTVWXYZJ"[_rng.randi() % 10], _rng.randi() % 10, _rng.randi() % 10, _rng.randi() % 10, _rng.randi() % 10]


## A made-up number with the right length. It has a letter in the check digit's place that no real one has there.
func _vin() -> String:
	var out := "0GAME"
	for i in 12:
		out += "ABCDEFGHJKLMNPRSTUVWXYZ0123456789"[_rng.randi() % 33] if i != 3 else "G"
	return out


func _sag(c: Casualty) -> void:
	var fix: Dictionary = active.info.get("fix", {})
	var n: int = active.info.get("wheel", 1)
	var e := -1.0 if n % 2 == 0 else 1.0
	var up := float(fix.get("up", 0.0)) * 0.16 - (0.07 if c.wheels[n].flat else 0.0)
	var front := 1.0 if n < 2 else -1.0
	c.car.view.set_instance_transform(0, Transform3D(Basis(Vector3.BACK, e * up * 0.30) * Basis(Vector3.RIGHT, front * up * 0.14), Vector3(0, up * 0.45, 0)))


func _people(r: RandomNumberGenerator) -> void:
	if active.kind in ["illegal", "bike", "blocking", "pole", "crash", "crash2"]:
		return
	var c := cases[0]
	var q := place_of(c.car.global_position)
	var p := at_(q.x - 1.0 if active.kind != "rollover" else -5.0, (zone.kerb if zone else q.y + 1.1) + 1.7)
	person = game.peds.stander(p, c.car.global_position - p)
	_scene.add_child(person)
	Usable.make(person, Vector3(0, 1.1, 0), Vector3(0.6, 1.8, 0.6), "The driver", _talk, func() -> String:
		if active.is_empty():
			return ""
		return ("Give them the bill" if active.kind in BILL else "Tell them where to find the car") if may_settle() else "Ask what happened").reach = 3.0
	r.randf()


## What the driver pays on the spot. The others pay at the impound window.
const BILL := {"battery": 85, "fuel": 75, "flat": 95, "lockout": 70, "stuck": 180}


func _talk() -> void:
	if active.is_empty():
		return
	if not may_settle():
		active.info.asked = true
		GameState.toast.emit(_story(), "info")
		return
	active.info.settled = true
	if not active.kind in BILL:
		GameState.toast.emit("\"%s, got it. I'll come by with my papers. Thanks for being careful with it.\"" % company, "good")
		return
	# Whoever did not have to wait long is glad.
	var tip := 0 if minutes > float(active.limit) else (15 if minutes < float(active.limit) * 0.6 else 8)
	active.info.tip = tip
	active.pay += float(tip)
	GameState.toast.emit("\"$%d? %s\"" % [int(BILL[active.kind]), "Worth every penny. Here, keep $%d for yourself." % tip if tip > 0 else "All right. That took a while, but thank you."], "good")


## The work on the car is done, and its driver is still standing there.
func may_settle() -> bool:
	if active.is_empty() or not is_instance_valid(person) or active.info.has("settled") or cases.is_empty() and active.kind in BILL:
		return false
	if active.kind in FIX:
		return fixed()
	if active.kind == "stuck":
		return freed() or active.info.has("freed")
	return loaded()


func _story() -> String:
	match active.kind:
		"battery": return "\"I sat here with the radio on for an hour. Then it just clicked.\""
		"fuel": return "\"It sputtered, then quit. The engine turns over fine, it just won't catch.\""
		"starter": return "\"The lights and the radio work. The key gives me one clunk.\""
		"flat": return "\"The spare's by the wheel. I got it out, that's as far as I go.\""
		"lockout": return "\"Here's my license, and it's registered to me. Please don't scratch it.\""
		"stuck": return "\"It's in neutral, I left the wheel straight. Just pull.\""
	return "\"I'm fine. The car isn't.\""


func _zone() -> void:
	var lo := 0.0
	var hi := 0.0
	for c in cases:
		var q := place_of(c.car.global_position)
		lo = minf(lo, q.x - c.half())
		hi = maxf(hi, q.x + c.half())
	if active.kind in ["flat", "lockout"]:
		lo -= 16.5
	elif backward():
		lo -= 17.0
	else:
		hi += 17.0
	var s0: float = active.s
	var d: float = active.side
	var l := float(edge().len)
	_lay(clampf(s0 + d * lo, 2.0, l - 2.0), clampf(s0 + d * hi, 2.0, l - 2.0))


func _lay(a: float, b: float) -> void:
	zone = TowZone.lay(_scene, game.main.world, game.main.traffic, edge(), active.side, a, b, int(edge().n) > 1, NAN, active.get("inner", false))
	zone.index = active.edge
	zone.work_word = "the car"
	zone.placed.connect(func(_k: String, _left: int) -> void:
		if zone.complete() and not active.info.has("warned"):
			active.info.warned = true
			GameState.toast.emit("Cones and triangles are out. Traffic can see you.", "good"))
	zone.reached.connect(_reach)


## Where another player's computer runs the streets, the crashes here stand still: this one goes on by itself.
func _crash_on(delta: float) -> void:
	if not event.is_empty() and zone == null and not game.crashes.is_processing():
		game.crashes._live(event, delta)


func _rest() -> void:
	if is_instance_valid(_scene) and zone == null and not event.is_empty() and event.settled:
		_adopt()


## The crash has come to rest: its cars are ours now.
func _adopt() -> void:
	var cars: Array = event.wrecks.duplicate()
	cars.sort_custom(func(a: Wreck, b: Wreck) -> bool: return place_of(a.global_position).x > place_of(b.global_position).x)
	if event.people.is_empty():
		game.crashes._driver(event, cars[-1])
	if active.kind == "crash":
		# The one in front drove away.
		var w: Wreck = cars.pop_front()
		game.crashes.haul(event, w)
		w.queue_free()
	_apart(cars)
	mess = TowMess.new()
	_scene.add_child(mess)
	for i in cars.size():
		var w: Wreck = cars[i]
		var c := _take(w, "tow")
		var ahead_hit: bool = w.to_local(w.global_position).z + w.worst_at.z < 0.0
		var side := 0 if w.worst_at.x < 0.0 else 1
		c.wheels[side if ahead_hit else side + 2].bad = true
		event.wrecks.erase(w)
	_zone()
	mess.gather(event.bits)


const BETWEEN := 1.4                  # meters: room to stand between two cars and read a plate

## Two that came to rest nose to tail: whoever ran into the other has rolled back a little.
func _apart(cars: Array) -> void:
	for i in range(1, cars.size()):
		var a: Wreck = cars[i - 1]
		var b: Wreck = cars[i]
		var gap := place_of(a.global_position).x - place_of(b.global_position).x - (a.length + b.length) / 2.0
		if gap < BETWEEN:
			var to := b.global_position - ahead_() * (BETWEEN - gap)
			to.y = game.main.world.ground(to, to.y, to.y + 1.0) + 0.05
			b.global_position = to


func _drop_scene() -> void:
	for c in cases:
		if is_instance_valid(c):
			if truck:
				truck.forget(c)
			if is_instance_valid(c.car):
				c.car.queue_free()
	cases.clear()
	papers.clear()
	if not event.is_empty():
		if event in game.crashes.events:
			event.kept = false
			game.crashes._close(event)
		event = {}
	if zone and is_instance_valid(zone):
		zone.clear()
	zone = null
	mess = null
	person = null
	if is_instance_valid(_scene):
		_scene.queue_free()
	_scene = null


func _clear_the_scene() -> void:
	# Taken in, or given up: then somebody else sees to it.
	_tell_caller("done" if active.info.get("told", "") == "hooked" else "no")
	if active.info.has("dark"):
		var s := _site()
		s.cab.breaker.signal = true
		s.ctl.power_up()
	hands.reset()
	hands.home = null
	_drop_scene()
	if truck:
		var on := truck.lights
		truck.reset()
		truck.lights = on and game.player.truck != null
	_hang_lot()


# ---------------------------------------------------------------- what is taken in hand

func say(text: String) -> void:
	GameState.toast.emit(text, "warn")


func grab(what: String) -> void:
	var h := hands
	match what:
		"vest":
			h.vest = not h.vest
			truck._show.vest.visible = not h.vest
			GameState.toast.emit("Vest on." if h.vest else "The vest is back on its hook.", "info")
			return
		"hook":
			_hook()
			return
		"arms":
			_arms()
			return
	if h.held == what:
		if TowTruck.HOLDS.has(what) and h.count < int(TowHands.FULL[what]) and int(truck.stock[what]) > 0:
			var n := mini(int(TowHands.FULL[what]) - h.count, int(truck.stock[what]))
			truck.take_out(what, true, n)
			h.take(what, h.count + n)
			return
		truck.take_out(what, false, h.count)
		h.give()
		h.hit("cone" if what == "cone" else "shovel", -12.0)
		return
	if h.held != "":
		say("Your hands are full. Put that back first.")
		return
	if not truck.has(what):
		say("It isn't here. You left it out somewhere.")
		return
	if what in ["absorbent", "can"] and not active.is_empty():
		var part: String = {"absorbent": "absorb", "can": "gas"}[what]
		if not active.info.has("used_" + part):
			active.info["used_" + part] = true
			if int(Kit.stock.get(part, 0)) > 0:
				Kit.stock[part] = int(Kit.stock[part]) - 1
				Kit.use_up(part)
				Kit.spent += float(PARTS[part][1])
			else:
				# Out of it, but no job is left undone for that.
				Kit.spent += float(PARTS[part][1]) * 2.0
				GameState.toast.emit("You're out, so you %s for $%d. Order more on the Parts page." % ["buy a bag from the police officer" if part == "absorb" else "fill the can at a gas station", int(PARTS[part][1]) * 2], "warn")
	var n := 1
	if TowTruck.HOLDS.has(what):
		n = mini(int(TowHands.FULL[what]), int(truck.stock[what]))
	truck.take_out(what, true, n)
	h.take(what, n)
	h.hit("shovel", -14.0)


func _hook() -> void:
	var w := truck.winch
	if w.state == "home":
		if hands.held != "":
			say("You need both hands for the hook.")
			return
		w.state = "hand"
		w.hand = truck.drum()
		hands.take("hook")
		GameState.toast.emit("The drum spins free. Walk the hook to the car.", "info")
	elif w.state == "hand":
		hands.give()
		w.home()
	else:
		say("The hook is on the car. Take it off there first.")


## The arms of the wheel-lift, round the tires or off them.
func _arms() -> void:
	if truck.armed():
		if truck.lifted():
			say("There's a car in it. Lower it first.")
			return
		truck.arms(false)
		return
	var c := truck.under()
	if c == null:
		say("The bar isn't under an axle. Lower it, and back it up to the tires.")
		return
	_begun()
	truck.arms(true)
	GameState.toast.emit("The arms are closed around the tires. Now raise it.", "good")


func hook_on(c: Casualty, eye: String) -> void:
	var w := truck.winch
	if w.state == "on" and w.on == c and w.eye == eye:
		if hands.held != "":
			say("Your hands are full. Put that back first.")
			return
		if w.tension > 900.0:
			say("The rope is tight. Let some out first.")
			return
		if c.where == "bed" and c.tight() < 2 and truck.tilt > 2.0:
			blame(12, "Unhooked a car on a tilted bed")
		w.release()
		w.hand = c.car.to_global(c.eye(eye))
		hands.take("hook")
		return
	if hands.held != "hook":
		say("Bring the winch hook here.")
		return
	_begun()
	if active.kind == "pole" and not active.info.get("clear", false):
		blame(20, "Hooked up before the power was off")
	if papers[c].goal == "tow" and not c.over() and not noted(c):
		_poor("notes", 8, "Hooked up before the damage was written down")
	hands.give()
	w.attach(c, eye)
	hands.hit("shovel", -6.0)


## Somebody takes hold of a lever.
func _lever(what: String) -> void:
	if active.is_empty() or at_yard(truck.global_position):
		return
	_begun()
	var out := place_of(game.player.global_position)
	var mid := place_of(truck.global_position)
	if out.y < mid.y - 0.6 and not zone.closed() and not active.info.has("warned"):
		blame(6, "Worked the levers on the traffic side")
	if what == "winch" and truck.winch.state == "on":
		active.info.pulled = true


## The first time hands are laid on anything: is it safe to?
func _begun() -> void:
	if active.is_empty() or active.info.has("begun") or at_yard(game.player.global_position):
		return
	active.info.begun = true
	if not hands.vest:
		blame(6, "Worked in the road without a vest")
	if not truck.lights:
		blame(6, "Worked with the light bar off")
	if zone and not zone.closed():
		blame(10, "Started work with no cones out")
	elif zone and zone.missing("triangle").size() > 0 and not active.info.has("warned"):
		blame(4, "Started work with no triangles up the road")


func _reach(n: Node3D) -> void:
	var k: String = n.get_meta("kind")
	if hands.held != "" and hands.held != k:
		say("Your hands are full. Put that back first.")
		return
	if hands.held == k and hands.count >= int(TowHands.FULL[k]):
		say("That's as many as you can carry.")
		return
	zone.take_node(n)
	hands.take(k, hands.count + 1 if hands.held == k else 1)
	hands.hit("cone", -12.0)
	if not event.is_empty():
		# The wrecks may still be in the lane when the cones go.
		_lanes()


func _clicked(tool: String, at: Vector3) -> void:
	if active.is_empty() or zone == null or not TowTruck.HOLDS.has(tool):
		return
	var words := zone.advice(zone.put(tool, at, (game.player.global_position - at).normalized() * Vector3(1, 0, 1)))
	if words != "":
		say(words + ".")
	hands.hit("cone", -10.0)
	hands.count -= 1
	if hands.count <= 0:
		hands.give()
	else:
		hands._look()


func _worked(tool: String, at: Vector3, delta: float) -> void:
	if active.is_empty() or mess == null or not is_instance_valid(mess):
		return
	_begun()
	if tool == "broom":
		mess.sweep(at, delta)
	elif tool == "absorbent":
		mess.soak(at, delta)


## Bad work, once each: [points, what].
func _poor(key: String, points: int, text: String) -> void:
	if active.is_empty():
		return
	var p: Dictionary = active.info.get_or_add("poor", {})
	if not p.has(key):
		p[key] = [points, text]
		GameState.toast.emit(text + ".", "warn")


func _slid(how: String, hard: float, c: Casualty) -> void:
	if active.is_empty():
		return
	truck._bang("clang")
	match how:
		"head": blame(8, "A loose car hit the headboard")
		"side": blame(25, "A car slid off the side of the bed")
		"tail":
			if truck.winch.on != c and (hard > 1.0 or absf(truck.speed) > 1.0):
				blame(25, "A car rolled off the back of the bed")


# ---------------------------------------------------------------- the papers

func noted(c: Casualty) -> bool:
	var s: Dictionary = papers[c].seen
	return ["front", "rear", "left", "right"].all(func(k: String) -> bool: return s.has(k))


func named(c: Casualty) -> bool:
	return papers[c].seen.has("plate") and papers[c].seen.has("vin")


## Writes down one side, the plate or the VIN.
func note(c: Casualty, what: String) -> void:
	var p: Dictionary = papers[c]
	if p.seen.has(what):
		return
	p.seen[what] = _seen(c, what)
	hands.hit("cone", -22.0)
	GameState.toast.emit({"plate": "Plate: %s", "vin": "VIN: %s"}.get(what, what.capitalize() + ": %s") % p.seen[what], "info")


func _seen(c: Casualty, what: String) -> String:
	match what:
		"plate": return papers[c].plate
		"vin": return papers[c].vin
	var at := c.car.worst_at
	var hit := false
	if c.car.damage > 0.0:
		match what:
			"front": hit = at.z < -c.half() * 0.45
			"rear": hit = at.z > c.half() * 0.45
			"left": hit = at.x < -0.45
			"right": hit = at.x > 0.45
	if hit:
		return "crushed in" if c.car.damage > 6.0 else "dented"
	return ["no damage", "old scratches", "a small chip in the paint", "no damage"][hash(papers[c].vin + what) % 4]


## At the impound window: the forms for what has been brought in.
func check_in() -> void:
	if active.is_empty():
		if game.devices and mine():
			game.windows._tab = "Impound"
			game.windows.show_("tablet")
		return
	var n := 0
	for c in papers:
		var p: Dictionary = papers[c]
		if p.goal != "tow" or p.get("filed", false):
			continue
		if not p.stored:
			say("Unload it in the yard first, then bring the form.")
			return
		p.filed = true
		n += 1
		if p.seen.size() < 6:
			_poor("blank", 8, "Handed in a form with blanks on it")
		for q: Dictionary in lot:
			if q.vin == p.vin:
				q.open = false
	if n > 0:
		GameState.toast.emit("Checked in. The clerk stamps the form.", "good")
		_noise(_window_at(), "clunk")


func _noise(at: Vector3, what: String) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = Sounds.small(what)
	add_child(a)
	a.global_position = at
	a.play()
	a.finished.connect(a.queue_free)


func _window_at() -> Vector3:
	return base().at(11.6, 1.45, 50.28)


## The impound window in the front of the office, with its sign.
func _window() -> void:
	if has_node("Window") or base() == null:
		return
	var n := Node3D.new()
	n.name = "Window"
	add_child(n)
	n.global_position = _window_at()
	var s := Solid.new()
	s.span(Vector3(-0.62, -0.42, -0.04), Vector3(0.62, 0.42, 0.0), "steel", 0.01)
	s.span(Vector3(-0.55, -0.35, 0.0), Vector3(0.55, 0.35, 0.006), "screen", 0.0)
	s.span(Vector3(-0.62, -0.47, -0.02), Vector3(0.62, -0.42, 0.26), "steel", 0.008)
	s.node(n, 0.2)
	var l := Label3D.new()
	l.text = "IMPOUND WINDOW"
	l.font = UI.sign_font(0)
	l.font_size = 96
	l.pixel_size = 0.11 / 68.0
	l.modulate = Color(0.10, 0.12, 0.14)
	l.outline_size = 0
	l.shaded = true
	l.position = Vector3(0, 0.56, 0.02)
	l.visibility_range_end = 60.0
	n.add_child(l)
	Usable.make(n, Vector3(0, 0, 0.12), Vector3(1.3, 0.9, 0.3), "Impound window", check_in, func() -> String: return "Hand in the form" if not active.is_empty() else "See what's in the lot").reach = 3.0


# ---------------------------------------------------------------- the impound lot

func stall(i: int) -> Vector3:
	return base().at(3.6 + i * 3.0, 0.0, 4.0)


func _store(c: Casualty) -> void:
	var p: Dictionary = papers[c]
	p.stored = true
	var why: String = active.car.why if active.has("car") else {"blocking": "In the way of the street sweeper", "illegal": "Parked on a hydrant", "bike": "Parked in a bike lane", "starter": "Would not start"}.get(active.kind, "Crash")
	if lot.size() >= LOT:
		_make_a_stall()
	lot.push_front({"plate": p.plate, "vin": p.vin, "kind": c.car.kind, "colour": p.colour, "paint": (p.paint as Color).to_html(false), "why": why, "day": day(), "notes": p.seen.duplicate(), "open": true, "hold": active.kind == "pole", "owner": NAMES[_rng.randi() % NAMES.size()], "visit": {}})
	truck.forget(c)
	cases.erase(c)
	c.car.queue_free()
	truck.take_out("skates", false)
	truck.take_out("dolly", false)
	_hang_lot()
	GameState.toast.emit("The yard hand rolls it into a stall. Hand in the form at the impound window.", "good")


## A full lot sends its oldest car to auction. One that the police hold, or that somebody is waiting for, stays as long as
## there is any other.
func _make_a_stall() -> void:
	var pick := lot.size() - 1
	for i in range(lot.size() - 1, -1, -1):
		if not lot[i].hold and not lot[i].open and lot[i].visit.is_empty():
			pick = i
			break
	GameState.toast.emit("The lot is full. The %s %s, %s, goes to auction." % [lot[pick].colour, lot[pick].kind, lot[pick].plate], "info")
	lot.remove_at(pick)


## The cars in their stalls, as far as anybody is there to see them.
func _hang_lot() -> void:
	_lot_key = ""


func _show_lot() -> void:
	var near: bool = mine() and base() != null and base().gap(game.player.global_position) < 160.0
	var key := str(near) + ",".join(lot.map(func(q: Dictionary) -> String: return q.vin))
	if key == _lot_key:
		return
	if near and game.main.world.ground(stall(0), -99.0) < -90.0:
		return
	_lot_key = key
	if is_instance_valid(_lot_root):
		_lot_root.queue_free()
	_lot_root = null
	if not near:
		return
	_lot_root = Node3D.new()
	add_child(_lot_root)
	for i in lot.size():
		var q: Dictionary = lot[i]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = Vehicles.mesh(q.kind)
		mm.instance_count = 1
		mm.set_instance_color(0, Color.html(q.paint))
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		_lot_root.add_child(mi)
		var at := stall(i)
		at.y = game.main.world.ground(at, at.y, at.y + 2.0)
		mi.global_position = at
		var b := StaticBody3D.new()
		b.collision_layer = 2
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.85, 1.4, float(Vehicles.LENGTH[q.kind]))
		cs.shape = box
		cs.position.y = 0.85
		b.add_child(cs)
		mi.add_child(b)
		Usable.make(mi, Vector3(0, 0.7, float(Vehicles.LENGTH[q.kind]) / 2.0 + 0.1), Vector3(1.7, 1.1, 0.25), "%s %s, %s" % [q.colour.capitalize(), q.kind, q.plate], Callable(), "%s. In the lot since %s" % [q.why, Career.DAYS[int(q.day) % 7]])


func fee(q: Dictionary) -> int:
	return 165 + 38 * maxi(0, day() - int(q.day))


## The same, line by line.
func fee_words(q: Dictionary) -> String:
	var n := maxi(0, day() - int(q.day))
	return "$%d: $165 for the tow%s" % [fee(q), "" if n == 0 else ", and %d day%s in the lot at $38" % [n, "" if n == 1 else "s"]]


## Somebody comes for a car. Not everybody who does should get it.
func visitor() -> void:
	var list := lot.filter(func(q: Dictionary) -> bool: return q.visit.is_empty() and not q.open)
	if list.is_empty():
		return
	var q: Dictionary = list[_rng.randi() % list.size()]
	var v := {"name": q.owner, "plate": q.plate, "insured": true, "right": true}
	match _rng.randi() % 6:
		0: v.name = NAMES[(NAMES.find(q.owner) + 1 + _rng.randi() % (NAMES.size() - 1)) % NAMES.size()]
		1: v.plate = str(q.plate).left(3) + str(q.plate).right(4).reverse()
		2: v.insured = false
	v.right = v.name == q.owner and v.plate == q.plate and v.insured and not q.hold
	q.visit = v


## Hands a car over, or sends somebody away. Returns what comes of it.
func release(q: Dictionary, yes: bool) -> String:
	var v: Dictionary = q.visit
	q.visit = {}
	if yes:
		lot.erase(q)
		released += 1
		_hang_lot()
		if v.right:
			if not practice:
				money += fee(q) * 0.2
				today.money += fee(q) * 0.2
				standing = clampf(standing + 0.5, 0.0, 100.0)
			save()
			return "Released. $%d paid at the window." % fee(q)
		standing = clampf(standing - 6.0, 0.0, 100.0)
		save()
		return "That was a mistake: %s." % _wrong(q, v)
	if v.right:
		standing = clampf(standing - 2.0, 0.0, 100.0)
		return "Their papers were in order. They'll be back, and not happy."
	return "Right call: %s." % _wrong(q, v)


func _wrong(q: Dictionary, v: Dictionary) -> String:
	if q.hold:
		return "the police have a hold on it"
	if v.name != q.owner:
		return "the name isn't the one on the registration"
	if v.plate != q.plate:
		return "the plate on the form is a different one"
	return "they had no insurance to drive it with"


# ---------------------------------------------------------------- every frame

func call_signals() -> void:
	if active.info.has("rung"):
		return
	active.info.rung = 0.0
	GameState.toast.emit("Signal shop: \"On it. Give me a minute to pull the breaker. Don't touch the car.\"", "info")


func people() -> Array:
	if not active.is_empty() and active.kind == "pole" and not active.info.has("rung"):
		return [["Signal shop", "They can shut off the power to the pole", call_signals]]
	return []


func _process(delta: float) -> void:
	super(delta)
	if base() and game.started:
		_show_lot()


func _work(delta: float) -> void:
	_ropes()
	if active.is_empty():
		return
	_crash_on(delta)
	if active.info.has("rung") and not active.info.get("clear", false):
		active.info.rung += delta
		if active.info.rung > 22.0:
			var s := _site()
			s.cab.breaker.signal = false
			active.info.clear = true
			active.info.dark = true
			GameState.toast.emit("Signal shop: \"Breaker's off and tagged. The pole is dead. It's all yours.\"", "good")
	var obstacles: Array = game.main.traffic.obstacles
	if zone and is_instance_valid(zone):
		obstacles.append_array(zone.obstacles())
		zone.guide = helper.on
		var hold := TowTruck.HOLDS.has(hands.held)
		zone.show_marks(hands.held if hold else "", hands.aim() if hold and zone.guide else Vector3.INF)
	obstacles.append([truck.to_global(Vector3(0, 0, 4.6 + truck.slide)), 1.25, true])
	var blocks := false
	for c in cases:
		if not is_instance_valid(c) or not is_instance_valid(c.car) or papers[c].stored:
			continue
		if c.where != "bed":
			obstacles.append_array(c.car.circles())
		if c.where == "road" and zone and not at_yard(c.car.global_position) and place_of(c.car.global_position).y < zone.kerb - 0.4:
			blocks = true
	if zone and is_instance_valid(zone):
		zone.share(zone.closed() or _in_lane())
	if blocks and active.kind not in FIX and not active.info.has("cleared"):
		active.info.block += delta / 60.0
	if absf(truck.speed) > 2.5 and truck.driver:
		if truck.aboard() and truck.aboard().tight() < 4:
			blame(15, "Drove with a car that wasn't strapped down")
		if not truck.lights and truck.lifted():
			blame(3, "Towed with the light bar off")
	for c in cases:
		if is_instance_valid(c) and c.dragged > 3.0 and not brought(c):
			_poor("dragged", 8, "Dragged a car on locked tires")
		if is_instance_valid(c) and c.scraped:
			_poor("scraped", 6, "Scraped a bumper on a ramp that was too steep")


## Whether a car or the parked truck stands where others drive.
func _in_lane() -> bool:
	for c in cases:
		if is_instance_valid(c) and is_instance_valid(c.car) and c.where != "bed" and _blocks(c.car.global_position):
			return true
	return truck.driver == null and _blocks(truck.global_position)


func _blocks(p: Vector3) -> bool:
	var q := place_of(p)
	var u := (q.x * zone.side + float(active.s) - zone.from) * zone.side
	return u > -6.0 and u < absf(zone.to - zone.from) + 6.0 and q.y > -1.0 and q.y < zone.kerb - (4.0 if edge().cls in ["main", "core", "side"] else 1.7)


## The hook in the hand, and whoever stands by a tight rope.
func _ropes() -> void:
	var w := truck.winch
	if w.state == "hand":
		if hands.held != "hook":
			w.home()
			return
		var p := game.player
		var at := p.cam.global_position + p.cam.global_basis.x * 0.26 - Vector3(0, 0.55, 0) - p.global_basis.z * 0.45
		w.hand = at
		if at.distance_to(truck.drum()) > TowWinch.MAX - 1.0:
			hands.give()
			w.home()
			say("That's all the rope there is.")
	elif w.state == "on" and w.tension > 7000.0 and not active.is_empty():
		var r := w.path()
		var me := game.player.global_position + Vector3(0, 0.8, 0)
		for i in r.size() - 1:
			if Geometry3D.get_closest_point_to_segment(me, r[i], r[i + 1]).distance_to(me) < 1.0 and i == r.size() - 2:
				blame(6, "Stood right beside a tight winch rope")
		if w.straight > 55.0 and is_instance_valid(w.on) and w.eye in ["front", "rear"] and w.out > 5.0 and not at_yard(truck.global_position):
			_poor("angle", 4, "Pulled a car from too far to the side")


func _lanes() -> void:
	if event.is_empty() or not event in game.crashes.events:
		return
	event.wrecks = cases.filter(func(c: Casualty) -> bool: return is_instance_valid(c) and is_instance_valid(c.car) and c.where == "road").map(func(c: Casualty) -> Wreck: return c.car)
	game.crashes.reopen(event)
	event.wrecks = []
	if zone and zone.lane >= 0 and zone.many:
		game.main.traffic.closed[zone.lane] = zone._from


func _look() -> void:
	if not is_instance_valid(_scene) and far(active) < 170.0:
		raise_()
	if not _roomy and far(active) < 90.0:
		_ask_to_move()
	elif _roomy and far(active) > 300.0:
		_roomy = false                   # that part of the city may have been loaded again since
	_rest()
	if active.kind == "rollover" and not active.info.has("righted") and cases.any(func(c: Casualty) -> bool: return is_instance_valid(c) and not c.over() and c.still()):
		active.info.righted = true
	if not active.info.has("cleared") and loaded():
		active.info.cleared = true
		_lanes()
	for c in cases:
		if not is_instance_valid(c) or papers[c].stored or papers[c].goal != "tow":
			continue
		# Even while the bed slides back into it: the yard crew take it out of the way.
		if c.where == "road" and brought(c) and truck.winch.on != c and c.wheels.all(func(w: Dictionary) -> bool: return not Casualty.decked(w)):
			_wait += 0.15
			if _wait > 2.5:
				_wait = 0.0
				_store(c)
				return
	if not at_yard(truck.global_position) and active.kind in ["battery", "fuel", "starter"] and zone:
		_begun_fix()


func _begun_fix() -> void:
	var f: Dictionary = active.info.fix
	if f.clamps > 0 or f.gas:
		_begun()


# ---------------------------------------------------------------- how it stands

func packed() -> bool:
	return hands.held == "" and hands.lying.is_empty() and (truck.winch.state == "home" or truck.winch.on != null and truck.winch.on.where == "bed") and TowTruck.TOOLS.keys().all(func(k: String) -> bool:
		return k in ["skates", "dolly"] or (truck.has(k) if not TowTruck.HOLDS.has(k) else int(truck.stock[k]) == int(TowTruck.HOLDS[k])))


func freed() -> bool:
	if cases.is_empty() or zone == null:
		return false
	var c := cases[0]
	return (c.still() or c.car.linear_velocity.length() < 0.6) and c.bog <= 0.0 and c.wheels.all(func(w: Dictionary) -> bool: return place_of(c.car.to_global(w.at)).y < zone.kerb + 0.15)


func fixed() -> bool:
	var f: Dictionary = active.info.get("fix", {})
	if f.is_empty():
		return false
	match active.kind:
		"battery": return f.runs and f.clamps == 0 and not f.hood
		"fuel": return f.runs and not f.hood and f.clamps == 0
		"flat": return f.on and f.tight >= 1 and f.up <= 0.0
		"lockout": return f.open
	return false


func checks() -> Array:
	var out := []
	var info: Dictionary = active.info
	if active.kind == "pole":
		out.append(["The signal shop has cut the power", info.get("clear", false)])
	var goal: String = papers[cases[0]].goal if not cases.is_empty() else ("fix" if active.kind in FIX else ("free" if active.kind == "stuck" else "tow"))
	if goal == "tow":
		out.append(["Damage, plate and VIN written down", not papers.is_empty() and papers.values().all(func(p: Dictionary) -> bool: return p.seen.size() >= 6), true])
	match goal:
		"tow":
			out.append(["Loaded and strapped down", info.has("strapped") or not cases.is_empty() and loaded() and strapped()])
			if active.kind in ["crash", "crash2"]:
				out.append(["Road swept, spills soaked up", mess != null and is_instance_valid(mess) and mess.clean() and mess.dry()])
		"fix":
			out.append([{"battery": "The car runs", "fuel": "The car runs", "flat": "Spare on, nuts tight", "lockout": "Door open, not a scratch"}[active.kind], fixed()])
		"free":
			out.append(["All four wheels back on the road", freed() or info.has("freed")])
	if active.kind in BILL or active.kind in ["starter", "rollover"]:
		out.append(["Settled up with the driver" if active.kind in BILL else "Told the driver where to find the car", info.has("settled"), true])
	out.append(["Cones, triangles and tools on the truck", zone != null and zone.out() == 0 and packed()])
	if goal == "tow":
		out.append(["Unloaded at the yard", not papers.is_empty() and papers.values().all(func(p: Dictionary) -> bool: return p.stored)])
		out.append(["Form handed in at the impound window", not papers.is_empty() and papers.values().all(func(p: Dictionary) -> bool: return p.get("filed", false))])
	if goal == "tow" and not cases.is_empty() and loaded() and strapped():
		info.strapped = true
	if goal == "free" and freed():
		info.freed = true
	return out


func card_line(j: Dictionary) -> String:
	if zone == null:
		return "Pays $%s" % Hud.money(j.pay)
	var w := truck.winch
	if w.state == "on":
		return "Winch %.1f tons, %d ft of rope out" % [w.tension / 8896.0, int(w.out * 3.28)]
	if active.info.block > 0.5 and not active.info.has("cleared"):
		return "Lane blocked for %d min" % int(active.info.block)
	if zone.missing().size() > 0 and not active.info.has("warned"):
		return "To set out: %d triangles, %d cones" % [zone.missing("triangle").size(), zone.missing("cone").size()]
	return "Bed %d%% back, %d degrees" % [int(truck.slide / TowTruck.FAR * 100.0), int(truck.tilt)] if truck.sort == "flatbed" else "Boom at %d degrees" % int(truck.tilt)


## For the others in the company: the scene, and the cars of a crash, which stand apart from it.
func scenery() -> Array:
	var out: Array = [_scene] if is_instance_valid(_scene) else []
	for c in cases:
		if is_instance_valid(c) and is_instance_valid(c.car) and is_instance_valid(_scene) and not _scene.is_ancestor_of(c.car):
			out.append(c.car)
	return out


func in_the_way() -> Array:
	var out: Array = zone.obstacles() if is_instance_valid(zone) else []
	for c in cases:
		if is_instance_valid(c) and is_instance_valid(c.car) and c.where != "bed":
			out.append_array(c.car.circles())
	return out


func hints() -> Array:
	var k := hands.held
	if k == "":
		return [[Keys.title("tablet"), game.devices.at_hand()], [Keys.title("coach"), "walk me through"], [Keys.title("meter"), "meter"], [Keys.title("torch"), "light"]]
	var out := []
	if TowTruck.HOLDS.has(k):
		out.append([Keys.title("use"), "set down"])
	elif k in TowHands.WORKS:
		out.append([Keys.title("work"), "hold: " + ("sweep" if k == "broom" else "pour")])
	elif k == "hook":
		out.append([Keys.title("use"), "hook it on"])
	else:
		out.append([Keys.title("use"), "use it on the car"])
	out.append([Keys.title("next_key"), "let go of it" if k == "hook" else "lay it down"])
	return out


func marks() -> Array:
	return [[base().at(16.0, 0.0, 40.0), company, Color("b03a2a")]] if base() else []


# ---------------------------------------------------------------- the marks

## Minutes a lane may stay blocked before it costs anything.
const OPEN_BY := {"crash": 16.0, "crash2": 28.0, "pole": 20.0, "illegal": 18.0, "bike": 18.0, "blocking": 18.0, "starter": 20.0}


func _craft(notes: Array) -> int:
	var n := 40
	for k: String in active.info.get("poor", {}):
		n -= int(active.info.poor[k][0])
		notes.append([-int(active.info.poor[k][0]), active.info.poor[k][1]])
	var short := 0
	for p: Dictionary in papers.values():
		if p.goal == "tow" and p.seen.size() < 6:
			short = 1
	if short and not active.info.get("poor", {}).has("blank"):
		n -= 6
		notes.append([-6, "Not everything about the car was written down"])
	if (active.kind in BILL or active.kind in ["starter", "rollover"]) and not active.info.has("settled"):
		n -= 4
		notes.append([-4, "Left without a word to the driver"])
	elif int(active.info.get("tip", 0)) > 0:
		notes.append([0, "The driver tipped you $%d" % int(active.info.tip)])
	if OPEN_BY.has(active.kind):
		var late: float = active.info.block - float(OPEN_BY[active.kind])
		if late > 0.0:
			var off := clampi(int(late * 1.5), 1, 12)
			n -= off
			notes.append([-off, "The lane was blocked for %d minutes" % int(active.info.block)])
		elif active.info.block > 0.5:
			notes.append([0, "The lane was blocked for %d min" % ceili(active.info.block)])
	return maxi(0, n)


func close(said: String) -> Dictionary:
	if not practice:
		if active.kind in FIX or active.kind == "stuck":
			helped += 1
		else:
			towed += papers.size()
	var r := super(said)
	if _rng.randf() < 0.6:
		visitor()
	return r


func begin(how: String) -> void:
	super(how)
	if how != "continue" or lot.is_empty():
		_seed_lot()
	_hang_lot()


## Cars that were there before this operator's first day.
func _seed_lot() -> void:
	lot.clear()
	for i in 3:
		var c := _rng.randi() % Vehicles.PAINT.size()
		lot.append({"plate": _plate(), "vin": _vin(), "kind": ["sedan", "suv", "pickup"][i], "colour": COLOURS[c], "paint": Vehicles.PAINT[c].to_html(false), "why": ["Parked on a hydrant", "Crash", "Left on the shoulder"][i], "day": day() - i, "notes": {}, "open": false, "hold": i == 1 and _rng.randf() < 0.5, "owner": NAMES[_rng.randi() % NAMES.size()], "visit": {}})
	visitor()


func morning() -> void:
	super()
	for i in 1 + _rng.randi() % 2:
		visitor()


func _more() -> Dictionary:
	return {"lot": lot, "towed": towed, "released": released, "helped": helped}


func _bring_back(d: Dictionary) -> void:
	lot = d.get("lot", [])
	towed = int(d.get("towed", 0))
	released = int(d.get("released", 0))
	helped = int(d.get("helped", 0))


const GUIDE := [
	["Stuck?", """Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone."""],
	["Before you touch it", """1. Pull up past the car, with your tail to its nose. For a flat or a lockout, park behind it so the truck shields you. "Skip the drive" parks you well.
2. Light bar on, vest on. Both are behind the cab.
3. Three triangles up the road, then four cones that slant across the lane. Marks light up on the ground.
4. Work the levers on the curb side. There is a set on each side of the truck. Hold {use} on a lever, or stand beside them and hold its key:
- {tow_slide_out} and {tow_slide_in}: bed back and forward, or boom out and in
- {tow_tilt_up} and {tow_tilt_down}: bed or boom up and down
- {tow_winch_in} and {tow_winch_out}: winch in and out
- {tow_reach_out} and {tow_reach_in}: wheel-lift out and in
- {tow_lift_up} and {tow_lift_down}: wheel-lift up and down
- {tow_lights}: light bar"""],
	["The form", """Write down the front, back and both sides before you hook up. Then nobody can say you did it. The plate is on the back, the VIN is at the foot of the windshield. The form goes to the impound window with the car."""],
	["The flatbed", """1. Slide the bed all the way back, then tilt it until the tail is on the road. All the way back makes a gentle ramp. A short, steep one scrapes bumpers.
2. Pull the hook out and walk it to the tow eye.
3. Shift the car into neutral. No keys, or a wheel that won't turn? Put skates under the locked wheels.
4. Winch it up slowly. Stay clear of the tight rope.
5. Four straps, one at each wheel. Hold {work} to ratchet them tight.
6. Bed down flat, then forward, before you drive."""],
	["The wheel-lift", """For a second car. Lower the bar, reach out, back it up to the tires, and close the arms around them. Raise it and go. If the wheels left on the road are locked, put them on dollies."""],
	["Car won't start", """- Meter on the battery: under 11 volts is flat. Around 12.6 is fine.
- Good battery and it cranks? Look at the gas gauge.
- Good battery, gas in the tank, and just a clunk? That's the starter. It comes with you on the bed.
Jump pack: red clamp first, then black. Start it, take the clamps off, close the hood."""],
	["Flat tire", """1. Crack the nuts loose with the impact wrench while the tire is still on the road.
2. Jack it up, take the wheel off, put the spare on.
3. Let it down, then tighten the nuts with the same wrench, across and not round."""],
	["Keys locked in the car", """Ask the driver whose car it is first. Then take the lockout kit: wedge the top of the door open a little, reach in with the rod and pull the lock."""],
	["Stuck in the mud", """Keep the truck on solid ground and hook the car from there. Pull slowly and keep the rope tight: mud lets go all at once."""],
	["Against a signal pole", """Call the signal shop before you touch anything. The pole is cracked and its wires may be live. Stay away from it until they say the power is off, then load the car like any other."""],
	["On its side", """Hook the high edge of the frame, on the side the wheels are on, and pull slowly. It comes over onto its wheels. Then let rope out, move the hook to the front and load it."""],
	["The bill", """When the work is done, talk to the driver once more. For a jump start, gas, a flat, a lockout or a pull out of the mud they pay on the spot, and tip you if you were quick. If the car comes with you, tell them where to find it: they pay at the impound window."""],
	["The impound lot", """People come for their cars with papers. The name, the plate and the insurance all have to be right, and the police must not have a hold on it. Then you can let it go."""],
]
