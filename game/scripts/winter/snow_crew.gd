class_name SnowCrew
extends StreetCrew
## Snow and ice: the winter work of Public Works. A plow truck with a spreader from the same yard as the road crew, a
## salt shed with a loader, and a sheet of streets in the order they matter. The city is snowy only while one of these
## jobs is on.

const KINDS := {
	"priority": ["Clear a through street", ["The storm is winding down, but nobody can get up this street yet.", "The bus garage says this one is still white. Plow it and salt it."], 20, 260, 0, "Clear a through street"],
	"hydrant": ["Buried hydrant", ["The plow went by and now we can't find the hydrant.", "The fire department wants this hydrant dug out before dark."], 12, 190, 0, "Dig out a hydrant"],
	"brine": ["Brine before the storm", ["Snow is due in a couple of hours. Put brine down while the road is still dry.", "Get ahead of it: brine this street before the first flakes."], 16, 240, 1, "Brine before the storm"],
	"hill": ["Ice on a hill", ["It rained on a frozen road. Cars are sliding down the hill sideways.", "Two cars are in the ditch at the bottom. The hill is a sheet of ice."], 16, 280, 1, "Ice on a hill"],
	"storm": ["Storm shift", ["Snow all night and more on the way. Your route sheet is on the tablet.", "Everybody is in tonight. Take your route, most important streets first."], 48, 620, 2, "Storm shift"],
}
const WINTERS := {
	"priority": {"deep": 3.0, "hours": 3.0, "fall": 0.15, "temp": 27.0},
	"hydrant": {"deep": 4.0, "hours": 5.0, "fall": 0.1, "temp": 25.0},
	"brine": {"fall": 0.0, "temp": 29.0},
	"hill": {"deep": 0.1, "coat": 0.8, "sleet": 0.02, "temp": 28.0},
	"storm": {"deep": 1.5, "hours": 2.0, "fall": 0.8, "temp": 24.0},
}
const LASTS := 1.6                   # hours of storm the snow of a storm shift still has in it
const BUCKET := 1000.0               # pounds in the loader's bucket
const BITES := 7                     # shovels to clear a heap
const TRUCK_AT := Vector3(17.7, 0, 9.2)      # in the yard: where the loader reaches the hopper
const TANK_AT := Vector3(11.2, 0, 14.6)
const HEAP := Vector3(6.2, 0, 8.4)
const GUIDE := [
	["Stuck?", "Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone.\n\"Skip the drive\" on the Jobs page puts you at the start of the lane, and \"Back to the salt shed\" takes you back for more. The keys for the blade and the spreader are listed beside the wheel.\nThe shovel hangs on the right side of the truck. {map} shows your streets.\nIf you can't get out of a spot, press Esc and choose \"Put me back by the plow truck\"."],
	["What order", "Emergency routes first: the streets to the fire stations and the hospital. Then main streets, hills and school streets. Side streets last. When it keeps snowing, go back to the top of the sheet before you start on the side streets."],
	["Plow, then salt", "A pound of salt melts very little loose snow, so push the snow away first. Salt is for what the blade leaves behind. You can do both in one pass: the spreader is behind the blade."],
	["Which way to throw it", "Start at the middle of the street and work out to the curb, with the blade turned right. Turned left it throws snow in front of oncoming cars."],
	["How much salt", "The colder it is, the more it takes. Near 30 degrees, 100 or 200 pounds a lane mile does it. In the low 20s, 300. Below 15, salt hardly works: use the sand mix for grip. More than you need runs off into the river."],
	["Brine", "Salt water sprayed on a dry road before the storm keeps snow from bonding to it, so it plows off clean. Put it down before the first flakes. On top of snow it does little."],
	["Speed", "Plow at 20 to 30 mph. Faster and the blade rides up, the snow flies over mailboxes, and a raised manhole will stop you cold. Ice takes your brakes away: slow down early."],
	["Hydrants", "A bank left by the plow can hide a hydrant. Firefighters need three feet clear all the way around and a path to the street."],
]

var truck: PlowTruck
var route: SnowRoute
var panel: SnowPanel
var miles := 0.0                     # of lane plowed since the first day
var salted := 0.0                    # pounds
var slid := 0.0                      # drivers who slid, as it was
var would := 0.0                     # and as it would have been
var shovel := false                  # in hand
var queued := 0                      # buckets still to come
var filling := false                 # brine is running
var _loader: Node3D
var _arm: Node3D
var _tank: Node3D
var _in_hand: Node3D
var _loading := false
var _slid_t := 0.0
var _slid_at := 0.0
var _box_t := 0.0
var _felled: Array = []
var _iron: Array = []
var _next := {}
var _next_t := 0.0
var _plowed := {}                    # [street, block of it] -> [how often it was worked on, how it is]: everybody's
var _storms := {}                    # player -> the weather of the winter they work in: not this one's
var _field: SnowField                # whose streets those are


