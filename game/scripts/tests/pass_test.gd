extends Node
## No two cars in one place, anywhere: the traffic of the city by itself, without a window or the city around it.
##   godot --headless --path game res://scenes/pass_test.tscn -- --test
## Downtown for minutes on several seeds, and streets where something stands in the way (a wreck, a parked truck, a tow
## scene) and cars from both ends have to get by. --only=downtown, blocked, corner or met, --seeds=, --minutes=, --say lists each.

var fails := 0
var checks := 0
var net: Dictionary
var signals: Signals
var traffic: Traffic
var watch: LaneWatch


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var map: Dictionary = Maps.find(GameState.map_id)
	net = Streets.read(map.dir)
	signals = Signals.new()
	add_child(signals)
	signals.setup(net, 36000.0)
	traffic = Traffic.new()
	add_child(traffic)
	traffic.setup(net, signals)
	signals.set_process(false)
	traffic.set_process(false)
	watch = LaneWatch.on(traffic)
	watch.set_physics_process(false)
	var only: String = GameState.args.get("only", "")
	if only in ["", "downtown"]:
		_downtown()
	if only in ["", "blocked"]:
		_blocked()
	if only == "tow":
		_past_the_tow()
	if only in ["", "flash"]:
		_riders_at_a_flash()
	if only in ["", "flash", "behind"]:
		_rider_behind_a_car()
	if only in ["", "flash", "full"]:
		_full_ahead()
	if only in ["", "flash", "late"]:
		_late_left()
	if only in ["", "corner", "beside"]:
		_beside_the_bus()
		await _never_pushed()
		await _lets_go()
		_pushes_on()
	if only == "met":
		for k in int(GameState.args.get("seeds", 4)):
			_dice(k + int(GameState.args.get("first", 1)))
			_met()
	if only == "lefts":
		for kind: String in ["permissive", "fya"]:
			if GameState.args.get("left", kind) == kind:
				_lefts(kind)
	if only == "grows":
		_grows()
	if only == "bay":
		_by_a_bay()
	if only == "laid":
		_laid()
		_not_yet()
		_stays_in_it()
		_all_told()
	if only == "lifted":
		_lifted()
	if only == "mouth":
		_out_of_the_corner()
	if only in ["", "corner", "boxes"]:
		await _boxes_wait()
		await _boxes_slow()
	if only in ["", "corner"]:
		_corner()
		# The same cars each time, whatever came before. --only=met --seeds= tries others.
		_dice(1)
		_met()
		_coming()
		_past_the_tow()
		_laid()
		_not_yet()
		_stays_in_it()
		_all_told()
		_lifted()
		_by_a_bay()
		_grows()
		_out_of_the_corner()
		_dark()
		_last_left()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _met() -> void:
	_nose_to_nose(3, 5.6, 0.28)
	_nose_to_nose(9, 6.8, 0.28)
	_nose_to_nose(9, 6.8, 0.68)
	_nose_to_nose(9, 6.8, 0.68, 10.0)
	_nose_to_nose(14, 6.8, 0.28)
	_nose_to_nose(14, 6.8, 0.28, 10.0)
	_across_the_lane(15.0)
	_across_the_lane(10.0)


## Other cars and riders, the same ones each time for the same number.
func _dice(n: int) -> void:
	print("  -- the dice: %d" % n)
	traffic._rng.seed = n
	traffic.riders._rng.seed = n


func start(at: Vector3, seed_: int, hour := 17.0) -> void:
	Dice.again(seed_)
	traffic.focus = at
	traffic.hour = hour
	traffic._rng.seed = seed_
	signals.awake.clear()
	for q in signals.sites:
		if q.at.distance_to(at) < 450.0:
			signals.awake.append(q)
	traffic.populate()
	watch.again()


func run(secs: float, each := Callable()) -> void:
	for i in int(secs / Traffic.STEP):
		if i * 10 / 15 != (i - 1) * 10 / 15 or i == 0:
			signals.step()
		traffic.obstacles = []
		if each.is_valid():
			each.call(i * Traffic.STEP)
		traffic._step()
		watch.look()
		watch.everywhere()


## Somebody on a bicycle in line behind a car on the street that need not stop, and a car at the STOP sign that turns left. That
## one must not wait for the rider, who cannot come before the first car does, which waits for it in turn.
func _rider_behind_a_car() -> void:
	var r := traffic.riders
	var n := 0
	var stuck := []
	for e in net.edges.size():
		for b in 2:
			if n >= 40:
				break
			var t: Cyclists.Track = r.track(e * 2 + b)
			var mine: Array = traffic._of_edge.get(e * 2 + b, [])
			if t == null or t.kind != "shared" or t.length < 60.0 or mine.size() != 1 or net.nodes[t.node].legs.size() != 4:
				continue
			var l := traffic.lane(mine[0])
			if l.stops or l.site != null or l.length < 60.0:
				continue
			for id: int in traffic._into[l.to]:
				var o := traffic.lane(id)
				if not o.stops or o.edge == l.edge or o.length < 60.0:
					continue
				var ways: Array = r._ways(t).filter(func(w: Dictionary) -> bool: return w.mv == "T")
				var on: Array = range(o.next.size()).filter(func(i: int) -> bool: return o.next[i].mv == "L")
				var over: Array = range(l.next.size()).filter(func(i: int) -> bool: return l.next[i].mv == "T")
				if ways.is_empty() or on.is_empty() or over.is_empty() or not r.crosses(o.next[on[0]], ways[0]):
					continue
				for back: float in [6.2, 7.2]:
					for long: float in [4.8, 8.4]:
						traffic.focus = l.pts[-1]
						traffic.hour = 3.0
						traffic.clear()
						r.clear()
						traffic.obstacles = []
						# Both are at their lines, as when the street beyond has only just cleared.
						var a := traffic.add_car(o.id, o.length - 0.4, on[0], 0.0)
						a.length = long
						a.waited = 2.0
						var c := traffic.add_car(l.id, l.length - 0.4, over[0], 0.0)
						c.length = 4.8
						var q := Cyclists.Rider.new()
						q.track = t
						q.want = ways[0]
						q.kind = "hybrid"
						q.s = t.length - back
						q.cruise = 5.5
						q.stopped = 5.0
						r._place(q)
						r.list.append(q)
						r._index()
						var by := [INF, INF]
						run(60.0, func(secs: float) -> void:
							for i in 2:
								var z: Traffic.Car = [c, a][i]
								if by[i] == INF and (z not in traffic.cars or z.lane != [l, o][i].id):
									by[i] = secs)
						n += 1
						if by.max() > 40.0:
							stuck.append("lanes %d and %d, %.1f m back, %.1f m long: over after %.0f and %.0f s" % [l.id, o.id, back, long, by[0], by[1]])
				break
	traffic.clear()
	r.clear()
	print("  a rider in line behind a car, and another car at the STOP sign: %d places, %d where a car stands for good" % [n, stuck.size()])
	check(n > 8 and stuck.is_empty(), "nobody waits for good where a rider stands in line behind a car: %d of %d: %s" % [stuck.size(), n, stuck.slice(0, 3)])


## The street somebody wants to go into is full from end to end and nothing in it moves. They wait a while, and then take another.
func _full_ahead() -> void:
	var n := 0
	var stuck := []
	var hasty := []
	for i in net.lanes.size():
		if n >= 16:
			break
		var l := traffic.lane(i)
		if l.length < 60.0 or l.next.size() < 2 or net.nodes[l.to].legs.size() != 4 or l.next.any(func(w: Dictionary) -> bool: return traffic.lane(w.to).length < 40.0):
			continue
		traffic.focus = l.pts[-1]
		traffic.hour = 3.0
		traffic.clear()
		traffic.riders.clear()
		traffic.obstacles = []
		var want := n % l.next.size()
		var to: int = l.next[want].to
		var o := traffic.lane(to)
		var row := {}
		var s := o.length - 1.0
		while s > 5.0:
			var q := traffic.add_car(to, s, 0 if not o.next.is_empty() else -1, 0.0)
			q.length = 4.8
			row[q] = s
			s -= 6.8
		var c := traffic.add_car(l.id, l.length - 8.0, want, 2.0)
		c.length = 4.8
		var over := [INF]
		run(200.0, func(secs: float) -> void:
			for q: Traffic.Car in row:
				q.s = row[q]
				q.v = 0.0
			if over[0] == INF and (c not in traffic.cars or not c.link.is_empty() or c.lane != l.id):
				over[0] = secs)
		n += 1
		if over[0] > 190.0:
			stuck.append("lane %d into lane %d" % [l.id, to])
		elif over[0] < 30.0:
			hasty.append("lane %d into lane %d after %.0f s" % [l.id, to, over[0]])
	traffic.clear()
	print("  the street ahead is full: %d places, %d stand for good, %d do not wait first" % [n, stuck.size(), hasty.size()])
	check(n > 8 and stuck.is_empty(), "whoever cannot get into a full street takes another in the end: %d of %d do not: %s" % [stuck.size(), n, stuck.slice(0, 4)])
	check(hasty.is_empty(), "but not at once: %d of %d: %s" % [hasty.size(), n, hasty.slice(0, 4)])


