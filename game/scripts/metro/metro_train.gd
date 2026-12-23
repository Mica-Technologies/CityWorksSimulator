class_name MetroTrain
extends RefCounted
## One train: where it is, how fast it goes, its doors and brakes, and what its cab is told. No node and no picture: MetroSim
## steps it, and MetroCars shows it.

const DOORS := [-5.6, 0.0, 5.6]     # along a car, from its middle; the front is -Z
const CAR := 18.0
const CARS := 5
const CODES := [15.0, 25.0, 35.0, 45.0, 50.0]
const BRAKES := [0.0, 0.32, 0.62, 0.92, 1.2]
const EMERGENCY := 1.5
const G := 9.81

var id := 0
var line := ""
var way := 1
var path: MetroPath
var x := 0.0                        # the head, along the path
var v := 0.0
var a := 0.0
var push := 0.0                     # what the motors and brakes give
var ai := true
var want := 0.0                     # what the computer driver asks for
var notch := 0                      # the handle: 4 full power, 0 coast, -4 full service brake
var emergency := false
var penalty := false                # the train's own brakes have come on
var tripped := ""                   # the signal passed at red
var over := 0.0                     # seconds over the limit
var doors := [0.0, 0.0]             # left and right: 0 shut, 1 open
var open := [false, false]
var stuck := []                     # a door that will not close: [car, side, door]
var cut := []                       # doors taken out of use: [car, side, door]
var weak := -1                      # the car whose brakes drag
var alarm := -1                     # the car where a passenger has pulled the handle
var brown := false                  # half power: a feeder is down
var dead := false                   # no power on the third rail here
var slip := false
var load := 40
var code := 50.0                    # what the cab is allowed, mph
var room := 1e9                     # to the end of what is clear
var why := ""                       # what is in the way there
var trip := {}                      # {start, times, i}: the timetable, and the next stop
var chain := -1.0
var rest := 0.0                     # when it leaves again, at the end of the line
var lit := true
var state := "run"                  # run, stop, end
var jerk := 0.0
var worst := 0.0                    # the hardest start or stop since last asked
var away := false                   # another player drives it: where it is comes from there
var keyed := false                  # and whether their key is in
var goal := 0.0                     # where it should be by what was heard last


func tail() -> float:
	return x - MetroNet.TRAIN


func shut() -> bool:
	return doors[0] <= 0.0 and doors[1] <= 0.0 and stuck.is_empty()


func next_stop() -> Dictionary:
	for s: Dictionary in path.stops:
		if s.x > x - 20.0 and (state == "stop" or s.x > x - 4.0 or v > 0.1):
			return s
	return {}


## The stop whose platform the train stands at, or {}.
func at_stop() -> Dictionary:
	for s: Dictionary in path.stops:
		if absf(s.x - x) < 12.0:
			return s
	return {}


## Where a car stands: its middle between its two trucks, facing the way the head goes.
func car(i: int) -> Transform3D:
	var mid := x - CAR * (i + 0.5)
	var f := path.at(clampf(mid + 6.1, 0.0, path.length))
	var b := path.at(clampf(mid - 6.1, 0.0, path.length))
	var d := f - b
	return Transform3D(Basis.looking_at(d.normalized() if d.length() > 0.1 else Vector3.FORWARD, Vector3.UP), (f + b) / 2.0)


func step(dt: float, wet := false) -> void:
	for k in 2:
		doors[k] = move_toward(doors[k], 1.0 if open[k] else 0.0, dt / 2.2)
	var target := 0.0
	var fast := 0.85
	var on := path.where(x)
	var sky: bool = wet and not on[0].roofed(on[1])
	slip = false
	if ai:
		target = want
	elif notch > 0:
		target = minf(1.05, 10.5 / maxf(v, 0.1)) * notch / 4.0
	else:
		target = -BRAKES[-notch]
	if target > 0.0 and brown:
		target *= 0.5
	if target > 0.0 and (dead or not shut()):
		target = 0.0
	if penalty:
		target = -BRAKES[4]
	if emergency or tripped != "":
		target = -EMERGENCY
		fast = 2.5
	if target < 0.0 and weak >= 0:
		target *= 0.82
	if sky and (target < -0.95 or target > 0.85):
		slip = v > 0.5
		target = clampf(target, -0.95, 0.85)
	var was := push
	push = move_toward(push, target, dt * (fast if absf(target) > absf(push) or signf(target) != signf(push) else 1.4))
	jerk = (push - was) / dt
	var drag := 0.015 + 0.0001 * v * v + (0.05 if weak >= 0 else 0.0)
	var hill := G * path.grade(x)
	var net := push - drag - hill
	if push < 0.0:
		net = push - 0.2 * (drag + hill)
	# Standing, the brakes hold it until there is power.
	if v <= 0.0 and (net <= 0.0 or push <= 0.0):
		v = 0.0
		a = 0.0
		return
	# A train that brakes stops; it does not roll back.
	var next := maxf(0.0, v + net * dt)
	if next == 0.0 and v > 0.0:
		worst = maxf(worst, absf(push) if absf(push) > 0.75 else 0.0)
	a = (next - v) / dt
	x = minf(x + (v + next) * 0.5 * dt, path.length)
	v = next
	worst = maxf(worst, absf(a) - 0.05 if v > 0.5 and absf(a) > 1.25 else 0.0)


