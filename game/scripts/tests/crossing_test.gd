extends Node3D
## Tests of the crossings in the middle of a block, without a window:
##   godot --headless --path game res://scenes/crossing_test.tscn -- --test [--map=merrimack] [--all] [--dice=5]
## The button and the lamps; who stops for whom; and people who come, press, wait and cross in the traffic of the afternoon:
## nobody is hit, nobody waits forever, no car stands on the crosswalk, and the queue is short.

const SECS := 210
const ACROSS := 0.85                 # half of a car, to the side

var _told := false
var fails := 0
var _all := []                       # how long each of the people waited
var checks := 0
var world := World.new()
var signals := Signals.new()
var traffic := Traffic.new()
var crossings := Crossings.new()
var peds := Pedestrians.new()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	add_child(world)
	world.setup(Maps.find(GameState.map_id))
	world.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(signals)
	signals.setup(world.net, 16.5 * 3600.0)
	signals.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(crossings)
	crossings.setup(world.net, signals)
	crossings.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(traffic)
	traffic.crossed = crossings.lines()
	traffic.setup(world.net, signals)
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(peds)
	peds.signals = signals
	peds.world = world
	peds.traffic = traffic
	peds.crossings = crossings
	peds.process_mode = Node.PROCESS_MODE_DISABLED
	crossings.peds = peds
	check(crossings.list.size() >= 10, "this map has crossings in the middle of blocks: %d" % crossings.list.size())
	_lay_out()
	_lamps()
	_faults()
	_drivers()
	_behind()
	_truck()
	var tried := {}
	for w in crossings.list.filter(func(q: Crossings.Walk) -> bool: return q.site == null):
		var kind := "%s %s" % [w.d.level, w.d.has("trail")]
		if GameState.args.has("walk") and int(GameState.args.walk) != w.id:
			continue
		if tried.get(kind, 0) >= 1 and not GameState.args.has("all"):
			continue
		tried[kind] = int(tried.get(kind, 0)) + 1
		await _people(w)
	_all.sort()
	var long := _all.filter(func(s: float) -> bool: return s > 45.0).size()
	print("  all of them: %d people, %d waited over 45 s" % [_all.size(), long])
	check(long * 20 <= _all.size(), "at most one in twenty waits over 45 s: %d of %d" % [long, _all.size()])
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


# ---------------------------------------------------------------- the place

func _lay_out() -> void:
	for w in crossings.list:
		var what := "%s, %d" % [w.d.street, w.id]
		var e: Dictionary = world.net.edges[int(w.d.e)]
		check(w.beacon == (w.d.level == "rrfb") and (w.site != null) == (w.d.level == "hybrid"), "%s: beacons where they belong" % what)
		check(w.d.posts.size() == (0 if not w.beacon else (3 if w.d.has("isle") else 2)), "%s: %d posts" % [what, w.d.posts.size()])
		var lanes := 0
		for dir in 2:
			for id: int in traffic._of_edge[int(w.d.e) * 2 + dir]:
				var l := traffic.lane(id)
				lanes += 1
				check(l.walks.any(func(q: Array) -> bool: return q[3] == w and q[0] < q[1] and q[1] < q[2] and q[2] - q[1] < 5.0 and q[1] - q[0] < 16.0 and (float(q[4]) > 0.0) == (int(world.net.lanes[id].dir) == 0)), "%s: lane %d knows of it" % [what, id])
		check(lanes >= int(e.n) * 2, "%s: it goes over all lanes" % what)
		for end: Array in w.d.walk.on:
			check(not end.is_empty(), "%s: people come to it from both sides" % what)


# ---------------------------------------------------------------- the button

func _go_to(w: Crossings.Walk) -> void:
	peds.clear()
	crossings.feet = []
	for q in crossings.list:
		q.left = 0.0
	signals.focus = w.at
	traffic.focus = w.at
	signals.refresh()
	for s in signals.awake:
		s.catch_up = 0
	crossings.refresh()
	crossings.watch()