## One who has waited to turn left while everybody has red already, and the first car across, whose light is next: however late
## it is, they do not meet, and nobody stays there.
func _late_left() -> void:
	var n := 0
	var met := []
	var both := []
	var stuck := []
	for s: SignalSite in signals.sites:
		if n >= 48:
			break
		var l: Traffic.Lane = null
		var turn := -1
		var over := []
		for ap: Dictionary in s.approaches:
			for q: Dictionary in ap.lanes:
				if l != null or q.mv != "L" or ap.left == "protected":
					continue
				l = traffic.lane(int(q.id))
				turn = l.next.find_custom(func(w: Dictionary) -> bool: return w.mv == "L")
				for id: int in traffic._into[l.to]:
					var o := traffic.lane(id)
					for k in o.next.size():
						if turn >= 0 and over.is_empty() and not o.ap.is_empty() and int(o.ap.phase) % 4 != int(ap.phase) % 4 and o.next[k].mv == "T" and o.length > 30.0 and l.length > 30.0 and traffic._cross(l.next[turn], o.next[k]):
							over = [o, k]
				if over.is_empty():
					l = null
		if l == null:
			continue
		start(s.at, 1)
		signals.awake.assign([s])
		traffic.hour = 3.0
		traffic.clear()
		traffic.riders.clear()
		var a := traffic.add_car(l.id, l.length - 0.4, turn, 0.0)
		a.length = 4.8
		a.a_max = 1.7
		var b := traffic.add_car(over[0].id, over[0].length - 0.5, over[1], 0.0)
		b.length = 4.8
		b.a_max = 2.1
		# When the others get green it is a hand's breadth before the line, or just over it.
		var late := 0.9 - 0.1 * (n % 4)
		var from := 0.24 + 0.02 * (n / 4 % 12)
		var was := ""
		var red := 0                 # how long everybody has had red, in steps
		var since := -1
		for i in 15 * 300:
			if i % 3 != 2:
				signals.step()
			if since < 0:
				# Both wait at the line until that moment.
				for c: Traffic.Car in [a, b]:
					c.s = traffic.lane(c.lane).length - (from if c == a else 0.5)
					c.v = 0.0
					c.stopped = 5.0
				a.owed = 2.0
				var sees := traffic._shown(l)
				red = 1 if sees == "R" and was == "Y" else red + 1 if red > 0 and sees == "R" else 0
				was = sees
				if red == 0 or traffic._shown(over[0]) != "R" or not range(1, 9).any(func(p: int) -> bool: return s.ctl.phase[s.ctl.RING[p]] == p and s.ctl.iv[s.ctl.RING[p]] == Controller.RED_CLR and s.ctl.left_of(s.ctl.RING[p]) <= late):
					traffic._plan()
					continue
				since = i
				watch.again()
			var outside: bool = b.link.is_empty() and b.lane == over[0].id
			traffic._step()
			watch.look()
			watch.everywhere()
			if outside and not a.link.is_empty() and a.s < a.link.length * 0.35 and not b.link.is_empty() and s.d.name not in both:
				both.append(s.d.name)
			if i == since + 21:
				if traffic._shown(over[0]) != "G":
					break                # somebody else was next
				n += 1
			if not watch.bad.is_empty() or (a.link.is_empty() and a.lane != l.id or a not in traffic.cars) and (b.link.is_empty() and b.lane != over[0].id or b not in traffic.cars):
				break
			if i - since > 15 * 150:
				stuck.append(s.d.name)
				break
		if not watch.bad.is_empty():
			met.append("%s, %.1f s before their green, from %.2f m: %s" % [s.d.name, late, from, watch.bad[0]])
	traffic.clear()
	print("  left turns begun late: %d signals, %d times somebody drives in as well, %d touched, %d stand for good" % [n, both.size(), met.size(), stuck.size()])
	check(n > 40 and both.is_empty(), "whoever gets green lets out whoever is still turning: %d of %d do not: %s" % [both.size(), n, both.slice(0, 4)])
	check(met.is_empty(), "and nobody touches them: %s" % [met.slice(0, 3)])
	check(stuck.is_empty(), "and nobody stays there: %s" % [stuck.slice(0, 4)])


## A path of bicycles that crosses a main street at a signal which flashes or is dark: they stop, and are let over in turn.
## Nobody waits there for good, and whoever waits stands still, also while people on foot walk by.
func _riders_at_a_flash() -> void:
	var r := traffic.riders
	var on: Array[Cyclists.Track] = []
	for e in net.edges.size():
		for b in 2:
			var t: Cyclists.Track = r.track(e * 2 + b) if net.edges[e].get("bike") != null else null
			if t and t.kind == "path" and t.cross >= 0 and t.site != null and t.length > 60.0 and on.all(func(o: Cyclists.Track) -> bool: return o.site != t.site) and r._ways(t).size() > 0:
				on.append(t)
	check(on.size() > 2, "there are paths across a street at a signal: %d" % on.size())
	var foot := Pedestrians.new()
	r.walkers = foot
	var passer := Pedestrians.Walker.new()
	passer.node = Human.new()
	for t: Cyclists.Track in on.slice(0, 4):
		for mode: int in [Cabinet.FLASH, Cabinet.DARK]:
			start(t.site.at, 5)
			var was: int = t.site.cab.mode
			t.site.cab.mode = mode
			r.clear()
			foot.list.assign([passer])
			var end := t.pts[-1]
			var f := (t.pts[-1] - t.pts[-2]).normalized()
			var side := Vector3(-f.z, 0, f.x)
			var mine: Array[Cyclists.Rider] = []
			var most := 0.0
			var sways := 0.0
			var hit := 0
			var queue := 0
			var before := {}
			var took := 0
			for i in int(180.0 / Traffic.STEP):
				var secs := i * Traffic.STEP
				if i % 180 == 0 and secs < 120.0:
					# Not where a car stands in line in the street beside the path: a little nearer or farther then.
					for back: float in [45.0, 38.0, 52.0, 31.0, 58.0]:
						var q := r.add(t, t.length - back)
						if q:
							mine.append(q)
							break
				# Somebody goes to and fro past the front of the line.
				passer.node.position = end - f * 3.0 + side * sin(secs * 0.7) * 2.0
				if i % 3 != 2:
					signals.step()
				t.site.cab.mode = mode       # whatever its own monitor thinks of it
				traffic.obstacles = []
				var t0 := Time.get_ticks_usec()
				traffic._step()
				took += Time.get_ticks_usec() - t0
				var n := 0
				for q in mine:
					if not q in r.list:
						continue
					if q.track == t and q.link.is_empty() and q.v < 0.3:
						n += 1
						most = maxf(most, q.stopped)
						if q.stopped > 1.0 and before.has(q):
							sways += absf(q.lat - before[q])
					before[q] = q.lat
					if not q.link.is_empty():
						for c in traffic.cars:
							var to := q.pos - c.pos
							if absf(to.y) < 2.0 and absf(to.dot(c.dir)) < c.length * 0.5 and absf(to.dot(Vector3(-c.dir.z, 0, c.dir.x))) < 0.95 and c.v > 0.5:
								hit += 1
				queue = maxi(queue, n)
			t.site.cab.mode = was
			var over := mine.filter(func(q: Cyclists.Rider) -> bool: return q.track != t or not q.link.is_empty() or q not in r.list).size()
			var name_ := "%s, %s" % [t.site.d.name, "flashing" if mode == Cabinet.FLASH else "dark"]
			print("  %s: %d of %d got over, the longest wait %.0f s, up to %d in line, %.1f m from side to side, %.2f ms a step" % [name_, over, mine.size(), most, queue, sways, took / 1000.0 / (180.0 / Traffic.STEP)])
			check(mine.size() > 5, "%s: enough riders come to tell: %d" % [name_, mine.size()])
			check(over == mine.size(), "%s: every rider gets over: %d of %d" % [name_, over, mine.size()])
			check(most < 45.0, "%s: nobody waits for good: %.0f s" % [name_, most])
			check(sways < 0.5, "%s: whoever waits stands still: %.1f m" % [name_, sways])
			check(hit == 0, "%s: and nobody is run over: %d" % [name_, hit])
	r.walkers = null
	r.clear()
	passer.node.free()
	foot.free()
	watch.again()


## The same by way of drawn frames, so few a second that the cars take one step or two in each, and what is in their way is
## only as new as the last frame.
func run_slow(secs: float, fps: float, each: Callable) -> void:
	for i in int(secs * fps):
		if int(i * 10.0 / fps) != int((i - 1) * 10.0 / fps) or i == 0:
			signals.step()
		traffic.obstacles = []
		each.call(i / fps)
		traffic._process(1.0 / fps)
		watch.look()
		watch.everywhere()


func _downtown() -> void:
	var busy := signals.sites.filter(func(s: SignalSite) -> bool: return s.d.district == "downtown")
	for k in int(GameState.args.get("seeds", 4)):
		var s: SignalSite = busy[(k * 7) % busy.size()]
		start(s.at, k + 1)
		var n := traffic.cars.size()
		run(20.0)                    # cars put in at once may start too close
		watch.again()
		var t := Time.get_ticks_msec()
		run(60.0 * float(GameState.args.get("minutes", 4)))
		if GameState.args.has("say"):
			for q: String in watch.bad:
				print("   ", q)
		check(watch.bad.is_empty(), "downtown at %s, seed %d: %d cars, %d times: %s" % [s.d.name, k + 1, n, watch.bad.size(), watch.bad.slice(0, 4)])
		print("  %s: %d cars, %d touched, %d ms" % [s.d.name, traffic.cars.size(), watch.bad.size(), Time.get_ticks_msec() - t])


## A street of one lane each way with something standing in it: [name, [[along, across, radius], ...]], across being to the
## right of the lane it is in and "far" for the other lane.
const THINGS := [
	["a wreck", [[0.0, 0.0, 1.25, false]]],
	["a truck by the curb", [[-3.0, 0.7, 1.2, false], [0.0, 0.7, 1.2, false], [3.0, 0.7, 1.2, false]]],
	["a tow scene", [[-14.0, 0.6, 0.3, false], [-8.0, 0.2, 0.3, false], [-2.0, 0.0, 1.25, false], [3.0, 0.0, 1.25, false], [9.0, 0.0, 1.25, false], [14.0, 0.0, 1.25, false]]],
	["something on each side", [[0.0, 0.0, 1.25, false], [34.0, 0.0, 1.25, true]]],
]


func _blocked() -> void:
	var streets := []
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if int(e.n) == 1 and e.cls in ["collector", "local", "minor"] and float(e.len) > 170.0 and float(e.len) < 420.0 and e.d != "rural" and not e.get("oneway", false):
			streets.append(i)
	for k in int(GameState.args.get("seeds", 4)):
		if GameState.args.has("only_seed") and k + 1 != int(GameState.args.only_seed):
			continue
		for q: Array in THINGS:
			if GameState.args.has("thing") and not str(q[0]).contains(str(GameState.args.thing)):
				continue
			var i: int = streets[(k * 977 + 131) % streets.size()]
			var e: Dictionary = net.edges[i]
			var mid: Array = TrashRoute.on(e, float(e.len) / 2.0)
			var ways := []
			for side: float in [1.0, -1.0]:
				ways.append(FlagZone.lane_on(traffic, i, side, Vector3(mid[0].x, 0, mid[0].y)))
			start(Vector3(mid[0].x, 0, mid[0].y), k + 1)
			var there := []
			for o: Array in q[1]:
				var l := traffic.lane(ways[1 if o[3] else 0])
				var s := FlagZone.along(l, Vector3(mid[0].x, 0, mid[0].y)) + float(o[0]) * (-1.0 if o[3] else 1.0)
				var at: Array = Traffic.along(l.pts, l.cum, s)
				there.append([at[0] + Vector3(-at[1].z, 0, at[1].x) * float(o[1]), o[2], true])
			for c in traffic.cars.duplicate():
				if there.any(func(o: Array) -> bool: return c.pos.distance_to(o[0]) < 22.0):
					traffic._remove(traffic.cars.find(c))
			var seen := [{}, {}]
			var next := [0.0, 2.0]
			var long := [0.0]
			var last := []
			var told := [0]
			run(60.0 * float(GameState.args.get("minutes", 4)), func(at: float) -> void:
				traffic.obstacles = there.duplicate()
				for w in 2:
					var l := traffic.lane(ways[w])
					var m := FlagZone.along(l, Vector3(mid[0].x, 0, mid[0].y))
					if at > next[w]:
						next[w] = at + traffic._rng.randf_range(5.0, 14.0)
						if not l.cars.any(func(c: Traffic.Car) -> bool: return c.s - c.length < 26.0) and not traffic._on_node.get(traffic._begins(l), []).any(func(c: Traffic.Car) -> bool: return c.link.to == l.id):
							traffic.add_car(ways[w], 7.0)
					for c: Traffic.Car in l.cars:
						if c.s > m - 60.0 and c.s < m:
							seen[w][c.uid] = seen[w].get(c.uid, false)
						elif c.s - c.length > m + 24.0 and seen[w].get(c.uid) == false:
							seen[w][c.uid] = true
						if c.s < m:
							long[0] = maxf(long[0], c.stopped)
				if GameState.args.has("trace"):
					# The last seconds before two of them touch.
					last.append("   %5.1f %s | %s" % [at, traffic.passes.map(func(p: Traffic.Pass) -> String: return "lane %d %.0f-%.0f over %s: %d in, asked %.0f had %.0f %s" % [p.lane, p.a, p.b, p.over, p.cars.size(), p.asked, p.had, p.others]), ways.map(func(id: int) -> Array: return traffic.lane(id).cars.map(func(c: Traffic.Car) -> String: return "%.0f/%.1f/%.1f%s" % [c.s, c.v, c.lat, "h" if c.held else ""]))])
					if last.size() > 60:
						last.remove_at(0)
					if watch.bad.size() > told[0]:
						told[0] = watch.bad.size()
						for t in last.size():
							if t % 6 == 0:
								print(last[t]))
			var through := seen.map(func(d: Dictionary) -> int: return d.values().count(true))
			var name_ := "%s on %s, seed %d" % [q[0], e.name, k + 1]
			print("  %s: %s through, longest wait %.0f s, %d touched" % [name_, through, long[0], watch.bad.size()])
			if GameState.args.has("say"):
				for b: String in watch.bad:
					print("     ", b)
			check(watch.bad.is_empty(), "%s: %d times %s" % [name_, watch.bad.size(), watch.bad.slice(0, 4)])
			check(through[0] > 5 and through[1] > 5, "%s: both ways get by: %s" % [name_, through])


