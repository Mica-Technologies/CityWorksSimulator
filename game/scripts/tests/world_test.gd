extends Node3D
## Tests of the streets as they load and of what drives on them, without a window:
##   godot --headless --path game res://scenes/world_test.tscn -- --test [--map=merrimack]
## A square that is changed while it is being made comes out changed, grass is planted once, trains run the whole
## line, a cleared crash is forgotten, and traffic keeps moving at any frame rate without cars in one another. The
## city runs round several players at once, far apart or together, and only as much of it as they need.

## Less is asked of a map made to test the tools with, and it says so. A map to play on is never this small.
var small := false
var fails := 0
var checks := 0
var world := World.new()
var signals := Signals.new()
var traffic := Traffic.new()
var railway := Railway.new()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	var id := GameState.map_id
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			id = a.trim_prefix("--map=")
	add_child(world)
	world.setup(Maps.find(id))
	small = world.half < 3000.0
	if small:
		print("  a small map: fewer junctions are asked for, and a pole beside a STOP sign is looked at")
	world.process_mode = Node.PROCESS_MODE_DISABLED     # moved on by hand, so that things can change in between
	add_child(signals)
	signals.setup(world.net, 10.0 * 3600.0)
	signals.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(traffic)
	traffic.setup(world.net, signals)
	traffic.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(railway)
	railway.setup(world.net, traffic, signals)
	railway.process_mode = Node.PROCESS_MODE_DISABLED
	await _squares()
	await _grass()
	_trains()
	_watered()
	_cleared()
	_own_points()
	_gives_way()
	_by_hand()
	_still_inside()
	_sets_off()
	_own_light()
	_cuts_in()
	_facing_lefts()
	_on_yellow()
	_seen_by_loops()
	_well_back()
	_waits_too()
	_flow()
	_closed_block()
	await _set_down()
	await _level()
	await _off_walk()
	await _sign_posts()
	if small:
		print("  a small map: two and four players far apart are left out, as no four places are far enough from each other")
	else:
		await _others()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## A signal is drawn from further off than its street. What lies in the pavement or stands on it is at its height all the
## same once the street has come: wireless sensors, and the folding stop signs of a dark signal.
func _set_down() -> void:
	var t := Truck.new()
	t.world = world
	GameState.truck = t
	world.process_mode = Node.PROCESS_MODE_INHERIT     # or nothing here is solid
	var list := signals.sites.filter(func(s: SignalSite) -> bool: return s.sees == "puck")
	list.append_array(signals.sites.filter(func(s: SignalSite) -> bool: return s.sees != "puck"))
	var tried := 0
	var early := 0
	var worst := 0.0
	var off: Array = []
	for s: SignalSite in list:
		if tried >= 5 or signals.views.has(s.id) or world.near_square(world.key_at(s.at)) != null:
			continue
		tried += 1
		signals.focus = s.at
		signals.refresh(true)
		var v: SiteView = signals.views[s.id]
		v._stop_boards()
		var was := _heights(v)
		world.focus = s.at
		await _settle()
		for look in 3:
			for i in 3:
				await get_tree().physics_frame
			signals.refresh()
		var now := _heights(v)
		for i in now.size():
			early += int(absf(was[i][1] - was[i][2]) > 0.02 or absf(was[i][1] - now[i][2]) > 0.02)
			worst = maxf(worst, now[i][2] - was[i][1])
			if absf(now[i][1] - now[i][2]) > 0.02:
				off.append("%s, %s by %.2f m" % [s.d.name, now[i][0], now[i][1] - now[i][2]])
	print("  drawn before the street: %d of what is on the pavement at %d signals was not at its height, the lowest %.2f m under it" % [early, tried, worst])
	check(tried > 0 and off.is_empty(), "sensors and stop signs are at the height of the street once it is there: %d are not: %s" % [off.size(), off.slice(0, 8)])
	for id: int in signals.views.keys():
		signals.views[id].queue_free()
		if signals.cabs.has(id):
			signals.cabs[id].queue_free()
	signals.views.clear()
	signals.cabs.clear()
	world.process_mode = Node.PROCESS_MODE_DISABLED
	GameState.truck = null
	t.free()


## Cars and riders go through a junction on the pavement: neither over it nor under it, on a slope too. The steepest
## junctions of the map are looked at, and the steepest that riders have a lane or a path of their own to.
func _level() -> void:
	world.process_mode = Node.PROCESS_MODE_INHERIT
	var steep: Array = []
	for i in world.net.nodes.size():
		var n: Dictionary = world.net.nodes[i]
		if n.ctl in ["gate", "bulb"] or n.legs.size() < 3:
			continue
		var lo := 1e9
		var hi := -1e9
		for l: Dictionary in n.legs:
			var e: Dictionary = world.net.edges[int(l.e)]
			var up: float = (world.net.nodes[int(e.b if int(l.end) == 0 else e.a)].p[1] - n.p[1]) / float(e.len)
			lo = minf(lo, up)
			hi = maxf(hi, up)
		var bikes: bool = n.legs.any(func(l: Dictionary) -> bool: return world.net.edges[int(l.e)].get("bike") != null)
		if hi > lo:
			steep.append([hi - lo, i, bikes])
	steep.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var list: Array = steep.slice(0, 4)
	list.append_array(steep.filter(func(q: Array) -> bool: return q[2] and not list.has(q)).slice(0, 4))
	var off := {"cars": [0, 0, 0.0, ""], "riders": [0, 0, 0.0, ""]}
	var look := func(kind: String, pts: PackedVector3Array, node: int) -> void:
		var o: Array = off[kind]
		for i in pts.size() - 1:
			for k in 3:
				var p := pts[i].lerp(pts[i + 1], k / 3.0)
				var d := p.y - world.ground(p, -99.0, p.y + 2.5)
				o[0] += 1
				o[1] += int(absf(d) > 0.06)
				if absf(d) > absf(o[2]):
					o[2] = d
					o[3] = "%s near %s" % [" at ".join(world.net.nodes[node].legs.map(func(l: Dictionary) -> String: return world.net.edges[int(l.e)].name)), p.round()]
	for q: Array in list:
		var n: Dictionary = world.net.nodes[q[1]]
		world.focus = Vector3(n.p[0], n.p[1], n.p[2])
		await _settle()
		await get_tree().physics_frame
		await get_tree().physics_frame
		for id: int in traffic._into[q[1]]:
			for w: Dictionary in traffic.lane(id).next:
				look.call("cars", w.pts, q[1])
		for l: Dictionary in n.legs:
			var t := traffic.riders.track(int(l.e) * 2 + 1 - int(l.end))
			if t == null:
				continue
			for w: Dictionary in traffic.riders._ways(t):
				look.call("riders", w.pts, q[1])
	for kind: String in off:
		var o: Array = off[kind]
		print("  %s through %d junctions, %d places: %d off the pavement, the worst %.2f m, %s" % [kind, list.size(), o[0], o[1], o[2], o[3]])
		check(o[0] > 100 and o[1] == 0, "%s keep to the pavement in a junction: %d of %d places are off it by more than 6 cm" % [kind, o[1], o[0]])
	world.process_mode = Node.PROCESS_MODE_DISABLED


