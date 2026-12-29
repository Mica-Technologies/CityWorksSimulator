extends Node3D
## Shipping containers, without a window:
##   godot --headless --path game res://scenes/containers_test.tscn -- --test [--map=mesaquieta]
## Their numbers are right and belong to nobody, the map and the game say the same of them, each shape faces outward and stays
## within its size, and those beside the eye are drawn in full and given back.

var fails := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	_numbers()
	_older()
	_shapes()
	await _city()
	print("containers: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails else 0)


func _numbers() -> void:
	# The example of the standard itself.
	check(Containers.check("CSQU", 305438) == 3, "the check digit of the standard's own example")
	var codes := {}
	for o: Dictionary in Containers.book().owners:
		check((o.code as String).length() == 4 and not (o.code as String)[3] in "UJZ", "%s cannot be a real owner's code" % o.code)
		codes[o.code] = true
		for p: String in o.paints:
			check(Containers.book().paints.has(p), "%s has a paint called %s" % [o.code, p])
	check(codes.size() == 16, "sixteen owners, each with a code of its own")
	var c := Containers.color("sky", 6, 999999, 13)
	var t := Containers.told(c)
	check(t.owner == 6 and t.number == 999999 and t.flags == 13 and t.check == Containers.check("MGTQ", 999999), "what is packed into a color comes out again: %s" % t)


## A map from before they had numbers still opens, and its containers lie as they did.
func _older() -> void:
	var was := Transform3D(Basis(Vector3.UP, 0.4), Vector3(10, 2, 30))
	var b := was.basis
	var d := PackedFloat32Array([b.x.x, b.y.x, b.z.x, 10, b.x.y, b.y.y, b.z.y, 2, b.x.z, b.y.z, b.z.z, 30, 0.2, 0.1, 0.05, 1.0])
	d = Containers.fit(d)
	var now := World._placed(d, 0)
	var t := Containers.told(Color(d[12], d[13], d[14], d[15]))
	check(absf(now.basis.z.dot(b.x)) > 0.999 and now.basis.y.is_equal_approx(b.y) and now.basis.determinant() > 0.99, "one of an older map lies along the same line")
	check(t.number >= 100000 and t.owner >= 8 and t.check == Containers.check(Containers.book().owners[t.owner].code, t.number), "and has got a number: %s" % t)
	check(Containers.fit(d) == d, "once only")


func _shapes() -> void:
	var most := [30, 260, 4200]
	for level in 3:
		var a := ContainerShape.of(level).surface_get_arrays(0)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var wrong := 0
		for i in range(0, ix.size(), 3):
			var f := (p[ix[i + 2]] - p[ix[i]]).cross(p[ix[i + 1]] - p[ix[i]])
			if f.dot(n[ix[i]]) < 0.0:
				wrong += 1
		check(wrong == 0, "shape %d: every face looks out, %d do not" % [level, wrong])
		var box := AABB(p[0], Vector3.ZERO)
		for q in p:
			box = box.expand(q)
		check(box.size.x < 2.46 and box.size.y < 2.63 and box.size.z < 12.28, "shape %d is the size of a container: %s" % [level, box])
		check(ix.size() / 3 < most[level], "shape %d has %d triangles" % [level, ix.size() / 3])
		print("  shape %d: %d triangles" % [level, ix.size() / 3])


func _city() -> void:
	var world := World.new()
	add_child(world)
	world.setup(Maps.find(GameState.map_id))
	if world.containers == null:
		print("  no containers on this map")
		return
	world.process_mode = Node.PROCESS_MODE_DISABLED
	var from := Vector3.INF
	var many := 0
	for f in DirAccess.get_files_at(world.info.dir.path_join("chunks")):
		var at := f.get_basename().split("_")
		var data: PackedFloat32Array = world._file(Vector2i(int(at[0]), int(at[1]))).instances().get("container", PackedFloat32Array())
		many += data.size() / 16
		if data.size() > 0 and from == Vector3.INF:
			from = World._placed(data, 0) * Vector3(-4.0, 1.7, 0.0)
		for i in range(0, data.size(), 16):
			var c := Color(data[i + 12], data[i + 13], data[i + 14], data[i + 15])
			var t := Containers.told(c)
			if t.owner > 15 or t.check != Containers.check(Containers.book().owners[t.owner].code, t.number):
				check(false, "in %s the map gives %s" % [f, t])
				break
	check(many > 30, "there are %d on the map" % many)
	world.focus = from
	world.refresh()
	var until := Time.get_ticks_msec() + 60000
	while not world.in_place(from, 25.0) and Time.get_ticks_msec() < until:
		world._process(0.05)
		await get_tree().process_frame
	check(world.in_place(from, 25.0), "the squares round them are there")
	var was := GameState.g_detail
	for level in 3:
		GameState.g_detail = level
		world.containers.look(from)
		var n := world.containers._on.size()
		check(n == 0 if level == 0 else (n > 0 and n <= Containers.MOST[level]), "at detail %d %d are drawn in full" % [level, n])
		check(world.containers._mm.instance_count == n, "and all of them in one draw")
	world.containers.look(from + Vector3(0, 400, 0))
	check(world.containers._on.is_empty() and not (world.containers.get_child(0) as Node3D).visible, "from far off none is")
	GameState.g_detail = was
