class_name SweepCrew
extends StreetCrew
## Sweeping and storm work: the street maintenance side of Public Works. A sweeper from the same yard as the road crew
## goes along the curbs on their posted day, takes the leaves in the fall, and is tipped out in the yard. When a storm comes
## the same crew opens blocked drains, closes a street that is under water and cleans it up after: see StormWork.

const KINDS := {
	"route": ["Sweep a street", ["It's sweeping day on this side of the street, so most of the cars should be gone.", "The gutters on this one are full of sand and trash. It's posted for today."], 18, 240, 0, "Sweep a posted street"],
	"leaves": ["Leaf pickup", ["Everybody raked their leaves into the gutter. Get them before it rains and they end up in the drains.", "The leaves on this street are up to the curb. It'll take more than one load."], 26, 320, 1, "Pick up leaves"],
	"curve": ["Sand on a curve", ["The storm washed sand all over a curve, and somebody on a motorcycle almost went down on it.", "There's gravel across the road on a curve. Cars are sliding wide."], 12, 210, 0, "Clear sand off a curve"],
	"bikes": ["Clear a bike lane", ["There's glass and gravel all over the bike lane, and people are swinging out into traffic to get around it.", "I got a flat in the bike lane again. Nobody has swept it since winter."], 18, 230, 0, "Clear a bike lane"],
	"plaza": ["Sweep a plaza", ["There was a fair out front yesterday, and there are cups and confetti all over the pavement.", "The wind blew everybody's trash across the plaza. Can you get it clean before people show up?"], 20, 240, 0, "Sweep a plaza"],
	"alley": ["Sweep an alley", ["The alley behind us is full of cardboard and broken pallets, and now it's starting to smell.", "Trash day was windy. Half of it is still lying in the alley."], 16, 220, 0, "Sweep an alley"],
	"spill": ["Oil spill", ["A truck blew a hose and left oil all over the lane. Soak it up before somebody slides on it.", "There's a puddle of oil in the road, right where people brake."], 10, 190, 0, "Clean up an oil spill"],
	"drains": ["Blocked storm drains", ["It's pouring, and the water is standing in the street. The drains must be covered with leaves.", "People have to wade to their cars out here. Can somebody open the storm drains?"], 16, 260, 0, "Open blocked drains in the rain"],
	"flood": ["Flooded street", ["The low spot on this street is under water, and somebody is going to drive into it. Close it off.", "The street is flooded, and cars keep turning in and backing out. We need it closed until the water is gone."], 24, 420, 2, "Close a flooded street"],
	"inlets": ["Check the storm drains", ["There's rain coming. Go look at the drains on this street, and make sure they'll take it.", "This street floods every time it rains hard. Check the drains before the next one."], 18, 240, 0, "Check drains ahead of a storm"],
	"thaw": ["Sand after the thaw", ["The snow is gone, and all the sand the plows put down is still in the gutter.", "There's a whole winter of sand along this street. Pick it up before it ends up in the drains."], 16, 250, 0, "Sweep up winter sand"],
	"service": ["Clean the sweeper", ["We're not sweeping in this, so it's a good day to clean the sweeper. The hopper stinks, and the gutter brooms are about gone.", "While we're stuck in the yard, wash out the hopper and put new brooms and a filter on."], 20, 210, 0, "Service the sweeper"],
	"pretrip": ["Check the sweeper", ["Nobody has gone over the sweeper all week. Take a good look at it while it's in the yard.", "It has to pass before it goes out again. Walk around it, and fix what you find."], 12, 170, 0, "Look the sweeper over"],
}
const DRY := ["route", "leaves", "curve", "bikes", "plaza", "alley", "spill", "inlets", "thaw"]      # not in the rain, and not in snow
const WET := ["drains", "flood"]                 # only in the rain
const NOT_TODAY := ["route"]                     # posted for the day it was given out
const ON_FOOT := {"spill": true, "drains": true, "flood": true, "inlets": true}      # done with StormWork, all or most of it
## What each is swept from: [what lies there, the streets it can be, those with parked cars first, how many metres of them].
const ROUTES := {
	"route": ["street", [["side", "core"], ["collector", "minor", "local"]], 330.0],
	"leaves": ["leaves", [["local", "collector"]], 280.0],
	"curve": ["sand", [], 0.0],
	"bikes": ["grit", [], 300.0],
	"plaza": ["party", [], 0.0],
	"alley": ["alley", [["alley"]], 260.0],
	"thaw": ["sand", [["local", "collector"], ["minor", "local"]], 150.0],
}
const SMALL := ["bikes", "plaza", "alley"]      # done with the small sweeper
const DOCK := Vector3(22.0, 0, 9.2)          # in the yard: where the truck stands to be tipped out and to take water
const PIPE_AT := Vector3(22.0, 0, 6.3)
const OPEN := Rect2(12.4, 6.9, 18.0, 7.6)    # the open part of the yard round it, where a pile may lie
const FILLS := 20.0                          # gallons a second
const GUIDE := [
	["Stuck?", "Press {coach} on any job and you'll be walked through it: what to do next, why, and a ring around the spot. Press {coach} again to go it alone.\n\"Skip the drive\" on the job page puts you at the start of the next curb, and \"Back to the yard\" takes you back to tip out or get water. The keys for the brooms and the fan are listed beside the wheel.\n{map} shows which curbs are left.\nIf you can't get out of a spot, press Esc and choose \"Put me back by the sweeper\"."],
	["What does what", "The steel broom on the right digs the dirt out of the gutter and throws it in front of the pickup head. The head blows air down on one side and sucks it up on the other, and the fan carries everything into the hopper. You need all three: broom down, head down, fan on."],
	["Keep to the curb", "Drive with traffic, with the curb on your right. Stay about a foot and a half off it: closer and you scrub the tires, farther and the broom misses the gutter, which is where most of the dirt is."],
	["Speed", "Sweep at 5 to 10 mph. Faster and the broom skips and the head leaves a trail behind you. A second pass takes longer than going slowly once."],
	["Water", "Keep the water on whenever it's dry out. Without it you leave the sand behind but blow the fine dust into everybody's windows. A full tank does about a mile of curb.\nWhen it runs low, you can fill up at the yard or from a hydrant. On a damp street or in a drizzle you don't need any."],
	["Water from a hydrant", "Never open a hydrant yourself. Choose \"Call for a hydrant\" on the job page, or call the water department on the phone, and a water crew meets you at one near by.\nThey put a meter on it, and a backflow preventer, so nothing from your tank can ever get back into the drinking water. Park with the hydrant beside your door on the right, take the end of the fill hose, and hook it up. They open the hydrant slowly and close it slowly, because a sudden stop hits the mains like a hammer.\nTake the hose off before you drive."],
	["Rainy days", "Nobody sweeps in a downpour, in steady rain or in snow. The list has other work on those days: open blocked drains, close a street that floods, wash the sweeper out and put new brooms on it, or go over it before its next day out. The routes come back when it stops.\nIf the rain catches you in the middle of a street, you can call off the rest of it on the job page."],
	["Blocked drains", "In a storm the leaves wash onto the grates and the street fills up. Park just short of the drain so the truck is between you and traffic. Take the rake off the right side, pull the leaves off, and vacuum them up. If the grate is clear and the water still stands, the basin under it is full of sand, or the pipe behind it is blocked."],
	["The vacuum truck", "Somebody brings it out for blocked drains and takes the sweeper home, so there's nothing to fetch. Take the suction tube at the panel on the right side: the boom swings out over the curb and follows you, and the blower starts. Hold the tube in the basin until it's empty.\nFor a blocked pipe, take the jetting hose off the reel at the front bumper and feed it in. It washes the sand back into the basin, so go over that once more with the tube.\nPut everything back and let the boom come to rest before you drive. It only takes clean water from the pipe in the yard, and it's tipped out there like the sweeper."],
	["Flooded streets", "Close it before you do anything else. Six inches of water can take the steering away, and a foot can float a car. Set up the barricades from the side of the road at both ends, with the sign ahead of them, so nobody turns in. Then rake the drain clear. When the water is gone, sweep up the mud, and only then take the barricades down."],
	["Spills", "Shake granules over all of it, starting at the edges, and give them a minute. They turn dark when they're full. Then vacuum them up. Never wash oil down a drain."],
	["The small sweeper", "Bike lanes, alleys and plazas are too tight for the big truck, so somebody brings the small one out. It works the same way: brooms, head, fan, water. You sit in the middle, and it reaches as far to the left as to the right.\nKeep about a foot off the curb. Behind a row of posts there's just room for it, so line up before you go in, and go straight.\nOn a plaza, go up one row and back down the next, and overlap them a little. Direction doesn't matter there.\nIt only holds a yard and a half and sixty gallons, so check both before you leave the yard."],
	["Posted days", "Signs go up a few days ahead, and most people move their car. Go around the ones who didn't: ease out early, come back in once you're past. Nobody expects you to sweep under a parked car."],
	["The hopper", "It holds about seven yards. When it's full the fan has nowhere to put anything, so go and tip it out. In the yard, stop in the open with nothing behind you, lift the brooms and the head, and raise the hopper. Leaves fill it fast."],
]

