extends Node
## How people on bicycles get over a junction, and how long cars that turn wait for them. Without a window or the city:
##   godot --headless --path game res://scenes/bike_flow_test.tscn -- --test [--map=mesaquieta]
## --only=bench measures instead: the ways across of the whole map, and minutes of traffic at junctions with bicycle lanes.
## --minutes= and --seeds= say how much of it.

var fails := 0
var checks := 0
var net: Dictionary
var signals := Signals.new()
var traffic := Traffic.new()
var riders: Cyclists


func check(ok: bool, what: String) -> void:
	checks += 1
	print("ok    " if ok else "FAIL  ", what)
	if not ok:
		fails += 1


func _ready() -> void:
	net = Streets.read(Maps.find(GameState.map_id).dir)
	add_child(signals)
	signals.setup(net, 36000.0)
	add_child(traffic)
	traffic.setup(net, signals)
	signals.set_process(false)
	traffic.set_process(false)
	riders = traffic.riders
	if GameState.args.get("only", "") == "bench":
		_ways()
		_flow()
	else:
		_crossings()
		_round_a_bend()
		_two_wait()
		_two_to_pass()
		_owed()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


static func share(a: Array, q: float) -> float:
	return a[clampi(int(a.size() * q), 0, a.size() - 1)] if not a.is_empty() else 0.0


## How fast the ways across can be ridden, by the way they go.
func _ways() -> void:
	var by := {}
	for e in net.edges.size():
		for b in 2:
			var t := riders.track(e * 2 + b)
			for w: Dictionary in (riders._ways(t) if t else []):
				var k: String = w.mv + (" path" if t.kind == "path" else "") + (" box" if w.hold > 0.0 else "")
				if not by.has(k):
					by[k] = []
				# The time it takes at 5.5 m/s where that can be, over the time without a bend.
				by[k].append(w.v)
	for k: String in by:
		var a: Array = by[k]
		a.sort()
		print("way %s  %5d ways, m/s: least %.1f, 5%% %.1f, 25%% %.1f, half %.1f, 75%% %.1f; under 5.5: %d%%" % [k.rpad(7), a.size(), a[0], share(a, 0.05), share(a, 0.25), share(a, 0.5), share(a, 0.75), roundi(100.0 * a.filter(func(v: float) -> bool: return v < 5.5).size() / a.size())])


## The signals with the most ways for bicycles across lanes that turn right, one of each size.
func _places(n: int) -> Array:
	var all: Array = []
	for s in signals.corners:
		var lanes := 0
		var long := 0.0
		for leg: Dictionary in net.nodes[int(s.d.node)].legs:
			var t := riders.track(int(leg.e) * 2 + 1 - int(leg.end))
			if t and t.kind != "":
				lanes += 1
				for w: Dictionary in riders._ways(t):
					if w.mv == "T":
						long = maxf(long, w.length)
		if lanes > 1:
			all.append([long, s])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and a[1].id < b[1].id)
	var out := []
	for i in n:
		out.append(all[(all.size() - 1) * i / maxi(1, n - 1)])
	return out


static func gap(r: Cyclists.Rider, c: Traffic.Car) -> float:
	var to := r.pos - c.pos
	if absf(to.y) > 2.0:
		return 99.0
	var side := Vector3(-c.dir.z, 0, c.dir.x)
	var out := 99.0
	for z: float in [-0.85, -0.4, 0.0, 0.4, 0.85]:
		var q := to + r.dir * z
		var d := Vector2(maxf(0.0, absf(q.dot(c.dir)) - c.length * 0.5), maxf(0.0, absf(q.dot(side)) - (1.15 if c.length > 7.0 else 0.95)))
		out = minf(out, d.length() - 0.25)
	return out


