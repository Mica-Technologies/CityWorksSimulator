extends Node
## Tests of shapes that are made in code, without a window:
##   godot --headless --path game res://scenes/looks_test.tscn -- --test
## Vehicles, street lights and the fallen limb have sound faces that look outward and keep their size; what hangs
## high in the shops is on its wall, under the roof, and in nothing else's place; the front page can be framed.
## With --city the built map is loaded instead, and the front page and the street lights near the eye are tried in it.

## What the vehicles measured before they got their present bodies, and the most triangles they may have.
const SIZES := {
	"sedan": [Vector3(2.13, 1.49, 4.78), 6000], "suv": [Vector3(2.17, 1.77, 4.73), 6000], "pickup": [Vector3(2.23, 1.88, 5.63), 6000], "van": [Vector3(2.25, 2.16, 5.63), 6000],
	"service": [Vector3(2.30, 2.74, 6.12), 6000], "police": [Vector3(2.23, 2.26, 5.10), 13000],
	"bucket": [Vector3(2.42, 3.30, 8.10), 15000], "crew": [Vector3(2.32, 2.18, 6.36), 11000], "parking": [Vector3(1.99, 1.70, 4.16), 11000], "bus": [Vector3(2.76, 3.02, 11.83), 12000], "truck": [Vector3(2.44, 3.35, 8.43), 10000], "ambulance": [Vector3(2.47, 3.08, 7.50), 14000]}

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 60:
			print("FAIL  ", what)


func _ready() -> void:
	if "--city" in OS.get_cmdline_user_args():
		await _city()
	else:
		Mats.setup()
		_vehicles()
		_rolling()
		_fleet()
		_duty_cab()
		_floors()
		_desks()
		_lights()
		_walk_heads()
		_signs()
		_heads()
		_solar()
		_filament()
		_seen()
		_moved_arms()
		_mounts()
		await _wind()
		_joints()
		_limb()
		await _walls()
		_title()
		await _people()
		await _lighter()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


## What car_wheel.gdshader does with a corner of a wheel, said again here: where it goes with these two of an instance.
func _rolled(off: Vector3, front: bool, c: Color, l: Color) -> Vector3:
	var turns := -c.a if c.a < 0.0 else c.a
	turns = fposmod(turns, 1.0)
	var right := floorf(l.a + 0.5)
	if not front:
		turns += fposmod(l.r + 0.0001, 1.0) * 2.0
	return Basis(Vector3.UP, (l.a - right) * 2.0 if front else 0.0) * (Basis(Vector3.RIGHT, -TAU * turns) * off)


## Wheels turn by the way over the radius, the right way round, and stand when the vehicle does. Every corner of one knows
## its hub, and a car that is drawn from one mesh gets all this in its paint and its lamps.
func _rolling() -> void:
	for kind: String in Vehicles.LENGTH:
		var r: float = Rolling.gauge(kind)[0]
		var hubs := {}
		for q: Array in Vehicles.surfaces(kind):
			if q[0] != "wheel":
				check(q[0] != "rubber" or kind == "tow", "%s: its tires are part of its wheels" % kind)
				continue
			for i in (q[1][Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				var uv: Vector2 = q[1][Mesh.ARRAY_TEX_UV][i]
				var code: Vector2 = q[1][Mesh.ARRAY_TEX_UV2][i]
				var hub: Vector3 = (q[1][Mesh.ARRAY_VERTEX][i] - Vector3(code.x, uv.x, uv.y)).snappedf(0.01)
				hubs[hub] = [fposmod(code.y, 1.0), code.y >= Vehicles.STEERS]
		check(hubs.size() in [4, 6], "%s: four wheels or six: %d" % [kind, hubs.size()])
		var axles := {}
		for h: Vector3 in hubs:
			axles[h.z] = true
			check(absf(h.y - r) < 0.011 and absf(hubs[h][0] - r) < 0.002, "%s: a hub is as high as its wheel is wide, and rolls at that: %.2f, %.2f, %.2f" % [kind, h.y, hubs[h][0], r])
			check(hubs[h][1] == (h.z < 0.0), "%s: the front ones steer and no others" % kind)
		var ends := axles.keys()
		check(absf(ends.max() - ends.min() - float(Rolling.gauge(kind)[1])) < 0.35, "%s: from axle to axle it is %.2f, not %.2f" % [kind, ends.max() - ends.min(), Rolling.gauge(kind)[1]])
		# A quarter of a turn: what was on top is in front.
		var w := Rolling.new()
		var at := Transform3D.IDENTITY
		w.go(kind, at, 0.02)
		for i in 10:
			at.origin.z -= TAU * r / 40.0
			w.go(kind, at, 0.02)
		check(absf(w.front - 0.25) < 0.001 and absf(w.back - 0.25) < 0.001, "%s: a quarter of the way round it is a quarter turn: %.3f" % [kind, w.front])
		for someone: bool in [true, false]:
			var c := w.coat(Color(0.3, 0.4, 0.5), someone)
			var l := w.lamps(Color(1, 1, 0, 1))
			for front: bool in [true, false]:
				var to := _rolled(Vector3(0, r, 0), front, c, l)
				check(to.z < -0.99 * r, "%s: the top of a wheel goes forward: %s" % [kind, to])
			check((c.a >= 2.0) == someone and Color(c, 1.0) == Color(0.3, 0.4, 0.5), "%s: whether somebody drives is in its paint, which stays" % kind)
			check(floorf(l.r + 0.0001) == 1.0 and floorf(l.a + 0.5) == 1.0, "%s: its lamps stay lit" % kind)
		# It stands, and so do they.
		var stood := [w.front, w.back]
		for i in 30:
			w.go(kind, at, 0.02)
		check([w.front, w.back] == stood, "%s: it stands and its wheels do" % kind)
		for i in 10:
			at.origin.z += TAU * r / 40.0
			w.go(kind, at, 0.02)
		check(absf(wrapf(w.front, -0.5, 0.5)) < 0.001, "%s: backward they go the other way: %.3f" % [kind, w.front])
		# Held ones slide, and what has been put elsewhere has not rolled there.
		var front := w.front
		at.origin.z -= 0.1
		w.go(kind, at, 0.02, false, true)
		check(absf(wrapf(w.back, -0.5, 0.5)) < 0.001 and w.front != front, "%s: a held axle stands while the other rolls" % kind)
		var lag := _rolled(Vector3(0, r, 0), false, w.coat(Color.WHITE, true), w.lamps(Color(0, 0, 0, 0)))
		check(lag.distance_to(Vector3(0, r, 0)) < 0.02, "%s: and is drawn standing: %s" % [kind, lag])
		front = w.front
		at.origin.x += 50.0
		w.go(kind, at, 0.02)
		check(w.front == front, "%s: put elsewhere, it has not rolled there" % kind)
		# Round a bend to the left the front ones point left.
		at = Transform3D.IDENTITY
		w = Rolling.new()
		for i in 60:
			w.go(kind, at, 0.02)
			at = at * Transform3D(Basis(Vector3.UP, 0.1 / 12.0), Vector3(0, 0, -0.1))
		check(absf(w.steer - atan(float(Rolling.gauge(kind)[1]) / 12.0)) < 0.03, "%s: steered for the bend: %.2f" % [kind, w.steer])
		var ahead := _rolled(Vector3(0, 0, -r), true, Color(1, 1, 1, 0), w.lamps(Color(0, 0, 0, 0)))
		check(ahead.x < -0.05, "%s: to the left: %s" % [kind, ahead])
	# As traffic hands it over: a car with a driver rolls, a parked one is empty and still.
	var v := CarView.new()
	add_child(v)
	v.setup({"sedan": 2})
	var wheels := Rolling.new()
	v.begin(Vector3.ZERO)
	v._near = 60.0
	for z: float in [5.0, 4.9]:
		for row: CarView.Row in v._kinds.sedan:
			row.n = 0
		v.add("sedan", Transform3D(Basis.IDENTITY, Vector3(0, 0, z)), Color.RED, Color(0, 0, 0, 0), wheels)
		v.add("sedan", Transform3D(Basis.IDENTITY, Vector3(4, 0, 5)), Color.RED, Color(0, 0, 0, 0))
	check(absf(wheels.front - 0.1 / (TAU * 0.335)) < 0.001, "a car in traffic rolls as far as it goes: %.4f" % wheels.front)
	var row: CarView.Row = v._kinds.sedan[CarView.REAL]
	check(row.n == 2, "both are drawn in full")
	v.free()


## People are made beside the game by one thread, never two at once, whoever comes and goes meanwhile. Of other work for
## threads the first of its kind goes by itself. The engine can come down when two threads begin the same lines together.
func _people() -> void:
	var all: Array[Human] = []
	for i in 40:
		var h := Human.make(i * 31, ["", "worker", "police", "office"][i % 4])
		all.append(h)
		add_child(h)
		if i % 5 == 0:
			await get_tree().process_frame
	for i in range(0, 40, 4):
		remove_child(all[i])            # gone before they were made, and back later
	for i in range(1, 40, 8):
		all[i].free()
	await get_tree().process_frame
	for i in range(0, 40, 4):
		add_child(all[i])
	var left := all.filter(func(h: Variant) -> bool: return is_instance_valid(h))
	var by := Time.get_ticks_msec() + 30000
	while not left.all(func(h: Human) -> bool: return h.ready_) and Time.get_ticks_msec() < by:
		await get_tree().process_frame
	check(left.size() == 35 and left.all(func(h: Human) -> bool: return h.ready_), "everybody who is there has been made")
	check(Human.alone, "and by one thread at a time")
	for h: Human in left:
		h.free()
	Human.settle()
	var lock := Mutex.new()
	var log_ := []
	var work := func(i: int) -> void:
		lock.lock()
		log_.append([i, true])
		lock.unlock()
		OS.delay_msec(20)
		lock.lock()
		log_.append([i, false])
		lock.unlock()
	var ids := range(12).map(func(i: int) -> int: return WorkerThreadPool.add_task(First.of("test", work.bind(i)), true))
	for id: int in ids:
		WorkerThreadPool.wait_for_task_completion(id)
	check(log_.size() == 24 and log_[0][0] == log_[1][0] and not log_[1][1], "the first of a kind is through before another begins: %s" % [log_.slice(0, 4)])


## Furniture gets simpler versions of itself while it is in use already: the same to look at, with fewer faces far off.
func _lighter() -> void:
	var root := Node3D.new()
	var b := MapBuilder.new(root, FireSystem.new())
	var small := 0
	for model: String in ["hospital_bed", "gurney", "gondola", "treadmill"]:
		var m := Props.build(model, Vector3(2.0, 1.2, 0.7), {}, b)
		var was := [m.get_surface_count(), m.get_aabb(), m.get_faces().size(), range(m.get_surface_count()).map(func(i: int) -> Material: return m.surface_get_material(i))]
		if was[2] / 3 < Plain.FEW:
			small += 1
			continue
		var by := Time.get_ticks_msec() + 30000
		while not m.has_meta("lods") and Time.get_ticks_msec() < by:
			await get_tree().process_frame
		check(m.has_meta("lods"), "%s: simpler versions came" % model)
		check(was[0] == m.get_surface_count() and was[1].is_equal_approx(m.get_aabb()) and was[2] == m.get_faces().size(), "%s: near by it is what it was: %s" % [model, was.slice(0, 3)])
		check(was[3] == range(m.get_surface_count()).map(func(i: int) -> Material: return m.surface_get_material(i)), "%s: with its own materials" % model)
		if m.has_meta("lods"):
			check(m.get_meta("lods").any(func(l: Array) -> bool: return not l.is_empty() and l[-1][1] * 2 < was[2] / 3), "%s: far off it has less than half of its %d faces" % [model, was[2] / 3])
	check(small < 3, "most of them have faces enough for it")
	Plain.settle()
	b.let_go()
	root.free()


## Faces of a mesh: finite, with unit normals that agree with their winding, and more out than in. Returns how many.
## `both`: cloth, leaves and the like are drawn on both sides and may look any way.
func sound(name_: String, m: Mesh, both := false) -> int:
	var tris := 0
	var bad := 0
	var flat := 0
	var against := 0
	var out := 0.0
	var mid := m.get_aabb().get_center()
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx = PackedInt32Array(range(v.size()))
		for i in range(0, idx.size(), 3):
			tris += 1
			var p := [v[idx[i]], v[idx[i + 1]], v[idx[i + 2]]]
			var sum := Vector3.ZERO
			for j in 3:
				var q: Vector3 = n[idx[i + j]]
				if not (p[j] as Vector3).is_finite() or not q.is_finite() or absf(q.length() - 1.0) > 0.02:
					bad += 1
				sum += q
			# The side that is seen has its points clockwise.
			var face: Vector3 = (p[2] - p[0]).cross(p[1] - p[0])
			if face.length() < 1e-9:
				flat += 1
				continue
			if face.dot(sum) < 0.0:
				against += 1
			out += face.dot((p[0] + p[1] + p[2]) / 3.0 - mid)
	check(tris > 0, "%s has faces" % name_)
	check(bad == 0, "%s: %d points or normals are not sound" % [name_, bad])
	# (The caps of the shop kit's rods and balls have some, as they always had.)
	check(flat <= tris * (0.12 if both else 0.02), "%s: %d of %d faces have no area" % [name_, flat, tris])
	if not both:
		check(against <= tris * 0.005, "%s: %d of %d faces are wound against their normals" % [name_, against, tris])
		check(out > 0.0, "%s looks inward" % name_)
	return tris


## The city's own trucks: every way they can look, what is drawn by itself, and somebody else's without the lettering.
func _fleet() -> void:
	for kind: String in Fleet.KINDS:
		for say: String in ["", ":plain", ":lit"] if kind == "parking" else ["", ":up", ":bare", ":left", ":right", ":plain", ":up,bare,left,right"]:
			var before := Time.get_ticks_usec()
			var m := Vehicles.mesh(kind + say)
			var ms := (Time.get_ticks_usec() - before) / 1000.0
			var n := sound(kind + say, m)
			print("%-26s %6d triangles, %d draws, %.1f ms" % [kind + say, n, m.get_surface_count(), ms])
			check(n < 17000, "%s%s: %d triangles" % [kind, say, n])
		for s: float in [-1.0, 1.0]:
			for i in Fleet.DOORS[kind].size():
				sound("a door", Fleet.leaf(kind, i, s))
			var flat := Fleet.badge(s, 0.9)
			sound("a badge", flat, true)
			check(Array(flat.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]).all(func(n: Vector3) -> bool: return n.x * s > 0.9), "a badge looks out from its side of the truck")
		sound("lamps", Fleet.lamps(kind))
		for say: String in ["", ":up,bare", ":left,right", ":plain"]:
			var few := sound(kind + say + " far off", Vehicles.plain(kind + say), true)
			print("%s%s: %d triangles far off" % [kind, say, few])
			check(few < 1000, "%s%s: %d triangles far off" % [kind, say, few])
	for i in Fleet.PIECES:
		sound("boom %d" % i, Fleet.boom(i))
	check(Fleet.tidy("bucket:right,up,nonsense,up") == "bucket:up,right" and Vehicles.mesh("parking:lit") == Vehicles.mesh("parking"), "what is not known of a truck is left out")
	check(Fleet.flashes("bucket:up") and Fleet.flashes("crew:bare,left") and Fleet.flashes("parking:lit") and not Fleet.flashes("bucket:left,plain") and not Fleet.flashes("police"), "whose lamps flash")
	_parking()
	# The arms are as long as they have to be, and the knuckle lies between them.
	for d: float in [1.5, 4.0, 8.0, 12.0, 14.0]:
		var hand := Fleet.FOOT + Vector3(0, 0.6, -0.8).normalized() * d
		var k := Fleet.knuckle(Fleet.FOOT, hand, Vector3.RIGHT)
		var l := Fleet.arms(d)
		check(absf(k.distance_to(Fleet.FOOT) - l.x) < 0.02 and absf(k.distance_to(hand) - l.y) < 0.02, "at %.1f m the arms meet: %.2f and %.2f for %s" % [d, k.distance_to(Fleet.FOOT), k.distance_to(hand), l])


## Parking enforcement's car: its lamps, what others are told of them, and what is behind its hatch.
func _parking() -> void:
	var v := ParkingCar.make()
	add_child(v)
	var u := Usable.make(v.tray, ParkingCar.PLACES.boot[0], ParkingCar.PLACES.boot[1], "Wheel boot", func() -> void: pass, "Take one")
	v.set_open(false)
	check(v.shown() == "parking" and not v.tray.visible and u.collision_layer == 0, "it stands closed and dark")
	v.bins[0].act.call()
	check(v.tray.visible and u.collision_layer == Usable.LAYER, "the hatch goes up, and what is behind it is within reach")
	v.bins[0].act.call()
	check(not v.open_ and u.collision_layer == 0, "and comes down again")
	v._cab_doors[0].second.call()
	check(v.shown() == "parking:lit" and Fleet.flashes(v.shown()) and v._strobes.visible, "its amber lamps flash, and others are told")
	GameState.reduce_flashing = true
	v._process(0.0)
	check(Fleet.strobe().get_shader_parameter("calm") == true, "with less flashing they glow")
	GameState.reduce_flashing = false
	v._process(0.0)
	check(Fleet.strobe().get_shader_parameter("calm") == false, "and flash again")
	v.switch_lights()
	check(v.shown() == "parking" and not v._strobes.visible and Fleet.tidy("parking:up,left") == "parking", "dark again")
	check(Fueling.sort_of(v, "signal") == "parking" and not v.can_reach(Vector3.ZERO), "it has a tank of its own, and no bucket")
	GameState.truck = null
	v.free()


func _vehicles() -> void:
	for kind: String in Vehicles.LENGTH:
		var few := sound(kind + " far off", Vehicles.plain(kind), true)
		check(few < 1000, "%s: %d triangles far off" % [kind, few])
	for kind: String in SIZES:
		var m := Vehicles.mesh(kind)
		var n := sound(kind, m)
		var b := m.get_aabb()
		print("%-8s %6d triangles, %s" % [kind, n, b])
		check(n <= SIZES[kind][1], "%s: %d triangles" % [kind, n])
		check(b.position.y > -0.03 and b.position.y < 0.05, "%s stands on the road, not at %.2f" % [kind, b.position.y])
		var d: Vector3 = b.size - SIZES[kind][0]
		check(absf(d.x) < 0.30 and absf(d.y) < 0.20 and absf(d.z) < 0.25, "%s is as large as it was, not %s more" % [kind, d])
		check(absf(b.get_center().x) < 0.02 and absf(b.get_center().z) < (0.20 if Fleet.has(kind) else 0.12), "%s stands on its middle, not at %s" % [kind, b.get_center()])


func _lights() -> void:
	for h in 7:
		var m := LightCloseup.head(h)
		var n := sound("light %d" % h, m)
		var b := m.get_aabb()
		print("light %d  %6d triangles, %s" % [h, n, b])
		check(m.get_surface_count() == 2, "light %d has its body and its glass" % h)
		check(b.size.x < 0.62 and b.size.y < 1.1 and b.size.z < 0.95, "light %d is not larger than a light: %s" % [h, b.size])
	for i in 2:
		sound("clamp %d" % i, LightCloseup.clamps(i))


## A pedestrian head in every style: whole faces, few of them, one face for all that lights, and no draw beyond what the
## signal beside it has. Most signals have nothing or a hood before theirs, and the same one always has the same.
func _walk_heads() -> void:
	for body: String in ["black", "yellow", "gray"]:
		for style: String in ["bare", "hood", "crate"]:
			var kit := {}
			var lens := SurfaceTool.new()
			lens.begin(Mesh.PRIMITIVE_TRIANGLES)
			lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
			Hardware.ped_head(kit, lens, Transform3D.IDENTITY, body, 0, style, false, "", {"age": 1.0, "wear": 1.0})
			check(kit.keys().all(func(k: String) -> bool: return k.trim_suffix("+").trim_suffix("-") in [body, "dull"]), "%s %s: only what a signal has already: %s" % [body, style, kit.keys()])
			check(lens.commit().get_faces().size() == 6, "%s: one plain face for all that lights" % style)
			for key: String in kit.keys():
				sound("%s %s head, %s" % [body, style, key], Hardware.commit({key.trim_suffix("+").trim_suffix("-"): kit[key]}), not key.ends_with("+"))
			var n := _sizes(kit)
			print("pedestrian head, %s %s: %d triangles, %d from farther off" % [body, style, n.x, n.y])
			check(n.x < 900 and n.y < 260, "%s %s head: %s triangles" % [body, style, n])
			check(Hardware.commit(kit).get_surface_count() <= 2, "%s %s: its small parts are no draws of their own" % [body, style])
	var of := {}
	for id in 1000:
		var style := SiteView.walk_style(id)
		of[style] = of.get(style, 0) + 1
		check(style == SiteView.walk_style(id), "signal %d keeps its style" % id)
	# The lit faces read a picture of the outlines that the signs are cut from.
	var kept := (load(WalkSymbols.PICTURE) as Texture2D).get_image()
	kept.convert(Image.FORMAT_RGB8)
	check(kept.get_data() == WalkSymbols.picture().get_data(), "the picture of the hand and the walking person is that of their outlines")
	check(of.size() == 3 and of.crate > 80 and of.crate < 250 and of.bare > 300 and of.hood > 300, "a lattice on the fewest: %s" % of)


## The post with a panel: whole faces and few of them, its heads where they are asked for, and the panel to the south
## whichever way it stands. And in the maps every beacon hangs clear of its sign and as high as the manual wants it.
func _solar() -> void:
	for heads: Array in [[Vector2(0, 4.6)], [Vector2(-0.34, 4.4), Vector2(0.34, 4.4)]]:
		for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD]:
			var root := Node3D.new()
			root.basis = Basis.looking_at(way, Vector3.UP)
			SolarKit.build(root, {"heads": heads, "south": root.basis.inverse() * Vector3(0, 0, 1), "body": "yellow"})
			var what := "solar post, %d heads, looks %s" % [heads.size(), way]
			var body: Mesh = (root.get_child(0) as MeshInstance3D).mesh
			var n := sound(what, body)
			check(n < 2600, "%s: %d triangles" % [what, n])
			var box := (root.get_child(1) as MeshInstance3D).mesh.get_aabb()
			check(absf(box.get_center().y - heads[0].y) < 0.03, "%s: its lenses are at %.2f m" % [what, box.get_center().y])
			for s in body.get_surface_count():
				if body.surface_get_material(s) != Hardware.mat("cells"):
					continue
				var a := body.surface_get_arrays(s)
				var most := Vector3.ZERO
				for i in a[Mesh.ARRAY_NORMAL].size():
					var up: Vector3 = root.basis * a[Mesh.ARRAY_NORMAL][i]
					if up.y > 0.5:
						most = up
				check(most.z > 0.6 and absf(most.x) < 0.01, "%s: the panel looks south and up: %s" % [what, most])
			root.free()
	for id in DirAccess.get_directories_at("res://maps"):
		var net: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://maps/%s/world.json" % id))
		for z: Dictionary in net.get("schools", []):
			for w: Dictionary in z.ways:
				var last := {}
				for q: Dictionary in w.run:
					var e: Dictionary = net.edges[int(q.e)]
					check(q.s[0] >= 0.0 and q.s[1] <= float(e.len) + 0.01 and float(e.mph) > float(z.mph), "%s, %s: its streets are faster and long enough" % [id, z.name])
					check(last.is_empty() or int(last[["b", "a"][last.dir]]) == int(e[["a", "b"][int(q.dir)]]), "%s, %s: one street leads to the next" % [id, z.name])
					last = {"a": e.a, "b": e.b, "dir": int(q.dir)}
				var low: float = w.beacon.heads[0][1] - Hardware.SECTION / 2.0
				check(low - float(w.beacon.top) > 0.30 and low > 2.438, "%s, %s: a beacon %.2f m up, over a sign of %.2f" % [id, z.name, low, w.beacon.top])