func _init() -> void:
	id = "snow"
	title = "Snow and ice"
	icon = "snow"
	group = "Public works"
	company = "City Highway Division"
	blurb = "Plow, salt and brine, most important streets first."
	pitch = "You keep the city moving in winter. Load salt at the yard, plow from the middle of the street out to the curb, and salt what the blade leaves. Lay brine before a storm, take the ice off a hill, dig out a hydrant, or work a whole storm from a route sheet."
	home = Maps.at("dpw")
	levels = ["Laborer", "Plow driver", "Senior plow driver", "Storm foreman", "Winter superintendent"]
	parts = {}
	tools = ["Hands", "Keys", "Thermometer"]
	vehicle = "plow truck"
	opinion = "What people say about winter roads"
	guide = GUIDE
	helper = SnowCoach.new()
	pages = SnowPages.new()


func _wire() -> void:
	panel = SnowPanel.new()
	panel.crew = self
	add_child(panel)
	GameState.deed.connect(func(what: String, _s: Variant, info: Variant) -> void:
		if mine() and what == "bump":
			blame(4 if float(info) < 6.0 else 8, "Hit something with the truck"))


func kinds() -> Dictionary:
	return KINDS


func alike(_kind: String) -> Array:
	return []


func tabs() -> Array:
	return ["Jobs", "Route", "Map", "Guide"] if practice else ["Jobs", "Route", "Map", "Office", "Guide"]


func outfit() -> void:
	var old := game.truck
	truck = PlowTruck.make() as PlowTruck
	truck.traffic = game.main.traffic
	truck.world = game.main.world
	truck.winter = game.winter
	game.add_child(truck)
	truck.global_transform = old.global_transform
	truck._basis_y = old.global_rotation.y
	game.truck = truck
	GameState.truck = truck
	old.set_cones(false)
	old.queue_free()
	truck.wanted.connect(_grab)
	truck.jolted.connect(_jolted)
	truck.emptied.connect(func() -> void: GameState.toast.emit("Empty. Head back to the yard for more.", "warn"))
	_yard()


func berth() -> Array:
	var b := base()
	return [b.at(37.5, 0.0, 4.0), Vector3.RIGHT] if b else []


# ---------------------------------------------------------------- what the others in the company see of it

func shared() -> Array:
	return [
		["snow.storm", _storms_now, func(k: int, v: Variant) -> void:
			if v == null:
				_storms.erase(k)
			else:
				_storms[k] = v
			_hear_storm(), false, func(_k: int, v: Array) -> Array: return v.map(func(x: float) -> float: return snappedf(x, 0.25)),
			func(k: Variant, v: Variant) -> bool: return k is int and k > 0 and (v == null or Winter.fits(v) and not v.is_empty())],
		["snow.streets", _plowed_now, func(k: Vector2i, v: Variant) -> void:
			_plowed_now()
			if v == null:
				_plowed.erase(k)
			else:
				_plowed[k] = v
				_put_block(k), false, func(_k: Vector2i, v: Array) -> int: return v[0], _block_fits],
	]


## A block of a street that there is, and as many cells as a street can have: see SnowField.cells_of.
func _block_fits(k: Variant, v: Variant) -> bool:
	var net: Dictionary = game.main.world.net
	if not k is Vector2i or k.x >= net.edges.size() or -1 - k.x >= net.nodes.size() or k.y < 0 or k.y > 1000:
		return false
	return v == null or v is Array and v.size() == 2 and Fit.whole(v[0], 1, 1 << 30) and v[1] is PackedFloat32Array and v[1].size() <= SnowField.BLOCK * 200 and Fit.finite(v[1])


## The host hears of everybody's winter here, and passes it on with the clock.
func _storms_now() -> Dictionary:
	_hear_storm()
	if not game.winter.on or game.winter.heard:
		return _storms
	var out := _storms.duplicate()
	out[Party.works.facts.me] = game.winter.wire()
	return out


func _hear_storm() -> void:
	if Party.host and (game.winter.heard or not _storms.is_empty()):
		game.winter.hear(_storms.values()[0] if not _storms.is_empty() else [])


func _plowed_now() -> Dictionary:
	var f := game.winter.field
	if f != _field:
		if _field != null:
			_plowed.clear()
		_field = f
		if f != null:
			for k: Vector2i in _plowed:
				_put_block(k)
	if f == null:
		return _plowed
	for all: Dictionary in [f.streets, f.corners]:
		for t: SnowField.Street in all.values():
			if not t.worked:
				continue
			for b in t.work.size():
				var k := Vector2i(t.e if t.node < 0 else -1 - t.node, b)
				if t.work[b] > 0 and (not _plowed.has(k) or _plowed[k][0] != t.work[b]):
					_plowed[k] = [t.work[b], f.cells_of(t, b)]
	return _plowed


