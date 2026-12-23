class_name Pedestrians
extends Node3D
## People at the crossings near the player: they walk up, press the button, wait for the walk sign and
## cross. Where the signal is dark or flashing they look and go.

const MOST := 14
const RANGE := 130.0

class Walker:
	var node: Node3D
	var limbs: Array[Node3D] = []
	var site: SignalSite
	var way: Dictionary
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var stage := 0           # 0 walking up, 1 waiting, 2 crossing, 3 walking away
	var t := 0.0
	var step := 0.0
	var pace := 1.35

var signals: Signals
var world: World
var traffic: Traffic
var hour := 10.0
var list: Array[Walker] = []
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _meshes := {}


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 1.2
		_more()
	for i in range(list.size() - 1, -1, -1):
		var w := list[i]
		if not _go(w, delta):
			w.node.queue_free()
			list.remove_at(i)


## Those in the road, for the cars to stop for.
func in_road() -> Array:
	var out := []
	for w in list:
		if w.stage == 2:
			out.append([w.node.position, 0.6])
	return out


func _more() -> void:
	var busy: float = Traffic.DEMAND[int(hour) % 24]
	if list.size() >= int(MOST * clampf(busy, 0.1, 1.0)):
		return
	var near := signals.awake.filter(func(s: SignalSite) -> bool: return s.at.distance_to(signals.focus) < RANGE and not s.d.crosswalks.is_empty())
	if near.is_empty():
		return
	var s: SignalSite = near[_rng.randi() % near.size()]
	if _rng.randf() > (1.0 if s.d.district == "downtown" else 0.35):
		return
	var w := Walker.new()
	w.site = s
	w.way = s.d.crosswalks[_rng.randi() % s.d.crosswalks.size()]
	var a := Vector3(w.way.a[0], w.way.a[1], w.way.a[2])
	var b := Vector3(w.way.b[0], w.way.b[1], w.way.b[2])
	if _rng.randf() < 0.5:
		var c := a
		a = b
		b = c
	var f := (b - a).normalized()
	w.a = a - f * 1.1
	w.b = b + f * 1.1
	w.from = w.a - f * _rng.randf_range(9.0, 15.0)
	w.to = w.b + f * _rng.randf_range(9.0, 15.0)
	w.pace = _rng.randf_range(1.15, 1.6)
	var aside := f.cross(Vector3.UP) * _aside(w, f)
	w.a += aside
	w.b += aside
	w.from += aside
	w.to += aside
	_body(w)
	w.node.position = w.from
	add_child(w.node)
	list.append(w)


## How far to one side of the middle to walk: somewhere with no post, tree or other person in the way.
func _aside(w: Walker, f: Vector3) -> float:
	var half := maxf(0.4, float(w.way.get("w", 3.0)) / 2.0 - 0.35)
	var best := 0.0
	var least := 1e9
	for i in 9:
		var o := _rng.randf_range(-half, half)
		var by := f.cross(Vector3.UP) * o
		var bad := _blocked(w.a + by, w.from + by) + _blocked(w.b + by, w.to + by)
		for q in list:
			if q.stage < 2 and q.a.distance_to(w.a + by) < 0.65:
				bad += 1.0
		if bad < least:
			least = bad
			best = o
		if bad == 0.0:
			break
	return best


## What stands between two places on the sidewalk. The place to wait counts most.
func _blocked(near: Vector3, far: Vector3) -> float:
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = 3
	var box := BoxShape3D.new()
	q.shape = box
	var out := 0.0
	var way := far - near
	for k in 3:
		var p := near + way * k / 3.0
		var to := near + way * (k + 1) / 3.0
		box.size = Vector3(0.62, 0.8, p.distance_to(to) + 0.5)
		var mid := (p + to) / 2.0
		q.transform = Transform3D(Basis.looking_at(way.normalized(), Vector3.UP), Vector3(mid.x, world.ground(mid, near.y, near.y + 1.6) + 1.15, mid.z))
		if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			out += 5.0 if k == 0 else 1.0
	return out


func _go(w: Walker, delta: float) -> bool:
	var goal: Vector3 = [w.a, w.a, w.b, w.to][w.stage]
	if w.stage == 1:
		w.t += delta
		var p := int(w.way.phase)
		var c := w.site.ctl
		var normal := w.site.cab.mode == Cabinet.NORMAL
		if normal and w.t > 0.8 and w.t - delta <= 0.8:
			for i in w.site.d.peds.size():
				var q: Dictionary = w.site.d.peds[i]
				if int(q.phase) == p and q.get("button", false):
					w.site.press_button(i)
					break
		var walk: bool = c.ped[p] == Controller.WALK if c.prog.ped_use[p] else (c.out[p] == Controller.G and w.t > 3.0)
		if (normal and walk) or (not normal and w.t > 6.0) or w.t > 150.0:
			w.stage = 2
		_swing(w, 0.0)
		return true
	var to := goal - w.node.position
	to.y = 0.0
	var far := to.length()
	if far < 0.12:
		w.stage += 1
		w.t = 0.0
		return w.stage < 4 and w.node.position.distance_to(signals.focus) < RANGE * 2.0
	var f := to / far
	var v := w.pace * (1.15 if w.stage == 2 else 1.0)
	w.node.position += f * minf(far, v * delta)
	w.node.position.y = lerpf(w.node.position.y, world.ground(w.node.position, goal.y, goal.y + 1.6), minf(1.0, delta * 12.0))
	w.node.basis = w.node.basis.slerp(Basis.looking_at(f, Vector3.UP), minf(1.0, delta * 8.0)).orthonormalized()
	w.step += v * delta * 4.2
	_swing(w, sin(w.step) * 0.5)
	return true