## A truck whose rear wheels are off the back of a corner's sidewalk drives out by itself. Behind a walk the lawn once lay
## half a meter lower: the wheels went in, and the edge of the walk was a wall before the truck.
func _off_walk() -> void:
	world.process_mode = Node.PROCESS_MODE_INHERIT
	var t := Truck.new()
	t.world = world
	add_child(t)
	t.set_physics_process(false)
	GameState.truck = t
	var box := BoxShape3D.new()
	box.size = Vector3(2.3, 1.2, 14.0)
	var tried := 0
	var held: Array = []
	var nodes: Array = range(world.net.nodes.size()).filter(func(i: int) -> bool: return world.net.nodes[i].ctl == "stop" and world.net.nodes[i].legs.size() > 2)
	# In a map with a yard for the line crew, the corners nearest to it: that is where they drove off the walk.
	var yard: Array = (world.net.get("premises", []) as Array).filter(func(p: Dictionary) -> bool: return p.id == "power")
	if not yard.is_empty():
		var o := Vector2(yard[0].origin[0], yard[0].origin[2])
		nodes.sort_custom(func(a: int, b: int) -> bool: return Vector2(world.net.nodes[a].p[0], world.net.nodes[a].p[2]).distance_squared_to(o) < Vector2(world.net.nodes[b].p[0], world.net.nodes[b].p[2]).distance_squared_to(o))
	for i: int in nodes.slice(0, 14):
		var n: Dictionary = world.net.nodes[i]
		var mid := Vector3(n.p[0], n.p[1], n.p[2])
		world.focus = mid
		await _settle()
		await get_tree().physics_frame
		await get_tree().physics_frame
		for k in n.legs.size():
			var a := Vector2(n.legs[k].d[0], n.legs[k].d[1])
			for l: Dictionary in n.legs:
				var b := Vector2(l.d[0], l.d[1])
				if absf(a.dot(b)) > 0.5 or a.cross(b) < 0.0:
					continue
				# Out from the middle through the corner, to where the pavement ends.
				var way := (a + b).normalized()
				var out := Vector3(way.x, 0, way.y)
				var kerb := 0.0
				var last := world.ground(mid, mid.y, mid.y + 2.0)
				for q in range(4, 120):
					var y := world.ground(mid + out * q * 0.2, mid.y, mid.y + 2.5)
					if y - last > 0.09:
						kerb = q * 0.2
						last = y
						break
					last = y
				if kerb == 0.0:
					continue
				var from := mid + out * (kerb + 2.2)
				from.y = last
				var look := PhysicsShapeQueryParameters3D.new()
				look.shape = box
				look.transform = Transform3D(Basis.looking_at(-out, Vector3.UP), Vector3(from.x, last + 1.5, from.z))
				look.collision_mask = 3
				look.exclude = [t.get_rid()]
				if not get_world_3d().direct_space_state.intersect_shape(look, 1).is_empty():
					continue                 # a pole or a tree is in the way
				tried += 1
				t.put(from, -out)
				var low := last - world.ground(from + out * 2.2, mid.y, last + 1.5)
				await get_tree().physics_frame       # a step takes the time of one of the engine's
				for step in 240:
					t.speed = maxf(t.speed, 0.02)
					t.drive(1.0 / 60.0, 1.0, 0.0, false)
					if t.global_position.distance_to(from) > 7.0:
						break
				var went := Vector2(t.global_position.x - from.x, t.global_position.z - from.z).length()
				if went < 4.0:
					held.append("%s: %.1f m, the lawn is %.2f m down" % [" at ".join(n.legs.map(func(q: Dictionary) -> String: return world.net.edges[int(q.e)].name)), went, low])
	print("  off the back of a corner's sidewalk: %d of %d trucks are held there" % [held.size(), tried])
	check(tried > (3 if small else 10) and held.is_empty(), "a truck with its rear wheels off a corner's sidewalk drives out: %d of %d do not: %s" % [held.size(), tried, held.slice(0, 5)])
	GameState.truck = null
	t.free()
	world.process_mode = Node.PROCESS_MODE_DISABLED


