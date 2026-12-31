class_name RoadSign
extends Node3D
## A stop sign that a car has knocked down: the broken post and the sign on the verge, the stub in the ground, and the
## new one that goes up in its place: the post stood in the hole, driven to its mark, the face hung on it and bolted.
## Or one whose post is sound (`form`): the face is "gone", has "turned" on its last bolt, or is painted over ("tagged").
## The city's own sign at that corner is hidden meanwhile.

signal changed(what: String)

const DEEP := 0.75                   # how far the post goes into the ground
const STROKE := 0.055
const POST := 3.70
const TOP := POST - DEEP

var world: World
var stub: Usable
var fallen: Usable
var post: MeshInstance3D
var deep := 0.0
var plate: Node3D
var bolts := 0
var out := Vector3.BACK              # the way its face should look
var turned := 0.0                    # how far off it was hung, degrees
var gone := false                    # the wreck is off the verge
var form := ""
var loose: Usable                    # a face that has turned on the post
var _hidden := {}                    # MultiMesh: [index, what it was]
var _gone := false
static var _made := {}


static func make(parent: Node3D, world_: World, at: Vector3, out_: Vector3, form_ := "") -> RoadSign:
	var r := RoadSign.new()
	r.form = form_
	r.world = world_
	r.out = Vector3(out_.x, 0, out_.z).normalized()
	parent.add_child(r)
	r.global_transform = Transform3D(Basis.looking_at(r.out, Vector3.UP), at)
	if form_ == "":
		r._break()
	else:
		r._spoil()
	return r


## The face alone: it looks along -Z, its middle at 0.
static func face(dirt := 0.03) -> Node3D:
	var root := Node3D.new()
	var f := SignBoard.sign_("R1-1", Vector2.ZERO, dirt)
	f.rotation.y = PI
	root.add_child(f)
	return root


## The old one, bent over by a bumper. Lies along -Z from the break.
static func wreck() -> Node3D:
	if not _made.has("wreck"):
		var s := Solid.new()
		s.tube([Vector3(0, 0.03, 0), Vector3(0, 0.05, -0.7), Vector3(0.05, 0.16, -1.2), Vector3(0.16, 0.10, -2.2), Vector3(0.18, 0.07, -2.75)], 0.028, "#5b6660:0.6:0.3", 6)
		_made.wreck = s.mesh()
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = _made.wreck
	mi.set_instance_shader_parameter("dirt", 0.7)
	root.add_child(mi)
	var f := face(0.55)
	f.transform = Transform3D(Basis.from_euler(Vector3(PI / 2.0 - 0.10, 0.35, 0.12)), Vector3(0.17, 0.13, -2.35))
	root.add_child(f)
	return root


func _break() -> void:
	var w := wreck()
	add_child(w)
	w.transform = Transform3D(Basis(Vector3.UP, 2.2), Vector3(-0.15, 0.0, 0.25))
	fallen = Usable.make(w, Vector3(0.12, 0.15, -1.5), Vector3(0.8, 0.4, 2.7), "Stop sign, flat on the ground", Callable(), "Pick it up")
	var s := Solid.new()
	s.box(Vector3(0, 0.10, 0), Vector3(0.022, 0.16, 0.003), "#5b6660:0.6:0.3", 0.001)
	for e: float in [-1.0, 1.0]:
		s.box(Transform3D(Basis(Vector3.UP, e * 0.9), Vector3(e * 0.033, 0.09, 0.012)), Vector3(0.016, 0.15, 0.003), "#5b6660:0.6:0.3", 0.001)
	var m := s.node(self, 0.7)
	m.rotation.x = -0.25
	stub = Usable.make(self, Vector3(0, 0.15, 0), Vector3(0.24, 0.42, 0.24), "Broken post", Callable(), "")
	stub.second_hint = "Pull it out"
	stub.hold = 1.6
	stub.second = func() -> void:
		stub.queue_free()
		m.queue_free()
		stub = null
		TrashFx.burst(self, global_position + Vector3(0, 0.1, 0), "dust", 8, 0.7, Vector3(0.1, 0.05, 0.1), 1.0)
		changed.emit("stub")


