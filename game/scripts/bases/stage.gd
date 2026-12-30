class_name Stage
extends RefCounted
## One building being fitted out. Everything is put down in the plan's own coordinates. A zone is one mesh; what
## stands in the way of people and vehicles is added with `solid`.

var place: Premises.Place
var root: Node3D
var k: StockKit                     # what is being drawn into
var mat: ShaderMaterial
var body: StaticBody3D
var draws := 0
var points := 0
var live := true
var stood := []                     # [name, where it stands on the plan, its size]: for the test of the yards
var rigs := []                      # {node, kind, x, z, out}: what stands in the bays and may leave
var screens := []                   # [SubViewport, what is drawn in it, the material of its glass]
var _zones := []                    # [name, kit, indoors, reach]
var _fence := []
var _since := 0
var longest := [0, ""]              # the longest stretch of work between two pictures: microseconds, and at what
var _todo := []                     # pieces still to be made: [name, kit, where] or [name, MeshInstance3D]


func _init(p: Premises.Place) -> void:
	place = p
	root = p.root
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/stock.gdshader")
	mat.set_shader_parameter("live", 1.0)
	SignBoard.share(mat, "signs")
	body = StaticBody3D.new()
	body.name = "Stock"
	body.position = p.at(0, 0, 0)
	body.collision_layer = 2
	# People's floor plan is baked from this group.
	body.add_to_group("mountable")
	root.add_child(body)
	_since = Time.get_ticks_usec()


func main() -> Node:
	return root.get_parent().get_parent()


## What follows is drawn into this mesh, seen from up to `reach` metres.
func zone(name: String, indoors: bool, reach: float) -> StockKit:
	for z: Array in _zones:
		if z[0] == name:
			k = z[1]
			return k
	k = StockKit.new()
	k.rng.seed = hash(name)
	_zones.append([name, k, indoors, reach])
	return k


## Shapes that follow stand at (x, y, z), turned by yaw degrees. At 0 their front looks to -z.
func put(x: float, z: float, yaw := 0.0, y := 0.0) -> StockKit:
	k.at = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z))
	return k


func stamp(name: String, x: float, z: float, yaw := 0.0, y := 0.0) -> void:
	# It is made later, one piece at a time, so that the picture does not stand still.
	put(x, z, yaw, y)
	_todo.append([name, k, k.at])


## A piece with its own collision: half its width and depth, and its height.
func stand(name: String, x: float, z: float, yaw: float, size: Vector3, y := 0.0) -> void:
	stamp(name, x, z, yaw, y)
	block(x, z, yaw, size, y)
	stood.append([name, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y, z)), size])


## A 20 ft shipping container used as a store, its doors at -Z: its paint by the names in data/containers.json, its number and
## whose it was. The same shape as those in the city's yards.
func container(x: float, z: float, yaw: float, paint: String, number: int, owner_ := 0) -> void:
	var size := Vector3(2.44, 2.6, 6.06)
	var n := Containers.one(Containers.color(paint, owner_, number, Containers.SHORT | Containers.NAMED))
	n.name = "Container"
	n.position = place.at(x, 0, z)
	n.rotation.y = deg_to_rad(yaw)
	root.add_child(n)
	draws += 1
	block(x, z, yaw, size)
	stood.append(["container", Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, 0, z)), size])


func block(x: float, z: float, yaw: float, size: Vector3, y := 0.0) -> void:
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	s.shape = b
	s.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(x, y + size.y / 2.0, z))
	body.add_child(s)


## People walk round this and nothing else meets it: for what has a shape of its own already.
func detour(x: float, z: float, yaw: float, size: Vector3) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = 1 << 12
	b.collision_mask = 0
	b.add_to_group("mountable")
	b.position = place.at(x, size.y / 2.0, z)
	b.rotation.y = deg_to_rad(yaw)
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	root.add_child(b)


func solid(x0: float, z0: float, x1: float, z1: float, h: float, y := 0.0) -> void:
	block((x0 + x1) / 2.0, (z0 + z1) / 2.0, 0.0, Vector3(absf(x1 - x0), h, absf(z1 - z0)), y)


## Chain link between posts, along points of the plan.
func fence(pts: Array, h := 2.1, gate := false) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var far := a.distance_to(b)
		var n := maxi(1, roundi(far / 3.0))
		k.at = Transform3D.IDENTITY
		for j in n + 1:
			var p := a.lerp(b, float(j) / n)
			var r := 0.036 if j in [0, n] else 0.026
			k.cyl("galv", Vector3(p.x, 0, p.y), r, h + 0.06, 8)
			k.ball("galv", Vector3(p.x, h + 0.06, p.y), r * 1.15, 0.8, 8)
		k.rod("galv", Vector3(a.x, h, a.y), Vector3(b.x, h, b.y), 0.02, 6)
		if gate:
			k.rod("galv", Vector3(a.x, 0.12, a.y), Vector3(b.x, 0.12, b.y), 0.024, 6)
			k.rod("galv", Vector3(a.x, 0.12, a.y), Vector3(b.x, h, b.y), 0.012, 6)
		_fence.append([a, b, h])
		var mid := (a + b) / 2.0
		block(mid.x, mid.y, rad_to_deg(-(b - a).angle()), Vector3(far, h, 0.08))


