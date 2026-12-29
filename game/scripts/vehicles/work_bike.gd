class_name WorkBike
extends CharacterBody3D
## The crews' bicycle: pedalled, leaned into turns, left on its stand and found there again. It rolls on its two
## wheels over whatever the ground does, up a kerb but not up stairs, and a wall or a car throws the rider off.
## Bikes keeps it and tells the traffic about it.

const WHEELS := 1.06                # from hub to hub
const MASS := 96.0                  # with somebody on it
const EASY := 150.0                 # watts, pedalling along
const HARD := 330.0                 # and standing on the pedals
const DRAG := 0.45
const ROLL := 5.6
const TOP := 14.0
const LEAN := 0.42                  # radians, as far over as anybody goes
const STEP_UP := 0.24               # a kerb
const RISE := 0.34                  # more than this just ahead is stairs, or a loading dock
const DROP := 0.42
const EYE := Vector3(0, 1.62, -0.13)     # over the neck of whoever leans on the bars
const FALL := 4.2                   # hitting something faster than this throws the rider

signal fell(why: String)

var speed := 0.0
var steer := 0.0                    # the bars, left positive
var lean := 0.0                     # over to the right, positive
var rider: Player = null
var foot := Footing.new()             # what the ground does to it: grass is slow and wobbly
var floor_at := Callable()          # (place, height without any, from how high) -> height of the ground there
var traffic: Traffic
var view: Bicycle
var grade := 0.0
var stowed := true                  # not in the city yet: its shop has not been built
var use: Usable
var _yaw := 0.0
var _push := false
var _roll := AudioStreamPlayer3D.new()
var smooth := Smooth.make(self)
var _clicks := AudioStreamPlayer3D.new()
var _bell := AudioStreamPlayer3D.new()
var _helmet: MeshInstance3D
var _look_roll := 0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 3
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.48, 1.05, 1.62)
	cs.shape = b
	cs.position.y = 0.93
	add_child(cs)
	foot.car = self
	view = Bicycle.of_work()
	add_child(view)
	view.park()
	_helmet = MeshInstance3D.new()
	_helmet.mesh = _helmet_mesh()
	_helmet.position = Vector3(0.26, 0.98, -0.42)     # over the right grip, as the bars stand when parked
	_helmet.rotation = Vector3(0.5, 0.0, -0.9)
	_helmet.visibility_range_end = 60.0
	view.add_child(_helmet)
	for q: Array in [[_roll, Sounds.tires()], [_clicks, Sounds.freewheel()], [_bell, Sounds.bike_bell()]]:
		q[0].stream = q[1]
		q[0].unit_size = 3.0
		q[0].max_distance = 40.0
		q[0].position.y = 0.5
		add_child(q[0])
	use = Usable.make(self, Vector3(0, 0.75, 0), Vector3(0.62, 1.1, 1.74), "Work bicycle", func() -> void: get_on(GameState.player), "Ride")
	use.second = func() -> void: GameState.open_bag.emit()
	use.second_hint = "Open the supply bag"
	use.hold = 0.25
	stow()


static func _helmet_mesh() -> ArrayMesh:
	var kit := {}
	Hardware.tube(kit, "white", [Vector3(0, 0, 0), Vector3(0, 0.05, 0), Vector3(0, 0.10, 0), Vector3(0, 0.135, 0), Vector3(0, 0.15, 0)], [0.128, 0.126, 0.104, 0.062, 0.01], 16)
	Hardware.tube(kit, "charcoal", [Vector3(0, -0.006, 0), Vector3(0, 0.012, 0)], [0.131, 0.131], 16)
	return Hardware.commit(kit)


# ---------------------------------------------------------------- how it goes

## The speed after a moment: `push` is 0 to 1 on the pedals, or -1 on the brakes and then walking it back; `slope`
## is how steep the way ahead is, up positive.
static func pace(v: float, push: float, hard: bool, brake: bool, slope: float, delta: float) -> float:
	if brake:
		return move_toward(v, 0.0, 6.5 * delta)
	if push < 0.0:
		return move_toward(v, 0.0, 3.8 * delta) if v > 0.05 else move_toward(v, -0.9, 1.3 * delta)
	if v < 0.0:
		return move_toward(v, 0.0, 3.0 * delta)
	if push == 0.0 and v < 0.2:
		return 0.0                   # a foot goes down
	var f := minf(push * (HARD if hard else EASY) / maxf(v, 0.8), 150.0)
	f -= DRAG * v * v + ROLL
	# Kinder than a real hill, up and down.
	f -= MASS * 9.8 * sin(slope) * 0.8
	var out := clampf(v + f / MASS * delta, 0.0, TOP)
	if push > 0.0:
		# There is always a gear for it, at a walk.
		out = maxf(out, minf(1.2, v + 1.2 * delta))
	return out


