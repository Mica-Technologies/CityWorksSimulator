class_name Truck
extends CharacterBody3D
## The company's bucket truck: driven, parked, stocked with parts and raised to a signal head.

const SEAT := Vector3(-0.48, 1.76, -1.72)
const BASE := 4.4
const REACH := 13.0
const ARMS := Vector2(6.4, 7.6)      # the two arms of the boom

var eyes := SEAT                    # where the driver's eyes are
var speed := 0.0
var steer := 0.0
var driver: Player = null:
	set(v):
		driver = v
		if v and cab == null and CabKit.has(kind):
			cab = CabKit.fit(self)
		if cab:
			cab.seat(v != null)
		if dials:
			dials.set_process(v != null)
var dials: DashDials = null          # its speedometer and fuel gauge
var cab: CabKit = null               # its inside, while somebody sits there
var smooth := Smooth.make(self)       # between the steps of the physics
var cones := false
var tread := 1.0                     # of its tyres: less on snow and ice, see Winter
var raised := false
var too_high := Vector3.INF            # what somebody last wanted to go up to and could not
var traffic: Traffic
var world: World
var _view: MultiMesh
var _boom: Node3D
var _cones: Node3D
var zone_maker := Callable()                  # lays out a whole work zone instead of the row of cones, or returns null
var _face := Vector3.FORWARD         # the way the bucket faces
var _way := Vector3.INF             # where the bucket is going by itself
var _engine := AudioStreamPlayer3D.new()
var _beacon := OmniLight3D.new()
var _heads: Array[SpotLight3D] = []
var _y := 0.0
var _basis_y := 0.0
var _tilt := Basis.IDENTITY
var _closed := -1
var kind := "bucket"                # or "service", the van of a trade that stays on the ground
var bins: Array[Usable] = []
var _shape: BoxShape3D
var _rear: Usable
var whole := false                  # others are shown it part by part, for its bed or boom moves: see Works
var why_not := Callable()           # says why nobody can drive it now, or nothing
var fuel := 1.0                     # how full its tank is: see Fueling
var burns := ""                     # which of Fuel.TANKS it has; empty: worked out from what it is
var dry := false:                   # its engine has stopped for want of fuel, and it rolls to a halt
	set(v):
		dry = v
		_engine.max_db = -80.0 if v else 3.0


func _ready() -> void:
	GameState.truck = self
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var mi := MultiMeshInstance3D.new()
	_view = MultiMesh.new()
	_view.transform_format = MultiMesh.TRANSFORM_3D
	_view.use_colors = true
	_view.use_custom_data = true
	_view.mesh = Vehicles.mesh("bucket")
	_view.instance_count = 1
	_view.set_instance_transform(0, Transform3D.IDENTITY)
	_view.set_instance_color(0, Color(0.84, 0.84, 0.82))
	mi.multimesh = _view
	add_child(mi)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	_shape = b
	b.size = Vector3(2.15, 1.7, 7.2)
	cs.shape = b
	cs.position.y = 1.35
	add_child(cs)
	for s: float in [-1.0, 1.0]:
		var l := SpotLight3D.new()
		l.position = Vector3(s * 0.75, 0.95, -3.75)
		l.rotation_degrees.x = -4.0
		l.spot_range = 60.0
		l.spot_angle = 32.0
		l.light_energy = 12.0
		l.light_color = Color(1.0, 0.95, 0.87)
		l.visible = false
		add_child(l)
		_heads.append(l)
	_beacon.position = Vector3(0, 2.9, -1.0)
	_beacon.omni_range = 16.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
	_engine.stream = Sounds.motor()
	_engine.unit_size = 5.0
	_engine.max_distance = 60.0
	add_child(_engine)
	Usable.make(self, Vector3(-1.12, 1.35, -1.8), Vector3(0.12, 1.5, 1.2), "Driver's door", func() -> void: get_in(GameState.player), "Get in and drive")
	Usable.make(self, Vector3(1.12, 1.35, -1.8), Vector3(0.12, 1.5, 1.2), "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive")
	for s: float in [-1.0, 1.0]:
		bins.append(Usable.make(self, Vector3(s * 1.12, 1.15, 1.2), Vector3(0.14, 1.3, 3.4), "Parts bins", func() -> void: GameState.open_bins.emit(), "Open the bins"))
	_rear = Usable.make(self, Vector3(0, 1.1, 3.75), Vector3(2.0, 1.2, 0.2), func() -> String: return "Cones and signs" + (" are out" if cones else ""), func() -> void: set_cones(not cones), func() -> String: return "Pick them up" if cones else "Set out the work zone")