func _lamps() -> void:
	for w in crossings.list:
		if not w.beacon:
			continue
		_go_to(w)
		var what := "%s, %d" % [w.d.street, w.id]
		var lit := func() -> bool: return w.posts.size() == w.d.posts.size() and w.posts.all(func(p: SolarPost) -> bool: return p.flashing and float(p._mat.get_shader_parameter("on")) == 1.0)
		check(not w.posts.is_empty() and w.posts.all(func(p: SolarPost) -> bool: return not p.flashing), "%s: dark until somebody presses" % what)
		var cost := Vector2i.ZERO         # draws and triangles, but for the shadows
		for p in w.posts:
			for mi: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
				if mi.visibility_range_begin == 0.0:
					cost += Vector2i(mi.mesh.get_surface_count(), mi.mesh.get_faces().size() / 3)
		check(cost.x <= 12 * w.posts.size() and cost.y <= 6000 * w.posts.size(), "%s: %d draws and %d triangles" % [what, cost.x, cost.y])
		if w.d.level == "rrfb" and not _told:
			_told = true
			print("  %s: %d posts are %d draws and %d triangles" % [what, w.posts.size(), cost.x, cost.y])
		var told := []
		crossings.tell = func(id: int, s: float, _which: int) -> void: told.append([id, s])
		crossings.press(w)
		crossings.tell = Callable()
		check(lit.call() and told == [[w.id, float(w.d.lasts)]], "%s: all flash at once, and the others are told" % what)
		crossings._process(float(w.d.lasts) - 2.0)
		check(lit.call(), "%s: and still" % what)
		crossings.press(w)
		crossings._process(float(w.d.lasts) - 2.0)
		check(lit.call(), "%s: pressed again, its time starts over" % what)
		crossings._process(2.5)
		check(not w.flashing() and w.posts.all(func(p: SolarPost) -> bool: return not p.flashing), "%s: then all go dark" % what)
		crossings.led = true
		crossings.press(w)
		check(not w.flashing(), "%s: where somebody else runs the street it waits for that one" % what)
		crossings.led = false
		check(float(w.d.lasts) >= 7.0 + (float(w.d.hl) + float(w.d.hr)) / (3.5 * 0.3048), "%s: long enough to get over: %d s" % [what, w.d.lasts])
		var buttons := w.posts.filter(func(p: SolarPost) -> bool: return p.get_children().any(func(n: Node) -> bool: return n is Usable))
		check(buttons.size() >= 2, "%s: %d buttons" % [what, buttons.size()])
		for p: SolarPost in buttons:
			w.left = 0.0
			(p.get_children().filter(func(n: Node) -> bool: return n is Usable)[0] as Usable).act.call()
			check(w.left == float(w.d.lasts), "%s: a player's press starts them" % what)


# ---------------------------------------------------------------- what can go wrong with a post