var truck: SweeperTruck
var route: SweepRoute
var panel: SweepPanel
var work: DirtWork
var storm: StormWork
var hydrant: HydrantFill
var yard: YardWork
var miles := 0.0                     # of curb swept since the first day
var yards := 0.0                     # cubic yards picked up
var filling := false
var _kept := {"sweeper": [0.0, SweeperTruck.TANK], "vacuum": [0.0, VacTruck.CLEAN], "compact": [0.0, CompactTruck.DRUM]}      # what was in each truck when it was last out
var _pipe: Node3D
var _piles: Array = []               # [the pile, how much is in it]
var _next := {}
var _next_t := 0.0
var _off := ""                       # why nobody sweeps, as it was the last time somebody looked
var _off_t := 0.0
var _heard := {}                     # Vector2i(edge * 2 + side, block) -> [how often it was worked on, what it is, the cars left, how it is]


func _init() -> void:
	id = "sweep"
	title = "Sweeping and storm work"
	icon = "broom"
	group = "Public works"
	company = "City Highway Division"
	blurb = "Sweep the streets, open blocked drains and close the ones that flood."
	pitch = "You keep the streets clean and the storm drains open. Run a sweeper along the curb with the brooms down and the water on, ease around the cars that didn't move, watch the hopper fill, and tip it out in the yard. When a storm hits, you rake out blocked drains, close streets that are under water, and clean up the mud and sand after it."
	home = "dpw"
	levels = ["Laborer", "Sweeper operator", "Senior operator", "Street foreman", "Street superintendent"]
	parts = {}
	tools = ["Hands", "Keys", "Flashlight"]
	vehicle = "sweeper"
	opinion = "What people say about the streets"
	guide = GUIDE
	helper = SweepCoach.new()
	pages = SweepPages.new()