func _put_block(k: Vector2i) -> void:
	var v: Array = _plowed[k]
	var t := _field.named(k.x) if _field != null else null
	if t != null and v.size() == 2 and v[0] is int and v[1] is PackedFloat32Array:
		_field.put_block(t, k.y, v[0], v[1])


func scenery() -> Array:
	return super() + ([_loader, _tank] + _felled.map(func(q: Array) -> Node: return q[1])).filter(func(n: Variant) -> bool: return is_instance_valid(n))


# ---------------------------------------------------------------- the yard

func _yard() -> void:
	if is_instance_valid(_loader) or base() == null:
		return
	_loader = Node3D.new()
	game.main.add_child(_loader)
	var m := PlowModels.loader()
	for k in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = m[k]
		if k == 0:
			_loader.add_child(mi)
		else:
			_arm = Node3D.new()
			_arm.position = Vector3(0, 1.45, -0.65)
			_loader.add_child(_arm)
			_arm.add_child(mi)
	_pose_loader(HEAP, 0.0)
	Usable.make(_loader, Vector3(0, 1.3, 0.4), Vector3(2.0, 2.2, 2.6), "Loader", _load, func() -> String:
		if not mine():
			return ""
		return "Stop after this bucket" if queued > 0 else ("Fill the hopper, %d lb a bucket" % int(BUCKET) if truck_in_place() else "Park the truck by the salt shed first")).reach = 4.0
	_tank = Node3D.new()
	game.main.add_child(_tank)
	var t := MeshInstance3D.new()
	t.mesh = PlowModels.brine_tank()
	_tank.add_child(t)
	_tank.global_position = _on_lot(TANK_AT)
	Usable.make(_tank, Vector3(0, 0.95, -1.1), Vector3(1.0, 1.4, 0.7), "Brine tank", _brine, func() -> String:
		if not mine():
			return ""
		return "Close the valve" if filling else ("Fill the truck's brine tanks" if truck_in_place() else "Park the truck by the salt shed first")).reach = 3.2


func _on_lot(p: Vector3) -> Vector3:
	var at := base().at(p.x, p.y, p.z)
	at.y = game.main.world.ground(at, at.y, at.y + 2.5)
	return at


func _pose_loader(p: Vector3, yaw: float) -> void:
	var at := _on_lot(p)
	var f := (base().at(p.x, 0, p.z - 1.0) - base().at(p.x, 0, p.z)).rotated(Vector3.UP, yaw)
	_loader.global_transform = Transform3D(Basis.looking_at(Vector3(f.x, 0, f.z).normalized()), at)


## Where the truck stands to be loaded: [place, the way it faces].
func dock() -> Array:
	return [_on_lot(TRUCK_AT), (base().at(1, 0, 0) - base().at(0, 0, 0)).normalized()]


func truck_in_place() -> bool:
	return base() != null and Vector2(truck.global_position.x - dock()[0].x, truck.global_position.z - dock()[0].z).length() < 3.2 and absf(truck.speed) < 0.2


func _load() -> void:
	if not mine():
		return
	if queued > 0:
		queued = 0
		return
	if not truck_in_place():
		GameState.toast.emit("The loader can't reach. Park alongside the salt shed.", "warn")
		return
	queued = ceili((PlowTruck.HOPPER - truck.hopper) / BUCKET - 0.05)
	if queued <= 0:
		GameState.toast.emit("The hopper is full.", "info")
		return
	if not _loading:
		_run_loader()


## One bucket after another: into the heap, back, round, and over the side of the hopper.
func _run_loader() -> void:
	_loading = true
	while queued > 0 and is_instance_valid(_loader) and mine():
		await _roll([[HEAP - Vector3(0, 0, 0.9), 0.0, -0.05, 1.0], [HEAP + Vector3(0, 0, 2.6), 0.0, 0.25, 1.2], [Vector3(9.0, 0, 12.0), -PI / 2.0, 0.35, 1.4], [Vector3(14.6, 0, 13.2), -PI / 4.0, 0.75, 1.5], [Vector3(16.7, 0, 13.0), 0.0, 0.80, 1.0]])
		if not truck_in_place() or not mine():
			break
		await _roll([[Vector3(16.7, 0, 12.5), 0.0, 0.62, 0.6]])
		truck.hopper = minf(PlowTruck.HOPPER, truck.hopper + BUCKET)
		_noise(truck.to_global(Vector3(0, 2.0, 1.0)), "fall")
		queued = maxi(0, queued - 1)
		await _roll([[Vector3(14.6, 0, 13.6), -PI / 4.0, 0.3, 1.0], [Vector3(9.0, 0, 12.0), -PI / 2.0, 0.0, 1.2], [HEAP + Vector3(0, 0, 2.6), 0.0, 0.0, 1.2]])
	queued = 0
	_loading = false


