extends Node3D
## Pictures of the tow trucks, the city bus and the metro as those who work with them see them, on one sheet for each part:
##   godot --path game res://scenes/ride_shots.tscn -- --test --quality=2 [--studio=tow,wrecker,tools,bus,aboard,stop,train,cab] [--hour=22]
## They land in .tmp/a as ride_<part>.jpg, and what each thing costs is printed. --big=1 keeps every picture by itself as well.

const TILE := Vector2i(800, 450)

var cam := Camera3D.new()
var sky := SkyDome.new()
var _pics: Array[Image] = []


func _ready() -> void:
	get_window().size = Vector2i(1600, 900)
	Mats.setup()
	RenderingServer.global_shader_parameter_set("detail", 2.0)
	add_child(sky)
	sky.hour = float(GameState.args.get("hour", "15.0"))
	sky.settle()
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	g.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.105, 0.105, 0.11)
	m.roughness = 0.93
	g.material_override = m
	add_child(g)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	sb.add_child(cs)
	add_child(sb)
	cam.near = 0.03
	cam.attributes = sky.lens
	add_child(cam)
	cam.current = true
	GameState.player = Player.new()
	for part: String in String(GameState.args.get("studio", "tow,wrecker,tools,bus,aboard,stop,train,cab")).split(","):
		_pics.clear()
		await call("_" + part)
		_save(part)
	GameState.player.free()
	GameState.player = null
	get_tree().quit()


func shoot(name_: String, from: Vector3, to: Vector3, fov := 50.0, wait := 30) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	for i in wait:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var pic := get_viewport().get_texture().get_image()
	pic.convert(Image.FORMAT_RGB8)
	if GameState.args.has("big"):
		pic.save_jpg("res://../.tmp/a/ride_%s.jpg" % name_, 0.92)
	pic.resize(TILE.x, TILE.y, Image.INTERPOLATE_LANCZOS)
	_pics.append(pic)


func _save(part: String) -> void:
	if _pics.is_empty():
		return
	var big := Image.create(TILE.x * 2, TILE.y * ceili(_pics.size() / 2.0), false, Image.FORMAT_RGB8)
	for i in _pics.size():
		big.blit_rect(_pics[i], Rect2i(Vector2i.ZERO, TILE), Vector2i(i % 2, i / 2) * TILE)
	big.save_jpg("res://../.tmp/a/ride_%s.jpg" % part, 0.9)


