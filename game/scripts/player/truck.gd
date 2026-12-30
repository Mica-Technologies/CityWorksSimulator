class_name Truck
extends CharacterBody3D
## The company's bucket truck: driven, parked, stocked with parts and raised to a signal head.

const SEAT := Vector3(-0.47, 1.74, -1.45)
const BASE := 4.4
const REACH := 13.0
const ARMS := Fleet.LONG             # the two arms of the boom, all the way out
const BEACON := {"bucket": Vector3(-0.62, 2.7, -1.1), "crew": Vector3(-0.30, 2.6, 1.2)}

var eyes := SEAT                    # where the driver's eyes are
var speed := 0.0
var steer := 0.0
var driver: Player = null:
	set(v):
		driver = v
		_show_wheels()
		if v and cab == null and CabKit.has(kind):
			cab = CabKit.fit(self)
		if cab:
			cab.seat(v != null)
		if v and wipers == null:
			wipers = Wipers.fit(self)
		if wipers:
			wipers.seat(v != null)
		if dials:
			dials.set_process(v != null)
		if siren_on:
			siren_on.max_db = Sounds.SIREN_CAB if v else Sounds.SIREN_NEAR
var siren_on: AudioStreamPlayer3D = null      # its siren, when it has one: quieter from the driver's seat
var dials: DashDials = null          # its speedometer and fuel gauge
var cab: CabKit = null               # its inside, while somebody sits there
var wipers: Wipers = null            # which go in the rain, while somebody drives
var smooth := Smooth.make(self)       # between the steps of the physics
var cones := false
static var wet := 0.0                 # the street, from 0 to 1: see SkyDome
static var falling := 0.0              # what falls on the windshield, from 0 to 1
var foot := Footing.new()           # what the ground under it does to it
var skid := Slide.new()             # what it does when the back wheels let go
var tread := 1.0                     # of its tyres: less on snow and ice, see Winter
var raised := false
var left_behind := Callable()          # whether the crew came here by bicycle, without the truck
var too_high := Vector3.INF            # what somebody last wanted to go up to and could not
var traffic: Traffic
var world: World
var _view: MultiMesh
var wheels := Rolling.new()          # of the ones that are part of its body
var _coat := Color(0.84, 0.84, 0.82)
var _body_lamps := Color(0, 0, 0, 0)
var _spin_back := 0.0                # of the wheels that are drawn by themselves: the back ones, which the handbrake holds
var _boom: Node3D
var _cones: Node3D
var mate_maker := Callable()                  # brings what works beside the truck, or sends it away: see Jobs.crane
var mate_room := Callable()                   # and how much longer that would make their place, from where the truck stands now
var mate := 0.0                               # how much longer it makes the place they take, ahead of the truck, or behind it below 0
var zone_maker := Callable()                  # lays out a whole work zone instead of the row of cones, or returns null
var _face := Vector3.FORWARD         # the way the bucket faces
var _way := Vector3.INF             # where the bucket is going by itself
var _looked := Vector3.INF          # where it was when somebody last looked what is under it
var _engine := AudioStreamPlayer3D.new()
var _beacon := OmniLight3D.new()
var _heads: Array[SpotLight3D] = []
var _y := 0.0
var _basis_y := 0.0
var _tilt := Basis.IDENTITY
var kind := "bucket"                # or "crew", the city's pickup, or "service", the van of a trade that stays on the ground
var plain := false                  # no seal and no lettering: it is not the city's
var _bays := [false, false]         # the doors of its lockers, left and right
var _bay_doors: Array[Node3D] = [null, null]
var _bay_watch: Timer
var _strobes: MeshInstance3D
var bins: Array[Usable] = []
var _shape: BoxShape3D
var _rear: Usable
var _cab_doors: Array[Usable] = []
var whole := false                  # others are shown it part by part, for its bed or boom moves: see Works
var why_not := Callable()           # says why nobody can drive it now, or nothing
var fuel := 1.0                     # how full its tank is: see Fueling
var burns := ""                     # which of Fuel.TANKS it has; empty: worked out from what it is
var lost := 0.0                     # how much speed the last blow took at a stroke, m/s
var broken := false                 # it has crashed, and does not move until somebody has looked it over: see PlayerCrash
var blows := []                     # where it is bent: [place on it, way, how deep, seed]
var _bent := {}                     # what it looks like -> the body with those dents in it
var _bend_task := -1
var dry := false:                   # its engine has stopped for want of fuel, and it rolls to a halt
	set(v):
		dry = v
		_engine.max_db = -80.0 if v else 0.0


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
	painted(Color(0.84, 0.84, 0.82))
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
		l.position = Vector3(s * 0.75, 0.95, -4.10)
		l.rotation_degrees.x = -4.0
		l.spot_range = 60.0
		l.spot_angle = 32.0
		Headlamps.lit(l)
		l.light_color = Color(1.0, 0.95, 0.87)
		l.visible = false
		add_child(l)
		_heads.append(l)
	_beacon.position = BEACON.bucket
	_beacon.omni_range = 16.0
	_beacon.light_color = Color(1.0, 0.55, 0.08)
	_beacon.visible = false
	add_child(_beacon)
	Motor.fit(_engine, "truck" if kind == "bucket" else "car")
	_engine.unit_size = 5.0
	_engine.max_distance = 60.0
	add_child(_engine)
	_cab_doors.append(Usable.make(self, Vector3(-1.12, 1.35, -1.6), Vector3(0.12, 1.5, 1.2), "Driver's door", func() -> void: get_in(GameState.player), "Get in and drive"))
	_cab_doors.append(Usable.make(self, Vector3(1.12, 1.35, -1.6), Vector3(0.12, 1.5, 1.2), "Passenger door", func() -> void: get_in(GameState.player), "Get in and drive"))
	for s: float in [-1.0, 1.0]:
		bins.append(Usable.make(self, Vector3(s * 1.12, 1.15, 1.2), Vector3(0.14, 1.3, 3.4), "Parts bins", _bay_open.bind(0 if s < 0.0 else 1), "Open the bins"))
	_rear = Usable.make(self, Vector3(0, 1.1, 3.75), Vector3(2.0, 1.2, 0.2), func() -> String: return "Cones and signs" + (" are out" if cones else ""), func() -> void: set_cones(not cones), func() -> String: return "Pick them up" if cones else "Set out the work zone")