## A bus stands at a corner without a signal, and whoever goes round it has the other side of the street right from that corner
## on. Nobody starts while somebody is on the way in there, and nobody is let in while somebody is round it.
func _corner() -> void:
	var tried := 0
	var bad := []
	for i in net.lanes.size():
		if tried >= 20:
			break
		var l := traffic.lane(i)
		if l.site != null or l.length < 80.0 or int(net.edges[l.edge].n) > 1 or l.left >= 0 or l.right >= 0 or net.edges[l.edge].get("oneway", false) or net.nodes[l.to].legs.size() != 4:
			continue
		var on := l.next.filter(func(w: Dictionary) -> bool: return w.mv == "T")
		if on.size() != 1:
			continue
		# The lane the other way, and one that leads into it.
		var o: Traffic.Lane = null
		var from: Traffic.Lane = null
		var way := -1
		for id: int in traffic._into[l.to]:
			var f := traffic.lane(id)
			for k in f.next.size():
				if f.next[k].mv == "T" and traffic.lane(f.next[k].to).edge == l.edge:
					from = f
					way = k
					o = traffic.lane(f.next[k].to)
		if o == null:
			continue
		tried += 1
		var tell := func(what: String, ok: bool) -> void:
			if not ok:
				bad.append("lane %d: %s" % [i, what])
		for k in 4:
			traffic.clear()
			traffic.obstacles = []
			for j in 5:
				var at: Array = Traffic.along(l.pts, l.cum, l.length - 0.5 - j * 2.45)
				traffic.obstacles.append([at[0], 1.35, true])
			var c := traffic.add_car(l.id, l.length - 16.0, 0, 0.0)
			var a: Traffic.Car = null
			if k == 1:
				a = traffic.add_car(o.id, 1.0, 0, 0.0)
			elif k == 2:
				a = traffic.add_car(from.id, from.length - 0.5, way, 5.0)
				for n in 45:
					if a.link.is_empty():
						traffic._move(a, traffic.cars.find(a))
				if a.link.is_empty():
					continue
				a.v = 0.0
			var goes := traffic.take(c, l, -3.0, traffic._reach(c, l))
			if k == 0:
				tell.call("it goes round when nobody is there", goes)
			elif k < 3:
				tell.call("it waits for one who %s" % ["stands where the street begins", "is still in the junction"][k - 1], not goes)
			else:
				a = traffic.add_car(from.id, from.length - 4.0, way, 0.0)
				tell.call("and nobody is let in while it is out there", goes and traffic._full(from.next[way], a))
	traffic.clear()
	traffic.obstacles = []
	check(tried > 5 and bad.is_empty(), "round a bus at a corner, one way at a time: %d corners, %d times: %s" % [tried, bad.size(), bad.slice(0, 4)])
	print("  round a bus at a corner: %d corners" % tried)


## The corners of _corner, each as [the lane one comes in by, which of its ways goes straight on].
func _corners(most: int, long := 80.0) -> Array:
	var out := []
	for i in net.lanes.size():
		var l := traffic.lane(i)
		if out.size() >= most:
			break
		if l.site != null or l.stops or l.length < long or int(net.edges[l.edge].n) > 1 or l.left >= 0 or l.right >= 0 or net.edges[l.edge].get("oneway", false) or net.nodes[l.to].legs.size() != 4:
			continue
		for k in l.next.size():
			if l.next[k].mv == "T":
				out.append([l, k])
	return out


## A bus that turns left has stopped with its nose in the way of a car that comes straight on, and more stand behind that.
## Nobody has room to steer until the car backs up, and then it goes by.
func _nose_to_nose(line: int, apart: float, turned: float, fps := 0.0) -> void:
	var gone := 0
	var slow := 0.0
	var touched := []
	var all := _corners(12, maxf(80.0, line * apart + 5.0))
	for q: Array in all:
		var l: Traffic.Lane = q[0]
		var w: Dictionary = l.next[q[1]]
		traffic.focus = l.pts[-1]
		traffic.hour = 3.0
		traffic.clear()
		watch.again()
		var at: Array = Traffic.along(w.pts, w.cum, w.length * 0.62)
		var way: Vector3 = (at[1] as Vector3).rotated(Vector3.UP, turned)
		var there := []
		for j in 5:
			there.append([at[0] + way * 2.45 * j, 1.35, true])
		var first := _line_up(l, q[1], w.length * 0.62 - 1.35 - 0.4, line, apart)
		var secs := [0.0]
		var each := func(t_: float) -> void:
			traffic.obstacles = there.duplicate()
			if first.link == w and first.s < w.length * 0.62 + 9.0:
				secs[0] = t_
		if fps > 0.0:
			run_slow(90.0, fps, each)
		else:
			run(90.0, each)
		gone += int(secs[0] < 60.0)
		slow = maxf(slow, secs[0])
		touched.append_array(watch.bad)
	traffic.obstacles = []
	traffic.clear()
	var what := "%d in line, turned by %.0f degrees%s" % [line, rad_to_deg(turned), ", %.0f frames a second" % fps if fps > 0.0 else ""]
	print("  nose to nose with a bus, %s: %d of %d cars got by, the slowest after %.0f s" % [what, gone, all.size(), slow])
	check(gone == all.size() and all.size() > 5, "a car that meets a bus nose to nose backs up and goes by, %s: %d of %d" % [what, gone, all.size()])
	check(touched.is_empty(), "and touches nobody, %s: %s" % [what, touched.slice(0, 3)])


## So many cars that stand one behind the other, the first with its nose this far along its way across. Gives the first.
func _line_up(l: Traffic.Lane, k_: int, nose: float, line: int, apart: float) -> Traffic.Car:
	var first: Traffic.Car = null
	for k in line:
		var c := traffic.add_car(l.id, l.length - 0.2, k_, 1.0)
		c.length = 4.6
		c.s = l.length + 0.1
		traffic._move(c, traffic.cars.find(c))
		c.s = nose - k * apart
		if c.s < 0.5:
			# Behind the line still.
			traffic._remove(traffic.cars.find(c))
			c = traffic.add_car(l.id, l.length + nose - k * apart, k_, 0.0)
			c.length = 4.6
		c.v = 0.0
		c.pos = Vector3.ZERO
		traffic._place(c)
		c.old_pos = c.pos
		c.old_dir = c.dir
		if first == null:
			first = c
	return first


## Where a bus on a detour once stood for good: at a corner without a light, turned a little out of its lane, with a car right
## in front of it. Here nobody says that the bus stands. The cars have to work that out, as they do in the game.
func _across_the_lane(fps: float) -> void:
	var bus := Vector3(240.85, 54.42, 398.62)
	var head := Vector3(0.1097, 0.0, 0.994).normalized()
	var car := Vector3(243.3, 54.4, 407.0)
	var found := []
	for i in net.lanes.size():
		var l := traffic.lane(i)
		if l.pts[-1].distance_squared_to(car) > 2500.0:
			continue
		for k in l.next.size():
			var w: Dictionary = l.next[k]
			if w.mv != "T":
				continue
			for n in int(w.length * 2.0):
				var at: Array = Traffic.along(w.pts, w.cum, n * 0.5)
				var off: float = (at[0] as Vector3).distance_to(car)
				if (at[1] as Vector3).z < -0.95 and off < 1.5 and (found.is_empty() or off < found[3]):
					found = [l, k, n * 0.5, off]
	check(not found.is_empty(), "the corner where the bus stood is still there")
	if found.is_empty():
		return
	var l: Traffic.Lane = found[0]
	var w: Dictionary = l.next[found[1]]
	traffic.focus = car
	traffic.hour = 3.0
	traffic.clear()
	traffic.moved(0)
	traffic._find_near()
	watch.again()
	check(traffic._where(bus, head * 6.1)[0] != null, "the bus is known to be at that corner")
	var at: Array = Traffic.along(w.pts, w.cum, found[2])
	var first := _line_up(l, found[1], found[2] + 2.3, 9, 6.8)
	var secs := [0.0]
	var by := [false]
	var stood := [0]
	run_slow(120.0, fps, func(t_: float) -> void:
		var waits := traffic.in_line(0, bus, head * 6.1, 0.0, 1.0 / fps)
		stood[0] += int(not waits)
		for z: float in Traffic.spread(6.1):
			traffic.obstacles.append([bus - head * z, 1.35, not waits])
		# Once it is by it may come round the block again.
		if not by[0]:
			secs[0] = t_
			by[0] = first.pos.distance_to(at[0]) >= 20.0 and first.pos.z <= bus.z)
	print("  a bus across the lane at a corner, %.0f frames a second: the first car got by after %.0f s, the bus counted as standing for %.0f of 120 s" % [fps, secs[0], stood[0] / fps])
	check(secs[0] < 60.0, "a car gets by a bus that stands out of its lane at a corner, %.0f frames a second: %.0f s" % [fps, secs[0]])
	check(watch.bad.is_empty(), "and touches nobody there: %s" % [watch.bad.slice(0, 3)])
	traffic.moved(0)
	traffic.obstacles = []
	traffic.clear()