## A signal head in every style: whole faces, not too many, none farther back than the pipe behind it leaves room for, and
## no draw beyond the paints it has. And at the signals of the maps: each keeps its style, and every style is there.
func _heads() -> void:
	for case: String in ["round", "faceted", "grooved"]:
		for type: String in ["ball3", "fya4", "doghouse"]:
			for door: String in ["yellow", "dull"]:
				var kit := {}
				var lens := SurfaceTool.new()
				lens.begin(Mesh.PRIMITIVE_TRIANGLES)
				lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
				Hardware.head(kit, lens, Transform3D.IDENTITY, type, {"body": "yellow", "plate": "plain", "visor": "tunnel", "case": case, "door": door, "age": 1.0, "wear": 1.0}, 0, 0.0)
				var what := "%s %s head, %s doors" % [case, type, door]
				check(kit.keys().all(func(k: String) -> bool: return k.trim_suffix("+").trim_suffix("-") in ["yellow", "dull"]), "%s: only its paints: %s" % [what, kit.keys()])
				var n := _sizes(kit)
				var each := Hardware.layout(type).size()
				if door == "yellow":
					print("signal head, %s %s: %d triangles, %d from farther off" % [case, type, n.x, n.y])
				check(n.x < 560 * each and n.y < 240 * each, "%s: %s triangles" % [what, n])
				check(Hardware.commit(kit).get_surface_count() == 2, "%s: its small parts are no draws of their own" % what)
				var b := Hardware.commit({"yellow": kit["yellow"]}).get_aabb()
				check(b.end.z < 0.157, "%s: it leaves room for the pipe behind it, not %.3f deep" % [what, b.end.z])
				for tail: String in ["", "+", "-"]:
					if kit.has("yellow" + tail):
						var m := Hardware.commit({"yellow": kit["yellow" + tail]})
						sound(what + " " + tail, m, true)
						check(m.get_aabb().end.z < 0.157, "%s: no part of it is farther back" % what)
	for id: String in DirAccess.get_directories_at("res://maps"):
		var from := "res://maps/%s/world.json" % id
		if not FileAccess.file_exists(from):
			continue
		var list: Array = JSON.parse_string(FileAccess.get_file_as_string(from)).signals
		_ages(id, list)
		_behind(id, list)
	# One with something broken is as sound, no larger and has no paint of its own.
	for damage: String in Housings.DAMAGE + ["new"]:
		var look := Housings.look(3, {"style": "span", "era": 0.0, "poles": []}, "head:0", damage, 1).merged({"plate": "plain", "visor": "tunnel"})
		check(look.wear == 0.0 if damage == "new" else look.damage == damage, "a %s one is asked for" % damage)
		var kit := {}
		var lens := SurfaceTool.new()
		lens.begin(Mesh.PRIMITIVE_TRIANGLES)
		lens.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
		Hardware.head(kit, lens, Transform3D.IDENTITY, "ball3", look, 0, 0.0)
		check(_sizes(kit).x < 1700, "%s: %s triangles" % [damage, _sizes(kit)])
		check(Hardware.commit(kit).get_surface_count() <= 2, "%s: no draws of its own" % damage)
		for key: String in kit.keys():
			sound("%s head, %s" % [damage, key], Hardware.commit({key.trim_suffix("+").trim_suffix("-"): kit[key]}), true)


