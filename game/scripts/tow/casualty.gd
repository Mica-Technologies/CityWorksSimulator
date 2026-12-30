class_name Casualty
extends Node3D
## A car that is to be moved by somebody else: it stands on four wheels of its own, each of which rolls, drags or skates,
## and the winch, the bed and the wheel-lift of a tow truck work on it. Lives under a Wreck.
##   "road"  on the ground, or part way up the bed: the physics engine has it, wheels and all
##   "bed"   all four wheels on the bed: it slides along and across it, held by its tires, the cable and the straps
##   "lift"  one end is in the wheel-lift, and the other rolls along behind

signal slid(how: String, hard: float)     # "head", "side", "tail"

const G := 9.81
## Front and rear overhang, wheel radius, room under the body, the steepest ramp it takes without scraping.
const SORTS := {"sedan": [0.90, 1.04, 0.335, 0.20, 18.0], "suv": [0.88, 0.96, 0.37, 0.27, 24.0], "pickup": [0.96, 1.24, 0.40, 0.30, 24.0], "van": [0.93, 1.12, 0.36, 0.24, 20.0]}
const HALF := 0.78                   # half the track
const DRAG := 0.70                   # a locked tire on the road
const ROLL := 0.014
const SKATE := 0.045                 # a plastic skate under it
const SAG := 0.07                    # how far the springs give under its weight
const FOLD := 1.05                   # how far a car in the wheel-lift turns against the truck before it touches it
const STRAP := [0.0, 2600.0, 9500.0] # what one strap holds: none, thrown over, tight

var car: Wreck
var where := "road"
var wheels: Array[Dictionary] = []   # {at, front, bad, flat, skate, on, load}
var park := true                     # in park: the drive wheels are locked
var rear_drive := false
var bog := 0.0                       # metres of mud still to be pulled through
var scraped := false
var straps := [0, 0, 0, 0]
var dolly := false                   # its trailing wheels stand on dollies
var pull := Vector3.ZERO             # the cable, this step
var pull_at := Vector3.ZERO
var held := false                    # a foot on its brake: on a slope it would run down on the truck
var lead := Vector3.INF              # what its front wheels are steered for
var deck: Node3D                     # the bed under it, when there is one
var long := 6.2
var u := 0.0                         # along the bed from its head to the middle of the car
var x := 0.0
var yaw := 0.0
var v := 0.0
var vx := 0.0
var push := Vector3.ZERO             # how hard the truck speeds up or turns, in the world
var tilt_top := 0.0                  # the steepest the car has hung while it was dragged
var dragged := 0.0                   # metres a locked tire was dragged over the road
var low_end := 1.0                   # +1 when its front is the end that is lifted, or -1
var _smooth: Smooth
var _still := 0.0
var _tail := Vector3.INF
var _r := 0.335
var _half := 2.4


static func of(w: Wreck) -> Casualty:
	var c := Casualty.new()
	c.car = w
	w.add_child(c)
	c._fit()
	return c


func _fit() -> void:
	var q: Array = SORTS.get(car.kind, SORTS.sedan)
	_half = car.length / 2.0
	_r = q[2]
	rear_drive = car.kind in ["pickup", "van"]
	for z: float in [-_half + float(q[0]), _half - float(q[1])]:
		for e: float in [-1.0, 1.0]:
			wheels.append({"at": Vector3(e * HALF, _r, z), "front": z < 0.0, "bad": false, "flat": false, "skate": false, "on": null, "load": 0.0})
	# Its hull stood on the ground while it slid. Now it stands on its wheels, with daylight under it.
	for n in car.get_children():
		if n is CollisionShape3D:
			n.queue_free()
	var y0: float = q[3]
	var hw := 0.92
	var pts := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pts.append(Vector3(sx * (hw - 0.1), y0, sz * (_half - 0.95)))
			pts.append(Vector3(sx * hw, y0 + 0.22, sz * _half))
			pts.append(Vector3(sx * hw, 0.85, sz * _half))
			pts.append(Vector3(sx * (hw - 0.2), car.body_height, sz * _half * 0.55))
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	var cs := CollisionShape3D.new()
	cs.shape = shape
	car.add_child(cs)
	car._slick.friction = 0.45
	car._slick.bounce = 0.0
	car.collision_mask = 3
	car.gravity_scale = 1.0
	car.can_sleep = false
	car.center_of_mass = Vector3(0, 0.55, 0.0)
	car.heading_for = Vector3.INF
	car.care = self
	process_physics_priority = 20