func painted(c: Color) -> void:
	_coat = c
	_show_wheels()


## Its paint and its lamps, with how the wheels stand in them.
func _show_wheels() -> void:
	if _view:
		_view.set_instance_color(0, wheels.coat(_coat, driver != null))
		_view.set_instance_custom_data(0, wheels.lamps(_body_lamps))


## How far round the back wheels are, for a vehicle whose wheels are drawn by themselves: as far as it has gone, but for
## the handbrake. In radians; `by` is this step's.
func _back_wheels(by: float) -> float:
	if not skid.hand:
		_spin_back += by
	return _spin_back


## What it looks like just now, as Fleet or Vehicles knows it. Others are told this.
func shown() -> String:
	if not Fleet.has(kind) or _view == null:
		return kind
	return Fleet.tidy(kind + ":" + ",".join(["up" if raised else "", "bare" if cones else "", "left" if _bays[0] else "", "right" if _bays[1] else "", "plain" if plain else ""]))


## Bends the body in where it was struck. It is worked out on another thread and shows a moment later. What is made of
## moving parts, like a bus or a plow, stays as it is.
func dent(at: Vector3, push: Vector3, hard: float) -> void:
	if _view == null or whole or _bend_task >= 0:
		return
	var p := to_local(at)
	p.y = clampf(p.y, 0.45, 0.95)
	var d := (global_basis.inverse() * push) * Vector3(1, 0.2, 1)
	blows.append([p, d.normalized(), clampf(hard * 0.028, 0.15, 0.45), int(hard * 100.0)])
	var look := shown()
	var body: Mesh = _bent.get(look, _view.mesh)
	var from := Vehicles.parted(body)
	var blow: Array = blows[-1]
	var out := []
	_bend_task = WorkerThreadPool.add_task(func() -> void: out.append(Vehicles.crumpled(from, blow[0], blow[1], blow[2], blow[3])))
	while not WorkerThreadPool.is_task_completed(_bend_task):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	WorkerThreadPool.wait_for_task_completion(_bend_task)
	_bend_task = -1
	if blows.is_empty():
		return                          # mended meanwhile
	var made := ArrayMesh.new()
	for i in out[0].size():
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out[0][i][1])
		made.surface_set_material(i, body.surface_get_material(i))
	_bent[look] = made
	if shown() == look:
		_view.mesh = _bent[look]