## How far the bars go at a speed: all the way at a walk, and only as far as it can lean when it is fast.
static func most_steer(v: float) -> float:
	return minf(0.62, atan(WHEELS * 9.8 * tan(LEAN) / maxf(v * v, 0.1)))


## How far over it goes in that turn, right positive.
static func lean_of(v: float, bars: float) -> float:
	return -atan(v * v * tan(bars) / WHEELS / 9.8)


func _physics_process(delta: float) -> void:
	if rider == null:
		return
	var push := 0.0
	var turn := 0.0
	var brake := false
	if rider.frozen:
		push = -1.0 if speed > 0.1 else 0.0      # looking at the phone: it is brought to a stop first
	else:
		push = Input.get_axis("back", "forward")
		turn = Input.get_axis("right", "left")
		brake = Input.is_action_pressed("jump")
	drive(delta, push, turn, brake, Input.is_action_pressed("run") and not rider.frozen)


## A moment's riding. `turn` is -1 to 1, left positive.
func drive(delta: float, push: float, turn: float, brake := false, hard := false) -> void:
	var first := speed
	speed = pace(speed, push, hard, brake, grade, delta)
	foot.look(delta, floor_at.get_object() as World if floor_at.is_valid() else null, 0.8, speed * 1.8)
	speed = foot.slowed(delta, first, speed, 8.8 if hard else 6.5)
	_push = push > 0.0
	var most := most_steer(speed)
	steer = move_toward(clampf(steer, -most, most), turn * most, delta * maxf(most * (3.0 if turn != 0.0 else 4.5), 0.10))
	_yaw += (speed / WHEELS * tan(steer) + (foot.side * 4.0 if foot.on else 0.0)) * delta
	lean = lerpf(lean, lean_of(speed, steer) + foot.side * 1.5, minf(1.0, delta * 8.0))
	var way := Vector3(-sin(_yaw), 0, -cos(_yaw)) * (1.0 if speed >= 0.0 else -1.0)
	if speed != 0.0 and _ledge(way):
		_stopped_by()
	velocity = way * absf(speed)
	var was := global_position
	if speed != 0.0:
		move_and_slide()             # while it stands, a car that touches it would push it along
	var went := Vector2(global_position.x - was.x, global_position.z - was.z).dot(Vector2(way.x, way.z)) / maxf(delta, 0.001)
	if absf(speed) > 0.6 and went < absf(speed) * 0.55:
		_stopped_by()
	settle(minf(1.0, delta * 14.0))
	if rider and traffic:
		for c in traffic.cars:
			if hit_by(c):
				tumble("A car hit you.")
				break


## Stairs, a dock or a ditch just ahead.
func _ledge(way: Vector3) -> bool:
	var here := _g(global_position)
	var near := _g(global_position + way * (WHEELS * 0.5 + 0.30)) - here
	var far := _g(global_position + way * (WHEELS * 0.5 + 0.62)) - here
	# What the slope it stands on would make of that.
	var tilt := grade * (1.0 if speed >= 0.0 else -1.0)
	return near - tilt * 0.83 > STEP_UP and near > STEP_UP or far - tilt * 1.15 > RISE or far - tilt * 1.15 < -DROP


func _stopped_by() -> void:
	if absf(speed) > FALL:
		tumble("You rode into something.")
	speed = 0.0


## Whether a car that is moving overlaps the bicycle.
func hit_by(c: Traffic.Car) -> bool:
	if c.v < 1.2:
		return false
	var to := global_position - c.pos
	if absf(to.y) > 2.0 or absf(to.dot(c.dir)) > c.length * 0.5 + 0.5:
		return false
	var h := -global_basis.z
	var along := absf(h.dot(c.dir))
	return absf(to.dot(c.dir)) < c.length * 0.5 + 0.7 * along + 0.2 and absf(to.dot(Vector3(-c.dir.z, 0, c.dir.x))) < 0.9 + 0.7 * (1.0 - along) + 0.15 * along


## Off, and on the ground for a moment. Nobody is hurt in this game.
func tumble(why: String) -> void:
	var p := rider
	if p == null:
		return
	speed = 0.0
	_let_go()
	p.stun(1.3)
	_bell.stream = Sounds.small("rattle")
	_bell.play()
	GameState.toast.emit(why + " You're all right, and so is the bike.", "danger")
	fell.emit(why)


## Sits on the ground by its two wheels.
func settle(k: float) -> void:
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var a := _g(global_position + f * WHEELS * 0.5)
	var b := _g(global_position - f * WHEELS * 0.5)
	# A kerb under one wheel is not a hill.
	grade = lerpf(grade, clampf(atan((a - b) / WHEELS), -0.22, 0.22), minf(1.0, k * 0.6))
	global_position.y = lerpf(global_position.y, (a + b) * 0.5, k)
	var to := Basis.looking_at((f * WHEELS + Vector3(0, a - b, 0)).normalized(), Vector3.UP)
	global_basis = global_basis.orthonormalized().slerp(to, k) if k < 1.0 else to
	# Turning is not a matter of taste: only the pitch is smoothed.
	rotation.y = _yaw