## A tow truck stands near the end of a block, and drivers take turns to get by. A long one that has to stop beside it stays
## over until its tail is by, also when somebody waits to come the other way.
func _past_the_tow() -> void:
	var n := 0
	var by := 0
	var hit := []
	var met := []
	for q: Array in _corners(6, 110.0):
		var l: Traffic.Lane = q[0]
		var o: Traffic.Lane = null
		for id: int in traffic._of_edge.get(l.edge * 2, []) + traffic._of_edge.get(l.edge * 2 + 1, []):
			if traffic.lane(id).pts[0].distance_to(l.pts[-1]) < 12.0:
				o = traffic.lane(id)
		if o == null or o.next.is_empty():
			continue
		for long: float in [8.4, 12.2]:
			for beyond: float in [-4.0, -1.0, 0.5, 2.0, 4.0]:
				for waits: bool in [false, true]:
					if waits and long > 9.0:
						continue         # no room for a bus as long as somebody waits right at the corner
					traffic.focus = l.pts[-1]
					traffic.hour = 3.0
					traffic.clear()
					watch.again()
					# As TowZone does it, for a truck whose nose is 13 m before the line.
					var end := l.length - 13.0
					var f := FlagZone.new()
					var r := f.rules[0]
					var w := f.rules[1]
					r.lane = l.id
					w.lane = o.id
					for x in f.rules:
						x.flagged = true
						x.turns = true
						x.stop = false
					w.hold = 3.4
					w.out = o.length - (end - 30.0)
					r.hold = end - 30.0
					r.a = r.hold + 0.5
					r.out = end + 14.0
					r.b = maxf(end + 1.0, minf(end + 6.0, l.length - w.hold - 7.0))
					r.lat = -1.25 - 1.2
					var tow := Traffic.Car.new()
					var at: Array = Traffic.along(l.pts, l.cum, end - 4.3)
					tow.length = 9.2
					tow.dir = at[1]
					tow.pos = at[0]
					# It seldom stands quite straight, so nobody may come within 20 cm of it.
					var near := Traffic.Car.new()
					near.length = tow.length
					near.dir = tow.dir
					near.pos = tow.pos - Vector3(-tow.dir.z, 0, tow.dir.x) * 0.2
					var there := []
					for z: float in [-3.4, -1.0, 1.4, 3.05]:
						there.append([tow.pos + tow.dir * z, 1.25, true])
					var c := traffic.add_car(l.id, r.hold - 12.0, q[1], 6.0)
					c.length = long
					FlagZone.join(traffic, "tow", f)
					if waits:
						traffic.add_car(o.id, 3.2, 0, 0.0).length = 4.7
						w.queue = 1
					r.own = true
					r.let[c.uid] = true
					var stops := [0.0]
					var name_ := "%.1f m long, stopped at %.1f, %s, lane %d" % [long, beyond, "somebody waits" if waits else "nobody waits", l.id]
					var touched := [false]
					run(60.0, func(_t: float) -> void:
						traffic.obstacles = there.duplicate()
						if c not in traffic.cars:
							return
						if c.s > r.b + beyond and c.link.is_empty() and stops[0] < 14.0:
							stops[0] += Traffic.STEP
							traffic.obstacles.append([c.pos + c.dir * (c.length * 0.5 + 1.2), 0.5])
						if stops[0] > 1.0 and (not c.link.is_empty() or c.lane != l.id):
							stops[0] = 99.0
						touched[0] = touched[0] or LaneWatch.touch(c, near))
					n += 1
					by += int(stops[0] == 99.0)
					if touched[0]:
						hit.append(name_)
					if not watch.bad.is_empty():
						met.append("%s: %s" % [name_, watch.bad[0]])
					FlagZone.part(traffic, "tow")
	traffic.obstacles = []
	traffic.clear()
	print("  a long one past a tow truck near a corner: %d of %d got by, %d came too near the tow truck, %d met another car" % [by, n, hit.size(), met.size()])
	check(by == n and n > 40, "a long truck and a bus get by a tow truck near a corner: %d of %d" % [by, n])
	check(hit.is_empty(), "and their tails are by before they come back: %d times: %s" % [hit.size(), hit.slice(0, 3)])
	check(met.is_empty(), "nor do they meet whoever waits there: %d times: %s" % [met.size(), met.slice(0, 3)])


## A tow truck's cones go down while somebody is on the way round the wreck by themselves already, over on the other side but
## still short of the line where people stop from now on. They go first: nobody waits on the wrong side of the street.
func _laid() -> void:
	var n := 0
	var met := []
	var by := 0
	var waits := []
	for q: Array in _corners(6, 110.0):
		var l: Traffic.Lane = q[0]
		var o: Traffic.Lane = null
		for id: int in traffic._of_edge.get(l.edge * 2, []) + traffic._of_edge.get(l.edge * 2 + 1, []):
			if traffic.lane(id).pts[0].distance_to(l.pts[-1]) < 12.0:
				o = traffic.lane(id)
		if o == null or o.next.is_empty():
			continue
		for from: float in [6.0, 22.0, 40.0]:
			for wait in 9:
				traffic.focus = l.pts[-1]
				traffic.hour = 3.0
				traffic.clear()
				watch.again()
				var end := l.length * 0.5 + 10.0
				var f := FlagZone.new()
				var r := f.rules[0]
				var w := f.rules[1]
				r.lane = l.id
				w.lane = o.id
				for x in f.rules:
					x.flagged = true
					x.turns = true
					x.stop = false
				r.hold = end - 30.0
				r.a = r.hold + 0.5
				r.b = end + 6.0
				r.out = end + 14.0
				r.lat = -1.25 - 1.2
				w.hold = o.length - (end + 15.0)
				w.out = o.length - (end - 30.0)
				var there := []
				for z in 4:
					there.append([Traffic.along(l.pts, l.cum, end - 7.7 + z * 2.4)[0], 1.25, true])
				# The cones, which they go round as well.
				for z in 3:
					there.append([Traffic.along(l.pts, l.cum, end - 20.0 + z * 4.0)[0], 0.3, true])
				traffic.obstacles = there.duplicate()
				var a := traffic.add_car(o.id, maxf(w.hold - from, 5.0), 0, 6.0)
				a.length = 4.7
				var c := traffic.add_car(l.id, r.hold - 13.0, q[1], 3.0)
				c.length = 8.4
				var past := [false]
				var stood := [0.0]
				var on := [false]
				n += 1
				run(70.0, func(t: float) -> void:
					if not on[0] and t >= wait:
						# As TowZone does it: not while there is somebody in there from both ends.
						var in_ := f.rules.map(func(x: FlagZone.Rule) -> bool: return traffic.lane(x.lane).cars.any(func(b: Traffic.Car) -> bool: return (b.s > x.hold + 0.6 or x.late(b, b.s)) and b.s - b.length < x.out))
						if in_[0] and in_[1]:
							w.stop = true
							traffic.rules[o.id] = w
						else:
							w.stop = false
							on[0] = true
							w.own = in_[1]
							r.own = in_[0] and not in_[1]
							FlagZone.join(traffic, "tow", f)
					if c in traffic.cars and c.lane == l.id and c.link.is_empty() and c.v < 0.3 and c.lat < -1.0:
						stood[0] += Traffic.STEP
					past[0] = past[0] or c not in traffic.cars or c.lane != l.id or c.s - c.length > end and c.lat > -0.3
					traffic.obstacles = there.duplicate())
				FlagZone.part(traffic, "tow")
				traffic.rules.erase(o.id)
				by += int(past[0])
				if stood[0] > 1.5:
					waits.append("%.0f m before the line, the cones after %d s, lane %d: %.0f s" % [from, wait, l.id, stood[0]])
				if not watch.bad.is_empty():
					met.append("%.0f m before the line, the cones after %d s, lane %d: %s" % [from, wait, l.id, watch.bad[0]])
	traffic.obstacles = []
	traffic.clear()
	print("  cones go down with somebody on the way round: %d times, %d got by, %d met another car, %d had to wait on the wrong side" % [n, by, met.size(), waits.size()])
	check(waits.is_empty(), "nor is told to wait on the wrong side of the street: %d of %d: %s" % [waits.size(), n, waits.slice(0, 3)])
	check(met.is_empty() and n > 20, "nobody who is on the way round as the cones go down meets those who come: %d of %d: %s" % [met.size(), n, met.slice(0, 3)])
	check(by == n, "and all of them get by: %d of %d" % [by, n])


## The cones are down, but the lane is not shared yet: somebody is still on the way round, and until then only those who come
## the other way are told to stop, right at the corner. One who is too fast for that has to stop farther on.
func _not_yet() -> void:
	var n := 0
	var met := []
	var through := []
	for q: Array in _corners(6, 110.0):
		var l: Traffic.Lane = q[0]
		var o: Traffic.Lane = null
		for id: int in traffic._of_edge.get(l.edge * 2, []) + traffic._of_edge.get(l.edge * 2 + 1, []):
			if traffic.lane(id).pts[0].distance_to(l.pts[-1]) < 12.0:
				o = traffic.lane(id)
		if o == null or o.next.is_empty():
			continue
		for v: float in [5.2, 7.0, 9.0]:
			for from: float in [0.0, 15.0, 30.0]:
				traffic.focus = l.pts[-1]
				traffic.hour = 3.0
				traffic.clear()
				watch.again()
				var end := l.length * 0.5 + 10.0
				var f := FlagZone.new()
				var w := f.rules[1]
				w.lane = o.id
				w.flagged = true
				w.turns = true
				w.stop = true
				w.hold = 4.0
				w.out = o.length - (end - 60.0)
				var there := []
				for z in 8:
					there.append([Traffic.along(l.pts, l.cum, end - 17.3 + z * 2.4)[0], 1.25, true])
				traffic.obstacles = there.duplicate()
				var c := traffic.add_car(l.id, end - 45.0 + from, q[1], 2.0)
				c.length = 4.7
				if not traffic.take(c, l, -2.4, end - c.s):
					continue
				n += 1
				c.dodge = -2.4
				c.lat = -2.4
				traffic.rules[o.id] = w
				var a := traffic.add_car(o.id, 2.3, 0, v)
				a.length = 4.7
				var past := [false, false]
				run(40.0, func(_t: float) -> void:
					past[0] = past[0] or c not in traffic.cars or c.lane != l.id or c.lat > -0.3
					past[1] = past[1] or not past[0] and a.lane == o.id and a.link.is_empty() and a.s > o.length - end + 3.0
					traffic.obstacles = there.duplicate())
				traffic.rules.erase(o.id)
				if past[1]:
					through.append("%.1f m/s, lane %d" % [v, l.id])
				if not watch.bad.is_empty():
					met.append("%.1f m/s, lane %d: %s" % [v, l.id, watch.bad[0]])
	traffic.obstacles = []
	traffic.clear()
	print("  one comes too fast for the line at the corner while somebody is on the way round: %d times, %d drove on beside the wreck, %d met them" % [n, through.size(), met.size()])
	check(met.is_empty() and n > 20, "nobody who is too fast for the line at the corner meets somebody on the way round: %d of %d: %s" % [met.size(), n, met.slice(0, 3)])
	check(through.is_empty(), "they stop before the wreck: %d of %d drove on: %s" % [through.size(), n, through.slice(0, 3)])