## As good as new.
func mend() -> void:
	blows.clear()
	if _bent.is_empty():
		return
	var was: Mesh = _bent.values()[0]
	var look: String = _bent.keys()[0]
	_bent.clear()
	if Fleet.has(kind):
		_redress()
	elif _view.mesh == was:
		_view.mesh = Vehicles.mesh(look)


## Tells of a bump. When it was hard enough for a crash, that has its own words and these are left out.
func say_bump() -> void:
	GameState.deed.emit("bump", null, speed)
	if not broken:
		GameState.toast.emit("You hit something.", "warn")


## How much speed what it has just run into takes from it at a stroke: only what goes straight at it counts, and somebody
## who drives the same way takes less.
func blow() -> float:
	var out := 0.0
	var v := -global_basis.z * speed
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var what := hit.get_collider() as Node
		var car: Traffic.Car = what.get_meta("car") if what and what.has_meta("car") else null
		out = maxf(out, -(v - (car.dir * car.v if car else Vector3.ZERO)).dot(hit.get_normal()))
	return out


## Whether its lamps flash.
func working() -> bool:
	return cones or raised


## Puts the body on it that goes with what is out, up or open, and lights its lamps while it works.
func _redress() -> void:
	if not Fleet.has(kind) or _view == null:
		return
	_view.mesh = _bent.get(shown(), Vehicles.mesh(shown()))
	var on := working()
	if on and _strobes == null:
		_strobes = MeshInstance3D.new()
		_strobes.name = "Lamps"
		_strobes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_strobes)
	if _strobes:
		_strobes.visible = on
		_strobes.mesh = Fleet.lamps(kind) if on else null


## Opens the doors on one side of the body, and what is behind them.
func _bay_open(i: int) -> void:
	if Fleet.has(kind):
		_bay(i, true)
	GameState.open_bins.emit()


func _bay(i: int, on: bool) -> void:
	if _bays[i] == on:
		return
	_bays[i] = on
	var s := -1.0 if i == 0 else 1.0
	if _bay_doors[i]:
		_bay_doors[i].queue_free()
		_bay_doors[i] = null
	if on:
		var n := Node3D.new()
		n.name = "Doors" + ("L" if i == 0 else "R")
		for k in Fleet.DOORS[kind].size():
			var m := MeshInstance3D.new()
			m.mesh = Fleet.leaf(kind, k, s, not plain)
			n.add_child(m)
		add_child(n)
		_bay_doors[i] = n
		var set_ := func(t: float) -> void:
			for k in n.get_child_count():
				(n.get_child(k) as Node3D).transform = Fleet.swing(kind, k, s, t)
		set_.call(0.0)
		n.create_tween().tween_method(set_, 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE)
		if _bay_watch == null:
			_bay_watch = Timer.new()
			_bay_watch.wait_time = 1.0
			_bay_watch.timeout.connect(_bays_behind)
			add_child(_bay_watch)
		_bay_watch.start()
	_redress()


func _bays_shut() -> void:
	_bay(0, false)
	_bay(1, false)
	if _bay_watch:
		_bay_watch.stop()


