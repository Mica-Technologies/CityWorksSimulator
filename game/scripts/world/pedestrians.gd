class_name Pedestrians
extends Node3D
## People on the sidewalks near the player. They come along a street, and either go on round the corner or press the
## button, wait for the walk sign and cross. Where the signal is dark or flashing they look and go.

const MOST := 18
const RANGE := 130.0

class Walker:
	var node: Human
	var seed_ := 0
	var site: SignalSite          # none at a crosswalk with STOP signs, or in the middle of a block
	var post: Crossings.Walk      # and there it is this one
	var half := false             # they have looked again on its island and walk on
	var way: Dictionary
	var pts: Array[Vector3] = []      # the way they go
	var k := 1                # the point they are making for
	var cross := -1           # they wait at this one and cross to the next; none when they stay on this side
	var stage := 0           # 0 walking, 1 waiting, 2 crossing
	var t := 0.0
	var pace := 1.35
	var lets := 0.0           # how long they have stood in the street to let a car out of their way
	var pressed := -1.0       # when they pressed the button of a crossing in the middle of a block, on their own clock

var signals: Signals
var world: World
var traffic: Traffic
var schools: SchoolZones
var crossings: Crossings
var hour := 10.0
var list: Array[Walker] = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var raining := false


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 1.2
		Boot.breathe()
		_more()                  # the first of them all takes a while
		Boot.breathe()
	for i in range(list.size() - 1, -1, -1):
		var w := list[i]
		if not _go(w, delta):
			w.node.queue_free()
			list.remove_at(i)


func clear() -> void:
	for w in list:
		w.node.queue_free()
	list.clear()


## Those in the road, for the cars to stop for.
func in_road() -> Array:
	var out := []
	for w in list:
		if w.stage == 2:
			out.append([w.node.position, 0.6])
			if w.post != null:
				# Drivers see to these by themselves (Traffic._for_walkers). A step ahead is as near as they come.
				if not w.post.d.has("isle") or absf((w.node.position - w.post.at).dot(w.post.right)) > float(w.post.d.isle[1]):
					out.append([w.node.position + (w.pts[w.cross + 1] - w.node.position).limit_length(1.2), 0.6])
			elif w.site == null:
				# Nothing holds the cars at a STOP sign but the sight of them: drivers wait until the whole of the way is free.
				var f := (w.pts[w.cross + 1] - w.node.position) / 3.0
				for i in range(1, 4):
					out.append([w.node.position + f * i, 0.6])
			elif w.seed_ < 0 and w.lets == 0.0:
				# For a child a driver who turns waits a step sooner.
				out.append([w.node.position + (w.pts[w.cross + 1] - w.node.position).limit_length(1.8), 0.6])
	return out


func _more() -> void:
	var busy: float = Traffic.DEMAND[int(hour) % 24]
	# Each place has its own share, or the busiest one would take them all.
	var place := signals.focus
	var count := list.size()
	if not signals.foci.list.is_empty():
		place = signals.foci.any(signals.focus, Vector3.FORWARD, _rng.randf())[0]
		count = list.filter(func(w: Walker) -> bool: return w.node.position.distance_to(place) < RANGE * 2.0).size()
	if schools != null and schools.on > 0 and count < MOST - 3 and _rng.randf() < 0.5 and _pupils(place):
		return
	if count >= int(MOST * clampf(busy, 0.1, 1.0)):
		return
	if crossings != null and _rng.randf() < 0.4 and _between(place):
		return
	var near := signals.awake.filter(func(s: SignalSite) -> bool: return not Hybrid.is_one(s.d) and s.at.distance_to(place) < RANGE and not s.d.crosswalks.is_empty())
	if near.is_empty():
		return
	var s: SignalSite = near[_rng.randi() % near.size()]
	if _rng.randf() > (1.0 if s.d.district == "downtown" else 0.35):
		return
	var w := Walker.new()
	w.site = s
	Streets.walks(world.net, s.d)
	# Where a sidewalk is closed they come another way: over the street at the corner.
	for i in 6:
		if not _draw_up(w):
			return
		if not _shut(w):
			break
		if i == 5:
			return
	_set_out(w)