func _roll(way: Array) -> void:
	for q: Array in way:
		if not is_instance_valid(_loader):
			return
		var from: Vector3 = _loader.get_meta("at", HEAP)
		var yaw: float = _loader.get_meta("yaw", 0.0)
		var up: float = _arm.rotation.x
		var t := 0.0
		while t < 1.0 and is_instance_valid(_loader):
			t = minf(1.0, t + get_process_delta_time() / float(q[3]))
			var u := smoothstep(0.0, 1.0, t)
			_pose_loader(from.lerp(q[0], u), lerpf(yaw, q[1], u))
			_arm.rotation.x = lerpf(up, q[2], u)
			await get_tree().process_frame
		if is_instance_valid(_loader):
			_loader.set_meta("at", q[0])
			_loader.set_meta("yaw", q[1])


func _brine() -> void:
	if not mine():
		return
	if not filling and not truck_in_place():
		GameState.toast.emit("The hose doesn't reach. Park alongside the salt shed.", "warn")
		return
	filling = not filling


# ---------------------------------------------------------------- finding work

func _home() -> Vector2:
	var at: Vector3 = base().at(27.0, 0.0, 30.0) if base() else Vector3.ZERO
	return Vector2(at.x, at.z)


func _find_place(j: Dictionary) -> void:
	var f := SnowField.new(game.main.world.net)
	var r := SnowRoute.new(f)
	var ok := false
	match j.kind:
		"storm": ok = base() != null and r.plan_storm(int(base().d.e), _home(), _rng)
		"hill": ok = r.plan_street(_home(), _rng, true)
		"priority", "brine": ok = r.plan_street(_home(), _rng, false)
		"hydrant": ok = _find_hydrant(j, f)
	if not ok:
		return
	if j.kind != "hydrant":
		# Only what the sheet says is kept: the streets themselves are made again when the job is taken.
		j.sheet = r.streets
		var p: Vector3 = r.start(r.jobs[0])[0]
		j.at = p
		j.spot = r.streets[0].name


func _find_hydrant(j: Dictionary, f: SnowField) -> bool:
	var near := []
	for h: Array in game.main.world.net.get("water", {}).get("hydrants", []):
		if Vector2(h[0], h[2]).distance_to(_home()) < 1800.0:
			near.append(h)
	for i in 30:
		if near.is_empty():
			return false
		var h: Array = near[_rng.randi() % near.size()]
		var at := Vector2(h[0], h[2])
		for e: int in f.around(at, 12.0):
			var d: Dictionary = f.net.edges[e]
			var q := SnowField.beside(d, at)
			if absf(q[1]) > SnowField.half(d.cls) and q[0] > 20.0 and q[0] < float(d.len) - 20.0 and d.d != "rural":
				j.at = Vector3(h[0], h[1], h[2])
				j.edge = e
				j.along = q[0]
				j.across = q[1]
				j.spot = d.name
				return true
	return false


# ---------------------------------------------------------------- setting it up

func _set_the_scene() -> void:
	active.info = {"ends": LASTS if active.kind == "storm" else 0.0}
	slid = 0.0
	would = 0.0
	_slid_at = 0.0
	truck.reset()
	_drop_shovel()
	game.winter.begin(WINTERS[active.kind])
	var f := game.winter.field
	active.info.began = f.hours
	route = SnowRoute.new(f)
	for s: Dictionary in active.get("sheet", []):
		route.add(int(s.e), int(s.pri), s.why)
	route.sort()
	_iron = []
	if route.jobs.is_empty():
		_bury()
		return
	for m: Array in game.main.world.net.get("water", {}).get("manholes", []):
		# One in seven stands proud of the road since the frost.
		if posmod(hash(Vector2i(int(m[0]), int(m[2]))), 7) == 0:
			_iron.append(Vector3(m[0], m[1], m[2]))
	truck.castings = _iron


## The plow has been by, and there is a bank where the hydrant was.
func _bury() -> void:
	var f := game.winter.field
	var t := f.street(int(active.edge))
	for i in t.n:
		for k in t.m:
			t.loose[i * t.m + k] = 0.2 if t.strips[k][2] != "edge" else 1.0
		for side in 2:
			t.bank[side][i] = 0.45
		t.touch(i)
	active.info.bites = [BITES, BITES]


