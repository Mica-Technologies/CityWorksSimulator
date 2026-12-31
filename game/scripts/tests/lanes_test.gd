extends Node3D
## Wide streets as they are driven, without a window, on a map built from tools/world/maps/southwest_test.mjs:
##   godot --headless --path game res://scenes/lanes_test.tscn -- --test [--map=southwest_test] [--minutes=6] [--seed=1] [--at=<part of a signal's name>]
## At every signal cars go every way and use every lane that goes straight on; nobody turns left before the arrow is
## green; those who cross each other's way never meet; and nobody waits for ever.

## A car moving into another is counted once for each pair, whichever way the two are going.
const HALF_WIDE := 0.9
## Who could not stop any more at the yellow may be over the line this long after it: everybody has red then.
const LATE := 1.0
## No more signals than this on a large map.
const MOST := 40

var fails := 0
var checks := 0
var world := World.new()
var signals := Signals.new()
var traffic := Traffic.new()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var id := "southwest_test"
	var minutes := 6.0
	var seed_ := 1
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			id = a.trim_prefix("--map=")
		if a.begins_with("--minutes="):
			minutes = a.trim_prefix("--minutes=").to_float()
		if a.begins_with("--seed="):
			seed_ = a.trim_prefix("--seed=").to_int()
		if a.begins_with("--at="):
			only = a.trim_prefix("--at=")
	# The same cars on every run.
	Dice.again(seed_)
	# Asked for a map that is not there, the game gives another.
	var info := Maps.find(id)
	if info.get("id", "") != id:
		print("%s is not built: node tools/world/build.mjs %s" % [id, id])
		get_tree().quit(1)
		return
	add_child(world)
	world.setup(info)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(signals)
	signals.setup(world.net, 10.0 * 3600.0)
	signals.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(traffic)
	traffic.setup(world.net, signals)
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	traffic.hour = 17.0
	var sites := signals.corners.filter(func(x: SignalSite) -> bool: return only == "" or x.d.name.contains(only))
	if sites.size() > MOST:
		print("  only the first %d of %d signals" % [MOST, sites.size()])
	for s: SignalSite in sites.slice(0, MOST):
		_at(s, minutes)
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _at(s: SignalSite, minutes: float) -> void:
	traffic.clear()
	traffic._rng.seed = Dice.city.randi()
	signals.focus = s.at
	signals.refresh()
	signals.finish()
	traffic.focus = s.at
	traffic.populate()
	var lanes := {}
	for a: Dictionary in s.approaches:
		for x: Dictionary in a.lanes:
			lanes[int(x.id)] = {"ap": a, "n": 0}
	var was := {}
	var dark := {}                   # approach and lane kind -> seconds it has been red
	var meets := {}
	var early := 0
	var red := 0
	var turned := {"L": 0, "T": 0, "R": 0}
	var stood := 0.0
	var by := ""
	# A crosswalk between two corners has a phase that only its button calls: somebody presses it every minute and a half.
	var alone := -1 if s.d.approaches.any(func(a: Dictionary) -> bool: return int(a.phase) == 4) or not s.ctl.prog.ped_use[4] or s.approaches.size() > 2 else 4
	var walks := 0
	var walking := false
	for i in int(minutes * 60.0 / Traffic.STEP):
		if alone > 0:
			if i % int(90.0 / Traffic.STEP) == 0:
				s.ctl.ped_button[alone] = 1
			var now: bool = s.ctl.ped[alone] == Controller.WALK
			walks += int(now and not walking)
			walking = now
		if i % 2 == 0:
			# Those further off that wake up are up to date at once, not when there is time: that would differ from run to run.
			signals.finish()
			signals._process(Traffic.STEP * 2.0)
		traffic._step()
		for a: Dictionary in s.approaches:
			for left: bool in [false, true]:
				var key := [int(a.phase), left]
				dark[key] = dark.get(key, 0.0) + Traffic.STEP if s.aspect(a, left) == "R" else 0.0
		for c in traffic.cars:
			var on := c.link.is_empty()
			if not on and was.get(c.uid, -1) == c.lane and lanes.has(c.lane):
				# Over the line in this step.
				var q: Dictionary = lanes[c.lane]
				q.n += 1
				turned[c.link.mv] += 1
				if c.link.mv == "L" and q.ap.left == "protected" and c.owed <= 0.0:
					var after: float = dark[[int(q.ap.phase), true]]
					if after > LATE:
						early += 1
						print("    a %s turned left from the %s %.1f s into the red, at %.1f m/s" % [c.kind, q.ap.bound, after, c.v])
				if c.link.mv == "T":
					var since: float = dark[[int(q.ap.phase), false]]
					if since > LATE:
						red += 1
						print("    a %s went straight on from the %s %.1f s into the red, at %.1f m/s of %.1f" % [c.kind, q.ap.bound, since, c.v, traffic.lane(c.lane).speed])
			was[c.uid] = c.lane if on else -1
			if on and c.stopped > stood and lanes.has(c.lane):
				stood = c.stopped
				by = "%s from the %s" % [traffic.lane(c.lane).mv, lanes[c.lane].ap.bound]
		if i % 6 == 0:
			_meet(s, meets)
	# How many drivers turn, and from which of two lanes, is Traffic's to choose: a quiet turn lane is only told of.
	var empty := 0
	var quiet := 0
	var fed := {}
	for l: Dictionary in world.net.lanes:
		for w: Dictionary in l.get("next", []):
			for to in w.to:
				fed[int(to)] = true
	for id: int in lanes:
		if lanes[id].n == 0:
			# On a quiet street, or one that comes in over the edge of the map, it is chance whether anybody appears.
			var busy: bool = float(world.net.edges[traffic.lane(id).edge].vol) >= 20000.0 and fed.has(id)
			if busy and traffic.lane(id).next.any(func(w: Dictionary) -> bool: return w.mv == "T"):
				empty += 1
				print("    nobody took lane %d, %s from the %s" % [id, traffic.lane(id).mv, lanes[id].ap.bound])
			else:
				quiet += 1
	if quiet > 0:
		print("    %d turn lanes or quiet lanes nobody took" % quiet)
	print("  %s: %d left, %d straight on, %d right in %.0f minutes; the longest wait %.0f s (%s)" % [s.d.name, turned.L, turned.T, turned.R, minutes, stood, by])
	if alone > 0:
		print("  %s: %d walks" % [s.d.name, walks])
		check(walks >= int(minutes / 1.5) - 1, "%s: people get to walk: %d times" % [s.d.name, walks])
	# At a crosswalk between two corners there is only straight on.
	var ways: Dictionary = {}
	for id: int in lanes:
		for w: Dictionary in traffic.lane(id).next:
			ways[w.mv] = true
	check(ways.keys().all(func(mv: String) -> bool: return turned.get(mv, 1) > 0), "%s: cars go every way: %s" % [s.d.name, turned])
	check(empty == 0, "%s: %d lanes that go straight on are never used" % [s.d.name, empty])
	check(early == 0, "%s: %d turned left without a green arrow" % [s.d.name, early])
	check(red == 0, "%s: %d went straight on at a red light" % [s.d.name, red])
	check(meets.is_empty(), "%s: %d pairs of cars met: %s" % [s.d.name, meets.size(), meets.values().slice(0, 4)])
	check(stood < 200.0, "%s: nobody waits for ever: %.0f s, %s" % [s.d.name, stood, by])