## Whoever is over on the wrong side stays in the lane they came from until they are back: the others only wait for those in it.
func _stays_in_it() -> void:
	var n := 0
	var bad := []
	for i in net.lanes.size():
		var l := traffic.lane(i)
		if n >= 30:
			break
		if l.left < 0 or not net.lanes[l.left].turn or net.lanes[i].turn or l.length < 100.0 or int(net.edges[l.edge].n) > 1 or net.edges[l.edge].get("oneway", false):
			continue
		for s: float in [20.0, lane_opens(l) + 6.0]:
			traffic.focus = l.pts[0]
			traffic.hour = 3.0
			traffic.clear()
			var c := traffic.add_car(i, s, 0, 2.0)
			c.length = 4.7
			if not traffic.take(c, l, -2.7, 15.0) or traffic.passes.is_empty():
				continue
			n += 1
			c.dodge = -2.7
			c.lat = -2.7
			traffic._change(c, l, l.left)
			traffic._passes()
			if traffic.passes.is_empty() or c not in traffic.passes[0].cars:
				bad.append("lane %d at %.0f m" % [i, s])
			# Back on its own side it may.
			traffic.clear()
			c = traffic.add_car(i, lane_opens(l) + 6.0, 0, 2.0)
			c.length = 4.7
			if not traffic._change(c, l, l.left):
				bad.append("lane %d: not even from its own side" % i)
	traffic.clear()
	print("  a change of lane while over on the wrong side: %d times, %d wrong" % [n, bad.size()])
	check(bad.is_empty() and n > 20, "nobody changes lanes while the others wait for them: %d of %d: %s" % [bad.size(), n, bad.slice(0, 4)])


## Whoever goes round something by the left holds up everybody who comes near them on the way, also those in the lane beside a turn
## lane, which swings in to the middle of the street where that turn lane begins.
func _all_told() -> void:
	var n := 0
	var bad := []
	for i in net.lanes.size():
		var l := traffic.lane(i)
		if net.lanes[i].turn or l.right >= 0 or l.length < 90.0 or int(net.edges[l.edge].n) > 1 or net.edges[l.edge].get("oneway", false):
			continue
		var them := []
		for k in 2:
			for id: int in traffic._of_edge.get(l.edge * 2 + k, []):
				if float(net.lanes[id].dir) != float(net.lanes[i].dir):
					them.append(id)
		if them.size() < 2:
			continue
		for s: float in [4.0, 16.0, 30.0]:
			traffic.focus = l.pts[0]
			traffic.hour = 3.0
			traffic.clear()
			var c := traffic.add_car(i, s, 0, 2.0)
			c.length = 8.4
			if not traffic.take(c, l, -2.4, 12.0) or traffic.passes.is_empty():
				continue
			n += 1
			var p: Traffic.Pass = traffic.passes[0]
			for id: int in them:
				if p.over.any(func(q: Array) -> bool: return q[0] == id):
					continue
				var o := traffic.lane(id)
				var at := s
				# It may go on to two meters before the end of what it was given.
				while at < minf(p.b - 2.0, l.length):
					var here: Array = Traffic.along(l.pts, l.cum, at)
					var there: Vector3 = Traffic.along(o.pts, o.cum, FlagZone.along(o, here[0]))[0]
					if (there - here[0]).dot(Vector3(-here[1].z, 0, here[1].x)) > -2.4 - 1.15 - 1.0:
						bad.append("lane %d from %.0f m: lane %d is not told, and near at %.0f m" % [i, s, id, at])
						break
					at += 2.0
	traffic.clear()
	print("  round something by the left: %d times, %d with somebody who was not told" % [n, bad.size()])
	check(bad.is_empty() and n > 20, "everybody who comes is told: %d of %d not: %s" % [bad.size(), n, bad.slice(0, 4)])


func lane_opens(l: Traffic.Lane) -> float:
	return traffic.lane(l.left).starts


## The wreck is on the bed, and what kept the lane for one way at a time is lifted while somebody is still over on the other
## side, and others wait at the line for them. Nobody meets anybody, whether the truck still stands there or not.
func _lifted() -> void:
	var n := 0
	var met := []
	var kept := 0
	for q: Array in _corners(6, 110.0):
		var l: Traffic.Lane = q[0]
		var o: Traffic.Lane = null
		for id: int in traffic._of_edge.get(l.edge * 2, []) + traffic._of_edge.get(l.edge * 2 + 1, []):
			if traffic.lane(id).pts[0].distance_to(l.pts[-1]) < 12.0:
				o = traffic.lane(id)
		if o == null or o.next.is_empty():
			continue
		for far: float in [6.0, 14.0, 22.0, 30.0]:
			for stands: bool in [true, false]:
				traffic.focus = l.pts[-1]
				traffic.hour = 3.0
				traffic.clear()
				watch.again()
				var end := l.length * 0.5 + 10.0
				var f := FlagZone.new()
				var r := f.rules[0]
				var w := f.rules[1]
				r.lane = l.id
				w.lane = o.id
				for x in f.rules:
					x.flagged = true
					x.turns = true
					x.stop = false
				r.hold = end - 30.0
				r.a = r.hold + 0.5
				r.b = end + 6.0
				r.out = end + 14.0
				r.lat = -1.25 - 1.2
				w.hold = o.length - (end + 15.0)
				w.out = o.length - (end - 30.0)
				var at: Array = Traffic.along(l.pts, l.cum, end - 4.3)
				var there := []
				for z: float in [-3.4, -1.0, 1.4, 3.05]:
					there.append([at[0] + at[1] * z, 1.25, true])
				var c := traffic.add_car(l.id, r.hold - 6.0, q[1], 6.0)
				FlagZone.join(traffic, "tow", f)
				var a := traffic.add_car(o.id, w.hold - 0.5, 0, 0.0)
				a.length = 4.7
				traffic.add_car(o.id, w.hold - 9.0, 0, 0.0).length = 4.7
				c.length = 4.7
				r.own = true
				r.let[c.uid] = true
				var on := [true]
				run(60.0, func(_t: float) -> void:
					if on[0] and c.link.is_empty() and c.s > r.hold + far:
						on[0] = false
						FlagZone.part(traffic, "tow")
					traffic.obstacles = there.duplicate() if stands or on[0] else [])
				n += 1
				if on[0]:
					FlagZone.part(traffic, "tow")
				if not watch.bad.is_empty():
					met.append("%.0f m past the line, %s, lane %d: %s" % [far, "the truck stands" if stands else "all gone", l.id, watch.bad[0]])
				kept += int(not on[0] and (a not in traffic.cars or a.lane != o.id) and (c not in traffic.cars or c.lane != l.id))
	traffic.obstacles = []
	traffic.clear()
	print("  a shared lane is given back with somebody still in it: %d of %d times all got by, %d met another car" % [kept, n, met.size()])
	check(met.is_empty() and n > 40, "nobody meets those who are still over when a shared lane is given back: %d of %d times: %s" % [met.size(), n, met.slice(0, 3)])
	check(kept == n, "and all of them drive on: %d of %d" % [kept, n])


## Signals where one turns left through gaps, with cars that keep coming from all sides, and every second one that turns a bus.
## Nobody touches, hardly anybody sets off at red, and most of those who come need not brake hard for one who turned in front.
func _lefts(kind: String) -> void:
	var n := 0
	var met := []
	var late := []
	var soon := [0]
	var turned := [0, 0]
	var worst := {}
	for i in net.lanes.size():
		if n >= int(GameState.args.get("signals", 24)):
			break
		var l := traffic.lane(i)
		if l.site == null or l.length < 70.0 or net.nodes[l.to].legs.size() != 4 or l.ap.is_empty() or str(l.ap.get("left", "")) != kind:
			continue
		var k := -1
		for j in l.next.size():
			if l.next[j].mv == "L":
				k = j
		if k < 0:
			continue
		var o: Traffic.Lane = null
		for id: int in traffic._into[l.to]:
			var p := traffic.lane(id)
			if p.site == l.site and p.length > 90.0 and (p.pts[-1] - p.pts[-2]).normalized().dot((l.pts[-1] - l.pts[-2]).normalized()) < -0.97 and p.next.any(func(w: Dictionary) -> bool: return w.mv == "T"):
				o = p
		if o == null:
			continue
		n += 1
		start(l.pts[-1], n + int(GameState.args.get("first", 100)))
		traffic.hour = 3.0
		traffic.clear()
		var next := {}
		var seen := {}
		var count := [0]
		var mine := {}
		var red := [0.0]
		run(60.0 * float(GameState.args.get("minutes", 5)), func(at: float) -> void:
			var see := traffic._shown(l)
			red[0] = red[0] + Traffic.STEP if see == "R" else 0.0
			for id: int in traffic._into[l.to]:
				var q := traffic.lane(id)
				# A turn lane runs along the lane beside it until it opens.
				var from: float = q.starts + 16.0 if net.lanes[id].turn else (13.0 if id == l.id else 5.0)
				if q.length < 45.0 or net.lanes[id].turn and (id != l.id or q.length - from < 14.0) or at < next.get(id, 0.0) or q.cars.any(func(c: Traffic.Car) -> bool: return c.s - c.length < from + 9.0) or traffic._on_node.get(traffic._begins(q), []).any(func(c: Traffic.Car) -> bool: return c.link.to == q.id):
					continue
				next[id] = at + traffic._rng.randf_range(4.0, 14.0) * (1.5 if id == l.id else 1.0)
				var way := k
				if id != l.id:
					way = 0
					for j in q.next.size():
						if q.next[j].mv == "T":
							way = j
				var c := traffic.add_car(id, from, way, 8.0 if not net.lanes[id].turn else 5.0)
				c.length = 4.7
				if id == l.id:
					count[0] += 1
					mine[c] = false
					if count[0] % 2 == 0:
						c.length = 12.2
			for c: Traffic.Car in mine:
				if not mine[c] and not c.link.is_empty() and c.link.from == l.id and c.link.mv == "L":
					mine[c] = true
					turned[int(c.length > 7.0)] += 1
					if red[0] > 0.5 and c.v < 3.5:
						soon[0] += 1
						if not traffic._just_red(l, c.link):
							late.append("%s, %.1f s after red" % [l.site.d.name, red[0]])
				if not c.link.is_empty() and c.link.from == l.id:
					for a in traffic.cars:
						if a.lane != c.lane and a.pos.distance_squared_to(c.pos) < 400.0 and not seen.has([a.uid, c.uid]) and LaneWatch.touch(a, c):
							seen[[a.uid, c.uid]] = true
							met.append("%s: one of %.0f m, %.1f m/s, and one from lane %d (%s), %.1f m/s, light %s" % [l.site.d.name, c.length, c.v, a.lane, "across" if not a.link.is_empty() else "in the street", a.v, see])
			for c: Traffic.Car in mine:
				if c.link.is_empty() or c.link.from != l.id or c.link.mv != "L":
					continue
				# Whoever has a green light, comes from across and has to brake hard, with one who turns still in the way.
				for a: Traffic.Car in o.cars.slice(0, 2):
					if see != "R" and a.want >= 0 and o.next[a.want].mv == "T" and a.v > 3.0 and o.length - a.s < 60.0 and traffic._shown(o) == "G" and traffic._cross(o.next[a.want], c.link):
						var was: Array = worst.get(c.uid, [c.length, 0.0, 0.0])
						was[1] = maxf(was[1], -a.acc)
						worst[c.uid] = was)
	var by := [[], []]
	for w: Array in worst.values():
		by[int(w[0] > 7.0)].append(w[1])
	for k in 2:
		var w: Array = by[k]
		w.sort()
		var at := [0.5, 0.75, 0.9, 0.99].map(func(f: float) -> String: return "%.1f" % w[int(w.size() * f)] if not w.is_empty() else "-")
		print("  %s: %d turned with somebody coming, who brakes at %s (half, 75, 90, 99 of 100)" % [["cars", "buses"][k], w.size(), at])
	traffic.clear()
	print("  left turns through gaps, %s: %d signals, %d cars and %d buses turned, %d touched, %d set off just after red, %d of them with the others at green" % [kind, n, turned[0], turned[1], met.size(), soon[0], late.size()])
	if GameState.args.has("say"):
		for b: String in met + late:
			print("     ", b)
	var most: int = turned[0] + turned[1]
	check(met.is_empty() and turned[0] > 40 and turned[1] > 30, "%s: nobody who turns left touches anybody: %d times: %s" % [kind, met.size(), met.slice(0, 4)])
	check(by[1].size() * 12 < turned[1], "%s: a bus takes no gap that is too small for it: %d of %d" % [kind, by[1].size(), turned[1]])
	check(soon[0] * 20 < most, "%s: hardly anybody starts a left turn when the light is red already: %d of %d" % [kind, soon[0], most])
	var all: Array = by[0] + by[1]
	all.sort()
	check(all.size() > 8 and all[int(all.size() * 0.75)] < 3.0, "%s: most of those who come the other way need not brake hard for them" % kind)