func _raise() -> void:
	if at_job or active.kind != "hydrant" or game.main.world.ground(active.at, -99.0) < -90.0:
		return
	at_job = true
	var e: Dictionary = game.winter.field.net.edges[int(active.edge)]
	var on_: Array = TrashRoute.on(e, active.along)
	var h: Vector3 = _lay(active.at)
	var out := Vector3(on_[0].x - h.x, 0, on_[0].y - h.z).normalized()
	for k in 2:
		var at := _lay(h + out * (0.05 if k == 0 else 1.25))
		var n := MeshInstance3D.new()
		n.mesh = PlowModels.mound(int(active.along) + k)
		_stand("heap%d" % k, n, at)
		n.rotation.y = k * 1.3
		var u := _use("dig%d" % k, at + Vector3(0, 0.35, 0), Vector3(1.5, 0.9, 1.5), "Snow over the hydrant" if k == 0 else "Bank between the hydrant and the street", Callable(), "", _dig.bind(k), func() -> String: return "Dig" if shovel else "You need the shovel from the truck", 0.7)
		u.reach = 3.2
		_show_heap(k)


## The ground at a hydrant, looked for from just above its foot: what is solid of a hydrant is far taller than the hydrant,
## and from higher up the snow would come to lie on top of that, or on something that hangs over the sidewalk.
func _lay(at: Vector3) -> Vector3:
	at.y = game.main.world.ground(at, at.y, at.y + 1.0)
	return at


func _dig(k: int) -> void:
	if active.is_empty() or active.kind != "hydrant" or int(active.info.bites[k]) <= 0:
		return
	if not shovel:
		GameState.toast.emit("The shovel hangs on the right side of the truck.", "warn")
		return
	active.info.bites[k] -= 1
	_noise(things["heap%d" % k].global_position, "rattle")
	_show_heap(k)
	if int(active.info.bites[k]) <= 0:
		GameState.toast.emit("There's the hydrant." if k == 0 else "Clear through to the street.", "good")


func _show_heap(k: int) -> void:
	var left := float(active.info.bites[k]) / BITES
	var n: Node3D = things["heap%d" % k]
	n.scale = Vector3(lerpf(0.75, 1.0, left), maxf(0.02, left), lerpf(0.75, 1.0, left))
	if left <= 0.0 and things.has("dig%d" % k):
		n.visible = false
		things["dig%d" % k].queue_free()
		things.erase("dig%d" % k)


func _grab(what: String) -> void:
	if what != "shovel":
		return
	if shovel:
		_drop_shovel()
		truck.has_shovel = true
		truck._parts.shovel.visible = true
		return
	if not truck.has_shovel:
		return
	shovel = true
	truck.has_shovel = false
	truck._parts.shovel.visible = false
	_in_hand = MeshInstance3D.new()
	(_in_hand as MeshInstance3D).mesh = PlowModels.shovel()
	game.player.cam.add_child(_in_hand)
	_in_hand.position = Vector3(0.28, -0.42, -0.55)
	_in_hand.rotation = Vector3(-0.35, 0.18, 0.1)


func _drop_shovel() -> void:
	shovel = false
	if is_instance_valid(_in_hand):
		_in_hand.queue_free()
	_in_hand = null


# ---------------------------------------------------------------- a job half done

## The streets are there from the start: only the heaps on a hydrant wait for the ground.
func built() -> bool:
	return true


func pack_job() -> Dictionary:
	var d := {"job": Unfinished.slim(active), "city": {}}
	if not game.winter.on or game.winter.heard:
		return {}
	d.field = game.winter.field.kept()
	d.truck = Unfinished.props(truck, ["angle", "rate", "two", "load_", "hopper", "tank", "thrown", "sanded", "gallons"])
	d.slides = [slid, would, _slid_at]
	d.felled = _felled.map(func(q: Array) -> Array: return [q[0], q[1].rotation.y])
	return d


## The blade is up and the spreader off, and the shovel hangs on the truck.
func unpack_job(d: Dictionary) -> bool:
	super(d)
	game.winter.field.keep(d.field)
	Unfinished.set_props(truck, d.truck)
	slid = d.slides[0]
	would = d.slides[1]
	_slid_at = d.slides[2]
	for q: Array in d.felled:
		_fell(q[0], q[1])
	if at_job:
		for k in 2:
			_show_heap(k)
	game.winter._white()
	return true


func _clear_the_scene() -> void:
	miles += _done_miles()
	salted += truck.thrown
	_tidy()
	_drop_shovel()
	truck.reset()
	truck.castings = []
	truck.boxes = []
	for q: Array in _felled:
		game.main.world.set_shown("mailbox", q[0], true)
		if is_instance_valid(q[1]):
			q[1].queue_free()
	_felled.clear()
	route = null
	_next = {}
	filling = false
	game.winter.end()