## Whether what is left of a rider's way comes near where the car goes. Worked out here, not asked of the riders.
func _meets(c: Traffic.Car, w: Dictionary, r: Cyclists.Rider) -> bool:
	if r.link.is_empty():
		return false
	var s := r.s - Cyclists.LONG
	while s < r.link.length:
		var p := Traffic.point(r.link.pts, r.link.cum, s)
		for i in w.pts.size() - 1:
			if Geometry3D.get_closest_point_to_segment(p, w.pts[i], w.pts[i + 1]).distance_to(p) < (1.6 if c.length < 7.0 else 2.4):
				return true
		s += 0.5
	return false


## Where a rider will be so far on, by the way it means to go.
static func on(r: Cyclists.Rider, by: float) -> Vector3:
	var s := r.s + by
	var side := Vector3(-r.course.z, 0, r.course.x) * r.lat
	if not r.link.is_empty():
		return Traffic.point(r.link.pts, r.link.cum, s) + side
	if s > r.track.length and not r.want.is_empty():
		return Traffic.point(r.want.pts, r.want.cum, s - r.track.length) + side
	return Traffic.point(r.track.pts, r.track.cum, s) + side


## Whether a car really stands or drives where the rider is going to be within the next metres.
func _car_ahead(r: Cyclists.Rider) -> bool:
	for c in traffic.cars:
		if c.pos.distance_squared_to(r.pos) > 400.0:
			continue
		for k in 13:
			var q := on(r, float(k)) - c.pos
			var d := Vector2(maxf(0.0, absf(q.dot(c.dir)) - c.length * 0.5), maxf(0.0, absf(q.dot(Vector3(-c.dir.z, 0, c.dir.x))) - 0.95))
			if d.length() < 0.44:
				return true
	return false


func _rider_ahead(r: Cyclists.Rider) -> bool:
	for o in riders.list:
		if o != r and o.pos.distance_squared_to(r.pos) < 250.0:
			for k in range(1, 14):
				if on(r, float(k)).distance_to(o.pos) < 0.95:
					return true
	return false