func wheels_at() -> Array[Vector3]:
	var f := global_basis.z * WHEELS * 0.5
	return [global_position - f, global_position + f]


func _g(p: Vector3) -> float:
	return floor_at.call(p, global_position.y, global_position.y + 1.1) if floor_at.is_valid() else 0.0


# ---------------------------------------------------------------- on and off

func put(at: Vector3, heading: Vector3) -> void:
	stowed = false
	visible = true
	collision_layer = 2
	use.collision_layer = Usable.LAYER
	global_position = at
	_yaw = atan2(-heading.x, -heading.z)
	speed = 0.0
	steer = 0.0
	lean = 0.0
	settle(1.0)
	if rider == null:
		view.park()


## Out of the city altogether, until there is a rack to stand it in.
func stow() -> void:
	stowed = true
	visible = false
	collision_layer = 0
	use.collision_layer = 0


func get_on(p: Player) -> void:
	if p == null or rider or p.truck or not p.perch.is_empty():
		return
	if p.hands and p.hands.held != Hands.Held.NONE or _busy_hands():
		GameState.toast.emit("Put down what you're holding first.", "warn")
		return
	var why := BikeBag.clear_hands()
	if why != "":
		GameState.toast.emit(why, "warn")
		return
	rider = p
	p.bike = self
	p.velocity = Vector3.ZERO
	p.collision_layer = 0
	p.collision_mask = 0
	p.face(0.0, -0.20)
	use.collision_layer = 0
	_helmet.visible = false
	view.seat_me(true)
	_roll.play()
	_clicks.play()
	carry()


## A road worker with a rake, or a bag of trash.
func _busy_hands() -> bool:
	var g := get_parent().get("game") as Game
	if g == null or g.crew == null:
		return false
	var h: Variant = g.crew.get("hands")
	return h is RoadHands and (h as RoadHands).held != "" or h is TrashHands and (h as TrashHands).busy()


## Stops, puts the stand down and steps off to the side where there is room.
func get_off(now := false) -> void:
	if rider == null:
		return
	if absf(speed) > 1.6 and not now:
		GameState.toast.emit("Slow down first.", "warn")
		return
	speed = 0.0
	_let_go()


func _let_go() -> void:
	var p := rider
	rider = null
	steer = 0.0
	lean = 0.0
	view.park()
	view.seat_me(false)
	_helmet.visible = true
	_roll.stop()
	_clicks.stop()
	use.collision_layer = Usable.LAYER
	p.bike = null
	p.collision_layer = 4
	p.collision_mask = 3
	p.global_position = beside()
	p.velocity = Vector3.ZERO
	p.face(_yaw)


## A clear place to stand: to the left if there is one.
func beside() -> Vector3:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.27
	shape.height = 1.3
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 3
	q.exclude = [get_rid()]
	var f := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var left := Vector3(f.z, 0, -f.x)
	var best := Vector3.INF
	for o: Vector3 in [left * 0.75, left * -0.75, f * -1.35, left * 1.1, left * -1.1, f * 1.35]:
		var at := global_position + o
		at.y = _g(at) + 0.05
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 1.15, 0))
		if absf(at.y - global_position.y) < 0.6 and get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return at
		if best == Vector3.INF:
			best = at
	return best


func ring() -> void:
	_bell.stream = Sounds.bike_bell()
	_bell.play()


# ---------------------------------------------------------------- what is seen

## Puts the rider and their eyes where they belong: called by the player, once a picture.
func carry() -> void:
	rider.global_position = global_position


## Where the eyes are: a head stays more upright than the bicycle does.
func eyes(yaw: float, pitch: float) -> Transform3D:
	# The way it is shown just now, which is a little behind where it steers.
	var way := Basis(Vector3.UP, rotation.y)
	var over := Basis(Vector3.BACK, -_look_roll * 0.45)
	var b := way * over * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
	return Transform3D(b.orthonormalized(), global_position + way * (Basis(Vector3.BACK, -_look_roll) * EYE))


func _process(delta: float) -> void:
	if rider == null:
		return
	_look_roll = lerpf(_look_roll, lean, minf(1.0, delta * 9.0))
	view.ride(delta, speed, _push, lean, steer, GameState.night > 0.05, absf(speed) < 0.15)
	var v := absf(speed)
	_roll.volume_db = linear_to_db(clampf(v / 9.0, 0.0001, 1.0)) - 14.0
	_roll.pitch_scale = 0.7 + v * 0.06
	_clicks.volume_db = -26.0 if v > 0.6 and not _push else -80.0
	_clicks.pitch_scale = clampf(v / 4.0, 0.2, 2.5)
