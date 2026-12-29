extends Node3D
## Tests of the parking along the curbs as the map has it, without a window:
##   godot --headless --path game res://scenes/parking_test.tscn -- --test [--map=merrimack]
## Every sign that parking.json lists hangs in its square, on a post, with its own piece of the picture the right way up and
## its face to the street; stalls, cars, meters and hydrants keep out of each other's way; and what the signs cost.
## Pictures of them are taken by --auto=parking_look: see parking_look.gd.

var fails := 0
var checks := 0
var world := World.new()
var data: Dictionary


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		if fails < 60:
			print("FAIL  ", what)


func _ready() -> void:
	var id := GameState.map_id
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--map="):
			id = a.trim_prefix("--map=")
	var map := Maps.find(id)
	if map.is_empty() or not FileAccess.file_exists(map.dir.path_join("parking.json")):
		print("FAIL  there is no map \"%s\" with parking.json in game/maps: build it first, or wait until its build is done" % id)
		get_tree().quit(1)
		return
	add_child(world)
	world.setup(map)
	world.process_mode = Node.PROCESS_MODE_DISABLED
	data = JSON.parse_string(FileAccess.get_file_as_string(map.dir.path_join("parking.json")))
	_picture()
	_rules()
	_squares()
	print("%d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _picture() -> void:
	var tex: Texture2D = (Mats.of("parking") as ShaderMaterial).get_shader_parameter("face")
	check(tex != null and tex.get_width() == 1024, "the faces are one picture")
	check(Mats.of("paint_blue") != Mats.of("flat"), "blue paint is paint")


## What is written about each curb hangs together.
func _rules() -> void:
	var seen := {}
	var lone := 0
	for b: Dictionary in data.blocks:
		var len_: float = world.net.edges[int(b.e)].len
		for z: Dictionary in b.zones:
			check(z.s[0] < z.s[1] and z.s[0] >= 0.0 and z.s[1] <= len_, "a zone lies on its street: %s" % [z.s])
			for r: float in z.regs:
				seen[data.regs[int(r)].kind] = seen.get(data.regs[int(r)].kind, 0) + 1
			lone += 1 if z.posts.is_empty() else 0
			for i: float in z.posts:
				var q: Dictionary = data.posts[int(i)]
				check(int(q.e) == int(b.e) and int(q.dir) == int(b.dir) and q.s >= z.s[0] - 0.02 and q.s <= z.s[1] + 0.02, "the post of a zone stands in it: %s, %s" % [q.s, z.s])
		var last := -1.0
		var by: Array = b.stalls.duplicate()
		by.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.s[0] < q.s[0])
		for q: Dictionary in by:
			check(q.s[0] >= last - 0.02, "no stall lies over the next, street %d" % int(b.e))
			last = q.s[1]
			var z: Dictionary = b.zones[int(q.z)]
			check(q.s[0] >= z.s[0] - 0.02 and q.s[1] <= z.s[1] + 0.02, "a stall lies in its zone")
			for h: float in b.hydrants:
				check(q.s[1] <= h - 3.0 or q.s[0] >= h + 3.0, "no stall within 10 ft of a hydrant")
	# A bus needs 6 m to swing out of its stop.
	var at := {}
	for b: Dictionary in data.blocks:
		at[Vector2i(int(b.e), int(b.dir))] = b
	var stops: Array = JSON.parse_string(FileAccess.get_file_as_string(world.info.dir.path_join("transit.json"))).stops
	for q: Dictionary in stops:
		var way := 1.0 if int(q.dir) == 0 else -1.0
		var out: float = (float(q.zone[1]) if way > 0.0 else float(q.zone[0])) + way * 6.0
		var from := minf(q.zone[0], out)
		var to := maxf(q.zone[1], out)
		for v: Dictionary in at.get(Vector2i(int(q.e), int(q.dir)), {}).get("stalls", []):
			check(v.s[1] <= from + 0.05 or v.s[0] >= to - 0.05, "no stall in a bus's way out of the stop at %s" % q.name)
	check(lone == 0, "every zone has a sign: %d without" % lone)
	for k in ["none", "corner", "bus", "load", "access", "clean", "limit", "meter"]:
		check(seen.has(k), "the city has a %s zone somewhere" % k)
	print(seen)
	# Each working day has streets to clean, inside the hours somebody works.
	var on := {}
	for r: Dictionary in data.regs:
		if r.kind == "clean":
			check(r.from >= 420.0 and r.to <= 930.0, "streets are cleaned within the shift")
			on[int(r.days[0])] = true
	check(on.size() == 5 and on.keys().max() == 4, "on every working day some are: %s" % [on.keys()])