func _flow() -> void:
	var cross := {}
	var inside := [0.0, 0]
	var outside := [0.0, 0]
	var why := {}
	var slow := 0
	var held := 0.0
	var waste := 0.0
	var waits: Array = []
	var touched := {}
	var near := {}
	var trail := {}
	var hard := 0
	var took: Array = []
	var took_all: Array = []
	var turned := 0
	for place: Array in _places(int(GameState.args.get("places", 5))).slice(int(GameState.args.get("from", 0)), int(GameState.args.get("to", 99))):
		var s: SignalSite = place[1]
		for seed_ in range(1, int(GameState.args.get("seeds", 2)) + 1):
			Dice.again(seed_)
			traffic.clear()
			traffic.focus = s.at
			traffic.hour = 17.0
			traffic._rng.seed = seed_
			riders._rng.seed = seed_
			signals.awake.clear()
			for q in signals.corners:
				if q.at.distance_to(s.at) < 450.0:
					signals.awake.append(q)
			traffic.populate()
			var inn := {}
			var wait := {}
			for i in int(float(GameState.args.get("minutes", 4)) * 60.0 / Traffic.STEP):
				if riders.list.size() < 34 and i % 10 == 0:
					riders._spawn(0.0)
				if i % 3 != 2:
					signals.step()
				traffic.obstacles = []
				var before := traffic.cars.filter(func(c: Traffic.Car) -> bool: return not c.link.is_empty() and c.link.mv != "T").size()
				var a := Time.get_ticks_usec()
				traffic._step()
				took_all.append(Time.get_ticks_usec() - a)
				turned += maxi(0, traffic.cars.filter(func(c: Traffic.Car) -> bool: return not c.link.is_empty() and c.link.mv != "T").size() - before)
				for r in riders.list:
					var ds := s.at.distance_to(r.pos)
					if r.link.is_empty():
						if inn.has(r):
							var q: Array = inn[r]
							if q[0] > 1:
								var k: String = q[1]
								if not cross.has(k):
									cross[k] = []
								cross[k].append([q[0] * Traffic.STEP, q[2] / maxf(q[0] * Traffic.STEP, 0.1) / r.cruise, q[3]])
							inn.erase(r)
						if r.v > 0.3 and r.track.length - r.s > 30.0 and ds < 260.0:
							outside[0] += r.v / r.cruise
							outside[1] += 1
					else:
						if not inn.has(r):
							inn[r] = [0, r.link.mv, r.link.length, r.v / r.cruise]
						inn[r][0] += 1
						if r.v > 0.3:
							inside[0] += r.v / r.cruise
							inside[1] += 1
					# On its way, slower than it would go, and not getting faster.
					if r.v > 0.5 and r.v < r.cruise * 0.8 and r.acc < 0.2:
						var k := ("in, " if not r.link.is_empty() else "street, ") + r.why
						if r.why == "car" and not _car_ahead(r):
							k += " beside its way"
						if r.why == "rider" and not _rider_ahead(r):
							k += " beside its way"
						why[k] = int(why.get(k, 0)) + 1
						slow += 1
					if r.acc < -2.5 and r.v > 1.0:
						hard += 1
					for c in traffic.cars:
						if c.pos.distance_squared_to(r.pos) > 140.0:
							continue
						var g := gap(r, c)
						var key := "%d %d" % [r.uid, c.uid]
						if g < 10.0:
							if not trail.has(key):
								trail[key] = []
							trail[key].append("    %d: gap %.2f; rider %s %s s %.1f of %.1f v %.1f a %.1f why %s go %s lat %.1f stopped %.0f; %s %s s %.1f of %.1f v %.1f a %.1f lat %.1f dodge %.1f" % [i, g, r.track.kind, r.link.get("mv", "lane"), r.s, r.track.length if r.link.is_empty() else r.link.length, r.v, r.acc, r.why, r.go, r.lat, r.stopped, c.kind, c.link.get("mv", "lane"), c.s, traffic.lane(c.lane).length if c.link.is_empty() else c.link.length, c.v, c.acc, c.lat, c.dodge])
						if g <= 0.0 and not touched.has(key):
							print("  they touch:")
							for q: String in trail[key].slice(-30):
								print(q)
							touched[key] = "%s %s %.1f m/s, %s %s %.1f m/s, at %s" % [r.track.kind, r.link.get("mv", "lane"), r.v, c.kind, c.link.get("mv", "lane"), c.v, c.pos]
						elif g < 0.5 and c.v > 1.0 and r.v > 0.5 and absf(c.dir.dot(r.dir)) < 0.85:
							near["%d %d" % [r.uid, c.uid]] = true
				if i % 3 == 0:
					for c in traffic.cars:
						if not c.link.is_empty() or c.want < 0 or c.v > 0.3:
							continue
						var l := traffic.lane(c.lane)
						if l.length - c.s > 5.0 or l.cars[0] != c or l.next.is_empty():
							continue
						var w: Dictionary = l.next[c.want]
						if w.mv == "T" or (l.site and l.site.aspect(l.ap, w.mv == "L" and l.is_left) not in ["G", "GA", "FY"]) or not riders.in_way(c, l, l.length - c.s):
							if wait.has(c):
								waits.append(wait[c])
								wait.erase(c)
							continue
						held += Traffic.STEP * 3.0
						wait[c] = float(wait.get(c, 0.0)) + Traffic.STEP * 3.0
						var due: bool = riders._to_node.get(l.to, []).any(func(r: Cyclists.Rider) -> bool: return r.go and (r.track.length - r.s) / maxf(r.v, 1.8) < 5.0 and not r.want.is_empty() and riders.crosses(w, Cyclists._part(r)))
						if not due and not riders._on_node.get(l.to, []).any(func(r: Cyclists.Rider) -> bool: return riders.crosses(w, Cyclists._part(r)) and _meets(c, w, r)):
							waste += Traffic.STEP * 3.0
			for i in 60:
				var a := Time.get_ticks_usec()
				riders.step()
				took.append(Time.get_ticks_usec() - a)
		print("  %s, %.0f m across, %d turned, %d touched" % [s.d.name, place[0], turned, touched.size()])
	for k: String in cross:
		var a: Array = cross[k].map(func(q: Array) -> float: return q[0])
		var pace: Array = cross[k].map(func(q: Array) -> float: return q[1])
		var moving: Array = cross[k].filter(func(q: Array) -> bool: return q[2] > 0.6).map(func(q: Array) -> float: return q[1])
		a.sort()
		pace.sort()
		moving.sort()
		print("across %s  %4d riders: half in %.1f s, 90%% in %.1f s; pace of cruise %.2f, of the %d that came rolling %.2f" % [k, a.size(), share(a, 0.5), share(a, 0.9), share(pace, 0.5), moving.size(), share(moving, 0.5)])
	print("mean pace of cruise while moving: %.2f in junctions, %.2f in the street" % [inside[0] / maxi(inside[1], 1), outside[0] / maxi(outside[1], 1)])
	print("slow and not speeding up, by reason, rider steps: %s; braked hard in %d steps" % [why, hard])
	print("cars at a green: held by riders %.0f s, of it %.0f s with the way clear; %d waits; %d turned" % [held, waste, waits.size(), turned])
	print("touched: %d, near misses: %d" % [touched.size(), near.size()])
	for q: String in touched.values().slice(0, 12):
		print("   ", q)
	took.sort()
	took_all.sort()
	if riders.has_method("_where"):
		# What it takes to find where two ways meet, which is kept from then on.
		var each: Array = []
		for key: String in riders._spans.keys().slice(0, 300):
			var q := key.split("|")
			for id: int in traffic._into.get(int(net.edges[int(q[1].get_slice(">", 0)) / 2]["a" if int(q[1].get_slice(">", 0)) % 2 else "b"]), []):
				for w: Dictionary in traffic.lane(id).next:
					if str(w.id) == q[0]:
						for r: Dictionary in riders._ways(riders.track(int(q[1].get_slice(">", 0)))):
							if r.id == q[1]:
								riders._spans.erase(key)
								var from := Time.get_ticks_usec()
								riders._where(w, r, float(q[2]))
								each.append(Time.get_ticks_usec() - from)
		each.sort()
		print("where two ways meet: %d found, half in %d us, 99%% in %d" % [each.size(), share(each, 0.5), share(each, 0.99)])
	print("cost: riders %d us a step, 99%% %d; all traffic %d us, 99%% %d, most %d" % [share(took, 0.5), share(took, 0.99), share(took_all, 0.5), share(took_all, 0.99), took_all[-1]])


