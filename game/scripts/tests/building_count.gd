extends Node
## Builds every plan the way the town does and counts what each one costs to draw. No screen is needed:
##   godot --headless --path game res://scenes/building_count.tscn -- --test
## --sorts=1 says what the surfaces belong to.
## --only=hospital,mall builds those alone. --print=1 adds a sum over every triangle by material: two versions
## of the game that draw the same thing print the same sums. (Without a screen the engine forgets where the
## copies of a MultiMesh are: they count, but as if all stood in one place. Doors may be on the move.)

const DIR := "res://data/life/sites"
## In the middle of the map, where the numbers are as large as they get in play.
const AT := [2178.8, 74.5, 191.4]

var bad := 0
var sky: SkyDome


func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("FAIL ", what)


func _ready() -> void:
	Mats.setup()
	sky = SkyDome.new()
	add_child(sky)
	# The dispatchers' screens show the streets, and there are none here.
	get_tree().node_added.connect(func(q: Node) -> void:
		if q is DispatchScreens:
			q.hide())
	var only: String = GameState.args.get("only", "")
	print("%-14s %7s %7s %8s %8s %8s %7s %7s %7s %7s %6s" % ["plan", "nodes", "meshes", "surfaces", "casting", "in reach", "draws", "bodies", "shapes", "lights", "ms"])
	for f in DirAccess.get_files_at(DIR):
		var plan := f.get_basename()
		if f.get_extension() == "json" and (only == "" or plan in only.split(",")):
			await _plan(plan)
	print("%d failed" % bad)
	get_tree().quit(1 if bad else 0)


func _plan(plan: String) -> void:
	var site: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(plan + ".json"))).site
	var dress := BaseDress.new()
	add_child(dress)
	var all := Premises.new()
	all.dress = dress
	all.sky = sky
	all.focus = Vector3(AT[0], AT[1], AT[2])
	add_child(all)
	all.setup([{"id": plan, "plan": plan, "name": plan, "address": "", "origin": AT, "size": [site[2], site[3]], "side": -1}])
	var p := all.places[0]
	var from := Time.get_ticks_usec()
	while not p.ready and Time.get_ticks_usec() - from < 60000000:
		await get_tree().process_frame
	var took := (Time.get_ticks_usec() - from) / 1000
	ok(p.ready, "%s was built" % plan)
	if p.ready:
		_count(p, took)
		if GameState.args.has("sorts"):
			_sorts(p)
		if GameState.args.has("print"):
			_sums(p)
	remove_child(all)
	all.free()
	dress.queue_free()
	await get_tree().process_frame


func _count(p: Premises.Place, took: int) -> void:
	var nodes := p.root.find_children("*", "", true, false)
	var drawn := []                # [middle, reach, surfaces, mesh]
	var meshes := 0
	var surfaces := 0
	var casting := 0
	var bodies := 0
	var shapes := 0
	var lights := 0
	for n: Node in nodes:
		if n is Light3D:
			lights += 1
		elif n is CollisionObject3D:
			bodies += 1
			for o: int in n.get_shape_owners():
				shapes += n.shape_owner_get_shape_count(o)
		elif n is MeshInstance3D or n is MultiMeshInstance3D:
			var m: Mesh = n.mesh if n is MeshInstance3D else n.multimesh.mesh
			if m == null:
				continue
			meshes += 1
			surfaces += m.get_surface_count()
			if n.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				casting += m.get_surface_count()
			var box: AABB = n.global_transform * n.get_aabb()
			drawn.append([box.get_center(), n.visibility_range_end, m.get_surface_count(), m])
	# What is near enough to be drawn, on average, for somebody in the middle of a room. The renderer draws
	# every copy of one mesh in one go, so what counts most is how many different ones there are.
	var seen := 0
	var draws := 0
	var rooms := p.builder.rooms()
	for r: Dictionary in rooms:
		var eye := Vector3((r.rect[0] + r.rect[2]) / 2.0, r.floor_y + 1.7, (r.rect[1] + r.rect[3]) / 2.0)
		var different := {}
		for d: Array in drawn:
			if d[1] <= 0.0 or eye.distance_to(d[0]) < d[1]:
				seen += d[2]
				if not different.has(d[3]):
					different[d[3]] = true
					draws += d[2]
	print("%-14s %7d %7d %8d %8d %8d %7d %7d %7d %7d %6d" % [p.id, nodes.size(), meshes, surfaces, casting, seen / maxi(1, rooms.size()), draws / maxi(1, rooms.size()), bodies, shapes, lights, took])