## The squares themselves: plates, posts and cars where the list says they are.
func _squares() -> void:
	var of := {}
	for q: Dictionary in data.posts:
		var k := world.key_at(Vector3(q.p[0], q.p[1], q.p[2]))
		if not of.has(k):
			of[k] = []
		of[k].append(q)
	var keys := of.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return of[a].size() > of[b].size())
	print("%d squares with signs, at most %d posts in one" % [keys.size(), of[keys[0]].size()])
	var tried := 0
	var most := 0
	var slow := 0
	for i in range(0, keys.size(), maxi(1, keys.size() / 24)):
		var k: Vector2i = keys[i]
		var f: PackFile = world._file(k)
		var part := {}
		for s: Dictionary in f.head.surfaces:
			if s.mat == "parking":
				part = s
		check(not part.is_empty(), "square %s has its plates" % k)
		if part.is_empty():
			continue
		var t := Time.get_ticks_usec()
		var a := f.arrays(part)
		f.mesh(["parking"])
		slow = maxi(slow, Time.get_ticks_usec() - t)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		most = maxi(most, ix.size() / 3)
		var posts: PackedFloat32Array = f.instances().get("park_post", PackedFloat32Array())
		for q: Dictionary in of[k]:
			var face := Vector3(q.f[0], 0, q.f[1])
			var foot := Vector3(q.p[0], q.p[1], q.p[2])
			var stands := false
			for j in range(0, posts.size(), 16):
				stands = stands or Vector2(posts[j + 3] - foot.x, posts[j + 11] - foot.z).length() < 0.03
			check(stands, "a sign has its post")
			for h: Array in q.hung:
				tried += 1
				var mid := foot + Vector3.UP * float(h[1]) + face * 0.036
				var found := -1
				for j in range(0, v.size(), 4):
					if (v[j] + v[j + 2]).distance_to(mid * 2.0) < 0.06 and (v[j + 1] - v[j]).cross(v[j + 2] - v[j]).dot(face) < 0.0:
						found = j
						break
				check(found >= 0, "%s hangs in square %s at %s" % [data.faces[int(h[0])].name, k, mid])
				if found < 0:
					continue
				# Corners from the upper left of whoever stands before it: that is where the picture begins.
				var right := (-face).cross(Vector3.UP)
				check((v[found + 1] - v[found]).dot(right) > 0.2 and v[found].y > v[found + 2].y, "it reads from left to right and top to bottom")
				check(uv[found].x < uv[found + 1].x and uv[found].y < uv[found + 2].y, "with its picture the same way")
				var tex_size := Vector2(1024, (Mats.of("parking") as ShaderMaterial).get_shader_parameter("face").get_height())
				var shape := (uv[found + 2] - uv[found]) * tex_size
				var plate := Vector2(v[found].distance_to(v[found + 1]), v[found].y - v[found + 2].y)
				check(absf(shape.x / shape.y - plate.x / plate.y) < 0.02, "neither stretched nor squeezed")
				check(v[found + 2].y - foot.y >= 2.13, "its foot is 7 ft up")
				# Drawn clockwise as seen from the street, as the engine wants a front.
				check((v[ix[found / 4 * 6 + 1]] - v[ix[found / 4 * 6]]).cross(v[ix[found / 4 * 6 + 2]] - v[ix[found / 4 * 6]]).dot(face) < 0.0, "and it is seen from the street")
	check(tried > 100, "enough signs looked at: %d" % tried)
	print("%d signs in the squares tried; at most %d triangles of plates in one, read in %.2f ms at worst" % [tried, most, slow / 1000.0])