## The hardware of a map's signals: one paint for all housings of a signal, colors and ages in the shares that are meant,
## most with their paint whole, the backs, lamps and wear of each agreeing, and all of it the same whenever it is asked for.
func _ages(id: String, list: Array) -> void:
	var of := {"round": 0, "faceted": 0, "grooved": 0, "yellow": 0, "black": 0, "gray": 0}
	for g: String in Housings.GRADES:
		of[g] = 0
	var heads := 0
	var replaced := 0
	var odd := 0
	var years := {"round": 0.0, "faceted": 0.0}
	for i in list.size():
		var d: Dictionary = list[i]
		var look := Housings.casing(i, d)
		var again: Dictionary = d.duplicate(true)
		check(look == Housings.casing(i, again) and Housings.state(i, d, "head:1") == Housings.state(i, again, "head:1"), "signal %d keeps its heads" % i)
		var y := Housings.years(i, d)
		var span: Array = Housings.SPAN_WEST if d.style == "west" else Housings.OLD_WEST if PushButtons.desert(d) else Housings.SPAN[SignalSite.generation(i, d)]
		check(y >= span[0] and y <= span[1], "%s: %d years go with its lamps" % [d.name, y])
		var grade := Housings.grade(Housings.weather(i, d))
		of[look.case] += 1
		of[look.body] += 1
		of[grade] += 1
		if years.has(look.case):
			years[look.case] += y
		var worst := 0
		for what: String in range(d.heads.size()).map(func(k: int) -> String: return "head:%d" % k) + range(d.peds.size()).map(func(k: int) -> String: return "ped:%d" % k):
			var s := Housings.state(i, d, what)
			heads += 1
			replaced += int(s.replaced)
			odd += int(s.body != look.body)
			check(s.body == look.body or s.replaced, "%s, %s: painted like the others" % [d.name, what])
			check(s.replaced or absf(s.years - y) <= 3, "%s, %s: as old as the others" % [d.name, what])
			check((s.wear > 0.0) == (s.grade in ["chipped", "flaking"]), "%s, %s: paint comes off old ones only" % [d.name, what])
			worst += int(s.grade == "flaking")
		check(grade != "new" or worst == 0, "%s is new" % d.name)
	print("%s: housings of %d signals %s; %d heads, %d changed since, %d in another color" % [id, list.size(), of, heads, replaced, odd])
	var n := float(list.size())
	check(of.round > 8 and of.grooved > 8 and of.faceted > of.grooved, "%s has every kind: %s" % [id, of])
	check(years.round / of.round > years.faceted / of.faceted + 4.0, "%s: round backs are the older ones" % id)
	var most := "black" if list[0].style == "west" else "yellow"
	var next := "yellow" if most == "black" else "black"
	check(of[most] / n > 0.45 and of[most] / n < 0.8 and of[next] > of.gray and of.gray / n > 0.08, "%s: mostly %s, some %s, fewer gray: %s" % [id, most, next, of])
	check((of.chipped + of.flaking) / n < 0.3 and of.flaking / n < 0.12 and of.chipped > 8 and of.new / n > 0.08, "%s: few have lost paint: %s" % [id, of])
	check(replaced > 5 and replaced < 0.05 * heads and odd < 0.01 * heads, "%s: a few heads were changed: %d, %d" % [id, replaced, odd])


## What is behind the lenses: bulbs on the oldest signals only and not on all of them, LEDs that show on those between, even ones
## on the young; most lamps of a signal alike; the same whenever it is asked for; and changed for good once somebody has.
func _behind(id: String, list: Array) -> void:
	var sites := {}
	var lamps := {}
	var years := {}
	var worn := 0
	var walks := {}
	var alike := 0
	var all := 0
	var mixed := 0
	for k: int in LampKind.NAMES:
		sites[k] = 0
		lamps[k] = 0
		years[k] = 0.0
		walks[k] = 0
	for d: Dictionary in list:
		var s := SignalSite.new(d, 0.0)
		var most := LampKind.most(s.id, d)
		sites[most] += 1
		years[most] += Housings.years(s.id, d)
		var same := 0
		var cars := 0
		for i in s.lamps.size():
			var kind := LampKind.of(s, i)
			check(kind == LampKind.of(s, i) and LampKind.code(s, i) == LampKind.code(s, i), "%s, lamp %d stays what it is" % [d.name, i])
			if s.lamps[i].head < 0:
				walks[kind] += 1
				continue
			lamps[kind] += 1
			if not SignalSite.is_bike(d.heads[s.lamps[i].head]):
				cars += 1
				same += int(kind == most)
			var code := LampKind.code(s, i)
			check(int(code) % 8 == kind and fmod(code, 1.0) < 1.0 and code < 1024.0, "%s, lamp %d: %f says what it is" % [d.name, i, code])
			worn += int(LampKind.dotted(kind) and LampKind.gone(s, i)[0] > 0)
		alike += same
		all += cars
		mixed += int(same < 0.5 * cars)
		check(most != LampKind.BULB or Housings.years(s.id, d) >= 26, "%s has bulbs at %d years" % [d.name, Housings.years(s.id, d)])
		for pair: Array in s.ped_lamps:
			check(LampKind.of(s, pair[0]) == LampKind.of(s, pair[1]), "%s: both halves of a walk signal are alike" % d.name)
		var bulbs := LampKind.bulbs(s)
		if not bulbs.is_empty():
			s.leds[bulbs[0]] = true
			check(LampKind.bulbs(s).size() == bulbs.size() - 1 and LampKind.of(s, bulbs[0]) == LampKind.NEW, "%s: a bulb that was changed is an LED" % d.name)
	var said := func(of: Dictionary) -> Dictionary:
		var out := {}
		for k: int in of:
			out[LampKind.NAMES[k]] = of[k]
		return out
	print("%s: signals by their lamps %s; traffic's lamps %s, %d with a point or two out; lamps for people on foot %s" % [id, said.call(sites), said.call(lamps), worn, said.call(walks)])
	var n := float(list.size())
	check(alike > 0.8 * all and mixed < 0.05 * n, "%s: the lamps of a signal are mostly alike: %d of %d, %d signals are mixed" % [id, alike, all, mixed])
	for k: int in sites:
		check(sites[k] > 5, "%s: every build is there: %s" % [id, said.call(sites)])
	check(sites[LampKind.BULB] / n < 0.35, "%s: most signals have LEDs: %s" % [id, said.call(sites)])
	check(years[LampKind.BULB] / sites[LampKind.BULB] > years[LampKind.RINGS] / sites[LampKind.RINGS] and years[LampKind.RINGS] / sites[LampKind.RINGS] > years[LampKind.EVEN] / sites[LampKind.EVEN] + 5.0, "%s: from bulbs over LEDs that show to even ones they get younger" % id)


## A filament: hardly a gleam at first, nearly all there after an eighth of a second, half gone at once when it is switched off
## and out in a third, green before red; the same in small steps as in large ones; and it settles.
func _filament() -> void:
	var up := func(t: float, lens: float) -> float: return Filament.light(Filament.after(Filament.COLD, true, t), lens)
	var down := func(t: float, lens: float) -> float: return Filament.light(Filament.after(1.0, false, t), lens)
	check(up.call(0.015, Filament.RED) < 0.05 and absf(up.call(0.14, Filament.RED) - 0.9) < 0.05 and up.call(0.5, Filament.RED) == 1.0, "a bulb comes on: %.2f, %.2f, %.2f" % [up.call(0.015, Filament.RED), up.call(0.14, Filament.RED), up.call(0.5, Filament.RED)])
	check(down.call(0.05, Filament.RED) < 0.5 and down.call(0.05, Filament.RED) > 0.05 and down.call(0.5, Filament.RED) == 0.0, "and goes out: %.2f, %.2f" % [down.call(0.05, Filament.RED), down.call(0.5, Filament.RED)])
	check(down.call(0.05, Filament.GREEN) < down.call(0.05, Filament.RED), "green before red")
	var hot := Filament.COLD
	for i in 12:
		hot = Filament.after(hot, true, 0.01)
	check(absf(hot - Filament.after(Filament.COLD, true, 0.12)) < 0.01, "in small steps as in one: %.3f" % hot)


## Every signal head of the maps can be seen by whoever it is for: nothing of another head of that signal stands between its
## lenses and the eyes of the drivers in the lanes of its approach, from the stop line to 90 m back, wherever they look at
## its face no more than 20 degrees aside. The map keeps the heads of two masts apart for it (tools/world/sights.mjs).
## And no two heads on a pole are in each other.
func _seen() -> void:
	for id: String in DirAccess.get_directories_at("res://maps"):
		var from := "res://maps/%s/world.json" % id
		if not FileAccess.file_exists(from):
			continue
		var hidden := []
		var inside := []
		var looked := 0
		var all := 0
		var unseen := 0
		for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(from)).signals:
			var frames := []
			var blocks := []
			for q: Dictionary in d.heads:
				var f := _hung(d, q)
				frames.append(f)
				blocks.append(HeadMounts.solid(f, q, SiteView.plated(d, q)))
			for i in d.heads.size():
				all += 1
				var q: Dictionary = d.heads[i]
				var near := range(d.heads.size()).filter(func(j: int) -> bool: return j != i and (frames[j].origin as Vector3).distance_to(frames[i].origin) < 12.0)
				for j: int in near:
					if j < i and HeadMounts.meets(blocks[i], blocks[j]):
						inside.append("%s, heads %d and %d" % [d.name, i, j])
				var views := 0
				var blocked := 0
				var by := {}
				for ap: Dictionary in d.approaches:
					if int(ap.leg) != int(q.leg):
						continue
					var h := Vector3(ap.heading[0], 0, ap.heading[1])
					for lane: Dictionary in ap.lanes:
						for back: float in [2.0, 15.0, 40.0, 90.0]:
							var eye := Vector3(ap.stop[0], ap.stop[1] + 1.15, ap.stop[2]) - h * back + Vector3(-h.z, 0, h.x) * float(lane.o)
							var way: Vector3 = (eye - frames[i].origin) * Vector3(1, 0, 1)
							if way.normalized().dot(-(frames[i] as Transform3D).basis.z) < cos(deg_to_rad(20.0)):
								continue
							var whole := true
							for spot: Vector2 in Hardware.layout(q.type):
								# The middle of the lens and four points halfway to its rim.
								var free := 0
								for c: Vector2 in [Vector2.ZERO, Vector2(0.075, 0), Vector2(-0.075, 0), Vector2(0, 0.075), Vector2(0, -0.075)]:
									var at: Vector3 = frames[i] * Vector3(c.x - spot.x, spot.y + c.y, -0.022)
									var over := near.filter(func(j: int) -> bool: return blocks[j].any(func(b: Array) -> bool: return _through(at, eye, b)))
									free += 1 if over.is_empty() else 0
									for j: int in over:
										by[j] = true
								whole = whole and free > 2
							views += 1
							blocked += 0 if whole else 1
				looked += views
				if views == 0:
					unseen += 1
				elif blocked > 0:
					var line := "%s, head %d (%s, %s): %d of %d views, behind %s" % [d.name, i, q.type, q.mount, blocked, views, by.keys().map(func(j: int) -> String: return "%d %s %s %.1f m off" % [j, d.heads[j].mount, d.heads[j].type, (frames[j].origin as Vector3).distance_to(frames[i].origin)])]
					hidden.append(line)
		print("%s: %d signal heads, %d looks at a face; %d heads face nobody within 20 degrees" % [id, all, looked, unseen])
		check(looked > all, "%s: the faces were looked at" % id)
		check(inside.is_empty(), "%s: %d pairs of signal heads are in each other: %s" % [id, inside.size(), inside.slice(0, 5)])
		check(hidden.is_empty(), "%s: %d signal heads are covered by another: %s" % [id, hidden.size(), hidden.slice(0, 8)])