## Triangles and draws of all that is seen of it from this near, and of what is there from `far` on.
func _count(name_: String, n: Node, far := 100.0) -> void:
	var out := []
	var less := 0
	for d: float in [1.0, far]:
		var tris := 0
		var draws := 0
		var bytes := 0
		var had := {}
		for g: Node in [n] + n.find_children("*", "GeometryInstance3D", true, false):
			var mi := g as GeometryInstance3D
			if mi == null or not mi.is_visible_in_tree() or mi.visibility_range_begin > d or mi.visibility_range_end > 0.0 and mi.visibility_range_end < d:
				continue
			var mesh: Mesh = mi.mesh if mi is MeshInstance3D else (mi.multimesh.mesh if mi is MultiMeshInstance3D and mi.multimesh else null)
			if mesh == null:
				draws += 1 if mi is Label3D else 0
				continue
			draws += mesh.get_surface_count()
			for s in mesh.get_surface_count():
				var a := mesh.surface_get_arrays(s)
				var lods: Array = RenderingServer.mesh_get_surface(mesh.get_rid(), s).get("lods", [])
				var all: int = (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
				if d == 1.0:
					less += all if lods.is_empty() else lods[-1].index_data.size() / (4 if a[Mesh.ARRAY_VERTEX].size() > 65535 else 2) / 3
				tris += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
				if not had.has(mesh):
					bytes += a[Mesh.ARRAY_VERTEX].size() * 32
			had[mesh] = true
		out.append("%d triangles, %d draws, %.1f MB" % [tris, draws, bytes / 1048576.0])
	print("%s: near %s; %d triangles as soon as the small things are too small to see; at %d m %s" % [name_, out[0], less, int(far), out[1]])


func _truck(sort: String) -> TowTruck:
	var t := TowTruck.make(sort)
	add_child(t)
	t.set_physics_process(false)
	_count(sort, t)
	return t


func _seat(t: Truck, eye: Vector3, name_: String) -> void:
	for q: Array in [["ahead", 0.0, -0.10, 75.0], ["dash", -0.10, -0.52, 60.0], ["left", 1.15, -0.12, 75.0], ["right", -0.95, -0.22, 75.0]]:
		var b := Basis(Vector3.UP, q[1]) * Basis(Vector3.RIGHT, q[2])
		await shoot("%s_%s" % [name_, q[0]], t.to_global(eye), t.to_global(eye) - b.z, q[3])


func _tow() -> void:
	var t := _truck("flatbed")
	await shoot("tow_side", Vector3(-6.4, 2.3, 5.6), Vector3(0, 1.1, 0.8), 45.0)
	await shoot("tow_lockers", Vector3(3.0, 1.75, 1.3), Vector3(0.8, 0.85, 0.6), 60.0)
	await shoot("tow_levers", Vector3(2.35, 1.72, 3.5), Vector3(0.95, 0.92, 3.4), 40.0)
	await shoot("tow_back", Vector3(-1.9, 1.7, 7.4), Vector3(0, 0.75, 4.5), 50.0)
	await shoot("tow_winch", Vector3(-1.5, 2.6, 1.2), Vector3(0.0, 1.45, -0.7), 50.0)
	await shoot("tow_deck", Vector3(-2.1, 2.3, 5.9), Vector3(0.1, 1.1, 2.4), 55.0)
	t.slide = TowTruck.FAR
	t.tilt = 13.0
	t.up = 0.12
	t.reach_ = 1.0
	t._arms.visible = true
	t._pose()
	await shoot("tow_down", Vector3(-5.2, 1.9, 9.2), Vector3(0, 0.8, 4.4), 50.0)
	await shoot("tow_lift", Vector3(2.6, 1.3, 7.2), Vector3(0, 0.3, 5.4), 50.0)
	await _seat(t, TrashModels.places(TowTruck.P).eye, "tow_cab")
	t.free()


func _wrecker() -> void:
	var t := _truck("wrecker")
	await shoot("wreck_side", Vector3(-6.2, 2.6, 5.8), Vector3(0, 1.3, 0.8), 45.0)
	await shoot("wreck_back", Vector3(2.3, 2.4, 6.6), Vector3(0, 1.4, 2.2), 50.0)
	await shoot("wreck_doors", Vector3(3.1, 1.7, 1.0), Vector3(1.1, 1.3, 0.8), 60.0)
	await shoot("wreck_mast", Vector3(-1.9, 2.8, 1.9), Vector3(0, 1.7, 0.4), 50.0)
	t.free()


func _tools() -> void:
	var all := TowModels.TOOLS + ["hook"]
	var n := Node3D.new()
	add_child(n)
	for i in all.size():
		var mi := MeshInstance3D.new()
		mi.mesh = TowModels.tool(all[i]) if all[i] != "hook" else TowModels.hook()
		n.add_child(mi)
		mi.position = Vector3(0, 0.12 if all[i] in ["hook", "broom"] else 0.0, 0.0)
		_count(all[i], mi)
		mi.visible = false
	for i in all.size():
		var mi := n.get_child(i) as MeshInstance3D
		mi.visible = true
		var box := mi.transform * mi.mesh.get_aabb()
		var c := box.get_center()
		await shoot("tool_" + all[i], c + Vector3(-0.62, 0.55, -1.0).normalized() * box.size.length() * 1.5, c, 38.0, 12)
		mi.visible = false
	n.free()


func _bus() -> void:
	var b := CityBus.make("forty", 212)
	add_child(b)
	b.set_physics_process(false)
	b.rig.sign_("12", "Lowell Street", "Mill Street")
	_count("bus", b)
	await shoot("bus_front", Vector3(4.6, 2.0, -10.6), Vector3(0.3, 1.5, -4.4), 45.0)
	await shoot("bus_door", Vector3(3.6, 1.7, -6.0), Vector3(1.1, 1.35, -4.8), 60.0)
	await shoot("bus_back", Vector3(-4.6, 2.2, 10.4), Vector3(0, 1.5, 4.8), 45.0)
	await shoot("bus_side", Vector3(-7.0, 1.8, -1.0), Vector3(0, 1.4, -0.4), 60.0)
	b.driver = GameState.player if GameState.args.has("mirrors") else null
	b.show_text("Route 12\nLowell Street\n2 min late")
	await _seat(b, b.rig.eye(), "bus_cab")
	b.free()


func _aboard() -> void:
	var b := CityBus.make("forty", 212)
	add_child(b)
	b.set_physics_process(false)
	b.rig.sign_("12", "Lowell Street", "Mill Street")
	b.sys.front = 1.0
	b.sys.rear = 1.0
	b.rig.pose(b.sys)
	b.rig.night(true, true, 1.0)
	await shoot("aboard_step", Vector3(1.5, 1.95, -5.0), Vector3(-0.3, 1.2, -5.05), 70.0)
	await shoot("aboard_box", Vector3(0.45, 1.85, -4.1), Vector3(-0.30, 1.25, -5.3), 65.0)
	await shoot("aboard_aisle", Vector3(0.0, 2.0, -3.6), Vector3(0.0, 1.35, 2.0), 75.0)
	await shoot("aboard_seats", Vector3(0.35, 1.75, -1.5), Vector3(-0.85, 0.9, 0.2), 65.0)
	await shoot("aboard_rear", Vector3(-0.35, 1.9, 0.2), Vector3(1.1, 1.2, 1.7), 70.0)
	await shoot("aboard_back", Vector3(0.0, 2.1, 5.0), Vector3(0.0, 1.4, 0.0), 75.0)
	b.sys.ramp = 1.0
	b.sys.kneel = 1.0
	b.rig.pose(b.sys)
	await shoot("aboard_ramp", Vector3(3.9, 1.7, -7.0), Vector3(1.6, 0.5, -5.1), 50.0)
	b.free()


func _stop() -> void:
	var home := Maps.playing
	for id: String in ["merrimack", "mesaquieta"]:
		if not Maps.has(id):
			continue
		Maps.playing = id
		var n := Node3D.new()
		add_child(n)
		for q: Array in [["shelter", Vector3.ZERO], ["bin", Vector3(-3.0, 0, -0.4)], ["bench", Vector3(6.0, 0, 0)]]:
			var mi := MeshInstance3D.new()
			mi.mesh = StopShape.of(q[0])
			mi.position = q[1]
			n.add_child(mi)
			_count(id + " " + q[0], mi)
		_count(id + " shelter far off", _as_node(n, StopShape.of("shelter", true)))
		var flag := Node3D.new()
		n.add_child(flag)
		flag.position = Vector3(4.2, StopArt.UP, -2.0)
		flag.rotation.y = -PI / 2.0
		StopArt.stop(flag, {"t": StopShape.lines(Maps.here()).stops[0].name, "r": StopShape.lines(Maps.here()).stops[0].routes, "n": 0})
		_count(id + " flag", flag)
		await shoot("stop_front_" + id, Vector3(2.4, 1.65, -4.6), Vector3(-0.1, 1.25, 0), 50.0)
		await shoot("stop_seat_" + id, Vector3(0.4, 1.6, -1.6), Vector3(-0.8, 0.8, 0.4), 65.0)
		await shoot("stop_map_" + id, Vector3(1.0, 1.5, -1.0), Vector3(1.05, 1.36, 0.5), 60.0)
		await shoot("stop_back_" + id, Vector3(-3.6, 2.0, 3.6), Vector3(0, 1.4, 0), 50.0)
		await shoot("stop_bench_" + id, Vector3(4.9, 1.5, -1.9), Vector3(6.0, 0.4, 0), 50.0)
		await shoot("stop_bin_" + id, Vector3(-2.4, 1.5, -2.0), Vector3(-3.0, 0.55, -0.4), 45.0)
		await shoot("stop_flag_" + id, Vector3(2.0, 1.65, -2.9), Vector3(4.2, 1.9, -2.0), 60.0)
		await shoot("stop_times_" + id, Vector3(3.3, 1.5, -2.1), Vector3(4.2, 1.4, -2.0), 45.0)
		n.free()
	Maps.playing = home


func _as_node(at: Node3D, m: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position.y = -50.0
	at.add_child(mi)
	return mi


func _metro() -> Metro:
	var map := Maps.find(GameState.map_id)
	var m := Metro.new()
	m.set_process(false)
	m.net = MetroNet.open(map.dir)
	m.sim = MetroSim.make(m.net)
	m.sim.populate(12.0 * 3600.0)
	return m


func _carriage(m: Metro) -> MetroCars:
	var t: MetroTrain = m.sim.trains[0]
	for q in m.sim.trains:
		if q.path.roofed(q.x) and q.path.roofed(maxf(0.0, q.tail())):
			t = q
			break
	var c := MetroCars.make(t, Color(str(m.net.lines[t.line].color)).srgb_to_linear(), m)
	add_child(c)
	c.show_(0.0, 0.3)
	return c


## Seen from `from` to `to`, both in a car's own space.
func _in(c: Node3D, name_: String, from: Vector3, to: Vector3, fov := 65.0) -> void:
	await shoot(name_, c.global_transform * from, c.global_transform * to, fov, 40)


func _train() -> void:
	var m := _metro()
	var c := _carriage(m)
	_count("train", c, 40.0)
	sky.under = 1.0
	var f := MetroCars.FLOOR
	await _in(c.cars[1], "train_seats", Vector3(0.0, f + 1.62, 3.2), Vector3(-0.9, f + 0.8, 0.4), 70.0)
	await _in(c.cars[1], "train_aisle", Vector3(0.1, f + 1.65, 7.6), Vector3(0.0, f + 1.2, -2.0), 70.0)
	await _in(c.cars[1], "train_door", Vector3(-0.6, f + 1.62, 0.9), Vector3(1.4, f + 1.3, 0.0), 70.0)
	c.train.doors = [0.0, 1.0]
	c.show_(0.0, 0.3)
	await _in(c.cars[1], "train_open", Vector3(3.3, f + 1.6, 2.2), Vector3(0.6, f + 1.0, 0.0), 60.0)
	sky.under = 0.0
	await _in(c.cars[0], "train_nose", Vector3(4.4, 2.6, -14.0), Vector3(0.3, 2.0, -8.0), 45.0)
	await _in(c.cars[0], "train_side", Vector3(5.6, 2.4, -7.0), Vector3(1.0, 2.0, -1.0), 55.0)
	c.free()
	m.free()


func _cab() -> void:
	var m := _metro()
	var c := _carriage(m)
	var d := c.cab(0)
	_count("cab", d)
	sky.under = 1.0
	for i in 20:
		d.live(0.1)
	d.show_()
	var e := MetroCab.EYE
	for q: Array in [["ahead", 0.0, -0.12, 75.0], ["dash", 0.0, -0.62, 60.0], ["left", 0.75, -0.35, 65.0], ["right", -0.65, -0.35, 65.0], ["side", -1.4, -0.05, 75.0], ["door", 3.6, -0.15, 75.0]]:
		var b := Basis(Vector3.UP, q[1]) * Basis(Vector3.RIGHT, q[2])
		await _in(c.cars[0], "cab_" + str(q[0]), e, e - b.z, q[3])
	c.free()
	m.free()