## The doors do not stay open when nobody is at them.
func _bays_behind() -> void:
	var p: Player = GameState.player
	if p == null or p.global_position.distance_to(global_position) > 7.0:
		_bays_shut()


## The signal technician may take the city's pickup instead: no bucket, but the same parts under its cap.
func be_pickup() -> void:
	_turn_into("crew")


func be_bucket() -> void:
	_turn_into("bucket")


func _turn_into(to: String) -> void:
	if kind == to or raised or driver or _view == null or not Fleet.has(kind):
		return
	_bays_shut()
	kind = to
	Motor.fit(_engine, "truck" if kind == "bucket" else "car")
	if cab:
		cab.queue_free()
		cab = null
	var crew := kind == "crew"
	eyes = CabKit.eye(kind)
	_shape.size = Vector3(1.98, 1.6, 5.7) if crew else Vector3(2.15, 1.7, 7.2)
	for i in 2:
		var s := i * 2 - 1.0
		bins[i].position = Vector3(s * 0.94, 1.45, 1.95) if crew else Vector3(s * 1.12, 1.15, 1.2)
		((bins[i].get_child(0) as CollisionShape3D).shape as BoxShape3D).size = Vector3(0.18, 0.75, 1.5) if crew else Vector3(0.14, 1.3, 3.4)
		_heads[i].position = Vector3(s * 0.75, 0.95, -3.25 if crew else -4.10)
		_cab_doors[i].position = Vector3(s * (1.0 if crew else 1.12), 1.35, -0.75 if crew else -1.6)
	_rear.position.z = 2.98 if crew else 3.75
	_beacon.position = BEACON[kind]
	_redress()


## The life safety technician drives a van: no bucket, no cones, its shelves behind the side and rear doors.
func be_van() -> void:
	# A truck another trade brought along has its own looks: no bins, or the one hatch of the parking car. Only a test goes from
	# one trade to the next like that.
	if _view == null or bins.size() < 2:
		return
	kind = "service"
	Motor.fit(_engine, "truck" if kind == "bucket" else "car")
	eyes = CabKit.eye(kind)
	_bays_shut()
	_view.mesh = Vehicles.mesh("service")
	painted(Color(0.88, 0.88, 0.86))
	_shape.size = Vector3(1.98, 1.9, 5.8)
	for i in 2:
		bins[i].position.x = (i * 2 - 1) * 1.03
		bins[i].label = "Van shelves"
		bins[i].hint = "Look for a part"
	for i in 2:
		_cab_doors[i].position.z = -1.8
		_heads[i].position = Vector3((i * 2 - 1) * 0.72, 0.85, -2.95)
	_beacon.position = Vector3(0, 2.8, -1.0)
	_rear.position = Vector3(0, 1.3, 3.0)
	_rear.label = "Rear doors"
	_rear.hint = "Look for a part"
	_rear.act = func() -> void: GameState.open_bins.emit()
	bins.append(_rear)


## The power company's: another color, and lockers for the gear at the back corners.
func be_line_truck() -> Array[Usable]:
	plain = true
	_redress()
	painted(Fleet.colour("plain"))
	var out: Array[Usable] = []
	for s: float in [-1.0, 1.0]:
		out.append(Usable.make(self, Vector3(s * 1.17, 1.25, 2.55), Vector3(0.14, 1.1, 0.95), "Gear locker"))
	return out


## Whether the driver has the speedometer in view just now.
func dials_seen() -> bool:
	return dials != null and driver != null and dials.seen(driver.cam)


## How much of the lane it takes up either way from its middle, with a little to spare.
func _needs() -> float:
	return _shape.size.z / 2.0 + 1.0 if _shape else 5.5


## How readily its tail steps out, from 0 for a loaded garbage truck to 1.
func lightness() -> float:
	return {"police": 1.0, "crew": 1.0, "parking": 0.95, "service": 0.75, "ambulance": 0.6, "bucket": 0.4}.get(kind, 0.15)