## Arms that hang from a pole on the left, or on the other side of one: what is on them faces its drivers and can be got at, no arm
## goes through another, and a career from before they were moved still fits, whichever of its poles was down.
func _moved_arms() -> void:
	for id: String in ["merrimack", "mesaquieta"]:
		var from := "res://maps/%s/world.json" % id
		if not FileAccess.file_exists(from):
			continue
		var list: Array = JSON.parse_string(FileAccess.get_file_as_string(from)).signals
		var some := list.filter(func(d: Dictionary) -> bool: return d.has("was"))
		var rights := 0
		for d: Dictionary in some:
			var s := SignalSite.new(d, 0.0)
			var v := SiteView.new(s)
			for hi in d.heads.size():
				if d.heads[hi].mount == "arm":
					check(v.head_at[hi].distance_to(_hung(d, d.heads[hi]).origin) < 0.01, "%s: head %d hangs where the checks look for it" % [d.name, hi])
			var lines := []
			for pi in d.poles.size():
				var p: Dictionary = d.poles[pi]
				var foot := Vector3(p.p[0], p.p[1], p.p[2])
				check(p.kind != "mast" or not p.arms.is_empty(), "%s: pole %d is a mast with no arm" % [d.name, pi])
				check(SiteView.lying(p, 1.0).determinant() > 0.9, "%s: pole %d can fall" % [d.name, pi])
				for a: Dictionary in p.arms:
					var dir := Vector3(a.dir[0], 0, a.dir[1])
					# Two streets can have their green together: the heads say which one this arm is for.
					var hangs: Array = d.heads.filter(func(q: Dictionary) -> bool: return q.mount == "arm" and int(q.pole) == pi and p.arms[int(q.arm)] == a)
					check(not hangs.is_empty(), "%s: the arm of phase %d has heads" % [d.name, a.phase])
					if hangs.is_empty():
						continue
					var h := Vector3(hangs[0].h[0], 0, hangs[0].h[1])
					var right := dir.dot(h.cross(Vector3.UP)) > 0.9
					rights += int(right)
					lines.append([pi, foot + dir * 0.3, foot + dir * float(a.len)])
					check(not right or hangs.all(func(q: Dictionary) -> bool: return float(q.u) > 0.6 and float(q.u) < float(a.len)), "%s: the heads are on the arm of phase %d" % [d.name, a.phase])
					if "evp" in p.extras:
						check(d.poles[s.evp[int(a.phase)]].arms.any(func(q: Dictionary) -> bool: return int(q.phase) == int(a.phase)) and v.evp_head(int(a.phase)) >= 0, "%s: the bucket finds the preemption detector of phase %d" % [d.name, a.phase])
					var n := v.poles[pi].find_child("Name%d" % int(a.phase), true, false) as Node3D
					check((n != null) == (a.get("sign") != null), "%s: the street name for phase %d is there" % [d.name, a.phase])
					if n:
						check(n.global_basis.z.dot(h) < -0.99 if n.is_inside_tree() else n.basis.z.dot(h) < -0.99, "%s: those of phase %d can read it" % [d.name, a.phase])
			for i in lines.size():
				for j in i:
					if lines[i][0] != lines[j][0]:
						var c := Geometry3D.get_closest_points_between_segments(lines[i][1], lines[i][2], lines[j][1], lines[j][2])
						check(c[0].distance_to(c[1]) > 0.5, "%s: two arms are clear of each other" % d.name)
			for i in s.sensors.size():
				var q: Dictionary = s.sensors[i]
				check(q.arm < 0 or d.poles[q.pole].arms.size() > q.arm and int(d.poles[q.pole].arms[q.arm].phase) == int(q.phase), "%s: device %d is on the arm of its street" % [d.name, i])
			v.free()
			# As it was: each number that a pole had then, down, and what sees the cars somewhere else.
			for pi in d.poles.size() + 1:
				var now := s.arm_now(pi)
				if now >= d.poles.size():
					continue
				var st := {"site": {"fallen": {pi: {"way": 1.0, "stage": 1}}, "lamps": s.lamps.map(func(l: Dictionary) -> Dictionary: return l.merged({"bad": "dead" if l.section == 0 else ""}, true)),
					"sensors": s.sensors.map(func(q: Dictionary) -> Dictionary: return q.merged({"pole": 40, "arm": 3, "bad": "dirty"}, true))}}
				s.rearm(st)
				check(st.site.fallen.keys() == [now], "%s: pole %d is down as %d" % [d.name, pi, now])
				check(range(s.lamps.size()).all(func(i: int) -> bool: return (st.site.lamps[i].bad == "dead") == (s.pole_of(i) == now)), "%s: what hangs on it is dark, and nothing else" % d.name)
				check(range(s.sensors.size()).all(func(i: int) -> bool: return st.site.sensors[i].pole == s.sensors[i].pole and st.site.sensors[i].bad == "dirty"), "%s: what sees the cars is where it is, and as dirty as it was" % d.name)
		print("%s: %d signals with an arm that has moved, %d arms to the right" % [id, some.size(), rights])
		check(some.size() > 0 and rights > 0, "%s has some" % id)


## Where a signal head is in the world, as SiteView hangs it.
func _hung(d: Dictionary, q: Dictionary) -> Transform3D:
	var fwd := Vector3(q.h[0], 0, q.h[1])
	if q.mount == "span":
		var w: Dictionary = d.spans[int(q.span)]
		var a := Vector3(d.poles[int(w.a)].p[0], d.p[1] + 6.0, d.poles[int(w.a)].p[2])
		var b := Vector3(d.poles[int(w.b)].p[0], d.p[1] + 6.0, d.poles[int(w.b)].p[2])
		return Transform3D(Basis.looking_at(-fwd, Vector3.UP), a.lerp(b, float(q.u) / a.distance_to(b)) - fwd * HeadMounts.around(d, q))
	var p: Dictionary = d.poles[int(q.pole)]
	var foot := Vector3(p.p[0], p.p[1], p.p[2])
	if q.mount == "post":
		var f := HeadMounts.beside(d, q, HeadMounts.thick(d, p, q.y))
		return Transform3D(f.basis, f.origin + foot)
	var a: Dictionary = p.arms[int(q.arm)]
	var y: float = Hardware.swept_y(q.u, a.len, a.y) if d.style == "ornamental" else a.y
	return Transform3D(Basis.looking_at(-fwd, Vector3.UP), foot + Vector3(a.dir[0], 0, a.dir[1]) * float(q.u) + Vector3(0, y, 0) - fwd * 0.30)


## What looks at the cars from a signal on span wire: a small radar may hang on the wire. A camera needs to stand still, so it is on one of
## the poles that carry the wire, and so is the box that listens to the sensors in the road.
func _eyes(d: Dictionary) -> void:
	var s := SignalSite.new(d, 0.0)
	for q: Dictionary in s.sensors:
		if q.type in ["motion", "radar", "advance"]:
			check(q.has("wire") and q.at.y - float(d.p[1]) > 5.4, "%s: %s hangs on the wire, high enough" % [d.name, q.name])
		else:
			var p: Dictionary = d.poles[q.pole]
			check(not q.has("wire") and p.kind == "strain" and Vector2(q.at.x - p.p[0], q.at.z - p.p[2]).length() < 2.0, "%s: %s is on a pole that carries the wire" % [d.name, q.name])


const PIPE := 0.027            # half as thick as the lines that are looked along: just over the pipes, whose skin is all there is of them

## Everything on a span wire is held: from the wire to each head, sign and detector there is no gap anywhere, nor from there to the
## tether where there is one, in what is drawn near by and in what is drawn from afar. In a storm the wires, and what holds on to them,
## go the same way. The same for every flasher over STOP signs. And a head that is taken down leaves nothing on the tether.
func _joints() -> void:
	for id: String in ["merrimack", "mesaquieta"]:
		var from := "res://maps/%s/world.json" % id
		if not FileAccess.file_exists(from):
			continue
		var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(from))
		var n := {"heads": 0, "clusters": 0, "signs": 0, "detectors": 0, "tethers": 0, "flashers": 0}
		var most := [0.0, 0.0]          # the widest gap at rest, and the farthest two things that hold each other come apart
		var bad: Array[String] = []
		for d: Dictionary in map.signals:
			if d.style == "span":
				_joined(d, n, most, bad)
				_eyes(d)
			if PushButtons.desert(d) and d.style != "west":
				_made_over(d)
		for d: Dictionary in map.get("beacons", []):
			var b := Beacon.new(d)
			var v := BeaconView.new(b)
			v.complete()
			var still := [] if not d.has("wire") else _tris(v.get_child(v.hangers.size()).mesh, false)
			for h in v.hangers.size():
				n.flashers += 1
				var at := v.hangers[h].position
				for far: bool in [false, true]:
					var all := _tris(v.hangers[h].get_child(0).mesh, far)
					var faces: Array = d.hangers[h].faces
					var top: float = -float(d.hangers[h].drop) + BeaconView.HALF
					var name_ := "%s, flasher %d%s" % [d.name, h, " from afar" if far else ""]
					if d.has("wire"):
						_held(_column(all, Vector3.ZERO, PIPE), _shifted(still, at), "%s on its wire" % name_, bad)
					for i in b.lamps.size():
						if b.lamps[i].hanger == h:
							var plug: Vector3 = -b.lamps[i].way * (BeaconView.OUT - 0.075) if faces.size() > 1 else Vector3.ZERO
							var gap := _gap(_column(all, plug, PIPE), top - 0.004, top + 0.05)
							most[0] = maxf(most[0], gap)
							if gap > 0.003:
								bad.append("%s: head %d is %.3f m below its pipe" % [name_, i, gap])
					var gap := _gap(_column(all, Vector3.ZERO, PIPE), top + (0.05 if faces.size() > 1 else 0.0), 0.0 if d.has("wire") else -0.105)
					most[0] = maxf(most[0], gap)
					if gap > 0.003:
						bad.append("%s: %.3f m between its heads and the wire" % [name_, gap])
			v.free()
		print("%s: what hangs is joined: %s; widest gap %.4f m, and %.3f m in a storm" % [id, n, most[0], most[1]])
		check(bad.is_empty(), "%s: %d things hang in the air: %s" % [id, bad.size(), bad.slice(0, 8)])
		check(id != "mesaquieta" or n.clusters >= 6, "%s: a few old signals hang on one wire: %s" % [id, n])
		check(n.flashers > 0 and (id != "merrimack" or n.heads > 200 and n.clusters > 5 and n.signs > 0 and n.detectors > 5 and n.tethers > 30), "%s: there is something to look at: %s" % [id, n])


## One of the few old signals of the Southwest: its heads share hangers or frames, its cabinet and its buttons are those of the region, and a
## career from when it had mast arms opens with nothing left of what was wrong with those.
func _made_over(d: Dictionary) -> void:
	var s := SignalSite.new(d, 0.0)
	check(d.cabinet.kind == "rack_west" and d.cabinet.has("service") and s.lefts() != "", "%s has the cabinet of the others, and a save knows what it is" % d.name)
	check(d.heads.any(func(q: Dictionary) -> bool: return HeadMounts.cluster(d, q).size() > 1), "%s: some of its heads are clustered" % d.name)
	check(range(d.peds.size()).all(func(i: int) -> bool: return PushButtons.at(s.id, d, i).up == PushButtons.UP_WEST), "%s: its buttons are as high as the others" % d.name)
	var st := {"site": {"fallen": {9: {"way": 1.0, "stage": 1}}, "turned": {11: 0.4}, "strips": {10: 2}, "sensors": [{"pole": 9, "bad": "aim"}], "stuck_button": {1: "dead"}}, "cab": {"breaker": false, "cards": [{"in": true, "bad": {}}]}, "loops": [[2]], "ctl": {"detectors": [{}], "clock_error": 5}}
	s.refit(st)
	check(st.site == {"stuck_button": {1: "dead"}} and st.cab == {"breaker": false} and not st.has("loops") and st.ctl == {"clock_error": 5}, "%s: what was wrong with its arms is gone, and all else is as it was left: %s" % [d.name, st])


func _joined(d: Dictionary, n: Dictionary, most: Array, bad: Array[String]) -> void:
	var s := SignalSite.new(d, 0.0)
	var v := SiteView.new(s)
	var tied := HeadMounts.tied(s.id)
	for wi in d.spans.size():
		var w := HeadMounts.wire(d, wi)
		var mesh: ArrayMesh = v._kept["wire%d" % wi][1]
		var strung := {}
		for far: bool in [false, true]:
			var by := _by_pivot(mesh, far)
			var things := []                    # [what, where on the wire, its triangles, the columns that have to be whole: [where, from, to]]
			for hi in d.heads.size():
				var q: Dictionary = d.heads[hi]
				if q.mount != "span" or int(q.span) != wi:
					continue
				var group := HeadMounts.cluster(d, q)
				var on := HeadMounts.on_wire(w, q.u)
				var whole := []
				var foot := INF
				for hj: int in group:
					var f := _hung(d, d.heads[hj])
					var up: float = Hardware.layout(d.heads[hj].type)[0].y + Hardware.SECTION / 2.0
					foot = minf(foot, f.origin.y - up)
					whole.append([f * Vector3(0, 0, 0.075), f.origin.y + up - 0.004, f.origin.y + up + 0.05])
					if tied or group.size() > 1:
						whole.append([f * Vector3(0, 0, 0.075), f.origin.y - up - 0.05, f.origin.y - up + 0.004])
				var axis: Vector3 = whole[0][0] if group.size() == 1 else on
				var tie := HeadMounts.tether(w, q.u) + float(d.p[1])
				whole.append([axis, whole[0][1] + 0.1, on.y - 0.04])
				if tied:
					whole.append([axis, tie - 0.03, foot - (0.004 if group.size() == 1 else 0.05)])
				things.append(["head %d" % hi, on, by.get(_key_of(on), []), whole])
				if not far:
					n.heads += 1
					n.clusters += int(group.size() > 1 and group[0] == hi)
			for i in s.sensors.size():
				if s.sensors[i].has("wire") and s.sensors[i].wire[0] == wi:
					var on := HeadMounts.on_wire(w, s.sensors[i].wire[1])
					var tie := HeadMounts.tether(w, s.sensors[i].wire[1]) + float(d.p[1])
					things.append(["detector %d" % i, on, by.get(_key_of(on), []), [[on, tie - 0.03 if tied else s.sensors[i].at.y, on.y]]])
					n.detectors += int(not far)
			for ap: Dictionary in d.approaches:
				var spot := HeadMounts.sign_at(d, ap)
				if spot.is_empty() or spot[0] != wi:
					continue
				var node := v.find_child("Sign%d" % int(ap.leg), true, false) as Node3D
				var tris := _tris(node.get_child(0).mesh, far).map(func(t: PackedVector3Array) -> PackedVector3Array: return node.transform * t)
				var on := HeadMounts.on_wire(w, spot[1])
				var back := node.transform * Vector3(0, 0, -PIPE)
				things.append(["sign %d" % int(ap.leg), on, tris, [[back, HeadMounts.tether(w, spot[1]) + float(d.p[1]) - 0.03, on.y - 0.9]] if tied else [], node])
				n.signs += int(not far)
			for t: Array in things:
				var name_ := "%s, %s%s" % [d.name, t[0], " from afar" if far else ""]
				if t[2].is_empty():
					bad.append(name_ + " is not there")
					continue
				for c: Array in t[3]:
					var gap := _gap(_column(t[2], c[0], PIPE), c[1], c[2])
					most[0] = maxf(most[0], gap)
					if gap > 0.003:
						bad.append("%s: a gap of %.3f m between %.2f and %.2f" % [name_, gap, c[1] - d.p[1], c[2] - d.p[1]])
				# What it holds on to: the wire, and the tether below.
				var line := _column(by[""], t[1], PIPE)
				for low: bool in ([false, true] if tied else [false]):
					var it := line.filter(func(q: Vector2) -> bool: return (q.x < d.p[1] + 5.6) == low)
					_held(_column(t[2], t[1], PIPE), it, "%s on the %s" % [name_, "tether" if low else "wire"], bad)
					if it.is_empty() or far:
						continue
					var p := Vector3(t[1].x, it[0].x, t[1].z)
					var hang: Array = _stamp_of(mesh, t[1]) if t.size() < 5 else _stamp_on(t[4])
					for k in 24:
						var time := k * 25.7
						var way := Vector2.from_angle(k * 0.7)
						var a := Wind.moved(p, t[1], hang[0], hang[1], 1.0, time, way)
						var off := a.distance_to(_line_at(mesh, strung, p, w, time, way))
						most[1] = maxf(most[1], off)
						if off > 0.02:
							bad.append("%s comes %.2f m off the %s in a storm" % [name_, off, "tether" if low else "wire"])
							break
			if tied and not far:
				n.tethers += 1
	# Some of its heads are down, and one hangs crooked: nothing is left of the first below, and the other keeps its hold above.
	var hi: int = d.heads.find_custom(func(q: Dictionary) -> bool: return q.mount == "span")
	var q: Dictionary = d.heads[hi]
	var group := HeadMounts.cluster(d, q)
	var on := HeadMounts.on_wire(HeadMounts.wire(d, int(q.span)), q.u)
	for hj: int in group:
		HeadSwap.damage(s, hj, "tilt", 0)
	for down: bool in [false, true]:
		if down:
			for hj: int in group:
				HeadSwap.unwire(s, hj)
				HeadSwap.lower(s, hj)
		var other := SiteView.new(s, false, v)
		var left: Array = _by_pivot(other._kept["wire%d" % int(q.span)][1], false).get(_key_of(on), [])
		var least := INF
		for t: PackedVector3Array in left:
			least = minf(least, minf(t[0].y, minf(t[1].y, t[2].y)))
		if down and least < d.p[1] + 6.4:
			bad.append("%s: something of a head that is down hangs %.2f m up" % [d.name, least - d.p[1]])
		if not down:
			var f := _hung(d, q)
			var up: float = Hardware.layout(q.type)[0].y + Hardware.SECTION / 2.0
			if _gap(_column(left, f * Vector3(0, 0, 0.075), PIPE), f.origin.y + up + 0.002, f.origin.y + up + 0.1) > 0.003:
				bad.append("%s: a crooked head has come off its pipe" % d.name)
			if tied and group.size() == 1 and least > HeadMounts.tether(HeadMounts.wire(d, int(q.span)), q.u) + d.p[1]:
				bad.append("%s: a crooked head has lost its strap" % d.name)
		other.free()
	v.free()