func _wire() -> void:
	work = DirtWork.new()
	work.game = game
	add_child(work)
	storm = StormWork.new()
	storm.crew = self
	storm.game = game
	add_child(storm)
	hydrant = HydrantFill.new()
	hydrant.crew = self
	hydrant.game = game
	add_child(hydrant)
	yard = YardWork.new()
	yard.crew = self
	yard.game = game
	add_child(yard)
	panel = SweepPanel.new()
	panel.crew = self
	add_child(panel)
	GameState.deed.connect(func(what: String, _s: Variant, info: Variant) -> void:
		if mine() and what == "bump":
			blame(4 if float(info) < 6.0 else 8, "Hit something with the %s" % vehicle))


func kinds() -> Dictionary:
	return KINDS


var _nowhere: Variant = null         # kinds this city has no place for

func planned() -> Array:
	if _nowhere == null:
		if game == null or game.main == null or game.main.world == null:
			return []
		var net: Dictionary = game.main.world.net
		_nowhere = []
		if not net.edges.any(func(d: Dictionary) -> bool: return d.cls == "alley"):
			_nowhere.append("alley")
		if not net.edges.any(func(d: Dictionary) -> bool: return d.get("bike") and DirtField.LANES.has(d.bike.k)):
			_nowhere.append("bikes")
		if not net.get("premises", []).any(func(d: Dictionary) -> bool: return DirtField.court(d).size != Vector2.ZERO):
			_nowhere.append("plaza")
		if not Maps.offers("snow"):
			_nowhere.append("thaw")
		if storm.bends().is_empty():
			_nowhere.append("curve")
	return _nowhere


## Only what this city has a place for.
func lessons() -> Dictionary:
	var all := super()
	var out := {}
	for l: String in all:
		if all[l][2] not in planned():
			out[l] = all[l]
	return out


func alike(_kind: String) -> Array:
	return []


func tabs() -> Array:
	return ["Jobs", "Route", "Map", "Guide"] if practice else ["Jobs", "Route", "Map", "Office", "Guide"]


func truck_tied() -> String:
	return "The fill hose is still on. Take it off first." if not active.is_empty() and hydrant and hydrant.on() and hydrant.info().hose else ""


func outfit() -> void:
	_bring_out("sweeper")
	_yard()


## The truck for a job: only the vacuum truck has a tube that goes down a basin and water to wash a pipe out.
static func rig(kind: String) -> String:
	return "vacuum" if kind in ["drains", "inlets"] else ("compact" if kind in SMALL else "sweeper")


## The truck that is out goes, and the other one stands there instead. What is in their tanks stays in each of them.
func _bring_out(which: String) -> void:
	var old := game.truck
	var who: Player = old.driver
	if is_instance_valid(truck) and truck == old:
		if truck.kind == which:
			return
		storm.put_away()
		_kept[truck.kind] = [truck.load_, truck.tank]
	truck = {"vacuum": VacTruck.make, "compact": CompactTruck.make}.get(which, SweeperTruck.make).call() as SweeperTruck
	vehicle = truck.called()
	truck.traffic = game.main.traffic
	truck.world = game.main.world
	truck.may_tip = _may_tip
	game.add_child(truck)
	truck.global_transform = old.global_transform
	truck._basis_y = old.global_rotation.y
	game.truck = truck
	GameState.truck = truck
	truck.load_ = _kept[which][0]
	truck.tank = _kept[which][1]
	old.set_cones(false)
	if who:
		old.driver = null
		truck.get_in(who)
	old.queue_free()
	truck.full.connect(func() -> void: GameState.toast.emit("It's full. Head back to the yard and tip it out.", "warn"))
	truck.dry_.connect(func() -> void: GameState.toast.emit("Out of water. Call for a hydrant on the job page, or fill up at the yard.", "warn"))
	truck.poured.connect(_pour)
	storm.fit(truck)


func berth() -> Array:
	var b := base()
	return [b.at(37.5, 0.0, 4.0), Vector3.RIGHT] if b else []


# ---------------------------------------------------------------- what the others in the company see of it

func shared() -> Array:
	return [["sweep.streets", _streets_now, _hear, false, func(_k: Vector2i, v: Array) -> int: return v[0], _fits]] + (hydrant.tables() if hydrant else [])


func _streets_now() -> Dictionary:
	if work == null or work.field == null:
		return _heard
	for c: DirtField.Curb in work.field.curbs.values():
		for b in c.work.size():
			var k := c.key(b)
			# Of somebody else's street only what was swept here is news.
			if c.work[b] > _heard[k][0] if _heard.has(k) else c.mine or c.work[b] > 0:
				_heard[k] = [c.work[b], c.kind, Array(c.stays), work.field.block(c, b), c.part]
	return _heard


func _hear(k: Vector2i, v: Variant) -> void:
	var at := Vector2i(k.x / 2, k.x % 2)
	if v == null:
		_heard.erase(k)
		var gone: DirtField.Curb = work.field.curbs.get(at) if work.field else null
		if gone and not gone.mine:
			for b in gone.work.size():
				_heard.erase(gone.key(b))
			work.drop(at)
		return
	_heard[k] = v
	var f := work.open()
	if not f.curbs.has(at):
		f.lay(at.x, at.y, v[1], PackedFloat32Array(v[2]), v[4]).mine = false
		work.begin()
	f.put_block(f.curbs[at], k.y, v[0], v[3])