func _done_miles() -> float:
	if route == null:
		return 0.0
	return route.jobs.reduce(func(a: float, j: Dictionary) -> float: return a + float(route.field.lane_state(j.e, j.side, j.k).passed) * route.length(j) / 1609.0, 0.0)


func _more() -> Dictionary:
	return {"miles": miles, "salted": salted, "hopper": truck.hopper if truck else 0.0, "tank": truck.tank if truck else 0.0, "load": truck.load_ if truck else "salt"}


func _bring_back(d: Dictionary) -> void:
	miles = float(d.get("miles", 0.0))
	salted = float(d.get("salted", 0.0))
	if truck:
		truck.hopper = clampf(float(d.get("hopper", 0.0)), 0.0, PlowTruck.HOPPER)
		truck.tank = clampf(float(d.get("tank", 0.0)), 0.0, PlowTruck.TANK)
		truck.load_ = "sand" if d.get("load", "salt") == "sand" else "salt"


# ---------------------------------------------------------------- getting there

## What the truck still needs before it can work: "salt", "brine" or nothing.
func short() -> String:
	if active.is_empty() or active.kind == "hydrant" or truck == null:
		return ""
	if active.kind == "brine":
		return "brine" if truck.tank < 12.0 and not next_("brine").is_empty() else ""
	return "salt" if truck.hopper < 60.0 and not next_("treat").is_empty() else ""


## The next lane of the sheet that needs something.
func next_(what: String) -> Dictionary:
	if route == null:
		return {}
	return route.next(truck.global_position, -truck.global_basis.z, what)


## What to do next with the truck: [what, lane]. "plow" and "treat" go together where both are needed.
func todo() -> Array:
	if route == null or route.jobs.is_empty():
		return ["", {}]
	if active.kind == "brine":
		var j := next_("brine")
		return ["brine" if not j.is_empty() else "", j]
	var p := {} if active.kind == "hill" else next_("plow")
	var s := next_("treat")
	if p.is_empty():
		return ["treat" if not s.is_empty() else "", s]
	# Main streets are salted before side streets are plowed.
	if not s.is_empty() and int(s.pri) < int(p.pri):
		return ["treat", s]
	return ["plow", p]


func spot(j: Dictionary) -> Dictionary:
	if is_same(j, active) and not _next.is_empty() and route:
		return {"name": _next.name, "at": route.start(_next)[0]}
	return super(j)


func way_to(j: Dictionary) -> Vector3:
	return dock()[0] if is_same(j, active) and short() != "" else super(j)


func go_to(j: Dictionary) -> void:
	if is_same(j, active) and short() != "":
		await to_yard()
		return
	if not is_same(j, active) or j.kind == "hydrant":
		await super(j)
		return
	_next = todo()[1]
	if _next.is_empty():
		await super(j)
		return
	var to: Dictionary = _next
	var p := route.run_up(to)
	await game._travel(to.name, p[0], true, func() -> Array:
		_make_room(p[0])
		return p)
	game.winter.settle()


func to_yard() -> void:
	await game._travel("Public Works Yard", dock()[0], true, func() -> Array: return dock())
	game.winter.settle()


## Whoever would be where the truck now stands has gone by already.
func _make_room(at: Vector3) -> void:
	var t: Traffic = game.main.traffic
	for i in range(t.cars.size() - 1, -1, -1):
		if t.cars[i].pos.distance_to(at) < 22.0:
			t._remove(i)


func arrive() -> void:
	game.winter.settle()


func actions(_j: Dictionary) -> Array:
	if active.is_empty() or active.kind == "hydrant" or truck_in_place():
		return []
	var back := game.skips.way("Back to the salt shed", dock()[0], func() -> void:
		game.windows.close()
		to_yard())
	return [[back.text, back.act, false]]


# ---------------------------------------------------------------- while it goes on

func _work(delta: float) -> void:
	if filling:
		truck.tank = minf(PlowTruck.TANK, truck.tank + delta * 25.0)
		if truck.tank >= PlowTruck.TANK or not truck_in_place():
			filling = false
			GameState.toast.emit("The brine tanks are full." if truck.tank >= PlowTruck.TANK else "The hose came off when the truck moved.", "good" if truck.tank >= PlowTruck.TANK else "warn")
	if active.is_empty() or not game.winter.on:
		return
	var w := game.winter
	if active.kind == "storm":
		var gone := w.field.hours - float(active.info.began)
		var left := float(active.info.ends) - gone
		w.fall = 0.8 * clampf(left / 0.35, 0.0, 1.0)
		if left <= 0.0 and not active.info.has("over"):
			active.info.over = true
			GameState.toast.emit("The snow has stopped. Finish the sheet and you're done.", "good")
	_slid_t -= delta
	if _slid_t <= 0.0 and route and not route.jobs.is_empty():
		_slid_t = 1.0
		_count_slides()
	if truck.blade != "up" and absf(truck.speed) > 2.0 and truck.pushed > 0.03:
		if truck.angle < 0 and not truck.under.is_empty() and truck.under[0].e >= 0:
			blame(6, "Threw snow into the oncoming lane")
		if absf(truck.speed) > PlowTruck.PLOWS + 1.5:
			blame(4, "Plowed faster than 35 mph")
	_box_t -= delta
	if _box_t <= 0.0:
		_box_t = 4.0
		_find_boxes()