## The triangles of a mesh, as it is near by or as it is drawn from afar.
func _tris(m: ArrayMesh, far: bool) -> Array:
	return _by_pivot(m, far).values().reduce(func(t: Array, l: Array) -> Array: return t + l, [])


## The same by what they hang from. Under "" is what is strung: each of its corners hangs from another place.
func _by_pivot(m: ArrayMesh, far: bool) -> Dictionary:
	var out := {"": []}
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: Variant = a[Mesh.ARRAY_CUSTOM1]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var simple: Array = RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", [])
		if far and not simple.is_empty():
			var raw: PackedByteArray = simple[0].index_data
			idx = PackedInt32Array()
			var wide := 2 if v.size() <= 65536 else 4
			for k in raw.size() / wide:
				idx.append(raw.decode_u16(k * 2) if wide == 2 else raw.decode_u32(k * 4))
		for k in range(0, idx.size(), 3):
			var key := ""
			if c != null:
				var p := Vector3(c[idx[k] * 4], c[idx[k] * 4 + 1], c[idx[k] * 4 + 2])
				var q := Vector3(c[idx[k + 1] * 4], c[idx[k + 1] * 4 + 1], c[idx[k + 1] * 4 + 2])
				var r := Vector3(c[idx[k + 2] * 4], c[idx[k + 2] * 4 + 1], c[idx[k + 2] * 4 + 2])
				key = _key_of(p) if p == q and q == r else ""
			if not out.has(key):
				out[key] = []
			out[key].append(PackedVector3Array([v[idx[k]], v[idx[k + 1]], v[idx[k + 2]]]))
	return out


func _key_of(p: Vector3) -> String:
	return "%.2f %.2f" % [p.x, p.z]


## What part of an upright line, `r` thick, these go through: [from, to] of each.
func _column(all: Array, at: Vector3, r: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for t: PackedVector3Array in all:
		if minf(t[0].x, minf(t[1].x, t[2].x)) > at.x + r or maxf(t[0].x, maxf(t[1].x, t[2].x)) < at.x - r or minf(t[0].z, minf(t[1].z, t[2].z)) > at.z + r or maxf(t[0].z, maxf(t[1].z, t[2].z)) < at.z - r:
			continue
		var cut := PackedVector3Array(t)
		for p: Plane in [Plane(Vector3.RIGHT, at.x + r), Plane(Vector3.LEFT, r - at.x), Plane(Vector3.BACK, at.z + r), Plane(Vector3.FORWARD, r - at.z)]:
			if not cut.is_empty():
				cut = Geometry3D.clip_polygon(cut, p)
		if cut.is_empty():
			continue
		var y := Vector2(INF, -INF)
		for p in cut:
			y = Vector2(minf(y.x, p.y), maxf(y.y, p.y))
		out.append(y)
	return out


## The same at a place, with the heights from there.
func _shifted(all: Array, at: Vector3) -> Array[Vector2]:
	var out := _column(all, at, PIPE)
	for i in out.size():
		out[i] -= Vector2(at.y, at.y)
	return out


## The widest piece between two heights that none of them covers.
func _gap(column: Array[Vector2], from: float, to: float) -> float:
	column.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var up := from
	var gap := 0.0
	for q in column:
		if q.x > up:
			gap = maxf(gap, minf(q.x, to) - up)
		up = maxf(up, q.y)
		if up >= to:
			return gap
	return maxf(gap, to - up)


## Whether a clamp has hold of a line: what is drawn of the one goes from under the other to over it.
func _held(clamp_: Array[Vector2], line: Array[Vector2], what: String, bad: Array[String]) -> void:
	if line.is_empty() or clamp_.is_empty():
		bad.append(what + ": there is nothing there")
		return
	var at := Vector2(INF, -INF)
	for q in line:
		at = Vector2(minf(at.x, q.x), maxf(at.y, q.y))
	# Of a block that the line runs through only its top and its foot are there to be seen.
	var over := clamp_.any(func(q: Vector2) -> bool: return q.y > at.x - 0.002 and q.x < at.y + 0.07)
	var under := clamp_.any(func(q: Vector2) -> bool: return q.x < at.y + 0.002 and q.y > at.x - 0.07)
	if not (over and under):
		bad.append(what + ": it does not touch it")


## How what hangs from a place swings: [its length, as CUSTOM2].
func _stamp_of(m: ArrayMesh, on: Vector3) -> Array:
	for i in m.get_surface_count():
		var a := m.surface_get_arrays(i)
		var c: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
		var how: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM2]
		for k in range(0, c.size(), 4):
			if _key_of(Vector3(c[k], 0, c[k + 2])) == _key_of(on) and (how[k + 1] > 0.0 or how[k] == 0.0) and c[k + 3] > 0.0:
				return [c[k + 3], Vector4(how[k], how[k + 1], how[k + 2], how[k + 3])]
	return [0.0, Vector4.ZERO]


func _stamp_on(sign_: Node3D) -> Array:
	var h: Vector4 = (sign_.get_child(0) as MeshInstance3D).get_instance_shader_parameter(&"hang")
	return [h.x, Vector4(h.w, h.z, h.y, h.y)]


## Where a place on the wire or the tether is in the wind, between the two rings of corners that are nearest along it.
func _line_at(m: ArrayMesh, rings: Dictionary, p: Vector3, w: Dictionary, time: float, way: Vector2) -> Vector3:
	var along: Vector3 = (w.b - w.a) / w.long
	if rings.is_empty():
		for i in m.get_surface_count():
			var a := m.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var c: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
			var how: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM2]
			for k in v.size():
				var u: float = (v[k] - w.a).dot(along)
				var pivot := Vector3(c[k * 4], c[k * 4 + 1], c[k * 4 + 2])
				if absf((pivot - w.a).dot(along) - u) < 0.002 and (how[k * 4 + 1] == 0.0 or absf(v[k].y - pivot.y) > 1.5 and c[k * 4 + 3] == SiteView.DROP and v[k].y < w.a.y - 3.2):
					var key := [how[k * 4 + 1] > 0.0 or v[k].y < w.a.y - 3.2, roundi(u * 100.0)]
					if not rings.has(key):
						rings[key] = [u, pivot, c[k * 4 + 3], Vector4(how[k * 4], how[k * 4 + 1], how[k * 4 + 2], how[k * 4 + 3])]
	var u: float = (p - w.a).dot(along)
	var low: bool = p.y < w.a.y - 3.2
	var before := []
	var after := []
	for key: Array in rings:
		var r: Array = rings[key]
		if key[0] != low:
			continue
		if r[0] <= u and (before.is_empty() or r[0] > before[0]):
			before = r
		if r[0] >= u and (after.is_empty() or r[0] < after[0]):
			after = r
	if before.is_empty() or after.is_empty():
		return Vector3.INF
	var moved := func(r: Array) -> Vector3:
		var at: Vector3 = p + along * (r[0] - u)
		return Wind.moved(at, r[1], r[2], r[3], 1.0, time, way) - at
	return p + (moved.call(before) as Vector3).lerp(moved.call(after), 0.0 if after[0] - before[0] < 0.001 else (u - before[0]) / (after[0] - before[0]))


## Signals on one wire from corner to corner: some heads share a hanger, each reaches the hub over it, and a career from when
## there was a box of wire on four poles still fits.
func _one_wire(list: Array) -> void:
	var pairs := 0
	var few := list.filter(func(d: Dictionary) -> bool: return d.spans.size() == 1)
	for d: Dictionary in few:
		var s := SignalSite.new(d, 0.0)
		check(s.one_wire() and d.poles.filter(func(p: Dictionary) -> bool: return p.kind == "strain").size() == 2, "%s: one wire, on two poles" % d.name)
		var v := SiteView.new(s)
		for hi in d.heads.size():
			var group := HeadMounts.cluster(d, d.heads[hi])
			check(v.head_at[hi].distance_to(_hung(d, d.heads[hi]).origin) < 0.01, "%s: head %d hangs where the checks look for it" % [d.name, hi])
			pairs += int(group.size() > 1 and group[0] == hi)
			for hj: int in group:
				check(hj == hi or d.heads[hj].leg != d.heads[hi].leg, "%s: two on a hanger look different ways" % d.name)
		v.free()
		var foot: int = d.peds[0].pole
		var st := {"site": {"fallen": {foot + 2: {"way": 1.0, "stage": 1}}, "turned": {3: 0.4}, "sensors": s.sensors.map(func(q: Dictionary) -> Dictionary: return q.merged({"pole": 3}, true))}}
		s.refit(st)
		check(st.site.fallen.keys() == [foot] and st.site.turned == {3: 0.4}, "%s: the same pole is down as before, and the same head turned: %s" % [d.name, st.site.fallen])
		check(range(s.sensors.size()).all(func(i: int) -> bool: return st.site.sensors[i].pole == s.sensors[i].pole), "%s: what sees the cars is on a pole that is there" % d.name)
	# NO TURN ON RED between two heads, at every signal on wires that has it.
	var hung := 0
	for d: Dictionary in list:
		for ap: Dictionary in d.approaches.filter(func(q: Dictionary) -> bool: return q.get("ntor", false)):
			var v := SiteView.new(SignalSite.new(d, 0.0))
			var n := v.find_child("Sign%d" % int(ap.leg), true, false) as Node3D
			check(n != null, "%s: a sign for those %s" % [d.name, ap.bound])
			if n:
				hung += 1
				check(n.basis.z.dot(Vector3(ap.heading[0], 0, ap.heading[1])) < -0.99, "%s: it faces them" % d.name)
				var foot: float = n.position.y - HeadMounts.SIGN_UNDER - HeadMounts.SIGN.y - float(d.p[1])
				check(foot > 17.0 * 0.3048, "%s: it is %.1f ft over the road, and 17 is the least by 2A.15" % [d.name, foot / 0.3048])
			v.free()
	print("signs on wires: %d" % hung)
	print("one wire: %d signals, %d hangers with more than one head" % [few.size(), pairs])
	check(few.is_empty() or pairs >= few.size() * 2, "heads share hangers on them")


## A broken head comes down and a new one goes up where several share a hanger or a frame: the others stay, only its own
## pole or wire is drawn again, and there is no plate and no border for want of room.
func _shared(list: Array) -> void:
	var done := {}
	for d: Dictionary in list:
		var s := SignalSite.new(d, 0.0)
		for hi in d.heads.size():
			var q: Dictionary = d.heads[hi]
			var group: Array = [] if SignalSite.is_bike(q) else HeadMounts.cluster(d, q)
			if group.size() < 2 or done.get([d.name, q.mount], false):
				continue
			done[[d.name, q.mount]] = true
			check(HeadSwap.right(s, hi).plate == "none" and not hi in Strips.bare(s), "%s: no plate for head %d, which shares its place" % [d.name, hi])
			var part: String = "wire%d" % int(q.span) if q.mount == "span" else "pole%d" % int(q.pole)
			var v := SiteView.new(s)
			var new_ := {"type": q.type, "body": "black", "plate": "none", "mount": q.mount}
			var size := _corners(v, part)
			HeadSwap.damage(s, hi, "tilt", 0)
			HeadSwap.unwire(s, hi)
			HeadSwap.lower(s, hi)
			var bare_ := SiteView.new(s, false, v)
			check(_corners(bare_, part) < size and bare_._kept[part][2] != null, "%s: head %d is gone, and the others on its %s are not" % [d.name, hi, q.mount])
			check(bare_._kept.keys().filter(func(k: String) -> bool: return bare_._kept[k][1] != v._kept[k][1]) == [part], "%s: only %s is drawn again" % [d.name, part])
			check(HeadSwap.refuses(s, hi, new_) == "", "%s: the new one goes on its bracket" % d.name)
			HeadSwap.hang(s, hi, new_)
			var full := SiteView.new(s, false, bare_)
			check(_corners(full, part) > _corners(bare_, part) and full.head_at[hi].is_equal_approx(v.head_at[hi]), "%s: the new one hangs in the same place" % d.name)
			v.free()
			bare_.free()
			full.free()
			HeadSwap.settle(s)
			s.fresh.clear()
	print("signals whose heads share a hanger or a frame: %d" % done.size())
	check(done.size() > 0, "there are some")