## Every sign shows its face: the post is behind the plate or beside it, not across it. And the post is solid. A truck
## stops there and stays on its wheels, somebody on foot does not walk through, and once it is knocked down both do.
func _sign_posts() -> void:
	world.process_mode = Node.PROCESS_MODE_INHERIT
	var seen := {}
	var across := {}
	var shapes := 0
	var posts := 0
	var stop: Array = []
	var spots: Array[Vector3] = []
	for s: SignalSite in signals.sites.slice(0, 3):
		spots.append(Vector3(s.d.p[0], s.d.p[1], s.d.p[2]))
	var buses: String = world.info.dir.path_join("transit.json")
	if FileAccess.file_exists(buses):
		for q: Dictionary in (JSON.parse_string(FileAccess.get_file_as_string(buses)).stops as Array).slice(0, 2):
			if q.has("sign"):
				spots.append(Vector3(q.sign[0], q.sign[1], q.sign[2]))
	for n: Dictionary in world.net.nodes:
		if n.ctl == "stop" and n.legs.size() > 2:
			spots.append(Vector3(n.p[0], n.p[1], n.p[2]))
			break
	var kept := {}
	for spot in spots:
		world.focus = spot
		await _settle()
		for k: Vector2i in world._near:
			if kept.has(k) or not world._near[k] is Node3D:
				continue
			kept[k] = true
			var root: Node3D = world._near[k]
			for b in root.get_children():
				if b is StaticBody3D and b.has_meta("posts"):
					shapes += (b as StaticBody3D).get_shape_owners().size()
			var inst := world._file(k).instances()
			for name_: String in World.UPRIGHT:
				var data: PackedFloat32Array = inst.get(name_, PackedFloat32Array())
				posts += data.size() / 16
				if name_ == "park_post":
					continue
				var pole: AABB = _post_of(world._prefabs[name_])
				for o in range(0, data.size(), 16):
					var stands := World._placed(data, o)
					if name_ == "sign_stop":
						stop.append(stands)
					for c in root.get_children():
						if not c.has_meta("lettering") or absf(c.position.y - stands.origin.y) > 5.0 or not World._over(c.position, stands.origin):
							continue
						for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
							# The post of a bus stop comes with its flag, and is no plate.
							if m.has_meta("post"):
								continue
							# As the sign is seen from its front, the post from in front of it to right behind its face.
							var to: Transform3D = c.global_transform.affine_inverse() * stands
							var post: AABB = to * pole
							var plate: AABB = (c.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
							if plate.size.y < 0.05 or plate.size.x < 0.05:
								continue
							var what := "%s, a plate of %.2f by %.2f m" % [name_, plate.size.x, plate.size.y]
							seen[what] = seen.get(what, 0) + 1
							if post.grow(-0.003).intersects(plate) or post.end.z > plate.end.z + 0.003 and post.position.x < plate.end.x - 0.003 and post.end.x > plate.position.x + 0.003 and post.position.y < plate.end.y - 0.003 and post.end.y > plate.position.y + 0.003:
								across[what] = across.get(what, 0) + 1
	print("  signs: %d plates of %d kinds looked at, a post across %d; %d posts, %d of them solid" % [seen.values().reduce(func(a: int, b: int) -> int: return a + b, 0), seen.size(), across.values().reduce(func(a: int, b: int) -> int: return a + b, 0), posts, shapes])
	check(not seen.is_empty() and across.is_empty(), "no post stands before the face of its sign: %s" % across)
	check(posts > 0 and shapes == posts, "every post is solid: %d of %d" % [shapes, posts])
	if stop.is_empty():
		return
	# Into a STOP sign, from the front of it, by truck and on foot.
	var t := Truck.new()
	t.world = world
	add_child(t)
	t.set_physics_process(false)
	var it: Transform3D = stop[-1]
	for one: Transform3D in stop.slice(-40):
		# One with nothing else before it.
		it = one
		world.focus = it.origin
		await _settle()
		await get_tree().physics_frame
		await get_tree().physics_frame
		var look := PhysicsShapeQueryParameters3D.new()
		var room := BoxShape3D.new()
		room.size = Vector3(2.5, 1.2, 11.0)
		look.shape = room
		look.collision_mask = 3
		look.exclude = [t.get_rid()]
		look.transform = Transform3D(Basis.looking_at(it.basis.z, Vector3.UP), it.origin - it.basis.z.normalized() * 5.8 + Vector3(0, 1.5, 0))
		if get_world_3d().direct_space_state.intersect_shape(look, 1).is_empty():
			break
	for down: bool in [false, true]:
		if world.grid and down:
			world.set_shown("sign_stop", it.origin, false)
			await get_tree().physics_frame
			await get_tree().physics_frame
		var heading := it.basis.z.normalized()
		var from := it.origin - heading * 6.0
		from.y = world.ground(from, it.origin.y, it.origin.y + 2.0)
		t.put(from, heading)
		t.speed = 4.0
		var highest := -9.0
		for step in 90:
			t.drive(1.0 / 60.0, 0.6, 0.0, false)
			highest = maxf(highest, t.global_position.y - world.ground(t.global_position, it.origin.y, it.origin.y + 2.0))
		var past := (t.global_position - it.origin).dot(heading)
		var level := t.global_basis.y.dot(Vector3.UP)
		if not down:
			check(past < -3.0 and past > -4.6 and level > 0.95 and highest < 0.4, "a truck stops at the post of a sign and is not thrown: %.1f m from it, %.2f m up, %.2f upright" % [past, highest, level])
		elif world.grid:
			check(past > -2.5, "and drives over where it stood when it is down: %.1f m" % past)
		t.global_position = it.origin + Vector3(0, 500, 0)
		await get_tree().physics_frame
		var q := PhysicsShapeQueryParameters3D.new()
		var body := CapsuleShape3D.new()
		body.radius = 0.26
		body.height = 1.4
		q.shape = body
		q.collision_mask = 3
		q.transform.origin = it.origin + Vector3(0, 1.1, 0)
		if world.grid or not down:
			check(get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() == down, "somebody on foot %s" % ("walks over where it stood" if down else "does not walk through the post"))
	world.set_standing(it.origin, true)
	if world.grid:
		world.set_shown("sign_stop", it.origin, true)
	t.free()
	world.process_mode = Node.PROCESS_MODE_DISABLED


## The upright part of a sign's own mesh, by its corners: a STOP sign has its face in there too.
func _post_of(mesh: Mesh) -> AABB:
	var out := AABB()
	var first := true
	for s in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
			if absf(absf(v.x) - 0.03) < 0.001 and v.z > -0.021 and v.z < 0.031:
				out = AABB(v, Vector3.ZERO) if first else out.expand(v)
				first = false
	return out


## What is on the pavement of a signal: its name, the height it is at, and the height of what is under it.
func _heights(v: SiteView) -> Array:
	var out: Array = []
	for i: int in v.puck_at:
		var det: Dictionary = v.site.ctl.detectors[i]
		out.append(["sensor %d" % (i + 1), v.uses["puck:%d" % i].position.y, v.det_point(det, 0.0, 0.5 if det.mode == "pulse" else 0.55).y])
	for i in v._boards.size():
		var n: Node3D = v._boards[i][0].get_parent()
		out.append(["stop sign %d" % (i + 1), n.position.y, world.ground(n.position, v.site.at.y, v.site.at.y + 3.0)])
	return out


## Lets the threads finish, without taking anything over from them.
func _threads() -> void:
	while not world._tasks.is_empty() and world._done.size() < world._tasks.size():
		await get_tree().process_frame


func _settle() -> void:
	for i in 4000:
		world._process(1.0 / 60.0)
		if world.settled() and world.idle() and world._rising.is_empty():
			return
		await get_tree().process_frame


# ---------------------------------------------------------------- squares

## Lines and lamps that change while their square is on a thread. Whether a pole itself is drawn cannot be asked
## without a graphics card.
func _squares() -> void:
	var g := world.grid
	if g == null:
		return
	# A pole with a span and a lamp near it, well inside the map.
	var pole := -1
	for i in g.n_poles:
		var p := g.pole_at(i)
		if int(g.poles[i * PowerGrid.POLE + 9]) >= 0 and absf(p.x) < 2000.0 and absf(p.z) < 2000.0 and g._lights_in.has(g.key(p)):
			# A small map has squares without a sign in them: one by a STOP sign will do.
			if small and not world.net.nodes.any(func(n: Dictionary) -> bool: return n.ctl == "stop" and g.key(p) == g.key(Vector3(n.p[0], 0, n.p[2])) and p.distance_to(Vector3(n.p[0], p.y, n.p[2])) < 30.0):
				continue
			pole = i
			break
	var at := g.pole_at(pole)
	var k := g.key(at)
	var lamp: int = g._lights_in[k][0]
	var name_: String = g.pole_parts(pole)[0]
	var span := "%d-%d" % [pole, int(g.poles[pole * PowerGrid.POLE + 9])]
	var others := world.get_child_count()
	world.focus = at
	world.refresh()
	check(world._near.get(k) is bool, "the square is being made")
	await _threads()
	world.set_shown(name_, at, false)
	g.set_cut(span, "all")
	world.relight(k, true)
	g.set_fault(lamp, PowerGrid.GONE)
	GameState.night = 1.0
	await _settle()
	var root: Node3D = world._near[k]
	check(_lamps_at(root, g.light_at(lamp)) == 0, "a lamp taken down while its square was loading is gone")
	var less: int = root.get_node("Lines").mesh.surface_get_array_len(0)
	check(root.get_node("Lights").get_child(0).visible, "night fell while it was loading, and the lamps are lit")
	world.set_shown(name_, at, true)
	g.set_cut(span, "")
	world.relight(k, true)
	g.set_fault(lamp, PowerGrid.OK)
	check(root.get_node("Lines").mesh.surface_get_array_len(0) > less, "the wires are put back")
	check(_lamps_at(root, g.light_at(lamp)) == 1, "and its lamp")
	# What hangs over a sign that is knocked down goes with it, and stays away when the square is made again.
	var words := root.get_children().filter(func(c: Node) -> bool: return c.has_meta("lettering"))
	check(not words.is_empty(), "there is lettering in the square")
	var spot: Vector3 = words[0].position if not words.is_empty() else at
	var seen := func() -> int: return (world._near[k] as Node3D).get_children().filter(func(c: Node) -> bool: return c.has_meta("lettering") and world._over(c.position, spot) and c.visible).size()
	var had: int = seen.call()
	world.set_lettering(spot, false)
	check(had > 0 and seen.call() == 0, "the names go with the sign")
	# Gone and come back to: nothing is left behind.
	world.focus = at + Vector3(1600, 0, 0)
	world.refresh()
	await _settle()
	world.focus = at
	world.refresh()
	check(world._near.get(k) is bool, "the square is made again")
	await _threads()
	g.set_out("test", [], [g.light_tx(lamp)])
	await _settle()
	check(_lamps_at(world._near[k], g.light_at(lamp)) == 0, "the power failed while it was loading, and its lamp is dark")
	g.set_out("test")
	check(_lamps_at(world._near[k], g.light_at(lamp)) == 1, "and is lit when the power is back")
	check(seen.call() == 0, "the names are still down")
	world.set_lettering(spot, true)
	check(had > 0 and seen.call() == had, "and come back with the new sign")
	await get_tree().process_frame
	var known := (world._near.values() + world._far.values()).filter(func(n: Variant) -> bool: return n is Node).size()
	# Further out some may be in the tree already while what is solid in them is still being put in.
	known += world._rising.size()
	check(world.get_child_count() == others + known, "squares left behind are let go: %d known, %d there" % [known, world.get_child_count() - others])
	GameState.night = 0.0


func _lamps_at(root: Node3D, at: Vector3) -> int:
	return root.get_node("Lights").get_child(0).get_children().filter(func(l: Node3D) -> bool: return l.position.distance_to(at) < 1.5).size()


# ---------------------------------------------------------------- grass

## The setting is changed while tiles are being planted.
func _grass() -> void:
	var was: int = GameState.g_grass
	var grass := world.grass
	grass.process_mode = Node.PROCESS_MODE_DISABLED
	# Out where there are lawns.
	var some: Dictionary = {}
	for s: Vector2i in grass._lawns:
		if grass._lawns[s].size() > some.size():
			some = grass._lawns[s]
	var tile: Vector2i = some.keys()[some.size() / 2]
	grass.focus = Vector3(tile.x * Grass.TILE, 0, tile.y * Grass.TILE)
	for round_ in 3:
		for level: int in [1, 3, 2]:
			GameState.g_grass = level
			grass._t = 0.0
			grass._process(0.01)
	for i in 2000:
		grass._process(0.2)
		if grass.settled():
			break
		await get_tree().process_frame
	await get_tree().process_frame
	var there := grass.get_children().filter(func(n: Node) -> bool: return not n.is_queued_for_deletion()).size()
	var known := grass._tiles.values().filter(func(n: Variant) -> bool: return n is Node).size()
	check(known > 0 and there == known, "every tile of grass is planted once: %d tiles, %d meshes" % [known, there])
	GameState.g_grass = was


# ---------------------------------------------------------------- trains

func _trains() -> void:
	if railway.crossings.is_empty():
		return
	for way: int in [1, -1]:
		# From so far that it starts before the line does.
		var x: Dictionary = railway.crossings[0 if way > 0 else -1]
		traffic.focus = x.at
		var from: float = (x.s if way > 0 else railway.cum[-1] - x.s) / 15.6 + 10.0
		railway.send(railway.crossings.find(x), "freight", from, way, 77)
		railway._run(0.1)
		check(railway.trains.size() == 1, "a train that is yet to come on to the line is not lost")
		var early: Node3D = railway.trains[0].cars[-1][0]
		check(not early.visible and early.position.y < -100.0, "its last car waits out of sight")
		var closed := false
		var t := 0.0
		while not railway.trains.is_empty() and t < 900.0:
			railway._run(0.1)
			t += 0.1
			if absf(t - from) < 0.2:
				closed = x.up == 0.0
		check(closed, "the gates are down when it comes")
		check(t < 900.0, "it leaves in the end")
		for i in 100:
			railway._run(0.1)
		check(x.up == 1.0 and not x.closed and x.idle, "and the gates are up after it")


func _watered() -> void:
	var w := WaterNet.new()
	w.setup(world.net)
	var dry := range(w.pipes.size()).filter(func(p: int) -> bool: return not w.fed(p))
	print("  water: %d of %d mains have no way to the tower" % [dry.size(), w.pipes.size()])
	check(dry.size() <= w.pipes.size() / 100, "the water gets to every part of the city: %s" % [dry.slice(0, 8).map(func(p: int) -> String: return w.street(p))])


# ---------------------------------------------------------------- crashes

func _cleared() -> void:
	var c := Crashes.new()
	c.traffic = traffic
	c.signals = signals
	c.by_chance = false
	var l := _long_lane()
	var car := traffic.beacon_car(l.id, l.pts[-1], 10.0)
	check(car in traffic.beacons, "a police car on its way has everybody make room")
	var e := {"site": signals.sites[0], "police": car, "wrecks": [], "people": [], "bits": [], "closed": [], "flashed": false}
	c.events.append(e)
	c._close(e)
	check(car not in traffic.beacons and not car.beacon, "and nobody once the crash is cleared")
	traffic.clear()
	c.free()


func _long_lane() -> Traffic.Lane:
	for i in world.net.lanes.size():
		if traffic.lane(i).length > 150.0 and not traffic.lane(i).next.is_empty():
			return traffic.lane(i)
	return null


## Whoever asks how a lane runs may do with the points what it likes: nobody else drives by those.
func _own_points() -> void:
	var l := _long_lane()
	var n := l.pts.size()
	var pts := Streets.lane(world.net, l.id)
	pts.remove_at(0)
	var way := Streets.way(world.net, l.id, 0)
	var ways := way.size()
	way.remove_at(0)
	check(l.pts.size() == n and Streets.lane(world.net, l.id).size() == n and Streets.way(world.net, l.id, 0).size() == ways, "a point taken out of a lane by one is still there for everybody else")


# ---------------------------------------------------------------- traffic

## Drivers with a stop sign see what a player drives along the street they come to.
func _gives_way() -> void:
	var tried := 0
	var seen := 0
	var early := 0
	var gone := 0
	for i in world.net.lanes.size():
		if tried >= 30:
			break
		var l := traffic.lane(i)
		if not l.stops or l.site != null or l.next.is_empty():
			continue
		for id: int in traffic._into[l.to]:
			var o := traffic.lane(id)
			var w: Dictionary = l.next[0]
			if o.edge == l.edge or o.stops or o.site != null or o.length < 90.0:
				continue
			var through: Array = o.next.filter(func(x: Dictionary) -> bool: return x.mv == "T")
			if through.is_empty() or not traffic._cross(w, through[0]):
				continue
			var c := Traffic.Car.new()
			c.pos = l.pts[-1]
			c.dir = (l.pts[-1] - l.pts[-2]).normalized()
			var h := (o.pts[-1] - o.pts[-2]).normalized()
			tried += 1
			for q: Array in [[-25.0, h], [-85.0, h], [45.0, h]]:
				traffic.driven.assign([o.pts[-1] + h * float(q[0]), h * 12.0, h * 6.0])
				var waits := traffic._player_comes(c, l, w)
				if q[0] == -25.0:
					seen += int(waits)
				elif q[0] == -85.0:
					early += int(waits)
				else:
					gone += int(waits)
			break
	traffic.driven.clear()
	check(tried > 10 and seen == tried, "drivers at a stop sign wait for a player who comes: %d of %d" % [seen, tried])
	check(early == 0 and gone == 0, "but not for one far off or already past: %d, %d" % [early, gone])


## A player who is late out of a junction is let out of it, by those with a green arrow too. One who waits at the line,
## or is well past, holds nobody up.
func _still_inside() -> void:
	var tried := 0
	var held := 0
	var early := 0
	for s: SignalSite in signals.sites.slice(0, 40):
		for a: Dictionary in s.approaches:
			for x: Dictionary in a.lanes:
				var l := traffic.lane(int(x.id))
				for w: Dictionary in l.next:
					if w.mv != "L":
						continue
					# Straight at it, from the leg across.
					var h := (l.pts[-1] - l.pts[-2]).normalized()
					var mid: Vector3 = w.pts[w.pts.size() / 2]
					var c := Traffic.Car.new()
					c.pos = l.pts[-1] - h * 3.0
					c.dir = h
					tried += 1
					traffic.driven.assign([mid + h * 3.0, -h * 6.0, -h * 6.0])
					held += int(traffic._blocked(c, w, true))
					traffic.driven.assign([mid + h * 45.0, -h * 6.0, -h * 6.0])
					early += int(traffic._blocked(c, w, true))
	traffic.driven.clear()
	check(tried > (mini(50, signals.sites.size() * 3) if small else 50) and held > tried * 0.95 and early == 0, "a player still in a junction is let out: %d of %d, and %d held up too early" % [held, tried, early])


## A player at the line with a green light goes before a left turn from across, but only for a moment when they do not go.
func _sets_off() -> void:
	var tried := 0
	var held := 0
	var ever := 0
	var red := 0
	for s: SignalSite in signals.sites.slice(0, 40):
		var o := Officer.at(traffic, s)
		o.start()
		for a: Dictionary in s.approaches:
			for x: Dictionary in a.lanes:
				var l := traffic.lane(int(x.id))
				var w := {}
				for y: Dictionary in l.next:
					if y.mv == "L":
						w = y
				var h := (l.pts[-1] - l.pts[-2]).normalized()
				var across: Traffic.Lane = null
				for id: int in traffic._into[l.to]:
					var q := traffic.lane(id)
					if not w.is_empty() and q.edge != l.edge and not q.is_left and (q.pts[-1] - q.pts[-2]).normalized().dot(h) < -0.8 and q.next.any(func(y: Dictionary) -> bool: return y.mv == "T" and traffic._cross(w, y)):
						across = q
				if across == null:
					continue
				var c := Traffic.Car.new()
				c.pos = l.pts[-1] - h * 3.0
				c.dir = h
				var g := (across.pts[-1] - across.pts[-2]).normalized()
				traffic.wheels.assign([across.pts[-1] - g * 7.5, g * 6.0])
				tried += 1
				for i in o.says.size():
					o.says[i] = Officer.STOP
				red += int(traffic._player_sets_off(l, w))
				for i in o.says.size():
					o.says[i] = Officer.GO
				held += int(traffic._yield(c, l, w, 2.0) and c.polite > 0.0)
				for i in 330:
					traffic._yield(c, l, w, 2.0)
				var was := c.polite
				traffic._yield(c, l, w, 2.0)
				ever += int(c.polite != was)
		o.stop()
	traffic.wheels.clear()
	check(tried > 20 and held == tried and red == 0, "a left turn lets a player at a green light go first: %d of %d, and %d at a red one" % [held, tried, red])
	check(ever == 0, "but not for ever: %d" % ever)


## The left signal is on to pull out from a stop too: it does not make the arrow the light of a lane that goes straight on.
func _own_light() -> void:
	var bus := CityBus.make("forty", 1)
	bus.set_physics_process(false)
	add_child(bus)
	var w := BusWatch.new()
	w.bus = bus
	w.traffic = traffic
	var tried := 0
	var wrong := 0
	for s: SignalSite in signals.sites:
		for a: Dictionary in s.approaches:
			if int(a.leftPhase) == 0:
				continue
			for x: Dictionary in a.lanes:
				w.lane = traffic.lane(int(x.id))
				if w.lane.is_left or w.lane.next.any(func(y: Dictionary) -> bool: return y.mv == "L"):
					continue
				tried += 1
				bus.sys.turn = -1
				var with := w.light()
				wrong += int(with != s.aspect(a, false) or with == "GA")
	bus.free()
	check(tried > (mini(100, signals.sites.size() * 4) if small else 100) and wrong == 0, "a bus that goes straight on goes by its own light: %d wrong of %d" % [wrong, tried])


## Nobody moves over right in front of a bus: it reaches further ahead of its middle than a van does.
func _cuts_in() -> void:
	var tried := 0
	var bus := 0
	var van := 0
	for i in world.net.lanes.size():
		if tried >= 20:
			break
		var l := traffic.lane(i)
		if l.right < 0 or l.length < 120.0 or not l.cars.is_empty() or not traffic.lane(l.right).cars.is_empty():
			continue
		var o := traffic.lane(l.right)
		var k := [0, 0]
		for n in 2:
			var c := Traffic.Car.new()
			c.lane = l.id
			c.s = 60.0
			var q: Array = traffic.along(l.pts, l.cum, 60.0)
			c.dir = q[1]
			c.pos = q[0] - c.dir * c.length * 0.5
			traffic._hold(c, q[0])
			l.cars.append(c)
			var beside: Array = traffic.along(o.pts, o.cum, clampf(60.0 * o.length / l.length, 0.0, o.length))
			var at: Vector3 = beside[0] - beside[1] * 10.5
			traffic.obstacles = [[at, 1.8, false]]
			traffic.wheels.assign([at, (beside[1] as Vector3) * (6.1 if n == 0 else 3.6)])
			k[n] = int(traffic._change(c, l, l.right))
			l.cars.erase(c)
			o.cars.erase(c)
		tried += 1
		bus += k[0]
		van += k[1]
	traffic.obstacles = []
	traffic.wheels.clear()
	check(tried > 10 and bus == 0 and van > 0, "nobody cuts in right in front of a bus: %d of %d, and %d for a van" % [bus, tried, van])


## A signal knows that a player waits there: every lane's detector at the line sees what they sit in, and only that lane's.
func _seen_by_loops() -> void:
	var tried := 0
	var seen := 0
	var beside := 0
	for s: SignalSite in signals.sites.slice(0, 40):
		for q in s.ctl.detectors:
			var l := traffic.lane(q.lane)
			if float(q.at) < -12.0 or l.pts.size() < 2 or not l.cars.is_empty():
				continue
			var h := (l.pts[-1] - l.pts[-2]).normalized()
			tried += 1
			traffic.wheels.assign([l.pts[-1] - h * 4.5, h * 3.6])
			seen += int(traffic._player_over(s, l, l.length + q.at, q.len))
			traffic.wheels[0] += h.cross(Vector3.UP) * 3.3
			beside += int(traffic._player_over(s, l, l.length + q.at, q.len))
	traffic.wheels.clear()
	check(tried > 50 and seen == tried and beside == 0, "detectors see a player who waits: %d of %d, and %d from the next lane" % [seen, tried, beside])


## Somebody who stops well short of the line, with nobody else in the street, gets a green within one cycle at any signal.
func _well_back() -> void:
	var tried := 0
	var late := PackedStringArray()
	var slowest := 0.0
	var since := Time.get_ticks_msec()
	for s: SignalSite in signals.sites:
		# No train either: one that an earlier test has left on a crossing keeps its street closed.
		var train: bool = not s.rail.is_empty() and s.rail.call
		if train:
			s.rail.call = false
		s.ctl.power_up()
		for q in s.ctl.detectors:
			q.seen = false
		for i in 600:
			s.tick()
		var most := 0.0
		for p in range(1, 9):
			if s.ctl.prog.in_use[p]:
				most += float(s.ctl.prog.max1[p]) + float(s.ctl.prog.yellow[p]) + float(s.ctl.prog.red[p])
		most = maxf(most, s.ctl.cycle)
		for a: Dictionary in s.approaches:
			for x: Dictionary in a.lanes:
				var l := traffic.lane(int(x.id))
				if l.length < 25.0 or l.ap == null or l.ap.is_empty():
					continue
				# And a bus that has stopped with its nose past the line, at some of them: that takes a while.
				for back: float in [12.0, -2.0, -5.0] if s.d.name == "Union Street at Lowell Street" or s.id % 10 == 0 else [12.0]:
					var half := 3.6 if back > 0.0 else 6.1
					var at: Array = traffic.along(l.pts, l.cum, l.length - back - half)
					traffic.wheels.assign([at[0], (at[1] as Vector3) * half])
					tried += 1
					var secs := 0.0
					while secs < most + 1.0 and s.aspect(l.ap, l.is_left) not in ["G", "GA", "FY"]:
						traffic._sense(s)
						s.tick()
						secs += 0.1
					slowest = maxf(slowest, secs)
					if secs > most:
						late.append("%s, %s %s, %.0f m" % [s.d.name, a.bound, x.mv, back])
					# It drives off, and the signal goes back to rest.
					traffic.wheels.clear()
					for i in 300:
						traffic._sense(s)
						s.tick()
		if train:
			s.rail.call = true
	print("  12 m back from the line, and past it: %d lanes, the longest wait %.0f s; %d ms" % [tried, slowest, Time.get_ticks_msec() - since])
	check(tried > (signals.sites.size() * 8 if small else 200) and late.is_empty(), "whoever waits 12 m back from the line, or just past it, gets a green within a cycle: %d of %d do not: %s" % [late.size(), tried, late.slice(0, 12)])


## Others go round a player who has parked in the street, but not round one who waits there as they do themselves.
func _waits_too() -> void:
	var bad := PackedStringArray()
	var tried := 0
	for s: SignalSite in signals.sites.slice(0, 60):
		var l: Traffic.Lane = null
		for a: Dictionary in s.approaches:
			for x: Dictionary in a.lanes:
				if l == null and traffic.lane(int(x.id)).length > 90.0 and traffic.lane(int(x.id)).cars.is_empty():
					l = traffic.lane(int(x.id))
		if l == null:
			continue
		tried += 1
		traffic.focus = s.at
		traffic._find_near()
		var way := (l.pts[-1] - l.pts[-2]).normalized()
		for q: Array in [["at the line", l.length - 7.0, 0.0, 5.0, true], ["out in the junction", l.length, 8.0, 5.0, true], ["behind a queue that has gone", l.length - 70.0, 0.0, 3.0, true], ["parked", l.length - 70.0, 0.0, 10.0, false]]:
			var at: Array = traffic.along(l.pts, l.cum, q[1])
			# It stood in a yard before it drove here, and that is forgotten.
			traffic.in_line(0, Vector3(0, -900, 0), Vector3(0, 0, 6.1), 0.0, 0.1)
			var waits := false
			for i in int(q[3] * 10.0):
				waits = traffic.in_line(0, at[0] + way * q[2], (at[1] as Vector3) * 6.1, 0.0, 0.1)
			if waits != q[4]:
				bad.append("%s, %s" % [s.d.name, q[0]])
		for a: Dictionary in s.approaches:
			for x: Dictionary in a.lanes:
				var o := traffic.lane(int(x.id))
				if o.length > 25.0:
					var here: Array = traffic.along(o.pts, o.cum, o.length - 7.0)
					if traffic._where(here[0], (here[1] as Vector3) * 6.1)[0] != o:
						bad.append("%s, %s %s is not known" % [s.d.name, a.bound, x.mv])
	traffic.moved(0)
	check(tried > (signals.sites.size() / 2 if small else 20) and bad.is_empty(), "others wait behind a player who waits, and go round one who has parked: %d of %d signals: %s" % [bad.size(), tried, bad.slice(0, 6)])


## A whole block is closed past a busy signal: drivers turn off, and nobody stands there for ever.
func _closed_block() -> void:
	var l: Traffic.Lane = null
	# A main street, or on a small map without a long block of one a street with three lanes each way or more.
	var mains := true
	var fed := {}
	for from: Dictionary in world.net.lanes:
		for w: Dictionary in from.get("next", []):
			for id in w.to:
				fed[int(id)] = true
	for main: bool in ([true, false] if small else [true]):
		for s: SignalSite in signals.sites:
			for a: Dictionary in s.approaches:
				var ids: Array = a.lanes.map(func(x: Dictionary) -> int: return int(x.id))
				var only := ids.filter(func(i: int) -> bool: return traffic.lane(i).next.size() == 1 and traffic.lane(i).next[0].mv == "T")
				if l == null and not only.is_empty() and ids.size() > 2 and (not small or (s.approaches.size() > 2 and fed.has(only[0]))) and traffic.lane(only[0]).length > 100.0 and (world.net.edges[traffic.lane(only[0]).edge].cls == "main" if main else int(world.net.edges[traffic.lane(only[0]).edge].n) > 2):
					l = traffic.lane(only[0])
					mains = main
	var to := traffic.lane(l.next[0].to)
	for i: int in world.net.lanes.size():
		if int(world.net.lanes[i].e) == to.edge and int(world.net.lanes[i].dir) == int(world.net.lanes[to.id].dir):
			traffic.closed[i] = 16.0
	check(traffic.barred(to.id), "a closed block is seen to be closed")
	signals.focus = l.site.at
	signals.refresh()
	traffic.focus = l.site.at
	traffic.hour = 17.0
	traffic.populate()
	var went_in := 0
	var came := {}
	var row: Array = l.ap.lanes.map(func(x: Dictionary) -> int: return int(x.id))
	var worst := 0.0
	for i in 240 * 60:
		if i % 2 == 0:
			signals._process(Traffic.STEP * 2.0)
		traffic._step()
		if i % 60 == 0 and i > 60 * 60:
			went_in = maxi(went_in, to.cars.filter(func(c: Traffic.Car) -> bool: return c.s < 16.0).size())
			for id: int in row:
				for c in traffic.lane(id).cars:
					came[c.uid] = true
					worst = maxf(worst, c.stopped)
	print("  past a closed block: %d cars came, and the longest wait is %.0f s" % [came.size(), worst])
	check(came.size() > 15, "cars come up to a closed block: %d" % came.size())
	check(went_in == 0, "nobody drives into a closed block: %d" % went_in)
	if mains:
		check(worst < 200.0, "and nobody waits for ever to: %.0f s" % worst)
	else:
		# With three lanes the one in the middle has no lane beside it that turns off: Traffic._turn_off looks no further.
		print("  a small map without a long block of a main street: how long they wait at a closed block is not checked")
	traffic.closed.clear()


## Two who want to turn left at a light and face each other, with somebody who goes straight on behind each: both get away.
func _facing_lefts() -> void:
	var tried := 0
	var gone := 0
	var slow := 0.0
	var way_in := func(l: Traffic.Lane) -> Vector3: return (l.pts[-1] - l.pts[-2]).normalized()
	var hour := traffic.hour
	traffic.hour = 3.0
	for s: SignalSite in signals.sites:
		if tried >= 12:
			break
		var two: Array[Traffic.Lane] = []
		for a: Dictionary in s.approaches:
			if a.lanes.size() != 1:
				continue
			var l := traffic.lane(int(a.lanes[0].id))
			var mvs := l.next.map(func(w: Dictionary) -> String: return w.mv)
			if l.length > 60.0 and mvs.has("L") and mvs.has("T") and (two.is_empty() or way_in.call(l).dot(way_in.call(two[0])) < -0.9):
				two.append(l)
		if two.size() != 2:
			continue
		tried += 1
		traffic.clear()
		signals.focus = s.at
		signals.refresh()
		traffic.focus = s.at
		# A signal that has just been set up is dark for a while.
		for i in 60 * 15:
			signals._process(Traffic.STEP)
		var first: Array[Traffic.Car] = []
		for l in two:
			for k in 3:
				var way := l.next.find_custom(func(w: Dictionary) -> bool: return w.mv == ("L" if k == 0 else "T"))
				var c := traffic.add_car(l.id, l.length - 0.4 - k * 6.8, way, 0.0)
				c.length = 4.6
				if k == 0:
					first.append(c)
		var secs := 0.0
		while secs < 200.0 and first.any(func(c: Traffic.Car) -> bool: return c.link.is_empty() and c.lane in [two[0].id, two[1].id]):
			signals._process(Traffic.STEP)
			traffic._step()
			secs += Traffic.STEP
		gone += int(secs < 200.0)
		slow = maxf(slow, secs)
	traffic.clear()
	traffic.hour = hour
	print("  facing each other to turn left: %d of %d pairs away, the slowest after %.0f s" % [gone, tried, slow])
	if small and tried == 0:
		print("  a small map without two streets of one lane that face each other at a light: left out")
		return
	check(tried > 0 and gone == tried, "two who face each other to turn left do not wait for ever: %d of %d" % [gone, tried])


## Whoever comes up to a light that turns yellow stops, or is over the line before the others get their green: one alone,
## from every distance and at every speed.
func _on_yellow() -> void:
	var tried := 0
	var stopped := 0
	var sites := 0
	var late: Array = []
	var hour := traffic.hour
	traffic.hour = 3.0
	for s: SignalSite in signals.sites:
		if sites >= 4:
			break
		var l: Traffic.Lane = null
		for a: Dictionary in s.approaches:
			for x: Dictionary in a.lanes:
				var q := traffic.lane(int(x.id))
				if q.length > 180.0 and q.next.any(func(w: Dictionary) -> bool: return w.mv == "T") and (l == null or q.speed > l.speed):
					l = q
		if l == null or l.speed < 15.0:
			continue
		sites += 1
		var way := l.next.find_custom(func(w: Dictionary) -> bool: return w.mv == "T")
		signals.focus = s.at
		signals.refresh()
		traffic.focus = s.at
		for v: float in [5.0, 12.0, l.speed, l.speed * 1.13]:
			for left: float in [4.0, 12.0, 25.0, 40.0, 60.0, 80.0, 90.0, 110.0, 130.0, 140.0, 150.0]:
				# Until its light turns yellow, with somebody who waits on the other street.
				traffic.clear()
				var was := ""
				for i in 10 * 300:
					for p in range(1, 9):
						if s.ctl.prog.in_use[p]:
							s.ctl.place_call(p)
					s.tick()
					var now := s.aspect(l.ap, false)
					if was == "G" and now == "Y":
						break
					was = now
				if s.aspect(l.ap, false) != "Y":
					continue
				tried += 1
				var c := traffic.add_car(l.id, l.length - left, way, v)
				c.length = 4.6
				c.pace = maxf(1.0, v / l.speed)
				var on := l
				var left_on := false
				# By the light over the lane it is in: it may move over to turn, and that lane may have an arrow of its own.
				# Until it is over the line, or stands before a red.
				var red := 0.0
				var secs := 0.0
				while c.link.is_empty() and (red < 3.0 or c.v > 0.5) and secs < 90.0:
					signals._process(Traffic.STEP)
					traffic._step()
					secs += Traffic.STEP
					if c.link.is_empty():
						on = traffic.lane(c.lane)
						left_on = on.is_left and c.want >= 0 and on.next[c.want].mv == "L"
					red = red + Traffic.STEP if s.aspect(on.ap, left_on) == "R" else 0.0
				if c.link.is_empty():
					stopped += 1
				elif red > 1.0:
					late.append("%s, %.0f m off at %.1f m/s: %.1f s into the red" % [s.d.name, left, v, red])
	traffic.clear()
	traffic.hour = hour
	print("  on the yellow: %d drivers, %d of them stopped" % [tried, stopped])
	check(tried > 60 and stopped > tried / 4 and stopped < tried and late.is_empty(), "nobody goes on into the red: %d of %d do: %s" % [late.size(), tried, late.slice(0, 6)])


## What an officer says to a bus goes before the signal.
func _by_hand() -> void:
	var s: SignalSite = signals.sites[42 % signals.sites.size() if small else 42]
	var o := Officer.at(traffic, s)
	o.start()
	var bus := CityBus.make("forty", 1)
	bus.set_physics_process(false)
	add_child(bus)
	for q: Array in [[Officer.GO, "R", 0], [Officer.STOP, "G", 20], ["", "R", 20], ["", "G", 0]]:
		var w := BusWatch.new()
		w.bus = bus
		w.traffic = traffic
		w.lane = traffic.lane(int(s.approaches[0].lanes[0].id))
		var lost := [0]
		w.wrong.connect(func(n: int, _text: String) -> void: lost[0] += n)
		o.says[0] = q[0]
		w.left = 0.5
		w._line()
		w._showed = q[1]
		w.left = -1.0
		w._line()
		check(lost[0] == q[2], "told \"%s\" at a %s light: %d points" % [q[0], q[1], lost[0]])
	o.stop()
	bus.free()


## Two minutes at each of three busy signals, each at another frame rate.
func _flow() -> void:
	traffic.hour = 17.0
	for q: Array in [[24.0, 5], [60.0, 42], [144.0, 190]]:
		var fps: float = q[0]
		var s: SignalSite = signals.sites[int(q[1]) % signals.sites.size()]
		signals.focus = s.at
		signals.refresh()
		traffic.focus = s.at
		traffic.populate()
		var all := traffic.cars.size()
		var inside := 0
		var jumps := 0
		var slow := 0.0
		var went := {}
		var t := 0.0
		var took := Time.get_ticks_usec()
		while t < 60.0:
			signals._process(1.0 / fps)
			traffic._process(1.0 / fps)
			t += 1.0 / fps
		took = Time.get_ticks_usec() - took
		for i in 15 * 60:
			if i % 2 == 0:
				signals._process(Traffic.STEP * 2.0)
			traffic._step()
			for c in traffic.cars:
				if c.old_pos.distance_to(c.pos) > 25.0 * Traffic.STEP + 0.3:
					jumps += 1
				if c.v > 3.0:
					went[c.uid] = true
			inside += _overlaps()
			if i % 15 == 0:
				slow += traffic.cars.filter(func(c: Traffic.Car) -> bool: return c.stopped > 150.0).size()
		print("  %s at %d frames a second: %d cars, %.2f ms a frame, %d moving in a minute" % [s.d.name, fps, all, took / 1000.0 / (60.0 * fps), went.size()])
		check(all > 40, "the streets are busy: %d cars" % all)
		check(jumps == 0, "nobody jumps at %d frames a second: %d" % [fps, jumps])
		# A tail brushed on the way into a turn lane is let go: standing in one another is not.
		check(inside < 40, "nobody drives through another at %d frames a second: %d" % [fps, inside])
		check(went.size() > all / 2, "traffic moves at %d frames a second: %d of %d" % [fps, went.size(), all])
		check(slow < 30.0, "nobody stands for ever at %d frames a second: %d" % [fps, slow])


## Pairs of cars in the same place now.
func _overlaps() -> int:
	var n := 0
	for i in traffic.cars.size():
		var a := traffic.cars[i]
		for j in i:
			var b := traffic.cars[j]
			if a.pos.distance_squared_to(b.pos) < 100.0 and absf(a.pos.y - b.pos.y) < 2.0:
				var d := b.pos - a.pos
				if absf(d.dot(a.dir)) < (a.length + b.length) * 0.5 - 0.6 and absf(d.dot(Vector3(-a.dir.z, 0, a.dir.x))) < 1.4 and a.dir.dot(b.dir) > 0.9:
					n += 1
	return n


# ---------------------------------------------------------------- round several players

func _cars_near(at: Vector3) -> int:
	return traffic.cars.filter(func(c: Traffic.Car) -> bool: return Vector2(c.pos.x - at.x, c.pos.z - at.z).length() < Traffic.DROP).size()


## So many seconds of everything, and what a frame of it took.
func _run(secs: float) -> float:
	var took := 0
	for i in int(secs * 30.0):
		var t := Time.get_ticks_usec()
		signals._process(1.0 / 30.0)
		traffic._process(1.0 / 30.0)
		took += Time.get_ticks_usec() - t
	return took / 1000.0 / (secs * 30.0)


func _at(id: int, at: Vector3) -> void:
	world.foci.put(id, at, Vector3.FORWARD)


func _plain_ready() -> void:
	for i in 4000:
		world._look = 0.0
		world._process(1.0 / 60.0)
		if world.idle() and world._rising.is_empty() and not world._plain.is_empty() and world._plain.values().all(func(n: Variant) -> bool: return n is Node3D):
			return
		await get_tree().process_frame


## Whether there is something to stand on there.
func _solid_at(at: Vector3) -> bool:
	await get_tree().physics_frame
	await get_tree().physics_frame
	return world.ground(at, -99.0) > -90.0


## No lane is counted for two, and no car is in another.
func _once(what: String) -> void:
	var seen := {}
	var twice := 0
	for q: Array in traffic.about():
		twice += int(seen.has(q[0]))
		seen[q[0]] = true
	check(twice == 0, "%s: no street is run twice: %d lanes" % [what, twice])
	var inside := 0
	for i in 15 * 20:
		traffic._step()
		inside += _overlaps()
	check(inside < 20, "%s: nobody drives through another: %d" % [what, inside])


func _others() -> void:
	traffic.clear()
	traffic.hour = 17.0
	# What is solid counts only in a world that is not switched off.
	world.process_mode = Node.PROCESS_MODE_INHERIT
	world.set_process(false)
	var foci := world.foci
	signals.foci = foci
	traffic.foci = foci
	# Four busy signals, each a long way from the rest.
	var at: Array[Vector3] = []
	for s in signals.sites:
		if absf(s.at.x) < 4000.0 and absf(s.at.z) < 4000.0 and s.approaches.size() == 4 and at.all(func(p: Vector3) -> bool: return p.distance_to(s.at) > 1800.0):
			at.append(s.at)
			if at.size() == 4:
				break
	check(at.size() == 4, "four places far apart")
	world.focus = at[0]
	signals.focus = at[0]
	traffic.focus = at[0]
	await _settle()
	signals.finish()
	traffic.populate()
	var alone := traffic.wanted()
	var cost := [_run(20.0)]
	# One other, on the other side of the city.
	_at(2, at[1])
	await _plain_ready()
	cost.append(_run(20.0))
	check(world.near_square(world.key_at(at[1])) == null and world._plain.get(world.key_at(at[1])) is Node3D, "round another only what is solid is loaded")
	check(world._plain[world.key_at(at[1])].get_children().all(func(n: Node) -> bool: return n is StaticBody3D), "and nothing that is drawn")
	check(await _solid_at(at[1]), "and there is ground there")
	check(world.near_square(world.key_at(at[0])) != null and world.settled(), "the squares here stay")
	check(signals.nearest(at[1]).awake and not signals.views.has(signals.nearest(at[1]).id), "the signal there runs, and is not drawn")
	var o: Foci.Other = foci.list[0]
	check(_cars_near(at[1]) > mini(20, traffic.wanted_by(o) / 2) and o.count <= traffic.wanted_by(o) + 6 and traffic.wanted_by(o) <= Traffic.OTHER, "cars drive there: %d, %d wanted" % [_cars_near(at[1]), traffic.wanted_by(o)])
	check(traffic._count() <= traffic.wanted() + 2 and traffic.wanted() == alone, "and no more here than before: %d of %d" % [traffic._count(), alone])
	var shown := 0
	for k: String in traffic._view._kinds:
		for what: int in [CarView.REAL, CarView.PLAIN, CarView.FAINT]:
			var r: CarView.Row = traffic._view._kinds[k][what]
			shown += r.n
			if r.n > 0:
				var space: AABB = r.node.custom_aabb
				check(space.size.x < 1200.0 and space.size.z < 1200.0 and space.grow(600.0).has_point(at[0]), "%s are drawn where they are: %s" % [k, space])
	shown -= CarView.parked.size()
	check(shown <= _cars_near(at[0]) + 20, "only the cars here are drawn: %d of %d" % [shown, traffic.cars.size()])
	_once("two apart")
	# The player goes there: the whole squares take the place of the solid ones, and the others stay behind.
	world.focus = at[1]
	await _settle()
	for i in 10:
		world._look = 0.0
		world._process(0.1)
	check(world.near_square(world.key_at(at[1])) != null and not world._plain.has(world.key_at(at[1])), "a solid square gives way to the whole one")
	check(world.near_square(world.key_at(at[0])) == null and not world._plain.has(world.key_at(at[0])), "the squares left behind are gone")
	while not world.idle():
		world._process(0.1)
		await get_tree().process_frame
	world.focus = at[0]
	world.refresh()
	check(world.near_square(world.key_at(at[1])) == null and world._plain.get(world.key_at(at[1])) is Node3D, "and what is solid stays for the other when the player leaves")
	check(await _solid_at(at[1]), "with ground to stand on")
	await _settle()
	# Four of them.
	_at(3, at[2])
	_at(4, at[3])
	await _plain_ready()
	cost.append(_run(20.0))
	for i in 4:
		check(_cars_near(at[i]) > 10 and signals.nearest(at[i]).awake, "of four, place %d has its cars and its signal: %d" % [i, _cars_near(at[i])])
	check(traffic.cars.size() <= Traffic.MOST + Traffic.OTHERS + 8, "four players do not have four times the cars: %d" % traffic.cars.size())
	check(world._plain.size() < 60, "%d squares are solid for them" % world._plain.size())
	_once("four apart")
	# All together again: one city's worth.
	for i in 3:
		_at(2 + i, at[0] + Vector3(20.0 * i, 0, 10.0))
	traffic._find_near()
	check(foci.list.all(func(q: Foci.Other) -> bool: return traffic.wanted_by(q) < 40), "together they share the streets: %s" % [foci.list.map(func(q: Foci.Other) -> int: return traffic.wanted_by(q))])
	cost.append(_run(20.0))
	check(traffic.cars.size() <= alone * 1.25 + 4, "and the cars: %d, %d for one alone" % [traffic.cars.size(), alone])
	_once("four together")
	for i in 10:
		world._look = 0.0
		world._process(0.1)
	check(world._plain.is_empty(), "nothing is loaded twice")
	# Half over each other.
	_at(2, at[0] + Vector3(450, 0, 0))
	foci.keep([2])
	_run(10.0)
	_once("two half over each other")
	foci.keep([])
	_run(2.0)
	# Now somebody else runs the streets: what they tell of is shown, and forgotten when they stop.
	var told := traffic.riders.say(at[0], 300.0)
	check(not told.is_empty() and Wire.sane("riders", told), "%d riders can be told of" % (told.size() / Cyclists.PARTS))
	traffic.led = true
	traffic.riders.hear(told)
	traffic._process(0.05)
	check(traffic.riders.list.size() == told.size() / Cyclists.PARTS and traffic.riders.list[0].pos.distance_to(Vector3(told[3], told[4], told[5])) < 0.01, "and are shown to another")
	traffic.led = false
	traffic.settle_in()
	_run(1.0)
	check(traffic.riders.list.all(func(r: Cyclists.Rider) -> bool: return r.track != null), "and are gone when these streets are run here again")
	check(traffic.cars.all(func(c: Traffic.Car) -> bool: return Vector2(c.pos.x - at[0].x, c.pos.z - at[0].z).length() < Traffic.DROP + 40.0), "those of players who left are gone")
	print("  signals and traffic, ms a frame at 30 a second: alone %.2f, with one other %.2f, with three %.2f, all together %.2f" % cost)