## Somebody who comes to a crossing in the middle of a block, alone or with another. True where there is one near here.
func _between(place: Vector3) -> bool:
	# A few at a time, and then the cars have the street for a while.
	var near := crossings.list.filter(func(q: Crossings.Walk) -> bool:
		return q.at.distance_to(place) < RANGE and q.quiet > Crossings.PAUSE and list.filter(func(p: Walker) -> bool: return p.post == q and (p.stage == 1 or p.stage == 0 and p.k <= p.cross)).size() < 3)
	if near.is_empty():
		return false
	var w := Walker.new()
	w.post = near[_rng.randi() % near.size()]
	for i in 4:
		if not _draw_up(w, [w.post.d.walk]):
			return true
		if not _shut(w):
			break
		if i == 3:
			return true
	_set_out(w)
	if _rng.randf() < 0.22:
		var o := Walker.new()
		o.post = w.post
		o.way = w.way
		o.pace = w.pace * _rng.randf_range(0.97, 1.03)
		o.cross = w.cross
		var back := (w.pts[0] - w.pts[1]).normalized()
		for p in w.pts:
			o.pts.append(p + back.cross(Vector3.UP) * 0.6)
		o.pts[0] += back * 0.4
		_start(o, false)
	return true


## A few children on their way to school or home, now and then with a grown-up. True when there is a school near here, and it is time.
func _pupils(place: Vector3) -> bool:
	var q := schools.rush(place, RANGE * 1.5)
	if q.is_empty():
		return false
	var z: Dictionary = q[0]
	var w := Walker.new()
	w.site = signals.by_node.get(int(z.node))
	if w.site != null:
		Streets.walks(world.net, w.site.d)
	if not _draw_up(w, z.get("walks", [])) or _shut(w):
		return true
	var n := 1 + _rng.randi() % 3
	var grown := _rng.randf() < 0.35
	w.pace = 1.25
	_set_out(w, not grown)
	var back := (w.pts[0] - w.pts[1]).normalized()
	for i in range(1, n + int(grown)):
		var o := Walker.new()
		o.site = w.site
		o.way = w.way
		o.pace = w.pace * _rng.randf_range(0.97, 1.05)
		o.cross = w.cross
		# Beside and behind the first of them, all the same way.
		var side := back.cross(Vector3.UP) * (0.55 if i % 2 == 1 else -0.1)
		for k in w.pts.size():
			o.pts.append(w.pts[k] + side)
		o.pts[0] += back * 0.5 * i
		_start(o, true)
	return true


## Whether the way leads over a sidewalk that is closed.
func _shut(w: Walker) -> bool:
	if traffic == null or traffic.walks.is_empty():
		return false
	for k in w.pts.size() - 1:
		if k != w.cross and _over(w.pts[k], w.pts[k + 1]) < 1e6:
			return true
	return w.cross >= 0 and _no_crossing(w)


## Whether the crosswalk they mean to take is closed: a truck stands in it.
func _no_crossing(w: Walker) -> bool:
	for q: Array in traffic.walks.values():
		if q.size() > 3 and is_same(q[3], w.way):
			return true
	return false


## How far along from one place to another a closed sidewalk begins, or a great many.
func _over(from: Vector3, to: Vector3) -> float:
	var out := 1e9
	for q: Array in traffic.walks.values():
		if q.size() > 3:
			continue
		var c := Geometry2D.get_closest_points_between_segments(Vector2(from.x, from.z), Vector2(to.x, to.z), Vector2(q[0].x, q[0].z), Vector2(q[1].x, q[1].z))
		if c[0].distance_to(c[1]) < float(q[2]):
			out = minf(out, minf(Vector2(from.x, from.z).distance_to(Vector2(q[0].x, q[0].z)), Vector2(from.x, from.z).distance_to(Vector2(q[1].x, q[1].z))))
	return out


