class_name Passenger
extends Node3D
## Somebody who takes the bus: waits at the stop, gets on, pays, finds a seat, rings for a stop and gets off.
## BusRiders tells them when; this walks them there.

enum { WAITING, BOARDING, PAYING, ASKING, FINDING, RIDING, LEAVING, GONE, LOADING, UNLOADING }

const PACE := 1.15
const RUN := 3.1                    # after a bus that is about to go

var who := 0                        # the number they are made from
var human: Human
var chair: MeshInstance3D
var state := WAITING
var from := 0                       # where they get on and off: places on the run sheet
var dest := 0
var need := ""                      # "", "kneel" or "ramp"
var question := {}                  # {text, answers, right, thanks}: asked at the farebox
var seat := {}                      # what they hold: a seat, a place to stand or the wheelchair's place
var path: Array[Vector3] = []
var pause := 0.0
var patience := 0.0
var told := false                   # they have asked for the ramp or the step
var home := Vector3.ZERO            # where they wait
var runs := false                   # late for the bus, and running for it
var caught := false                 # and they made it to the door
var dry := false                    # and that is under a roof
var brings := ""                    # "bike", "stroller", or "school" for one of a class
var load_: Node3D                   # the bicycle or the stroller
var racked := false                 # the bicycle is on the front of the bus
var late := false                   # they look up from their phone too late, and ring close to the stop
var excused := false                # too late for any driver to stop there
var turned := false                 # there was no room for them
var look_at_ := Vector3.FORWARD
var _v := 0.0


static func make(seed_: int, need_ := "", brings_ := "") -> Passenger:
	var r := Passenger.new()
	r.who = seed_
	r.need = need_
	r.brings = brings_
	r.human = Human.make(seed_)
	if need_ == "kneel":
		if brings_ == "stroller":
			r.human.look.age = minf(r.human.look.age, 0.35)
		else:
			r.human.look.age = maxf(r.human.look.age, 0.86)
	if brings_ == "school":
		var k := r.human.look
		k.age = 0.0
		k.tall = 0.84 + 0.03 * (seed_ % 5)
		k.beard = 0.0
		k.carry = "pack"
		if k.hat not in ["", "beanie"]:
			k.hat = ""
	elif brings_ != "":
		r.human.look.carry = ""
	r.add_child(r.human)
	if brings_ == "bike":
		r.load_ = Bicycle.alone(["city", "hybrid", "road"][seed_ % 3], seed_)
		r.add_child(r.load_)
		r.hold()
	elif brings_ == "stroller":
		r.load_ = _stroller(seed_).node(r, 0.1)
		r.hold()
	if need_ == "ramp":
		r.chair = _wheelchair().node(r, 0.1)
	return r


## A manual wheelchair, its seat 0.48 m up.
static func _wheelchair() -> Solid:
	var s := Solid.new()
	for k: float in [-1.0, 1.0]:
		var rim := []
		var grip := []
		for i in 21:
			var a := TAU * i / 20.0
			rim.append(Vector3(k * 0.30, 0.305 + cos(a) * 0.29, 0.10 + sin(a) * 0.29))
			grip.append(Vector3(k * 0.325, 0.305 + cos(a) * 0.265, 0.10 + sin(a) * 0.265))
		s.tube(rim, 0.016, "rubber", 6, false)
		s.tube(grip, 0.007, "chrome", 5, false)
		for i in 8:
			var a := TAU * i / 8.0
			s.rod(Vector3(k * 0.30, 0.305, 0.10), Vector3(k * 0.30, 0.305 + cos(a) * 0.28, 0.10 + sin(a) * 0.28), 0.003, "steel", 4)
		s.turned(Vector3(k * 0.22, 0.07, -0.38), Vector3.RIGHT, [Vector2(0.0, -0.015), Vector2(0.07, -0.015), Vector2(0.07, 0.015), Vector2(0.0, 0.015)], "rubber", 14)
		s.tube([Vector3(k * 0.22, 0.10, -0.38), Vector3(k * 0.23, 0.46, -0.30), Vector3(k * 0.23, 0.46, 0.20), Vector3(k * 0.23, 0.95, 0.27)], 0.013, "#2b5a8c:0.35:0.3", 6)
		s.tube([Vector3(k * 0.23, 0.46, -0.28), Vector3(k * 0.20, 0.14, -0.52)], 0.012, "#2b5a8c:0.35:0.3", 6)
		s.box(Vector3(k * 0.10, 0.12, -0.55), Vector3(0.08, 0.008, 0.09), "trim", 0.004)
		s.box(Vector3(k * 0.24, 0.68, -0.02), Vector3(0.022, 0.018, 0.16), "black", 0.012)
	s.box(Vector3(0, 0.455, -0.04), Vector3(0.215, 0.025, 0.21), "black", 0.015)
	s.box(Vector3(0, 0.72, 0.235), Vector3(0.215, 0.20, 0.014), "black", 0.008)
	return s