## The post stands as it was driven years ago. What is wrong is on it.
func _spoil() -> void:
	gone = form != "tagged"
	stand_post()
	deep = DEEP
	_seat()
	match form:
		"turned":
			_stand_face(out.rotated(Vector3.UP, 1.75))
			plate.rotate_object_local(Vector3.FORWARD, 0.30)
			loose = Usable.make(plate, Vector3(0, 0, -0.03), Vector3(0.8, 0.8, 0.14), "Stop sign, hanging by one loose bolt", Callable(), "")
			loose.reach = 3.2
			loose.second_hint = "Turn it back to face the drivers"
			loose.hold = 1.2
			loose.second = turn_back
		"tagged":
			var f := face(0.4)
			var s := Solid.new()
			# A scrawl from one side to the other: no words.
			for k in 3:
				var way: Array[Vector3] = []
				for i in 9:
					way.append(Vector3(0.31 - i * 0.078, 0.17 * (1 if i % 2 == 0 else -1) + (k - 1) * 0.055, -0.006 - k * 0.002))
				s.tube(way, 0.021, "#101418:0.4" if k != 1 else "#2b57c4:0.35", 5)
			s.node(f, 0.0)
			add_child(f)
			f.global_transform = Transform3D(Basis.looking_at(out, Vector3.UP), global_position + Vector3(0, TOP - 0.39, 0) + out * 0.012)
			fallen = Usable.make(f, Vector3(0, 0, -0.02), Vector3(0.8, 0.8, 0.12), "Stop sign, painted over", Callable(), "Unbolt it and take it down")
			fallen.reach = 3.2


## A sign that only the wind has moved is swung round again, and wants its two bolts.
func turn_back() -> void:
	if loose == null:
		return
	loose = null
	plate.queue_free()
	plate = null
	hang(global_position + out * 2.0)


## Hides the city's own sign here, whenever its square is loaded.
func hide_old() -> void:
	world.set_lettering(global_position, bolts == 2)
	if world.grid:
		_gone = true
		world.set_shown("sign_stop", global_position, false)
		return
	world.set_standing(global_position, false)
	var mesh: Mesh = world._prefabs.get("sign_stop")
	var key := world.key_at(global_position)
	for x in range(-1, 2):
		for z in range(-1, 2):
			var root: Variant = world._near.get(key + Vector2i(x, z))
			if not root is Node3D:
				continue
			for c in (root as Node3D).get_children():
				if not c is MultiMeshInstance3D or c.multimesh.mesh != mesh:
					continue
				for i in c.multimesh.instance_count:
					var t: Transform3D = c.multimesh.get_instance_transform(i)
					if t.basis.x.length() > 0.1 and Vector2(t.origin.x - global_position.x, t.origin.z - global_position.z).length() < 1.2:
						_hidden[c.multimesh] = [i, t]
						c.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), t.origin - Vector3(0, 4, 0)))


func show_old() -> void:
	world.set_lettering(global_position, true)
	if _gone:
		_gone = false
		world.set_shown("sign_stop", global_position, true)
	if not _hidden.is_empty():
		world.set_standing(global_position, true)
	for m: MultiMesh in _hidden:
		m.set_instance_transform(_hidden[m][0], _hidden[m][1])
	_hidden = {}


## The nearest stop sign of the city to a place: its transform, or null.
static func nearest(world_: World, at: Vector3, far := 9.0) -> Variant:
	var best: Variant = null
	for root: Variant in world_._near.values():
		if not root is Node3D or not root.has_node("sign_stop"):
			continue
		var data: PackedFloat32Array = root.get_node("sign_stop").get_meta("data")
		for o in range(0, data.size(), 16):
			var d := Vector2(data[o + 3] - at.x, data[o + 11] - at.z).length()
			if d < far:
				far = d
				best = Transform3D(Basis(Vector3(data[o], data[o + 4], data[o + 8]), Vector3(data[o + 1], data[o + 5], data[o + 9]), Vector3(data[o + 2], data[o + 6], data[o + 10])), Vector3(data[o + 3], data[o + 7], data[o + 11]))
	return best