## From its middle to either end.
## Its top speed on a street, metres a second.
func flat_out() -> float:
	return 25.0


## Where its four corners stand.
func wheels_at() -> Array[Vector3]:
	var f := global_basis.z * half_long() * 0.6
	var s := global_basis.x * 0.95
	var o := global_position
	return [o - f + s, o - f - s, o + f + s, o + f - s]


## What the ground makes of this step, in which the speed was `was` before.
func _ground_says(delta: float, was: float) -> void:
	foot.look(delta, world, lightness(), speed)
	speed = foot.slowed(delta, was, speed, flat_out())


func half_long() -> float:
	return _shape.size.z / 2.0 if _shape else 3.4


## Why it cannot be set down on another spot just now, or nothing: what is out or up, or half way onto it.
func stays() -> String:
	if raised:
		return "The bucket is up. Lower it first."
	if broken:
		return "It has to be looked over first."
	if driver == null and cones:
		return "The cones are out. Pick them up first."
	return why_not.call() if driver == null and why_not.is_valid() else ""


## Whether it does not move for a reason of its own, whatever the pedal does.
func held_still() -> bool:
	return dry or broken


## How far behind and before its middle it needs room when it is set down, with what it pulls.
func needs_behind() -> float:
	return _needs()


## What it brings along and must not count as being in the way.
func goes_along() -> Array[RID]:
	return []


## Sets it down somewhere else. Whoever is driving just there makes way: no two vehicles ever stand in one place.
func put(at: Vector3, heading: Vector3) -> void:
	if traffic and is_inside_tree():
		traffic.make_room(at, heading, _needs())
	global_position = at
	_basis_y = atan2(-heading.x, -heading.z)
	speed = 0.0
	skid.stop()
	foot.rest()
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
	_bays_shut()
	driver = p
	p.truck = self
	Motor.door(self, _engine)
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
	Motor.door(self, _engine)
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


func _init() -> void:
	skid.car = self
	foot.car = self


func _physics_process(delta: float) -> void:
	var gas := 0.0
	var turn := 0.0
	var brake := false
	if driver and not driver.frozen:
		gas = Input.get_axis("back", "forward")
		turn = Input.get_axis("right", "left")
		brake = Input.is_action_pressed("jump")
	if dry or broken:
		gas = 0.0
	drive(delta, gas, turn, brake)


func drive(delta: float, gas: float, turn: float, brake: bool) -> void:
	if driver == null and absf(speed) < 0.01:
		return
	var first := speed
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
	_ground_says(delta, first)
	steer = move_toward(steer, turn * lerpf(0.58, 0.07, clampf(absf(speed) / 24.0, 0.0, 1.0)), delta * (1.1 if turn != 0.0 else 1.9))
	var yaw := foot.turned(speed / BASE * tan(steer), speed)
	_basis_y += yaw * delta + skid.step(delta, gas, turn, yaw)
	_settle(minf(1.0, delta * 9.0))
	velocity = -global_basis.z * speed + global_basis.x * skid.side
	velocity.y = 0.0
	var was := global_position
	if speed != 0.0:
		move_and_slide()             # while it stands, a car that touches it would push it along
	global_position.y = _y
	var went := Vector2(global_position.x - was.x, global_position.z - was.z).length() / maxf(delta, 0.001)
	if went < absf(speed) * 0.6 and absf(speed) > 1.5:
		if absf(speed) > 4.0:
			lost = blow()
			say_bump()
		speed *= 0.2
		skid.stop()
	wheels.roll(kind, (global_position - was).dot(-global_basis.z), delta, false, skid.hand)
	wheels.steer = steer
	Motor.run(_engine, absf(speed) / 27.0)
	_engine.volume_db = -9.0 + minf(5.0, absf(speed) * 0.3)
	_body_lamps = Color(1.0 if GameState.night > 0.1 else 0.0, 1.0 if brake or speed == 0.0 else 0.0, 1.0 if turn > 0.1 else 0.0, 1.0 if turn < -0.1 else 0.0)
	_show_wheels()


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
	_tilt = foot.shake(Basis.looking_at(ahead.normalized(), up))
	_y += foot.up * k
	global_basis = global_basis.orthonormalized().slerp(_tilt, k) if k < 1.0 else _tilt
	global_position.y = _y