## Pairs of cars in and round the junction that stand in each other: their outlines, drawn in by a hand's breadth.
func _meet(s: SignalSite, found: Dictionary) -> void:
	var here := traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_squared_to(s.at) < 45.0 * 45.0)
	for i in here.size():
		var a: Traffic.Car = here[i]
		for j in i:
			var b: Traffic.Car = here[j]
			if a.dir.dot(b.dir) > 0.9 or a.pos.distance_squared_to(b.pos) > 200.0 or absf(a.pos.y - b.pos.y) > 2.0:
				continue
			if _apart(a, b) or _apart(b, a):
				continue
			var key := "%d-%d" % [maxi(a.uid, b.uid), mini(a.uid, b.uid)]
			if not found.has(key):
				var way := func(c: Traffic.Car) -> String: return "%s %s %.1f m/s" % [c.kind, c.link.mv if not c.link.is_empty() else "in lane", c.v]
				found[key] = "%s with %s" % [way.call(a), way.call(b)]


## Whether a line along a side of `a` keeps the two apart.
func _apart(a: Traffic.Car, b: Traffic.Car) -> bool:
	var d := b.pos - a.pos
	var side := Vector3(-a.dir.z, 0, a.dir.x)
	for q: Array in [[a.dir, a.length * 0.5 - 0.2], [side, HALF_WIDE]]:
		var n: Vector3 = q[0]
		var far := absf(b.dir.dot(n)) * (b.length * 0.5 - 0.2) + absf(Vector3(-b.dir.z, 0, b.dir.x).dot(n)) * HALF_WIDE
		if absf(d.dot(n)) > float(q[1]) + far:
			return true
	return false