func _corners(v: SiteView, part: String) -> int:
	var n := 0
	var m: Mesh = v._kept[part][1]
	for i in m.get_surface_count():
		n += m.surface_get_array_len(i)
	return n


## Whether the line from `a` to `b` goes through an upright block of HeadMounts.
func _through(a: Vector3, b: Vector3, box: Array) -> bool:
	var u: Vector2 = box[1]
	var lo := 0.0
	var hi := 1.0
	for k: Array in [[Vector2(a.x, a.z).dot(u) - box[0].dot(u), Vector2(b.x - a.x, b.z - a.z).dot(u), -box[2].x, box[2].x],
			[Vector2(a.x, a.z).dot(u.orthogonal()) - box[0].dot(u.orthogonal()), Vector2(b.x - a.x, b.z - a.z).dot(u.orthogonal()), -box[2].y, box[2].y],
			[a.y, b.y - a.y, box[3], box[4]]]:
		if absf(k[1]) < 1e-9:
			if k[0] < k[2] or k[0] > k[3]:
				return false
			continue
		var s: float = (k[2] - k[0]) / k[1]
		var t: float = (k[3] - k[0]) / k[1]
		lo = maxf(lo, minf(s, t))
		hi = minf(hi, maxf(s, t))
	return lo < hi


## How many triangles a kit has near by, and from farther off.
func _sizes(kit: Dictionary) -> Vector2i:
	var out := Vector2i.ZERO
	for q: Array in Hardware.surfaces(kit):
		var n: int = q[1][Mesh.ARRAY_INDEX].size() / 3
		out += Vector2i(n, n if q[2].is_empty() else q[3])
	return out


## What pedestrian heads hang on. Each kind by itself: it reaches from the pole to the head, whichever way that looks. And
## at every signal of the maps that are here: nothing on a pole is in anything's way there, and each head is as high and
## looks the same way as the map says.
func _mounts() -> void:
	for style: String in ["black", "ornamental", "west", "span"]:
		for kind: String in ["left", "right", "front", "far", "clamp_l", "clamp_r", "top"]:
			for face: Array in [[0.0, 1.0], [-1.0, 0.0], [0.6, -0.8]]:
				var p := {"kind": "strain" if style == "span" else "mast", "arms": [{"len": 9.0}], "h": 7.4}
				var d := {"style": style, "peds": [{"face": face, "pole": 0}], "heads": [], "poles": [p]}
				var f := HeadMounts._frame(d, p, 0, kind)
				var r := HeadMounts.thick(d, p, HeadMounts.UP)
				for tee: bool in [false, true]:
					var kit := {}
					Hardware.ped_mount(kit, {"kind": kind, "frame": f}, {"arms": "yellow", "steel": "galv", "banded": true, "tee": tee}, r)
					var what := "%s %s%s" % [style, kind, " with tees" if tee else ""]
					for tail: String in ["+", "-", ""]:
						if not kit.has("yellow" + tail) or (kind.begins_with("clamp") and tail != ""):
							continue
						var m := Hardware.commit({"yellow": kit["yellow" + tail]})
						sound(what, m, true)
						var near_pole := 9.0
						var near_head := 9.0
						for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
							near_pole = minf(near_pole, Vector2(v.x, v.z).length() - r)
							# The box is 218 mm up and down from its middle, and 228 to the sides.
							var q := (f.affine_inverse() * v).abs()
							near_head = minf(near_head, maxf(q.x - 0.228, q.y - 0.218))
						check(near_pole < 0.0, "%s: it reaches the pole, not %.3f from it" % [what, near_pole])
						check(near_head < 0.0, "%s: it reaches the head, not %.3f from it" % [what, near_head])
					if face == [0.0, 1.0] and style == "black":
						print("mount %-18s %s triangles near by and far off" % [what.trim_prefix("black "), _sizes(kit)])
	var maps := 0
	for id: String in DirAccess.get_directories_at("res://maps"):
		var from := "res://maps/%s/world.json" % id
		if not FileAccess.file_exists(from):
			continue
		maps += 1
		var of := {}
		var sites := {}
		var wrong := []
		var least := 99.0
		var frames := {}
		for d: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(from)).signals:
			var s := SignalSite.new(d, 36000.0)
			var seen := {}
			for pi in d.poles.size():
				var held: Array = HeadMounts.on(s.id, d, pi, s.sensors.any(func(q: Dictionary) -> bool: return q.pole == pi))
				if held != HeadMounts.on(s.id, d, pi, s.sensors.any(func(q: Dictionary) -> bool: return q.pole == pi)):
					wrong.append("%s changes" % d.name)
				if HeadMounts.framed(d, pi):
					frames[d.name] = frames.get(d.name, 0) + 1
				var blocks := []
				for q: Dictionary in d.heads:
					if q.mount == "post" and int(q.pole) == pi:
						blocks.append(HeadMounts._signal(d, q, HeadMounts.thick(d, d.poles[pi], q.y)))
				for m: Dictionary in held:
					var q: Dictionary = d.peds[m.pj]
					var f: Transform3D = m.frame
					var kind: String = str(m.kind).get_slice("_", 0)
					of[kind] = of.get(kind, 0) + 1
					seen[kind] = true
					var low := (f.origin.y - HeadMounts.LOW) / 0.3048
					least = minf(least, low)
					if low < 7.0 or low > 10.0:
						wrong.append("%s: a head %.1f ft up" % [d.name, low])
					if absf(f.origin.y - HeadMounts.UP) > 0.001 or (-f.basis.z).dot(Vector3(q.face[0], 0, q.face[1])) < 0.9999:
						wrong.append("%s: a head that looks another way" % d.name)
					# No farther aside than it takes to clear the pole.
					if absf(f.origin.dot(f.basis.x)) > 0.56 or f.origin.dot(-f.basis.z) > 0.50:
						wrong.append("%s: a head far off its pole" % d.name)
					var mine := HeadMounts.boxes_of(d, d.poles[pi], m.pj, m.kind)
					if blocks.any(func(o: Array) -> bool: return HeadMounts.meets(mine, o)):
						wrong.append("%s: a head in the way of another, %s" % [d.name, m.kind])
					blocks.append(mine)
					var p: Dictionary = d.poles[pi]
					if m.kind != "top" and Vector2(mine[0][0].x, mine[0][0].y).length() - (0.24 if kind in ["left", "right", "clamp"] else 0.12) < HeadMounts.thick(d, p, HeadMounts.UP) - 0.01:
						wrong.append("%s: a head in its pole, %s" % [d.name, m.kind])
			for k: String in seen:
				sites[k] = sites.get(k, 0) + 1
		print("%s: pedestrian heads %s, signals that have some %s, the lowest %.1f ft up" % [id, of, sites, least])
		print("%s: signal heads on one frame at the top of a post: %s" % [id, frames])
		check(wrong.is_empty(), "%s: %d heads hang badly: %s" % [id, wrong.size(), wrong.slice(0, 6)])
		check(["left", "right", "front", "clamp", "top"].all(func(k: String) -> bool: return sites.get(k, 0) > 10 or (k == "left" and id == "mesaquieta")), "%s has every way to hang one: %s" % [id, sites])
	check(maps > 0, "there is a map to look at")


func _limb() -> void:
	var kit := {}
	PowerModels.limb(kit)
	var n := 0
	var b := AABB()
	for key: String in kit:
		(kit[key] as SurfaceTool).generate_normals()
		var m: ArrayMesh = kit[key].commit()
		n += sound("limb, " + key, m, key == "leaf")
		b = m.get_aabb() if b.size == Vector3.ZERO else b.merge(m.get_aabb())
	print("limb     %6d triangles, %s" % [n, b])
	check(n < 16000, "the limb has %d triangles" % n)
	check(b.size.x > 3.8 and b.size.x < 5.6 and b.size.y < 2.8 and b.size.z < 2.8, "the limb is as large as it was: %s" % b.size)


# ---------------------------------------------------------------- shops

func _walls() -> void:
	for trade: String in HighWalls.PLACES:
		for q: Array in HighWalls.PLACES[trade]:
			check(str(q[3]).get_slice(":", 0) in HighWalls.MINE + ["flag"], "%s: there is a piece called %s" % [trade, q[3]])
		var p := Premises.Place.new()
		p.id = "test_" + trade
		p.d = {"origin": [0.0, 0.0, 0.0], "size": [60.0, 60.0], "plan": "base_" + trade}
		p.map = JSON.parse_string(FileAccess.get_file_as_string("res://data/life/sites/base_%s.json" % trade))
		p.root = Node3D.new()
		add_child(p.root)
		p.builder = MapBuilder.new(p.root, FireSystem.new())
		p.builder.indoors = Node3D.new()
		p.root.add_child(p.builder.indoors)
		var s := Stage.new(p)
		await load(BaseDress.TRADES[trade]).new().fit(s)
		var before := s._todo.size()
		HighWalls.fit(s)
		var base: Dictionary = p.map.base
		var room := AABB(Vector3(base.shop[0], 0, base.shop[1]), Vector3(base.shop[2] - base.shop[0], base.tall, base.shop[3] - base.shop[1]))
		var boxes := []
		for i in s._todo.size():
			var q: Array = s._todo[i]
			if q[1] is StockKit:
				boxes.append([q[0], (q[2] as Transform3D) * Stock.piece(q[0]).whole().get_aabb(), i >= before])
		for q: Dictionary in p.map.props:
			var b: Array = q.box
			boxes.append([q.model, AABB(Vector3(b[0], b[1], b[2]), Vector3(b[3] - b[0], b[4] - b[1], b[5] - b[2])).abs(), false])
		# There are signs of life safety to be seen.
		for q: Dictionary in p.map.devices:
			if q.face != "down":
				boxes.append(["a device", AABB(Vector3(q.at[0], q.at[1], q.at[2]) - Vector3.ONE * 0.18, Vector3.ONE * 0.36), false])
		var tris := 0
		for i in boxes.size():
			var a: Array = boxes[i]
			if not a[2]:
				continue
			tris += Stock.piece(a[0]).v.size() / 3
			var b: AABB = a[1]
			if not str(a[0]).ends_with(":out"):
				check(room.grow(-0.10).encloses(b), "%s: %s is inside the shop: %s" % [trade, a[0], b])
				check(b.position.y > 2.2, "%s: %s hangs above people: %.2f" % [trade, a[0], b.position.y])
			for j in boxes.size():
				if j == i or (boxes[j][2] and j < i):
					continue
				var c: AABB = boxes[j][1]
				var both := b.intersection(c).size
				if minf(both.x, minf(both.y, both.z)) > 0.015:
					check(false, "%s: %s is in the place of %s: %s, %s" % [trade, a[0], boxes[j][0], b, c])
		print("%-8s %6d triangles high on the walls, %d pieces" % [trade, tris, s._todo.size() - before])
		check(tris < 60000, "%s: %d triangles on the walls" % [trade, tris])
		p.root.free()
	for name_: String in ["clerestory:2.0:0.72", "duct:8.0", "conduit:8.0:3", "vinyl:ONE|TWO:#c8501e:4.0:1.0", "pennants:4.0", "clock", "shop_name:SHOP:#1f2a33:3.0", "tally:87", "lanes_board:2.0", "louver", "pegboard:2.4:wrenches", "pegboard:2.4:pipe", "pegboard:2.4:climbing", "high_shelf:2.6:heads", "high_shelf:2.6:cones", "high_shelf:2.6:insulators", "high_shelf:2.6:couplings", "high_shelf:2.6:coax", "high_shelf:2.6:cans", "long_tools:hotsticks", "long_tools:rakes", "long_tools:shovels"]:
		var m := Stock.piece(name_).whole()
		print("  %-28s %6d" % [name_, sound(name_, m, true)])
		check(m.get_aabb().end.z < 0.012, "%s does not go into its wall: %.3f" % [name_, m.get_aabb().end.z])


# ---------------------------------------------------------------- the front page

func _title() -> void:
	for wide: float in [1.245, 1.0, 1.65]:
		for way: float in [0.0, 1.1, 2.9, -2.0]:
			for far: float in [27.0, 34.0, 45.0]:
				var ahead := Vector3(-sin(way), 0, -cos(way))
				var v := TitleView.new(null, null)
				var at := Vector3(100, 5, -40)
				var post := at + ahead * far - ahead.cross(Vector3.UP) * 5.0
				for back: float in TitleView.BACK:
					for side: float in TitleView.SIDE:
						v.frame(at, ahead, post, back, side, wide, func(_a: Vector3, _b: Vector3) -> bool: return true)
				var eye := v.at(0.0).affine_inverse()
				for q: Array in [["truck", at + Vector3.UP * 1.2], ["signal", post + Vector3.UP * 5.5]]:
					var c: Vector3 = eye * (q[1] as Vector3)
					var x := c.x / -c.z / wide
					check(c.z < -8.0 and x > 0.05 and x < 0.80, "the %s is right of the menu: %.2f (%.2f %.1f %.0f)" % [q[0], x, wide, way, far])


# ---------------------------------------------------------------- in the city