# ---------------------------------------------------------------- one car and one rider

## A rider straight on beside a lane that turns right over their way, and lanes that turn left over it, where the way
## across is short and where it is as long as there is on this map.
func _crossings() -> void:
	var all: Array = []
	for s in signals.corners:
		for leg: Dictionary in net.nodes[int(s.d.node)].legs:
			var t := riders.track(int(leg.e) * 2 + 1 - int(leg.end))
			if t == null or t.kind in ["", "path"] or t.cross >= 0 or t.length < 60.0 or t.ap.is_empty():
				continue
			for w: Dictionary in riders._ways(t):
				if w.mv != "T":
					continue
				for id: int in traffic._into[t.node]:
					var l := traffic.lane(id)
					for i in l.next.size():
						if l.edge == t.edge and l.next[i].mv == "R" and riders.crosses(l.next[i], w):
							all.append([w.length, s, t, w, l, i])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	check(all.size() > 20, "%d right turns go over a bicycle lane at a signal" % all.size())
	if all.is_empty():
		return
	for k in 2:
		var q: Array = all[0 if k == 0 else -1]
		var size := "%s crossing, %.0f m" % ["a small" if k == 0 else "the largest", q[0]]
		signals.awake.assign([q[1]])
		for i in 3000:
			if q[1].aspect(q[2].ap, false) == "G":
				break
			signals.step()
		check(q[1].aspect(q[2].ap, false) == "G", "%s: they have a green light" % size)
		for kind: String in ["sedan", "bus"]:
			_released(size + ", " + kind + " turning right", q, q[4], q[5], kind)
			_released(size + ", " + kind + " turning right, player on the bicycle", q, q[4], q[5], kind, true)
		# Whoever comes the other way and turns left.
		for id: int in traffic._into[q[2].node]:
			var l := traffic.lane(id)
			var done := false
			for i in l.next.size():
				if l.edge != q[2].edge and l.next[i].mv == "L" and l.pts[-1].distance_to(q[2].pts[-1]) > float(q[0]) * 0.6 and riders.crosses(l.next[i], q[3]) and (l.pts[-1] - l.pts[-2]).normalized().dot((q[2].pts[-1] - q[2].pts[-2]).normalized()) < -0.8:
					for kind: String in ["sedan", "bus"]:
						_released(size + ", " + kind + " turning left", q, l, i, kind)
						_released(size + ", " + kind + " turning left, player on the bicycle", q, l, i, kind, true)
					done = true
					break
			if done:
				break
		_guest(size, q)
		_ridden(size, q)


