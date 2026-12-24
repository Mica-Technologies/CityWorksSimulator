extends Node
## Tests that everything parked at a home base has a place of its own, in the real city and without a window:
##   godot --headless --path game res://scenes/yard_test.tscn -- --test
## Each trade in turn starts at its base. Vehicles, containers and machines that stand there, the player's own among
## them, must not reach into each other, into the building or into anything else put down, and there has to be room to
## walk round what the player drives. --only=sanitation,snow does some trades, --list prints what stands where.

const LARGE := ["vehicle", "police", "dump_truck", "bucket_truck", "derrick", "rolloff", "container", "excavator", "roller", "paver", "tack", "arrow_board", "shelter", "generator", "reel_trailer", "spreader", "trench_box", "engine", "ladder_truck", "pump"]
const ROOM := 0.60                   # metres free round what the player drives, to get by
const APART := 0.10                  # and between any two others
const BEHIND := 2.5                  # metres behind a garbage truck that is loaded there, to stand and watch

var fails := 0
var checks := 0
var game: Game


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		fails += 1
		print("FAIL  ", what)


func _ready() -> void:
	GameState.trade = "sanitation"
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(main)
	var end := Time.get_ticks_msec() + 80000
	while Time.get_ticks_msec() < end and (game == null or not game.ready_):
		await get_tree().process_frame
		for c in main.get_children():
			if c is Game:
				game = c
	check(game != null and game.ready_, "the city opens")
	if game and game.ready_:
		var only: PackedStringArray = str(GameState.args.get("only", "")).split(",", false)
		var seen := {}
		for id: String in game.crews:
			if only.is_empty() or id in only:
				await _trade(id, seen)
		for p: Premises.Place in game.main.premises.places:
			if only.is_empty() and p.map.has("base") and not seen.has(p.id):
				await game.visit(p, false)
				await _fitted(p)
				_look(p, "the base", [])
	print("yards: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)


func _fitted(p: Premises.Place) -> void:
	var end := Time.get_ticks_msec() + 40000
	while Time.get_ticks_msec() < end and not (p.ready and game.main.dress.stages.has(p.id)):
		await get_tree().process_frame
	check(game.main.dress.stages.has(p.id), "%s is fitted out" % p.id)
	for i in 4:
		await get_tree().physics_frame


func _trade(id: String, seen: Dictionary) -> void:
	GameState.trade = id
	game.started = false
	await game.begin("practice")
	var c: Crew = game.crews[id]
	var p := c.base()
	if p == null:
		return
	await _fitted(p)
	seen[p.id] = true
	if c is Sanitation:
		# Any of the four may be the one that is driven.
		for kind: String in Sanitation.YARD:
			check(c.driving == kind or c.choose(kind) == "", "%s can be taken" % kind)
			for i in 6:
				await get_tree().physics_frame
			_look(p, "sanitation with " + kind, [game.truck] + c._rigs.values())
		# In the game another trade is only taken up from the front page, with the city built anew.
		c.set_process(false)
		for n: Node3D in c._rigs.values():
			n.queue_free()
		c._rigs.clear()
	else:
		var own: Array = [game.truck] if p.gap(game.truck.global_position) < 12.0 else []
		if c.get("_rigs") is Array:
			own += (c.get("_rigs") as Array).filter(func(n: Variant) -> bool: return n is Node3D)
		for k: String in ["_loader", "_tank"]:
			if is_instance_valid(c.get(k)):
				own.append(c.get(k))
		_look(p, id, own)


## The box round all that is seen of a thing, without its lights and signs in the air.
func _box(n: Node3D) -> AABB:
	var out := AABB()
	for m: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		if not (m is MeshInstance3D or m is MultiMeshInstance3D) or not m.is_visible_in_tree():
			continue
		# Without a window a group of meshes does not know how large it is.
		var size: AABB = m.get_aabb()
		if m is MultiMeshInstance3D:
			var mm: MultiMesh = (m as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null or mm.instance_count != 1:
				continue
			size = mm.mesh.get_aabb()
		var b := (n.global_transform.affine_inverse() * m.global_transform) * size
		# Some keep things out in the city as well, which are no part of how large they are.
		if b.size.length() > 30.0 or b.get_center().length() > 12.0:
			continue
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


## Each thing as [name, the middle of its box and its axes on the plan, half its width and depth, large, the player's].
func _look(p: Premises.Place, who: String, own: Array) -> void:
	var s: Stage = game.main.dress.stages.get(p.id)
	if s == null:
		return
	var from := Transform3D(Basis.IDENTITY, p.at(0, 0, 0)).affine_inverse()
	var all := []
	var behind := []
	for q: Array in s.stood:
		var at: Transform3D = q[1]
		# The salt shed is open to the front: the loader stands in it, and its walls are put down by themselves.
		if at.origin.y < 1.0 and not str(q[0]).begins_with("shed"):
			all.append([q[0], at, Vector2(q[2].x, q[2].z) / 2.0, str(q[0]).get_slice(":", 0) in LARGE, false])
	for r: Dictionary in s.rigs:
		if is_instance_valid(r.node) and r.node.visible and not r.out:
			own.append(r.node)
	for n: Node3D in own:
		var b := _box(n)
		var at := from * n.global_transform
		check(b.size.x > 1.0 and b.size.z > 1.0, "%s, %s: %s can be measured" % [p.id, who, _name(n)])
		all.append([_name(n), Transform3D(at.basis.orthonormalized(), at * b.get_center()), Vector2(b.size.x, b.size.z) / 2.0, true, n == game.truck])
		var rig := n.find_children("*", "Node3D", true, false).filter(func(k: Node) -> bool: return k is TrashRig)
		if not rig.is_empty() and TrashModels.SPEC[rig[0].kind].type == "rear":
			behind.append([_name(n), Transform3D(at.basis.orthonormalized(), at * Vector3(0, 0, b.end.z + BEHIND / 2.0 + 0.05)), Vector2(b.size.x, BEHIND) / 2.0])
	if GameState.args.has("list"):
		print("== %s, %s" % [p.id, who])
		for q: Array in all:
			if q[3]:
				print("   %-34s %5.1f %5.1f, %.1f by %.1f, turned %d" % [q[0], q[1].origin.x, q[1].origin.z, q[2].x * 2.0, q[2].y * 2.0, roundi(rad_to_deg(q[1].basis.get_euler().y))])
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Array = all[i]
			var c: Array = all[j]
			if not a[3] and not c[3]:
				continue
			var apart := _apart(a[1], a[2], c[1], c[2])
			var want := ROOM if a[4] or c[4] else APART
			check(apart >= want, "%s, %s: %s at (%.1f, %.1f) and %s at (%.1f, %.1f) are %.2f m apart, not %.2f" % [p.id, who, a[0], a[1].origin.x, a[1].origin.z, c[0], c[1].origin.x, c[1].origin.z, apart, want])
	for b: Array in behind:
		for q: Array in all:
			check(_apart(b[1], b[2], q[1], q[2]) >= 0.0, "%s, %s: %s at (%.1f, %.1f) is in the way behind %s" % [p.id, who, q[0], q[1].origin.x, q[1].origin.z, b[0]])
	# And nothing of the building, or what is put down without a name, is in the player's way.
	if game.truck in own:
		var b := _box(game.truck)
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(b.size.x, 1.2, b.size.z)
		q.shape = box
		q.collision_mask = 2 | 1
		q.exclude = [game.truck.get_rid(), game.player.get_rid()]
		var mid := b.get_center()
		q.transform = game.truck.global_transform * Transform3D(Basis.IDENTITY, Vector3(mid.x, 1.5, mid.z))
		var hit := game.get_world_3d().direct_space_state.intersect_shape(q, 8).filter(func(h: Dictionary) -> bool: return not game.truck.is_ancestor_of(h.collider))
		check(hit.is_empty(), "%s, %s: the truck stands clear, not in %s" % [p.id, who, hit.map(func(h: Dictionary) -> String: return _name(h.collider))])


func _name(n: Node) -> String:
	if n == game.truck:
		return "the player's truck"
	var rig := n.find_children("*", "Node3D", true, false).filter(func(k: Node) -> bool: return k is TrashRig)
	if not rig.is_empty():
		return "a parked " + rig[0].kind
	# What has no name of its own goes by whose it is.
	var up := n
	while str(up.name).begins_with("@") and up.get_parent():
		up = up.get_parent()
	var from: Script = n.get_script()
	return str(up.name) + (" (%s)" % from.get_global_name() if from and from.get_global_name() != &"" else "") + ("" if up == n else "/" + str(up.get_path_to(n)))


## How far two boxes on the ground are from each other along the best of their four sides; less than nothing: that deep
## in each other.
static func _apart(a: Transform3D, ha: Vector2, b: Transform3D, hb: Vector2) -> float:
	var d := b.origin - a.origin
	var most := -INF
	for t: Transform3D in [a, b]:
		for x: Vector3 in [t.basis.x, t.basis.z]:
			var n := Vector3(x.x, 0, x.z).normalized()
			var r := 0.0
			for q: Array in [[a, ha], [b, hb]]:
				var w: Transform3D = q[0]
				r += absf(w.basis.x.dot(n)) * q[1].x + absf(w.basis.z.dot(n)) * q[1].y
			most = maxf(most, absf(d.dot(n)) - r)
	return most