## Every road sign has its face in the one picture and is one mesh of it, and none is lettered by another font.
func _signs() -> void:
	var t := SignBoard.table()
	var im := (load(SignBoard.PICTURE) as Texture2D).get_size()
	check(im == Vector2(t.size[0], t.size[1]), "the table is of this picture: %s" % im)
	for code: String in t.faces:
		var r := SignBoard.cell(code)
		check(Rect2(0, 0, 1, 1).encloses(r) and r.has_area(), "%s is inside the picture" % code)
		var m := SignBoard.sign_mesh(code)
		sound("the sign " + code, m)
		var s := SignBoard.size_of(code)
		if not t.faces[code].has("turn"):
			check(absf(m.get_aabb().size.x - s.x) < 0.004 and absf(m.get_aabb().size.y - s.y) < 0.004, "%s is as large as the manual has it: %s" % [code, m.get_aabb().size])
	# What the jobs of the trades put up, and what stands in the shops.
	for list: Dictionary in [WorkZone.CODES, SignArt.CODES, Stock.CODES]:
		for k: String in list:
			check(SignBoard.has(list[k]), "%s (%s) has a face" % [k, list[k]])
	var root := Node3D.new()
	add_child(root)
	for k: String in WorkZone.CODES:
		root.add_child(WorkZone.sign_(k))
	for k: String in ["cross", "walk"]:
		root.add_child(ZoneModels.thing(k))
	root.add_child(ZoneModels.paddle())
	root.add_child(PoliceFigure.sign_())
	root.add_child(StormModels.closed_sign())
	root.add_child(RoadSign.face())
	root.add_child(RoadSign.wreck())
	SignArt.blade(root, "N Commercial St")
	SignArt.lit_plate(root, SignArt.spec("Main St", 12))
	SignArt.crossbuck(root)
	StopArt.stop(root, {"t": "Main St at Elm St", "n": 7, "r": ["1", "12"]})
	StopArt.lane(root)
	StopArt.lane_ends(root)
	StopArt.covered(root)
	for way: String in ["L", "R", ""]:
		StopArt.detour(root, way)
	_lettered(root, "signs of the trades")
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.material_override in [SignBoard.material(), SignBoard.material(true)]:
			sound("a board of the trades", m.mesh, true)
	root.free()
	# A long name keeps inside its blade.
	for name_: String in ["Elm St", "Daniel Webster Hwy", "E Northwestern Mountain View Pkwy"]:
		var on := Node3D.new()
		var w := SignArt.blade(on, name_)
		var box: AABB = (on.get_child(0) as MeshInstance3D).mesh.get_aabb()
		check(absf(box.size.x - w) < 0.004 and w < 2.8, "%s fits its blade of %.2f m: %.2f" % [name_, w, box.size.x])
		on.free()


## No label with a font of its own on them, and at least one board.
func _lettered(root: Node, what: String) -> void:
	var labels := root.find_children("*", "Label3D", true, false)
	check(labels.is_empty(), "no font beside the road's on the %s: %s" % [what, labels.map(func(l: Label3D) -> String: return l.text)])
	var boards := root.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.material_override in [SignBoard.material(), SignBoard.material(true)])
	check(not boards.is_empty(), "%s: they are boards" % what)


## Every sign that a built map has, on all the maps that are here.
func _map_signs(world: World) -> void:
	for id in DirAccess.get_directories_at("res://maps"):
		var dir := "res://maps/%s/chunks" % id
		var seen := {}
		var names := {}
		for f in DirAccess.get_files_at(dir):
			var pack := PackFile.open(FileAccess.get_file_as_bytes(dir.path_join(f)))
			for l: Dictionary in pack.head.get("labels", []):
				if l.k == "street":
					names[l.t] = l
				elif l.k != "shop":
					seen["%s %s %s %s" % [l.k, l.t if l.k in ["speed", "sign", "bike"] else "", l.get("d", ""), l.get("size", "")]] = l
		print("%s: %d kinds of sign, %d names of streets" % [id, seen.size(), names.size()])
		for k: String in seen:
			var l: Dictionary = seen[k]
			var code: String = "R2-1:%s%s" % [l.t, " %d" % l.size if l.has("size") else ""] if l.k == "speed" else SignArt.code_of(l) if l.k == "sign" else SignArt.CODES.get(l.t, l.t) if l.k == "bike" else "R1-3P"
			if not (code == "R15-1" or SignBoard.has(code)):
				check(false, "%s: %s has a face" % [id, code])
				continue
			var n: Node3D = world._label(l)
			_lettered(n, "%s: %s" % [id, k])
			n.free()
		var letters: Dictionary = SignBoard.table().letters.D
		for name_: String in names:
			var q: Dictionary = names[name_]
			var need := SignArt._wide(q.t, q.c * SignArt.INCH, q.s) + 1.5 * float(q.c) * SignArt.INCH
			check(need < q.w + 0.004, "%s: %s fits its plate: %.2f of %.2f m" % [id, name_, need, q.w])
			for ch in name_:
				if not letters.has(ch):
					check(false, "%s: the road's letters have the %s of %s" % [id, ch, name_])


func _city() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var game: Game = null
	while game == null or not game.ready_:
		await get_tree().process_frame
		for n in main.get_children():
			if n is Game:
				game = n
	var clear := 0
	var eye_at := Vector3.ZERO
	var list := game.signals.sites.filter(func(s: SignalSite) -> bool: return s.d.district == "downtown" and s.d.style != "span")
	for i in 6:
		var s: SignalSite = list[i * list.size() / 6]
		await game.settle(s.at)
		var v := TitleView.new(game, s)
		eye_at = v.eye
		var eye := v.at(0.0).affine_inverse()
		var c: Vector3 = eye * (game.truck.global_position + Vector3.UP * 1.2)
		print("%-34s score %6.2f, truck %.1f m off at %.2f, %.2f above the eye" % [s.d.name, v.score, c.length(), c.x / -c.z, c.y / -c.z])
		clear += 1 if v.score < 30.0 else 0
	check(clear >= 4, "the front page has a clear view at most signals: %d of 6" % clear)
	_far_trees(main.world)
	_map_signs(main.world)
	var space := game.truck.get_world_3d().direct_space_state
	check(not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye_at, eye_at + Vector3.DOWN * 30.0, 3)).is_empty(), "what is in the way can be felt: the road is")
	# The lights round the last of them. (What a MultiMesh holds cannot be read back without a window.)
	var grid: PowerGrid = main.world.grid
	var close: LightCloseup = main.world.find_children("*", "LightCloseup", false, false)[0]
	close.set_process(false)
	var near := grid.lights_near(game.truck.global_position, 60.0)
	check(not near.is_empty(), "there are lights near a downtown signal")
	for i: int in near.slice(0, 5):
		var at := grid.light_at(i)
		var plain := grid.head_node(i)
		print("light %d: %s, head %d, looks to %s" % [i, at, grid.head(i), grid.light_front(i)])
		check(plain != null, "light %d has its plain head" % i)
		if plain == null:
			continue
		close.look(at + Vector3(0, 0, 2))
		check(close._on.has(i), "light %d is seen in detail from near by" % i)
		var size := close._on.size()
		close.look(at + Vector3(0, 0, 2))
		check(close._on.size() == size, "nothing changes while nothing moves")
		close.look(at + Vector3(0, 900, 0))
		check(close._on.is_empty(), "nothing is left in detail far away")
	main.queue_free()
	await get_tree().process_frame


## The trees of a square take their simpler look all at once, and never while one of them is close by. The engine measures to the
## middle of them all.
func _far_trees(world: World) -> void:
	var row := PackedFloat32Array()
	for x: float in [-90.0, -80.0, 90.0]:
		var one := PackedFloat32Array()
		one.resize(16)
		one[3] = x
		row.append_array(one)
	check(is_equal_approx(World.spread(row), 90.0) and World.spread(PackedFloat32Array()) == 0.0, "how far a square's trees reach from their middle")
	var least: float = World.TREES_PLAINER[clampi(GameState.g_detail, 0, 2)]
	var seen := 0
	var wide := 0
	var early := 0
	var gaps := 0
	for m: MultiMeshInstance3D in world.find_children("*", "MultiMeshInstance3D", true, false):
		var name_: Variant = world._prefabs.find_key(m.multimesh.mesh)
		if not (name_ is String and name_.begins_with("tree_") and m.has_meta("far")):
			continue
		seen += 1
		early += int(m.visibility_range_end < least)
		wide += int(m.visibility_range_end > least + 40.0)
		var off: MultiMeshInstance3D = null
		for o: MultiMeshInstance3D in m.get_parent().find_children("*", "MultiMeshInstance3D", false, false):
			if o != m and o.multimesh == m.get_meta("far") and o.visibility_range_begin > 0.0:
				off = o
		gaps += int(off == null or off.visibility_range_begin >= m.visibility_range_end)
	check(seen > 20 and early == 0 and wide > seen / 2 and gaps == 0, "no tree near by loses its leaves: %d groups, %d too early, %d reach out, %d with a gap" % [seen, early, wide, gaps])
	# Several kinds of pole share one simpler model far off: the right one of them goes when a pole is taken away, and comes back.
	# With no window the engine keeps no places of a batch: there only the numbers are looked at.
	var drawn := DisplayServer.get_name() != "headless"
	var shared := 0
	var wrong := 0
	for m: MultiMeshInstance3D in world.find_children("pole_*", "MultiMeshInstance3D", true, false):
		if shared >= 12 or int(m.get_meta("first", 0)) == 0:
			continue
		shared += 1
		var data: PackedFloat32Array = m.get_meta("data")
		var all: MultiMesh = m.get_meta("far")
		var n := int(m.get_meta("first"))
		wrong += int((all.get_meta("data") as PackedFloat32Array).slice(n * 16, n * 16 + data.size()) != data)
		if drawn:
			var at := Vector3(data[3], data[7], data[11])
			var low := func() -> int: return range(all.instance_count).filter(func(i: int) -> bool: return all.get_instance_transform(i).basis.get_scale().x < 0.01).size()
			var before: int = low.call()
			World._hide(m, at, false)
			wrong += int(all.get_instance_transform(n).basis.get_scale().x > 0.01 or low.call() != before + 1)
			World._hide(m, at, true)
			wrong += int(low.call() != before)
	check(shared > 0 and wrong == 0, "a pole that is taken away goes from far off too: %d looked at, %d wrong" % [shared, wrong])


## The medium-duty cab that several of the city's trucks can stand on: its size, its cost, and that a road truck takes it.
func _duty_cab() -> void:
	var c := DutyCab.cab()
	var n := func(m: Mesh) -> int: return m.get_faces().size() / 3
	var all := c[0].get_aabb().merge(c[1].get_aabb())
	check(c.size() == 3 and n.call(c[0]) > 500 and n.call(c[1]) > 10 and n.call(c[2]) > 50, "duty cab: a skin, its glass and a room inside")
	check(absf(all.position.z - DutyCab.NOSE) < 0.25 and all.end.y > DutyCab.ROOF - 0.05 and all.end.y < DutyCab.ROOF + 0.6 and all.size.x > 2.0 and all.size.x < 3.1, "duty cab: a real size: %s" % all)
	check(n.call(c[0]) + n.call(c[1]) + n.call(c[2]) < 30000, "duty cab: %d triangles near by" % (n.call(c[0]) + n.call(c[1]) + n.call(c[2])))
	check(DutyCab.cab()[0] == c[0], "duty cab: made once for all trucks")
	check(DutyCab.lamps().size() >= 3, "duty cab: lamps by their kind: %s" % [DutyCab.lamps().keys()])
	# The trucks that stand on it share the one cab, and another player's game makes the parts of it for itself.
	check(RoadModels.cab()[0] == TowModels.cab()[0] and RoadModels.cab()[0] != c[0], "duty cab: one for all that bring their own paint")
	var show := Show.new()
	for m: Mesh in RoadModels.names():
		var name_ := show.key(m)
		check(name_.begins_with("@duty:") and Show.by_name(name_) == m, "duty cab: %s goes by its name, and is not sent" % name_)
	var s := Solid.new()
	DutyCab.far(s, 3.4)
	var far: Mesh = s.mesh()
	check(n.call(far) < 1000, "duty cab: %d triangles far away" % n.call(far))
	var f := Solid.new()
	DutyCab.frame(f, 3.4, 2.75)
	check(n.call(f.mesh()) > 50, "duty cab: a frame to put a body on")
	print("  duty cab: %d triangles near, %d far, %s" % [n.call(c[0]) + n.call(c[1]) + n.call(c[2]), n.call(far), all.size])
	# The trucks with the most on them: what they cost by the eye and down the street, and that a lit board is seen there.
	var had := GameState.truck
	for t: RoadTruck in [RoadTruck.make(), ZoneTruck.make()]:
		add_child(t)
		t.set_process(false)
		t._process(0.0)
		check(n.call(RoadModels.far(t.kind)) < 1000, "%s truck: %d triangles in its plain shape" % [t.kind, n.call(RoadModels.far(t.kind))])
		var close := _drawn(t, 5.0)
		var away := _drawn(t, 80.0)
		check(close <= 70, "%s truck: %d draws near by" % [t.kind, close])
		check(away <= 3, "%s truck: %d draws far away" % [t.kind, away])
		t.mode = "left"
		t._blink = 0.0
		t._process(0.0)
		var lit := _drawn(t, 80.0)
		check(lit > away, "%s truck: its arrow is seen from far away: %d draws" % [t.kind, lit])
		t.mode = "off"
		t._process(0.0)
		check(_drawn(t, 80.0) == away, "%s truck: and is not drawn there when it is off" % t.kind)
		for k: String in t.holds():
			t.out(k, true, 1)
		check(_drawn(t, 80.0) == away, "%s truck: nor what is put back in its racks" % t.kind)
		print("  %s truck: %d draws near, %d far, %d with its arrow lit" % [t.kind, close, away, lit])
		t.free()
	# The plow and the two tow trucks have parts that move, so a few shapes each.
	for t: Truck in [PlowTruck.make(), TowTruck.make("flatbed"), TowTruck.make("wrecker")]:
		add_child(t)
		t.set_process(false)
		t._process(0.0)
		var what: String = t.sort if t is TowTruck else t.kind
		var plain: Array = [PlowModels.far(), PlowModels.far("far_blade"), PlowModels.far("far_wing")] if t is PlowTruck else [TowModels.far(what), TowModels.far("bed" if what == "flatbed" else "boom")]
		var sum := 0
		for m: Mesh in plain:
			sum += n.call(m)
		check(sum < 1000, "%s truck: %d triangles in its plain shapes" % [what, sum])
		var close := _drawn(t, 5.0)
		var away := _drawn(t, 80.0)
		check(close <= 80 and away <= plain.size(), "%s truck: %d draws near by, %d far away" % [what, close, away])
		t._glow("left", 4.5)
		check(_drawn(t, 80.0) == away + t._burns.left.size(), "%s truck: a lamp that burns is seen from far away" % what)
		t._glow("left", 0.0)
		check(_drawn(t, 80.0) == away, "%s truck: and one that is off is not" % what)
		print("  %s truck: %d draws near, %d far, %d triangles there" % [what, close, away, sum])
		t.free()
	GameState.truck = had