func _car(kind: String, l: Traffic.Lane, want: int) -> Traffic.Car:
	var c := Traffic.Car.new()
	c.kind = kind
	c.length = Vehicles.LENGTH[kind]
	c.lane = l.id
	c.want = want
	c.s = l.length - 0.5
	c.stopped = 3.0
	traffic._place(c)
	return c


## Every place such a car has on its way over, a third of a metre apart: [nose, middle, the way it points].
func _path(kind: String, l: Traffic.Lane, want: int) -> Array:
	var c := _car(kind, l, want)
	var out := []
	var w: Dictionary = l.next[want]
	c.link = w
	c.s = 0.0
	while c.s < w.length:
		traffic._place(c)
		out.append([c.s, c.pos, c.dir])
		c.s += 0.33
	c.link = {}
	c.lane = w.to
	var done: float = w.length
	c.s -= w.length
	while c.s < c.length + 1.0:
		traffic._place(c)
		out.append([done + c.s, c.pos, c.dir])
		c.s += 0.33
	return out


func _rider(t: Cyclists.Track, w: Dictionary, back: float, v: float) -> Cyclists.Rider:
	riders.clear()
	var r := Cyclists.Rider.new()
	r.track = t
	r.want = w
	r.kind = "hybrid"
	r.s = t.length - back
	r.v = v
	r.cruise = 5.5
	riders._place(r)
	riders.list.append(r)
	riders._index()
	return r


## Rides on at the same pace, whatever anybody does.
func _roll(r: Cyclists.Rider, by: float) -> void:
	r.s += by
	if r.link.is_empty() and r.s >= r.track.length:
		r.s -= r.track.length
		r.link = r.want
	riders._place(r)
	riders._index()