## A stretch of a curb that there is, and as many cells as it can have.
func _fits(k: Variant, v: Variant) -> bool:
	if not k is Vector2i or not real(k.x / 2) or k.x < 0 or k.y < 0 or k.y > int(float(work.open().edge(k.x / 2).len) / DirtField.LONG / DirtField.BLOCK) + 1:
		return false
	return v == null or v is Array and v.size() == 5 and v[4] is Vector2 and v[4].is_finite() and Fit.whole(v[0], 0, 1 << 30) and v[1] is String and DirtField.KINDS.has(v[1]) and v[2] is Array and v[2].size() < 60 and v[2].all(func(s: Variant) -> bool: return Fit.num(s, 0.0, 20000.0)) and v[3] is PackedByteArray and v[3].size() <= DirtField.BLOCK * DirtField.M * 2


## Whether there is such a street, or such a row of a plaza.
func real(e: int) -> bool:
	var net: Dictionary = game.main.world.net
	return e >= 0 and e < net.edges.size() + net.get("premises", []).size() * 64 and not work.open().edge(e).is_empty()


func scenery() -> Array:
	return super().filter(func(n: Node) -> bool: return n != work) + ([_pipe] + _piles.map(func(q: Array) -> Node: return q[0])).filter(func(n: Variant) -> bool: return is_instance_valid(n))


# ---------------------------------------------------------------- the yard

func _yard() -> void:
	if is_instance_valid(_pipe) or base() == null:
		return
	_pipe = Node3D.new()
	game.main.add_child(_pipe)
	var mi := MeshInstance3D.new()
	mi.mesh = SweepModels.standpipe()
	_pipe.add_child(mi)
	_pipe.global_position = _on_lot(PIPE_AT)
	var to := base().at(PIPE_AT.x, 0, PIPE_AT.z + 1.0) - base().at(PIPE_AT.x, 0, PIPE_AT.z)
	_pipe.global_basis = Basis.looking_at(-Vector3(to.x, 0, to.z).normalized())
	Usable.make(_pipe, Vector3(0, 1.1, 0.15), Vector3(0.8, 1.3, 0.8), func() -> String: return "Water for the " + vehicle, _fill, func() -> String:
		if not mine():
			return ""
		return "Shut it off" if filling else ("Fill the tank" if in_yard() else "Park the %s beside it first" % vehicle)).reach = 3.2


func _on_lot(p: Vector3) -> Vector3:
	var at := base().at(p.x, p.y, p.z)
	at.y = game.main.world.ground(at, at.y, at.y + 2.5)
	return at


## Where the truck stands to be tipped out: [place, the way it faces].
func dock() -> Array:
	return [_on_lot(DOCK), (base().at(1, 0, 0) - base().at(0, 0, 0)).normalized()]


func in_yard() -> bool:
	return base() != null and Vector2(truck.global_position.x - dock()[0].x, truck.global_position.z - dock()[0].z).length() < 4.5 and absf(truck.speed) < 0.2


func _may_tip() -> String:
	if yard.on():
		# To be washed out it goes up empty too.
		return "" if active.kind == "service" and in_yard() else ("The hopper stays down for this one." if in_yard() else "Park the sweeper beside the water pipe first.")
	if truck.load_ < 0.05:
		return "There's nothing in the tank." if truck is VacTruck else "There's nothing in the hopper."
	if not in_yard():
		return "Tip it out in the yard, in the open space by the water pipe."
	var a := base().at(0, 0, 0)
	var x := base().at(1, 0, 0) - a
	var z := base().at(0, 0, 1) - a
	var p := truck.to_global(Vector3(0, 0, truck.spill)) - a
	if not OPEN.has_point(Vector2(p.dot(x), p.dot(z))):
		return "Something is in the way behind you. Turn the truck so the pile lands in the open."
	return ""


func _fill() -> void:
	if not mine():
		return
	if not filling and not in_yard():
		GameState.toast.emit("The hose doesn't reach. Park beside the water pipe.", "warn")
		return
	filling = not filling


## It lands behind the truck, and the pile grows.
func _pour(m3: float, at: Vector3) -> void:
	for q: Array in _piles:
		if is_instance_valid(q[0]) and Vector2(q[0].global_position.x - at.x, q[0].global_position.z - at.z).length() < 1.6:
			q[1] += m3
			_size(q)
			return
	_heap(at, m3)
	_noise(at, "fall")


func _heap(at: Vector3, m3: float) -> void:
	var n := MeshInstance3D.new()
	n.mesh = SweepModels.pile(_piles.size() % 3)
	game.main.add_child(n)
	at.y = game.main.world.ground(at, at.y, at.y + 2.0)
	n.global_position = at
	_piles.append([n, m3])
	_size(_piles[-1])


func _size(q: Array) -> void:
	(q[0] as Node3D).scale = Vector3.ONE * clampf(pow(float(q[1]) / 1.9, 1.0 / 3.0), 0.15, 1.9)


func _clear_piles() -> void:
	for q: Array in _piles:
		if is_instance_valid(q[0]):
			q[0].queue_free()
	_piles.clear()