## A lamp on an outside wall at (x, z), lit at night. It looks the way yaw says.
func lamp(x: float, z: float, y: float, yaw: float) -> void:
	put(x, z, yaw, y)
	k.box("dark", Vector3(-0.17, -0.10, -0.32), Vector3(0.17, 0.12, -0.10), 0.02)
	k.box("collar", Vector3(-0.14, -0.105, -0.30), Vector3(0.14, -0.098, -0.14), 0.0)
	var holder := World.street_lamps()
	var l := SpotLight3D.new()
	l.position = place.at(0, 0, 0) + k.at * Vector3(0, -0.12, -0.35)
	l.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(yaw), 0)
	l.spot_range = 22.0
	l.spot_angle = 68.0
	l.spot_angle_attenuation = 0.6
	l.light_energy = 14.0
	l.light_color = Color(1.0, 0.90, 0.76)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 120.0
	l.distance_fade_length = 40.0
	holder.add_child(l)
	root.add_child(holder)
	k.at = Transform3D.IDENTITY


## Gives the picture its share while a building goes up beside the player. False: the building is gone.
func breathe() -> bool:
	Boot.breathe()
	if place.builder.patient and Time.get_ticks_usec() - _since > 3500:
		await root.get_tree().process_frame
		_since = Time.get_ticks_usec()
	return is_instance_valid(root) and not root.is_queued_for_deletion()


func _note(from: int, what: String) -> void:
	var took := Time.get_ticks_usec() - from
	if took > longest[0]:
		longest = [took, what]


func finish() -> void:
	for q: Array in _todo:
		var from := Time.get_ticks_usec()
		var made := Stock.piece(q[0])
		if q[1] is StockKit:
			var kit: StockKit = q[1]
			kit.at = Transform3D.IDENTITY
			kit.stamp(made, q[2])
		elif is_instance_valid(q[1]):
			var it := await _light(q[0], made)
			if not is_instance_valid(root):
				return
			if is_instance_valid(q[1]):
				(q[1] as MeshInstance3D).mesh = it
			points += made.v.size()
		_note(from, q[0])
		if not await breathe():
			return
	_todo.clear()
	for z: Array in _zones:
		var kit: StockKit = z[1]
		if kit.v.is_empty():
			continue
		points += kit.v.size()
		var from := Time.get_ticks_usec()
		var made := add(kit.whole(), z[2], z[3], z[0])
		# From across the street all of a shop is one piece: it gets simpler versions as well, when there is time.
		Plain.lighten(made.mesh, [kit.arrays()])
		if z[0] == HighWalls.ZONE:
			made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_note(from, z[0])
		await breathe()
		if not is_instance_valid(root):
			return
	if not _fence.is_empty():
		_wire()


static var _lit := {}               # piece: its mesh with simpler versions for a distance, one for all who have it

## Worked out beside the game: a fire engine takes longer than a picture may.
func _light(name: String, made: StockKit) -> ArrayMesh:
	if not _lit.has(name):
		var got := []
		var from := made.arrays()
		var task := WorkerThreadPool.add_task(func() -> void: got.append(Plain.lighter([[from, null, ""]])))
		while place.builder.patient and not WorkerThreadPool.is_task_completed(task) and is_instance_valid(root):
			await (Engine.get_main_loop() as SceneTree).process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		_lit[name] = got[0]
	return _lit[name]


func add(m: Mesh, indoors: bool, reach: float, name := "Stock", with: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = m
	mi.material_override = with if with else mat
	mi.position = place.at(0, 0, 0)
	mi.visibility_range_end = reach
	mi.visibility_range_end_margin = reach * 0.06
	(place.builder.indoors if indoors else root).add_child(mi)
	draws += 1
	return mi


func _wire() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := 0.0
	for f: Array in _fence:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var far := a.distance_to(b)
		var out := (b - a).orthogonal().normalized()
		for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
			var p := a.lerp(b, q[0])
			st.set_normal(Vector3(out.x, 0, out.y))
			st.set_uv(Vector2(u + far * q[0], 0.04 + (f[2] - 0.04) * q[1]))
			st.add_vertex(Vector3(p.x, 0.04 + (float(f[2]) - 0.04) * q[1], p.y))
		u += far
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/chainlink.gdshader")
	var mi := add(st.commit(), false, 140.0, "Fence", m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Seats for people at a desk: the crowd finds them by the plan's furniture. The chairs are not
## put there. Its box is x0, z0, x1, z1.
func desk_seats(x0: float, z0: float, x1: float, z1: float, y: float, face: String) -> void:
	var lo := place.at(x0, y, z0)
	var hi := place.at(x1, y + 0.75, z1)
	place.map.props.append({"box": [lo.x, lo.y, lo.z, hi.x, hi.y, hi.z], "face": face, "opts": {"seats": "front", "own": true}, "model": "bench_desk"})


## Something that may leave: a vehicle of its own, with its own collision.
func unit(name: String, x: float, z: float, yaw: float, size: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = name.replace(":", "_").to_pascal_case()
	node.position = place.at(x, 0.0, z)
	node.rotation.y = deg_to_rad(yaw)
	var mi := MeshInstance3D.new()
	_todo.append([name, mi])
	mi.material_override = mat
	mi.visibility_range_end = 220.0
	node.add_child(mi)
	var b := StaticBody3D.new()
	b.collision_layer = 2
	b.add_to_group("mountable")
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	cs.position.y = size.y / 2.0
	b.add_child(cs)
	node.add_child(b)
	root.add_child(node)
	draws += 1
	return node