func _released(what: String, q: Array, l: Traffic.Lane, want: int, kind: String, player := false) -> void:
	var c := _car(kind, l, want)
	var path := _path(kind, l, want)
	var r := _rider(q[2], q[3], 44.0, 5.5)
	if player:
		riders.list.clear()
		riders._index()
		riders.guests.assign([r])
	var free_at := INF            # when the way is clear for good
	var go_at := INF              # when the car is told so for good
	var ran := 0
	var early := 0
	var secs := 0.0
	var ghost := Traffic.Car.new()
	ghost.length = c.length
	while r.link.is_empty() or r.s < r.link.length - 0.5:
		var held := riders.in_way(c, l, 0.5)
		c.stopped = 20.0 if player else 3.0       # as after a red light
		# Whether the car, had it gone now and driven on, would have come near them.
		if not held:
			var v := 0.0
			var nose := -0.5
			var at := r.s
			var link := r.link
			var stood := [r.rear, r.dir]
			var hit := false
			var i := 0
			while i < path.size() and nose < path[-1][0]:
				v = minf(v + 1.5 * Traffic.STEP, 4.8 if l.next[want].mv == "R" else 6.2)
				nose += v * Traffic.STEP
				while i < path.size() - 1 and path[i][0] < nose:
					i += 1
				_roll(r, r.v * Traffic.STEP)
				ghost.pos = path[i][1]
				ghost.dir = path[i][2]
				if gap(r, ghost) < 0.0:
					hit = true
					break
				if not r.link.is_empty() and r.s > r.link.length - 0.5:
					break
			ran += int(hit)
			r.s = at
			r.link = link
			r.rear = stood[0]
			r.dir = stood[1]
			riders._place(r)
			riders._index()
			go_at = minf(go_at, secs) if not r.link.is_empty() else INF
		else:
			go_at = INF
		if not r.link.is_empty():
			var near := false
			for p: Array in path:
				ghost.pos = p[1]
				ghost.dir = p[2]
				if gap(r, ghost) < 0.0:
					near = true
					break
			# Those before the car's way are counted by the drive above.
			if near:
				free_at = INF
				early += int(not held and r.v > 0.0 and riders.crosses(l.next[want], r.link))
			elif free_at == INF:
				free_at = secs
		_roll(r, r.v * Traffic.STEP)
		secs += Traffic.STEP
	riders.guests.clear()
	if go_at == INF:
		go_at = secs
	check(ran == 0, "%s: whenever it may go, it gets by without touching them (%d times not)" % [what, ran])
	check(early == 0, "%s: it never goes while they are still in its way (%d steps)" % [what, early])
	check(go_at - free_at < 0.75, "%s: it goes %.1f s after they are out of its way" % [what, go_at - free_at])


## The same with a player on the bicycle.
func _guest(size: String, q: Array) -> void:
	for kind: String in ["sedan", "bus"]:
		var l: Traffic.Lane = q[4]
		var c := _car(kind, l, q[5])
		var path := _path(kind, l, q[5])
		var r := _rider(q[2], q[3], 2.0, 5.0)
		riders.list.clear()
		riders._index()
		riders.guests.assign([r])
		var early := 0
		var late := 0.0
		var been := false
		var ghost := Traffic.Car.new()
		ghost.length = c.length
		while r.link.is_empty() or r.s < r.link.length - 0.5:
			_roll(r, 5.0 * Traffic.STEP)
			var near := false
			for p: Array in path:
				ghost.pos = p[1]
				ghost.dir = p[2]
				near = near or gap(r, ghost) < 0.0
			var held := riders.in_way(c, l, 0.5)
			early += int(near and not held)
			been = been or near
			late += Traffic.STEP * float(held and not near and been)
		riders.guests.clear()
		check(early == 0, "%s, %s: it waits for a player on a bicycle until the back wheel is by (%d steps)" % [size, kind, early])
		check(late < 0.75, "%s, %s: and no longer than %.1f s after" % [size, kind, late])