func _process(_delta: float) -> void:
	var dark := GameState.night > 0.1
	for l in _heads:
		l.visible = dark and driver != null
	_beacon.visible = working()
	if _beacon.visible:
		Fleet.calm(GameState.reduce_flashing)
	if raised:
		_ride(_delta)
	_beacon.light_energy = 2.0 if GameState.reduce_flashing else 6.0 if fmod(Time.get_ticks_msec() / 1000.0, 0.9) < 0.25 else 0.0


# ---------------------------------------------------------------- the work zone and the bucket

## Where the street is open: it is part of the work, and no cone stands in it.
var hole := Vector3.INF


func set_cones(on: bool) -> void:
	cones = on
	_redress()
	if _cones is WorkZone:
		(_cones as WorkZone).clear()
	elif _cones:
		_cones.queue_free()
	_cones = null
	mate = 0.0
	if mate_maker.is_valid():
		mate = mate_maker.call(on)
	if not on:
		return
	GameState.deed.emit("cones", null, true)
	if zone_maker.is_valid():
		_cones = zone_maker.call()
		if _cones:
			return
	var z := BucketZone.set_out(self, [GameState.player.perch.at] if raised and driver == null and GameState.player and not GameState.player.perch.is_empty() else [])
	_cones = z
	var said := z.words()
	if not said.is_empty() and not GameState.automated:
		GameState.toast.emit(said[0], said[1])


## The bucket goes out over that place. If somebody still drives there, the cones are set out anew before it hangs over them.
func _goes_over(at: Vector3) -> void:
	_looked = at
	if not _cones is BucketZone or (_cones as BucketZone).keeps_clear(at):
		return
	var old := _cones as BucketZone
	var had := old._high
	old.clear()
	var z := BucketZone.set_out(self, [at], had)
	_cones = z
	if z._below:
		too_high = at                # the Jobs page offers a better place
	if GameState.automated:
		return
	var said := z.words()
	if said.is_empty():
		said = ["The bucket goes out over the road here, so the cones now keep cars out from under it.", "info"]
	GameState.toast.emit(said[0], said[1])


func cars_below() -> bool:
	return _cones is BucketZone and (_cones as BucketZone)._below


## What cars keep clear of besides the truck. A trade that lays out a zone of its own sees to that itself.
func cones_out() -> Array:
	return (_cones as BucketZone).obstacles() if _cones is BucketZone else []


func half_wide() -> float:
	return _shape.size.x / 2.0 if _shape else 1.1


func cone(kit: Dictionary, p: Vector3) -> void:
	Hardware.box(kit, "dull", Transform3D(Basis.IDENTITY, p + Vector3(0, 0.02, 0)), Vector3(0.18, 0.02, 0.18))
	Hardware.tube(kit, "w_orange", [p + Vector3(0, 0.03, 0), p + Vector3(0, 0.30, 0)], [0.13, 0.085], 14)
	Hardware.tube(kit, "white", [p + Vector3(0, 0.30, 0), p + Vector3(0, 0.44, 0)], [0.086, 0.062], 14)
	Hardware.tube(kit, "w_orange", [p + Vector3(0, 0.44, 0), p + Vector3(0, 0.71, 0)], [0.062, 0.025], 14)


## What is said at something high up, before one goes up to it.
func up_hint(p: Vector3) -> String:
	if kind == "crew":
		return "The pickup has no bucket"
	return "Go up in the bucket" if can_reach(p) else "The truck is too far away for the boom"