## The life safety technician drives a van: no bucket, no cones, its shelves behind the side and rear doors.
func be_van() -> void:
	# A truck another trade brought along has its own looks. Only a test goes from one trade to the next like that.
	if _view == null:
		return
	kind = "service"
	eyes = CabKit.eye(kind)
	_view.mesh = Vehicles.mesh("service")
	_view.set_instance_color(0, Color(0.88, 0.88, 0.86))
	_shape.size = Vector3(1.98, 1.9, 5.8)
	for i in 2:
		bins[i].position.x = (i * 2 - 1) * 1.03
		bins[i].label = "Van shelves"
		bins[i].hint = "Look for a part"
	for i in 2:
		_heads[i].position = Vector3((i * 2 - 1) * 0.72, 0.85, -2.95)
	_beacon.position = Vector3(0, 2.8, -1.0)
	_rear.position = Vector3(0, 1.3, 3.0)
	_rear.label = "Rear doors"
	_rear.hint = "Look for a part"
	_rear.act = func() -> void: GameState.open_bins.emit()
	bins.append(_rear)


## The power company's: another color, and lockers for the gear at the back corners.
func be_line_truck() -> Array[Usable]:
	_view.set_instance_color(0, Color(0.05, 0.17, 0.22))
	var out: Array[Usable] = []
	for s: float in [-1.0, 1.0]:
		out.append(Usable.make(self, Vector3(s * 1.17, 1.25, 2.55), Vector3(0.14, 1.1, 0.95), "Gear locker"))
	return out


## Whether the driver has the speedometer in view just now.
func dials_seen() -> bool:
	return dials != null and driver != null and dials.seen(driver.cam)


func put(at: Vector3, heading: Vector3) -> void:
	global_position = at
	_basis_y = atan2(-heading.x, -heading.z)
	speed = 0.0
	_settle(1.0)


func get_in(p: Player) -> void:
	if raised:
		GameState.toast.emit("The bucket is up.", "warn")
		return
	var no: String = why_not.call() if why_not.is_valid() else ""
	if no != "":
		GameState.toast.emit(no, "warn")
		return
	if cones:
		set_cones(false)
	driver = p
	p.truck = self
	p.face(0.0, -0.06)
	p.collision_layer = 0
	p.collision_mask = 0
	_engine.play()


func get_out() -> void:
	if absf(speed) > 1.0:
		GameState.toast.emit("Stop first.", "warn")
		return
	var at := foot_at(Vector3(-1.65, 0, -1.8))
	if at == Vector3.INF:
		return
	var p := driver
	driver = null
	speed = 0.0
	p.truck = null
	p.collision_layer = 4
	p.collision_mask = 3
	p.global_position = at
	var look := -global_basis.z
	p.face(atan2(-look.x, -look.z))
	_engine.stop()


## Where the driver comes to stand: at the door, or the nearest place that is free further back, or the same on the other
## side. `door` is where that is, seen from the truck. Vector3.INF, and a word about it, when there is no room anywhere.
func foot_at(door: Vector3) -> Vector3:
	for side: float in [1.0, -1.0]:
		for back: float in [0.0, 1.2, 2.4, 3.6, 4.8, -1.4]:
			var at := to_global(Vector3(door.x * side, 0, door.z + back))
			at.y = _g(at, global_position.y + 3.0) + 0.05
			if _free(at):
				return at
	# Taken somewhere else, nobody has to stand here first.
	if driver and driver.frozen:
		var at := to_global(door)
		at.y = _g(at, global_position.y + 3.0) + 0.05
		return at
	GameState.toast.emit("There's no room to get out here.", "warn")
	return Vector3.INF