## Chooses which way somebody goes at this junction. False where there is none.
func _draw_up(w: Walker, all_ := []) -> bool:
	w.cross = -1
	var ways: Array = (all_ if w.site == null else w.site.d.crosswalks).filter(func(c: Dictionary) -> bool: return not c.on[0].is_empty() and not c.on[1].is_empty())
	if ways.is_empty():
		return false
	w.way = ways[_rng.randi() % ways.size()]
	var over := _rng.randf() < 0.6
	var end := _rng.randi() % 2
	var here: Array = w.way.on[end]
	var there: Array = w.way.on[1 - end] if over else here
	var i := _rng.randi() % here.size()
	var j := _rng.randi() % there.size()
	if not over:
		if here.size() < 2:
			return false
		j = 1 - i
	var line: Array[Vector3] = []
	for q: Array in here[i]:
		line.push_front(Vector3(q[0], q[1], q[2]))
	if over:
		var a := _v(w.way.b if end else w.way.a)
		var b := _v(w.way.a if end else w.way.b)
		var f := (b - a).normalized()
		w.cross = line.size()
		line.append(a - f * 1.1)
		line.append(b + f * 1.1)
	for q: Array in there[j].slice(0 if over else 1):
		line.append(Vector3(q[0], q[1], q[2]))
	w.pace = _rng.randf_range(1.15, 1.6)
	_place(w, line)
	return true


func _set_out(w: Walker, child := false) -> void:
	# They come from the end that is farther off.
	var who := signals.foci.nearest(w.pts[0], signals.focus)
	if w.pts[0].distance_to(who) < w.pts[-1].distance_to(who):
		_turn(w)
	_start(w, child)


func _start(w: Walker, child: bool) -> void:
	w.seed_ = _rng.randi() % 1000000
	if child:
		w.seed_ = -1 - w.seed_
	w.node = Human.make(w.seed_)
	w.node.umbrella = raining and _rng.randf() < 0.7
	w.node.phone = not child and not w.node.umbrella and _rng.randf() < 0.12
	# The old and the stout take their time.
	w.pace *= 1.0 - 0.28 * maxf(0.0, w.node.look.age - 0.6) - 0.08 * maxf(0.0, w.node.look.heavy)
	w.node.position = w.pts[0]
	add_child(w.node)
	w.node.position.y = world.ground(w.pts[0], w.pts[0].y - 0.5, w.pts[0].y + 1.6)
	list.append(w)


## People who come to one crosswalk together and mean to cross it: a school letting out.
func group(s: SignalSite, k: int, n: int, end: int) -> int:
	var way: Dictionary = s.d.crosswalks[k]
	var a := _v(way.b if end else way.a)
	var b := _v(way.a if end else way.b)
	var f := (b - a).normalized()
	for i in n:
		var w := Walker.new()
		w.site = s
		w.way = way
		w.cross = 1
		var line: Array[Vector3] = [a - f * (4.0 + i * 0.7), a - f * 1.1, b + f * 1.1, b + f * (9.0 + i * 0.5)]
		w.pace = _rng.randf_range(1.2, 1.5)
		_place(w, line)
		w.seed_ = _rng.randi() % 1000000
		w.node = Human.make(w.seed_)
		w.node.position = w.pts[0]
		add_child(w.node)
		w.node.position.y = world.ground(w.pts[0], w.pts[0].y - 0.5, w.pts[0].y + 1.6)
		list.append(w)
	return n


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## Turns round where they stand.
func _back(w: Walker) -> void:
	var at := w.k
	_turn(w)
	w.k = clampi(w.pts.size() - at, 1, w.pts.size() - 1)


## The same way from the other end.
func _turn(w: Walker) -> void:
	w.pts.reverse()
	w.k = 1
	if w.cross >= 0:
		w.cross = w.pts.size() - 2 - w.cross


## Moves the line to one side, to where no post, tree or other person is in the way.
func _place(w: Walker, line: Array[Vector3]) -> void:
	var half := clampf(float(w.way.wide) / 2.0 - 0.38, 0.1, 1.2)
	var wide := maxf(0.4, float(w.way.w) / 2.0 - 0.35)
	var least := 1e9
	for i in 10:
		var o := _rng.randf_range(-1.0, 1.0)
		var pts: Array[Vector3] = []
		for k in line.size():
			var f := (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)])
			if w.cross >= 0 and (k == w.cross or k == w.cross + 1):
				f = line[w.cross + 1] - line[w.cross]
				pts.append(line[k] + f.cross(Vector3.UP).normalized() * o * wide)
			else:
				pts.append(line[k] + f.cross(Vector3.UP).normalized() * o * half)
		var bad := 0.0
		for k in pts.size() - 1:
			if k != w.cross:
				bad += _blocked(pts[k], pts[k + 1])
		if w.cross >= 0:
			for q in list:
				if q.stage < 2 and q.cross >= 0 and q.pts[q.cross].distance_to(pts[w.cross]) < 0.65:
					bad += 1.0
		if bad < least:
			least = bad
			w.pts = pts
		if bad == 0.0:
			break
	_round(w, line)