## Something long stands in the street from beside a turn lane of the others to where that has not opened yet. Whoever goes
## round it is on the turn lane's strip first and then on that of the lane beside it: those who come in either one wait.
func _by_a_bay() -> void:
	var n := 0
	var met := []
	var over := 0
	var short := []
	var joined := 0
	for i in net.edges.size():
		var e: Dictionary = net.edges[i]
		if n >= 24 and joined >= 24 or int(e.n) != 1 or e.get("oneway", false) or float(e.len) < 100.0:
			continue
		for way in 2:
			var bay: Traffic.Lane = null
			var o: Traffic.Lane = null
			for id: int in traffic._of_edge.get(i * 2 + 1 - way, []):
				if net.lanes[id].turn and net.lanes[id].mv == "L":
					bay = traffic.lane(id)
				elif not net.lanes[id].turn:
					o = traffic.lane(id)
			var mine: Array = traffic._of_edge.get(i * 2 + way, []).filter(func(id: int) -> bool: return not net.lanes[id].turn)
			if bay == null or o == null or mine.size() != 1:
				continue
			var l := traffic.lane(mine[0])
			# Where the turn lane opens, by this lane.
			var opens: float = l.length - bay.starts
			# Where the turn lane is so long that whoever goes first is back before it begins.
			if opens > 55.0 and l.length > 80.0 and joined < 24:
				traffic.focus = l.pts[0]
				traffic.hour = 3.0
				traffic.clear()
				# One who only needs the turn lane's strip has it. Whoever joins and goes farther over needs the lane beside it too,
				# and does not get it while somebody is right there.
				var a := traffic.add_car(l.id, 14.0, 0, 0.0)
				var b := traffic.add_car(l.id, 7.0, 0, 0.0)
				a.length = 4.7
				b.length = 4.7
				var first := traffic.take(a, l, -2.0, 4.0)
				var had: Array = traffic.passes[0].over.map(func(q: Array) -> int: return q[0]) if traffic.passes.size() == 1 else []
				if first and had == [bay.id]:
					var d := traffic.add_car(o.id, FlagZone.along(o, a.pos), 0, 5.0)
					if traffic.take(a, l, -4.5, 4.0):
						short.append("lane %d: farther over with somebody there" % l.id)
					traffic._remove(traffic.cars.find(d))
					if not traffic.take(b, l, -4.5, 8.0) or not traffic.passes[0].over.any(func(q: Array) -> bool: return q[0] == o.id):
						short.append("lane %d: the lane beside it is not held" % l.id)
					joined += 1
			# Long enough for whoever comes to start well before the place where they have to wait.
			if n >= 24 or opens < 24.0 or opens > 45.0 or l.length < opens + 75.0:
				continue
			n += 1
			traffic.focus = l.pts[0]
			traffic.hour = 3.0
			traffic.clear()
			watch.again()
			traffic.clear()
			var there := []
			for z in 12:
				there.append([Traffic.along(l.pts, l.cum, opens - 8.0 + z * 2.6)[0], 1.25, true])
			var c := traffic.add_car(l.id, 5.0, 0, 3.0)
			c.length = 4.7
			var came := [false]
			var swung := [false]
			run(50.0, func(_t: float) -> void:
				traffic.obstacles = there.duplicate()
				if c.lat < -1.0 and c.lane == l.id and c.link.is_empty():
					swung[0] = true
					if not came[0]:
						came[0] = true
						var s := FlagZone.along(o, Traffic.along(l.pts, l.cum, l.length - 6.0)[0])
						traffic.add_car(o.id, maxf(s, 5.0), 0, 5.0).length = 4.7)
			over += int(swung[0] and (c not in traffic.cars or c.lane != l.id))
			if not watch.bad.is_empty():
				met.append("lane %d: %s" % [l.id, watch.bad[0]])
	traffic.obstacles = []
	traffic.clear()
	print("  round something beside a turn lane of the others: %d streets, %d got by, %d met another car" % [n, over, met.size()])
	check(met.is_empty() and n > 5, "nobody who goes round something where a turn lane opens meets those who come beside it: %d of %d: %s" % [met.size(), n, met.slice(0, 3)])
	check(over == n, "and all of them get by: %d of %d" % [over, n])
	print("  farther over than whoever went first: %d tried, %d wrong" % [joined, short.size()])
	check(short.is_empty() and joined > 5, "whoever needs one more lane than those before them asks for it: %d of %d: %s" % [short.size(), joined, short.slice(0, 3)])


## While somebody goes round a wreck, a truck pulls up beyond it, and they have to stay over for longer than they asked for.
## Those who come wait farther back, or whoever is over waits for them.
func _grows() -> void:
	var n := 0
	var met := []
	var over := 0
	for i in net.lanes.size():
		if n >= 48:
			break
		var l := traffic.lane(i)
		if net.lanes[i].turn or l.length < 130.0 or l.length > 220.0 or int(net.edges[l.edge].n) > 1 or net.edges[l.edge].get("oneway", false):
			continue
		var os: Array = traffic._of_edge.get(l.edge * 2 + (0 if float(net.lanes[i].dir) > 0.0 else 1), []).filter(func(id: int) -> bool: return not net.lanes[id].turn)
		if os.size() != 1:
			continue
		var o := traffic.lane(os[0])
		for back: float in [58.0, 70.0, 85.0]:
			n += 1
			traffic.focus = l.pts[0]
			traffic.hour = 3.0
			traffic.clear()
			watch.again()
			var there := []
			for z in 3:
				there.append([Traffic.along(l.pts, l.cum, 28.0 + z * 2.4)[0], 1.0, true])
			var c := traffic.add_car(l.id, 10.0, 0, 3.0)
			c.length = 4.7
			var came := [false]
			var past := [false]
			run(60.0, func(_t: float) -> void:
				# Beyond the truck and back on its own side.
				past[0] = past[0] or came[0] and c.lane == l.id and c.link.is_empty() and c.s - c.length > 54.0 and c.lat > -0.3
				if not came[0] and c.lat < -1.5 and c.lane == l.id and c.link.is_empty() and c.s > 22.0:
					came[0] = true
					for z in 5:
						there.append([Traffic.along(l.pts, l.cum, 43.0 + z * 2.4)[0], 1.25, true])
					traffic.add_car(o.id, FlagZone.along(o, Traffic.along(l.pts, l.cum, 28.0 + back)[0]), 0, 6.0).length = 4.7
				traffic.obstacles = there.duplicate())
			over += int(past[0])
			if not watch.bad.is_empty():
				met.append("lane %d, %.0f m: %s" % [l.id, back, watch.bad[0]])
	traffic.obstacles = []
	traffic.clear()
	print("  what they go round grows longer: %d times, %d got by, %d met another car" % [n, over, met.size()])
	check(met.is_empty() and n > 20, "nobody who has to stay over for longer than it looked meets those who come: %d of %d: %s" % [met.size(), n, met.slice(0, 3)])
	check(over == n, "and all of them get by in the end: %d of %d" % [over, n])


## A tow truck at work right behind a corner. Whoever comes out of the corner there is over on the other side already, and
## those who come towards it wait until it is by.
func _out_of_the_corner() -> void:
	var tried := 0
	var met := []
	var by := [0, 0]
	watch.most = 0.0
	for i in net.lanes.size():
		var l := traffic.lane(i)
		if tried >= 8 or l.length < 110.0 or net.lanes[i].turn or l.left >= 0 or l.right >= 0:
			continue
		var o: Traffic.Lane = null
		for id: int in traffic._of_edge.get(l.edge * 2, []) + traffic._of_edge.get(l.edge * 2 + 1, []):
			if id != i and not net.lanes[id].turn and traffic.lane(id).pts[-1].distance_to(l.pts[0]) < 12.0 and traffic.lane(id).left < 0 and traffic.lane(id).right < 0:
				o = traffic.lane(id)
		# Those that lead into it, with the way that does.
		var from := []
		for id: int in traffic._into[traffic._begins(l)]:
			var p := traffic.lane(id)
			for k in p.next.size():
				if p.next[k].to == i and p.length > 40.0 and id != (o.id if o else -1):
					from.append([p, k])
		if o == null or from.is_empty():
			continue
		tried += 1
		for tail: float in [6.0, 8.0, 11.0]:
			start(l.pts[0], 40 + tried, 3.0)
			traffic.clear()
			watch.again()
			# As TowZone does it, for a truck of 9 m.
			var f := FlagZone.new()
			var r := f.rules[0]
			var w := f.rules[1]
			r.lane = i
			w.lane = o.id
			for x in f.rules:
				x.flagged = true
				x.turns = true
				x.stop = false
			var nose := tail + 9.0
			r.hold = maxf(3.0, tail - 9.0)
			r.a = -1.0
			r.b = nose + 6.0
			r.out = nose + 14.0
			r.lat = -2.45
			w.hold = o.length - nose - 17.0
			w.out = o.length - maxf(0.0, tail - 9.0)
			var there := []
			for z: float in [1.0, 3.4, 5.8, 8.0]:
				there.append([Traffic.along(l.pts, l.cum, tail + z)[0], 1.25, true])
			FlagZone.join(traffic, "tow", f)
			var st := {"a": 1.0, "b": 0.0, "n": 0, "seen": {}}
			run(150.0, func(t: float) -> void:
				traffic.obstacles = there.duplicate()
				if t > st.a:
					st.a = t + 3.0 + fmod(st.n * 2.7, 6.0)
					var q: Array = from[st.n % from.size()]
					var p: Traffic.Lane = q[0]
					if p.cars.is_empty() or p.cars[-1].s - p.cars[-1].length > p.length - 32.0:
						traffic.add_car(p.id, p.length - 38.0, q[1], 7.0)
					st.n += 1
				if t > st.b:
					st.b = t + 2.0 + fmod(st.n * 3.1, 7.0)
					if o.cars.is_empty() or o.cars[-1].s - o.cars[-1].length > 14.0:
						traffic.add_car(o.id, 5.0, -1, 8.0)
				for k in 2:
					for c: Traffic.Car in [l, o][k].cars:
						if c.s > [r, w][k].out and not st.seen.has(c.uid):
							st.seen[c.uid] = true
							by[k] += 1)
			for x: String in watch.bad:
				met.append("lane %d, %.0f m behind the corner: %s" % [i, tail, x])
			FlagZone.part(traffic, "tow")
	traffic.obstacles = []
	traffic.clear()
	print("  a tow truck right behind a corner: %d corners, %d and %d got by, %d met, the longest wait %.0f s" % [tried, by[0], by[1], met.size(), watch.most])
	check(tried > 5 and by[0] > 60 and by[1] > 60, "both ways get by a tow truck right behind a corner: %s" % [by])
	check(watch.most < 100.0, "and nobody waits there for long: %.0f s" % watch.most)
	check(met.is_empty(), "and nobody meets anybody there: %d times: %s" % [met.size(), met.slice(0, 5)])