## Every call: what flashes then, what the technician can do about it, and that nothing is left of it afterwards.
func _faults() -> void:
	var all := crossings.ends
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	check(all.list.size() >= 10 and all.list.all(func(e: CrossingEnds.End) -> bool: return e.walk.d.level == "rrfb" and all.find(e.id) == e), "posts a technician can be sent to: %d" % all.list.size())
	# Which of [the post, another one] flash after a press at [the post, another one].
	var answers := {"rb_battery": [[0, 0], [0, 1]], "rb_panel": [[0, 0], [0, 1]], "rb_button": [[0, 0], [1, 1]], "rb_link": [[1, 0], [0, 1]], "rb_half": [[1, 1], [1, 1]]}
	for w: Crossings.Walk in crossings.list.filter(func(q: Crossings.Walk) -> bool: return not q.ends.is_empty()):
		_go_to(w)
		var e: CrossingEnds.End = w.ends[0]
		var what := "%s, %d" % [w.d.street, w.id]
		var quiet := func() -> void:
			for q in crossings.list:
				q.left = 0.0
				for o in q.ends:
					o.solo = 0.0
			crossings.show_walk(w)
		for kind: String in CrossingJobs.KINDS:
			var j := {"kind": kind, "site": e, "info": {}}
			CrossingJobs.inject_into(all, j, rng)
			check(not e.fine() and not CrossingJobs.mended(e) and e.post.state == e.state, "%s: %s is wrong with it" % [what, kind])
			check(e.fits(bytes_to_var(var_to_bytes(e.state))), "%s: %s can be told to others" % [what, kind])
			var four := CrossingJobs.choices(j, rng)
			check(four.size() == 4 and kind in four and four.all(func(k: String) -> bool: return CrossingJobs.CAUSES.has(k) and CrossingJobs.TELLS.has(k) and four.count(k) == 1), "%s: four causes to choose from: %s" % [kind, four])
			if answers.has(kind):
				for at in 2:
					quiet.call()
					crossings.press(w, w.ends[at].at)
					var got := [int(w.posts[0].flashing), int(w.posts[1].flashing)]
					check(got == answers[kind][at] and w.shows() == (1 in got), "%s: %s, pressed at post %d: %s flash" % [what, kind, at, got])
			quiet.call()
			crossings.watch()
			if kind == "rb_stuck":
				check(w.posts.all(func(p: SolarPost) -> bool: return p.flashing), "%s: a stuck button sets off all of them" % what)
			elif kind == "rb_on":
				check(w.posts[0].flashing and not w.posts[1].flashing, "%s: a switch only its own post" % what)
			all.put(e, {})
			quiet.call()
			crossings.press(w, e.at)
			check(CrossingJobs.mended(e) and all.changed().is_empty() and w.posts.all(func(p: SolarPost) -> bool: return p.flashing), "%s: %s put right, all flash" % [what, kind])
			quiet.call()
		check(not e.fits({"link": e.home()}) and not e.fits({"link": 99}) and not e.fits({"clock": 5}) and not e.fits({"bar": {"in": true, "bad": {"dead": true}}}) and e.fits({"door": true, "bar": {"in": false, "bad": {}}}), "%s: only what can be is let in" % what)
		# What can be touched.
		var box := all.at_hand(e)
		check(box.uses.has("bar") and box.uses.has("button") and not box.uses.has("battery"), "%s: with the door shut the battery is out of reach" % what)
		e.post.change("door", true)
		var front: Vector3 = e.post.global_transform.affine_inverse() * (box.uses.battery as Usable).global_position if box.uses.has("battery") else Vector3.ZERO
		check(front.z < 0.0 and box.uses.has("out1"), "%s: with the door open it is not, and it is in the box" % what)
		e.post.change("door", null)
		check(box.uses.has("button") and box.uses.has("bar"), "%s: the button stays when the door is shut" % what)
		e.post.near(false)
		check(not e.post.has_node("Case") and not e.post.has_node("Bar"), "%s: with nobody near it is one piece again" % what)
		# Out of sight it keeps what is wrong with it.
		all.put(e, {"mode": "ON"})
		signals.focus = w.at + Vector3(5000, 0, 0)
		crossings.refresh()
		check(e.post == null and e.state == {"mode": "ON"}, "%s: it is still broken when it is out of sight" % what)
		_go_to(w)
		check(e.post != null and e.post.state == {"mode": "ON"}, "%s: and when one comes back" % what)
		all.put(e, {})


# ---------------------------------------------------------------- the drivers

func _drivers() -> void:
	for level: String in ["signs", "rrfb"]:      # a hybrid beacon has a test of its own
		var of := crossings.list.filter(func(w: Crossings.Walk) -> bool: return w.d.level == level)
		check(not of.is_empty(), "there is one of the level %s" % level)
		if of.is_empty():
			continue
		var w: Crossings.Walk = of[0]
		_go_to(w)
		var o := 2.0
		var share := func() -> float: return range(1000).filter(func(i: int) -> bool: return w.wants(i, o) == 1).size() / 1000.0
		check(share.call() == 0.0, "%s: nobody stops for nobody" % level)
		w.waits = 1
		var dark: float = share.call()
		w.left = 10.0
		var flash: float = share.call()
		check(dark > 0.2 and dark < 0.75, "%s: some stop for who waits: %.2f" % [level, dark])
		check(flash > 0.8 and flash < 1.0 if w.beacon else flash == dark, "%s: most, but not all, once it flashes: %.2f" % [level, flash])
		w.waits = 0
		w.left = 0.0
		w.over = [Vector2(o, 0.0)] as Array[Vector2]
		check(range(50).all(func(i: int) -> bool: return w.wants(i, o) == 2), "%s: everybody stops for who is in the road" % level)
		w.over = [Vector2(o + 3.0, 1.0)] as Array[Vector2]
		check(w.wants(1, o) == 0, "%s: and goes on once they are past" % level)
		w.over.clear()
		# A player who stands at the curb and has pressed, and one who only stands there.
		crossings.feet = [w.at + w.right * (float(w.d.hr) + 0.8)] as Array[Vector3]
		crossings.watch()
		check(w.waits == (0 if w.beacon else 1), "%s: a player at the curb counts where there is no button" % level)
		crossings.press(w)
		crossings.watch()
		check(w.waits == 1, "%s: and where there is one, once it is pressed" % level)
		crossings.feet = [w.at + w.right * 1.5] as Array[Vector3]
		crossings.watch()
		check(w.over.size() == 1, "%s: a player in the road is seen" % level)
		crossings.feet = []