## Ridden with nobody about: at their own pace straight over, and soon up to it from a stop.
func _ridden(size: String, q: Array) -> void:
	traffic.cars.clear()
	var r := _rider(q[2], q[3], 40.0, 5.5)
	var secs := 0.0
	while (r.link.is_empty() or r.s < r.link.length - 0.3) and secs < 60.0:
		if not r.link.is_empty():
			secs += Traffic.STEP
		riders._think(r)
		riders._move(r)
		if r.link.is_empty() and r.track != q[2]:
			break
		r.want = q[3] if r.link.is_empty() else r.want
	check(secs < float(q[0]) / 5.5 * 1.08, "%s: straight over in %.1f s, %.1f at their pace" % [size, secs, float(q[0]) / 5.5])
	r = _rider(q[2], q[3], 0.2, 0.0)
	secs = 0.0
	while r.v < 5.5 * 0.8 and secs < 20.0:
		secs += Traffic.STEP
		riders._think(r)
		riders._move(r)
	check(secs < 5.5, "%s: from a stop to most of their pace in %.1f s" % [size, secs])
	# A turn slows them where it bends, and not before and after it.
	for w: Dictionary in riders._ways(q[2]):
		if w.mv != "R" or w.length < 6.0:
			continue
		r = _rider(q[2], w, 20.0, 5.5)
		secs = 0.0
		var least := 9.0
		var on := q[2] as Cyclists.Track
		while secs < 30.0 and (r.track == on or r.s < 15.0):
			secs += Traffic.STEP
			riders._think(r)
			riders._move(r)
			least = minf(least, r.v)
		var far: float = 35.0 + w.length
		check(least > 2.0 and least < 5.6 and secs < far / 5.5 * 1.2, "%s: right in %.1f s, %.1f at their pace; %.1f m/s in the bend" % [size, secs, far / 5.5, least])
	riders.clear()


## A car that stands in the street just where it bends: they see it by the way they ride, not by the way they look.
func _round_a_bend() -> void:
	var best: Array = []
	for e in net.edges.size():
		var t := riders.track(e * 2)
		if t == null or t.kind == "path" or t.length < 80.0:
			continue
		for i in range(20, int(t.length) - 30, 3):
			var turn: float = Traffic.along(t.pts, t.cum, i)[1].angle_to(Traffic.along(t.pts, t.cum, i + 14.0)[1])
			if turn > 0.3 and (best.is_empty() or turn > best[0]) and turn < 1.2:
				best = [turn, t, float(i)]
	if best.is_empty():
		return
	var on: Cyclists.Track = best[1]
	var r := _rider(on, {}, on.length - best[2] + 12.0, 7.2)
	r.cruise = 7.2
	var c := Traffic.Car.new()
	c.length = 4.8
	c.stopped = 1.0
	var q := Traffic.along(on.pts, on.cum, float(best[2]) + 14.0)
	c.pos = q[0]
	c.dir = q[1]
	c.lane = 0
	traffic.cars.assign([c])
	var least := 99.0
	var hard := 0.0
	for i in 120:
		riders._think(r)
		riders._move(r)
		least = minf(least, gap(r, c))
		hard = minf(hard, r.acc if r.v > 1.0 else 0.0)
	check(least > 0.1 and r.v == 0.0 and hard > -3.5, "they stop %.1f m behind a car that stands where the street bends by %.0f degrees, braking at %.1f at most" % [least, rad_to_deg(best[0]), -hard])
	traffic.cars.clear()
	riders.clear()


## A car is out in the other lane to go by one rider, and comes up to a second. Somebody waits where its stretch ends, so
## it gets no more of the street: it goes in behind the second, and not on round.
func _two_to_pass() -> void:
	riders.clear()
	for e in net.edges.size():
		for k in 2:
			var t := riders.track(e * 2 + k)
			if t == null or t.kind == "path" or t.length < 300.0 or traffic._of_edge.get(e * 2 + k, []).size() != 1 or traffic._of_edge.get(e * 2 + 1 - k, []).size() != 1:
				continue
			var l := traffic.lane(traffic._of_edge[e * 2 + k][0])
			var o := traffic.lane(traffic._of_edge[e * 2 + 1 - k][0])
			if l.length < 300.0 or l.speed < 10.0:
				continue
			var c := _car("sedan", l, 0 if not l.next.is_empty() else -1)
			c.s = 80.0
			c.v = 10.5
			traffic._place(c)
			l.cars.assign([c])
			traffic.cars.assign([c])
			var r := _rider(t, {}, t.length - 92.0, 5.5)
			var z := riders.room(c, l).z
			var p: Traffic.Pass = traffic.passes[-1] if z < 0.0 and not traffic.passes.is_empty() else null
			if p == null or c not in p.cars:
				l.cars.clear()
				traffic.passes.clear()
				continue
			c.dodge = z
			c.lat = z
			for i in 41:             # all of it is over there, and not only the nose
				c.s = 60.0 + i * 0.5
				traffic._place(c)
			var a := _car("sedan", o, 0 if not o.next.is_empty() else -1)
			a.s = float(p.over[0][1]) - 2.0
			a.v = 6.0
			traffic._place(a)
			o.cars.assign([a])
			traffic.cars.append(a)
			var beside := riders.room(c, l).z
			_rider(t, {}, t.length - (c.s + 20.0), 6.5)
			var next := riders.room(c, l).z
			check(beside < -0.2, "a car that is out goes on past the rider it went out for")
			check(next > -0.2, "and not round the next, with somebody coming where its stretch ends: %.1f m over" % next)
			l.cars.clear()
			o.cars.clear()
			traffic.cars.clear()
			traffic.passes.clear()
			riders.clear()
			return
	check(false, "there is a street to pass two riders in")


