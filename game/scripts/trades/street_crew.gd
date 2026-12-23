class_name StreetCrew
extends Crew
## A trade that works in the street itself: what it puts there for the length of a job, and takes away after.

var things := {}                     # what stands at the job, by name
var at_job := false                  # it has been built
var _ground := Node3D.new()
var _hidden := []                    # props of the map taken away for the job


func _enter_tree() -> void:
	if _ground.get_parent() == null:
		add_child(_ground)


func built() -> bool:
	return at_job


func _tidy() -> void:
	for n: Variant in things.values():
		if is_instance_valid(n):
			n.queue_free()
	things.clear()
	_unhide()
	at_job = false
	game.truck.hole = Vector3.INF


func _unhide() -> void:
	for q: Array in _hidden:
		if q[0] is MultiMesh and is_instance_valid(q[0]):
			(q[0] as MultiMesh).set_instance_transform(q[1], q[2])
		elif q[0] is String:
			game.main.world.set_shown(q[0], q[1], true)
	_hidden.clear()


func _drop(at: Vector3) -> Vector3:
	at.y = game.main.world.ground(at, at.y, at.y + 4.0)
	return at


func _stand(name_: String, n: Node3D, at: Vector3) -> Node3D:
	things[name_] = n
	add_child(n)
	n.global_position = at
	return n


func _use(name_: String, at: Vector3, size: Vector3, label: Variant, act := Callable(), hint: Variant = "", second := Callable(), second_hint: Variant = "", hold := 0.0) -> Usable:
	# A job that has just been closed has nothing more to say.
	var live := func(what: Variant) -> Variant: return (func() -> String: return "" if active.is_empty() else what.call()) if what is Callable else what
	var u := Usable.make(_ground, at, size, live.call(label), act, live.call(hint))
	u.second = second
	u.second_hint = live.call(second_hint)
	u.hold = hold
	u.reach = 3.0
	things[name_] = u
	return u


## A thing the map put there goes out of sight for the length of the job.
func _hide(prefab: String, at: Vector3) -> void:
	if game.main.world.grid and prefab in World.POSTS:
		_hidden.append([prefab, at])
		game.main.world.set_shown(prefab, at, false)
		return
	var mesh: Mesh = game.main.world._prefabs[prefab]
	for n: MultiMeshInstance3D in game.main.world.find_children("*", "MultiMeshInstance3D", true, false):
		if n.multimesh == null or n.multimesh.mesh != mesh:
			continue
		for k in n.multimesh.instance_count:
			var t := n.multimesh.get_instance_transform(k)
			if Vector2(t.origin.x - at.x, t.origin.z - at.z).length() < 0.5:
				_hidden.append([n.multimesh, k, t])
				n.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), t.origin - Vector3(0, 3, 0)))


func _noise(at: Vector3, what: String) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = Sounds.small(what)
	add_child(a)
	a.global_position = at
	a.play()
	a.finished.connect(a.queue_free)


## Turned along the street, and as steep as it is there.
func _lie_on(n: Node3D, d: Vector3) -> void:
	var at := n.global_position
	var r := d.cross(Vector3.UP)
	var w: World = game.main.world
	var f := Vector3(d.x * 1.6, w.ground(at + d * 0.8, at.y, at.y + 1.0) - w.ground(at - d * 0.8, at.y, at.y + 1.0), d.z * 1.6).normalized()
	var x := Vector3(r.x * 1.2, w.ground(at + r * 0.6, at.y, at.y + 1.0) - w.ground(at - r * 0.6, at.y, at.y + 1.0), r.z * 1.2).normalized()
	n.global_basis = Basis(x, x.cross(-f).normalized() * -1.0 if x.cross(-f).y < 0.0 else x.cross(-f).normalized(), -f).orthonormalized()