## Somebody standing about, on the telephone.
func stander(at: Vector3, look: Vector3) -> Node3D:
	var w := Walker.new()
	_body(w)
	look.y = 0.0
	w.node.transform = Transform3D(Basis.looking_at(look.normalized().rotated(Vector3.UP, _rng.randf_range(-0.5, 0.5)), Vector3.UP), at)
	w.limbs[3].rotation = Vector3(_rng.randf_range(0.0, 1.1), 0.0, 0.0)
	return w.node


func _swing(w: Walker, a: float) -> void:
	w.limbs[0].rotation.x = a
	w.limbs[1].rotation.x = -a
	w.limbs[2].rotation.x = -a * 0.8
	w.limbs[3].rotation.x = a * 0.8


func _body(w: Walker) -> void:
	w.node = Node3D.new()
	var skin: Color = [Color(0.80, 0.58, 0.45), Color(0.55, 0.36, 0.25), Color(0.34, 0.21, 0.14), Color(0.86, 0.68, 0.55)][_rng.randi() % 4]
	var coat := Color.from_hsv(_rng.randf(), _rng.randf_range(0.1, 0.6), _rng.randf_range(0.15, 0.7))
	var legs: Color = [Color(0.07, 0.09, 0.16), Color(0.05, 0.05, 0.055), Color(0.30, 0.26, 0.20)][_rng.randi() % 3]
	var hair: Color = [Color(0.05, 0.035, 0.025), Color(0.20, 0.12, 0.06), Color(0.45, 0.32, 0.16), Color(0.45, 0.45, 0.45)][_rng.randi() % 4]
	var tall := _rng.randf_range(0.92, 1.06)
	var fig := Node3D.new()
	fig.scale = Vector3.ONE * tall
	w.node.add_child(fig)
	_piece(fig, "torso", coat, Vector3.ZERO)
	_piece(fig, "head", skin, Vector3.ZERO)
	_piece(fig, "hair", hair, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		w.limbs.append(_piece(fig, "leg", legs, Vector3(s * 0.095, 0.88, 0)))
	for s: float in [-1.0, 1.0]:
		w.limbs.append(_piece(fig, "arm", coat, Vector3(s * 0.235, 1.40, 0)))


func _piece(parent: Node3D, what: String, c: Color, at: Vector3) -> Node3D:
	if not _meshes.has(what):
		var kit := {}
		match what:
			"torso": Hardware.tube(kit, "white", [Vector3(0, 0.80, 0), Vector3(0, 0.95, 0), Vector3(0, 1.20, 0), Vector3(0, 1.40, 0), Vector3(0, 1.48, 0)], [0.15, 0.165, 0.175, 0.19, 0.07], 12)
			"head": Hardware.tube(kit, "white", [Vector3(0, 1.45, 0), Vector3(0, 1.54, 0), Vector3(0, 1.58, -0.01), Vector3(0, 1.67, -0.01), Vector3(0, 1.75, 0), Vector3(0, 1.79, 0)], [0.05, 0.055, 0.08, 0.098, 0.075, 0.01], 12)
			"hair": Hardware.tube(kit, "white", [Vector3(0, 1.63, 0.03), Vector3(0, 1.70, 0.022), Vector3(0, 1.78, 0.012), Vector3(0, 1.815, 0.01)], [0.085, 0.108, 0.085, 0.01], 12)
			"leg": Hardware.tube(kit, "white", [Vector3(0, 0.02, 0), Vector3(0, -0.40, 0), Vector3(0, -0.80, 0), Vector3(0, -0.87, -0.05)], [0.088, 0.068, 0.052, 0.045], 10)
			"arm": Hardware.tube(kit, "white", [Vector3(0, 0.03, 0), Vector3(0, -0.28, 0), Vector3(0, -0.56, -0.04)], [0.055, 0.045, 0.035], 8)
		_meshes[what] = Hardware.commit(kit)
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[what]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	mi.material_override = m
	mi.position = at
	mi.visibility_range_end = 160.0
	parent.add_child(mi)
	return mi