## The solid boxes go from car to car. One that has just been given to another car must not be swept there, however many
## pictures there are to a step of the physics, or it throws whatever stands close to the car it comes from.
func _boxes_wait() -> void:
	traffic.clear()
	traffic.obstacles = []
	var l: Traffic.Lane = _corners(1, 110.0)[0][0]
	var a := traffic.add_car(l.id, 90.0, -1, 0.0)
	var b := traffic.add_car(l.id, 50.0, -1, 0.0)     # near enough that both are solid: within fifty metres of each other
	# Of one length: a box that also gets a new size is not swept every time.
	a.length = 4.6
	b.length = 4.6
	var way := (b.pos - a.pos).normalized()
	var thrown := 0
	var tried := 0
	var solid := true
	var here := false
	for pictures: int in [1, 2, 5]:
		for gap: float in [0.1, 0.01, -0.1]:
			for i in 4:
				var wreck := RigidBody3D.new()
				wreck.mass = 1500.0
				wreck.gravity_scale = 0.0
				wreck.collision_layer = 1
				wreck.collision_mask = 2
				var shape := CollisionShape3D.new()
				shape.shape = BoxShape3D.new()
				(shape.shape as BoxShape3D).size = Vector3(1.8, 1.4, 1.8)
				wreck.add_child(shape)
				add_child(wreck)
				var stood := a.pos + way * (a.length / 2.0 + 0.9 + gap) + Vector3(0, 0.95, 0)
				wreck.global_position = stood
				here = not here
				traffic.focus = (a if here else b).pos
				for k in pictures:
					traffic._draw(1.0)
				for k in 3:
					await get_tree().physics_frame
				tried += 1
				thrown += int(wreck.global_position.distance_to(stood) > 1.0)
				traffic._draw(1.0)
				solid = solid and _solid() == 2
				wreck.free()
	print("  the solid boxes of two cars that change places: %d of %d wrecks at a bumper thrown" % [thrown, tried])
	check(tried == 36 and thrown == 0, "a box that goes to another car throws no wreck down the street: %d of %d" % [thrown, tried])
	check(solid, "and each of the two cars is solid again a moment later")
	traffic._remove(traffic.cars.find(a))
	check(_solid() == 1, "a car that leaves the traffic is not solid any more, before the next picture")
	traffic.clear()


## On a slow computer there are many steps of the physics to one picture. A car that drives up to a wreck strikes it at the
## speed it drives, and not with the whole way of a picture in a single step.
func _boxes_slow() -> void:
	traffic.clear()
	traffic.obstacles = []
	var l: Traffic.Lane = _corners(1, 110.0)[0][0]
	var a := traffic.add_car(l.id, 60.0, -1, 0.0)
	a.length = 4.6
	var start := a.pos
	var worst := 0.0
	var behind := 0.0
	for steps: int in [1, 4, 8]:
		a.v = 13.0
		a.pos = start
		a.old_pos = start
		traffic.focus = start
		# Its box has to be back there as well before the wreck is.
		for k in 30:
			traffic._draw(1.0)
			await get_tree().physics_frame
		var wreck := RigidBody3D.new()
		wreck.mass = 1500.0
		wreck.gravity_scale = 0.0
		wreck.collision_layer = 1
		wreck.collision_mask = 2
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(1.8, 1.4, 1.8)
		wreck.add_child(shape)
		add_child(wreck)
		wreck.global_position = start + a.dir * (a.length / 2.0 + 0.9 + 0.3) + Vector3(0, 0.95, 0)
		var most := 0.0
		for picture in 4:
			a.pos += a.dir * a.v * steps / 60.0
			a.old_pos = a.pos
			traffic._draw(1.0)
			for k in steps:
				await get_tree().physics_frame
				most = maxf(most, wreck.linear_velocity.length())
		await get_tree().physics_frame
		await get_tree().physics_frame
		for b in traffic._boxes:
			if b.has_meta("car") and b.get_meta("car") == a:
				behind = maxf(behind, ((b.global_position - a.pos) * Vector3(1, 0, 1)).length())
		print("  a car at 13 m/s drives up to a wreck, %d steps to a picture: the wreck goes off at %.1f m/s at most" % [steps, most])
		worst = maxf(worst, most)
		wreck.free()
	check(worst > 3.0 and worst < 30.0, "a wreck is not shot off by a car that drives up to it in slow pictures: %.1f m/s" % worst)
	check(behind < 0.3, "and the solid box keeps up with its car: %.2f m behind" % behind)
	traffic.clear()


## The player's bus stands at its stop, not quite straight, and another bus comes up behind it. That one goes round with room
## to spare, or waits: it does not squeeze by.
func _beside_the_bus() -> void:
	var by := 0
	var n := 0
	var tight := []
	var least := 9.0
	for q: Array in _corners(8, 110.0):
		var l: Traffic.Lane = q[0]
		for aslant: float in [0.0, 0.05, -0.05]:
			for from: float in [24.0, 45.0]:
				n += 1
				traffic.focus = l.pts[-1]
				traffic.hour = 3.0
				traffic.clear()
				var s := l.length - 40.0
				var at: Array = Traffic.along(l.pts, l.cum, s)
				var mine := Traffic.Car.new()
				mine.length = 12.4
				mine.dir = (at[1] as Vector3).rotated(Vector3.UP, aslant)
				mine.pos = at[0] + Vector3(-at[1].z, 0, at[1].x) * 0.8
				var there := []
				for z: float in Traffic.spread(6.2):
					there.append([mine.pos - mine.dir * z, 1.35, true])
				var c := traffic.add_car(l.id, s - from, q[1], 5.0)
				c.kind = "bus"
				c.length = Vehicles.LENGTH.bus
				traffic._place(c)
				for i in int(60.0 / Traffic.STEP):
					traffic.obstacles = there
					traffic._step()
					if c not in traffic.cars or not c.link.is_empty():
						by += 1
						break
					for back: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
						var to := c.pos + c.dir * c.length * back - mine.pos
						if absf(to.dot(mine.dir)) < 6.2:
							least = minf(least, absf(to.dot(Vector3(-mine.dir.z, 0, mine.dir.x))) - 2.55)
					if LaneWatch.touch(c, mine):
						tight.append("%s, %.0f m behind, %.2f: at %.0f of %.0f, %.1f over" % [net.edges[l.edge].name, from, aslant, c.s, s, c.lat])
						break
	traffic.obstacles = []
	traffic.clear()
	print("  a bus comes up behind the player's bus at a stop: %d of %d went round it, %d touched it, the least room between them %.2f m" % [by, n, tight.size(), least])
	check(n > 10 and tight.is_empty(), "no bus squeezes by the player's: %d of %d: %s" % [tight.size(), n, tight.slice(0, 3)])
	check(by > n / 2, "and most find a way round it: %d of %d" % [by, n])


## A solid box that would go into what a player drives stops short of it. It must not push it over the curb.
func _never_pushed() -> void:
	traffic.clear()
	traffic.obstacles = []
	var l: Traffic.Lane = _corners(1, 110.0)[0][0]
	var a := traffic.add_car(l.id, 40.0, -1, 0.0)
	a.length = 12.2
	var side := Vector3(-a.dir.z, 0, a.dir.x)
	traffic.focus = a.pos
	var most := 0.0
	var late := 0.0
	# How far it is to the side of the bus when it comes, and how far it comes over while it is beside it.
	for way: Array in [[2.75, 0.0], [2.45, 0.0], [2.1, 0.0], [0.0, 0.0], [3.2, 0.6], [3.2, 1.2]]:
		var apart: float = way[0]
		for crawl: float in [0.0, 0.05]:
			var start := a.pos
			var bus := CharacterBody3D.new()
			bus.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
			bus.collision_layer = 2
			bus.collision_mask = 3
			var shape := CollisionShape3D.new()
			shape.shape = BoxShape3D.new()
			(shape.shape as BoxShape3D).size = Vector3(2.55, 2.4, 12.4)
			bus.add_child(shape)
			add_child(bus)
			bus.global_transform = Transform3D(Basis.looking_at(a.dir, Vector3.UP), a.pos + a.dir * 22.0 + side * apart + Vector3(0, 1.4, 0))
			traffic.wheels.assign([bus.global_position, a.dir * 6.2])
			var stood := bus.global_position
			for i in 60 * 8:
				a.v = 5.0
				a.pos += a.dir * a.v / 60.0
				if i > 170 and i <= 230:
					a.pos += side * float(way[1]) / 60.0
				a.old_pos = a.pos
				traffic._draw(1.0)
				bus.velocity = a.dir * crawl
				bus.move_and_slide()
				await get_tree().physics_frame
				# It may be held up as it creeps along, but not moved.
				var off := bus.global_position - stood
				var on := off.dot(a.dir)
				most = maxf(most, maxf((off - a.dir * on).length(), maxf(-on, on - crawl * (i + 2) / 60.0)))
			for b in traffic._boxes:
				if b.has_meta("car") and b.get_meta("car") == a:
					late = maxf(late, ((b.global_position - a.pos) * Vector3(1, 0, 1)).length())
			bus.free()
			a.pos = start
			a.old_pos = start
			for i in 30:
				traffic._draw(1.0)
				await get_tree().physics_frame
	traffic.wheels.clear()
	traffic.clear()
	print("  a bus that goes by, or through, where the player's bus stands: pushes it %.2f m; its solid box is %.1f m behind it afterwards" % [most, late])
	check(most < 0.05, "nothing in traffic pushes the player's bus: %.2f m" % most)
	check(late < 0.5, "and it is solid where it is again once it is past: %.1f m" % late)