## What the surfaces belong to, the most first.
func _sorts(p: Premises.Place) -> void:
	var by := {}
	for g: GeometryInstance3D in p.root.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D else null)
		if m == null:
			continue
		var up: Node = g
		while up.get_script() == null and up.get_parent() != p.root and up.get_parent() != p.builder.indoors:
			up = up.get_parent()
		var what: String = up.get_script().resource_path.get_file() if up.get_script() else ""
		if what == "":
			var groups := g.get_groups().filter(func(q: StringName) -> bool: return not str(q).begins_with("_"))
			what = str(groups[0]) if not groups.is_empty() else m.get_class() + (" with sides" if m.get_surface_count() > 1 else "")
			if up != g and m is ArrayMesh:
				what = "furniture"
		what += " to %d m" % g.visibility_range_end
		var q: Array = by.get_or_add(what, [0, 0, 0])
		q[0] += 1
		q[1] += m.get_surface_count()
		q[2] += m.get_surface_count() if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else 0
	var keys := by.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return by[a][1] > by[b][1])
	for k: String in keys.slice(0, 24):
		print("  %s: %d with %d surfaces, %d cast" % [k, by[k][0], by[k][1], by[k][2]])


func _sums(p: Premises.Place) -> void:
	# The floor people walk on comes from what stops them.
	var walk: NavigationMesh = (p.fire.get_node("Navigation") as NavigationRegion3D).navigation_mesh
	var floors := 0.0
	var points := walk.get_vertices()
	for i in walk.get_polygon_count():
		var q := walk.get_polygon(i)
		for j in range(1, q.size() - 1):
			floors += (points[q[j]] - points[q[0]]).cross(points[q[j + 1]] - points[q[0]]).length() / 2.0
	print("  walk %s | %.1f m2" % [p.id, floors])
	var by := {}
	for g: GeometryInstance3D in p.root.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D):
			continue
		var m: Mesh = g.mesh if g is MeshInstance3D else g.multimesh.mesh
		if m == null:
			continue
		var at: Array[Transform3D] = [g.global_transform]
		if g is MultiMeshInstance3D:
			at.clear()
			for i in g.multimesh.instance_count:
				at.append(g.global_transform * g.multimesh.get_instance_transform(i))
		for s in m.get_surface_count():
			var mat: Material = g.material_override if g.material_override else (g.get_surface_override_material(s) if g is MeshInstance3D and g.get_surface_override_material(s) else m.surface_get_material(s))
			var casts := " cast" if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else ""
			var key := _look(mat) + casts
			var finishes: bool = mat is ShaderMaterial and mat.shader.resource_path.get_file().begins_with("plain")
			var a := m.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] else PackedInt32Array(range(v.size()))
			var grid := Vector2.ZERO
			if g is MeshInstance3D and g.get_instance_shader_parameter("grid_origin") != null:
				grid = g.get_instance_shader_parameter("grid_origin")
			var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] and not finishes else PackedVector2Array()
			for x in at:
				for i in range(0, idx.size(), 3):
					if finishes:
						var j := idx[i]
						key = _plain(a[Mesh.ARRAY_COLOR][j], a[Mesh.ARRAY_TEX_UV][j].x, a[Mesh.ARRAY_TEX_UV][j].y, a[Mesh.ARRAY_TEX_UV2][j].x, mat.shader.resource_path.contains("thin")) + casts
					var q: Array = by.get_or_add(key, [0, 0.0, 0.0, 0.0, 0.0, 0.0])
					var t0 := x * v[idx[i]] - p.at(0, 0, 0)
					var t1 := x * v[idx[i + 1]] - p.at(0, 0, 0)
					var t2 := x * v[idx[i + 2]] - p.at(0, 0, 0)
					var c := (t0 + t1 + t2) / 3.0
					var w := (t1 - t0).cross(t2 - t0)
					var size := w.length() / 2.0
					q[0] += 1
					q[1] += size
					q[2] += size * sin(c.dot(Vector3(0.71, 1.13, 0.37)))
					q[3] += size * sin(c.dot(Vector3(-0.29, 0.83, 0.97)))
					q[5] += size * sin((grid + (uv2[idx[i]] if not uv2.is_empty() else Vector2.ZERO)).dot(Vector2(0.9, 1.3)))
					q[4] += w.dot(Vector3(0.3, 0.5, 0.8)) * cos(c.dot(Vector3(0.53, 0.41, -0.77))) + size * (x.basis * nn[idx[i]]).dot(Vector3(0.6, 0.2, 0.7)) * cos(c.dot(Vector3(0.33, 0.61, 0.47)))
	var keys := by.keys()
	keys.sort()
	for k: String in keys:
		print("  sum %s | %s | %d | %.1f %.1f %.1f %.1f %.1f" % [p.id, k, by[k][0], by[k][1], by[k][2], by[k][3], by[k][4], by[k][5]])


static func _look(m: Material) -> String:
	if m is StandardMaterial3D:
		return _plain(m.albedo_color, m.roughness, m.metallic, m.metallic_specular, m.cull_mode == BaseMaterial3D.CULL_DISABLED)
	if m is ShaderMaterial:
		return "%s %s %s %s" % [m.shader.resource_path.get_file(), m.get_shader_parameter("pattern"), m.get_shader_parameter("base_color"), m.get_shader_parameter("tile_size")]
	return "none"


static func _plain(c: Color, rough: float, metal: float, shine: float, thin: bool) -> String:
	return "plain %s %.2f %.2f %.2f%s" % [c.to_html(), rough, metal, shine, " thin" if thin else ""]