## Bends the way round the signal's own poles, on the side the middle of the sidewalk is.
func _round(w: Walker, line: Array[Vector3]) -> void:
	if w.site == null and w.post == null:
		return
	var poles: Array = w.site.d.poles if w.site else (w.post.site.d.poles if w.post.site else w.post.d.posts)
	for turn in 9:
		var clear := true
		for q: Dictionary in poles:
			var at := Vector2(q.p[0], q.p[2])
			for k in w.pts.size() - 1:
				var a := Vector2(w.pts[k].x, w.pts[k].z)
				var b := Vector2(w.pts[k + 1].x, w.pts[k + 1].z)
				var c := Geometry2D.get_closest_point_to_segment(at, a, b)
				if c.distance_to(at) > 0.55:
					continue
				clear = false
				var side := (b - a).normalized().orthogonal()
				var mid := at
				var near := 1e9
				for i in line.size() - 1:
					var m := Geometry2D.get_closest_point_to_segment(at, Vector2(line[i].x, line[i].z), Vector2(line[i + 1].x, line[i + 1].z))
					if m.distance_to(at) < near:
						near = m.distance_to(at)
						mid = m
				var to := mid if near > 0.05 else c
				if side.dot(to - at) < 0.0:
					side = -side
				var out := at + side * (0.66 + turn * 0.1)
				# An end that is too near moves; a leg that passes too near gets a bend.
				var end := k if c.distance_to(a) < 0.3 else (k + 1 if c.distance_to(b) < 0.3 else -1)
				if end >= 0:
					w.pts[end] = Vector3(out.x, w.pts[end].y, out.y)
				else:
					w.pts.insert(k + 1, Vector3(out.x, lerpf(w.pts[k].y, w.pts[k + 1].y, a.distance_to(c) / maxf(a.distance_to(b), 0.01)), out.y))
					if w.cross > k:
						w.cross += 1
				break
		if clear:
			return