## Whether a person can stand there: nothing is in the way, no wall is between that and the truck, no drop, and no car is
## there or will be in the next moment.
func _free(at: Vector3) -> bool:
	if absf(at.y - global_position.y) > 1.2:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.27
	body.height = 1.4
	q.shape = body
	q.transform.origin = at + Vector3(0, 1.05, 0)
	q.collision_mask = 3
	if not space.intersect_shape(q, 1).is_empty():
		return false
	var from := to_global(Vector3(0, 1.2, to_local(at).z))
	if not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, at + Vector3(0, 1.2, 0), 1)).is_empty():
		return false
	if traffic:
		for c: Traffic.Car in traffic.cars:
			var d := at - c.pos
			if absf(d.y) > 3.0:
				continue
			var ahead := d.dot(c.dir) - c.length / 2.0
			var wide := 1.30 if c.length > 7.0 else 1.0
			if ahead > -c.length - 0.4 and ahead < 0.6 + c.v * 2.0 and absf(d.dot(c.dir.cross(Vector3.UP))) < wide + 0.35:
				return false
	return true


func _physics_process(delta: float) -> void:
	var gas := 0.0
	var turn := 0.0
	var brake := false
	if driver and not driver.frozen:
		gas = Input.get_axis("back", "forward")
		turn = Input.get_axis("right", "left")
		brake = Input.is_action_pressed("jump")
	if dry:
		gas = 0.0
	drive(delta, gas, turn, brake)


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	if driver == null and absf(speed) < 0.01:
		return
	if brake:
		speed = move_toward(speed, 0.0, delta * 9.0 * tread)
	elif gas != 0.0 and signf(gas) != signf(speed) and absf(speed) > 0.4:
		speed = move_toward(speed, 0.0, delta * 7.0 * tread)
	else:
		var top := 25.0 if gas > 0.0 else 5.0
		if gas != 0.0:
			speed = move_toward(speed, gas * top, delta * 3.4 * (1.0 - 0.75 * clampf(absf(speed) / top, 0.0, 1.0)))
		else:
			speed = move_toward(speed, 0.0, delta * 1.1)
	steer = move_toward(steer, turn * lerpf(0.58, 0.07, clampf(absf(speed) / 24.0, 0.0, 1.0)), delta * (1.1 if turn != 0.0 else 1.9))
	_basis_y += speed / BASE * tan(steer) * delta
	_settle(minf(1.0, delta * 9.0))
	velocity = -global_basis.z * speed
	velocity.y = 0.0
	var was := global_position
	if speed != 0.0:
		move_and_slide()             # while it stands, a car that touches it would push it along
	global_position.y = _y
	var went := Vector2(global_position.x - was.x, global_position.z - was.z).length() / maxf(delta, 0.001)
	if went < absf(speed) * 0.6 and absf(speed) > 1.5:
		if absf(speed) > 4.0:
			GameState.toast.emit("You hit something.", "warn")
			GameState.deed.emit("bump", null, speed)
		speed *= 0.2
	_engine.pitch_scale = 0.75 + absf(speed) / 17.0
	_engine.volume_db = -9.0 + minf(5.0, absf(speed) * 0.3)
	_view.set_instance_custom_data(0, Color(1.0 if GameState.night > 0.1 else 0.0, 1.0 if brake or speed == 0.0 else 0.0, 1.0 if turn > 0.1 else 0.0, 1.0 if turn < -0.1 else 0.0))