# ---------------------------------------------------------------- how it stands

func sort_() -> Array:
	return SORTS.get(car.kind, SORTS.sedan)


func locked(w: Dictionary) -> bool:
	return w.bad or park and w.front != rear_drive


## Wheels that will not roll by themselves and have nothing under them to slide on.
func dragging() -> int:
	return wheels.filter(func(w: Dictionary) -> bool: return locked(w) and not w.skate).size()


## Which of its axles turn as it goes, the front one and the back one, 1 or 0. Of one in the wheel-lift the end that hangs
## stands still, and so does the other on dollies.
func turning() -> Vector2i:
	var on := Vector2i.ONE
	for w in wheels:
		var i := 0 if w.front else 1
		if locked(w) or w.skate or where == "lift" and (dolly or w.front == (low_end > 0.0)):
			on[i] = 0
	return on


## Its front wheels are locked: nobody can steer it into line, it comes the way the rope pulls.
func stiff() -> bool:
	return wheels.any(func(w: Dictionary) -> bool: return w.front and locked(w))


func over() -> bool:
	return car.global_basis.y.y < 0.75


## Where a cable or a chain takes hold: "front", "rear", "left" or "right" (high on the frame).
func eye(which: String) -> Vector3:
	match which:
		"front": return Vector3(0.0, 0.34, -_half + 0.12)
		"rear": return Vector3(0.0, 0.36, _half - 0.12)
		"left": return Vector3(-0.86, 0.40, 0.0)
	return Vector3(0.86, 0.40, 0.0)


func tight() -> int:
	return straps.filter(func(s: int) -> bool: return s == 2).size()


func still() -> bool:
	return car.freeze or car.linear_velocity.length() < 0.06 and car.angular_velocity.length() < 0.06


func wake() -> void:
	_still = 0.0
	if where == "road" and car.freeze:
		car.freeze = false


func half() -> float:
	return _half


func radius() -> float:
	return _r


# ---------------------------------------------------------------- on its own wheels

## One step of the physics engine.
func drive(s: PhysicsDirectBodyState3D) -> void:
	if where != "road":
		return
	var b := s.transform.basis
	var o := s.transform.origin
	var m := car.mass
	var space := s.get_space_state()
	var stands := 0
	var mine := m / 4.0
	var k := m * G / 4.0 / SAG
	var damp := 0.8 * sqrt(k * mine)
	for w in wheels:
		w.on = null
		w.load = 0.0
		if b.y.y < 0.35:
			continue
		var top: Vector3 = o + b * (w.at + Vector3(0, 0.30, 0))
		var room := 0.30 + _r
		var q := PhysicsRayQueryParameters3D.create(top, top - b.y * (room + 0.12), 1 | TowTruck.DECK)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		stands += 1
		w.on = hit.collider
		var n: Vector3 = hit.normal
		if n.y < 0.94:
			# The face of a curb. A tire is wide enough to bridge it, so it does not throw the car sideways.
			n = (n + Vector3.UP * 4.0).normalized()
		var at: Vector3 = hit.position
		var vel := s.linear_velocity + s.angular_velocity.cross(at - (o + b * car.center_of_mass))
		var give := SAG + room - top.distance_to(at)
		var load_ := clampf(k * give - damp * vel.dot(n), 0.0, m * G * 1.5)
		w.load = load_
		var f := -b.z
		var turned := 0.0
		if w.front and not locked(w) and pull_at.z < 0.0 and (lead != Vector3.INF or pull.length() > 300.0):
			# The front wheels follow whoever pulls at the front.
			# With a bed to go up on, somebody has turned them so that it comes in along the middle of that.
			var to := (pull if lead == Vector3.INF else lead - b * Vector3(0, 0, w.at.z) - o).slide(n).normalized()
			if lead != Vector3.INF and to.dot(f) > -0.8:
				turned = minf(0.6, f.angle_to(to))
				f = f.slerp(to, turned / maxf(f.angle_to(to), 0.01))
			elif to.dot(f) > 0.2:
				f = f.slerp(to, 0.6)
		f = f.slide(n).normalized()
		var r := f.cross(n)
		var vf := vel.dot(f)
		var vr := vel.dot(r)
		var stop := ROLL + (0.07 if w.flat else 0.0) + turned * 0.08    # turned hard, it scrubs
		var side := 0.85
		if locked(w):
			stop = DRAG
			side = DRAG
			if w.skate:
				stop = SKATE
				side = SKATE * 2.0
			elif absf(vf) > 0.05 and w.on is StaticBody3D and not (w.on as Object).has_meta("deck"):
				dragged += absf(vf) * s.step
		elif w.skate:
			stop = maxf(stop, SKATE)
		if held:
			stop = maxf(stop, 0.3)
		var ff := clampf(-vf * mine / s.step * 0.45, -stop * load_, stop * load_)
		var fr := clampf(-vr * mine / s.step * 0.45, -side * load_, side * load_)
		s.apply_force(n * load_ + f * ff + r * fr, at - o)
	if bog > 0.0:
		var flat_ := Vector3(s.linear_velocity.x, 0, s.linear_velocity.z)
		var most := 6000.0 + 11000.0 * clampf(bog / 2.0, 0.0, 1.0)
		s.apply_central_force((-flat_ * m / s.step * 0.35).limit_length(most))
		if pull.length() > 300.0:
			bog = maxf(0.0, bog - flat_.length() * s.step)
	if pull != Vector3.ZERO:
		s.apply_force(pull, b * pull_at)
	if stands < 2 and b.y.y < 0.75:
		s.angular_velocity *= 1.0 - s.step * 0.8