## What stands between two places on the sidewalk.
func _blocked(from: Vector3, to: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 3
	var box := BoxShape3D.new()
	q.shape = box
	var way := to - from
	way.y = 0.0
	if way.length() < 0.05:
		return 0.0
	box.size = Vector3(0.62, 0.8, way.length() + 0.5)
	var mid := (from + to) / 2.0
	q.transform = Transform3D(Basis.looking_at((to - from).normalized(), Vector3.UP), Vector3(mid.x, world.ground(mid, mid.y - 0.5, mid.y + 1.6) + 1.25, mid.z))
	return 0.0 if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() else 1.0


func _go(w: Walker, delta: float) -> bool:
	var goal := w.pts[w.k]
	if w.stage == 1:
		w.t += delta
		if traffic != null and not traffic.walks.is_empty() and _no_crossing(w):
			w.stage = 0
			_back(w)
			return true
		if w.post != null:
			_at_post(w)
			w.node.stand(delta)
			return true
		if w.site == null:
			# At STOP signs they look, and go when nobody is about to be there, or has stopped for them.
			if w.t > 1.5 and _free(w):
				w.stage = 2
				w.k = w.cross + 1
			w.node.stand(delta)
			return true
		var off: Officer = traffic.officers.get(int(w.site.d.node)) if traffic else null
		if off != null:
			# An officer stands there: they go when they are waved over, whatever the signal says.
			if w.t > 0.6 and off.lets(w.way):
				w.stage = 2
				w.k = w.cross + 1
				off.walked += 1
			w.node.stand(delta)
			return true
		var p := int(w.way.phase)
		var c := w.site.ctl
		var normal := w.site.cab.mode == Cabinet.NORMAL
		if normal and w.t > 0.8 and w.t - delta <= 0.8:
			# The button at this end of the crossing.
			var best := -1
			var near := INF
			for i in w.site.d.peds.size():
				var q: Dictionary = w.site.d.peds[i]
				var at: Array = w.site.d.poles[int(q.pole)].p
				var gap := Vector2(at[0] - w.node.position.x, at[2] - w.node.position.z).length_squared()
				if int(q.phase) == p and q.get("button", false) and gap < near:
					near = gap
					best = i
			if best >= 0:
				w.site.press_button(best)
		var walk: bool = c.ped[p] == Controller.WALK if c.prog.ped_use[p] else (c.out[p] == Controller.G and w.t > 3.0)
		if (normal and walk and not _rolls_in(w)) or (not normal and w.t > 3.0 and (w.t > 10.0 or not _coming(w))) or w.t > 150.0:
			w.stage = 2
			w.k = w.cross + 1
		w.node.stand(delta)
		return true
	if w.stage == 2 and w.post != null and not w.half and w.post.d.has("isle"):
		var way := signf((w.pts[w.cross + 1] - w.pts[w.cross]).dot(w.post.right))
		if (w.node.position - w.post.at).dot(w.post.right) * way > -0.3:
			w.t += delta
			w.half = _gap(w, true, w.post.site != null and w.post.site.ctl.hy != Hybrid.DARK)
			if not w.half:
				if w.post.beacon and w.post.left <= 0.0:
					crossings.press(w.post, w.node.position)      # there is a button on the island as well
				w.node.stand(delta)
				return true
			w.t = 0.0
	if w.stage == 2 and w.site != null:
		if w.lets < 12.0 and _in_front(w):
			w.lets += delta
			w.node.stand(delta)
			return true
		if w.lets < 12.0:
			w.lets = 0.0
	else:
		w.lets = 0.0
	var to := goal - w.node.position
	to.y = 0.0
	var far := to.length()
	if far < 0.14:
		if w.stage == 0 and w.k == w.cross:
			w.stage = 1
			w.t = 0.0
			w.pressed = -1.0                 # whoever comes back to a button has to press it again
			return true
		w.stage = 0
		w.k += 1
		if w.k >= w.pts.size():
			# Out of sight they are gone. In sight they think again and go back.
			if signals.foci.gap(w.pts[-1], signals.focus) > 75.0:
				return false
			_turn(w)
		return signals.foci.gap(w.node.position, signals.focus) < RANGE * 2.0
	if w.stage == 0 and traffic != null and not traffic.walks.is_empty() and _over(w.node.position, goal) < 4.0 and _over(w.node.position, w.node.position) > 1e6:
		# Barricades have gone up ahead: back to the corner.
		_back(w)
		return true
	var f := to / far
	var v := w.pace * (1.15 if w.stage == 2 else 1.0)
	w.node.position += f * minf(far, v * delta)
	w.node.position.y = lerpf(w.node.position.y, world.ground(w.node.position, goal.y, goal.y + 1.6), minf(1.0, delta * 12.0))
	w.node.basis = w.node.basis.slerp(Basis.looking_at(f, Vector3.UP), minf(1.0, delta * 8.0)).orthonormalized()
	# Somebody else sees those round them, and moves their arms and legs there.
	w.node.visible = w.node.position.distance_squared_to(signals.focus) < 4.0 * RANGE * RANGE
	if w.node.visible:
		w.node.walk(v, delta)
	return true


## They press the button, if there is one, and wait until the cars have stopped or there is a gap; then they go.
func _at_post(w: Walker) -> void:
	var q := w.post
	if q.site != null and q.site.cab.mode == Cabinet.NORMAL:
		# A hybrid beacon: they press its button, and go with its walk once they see that the cars stop. Where none comes for long, they
		# do without it.
		var s := q.site
		if w.t > 0.9 and (w.pressed < 0.0 or w.t - w.pressed > 15.0):
			w.pressed = w.t
			var best := 0
			for i in s.d.peds.size():
				if _pole_of(s, i).distance_squared_to(w.pts[w.cross]) < _pole_of(s, best).distance_squared_to(w.pts[w.cross]):
					best = i
			s.press_button(best)
		if s.may_walk(Hybrid.PEOPLE):
			if s.ctl.ped_t[Hybrid.PEOPLE] > 0.6 and _gap(w, false, true):
				w.stage = 2
				w.k = w.cross + 1
			return
		if w.t < (60.0 if s.ctl.mate == null else 130.0) or s.ctl.hy != Hybrid.DARK:
			return
	var time := q.left > 0.0 and q.left > float(q.d.lasts) - 6.0      # somebody else has just pressed
	if q.beacon and w.t > 0.9 and not time and (w.t - w.pressed > 6.0 if w.pressed >= 0.0 else q.left <= 0.0 and q.quiet > Crossings.REST):
		w.pressed = w.t
		crossings.press(q, w.node.position)
	if w.t > (2.2 if q.beacon else 1.4) and (not q.beacon or w.pressed >= 0.0 or time) and _gap(w):
		if q.beacon and w.pressed >= 0.0 and q.left < float(q.d.lasts) - 6.0:
			crossings.press(q, w.node.position)           # whoever has waited long needs its time from now on
		w.stage = 2
		w.k = w.cross + 1
		w.half = false
		w.t = 0.0
	elif w.t > 100.0:
		# They think of another way.
		w.pts.resize(w.cross + 1)
		w.cross = -1
		w.stage = 0
		w.t = 0.0
		w.pressed = -1.0
		_back(w)


func _pole_of(s: SignalSite, ped: int) -> Vector3:
	var p: Array = s.d.poles[int(s.d.peds[ped].pole)].p
	return Vector3(p[0], p[1], p[2])


## Whether every car has stopped, stops, or is far enough off for them to step into the road. Where there is an island they
## look at one half of the street at a time: `second` is for whoever stands on it. With a `red` for the cars only those count that
## could not stop any more.
func _gap(w: Walker, second := false, red := false) -> bool:
	if traffic == null:
		return true
	var a := Vector2(w.pts[w.cross].x, w.pts[w.cross].z)
	var b := Vector2(w.pts[w.cross + 1].x, w.pts[w.cross + 1].z)
	if w.post.d.has("isle"):
		var m := a + (b - a).normalized() * (Vector2(w.post.at.x, w.post.at.z) - a).dot((b - a).normalized())
		if second:
			a = m
		else:
			b = m
	var on := 4.2 if w.t < 30.0 else 3.2
	for c in traffic.cars:
		if c.pos.distance_squared_to(w.node.position) > 10000.0:
			continue
		var p := Vector2(c.pos.x, c.pos.z)
		var d := Vector2(c.dir.x, c.dir.z)
		# One that rolls up to the line slowly has seen them. One that has stopped there lets them go.
		var reach := c.v * on + (0.0 if c.v < 0.5 else 1.5)
		if c.acc < -0.8 and c.v < 7.0:
			reach = c.v * 1.6
		if red:
			# While the reds take turns one that sets off means to go on: it needs room to see them and stop before the crosswalk.
			var goes: bool = w.post.site != null and w.post.site.ctl.hy == Hybrid.CLEAR and c.acc > -0.8 and c.v > 0.5
			reach = minf(reach, 1.0 + c.v * 1.2 + c.v * c.v / 6.0 if goes else c.v * 0.5 + c.v * c.v / 10.0)
		var q := Geometry2D.get_closest_points_between_segments(a, b, p - d * c.length * 0.5, p + d * (c.length * 0.5 + reach))
		if q[0].distance_squared_to(q[1]) < (3.6 if c.v > 0.5 else 0.9):
			return false
	return true


## Whether somebody who turned late is still on the crosswalk they stand at, or too close to it to stop: the walk signal comes on
## for people all the same, and they let that one by.
func _rolls_in(w: Walker) -> bool:
	if traffic == null:
		return false
	var a := Vector2(w.pts[w.cross].x, w.pts[w.cross].z)
	var b := Vector2(w.pts[w.cross + 1].x, w.pts[w.cross + 1].z)
	for c in traffic.cars:
		if c.pos.distance_squared_to(w.node.position) > 2500.0:
			continue
		var p := Vector2(c.pos.x, c.pos.z)
		var d := Vector2(c.dir.x, c.dir.z) * c.length * 0.5
		var near := 3.6 if c.v > 0.5 else 0.9
		var q := Geometry2D.get_closest_points_between_segments(a, b, p - d, p + d)
		if q[0].distance_squared_to(q[1]) < near:
			return true
		if c.v <= 0.5:
			continue
		# The way they stop in, round the turn if they are in one.
		var last := p + d
		var on := c.v * 0.5 + c.v * c.v / 10.0
		var l := traffic.lane(c.lane if c.link.is_empty() else int(c.link.to))
		while on > 0.0:
			var far := c.s + c.v * 0.5 + c.v * c.v / 10.0 - on + minf(on, 2.0)
			on -= 2.0
			var at: Vector3
			if c.link.is_empty():
				at = Traffic.along(l.pts, l.cum, minf(far, l.length))[0]
			elif far < c.link.length:
				at = Traffic.along(c.link.pts, c.link.cum, far)[0]
			else:
				at = Traffic.along(l.pts, l.cum, far - c.link.length)[0]
			var next := Vector2(at.x, at.z)
			q = Geometry2D.get_closest_points_between_segments(a, b, last, next)
			if q[0].distance_squared_to(q[1]) < near:
				return true
			last = next
	return false


## Whether the next step on the crosswalk is into the side of a car: one that is over it, or cannot stop before it any more.
## They stay just out of its path, and its driver has no reason to stop for them. Whoever is in front of it goes on.
func _in_front(w: Walker) -> bool:
	if traffic == null:
		return false
	var f := w.pts[w.cross + 1] - w.pts[w.cross]
	for c in traffic.cars:
		var d := w.node.position - c.pos
		if d.length_squared() > 225.0 or absf(d.y) > 2.0:
			continue
		var right := c.dir.cross(Vector3.UP)
		var side := d.dot(right)
		if absf(side) < 1.75 or absf(side) > 2.6 or side * f.dot(right) >= 0.0:
			continue
		var on := d.dot(c.dir)
		if on > -c.length * 0.5 - 0.3 and on < c.length * 0.5 + 0.3 + (c.v * 0.5 + c.v * c.v / 10.0 if c.v > 0.5 else 0.0):
			return true
	return false


## Whether a car is about to be on the crosswalk they stand at.
func _coming(w: Walker) -> bool:
	if traffic == null:
		return false
	var a := Vector2(w.pts[w.cross].x, w.pts[w.cross].z)
	var b := Vector2(w.pts[w.cross + 1].x, w.pts[w.cross + 1].z)
	for c in traffic.cars:
		if c.v < 1.5 or c.pos.distance_squared_to(w.node.position) > 3600.0:
			continue
		var p := Vector2(c.pos.x, c.pos.z)
		var q := Geometry2D.get_closest_points_between_segments(a, b, p, p + Vector2(c.dir.x, c.dir.z) * c.v * 3.5)
		if q[0].distance_squared_to(q[1]) < 4.0:
			return true
	return false


## Whether the crosswalk at a STOP sign is empty, and nobody is about to drive over it.
func _free(w: Walker) -> bool:
	if traffic == null:
		return true
	var a := Vector2(w.pts[w.cross].x, w.pts[w.cross].z)
	var b := Vector2(w.pts[w.cross + 1].x, w.pts[w.cross + 1].z)
	for c in traffic.cars:
		if c.pos.distance_squared_to(w.node.position) > 3600.0:
			continue
		# One that stands at its line lets them go. One in the junction may still come this way.
		var on := c.v * 3.5 + (0.0 if c.link.is_empty() and c.v < 0.5 else 4.0)
		if w.t > 25.0:
			on = c.v * 1.5               # after a long wait a smaller gap will do, but never a car that is in the way
		var p := Vector2(c.pos.x, c.pos.z)
		var d := Vector2(c.dir.x, c.dir.z)
		var q := Geometry2D.get_closest_points_between_segments(a, b, p - d * c.length * 0.5, p + d * (c.length * 0.5 + on))
		if q[0].distance_squared_to(q[1]) < 4.0:
			return false
	return true


## Somebody standing about, most of them on the telephone.
func stander(at: Vector3, look: Vector3) -> Node3D:
	var n := Stander.new()
	n.who = Human.make(_rng.randi())
	n.who.phone = _rng.randf() < 0.65
	n.add_child(n.who)
	look.y = 0.0
	n.transform = Transform3D(Basis.looking_at(look.normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)), Vector3.UP), at)
	return n


class Stander:
	extends Node3D
	var who: Human

	func _process(delta: float) -> void:
		who.stand(delta)