## Sits on the road by its four wheels.
func _settle(k: float) -> void:
	var yaw := Basis(Vector3.UP, _basis_y)
	var p := global_position
	var f := yaw * Vector3(0, 0, -2.2)
	var s := yaw * Vector3(0.9, 0, 0)
	var y0 := p.y + 1.6
	var a := _g(p + f + s, y0)
	var b := _g(p + f - s, y0)
	var c := _g(p - f + s, y0)
	var d := _g(p - f - s, y0)
	_y = lerpf(p.y, (a + b + c + d) / 4.0, k)
	var ahead := Vector3(0, (a + b - c - d) / 2.0, 0) + f * 2.0
	var side := Vector3(0, (a - b + c - d) / 2.0, 0) + s * 2.0
	var up := side.cross(ahead).normalized()
	_tilt = Basis.looking_at(ahead.normalized(), up)
	global_basis = global_basis.orthonormalized().slerp(_tilt, k) if k < 1.0 else _tilt
	global_position.y = _y


func _process(_delta: float) -> void:
	var dark := GameState.night > 0.1
	for l in _heads:
		l.visible = dark and driver != null
	_beacon.visible = cones or raised
	if raised:
		_ride(_delta)
	_beacon.light_energy = 6.0 if fmod(Time.get_ticks_msec() / 1000.0, 0.9) < 0.25 else 0.0


# ---------------------------------------------------------------- the work zone and the bucket

## Where the street is open: no cone stands in it.
var hole := Vector3.INF


func set_cones(on: bool) -> void:
	cones = on
	if _cones is WorkZone:
		(_cones as WorkZone).clear()
	elif _cones:
		_cones.queue_free()
	_cones = null
	if _closed >= 0:
		traffic.closed.erase(_closed)
		_closed = -1
	if not on:
		return
	GameState.deed.emit("cones", null, true)
	if zone_maker.is_valid():
		_cones = zone_maker.call()
		if _cones:
			return
	_cones = Node3D.new()
	_cones.top_level = true
	add_child(_cones)
	_cones.global_transform = Transform3D(Basis(Vector3.UP, _basis_y), global_position)
	var kit := {}
	for i in 9:
		var z := 5.0 + i * 3.0
		var x := -1.5 + maxf(0.0, (z - 14.0)) * 0.2
		if not hole.is_finite() or _cones.to_global(Vector3(x, 0, z)).distance_to(hole) > 2.4:
			_cone(kit, Vector3(x, 0, z))
	for z: float in [2.0, -1.5, -5.0]:
		if not hole.is_finite() or _cones.to_global(Vector3(-1.75, 0, z)).distance_to(hole) > 2.4:
			_cone(kit, Vector3(-1.75, 0, z))
	var mi := MeshInstance3D.new()
	mi.mesh = Hardware.commit(kit)
	_cones.add_child(mi)
	# The lane under the truck closes, and traffic moves over for it.
	var best := 2.4
	var from := 0.0
	for q: Array in traffic._near:
		var l := traffic.lane(q[0])
		for i in l.pts.size() - 1:
			var p := Geometry3D.get_closest_point_to_segment(global_position, l.pts[i], l.pts[i + 1])
			var far := Vector2(p.x - global_position.x, p.z - global_position.z).length()
			if far < best:
				best = far
				_closed = l.id
				from = maxf(4.0, l.cum[i] + l.pts[i].distance_to(p) - 24.0)
	if _closed >= 0:
		traffic.closed[_closed] = from


func _cone(kit: Dictionary, p: Vector3) -> void:
	p.y = _g(_cones.to_global(p), global_position.y + 2.0) - global_position.y
	Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, p + Vector3(0, 0.02, 0)), Vector3(0.18, 0.02, 0.18))
	Hardware.tube(kit, "w_orange", [p + Vector3(0, 0.03, 0), p + Vector3(0, 0.30, 0)], [0.13, 0.085], 14)
	Hardware.tube(kit, "white", [p + Vector3(0, 0.30, 0), p + Vector3(0, 0.44, 0)], [0.086, 0.062], 14)
	Hardware.tube(kit, "w_orange", [p + Vector3(0, 0.44, 0), p + Vector3(0, 0.71, 0)], [0.062, 0.025], 14)