func _physics_process(delta: float) -> void:
	if not is_instance_valid(car):
		return
	# On the truck it is shown between the steps as the truck is, or it would tremble on the bed.
	if where == "road" and is_instance_valid(_smooth):
		_smooth.free()
	elif where != "road" and not is_instance_valid(_smooth):
		_smooth = Smooth.make(car)
	match where:
		"road": _road(delta)
		"bed": _bed(delta)


## What a wheel stands on, or null. The ground there may have been unloaded since.
static func base_of(w: Dictionary) -> Object:
	return w.on if is_instance_valid(w.on) else null


## Whether a wheel stands on a truck's bed.
static func decked(w: Dictionary) -> bool:
	var o := base_of(w)
	return o != null and o.has_meta("deck")


func _road(delta: float) -> void:
	if car.freeze:
		return
	if pull.length() < 200.0 and still():
		_still += delta
		if _still > 0.6:
			car.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			car.freeze = true
	else:
		_still = 0.0
	# With every wheel on it, the car goes with the bed.
	var on := base_of(wheels[0])
	if on == null or not on.has_meta("deck") or not wheels.all(func(w: Dictionary) -> bool: return is_same(base_of(w), on)):
		return
	var d: Node3D = on.get_meta("deck")
	var len_: float = on.get_meta("long")
	var at := d.global_transform.affine_inverse() * car.global_transform
	for w in wheels:
		var z: float = (at * (w.at as Vector3)).z
		if z < 0.2 or z > len_ - 0.35:
			return
	deck = d
	long = len_
	where = "bed"
	u = at.origin.z
	x = at.origin.x
	var f := -at.basis.z
	yaw = atan2(-f.x, -f.z)
	v = (d.global_basis.inverse() * car.linear_velocity).z
	vx = 0.0
	car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	car.freeze = true
	_seat()


# ---------------------------------------------------------------- on the bed

## What keeps it from sliding, in newtons: tires that do not turn, and straps.
func grip() -> float:
	var out := 0.0
	for w in wheels:
		var mu := ROLL
		if locked(w):
			mu = SKATE if w.skate else 0.5
		out += mu * car.mass * G / 4.0
	for s: int in straps:
		out += STRAP[s]
	return out