## A stroller, its hood up and a blanket in it. The handle is at the back, +Z.
static func _stroller(seed_: int) -> Solid:
	var s := Solid.new()
	var cloth: String = ["#2f4858", "#5b2f3c", "#3c5240", "#3a3a40"][seed_ % 4] + ":0.85"
	for k: float in [-1.0, 1.0]:
		for z: float in [-0.36, 0.26]:
			s.turned(Vector3(k * 0.23, 0.11, z), Vector3.RIGHT, [Vector2(0.0, -0.018), Vector2(0.11, -0.018), Vector2(0.11, 0.018), Vector2(0.0, 0.018)], "rubber", 16)
		s.tube([Vector3(k * 0.21, 0.12, -0.36), Vector3(k * 0.21, 0.55, 0.06), Vector3(k * 0.21, 1.02, 0.40)], 0.012, "steel", 6)
		s.rod(Vector3(k * 0.21, 0.12, 0.26), Vector3(k * 0.21, 0.55, 0.06), 0.011, "steel", 6)
	s.rod(Vector3(-0.21, 1.02, 0.40), Vector3(0.21, 1.02, 0.40), 0.016, "rubber", 8)
	s.box(Vector3(0, 0.24, 0.02), Vector3(0.19, 0.06, 0.20), "black", 0.03)
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 0.46, -0.10)), Vector3(0.19, 0.05, 0.25), cloth, 0.03)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.45), Vector3(0, 0.66, 0.14)), Vector3(0.19, 0.22, 0.025), cloth, 0.02)
	s.box(Transform3D(Basis(Vector3.RIGHT, 0.30), Vector3(0, 0.86, 0.06)), Vector3(0.20, 0.03, 0.17), cloth, 0.03)
	s.box(Transform3D(Basis(Vector3.RIGHT, -0.20), Vector3(0, 0.54, -0.08)), Vector3(0.16, 0.05, 0.20), "#d8d0bc:0.95", 0.045)
	return s


## Takes the bicycle beside them, or the stroller before them.
func hold() -> void:
	racked = false
	load_.transform = Transform3D(Basis.IDENTITY, Vector3(0.46, 0, -0.12) if brings == "bike" else Vector3(0, 0, -0.66))


## Where they are when they ride: with a stroller, behind it.
func place() -> Vector3:
	return seat.at + (Vector3(0, 0, 0.36) if brings == "stroller" else Vector3.ZERO)


## How they pay: "card", "phone", "coins" or "pass", each always the same way.
func pays() -> String:
	if brings == "school":
		return "pass"
	var n := who * 7 % 20
	return "card" if n < 7 else ("phone" if n < 12 else ("coins" if n < 17 else "pass"))


## Seconds that takes.
func fare() -> float:
	if brings == "school":
		return 0.7
	return {"card": 1.1, "phone": 1.4, "coins": 3.0, "pass": 1.2}[pays()]


func on_wheels() -> bool:
	return chair != null


## Goes along the path in its parent's space. True once at the end of it.
func go(delta: float) -> bool:
	if path.is_empty():
		_v = move_toward(_v, 0.0, delta * 4.0)
		return true
	_v = move_toward(_v, (RUN if runs else PACE * (0.62 if need != "" else 1.0)), delta * 3.0)
	var left := _v * delta
	while left > 0.0 and not path.is_empty():
		var d := path[0] - position
		var far := d.length()
		var flat := Vector3(d.x, 0, d.z)
		if flat.length() > 0.02:
			turn_to(flat, delta * 7.0)
		if far <= left:
			position = path.pop_front()
			left -= far
		else:
			position += d / far * left
			left = 0.0
	return path.is_empty()


func turn_to(way: Vector3, k := 1.0) -> void:
	rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), minf(1.0, k))


## Moves the body to suit.
func act(delta: float) -> void:
	if on_wheels():
		human.sit(delta, 0.48)
	elif state == RIDING and not seat.get("standing", false):
		human.sit(delta, 0.47)
	elif _v > 0.15 and not path.is_empty():
		human.walk(_v, delta)
		if load_ and not racked:
			_push(delta)
	else:
		human.stand(delta)
		if state == PAYING and not human.phone:
			# The right hand goes out to the farebox.
			var k := 1.0 - exp(-delta * 8.0)
			human._to(Human.ARM_R, 0.95, 0.0, 0.05, k)
			human._to(Human.FORE_R, 0.45, 0.2, 0.0, k)
		elif load_ and not racked:
			_push(delta)


## The hands are on the bars, or on the handle.
func _push(delta: float) -> void:
	var k := 1.0 - exp(-delta * 8.0)
	human._to(Human.ARM_R, 0.55, 0.0, 0.10 if brings == "bike" else 0.0, k)
	human._to(Human.FORE_R, 0.75, 0.0, 0.0, k)
	if brings == "stroller":
		human._to(Human.ARM_L, 0.55, 0.0, 0.0, k)
		human._to(Human.FORE_L, 0.75, 0.0, 0.0, k)
