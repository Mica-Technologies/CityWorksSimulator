class_name Wreck
extends RigidBody3D
## A car that has left the traffic: thrown, slid and crumpled by the physics until it comes to rest.

## It struck something: where, the way it was pushed, by how many metres a second, and what.
signal struck(w: Wreck, at: Vector3, push: Vector3, hard: float, what: Object)

var kind := "sedan"
var length := 4.75
var body_height := 1.4
var view := MultiMesh.new()
var heading_for := Vector3.INF      # still under way toward this, before it has hit anything
var pace := 0.0
var age := 0.0
var damage := 0.0
var steam: GPUParticles3D
var came := Vector3.FORWARD        # the way it was driving when it left the traffic
var began := Vector3.ZERO           # and where that was
var marks: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _last := Vector3.ZERO
var _dents := 0
var _form: Array = []               # its surfaces as they now are
var _todo: Array = []               # dents still to be worked in
var _task := -1
var blows: Array = []               # every dent as it was asked for, so that it can be made again
var worst_at := Vector3.ZERO        # the middle of the damage, in its own space
var care: Object                    # somebody is hauling it: a Casualty, which says how it rolls and drags
var _slick := PhysicsMaterial.new()
var wheels := Rolling.new()
var paint := Color.WHITE
var lit := Color(0, 0, 0, 0)        # its lamps
var _told := []                     # what its shaders were told last


static func of(c: Traffic.Car) -> Wreck:
	var w := Wreck.new()
	w.kind = c.kind
	w.length = c.length
	w.view.transform_format = MultiMesh.TRANSFORM_3D
	w.view.use_colors = true
	w.view.use_custom_data = true
	w.view.mesh = Vehicles.mesh(c.kind)
	w.view.instance_count = 1
	w.view.set_instance_transform(0, Transform3D.IDENTITY)
	w.painted(c.paint)
	w.transform = Transform3D(Basis.looking_at(c.dir, Vector3.UP), c.pos + Vector3(0, 0.03, 0))
	w.linear_velocity = c.dir * c.v
	w.came = c.dir
	w.began = c.pos
	w._last = w.linear_velocity
	return w


func _init() -> void:
	collision_layer = 2
	collision_mask = 3
	continuous_cd = true
	contact_monitor = true
	# Room for all there can be: with less, those are told of that a thread found first, which is never the same twice.
	max_contacts_reported = 32
	angular_damp = 0.6
	_slick.friction = 0.05
	_slick.bounce = 0.08
	physics_material_override = _slick


func _ready() -> void:
	var big := length > 6.5
	mass = 7000.0 if big else 1500.0
	body_height = 2.8 if big else (1.75 if kind in ["van", "pickup", "suv"] else 1.4)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.75 if big else 0.45, 0)
	# A hull drawn in at the bottom, so that it rides up a kerb as wheels do.
	var hw := 1.2 if big else 0.92
	var l := length / 2.0
	var pts := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pts.append(Vector3(sx * (hw - 0.25), 0.0, sz * (l - 0.6)))
			pts.append(Vector3(sx * hw, 0.36, sz * l))
			pts.append(Vector3(sx * hw, 0.85, sz * l))
			pts.append(Vector3(sx * (hw - 0.2), body_height, sz * l * (0.95 if big else 0.55)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = view
	add_child(mi)
	_lamps()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	age += state.step
	if care != null:
		care.drive(state)
		return
	# What the last step did to it comes first: steering below would hide a blow.
	var v := state.linear_velocity
	var dv := v - _last
	if dv.length() >= 2.0:
		var best := -1
		var most := 0.0
		for i in state.get_contact_count():
			if absf(state.get_contact_local_normal(i).y) < 0.7:
				var p := state.get_contact_impulse(i).length() + 0.01
				# Of two that are as hard, the same one each time, in whatever order they come.
				if p > most or p == most and best >= 0 and state.get_contact_local_position(i) < state.get_contact_local_position(best):
					most = p
					best = i
		if best >= 0:
			if heading_for != Vector3.INF:
				let_go()
			struck.emit.call_deferred(self, state.get_contact_local_position(best), dv.normalized(), dv.length(), state.get_contact_collider_object(best))
	if heading_for != Vector3.INF:
		_steer(state)
	# A real car is far lower and softer than this hull: it spins, but seldom goes over.
	state.angular_velocity.x = clampf(state.angular_velocity.x, -0.7, 0.7)
	state.angular_velocity.z = clampf(state.angular_velocity.z, -0.7, 0.7)
	var up := state.transform.basis.y
	if up.y < 0.92:
		var back := up.cross(Vector3.UP) * state.step * 14.0
		state.angular_velocity += Vector3(back.x, 0.0, back.z)
	_last = state.linear_velocity


func _steer(state: PhysicsDirectBodyState3D) -> void:
	var here := state.transform.origin
	var to := heading_for - here
	to.y = 0.0
	var f := -state.transform.basis.z
	f.y = 0.0
	f = f.normalized()
	# It turns as a car turns: no faster than its speed allows.
	var turn := clampf(f.signed_angle_to(to.normalized(), Vector3.UP), -1.0, 1.0)
	state.angular_velocity = Vector3(0, clampf(turn * 3.0, -0.9, 0.9), 0)
	# On its wheels, which roll over a kerb that the body would catch on.
	var top := -1.0e9
	for z: float in [-0.4, 0.0, 0.4]:
		var p := here - state.transform.basis.z * z * length
		var hit := state.get_space_state().intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.9, 0), p - Vector3(0, 1.5, 0), 1))
		if not hit.is_empty():
			top = maxf(top, hit.position.y)
	var climb := clampf((top + 0.04 - here.y) * 12.0, -4.0, 4.0) if top > -1.0e8 else -1.0
	state.linear_velocity = Vector3(f.x * pace, climb, f.z * pace)
	if age > 5.0:
		let_go()


