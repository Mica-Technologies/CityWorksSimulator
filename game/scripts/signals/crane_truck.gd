class_name CraneTruck
extends Node3D
## The boom truck that takes old mast arms down and puts new ones up, with its crew. It is part of the view of the signal it
## works at, so everybody near sees it. Its nose is along -Z, the wheels on y = 0, and its middle at z = 0.

const LONG := 10.4
const WIDE := 1.2
const MID := 1.05                   # from the frame's own middle to the middle of the truck
const HINGE := Vector3(0, 2.35, 0.15)
const PART := 6.0                   # each of the three parts of the boom
const HIGH := 9.5                   # the tip of the boom never comes lower
static var _c := {}

var busy := false
var hook := Vector3.ZERO            # where it hangs, in the world
var _boom: Array[MeshInstance3D] = []
var _line: MeshInstance3D
var _hook: MeshInstance3D
var _post: Node3D
var _crew: Array[Human] = []


static func mesh(k: String) -> ArrayMesh:
	if _c.has(k):
		return _c[k]
	var s := Solid.new()
	match k:
		"frame":
			RoadModels.under(s, 3.1, 6.1, -0.75)
			s.span(Vector3(-1.18, 1.02, -0.90), Vector3(1.18, 1.10, 6.25), "worn", 0.01)
			for e: float in [-1.0, 1.0]:
				s.span(Vector3(minf(e * 1.14, e * 1.19), 0.92, -0.90), Vector3(maxf(e * 1.14, e * 1.19), 1.12, 6.25), "frame", 0.006)
				# Stakes along the bed, and the legs it stands on.
				for i in 5:
					s.rod(Vector3(e * 1.15, 1.10, 1.6 + i * 1.12), Vector3(e * 1.15, 1.62, 1.6 + i * 1.12), 0.025, "yellow", 8)
				for z: float in [-0.55, 6.05]:
					s.span(Vector3(minf(e * 0.3, e * 1.36), 0.72, z - 0.09), Vector3(maxf(e * 0.3, e * 1.36), 0.90, z + 0.09), "yellow", 0.01)
					s.span(Vector3(e * 1.36 - 0.07, 0.10, z - 0.07), Vector3(e * 1.36 + 0.07, 0.95, z + 0.07), "yellow", 0.01)
					s.span(Vector3(e * 1.36 - 0.24, 0.0, z - 0.24), Vector3(e * 1.36 + 0.24, 0.07, z + 0.24), "worn", 0.01)
			s.turned(Vector3(0, 1.10, HINGE.z), Vector3.UP, [Vector2(0.0, 0.42), Vector2(0.55, 0.42), Vector2(0.62, 0.0)], "frame", 24)
		"post":
			# It turns with the boom: the post, the ram and the box of the winch.
			for e: float in [-1.0, 1.0]:
				s.span(Vector3(e * 0.24 - 0.03, -0.85, -0.42), Vector3(e * 0.24 + 0.03, 0.16, 0.30), "yellow", 0.015)
			s.rod(Vector3(-0.30, 0, 0), Vector3(0.30, 0, 0), 0.07, "steel", 16)
			s.rod(Vector3(-0.21, -0.45, 0.45), Vector3(0.21, -0.45, 0.45), 0.17, "worn", 20)
		"boom0", "boom1", "boom2":
			var w := 0.19 - 0.035 * int(k.substr(4))
			s.span(Vector3(-w, -w * 1.25, -PART), Vector3(w, w * 1.25, 0.35 if k == "boom0" else 0.0), "yellow" if k == "boom0" else "white", 0.02)
			if k == "boom2":
				s.rod(Vector3(-0.15, 0, -PART), Vector3(0.15, 0, -PART), 0.13, "steel", 20)
		"line":
			s.rod(Vector3.ZERO, Vector3(0, 1, 0), 0.011, "steel", 6)
	_c[k] = s.mesh()
	return _c[k]


static func make(at: Array) -> CraneTruck:
	var t := CraneTruck.new()
	t.position = Vector3(at[0], at[1], at[2])
	t.rotation.y = at[3]
	return t