func can_reach(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < REACH


## Somebody wants to go up to something the boom does not reach: the Jobs page then offers to move the truck.
func fall_short(p: Vector3) -> void:
	too_high = p
	GameState.toast.emit("The boom reaches 40 feet. Drive the truck closer, or have it moved from the Jobs page.", "warn")


## Takes the player up to a head. `out` is the way its lenses face.
func raise(head: Vector3, out: Vector3, site: SignalSite) -> void:
	if not cones:
		GameState.deed.emit("no_cones", site, null)
		GameState.toast.emit("You went up with no cones out. Drivers don't know you're there.", "danger")
	raised = true
	var p: Player = GameState.player
	var at := head + out * 0.95 - Vector3(0, 1.30, 0)
	p.perch = {"at": at, "site": site}
	p.global_position = at
	var look := -out
	p.face(atan2(-look.x, -look.z), -0.08)
	_face = look
	_way = Vector3.INF
	_pose()
	GameState.deed.emit("raised", site, null)


## Takes the bucket to a place in the air by itself, from where it is or from the back of the truck. `out` is the
## way the thing there faces. The player can take the levers at any time.
func bring(p: Vector3, out: Vector3) -> void:
	var to := p + out * 0.95 - Vector3(0, 1.30, 0)
	if not raised:
		raise(global_transform * Vector3(0, 3.4, 3.4), global_basis.z, null)
	_face = -out
	_way = to


func moving() -> bool:
	return _way != Vector3.INF


## The bucket under way: by itself, or by the keys that walk, jump and crouch.
func _ride(delta: float) -> void:
	var p: Player = GameState.player
	var at: Vector3 = p.perch.at
	var by := Vector3.ZERO
	if not p.frozen and p.close_up == null and (not GameState.automated or GameState.args.has("auto")):
		var w := Vector2(Input.get_axis("left", "right"), Input.get_axis("forward", "back"))
		by = (p.basis * Vector3(w.x, 0, w.y)).normalized() * minf(1.0, w.length()) + Vector3.UP * (Input.get_action_strength("jump") - Input.get_action_strength("crouch"))
	if by != Vector3.ZERO:
		_way = Vector3.INF
		at += by * delta * 1.1
		# It slides round a pole.
		for q: Vector3 in world.grid.poles_near(at) if world.grid else []:
			var o := Vector3(at.x - q.x, 0, at.z - q.z)
			if o.length() < 0.72 and at.y < q.y + 11.8:
				at += o.normalized() * (0.72 - o.length())
	elif moving():
		# Up first, then across.
		var goal := _way
		var flat := Vector2(goal.x - at.x, goal.z - at.z).length()
		if flat > 1.6 and at.y < goal.y - 0.4:
			goal = Vector3(at.x + (goal.x - at.x) * 0.25, goal.y, at.z + (goal.z - at.z) * 0.25)
		at = at.move_toward(goal, delta * 2.8)
		if at.distance_to(_way) < 0.01:
			_way = Vector3.INF
	else:
		return
	var foot := global_transform * Vector3(0, 2.2, 0.6)
	var arm := (at + Vector3(0, 0.5, 0)) - foot
	if arm.length() > ARMS.x + ARMS.y - 0.3:
		if moving():
			_way = Vector3.INF
		at = foot + arm.normalized() * (ARMS.x + ARMS.y - 0.31) - Vector3(0, 0.5, 0)
	at.y = clampf(at.y, global_position.y + 0.7, global_position.y + 13.5)
	p.perch.at = at
	_pose()


## Sets the boom to where the bucket is: two arms of fixed length and the elbow between them.
func _pose() -> void:
	if _boom == null:
		_boom = Node3D.new()
		_boom.top_level = true
		add_child(_boom)
		for i in 4:
			var mi := MeshInstance3D.new()
			mi.mesh = _boom_part(i)
			_boom.add_child(mi)
	var at: Vector3 = GameState.player.perch.at
	var foot := global_transform * Vector3(0, 2.2, 0.6)
	var hand := at - _face * 0.55 + Vector3(0, 0.5, 0)
	var way := hand - foot
	var d := clampf(way.length(), 1.2, ARMS.x + ARMS.y - 0.02)
	var u := way.normalized()
	var a := (ARMS.x * ARMS.x - ARMS.y * ARMS.y + d * d) / (2.0 * d)
	var side := u.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else global_basis.x
	var knee := foot + u * a + side.cross(u) * sqrt(maxf(0.0, ARMS.x * ARMS.x - a * a))
	_boom.get_child(0).global_transform = _between(foot, knee, side)
	_boom.get_child(1).global_transform = _between(knee, hand, side)
	_boom.get_child(2).global_transform = Transform3D(Basis(side, u, side.cross(u)), knee)
	_boom.get_child(3).global_transform = Transform3D(Basis.looking_at(_face, Vector3.UP), at)


static func _between(a: Vector3, b: Vector3, side: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	return Transform3D(Basis(side, y, side.cross(y)), a)


static func _boom_part(i: int) -> ArrayMesh:
	var kit := {}
	match i:
		0:
			Hardware.box(kit, "white", Transform3D(Basis.IDENTITY, Vector3(0, ARMS.x / 2.0, 0)), Vector3(0.12, ARMS.x / 2.0, 0.14))
			Hardware.tube(kit, "dull", [Vector3(0, 0.3, 0.2), Vector3(0, 2.6, 0.2)], [0.055, 0.055], 10)
			Hardware.tube(kit, "bare", [Vector3(0, 2.6, 0.2), Vector3(0, 3.5, 0.17)], [0.03, 0.03], 10)
		1:
			# The last arm is fiberglass: it does not carry current to the ground.
			Hardware.box(kit, "white", Transform3D(Basis.IDENTITY, Vector3(0, 1.4, 0)), Vector3(0.10, 1.4, 0.12))
			Hardware.box(kit, "yellow", Transform3D(Basis.IDENTITY, Vector3(0, 2.8 + (ARMS.y - 2.8) / 2.0, 0)), Vector3(0.08, (ARMS.y - 2.8) / 2.0, 0.10))
		2: Hardware.tube(kit, "dull", [Vector3(-0.19, 0, 0), Vector3(0.19, 0, 0)], [0.2, 0.2], 16)
		3:
			for w: Array in [[0.0, -0.40, 0.42, 0.012], [0.0, 0.40, 0.42, 0.012], [-0.42, 0.0, 0.012, 0.40], [0.42, 0.0, 0.012, 0.40]]:
				Hardware.box(kit, "white", Transform3D(Basis.IDENTITY, Vector3(w[0], 0.48, w[1])), Vector3(w[2], 0.50, w[3]))
				Hardware.box(kit, "yellow", Transform3D(Basis.IDENTITY, Vector3(w[0], 0.97, w[1])), Vector3(w[2] + 0.012, 0.03, w[3] + 0.012))
			Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), Vector3(0.42, 0.02, 0.40))
			# The levers.
			Hardware.box(kit, "charcoal", Transform3D(Basis.IDENTITY, Vector3(0.30, 1.0, -0.33)), Vector3(0.09, 0.05, 0.07))
			for x: float in [0.25, 0.30, 0.35]:
				Hardware.tube(kit, "red", [Vector3(x, 1.05, -0.33), Vector3(x, 1.12, -0.33)], [0.008, 0.012], 8)
	return Hardware.commit(kit)


func lower() -> void:
	var p: Player = GameState.player
	raised = false
	p.perch = {}
	if _boom:
		_boom.queue_free()
		_boom = null
	var at := global_transform * Vector3(-1.9, 0, 3.2)
	at.y = _g(at, global_position.y + 3.0) + 0.05
	p.global_position = at
	p.velocity = Vector3.ZERO


func _g(p: Vector3, top: float) -> float:
	return world.ground(p, global_position.y, top)