# ---------------------------------------------------------------- finding work

func _home() -> Vector2:
	var at: Vector3 = base().at(27.0, 0.0, 30.0) if base() else Vector3.ZERO
	return Vector2(at.x, at.z)


func _find_place(j: Dictionary) -> void:
	if j.kind in YardWork.KINDS:
		yard.plan(j, _rng)
		return
	if not ROUTES.has(j.kind) or j.kind == "curve":
		storm.plan(j, _home(), _rng)
		return
	var q: Array = ROUTES[j.kind]
	var f := work.open()
	var l: Array
	match j.kind:
		"bikes": l = SweepRoute.plan_lanes(f.index, _home(), _rng, q[2])
		"plaza": l = SweepRoute.plan_plaza(f.net, _rng)
		"route": l = _signed(f, q[2])
		_: l = SweepRoute.plan(f.index, _home(), _rng, q[1], q[2])
	if l.is_empty():
		return
	if l[0] is Vector2i:
		j.sheet = l.map(func(k: Vector2i) -> Dictionary: return {"e": k.x, "side": k.y})
		l = [l[0].x]
	else:
		j.sheet = l.map(func(e: int) -> Dictionary: return {"e": e})
	var p: Array = TrashRoute.on(f.edge(l[0]), float(f.edge(l[0]).len) / 2.0)
	j.at = Vector3(p[0].x, f.height(l[0], 0, 0.0), p[0].y)
	j.spot = f.called(l[0])


## The sides of a street that are posted for now, or else for later today. Whoever practices it when no sign says today gets
## those of another day.
func _signed(f: DirtField, most: float) -> Array:
	var hour: float = game.signals.clock / 3600.0
	var all := SweepDays.signs(game)
	var today := SweepDays.left(game)
	var other := _rng.randi() % 5
	for l: Array in [today.filter(func(k: Vector2i) -> bool: return all[k][1] < hour + 0.75), today, all.keys().filter(func(k: Vector2i) -> bool: return all[k][0] == other), all.keys()]:
		var by := {}
		for k: Vector2i in l:
			by.get_or_add(k.x, []).append(k.y)
		var got := SweepRoute.plan_signs(f.index, _home(), _rng, most, func(e: int) -> Array: return by.get(e, []))
		if not got.is_empty():
			return got
	return []


## Whether the hours on the signs of a job are over.
func _late(j: Dictionary) -> bool:
	return j.kind == "route" and j.has("sheet") and not j.has("desk") and Vector2i(int(j.sheet[0].e), int(j.sheet[0].get("side", 0))) not in SweepDays.left(game)


# ---------------------------------------------------------------- setting it up

func _set_the_scene() -> void:
	active.info = {}
	var which := rig(active.kind)
	if truck.kind != which:
		_bring_out(which)
		if game.started:
			GameState.toast.emit({"vacuum": "This one needs the vacuum truck. Somebody from the yard brought it out.", "compact": "The big sweeper won't fit there. Somebody from the yard brought you the small one."}.get(which, "The big sweeper is back. Somebody took the other truck to the yard."), "info")
	truck.reset()
	_clear_piles()
	filling = false
	_lay()
	storm.begin()
	yard.begin()
	_next = {}


func _lay() -> void:
	var f := work.open()
	work.end(true)
	route = SweepRoute.new(f)
	for s: Dictionary in active.get("sheet", []):
		route.add(int(s.e), int(s.get("side", -1)))
	if ROUTES.has(active.kind):
		_dirty(ROUTES[active.kind][0])
	truck.dirt = f
	work.begin()


## Dirt on every street of the sheet, or on the part of it that is named there.
func _dirty(what: String) -> void:
	for j: Dictionary in route.jobs:
		var part := Vector2.ZERO
		for s: Dictionary in active.sheet:
			if int(s.e) == int(j.e) and s.has("from"):
				part = Vector2(s.from, s.to)
		work.field.lay(int(j.e), int(j.side), what, work.stayed(int(j.e), int(j.side)) if DirtField.KINDS[what].posted else PackedFloat32Array(), part)


## The water has gone and left something behind: the rest of the job is a route like any other.
func lay_sheet(what: String) -> void:
	route.jobs.clear()
	for s: Dictionary in active.sheet:
		route.add(int(s.e), int(s.get("side", -1)))
	_dirty(what)
	work.begin()


# ---------------------------------------------------------------- a job half done

## The curbs are there from the start. What is done on foot stands once the player is near. When all of that is done and
## only the hopper is left to empty, far away in the yard, there is nothing to wait for.
func built() -> bool:
	return not ON_FOOT.has(active.get("kind", "")) or storm.build() or storm.stage() == ""


func pack_job() -> Dictionary:
	if route == null:
		return {}
	var how := Unfinished.props(truck, ["load_", "tank", "dusty", "trail", "against", "swept", "picked", "brooms", "head", "fan", "water"])
	# The hose is back on its hook when this is taken up again, and there it is switched off.
	if storm.held == "hose":
		how.fan = false
	return {"job": Unfinished.slim(active), "city": {}, "curbs": work.field.kept(),
		"truck": how,
		"piles": _piles.map(func(q: Array) -> Array: return [q[0].global_position, q[1]])}