func _ready() -> void:
	var body := Node3D.new()
	body.position.z = -MID
	add_child(body)
	var c := RoadModels.cab()
	_part(body, c[0], 0.3)
	_part(body, c[1], -1.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_part(body, c[2], 0.12).set_instance_shader_parameter("indoors", 1.0)
	_part(body, mesh("frame"), 0.5)
	for z: float in [TowModels.P.axles[0], 3.1]:
		for e: float in [-1.0, 1.0]:
			var w := _part(body, TrashModels.wheel(z > 0.0), 0.6)
			w.position = Vector3(e * (1.16 - 0.155), TrashModels.TYRE, z)
			if e < 0.0:
				w.rotation.y = PI
	_post = Node3D.new()
	_post.position = HINGE + Vector3(0, 0, -MID)
	add_child(_post)
	_part(_post, mesh("post"), 0.4)
	for i in 3:
		_boom.append(_part(self, mesh("boom%d" % i), 0.3))
	_line = _part(self, mesh("line"), 0.2)
	_hook = _part(self, TowModels.hook(), 0.3)
	_hook.scale = Vector3.ONE * 1.8
	var solid := StaticBody3D.new()
	solid.collision_layer = 2
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(WIDE * 2.0, 2.4, LONG)
	cs.shape = b
	cs.position.y = 1.4
	solid.add_child(cs)
	add_child(solid)
	rest()


func _part(to: Node3D, m: Mesh, dirt: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.visibility_range_end = 400.0
	to.add_child(mi)
	if dirt >= 0.0:
		mi.set_instance_shader_parameter("dirt", dirt)
	return mi


## Somebody of the crew stands there and looks that way.
func hand(at: Vector3, look: Vector3, seed_: int) -> void:
	var h := Human.make(seed_, "worker")
	h.top_level = true
	add_child(h)
	look.y = 0.0
	h.global_transform = Transform3D(Basis.looking_at(look.normalized() if look.length() > 0.1 else Vector3.FORWARD, Vector3.UP), at)
	_crew.append(h)


func _process(delta: float) -> void:
	for h in _crew:
		if h.skel != null:
			h.stand(delta)


## Over its own bed.
func rest() -> void:
	point(global_transform * Vector3(0, 4.2, 3.0))


## Where a thing on the bed lies: `side` in meters to the right of the middle, along the truck.
func bed(side: float) -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, Vector3(side, 1.24, 1.4))


## Puts the hook there. The tip of the boom is straight above it.
func point(p: Vector3) -> void:
	hook = p
	var tip := to_local(Vector3(p.x, maxf(p.y + 1.6, global_position.y + HIGH), p.z))
	var from := _post.position
	var to := tip - from
	_post.rotation.y = atan2(-to.x, -to.z)
	var b := Basis.looking_at(to.normalized(), Vector3.UP if absf(to.normalized().y) < 0.99 else Vector3.BACK)
	# The parts slide out of each other evenly.
	var out := maxf(0.0, (to.length() - PART) / 2.0)
	for i in 3:
		_boom[i].transform = Transform3D(b, from + to.normalized() * out * i)
	var h := to_local(p)
	_line.transform = Transform3D(Basis.from_scale(Vector3(1, maxf(0.05, tip.y - h.y - 0.3), 1)), h + Vector3(0, 0.3, 0))
	_hook.position = h


## Takes a load from one place to another, and then does what comes next. `load_` hangs by its origin.
func carry(load_: Node3D, from: Transform3D, to: Transform3D, then: Callable) -> void:
	busy = true
	load_.top_level = true
	add_child(load_)
	load_.global_transform = from
	var start := hook
	var up := maxf(from.origin.y, to.origin.y) + 1.2
	var t := create_tween()
	t.tween_method(func(f: float) -> void: point(start.lerp(from.origin, f)), 0.0, 1.0, 1.6)
	t.tween_method(func(f: float) -> void:
		var x := from.interpolate_with(to, smoothstep(0.15, 0.85, f))
		x.origin.y = maxf(x.origin.y, lerpf(from.origin.y, up, smoothstep(0.0, 0.2, f)) if f < 0.5 else lerpf(up, to.origin.y, smoothstep(0.8, 1.0, f)))
		load_.global_transform = x
		point(x.origin), 0.0, 1.0, 6.0)
	t.tween_callback(func() -> void:
		busy = false
		then.call())