## A left turn that has waited may finish on red. That is for the signal it waited at.
func _owed() -> void:
	for s in signals.corners:
		for id: int in traffic._into[int(s.d.node)]:
			var l := traffic.lane(id)
			for i in l.next.size():
				if l.next[i].mv == "L":
					var c := _car("sedan", l, i)
					c.s = l.length - 0.01
					c.v = 3.0
					c.owed = 2.0
					l.cars.assign([c])
					traffic.cars.assign([c])
					traffic._move(c, 0)
					check(not c.link.is_empty() and c.owed == 0.0, "whoever waited to turn left does not run the red at the next signal")
					traffic.cars.clear()
					l.cars.clear()
					c.link.cars.clear()
					traffic._on_node.clear()
					return


## Two who wait halfway through a left turn stand side by side: the second is not left out behind, where cars turn.
func _two_wait() -> void:
	for e in net.edges.size() * 2:
		var t := riders.track(e)
		if t == null or t.kind == "path":
			continue
		for w: Dictionary in riders._ways(t):
			if w.hold < 14.0 or not w.has("then"):
				continue
			var first := _rider(t, w, 0.0, 0.0)
			first.link = w
			first.s = w.hold
			first.rear = Vector3.ZERO
			riders._place(first)
			first.rear = first.front - first.course * 1.06
			riders._place(first)
			var r := Cyclists.Rider.new()
			r.track = t
			r.link = w
			r.want = w
			r.s = w.hold - 12.0
			r.v = 3.0
			r.cruise = 5.0
			riders._place(r)
			riders.list.append(r)
			var least := 99.0
			for i in 200:
				riders._index()
				riders._think(r)
				riders._move(r)
				least = minf(least, first.pos.distance_to(r.pos))
			check(r.v == 0.0 and r.s > w.hold - 0.5 and least > 0.7, "the second to wait halfway through a left turn stops beside the first, %.2f m behind and %.2f m from them" % [w.hold - r.s, least])
			# And then on, one after the other.
			var on := 0
			least = 99.0
			first.waited = 99.0
			for i in 900:
				if t.site != null:
					signals.awake.assign([t.site])
					signals.step()
				riders._index()
				for q: Cyclists.Rider in [first, r]:
					riders._think(q)
				for q: Cyclists.Rider in [first, r]:
					if q.link.is_empty() and q.s > q.track.length - 30.0:
						q.v = 0.0
						continue
					riders._move(q)
				var to := r.pos - first.pos
				if absf(to.dot(first.dir)) < Cyclists.LONG * 2.0 and absf(to.dot(Vector3(-first.dir.z, 0, first.dir.x))) < 0.5:
					on += 1
			check(on == 0 and first.link.is_empty() and r.link.is_empty(), "and they go on without riding into each other (%d steps)" % on)
			riders.clear()
			return