## The hopper is down.
func unpack_job(d: Dictionary) -> bool:
	super(d)
	storm.again()
	yard.again()
	hydrant.again()
	work.field.keep(d.curbs)
	Unfinished.set_props(truck, d.truck)
	for q: Array in d.piles:
		_heap(q[0], q[1])
	work.begin()
	return true


func _clear_the_scene() -> void:
	miles += truck.swept / 1609.0
	yards += truck.picked * 1.308
	storm.end()
	yard.end()
	hydrant.end()
	_tidy()
	_clear_piles()
	truck.reset()
	truck.dirt = null
	truck.under = []
	route = null
	_next = {}
	filling = false
	work.end(true)
	for k: Vector2i in _heard.keys():
		if not work.field.curbs.has(Vector2i(k.x / 2, k.x % 2)):
			_heard.erase(k)


func _more() -> Dictionary:
	return {"miles": miles, "yards": yards, "hopper": _inside("sweeper")[0], "tank": _inside("sweeper")[1], "vacuum": _inside("vacuum"), "compact": _inside("compact")}


func _inside(which: String) -> Array:
	return [truck.load_, truck.tank] if truck and truck.kind == which else _kept[which]


func _bring_back(d: Dictionary) -> void:
	miles = float(d.get("miles", 0.0))
	yards = float(d.get("yards", 0.0))
	var v: Array = d.get("vacuum", [0.0, VacTruck.CLEAN])
	var s: Array = d.get("compact", [0.0, CompactTruck.DRUM])
	_kept = {"sweeper": [clampf(float(d.get("hopper", 0.0)), 0.0, SweeperTruck.HOPPER), clampf(float(d.get("tank", SweeperTruck.TANK)), 0.0, SweeperTruck.TANK)],
		"vacuum": [clampf(float(v[0]), 0.0, VacTruck.DEBRIS), clampf(float(v[1]), 0.0, VacTruck.CLEAN)],
		"compact": [clampf(float(s[0]), 0.0, CompactTruck.BIN), clampf(float(s[1]), 0.0, CompactTruck.DRUM)]}
	if truck:
		truck.load_ = _kept[truck.kind][0]
		truck.tank = _kept[truck.kind][1]


# ---------------------------------------------------------------- getting there

## What to do next: "water", "tip", "sweep" or nothing, and the side of the street it is about.
func todo() -> Array:
	if route == null:
		return ["", {}]
	var now_ := storm.stage()
	if now_ not in ["", "sweep"]:
		return ["storm", {}]
	if yard.on():
		return ["yard" if yard.next()[0] != "" else "", {}]
	if active.get("kind", "") in ["spill", "drains", "inlets"]:
		return ["", {}]
	var j := {} if active.info.has("off") else route.next(truck.global_position, -truck.global_basis.z)
	if j.is_empty():
		return ["tip" if truck.load_ > 0.05 else "", {}]
	if truck.load_ > truck.room - minf(0.25, truck.room * 0.08):
		return ["tip", j]
	if hydrant.on():
		return ["hydrant", j]
	if truck.tank < 6.0 and not damp():
		return ["water", j]
	return ["sweep", j]


## The street is wet enough by itself that nothing has to be sprayed.
func damp() -> bool:
	return SweepDays.damp(game)


func spot(j: Dictionary) -> Dictionary:
	if is_same(j, active) and storm.on() and storm.stage() not in ["", "sweep"]:
		return {"name": j.spot, "at": storm.focus()}
	if is_same(j, active) and hydrant.on():
		return {"name": hydrant.street(), "at": hydrant.at()}
	if is_same(j, active) and not _next.is_empty() and route:
		return {"name": _next.name, "at": route.along(_next, 0.0)[0]}
	return super(j)


func way_to(j: Dictionary) -> Vector3:
	if is_same(j, active) and route != null:
		match str(todo()[0]):
			"tip", "water", "yard": return dock()[0]
			"hydrant": return hydrant.stand()[0]
	return super(j)


func go_to(j: Dictionary) -> void:
	if not is_same(j, active) or route == null:
		await super(j)
		return
	var q := todo()
	if q[0] == "storm":
		await go_stand(-1)
		return
	if q[0] in ["tip", "water", "yard"]:
		await to_yard()
		return
	if q[0] == "hydrant":
		await go_fill()
		return
	_next = q[1]
	if _next.is_empty():
		await super(j)
		return
	var p := route.run_up(_next)
	await game._travel(_next.name, p[0], true, func() -> Array:
		_make_room(p[0])
		return p)
	work.settle()


## To where the truck stands for work on foot. `end` is one end of a street that is to be closed.
func go_stand(end: int) -> void:
	var i := storm.next_item() if end < 0 and storm.stage() in ["close", "open"] else -1
	storm.put_away()
	var p := storm.stand_for(i) if i >= 0 else storm.stand(end)
	await game._travel(active.spot, p[0], true, func() -> Array:
		_make_room(p[0])
		return p)
	storm.build()
	work.settle()


## To the hydrant where the sweeper fills up.
func go_fill() -> void:
	var p := hydrant.stand()
	await game._travel(hydrant.street(), p[0], true, func() -> Array:
		_make_room(p[0])
		return p)
	work.settle()


func to_yard() -> void:
	await game._travel("Public Works Yard", dock()[0], true, func() -> Array: return dock())


## Whoever would be where the truck now stands has gone by already.
func _make_room(at: Vector3) -> void:
	var t: Traffic = game.main.traffic
	for i in range(t.cars.size() - 1, -1, -1):
		if t.cars[i].pos.distance_to(at) < 22.0:
			t._remove(i)