## Nothing of a vehicle's outside may lie over the floor and the console inside it.
func _floors() -> void:
	for kind: String in CabKit.KINDS:
		var q: Dictionary = CabKit.KINDS[kind]
		if not q.has("floor"):
			continue
		var e: Vector3 = q.eye
		var over := PackedStringArray()
		for part: Array in Vehicles.surfaces(kind):
			var v: PackedVector3Array = part[1][Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = part[1][Mesh.ARRAY_INDEX] if part[1][Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for i in range(0, ix.size(), 3):
				for x: float in [e.x, 0.05, -e.x]:
					var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(x, e.y - 0.35, e.z - 0.37), Vector3.DOWN, v[ix[i]], v[ix[i + 1]], v[ix[i + 2]])
					if hit != null and (hit as Vector3).y > float(q.floor):
						over.append("%s at %.2f" % [part[0], hit.y])
		check(over.is_empty(), "%s: nothing of its outside covers the floor of its cab: %s" % [kind, over])


## On the machines with a steering wheel its rim must not hide the screen from whoever sits there, and from the paver's
## seat there must be road to see beside the truck that feeds it.
func _desks() -> void:
	for kind: String in ["broom", "roller", "mill", "paver"]:
		var eye: Vector3 = (Rig.SPEC[kind][6] as Vector3) + Vector3(0, 1.66, 0)
		var on := RigStation.screen(kind)
		var hid := 0
		if RigStation.AT[kind][4]:
			for x: float in [-0.09, 0.0, 0.09]:
				for y: float in [-0.06, 0.0, 0.06]:
					var to := on * Vector3(x, y, 0)
					for k in 48:
						var p := RigStation.rim(kind) * Vector3(cos(TAU * k / 48.0) * 0.19, sin(TAU * k / 48.0) * 0.19, 0)
						if Geometry3D.get_closest_point_to_segment(p, eye, to).distance_to(p) < 0.016:
							hid += 1
		var see := (eye - on.origin).normalized().dot(on.basis.z)
		check(hid == 0 and see > 0.7, "%s: its screen is in plain view from the seat (%d in the way, %.2f)" % [kind, hid, see])
	# The crack sealer's kettle stays within what somebody points at, but for its tongue and its flue.
	var k := RigModels.mesh("kettle").get_aabb()
	check(k.end.z < 1.4 and k.size.x < 2.0 and k.position.y > -0.03 and k.position.y < 0.03, "the kettle stands on its wheels: %s" % k)
	check(RigBodies.hand(70.0) > RigBodies.hand(388.0) and absf(RigBodies.hand(900.0) - RigBodies.hand(500.0)) < 0.001, "and its thermometer goes round with the heat")
	var side := RigModels.mesh("dump_bed").get_aabb().end.x
	var at: Vector3 = Rig.SPEC.paver[6]
	check(at.x > side - 0.3 and at.y + 1.66 > 3.0, "the paver's driver looks along the side of the truck: %.2f of %.2f" % [at.x, side])


## How many draws a thing takes for an eye this far from it.
static func _drawn(on: Node, away: float) -> int:
	var sum := 0
	for c in on.get_children():
		if c is Node3D and not c.visible:
			continue
		sum += _drawn(c, away)
		if not c is GeometryInstance3D or c is GPUParticles3D or away < c.visibility_range_begin or c.visibility_range_end > 0.0 and away > c.visibility_range_end:
			continue
		if c is MeshInstance3D and c.mesh:
			sum += c.mesh.get_surface_count()
		elif c is MultiMeshInstance3D:
			sum += c.multimesh.mesh.get_surface_count()
		elif c is Label3D:
			sum += 1
	return sum


## What hangs on a span wire swings: a degree or two on a calm day, much in a storm and never too far, less with a tether, and
## the same whenever it is the same time. All of it hangs from where it is fixed, at rest it is where it always was, and it
## costs no draw of its own.
func _wind() -> void:
	var most := func(weather: int, freely: float) -> float:
		var far := 0.0
		for i in 12000:
			far = maxf(far, rad_to_deg(Wind.tilt(Vector3(120, 0, -40), 2.1, freely, 0.37, Wind.strength(weather, 0.0), i * 0.05).length()))
		return far
	var by := [SkyDome.CLEAR, SkyDome.CLOUDY, SkyDome.RAIN, SkyDome.STORM].map(func(w: int) -> float: return most.call(w, 1.0))
	print("the most a head on a wire leans: clear %.1f, cloudy %.1f, rain %.1f, storm %.1f degrees; in a storm with a tether %.1f" % (by + [most.call(SkyDome.STORM, Wind.TIED)]))
	check(by[0] > 1.0 and by[0] < 3.0 and by[1] < 4.0 and by[2] > 1.5 * by[1] and by[3] > 1.8 * by[2] and by[3] > 11.0 and by[3] < 16.0, "it swings with the weather: %s" % [by])
	check(most.call(SkyDome.STORM, Wind.TIED) < 0.45 * by[3], "a tether holds it")
	for p: float in [0.0, 0.4]:
		var a := Wind.tilt(Vector3(9, 0, 4), 1.9, 1.0, p, 1.0, 0.0)
		check(a.distance_to(Wind.tilt(Vector3(9, 0, 4), 1.9, 1.0, p, 1.0, Wind.AGAIN)) < 0.001, "after ten minutes it goes on without a jump")
	var steady := GameState.steady_view
	GameState.steady_view = true
	check(Wind.strength(SkyDome.STORM, 0.0) <= Wind.CALM, "hardly at all for whoever wants a steady view")
	GameState.steady_view = steady
	var sky := SkyDome.new()
	add_child(sky)
	sky.set_process(false)
	sky.wind.set_process(false)
	var tried := 0
	var tethers := 0
	var from := "res://maps/merrimack/world.json"
	var everyone: Array = JSON.parse_string(FileAccess.get_file_as_string(from)).signals if FileAccess.file_exists(from) else []
	var list := everyone.filter(func(d: Dictionary) -> bool: return d.style == "span")
	for d: Dictionary in list.slice(0, 6):
		var made := []
		for on: bool in [false, true]:
			Wind.on = on
			var v := SiteView.new(SignalSite.new(d, 0.0))
			add_child(v)
			made.append(v)
		var pair := made.map(func(v: SiteView) -> Array: return v.find_children("*", "MeshInstance3D", true, false))
		check(pair[0].size() == pair[1].size(), "%s: as many meshes when it swings: %d, %d" % [d.name, pair[0].size(), pair[1].size()])
		for i in mini(pair[0].size(), pair[1].size()):
			var a: Mesh = pair[0][i].mesh
			var b: Mesh = pair[1][i].mesh
			check(a.get_surface_count() == b.get_surface_count() and a.get_aabb().is_equal_approx(b.get_aabb()), "%s: the same draws, and at rest the same place" % d.name)
			if not pair[1][i].is_in_group(Wind.GROUP) or not b is ArrayMesh:
				continue
			for k in b.get_surface_count():
				if pair[1][i].material_override == null:
					check((b.surface_get_material(k) as ShaderMaterial).shader.resource_path.ends_with("hung.gdshader"), "%s: what hangs is drawn as what swings" % d.name)
				var of: Array = b.surface_get_arrays(k)
				var n: int = of[Mesh.ARRAY_VERTEX].size()
				check(of[Mesh.ARRAY_CUSTOM1] != null and of[Mesh.ARRAY_CUSTOM1].size() == n * 4 and of[Mesh.ARRAY_CUSTOM2].size() == n * 4, "%s: each corner knows from where" % d.name)
				if of[Mesh.ARRAY_CUSTOM1] == null:
					continue
				var off := 0.0
				var tied := false
				for c in n:
					var p := Vector3(of[Mesh.ARRAY_CUSTOM1][c * 4], of[Mesh.ARRAY_CUSTOM1][c * 4 + 1], of[Mesh.ARRAY_CUSTOM1][c * 4 + 2])
					off = maxf(off, p.distance_to(of[Mesh.ARRAY_VERTEX][c]))
					var free: float = of[Mesh.ARRAY_CUSTOM2][c * 4 + 1]
					tied = tied or free > 0.0 and free < 0.9
				check(off < 3.8, "%s: nothing hangs from anywhere but over it: %.1f m" % [d.name, off])
				tethers += int(tied and pair[1][i].material_override != null)
		# Somebody comes up to a head, and goes down again.
		var v: SiteView = made[1]
		var hi: int = d.heads.find_custom(func(q: Dictionary) -> bool: return q.mount == "span")
		var held := func() -> int: return get_tree().get_nodes_in_group(Wind.GROUP).filter(func(m: Node) -> bool: return v.is_ancestor_of(m) and m.get_meta(&"held", 0.0) > 0.99).size()
		# With the signs on its wire, two meshes each.
		var signs: int = 2 * d.approaches.filter(func(ap: Dictionary) -> bool: return HeadMounts.sign_at(d, ap).slice(0, 1) == [int(d.heads[hi].span)]).size()
		for near: bool in [false, true, false]:
			Wind.people.assign([v.head_at[hi] - Vector3(0, 1.4, 0.9)] if near else [v.head_at[hi] - Vector3(0, 6.0, 0)])
			for i in 40:
				sky.wind._hold(0.06)
			check(held.call() == (2 + signs if near else 0), "%s: what is worked on hangs still, and the rest swings: %d" % [d.name, held.call()])
		# It is drawn again when a head has been aimed, and only that wire. The rest is taken over, and all is as if made anew.
		v.site.turned[hi] = 0.4
		var again := SiteView.new(v.site, false, v)
		var anew := SiteView.new(v.site)
		var other: Array = again._kept.keys().filter(func(k: String) -> bool: return again._kept[k][1] != v._kept[k][1])
		check(other == ["wire%d" % int(d.heads[hi].span)], "%s: one head aimed, and only its wire is drawn again: %s" % [d.name, other])
		for k: String in anew._kept:
			for i: int in [1, 2]:
				var p: Mesh = again._kept[k][i]
				var q: Mesh = anew._kept[k][i]
				check((p == null) == (q == null) and (p == null or range(p.get_surface_count()).all(func(n: int) -> bool: return p.surface_get_arrays(n)[Mesh.ARRAY_VERTEX] == q.surface_get_arrays(n)[Mesh.ARRAY_VERTEX])), "%s, %s: what was taken over is what would be made" % [d.name, k])
		# What is behind its lenses is not in what was taken over: a lamp that fails or is changed shows all the same.
		var lamp: int = v.site.head_lamps[hi][0]
		for what: String in ["part", "changed"]:
			v.site.lamps[lamp].bad = "part" if what == "part" else ""
			if what == "changed":
				v.site.leds[lamp] = true
			var next_ := SiteView.new(v.site, false, again)
			check(next_._kept.keys().all(func(k: String) -> bool: return next_._kept[k][1] == again._kept[k][1]), "%s: nothing is drawn again for a lamp" % d.name)
			var told: PackedFloat32Array = next_._mat.get_shader_parameter("kind")
			check(told[lamp] == LampKind.code(v.site, lamp, GameState.reduce_flashing) and (what == "part" or int(told[lamp]) == LampKind.NEW), "%s: its lens knows of a lamp that is %s" % [d.name, what])
			next_.free()
		again.free()
		anew.free()
		tried += 1
		for q: SiteView in made:
			q.free()
	_one_wire(list)
	_shared(everyone)
	# Something else that hangs, with one call.
	var one := Node3D.new()
	add_child(one)
	one.position = Vector3(5, 7, 5)
	var kit := {}
	Hardware.box(kit, "galv", Transform3D(Basis.IDENTITY, Vector3(0, -1, 0)), Vector3(0.1, 0.1, 0.1))
	Hardware.box(kit, "yellow", Transform3D(Basis.IDENTITY, Vector3(0, -1.3, 0)), Vector3(0.1, 0.1, 0.1))
	var body := MeshInstance3D.new()
	body.mesh = Hardware.commit(kit)
	var glass := MeshInstance3D.new()
	glass.mesh = QuadMesh.new()
	glass.material_override = Hardware.lenses_of()
	one.add_child(body)
	one.add_child(glass)
	Wind.swing(one, 1.3, 77, PackedVector3Array([Vector3(5, 5.7, 5)]))
	check(range(2).all(func(i: int) -> bool: return (body.get_surface_override_material(i) as ShaderMaterial).shader.resource_path.ends_with("hung.gdshader")) and (glass.material_override as ShaderMaterial).shader.resource_path.ends_with("lens_hung.gdshader"), "one call hangs a thing with its lenses")
	check(body.get_instance_shader_parameter(&"hang").x > 1.2 and glass.get_instance_shader_parameter(&"hang") == body.get_instance_shader_parameter(&"hang"), "and all of it swings as one")
	one.free()
	Wind.people.clear()
	sky.free()
	print("wind: %d signals on span wires, %d wires of them with a tether" % [tried, tethers])
	check(tried > 0, "there are some to try")