## One is too close to stop when somebody wants to cross, and goes on. Whoever comes behind it stops all the same.
## At a dark hybrid beacon nobody has to: hybrid_test has those.
func _behind() -> void:
	for level: String in ["signs", "rrfb"]:
		var tried := 0
		for w: Crossings.Walk in crossings.list.filter(func(q: Crossings.Walk) -> bool: return q.d.level == level):
			for id: int in traffic._of_edge[int(w.d.e) * 2] + traffic._of_edge[int(w.d.e) * 2 + 1]:
				var q: Array = traffic.lane(id).walks.filter(func(p: Array) -> bool: return p[3] == w)[0]
				if tried >= 2 or q[0] < 65.0:
					continue
				tried += 1
				_go_to(w)
				traffic.clear()
				var a := traffic.add_car(id, q[0] - 15.0, -1, 11.0)
				var b := traffic.add_car(id, q[0] - 50.0, -1, 11.0)
				w.waits = 1
				w.left = 20.0 if w.beacon else 0.0
				for i in 500:
					w.fresh = i
					if w.wants(a.uid, q[4]) == 1 and w.wants(b.uid, q[4]) == 1:
						break
				# Whoever has stood at a red light far back has not waited here yet.
				b.stopped = Crossings.STAYS + 5.0
				traffic._for_walkers(b, traffic.lane(id), true)
				b.stopped = 0.0
				check(b.gone_by != w.id, "%s, %d: a wait far back is none at the crosswalk" % [w.d.street, w.id])
				var least := 0.0
				var went := false
				for i in 12 * 15:
					traffic._step()
					least = minf(least, b.acc)
					went = went or a.lane == id and a.s > q[2] and a.v > 3.0
				check(went and b.v < 0.5 and b.s <= q[1] and b.s > q[0] - 5.0, "%s, %d: the first goes on, and the one behind stops: %.1f m before the line at %.1f m/s" % [w.d.street, w.id, q[0] - b.s, b.v])
				check(least > -4.0, "%s, %d: without a hard stop: %.1f" % [w.d.street, w.id, least])
				w.waits = 0
				w.left = 0.0
		check(tried > 0, "%s: a street long enough to try it" % level)
	traffic.clear()


# ---------------------------------------------------------------- a truck with its cones out on it

func _truck() -> void:
	var t := Truck.new()
	t.world = world
	t.traffic = traffic
	add_child(t)
	t.process_mode = Node.PROCESS_MODE_DISABLED
	for level: String in ["signs", "rrfb", "hybrid"]:
		for w: Crossings.Walk in crossings.list.filter(func(q: Crossings.Walk) -> bool: return q.d.level == level).slice(0, 3):
			var what := "%s, %d, with a truck on it" % [w.d.street, w.id]
			_go_to(w)
			traffic.clear()
			traffic._rng.seed = int(GameState.args.get("dice", 5))
			traffic._find_near()
			traffic.populate()
			var ahead := Vector3.UP.cross(w.right)
			t.global_transform = Transform3D(Basis.looking_at(ahead, Vector3.UP), w.at + w.right * (float(w.d.hr) - 1.9))
			t._basis_y = t.global_rotation.y
			t.set_cones(true)
			check(traffic.walks.values().any(func(q: Array) -> bool: return q.size() > 3 and is_same(q[3], w.d.walk)), "%s: it is closed" % what)
			var in_road := 0
			var ran := 0
			for i in 60 * 15:
				signals.clock += 1.0 / 15.0
				if i % 2 == 0:
					signals.step()
				peds._process(1.0 / 15.0)
				traffic.obstacles = peds.in_road() + (t._cones as BucketZone).obstacles()
				traffic._step()
				crossings._process(1.0 / 15.0)
				(t._cones as BucketZone)._process(1.0 / 15.0)        # the truck is off, and its flaggers would never turn a paddle
				in_road = maxi(in_road, peds.list.filter(func(p: Pedestrians.Walker) -> bool: return p.post == w and p.stage == 2).size())
				ran = maxi(ran, traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.v > 3.0 and c.pos.distance_squared_to(w.at) < 400.0).size())
			check(in_road == 0, "%s: nobody crosses there" % what)
			check(ran > 0, "%s: cars still get by" % what)
			for dir in 2:
				for id: int in traffic._of_edge[int(w.d.e) * 2 + dir]:
					var l := traffic.lane(id)
					for q: Array in l.walks:
						if q[3] == w and l.length > 1.0:
							var at: Vector3 = Traffic.along(l.pts, l.cum, (q[1] + q[2]) / 2.0)[0]
							check(absf((at - w.at).dot(ahead)) < 1.0, "%s: the cars know where it is: %.1f m off" % [what, (at - w.at).dot(ahead)])
			t.set_cones(false)
			check(traffic.walks.is_empty(), "%s: open again" % what)
	t.queue_free()
	remove_child(t)