func arrive() -> void:
	work.settle()


func actions(_j: Dictionary) -> Array:
	if active.is_empty():
		return []
	var out := []
	if storm.stage() in ["close", "open"]:
		out.append(["To the other end of the street", func() -> void:
			game.windows.close()
			go_stand(1 - storm.near_end()), false])
	if hydrant.on():
		if hydrant.step() == "called" and not Party.on:
			out.append(["Wait for the water crew", func() -> void:
				game.windows.close()
				game.pass_time(2.0), true])
		if hydrant.info().mate and hydrant.info().fit < 1.0:
			out.append(["Ask for the city's own water crew", func() -> void:
				game.windows.close()
				hydrant.send_another(), false])
		if hydrant.info().flow <= 0.0 and not hydrant.info().hose:
			out.append(["Call off the water crew", func() -> void:
				game.windows.close()
				hydrant.call_off("Dispatch called the water crew off."), false])
	elif hydrant.cannot() == "" and not yard.on() and storm.stage() in ["", "sweep"] and not active.info.has("off"):
		out.append(["Call for a hydrant", func() -> void:
			game.windows.close()
			hydrant.call_(), todo()[0] == "water"])
	if can_call_off():
		out.append(["Call off the rest of this street", func() -> void:
			game.windows.close()
			call_off(), true])
	if not in_yard():
		var back := game.skips.way("Back to the yard", dock()[0], func() -> void:
			game.windows.close()
			to_yard())
		out.append([back.text, back.act, false])
	return out


func people() -> Array:
	if active.is_empty() or hydrant.on() or hydrant.cannot() != "" or yard.on():
		return []
	return [["Water department", "Ask for a crew to open a hydrant for you", func() -> void: hydrant.call_()]]


func pass_(m: float) -> void:
	super(m)
	hydrant.pass_(m * 60.0)


# ---------------------------------------------------------------- the weather

func suits(kind: String) -> bool:
	var off := SweepDays.off(game)
	if kind == "route" and SweepDays.left(game).is_empty():
		return false
	return kind in DRY if off == "" else (kind in YardWork.KINDS or kind in WET and off != "snow")


func notice() -> String:
	game.hud.unsay("Sweeping is ")          # the list says it better, and nothing has to lie over it
	if SweepDays.off(game) != "" and storm._was_sky < 0:
		return SweepDays.why(game)
	return "It's only drizzling, so you can sweep. The street is wet enough that you won't need your water." if game.main.sky.drizzling() else ""


## Looks now and then whether the rain has begun or stopped. The list of calls changes with it, except for what dispatch gave
## out by name.
func _watch_sky(delta: float) -> void:
	_off_t -= delta
	# A storm job brings its own weather along, and that says nothing about the day.
	if _off_t > 0.0 or storm._was_sky >= 0:
		return
	_off_t = 1.0
	var off := SweepDays.off(game)
	if off == _off:
		if not practice and not Party.helps() and open.any(_late):
			open.assign(open.filter(func(j: Dictionary) -> bool: return not _late(j)))
			fill()
		return
	var was := _off
	_off = off
	if not Party.helps() or practice:
		var n := open.size()
		open.assign(open.filter(func(j: Dictionary) -> bool: return j.has("desk") or suits(j.kind)))
		if was == "snow" and off == "" and "thaw" not in planned():
			# The plows have been out, so there's sand in the gutters now.
			var j := make("thaw")
			if spot(j).name != "":
				open.push_front(j)
				open.resize(mini(open.size(), 3))
		if n != open.size() or open.size() < 3:
			fill()
	if was != "" and off != "":
		return          # rain that turns into a storm, or into snow: it was said that nobody sweeps
	if can_call_off():
		GameState.toast.emit("%s You can call off the rest of this street on the job page." % ("The snow is too much for the brooms." if off == "snow" else "It's raining too hard to sweep."), "warn")
	elif active.is_empty() and game.windows.open_ == "":
		# An open list says it at the top.
		if off != "":
			GameState.toast.emit("Sweeping is off because of the %s. There's other work on the list." % ("snow" if off == "snow" else "rain"), "info")
		elif was != "":
			GameState.toast.emit("Sweeping is back on. There are routes on the list again.", "good")


## Whether the weather has ended the sweeping of the job in hand.
func can_call_off() -> bool:
	return not active.is_empty() and route != null and ROUTES.has(active.kind) and not active.info.has("off") and storm._was_sky < 0 and SweepDays.off(game) != "" and not checks()[0][1]


## The rest of the street waits for a dry day. What was swept is paid.
func call_off() -> void:
	if not can_call_off():
		return
	if hydrant.on() and not hydrant.info().hose:
		hydrant.call_off()
	active.info.off = "snow" if SweepDays.off(game) == "snow" else "rain"
	active.pay = float(active.pay) * (0.5 + 0.5 * route.progress())
	_next = {}
	GameState.toast.emit("Dispatch copies. Lift everything and bring the sweeper back to the yard.", "info")
	changed.emit()


## A street is posted for its day. What was not taken then has other signs now.
func morning() -> void:
	if not Party.helps():
		open.assign(open.filter(func(j: Dictionary) -> bool: return j.has("desk") or j.kind not in NOT_TODAY))
	super()


# ---------------------------------------------------------------- while it goes on