## Leaves the road for `at`, at a steady speed.
func head_for(at: Vector3, speed: float) -> void:
	heading_for = at
	pace = speed
	collision_mask = 2
	gravity_scale = 0.0


## The driver has lost it: brakes and tyres from here on.
func let_go() -> void:
	heading_for = Vector3.INF
	collision_mask = 3
	gravity_scale = 1.0
	_slick.friction = 0.62


## Bends the body in where it was struck.
func dent(at: Vector3, push: Vector3, hard: float) -> void:
	damage += hard
	if _dents >= 4 or hard < 2.5:
		return
	_dents += 1
	var p := to_local(at)
	p.y = clampf(p.y, 0.45, 0.9)
	var d := global_basis.inverse() * push
	d.y *= 0.2
	if worst_at == Vector3.ZERO:
		worst_at = p
	blows.append([p, d.normalized(), clampf(hard * 0.055, 0.15, 0.70), int(hard * 100.0)])
	_todo.append(blows[-1])
	if p.z < -length * 0.25 and hard > 5.0 and steam == null:
		_steam()
	_lamps()


## How it is bent, and the same bends made in another car of its kind.
func bends() -> Dictionary:
	return {"blows": blows.duplicate(true), "damage": damage, "worst": worst_at, "steam": steam != null}


func bend(d: Dictionary) -> void:
	blows = (d.blows as Array).duplicate(true)
	_todo.append_array(blows)
	_dents = blows.size()
	damage = d.damage
	worst_at = d.worst
	age = 10.0
	if d.steam and steam == null:
		_steam()
	_lamps()


## The bending is worked out on another thread; the car changes shape a frame or two later.
func _process(delta: float) -> void:
	_turn_wheels(delta)
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			view.mesh = Vehicles.from_surfaces(_form)
	elif not _todo.is_empty():
		var t: Array = _todo.pop_front()
		if _form.is_empty():
			_form = Vehicles.surfaces(kind)
		_task = Dice.task(First.of("wreck", func() -> void: _form = Vehicles.crumpled(_form, t[0], t[1], t[2], t[3])))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func painted(c: Color) -> void:
	paint = c
	_told = []
	_show_wheels()


## Under way it rolls. Once the driver has lost it, it slides with its brakes on, unless somebody hauls it: then each axle
## does what its wheels let it.
func _turn_wheels(delta: float) -> void:
	var at := global_transform
	if care != null:
		var on: Vector2i = care.turning()
		if care.where == "bed":
			wheels.roll(kind, -float(care.v) * delta, delta, on.x == 0, on.y == 0)
		else:
			wheels.go(kind, at, delta, on.x == 0, on.y == 0)
		wheels.steer = 0.0
	else:
		var slides := heading_for == Vector3.INF
		wheels.go(kind, at, delta, slides, slides)
	_show_wheels()


func _show_wheels() -> void:
	var c := wheels.coat(paint, false)
	var l := wheels.lamps(lit)
	if _told != [c, l]:
		_told = [c, l]
		view.set_instance_color(0, c)
		view.set_instance_custom_data(0, l)


func _lamps() -> void:
	lit = Color(1.0 if GameState.night > 0.2 else 0.0, 1.0 if age < 4.0 else 0.0, 1.0 if damage > 0.0 else 0.0, 1.0 if damage > 0.0 else 0.0)
	_show_wheels()


func at_rest() -> bool:
	return linear_velocity.length() < 0.25 and heading_for == Vector3.INF


## Circles that cover it, for traffic to keep clear of.
func circles() -> Array:
	var out := []
	var r := 1.25 if length > 6.5 else 1.0
	var n := ceili(length / 1.7)
	for i in n:
		out.append([to_global(Vector3(0, 0.3, lerpf(-length / 2.0 + r, length / 2.0 - r, float(i) / maxf(1.0, n - 1.0)))), r, true])
	return out


## Where its tyres have scrubbed: called while it slides.
func scrub(ground: Callable) -> void:
	if age > 6.0 or heading_for != Vector3.INF or linear_velocity.length() < 1.5:
		return
	for i in 2:
		var p := to_global(Vector3(-0.75 if i == 0 else 0.75, 0.0, length * 0.28))
		p.y = ground.call(p) + 0.012
		if marks[i].is_empty() or marks[i][-1].distance_to(p) > 0.3:
			marks[i].append(p)


func _steam() -> void:
	steam = GPUParticles3D.new()
	steam.amount = 26
	steam.lifetime = 2.6
	steam.position = Vector3(0, 0.95, -length * 0.36)
	steam.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.45, 0.02, 0.2)
	m.direction = Vector3(0, 1, 0)
	m.spread = 14.0
	m.initial_velocity_min = 0.5
	m.initial_velocity_max = 1.1
	m.gravity = Vector3(0.18, 0.12, 0)
	m.scale_min = 0.5
	m.scale_max = 1.0
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	var gt := CurveTexture.new()
	gt.curve = grow
	m.scale_curve = gt
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.15, Color(1, 1, 1, 0.30))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var ct := GradientTexture1D.new()
	ct.gradient = g
	m.color_ramp = ct
	steam.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 1.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = Crashes.soft()
	mat.albedo_color = Color(0.80, 0.82, 0.84)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 0.4
	q.material = mat
	steam.draw_pass_1 = q
	add_child(steam)