func _count_slides() -> void:
	var d := (route.field.hours - (_slid_at if _slid_at > 0.0 else route.field.hours)) * 3600.0
	_slid_at = route.field.hours
	if d <= 0.0:
		return
	for s: Dictionary in route.streets:
		var q := route.field.slides(s.e, d)
		slid += q[0]
		would += q[1]


func _find_boxes() -> void:
	if truck.driver == null:
		return
	var out := []
	var here := truck.global_position
	var w: World = game.main.world
	for k: Vector2i in w.near_squares():
		var n: Node = w._near[k].get_node_or_null("mailbox")
		if n == null or not n.has_meta("data"):
			continue
		var data: PackedFloat32Array = n.get_meta("data")
		for i in data.size() / 16:
			var at := Vector3(data[i * 16 + 3], data[i * 16 + 7], data[i * 16 + 11])
			if at.distance_to(here) < 120.0 and not _felled.any(func(q: Array) -> bool: return q[0].distance_to(at) < 0.5):
				out.append([at, true])
	truck.boxes = out


func _jolted(what: String, fast: float) -> void:
	if what == "casting":
		_noise(truck.to_global(Vector3(0, 0.3, PlowTruck.NOSE)), "crash")
		blame(4, "Hit a raised manhole at %d mph" % int(fast * 2.237))
		return
	for b: Array in truck.boxes:
		if b[1] or _felled.any(func(q: Array) -> bool: return q[0] == b[0]):
			continue
		_fell(b[0], _rng.randf() * TAU)
		_noise(b[0], "clunk")
	deed("mailbox")
	blame(5, "Knocked over a mailbox")


func _fell(at: Vector3, yaw: float) -> void:
	game.main.world.set_shown("mailbox", at, false)
	var n := MeshInstance3D.new()
	n.mesh = game.main.world._prefabs["mailbox"]
	game.main.add_child(n)
	n.global_position = at + Vector3(0, 0.08, 0)
	n.rotation = Vector3(0, yaw, 1.45)
	_felled.append([at, n])


func _look() -> void:
	_raise()
	_next_t -= 0.15
	if _next_t <= 0.0:
		_next_t = 0.6
		_next = todo()[1]


# ---------------------------------------------------------------- how it stands

func checks() -> Array:
	if active.kind == "hydrant":
		return [["Three feet clear around the hydrant", active.info.bites[0] <= 0], ["A path to the street", active.info.bites[1] <= 0], ["Shovel back on the truck", truck.has_shovel]]
	if route == null:
		return []
	var out := []
	if active.kind == "brine":
		out.append(["Brine down: %d%%" % int(route.progress().brined * 100.0), next_("brine").is_empty()])
	elif active.kind == "storm":
		for pri in [1, 2, 3]:
			if route.jobs.any(func(j: Dictionary) -> bool: return j.pri == pri):
				var p := route.progress(pri)
				var mine_ := route.jobs.filter(func(j: Dictionary) -> bool: return j.pri == pri)
				out.append(["%s: %d%% plowed, %d%% salted" % [["", "Emergency routes", "Main streets and hills", "Side streets"][pri], int(p.plowed * 100.0), int(p.treated * 100.0)], not mine_.any(func(j: Dictionary) -> bool: return route.left(j, "plow") or route.left(j, "treat"))])
	else:
		if active.kind != "hill":
			out.append(["Both sides plowed: %d%%" % int(route.progress().plowed * 100.0), not route.jobs.any(func(j: Dictionary) -> bool: return route.left(j, "plow"))])
		out.append(["Salt or sand down: %d%%" % int(route.progress().treated * 100.0), not route.jobs.any(func(j: Dictionary) -> bool: return route.left(j, "treat"))])
	out.append(["Blade up, spreader off", truck.stowed()])
	return out


func card_line(_j: Dictionary) -> String:
	var w := game.winter
	if active.kind == "hydrant":
		return "%d°F" % roundi(w.temp)
	var s := "%d°F. " % roundi(w.temp)
	if w.fall > 0.02:
		s += "%.1f in so far. " % w.field.fell
	return s + ("Brine %d gal" % int(truck.tank) if active.kind == "brine" else "Salt %s lb" % Hud.money(truck.hopper))