func _work(delta: float) -> void:
	_watch_sky(delta)
	if filling:
		truck.tank = minf(truck.cask, truck.tank + delta * FILLS)
		if truck.tank >= truck.cask or not in_yard():
			filling = false
			GameState.toast.emit("The water tank is full." if truck.tank >= truck.cask else "The hose came off when the truck moved.", "good" if truck.tank >= truck.cask else "warn")
	storm.work_on(delta)
	yard.work_on(delta)
	if active.is_empty() or route == null:
		return
	(game.main.traffic.obstacles as Array).append_array(in_the_way())
	# On foot in the street the lights of the truck are all there is between them and the traffic.
	truck.guard = storm.on() and storm.stage() != ""
	var wet := damp()
	if truck.raining and not wet and truck.brooms and not truck.water and truck.driver and truck.tank > 0.0:
		GameState.toast.emit(Keys.fill("The street has dried up. Turn the water on with {sweep_water}, or you'll raise dust."), "warn")
	truck.raining = wet
	if truck.dusty > 40.0:
		blame(6, "Swept with no water and left everyone in a cloud of dust")
	if truck.against > 25.0:
		blame(8, "Swept against the traffic")
	if truck.trail > 60.0:
		blame(4, "Swept too fast and left a trail")


func in_the_way() -> Array:
	return storm.obstacles() + hydrant.obstacles() if storm else []


func _look() -> void:
	storm.build()
	_next_t -= 0.15
	if _next_t <= 0.0:
		_next_t = 0.6
		_next = todo()[1]


# ---------------------------------------------------------------- how it stands

func checks() -> Array:
	if route == null:
		return []
	if yard.on():
		return yard.checks()
	if active.info.has("off"):
		return [["The rest is called off because of the %s" % active.info.off, true], ["Hopper empty", truck.load_ < 0.05], ["Brooms up, hopper down, everything off", truck.stowed()]]
	if storm.on():
		var l := storm.checks()
		return l + [["Hopper empty", truck.load_ < 0.05], ["Brooms up, hopper down, everything off", truck.stowed()]] if active.kind == "flood" else l
	return [["%s swept: %d%%" % [{"plaza": "The whole plaza", "alley": "Both sides", "bikes": "The bike lanes"}.get(active.kind, "Both curbs"), int(route.progress() * 100.0)], not route.jobs.any(func(j: Dictionary) -> bool: return route.left(j))],
		["Hopper empty", truck.load_ < 0.05],
		["Brooms up, hopper down, everything off", truck.stowed()]]


func card_line(_j: Dictionary) -> String:
	if yard.on():
		return yard.card()
	if hydrant.on() and hydrant.step() in ["called", "fitting"]:
		return "Water crew on the way" if hydrant.step() == "called" else "Water crew at the hydrant"
	if storm.on() and storm.card() != "":
		return storm.card()
	return "%s %d%%. Water %d gal" % ["Tank" if truck is VacTruck else "Hopper", roundi(truck.load_ / truck.room * 100.0), int(truck.tank)]


func hints() -> Array:
	return [[Keys.title("tablet"), "tablet"], [Keys.title("coach"), "walk me through"], [Keys.title("torch"), "light"]]


func marks() -> Array:
	return [[base().at(DOCK.x, 0.0, DOCK.z), "Sweeper yard", Color("dfe6ee")]] if base() else []


## The curbs on the map: orange is still to sweep, a thin green line is done.
func ribbons() -> Array:
	var out := []
	if route == null:
		return out
	for j: Dictionary in route.jobs:
		var pts := PackedVector3Array()
		var l := route.length(j)
		for i in maxi(2, ceili(l / 20.0)):
			pts.append(route.along(j, l * i / maxi(1, ceili(l / 20.0) - 1))[0])
		out.append([pts, Color("ff7a1a")] if route.left(j) else [pts, UI.GREEN, "thin"])
	return out


# ---------------------------------------------------------------- the marks

func _craft(notes: Array) -> int:
	if yard.on():
		return 40
	if active.info.has("off"):
		notes.append([0, "Called off because of the %s with %d%% swept" % [active.info.off, roundi(route.progress() * 100.0)]])
		return 40
	if storm.on():
		var n_ := storm.craft()
		if active.kind == "flood" and route.progress() < 0.94:
			notes.append([roundi(n_) - 40, "Left %d%% of the mud in the street" % roundi((1.0 - route.progress()) * 100.0)])
		return roundi(n_)
	var got := route.progress()
	var n := 32.0 * clampf(got / 0.94, 0.0, 1.0)
	notes.append([0, ("%.1f miles swept, %.1f cubic yards" if active.kind in SMALL else "%.1f miles of curb, %.1f cubic yards") % [truck.swept / 1609.0, truck.picked * 1.308]])
	if got < 0.94:
		notes.append([roundi(n) - 32, "Left %d%% of the dirt in the street" % roundi((1.0 - got) * 100.0)])
	# Going over the same curb again and again costs time, water and brooms.
	var whole := route.jobs.reduce(func(a: float, j: Dictionary) -> float: return a + route.length(j), 0.0) as float
	var over := clampf((truck.swept / maxf(whole, 1.0) - 1.25) / 0.75, 0.0, 1.0)
	if over > 0.1:
		notes.append([-roundi(8.0 * over), "Went over the same curb more than once"])
	return roundi(n + 8.0 * (1.0 - over))