func can_stand() -> bool:
	return stub == null and post == null


func stand_post() -> void:
	post = MeshInstance3D.new()
	post.mesh = RoadModels.tool("post")
	add_child(post)
	deep = 0.10
	_seat()
	changed.emit("post")


func _seat() -> void:
	post.position = Vector3(0, POST / 2.0 - deep, 0)
	post.rotation.z = 0.035 * (1.0 - deep / DEEP)


## One blow of the driver.
func drive() -> bool:
	if post == null or deep >= DEEP - 0.001 or plate:
		return false
	deep = minf(DEEP, deep + STROKE)
	_seat()
	if deep >= DEEP - 0.001:
		changed.emit("driven")
	return true


func driven() -> bool:
	return post != null and deep >= DEEP - 0.001


## Hangs the face, to be read by whoever stands at `from`.
func hang(from: Vector3) -> void:
	var d := Vector3(from.x - global_position.x, 0, from.z - global_position.z).normalized()
	turned = rad_to_deg(acos(clampf(d.dot(out), -1.0, 1.0)))
	# It goes on one side of the post or the other: nearly right is right.
	if turned < 25.0:
		d = out
		turned = 0.0
	_stand_face(d)
	for e: float in [-1.0, 1.0]:
		var at := Vector3(0, 0.28 * e, -0.012)
		var s := Solid.new()
		s.turned(Vector3.ZERO, Vector3.FORWARD, [Vector2(0.016, 0.0), Vector2(0.016, 0.003), Vector2(0.009, 0.004), Vector2(0.009, 0.012), Vector2(0.0, 0.012)], "steel", 6)
		var n := s.node(plate, 0.0)
		n.position = at
		n.visible = false
		var u := Usable.make(plate, at, Vector3(0.12, 0.12, 0.10), "Bolt hole", Callable(), "")
		u.reach = 3.2
		u.second_hint = "Put the bolt in and tighten it"
		u.hold = 0.8
		u.second = func() -> void:
			n.visible = true
			u.queue_free()
			bolts += 1
			if bolts == 2:
				# The names of the streets go up with it.
				world.set_lettering(global_position, true)
			changed.emit("bolt")
		u.set_meta("bolt", true)
	changed.emit("face")


func _stand_face(d: Vector3) -> void:
	plate = face()
	add_child(plate)
	plate.global_transform = Transform3D(Basis.looking_at(d, Vector3.UP), global_position + Vector3(0, TOP - 0.39, 0) + d * 0.012)


func bolt() -> Usable:
	if loose:
		return null
	if plate:
		for c in plate.get_children():
			if c is Usable and not c.is_queued_for_deletion():
				return c
	return null


## How far it has got, for the save.
func kept() -> Dictionary:
	var d := {"stub": stub != null, "gone": gone, "bolts": bolts, "turned": turned}
	if post:
		d.deep = deep
	if plate and loose == null:
		d.way = -plate.global_basis.z
	return d


func keep(d: Dictionary) -> void:
	if not d.stub and stub:
		stub.second.call()
	if d.gone:
		gone = true
		if fallen:
			fallen.get_parent().queue_free()
			fallen = null
	if d.has("deep") and form == "":
		stand_post()
		deep = d.deep
		_seat()
	if d.has("way"):
		if loose:
			turn_back()
			plate.queue_free()
			plate = null
		hang(global_position + (d.way as Vector3) * 2.0)
		turned = d.turned
		for i in int(d.bolts):
			bolt().second.call()


func done() -> bool:
	return gone and bolts == 2


func clear() -> void:
	show_old()
	queue_free()
