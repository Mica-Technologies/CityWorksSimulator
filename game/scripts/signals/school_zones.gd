class_name SchoolZones
extends Node3D
## The school zones of a map, as world.json has them (tools/world/schools.mjs): which stretches of which streets are slower
## while children come and go, and the beacon at each end that says when. A map without any has nothing here.
##
## The beacons go by `SchoolDays`, as far as their own clocks and lists have it right. Traffic goes by the beacons, by what
## drivers see of them: `on` of each way says it.

## Something was done at one: a deed, as GameState.deed tells it of a signal.
signal done(w: Way, what: String, info: Variant)

const FIRST := 8000                   # the number of the first of them among all places that a technician is sent to
const NEAR := 45.0                    # so near somebody can soon touch it
## What can be wrong with the schedule, in the state of a post: `clock` so many minutes off, `plan` another one than the school's,
## and `year` when its list of special days is an old one.
const OURS := ["clock", "plan", "year"]
const PLANS := ["SCHOOL", "SUMMER", "NONE"]

## One way through a zone, from the post where it begins. A technician can be sent to it, so it has what is asked of a signal
## as well: `id`, `at`, `d` and `notes`.
class Way:
	var id := 0
	var at := Vector3.ZERO
	var d := {}
	var notes: Array[String] = []
	var side := ""                    # which end of the zone: "north", "east", "south" or "west"
	var others: Array[Way] = []       # the other ends
	var zone: Dictionary
	var dir := 0                      # its place in the zone's `ways`
	var post: SolarPost
	var speed := 9.0                  # meters a second, while it flashes
	var run: Array                    # the streets it takes: {e, dir, s: [from, to]}
	var on := false
	var state: Dictionary:
		get: return post.state

	## Whether all of it is as it should be, but for the door.
	func fine() -> bool:
		return post.fine(OURS)

	func ends() -> Array[Way]:
		var out: Array[Way] = [self]
		out.append_array(others)
		return out

	## Whether that can be the state of this one: it may come from another computer or out of a file.
	func fits(s: Variant) -> bool:
		return s is Dictionary and s.size() <= 12 and s.keys().all(func(k: Variant) -> bool:
			if not k is String:
				return false
			match k:
				"clock": return Fit.whole(s[k], -1440, 1440)
				"plan": return s[k] is String and s[k] in ["SUMMER", "NONE"]
				"year": return s[k] is String and s[k] == "LAST"
			return post.fits(k, s[k]))

var signals: Signals
var zones: Array = []
var ways: Array[Way] = []
var list: Array[Way]:                 # as every sort of place calls it: see Roadside
	get: return ways
var day := 0                          # from the first Monday on: the game says it
var on := 0                           # how many ways are slow now
var _net: Dictionary
var _second := -1
var _was := -1.0


func setup(net: Dictionary, s: Signals) -> void:
	signals = s
	_net = net
	zones = net.get("schools", [])
	for z: Dictionary in zones:
		for k: int in z.ways.size():
			var w := Way.new()
			w.zone = z
			w.dir = k
			w.run = z.ways[k].run
			w.speed = float(z.mph) * 0.44704
			w.id = FIRST + ways.size()
			w.post = _beacon(z, k)
			w.at = w.post.position
			w.post.pages = _pages(w)
			w.post.done.connect(_done.bind(w))
			ways.append(w)
			Boot.breathe()
	for w in ways:
		w.others.assign(ways.filter(func(q: Way) -> bool: return q != w and q.zone == w.zone))
		var out := w.at - (w.others[0].at if not w.others.is_empty() else w.at - w.post.basis.z)
		w.side = (("east" if out.x > 0.0 else "west") if absf(out.x) > absf(out.z) else ("south" if out.z > 0.0 else "north"))
		# The post stands behind the curb, on the right of those who drive in: that is the way a truck comes to it.
		var h := w.post.basis.z
		var by := w.at + h.cross(Vector3.UP) * -3.6
		w.d = {"name": "%s zone, %s end" % [w.zone.name, w.side], "poles": [{"p": w.zone.ways[w.dir].beacon.p}],
			"approaches": [{"heading": [h.x, h.z], "stop": [by.x, w.at.y - 0.15, by.z], "lanes": [{"o": 0.0}]}]}
	set_process(not ways.is_empty())
	refresh()


func _beacon(z: Dictionary, k: int) -> SolarPost:
	var b: Dictionary = z.ways[k].beacon
	var post := SolarPost.new()
	post.transform = Transform3D(Basis.looking_at(Vector3(b.f[0], 0, b.f[1]), Vector3.UP), Vector3(b.p[0], b.p[1], b.p[2]))
	add_child(post)
	var heads := []
	for h: Array in b.heads:
		heads.append(Vector2(h[0], h[1]))
	# Yellow housings where the zone goes by the beacons, black over the set of signs of the west.
	post.setup({"heads": heads, "south": post.basis.inverse() * Vector3(0, 0, 1), "body": "yellow" if z.kind == "flash" else "black", "lamps": hash(z.id)})
	return post


## For the traffic, before it lays out its lanes: {edge * 2 + which way: [[from, to along the street, Way], …]}.
func stretches() -> Dictionary:
	var out := {}
	for w in ways:
		for q: Dictionary in w.run:
			var k := int(q.e) * 2 + int(q.dir)
			if not out.has(k):
				out[k] = []
			out[k].append([float(q.s[0]), float(q.s[1]), w])
	return out