## What is said of a thing the boom sets down, where holding the key has the truck brought first.
func boom_hint(p: Vector3, does: String) -> String:
	if can_reach(p):
		return does
	if left_behind.is_valid() and left_behind.call():
		return ""
	return "Have the bucket truck brought" if kind == "crew" else "Bring the truck closer"


func can_reach(p: Vector3) -> bool:
	return kind != "crew" and Vector2(p.x - global_position.x, p.z - global_position.z).length() < REACH


## Somebody wants to go up to something the boom does not reach: the Jobs page then offers to move the truck.
func fall_short(p: Vector3) -> void:
	too_high = p
	if kind == "crew":
		GameState.toast.emit("The pickup has no bucket. Have the bucket truck brought from the Jobs page, or pick it up at the shop.", "warn")
		return
	GameState.toast.emit("The boom reaches 40 feet. Drive the truck closer, or have it moved from the Jobs page.", "warn")


## Takes the player up to a head. `out` is the way its lenses face.
func raise(head: Vector3, out: Vector3, site: SignalSite) -> void:
	if not cones:
		GameState.deed.emit("no_cones", site, null)
		GameState.toast.emit("You went up with no cones out. Drivers don't know you're there.", "danger")
	raised = true
	_redress()
	var p: Player = GameState.player
	var at := head + out * 0.95 - Vector3(0, 1.30, 0)
	p.perch = {"at": at, "site": site}
	p.global_position = at
	var look := -out
	p.face(atan2(-look.x, -look.z), -0.08)
	_face = look
	_way = Vector3.INF
	_pose()
	_goes_over(at)
	GameState.deed.emit("raised", site, null)


## Takes the bucket to a place in the air by itself, from where it is or from the back of the truck. `out` is the
## way the thing there faces. The player can take the levers at any time.
func bring(p: Vector3, out: Vector3) -> void:
	var to := p + out * 0.95 - Vector3(0, 1.30, 0)
	# No higher than it goes, or it would be under way forever where the truck stands lower than the pole.
	to.y = clampf(to.y, global_position.y + LOWEST, global_position.y + HIGHEST)
	if not raised:
		raise(global_transform * (Fleet.REST[2] + Vector3(0, 2.2, 0)), global_basis.z, null)
	_face = -out
	_way = to
	_goes_over(to)


const LOWEST := 0.7                 # the bucket, over the ground under the truck
const HIGHEST := 13.5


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
	var foot := global_transform * Fleet.FOOT
	var arm := (at + Vector3(0, 0.5, 0)) - foot
	if arm.length() > ARMS.x + ARMS.y - 0.3:
		if moving():
			_way = Vector3.INF
		at = foot + arm.normalized() * (ARMS.x + ARMS.y - 0.31) - Vector3(0, 0.5, 0)
	at.y = clampf(at.y, global_position.y + LOWEST, global_position.y + HIGHEST)
	p.perch.at = at
	_pose()
	if not moving() and Vector2(at.x - _looked.x, at.z - _looked.z).length() > 1.5:
		_goes_over(at)


## Sets the boom to where the bucket is: two arms that slide out as far as they have to, and the knuckle between them.
func _pose() -> void:
	if _boom == null:
		_boom = Node3D.new()
		_boom.top_level = true
		add_child(_boom)
		for i in Fleet.PIECES:
			var mi := MeshInstance3D.new()
			mi.mesh = Fleet.boom(i)
			_boom.add_child(mi)
	var at: Vector3 = GameState.player.perch.at
	var foot := global_transform * Fleet.FOOT
	var hand := at - _face * 0.55 + Vector3(0, 0.5, 0)
	var side := (hand - foot).cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else global_basis.x
	var l := Fleet.pose(foot, Fleet.knuckle(foot, hand, side), hand, side, Transform3D(Basis.looking_at(_face, Vector3.UP), at))
	for i in l.size():
		(_boom.get_child(i) as Node3D).global_transform = l[i]


func lower() -> void:
	var p: Player = GameState.player
	raised = false
	_redress()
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
