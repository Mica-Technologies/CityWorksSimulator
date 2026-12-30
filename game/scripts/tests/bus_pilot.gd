class_name BusPilot
extends RefCounted
## Drives a CityBus down a line the way a careful operator would, for the tests: how much pedal and how much wheel.

const DEEP := 2.5                    # metres outside its line that it goes into a right turn
const IN := 1.0                      # and inside it that it comes out of a left turn, less and less over the next metres
const STRAIGHT := 26.0

var bus: CityBus
var line := PackedVector3Array()
var cum := PackedFloat32Array()
var at := 0.0                        # how far along the line the front axle is
var stop_at := INF                   # come to a halt with the nose here
var pull := []                       # [from, to, metres to the right]: in to the kerb over this stretch
var most := 12.5
var free := true                     # nobody drives beside it on the left, where it holds in out of a left turn
var _left_at := -INF                 # where along the line it was last in a left turn
var off := 0.0                       # how far the front axle is from where it should be


func _init(b: CityBus, l: PackedVector3Array) -> void:
	bus = b
	set_line(l)


func set_line(l: PackedVector3Array) -> void:
	line = PackedVector3Array()
	cum = PackedFloat32Array()
	for p in l:
		if line.is_empty() or Vector2(p.x - line[-1].x, p.z - line[-1].z).length() > 0.05:
			cum.append(0.0 if line.is_empty() else cum[-1] + line[-1].distance_to(p))
			line.append(p)
	at = 0.0
	_left_at = -INF


func find(p: Vector3, from := 0.0, reach := INF) -> float:
	var best := from
	var near := INF
	for i in line.size() - 1:
		if cum[i + 1] < from or cum[i] > from + reach:
			continue
		var q := Geometry3D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var d := Vector2(q.x - p.x, q.z - p.z).length()
		if d < near:
			near = d
			best = cum[i] + line[i].distance_to(q)
	return best


func place(s: float) -> Array:
	var q := Traffic.along(line, cum, clampf(s, 0.0, cum[-1]))
	var d := Vector3(q[1].x, 0, q[1].z).normalized()
	var over := 0.0
	if not pull.is_empty() and s > pull[0]:
		over = float(pull[2]) * smoothstep(0.0, 1.0, clampf((s - float(pull[0])) / (float(pull[1]) - float(pull[0])), 0.0, 1.0))
		if pull.size() > 3 and s > pull[3]:
			over *= 1.0 - smoothstep(0.0, 1.0, clampf((s - float(pull[3])) / 24.0, 0.0, 1.0))
	return [q[0] + d.cross(Vector3.UP) * over, d]


## How fast it may be at one place on the line, for the bends ahead of it.
func _for_bends(from: float) -> float:
	var v := most
	for k in 9:
		var s := from + k * 4.0
		var a: Vector3 = place(s)[1]
		var b: Vector3 = place(s + 5.0)[1]
		var bend := absf(a.signed_angle_to(b, Vector3.UP)) / 5.0
		if bend > 0.004:
			# A corner is taken at a walk, or the wheel cannot keep up.
			v = minf(v, sqrt(minf(1.3 / bend if bend < 0.06 else 4.4, 400.0) + 2.0 * 0.9 * maxf(0.0, k * 4.0 - 3.0)))
	return v


const EASES := 2.2                   # m/s2 that it slows down with before a bend

## In how many seconds it is so many metres further on if nothing holds it up: as fast as now, but slower into a bend.
func secs_to(metres: float) -> float:
	var secs := 0.0
	var v := bus.speed
	for k in ceili(maxf(0.0, metres)):
		var dt := minf(1.0, metres - k) / maxf(1.0, v)
		secs += dt
		v = maxf(minf(v, _for_bends(at + k)), v - EASES * dt)
	return secs


## [pedal, wheel] for now.
func steer() -> Array:
	var front: Vector3 = bus.global_transform * Vector3(0, 0, float(bus.rig.q.front))
	var rear: Vector3 = bus.global_transform * Vector3(0, 0, float(bus.rig.q.rear))
	at = find(front, maxf(0.0, at - 1.0), 14.0)
	var here := place(at)
	off = Vector2(here[0].x - front.x, here[0].z - front.z).length()
	# The wheels are pointed at a place on the line a little ahead of the front axle.
	# Round a corner it is further ahead: the nose swings wide of the axle.
	var round_ := clampf(absf((place(at)[1] as Vector3).signed_angle_to(place(at + 7.0)[1], Vector3.UP)), 0.0, 0.6)
	# Into a right turn it goes on past the corner before it turns, for the back wheels cut in: they follow well inside.
	var deep := clampf((-(place(at + 2.0)[1] as Vector3).signed_angle_to(place(at + 7.0)[1], Vector3.UP) - 0.08) / 0.5, 0.0, 1.0)
	var goal: Vector3 = place(at + lerpf(2.4, 1.8, deep) + bus.speed * 0.55 + round_ * 1.5)[0]
	# In a left turn it keeps to the inside, or the nose goes over the far curb.
	var bend_ := (here[1] as Vector3).signed_angle_to(place(at + 7.0)[1], Vector3.UP)
	if bend_ > 0.0:
		goal -= (here[1] as Vector3).cross(Vector3.UP) * 3.0 * minf(bend_, 1.0)
	# And back on to its line when it is beside it, or it comes out of a turn wide, where cars are parked.
	var right := (here[1] as Vector3).cross(Vector3.UP)
	var more := 1.0
	if (-bus.global_basis.z).signed_angle_to(here[1], Vector3.UP) > 0.05 and bus.speed < 6.0:
		more = 2.0
	if bend_ < -0.08:
		more = 1.0
	# Out of a left turn its nose points off to the right for a while yet, where cars are parked.
	# To another lane is no turn: the tail would go over the curb.
	if (place(maxf(0.0, at - 12.0))[1] as Vector3).signed_angle_to(here[1], Vector3.UP) > 0.8:
		_left_at = at
	var in_ := IN * clampf(1.0 - (at - _left_at) / STRAIGHT, 0.0, 1.0) if free and bend_ <= 0.15 and bend_ > -0.08 else 0.0
	var aside := DEEP * deep + in_
	goal -= right * (aside + clampf((front - (here[0] as Vector3)).dot(right) + aside, -1.5, 1.5) * more)
	var to := bus.global_basis.inverse() * (goal - rear)
	var far := Vector2(to.x, to.z).length()
	var want := atan(2.0 * bus._base * (-to.x / far) / far)
	var full := lerpf(0.78, 0.06, clampf(absf(bus.speed) / 18.0, 0.0, 1.0))
	var turn := clampf(want / full, -1.0, 1.0)
	# Slow enough for the bends ahead, and to stop where it should.
	var v := _for_bends(at)
	# Coming out of a corner wide of its line it goes no faster than it can get back on.
	if off > 0.35 and absf((-bus.global_basis.z).signed_angle_to(here[1], Vector3.UP)) > 0.07:
		v = minf(v, 3.2)
	var nose := at + float(bus.rig.q.front) - bus.rig.nose()
	var left := stop_at - nose
	if left < 200.0:
		v = minf(v, sqrt(2.0 * 0.95 * maxf(0.0, left - 0.15)))
		if left < 0.25:
			v = 0.0
	var pedal := 0.0
	if v < 0.05:
		# At a stand the same pedal would back it up.
		pedal = -0.6 if bus.speed > 0.05 else 0.0
	elif bus.speed > v + 0.25:
		pedal = -clampf((bus.speed - v) * 0.9, 0.15, 0.85)
	else:
		pedal = v / bus.sys.top()
	return [pedal, turn]