func _process(_delta: float) -> void:
	var c := signals.clock
	if c == _was:
		return
	_was = c
	if int(c) != _second:
		refresh()
	elif on > 0:
		for w in ways:
			if w.on:
				w.post.show_(c)


## Looks at the clock and the day at once.
func refresh() -> void:
	var c := signals.clock
	_second = int(c)
	on = 0
	var pl := GameState.player
	for w in ways:
		w.post.wanted = believes(w)
		w.post.show_(c)
		w.on = w.post.flashing
		if w.on:
			on += 1
		if pl:
			w.post.near(pl.global_position.distance_squared_to(w.at) < NEAR * NEAR)


# ---------------------------------------------------------------- what a post takes the time and the day for

## The time and the day by its own clock: [day, minute].
func reads(w: Way) -> Array:
	var m := signals.clock / 60.0 + float(w.post.state.get("clock", 0))
	return [day + floori(m / 1440.0), fposmod(m, 1440.0)]


## What sort of day it is by its own list. Last year's has none of the special days.
func takes_for(w: Way, which: int) -> String:
	var what := SchoolDays.kind(which)
	return SchoolDays.FULL if w.post.state.has("year") and what != SchoolDays.WEEKEND else what


## Whether it should flash now, as far as it knows.
func believes(w: Way) -> bool:
	if w.post.state.has("plan"):
		return false
	var now := reads(w)
	return SchoolDays.hours(w.zone.id, takes_for(w, now[0])).any(func(q: Array) -> bool: return now[1] >= q[0] and now[1] < q[1])


func _pages(w: Way) -> Array:
	var s := w.post
	return [
		["CLOCK", func() -> Array:
			var now := reads(w)
			return ["%s  %s" % [Career.DAYS[posmod(now[0], 7)].to_upper(), SchoolDays.said(now[1])], "SET: COPY THE TIME", "FROM YOUR PHONE"],
			func() -> void: change(w, "clock", null),
			func() -> String: return "Your phone says %s. Set the clock to that" % SchoolDays.said(signals.clock / 60.0)],
		["DAY PLAN", func() -> Array:
			var name_: String = s.state.get("plan", "SCHOOL")
			if name_ != "SCHOOL":
				return ["PLAN: " + name_, "NEVER FLASHES"]
			return ["PLAN: SCHOOL"] + SchoolDays.hours(w.zone.id, SchoolDays.FULL).map(func(q: Array) -> String: return "%s-%s" % [SchoolDays.said(q[0]), SchoolDays.said(q[1])]),
			func() -> void:
				# The empty one is only what a new controller comes with.
				change(w, "plan", null if s.state.has("plan") else "SUMMER"),
			"Change the plan"],
		["SPECIAL DAYS", func() -> Array:
			if s.state.has("year"):
				return ["LIST: LAST YEAR", "NOTHING AHEAD"]
			var n := SchoolDays.next_special(day)
			return ["LIST: THIS YEAR", "NEXT: IN %d DAY%s" % [n, "" if n == 1 else "S"], SchoolDays.SAYS[SchoolDays.kind(day + n)].to_upper().get_slice(",", 0)],
			func() -> void: change(w, "year", null),
			"Load this year's list from your phone"],
	]


func _done(what: String, info: Variant, w: Way) -> void:
	if what == "new_unit":
		# Midnight of some day, no plan and no list.
		var s := w.post.state.duplicate(true)
		s.merge({"clock": -int(signals.clock / 60.0) - 1, "plan": "NONE", "year": "LAST"}, true)
		put(w, s)
		return
	done.emit(w, what, info)


## By its number among all places, or null.
func find(id: Variant) -> Way:
	return ways[int(id) - FIRST] if id is int and id >= FIRST and id < FIRST + ways.size() else null


## Makes one as `state` says, and shows it. An empty one is as it was put up.
func put(w: Way, state: Dictionary) -> void:
	if state.get("clock", 1) == 0:
		state.erase("clock")
	w.post.put(state)
	refresh()


## Changes one thing of it, or puts it right with null.
func change(w: Way, what: String, v: Variant) -> void:
	w.post.change(what, v)
	refresh()


## All that are not as they were put up, by number.
func changed() -> Dictionary:
	var out := {}
	for w in ways:
		if not w.post.state.is_empty():
			out[w.id] = w.post.state
	return out


## The same as a table for the Ledger: everybody in the city sees the same beacon dark and the same box open.
func table() -> Array:
	return ["signal.schools", changed, func(k: int, v: Variant) -> void: put(find(k), (v as Dictionary).duplicate(true) if v else {}), false, Callable(),
		func(k: Variant, v: Variant) -> bool: return find(k) != null and (v == null or find(k).fits(v))]


## What can be touched at one, there at once and not in a second: for somebody who stands at it.
func at_hand(w: Way) -> SolarBox:
	w.post.near(true)
	return w.post.box


## A school near here to which children go now, or from which they come: [zone, 1 to school or -1 home]. Empty: none.
func rush(at: Vector3, far: float) -> Array:
	for z: Dictionary in zones:
		if not z.has("node"):
			continue
		var p: Array = _node(z).p
		if absf(p[0] - at.x) > far or absf(p[-1] - at.z) > far:
			continue
		var way := SchoolDays.rush(z.id, day, signals.clock / 60.0)
		if way != 0:
			return [z, way]
	return []


func _node(z: Dictionary) -> Dictionary:
	return _net.nodes[int(z.node)]