func _bed(delta: float) -> void:
	if not is_instance_valid(deck):
		_off(Vector3.ZERO)
		return
	var b := deck.global_basis.orthonormalized()
	var m := car.mass
	var down := b.inverse() * Vector3(0, -G, 0)
	var ride := b.inverse() * -push
	var cable := b.inverse() * pull
	var f := m * (down.z + ride.z) + cable.z
	var hold := grip()
	if absf(v) < 0.02 and absf(f) <= hold:
		v = 0.0
	else:
		var way := signf(v) if absf(v) >= 0.02 else signf(f)
		var was := v
		v += (f - way * hold) / m * delta
		if was != 0.0 and signf(v) != signf(was) and absf(f) <= hold:
			v = 0.0
	var fx := m * (down.x + ride.x)
	var side := 0.62 * m * G * absf(down.y) / G
	for s: int in straps:
		side += STRAP[s] * 0.7
	if absf(vx) < 0.02 and absf(fx) <= side:
		vx = 0.0
	else:
		var way := signf(vx) if absf(vx) >= 0.02 else signf(fx)
		var was := vx
		vx += (fx - way * side) / m * delta
		if was != 0.0 and signf(vx) != signf(was):
			vx = 0.0
	u += v * delta
	x += vx * delta
	if u - _half < 0.45:
		if v < -0.6:
			slid.emit("head", -v)
		u = _half + 0.45
		v = maxf(v, 0.0)
	if absf(x) > 0.42:
		slid.emit("side", absf(vx))
		_off(b * Vector3(vx, 0, v))
		return
	_seat()
	# The last axle to be on the bed goes over its end.
	for w in wheels:
		if (Basis(Vector3.UP, yaw) * (w.at as Vector3)).z + u > long - 0.08:
			slid.emit("tail", v)
			_off(b * Vector3(0, 0, v))
			return


func _seat() -> void:
	car.global_transform = deck.global_transform * Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.0, u))


## Back into the hands of the physics engine, with the speed it has.
func _off(speed: Vector3) -> void:
	where = "road"
	straps = [0, 0, 0, 0]
	car.freeze = false
	car.linear_velocity = speed + (deck.get_meta("speed", Vector3.ZERO) if is_instance_valid(deck) else Vector3.ZERO)
	car.angular_velocity = Vector3.ZERO
	deck = null
	_still = 0.0


# ---------------------------------------------------------------- in the wheel-lift

## Where the axle stands that a crossbar at `bar` could take, seen from the bar: [how far off, front or rear, how crooked].
func meets(bar: Transform3D) -> Array:
	var best := [99.0, 1.0, 0.0]
	for e: float in [1.0, -1.0]:
		var i := 0 if e > 0.0 else 2
		var mid: Vector3 = car.global_transform * ((wheels[i].at + wheels[i + 1].at) / 2.0 - Vector3(0, _r, 0))
		var d := Vector2(mid.x - bar.origin.x, mid.z - bar.origin.z).length()
		var line := -car.global_basis.z * e
		if d < best[0]:
			best = [d, e, rad_to_deg(acos(clampf(line.dot(-bar.basis.z), -1.0, 1.0)))]
	return best


func lift(end: float) -> void:
	where = "lift"
	low_end = end
	car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	car.freeze = true
	_tail = car.global_transform * _axle(-end)


func _axle(end: float) -> Vector3:
	var i := 0 if end > 0.0 else 2
	return Vector3(0, 0, wheels[i].at.z)


## Drawn along by the bar. `ground` gives the height of the road, `back` is the way the truck's tail points. True when the
## car has folded up against the truck as far as it goes, as it does behind one that backs up.
func tow(bar: Vector3, ground: Callable, moved: float, back := Vector3.ZERO) -> bool:
	if where != "lift":
		return false
	var a := _axle(low_end)
	var z := _axle(-low_end)
	var l := absf(a.z - z.z)
	if _tail == Vector3.INF or Vector2(_tail.x - bar.x, _tail.z - bar.z).length() > l + 3.0:
		return false
	var d := _tail - bar
	d.y = 0.0
	var folded := false
	if back != Vector3.ZERO:
		var out := (back * Vector3(1, 0, 1)).normalized()
		var off := out.signed_angle_to(d.normalized(), Vector3.UP)
		if absf(off) > FOLD:
			d = out.rotated(Vector3.UP, signf(off) * FOLD) * l
			folded = true
	_tail = bar + d.normalized() * l
	_tail.y = ground.call(_tail) + (0.12 if dolly else 0.0)
	var f := (bar - _tail).normalized() * low_end
	var b := Basis.looking_at(f, Vector3.UP)
	car.global_transform = Transform3D(b, _tail - b * z)
	if not dolly and wheels.any(func(w: Dictionary) -> bool: return w.front != (low_end > 0.0) and locked(w)):
		dragged += moved
	return folded


## Stood straight out behind the truck, after a drive that was not seen.
func follow(bar: Transform3D, ground: Callable) -> void:
	_tail = bar.origin + bar.basis.z.normalized() * absf(_axle(1.0).z - _axle(-1.0).z)
	tow(bar.origin, ground, 0.0)


func let_down() -> void:
	if where != "lift":
		return
	where = "road"
	dolly = false
	car.global_position.y += 0.02
	car.freeze = false
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	_still = 0.0