# ---------------------------------------------------------------- people in traffic

func _people(w: Crossings.Walk) -> void:
	_go_to(w)
	traffic.clear()
	traffic._find_near()
	traffic.populate()
	peds.hour = 16.5
	traffic.hour = 16.5
	peds._rng.seed = int(GameState.args.get("dice", 5))
	traffic._rng.seed = int(GameState.args.get("dice", 5))
	var what := "%s, %d (%s%s)" % [w.d.street, w.id, w.d.level, ", trail" if w.d.has("trail") else ""]
	var crossed := {}
	var waited := {}
	var hit := {}
	var stood := {}                  # car -> s on the crosswalk
	var on := 0.0
	var hard := {}
	var gave := {}
	var passed := {}                 # those that could have stopped when somebody first wanted to cross
	var could := {}                  # car -> whether it could, and meant to all the time since
	var bold := {}
	var queue := 0
	var stuck := 0.0
	var held := ""
	var tail := INF                  # how near to the start of a lane the last car stands that waits for this
	var presses := [0]
	crossings.tell = func(_id: int, _s: float, _which: int) -> void: presses[0] += 1
	for i in SECS * 15:
		if i % 3 < 2:
			signals.step()
		if i % 150 == 0:
			peds._between(w.at)
		traffic.obstacles = peds.in_road()
		traffic._step()
		peds._process(1.0 / 15.0)
		crossings._process(1.0 / 15.0)
		for p in peds.list:
			if p.post == null:
				continue
			if p.stage == 1:
				waited[p.node] = maxf(waited.get(p.node, 0.0), p.t)
				if GameState.args.has("why") and p.t > 25.0 and int(p.t * 15.0) % 60 == 0:
					print("      %.0f s at %s, asked %s: " % [p.t, p.node.position, w.over], traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.pos.distance_squared_to(p.node.position) < 1600.0).map(func(c: Traffic.Car) -> String: return "%.1f m/s %.1f, %.1f from the middle %s" % [c.v, c.acc, (c.pos - w.at).dot(w.right.cross(Vector3.UP)), "" if c.link.is_empty() else "turning"]))
			elif p.stage == 2:
				crossed[p.node] = true
				for c in traffic.cars:
					var d := p.node.position - c.pos
					if absf(d.dot(c.dir)) < c.length * 0.5 and absf(d.dot(c.dir.cross(Vector3.UP))) < ACROSS and absf(d.y) < 2.0:
						hit[p.node] = c.v
				for r in traffic.riders.list:
					if r.pos.distance_squared_to(p.node.position) < 0.36 and r.v > 0.6:
						hit[p.node] = r.v
		var line := 0
		for c in traffic.cars:
			if not c.link.is_empty() or c.pos.distance_squared_to(w.at) > 10000.0:
				continue
			for q: Array in traffic.lane(c.lane).walks:
				if q[3] != w:
					continue
				if c.v < 0.3 and c.s > q[1] + 0.3 and c.s - c.length < q[2] - 0.3:
					stood[c] = float(stood.get(c, 0.0)) + 1.0 / 15.0
					on = maxf(on, stood[c])
				if c.v < 0.3 and c.s <= q[1] and c.s > q[0] - 4.0:
					gave[c] = true
				if c.v < 0.5 and c.s <= q[1] and c.s > q[0] - 90.0:
					line += 1
					# In a queue from the next signal they stand until it has moved off.
					if not traffic.lane(c.lane).cars.any(func(o: Traffic.Car) -> bool: return o.s > q[1] and o.s < q[1] + 60.0 and o.v < 7.0):
						if c.stopped > stuck and c.stopped > 50.0:
							held = "%.0f m before the line, lane %d, asked %d, waits %d, over %s, next ahead %s" % [q[0] - c.s, c.lane, w.wants(c.uid, q[4]), w.waits, w.over, traffic.lane(c.lane).cars.filter(func(o: Traffic.Car) -> bool: return o.s > c.s).map(func(o: Traffic.Car) -> String: return "%.0f m %.1f m/s" % [o.s - c.s, o.v])]
						stuck = maxf(stuck, c.stopped)
				if w.waits == 0 and w.over.is_empty():
					could.erase(c)
				elif w.waits > 0 and c.s <= q[1]:
					if not could.has(c):
						# As hard as a driver brakes for somebody at the curb, with a second to take it in.
						could[c] = [q[0] - c.s - c.v > c.v * c.v / (2.0 * 2.6 * c.grip), true]
					could[c][1] = could[c][1] and c.gone_by != w.id and w.wants(c.uid, q[4]) == 1
				if could.has(c) and not w.over.is_empty():
					could[c][1] = false          # it has let somebody go, or has room to go on before them
				if w.waits > 0 and c.s > q[1] and c.s < q[2] and c.v > 3.0 and could.get(c, [false])[0]:
					passed[c] = true
					if could[c][1]:
						bold[c] = c.v
				if c.acc < -6.0 and c.v > 4.0 and c.s < q[1] and c.s > q[0] - 60.0 and w.waits + w.over.size() > 0:
					if not hard.has(c):
						print("      hard: %.1f m/s, %.0f m before the line, %d waiting, in the road %s, left %.0f, it is asked %d" % [c.v, q[0] - c.s, w.waits, w.over, w.left, w.wants(c.uid, q[4])])
					hard[c] = true
		queue = maxi(queue, line)
		if i % 15 == 0:
			for dir in 2:
				for id: int in traffic._of_edge.get(int(w.d.e) * 2 + dir, []):
					var l := traffic.lane(id)
					for q: Array in l.walks:
						var back: float = q[0]
						for c in l.cars:            # the first of them is the farthest on
							if q[3] == w and c.s < q[1] and c.v < 0.5 and back - c.s < 6.0:
								back = c.s - c.length
								tail = minf(tail, back)
		if i % 600 == 0:
			await get_tree().process_frame
	crossings.tell = Callable()
	var pressed: int = presses[0]
	var times := waited.values()
	times.sort()
	_all += times
	print("  %s: %d people over the street in %.1f min, waited %.0f s in the middle and %.0f at most; pressed %d times, %d cars stopped for them, %d went by that could have stopped, %d braked hard; at most %d in the queue, the longest stood %.0f s, %.0f m from where the street begins; %.1f s on the crosswalk" % [what, crossed.size(), SECS / 60.0, times[times.size() / 2] if not times.is_empty() else 0.0, times[-1] if not times.is_empty() else 0.0, pressed, gave.size(), passed.size(), hard.size(), queue, stuck, tail, on])
	check(crossed.size() >= 3, "%s: people cross: %d" % [what, crossed.size()])
	check(hit.is_empty(), "%s: nobody is hit: %s" % [what, hit.values()])
	check(times.is_empty() or times[-1] < 90.0, "%s: nobody waits for long: %.0f s" % [what, times[-1] if not times.is_empty() else 0.0])
	check(bold.is_empty(), "%s: whoever means to stop and can does: %s" % [what, bold.values()])
	check(gave.size() >= 1 or passed.size() < 10, "%s: cars stop for them: %d" % [what, gave.size()])
	check(not w.beacon or pressed >= 2, "%s: they press the button: %d" % [what, pressed])
	check(on < 3.0, "%s: no car stands on the crosswalk: %.1f s" % [what, on])
	check(stuck < 70.0, "%s: no car stands there forever: %.0f s %s" % [what, stuck, held])
	check(tail > 0.0, "%s: no queue reaches back into a junction: %.0f m" % [what, tail])
	check(queue <= 10 * int(world.net.edges[int(w.d.e)].n) * 2, "%s: the queue stays short: %d" % [what, queue])
	check(hard.size() <= 2, "%s: next to nobody has to brake hard: %d" % [what, hard.size()])
	peds.clear()