func hints() -> Array:
	return [[Keys.title("tablet"), "tablet"], [Keys.title("coach"), "walk me through"], [Keys.title("torch"), "light"]]


func marks() -> Array:
	return [[base().at(17.7, 0.0, 9.2), "Salt shed", Color("dfe6ee")]] if base() else []


## The sheet on the map: [the line, its color, how it is drawn]. White is still to plow, orange dashes are still to salt,
## and a thin green line is done.
func ribbons() -> Array:
	var out := []
	if route == null:
		return out
	for s: Dictionary in route.streets:
		var plow := false
		var treat := false
		for j: Dictionary in route.jobs:
			if j.e == s.e:
				plow = plow or active.kind not in ["brine", "hill"] and route.left(j, "plow")
				treat = treat or route.left(j, "brine" if active.kind == "brine" else "treat")
		var pts := PackedVector3Array()
		var p: Array = route.net.edges[s.e].pts
		for i in p.size() / 2:
			pts.append(Vector3(p[i * 2], 0, p[i * 2 + 1]))
		out.append([pts, Color.WHITE if plow else (Color("ff7a1a") if treat else UI.GREEN), "" if plow else ("dashes" if treat else "thin")])
	return out


# ---------------------------------------------------------------- the marks

## How close the salt was to what the cold asks for: 0 to 1, and what to say about it.
func salt_mark() -> Array:
	var sum := 0.0
	var n := 0.0
	for j: Dictionary in route.jobs:
		var s := route.field.lane_state(j.e, j.side, j.k)
		if s.treated > 0.0 and s.grit < 0.2:
			sum += s.dose / maxf(s.treated, 0.05)
			n += 1.0
	if n <= 0.0:
		return [1.0, ""]
	var each := sum / n
	var ok := SnowField.right_rate(game.winter.temp)
	# In a long storm a street is salted twice.
	var most: float = ok[1] * (1.8 if active.kind == "storm" else 1.15)
	var what := "%d lb of salt a lane mile" % roundi(each)
	if each > most:
		return [clampf(1.0 - (each / most - 1.0) * 1.2, 0.0, 1.0), what + ". %d would have done it" % roundi(ok[1])]
	if each < ok[0] * 0.9:
		return [clampf(each / ok[0], 0.0, 1.0), what + ". This cold it takes at least %d" % roundi(ok[0])]
	return [1.0, what + ", about right for %d°F" % roundi(game.winter.temp)]


func _craft(notes: Array) -> int:
	if active.kind == "hydrant":
		return 40
	if active.kind == "brine":
		var b: float = route.progress().brined
		notes.append([0, "%d gallons of brine" % roundi(truck.gallons)])
		return roundi(40.0 * clampf(b / 0.95, 0.0, 1.0))
	var p := route.progress()
	var s := salt_mark()
	var n := 0.0
	if active.kind == "storm":
		var saved := clampf((1.0 - slid / maxf(would, 0.01)) / 0.45, 0.0, 1.0)
		n = 20.0 * saved + 10.0 * route.progress(1).plowed + 10.0 * s[0]
		notes.append([0, "Cars that slid on your route: about %d. With nobody plowing: %d" % [ceili(slid), ceili(would)]])
		if saved < 0.9:
			notes.append([-roundi(20.0 * (1.0 - saved)), "Drivers waited a long time on the busy streets"])
	else:
		var got: float = p.treated if active.kind == "hill" else (p.plowed + p.treated) / 2.0
		n = 25.0 * clampf(got / 0.95, 0.0, 1.0) + 15.0 * s[0]
		if got < 0.93:
			notes.append([-roundi(25.0 * (1.0 - got / 0.95)), "Missed %d%% of the street" % roundi((1.0 - got) * 100.0)])
	if s[1] != "":
		notes.append([-roundi((10.0 if active.kind == "storm" else 15.0) * (1.0 - s[0])), s[1]])
	var hidden := _hidden_hydrants()
	if hidden > 0:
		notes.append([0, "%d hydrant%s under your banks. Somebody will have to dig" % [hidden, "s are" if hidden > 1 else " is"]])
	return roundi(n)


func _hidden_hydrants() -> int:
	var n := 0
	for h: Array in game.main.world.net.get("water", {}).get("hydrants", []):
		for s: Dictionary in route.streets:
			var q := SnowField.beside(route.net.edges[s.e], Vector2(h[0], h[2]))
			var t := route.field.street(s.e)
			if absf(q[1]) < t.wide + 2.5 and q[0] > t.s0 and q[0] < t.s1 and t.high(1 if q[1] > 0.0 else 0, t.cell(q[0])) > SnowField.BURIED:
				n += 1
				break
	return n