## Driven by somebody else: on as it was going, leaning toward where they say it is.
func follow(dt: float) -> void:
	for k in 2:
		doors[k] = move_toward(doors[k], 1.0 if open[k] else 0.0, dt / 2.2)
	v = maxf(0.0, v + a * dt)
	goal = minf(goal + v * dt, path.length)
	var off := goal - x
	x = goal if absf(off) > 40.0 else x + v * dt + off * minf(1.0, dt * (1.5 if v > 0.0 else 4.0))
	x = clampf(x, 0.0, path.length)


## The speed that still stops in time for what is ahead, and how hard it takes to stop at the nearest of them: [speed, braking needed, how far].
func aim() -> Array:
	var top := path.ahead(x + v * 0.8) - 1.6 * MetroNet.MPH
	var far := maxf(0.0, room - 9.0)
	var s := _to_stop()
	if s < far:
		far = s
	return [minf(top, sqrt(2.0 * 0.62 * far)), v * v / (2.0 * maxf(far, 0.05)), far, top]


func _to_stop() -> float:
	if state == "stop":
		return 1e9
	for s: Dictionary in path.stops:
		if s.x > x - 0.3 and not s.get("done", false):
			return maxf(0.0, s.x - x)
	return maxf(0.0, path.length - x)


## The computer's driving, smoother than a handle allows.
func drive() -> void:
	var q := aim()
	var need: float = q[1]
	var far: float = q[2]
	if far < 0.15 or far < 0.6 and v < 0.35:
		want = -0.6
	elif need > 0.6 or want < -0.3 and need > 0.42:
		want = -clampf(need * 1.02, 0.3, 1.2)
	elif v > q[3] + 0.2:
		want = -clampf(0.35 + (v - q[3]) * 0.4, 0.0, 1.0)
	elif v < q[0] - 0.4 and need < 0.35:
		want = minf(1.05, 10.5 / maxf(v, 0.1)) * clampf((q[0] - v) * 0.5, 0.15, 1.0)
	elif far < 12.0 and v < 0.7:
		want = 0.25
	else:
		want = 0.0


## Which notch a good driver would have the handle in now.
func advice() -> int:
	var q := aim()
	var need: float = q[1]
	var far: float = q[2]
	if far < 0.2 or v < 0.75 and far < 0.6:
		return -2
	if notch < 0:
		if need > 1.02:
			return -4
		if need > 0.72:
			return -3
		if need > 0.44:
			return -2
		if need > 0.2 and v > q[0] - 1.0 or v > q[3] + 0.2:
			return -1 if v < q[3] + 0.6 else (-2 if v < q[3] + 1.2 else -3)
		if v > 1.1 or far < 1.2:
			return 0 if need < 0.16 else -1
	elif need > 0.56:
		return -2 if need < 0.8 else -3
	if v > q[3] + 0.4:
		return -1 if v < q[3] + 0.6 else (-2 if v < q[3] + 1.2 else -3)
	if v > q[3] - (0.4 if notch > 0 else 2.2):
		return 0
	if far < 14.0:
		return 1 if v < 0.9 else 0
	if need > 0.36:
		return 0
	if notch <= 0 and v > q[0] - 2.0 and v > 2.0:
		return 0
	return 4 if q[0] - v > 3.0 else (2 if v < q[0] - 0.8 else 0)