## The player's bus swings wide for a turn just as a car comes the other way, and the car stops half in its nose. Both would
## wait there for ever: after a few seconds the car's box gives way. One that only stands in front of the bus does not.
func _lets_go() -> void:
	traffic.clear()
	traffic.obstacles = []
	var l: Traffic.Lane = _corners(1, 110.0)[0][0]
	for sunk: bool in [true, false]:
		var a := traffic.add_car(l.id, 40.0, -1, 0.0)
		traffic.focus = a.pos
		var side := Vector3(-a.dir.z, 0, a.dir.x)
		var bus := CharacterBody3D.new()
		bus.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		bus.collision_layer = 2
		bus.collision_mask = 3
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(2.55, 2.4, 12.4)
		bus.add_child(shape)
		add_child(bus)
		var way := (-a.dir).rotated(Vector3.UP, 0.19 if sunk else 0.0)
		var from := a.pos + a.dir * 24.0
		bus.global_transform = Transform3D(Basis.looking_at(way, Vector3.UP), from + side * (-2.67 if sunk else 0.0) + Vector3(0, 1.4, 0))
		var stood := bus.global_position
		# Where the car stops: with its middle this far before that of the bus.
		var short := 3.9 if sunk else 6.2 + a.length * 0.5 + 0.1
		for i in 60 * 8:
			a.v = 5.0 if (from - a.pos).dot(a.dir) > short + 0.05 else 0.0
			a.pos += a.dir * a.v / 60.0
			a.old_pos = a.pos
			traffic.wheels.assign([bus.global_position, way * 6.2])
			traffic._draw(1.0)
			await get_tree().physics_frame
		var moved := bus.global_position.distance_to(stood)
		for i in 60 * 8:
			traffic.wheels.assign([bus.global_position, way * 6.2])
			traffic._draw(1.0)
			bus.velocity = way * 1.5
			bus.move_and_slide()
			await get_tree().physics_frame
		var far := (bus.global_position - stood).dot(way)
		bus.global_position += way * 60.0
		traffic.wheels.assign([bus.global_position, way * 6.2])
		for i in 5:
			traffic._draw(1.0)
			await get_tree().physics_frame
		var again := traffic._boxes.any(func(b: AnimatableBody3D) -> bool: return b.collision_layer == 2 and b.has_meta("car") and b.get_meta("car") == a and b.position.distance_to(a.pos + Vector3(0, 0.95, 0)) < 0.1)
		print("  a car stops %s the player's bus: that is moved %.2f m, and then gets %.1f m on in 8 s" % ["half in" if sunk else "right before", moved, far])
		check(moved < 0.05, "the car does not push it: %.2f m" % moved)
		check(far > 8.0 if sunk else far < 0.5, "the bus %s: %.1f m" % ["gets away from a car that stands half in it" if sunk else "does not drive through one that stands before it", far])
		check(again, "and the car is solid once the bus is gone")
		bus.free()
		traffic.wheels.clear()
		traffic.clear()


## Out in a junction with the nose against somebody, on the gas: that counts as standing after a while, and those who come
## the other way go round. One who drives, or sets off, does not.
func _pushes_on() -> void:
	var l: Traffic.Lane = _corners(1, 110.0)[0][0]
	var h := (l.pts[-1] - l.pts[-2]).normalized()
	traffic.clear()
	traffic.moved(0)
	var out := l.pts[-1] + h * 12.0
	traffic.focus = out
	traffic._find_near()
	var after := -1.0
	for i in 60 * 40:
		# The speed goes up and down as it pushes.
		var speed := 0.1 + 1.0 * fmod(i / 60.0, 1.0)
		if not traffic.in_line(0, out + h * 0.1 * sin(i * 0.1), h * 6.1, speed, 1.0 / 60.0) and traffic.pinned(0):
			after = i / 60.0
			break
	print("  a player's bus pushes on against a car: after %.0f s it counts as standing" % after)
	check(after > 5.0 and after < 30.0, "others go round one who is held out in a junction with the gas down: after %.0f s" % after)
	traffic.moved(0)
	var ever := false
	for i in 60 * 20:
		traffic.in_line(0, l.pts[-1] - h * (60.0 - i / 60.0 * 1.0), h * 6.1, 1.0, 1.0 / 60.0)
		ever = ever or traffic.pinned(0)
	check(not ever, "one who only drives slowly does not count as standing")
	traffic.moved(0)


func _solid() -> int:
	return traffic._boxes.filter(func(x: AnimatableBody3D) -> bool: return x.collision_layer == 2).size()


## Nobody pulls out over the middle in front of a player who comes the other way.
func _coming() -> void:
	var tried := 0
	var wrong := []
	for q: Array in _corners(12):
		var l: Traffic.Lane = q[0]
		var o: Traffic.Lane = null
		for id: int in traffic._of_edge[l.edge * 2] + traffic._of_edge[l.edge * 2 + 1]:
			if float(net.lanes[id].dir) != float(net.lanes[l.id].dir):
				o = traffic.lane(id)
		if o == null:
			continue
		tried += 1
		# How far the player is from what stands in the way, how fast, and whether the car may go.
		for x: Array in [[45.0, 11.0, false], [15.0, 5.0, false], [-30.0, 11.0, true], [0.0, 0.0, true]]:
			traffic.clear()
			var s := l.length * 0.5
			var c := traffic.add_car(l.id, s, 0, 0.0)
			traffic.obstacles = [[Traffic.along(l.pts, l.cum, s + 6.0)[0], 1.3, true]]
			traffic.driven.clear()
			if x[1] > 0.0:
				var at: Array = Traffic.along(o.pts, o.cum, FlagZone.along(o, traffic.obstacles[0][0]) - x[0])
				traffic.driven.append_array([at[0], at[1] * x[1], at[1] * 6.0])
			if traffic.take(c, l, -3.0, traffic._reach(c, l)) != x[2]:
				wrong.append("lane %d, a player %.0f m off at %.0f m/s" % [l.id, x[0], x[1]])
	traffic.driven.clear()
	traffic.obstacles = []
	traffic.clear()
	print("  a player who comes the other way: %d streets" % tried)
	check(tried > 5 and wrong.is_empty(), "nobody pulls out in front of a player: %d times: %s" % [wrong.size(), wrong.slice(0, 3)])


## A signal without power, and the street past it full: nobody drives into the middle and stands there, and those who cross
## take their turns.
func _dark() -> void:
	var tried := 0
	var stood := []
	var over := 0
	var due := 0
	for site in signals.sites:
		if tried >= 12:
			break
		var l: Traffic.Lane = null
		var x: Traffic.Lane = null
		for i in net.lanes.size():
			var p := traffic.lane(i)
			if p.site != site or p.is_left or p.length < 70.0 or not p.next.any(func(w: Dictionary) -> bool: return w.mv == "T" and traffic.lane(w.to).length > 70.0):
				continue
			if l == null:
				l = p
			elif x == null and absf((p.pts[-1] - p.pts[-2]).normalized().dot((l.pts[-1] - l.pts[-2]).normalized())) < 0.4 and p.to == l.to:
				x = p
		if l == null or x == null:
			continue
		tried += 1
		traffic.focus = l.pts[-1]
		traffic.hour = 3.0
		traffic.clear()
		signals.awake.clear()
		var mode: int = site.cab.mode
		site.cab.mode = Cabinet.DARK
		var ways := []
		for p: Traffic.Lane in [l, x]:
			for k in p.next.size():
				if p.next[k].mv == "T" and traffic.lane(p.next[k].to).length > 70.0:
					ways.append(k)
					break
		# One that has broken down, with its tail just past the corner.
		var out: Dictionary = l.next[ways[0]]
		var dead := traffic.add_car(out.to, float(out.get("enter", 0.0)) + 6.5, 0, 0.0)
		dead.length = 4.6
		dead.trouble = 999.0
		var mine := []
		var theirs := []
		for k in 4:
			var a := traffic.add_car(l.id, l.length - 12.0 - k * 9.0, ways[0], 4.0)
			var b := traffic.add_car(x.id, x.length - 20.0 - k * 9.0, ways[1], 4.0)
			a.length = 4.6
			b.length = 4.6
			mine.append(a)
			theirs.append(b)
		var still := {}
		run(75.0, func(_t: float) -> void:
			for a: Traffic.Car in mine:
				if a.link == out and a.v < 0.1:
					still[a.uid] = float(still.get(a.uid, 0.0)) + Traffic.STEP)
		for s: float in still.values():
			if s > 6.0:
				stood.append("%s, %.0f s" % [site.d.name, s])
		due += theirs.size()
		for b: Traffic.Car in theirs:
			over += int(b.lane != x.id or not b.link.is_empty() or b not in traffic.cars)
		site.cab.mode = mode
	traffic.clear()
	print("  dark signals with a full street past them: %d, %d of %d who cross got over, %d stood in the middle" % [tried, over, due, stood.size()])
	check(tried > 5 and stood.is_empty(), "nobody stands in the middle of a dark junction: %s" % [stood.slice(0, 4)])
	check(over == due, "and those who cross it take their turns: %d of %d" % [over, due])


## Somebody slows down to turn left behind a car that comes the other way, and then the light turns yellow for both. The one
## who comes is too near to stop, so the one who turns still has to let it by.
func _last_left() -> void:
	var tried := 0
	var hit := []
	for i in net.lanes.size():
		var l := traffic.lane(i)
		if tried >= 15:
			break
		if l.site == null or l.is_left or l.length < 80.0 or l.speed < 11.0:
			continue
		var k := -1
		for j in l.next.size():
			if l.next[j].mv == "L":
				k = j
		var o: Traffic.Lane = null
		for id: int in traffic._into[l.to]:
			var p := traffic.lane(id)
			if p.site == l.site and not p.is_left and p.length > 80.0 and (p.pts[-1] - p.pts[-2]).normalized().dot((l.pts[-1] - l.pts[-2]).normalized()) < -0.97 and p.next.any(func(w: Dictionary) -> bool: return w.mv == "T"):
				o = p
		if k < 0 or o == null:
			continue
		var t := 0
		while o.next[t].mv != "T":
			t += 1
		tried += 1
		traffic.focus = l.pts[-1]
		traffic.hour = 3.0
		var cab: Cabinet = l.site.cab
		var volts := cab.volts.duplicate()
		var lamps := cab.lamp.duplicate()
		for v: float in [5.0, 6.5, 8.0]:
			for far: float in [18.0, 26.0, 34.0]:
				traffic.clear()
				signals.awake.clear()
				watch.again()
				var c := traffic.add_car(l.id, l.length - v * v / 6.0 - v * 0.2 + 0.2, k, v)
				var a := traffic.add_car(o.id, o.length - far, t, 14.0)
				c.length = 4.7
				a.length = 4.7
				# Yellow for the two of them, and then red.
				run(8.0, func(at: float) -> void:
					cab.volts.fill(0.0)
					for p: Traffic.Lane in [l, o]:
						var q := int(p.ap.phase) * 3 + (1 if at < 4.0 else 0)
						cab.volts[q] = 120.0
						cab.lamp[q] = 1)
				if not watch.bad.is_empty():
					hit.append("%s, %.1f m/s with the other %.0f m off: %s" % [l.site.d.name, v, far, watch.bad[0]])
		for q in volts.size():
			cab.volts[q] = volts[q]
		for q in lamps.size():
			cab.lamp[q] = lamps[q]
	traffic.clear()
	print("  a left turn as the light turns yellow: %d signals, %d of %d touched" % [tried, hit.size(), tried * 9])
	check(tried > 9 and hit.is_empty(), "whoever turns left at a yellow light lets those by who cannot stop: %s" % [hit.slice(0, 3)])
